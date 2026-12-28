class_name CrystalRain
extends RefCounted
## Chuva de Raios de Cristais (Linki, Modo Solo): Selo Tríade compacto no chão (3 triângulos
## equiláteros em pirâmide dentro de um aro fino dourado) e, após ~0,10 s, 3 raios em zigue-zague
## (~9 m, com ramificações, núcleo branco-dourado + halo ciano) caindo em sequência (~0,07 s).
## Cada raio faz brotar estilhaços de cristal flat-shaded (CrystalVisual, ciano e dourado).

const COR_SELO: Color = Color(1.0, 0.84, 0.38, 0.92)
const COR_HALO: Color = Color(0.42, 0.9, 1.0, 0.62)
const COR_NUCLEO: Color = Color(1.0, 0.95, 0.76, 1.0)
const COR_FLASH: Color = Color(0.72, 0.95, 1.0, 0.5)
const COR_CRISTAL: Color = Color(0.14, 0.62, 0.95)
const COR_CRISTAL_OURO: Color = Color(0.95, 0.66, 0.1)
const COR_BRILHO: Color = Color(1.0, 0.82, 0.34)
const ANTECIPACAO: float = 0.10
const INTERVALO: float = 0.07
const ALTURA_RAIO: float = 9.0
## Lado do triângulo maior da Tríade (m) e raio do aro fino que o envolve.
const SELO_LADO: float = 0.84
const SELO_RAIO: float = 0.62
const DURACAO_RAIO: float = 0.24
const ESPERA_ESTILHACO: float = 0.7


## Executa a sequência visual completa; retorna após o último raio cair (o controlador aplica o dano).
static func executar(pai: Node, centro: Vector3, escala: float = 1.0) -> void:
	if pai == null or not is_instance_valid(pai):
		return
	var selo: Node3D = _criar_selo()
	pai.add_child(selo)
	selo.global_position = centro + Vector3(0.0, 0.03, 0.0)
	selo.scale = Vector3.ONE * (escala * 0.65)
	var t_selo := selo.create_tween()
	t_selo.tween_property(selo, "scale", Vector3.ONE * escala, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await pai.get_tree().create_timer(ANTECIPACAO, true, false, true).timeout
	var para_camera: Vector3 = _direcao_para_camera(pai, centro)
	var direita: Vector3 = Vector3.UP.cross(para_camera).normalized()
	var pontos: Array[Vector3] = _centros_triade()
	for i: int in range(pontos.size()):
		if not is_instance_valid(pai):
			return
		var ponto: Vector3 = centro + pontos[i] * escala
		_criar_raio(pai, ponto, i, direita, escala)
		_criar_estilhacos(pai, ponto, i, escala)
		_criar_flash_chao(pai, ponto, escala)
		_tremer_camera(pai, 0.07, 0.08)
		await pai.get_tree().create_timer(INTERVALO, true, false, true).timeout
	if not is_instance_valid(pai):
		return
	if is_instance_valid(selo):
		var t_fim := selo.create_tween()
		t_fim.tween_interval(0.18)
		t_fim.tween_method(func(a: float) -> void: _definir_alfa(selo, a), 1.0, 0.0, 0.32).set_ease(Tween.EASE_IN)
		t_fim.tween_callback(selo.queue_free)


static func _direcao_para_camera(pai: Node, centro: Vector3) -> Vector3:
	if pai.is_inside_tree():
		var cam: Camera3D = pai.get_viewport().get_camera_3d()
		if cam != null:
			var v: Vector3 = cam.global_position - centro
			v.y = 0.0
			if v.length_squared() > 0.0001:
				return v.normalized()
	return Vector3(0.0, 0.0, 1.0)


static func _tremer_camera(pai: Node, intensidade: float, duracao: float) -> void:
	if not pai.is_inside_tree():
		return
	var cam: Camera3D = pai.get_viewport().get_camera_3d()
	if cam is CoopCamera:
		(cam as CoopCamera).screen_shake(intensidade, duracao)


## Centros dos 3 triângulos da Tríade: 1 no topo (-Z), 2 na base (+Z), todos dentro do aro.
static func _centros_triade() -> Array[Vector3]:
	var lado: float = SELO_LADO
	var r: float = lado / sqrt(3.0)
	return [
		Vector3(0.0, 0.0, -r * 0.5),
		Vector3(-lado * 0.25, 0.0, r * 0.25),
		Vector3(lado * 0.25, 0.0, r * 0.25),
	]


# --- Selo Tríade (linhas douradas finas) --------------------------------------------------------

## Prévia do Selo Tríade usada enquanto o Linki segura a mira; o controlador posiciona e apaga.
static func criar_previa() -> Node3D:
	return _criar_selo()


static func definir_alfa_previa(selo: Node3D, fator: float) -> void:
	_definir_alfa(selo, fator)

static func _criar_selo() -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "SeloTria"
	var lado: float = SELO_LADO
	var r: float = lado / sqrt(3.0)
	var a := Vector3(0.0, 0.0, -r)
	var b := Vector3(-lado * 0.5, 0.0, r * 0.5)
	var c := Vector3(lado * 0.5, 0.0, r * 0.5)
	var mab: Vector3 = (a + b) * 0.5
	var mac: Vector3 = (a + c) * 0.5
	var mbc: Vector3 = (b + c) * 0.5
	var malha := ImmediateMesh.new()
	malha.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# Aro circular bem fino.
	var segmentos: int = 48
	for k: int in range(segmentos):
		var a0: float = TAU * float(k) / float(segmentos)
		var a1: float = TAU * float(k + 1) / float(segmentos)
		_risco(malha, Vector3(cos(a0), 0.0, sin(a0)) * SELO_RAIO, Vector3(cos(a1), 0.0, sin(a1)) * SELO_RAIO, 0.022)
	# 3 triângulos equiláteros encostando pelas pontas (2 na base + 1 no topo).
	for tri: Array in [[a, mab, mac], [mab, b, mbc], [mac, mbc, c]]:
		for e: int in range(3):
			_risco(malha, tri[e] as Vector3, tri[(e + 1) % 3] as Vector3, 0.03)
	malha.surface_end()
	var material := _material_aditivo(COR_SELO)
	material.resource_name = "MaterialSeloTria"
	var mi := MeshInstance3D.new()
	mi.name = "Selo"
	mi.mesh = malha
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(mi)
	return raiz


static func _definir_alfa(selo: Node3D, fator: float) -> void:
	var mi: MeshInstance3D = selo.get_node_or_null("Selo") as MeshInstance3D
	if mi == null:
		return
	var mat: StandardMaterial3D = mi.material_override as StandardMaterial3D
	if mat != null:
		mat.albedo_color = Color(COR_SELO.r, COR_SELO.g, COR_SELO.b, COR_SELO.a * fator)


## Faixa (quad) horizontal no plano XZ entre a e b com a largura dada.
static func _risco(malha: ImmediateMesh, a: Vector3, b: Vector3, largura: float) -> void:
	var dif: Vector3 = b - a
	if dif.length_squared() < 0.000001:
		return
	var perp: Vector3 = dif.cross(Vector3.UP).normalized() * (largura * 0.5)
	var a0: Vector3 = a - perp
	var a1: Vector3 = a + perp
	var b0: Vector3 = b - perp
	var b1: Vector3 = b + perp
	malha.surface_add_vertex(a0)
	malha.surface_add_vertex(b0)
	malha.surface_add_vertex(b1)
	malha.surface_add_vertex(a0)
	malha.surface_add_vertex(b1)
	malha.surface_add_vertex(a1)


# --- Raio em zigue-zague ------------------------------------------------------------------------

static func _criar_raio(pai: Node, ponto: Vector3, indice: int, direita: Vector3, escala: float) -> void:
	var raiz := Node3D.new()
	raiz.name = "RaioCristal"
	pai.add_child(raiz)
	raiz.global_position = ponto
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (indice + 1) + 17
	var caminhos: Array = []
	# Caminho principal: vértice no chão -> topo a ~9 m, com desvios alternados (zigue-zague).
	var segmentos: int = 7
	var principal: Array[Vector3] = []
	var desvio_atual: float = 0.0
	for k: int in range(segmentos + 1):
		var t: float = float(k) / float(segmentos)
		var y: float = ALTURA_RAIO * (1.0 - t) * escala
		if k > 0 and k < segmentos:
			var amplitude: float = 0.42 * (0.5 + 0.5 * sin(PI * t)) * escala
			var sinal: float = 1.0 if k % 2 == 1 else -1.0
			desvio_atual = sinal * amplitude * rng.randf_range(0.45, 1.0)
		if k == segmentos:
			desvio_atual = 0.0
		principal.append(Vector3(0.0, y, 0.0) + direita * desvio_atual)
	caminhos.append({"pontos": principal, "fator": 1.0})
	# 1–2 ramificações finas saindo de lados opostos da parte alta do raio.
	var qtd_ramos: int = 2 if indice % 2 == 0 else 1
	for m: int in range(qtd_ramos):
		var base_k: int = 2 + m * 2
		if base_k >= segmentos - 1:
			break
		var origem: Vector3 = principal[base_k]
		var sinal_ramo: float = 1.0 if (m + indice) % 2 == 0 else -1.0
		var alcance: float = rng.randf_range(0.55, 0.95) * escala
		var queda: float = rng.randf_range(1.2, 1.9) * escala
		var dobra: float = rng.randf_range(0.18, 0.35) * escala * sinal_ramo
		var ramo: Array[Vector3] = [
			origem,
			origem + direita * (sinal_ramo * alcance * 0.45 + dobra) - Vector3(0.0, queda * 0.42, 0.0),
			origem + direita * (sinal_ramo * alcance) - Vector3(0.0, queda, 0.0),
		]
		caminhos.append({"pontos": ramo, "fator": 0.55})
	# Camadas: halo ciano mais largo por trás + núcleo branco-dourado fino na frente.
	var camadas: Array = [
		["Halo", COR_HALO, 0.11, 0.24],
		["Nucleo", COR_NUCLEO, 0.032, 0.075],
	]
	for camada: Array in camadas:
		var malha := ImmediateMesh.new()
		malha.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for caminho: Dictionary in caminhos:
			var pts: Array = caminho["pontos"]
			var fator: float = float(caminho["fator"])
			var total: int = pts.size()
			for k: int in range(total - 1):
				var ta: float = float(k) / float(maxi(total - 1, 1))
				var tb: float = float(k + 1) / float(maxi(total - 1, 1))
				var wa: float = lerpf(float(camada[2]), float(camada[3]), ta) * fator * escala
				var wb: float = lerpf(float(camada[2]), float(camada[3]), tb) * fator * escala
				_fita(malha, pts[k] as Vector3, pts[k + 1] as Vector3, direita, wa, wb)
		malha.surface_end()
		var mat := _material_aditivo(camada[1] as Color)
		var mi := MeshInstance3D.new()
		mi.name = str(camada[0])
		mi.mesh = malha
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(mi)
	var luz := OmniLight3D.new()
	luz.name = "Clarao"
	luz.light_color = COR_NUCLEO
	luz.light_energy = 2.4
	luz.omni_range = 4.5 * escala
	luz.position = Vector3(0.0, 0.6, 0.0)
	raiz.add_child(luz)
	var t := raiz.create_tween().set_parallel(true)
	t.tween_method(func(v: float) -> void: _piscar_raio(raiz, v), 0.0, 1.0, DURACAO_RAIO)
	t.tween_property(luz, "light_energy", 0.0, DURACAO_RAIO).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(raiz.queue_free)


static func _fita(malha: ImmediateMesh, a: Vector3, b: Vector3, direita: Vector3, wa: float, wb: float) -> void:
	var a0: Vector3 = a - direita * (wa * 0.5)
	var a1: Vector3 = a + direita * (wa * 0.5)
	var b0: Vector3 = b - direita * (wb * 0.5)
	var b1: Vector3 = b + direita * (wb * 0.5)
	malha.surface_add_vertex(a0)
	malha.surface_add_vertex(b0)
	malha.surface_add_vertex(b1)
	malha.surface_add_vertex(a0)
	malha.surface_add_vertex(b1)
	malha.surface_add_vertex(a1)


## Piscada rápida (~0,2 s) e fade: t vai de 0 a 1 ao longo de DURACAO_RAIO.
static func _piscar_raio(raiz: Node3D, t: float) -> void:
	var pisca: float = 1.0 if fmod(t * 8.0, 2.0) < 1.0 else 0.3
	var atenua: float = 1.0 - smoothstep(0.55, 1.0, t)
	var f: float = pisca * atenua
	for par: Array in [["Halo", COR_HALO], ["Nucleo", COR_NUCLEO]]:
		var mi: MeshInstance3D = raiz.get_node_or_null(str(par[0])) as MeshInstance3D
		if mi == null:
			continue
		var mat: StandardMaterial3D = mi.material_override as StandardMaterial3D
		if mat == null:
			continue
		var c: Color = par[1] as Color
		mat.albedo_color = Color(c.r, c.g, c.b, c.a * f)


# --- Impacto cristalino -------------------------------------------------------------------------

static func _criar_estilhacos(pai: Node, ponto: Vector3, indice: int, escala: float) -> void:
	var qtd: int = 3 + (indice % 2)
	var mat_ciano: StandardMaterial3D = CrystalVisual.criar_material_cristal(COR_CRISTAL, COR_BRILHO, CrystalVisual.EMISSAO_CRISTAL)
	var mat_ouro: StandardMaterial3D = CrystalVisual.criar_material_cristal(COR_CRISTAL_OURO, COR_BRILHO, CrystalVisual.EMISSAO_CRISTAL)
	var rng := RandomNumberGenerator.new()
	rng.seed = 104729 * (indice + 3) + 5
	for j: int in range(qtd):
		var raio: float = rng.randf_range(0.05, 0.075) * escala
		var corpo: float = rng.randf_range(0.22, 0.34) * escala
		var ponta: float = rng.randf_range(0.24, 0.36) * escala
		var malha: ArrayMesh = CrystalVisual.criar_malha_lanca(raio, corpo, ponta, 0.05 * escala, 6, 18.0)
		var espinho := MeshInstance3D.new()
		espinho.name = "EstilhacoCristal"
		espinho.mesh = malha
		espinho.material_override = mat_ciano if (indice + j) % 2 == 0 else mat_ouro
		espinho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pai.add_child(espinho)
		var ang: float = float(indice) * 1.3 + float(j) * TAU / float(qtd) + rng.randf_range(-0.3, 0.3)
		var radial := Vector3(cos(ang), 0.0, sin(ang))
		var inclinacao: float = deg_to_rad(rng.randf_range(18.0, 42.0))
		var eixo: Vector3 = Vector3.UP.cross(radial).normalized()
		var base := Basis(eixo, inclinacao)
		var pos: Vector3 = ponto + radial * (0.12 * escala) + Vector3(0.0, -0.05 * escala, 0.0)
		espinho.global_transform = Transform3D(base, pos)
		espinho.scale = Vector3.ONE * 0.05
		var t := espinho.create_tween()
		t.tween_property(espinho, "scale", Vector3.ONE * escala, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_interval(ESPERA_ESTILHACO)
		t.tween_property(espinho, "scale", Vector3.ONE * 0.04, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(espinho.queue_free)


## Flash curto no chão (disco aditivo raso, sem aro grosso) sob o ponto do impacto.
static func _criar_flash_chao(pai: Node, ponto: Vector3, escala: float) -> void:
	var malha := ImmediateMesh.new()
	malha.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var lados: int = 14
	var raio: float = 0.55 * escala
	for k: int in range(lados):
		var a0: float = TAU * float(k) / float(lados)
		var a1: float = TAU * float(k + 1) / float(lados)
		malha.surface_add_vertex(Vector3.ZERO)
		malha.surface_add_vertex(Vector3(cos(a0), 0.0, sin(a0)) * raio)
		malha.surface_add_vertex(Vector3(cos(a1), 0.0, sin(a1)) * raio)
	malha.surface_end()
	var mat := _material_aditivo(COR_FLASH)
	var flash := MeshInstance3D.new()
	flash.name = "FlashChao"
	flash.mesh = malha
	flash.material_override = mat
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(flash)
	flash.global_position = ponto + Vector3(0.0, 0.03, 0.0)
	flash.scale = Vector3.ONE * 0.5
	var t := flash.create_tween().set_parallel(true)
	t.tween_property(flash, "scale", Vector3.ONE * 1.15, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(mat, "albedo_color:a", 0.0, 0.2).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(flash.queue_free)


static func _material_aditivo(cor: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = cor
	return mat
