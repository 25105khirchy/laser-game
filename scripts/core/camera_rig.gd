class_name CameraRig
extends Node3D
## Caméra 2.5D qui suit le joueur. Profils : "default" (inclinée ~55°) et
## "top" (quasi verticale pour lire les changements du labyrinthe mouvant).

const PROFILES := {
	"default": {"offset": Vector3(0, 15.0, 6.0), "fov": 50.0},
	"top": {"offset": Vector3(0, 20.0, 2.5), "fov": 55.0},
	"crossroads": {"offset": Vector3(0, 12.5, 8.0), "fov": 56.0},   # cadrage fixe : 3 portes visibles
}

var target: Node3D
var focus = null   # Vector3 : point fixe à cadrer (carrefour) ; null = suivre la cible
var camera: Camera3D
var _offset: Vector3 = PROFILES["default"].offset
var _shake := 0.0


func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 50.0
	camera.far = 120.0
	add_child(camera)
	camera.current = true


func set_profile(profile_name: String) -> void:
	var p: Dictionary = PROFILES.get(profile_name, PROFILES["default"])
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "_offset", p.offset, 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(camera, "fov", p.fov, 0.6)


func shake(amount := 0.3) -> void:
	_shake = maxf(_shake, amount)


func snap() -> void:
	if focus != null:
		global_position = focus
	elif target:
		global_position = target.global_position


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var goal: Vector3 = focus if focus != null else target.global_position
	global_position = global_position.lerp(goal, 1.0 - exp(-8.0 * delta))
	var jitter := Vector3.ZERO
	if _shake > 0.0:
		_shake = maxf(_shake - delta, 0.0)
		jitter = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * _shake
	camera.position = _offset + jitter
	camera.look_at(global_position + jitter, Vector3.UP)
