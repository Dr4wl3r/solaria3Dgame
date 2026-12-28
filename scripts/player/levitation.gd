class_name Levitation
extends RefCounted
## Telecinesia da Lyra (estilo Magnesis): qualquer nó no grupo "levitavel" que exponha
## can_levitate() -> bool e set_levitated(ativo: bool) pode ser suspenso e movido em 3D.
## Visuais: feixe violeta-ciano saindo da ponta do cajado, anel/sombra de mira projetado no chão
## abaixo do alvo e uma luz suave no objeto suspenso.

const COR_NUCLEO: Color = Color(0.5, 0.96, 1.0, 0.95)
const COR_HALO: Color = Color(0.62, 0.38, 1.0, 0.42)
const COR_ANEIS: Color = Color(0.64, 0.52, 1.0, 0.85)
const VELOCIDADE_MAXIMA: float = 12.0
## Ponta do cajado (staff.gltf: topo do orbe em y = 1,254 no espaço local da arma).
const PONTA_CAJADO: Vector3 = Vector3(0.0, 1.25, 0.0)
const ALTURA_ANEL: float = 0.035


static func pode_levitar(no: Node) -> bool:
	if no == null or not is_instance_valid(no) or not (no is Node3D):
		return false
	if not no.has_method("can_levitate") or not no.has_method("set_levitated"):
		return false
	return bool(no.call("can_levitate"))


## Centro visual do alvo (feixe/impacto): metade de `tamanho` quando existir; parceiro ~1 m.
static func centro(no: Node3D) -> Vector3:
	if no == null or not is_instance_valid(no):
		return Vector3.ZERO
	if no is PlayerController:
		return no.global_position + Vector3(0.0, 1.0, 0.0)
	var tam: Variant = no.get("tamanho")
	if tam is Vector3:
		return no.global_position + Vector3(0.0, (tam as Vector3).y * 0.5, 0.0)
	return no.global_position + Vector3(0.0, 0.5, 0.0)


## Ponto de onde sai o feixe: a ponta do cajado na mão da Lyra.
static func ponta_cajado(arma: Node3D, alternativa: Vector3) -> Vector3:
	if arma != null and is_instance_valid(arma):
		return arma.global_transform * PONTA_CAJADO
	return alternativa


## Move o objeto em direção a `alvo` (velocidade limitada). CharacterBody3D/RigidBody3D por
## velocidade (a física deles resolve paredes); estáticos por deslocamento direto com raycast no
## cenário (layer World), então também não atravessam paredes nem afundam no chão.
static func mover(no: Node3D, alvo: Vector3, delta: float) -> void:
	var d: float = maxf(delta, 0.0001)
	if no is CharacterBody3D:
		(no as CharacterBody3D).velocity = ((alvo - no.global_position) / d).limit_length(VELOCIDADE_MAXIMA)
		return
	if no is RigidBody3D:
		(no as RigidBody3D).linear_velocity = ((alvo - no.global_position) / d).limit_length(VELOCIDADE_MAXIMA)
		return
	var atual: Vector3 = no.global_position
	var quero: Vector3 = atual.move_toward(alvo, VELOCIDADE_MAXIMA * d)
	var dif: Vector3 = quero - atual
	if dif.length() > 0.0001 and no is CollisionObject3D:
		var espaco: PhysicsDirectSpaceState3D = no.get_world_3d().direct_space_state
		var consulta := PhysicsRayQueryParameters3D.create(atual, quero, 1)
		consulta.exclude = [(no as CollisionObject3D).get_rid()]
		var acerto: Dictionary = espaco.intersect_ray(consulta)
		if not acerto.is_empty():
			var ponto: Vector3 = acerto["position"] as Vector3
			var folga: float = maxf(ponto.distance_to(atual) - 0.45, 0.0)
			quero = atual + dif.normalized() * folga
	no.global_position = quero


# --- Visuais ----------------------------------------------------------------------------------

static func _material_aditivo(cor: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = cor
	return mat


static func criar_feixe() -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "FeixeLevitacao"
	raiz.top_level = true
	raiz.visible = false
	for parte: Array in [["Halo", 0.14, COR_HALO], ["Nucleo", 0.05, COR_NUCLEO]]:
		var malha := MeshInstance3D.new()
		malha.name = str(parte[0])
		var cilindro := CylinderMesh.new()
		cilindro.bottom_radius = 0.02
		cilindro.top_radius = float(parte[1])
		cilindro.height = 1.0
		cilindro.radial_segments = 8
		cilindro.rings = 1
		var mat := _material_aditivo(parte[2] as Color)
		cilindro.material = mat
		malha.mesh = cilindro
		malha.material_override = mat
		malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(malha)
	return raiz


## Estica o feixe de `de` (ponta do cajado) até `para` (centro do alvo).
static func posicionar_feixe(feixe: Node3D, de: Vector3, para: Vector3, tempo: float) -> void:
	if feixe == null:
		return
	var dif: Vector3 = para - de
	var comprimento: float = dif.length()
	if comprimento < 0.05:
		feixe.visible = false
		return
	var dir: Vector3 = dif / comprimento
	var base: Basis = Basis(Quaternion(Vector3.UP, dir)) * Basis.from_scale(Vector3(1.0, comprimento, 1.0))
	feixe.global_transform = Transform3D(base, de + dif * 0.5)
	feixe.visible = true
	var halo: MeshInstance3D = feixe.get_node_or_null("Halo") as MeshInstance3D
	if halo != null and halo.material_override is StandardMaterial3D:
		var mat: StandardMaterial3D = halo.material_override as StandardMaterial3D
		mat.albedo_color = Color(COR_HALO.r, COR_HALO.g, COR_HALO.b, COR_HALO.a * (0.78 + 0.22 * sin(tempo * 8.0)))


## Anel/sombra de mira (octogonal) que fica rente ao chão abaixo do alvo.
static func criar_marcador() -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "MarcadorLevitacao"
	raiz.top_level = true
	raiz.visible = false
	var mat := _material_aditivo(COR_ANEIS)
	for parte: Array in [["Anel", 0.55, 0.08, 0.03], ["Miolo", 0.2, 0.05, 0.025]]:
		var mi := MeshInstance3D.new()
		mi.name = str(parte[0])
		mi.mesh = CrystalVisual.criar_malha_aro(float(parte[1]), float(parte[2]), float(parte[3]), 8, PI / 8.0)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0.0, 0.0 if parte[0] == "Anel" else 0.004, 0.0)
		raiz.add_child(mi)
	return raiz


## Projeta o anel no chão diretamente abaixo de `posicao` (raycast para baixo); oculta sem chão.
static func posicionar_marcador(marcador: Node3D, mundo: World3D, posicao: Vector3, tempo: float) -> void:
	if marcador == null:
		return
	if mundo == null:
		marcador.visible = false
		return
	var espaco: PhysicsDirectSpaceState3D = mundo.direct_space_state
	var consulta := PhysicsRayQueryParameters3D.create(
		posicao + Vector3(0.0, 0.4, 0.0), posicao + Vector3(0.0, -30.0, 0.0), 1)
	var acerto: Dictionary = espaco.intersect_ray(consulta)
	if acerto.is_empty():
		marcador.visible = false
		return
	var ponto: Vector3 = acerto["position"] as Vector3
	marcador.global_position = ponto + Vector3(0.0, ALTURA_ANEL, 0.0)
	marcador.rotation.y = tempo * 0.9
	marcador.scale = Vector3.ONE * (0.98 + 0.05 * sin(tempo * 6.0))
	marcador.visible = true


## Luz suave violeta-ciano que acompanha o objeto suspenso.
static func criar_luz() -> OmniLight3D:
	var luz := OmniLight3D.new()
	luz.name = "LuzLevitacao"
	luz.top_level = true
	luz.visible = false
	luz.light_color = Color(0.62, 0.62, 1.0)
	luz.light_energy = 0.9
	luz.omni_range = 3.0
	luz.shadow_enabled = false
	return luz
