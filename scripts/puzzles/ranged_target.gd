class_name RangedTarget
extends StaticBody3D
## Alvo flutuante: diamante/bipirâmide afiado flat-shaded dentro de um aro metálico octogonal giratório.
## Ativa ao receber ataque ranged (projétil ou Coroa de Cristais). Inativo = azul-safira escuro;
## ativo = dourado vibrante com aro esmeralda.

signal activated
signal deactivated

@export var cor_inativa: Color = Color(0.06, 0.2, 0.62)
@export var cor_ativa: Color = Color(1.0, 0.76, 0.16)
@export var brilho_inativo: Color = Color(0.32, 0.6, 1.0)
@export var brilho_ativo: Color = Color(0.55, 1.0, 0.62)
@export var cor_aro_inativa: Color = Color(0.62, 0.66, 0.74)
@export var cor_aro_ativa: Color = Color(0.16, 0.78, 0.46)
@export var altura_flutuacao: float = 1.0

var is_active: bool = false
var _pivo: Node3D
var _malha: MeshInstance3D
var _material: StandardMaterial3D
var _aro_pivo: Node3D
var _material_aro: StandardMaterial3D
var _material_mira: StandardMaterial3D
var _luz: OmniLight3D
var _tempo: float = 0.0


func _ready() -> void:
	var forma := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if forma == null:
		forma = CollisionShape3D.new()
		forma.name = "CollisionShape3D"
		add_child(forma)
	var esfera := SphereShape3D.new()
	esfera.radius = 0.85
	forma.shape = esfera
	forma.position = Vector3(0.0, altura_flutuacao, 0.0)

	# Suporte octogonal metálico sobre o chão: base larga (y 0..0,10) + coluna (0,10..0,82),
	# anel luminoso no topo e uma mira frontal discreta (anel + centro) voltada para a arena.
	var pedestal := MeshInstance3D.new()
	pedestal.name = "Pedestal"
	var cilindro := CylinderMesh.new()
	cilindro.top_radius = 0.56
	cilindro.bottom_radius = 0.62
	cilindro.height = 0.1
	cilindro.radial_segments = 8
	cilindro.rings = 1
	cilindro.material = CrystalVisual.criar_material_metal(Color(0.58, 0.62, 0.72))
	pedestal.mesh = cilindro
	pedestal.position = Vector3(0.0, 0.05, 0.0)
	add_child(pedestal)

	var coluna := MeshInstance3D.new()
	coluna.name = "Coluna"
	var tubo := CylinderMesh.new()
	tubo.top_radius = 0.28
	tubo.bottom_radius = 0.44
	tubo.height = 0.72
	tubo.radial_segments = 8
	tubo.rings = 1
	tubo.material = CrystalVisual.criar_material_metal(Color(0.78, 0.82, 0.9))
	coluna.mesh = tubo
	coluna.position = Vector3(0.0, 0.46, 0.0)
	add_child(coluna)

	_material_mira = CrystalVisual.criar_material_cristal(cor_inativa, brilho_inativo, CrystalVisual.EMISSAO_BRILO)
	var anel_base := MeshInstance3D.new()
	anel_base.name = "AnelBase"
	anel_base.mesh = CrystalVisual.criar_malha_aro(0.31, 0.05, 0.04, 8, PI / 8.0)
	anel_base.material_override = _material_mira
	anel_base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	anel_base.position = Vector3(0.0, 0.84, 0.0)
	add_child(anel_base)

	var mira := Node3D.new()
	mira.name = "Mira"
	mira.position = Vector3(0.0, 0.5, 0.34)
	add_child(mira)
	var aro_mira := MeshInstance3D.new()
	aro_mira.name = "AroMira"
	aro_mira.mesh = CrystalVisual.criar_malha_aro(0.15, 0.03, 0.03, 8, PI / 8.0)
	aro_mira.material_override = _material_mira
	aro_mira.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aro_mira.rotation.x = PI * 0.5
	mira.add_child(aro_mira)
	var centro_mira := MeshInstance3D.new()
	centro_mira.name = "CentroMira"
	centro_mira.mesh = CrystalVisual.criar_malha_gema(0.045, 0.13)
	centro_mira.material_override = _material_mira
	centro_mira.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	centro_mira.rotation.x = PI * 0.5
	mira.add_child(centro_mira)

	_pivo = Node3D.new()
	_pivo.name = "Pivo"
	_pivo.position = Vector3(0.0, altura_flutuacao, 0.0)
	add_child(_pivo)

	# Diamante afiado (bipirâmide octogonal flat-shaded).
	_malha = MeshInstance3D.new()
	_malha.name = "Diamante"
	_malha.mesh = CrystalVisual.criar_malha_losango(0.42, 1.15, 8)
	_material = CrystalVisual.criar_material_cristal(cor_inativa, brilho_inativo, 0.35)
	_malha.material_override = _material
	_malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivo.add_child(_malha)

	# Aro/moldura metálica octogonal girando ao redor do diamante.
	_aro_pivo = Node3D.new()
	_aro_pivo.name = "AroPivo"
	_pivo.add_child(_aro_pivo)
	var aro := MeshInstance3D.new()
	aro.name = "Aro"
	aro.mesh = CrystalVisual.criar_malha_aro(0.64, 0.055, 0.05, 8, PI / 8.0)
	_material_aro = CrystalVisual.criar_material_metal(cor_aro_inativa)
	aro.material_override = _material_aro
	aro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aro.rotation.x = deg_to_rad(70.0)
	_aro_pivo.add_child(aro)

	_luz = OmniLight3D.new()
	_luz.name = "Luz"
	_luz.light_color = brilho_inativo
	_luz.light_energy = 0.8
	_luz.omni_range = 3.0
	_luz.position = Vector3(0.0, altura_flutuacao, 0.0)
	add_child(_luz)


func _process(delta: float) -> void:
	_tempo += delta
	if _pivo != null:
		_pivo.position.y = altura_flutuacao + sin(_tempo * 2.2) * 0.1
	if _malha != null:
		_malha.rotation.y = _tempo * (3.0 if is_active else 0.8)
	if _aro_pivo != null:
		_aro_pivo.rotation.y = _tempo * (2.0 if is_active else 0.7)


func apply_hit(dados: Dictionary) -> void:
	if is_active or not (dados.get("ranged", false) or dados.get("sword", false)):
		return
	_ativar()


func _ativar() -> void:
	is_active = true
	if _material != null:
		_material.albedo_color = cor_ativa
		_material.emission = brilho_ativo
		_material.emission_energy_multiplier = CrystalVisual.EMISSAO_BRILO
	if _material_aro != null:
		_material_aro.albedo_color = cor_aro_ativa
		_material_aro.emission_enabled = true
		_material_aro.emission = cor_aro_ativa
		_material_aro.emission_energy_multiplier = 0.45
	if _material_mira != null:
		_material_mira.albedo_color = cor_ativa
		_material_mira.emission = brilho_ativo
		_material_mira.emission_energy_multiplier = CrystalVisual.EMISSAO_BRILO
	if _luz != null:
		_luz.light_color = cor_ativa
		_luz.light_energy = 1.6
	PuzzleFx.criar_explosao(get_parent(), _malha.global_position, cor_ativa, 16, 4.0, 0.1, 0.55)
	activated.emit()
