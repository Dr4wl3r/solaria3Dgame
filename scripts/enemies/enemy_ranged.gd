class_name EnemyRanged
extends EnemyBase
## Esqueleto mago: mantém distância (~11 m), carrega uma CHAMA crescente na ponta do cajado por
## ~0,5 s e dispara um projétil de FOGO (EnemyProjectile) que tira 1 coração. Continua mirando a
## Lyra mesmo dentro da Coroa de Cristais; é o projétil que explode contra o cristal mais próximo.

@export var detection_range: float = 14.0
## Distância que tenta manter do alvo.
@export var preferred_distance: float = 11.0
## Se o alvo chegar mais perto que isso, recua.
@export var min_distance: float = 5.5
@export var attack_cooldown: float = 2.2
## Tempo (s) de telegrafo antes de disparar.
@export var attack_windup: float = 0.5
@export var projectile_speed: float = 9.5
@export var projectile_range: float = 18.0
@export var projectile_cor: Color = EnemyProjectile.COR_FOGO
@export var projectile_cor_nucleo: Color = EnemyProjectile.COR_NUCLEO
@export var charge_radius: float = 0.17

var _cd_ataque: float = 0.0
var _tempo_golpe: float = -1.0
var _alvo: PlayerController
var _chama_carga: Node3D
var _ponta_local: Vector3 = Vector3(0.0, 1.25, 0.0)
var _ponta_conhecida: bool = false
var _tempo_pulso: float = 0.0


func _cancelar_acao() -> void:
	_tempo_golpe = -1.0
	_remover_carga()


func _process(delta: float) -> void:
	if _chama_carga == null or not is_instance_valid(_chama_carga):
		return
	_tempo_pulso += delta
	_chama_carga.global_position = _posicao_ponta()
	var pulso: float = 1.0 + 0.12 * sin(_tempo_pulso * 32.0)
	var base: float = float(_chama_carga.get_meta("escala_base", 1.0))
	_chama_carga.scale = Vector3(pulso, pulso * 1.08, pulso) * base


func _atualizar_ia(delta: float) -> void:
	if _cd_ataque > 0.0:
		_cd_ataque = maxf(0.0, _cd_ataque - delta)
	if _tempo_golpe >= 0.0:
		_atualizar_disparo(delta)
		return
	var alvo: PlayerController = _alvo_mais_proximo(detection_range)
	if alvo == null:
		_alvo = null
		_mover(Vector3.ZERO, 0.0, delta, false)
		_play(&"Idle_A")
		return
	_alvo = alvo
	var dir: Vector3 = _direcao_para(alvo.global_position)
	var dif: Vector3 = alvo.global_position - global_position
	dif.y = 0.0
	var dist: float = dif.length()
	_olhar_para(dir, delta, 9.0)
	if dist < min_distance:
		_mover(-dir, move_speed, delta)
		_play(&"Walking_A")
	elif dist > preferred_distance:
		_mover(dir, move_speed, delta)
		_play(&"Walking_A")
	else:
		_mover(Vector3.ZERO, 0.0, delta, false)
		_play(&"Idle_A")
	if dist <= detection_range and _cd_ataque <= 0.0 and not _animacao_em_acao():
		_iniciar_disparo()


func _iniciar_disparo() -> void:
	_tempo_golpe = attack_windup
	_cd_ataque = attack_cooldown
	_tocar_acao(&"Throw", attack_windup + 0.15)
	_remover_carga()
	if not is_inside_tree():
		return
	# Chama crescendo na ponta do cajado (caveira): mesma chama do projétil, escala 0.2 -> 1.0.
	_chama_carga = EnemyProjectile.criar_chama(projectile_cor, projectile_cor_nucleo, charge_radius, 2.4)
	_chama_carga.name = "ChamaCajado"
	_chama_carga.set_meta("escala_base", 0.15)
	_chama_carga.scale = Vector3.ONE * 0.15
	add_child(_chama_carga)
	_chama_carga.global_position = _posicao_ponta()
	_tempo_pulso = 0.0
	var t := _chama_carga.create_tween()
	t.tween_method(_definir_escala_carga, 0.15, 1.0, maxf(attack_windup, 0.05)).set_ease(Tween.EASE_IN)


func _definir_escala_carga(escala: float) -> void:
	if _chama_carga != null and is_instance_valid(_chama_carga):
		_chama_carga.set_meta("escala_base", escala)


func _atualizar_disparo(delta: float) -> void:
	var alvo: PlayerController = _alvo
	if alvo == null or not _alvo_valido(alvo):
		alvo = _alvo_mais_proximo(detection_range)
		_alvo = alvo
	if alvo != null:
		# Mira normalmente mesmo com a Lyra protegida pela Coroa de Cristais.
		_olhar_para(_direcao_para(alvo.global_position), delta, 14.0)
	_mover(Vector3.ZERO, 0.0, delta, false)
	_tempo_golpe -= delta
	if _tempo_golpe <= 0.0:
		_tempo_golpe = -1.0
		if alvo != null and _alvo_valido(alvo):
			_disparar(alvo)
		_remover_carga()


func _alvo_valido(jogador: PlayerController) -> bool:
	return is_instance_valid(jogador) and jogador.is_inside_tree() and not jogador.esta_em_bolha()


func _remover_carga() -> void:
	if _chama_carga != null and is_instance_valid(_chama_carga):
		_chama_carga.queue_free()
	_chama_carga = null


## Ponto da ponta do cajado (ou da mão) em coordenadas globais.
func _posicao_ponta() -> Vector3:
	if _arma != null and is_instance_valid(_arma):
		if not _ponta_conhecida:
			_ponta_local = _calcular_ponta_local(_arma)
			_ponta_conhecida = true
		return _arma.global_transform * _ponta_local
	return global_position + Vector3(0.0, 1.25, 0.0) + global_basis.z * 0.5


## Extremidade mais distante do cajado em espaço local do nó da arma (topo da caveira).
func _calcular_ponta_local(arma: Node3D) -> Vector3:
	var melhor: Vector3 = Vector3.ZERO
	var melhor_dist: float = -1.0
	var malhas: Array[Node] = arma.find_children("*", "MeshInstance3D", true, false)
	for no in malhas:
		var mi := no as MeshInstance3D
		if mi.mesh == null:
			continue
		var caixa: AABB = mi.get_aabb()
		var rel: Transform3D = arma.global_transform.affine_inverse() * mi.global_transform
		for i in 8:
			var canto: Vector3 = rel * caixa.get_endpoint(i)
			var d: float = canto.length_squared()
			if d > melhor_dist:
				melhor_dist = d
				melhor = canto
	if melhor_dist < 0.0:
		return Vector3(0.0, 0.9, 0.0)
	return melhor


func _disparar(alvo: PlayerController) -> void:
	var pai: Node = get_parent()
	if pai == null or not is_inside_tree():
		return
	var dir: Vector3 = _direcao_para(alvo.global_position)
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		dir = -global_basis.z
	dir = dir.normalized()
	var origem: Vector3 = _posicao_ponta() + dir * 0.15
	var ponto_alvo: Vector3 = alvo.global_position + Vector3(0.0, 0.95, 0.0)
	var proj := EnemyProjectile.new()
	proj.dano = attack_damage
	proj.cor = projectile_cor
	proj.cor_nucleo = projectile_cor_nucleo
	proj.velocidade = projectile_speed
	proj.alcance = projectile_range
	pai.add_child(proj)
	proj.configurar(origem, ponto_alvo - origem, projectile_speed, projectile_range)
