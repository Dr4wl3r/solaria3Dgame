class_name TestArena
extends Node3D
## Coordena a TestArena: modo Co-op (Bram + Lyra) ou Solo (Linki), HUD, Prismas e vitória.

## Usado só na primeira carga da cena; depois vale o modo estático (troca ao vivo com Tab).
@export var start_solo: bool = false

static var _modo_solo: bool = false
static var _modo_inicializado: bool = false

@onready var hud: ArenaHud = $HUD
@onready var _meta: SolariaCrystalGoal = $CristalEsmeralda

var _jogadores_ativos: Array[PlayerController] = []
var checkpoint_atual: Checkpoint = null
var _game_over: bool = false
var _game_over_tempo: float = 0.0
var _prismas_coletados: int = 0
var _total_prismas: int = 0
var _fase_concluida: bool = false

## Atraso (s) antes de aceitar Enter/Espaço na tela de Fim de Jogo (evita fechar com pulo segurado).
const GAME_OVER_ATRASO_TECLA: float = 0.6


func _ready() -> void:
	add_to_group("arena")
	if not _modo_inicializado:
		_modo_solo = start_solo
		_modo_inicializado = true
	GameState.definir_modo_de_jogo(GameState.MODO_SOLO if _modo_solo else GameState.MODO_COOP)
	_montar_modo()
	hud.alternar_modo_solicitado.connect(alternar_modo)
	hud.reiniciar_solicitado.connect(_reiniciar)
	hud.voltar_checkpoint_solicitado.connect(_on_gameover_voltar)
	_meta.completed.connect(_on_fase_concluida)
	for no: Node in get_tree().get_nodes_in_group("fragment_shard"):
		if is_ancestor_of(no) and no is FragmentShard:
			_total_prismas += 1
			(no as FragmentShard).collected.connect(_on_prisma_coletado)
	hud.configurar_modo(_modo_solo, _total_prismas)
	for no: Node in get_tree().get_nodes_in_group("checkpoint"):
		if is_ancestor_of(no) and no is Checkpoint:
			(no as Checkpoint).ativado.connect(_on_checkpoint_ativado)


## Co-op: se os dois jogadores ativos estiverem em fantasma (0 HP), abre a tela de Fim de Jogo.
func verificar_derrota_coop() -> void:
	if _jogadores_ativos.size() < 2:
		return
	for jogador in _jogadores_ativos:
		if is_instance_valid(jogador) and not jogador.esta_em_bolha():
			return
	mostrar_game_over()


## Solo (0 HP) e Co-op (os dois a 0 HP) chamam aqui: pausa as entradas e mostra o overlay.
func mostrar_game_over() -> void:
	if _game_over or _fase_concluida:
		return
	_game_over = true
	_game_over_tempo = 0.0
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if hud != null:
		hud.mostrar_game_over()


func esconder_game_over() -> void:
	_game_over = false
	_game_over_tempo = 0.0
	if hud != null:
		hud.esconder_game_over()


func is_game_over() -> bool:
	return _game_over


## "Voltar ao Checkpoint": respawna todos os jogadores limpos no último Checkpoint com vida cheia.
func _on_gameover_voltar() -> void:
	if not _game_over:
		return
	esconder_game_over()
	for jogador in _jogadores_ativos:
		if is_instance_valid(jogador):
			jogador.reiniciar_no_checkpoint()
	# Spawners dos modos 1 e 2 limpam os inimigos atuais e renascem todos no Checkpoint.
	for no: Node in get_tree().get_nodes_in_group("enemy_spawners"):
		if is_ancestor_of(no) and no.has_method("ao_voltar_checkpoint"):
			no.call("ao_voltar_checkpoint")


## Último Checkpoint tocado vira o ponto de respawn de todos os jogadores ativos (Co-op e Solo).
func _on_checkpoint_ativado(checkpoint: Checkpoint) -> void:
	if checkpoint_atual == checkpoint:
		return
	if checkpoint_atual != null and is_instance_valid(checkpoint_atual):
		checkpoint_atual.definir_atual(false)
	checkpoint_atual = checkpoint
	checkpoint.definir_atual(true)
	var ponto: Vector3 = checkpoint.get_ponto_respawn()
	for jogador in _jogadores_ativos:
		if is_instance_valid(jogador):
			jogador.definir_ponto_respawn(ponto)


func is_solo() -> bool:
	return _modo_solo


func alternar_modo() -> void:
	_modo_solo = not _modo_solo
	_reiniciar()


func _reiniciar() -> void:
	CombatFx.cancelar_hitstop()
	get_tree().reload_current_scene()


func _input(evento: InputEvent) -> void:
	if not (evento is InputEventKey):
		return
	var tecla: InputEventKey = evento as InputEventKey
	if not tecla.pressed or tecla.echo:
		return
	# Tab alterna o modo; M e F1 são atalhos reserva.
	if tecla.keycode == KEY_TAB or tecla.keycode == KEY_M or tecla.keycode == KEY_F1:
		# Marca como tratado ANTES de alternar: alternar_modo() recarrega a cena e este nó sai da árvore.
		var viewport: Viewport = get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()
		alternar_modo()


func _montar_modo() -> void:
	var remover: Array[String] = []
	if _modo_solo:
		remover.append("Player1")
		remover.append("Player2")
	else:
		remover.append("Player3")
	for nome_no in remover:
		var no: Node = get_node_or_null(nome_no)
		if no != null:
			remove_child(no)
			no.queue_free()
	_jogadores_ativos.clear()
	for no: Node in get_tree().get_nodes_in_group("players"):
		if is_ancestor_of(no) and no is PlayerController:
			_jogadores_ativos.append(no as PlayerController)


func _process(delta: float) -> void:
	if _game_over:
		# Após ~0,6 s, Enter/Espaço também confirma "Voltar ao Checkpoint".
		_game_over_tempo += delta
		if _game_over_tempo >= GAME_OVER_ATRASO_TECLA and Input.is_action_just_pressed("ui_accept"):
			_on_gameover_voltar()
	if hud == null:
		return
	var linhas := PackedStringArray()
	var vidas: Array = []
	for jogador in _jogadores_ativos:
		if not is_instance_valid(jogador):
			continue
		linhas.append(_linha_habilidade(jogador))
		var dados: Dictionary = jogador.get_status_habilidade()
		vidas.append({
			"nome": str(dados["nome"]),
			"hp": jogador.get_hp(),
			"max_hp": jogador.get_max_hp(),
			"bolha": jogador.esta_em_bolha(),
		})
	# Um jogador por linha (Co-op: Bram em cima, Lyra embaixo) para a linha não cortar na borda.
	hud.definir_habilidades("\n".join(linhas))
	hud.definir_vidas(vidas)


func _linha_habilidade(jogador: PlayerController) -> String:
	var dados: Dictionary = jogador.get_status_habilidade()
	var teclas: Dictionary = ArenaHud.TECLAS.get(jogador.player_id, ArenaHud.TECLAS[1]) as Dictionary
	if jogador.role == PlayerController.PlayerRole.SOLO_RANGER:
		teclas = ArenaHud.TECLAS_SOLO
	var cd_ataque: float = float(dados["cd_ataque"])
	var cd_especial: float = float(dados["cd_especial"])
	# Toque no especial durante a recarga (fora do buffer): destaca o tempo restante para o jogador ver.
	var especial_texto: String = "pronto" if cd_especial <= 0.0 else "%.1fs" % cd_especial
	if cd_especial > 0.0 and float(dados.get("recusa_especial", 0.0)) > 0.0:
		especial_texto += " (aguarde!)"
	var texto: String = "%s  [%s] %s: %s  [%s] %s: %s" % [
		str(dados["nome"]),
		str(teclas["ataque"]), str(dados["ataque"]), "pronto" if cd_ataque <= 0.0 else "%.1fs" % cd_ataque,
		str(teclas["especial"]), str(dados["especial"]), especial_texto,
	]
	if jogador.role == PlayerController.PlayerRole.SOLO_RANGER:
		var totens_ativos: int = 0
		for no in get_tree().get_nodes_in_group("solo_echo"):
			if no.has_method("esta_recolhendo") and not no.esta_recolhendo():
				totens_ativos += 1
		if totens_ativos > 0:
			texto += "  [%s] Totem: %d/%d (seg. recolhe)" % [str(teclas["interacao"]), totens_ativos, jogador.max_echoes]
		else:
			texto += "  [%s] Totem: 0/%d (toque invoca)" % [str(teclas["interacao"]), jogador.max_echoes]
	if jogador.role == PlayerController.PlayerRole.RANGED_MAGE:
		var levitacao: String = str(dados.get("levitacao", ""))
		if levitacao == "ativa":
			texto += "   Levitando: Setas mover · [%s]/[%s] altura · [%s] soltar" % [
				str(teclas.get("sobe", "I")), str(teclas.get("desce", "U")), str(teclas.get("levitar", "J"))]
		elif levitacao == "perto":
			texto += "   [%s] Levitar" % str(teclas.get("levitar", "J"))
	if jogador.role != PlayerController.PlayerRole.RANGED_MAGE:
		var caixa: String = str(dados.get("caixa", ""))
		var tecla_caixa: String = str(teclas.get("caixa", ""))
		if caixa == "segurando":
			texto += "   [%s] Caixa: segurando (ande p/ empurrar/puxar)" % tecla_caixa
		elif caixa == "perto":
			texto += "   [%s] Segurar caixa" % tecla_caixa
	if _jogador_no_checkpoint(jogador) and not (jogador.role == PlayerController.PlayerRole.HEAVY_MELEE and str(dados.get("caixa", "")) != ""):
		texto += "   [%s] Descansar (cura e renasce inimigos)" % str(teclas["interacao"])
	return texto


func _jogador_no_checkpoint(jogador: PlayerController) -> bool:
	for no: Node in get_tree().get_nodes_in_group("checkpoint"):
		if no.has_method("esta_dentro") and bool(no.call("esta_dentro", jogador)):
			return true
	return false


func _on_prisma_coletado() -> void:
	_prismas_coletados += 1
	hud.definir_prismas(_prismas_coletados)


func _on_fase_concluida(nome_cristal: String) -> void:
	if _fase_concluida:
		return
	_fase_concluida = true
	hud.mostrar_vitoria(nome_cristal)
