extends Node
## Captures d'écran automatiques (nécessite une fenêtre, pas --headless) :
##   godot --path . res://tests/screenshots.tscn
## Images enregistrées dans user://screenshots/ (chemin affiché à la fin).

const C = preload("res://scripts/core/game_config.gd")

var main: Node
var _dir := "user://screenshots"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(_dir)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(1.5)
	await _shot("01_accueil")
	main._start_run("Demo")
	await _wait(1.2)
	await _shot("02_carrefour")
	# Carrefour imposé : 3 symboles visibles (gauche crâne, devant étoile, droite changeant)
	main._clear_current()
	var choices: Array[Dictionary] = [
		{"type": C.RoomType.PUZZLE, "symbol": C.DoorSymbol.SKULL, "hidden": false, "cycle": []},
		{"type": C.RoomType.ENEMIES, "symbol": C.DoorSymbol.STAR, "hidden": false, "cycle": []},
		{"type": C.RoomType.BADGES, "symbol": C.DoorSymbol.HOURGLASS, "hidden": false,
			"cycle": [C.DoorSymbol.HOURGLASS, C.DoorSymbol.REVERSE]},
	]
	var cr := Crossroads.new().setup(main.player, choices)
	main.world.add_child(cr)
	cr.start()
	main.current = cr
	main.camera_rig.focus = cr.camera_focus()
	main.camera_rig.snap()
	main.hud.minimap.set_source(cr)
	await _wait(0.8)
	await _shot("02b_carrefour_symboles")
	var rooms := [
		[C.RoomType.PUZZLE, "03_enigme", C.DoorSymbol.NONE],
		[C.RoomType.ENEMIES, "04_ennemis", C.DoorSymbol.STAR],
		[C.RoomType.SHIFTING, "05_mouvant", C.DoorSymbol.STAR],
		[C.RoomType.BADGES, "06_badges", C.DoorSymbol.STAR],
	]
	for r in rooms:
		main._on_door_chosen(r[0], r[2])
		await _wait(1.0)
		PlayerInput.touch_move = Vector2(1, -1).normalized()
		PlayerInput.touch_fire = true
		await _wait(1.6)
		PlayerInput.touch_move = Vector2.ZERO
		PlayerInput.press_bomb()
		await _wait(0.4)
		await _shot(r[1])
		PlayerInput.reset()
		(main.current as RoomBase)._on_exit_entered((main.current as RoomBase).exit_door)
		await _wait(0.6)
	GameState.end_run("time")
	await _wait(1.0)
	await _shot("07_fin")
	main._show_screen(main.leaderboard)
	await _wait(1.0)
	await _shot("08_classement")
	print("SCREENSHOTS: ", ProjectSettings.globalize_path(_dir))
	get_tree().quit()


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()
		if GameState.running:
			GameState.hp = C.PLAYER_MAX_HP


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [_dir, shot_name])
