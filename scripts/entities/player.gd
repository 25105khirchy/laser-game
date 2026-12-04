class_name Player
extends CharacterBody3D
## Joueur vue 2.5D : déplacement sur le plan XZ, laser continu avec aide à la visée,
## capacités (téléport / arme / équipement), accessoires visibles, bombes alignées sur
## la grille. Persiste entre les salles.

signal laser_hit_solid

const C = preload("res://scripts/core/game_config.gd")
const RADIUS := 0.4
const AIM_ASSIST_ANGLE := 0.61   # ~35°
const TARGET_GROUPS := ["enemy", "badge"]

var room: Node = null          # RoomBase courante (ou Crossroads)
var active := false
var facing := Vector3.FORWARD

var _model: Node3D
var _beams: Array[Node3D] = []   # pivots (un par rayon : jusqu'à 3 en mode TRIPLE)
var _acc_root: Node3D
var _was_firing := false
var _solid_timer := 0.0
var _hit_solid_this_press := false
var _blink_t := 0.0
var _last_hp := C.PLAYER_MAX_HP
var _anim: AnimationPlayer = null   # animations du modèle Blender (Idle, Run, Interact…)


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = C.L_PLAYER
	collision_mask = C.L_WORLD | C.L_BREAKABLE
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
	cap.height = 1.6
	cs.shape = cap
	cs.position.y = 0.8
	add_child(cs)

	_model = AssetLib.model("player", AssetLib.cylinder(RADIUS, 1.6, 10), C.NEON_GREEN, 2.0)
	if _model is MeshInstance3D:
		_model.position.y = 0.8
		var visor := MeshInstance3D.new()   # repère d'orientation pour le mesh de secours
		visor.mesh = AssetLib.box(Vector3(0.5, 0.15, 0.2))
		visor.material_override = AssetLib.neon_material(C.NEON_GOLD, 3.0, true)
		visor.position = Vector3(0, 0.45, -RADIUS)
		_model.add_child(visor)
	add_child(_model)
	_setup_animations()
	if not (_model is MeshInstance3D):
		# Halo néon au sol : le personnage reste repérable vu d'en haut dans les salles sombres.
		var halo := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.46
		ring.outer_radius = 0.56
		ring.rings = 32
		ring.ring_segments = 6
		halo.mesh = ring
		halo.scale = Vector3(1.0, 0.15, 1.0)
		halo.position.y = 0.03
		halo.material_override = AssetLib.neon_material(C.NEON_GREEN, 3.0, true)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(halo)

	for i in 3:
		var pivot := Node3D.new()
		pivot.position.y = C.BEAM_HEIGHT
		var mi := MeshInstance3D.new()
		mi.mesh = AssetLib.box(Vector3(0.08, 0.08, 1.0))
		mi.material_override = AssetLib.neon_material(C.NEON_RED, 4.0, true)
		pivot.add_child(mi)
		pivot.visible = false
		add_child(pivot)
		_beams.append(pivot)

	_acc_root = Node3D.new()
	add_child(_acc_root)

	PlayerInput.bomb_pressed.connect(_on_bomb_pressed)
	PlayerInput.ability_pressed.connect(_on_ability_pressed)
	PlayerInput.power_pressed.connect(_on_power_pressed)
	GameState.hp_changed.connect(_on_hp_changed)
	GameState.weapon_changed.connect(_on_weapon_changed)
	GameState.accessories_changed.connect(_on_accessories_changed)


func place_at(pos: Vector3) -> void:
	global_position = Vector3(pos.x, 0.0, pos.z)
	velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if not active or not GameState.running:
		velocity = Vector3.ZERO
		_hide_beams(0)
		if _was_firing:
			AudioManager.set_laser(false)
		_was_firing = false
		_play("Idle")
		return

	var input := PlayerInput.get_move()
	if GameState.input_reversed():
		input = -input
	if GameState.input_scrambled():
		input = Vector2(-input.y, input.x)   # "commandes perdues" : rotation de 90°
	var dir := Vector3(input.x, 0.0, input.y)
	if GameState.is_frozen():
		dir = Vector3.ZERO
	velocity = dir * C.PLAYER_SPEED * GameState.speed_multiplier()
	move_and_slide()
	global_position.y = 0.0
	if dir.length_squared() > 0.01:
		facing = dir.normalized()

	_update_laser(delta)
	_update_visuals(delta)


# ------------------------------------------------------------------ Laser

func _update_laser(delta: float) -> void:
	var firing := PlayerInput.is_fire_held() and not GameState.is_frozen()
	if firing and not _was_firing:
		GameState.shots_fired += 1
		_hit_solid_this_press = false
		_solid_timer = 0.0
	if firing != _was_firing:
		AudioManager.set_laser(firing)
	_was_firing = firing
	if not firing:
		_hide_beams(0)
		return

	var aim := _aim_direction()
	rotation.y = atan2(-aim.x, -aim.z)
	var from := global_position + Vector3.UP * C.BEAM_HEIGHT
	var angles: Array[float] = [0.0]
	if GameState.weapon_mode == C.WeaponMode.TRIPLE:
		angles = [0.0, -C.TRIPLE_SPREAD, C.TRIPLE_SPREAD]
	var beam_range := GameState.beam_range()
	var dmg := delta * GameState.beam_power()
	for i in angles.size():
		var dir := aim.rotated(Vector3.UP, angles[i])
		var length := _cast_beam(from, dir, beam_range, dmg, delta, i == 0)
		var pivot := _beams[i]
		pivot.visible = true
		pivot.rotation.y = angles[i]
		var mi := pivot.get_child(0) as MeshInstance3D
		mi.scale = Vector3(1, 1, length)
		mi.position = Vector3(0, 0, -length * 0.5)
	_hide_beams(angles.size())


## Lance un rayon. Mode PERÇANT : traverse jusqu'à PIERCE_MAX_HITS cibles
## (ennemis/badges) mais s'arrête toujours sur un mur. Seul le rayon central
## déclenche la pénalité "mur incassable". Renvoie la longueur visible du rayon.
func _cast_beam(from: Vector3, dir: Vector3, beam_range: float, dmg: float, delta: float, central: bool) -> float:
	var exclude: Array[RID] = [get_rid()]
	var max_hits := C.PIERCE_MAX_HITS if GameState.weapon_mode == C.WeaponMode.PIERCE else 1
	var hits := 0
	var space := get_world_3d().direct_space_state
	while true:
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * beam_range,
				C.L_WORLD | C.L_BREAKABLE | C.L_ENEMY | C.L_BADGE, exclude)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return beam_range
		var dist := from.distance_to(hit.position)
		var col := hit.collider as Node
		if col == null:
			return dist
		if col.is_in_group("solid_wall"):
			if central:
				_on_beam_solid(delta, hit.position)
			return dist
		if not col.has_method("apply_beam"):
			return dist   # bordure neutre
		col.apply_beam(dmg)
		if central:
			_solid_timer = 0.0
		var is_target := col.is_in_group("enemy") or col.is_in_group("badge")
		hits += 1
		if not is_target or hits >= max_hits:
			return dist
		exclude.append(hit.rid)
	return beam_range


func _hide_beams(from_index: int) -> void:
	for i in range(from_index, _beams.size()):
		_beams[i].visible = false


## Tir sur mur incassable : pénalité immédiate puis répétée tant que le laser y reste.
func _on_beam_solid(delta: float, at: Vector3) -> void:
	if not _hit_solid_this_press:
		_hit_solid_this_press = true
		_solid_timer = 0.0
		_penalize(at)
		return
	_solid_timer += delta
	if _solid_timer >= C.SOLID_HIT_REPEAT:
		_solid_timer = 0.0
		_penalize(at)


func _penalize(at: Vector3) -> void:
	GameState.add_time(-C.SOLID_HIT_PENALTY)
	Fx.floating_text(get_parent(), at, "-%ds" % int(C.SOLID_HIT_PENALTY), C.NEON_RED)
	laser_hit_solid.emit()


## Aide à la visée mobile : vise la cible la plus proche dans un cône (élargi par le viseur).
func _aim_direction() -> Vector3:
	var cone := AIM_ASSIST_ANGLE * (1.4 if GameState.has_accessory(C.Accessory.SCOPE) else 1.0)
	var max_d := GameState.beam_range()
	var best: Node3D = null
	var best_score := INF
	for group in TARGET_GROUPS:
		for n in get_tree().get_nodes_in_group(group):
			var t := n as Node3D
			if t == null:
				continue
			var to_t := t.global_position - global_position
			to_t.y = 0.0
			var d := to_t.length()
			if d > max_d or d < 0.01:
				continue
			var ang := facing.angle_to(to_t / d)
			if ang > cone:
				continue
			var s := d * (1.0 + ang)
			if s < best_score:
				best_score = s
				best = t
	if best:
		var v := best.global_position - global_position
		v.y = 0.0
		return v.normalized()
	return facing


func _on_weapon_changed(mode: int) -> void:
	var colors := {
		C.WeaponMode.NORMAL: C.NEON_RED, C.WeaponMode.TRIPLE: C.NEON_GOLD,
		C.WeaponMode.PIERCE: C.NEON_CYAN, C.WeaponMode.SHORT: C.NEON_VIOLET,
	}
	var width := 0.16 if mode == C.WeaponMode.SHORT else 0.08
	for pivot in _beams:
		var mi := pivot.get_child(0) as MeshInstance3D
		mi.material_override = AssetLib.neon_material(colors.get(mode, C.NEON_RED), 4.0, true)
		mi.mesh = AssetLib.box(Vector3(width, width, 1.0))


# ------------------------------------------------------------------ Accessoires

func _on_accessories_changed(list: Array) -> void:
	for child in _acc_root.get_children():
		child.queue_free()
	for acc in list:
		var node: Node3D
		match acc:
			C.Accessory.SHIELD:
				node = AssetLib.model("acc_shield", AssetLib.cylinder(0.75, 0.04, 20), C.NEON_CYAN, 1.2)
				node.position.y = 0.9
			C.Accessory.BOOTS:
				node = AssetLib.model("acc_boots", AssetLib.box(Vector3(0.7, 0.15, 0.35)), C.NEON_GOLD, 2.5)
				node.position.y = 0.08
			C.Accessory.SCOPE:
				node = AssetLib.model("acc_scope", AssetLib.box(Vector3(0.08, 0.5, 0.08)), C.NEON_RED, 3.0)
				node.position = Vector3(0.2, 1.85, 0)
		if node:
			_acc_root.add_child(node)


# ------------------------------------------------------------------ Bombes

func _on_bomb_pressed() -> void:
	if not active or not GameState.running or room == null:
		return
	if not room.has_method("place_bomb"):
		return
	if GameState.bombs <= 0:
		return
	if room.place_bomb(global_position):
		GameState.consume_bomb()


func _on_ability_pressed() -> void:
	if active:
		GameState.use_ability()


## Capacités à volonté. Le téléport dépend de la grille : il passe par la salle
## (indisponible au carrefour, qui n'a pas de labyrinthe).
func _on_power_pressed(p: int) -> void:
	if not active or not GameState.power_ready(p):
		return
	if p == C.Power.TELEPORT:
		if room and room.has_method("use_teleport"):
			room.use_teleport()
	else:
		GameState.use_power(p)


# ------------------------------------------------------------------ Visuel

## Les cycles (repos, marche, course) bouclent ; les autres se jouent une fois.
func _setup_animations() -> void:
	var found := _model.find_children("*", "AnimationPlayer", true, false)
	if found.is_empty():
		return
	_anim = found[0]
	for name in ["Idle", "Walk", "Run"]:
		if _anim.has_animation(name):
			_anim.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	_play("Idle")


func _play(anim_name: String, blend := 0.15) -> void:
	if _anim and _anim.has_animation(anim_name) and _anim.current_animation != anim_name:
		_anim.play(anim_name, blend)


func _update_animation() -> void:
	if _anim == null:
		return
	if _was_firing:
		_play("Interact", 0.1)   # bras tendu : vise avec le laser
		# Tir prolongé : on reste sur la partie « bras tendu » (0,4 s → 1,25 s).
		if _anim.current_animation == "Interact" and _anim.current_animation_position > 1.25:
			_anim.seek(0.42)
	elif velocity.length_squared() > 0.25:
		_play("Run")
	else:
		_play("Idle")


func _update_visuals(delta: float) -> void:
	_update_animation()
	if not _was_firing:
		rotation.y = lerp_angle(rotation.y, atan2(-facing.x, -facing.z), 1.0 - exp(-14.0 * delta))
	if _blink_t > 0.0:
		_blink_t -= delta
		_model.visible = fmod(_blink_t, 0.12) > 0.06
	else:
		_model.visible = true


func _on_hp_changed(hp: int, _max: int) -> void:
	if hp < _last_hp:
		_blink_t = 0.5
	_last_hp = hp
