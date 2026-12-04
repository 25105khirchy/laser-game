extends Node
## Point d'entrée : construit le monde (environnement néon, caméra, joueur) et l'UI,
## puis orchestre la boucle : Carrefour -> Salle -> Carrefour ... -> Fin -> Classements.

const C = preload("res://scripts/core/game_config.gd")

var world: Node3D
var player: Player
var camera_rig: CameraRig
var hud: Hud
var start_screen: StartScreen
var leaderboard: LeaderboardScreen
var game_over: GameOverScreen
var pause_menu: PauseMenu
var current: Node3D = null        # salle ou carrefour actif
var rng := RandomNumberGenerator.new()
var _pending_symbol: int = C.DoorSymbol.NONE


func _ready() -> void:
	rng.randomize()
	get_tree().root.theme = UiTheme.make()
	_setup_world()
	_setup_ui()
	GameState.run_over.connect(_on_run_over)
	_show_screen(start_screen)


# ------------------------------------------------------------------ Construction

func _setup_world() -> void:
	var we := WorldEnvironment.new()
	we.environment = ArenaStyle.environment()   # style "Arène laser game"
	add_child(we)

	# Éclairage de salle : lumière principale blanc-violet (sans ombres : batterie / GPU)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-62, 25, 0)
	sun.light_color = Color(0.8, 0.7, 1.0)
	sun.light_energy = 1.1
	sun.shadow_enabled = false
	add_child(sun)

	world = Node3D.new()
	world.name = "World"
	add_child(world)

	player = Player.new()
	player.name = "Player"
	world.add_child(player)

	camera_rig = CameraRig.new()
	camera_rig.target = player
	world.add_child(camera_rig)


func _setup_ui() -> void:
	hud = Hud.new()
	add_child(hud)
	hud.hide()
	hud.pause_requested.connect(_pause)

	var ui := CanvasLayer.new()
	ui.layer = 10
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui)

	start_screen = StartScreen.new()
	ui.add_child(start_screen)
	start_screen.play_requested.connect(_start_run)
	start_screen.leaderboard_requested.connect(func(): _show_screen(leaderboard))

	leaderboard = LeaderboardScreen.new()
	leaderboard.hide()
	ui.add_child(leaderboard)
	leaderboard.replay_requested.connect(_replay)
	leaderboard.menu_requested.connect(_to_menu)

	game_over = GameOverScreen.new()
	game_over.hide()
	ui.add_child(game_over)
	game_over.replay_requested.connect(_replay)
	game_over.leaderboard_requested.connect(func(): _show_screen(leaderboard))
	game_over.menu_requested.connect(_to_menu)

	pause_menu = PauseMenu.new()
	pause_menu.hide()
	ui.add_child(pause_menu)
	pause_menu.resume_requested.connect(_resume)
	pause_menu.quit_requested.connect(_quit_run)


func _show_screen(screen: Control) -> void:
	for s in [start_screen, leaderboard, game_over, pause_menu]:
		if s != screen:
			s.hide()
	if screen:
		screen.show()


# ------------------------------------------------------------------ Boucle de jeu

func _start_run(pseudo: String) -> void:
	get_tree().paused = false
	_show_screen(null)
	hud.show()
	hud.reset_controls()
	GameState.start_run(pseudo)
	MuseumTheme.reset()
	_go_crossroads()


func _replay() -> void:
	if GameState.pseudo == "":
		_to_menu()
	else:
		_start_run(GameState.pseudo)


func _to_menu() -> void:
	get_tree().paused = false
	_clear_current()
	hud.hide()
	_show_screen(start_screen)


func _clear_current() -> void:
	if current and is_instance_valid(current):
		# Retrait immédiat : salles et carrefours sont tous centrés à l'origine,
		# l'ancienne ne doit pas coexister une frame avec la nouvelle (portes fantômes).
		world.remove_child(current)
		current.queue_free()
	current = null
	player.room = null
	player.active = false


func _go_crossroads() -> void:
	if not GameState.running:
		return
	_clear_current()
	var choices := DoorDirector.make_choices(GameState.last_room_type, rng)
	var cr := Crossroads.new().setup(player, choices)
	world.add_child(cr)
	cr.start()
	cr.door_chosen.connect(_on_door_chosen)
	current = cr
	camera_rig.focus = cr.camera_focus()
	camera_rig.set_profile(cr.camera_profile())
	camera_rig.snap()
	hud.set_room_name(MuseumTheme.HALL)
	hud.set_hint("")
	hud.minimap.set_source(cr)
	hud.set_shift_countdown(-1.0)


func _on_door_chosen(room_type: int, symbol: int) -> void:
	_pending_symbol = symbol
	# Différé : on est dans un callback physique (body_entered), on ne peut pas
	# créer/détruire des corps physiques pendant le "flush" des requêtes.
	_load_room.call_deferred(room_type)


func _load_room(room_type: int) -> void:
	if not GameState.running:
		return
	_clear_current()
	var room: RoomBase
	match room_type:
		C.RoomType.PUZZLE:
			room = PuzzleRoom.new()
		C.RoomType.ENEMIES:
			room = EnemyRoom.new()
		C.RoomType.SHIFTING:
			room = ShiftingMazeRoom.new()
		_:
			room = BadgeRoom.new()
	room.setup(room_type, GameState.level, player)
	world.add_child(room)
	room.start()
	room.completed.connect(_on_room_completed)
	current = room

	if room is ShiftingMazeRoom:
		(room as ShiftingMazeRoom).shift_countdown.connect(hud.set_shift_countdown)
	else:
		hud.set_shift_countdown(-1.0)
	camera_rig.focus = null
	camera_rig.set_profile(room.camera_profile())
	camera_rig.snap()
	hud.set_room_name("Aile " + C.ROOM_NAMES[room_type])
	hud.set_hint(room.hint)
	room.hint_changed.connect(hud.set_hint)

	hud.minimap.set_source(room)
	# Porte franchie APRÈS begin_room : gel/inversion/téléport agissent dans la salle,
	# et l'historique des portes alimente la détection des combos.
	GameState.enter_door(_pending_symbol)
	_pending_symbol = C.DoorSymbol.NONE
	# Thème national : la porte fait retrouver une réussite de l'Humanité (après l'effet de la porte).
	var memory := MuseumTheme.discover(rng)
	if memory != "":
		get_tree().create_timer(1.2).timeout.connect(func():
			if GameState.running:
				GameState.notify.emit("Souvenir retrouvé : " + memory, C.NEON_CYAN))


func _on_room_completed(room: RoomBase) -> void:
	var pts := GameState.complete_room(room.room_type)
	hud.show_notification("+%d" % pts, C.NEON_GOLD)
	_go_crossroads.call_deferred()


func _on_run_over(reason: String) -> void:
	player.active = false
	hud.reset_controls()
	hud.hide()
	var summary := GameState.get_run_summary()
	_show_screen(game_over)
	game_over.show_result(reason, summary)
	CloudService.submit_score(summary)


# ------------------------------------------------------------------ Pause

func _pause() -> void:
	if not GameState.running or get_tree().paused:
		return
	get_tree().paused = true
	_show_screen(pause_menu)


func _resume() -> void:
	_show_screen(null)
	get_tree().paused = false
	hud.reset_controls()


func _quit_run() -> void:
	get_tree().paused = false
	GameState.end_run("quit")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pause()
