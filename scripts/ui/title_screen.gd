class_name TitleScreen
extends CanvasLayer
## Tela de entrada de Solária sobre a arena viva: título dourado/azul-noite e os botões
## "Jogar Co-op (Bram & Lyra)", "Jogar Solo (Linki)" e "Continuar" (só com save salvo).
## Quem decide o modo e recarrega a arena é a TestArena, ouvindo os sinais abaixo.

signal iniciar_coop_solicitado
signal iniciar_solo_solicitado
signal continuar_solicitado

const CAMINHO_SAVE: String = "user://solaria_save.json"

var _botao_continuar: Button
var _label_save: Label


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	var fundo := FundoTitulo.new()
	fundo.name = "Fundo"
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fundo)

	var centro := VBoxContainer.new()
	centro.name = "Conteudo"
	centro.anchor_left = 0.0
	centro.anchor_right = 1.0
	centro.anchor_top = 0.0
	centro.anchor_bottom = 1.0
	centro.alignment = BoxContainer.ALIGNMENT_CENTER
	centro.add_theme_constant_override("separation", 14)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centro)

	# Emblema do prisma (mesmo ícone vetorial do HUD) acima do título.
	var emblema := ArenaHud.HudIcone.new(ArenaHud.Icone.PRISMA, Color(1.0, 0.86, 0.45), 64.0)
	emblema.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	centro.add_child(emblema)

	var titulo := Label.new()
	titulo.name = "Titulo"
	titulo.text = "SOLÁRIA"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 96)
	titulo.add_theme_color_override("font_color", Color(1.0, 0.86, 0.46))
	titulo.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.14, 0.95))
	titulo.add_theme_constant_override("outline_size", 14)
	titulo.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.45))
	titulo.add_theme_constant_override("shadow_offset_x", 0)
	titulo.add_theme_constant_override("shadow_offset_y", 6)
	centro.add_child(titulo)

	var subtitulo := Label.new()
	subtitulo.text = "Reino de Solária  ·  As Seis Ilhas do Coração de Sol"
	subtitulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitulo.add_theme_font_size_override("font_size", 20)
	subtitulo.add_theme_color_override("font_color", Color(0.78, 0.88, 1.0))
	subtitulo.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.1, 0.9))
	subtitulo.add_theme_constant_override("outline_size", 6)
	centro.add_child(subtitulo)

	var espaco := Control.new()
	espaco.custom_minimum_size = Vector2(0.0, 26.0)
	centro.add_child(espaco)

	var botao_coop := _criar_botao("Jogar Co-op  ·  Bram & Lyra", true)
	botao_coop.name = "BotaoCoop"
	botao_coop.pressed.connect(_on_coop)
	centro.add_child(botao_coop)

	var botao_solo := _criar_botao("Jogar Solo  ·  Linki", false)
	botao_solo.name = "BotaoSolo"
	botao_solo.pressed.connect(_on_solo)
	centro.add_child(botao_solo)

	var tem_save: bool = FileAccess.file_exists(CAMINHO_SAVE)
	var texto_continuar: String = "Continuar"
	if tem_save:
		var modo: String = "Co-op" if GameState.modo_de_jogo != GameState.MODO_SOLO else "Solo"
		texto_continuar = "Continuar  ·  %s · %d Coins" % [modo, GameState.coins]
	_botao_continuar = _criar_botao(texto_continuar, false)
	_botao_continuar.name = "BotaoContinuar"
	_botao_continuar.disabled = not tem_save
	_botao_continuar.pressed.connect(_on_continuar)
	centro.add_child(_botao_continuar)

	_label_save = Label.new()
	_label_save.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_save.add_theme_font_size_override("font_size", 14)
	_label_save.add_theme_color_override("font_color", Color(0.72, 0.78, 0.9, 0.9))
	_label_save.text = "Progresso salvo encontrado em user://solaria_save.json" if tem_save else "Nenhum save ainda — escolha um modo para começar"
	centro.add_child(_label_save)

	# Rodapé com os controles principais.
	var rodape := Label.new()
	rodape.anchor_left = 0.0
	rodape.anchor_right = 1.0
	rodape.anchor_top = 1.0
	rodape.anchor_bottom = 1.0
	rodape.offset_top = -44.0
	rodape.offset_bottom = -14.0
	rodape.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rodape.add_theme_font_size_override("font_size", 14)
	rodape.add_theme_color_override("font_color", Color(0.86, 0.9, 0.98, 0.88))
	rodape.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.08, 0.9))
	rodape.add_theme_constant_override("outline_size", 5)
	rodape.text = "Co-op: WASD + F/G/E/Q + Shift/C (esquiva) + K/L/J/P + O / (esquiva)     Solo: WASD + Clique/J + Seg. Clique Direito/K + E + Shift/C     [M] som · [Tab] troca modo"
	add_child(rodape)


func _criar_botao(texto: String, destaque: bool) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.focus_mode = Control.FOCUS_NONE
	botao.custom_minimum_size = Vector2(520.0, 68.0)
	botao.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	botao.add_theme_font_size_override("font_size", 24)
	var fundo_normal: Color = Color(0.36, 0.27, 0.1, 0.94) if destaque else Color(0.1, 0.14, 0.28, 0.92)
	var fundo_hover: Color = Color(0.52, 0.39, 0.14, 0.98) if destaque else Color(0.18, 0.24, 0.44, 0.98)
	var fundo_press: Color = Color(0.26, 0.19, 0.07, 0.98) if destaque else Color(0.08, 0.11, 0.22, 0.98)
	botao.add_theme_stylebox_override("normal", ArenaHud.estilo_painel(fundo_normal, ArenaHud.COR_BORDA, 16, 2))
	botao.add_theme_stylebox_override("hover", ArenaHud.estilo_painel(fundo_hover, Color(1.0, 0.9, 0.6), 16, 3))
	botao.add_theme_stylebox_override("pressed", ArenaHud.estilo_painel(fundo_press, ArenaHud.COR_OURO, 16, 3))
	botao.add_theme_stylebox_override("focus", ArenaHud.estilo_painel(fundo_hover, ArenaHud.COR_OURO, 16, 2))
	botao.add_theme_stylebox_override("disabled", ArenaHud.estilo_painel(Color(0.09, 0.1, 0.16, 0.72), Color(0.5, 0.5, 0.56, 0.35), 16, 2))
	botao.add_theme_color_override("font_color", ArenaHud.COR_TEXTO)
	botao.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.68))
	botao.add_theme_color_override("font_pressed_color", ArenaHud.COR_OURO)
	botao.add_theme_color_override("font_disabled_color", Color(0.55, 0.57, 0.62, 0.8))
	return botao


func _on_coop() -> void:
	SfxManager.tocar(&"ui")
	iniciar_coop_solicitado.emit()


func _on_solo() -> void:
	SfxManager.tocar(&"ui")
	iniciar_solo_solicitado.emit()


func _on_continuar() -> void:
	SfxManager.tocar(&"ui")
	continuar_solicitado.emit()


## Fundo azul-noite em degradê translúcido (a arena viva aparece por baixo) com sol nascente suave.
class FundoTitulo extends Control:
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		# Degradê vertical: noite profunda em cima, crepúsculo quente embaixo.
		draw_polygon(PackedVector2Array([Vector2(0.0, 0.0), Vector2(w, 0.0), Vector2(w, h), Vector2(0.0, h)]),
			PackedColorArray([Color(0.02, 0.04, 0.12, 0.88), Color(0.02, 0.04, 0.12, 0.88), Color(0.16, 0.1, 0.16, 0.62), Color(0.16, 0.1, 0.16, 0.62)]))
		# Sol nascente: halos suaves atrás do título.
		var sol := Vector2(w * 0.5, h * 0.3)
		for i: int in range(6):
			var raio: float = 150.0 + float(i) * 70.0
			var alfa: float = 0.055 - float(i) * 0.008
			draw_circle(sol, raio, Color(1.0, 0.74, 0.34, maxf(alfa, 0.01)))
		# Linha dourada fina sob o subtítulo.
		var y_linha: float = h * 0.5 + 118.0
		draw_line(Vector2(w * 0.5 - 280.0, y_linha), Vector2(w * 0.5 + 280.0, y_linha), Color(0.93, 0.76, 0.36, 0.55), 2.0, true)
