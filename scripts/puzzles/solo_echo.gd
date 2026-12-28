class_name SoloEcho
extends Area3D
## Totem de Solária (antes "Eco de Solária"): marco de pedra e cristal invocado pelo Linki.
## Conta como peso pesado (pressure_heavy) para PressurePlate e não bloqueia o jogador.
## Apoia a base no chão firme ou sobre a superfície de uma PressurePlate (acompanhando o afundar).

@export var cor: Color = Color(0.35, 0.95, 1.0)
@export var altura_flutuacao: float = 1.3
@export var raio_visual: float = 0.16
@export var altura_visual: float = 0.5

var _visual: Node3D
var _gema: MeshInstance3D
var _luz: OmniLight3D
var _tempo: float = 0.0
var _escala_visual: float = 1.0
var _altura_apoio: float = 0.0
var _recolhendo: bool = false
var _pulsando: bool = false
var _frame_pulso: int = -100
var ordem: int = 0


func _ready() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)

	var mat_pedra := StandardMaterial3D.new()
	mat_pedra.albedo_color = Color(0.56, 0.56, 0.62)
	mat_pedra.roughness = 0.92
	var mat_corpo := StandardMaterial3D.new()
	mat_corpo.albedo_color = Color(0.4, 0.42, 0.5)
	mat_corpo.roughness = 0.9
	var mat_ouro := StandardMaterial3D.new()
	mat_ouro.albedo_color = Color(0.95, 0.78, 0.34)
	mat_ouro.roughness = 0.35
	mat_ouro.metallic = 0.6
	mat_ouro.emission_enabled = true
	mat_ouro.emission = Color(1.0, 0.78, 0.3)
	mat_ouro.emission_energy_multiplier = 0.35

	# Base circular de pedra, apoiada no chão (fundo em y = 0).
	var base := MeshInstance3D.new()
	base.name = "Base"
	var base_malha := CylinderMesh.new()
	base_malha.top_radius = 0.4
	base_malha.bottom_radius = 0.46
	base_malha.height = 0.14
	base_malha.radial_segments = 8
	base_malha.rings = 1
	base_malha.material = mat_pedra
	base.mesh = base_malha
	base.position = Vector3(0.0, 0.07, 0.0)
	_visual.add_child(base)

	# Corpo de pedra antiga, chanfrado/afunilado (hexagonal).
	var corpo := MeshInstance3D.new()
	corpo.name = "Corpo"
	var corpo_malha := CylinderMesh.new()
	corpo_malha.top_radius = 0.17
	corpo_malha.bottom_radius = 0.3
	corpo_malha.height = 0.9
	corpo_malha.radial_segments = 6
	corpo_malha.rings = 1
	corpo_malha.material = mat_corpo
	corpo.mesh = corpo_malha
	corpo.position = Vector3(0.0, 0.59, 0.0)
	_visual.add_child(corpo)

	# Faixa dourada e símbolo rúnico discreto.
	var faixa := MeshInstance3D.new()
	faixa.name = "FaixaDourada"
	var faixa_malha := CylinderMesh.new()
	faixa_malha.top_radius = 0.236
	faixa_malha.bottom_radius = 0.252
	faixa_malha.height = 0.07
	faixa_malha.radial_segments = 6
	faixa_malha.rings = 1
	faixa_malha.material = mat_ouro
	faixa.mesh = faixa_malha
	faixa.position = Vector3(0.0, 0.44, 0.0)
	_visual.add_child(faixa)

	var runa: Array = PuzzleFx.criar_malha_gema(Color(1.0, 0.82, 0.4), 0.055, 0.16, 1.2, false)
	var runa_no := MeshInstance3D.new()
	runa_no.name = "Runa"
	runa_no.mesh = runa[0]
	runa_no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	runa_no.position = Vector3(0.0, 0.8, 0.19)
	_visual.add_child(runa_no)

	# Cristal facetado azul-ciano engastado no topo.
	var gema: Array = PuzzleFx.criar_malha_gema(Color(cor.r, cor.g, cor.b, 0.9), raio_visual, altura_visual, 2.0, true)
	_gema = MeshInstance3D.new()
	_gema.name = "Cristal"
	_gema.mesh = gema[0]
	_gema.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gema.position = Vector3(0.0, altura_flutuacao, 0.0)
	_visual.add_child(_gema)

	_luz = OmniLight3D.new()
	_luz.name = "Luz"
	_luz.light_color = cor
	_luz.light_energy = 0.7
	_luz.omni_range = 2.4
	_luz.position = Vector3(0.0, altura_flutuacao, 0.0)
	_visual.add_child(_luz)


func _physics_process(delta: float) -> void:
	_tempo += delta
	# Acompanha a superfície de uma PressurePlate logo abaixo (sobe/afunda junto com a placa).
	var alvo: float = 0.0
	for no: Node in get_tree().get_nodes_in_group("pressure_plate"):
		var placa: PressurePlate = no as PressurePlate
		if placa == null:
			continue
		var dif: Vector2 = Vector2(placa.global_position.x - global_position.x, placa.global_position.z - global_position.z)
		if dif.length() <= 0.95:
			alvo = maxf(alvo, placa.get_superficie_y() - global_position.y)
	_altura_apoio = move_toward(_altura_apoio, alvo, 4.0 * delta)
	if Engine.get_physics_frames() - _frame_pulso > 2:
		_pulsando = false
	if _visual != null:
		var tremor := Vector3.ZERO
		var fator_pulso: float = 1.0
		if _pulsando:
			tremor = Vector3(sin(_tempo * 46.0) * 0.022, 0.0, cos(_tempo * 39.0) * 0.022)
			fator_pulso = 1.04 + 0.04 * sin(_tempo * 28.0)
		_visual.position = Vector3(tremor.x, _altura_apoio, tremor.z)
		_visual.scale = Vector3.ONE * (maxf(_escala_visual, 0.01) * fator_pulso)
	if _gema != null:
		_gema.position.y = altura_flutuacao + sin(_tempo * 2.0) * 0.035
		_gema.rotation.y = _tempo * 0.9


## Chamado pelo Linki enquanto segura [E]: o totem pulsa e treme de leve.
func pulsar_carga(_progresso: float) -> void:
	_pulsando = true
	_frame_pulso = Engine.get_physics_frames()


func esta_recolhendo() -> bool:
	return _recolhendo


## Aparecimento: cresce com um "pop" e solta faíscas na altura do cristal.
func aparecer() -> void:
	if _recolhendo:
		return
	_escala_visual = 0.2
	var tween := create_tween()
	tween.tween_property(self, "_escala_visual", 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	PuzzleFx.criar_explosao(get_parent(), global_position + Vector3(0.0, altura_flutuacao, 0.0), cor, 12, 2.4, 0.07, 0.4)


## Recolhimento/desaparecimento: encolhe com faíscas, sai dos grupos na hora e libera o nó.
func recolher() -> void:
	if _recolhendo:
		return
	_recolhendo = true
	remove_from_group("solo_echo")
	remove_from_group("pressure_heavy")
	PuzzleFx.criar_explosao(get_parent(), global_position + Vector3(0.0, altura_flutuacao, 0.0), cor, 14, 2.8, 0.07, 0.45)
	var tween := create_tween()
	tween.tween_property(self, "_escala_visual", 0.05, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)
