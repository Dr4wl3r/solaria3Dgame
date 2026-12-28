class_name VfxHelper
extends RefCounted
## Efeitos visuais estilizados compartilhados: texturas macias geradas em memória (brilho redondo,
## faísca alongada, anel fino e nuvem), anéis de choque no chão, fagulhas em espiral, poeira,
## flashes de luz, rastros de dash e números flutuantes 3D. Nada aqui usa quadrado sem textura.

const TAM_BRILHO: int = 128
const TAM_FAISCA: int = 64
const TAM_ANEL: int = 256
const TAM_NUVEM: int = 96

static var _tex_brilho: ImageTexture
static var _tex_faisca: ImageTexture
static var _tex_anel: ImageTexture
static var _tex_nuvem: ImageTexture


# --- Texturas procedurais (cacheadas) ----------------------------------------------------------

## Brilho redondo macio: branco no centro, alpha caindo suavemente até zero na borda.
static func textura_brilho() -> ImageTexture:
	if _tex_brilho == null:
		var n: int = TAM_BRILHO
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var c: float = float(n) * 0.5
		for y: int in range(n):
			for x: int in range(n):
				var d: float = Vector2(float(x) + 0.5 - c, float(y) + 0.5 - c).length() / c
				var a: float = clampf(1.0 - d, 0.0, 1.0)
				a = a * a * (3.0 - 2.0 * a)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
		_tex_brilho = ImageTexture.create_from_image(img)
	return _tex_brilho


## Faísca alongada (eixo Y): ponta brilhante, cauda que some — pensada para partículas alinhadas à direção.
static func textura_faisca() -> ImageTexture:
	if _tex_faisca == null:
		var n: int = TAM_FAISCA
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y: int in range(n):
			var v: float = (float(y) + 0.5) / float(n) * 2.0 - 1.0
			for x: int in range(n):
				var u: float = (float(x) + 0.5) / float(n) * 2.0 - 1.0
				var a: float = exp(-(u * u * 14.0 + v * v * 2.2))
				a *= clampf(1.0 - v * v, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(a, 0.0, 1.0)))
		_tex_faisca = ImageTexture.create_from_image(img)
	return _tex_faisca


## Anel fino e luminoso com borda interna/esquerda suaves (usado em ondas e na poção).
static func textura_anel() -> ImageTexture:
	if _tex_anel == null:
		var n: int = TAM_ANEL
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var c: float = float(n) * 0.5
		for y: int in range(n):
			for x: int in range(n):
				var r: float = Vector2(float(x) + 0.5 - c, float(y) + 0.5 - c).length() / c
				var a: float = smoothstep(0.78, 0.86, r) * (1.0 - smoothstep(0.88, 0.97, r))
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
		_tex_anel = ImageTexture.create_from_image(img)
	return _tex_anel


## Nuvem/puff macio e levemente irregular para poeira e morte de inimigo.
static func textura_nuvem() -> ImageTexture:
	if _tex_nuvem == null:
		var n: int = TAM_NUVEM
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var c: float = float(n) * 0.5
		for y: int in range(n):
			for x: int in range(n):
				var p := Vector2(float(x) + 0.5 - c, float(y) + 0.5 - c) / c
				var d: float = p.length()
				var ondulacao: float = 0.08 * sin(atan2(p.y, p.x) * 5.0 + d * 7.0)
				var a: float = clampf(1.0 - d + ondulacao, 0.0, 1.0)
				a = a * a * (3.0 - 2.0 * a)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
		_tex_nuvem = ImageTexture.create_from_image(img)
	return _tex_nuvem


# --- Materiais e malhas de partícula -----------------------------------------------------------

## Material billboard com textura macia; `aditivo` usa blend ADD, senão MIX.
static func material_textura(texto: Texture2D, cor: Color, aditivo: bool = true, billboard: bool = true) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if aditivo else BaseMaterial3D.BLEND_MODE_MIX
	mat.albedo_texture = texto
	mat.albedo_color = cor
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
	return mat


static func _quad(textura: Texture2D, tamanho: float, cor: Color, aditivo: bool = true, billboard: bool = true) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(tamanho, tamanho)
	quad.material = material_textura(textura, cor, aditivo, billboard)
	return quad


static func _limpar(pai: Node, no: Node, segundos: float) -> void:
	if pai == null or not pai.is_inside_tree() or no == null:
		return
	# Captura só o instance_id: se a cena for recarregada antes do timer, não há erro de lambda.
	var id: int = no.get_instance_id()
	var temporizador: SceneTreeTimer = pai.get_tree().create_timer(segundos)
	temporizador.timeout.connect(func() -> void:
		var obj: Object = instance_from_id(id)
		if obj != null and obj is Node and is_instance_valid(obj):
			(obj as Node).queue_free())


# --- Explosões, rajadas e poeira -----------------------------------------------------------------

## Explosão radial de partículas macias. `tipo`: &"brilho" (bolinhas), &"faisca" (riscos) ou &"nuvem" (puffs).
static func explosao(pai: Node, pos: Vector3, cor: Color, quantidade: int = 12, velocidade: float = 3.0,
		tamanho: float = 0.22, duracao: float = 0.45, tipo: StringName = &"brilho",
		direcao: Vector3 = Vector3.UP, spread: float = 180.0, gravidade: float = -5.0) -> CPUParticles3D:
	if pai == null or not pai.is_inside_tree():
		return null
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = maxi(quantidade, 1)
	p.lifetime = maxf(duracao, 0.05)
	p.explosiveness = 1.0
	p.local_coords = false
	p.direction = direcao if direcao.length_squared() > 0.0001 else Vector3.UP
	p.spread = spread
	p.initial_velocity_min = velocidade * 0.45
	p.initial_velocity_max = velocidade
	p.gravity = Vector3(0.0, gravidade, 0.0)
	p.damping_min = 1.5
	p.damping_max = 3.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.08
	match tipo:
		&"faisca":
			p.mesh = _quad(textura_faisca(), tamanho * 2.6, Color.WHITE, true, true)
			p.particle_flag_align_y = true
			p.scale_amount_min = 0.6
			p.scale_amount_max = 1.2
		&"nuvem":
			p.mesh = _quad(textura_nuvem(), tamanho * 2.4, Color.WHITE, false, true)
			p.damping_min = 0.8
			p.damping_max = 1.6
			var curva := Curve.new()
			curva.add_point(Vector2(0.0, 0.55))
			curva.add_point(Vector2(1.0, 1.35))
			p.scale_amount_curve = curva
			p.scale_amount_min = 0.7
			p.scale_amount_max = 1.3
		_:
			p.mesh = _quad(textura_brilho(), tamanho * 2.0, Color.WHITE, true, true)
			p.particle_flag_align_y = false
			p.scale_amount_min = 0.55
			p.scale_amount_max = 1.35
	var rampa := Gradient.new()
	rampa.set_color(0, Color(cor.r, cor.g, cor.b, 1.0))
	rampa.set_color(1, Color(cor.r, cor.g, cor.b, 0.0))
	p.color_ramp = rampa
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(p)
	p.global_position = pos
	p.emitting = true
	_limpar(pai, p, p.lifetime + 0.35)
	return p


## Rajada direcional (impacto de espada/machado): faíscas alongadas na direção do golpe.
static func rajada(pai: Node, pos: Vector3, direcao: Vector3, cor: Color, quantidade: int = 12,
		velocidade: float = 8.0, spread: float = 45.0, tamanho: float = 0.18, duracao: float = 0.22) -> CPUParticles3D:
	var dir: Vector3 = direcao
	if dir.length_squared() < 0.0001:
		dir = Vector3.FORWARD
	return explosao(pai, pos, cor, quantidade, velocidade, tamanho, duracao, &"faisca", dir.normalized(), spread, -10.0)


## Poeira/estilhaços arredondados saltando do chão.
static func poeira(pai: Node, pos: Vector3, cor: Color, quantidade: int = 10, raio: float = 0.6, duracao: float = 0.7) -> void:
	if pai == null or not pai.is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = maxi(quantidade, 1)
	p.lifetime = maxf(duracao, 0.1)
	p.explosiveness = 0.9
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0.0, -0.8, 0.0)
	p.damping_min = 1.2
	p.damping_max = 2.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = maxf(raio * 0.3, 0.2)
	p.mesh = _quad(textura_nuvem(), 0.75, Color.WHITE, false, true)
	var curva := Curve.new()
	curva.add_point(Vector2(0.0, 0.5))
	curva.add_point(Vector2(1.0, 1.4))
	p.scale_amount_curve = curva
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.25
	var rampa := Gradient.new()
	rampa.set_color(0, Color(cor.r, cor.g, cor.b, 0.0))
	rampa.add_point(0.15, Color(cor.r, cor.g, cor.b, cor.a))
	rampa.set_color(rampa.get_point_count() - 1, Color(cor.r, cor.g, cor.b, 0.0))
	p.color_ramp = rampa
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(p)
	p.global_position = pos
	p.emitting = true
	_limpar(pai, p, p.lifetime + 0.35)


## Espiral de fagulhas redondas subindo (poção/cura, aura, coleta).
static func fagulhas_espiral(pai: Node, pos: Vector3, cor: Color, quantidade: int = 18, raio: float = 0.5,
		velocidade: float = 2.0, duracao: float = 0.8, giro: float = 5.5) -> CPUParticles3D:
	if pai == null or not pai.is_inside_tree():
		return null
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = maxi(quantidade, 1)
	p.lifetime = maxf(duracao, 0.15)
	p.explosiveness = 0.82
	p.randomness = 0.35
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = maxf(raio, 0.05)
	p.direction = Vector3.UP
	p.spread = 18.0
	p.initial_velocity_min = velocidade * 0.55
	p.initial_velocity_max = velocidade
	p.gravity = Vector3(0.0, 0.6, 0.0)
	p.damping_min = 0.6
	p.damping_max = 1.2
	# Aceleração tangencial gera o redemoinho em volta do eixo vertical.
	p.tangential_accel_min = giro * 0.6
	p.tangential_accel_max = giro
	p.mesh = _quad(textura_brilho(), 0.2, Color.WHITE, true, true)
	var curva := Curve.new()
	curva.add_point(Vector2(0.0, 0.35))
	curva.add_point(Vector2(0.25, 1.0))
	curva.add_point(Vector2(1.0, 0.45))
	p.scale_amount_curve = curva
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.4
	var rampa := Gradient.new()
	rampa.set_color(0, Color(cor.r, cor.g, cor.b, 0.0))
	rampa.add_point(0.12, Color(cor.r, cor.g, cor.b, 1.0))
	rampa.add_point(0.65, Color(cor.lerp(Color.WHITE, 0.4).r, cor.lerp(Color.WHITE, 0.4).g, cor.lerp(Color.WHITE, 0.4).b, 0.85))
	rampa.set_color(rampa.get_point_count() - 1, Color(cor.r, cor.g, cor.b, 0.0))
	p.color_ramp = rampa
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(p)
	p.global_position = pos
	p.emitting = true
	_limpar(pai, p, p.lifetime + 0.4)
	return p


# --- Anéis, flashes e auras ----------------------------------------------------------------------

## Anel luminoso rente ao chão que se expande e some (poção/cura, pisada, impacto).
static func anel_choque(pai: Node, pos: Vector3, cor: Color, raio_inicial: float, raio_final: float,
		duracao: float = 0.45, aditivo: bool = true) -> void:
	if pai == null or not pai.is_inside_tree():
		return
	var mat: StandardMaterial3D = material_textura(textura_anel(), Color(cor.r, cor.g, cor.b, 0.9), aditivo, false)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	quad.material = mat
	var anel := MeshInstance3D.new()
	anel.name = "AnelChoque"
	anel.mesh = quad
	anel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(anel)
	anel.global_position = pos
	anel.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	anel.scale = Vector3.ONE * maxf(raio_inicial, 0.05)
	var tween: Tween = anel.create_tween().set_parallel(true)
	tween.tween_property(anel, "scale", Vector3.ONE * raio_final, duracao).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, duracao).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(anel.queue_free)


## Clarão luminoso billboard curto (substitui esferas sólidas em impactos).
static func flash_brilho(pai: Node, pos: Vector3, cor: Color, tamanho: float = 0.8, duracao: float = 0.14) -> void:
	if pai == null or not pai.is_inside_tree():
		return
	var mat: StandardMaterial3D = material_textura(textura_brilho(), Color(cor.r, cor.g, cor.b, 0.9), true, true)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = mat
	var brilho := MeshInstance3D.new()
	brilho.name = "FlashBrilho"
	brilho.mesh = quad
	brilho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(brilho)
	brilho.global_position = pos
	brilho.scale = Vector3.ONE * tamanho * 0.45
	var tween: Tween = brilho.create_tween().set_parallel(true)
	tween.tween_property(brilho, "scale", Vector3.ONE * tamanho, duracao).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, duracao).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(brilho.queue_free)


## Luz pontual curta (impactos, moedas, cura).
static func flash_luz(pai: Node, pos: Vector3, cor: Color, energia: float = 2.4, alcance: float = 2.6, duracao: float = 0.12) -> void:
	if pai == null or not pai.is_inside_tree():
		return
	var luz := OmniLight3D.new()
	luz.light_color = cor
	luz.light_energy = energia
	luz.omni_range = alcance
	luz.shadow_enabled = false
	pai.add_child(luz)
	luz.global_position = pos
	var tween: Tween = luz.create_tween()
	tween.tween_property(luz, "light_energy", 0.0, duracao).set_ease(Tween.EASE_IN)
	tween.tween_callback(luz.queue_free)


## Aura pulsante presa ao personagem (cura/poção, início de dash).
static func aura_pulso(alvo: Node3D, cor: Color, altura: float = 0.95, tamanho: float = 1.9, duracao: float = 0.5) -> void:
	if alvo == null or not is_instance_valid(alvo) or not alvo.is_inside_tree():
		return
	var mat: StandardMaterial3D = material_textura(textura_brilho(), Color(cor.r, cor.g, cor.b, 0.55), true, true)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = mat
	var aura := MeshInstance3D.new()
	aura.name = "AuraPulso"
	aura.mesh = quad
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	alvo.add_child(aura)
	aura.position = Vector3(0.0, altura, 0.0)
	aura.scale = Vector3.ONE * tamanho * 0.55
	var tween: Tween = aura.create_tween().set_parallel(true)
	tween.tween_property(aura, "scale", Vector3.ONE * tamanho * 1.15, duracao).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, duracao).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(aura.queue_free)


# --- Rastro de dash e números flutuantes ---------------------------------------------------------

## Silhueta luminosa macia deixada no caminho do dash (some em ~0,25 s).
static func rastro_fantasma(pai: Node, pos: Vector3, cor: Color, altura: float = 1.75) -> void:
	if pai == null or not pai.is_inside_tree():
		return
	var mat: StandardMaterial3D = material_textura(textura_brilho(), Color(cor.r, cor.g, cor.b, 0.5), true, true)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.85, 1.0)
	quad.material = mat
	var rastro := MeshInstance3D.new()
	rastro.name = "RastroDash"
	rastro.mesh = quad
	rastro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(rastro)
	rastro.global_position = pos + Vector3(0.0, altura * 0.5, 0.0)
	rastro.scale = Vector3(1.0, altura, 1.0)
	var tween: Tween = rastro.create_tween().set_parallel(true)
	tween.tween_property(rastro, "scale", Vector3(0.45, altura * 1.15, 0.45), 0.26).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.26).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(rastro.queue_free)


## Formata dano/quantidade: inteiro quando arredondado, senão 1 casa decimal ("1.5").
static func formatar_numero(valor: float) -> String:
	if absf(valor - roundf(valor)) < 0.05:
		return str(int(roundf(valor)))
	return "%.1f" % valor


## Número flutuante 3D nítido (contorno escuro), que sobe e some com pop.
static func numero(pai: Node, pos: Vector3, texto: String, cor: Color = Color.WHITE, escala: float = 1.0) -> void:
	if pai == null or not pai.is_inside_tree() or texto.is_empty():
		return
	var label := Label3D.new()
	label.name = "NumeroFlutuante"
	label.text = texto
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.shaded = false
	label.fixed_size = false
	label.font_size = 72
	label.pixel_size = 0.0048 * escala
	label.outline_size = 22
	label.modulate = cor
	label.outline_modulate = Color(0.05, 0.03, 0.02, 0.95)
	label.render_priority = 10
	label.outline_render_priority = 9
	pai.add_child(label)
	var desvio := Vector3(randf_range(-0.18, 0.18), 0.0, randf_range(-0.12, 0.12))
	label.global_position = pos + desvio
	label.scale = Vector3.ONE * 0.55
	var alvo_pos: Vector3 = label.global_position + Vector3(0.0, 0.95, 0.0)
	var tween: Tween = label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "scale", Vector3.ONE * 1.12, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "global_position", alvo_pos, 0.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.26).set_delay(0.46).set_ease(Tween.EASE_IN)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.26).set_delay(0.46).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)
