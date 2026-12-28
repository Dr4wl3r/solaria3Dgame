class_name Checkpoint
extends Area3D
## Checkpoint reutilizável (Co-op e Solo): base discreta com aro e cristal flat-shaded (CrystalVisual).
## Inativo em azul escuro; ao ser tocado por qualquer jogador fica esmeralda/dourado, dá um pulso
## curto e emite `ativado` para a arena salvar o ponto de respawn.

signal ativado(checkpoint: Checkpoint)

@export var cor_inativa: Color = Color(0.16, 0.30, 0.62)
@export var cor_ativa: Color = Color(0.20, 0.92, 0.55)
@export var cor_ouro: Color = Color(1.0, 0.82, 0.34)
## Raio (m) da zona de encosto que ativa o checkpoint.
@export var raio_ativacao: float = 1.15

const EMISSAO_INATIVA: float = 0.30
const EMISSAO_ATIVA: float = 0.55
const EMISSAO_OURO: float = 0.50
const CRISTAL_Y: float = 0.43
const DURACAO_PULSO: float = 0.35
## Duração do pulso de luz ao Descansar (segundos) e intervalo mínimo entre dois Descansos.
const DURACAO_PULSO_LUZ: float = 0.7
const COOLDOWN_DESCANSO: float = 0.6

## Já ativado ao menos uma vez (não emite de novo nem repete o pulso).
var ativo: bool = false
var _cristal: MeshInstance3D
var _mat_cristal: StandardMaterial3D
var _mat_anel: StandardMaterial3D
var _luz: OmniLight3D
var _tempo: float = 0.0
var _pulso: float = 0.0
var _pulso_luz: float = 0.0
var _cooldown_cura: float = 0.0
var _cooldown_descanso: float = 0.0
var _jogadores_dentro: Array[PlayerController] = []


func _ready() -> void:
	add_to_group("checkpoint")
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	_montar_colisao()
	_montar_visual()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _montar_colisao() -> void:
	var forma := CollisionShape3D.new()
	forma.name = "ZonaAtivacao"
	var capsula := CapsuleShape3D.new()
	capsula.radius = raio_ativacao
	capsula.height = 2.4
	forma.shape = capsula
	forma.position = Vector3(0.0, 1.0, 0.0)
	add_child(forma)


func _montar_visual() -> void:
	var base := MeshInstance3D.new()
	base.name = "Base"
	base.mesh = CrystalVisual.criar_malha_aro(0.40, 0.24, 0.07, 8)
	base.material_override = CrystalVisual.criar_material_metal(Color(0.24, 0.27, 0.33), 0.0)
	base.position = Vector3(0.0, 0.035, 0.0)
	add_child(base)

	var aro := MeshInstance3D.new()
	aro.name = "Aro"
	aro.mesh = CrystalVisual.criar_malha_aro(0.40, 0.05, 0.025, 8)
	_mat_anel = StandardMaterial3D.new()
	_mat_anel.roughness = 0.4
	_mat_anel.emission_enabled = true
	aro.material_override = _mat_anel
	aro.position = Vector3(0.0, 0.08, 0.0)
	aro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(aro)

	_cristal = MeshInstance3D.new()
	_cristal.name = "Cristal"
	_cristal.mesh = CrystalVisual.criar_malha_gema(0.13, 0.62, 6)
	_mat_cristal = CrystalVisual.criar_material_cristal(cor_inativa, cor_inativa, EMISSAO_INATIVA)
	_cristal.material_override = _mat_cristal
	_cristal.position = Vector3(0.0, CRISTAL_Y, 0.0)
	add_child(_cristal)

	_luz = OmniLight3D.new()
	_luz.name = "Brilho"
	_luz.omni_range = 2.4
	_luz.position = Vector3(0.0, 0.7, 0.0)
	add_child(_luz)
	_aplicar_visual_inativo()


func _process(delta: float) -> void:
	if _cristal == null:
		return
	_tempo += delta
	if _pulso > 0.0:
		_pulso = maxf(0.0, _pulso - delta)
	if _cooldown_cura > 0.0:
		_cooldown_cura = maxf(0.0, _cooldown_cura - delta)
	if _cooldown_descanso > 0.0:
		_cooldown_descanso = maxf(0.0, _cooldown_descanso - delta)
	if _pulso_luz > 0.0:
		_pulso_luz = maxf(0.0, _pulso_luz - delta)
	if _luz != null:
		var base_luz: float = 1.1 if ativo else 0.35
		var reforco: float = 0.0
		if _pulso_luz > 0.0:
			reforco = sin(PI * clampf(1.0 - _pulso_luz / DURACAO_PULSO_LUZ, 0.0, 1.0)) * 3.4
		_luz.light_energy = base_luz + reforco
	var escala: float = 1.0
	var altura: float = CRISTAL_Y
	if ativo:
		escala += 0.03 * sin(_tempo * 2.6)
		altura += 0.03 * sin(_tempo * 2.2)
		_cristal.rotation.y += delta * 0.8
	else:
		_cristal.rotation.y += delta * 0.15
	if _pulso > 0.0:
		# Pulso curto de ativação (sobe e volta).
		var t: float = clampf(1.0 - _pulso / DURACAO_PULSO, 0.0, 1.0)
		escala += 0.4 * sin(PI * t)
	_cristal.scale = Vector3.ONE * escala
	_cristal.position.y = altura
	_processar_descanso()


## Algum jogador vivo dentro da área apertou a tecla de interação? Executa o Descanso.
func _processar_descanso() -> void:
	if _cooldown_descanso > 0.0 or _jogadores_dentro.is_empty():
		return
	for i: int in range(_jogadores_dentro.size() - 1, -1, -1):
		var jogador: PlayerController = _jogadores_dentro[i]
		if jogador == null or not is_instance_valid(jogador) or not jogador.is_inside_tree():
			_jogadores_dentro.remove_at(i)
			continue
		if jogador.esta_em_bolha():
			continue
		# Bram segurando ou encostado numa caixa: [E] pertence à caixa, não ao Descanso.
		if jogador.role == PlayerController.PlayerRole.HEAVY_MELEE and str(jogador.get_status_habilidade().get("caixa", "")) != "":
			continue
		if Input.is_action_just_pressed(jogador.get_acao_interacao()):
			_descansar()
			return


## Jogador está na área do Checkpoint (usado pela dica da HUD e pelos jogadores).
func esta_dentro(jogador: Node) -> bool:
	if jogador == null:
		return false
	return _jogadores_dentro.has(jogador as PlayerController)


## [E] na área: pulso no cristal, cura todos os vivos até o máximo e renasce os inimigos dos spawners.
func _descansar() -> void:
	_cooldown_descanso = COOLDOWN_DESCANSO
	if not ativo:
		ativo = true
		_aplicar_visual_ativo()
		ativado.emit(self)
	_pulso = DURACAO_PULSO
	_pulso_luz = DURACAO_PULSO_LUZ
	var pai: Node = get_parent()
	if pai != null:
		PuzzleFx.criar_explosao(pai, global_position + Vector3(0.0, 0.55, 0.0), cor_ouro, 14, 3.0, 0.07, 0.5)
		PuzzleFx.criar_explosao(pai, global_position + Vector3(0.0, 0.8, 0.0), cor_ativa, 10, 2.2, 0.06, 0.45)
		_criar_onda_repouso(pai)
	for no: Node in get_tree().get_nodes_in_group("players"):
		var jogador := no as PlayerController
		if jogador != null and is_instance_valid(jogador) and not jogador.esta_em_bolha():
			jogador.heal_max()
	for no: Node in get_tree().get_nodes_in_group("enemy_spawners"):
		if no.has_method("ao_voltar_checkpoint"):
			no.call("ao_voltar_checkpoint")
	GameState.salvar()


func _criar_onda_repouso(pai: Node) -> void:
	var anel := MeshInstance3D.new()
	anel.name = "OndaRepouso"
	anel.mesh = CrystalVisual.criar_malha_aro(1.0, 0.1, 0.03, 24)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(cor_ouro.r, cor_ouro.g, cor_ouro.b, 0.85)
	anel.material_override = mat
	anel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(anel)
	anel.global_position = global_position + Vector3(0.0, 0.1, 0.0)
	anel.scale = Vector3.ONE * 0.35
	var t := anel.create_tween().set_parallel(true)
	t.tween_property(anel, "scale", Vector3.ONE * 1.9, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(mat, "albedo_color:a", 0.0, 0.48)
	t.chain().tween_callback(anel.queue_free)


func _on_body_exited(corpo: Node3D) -> void:
	var jogador := corpo as PlayerController
	if jogador == null:
		return
	_jogadores_dentro.erase(jogador)


func _on_body_entered(corpo: Node3D) -> void:
	var jogador := corpo as PlayerController
	if jogador == null:
		return
	if not _jogadores_dentro.has(jogador):
		_jogadores_dentro.append(jogador)
	if not ativo:
		ativo = true
		_pulso = DURACAO_PULSO
		_aplicar_visual_ativo()
		var pai: Node = get_parent()
		if pai != null:
			PuzzleFx.criar_explosao(pai, global_position + Vector3(0.0, 0.5, 0.0), cor_ouro, 10, 2.6, 0.07, 0.45)
		ativado.emit(self)
	_curar_jogador(jogador)


## Encostar no Checkpoint também restaura a vida até o máximo (com folga para não repetir efeito).
## Não cura no instante do respawn: a queda continua custando corações até o jogador encostar de novo.
func _curar_jogador(jogador: PlayerController) -> void:
	if _cooldown_cura > 0.0 or not is_instance_valid(jogador):
		return
	if jogador.tempo_desde_respawn() < 1.0:
		return
	if jogador.heal_max():
		_cooldown_cura = 0.6
		var pai: Node = get_parent()
		if pai != null:
			PuzzleFx.criar_explosao(pai, jogador.global_position + Vector3(0.0, 0.9, 0.0), cor_ativa, 10, 2.2, 0.06, 0.4)


## A arena chama ao trocar o checkpoint vigente: o anterior apaga (mas continua visitado) e o novo acende.
func definir_atual(atual: bool) -> void:
	if not ativo:
		return
	if atual:
		_aplicar_visual_ativo()
	else:
		_aplicar_visual_inativo()


func get_ponto_respawn() -> Vector3:
	return global_position + Vector3(0.0, 0.08, 0.0)


func _aplicar_visual_inativo() -> void:
	if _mat_cristal != null:
		_mat_cristal.albedo_color = cor_inativa
		_mat_cristal.emission = cor_inativa
		_mat_cristal.emission_energy_multiplier = EMISSAO_INATIVA
	if _mat_anel != null:
		_mat_anel.albedo_color = cor_inativa
		_mat_anel.emission = cor_inativa
		_mat_anel.emission_energy_multiplier = EMISSAO_INATIVA
	if _luz != null:
		_luz.light_color = cor_inativa
		_luz.light_energy = 0.35
		_luz.omni_range = 2.4


func _aplicar_visual_ativo() -> void:
	if _mat_cristal != null:
		_mat_cristal.albedo_color = cor_ativa
		_mat_cristal.emission = cor_ouro
		_mat_cristal.emission_energy_multiplier = 0.9
	if _mat_anel != null:
		_mat_anel.albedo_color = cor_ouro
		_mat_anel.emission = cor_ouro
		_mat_anel.emission_energy_multiplier = EMISSAO_OURO
	if _luz != null:
		_luz.light_color = cor_ouro
		_luz.light_energy = 1.1
		_luz.omni_range = 3.2
