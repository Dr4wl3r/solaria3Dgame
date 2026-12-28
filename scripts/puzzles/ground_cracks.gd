class_name GroundCracks
extends RefCounted
## Rachaduras radiais procedurais no chão — exclusivas dos impactos pesados do Bram.
## Textura gerada em código (ImageTexture) num plano rente ao piso (raycast para baixo, ~0,02 m acima),
## fade-out suave nos últimos 1,2 s e remoção automática. No máximo 10 simultâneas (a mais antiga sai).

const DURACAO_PADRAO: float = 5.0
const FADE_FINAL: float = 1.2
const MAXIMO_SIMULTANEAS: int = 10
const ALTURA_SOBRE_O_SOLO: float = 0.02
const COR_PADRAO: Color = Color(0.075, 0.06, 0.05, 0.94)
const GRUPO: StringName = &"ground_cracks"
const VARIANTES: int = 4
const TAMANHO_TEXTURA: int = 256

static var _texturas: Array[ImageTexture] = []
static var _proxima_ordem: int = 0


## Cria uma rachadura em `ponto_impacto` (assentada no piso real via raycast para baixo).
## `tamanho` é o lado do plano em metros (as fissuras alcançam ~0,47 * tamanho de raio).
static func criar(pai: Node, ponto_impacto: Vector3, tamanho: float = 3.8, duracao: float = DURACAO_PADRAO, cor: Color = COR_PADRAO) -> MeshInstance3D:
	if pai == null or not (pai is Node3D) or not pai.is_inside_tree():
		return null
	var mundo: Node3D = pai as Node3D
	var posicao: Vector3 = ponto_impacto
	var normal: Vector3 = Vector3.UP
	var espaco: PhysicsDirectSpaceState3D = mundo.get_world_3d().direct_space_state
	if espaco != null:
		var consulta := PhysicsRayQueryParameters3D.create(ponto_impacto + Vector3.UP * 0.6, ponto_impacto + Vector3.DOWN * 5.0, 1)
		consulta.collide_with_areas = false
		var acerto: Dictionary = espaco.intersect_ray(consulta)
		if not acerto.is_empty():
			posicao = acerto["position"] as Vector3
			var n: Vector3 = (acerto["normal"] as Vector3).normalized()
			if n.dot(Vector3.UP) > 0.5:
				normal = n

	# Limite de rachaduras simultâneas: remove a mais antiga antes de criar a nova.
	var existentes: Array = mundo.get_tree().get_nodes_in_group(GRUPO)
	existentes.sort_custom(func(a: Node, b: Node) -> bool: return int(a.get_meta("ordem", 0)) < int(b.get_meta("ordem", 0)))
	while existentes.size() >= MAXIMO_SIMULTANEAS:
		var antiga: Node = existentes.pop_front()
		antiga.remove_from_group(GRUPO)
		antiga.queue_free()

	_proxima_ordem += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * _proxima_ordem + 13
	var textura: ImageTexture = _obter_textura(rng.randi() % VARIANTES)

	var plano := PlaneMesh.new()
	plano.size = Vector2(tamanho, tamanho)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.albedo_texture = textura
	material.albedo_color = cor
	material.render_priority = 2

	var rachadura := MeshInstance3D.new()
	rachadura.name = "Rachadura"
	rachadura.mesh = plano
	rachadura.material_override = material
	rachadura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rachadura.add_to_group(GRUPO)
	rachadura.set_meta("ordem", _proxima_ordem)
	pai.add_child(rachadura)

	var base := Basis.IDENTITY
	if normal.dot(Vector3.UP) < 0.9999:
		var eixo: Vector3 = Vector3.UP.cross(normal)
		if eixo.length_squared() > 0.0001:
			base = Basis(eixo.normalized(), Vector3.UP.angle_to(normal))
	base = base * Basis(Vector3.UP, rng.randf() * TAU)
	rachadura.global_transform = Transform3D(base, posicao + normal * ALTURA_SOBRE_O_SOLO)

	# Dura ~5 s e some suavemente nos últimos 1,2 s, liberando o nó no fim.
	var tw := rachadura.create_tween()
	var espera: float = maxf(duracao - FADE_FINAL, 0.0)
	if espera > 0.0:
		tw.tween_interval(espera)
	tw.tween_property(material, "albedo_color:a", 0.0, FADE_FINAL).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(rachadura.queue_free)
	return rachadura


static func _obter_textura(indice: int) -> ImageTexture:
	if _texturas.is_empty():
		for i: int in range(VARIANTES):
			_texturas.append(_gerar_textura(1337 + i * 7919))
	return _texturas[clampi(indice, 0, _texturas.size() - 1)]


static func _gerar_textura(semente: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var n: int = TAMANHO_TEXTURA
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 1.0, 1.0, 0.0))
	var c := Vector2(float(n) * 0.5, float(n) * 0.5)

	# Mancha de impacto: núcleo escuro e suave (vários discos com alpha baixo).
	for i: int in range(24):
		var t: float = float(i) / 23.0
		_pintar_disco(img, c, lerpf(float(n) * 0.17, float(n) * 0.02, t), 0.055, n)

	# Fissuras radiais irregulares com ramificações.
	var raios: int = 7 + rng.randi() % 3
	var base_ang: float = rng.randf() * TAU
	for i: int in range(raios):
		var ang: float = base_ang + TAU * float(i) / float(raios) + rng.randf_range(-0.2, 0.2)
		var comprimento: float = float(n) * rng.randf_range(0.30, 0.47)
		var passos: int = maxi(int(comprimento / 2.0), 4)
		var pos := c
		var dir := Vector2(cos(ang), sin(ang))
		var radial := Vector2(cos(ang), sin(ang))
		for p: int in range(passos):
			var t: float = float(p) / float(passos)
			dir = dir.rotated(rng.randf_range(-0.28, 0.28))
			dir = (dir + radial * 0.22).normalized()
			pos += dir * 2.0
			_pintar_disco(img, pos, lerpf(2.4, 0.55, t), 1.0 - t * 0.3, n)
			if p > int(passos * 0.3) and p < int(passos * 0.85) and rng.randf() < 0.07:
				_ramificar(img, rng, pos, dir, int(passos * 0.25), n)
	return ImageTexture.create_from_image(img)


static func _ramificar(img: Image, rng: RandomNumberGenerator, inicio: Vector2, dir_original: Vector2, passos: int, n: int) -> void:
	var lado: float = 1.0 if rng.randf() < 0.5 else -1.0
	var dir: Vector2 = dir_original.rotated(rng.randf_range(0.45, 0.95) * lado)
	var pos: Vector2 = inicio
	var total: int = maxi(passos, 2)
	for q: int in range(total):
		var t: float = float(q) / float(total)
		dir = dir.rotated(rng.randf_range(-0.3, 0.3))
		pos += dir * 2.0
		_pintar_disco(img, pos, lerpf(1.3, 0.5, t), 0.8 * (1.0 - t * 0.6), n)


static func _pintar_disco(img: Image, centro: Vector2, raio: float, alpha: float, n: int) -> void:
	var x0: int = maxi(0, int(floor(centro.x - raio - 1.0)))
	var x1: int = mini(n - 1, int(ceil(centro.x + raio + 1.0)))
	var y0: int = maxi(0, int(floor(centro.y - raio - 1.0)))
	var y1: int = mini(n - 1, int(ceil(centro.y + raio + 1.0)))
	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var d: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(centro)
			var t: float = clampf(raio + 0.5 - d, 0.0, 1.0)
			if t <= 0.0:
				continue
			var a: float = alpha * t
			if a > img.get_pixel(x, y).a:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
