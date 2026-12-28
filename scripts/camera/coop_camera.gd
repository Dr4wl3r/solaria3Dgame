class_name CoopCamera
extends Camera3D
## Câmera diagonal co-op: segue o ponto médio dos jogadores do grupo "players", com zoom dinâmico e limite de separação.

@export_category("Enquadramento")
## Giro horizontal da câmera em graus (0 = câmera atrás em +Z olhando para -Z).
@export var yaw_degrees: float = 45.0
## Inclinação em graus acima da horizontal (quanto maior, mais "de cima").
@export var pitch_degrees: float = 40.0
@export var look_height: float = 1.1
@export var distance_min: float = 11.0
@export var distance_max: float = 18.0
## Separação entre jogadores (em metros) a partir da qual a câmera começa a afastar.
@export var zoom_start_separation: float = 4.0
## Metros extras de distância por metro de separação além de zoom_start_separation.
@export var zoom_per_unit: float = 0.6

@export_category("Suavização")
@export var follow_smoothing: float = 6.0
@export var zoom_smoothing: float = 3.0

@export_category("Limite de separação")
## Distância máxima entre os jogadores; acima disso o mais distante é puxado suavemente para perto do parceiro.
@export var max_distance: float = 14.0
## Rapidez do puxão (1/s): fração do excesso removida por segundo.
@export var tether_speed: float = 10.0

var _target: Vector3 = Vector3.ZERO
var _distance: float = 11.0
var _initialized: bool = false
var _shake_time: float = 0.0
var _shake_duration: float = 0.0
var _shake_intensity: float = 0.0


## Tremor de câmera (não altera o alvo nem o zoom). Chamado por ataques e habilidades.
func screen_shake(intensity: float, duration: float) -> void:
	if duration <= 0.0:
		return
	var restante: float = _shake_intensity * (_shake_time / maxf(_shake_duration, 0.001))
	_shake_intensity = maxf(restante, intensity)
	_shake_duration = duration
	_shake_time = duration


func _ready() -> void:
	current = true
	_distance = distance_min


func _physics_process(delta: float) -> void:
	var jogadores: Array[Node3D] = _jogadores_ativos()
	if jogadores.is_empty():
		return
	_limitar_separacao(jogadores, delta)
	var centro: Vector3 = _centro(jogadores)
	var separacao: float = _separacao_maxima(jogadores)

	var distancia_alvo: float = clampf(
		distance_min + maxf(0.0, separacao - zoom_start_separation) * zoom_per_unit,
		distance_min,
		distance_max
	)
	if not _initialized:
		_initialized = true
		_target = centro
		_distance = distancia_alvo
	else:
		_target = _target.lerp(centro, 1.0 - exp(-follow_smoothing * delta))
		_distance = lerpf(_distance, distancia_alvo, 1.0 - exp(-zoom_smoothing * delta))

	var foco: Vector3 = _target + Vector3(0.0, look_height, 0.0)
	var direcao: Vector3 = _direcao_da_camera()
	global_position = foco + direcao * _distance
	look_at(foco, Vector3.UP)
	_aplicar_shake(delta)


func _aplicar_shake(delta: float) -> void:
	if _shake_time <= 0.0:
		return
	_shake_time = maxf(0.0, _shake_time - delta)
	var peso: float = _shake_time / maxf(_shake_duration, 0.001)
	var deslocamento := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	global_position += global_basis * deslocamento * _shake_intensity * peso
	if _shake_time <= 0.0:
		_shake_intensity = 0.0


## Vetor do foco até a câmera, na diagonal definida por yaw_degrees e pitch_degrees.
func _direcao_da_camera() -> Vector3:
	var yaw: float = deg_to_rad(yaw_degrees)
	var pitch: float = deg_to_rad(pitch_degrees)
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))


func _jogadores_ativos() -> Array[Node3D]:
	var lista: Array[Node3D] = []
	for no: Node in get_tree().get_nodes_in_group("players"):
		if no is Node3D and no.is_inside_tree():
			lista.append(no as Node3D)
	return lista


func _centro(jogadores: Array[Node3D]) -> Vector3:
	var soma := Vector3.ZERO
	for jogador: Node3D in jogadores:
		soma += jogador.global_position
	return soma / float(jogadores.size())


func _separacao_maxima(jogadores: Array[Node3D]) -> float:
	var maior: float = 0.0
	for i: int in range(jogadores.size()):
		for j: int in range(i + 1, jogadores.size()):
			maior = maxf(maior, jogadores[i].global_position.distance_to(jogadores[j].global_position))
	return maior


func _limitar_separacao(jogadores: Array[Node3D], delta: float) -> void:
	if jogadores.size() < 2:
		return
	var centro: Vector3 = _centro(jogadores)
	for i: int in range(jogadores.size()):
		for j: int in range(i + 1, jogadores.size()):
			var a: Node3D = jogadores[i]
			var b: Node3D = jogadores[j]
			var entre: Vector3 = b.global_position - a.global_position
			var distancia: float = entre.length()
			if distancia <= max_distance or distancia < 0.001:
				continue
			var excesso: float = distancia - max_distance
			var passo: float = excesso * clampf(tether_speed * delta, 0.0, 1.0)
			var direcao: Vector3 = entre / distancia
			# Puxa só o mais afastado do centro da câmera.
			if a.global_position.distance_to(centro) > b.global_position.distance_to(centro):
				a.global_position += direcao * passo
			else:
				b.global_position -= direcao * passo
