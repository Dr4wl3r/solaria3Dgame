class_name KillZone
extends Area3D
## Zona de queda abaixo da arena: o jogador que cair volta ao último Checkpoint ativo (ou à posição
## inicial) e a PushableBox volta à posição de origem dela, evitando softlock de puzzle.

const TAMANHO_PADRAO := Vector3(60.0, 3.0, 60.0)

## Corações perdidos ao cair no vazio.
@export var fall_damage: int = 1


func _ready() -> void:
	add_to_group("kill_zone")
	collision_layer = 0
	collision_mask = 2 | 4 | 32
	monitoring = true
	monitorable = false
	if get_node_or_null("CollisionShape3D") == null and get_child_count() == 0:
		# Sem forma definida na cena: cria uma caixa larga abaixo da arena.
		var forma := CollisionShape3D.new()
		forma.name = "CollisionShape3D"
		var caixa := BoxShape3D.new()
		caixa.size = TAMANHO_PADRAO
		forma.shape = caixa
		add_child(forma)
	body_entered.connect(_on_body_entered)


func _physics_process(_delta: float) -> void:
	if not monitoring:
		return
	# Também varre sobreposições: pega corpos que já nasceram/entraram dentro da zona sem emitir sinal.
	for corpo in get_overlapping_bodies():
		_tratar(corpo)


func _on_body_entered(corpo: Node3D) -> void:
	_tratar(corpo)


func _tratar(corpo: Node) -> void:
	if corpo is PlayerController:
		var jogador := corpo as PlayerController
		if jogador.is_inside_tree() and not jogador.esta_em_bolha():
			if fall_damage > 0:
				jogador.cair_no_vazio(fall_damage)
			else:
				jogador.voltar_ao_checkpoint()
	elif corpo is PushableBox:
		_soltar_levitacao(corpo)
		(corpo as PushableBox).voltar_para_inicio()
	elif corpo is EnemyBase:
		_soltar_levitacao(corpo)
		(corpo as EnemyBase).despawn_por_queda()
	elif corpo != null and corpo.has_method("voltar_para_inicio"):
		_soltar_levitacao(corpo)
		corpo.call("voltar_para_inicio")


## Se a Lyra estiver levitando o objeto que caiu, solta antes de devolvê-lo ao lugar.
func _soltar_levitacao(alvo: Node) -> void:
	for jogador in get_tree().get_nodes_in_group("players"):
		if jogador.has_method("soltar_se_levitando"):
			jogador.soltar_se_levitando(alvo)
