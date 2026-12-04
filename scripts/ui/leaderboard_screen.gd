class_name LeaderboardScreen
extends Control
## Classements (cloud) : tri par score, portes franchies, temps de survie, précision
## (moins de tirs) et efficacité (moins de clics). Rafraîchissement automatique (quasi temps réel) + bouton Rejouer.

signal replay_requested
signal menu_requested

const C = preload("res://scripts/core/game_config.gd")
const SORTS := [
	["score", "SCORE"],
	["doors", "PORTES"],
	["survival_time", "TEMPS"],
	["shots", "TIRS"],
	["clicks", "CLICS"],
]

var _sort := "score"
var _list: VBoxContainer
var _status: Label
var _sort_buttons := {}
var _poll: Timer


func _ready() -> void:
	var vb := UiTheme.screen(self, 980)
	vb.add_child(UiTheme.label("CLASSEMENTS", 54, C.NEON_GOLD))

	var sorts := HBoxContainer.new()
	sorts.alignment = BoxContainer.ALIGNMENT_CENTER
	sorts.add_theme_constant_override("separation", 12)
	vb.add_child(sorts)
	for s in SORTS:
		var b := UiTheme.button(s[1], 160)
		b.toggle_mode = true
		b.pressed.connect(_set_sort.bind(s[0]))
		sorts.add_child(b)
		_sort_buttons[s[0]] = b

	vb.add_child(_row(["#", "PSEUDO", "SCORE", "PORTES", "TIRS", "CLICS", "TEMPS"], C.NEON_CYAN))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 330)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	_status = UiTheme.label("", 18, Color(1, 1, 1, 0.6))
	vb.add_child(_status)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	vb.add_child(buttons)
	var replay := UiTheme.button("REJOUER")
	replay.pressed.connect(func(): replay_requested.emit())
	buttons.add_child(replay)
	var menu := UiTheme.button("MENU", 200)
	menu.pressed.connect(func(): menu_requested.emit())
	buttons.add_child(menu)

	_poll = Timer.new()
	_poll.wait_time = CloudConfig.LEADERBOARD_POLL_SECONDS
	_poll.timeout.connect(refresh)
	add_child(_poll)
	CloudService.leaderboard_received.connect(_on_received)
	visibility_changed.connect(_on_visibility)


func _on_visibility() -> void:
	if visible:
		refresh()
		_poll.start()
	else:
		_poll.stop()


func _set_sort(key: String) -> void:
	_sort = key
	refresh()


func refresh() -> void:
	for k in _sort_buttons:
		(_sort_buttons[k] as Button).set_pressed_no_signal(k == _sort)
	_status.text = "Chargement..."
	CloudService.fetch_leaderboard(_sort)


func _on_received(entries: Array, sort_key: String, online: bool) -> void:
	if sort_key != _sort:
		return
	for child in _list.get_children():
		child.queue_free()
	var me := GameState.pseudo
	for i in entries.size():
		var e: Dictionary = entries[i]
		var color := C.NEON_GOLD if e.get("pseudo", "") == me else Color("d8fff0")
		_list.add_child(_row([
			str(i + 1),
			str(e.get("pseudo", "?")),
			str(int(e.get("score", 0))),
			str(int(e.get("doors", 0))),
			str(int(e.get("shots", 0))),
			str(int(e.get("clicks", 0))),
			"%.0fs" % float(e.get("survival_time", 0.0)),
		], color))
	if entries.is_empty():
		_list.add_child(UiTheme.label("Aucun score pour l'instant", 22))
	var src := "Cloud (mise à jour auto)" if online else "Hors ligne : classement local"
	_status.text = "%s · %s" % [src, Time.get_time_string_from_system()]


func _row(cols: Array, color: Color) -> HBoxContainer:
	var h := HBoxContainer.new()
	var ratios := [0.5, 2.2, 1.0, 1.0, 0.9, 0.9, 1.0]
	for i in cols.size():
		var l := UiTheme.label(str(cols[i]), 24, color)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_stretch_ratio = ratios[i]
		l.clip_text = true
		h.add_child(l)
	return h
