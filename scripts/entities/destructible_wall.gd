class_name DestructibleWall
extends StaticBody3D
## Mur cassable : 5 s de laser continu (progression qui retombe si on arrête)
## ou une bombe (explosion instantanée).

signal destroyed(cell: Vector2i)

const C = preload("res://scripts/core/game_config.gd")
const DECAY_DELAY := 0.5
const DECAY_RATE := 0.6

var cell := Vector2i.ZERO
var progress := 0.0
var _since_hit := 99.0
var _model: Node3D
var _bar: MeshInstance3D
var _dead := false


func _ready() -> void:
	add_to_group("breakable")
	collision_layer = C.L_BREAKABLE
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(C.TILE * 0.98, C.WALL_HEIGHT, C.TILE * 0.98)
	shape.shape = box
	shape.position.y = C.WALL_HEIGHT * 0.5
	add_child(shape)

	_model = AssetLib.model("wall_breakable", AssetLib.box(Vector3(C.TILE * 0.96, C.WALL_HEIGHT, C.TILE * 0.96)), C.NEON_GOLD, 0.8)
	_model.position.y = C.WALL_HEIGHT * 0.5
	add_child(_model)

	_bar = MeshInstance3D.new()
	_bar.mesh = AssetLib.box(Vector3(C.TILE * 0.9, 0.12, 0.12))
	_bar.material_override = AssetLib.neon_material(C.NEON_RED, 3.0, true)
	_bar.position = Vector3(0, C.WALL_HEIGHT + 0.3, 0)
	_bar.visible = false
	add_child(_bar)


func _process(delta: float) -> void:
	_since_hit += delta
	if progress > 0.0 and _since_hit > DECAY_DELAY:
		progress = maxf(progress - DECAY_RATE * delta, 0.0)
		_update_bar()


func is_breakable() -> bool:
	return not _dead


## Appelé chaque frame où le laser touche le mur. amount = delta × puissance.
func apply_beam(amount: float) -> void:
	if _dead:
		return
	_since_hit = 0.0
	progress += amount
	_model.position.x = randf_range(-0.03, 0.03)
	_update_bar()
	if progress >= C.WALL_BEAM_TIME:
		explode()


func _update_bar() -> void:
	var r := clampf(progress / C.WALL_BEAM_TIME, 0.0, 1.0)
	_bar.visible = r > 0.0
	_bar.scale.x = maxf(r, 0.01)


func explode() -> void:
	if _dead:
		return
	_dead = true
	Fx.burst(get_parent(), global_position + Vector3.UP, C.NEON_GOLD, 20)
	AudioManager.play("explosion", 0.15)
	destroyed.emit(cell)
	queue_free()
