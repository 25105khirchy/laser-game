class_name VirtualJoystick
extends Control
## Joystick virtuel dynamique : il apparaît là où le pouce touche (moitié gauche),
## multi-touch (suivi par index de doigt), zone morte, sortie normalisée -> PlayerInput.

@export var radius := 110.0
@export var dead_zone := 0.12

var value := Vector2.ZERO
var _touch := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _rest := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_LEFT_WIDE)
	anchor_right = 0.45
	resized.connect(_on_resized)
	_on_resized()


func _on_resized() -> void:
	_rest = Vector2(radius + 70.0, size.y - radius - 60.0)
	if _touch == -1:
		_origin = _rest
		_knob = _rest
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var local: Vector2 = event.position - global_position
		if event.pressed and _touch == -1 and Rect2(Vector2.ZERO, size).has_point(local):
			_touch = event.index
			_origin = local
			_update(local)
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _touch:
			_release()
	elif event is InputEventScreenDrag and event.index == _touch:
		_update(event.position - global_position)
		get_viewport().set_input_as_handled()


func _update(local: Vector2) -> void:
	var d := local - _origin
	if d.length() > radius:
		d = d.normalized() * radius
	_knob = _origin + d
	var v := d / radius
	value = Vector2.ZERO if v.length() < dead_zone else v
	PlayerInput.touch_move = value
	queue_redraw()


func _release() -> void:
	_touch = -1
	value = Vector2.ZERO
	PlayerInput.touch_move = Vector2.ZERO
	_origin = _rest
	_knob = _rest
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_release()


func _draw() -> void:
	var active := _touch != -1
	var a := 0.55 if active else 0.25
	draw_circle(_origin, radius, Color(GameConfig.NEON_GREEN, a * 0.25))
	draw_arc(_origin, radius, 0, TAU, 48, Color(GameConfig.NEON_GREEN, a), 3.0, true)
	draw_circle(_knob, radius * 0.42, Color(GameConfig.NEON_GREEN, a + 0.2))
