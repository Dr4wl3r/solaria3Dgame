class_name PlayerController
extends CharacterBody3D
## Jogador: movimento relativo à câmera, pulo com coyote/buffer, animações KayKit e habilidades por papel.

signal vida_alterada(hp: int, max_hp: int)
signal entrou_em_bolha(jogador: PlayerController)
signal revivido(jogador: PlayerController)

enum PlayerRole { HEAVY_MELEE, RANGED_MAGE, SOLO_RANGER }

const FONTE_GENERAL: String = "res://assets/models/kaykit_adventurers/Animations/gltf/Rig_Medium/Rig_Medium_General.glb"
const FONTE_MOVIMENTO: String = "res://assets/models/kaykit_adventurers/Animations/gltf/Rig_Medium/Rig_Medium_MovementBasic.glb"
const ANIMACOES_USADAS: Array[StringName] = [&"Idle_A", &"Idle_B", &"Walking_A", &"Running_A", &"Jump_Start", &"Jump_Idle", &"Jump_Land", &"Use_Item", &"Throw", &"Interact", &"PickUp"]
const ANIMACOES_EM_LOOP: Array[StringName] = [&"Idle_A", &"Idle_B", &"Walking_A", &"Running_A", &"Jump_Idle"]
const CENA_PROJETIL: PackedScene = preload("res://scenes/player/AttackProjectile.tscn")
const CENA_ECO: PackedScene = preload("res://scenes/puzzles/SoloEcho.tscn")
const CAMADA_PLAYER_ATTACKS: int = 1 << 3
const MASCARA_ATAQUE: int = (1 << 2) | (1 << 5)  # Enemies | Interactables
const ALTURA_ORIGEM_PROJETIL: float = 1.25
const ALTURA_ORIGEM_AREAS: float = 1.0
## Os personagens KayKit olham para +Z (dedos dos pés em +Z); giramos o modelo em Y para a frente visual ficar em -Z do ModelPivot.
const ROTACAO_FRENTE_MODELO: float = PI
const VELOCIDADE_MINIMA_CORRIDA: float = 0.5
const TEMPO_MINIMO_QUEDA_PARA_POUSO: float = 0.15
const ALTURA_MAXIMA_CAPSULA: float = 2.4
## Mira do Linki (Modo Solo): plano horizontal na altura do peito para o raycast do mouse.
const ALTURA_PLANO_MIRA: float = 1.05
const RAIO_MIRA_ANALOGICO: float = 0.35
## Modo Solo (Linki): corte ágil de espada (alterna lados) e Chuva de Raios de Cristais.
const DURACAO_CORTE_ESPADA: float = 0.24
const ALCANCE_CHUVA_MAX: float = 10.0
## Golpes no chão (Bram e Linki) alternam esquerda→direita / direita→esquerda; sem atacar por este
## tempo, o combo volta ao Golpe 1.
const JANELA_ALTERNANCIA: float = 0.8
## Distância à frente do Linki onde o Totem de Solária é invocado.
const DISTANCIA_ECO_FRENTE: float = 1.35
## Indicador de mira: distância à frente do personagem e altura acima do chão.
const DISTANCIA_INDICADOR: float = 1.15
const ALTURA_INDICADOR: float = 0.045
## Lyra — Orbe Mágico (segurar [K]): trava automática no alvo mais próximo dentro do alcance,
## solta a trava se o alvo passar desta distância (re-trava no próximo) e mira curta à frente sem alvo.
const ALCANCE_MIRA_ORBE: float = 12.0
const ALCANCE_PERDA_ORBE: float = 14.0
## Desconto (m) na nota de quem está à frente da Lyra: leve prioridade sem ignorar quem está atrás.
const BONUS_FRONTAL_ORBE: float = 3.0
const DISTANCIA_PADRAO_MIRA_ORBE: float = 4.5
const RAIO_MIN_MIRA_ORBE: float = 1.2
const COR_ORBE_MAGICO: Color = Color(0.55, 0.85, 1.0)
## Teleguiamento firme do orbe travado num alvo (fator de correção da direção por segundo).
const TELEGUIAMENTO_ORBE: float = 10.0
## Raio generoso do impacto do orbe (m): dá folga para o alvo em movimento não escapar por um passo.
const RAIO_IMPACTO_ORBE: float = 1.1
## Arma guardada nas costas (ao segurar caixa): diagonal no espaço do modelo (ombro direito → quadril
## esquerdo). Medidas reais dos .gltf: machado (axe_2handed) eixo longo +Y em y -0,43..+1,29 (centro
## 0,43) e lâmina em X ±0,62; espada (sword_1handed) +Y em y -0,37..+1,41 (centro 0,52) e X ±0,25.
## O dorso dos modelos (Barbarian/Knight) fica em z ≈ -0,46..-0,54; o plano central da arma encosta
## logo atrás (z -0,70 no machado, -0,64 na espada), com a face plana (local +Z) voltada para fora.
const COSTAS_DIAGONAL: Vector3 = Vector3(0.55, 0.83, 0.0)
const COSTAS_MACHADO_CENTRO: Vector3 = Vector3(0.0, 1.02, -0.70)
const COSTAS_MACHADO_MEIO: float = 0.43
const COSTAS_ESPADA_CENTRO: Vector3 = Vector3(0.0, 1.05, -0.64)
const COSTAS_ESPADA_MEIO: float = 0.52
## Bram — mergulho aéreo (ataque no ar).
const ANTECIPACAO_MERGULHO: float = 0.09
const VELOCIDADE_MERGULHO: float = 24.0
const RAIO_ONDA_MERGULHO: float = 3.2
const DANO_BASE_GOLPE: float = 1.0
## Lyra — cajado fincado no chão (tempo = special_cooldown).
const DISTANCIA_CAJADO: float = 1.1
const ALTURA_BASE_CAJADO: float = 0.9  # origem do staff.gltf fica 0,9 m acima da base
const DISTANCIA_RETORNO_CAJADO: float = 2.2
const TEMPO_TOQUE_MAX: float = 0.25  # [E] solto antes disso conta como toque (invoca); depois, é um carregamento cancelado
const DURACAO_GESTO_LYRA: float = 0.45
const DURACAO_GESTO_SWING: float = 0.5
const DURACAO_GESTO_STOMP: float = 0.62
const BOLHA_ALTURA: float = 0.75
const BOLHA_RAIO_ENCOSTA: float = 1.15
const INVENCIVEL_REVIVER: float = 1.5

@export_category("Identidade")
## Vaga de controle: 1 = P1 (p1_*, teclado WASD + mouse do P1), 2 = P2 (p2_*, setas/P2).
@export_range(1, 2) var control_slot: int = 1
## Herói jogável: "bram", "lyra" ou "linki" — independente da vaga (ver HeroCatalog).
@export var character_id: String = ""
@export var character_scene: PackedScene
@export var weapon_scene: PackedScene
@export var hand_bone_name: StringName = &"handslot.r"
## Papel de combate derivado do herói: HEAVY_MELEE = Bram, RANGED_MAGE = Lyra, SOLO_RANGER = Linki.
@export var role: PlayerRole = PlayerRole.HEAVY_MELEE
## Peso pesado (Bram): pressiona PressurePlate com requires_heavy sozinho.
@export var is_heavy: bool = false

@export_category("Arma")
## Ajuste fino de rotação da arma presa ao osso da mão (graus, Euler YXZ do nó da arma).
@export var weapon_rotation_offset_deg: Vector3 = Vector3.ZERO
## Ajuste fino de posição da arma no espaço do osso da mão.
@export var weapon_position_offset: Vector3 = Vector3.ZERO

@export_category("Coldre (Linki)")
## Só no Linki (SOLO_RANGER): parado, andando, empurrando caixa ou invocando Totem a espada fica nas costas.
@export var holster_when_idle: bool = true
## Segundos sem atacar até guardar a espada de volta nas costas.
@export var holster_delay: float = 2.0
## Velocidade da transição de subir/descer o braço e trocar a besta de lugar.
@export var holster_blend_speed: float = 9.0
## Osso do tronco onde a besta guardada fica presa.
@export var back_bone_name: StringName = &"chest"

@export_category("Indicador de mira")
## Seta 3D compacta no chão à frente do personagem (Linki: ponta de flecha branco-gelo/ciano; Lyra: rúnica mágica).
@export var aim_indicator_enabled: bool = true
@export var aim_indicator_color: Color = Color(0.92, 0.97, 1.0, 0.92)
@export var aim_indicator_accent_color: Color = Color(0.35, 0.82, 1.0, 0.95)
@export var aim_indicator_size: float = 1.0

@export_category("Combate")
@export var attack_cooldown: float = 0.5
@export var special_cooldown: float = 2.2
## Janela (s) em que um toque no especial feito um pouco antes da recarga zerar fica guardado e dispara sozinho.
@export var special_buffer_time: float = 0.25
@export var projectile_speed: float = 20.0
@export var projectile_range: float = 22.0

@export_category("Mira (Linki)")
## Só a vaga 1 (P1) mira com o mouse; um Linki na vaga 2 mira pela direção do personagem.
## true: o mouse (ou o stick direito) só gira a mira; o corpo anda com W/A/S/D 100% relativo à câmera.
## false: a mira (e o corpo) seguem a direção do W/A/S/D.
@export var solo_aim_with_mouse: bool = false

@export_category("Levitação (Lyra)")
## Alcance (m) para agarrar um alvo levitável com [J].
@export var levitation_range: float = 6.0
## Altura (m) acima do chão inicial em que o alvo é erguido ao ser agarrado.
@export var levitation_lift_height: float = 2.2
## Raio horizontal máximo (m) em torno da Lyra para mover o alvo levitado com as Setas.
@export var levitation_max_radius: float = 8.0
## Altura máxima (m) acima dos pés da Lyra para subir o alvo com [I].
@export var levitation_max_height: float = 6.0
## Velocidades (m/s) do alvo levitado: horizontal (Setas) e vertical ([I]/[U]).
@export var levitation_move_speed: float = 4.5
@export var levitation_vertical_speed: float = 3.0
## Altura mínima de queda (m) para um objeto solto causar dano de impacto ao pousar.
@export var levitation_impact_min_height: float = 1.2

@export_category("Modo Solo (Linki)")
## Distância (m) do ponto da Chuva de Raios quando solo_aim_with_mouse = false (mira pelo WASD).
@export var solo_rain_default_distance: float = 4.5
## Raio (m) em que o ponto mirado encaixa suavemente num inimigo ou RangedTarget próximo.
@export var solo_rain_snap_radius: float = 2.2
## Raio (m) do impacto da Chuva de Raios de Cristais.
@export var solo_rain_radius: float = 2.6

@export_category("Caixas (agarrar)")
## Velocidade de caminhada ao segurar uma PushableBox (empurrar/puxar).
@export var grab_speed: float = 2.8
## Folga (m) além do raio da cápsula para considerar o jogador encostado na caixa.
@export var grab_touch_margin: float = 0.3

@export_category("Totens (Linki)")
## Máximo de Totens de Solária ativos; ao invocar além disso, o mais antigo se desfaz.
@export var max_echoes: int = 2
## Segundos segurando [E] para recolher todos os totens de uma vez.
@export var echo_clear_hold_time: float = 1.0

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

@export_category("Baús")
## Distância (m) em que um baú fechado pode ser aberto com [F]/[E]/[J].
@export var alcance_bau: float = 2.3

@export_category("Segurança")
## Abaixo desta altura o jogador volta ao último Checkpoint ativo (ou à posição inicial): rede de
## segurança caso passe pela KillZone.
@export var fall_reset_y: float = -12.0

@export_category("Vida e dano")
## Corações (estilo Zelda).
@export var max_hp: int = 5
## Segundos de invencibilidade (piscada no modelo) após levar dano.
@export var invulnerability_time: float = 1.0
## Força do empurrão leve ao levar dano com direção/origem no info.
@export var damage_knockback: float = 5.0
## Velocidade (m/s) da bolha flutuante do Co-op indo até o parceiro vivo.
@export var bubble_speed: float = 2.2
## Corações restaurados ao reviver o parceiro em bolha (ou após a derrota no Solo).
@export var revive_hp: int = 2

@export_category("Esquiva (Dash)")
@export var dash_velocidade: float = 16.5
@export var dash_duracao: float = 0.17
@export var dash_cooldown: float = 1.1
## Tempo de invulnerabilidade (i-frames) durante a esquiva.
@export var dash_invencivel: float = 0.24

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var model_pivot: Node3D = $ModelPivot
@onready var ground_shadow_cast: RayCast3D = $GroundShadowCast

var _prefixo: String = "p1_"
var _posicao_inicial: Vector3 = Vector3.ZERO
var _ponto_respawn: Vector3 = Vector3.ZERO
var hp: int = 5
var _max_hp_base: int = 5
var _hp_inicializado: bool = false
var _invuln_timer: float = 0.0
var _dash_cd_left: float = 0.0
var _dash_timer: float = 0.0
var _dash_invuln_timer: float = 0.0
var _dash_dir: Vector3 = Vector3.FORWARD
var _dash_trail_timer: float = 0.0
var _overlay_dash: StandardMaterial3D
var _inclinacao: float = 0.0
var _tempo_piscar: float = 0.0
var _em_bolha: bool = false
var _bolha: Node3D
var _bolha_material: StandardMaterial3D
var _bolha_tempo: float = 0.0
var _aguardando_respawn: bool = false
var _fantasma_yaw: float = 0.0
var _fantasma_inclinacao: float = 0.0
var _tempo_desde_respawn: float = 10.0
var _camada_original: int = 2
var _mascara_original: int = 37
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
var _yaw_alvo: float = 0.0

var _attack_cd_left: float = 0.0
var _special_cd_left: float = 0.0
var _action_anim_timer: float = 0.0

enum ModoMira { MOUSE, ANALOGICO }
var _modo_mira: ModoMira = ModoMira.MOUSE
var _direcao_mira: Vector3 = Vector3.FORWARD
var _pos_mouse: Vector2 = Vector2.ZERO
var _mira_inicializada: bool = false
var _ponto_mira_chao: Vector3 = Vector3.ZERO
var _ponto_mira_chao_valido: bool = false
var _mirando_chuva: bool = false
var _mira_chuva_por_mouse: bool = false
var _botao_dir_antes: bool = false
var _previa_chuva: Node3D
var _ponto_chuva_previa: Vector3 = Vector3.ZERO
var _previa_chuva_valida: bool = false
var _tempo_previa: float = 0.0
var _lado_golpe: int = 0
var _lado_golpe_timer: float = 0.0
var _mirando_orbe: bool = false
var _ponto_mira_orbe: Vector3 = Vector3.ZERO
var _alvo_mira_orbe: Node3D = null
var _ciclo_orbe_antes: bool = false
var _visual_mira_orbe: OrbAimVisual

var _indicador_mira: MeshInstance3D
var _indicador_material: StandardMaterial3D
var _tempo_indicador: float = 0.0

var _encaixe_mao: BoneAttachment3D
var _encaixe_costas: BoneAttachment3D
var _arma: Node3D
var _transform_costas: Transform3D = Transform3D.IDENTITY
var _arma_na_mao: bool = true
var _pose_mira: RangerAimPose
var _empunhada: bool = false
var _peso_empunhada: float = 0.0
var _holster_timer: float = 0.0

var _pose_acao: ActionPose
var _gesto_acao: StringName = &""
var _gesto_tempo: float = 0.0
var _gesto_duracao: float = 0.0
var _plunge_estado: int = 0
var _plunge_tempo: float = 0.0
var _plunge_fase: float = 0.0
var _cajado_fincado: Node3D
var _coroa: CrystalCrown
var _cajado_timer: float = 0.0
var _levitando: Node3D = null
var _feixe_levitacao: Node3D
var _marcador_levitacao: Node3D
var _luz_levitacao: OmniLight3D
var _tempo_levitacao: float = 0.0
var _levitacao_centro: Vector3 = Vector3.ZERO
var _levitacao_chao_y: float = 0.0
var _pose_levitacao: float = 0.0
var _queda_objeto: Node3D = null
var _queda_origem_y: float = 0.0
var _queda_ultimo_y: float = 0.0
var _queda_pico: float = 0.0
var _queda_timer: float = 0.0
var _levitado: bool = false
var _pulso_pendente: bool = false
var _especial_buffer_timer: float = 0.0
var _recusa_especial_timer: float = 0.0
var _protegido_coroa: bool = false
var _aura_coroa: MeshInstance3D
var _aura_coroa_material: StandardMaterial3D
var _aura_coroa_tempo: float = 0.0
var _segurando_interacao: bool = false
var _tempo_interacao: float = 0.0
var _anel_carga: MeshInstance3D
var _contador_totens: int = 0
var _caixa_agarrada: PushableBox = null
var _caixa_proxima: PushableBox = null
var _lado_agarre: Vector3 = Vector3.ZERO
var _distancia_agarre: float = 1.0
var _pose_agarrao: float = 0.0


## Define a vaga de controle e o herói a partir do catálogo (chamado pela arena antes do add_child).
func configurar(slot: int, heroi_id: String) -> void:
	control_slot = clampi(slot, 1, 2)
	character_id = HeroCatalog.normalizar(heroi_id)
	_aplicar_definicao_heroi()


## Aplica papel, modelo, arma, cooldowns e cores de mira do herói desta instância.
func _aplicar_definicao_heroi() -> void:
	var def: Dictionary = HeroCatalog.get_def(character_id)
	match character_id:
		HeroCatalog.BRAM:
			role = PlayerRole.HEAVY_MELEE
		HeroCatalog.LYRA:
			role = PlayerRole.RANGED_MAGE
		_:
			role = PlayerRole.SOLO_RANGER
	character_scene = def.get("cena") as PackedScene
	weapon_scene = def.get("arma") as PackedScene
	hand_bone_name = &"handslot.r"
	attack_cooldown = float(def.get("attack_cooldown", attack_cooldown))
	special_cooldown = float(def.get("special_cooldown", special_cooldown))
	is_heavy = bool(def.get("is_heavy", false))
	if def.has("mira_cor"):
		aim_indicator_color = def["mira_cor"] as Color
	if def.has("mira_acento"):
		aim_indicator_accent_color = def["mira_acento"] as Color
	# Mouse é da vaga 1: Linki do P1 mira com o mouse; Linki do P2 mira pela direção do corpo.
	solo_aim_with_mouse = role == PlayerRole.SOLO_RANGER and control_slot == 1


## Herói desta instância ("bram", "lyra" ou "linki").
func get_character_id() -> String:
	return character_id


## Verdadeiro quando a partida está no Solo (derrota individual em vez da bolha do Co-op).
func _em_modo_solo() -> bool:
	if not is_inside_tree():
		return GameState.modo_de_jogo == GameState.MODO_SOLO
	var arena: Node = get_tree().get_first_node_in_group("arena")
	if arena != null and arena.has_method("is_solo"):
		return bool(arena.call("is_solo"))
	return GameState.modo_de_jogo == GameState.MODO_SOLO


func _ready() -> void:
	_prefixo = "p%d_" % control_slot
	if character_id.is_empty():
		match role:
			PlayerRole.HEAVY_MELEE:
				character_id = HeroCatalog.BRAM
			PlayerRole.RANGED_MAGE:
				character_id = HeroCatalog.LYRA
			_:
				character_id = HeroCatalog.LINKI
	if character_scene == null or weapon_scene == null:
		_aplicar_definicao_heroi()
	if control_slot != 1 and role == PlayerRole.SOLO_RANGER:
		solo_aim_with_mouse = false
	_posicao_inicial = global_position
	_ponto_respawn = _posicao_inicial
	_max_hp_base = max_hp
	GameState.aplicar_bonus_no_jogador(self)
	hp = max_hp
	_hp_inicializado = true
	_camada_original = collision_layer
	_mascara_original = collision_mask
	_jump_velocity = 2.0 * jump_height / jump_time_to_peak
	_gravity_rise = 2.0 * jump_height / (jump_time_to_peak * jump_time_to_peak)
	_gravity_fall = 2.0 * jump_height / (jump_time_to_descent * jump_time_to_descent)
	_montar_modelo()
	_yaw_alvo = model_pivot.rotation.y
	_montar_arma()
	_montar_animacoes()
	_ajustar_colisao()
	_montar_sombra()
	_montar_aura_coroa()
	_montar_pose_acao()
	if role == PlayerRole.HEAVY_MELEE:
		# Bram também pode ser levitado pela Lyra (parceiro no Co-op).
		add_to_group("levitavel")
	if role == PlayerRole.RANGED_MAGE:
		_montar_feixe_levitacao()
		_montar_mira_orbe()
	if role == PlayerRole.SOLO_RANGER:
		_direcao_mira = _direcao_frente()
		_botao_dir_antes = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		_colocar_arma_nas_costas()
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_montar_anel_carga()
	if aim_indicator_enabled and (role == PlayerRole.SOLO_RANGER or role == PlayerRole.RANGED_MAGE):
		_montar_indicador_mira()
	_play(&"Idle_A")


## Ao sair da árvore (ex.: troca para o Modo Solo, que remove a Lyra/Player2): solta tudo com segurança.
func _exit_tree() -> void:
	CombatFx.cancelar_hitstop()
	_soltar_levitado()
	_queda_objeto = null
	_soltar_caixa()
	_cancelar_mira_chuva()
	_cancelar_mira_orbe()


func _physics_process(delta: float) -> void:
	_tempo_desde_respawn += delta
	if _aguardando_respawn:
		# Fim de Jogo aberto (Solo): entradas pausadas at00e9 escolher "Voltar ao Checkpoint" ou "Reiniciar fase".
		velocity = Vector3.ZERO
		_atualizar_invencibilidade(delta)
		return
	if _em_bolha:
		_atualizar_bolha(delta)
		return
	if _levitado:
		_atualizar_levitado(delta)
		_atualizar_invencibilidade(delta)
		return
	var estava_no_chao: bool = is_on_floor()
	var bloqueado: bool = _controles_bloqueados()
	# Movimento do W/A/S/D sempre relativo à câmera (Co-op e Solo), definido antes da mira.
	var entrada: Vector2 = Vector2.ZERO if bloqueado else Input.get_vector(_acao("left"), _acao("right"), _acao("up"), _acao("down"))
	_direcao_atual = _direcao_relativa_camera(entrada)
	_atualizar_dash(delta)
	if not bloqueado:
		_atualizar_buffer_pulo(delta)
		_atualizar_mira()
	_atualizar_coldre(delta)
	_atualizar_gesto(delta)
	if not bloqueado:
		_processar_habilidades(delta)
	_atualizar_pose_agarrao(delta)
	_atualizar_pose_levitacao(delta)
	_mover_horizontal(_direcao_atual, delta)
	_aplicar_pulo_e_gravidade(delta)
	move_and_slide()
	_verificar_queda_no_vazio()
	_atualizar_estado_chao(delta, estava_no_chao)
	_atualizar_mergulho(delta)
	_atualizar_cajado(delta)
	_atualizar_levitacao(delta)
	_atualizar_queda_levitada(delta)
	if _pulso_pendente and role == PlayerRole.RANGED_MAGE and is_on_floor() and _special_cd_left <= 0.0:
		_pulso_pendente = false
		_executar_especial()
	_atualizar_rotacao(delta)
	_atualizar_inclinacao(delta)
	_atualizar_sombra()
	_atualizar_aura(delta)
	_atualizar_indicador_mira(delta)
	_atualizar_animacao(delta)
	_atualizar_invencibilidade(delta)


# --- Montagem (modelo, arma, animações, cápsula, sombra) -------------------------------------

func _montar_modelo() -> void:
	if character_scene == null:
		push_warning("Herói '%s' (vaga %d) sem character_scene." % [character_id, control_slot])
		return
	_modelo = character_scene.instantiate() as Node3D
	if _modelo == null:
		push_warning("character_scene do herói '%s' (vaga %d) não tem raiz Node3D." % [character_id, control_slot])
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
	_encaixe_mao = BoneAttachment3D.new()
	_encaixe_mao.name = "WeaponAttachment"
	_esqueleto.add_child(_encaixe_mao)
	_encaixe_mao.bone_name = hand_bone_name
	_arma = weapon_scene.instantiate() as Node3D
	if _arma == null:
		return
	_encaixe_mao.add_child(_arma)
	_arma.transform = _transform_arma_na_mao()
	_arma_na_mao = true
	# Bram (machado) e Linki (espada) guardam a arma nas costas enquanto seguram uma caixa.
	if role == PlayerRole.HEAVY_MELEE or role == PlayerRole.SOLO_RANGER:
		_montar_encaixe_costas()


## Linki agora empunha uma espada: sem coldre (arma sempre na mão).
func _usa_coldre() -> bool:
	return false


func _transform_arma_na_mao() -> Transform3D:
	return Transform3D(Basis.from_euler(weapon_rotation_offset_deg * (PI / 180.0)), weapon_position_offset)


## Segundo encaixe no tronco (osso "chest"): arma na diagonal das costas, com a face plana (local +Z)
## voltada para fora (-Z do modelo). O eixo longo (local +Y no machado e na espada) segue a diagonal.
func _montar_encaixe_costas() -> void:
	var osso: StringName = back_bone_name
	var idx: int = _esqueleto.find_bone(osso)
	if idx < 0:
		osso = &"chest"
		idx = _esqueleto.find_bone(osso)
	if idx < 0:
		push_warning("Vaga %d: osso das costas '%s' não encontrado; arma não vai às costas." % [control_slot, str(back_bone_name)])
		return
	_encaixe_costas = BoneAttachment3D.new()
	_encaixe_costas.name = "BackWeaponAttachment"
	_esqueleto.add_child(_encaixe_costas)
	_encaixe_costas.bone_name = osso
	var centro: Vector3 = COSTAS_ESPADA_CENTRO
	var meio: float = COSTAS_ESPADA_MEIO
	if role == PlayerRole.HEAVY_MELEE:
		centro = COSTAS_MACHADO_CENTRO
		meio = COSTAS_MACHADO_MEIO
	var eixo_y: Vector3 = COSTAS_DIAGONAL.normalized()
	var eixo_z: Vector3 = Vector3(0.0, 0.0, -1.0)
	var eixo_x: Vector3 = eixo_y.cross(eixo_z).normalized()
	var base := Basis(eixo_x, eixo_y, eixo_z)
	var origem: Vector3 = centro - eixo_y * meio
	var alvo := Transform3D(base, origem)
	# Converte do espaço do modelo (repouso do esqueleto) para o espaço do osso.
	var repouso: Transform3D = _esqueleto.get_bone_global_rest(idx)
	_transform_costas = repouso.affine_inverse() * alvo


func _colocar_arma_nas_costas() -> void:
	if _arma == null or _encaixe_costas == null:
		return
	if _arma.get_parent() != _encaixe_costas:
		_arma.reparent(_encaixe_costas, false)
	_arma.transform = _transform_costas
	_arma_na_mao = false


func _colocar_arma_na_mao() -> void:
	if _arma == null or _encaixe_mao == null:
		return
	if _arma.get_parent() != _encaixe_mao:
		_arma.reparent(_encaixe_mao, false)
	_arma.transform = _transform_arma_na_mao()
	_arma_na_mao = true


## Cria o modificador de pose de mira e define o estado inicial (guardada nas costas, ou sempre na mão).
func _montar_pose_mira() -> void:
	if _esqueleto == null:
		return
	if not _usa_coldre():
		_empunhada = true
		_peso_empunhada = 1.0
	_pose_mira = RangerAimPose.new()
	_pose_mira.name = "RangerAimPose"
	_esqueleto.add_child(_pose_mira)
	_pose_mira.peso = _peso_empunhada


## Linki saca a espada instantaneamente (costas -> mão direita) ao atacar; o timer de guardar é reiniciado.
func _sacar_arma() -> void:
	if role != PlayerRole.SOLO_RANGER:
		return
	_empunhada = true
	_holster_timer = holster_delay
	if not _arma_na_mao:
		_colocar_arma_na_mao()


## Espada do Linki: guardada nas costas por padrão; volta às costas após holster_delay sem atacar.
func _atualizar_coldre(delta: float) -> void:
	if role != PlayerRole.SOLO_RANGER:
		return
	if _caixa_agarrada != null:
		_empunhada = false
		_holster_timer = 0.0
		if _arma_na_mao:
			_colocar_arma_nas_costas()
		return
	if _empunhada:
		_holster_timer = maxf(0.0, _holster_timer - delta)
		if _holster_timer <= 0.0 and _gesto_acao == &"":
			_empunhada = false
			_colocar_arma_nas_costas()
	elif _arma_na_mao:
		_colocar_arma_nas_costas()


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
	# Transições suaves entre Idle/Corrida/Pulo/Ação (sem deslizar travado).
	_anim_player.playback_default_blend_time = 0.15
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
		if nome.contains("Arm") or nome.contains("Hat") or nome.contains("Cape") or nome.contains("Quiver"):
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


# --- Mira do Linki (Modo Solo) e indicador de mira (Linki e Lyra) ------------------------------

## Seta compacta no chão (local -Z = direção).
## Estilo &"virote" (Linki): ponta de flecha chevron chanfrada (parte principal branco-gelo, contorno escuro
## por baixo e núcleo ciano) + dois losangos de trajetória saindo do Linki.
## Estilo &"runa" (Lyra): ponta mágica com haste, losango e asas (núcleo no acento).
func _criar_malha_indicador(estilo: StringName, parte: StringName) -> ImmediateMesh:
	var malha := ImmediateMesh.new()
	malha.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if estilo == &"virote":
		var escala: float = 1.0
		if parte == &"contorno":
			escala = 1.18
		elif parte == &"nucleo":
			escala = 0.52
		# Cada metade do chevron é um quadrilátero convexo: ponta, asa externa, asa interna, entalhe.
		_adicionar_poligono_plano(malha, _escalar_pontos([Vector3(0.0, 0.0, -0.46), Vector3(0.26, 0.0, -0.14), Vector3(0.15, 0.0, -0.03), Vector3(0.0, 0.0, -0.27)], escala))
		_adicionar_poligono_plano(malha, _escalar_pontos([Vector3(0.0, 0.0, -0.46), Vector3(-0.26, 0.0, -0.14), Vector3(-0.15, 0.0, -0.03), Vector3(0.0, 0.0, -0.27)], escala))
		# Dois losangos de trajetória (do Linki em direção à ponta).
		_adicionar_poligono_plano(malha, _escalar_pontos([Vector3(0.0, 0.0, 0.03), Vector3(0.065, 0.0, 0.10), Vector3(0.0, 0.0, 0.17), Vector3(-0.065, 0.0, 0.10)], escala))
		_adicionar_poligono_plano(malha, _escalar_pontos([Vector3(0.0, 0.0, 0.29), Vector3(0.045, 0.0, 0.35), Vector3(0.0, 0.0, 0.41), Vector3(-0.045, 0.0, 0.35)], escala))
	elif parte == &"nucleo":
		_adicionar_poligono_plano(malha, [Vector3(0.0, 0.0, 0.34), Vector3(0.075, 0.0, 0.22), Vector3(0.0, 0.0, 0.10), Vector3(-0.075, 0.0, 0.22)])
		_adicionar_poligono_plano(malha, [Vector3(-0.22, 0.0, -0.02), Vector3(-0.11, 0.0, -0.20), Vector3(-0.21, 0.0, -0.22)])
		_adicionar_poligono_plano(malha, [Vector3(0.22, 0.0, -0.02), Vector3(0.11, 0.0, -0.20), Vector3(0.21, 0.0, -0.22)])
	else:
		_adicionar_poligono_plano(malha, [Vector3(-0.035, 0.0, 0.14), Vector3(0.035, 0.0, 0.14), Vector3(0.035, 0.0, -0.16), Vector3(-0.035, 0.0, -0.16)])
		_adicionar_poligono_plano(malha, [Vector3(-0.13, 0.0, -0.14), Vector3(0.13, 0.0, -0.14), Vector3(0.0, 0.0, -0.46)])
		_adicionar_poligono_plano(malha, [Vector3(0.0, 0.0, 0.34), Vector3(0.075, 0.0, 0.22), Vector3(0.0, 0.0, 0.10), Vector3(-0.075, 0.0, 0.22)])
		_adicionar_poligono_plano(malha, [Vector3(-0.22, 0.0, -0.02), Vector3(-0.11, 0.0, -0.20), Vector3(-0.21, 0.0, -0.22)])
		_adicionar_poligono_plano(malha, [Vector3(0.22, 0.0, -0.02), Vector3(0.11, 0.0, -0.20), Vector3(0.21, 0.0, -0.22)])
	malha.surface_end()
	return malha


func _escalar_pontos(pontos: Array, escala: float) -> Array:
	var saida: Array = []
	for p: Vector3 in pontos:
		saida.append(Vector3(p.x * escala, 0.0, p.z * escala))
	return saida


func _adicionar_poligono_plano(malha: ImmediateMesh, pontos: Array) -> void:
	# Polígonos convexos em leque; cull desligado dispensa ordem de winding.
	for i: int in range(1, pontos.size() - 1):
		malha.surface_add_vertex(pontos[0])
		malha.surface_add_vertex(pontos[i])
		malha.surface_add_vertex(pontos[i + 1])


func _criar_material_indicador(cor: Color, aditivo: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if aditivo:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = cor
	return material


func _montar_indicador_mira() -> void:
	var estilo: StringName = &"virote" if role == PlayerRole.SOLO_RANGER else &"runa"
	_indicador_mira = MeshInstance3D.new()
	_indicador_mira.name = "Mira"
	_indicador_mira.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_indicador_mira.mesh = _criar_malha_indicador(estilo, &"principal")
	_indicador_material = _criar_material_indicador(aim_indicator_color, estilo == &"runa")
	_indicador_mira.material_override = _indicador_material
	add_child(_indicador_mira)
	_indicador_mira.top_level = true
	_indicador_mira.visible = false
	if estilo == &"virote":
		# Contorno/sombra escura logo abaixo da seta para leitura em qualquer piso.
		var contorno := MeshInstance3D.new()
		contorno.name = "Contorno"
		contorno.mesh = _criar_malha_indicador(estilo, &"contorno")
		contorno.material_override = _criar_material_indicador(Color(0.02, 0.05, 0.08, 0.8), false)
		contorno.position = Vector3(0.0, -0.014, 0.0)
		contorno.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_indicador_mira.add_child(contorno)
	var nucleo := MeshInstance3D.new()
	nucleo.name = "Nucleo"
	nucleo.mesh = _criar_malha_indicador(estilo, &"nucleo")
	nucleo.material_override = _criar_material_indicador(aim_indicator_accent_color, true)
	nucleo.position = Vector3(0.0, 0.008, 0.0)
	nucleo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_indicador_mira.add_child(nucleo)


## Seta logo à frente do personagem apontando a direção do disparo (Linki) ou do olhar (Lyra).
func _atualizar_indicador_mira(delta: float) -> void:
	if _indicador_mira == null:
		return
	var dir: Vector3
	if role == PlayerRole.SOLO_RANGER:
		dir = _direcao_mira
	else:
		dir = _direcao_frente()
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		_indicador_mira.visible = false
		return
	dir = dir.normalized()
	_tempo_indicador += delta
	var tamanho: float = maxf(aim_indicator_size, 0.1)
	var flutua: float = 0.0
	if role == PlayerRole.RANGED_MAGE:
		flutua = 0.03 + sin(_tempo_indicador * 3.0) * 0.025
		var pulso: float = 0.82 + 0.18 * sin(_tempo_indicador * 4.0)
		if _indicador_material != null:
			_indicador_material.albedo_color = Color(
				aim_indicator_color.r, aim_indicator_color.g, aim_indicator_color.b,
				aim_indicator_color.a * pulso)
		var nucleo: MeshInstance3D = _indicador_mira.get_node_or_null("Nucleo") as MeshInstance3D
		if nucleo != null:
			var mat_nucleo: StandardMaterial3D = nucleo.material_override as StandardMaterial3D
			if mat_nucleo != null:
				mat_nucleo.albedo_color = Color(
					aim_indicator_accent_color.r, aim_indicator_accent_color.g, aim_indicator_accent_color.b,
					aim_indicator_accent_color.a * (0.7 + 0.3 * sin(_tempo_indicador * 5.0)))
	var yaw: float = atan2(-dir.x, -dir.z)
	var base := Basis(Vector3.UP, yaw).scaled(Vector3(tamanho, 1.0, tamanho))
	var pos: Vector3 = global_position + dir * (DISTANCIA_INDICADOR * tamanho) + Vector3(0.0, ALTURA_INDICADOR + flutua, 0.0)
	_indicador_mira.global_transform = Transform3D(base, pos)
	_indicador_mira.visible = _pode_mostrar_indicador()


## No Solo o indicador é do Linki; no Co-op, o da Lyra fica sempre visível.
func _pode_mostrar_indicador() -> bool:
	if _caixa_agarrada != null:
		return false
	if role == PlayerRole.RANGED_MAGE and _mirando_orbe:
		return false
	if role == PlayerRole.SOLO_RANGER:
		# Sem mira por mouse a seta seria redundante: o golpe segue o WASD.
		return solo_aim_with_mouse
	return role == PlayerRole.RANGED_MAGE


## O mouse pertence à vaga 1 (P1): cliques atacam com o Linki; segurar Botão Direito mira a Chuva
## de Raios no cursor (tratado em _atualizar_mira_chuva_solo); Esc/Clique Esq. cancelam a mira.
## Um Linki na vaga 2 (P2) ignora o mouse e ataca/mira pelas ações p2_* e pela direção do corpo.
func _unhandled_input(evento: InputEvent) -> void:
	if _controles_bloqueados():
		return
	if role == PlayerRole.RANGED_MAGE:
		# Mira do Orbe: Esc cancela sem cooldown. O mouse não participa da mira da Lyra.
		if evento is InputEventKey:
			var tecla_mage: InputEventKey = evento as InputEventKey
			if tecla_mage.pressed and tecla_mage.keycode == KEY_ESCAPE and _mirando_orbe:
				_cancelar_mira_orbe()
				var vp_mage: Viewport = get_viewport()
				if vp_mage != null:
					vp_mage.set_input_as_handled()
		return
	if role != PlayerRole.SOLO_RANGER:
		return
	if _aguardando_respawn or _em_bolha:
		return
	if evento is InputEventKey:
		var tecla: InputEventKey = evento as InputEventKey
		if tecla.pressed and tecla.keycode == KEY_ESCAPE and _mirando_chuva:
			_cancelar_mira_chuva()
			var vp: Viewport = get_viewport()
			if vp != null:
				vp.set_input_as_handled()
		return
	if control_slot != 1:
		return
	if evento is InputEventMouseMotion:
		if not solo_aim_with_mouse:
			return
		_pos_mouse = (evento as InputEventMouseMotion).position
		_mira_inicializada = true
		_modo_mira = ModoMira.MOUSE
		_atualizar_mira_do_mouse(_pos_mouse)
	elif evento is InputEventMouseButton:
		var botao: InputEventMouseButton = evento as InputEventMouseButton
		if not botao.pressed:
			return
		if botao.button_index != MOUSE_BUTTON_LEFT:
			# Botão Direito (segurar/soltar) é lido por polling em _atualizar_mira_chuva_solo.
			return
		if _mirando_chuva:
			# Clique Esquerdo durante a mira cancela sem gastar cooldown nem atacar.
			_cancelar_mira_chuva()
			var vp: Viewport = get_viewport()
			if vp != null:
				vp.set_input_as_handled()
			return
		if solo_aim_with_mouse:
			_pos_mouse = botao.position
			_mira_inicializada = true
			_modo_mira = ModoMira.MOUSE
			_atualizar_mira_do_mouse(_pos_mouse)
			_virar_para_mira()
		if _tentar_abrir_bau():
			var vp_bau: Viewport = get_viewport()
			if vp_bau != null:
				vp_bau.set_input_as_handled()
			return
		if _attack_cd_left <= 0.0:
			_executar_ataque()
		var viewport: Viewport = get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func _atualizar_mira() -> void:
	if role != PlayerRole.SOLO_RANGER:
		return
	if not solo_aim_with_mouse:
		# Mira segue o W/A/S/D (mesma direção relativa à câmera do movimento); parado, mantém a última.
		_ponto_mira_chao_valido = false
		if _direcao_atual.length_squared() > 0.01:
			_direcao_mira = _direcao_atual.normalized()
		return
	_atualizar_mira_analogico()
	if _modo_mira == ModoMira.MOUSE:
		if not _mira_inicializada:
			var viewport: Viewport = get_viewport()
			if viewport != null:
				_pos_mouse = viewport.get_mouse_position()
				_mira_inicializada = true
		_atualizar_mira_do_mouse(_pos_mouse)


## Stick direito: X = direita da câmera, Y para baixo = aproxima da câmera; mantém a última direção ao soltar.
func _atualizar_mira_analogico() -> void:
	var dispositivo: int = maxi(control_slot - 1, 0)
	var stick: Vector2 = Vector2(Input.get_joy_axis(dispositivo, JOY_AXIS_RIGHT_X), Input.get_joy_axis(dispositivo, JOY_AXIS_RIGHT_Y))
	if stick.length() < RAIO_MIRA_ANALOGICO:
		return
	var dir: Vector3 = _direcao_relativa_camera(stick)
	if dir.length_squared() < 0.0001:
		return
	_modo_mira = ModoMira.ANALOGICO
	_direcao_mira = dir.normalized()
	_sacar_arma()


## Raycast da câmera até o plano horizontal na altura do peito do Linki.
func _atualizar_mira_do_mouse(pos_tela: Vector2) -> void:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var camera: Camera3D = viewport.get_camera_3d()
	if camera == null:
		return
	var origem: Vector3 = camera.project_ray_origin(pos_tela)
	var normal: Vector3 = camera.project_ray_normal(pos_tela)
	if absf(normal.y) < 0.0001:
		return
	var plano := Plane(Vector3.UP, global_position.y + ALTURA_PLANO_MIRA)
	var encontro: Variant = plano.intersects_ray(origem, normal)
	if encontro == null:
		return
	var ponto: Vector3 = encontro as Vector3
	var centro: Vector3 = global_position + Vector3(0.0, ALTURA_PLANO_MIRA, 0.0)
	var dir: Vector3 = ponto - centro
	dir.y = 0.0
	if dir.length() < 0.2:
		return
	_direcao_mira = dir.normalized()
	# Ponto mirado no chão (usado pela Chuva de Raios de Cristais).
	var plano_chao := Plane(Vector3.UP, global_position.y)
	var encontro_chao: Variant = plano_chao.intersects_ray(origem, normal)
	if encontro_chao != null:
		_ponto_mira_chao = encontro_chao as Vector3
		_ponto_mira_chao_valido = true
	else:
		_ponto_mira_chao_valido = false


func _virar_para_mira() -> void:
	_yaw_alvo = atan2(-_direcao_mira.x, -_direcao_mira.z)
	model_pivot.rotation.y = _yaw_alvo


## Direção dos disparos: no Solo segue a mira (mouse/stick); nos demais, a frente do modelo.
func _direcao_disparo() -> Vector3:
	if role == PlayerRole.SOLO_RANGER and _direcao_mira.length_squared() > 0.001:
		return _direcao_mira
	return _direcao_frente()


# --- Movimento -------------------------------------------------------------------------------

func _acao(sufixo: String) -> StringName:
	return StringName(_prefixo + sufixo)


## Ação de interação [E]/[J] deste jogador (usada pelo Descanso no Checkpoint).
func get_acao_interacao() -> StringName:
	return _acao("interact")


## Está dentro da área de algum Checkpoint? Lá a interação vira "Descansar".
func _em_area_de_checkpoint() -> bool:
	if not is_inside_tree():
		return false
	for no: Node in get_tree().get_nodes_in_group("checkpoint"):
		if no.has_method("esta_dentro") and bool(no.call("esta_dentro", self)):
			return true
	return false


## Ataque/Especial do herói na vaga dele (p1_* ou p2_*). O Linki usa as mesmas ações do slot
## (o mouse é tratado à parte, só na vaga 1).
func _acao_habilidade(sufixo: String) -> StringName:
	return _acao(sufixo)


## Atalho legado do Solo: [J]/[K] (solo_attack/solo_special) continuam valendo para o Linki da vaga 1
## apenas no modo Solo — no Co-op [J]/[K] pertencem ao P2 e não podem disparar o P1.
func _alias_solo(acao: StringName) -> bool:
	if role != PlayerRole.SOLO_RANGER or control_slot != 1:
		return false
	return _em_modo_solo() and Input.is_action_just_pressed(acao)


func _alias_solo_pressionado(acao: StringName) -> bool:
	if role != PlayerRole.SOLO_RANGER or control_slot != 1:
		return false
	return _em_modo_solo() and Input.is_action_pressed(acao)


func _atualizar_buffer_pulo(delta: float) -> void:
	if _caixa_agarrada != null or (role == PlayerRole.RANGED_MAGE and _levitando != null):
		_jump_buffer_timer = 0.0
		return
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
	if _dash_timer > 0.0:
		# Dash: impulso rápido na direção escolhida (ignora a inércia comum).
		var fator: float = clampf(_dash_timer / maxf(dash_duracao, 0.01), 0.4, 1.0)
		velocity.x = _dash_dir.x * dash_velocidade * fator
		velocity.z = _dash_dir.z * dash_velocidade * fator
		return
	if role == PlayerRole.RANGED_MAGE and _levitando != null:
		# Levitando: a Lyra firma os pés e aponta o cajado; as Setas movem o objeto, não ela.
		velocity.x = 0.0
		velocity.z = 0.0
		return
	if _caixa_agarrada != null:
		# Empurra, puxa ou desliza a caixa em qualquer direção do WASD (relativo à câmera), devagar.
		# A caixa e o jogador andam juntos pelo deslocamento real da caixa (se ela travar numa parede,
		# o jogador para junto; se o jogador encostar numa parede, a separação cresce e solta).
		var vel_caixa: Vector3 = direcao * grab_speed
		var desloc: Vector3 = _caixa_agarrada.avancar_agarrada(vel_caixa, delta)
		var horiz: Vector3 = desloc / maxf(delta, 0.0001)
		# Mantém o mesmo deslocamento relativo ao centro da caixa (colado na face agarrada).
		var alvo: Vector3 = _caixa_agarrada.global_position + _lado_agarre * _distancia_agarre
		var correcao: Vector3 = alvo - global_position
		correcao.y = 0.0
		horiz += (correcao * 10.0).limit_length(3.0)
		velocity.x = horiz.x
		velocity.z = horiz.z
		return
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
	# Mergulho aéreo: antecipação suspende o corpo; queda é reta e rápida.
	if _plunge_estado == 1:
		velocity = Vector3.ZERO
		return
	if _plunge_estado == 2:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = -VELOCIDADE_MERGULHO
		return
	if _dash_timer > 0.0:
		# Dash suspende a gravidade (esquiva limpa no chão ou no ar).
		velocity.y = 0.0
		return
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = _jump_velocity
		_jumping = true
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		_land_timer = 0.0
		_squash_modelo(0.86, 1.15, 0.18)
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
	cair_no_vazio(1)


## Salva o ponto de respawn vindo do último Checkpoint ativo da arena (Co-op e Solo).
func definir_ponto_respawn(ponto: Vector3) -> void:
	_ponto_respawn = ponto


## Respawn no último Checkpoint ativo (ou na posição inicial): zera velocidade, solta caixa e
## levitação em andamento, limpa gestos/arma e dá um pulso suave ao reaparecer.
func voltar_ao_checkpoint() -> void:
	if not is_inside_tree():
		return
	global_position = _ponto_respawn + Vector3(0.0, 0.05, 0.0)
	velocity = Vector3.ZERO
	_tempo_desde_respawn = 0.0
	_resetar_estado_apos_queda()
	_squash_modelo(0.86, 1.16, 0.2)
	_current_anim = &""
	_play(&"Idle_A")
	# Arma volta ao estado padrão (Linki: espada nas costas; Bram: machado na mão) para nunca travar.
	if role == PlayerRole.SOLO_RANGER:
		_empunhada = false
		_colocar_arma_nas_costas()
	elif _encaixe_costas != null and _arma != null and not _arma_na_mao:
		_colocar_arma_na_mao()
	var pai: Node = get_parent()
	if pai != null:
		PuzzleFx.criar_explosao(pai, global_position + Vector3(0.0, 0.6, 0.0), Color(0.75, 0.95, 1.0), 8, 2.2, 0.06, 0.4)


func _resetar_estado_apos_queda() -> void:
	_air_time = 0.0
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_land_timer = 0.0
	_jumping = false
	# Cancela gestos/estados pendentes para nunca travar após o reset.
	_plunge_estado = 0
	_plunge_tempo = 0.0
	_gesto_acao = &""
	if _pose_acao != null:
		_pose_acao.peso = 0.0
	_pulso_pendente = false
	_especial_buffer_timer = 0.0
	_recusa_especial_timer = 0.0
	_soltar_caixa()
	_pose_agarrao = 0.0
	_cancelar_mira_chuva()
	_cancelar_mira_orbe()
	_segurando_interacao = false
	_tempo_interacao = 0.0
	_atualizar_anel_carga(0.0, false)
	_soltar_levitado()
	_queda_objeto = null
	_recolher_cajado(true)


func _atualizar_estado_chao(delta: float, estava_no_chao: bool) -> void:
	if is_on_floor():
		if not estava_no_chao and _air_time >= TEMPO_MINIMO_QUEDA_PARA_POUSO:
			_land_timer = _jump_land_length
			_squash_modelo(1.16, 0.84, 0.18)
			_play(&"Jump_Land")
		_coyote_timer = coyote_time
		_air_time = 0.0
		_jumping = false
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		_air_time += delta


func _atualizar_rotacao(delta: float) -> void:
	if role == PlayerRole.RANGED_MAGE and _levitando != null:
		# Levitando: a Lyra fica de frente para o objeto suspenso, apontando o cajado.
		var ate_alvo: Vector3 = _levitando.global_position - global_position
		ate_alvo.y = 0.0
		if ate_alvo.length_squared() > 0.001:
			_yaw_alvo = atan2(-ate_alvo.x, -ate_alvo.z)
	elif role == PlayerRole.RANGED_MAGE and _mirando_orbe:
		# Mirando o orbe: encara o ponto da mira no chão.
		var ate_mira: Vector3 = _ponto_mira_orbe - global_position
		ate_mira.y = 0.0
		if ate_mira.length_squared() > 0.001:
			_yaw_alvo = atan2(-ate_mira.x, -ate_mira.z)
	elif _caixa_agarrada != null:
		# Segurando a caixa o corpo fica virado para ela (empurrando de frente ou puxando de costas).
		var ate_caixa: Vector3 = _caixa_agarrada.global_position - global_position
		ate_caixa.y = 0.0
		if ate_caixa.length_squared() > 0.001:
			_yaw_alvo = atan2(-ate_caixa.x, -ate_caixa.z)
	elif role == PlayerRole.SOLO_RANGER and _mirando_chuva and _previa_chuva_valida:
		# Mirando a Chuva de Raios: encara o ponto marcado (só enquanto segura a mira).
		_yaw_alvo = atan2(-_direcao_mira.x, -_direcao_mira.z)
	elif role == PlayerRole.SOLO_RANGER and solo_aim_with_mouse:
		# No Solo o Linki encara a mira (mouse ou stick direito), mesmo andando.
		_yaw_alvo = atan2(-_direcao_mira.x, -_direcao_mira.z)
	elif _direcao_atual.length_squared() > 0.001:
		_yaw_alvo = atan2(-_direcao_atual.x, -_direcao_atual.z)
	# Mesmo após soltar a tecla, termina o giro até o último ângulo pedido (evita atirar torto após um toque curto).
	if absf(angle_difference(model_pivot.rotation.y, _yaw_alvo)) < 0.001:
		return
	model_pivot.rotation.y = lerp_angle(model_pivot.rotation.y, _yaw_alvo, 1.0 - exp(-turn_speed * delta))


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


# --- Esquiva (Dash) ----------------------------------------------------------------------------

## Dash: impulso rápido na direção do movimento (ou da frente), i-frames curtos, cooldown e rastro.
func _atualizar_dash(delta: float) -> void:
	_dash_cd_left = maxf(0.0, _dash_cd_left - delta)
	_dash_invuln_timer = maxf(0.0, _dash_invuln_timer - delta)
	if _dash_timer > 0.0:
		_dash_timer = maxf(0.0, _dash_timer - delta)
		_dash_trail_timer -= delta
		if _dash_trail_timer <= 0.0:
			_dash_trail_timer = 0.035
			_soltar_rastro_dash()
		if _dash_timer <= 0.0:
			_aplicar_overlay_dash(false)
		return
	if _controles_bloqueados() or _em_bolha or _aguardando_respawn:
		return
	if _caixa_agarrada != null or _levitando != null or _mirando_chuva or _mirando_orbe or _plunge_estado != 0:
		return
	if _dash_cd_left <= 0.0 and Input.is_action_just_pressed(_acao("dash")):
		_iniciar_dash()


func _iniciar_dash() -> void:
	var dir: Vector3 = _direcao_atual
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		dir = _direcao_frente()
	dir = dir.normalized()
	_dash_dir = dir
	_dash_timer = dash_duracao
	_dash_cd_left = dash_cooldown
	_dash_invuln_timer = maxf(dash_invencivel, dash_duracao + 0.06)
	_dash_trail_timer = 0.0
	_yaw_alvo = atan2(-dir.x, -dir.z)
	velocity = Vector3(dir.x * dash_velocidade, 0.0, dir.z * dash_velocidade)
	_squash_modelo(1.14, 0.88, 0.2)
	_aplicar_overlay_dash(true)
	_soltar_rastro_dash()
	var pai: Node = get_parent()
	if pai != null:
		VfxHelper.anel_choque(pai, Vector3(global_position.x, global_position.y + 0.06, global_position.z), Color(0.75, 0.92, 1.0), 0.25, 1.25, 0.32, true)
		VfxHelper.aura_pulso(self, Color(0.7, 0.9, 1.0), 0.95, 1.5, 0.35)
	SfxManager.tocar(&"dash")


func _soltar_rastro_dash() -> void:
	var pai: Node = get_parent()
	if pai == null:
		return
	var cor: Color = Color(0.72, 0.9, 1.0)
	if role == PlayerRole.HEAVY_MELEE:
		cor = Color(1.0, 0.82, 0.5)
	elif role == PlayerRole.RANGED_MAGE:
		cor = Color(0.74, 0.72, 1.0)
	VfxHelper.rastro_fantasma(pai, global_position, cor, 1.75)


## Tinta translúcida aditiva nas malhas durante o dash (rastro vivo); removida ao terminar.
func _aplicar_overlay_dash(ativo: bool) -> void:
	if _modelo == null:
		return
	var malhas: Array[Node] = _modelo.find_children("*", "MeshInstance3D", true, false)
	if ativo:
		if _overlay_dash == null:
			_overlay_dash = StandardMaterial3D.new()
			_overlay_dash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_overlay_dash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_overlay_dash.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			_overlay_dash.albedo_color = Color(0.65, 0.86, 1.0, 0.35)
		for no in malhas:
			(no as MeshInstance3D).material_overlay = _overlay_dash
	else:
		for no in malhas:
			if is_instance_valid(no):
				var mi := no as MeshInstance3D
				if mi != null and _overlay_dash != null and mi.material_overlay == _overlay_dash:
					mi.material_overlay = null


## Inclinação procedural do pivô (correr para frente, dash mais fundo) — não altera a cápsula.
func _atualizar_inclinacao(delta: float) -> void:
	if model_pivot == null:
		return
	var alvo: float = 0.0
	var vel_h: float = Vector2(velocity.x, velocity.z).length()
	if _dash_timer > 0.0:
		alvo = 0.34
	elif is_on_floor() and vel_h > VELOCIDADE_MINIMA_CORRIDA and _plunge_estado == 0:
		alvo = 0.14 * clampf(vel_h / maxf(move_speed, 0.1), 0.0, 1.15)
	_inclinacao = lerpf(_inclinacao, alvo, 1.0 - exp(-12.0 * delta))
	# Frente visual = -Z local: inclinar para frente é girar em X negativo no pivô.
	model_pivot.rotation.x = -_inclinacao


## Entrada bloqueada na tela de título ou durante o reveal de baú (~1,2 s) da arena.
func _controles_bloqueados() -> bool:
	if not is_inside_tree():
		return true
	var arena: Node = get_tree().get_first_node_in_group("arena")
	if arena != null:
		if arena.has_method("is_titulo_ativo") and bool(arena.call("is_titulo_ativo")):
			return true
		if arena.has_method("is_controles_travados") and bool(arena.call("is_controles_travados")):
			return true
	return false


# --- Baús interativos ([F]/[E]/[J]) --------------------------------------------------------------

## Tenta abrir o baú fechado mais próximo dentro do alcance. Retorna true se abriu.
func _tentar_abrir_bau() -> bool:
	if _em_bolha or _aguardando_respawn or _controles_bloqueados():
		return false
	if _caixa_agarrada != null or _levitando != null:
		return false
	var bau: Chest = _bau_mais_proximo()
	if bau == null or not bau.pode_interagir(self):
		return false
	return bau.abrir(self)


func _bau_mais_proximo() -> Chest:
	if not is_inside_tree():
		return null
	var melhor: Chest = null
	var melhor_dist: float = alcance_bau
	for no: Node in get_tree().get_nodes_in_group("chest"):
		var bau := no as Chest
		if bau == null or not is_instance_valid(bau) or not bau.is_inside_tree() or bau.esta_aberto():
			continue
		var dif: Vector3 = bau.global_position - global_position
		if absf(dif.y) > 2.2:
			continue
		dif.y = 0.0
		var dist: float = dif.length()
		if dist <= melhor_dist:
			melhor = bau
			melhor_dist = dist
	return melhor


# --- Coroa de Cristais (proteção da Lyra) ------------------------------------------------------

## Aura sutil mostrada enquanto o jogador está dentro do raio da Coroa de Cristais.
func _montar_aura_coroa() -> void:
	_aura_coroa = MeshInstance3D.new()
	_aura_coroa.name = "AuraCoroa"
	var esfera := SphereMesh.new()
	esfera.radius = 0.62
	esfera.height = 1.7
	esfera.radial_segments = 12
	esfera.rings = 6
	_aura_coroa_material = StandardMaterial3D.new()
	_aura_coroa_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_coroa_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura_coroa_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_aura_coroa_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_aura_coroa_material.albedo_color = Color(0.55, 0.85, 1.0, 0.14)
	_aura_coroa.mesh = esfera
	_aura_coroa.material_override = _aura_coroa_material
	_aura_coroa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_coroa.position = Vector3(0.0, 0.9, 0.0)
	add_child(_aura_coroa)
	_aura_coroa.visible = false


func _atualizar_aura(delta: float) -> void:
	if _aura_coroa == null or not _aura_coroa.visible:
		return
	_aura_coroa_tempo += delta
	if _aura_coroa_material != null:
		_aura_coroa_material.albedo_color = Color(0.55, 0.85, 1.0, 0.1 + 0.06 * sin(_aura_coroa_tempo * 5.0))


## Chamado pela CrystalCrown a cada quadro: liga/desliga a proteção e a aura.
func set_crown_protected(ativo: bool) -> void:
	if _protegido_coroa == ativo:
		return
	_protegido_coroa = ativo
	if _aura_coroa != null:
		_aura_coroa.visible = ativo
		_aura_coroa_tempo = 0.0


## Estado de proteção atual (inimigos/bosses devem respeitar: não causar dano se is_protected()).
func is_protected() -> bool:
	return _protegido_coroa


# --- Animações -------------------------------------------------------------------------------

func _play(anim: StringName) -> void:
	if _anim_player == null or _current_anim == anim or not _anim_player.has_animation(anim):
		return
	_current_anim = anim
	_anim_player.play(anim, 0.15)


func _atualizar_animacao(delta: float) -> void:
	if _anim_player == null:
		return
	if _action_anim_timer > 0.0:
		_action_anim_timer = maxf(0.0, _action_anim_timer - delta)
		if _action_anim_timer > 0.0:
			return
		_current_anim = &""  # força reavaliar a animação de locomoção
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
	if _caixa_agarrada != null:
		# Segurando a caixa o passo é lento: animação de caminhada em vez de corrida.
		if velocidade_horizontal > VELOCIDADE_MINIMA_CORRIDA:
			_play(&"Walking_A")
		else:
			_play(&"Idle_A")
	elif velocidade_horizontal > VELOCIDADE_MINIMA_CORRIDA:
		_play(&"Running_A")
	else:
		_play(&"Idle_A")


# --- Habilidades por papel -------------------------------------------------------------------

## Cooldowns e nomes para o HUD. `recusa_especial` > 0 destaca o tempo restante quando o jogador
## aperta o especial fora da janela do buffer.
func get_status_habilidade() -> Dictionary:
	var dados: Dictionary
	match role:
		PlayerRole.HEAVY_MELEE:
			dados = {"nome": "Bram", "ataque": "Golpe Pesado", "especial": "Pisada Pesada"}
		PlayerRole.RANGED_MAGE:
			dados = {"nome": "Lyra", "ataque": "Orbe Mágico", "especial": "Coroa de Cristais"}
		_:
			dados = {"nome": "Linki", "ataque": "Corte Ágil", "especial": "Chuva de Raios"}
	dados["cd_ataque"] = _attack_cd_left
	dados["cd_especial"] = _special_cd_left
	dados["recusa_especial"] = _recusa_especial_timer
	dados["buffer_especial"] = _especial_buffer_timer
	dados["cd_ataque_total"] = attack_cooldown
	dados["cd_especial_total"] = special_cooldown
	dados["cd_dash"] = _dash_cd_left
	dados["cd_dash_total"] = dash_cooldown
	if _caixa_agarrada != null:
		dados["caixa"] = "segurando"
	elif _caixa_proxima != null:
		dados["caixa"] = "perto"
	else:
		dados["caixa"] = ""
	if role == PlayerRole.RANGED_MAGE:
		if _levitando != null:
			dados["levitacao"] = "ativa"
		elif _cajado_fincado == null and _procurar_alvo_levitacao() != null:
			dados["levitacao"] = "perto"
		else:
			dados["levitacao"] = ""
	else:
		dados["levitacao"] = ""
	return dados


func _processar_habilidades(delta: float) -> void:
	_attack_cd_left = maxf(0.0, _attack_cd_left - delta)
	_special_cd_left = maxf(0.0, _special_cd_left - delta)
	_especial_buffer_timer = maxf(0.0, _especial_buffer_timer - delta)
	_recusa_especial_timer = maxf(0.0, _recusa_especial_timer - delta)
	_lado_golpe_timer = maxf(0.0, _lado_golpe_timer - delta)
	if _lado_golpe_timer <= 0.0:
		_lado_golpe = 0
	if Input.is_action_just_pressed(_acao("potion")):
		_tentar_usar_pocao()
	_atualizar_agarrao(delta)
	# Baú fechado por perto tem prioridade: [F]/[E]/[J] abre o baú em vez da ação normal.
	var abriu_bau: bool = false
	if Input.is_action_just_pressed(_acao("interact")):
		abriu_bau = _tentar_abrir_bau()
	if role == PlayerRole.RANGED_MAGE and Input.is_action_just_pressed(_acao("interact")) and not abriu_bau:
		# Dentro do Checkpoint o [J] pertence ao Descanso (a não ser que já esteja levitando algo).
		if _levitando != null or not _em_area_de_checkpoint():
			_alternar_levitacao()
	if role == PlayerRole.SOLO_RANGER:
		_atualizar_mira_chuva_solo(delta)
	elif Input.is_action_just_pressed(_acao_habilidade("special")) or _alias_solo(&"solo_special"):
		_pedir_especial()
	if role == PlayerRole.RANGED_MAGE:
		# Orbe Mágico: segurar [F]/[K] abre a mira (soltar dispara); toque rápido já usa o snap frontal.
		_atualizar_mira_orbe(delta)
	elif Input.is_action_just_pressed(_acao_habilidade("attack")) or _alias_solo(&"solo_attack"):
		if (role == PlayerRole.HEAVY_MELEE or role == PlayerRole.SOLO_RANGER) and _tentar_abrir_bau():
			pass  # [F]/[K] abre o baú em vez de atacar; no Linki, perto de caixa o mesmo toque agarra (ataque suprimido)
		elif _attack_cd_left <= 0.0:
			_executar_ataque()
	# Buffer curto: o toque feito um instante antes da recarga zerar dispara assim que ela zera.
	if _especial_buffer_timer > 0.0 and _special_cd_left <= 0.0 and _plunge_estado == 0:
		_especial_buffer_timer = 0.0
		_executar_especial()
	if role == PlayerRole.SOLO_RANGER:
		_atualizar_interacao_segurar(delta, abriu_bau)


## Pedido do especial: executa na hora se estiver pronto; se faltar pouco para a recarga zerar,
## guarda o toque por `special_buffer_time`; fora dessa janela o toque é recusado (HUD destaca o tempo).
func _pedir_especial() -> void:
	if _plunge_estado == 0 and _special_cd_left <= 0.0:
		_especial_buffer_timer = 0.0
		_executar_especial()
		return
	if _special_cd_left <= special_buffer_time:
		_especial_buffer_timer = special_buffer_time
	else:
		_recusa_especial_timer = 0.45


## Gestos procedurais dos heróis (Bram/Lyra): peso cai a zero ao terminar a fase 1.
func _montar_pose_acao() -> void:
	if _esqueleto == null:
		return
	_pose_acao = ActionPose.new()
	_pose_acao.name = "ActionPose"
	_esqueleto.add_child(_pose_acao)
	_pose_acao.peso = 0.0


func _iniciar_gesto(acao: StringName, duracao: float) -> void:
	if _pose_acao == null:
		return
	# Sempre parte de um estado limpo: qualquer gesto anterior (stomp/swing/plunge/plant) é reiniciado.
	_gesto_acao = acao
	_gesto_tempo = 0.0
	_gesto_duracao = maxf(duracao, 0.01)
	_pose_acao.active = true
	_pose_acao.acao = acao
	_pose_acao.fase = 0.0
	_pose_acao.peso = 1.0


func _atualizar_gesto(delta: float) -> void:
	if _pose_acao == null:
		return
	if _gesto_acao == &"":
		if _plunge_estado == 0:
			_pose_acao.peso = 0.0
		return
	_gesto_tempo += delta
	var f: float = clampf(_gesto_tempo / _gesto_duracao, 0.0, 1.0)
	_pose_acao.acao = _gesto_acao
	_pose_acao.fase = f
	_pose_acao.peso = 1.0
	if f >= 1.0:
		_gesto_acao = &""
		_pose_acao.peso = 0.0


func _direcao_frente() -> Vector3:
	var frente: Vector3 = -model_pivot.global_basis.z
	frente.y = 0.0
	return frente.normalized() if frente.length_squared() > 0.0001 else Vector3.FORWARD


func _executar_ataque() -> void:
	# Segurando uma caixa as mãos estão ocupadas: ataque bloqueado até soltar.
	if _caixa_agarrada != null:
		return
	# Mirando a Chuva de Raios (segurando Botão Direito/[K]): o golpe de espada fica bloqueado.
	if role == PlayerRole.SOLO_RANGER and _mirando_chuva:
		return
	# Lyra fica sem cajado durante a recarga da Coroa de Cristais: [K] bloqueado.
	if role == PlayerRole.RANGED_MAGE and _cajado_fincado != null:
		return
	# Levitando: [K] bloqueado — a levitação só solta com [J] (sem arremesso).
	if role == PlayerRole.RANGED_MAGE and _levitando != null:
		return
	# Mergulho em andamento: ignora [F] repetido até tocar o chão.
	if role == PlayerRole.HEAVY_MELEE and _plunge_estado != 0:
		return
	_attack_cd_left = attack_cooldown
	match role:
		PlayerRole.HEAVY_MELEE:
			if not is_on_floor():
				# Mergulho aéreo: antecipação com o machado acima da cabeça e queda reta.
				_iniciar_mergulho()
				return
			# Machadada no chão: Golpe 1 = direita→esquerda, Golpe 2 = esquerda→direita (volta ao 1º após 0,8 s).
			var lado: float = _proximo_lado_golpe()
			SfxManager.tocar(&"golpe", 0.0, randf_range(0.92, 1.06))
			_iniciar_gesto(&"swing" if lado > 0.0 else &"swing_b", DURACAO_GESTO_SWING)
			var frente: Vector3 = _direcao_frente()
			CombatFx.criar_antecipacao(get_parent(), global_position + Vector3(0.0, 1.1, 0.0), frente, lado)
			# Caixa generosa: 3,0 de largura, 2,4 de altura, alcance de 0,2 a 3,0 m à frente.
			var centro: Vector3 = global_position + frente * 1.6 + Vector3(0.0, 1.2, 0.0)
			_golpe_machado(centro, frente, lado)
		PlayerRole.RANGED_MAGE:
			_tocar_animacao_acao(&"Throw", 0.35)
			_squash_modelo(0.94, 1.08, 0.14)
			SfxManager.tocar(&"bola_fogo", -2.0, randf_range(0.95, 1.12))
			_disparar_projetil(projectile_speed, Color(0.55, 0.85, 1.0))
		PlayerRole.SOLO_RANGER:
			# Corte Ágil de Espada: golpes alternados (direita→esquerda / esquerda→direita) com arco luminoso.
			_executar_corte_espada()


func _executar_especial() -> void:
	if _caixa_agarrada != null:
		return
	_special_cd_left = special_cooldown
	match role:
		PlayerRole.HEAVY_MELEE:
			# Pisada Pesada: gesto procedural (joelho sobe, machado erguido ao lado, pé crava no chão).
			_iniciar_gesto(&"stomp", DURACAO_GESTO_STOMP)
			_golpe_pisada()
		PlayerRole.RANGED_MAGE:
			_cancelar_mira_orbe()
			if not is_on_floor():
				# Apertado no ar: a Coroa de Cristais é erguida assim que tocar o chão.
				_pulso_pendente = true
				_special_cd_left = 0.0
				return
			_iniciar_gesto(&"lyra_plant", DURACAO_GESTO_LYRA)
			_fincar_cajado()
		PlayerRole.SOLO_RANGER:
			# Chuva de Raios de Cristais: selo da Tríade + 3 raios em zigue-zague + estilhaços no ponto mirado.
			_executar_chuva_cristais(_ponto_chuva_mirado())


# --- Linki (Modo Solo): Corte Ágil de Espada e Chuva de Raios de Cristais ----------------------

## Corte Ágil de Espada (Clique Esq. / [J]): Golpe 1 direita→esquerda, Golpe 2 esquerda→direita.
func _executar_corte_espada() -> void:
	# Golpe 1 = direita→esquerda (solo_corte_a), Golpe 2 = esquerda→direita (solo_corte_b); após 0,8 s volta ao 1º.
	var lado: float = _proximo_lado_golpe()
	_sacar_arma()
	SfxManager.tocar(&"golpe", -2.0, randf_range(1.08, 1.22))
	_iniciar_gesto(&"solo_corte_a" if lado > 0.0 else &"solo_corte_b", DURACAO_CORTE_ESPADA)
	_virar_para_mira()
	var frente: Vector3 = _direcao_frente()
	var centro: Vector3 = global_position + frente * 1.45 + Vector3(0.0, 1.1, 0.0)
	var info: Dictionary = {
		"heavy": false, "ranged": false, "sword": true, "wave_heavy": false,
		"empurrao": true, "forca_empurrao": 4.0,
		"dano_base": 1.0, "damage_multiplier": 1.0,
		"source": self, "origem": global_position, "frente": frente,
	}
	_golpe_de_espada(centro, frente, lado, info)


## Próximo lado de golpe no chão: +1 = direita→esquerda (Golpe 1), -1 = esquerda→direita (Golpe 2).
func _proximo_lado_golpe() -> float:
	var lado: float = 1.0 if _lado_golpe == 0 else -1.0
	_lado_golpe = 1 - _lado_golpe
	_lado_golpe_timer = JANELA_ALTERNANCIA
	return lado


## Aplica o corte ~0,08 s depois (no meio do arco) numa caixa curta à frente do Linki.
func _golpe_de_espada(centro: Vector3, frente: Vector3, lado: float, info: Dictionary) -> void:
	await get_tree().create_timer(0.08).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	CombatFx.criar_arco_corte(get_parent(), global_position + Vector3(0.0, 1.05, 0.0), frente, lado, CombatFx.ESTILO_ESPADA)
	_aplicar_area(centro, frente, Vector3(2.0, 2.0, 2.0), info)
	PuzzleFx.criar_explosao(get_parent(), centro + Vector3(0.0, 0.2, 0.0), Color(0.8, 0.95, 1.0), 4, 2.6, 0.06, 0.22)


## Chuva de Raios de Cristais (segurar Botão Direito / [K] para mirar; soltar para lançar): o ponto
## já vem ajustado pela prévia do selo. Selo da Tríade, 3 raios em zigue-zague e estilhaços de
## cristal brotando do chão a cada impacto.
func _executar_chuva_cristais(centro: Vector3) -> void:
	_sacar_arma()
	var ate: Vector3 = centro - global_position
	ate.y = 0.0
	if ate.length_squared() > 0.04:
		_direcao_mira = ate.normalized()
	_iniciar_gesto(&"solo_chuva", 0.35)
	_virar_para_mira()
	SfxManager.tocar(&"raio")
	await CrystalRain.executar(get_parent(), centro)
	if not is_instance_valid(self) or not is_inside_tree():
		return
	var info: Dictionary = {
		"heavy": false, "ranged": true, "lightning": true, "wave_heavy": false,
		"empurrao": true, "forca_empurrao": 5.0,
		"dano_base": 1.5, "damage_multiplier": 1.0,
		"source": self, "origem": centro,
	}
	_aplicar_area_esfera(centro + Vector3(0.0, 1.0, 0.0), solo_rain_radius, info)
	PuzzleFx.criar_explosao(get_parent(), centro + Vector3(0.0, 0.3, 0.0), Color(0.82, 0.95, 1.0), 14, 4.0, 0.1, 0.45)
	_tremer_camera(0.14, 0.12)
	_hitstop(0.02)


## Mira da Chuva: segurar Botão Direito (cursor) ou [K] (direção do WASD) mostra a prévia do selo;
## soltar lança. Esc ou Clique Esquerdo cancelam; em recarga a prévia fica apagada e não dispara.
func _atualizar_mira_chuva_solo(delta: float) -> void:
	var botao_dir: bool = control_slot == 1 and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var k_segurando: bool = Input.is_action_pressed(_acao_habilidade("special")) or _alias_solo_pressionado(&"solo_special")
	var k_apertou: bool = Input.is_action_just_pressed(_acao_habilidade("special")) or _alias_solo(&"solo_special")
	if not _mirando_chuva:
		if _caixa_agarrada == null and _plunge_estado == 0:
			if botao_dir and not _botao_dir_antes:
				_iniciar_mira_chuva(true)
			elif k_apertou:
				_iniciar_mira_chuva(false)
	elif Input.is_action_just_pressed("ui_cancel"):
		_cancelar_mira_chuva()
	elif _mira_chuva_por_mouse:
		if not botao_dir:
			_finalizar_mira_chuva()
	elif not k_segurando:
		_finalizar_mira_chuva()
	_botao_dir_antes = botao_dir
	if _mirando_chuva:
		_atualizar_previa_chuva(delta)


func _iniciar_mira_chuva(por_mouse: bool) -> void:
	if role != PlayerRole.SOLO_RANGER or _mirando_chuva:
		return
	if _caixa_agarrada != null:
		return
	_mirando_chuva = true
	_mira_chuva_por_mouse = por_mouse
	_previa_chuva_valida = false
	_tempo_previa = 0.0
	_previa_chuva = CrystalRain.criar_previa()
	var pai: Node = get_parent()
	if pai != null:
		pai.add_child(_previa_chuva)
		_previa_chuva.visible = false


func _cancelar_mira_chuva() -> void:
	_mirando_chuva = false
	_previa_chuva_valida = false
	if _previa_chuva != null and is_instance_valid(_previa_chuva):
		_previa_chuva.queue_free()
	_previa_chuva = null


## Soltou a mira: lança no ponto marcado (gastando cooldown) ou ignora se ainda estiver em recarga.
func _finalizar_mira_chuva() -> void:
	if not _mirando_chuva:
		return
	var valida: bool = _previa_chuva_valida
	var ponto: Vector3 = _ponto_chuva_previa
	_cancelar_mira_chuva()
	if _special_cd_left > 0.0:
		_recusa_especial_timer = 0.45
		return
	if not valida:
		return
	_special_cd_left = special_cooldown
	_executar_chuva_cristais(ponto)


func _atualizar_previa_chuva(delta: float) -> void:
	if _mira_chuva_por_mouse:
		var point: Variant = _ponto_cursor_no_chao()
		if point == null:
			_previa_chuva_valida = false
		else:
			_ponto_chuva_previa = _ajustar_ponto_chuva(point as Vector3)
			_previa_chuva_valida = true
	else:
		var dir: Vector3 = _direcao_mira
		dir.y = 0.0
		if dir.length_squared() < 0.001:
			dir = _direcao_frente()
		_ponto_chuva_previa = _ajustar_ponto_chuva(global_position + dir.normalized() * solo_rain_default_distance)
		_previa_chuva_valida = true
	if not _previa_chuva_valida:
		if _previa_chuva != null and is_instance_valid(_previa_chuva):
			_previa_chuva.visible = false
		return
	# Encara o ponto marcado enquanto mira.
	var ate: Vector3 = _ponto_chuva_previa - global_position
	ate.y = 0.0
	if ate.length_squared() > 0.04:
		_direcao_mira = ate.normalized()
	if _previa_chuva == null or not is_instance_valid(_previa_chuva):
		return
	_tempo_previa += delta
	var pronta: bool = _special_cd_left <= 0.0
	_previa_chuva.visible = true
	_previa_chuva.global_position = _ponto_chuva_previa + Vector3(0.0, 0.03, 0.0)
	if pronta:
		_previa_chuva.scale = Vector3.ONE * (1.0 + 0.04 * sin(_tempo_previa * 6.0))
		CrystalRain.definir_alfa_previa(_previa_chuva, 0.78 + 0.22 * sin(_tempo_previa * 5.0))
	else:
		# Em recarga: prévia apagada (indica que ainda não pode lançar).
		_previa_chuva.scale = Vector3.ONE
		CrystalRain.definir_alfa_previa(_previa_chuva, 0.22)


## Ponto do cursor projetado no plano do chão do Linki (null se o raio não cruzar o plano).
func _ponto_cursor_no_chao() -> Variant:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return null
	var camera: Camera3D = viewport.get_camera_3d()
	if camera == null:
		return null
	var tela: Vector2 = viewport.get_mouse_position()
	var origem: Vector3 = camera.project_ray_origin(tela)
	var normal: Vector3 = camera.project_ray_normal(tela)
	if absf(normal.y) < 0.0001:
		return null
	var plano := Plane(Vector3.UP, global_position.y)
	return plano.intersects_ray(origem, normal)


## Leva o ponto bruto para o chão, limita a distância (0,8 a ~10 m) e encaixa em inimigo/RangedTarget.
func _ajustar_ponto_chuva(alvo: Vector3) -> Vector3:
	var base: Vector3 = global_position
	alvo = _chao_sob(alvo, base.y)
	var dif: Vector3 = alvo - base
	dif.y = 0.0
	var dist: float = dif.length()
	if dif.length_squared() > 0.0001 and dist > ALCANCE_CHUVA_MAX:
		alvo = _chao_sob(base + dif.normalized() * ALCANCE_CHUVA_MAX, base.y)
	elif dif.length_squared() > 0.0001 and dist < 0.8:
		alvo = _chao_sob(base + dif.normalized() * 0.8, base.y)
	var encaixe: Node3D = _alvo_encaixe_chuva(alvo)
	if encaixe != null:
		alvo = Vector3(encaixe.global_position.x, alvo.y, encaixe.global_position.z)
	return alvo


func _ponto_chuva_mirado() -> Vector3:
	# Usado fora do fluxo de mirar (ex.: [K] disparado direto): WASD/stick à frente do Linki.
	if solo_aim_with_mouse and _ponto_mira_chao_valido:
		return _ajustar_ponto_chuva(_ponto_mira_chao)
	var dir: Vector3 = _direcao_mira
	dir.y = 0.0
	if dir.length_squared() < 0.001:
		dir = _direcao_frente()
	return _ajustar_ponto_chuva(global_position + dir.normalized() * solo_rain_default_distance)


## Altura do chão sob um ponto (raycast para baixo; sem chão, mantém a altura de referência).
func _chao_sob(ponto: Vector3, altura_ref: float) -> Vector3:
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var consulta := PhysicsRayQueryParameters3D.create(
		Vector3(ponto.x, altura_ref + 3.0, ponto.z), Vector3(ponto.x, altura_ref - 4.0, ponto.z), 1)
	var acerto: Dictionary = espaco.intersect_ray(consulta)
	if acerto.is_empty():
		return Vector3(ponto.x, altura_ref, ponto.z)
	return acerto["position"] as Vector3


func _alvo_encaixe_chuva(ponto: Vector3) -> Node3D:
	var melhor: Node3D = null
	var melhor_dist: float = solo_rain_snap_radius
	for grupo: String in ["ranged_target", "enemy", "enemies"]:
		for no: Node in get_tree().get_nodes_in_group(grupo):
			var corpo := no as Node3D
			if corpo == null or not is_instance_valid(corpo):
				continue
			if grupo == "ranged_target" and bool(corpo.get("is_active")):
				continue
			var dif: Vector3 = corpo.global_position - ponto
			dif.y = 0.0
			var d: float = dif.length()
			if d < melhor_dist:
				melhor = corpo
				melhor_dist = d
	return melhor


# --- Lyra: mira do Orbe Mágico (segurar [K]) ---------------------------------------------------

func _montar_mira_orbe() -> void:
	_visual_mira_orbe = OrbAimVisual.new()
	_visual_mira_orbe.name = "MiraOrbe"
	add_child(_visual_mira_orbe)


func _pode_mirar_orbe() -> bool:
	if _caixa_agarrada != null or _cajado_fincado != null or _levitando != null:
		return false
	if _em_bolha or _aguardando_respawn:
		return false
	return true


## Segurar [K] trava automaticamente no inimigo/RangedTarget mais próximo (com leve prioridade para
## quem está à frente) e a Lyra continua andando livre; [O] troca de alvo; soltar dispara com
## teleguiamento firme. Toque rápido dispara na hora no mesmo alvo travado.
func _atualizar_mira_orbe(delta: float) -> void:
	var acao_ataque: StringName = _acao_habilidade("attack")
	if not _mirando_orbe:
		if Input.is_action_just_pressed(acao_ataque) and _attack_cd_left <= 0.0 and _pode_mirar_orbe():
			_iniciar_mira_orbe()
			if not Input.is_action_pressed(acao_ataque):
				_disparar_orbe_mirado()
		return
	if not _pode_mirar_orbe() or Input.is_action_just_pressed("ui_cancel"):
		_cancelar_mira_orbe()
		return
	if Input.is_action_just_released(acao_ataque):
		_disparar_orbe_mirado()
		return
	var o_pressionado: bool = Input.is_physical_key_pressed(KEY_O)
	if o_pressionado and not _ciclo_orbe_antes:
		_ciclar_alvo_orbe()
	_ciclo_orbe_antes = o_pressionado
	_atualizar_lock_orbe()
	_atualizar_visual_mira_orbe(delta)


func _iniciar_mira_orbe() -> void:
	_mirando_orbe = true
	_alvo_mira_orbe = null
	_ciclo_orbe_antes = Input.is_physical_key_pressed(KEY_O)
	_atualizar_lock_orbe()
	_atualizar_visual_mira_orbe(0.0)


## Fecha a mira sem gastar cooldown (Esc, dano, bolha/derrota, cajado fincado, levitação).
func _cancelar_mira_orbe() -> void:
	if not _mirando_orbe:
		return
	_mirando_orbe = false
	_alvo_mira_orbe = null
	_ciclo_orbe_antes = false
	if _visual_mira_orbe != null:
		_visual_mira_orbe.esconder()


func _disparar_orbe_mirado() -> void:
	if not _mirando_orbe:
		return
	var alvo: Node3D = _alvo_mira_orbe
	if alvo != null and (not _alvo_orbe_valido(alvo) or _distancia_horizontal(alvo.global_position, global_position) > ALCANCE_PERDA_ORBE):
		alvo = null
	var ponto: Vector3 = _ponto_mira_orbe
	_mirando_orbe = false
	_alvo_mira_orbe = null
	_ciclo_orbe_antes = false
	if _visual_mira_orbe != null:
		_visual_mira_orbe.esconder()
	_attack_cd_left = attack_cooldown
	_tocar_animacao_acao(&"Throw", 0.35)
	var ponto_voo: Vector3 = ponto + Vector3(0.0, 0.5, 0.0)
	if alvo != null:
		ponto_voo = alvo.global_position + Vector3(0.0, 0.95, 0.0)
	_disparar_projetil_para(ponto_voo, alvo)


func _disparar_projetil_para(ponto_voo: Vector3, alvo: Node3D) -> void:
	if get_parent() == null:
		return
	var origem: Vector3 = global_position + Vector3(0.0, ALTURA_ORIGEM_PROJETIL, 0.0)
	var direcao: Vector3 = ponto_voo - origem
	if direcao.length_squared() < 0.01:
		direcao = _direcao_frente()
	direcao = direcao.normalized()
	var projetil: AttackProjectile = CENA_PROJETIL.instantiate() as AttackProjectile
	get_parent().add_child(projetil)
	projetil.global_position = origem + direcao * 0.7
	projetil.configurar(direcao, projectile_speed, COR_ORBE_MAGICO, projectile_range, {
		"heavy": false, "ranged": true, "wave_heavy": false, "dano_base": 1.0, "damage_multiplier": 1.0,
		"source": self, "posicao": projetil.global_position,
	})
	if alvo != null:
		projetil.configurar_teleguiamento(alvo, TELEGUIAMENTO_ORBE, RAIO_IMPACTO_ORBE)


func _atualizar_visual_mira_orbe(delta: float) -> void:
	if _visual_mira_orbe == null:
		return
	if not _mirando_orbe:
		_visual_mira_orbe.esconder()
		return
	var origem: Vector3 = Levitation.ponta_cajado(_arma, global_position + Vector3(0.0, 1.15, 0.0))
	_visual_mira_orbe.mostrar(origem, _ponto_mira_orbe, _alvo_mira_orbe != null, delta)


## Mantém a trava no alvo vivo e dentro do alcance; se cair, re-trava no próximo válido; sem
## nenhum alvo, aponta a mira curta para a frente do olhar da Lyra.
func _atualizar_lock_orbe() -> void:
	if _alvo_mira_orbe != null:
		if not _alvo_orbe_valido(_alvo_mira_orbe) or _distancia_horizontal(_alvo_mira_orbe.global_position, global_position) > ALCANCE_PERDA_ORBE:
			_alvo_mira_orbe = null
	if _alvo_mira_orbe == null:
		_alvo_mira_orbe = _melhor_alvo_orbe(ALCANCE_MIRA_ORBE)
	if _alvo_mira_orbe != null:
		_ponto_mira_orbe = _base_alvo_orbe(_alvo_mira_orbe)
		return
	var frente: Vector3 = _direcao_frente()
	var ponto: Vector3 = _limitar_ponto_orbe(global_position + frente * DISTANCIA_PADRAO_MIRA_ORBE)
	_ponto_mira_orbe = _chao_sob(ponto, global_position.y)


## Alvo válido mais próximo dentro do alcance; quem está à frente da Lyra ganha um desconto leve.
func _melhor_alvo_orbe(alcance: float) -> Node3D:
	var frente: Vector3 = _direcao_frente()
	var melhor: Node3D = null
	var melhor_nota: float = INF
	for alvo in _alvos_orbe():
		var dif: Vector3 = alvo.global_position - global_position
		dif.y = 0.0
		var dist: float = dif.length()
		if dist > alcance or dist < 0.05:
			continue
		var nota: float = dist - BONUS_FRONTAL_ORBE * maxf(0.0, frente.dot(dif / dist))
		if nota < melhor_nota:
			melhor = alvo
			melhor_nota = nota
	return melhor


## [O] durante o hold: passa para o próximo alvo válido dentro do alcance (cicla e volta ao início).
func _ciclar_alvo_orbe() -> void:
	var candidatos: Array[Node3D] = []
	for alvo in _alvos_orbe():
		if _distancia_horizontal(alvo.global_position, global_position) <= ALCANCE_MIRA_ORBE:
			candidatos.append(alvo)
	if candidatos.is_empty():
		_alvo_mira_orbe = null
		return
	var atual: int = candidatos.find(_alvo_mira_orbe)
	_alvo_mira_orbe = candidatos[(atual + 1) % candidatos.size()]


func _distancia_horizontal(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Inimigos vivos e RangedTargets inativos (mesmos grupos usados pela Chuva de Raios do Linki).
func _alvos_orbe() -> Array[Node3D]:
	var lista: Array[Node3D] = []
	if not is_inside_tree():
		return lista
	for grupo: String in ["ranged_target", "enemy", "enemies"]:
		for no in get_tree().get_nodes_in_group(grupo):
			var corpo := no as Node3D
			if corpo == null or lista.has(corpo) or not _alvo_orbe_valido(corpo):
				continue
			lista.append(corpo)
	return lista


func _alvo_orbe_valido(alvo: Node3D) -> bool:
	if alvo == null or not is_instance_valid(alvo) or not alvo.is_inside_tree():
		return false
	if alvo.has_method("esta_morto") and bool(alvo.call("esta_morto")):
		return false
	if alvo.is_in_group("ranged_target") and bool(alvo.get("is_active")):
		return false
	return true


func _base_alvo_orbe(alvo: Node3D) -> Vector3:
	var pos: Vector3 = alvo.global_position
	var chao: Vector3 = _chao_sob(pos, pos.y)
	return Vector3(pos.x, chao.y, pos.z)


func _limitar_ponto_orbe(ponto: Vector3) -> Vector3:
	var base: Vector3 = global_position
	var dif: Vector3 = ponto - base
	dif.y = 0.0
	var dist: float = dif.length()
	if dist > ALCANCE_MIRA_ORBE:
		dif = dif / dist * ALCANCE_MIRA_ORBE
	elif dist < RAIO_MIN_MIRA_ORBE and dist > 0.0001:
		dif = dif / dist * RAIO_MIN_MIRA_ORBE
	return base + dif


# --- Bram: machadada, pisada e mergulho aéreo ------------------------------------------------

## Impacto da machadada no chão (chega ~0,12 s depois do gesto começar, no meio do corte).
func _golpe_machado(centro: Vector3, frente: Vector3, lado: float) -> void:
	await get_tree().create_timer(0.12).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	# Arco largo e pesado no momento em que a lâmina cruza a frente (espelhado pelo lado do golpe).
	var pai: Node = get_parent()
	CombatFx.criar_arco_corte(pai, global_position + Vector3(0.0, 1.15, 0.0), frente, lado, CombatFx.ESTILO_MACHADO)
	CombatFx.criar_onda_poeira(pai, global_position + frente * 1.25, 2.1)
	PuzzleFx.criar_explosao(pai, centro, Color(1.0, 0.78, 0.36), 8, 3.4, 0.1, 0.35)
	_tremer_camera(0.06, 0.1)
	var info: Dictionary = {
		"heavy": true, "ranged": false, "wave_heavy": false, "is_plunge": false,
		"damage_multiplier": 1.0, "dano_base": DANO_BASE_GOLPE,
		"source": self, "origem": global_position, "frente": frente,
	}
	_aplicar_area(centro, frente, Vector3(3.0, 2.4, 2.8), info)


## Impacto da Pisada Pesada (~0,27 s depois, quando o pé crava no chão).
func _golpe_pisada() -> void:
	await get_tree().create_timer(0.27).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	_squash_modelo(1.12, 0.86, 0.16)
	SfxManager.tocar(&"acerto_pesado", 0.0, 0.8)
	_onda_no_chao(Color(1.0, 0.82, 0.45), 3.6)
	CombatFx.criar_onda_poeira(get_parent(), global_position, 3.6)
	# Rachadura radial sob o pé direito que crava no chão (só impactos pesados do Bram).
	var pe_direito: Vector3 = global_position + model_pivot.global_basis.x.normalized() * 0.18
	GroundCracks.criar(get_parent(), pe_direito, 3.8)
	PuzzleFx.criar_explosao(get_parent(), global_position + Vector3(0.0, 0.15, 0.0), Color(0.78, 0.72, 0.6), 14, 2.0, 0.09, 0.5)
	_tremer_camera(0.25, 0.18)
	_hitstop(0.045)
	var info: Dictionary = {
		"heavy": false, "ranged": false, "wave_heavy": true,
		"damage_multiplier": 1.0, "dano_base": DANO_BASE_GOLPE,
		"source": self, "origem": global_position, "forca_empurrao": 9.0,
	}
	_aplicar_area_esfera(global_position + Vector3(0.0, ALTURA_ORIGEM_AREAS, 0.0), 3.6, info)


## Inicia o mergulho aéreo: antecipação suspensa com o machado acima da cabeça.
func _iniciar_mergulho() -> void:
	_plunge_estado = 1
	_plunge_tempo = 0.0
	_plunge_fase = 0.0
	velocity = Vector3.ZERO
	_gesto_acao = &""
	if _pose_acao != null:
		_pose_acao.acao = &"plunge"
		_pose_acao.fase = 0.0
		_pose_acao.peso = 1.0


func _atualizar_mergulho(delta: float) -> void:
	if role != PlayerRole.HEAVY_MELEE or _plunge_estado == 0:
		return
	_plunge_tempo += delta
	if _plunge_estado == 1:
		_plunge_fase = clampf(_plunge_tempo / ANTECIPACAO_MERGULHO * 0.18, 0.0, 0.18)
		_aplicar_fase_mergulho(_plunge_fase)
		if _plunge_tempo >= ANTECIPACAO_MERGULHO:
			_plunge_estado = 2
			_plunge_tempo = 0.0
			_plunge_fase = 0.18
			velocity = Vector3(0.0, -VELOCIDADE_MERGULHO, 0.0)
			_arco_mergulho(Color(1.0, 0.9, 0.6))
	elif _plunge_estado == 2:
		_plunge_fase = clampf(0.18 + _plunge_tempo / 0.16 * 0.77, 0.18, 0.95)
		_aplicar_fase_mergulho(_plunge_fase)
		if is_on_floor():
			_finalizar_mergulho()
		elif _plunge_tempo > 1.2:
			# Sem chão (ex.: caindo num vazio): cancela o mergulho sem impacto para nunca travar.
			_plunge_estado = 0
			_plunge_tempo = 0.0
			if _pose_acao != null:
				_pose_acao.peso = 0.0


func _aplicar_fase_mergulho(fase: float) -> void:
	if _pose_acao == null:
		return
	_pose_acao.acao = &"plunge"
	_pose_acao.fase = fase
	_pose_acao.peso = 1.0


## Ao tocar o chão: acerto direto da lâmina (heavy, is_plunge, dano x2) + onda radial de impacto.
func _finalizar_mergulho() -> void:
	_plunge_estado = 0
	_plunge_tempo = 0.0
	if _pose_acao != null:
		_pose_acao.fase = 1.0
		_pose_acao.peso = 0.0
	var frente: Vector3 = _direcao_frente()
	var origem: Vector3 = global_position
	# Lâmina: acerto direto sob/à frente do Bram (dano x2, is_plunge).
	var info_golpe: Dictionary = {
		"heavy": true, "ranged": false, "wave_heavy": false, "is_plunge": true,
		"damage_multiplier": 2.0, "dano_base": DANO_BASE_GOLPE,
		"source": self, "origem": origem, "forca_empurrao": 11.0,
	}
	_aplicar_area(origem + frente * 0.9 + Vector3(0.0, 1.0, 0.0), frente, Vector3(2.4, 2.2, 2.2), info_golpe)
	# Onda radial (~3,2 m): empurra caixas/inimigos, quebra blocos/caixotes encostados (sem dano direto).
	var info_onda: Dictionary = {
		"heavy": true, "ranged": false, "wave_heavy": true, "is_plunge": false,
		"damage_multiplier": 1.0, "dano_base": 0.0,
		"source": self, "origem": origem, "forca_empurrao": 11.0,
	}
	_aplicar_area_esfera(origem + Vector3(0.0, 0.8, 0.0), RAIO_ONDA_MERGULHO, info_onda)
	_squash_modelo(1.16, 0.82, 0.16)
	_onda_no_chao(Color(1.0, 0.85, 0.5), RAIO_ONDA_MERGULHO)
	CombatFx.criar_onda_poeira(get_parent(), origem, RAIO_ONDA_MERGULHO)
	# Rachadura radial no pouso, tanto acertando um alvo quanto batendo no chão vazio.
	GroundCracks.criar(get_parent(), origem + frente * 0.45, 4.8)
	PuzzleFx.criar_explosao(get_parent(), origem + Vector3(0.0, 0.15, 0.0), Color(0.8, 0.74, 0.62), 18, 2.6, 0.09, 0.55)
	_tremer_camera(0.42, 0.24)
	_hitstop(0.07)


# --- Lyra: cajado fincado no chão + Coroa de Cristais -----------------------------------------

## Finca uma instância vertical do cajado à frente, esconde o da mão e ergue a Coroa de Cristais
## (círculo rúnico + cristais orbitando + poeira mágica; protetora, sem rachar o chão).
func _fincar_cajado() -> void:
	_cancelar_mira_orbe()
	if weapon_scene == null or _arma == null:
		return
	# Fincar o cajado ocupa as mãos: o que estiver levitando é solto suavemente antes.
	_soltar_levitado()
	if _cajado_fincado != null:
		_recolher_cajado(true)
	var frente: Vector3 = _direcao_frente()
	var ponto := Vector3(global_position.x + frente.x * DISTANCIA_CAJADO, global_position.y, global_position.z + frente.z * DISTANCIA_CAJADO)
	_arma.visible = false
	_cajado_fincado = weapon_scene.instantiate() as Node3D
	get_parent().add_child(_cajado_fincado)
	_cajado_fincado.name = "CajadoFincado"
	_cajado_fincado.global_position = ponto + Vector3(0.0, ALTURA_BASE_CAJADO, 0.0)
	_cajado_fincado.rotation.y = model_pivot.rotation.y
	_cajado_timer = special_cooldown
	_coroa = CrystalCrown.new()
	_coroa.name = "CoroaDeCristais"
	_coroa.dono = self
	get_parent().add_child(_coroa)
	_coroa.global_position = ponto
	_coroa.iniciar()


func _atualizar_cajado(delta: float) -> void:
	if _cajado_fincado == null:
		return
	_cajado_timer -= delta
	if _cajado_timer <= 0.0:
		_recolher_cajado()


## Devolve o cajado: perto, Lyra o pega (PickUp + encolhe); longe (ou reset), voa de volta para a mão.
## Em ambos os casos a Coroa de Cristais é encerrada (no reset, imediatamente).
func _recolher_cajado(imediato: bool = false) -> void:
	if _cajado_fincado == null:
		return
	var cajado: Node3D = _cajado_fincado
	_cajado_fincado = null
	_cajado_timer = 0.0
	if _coroa != null and is_instance_valid(_coroa):
		_coroa.encerrar(imediato)
	_coroa = null
	if _arma != null:
		_arma.visible = true
	if not is_instance_valid(cajado):
		return
	if imediato:
		cajado.queue_free()
		return
	if cajado.global_position.distance_to(global_position) <= DISTANCIA_RETORNO_CAJADO:
		_tocar_animacao_acao(&"PickUp", 0.3)
		var t := cajado.create_tween()
		t.tween_property(cajado, "scale", Vector3.ONE * 0.05, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(cajado.queue_free)
	else:
		var inicio: Vector3 = cajado.global_position
		var t := cajado.create_tween()
		t.tween_method(func(p: float) -> void:
			if is_instance_valid(cajado) and _encaixe_mao != null:
				cajado.global_position = inicio.lerp(_encaixe_mao.global_position, p)
				cajado.scale = Vector3.ONE * lerpf(1.0, 0.4, p), 0.0, 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(cajado.queue_free)


# --- Lyra: Levitação (telecinesia estilo Magnesis) — [J] agarra/solta; Setas movem; [I]/[U] altura --

func _montar_feixe_levitacao() -> void:
	_feixe_levitacao = Levitation.criar_feixe()
	add_child(_feixe_levitacao)
	_marcador_levitacao = Levitation.criar_marcador()
	add_child(_marcador_levitacao)
	_luz_levitacao = Levitation.criar_luz()
	add_child(_luz_levitacao)


## [J]: sem nada levitando, agarra o alvo levitável mais mirado/perto e o ergue ~2,2 m do chão.
## Com algo levitando, solta reto para baixo (sem arremesso). Bloqueado com o cajado fincado.
func _alternar_levitacao() -> void:
	if _levitando != null:
		_soltar_levitado()
		return
	if _cajado_fincado != null:
		return
	_cancelar_mira_orbe()
	var alvo: Node3D = _procurar_alvo_levitacao()
	if alvo == null:
		_feedback_levitacao_recusada()
		return
	_levitacao_chao_y = _chao_sob(alvo.global_position, global_position.y).y
	_levitando = alvo
	_tempo_levitacao = 0.0
	_levitacao_centro = alvo.global_position
	_levitacao_centro.y = _levitacao_chao_y + levitation_lift_height
	if alvo.has_method("set_levitated"):
		alvo.call("set_levitated", true)


## Alvo levitável dentro do alcance: perto vale de qualquer lado; longe precisa estar à frente.
func _procurar_alvo_levitacao() -> Node3D:
	var frente: Vector3 = _direcao_frente()
	var melhor: Node3D = null
	var melhor_nota: float = INF
	for no: Node in get_tree().get_nodes_in_group("levitavel"):
		if not Levitation.pode_levitar(no):
			continue
		var corpo: Node3D = no as Node3D
		var dif: Vector3 = corpo.global_position - global_position
		var dist: float = dif.length()
		if dist > levitation_range:
			continue
		dif.y = 0.0
		var alinhado: float = frente.dot(dif.normalized()) if dif.length_squared() > 0.0001 else 0.0
		if dist > 2.6 and alinhado < 0.25:
			continue
		var nota: float = dist - alinhado * 2.0
		if nota < melhor_nota:
			melhor = corpo
			melhor_nota = nota
	return melhor


## Nenhum alvo levitável: se há um alvo com `levitavel = false` no alcance, pede o feedback de recusa.
func _feedback_levitacao_recusada() -> void:
	var frente: Vector3 = _direcao_frente()
	var melhor: Node3D = null
	var melhor_nota: float = INF
	for no: Node in get_tree().get_nodes_in_group("levitavel"):
		if not no.has_method("feedback_nao_levitavel") or Levitation.pode_levitar(no):
			continue
		var corpo: Node3D = no as Node3D
		if corpo == null:
			continue
		var dif: Vector3 = corpo.global_position - global_position
		var dist: float = dif.length()
		if dist > levitation_range:
			continue
		dif.y = 0.0
		var alinhado: float = frente.dot(dif.normalized()) if dif.length_squared() > 0.0001 else 0.0
		if dist > 2.6 and alinhado < 0.25:
			continue
		var nota: float = dist - alinhado * 2.0
		if nota < melhor_nota:
			melhor = corpo
			melhor_nota = nota
	if melhor != null:
		melhor.call("feedback_nao_levitavel")
## Setas (relativas à câmera) movem o alvo na horizontal; [I]/[U] mudam a altura. A Lyra firma os pés.
func _atualizar_levitacao(delta: float) -> void:
	if role != PlayerRole.RANGED_MAGE or _levitando == null:
		return
	if not Levitation.pode_levitar(_levitando) or _cajado_fincado != null:
		_soltar_levitado()
		return
	_tempo_levitacao += delta
	var entrada: Vector2 = Input.get_vector(_acao("left"), _acao("right"), _acao("up"), _acao("down"))
	var dir_cam: Vector3 = _direcao_relativa_camera(entrada)
	var alvo: Vector3 = _levitacao_centro + dir_cam * levitation_move_speed * delta
	var eixo_y: float = 0.0
	if Input.is_action_pressed(_acao("sobe")):
		eixo_y += 1.0
	if Input.is_action_pressed(_acao("desce")):
		eixo_y -= 1.0
	alvo.y += eixo_y * levitation_vertical_speed * delta
	# Raio máximo na horizontal em torno da Lyra (~8 m).
	var plano := Vector3(alvo.x - global_position.x, 0.0, alvo.z - global_position.z)
	if plano.length() > levitation_max_radius:
		plano = plano.normalized() * levitation_max_radius
		alvo.x = global_position.x + plano.x
		alvo.z = global_position.z + plano.z
	# Altura: entre o chão sob o alvo e ~6 m acima da Lyra.
	var chao_atual: float = _chao_sob(alvo, _levitacao_chao_y).y
	alvo.y = clampf(alvo.y, chao_atual + 0.05, global_position.y + levitation_max_height)
	_levitacao_centro = alvo
	Levitation.mover(_levitando, _levitacao_centro, delta)
	_atualizar_visuais_levitacao()


func _atualizar_visuais_levitacao() -> void:
	if _levitando == null or not is_instance_valid(_levitando):
		return
	var centro: Vector3 = Levitation.centro(_levitando)
	if _feixe_levitacao != null:
		var ponta: Vector3 = Levitation.ponta_cajado(_arma, global_position + Vector3(0.0, 1.2, 0.0))
		Levitation.posicionar_feixe(_feixe_levitacao, ponta, centro, _tempo_levitacao)
	if _marcador_levitacao != null:
		Levitation.posicionar_marcador(_marcador_levitacao, get_world_3d(), _levitando.global_position, _tempo_levitacao)
	if _luz_levitacao != null:
		_luz_levitacao.visible = true
		_luz_levitacao.global_position = centro


## Pose de firmeza: Lyra plantada com o cajado apontado para o alvo enquanto levita.
func _atualizar_pose_levitacao(delta: float) -> void:
	if _pose_acao == null or role != PlayerRole.RANGED_MAGE:
		return
	if _levitando == null:
		if _pose_levitacao > 0.0:
			_pose_levitacao = maxf(0.0, _pose_levitacao - delta * 8.0)
			if _gesto_acao == &"":
				_pose_acao.peso = _pose_levitacao
				if _pose_levitacao <= 0.0:
					_pose_acao.active = false
					_pose_acao.acao = &""
		return
	if _gesto_acao != &"":
		return
	_pose_levitacao = minf(1.0, _pose_levitacao + delta * 8.0)
	_pose_acao.active = true
	_pose_acao.acao = &"lyra_levitar"
	_pose_acao.fase = 0.0
	_pose_acao.peso = _pose_levitacao


## Solta reto para baixo (sem arremesso): o objeto cai sob gravidade real. Objetos não-jogador que
## caírem de >= levitation_impact_min_height têm a queda monitorada para o dano de impacto.
func _soltar_levitado() -> void:
	if _levitando != null and is_instance_valid(_levitando):
		var obj: Node3D = _levitando
		if obj.has_method("set_levitated"):
			obj.call("set_levitated", false)
		if not (obj is PlayerController):
			_queda_objeto = obj
			_queda_origem_y = obj.global_position.y
			_queda_ultimo_y = _queda_origem_y
			_queda_pico = 0.0
			_queda_timer = 0.0
	_levitando = null
	if _feixe_levitacao != null:
		_feixe_levitacao.visible = false
	if _marcador_levitacao != null:
		_marcador_levitacao.visible = false
	if _luz_levitacao != null:
		_luz_levitacao.visible = false


## Monitora o objeto solto: ao pousar, aplica o dano de impacto se caiu da altura mínima.
func _atualizar_queda_levitada(delta: float) -> void:
	if _queda_objeto == null:
		return
	if not is_instance_valid(_queda_objeto) or not _queda_objeto.is_inside_tree():
		_queda_objeto = null
		return
	_queda_timer += delta
	var y: float = _queda_objeto.global_position.y
	_queda_pico = maxf(_queda_pico, _queda_origem_y - y)
	# Pousou: depois de começar a cair, a altura para de mudar.
	if _queda_timer > 0.05 and absf(y - _queda_ultimo_y) < 0.004:
		var objeto: Node3D = _queda_objeto
		_queda_objeto = null
		_aplicar_impacto_queda(objeto, _queda_pico)
		return
	if _queda_timer > 4.0:
		_queda_objeto = null
		return
	_queda_ultimo_y = y


## Dano de impacto proporcional à altura da queda: atinge inimigos (take_damage/knockback) e
## DestructibleProp perto do ponto de queda (o próprio objeto que caiu é ignorado).
func _aplicar_impacto_queda(objeto: Node3D, altura: float) -> void:
	if altura < levitation_impact_min_height or not is_instance_valid(objeto):
		return
	var base: Vector3 = objeto.global_position
	# Dano proporcional à altura: 2,2 m ≈ 1,6; 6 m ≈ 3,5 (limitado a 4,0).
	var dano: float = clampf(0.5 + altura * 0.5, 1.0, 4.0)
	var info: Dictionary = {
		"heavy": false, "ranged": false, "sword": false, "wave_heavy": false, "impacto_queda": true,
		"empurrao": true, "forca_empurrao": 7.0,
		"dano_base": dano, "damage_multiplier": 1.0,
		"source": self, "origem": base, "ignorar": objeto,
	}
	_aplicar_area_esfera(base + Vector3(0.0, 0.8, 0.0), 1.8, info)
	PuzzleFx.criar_explosao(get_parent(), base + Vector3(0.0, 0.12, 0.0), Color(0.78, 0.72, 0.62), 12, 2.4, 0.09, 0.5)
	_tremer_camera(clampf(0.16 + altura * 0.04, 0.16, 0.4), 0.16)
	_hitstop(0.03)


# --- Parceiro levitado (Bram) e bloqueio de estados -------------------------------------------------

## Bram levitado pela Lyra: sem gravidade, ereto; desliza em 3D só com a velocidade definida por ela
## (Levitation.mover — inclusive a componente Y de [I]/[U], igual às caixas). Apertar Espaço solta.
func _atualizar_levitado(_delta: float) -> void:
	if Input.is_action_just_pressed(_acao("jump")):
		for no: Node in get_tree().get_nodes_in_group("players"):
			if no.has_method("soltar_se_levitando"):
				no.call("soltar_se_levitando", self)
	# Nada de zerar velocity.y aqui: a altura vem de Levitation.mover (a física dele não aplica gravidade
	# neste ramo e a velocidade é zerada em set_levitated), então [I]/[U] sobem/descem como nas caixas.
	move_and_slide()
	_play(&"Jump_Idle")
	_atualizar_sombra()


## Contrato de levitação (Bram no Co-op): pode ser erguido no chão, sem mergulho nem caixa na mão.
func can_levitate() -> bool:
	if role != PlayerRole.HEAVY_MELEE:
		return false
	if _levitado:
		return true
	return is_on_floor() and _plunge_estado == 0 and _caixa_agarrada == null


func set_levitated(ativo: bool) -> void:
	if role != PlayerRole.HEAVY_MELEE or _levitado == ativo:
		return
	_levitado = ativo
	velocity = Vector3.ZERO
	if ativo:
		_soltar_caixa()
		_plunge_estado = 0
		_plunge_tempo = 0.0
		_gesto_acao = &""
		_jump_buffer_timer = 0.0
		_especial_buffer_timer = 0.0
		if _pose_acao != null:
			_pose_acao.peso = 0.0


func soltar_se_levitando(alvo: Node3D) -> void:
	if _levitando == alvo:
		_soltar_levitado()


# --- Caixas: agarrar, empurrar e puxar (Bram [E] no Co-op; Linki [F] no Solo) -------------------

## Tecla de agarrar caixa: [E] (p1_interact) para o Bram no Co-op. No Solo é o [F] (p1_attack) que
## só agarra quando há uma caixa ao alcance — nesse toque o disparo é suprimido; o clique do mouse
## continua apenas atirando. (p1_interact segue sendo dos Totens do Linki; Bram não usa essa ação.)
func _acao_agarrao() -> StringName:
	return _acao("attack") if role == PlayerRole.SOLO_RANGER else _acao("interact")


func _atualizar_agarrao(delta: float) -> void:
	_caixa_proxima = _procurar_caixa_proxima()
	var acao: StringName = _acao_agarrao()
	if _caixa_agarrada != null:
		# Solta se: tecla solta, jogador ou caixa saíram do chão (gravidade real na caixa), ou separação grande.
		if not is_instance_valid(_caixa_agarrada) or not Input.is_action_pressed(acao) or not is_on_floor() or not _caixa_agarrada.is_on_floor():
			_soltar_caixa()
			return
		var dif: Vector3 = _caixa_agarrada.global_position - global_position
		dif.y = 0.0
		if dif.length() > _distancia_agarre + 0.6:
			_soltar_caixa()
			return
		# O movimento sincronizado (caixa + jogador) é aplicado em _mover_horizontal.
		return
	if Input.is_action_just_pressed(acao) and _caixa_proxima != null and is_on_floor():
		_agarrar_caixa(_caixa_proxima)


## PhysicsBody3D não tem has_collision_exception_with: consulta a lista de exceções.
func _tem_excecao_colisao(corpo: PhysicsBody3D) -> bool:
	return get_collision_exceptions().has(corpo)


func _raio_capsula() -> float:
	if collision_shape != null and collision_shape.shape is CapsuleShape3D:
		return (collision_shape.shape as CapsuleShape3D).radius
	return 0.33


func _agarrar_caixa(caixa: PushableBox) -> void:
	var dif: Vector3 = global_position - caixa.global_position
	dif.y = 0.0
	if dif.length_squared() < 0.0001:
		dif = _direcao_frente()
	_lado_agarre = dif.normalized()
	# Separação mínima segura (raio da cápsula + meia-face na direção agarrada + folga): o jogador
	# nunca encosta na caixa enquanto segura, então a colisão entre os dois não trava o movimento.
	var meia: float = maxf(absf(_lado_agarre.x) * caixa.tamanho.x, absf(_lado_agarre.z) * caixa.tamanho.z) * 0.5
	var minimo: float = _raio_capsula() + meia + 0.06
	_distancia_agarre = clampf(dif.length(), minimo, minimo + 0.35)
	_caixa_agarrada = caixa
	_caixa_proxima = caixa
	add_collision_exception_with(caixa)
	caixa.agarrar(self)
	# Arma vai para as costas (diagonal atrás do tronco) enquanto as duas mãos apoiam a caixa.
	if _encaixe_costas != null and _arma != null:
		_colocar_arma_nas_costas()


## Solta a caixa (também chamado pela PushableBox quando um impulso forte a arranca da mão).
func _soltar_caixa() -> void:
	if _caixa_agarrada != null and is_instance_valid(_caixa_agarrada):
		_caixa_agarrada.soltar(self)
		if _tem_excecao_colisao(_caixa_agarrada):
			remove_collision_exception_with(_caixa_agarrada)
	_caixa_agarrada = null
	if _encaixe_costas != null and _arma != null and not _arma_na_mao and role != PlayerRole.SOLO_RANGER:
		_colocar_arma_na_mao()


func soltar_caixa_por_impulso(caixa: PushableBox) -> void:
	if _caixa_agarrada == caixa:
		if is_instance_valid(caixa) and _tem_excecao_colisao(caixa):
			remove_collision_exception_with(caixa)
		_caixa_agarrada = null
		if _encaixe_costas != null and _arma != null and not _arma_na_mao and role != PlayerRole.SOLO_RANGER:
			_colocar_arma_na_mao()


## Caixa mais próxima dentro do alcance de encosto (mesmo nível e encostado em alguma face).
func _procurar_caixa_proxima() -> PushableBox:
	if role == PlayerRole.RANGED_MAGE or not is_on_floor():
		return null
	var raio: float = _raio_capsula()
	var melhor: PushableBox = null
	var melhor_dist: float = INF
	for no: Node in get_tree().get_nodes_in_group("pushable_box"):
		var caixa: PushableBox = no as PushableBox
		if caixa == null or not is_instance_valid(caixa) or caixa.esta_agarrada() or caixa.esta_levitada() or caixa == _caixa_agarrada:
			continue
		if absf(caixa.global_position.y - global_position.y) > 1.0:
			continue
		var meio: Vector3 = caixa.tamanho * 0.5
		var dx: float = maxf(absf(global_position.x - caixa.global_position.x) - meio.x, 0.0)
		var dz: float = maxf(absf(global_position.z - caixa.global_position.z) - meio.z, 0.0)
		var dist: float = Vector2(dx, dz).length()
		if dist <= raio + grab_touch_margin and dist < melhor_dist:
			melhor = caixa
			melhor_dist = dist
	return melhor


## Pose inclinada de segurar a caixa: "empurrar" (inclina para frente) ou "puxar" (inclina para trás).
func _atualizar_pose_agarrao(delta: float) -> void:
	if _pose_acao == null:
		return
	if _caixa_agarrada == null:
		if _pose_agarrao > 0.0:
			_pose_agarrao = maxf(0.0, _pose_agarrao - delta * 8.0)
			if _gesto_acao == &"":
				_pose_acao.peso = _pose_agarrao
				if _pose_agarrao <= 0.0:
					_pose_acao.active = false
					_pose_acao.acao = &""
		return
	if _gesto_acao != &"":
		return
	_pose_agarrao = minf(1.0, _pose_agarrao + delta * 8.0)
	var para_caixa: Vector3 = _caixa_agarrada.global_position - global_position
	para_caixa.y = 0.0
	var empurrando: bool = _direcao_atual.length_squared() > 0.01 and _direcao_atual.dot(para_caixa) >= 0.0
	_pose_acao.active = true
	_pose_acao.acao = &"empurrar" if empurrando else &"puxar"
	_pose_acao.fase = 0.0
	_pose_acao.peso = _pose_agarrao


# --- Linki: Totens de Solária (toque invoca; segurar [E] recolhe todos) ------------------------

func _atualizar_interacao_segurar(delta: float, bloquear_interacao: bool = false) -> void:
	if bloquear_interacao:
		if _segurando_interacao:
			_segurando_interacao = false
			_atualizar_anel_carga(0.0, false)
			_tempo_interacao = 0.0
		return
	if _em_area_de_checkpoint():
		if _segurando_interacao:
			_segurando_interacao = false
			_atualizar_anel_carga(0.0, false)
			_tempo_interacao = 0.0
		return
	var acao: StringName = _acao("interact")
	var duracao: float = maxf(echo_clear_hold_time, 0.05)
	var limite_toque: float = minf(TEMPO_TOQUE_MAX, duracao * 0.5)
	if Input.is_action_just_pressed(acao):
		_segurando_interacao = true
		_tempo_interacao = 0.0
	elif _segurando_interacao and Input.is_action_pressed(acao):
		_tempo_interacao += delta
		# O anel de carga só aparece depois de passar do tempo de toque (toque rápido não pisca anel).
		if _tempo_interacao > limite_toque:
			var progresso: float = clampf((_tempo_interacao - limite_toque) / maxf(duracao - limite_toque, 0.01), 0.0, 1.0)
			_atualizar_anel_carga(progresso, true)
			_pulsar_totens(progresso)
			if progresso >= 1.0:
				_limpar_totens()
				_segurando_interacao = false
				_tempo_interacao = 0.0
				_atualizar_anel_carga(0.0, false)
				return
	if _segurando_interacao and not Input.is_action_pressed(acao):
		var toque: bool = _tempo_interacao <= limite_toque
		_segurando_interacao = false
		_atualizar_anel_carga(0.0, false)
		_tempo_interacao = 0.0
		# Toque rápido invoca/substitui; segurar e soltar antes de completar apenas cancela (não apaga nada).
		if toque:
			_executar_interacao()


## Toque rápido em [E]: invoca um novo Totem de Solária; no limite, o mais antigo se desfaz.
func _executar_interacao() -> void:
	if role != PlayerRole.SOLO_RANGER:
		return
	_tocar_animacao_acao(&"Interact", 0.25)
	var ativos: Array[SoloEcho] = []
	for no: Node in get_tree().get_nodes_in_group("solo_echo"):
		if no is SoloEcho and not (no as SoloEcho)._recolhendo:
			ativos.append(no as SoloEcho)
	var limite: int = maxi(max_echoes, 1)
	if ativos.size() >= limite:
		ativos.sort_custom(func(a: SoloEcho, b: SoloEcho) -> bool: return a.ordem < b.ordem)
		while ativos.size() >= limite:
			var antigo: SoloEcho = ativos.pop_front()
			antigo.recolher()
	_contador_totens += 1
	var novo: SoloEcho = CENA_ECO.instantiate() as SoloEcho
	get_parent().add_child(novo)
	novo.ordem = _contador_totens
	novo.global_position = _ponto_totem_a_frente()
	novo.aparecer()


func _pulsar_totens(progresso: float) -> void:
	for no: Node in get_tree().get_nodes_in_group("solo_echo"):
		if no is SoloEcho and is_instance_valid(no):
			(no as SoloEcho).pulsar_carga(progresso)


func _limpar_totens() -> void:
	_tocar_animacao_acao(&"Interact", 0.25)
	for no: Node in get_tree().get_nodes_in_group("solo_echo"):
		if no is SoloEcho and is_instance_valid(no):
			(no as SoloEcho).recolher()


## Ponto de chão firme à frente do Linki para o Totem: raycast para baixo; se não houver chão ou
## se o totem ficar encostado numa parede, recua em direção ao Linki.
func _ponto_totem_a_frente() -> Vector3:
	var frente: Vector3 = _direcao_disparo()
	frente.y = 0.0
	if frente.length_squared() < 0.001:
		frente = Vector3.FORWARD
	frente = frente.normalized()
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for recuo: float in [0.0, 0.6, 0.9]:
		var alvo: Vector3 = global_position + frente * (DISTANCIA_ECO_FRENTE - recuo)
		var origem := Vector3(alvo.x, global_position.y + 1.2, alvo.z)
		var consulta := PhysicsRayQueryParameters3D.create(origem, origem + Vector3(0.0, -4.0, 0.0), 1)
		var acerto: Dictionary = espaco.intersect_ray(consulta)
		if acerto.is_empty():
			continue
		var ponto: Vector3 = acerto["position"]
		var forma := SphereShape3D.new()
		forma.radius = 0.34
		var teste := PhysicsShapeQueryParameters3D.new()
		teste.shape = forma
		teste.transform = Transform3D(Basis.IDENTITY, ponto + Vector3(0.0, 0.65, 0.0))
		teste.collision_mask = 1
		if espaco.intersect_shape(teste, 1).is_empty():
			return ponto
	# Sem chão firme em nenhum ponto à frente: o totem nasce aos pés do Linki (nunca flutua nem cai do mapa).
	return global_position


func _montar_anel_carga() -> void:
	_anel_carga = MeshInstance3D.new()
	_anel_carga.name = "AnelCarga"
	_anel_carga.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(0.65, 0.92, 1.0, 0.85)
	_anel_carga.material_override = material
	add_child(_anel_carga)
	_anel_carga.top_level = true
	_anel_carga.visible = false


func _atualizar_anel_carga(progresso: float, visivel: bool) -> void:
	if _anel_carga == null:
		return
	_anel_carga.visible = visivel
	if not visivel:
		return
	_anel_carga.global_transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0.0, 0.06, 0.0))
	var malha := ImmediateMesh.new()
	malha.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var segmentos: int = 40
	var interno: float = 0.55
	var externo: float = 0.66
	var arco: float = TAU * maxf(progresso, 0.002)
	for i: int in range(segmentos + 1):
		var a: float = -PI * 0.5 + arco * float(i) / float(segmentos)
		malha.surface_add_vertex(Vector3(cos(a) * interno, 0.0, sin(a) * interno))
		malha.surface_add_vertex(Vector3(cos(a) * externo, 0.0, sin(a) * externo))
	malha.surface_end()
	_anel_carga.mesh = malha


func _disparar_projetil(velocidade: float, cor: Color) -> void:
	var frente: Vector3 = _direcao_frente()
	var projetil: AttackProjectile = CENA_PROJETIL.instantiate() as AttackProjectile
	get_parent().add_child(projetil)
	projetil.global_position = global_position + Vector3(0.0, ALTURA_ORIGEM_PROJETIL, 0.0) + frente * 0.7
	projetil.configurar(frente, velocidade, cor, projectile_range, {"heavy": false, "ranged": true, "wave_heavy": false, "source": self, "posicao": projetil.global_position})


## Área em caixa à frente/centro; entrega o golpe em corpos (e áreas) que aceitam apply_hit.
func _aplicar_area(centro: Vector3, frente: Vector3, tamanho: Vector3, info: Dictionary) -> void:
	var area := Area3D.new()
	area.collision_layer = CAMADA_PLAYER_ATTACKS
	area.collision_mask = MASCARA_ATAQUE
	area.monitorable = false
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = tamanho
	forma.shape = caixa
	area.add_child(forma)
	get_parent().add_child(area)
	if frente.length_squared() > 0.0001:
		area.global_transform = Transform3D(Basis.looking_at(frente, Vector3.UP), centro)
	else:
		area.global_position = centro
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(area):
		return
	_golpear_sobrepostos(area, info)
	_reviver_bolhas_caixa(centro, frente, tamanho)
	area.queue_free()


func _aplicar_area_esfera(centro: Vector3, raio: float, info: Dictionary) -> void:
	var area := Area3D.new()
	area.collision_layer = CAMADA_PLAYER_ATTACKS
	area.collision_mask = MASCARA_ATAQUE
	area.monitorable = false
	var forma := CollisionShape3D.new()
	var esfera := SphereShape3D.new()
	esfera.radius = raio
	forma.shape = esfera
	area.add_child(forma)
	get_parent().add_child(area)
	area.global_position = centro
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(area):
		return
	_golpear_sobrepostos(area, info)
	_reviver_bolhas_esfera(centro, raio)
	area.queue_free()


func _golpear_sobrepostos(area: Area3D, info: Dictionary) -> void:
	var alvos: Array[Node] = []
	for corpo in area.get_overlapping_bodies():
		alvos.append(corpo)
	for outra_area in area.get_overlapping_areas():
		alvos.append(outra_area)
	var origem: Vector3 = info.get("origem", global_position) as Vector3
	var forca: float = float(info.get("forca_empurrao", 6.0))
	var dano: float = float(info.get("dano_base", DANO_BASE_GOLPE)) * float(info.get("damage_multiplier", 1.0)) * GameState.get_multiplicador_dano()
	var ignorar: Variant = info.get("ignorar", null)
	var estilo: StringName = &""
	if bool(info.get("sword", false)):
		estilo = CombatFx.ESTILO_ESPADA
	elif bool(info.get("heavy", false)) or bool(info.get("wave_heavy", false)):
		estilo = CombatFx.ESTILO_MACHADO
	var frente_ataque: Vector3 = info.get("frente", Vector3.ZERO) as Vector3
	var pai: Node = get_parent()
	var acertou: bool = false
	var mais_pesado: bool = false
	for alvo in alvos:
		if alvo == self or (ignorar != null and alvo == ignorar):
			continue
		var alvo_3d := alvo as Node3D
		# Contrato dos puzzles (blocos, caixas, botões, alvos).
		var atingiu: bool = false
		if alvo.has_method("apply_hit"):
			alvo.apply_hit(info)
			atingiu = true
		# Contrato de combate (inimigos/bosses): take_damage(amount, info) e apply_knockback(origin, force).
		if dano > 0.0 and alvo.has_method("take_damage"):
			alvo.take_damage(dano, info)
			atingiu = true
			if alvo.has_method("get_max_hp"):
				mais_pesado = true
		if alvo.has_method("apply_knockback") and (info.get("empurrao", false) or info.get("wave_heavy", false)):
			alvo.apply_knockback(origem, forca)
		if not atingiu or estilo == &"" or alvo_3d == null:
			continue
		acertou = true
		var ponto: Vector3 = alvo_3d.global_position + Vector3(0.0, 0.9, 0.0)
		var direcao: Vector3 = alvo_3d.global_position - origem
		direcao.y = 0.0
		if direcao.length_squared() > 0.0001:
			direcao = direcao.normalized()
			ponto -= direcao * 0.25
		elif frente_ataque.length_squared() > 0.0001:
			direcao = frente_ataque
		else:
			direcao = _direcao_frente()
		CombatFx.criar_impacto(pai, ponto, direcao, estilo)
		if estilo == CombatFx.ESTILO_MACHADO:
			CombatFx.flash_alvo(alvo, Color(1.0, 0.82, 0.48, 0.8), 0.12)
		else:
			CombatFx.flash_alvo(alvo, Color(0.82, 0.96, 1.0, 0.75), 0.09)
	if not acertou or estilo == &"":
		return
	# Som do acerto: pesado (machado/pisada/raio) ou leve (espada/orbe).
	if estilo == CombatFx.ESTILO_MACHADO or bool(info.get("lightning", false)):
		SfxManager.tocar(&"acerto_pesado", 0.0, randf_range(0.94, 1.06))
	else:
		SfxManager.tocar(&"acerto_leve", -1.0, randf_range(0.95, 1.08))
	# Micro-pausa e tremor proporcionais ao peso da arma; o hitstop só dispara no acerto real.
	var mergulho: bool = bool(info.get("is_plunge", false))
	if estilo == CombatFx.ESTILO_MACHADO:
		_tremer_camera(0.3 if mergulho else 0.2, 0.16)
		_hitstop(0.07 if mergulho else 0.055)
	elif mais_pesado:
		_tremer_camera(0.15, 0.12)
		_hitstop(0.045)
	else:
		_tremer_camera(0.09, 0.1)
		_hitstop(0.03)


func _tocar_animacao_acao(anim: StringName, duracao: float) -> void:
	_action_anim_timer = duracao
	if _anim_player == null or not _anim_player.has_animation(anim):
		return
	_current_anim = anim
	_anim_player.play(anim, 0.06)


func _hitstop(duracao: float) -> void:
	CombatFx.hitstop(get_tree(), duracao)


func _tremer_camera(intensidade: float, duracao: float) -> void:
	CombatFx.tremer_camera(self, intensidade, duracao)


## Squash rápido no ModelPivot (peso do impacto) que volta ao normal com um leve overshoot.
func _squash_modelo(escala_xz: float, escala_y: float, duracao: float) -> void:
	if model_pivot == null:
		return
	model_pivot.scale = Vector3(escala_xz, escala_y, escala_xz)
	var tween := create_tween()
	tween.tween_property(model_pivot, "scale", Vector3.ONE, duracao).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Onda circular rente ao chão (anel aditivo que cresce e some).
func _onda_no_chao(cor: Color, raio: float) -> void:
	var pai: Node = get_parent()
	if pai == null:
		return
	# Anel texturizado (textura de anel macio) em vez do antigo toro sólido.
	VfxHelper.anel_choque(pai, Vector3(global_position.x, global_position.y + 0.07, global_position.z), cor, 0.4, raio, 0.42, true)


## Arco luminoso vertical do mergulho aéreo: faixa que desce à frente do Bram e some.
func _arco_mergulho(cor: Color) -> void:
	var pai: Node = get_parent()
	if pai == null:
		return
	var frente: Vector3 = _direcao_frente()
	var malha := ImmediateMesh.new()
	malha.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var segmentos: int = 8
	for i: int in range(segmentos + 1):
		var t: float = float(i) / float(segmentos)
		var y: float = lerpf(2.9, 0.15, t)
		var largura: float = lerpf(0.32, 0.9, t)
		var z: float = lerpf(0.55, 1.15, t)
		malha.surface_add_vertex(frente * (z - largura) + Vector3(0.0, y, 0.0))
		malha.surface_add_vertex(frente * (z + largura) + Vector3(0.0, y, 0.0))
	malha.surface_end()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(cor.r, cor.g, cor.b, 0.8)
	var arco := MeshInstance3D.new()
	arco.name = "ArcoMergulho"
	arco.mesh = malha
	arco.material_override = material
	arco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Filho do próprio Bram: o arco desce junto com o corpo/machado durante a queda.
	add_child(arco)
	arco.transform = Transform3D.IDENTITY
	arco.scale = Vector3(0.6, 1.0, 0.6)
	var tween := arco.create_tween().set_parallel(true)
	tween.tween_property(arco, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.28).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(arco.queue_free)


# --- Vida, dano, Bolha (Co-op) e derrota (Solo) -------------------------------------------------

func get_hp() -> int:
	return hp


func get_max_hp() -> int:
	return max_hp


## Aplica o bônus permanente de corações dos Estilhaços (max_hp = base + bonus). `curar_coracoes`
## recupera os corações recém-ganhos; chamado por GameState ao iniciar a fase e ao ganhar +1 máx.
func aplicar_bonus_coracoes(bonus: int, curar_coracoes: int = 0) -> void:
	if _max_hp_base <= 0:
		_max_hp_base = max_hp
	max_hp = maxi(1, _max_hp_base + maxi(bonus, 0))
	if not _hp_inicializado:
		return
	hp = clampi(hp + maxi(curar_coracoes, 0), 0, max_hp)
	vida_alterada.emit(hp, max_hp)


## Poção de Cura rápida ([Q] P1 / [P] P2): consome 1 poção compartilhada e cura o jogador vivo
## mais ferido do time. Bloqueia se todos estiverem cheios ou se não houver poções.
func _tentar_usar_pocao() -> void:
	if _em_bolha or _aguardando_respawn or not is_inside_tree():
		return
	var alvo: PlayerController = null
	var maior_falta: int = 0
	for no: Node in get_tree().get_nodes_in_group("players"):
		var jogador := no as PlayerController
		if jogador == null or not is_instance_valid(jogador) or not jogador.is_inside_tree():
			continue
		if jogador.esta_em_bolha() or jogador.get_hp() <= 0:
			continue
		var falta: int = jogador.get_max_hp() - jogador.get_hp()
		if falta > maior_falta:
			maior_falta = falta
			alvo = jogador
	if alvo == null:
		return
	if not GameState.usar_pocao():
		return
	alvo.heal(GameState.POCAO_CURA_CORACOES)
	_fx_pocao(alvo)


## Poção de Cura: anel esmeralda-dourado expandindo no chão + espiral de fagulhas redondas subindo
## + aura macia no personagem curado (o antigo "quadrado verde" virou festa de luz).
func _fx_pocao(alvo: PlayerController) -> void:
	SfxManager.tocar(&"pocao")
	CombatFx.flash_alvo(alvo, Color(0.55, 1.0, 0.72, 0.55), 0.2)
	var pai: Node = get_parent()
	if pai == null:
		return
	var base: Vector3 = alvo.global_position
	VfxHelper.anel_choque(pai, base + Vector3(0.0, 0.06, 0.0), Color(0.24, 0.95, 0.58), 0.35, 2.7, 0.55, true)
	VfxHelper.anel_choque(pai, base + Vector3(0.0, 0.09, 0.0), Color(1.0, 0.84, 0.38), 0.18, 1.9, 0.42, true)
	VfxHelper.fagulhas_espiral(pai, base + Vector3(0.0, 0.15, 0.0), Color(0.55, 1.0, 0.72), 22, 0.55, 2.2, 0.85, 5.5)
	VfxHelper.fagulhas_espiral(pai, base + Vector3(0.0, 0.15, 0.0), Color(1.0, 0.86, 0.45), 10, 0.42, 1.9, 0.7, 4.0)
	VfxHelper.flash_luz(pai, base + Vector3(0.0, 1.0, 0.0), Color(0.55, 1.0, 0.72), 2.6, 3.2, 0.35)
	VfxHelper.aura_pulso(alvo, Color(0.5, 1.0, 0.68), 0.95, 2.0, 0.55)


func esta_em_bolha() -> bool:
	return _em_bolha


func esta_invencivel() -> bool:
	return _invuln_timer > 0.0


## Dano padrão (inimigos/perigos). Retorna true se a vida chegou a 0.
func take_damage(amount: int = 1, info: Dictionary = {}) -> bool:
	if amount <= 0 or _em_bolha or _aguardando_respawn:
		return false
	if _invuln_timer > 0.0 and not bool(info.get("ignora_invencibilidade", false)):
		return false
	# Esquiva (Dash): i-frames curtos durante o impulso.
	if _dash_invuln_timer > 0.0 and not bool(info.get("ignora_invencibilidade", false)):
		return false
	_cancelar_mira_orbe()
	hp = clampi(hp - amount, 0, max_hp)
	vida_alterada.emit(hp, max_hp)
	_invuln_timer = invulnerability_time
	_tempo_piscar = 0.0
	if not bool(info.get("sem_knockback", false)):
		_aplicar_knockback_dano(info)
	if not bool(info.get("sem_shake", false)):
		_tremer_camera(0.22, 0.12)
	CombatFx.flash_alvo(self, Color(1.0, 1.0, 1.0, 0.92), 0.08)
	PuzzleFx.criar_explosao(get_parent(), global_position + Vector3(0.0, 0.9, 0.0), Color(1.0, 0.45, 0.4), 8, 2.4, 0.07, 0.3)
	VfxHelper.flash_brilho(get_parent(), global_position + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.5, 0.42), 1.15, 0.16)
	SfxManager.tocar(&"dano")
	# Número vermelho de dano recebido acima da cabeça.
	var pai_num: Node = get_parent()
	if pai_num != null:
		VfxHelper.numero(pai_num, global_position + Vector3(0.0, 2.05, 0.0), "-%d" % amount, Color(1.0, 0.3, 0.28), 1.15)
	if hp <= 0:
		_ao_zerar_vida()
		return true
	_squash_modelo(1.12, 0.88, 0.16)
	return false


func heal(amount: int) -> void:
	if amount <= 0 or _em_bolha or _aguardando_respawn:
		return
	hp = clampi(hp + amount, 0, max_hp)
	vida_alterada.emit(hp, max_hp)
	# "+N" verde flutuante, fagulhas e pulso suave no corpo.
	var pai: Node = get_parent()
	if pai != null:
		VfxHelper.numero(pai, global_position + Vector3(0.0, 2.05, 0.0), "+%d" % amount, Color(0.45, 1.0, 0.55), 1.1)
		VfxHelper.fagulhas_espiral(pai, global_position + Vector3(0.0, 0.2, 0.0), Color(0.5, 1.0, 0.7), 8, 0.4, 1.6, 0.6, 4.0)
	_squash_modelo(0.9, 1.12, 0.22)


## Cura até a vida máxima; retorna true se havia o que curar (feedback do Checkpoint).
func heal_max() -> bool:
	if hp >= max_hp or _em_bolha or _aguardando_respawn:
		return false
	heal(max_hp - hp)
	return true


func _aplicar_knockback_dano(info: Dictionary) -> void:
	var dir: Vector3 = Vector3.ZERO
	if info.has("origem"):
		dir = global_position - (info["origem"] as Vector3)
	elif info.has("direcao"):
		dir = info["direcao"] as Vector3
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	var forca: float = float(info.get("forca_empurrao", damage_knockback))
	velocity.x += dir.normalized().x * forca
	velocity.z += dir.normalized().z * forca


## Chamado pela KillZone (e pela rede de segurança de queda): tira `dano` corações e então respawna
## limpo no Checkpoint (HP > 0), entra em Bolha (Co-op) ou inicia a derrota com respawn cheio (Solo).
func cair_no_vazio(dano: int = 1) -> void:
	if _em_bolha or _aguardando_respawn:
		return
	CombatFx.cancelar_hitstop()
	var info: Dictionary = {
		"queda": true, "sem_knockback": true, "sem_shake": true, "ignora_invencibilidade": true,
	}
	var zerou: bool = take_damage(dano, info)
	if not zerou:
		voltar_ao_checkpoint()


func _ao_zerar_vida() -> void:
	hp = 0
	if _em_modo_solo():
		_iniciar_derrota_solo()
	else:
		_entrar_em_bolha()


## Respawn completo no último Checkpoint com vida cheia (depois da derrota no Solo ou dos dois em bolha).
func reiniciar_no_checkpoint() -> void:
	if not is_inside_tree():
		return
	_em_bolha = false
	_cobrir_com_bolha(false)
	_aguardando_respawn = false
	hp = max_hp
	vida_alterada.emit(hp, max_hp)
	_invuln_timer = INVENCIVEL_REVIVER
	_tempo_piscar = 0.0
	global_position = _ponto_respawn + Vector3(0.0, 0.05, 0.0)
	velocity = Vector3.ZERO
	_tempo_desde_respawn = 0.0
	_resetar_estado_apos_queda()
	_squash_modelo(0.86, 1.16, 0.2)
	_current_anim = &""
	_play(&"Idle_A")
	if role == PlayerRole.SOLO_RANGER:
		_empunhada = false
		_colocar_arma_nas_costas()
	elif _encaixe_costas != null and _arma != null and not _arma_na_mao:
		_colocar_arma_na_mao()
	PuzzleFx.criar_explosao(get_parent(), global_position + Vector3(0.0, 0.6, 0.0), Color(0.75, 0.95, 1.0), 8, 2.2, 0.06, 0.4)


## Tempo (s) desde o último respawn — o Checkpoint não cura no instante em que o jogador reaparece nele.
func tempo_desde_respawn() -> float:
	return _tempo_desde_respawn


## Limpa gestos/timers de combate (usado ao entrar em bolha ou na derrota no Solo).
func _limpar_estados_de_combate() -> void:
	_plunge_estado = 0
	_plunge_tempo = 0.0
	_gesto_acao = &""
	if _pose_acao != null:
		_pose_acao.peso = 0.0
	_pulso_pendente = false
	_especial_buffer_timer = 0.0
	_cancelar_mira_orbe()
	_pose_agarrao = 0.0
	_segurando_interacao = false
	_tempo_interacao = 0.0
	_atualizar_anel_carga(0.0, false)
	# Derrota/queda nunca pode deixar o time_scale congelado pelo hitstop.
	CombatFx.cancelar_hitstop()
	_jumping = false
	_air_time = 0.0
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_land_timer = 0.0
	_lado_golpe = 0
	_lado_golpe_timer = 0.0
	_dash_timer = 0.0
	_dash_cd_left = 0.0
	_dash_invuln_timer = 0.0
	_aplicar_overlay_dash(false)


func _iniciar_derrota_solo() -> void:
	# Solo chegou a 0 HP: congela entradas e pede à arena a tela de Fim de Jogo.
	_limpar_estados_de_combate()
	_soltar_caixa()
	_cancelar_mira_chuva()
	_recolher_cajado(true)
	_soltar_levitado()
	velocity = Vector3.ZERO
	_aguardando_respawn = true
	_squash_modelo(1.25, 0.65, 0.3)
	_tremer_camera(0.3, 0.2)
	PuzzleFx.criar_explosao(get_parent(), global_position + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.86, 0.5), 14, 3.2, 0.08, 0.4)
	var arena: Node = get_parent()
	if arena != null and arena.has_method("mostrar_game_over"):
		arena.call_deferred("mostrar_game_over")


# --- Bolha (Co-op) ------------------------------------------------------------------------------

func _entrar_em_bolha() -> void:
	if _em_bolha:
		return
	_limpar_estados_de_combate()
	_soltar_caixa()
	_cancelar_mira_chuva()
	_soltar_levitado()
	_recolher_cajado(true)
	_em_bolha = true
	_bolha_tempo = 0.0
	_invuln_timer = 0.0
	velocity = Vector3.ZERO
	_cobrir_com_bolha(true)
	_squash_modelo(1.2, 0.7, 0.25)
	_tremer_camera(0.2, 0.12)
	PuzzleFx.criar_explosao(get_parent(), global_position + Vector3(0.0, 0.8, 0.0), Color(0.6, 0.9, 1.0), 12, 2.8, 0.07, 0.4)
	entrou_em_bolha.emit(self)
	var arena: Node = get_parent()
	if arena != null and arena.has_method("verificar_derrota_coop"):
		arena.call_deferred("verificar_derrota_coop")


## Revive quem está em bolha com `quantidade` corações (padrão: revive_hp) e invencibilidade curta.
func reviver(quantidade: int = -1) -> void:
	if not _em_bolha:
		return
	var nova_vida: int = revive_hp if quantidade < 0 else quantidade
	_em_bolha = false
	_cobrir_com_bolha(false)
	hp = clampi(nova_vida, 1, max_hp)
	vida_alterada.emit(hp, max_hp)
	_invuln_timer = INVENCIVEL_REVIVER
	_tempo_piscar = 0.0
	velocity = Vector3.ZERO
	_current_anim = &""
	_play(&"Idle_A")
	_squash_modelo(1.2, 0.8, 0.22)
	PuzzleFx.criar_explosao(get_parent(), global_position + Vector3(0.0, 0.8, 0.0), Color(0.6, 0.95, 1.0), 12, 2.8, 0.07, 0.4)
	revivido.emit(self)


func _atualizar_bolha(delta: float) -> void:
	_bolha_tempo += delta
	velocity = Vector3.ZERO
	if _sombra != null:
		_sombra.visible = false
	if _indicador_mira != null:
		_indicador_mira.visible = false
	if _aura_coroa != null:
		_aura_coroa.visible = false
	var parceiro: PlayerController = _parceiro_vivo()
	var movendo: bool = false
	if parceiro != null:
		var dif: Vector3 = parceiro.global_position - global_position
		var dist_h: float = Vector2(dif.x, dif.z).length()
		# Encostou no parceiro vivo: revive.
		if dist_h <= BOLHA_RAIO_ENCOSTA and absf(dif.y) < 2.0:
			reviver()
			return
		# Desliza devagar na direção do parceiro, flutuando na altura do peito dele.
		var passo: float = bubble_speed * delta
		var plano := Vector3(dif.x, 0.0, dif.z)
		if plano.length_squared() > 0.0001:
			var dir: Vector3 = plano.normalized()
			global_position += dir * minf(passo, dist_h)
			_fantasma_yaw = lerp_angle(_fantasma_yaw, atan2(dir.x, dir.z), 1.0 - exp(-7.0 * delta))
			movendo = true
		global_position.y = move_toward(global_position.y, parceiro.global_position.y + 0.55, passo * 0.6)
	if _bolha == null:
		return
	# Flutuação suave + leve inclinação para frente enquanto desliza até o parceiro.
	_bolha.visible = true
	var alvo_inclinacao: float = 0.22 if movendo else 0.0
	_fantasma_inclinacao = lerpf(_fantasma_inclinacao, alvo_inclinacao, 1.0 - exp(-6.0 * delta))
	_bolha.position = Vector3(0.0, BOLHA_ALTURA + 0.08 * sin(_bolha_tempo * 2.6), 0.0)
	_bolha.rotation = Vector3(
		_fantasma_inclinacao + 0.025 * sin(_bolha_tempo * 3.0),
		_fantasma_yaw,
		0.05 * sin(_bolha_tempo * 2.1))
	if _bolha_material != null:
		var cor: Color = _bolha_material.albedo_color
		_bolha_material.albedo_color = Color(cor.r, cor.g, cor.b, 0.78 + 0.06 * sin(_bolha_tempo * 3.4))


func _parceiro_vivo() -> PlayerController:
	if not is_inside_tree():
		return null
	for no in get_tree().get_nodes_in_group("players"):
		var outro := no as PlayerController
		if outro == null or outro == self or not is_instance_valid(outro) or not outro.is_inside_tree():
			continue
		if not outro.esta_em_bolha():
			return outro
	return null


func _cobrir_com_bolha(ativo: bool) -> void:
	if ativo:
		if _bolha == null:
			_montar_fantasma()
		if _bolha != null:
			_bolha.visible = true
		_fantasma_inclinacao = 0.0
		if model_pivot != null:
			model_pivot.visible = false
		set_deferred("collision_layer", 0)
		set_deferred("collision_mask", 0)
		if _sombra != null:
			_sombra.visible = false
		if _indicador_mira != null:
			_indicador_mira.visible = false
		if _aura_coroa != null:
			_aura_coroa.visible = false
	else:
		if _bolha != null:
			_bolha.visible = false
		set_deferred("collision_layer", _camada_original)
		set_deferred("collision_mask", _mascara_original)
		if model_pivot != null:
			model_pivot.visible = true


## Fantasma/Espírito do Co-op: Bram em âmbar/branco-dourado, Lyra em violeta/ciano.
func _cores_fantasma() -> Array:
	if role == PlayerRole.RANGED_MAGE:
		return [Color(0.70, 0.60, 1.0, 0.80), Color(0.55, 0.86, 1.0, 1.0)]
	return [Color(1.0, 0.80, 0.46, 0.80), Color(1.0, 0.88, 0.55, 1.0)]


func _montar_fantasma() -> void:
	_bolha = Node3D.new()
	_bolha.name = "Fantasma"
	_bolha.visible = false
	add_child(_bolha)
	var cores: Array = _cores_fantasma()
	var cor_corpo: Color = cores[0] as Color
	var cor_aura: Color = cores[1] as Color
	# Corpo: capuz arredondado no topo afunilando para uma cauda ondulada com pontas.
	var corpo := MeshInstance3D.new()
	corpo.name = "Corpo"
	corpo.mesh = _construir_malha_fantasma()
	_bolha_material = StandardMaterial3D.new()
	_bolha_material.albedo_color = cor_corpo
	_bolha_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bolha_material.roughness = 0.22
	_bolha_material.metallic_specular = 0.7
	_bolha_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bolha_material.emission_enabled = true
	_bolha_material.emission = Color(cor_aura.r, cor_aura.g, cor_aura.b)
	_bolha_material.emission_energy_multiplier = 0.45
	_bolha_material.rim_enabled = true
	_bolha_material.rim = 0.85
	_bolha_material.rim_tint = 0.55
	corpo.material_override = _bolha_material
	corpo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolha.add_child(corpo)
	# Olhinhos escuros fofos com ponto de brilho (à frente, +Z local).
	var mat_olho := StandardMaterial3D.new()
	mat_olho.albedo_color = Color(0.07, 0.08, 0.14, 1.0)
	mat_olho.roughness = 0.15
	mat_olho.emission_enabled = true
	mat_olho.emission = Color(0.25, 0.35, 0.55)
	mat_olho.emission_energy_multiplier = 0.3
	var malha_olho := SphereMesh.new()
	malha_olho.radius = 0.065
	malha_olho.height = 0.13
	malha_olho.radial_segments = 12
	malha_olho.rings = 6
	var mat_brilho := StandardMaterial3D.new()
	mat_brilho.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_brilho.albedo_color = Color(1.0, 1.0, 1.0, 0.95)
	var malha_brilho := SphereMesh.new()
	malha_brilho.radius = 0.022
	malha_brilho.height = 0.044
	malha_brilho.radial_segments = 8
	malha_brilho.rings = 4
	for lado: float in [-1.0, 1.0]:
		var olho := MeshInstance3D.new()
		olho.name = "OlhoE" if lado < 0.0 else "OlhoD"
		olho.mesh = malha_olho
		olho.material_override = mat_olho
		olho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		olho.scale = Vector3(1.0, 1.25, 0.7)
		olho.position = Vector3(0.16 * lado, 0.22, 0.38)
		olho.rotation.y = 0.35 * lado
		_bolha.add_child(olho)
		var brilho := MeshInstance3D.new()
		brilho.name = "BrilhoOlho"
		brilho.mesh = malha_brilho
		brilho.material_override = mat_brilho
		brilho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		brilho.position = Vector3(0.025 * lado, 0.05, 0.058)
		olho.add_child(brilho)
	# Halo/aura colorida suave ao redor (aditivo) para diferenciar quem caiu.
	var aura := MeshInstance3D.new()
	aura.name = "Aura"
	var esfera_aura := SphereMesh.new()
	esfera_aura.radius = 0.72
	esfera_aura.height = 1.44
	esfera_aura.radial_segments = 18
	esfera_aura.rings = 9
	var mat_aura := StandardMaterial3D.new()
	mat_aura.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_aura.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_aura.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_aura.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_aura.albedo_color = Color(cor_aura.r, cor_aura.g, cor_aura.b, 0.12)
	aura.mesh = esfera_aura
	aura.material_override = mat_aura
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aura.position = Vector3(0.0, 0.02, 0.0)
	_bolha.add_child(aura)
	var luz := OmniLight3D.new()
	luz.name = "LuzFantasma"
	luz.light_color = cor_aura
	luz.light_energy = 0.7
	luz.omni_range = 2.6
	luz.position = Vector3(0.0, 0.15, 0.0)
	_bolha.add_child(luz)
	_bolha.position = Vector3(0.0, BOLHA_ALTURA, 0.0)


## Malha do fantasma (superfície de revolução): topo arredondado, corpo afunilando e cauda com 4 pontas.
func _construir_malha_fantasma() -> ArrayMesh:
	var perfis: Array[Vector2] = [
		Vector2(0.02, 0.56), Vector2(0.14, 0.54), Vector2(0.26, 0.48), Vector2(0.35, 0.39),
		Vector2(0.41, 0.28), Vector2(0.44, 0.15), Vector2(0.44, 0.0), Vector2(0.42, -0.14),
		Vector2(0.38, -0.27), Vector2(0.33, -0.38), Vector2(0.28, -0.47), Vector2(0.23, -0.53),
	]
	var segs: int = 20
	var n_perfis: int = perfis.size()
	var aneis: Array = []
	var normais: Array = []
	for i in range(n_perfis):
		var r0: float = perfis[i].x
		var y0: float = perfis[i].y
		var anterior: Vector2 = perfis[maxi(i - 1, 0)]
		var proximo: Vector2 = perfis[mini(i + 1, n_perfis - 1)]
		var dy: float = proximo.y - anterior.y
		var dr: float = proximo.x - anterior.x
		var inclinacao: float = 0.0
		if absf(dy) > 0.0001:
			inclinacao = clampf(-dr / dy, -2.5, 2.5)
		var onda_peso: float = clampf((-0.12 - y0) / 0.42, 0.0, 1.0)
		var anel := PackedVector3Array()
		var anel_n := PackedVector3Array()
		for j in range(segs + 1):
			var theta: float = TAU * float(j) / float(segs)
			var r: float = r0 * (1.0 + 0.24 * onda_peso * sin(theta * 4.0))
			var y: float = y0
			if i == n_perfis - 1:
				y -= 0.10 * (0.5 + 0.5 * sin(theta * 4.0 + PI * 0.5))
			anel.append(Vector3(cos(theta) * r, y, sin(theta) * r))
			anel_n.append(Vector3(cos(theta), inclinacao, sin(theta)).normalized())
		aneis.append(anel)
		normais.append(anel_n)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var topo := Vector3(0.0, 0.585, 0.0)
	var base_c := Vector3(0.0, -0.36, 0.0)
	for i in range(n_perfis - 1):
		var a: PackedVector3Array = aneis[i]
		var b: PackedVector3Array = aneis[i + 1]
		var na: PackedVector3Array = normais[i]
		var nb: PackedVector3Array = normais[i + 1]
		for j in range(segs):
			_vertice_fantasma(st, a[j], na[j])
			_vertice_fantasma(st, b[j], nb[j])
			_vertice_fantasma(st, a[j + 1], na[j + 1])
			_vertice_fantasma(st, a[j + 1], na[j + 1])
			_vertice_fantasma(st, b[j], nb[j])
			_vertice_fantasma(st, b[j + 1], nb[j + 1])
	var topo_a: PackedVector3Array = aneis[0]
	var topo_n: PackedVector3Array = normais[0]
	var base_a: PackedVector3Array = aneis[n_perfis - 1]
	var base_n: PackedVector3Array = normais[n_perfis - 1]
	for j in range(segs):
		_vertice_fantasma(st, topo, Vector3.UP)
		_vertice_fantasma(st, topo_a[j + 1], topo_n[j + 1])
		_vertice_fantasma(st, topo_a[j], topo_n[j])
		_vertice_fantasma(st, base_c, Vector3.DOWN)
		_vertice_fantasma(st, base_a[j], base_n[j])
		_vertice_fantasma(st, base_a[j + 1], base_n[j + 1])
	return st.commit()


func _vertice_fantasma(st: SurfaceTool, pos: Vector3, normal: Vector3) -> void:
	st.set_normal(normal)
	st.add_vertex(pos)


# --- Invencibilidade e ataques que revivem a bolha ----------------------------------------------

func _atualizar_invencibilidade(delta: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
		_tempo_piscar += delta
	if model_pivot != null and not _em_bolha:
		if _invuln_timer > 0.0:
			model_pivot.visible = int(_tempo_piscar * 14.0) % 2 == 0
		elif not model_pivot.visible:
			model_pivot.visible = true


## Ataques corpo a corpo do parceiro também revivem a bolha (caixa à frente do golpe).
func _reviver_bolhas_caixa(centro: Vector3, frente: Vector3, tamanho: Vector3) -> void:
	if not is_inside_tree():
		return
	var base := Basis.IDENTITY
	if frente.length_squared() > 0.0001:
		base = Basis.looking_at(frente, Vector3.UP)
	for no in get_tree().get_nodes_in_group("players"):
		var outro := no as PlayerController
		if outro == null or outro == self or not is_instance_valid(outro) or not outro.esta_em_bolha():
			continue
		var dif: Vector3 = outro.global_position + Vector3(0.0, BOLHA_ALTURA, 0.0) - centro
		var local: Vector3 = base.inverse() * dif
		if absf(local.x) <= tamanho.x * 0.5 + 0.6 and absf(local.y) <= tamanho.y * 0.5 + 0.6 and absf(local.z) <= tamanho.z * 0.5 + 0.6:
			outro.reviver()


## Ataques em área (Pisada, Coroa, Chuva de Raios) também revivem a bolha.
func _reviver_bolhas_esfera(centro: Vector3, raio: float) -> void:
	if not is_inside_tree():
		return
	for no in get_tree().get_nodes_in_group("players"):
		var outro := no as PlayerController
		if outro == null or outro == self or not is_instance_valid(outro) or not outro.esta_em_bolha():
			continue
		if (outro.global_position + Vector3(0.0, BOLHA_ALTURA, 0.0)).distance_to(centro) <= raio + 0.6:
			outro.reviver()
