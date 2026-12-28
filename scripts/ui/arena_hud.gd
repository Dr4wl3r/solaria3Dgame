class_name ArenaHud
extends CanvasLayer
## HUD provisória da arena: Prismas, cooldowns, Totens de Solária, botão de modo e tela de vitória.

signal alternar_modo_solicitado
signal reiniciar_solicitado

const TECLAS: Dictionary = {
	1: {"ataque": "F", "especial": "G", "interacao": "E", "caixa": "E"},
	2: {"ataque": "K", "especial": "L", "interacao": "J", "caixa": "", "levitar": "J", "sobe": "I", "desce": "U"},
}
## Modo Solo (Linki): Clique Esq./J = corte de espada, Clique Dir./K = Chuva de Raios, E = Totens, F = agarrar caixa.
const TECLAS_SOLO: Dictionary = {"ataque": "Clique Esq/J", "especial": "Seg. Clique Dir/K", "interacao": "E", "caixa": "F"}

var _label_prismas: Label
var _label_habilidades: Label
var _botao_modo: Button
var _overlay: ColorRect
var _label_vitoria_nome: Label
var _modo_solo: bool = false
var _total_prismas: int = 0


func _ready() -> void:
	layer = 10
	_label_prismas = _criar_label(Vector2(16.0, 12.0), 24)
	_label_habilidades = _criar_label(Vector2(16.0, 46.0), 15)
	# Largura ancorada (não passa por baixo do botão de modo) com quebra de linha para nunca cortar na borda.
	_label_habilidades.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label_habilidades.anchor_right = 1.0
	_label_habilidades.offset_left = 16.0
	_label_habilidades.offset_right = -320.0
	_label_habilidades.offset_top = 46.0
	_label_habilidades.offset_bottom = 110.0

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
	definir_prismas(0)


func configurar_modo(modo_solo: bool, total_prismas: int) -> void:
	_modo_solo = modo_solo
	_total_prismas = total_prismas
	if _botao_modo != null:
		_botao_modo.text = "Modo: Solo (Linki) [Tab]" if modo_solo else "Modo: Co-op [Tab]"
	definir_prismas(0)


func definir_prismas(coletados: int) -> void:
	if _label_prismas != null:
		_label_prismas.text = "Prismas: %d/%d" % [coletados, _total_prismas]


func definir_habilidades(texto: String) -> void:
	if _label_habilidades != null:
		_label_habilidades.text = texto


func mostrar_vitoria(nome_cristal: String) -> void:
	_label_vitoria_nome.text = "Você obteve o %s!" % nome_cristal
	_overlay.visible = true


func get_texto_modo() -> String:
	return _botao_modo.text if _botao_modo != null else ""


func get_texto_habilidades() -> String:
	return _label_habilidades.text if _label_habilidades != null else ""


func get_texto_prismas() -> String:
	return _label_prismas.text if _label_prismas != null else ""


func get_texto_vitoria() -> String:
	return _label_vitoria_nome.text if _label_vitoria_nome != null else ""


func is_vitoria_visivel() -> bool:
	return _overlay != null and _overlay.visible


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


func _on_botao_modo() -> void:
	alternar_modo_solicitado.emit()


func _on_botao_reiniciar() -> void:
	reiniciar_solicitado.emit()
