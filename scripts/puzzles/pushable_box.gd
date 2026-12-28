class_name PushableBox
extends CharacterBody3D
## Caixa empurrável: só se move quando um jogador a segura (Bram [E], Linki [F]) e anda empurrando/puxando
## em linha reta e devagar; manter gravidade real em quedas/bordas. Ondas pesadas (Pisada), a Chuva de
## Raios e arremessos dão impulso e soltam a caixa da mão de quem segura.

@export var tamanho: Vector3 = Vector3(1.0, 1.15, 1.0)
@export var cor: Color = Color(0.76, 0.56, 0.3)
@export var gravidade: float = 25.0
@export var atrito: float = 8.0

var _impulso: Vector3 = Vector3.ZERO
var _posicao_inicial: Vector3 = Vector3.ZERO
var _rotacao_inicial: float = 0.0
var _malha: Node3D
var _agarrador: PlayerController = null
var _rotacao_agarre: float = 0.0
var _levitada: bool = false


func _ready() -> void:
	_posicao_inicial = global_position
	_rotacao_inicial = rotation.y
	_rotacao_agarre = _rotacao_inicial
	var forma := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if forma == null:
		forma = CollisionShape3D.new()
		forma.name = "CollisionShape3D"
		add_child(forma)
	var caixa := BoxShape3D.new()
	caixa.size = tamanho
	forma.shape = caixa
	forma.position = Vector3(0.0, tamanho.y * 0.5, 0.0)

	_malha = Node3D.new()
	_malha.name = "Malha"
	_malha.position = Vector3(0.0, tamanho.y * 0.5, 0.0)
	add_child(_malha)
	CrateVisual.construir(_malha, tamanho, cor, cor.darkened(0.35))


func esta_agarrada() -> bool:
	if _agarrador != null and (not is_instance_valid(_agarrador) or not _agarrador.is_inside_tree()):
		_agarrador = null
	return _agarrador != null


func esta_levitada() -> bool:
	return _levitada


## Chamado pela KillZone quando a caixa cai do mapa: solta mãos/levitação e devolve à origem.
func voltar_para_inicio() -> void:
	if _agarrador != null and is_instance_valid(_agarrador):
		_agarrador.soltar_caixa_por_impulso(self)
	_agarrador = null
	_levitada = false
	_impulso = Vector3.ZERO
	velocity = Vector3.ZERO
	rotation = Vector3(0.0, _rotacao_inicial, 0.0)
	_rotacao_agarre = _rotacao_inicial
	global_position = _posicao_inicial


# --- Levitação (telecinese da Lyra) ---

func can_levitate() -> bool:
	return not esta_agarrada()


func set_levitated(ativo: bool) -> void:
	_levitada = ativo
	if ativo:
		_impulso = Vector3.ZERO
		_rotacao_agarre = rotation.y
		if _agarrador != null:
			_agarrador.soltar_caixa_por_impulso(self)
			_agarrador = null
	else:
		# Solta reto para baixo: zera a velocidade e devolve a gravidade real.
		velocity = Vector3.ZERO


## Arremesso (Lyra [K]): volta a cair e recebe o impulso para frente.
func arremessar(direcao: Vector3, forca: float) -> void:
	_levitada = false
	empurrar(direcao, forca)


func agarrar(por: PlayerController) -> void:
	if _levitada:
		return
	_agarrador = por
	_rotacao_agarre = rotation.y
	_impulso = Vector3.ZERO


func soltar(por: PlayerController) -> void:
	if _agarrador == por:
		_agarrador = null


## Chamado pelo jogador que segura a cada quadro de física: avança a caixa (gravidade real + colisão
## só com o cenário) e devolve o deslocamento horizontal efetivo (zero se bloqueada por parede).
## A rotação fica travada no Y para a caixa nunca tombar.
func avancar_agarrada(velocidade: Vector3, delta: float) -> Vector3:
	if _levitada or not esta_agarrada():
		return Vector3.ZERO
	if not is_on_floor():
		velocity.y -= gravidade * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0
	rotation = Vector3(0.0, _rotacao_agarre, 0.0)
	velocity.x = velocidade.x
	velocity.z = velocidade.z
	var antes: Vector3 = global_position
	move_and_slide()
	var desloc: Vector3 = global_position - antes
	desloc.y = 0.0
	return desloc


func _physics_process(delta: float) -> void:
	if _levitada:
		# Suspensa pela Lyra: sem gravidade nem impulso; a velocidade 3D vem de Levitation.mover.
		# Rotação travada no Y para nunca tombar.
		rotation = Vector3(0.0, _rotacao_agarre, 0.0)
		move_and_slide()
		return
	if esta_agarrada():
		# Quem segura já moveu a caixa neste quadro (avançar_agarrada).
		return
	if not is_on_floor():
		velocity.y -= gravidade * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	var horiz: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	if _impulso.length() > 0.05:
		horiz = horiz.move_toward(_impulso, 40.0 * delta)
		_impulso = _impulso.move_toward(Vector3.ZERO, atrito * delta)
	else:
		horiz = horiz.move_toward(Vector3.ZERO, atrito * 2.0 * delta)
	velocity.x = horiz.x
	velocity.z = horiz.z
	move_and_slide()


func apply_hit(dados: Dictionary) -> void:
	if dados.get("empurrao", false):
		# Golpes com knockback: empurra na própria direção do impacto.
		var dir_impacto: Vector3 = dados.get("direcao", Vector3.ZERO) as Vector3
		dir_impacto.y = 0.0
		if dir_impacto.length_squared() > 0.001:
			empurrar(dir_impacto.normalized(), float(dados.get("forca_empurrao", 7.0)))
		return
	if not dados.get("wave_heavy", false):
		return
	var origem: Vector3 = dados.get("origem", global_position) as Vector3
	var dir: Vector3 = global_position - origem
	dir.y = 0.0
	if dir.length_squared() > 0.001:
		empurrar(dir.normalized(), float(dados.get("forca_empurrao", 8.0)))


func empurrar(direcao: Vector3, forca: float) -> void:
	var d: Vector3 = direcao
	d.y = 0.0
	if d.length_squared() < 0.001:
		return
	_impulso = d.normalized() * forca
	if _agarrador != null:
		_agarrador.soltar_caixa_por_impulso(self)
		_agarrador = null
