class_name PrismVisual
extends RefCounted
## Montagem visual dos 6 Prismas (Fragmentos Menores) — um corte flat-shaded, uma moldura metálica e um
## ornamento giratório próprio por faceta do Coração de Solária (paletas em CrystalVisual.FACETAS).


## Cria o pivô "Malha" em `pai` com "Cristal" (corte), "Moldura" (metal) e "Ornamento" (pivô giratório).
## Retorna {"pivo", "cristal", "moldura", "ornamento", "girar": [[Node3D, Vector3(rad/s)], ...]}.
static func montar(pai: Node3D, facet_id: int) -> Dictionary:
	var paleta: Dictionary = CrystalVisual.faceta(facet_id)
	var id: int = int(paleta["id"])
	var pivo := Node3D.new()
	pivo.name = "Malha"
	pai.add_child(pivo)

	var cristal := MeshInstance3D.new()
	cristal.name = "Cristal"
	cristal.mesh = CrystalVisual.criar_malha_prisma(id)
	cristal.material_override = CrystalVisual.criar_material_faceta(id)
	cristal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivo.add_child(cristal)

	var moldura := MeshInstance3D.new()
	moldura.name = "Moldura"
	moldura.mesh = CrystalVisual.criar_malha_moldura_prisma(id)
	moldura.material_override = CrystalVisual.criar_material_metal_faceta(id)
	moldura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivo.add_child(moldura)

	var ornamento := Node3D.new()
	ornamento.name = "Ornamento"
	pivo.add_child(ornamento)
	var girar: Array = []
	var material: StandardMaterial3D = CrystalVisual.criar_material_ornamento_faceta(id)

	match str(paleta["ornamento"]):
		"aro_inclinado":
			var aro := _criar_peca("Aro", CrystalVisual.criar_malha_aro(0.36, 0.03, 0.022, 8), material, ornamento)
			aro.rotation.x = deg_to_rad(24.0)
			girar.append([ornamento, Vector3(0.0, 1.25, 0.0)])
		"brasas":
			for i: int in range(2):
				var brasa := _criar_peca("Brasa%d" % i, CrystalVisual.criar_malha_lanca(0.03, 0.07, 0.075, 0.03, 4, 0.0), material, ornamento)
				var a: float = PI * float(i)
				brasa.position = Vector3(cos(a) * 0.36, 0.05 * float(i * 2 - 1), sin(a) * 0.36)
				brasa.rotation = Vector3(deg_to_rad(18.0), a, deg_to_rad(22.0))
			girar.append([ornamento, Vector3(0.0, 1.5, 0.0)])
		"aneis_vento":
			var aro_a := _criar_peca("AroA", CrystalVisual.criar_malha_aro(0.36, 0.03, 0.022, 8), material, ornamento)
			aro_a.position = Vector3(0.0, 0.07, 0.0)
			var aro_b := _criar_peca("AroB", CrystalVisual.criar_malha_aro(0.27, 0.026, 0.02, 6), material, ornamento)
			aro_b.position = Vector3(0.0, -0.07, 0.0)
			girar.append([aro_a, Vector3(0.0, 1.6, 0.0)])
			girar.append([aro_b, Vector3(0.0, -1.9, 0.0)])
		"fragmentos":
			for i: int in range(3):
				var frag := _criar_peca("Fragmento%d" % i, CrystalVisual.criar_malha_lanca(0.035, 0.085, 0.085, 0.03, 4, 0.0), material, ornamento)
				var a: float = TAU * float(i) / 3.0
				frag.position = Vector3(cos(a) * 0.36, 0.06 * float(i - 1), sin(a) * 0.36)
				frag.rotation = Vector3(deg_to_rad(20.0), a, deg_to_rad(-16.0))
			girar.append([ornamento, Vector3(0.0, -1.3, 0.0)])
		"halo_geometrico":
			var halo_a := _criar_peca("HaloA", CrystalVisual.criar_malha_aro(0.38, 0.022, 0.018, 6), material, ornamento)
			halo_a.rotation = Vector3(deg_to_rad(30.0), 0.0, deg_to_rad(12.0))
			var halo_b := _criar_peca("HaloB", CrystalVisual.criar_malha_aro(0.33, 0.02, 0.016, 6), material, ornamento)
			halo_b.rotation = Vector3(deg_to_rad(-34.0), deg_to_rad(30.0), deg_to_rad(-14.0))
			girar.append([halo_a, Vector3(0.0, 1.1, 0.35)])
			girar.append([halo_b, Vector3(0.0, -1.4, -0.3)])
		_:
			for i: int in range(4):
				var estrela := _criar_peca("Estrela%d" % i, CrystalVisual.criar_malha_losango(0.045, 0.13, 4), material, ornamento)
				var a: float = PI * 0.5 * float(i)
				estrela.position = Vector3(cos(a) * 0.37, 0.0, sin(a) * 0.37)
				estrela.rotation.y = a
			girar.append([ornamento, Vector3(0.0, 2.1, 0.0)])
			var anel := _criar_peca("Anel", CrystalVisual.criar_malha_aro(0.4, 0.02, 0.016, 8), material, ornamento)
			anel.rotation.x = deg_to_rad(12.0)
			girar.append([anel, Vector3(0.0, -0.9, 0.0)])

	return {"pivo": pivo, "cristal": cristal, "moldura": moldura, "ornamento": ornamento, "girar": girar}


## Gira os ornamentos (ângulos em rad/s) a cada quadro.
static func animar(estado: Dictionary, delta: float) -> void:
	for entrada in estado.get("girar", []):
		var par: Array = entrada as Array
		var no: Node3D = par[0] as Node3D
		if is_instance_valid(no):
			no.rotation += (par[1] as Vector3) * delta


static func _criar_peca(nome: String, malha: Mesh, material: Material, pai: Node3D) -> MeshInstance3D:
	var peca := MeshInstance3D.new()
	peca.name = nome
	peca.mesh = malha
	peca.material_override = material
	peca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(peca)
	return peca
