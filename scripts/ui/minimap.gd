class_name Minimap
extends Control
## Plan de la salle (exigé par le défi pour une version 3D : "3D avec un plan").
## Lit directement la MazeGrid : suit donc en temps réel le labyrinthe mouvant
## et les murs détruits. Rafraîchi à 10 Hz (coût négligeable).

const C = preload("res://scripts/core/game_config.gd")
const REFRESH := 0.1

var source: Node3D = null    # RoomBase ou Crossroads (doit exposer grid + player)
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(220, 170)


func set_source(room: Node3D) -> void:
	source = room
	queue_redraw()


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = REFRESH
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(C.COLOR_BG, 0.94))
	draw_rect(Rect2(Vector2.ZERO, size), Color(C.NEON_GREEN, 0.5), false, 2.0)
	if source == null or not is_instance_valid(source):
		return
	var grid: MazeGrid = source.get("grid")
	if grid == null:
		return
	var cell := minf((size.x - 8.0) / grid.w, (size.y - 8.0) / grid.h)
	var origin := (size - Vector2(grid.w, grid.h) * cell) * 0.5
	for y in grid.h:
		for x in grid.w:
			var v := grid.get_at(Vector2i(x, y))
			if v == MazeGrid.OPEN:
				continue
			var col := Color(C.WALL_COLOR, 0.9) if v == MazeGrid.SOLID else Color(C.NEON_GOLD, 0.8)
			draw_rect(Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell)), col)

	var exit_door: Node3D = source.get("exit_door")
	if exit_door and is_instance_valid(exit_door):
		var locked: bool = exit_door.get("locked")
		_dot(origin, cell, grid, exit_door.global_position, C.NEON_RED if locked else C.NEON_GREEN, 0.5)
	for e in get_tree().get_nodes_in_group("enemy"):
		_dot(origin, cell, grid, (e as Node3D).global_position, C.NEON_RED, 0.3)
	for b in get_tree().get_nodes_in_group("bomb"):
		_dot(origin, cell, grid, (b as Node3D).global_position, C.NEON_GOLD, 0.3)
	var player: Node3D = source.get("player")
	if player:
		_dot(origin, cell, grid, player.global_position, Color.WHITE, 0.45)


func _dot(origin: Vector2, cell: float, grid: MazeGrid, world: Vector3, color: Color, r: float) -> void:
	var local := (world - grid.origin) / C.TILE
	draw_circle(origin + (Vector2(local.x, local.z) + Vector2(0.5, 0.5)) * cell, maxf(cell * r, 2.0), color)
