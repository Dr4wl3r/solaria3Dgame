class_name HeroCatalog
extends RefCounted
## Catálogo único dos 3 heróis jogáveis (Bram, Lyra, Linki): modelo, arma, papel de combate,
## cooldowns, cores e textos da UI. O herói (`character_id`) é independente da vaga de controle
## (`control_slot` 1 = P1, 2 = P2), então qualquer herói joga em qualquer vaga e em qualquer modo.

const BRAM: String = "bram"
const LYRA: String = "lyra"
const LINKI: String = "linki"
const ORDEM: Array[String] = [BRAM, LYRA, LINKI]
## Padrões: Bram na vaga 1 e Lyra na vaga 2 (Solo começa em Bram; Co-op começa com Bram + Lyra).
const PADRAO_SOLO: String = BRAM
const PADRAO_COOP_P1: String = BRAM
const PADRAO_P2: String = LYRA

## Espelham PlayerController.PlayerRole (HEAVY_MELEE, RANGED_MAGE, SOLO_RANGER).
const PAPEL_MELEE: int = 0
const PAPEL_MAGO: int = 1
const PAPEL_RANGER: int = 2

const CENA_BRAM: PackedScene = preload("res://assets/models/kaykit_adventurers/Characters/gltf/Barbarian.glb")
const ARMA_BRAM: PackedScene = preload("res://assets/models/kaykit_adventurers/Assets/gltf/axe_2handed.gltf")
const CENA_LYRA: PackedScene = preload("res://assets/models/kaykit_adventurers/Characters/gltf/Mage.glb")
const ARMA_LYRA: PackedScene = preload("res://assets/models/kaykit_adventurers/Assets/gltf/staff.gltf")
const CENA_LINKI: PackedScene = preload("res://assets/models/kaykit_adventurers/Characters/gltf/Knight.glb")
const ARMA_LINKI: PackedScene = preload("res://assets/models/kaykit_adventurers/Assets/gltf/sword_1handed.gltf")

const COR_OURO: Color = Color(1.0, 0.86, 0.45)

const DEFINICOES: Dictionary = {
	BRAM: {
		"id": BRAM,
		"nome": "Bram",
		"frase": "Força bruta em corpo a corpo: o machado e a Pisada Pesada racham o chão.",
		"papel": PAPEL_MELEE,
		"cena": CENA_BRAM,
		"arma": ARMA_BRAM,
		"attack_cooldown": 0.5,
		"special_cooldown": 1.2,
		"is_heavy": true,
		"cor": Color(1.0, 0.72, 0.42),
		"cor_brilho": Color(1.0, 0.62, 0.26),
		"habilidades": [
			{"nome": "Golpe Pesado", "curto": "Golpe", "icone": ArenaHud.Icone.MACHADO},
			{"nome": "Pisada Pesada", "curto": "Pisada", "icone": ArenaHud.Icone.IMPACTO},
			{"nome": "Dash", "curto": "Dash", "icone": ArenaHud.Icone.DASH},
		],
	},
	LYRA: {
		"id": LYRA,
		"nome": "Lyra",
		"frase": "Magia à distância: orbe teleguiado e a Coroa de Cristais que protege quem está perto.",
		"papel": PAPEL_MAGO,
		"cena": CENA_LYRA,
		"arma": ARMA_LYRA,
		"attack_cooldown": 0.5,
		"special_cooldown": 2.2,
		"is_heavy": false,
		"cor": Color(0.74, 0.72, 1.0),
		"cor_brilho": Color(0.62, 0.55, 1.0),
		"mira_cor": Color(0.72, 0.9, 1.0, 0.9),
		"mira_acento": Color(0.62, 0.5, 1.0, 0.95),
		"habilidades": [
			{"nome": "Orbe Mágico", "curto": "Orbe", "icone": ArenaHud.Icone.ORBE},
			{"nome": "Coroa de Cristais", "curto": "Coroa", "icone": ArenaHud.Icone.COROA},
			{"nome": "Dash", "curto": "Dash", "icone": ArenaHud.Icone.DASH},
		],
	},
	LINKI: {
		"id": LINKI,
		"nome": "Linki",
		"frase": "O Guardião das Fronteiras: corte ágil, Chuva de Raios de Cristais e Totens de Solária.",
		"papel": PAPEL_RANGER,
		"cena": CENA_LINKI,
		"arma": ARMA_LINKI,
		"attack_cooldown": 0.24,
		"special_cooldown": 1.8,
		"is_heavy": false,
		"cor": Color(0.55, 0.9, 1.0),
		"cor_brilho": Color(0.36, 0.78, 1.0),
		"habilidades": [
			{"nome": "Corte Ágil", "curto": "Corte", "icone": ArenaHud.Icone.ESPADA},
			{"nome": "Chuva de Raios", "curto": "Chuva", "icone": ArenaHud.Icone.RAIO},
			{"nome": "Dash", "curto": "Dash", "icone": ArenaHud.Icone.DASH},
		],
	},
}


## Id válido ("bram", "lyra" ou "linki"); qualquer outra coisa cai no padrão da vaga 1 (Bram).
static func normalizar(id: String) -> String:
	var limpo: String = id.strip_edges().to_lower()
	return limpo if DEFINICOES.has(limpo) else PADRAO_SOLO


static func get_def(id: String) -> Dictionary:
	return DEFINICOES[normalizar(id)] as Dictionary


static func nome(id: String) -> String:
	return str(get_def(id).get("nome", "?"))


static func cor(id: String) -> Color:
	return get_def(id).get("cor", COR_OURO) as Color


## Outro herói válido diferente de `id` (desempata a dupla no Co-op).
static func outro(id: String) -> String:
	var atual: String = normalizar(id)
	for candidato: String in ORDEM:
		if candidato != atual:
			return candidato
	return PADRAO_SOLO


## Habilidades do herói já com a tecla da vaga (1 = P1, 2 = P2) para os chips da seleção/HUD.
static func habilidades_do_slot(id: String, slot: int) -> Array[Dictionary]:
	var bruto: Array = get_def(id).get("habilidades", []) as Array
	var eh_linki: bool = normalizar(id) == LINKI
	var saida: Array[Dictionary] = []
	for i: int in range(bruto.size()):
		var item: Dictionary = bruto[i] as Dictionary
		var tecla: String = ""
		if i == 0:
			tecla = ("Clique/F" if slot == 1 else "K") if eh_linki else ("F" if slot == 1 else "K")
		elif i == 1:
			tecla = ("Dir./G" if slot == 1 else "L") if eh_linki else ("G" if slot == 1 else "L")
		else:
			tecla = "Shift/C" if slot == 1 else "O /"
		saida.append({
			"nome": str(item.get("nome", "")),
			"curto": str(item.get("curto", "")),
			"icone": int(item.get("icone", 0)),
			"tecla": tecla,
		})
	return saida


## Linha curta de controles da vaga para a tela de seleção do Co-op.
static func controles_resumo(id: String, slot: int) -> String:
	var eh_linki: bool = normalizar(id) == LINKI
	if slot == 2:
		if eh_linki:
			return "Setas · Enter · K corte · L Chuva (mira pela direção) · J totem · P · O /"
		return "Setas · Enter · K ataque · L especial · J interagir · P poção · O / dash"
	if eh_linki:
		return "WASD · Espaço · F/Clique corte · G/Dir. Chuva · E totem · Q · Shift/C"
	return "WASD · Espaço · F ataque · G especial · E interagir · Q poção · Shift/C"
