extends Node
## Fusionne les entrées tactiles (joystick virtuel + boutons) et clavier/manette (tests PC).
## Autoload "PlayerInput".

signal bomb_pressed
signal ability_pressed
signal power_pressed(power: int)   # GameConfig.Power

var touch_move := Vector2.ZERO     # écrit par VirtualJoystick
var touch_fire := false            # écrit par le bouton FEU


func _ready() -> void:
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("move_up", [KEY_W, KEY_UP])
	_add_action("move_down", [KEY_S, KEY_DOWN])
	_add_action("fire", [KEY_SPACE, KEY_J])
	_add_action("bomb", [KEY_E, KEY_K])
	_add_action("ability", [KEY_Q, KEY_L])
	_add_action("power_teleport", [KEY_1, KEY_U])
	_add_action("power_weapon", [KEY_2, KEY_I])
	_add_action("power_gear", [KEY_3, KEY_O])


func _add_action(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


## Critère de classement "nombre de clics" : chaque toucher d'écran ou touche pressée
## pendant une partie (_input passe avant l'UI, donc rien n'est manqué).
func _input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and event.pressed) \
			or (event is InputEventKey and event.pressed and not event.echo):
		GameState.register_click()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("bomb"):
		bomb_pressed.emit()
	elif event.is_action_pressed("ability"):
		ability_pressed.emit()
	elif event.is_action_pressed("power_teleport"):
		power_pressed.emit(GameConfig.Power.TELEPORT)
	elif event.is_action_pressed("power_weapon"):
		power_pressed.emit(GameConfig.Power.WEAPON)
	elif event.is_action_pressed("power_gear"):
		power_pressed.emit(GameConfig.Power.GEAR)


func get_move() -> Vector2:
	if touch_move.length_squared() > 0.0:
		return touch_move.limit_length(1.0)
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


func is_fire_held() -> bool:
	return touch_fire or Input.is_action_pressed("fire")


func press_bomb() -> void:
	bomb_pressed.emit()


func press_ability() -> void:
	ability_pressed.emit()


func press_power(power: int) -> void:
	power_pressed.emit(power)


func reset() -> void:
	touch_move = Vector2.ZERO
	touch_fire = false
