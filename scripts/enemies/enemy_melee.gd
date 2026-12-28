class_name EnemyMelee
extends EnemyBase
## Esqueleto guerreiro/minion: patrulha perto do ponto de origem, persegue ao detectar um jogador
## vivo (~7 m) e dá um golpe corpo a corpo telegrafado (luz vermelha + Use_Item) de 1 coração.
## Pode ser levitado pela Lyra (can_levitate/set_levitated da base).

@export var detection_range: float = 7.0
@export var attack_range: float = 1.55
@export var attack_cooldown: float = 1.3
## Tempo (s) de telegrafo antes do golpe acertar.
@export var attack_windup: float = 0.38
@export var attack_knockback: float = 5.0

enum Estado { PATRULHA, PERSEGUIR, GOLPE }

var _estado: int = Estado.PATRULHA
var _destino: Vector3 = Vector3.ZERO
var _pausa_patrulha: float = 0.0
var _cd_ataque: float = 0.0
var _golpe_timer: float = 0.0
var _golpe_aplicado: bool = false
var _dir_golpe: Vector3 = Vector3.FORWARD
var _brilho_material: StandardMaterial3D
var _malhas_brilho: Array[Node] = []
var _faiscas_telegrafo: CPUParticles3D
var _tween_telegrafo: Tween


func _ready() -> void:
	super._ready()
	_destino = global_position


func _cancelar_acao() -> void:
	if _estado == Estado.GOLPE:
		_estado = Estado.PERSEGUIR
		_golpe_timer = 0.0
		_golpe_aplicado = false
	_limpar_telegrafo()


func _atualizar_ia(delta: float) -> void:
	if _cd_ataque > 0.0:
		_cd_ataque = maxf(0.0, _cd_ataque - delta)
	if _estado == Estado.GOLPE:
		_atualizar_golpe(delta)
		return
	var alvo: PlayerController = _alvo_mais_proximo(detection_range)
	if alvo != null:
		var dir: Vector3 = _direcao_para(alvo.global_position)
		var dif: Vector3 = alvo.global_position - global_position
		dif.y = 0.0
		var dist: float = dif.length()
		if dist <= attack_range and _cd_ataque <= 0.0:
			_iniciar_golpe(dir)
			return
		_estado = Estado.PERSEGUIR
		if dist > attack_range * 0.85:
			_mover(dir, move_speed, delta)
			if not _animacao_em_acao():
				_play(&"Walking_A")
		else:
			_mover(Vector3.ZERO, 0.0, delta, false)
			_olhar_para(dir, delta)
			if not _animacao_em_acao():
				_play(&"Idle_A")
		return
	_estado = Estado.PATRULHA
	_atualizar_patrulha(delta)


func _atualizar_patrulha(delta: float) -> void:
	if _pausa_patrulha > 0.0:
		_pausa_patrulha = maxf(0.0, _pausa_patrulha - delta)
		_mover(Vector3.ZERO, 0.0, delta, false)
		_play(&"Idle_A")
		return
	var dif: Vector3 = _destino - global_position
	dif.y = 0.0
	if dif.length() < 0.25:
		_escolher_destino()
		_pausa_patrulha = _rng.randf_range(0.8, 1.7)
		return
	_mover(dif.normalized(), move_speed * 0.55, delta)
	_play(&"Walking_A")


## Escolhe um ponto aleatório com chão dentro do raio de patrulha em torno da origem.
func _escolher_destino() -> void:
	if not is_inside_tree():
		_destino = _origem
		return
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for _t: int in range(6):
		var ang: float = _rng.randf_range(0.0, TAU)
		var r: float = _rng.randf_range(0.4, maxf(patrol_radius, 0.5))
		var cand: Vector3 = _origem + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		var consulta := PhysicsRayQueryParameters3D.create(
			cand + Vector3(0.0, 2.0, 0.0), cand + Vector3(0.0, -3.0, 0.0), 1)
		var acerto: Dictionary = espaco.intersect_ray(consulta)
		if not acerto.is_empty():
			_destino = acerto["position"] as Vector3
			return
	_destino = _origem


func _iniciar_golpe(dir: Vector3) -> void:
	SfxManager.tocar(&"golpe", -6.0, 0.8)
	_estado = Estado.GOLPE
	_golpe_timer = attack_windup
	_golpe_aplicado = false
	_dir_golpe = dir if dir.length_squared() > 0.0001 else Vector3.FORWARD
	_cd_ataque = attack_cooldown
	_tocar_acao(&"Use_Item", attack_windup)
	_telegrafar()


func _atualizar_golpe(delta: float) -> void:
	_olhar_para(_dir_golpe, delta, 12.0)
	_mover(Vector3.ZERO, 0.0, delta, false)
	if not _golpe_aplicado:
		_golpe_timer -= delta
		if _golpe_timer <= 0.0:
			_golpe_aplicado = true
			_golpe_acertar()
		return
	if not _animacao_em_acao():
		_estado = Estado.PERSEGUIR
		_play(&"Idle_A")


## Luz vermelha que cresce durante o telegrafo do golpe + brilho quente na lâmina e faíscas subindo.
func _telegrafar() -> void:
	if not is_inside_tree():
		return
	var luz := OmniLight3D.new()
	luz.name = "Telegrafo"
	luz.light_color = Color(1.0, 0.32, 0.28)
	luz.light_energy = 0.0
	luz.omni_range = 2.4
	luz.position = Vector3(0.0, 1.25, 0.0)
	add_child(luz)
	var t := luz.create_tween()
	t.tween_property(luz, "light_energy", 2.2, maxf(attack_windup, 0.05)).set_ease(Tween.EASE_IN)
	t.tween_callback(luz.queue_free)
	_iniciar_brilho_lamina()
	_criar_faiscas_telegrafo()


## Overlay aditivo laranja-avermelhado (fogo/carmesim) nas malhas da arma, pulsando até o golpe.
func _iniciar_brilho_lamina() -> void:
	_limpar_brilho_lamina()
	if _arma == null or not is_inside_tree():
		return
	var malhas: Array[Node] = _arma.find_children("*", "MeshInstance3D", true, false)
	if malhas.is_empty():
		return
	_brilho_material = StandardMaterial3D.new()
	_brilho_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_brilho_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_brilho_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_brilho_material.albedo_color = Color(1.0, 0.32, 0.10, 0.0)
	for no in malhas:
		(no as MeshInstance3D).material_overlay = _brilho_material
		_malhas_brilho.append(no)
	var duracao: float = maxf(attack_windup, 0.08)
	_tween_telegrafo = create_tween()
	_tween_telegrafo.tween_method(_definir_brilho_lamina, 0.0, 1.0, duracao).set_ease(Tween.EASE_IN)


func _definir_brilho_lamina(v: float) -> void:
	if _brilho_material == null:
		return
	var pulso: float = 0.82 + 0.18 * sin(v * 26.0)
	_brilho_material.albedo_color = Color(1.0, 0.30 + 0.14 * v, 0.08 + 0.08 * v, clampf(v, 0.0, 1.0) * 0.9 * pulso)


func _criar_faiscas_telegrafo() -> void:
	if not is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.name = "TelegrafoFaiscas"
	p.amount = 20
	p.lifetime = 0.32
	p.preprocess = 0.1
	p.direction = Vector3.UP
	p.spread = 32.0
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.9
	p.gravity = Vector3(0.0, 2.4, 0.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.16
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	var esfera := SphereMesh.new()
	esfera.radius = 0.035
	esfera.height = 0.07
	esfera.radial_segments = 6
	esfera.rings = 4
	esfera.material = mat
	p.mesh = esfera
	var gradiente := Gradient.new()
	gradiente.set_color(0, Color(1.0, 0.55, 0.18, 1.0))
	gradiente.set_color(1, Color(1.0, 0.2, 0.05, 0.0))
	p.color_ramp = gradiente
	add_child(p)
	p.global_position = global_position + Vector3(0.0, 1.15, 0.0) + _dir_golpe * 0.45
	p.emitting = true
	_faiscas_telegrafo = p


func _limpar_telegrafo() -> void:
	if _tween_telegrafo != null and _tween_telegrafo.is_valid():
		_tween_telegrafo.kill()
	_tween_telegrafo = null
	_limpar_brilho_lamina()
	if _faiscas_telegrafo != null and is_instance_valid(_faiscas_telegrafo):
		_faiscas_telegrafo.emitting = false
		_faiscas_telegrafo.queue_free()
	_faiscas_telegrafo = null


func _limpar_brilho_lamina() -> void:
	for no in _malhas_brilho:
		if is_instance_valid(no):
			var mi: MeshInstance3D = no as MeshInstance3D
			if mi != null and mi.material_overlay == _brilho_material:
				mi.material_overlay = null
	_malhas_brilho.clear()
	_brilho_material = null


func _golpe_acertar() -> void:
	_limpar_telegrafo()
	_tocar_acao(&"Hit_A", 0.3)
	var pai: Node = get_parent()
	if pai != null:
		CombatFx.criar_arco_corte(pai, global_position + Vector3(0.0, 1.05, 0.0), _dir_golpe, 1.0, CombatFx.ESTILO_INIMIGO)
		PuzzleFx.criar_explosao(pai, global_position + _dir_golpe * 0.9 + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.6, 0.4), 5, 2.0, 0.05, 0.25)
	if not is_inside_tree():
		return
	for no in get_tree().get_nodes_in_group("players"):
		var jogador := no as PlayerController
		if jogador == null or not is_instance_valid(jogador) or jogador.esta_em_bolha():
			continue
		var dif: Vector3 = jogador.global_position - global_position
		if absf(dif.y) > 1.8:
			continue
		dif.y = 0.0
		if dif.length() <= attack_range + 0.35 and _dir_golpe.dot(dif.normalized()) >= 0.15:
			if pai != null:
				var ponto: Vector3 = jogador.global_position + Vector3(0.0, 0.95, 0.0) - _dir_golpe * 0.2
				CombatFx.criar_impacto(pai, ponto, _dir_golpe, CombatFx.ESTILO_INIMIGO)
			CombatFx.flash_alvo(jogador, Color(1.0, 0.5, 0.35, 0.8), 0.12)
			jogador.take_damage(attack_damage, {
				"origem": global_position, "forca_empurrao": attack_knockback, "melee": true,
			})
