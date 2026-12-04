class_name DoorDirector
extends RefCounted
## Génère les portes d'un carrefour.
## - Anti-répétition : le type de la salle qu'on vient de terminer n'est JAMAIS
##   proposé au carrefour suivant.
## - Contenu des salles caché ; certains effets sont visibles (symbole), d'autres
##   CACHÉS (porte d'apparence neutre mais piégée/bonus), d'autres CHANGENT dans le
##   temps (le symbole tourne toutes les 2 s : on récupère celui affiché au passage).
## - Une suite de portes précise déclenche un combo (voir GameConfig.COMBOS).

const C = preload("res://scripts/core/game_config.gd")
const DOOR_COUNT := 3
const SYMBOL_CHANCE := 0.55
const HIDDEN_CHANCE := 0.2     # parmi les portes à effet
const CYCLE_CHANCE := 0.25     # parmi les portes à effet
const SYMBOL_WEIGHTS := {
	C.DoorSymbol.REVERSE: 3,
	C.DoorSymbol.HOURGLASS: 3,
	C.DoorSymbol.SKULL: 2,
	C.DoorSymbol.STAR: 3,          # source des capacités : un peu plus fréquente
	C.DoorSymbol.SOUND: 2,
	C.DoorSymbol.SCRAMBLE: 2,
}


## Renvoie [{type, symbol, hidden: bool, cycle: Array[int]}, ...]
static func make_choices(last_type: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var types: Array[int] = [C.RoomType.PUZZLE, C.RoomType.ENEMIES, C.RoomType.SHIFTING, C.RoomType.BADGES]
	types.erase(last_type)
	# Mélange Fisher-Yates avec le RNG fourni (testable / reproductible)
	for i in range(types.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := types[i]
		types[i] = types[j]
		types[j] = tmp
	var out: Array[Dictionary] = []
	var used_symbols: Array[int] = []
	for i in mini(DOOR_COUNT, types.size()):
		var door := {"type": types[i], "symbol": C.DoorSymbol.NONE, "hidden": false, "cycle": []}
		if rng.randf() < SYMBOL_CHANCE:
			var sym := _weighted_symbol(rng, used_symbols)
			used_symbols.append(sym)
			door.symbol = sym
			var r := rng.randf()
			if r < HIDDEN_CHANCE:
				door.hidden = true
			elif r < HIDDEN_CHANCE + CYCLE_CHANCE:
				var cycle: Array[int] = [sym]
				for k in rng.randi_range(1, 2):
					var other := _weighted_symbol(rng, cycle)
					if other != C.DoorSymbol.NONE:
						cycle.append(other)
				door.cycle = cycle
		out.append(door)
	return out


static func _weighted_symbol(rng: RandomNumberGenerator, exclude: Array[int]) -> int:
	var total := 0
	for s in SYMBOL_WEIGHTS:
		if s not in exclude:
			total += SYMBOL_WEIGHTS[s]
	if total == 0:
		return C.DoorSymbol.NONE
	var r := rng.randi_range(1, total)
	for s in SYMBOL_WEIGHTS:
		if s in exclude:
			continue
		r -= SYMBOL_WEIGHTS[s]
		if r <= 0:
			return s
	return C.DoorSymbol.NONE
