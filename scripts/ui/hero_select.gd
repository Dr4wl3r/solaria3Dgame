class_name HeroSelectUI
extends Control
## Painel 2D da seleção de heróis (Solo ou Co-op) na estética do Título: só texto e ícones, sem
## caixas — nomes com losango dourado no foco, papel em 1 frase e 3 chips de habilidade. O palco 3D
## (TitleStage3D) reage pelo sinal `foco_alterado`. Teclado é repassado pela TitleScreen; mouse é
## tratado aqui. No Co-op os heróis são únicos: escolher o do parceiro troca as vagas.

signal foco_alterado(ids: Array)
signal iniciado(heroi_p1: String, heroi_p2: String)
signal cancelado()

const COR_OURO: Color = Color(1.0, 0.86, 0.45)
const COR_TEXTO: Color = Color(0.95, 0.93, 0.88)
const COR_SUAVE: Color = Color(0.62, 0.7, 0.84)
const COR_APAGADA: Color = Color(0.4, 0.46, 0.6)
const COR_P1: Color = Color(1.0, 0.72, 0.36)
const COR_P2: Color = Color(0.45, 0.8, 1.0)

const X_ESQ: float = 96.0
const Y_CABECALHO: float = 128.0
const Y_OPCOES: float = 190.0
const ALTURA_LINHA: float = 66.0
const Y_DETALHE: float = 420.0
const X_OPCOES_COOP: float = 172.0
const LARGURA_OPCAO_COOP: float = 152.0
const RECT_INICIAR: Rect2 = Rect2(84.0, 596.0, 250.0, 52.0)

var _coop: bool = false
var _p1: String = HeroCatalog.PADRAO_SOLO
var _p2: String = HeroCatalog.PADRAO_P2
## Vaga ativa no Co-op (1 = P1, 2 = P2): é a que o teclado edita.
var _vaga_ativa: int = 1
var _hover_iniciar: bool = false
var _hover_slot: int = 0
var _hover_indice: int = -1
## Aviso curto quando o herói do parceiro é escolhido no Co-op (duplicata bloqueada por troca de vagas).
var _aviso: String = ""
var _fonte_titulo: FontVariation
var _estilo_vaga1: StyleBoxFlat
var _estilo_vaga2: StyleBoxFlat


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	visible = false
	_fonte_titulo = FontVariation.new()
	_fonte_titulo.base_font = get_theme_default_font()
	_fonte_titulo.spacing_glyph = 3
	_fonte_titulo.variation_embolden = 0.45
	_estilo_vaga1 = StyleBoxFlat.new()
	_estilo_vaga1.set_corner_radius_all(7)
	_estilo_vaga2 = StyleBoxFlat.new()
	_estilo_vaga2.set_corner_radius_all(7)


func abrir(modo_coop: bool, heroi_p1: String, heroi_p2: String) -> void:
	_coop = modo_coop
	_p1 = HeroCatalog.normalizar(heroi_p1)
	_p2 = HeroCatalog.normalizar(heroi_p2)
	if _coop and _p2 == _p1:
		_p2 = HeroCatalog.outro(_p1)
	_vaga_ativa = 1
	_hover_iniciar = false
	_hover_slot = 0
	_hover_indice = -1
	_aviso = ""
	visible = true
	_emitir_foco()
	queue_redraw()


func fechar() -> void:
	visible = false


func get_heroi_p1() -> String:
	return _p1


func get_heroi_p2() -> String:
	return _p2


# --- Navegação (teclado repassado pela TitleScreen) ---------------------------------------------

## Cima/baixo: no Solo troca o herói; no Co-op troca a vaga ativa (P1/P2).
func mover_vertical(dir: int) -> void:
	if dir == 0:
		return
	if _coop:
		_vaga_ativa = 2 if _vaga_ativa == 1 else 1
		SfxManager.tocar(&"ui")
	else:
		_escolher_p1(_passo_heroi(_p1, dir))
	queue_redraw()


## Esquerda/direita: no Co-op troca o herói da vaga ativa (no Solo também troca o herói).
func mover_horizontal(dir: int) -> void:
	if dir == 0:
		return
	if _coop:
		if _vaga_ativa == 1:
			_escolher_p1(_passo_heroi(_p1, dir))
		else:
			_escolher_p2(_passo_heroi(_p2, dir))
	else:
		_escolher_p1(_passo_heroi(_p1, dir))
	queue_redraw()


func confirmar() -> void:
	SfxManager.tocar(&"ui")
	iniciado.emit(_p1, _p2)


func cancelar() -> void:
	SfxManager.tocar(&"ui")
	cancelado.emit()


func _passo_heroi(id: String, passo: int) -> String:
	var atual: int = HeroCatalog.ORDEM.find(HeroCatalog.normalizar(id))
	var total: int = HeroCatalog.ORDEM.size()
	return HeroCatalog.ORDEM[(atual + passo + total) % total]


func _escolher_p1(id: String) -> void:
	var novo: String = HeroCatalog.normalizar(id)
	if novo == _p1:
		return
	_aviso = ""
	# Co-op: o herói é único na dupla — trocar para o do parceiro inverte as vagas e avisa.
	if _coop and novo == _p2:
		_p2 = _p1
		_aviso = "%s é do P2 — heróis únicos na dupla: vagas trocadas." % HeroCatalog.nome(novo)
	_p1 = novo
	SfxManager.tocar(&"ui")
	_emitir_foco()


func _escolher_p2(id: String) -> void:
	var novo: String = HeroCatalog.normalizar(id)
	if novo == _p2:
		return
	_aviso = ""
	if novo == _p1:
		_p1 = _p2
		_aviso = "%s é do P1 — heróis únicos na dupla: vagas trocadas." % HeroCatalog.nome(novo)
	_p2 = novo
	SfxManager.tocar(&"ui")
	_emitir_foco()


func _emitir_foco() -> void:
	var ids: Array = [_p1]
	if _coop:
		ids.append(_p2)
	foco_alterado.emit(ids)


# --- Mouse ---------------------------------------------------------------------------------------

func _gui_input(evento: InputEvent) -> void:
	if not visible:
		return
	if evento is InputEventMouseMotion:
		_atualizar_hover((evento as InputEventMouseMotion).position)
	elif evento is InputEventMouseButton:
		var botao: InputEventMouseButton = evento as InputEventMouseButton
		if botao.pressed and botao.button_index == MOUSE_BUTTON_LEFT:
			_atualizar_hover(botao.position)
			_clicar(botao.position)
			accept_event()


func _atualizar_hover(pos: Vector2) -> void:
	var antes: bool = _hover_iniciar
	var antes_slot: int = _hover_slot
	var antes_indice: int = _hover_indice
	_hover_iniciar = RECT_INICIAR.has_point(pos)
	_hover_slot = 0
	_hover_indice = -1
	if not _hover_iniciar:
		if _coop:
			for s: int in [1, 2]:
				for i: int in range(HeroCatalog.ORDEM.size()):
					if _rect_opcao_coop(s, i).has_point(pos):
						_hover_slot = s
						_hover_indice = i
		else:
			for i: int in range(HeroCatalog.ORDEM.size()):
				if _rect_linha_solo(i).has_point(pos):
					_hover_indice = i
					_escolher_p1(HeroCatalog.ORDEM[i])
	if antes != _hover_iniciar or antes_slot != _hover_slot or antes_indice != _hover_indice:
		queue_redraw()


func _clicar(pos: Vector2) -> void:
	if RECT_INICIAR.has_point(pos):
		confirmar()
		return
	if _coop:
		for s: int in [1, 2]:
			for i: int in range(HeroCatalog.ORDEM.size()):
				if _rect_opcao_coop(s, i).has_point(pos):
					_vaga_ativa = s
					if s == 1:
						_escolher_p1(HeroCatalog.ORDEM[i])
					else:
						_escolher_p2(HeroCatalog.ORDEM[i])
					queue_redraw()
					return
		return
	for i: int in range(HeroCatalog.ORDEM.size()):
		if _rect_linha_solo(i).has_point(pos):
			_escolher_p1(HeroCatalog.ORDEM[i])
			queue_redraw()
			return


# --- Desenho -------------------------------------------------------------------------------------

func _rect_linha_solo(i: int) -> Rect2:
	return Rect2(76.0, Y_OPCOES + ALTURA_LINHA * float(i), 500.0, 58.0)


func _rect_opcao_coop(slot: int, i: int) -> Rect2:
	var y: float = Y_OPCOES + 92.0 * float(slot - 1)
	return Rect2(X_OPCOES_COOP + LARGURA_OPCAO_COOP * float(i), y, LARGURA_OPCAO_COOP - 6.0, 46.0)


func _draw() -> void:
	var fonte: Font = get_theme_default_font()
	if fonte == null:
		return
	_desenhar_cabecalho(fonte)
	if _coop:
		_desenhar_coop(fonte)
	else:
		_desenhar_solo(fonte)
	_desenhar_iniciar()


func _draw_letras(fonte: Font, pos: Vector2, texto: String, tamanho: int, cor: Color, alinhamento: int = HORIZONTAL_ALIGNMENT_LEFT, largura: float = -1.0) -> void:
	# Sombra curta para o texto descolar do fundo escuro sem precisar de contorno pesado.
	draw_string(fonte, pos + Vector2(0.0, 2.0), texto, alinhamento, largura, tamanho, Color(0.0, 0.0, 0.0, 0.55))
	draw_string(fonte, pos, texto, alinhamento, largura, tamanho, cor)


func _desenhar_losango(centro: Vector2, tamanho: float, cor: Color) -> void:
	draw_circle(centro, tamanho * 1.9, Color(cor.r, cor.g, cor.b, 0.14))
	var pts := PackedVector2Array([
		centro + Vector2(0.0, -tamanho), centro + Vector2(tamanho * 0.72, 0.0),
		centro + Vector2(0.0, tamanho), centro + Vector2(-tamanho * 0.72, 0.0)])
	draw_colored_polygon(pts, cor)


func _desenhar_cabecalho(fonte: Font) -> void:
	var texto: String = "ESCOLHA A DUPLA" if _coop else "ESCOLHA SEU HERÓI"
	_draw_letras(_fonte_titulo, Vector2(X_ESQ, Y_CABECALHO), texto, 16, Color(COR_OURO.r, COR_OURO.g, COR_OURO.b, 0.92))
	draw_line(Vector2(X_ESQ, Y_CABECALHO + 12.0), Vector2(X_ESQ + 230.0, Y_CABECALHO + 12.0), Color(COR_OURO.r, COR_OURO.g, COR_OURO.b, 0.35), 1.5, true)


func _icone_heroi(id: String) -> int:
	match HeroCatalog.normalizar(id):
		HeroCatalog.BRAM:
			return ArenaHud.Icone.MACHADO
		HeroCatalog.LYRA:
			return ArenaHud.Icone.ORBE
		_:
			return ArenaHud.Icone.ESPADA


func _desenhar_solo(_fonte: Font) -> void:
	for i: int in range(HeroCatalog.ORDEM.size()):
		var id: String = HeroCatalog.ORDEM[i]
		var ativo: bool = id == _p1
		var r: Rect2 = _rect_linha_solo(i)
		var cy: float = r.position.y + r.size.y * 0.5
		var cor: Color = HeroCatalog.cor(id)
		if ativo:
			_desenhar_losango(Vector2(108.0, cy), 8.0, COR_OURO)
		ArenaHud.HudIcone.desenhar(self, _icone_heroi(id), Vector2(152.0, cy), 34.0,
			cor if ativo else Color(0.48, 0.54, 0.68), not ativo)
		var nome: String = HeroCatalog.nome(id).to_upper()
		_draw_letras(_fonte_titulo, Vector2(188.0, cy + 13.0), nome, 40, COR_TEXTO if ativo else COR_SUAVE)
		if ativo:
			var largura: float = _fonte_titulo.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 40).x
			draw_line(Vector2(188.0, cy + 24.0), Vector2(188.0 + largura, cy + 24.0), Color(cor.r, cor.g, cor.b, 0.9), 2.0, true)
	_desenhar_detalhe(_p1, 1, Y_DETALHE + 42.0)


func _desenhar_coop(fonte: Font) -> void:
	for s: int in [1, 2]:
		var heroi_vaga: String = _p1 if s == 1 else _p2
		var heroi_parceiro: String = _p2 if s == 1 else _p1
		var y: float = Y_OPCOES + 92.0 * float(s - 1)
		var ativa: bool = _vaga_ativa == s
		_desenhar_badge(s, Vector2(X_ESQ, y + 2.0), ativa)
		for i: int in range(HeroCatalog.ORDEM.size()):
			var id: String = HeroCatalog.ORDEM[i]
			var r: Rect2 = _rect_opcao_coop(s, i)
			var cy: float = r.position.y + r.size.y * 0.5
			var escolhido: bool = id == heroi_vaga
			var do_parceiro: bool = id == heroi_parceiro
			var hover: bool = _hover_slot == s and _hover_indice == i
			var cor_nome: Color = HeroCatalog.cor(id) if escolhido else (COR_APAGADA if do_parceiro else COR_SUAVE)
			if not escolhido and hover:
				cor_nome = COR_TEXTO
			if escolhido:
				_desenhar_losango(Vector2(r.position.x + 12.0, cy), 7.0, COR_OURO)
			var nome: String = HeroCatalog.nome(id).to_upper()
			_draw_letras(_fonte_titulo, Vector2(r.position.x + 30.0, cy + 9.0), nome, 28, cor_nome)
			if escolhido:
				var largura: float = _fonte_titulo.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 28).x
				var cor: Color = HeroCatalog.cor(id)
				draw_line(Vector2(r.position.x + 30.0, cy + 18.0), Vector2(r.position.x + 30.0 + largura, cy + 18.0), Color(cor.r, cor.g, cor.b, 0.9), 2.0, true)
		_draw_letras(fonte, Vector2(X_OPCOES_COOP, y + 66.0), HeroCatalog.controles_resumo(heroi_vaga, s), 12, Color(COR_SUAVE.r, COR_SUAVE.g, COR_SUAVE.b, 0.92))
	if _aviso.is_empty():
		_draw_letras(fonte, Vector2(X_ESQ, Y_OPCOES + 190.0), "Heróis únicos na dupla — escolher o do parceiro troca as vagas.", 12, Color(COR_APAGADA.r, COR_APAGADA.g, COR_APAGADA.b, 0.95))
	else:
		_draw_letras(fonte, Vector2(X_ESQ, Y_OPCOES + 190.0), _aviso, 13, COR_OURO)
	var heroi_detalhe: String = _p1 if _vaga_ativa == 1 else _p2
	_desenhar_detalhe(heroi_detalhe, _vaga_ativa, Y_OPCOES + 248.0)


func _desenhar_badge(slot: int, pos: Vector2, ativa: bool) -> void:
	var estilo: StyleBoxFlat = _estilo_vaga1 if slot == 1 else _estilo_vaga2
	var cor: Color = COR_P1 if slot == 1 else COR_P2
	estilo.bg_color = Color(cor.r, cor.g, cor.b, 0.95 if ativa else 0.35)
	estilo.border_color = Color(cor.r, cor.g, cor.b, 0.0)
	estilo.content_margin_left = 0.0
	estilo.content_margin_top = 0.0
	estilo.content_margin_right = 0.0
	estilo.content_margin_bottom = 0.0
	var rect := Rect2(pos, Vector2(52.0, 26.0))
	draw_style_box(estilo, rect)
	var fonte: Font = get_theme_default_font()
	if fonte != null:
		draw_string(fonte, Vector2(pos.x + 10.0, pos.y + 19.0), "P%d" % slot, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15,
			Color(0.05, 0.06, 0.1, 0.95) if ativa else Color(0.85, 0.88, 0.95, 0.85))


## Papel em 1 frase + 3 chips de habilidade (ícone, nome curto e tecla da vaga) do herói em foco.
func _desenhar_detalhe(heroi_id: String, slot: int, y_frase: float) -> void:
	var fonte: Font = get_theme_default_font()
	if fonte == null:
		return
	var def: Dictionary = HeroCatalog.get_def(heroi_id)
	var cor: Color = HeroCatalog.cor(heroi_id)
	var linhas: Array[String] = _quebrar_linhas(fonte, str(def.get("frase", "")), 480.0, 18)
	for i: int in range(linhas.size()):
		_draw_letras(fonte, Vector2(X_ESQ, y_frase + 24.0 * float(i)), linhas[i], 18, Color(0.88, 0.92, 0.98, 0.94))
	var cy: float = y_frase + 24.0 * float(linhas.size()) + 38.0
	var habilidades: Array[Dictionary] = HeroCatalog.habilidades_do_slot(heroi_id, slot)
	for k: int in range(habilidades.size()):
		var h: Dictionary = habilidades[k]
		var x: float = X_ESQ + 168.0 * float(k)
		ArenaHud.HudIcone.desenhar(self, int(h.get("icone", 0)), Vector2(x + 16.0, cy), 32.0, cor)
		_draw_letras(fonte, Vector2(x + 40.0, cy - 1.0), str(h.get("curto", "")), 16, COR_TEXTO)
		_draw_letras(fonte, Vector2(x + 40.0, cy + 16.0), str(h.get("tecla", "")), 11, COR_OURO)


## Quebra a frase por palavras para caber em `largura` (máximo 2 linhas).
func _quebrar_linhas(fonte: Font, texto: String, largura: float, tamanho: int) -> Array[String]:
	var linhas: Array[String] = []
	var atual: String = ""
	for palavra: String in texto.split(" ", false):
		var tentativa: String = palavra if atual.is_empty() else atual + " " + palavra
		if not atual.is_empty() and fonte.get_string_size(tentativa, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tamanho).x > largura:
			linhas.append(atual)
			atual = palavra
		else:
			atual = tentativa
	if not atual.is_empty():
		linhas.append(atual)
	return linhas


func _desenhar_iniciar() -> void:
	var cor: Color = COR_OURO if _hover_iniciar else COR_TEXTO
	_desenhar_losango(Vector2(RECT_INICIAR.position.x + 18.0, RECT_INICIAR.position.y + 26.0), 8.0, COR_OURO)
	_draw_letras(_fonte_titulo, Vector2(RECT_INICIAR.position.x + 44.0, RECT_INICIAR.position.y + 36.0), "INICIAR", 30, cor)
	var largura: float = _fonte_titulo.get_string_size("INICIAR", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 30).x
	var y_linha: float = RECT_INICIAR.position.y + 46.0
	var x0: float = RECT_INICIAR.position.x + 44.0
	var comprimento_extra: float = 26.0 if _hover_iniciar else 0.0
	draw_line(Vector2(x0, y_linha), Vector2(x0 + largura + comprimento_extra, y_linha), Color(COR_OURO.r, COR_OURO.g, COR_OURO.b, 0.95 if _hover_iniciar else 0.55), 2.5, true)
