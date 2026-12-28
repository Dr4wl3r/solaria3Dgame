class_name TitleStage3D
extends Node3D
## Palco 3D em tempo real da Tela de Título e da seleção de heróis (estilo Absolum): fundo azul-noite/
## obsidiana, brilho âmbar/carmesim nascendo atrás das silhuetas e os 3 heróis reais (Bram, Lyra e
## Linki) em planos diferentes à direita, com idle animado, arma na mão e rim light na cor de cada um.
## A UI 2D fica por cima (CanvasLayer da TitleScreen). API: definir_foco([ids]) — [] = menu.

const FONTE_ANIMACOES: String = "res://assets/models/kaykit_adventurers/Animations/gltf/Rig_Medium/Rig_Medium_General.glb"
const ANIMO_IDLE: Array[StringName] = [&"Idle_A", &"Idle_B"]
const OSSO_MAO: StringName = &"handslot.r"

const COR_AMBIENTE: Color = Color(0.012, 0.018, 0.045)
const COR_NEVOA: Color = Color(0.03, 0.045, 0.1)
const COR_PISO: Color = Color(0.012, 0.016, 0.034)

## Composição do menu: formação em V à direita — Bram (machado e capuz) à frente no centro-direita,
## Lyra e Linki claramente afastados para os lados e um pouco atrás, com X bem distintos.
const POS_MENU: Dictionary = {
	HeroCatalog.BRAM: Vector3(1.55, 0.0, 0.30),
	HeroCatalog.LYRA: Vector3(3.15, 0.0, -0.75),
	HeroCatalog.LINKI: Vector3(0.55, 0.0, -0.85),
}
const ROT_MENU: Dictionary = {
	HeroCatalog.BRAM: -0.22,
	HeroCatalog.LYRA: -0.34,
	HeroCatalog.LINKI: -0.08,
}
const ESCALA_MENU: Dictionary = {
	HeroCatalog.BRAM: 1.0,
	HeroCatalog.LYRA: 1.06,
	HeroCatalog.LINKI: 0.92,
}
## Spotlight da seleção: um herói em foco (Solo) ou dois (Co-op, P1 e P2) à frente, com corpo
## inteiro (chapéu/orelhas até os pés e a arma) dentro da metade direita; o resto recua para os lados.
const POS_FOCO_A: Vector3 = Vector3(1.1, 0.0, 0.2)
const POS_FOCO_B: Vector3 = Vector3(2.65, 0.0, -0.15)
const ROT_FOCO: float = -0.22
const ESCALA_FOCO: float = 1.0
const POS_RECUO_A: Vector3 = Vector3(-0.05, 0.0, -2.2)
const POS_RECUO_B: Vector3 = Vector3(3.55, 0.0, -1.9)
const ROT_RECUO_A: float = 0.2
const ROT_RECUO_B: float = -0.24
const ESCALA_RECUO: float = 0.88
## Escurecimento aplicado ao albedo dos modelos que recuam (o foco fica em 1.0).
const ALBEDO_FOCO: float = 1.0
const ALBEDO_RECUO: float = 0.5

var _cam: Camera3D
var _cam_base: Vector3 = Vector3(0.0, 1.5, 6.6)
var _cam_alvo: Vector3 = Vector3(0.0, 1.15, 0.0)
## id do herói -> {raiz, rim, acento, pool, cor, materiais: Array[Dictionary]}
var _herois: Dictionary = {}
var _tweens: Dictionary = {}
var _tempo: float = 0.0


func _ready() -> void:
	_montar_ambiente()
	_montar_camera()
	_montar_luzes()
	_montar_piso()
	_montar_brilho_fundo()
	_montar_herois()
	definir_foco([])


func _process(delta: float) -> void:
	_tempo += delta
	if _cam != null:
		# Balanço quase imperceptível da câmera para o palco não ficar congelado.
		_cam.global_position = _cam_base + Vector3(sin(_tempo * 0.22) * 0.09, sin(_tempo * 0.37) * 0.03, 0.0)
		_cam.look_at(_cam_alvo, Vector3.UP)


## Põe em destaque os heróis em `ids` (1 no Solo, 2 no Co-op); lista vazia = composição do menu.
func definir_foco(ids: Array) -> void:
	var foco: Array[String] = []
	for item: Variant in ids:
		if foco.size() >= 2:
			break
		var id: String = HeroCatalog.normalizar(str(item))
		if not foco.has(id):
			foco.append(id)
	var recuos: Array[String] = []
	for id: String in HeroCatalog.ORDEM:
		if not foco.has(id):
			recuos.append(id)
	var alvos: Dictionary = {}
	for i: int in range(foco.size()):
		var id: String = foco[i]
		alvos[id] = {
			"pos": POS_FOCO_A if i == 0 else POS_FOCO_B,
			"rot": ROT_FOCO if i == 0 else ROT_FOCO + 0.1,
			"escala": ESCALA_FOCO,
			"rim": 2.4, "acento": 0.9, "pool": 0.45, "albedo": ALBEDO_FOCO,
		}
	for j: int in range(recuos.size()):
		var id_r: String = recuos[j]
		if foco.is_empty():
			alvos[id_r] = {
				"pos": POS_MENU[id_r], "rot": float(ROT_MENU[id_r]), "escala": float(ESCALA_MENU[id_r]),
				"rim": 1.25, "acento": 0.28, "pool": 0.2, "albedo": ALBEDO_FOCO,
			}
		else:
			alvos[id_r] = {
				"pos": POS_RECUO_A if j == 0 else POS_RECUO_B,
				"rot": ROT_RECUO_A if j == 0 else ROT_RECUO_B,
				"escala": ESCALA_RECUO, "rim": 0.45, "acento": 0.08, "pool": 0.06, "albedo": ALBEDO_RECUO,
			}
	for id_alvo: String in alvos.keys():
		_animar_heroi(id_alvo, alvos[id_alvo] as Dictionary)


# --- Montagem do palco -------------------------------------------------------------------------

func _montar_ambiente() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = COR_AMBIENTE
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.22, 0.3, 0.56)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.35
	env.fog_enabled = true
	env.fog_light_color = COR_NEVOA
	env.fog_density = 0.02
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.1
	var mundo := WorldEnvironment.new()
	mundo.name = "Ambiente"
	mundo.environment = env
	add_child(mundo)


func _montar_camera() -> void:
	_cam = Camera3D.new()
	_cam.name = "CameraPalco"
	_cam.fov = 36.0
	_cam.position = _cam_base
	add_child(_cam)
	_cam.look_at(_cam_alvo, Vector3.UP)
	_cam.current = true


func _montar_luzes() -> void:
	# Luz-chave dourada vinda da esquerda alta (modela os rostos e o ouro das armaduras).
	var chave := DirectionalLight3D.new()
	chave.name = "LuzChave"
	chave.light_color = Color(1.0, 0.84, 0.62)
	chave.light_energy = 1.0
	chave.rotation_degrees = Vector3(-35.0, -30.0, 0.0)
	chave.shadow_enabled = true
	add_child(chave)
	# Preenchimento azul frio pela direita, para lembrar o céu noturno.
	var preenchimento := DirectionalLight3D.new()
	preenchimento.name = "LuzPreenchimento"
	preenchimento.light_color = Color(0.34, 0.52, 1.0)
	preenchimento.light_energy = 0.34
	preenchimento.rotation_degrees = Vector3(-12.0, 55.0, 0.0)
	add_child(preenchimento)


func _montar_piso() -> void:
	var piso := MeshInstance3D.new()
	piso.name = "Piso"
	var plano := PlaneMesh.new()
	plano.size = Vector2(44.0, 44.0)
	piso.mesh = plano
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COR_PISO
	mat.roughness = 0.62
	mat.metallic = 0.2
	piso.material_override = mat
	add_child(piso)


## Brilho quente (âmbar no núcleo, carmesim nas bordas) atrás das silhuetas dos heróis.
func _montar_brilho_fundo() -> void:
	var brilho := MeshInstance3D.new()
	brilho.name = "BrilhoFundo"
	var quad := QuadMesh.new()
	quad.size = Vector2(20.0, 11.0)
	brilho.mesh = quad
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;
uniform vec4 cor_nucleo : source_color = vec4(1.0, 0.66, 0.26, 1.0);
uniform vec4 cor_borda : source_color = vec4(0.42, 0.08, 0.16, 1.0);
uniform float intensidade = 0.4;
uniform float raio = 0.62;
uniform float aspecto = 1.8;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * vec2(aspecto, 1.0);
	float g = clamp(1.0 - length(p) / raio, 0.0, 1.0);
	float halo = pow(g, 2.2);
	float nucleo = pow(g, 6.0);
	vec3 cor = mix(cor_borda.rgb, cor_nucleo.rgb, halo);
	ALBEDO = cor * intensidade * (halo * 0.55 + nucleo * 0.9);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	brilho.material_override = mat
	brilho.position = Vector3(1.3, 1.62, -6.0)
	brilho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(brilho)


func _montar_herois() -> void:
	for i: int in range(HeroCatalog.ORDEM.size()):
		var id: String = HeroCatalog.ORDEM[i]
		var def: Dictionary = HeroCatalog.get_def(id)
		var cor: Color = def.get("cor_brilho", HeroCatalog.COR_OURO) as Color
		var raiz := Node3D.new()
		raiz.name = "Heroi_" + str(def.get("nome", id))
		add_child(raiz)
		var modelo := (def.get("cena") as PackedScene).instantiate() as Node3D
		if modelo != null:
			modelo.name = "Modelo"
			raiz.add_child(modelo)
			_anexar_arma(modelo, def.get("arma") as PackedScene)
			_animar_idle(modelo, float(i) * 0.21)
		# Rim light atrás do herói (acompanha a raiz quando ele avança para o spotlight).
		var rim := OmniLight3D.new()
		rim.name = "RimLight"
		rim.light_color = cor
		rim.light_energy = 1.25
		rim.omni_range = 3.2
		rim.position = Vector3(0.0, 1.85, -0.95)
		raiz.add_child(rim)
		# Acento de cor no chão/chuteira, reforçando a identidade quando o herói está em foco.
		var acento := OmniLight3D.new()
		acento.name = "LuzAcento"
		acento.light_color = cor
		acento.light_energy = 0.28
		acento.omni_range = 2.4
		acento.position = Vector3(0.35, 0.25, 0.95)
		raiz.add_child(acento)
		var materiais: Array[Dictionary] = _coletar_materiais(modelo)
		# Poça de luz no piso na cor do herói.
		var pool_mat := _criar_material_pool(cor)
		var pool := MeshInstance3D.new()
		pool.name = "PocaDeLuz"
		var plano := PlaneMesh.new()
		plano.size = Vector2(3.2, 3.2)
		pool.mesh = plano
		pool.material_override = pool_mat
		pool.position = Vector3(0.0, 0.025, 0.0)
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(pool)
		_herois[id] = {"raiz": raiz, "rim": rim, "acento": acento, "pool": pool_mat, "cor": cor, "materiais": materiais}


## Duplica os materiais dos meshes do herói para poder escurecer o albedo dos que recuam.
func _coletar_materiais(modelo: Node3D) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	if modelo == null:
		return lista
	for no: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		var mi := no as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for superficie: int in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(superficie)
			if mat is BaseMaterial3D:
				var dup := mat.duplicate() as BaseMaterial3D
				mi.set_surface_override_material(superficie, dup)
				lista.append({"mat": dup, "base": dup.albedo_color})
	return lista


func _criar_material_pool(cor: Color) -> StandardMaterial3D:
	var gradiente := Gradient.new()
	gradiente.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradiente.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var textura := GradientTexture2D.new()
	textura.gradient = gradiente
	textura.width = 96
	textura.height = 96
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = textura
	mat.albedo_color = Color(cor.r, cor.g, cor.b, 0.38)
	return mat


## Prende a arma do herói no osso da mão direita (mesmo encaixe usado em jogo).
func _anexar_arma(modelo: Node3D, arma_scene: PackedScene) -> void:
	if arma_scene == null:
		return
	var esqueletos: Array[Node] = modelo.find_children("*", "Skeleton3D", true, false)
	if esqueletos.is_empty():
		return
	var esqueleto: Skeleton3D = esqueletos[0] as Skeleton3D
	if esqueleto.find_bone(OSSO_MAO) < 0:
		return
	var encaixe := BoneAttachment3D.new()
	encaixe.name = "ArmaMao"
	esqueleto.add_child(encaixe)
	encaixe.bone_name = OSSO_MAO
	var arma := arma_scene.instantiate() as Node3D
	if arma != null:
		encaixe.add_child(arma)


## Toca um idle em loop (Idle_A ou Idle_B alternados entre os heróis para dessincronizar).
func _animar_idle(modelo: Node3D, atraso: float) -> void:
	var cena := load(FONTE_ANIMACOES) as PackedScene
	if cena == null:
		return
	var fonte: Node = cena.instantiate()
	var players: Array[Node] = fonte.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		fonte.free()
		return
	var origem: AnimationPlayer = players[0] as AnimationPlayer
	var biblioteca := AnimationLibrary.new()
	for nome: StringName in ANIMO_IDLE:
		if not origem.has_animation(nome):
			continue
		var anim: Animation = origem.get_animation(nome).duplicate() as Animation
		anim.loop_mode = Animation.LOOP_LINEAR
		biblioteca.add_animation(nome, anim)
	fonte.free()
	if biblioteca.get_animation_list().is_empty():
		return
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	player.root_node = NodePath("..")
	modelo.add_child(player)
	player.add_animation_library(&"", biblioteca)
	player.playback_default_blend_time = 0.3
	var escolhida: StringName = ANIMO_IDLE[randi() % ANIMO_IDLE.size()]
	if player.has_animation(escolhida):
		player.play(escolhida)
		player.seek(atraso, true)


func _animar_heroi(id: String, alvo: Dictionary) -> void:
	var dados: Dictionary = _herois.get(id, {}) as Dictionary
	if dados.is_empty():
		return
	var anterior: Tween = _tweens.get(id) as Tween
	if anterior != null and anterior.is_valid():
		anterior.kill()
	var raiz: Node3D = dados["raiz"] as Node3D
	var rim: OmniLight3D = dados["rim"] as OmniLight3D
	var acento: OmniLight3D = dados["acento"] as OmniLight3D
	var pool: StandardMaterial3D = dados["pool"] as StandardMaterial3D
	var cor: Color = dados["cor"] as Color
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(raiz, "position", alvo["pos"] as Vector3, 0.5)
	t.tween_property(raiz, "rotation:y", float(alvo["rot"]), 0.5)
	t.tween_property(raiz, "scale", Vector3.ONE * float(alvo["escala"]), 0.5)
	t.tween_property(rim, "light_energy", float(alvo["rim"]), 0.5)
	t.tween_property(acento, "light_energy", float(alvo["acento"]), 0.5)
	t.tween_property(pool, "albedo_color", Color(cor.r, cor.g, cor.b, float(alvo["pool"])), 0.5)
	var escuro: float = float(alvo.get("albedo", 1.0))
	for item: Dictionary in dados.get("materiais", []) as Array:
		var mat: BaseMaterial3D = item["mat"] as BaseMaterial3D
		var base: Color = item["base"] as Color
		t.tween_property(mat, "albedo_color", Color(base.r * escuro, base.g * escuro, base.b * escuro, base.a), 0.4)
	_tweens[id] = t
