class_name ArenaHud
extends CanvasLayer
## HUD estilizada da arena (painéis com cantos arredondados e borda dourada, ícones vetoriais
## desenhados em código): Prismas no topo esquerdo, painel de economia sempre visível (Poções,
## Coins, Estilhaços), corações com selo do modo ativo no topo direito, slots compactos de
## habilidade com barra de cooldown no rodapé central, card de recompensa, aviso de som mudo e
## overlays de vitória/Fim de Jogo. Layout pensado para 1152×648 e 1280×720 (âncoras relativas).

signal alternar_modo_solicitado
signal reiniciar_solicitado
signal voltar_checkpoint_solicitado

const TECLAS: Dictionary = {
	1: {"ataque": "F", "especial": "G", "interacao": "E", "caixa": "E", "levitar": "E", "sobe": "R", "desce": "T", "dash": "Shift/C"},
	2: {"ataque": "K", "especial": "L", "interacao": "J", "caixa": "", "levitar": "J", "sobe": "I", "desce": "U", "dash": "O /"},
}

## Teclas exibidas na HUD para o herói escolhido na vaga `slot` (1 = P1, 2 = P2). O Linki depende da
## vaga: no P1 usa o mouse + F/G; no P2 ataca com K e mira a Chuva com L pela direção do corpo.
static func teclas_do_heroi(nome_heroi: String, slot: int) -> Dictionary:
	var base: Dictionary = (TECLAS.get(slot, TECLAS[1]) as Dictionary).duplicate()
	if nome_heroi == "Linki":
		if slot == 1:
			base["ataque"] = "Clique/F"
			base["especial"] = "Dir./G"
			base["caixa"] = "F"
		else:
			base["ataque"] = "K"
			base["especial"] = "L"
			base["caixa"] = "K"
	return base

const COR_PAINEL: Color = Color(0.06, 0.08, 0.15, 0.86)
const COR_PAINEL_CLARO: Color = Color(0.10, 0.13, 0.22, 0.9)
const COR_BORDA: Color = Color(0.93, 0.76, 0.36, 0.72)
const COR_OURO: Color = Color(1.0, 0.86, 0.45)
const COR_TEXTO: Color = Color(0.97, 0.95, 0.9)
const COR_TEXTO_SUAVE: Color = Color(0.78, 0.8, 0.86)

enum Icone { FRASCO, CRISTAL, CORACAO, CORACAO_PARTIDO, PRISMA, DASH, MACHADO, ESPADA, COROA, RAIO, TOTEM, SOM, SOM_MUDO, MOEDA, ORBE, IMPACTO, CHAVE }

var _raiz_jogo: Control
var _painel_prismas: PanelContainer
var _label_prismas: Label
var _painel_economia: PanelContainer
var _label_pocoes: Label
var _label_atalho_pocao: Label
var _label_lascas: Label
var _label_estilhacos: Label
var _icone_frasco: Control
var _texto_economia: String = ""
var _badge_modo: PanelContainer
var _label_badge_modo: Label
var _vidas: VidasDisplay
var _aviso_mudo: PanelContainer
var _painel_dica: PanelContainer
var _label_dica: Label
var _texto_habilidades: String = ""
var _caixa_slots: HBoxContainer
var _slots: Dictionary = {}
var _ordem_slots: Array[String] = []
var _overlay: ColorRect
var _overlay_gameover: ColorRect
var _label_gameover_titulo: Label
var _label_vitoria_nome: Label
var _modo_solo: bool = false
var _total_prismas: int = 0
var _pop_lascas: float = 0.0
var _pop_pocoes: float = 0.0
var _coins_anteriores: int = -1
var _pocoes_anteriores: int = -1
var _card_wrap: CenterContainer
var _card: PanelContainer
var _card_icone: HudIcone
var _card_label: Label
var _card_tween: Tween


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_raiz_jogo = Control.new()
	_raiz_jogo.name = "HudJogo"
	_raiz_jogo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz_jogo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_raiz_jogo)
	_montar_prismas()
	_montar_economia()
	_montar_coluna_direita()
	_montar_slots()
	_montar_overlay()
	_montar_overlay_game_over()
	_montar_card_recompensa()
	definir_prismas(0)
	GameState.coins_alteradas.connect(_on_coins_alteradas)
	GameState.pocoes_alteradas.connect(_on_pocoes_alteradas)
	GameState.estilhacos_alterados.connect(_on_estilhacos_alterados)
	if SfxManager != null:
		SfxManager.mudo_alterado.connect(_on_mudo_alterado)
		_atualizar_aviso_mudo(SfxManager.mudo)
	_atualizar_economia()


func _process(delta: float) -> void:
	if _pop_lascas > 0.0:
		_pop_lascas = maxf(0.0, _pop_lascas - delta * 3.4)
		_label_lascas.scale = Vector2.ONE * (1.0 + 0.38 * _pop_lascas)
		_label_lascas.pivot_offset = _label_lascas.size * 0.5
	if _pop_pocoes > 0.0:
		_pop_pocoes = maxf(0.0, _pop_pocoes - delta * 3.0)
		_label_pocoes.scale = Vector2.ONE * (1.0 + 0.28 * _pop_pocoes)
		_label_pocoes.pivot_offset = _label_pocoes.size * 0.5


## Mostra/oculta o HUD de jogo (a tela de título cobre tudo no início).
func mostrar_hud_jogo(ativo: bool) -> void:
	if _raiz_jogo != null:
		_raiz_jogo.visible = ativo


# --- Montagem dos painéis ------------------------------------------------------------------------

## StyleBoxFlat reutilizável: fundo escuro translúcido, cantos arredondados e borda discreta.
static func estilo_painel(fundo: Color = COR_PAINEL, borda: Color = COR_BORDA, raio: int = 12, espessura: int = 2) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = fundo
	estilo.border_color = borda
	estilo.set_border_width_all(espessura)
	estilo.set_corner_radius_all(raio)
	estilo.content_margin_left = 12.0
	estilo.content_margin_right = 12.0
	estilo.content_margin_top = 8.0
	estilo.content_margin_bottom = 8.0
	estilo.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	estilo.shadow_size = 4
	estilo.shadow_offset = Vector2(0.0, 2.0)
	return estilo


func _criar_label(texto: String, tamanho: int, cor: Color = COR_TEXTO, contorno: int = 0) -> Label:
	var label := Label.new()
	label.text = texto
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", tamanho)
	label.add_theme_color_override("font_color", cor)
	if contorno > 0:
		label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.05, 0.9))
		label.add_theme_constant_override("outline_size", contorno)
	return label


func _montar_prismas() -> void:
	_painel_prismas = PanelContainer.new()
	_painel_prismas.name = "PainelPrismas"
	_painel_prismas.add_theme_stylebox_override("panel", estilo_painel(COR_PAINEL, COR_BORDA, 12, 2))
	_painel_prismas.position = Vector2(16.0, 12.0)
	_raiz_jogo.add_child(_painel_prismas)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 8)
	_painel_prismas.add_child(linha)
	var icone := HudIcone.new(Icone.PRISMA, Color(0.55, 0.9, 1.0), 30.0)
	icone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(icone)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", -2)
	linha.add_child(coluna)
	var titulo := _criar_label("PRISMAS", 11, COR_OURO)
	coluna.add_child(titulo)
	_label_prismas = _criar_label("0/0", 24, COR_TEXTO)
	coluna.add_child(_label_prismas)


func _montar_economia() -> void:
	_painel_economia = PanelContainer.new()
	_painel_economia.name = "PainelEconomia"
	_painel_economia.add_theme_stylebox_override("panel", estilo_painel(COR_PAINEL, Color(0.93, 0.76, 0.36, 0.45), 12, 2))
	_painel_economia.position = Vector2(16.0, 84.0)
	_raiz_jogo.add_child(_painel_economia)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	_painel_economia.add_child(linha)

	# Poções: frasco + contagem + badge da tecla ([Q]/[P] ou [Q] no Solo).
	var grupo_pocao := HBoxContainer.new()
	grupo_pocao.add_theme_constant_override("separation", 6)
	linha.add_child(grupo_pocao)
	_icone_frasco = HudIcone.new(Icone.FRASCO, COR_OURO, 28.0)
	_icone_frasco.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grupo_pocao.add_child(_icone_frasco)
	_label_pocoes = _criar_label("1/3", 20, COR_TEXTO)
	grupo_pocao.add_child(_label_pocoes)
	var badge_tecla := PanelContainer.new()
	badge_tecla.add_theme_stylebox_override("panel", _estilo_badge())
	badge_tecla.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grupo_pocao.add_child(badge_tecla)
	_label_atalho_pocao = _criar_label("[Q]/[P]", 12, COR_OURO)
	badge_tecla.add_child(_label_atalho_pocao)

	linha.add_child(_separador())

	# Coins: moeda dourada redonda + contagem limpa (pop ao coletar).
	var grupo_coins := HBoxContainer.new()
	grupo_coins.add_theme_constant_override("separation", 6)
	linha.add_child(grupo_coins)
	var icone_moeda := HudIcone.new(Icone.MOEDA, Color(1.0, 0.82, 0.28), 28.0)
	icone_moeda.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grupo_coins.add_child(icone_moeda)
	_label_lascas = _criar_label("0", 20, COR_OURO)
	grupo_coins.add_child(_label_lascas)

	linha.add_child(_separador())

	# Estilhaços de Coração: coração partido + X/4.
	var grupo_est := HBoxContainer.new()
	grupo_est.add_theme_constant_override("separation", 6)
	linha.add_child(grupo_est)
	var icone_est := HudIcone.new(Icone.CORACAO_PARTIDO, Color(0.95, 0.55, 0.62), 28.0)
	icone_est.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grupo_est.add_child(icone_est)
	_label_estilhacos = _criar_label("0/4", 20, Color(1.0, 0.72, 0.78))
	grupo_est.add_child(_label_estilhacos)


func _separador() -> ColorRect:
	var sep := ColorRect.new()
	sep.color = Color(0.93, 0.76, 0.36, 0.28)
	sep.custom_minimum_size = Vector2(1.0, 26.0)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return sep


func _estilo_badge() -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.93, 0.76, 0.36, 0.18)
	estilo.border_color = Color(0.93, 0.76, 0.36, 0.7)
	estilo.set_border_width_all(1)
	estilo.set_corner_radius_all(6)
	estilo.content_margin_left = 6.0
	estilo.content_margin_right = 6.0
	estilo.content_margin_top = 1.0
	estilo.content_margin_bottom = 1.0
	return estilo


func _montar_coluna_direita() -> void:
	var coluna := VBoxContainer.new()
	coluna.name = "ColunaDireita"
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.anchor_left = 1.0
	coluna.anchor_right = 1.0
	coluna.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	coluna.grow_vertical = Control.GROW_DIRECTION_BEGIN
	coluna.offset_left = -340.0
	coluna.offset_right = -16.0
	coluna.offset_top = 12.0
	coluna.offset_bottom = 240.0
	coluna.add_theme_constant_override("separation", 6)
	_raiz_jogo.add_child(coluna)

	# Selo do modo ativo (Co-op ou Solo), alinhado à direita.
	_badge_modo = PanelContainer.new()
	_badge_modo.name = "BadgeModo"
	_badge_modo.size_flags_horizontal = Control.SIZE_SHRINK_END
	_badge_modo.add_theme_stylebox_override("panel", estilo_painel(COR_PAINEL_CLARO, COR_BORDA, 14, 2))
	coluna.add_child(_badge_modo)
	_label_badge_modo = _criar_label("CO-OP · BRAM & LYRA", 14, COR_OURO)
	_badge_modo.add_child(_label_badge_modo)

	# Corações com nome curto por linha, tremor ao tomar dano e pulso ao curar.
	_vidas = VidasDisplay.new()
	_vidas.name = "Vidas"
	_vidas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vidas.custom_minimum_size = Vector2(324.0, 64.0)
	_vidas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coluna.add_child(_vidas)

	# Aviso discreto de som mudo (aparece só com [M] ativo).
	_aviso_mudo = PanelContainer.new()
	_aviso_mudo.name = "AvisoSomMudo"
	_aviso_mudo.size_flags_horizontal = Control.SIZE_SHRINK_END
	_aviso_mudo.add_theme_stylebox_override("panel", estilo_painel(Color(0.14, 0.08, 0.08, 0.82), Color(0.95, 0.45, 0.4, 0.7), 10, 1))
	_aviso_mudo.visible = false
	coluna.add_child(_aviso_mudo)
	var linha_mudo := HBoxContainer.new()
	linha_mudo.add_theme_constant_override("separation", 6)
	_aviso_mudo.add_child(linha_mudo)
	linha_mudo.add_child(HudIcone.new(Icone.SOM_MUDO, Color(1.0, 0.6, 0.55), 18.0))
	linha_mudo.add_child(_criar_label("SOM MUDO  [M]", 12, Color(1.0, 0.72, 0.68)))


func _montar_slots() -> void:
	# Dica contextual (caixa, levitação, totens, checkpoint) logo acima dos slots.
	_painel_dica = PanelContainer.new()
	_painel_dica.name = "PainelDica"
	_painel_dica.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel_dica.add_theme_stylebox_override("panel", estilo_painel(Color(0.06, 0.08, 0.15, 0.72), Color(0.93, 0.76, 0.36, 0.35), 10, 1))
	_painel_dica.anchor_top = 1.0
	_painel_dica.anchor_bottom = 1.0
	_painel_dica.offset_left = 16.0
	_painel_dica.offset_right = 760.0
	_painel_dica.offset_top = -118.0
	_painel_dica.offset_bottom = -86.0
	_raiz_jogo.add_child(_painel_dica)
	_label_dica = _criar_label("", 12, COR_TEXTO_SUAVE)
	_label_dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_painel_dica.add_child(_label_dica)
	_painel_dica.visible = false

	_caixa_slots = HBoxContainer.new()
	_caixa_slots.name = "SlotsHabilidade"
	_caixa_slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Rodapé central: a fileira cresce para os dois lados a partir do centro e para cima, com folga
	# de 30 px acima da borda de baixo para os slots nunca rasparem/cortarem na tela.
	_caixa_slots.anchor_left = 0.5
	_caixa_slots.anchor_right = 0.5
	_caixa_slots.anchor_top = 1.0
	_caixa_slots.anchor_bottom = 1.0
	_caixa_slots.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_caixa_slots.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_caixa_slots.offset_left = 0.0
	_caixa_slots.offset_right = 0.0
	_caixa_slots.offset_top = -30.0
	_caixa_slots.offset_bottom = -30.0
	_caixa_slots.alignment = BoxContainer.ALIGNMENT_CENTER
	_caixa_slots.add_theme_constant_override("separation", 6)
	_raiz_jogo.add_child(_caixa_slots)


# --- API usada pela arena ------------------------------------------------------------------------

func configurar_modo(modo_solo: bool, total_prismas: int, rotulo: String = "") -> void:
	_modo_solo = modo_solo
	_total_prismas = total_prismas
	if _label_badge_modo != null:
		if not rotulo.is_empty():
			_label_badge_modo.text = rotulo
		else:
			_label_badge_modo.text = "SOLO" if modo_solo else "CO-OP"
	if _label_atalho_pocao != null:
		_label_atalho_pocao.text = "[Q]" if modo_solo else "[Q]/[P]"
	definir_prismas(0)
	_atualizar_economia()


func definir_prismas(coletados: int) -> void:
	if _label_prismas != null:
		_label_prismas.text = "%d/%d" % [coletados, _total_prismas]


## Dica contextual (uma linha por jogador). Os cooldowns ficam nos slots da base.
func definir_habilidades(texto: String) -> void:
	_texto_habilidades = texto
	if _label_dica != null:
		_label_dica.text = texto
	if _painel_dica != null:
		_painel_dica.visible = not texto.strip_edges().is_empty()


## linhas: [{nome: String, hp: int, max_hp: int, bolha: bool}] — Bram em cima, Lyra embaixo no Co-op.
func definir_vidas(linhas: Array) -> void:
	if _vidas != null:
		_vidas.definir(linhas)


## Slots de habilidade da base. Cada item:
## {jogador, cd_ataque, cd_ataque_total, tecla_ataque, rotulo_ataque, cd_especial, cd_especial_total,
##  tecla_especial, rotulo_especial, cd_dash, cd_dash_total, tecla_dash}
func definir_slots(slots: Array) -> void:
	if _caixa_slots == null:
		return
	var chaves: Array[String] = []
	for item: Variant in slots:
		var dados: Dictionary = item as Dictionary
		var nome: String = str(dados.get("jogador", "?"))
		chaves.append(nome)
		_definir_slot(nome + "|ataque", dados, "tecla_ataque", "rotulo_ataque", "cd_ataque", "cd_ataque_total", Icone.MACHADO)
		_definir_slot(nome + "|especial", dados, "tecla_especial", "rotulo_especial", "cd_especial", "cd_especial_total", Icone.RAIO)
		_definir_slot(nome + "|dash", dados, "tecla_dash", "", "cd_dash", "cd_dash_total", Icone.DASH)
	# Recria a fileira só quando o conjunto de jogadores/ordem muda (ex.: troca Co-op ↔ Solo).
	if chaves != _ordem_slots:
		_ordem_slots = chaves
		_reconstruir_fileira(chaves)


func _definir_slot(chave: String, dados: Dictionary, campo_tecla: String, campo_rotulo: String,
		campo_cd: String, campo_total: String, icone_padrao: int) -> void:
	var slot: SlotHabilidade = _slots.get(chave) as SlotHabilidade
	if slot == null:
		return
	slot.jogador = str(dados.get("jogador", ""))
	slot.tecla = str(dados.get(campo_tecla, ""))
	slot.rotulo = _rotulo_curto(slot.jogador, chave, str(dados.get(campo_rotulo, "")))
	slot.cd = float(dados.get(campo_cd, 0.0))
	slot.cd_total = maxf(float(dados.get(campo_total, 1.0)), 0.05)
	slot.cor = _cor_jogador(slot.jogador)
	slot.icone = _icone_do_slot(slot.jogador, chave, icone_padrao)
	slot.atualizar()


func _cor_jogador(nome: String) -> Color:
	match nome:
		"Bram":
			return Color(1.0, 0.72, 0.42)
		"Lyra":
			return Color(0.74, 0.72, 1.0)
		"Linki":
			return Color(0.55, 0.9, 1.0)
	return COR_OURO


func _icone_do_slot(jogador: String, chave: String, padrao: int) -> int:
	if chave.ends_with("|dash"):
		return Icone.DASH
	if chave.ends_with("|ataque"):
		if jogador == "Lyra":
			return Icone.ORBE
		if jogador == "Bram":
			return Icone.MACHADO
		return Icone.ESPADA
	# Especial: Bram = onda de impacto (Pisada), Lyra = coroa, Linki = raio (Chuva).
	if jogador == "Bram":
		return Icone.IMPACTO
	if jogador == "Lyra":
		return Icone.COROA
	if jogador == "Linki":
		return Icone.RAIO
	return padrao


## Rótulos curtos que cabem inteiros nos slots compactos (nada de "Coroa de Crist" truncado).
func _rotulo_curto(jogador: String, chave: String, original: String) -> String:
	if chave.ends_with("|dash"):
		return "Dash"
	if chave.ends_with("|ataque"):
		match jogador:
			"Bram":
				return "Golpe"
			"Lyra":
				return "Orbe"
			"Linki":
				return "Corte"
	if chave.ends_with("|especial"):
		match jogador:
			"Bram":
				return "Pisada"
			"Lyra":
				return "Coroa"
			"Linki":
				return "Chuva"
	return original.left(8)


func _reconstruir_fileira(chaves: Array[String]) -> void:
	for filho: Node in _caixa_slots.get_children():
		filho.queue_free()
	_slots.clear()
	# No Co-op (2 heróis) os 6 slots ficam mais estreitos e baixos para caberem compactos.
	var compacto: bool = chaves.size() > 1
	for nome: String in chaves:
		for sufixo: String in ["ataque", "especial", "dash"]:
			var chave: String = nome + "|" + sufixo
			var slot := SlotHabilidade.new()
			slot.name = "Slot_" + nome + "_" + sufixo
			slot.definir_compacto(compacto)
			_slots[chave] = slot
			_caixa_slots.add_child(slot)


func get_texto_vidas() -> String:
	if _vidas == null:
		return ""
	var partes := PackedStringArray()
	for dados in _vidas.linhas():
		var d: Dictionary = dados
		partes.append("%s %d/%d" % [str(d.get("nome", "")), int(d.get("hp", 0)), int(d.get("max_hp", 0))])
	return " | ".join(partes)


func mostrar_vitoria(nome_cristal: String) -> void:
	_label_vitoria_nome.text = "Você obteve o %s!" % nome_cristal
	_overlay.visible = true


func get_texto_modo() -> String:
	return _label_badge_modo.text if _label_badge_modo != null else ""


func get_texto_habilidades() -> String:
	return _texto_habilidades


func get_texto_prismas() -> String:
	return "Prismas: %s" % _label_prismas.text if _label_prismas != null else ""


func get_texto_economia() -> String:
	return _texto_economia


func _atualizar_economia() -> void:
	if _label_pocoes == null:
		return
	var atalho: String = "[Q]" if _modo_solo else "[Q]/[P]"
	_label_atalho_pocao.text = atalho
	_label_pocoes.text = "%d/%d" % [GameState.pocoes, GameState.max_pocoes]
	# A tecla apaga só quando zerar (o painel continua sempre visível).
	var vazio: bool = GameState.pocoes <= 0
	_label_atalho_pocao.modulate.a = 0.35 if vazio else 1.0
	_label_pocoes.add_theme_color_override("font_color", Color(0.62, 0.6, 0.58) if vazio else COR_TEXTO)
	_icone_frasco.modulate.a = 0.45 if vazio else 1.0
	_label_lascas.text = str(GameState.coins)
	_label_estilhacos.text = "%d/%d" % [GameState.estilhacos_coracao, GameState.ESTILHACOS_POR_CORACAO]
	var partes := PackedStringArray()
	partes.append("Coins: %d" % GameState.coins)
	partes.append("Poções: %d/%d %s" % [GameState.pocoes, GameState.max_pocoes, atalho])
	if GameState.estilhacos_coracao > 0 or GameState.bonus_coracoes > 0:
		var texto_est: String = "Estilhaços: %d/%d" % [GameState.estilhacos_coracao, GameState.ESTILHACOS_POR_CORACAO]
		if GameState.bonus_coracoes > 0:
			texto_est += " (+%d máx.)" % GameState.bonus_coracoes
		partes.append(texto_est)
	_texto_economia = " | ".join(partes)


func _on_coins_alteradas(coins: int) -> void:
	if _coins_anteriores >= 0 and coins > _coins_anteriores:
		_pop_lascas = 1.0
	_coins_anteriores = coins
	_atualizar_economia()


func _on_pocoes_alteradas(pocoes: int, _max_pocoes: int) -> void:
	if _pocoes_anteriores >= 0 and pocoes != _pocoes_anteriores:
		_pop_pocoes = 1.0
	_pocoes_anteriores = pocoes
	_atualizar_economia()


func _on_estilhacos_alterados(_estilhacos: int, _bonus_coracoes: int) -> void:
	_atualizar_economia()


func _on_mudo_alterado(mudo: bool) -> void:
	_atualizar_aviso_mudo(mudo)


func _atualizar_aviso_mudo(mudo: bool) -> void:
	if _aviso_mudo != null:
		_aviso_mudo.visible = mudo


func get_texto_vitoria() -> String:
	return _label_vitoria_nome.text if _label_vitoria_nome != null else ""


func is_vitoria_visivel() -> bool:
	return _overlay != null and _overlay.visible


func mostrar_game_over() -> void:
	if _overlay_gameover != null:
		_overlay_gameover.visible = true


func esconder_game_over() -> void:
	if _overlay_gameover != null:
		_overlay_gameover.visible = false


func is_game_over_visivel() -> bool:
	return _overlay_gameover != null and _overlay_gameover.visible


func get_texto_game_over() -> String:
	return _label_gameover_titulo.text if _label_gameover_titulo != null else ""


# --- Overlays (vitória e Fim de Jogo) ------------------------------------------------------------

func _montar_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.name = "OverlayVitoria"
	_overlay.color = Color(0.02, 0.03, 0.08, 0.62)
	_overlay.anchor_right = 1.0
	_overlay.anchor_bottom = 1.0
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	add_child(_overlay)

	var centro := CenterContainer.new()
	centro.anchor_right = 1.0
	centro.anchor_bottom = 1.0
	_overlay.add_child(centro)

	var painel := PanelContainer.new()
	painel.add_theme_stylebox_override("panel", _estilo_painel_modal())
	centro.add_child(painel)

	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 14)
	painel.add_child(caixa)

	var titulo := _criar_label("Fase concluída!", 38, COR_OURO, 6)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(titulo)

	_label_vitoria_nome = _criar_label("", 26, COR_TEXTO, 4)
	_label_vitoria_nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(_label_vitoria_nome)

	var botao := _criar_botao("Reiniciar Arena", 240.0)
	botao.name = "BotaoReiniciar"
	botao.pressed.connect(_on_botao_reiniciar)
	caixa.add_child(botao)


func _estilo_painel_modal() -> StyleBoxFlat:
	var estilo := estilo_painel(Color(0.07, 0.09, 0.17, 0.95), COR_BORDA, 18, 3)
	estilo.content_margin_left = 36.0
	estilo.content_margin_right = 36.0
	estilo.content_margin_top = 26.0
	estilo.content_margin_bottom = 26.0
	return estilo


func _criar_botao(texto: String, largura: float) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.focus_mode = Control.FOCUS_NONE
	botao.custom_minimum_size = Vector2(largura, 50.0)
	botao.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	botao.add_theme_font_size_override("font_size", 18)
	var normal := estilo_painel(Color(0.16, 0.2, 0.34, 0.95), COR_BORDA, 12, 2)
	var hover := estilo_painel(Color(0.24, 0.3, 0.5, 0.98), COR_OURO, 12, 2)
	var pressionado := estilo_painel(Color(0.1, 0.13, 0.24, 0.98), COR_OURO, 12, 2)
	botao.add_theme_stylebox_override("normal", normal)
	botao.add_theme_stylebox_override("hover", hover)
	botao.add_theme_stylebox_override("pressed", pressionado)
	botao.add_theme_stylebox_override("focus", hover)
	botao.add_theme_stylebox_override("disabled", estilo_painel(Color(0.1, 0.11, 0.15, 0.7), Color(0.5, 0.5, 0.55, 0.4), 12, 2))
	botao.add_theme_color_override("font_color", COR_TEXTO)
	botao.add_theme_color_override("font_hover_color", COR_OURO)
	botao.add_theme_color_override("font_pressed_color", COR_OURO)
	botao.add_theme_color_override("font_disabled_color", Color(0.55, 0.56, 0.6, 0.8))
	return botao


## Overlay discreto de Fim de Jogo (Solo 0 HP / Co-op os dois a 0 HP) com dois botões.
func _montar_overlay_game_over() -> void:
	_overlay_gameover = ColorRect.new()
	_overlay_gameover.name = "OverlayFimDeJogo"
	_overlay_gameover.color = Color(0.02, 0.02, 0.06, 0.6)
	_overlay_gameover.anchor_right = 1.0
	_overlay_gameover.anchor_bottom = 1.0
	_overlay_gameover.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_gameover.visible = false
	add_child(_overlay_gameover)

	var centro := CenterContainer.new()
	centro.anchor_right = 1.0
	centro.anchor_bottom = 1.0
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_gameover.add_child(centro)

	var painel := PanelContainer.new()
	painel.add_theme_stylebox_override("panel", _estilo_painel_modal())
	centro.add_child(painel)

	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 14)
	painel.add_child(caixa)

	_label_gameover_titulo = _criar_label("Fim de Jogo", 42, Color(1.0, 0.55, 0.45), 6)
	_label_gameover_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(_label_gameover_titulo)

	var dica := _criar_label("Enter/Espaço: voltar ao Checkpoint", 15, COR_TEXTO_SUAVE)
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(dica)

	_criar_botao_gameover("Voltar ao Checkpoint", "BotaoVoltarCheckpoint", _on_botao_gameover_voltar, caixa)
	_criar_botao_gameover("Reiniciar fase", "BotaoReiniciarFase", _on_botao_reiniciar, caixa)


func _criar_botao_gameover(texto: String, nome: String, retorno: Callable, pai: Node) -> void:
	var botao := _criar_botao(texto, 280.0)
	botao.name = nome
	botao.pressed.connect(retorno)
	pai.add_child(botao)


func _on_botao_gameover_voltar() -> void:
	voltar_checkpoint_solicitado.emit()


func _on_botao_modo() -> void:
	alternar_modo_solicitado.emit()


func _on_botao_reiniciar() -> void:
	reiniciar_solicitado.emit()


# --- Card central de recompensa (baús) -----------------------------------------------------------

func _montar_card_recompensa() -> void:
	_card_wrap = CenterContainer.new()
	_card_wrap.name = "CardRecompensa"
	_card_wrap.anchor_left = 0.0
	_card_wrap.anchor_right = 1.0
	_card_wrap.anchor_top = 0.0
	_card_wrap.anchor_bottom = 1.0
	_card_wrap.offset_top = -44.0
	_card_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_wrap.visible = false
	add_child(_card_wrap)
	_card = PanelContainer.new()
	var estilo: StyleBoxFlat = estilo_painel(Color(0.07, 0.09, 0.17, 0.95), COR_OURO, 18, 3)
	estilo.content_margin_left = 30.0
	estilo.content_margin_right = 30.0
	estilo.content_margin_top = 16.0
	estilo.content_margin_bottom = 16.0
	_card.add_theme_stylebox_override("panel", estilo)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_wrap.add_child(_card)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 14)
	linha.alignment = BoxContainer.ALIGNMENT_CENTER
	_card.add_child(linha)
	_card_icone = HudIcone.new(Icone.MOEDA, COR_OURO, 44.0)
	_card_icone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(_card_icone)
	_card_label = _criar_label("", 34, COR_OURO, 8)
	linha.add_child(_card_label)


## Card central de recompensa (ex.: "+20 Coins!", "Poção de Cura!"): entra com pop, segura e some.
func mostrar_card_recompensa(texto: String, icone: int = -1, duracao: float = 1.2) -> void:
	if _card == null:
		return
	if _card_tween != null and _card_tween.is_valid():
		_card_tween.kill()
	_card_label.text = texto
	_card_icone.visible = icone >= 0
	if icone >= 0:
		_card_icone.tipo = icone
		_card_icone.queue_redraw()
	_card_wrap.visible = true
	_card.modulate.a = 0.0
	_card.scale = Vector2.ONE * 0.82
	_card.pivot_offset = _card.get_combined_minimum_size() * 0.5
	_card_tween = create_tween()
	_card_tween.set_parallel(true)
	_card_tween.tween_property(_card, "modulate:a", 1.0, 0.14).set_ease(Tween.EASE_OUT)
	_card_tween.tween_property(_card, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_card_tween.tween_property(_card, "modulate:a", 0.0, 0.26).set_delay(maxf(duracao, 0.15)).set_ease(Tween.EASE_IN)
	_card_tween.chain().tween_callback(func() -> void: _card_wrap.visible = false)


# --- Ícones vetoriais desenhados em código -------------------------------------------------------

class HudIcone extends Control:
	var tipo: int = ArenaHud.Icone.CRISTAL
	var cor: Color = Color.WHITE
	var apagado: bool = false

	func _init(t: int = ArenaHud.Icone.CRISTAL, c: Color = Color.WHITE, tam: float = 26.0) -> void:
		tipo = t
		cor = c
		custom_minimum_size = Vector2(tam, tam)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		desenhar(self, tipo, size * 0.5, minf(size.x, size.y), cor, apagado)

	static func _pontos_coracao(centro: Vector2, raio: float) -> PackedVector2Array:
		var pontos := PackedVector2Array()
		var n: int = 24
		var escala: float = raio / 16.0
		for k: int in range(n):
			var t: float = TAU * float(k) / float(n)
			var x: float = 16.0 * pow(sin(t), 3.0)
			var y: float = -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
			pontos.append(centro + Vector2(x, y - 2.5) * escala)
		return pontos

	## Desenha o ícone `tipo_ic` centrado em `centro` com diâmetro `tam` no CanvasItem `ci` (durante _draw).
	static func desenhar(ci: CanvasItem, tipo_ic: int, centro: Vector2, tam: float, cor: Color, apagado: bool = false) -> void:
		var r: float = tam * 0.5
		var c: Color = Color(cor.r * 0.45, cor.g * 0.45, cor.b * 0.45, 0.85) if apagado else cor
		match tipo_ic:
			ArenaHud.Icone.FRASCO:
				# Cortiça, gargalo, corpo escuro e líquido esmeralda.
				ci.draw_rect(Rect2(centro + Vector2(-r * 0.18, -r * 0.95), Vector2(r * 0.36, r * 0.34)), Color(0.74, 0.56, 0.34))
				ci.draw_rect(Rect2(centro + Vector2(-r * 0.14, -r * 0.62), Vector2(r * 0.28, r * 0.3)), Color(0.72, 0.82, 0.9, 0.85))
				ci.draw_circle(centro + Vector2(0.0, r * 0.2), r * 0.66, Color(0.12, 0.17, 0.27, 0.95))
				ci.draw_circle(centro + Vector2(0.0, r * 0.26), r * 0.48, Color(0.42, 0.56, 0.5, 0.85) if apagado else Color(0.22, 0.88, 0.52))
				ci.draw_circle(centro + Vector2(-r * 0.18, r * 0.08), r * 0.14, Color(1.0, 1.0, 1.0, 0.6 if not apagado else 0.25))
				ci.draw_arc(centro + Vector2(0.0, r * 0.2), r * 0.66, 0.0, TAU, 22, Color(0.88, 0.95, 1.0, 0.8), 1.6, true)
			ArenaHud.Icone.CRISTAL:
				ci.draw_colored_polygon(PackedVector2Array([
					centro + Vector2(0.0, -r * 0.95), centro + Vector2(r * 0.62, -r * 0.05),
					centro + Vector2(0.0, r * 0.95), centro + Vector2(-r * 0.62, -r * 0.05)]), c)
				ci.draw_colored_polygon(PackedVector2Array([
					centro + Vector2(0.0, -r * 0.95), centro + Vector2(r * 0.62, -r * 0.05),
					centro + Vector2(0.0, r * 0.05)]), Color(1.0, 0.96, 0.75, 0.9))
				ci.draw_colored_polygon(PackedVector2Array([
					centro + Vector2(0.0, -r * 0.95), centro + Vector2(-r * 0.62, -r * 0.05),
					centro + Vector2(0.0, r * 0.05)]), Color(1.0, 0.65, 0.12, 0.85))
				var borda := PackedVector2Array([
					centro + Vector2(0.0, -r * 0.95), centro + Vector2(r * 0.62, -r * 0.05),
					centro + Vector2(0.0, r * 0.95), centro + Vector2(-r * 0.62, -r * 0.05),
					centro + Vector2(0.0, -r * 0.95)])
				ci.draw_polyline(borda, Color(0.45, 0.25, 0.03, 0.8), 1.4, true)
			ArenaHud.Icone.CORACAO:
				var pts: PackedVector2Array = _pontos_coracao(centro, r * 1.05)
				ci.draw_colored_polygon(pts, c)
				var cont: PackedVector2Array = pts.duplicate()
				cont.append(pts[0])
				ci.draw_polyline(cont, Color(0.3, 0.04, 0.08, 0.95), 1.6, true)
			ArenaHud.Icone.CORACAO_PARTIDO:
				var pts2: PackedVector2Array = _pontos_coracao(centro, r * 1.05)
				ci.draw_colored_polygon(pts2, Color(0.62, 0.36, 0.42, 0.9))
				var cont2: PackedVector2Array = pts2.duplicate()
				cont2.append(pts2[0])
				ci.draw_polyline(cont2, Color(0.32, 0.12, 0.16, 0.95), 1.5, true)
				# Rachadura em zigue-zague no meio.
				ci.draw_polyline(PackedVector2Array([
					centro + Vector2(0.0, -r * 0.55), centro + Vector2(-r * 0.18, -r * 0.12),
					centro + Vector2(r * 0.14, r * 0.12), centro + Vector2(-r * 0.08, r * 0.6)]),
					Color(0.12, 0.05, 0.08, 0.95), 2.0, true)
			ArenaHud.Icone.PRISMA:
				var topo := centro + Vector2(0.0, -r * 0.92)
				var esq := centro + Vector2(-r * 0.88, r * 0.72)
				var dir := centro + Vector2(r * 0.88, r * 0.72)
				ci.draw_colored_polygon(PackedVector2Array([topo, centro, esq]), Color(0.28, 0.82, 1.0))
				ci.draw_colored_polygon(PackedVector2Array([topo, dir, centro]), Color(0.68, 0.55, 1.0))
				ci.draw_colored_polygon(PackedVector2Array([esq, centro, dir]), Color(1.0, 0.8, 0.36))
				ci.draw_polyline(PackedVector2Array([topo, dir, esq, topo]), Color(1.0, 1.0, 1.0, 0.95), 1.6, true)
			ArenaHud.Icone.DASH:
				# Duas setas ">>" de impulso.
				for k: int in range(2):
					var ox: float = (float(k) - 0.5) * r * 0.75
					var seta := PackedVector2Array([
						centro + Vector2(ox - r * 0.28, -r * 0.6), centro + Vector2(ox + r * 0.22, 0.0),
						centro + Vector2(ox - r * 0.28, r * 0.6), centro + Vector2(ox - r * 0.02, r * 0.6),
						centro + Vector2(ox + r * 0.48, 0.0), centro + Vector2(ox - r * 0.02, -r * 0.6)])
					ci.draw_colored_polygon(seta, c)
			ArenaHud.Icone.ESPADA:
				ci.draw_colored_polygon(PackedVector2Array([
					centro + Vector2(0.0, -r * 0.98), centro + Vector2(r * 0.22, -r * 0.6),
					centro + Vector2(r * 0.18, r * 0.28), centro + Vector2(-r * 0.18, r * 0.28),
					centro + Vector2(-r * 0.22, -r * 0.6)]), Color(0.82, 0.94, 1.0))
				ci.draw_line(centro + Vector2(0.0, -r * 0.85), centro + Vector2(0.0, r * 0.2), Color(1.0, 1.0, 1.0, 0.85), 1.4, true)
				ci.draw_rect(Rect2(centro + Vector2(-r * 0.45, r * 0.26), Vector2(r * 0.9, r * 0.16)), Color(1.0, 0.82, 0.38))
				ci.draw_rect(Rect2(centro + Vector2(-r * 0.1, r * 0.42), Vector2(r * 0.2, r * 0.42)), Color(0.68, 0.46, 0.26))
			ArenaHud.Icone.MACHADO:
				ci.draw_line(centro + Vector2(-r * 0.42, r * 0.78), centro + Vector2(r * 0.18, -r * 0.5), Color(0.66, 0.44, 0.24), maxf(r * 0.18, 2.0), true)
				ci.draw_colored_polygon(PackedVector2Array([
					centro + Vector2(r * 0.02, -r * 0.85), centro + Vector2(r * 0.82, -r * 0.5),
					centro + Vector2(r * 0.62, r * 0.12), centro + Vector2(r * 0.02, -r * 0.2)]), c)
				ci.draw_polyline(PackedVector2Array([
					centro + Vector2(r * 0.82, -r * 0.5), centro + Vector2(r * 0.62, r * 0.12)]), Color(1.0, 1.0, 1.0, 0.8), 1.6, true)
			ArenaHud.Icone.COROA:
				# Três lâminas de cristal da Coroa/Orbe da Lyra.
				var cores: Array[Color] = [Color(0.42, 0.86, 1.0), Color(0.72, 0.55, 1.0), Color(0.36, 0.7, 1.0)]
				for k: int in range(3):
					var ang: float = (-0.85 + 0.85 * float(k))
					var dir_v := Vector2(sin(ang), -cos(ang))
					var perp := Vector2(dir_v.y, -dir_v.x)
					var base: Vector2 = centro + Vector2(0.0, r * 0.72)
					var ponta: Vector2 = base + dir_v * r * 1.55
					ci.draw_colored_polygon(PackedVector2Array([base + perp * r * 0.22, ponta, base - perp * r * 0.22]), cores[k])
			ArenaHud.Icone.RAIO:
				ci.draw_colored_polygon(PackedVector2Array([
					centro + Vector2(r * 0.25, -r * 0.98), centro + Vector2(-r * 0.5, r * 0.08),
					centro + Vector2(-r * 0.05, r * 0.08), centro + Vector2(-r * 0.28, r * 0.98),
					centro + Vector2(r * 0.55, -r * 0.16), centro + Vector2(r * 0.08, -r * 0.16)]), c)
			ArenaHud.Icone.TOTEM:
				ci.draw_rect(Rect2(centro + Vector2(-r * 0.32, -r * 0.2), Vector2(r * 0.64, r * 1.0)), Color(0.62, 0.64, 0.7))
				ci.draw_colored_polygon(PackedVector2Array([
					centro + Vector2(0.0, -r * 0.98), centro + Vector2(r * 0.28, -r * 0.45),
					centro + Vector2(0.0, -r * 0.08), centro + Vector2(-r * 0.28, -r * 0.45)]), c)
			ArenaHud.Icone.MOEDA:
				# Moeda redonda dourada: aro, face clara e cinzel central.
				ci.draw_circle(centro, r * 0.94, Color(0.74, 0.48, 0.1, 0.95))
				ci.draw_circle(centro, r * 0.84, c)
				ci.draw_arc(centro, r * 0.68, 0.0, TAU, 24, Color(0.95, 0.72, 0.22, 0.95), maxf(r * 0.1, 1.2), true)
				ci.draw_circle(centro, r * 0.42, Color(1.0, 0.93, 0.62, 0.9))
				ci.draw_rect(Rect2(centro + Vector2(-r * 0.1, -r * 0.32), Vector2(r * 0.2, r * 0.64)), Color(0.72, 0.46, 0.08, 0.9))
				ci.draw_circle(centro + Vector2(-r * 0.34, -r * 0.32), r * 0.14, Color(1.0, 0.98, 0.86, 0.85))
			ArenaHud.Icone.ORBE:
				# Esfera mágica da Lyra: núcleo redondo, halo e duas partículas em órbita.
				ci.draw_circle(centro, r * 0.7, Color(c.r, c.g, c.b, 0.28))
				ci.draw_circle(centro, r * 0.5, c)
				ci.draw_circle(centro + Vector2(-r * 0.16, -r * 0.18), r * 0.18, Color(1.0, 1.0, 1.0, 0.85))
				ci.draw_arc(centro, r * 0.86, -0.5, 1.2, 14, Color(1.0, 1.0, 1.0, 0.75), 1.6, true)
				ci.draw_circle(centro + Vector2(r * 0.72, -r * 0.42), r * 0.12, Color(1.0, 0.9, 0.55))
				ci.draw_circle(centro + Vector2(-r * 0.74, r * 0.4), r * 0.1, Color(0.8, 0.95, 1.0))
			ArenaHud.Icone.IMPACTO:
				# Pisada Pesada: pé cravando no chão com três ondas de choque subindo/abrindo.
				ci.draw_colored_polygon(PackedVector2Array([
					centro + Vector2(-r * 0.16, -r * 0.9), centro + Vector2(r * 0.16, -r * 0.9),
					centro + Vector2(r * 0.26, r * 0.05), centro + Vector2(-r * 0.26, r * 0.05)]), c)
				for k: int in range(3):
					var raio_onda: float = r * (0.36 + 0.28 * float(k))
					var alfa: float = 0.95 - 0.26 * float(k)
					ci.draw_arc(centro + Vector2(0.0, r * 0.3), raio_onda, 0.18, PI - 0.18, 14, Color(c.r, c.g, c.b, alfa), maxf(r * 0.14, 1.4), true)
			ArenaHud.Icone.CHAVE:
				ci.draw_arc(centro + Vector2(-r * 0.48, 0.0), r * 0.34, 0.0, TAU, 18, c, maxf(r * 0.2, 1.6), true)
				ci.draw_line(centro + Vector2(-r * 0.14, 0.0), centro + Vector2(r * 0.86, 0.0), c, maxf(r * 0.2, 1.6), true)
				ci.draw_rect(Rect2(centro + Vector2(r * 0.44, 0.0), Vector2(r * 0.16, r * 0.38)), c)
				ci.draw_rect(Rect2(centro + Vector2(r * 0.72, 0.0), Vector2(r * 0.16, r * 0.3)), c)
			ArenaHud.Icone.SOM, ArenaHud.Icone.SOM_MUDO:
				ci.draw_colored_polygon(PackedVector2Array([
					centro + Vector2(-r * 0.85, -r * 0.3), centro + Vector2(-r * 0.45, -r * 0.3),
					centro + Vector2(0.0, -r * 0.72), centro + Vector2(0.0, r * 0.72),
					centro + Vector2(-r * 0.45, r * 0.3), centro + Vector2(-r * 0.85, r * 0.3)]), c)
				if tipo_ic == ArenaHud.Icone.SOM:
					ci.draw_arc(centro + Vector2(r * 0.1, 0.0), r * 0.55, -0.9, 0.9, 10, c, 1.8, true)
				else:
					ci.draw_line(centro + Vector2(r * 0.28, -r * 0.35), centro + Vector2(r * 0.82, r * 0.35), c, 2.0, true)
					ci.draw_line(centro + Vector2(r * 0.82, -r * 0.35), centro + Vector2(r * 0.28, r * 0.35), c, 2.0, true)


# --- Corações (com pulso ao curar e tremor ao tomar dano) ---------------------------------------

class VidasDisplay extends Control:
	var _linhas: Array = []
	var _hp_anterior: Dictionary = {}
	var _tremor: Dictionary = {}
	var _pulso: Dictionary = {}
	var _tempo: float = 0.0

	func _ready() -> void:
		set_process(true)

	func definir(lista: Array) -> void:
		for dados: Variant in lista:
			var d: Dictionary = dados as Dictionary
			var nome: String = str(d.get("nome", ""))
			var hp: int = int(d.get("hp", 0))
			if _hp_anterior.has(nome):
				var antes: int = int(_hp_anterior[nome])
				if hp < antes:
					_tremor[nome] = 0.45
				elif hp > antes:
					_pulso[nome] = 0.5
			_hp_anterior[nome] = hp
		_linhas = lista
		queue_redraw()

	func linhas() -> Array:
		return _linhas

	func _process(delta: float) -> void:
		var ativo: bool = not _tremor.is_empty() or not _pulso.is_empty()
		if not ativo:
			return
		_tempo += delta
		for chave: Variant in _tremor.keys():
			var v: float = maxf(0.0, float(_tremor[chave]) - delta)
			if v <= 0.0:
				_tremor.erase(chave)
			else:
				_tremor[chave] = v
		for chave: Variant in _pulso.keys():
			var v2: float = maxf(0.0, float(_pulso[chave]) - delta)
			if v2 <= 0.0:
				_pulso.erase(chave)
			else:
				_pulso[chave] = v2
		queue_redraw()

	func _draw() -> void:
		var fonte: Font = get_theme_default_font()
		if fonte == null:
			return
		# Co-op (2 fileiras) usa corações e texto menores para as duas vidas caberem compactas.
		var compacto: bool = _linhas.size() > 1
		var tam_fonte: int = 13 if compacto else 16
		var raio: float = 8.5 if compacto else 11.0
		var passo: float = 19.5 if compacto else 25.0
		var altura_linha: float = 23.0 if compacto else 30.0
		for i: int in range(_linhas.size()):
			var dados: Dictionary = _linhas[i]
			var hp: int = int(dados.get("hp", 0))
			var max_hp: int = maxi(int(dados.get("max_hp", 0)), 0)
			var em_bolha: bool = bool(dados.get("bolha", false))
			var nome: String = str(dados.get("nome", ""))
			var y: float = (13.0 if compacto else 17.0) + altura_linha * float(i)
			var desloc: float = 0.0
			var escala: float = 1.0
			if _tremor.has(nome):
				var peso_t: float = float(_tremor[nome]) / 0.45
				desloc = sin(_tempo * 60.0 + float(i)) * 5.0 * peso_t
			if _pulso.has(nome):
				var peso_p: float = float(_pulso[nome]) / 0.5
				escala = 1.0 + 0.22 * sin(peso_p * PI)
			var largura_coracoes: float = passo * float(max_hp)
			var coracoes_esq: float = size.x - largura_coracoes + desloc
			if nome != "":
				# Nome colado à esquerda da própria fileira de corações (alinhado à direita dela).
				var largura_nome: float = maxf(coracoes_esq - 12.0, 24.0)
				var pos_nome := Vector2(0.0, y + 5.0)
				draw_string_outline(fonte, pos_nome, nome, HORIZONTAL_ALIGNMENT_RIGHT, largura_nome, tam_fonte, 5, Color(0.02, 0.02, 0.06, 0.95))
				draw_string(fonte, pos_nome, nome, HORIZONTAL_ALIGNMENT_RIGHT, largura_nome, tam_fonte, ArenaHud.COR_TEXTO)
			for c: int in range(max_hp):
				var cx: float = size.x - passo * float(max_hp - c) + passo * 0.5 + desloc
				_desenhar_coracao(Vector2(cx, y), raio * escala, c < hp, em_bolha)

	func _desenhar_coracao(centro: Vector2, raio: float, cheio: bool, bolha: bool) -> void:
		var pontos: PackedVector2Array = HudIcone._pontos_coracao(centro, raio)
		var preenchimento: Color
		var contorno: Color
		if cheio:
			preenchimento = Color(0.94, 0.22, 0.3, 1.0)
			contorno = Color(0.32, 0.04, 0.08, 1.0)
		elif bolha:
			preenchimento = Color(0.25, 0.5, 0.65, 0.55)
			contorno = Color(0.65, 0.9, 1.0, 0.9)
		else:
			preenchimento = Color(0.14, 0.11, 0.14, 0.8)
			contorno = Color(0.62, 0.58, 0.62, 0.85)
		draw_colored_polygon(pontos, preenchimento)
		if cheio:
			# Brilho discreto no lóbulo esquerdo.
			draw_circle(centro + Vector2(-raio * 0.36, -raio * 0.28), raio * 0.22, Color(1.0, 0.72, 0.74, 0.65))
		var borda := PackedVector2Array(pontos)
		borda.append(pontos[0])
		draw_polyline(borda, contorno, 2.0, true)


# --- Slot de habilidade compacto com barra de cooldown -----------------------------------------

class SlotHabilidade extends Control:
	var jogador: String = ""
	var rotulo: String = ""
	var tecla: String = ""
	var icone: int = ArenaHud.Icone.MACHADO
	var cor: Color = Color.WHITE
	var cd: float = 0.0
	var cd_total: float = 1.0
	var _cd_mostrado: float = -99.0
	## Micro-rótulo com o nome do herói: só no Co-op (no Solo o herói é único e o nome repetiria).
	var mostrar_nome: bool = false
	var _fundo: StyleBoxFlat
	var _borda: StyleBoxFlat
	var _tecla_estilo: StyleBoxFlat

	func _init() -> void:
		custom_minimum_size = Vector2(112.0, 46.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fundo = ArenaHud.estilo_painel(Color(0.05, 0.065, 0.13, 0.92), ArenaHud.COR_BORDA, 10, 2)
		_fundo.content_margin_left = 0.0
		_fundo.content_margin_right = 0.0
		_fundo.content_margin_top = 0.0
		_fundo.content_margin_bottom = 0.0
		_fundo.shadow_size = 2
		_fundo.shadow_offset = Vector2(0.0, 1.0)
		_borda = _fundo.duplicate() as StyleBoxFlat
		_borda.border_color = Color(1.0, 0.84, 0.48, 0.95)
		_tecla_estilo = StyleBoxFlat.new()
		_tecla_estilo.bg_color = ArenaHud.COR_OURO
		_tecla_estilo.set_corner_radius_all(4)
		_tecla_estilo.border_color = Color(0.3, 0.2, 0.05, 0.9)
		_tecla_estilo.set_border_width_all(1)

	## Variante compacta para o Co-op (dois heróis lado a lado na base, com o nome em cada slot).
	func definir_compacto(compacto: bool) -> void:
		mostrar_nome = compacto
		custom_minimum_size = Vector2(100.0, 42.0) if compacto else Vector2(112.0, 46.0)
		queue_redraw()

	func atualizar() -> void:
		if absf(cd - _cd_mostrado) > 0.03 or cd <= 0.001 or _cd_mostrado <= 0.001:
			_cd_mostrado = cd
			queue_redraw()

	func _draw() -> void:
		var fonte: Font = get_theme_default_font()
		if fonte == null:
			return
		draw_style_box(_fundo, Rect2(Vector2(1.0, 3.0), size - Vector2(2.0, 4.0)))
		var pronto: bool = cd <= 0.001
		_borda.border_color = Color(1.0, 0.84, 0.48, 0.95) if pronto else Color(0.72, 0.76, 0.86, 0.85)
		draw_style_box(_borda, Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0)))
		# Ícone distinto à esquerda e rótulo curto ao lado (sem cortes).
		HudIcone.desenhar(self, icone, Vector2(19.0, size.y * 0.5 - 2.0), 22.0, cor if pronto else Color(0.72, 0.74, 0.8), not pronto)
		if mostrar_nome:
			draw_string(fonte, Vector2(34.0, 11.0), jogador.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 52.0, 8, Color(cor.r, cor.g, cor.b, 0.92))
			draw_string(fonte, Vector2(34.0, 26.0), rotulo, HORIZONTAL_ALIGNMENT_LEFT, 72.0, 12, ArenaHud.COR_TEXTO)
		else:
			draw_string(fonte, Vector2(34.0, size.y * 0.5 + 2.0), rotulo, HORIZONTAL_ALIGNMENT_LEFT, 72.0, 13, ArenaHud.COR_TEXTO)
		# Badge da tecla no canto superior direito.
		if not tecla.is_empty():
			var tam_tecla: int = 9
			var largura_txt: float = fonte.get_string_size(tecla, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tam_tecla).x
			var w: float = maxf(largura_txt + 8.0, 16.0)
			var rect_tecla := Rect2(size.x - w - 5.0, 4.0, w, 13.0)
			draw_style_box(_tecla_estilo, rect_tecla)
			draw_string(fonte, Vector2(rect_tecla.position.x + 4.0, rect_tecla.position.y + 10.0), tecla, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tam_tecla, Color(0.12, 0.08, 0.02))
		# Barra de cooldown fina na base: cheia quando pronta, esvaziando em laranja na recarga.
		var barra := Rect2(34.0, size.y - 14.0, size.x - 42.0, 5.0)
		draw_rect(barra, Color(0.02, 0.03, 0.06, 0.85), true)
		var fracao: float = 1.0 - clampf(cd / maxf(cd_total, 0.01), 0.0, 1.0)
		if fracao > 0.001:
			var cor_barra: Color = Color(0.55, 0.93, 0.62) if pronto else Color(0.98, 0.64, 0.3)
			draw_rect(Rect2(barra.position, Vector2(barra.size.x * fracao, barra.size.y)), cor_barra, true)
		if not pronto:
			draw_string(fonte, Vector2(0.0, 25.0), "%.1fs" % cd, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 6.0, 9, Color(1.0, 0.78, 0.5))
