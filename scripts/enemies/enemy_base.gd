class_name EnemyBase
extends CharacterBody3D
## Base dos inimigos do Reino de Solária: vida (escalada por kingdom_tier), dano padrão
## take_damage(amount, info) / apply_knockback(origem, força), feedback de acerto (flash, squash,
## knockback, Hit/Death), drop de HeartPickup, contrato da Levitação (can_levitate/set_levitated)
## com dano de queda e pausa/despawn seguros. Subclasses implementam _atualizar_ia(delta).

signal morreu(inimigo: EnemyBase)

const FONTE_GENERAL: String = "res://assets/enemies/Animations/gltf/Rig_Medium/Rig_Medium_General.glb"
const FONTE_MOVIMENTO: String = "res://assets/enemies/Animations/gltf/Rig_Medium/Rig_Medium_MovementBasic.glb"
const ANIMACOES: Array[StringName] = [
	&"Idle_A", &"Idle_B", &"Walking_A", &"Running_A", &"Hit_A", &"Hit_B",
	&"Death_A", &"Death_B", &"Throw", &"Use_Item", &"Interact", &"Spawn_Ground",
]
const ANIMACOES_LOOP: Array[StringName] = [&"Idle_A", &"Idle_B", &"Walking_A", &"Running_A"]

const CAMADA_INIMIGOS: int = 1 << 2
const MASCARA_INIMIGO: int = 1 | 2  # World | Players
const ALTURA_PADRAO: float = 1.7
const TEMPO_MORTE: float = 0.9
const ALTURA_IMPACTO_MINIMA: float = 1.2
## Barra de vida flutuante: raio (m) em que um jogador vivo já revela a barra e tempo (s) de fade.
const BARRA_RAIO_VISAO: float = 6.0
const BARRA_TEMPO_COMBATE: float = 4.0
const BARRA_FOLGA_TOPO: float = 0.74

@export_category("Inimigo")
## Vida base (escalada por kingdom_tier: +50% por nível acima de 1).
@export var max_hp: int = 3
@export var move_speed: float = 2.2
@export var attack_damage: int = 1
## Chance (0..1) de dropar um HeartPickup ao morrer.
@export_range(0.0, 1.0) var drop_chance: float = 0.45
## Coins dropadas ao morrer: 3–7 moedas no tier 1, +2 por tier acima (limitado ao teto).
@export var coins_min: int = 3
@export var coins_max: int = 7
@export var coins_bonus_por_tier: int = 2
@export var coins_teto: int = 14
## Chance de misturar uma moeda maior (valor 5) no mesmo drop.
@export_range(0.0, 1.0) var chance_moeda_maior: float = 0.45
@export var valor_moeda_maior: int = 5
## Chance (0..1) de dropar uma Poção de Cura; sobe se o time precisa (vida baixa e bolsa com espaço).
@export_range(0.0, 1.0) var chance_pocao: float = 0.22
@export_range(0.0, 1.0) var chance_pocao_vida_baixa: float = 0.35
## Nível do reino: cada nível acima de 1 aumenta a vida em ~50%.
@export_range(1, 10) var kingdom_tier: int = 1
@export var character_scene: PackedScene
@export var weapon_scene: PackedScene
@export var hand_bone_name: StringName = &"handslot.r"
@export var weapon_rotation_offset_deg: Vector3 = Vector3.ZERO
@export var weapon_position_offset: Vector3 = Vector3.ZERO
## Raio de patrulha em torno da posição de origem.
@export var patrol_radius: float = 3.5
@export var gravidade: float = 25.0
## Abaixo desta altura o inimigo é removido limpo (caiu do mapa).
@export var limite_queda_y: float = -9.0
## Pode ser suspenso pela Levitação da Lyra (chefes/blindados usam false).
@export var levitavel: bool = true

## Tamanho aproximado (usado pelo centro do feixe da Levitação).
var tamanho: Vector3 = Vector3(0.8, ALTURA_PADRAO, 0.8)

var _hp: float = 3.0
var _hp_max: float = 3.0
var _morto: bool = false
var _levitado: bool = false
var _caindo: bool = false
var _queda_origem_y: float = 0.0
var _queda_pico: float = 0.0
var _knock: Vector3 = Vector3.ZERO
var _stun_timer: float = 0.0
var _origem: Vector3 = Vector3.ZERO
var _yaw: float = 0.0

var _pivo: Node3D
var _modelo: Node3D
var _arma: Node3D
var _esqueleto: Skeleton3D
var _anim_player: AnimationPlayer
var _anim_atual: StringName = &""
var _acao_timer: float = 0.0
var _rng := RandomNumberGenerator.new()
var _barra_vida: EnemyHealthBar
var _barra_dano_timer: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	_rng.seed = int(get_instance_id()) & 0x7fffffff
	_origem = global_position
	_yaw = rotation.y
	collision_layer = CAMADA_INIMIGOS
	collision_mask = MASCARA_INIMIGO
	_hp_max = _vida_efetiva()
	_hp = _hp_max
	_montar_corpo()
	_montar_modelo()
	_montar_animacoes()
	_montar_barra_vida()
	# Sempre no grupo: a Lyra encontra também alvos não levitáveis para dar o feedback de recusa.
	add_to_group("levitavel")
	_play(&"Idle_A")


## Vida efetiva com o bônus do reino (+50% por tier acima de 1, arredondado).
func _vida_efetiva() -> float:
	return maxf(1.0, roundf(float(max_hp) * (1.0 + 0.5 * float(maxi(kingdom_tier, 1) - 1))))


func get_hp() -> float:
	return _hp


func get_max_hp() -> float:
	return _hp_max


func esta_morto() -> bool:
	return _morto


func esta_levitado() -> bool:
	return _levitado


# --- Montagem visual (modelo, arma, animações) --------------------------------------------------

func _montar_corpo() -> void:
	var forma := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if forma == null:
		forma = CollisionShape3D.new()
		forma.name = "CollisionShape3D"
		add_child(forma)
	if forma.shape == null:
		var capsula := CapsuleShape3D.new()
		capsula.radius = 0.36
		capsula.height = ALTURA_PADRAO
		forma.shape = capsula
	if forma.position.length_squared() < 0.0001:
		forma.position = Vector3(0.0, ALTURA_PADRAO * 0.5, 0.0)


func _montar_modelo() -> void:
	_pivo = Node3D.new()
	_pivo.name = "ModelPivot"
	_pivo.rotation.y = _yaw
	add_child(_pivo)
	if character_scene == null:
		return
	_modelo = character_scene.instantiate() as Node3D
	if _modelo == null:
		return
	_modelo.name = "Model"
	_pivo.add_child(_modelo)
	var esqueletos: Array[Node] = _modelo.find_children("*", "Skeleton3D", true, false)
	if esqueletos.is_empty():
		return
	_esqueleto = esqueletos[0] as Skeleton3D
	if weapon_scene == null or _esqueleto.find_bone(hand_bone_name) < 0:
		return
	var encaixe := BoneAttachment3D.new()
	encaixe.name = "WeaponAttachment"
	_esqueleto.add_child(encaixe)
	encaixe.bone_name = hand_bone_name
	var arma: Node3D = weapon_scene.instantiate() as Node3D
	if arma != null:
		encaixe.add_child(arma)
		arma.transform = Transform3D(Basis.from_euler(weapon_rotation_offset_deg * (PI / 180.0)), weapon_position_offset)
		_arma = arma


func _montar_animacoes() -> void:
	if _modelo == null:
		return
	_anim_player = AnimationPlayer.new()
	_anim_player.name = "AnimationPlayer"
	_anim_player.root_node = NodePath("..")
	_modelo.add_child(_anim_player)
	var biblioteca := AnimationLibrary.new()
	for fonte: String in [FONTE_GENERAL, FONTE_MOVIMENTO]:
		var cena: PackedScene = load(fonte) as PackedScene
		if cena == null:
			continue
		var raiz_fonte: Node = cena.instantiate()
		var players: Array[Node] = raiz_fonte.find_children("*", "AnimationPlayer", true, false)
		if players.is_empty():
			raiz_fonte.free()
			continue
		var origem: AnimationPlayer = players[0] as AnimationPlayer
		for nome: StringName in ANIMACOES:
			if biblioteca.has_animation(nome) or not origem.has_animation(nome):
				continue
			var anim: Animation = origem.get_animation(nome).duplicate() as Animation
			if nome in ANIMACOES_LOOP:
				anim.loop_mode = Animation.LOOP_LINEAR
			biblioteca.add_animation(nome, anim)
		raiz_fonte.free()
	_anim_player.add_animation_library(&"", biblioteca)
	_anim_player.playback_default_blend_time = 0.18


func _play(nome: StringName) -> void:
	if _anim_player == null or _anim_atual == nome or not _anim_player.has_animation(nome):
		return
	_anim_atual = nome
	# Transição suave entre Idle/Andar/Correr/Ação (nunca troca de clipe no seco).
	_anim_player.play(nome, 0.2)


## Toca uma animação curta de ação (Hit/Throw/Use_Item) e volta à locomoção depois de `duracao`.
func _tocar_acao(nome: StringName, duracao: float) -> void:
	_acao_timer = duracao
	if _anim_player == null or not _anim_player.has_animation(nome):
		return
	_anim_atual = nome
	_anim_player.play(nome, 0.08)


# --- Barra de vida flutuante ---------------------------------------------------------------------

func _montar_barra_vida() -> void:
	_barra_vida = EnemyHealthBar.new()
	_barra_vida.name = "BarraDeVida"
	add_child(_barra_vida)
	_barra_vida.position = Vector3(0.0, _altura_topo_modelo() + BARRA_FOLGA_TOPO, 0.0)
	_barra_vida.definir_vida(_hp, _hp_max, kingdom_tier)
	_barra_vida.esconder_imediatamente()


## Topo real das malhas do modelo (inclui chapéu/chifres), sem contar a arma na mão.
func _altura_topo_modelo() -> float:
	if _modelo == null or _pivo == null:
		return ALTURA_PADRAO + 0.35
	var inverso: Transform3D = _pivo.global_transform.affine_inverse()
	var topo: float = 0.0
	var achou: bool = false
	for no in _modelo.find_children("*", "MeshInstance3D", true, false):
		var malha := no as MeshInstance3D
		if malha == null or _pertence_a_arma(malha):
			continue
		var caixa: AABB = (inverso * malha.global_transform) * malha.get_aabb()
		topo = maxf(topo, caixa.end.y) if achou else caixa.end.y
		achou = true
	return topo if achou else ALTURA_PADRAO + 0.35


func _pertence_a_arma(no: Node) -> bool:
	var atual: Node = no
	while atual != null and atual != _modelo:
		if atual.name == &"WeaponAttachment":
			return true
		atual = atual.get_parent()
	return false


func _atualizar_barra_vida(delta: float) -> void:
	if _barra_vida == null:
		return
	if _morto:
		_barra_vida.esconder_imediatamente()
		return
	if _barra_dano_timer > 0.0:
		_barra_dano_timer = maxf(0.0, _barra_dano_timer - delta)
	var mostrar: bool = _barra_dano_timer > 0.0 or _jogador_vivo_perto(BARRA_RAIO_VISAO)
	_barra_vida.atualizar(delta, mostrar)


func _jogador_vivo_perto(raio: float) -> bool:
	if not is_inside_tree():
		return false
	for no in get_tree().get_nodes_in_group("players"):
		var jogador := no as PlayerController
		if jogador == null or not is_instance_valid(jogador) or not jogador.is_inside_tree():
			continue
		if jogador.esta_em_bolha() or jogador.get_hp() <= 0:
			continue
		var dif: Vector3 = jogador.global_position - global_position
		if absf(dif.y) > 2.5:
			continue
		dif.y = 0.0
		if dif.length() <= raio:
			return true
	return false


func _animacao_em_acao() -> bool:
	return _acao_timer > 0.0


# --- Dano, knockback, morte e drop --------------------------------------------------------------

## Contrato padrão de combate. Retorna true se o golpe matou.
func take_damage(amount: float = 1.0, info: Dictionary = {}) -> bool:
	if _morto or amount <= 0.0:
		return false
	_hp = maxf(0.0, _hp - amount)
	_barra_dano_timer = BARRA_TEMPO_COMBATE
	if _barra_vida != null:
		_barra_vida.definir_vida(_hp, _hp_max, kingdom_tier)
	_flash_dano()
	_squash(1.14, 0.86, 0.16)
	_mostrar_numero_dano(amount, info)
	if not bool(info.get("sem_knockback", false)):
		if info.has("origem"):
			_aplicar_empurrao(global_position - (info["origem"] as Vector3), float(info.get("forca_empurrao", 5.0)) * 0.85)
		elif info.has("direcao"):
			_aplicar_empurrao(info["direcao"] as Vector3, float(info.get("forca_empurrao", 5.0)) * 0.85)
	if _hp <= 0.0:
		_morrer()
	else:
		_tocar_acao(&"Hit_A", 0.25)
	return _hp <= 0.0


## Contrato chamado por ataques empurrão (ex.: Coroa de Cristais): `origem` é o ponto de origem do golpe.
func apply_knockback(origem: Vector3, forca: float) -> void:
	if _morto:
		return
	_aplicar_empurrao(global_position - origem, forca)


func _aplicar_empurrao(dir: Vector3, forca: float) -> void:
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	# Empurrão mais firme: o inimigo recua de verdade no acerto.
	_knock = _knock.move_toward(dir.normalized() * forca, 70.0)


func _flash_dano() -> void:
	_flash(Color(1.0, 1.0, 1.0, 0.92), 0.08)


## Número flutuante de dano acima da cabeça: branco no normal, dourado maior no pesado/raio.
func _mostrar_numero_dano(amount: float, info: Dictionary) -> void:
	var pai: Node = get_parent()
	if pai == null or pai.get_meta("sem_numeros", false):
		return
	var pesado: bool = bool(info.get("heavy", false)) or bool(info.get("wave_heavy", false)) or bool(info.get("lightning", false))
	var cor: Color = Color(1.0, 0.86, 0.32) if pesado else Color(1.0, 1.0, 1.0)
	VfxHelper.numero(pai, global_position + Vector3(0.0, ALTURA_PADRAO + 1.0, 0.0), VfxHelper.formatar_numero(amount), cor, 1.4 if pesado else 1.0)


## Flash aditivo curto sobre todas as malhas do modelo.
func _flash(cor: Color, duracao: float) -> void:
	if _modelo == null or not is_inside_tree():
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = cor
	var malhas: Array[Node] = _modelo.find_children("*", "MeshInstance3D", true, false)
	for no in malhas:
		(no as MeshInstance3D).material_overlay = mat
	var tween := create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, maxf(duracao, 0.05))
	tween.tween_callback(func() -> void:
		for no in malhas:
			if is_instance_valid(no):
				(no as MeshInstance3D).material_overlay = null)


func _squash(escala_xz: float, escala_y: float, duracao: float) -> void:
	if _pivo == null:
		return
	_pivo.scale = Vector3(escala_xz, escala_y, escala_xz)
	var tween := create_tween()
	tween.tween_property(_pivo, "scale", Vector3.ONE, duracao).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _morrer() -> void:
	if _morto:
		return
	_morto = true
	_cancelar_acao()
	if _barra_vida != null:
		_barra_vida.esconder_imediatamente()
	remove_from_group("enemies")
	remove_from_group("levitavel")
	_levitado = false
	_caindo = false
	velocity = Vector3.ZERO
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	_tocar_acao(&"Death_A", TEMPO_MORTE)
	var pai: Node = get_parent()
	if pai != null:
		# Nuvem redonda estilizada + faíscas macias (adeus bolinhas/quadrados duros).
		var centro: Vector3 = global_position + Vector3(0.0, ALTURA_PADRAO * 0.5, 0.0)
		VfxHelper.explosao(pai, centro, Color(0.86, 0.86, 0.92, 0.75), 9, 1.6, 0.42, 0.55, &"nuvem", Vector3.UP, 120.0, 0.6)
		VfxHelper.explosao(pai, centro, Color(0.95, 0.88, 0.72), 14, 3.4, 0.16, 0.5, &"brilho")
		VfxHelper.explosao(pai, centro, Color(1.0, 0.82, 0.45), 8, 4.2, 0.2, 0.35, &"faisca", Vector3.UP, 180.0, -8.0)
		VfxHelper.flash_brilho(pai, centro, Color(1.0, 0.92, 0.78), 1.5, 0.18)
		SfxManager.tocar(&"morte_inimigo", 0.0, _rng.randf_range(0.9, 1.1))
		if _rng.randf() < drop_chance:
			var coracao := HeartPickup.new()
			pai.add_child(coracao)
			coracao.global_position = global_position
		_soltar_coins(pai, _sortear_coins())
		_soltar_pocao_se_preciso(pai)
	morreu.emit(self)
	var tween := create_tween()
	tween.tween_interval(TEMPO_MORTE)
	tween.tween_property(self, "scale", Vector3.ONE * 0.05, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)


## Quantidade de moedas: 3–7 no tier 1, subindo com o tier até o teto.
func _sortear_coins() -> int:
	var extra: int = (maxi(kingdom_tier, 1) - 1) * maxi(coins_bonus_por_tier, 0)
	var minimo: int = clampi(coins_min + extra, 1, maxi(coins_teto, 1))
	var maximo: int = clampi(coins_max + extra, minimo, maxi(coins_teto, 1))
	return _rng.randi_range(minimo, maximo)


func _soltar_coins(pai: Node, quantidade: int) -> void:
	var total: int = maxi(quantidade, 1)
	# Às vezes uma moeda maior dourada (valor 5) entra no lugar de uma moeda simples.
	var tem_maior: bool = _rng.randf() < chance_moeda_maior
	for i: int in range(total):
		var moeda := SolShardPickup.new()
		moeda.valor = valor_moeda_maior if (tem_maior and i == 0) else 1
		var ang: float = TAU * float(i) / float(total) + _rng.randf_range(-0.3, 0.3)
		var raio: float = _rng.randf_range(0.3, 0.85)
		pai.add_child(moeda)
		moeda.global_position = global_position + Vector3(cos(ang) * raio, 0.0, sin(ang) * raio)


## Drop de Poção: 22% padrão; 35% quando a bolsa tem espaço e algum jogador está com menos da
## metade da vida.
func _soltar_pocao_se_preciso(pai: Node) -> void:
	var chance: float = chance_pocao
	if _time_precisa_de_pocao():
		chance = maxf(chance, chance_pocao_vida_baixa)
	if _rng.randf() >= chance:
		return
	var pocao := PotionPickup.new()
	pai.add_child(pocao)
	pocao.global_position = global_position + Vector3(_rng.randf_range(-0.3, 0.3), 0.0, _rng.randf_range(-0.3, 0.3))


func _time_precisa_de_pocao() -> bool:
	if GameState.pocoes >= GameState.max_pocoes or not is_inside_tree():
		return false
	for no: Node in get_tree().get_nodes_in_group("players"):
		var jogador := no as PlayerController
		if jogador == null or not is_instance_valid(jogador) or jogador.esta_em_bolha():
			continue
		if jogador.get_hp() * 2 < jogador.get_max_hp():
			return true
	return false


## Remoção limpa sem drop nem partículas (KillZone, queda do mapa ou reset do spawner).
func despawn_por_queda() -> void:
	if _morto:
		return
	_morto = true
	if _barra_vida != null:
		_barra_vida.esconder_imediatamente()
	remove_from_group("enemies")
	remove_from_group("levitavel")
	morreu.emit(self)
	queue_free()


# --- Levitação (Lyra) e dano de queda -----------------------------------------------------------

## Contrato unificado de Levitação (PlayerController/Levitation): true enquanto vivo se `levitavel`.
## Continua true enquanto suspenso (a Lyra consulta isto a cada quadro para manter o alvo).
func can_levitate() -> bool:
	return not _morto and levitavel


## Feedback curto ao tentar levitar um alvo com `levitavel = false` (flash claro + tremor de escala).
func feedback_nao_levitavel() -> void:
	if _morto:
		return
	_flash(Color(0.72, 0.82, 1.0, 0.6), 0.22)
	_squash(0.9, 1.07, 0.18)
	if _pivo != null and is_inside_tree():
		var t := _pivo.create_tween()
		t.tween_property(_pivo, "rotation:z", deg_to_rad(7.0), 0.04)
		t.tween_property(_pivo, "rotation:z", deg_to_rad(-7.0), 0.06)
		t.tween_property(_pivo, "rotation:z", 0.0, 0.06)
	var pai: Node = get_parent()
	if pai != null:
		PuzzleFx.criar_explosao(pai, global_position + Vector3(0.0, ALTURA_PADRAO * 0.6, 0.0), Color(0.72, 0.82, 1.0), 6, 1.8, 0.05, 0.25)


func set_levitated(ativo: bool) -> void:
	if _morto:
		return
	if ativo:
		if not can_levitate():
			return
		_levitado = true
		_caindo = false
		_knock = Vector3.ZERO
		velocity = Vector3.ZERO
		_cancelar_acao()
		_tocar_acao(&"Idle_A", 0.0)
	else:
		if not _levitado:
			return
		_levitado = false
		_queda_origem_y = global_position.y
		_queda_pico = 0.0
		_caindo = true
		velocity = Vector3.ZERO
		_cancelar_acao()
		_tocar_acao(&"Hit_A", 0.35)


func _atualizar_queda(delta: float) -> void:
	velocity.y -= gravidade * delta
	velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
	move_and_slide()
	_queda_pico = maxf(_queda_pico, _queda_origem_y - global_position.y)
	if global_position.y < limite_queda_y:
		despawn_por_queda()
		return
	if is_on_floor():
		_caindo = false
		if _queda_pico >= ALTURA_IMPACTO_MINIMA:
			_impacto_queda(_queda_pico)
		_stun_timer = 0.45
		_play(&"Idle_A")


## Dano de queda no próprio inimigo (a área de impacto em outros inimigos/DestructibleProp é
## aplicada pelo PlayerController._aplicar_impacto_queda da Lyra, que soltou o alvo).
func _impacto_queda(altura: float) -> void:
	var dano: float = clampf(0.5 + altura * 0.5, 1.0, 3.0)
	var pai: Node = get_parent()
	if pai != null:
		PuzzleFx.criar_explosao(pai, global_position + Vector3(0.0, 0.12, 0.0), Color(0.86, 0.8, 0.66), 10, 2.6, 0.08, 0.45)
		VfxHelper.poeira(pai, global_position + Vector3(0.0, 0.15, 0.0), Color(0.84, 0.78, 0.66, 0.6), 8, 0.8, 0.6)
		SfxManager.tocar(&"acerto_pesado", -3.0, 0.95)
		var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
		if cam is CoopCamera:
			(cam as CoopCamera).screen_shake(0.14, 0.12)
	take_damage(dano, {"impacto_queda": true, "sem_knockback": true})


# --- Ciclo físico e utilitários de IA -----------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _morto:
		return
	if _acao_timer > 0.0:
		_acao_timer = maxf(0.0, _acao_timer - delta)
	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
	if _jogo_pausado():
		# Fim de Jogo aberto: congela IA e movimento, some com a barra na hora.
		if _barra_vida != null:
			_barra_vida.esconder_imediatamente()
		velocity.x = 0.0
		velocity.z = 0.0
		return
	_atualizar_barra_vida(delta)
	if global_position.y < limite_queda_y:
		despawn_por_queda()
		return
	if _levitado:
		# Suspenso pela Lyra: Levitation.mover define velocity; sem gravidade nem IA.
		move_and_slide()
		return
	if _caindo:
		_atualizar_queda(delta)
		return
	if _stun_timer > 0.0:
		_aplicar_gravidade(delta)
		velocity.x = move_toward(velocity.x, 0.0, 25.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 25.0 * delta)
		move_and_slide()
		return
	_atualizar_ia(delta)


## Sobrescrito por EnemyMelee / EnemyRanged.
func _atualizar_ia(_delta: float) -> void:
	_aplicar_gravidade(_delta)
	move_and_slide()


## Cancelamento de estados de ataque ao ser levitado/derrubado.
func _cancelar_acao() -> void:
	pass


func _jogo_pausado() -> bool:
	if not is_inside_tree():
		return true
	var arena: Node = get_tree().get_first_node_in_group("arena")
	if arena == null:
		return false
	# Tela de entrada aberta: inimigos ficam em espera (a arena "viva" segue animada).
	if arena.has_method("is_titulo_ativo") and bool(arena.call("is_titulo_ativo")):
		return true
	return arena.has_method("is_game_over") and bool(arena.call("is_game_over"))


func _aplicar_gravidade(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravidade * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0


## Move com gravidade, atrito do knockback e vira o modelo para `dir` (frente do modelo = +Z).
func _mover(dir: Vector3, velocidade: float, delta: float, olhar: bool = true) -> void:
	_knock = _knock.move_toward(Vector3.ZERO, 22.0 * delta)
	var horiz: Vector3 = dir * velocidade + _knock
	velocity.x = horiz.x
	velocity.z = horiz.z
	_aplicar_gravidade(delta)
	move_and_slide()
	if olhar:
		var olhando: Vector3 = dir if dir.length_squared() > 0.0001 else Vector3(horiz.x, 0.0, horiz.z)
		if olhando.length_squared() > 0.0001:
			_olhar_para(olhando, delta)


func _olhar_para(dir: Vector3, delta: float, rapidez: float = 8.0) -> void:
	if dir.length_squared() < 0.0001:
		return
	_yaw = lerp_angle(_yaw, atan2(dir.x, dir.z), 1.0 - exp(-rapidez * delta))
	if _pivo != null:
		_pivo.rotation.y = _yaw


## Jogador vivo mais próximo dentro do alcance (ignora fantasmas e jogadores congelados).
func _alvo_mais_proximo(alcance: float) -> PlayerController:
	if not is_inside_tree():
		return null
	var melhor: PlayerController = null
	var melhor_dist: float = alcance
	for no in get_tree().get_nodes_in_group("players"):
		var jogador := no as PlayerController
		if jogador == null or not is_instance_valid(jogador) or not jogador.is_inside_tree():
			continue
		if jogador.esta_em_bolha():
			continue
		var dif: Vector3 = jogador.global_position - global_position
		if absf(dif.y) > 2.6:
			continue
		dif.y = 0.0
		var d: float = dif.length()
		if d < melhor_dist:
			melhor = jogador
			melhor_dist = d
	return melhor


func _direcao_para(ponto: Vector3) -> Vector3:
	var dir: Vector3 = ponto - global_position
	dir.y = 0.0
	return dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
