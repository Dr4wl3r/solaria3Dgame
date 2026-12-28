class_name CrystalCrown
extends Node3D
## Coroa de Cristais da Lyra (especial [L]): círculo rúnico no chão + lâminas de cristal flat-shaded
## orbitando ao redor do cajado fincado (coroa inclinada para fora, com colar metálico e hastes) +
## poeira mágica subindo. Protege aliados dentro do raio, neutraliza projéteis inimigos, repele
## inimigos e ativa puzzles (RangedTarget/DestructibleProp). Sem rachaduras no chão.
## Criada por código em PlayerController._fincar_cajado(); `dono` é o jogador que a invocou.

@export var raio_protecao: float = 3.0
@export_range(6, 8) var quantidade_cristais: int = 7
## Dano mágico leve aplicado a invasores (contrato take_damage(amount, info)).
@export var crystal_crown_damage: float = 0.5
## Intervalo mínimo entre dois golpes no mesmo alvo (segundos).
@export var crystal_crown_hit_interval: float = 0.6
@export var crystal_crown_knockback: float = 8.0
@export var cor_principal: Color = Color(0.45, 0.86, 1.0)
@export var cor_secundaria: Color = Color(0.68, 0.55, 1.0)
@export var altura_cristais: float = 1.05

const ALTURA_SOBRE_O_SOLO: float = 0.02
const ALTURA_PROTECAO: float = 2.6
const CAMADA_INIMIGOS: int = 1 << 2
const CAMADA_ATAQUE_INIMIGO: int = 1 << 4
const CAMADA_INTERATAVEIS: int = 1 << 5
const TAMANHO_TEXTURA: int = 256
## Cores ricas em alternância: azul-safira profundo, ciano vibrante e violeta-ametista.
const CORES_LAMINA: Array[Color] = [Color(0.05, 0.22, 0.85), Color(0.0, 0.6, 0.92), Color(0.44, 0.12, 0.84)]
const BRILHOS_LAMINA: Array[Color] = [Color(0.28, 0.5, 1.0), Color(0.3, 0.95, 1.0), Color(0.72, 0.42, 1.0)]
const COR_COLAR: Color = Color(0.88, 0.9, 0.96)
## Inclinação das lâminas para fora (graus) — forma a "coroa" aberta.
const INCLINACAO_GRAUS: float = 14.0

var dono: Node3D

var _ativa: bool = false
var _encerrando: bool = false
var _tempo: float = 0.0
var _area: Area3D
var _pivo_selo: Node3D
var _selo: MeshInstance3D
var _cristais: Array[Node3D] = []
var _puffs: CPUParticles3D
var _luzinhas: CPUParticles3D
var _luz: OmniLight3D
var _ultimo_golpe: Dictionary = {}
var _neutralizados: Dictionary = {}

static var _textura_selo: ImageTexture
static var _textura_nuvem: ImageTexture


func _ready() -> void:
	_montar_area()
	_montar_selo()
	_montar_cristais()
	_montar_particulas()
	_montar_luz()


## Chamado pelo PlayerController logo depois de posicionar a coroa no ponto do cajado.
func iniciar() -> void:
	if _ativa or _encerrando:
		return
	_ativa = true
	_tempo = 0.0
	_assentar_selo()
	if _selo != null:
		_selo.visible = true
	if _puffs != null:
		_puffs.emitting = true
	if _luzinhas != null:
		_luzinhas.emitting = true
	_atualizar_protecao()


func esta_ativa() -> bool:
	return _ativa


## O ponto está dentro do raio de proteção (distância horizontal + faixa de altura)?
func protege_ponto(ponto: Vector3) -> bool:
	if not _ativa:
		return false
	var dif: Vector3 = ponto - global_position
	return Vector2(dif.x, dif.z).length() <= raio_protecao and absf(dif.y) <= ALTURA_PROTECAO


func protege(alvo: Node3D) -> bool:
	return is_instance_valid(alvo) and protege_ponto(alvo.global_position)


## Encerra a coroa: limpa a proteção dos jogadores, solta partículas finas e some (ou sai na hora no reset).
func encerrar(imediato: bool = false) -> void:
	if _encerrando:
		return
	_encerrando = true
	_ativa = false
	_limpar_protecao()
	if _puffs != null:
		_puffs.emitting = false
	if _luzinhas != null:
		_luzinhas.emitting = false
	if imediato:
		queue_free()
		return
	var pai: Node = get_parent()
	if pai != null:
		PuzzleFx.criar_explosao(pai, global_position + Vector3(0.0, 0.9, 0.0), cor_principal, 12, 2.6, 0.07, 0.5)
		PuzzleFx.criar_explosao(pai, global_position + Vector3(0.0, 1.0, 0.0), cor_secundaria, 8, 2.0, 0.06, 0.45)
	var tw := create_tween().set_parallel(true)
	for c: Node3D in _cristais:
		if is_instance_valid(c):
			tw.tween_property(c, "scale", Vector3.ONE * 0.05, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(c, "position:y", c.position.y + 0.45, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _selo != null:
		var mat_selo: StandardMaterial3D = _selo.material_override as StandardMaterial3D
		if mat_selo != null:
			tw.tween_property(mat_selo, "albedo_color:a", 0.0, 0.3)
	if _luz != null:
		tw.tween_property(_luz, "light_energy", 0.0, 0.25)
	tw.chain().tween_callback(queue_free)


func _exit_tree() -> void:
	_limpar_protecao()


func _physics_process(delta: float) -> void:
	if not _ativa:
		return
	_tempo += delta
	if _selo != null:
		_selo.rotation.y += delta * 0.45
	_posicionar_cristais(_tempo)
	if _luz != null:
		_luz.light_energy = 0.85 + 0.25 * sin(_tempo * 4.0)
	_atualizar_protecao()
	_processar_sobreposicoes()


# --- Montagem ---------------------------------------------------------------------------------

func _montar_area() -> void:
	_area = Area3D.new()
	_area.name = "AreaCoroa"
	_area.collision_layer = 0
	_area.collision_mask = CAMADA_INIMIGOS | CAMADA_ATAQUE_INIMIGO | CAMADA_INTERATAVEIS
	_area.monitoring = true
	_area.monitorable = false
	var forma := CollisionShape3D.new()
	forma.name = "Colisao"
	var cilindro := CylinderShape3D.new()
	cilindro.radius = raio_protecao
	cilindro.height = 3.0
	forma.shape = cilindro
	forma.position = Vector3(0.0, 1.5, 0.0)
	_area.add_child(forma)
	add_child(_area)


func _montar_selo() -> void:
	_pivo_selo = Node3D.new()
	_pivo_selo.name = "PivoSelo"
	add_child(_pivo_selo)
	_selo = MeshInstance3D.new()
	_selo.name = "SeloRunico"
	var plano := PlaneMesh.new()
	plano.size = Vector2(raio_protecao * 2.0, raio_protecao * 2.0)
	_selo.mesh = plano
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.albedo_texture = _obter_textura_selo()
	material.albedo_color = Color(0.62, 0.86, 1.0, 0.85)
	_selo.material_override = material
	_selo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_selo.visible = false
	_pivo_selo.add_child(_selo)


## Sela o círculo rúnico no piso real abaixo do cajado (raycast para baixo, alinhado à normal).
func _assentar_selo() -> void:
	var solo: Vector3 = global_position
	var normal: Vector3 = Vector3.UP
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if espaco != null:
		var consulta := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.8, global_position + Vector3.DOWN * 6.0, 1)
		consulta.collide_with_areas = false
		var acerto: Dictionary = espaco.intersect_ray(consulta)
		if not acerto.is_empty():
			solo = acerto["position"] as Vector3
			var n: Vector3 = (acerto["normal"] as Vector3).normalized()
			if n.dot(Vector3.UP) > 0.5:
				normal = n
	var base := Basis.IDENTITY
	if normal.dot(Vector3.UP) < 0.9999:
		var eixo: Vector3 = Vector3.UP.cross(normal)
		if eixo.length_squared() > 0.0001:
			base = Basis(eixo.normalized(), Vector3.UP.angle_to(normal))
	_pivo_selo.global_transform = Transform3D(base, solo + normal * ALTURA_SOBRE_O_SOLO)
	_selo.rotation = Vector3.ZERO


func _montar_cristais() -> void:
	var total: int = clampi(quantidade_cristais, 6, 8)
	var material_colar: StandardMaterial3D = CrystalVisual.criar_material_metal(COR_COLAR)
	for i: int in range(total):
		var paleta: int = i % CORES_LAMINA.size()
		var cor: Color = CORES_LAMINA[paleta]
		var brilho: Color = BRILHOS_LAMINA[paleta]
		var alta: bool = i % 2 == 0
		var altura: float = 0.95 if alta else 0.78
		var raio_lanca: float = 0.105 if alta else 0.09
		var material: StandardMaterial3D = CrystalVisual.criar_material_cristal(cor, brilho, 0.38 + 0.05 * float(paleta))

		var pivo := Node3D.new()
		pivo.name = "Cristal%d" % i
		add_child(pivo)
		var inclinacao := Node3D.new()
		inclinacao.name = "Inclinacao"
		pivo.add_child(inclinacao)

		# Lâmina principal: prisma hexagonal chanfrado com ponta piramidal e base cônica afiada.
		var lanca := MeshInstance3D.new()
		lanca.name = "Lanca"
		lanca.mesh = CrystalVisual.criar_malha_lanca(raio_lanca, altura * 0.52, altura * 0.36, altura * 0.12, 6, 15.0)
		lanca.material_override = material
		lanca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inclinacao.add_child(lanca)

		# Colar metálico fino na base da lâmina.
		var colar := MeshInstance3D.new()
		colar.name = "Colar"
		colar.mesh = CrystalVisual.criar_malha_aro(raio_lanca * 1.02, 0.055, 0.05, 8, PI / 8.0)
		colar.material_override = material_colar
		colar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		colar.position = Vector3(0.0, 0.03, 0.0)
		inclinacao.add_child(colar)

		# Mini-cristais (hastes) acoplados ao colar, abertos para fora.
		for k: int in range(2):
			var haste := MeshInstance3D.new()
			haste.name = "Haste%d" % k
			haste.mesh = CrystalVisual.criar_malha_lanca(raio_lanca * 0.42, altura * 0.2, altura * 0.15, altura * 0.05, 5, 10.0)
			haste.material_override = material
			haste.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var lado: float = 1.0 if k == 0 else -1.0
			haste.position = Vector3(lado * raio_lanca * 0.95, 0.02, 0.0)
			haste.rotation = Vector3(0.0, 0.0, deg_to_rad(-32.0) * lado)
			inclinacao.add_child(haste)
		_cristais.append(pivo)
	_posicionar_cristais(0.0)


func _posicionar_cristais(t: float) -> void:
	var total: int = _cristais.size()
	if total == 0:
		return
	var giro: float = t * 1.1
	var inclinacao_rad: float = deg_to_rad(INCLINACAO_GRAUS)
	for i: int in range(total):
		var pivo: Node3D = _cristais[i]
		var ang: float = giro + TAU * float(i) / float(total)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var y: float = altura_cristais + sin(t * 3.0 + float(i) * 1.7) * 0.14
		pivo.position = dir * raio_protecao + Vector3(0.0, y, 0.0)
		# Coroa real: cada lâmina abre levemente para fora e gira sobre o próprio eixo.
		var eixo: Vector3 = Vector3.UP.cross(dir).normalized()
		var inclinacao: float = inclinacao_rad + (0.05 if i % 2 == 0 else 0.0)
		var giro_proprio: float = t * (1.6 + 0.22 * float(i % 3)) + float(i) * 1.3
		pivo.basis = Basis(eixo, inclinacao) * Basis(Vector3.UP, giro_proprio)


func _montar_particulas() -> void:
	# Névoa/poeira mágica: puffs macios (quads com textura radial, blend MIX) subindo de dentro do círculo.
	var puff_mesh := QuadMesh.new()
	puff_mesh.size = Vector2(1.0, 1.0)
	var puff_mat := StandardMaterial3D.new()
	puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	puff_mat.vertex_color_use_as_albedo = true
	puff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	puff_mat.billboard_keep_scale = true
	puff_mat.albedo_texture = _obter_textura_nuvem()
	puff_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.38)
	puff_mesh.material = puff_mat
	_puffs = CPUParticles3D.new()
	_puffs.name = "PoeiraMagica"
	_puffs.mesh = puff_mesh
	_puffs.amount = 16
	_puffs.lifetime = 1.6
	_puffs.preprocess = 0.9
	_puffs.randomness = 0.6
	_puffs.local_coords = false
	_puffs.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_puffs.emission_ring_axis = Vector3.UP
	_puffs.emission_ring_radius = raio_protecao * 0.85
	_puffs.emission_ring_inner_radius = 0.15
	_puffs.emission_ring_height = 0.2
	_puffs.direction = Vector3.UP
	_puffs.spread = 18.0
	_puffs.initial_velocity_min = 0.25
	_puffs.initial_velocity_max = 0.6
	_puffs.gravity = Vector3(0.0, 0.35, 0.0)
	_puffs.damping_min = 0.15
	_puffs.damping_max = 0.3
	_puffs.scale_amount_min = 0.45
	_puffs.scale_amount_max = 0.95
	var curva_escala := Curve.new()
	curva_escala.add_point(Vector2(0.0, 0.55))
	curva_escala.add_point(Vector2(0.45, 1.0))
	curva_escala.add_point(Vector2(1.0, 1.35))
	_puffs.scale_amount_curve = curva_escala
	var rampa := Gradient.new()
	rampa.set_color(0, Color(0.75, 0.9, 1.0, 0.0))
	rampa.set_color(1, Color(0.75, 0.9, 1.0, 0.0))
	rampa.add_point(0.25, Color(0.70, 0.88, 1.0, 1.0))
	rampa.add_point(0.70, Color(0.72, 0.62, 1.0, 0.85))
	_puffs.color_ramp = rampa
	_puffs.position = Vector3(0.0, 0.1, 0.0)
	_puffs.emitting = false
	add_child(_puffs)

	# Pequenas partículas redondas luminosas (esferas, sem cubos) subindo junto com a poeira.
	var esfera := SphereMesh.new()
	esfera.radius = 0.035
	esfera.height = 0.07
	esfera.radial_segments = 6
	esfera.rings = 3
	var mat_luz := StandardMaterial3D.new()
	mat_luz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_luz.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_luz.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_luz.vertex_color_use_as_albedo = true
	mat_luz.albedo_color = Color(0.85, 0.95, 1.0, 1.0)
	esfera.material = mat_luz
	_luzinhas = CPUParticles3D.new()
	_luzinhas.name = "ParticulasLuz"
	_luzinhas.mesh = esfera
	_luzinhas.amount = 26
	_luzinhas.lifetime = 1.4
	_luzinhas.preprocess = 0.8
	_luzinhas.randomness = 0.7
	_luzinhas.local_coords = false
	_luzinhas.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_luzinhas.emission_ring_axis = Vector3.UP
	_luzinhas.emission_ring_radius = raio_protecao * 0.85
	_luzinhas.emission_ring_inner_radius = 0.15
	_luzinhas.emission_ring_height = 0.3
	_luzinhas.direction = Vector3.UP
	_luzinhas.spread = 14.0
	_luzinhas.initial_velocity_min = 0.45
	_luzinhas.initial_velocity_max = 1.05
	_luzinhas.gravity = Vector3(0.0, 0.25, 0.0)
	_luzinhas.scale_amount_min = 0.6
	_luzinhas.scale_amount_max = 1.5
	var rampa_luz := Gradient.new()
	rampa_luz.set_color(0, Color(0.80, 0.95, 1.0, 1.0))
	rampa_luz.set_color(1, Color(0.75, 0.65, 1.0, 0.0))
	_luzinhas.color_ramp = rampa_luz
	_luzinhas.position = Vector3(0.0, 0.1, 0.0)
	_luzinhas.emitting = false
	add_child(_luzinhas)


func _montar_luz() -> void:
	_luz = OmniLight3D.new()
	_luz.name = "LuzCoroa"
	_luz.light_color = cor_principal.lerp(cor_secundaria, 0.35)
	_luz.light_energy = 0.85
	_luz.omni_range = raio_protecao * 1.5
	_luz.position = Vector3(0.0, 1.2, 0.0)
	add_child(_luz)


# --- Defesa, projéteis, inimigos e puzzles ------------------------------------------------------

func _atualizar_protecao() -> void:
	if not is_inside_tree():
		return
	for no: Node in get_tree().get_nodes_in_group("players"):
		if no.has_method("set_crown_protected"):
			no.call("set_crown_protected", _ativa and protege_ponto((no as Node3D).global_position))


func _limpar_protecao() -> void:
	if not is_inside_tree():
		return
	for no: Node in get_tree().get_nodes_in_group("players"):
		if no.has_method("set_crown_protected"):
			no.call("set_crown_protected", false)


func _processar_sobreposicoes() -> void:
	if _area == null:
		return
	var info_puzzle: Dictionary = {
		"heavy": false, "ranged": true, "wave_heavy": false, "pulse": true,
		"crystal_crown": true, "dano_base": 0.0, "damage_multiplier": 1.0,
		"source": dono, "origem": global_position,
	}
	var vistos: Dictionary = {}
	var candidatos: Array[Node] = []
	for no: Node in _area.get_overlapping_bodies():
		candidatos.append(no)
	for no: Node in _area.get_overlapping_areas():
		candidatos.append(no)
	if is_inside_tree():
		for no: Node in get_tree().get_nodes_in_group("enemy_projectiles"):
			candidatos.append(no)
	for no: Node in candidatos:
		if no == null or not is_instance_valid(no) or no == self or no == dono:
			continue
		var id: int = no.get_instance_id()
		if vistos.has(id):
			continue
		vistos[id] = true
		if _e_projetil_inimigo(no):
			_neutralizar_projetil(no)
		elif _e_inimigo(no):
			_atingir_invasor(no)
		elif no.has_method("apply_hit"):
			# Puzzles: ativa RangedTarget e quebra DestructibleProp dentro do raio (idempotente).
			no.call("apply_hit", info_puzzle)


func _camada(no: Node) -> int:
	if no is CollisionObject3D:
		return (no as CollisionObject3D).collision_layer
	return 0


func _e_projetil_inimigo(no: Node) -> bool:
	# Nunca bloqueia jogadores nem os tiros do próprio Bram/Lyra (PlayerAttacks = layer 8).
	if no.is_in_group("players") or no.has_method("set_crown_protected") or no.is_in_group("player_attacks"):
		return false
	if no is AttackProjectile:
		return false
	if no.is_in_group("enemy_projectiles"):
		return true
	return (_camada(no) & CAMADA_ATAQUE_INIMIGO) != 0


func _e_inimigo(no: Node) -> bool:
	if no.is_in_group("players") or no.has_method("set_crown_protected"):
		return false
	if no.is_in_group("enemies"):
		return true
	if (_camada(no) & CAMADA_INIMIGOS) != 0:
		return true
	return no.has_method("take_damage") or no.has_method("apply_knockback")


func _neutralizar_projetil(proj: Node) -> void:
	var pos: Vector3 = global_position + Vector3(0.0, 1.0, 0.0)
	if proj is Node3D:
		pos = (proj as Node3D).global_position
	# A coleta por grupo pega projéteis do mapa inteiro; só quebra o que toca a barreira.
	if not _toca_coroa(pos):
		return
	var id: int = proj.get_instance_id()
	if _neutralizados.has(id):
		return
	if _neutralizados.size() > 64:
		_neutralizados.clear()
	_neutralizados[id] = true
	_impacto_fogo_no_cristal(pos)
	if proj.has_method("neutralizar"):
		proj.call("neutralizar")
	else:
		proj.queue_free()


func _toca_coroa(pos: Vector3) -> bool:
	if not _ativa and not _encerrando:
		return false
	var dif: Vector3 = pos - global_position
	var dist_xz: float = Vector2(dif.x, dif.z).length()
	return dist_xz <= raio_protecao + 0.35 and dif.y >= -0.6 and dif.y <= ALTURA_PROTECAO + 0.6


## Tiro inimigo quebrando no cristal mais próximo: brasas laranja + estilhaço/flash branco-ciano
## no cristal + mini anel de onda de choque na borda do círculo + leve tremor de câmera.
func _impacto_fogo_no_cristal(pos: Vector3) -> void:
	var pai: Node = get_parent()
	if pai != null:
		PuzzleFx.criar_explosao(pai, pos, Color(1.0, 0.55, 0.15), 14, 3.4, 0.07, 0.42)
		PuzzleFx.criar_explosao(pai, pos, Color(1.0, 0.92, 0.6), 7, 2.4, 0.05, 0.3)
		VfxHelper.flash_brilho(pai, pos, Color(1.0, 0.86, 0.55), 1.6, 0.16)
		VfxHelper.flash_luz(pai, pos, Color(1.0, 0.7, 0.4), 2.4, 2.8, 0.16)
	SfxManager.tocar(&"coroa_quebra", -2.0, randf_range(0.92, 1.08))
	var cristal: Node3D = _cristal_mais_proximo(pos)
	var ponto_cristal: Vector3 = pos
	if cristal != null:
		ponto_cristal = cristal.global_position + Vector3(0.0, 0.25, 0.0)
	_flash_cristal(ponto_cristal)
	_onda_choque_borda(pos)
	if is_inside_tree():
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam is CoopCamera:
			(cam as CoopCamera).screen_shake(0.08, 0.09)


func _cristal_mais_proximo(pos: Vector3) -> Node3D:
	var melhor: Node3D = null
	var melhor_d: float = INF
	for c: Node3D in _cristais:
		if c == null or not is_instance_valid(c):
			continue
		var d: float = c.global_position.distance_squared_to(pos)
		if d < melhor_d:
			melhor_d = d
			melhor = c
	return melhor


func _flash_cristal(pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var raiz := Node3D.new()
	raiz.name = "ImpactoProjetil"
	get_parent().add_child(raiz)
	raiz.global_position = pos
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.86, 0.98, 1.0, 0.95)
	var estilhaco := MeshInstance3D.new()
	estilhaco.mesh = CrystalVisual.criar_malha_lanca(0.11, 0.5, 0.34, 0.16, 6)
	estilhaco.material_override = mat
	estilhaco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	estilhaco.position = Vector3(0.0, -0.25, 0.0)
	raiz.add_child(estilhaco)
	var flash := OmniLight3D.new()
	flash.light_color = Color(0.78, 0.95, 1.0)
	flash.light_energy = 4.5
	flash.omni_range = 4.5
	flash.shadow_enabled = false
	raiz.add_child(flash)
	raiz.scale = Vector3.ONE * 0.35
	var t := raiz.create_tween().set_parallel(true)
	t.tween_property(raiz, "scale", Vector3.ONE * 1.25, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(mat, "albedo_color:a", 0.0, 0.24)
	t.tween_property(flash, "light_energy", 0.0, 0.2)
	t.chain().tween_callback(raiz.queue_free)


func _onda_choque_borda(pos: Vector3) -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var dif: Vector3 = pos - global_position
	dif.y = 0.0
	if dif.length_squared() < 0.0001:
		dif = Vector3(0.0, 0.0, 1.0)
	var borda: Vector3 = global_position + dif.normalized() * raio_protecao + Vector3(0.0, 0.06, 0.0)
	var anel := MeshInstance3D.new()
	anel.name = "OndaChoque"
	anel.mesh = CrystalVisual.criar_malha_aro(1.0, 0.14, 0.035, 24)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(0.86, 0.97, 1.0, 0.85)
	anel.material_override = mat
	anel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(anel)
	anel.global_position = borda
	anel.scale = Vector3.ONE * 0.2
	var t := anel.create_tween().set_parallel(true)
	t.tween_property(anel, "scale", Vector3.ONE * 0.95, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(mat, "albedo_color:a", 0.0, 0.28)
	t.chain().tween_callback(anel.queue_free)


func _atingir_invasor(alvo: Node) -> void:
	var no3d: Node3D = alvo as Node3D
	if no3d == null or not protege_ponto(no3d.global_position):
		return
	var id: int = alvo.get_instance_id()
	if _ultimo_golpe.has(id) and _tempo - float(_ultimo_golpe[id]) < crystal_crown_hit_interval:
		return
	if _ultimo_golpe.size() > 64:
		_ultimo_golpe.clear()
	_ultimo_golpe[id] = _tempo
	var info: Dictionary = {
		"heavy": false, "ranged": true, "wave_heavy": false, "crystal_crown": true,
		"damage_multiplier": 1.0, "dano_base": crystal_crown_damage,
		"source": dono, "origem": global_position,
	}
	if alvo.has_method("take_damage"):
		alvo.call("take_damage", crystal_crown_damage * GameState.get_multiplicador_dano(), info)
	if alvo.has_method("apply_knockback"):
		alvo.call("apply_knockback", global_position, crystal_crown_knockback)


# --- Texturas procedurais ----------------------------------------------------------------------

static func _obter_textura_selo() -> ImageTexture:
	if _textura_selo == null:
		_textura_selo = _gerar_textura_selo()
	return _textura_selo


## Círculo mágico discreto: anéis finos, 8 runas em losango e linhas internas suaves.
static func _gerar_textura_selo() -> ImageTexture:
	var n: int = TAMANHO_TEXTURA
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 1.0, 1.0, 0.0))
	var c := Vector2(float(n) * 0.5, float(n) * 0.5)
	var metade: float = float(n) * 0.5
	_desenhar_anel(img, c, metade * 0.96, 2.2, 0.95, n)
	_desenhar_anel(img, c, metade * 0.90, 1.0, 0.55, n)
	_desenhar_anel(img, c, metade * 0.62, 1.6, 0.70, n)
	_desenhar_anel(img, c, metade * 0.24, 1.2, 0.60, n)
	for i: int in range(8):
		var a: float = TAU * float(i) / 8.0
		var dir := Vector2(cos(a), sin(a))
		var p: Vector2 = c + dir * (metade * 0.76)
		_desenhar_losango(img, p, 7.5, 4.2, a, 0.9, n)
		_desenhar_segmento(img, c + dir * (metade * 0.63), c + dir * (metade * 0.70), 0.8, 0.5, n)
		_desenhar_segmento(img, c + dir * (metade * 0.82), c + dir * (metade * 0.89), 0.8, 0.5, n)
	# Hexagrama estilizado bem suave no interior.
	for base: float in [0.0, PI / 3.0]:
		for k: int in range(3):
			var a1: float = base + TAU * float(k) / 3.0
			var a2: float = base + TAU * float(k + 1) / 3.0
			var r2: float = metade * 0.60
			_desenhar_segmento(img, c + Vector2(cos(a1), sin(a1)) * r2, c + Vector2(cos(a2), sin(a2)) * r2, 0.8, 0.26, n)
	return ImageTexture.create_from_image(img)


static func _obter_textura_nuvem() -> ImageTexture:
	if _textura_nuvem == null:
		var n: int = 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var c := Vector2(float(n) * 0.5, float(n) * 0.5)
		for y: int in range(n):
			for x: int in range(n):
				var d: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(c) / (float(n) * 0.5)
				var a: float = clampf(1.0 - d, 0.0, 1.0)
				a = a * a * (3.0 - 2.0 * a)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
		_textura_nuvem = ImageTexture.create_from_image(img)
	return _textura_nuvem


static func _pintar_pixel(img: Image, x: int, y: int, alpha: float, n: int) -> void:
	if x < 0 or y < 0 or x >= n or y >= n:
		return
	if alpha > img.get_pixel(x, y).a:
		img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0)))


static func _pintar_disco(img: Image, centro: Vector2, raio: float, alpha: float, n: int) -> void:
	var x0: int = maxi(0, int(floor(centro.x - raio - 1.0)))
	var x1: int = mini(n - 1, int(ceil(centro.x + raio + 1.0)))
	var y0: int = maxi(0, int(floor(centro.y - raio - 1.0)))
	var y1: int = mini(n - 1, int(ceil(centro.y + raio + 1.0)))
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var d: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(centro)
			var t: float = clampf(raio + 0.5 - d, 0.0, 1.0)
			if t > 0.0:
				_pintar_pixel(img, x, y, alpha * t, n)


static func _desenhar_anel(img: Image, c: Vector2, r: float, espessura: float, alpha: float, n: int) -> void:
	var lim: float = r + espessura + 1.0
	var x0: int = maxi(0, int(floor(c.x - lim)))
	var x1: int = mini(n - 1, int(ceil(c.x + lim)))
	var y0: int = maxi(0, int(floor(c.y - lim)))
	var y1: int = mini(n - 1, int(ceil(c.y + lim)))
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var d: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(c)
			var t: float = clampf(espessura * 0.5 + 0.6 - absf(d - r), 0.0, 1.0)
			if t > 0.0:
				_pintar_pixel(img, x, y, alpha * t, n)


static func _desenhar_segmento(img: Image, a: Vector2, b: Vector2, espessura: float, alpha: float, n: int) -> void:
	var passos: int = maxi(1, int(a.distance_to(b) / 0.7))
	for i: int in range(passos + 1):
		_pintar_disco(img, a.lerp(b, float(i) / float(passos)), espessura, alpha, n)


static func _desenhar_losango(img: Image, centro: Vector2, meia_largura: float, meia_altura: float, angulo: float, alpha: float, n: int) -> void:
	var u: Vector2 = Vector2(cos(angulo), sin(angulo))
	var v: Vector2 = Vector2(-sin(angulo), cos(angulo))
	var pontos: Array[Vector2] = [
		centro + u * meia_largura,
		centro + v * meia_altura,
		centro - u * meia_largura,
		centro - v * meia_altura,
	]
	for i: int in range(4):
		_desenhar_segmento(img, pontos[i], pontos[(i + 1) % 4], 0.8, alpha, n)
