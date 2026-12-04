class_name ShiftingMazeRoom
extends RoomBase
## 3. Labyrinthe mouvant (vue de dessus) : murs et couloirs changent toutes les 7 s.
##
## Garantie de chemin : chaque nouvelle disposition est un labyrinthe parfait
## (toutes les cellules connectées) auquel on ne fait qu'ajouter des ouvertures
## (tressage + cases protégées). Le chemin vers la sortie peut s'allonger ou
## raccourcir mais n'est jamais fermé ; un BFS le vérifie quand même.
##
## Cases protégées (jamais recouvertes par un mur qui monte) :
## joueur (toutes les tuiles touchées par son corps), ennemis, BOMBES, orbe "+",
## entrée et sortie. Elles sont recalculées au moment exact du changement.
##
## Synchronisation bombe (mèche 3 s) / changement (7 s) :
##  1. la case de chaque bombe active est protégée -> la bombe ne finit jamais dans un mur ;
##  2. si une bombe doit exploser dans ±SHIFT_BOMB_GUARD s du changement, celui-ci est
##     différé jusqu'à l'explosion -> la zone d'explosion n'est jamais calculée sur une
##     disposition en cours de transition ;
##  3. la bombe attend des frames physiques avant de lire ses chevauchements, et ne
##     détruit que les tuiles encore levées ; les tuiles détruites sont remises à OPEN
##     dans la grille (donc les ennemis recalculent leur chemin).
## Ennemis faibles : ralentissent le joueur et demandent du temps pour être abattus.

signal shift_countdown(seconds: float)

const BRAID := 0.15
const BREAKABLE_RATIO := 0.08

var _tiles := {}      # Vector2i -> ShiftTile
var _shift_t := C.SHIFT_INTERVAL
var _next_grid: MazeGrid = null
var _telegraphed := false
var _deferred := false
var shift_count := 0


func _build() -> void:
	var size := C.maze_cells(level)
	grid = MazeGrid.new(size.x, size.y)
	grid.generate_maze(BRAID, BREAKABLE_RATIO, [grid.entrance(), grid.exit()])
	MazeBuilder.build_floor(self, grid)

	var border: Array[Vector2i] = []
	for y in grid.h:
		for x in grid.w:
			var c := Vector2i(x, y)
			if grid.is_border(c):
				border.append(c)
				continue
			var tile := ShiftTile.new()
			tile.cell = c
			add_child(tile)
			tile.position = grid.cell_to_world(c)
			var v := grid.get_at(c)
			tile.set_state(v != MazeGrid.OPEN, v == MazeGrid.BREAKABLE)
			tile.destroyed.connect(_on_tile_destroyed)
			_tiles[c] = tile
	# Pas de néon sur la bordure : les cases voisines changent toutes les 7 s
	MazeBuilder.build_wall_batch(self, grid, border, "solid_wall", C.WALL_HEIGHT, false)
	_add_exit_door(grid.exit(), false)   # sortie ouverte : il suffit de l'atteindre


func camera_profile() -> String:
	return "top"


func _on_started() -> void:
	for i in C.weak_enemy_count(level):
		var cell := grid.random_open_cell([grid.entrance(), grid.exit()], 6)
		spawn_enemy("weak", cell)


func _process(delta: float) -> void:
	super(delta)
	if _finished or not GameState.running:
		return
	if _deferred:
		if not _bomb_conflict():
			_commit_shift()
		return
	_shift_t -= delta
	shift_countdown.emit(maxf(_shift_t, 0.0))
	if not _telegraphed and _shift_t <= C.SHIFT_TELEGRAPH:
		_prepare_next()
	if _shift_t <= 0.0:
		if _bomb_conflict():
			_deferred = true
		else:
			_commit_shift()


## Une bombe explose-t-elle (ou est-elle en train d'exploser) dans la fenêtre critique ?
func _bomb_conflict() -> bool:
	for b in bombs:
		if is_instance_valid(b) and b.time_left() <= C.SHIFT_BOMB_GUARD:
			return true
	return false


func _protected_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = [grid.entrance(), grid.exit()]
	out.append_array(grid.cells_covered(player.global_position, Player.RADIUS + 0.2))
	for e in enemies:
		if is_instance_valid(e):
			out.append_array(grid.cells_covered(e.global_position, 0.5))
	for b in bombs:
		if is_instance_valid(b):
			out.append(b.cell)
	for orb in get_tree().get_nodes_in_group("plus_orb"):
		out.append(grid.world_to_cell((orb as Node3D).global_position))
	return out


## 1 s avant : calcule la prochaine disposition et marque au sol les murs qui vont monter.
func _prepare_next() -> void:
	_telegraphed = true
	var protected := _protected_cells()
	for attempt in 5:
		_next_grid = MazeGrid.new(grid.cells_w, grid.cells_h)
		_next_grid.generate_maze(BRAID, BREAKABLE_RATIO, protected)
		if _next_grid.has_path(grid.entrance(), grid.exit()):
			break
	for c in _tiles:
		var tile: ShiftTile = _tiles[c]
		tile.telegraph(_next_grid.get_at(c) != MazeGrid.OPEN)


func _commit_shift() -> void:
	_deferred = false
	_telegraphed = false
	_shift_t = C.SHIFT_INTERVAL
	if _next_grid == null:
		_prepare_next()
	# Re-protection au moment exact du changement (le joueur a pu bouger pendant l'annonce)
	for p in _protected_cells():
		if _next_grid.in_bounds(p) and not _next_grid.is_border(p):
			_next_grid.set_at(p, MazeGrid.OPEN)
	grid.data = _next_grid.data.duplicate()   # même objet grille : les ennemis le partagent
	_next_grid = null
	for c in _tiles:
		var v := grid.get_at(c)
		(_tiles[c] as ShiftTile).animate_to(v != MazeGrid.OPEN, v == MazeGrid.BREAKABLE)
	shift_count += 1
	var pc := grid.world_to_cell(player.global_position)
	if not grid.has_path(pc, grid.exit()):
		push_warning("Labyrinthe mouvant : chemin introuvable (ne devrait jamais arriver)")


func _on_tile_destroyed(cell: Vector2i) -> void:
	grid.set_at(cell, MazeGrid.OPEN)
