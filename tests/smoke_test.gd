extends Node
## Partie automatisée (vrai jeu, autoloads actifs) :
##   godot --headless --path . res://tests/smoke_test.tscn
## Parcourt les 4 salles, tire, pose des bombes, utilise les capacités, applique les 6 effets de portes,
## vérifie la synchro bombe/labyrinthe mouvant, termine la partie et affiche le classement.
## Toute erreur moteur apparaît dans la sortie ; les échecs logiques sont listés à la fin.

const C = preload("res://scripts/core/game_config.gd")

var main: Node
var _fails: PackedStringArray = []
var _teleports := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		_fails.append(msg)
		printerr("ÉCHEC : ", msg)


func wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()
		# Garder la partie en vie pendant le test
		if GameState.running:
			GameState.hp = C.PLAYER_MAX_HP
			if GameState.room_timer_active and GameState.room_time_left < 20.0:
				GameState.room_time_left = 30.0


func _ready() -> void:
	Engine.time_scale = 2.0
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.5)
	main._start_run("smoke_bot")
	await wait(0.5)
	check(main.current is Crossroads, "le carrefour est affiché au départ")

	var symbols := [C.DoorSymbol.STAR, C.DoorSymbol.STAR, C.DoorSymbol.SOUND, C.DoorSymbol.STAR]
	var types := [C.RoomType.PUZZLE, C.RoomType.ENEMIES, C.RoomType.SHIFTING, C.RoomType.BADGES]
	for i in types.size():
		await _play_room(types[i], symbols[i])
	check(_teleports >= 1, "au moins un téléport réussi (%d)" % _teleports)

	await _test_puzzles()
	await _test_all_symbols()
	await _test_combo_flow()

	# Fin de partie -> écran de fin + envoi (local hors ligne) -> classement
	PlayerInput.reset()
	GameState.end_run("quit")
	await wait(1.0)
	check(main.game_over.visible, "écran de fin affiché")
	main._show_screen(main.leaderboard)
	await wait(1.0)
	check(main.leaderboard._list.get_child_count() > 0, "classement (local) rempli")
	var summary := GameState.get_run_summary()
	check(summary.clicks >= 0 and summary.doors >= 4, "statistiques de partie")

	print("\nSMOKE : %d échec(s)" % _fails.size())
	for f in _fails:
		print("  - ", f)
	Engine.time_scale = 1.0
	get_tree().quit(1 if _fails.size() > 0 else 0)


func _play_room(room_type: int, symbol: int) -> void:
	main._on_door_chosen(room_type, symbol)
	await wait(0.3)
	var room: RoomBase = main.current as RoomBase
	check(room != null and room.room_type == room_type, "salle %s chargée" % C.ROOM_NAMES[room_type])
	if room == null:
		return
	check(GameState.room_timer_active, "minuteur actif (%s)" % C.ROOM_NAMES[room_type])
	check(main.hud.minimap.source == room, "minimap branchée sur la salle")

	# Capacités débloquées : activation (arme / équipement / téléport)
	for p in C.POWER_ORDER:
		if GameState.power_ready(p):
			var before := room.player.global_position
			PlayerInput.press_power(p)
			await wait(0.1)
			check(not GameState.power_ready(p) or p == C.Power.TELEPORT, "capacité %s en recharge" % C.POWER_NAMES[p])
			if p == C.Power.TELEPORT and not GameState.power_ready(p):
				check(before.distance_to(room.player.global_position) > 1.0, "téléport : le joueur a sauté")
				_teleports += 1

	# Déplacement + tir continu
	PlayerInput.touch_move = Vector2(1, -1).normalized()
	PlayerInput.touch_fire = true
	await wait(1.5)
	PlayerInput.touch_fire = false
	PlayerInput.touch_move = Vector2.ZERO

	# Bombe : posée puis explose après 3 s
	var bombs_before := GameState.bombs
	PlayerInput.press_bomb()
	await wait(0.1)
	check(GameState.bombs == bombs_before - 1 or bombs_before == 0, "bombe consommée")
	PlayerInput.touch_move = Vector2(-1, 1).normalized()   # s'éloigner
	await wait(0.6)
	PlayerInput.touch_move = Vector2.ZERO

	if room is ShiftingMazeRoom:
		await _test_shift_sync(room)
	else:
		await wait(3.0)
	check(room.bombs.is_empty(), "bombe explosée et retirée (%s)" % C.ROOM_NAMES[room_type])

	# Orbe "+" à <= 5 s puis fin de salle et retour au carrefour
	GameState.room_time_left = 4.5
	await get_tree().process_frame
	await get_tree().process_frame
	check(not get_tree().get_nodes_in_group("plus_orb").is_empty(), "orbe + apparue sous 5 s")
	var score_before := GameState.score
	room._on_exit_entered(room.exit_door)
	await wait(0.3)
	check(GameState.score > score_before, "points de fin de salle")
	check(main.current is Crossroads, "retour au carrefour après %s (actuel : %s, running=%s)" % [C.ROOM_NAMES[room_type], main.current, GameState.running])
	check(GameState.last_room_type == room_type, "dernier type mémorisé (anti-répétition)")


## Bombe posée pour exploser au moment exact du changement de murs.
func _test_shift_sync(room: ShiftingMazeRoom) -> void:
	var shifts := room.shift_count
	await wait(room._shift_t + 0.8)
	check(room.shift_count > shifts, "le labyrinthe a changé (7 s)")
	# Nouvelle bombe calée pour exploser pendant la fenêtre critique
	room._shift_t = C.BOMB_FUSE - 0.1
	var cell := room.grid.world_to_cell(room.player.global_position)
	room.place_bomb(room.player.global_position)
	await wait(C.BOMB_FUSE - 0.3)
	check(room.grid.is_open(cell), "la case de la bombe reste libre pendant le changement")
	await wait(1.5)
	var pc := room.grid.world_to_cell(room.player.global_position)
	check(room.grid.has_path(pc, room.grid.exit()), "chemin vers la sortie après changement")


## Les 8 énigmes : construites, consigne affichée, une erreur coûte du temps,
## puis résolution automatique -> sortie ouverte. + variété (pas de répétition).
func _test_puzzles() -> void:
	PuzzleRoom.history.clear()
	var seen: Array[int] = []
	for i in 40:
		var k := PuzzleRoom.pick_kind()
		check(k not in seen.slice(maxi(seen.size() - PuzzleRoom.NO_REPEAT, 0)), "énigme répétée trop tôt")
		seen.append(k)
	var distinct := {}
	for k in seen:
		distinct[k] = true
	check(distinct.size() == PuzzleRoom.KIND_COUNT, "les 8 énigmes apparaissent")

	for k in PuzzleRoom.KIND_COUNT:
		PuzzleRoom.force_kind = k
		main._on_door_chosen(C.RoomType.PUZZLE, C.DoorSymbol.NONE)
		await wait(0.3)
		var room := main.current as PuzzleRoom
		check(room != null and room.kind == k, "énigme %d construite" % k)
		if room == null:
			continue
		check(main.hud._hint_label.text != "", "consigne affichée (%s)" % PuzzleRoom.KIND_NAMES[k])
		var ordered := k == PuzzleRoom.Kind.ORDER or k == PuzzleRoom.Kind.COLOR_MEMORY
		# Une mauvaise dalle : -3 s
		var wrong: PuzzleButton = null
		for b in room._buttons:
			if (ordered and b.order != 0) or (not ordered and b.order == 0):
				wrong = b
				break
		if wrong:
			var t := GameState.room_time_left
			room._on_button_stepped(wrong)
			check(GameState.room_time_left < t - 2.0, "mauvaise dalle = pénalité (%s)" % PuzzleRoom.KIND_NAMES[k])
		# Résolution
		var good: Array = room._buttons.filter(func(b): return b.order == 1) if not ordered else room._buttons.duplicate()
		if ordered:
			good.sort_custom(func(a, b): return a.order < b.order)
		for b in good:
			room._on_button_stepped(b)
		check(not room.exit_door.locked, "énigme résolue -> sortie ouverte (%s)" % PuzzleRoom.KIND_NAMES[k])
		room._on_exit_entered(room.exit_door)
		await wait(0.3)
	PuzzleRoom.force_kind = -1


func _test_all_symbols() -> void:
	main._on_door_chosen(C.RoomType.PUZZLE, C.DoorSymbol.NONE)
	await wait(0.3)
	for sym in [C.DoorSymbol.REVERSE, C.DoorSymbol.HOURGLASS, C.DoorSymbol.SKULL, C.DoorSymbol.STAR,
			C.DoorSymbol.SOUND, C.DoorSymbol.SCRAMBLE]:
		GameState.enter_door(sym)
		PlayerInput.touch_fire = true
		PlayerInput.touch_move = Vector2(0.5, 0.5)
		await wait(0.4)
	PlayerInput.reset()
	check(GameState.powers_unlocked.size() == 3, "3 étoiles -> 3 capacités débloquées")
	check(main.hud.power_btns[C.Power.GEAR].visible, "bouton ÉQUIP affiché")
	await wait(C.POWER_COOLDOWN[C.Power.GEAR])
	PlayerInput.press_power(C.Power.GEAR)
	await wait(0.1)
	check(GameState.accessories.size() == 1, "accessoire activé à volonté")
	PlayerInput.press_ability()
	await wait(0.2)
	(main.current as RoomBase)._on_exit_entered((main.current as RoomBase).exit_door)
	await wait(0.3)


func _test_combo_flow() -> void:
	main._on_door_chosen(C.RoomType.BADGES, C.DoorSymbol.SOUND)
	await wait(0.3)
	GameState.enter_door(C.DoorSymbol.REVERSE)   # SOUND puis REVERSE -> WARP
	await wait(0.3)
	check("WARP" in GameState.combos_found, "combo WARP dans le vrai jeu")
	# Laisser la salle des badges tourner (apparitions / expirations)
	PlayerInput.touch_fire = true
	await wait(4.0)
	PlayerInput.reset()
