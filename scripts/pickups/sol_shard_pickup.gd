class_name SolShardPickup
extends Area3D
## Coin: moeda dourada real (assets/props/gltf/coin.gltf) em pé, girando e flutuando leve. Dá um
## quique inicial no chão sem atravessar, é atraída por um jogador vivo num raio curto e soma
## `valor` Coins em GameState.coins. `valor >= 5` vira uma moeda maior e mais brilhante.
## (Nome de classe mantido por compatibilidade com quem já instanciava SolShardPickup.)

const ALTURA: float = 0.58
const GRAVIDADE_POP: float = 11.0
const VELOCIDADE_GIRO: float = 3.2
const RESTITUICAO: float = 0.45
const ESCALA_MOEDA: float = 1.85
const MODELO_MOEDA: PackedScene = preload("res://assets/props/gltf/coin.gltf")
const COR_COIN: Color = Color(1.0, 0.8, 0.24)
const COR_BRILHO: Color = Color(1.0, 0.93, 0.58)

@export var valor: int = 1
## Altura (m) do quique inicial.
@export var pop_inicial: float = 0.55
## Raio (m) em que um jogador vivo começa a atrair a Coin.
@export var raio_ima: float = 2.7
@export var raio_coleta: float = 0.72
@export var velocidade_ima: float = 6.5

var _pivo: Node3D
var _malha: Node3D
var _halo: MeshInstance3D
var _halo_material: StandardMaterial3D
var _luz: OmniLight3D
var _coletado: bool = false
var _tempo: float = 0.0
var _pop_altura: float = 0.0
var _pop_vel: float = 0.0


func _ready() -> void:
	add_to_group("sol_shard")
	add_to_group("coins")
	collision_layer = 0
	collision_mask = 2  # Players
	monitoring = true
	monitorable = false
	_pop_vel = sqrt(2.0 * GRAVIDADE_POP * maxf(pop_inicial * randf_range(0.8, 1.25), 0.0))
	var forma := CollisionShape3D.new()
	forma.name = "Coleta"
	var esfera := SphereShape3D.new()
	esfera.radius = raio_coleta
	forma.shape = esfera
	forma.position = Vector3(0.0, ALTURA, 0.0)
	add_child(forma)
	_montar_visual()


func _montar_visual() -> void:
	var maior: bool = valor >= 5
	_pivo = Node3D.new()
	_pivo.name = "Pivo"
	_pivo.position = Vector3(0.0, ALTURA, 0.0)
	add_child(_pivo)
	_malha = MODELO_MOEDA.instantiate() as Node3D
	if _malha != null:
		_malha.name = "Moeda"
		# O coin.gltf é deitado (plano XZ); girar em X o deixa em pé, de face para a câmera.
		_malha.rotation.x = PI * 0.5
		_malha.scale = Vector3.ONE * (ESCALA_MOEDA * (1.22 if maior else 1.0))
		_pivo.add_child(_malha)
	# Halo dourado suave (textura macia do VfxHelper) para destacar a moeda no chão.
	_halo_material = VfxHelper.material_textura(VfxHelper.textura_brilho(), Color(COR_BRILHO.r, COR_BRILHO.g, COR_BRILHO.b, 0.42 if not maior else 0.55), true, true)
	var quad := QuadMesh.new()
	var tam_halo: float = 1.15 if maior else 0.9
	quad.size = Vector2(tam_halo, tam_halo)
	quad.material = _halo_material
	_halo = MeshInstance3D.new()
	_halo.name = "Halo"
	_halo.mesh = quad
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.position = Vector3(0.0, ALTURA, 0.0)
	add_child(_halo)
	_luz = OmniLight3D.new()
	_luz.name = "BrilhoCoin"
	_luz.light_color = COR_BRILHO
	_luz.light_energy = 0.85 if maior else 0.6
	_luz.omni_range = 2.0 if maior else 1.6
	_luz.position = Vector3(0.0, ALTURA + 0.1, 0.0)
	add_child(_luz)


func _physics_process(delta: float) -> void:
	if _coletado:
		return
	_tempo += delta
	_atualizar_quique(delta)
	if _pivo != null:
		_pivo.rotation.y = _tempo * VELOCIDADE_GIRO
		var flutuar: float = 0.06 * sin(_tempo * 2.6) if _pop_vel == 0.0 and _pop_altura == 0.0 else 0.0
		_pivo.position.y = ALTURA + _pop_altura + flutuar
		_pivo.scale = Vector3.ONE * (1.0 + 0.05 * sin(_tempo * 4.0))
	if _luz != null:
		_luz.light_energy = 0.55 + 0.18 * sin(_tempo * 5.0)
	if _halo_material != null:
		_halo_material.albedo_color.a = 0.34 + 0.1 * sin(_tempo * 4.0)
	var alvo: PlayerController = _jogador_mais_proximo()
	if alvo == null:
		return
	var dif: Vector3 = alvo.global_position - global_position
	dif.y = 0.0
	var dist: float = dif.length()
	if dist <= raio_coleta:
		_coletar()
		return
	# Atração magnética suave só na horizontal: a moeda desliza até o jogador sem sair do chão.
	var peso: float = 1.0 - clampf(dist / raio_ima, 0.0, 1.0)
	var passo: float = minf(velocidade_ima * (0.35 + peso) * delta, dist)
	global_position += dif.normalized() * passo


## Quique no chão: perde energia a cada toque e para (nunca atravessa o piso).
func _atualizar_quique(delta: float) -> void:
	if _pop_vel == 0.0 and _pop_altura <= 0.0:
		return
	_pop_altura += _pop_vel * delta
	_pop_vel -= GRAVIDADE_POP * delta
	if _pop_altura <= 0.0:
		_pop_altura = 0.0
		if _pop_vel < -2.2:
			_pop_vel = -_pop_vel * RESTITUICAO
		else:
			_pop_vel = 0.0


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
	var quantidade: int = maxi(valor, 1)
	GameState.add_coins(quantidade)
	# Flash dourado macio + faíscas redondas + "+N" flutuante e plim com tom subindo em sequência.
	var pai: Node = get_parent()
	var centro: Vector3 = global_position + Vector3(0.0, ALTURA, 0.0)
	if pai != null and pai.is_inside_tree():
		VfxHelper.flash_brilho(pai, centro, COR_BRILHO, 1.25, 0.2)
		VfxHelper.flash_luz(pai, centro, COR_BRILHO, 1.8, 2.2, 0.18)
		VfxHelper.fagulhas_espiral(pai, centro, COR_BRILHO, 8, 0.16, 1.7, 0.45, 3.0)
		VfxHelper.explosao(pai, centro, COR_BRILHO, 8, 2.2, 0.16, 0.32, &"brilho")
		VfxHelper.numero(pai, centro + Vector3(0.0, 0.35, 0.0), "+%d" % quantidade, COR_BRILHO, 0.9)
	SfxManager.tocar(&"lasca", 0.0, 1.0 if quantidade < 5 else 0.8)
	queue_free()
