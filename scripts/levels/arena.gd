class_name TestArena
extends Node3D
## Coordena a TestArena no modo e heróis escolhidos no Título (GameState): cria os jogadores das
## vagas ativas (Solo: 1 herói na vaga 1; Co-op: um por vaga), HUD, Prismas e vitória.

const CENA_JOGADOR: PackedScene = preload("res://scenes/player/Player.tscn")
const POSICAO_SOLO: Vector3 = Vector3(-1.2, 0.05, 0.0)
const POSICAO_P1: Vector3 = Vector3(-1.2, 0.05, 0.0)
const POSICAO_P2: Vector3 = Vector3(1.2, 0.05, 0.0)

@onready var hud: ArenaHud = $HUD
@onready var _meta: SolariaCrystalGoal = $CristalEsmeralda

var _jogadores_ativos: Array[PlayerController] = []
var _modo_solo: bool = false
var checkpoint_atual: Checkpoint = null
var _game_over: bool = false
var _game_over_tempo: float = 0.0
var _prismas_coletados: int = 0
var _total_prismas: int = 0
var _fase_concluida: bool = false
## Trava curta de controles (reveal de baú): não pausa a árvore, só ignora entradas dos heróis.
var _trava_controles_timer: float = 0.0

## Atraso (s) antes de aceitar Enter/Espaço na tela de Fim de Jogo (evita fechar com pulo segurado).
const GAME_OVER_ATRASO_TECLA: float = 0.6


func _ready() -> void:
	add_to_group("arena")
	_modo_solo = GameState.modo_de_jogo == GameState.MODO_SOLO
	GameState.garantir_selecao_para_modo()
	_spawnar_jogadores()
	hud.alternar_modo_solicitado.connect(alternar_modo)
	hud.reiniciar_solicitado.connect(_reiniciar)
	hud.voltar_checkpoint_solicitado.connect(_on_gameover_voltar)
	_meta.completed.connect(_on_fase_concluida)
	for no: Node in get_tree().get_nodes_in_group("fragment_shard"):
		if is_ancestor_of(no) and no is FragmentShard:
			_total_prismas += 1
			(no as FragmentShard).collected.connect(_on_prisma_coletado)
	hud.configurar_modo(_modo_solo, _total_prismas, _rotulo_modo())
	for no: Node in get_tree().get_nodes_in_group("checkpoint"):
		if is_ancestor_of(no) and no is Checkpoint:
			(no as Checkpoint).ativado.connect(_on_checkpoint_ativado)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


## Cria o(s) jogador(es) do modo atual com o herói salvo em cada vaga (herói ≠ vaga).
func _spawnar_jogadores() -> void:
	_jogadores_ativos.clear()
	if _modo_solo:
		_spawnar_jogador(1, GameState.p1_hero, POSICAO_SOLO)
	else:
		_spawnar_jogador(1, GameState.p1_hero, POSICAO_P1)
		_spawnar_jogador(2, GameState.p2_hero, POSICAO_P2)


func _spawnar_jogador(slot: int, heroi_id: String, posicao: Vector3) -> void:
	var jogador := CENA_JOGADOR.instantiate() as PlayerController
	if jogador == null:
		push_warning("TestArena: não foi possível instanciar Player.tscn.")
		return
	jogador.name = "Player%d" % slot
	jogador.configurar(slot, heroi_id)
	jogador.position = posicao
	add_child(jogador)
	_jogadores_ativos.append(jogador)


## Selo do modo no topo direito da HUD: "SOLO · LINKI" ou "CO-OP · BRAM & LYRA" (ordem das vagas).
func _rotulo_modo() -> String:
	var nome_p1: String = HeroCatalog.nome(GameState.p1_hero).to_upper()
	if _modo_solo:
		return "SOLO · %s" % nome_p1
	return "CO-OP · %s & %s" % [nome_p1, HeroCatalog.nome(GameState.p2_hero).to_upper()]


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


## Mantido para inimigos/projéteis que checam se o menu está aberto; o Título agora é uma cena própria.
func is_titulo_ativo() -> bool:
	return false


## Trava os controles dos jogadores por alguns segundos (ex.: reveal de baú ~1,2 s), sem pausar a árvore.
func travar_controles(segundos: float) -> void:
	_trava_controles_timer = maxf(_trava_controles_timer, segundos)


func is_controles_travados() -> bool:
	return _trava_controles_timer > 0.0


## Card central de recompensa na HUD (ex.: "+20 Coins!", "Poção de Cura!").
func mostrar_card_recompensa(texto: String, icone: int = -1, duracao: float = 1.2) -> void:
	if hud != null:
		hud.mostrar_card_recompensa(texto, icone, duracao)


## Tab alterna Solo ↔ Co-op na hora (mantém os heróis salvos; no Co-op a dupla é desempatada).
func alternar_modo() -> void:
	_modo_solo = not _modo_solo
	GameState.definir_modo_de_jogo(GameState.MODO_SOLO if _modo_solo else GameState.MODO_COOP)
	GameState.garantir_selecao_para_modo()
	_reiniciar()


func _reiniciar() -> void:
	CombatFx.cancelar_hitstop()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().reload_current_scene()


func _input(evento: InputEvent) -> void:
	if not (evento is InputEventKey):
		return
	var tecla: InputEventKey = evento as InputEventKey
	if not tecla.pressed or tecla.echo:
		return
	# Tab alterna o modo durante a partida (o [M] agora é o mudo do SfxManager).
	if tecla.keycode == KEY_TAB:
		# Marca como tratado ANTES de alternar: alternar_modo() recarrega a cena e este nó sai da árvore.
		var viewport: Viewport = get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()
		alternar_modo()


func _process(delta: float) -> void:
	if _trava_controles_timer > 0.0:
		_trava_controles_timer = maxf(0.0, _trava_controles_timer - delta)
	if _game_over:
		# Após ~0,6 s, Enter/Espaço também confirma "Voltar ao Checkpoint".
		_game_over_tempo += delta
		if _game_over_tempo >= GAME_OVER_ATRASO_TECLA and Input.is_action_just_pressed("ui_accept"):
			_on_gameover_voltar()
	if hud == null:
		return
	var linhas := PackedStringArray()
	var vidas: Array = []
	var slots: Array = []
	for jogador in _jogadores_ativos:
		if not is_instance_valid(jogador):
			continue
		var dados: Dictionary = jogador.get_status_habilidade()
		var teclas: Dictionary = ArenaHud.teclas_do_heroi(str(dados["nome"]), jogador.control_slot)
		var dica: String = _linha_habilidade(jogador, dados, teclas)
		if not dica.is_empty():
			linhas.append(dica)
		vidas.append({
			"nome": str(dados["nome"]),
			"hp": jogador.get_hp(),
			"max_hp": jogador.get_max_hp(),
			"bolha": jogador.esta_em_bolha(),
		})
		slots.append(_dados_slot(dados, teclas))
	# Cooldowns/teclas ficam nos slots da base; a dica acima mostra só o contexto (caixa, levitar, totem).
	hud.definir_habilidades("\n".join(linhas))
	hud.definir_vidas(vidas)
	hud.definir_slots(slots)


## Dica contextual de um jogador (caixa agarrada, levitação, totens, descanso no Checkpoint).
func _linha_habilidade(jogador: PlayerController, dados: Dictionary, teclas: Dictionary) -> String:
	var partes := PackedStringArray()
	if float(dados.get("recusa_especial", 0.0)) > 0.0 and float(dados.get("cd_especial", 0.0)) > 0.0:
		partes.append("Especial em recarga — aguarde!")
	if jogador.role == PlayerController.PlayerRole.SOLO_RANGER:
		var totens_ativos: int = 0
		for no in get_tree().get_nodes_in_group("solo_echo"):
			if no.has_method("esta_recolhendo") and not no.esta_recolhendo():
				totens_ativos += 1
		if totens_ativos > 0:
			partes.append("[%s] Totem: %d/%d (seg. recolhe)" % [str(teclas["interacao"]), totens_ativos, jogador.max_echoes])
		else:
			partes.append("[%s] Totem: 0/%d (toque invoca)" % [str(teclas["interacao"]), jogador.max_echoes])
	if jogador.role == PlayerController.PlayerRole.RANGED_MAGE:
		var levitacao: String = str(dados.get("levitacao", ""))
		if levitacao == "ativa":
			partes.append("Levitando: Setas mover · [%s]/[%s] altura · [%s] soltar" % [
				str(teclas.get("sobe", "R")), str(teclas.get("desce", "T")), str(teclas.get("levitar", "E"))])
		elif levitacao == "perto":
			partes.append("[%s] Levitar" % str(teclas.get("levitar", "E")))
	if jogador.role != PlayerController.PlayerRole.RANGED_MAGE:
		var caixa: String = str(dados.get("caixa", ""))
		var tecla_caixa: String = str(teclas.get("caixa", ""))
		if caixa == "segurando":
			partes.append("[%s] Caixa: segurando (ande p/ empurrar/puxar)" % tecla_caixa)
		elif caixa == "perto":
			partes.append("[%s] Segurar caixa" % tecla_caixa)
	if _jogador_no_checkpoint(jogador) and not (jogador.role == PlayerController.PlayerRole.HEAVY_MELEE and str(dados.get("caixa", "")) != ""):
		partes.append("[%s] Descansar (cura e renasce inimigos)" % str(teclas["interacao"]))
	if partes.is_empty():
		return ""
	return "%s: %s" % [str(dados["nome"]), "  ·  ".join(partes)]


## Dados dos slots de habilidade (Ataque, Especial e Esquiva) exibidos na base da HUD.
func _dados_slot(dados: Dictionary, teclas: Dictionary) -> Dictionary:
	return {
		"jogador": str(dados["nome"]),
		"rotulo_ataque": str(dados["ataque"]), "tecla_ataque": str(teclas.get("ataque", "")),
		"cd_ataque": float(dados.get("cd_ataque", 0.0)), "cd_ataque_total": float(dados.get("cd_ataque_total", 1.0)),
		"rotulo_especial": str(dados["especial"]), "tecla_especial": str(teclas.get("especial", "")),
		"cd_especial": float(dados.get("cd_especial", 0.0)), "cd_especial_total": float(dados.get("cd_especial_total", 1.0)),
		"tecla_dash": str(teclas.get("dash", "Shift/C")),
		"cd_dash": float(dados.get("cd_dash", 0.0)), "cd_dash_total": float(dados.get("cd_dash_total", 1.1)),
	}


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
