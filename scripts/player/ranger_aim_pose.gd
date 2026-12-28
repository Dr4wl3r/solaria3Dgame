class_name RangerAimPose
extends SkeletonModifier3D
## Pose procedural de mira do Linki: ergue o braço direito (IK de dois ossos) e alinha a mão/besta
## para a frente do modelo. Mistura com a animação atual conforme `peso` (0 = animação normal, 1 = mirando).

## 0 = só animação; 1 = pose de mira completa.
@export_range(0.0, 1.0) var peso: float = 0.0
## Posição desejada de hand.r no espaço local do peito (repouso): x negativo = lado direito, +Z = frente.
@export var alvo_mao_offset: Vector3 = Vector3(-0.17, 0.18, 0.40)
## Para onde o cotovelo aponta, no espaço do modelo (para baixo, para fora e um pouco para trás).
@export var dica_cotovelo: Vector3 = Vector3(-0.6, -0.8, -0.05)
## Ajuste fino da orientação da mão/besta em graus, no espaço do modelo.
@export var ajuste_rotacao_graus: Vector3 = Vector3.ZERO

var _idx_peito: int = -1
var _idx_braco: int = -1
var _idx_antebraco: int = -1
var _idx_pulso: int = -1
var _idx_mao: int = -1
var _off_antebraco: Vector3 = Vector3.ZERO
var _off_pulso: Vector3 = Vector3.ZERO
var _off_mao: Vector3 = Vector3.ZERO
var _idx_encaixe: int = -1
var _q_encaixe_repouso: Quaternion = Quaternion.IDENTITY
var _slot_local: Transform3D = Transform3D.IDENTITY
var _pronto: bool = false
var _avisou: bool = false


func _resolver(skel: Skeleton3D) -> bool:
	var ossos: Dictionary = {
		"peito": skel.find_bone("chest"),
		"braco": skel.find_bone("upperarm.r"),
		"antebraco": skel.find_bone("lowerarm.r"),
		"pulso": skel.find_bone("wrist.r"),
		"mao": skel.find_bone("hand.r"),
	}
	var encaixe: int = skel.find_bone("handslot.r")
	if encaixe < 0:
		encaixe = _idx_mao if _idx_mao >= 0 else skel.find_bone("hand.r")
	for chave: String in ossos:
		if int(ossos[chave]) < 0 or encaixe < 0:
			if not _avisou:
				_avisou = true
				push_warning("RangerAimPose: ossos do braço direito não encontrados no esqueleto.")
			return false
	_idx_peito = int(ossos["peito"])
	_idx_braco = int(ossos["braco"])
	_idx_antebraco = int(ossos["antebraco"])
	_idx_pulso = int(ossos["pulso"])
	_idx_mao = int(ossos["mao"])
	_idx_encaixe = encaixe
	_off_antebraco = skel.get_bone_rest(_idx_antebraco).origin
	_off_pulso = skel.get_bone_rest(_idx_pulso).origin
	_off_mao = skel.get_bone_rest(_idx_mao).origin
	_slot_local = skel.get_bone_rest(encaixe) if encaixe != _idx_mao else Transform3D.IDENTITY
	# As animações também giram handslot.r; na pose de mira voltamos à rotação de repouso dele.
	_q_encaixe_repouso = _slot_local.basis.get_rotation_quaternion()
	_pronto = true
	return true


func _process_modification() -> void:
	var skel: Skeleton3D = get_skeleton()
	if skel == null or peso <= 0.0001:
		return
	if not _pronto and not _resolver(skel):
		return

	var w: float = clampf(peso, 0.0, 1.0)
	var g_peito: Transform3D = skel.get_bone_global_pose(_idx_peito)
	var g_braco: Transform3D = skel.get_bone_global_pose(_idx_braco)
	var g_antebraco: Transform3D = skel.get_bone_global_pose(_idx_antebraco)

	# Pose original (animação) antes de qualquer alteração.
	var q_orig_braco: Quaternion = skel.get_bone_pose_rotation(_idx_braco)
	var q_orig_antebraco: Quaternion = skel.get_bone_pose_rotation(_idx_antebraco)
	var q_orig_pulso: Quaternion = skel.get_bone_pose_rotation(_idx_pulso)
	var q_orig_mao: Quaternion = skel.get_bone_pose_rotation(_idx_mao)
	var q_orig_encaixe: Quaternion = skel.get_bone_pose_rotation(_idx_encaixe) if _idx_encaixe != _idx_mao else q_orig_mao

	var ombro: Vector3 = g_braco.origin
	var cotovelo_atual: Vector3 = ombro + g_braco.basis * _off_antebraco
	var pulso_atual: Vector3 = cotovelo_atual + g_antebraco.basis * _off_pulso
	var comp_braco: float = _off_antebraco.length()
	var comp_antebraco: float = _off_pulso.length()

	# Bases-alvo: pulso e mão alinhados ao modelo (frente +Z), com a besta em handslot.r apontando para frente.
	var base_pulso_alvo: Basis = Basis.from_euler(ajuste_rotacao_graus * (PI / 180.0))
	var base_mao_alvo: Basis = base_pulso_alvo * _slot_local.basis.inverse()
	var alvo_mao: Vector3 = g_peito * alvo_mao_offset
	var alvo_pulso: Vector3 = alvo_mao - base_pulso_alvo * _off_mao

	# IK de dois ossos: ombro -> cotovelo -> pulso.
	var diff: Vector3 = alvo_pulso - ombro
	var dist: float = diff.length()
	var dir_d: Vector3 = diff.normalized() if dist > 0.0001 else Vector3(0.0, 0.0, 1.0)
	var d: float = clampf(dist, absf(comp_braco - comp_antebraco) + 0.002, comp_braco + comp_antebraco - 0.002)
	var a: float = (comp_braco * comp_braco - comp_antebraco * comp_antebraco + d * d) / (2.0 * d)
	var h: float = sqrt(maxf(comp_braco * comp_braco - a * a, 0.0))
	var dica: Vector3 = dica_cotovelo - dir_d * dica_cotovelo.dot(dir_d)
	if dica.length_squared() < 0.000001:
		dica = Vector3.DOWN
	dica = dica.normalized()
	var cotovelo_alvo: Vector3 = ombro + dir_d * a + dica * h
	var pulso_alvo: Vector3 = ombro + dir_d * d
	var dir_braco: Vector3 = (cotovelo_alvo - ombro).normalized()
	var dir_antebraco: Vector3 = (pulso_alvo - cotovelo_alvo).normalized()

	# Rotações no espaço do modelo que levam os segmentos atuais às direções-alvo.
	var seg_braco: Vector3 = (cotovelo_atual - ombro).normalized()
	var seg_antebraco: Vector3 = (pulso_atual - cotovelo_atual).normalized()
	var q0: Quaternion = Quaternion(seg_braco, dir_braco) if seg_braco.length_squared() > 0.5 else Quaternion.IDENTITY
	var b_braco_novo: Basis = (Basis(q0) * g_braco.basis).orthonormalized()
	var seg_antebraco_girado: Vector3 = Basis(q0) * seg_antebraco
	var q1: Quaternion = Quaternion(seg_antebraco_girado, dir_antebraco) if seg_antebraco_girado.length_squared() > 0.5 else Quaternion.IDENTITY
	var b_antebraco_novo: Basis = (Basis(q1) * Basis(q0) * g_antebraco.basis).orthonormalized()

	# Rotações locais-alvo (filho em relação ao pai).
	var q_braco_alvo: Quaternion = (g_peito.basis.inverse() * b_braco_novo).get_rotation_quaternion()
	var q_antebraco_alvo: Quaternion = (b_braco_novo.inverse() * b_antebraco_novo).get_rotation_quaternion()
	var q_pulso_alvo: Quaternion = (b_antebraco_novo.inverse() * base_pulso_alvo).get_rotation_quaternion()
	var q_mao_alvo: Quaternion = (base_pulso_alvo.inverse() * base_mao_alvo).get_rotation_quaternion()

	skel.set_bone_pose_rotation(_idx_braco, q_orig_braco.slerp(q_braco_alvo, w))
	skel.set_bone_pose_rotation(_idx_antebraco, q_orig_antebraco.slerp(q_antebraco_alvo, w))
	skel.set_bone_pose_rotation(_idx_pulso, q_orig_pulso.slerp(q_pulso_alvo, w))
	skel.set_bone_pose_rotation(_idx_mao, q_orig_mao.slerp(q_mao_alvo, w))
	if _idx_encaixe != _idx_mao:
		skel.set_bone_pose_rotation(_idx_encaixe, q_orig_encaixe.slerp(_q_encaixe_repouso, w))
