class_name OrbAimVisual
extends Node3D
## Mira circular mágica do Orbe Mágico da Lyra (segurar [K]): aros ciano/violeta no chão,
## marcas girando, brilho extra quando travada num alvo e arco sutil ligando o cajado até a mira.

const COR_CIANO: Color = Color(0.42, 0.9, 1.0)
const COR_VIOLETA: Color = Color(0.68, 0.48, 1.0)
const RAIO_EXT: float = 0.62
const RAIO_INT: float = 0.4
const ALTURA_CHAO: float = 0.07

var _malha_chao: MeshInstance3D
var _malha_arco: MeshInstance3D
var _luz: OmniLight3D
var _tempo: float = 0.0
var _travado: bool = false


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_malha_chao = _criar_camada("MiraChao")
	_malha_arco = _criar_camada("ArcoCajado")
	_luz = OmniLight3D.new()
	_luz.name = "LuzMira"
	_luz.shadow_enabled = false
	_luz.omni_range = 2.8
	_luz.light_energy = 0.0
	add_child(_luz)
	visible = false


func _criar_camada(nome: String) -> MeshInstance3D:
	var camada := MeshInstance3D.new()
	camada.name = nome
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	camada.material_override = mat
	camada.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(camada)
	return camada


## Ponto do chão onde a mira está e se há alvo travado (brilho e pulso mais fortes).
func mostrar(origem: Vector3, ponto: Vector3, travado: bool, delta: float) -> void:
	visible = true
	_tempo += delta
	_travado = travado
	_construir_chao(ponto + Vector3(0.0, ALTURA_CHAO, 0.0), travado)
	_construir_arco(origem, ponto + Vector3(0.0, 0.06, 0.0), travado)
	_luz.visible = true
	_luz.global_position = ponto + Vector3(0.0, 0.5, 0.0)
	_luz.light_color = COR_CIANO.lerp(COR_VIOLETA, 0.5 + 0.5 * sin(_tempo * 4.0))
	_luz.light_energy = 1.15 if travado else 0.55


func esconder() -> void:
	visible = false
	if _luz != null:
		_luz.visible = false


func _construir_chao(ponto: Vector3, travado: bool) -> void:
	var malha := ImmediateMesh.new()
	var pulso: float = 1.0 + (0.06 * sin(_tempo * 8.0) if travado else 0.025 * sin(_tempo * 4.0))
	var brilho: float = 1.0 if travado else 0.72
	var alfa: float = 0.95 if travado else 0.66
	var cor_a: Color = COR_CIANO.lerp(Color(1.0, 1.0, 1.0), 0.3 if travado else 0.0)
	var cor_b: Color = COR_VIOLETA.lerp(Color(1.0, 1.0, 1.0), 0.25 if travado else 0.0)
	var giro: float = _tempo * (2.0 if travado else 0.6)
	_adicionar_anel(malha, ponto, RAIO_EXT * pulso, 0.055, 40, giro, cor_a, cor_b, alfa * brilho)
	_adicionar_anel(malha, ponto, RAIO_INT, 0.022, 32, -giro * 0.7, cor_b, cor_a, alfa * 0.75 * brilho)
	for k: int in range(4):
		var ang: float = giro + float(k) * PI * 0.5
		var direcao := Vector3(cos(ang), 0.0, sin(ang))
		var lateral := Vector3(-sin(ang), 0.0, cos(ang))
		var r0: float = (RAIO_EXT + 0.1) * pulso
		var r1: float = r0 + 0.2
		var meia: float = 0.06
		var cor: Color = cor_a.lerp(cor_b, float(k % 2))
		_adicionar_quad(malha, ponto + direcao * r0, ponto + direcao * r1, lateral, meia, cor, alfa * brilho)
	# Losango central (4 triângulos, pois ImmediateMesh não tem leque de triângulos).
	var r_c: float = 0.085 * pulso
	var cor_c: Color = Color(cor_a.r, cor_a.g, cor_a.b, alfa * brilho)
	malha.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in range(4):
		var a0: float = float(k) * PI * 0.5
		var a1: float = float(k + 1) * PI * 0.5
		malha.surface_set_color(cor_c)
		malha.surface_add_vertex(ponto)
		malha.surface_add_vertex(ponto + Vector3(cos(a0), 0.0, sin(a0)) * r_c)
		malha.surface_add_vertex(ponto + Vector3(cos(a1), 0.0, sin(a1)) * r_c)
	malha.surface_end()
	_malha_chao.mesh = malha


func _adicionar_anel(malha: ImmediateMesh, centro: Vector3, raio: float, espessura: float, segmentos: int, rot: float, cor_a: Color, cor_b: Color, alfa: float) -> void:
	malha.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in range(segmentos + 1):
		var t: float = float(i) / float(segmentos)
		var ang: float = rot + TAU * t
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var mistura: float = 0.5 + 0.5 * sin(ang * 2.0 + _tempo * 3.0)
		var cor: Color = cor_a.lerp(cor_b, mistura)
		var r_int: float = raio - espessura * 0.5
		var r_ext: float = raio + espessura * 0.5
		malha.surface_set_color(Color(cor.r, cor.g, cor.b, alfa * 0.25))
		malha.surface_add_vertex(centro + dir * r_int)
		malha.surface_set_color(Color(cor.r, cor.g, cor.b, alfa))
		malha.surface_add_vertex(centro + dir * r_ext)
	malha.surface_end()


func _adicionar_quad(malha: ImmediateMesh, inicio: Vector3, fim: Vector3, lateral: Vector3, meia_largura: float, cor: Color, alfa: float) -> void:
	malha.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var a: Vector3 = inicio - lateral * meia_largura
	var b: Vector3 = inicio + lateral * meia_largura
	var c: Vector3 = fim - lateral * meia_largura * 0.2
	var d: Vector3 = fim + lateral * meia_largura * 0.2
	malha.surface_set_color(Color(cor.r, cor.g, cor.b, alfa))
	malha.surface_add_vertex(a)
	malha.surface_add_vertex(b)
	malha.surface_set_color(Color(cor.r, cor.g, cor.b, alfa * 0.35))
	malha.surface_add_vertex(c)
	malha.surface_add_vertex(d)
	malha.surface_end()


## Arco curvo fino do cajado até o ponto mirado (bezier quadrática), mais forte quando travado.
func _construir_arco(origem: Vector3, destino: Vector3, travado: bool) -> void:
	var malha := ImmediateMesh.new()
	var distancia: float = origem.distance_to(destino)
	if distancia < 0.15:
		_malha_arco.mesh = malha
		return
	var alfa: float = 0.62 if travado else 0.4
	var cor_a: Color = COR_CIANO.lerp(Color(1.0, 1.0, 1.0), 0.25 if travado else 0.0)
	var cor_b: Color = COR_VIOLETA.lerp(Color(1.0, 1.0, 1.0), 0.2 if travado else 0.0)
	var controle: Vector3 = origem.lerp(destino, 0.5) + Vector3(0.0, maxf(0.55, distancia * 0.22), 0.0)
	var segmentos: int = 18
	var largura: float = 0.045 if travado else 0.032
	malha.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var anterior: Vector3 = origem
	for i: int in range(segmentos + 1):
		var t: float = float(i) / float(segmentos)
		var ponto: Vector3 = origem.lerp(controle, t).lerp(controle.lerp(destino, t), t)
		var seguinte: Vector3 = origem.lerp(controle, minf(t + 0.05, 1.0)).lerp(controle.lerp(destino, minf(t + 0.05, 1.0)), minf(t + 0.05, 1.0))
		var tangente: Vector3 = (seguinte - anterior) if i > 0 else (ponto - origem)
		if tangente.length_squared() < 0.000001:
			tangente = destino - origem
		var lado: Vector3 = tangente.normalized().cross(Vector3.UP)
		if lado.length_squared() < 0.0001:
			lado = Vector3.RIGHT
		lado = lado.normalized() * largura * lerpf(1.0, 0.55, t)
		var cor: Color = cor_a.lerp(cor_b, t)
		var alfa_t: float = alfa * (0.85 if i == 0 else 1.0) * (1.0 - 0.55 * t)
		malha.surface_set_color(Color(cor.r, cor.g, cor.b, alfa_t * 0.2))
		malha.surface_add_vertex(ponto - lado)
		malha.surface_set_color(Color(cor.r, cor.g, cor.b, alfa_t))
		malha.surface_add_vertex(ponto + lado)
		anterior = ponto
	malha.surface_end()
	_malha_arco.mesh = malha
