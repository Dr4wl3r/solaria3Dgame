class_name CrateVisual
extends RefCounted
## Caixote de madeira procedural e coerente nas 6 faces: moldura fechada em todas as arestas,
## painel interno recuado, travessas diagonais salientes nas 4 laterais e no topo.
## Tudo dentro do volume `tamanho` (centrado na origem): as travessas encostam em +-tamanho/2
## e a moldura fica recuada em FOLGA_TRAVESSA, então nada passa além do tamanho informado.

## Quanto as travessas diagonais sobressaem da moldura (e recuo da moldura em relação ao tamanho).
const FOLGA_TRAVESSA: float = 0.03


## Monta o caixote centrado na origem do nó `pai` (pai deve ficar no centro do caixote).
static func construir(pai: Node3D, tamanho: Vector3, cor_painel: Color, cor_moldura: Color, travessa_no_topo: bool = true) -> void:
	var meio := tamanho * 0.5
	# Meia-medida da moldura (recuada para as travessas ficarem salientes dentro do tamanho total).
	var h: Vector3 = meio - Vector3.ONE * FOLGA_TRAVESSA
	var tf: Vector3 = h * 2.0
	# Espessura das vigas proporcional ao menor lado da moldura.
	var t: float = clampf(minf(tf.x, minf(tf.y, tf.z)) * 0.11, 0.06, 0.11)

	var mat_painel := StandardMaterial3D.new()
	mat_painel.albedo_color = cor_painel
	mat_painel.roughness = 0.88
	var mat_moldura := StandardMaterial3D.new()
	mat_moldura.albedo_color = cor_moldura
	mat_moldura.roughness = 0.9

	# Painel interno: recuado t em relação à superfície externa da moldura.
	var painel := MeshInstance3D.new()
	painel.name = "Painel"
	var malha_painel := BoxMesh.new()
	malha_painel.size = tf - Vector3.ONE * (t * 2.0)
	malha_painel.material = mat_painel
	painel.mesh = malha_painel
	pai.add_child(painel, true)

	# 8 blocos de canto: faces externas no cubo da moldura (h), sem sobreposição com as vigas.
	var malha_canto := BoxMesh.new()
	malha_canto.size = Vector3.ONE * t
	malha_canto.material = mat_moldura
	for ix: int in range(2):
		for iy: int in range(2):
			for iz: int in range(2):
				var canto := MeshInstance3D.new()
				canto.name = "Canto"
				canto.mesh = malha_canto
				canto.position = Vector3(
					(float(ix) - 0.5) * (tf.x - t),
					(float(iy) - 0.5) * (tf.y - t),
					(float(iz) - 0.5) * (tf.z - t))
				pai.add_child(canto, true)

	# 12 vigas entre os cantos: comprimento = eixo - 2t, encostam nos cantos.
	# `base` guarda a meia-distância da viga aos cantos nos dois eixos perpendiculares a ela.
	_vigas(pai, mat_moldura, Vector3(tf.x - t * 2.0, t, t), Vector3(0.0, h.y - t * 0.5, h.z - t * 0.5), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0))
	_vigas(pai, mat_moldura, Vector3(t, tf.y - t * 2.0, t), Vector3(h.x - t * 0.5, 0.0, h.z - t * 0.5), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0))
	_vigas(pai, mat_moldura, Vector3(t, t, tf.z - t * 2.0), Vector3(h.x - t * 0.5, h.y - t * 0.5, 0.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0))

	# Travessas diagonais salientes (face externa em +-tamanho/2) nas 4 laterais e no topo.
	for normal: Vector3 in [Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, -1.0), Vector3(1.0, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0)]:
		_travessa(pai, mat_moldura, tamanho, tf, t, normal)
	if travessa_no_topo:
		_travessa(pai, mat_moldura, tamanho, tf, t, Vector3.UP)


static func _vigas(pai: Node3D, material: Material, tamanho_viga: Vector3, base: Vector3, eixo_a: Vector3, eixo_b: Vector3) -> void:
	var malha := BoxMesh.new()
	malha.size = tamanho_viga
	malha.material = material
	# base guarda a meia-distância nos dois eixos perpendiculares à viga; aqui ganha os dois sinais.
	var desloc_a: float = base.dot(eixo_a)
	var desloc_b: float = base.dot(eixo_b)
	for sa: float in [-1.0, 1.0]:
		for sb: float in [-1.0, 1.0]:
			var viga := MeshInstance3D.new()
			viga.name = "Viga"
			viga.mesh = malha
			viga.position = eixo_a * (sa * desloc_a) + eixo_b * (sb * desloc_b)
			pai.add_child(viga, true)


## Travessa diagonal: face externa exatamente em +-tamanho/2; borda interna mergulhada no painel (sem vão).
static func _travessa(pai: Node3D, material: Material, tamanho: Vector3, tf: Vector3, t: float, normal: Vector3) -> void:
	var espessura: float = FOLGA_TRAVESSA + t + 0.015
	var largura: float = t * 0.9
	var eixo_u: Vector3
	var eixo_v: Vector3
	var meia_profundidade: float
	if absf(normal.z) > 0.5:
		eixo_u = Vector3.RIGHT
		eixo_v = Vector3.UP
		meia_profundidade = tamanho.z * 0.5
	elif absf(normal.x) > 0.5:
		eixo_u = Vector3.BACK
		eixo_v = Vector3.UP
		meia_profundidade = tamanho.x * 0.5
	else:
		eixo_u = Vector3.RIGHT
		eixo_v = Vector3.BACK
		meia_profundidade = tamanho.y * 0.5
	var a: float = absf(eixo_u.dot(tf)) - 2.0 * t
	var b: float = absf(eixo_v.dot(tf)) - 2.0 * t
	var comprimento: float = sqrt(a * a + b * b) * 0.98
	var angulo: float = atan2(b, a)
	var x_local: Vector3 = (eixo_u * cos(angulo) + eixo_v * sin(angulo)).normalized()
	var z_local: Vector3 = normal
	var y_local: Vector3 = z_local.cross(x_local).normalized()
	var malha := BoxMesh.new()
	malha.size = Vector3(comprimento, largura, espessura)
	malha.material = material
	var no := MeshInstance3D.new()
	no.name = "Travessa"
	no.mesh = malha
	no.transform = Transform3D(Basis(x_local, y_local, z_local), normal * (meia_profundidade - espessura * 0.5))
	pai.add_child(no, true)
