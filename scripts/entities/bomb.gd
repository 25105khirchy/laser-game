class_name Bomb
extends Node3D
## Bombe à mèche de 3 s. Zone d'explosion = Area3D sphérique (rayon BOMB_RADIUS).
## Synchronisation avec le labyrinthe mouvant (voir ShiftingMazeRoom) :
##  - la case de la bombe est "protégée" : aucun mur ne peut y apparaître ;
##  - si l'explosion tombe dans la fenêtre du changement, celui-ci est différé ;
##  - à l'explosion on attend une frame physique pour que la liste des corps
##    chevauchants reflète la disposition ACTUELLE des murs, puis on ne détruit
##    que les murs encore levés (is_breakable()).

signal exploded(bomb: Bomb)

const C = preload("res://scripts/core/game_config.gd")

var cell := Vector2i.ZERO
var fuse := C.BOMB_FUSE
var _area: Area3D
var _model: Node3D
var _ring: MeshInstance3D
var _detonating := false


func _ready() -> void:
	add_to_group("bomb")
	_model = AssetLib.model("bomb", AssetLib.sphere(0.35, 10), C.NEON_RED, 1.5)
	_model.position.y = 0.4
	add_child(_model)

	# Indicateur au sol de la zone dangereuse (le joueur doit en sortir)
	_ring = MeshInstance3D.new()
	_ring.mesh = AssetLib.cylinder(C.BOMB_RADIUS, 0.02, 24)
	var mat := AssetLib.neon_material(C.NEON_RED, 0.6, true).duplicate() as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a = 0.18
	_ring.material_override = mat
	_ring.position.y = 0.03
	add_child(_ring)

	_area = Area3D.new()
	_area.monitorable = false
	_area.collision_layer = 0
	_area.collision_mask = C.L_WORLD | C.L_BREAKABLE | C.L_PLAYER | C.L_ENEMY
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = C.BOMB_RADIUS
	cs.shape = sph
	cs.position.y = C.BEAM_HEIGHT
	_area.add_child(cs)
	add_child(_area)


func time_left() -> float:
	return fuse


func _process(delta: float) -> void:
	if _detonating:
		return
	fuse -= delta
	var freq := lerpf(4.0, 16.0, 1.0 - fuse / C.BOMB_FUSE)
	_model.scale = Vector3.ONE * (1.0 + 0.15 * sin(Time.get_ticks_msec() * 0.001 * freq))
	if fuse <= 0.0:
		_detonating = true   # l'explosion est résolue 2 frames physiques plus tard


var _settle_frames := 2

func _physics_process(_delta: float) -> void:
	if not _detonating:
		return
	# Attente de 2 frames physiques : les chevauchements de l'Area3D reflètent
	# alors la disposition ACTUELLE des murs (labyrinthe mouvant).
	_settle_frames -= 1
	if _settle_frames <= 0:
		set_physics_process(false)
		_detonate()


func _detonate() -> void:
	var destroyed := 0
	var hit_enemy := false
	var touched_solid := false
	for body in _area.get_overlapping_bodies():
		if body is Player:
			GameState.damage(C.BOMB_DAMAGE)
		elif body is Enemy:
			body.take_blast(C.BOMB_DAMAGE)
			hit_enemy = true
		elif body.has_method("is_breakable") and body.is_breakable():
			body.explode()
			destroyed += 1
		elif body.is_in_group("solid_wall"):
			touched_solid = true
	# Outil de destruction utilisé contre un mur incassable uniquement -> pénalité
	if destroyed == 0 and not hit_enemy and touched_solid:
		GameState.add_time(-C.BOMB_SOLID_PENALTY)
	Fx.burst(get_parent(), global_position + Vector3.UP, C.NEON_GOLD, 24)
	AudioManager.play("explosion")
	exploded.emit(self)
	queue_free()
