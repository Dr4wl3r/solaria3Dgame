class_name DoorGate
extends StaticBody3D
## Portão que sobe/desce suavemente quando recebe sinais (activated/deactivated) suficientes.

signal opened
signal closed

@export var required_signals: int = 1
## Nós fonte (PressurePlate, RangedTarget...) cujos sinais activated/deactivated contam.
@export var signal_sources: Array[NodePath] = []
@export var tamanho: Vector3 = Vector3(3.6, 3.0, 0.5)
@export var cor: Color = Color(0.58, 0.44, 0.3)
@export var altura_abertura: float = 3.4
## Velocidade de subida/descida em metros por segundo.
@export var velocidade: float = 3.0
## Se > 0, cria batentes laterais fixos (pilares) desta altura a partir da base do portão, impedindo contornar pelos lados.
@export var altura_batente: float = 0.0
@export var largura_batente: float = 0.55
@export var profundidade_batente: float = 1.1
@export var cor_batente: Color = Color(0.34, 0.33, 0.37)

var is_open: bool = false
var progresso: float = 0.0

var _y_fechado: float = 0.0
var _fontes_ativas: Dictionary = {}
var _colisao: CollisionShape3D


func _ready() -> void:
	_y_fechado = position.y
	_colisao = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if _colisao == null:
		_colisao = CollisionShape3D.new()
		_colisao.name = "CollisionShape3D"
		add_child(_colisao)
	var caixa := BoxShape3D.new()
	caixa.size = tamanho
	_colisao.shape = caixa
	_colisao.position = Vector3(0.0, tamanho.y * 0.5, 0.0)

	var malha := MeshInstance3D.new()
	malha.name = "Malha"
	var cubo := BoxMesh.new()
	cubo.size = tamanho
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = 0.75
	cubo.material = material
	malha.mesh = cubo
	malha.position = Vector3(0.0, tamanho.y * 0.5, 0.0)
	add_child(malha)
	for i: int in range(2):
		var faixa := MeshInstance3D.new()
		var faixa_malha := BoxMesh.new()
		faixa_malha.size = Vector3(tamanho.x + 0.04, 0.16, tamanho.z + 0.04)
		var faixa_mat := StandardMaterial3D.new()
		faixa_mat.albedo_color = Color(0.85, 0.75, 0.35)
		faixa_mat.emission_enabled = true
		faixa_mat.emission = Color(0.9, 0.7, 0.3)
		faixa_mat.emission_energy_multiplier = 0.5
		faixa_malha.material = faixa_mat
		faixa.mesh = faixa_malha
		faixa.position = Vector3(0.0, tamanho.y * (0.3 + 0.4 * float(i)), 0.0)
		add_child(faixa)

	# batentes laterais fixos (não sobem com o portão)
	if altura_batente > 0.0:
		for lado: int in range(2):
			var sinal_lado: float = -1.0 if lado == 0 else 1.0
			var pilar := StaticBody3D.new()
			pilar.name = "Batente%d" % lado
			pilar.collision_layer = 1
			pilar.collision_mask = 0
			add_child(pilar)
			pilar.top_level = true
			pilar.global_position = global_position + Vector3(sinal_lado * (tamanho.x * 0.5 + largura_batente * 0.5), altura_batente * 0.5, 0.0)
			var forma_pilar := CollisionShape3D.new()
			var caixa_pilar := BoxShape3D.new()
			caixa_pilar.size = Vector3(largura_batente, altura_batente, profundidade_batente)
			forma_pilar.shape = caixa_pilar
			pilar.add_child(forma_pilar)
			var malha_pilar := MeshInstance3D.new()
			var cubo_pilar := BoxMesh.new()
			cubo_pilar.size = Vector3(largura_batente, altura_batente, profundidade_batente)
			var mat_pilar := StandardMaterial3D.new()
			mat_pilar.albedo_color = cor_batente
			mat_pilar.roughness = 0.85
			cubo_pilar.material = mat_pilar
			malha_pilar.mesh = cubo_pilar
			pilar.add_child(malha_pilar)

	for caminho in signal_sources:
		var fonte: Node = get_node_or_null(caminho)
		if fonte == null:
			push_warning("DoorGate '%s': fonte '%s' não encontrada." % [name, str(caminho)])
			continue
		if fonte.has_signal("activated"):
			fonte.connect("activated", _on_fonte_ativada.bind(fonte))
		if fonte.has_signal("deactivated"):
			fonte.connect("deactivated", _on_fonte_desativada.bind(fonte))
		if fonte is RangedTarget and (fonte as RangedTarget).is_active:
			_fontes_ativas[fonte.get_instance_id()] = true
		elif fonte is PressurePlate and (fonte as PressurePlate).pressed:
			_fontes_ativas[fonte.get_instance_id()] = true
	_atualizar_estado()


func _on_fonte_ativada(fonte: Node) -> void:
	_fontes_ativas[fonte.get_instance_id()] = true
	_atualizar_estado()


func _on_fonte_desativada(fonte: Node) -> void:
	_fontes_ativas.erase(fonte.get_instance_id())
	_atualizar_estado()


func _atualizar_estado() -> void:
	var deve_abrir: bool = _fontes_ativas.size() >= maxi(required_signals, 1)
	if deve_abrir == is_open:
		return
	is_open = deve_abrir
	if is_open:
		opened.emit()
	else:
		closed.emit()


func _physics_process(delta: float) -> void:
	var alvo: float = 1.0 if is_open else 0.0
	if is_equal_approx(progresso, alvo):
		return
	progresso = move_toward(progresso, alvo, delta * velocidade / maxf(altura_abertura, 0.01))
	position.y = _y_fechado + progresso * altura_abertura
	if _colisao != null:
		_colisao.disabled = progresso > 0.65
