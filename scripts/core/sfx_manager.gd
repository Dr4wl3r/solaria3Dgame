extends Node
## Autoload "SfxManager": efeitos sonoros procedurais gerados em memória (AudioStreamWAV 16 bits
## mono, 22050 Hz) — sem arquivos externos. Toca efeitos curtos com pool de players, sobe o tom do
## "plim" das Coins em sequência, fanfarra de baú e alterna o mudo com [M].

signal mudo_alterado(mudo: bool)

const TAXA: int = 22050
const VOZES: int = 12
const INTERVALO_LASCA: float = 1.3
const PASSOS_LASCA: int = 6
const VOLUME_PADRAO_DB: float = -3.0

var mudo: bool = false

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _proximo: int = 0
var _passo_lasca: int = 0
var _tempo_desde_lasca: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_gerar_sons()
	for i: int in range(VOZES):
		var player := AudioStreamPlayer.new()
		player.name = "Voz%d" % i
		player.bus = &"Master"
		add_child(player)
		_players.append(player)


func _process(delta: float) -> void:
	if _passo_lasca > 0:
		_tempo_desde_lasca += delta
		if _tempo_desde_lasca > INTERVALO_LASCA:
			_passo_lasca = 0


func _unhandled_input(evento: InputEvent) -> void:
	if not (evento is InputEventKey):
		return
	var tecla := evento as InputEventKey
	if tecla.pressed and not tecla.echo and tecla.physical_keycode == KEY_M:
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		alternar_mudo()


## Liga/desliga todo o áudio de efeitos (o ícone da HUD acompanha pelo sinal `mudo_alterado`).
func alternar_mudo() -> void:
	definir_mudo(not mudo)


func definir_mudo(ativo: bool) -> void:
	if mudo == ativo:
		return
	mudo = ativo
	mudo_alterado.emit(mudo)
	if not mudo:
		tocar(&"ui")


func tem_som(nome: StringName) -> bool:
	return _streams.has(nome)


## Toca um efeito pelo nome. `lasca` usa tom crescente em coletas em sequência.
func tocar(nome: StringName, volume_db: float = 0.0, velocidade: float = 1.0) -> void:
	if mudo or _players.is_empty():
		return
	if not _streams.has(nome):
		return
	if nome == &"lasca":
		velocidade *= pow(1.0595, float(_passo_lasca))  # semitons subindo a cada coleta
		_passo_lasca = (_passo_lasca + 1) % PASSOS_LASCA
		_tempo_desde_lasca = 0.0
	var player: AudioStreamPlayer = _players[_proximo]
	_proximo = (_proximo + 1) % _players.size()
	player.stream = _streams[nome] as AudioStream
	player.volume_db = VOLUME_PADRAO_DB + volume_db
	player.pitch_scale = clampf(velocidade, 0.3, 3.0)
	player.play()


# --- Geração dos sons (síntese curta e suave) ----------------------------------------------------

func _gerar_sons() -> void:
	_streams[&"golpe"] = _wav(_som_whoosh(0.24, 0.06, 0.32), 0.55)
	_streams[&"dash"] = _wav(_som_whoosh(0.2, 0.04, 0.55), 0.6)
	_streams[&"acerto_leve"] = _wav(_som_impacto(0.13, 280.0, 110.0, 0.04, 0.35, 0.45), 0.7)
	_streams[&"acerto_pesado"] = _wav(_som_impacto(0.28, 170.0, 42.0, 0.085, 0.55, 0.9), 0.85)
	_streams[&"dano"] = _wav(_som_dano(), 0.7)
	_streams[&"morte_inimigo"] = _wav(_som_morte(), 0.65)
	_streams[&"lasca"] = _wav(_som_sino(0.22, 1174.66, 0.06), 0.5)
	_streams[&"pocao"] = _wav(_som_arpejo([523.25, 659.25, 783.99, 1046.5], 0.08, 0.1, 0.5), 0.6)
	_streams[&"cura"] = _wav(_som_arpejo([659.25, 987.77], 0.11, 0.12, 0.42), 0.5)
	_streams[&"prisma"] = _wav(_som_arpejo([880.0, 1174.66, 1568.0, 2093.0], 0.065, 0.1, 0.48), 0.55)
	_streams[&"raio"] = _wav(_som_raio(), 0.75)
	_streams[&"bola_fogo"] = _wav(_som_fogo(), 0.6)
	_streams[&"coroa_quebra"] = _wav(_som_quebra(), 0.7)
	_streams[&"ui"] = _wav(_som_sino(0.08, 987.77, 0.035), 0.4)
	_streams[&"bau_abrir"] = _wav(_som_arpejo([523.25, 659.25, 783.99, 1046.5, 1318.51, 1567.98], 0.075, 0.17, 0.95), 0.68)


## Monta um AudioStreamWAV 16 bits mono a partir de amostras -1..1, normalizando pico para `volume`.
func _wav(amostras: PackedFloat32Array, volume: float) -> AudioStreamWAV:
	var pico: float = 0.0001
	for v: float in amostras:
		pico = maxf(pico, absf(v))
	var ganho: float = clampf(volume, 0.05, 1.0) / pico
	var dados := PackedByteArray()
	dados.resize(amostras.size() * 2)
	for i: int in range(amostras.size()):
		var v: float = tanh(amostras[i] * ganho * 1.15)
		dados.encode_s16(i * 2, clampi(int(v * 30000.0), -32000, 32000))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = TAXA
	wav.stereo = false
	wav.data = dados
	return wav


## Ruído filtrado (passa-baixa de um polo) com envelope em sino: whoosh de golpe e dash.
func _som_whoosh(duracao: float, corte_ini: float, corte_fim: float) -> PackedFloat32Array:
	var n: int = int(duracao * TAXA)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var y: float = 0.0
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var corte: float = clampf(lerpf(corte_ini, corte_fim, sin(u * PI)), 0.02, 0.9)
		y = lerpf(y, rng.randf_range(-1.0, 1.0), corte)
		out[i] = y * sin(u * PI) * sin(u * PI)
	return out


## Golpe com queda de tom + estalo de ruído no ataque.
func _som_impacto(duracao: float, f0: float, f1: float, decaimento: float, ruido: float, drive: float) -> PackedFloat32Array:
	var n: int = int(duracao * TAXA)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for i: int in range(n):
		var t: float = float(i) / float(TAXA)
		var u: float = float(i) / float(n)
		var fase: float = TAU * (f0 * t + 0.5 * (f1 - f0) * t * t / duracao)
		var env: float = exp(-t / maxf(decaimento, 0.005))
		var ataque: float = clampf(t / 0.004, 0.0, 1.0)
		var corpo: float = sin(fase) + 0.35 * sin(fase * 2.0)
		var estalo: float = rng.randf_range(-1.0, 1.0) * exp(-t / 0.018) * ruido
		out[i] = tanh((corpo * env + estalo) * drive) * ataque * (1.0 - u * 0.2)
	return out


## Dano no jogador: tom quadrado descendente com leve vibrato.
func _som_dano() -> PackedFloat32Array:
	var duracao: float = 0.24
	var n: int = int(duracao * TAXA)
	var out := PackedFloat32Array()
	out.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(TAXA)
		var u: float = t / duracao
		var f: float = lerpf(330.0, 130.0, u) * (1.0 + 0.03 * sin(t * 90.0))
		var fase: float = TAU * f * t
		var quadrada: float = signf(sin(fase)) * 0.5 + sin(fase) * 0.5
		var env: float = exp(-t / 0.085) * clampf(t / 0.004, 0.0, 1.0)
		out[i] = quadrada * env
	return out


## Morte de inimigo: "puff" de ruído + tom caindo até o grave.
func _som_morte() -> PackedFloat32Array:
	var duracao: float = 0.4
	var n: int = int(duracao * TAXA)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var y: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(TAXA)
		# A fase integra a queda de tom (430 Hz → 70 Hz).
		var fase: float = TAU * (430.0 * t - (430.0 - 70.0) * t * t / (2.0 * duracao))
		var env: float = exp(-t / 0.14) * clampf(t / 0.01, 0.0, 1.0)
		y = lerpf(y, rng.randf_range(-1.0, 1.0), 0.35)
		out[i] = (sin(fase) * 0.6 + y * exp(-t / 0.09) * 1.1) * env
	return out


## Raio de cristal: estalo ruidoso + serra brilhante caindo.
func _som_raio() -> PackedFloat32Array:
	var duracao: float = 0.38
	var n: int = int(duracao * TAXA)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i: int in range(n):
		var t: float = float(i) / float(TAXA)
		var u: float = t / duracao
		var fase: float = TAU * (2200.0 * t - (2200.0 - 220.0) * t * t / (2.0 * duracao * 2.2))
		var serra: float = fmod(fase / TAU, 1.0) * 2.0 - 1.0
		var estalo: float = rng.randf_range(-1.0, 1.0) * (0.6 + 0.4 * sin(t * 170.0))
		var env: float = exp(-t / 0.15) * clampf(t / 0.003, 0.0, 1.0)
		out[i] = (serra * 0.55 + estalo * 0.65) * env
	return out


## Bola de fogo: whoosh grave em subida com crepitar suave.
func _som_fogo() -> PackedFloat32Array:
	var duracao: float = 0.32
	var n: int = int(duracao * TAXA)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 53
	var y: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(TAXA)
		var u: float = t / duracao
		var corte: float = clampf(lerpf(0.05, 0.4, u), 0.02, 0.9)
		y = lerpf(y, rng.randf_range(-1.0, 1.0), corte)
		var fase: float = TAU * (150.0 * t - 40.0 * t * t / duracao)
		var env: float = sin(u * PI)
		out[i] = (y * 1.2 + sin(fase) * 0.45) * env
	return out


## Quebra na Coroa de Cristais: estilhaços agudos (sinos curtos) + ruído de vidro.
func _som_quebra() -> PackedFloat32Array:
	var duracao: float = 0.42
	var n: int = int(duracao * TAXA)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 67
	var notas: Array[float] = [1900.0, 2480.0, 3150.0, 3980.0]
	var atrasos: Array[float] = [0.0, 0.015, 0.03, 0.05]
	for i: int in range(n):
		var t: float = float(i) / float(TAXA)
		var v: float = 0.0
		for k: int in range(notas.size()):
			var dt: float = t - float(atrasos[k])
			if dt >= 0.0:
				v += sin(TAU * float(notas[k]) * dt) * exp(-dt / 0.11) * 0.45
		v += rng.randf_range(-1.0, 1.0) * exp(-t / 0.05) * 0.7
		out[i] = v * clampf(t / 0.002, 0.0, 1.0) * exp(-t / 0.2)
	return out


## Sino curto e doce (Lasca de Sol, botão de UI).
func _som_sino(duracao: float, freq: float, decaimento: float) -> PackedFloat32Array:
	var n: int = int(duracao * TAXA)
	var out := PackedFloat32Array()
	out.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(TAXA)
		var env: float = exp(-t / maxf(decaimento, 0.01)) * clampf(t / 0.003, 0.0, 1.0)
		var v: float = sin(TAU * freq * t) + 0.32 * sin(TAU * freq * 2.0 * t) + 0.14 * sin(TAU * freq * 3.0 * t)
		out[i] = v * env
	return out


## Arpejo de notas suaves sobrepostas (poção, cura, prisma).
func _som_arpejo(notas: Array[float], passo: float, decaimento: float, duracao_total: float) -> PackedFloat32Array:
	var n: int = int(duracao_total * TAXA)
	var out := PackedFloat32Array()
	out.resize(n)
	for k: int in range(notas.size()):
		var inicio: float = float(k) * passo
		var freq: float = float(notas[k])
		var i0: int = int(inicio * TAXA)
		for i: int in range(i0, n):
			var t: float = float(i - i0) / float(TAXA)
			var env: float = exp(-t / maxf(decaimento, 0.01)) * clampf(t / 0.004, 0.0, 1.0)
			out[i] += (sin(TAU * freq * t) + 0.25 * sin(TAU * freq * 2.0 * t)) * env * 0.55
	return out
