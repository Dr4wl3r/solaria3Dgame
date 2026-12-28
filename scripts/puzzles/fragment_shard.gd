class_name FragmentShard
extends Area3D
## Prisma Secreto (Fragmento Menor): um dos 6 cortes/facetas do Coração de Solária (docs/HISTORIA.md).
## Gira, flutua e é coletado ao encostar.

signal collected

## Faceta do Coração de Solária (0..5): define corte, paleta e ornamento (ver CrystalVisual.FACETAS).
@export_enum("Campos do Alvor", "Forjas de Cinza", "Arquipélago dos Ventos", "Selva da Bruma", "Picos de Geada", "Coroa de Solária") var facet_id: int = 0
## Nome legível da faceta; preenchido pela paleta em _ready().
@export var nome_faceta: String = ""
@export var raio_coleta: float = 0.55

var _coletado: bool = false
var _malha: Node3D
var _estado: Dictionary = {}
var _paleta: Dictionary = {}
var _tempo: float = 0.0


func _ready() -> void:
	_paleta = CrystalVisual.faceta(facet_id)
	nome_faceta = str(_paleta["nome"])
	facet_id = int(_paleta["id"])
	var forma := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if forma == null:
		forma = CollisionShape3D.new()
		forma.name = "CollisionShape3D"
		add_child(forma)
	var esfera := SphereShape3D.new()
	esfera.radius = raio_coleta
	forma.shape = esfera

	_estado = PrismVisual.montar(self, facet_id)
	_malha = _estado["pivo"] as Node3D

	var luz := OmniLight3D.new()
	luz.name = "Luz"
	luz.light_color = _paleta["brilho"] as Color
	luz.light_energy = 0.85
	luz.omni_range = 2.4
	add_child(luz)

	body_entered.connect(_on_corpo_entrou)


func get_paleta() -> Dictionary:
	return _paleta if not _paleta.is_empty() else CrystalVisual.faceta(facet_id)


func _process(delta: float) -> void:
	_tempo += delta
	if _malha != null:
		_malha.rotation.y = _tempo * 1.6
		_malha.position.y = sin(_tempo * 2.4) * 0.06
	PrismVisual.animar(_estado, delta)


func _on_corpo_entrou(corpo: Node3D) -> void:
	if _coletado or not corpo.is_in_group("players"):
		return
	_coletado = true
	collected.emit()
	PuzzleFx.criar_explosao(get_parent(), global_position, get_paleta()["brilho"] as Color, 16, 3.0, 0.09, 0.55)
	queue_free()
