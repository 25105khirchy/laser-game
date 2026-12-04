class_name TouchButton
extends Control
## Bouton tactile rond multi-touch (fonctionne en même temps que le joystick).
## Les Button de Godot ne gèrent qu'un "pointeur souris" émulé : on lit donc les
## InputEventScreenTouch directement et on suit l'index du doigt.

signal pressed
signal released

@export var label := "FIRE"
@export var color := GameConfig.NEON_RED
@export var radius := 70.0

var held := false
var counter_text := ""      # ex : nombre de bombes
var dimmed := false         # ex : aucune capacité stockée
var cooldown := 0.0         # 0..1 : part de recharge restante (anneau sombre)
var _touch := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(radius, radius) * 2.0
	size = custom_minimum_size


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var inside: bool = (event.position - (global_position + size * 0.5)).length() <= radius * 1.15
		if event.pressed and _touch == -1 and inside:
			_touch = event.index
			held = true
			pressed.emit()
			queue_redraw()
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _touch:
			_touch = -1
			held = false
			released.emit()
			queue_redraw()


func set_counter(text: String) -> void:
	counter_text = text
	queue_redraw()


func set_dimmed(v: bool) -> void:
	dimmed = v
	queue_redraw()


func set_cooldown(ratio: float) -> void:
	if absf(ratio - cooldown) > 0.004 or (ratio == 0.0) != (cooldown == 0.0):
		cooldown = ratio
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree() and held:
		_touch = -1
		held = false
		released.emit()


func _draw() -> void:
	var c := size * 0.5
	var a := 0.25 if dimmed else (0.85 if held else 0.5)
	draw_circle(c, radius, Color(color, a * 0.35))
	draw_arc(c, radius, 0, TAU, 48, Color(color, a + 0.15), 4.0, true)
	if cooldown > 0.0:   # recharge : secteur sombre qui se réduit dans le sens horaire
		draw_arc(c, radius * 0.5, -PI / 2, -PI / 2 + TAU * cooldown, 32, Color(0, 0, 0, 0.6), radius, false)
	var font := get_theme_default_font()
	var fs := int(radius * 0.38)
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
	draw_string(font, c + Vector2(-tw * 0.5, fs * 0.35), label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs, Color(1, 1, 1, a + 0.3))
	if counter_text != "":
		draw_circle(c + Vector2(radius * 0.7, -radius * 0.7), 20, GameConfig.COLOR_BG)
		draw_string(font, c + Vector2(radius * 0.7 - 8, -radius * 0.7 + 8), counter_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, GameConfig.NEON_GOLD)
