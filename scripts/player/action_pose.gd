class_name ActionPose
extends SkeletonModifier3D
## Overlay procedural de gestos de combate (Bram: pisada/machadada/mergulho; Lyra: fincar cajado)
## e de segurar caixa (empurrar/puxar).
## `acao` escolhe o gesto, `fase` (0..1) o tempo interno e `peso` (0..1) mistura com a animação atual.

@export var acao: StringName = &""
@export_range(0.0, 1.0) var fase: float = 0.0
@export_range(0.0, 1.0) var peso: float = 0.0

var _defs: Dictionary = {}
var _avisou: bool = false
var _idx: Dictionary = {}


## Cada entrada: [osso, eixo de giro no espaço do modelo, chaves [[fase, graus], ...]].
## Giro positivo em X leva a perna/braço para trás (modelo olha +Z, lado direito = -X).
func _definicoes() -> Dictionary:
	return {
		# Pisada Pesada: joelho direito sobe, machado erguido para o lado, pé crava no chão.
		&"stomp": [
			["upperleg.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, -78.0], [0.40, -12.0], [0.46, 4.0], [0.70, 0.0]]],
			["lowerleg.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, 96.0], [0.42, 6.0], [0.46, 0.0], [0.70, 0.0]]],
			["foot.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, -14.0], [0.42, 5.0], [0.70, 0.0]]],
			["upperleg.l", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, -8.0], [0.46, 3.0], [0.70, 0.0]]],
			["lowerleg.l", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, 12.0], [0.46, 3.0], [0.70, 0.0]]],
			["chest", Vector3(1, 0, 0), [[0.0, 0.0], [0.28, 8.0], [0.44, -12.0], [0.70, 0.0]]],
			# Braço do machado aberto para fora/direita (não bate a arma no chão).
			["upperarm.r", Vector3(0, 0, 1), [[0.0, 0.0], [0.28, -72.0], [0.46, -80.0], [0.75, -40.0], [1.0, 0.0]]],
			["lowerarm.r", Vector3(0, 0, 1), [[0.0, 0.0], [0.28, -12.0], [0.46, -8.0], [1.0, 0.0]]],
			["upperarm.l", Vector3(0, 0, 1), [[0.0, 0.0], [0.28, 26.0], [0.46, 20.0], [1.0, 0.0]]],
		],
		# Machadada (Golpe 1): tronco arma à direita, corta em diagonal para a esquerda e retorna.
		&"swing": [
			["chest", Vector3(0, 1, 0), [[0.0, 0.0], [0.28, -42.0], [0.48, 38.0], [0.70, 20.0], [1.0, 0.0]]],
			["spine", Vector3(0, 1, 0), [[0.0, 0.0], [0.28, -18.0], [0.48, 16.0], [1.0, 0.0]]],
			["chest", Vector3(1, 0, 0), [[0.0, 0.0], [0.28, 6.0], [0.48, -16.0], [0.70, -6.0], [1.0, 0.0]]],
			["upperarm.r", Vector3(0, 0, 1), [[0.0, 0.0], [0.28, -85.0], [0.48, 45.0], [0.70, 20.0], [1.0, 0.0]]],
			["upperarm.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.28, 22.0], [0.48, -65.0], [0.70, -40.0], [1.0, 0.0]]],
			["lowerarm.r", Vector3(0, 0, 1), [[0.0, 0.0], [0.28, -30.0], [0.48, 12.0], [1.0, 0.0]]],
			["lowerarm.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.28, 15.0], [0.48, -25.0], [0.70, -10.0], [1.0, 0.0]]],
			["upperarm.l", Vector3(0, 0, 1), [[0.0, 0.0], [0.28, 15.0], [0.48, 35.0], [1.0, 0.0]]],
		],
		# Machadada inversa (Golpe 2): espelho da "swing" — arma cruza à esquerda, corta para a direita.
		&"swing_b": [
			["chest", Vector3(0, 1, 0), [[0.0, 0.0], [0.26, 42.0], [0.48, -40.0], [0.70, -20.0], [1.0, 0.0]]],
			["spine", Vector3(0, 1, 0), [[0.0, 0.0], [0.26, 18.0], [0.48, -16.0], [1.0, 0.0]]],
			["chest", Vector3(1, 0, 0), [[0.0, 0.0], [0.26, 6.0], [0.48, -16.0], [0.70, -6.0], [1.0, 0.0]]],
			["upperarm.r", Vector3(0, 0, 1), [[0.0, 0.0], [0.26, 60.0], [0.48, -80.0], [0.70, -45.0], [1.0, 0.0]]],
			["upperarm.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.26, -40.0], [0.48, -65.0], [0.70, -38.0], [1.0, 0.0]]],
			["lowerarm.r", Vector3(0, 0, 1), [[0.0, 0.0], [0.26, 32.0], [0.48, -12.0], [1.0, 0.0]]],
			["lowerarm.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.26, -10.0], [0.48, -25.0], [0.70, -10.0], [1.0, 0.0]]],
			["upperarm.l", Vector3(0, 0, 1), [[0.0, 0.0], [0.26, 10.0], [0.48, -28.0], [1.0, 0.0]]],
		],
		# Mergulho aéreo: machado acima da cabeça (antecipação 0..0.18) e descida reta para frente.
		&"plunge": [
			["upperarm.r", Vector3(0, 0, 1), [[0.0, 0.0], [0.18, -135.0], [0.50, -30.0], [0.95, -15.0], [1.0, 0.0]]],
			["upperarm.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.18, 10.0], [0.50, -70.0], [0.95, -85.0], [1.0, 0.0]]],
			["lowerarm.r", Vector3(0, 0, 1), [[0.0, 0.0], [0.18, -20.0], [0.50, -5.0], [1.0, 0.0]]],
			["chest", Vector3(1, 0, 0), [[0.0, 0.0], [0.18, 12.0], [0.50, -22.0], [0.95, -26.0], [1.0, 0.0]]],
			["upperleg.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.18, -35.0], [0.50, -10.0], [1.0, 0.0]]],
			["lowerleg.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.18, 55.0], [0.50, 15.0], [1.0, 0.0]]],
			["upperleg.l", Vector3(1, 0, 0), [[0.0, 0.0], [0.18, -25.0], [0.50, -18.0], [1.0, 0.0]]],
			["lowerleg.l", Vector3(1, 0, 0), [[0.0, 0.0], [0.18, 40.0], [0.50, 25.0], [1.0, 0.0]]],
			["upperarm.l", Vector3(0, 0, 1), [[0.0, 0.0], [0.18, 120.0], [0.50, 40.0], [1.0, 0.0]]],
		],
		# Lyra fincando o cajado: levanta os braços e crava à frente.
		&"lyra_plant": [
			["chest", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, 12.0], [0.55, -18.0], [0.80, -8.0], [1.0, 0.0]]],
			["upperarm.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, -110.0], [0.55, -70.0], [0.80, -55.0], [1.0, 0.0]]],
			["lowerarm.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, -30.0], [0.55, 10.0], [1.0, 0.0]]],
			["upperarm.l", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, -60.0], [0.55, -30.0], [0.80, -10.0], [1.0, 0.0]]],
		],
		# Levitação (Magnesis): Lyra firma os pés e aponta o cajado à frente para o alvo suspenso.
		&"lyra_levitar": [
			["chest", Vector3(1, 0, 0), [[0.0, -6.0]]],
			["upperarm.r", Vector3(1, 0, 0), [[0.0, -78.0]]],
			["upperarm.r", Vector3(0, 0, 1), [[0.0, -10.0]]],
			["lowerarm.r", Vector3(1, 0, 0), [[0.0, -12.0]]],
			["upperarm.l", Vector3(1, 0, 0), [[0.0, -38.0]]],
			["lowerarm.l", Vector3(1, 0, 0), [[0.0, -20.0]]],
		],
		# Segurar caixa empurrando: tronco e joelhos inclinam para frente, braços estendidos apoiando na caixa.
		&"empurrar": [
			["spine", Vector3(1, 0, 0), [[0.0, -10.0]]],
			["chest", Vector3(1, 0, 0), [[0.0, -16.0]]],
			["upperarm.r", Vector3(1, 0, 0), [[0.0, -74.0]]],
			["lowerarm.r", Vector3(1, 0, 0), [[0.0, -22.0]]],
			["upperarm.l", Vector3(1, 0, 0), [[0.0, -74.0]]],
			["lowerarm.l", Vector3(1, 0, 0), [[0.0, -22.0]]],
			["upperleg.r", Vector3(1, 0, 0), [[0.0, -12.0]]],
			["lowerleg.r", Vector3(1, 0, 0), [[0.0, 16.0]]],
			["upperleg.l", Vector3(1, 0, 0), [[0.0, -12.0]]],
			["lowerleg.l", Vector3(1, 0, 0), [[0.0, 16.0]]],
		],
		# Segurar caixa puxando: tronco inclina para trás, joelhos dobram, braços seguem estendidos à frente.
		&"puxar": [
			["spine", Vector3(1, 0, 0), [[0.0, 10.0]]],
			["chest", Vector3(1, 0, 0), [[0.0, 14.0]]],
			["upperarm.r", Vector3(1, 0, 0), [[0.0, -62.0]]],
			["lowerarm.r", Vector3(1, 0, 0), [[0.0, -32.0]]],
			["upperarm.l", Vector3(1, 0, 0), [[0.0, -62.0]]],
			["lowerarm.l", Vector3(1, 0, 0), [[0.0, -32.0]]],
			["upperleg.r", Vector3(1, 0, 0), [[0.0, -16.0]]],
			["lowerleg.r", Vector3(1, 0, 0), [[0.0, 24.0]]],
			["upperleg.l", Vector3(1, 0, 0), [[0.0, -16.0]]],
			["lowerleg.l", Vector3(1, 0, 0), [[0.0, 24.0]]],
		],
		# Linki (Solo) — Corte Ágil de Espada: Golpe 1 direita→esquerda ("a"), Golpe 2 esquerda→direita ("b").
		# Corte A (Golpe 1): espada à direita, corta em diagonal para a esquerda.
		&"solo_corte_a": [
			["chest", Vector3(0, 1, 0), [[0.0, 0.0], [0.30, -42.0], [0.55, 38.0], [0.80, 14.0], [1.0, 0.0]]],
			["spine", Vector3(0, 1, 0), [[0.0, 0.0], [0.30, -16.0], [0.55, 15.0], [1.0, 0.0]]],
			["upperarm.r", Vector3(0, 0, 1), [[0.0, 0.0], [0.30, -85.0], [0.55, 55.0], [0.80, 22.0], [1.0, 0.0]]],
			["upperarm.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, 20.0], [0.55, -70.0], [0.80, -42.0], [1.0, 0.0]]],
			["lowerarm.r", Vector3(0, 0, 1), [[0.0, 0.0], [0.30, -30.0], [0.55, 12.0], [1.0, 0.0]]],
			["lowerarm.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, 15.0], [0.55, -20.0], [1.0, 0.0]]],
			["upperarm.l", Vector3(0, 0, 1), [[0.0, 0.0], [0.30, -10.0], [0.55, -28.0], [1.0, 0.0]]],
		],
		# Corte B (Golpe 2): espada cruza à esquerda, corta em diagonal para a direita.
		&"solo_corte_b": [
			["chest", Vector3(0, 1, 0), [[0.0, 0.0], [0.30, 42.0], [0.55, -40.0], [0.80, -14.0], [1.0, 0.0]]],
			["spine", Vector3(0, 1, 0), [[0.0, 0.0], [0.30, 16.0], [0.55, -15.0], [1.0, 0.0]]],
			["upperarm.r", Vector3(0, 0, 1), [[0.0, 0.0], [0.30, 60.0], [0.55, -85.0], [0.80, -42.0], [1.0, 0.0]]],
			["upperarm.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, -45.0], [0.55, -68.0], [0.80, -40.0], [1.0, 0.0]]],
			["lowerarm.r", Vector3(0, 0, 1), [[0.0, 0.0], [0.30, 32.0], [0.55, -14.0], [1.0, 0.0]]],
			["lowerarm.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, -12.0], [0.55, -20.0], [1.0, 0.0]]],
			["upperarm.l", Vector3(0, 0, 1), [[0.0, 0.0], [0.30, 12.0], [0.55, 28.0], [1.0, 0.0]]],
		],
		# Chuva de Raios de Cristais: ergue a espada ao céu para chamar os raios.
		&"solo_chuva": [
			["chest", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, 10.0], [0.65, 4.0], [1.0, 0.0]]],
			["upperarm.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, -150.0], [0.65, -138.0], [1.0, 0.0]]],
			["upperarm.r", Vector3(0, 0, 1), [[0.0, 0.0], [0.30, -18.0], [0.65, -12.0], [1.0, 0.0]]],
			["lowerarm.r", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, -24.0], [0.65, -14.0], [1.0, 0.0]]],
			["upperarm.l", Vector3(1, 0, 0), [[0.0, 0.0], [0.30, -34.0], [0.65, -20.0], [1.0, 0.0]]],
		],
	}


func _process_modification() -> void:
	var skel: Skeleton3D = get_skeleton()
	if skel == null or peso <= 0.0001 or acao == &"":
		return
	if _defs.is_empty():
		_defs = _definicoes()
	if not _defs.has(acao):
		return
	var entradas: Array = _defs[acao]

	# Agrupa deltas por osso e ordena os ossos por profundidade (pais antes dos filhos).
	var por_osso: Dictionary = {}
	for e: Array in entradas:
		var nome: String = e[0]
		if not por_osso.has(nome):
			por_osso[nome] = []
		(por_osso[nome] as Array).append(e)
	var ossos: Array = por_osso.keys()
	var indices: Dictionary = {}
	for nome: String in ossos:
		var idx: int = skel.find_bone(nome)
		if idx < 0:
			if not _avisou:
				_avisou = true
				push_warning("ActionPose: osso '%s' não encontrado no esqueleto." % nome)
			return
		indices[nome] = idx
	ossos.sort_custom(func(a: String, b: String) -> bool:
		return _profundidade(skel, indices[a]) < _profundidade(skel, indices[b]))

	var pose_original: Array[Quaternion] = []
	for nome: String in ossos:
		pose_original.append(skel.get_bone_pose_rotation(indices[nome]))

	# Bases globais novas (espaço do modelo) e rotações locais-alvo.
	var globais_novas: Dictionary = {}
	var locais_alvo: Dictionary = {}
	for nome: String in ossos:
		var idx: int = indices[nome]
		var pai_idx: int = skel.get_bone_parent(idx)
		var pai_global: Transform3D = globais_novas.get(pai_idx, skel.get_bone_global_pose(pai_idx)) as Transform3D
		var local_anim := Transform3D(Basis(skel.get_bone_pose_rotation(idx)).scaled(skel.get_bone_pose_scale(idx)), skel.get_bone_pose_position(idx))
		var herdado: Basis = (pai_global.basis * local_anim.basis).orthonormalized()
		# Delta em espaço de modelo (ordem das entradas).
		var delta := Quaternion.IDENTITY
		for e: Array in por_osso[nome]:
			var angulo: float = deg_to_rad(_valor(e[2], fase))
			delta = delta * Quaternion(e[1] as Vector3, angulo)
		var base_nova: Basis = (Basis(delta) * herdado).orthonormalized()
		globais_novas[idx] = Transform3D(base_nova, pai_global.origin + pai_global.basis * local_anim.origin)
		locais_alvo[nome] = (pai_global.basis.inverse() * base_nova).get_rotation_quaternion()

	for i: int in range(ossos.size()):
		var nome: String = ossos[i]
		var idx: int = indices[nome]
		var alvo: Quaternion = locais_alvo[nome] as Quaternion
		skel.set_bone_pose_rotation(idx, pose_original[i].slerp(alvo, clampf(peso, 0.0, 1.0)))


func _profundidade(skel: Skeleton3D, idx: int) -> int:
	var d: int = 0
	var atual: int = skel.get_bone_parent(idx)
	while atual >= 0 and d < 64:
		d += 1
		atual = skel.get_bone_parent(atual)
	return d


static func _valor(chaves: Array, f: float) -> float:
	if f <= float(chaves[0][0]):
		return float(chaves[0][1])
	for i: int in range(1, chaves.size()):
		var t0: float = float(chaves[i - 1][0])
		var t1: float = float(chaves[i][0])
		if f <= t1:
			var u: float = (f - t0) / maxf(t1 - t0, 0.0001)
			return lerpf(float(chaves[i - 1][1]), float(chaves[i][1]), u)
	return float(chaves[chaves.size() - 1][1])
