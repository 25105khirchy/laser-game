extends Node
## État d'une partie : score, PV, minuteur de salle, effets de portes, capacités
## (téléport / arme / équipement, débloquées par l'étoile, avec recharge),
## combos secrets, bonus de l'étoile. Autoload "GameState" (source de vérité des règles).

signal hp_changed(hp: int, max_hp: int)
signal time_changed(time_left: float)
signal score_changed(score: int)
signal level_changed(level: int)
signal bombs_changed(bombs: int)
signal ability_changed(ability: int)
signal effects_changed(effects: Dictionary)
signal notify(text: String, color: Color)
signal plus_orb_taken
signal warp_requested
signal powers_changed                       # déblocage / activation / fin de recharge
signal combo_triggered(combo_name: String)
signal weapon_changed(mode: int)
signal accessories_changed(accessories: Array)
signal weird_audio_changed(on: bool)
signal run_over(reason: String)

const C = preload("res://scripts/core/game_config.gd")

var pseudo := ""
var running := false
var score := 0
var level := 1
var hp := C.PLAYER_MAX_HP
var bombs := C.START_BOMBS
var ability: int = C.Ability.NONE

# Statistiques pour le classement
var doors_crossed := 0
var rooms_cleared := 0
var shots_fired := 0
var clicks := 0
var run_time := 0.0
var combos_found: Array[String] = []

# Minuteur de la salle courante
var room_timer_active := false
var room_time_left := 0.0
var plus_taken := false
var last_room_type := -1

# Effets temporaires
var reverse_t := 0.0
var freeze_t := 0.0
var slow_t := 0.0
var speed_t := 0.0
var power_t := 0.0
var scramble_t := 0.0
var skull_ticks_left := 0
var _skull_acc := 0.0

# Effet "pour la salle" (remis à zéro à chaque porte)
var weird_audio := false

# Capacités (débloquées par l'étoile, utilisables à volonté avec recharge)
var powers_unlocked: Array[int] = []
var power_cd := {}                 # Power -> secondes de recharge restantes
var weapon_mode: int = C.WeaponMode.NORMAL
var weapon_t := 0.0
var _weapon_next := 0
var accessories: Array[int] = []   # accessoire actif (0 ou 1 élément)
var gear_t := 0.0
var _gear_next := 0
var shield_charges := 0

# Historique des symboles de portes (combos)
var symbol_history: Array[int] = []


func start_run(player_pseudo: String) -> void:
	pseudo = player_pseudo
	score = 0
	level = 1
	hp = C.PLAYER_MAX_HP
	bombs = C.START_BOMBS
	ability = C.Ability.NONE
	doors_crossed = 0
	rooms_cleared = 0
	shots_fired = 0
	clicks = 0
	run_time = 0.0
	combos_found.clear()
	last_room_type = -1
	room_timer_active = false
	powers_unlocked.clear()
	_weapon_next = 0
	_gear_next = 0
	symbol_history.clear()
	_clear_effects()
	_reset_powers()
	_reset_room_effects()
	running = true
	hp_changed.emit(hp, C.PLAYER_MAX_HP)
	score_changed.emit(score)
	level_changed.emit(level)
	bombs_changed.emit(bombs)
	ability_changed.emit(ability)
	powers_changed.emit()


func _clear_effects() -> void:
	reverse_t = 0.0
	freeze_t = 0.0
	slow_t = 0.0
	speed_t = 0.0
	power_t = 0.0
	scramble_t = 0.0
	skull_ticks_left = 0
	_skull_acc = 0.0
	effects_changed.emit(get_effects())


## Coupe arme spéciale et accessoire actifs, remet les recharges à zéro.
func _reset_powers() -> void:
	for p in C.POWER_ORDER:
		power_cd[p] = 0.0
	weapon_t = 0.0
	_end_weapon()
	gear_t = 0.0
	_end_gear()


func _end_weapon() -> void:
	if weapon_mode != C.WeaponMode.NORMAL:
		weapon_mode = C.WeaponMode.NORMAL
		weapon_changed.emit(weapon_mode)


func _end_gear() -> void:
	shield_charges = 0
	if not accessories.is_empty():
		accessories.clear()
		accessories_changed.emit(accessories)


func _reset_room_effects() -> void:
	if weird_audio:
		weird_audio = false
		weird_audio_changed.emit(false)


func _process(delta: float) -> void:
	if not running:
		return
	run_time += delta

	if room_timer_active:
		room_time_left -= delta
		time_changed.emit(maxf(room_time_left, 0.0))
		if room_time_left <= 0.0:
			room_time_left = 0.0
			end_run("time")
			return

	var had_effects := _has_effects()
	reverse_t = maxf(reverse_t - delta, 0.0)
	freeze_t = maxf(freeze_t - delta, 0.0)
	slow_t = maxf(slow_t - delta, 0.0)
	speed_t = maxf(speed_t - delta, 0.0)
	power_t = maxf(power_t - delta, 0.0)
	scramble_t = maxf(scramble_t - delta, 0.0)
	_tick_powers(delta)

	# Crâne : dégâts réguliers et prévisibles (pas de mort subite, non bloqués par le bouclier)
	if skull_ticks_left > 0:
		_skull_acc += delta
		while _skull_acc >= C.SKULL_TICK_INTERVAL and skull_ticks_left > 0 and running:
			_skull_acc -= C.SKULL_TICK_INTERVAL
			skull_ticks_left -= 1
			damage(C.SKULL_DAMAGE, false)

	if had_effects or _has_effects():
		effects_changed.emit(get_effects())


# ---------------------------------------------------------------- Salles

func begin_room(room_type: int) -> void:
	room_time_left = C.room_time(room_type, level)
	plus_taken = false
	room_timer_active = true
	time_changed.emit(room_time_left)


## Points de fin de salle : 10 + secondes restantes × 2 (0 si le "+" a été pris).
## Renvoie les points réellement appliqués.
func complete_room(room_type: int) -> int:
	room_timer_active = false
	var seconds_left := floori(maxf(room_time_left, 0.0))
	var pts := C.SCORE_ROOM_BASE
	if not plus_taken:
		pts += seconds_left * C.SCORE_PER_SECOND
	rooms_cleared += 1
	last_room_type = room_type
	bombs = mini(bombs + 1, C.MAX_BOMBS)
	bombs_changed.emit(bombs)
	return add_score(pts)


func take_plus_orb() -> void:
	plus_taken = true
	add_time(C.PLUS_ORB_BONUS)
	plus_orb_taken.emit()
	_sfx("pickup")


func add_time(seconds: float) -> void:
	if not room_timer_active:
		return
	room_time_left = maxf(room_time_left + seconds, 0.0)
	time_changed.emit(room_time_left)
	var txt := ("+%ds" if seconds > 0 else "%ds") % int(seconds)
	notify.emit(txt, C.NEON_GREEN if seconds > 0 else C.NEON_RED)
	if seconds < 0:
		_sfx("penalty")
	if room_time_left <= 0.0:
		end_run("time")


## Ajoute des points. Le score ne descend pas sous 0 ; le niveau ne redescend jamais.
func add_score(points: int) -> int:
	if points == 0:
		return 0
	var before := score
	score = maxi(score + points, 0)
	score_changed.emit(score)
	var new_level := C.level_for_score(score)
	if new_level > level:
		level = new_level
		level_changed.emit(level)
	return score - before


# ---------------------------------------------------------------- PV

## absorbable = false pour les dégâts du crâne (le bouclier ne les bloque pas).
func damage(amount: int, absorbable := true) -> void:
	if not running or amount <= 0:
		return
	if absorbable and shield_charges > 0:
		shield_charges -= 1
		notify.emit("BLOQUÉ", C.NEON_CYAN)
		_sfx("shield")
		if shield_charges == 0:
			gear_t = 0.0
			_end_gear()
		return
	hp = maxi(hp - amount, 0)
	hp_changed.emit(hp, C.PLAYER_MAX_HP)
	_sfx("hit")
	if hp <= 0:
		end_run("hp")


func heal(amount: int) -> void:
	hp = mini(hp + amount, C.PLAYER_MAX_HP)
	hp_changed.emit(hp, C.PLAYER_MAX_HP)


# ---------------------------------------------------------------- Portes

## Appelé à CHAQUE porte franchie (même sans symbole) une fois la salle démarrée :
## réinitialise les effets de salle, applique le symbole, vérifie les combos.
func enter_door(symbol: int) -> void:
	doors_crossed += 1
	_reset_room_effects()
	_sfx("door")
	symbol_history.append(symbol)
	if symbol_history.size() > 6:
		symbol_history.pop_front()
	if symbol != C.DoorSymbol.NONE:
		apply_symbol(symbol)
	_check_combos()


## Les symboles ne sont jamais expliqués : seul un retour visuel/numérique est affiché.
func apply_symbol(symbol: int) -> void:
	var pts: int = C.SYMBOL_POINTS.get(symbol, 0)
	if pts > 0:
		notify.emit("%+d" % add_score(pts), C.NEON_GOLD)
	match symbol:
		C.DoorSymbol.REVERSE:
			reverse_t = C.REVERSE_DURATION
		C.DoorSymbol.HOURGLASS:
			freeze_t = C.FREEZE_DURATION
		C.DoorSymbol.SKULL:
			skull_ticks_left = C.SKULL_TICKS
			_skull_acc = 0.0
		C.DoorSymbol.STAR:
			star_reward()
		C.DoorSymbol.SOUND:
			weird_audio = true
			weird_audio_changed.emit(true)
		C.DoorSymbol.SCRAMBLE:
			scramble_t = C.SCRAMBLE_DURATION
	effects_changed.emit(get_effects())


## Combos secrets : la fin de l'historique correspond à une séquence connue.
func _check_combos() -> void:
	for combo in C.COMBOS:
		var seq: Array = combo.seq
		var n := seq.size()
		if symbol_history.size() < n:
			continue
		var offset := symbol_history.size() - n
		var match_all := true
		for i in n:
			if symbol_history[offset + i] != int(seq[i]):
				match_all = false
				break
		if not match_all:
			continue
		_trigger_combo(combo.name)
		symbol_history.clear()   # un combo consomme la séquence
		return


func _trigger_combo(combo_name: String) -> void:
	if combo_name not in combos_found:
		combos_found.append(combo_name)
	match combo_name:
		"JACKPOT":
			add_score(C.JACKPOT_POINTS)
		"MIROIR":
			reverse_t = 0.0
			scramble_t = 0.0
			add_score(C.MIRROR_POINTS)
		"WARP":
			warp_requested.emit()
		"ARSENAL":   # toutes les capacités rechargées + bombes au max + laser ×2
			for p in C.POWER_ORDER:
				power_cd[p] = 0.0
			power_t = C.POWER_DURATION
			bombs = C.MAX_BOMBS
			bombs_changed.emit(bombs)
			powers_changed.emit()
	notify.emit("COMBO %s !" % combo_name, C.NEON_VIOLET)
	_sfx("combo")
	combo_triggered.emit(combo_name)
	effects_changed.emit(get_effects())


## Étoile : débloque la capacité suivante (téléport, puis arme, puis équipement) ;
## une fois les trois acquises, donne un bonus à usage unique (bouton SPÉ).
func star_reward() -> void:
	for p in C.POWER_ORDER:
		if p not in powers_unlocked:
			powers_unlocked.append(p)
			power_cd[p] = 0.0
			notify.emit("NOUVEAU : " + C.POWER_NAMES[p], C.NEON_VIOLET)
			_sfx("pickup")
			powers_changed.emit()
			return
	grant_random_ability()


func grant_random_ability() -> void:
	var pool := [C.Ability.SPEED, C.Ability.EXTRA_BOMB, C.Ability.HEAL, C.Ability.POWER]
	ability = pool[randi() % pool.size()]
	ability_changed.emit(ability)


func has_power(p: int) -> bool:
	return p in powers_unlocked


func power_ready(p: int) -> bool:
	return running and has_power(p) and float(power_cd.get(p, 0.0)) <= 0.0


## Fraction de recharge restante (1 = vient d'être utilisée, 0 = prête) pour le HUD.
func power_cd_ratio(p: int) -> float:
	return clampf(float(power_cd.get(p, 0.0)) / float(C.POWER_COOLDOWN[p]), 0.0, 1.0)


## Arme / équipement. Le téléport passe par la salle (use_teleport) car il dépend
## de la grille. Chaque activation passe au mode suivant du cycle.
## Renvoie true si la capacité a été utilisée.
func use_power(p: int) -> bool:
	if not power_ready(p):
		return false
	match p:
		C.Power.WEAPON:
			weapon_mode = C.WEAPON_CYCLE[_weapon_next]
			_weapon_next = (_weapon_next + 1) % C.WEAPON_CYCLE.size()
			weapon_t = C.WEAPON_DURATION
			weapon_changed.emit(weapon_mode)
			notify.emit("ARME " + C.WEAPON_NAMES[weapon_mode], C.NEON_GOLD)
		C.Power.GEAR:
			var acc: int = C.GEAR_CYCLE[_gear_next]
			_gear_next = (_gear_next + 1) % C.GEAR_CYCLE.size()
			accessories.clear()
			accessories.append(acc)
			shield_charges = 1 if acc == C.Accessory.SHIELD else 0
			gear_t = C.GEAR_DURATION
			accessories_changed.emit(accessories)
			notify.emit(C.ACCESSORY_NAMES[acc], C.NEON_GREEN)
		C.Power.TELEPORT:
			pass   # le déplacement est fait par l'appelant (salle)
	power_cd[p] = C.POWER_COOLDOWN[p]
	_sfx("pickup")
	powers_changed.emit()
	return true


func _tick_powers(delta: float) -> void:
	var ended := false
	for p in power_cd:
		if power_cd[p] > 0.0:
			power_cd[p] = maxf(power_cd[p] - delta, 0.0)
			ended = ended or power_cd[p] == 0.0
	if weapon_t > 0.0:
		weapon_t = maxf(weapon_t - delta, 0.0)
		if weapon_t == 0.0:
			_end_weapon()
	if gear_t > 0.0:
		gear_t = maxf(gear_t - delta, 0.0)
		if gear_t == 0.0:
			_end_gear()
	if ended:
		powers_changed.emit()


func has_accessory(acc: int) -> bool:
	return acc in accessories


func use_ability() -> void:
	if not running or ability == C.Ability.NONE:
		return
	match ability:
		C.Ability.SPEED:
			speed_t = C.SPEED_DURATION
		C.Ability.EXTRA_BOMB:
			bombs = mini(bombs + C.EXTRA_BOMBS, C.MAX_BOMBS)
			bombs_changed.emit(bombs)
		C.Ability.HEAL:
			heal(C.HEAL_AMOUNT)
		C.Ability.POWER:
			power_t = C.POWER_DURATION
	ability = C.Ability.NONE
	ability_changed.emit(ability)
	_sfx("pickup")
	effects_changed.emit(get_effects())


func consume_bomb() -> bool:
	if bombs <= 0:
		return false
	bombs -= 1
	bombs_changed.emit(bombs)
	return true


func apply_slow(duration: float) -> void:
	slow_t = maxf(slow_t, duration)


func register_click() -> void:
	if running:
		clicks += 1


# ---------------------------------------------------------------- Lecture des effets

func is_frozen() -> bool:
	return freeze_t > 0.0

func input_reversed() -> bool:
	return reverse_t > 0.0

func input_scrambled() -> bool:
	return scramble_t > 0.0

func speed_multiplier() -> float:
	var m := 1.0
	if speed_t > 0.0:
		m *= C.SPEED_MULT
	if slow_t > 0.0:
		m *= C.SLOW_MULT
	if has_accessory(C.Accessory.BOOTS):
		m *= C.BOOTS_MULT
	return m

func beam_power() -> float:
	var p := C.POWER_MULT if power_t > 0.0 else 1.0
	if weapon_mode == C.WeaponMode.SHORT:
		p *= C.SHORT_POWER
	return p

func beam_range() -> float:
	var r := C.SHORT_RANGE if weapon_mode == C.WeaponMode.SHORT else C.BEAM_RANGE
	if has_accessory(C.Accessory.SCOPE):
		r *= C.SCOPE_RANGE_MULT
	return r

func _has_effects() -> bool:
	return reverse_t > 0 or freeze_t > 0 or slow_t > 0 or speed_t > 0 or power_t > 0 \
		or skull_ticks_left > 0 or scramble_t > 0 or weapon_t > 0 or gear_t > 0

func get_effects() -> Dictionary:
	return {
		"reverse": reverse_t, "freeze": freeze_t, "slow": slow_t,
		"speed": speed_t, "power": power_t, "skull": float(skull_ticks_left),
		"scramble": scramble_t, "weapon": weapon_t, "gear": gear_t,
	}


func end_run(reason: String) -> void:
	if not running:
		return
	running = false
	room_timer_active = false
	_clear_effects()
	_reset_powers()
	_reset_room_effects()
	_sfx("game_over")
	run_over.emit(reason)


## Son via l'autoload AudioManager si présent (absent dans les tests headless).
func _sfx(sound: String) -> void:
	if is_inside_tree():
		var am := get_node_or_null("/root/AudioManager")
		if am:
			am.play(sound)


func get_run_summary() -> Dictionary:
	return {
		"pseudo": pseudo,
		"score": score,
		"doors": doors_crossed,
		"rooms": rooms_cleared,
		"shots": shots_fired,
		"clicks": clicks,
		"survival_time": snappedf(run_time, 0.1),
		"level": level,
		"combos": combos_found.size(),
	}
