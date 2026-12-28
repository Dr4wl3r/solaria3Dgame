class_name PressurePlate
extends Area3D
## Botão de chão que afunda com peso. Emite activated/deactivated.

signal activated
signal deactivated

## Exige peso pesado: Bram (is_heavy), 2 jogadores juntos, caixa, Totem de Solária ou onda da Pisada Pesada.
@export var requires_heavy: bool = false
## Uma vez ativado, permanece pressionado até o fim da cena.
@export var stay_pressed: bool = false
## Cor do botão normal (azul-ciano). Botões com requires_heavy usam laranja-avermelhado (definido na cena).
@export var cor: Color = Color(0.2, 0.62, 0.85)
@export var cor_ativada: Color = Color(0.35, 1.0, 0.55)
@export var duracao_onda: float = 1.6

const POSICAO_PLACA_Y: float = 0.04
const AFUNDAMENTO_PLACA: float = 0.035

var pressed: bool = false
var _travado: bool = false
var _onda_timer: float = 0.0
var _malha: MeshInstance3D
var _material: StandardMaterial3D


func _ready() -> void:
	# Base e placa baixas (topo ~0,065 m): a caixa apoiada por cima não parece afundada nem flutuando.
	var base := MeshInstance3D.new()
	base.name = "Base"
	var malha_base := BoxMesh.new()
	malha_base.size = Vector3(1.8, 0.016, 1.8)
	var mat_base := StandardMaterial3D.new()
	mat_base.albedo_color = Color(0.22, 0.24, 0.27)
	mat_base.roughness = 0.9
	malha_base.material = mat_base
	base.mesh = malha_base
	base.position = Vector3(0.0, 0.008, 0.0)
	add_child(base)

	_malha = MeshInstance3D.new()
	_malha.name = "Placa"
	var malha_placa := BoxMesh.new()
	malha_placa.size = Vector3(1.5, 0.05, 1.5)
	_material = StandardMaterial3D.new()
	_material.albedo_color = cor
	_material.roughness = 0.5
	_material.emission_enabled = true
	_material.emission = cor
	_material.emission_energy_multiplier = 0.3
	malha_placa.material = _material
	_malha.mesh = malha_placa
	_malha.position = Vector3(0.0, POSICAO_PLACA_Y, 0.0)
	add_child(_malha)


func _physics_process(delta: float) -> void:
	if _onda_timer > 0.0:
		_onda_timer = maxf(0.0, _onda_timer - delta)
	var jogadores: int = 0
	var peso_pesado: bool = _onda_timer > 0.0
	for corpo in get_overlapping_bodies():
		if corpo is PlayerController:
			jogadores += 1
			if (corpo as PlayerController).is_heavy:
				peso_pesado = true
		elif corpo.is_in_group("pressure_heavy"):
			peso_pesado = true
	# O Totem de Solária é uma Area3D (não bloqueia o Linki) e também conta como peso pesado.
	for area in get_overlapping_areas():
		if area.is_in_group("pressure_heavy"):
			peso_pesado = true
	var novo: bool
	if requires_heavy:
		novo = peso_pesado or jogadores >= 2
	else:
		novo = jogadores >= 1 or peso_pesado
	if _travado:
		novo = true
	if stay_pressed and novo:
		_travado = true
	_definir_pressionado(novo)


## Altura (Y global) da superfície atual da placa: o Totem de Solária se apoia nela e acompanha o afundar.
func get_superficie_y() -> float:
	var pos_y: float = POSICAO_PLACA_Y - (AFUNDAMENTO_PLACA if pressed else 0.0)
	return global_position.y + pos_y + 0.025


## Onda da Pisada Pesada ativa botões pesados próximos por alguns segundos.
func apply_hit(dados: Dictionary) -> void:
	if dados.get("wave_heavy", false) and requires_heavy:
		ativar_por_onda()


func ativar_por_onda(duracao: float = -1.0) -> void:
	_onda_timer = maxf(_onda_timer, duracao_onda if duracao <= 0.0 else duracao)


func _definir_pressionado(novo: bool) -> void:
	if novo == pressed:
		return
	pressed = novo
	if _malha != null:
		_malha.position.y = POSICAO_PLACA_Y - (AFUNDAMENTO_PLACA if pressed else 0.0)
	if _material != null:
		_material.albedo_color = cor_ativada if pressed else cor
		_material.emission = cor_ativada if pressed else cor
	if pressed:
		activated.emit()
	else:
		deactivated.emit()
