class_name StartScreen
extends Control
## Écran d'accueil : saisie du pseudo (mémorisé), Jouer, Classements.

signal play_requested(pseudo: String)
signal leaderboard_requested

const SETTINGS := "user://settings.cfg"

var _pseudo: LineEdit
var _error: Label


func _ready() -> void:
	var vb := UiTheme.screen(self, 600)
	vb.add_child(UiTheme.label("NEON MAZE", 72, GameConfig.NEON_GREEN))
	vb.add_child(UiTheme.label("La Nuit de l'Info 2026", 20, GameConfig.NEON_GOLD))
	vb.add_child(UiTheme.label("Le dédale du Musée de l'Humanité · 2046", 26, GameConfig.NEON_CYAN))
	vb.add_child(UiTheme.label("Retrouve les réussites de l'Humanité avant la fin du temps", 18, Color(1, 1, 1, 0.7)))

	_pseudo = LineEdit.new()
	_pseudo.placeholder_text = "Pseudo"
	_pseudo.max_length = 16
	_pseudo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pseudo.custom_minimum_size = Vector2(0, 76)
	_pseudo.text = _load_pseudo()
	_pseudo.text_submitted.connect(func(_t): _on_play())
	vb.add_child(_pseudo)

	_error = UiTheme.label("", 20, GameConfig.NEON_RED)
	vb.add_child(_error)

	var play := UiTheme.button("JOUER")
	play.pressed.connect(_on_play)
	vb.add_child(play)
	var lb := UiTheme.button("CLASSEMENTS")
	lb.pressed.connect(func(): leaderboard_requested.emit())
	vb.add_child(lb)

	var mode := "Cloud connecté" if CloudService.is_configured() else "Mode hors ligne (classement local)"
	vb.add_child(UiTheme.label(mode, 18, Color(1, 1, 1, 0.5)))


## Pseudo : 2-16 caractères alphanumériques, _ ou - (même règle que le serveur).
func _on_play() -> void:
	var p := _pseudo.text.strip_edges()
	var re := RegEx.create_from_string("^[A-Za-z0-9_\\-]{2,16}$")
	if re.search(p) == null:
		_error.text = "2 à 16 caractères : lettres, chiffres, _ ou -"
		return
	_error.text = ""
	_save_pseudo(p)
	play_requested.emit(p)


func _load_pseudo() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		return cfg.get_value("player", "pseudo", "")
	return ""


func _save_pseudo(p: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("player", "pseudo", p)
	cfg.save(SETTINGS)
