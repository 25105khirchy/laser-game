class_name Projectile
extends Area3D
## Tir des bots : lent (esquivable), détruit par les murs, 1 PV de dégâts.

const C = preload("res://scripts/core/game_config.gd")
const LIFETIME := 3.0

var direction := Vector3.FORWARD
var _life := LIFETIME
var _done := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = C.L_WORLD | C.L_BREAKABLE | C.L_PLAYER
	monitorable = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.2
	cs.shape = sph
	add_child(cs)
	add_child(AssetLib.model("projectile", AssetLib.sphere(0.18, 8), Color("ff8a1f"), 4.0))
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	global_position += direction * C.PROJECTILE_SPEED * delta
	_life -= delta
	if _life <= 0.0 or not GameState.running:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if _done:
		return
	_done = true
	if body is Player:
		GameState.damage(1)
	Fx.burst(get_parent(), global_position, Color("ff8a1f"), 8)
	queue_free()
