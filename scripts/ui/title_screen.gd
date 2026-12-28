extends Node3D
## Tela de Título de Solária no estilo Absolum: palco 3D em tempo real (TitleStage3D) com os 3 heróis
## à direita e, à esquerda, o logotipo SOLÁRIA com estrela solar desenhada em código e um menu só em
## texto (sem caixas) com losango dourado ◆ na opção ativa. Hospeda também a seleção de heróis
## (HeroSelectUI) e o subpainel de Opções (Som/Mudo e Tela Cheia). É a cena principal do jogo:
## ao confirmar, grava a seleção no GameState e troca para a TestArena.

enum Tela { MENU, SELECAO, OPCOES }

const CENA_ARENA: String = "res://scenes/levels/TestArena.tscn"
const X_MENU: float = 96.0
const Y_MENU: float = 330.0
const ALTURA_ITEM: float = 50.0

var _palco: TitleStage3D
var _ui_layer: CanvasLayer
var _fundo: FundoLogo
var _selecao: HeroSelectUI
var _dica: Label
var _itens: Array[OpcaoMenu] = []
var _menu: Array[Dictionary] = []
var _tela: Tela = Tela.MENU
var _opcao_ativa: int = 0
var _coop: bool = false


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_palco = TitleStage3D.new()
	_palco.name = "Palco3D"
	add_child(_palco)

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "UI"
	_ui_layer.layer = 5
	add_child(_ui_layer)

	_fundo = FundoLogo.new()
	_fundo.name = "FundoELogo"
	_fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_fundo)
	_fundo.set_anchors_preset(Control.PRESET_FULL_RECT)

	_selecao = HeroSelectUI.new()
	_selecao.name = "SelecaoHerois"
	_ui_layer.add_child(_selecao)
	_selecao.foco_alterado.connect(_on_selecao_foco)
	_selecao.iniciado.connect(_on_selecao_iniciado)
	_selecao.cancelado.connect(_on_selecao_cancelado)

	_dica = Label.new()
	_dica.name = "DicaNavegacao"
	_dica.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dica.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dica.anchor_left = 1.0
	_dica.anchor_right = 1.0
	_dica.anchor_top = 1.0
	_dica.anchor_bottom = 1.0
	_dica.offset_left = -560.0
	_dica.offset_right = -36.0
	_dica.offset_top = -50.0
	_dica.offset_bottom = -22.0
	_dica.add_theme_font_size_override("font_size", 15)
	_dica.add_theme_color_override("font_color", Color(1.0, 0.89, 0.64, 0.94))
	_dica.add_theme_color_override("font_outline_color", Color(0.01, 0.015, 0.04, 0.95))
	_dica.add_theme_constant_override("outline_size", 6)
	_ui_layer.add_child(_dica)

	SfxManager.mudo_alterado.connect(_on_mudo_alterado)
	_abrir_menu()


# --- Telas -----------------------------------------------------------------------------------------

func _abrir_menu() -> void:
	_tela = Tela.MENU
	_selecao.fechar()
	_palco.definir_foco([])
	_fundo.mostrar_logo = true
	_fundo.queue_redraw()
	_menu = []
	if GameState.tem_save():
		_menu.append({"id": &"continuar", "texto": "Continuar", "sufixo": GameState.rotulo_selecao()})
	_menu.append({"id": &"solo", "texto": "Jogar Solo", "sufixo": "1 jogador"})
	_menu.append({"id": &"coop", "texto": "Jogar Co-op", "sufixo": "2 jogadores"})
	_menu.append({"id": &"opcoes", "texto": "Opções", "sufixo": ""})
	_menu.append({"id": &"sair", "texto": "Sair", "sufixo": ""})
	_opcao_ativa = 0
	_montar_lista()
	_dica.text = "↑ ↓  Navegar   ·   Enter  Confirmar"


func _abrir_opcoes(manter_ativa: bool = false) -> void:
	_tela = Tela.OPCOES
	_selecao.fechar()
	_palco.definir_foco([])
	_fundo.mostrar_logo = true
	_fundo.queue_redraw()
	_menu = [
		{"id": &"som", "texto": "Som: %s" % ("Mudo" if SfxManager.mudo else "Ligado"), "sufixo": "[M]"},
		{"id": &"tela", "texto": "Tela cheia: %s" % ("Sim" if _tela_cheia() else "Não"), "sufixo": "Enter"},
	]
	if not manter_ativa:
		_opcao_ativa = 0
	_montar_lista()
	_dica.text = "↑ ↓  Navegar   ·   Enter  Alternar   ·   Esc  Voltar"


func _abrir_selecao(coop: bool) -> void:
	_tela = Tela.SELECAO
	_coop = coop
	_limpar_itens()
	_fundo.mostrar_logo = false
	_fundo.queue_redraw()
	_selecao.abrir(coop, GameState.p1_hero, GameState.p2_hero)
	if coop:
		_dica.text = "↑ ↓  Vaga   ·   ← →  Herói   ·   Enter  Iniciar   ·   Esc  Voltar"
	else:
		_dica.text = "↑ ↓  Herói   ·   Enter  Iniciar   ·   Esc  Voltar"


func _continuar() -> void:
	GameState.garantir_selecao_para_modo()
	get_tree().change_scene_to_file(CENA_ARENA)


func _sair() -> void:
	get_tree().quit()


# --- Lista de opções em texto (menu principal e Opções) ------------------------------------------

func _montar_lista() -> void:
	_limpar_itens()
	for i: int in range(_menu.size()):
		var item: Dictionary = _menu[i]
		var opcao := OpcaoMenu.new()
		opcao.name = "Opcao_%s" % str(item["id"])
		opcao.texto = str(item["texto"])
		opcao.sufixo = str(item.get("sufixo", ""))
		opcao.position = Vector2(X_MENU, Y_MENU + ALTURA_ITEM * float(i))
		opcao.size = Vector2(620.0, ALTURA_ITEM)
		opcao.ativa = i == _opcao_ativa
		opcao.foco.connect(_on_opcao_foco.bind(i))
		opcao.acionar.connect(_on_opcao_acionar.bind(i))
		_ui_layer.add_child(opcao)
		_itens.append(opcao)


func _limpar_itens() -> void:
	for opcao: OpcaoMenu in _itens:
		if is_instance_valid(opcao):
			opcao.visible = false
			opcao.mouse_filter = Control.MOUSE_FILTER_IGNORE
			opcao.queue_free()
	_itens.clear()


func _on_opcao_foco(i: int) -> void:
	if i == _opcao_ativa or i < 0 or i >= _menu.size():
		return
	_opcao_ativa = i
	_atualizar_ativa()
	SfxManager.tocar(&"ui", -10.0)


func _on_opcao_acionar(i: int) -> void:
	_opcao_ativa = i
	_atualizar_ativa()
	_ativar(i)


func _atualizar_ativa() -> void:
	for i: int in range(_itens.size()):
		if is_instance_valid(_itens[i]):
			_itens[i].ativa = i == _opcao_ativa
			_itens[i].queue_redraw()


func _ativar(i: int) -> void:
	if i < 0 or i >= _menu.size():
		return
	var id: StringName = _menu[i]["id"] as StringName
	if _tela == Tela.OPCOES:
		match id:
			&"som":
				SfxManager.alternar_mudo()
				_abrir_opcoes(true)
			&"tela":
				SfxManager.tocar(&"ui")
				_alternar_tela_cheia()
				_abrir_opcoes(true)
		return
	match id:
		&"continuar":
			SfxManager.tocar(&"ui")
			_continuar()
		&"solo":
			SfxManager.tocar(&"ui")
			_abrir_selecao(false)
		&"coop":
			SfxManager.tocar(&"ui")
			_abrir_selecao(true)
		&"opcoes":
			SfxManager.tocar(&"ui")
			_abrir_opcoes()
		&"sair":
			_sair()


func _on_mudo_alterado(_mudo: bool) -> void:
	if _tela == Tela.OPCOES:
		_abrir_opcoes(true)


# --- Seleção de heróis -----------------------------------------------------------------------------

func _on_selecao_foco(ids: Array) -> void:
	_palco.definir_foco(ids)


func _on_selecao_iniciado(heroi_p1: String, heroi_p2: String) -> void:
	var modo: String = GameState.MODO_COOP if _coop else GameState.MODO_SOLO
	GameState.definir_selecao(modo, heroi_p1, heroi_p2)
	GameState.salvar()
	get_tree().change_scene_to_file(CENA_ARENA)


func _on_selecao_cancelado() -> void:
	_abrir_menu()


# --- Opções do sistema -----------------------------------------------------------------------------

func _tela_cheia() -> bool:
	var modo: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	return modo == DisplayServer.WINDOW_MODE_FULLSCREEN or modo == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func _alternar_tela_cheia() -> void:
	if _tela_cheia():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


# --- Teclado / controle ----------------------------------------------------------------------------

func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventKey:
		var tecla: InputEventKey = evento as InputEventKey
		if not tecla.pressed or tecla.echo:
			return
		var k: Key = tecla.keycode
		if k == KEY_UP or k == KEY_W:
			_tratar_direcao(-1, 0)
		elif k == KEY_DOWN or k == KEY_S:
			_tratar_direcao(1, 0)
		elif k == KEY_LEFT or k == KEY_A:
			_tratar_direcao(0, -1)
		elif k == KEY_RIGHT or k == KEY_D:
			_tratar_direcao(0, 1)
		elif k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
			_tratar_confirmar()
		elif k == KEY_ESCAPE:
			_tratar_voltar()
		else:
			return
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()
	elif evento is InputEventJoypadButton:
		var botao: InputEventJoypadButton = evento as InputEventJoypadButton
		if not botao.pressed:
			return
		if botao.is_action_pressed("ui_up"):
			_tratar_direcao(-1, 0)
		elif botao.is_action_pressed("ui_down"):
			_tratar_direcao(1, 0)
		elif botao.is_action_pressed("ui_left"):
			_tratar_direcao(0, -1)
		elif botao.is_action_pressed("ui_right"):
			_tratar_direcao(0, 1)
		elif botao.is_action_pressed("ui_accept"):
			_tratar_confirmar()
		elif botao.is_action_pressed("ui_cancel"):
			_tratar_voltar()


func _tratar_direcao(dv: int, dh: int) -> void:
	match _tela:
		Tela.MENU, Tela.OPCOES:
			var passo: int = dv if dv != 0 else dh
			if passo == 0 or _menu.is_empty():
				return
			_opcao_ativa = (_opcao_ativa + passo + _menu.size()) % _menu.size()
			_atualizar_ativa()
			SfxManager.tocar(&"ui", -10.0)
		Tela.SELECAO:
			if dv != 0:
				_selecao.mover_vertical(dv)
			elif dh != 0:
				_selecao.mover_horizontal(dh)


func _tratar_confirmar() -> void:
	match _tela:
		Tela.MENU, Tela.OPCOES:
			_ativar(_opcao_ativa)
		Tela.SELECAO:
			_selecao.confirmar()


func _tratar_voltar() -> void:
	match _tela:
		Tela.SELECAO:
			_selecao.cancelar()
		Tela.OPCOES:
			SfxManager.tocar(&"ui")
			_abrir_menu()
		Tela.MENU:
			pass


# --- Fundo 2D: degradê lateral + logotipo SOLÁRIA com estrela solar -------------------------------

## Escurece o lado esquerdo (legibilidade do texto sobre o palco 3D) e desenha o logotipo tipográfico
## SOLÁRIA com uma estrela/brilho solar dourado atravessando o "O". Some na seleção de heróis.
class FundoLogo extends Control:
	const X_LOGO: float = 96.0
	const Y_LOGO: float = 214.0
	const TAM_LOGO: int = 104
	const ESCURO: Color = Color(0.012, 0.02, 0.05)
	const OURO: Color = Color(1.0, 0.88, 0.52)

	var mostrar_logo: bool = true
	var _fonte_logo: FontVariation
	var _fonte_sub: FontVariation

	func _ready() -> void:
		_fonte_logo = FontVariation.new()
		_fonte_logo.base_font = get_theme_default_font()
		_fonte_logo.spacing_glyph = 10
		_fonte_logo.variation_embolden = 0.55
		_fonte_sub = FontVariation.new()
		_fonte_sub.base_font = get_theme_default_font()
		_fonte_sub.spacing_glyph = 4
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		# Degradê horizontal: noite fechada à esquerda, transparente onde os heróis aparecem.
		var x_fim: float = w * 0.64
		draw_polygon(PackedVector2Array([Vector2(0.0, 0.0), Vector2(x_fim, 0.0), Vector2(x_fim, h), Vector2(0.0, h)]),
			PackedColorArray([Color(ESCURO.r, ESCURO.g, ESCURO.b, 0.94), Color(ESCURO.r, ESCURO.g, ESCURO.b, 0.0),
				Color(ESCURO.r, ESCURO.g, ESCURO.b, 0.0), Color(ESCURO.r, ESCURO.g, ESCURO.b, 0.94)]))
		# Vinheta inferior mais fechada (assenta os heróis no escuro e dá contraste à dica de navegação).
		draw_polygon(PackedVector2Array([Vector2(0.0, h * 0.62), Vector2(w, h * 0.62), Vector2(w, h), Vector2(0.0, h)]),
			PackedColorArray([Color(0.008, 0.012, 0.03, 0.0), Color(0.008, 0.012, 0.03, 0.0),
				Color(0.008, 0.012, 0.03, 0.92), Color(0.008, 0.012, 0.03, 0.92)]))
		if mostrar_logo:
			_desenhar_logo()

	func _desenhar_logo() -> void:
		var fonte: Font = _fonte_logo
		if fonte == null:
			return
		# Centro do "O" medido no próprio texto, para a estrela cair exatamente sobre a letra.
		var x_s: float = fonte.get_string_size("S", HORIZONTAL_ALIGNMENT_LEFT, -1.0, TAM_LOGO).x
		var x_so: float = fonte.get_string_size("SO", HORIZONTAL_ALIGNMENT_LEFT, -1.0, TAM_LOGO).x
		var centro_o := Vector2(X_LOGO + (x_s + x_so) * 0.5, Y_LOGO - float(TAM_LOGO) * 0.33)
		# Halos suaves atrás do O (sol nascendo).
		for i: int in range(5):
			var raio: float = 46.0 + float(i) * 26.0
			var alfa: float = 0.07 - float(i) * 0.013
			draw_circle(centro_o, raio, Color(1.0, 0.7, 0.28, maxf(alfa, 0.008)))
		# Sombra, contorno escuro e preenchimento dourado do logotipo.
		draw_string(fonte, Vector2(X_LOGO + 3.0, Y_LOGO + 6.0), "SOLÁRIA", HORIZONTAL_ALIGNMENT_LEFT, -1.0, TAM_LOGO, Color(0.0, 0.0, 0.0, 0.55))
		draw_string_outline(fonte, Vector2(X_LOGO, Y_LOGO), "SOLÁRIA", HORIZONTAL_ALIGNMENT_LEFT, -1.0, TAM_LOGO, 10, Color(0.05, 0.04, 0.09, 0.95))
		draw_string(fonte, Vector2(X_LOGO, Y_LOGO), "SOLÁRIA", HORIZONTAL_ALIGNMENT_LEFT, -1.0, TAM_LOGO, OURO)
		# Estrela solar: raios finos diagonais, cruz longa e núcleo brilhante atravessando o O.
		for k: int in range(8):
			var ang: float = TAU * float(k) / 8.0 + PI * 0.125
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(centro_o + dir * 13.0, centro_o + dir * 46.0, Color(1.0, 0.86, 0.5, 0.55), 1.6, true)
		draw_line(centro_o + Vector2(0.0, -66.0), centro_o + Vector2(0.0, 66.0), Color(1.0, 0.95, 0.74, 0.95), 3.0, true)
		draw_line(centro_o + Vector2(-66.0, 0.0), centro_o + Vector2(66.0, 0.0), Color(1.0, 0.95, 0.74, 0.95), 3.0, true)
		draw_circle(centro_o, 21.0, Color(1.0, 0.82, 0.42, 0.22))
		draw_circle(centro_o, 11.5, Color(1.0, 0.97, 0.86, 0.98))
		# Subtítulo em versalete espaçado.
		if _fonte_sub != null:
			draw_string(_fonte_sub, Vector2(X_LOGO + 4.0, Y_LOGO + 56.0), "REINO DE SOLÁRIA  ·  AÇÃO-RPG DE FASES",
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color(0.78, 0.82, 0.92, 0.78))


# --- Item de menu em texto puro (sem caixa): ◆ dourado na opção ativa ------------------------------

class OpcaoMenu extends Control:
	signal foco
	signal acionar

	const COR_OURO: Color = Color(1.0, 0.86, 0.45)
	const COR_SUAVE: Color = Color(0.66, 0.73, 0.86)
	const COR_APAGADA: Color = Color(0.42, 0.48, 0.62)

	var texto: String = ""
	var sufixo: String = ""
	var ativa: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE
		mouse_entered.connect(func() -> void: foco.emit())

	func _gui_input(evento: InputEvent) -> void:
		if evento is InputEventMouseButton:
			var botao: InputEventMouseButton = evento as InputEventMouseButton
			if botao.pressed and botao.button_index == MOUSE_BUTTON_LEFT:
				acionar.emit()
				accept_event()

	func _draw() -> void:
		var fonte: Font = get_theme_default_font()
		if fonte == null:
			return
		var cy: float = size.y * 0.5
		if ativa:
			var centro := Vector2(18.0, cy + 1.0)
			draw_circle(centro, 16.0, Color(COR_OURO.r, COR_OURO.g, COR_OURO.b, 0.16))
			draw_colored_polygon(PackedVector2Array([
				centro + Vector2(0.0, -8.0), centro + Vector2(5.8, 0.0),
				centro + Vector2(0.0, 8.0), centro + Vector2(-5.8, 0.0)]), COR_OURO)
		var cor: Color = COR_OURO if ativa else COR_SUAVE
		draw_string(fonte, Vector2(50.0, cy + 14.0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 32, Color(0.0, 0.0, 0.0, 0.5))
		draw_string(fonte, Vector2(48.0, cy + 12.0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 32, cor)
		if not sufixo.is_empty():
			var x_suf: float = 48.0 + fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 32).x + 18.0
			var cor_suf: Color = Color(COR_OURO.r, COR_OURO.g, COR_OURO.b, 0.75) if ativa else COR_APAGADA
			draw_string(fonte, Vector2(x_suf, cy + 9.0), sufixo, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, cor_suf)
