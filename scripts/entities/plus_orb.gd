class_name PlusOrb
extends Area3D
## Orbe "+" des 5 dernières secondes : +5 s, mais les secondes restantes
## ne seront PAS converties en points à la fin de cette salle (taxe).

const C = preload("res://scripts/core/game_config.gd")

var _model: Node3D


func _ready() -> void:
	add_to_group("plus_orb")
	collision_layer = C.L_PICKUP
	collision_mask = C.L_PLAYER
	monitorable = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.7
	cs.shape = sph
	cs.position.y = C.BEAM_HEIGHT
	add_child(cs)

	_model = AssetLib.model("plus_orb", AssetLib.sphere(0.4, 12), C.NEON_GREEN, 4.0)
	_model.position.y = C.BEAM_HEIGHT
	add_child(_model)
	var plus := Label3D.new()
	plus.text = "+"
	plus.font_size = 140
	plus.pixel_size = 0.008
	plus.modulate = Color.WHITE
	plus.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	plus.no_depth_test = true
	plus.shaded = false
	plus.position.y = C.BEAM_HEIGHT
	add_child(plus)
	body_entered.connect(_on_body_entered)


func _process(_delta: float) -> void:
	_model.scale = Vector3.ONE * (1.0 + 0.2 * sin(Time.get_ticks_msec() * 0.01))


func _on_body_entered(body: Node) -> void:
	if body is Player and GameState.room_timer_active:
		GameState.take_plus_orb()
		Fx.burst(get_parent(), global_position + Vector3.UP, C.NEON_GREEN, 16)
		queue_free()
