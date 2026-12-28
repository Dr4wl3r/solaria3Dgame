class_name DestructibleProp
extends StaticBody3D
## Caixote de madeira: quebra com QUALQUER ataque (machado, orbe, pulso, espada, raio ou sísmico).

signal broken

## Altura >= 1,25 para ser atingido por projéteis na altura do peito (y ~1,25).
@export var tamanho: Vector3 = Vector3(0.95, 1.25, 0.95)
@export var cor: Color = Color(0.68, 0.48, 0.26)
@export var cor_moldura: Color = Color(0.45, 0.29, 0.15)
## Caixote leve: pode ser levitado pela Lyra (can_levitate/set_levitated).
@export var levitavel: bool = true
@export var gravidade: float = 25.0
## Chance (0..1) de soltar 1–2 Lascas de Sol ao quebrar.
@export_range(0.0, 1.0) var chance_lascas: float = 0.65
@export var lascas_min: int = 1
@export var lascas_max: int = 2
## Chance (0..1) de soltar um HeartPickup (coração de cura) ao quebrar.
@export_range(0.0, 1.0) var chance_coracao: float = 0.15

var _rng := RandomNumberGenerator.new()
var _malha: Node3D
var _quebrado: bool = false
var _levitado: bool = false
var _caindo: bool = false
var _arremessado: bool = false
var _vel: Vector3 = Vector3.ZERO


func _ready() -> void:
	_rng.seed = int(get_instance_id()) & 0x7fffffff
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
	CrateVisual.construir(_malha, tamanho, cor, cor_moldura)


# --- Levitação (telecinese da Lyra) ---

func can_levitate() -> bool:
	return levitavel and not _quebrado and not _caindo and not _arremessado


func set_levitated(ativo: bool) -> void:
	if _quebrado:
		return
	_levitado = ativo
	if ativo:
		_caindo = false
		_arremessado = false
		_vel = Vector3.ZERO
	else:
		# Soltar: cai com suavidade de onde estiver (sem quebrar ao pousar).
		_caindo = true
		_vel = Vector3.ZERO


## Arremesso (Lyra [K]): voa para frente com knockback e quebra ao bater no chão ou num obstáculo.
func arremessar(direcao: Vector3, forca: float) -> void:
	if _quebrado:
		return
	var dir: Vector3 = direcao
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		dir = Vector3.FORWARD
	_levitado = false
	_caindo = false
	_arremessado = true
	_vel = dir.normalized() * forca + Vector3.UP * forca * 0.28


func _physics_process(delta: float) -> void:
	if _levitado or _quebrado or (not _caindo and not _arremessado):
		return
	_vel.y -= gravidade * delta
	var passo: Vector3 = _vel * delta
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var centro: Vector3 = global_position + Vector3(0.0, 0.5, 0.0)
	# Obstáculo na horizontal (parede, caixa, outro caixote): para ali e, se foi arremessado, quebra.
	var plano := Vector3(passo.x, 0.0, passo.z)
	if plano.length() > 0.0001:
		var consulta := PhysicsRayQueryParameters3D.create(centro, centro + plano + plano.normalized() * 0.35, 1)
		consulta.exclude = [get_rid()]
		if not espaco.intersect_ray(consulta).is_empty():
			_pousar()
			return
	global_position += passo
	# Chão logo abaixo da base.
	var origem: Vector3 = global_position + Vector3(0.0, 0.5, 0.0)
	var queda := PhysicsRayQueryParameters3D.create(origem, origem + Vector3(0.0, -1.1, 0.0), 1)
	queda.exclude = [get_rid()]
	var chao: Dictionary = espaco.intersect_ray(queda)
	if not chao.is_empty():
		global_position.y = (chao["position"] as Vector3).y
		_pousar()


func _pousar() -> void:
	var era_arremesso: bool = _arremessado
	_caindo = false
	_arremessado = false
	_vel = Vector3.ZERO
	if era_arremesso:
		apply_hit({"heavy": true})


func apply_hit(dados: Dictionary) -> void:
	if _quebrado:
		return
	var quebra: bool = dados.get("heavy", false) or dados.get("ranged", false) or dados.get("sword", false) or dados.get("wave_heavy", false) or dados.get("impacto_queda", false)
	if not quebra:
		return
	_quebrado = true
	broken.emit()
	var centro: Vector3 = global_position + Vector3(0.0, tamanho.y * 0.5, 0.0)
	PuzzleFx.criar_explosao(get_parent(), centro, cor, 12, 4.2, 0.13, 0.75, &"lasca")
	PuzzleFx.criar_explosao(get_parent(), centro, cor_moldura, 6, 3.0, 0.09, 0.6, &"lasca")
	_soltar_recompensas()
	queue_free()


func _soltar_recompensas() -> void:
	var pai: Node = get_parent()
	if pai == null:
		return
	if _rng.randf() < chance_lascas:
		var qtd: int = _rng.randi_range(maxi(lascas_min, 1), maxi(lascas_max, maxi(lascas_min, 1)))
		for i: int in range(qtd):
			var lasca := SolShardPickup.new()
			var ang: float = TAU * float(i) / float(maxi(qtd, 1)) + _rng.randf_range(-0.4, 0.4)
			pai.add_child(lasca)
			lasca.global_position = global_position + Vector3(cos(ang) * 0.35, 0.0, sin(ang) * 0.35)
	if _rng.randf() < chance_coracao:
		var coracao := HeartPickup.new()
		pai.add_child(coracao)
		coracao.global_position = global_position
