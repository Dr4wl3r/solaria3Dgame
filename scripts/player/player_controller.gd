class_name PlayerController
extends CharacterBody3D
## Jogador: movimento relativo à câmera, pulo com coyote/buffer e animações KayKit.

const FONTE_GENERAL: String = "res://assets/models/kaykit_adventurers/Animations/gltf/Rig_Medium/Rig_Medium_General.glb"
const FONTE_MOVIMENTO: String = "res://assets/models/kaykit_adventurers/Animations/gltf/Rig_Medium/Rig_Medium_MovementBasic.glb"
const ANIMACOES_USADAS: Array[StringName] = [&"Idle_A", &"Idle_B", &"Walking_A", &"Running_A", &"Jump_Start", &"Jump_Idle", &"Jump_Land"]
const ANIMACOES_EM_LOOP: Array[StringName] = [&"Idle_A", &"Idle_B", &"Walking_A", &"Running_A", &"Jump_Idle"]
## Os personagens KayKit olham para +Z (dedos dos pés em +Z); giramos o modelo em Y para a frente visual ficar em -Z do ModelPivot.
const ROTACAO_FRENTE_MODELO: float = PI
const VELOCIDADE_MINIMA_CORRIDA: float = 0.5
const TEMPO_MINIMO_QUEDA_PARA_POUSO: float = 0.15
const ALTURA_MAXIMA_CAPSULA: float = 2.4

@export_category("Identidade")
@export_range(1, 2) var player_id: int = 1
@export var character_scene: PackedScene
@export var weapon_scene: PackedScene
@export var hand_bone_name: StringName = &"handslot.r"

@export_category("Movimento")
@export var move_speed: float = 6.0
@export var ground_acceleration: float = 40.0
@export var ground_deceleration: float = 45.0
@export var air_acceleration: float = 18.0
## Quanto maior, mais rápido o ModelPivot gira para a direção do movimento.
@export var turn_speed: float = 12.0

@export_category("Pulo")
@export var jump_height: float = 2.2
@export var jump_time_to_peak: float = 0.38
@export var jump_time_to_descent: float = 0.30
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.12
## Ao soltar o botão durante a subida, a velocidade vertical é multiplicada por este valor.
@export_range(0.0, 1.0) var jump_cut_multiplier: float = 0.45

@export_category("Sombra falsa")
@export var shadow_size: float = 1.5
@export_range(0.0, 1.0) var shadow_opacity: float = 0.55

@export_category("Segurança")
## Abaixo desta altura o jogador volta à posição inicial (caiu do mapa).
@export var fall_reset_y: float = -12.0

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var model_pivot: Node3D = $ModelPivot
@onready var ground_shadow_cast: RayCast3D = $GroundShadowCast

var _prefixo: String = "p1_"
var _posicao_inicial: Vector3 = Vector3.ZERO
var _modelo: Node3D
var _esqueleto: Skeleton3D
var _anim_player: AnimationPlayer
var _sombra: MeshInstance3D
var _sombra_material: StandardMaterial3D

var _jump_velocity: float = 0.0
var _gravity_rise: float = 0.0
var _gravity_fall: float = 0.0

var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _jumping: bool = false
var _air_time: float = 0.0
var _land_timer: float = 0.0
var _jump_start_length: float = 0.6
var _jump_land_length: float = 0.67
var _current_anim: StringName = &""
var _direcao_atual: Vector3 = Vector3.ZERO


func _ready() -> void:
	_prefixo = "p%d_" % player_id
	_posicao_inicial = global_position
	_jump_velocity = 2.0 * jump_height / jump_time_to_peak
	_gravity_rise = 2.0 * jump_height / (jump_time_to_peak * jump_time_to_peak)
	_gravity_fall = 2.0 * jump_height / (jump_time_to_descent * jump_time_to_descent)
	_montar_modelo()
	_montar_arma()
	_montar_animacoes()
	_ajustar_colisao()
	_montar_sombra()
	_play(&"Idle_A")


func _physics_process(delta: float) -> void:
	var estava_no_chao: bool = is_on_floor()
	_atualizar_buffer_pulo(delta)

	var entrada: Vector2 = Input.get_vector(_acao("left"), _acao("right"), _acao("up"), _acao("down"))
	_direcao_atual = _direcao_relativa_camera(entrada)
	_mover_horizontal(_direcao_atual, delta)
	_aplicar_pulo_e_gravidade(delta)
	move_and_slide()
	_verificar_queda_no_vazio()
	_atualizar_estado_chao(delta, estava_no_chao)
	_atualizar_rotacao(delta)
	_atualizar_sombra()
	_atualizar_animacao(delta)


# --- Montagem (modelo, arma, animações, cápsula, sombra) -------------------------------------

func _montar_modelo() -> void:
	if character_scene == null:
		push_warning("Player %d sem character_scene." % player_id)
		return
	_modelo = character_scene.instantiate() as Node3D
	if _modelo == null:
		push_warning("character_scene do Player %d não tem raiz Node3D." % player_id)
		return
	_modelo.name = "Model"
	_modelo.rotation.y = ROTACAO_FRENTE_MODELO
	model_pivot.add_child(_modelo)
	var esqueletos: Array[Node] = _modelo.find_children("*", "Skeleton3D", true, false)
	if not esqueletos.is_empty():
		_esqueleto = esqueletos[0] as Skeleton3D


func _montar_arma() -> void:
	if weapon_scene == null or _esqueleto == null:
		return
	if _esqueleto.find_bone(hand_bone_name) < 0:
		push_warning("Osso '%s' não existe no esqueleto de %s." % [hand_bone_name, name])
		return
	var encaixe := BoneAttachment3D.new()
	encaixe.name = "WeaponAttachment"
	_esqueleto.add_child(encaixe)
	encaixe.bone_name = hand_bone_name
	var arma: Node3D = weapon_scene.instantiate() as Node3D
	if arma != null:
		encaixe.add_child(arma)


func _montar_animacoes() -> void:
	if _modelo == null:
		return
	_anim_player = AnimationPlayer.new()
	_anim_player.name = "AnimationPlayer"
	_anim_player.root_node = NodePath("..")
	_modelo.add_child(_anim_player)

	var biblioteca := AnimationLibrary.new()
	for fonte: String in [FONTE_GENERAL, FONTE_MOVIMENTO]:
		var cena: PackedScene = load(fonte) as PackedScene
		if cena == null:
			push_warning("Falha ao carregar animações: %s" % fonte)
			continue
		var raiz_fonte: Node = cena.instantiate()
		var players: Array[Node] = raiz_fonte.find_children("*", "AnimationPlayer", true, false)
		if players.is_empty():
			raiz_fonte.free()
			continue
		var origem: AnimationPlayer = players[0] as AnimationPlayer
		for nome: StringName in ANIMACOES_USADAS:
			if biblioteca.has_animation(nome) or not origem.has_animation(nome):
				continue
			var anim: Animation = origem.get_animation(nome).duplicate() as Animation
			if nome in ANIMACOES_EM_LOOP:
				anim.loop_mode = Animation.LOOP_LINEAR
			biblioteca.add_animation(nome, anim)
		raiz_fonte.free()
	_anim_player.add_animation_library(&"", biblioteca)
	_jump_start_length = _duracao(&"Jump_Start", _jump_start_length)
	_jump_land_length = _duracao(&"Jump_Land", _jump_land_length)


func _duracao(anim: StringName, padrao: float) -> float:
	if _anim_player != null and _anim_player.has_animation(anim):
		return _anim_player.get_animation(anim).length
	return padrao


func _ajustar_colisao() -> void:
	# Duplica: sub-recursos de cena são compartilhados entre instâncias e cada personagem tem altura própria.
	var forma := collision_shape.shape.duplicate() as CapsuleShape3D
	if forma == null:
		forma = CapsuleShape3D.new()
	collision_shape.shape = forma
	var altura: float = 1.8
	var raio: float = 0.33
	if _modelo != null:
		var caixa: AABB = _caixa_do_corpo()
		if caixa.size.y > 0.1:
			altura = clampf(caixa.end.y, 1.0, ALTURA_MAXIMA_CAPSULA)
			raio = clampf(minf(caixa.size.x, caixa.size.z) * 0.33, 0.2, 0.5)
	altura = maxf(altura, raio * 2.0)
	forma.radius = raio
	forma.height = altura
	collision_shape.position = Vector3(0.0, altura * 0.5, 0.0)


## AABB das malhas do corpo no espaço do jogador, ignorando braços (pose T) e chapéu/capa.
func _caixa_do_corpo() -> AABB:
	var caixa := AABB()
	var achou := false
	var inverso: Transform3D = global_transform.affine_inverse()
	for no: Node in _modelo.find_children("*", "MeshInstance3D", true, false):
		var malha: MeshInstance3D = no as MeshInstance3D
		# Só as malhas do corpo penduradas direto no Skeleton3D; ignora armas (WeaponAttachment).
		if malha.get_parent() != _esqueleto:
			continue
		var nome: String = String(malha.name)
		if nome.contains("Arm") or nome.contains("Hat") or nome.contains("Cape"):
			continue
		var caixa_malha: AABB = (inverso * malha.global_transform) * malha.get_aabb()
		caixa = caixa_malha if not achou else caixa.merge(caixa_malha)
		achou = true
	return caixa


func _montar_sombra() -> void:
	_sombra = MeshInstance3D.new()
	_sombra.name = "GroundShadow"
	_sombra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(shadow_size, shadow_size)
	_sombra_material = StandardMaterial3D.new()
	_sombra_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sombra_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_sombra_material.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	# A textura é branca com alpha em gradiente; o albedo preto a transforma em sombra escura.
	_sombra_material.albedo_texture = _criar_textura_sombra()
	_sombra_material.albedo_color = Color(0.0, 0.0, 0.0, shadow_opacity)
	quad.material = _sombra_material
	_sombra.mesh = quad
	add_child(_sombra)
	_sombra.top_level = true
	_sombra.global_transform = Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0)), global_position)
	_sombra.visible = false


func _criar_textura_sombra() -> GradientTexture2D:
	var gradiente := Gradient.new()
	gradiente.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradiente.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	gradiente.set_offset(0, 0.65)
	var textura := GradientTexture2D.new()
	textura.gradient = gradiente
	textura.width = 128
	textura.height = 128
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	return textura


# --- Movimento -------------------------------------------------------------------------------

func _acao(sufixo: String) -> StringName:
	return StringName(_prefixo + sufixo)


func _atualizar_buffer_pulo(delta: float) -> void:
	if Input.is_action_just_pressed(_acao("jump")):
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)


func _direcao_relativa_camera(entrada: Vector2) -> Vector3:
	if entrada.length_squared() < 0.0001:
		return Vector3.ZERO
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		# Sem câmera: cima na tela = -Z.
		return Vector3(entrada.x, 0.0, entrada.y).limit_length(1.0)
	var frente: Vector3 = -camera.global_basis.z
	frente.y = 0.0
	var direita: Vector3 = camera.global_basis.x
	direita.y = 0.0
	if frente.length_squared() < 0.0001:
		return Vector3.ZERO
	frente = frente.normalized()
	direita = direita.normalized()
	# entrada.y é negativo quando "cima" é pressionado; por isso o sinal invertido.
	return (direita * entrada.x - frente * entrada.y).limit_length(1.0)


func _mover_horizontal(direcao: Vector3, delta: float) -> void:
	var horiz: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	if direcao.length_squared() > 0.001:
		var aceleracao: float = ground_acceleration if is_on_floor() else air_acceleration
		horiz = horiz.move_toward(direcao * move_speed, aceleracao * delta)
	else:
		var freio: float = ground_deceleration if is_on_floor() else air_acceleration * 0.4
		horiz = horiz.move_toward(Vector3.ZERO, freio * delta)
	velocity.x = horiz.x
	velocity.z = horiz.z


func _aplicar_pulo_e_gravidade(delta: float) -> void:
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = _jump_velocity
		_jumping = true
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		_land_timer = 0.0
		_play(&"Jump_Start")
		return
	var gravidade: float = _gravity_rise if velocity.y > 0.0 else _gravity_fall
	velocity.y -= gravidade * delta
	# Pulo variável: soltar o botão durante a subida corta o impulso uma única vez.
	if _jumping and velocity.y > 0.0 and not Input.is_action_pressed(_acao("jump")):
		velocity.y *= jump_cut_multiplier
		_jumping = false
	if velocity.y <= 0.0:
		_jumping = false


func _verificar_queda_no_vazio() -> void:
	if global_position.y >= fall_reset_y:
		return
	global_position = _posicao_inicial
	velocity = Vector3.ZERO
	_air_time = 0.0
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_land_timer = 0.0
	_jumping = false


func _atualizar_estado_chao(delta: float, estava_no_chao: bool) -> void:
	if is_on_floor():
		if not estava_no_chao and _air_time >= TEMPO_MINIMO_QUEDA_PARA_POUSO:
			_land_timer = _jump_land_length
			_play(&"Jump_Land")
		_coyote_timer = coyote_time
		_air_time = 0.0
		_jumping = false
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		_air_time += delta


func _atualizar_rotacao(delta: float) -> void:
	if _direcao_atual.length_squared() < 0.001:
		return
	var alvo_yaw: float = atan2(-_direcao_atual.x, -_direcao_atual.z)
	model_pivot.rotation.y = lerp_angle(model_pivot.rotation.y, alvo_yaw, 1.0 - exp(-turn_speed * delta))


func _atualizar_sombra() -> void:
	if _sombra == null:
		return
	ground_shadow_cast.force_raycast_update()
	if not ground_shadow_cast.is_colliding():
		_sombra.visible = false
		return
	var ponto: Vector3 = ground_shadow_cast.get_collision_point()
	var alcance: float = maxf(ground_shadow_cast.target_position.length(), 0.1)
	var fator: float = clampf(1.0 - (global_position.y - ponto.y) / alcance, 0.25, 1.0)
	_sombra.visible = true
	_sombra.global_position = ponto + Vector3(0.0, 0.025, 0.0)
	_sombra.scale = Vector3.ONE * lerpf(0.55, 1.0, fator)
	_sombra_material.albedo_color.a = shadow_opacity * fator


# --- Animações -------------------------------------------------------------------------------

func _play(anim: StringName) -> void:
	if _anim_player == null or _current_anim == anim or not _anim_player.has_animation(anim):
		return
	_current_anim = anim
	_anim_player.play(anim)


func _atualizar_animacao(delta: float) -> void:
	if _anim_player == null:
		return
	if _land_timer > 0.0:
		_land_timer = maxf(0.0, _land_timer - delta)
		if _land_timer > 0.0:
			return
	if not is_on_floor():
		if _current_anim == &"Jump_Start":
			if _anim_player.current_animation_position >= _jump_start_length or velocity.y <= 0.0:
				_play(&"Jump_Idle")
		elif _current_anim != &"Jump_Idle":
			_play(&"Jump_Start")
		return
	var velocidade_horizontal: float = Vector2(velocity.x, velocity.z).length()
	if velocidade_horizontal > VELOCIDADE_MINIMA_CORRIDA:
		_play(&"Running_A")
	else:
		_play(&"Idle_A")
