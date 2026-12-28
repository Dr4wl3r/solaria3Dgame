class_name PuzzleFx
extends RefCounted
## Efeitos visuais simples compartilhados pelo kit de puzzles e ataques.


## Partículas de impacto. formato: &"faisca" (esferas pequenas que somem em fade),
## &"lasca" (estilhaços finos de madeira/pedra, menores e mais espaçados).
static func criar_explosao(pai: Node, pos: Vector3, cor: Color, quantidade: int = 16, velocidade: float = 5.0, tamanho: float = 0.12, duracao: float = 0.7, formato: StringName = &"faisca") -> CPUParticles3D:
	if pai == null or not pai.is_inside_tree():
		return null
	# Faíscas usam a textura macia do VfxHelper (nada de quadrado sem textura);
	# só as lascas continuam como cacos 3D de madeira/pedra.
	if formato != &"lasca":
		return VfxHelper.explosao(pai, pos, cor, quantidade, velocidade, maxf(tamanho * 2.2, 0.12), duracao, &"brilho")
	var particulas := CPUParticles3D.new()
	particulas.one_shot = true
	particulas.emitting = false
	particulas.amount = maxi(quantidade, 1)
	particulas.lifetime = duracao
	particulas.explosiveness = 1.0
	particulas.direction = Vector3.UP
	particulas.spread = 180.0
	particulas.initial_velocity_min = velocidade * 0.5
	particulas.initial_velocity_max = velocidade
	particulas.gravity = Vector3(0.0, -12.0, 0.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = cor
	var malha: PrimitiveMesh
	if formato == &"lasca":
		var caixa := BoxMesh.new()
		caixa.size = Vector3(tamanho * 0.45, tamanho * 0.22, tamanho * 1.5)
		malha = caixa
		particulas.angular_velocity_min = -420.0
		particulas.angular_velocity_max = 420.0
		particulas.gravity = Vector3(0.0, -15.0, 0.0)
	else:
		var esfera := SphereMesh.new()
		esfera.radius = tamanho * 0.5
		esfera.height = tamanho
		esfera.radial_segments = 6
		esfera.rings = 4
		malha = esfera
		particulas.angular_velocity_min = 0.0
		particulas.angular_velocity_max = 0.0
	malha.material = material
	particulas.mesh = malha
	# Fade suave: opacidade 1 → 0 ao longo da vida (blend aditivo para faíscas).
	if formato != &"lasca":
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var gradiente := Gradient.new()
	gradiente.set_color(0, Color(cor.r, cor.g, cor.b, 1.0))
	gradiente.set_color(1, Color(cor.r, cor.g, cor.b, 0.0))
	particulas.color_ramp = gradiente
	pai.add_child(particulas)
	particulas.global_position = pos
	particulas.emitting = true
	var id_lasca: int = particulas.get_instance_id()
	var temporizador: SceneTreeTimer = pai.get_tree().create_timer(duracao + 0.4)
	temporizador.timeout.connect(func() -> void:
		var obj: Object = instance_from_id(id_lasca)
		if obj != null and obj is Node and is_instance_valid(obj):
			(obj as Node).queue_free())
	return particulas


## Gema flat-shaded (bipirâmide hexagonal, quinas afiadas via CrystalVisual) com material de cristal
## controlado: cor saturada, brilho suave e emissão mapeada para 0,30–0,55 (nunca estoura para branco).
static func criar_malha_gema(cor: Color, raio: float, altura: float, emissao: float = 1.5, translucida: bool = false) -> Array:
	var malha: ArrayMesh = CrystalVisual.criar_malha_gema(raio, altura)
	var cor_final: Color = Color(cor.r, cor.g, cor.b, minf(cor.a, 0.92)) if translucida else Color(cor.r, cor.g, cor.b, 1.0)
	var brilho: Color = cor_final.lightened(0.22)
	var energia: float = clampf(emissao * 0.25, CrystalVisual.EMISSAO_MIN, CrystalVisual.EMISSAO_MAX)
	var material: StandardMaterial3D = CrystalVisual.criar_material_cristal(cor_final, brilho, energia)
	return [malha, material]
