class_name BadgeTarget
extends StaticBody3D
## Badge/cible 3D : apparaît soudainement, reste 2.5 s, doit être touché au laser.

signal hit(badge: BadgeTarget)
signal expired(badge: BadgeTarget)

const C = preload("res://scripts/core/game_config.gd")

var life := C.BADGE_LIFETIME
var _model: Node3D
var _timer_ring: MeshInstance3D
var _done := false


func _ready() -> void:
	add_to_group("badge")
	collision_layer = C.L_BADGE
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.7
	cs.shape = sph
	cs.position.y = C.BEAM_HEIGHT
	add_child(cs)

	_model = AssetLib.model("badge", AssetLib.cylinder(0.6, 0.12, 16), C.NEON_GOLD, 3.0)
	_model.position.y = C.BEAM_HEIGHT
	if _model is MeshInstance3D:
		_model.rotation.x = PI / 2.0   # disque face caméra
	add_child(_model)

	_timer_ring = MeshInstance3D.new()
	_timer_ring.mesh = AssetLib.cylinder(0.8, 0.02, 20)
	_timer_ring.material_override = AssetLib.neon_material(C.NEON_CYAN, 2.0, true)
	_timer_ring.position.y = 0.03
	add_child(_timer_ring)

	scale = Vector3.ONE * 0.01
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK)


func _process(delta: float) -> void:
	if _done:
		return
	life -= delta
	var r := clampf(life / C.BADGE_LIFETIME, 0.0, 1.0)
	_timer_ring.scale = Vector3(r, 1, r)
	_model.rotate_y(delta * 4.0)
	if life <= 0.0:
		_done = true
		expired.emit(self)
		queue_free()


func apply_beam(_amount: float) -> void:
	if _done:
		return
	_done = true
	Fx.burst(get_parent(), global_position + Vector3.UP, C.NEON_GOLD, 16)
	AudioManager.play("badge")
	hit.emit(self)
	queue_free()
