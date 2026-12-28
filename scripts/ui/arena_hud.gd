class_name ArenaHud
extends CanvasLayer
## HUD provisória da arena: Prismas, cooldowns, Totens de Solária, botão de modo e tela de vitória.

signal alternar_modo_solicitado
signal reiniciar_solicitado
signal voltar_checkpoint_solicitado

const TECLAS: Dictionary = {
	1: {"ataque": "F", "especial": "G", "interacao": "E", "caixa": "E"},
	2: {"ataque": "K", "especial": "L", "interacao": "J", "caixa": "", "levitar": "J", "sobe": "I", "desce": "U"},
}
## Modo Solo (Linki): Clique Esq./J = corte de espada, Clique Dir./K = Chuva de Raios, E = Totens, F = agarrar caixa.
const TECLAS_SOLO: Dictionary = {"ataque": "Clique Esq/J", "especial": "Seg. Clique Dir/K", "interacao": "E", "caixa": "F"}

var _label_prismas: Label
var _label_economia: Label
var _label_habilidades: Label
var _vidas: VidasDisplay
var _botao_modo: Button
var _overlay: ColorRect
var _overlay_gameover: ColorRect
var _label_gameover_titulo: Label
var _botao_gameover_voltar: Button
var _label_vitoria_nome: Label
var _modo_solo: bool = false
var _total_prismas: int = 0


func _ready() -> void:
	layer = 10
	_label_prismas = _criar_label(Vector2(16.0, 12.0), 24)
	# Economia compacta: Lascas de Sol, Poções (com atalho) e Estilhaços, à esquerda dos corações.
	_label_economia = _criar_label(Vector2(16.0, 46.0), 16)
	_label_economia.add_theme_color_override("font_color", Color(1.0, 0.93, 0.72, 0.98))
	_label_economia.anchor_right = 1.0
	_label_economia.offset_left = 16.0
	_label_economia.offset_right = -320.0
	_label_economia.offset_top = 46.0
	_label_economia.offset_bottom = 68.0
	_label_economia.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_label_habilidades = _criar_label(Vector2(16.0, 76.0), 15)
	# Largura ancorada (não passa por baixo do botão de modo) com quebra de linha para nunca cortar na borda.
	_label_habilidades.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label_habilidades.anchor_right = 1.0
	_label_habilidades.offset_left = 16.0
	_label_habilidades.offset_right = -320.0
	_label_habilidades.offset_top = 76.0
	_label_habilidades.offset_bottom = 150.0

	# Corações compactos logo abaixo do botão de modo, ancorados à direita (nunca cortam na borda).
	_vidas = VidasDisplay.new()
	_vidas.name = "Vidas"
	_vidas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vidas.anchor_left = 1.0
	_vidas.anchor_right = 1.0
	_vidas.offset_left = -300.0
	_vidas.offset_right = -16.0
	_vidas.offset_top = 56.0
	_vidas.offset_bottom = 112.0
	add_child(_vidas)

	_botao_modo = Button.new()
	_botao_modo.name = "BotaoModo"
	_botao_modo.focus_mode = Control.FOCUS_NONE
	_botao_modo.anchor_left = 1.0
	_botao_modo.anchor_right = 1.0
	_botao_modo.offset_left = -300.0
	_botao_modo.offset_right = -16.0
	_botao_modo.offset_top = 12.0
	_botao_modo.offset_bottom = 48.0
	_botao_modo.text = "Modo: Co-op [Tab]"
	_botao_modo.pressed.connect(_on_botao_modo)
	add_child(_botao_modo)

	_montar_overlay()
	_montar_overlay_game_over()
	definir_prismas(0)
	GameState.lascas_alteradas.connect(_on_lascas_alteradas)
	GameState.pocoes_alteradas.connect(_on_pocoes_alteradas)
	GameState.estilhacos_alterados.connect(_on_estilhacos_alterados)
	_atualizar_economia()


func configurar_modo(modo_solo: bool, total_prismas: int) -> void:
	_modo_solo = modo_solo
	_total_prismas = total_prismas
	if _botao_modo != null:
		_botao_modo.text = "Modo: Solo (Linki) [Tab]" if modo_solo else "Modo: Co-op [Tab]"
	definir_prismas(0)
	_atualizar_economia()


func definir_prismas(coletados: int) -> void:
	if _label_prismas != null:
		_label_prismas.text = "Prismas: %d/%d" % [coletados, _total_prismas]


func definir_habilidades(texto: String) -> void:
	if _label_habilidades != null:
		_label_habilidades.text = texto


## linhas: [{nome: String, hp: int, max_hp: int, bolha: bool}] — Bram em cima, Lyra embaixo no Co-op.
func definir_vidas(linhas: Array) -> void:
	if _vidas != null:
		_vidas.definir(linhas)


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
	return _botao_modo.text if _botao_modo != null else ""


func get_texto_habilidades() -> String:
	return _label_habilidades.text if _label_habilidades != null else ""


func get_texto_prismas() -> String:
	return _label_prismas.text if _label_prismas != null else ""


func get_texto_economia() -> String:
	return _label_economia.text if _label_economia != null else ""


func _atualizar_economia() -> void:
	if _label_economia == null:
		return
	var atalho: String = "[Q]" if _modo_solo else "[Q]/[P]"
	var partes := PackedStringArray()
	partes.append("Lascas: %d" % GameState.lascas_de_sol)
	partes.append("Poções: %d/%d %s" % [GameState.pocoes, GameState.max_pocoes, atalho])
	if GameState.estilhacos_coracao > 0 or GameState.bonus_coracoes > 0:
		var texto_est: String = "Estilhaços: %d/%d" % [GameState.estilhacos_coracao, GameState.ESTILHACOS_POR_CORACAO]
		if GameState.bonus_coracoes > 0:
			texto_est += " (+%d máx.)" % GameState.bonus_coracoes
		partes.append(texto_est)
	_label_economia.text = " | ".join(partes)


func _on_lascas_alteradas(_lascas: int) -> void:
	_atualizar_economia()


func _on_pocoes_alteradas(_pocoes: int, _max_pocoes: int) -> void:
	_atualizar_economia()


func _on_estilhacos_alterados(_estilhacos: int, _bonus_coracoes: int) -> void:
	_atualizar_economia()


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


func _criar_label(posicao: Vector2, tamanho_fonte: int) -> Label:
	var label := Label.new()
	label.position = posicao
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", tamanho_fonte)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	label.add_theme_constant_override("outline_size", 6)
	add_child(label)
	return label


func _montar_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.name = "OverlayVitoria"
	_overlay.color = Color(0.0, 0.0, 0.0, 0.55)
	_overlay.anchor_right = 1.0
	_overlay.anchor_bottom = 1.0
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	add_child(_overlay)

	var centro := CenterContainer.new()
	centro.anchor_right = 1.0
	centro.anchor_bottom = 1.0
	_overlay.add_child(centro)

	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 14)
	centro.add_child(caixa)

	var titulo := Label.new()
	titulo.text = "Fase concluída!"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 36)
	caixa.add_child(titulo)

	_label_vitoria_nome = Label.new()
	_label_vitoria_nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_vitoria_nome.add_theme_font_size_override("font_size", 26)
	caixa.add_child(_label_vitoria_nome)

	var botao := Button.new()
	botao.name = "BotaoReiniciar"
	botao.text = "Reiniciar Arena"
	botao.custom_minimum_size = Vector2(220.0, 48.0)
	botao.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	botao.pressed.connect(_on_botao_reiniciar)
	caixa.add_child(botao)


## Overlay discreto de Fim de Jogo (Solo 0 HP / Co-op os dois a 0 HP) com dois botões.
func _montar_overlay_game_over() -> void:
	_overlay_gameover = ColorRect.new()
	_overlay_gameover.name = "OverlayFimDeJogo"
	_overlay_gameover.color = Color(0.0, 0.0, 0.0, 0.5)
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

	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 14)
	centro.add_child(caixa)

	_label_gameover_titulo = Label.new()
	_label_gameover_titulo.text = "Fim de Jogo"
	_label_gameover_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_gameover_titulo.add_theme_font_size_override("font_size", 40)
	_label_gameover_titulo.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_label_gameover_titulo.add_theme_constant_override("outline_size", 6)
	caixa.add_child(_label_gameover_titulo)

	var dica := Label.new()
	dica.text = "Enter/Espaço: voltar ao Checkpoint"
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dica.add_theme_font_size_override("font_size", 15)
	dica.add_theme_color_override("font_color", Color(0.85, 0.88, 0.92, 0.9))
	caixa.add_child(dica)

	_botao_gameover_voltar = Button.new()
	_botao_gameover_voltar.name = "BotaoVoltarCheckpoint"
	_botao_gameover_voltar.focus_mode = Control.FOCUS_NONE
	_botao_gameover_voltar.text = "Voltar ao Checkpoint"
	_botao_gameover_voltar.custom_minimum_size = Vector2(260.0, 48.0)
	_botao_gameover_voltar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_botao_gameover_voltar.pressed.connect(_on_botao_gameover_voltar)
	caixa.add_child(_botao_gameover_voltar)

	var botao_reiniciar := Button.new()
	botao_reiniciar.name = "BotaoReiniciarFase"
	botao_reiniciar.focus_mode = Control.FOCUS_NONE
	botao_reiniciar.text = "Reiniciar fase"
	botao_reiniciar.custom_minimum_size = Vector2(260.0, 48.0)
	botao_reiniciar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	botao_reiniciar.pressed.connect(_on_botao_reiniciar)
	caixa.add_child(botao_reiniciar)


func _on_botao_gameover_voltar() -> void:
	voltar_checkpoint_solicitado.emit()


func _on_botao_modo() -> void:
	alternar_modo_solicitado.emit()


func _on_botao_reiniciar() -> void:
	reiniciar_solicitado.emit()


## Desenha os corações (cheios/vazios) com nome curto por linha, sem depender de glifos especiais.
class VidasDisplay extends Control:
	var _linhas: Array = []

	func definir(lista: Array) -> void:
		_linhas = lista
		queue_redraw()

	func linhas() -> Array:
		return _linhas

	func _draw() -> void:
		var fonte: Font = get_theme_default_font()
		if fonte == null:
			return
		var tam_fonte: int = 16
		var raio: float = 9.0
		var passo: float = 22.0
		var altura_linha: float = 26.0
		for i in range(_linhas.size()):
			var dados: Dictionary = _linhas[i]
			var hp: int = int(dados.get("hp", 0))
			var max_hp: int = maxi(int(dados.get("max_hp", 0)), 0)
			var em_bolha: bool = bool(dados.get("bolha", false))
			var nome: String = str(dados.get("nome", ""))
			var y: float = 15.0 + altura_linha * float(i)
			if nome != "":
				draw_string_outline(fonte, Vector2(0.0, y + 5.0), nome, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tam_fonte, 5, Color(0.0, 0.0, 0.0, 0.9))
				draw_string(fonte, Vector2(0.0, y + 5.0), nome, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tam_fonte, Color(1.0, 1.0, 1.0, 0.95))
			for c in range(max_hp):
				var cx: float = size.x - passo * float(max_hp - c) + passo * 0.5
				_desenhar_coracao(Vector2(cx, y), raio, c < hp, em_bolha)

	func _desenhar_coracao(centro: Vector2, raio: float, cheio: bool, bolha: bool) -> void:
		var pontos := PackedVector2Array()
		var n: int = 24
		var escala: float = raio / 16.0
		for k in range(n):
			var t: float = TAU * float(k) / float(n)
			var x: float = 16.0 * pow(sin(t), 3.0)
			var y: float = -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
			pontos.append(centro + Vector2(x, y - 2.5) * escala)
		var preenchimento: Color
		var contorno: Color
		if cheio:
			preenchimento = Color(0.92, 0.22, 0.28, 1.0)
			contorno = Color(0.35, 0.05, 0.08, 1.0)
		elif bolha:
			preenchimento = Color(0.25, 0.5, 0.65, 0.55)
			contorno = Color(0.65, 0.9, 1.0, 0.9)
		else:
			preenchimento = Color(0.16, 0.12, 0.14, 0.75)
			contorno = Color(0.75, 0.7, 0.72, 0.85)
		draw_colored_polygon(pontos, preenchimento)
		var borda := PackedVector2Array(pontos)
		borda.append(pontos[0])
		draw_polyline(borda, contorno, 2.0, true)
