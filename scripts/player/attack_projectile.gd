class_name AttackProjectile
extends Area3D
## Projétil dos ataques à distância: orbe da Lyra e virote real (arrow_crossbow) do Linki.
## Atinge corpos/áreas com apply_hit na layer Interactables/Enemies.

const CENA_SETA: PackedScene = preload("res://assets/models/kaykit_adventurers/Assets/gltf/arrow_crossbow.gltf")
const CAMADA_WORLD: int = 1 << 0
const ALTURA_PEITO_INIMIGO: float = 0.95

var _direcao: Vector3 = Vector3.FORWARD
var _velocidade: float = 20.0
var _alcance: float = 20.0
var _distancia: float = 0.0
var _dados: Dictionary = {}
var _ativo: bool = false
var _malha: MeshInstance3D
var _material: StandardMaterial3D
var _luz: OmniLight3D
var _brilho: MeshInstance3D
var _brilho_material: StandardMaterial3D
var _alvo_teleguiado: Node3D = null
var _forca_teleguiamento: float = 0.0
var _raio_splash: float = 0.0
var _halo: MeshInstance3D
var _rastro: CPUParticles3D


func _ready() -> void:
	_malha = MeshInstance3D.new()
	_malha.name = "Orbe"
	var esfera := SphereMesh.new()
	esfera.radius = 0.14
	esfera.height = 0.28
	esfera.radial_segments = 12
	esfera.rings = 6
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.albedo_color = Color(0.6, 0.85, 1.0)
	_material.emission_enabled = true
	_material.emission = Color(0.6, 0.85, 1.0)
	_material.emission_energy_multiplier = 1.2
	esfera.material = _material
	_malha.mesh = esfera
	_malha.scale = Vector3(1.0, 1.0, 3.2)
	_malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_malha)
	_luz = OmniLight3D.new()
	_luz.name = "Luz"
	_luz.light_color = Color(0.6, 0.85, 1.0)
	_luz.light_energy = 1.6
	_luz.omni_range = 3.0
	add_child(_luz)
	_montar_halo_e_rastro()
	body_entered.connect(_on_body_entered)


## Halo redondo macio + rastro de fagulhas do orbe (bola de fogo da Lyra); o virote do Linki
## esconde o orbe e este rastro em `_usar_visual_virote`.
func _montar_halo_e_rastro() -> void:
	var halo_mat: StandardMaterial3D = VfxHelper.material_textura(VfxHelper.textura_brilho(), Color(0.62, 0.86, 1.0, 0.75), true, true)
	var halo_quad := QuadMesh.new()
	halo_quad.size = Vector2(1.15, 1.15)
	halo_quad.material = halo_mat
	_halo = MeshInstance3D.new()
	_halo.name = "HaloOrbe"
	_halo.mesh = halo_quad
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)
	_rastro = CPUParticles3D.new()
	_rastro.name = "RastroOrbe"
	_rastro.amount = 18
	_rastro.lifetime = 0.32
	_rastro.local_coords = false
	_rastro.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_rastro.emission_sphere_radius = 0.07
	_rastro.direction = Vector3(0.0, 0.0, 1.0)
	_rastro.spread = 30.0
	_rastro.gravity = Vector3(0.0, 0.8, 0.0)
	_rastro.initial_velocity_min = 0.3
	_rastro.initial_velocity_max = 1.1
	_rastro.scale_amount_min = 0.5
	_rastro.scale_amount_max = 1.1
	var quad := QuadMesh.new()
	quad.size = Vector2(0.34, 0.34)
	quad.material = VfxHelper.material_textura(VfxHelper.textura_brilho(), Color.WHITE, true, true)
	_rastro.mesh = quad
	var rampa := Gradient.new()
	rampa.set_color(0, Color(0.75, 0.92, 1.0, 0.9))
	rampa.set_color(1, Color(0.45, 0.65, 1.0, 0.0))
	_rastro.color_ramp = rampa
	_rastro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rastro)


func configurar(direcao: Vector3, velocidade: float, cor: Color, alcance: float, dados: Dictionary, virote: bool = false) -> void:
	_direcao = direcao.normalized() if direcao.length_squared() > 0.0001 else Vector3.FORWARD
	_velocidade = velocidade
	_alcance = alcance
	_dados = dados
	if _material != null:
		_material.albedo_color = cor
		_material.emission = cor
	if _luz != null:
		_luz.light_color = cor
	if _halo != null and _halo.mesh is QuadMesh:
		var halo_mat: Material = (_halo.mesh as QuadMesh).material
		if halo_mat is StandardMaterial3D:
			(halo_mat as StandardMaterial3D).albedo_color = Color(cor.r, cor.g, cor.b, 0.75)
	if virote:
		_usar_visual_virote(cor)
	global_basis = Basis.looking_at(_direcao, Vector3.UP)
	_ativo = true


## Teleguiamento: corrige a direção a cada quadro para o peito do alvo travado.
## `raio_splash` > 0 também atinge inimigos/RangedTargets num raio ao redor do impacto.
func configurar_teleguiamento(alvo: Node3D, forca: float, raio_splash: float = 0.0) -> void:
	_alvo_teleguiado = alvo
	_forca_teleguiamento = maxf(forca, 0.0)
	_raio_splash = maxf(raio_splash, 0.0)


func _atualizar_teleguiamento(delta: float) -> void:
	if _alvo_teleguiado == null or _forca_teleguiamento <= 0.0:
		return
	if not is_instance_valid(_alvo_teleguiado) or not _alvo_teleguiado.is_inside_tree():
		_alvo_teleguiado = null
		return
	if _alvo_teleguiado.has_method("esta_morto") and bool(_alvo_teleguiado.call("esta_morto")):
		_alvo_teleguiado = null
		return
	if _alvo_teleguiado.is_in_group("ranged_target") and bool(_alvo_teleguiado.get("is_active")):
		_alvo_teleguiado = null
		return
	var alvo_pos: Vector3 = _alvo_teleguiado.global_position + Vector3(0.0, 0.95, 0.0)
	var nova: Vector3 = alvo_pos - global_position
	if nova.length_squared() < 0.01:
		return
	nova = nova.normalized()
	var peso: float = clampf(_forca_teleguiamento * delta, 0.0, 1.0)
	var direcao_nova: Vector3 = _direcao.lerp(nova, peso)
	if direcao_nova.length_squared() < 0.0001:
		return
	_direcao = direcao_nova.normalized()
	global_basis = Basis.looking_at(_direcao, Vector3.UP)


## Troca o orbe pelo modelo real da flecha (ponta em +Z local → girado em Y para voar em -Z, a frente do projétil).
func _usar_visual_virote(cor: Color) -> void:
	if _malha != null:
		_malha.visible = false
	if _halo != null:
		_halo.queue_free()
		_halo = null
	if _rastro != null:
		_rastro.emitting = false
		_rastro.queue_free()
		_rastro = null
	var seta: Node3D = CENA_SETA.instantiate() as Node3D
	if seta != null:
		seta.name = "Virote"
		seta.rotation.y = PI
		seta.scale = Vector3.ONE * 1.2
		add_child(seta)
	_brilho_material = StandardMaterial3D.new()
	_brilho_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_brilho_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_brilho_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_brilho_material.albedo_color = Color(cor.r, cor.g, cor.b, 0.75)
	var esfera := SphereMesh.new()
	esfera.radius = 0.07
	esfera.height = 0.14
	esfera.radial_segments = 10
	esfera.rings = 5
	esfera.material = _brilho_material
	_brilho = MeshInstance3D.new()
	_brilho.name = "BrilhoPonta"
	_brilho.mesh = esfera
	_brilho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_brilho.position = Vector3(0.0, 0.0, -0.42)
	_brilho.scale = Vector3(0.8, 0.8, 3.2)
	add_child(_brilho)
	if _luz != null:
		_luz.light_energy = 2.2 if _dados.get("heavy", false) else 1.4
		_luz.omni_range = 3.6 if _dados.get("heavy", false) else 2.6


func _physics_process(delta: float) -> void:
	if not _ativo:
		return
	# Orbe/virote acertando a bolha do parceiro no Co-op revive com corações.
	if _acertar_bolha():
		return
	_atualizar_teleguiamento(delta)
	var passo: float = _velocidade * delta
	var anterior: Vector3 = global_position
	var proximo: Vector3 = anterior + _direcao * passo
	# Teleguiado some ao bater em parede (World), sem atravessar o cenário.
	if _forca_teleguiamento > 0.0 and _bateu_no_mundo(anterior, proximo):
		return
	global_position = proximo
	_distancia += passo
	if _distancia >= _alcance:
		_dissipar()


func _bateu_no_mundo(de: Vector3, ate: Vector3) -> bool:
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if espaco == null:
		return false
	var consulta := PhysicsRayQueryParameters3D.create(de, ate, CAMADA_WORLD)
	consulta.collide_with_areas = false
	var acerto: Dictionary = espaco.intersect_ray(consulta)
	if acerto.is_empty():
		return false
	global_position = acerto["position"] as Vector3
	_ativo = false
	PuzzleFx.criar_explosao(get_parent(), global_position, _cor(), 5, 2.6, 0.06, 0.3)
	queue_free()
	return true


func _cor() -> Color:
	return _material.albedo_color if _material != null else Color(1.0, 0.8, 0.4)


func _dano() -> float:
	return float(_dados.get("dano_base", 1.0)) * float(_dados.get("damage_multiplier", 1.0)) * GameState.get_multiplicador_dano()


func _on_body_entered(corpo: Node3D) -> void:
	if not _ativo:
		return
	_ativo = false
	_dados["direcao"] = _direcao
	_dados["posicao"] = global_position
	_atingir(corpo)
	_aplicar_splash(corpo)
	var pesado: bool = _dados.get("heavy", false)
	PuzzleFx.criar_explosao(get_parent(), global_position, _cor(), 10 if pesado else 5, 2.6, 0.06, 0.3)
	VfxHelper.flash_brilho(get_parent(), global_position, _cor().lerp(Color.WHITE, 0.4), 1.3 if pesado else 0.95, 0.15)
	VfxHelper.flash_luz(get_parent(), global_position, _cor(), 2.0, 2.6, 0.12)
	if _halo != null:
		SfxManager.tocar(&"acerto_leve", -3.0, 1.1)
	queue_free()


## Contrato duplo: puzzles/alvos usam apply_hit; inimigos/bosses usam take_damage(amount, info).
func _atingir(corpo: Node3D) -> void:
	if corpo.has_method("apply_hit"):
		corpo.apply_hit(_dados)
	if _dano() > 0.0 and corpo.has_method("take_damage"):
		corpo.take_damage(_dano(), _dados)
		if bool(_dados.get("heavy", false)):
			var fonte: Variant = _dados.get("source", null)
			if is_instance_valid(fonte) and fonte.has_method("notificar_acerto_pesado"):
				fonte.notificar_acerto_pesado()


## Impacto generoso: atinge também inimigos vivos e RangedTargets inativos perto do ponto de choque.
func _aplicar_splash(ignorar: Node3D) -> void:
	if _raio_splash <= 0.0 or not is_inside_tree():
		return
	var centro: Vector3 = global_position
	var vistos: Array[Node] = [ignorar]
	for grupo: String in ["ranged_target", "enemy", "enemies"]:
		for no in get_tree().get_nodes_in_group(grupo):
			var alvo := no as Node3D
			if alvo == null or vistos.has(alvo) or not is_instance_valid(alvo):
				continue
			vistos.append(alvo)
			if alvo.has_method("esta_morto") and bool(alvo.call("esta_morto")):
				continue
			if alvo.is_in_group("ranged_target") and bool(alvo.get("is_active")):
				continue
			if (alvo.global_position + Vector3(0.0, ALTURA_PEITO_INIMIGO, 0.0)).distance_to(centro) > _raio_splash:
				continue
			_atingir(alvo)


## Verdadeiro se o projétil encostou numa bolha (jogador em bolha) e o reviveu.
func _acertar_bolha() -> bool:
	if not is_inside_tree():
		return false
	for no in get_tree().get_nodes_in_group("players"):
		var jogador := no as PlayerController
		if jogador == null or not is_instance_valid(jogador) or not jogador.esta_em_bolha():
			continue
		if (jogador.global_position + Vector3(0.0, 0.75, 0.0)).distance_to(global_position) <= 0.85:
			jogador.reviver()
			_dissipar()
			return true
	return false


func _dissipar() -> void:
	_ativo = false
	queue_free()
