class_name RoomBase
extends Node3D
## Base commune des 4 types de salles : grille, minuteur, porte de sortie,
## orbe "+" des 5 dernières secondes, bombes, ennemis.
## Les sous-classes surchargent _build() et éventuellement _on_started().

signal completed(room: RoomBase)
signal hint_changed(text: String)   # consigne affichée par le HUD (énigmes)

const C = preload("res://scripts/core/game_config.gd")

var room_type := 0
var level := 1
var player: Player
var grid: MazeGrid
var exit_door: Door
var bombs: Array[Bomb] = []
var enemies: Array[Enemy] = []
var breakables := {}     # Vector2i -> DestructibleWall
var hint := ""
var _plus_spawned := false
var _finished := false


func setup(p_type: int, p_level: int, p_player: Player) -> RoomBase:
	room_type = p_type
	level = p_level
	player = p_player
	return self


## À appeler après add_child().
func start() -> void:
	_build()
	if exit_door == null:
		_add_exit_door(grid.exit(), true)
	player.room = self
	player.place_at(grid.cell_to_world(grid.entrance()))
	player.facing = Vector3.FORWARD
	player.active = true
	GameState.begin_room(room_type)
	GameState.warp_requested.connect(_on_warp_requested)
	_on_started()


# ------------------------------------------------------------------ Téléportation

## Capacité TÉLÉPORT : saut jusqu'à TELEPORT_TILES tuiles devant le joueur (direction
## cardinale la plus proche du regard), murs traversés. Vise la case libre la plus
## lointaine ; aucune case libre -> la capacité n'est pas consommée.
func blink_target(facing: Vector3) -> Vector2i:
	var d := Vector2i(signi(roundi(facing.x)), 0) if absf(facing.x) >= absf(facing.z) \
		else Vector2i(0, signi(roundi(facing.z)))
	if d == Vector2i.ZERO:
		d = Vector2i(0, -1)
	var pc := grid.world_to_cell(player.global_position)
	for k in range(C.TELEPORT_TILES, 0, -1):
		var c := pc + d * k
		if grid.is_open(c) and not _bomb_at(c):
			return c
	return Vector2i(-1, -1)


func use_teleport() -> bool:
	if _finished or not GameState.power_ready(C.Power.TELEPORT):
		return false
	var target := blink_target(player.facing)
	if target.x < 0:
		Fx.floating_text(self, player.global_position + Vector3.UP * 2.0, "BLOQUÉ", C.NEON_RED)
		return false
	GameState.use_power(C.Power.TELEPORT)
	teleport_player(target)
	return true


func _bomb_at(cell: Vector2i) -> bool:
	for b in bombs:
		if b.cell == cell:
			return true
	return false


## Combo WARP : le joueur réapparaît à 2 cases de la sortie.
func _on_warp_requested() -> void:
	if _finished:
		return
	var path := grid.find_path(grid.exit(), grid.world_to_cell(player.global_position))
	if path.size() >= 3:
		teleport_player(path[2])


func teleport_player(cell: Vector2i) -> void:
	Fx.burst(self, player.global_position + Vector3.UP, C.NEON_CYAN, 18)
	player.place_at(grid.cell_to_world(cell))
	Fx.burst(self, player.global_position + Vector3.UP, C.NEON_CYAN, 18)
	AudioManager.play("teleport")


func set_hint(text: String) -> void:
	hint = text
	hint_changed.emit(text)


func _build() -> void:
	push_error("RoomBase._build() doit être surchargé")


func _on_started() -> void:
	pass


## "default" = 2.5D incliné, "top" = vue de dessus (labyrinthe mouvant).
func camera_profile() -> String:
	return "default"


func _process(_delta: float) -> void:
	if _finished or not GameState.room_timer_active:
		return
	if not _plus_spawned and GameState.room_time_left <= C.PLUS_ORB_THRESHOLD:
		_plus_spawned = true
		_spawn_plus_orb()


# ------------------------------------------------------------------ Construction

func _build_static_maze(border_group := "solid_wall") -> void:
	breakables = MazeBuilder.build_static(self, grid, border_group)
	for c in breakables:
		var wall: DestructibleWall = breakables[c]
		wall.destroyed.connect(_on_breakable_destroyed)


func _on_breakable_destroyed(cell: Vector2i) -> void:
	grid.set_at(cell, MazeGrid.OPEN)
	breakables.erase(cell)


func _add_exit_door(cell: Vector2i, locked: bool) -> void:
	exit_door = Door.new().setup(-1, C.DoorSymbol.NONE, locked)
	add_child(exit_door)
	exit_door.position = grid.cell_to_world(cell)
	exit_door.entered.connect(_on_exit_entered)


func open_exit() -> void:
	if exit_door and exit_door.locked:
		exit_door.set_locked(false)
		Fx.floating_text(self, exit_door.global_position, "OPEN", C.NEON_GREEN)


func _on_exit_entered(_door: Door) -> void:
	if _finished:
		return
	_finished = true
	player.active = false
	completed.emit(self)


# ------------------------------------------------------------------ Orbe "+"

func _spawn_plus_orb() -> void:
	var pc := grid.world_to_cell(player.global_position)
	# Atteignable : sur le chemin vers la sortie si possible, à 2-4 cases du joueur
	var path := grid.find_path(pc, grid.exit())
	var cell := pc
	if path.size() > 2:
		cell = path[mini(3, path.size() - 2)]
	else:
		var near: Array[Vector2i] = []
		for d in MazeGrid.DIRS:
			if grid.is_open(pc + d * 2) and grid.is_open(pc + d):
				near.append(pc + d * 2)
		if not near.is_empty():
			cell = near[randi() % near.size()]
	var orb := PlusOrb.new()
	add_child(orb)
	orb.position = grid.cell_to_world(cell)


# ------------------------------------------------------------------ Bombes

func can_place_bomb(cell: Vector2i) -> bool:
	if not grid.is_open(cell):
		return false
	for b in bombs:
		if b.cell == cell:
			return false
	return true


## Pose une bombe au centre de la tuile du joueur (alignement grille).
func place_bomb(world_pos: Vector3) -> bool:
	var cell := grid.world_to_cell(world_pos)
	if not can_place_bomb(cell):
		return false
	var bomb := Bomb.new()
	bomb.cell = cell
	add_child(bomb)
	bomb.position = grid.cell_to_world(cell)
	bombs.append(bomb)
	bomb.exploded.connect(_on_bomb_exploded)
	return true


func _on_bomb_exploded(bomb: Bomb) -> void:
	bombs.erase(bomb)


# ------------------------------------------------------------------ Ennemis

func spawn_enemy(kind: String, cell: Vector2i) -> Enemy:
	var e := Enemy.make(kind, level)
	e.room = self
	add_child(e)
	e.position = grid.cell_to_world(cell)
	enemies.append(e)
	e.died.connect(_on_enemy_died)
	return e


func _on_enemy_died(e: Enemy) -> void:
	enemies.erase(e)
