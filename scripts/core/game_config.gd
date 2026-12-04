class_name GameConfig
extends RefCounted
## Toutes les constantes d'équilibrage au même endroit (game design centralisé).

enum RoomType { PUZZLE, ENEMIES, SHIFTING, BADGES }
enum DoorSymbol {
	NONE, REVERSE, HOURGLASS, SKULL,
	STAR,            # débloque la capacité suivante (téléport, arme, équipement)
	SOUND,           # sons surprenants (musique déformée + bruitages farfelus)
	SCRAMBLE,        # "perdre les commandes" : joystick tourné de 90°
}
enum Ability { NONE, SPEED, EXTRA_BOMB, HEAL, POWER }
## Capacités du joueur, utilisables à volonté (avec recharge), débloquées par l'étoile.
enum Power { TELEPORT, WEAPON, GEAR }
enum WeaponMode { NORMAL, TRIPLE, PIERCE, SHORT }
enum Accessory { SHIELD, BOOTS, SCOPE }

const POWER_ORDER := [Power.TELEPORT, Power.WEAPON, Power.GEAR]
const POWER_NAMES := {Power.TELEPORT: "TÉLÉPORT", Power.WEAPON: "ARME", Power.GEAR: "ÉQUIPEMENT"}
const POWER_COOLDOWN := {Power.TELEPORT: 10.0, Power.WEAPON: 16.0, Power.GEAR: 15.0}
const TELEPORT_TILES := 3            # saut en avant (traverse les murs), en tuiles
const WEAPON_DURATION := 8.0         # durée d'une arme spéciale
const GEAR_DURATION := 6.0           # durée d'un accessoire
const WEAPON_CYCLE := [WeaponMode.TRIPLE, WeaponMode.PIERCE, WeaponMode.SHORT]
const GEAR_CYCLE := [Accessory.SHIELD, Accessory.BOOTS, Accessory.SCOPE]

const WEAPON_NAMES := {
	WeaponMode.NORMAL: "", WeaponMode.TRIPLE: "TRIPLE",
	WeaponMode.PIERCE: "PERÇANT", WeaponMode.SHORT: "COURT x2.5",
}
## Une couleur distincte par symbole : reconnaissable avant même la forme.
const SYMBOL_COLORS := {
	DoorSymbol.REVERSE: Color("27e1ff"),
	DoorSymbol.HOURGLASS: Color("ffd100"),
	DoorSymbol.SKULL: Color("ff2e4d"),
	DoorSymbol.STAR: Color("b45cff"),
	DoorSymbol.SOUND: Color("ff4fd8"),
	DoorSymbol.SCRAMBLE: Color("ff8a1f"),
}
const ACCESSORY_NAMES := {
	Accessory.SHIELD: "BOUCLIER", Accessory.BOOTS: "BOTTES", Accessory.SCOPE: "VISEUR",
}

# --- Combos secrets : suite de portes consécutives -> effet spécial ---
const COMBOS := [
	{"name": "JACKPOT", "seq": [DoorSymbol.HOURGLASS, DoorSymbol.SKULL, DoorSymbol.STAR]},
	{"name": "MIROIR", "seq": [DoorSymbol.REVERSE, DoorSymbol.SCRAMBLE]},
	{"name": "WARP", "seq": [DoorSymbol.SOUND, DoorSymbol.REVERSE]},
	{"name": "ARSENAL", "seq": [DoorSymbol.STAR, DoorSymbol.STAR]},
]
const JACKPOT_POINTS := 50
const MIRROR_POINTS := 20

const ROOM_NAMES := {
	# Les quatre ailes du Musée de l'Humanité 2046 (thème du défi national).
	RoomType.PUZZLE: "Technologie · énigmes",
	RoomType.ENEMIES: "Santé · virus",
	RoomType.SHIFTING: "Espace · mouvant",
	RoomType.BADGES: "Énergie · badges",
}

# --- Identité visuelle (nuit / laser, inspirée du vert-or-rouge national) ---
const COLOR_BG := Color("05070c")
const COLOR_PANEL := Color("0b1220")
const NEON_GREEN := Color("00ff9c")
const NEON_GOLD := Color("ffd100")
const NEON_RED := Color("ff2e4d")
const NEON_CYAN := Color("27e1ff")
const NEON_VIOLET := Color("b45cff")
const WALL_COLOR := Color("1a7f6a")

# --- Couches de collision (bits) ---
const L_WORLD := 1        # murs solides + bordures
const L_BREAKABLE := 2    # murs cassables
const L_PLAYER := 4
const L_ENEMY := 8
const L_BADGE := 16
const L_PICKUP := 32

# --- Grille ---
const TILE := 2.0
const WALL_HEIGHT := 1.4       # murs bas : la caméra inclinée voit toujours le joueur
const BEAM_HEIGHT := 1.0

# --- Score ---
const SCORE_ROOM_BASE := 10
const SCORE_PER_SECOND := 2
const SYMBOL_POINTS := {
	DoorSymbol.NONE: 0,
	DoorSymbol.REVERSE: 3,
	DoorSymbol.HOURGLASS: 4,
	DoorSymbol.SKULL: 6,
	DoorSymbol.STAR: 0,
	DoorSymbol.SOUND: 2,
	DoorSymbol.SCRAMBLE: 5,
}

# --- Temps ---
const ROOM_TIME_MIN := 40.0
const ROOM_TIME_MAX := 50.0
const LEVELS_TO_MAX_TIME := 10
const BADGE_ROOM_TIME := 35.0       # salle repos : temps FIXE
const PLUS_ORB_THRESHOLD := 5.0
const PLUS_ORB_BONUS := 5.0

# --- Bombe / tir ---
const BOMB_FUSE := 3.0
const BOMB_RADIUS := 2.6            # touche les cases adjacentes uniquement
const BOMB_DAMAGE := 3
const START_BOMBS := 3
const MAX_BOMBS := 6
const WALL_BEAM_TIME := 5.0         # 5 s de laser continu pour casser un mur
const BEAM_RANGE := 14.0
const SOLID_HIT_PENALTY := 3.0      # secondes retirées
const SOLID_HIT_REPEAT := 1.0       # répétition si le laser reste sur un mur solide
const BOMB_SOLID_PENALTY := 3.0

# --- Labyrinthe mouvant ---
const SHIFT_INTERVAL := 7.0
const SHIFT_TELEGRAPH := 1.0        # pré-annonce visuelle avant changement
const SHIFT_BOMB_GUARD := 0.4       # fenêtre de synchro bombe/changement

# --- Badges ---
const BADGE_LIFETIME := 2.5
const BADGE_HITS_TO_OPEN := 6
const BADGE_GAP := 0.4

# --- Symboles ---
const REVERSE_DURATION := 6.0
const FREEZE_DURATION := 2.0
const SKULL_TICKS := 5
const SKULL_TICK_INTERVAL := 1.0
const SKULL_DAMAGE := 1
const SCRAMBLE_DURATION := 6.0
const DOOR_CYCLE_PERIOD := 2.0      # porte dont l'effet change dans le temps

# --- Armes / accessoires ---
const TRIPLE_SPREAD := 0.22         # rad (~12°)
const SHORT_RANGE := 6.0
const SHORT_POWER := 2.5
const PIERCE_MAX_HITS := 4
const BOOTS_MULT := 1.4
const SCOPE_RANGE_MULT := 1.4

# --- Bots tireurs ---
const SHOOTER_RANGE := 7.0
const SHOOTER_COOLDOWN := 1.6
const PROJECTILE_SPEED := 9.0

# --- Capacités (étoile) ---
const SPEED_DURATION := 5.0
const SPEED_MULT := 1.6
const POWER_DURATION := 8.0
const POWER_MULT := 2.0
const HEAL_AMOUNT := 4
const EXTRA_BOMBS := 2

# --- Joueur ---
const PLAYER_MAX_HP := 10
const PLAYER_SPEED := 6.0
const SLOW_MULT := 0.5

# --- Difficulté / performance mobile ---
const POINTS_PER_LEVEL := 60
const MAX_ENEMIES := 10
const MAX_WEAK_ENEMIES := 6
const MAX_ACTIVE_BURSTS := 6


static func level_for_score(score: int) -> int:
	return 1 + score / POINTS_PER_LEVEL


## Temps de salle : augmente avec la difficulté (40 s -> 50 s), sauf badges (fixe).
static func room_time(type: int, level: int) -> float:
	if type == RoomType.BADGES:
		return BADGE_ROOM_TIME
	var t := clampf(float(level - 1) / LEVELS_TO_MAX_TIME, 0.0, 1.0)
	return roundf(lerpf(ROOM_TIME_MIN, ROOM_TIME_MAX, t))


## Taille du labyrinthe en cellules logiques (plafonnée pour garder 60 FPS).
static func maze_cells(level: int) -> Vector2i:
	return Vector2i(mini(6 + level / 2, 11), mini(5 + level / 3, 9))


static func enemy_count(level: int) -> int:
	return mini(2 + level, MAX_ENEMIES)


static func weak_enemy_count(level: int) -> int:
	return mini(2 + level / 2, MAX_WEAK_ENEMIES)


static func puzzle_buttons(level: int) -> int:
	return clampi(3 + level / 3, 3, 6)


## Bots qui se déplacent ET tirent : à partir du niveau 2.
static func shooter_count(level: int) -> int:
	return 0 if level < 2 else mini(1 + level / 3, 4)


static func enemy_speed(level: int) -> float:
	return minf(2.6 + 0.2 * level, 4.8)
