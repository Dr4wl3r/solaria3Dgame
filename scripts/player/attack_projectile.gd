class_name AttackProjectile
extends Area3D
## Projétil dos ataques à distância: orbe da Lyra e virote real (arrow_crossbow) do Linki.
## Atinge corpos/áreas com apply_hit na layer Interactables/Enemies.

const CENA_SETA: PackedScene = preload("res://assets/models/kaykit_adventurers/Assets/gltf/arrow_crossbow.gltf")

var _direcao: Vector3 = Vector3.FORWARD
var _velocidade: float = 20.0
var _alcance: float = 20.0
var _distancia: float = 0.0
var _dados: Dictionary = {}
var _ativo: bool = false
var _malha: MeshInstance3D
var _material: StandardMaterial3D
var _luz: OmniLight3D
var _brilho: MeshInstance3D
var _brilho_material: StandardMaterial3D


func _ready() -> void:
	_malha = MeshInstance3D.new()
	_malha.name = "Orbe"
	var esfera := SphereMesh.new()
	esfera.radius = 0.14
	esfera.height = 0.28
	esfera.radial_segments = 12
	esfera.rings = 6
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.albedo_color = Color(0.6, 0.85, 1.0)
	_material.emission_enabled = true
	_material.emission = Color(0.6, 0.85, 1.0)
	_material.emission_energy_multiplier = 1.2
	esfera.material = _material
	_malha.mesh = esfera
	_malha.scale = Vector3(1.0, 1.0, 3.2)
	_malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_malha)
	_luz = OmniLight3D.new()
	_luz.name = "Luz"
	_luz.light_color = Color(0.6, 0.85, 1.0)
	_luz.light_energy = 1.6
	_luz.omni_range = 3.0
	add_child(_luz)
	body_entered.connect(_on_body_entered)


func configurar(direcao: Vector3, velocidade: float, cor: Color, alcance: float, dados: Dictionary, virote: bool = false) -> void:
	_direcao = direcao.normalized() if direcao.length_squared() > 0.0001 else Vector3.FORWARD
	_velocidade = velocidade
	_alcance = alcance
	_dados = dados
	if _material != null:
		_material.albedo_color = cor
		_material.emission = cor
	if _luz != null:
		_luz.light_color = cor
	if virote:
		_usar_visual_virote(cor)
	global_basis = Basis.looking_at(_direcao, Vector3.UP)
	_ativo = true


## Troca o orbe pelo modelo real da flecha (ponta em +Z local → girado em Y para voar em -Z, a frente do projétil).
func _usar_visual_virote(cor: Color) -> void:
	if _malha != null:
		_malha.visible = false
	var seta: Node3D = CENA_SETA.instantiate() as Node3D
	if seta != null:
		seta.name = "Virote"
		seta.rotation.y = PI
		seta.scale = Vector3.ONE * 1.2
		add_child(seta)
	_brilho_material = StandardMaterial3D.new()
	_brilho_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_brilho_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_brilho_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_brilho_material.albedo_color = Color(cor.r, cor.g, cor.b, 0.75)
	var esfera := SphereMesh.new()
	esfera.radius = 0.07
	esfera.height = 0.14
	esfera.radial_segments = 10
	esfera.rings = 5
	esfera.material = _brilho_material
	_brilho = MeshInstance3D.new()
	_brilho.name = "BrilhoPonta"
	_brilho.mesh = esfera
	_brilho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_brilho.position = Vector3(0.0, 0.0, -0.42)
	_brilho.scale = Vector3(0.8, 0.8, 3.2)
	add_child(_brilho)
	if _luz != null:
		_luz.light_energy = 2.2 if _dados.get("heavy", false) else 1.4
		_luz.omni_range = 3.6 if _dados.get("heavy", false) else 2.6


func _physics_process(delta: float) -> void:
	if not _ativo:
		return
	# Orbe/virote acertando a bolha do parceiro no Co-op revive com corações.
	if _acertar_bolha():
		return
	var passo: float = _velocidade * delta
	global_position += _direcao * passo
	_distancia += passo
	if _distancia >= _alcance:
		_dissipar()


func _on_body_entered(corpo: Node3D) -> void:
	if not _ativo:
		return
	_ativo = false
	var pesado: bool = _dados.get("heavy", false)
	if corpo.has_method("apply_hit"):
		_dados["direcao"] = _direcao
		_dados["posicao"] = global_position
		corpo.apply_hit(_dados)
		if pesado:
			var fonte: Variant = _dados.get("source", null)
			if is_instance_valid(fonte) and fonte.has_method("notificar_acerto_pesado"):
				fonte.notificar_acerto_pesado()
	var cor: Color = _material.albedo_color if _material != null else Color(1.0, 0.8, 0.4)
	PuzzleFx.criar_explosao(get_parent(), global_position, cor, 10 if pesado else 5, 2.6, 0.06, 0.3)
	queue_free()


## Verdadeiro se o projétil encostou numa bolha (jogador em bolha) e o reviveu.
func _acertar_bolha() -> bool:
	if not is_inside_tree():
		return false
	for no in get_tree().get_nodes_in_group("players"):
		var jogador := no as PlayerController
		if jogador == null or not is_instance_valid(jogador) or not jogador.esta_em_bolha():
			continue
		if (jogador.global_position + Vector3(0.0, 0.75, 0.0)).distance_to(global_position) <= 0.85:
			jogador.reviver()
			_dissipar()
			return true
	return false


func _dissipar() -> void:
	_ativo = false
	queue_free()
