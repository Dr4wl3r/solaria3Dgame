class_name HeartPickup
extends Area3D
## Coração de cura dropado por inimigos: flutua, gira devagar e brilha. Ao encostar num jogador
## vivo com vida abaixo do máximo, cura 1 coração; não é consumido se o jogador estiver cheio.
## Desaparece sozinho após ~20 s (piscando nos últimos segundos).

@export var duracao_vida: float = 20.0
@export var cura: int = 1
@export var raio_coleta: float = 0.62
@export var cor_heart: Color = Color(0.95, 0.18, 0.28)
@export var cor_brilho: Color = Color(1.0, 0.58, 0.68)

const ALTURA: float = 0.62
const ESCALA: float = 0.011

var _tempo: float = 0.0
var _vida: float = 20.0
var _malha: MeshInstance3D
var _luz: OmniLight3D
var _coletado: bool = false


func _ready() -> void:
	add_to_group("heart_pickup")
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	_vida = duracao_vida
	var forma := CollisionShape3D.new()
	forma.name = "Coleta"
	var esfera := SphereShape3D.new()
	esfera.radius = raio_coleta
	forma.shape = esfera
	forma.position = Vector3(0.0, ALTURA, 0.0)
	add_child(forma)
	_montar_visual()


func _montar_visual() -> void:
	_malha = MeshInstance3D.new()
	_malha.name = "Coracao"
	_malha.mesh = _construir_malha_coracao()
	var mat: StandardMaterial3D = CrystalVisual.criar_material_cristal(cor_heart, cor_brilho, CrystalVisual.EMISSAO_BRILO)
	mat.emission_energy_multiplier = 0.55
	_malha.material_override = mat
	_malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_malha.position = Vector3(0.0, ALTURA, 0.0)
	add_child(_malha)
	_luz = OmniLight3D.new()
	_luz.name = "BrilhoCoracao"
	_luz.light_color = cor_brilho
	_luz.light_energy = 0.7
	_luz.omni_range = 2.0
	_luz.position = Vector3(0.0, ALTURA + 0.1, 0.0)
	add_child(_luz)


func _process(delta: float) -> void:
	if _coletado:
		return
	_tempo += delta
	_vida -= delta
	if _malha != null:
		_malha.position.y = ALTURA + 0.09 * sin(_tempo * 2.8)
		_malha.rotation.y += delta * 1.4
		_malha.scale = Vector3.ONE * (1.0 + 0.05 * sin(_tempo * 4.2))
	if _luz != null:
		_luz.light_energy = 0.65 + 0.2 * sin(_tempo * 5.0)
	# Pisca nos últimos 3 s antes de desaparecer.
	if _vida < 3.0:
		var visivel: bool = fmod(_vida, 0.3) > 0.12
		if _malha != null:
			_malha.visible = visivel
		if _luz != null:
			_luz.visible = visivel
	if _vida <= 0.0:
		queue_free()


func _physics_process(_delta: float) -> void:
	if _coletado:
		return
	for corpo in get_overlapping_bodies():
		var jogador := corpo as PlayerController
		if jogador == null or not is_instance_valid(jogador):
			continue
		if jogador.esta_em_bolha():
			continue
		if jogador.get_hp() >= jogador.get_max_hp():
			# Cheio: não consome, continua esperando o jogador levar dano.
			continue
		jogador.heal(cura)
		_coletado = true
		var pai: Node = get_parent()
		if pai != null:
			var centro: Vector3 = global_position + Vector3(0.0, ALTURA, 0.0)
			VfxHelper.fagulhas_espiral(pai, centro, cor_brilho, 10, 0.2, 1.6, 0.5, 3.5)
			VfxHelper.flash_brilho(pai, centro, cor_brilho, 1.0, 0.2)
			VfxHelper.numero(pai, centro + Vector3(0.0, 0.3, 0.0), "+%d" % cura, Color(0.45, 1.0, 0.55), 0.85)
		SfxManager.tocar(&"cura", -2.0)
		queue_free()
		return


## Coração 3D estilizado: prisma extrudado a partir da curva clássica do coração (flat-shaded).
func _construir_malha_coracao() -> ArrayMesh:
	var n: int = 24
	var contorno: PackedVector2Array = PackedVector2Array()
	for k: int in range(n):
		var t: float = TAU * float(k) / float(n)
		var x: float = 16.0 * pow(sin(t), 3.0) * ESCALA
		var y: float = (13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) * ESCALA
		contorno.append(Vector2(x, y - 0.02))
	var z: float = 0.075
	var frente := Vector3(0.0, 0.0, z)
	var tras := Vector3(0.0, 0.0, -z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in range(n):
		var a: Vector2 = contorno[k]
		var b: Vector2 = contorno[(k + 1) % n]
		var a3 := Vector3(a.x, a.y, 0.0)
		var b3 := Vector3(b.x, b.y, 0.0)
		# Faces da frente e de trás (leque no centro).
		st.add_vertex(frente)
		st.add_vertex(a3 + frente)
		st.add_vertex(b3 + frente)
		st.add_vertex(tras)
		st.add_vertex(b3 + tras)
		st.add_vertex(a3 + tras)
		# Laterais.
		st.add_vertex(a3 + frente)
		st.add_vertex(a3 + tras)
		st.add_vertex(b3 + tras)
		st.add_vertex(a3 + frente)
		st.add_vertex(b3 + tras)
		st.add_vertex(b3 + frente)
	st.generate_normals()
	return st.commit()
