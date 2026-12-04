class_name Crossroads
extends Node3D
## Carrefour entre deux salles (minuteur en pause) : intersection en "+".
## Le joueur arrive par le couloir du bas ; une porte à GAUCHE, une à DROITE, une
## DEVANT, chacune au fond d'une niche. Murs hauts (3 m, réalistes) sauf la moitié
## proche de la caméra, abaissée ("cutaway") pour ne jamais cacher le joueur.
##
## Grille 9 × 11 tuiles (centre du carrefour = tuile (4, 4)) :
##   bras gauche-droite : lignes 3..5, colonnes 2..6 ; bras avant + couloir d'arrivée :
##   colonnes 3..5, lignes 2..9 ; niches de portes : (1,4) (7,4) (4,1).

signal door_chosen(room_type: int, symbol: int)

const C = preload("res://scripts/core/game_config.gd")
const REVEAL_TYPES := false   # true = afficher le type de salle (mode debug)
const CENTER := Vector2i(4, 4)
const WALL_H := 3.0
const CUT_H := 0.6
## [cellule de la porte, orientation (la face avant regarde le centre)]
const DOOR_SLOTS := [
	[Vector2i(1, 4), PI / 2],     # gauche
	[Vector2i(4, 1), 0.0],        # devant
	[Vector2i(7, 4), -PI / 2],    # droite
]

var player: Player
var grid: MazeGrid            # lue par la minimap
var _choices: Array[Dictionary] = []


func setup(p_player: Player, choices: Array[Dictionary]) -> Crossroads:
	player = p_player
	_choices = choices
	return self


func camera_profile() -> String:
	return "crossroads"


## Cadrage fixe centré sur l'intersection (les 3 portes restent à l'écran).
func camera_focus() -> Vector3:
	return grid.cell_to_world(CENTER) + Vector3(0, 0, -1.5)


func start() -> void:
	grid = MazeGrid.new(4, 5)   # 9 × 11 tuiles, tout plein au départ
	for y in grid.h:
		for x in grid.w:
			var open := (absi(y - CENTER.y) <= 1 and x >= 2 and x <= 6) \
				or (absi(x - CENTER.x) <= 1 and y >= 2 and y <= 9)
			if open:
				grid.set_at(Vector2i(x, y), MazeGrid.OPEN)
	for slot in DOOR_SLOTS:
		grid.set_at(slot[0], MazeGrid.OPEN)
	_build_geometry()
	# Joueur placé AVANT les portes : sa position de la salle précédente ne doit
	# jamais chevaucher une zone de porte.
	player.place_at(grid.cell_to_world(Vector2i(CENTER.x, 6)))

	var n := mini(_choices.size(), DOOR_SLOTS.size())
	for i in n:
		var ch: Dictionary = _choices[i]
		var door := Door.new().setup(ch.type, ch.symbol, false, REVEAL_TYPES,
				ch.get("hidden", false), ch.get("cycle", []))
		door.rotation.y = DOOR_SLOTS[i][1]   # AVANT add_child : le symbole se cale face caméra
		# Reculée contre le mur du fond de la niche
		door.position = grid.cell_to_world(DOOR_SLOTS[i][0]) - Basis(Vector3.UP, DOOR_SLOTS[i][1]) * Vector3(0, 0, 0.75)
		add_child(door)
		door.entered.connect(_on_door_entered)
		_door_light(door)
		if REVEAL_TYPES:
			var l := Label3D.new()
			l.text = C.ROOM_NAMES[ch.type]
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.position = Vector3(0, 4.2, 0)
			door.add_child(l)

	player.room = self
	player.facing = Vector3.FORWARD
	player.active = true


func _build_geometry() -> void:
	MazeBuilder.build_floor(self, grid)
	var tall: Array[Vector2i] = []
	var low: Array[Vector2i] = []
	for y in grid.h:
		for x in grid.w:
			var c := Vector2i(x, y)
			if grid.get_at(c) != MazeGrid.SOLID:
				continue
			if y > CENTER.y + 1:
				low.append(c)    # moitié côté caméra : abaissée
			else:
				tall.append(c)
	MazeBuilder.build_wall_batch(self, grid, tall, "boundary", WALL_H)
	MazeBuilder.build_wall_batch(self, grid, low, "boundary", CUT_H)
	# Tubes néon de l'arène sur les murs hauts (rose en haut, cyan à mi-hauteur)
	ArenaStyle.neon_strips(self, grid, tall, 2.3, ArenaStyle.NEON_PINK)
	ArenaStyle.neon_strips(self, grid, tall, 1.2, ArenaStyle.NEON_TUBE, 0.03)


## Halo coloré de la porte sur le sol du bras (couleur = symbole).
func _door_light(door: Door) -> void:
	var l := OmniLight3D.new()
	l.light_color = door._state_color()
	l.light_energy = 2.0
	l.omni_range = 4.5
	l.shadow_enabled = false
	add_child(l)
	l.position = door.position + door.basis * Vector3(0, 2.0, 1.4)


func _on_door_entered(door: Door) -> void:
	player.active = false
	Fx.burst(self, door.global_position + Vector3.UP, C.NEON_CYAN, 20)
	door_chosen.emit(door.room_type, door.symbol)
