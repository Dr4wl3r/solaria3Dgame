class_name EnemyHealthBar
extends Node3D
## Barra de vida flutuante (Sprite3D + SubViewport) com selo "Nv. X" colorido pelo tier.
## O SubViewport desenha a barra em 2D; o Sprite3D em billboard a projeta acima da cabeça.

const LARGURA_PX: int = 288
const ALTURA_PX: int = 72
const LARGURA_BARRA: float = 168.0
const ALTURA_BARRA: float = 22.0
const PIXEL_SIZE: float = 0.0054
const TEMPO_FADE: float = 0.22
const TAMANHO_FONTE_SELO: int = 32
const COR_VERDE: Color = Color(0.24, 0.82, 0.34)
const COR_AMARELO: Color = Color(0.98, 0.82, 0.22)
const COR_VERMELHO: Color = Color(0.9, 0.22, 0.2)
const COR_FUNDO: Color = Color(0.05, 0.06, 0.08, 0.9)

var _sprite: Sprite3D
var _viewport: SubViewport
var _raiz: Control
var _selo: Panel
var _selo_label: Label
var _trilho: Panel
var _preenchimento: TextureRect
var _gradiente: Gradient
var _tier_atual: int = -1
var _alpha: float = 0.0
var _visivel: bool = false


func _ready() -> void:
	if _raiz == null:
		_montar_ui()


func _montar_ui() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "BarraViewport"
	_viewport.size = Vector2i(LARGURA_PX, ALTURA_PX)
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)

	_raiz = Control.new()
	_raiz.name = "Raiz"
	_raiz.size = Vector2(LARGURA_PX, ALTURA_PX)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport.add_child(_raiz)

	_selo = Panel.new()
	_selo.name = "Selo"
	_selo.position = Vector2(0.0, 6.0)
	_selo.size = Vector2(104.0, 60.0)
	_selo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_selo)

	_selo_label = Label.new()
	_selo_label.name = "Texto"
	_selo_label.position = Vector2.ZERO
	_selo_label.size = Vector2(104.0, 60.0)
	_selo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_selo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_selo_label.add_theme_font_size_override("font_size", TAMANHO_FONTE_SELO)
	var fonte := FontVariation.new()
	fonte.base_font = ThemeDB.fallback_font
	fonte.variation_embolden = 0.75
	_selo_label.add_theme_font_override("font", fonte)
	_selo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_selo_label.text = "Nv. 1"
	_selo.add_child(_selo_label)

	_trilho = Panel.new()
	_trilho.name = "Trilho"
	_trilho.position = Vector2(110.0, 22.0)
	_trilho.size = Vector2(LARGURA_BARRA + 6.0, ALTURA_BARRA + 6.0)
	_trilho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var estilo_trilho := StyleBoxFlat.new()
	estilo_trilho.bg_color = COR_FUNDO
	estilo_trilho.border_color = Color(0.02, 0.02, 0.03, 0.95)
	estilo_trilho.set_border_width_all(3)
	estilo_trilho.set_corner_radius_all(9)
	_trilho.add_theme_stylebox_override("panel", estilo_trilho)
	_raiz.add_child(_trilho)

	_gradiente = Gradient.new()
	_gradiente.set_color(0, COR_VERDE)
	_gradiente.set_color(1, COR_VERDE)
	var textura := GradientTexture2D.new()
	textura.gradient = _gradiente
	textura.width = 64
	textura.height = 4
	textura.fill = GradientTexture2D.FILL_LINEAR
	textura.fill_from = Vector2(0.0, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	_preenchimento = TextureRect.new()
	_preenchimento.name = "Preenchimento"
	_preenchimento.position = Vector2(3.0, 3.0)
	_preenchimento.size = Vector2(LARGURA_BARRA, ALTURA_BARRA)
	_preenchimento.texture = textura
	_preenchimento.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preenchimento.stretch_mode = TextureRect.STRETCH_SCALE
	_preenchimento.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trilho.add_child(_preenchimento)

	_sprite = Sprite3D.new()
	_sprite.name = "Sprite"
	_sprite.texture = _viewport.get_texture()
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.shaded = false
	_sprite.double_sided = true
	_sprite.no_depth_test = true
	_sprite.pixel_size = PIXEL_SIZE
	_sprite.render_priority = 20
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sprite.visible = false
	add_child(_sprite)


## Cor do selo "Nv." conforme o nível do reino.
static func cor_do_tier(tier: int) -> Color:
	if tier >= 4:
		return Color(0.88, 0.16, 0.2)
	if tier >= 2:
		return Color(1.0, 0.82, 0.3)
	return Color(0.86, 0.89, 0.93)


## Atualiza preenchimento, cor do degradê e selo "Nv. X".
func definir_vida(hp: float, max_hp: float, tier: int) -> void:
	if _raiz == null:
		_montar_ui()
	var frac: float = clampf(hp / maxf(max_hp, 0.001), 0.0, 1.0)
	var cor: Color
	if frac >= 0.5:
		cor = COR_AMARELO.lerp(COR_VERDE, (frac - 0.5) * 2.0)
	else:
		cor = COR_VERMELHO.lerp(COR_AMARELO, frac * 2.0)
	_gradiente.set_color(0, cor.lerp(Color(1.0, 1.0, 1.0), 0.3))
	_gradiente.set_color(1, cor.darkened(0.12))
	_preenchimento.visible = frac > 0.001
	_preenchimento.size = Vector2(maxf(LARGURA_BARRA * frac, 0.0), ALTURA_BARRA)
	if tier != _tier_atual:
		_tier_atual = tier
		var cor_tier: Color = cor_do_tier(tier)
		_selo_label.text = "Nv. %d" % tier
		_selo_label.add_theme_color_override("font_color", cor_tier)
		_selo_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
		_selo_label.add_theme_constant_override("outline_size", 8)
		var estilo_selo := StyleBoxFlat.new()
		estilo_selo.bg_color = COR_FUNDO
		estilo_selo.border_color = cor_tier
		estilo_selo.set_border_width_all(3)
		estilo_selo.set_corner_radius_all(11)
		_selo.add_theme_stylebox_override("panel", estilo_selo)
	if _visivel:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Mostra/esconde com fade conforme `alvo` (true = deve aparecer).
func atualizar(delta: float, alvo: bool) -> void:
	var alpha_alvo: float = 1.0 if alvo else 0.0
	_alpha = move_toward(_alpha, alpha_alvo, delta / TEMPO_FADE)
	var deve_ver: bool = _alpha > 0.01
	if deve_ver != _visivel:
		_visivel = deve_ver
		_sprite.visible = deve_ver
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if deve_ver else SubViewport.UPDATE_DISABLED
	_sprite.modulate = Color(1.0, 1.0, 1.0, _alpha)


## Oculta na hora (morte ou Fim de Jogo), sem fade.
func esconder_imediatamente() -> void:
	_alpha = 0.0
	_visivel = false
	_sprite.visible = false
	_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
