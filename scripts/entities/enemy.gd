class_name Enemy
extends CharacterBody3D
## Ennemi générique. IA : BFS sur la MazeGrid de la salle (recalculée toutes les 0.4 s,
## donc compatible avec le labyrinthe mouvant), puis steering vers la case suivante.
## "weak" = ennemi faible du labyrinthe mouvant : ralentit le joueur, lent à abattre.
## "shooter" = bot qui se déplace ET tire : s'arrête à portée avec ligne de vue et
##             lance des projectiles esquivables.

signal died(enemy: Enemy)

const C = preload("res://scripts/core/game_config.gd")
const REPATH := 0.4
const ATTACK_RANGE := 0.95
const ATTACK_COOLDOWN := 1.0

var room: Node = null   # RoomBase : fournit grid, player
var max_hp := 0.8       # en secondes de laser
var hp := 0.8
var speed := 3.0
var contact_damage := 1
var slow_on_hit := 0.0
var color := C.NEON_RED
var shooter := false
var _shoot_t := 1.0

var _path: Array[Vector2i] = []
var _repath_t := 0.0
var _attack_t := 0.0
var _flash_t := 0.0
var _model: Node3D
var _dead := false


static func make(kind: String, level: int) -> Enemy:
	var e := Enemy.new()
	if kind == "shooter":
		e.max_hp = 0.9
		e.speed = 2.2
		e.contact_damage = 1
		e.shooter = true
		e.color = Color("ff8a1f")
	elif kind == "weak":
		e.max_hp = 1.6
		e.speed = 2.0
		e.contact_damage = 0
		e.slow_on_hit = 2.0
		e.color = C.NEON_VIOLET
	else:
		e.max_hp = 0.6 + 0.08 * mini(level, 10)
		e.speed = C.enemy_speed(level)
		e.contact_damage = 1
		e.color = C.NEON_RED
	e.hp = e.max_hp
	return e


func _ready() -> void:
	add_to_group("enemy")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = C.L_ENEMY
	collision_mask = C.L_WORLD | C.L_BREAKABLE
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.45
	cs.shape = sph
	cs.position.y = C.BEAM_HEIGHT
	add_child(cs)
	var model_name := "enemy_shooter" if shooter else ("enemy_weak" if slow_on_hit > 0.0 else "enemy")
	# Mini-monstre Blender (origine au sol, regarde -Z) ; sphère néon en secours
	_model = AssetLib.model(model_name, AssetLib.sphere(0.45, 8), color, 2.2)
	if _model is MeshInstance3D:
		_model.position.y = C.BEAM_HEIGHT
	add_child(_model)
	_repath_t = randf() * REPATH


func _physics_process(delta: float) -> void:
	if _dead or room == null or not GameState.running:
		return
	var player: Node3D = room.player
	if player == null:
		return
	_attack_t -= delta
	_repath_t -= delta
	var grid: MazeGrid = room.grid
	if _repath_t <= 0.0:
		_repath_t = REPATH
		_path = grid.find_path(grid.world_to_cell(global_position), grid.world_to_cell(player.global_position))

	var dist := global_position.distance_to(player.global_position)
	if shooter:
		_shoot_t -= delta
		if dist <= C.SHOOTER_RANGE and dist > 0.3 and _has_line_of_sight(player):
			if _shoot_t <= 0.0:
				_shoot_t = C.SHOOTER_COOLDOWN
				_fire_at(player)
			look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z), Vector3.UP)
			_update_flash(delta)
			return   # reste en place pour viser

	var target := player.global_position
	if not _path.is_empty():
		target = grid.cell_to_world(_path[0])
		if Vector2(target.x - global_position.x, target.z - global_position.z).length() < 0.25:
			_path.pop_front()
	var to := target - global_position
	to.y = 0.0
	velocity = to.normalized() * speed if to.length() > 0.05 else Vector3.ZERO
	move_and_slide()
	global_position.y = 0.0

	dist = global_position.distance_to(player.global_position)
	if dist < ATTACK_RANGE and _attack_t <= 0.0:
		_attack_t = ATTACK_COOLDOWN
		GameState.damage(contact_damage)
		if slow_on_hit > 0.0:
			GameState.apply_slow(slow_on_hit)

	# Se tourne vers sa direction de marche + dandinement
	if velocity.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-velocity.x, -velocity.z), 1.0 - exp(-10.0 * delta))
		var t := Time.get_ticks_msec() * 0.012
		_model.rotation.z = sin(t) * 0.12
		_model.position.y = absf(sin(t)) * 0.06
	_update_flash(delta)


func _update_flash(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
		_model.scale = Vector3.ONE * (1.0 + _flash_t)
	else:
		_model.scale = Vector3.ONE


func _has_line_of_sight(target: Node3D) -> bool:
	var from := global_position + Vector3.UP * C.BEAM_HEIGHT
	var to := target.global_position + Vector3.UP * C.BEAM_HEIGHT
	var q := PhysicsRayQueryParameters3D.create(from, to, C.L_WORLD | C.L_BREAKABLE, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _fire_at(target: Node3D) -> void:
	var p := Projectile.new()
	var dir := target.global_position - global_position
	dir.y = 0.0
	p.direction = dir.normalized()
	get_parent().add_child(p)
	p.global_position = global_position + Vector3.UP * C.BEAM_HEIGHT + p.direction * 0.6
	AudioManager.play("shoot")


func apply_beam(amount: float) -> void:
	_hurt(amount)


func take_blast(_damage: int) -> void:
	_hurt(max_hp)


func _hurt(amount: float) -> void:
	if _dead:
		return
	hp -= amount
	_flash_t = 0.15
	if hp <= 0.0:
		_dead = true
		Fx.burst(get_parent(), global_position + Vector3.UP, color, 14)
		AudioManager.play("explosion", 0.3)
		died.emit(self)
		queue_free()
