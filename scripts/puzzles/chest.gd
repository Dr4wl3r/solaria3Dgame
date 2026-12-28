class_name Chest
extends StaticBody3D
## Baú interativo (comum ou dourado): StaticBody3D sólido na camada World, tampa articulada e
## reveal estilo Ocarina of Time (~1,2 s): trava os controles, abre a tampa com squash & balanço,
## feixe dourado + fagulhas + modelo 3D do item subindo e girando, fanfarra no SfxManager e card
## central na HUD. O loot é salvo em GameState para não repetir ao recarregar a fase.

signal aberto(chest: Chest, recompensa: Dictionary)

enum Recompensa { COINS, POCAO, ESTILHACO_CORACAO, CHAVE }

const MODELO_PILHA_COINS: PackedScene = preload("res://assets/props/gltf/coin_stack_large.gltf")
const MODELO_FRASCO: PackedScene = preload("res://assets/props/gltf/bottle_A_labeled_green.gltf")
const MODELO_CHAVE: PackedScene = preload("res://assets/props/gltf/key.gltf")
const DURACAO_REVEAL: float = 1.2
const ANGULO_TAMPA_ABERTA: float = -102.0

@export var chest_id: String = "bau_1"
@export var modelo_scene: PackedScene
@export var recompensa_tipo: Recompensa = Recompensa.COINS
@export var quantidade_min: int = 15
@export var quantidade_max: int = 30
@export var requer_chave: bool = false
@export var escala: float = 0.62
@export var alcance_interacao: float = 2.3
@export var cor_destaque: Color = Color(1.0, 0.84, 0.4)

var _modelo: Node3D
var _tampa: Node3D
var _tampa_base: Vector3 = Vector3.ZERO
var _altura: float = 1.0
var _badge: Label3D
var _luz: OmniLight3D
var _item_reveal: Node3D
var _aberto: bool = false
var _abrindo: bool = false
var _tempo: float = 0.0


func _ready() -> void:
	add_to_group("chest")
	collision_layer = 1
	collision_mask = 0
	_montar_modelo()
	_montar_colisor()
	_montar_badge()
	_montar_luz()
	if not chest_id.is_empty() and GameState.is_bau_aberto(chest_id):
		_aplicar_visual_aberto()


func _montar_modelo() -> void:
	if modelo_scene == null:
		push_warning("Chest '%s' sem modelo_scene." % chest_id)
		return
	_modelo = modelo_scene.instantiate() as Node3D
	if _modelo == null:
		return
	_modelo.name = "Modelo"
	_modelo.scale = Vector3.ONE * escala
	add_child(_modelo)
	_tampa = _procurar_tampa(_modelo)
	if _tampa != null:
		_tampa_base = _tampa.rotation


## Os glTF chest.gltf / chest_gold.gltf trazem a tampa num nó separado (chest_lid / chest_gold_lid)
## com a origem no eixo da dobradiça; se não houver, o baú só usa o balanço/squash.
func _procurar_tampa(raiz: Node) -> Node3D:
	for filho: Node in raiz.get_children():
		if filho.name.to_lower().contains("lid") and filho is Node3D:
			return filho as Node3D
		var achado: Node3D = _procurar_tampa(filho)
		if achado != null:
			return achado
	return null


func _montar_colisor() -> void:
	if _modelo == null:
		return
	var inv: Transform3D = global_transform.affine_inverse()
	var caixa := AABB()
	var achou: bool = false
	for no: Node in _modelo.find_children("*", "MeshInstance3D", true, false):
		var mi := no as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var local: AABB = (inv * mi.global_transform) * mi.get_aabb()
		caixa = local if not achou else caixa.merge(local)
		achou = true
	if not achou:
		return
	_altura = maxf(caixa.size.y, 0.5)
	# A forma fixa do Chest.tscn já cobre o corpo inteiro do baú; só cria uma se a cena não tiver.
	if has_node("Colisao"):
		return
	var forma := CollisionShape3D.new()
	forma.name = "Colisao"
	var caixa3d := BoxShape3D.new()
	caixa3d.size = Vector3(maxf(caixa.size.x, 0.8), maxf(caixa.size.y, 0.5) + 0.08, maxf(caixa.size.z, 0.8))
	forma.shape = caixa3d
	forma.position = Vector3(caixa.get_center().x, caixa.position.y + caixa3d.size.y * 0.5, caixa.get_center().z)
	add_child(forma)


func _montar_badge() -> void:
	_badge = Label3D.new()
	_badge.name = "Badge"
	_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_badge.no_depth_test = true
	_badge.shaded = false
	_badge.font_size = 64
	_badge.pixel_size = 0.0048
	_badge.outline_size = 24
	_badge.outline_modulate = Color(0.04, 0.03, 0.02, 0.95)
	_badge.modulate = Color(1.0, 0.94, 0.72)
	_badge.text = "[F] Abrir"
	_badge.position = Vector3(0.0, _altura + 0.55, 0.0)
	_badge.visible = false
	add_child(_badge)


func _montar_luz() -> void:
	_luz = OmniLight3D.new()
	_luz.name = "BrilhoBau"
	_luz.light_color = cor_destaque
	_luz.light_energy = 0.45
	_luz.omni_range = 2.4
	_luz.shadow_enabled = false
	_luz.position = Vector3(0.0, _altura + 0.25, 0.0)
	add_child(_luz)


func esta_aberto() -> bool:
	return _aberto


## O jogador está perto o suficiente para interagir com o baú fechado?
func pode_interagir(jogador: Node3D) -> bool:
	if jogador == null or not is_instance_valid(jogador) or _aberto or _abrindo:
		return false
	var dif: Vector3 = jogador.global_position - global_position
	if absf(dif.y) > 2.2:
		return false
	dif.y = 0.0
	return dif.length() <= alcance_interacao


func _jogador_mais_proximo() -> PlayerController:
	if not is_inside_tree():
		return null
	var melhor: PlayerController = null
	var melhor_dist: float = alcance_interacao
	for no: Node in get_tree().get_nodes_in_group("players"):
		var jogador := no as PlayerController
		if jogador == null or not is_instance_valid(jogador) or not jogador.is_inside_tree():
			continue
		if jogador.esta_em_bolha() or jogador.get_hp() <= 0:
			continue
		var dif: Vector3 = jogador.global_position - global_position
		if absf(dif.y) > 2.2:
			continue
		dif.y = 0.0
		var dist: float = dif.length()
		if dist < melhor_dist:
			melhor = jogador
			melhor_dist = dist
	return melhor


func _process(delta: float) -> void:
	_tempo += delta
	if _item_reveal != null and is_instance_valid(_item_reveal):
		_item_reveal.rotation.y += delta * 2.6
	if _luz != null:
		_luz.light_energy = 0.3 + 0.15 * sin(_tempo * 3.0) if not _aberto else 0.12
	if _badge == null:
		return
	# Sumiu assim que começou a abrir (ou já estava aberto pelo save): nada de prompt preso.
	if _aberto or _abrindo:
		_badge.visible = false
		return
	var perto: PlayerController = _jogador_mais_proximo()
	if perto == null:
		_badge.visible = false
		return
	_badge.visible = true
	if requer_chave and GameState.chaves <= 0:
		_badge.text = "Precisa de Chave"
		_badge.modulate = Color(1.0, 0.62, 0.55)
	else:
		var teclas: Dictionary = ArenaHud.teclas_do_heroi(str(perto.get_status_habilidade().get("nome", "")), perto.control_slot)
		_badge.text = "[%s] Abrir" % str(teclas.get("interacao", "E"))
		_badge.modulate = Color(1.0, 0.94, 0.72)
	_badge.position.y = _altura + 0.55 + 0.05 * sin(_tempo * 3.6)


## Abre o baú: registra no save, entrega a recompensa, trava os controles, anima tampa/modelo e
## dispara o reveal (feixe, fagulhas, item 3D, fanfarra e card).
func abrir(jogador: Node3D = null) -> bool:
	if _aberto or _abrindo:
		return false
	if requer_chave and GameState.chaves <= 0:
		SfxManager.tocar(&"dano", -4.0, 0.7)
		_mostrar_card("Precisa de uma Chave!", -1, 1.0)
		return false
	_abrindo = true
	if not chest_id.is_empty():
		GameState.registrar_bau_aberto(chest_id)
	var qtd: int = maxi(randi_range(maxi(quantidade_min, 1), maxi(quantidade_max, maxi(quantidade_min, 1))), 1)
	var texto: String = ""
	var icone: int = -1
	match recompensa_tipo:
		Recompensa.POCAO:
			if not GameState.add_pocao(qtd) and jogador is PlayerController:
				(jogador as PlayerController).heal(1)
			texto = "Poção de Cura!" if qtd <= 1 else "%d Poções de Cura!" % qtd
			icone = ArenaHud.Icone.FRASCO
		Recompensa.ESTILHACO_CORACAO:
			GameState.add_estilhaco_coracao(qtd)
			texto = "Estilhaço de Coração! (%d/%d)" % [GameState.estilhacos_coracao, GameState.ESTILHACOS_POR_CORACAO]
			icone = ArenaHud.Icone.CORACAO_PARTIDO
		Recompensa.CHAVE:
			GameState.add_chave(qtd)
			texto = "Chave!" if qtd <= 1 else "+%d Chaves!" % qtd
			icone = ArenaHud.Icone.CHAVE
		_:
			GameState.add_coins(qtd)
			texto = "+%d Coins!" % qtd
			icone = ArenaHud.Icone.MOEDA
	GameState.salvar()
	aberto.emit(self, {"tipo": recompensa_tipo, "quantidade": qtd, "texto": texto})
	SfxManager.tocar(&"bau_abrir")
	_animar_abertura()
	_mostrar_card(texto, icone, DURACAO_REVEAL)
	var tween := create_tween()
	tween.tween_interval(DURACAO_REVEAL + 0.05)
	tween.tween_callback(_concluir_abertura)
	return true


func _concluir_abertura() -> void:
	_abrindo = false
	_aberto = true
	if _badge != null:
		_badge.visible = false


func _mostrar_card(texto: String, icone: int, duracao: float) -> void:
	if not is_inside_tree():
		return
	var arena: Node = get_tree().get_first_node_in_group("arena")
	if arena == null:
		return
	if arena.has_method("travar_controles"):
		arena.call("travar_controles", duracao + 0.05)
	if arena.has_method("mostrar_card_recompensa"):
		arena.call("mostrar_card_recompensa", texto, icone, duracao)


func _animar_abertura() -> void:
	# Squash & stretch + leve balanço no corpo do baú.
	if _modelo != null:
		var tw: Tween = create_tween()
		tw.tween_property(_modelo, "scale", Vector3.ONE * escala * 1.08, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_modelo, "rotation:z", deg_to_rad(3.5), 0.1)
		tw.tween_property(_modelo, "scale", Vector3.ONE * escala, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_modelo, "rotation:z", 0.0, 0.28).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	# Tampa articulada (origem na dobradiça nos glTF do pack).
	if _tampa != null:
		var tw_tampa: Tween = create_tween()
		tw_tampa.tween_property(_tampa, "rotation:x", _tampa_base.x + deg_to_rad(ANGULO_TAMPA_ABERTA), 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var pai: Node = get_parent()
	var topo: Vector3 = global_position + Vector3(0.0, _altura * 0.55, 0.0)
	if pai == null or not pai.is_inside_tree():
		return
	VfxHelper.anel_choque(pai, global_position + Vector3(0.0, 0.06, 0.0), cor_destaque, 0.3, 2.3, 0.55, true)
	VfxHelper.fagulhas_espiral(pai, topo, cor_destaque, 26, 0.36, 2.6, 1.0, 4.8)
	VfxHelper.fagulhas_espiral(pai, topo, Color(1.0, 0.96, 0.78), 12, 0.2, 1.6, 0.85, 3.2)
	VfxHelper.flash_luz(pai, topo + Vector3(0.0, 0.6, 0.0), cor_destaque, 3.2, 4.2, 1.05)
	_criar_feixe(pai, topo)
	_criar_item_reveal(pai, topo)


## Feixe de luz dourada subindo de dentro do baú (quads macios esticados, somem em ~1,1 s).
func _criar_feixe(pai: Node, topo: Vector3) -> void:
	for camada: Array in [[1.0, 4.6, 0.55, cor_destaque], [0.42, 5.2, 0.75, Color(1.0, 0.97, 0.85)]]:
		var mat: StandardMaterial3D = VfxHelper.material_textura(VfxHelper.textura_brilho(), Color((camada[3] as Color).r, (camada[3] as Color).g, (camada[3] as Color).b, float(camada[2])), true, true)
		var quad := QuadMesh.new()
		quad.size = Vector2(1.0, 1.0)
		quad.material = mat
		var feixe := MeshInstance3D.new()
		feixe.name = "FeixeBau"
		feixe.mesh = quad
		feixe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pai.add_child(feixe)
		feixe.global_position = topo + Vector3(0.0, float(camada[1]) * 0.42, 0.0)
		feixe.scale = Vector3(float(camada[0]) * 0.35, float(camada[1]) * 0.5, 1.0)
		var tw: Tween = feixe.create_tween().set_parallel(true)
		tw.tween_property(feixe, "scale", Vector3(float(camada[0]), float(camada[1]), 1.0), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "albedo_color:a", 0.0, 1.1).set_delay(0.15).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(feixe.queue_free)


## Modelo 3D do item ganho subindo e girando acima do baú.
func _criar_item_reveal(pai: Node, topo: Vector3) -> void:
	var item := Node3D.new()
	item.name = "ItemReveal"
	pai.add_child(item)
	item.global_position = topo + Vector3(0.0, -0.15, 0.0)
	match recompensa_tipo:
		Recompensa.POCAO:
			_adicionar_modelo(item, MODELO_FRASCO, 1.0, Vector3.ZERO)
		Recompensa.ESTILHACO_CORACAO:
			var gema: Array = PuzzleFx.criar_malha_gema(Color(0.96, 0.24, 0.34), 0.24, 0.46, 1.8)
			var mi := MeshInstance3D.new()
			mi.mesh = gema[0] as Mesh
			mi.material_override = gema[1] as Material
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3(0.0, 0.2, 0.0)
			item.add_child(mi)
		Recompensa.CHAVE:
			_adicionar_modelo(item, MODELO_CHAVE, 0.95, Vector3(0.0, 0.25, 0.0))
		_:
			_adicionar_modelo(item, MODELO_PILHA_COINS, 0.42, Vector3(0.0, -0.25, 0.0))
	item.scale = Vector3.ONE * 0.1
	_item_reveal = item
	var tw: Tween = item.create_tween()
	tw.tween_property(item, "global_position", topo + Vector3(0.0, 1.15, 0.0), 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(item, "scale", Vector3.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.62)
	tw.tween_property(item, "global_position", topo + Vector3(0.0, 1.8, 0.0), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(item, "scale", Vector3.ONE * 0.05, 0.3).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_item_reveal = null
		item.queue_free())


func _adicionar_modelo(pai: Node3D, cena: PackedScene, tam: float, desloc: Vector3) -> void:
	if cena == null:
		return
	var modelo: Node3D = cena.instantiate() as Node3D
	if modelo == null:
		return
	modelo.scale = Vector3.ONE * tam
	modelo.position = desloc
	pai.add_child(modelo)


## Estado já aberto (carregado do save): tampa inclinada, sem badge nem brilho forte.
func _aplicar_visual_aberto() -> void:
	_aberto = true
	_abrindo = false
	if _tampa != null:
		_tampa.rotation.x = _tampa_base.x + deg_to_rad(ANGULO_TAMPA_ABERTA)
	if _badge != null:
		_badge.visible = false
	if _luz != null:
		_luz.light_energy = 0.12
