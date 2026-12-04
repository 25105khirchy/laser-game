class_name ShiftTile
extends StaticBody3D
## Tuile du labyrinthe mouvant : peut monter/descendre en douceur.
## Même API que DestructibleWall (apply_beam / explode / is_breakable) pour que
## laser et bombe fonctionnent sans cas particulier.

signal destroyed(cell: Vector2i)

const C = preload("res://scripts/core/game_config.gd")
const MOVE_TIME := 0.35

var cell := Vector2i.ZERO
var raised := false
var breakable := false
var progress := 0.0

var _shape: CollisionShape3D
var _solid_model: Node3D
var _break_model: Node3D
var _warn: MeshInstance3D
var _tween: Tween


func _ready() -> void:
	collision_mask = 0
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(C.TILE * 0.98, C.WALL_HEIGHT, C.TILE * 0.98)
	_shape.shape = box
	_shape.position.y = C.WALL_HEIGHT * 0.5
	add_child(_shape)
	var size := Vector3(C.TILE * 0.96, C.WALL_HEIGHT, C.TILE * 0.96)
	_solid_model = AssetLib.model("wall_shift", AssetLib.box(size), C.NEON_VIOLET, 0.9)
	_break_model = AssetLib.model("wall_breakable", AssetLib.box(size), C.NEON_GOLD, 0.8)
	for m in [_solid_model, _break_model]:
		m.position.y = C.WALL_HEIGHT * 0.5
		add_child(m)
	_warn = MeshInstance3D.new()   # pré-annonce : marque au sol avant qu'un mur monte
	_warn.mesh = AssetLib.box(Vector3(C.TILE * 0.9, 0.04, C.TILE * 0.9))
	_warn.material_override = AssetLib.neon_material(C.NEON_RED, 2.0, true)
	_warn.position.y = 0.03
	_warn.visible = false
	add_child(_warn)


## Applique un état instantanément (construction initiale).
func set_state(is_raised: bool, is_breakable: bool) -> void:
	raised = is_raised
	breakable = is_breakable
	progress = 0.0
	_apply_flags()
	_set_height(0.0 if is_raised else -C.WALL_HEIGHT - 0.1)


## Transition animée vers le nouvel état.
func animate_to(is_raised: bool, is_breakable: bool) -> void:
	_warn.visible = false
	if is_raised == raised and is_breakable == breakable:
		return
	var was_raised := raised
	raised = is_raised
	breakable = is_breakable
	progress = 0.0
	_apply_flags()
	if was_raised and is_raised:
		return   # seul le type a changé
	if _tween:
		_tween.kill()
	var target := 0.0 if is_raised else -C.WALL_HEIGHT - 0.1
	_tween = create_tween()
	_tween.tween_method(_set_height, _solid_model.position.y - C.WALL_HEIGHT * 0.5, target, MOVE_TIME).set_trans(Tween.TRANS_QUAD)


func telegraph(on: bool) -> void:
	_warn.visible = on and not raised


func _apply_flags() -> void:
	# Collision active dès qu'un mur monte (la case est garantie libre : cases protégées)
	_shape.disabled = not raised
	collision_layer = (C.L_BREAKABLE if breakable else C.L_WORLD) if raised else 0
	_solid_model.visible = not breakable
	_break_model.visible = breakable
	if raised and not breakable:
		add_to_group("solid_wall")
	elif is_in_group("solid_wall"):
		remove_from_group("solid_wall")


func _set_height(y: float) -> void:
	_solid_model.position.y = C.WALL_HEIGHT * 0.5 + y
	_break_model.position.y = C.WALL_HEIGHT * 0.5 + y


func is_breakable() -> bool:
	return raised and breakable


func apply_beam(amount: float) -> void:
	if not is_breakable():
		return
	progress += amount
	if progress >= C.WALL_BEAM_TIME:
		explode()


func explode() -> void:
	if not is_breakable():
		return
	Fx.burst(get_parent(), global_position + Vector3.UP, C.NEON_GOLD, 20)
	raised = false
	breakable = false
	_apply_flags()
	_set_height(-C.WALL_HEIGHT - 0.1)
	destroyed.emit(cell)
