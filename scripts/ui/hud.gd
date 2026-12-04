class_name Hud
extends CanvasLayer
## Interface en jeu : minuteur, PV, score, niveau, effets, compte à rebours du
## labyrinthe mouvant + commandes tactiles (joystick, FEU, BOMBE, ÉTOILE).

signal pause_requested

const C = preload("res://scripts/core/game_config.gd")
const ABILITY_LABELS := {
	C.Ability.NONE: "SPÉ",
	C.Ability.SPEED: "SPD",
	C.Ability.EXTRA_BOMB: "+B",
	C.Ability.HEAL: "+HP",
	C.Ability.POWER: "PWR",
}

var joystick: VirtualJoystick
var fire_btn: TouchButton
var bomb_btn: TouchButton
var star_btn: TouchButton
var power_btns := {}   # GameConfig.Power -> TouchButton (visible une fois débloqué)

var _timer_label: Label
var _score_label: Label
var _level_label: Label
var _hp_bar: ProgressBar
var _effects_label: Label
var _shift_label: Label
var _hint_label: Label
var _notify_label: Label
var _room_label: Label
var _notify_tween: Tween
var _gear_label: Label
var _last_tick := -1
var minimap: Minimap


func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- Barre du haut ---
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 24
	top.offset_right = -24
	top.offset_top = 14
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(left)
	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(260, 26)
	_hp_bar.max_value = C.PLAYER_MAX_HP
	_hp_bar.show_percentage = false
	_hp_bar.add_theme_stylebox_override("background", UiTheme._box(Color("1a0b10"), C.NEON_RED.darkened(0.5), 2, 8))
	var fill := UiTheme._box(C.NEON_RED, C.NEON_RED, 0, 8)
	fill.content_margin_top = 0
	fill.content_margin_bottom = 0
	_hp_bar.add_theme_stylebox_override("fill", fill)
	_hp_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(_hp_bar)
	_level_label = UiTheme.label("NIV 1", 22, C.NEON_CYAN)
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	left.add_child(_level_label)
	_gear_label = UiTheme.label("", 20, C.NEON_GREEN)   # arme spéciale + accessoires
	_gear_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	left.add_child(_gear_label)

	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(mid)
	_timer_label = UiTheme.label("40", 64, C.NEON_GREEN)
	mid.add_child(_timer_label)
	_effects_label = UiTheme.label("", 22, C.NEON_GOLD)
	mid.add_child(_effects_label)
	_shift_label = UiTheme.label("", 22, C.NEON_VIOLET)
	mid.add_child(_shift_label)
	# Consigne de l'énigme (question, suite à mémoriser...)
	_hint_label = UiTheme.label("", 26, C.NEON_GOLD)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.custom_minimum_size = Vector2(520, 0)
	_hint_label.add_theme_constant_override("outline_size", 8)
	_hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	mid.add_child(_hint_label)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(right)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	right.add_child(row)
	_score_label = UiTheme.label("0", 44, C.NEON_GOLD)
	row.add_child(_score_label)
	var pause := Button.new()
	pause.text = "II"
	pause.custom_minimum_size = Vector2(64, 64)
	pause.pressed.connect(func(): pause_requested.emit())
	row.add_child(pause)
	_room_label = UiTheme.label("", 20, C.NEON_CYAN)
	_room_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_room_label)
	minimap = Minimap.new()
	minimap.size_flags_horizontal = Control.SIZE_SHRINK_END
	right.add_child(minimap)

	_notify_label = UiTheme.label("", 52, C.NEON_GREEN)
	_notify_label.set_anchors_preset(Control.PRESET_CENTER)
	_notify_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notify_label.offset_top = -160
	_notify_label.modulate.a = 0.0
	root.add_child(_notify_label)

	# --- Commandes tactiles ---
	joystick = VirtualJoystick.new()
	root.add_child(joystick)

	fire_btn = _make_button(root, "FEU", C.NEON_RED, 95.0, Vector2(-150, -150))
	bomb_btn = _make_button(root, "BOMBE", C.NEON_GOLD, 60.0, Vector2(-330, -100))
	star_btn = _make_button(root, "SPÉ", C.NEON_VIOLET, 55.0, Vector2(-170, -340))
	fire_btn.pressed.connect(func(): PlayerInput.touch_fire = true)
	fire_btn.released.connect(func(): PlayerInput.touch_fire = false)
	bomb_btn.pressed.connect(PlayerInput.press_bomb)
	star_btn.pressed.connect(PlayerInput.press_ability)
	var power_specs := [
		[C.Power.TELEPORT, "TP", C.NEON_CYAN, Vector2(-345, -265)],
		[C.Power.WEAPON, "ARME", C.NEON_GOLD, Vector2(-510, -110)],
		[C.Power.GEAR, "ÉQUIP", C.NEON_GREEN, Vector2(-505, -280)],
	]
	for spec in power_specs:
		var p: int = spec[0]
		var b := _make_button(root, spec[1], spec[2], 50.0, spec[3])
		b.pressed.connect(PlayerInput.press_power.bind(p))
		b.visible = false
		power_btns[p] = b
	GameState.powers_changed.connect(_refresh_powers)
	_refresh_powers()

	GameState.time_changed.connect(_on_time)
	GameState.hp_changed.connect(_on_hp)
	GameState.score_changed.connect(func(s: int): _score_label.text = str(s))
	GameState.level_changed.connect(func(l: int): _level_label.text = "NIV %d" % l)
	GameState.bombs_changed.connect(func(b: int): bomb_btn.set_counter(str(b)))
	GameState.ability_changed.connect(_on_ability)
	GameState.effects_changed.connect(_on_effects)
	GameState.notify.connect(show_notification)
	GameState.weapon_changed.connect(func(_m: int): _refresh_gear())
	GameState.accessories_changed.connect(func(_a: Array): _refresh_gear())


func _refresh_powers() -> void:
	for p in power_btns:
		var b: TouchButton = power_btns[p]
		b.visible = GameState.has_power(p)
		b.set_dimmed(not GameState.power_ready(p))


## Anneau de recharge + secondes restantes, mis à jour chaque image.
func _process(_delta: float) -> void:
	for p in power_btns:
		var b: TouchButton = power_btns[p]
		if not b.visible:
			continue
		b.set_cooldown(GameState.power_cd_ratio(p))
		var cd := float(GameState.power_cd.get(p, 0.0))
		var txt := str(ceili(cd)) if cd > 0.0 else ""
		if txt != b.counter_text:
			b.set_counter(txt)


func _refresh_gear() -> void:
	var parts: PackedStringArray = []
	var w: String = C.WEAPON_NAMES.get(GameState.weapon_mode, "")
	if w != "":
		parts.append("ARME " + w)
	for a in GameState.accessories:
		parts.append(C.ACCESSORY_NAMES[a])
	_gear_label.text = " · ".join(parts)


func _make_button(root: Control, text: String, color: Color, r: float, from_bottom_right: Vector2) -> TouchButton:
	var b := TouchButton.new()
	b.label = text
	b.color = color
	b.radius = r
	root.add_child(b)
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.position = Vector2.ZERO
	b.offset_left = from_bottom_right.x - r
	b.offset_top = from_bottom_right.y - r
	b.offset_right = from_bottom_right.x + r
	b.offset_bottom = from_bottom_right.y + r
	return b


## Évite un tir "bloqué" si un doigt a été relâché pendant une pause.
func reset_controls() -> void:
	joystick._release()
	for b in [fire_btn, bomb_btn, star_btn] + power_btns.values():
		b._touch = -1
		b.held = false
		b.queue_redraw()
	PlayerInput.reset()


func set_room_name(text: String) -> void:
	_room_label.text = text


func set_hint(text: String) -> void:
	_hint_label.text = text


func set_shift_countdown(seconds: float) -> void:
	_shift_label.text = "" if seconds < 0.0 else "MURS %.1f" % seconds


func _on_time(t: float) -> void:
	_timer_label.text = str(ceili(t))
	var danger := t <= C.PLUS_ORB_THRESHOLD
	_timer_label.add_theme_color_override("font_color", C.NEON_RED if danger else C.NEON_GREEN)
	# Tic sonore chaque seconde des 5 dernières (ambiance "contre la montre")
	var sec := ceili(t)
	if danger and sec != _last_tick and sec > 0:
		AudioManager.play("tick", 0.0)
	_last_tick = sec


func _on_hp(hp: int, max_hp: int) -> void:
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp


func _on_ability(a: int) -> void:
	star_btn.label = ABILITY_LABELS.get(a, "SPÉ")
	star_btn.set_dimmed(a == C.Ability.NONE)


func _on_effects(e: Dictionary) -> void:
	var parts: PackedStringArray = []
	if e.reverse > 0.0: parts.append("INV %.0f" % ceilf(e.reverse))
	if e.freeze > 0.0: parts.append("GEL %.0f" % ceilf(e.freeze))
	if e.skull > 0.0: parts.append("-HP x%d" % int(e.skull))
	if e.slow > 0.0: parts.append("LENT")
	if e.speed > 0.0: parts.append("SPD %.0f" % ceilf(e.speed))
	if e.power > 0.0: parts.append("PWR %.0f" % ceilf(e.power))
	if e.scramble > 0.0: parts.append("??? %.0f" % ceilf(e.scramble))
	_effects_label.text = "  ".join(parts)


func show_notification(text: String, color: Color) -> void:
	_notify_label.text = text
	_notify_label.add_theme_color_override("font_color", color)
	if _notify_tween:
		_notify_tween.kill()
	_notify_label.modulate.a = 1.0
	_notify_tween = create_tween()
	_notify_tween.tween_interval(0.6)
	_notify_tween.tween_property(_notify_label, "modulate:a", 0.0, 0.5)
