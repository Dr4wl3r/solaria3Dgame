class_name CrystalVisual
extends RefCounted
## Cristais e gemas flat-shaded (cada triângulo com seus próprios vértices e normal exata pelo produto
## vetorial — quinas afiadas, zero vértices compartilhados entre faces) + paletas das 6 facetas do
## Coração de Solária (ver docs/HISTORIA.md). Materiais são StandardMaterial3D (Forward+ e Compatibility).

## As 6 facetas/ilhas do reino, na ordem de docs/HISTORIA.md.
enum Faceta { CamposDoAlvor, ForjasDeCinza, ArquipelagoDosVentos, SelvaDaBruma, PicosDeGeada, CoroaDeSolaria }

const FACETAS: Array[Dictionary] = [
	{
		"id": 0, "nome": "Campos do Alvor", "cristal": "Cristal de Esmeralda", "tema": "verde",
		"corte": &"esmeralda", "ornamento": &"aro_inclinado",
		"cor": Color(0.02, 0.42, 0.15, 1.0), "brilho": Color(0.24, 0.95, 0.44, 1.0),
		"metal": Color(0.93, 0.72, 0.24, 1.0), "metal_nome": "ouro",
	},
	{
		"id": 1, "nome": "Forjas de Cinza", "cristal": "Cristal de Brasa", "tema": "laranja",
		"corte": &"lamina", "ornamento": &"brasas",
		"cor": Color(0.82, 0.16, 0.02, 1.0), "brilho": Color(1.0, 0.58, 0.12, 1.0),
		"metal": Color(0.8, 0.42, 0.24, 1.0), "metal_nome": "cobre",
	},
	{
		"id": 2, "nome": "Arquipélago dos Ventos", "cristal": "Cristal de Brisa", "tema": "azul-ciano",
		"corte": &"espira", "ornamento": &"aneis_vento",
		"cor": Color(0.0, 0.42, 0.78, 1.0), "brilho": Color(0.28, 0.92, 1.0, 1.0),
		"metal": Color(0.76, 0.8, 0.86, 1.0), "metal_nome": "prata",
	},
	{
		"id": 3, "nome": "Selva da Bruma", "cristal": "Cristal de Eco", "tema": "roxo",
		"corte": &"cluster", "ornamento": &"fragmentos",
		"cor": Color(0.32, 0.07, 0.58, 1.0), "brilho": Color(0.7, 0.4, 1.0, 1.0),
		"metal": Color(0.58, 0.4, 0.2, 1.0), "metal_nome": "bronze",
	},
	{
		"id": 4, "nome": "Picos de Geada", "cristal": "Cristal de Geada", "tema": "branco / azul-gelo",
		"corte": &"losango", "ornamento": &"halo_geometrico",
		"cor": Color(0.22, 0.52, 0.9, 1.0), "brilho": Color(0.5, 0.85, 1.0, 1.0),
		"metal": Color(0.86, 0.9, 0.95, 1.0), "metal_nome": "platina",
	},
	{
		"id": 5, "nome": "Coroa de Solária", "cristal": "Cristal Solar", "tema": "dourado",
		"corte": &"estrela", "ornamento": &"estrelas",
		"cor": Color(0.92, 0.52, 0.04, 1.0), "brilho": Color(1.0, 0.82, 0.28, 1.0),
		"metal": Color(1.0, 0.78, 0.3, 1.0), "metal_nome": "ouro solar",
	},
]

## Emissão controlada do cristal (nunca estoura para branco).
const EMISSAO_MIN: float = 0.30
const EMISSAO_MAX: float = 0.55
const EMISSAO_CRISTAL: float = 0.42
const EMISSAO_BRILO: float = 0.50
const EMISSAO_METAL: float = 0.12
const ROUGHNESS_CRISTAL: float = 0.18
const METALLIC_CRISTAL: float = 0.30
## Tamanho canônico dos Prismas colecionáveis (centrados na origem).
const PRISMA_ALTURA: float = 0.66
const PRISMA_RAIO: float = 0.24


# ==================================================================================================
# Materiais
# ==================================================================================================

## Dados da faceta (0..5), com fallback seguro.
static func faceta(facet_id: int) -> Dictionary:
	return FACETAS[clampi(facet_id, 0, FACETAS.size() - 1)]


## Material de cristal/joia: cor saturada, brilho nítido e emissão/Fresnel (rim) suaves.
static func criar_material_cristal(cor: Color, brilho: Color, emissao: float = EMISSAO_CRISTAL) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = ROUGHNESS_CRISTAL
	material.metallic = METALLIC_CRISTAL
	material.metallic_specular = 0.8
	material.emission_enabled = true
	material.emission = Color(brilho.r, brilho.g, brilho.b)
	material.emission_energy_multiplier = clampf(emissao, EMISSAO_MIN, EMISSAO_MAX)
	material.rim_enabled = true
	material.rim = 0.6
	material.rim_tint = 0.35
	if cor.a < 0.999:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


## Material metálico (molduras, aros, colares) com brilho opcional bem discreto.
static func criar_material_metal(cor: Color, emissao: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	material.metallic = 0.85
	material.roughness = 0.34
	material.metallic_specular = 0.7
	if emissao > 0.0:
		material.emission_enabled = true
		material.emission = Color(cor.r, cor.g, cor.b)
		material.emission_energy_multiplier = clampf(emissao, EMISSAO_MIN, EMISSAO_MAX)
	return material


# ==================================================================================================
# Construtor de malha flat-shaded
# ==================================================================================================

## Acumula triângulos soltos (sem índice): cada face tem 3 vértices próprios e normal única.
class Construtor:
	var _st: SurfaceTool
	var triangulos: int = 0

	func _init() -> void:
		_st = SurfaceTool.new()
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	## Triângulo orientado para longe de `dentro`; normal = produto vetorial exato da face (winding horário do Godot).
	func tri(a: Vector3, b: Vector3, c: Vector3, dentro: Vector3) -> void:
		var n: Vector3 = (c - a).cross(b - a)
		if n.length_squared() < 1.0e-14:
			return
		if n.dot((a + b + c) / 3.0 - dentro) < 0.0:
			var tmp: Vector3 = b
			b = c
			c = tmp
			n = -n
		n = n.normalized()
		_st.set_normal(n)
		_st.add_vertex(a)
		_st.set_normal(n)
		_st.add_vertex(b)
		_st.set_normal(n)
		_st.add_vertex(c)
		triangulos += 1

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, dentro: Vector3) -> void:
		tri(a, b, c, dentro)
		tri(a, c, d, dentro)

	## Face poligonal convexa (leque a partir do centroide); `dentro` orienta para fora.
	func poligono(pontos: PackedVector3Array, dentro: Vector3) -> void:
		var total: int = pontos.size()
		if total < 3:
			return
		var centro := Vector3.ZERO
		for p: Vector3 in pontos:
			centro += p
		centro /= float(total)
		for i: int in range(total):
			tri(centro, pontos[i], pontos[(i + 1) % total], dentro)

	func commit() -> ArrayMesh:
		return _st.commit()


# ==================================================================================================
# Peças geométricas (todas flat-shaded)
# ==================================================================================================

static func _anel(centro: Vector3, base: Basis, rx: float, rz: float, y: float, lados: int, fase: float = 0.0) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i: int in range(lados):
		var a: float = TAU * float(i) / float(lados) + fase
		pts.append(centro + base * Vector3(cos(a) * rx, y, sin(a) * rz))
	return pts


static func _faixas(ct: Construtor, anel_a: PackedVector3Array, anel_b: PackedVector3Array, dentro: Vector3) -> void:
	var total: int = anel_a.size()
	for i: int in range(total):
		var j: int = (i + 1) % total
		ct.quad(anel_a[i], anel_a[j], anel_b[j], anel_b[i], dentro)


static func _leque(ct: Construtor, anel: PackedVector3Array, ponta: Vector3, dentro: Vector3) -> void:
	var total: int = anel.size()
	for i: int in range(total):
		ct.tri(anel[i], anel[(i + 1) % total], ponta, dentro)


## Lance/cristal prismático chanfrado: base cônica afiada, corpo retorcido em degraus e ponta piramidal.
static func _add_lanca(ct: Construtor, base_centro: Vector3, base: Basis, raio: float, altura_corpo: float, ponta_topo: float, ponta_base: float, lados: int = 6, torcao: float = PI / 12.0) -> void:
	var dentro: Vector3 = base_centro + base * Vector3(0.0, altura_corpo * 0.45, 0.0)
	var r0: PackedVector3Array = _anel(base_centro, base, raio * 0.62, raio * 0.62, 0.0, lados, 0.0)
	var r1: PackedVector3Array = _anel(base_centro, base, raio, raio, altura_corpo * 0.12, lados, 0.0)
	var r2: PackedVector3Array = _anel(base_centro, base, raio * 0.84, raio * 0.84, altura_corpo * 0.58, lados, torcao)
	var r3: PackedVector3Array = _anel(base_centro, base, raio * 0.66, raio * 0.66, altura_corpo * 0.92, lados, torcao * 2.0)
	if ponta_base > 0.0001:
		_leque(ct, r0, base_centro + base * Vector3(0.0, -ponta_base, 0.0), dentro)
	else:
		ct.poligono(r0, dentro)
	_faixas(ct, r0, r1, dentro)
	_faixas(ct, r1, r2, dentro)
	_faixas(ct, r2, r3, dentro)
	_leque(ct, r3, base_centro + base * Vector3(0.0, altura_corpo + ponta_topo, 0.0), dentro)


## Aro poligonal (moldura/anilho) com faces externas, internas, topo e base.
static func _add_aro(ct: Construtor, centro: Vector3, base: Basis, raio: float, largura: float, espessura: float, lados: int = 8, fase: float = 0.0) -> void:
	var r_ext: float = raio + largura * 0.5
	var r_int: float = maxf(raio - largura * 0.5, 0.01)
	var cima := Vector3(0.0, espessura * 0.5, 0.0)
	var baixo := Vector3(0.0, -espessura * 0.5, 0.0)
	for i: int in range(lados):
		var a0: float = TAU * float(i) / float(lados) + fase
		var a1: float = TAU * float(i + 1) / float(lados) + fase
		var am: float = (a0 + a1) * 0.5
		var radial := Vector3(cos(am), 0.0, sin(am))
		var o0: Vector3 = centro + base * Vector3(cos(a0) * r_ext, 0.0, sin(a0) * r_ext)
		var o1: Vector3 = centro + base * Vector3(cos(a1) * r_ext, 0.0, sin(a1) * r_ext)
		var i0: Vector3 = centro + base * Vector3(cos(a0) * r_int, 0.0, sin(a0) * r_int)
		var i1: Vector3 = centro + base * Vector3(cos(a1) * r_int, 0.0, sin(a1) * r_int)
		var topo: Array[Vector3] = [o0 + base * cima, o1 + base * cima, i1 + base * cima, i0 + base * cima]
		var ct_topo: Vector3 = (topo[0] + topo[1] + topo[2] + topo[3]) * 0.25
		ct.quad(topo[0], topo[1], topo[2], topo[3], ct_topo - base * Vector3(0.0, espessura, 0.0))
		var fundo: Array[Vector3] = [o0 + base * baixo, o1 + base * baixo, i1 + base * baixo, i0 + base * baixo]
		var ct_fundo: Vector3 = (fundo[0] + fundo[1] + fundo[2] + fundo[3]) * 0.25
		ct.quad(fundo[0], fundo[1], fundo[2], fundo[3], ct_fundo + base * Vector3(0.0, espessura, 0.0))
		var ct_ext: Vector3 = (o0 + o1) * 0.5
		ct.quad(o0 + base * baixo, o1 + base * baixo, o1 + base * cima, o0 + base * cima, ct_ext - base * radial * largura)
		var ct_int: Vector3 = (i0 + i1) * 0.5
		ct.quad(i0 + base * baixo, i1 + base * baixo, i1 + base * cima, i0 + base * cima, ct_int + base * radial * largura)


## Bloco (caixa) flat-shaded orientado por `base`.
static func _add_caixa(ct: Construtor, centro: Vector3, base: Basis, meia: Vector3) -> void:
	var c: Array[Vector3] = []
	for i: int in range(8):
		var sx: float = 1.0 if (i & 1) != 0 else -1.0
		var sy: float = 1.0 if (i & 2) != 0 else -1.0
		var sz: float = 1.0 if (i & 4) != 0 else -1.0
		c.append(centro + base * Vector3(sx * meia.x, sy * meia.y, sz * meia.z))
	# 6 faces: (0,1,3,2) x-, (4,5,7,6) x+, (0,1,5,4) y-, (2,3,7,6) y+, (0,2,6,4) z-, (1,3,7,5) z+
	var faces: Array = [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]
	for f: Array in faces:
		ct.quad(c[int(f[0])], c[int(f[1])], c[int(f[2])], c[int(f[3])], centro)


# ==================================================================================================
# Malhas públicas
# ==================================================================================================

## Gema simples flat-shaded (bipirâmide hexagonal alongada) — usada por PuzzleFx.criar_malha_gema e afins.
static func criar_malha_gema(raio: float, altura: float, lados: int = 6) -> ArrayMesh:
	var ct := Construtor.new()
	var cintura: PackedVector3Array = _anel(Vector3.ZERO, Basis.IDENTITY, raio, raio, 0.0, lados, 0.0)
	_leque(ct, cintura, Vector3(0.0, altura * 0.5, 0.0), Vector3.ZERO)
	_leque(ct, cintura, Vector3(0.0, -altura * 0.5, 0.0), Vector3.ZERO)
	return ct.commit()


## Lâmina/lança de cristal: prisma hexagonal chanfrado com ponta piramidal em cima e base cônica embaixo.
## Centro da base em y = 0; ponta em y = altura_corpo + ponta_topo; ponta de baixo em y = -ponta_base.
static func criar_malha_lanca(raio: float, altura_corpo: float, ponta_topo: float, ponta_base: float, lados: int = 6, torcao_graus: float = 15.0) -> ArrayMesh:
	var ct := Construtor.new()
	_add_lanca(ct, Vector3.ZERO, Basis.IDENTITY, raio, altura_corpo, ponta_topo, ponta_base, lados, deg_to_rad(torcao_graus))
	return ct.commit()


## Aro/moldura poligonal (octogonal por padrão) flat-shaded, centrado na origem no plano XZ.
static func criar_malha_aro(raio: float, largura: float, espessura: float, lados: int = 8, fase: float = 0.0) -> ArrayMesh:
	var ct := Construtor.new()
	_add_aro(ct, Vector3.ZERO, Basis.IDENTITY, raio, largura, espessura, lados, fase)
	return ct.commit()


## Diamante/bipirâmide afiado multifacetado (AlvoDistante e ornamento de prismas).
static func criar_malha_losango(raio: float, altura: float, lados: int = 8) -> ArrayMesh:
	var ct := Construtor.new()
	var fase: float = PI / float(lados)
	var ponta_topo := Vector3(0.0, altura * 0.5, 0.0)
	var ponta_base := Vector3(0.0, -altura * 0.5, 0.0)
	var ombro_sup: PackedVector3Array = _anel(Vector3.ZERO, Basis.IDENTITY, raio * 0.64, raio * 0.64, altura * 0.30, lados, fase)
	var cinta_sup: PackedVector3Array = _anel(Vector3.ZERO, Basis.IDENTITY, raio, raio, altura * 0.07, lados, fase)
	var cinta_inf: PackedVector3Array = _anel(Vector3.ZERO, Basis.IDENTITY, raio, raio, -altura * 0.07, lados, fase)
	var ombro_inf: PackedVector3Array = _anel(Vector3.ZERO, Basis.IDENTITY, raio * 0.64, raio * 0.64, -altura * 0.30, lados, fase)
	_leque(ct, ombro_sup, ponta_topo, Vector3.ZERO)
	_faixas(ct, cinta_sup, ombro_sup, Vector3.ZERO)
	_faixas(ct, cinta_inf, cinta_sup, Vector3.ZERO)
	_faixas(ct, ombro_inf, cinta_inf, Vector3.ZERO)
	_leque(ct, ombro_inf, ponta_base, Vector3.ZERO)
	return ct.commit()


## Corte de cada uma das 6 facetas do Coração de Solária (silhuetas bem distintas, flat-shaded).
static func criar_malha_prisma(facet_id: int) -> ArrayMesh:
	match clampi(facet_id, 0, FACETAS.size() - 1):
		0:
			return _prisma_esmeralda()
		1:
			return _prisma_lamina()
		2:
			return _prisma_espira()
		3:
			return _prisma_cluster()
		4:
			return _prisma_losango()
		_:
			return _prisma_estrela()


## Moldura metálica do Prisma: aro octogonal na base + 4 garras finas.
static func criar_malha_moldura_prisma(facet_id: int) -> ArrayMesh:
	var ct := Construtor.new()
	_add_aro(ct, Vector3(0.0, -0.27, 0.0), Basis.IDENTITY, PRISMA_RAIO * 0.86, 0.06, 0.055, 8, PI / 8.0)
	for i: int in range(4):
		var a: float = PI * 0.25 + PI * 0.5 * float(i)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var base: Basis = Basis(Quaternion(Vector3.UP, dir)) * Basis(Vector3.RIGHT, deg_to_rad(-14.0))
		_add_caixa(ct, dir * (PRISMA_RAIO * 0.84) + Vector3(0.0, -0.14, 0.0), base, Vector3(0.016, 0.11, 0.016))
	# Pequeno pináculo na base (varia por faceta só no eixo do aro).
	if facet_id % 2 == 1:
		_add_aro(ct, Vector3(0.0, -0.305, 0.0), Basis.IDENTITY, PRISMA_RAIO * 0.5, 0.035, 0.03, 6, 0.0)
	return ct.commit()


# --- Cortes dos 6 Prismas ------------------------------------------------------------------------

## 0 — Campos do Alvor: corte esmeralda chanfrado com coroa escalonada e mesa plana.
static func _prisma_esmeralda() -> ArrayMesh:
	var ct := Construtor.new()
	var meia: float = PRISMA_RAIO * 0.98
	var base_pav: PackedVector3Array = _anel_esmeralda(meia, -PRISMA_ALTURA * 0.5, 0.16)
	var pav: PackedVector3Array = _anel_esmeralda(meia, -PRISMA_ALTURA * 0.30, 0.62)
	var cintura: PackedVector3Array = _anel_esmeralda(meia, -PRISMA_ALTURA * 0.06, 1.0)
	var coroa: PackedVector3Array = _anel_esmeralda(meia, PRISMA_ALTURA * 0.30, 0.80)
	var mesa: PackedVector3Array = _anel_esmeralda(meia, PRISMA_ALTURA * 0.47, 0.64)
	ct.poligono(base_pav, Vector3.ZERO)
	_faixas(ct, base_pav, pav, Vector3.ZERO)
	_faixas(ct, pav, cintura, Vector3.ZERO)
	_faixas(ct, cintura, coroa, Vector3.ZERO)
	_faixas(ct, coroa, mesa, Vector3.ZERO)
	ct.poligono(mesa, Vector3.ZERO)
	return ct.commit()


static func _anel_esmeralda(meia: float, y: float, fator: float) -> PackedVector3Array:
	var a: float = meia * fator
	var c: float = a * 0.42
	return PackedVector3Array([
		Vector3(a - c, y, a), Vector3(-(a - c), y, a),
		Vector3(-a, y, a - c), Vector3(-a, y, -(a - c)),
		Vector3(-(a - c), y, -a), Vector3(a - c, y, -a),
		Vector3(a, y, -(a - c)), Vector3(a, y, a - c),
	])


## 1 — Forjas de Cinza: adaga/lâmina solar de dois gumes com guarda e pomo.
static func _prisma_lamina() -> ArrayMesh:
	var ct := Construtor.new()
	# Pomo (bipirâmide pequena)
	var pomo: PackedVector3Array = _anel(Vector3.ZERO, Basis.IDENTITY, 0.058, 0.058, -PRISMA_ALTURA * 0.36, 6, 0.0)
	_leque(ct, pomo, Vector3(0.0, -PRISMA_ALTURA * 0.5, 0.0), Vector3(0.0, -0.15, 0.0))
	_leque(ct, pomo, Vector3(0.0, -PRISMA_ALTURA * 0.22, 0.0), Vector3(0.0, -0.15, 0.0))
	# Cabo hexagonal
	var cabo_inf: PackedVector3Array = _anel(Vector3.ZERO, Basis.IDENTITY, 0.042, 0.042, -PRISMA_ALTURA * 0.24, 6, 0.0)
	var cabo_sup: PackedVector3Array = _anel(Vector3.ZERO, Basis.IDENTITY, 0.046, 0.046, 0.0, 6, 0.0)
	_faixas(ct, cabo_inf, cabo_sup, Vector3(0.0, -0.07, 0.0))
	ct.poligono(cabo_inf, Vector3(0.0, -0.07, 0.0))
	ct.poligono(cabo_sup, Vector3(0.0, 0.06, 0.0))
	# Guarda (barra achatada)
	_add_caixa(ct, Vector3(0.0, 0.03, 0.0), Basis.IDENTITY, Vector3(0.19, 0.032, 0.052))
	# Lâmina de dois gumes (seção em losango alongado)
	var lam_inf: PackedVector3Array = _anel(Vector3.ZERO, Basis.IDENTITY, 0.085, 0.03, 0.06, 4, 0.0)
	var lam_ombro: PackedVector3Array = _anel(Vector3.ZERO, Basis.IDENTITY, 0.118, 0.036, 0.155, 4, 0.0)
	var lam_meio: PackedVector3Array = _anel(Vector3.ZERO, Basis.IDENTITY, 0.088, 0.028, 0.29, 4, 0.0)
	var dentro_lam := Vector3(0.0, 0.18, 0.0)
	ct.poligono(lam_inf, dentro_lam)
	_faixas(ct, lam_inf, lam_ombro, dentro_lam)
	_faixas(ct, lam_ombro, lam_meio, dentro_lam)
	_leque(ct, lam_meio, Vector3(0.0, PRISMA_ALTURA * 0.5, 0.0), dentro_lam)
	return ct.commit()


## 2 — Arquipélago dos Ventos: espira hexagonal retorcida em degraus até a ponta.
static func _prisma_espira() -> ArrayMesh:
	var ct := Construtor.new()
	var degraus: int = 5
	var aneis: Array[PackedVector3Array] = []
	for k: int in range(degraus):
		var t: float = float(k) / float(degraus)
		var y: float = lerpf(-PRISMA_ALTURA * 0.34, PRISMA_ALTURA * 0.36, t)
		var r: float = lerpf(PRISMA_RAIO * 0.96, PRISMA_RAIO * 0.42, t)
		aneis.append(_anel(Vector3.ZERO, Basis.IDENTITY, r, r, y, 6, deg_to_rad(30.0) * float(k)))
	_leque(ct, aneis[0], Vector3(0.0, -PRISMA_ALTURA * 0.5, 0.0), Vector3(0.0, 0.0, 0.0))
	for k: int in range(degraus - 1):
		_faixas(ct, aneis[k], aneis[k + 1], Vector3(0.0, 0.0, 0.0))
	_leque(ct, aneis[degraus - 1], Vector3(0.0, PRISMA_ALTURA * 0.5, 0.0), Vector3(0.0, 0.0, 0.0))
	return ct.commit()


## 3 — Selva da Bruma: aglomerado de 3 pontas (cristal central + dois satélites inclinados).
static func _prisma_cluster() -> ArrayMesh:
	var ct := Construtor.new()
	_add_lanca(ct, Vector3(0.0, -PRISMA_ALTURA * 0.46, 0.0), Basis.IDENTITY, 0.105, PRISMA_ALTURA * 0.62, PRISMA_ALTURA * 0.34, 0.025, 6, deg_to_rad(16.0))
	var eixo_a := Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(24.0))
	var eixo_b := Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(-24.0)) * Basis(Vector3(1.0, 0.0, 0.0), deg_to_rad(-9.0))
	_add_lanca(ct, Vector3(-0.115, -PRISMA_ALTURA * 0.44, 0.01), eixo_a, 0.082, PRISMA_ALTURA * 0.42, PRISMA_ALTURA * 0.27, 0.02, 6, deg_to_rad(16.0))
	_add_lanca(ct, Vector3(0.115, -PRISMA_ALTURA * 0.44, -0.01), eixo_b, 0.082, PRISMA_ALTURA * 0.40, PRISMA_ALTURA * 0.25, 0.02, 6, deg_to_rad(-16.0))
	return ct.commit()


## 4 — Picos de Geada: losango multifacetado (bipirâmide octogonal com cinturão).
static func _prisma_losango() -> ArrayMesh:
	return criar_malha_losango(PRISMA_RAIO, PRISMA_ALTURA, 8)


## 5 — Coroa de Solária: cristal duplo/estrela (cristal central + 4 pontas radiais em cruz).
static func _prisma_estrela() -> ArrayMesh:
	var ct := Construtor.new()
	var cintura: PackedVector3Array = _anel(Vector3.ZERO, Basis.IDENTITY, 0.115, 0.115, 0.0, 6, 0.0)
	_leque(ct, cintura, Vector3(0.0, PRISMA_ALTURA * 0.5, 0.0), Vector3.ZERO)
	_leque(ct, cintura, Vector3(0.0, -PRISMA_ALTURA * 0.5, 0.0), Vector3.ZERO)
	for i: int in range(4):
		var a: float = PI * 0.25 + PI * 0.5 * float(i)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var base: Basis = Basis(Quaternion(Vector3.UP, dir))
		_add_lanca(ct, Vector3.ZERO, base, 0.06, PRISMA_ALTURA * 0.28, PRISMA_ALTURA * 0.21, 0.0, 4, 0.0)
	return ct.commit()


# ==================================================================================================
# Ajustes de material por faceta
# ==================================================================================================

## Material de cristal já com a paleta da faceta.
static func criar_material_faceta(facet_id: int, emissao: float = EMISSAO_CRISTAL) -> StandardMaterial3D:
	var paleta: Dictionary = faceta(facet_id)
	return criar_material_cristal(paleta["cor"] as Color, paleta["brilho"] as Color, emissao)


## Material metálico já com o metal da faceta.
static func criar_material_metal_faceta(facet_id: int, emissao: float = 0.0) -> StandardMaterial3D:
	var paleta: Dictionary = faceta(facet_id)
	return criar_material_metal(paleta["metal"] as Color, emissao)


## Material do ornamento (brilho da faceta, metálico com emissão discreta).
static func criar_material_ornamento_faceta(facet_id: int) -> StandardMaterial3D:
	var paleta: Dictionary = faceta(facet_id)
	var brilho: Color = paleta["brilho"] as Color
	var metal: Color = paleta["metal"] as Color
	return criar_material_metal(metal.lerp(brilho, 0.45), EMISSAO_BRILO)
