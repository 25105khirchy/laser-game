class_name PuzzleRoom
extends RoomBase
## 1. Labyrinthe-énigme : 8 énigmes différentes (intelligence, observation, mémoire).
## Le type est tiré au hasard en excluant les 3 derniers joués : la même énigme ne
## revient jamais avant 4 salles. Les valeurs (nombres, mots, couleurs) sont tirées
## à chaque fois. Toutes les dalles sont sur des cases connectées (labyrinthe
## parfait) => toujours soluble. Mauvaise dalle = -3 s.

enum Kind {
	ORDER,       # intelligence : 1 -> N dans l'ordre
	EQUATION,    # intelligence : résoudre un calcul
	SEQUENCE,    # intelligence : compléter une suite logique
	MULTIPLES,   # intelligence : activer tous les multiples de k
	ODD_ONE,     # observation : un seul nombre diffère des autres
	COLOR_WORD,  # observation : le mot ÉCRIT en couleur X (piège de Stroop)
	COLOR_MEMORY,  # mémoire : suite de couleurs vue au début, à refaire dans l'ordre
	WORD_MEMORY,   # mémoire : mots vus au début, à retrouver
}
const KIND_COUNT := 8
const NO_REPEAT := 3
const WRONG_PENALTY := 3.0
const MEMORY_TIME := 5.0
const KIND_NAMES := {
	Kind.ORDER: "Ordre", Kind.EQUATION: "Calcul", Kind.SEQUENCE: "Suite logique",
	Kind.MULTIPLES: "Multiples", Kind.ODD_ONE: "L'intrus", Kind.COLOR_WORD: "Couleurs",
	Kind.COLOR_MEMORY: "Mémoire des couleurs", Kind.WORD_MEMORY: "Mémoire des mots",
}
const COLORS := {
	"ROUGE": Color("ff2e4d"), "BLEU": Color("2f7bff"), "VERT": Color("00ff9c"),
	"JAUNE": Color("ffd100"), "VIOLET": Color("b45cff"), "ORANGE": Color("ff8a1f"),
}
const WORDS := ["THÉ", "DUNE", "CHAMEAU", "DATTE", "TENTE", "PUITS", "OASIS", "ÉTOILE",
	"LUNE", "SABLE", "PALMIER", "CARAVANE", "TAMBOUR", "LAIT", "VENT", "NUIT"]

static var history: Array[int] = []   # types récents (partagé entre salles)
static var force_kind := -1           # tests / debug

var kind := 0
var _buttons: Array[PuzzleButton] = []
var _next := 0
var _goal := 0                  # nombre de bonnes dalles à activer
var _memory_hidden := false
var _memory_text := ""


static func pick_kind(rng_value: int = -1) -> int:
	if force_kind >= 0:
		return force_kind
	var pool: Array[int] = []
	for candidate in KIND_COUNT:
		if candidate not in history:
			pool.append(candidate)
	var chosen: int = pool[(rng_value if rng_value >= 0 else randi()) % pool.size()]
	history.append(chosen)
	while history.size() > NO_REPEAT:
		history.pop_front()
	return chosen


func _build() -> void:
	var size := C.maze_cells(level)
	grid = MazeGrid.new(size.x, size.y)
	grid.generate_maze(0.12, 0.10)
	_build_static_maze()
	kind = pick_kind()
	match kind:
		Kind.ORDER: _setup_order()
		Kind.EQUATION: _setup_equation()
		Kind.SEQUENCE: _setup_sequence()
		Kind.MULTIPLES: _setup_multiples()
		Kind.ODD_ONE: _setup_odd_one()
		Kind.COLOR_WORD: _setup_color_word()
		Kind.COLOR_MEMORY: _setup_color_memory()
		Kind.WORD_MEMORY: _setup_word_memory()


## À partir du niveau 4, un bot tireur patrouille le labyrinthe-énigme.
func _on_started() -> void:
	if level >= 4:
		spawn_enemy("shooter", grid.random_open_cell([grid.entrance()], 8))
	if kind == Kind.COLOR_MEMORY or kind == Kind.WORD_MEMORY:
		get_tree().create_timer(MEMORY_TIME, false).timeout.connect(_hide_memory)


func _hide_memory() -> void:
	if _finished:
		return
	_memory_hidden = true
	set_hint(("Mémoire des couleurs : refais la suite dans l'ordre" if kind == Kind.COLOR_MEMORY
		else "Mémoire des mots : marche sur les %d mots vus" % _goal))


# ------------------------------------------------------------------ Dalles

## values = [[texte, est_bon(bool) ou ordre(int), couleur texte, couleur dalle], ...]
func _spawn_pads(values: Array) -> void:
	var taken: Array[Vector2i] = [grid.entrance(), grid.exit()]
	for i in values.size():
		var v: Array = values[i]
		var cell := grid.random_open_cell(taken, 3)
		taken.append(cell)
		var b := PuzzleButton.new()
		b.text = v[0]
		b.order = v[1]
		b.text_color = v[2] if v.size() > 2 else C.NEON_CYAN
		b.pad_color = v[3] if v.size() > 3 else C.NEON_CYAN
		add_child(b)
		b.position = grid.cell_to_world(cell)
		b.stepped.connect(_on_button_stepped)
		_buttons.append(b)


func _pad_count(base: int) -> int:
	return clampi(base + level / 3, base, base + 2)


func _setup_order() -> void:
	_goal = C.puzzle_buttons(level)
	var values: Array = []
	for i in _goal:
		values.append([str(i + 1), i])
	_spawn_pads(values)
	set_hint("Ordre : active les dalles de 1 à %d" % _goal)


## Une seule bonne réponse parmi des leurres proches.
func _setup_choice(question: String, answer: int) -> void:
	_goal = 1
	var opts: Array[int] = [answer]
	var deltas := [1, -1, 2, -2, 3, 10, -10, 5]
	deltas.shuffle()
	for d in deltas:
		if opts.size() >= _pad_count(4):
			break
		if answer + d >= 0 and answer + d not in opts:
			opts.append(answer + d)
	var values: Array = []
	for o in opts:
		values.append([str(o), 1 if o == answer else 0])
	_spawn_pads(values)
	set_hint(question)


func _setup_equation() -> void:
	var a := randi_range(2, 9 + level)
	var b := randi_range(2, 9)
	var c := randi_range(1, 9)
	match randi() % (2 if level < 3 else 4):
		0: _setup_choice("Calcul : %d + %d = ?" % [a, b], a + b)
		1: _setup_choice("Calcul : %d × %d = ?" % [a, b], a * b)
		2: _setup_choice("Calcul : %d × %d − %d = ?" % [a, b, c], a * b - c)
		_: _setup_choice("Calcul : (%d + %d) × %d = ?" % [a, c, b], (a + c) * b)


func _setup_sequence() -> void:
	var s: Array[int] = []
	match randi() % 5:
		0:   # arithmétique
			var start := randi_range(1, 9)
			var step := randi_range(2, 7)
			for i in 5: s.append(start + i * step)
		1:   # géométrique
			var start := randi_range(1, 3)
			var r := randi_range(2, 3)
			for i in 5: s.append(start * int(pow(r, i)))
		2:   # carrés
			var o := randi_range(1, 4)
			for i in 5: s.append((o + i) * (o + i))
		3:   # Fibonacci
			var x := randi_range(1, 3)
			var y := randi_range(x, x + 3)
			for i in 5:
				s.append(x)
				var z := x + y
				x = y
				y = z
		_:   # écarts croissants (+1, +2, +3...)
			var v := randi_range(1, 10)
			for i in 5:
				s.append(v)
				v += i + 1
	var shown := ", ".join(PackedStringArray([str(s[0]), str(s[1]), str(s[2]), str(s[3])]))
	_setup_choice("Suite logique : %s, ?" % shown, s[4])


func _setup_multiples() -> void:
	var k: int = [3, 4, 5, 6, 7][randi() % (3 if level < 3 else 5)]
	var n := _pad_count(6)
	_goal = n / 2
	var values: Array = []
	var used: Array[int] = []
	while values.size() < n:
		var good := values.size() < _goal
		var v := k * randi_range(2, 12) if good else randi_range(10, 90)
		if v in used or (not good and v % k == 0):
			continue
		used.append(v)
		values.append([str(v), 1 if good else 0])
	_spawn_pads(values)
	set_hint("Multiples : active TOUS les multiples de %d (%d)" % [k, _goal])


## Observation : tous les nombres sont identiques sauf un (deux chiffres permutés).
func _setup_odd_one() -> void:
	_goal = 1
	var digits := 4 if level < 4 else 5
	var base := ""
	while base.length() < digits:
		var d := str(randi_range(1, 9))
		if base.is_empty() or base[base.length() - 1] != d:
			base += d
	var i := randi_range(0, digits - 2)
	var odd := base.substr(0, i) + base[i + 1] + base[i] + base.substr(i + 2)
	var values: Array = [[odd, 1]]
	for j in _pad_count(5) - 1:
		values.append([base, 0])
	_spawn_pads(values)
	set_hint("L'intrus : un seul nombre est différent, trouve-le")


## Observation : le mot dont l'ENCRE est de la couleur demandée (le mot lui-même ment).
func _setup_color_word() -> void:
	_goal = 1
	var names: Array = COLORS.keys()
	names.shuffle()
	var target: String = names[0]
	var values: Array = []
	# la bonne dalle : un AUTRE mot, écrit avec l'encre cible
	values.append([names[1], 1, COLORS[target]])
	# piège : le mot cible écrit dans une autre couleur
	values.append([target, 0, COLORS[names[2]]])
	var k := 2
	while values.size() < _pad_count(5):
		var word: String = names[(k + 1) % names.size()]
		var ink: String = names[(k + 2) % names.size()]
		k += 1
		if ink == target or word == ink:
			continue
		values.append([word, 0, COLORS[ink]])
	_spawn_pads(values)
	set_hint("Couleurs : marche sur le mot ÉCRIT EN %s" % target)


## Mémoire : une suite de couleurs affichée 5 s, à refaire dans l'ordre sur les dalles.
func _setup_color_memory() -> void:
	_goal = clampi(3 + level / 3, 3, 5)
	var names: Array = COLORS.keys()
	names.shuffle()
	var values: Array = []
	for i in _goal:
		# texte " " : dalle sans chiffre, seule la couleur compte
		values.append([" ", i, COLORS[names[i]], COLORS[names[i]]])
	_spawn_pads(values)
	_memory_text = " → ".join(PackedStringArray(names.slice(0, _goal)))
	set_hint("MÉMORISE (5 s) : " + _memory_text)


## Mémoire : quelques mots affichés 5 s, à retrouver parmi des leurres.
func _setup_word_memory() -> void:
	_goal = clampi(3 + level / 4, 3, 4)
	var words: Array = WORDS.duplicate()
	words.shuffle()
	var values: Array = []
	for i in _goal + _pad_count(3):
		values.append([words[i], 1 if i < _goal else 0])
	_spawn_pads(values)
	_memory_text = " · ".join(PackedStringArray(words.slice(0, _goal)))
	set_hint("MÉMORISE (5 s) : " + _memory_text)


# ------------------------------------------------------------------ Réponses

func _on_button_stepped(b: PuzzleButton) -> void:
	if b.activated or _finished:
		return
	var ordered := kind == Kind.ORDER or kind == Kind.COLOR_MEMORY
	var correct := (b.order == _next) if ordered else b.order == 1
	if correct:
		b.set_activated(true)
		_next += 1
		AudioManager.play("badge")
		if _next >= _goal:
			open_exit()
			set_hint("Bravo ! La sortie est ouverte")
		return
	_wrong(b, ordered)


func _wrong(b: PuzzleButton, reset: bool) -> void:
	b.flash_wrong()
	Fx.floating_text(self, b.global_position + Vector3.UP, "X", C.NEON_RED)
	GameState.add_time(-WRONG_PENALTY)
	if reset:
		_next = 0
		for other in _buttons:
			other.set_activated(false)
	# Mémoire : une erreur réaffiche brièvement la consigne (aide, mais coûte du temps)
	if _memory_hidden and _memory_text != "":
		set_hint("RAPPEL : " + _memory_text)
		get_tree().create_timer(2.0, false).timeout.connect(_hide_memory)
