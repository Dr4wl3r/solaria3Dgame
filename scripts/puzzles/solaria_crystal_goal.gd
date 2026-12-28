class_name SolariaCrystalGoal
extends Area3D
## Cristal da Ilha (fim de fase): conclui quando todos os jogadores ativos encostam nele (ou 1, se require_all_players = false).

signal completed(crystal_name: String)

@export var crystal_name: String = "Cristal de Esmeralda"
@export var crystal_color: Color = Color(0.25, 0.95, 0.5)
@export var require_all_players: bool = true
@export var raio_area: float = 1.6

var is_completed: bool = false
var _malha: MeshInstance3D
var _tempo: float = 0.0


func _ready() -> void:
	var forma := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if forma == null:
		forma = CollisionShape3D.new()
		forma.name = "CollisionShape3D"
		add_child(forma)
	var esfera := SphereShape3D.new()
	esfera.radius = raio_area
	forma.shape = esfera
	forma.position = Vector3(0.0, 1.2, 0.0)

	var pedestal := MeshInstance3D.new()
	pedestal.name = "Pedestal"
	var cilindro := CylinderMesh.new()
	cilindro.top_radius = 0.75
	cilindro.bottom_radius = 1.05
	cilindro.height = 0.45
	cilindro.radial_segments = 16
	var mat_ped := StandardMaterial3D.new()
	mat_ped.albedo_color = Color(0.62, 0.6, 0.55)
	mat_ped.roughness = 0.85
	cilindro.material = mat_ped
	pedestal.mesh = cilindro
	pedestal.position = Vector3(0.0, 0.225, 0.0)
	add_child(pedestal)

	var gema: Array = PuzzleFx.criar_malha_gema(crystal_color, 0.62, 2.1, 2.2, true)
	_malha = MeshInstance3D.new()
	_malha.name = "Cristal"
	_malha.mesh = gema[0]
	_malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_malha.position = Vector3(0.0, 1.85, 0.0)
	add_child(_malha)

	var luz := OmniLight3D.new()
	luz.name = "Luz"
	luz.light_color = crystal_color
	luz.light_energy = 2.4
	luz.omni_range = 8.0
	luz.position = Vector3(0.0, 2.0, 0.0)
	add_child(luz)


func _physics_process(delta: float) -> void:
	_tempo += delta
	if _malha != null:
		_malha.rotation.y = _tempo * 0.9
		_malha.position.y = 1.85 + sin(_tempo * 1.8) * 0.12
	if is_completed:
		return
	var ativos: int = get_tree().get_nodes_in_group("players").size()
	if ativos <= 0:
		return
	var dentro: int = 0
	for corpo in get_overlapping_bodies():
		if corpo.is_in_group("players"):
			dentro += 1
	var necessario: int = ativos if require_all_players else 1
	if dentro >= necessario:
		is_completed = true
		completed.emit(crystal_name)
