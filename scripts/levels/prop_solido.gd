class_name PropSolido
extends StaticBody3D
## Colisor automático para props visuais (.gltf): mede a AABB das malhas filhas já escaladas e cria
## um BoxShape3D na camada World (1), para jogadores e inimigos pararem no prop em vez de atravessar.

## Fator aplicado em X/Z para o colisor não "prender" o jogador em quinas da malha.
@export_range(0.5, 1.0) var encolher: float = 0.94
@export var altura_minima: float = 0.3


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group("props_solidos")
	_montar_colisor()


func _montar_colisor() -> void:
	if not is_inside_tree():
		return
	var inv: Transform3D = global_transform.affine_inverse()
	var caixa := AABB()
	var achou: bool = false
	for no: Node in find_children("*", "MeshInstance3D", true, false):
		var mi := no as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var local: AABB = (inv * mi.global_transform) * mi.get_aabb()
		caixa = local if not achou else caixa.merge(local)
		achou = true
	if not achou:
		return
	var tamanho: Vector3 = Vector3(
		maxf(caixa.size.x * encolher, 0.12),
		maxf(caixa.size.y, altura_minima),
		maxf(caixa.size.z * encolher, 0.12))
	var centro: Vector3 = caixa.get_center()
	var forma := CollisionShape3D.new()
	forma.name = "Colisao"
	var caixa3d := BoxShape3D.new()
	caixa3d.size = tamanho
	forma.shape = caixa3d
	forma.position = Vector3(centro.x, caixa.position.y + tamanho.y * 0.5, centro.z)
	add_child(forma)
