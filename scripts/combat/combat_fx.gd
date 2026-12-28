class_name CombatFx
extends RefCounted
## Efeitos de combate compartilhados: arcos de corte em fenda (padrão espada, machado e inimigo),
## rajada direcional de impacto, flash no alvo, onda de poeira/estilhaços, hitstop e tremor de câmera.

const ESTILO_ESPADA: StringName = &"espada"
const ESTILO_MACHADO: StringName = &"machado"
const ESTILO_INIMIGO: StringName = &"inimigo"

const ESCALA_HITSTOP: float = 0.05

static var _hitstop_fim_us: int = 0
static var _hitstop_geracao: int = 0
static var _hitstop_ativo: bool = false


# --- Hitstop central (restaura time_scale mesmo com derrota/queda/pausa) -----------------------

## Congela o tempo por `duracao` segundos reais. Chamadas sobrepostas estendem o congelamento sem
## empilhar loops; o time_scale volta a 1.0 ao terminar, ao cancelar ou se a arena entrar em Fim de Jogo.
static func hitstop(tree: SceneTree, duracao: float) -> void:
	if tree == null or duracao <= 0.0:
		return
	var fim: int = Time.get_ticks_usec() + int(duracao * 1_000_000.0)
	if _hitstop_ativo and fim <= _hitstop_fim_us:
		return
	_hitstop_fim_us = fim
	_hitstop_geracao += 1
	_hitstop_ativo = true
	Engine.time_scale = ESCALA_HITSTOP
	_aguardar_hitstop(tree, _hitstop_geracao)


static func cancelar_hitstop() -> void:
	_hitstop_geracao += 1
	_hitstop_ativo = false
	_hitstop_fim_us = 0
	Engine.time_scale = 1.0


static func _aguardar_hitstop(tree: SceneTree, geracao: int) -> void:
	while _hitstop_geracao == geracao:
		if not is_instance_valid(tree) or _jogo_em_fim(tree):
			break
		if Time.get_ticks_usec() >= _hitstop_fim_us:
			break
		await tree.create_timer(0.004, true, false, true).timeout
	if _hitstop_geracao == geracao:
		_hitstop_geracao += 1
		_hitstop_ativo = false
		_hitstop_fim_us = 0
		Engine.time_scale = 1.0


static func _jogo_em_fim(tree: SceneTree) -> bool:
	var arena: Node = tree.get_first_node_in_group("arena")
	return arena != null and arena.has_method("is_game_over") and bool(arena.call("is_game_over"))


static func tremer_camera(no: Node, intensidade: float, duracao: float) -> void:
	if no == null or not is_instance_valid(no) or not no.is_inside_tree():
		return
	var camera: Camera3D = no.get_viewport().get_camera_3d()
	if camera is CoopCamera:
		(camera as CoopCamera).screen_shake(intensidade, duracao)


# --- Rastro de corte (Slash Arc) ----------------------------------------------------------------

## Faixa curva em leque: borda externa brilhante (cortante), corpo esmaecendo para dentro e para a
## cauda atrás da arma. `lado > 0` = direita→esquerda; `lado < 0` = esquerda→direita.
static func criar_arco_corte(pai: Node, origem: Vector3, frente: Vector3, lado: float, estilo: StringName = ESTILO_ESPADA) -> void:
	if pai == null or not pai.is_inside_tree():
		return
	var dir: Vector3 = frente
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	dir = dir.normalized()
	var params: Dictionary = _parametros_arco(estilo)
	var dados: Array = _construir_arco(params, lado)
	var arco: MeshInstance3D = dados[0]
	var materiais: Array = dados[1]
	var duracao: float = float(dados[2])
	arco.name = "ArcoDeCorte"
	pai.add_child(arco)
	var inclinacao: float = deg_to_rad(float(params["inclinacao"]) * lado)
	var base: Basis = Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, inclinacao)
	arco.global_transform = Transform3D(base, origem)
	arco.scale = Vector3.ONE * 0.86
	var t := arco.create_tween().set_parallel(true)
	t.tween_property(arco, "scale", Vector3.ONE * 1.08, duracao * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for mat in materiais:
		t.tween_property(mat, "albedo_color:a", 0.0, duracao).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(arco.queue_free)
	if bool(params.get("ar", false)):
		_criar_poeira_arco(pai, origem, dir, lado, float(params["raio_externo"]))


## Antecipação curta do machado: brilho âmbar que recua antes da lâmina cruzar a frente.
static func criar_antecipacao(pai: Node, origem: Vector3, frente: Vector3, lado: float) -> void:
	if pai == null or not pai.is_inside_tree():
		return
	var dir: Vector3 = frente
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	dir = dir.normalized()
	var params: Dictionary = {
		"abertura": 58.0, "raio_externo": 2.2, "raio_interno": 1.62,
		"segmentos": 14, "duracao": 0.12, "inclinacao": -16.0,
		"largura_borda": 0.05, "ponta": false, "ar": false, "aditivo": true,
		"cor_corpo": Color(1.0, 0.52, 0.16), "cor_borda": Color(1.0, 0.86, 0.58),
		"cor_ponta": Color(1.0, 0.86, 0.58),
	}
	var dados: Array = _construir_arco(params, lado)
	var arco: MeshInstance3D = dados[0]
	var materiais: Array = dados[1]
	var duracao: float = float(dados[2])
	arco.name = "AntecipacaoMachado"
	pai.add_child(arco)
	var base: Basis = Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, deg_to_rad(-16.0 * lado))
	arco.global_transform = Transform3D(base, origem)
	arco.scale = Vector3.ONE * 1.02
	var t := arco.create_tween().set_parallel(true)
	t.tween_property(arco, "scale", Vector3.ONE * 0.72, duracao).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for mat in materiais:
		t.tween_property(mat, "albedo_color:a", 0.0, duracao).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(arco.queue_free)


static func _parametros_arco(estilo: StringName) -> Dictionary:
	match estilo:
		ESTILO_MACHADO:
			return {
				"abertura": 104.0, "raio_externo": 2.35, "raio_interno": 0.85,
				"segmentos": 22, "duracao": 0.27, "inclinacao": -16.0,
				"largura_borda": 0.085, "ponta": false, "ar": true, "aditivo": true,
				"cor_corpo": Color(1.0, 0.58, 0.20), "cor_borda": Color(1.0, 0.94, 0.78),
				"cor_ponta": Color(0.72, 0.80, 0.90),
			}
		ESTILO_INIMIGO:
			return {
				"abertura": 88.0, "raio_externo": 1.85, "raio_interno": 0.78,
				"segmentos": 18, "duracao": 0.24, "inclinacao": -14.0,
				"largura_borda": 0.065, "ponta": true, "ar": false, "aditivo": true,
				"cor_corpo": Color(1.0, 0.28, 0.10), "cor_borda": Color(1.0, 0.62, 0.26),
				"cor_ponta": Color(1.0, 0.80, 0.38),
			}
		_:
			return {
				"abertura": 68.0, "raio_externo": 1.95, "raio_interno": 1.28,
				"segmentos": 18, "duracao": 0.17, "inclinacao": -24.0,
				"largura_borda": 0.05, "ponta": true, "ar": false, "aditivo": true,
				"cor_corpo": Color(0.42, 0.82, 1.0), "cor_borda": Color(0.90, 0.98, 1.0),
				"cor_ponta": Color(1.0, 0.84, 0.40),
			}


## Gera o arco: strip interno (corpo), strip da borda cortante e, no machado, rastro de ar mais largo.
## Retorna [MeshInstance3D, Array de materiais, duração total].
static func _construir_arco(params: Dictionary, lado: float) -> Array:
	var abertura: float = deg_to_rad(float(params["abertura"]))
	var r_out: float = float(params["raio_externo"])
	var r_in: float = float(params["raio_interno"])
	var segmentos: int = int(params["segmentos"])
	var cor_corpo: Color = params["cor_corpo"]
	var cor_borda: Color = params["cor_borda"]
	var cor_ponta: Color = params["cor_ponta"]
	var tem_ponta: bool = bool(params["ponta"])
	var largura_borda: float = float(params["largura_borda"])
	var duracao: float = float(params["duracao"])
	var aditivo: bool = bool(params.get("aditivo", true))

	var malha := ImmediateMesh.new()
	var materiais: Array = []

	# Corpo: strip entre o raio interno (alfa 0) e o raio externo (alfa máximo).
	malha.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in range(segmentos + 1):
		var t: float = float(i) / float(segmentos)
		var angulo: float = lado * abertura * (1.0 - 2.0 * t)
		var alfa: float = pow(t, 1.35)
		var r_interno_t: float = lerpf(r_out, r_in, smoothstep(0.06, 1.0, t))
		var r_meio_t: float = lerpf(r_interno_t, r_out, 0.55)
		var seno: float = sin(angulo)
		var cosseno: float = cos(angulo)
		var cor_int: Color = _cor_arco(cor_corpo, cor_ponta, tem_ponta, t, 0.0)
		var cor_meio: Color = _cor_arco(cor_corpo, cor_ponta, tem_ponta, t, 0.45)
		var cor_ext: Color = _cor_arco(cor_corpo, cor_ponta, tem_ponta, t, 0.9)
		malha.surface_set_color(Color(cor_int.r, cor_int.g, cor_int.b, 0.0))
		malha.surface_add_vertex(Vector3(seno * r_interno_t, 0.0, -cosseno * r_interno_t))
		malha.surface_set_color(Color(cor_meio.r, cor_meio.g, cor_meio.b, alfa * 0.55))
		malha.surface_add_vertex(Vector3(seno * r_meio_t, 0.0, -cosseno * r_meio_t))
		malha.surface_set_color(Color(cor_ext.r, cor_ext.g, cor_ext.b, alfa))
		malha.surface_add_vertex(Vector3(seno * r_out, 0.0, -cosseno * r_out))
	malha.surface_end()
	var mat_corpo: StandardMaterial3D = _criar_material_arco(aditivo)
	malha.surface_set_material(0, mat_corpo)
	materiais.append(mat_corpo)

	# Borda cortante: faixa fina logo dentro do raio externo, mais clara/brilhante.
	malha.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var r_borda_in: float = r_out - largura_borda
	for i: int in range(segmentos + 1):
		var t: float = float(i) / float(segmentos)
		var angulo: float = lado * abertura * (1.0 - 2.0 * t)
		var alfa: float = pow(t, 0.85)
		var seno: float = sin(angulo)
		var cosseno: float = cos(angulo)
		var cor: Color = _cor_arco(cor_borda, cor_ponta, tem_ponta, t, 0.0)
		malha.surface_set_color(Color(cor.r, cor.g, cor.b, 0.0))
		malha.surface_add_vertex(Vector3(seno * r_borda_in, 0.0, -cosseno * r_borda_in))
		malha.surface_set_color(Color(cor.r, cor.g, cor.b, alfa))
		malha.surface_add_vertex(Vector3(seno * (r_out + largura_borda * 0.25), 0.0, -cosseno * (r_out + largura_borda * 0.25)))
	malha.surface_end()
	var mat_borda: StandardMaterial3D = _criar_material_arco(true)
	malha.surface_set_material(1, mat_borda)
	materiais.append(mat_borda)

	var arco := MeshInstance3D.new()
	arco.mesh = malha
	arco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var duracao_total: float = duracao

	if bool(params.get("ar", false)):
		# Rastro de ar: banda mais larga e translúcida, some um pouco depois do corte.
		var malha_ar := ImmediateMesh.new()
		malha_ar.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i: int in range(segmentos + 1):
			var t: float = float(i) / float(segmentos)
			var angulo: float = lado * abertura * 1.08 * (1.0 - 2.0 * t)
			var alfa: float = pow(t, 0.9) * 0.30
			var r_int_ar: float = lerpf(r_out + 0.25, r_in * 0.65, smoothstep(0.02, 1.0, t))
			var seno: float = sin(angulo)
			var cosseno: float = cos(angulo)
			malha_ar.surface_set_color(Color(0.82, 0.84, 0.88, 0.0))
			malha_ar.surface_add_vertex(Vector3(seno * r_int_ar, 0.0, -cosseno * r_int_ar))
			malha_ar.surface_set_color(Color(0.82, 0.84, 0.88, alfa))
			malha_ar.surface_add_vertex(Vector3(seno * (r_out + 0.3), 0.0, -cosseno * (r_out + 0.3)))
		malha_ar.surface_end()
		var mat_ar: StandardMaterial3D = _criar_material_arco(false)
		malha_ar.surface_set_material(0, mat_ar)
		var rastro_ar := MeshInstance3D.new()
		rastro_ar.name = "RastroDeAr"
		rastro_ar.mesh = malha_ar
		rastro_ar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arco.add_child(rastro_ar)
		materiais.append(mat_ar)
		duracao_total = duracao * 1.3

	return [arco, materiais, duracao_total]


## Mistura a cor principal com a cor das pontas (douradas na espada) perto das extremidades do arco.
static func _cor_arco(cor: Color, cor_ponta: Color, tem_ponta: bool, t: float, brilho: float) -> Color:
	var fator: float = 0.0
	if tem_ponta:
		if t < 0.18:
			fator = 1.0 - t / 0.18
		elif t > 0.84:
			fator = (t - 0.84) / 0.16
	var base: Color = cor.lerp(cor_ponta, fator)
	return base.lerp(Color(1.0, 1.0, 1.0), brilho * 0.35)


static func _criar_material_arco(aditivo: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	if aditivo:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return mat


static func _criar_poeira_arco(pai: Node, origem: Vector3, dir: Vector3, lado: float, raio: float) -> void:
	var direita: Vector3 = dir.cross(Vector3.UP).normalized()
	var centro: Vector3 = origem + dir * (raio * 0.55) + direita * (0.35 * lado * -1.0)
	var p := _criar_emissor_poeira(9, 0.36, 0.9, 2.2, Color(0.86, 0.82, 0.74, 0.32))
	pai.add_child(p)
	p.global_position = centro
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.55
	p.emitting = true
	_agendar_limpeza(pai, p, 0.8)


# --- Impacto físico (hit juice) ------------------------------------------------------------------

## Rajada direcional de faíscas/estilhaços no ponto real do impacto + flash aditivo rápido.
static func criar_impacto(pai: Node, ponto: Vector3, dir: Vector3, estilo: StringName) -> void:
	if pai == null or not pai.is_inside_tree():
		return
	var d: Vector3 = dir
	d.y = 0.0
	if d.length_squared() < 0.0001:
		d = Vector3.FORWARD
	d = d.normalized()
	match estilo:
		ESTILO_MACHADO:
			_criar_rajada(pai, ponto, d, Color(1.0, 0.80, 0.40), 24, 10.5, 62.0, 0.075, 0.30, -16.0, true, false)
			_criar_rajada(pai, ponto, d + Vector3(0.0, 0.35, 0.0), Color(0.74, 0.64, 0.50), 12, 6.5, 70.0, 0.14, 0.55, -15.0, false, true)
			_flash_impacto(pai, ponto, Color(1.0, 0.76, 0.38), 2.8)
		ESTILO_INIMIGO:
			_criar_rajada(pai, ponto, d, Color(1.0, 0.46, 0.22), 10, 5.6, 55.0, 0.06, 0.22, -10.0, true, false)
			_flash_impacto(pai, ponto, Color(1.0, 0.42, 0.2), 1.6)
		_:
			_criar_rajada(pai, ponto, d, Color(0.82, 0.96, 1.0), 13, 8.5, 40.0, 0.045, 0.18, -6.0, true, false)
			_flash_impacto(pai, ponto, Color(0.72, 0.94, 1.0), 1.5)


static func _criar_rajada(pai: Node, ponto: Vector3, direcao: Vector3, cor: Color, quantidade: int, velocidade: float, spread: float, tamanho: float, vida: float, gravidade: float, aditivo: bool, lasca: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = maxi(quantidade, 1)
	p.lifetime = vida
	p.explosiveness = 1.0
	p.direction = direcao
	p.spread = spread
	p.initial_velocity_min = velocidade * 0.45
	p.initial_velocity_max = velocidade
	p.gravity = Vector3(0.0, gravidade, 0.0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.1
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	if aditivo:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var caixa := BoxMesh.new()
	if lasca:
		caixa.size = Vector3(tamanho * 0.45, tamanho * 0.22, tamanho * 1.6)
		p.angular_velocity_min = -520.0
		p.angular_velocity_max = 520.0
	else:
		caixa.size = Vector3(tamanho * 0.35, tamanho * 2.6, tamanho * 0.35)
		p.particle_flag_align_y = true
	caixa.material = mat
	p.mesh = caixa
	var gradiente := Gradient.new()
	gradiente.set_color(0, Color(cor.r, cor.g, cor.b, 1.0))
	gradiente.set_color(1, Color(cor.r, cor.g, cor.b, 0.0))
	p.color_ramp = gradiente
	pai.add_child(p)
	p.global_position = ponto
	p.emitting = true
	_agendar_limpeza(pai, p, vida + 0.35)
	return p


## Flash aditivo no ponto de impacto: luz curta + esfera brilhante que expande e some.
static func _flash_impacto(pai: Node, ponto: Vector3, cor: Color, forca: float) -> void:
	var luz := OmniLight3D.new()
	luz.light_color = cor
	luz.light_energy = forca
	luz.omni_range = 2.2 + forca * 0.4
	luz.shadow_enabled = false
	pai.add_child(luz)
	luz.global_position = ponto
	var tl := luz.create_tween()
	tl.tween_property(luz, "light_energy", 0.0, 0.1).set_ease(Tween.EASE_IN)
	tl.tween_callback(luz.queue_free)
	var esfera := SphereMesh.new()
	esfera.radius = 0.3
	esfera.height = 0.6
	esfera.radial_segments = 10
	esfera.rings = 5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(cor.r, cor.g, cor.b, 0.85)
	esfera.material = mat
	var brilho := MeshInstance3D.new()
	brilho.mesh = esfera
	brilho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(brilho)
	brilho.global_position = ponto
	brilho.scale = Vector3.ONE * 0.45
	var tb := brilho.create_tween().set_parallel(true)
	tb.tween_property(brilho, "scale", Vector3.ONE * 1.55, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tb.tween_property(mat, "albedo_color:a", 0.0, 0.11).set_ease(Tween.EASE_IN)
	tb.chain().tween_callback(brilho.queue_free)


## Flash rápido (overlay aditivo) em todas as malhas do alvo atingido.
static func flash_alvo(alvo: Node, cor: Color, duracao: float = 0.1) -> void:
	if alvo == null or not is_instance_valid(alvo) or not alvo.is_inside_tree():
		return
	var malhas: Array[Node] = []
	if alvo is MeshInstance3D:
		malhas.append(alvo)
	malhas.append_array(alvo.find_children("*", "MeshInstance3D", true, false))
	if malhas.is_empty():
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = cor
	for no in malhas:
		(no as MeshInstance3D).material_overlay = mat
	var t := alvo.create_tween()
	t.tween_property(mat, "albedo_color:a", 0.0, maxf(duracao, 0.04))
	t.tween_callback(func() -> void:
		for no in malhas:
			if is_instance_valid(no):
				var mi: MeshInstance3D = no as MeshInstance3D
				if mi != null and mi.material_overlay == mat:
					mi.material_overlay = null)


# --- Poeira e estilhaços no chão (machado / pisada / mergulho) ---------------------------------

## Onda de poeira rente ao chão + estilhaços saltando: usada no Golpe Pesado, na Pisada e no mergulho.
static func criar_onda_poeira(pai: Node, pos_chao: Vector3, raio: float) -> void:
	if pai == null or not pai.is_inside_tree():
		return
	var anel := MeshInstance3D.new()
	anel.name = "OndaDePoeira"
	var toro := TorusMesh.new()
	toro.inner_radius = 0.82
	toro.outer_radius = 1.0
	toro.rings = 40
	toro.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.82, 0.74, 0.62, 0.55)
	toro.material = mat
	anel.mesh = toro
	anel.material_override = mat
	anel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(anel)
	anel.global_position = pos_chao + Vector3(0.0, 0.06, 0.0)
	anel.scale = Vector3(0.35, 0.6, 0.35)
	var t := anel.create_tween().set_parallel(true)
	t.tween_property(anel, "scale", Vector3(raio, 0.35, raio), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(mat, "albedo_color:a", 0.0, 0.42).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(anel.queue_free)
	var detritos := _criar_rajada(pai, pos_chao + Vector3(0.0, 0.12, 0.0), Vector3.UP, Color(0.68, 0.58, 0.46), 16, 6.0, 85.0, 0.16, 0.55, -17.0, false, true)
	detritos.emission_sphere_radius = 0.35
	var poeira := _criar_emissor_poeira(14, 0.5, 1.2, 2.8, Color(0.84, 0.76, 0.64, 0.34))
	pai.add_child(poeira)
	poeira.global_position = pos_chao + Vector3(0.0, 0.2, 0.0)
	poeira.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	poeira.emission_sphere_radius = maxf(raio * 0.25, 0.3)
	poeira.emitting = true
	_agendar_limpeza(pai, poeira, 1.2)


static func _criar_emissor_poeira(quantidade: int, vida: float, vel_min: float, vel_max: float, cor: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = maxi(quantidade, 1)
	p.lifetime = vida
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = vel_min
	p.initial_velocity_max = vel_max
	p.gravity = Vector3(0.0, -1.0, 0.0)
	p.damping_min = 1.5
	p.damping_max = 2.5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	var esfera := SphereMesh.new()
	esfera.radius = 0.11
	esfera.height = 0.22
	esfera.radial_segments = 6
	esfera.rings = 4
	esfera.material = mat
	p.mesh = esfera
	var gradiente := Gradient.new()
	gradiente.set_color(0, Color(cor.r, cor.g, cor.b, cor.a))
	gradiente.set_color(1, Color(cor.r, cor.g, cor.b, 0.0))
	p.color_ramp = gradiente
	return p


static func _agendar_limpeza(pai: Node, no: Node, segundos: float) -> void:
	if pai == null or not pai.is_inside_tree():
		return
	var temporizador: SceneTreeTimer = pai.get_tree().create_timer(segundos)
	temporizador.timeout.connect(func() -> void:
		if is_instance_valid(no):
			no.queue_free())
