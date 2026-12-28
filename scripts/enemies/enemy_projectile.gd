class_name EnemyProjectile
extends Area3D
## Projétil de FOGO dos inimigos à distância (mago/arqueiro): núcleo branco-amarelo, aura laranja
## aditiva, rastro curto de brasas e OmniLight quente. Dá dano ao jogador ao acertar, atravessa
## jogadores em estado fantasma (camada 0) e fica no grupo "enemy_projectiles" + camada de ataques
## inimigos (16) para a Coroa de Cristais da Lyra explodir o tiro contra o cristal.

const GRUPO: StringName = &"enemy_projectiles"
const CAMADA_ATAQUE_INIMIGO: int = 1 << 4
const MASCARA_PROJETIL: int = 1 | 2  # World | Players
const COR_FOGO: Color = Color(1.0, 0.52, 0.12)
const COR_NUCLEO: Color = Color(1.0, 0.96, 0.72)
const COR_BRASA: Color = Color(1.0, 0.62, 0.2)

@export var dano: int = 1
@export var velocidade: float = 9.5
@export var alcance: float = 18.0
@export var raio: float = 0.17
@export var cor: Color = COR_FOGO
@export var cor_nucleo: Color = COR_NUCLEO

var _direcao: Vector3 = Vector3.FORWARD
var _origem: Vector3 = Vector3.ZERO
var _distancia: float = 0.0
var _ativa: bool = false
var _luz: OmniLight3D
var _luz_base: float = 2.2


func _ready() -> void:
	add_to_group(GRUPO)
	collision_layer = CAMADA_ATAQUE_INIMIGO
	collision_mask = MASCARA_PROJETIL
	monitoring = true
	monitorable = true
	var forma := CollisionShape3D.new()
	forma.name = "Colisao"
	var esfera := SphereShape3D.new()
	esfera.radius = raio
	forma.shape = esfera
	add_child(forma)
	body_entered.connect(_on_body_entered)
	_montar_visual()


## Visual de chama reutilizável: aura laranja + núcleo branco-amarelo + luz quente.
## Usado no projétil e na carga do telegrafo do mago (que só cresce em escala).
static func criar_chama(cor_aura: Color, cor_nucleo_chama: Color, raio_base: float, energia_luz: float) -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "Chama"
	for parte: Array in [
		["Aura", raio_base * 1.9, cor_aura, 0.65, 1.0],
		["Nucleo", raio_base * 0.85, cor_nucleo_chama, 1.0, 0.0],
	]:
		var mi := MeshInstance3D.new()
		mi.name = str(parte[0])
		var esfera := SphereMesh.new()
		esfera.radius = float(parte[1])
		esfera.height = float(parte[1]) * 2.0
		esfera.radial_segments = 12
		esfera.rings = 6
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color((parte[2] as Color).r, (parte[2] as Color).g, (parte[2] as Color).b, float(parte[3]))
		if float(parte[3]) < 0.999:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		esfera.material = mat
		mi.mesh = esfera
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(mi)
	var luz := OmniLight3D.new()
	luz.name = "LuzQuente"
	luz.light_color = Color(1.0, 0.62, 0.28)
	luz.light_energy = energia_luz
	luz.omni_range = 3.2
	luz.shadow_enabled = false
	raiz.add_child(luz)
	return raiz


func _montar_visual() -> void:
	var chama: Node3D = criar_chama(cor, cor_nucleo, raio, 2.2)
	chama.name = "ChamaOrbe"
	var aura: MeshInstance3D = chama.get_node_or_null("Aura") as MeshInstance3D
	if aura != null:
		aura.scale = Vector3(1.0, 1.0, 2.3)
	var nucleo: MeshInstance3D = chama.get_node_or_null("Nucleo") as MeshInstance3D
	if nucleo != null:
		nucleo.scale = Vector3(1.0, 1.0, 2.6)
	add_child(chama)
	_luz = chama.get_node_or_null("LuzQuente") as OmniLight3D
	if _luz != null:
		_luz_base = _luz.light_energy
	_montar_rastro()


## Rastro curto de brasas/faíscas que ficam para trás enquanto o fogo voa.
func _montar_rastro() -> void:
	var particulas := CPUParticles3D.new()
	particulas.name = "Brasas"
	particulas.amount = 22
	particulas.lifetime = 0.38
	particulas.local_coords = false
	particulas.emitting = true
	particulas.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particulas.emission_sphere_radius = raio * 0.8
	# O projétil mira com -Z para frente (Basis.looking_at), então as brasas saem para +Z (para trás).
	particulas.direction = Vector3(0.0, 0.0, 1.0)
	particulas.spread = 38.0
	particulas.gravity = Vector3(0.0, 1.4, 0.0)
	particulas.initial_velocity_min = 0.5
	particulas.initial_velocity_max = 1.8
	particulas.scale_amount_min = 0.045
	particulas.scale_amount_max = 0.11
	particulas.damping_min = 1.0
	particulas.damping_max = 2.0
	var gradiente := Gradient.new()
	gradiente.set_color(0, Color(1.0, 0.9, 0.55, 0.95))
	gradiente.set_color(1, Color(0.85, 0.2, 0.05, 0.0))
	gradiente.add_point(0.45, COR_BRASA)
	particulas.color_ramp = gradiente
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	# Brilho redondo macio com textura procedural (o antigo quad transparente virava um quadrado).
	quad.material = VfxHelper.material_textura(VfxHelper.textura_brilho(), Color(1.0, 0.72, 0.32, 0.9), true, true)
	particulas.mesh = quad
	particulas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particulas)


func configurar(origem: Vector3, direcao: Vector3, vel: float = -1.0, dist: float = -1.0) -> void:
	_origem = origem
	_direcao = direcao.normalized() if direcao.length_squared() > 0.0001 else Vector3.FORWARD
	if vel > 0.0:
		velocidade = vel
	if dist > 0.0:
		alcance = dist
	global_position = origem
	global_basis = Basis.looking_at(_direcao, Vector3.UP)
	_ativa = true


func _physics_process(delta: float) -> void:
	if not _ativa:
		return
	if _jogo_pausado():
		return
	var passo: float = velocidade * delta
	global_position += _direcao * passo
	_distancia += passo
	if _luz != null:
		_luz.light_energy = _luz_base * (0.85 + 0.2 * sin(_distancia * 6.0))
	if _distancia >= alcance or global_position.y < -9.0:
		_dissipar()


func _on_body_entered(corpo: Node3D) -> void:
	if not _ativa:
		return
	if corpo is PlayerController:
		var jogador := corpo as PlayerController
		if jogador.esta_em_bolha():
			return
		_ativa = false
		jogador.take_damage(dano, {
			"origem": _origem, "direcao": _direcao, "forca_empurrao": 4.5,
			"projetil": true,
		})
		_explodir_fogo()
		return
	# Cenário: dissipa no impacto.
	_ativa = false
	_explodir_fogo()


## Chamado pela Coroa de Cristais da Lyra ao quebrar o tiro contra o cristal:
## explosão curta de brasas/faíscas laranja (o flash no cristal e a onda ficam com a Coroa).
func neutralizar() -> void:
	_ativa = false
	_explodir_fogo()


func _dissipar() -> void:
	_ativa = false
	queue_free()


func _explodir_fogo() -> void:
	var pai: Node = get_parent()
	if pai != null:
		PuzzleFx.criar_explosao(pai, global_position, cor, 14, 3.0, 0.07, 0.45)
		PuzzleFx.criar_explosao(pai, global_position, cor_nucleo, 6, 2.0, 0.05, 0.3)
		VfxHelper.flash_brilho(pai, global_position, cor_nucleo, 1.1, 0.14)
		VfxHelper.explosao(pai, global_position, Color(0.55, 0.42, 0.36, 0.7), 5, 1.4, 0.34, 0.42, &"nuvem", Vector3.UP, 90.0, 0.4)
	SfxManager.tocar(&"acerto_leve", -4.0, 0.85)
	queue_free()


func _jogo_pausado() -> bool:
	if not is_inside_tree():
		return true
	var arena: Node = get_tree().get_first_node_in_group("arena")
	if arena == null:
		return false
	if arena.has_method("is_titulo_ativo") and bool(arena.call("is_titulo_ativo")):
		return true
	return arena.has_method("is_game_over") and bool(arena.call("is_game_over"))
