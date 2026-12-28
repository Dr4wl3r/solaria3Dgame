class_name PotionPickup
extends Area3D
## Poção de Cura dropada por inimigos e caixotes: frasco verde real (bottle_A_labeled_green.gltf)
## flutuando e girando, com halo esmeralda macio. Ao encostar num jogador vivo soma +1 em
## GameState.pocoes; se a bolsa já estiver cheia, cura +1 coração (e só some quando algo foi ganho).

const ALTURA: float = 0.62
const MODELO_FRASCO: PackedScene = preload("res://assets/props/gltf/bottle_A_labeled_green.gltf")
const COR_ESMERALDA: Color = Color(0.32, 0.95, 0.62)
const COR_BRILHO: Color = Color(0.62, 1.0, 0.8)

@export var escala_frasco: float = 1.1
@export var raio_coleta: float = 0.78

var _pivo: Node3D
var _halo_material: StandardMaterial3D
var _luz: OmniLight3D
var _tempo: float = 0.0
var _coletado: bool = false


func _ready() -> void:
	add_to_group("potion_pickup")
	collision_layer = 0
	collision_mask = 2  # Players
	monitoring = true
	monitorable = false
	var forma := CollisionShape3D.new()
	forma.name = "Coleta"
	var esfera := SphereShape3D.new()
	esfera.radius = raio_coleta
	forma.shape = esfera
	forma.position = Vector3(0.0, ALTURA, 0.0)
	add_child(forma)
	_montar_visual()


func _montar_visual() -> void:
	_pivo = Node3D.new()
	_pivo.name = "Pivo"
	_pivo.position = Vector3(0.0, ALTURA, 0.0)
	add_child(_pivo)
	var frasco: Node3D = MODELO_FRASCO.instantiate() as Node3D
	if frasco != null:
		frasco.name = "Frasco"
		frasco.scale = Vector3.ONE * escala_frasco
		frasco.position = Vector3(0.0, -0.36, 0.0)
		_pivo.add_child(frasco)
	_halo_material = VfxHelper.material_textura(VfxHelper.textura_brilho(), Color(COR_BRILHO.r, COR_BRILHO.g, COR_BRILHO.b, 0.46), true, true)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.25, 1.25)
	quad.material = _halo_material
	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	halo.mesh = quad
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.position = Vector3(0.0, ALTURA, 0.0)
	add_child(halo)
	_luz = OmniLight3D.new()
	_luz.name = "BrilhoPocao"
	_luz.light_color = COR_ESMERALDA
	_luz.light_energy = 0.8
	_luz.omni_range = 2.0
	_luz.position = Vector3(0.0, ALTURA + 0.1, 0.0)
	add_child(_luz)


func _process(delta: float) -> void:
	if _coletado:
		return
	_tempo += delta
	if _pivo != null:
		_pivo.rotation.y = _tempo * 1.6
		_pivo.position.y = ALTURA + 0.09 * sin(_tempo * 2.6)
		_pivo.scale = Vector3.ONE * (1.0 + 0.04 * sin(_tempo * 4.0))
	if _luz != null:
		_luz.light_energy = 0.7 + 0.2 * sin(_tempo * 5.0)
	if _halo_material != null:
		_halo_material.albedo_color.a = 0.36 + 0.1 * sin(_tempo * 4.0)


func _physics_process(_delta: float) -> void:
	if _coletado:
		return
	for corpo in get_overlapping_bodies():
		var jogador := corpo as PlayerController
		if jogador == null or not is_instance_valid(jogador):
			continue
		if jogador.esta_em_bolha() or jogador.get_hp() <= 0:
			continue
		_coletar(jogador)
		return


func _coletar(jogador: PlayerController) -> void:
	if _coletado:
		return
	var texto: String = ""
	if GameState.pocoes < GameState.max_pocoes:
		if GameState.add_pocao(1):
			texto = "+1 Poção"
	if texto.is_empty() and jogador.get_hp() < jogador.get_max_hp():
		# Bolsa cheia: o frasco vira +1 coração para quem pegou.
		jogador.heal(1)
		texto = "+1 Coração"
	if texto.is_empty():
		# Time cheio de poções e jogador com vida cheia: espera alguém precisar.
		return
	_coletado = true
	var pai: Node = get_parent()
	var centro: Vector3 = global_position + Vector3(0.0, ALTURA, 0.0)
	if pai != null and pai.is_inside_tree():
		VfxHelper.flash_brilho(pai, centro, COR_BRILHO, 1.2, 0.2)
		VfxHelper.flash_luz(pai, centro, COR_ESMERALDA, 2.0, 2.4, 0.2)
		VfxHelper.fagulhas_espiral(pai, centro, COR_BRILHO, 12, 0.22, 1.8, 0.55, 4.0)
		VfxHelper.numero(pai, centro + Vector3(0.0, 0.4, 0.0), texto, COR_BRILHO, 0.95)
	SfxManager.tocar(&"pocao")
	queue_free()
