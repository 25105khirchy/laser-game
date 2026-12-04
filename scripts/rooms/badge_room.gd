class_name BadgeRoom
extends RoomBase
## 4. Salle des badges : "station de repos" à difficulté FIXE (n'utilise pas `level`).
## Un badge apparaît soudainement, reste 2.5 s ; il faut en toucher BADGE_HITS_TO_OPEN.
## Les règles de points de temps habituelles s'appliquent (temps fixe BADGE_ROOM_TIME).

const ARENA := Vector2i(7, 5)

var _hits := 0
var _gap_t := 1.0
var _current: BadgeTarget
var _counter: Label3D


func _build() -> void:
	grid = MazeGrid.new(ARENA.x, ARENA.y)
	grid.generate_arena(0.0)
	_build_static_maze("boundary")
	_counter = Label3D.new()
	_counter.font_size = 96
	_counter.pixel_size = 0.012
	_counter.modulate = C.NEON_GOLD
	_counter.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_counter.shaded = false
	add_child(_counter)
	_counter.position = grid.cell_to_world(grid.exit()) + Vector3(0, 4.0, 0)
	_update_counter()


func _process(delta: float) -> void:
	super(delta)
	if _finished or _hits >= C.BADGE_HITS_TO_OPEN:
		return
	if _current == null:
		_gap_t -= delta
		if _gap_t <= 0.0:
			_spawn_badge()


func _spawn_badge() -> void:
	var pc := grid.world_to_cell(player.global_position)
	var cell := grid.random_open_cell([pc, grid.exit()], 3)
	_current = BadgeTarget.new()
	add_child(_current)
	_current.position = grid.cell_to_world(cell)
	_current.hit.connect(_on_badge_hit)
	_current.expired.connect(_on_badge_gone)


func _on_badge_hit(_b: BadgeTarget) -> void:
	_hits += 1
	_update_counter()
	_on_badge_gone(_b)
	if _hits >= C.BADGE_HITS_TO_OPEN:
		open_exit()


func _on_badge_gone(_b: BadgeTarget) -> void:
	_current = null
	_gap_t = C.BADGE_GAP


func _update_counter() -> void:
	_counter.text = "%d / %d" % [_hits, C.BADGE_HITS_TO_OPEN]
