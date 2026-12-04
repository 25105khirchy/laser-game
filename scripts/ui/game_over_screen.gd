class_name GameOverScreen
extends Control
## Fin de partie (temps écoulé ou PV à 0) : résumé + état de l'envoi cloud.

signal replay_requested
signal leaderboard_requested
signal menu_requested

const C = preload("res://scripts/core/game_config.gd")

var _title: Label
var _stats: Label
var _cloud: Label


func _ready() -> void:
	var vb := UiTheme.screen(self, 620)
	_title = UiTheme.label("", 56, C.NEON_RED)
	vb.add_child(_title)
	_stats = UiTheme.label("", 28)
	vb.add_child(_stats)
	_cloud = UiTheme.label("", 20, C.NEON_CYAN)
	vb.add_child(_cloud)
	var replay := UiTheme.button("REJOUER")
	replay.pressed.connect(func(): replay_requested.emit())
	vb.add_child(replay)
	var lb := UiTheme.button("CLASSEMENTS")
	lb.pressed.connect(func(): leaderboard_requested.emit())
	vb.add_child(lb)
	var menu := UiTheme.button("MENU")
	menu.pressed.connect(func(): menu_requested.emit())
	vb.add_child(menu)
	CloudService.score_submitted.connect(func(_ok: bool, msg: String): _cloud.text = msg)


func show_result(reason: String, summary: Dictionary) -> void:
	var titles := {"time": "TEMPS ÉCOULÉ", "hp": "K.O.", "quit": "ABANDON"}
	_title.text = titles.get(reason, "FIN")
	_stats.text = "Score : %d\nPortes franchies : %d\nSalles terminées : %d\nRéussites retrouvées : %d / %d\nTirs : %d · Clics : %d\nCombos secrets : %d / %d\nSurvie : %.0f s" % [
		summary.score, summary.doors, summary.rooms, MuseumTheme.found.size(), MuseumTheme.ACHIEVEMENTS.size(),
		summary.shots, summary.clicks, summary.combos, C.COMBOS.size(), summary.survival_time]
	_cloud.text = "Envoi du score..."
	show()
