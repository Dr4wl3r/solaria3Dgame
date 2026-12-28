class_name BreakableBlock
extends StaticBody3D
## Bloco rachado (pedra escura com fissuras laranja brilhantes): só quebra com ataque heavy (Bram ou Saraivada Sísmica do Linki).

signal broken

@export var tamanho: Vector3 = Vector3(1.2, 1.2, 1.2)
@export var cor: Color = Color(0.2, 0.19, 0.23)
@export var cor_rachadura: Color = Color(1.0, 0.55, 0.12)

var _malha: MeshInstance3D
var _material_rachadura: StandardMaterial3D
var _luz: OmniLight3D
var _quebrado: bool = false
var _tempo: float = 0.0


func _ready() -> void:
	var forma := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if forma == null:
		forma = CollisionShape3D.new()
		forma.name = "CollisionShape3D"
		add_child(forma)
	var caixa := BoxShape3D.new()
	caixa.size = tamanho
	forma.shape = caixa
	forma.position = Vector3(0.0, tamanho.y * 0.5, 0.0)

	# pedra escura
	_malha = MeshInstance3D.new()
	_malha.name = "Malha"
	var cubo := BoxMesh.new()
	cubo.size = tamanho
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = 0.92
	material.metallic = 0.05
	cubo.material = material
	_malha.mesh = cubo
	_malha.position = Vector3(0.0, tamanho.y * 0.5, 0.0)
	add_child(_malha)

	# fissuras finas e simétricas (X) rentes às 4 faces laterais, logo acima da pedra (0,01 m) para não dar z-fighting
	_material_rachadura = StandardMaterial3D.new()
	_material_rachadura.albedo_color = cor_rachadura
	_material_rachadura.emission_enabled = true
	_material_rachadura.emission = cor_rachadura
	_material_rachadura.emission_energy_multiplier = 2.4
	for normal: Vector3 in [Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, -1.0), Vector3(1.0, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0)]:
		_fissura_lado(normal)

	# luz âmbar suave pulsando
	_luz = OmniLight3D.new()
	_luz.name = "LuzRachadura"
	_luz.light_color = cor_rachadura
	_luz.light_energy = 0.8
	_luz.omni_range = 2.4
	_luz.position = Vector3(0.0, tamanho.y * 0.5, 0.0)
	add_child(_luz)


## Duas fendas diagonais finas em X numa face lateral; a segunda fica 0,004 m mais saliente para não coincidir no cruzamento.
func _fissura_lado(normal: Vector3) -> void:
	var eixo_u: Vector3
	var eixo_v: Vector3
	var largura: float
	var altura_face: float
	var meia_prof: float
	if absf(normal.z) > 0.5:
		eixo_u = Vector3.RIGHT
		eixo_v = Vector3.UP
		largura = tamanho.x
		altura_face = tamanho.y
		meia_prof = tamanho.z * 0.5
	else:
		eixo_u = Vector3.BACK
		eixo_v = Vector3.UP
		largura = tamanho.z
		altura_face = tamanho.y
		meia_prof = tamanho.x * 0.5
	var comprimento: float = sqrt(largura * largura + altura_face * altura_face) * 0.78
	var diagonais: Array[Vector3] = [
		(eixo_u * largura + eixo_v * altura_face).normalized(),
		(eixo_u * largura - eixo_v * altura_face).normalized(),
	]
	for i: int in range(diagonais.size()):
		var x_local: Vector3 = diagonais[i]
		var z_local: Vector3 = normal
		var y_local: Vector3 = z_local.cross(x_local).normalized()
		var malha := BoxMesh.new()
		malha.size = Vector3(comprimento, 0.045, 0.016)
		malha.material = _material_rachadura
		var fenda := MeshInstance3D.new()
		fenda.name = "Fissura"
		fenda.mesh = malha
		fenda.transform = Transform3D(Basis(x_local, y_local, z_local), normal * (meia_prof - 0.004 + 0.008 * float(i)))
		_malha.add_child(fenda, true)


func _process(delta: float) -> void:
	_tempo += delta
	var pulso: float = sin(_tempo * 3.2)
	if _material_rachadura != null:
		_material_rachadura.emission_energy_multiplier = 2.2 + pulso * 0.7
	if _luz != null:
		_luz.light_energy = 0.7 + pulso * 0.25


func apply_hit(dados: Dictionary) -> void:
	if _quebrado:
		return
	if not dados.get("heavy", false):
		_piscar()
		return
	_quebrar()


func _piscar() -> void:
	if _malha == null:
		return
	var tween := _malha.create_tween()
	tween.tween_property(_malha, "scale", Vector3(1.06, 0.94, 1.06), 0.05)
	tween.tween_property(_malha, "scale", Vector3.ONE, 0.08)


func _quebrar() -> void:
	_quebrado = true
	broken.emit()
	var centro: Vector3 = global_position + Vector3(0.0, tamanho.y * 0.5, 0.0)
	PuzzleFx.criar_explosao(get_parent(), centro, cor, 10, 4.5, 0.14, 0.8, &"lasca")
	PuzzleFx.criar_explosao(get_parent(), centro, cor_rachadura, 12, 4.0, 0.07, 0.55)
	queue_free()
