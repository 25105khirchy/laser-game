class_name MazeGrid
extends RefCounted
## Grille de labyrinthe "parfait" (recursive backtracker itératif) + tressage.
## Représentation : (2W+1) × (2H+1) tuiles. Cellules = coordonnées impaires,
## emplacements de murs entre deux cellules = une coordonnée paire, piliers = (pair, pair).
## Garantie : un labyrinthe parfait relie TOUTES les cellules ; on ne fait ensuite
## qu'OUVRIR des murs (tressage, cases protégées) -> un chemin vers la sortie existe toujours.
## Les murs cassables ne remplacent que des murs déjà présents -> connectivité intacte.

enum { OPEN = 0, SOLID = 1, BREAKABLE = 2 }

const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var cells_w: int
var cells_h: int
var w: int
var h: int
var data := PackedByteArray()
var rng := RandomNumberGenerator.new()
var origin := Vector3.ZERO   # position monde de la tuile (0,0)


func _init(cw: int, ch: int, seed_value: int = -1) -> void:
	cells_w = cw
	cells_h = ch
	w = cw * 2 + 1
	h = ch * 2 + 1
	data.resize(w * h)
	data.fill(SOLID)
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	origin = Vector3(-(w - 1) * GameConfig.TILE * 0.5, 0, -(h - 1) * GameConfig.TILE * 0.5)


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h


func is_border(c: Vector2i) -> bool:
	return c.x == 0 or c.y == 0 or c.x == w - 1 or c.y == h - 1


func get_at(c: Vector2i) -> int:
	return data[c.y * w + c.x] if in_bounds(c) else SOLID


func set_at(c: Vector2i, v: int) -> void:
	if in_bounds(c):
		data[c.y * w + c.x] = v


func is_open(c: Vector2i) -> bool:
	return get_at(c) == OPEN


func entrance() -> Vector2i:
	return Vector2i(1, h - 2)


func exit() -> Vector2i:
	return Vector2i(w - 2, 1)


## Labyrinthe complet. braid = proportion de murs internes ouverts (boucles),
## breakable = proportion des murs restants transformés en murs cassables.
func generate_maze(braid := 0.1, breakable := 0.12, protected: Array = []) -> void:
	data.fill(SOLID)
	var start := Vector2i(1 + 2 * rng.randi_range(0, cells_w - 1), 1 + 2 * rng.randi_range(0, cells_h - 1))
	var stack: Array[Vector2i] = [start]
	set_at(start, OPEN)
	while not stack.is_empty():
		var cur: Vector2i = stack.back()
		var options: Array[Vector2i] = []
		for d in DIRS:
			var n := cur + d * 2
			if n.x > 0 and n.y > 0 and n.x < w - 1 and n.y < h - 1 and get_at(n) == SOLID:
				options.append(d)
		if options.is_empty():
			stack.pop_back()
			continue
		var dir := options[rng.randi_range(0, options.size() - 1)]
		set_at(cur + dir, OPEN)
		set_at(cur + dir * 2, OPEN)
		stack.append(cur + dir * 2)

	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var c := Vector2i(x, y)
			if not _is_wall_slot(c) or get_at(c) != SOLID:
				continue
			var r := rng.randf()
			if r < braid:
				set_at(c, OPEN)
			elif r < braid + breakable:
				set_at(c, BREAKABLE)

	for p in protected:
		if in_bounds(p) and not is_border(p):
			set_at(p, OPEN)


## Arène ouverte : bordure + obstacles cassables sur des piliers (jamais bloquants).
func generate_arena(crate_ratio := 0.25) -> void:
	data.fill(OPEN)
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			if is_border(c):
				set_at(c, SOLID)
			elif x % 2 == 0 and y % 2 == 0 and rng.randf() < crate_ratio:
				set_at(c, BREAKABLE)


func _is_wall_slot(c: Vector2i) -> bool:
	return (c.x % 2) != (c.y % 2)


## BFS sur les cases ouvertes (murs cassables = bloquants). Renvoie [] si aucun chemin.
func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not is_open(from) or not is_open(to):
		return result
	var came := {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		if cur == to:
			break
		for d in DIRS:
			var n := cur + d
			if not came.has(n) and is_open(n):
				came[n] = cur
				queue.append(n)
	if not came.has(to):
		return result
	var c := to
	while c != from:
		result.push_front(c)
		c = came[c]
	return result


func has_path(from: Vector2i, to: Vector2i) -> bool:
	return from == to or not find_path(from, to).is_empty()


func cell_to_world(c: Vector2i) -> Vector3:
	return origin + Vector3(c.x * GameConfig.TILE, 0, c.y * GameConfig.TILE)


func world_to_cell(p: Vector3) -> Vector2i:
	var local := (p - origin) / GameConfig.TILE
	return Vector2i(roundi(local.x), roundi(local.z))


## Toutes les tuiles touchées par un cercle (ex : corps du joueur à cheval sur 2 cases).
func cells_covered(p: Vector3, radius: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for off in [Vector3(-radius, 0, -radius), Vector3(radius, 0, -radius), Vector3(-radius, 0, radius), Vector3(radius, 0, radius), Vector3.ZERO]:
		var c := world_to_cell(p + off)
		if not out.has(c):
			out.append(c)
	return out


func open_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in h:
		for x in w:
			if data[y * w + x] == OPEN:
				out.append(Vector2i(x, y))
	return out


## Case ouverte aléatoire, à distance minimale (en tuiles, Manhattan) des points donnés.
func random_open_cell(avoid: Array = [], min_dist := 3) -> Vector2i:
	var cells := open_cells()
	var good: Array[Vector2i] = []
	for c in cells:
		if c.x % 2 == 0 or c.y % 2 == 0:
			continue   # préférer le centre des cellules
		var ok := true
		for a in avoid:
			if absi(a.x - c.x) + absi(a.y - c.y) < min_dist:
				ok = false
				break
		if ok:
			good.append(c)
	if good.is_empty():
		good = cells
	return good[rng.randi_range(0, good.size() - 1)]


func duplicate_grid() -> MazeGrid:
	var g := MazeGrid.new(cells_w, cells_h, rng.randi())
	g.data = data.duplicate()
	return g
