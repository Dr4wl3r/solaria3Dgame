extends Node
## Autoload "GameState": economia e progresso compartilhados entre os heróis da dupla (Bram, Lyra e
## Linki são jogáveis em qualquer modo/vaga). Guarda Coins (moeda), Poções, Estilhaços de Coração,
## nível de arma (Forja Nv 1–3), chaves, baús e compras, salva/carrega em JSON local
## (user://solaria_save.json) e avisa a HUD por sinais.

signal coins_alteradas(coins: int)
signal pocoes_alteradas(pocoes: int, max_pocoes: int)
signal estilhacos_alterados(estilhacos: int, bonus_coracoes: int)
signal coracao_maximo_ganho(bonus_coracoes: int)

const CAMINHO_SAVE: String = "user://solaria_save.json"
const MAX_POCOES_PADRAO: int = 3
const POCOES_INICIAIS: int = 1
## Corações curados por Poção de Cura (uso rápido [Q]/[P]).
const POCAO_CURA_CORACOES: int = 2
## Estilhaços de Coração necessários para +1 coração máximo permanente.
const ESTILHACOS_POR_CORACAO: int = 4
## Multiplicador de dano por nível de arma da Forja (índice = nivel_arma - 1): Nv 1–3, +25% por nível.
const MULTIPLICADORES_DANO: Array[float] = [1.0, 1.25, 1.5]
const REINO_INICIAL: int = 1
const MODO_COOP: String = "coop"
const MODO_SOLO: String = "solo"

var coins: int = 0
## Compatibilidade de leitura para scripts antigos: "Lascas de Sol" virou "Coins".
var lascas_de_sol: int:
	get:
		return coins
var pocoes: int = POCOES_INICIAIS
var max_pocoes: int = MAX_POCOES_PADRAO
var estilhacos_coracao: int = 0
var bonus_coracoes: int = 0
var nivel_arma: int = 1
var chaves: int = 0
var baus_abertos: Dictionary = {}
var compras_feitas: Dictionary = {}
var reino_atual: int = REINO_INICIAL
## Modo escolhido no Título (Solo-first: Solo é o padrão) e heróis por vaga de controle.
var modo_de_jogo: String = MODO_SOLO
## Herói do P1 (vaga 1): "bram" por padrão; também aceita "lyra" ou "linki". Independente do modo.
var p1_hero: String = HeroCatalog.PADRAO_COOP_P1
## Herói do P2 (vaga 2), usado só no Co-op (sempre diferente de p1_hero no Co-op).
var p2_hero: String = HeroCatalog.PADRAO_P2


func _ready() -> void:
	carregar()


# --- Coins (moeda) -----------------------------------------------------------------------------

func add_coins(quantidade: int) -> void:
	if quantidade <= 0:
		return
	coins += quantidade
	coins_alteradas.emit(coins)


func gastar_coins(quantidade: int) -> bool:
	if quantidade <= 0 or coins < quantidade:
		return false
	coins -= quantidade
	coins_alteradas.emit(coins)
	return true


## Aliases antigos ("Lascas de Sol") mantidos por compatibilidade.
func add_lascas(quantidade: int) -> void:
	add_coins(quantidade)


func gastar_lascas(quantidade: int) -> bool:
	return gastar_coins(quantidade)


## Chaves (baús que requerem chave).
func add_chave(quantidade: int = 1) -> void:
	if quantidade <= 0:
		return
	chaves += quantidade
	salvar()


# --- Poções de Cura ---------------------------------------------------------------------------

func add_pocao(quantidade: int = 1) -> bool:
	if quantidade <= 0 or pocoes >= max_pocoes:
		return false
	var novo: int = mini(pocoes + quantidade, max_pocoes)
	if novo == pocoes:
		return false
	pocoes = novo
	pocoes_alteradas.emit(pocoes, max_pocoes)
	return true


## Consome 1 poção do estoque compartilhado; quem cura é o chamador (PlayerController).
func usar_pocao() -> bool:
	if pocoes <= 0:
		return false
	pocoes -= 1
	pocoes_alteradas.emit(pocoes, max_pocoes)
	return true


# --- Estilhaços de Coração (vida máxima permanente) --------------------------------------------

func add_estilhaco_coracao(quantidade: int = 1) -> void:
	if quantidade <= 0:
		return
	var ganhos: int = 0
	for _i: int in range(quantidade):
		estilhacos_coracao += 1
		if estilhacos_coracao >= ESTILHACOS_POR_CORACAO:
			estilhacos_coracao -= ESTILHACOS_POR_CORACAO
			bonus_coracoes += 1
			ganhos += 1
	estilhacos_alterados.emit(estilhacos_coracao, bonus_coracoes)
	if ganhos <= 0:
		return
	_aplicar_bonus_aos_jogadores(ganhos)
	coracao_maximo_ganho.emit(bonus_coracoes)
	salvar()


## Aplica o bônus permanente de corações ao jogador (max_hp = base + bonus_coracoes).
func aplicar_bonus_no_jogador(jogador: Node, curar_coracoes: int = 0) -> void:
	if jogador == null or not is_instance_valid(jogador):
		return
	if jogador.has_method("aplicar_bonus_coracoes"):
		jogador.call("aplicar_bonus_coracoes", bonus_coracoes, curar_coracoes)


func _aplicar_bonus_aos_jogadores(curar_coracoes: int = 0) -> void:
	if not is_inside_tree():
		return
	for no: Node in get_tree().get_nodes_in_group("players"):
		aplicar_bonus_no_jogador(no, curar_coracoes)


# --- Arma -------------------------------------------------------------------------------------

func get_multiplicador_dano() -> float:
	var indice: int = clampi(nivel_arma - 1, 0, MULTIPLICADORES_DANO.size() - 1)
	return MULTIPLICADORES_DANO[indice]


# --- Baús, compras e modo de jogo -------------------------------------------------------------

func registrar_bau_aberto(id_bau: String) -> bool:
	if id_bau.is_empty() or is_bau_aberto(id_bau):
		return false
	baus_abertos[id_bau] = true
	salvar()
	return true


func is_bau_aberto(id_bau: String) -> bool:
	return bool(baus_abertos.get(id_bau, false))


## Marca uma compra da Loja (id único do item/nível) e salva o progresso.
func registrar_compra(id_compra: String) -> bool:
	if id_compra.is_empty():
		return false
	compras_feitas[id_compra] = true
	salvar()
	return true


func definir_modo_de_jogo(modo: String) -> void:
	modo_de_jogo = MODO_SOLO if modo == MODO_SOLO else MODO_COOP


## Escolha feita na tela de seleção: modo + herói de cada vaga (normaliza ids e a dupla).
func definir_selecao(modo: String, heroi_p1: String, heroi_p2: String) -> void:
	definir_modo_de_jogo(modo)
	p1_hero = HeroCatalog.normalizar(heroi_p1)
	p2_hero = HeroCatalog.normalizar(heroi_p2)
	garantir_selecao_para_modo()


## Conserta a seleção ao carregar/voltar para um modo: heróis válidos e, no Co-op, sem duplicata.
func garantir_selecao_para_modo() -> void:
	p1_hero = HeroCatalog.normalizar(p1_hero)
	p2_hero = HeroCatalog.normalizar(p2_hero)
	if modo_de_jogo == MODO_COOP and p2_hero == p1_hero:
		p2_hero = HeroCatalog.PADRAO_P2 if HeroCatalog.PADRAO_P2 != p1_hero else HeroCatalog.outro(p1_hero)


## Existe save em disco (habilita "Continuar" e define se o título recria o arquivo)?
func tem_save() -> bool:
	return FileAccess.file_exists(CAMINHO_SAVE)


## Texto curto do save para o "Continuar" do título: "Solo · Linki" ou "Co-op · Lyra + Bram".
func rotulo_selecao() -> String:
	var nome_p1: String = HeroCatalog.nome(p1_hero)
	if modo_de_jogo == MODO_SOLO:
		return "Solo · %s" % nome_p1
	return "Co-op · %s + %s" % [nome_p1, HeroCatalog.nome(p2_hero)]


# --- Progresso e persistência -----------------------------------------------------------------

func resetar_progresso() -> void:
	coins = 0
	pocoes = POCOES_INICIAIS
	max_pocoes = MAX_POCOES_PADRAO
	estilhacos_coracao = 0
	bonus_coracoes = 0
	nivel_arma = 1
	chaves = 0
	baus_abertos.clear()
	compras_feitas.clear()
	reino_atual = REINO_INICIAL
	if FileAccess.file_exists(CAMINHO_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CAMINHO_SAVE))
	_aplicar_bonus_aos_jogadores(0)
	_emitir_tudo()


func salvar() -> bool:
	var dados: Dictionary = {
		"coins": coins,
		"pocoes": pocoes,
		"max_pocoes": max_pocoes,
		"estilhacos_coracao": estilhacos_coracao,
		"bonus_coracoes": bonus_coracoes,
		"nivel_arma": nivel_arma,
		"chaves": chaves,
		"baus_abertos": baus_abertos,
		"compras_feitas": compras_feitas,
		"reino_atual": reino_atual,
		"modo_de_jogo": modo_de_jogo,
		"p1_hero": p1_hero,
		"p2_hero": p2_hero,
	}
	var arquivo: FileAccess = FileAccess.open(CAMINHO_SAVE, FileAccess.WRITE)
	if arquivo == null:
		push_warning("GameState: não foi possível salvar em %s." % CAMINHO_SAVE)
		return false
	arquivo.store_string(JSON.stringify(dados, "\t"))
	arquivo.close()
	return true


func carregar() -> bool:
	if not FileAccess.file_exists(CAMINHO_SAVE):
		return false
	var arquivo: FileAccess = FileAccess.open(CAMINHO_SAVE, FileAccess.READ)
	if arquivo == null:
		return false
	var texto: String = arquivo.get_as_text()
	arquivo.close()
	var leitor := JSON.new()
	if leitor.parse(texto) != OK:
		push_warning("GameState: save corrompido em %s; usando progresso padrão." % CAMINHO_SAVE)
		return false
	var bruto: Variant = leitor.data
	if not (bruto is Dictionary):
		push_warning("GameState: save inválido em %s; usando progresso padrão." % CAMINHO_SAVE)
		return false
	var dados: Dictionary = bruto as Dictionary
	# Lê "coins" e migra saves antigos com "lascas_de_sol".
	coins = maxi(0, _inteiro(dados.get("coins", dados.get("lascas_de_sol")), 0))
	max_pocoes = maxi(1, _inteiro(dados.get("max_pocoes"), MAX_POCOES_PADRAO))
	pocoes = clampi(_inteiro(dados.get("pocoes"), POCOES_INICIAIS), 0, max_pocoes)
	estilhacos_coracao = clampi(_inteiro(dados.get("estilhacos_coracao"), 0), 0, ESTILHACOS_POR_CORACAO - 1)
	bonus_coracoes = maxi(0, _inteiro(dados.get("bonus_coracoes"), 0))
	nivel_arma = clampi(_inteiro(dados.get("nivel_arma"), 1), 1, MULTIPLICADORES_DANO.size())
	chaves = maxi(0, _inteiro(dados.get("chaves"), 0))
	reino_atual = maxi(1, _inteiro(dados.get("reino_atual"), REINO_INICIAL))
	modo_de_jogo = MODO_SOLO if str(dados.get("modo_de_jogo", MODO_SOLO)) == MODO_SOLO else MODO_COOP
	# Saves antigos não têm heróis: Solo começa em Bram; Co-op começa com a dupla clássica Bram + Lyra.
	var p1_padrao: String = HeroCatalog.PADRAO_SOLO if modo_de_jogo == MODO_SOLO else HeroCatalog.PADRAO_COOP_P1
	p1_hero = HeroCatalog.normalizar(str(dados.get("p1_hero", ""))) if dados.has("p1_hero") else p1_padrao
	p2_hero = HeroCatalog.normalizar(str(dados.get("p2_hero", ""))) if dados.has("p2_hero") else HeroCatalog.PADRAO_P2
	garantir_selecao_para_modo()
	baus_abertos = _dicionario(dados.get("baus_abertos"))
	compras_feitas = _dicionario(dados.get("compras_feitas"))
	_emitir_tudo()
	return true


func _inteiro(valor: Variant, padrao: int) -> int:
	if valor is int or valor is float:
		return int(valor)
	return padrao


func _dicionario(valor: Variant) -> Dictionary:
	if valor is Dictionary:
		return (valor as Dictionary).duplicate(true)
	return {}


func _emitir_tudo() -> void:
	coins_alteradas.emit(coins)
	pocoes_alteradas.emit(pocoes, max_pocoes)
	estilhacos_alterados.emit(estilhacos_coracao, bonus_coracoes)
