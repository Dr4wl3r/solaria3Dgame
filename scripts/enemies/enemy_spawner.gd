class_name EnemySpawner
extends Node3D
## Nó reutilizável de spawn por fase/reino: cria `count` inimigos ao redor do ponto (com chão e
## longe dos jogadores), aplica o `kingdom_tier` e gerencia o respawn conforme `respawn_mode`:
## 0 = sem respawn; 1 = respawn ao reiniciar/voltar ao Checkpoint; 2 = respawn por tempo após
## `respawn_delay` s quando faltam inimigos e ninguém está colado no ponto de spawn.

const CENA_MELEE: PackedScene = preload("res://scenes/enemies/EnemyMelee.tscn")
const CENA_RANGED: PackedScene = preload("res://scenes/enemies/EnemyRanged.tscn")

## 0 = Melee (esqueleto guerreiro), 1 = Ranged (esqueleto mago).
@export_enum("Melee", "Ranged") var tipo_inimigo: int = 0
## Cena de inimigo opcional: se definida, tem prioridade sobre tipo_inimigo (precisa herdar EnemyBase).
@export var enemy_scene: PackedScene
@export_range(1, 12) var count: int = 2
## Raio (m) em torno do spawner para sortear pontos de spawn (também vira o raio de patrulha).
@export var spawn_radius: float = 2.5
@export_range(1, 10) var kingdom_tier: int = 1
## 0 = Sem respawn; 1 = Respawn ao reiniciar/voltar ao Checkpoint; 2 = Respawn por tempo.
@export_range(0, 2) var respawn_mode: int = 1
@export var respawn_delay: float = 12.0
## Distância mínima (m) de qualquer jogador para aceitar um ponto de spawn.
@export var distancia_minima_jogador: float = 3.0

var _vivos: Array[EnemyBase] = []
var _tempo_sem: float = 0.0


func _ready() -> void:
	add_to_group("enemy_spawners")
	# Adiado: durante o _ready o pai ainda está montando a cena e não aceita add_child.
	_spawnar_todos.call_deferred()


func _process(delta: float) -> void:
	var ativos: Array[EnemyBase] = []
	for inimigo in _vivos:
		if is_instance_valid(inimigo) and not inimigo.esta_morto():
			ativos.append(inimigo)
	_vivos = ativos
	if respawn_mode != 2:
		return
	if _vivos.size() < count:
		_tempo_sem += delta
		if _tempo_sem >= respawn_delay:
			_tempo_sem = 0.0
			_completar()
	else:
		_tempo_sem = 0.0


func get_vivos() -> int:
	return _vivos.size()


func _cena() -> PackedScene:
	if enemy_scene != null:
		return enemy_scene
	return CENA_RANGED if tipo_inimigo == 1 else CENA_MELEE


func _spawnar_todos() -> void:
	for _i: int in range(count):
		_spawnar_um()


func _completar() -> void:
	while _vivos.size() < count:
		if not _spawnar_um():
			break


func _spawnar_um() -> bool:
	var cena: PackedScene = _cena()
	if cena == null:
		return false
	var ponto: Variant = _ponto_de_spawn()
	if ponto == null:
		return false
	var inimigo := cena.instantiate() as EnemyBase
	if inimigo == null:
		return false
	var pai: Node = get_parent()
	if pai == null:
		inimigo.free()
		return false
	inimigo.kingdom_tier = kingdom_tier
	inimigo.patrol_radius = maxf(spawn_radius, 2.0)
	pai.add_child(inimigo)
	inimigo.global_position = ponto as Vector3
	inimigo.morreu.connect(_on_inimigo_morreu)
	_vivos.append(inimigo)
	return true


## Ponto com chão (raycast na camada World) dentro de spawn_radius, longe de qualquer jogador.
func _ponto_de_spawn() -> Variant:
	if not is_inside_tree():
		return null
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for _t: int in range(8):
		var ang: float = randf_range(0.0, TAU)
		var r: float = randf_range(0.3, maxf(spawn_radius, 0.4))
		var cand: Vector3 = global_position + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		var consulta := PhysicsRayQueryParameters3D.create(
			cand + Vector3(0.0, 2.5, 0.0), cand + Vector3(0.0, -4.0, 0.0), 1)
		var acerto: Dictionary = espaco.intersect_ray(consulta)
		if acerto.is_empty():
			continue
		var ponto: Vector3 = acerto["position"] as Vector3
		if _perto_de_jogador(ponto):
			continue
		return ponto
	return null


func _perto_de_jogador(ponto: Vector3) -> bool:
	for no in get_tree().get_nodes_in_group("players"):
		var jogador := no as PlayerController
		if jogador == null or not is_instance_valid(jogador):
			continue
		var dif: Vector3 = jogador.global_position - ponto
		if absf(dif.y) > 3.0:
			continue
		dif.y = 0.0
		if dif.length() < distancia_minima_jogador:
			return true
	return false


func _on_inimigo_morreu(inimigo: EnemyBase) -> void:
	_vivos.erase(inimigo)
	_tempo_sem = 0.0


## Chamado pela arena ao "Voltar ao Checkpoint" depois do Fim de Jogo: modos 1 e 2 limpam os
## inimigos atuais e renascem todos; modo 0 não repõe os que já morreram.
func ao_voltar_checkpoint() -> void:
	if respawn_mode == 0:
		return
	for inimigo in _vivos.duplicate():
		if is_instance_valid(inimigo) and not inimigo.esta_morto():
			inimigo.despawn_por_queda()
	_vivos.clear()
	_tempo_sem = 0.0
	_spawnar_todos()
