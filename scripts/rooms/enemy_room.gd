class_name EnemyRoom
extends RoomBase
## 2. Salle des ennemis : arène, tous les ennemis doivent être vaincus pour ouvrir
## la sortie. Plus c'est rapide, plus il reste de secondes => plus de points.

var _to_spawn := 0
var _spawn_t := 0.0
var _shooters_left := 0   # bots tireurs (à partir du niveau 2)


func _build() -> void:
	var size := C.maze_cells(level)
	grid = MazeGrid.new(size.x, size.y)
	grid.generate_arena(0.3)
	_build_static_maze("boundary")   # bordure neutre : pas de pénalité au tir
	_to_spawn = C.enemy_count(level)
	_shooters_left = mini(C.shooter_count(level), _to_spawn)


func _process(delta: float) -> void:
	super(delta)
	if _finished:
		return
	if _to_spawn > 0:
		_spawn_t -= delta
		if _spawn_t <= 0.0:
			_spawn_t = 0.35
			_to_spawn -= 1
			var cell := grid.random_open_cell([grid.entrance(), grid.world_to_cell(player.global_position)], 6)
			if _shooters_left > 0:
				_shooters_left -= 1
				spawn_enemy("shooter", cell)
			else:
				spawn_enemy("normal", cell)
	elif enemies.is_empty() and exit_door.locked:
		open_exit()
