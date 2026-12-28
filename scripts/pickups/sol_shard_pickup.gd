class_name SolShardPickup
extends Area3D
## Lasca de Sol: cristal dourado pequeno flat-shaded que gira, dá um pulo inicial suave (pop) e é
## atraído por um jogador vivo num raio de ~2,5 m. Ao coletar soma em GameState.lascas_de_sol.

const ALTURA: float = 0.55
const GRAVIDADE_POP: float = 9.5
const VELOCIDADE_GIRO: float = 2.8
const COR_LASCA: Color = Color(1.0, 0.72, 0.16)
const COR_BRILHO: Color = Color(1.0, 0.92, 0.52)

@export var valor: int = 1
## Altura (m) do pulo inicial suave.
@export var pop_inicial: float = 0.42
## Raio (m) em que um jogador vivo começa a atrair a lasca.
@export var raio_ima: float = 2.5
@export var raio_coleta: float = 0.62
@export var velocidade_ima: float = 5.5

var _malha: MeshInstance3D
var _luz: OmniLight3D
var _coletado: bool = false
var _tempo: float = 0.0
var _pop_altura: float = 0.0
var _pop_vel: float = 0.0


func _ready() -> void:
	add_to_group("sol_shard")
	collision_layer = 0
	collision_mask = 2  # Players
	monitoring = true
	monitorable = false
	_pop_vel = sqrt(2.0 * GRAVIDADE_POP * maxf(pop_inicial * randf_range(0.85, 1.15), 0.0))
	var forma := CollisionShape3D.new()
	forma.name = "Coleta"
	var esfera := SphereShape3D.new()
	esfera.radius = raio_coleta
	forma.shape = esfera
	forma.position = Vector3(0.0, ALTURA, 0.0)
	add_child(forma)
	_montar_visual()


func _montar_visual() -> void:
	_malha = MeshInstance3D.new()
	_malha.name = "Lasca"
	_malha.mesh = CrystalVisual.criar_malha_gema(0.10, 0.28, 6)
	_malha.material_override = CrystalVisual.criar_material_cristal(COR_LASCA, COR_BRILHO, CrystalVisual.EMISSAO_MAX)
	_malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_malha.position = Vector3(0.0, ALTURA, 0.0)
	add_child(_malha)
	_luz = OmniLight3D.new()
	_luz.name = "BrilhoLasca"
	_luz.light_color = COR_BRILHO
	_luz.light_energy = 0.55
	_luz.omni_range = 1.6
	_luz.position = Vector3(0.0, ALTURA + 0.1, 0.0)
	add_child(_luz)


func _physics_process(delta: float) -> void:
	if _coletado:
		return
	_tempo += delta
	_atualizar_pop(delta)
	if _malha != null:
		_malha.rotation.y = _tempo * VELOCIDADE_GIRO
	if _luz != null:
		_luz.light_energy = 0.5 + 0.15 * sin(_tempo * 5.0)
	var alvo: PlayerController = _jogador_mais_proximo()
	if alvo == null:
		return
	var dif: Vector3 = alvo.global_position - global_position
	dif.y = 0.0
	var dist: float = dif.length()
	if dist <= raio_coleta:
		_coletar()
		return
	# Atração magnética suave só na horizontal: a lasca desliza até o jogador sem sair do chão.
	var peso: float = 1.0 - clampf(dist / raio_ima, 0.0, 1.0)
	var passo: float = minf(velocidade_ima * (0.35 + peso) * delta, dist)
	global_position += dif.normalized() * passo


func _atualizar_pop(delta: float) -> void:
	if _pop_vel <= 0.0 and _pop_altura <= 0.0:
		return
	_pop_altura += _pop_vel * delta
	_pop_vel -= GRAVIDADE_POP * delta
	if _pop_altura <= 0.0:
		_pop_altura = 0.0
		_pop_vel = 0.0
	if _malha != null:
		var balanco: float = 0.04 * sin(_tempo * 2.6)
		_malha.position.y = ALTURA + _pop_altura + balanco
		_malha.scale = Vector3.ONE * (1.0 + 0.05 * sin(_tempo * 4.0))


func _jogador_mais_proximo() -> PlayerController:
	if not is_inside_tree():
		return null
	var melhor: PlayerController = null
	var melhor_dist: float = raio_ima
	for no: Node in get_tree().get_nodes_in_group("players"):
		var jogador := no as PlayerController
		if jogador == null or not is_instance_valid(jogador) or not jogador.is_inside_tree():
			continue
		if jogador.esta_em_bolha() or jogador.get_hp() <= 0:
			continue
		var dif: Vector3 = jogador.global_position - global_position
		if absf(dif.y) > 2.6:
			continue
		dif.y = 0.0
		var dist: float = dif.length()
		if dist < melhor_dist:
			melhor = jogador
			melhor_dist = dist
	return melhor


func _coletar() -> void:
	if _coletado:
		return
	_coletado = true
	GameState.add_lascas(maxi(valor, 1))
	PuzzleFx.criar_explosao(get_parent(), global_position + Vector3(0.0, ALTURA, 0.0), COR_BRILHO, 8, 2.2, 0.05, 0.3)
	queue_free()
