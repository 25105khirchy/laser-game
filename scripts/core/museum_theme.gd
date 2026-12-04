class_name MuseumTheme
extends RefCounted
## Thème du défi national « Le Musée des réussites de l'Humanité (2006-2046) » :
## le dédale est le musée de 2046, chaque salle en est une aile et chaque porte
## franchie fait retrouver une réussite. Purement narratif : aucune règle ne change.

const HALL := "Hall du musée"

## Réussites réelles (2006-2026) puis futurs imaginés (2031-2046), comme au musée.
const ACHIEVEMENTS := [
	"2007 · La Grande Muraille verte",
	"2007 · Le smartphone",
	"2010 · Le génome de Néandertal",
	"2012 · L'édition du génome CRISPR",
	"2013 · Curiosity chante sur Mars",
	"2015 · La fusée qui se repose",
	"2016 · AlphaGo et le coup 37",
	"2016 · Le tour du monde au soleil",
	"2017 · L'architecture Transformer",
	"2019 · L'avantage quantique",
	"2020 · Les vaccins à ARN messager",
	"2021 · AlphaFold et les protéines",
	"2021 · Ingenuity vole sur Mars",
	"2021 · Le télescope James-Webb",
	"2022 · L'allumage de la fusion",
	"2023 · Le vaccin contre le paludisme",
	"2023 · Le traité sur la haute mer",
	"2024 · Notre-Dame rouvre ses portes",
	"2031 · SAHEL-AQUA, l'eau du désert (imaginé)",
	"2034 · Des organes à la demande (imaginé)",
	"2039 · Première base sur Mars (imaginé)",
	"2046 · L'habitat en anneau (imaginé)",
]

static var found: Array[String] = []


static func reset() -> void:
	found.clear()


## Réussite retrouvée en franchissant une porte (jamais deux fois la même tant qu'il en reste).
static func discover(rng: RandomNumberGenerator) -> String:
	var left: Array = ACHIEVEMENTS.filter(func(a): return not found.has(a))
	if left.is_empty():
		return ""
	var a: String = left[rng.randi_range(0, left.size() - 1)]
	found.append(a)
	return a
