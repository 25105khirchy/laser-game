extends SceneTree
## Tests logiques sans affichage :
##   godot --headless --path . -s res://tests/test_runner.gd
## Vérifie : chemin garanti (labyrinthe + labyrinthe mouvant), anti-répétition des
## portes, formule de score et taxe de l'orbe "+", temps de salle par niveau.

var _fails := 0
var _checks := 0


func _init() -> void:
	_test_maze_paths()
	_test_shifting_protected()
	_test_door_no_repeat()
	_test_room_time()
	_test_score_formula()
	_test_door_effects()
	_test_door_variety()
	print("\n%d vérifications, %d échec(s)" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		printerr("ÉCHEC : ", msg)


func _test_maze_paths() -> void:
	for s in 300:
		var size := GameConfig.maze_cells(1 + s % 25)
		var g := MazeGrid.new(size.x, size.y, s)
		g.generate_maze(0.15, 0.12)
		check(g.has_path(g.entrance(), g.exit()), "chemin entrée->sortie, seed %d" % s)
		# toutes les cellules (coordonnées impaires) doivent être atteignables
		var c := Vector2i(1 + 2 * (s % size.x), 1 + 2 * (s % size.y))
		check(g.has_path(g.entrance(), c), "cellule %s atteignable, seed %d" % [c, s])


func _test_shifting_protected() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for s in 200:
		var g := MazeGrid.new(9, 7, s)
		var prot: Array[Vector2i] = []
		for i in 6:
			prot.append(Vector2i(rng.randi_range(1, g.w - 2), rng.randi_range(1, g.h - 2)))
		g.generate_maze(0.15, 0.08, prot)
		for p in prot:
			check(g.is_open(p), "case protégée %s ouverte (bombe/joueur), seed %d" % [p, s])
		check(g.has_path(g.entrance(), g.exit()), "chemin après changement, seed %d" % s)


func _test_door_no_repeat() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var last := -1
	for i in 1000:
		var choices := DoorDirector.make_choices(last, rng)
		check(choices.size() == 3, "3 portes proposées")
		for ch in choices:
			check(ch.type != last, "type %d répété juste après lui-même" % last)
		last = choices[rng.randi_range(0, choices.size() - 1)].type


func _test_room_time() -> void:
	check(GameConfig.room_time(GameConfig.RoomType.PUZZLE, 1) == 40.0, "temps niveau 1 = 40 s")
	check(GameConfig.room_time(GameConfig.RoomType.ENEMIES, 50) == 50.0, "temps plafonné à 50 s")
	check(GameConfig.room_time(GameConfig.RoomType.BADGES, 30) == GameConfig.BADGE_ROOM_TIME, "badges : temps fixe")


func _test_score_formula() -> void:
	var gs: Node = load("res://scripts/autoload/game_state.gd").new()
	gs.start_run("test")
	gs.begin_room(GameConfig.RoomType.PUZZLE)
	gs.room_time_left = 12.7
	check(gs.complete_room(GameConfig.RoomType.PUZZLE) == 10 + 12 * 2, "10 + secondes × 2")
	gs.begin_room(GameConfig.RoomType.ENEMIES)
	gs.room_time_left = 3.0
	gs.take_plus_orb()
	check(gs.room_time_left == 8.0, "orbe + : +5 s")
	check(gs.complete_room(GameConfig.RoomType.ENEMIES) == 10, "orbe + : secondes non converties")
	gs.free()


func _test_door_effects() -> void:
	var D := GameConfig.DoorSymbol
	var gs: Node = load("res://scripts/autoload/game_state.gd").new()
	gs.start_run("test")
	gs.begin_room(GameConfig.RoomType.PUZZLE)
	var P := GameConfig.Power
	# Plus de "points inversés" : un gain reste un gain, score jamais négatif
	gs.add_score(5)
	check(gs.score == 5, "gain de points normal")
	gs.add_score(-100)
	check(gs.score == 0, "score jamais négatif")
	# Combo MIROIR = REVERSE puis SCRAMBLE : annule les deux effets
	gs.start_run("test")
	gs.enter_door(D.REVERSE)
	gs.enter_door(D.SCRAMBLE)
	check("MIROIR" in gs.combos_found, "combo MIROIR détecté")
	check(gs.reverse_t == 0.0 and gs.scramble_t == 0.0, "MIROIR annule inversion + commandes perdues")
	check(gs.score == 3 + 5 + GameConfig.MIRROR_POINTS, "points du combo MIROIR")
	# Étoile : débloque téléport, puis arme, puis équipement, puis bonus SPÉ
	gs.start_run("test")
	check(gs.powers_unlocked.is_empty() and not gs.power_ready(P.WEAPON), "aucune capacité au départ")
	gs.enter_door(D.STAR)
	check(gs.powers_unlocked == [P.TELEPORT], "1re étoile -> téléport")
	gs.enter_door(D.NONE)
	gs.enter_door(D.STAR)
	gs.enter_door(D.NONE)
	gs.enter_door(D.STAR)
	check(gs.powers_unlocked == [P.TELEPORT, P.WEAPON, P.GEAR], "ordre de déblocage")
	check(gs.ability == GameConfig.Ability.NONE, "pas de bonus SPÉ avant les 3 capacités")
	gs.enter_door(D.NONE)
	gs.enter_door(D.STAR)
	check(gs.ability != GameConfig.Ability.NONE, "4e étoile -> bonus SPÉ")
	# Arme : à volonté, cycle des modes, durée limitée puis recharge
	check(gs.use_power(P.WEAPON), "arme utilisable")
	check(gs.weapon_mode == GameConfig.WeaponMode.TRIPLE, "1re arme = TRIPLE")
	check(not gs.use_power(P.WEAPON), "arme en recharge")
	gs._tick_powers(GameConfig.WEAPON_DURATION + 0.01)
	check(gs.weapon_mode == GameConfig.WeaponMode.NORMAL, "arme spéciale expirée")
	gs._tick_powers(GameConfig.POWER_COOLDOWN[P.WEAPON])
	check(gs.use_power(P.WEAPON) and gs.weapon_mode == GameConfig.WeaponMode.PIERCE, "2e arme = PERÇANT")
	# Équipement : bouclier (1 coup, pas le crâne), puis expiration
	check(gs.use_power(P.GEAR) and gs.has_accessory(GameConfig.Accessory.SHIELD), "1er équipement = bouclier")
	gs.damage(1, false)
	check(gs.hp == GameConfig.PLAYER_MAX_HP - 1, "crâne non absorbable")
	gs.damage(2)
	check(gs.hp == GameConfig.PLAYER_MAX_HP - 1 and gs.accessories.is_empty(), "bouclier absorbe un coup puis disparaît")
	gs._tick_powers(GameConfig.POWER_COOLDOWN[P.GEAR])
	check(gs.use_power(P.GEAR) and gs.has_accessory(GameConfig.Accessory.BOOTS), "2e équipement = bottes")
	check(gs.speed_multiplier() > 1.0, "bottes : plus rapide")
	gs._tick_powers(GameConfig.GEAR_DURATION + 0.01)
	check(gs.accessories.is_empty(), "équipement expiré")
	# Téléport : consommé via use_power (le saut lui-même est testé dans le smoke test)
	check(gs.use_power(P.TELEPORT) and not gs.power_ready(P.TELEPORT), "téléport en recharge")
	# Combo ARSENAL = 2 étoiles : recharge tout
	gs.enter_door(D.STAR)
	gs.enter_door(D.STAR)
	check("ARSENAL" in gs.combos_found and gs.power_ready(P.TELEPORT), "ARSENAL recharge les capacités")
	# JACKPOT = HOURGLASS, SKULL, STAR consécutifs ; une porte neutre casse la suite
	gs.start_run("test")
	gs.enter_door(D.HOURGLASS)
	gs.enter_door(D.NONE)
	gs.enter_door(D.SKULL)
	gs.enter_door(D.STAR)
	check(gs.combos_found.is_empty(), "porte neutre au milieu : pas de combo")
	gs.enter_door(D.HOURGLASS)
	gs.enter_door(D.SKULL)
	gs.enter_door(D.STAR)
	check("JACKPOT" in gs.combos_found, "combo JACKPOT détecté")
	check(gs.doors_crossed == 7, "toutes les portes comptées")
	gs.free()


func _test_door_variety() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var hidden := 0
	var cycling := 0
	for i in 500:
		for ch in DoorDirector.make_choices(i % 4, rng):
			if ch.hidden:
				hidden += 1
				check(ch.symbol != GameConfig.DoorSymbol.NONE, "porte cachée = effet réel")
			if ch.cycle.size() > 1:
				cycling += 1
				check(ch.cycle[0] == ch.symbol, "cycle commence par le symbole affiché")
	check(hidden > 0 and cycling > 0, "portes cachées et changeantes générées")
