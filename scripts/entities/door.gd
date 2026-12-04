class_name Door
extends Area3D
## Porte : soit porte de carrefour (type de salle caché + effet optionnel),
## soit porte de sortie de salle (verrouillée jusqu'à l'objectif rempli).
## Effet de porte : visible (symbole), caché (apparence neutre "?") ou changeant
## (le symbole tourne toutes les DOOR_CYCLE_PERIOD s ; l'effet appliqué est celui
## affiché au moment du passage).

signal entered(door: Door)

const C = preload("res://scripts/core/game_config.gd")

var room_type := -1
var symbol: int = C.DoorSymbol.NONE
var locked := false
var reveal_type := false
var hidden_effect := false
var cycle: Array = []

const DOOR_W := 1.7
const DOOR_H := 2.2
const SIGN_Y := DOOR_H + 0.65
const SYMBOL_SCALE := 1.15
const DECAL_SCALE := 1.5

var _glow_parts: Array[MeshInstance3D] = []   # liseré + tapis lumineux (couleur d'état)
var _symbol_node: Node3D
var _decal_node: Node3D                        # même symbole, à plat sur le sol
var _cycle_index := 0
var _cycle_t := 0.0
var _used := false


func setup(p_room_type: int, p_symbol: int, p_locked := false, p_reveal := false,
		p_hidden := false, p_cycle: Array = []) -> Door:
	room_type = p_room_type
	symbol = p_symbol
	locked = p_locked
	reveal_type = p_reveal
	hidden_effect = p_hidden
	cycle = p_cycle
	return self


func _ready() -> void:
	collision_layer = 0
	collision_mask = C.L_PLAYER
	monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(C.TILE * 0.8, 2.0, C.TILE * 0.8)
	cs.shape = box
	cs.position.y = 1.0
	add_child(cs)

	_build_visual()
	if not cycle.is_empty():
		symbol = cycle[0]
	_show_symbol()
	_refresh()
	# Armement après 2 images physiques : une position périmée du joueur (salle
	# précédente) ne peut pas déclencher la porte à sa création.
	monitoring = false
	body_entered.connect(_on_body_entered)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_inside_tree():
		monitoring = true


## Porte de laser game : cadre métal, deux battants, liseré néon, tapis lumineux au
## sol et panneau au-dessus. Face avant = +Z local (le carrefour tourne la porte).
func _build_visual() -> void:
	var frame := ArenaStyle.frame()
	for s in [-1, 1]:
		_part(Vector3(0.16, DOOR_H + 0.1, 0.4), Vector3(s * (DOOR_W / 2 + 0.08), DOOR_H / 2, 0), frame)
	_part(Vector3(DOOR_W + 0.32, 0.22, 0.4), Vector3(0, DOOR_H + 0.11, 0), frame)
	for s in [-1, 1]:
		_part(Vector3(DOOR_W / 2 - 0.02, DOOR_H - 0.04, 0.08), Vector3(s * DOOR_W / 4, DOOR_H / 2, -0.06), ArenaStyle.door())
	# Liseré lumineux + tapis au sol : recolorés selon l'état / le symbole
	for s in [-1, 1]:
		_glow_parts.append(_part(Vector3(0.05, DOOR_H, 0.05), Vector3(s * (DOOR_W / 2 - 0.02), DOOR_H / 2, 0.22), null))
	_glow_parts.append(_part(Vector3(DOOR_W, 0.05, 0.05), Vector3(0, DOOR_H - 0.02, 0.22), null))
	_glow_parts.append(_part(Vector3(DOOR_W + 0.2, 0.02, 0.12), Vector3(0, 0.01, 0.3), null))
	# Panneau sombre derrière le symbole
	_part(Vector3(1.25, 0.95, 0.1), Vector3(0, SIGN_Y, 0.1), AssetLib.neon_material(Color(0.03, 0.02, 0.05), 0.0))


func _part(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = AssetLib.box(size)
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _state_color() -> Color:
	if room_type < 0:
		return C.NEON_RED if locked else C.NEON_GREEN
	if hidden_effect or symbol == C.DoorSymbol.NONE:
		return Color(0.95, 0.95, 1.0)
	return C.SYMBOL_COLORS.get(symbol, C.NEON_CYAN)


## Symbole visible, ou "?" pour une porte mystère (sans effet ou à effet caché :
## les deux sont strictement identiques visuellement). Affiché DEUX fois : grand sur
## le panneau (face caméra) et à plat au sol devant la porte (lisible vu de dessus).
func _show_symbol() -> void:
	for n in [_symbol_node, _decal_node]:
		if n:
			n.queue_free()
	_symbol_node = null
	_decal_node = null
	if room_type < 0:
		return   # porte de sortie : pas de symbole
	var col := _state_color()
	_symbol_node = _make_symbol(col)
	_decal_node = _make_symbol(col)
	# Le symbole reste face caméra (+Z monde) même si la porte est tournée
	_symbol_node.position = Vector3(0, SIGN_Y, 0.2)
	_symbol_node.rotation = Vector3(0, -rotation.y, 0)
	_symbol_node.scale = Vector3.ONE * SYMBOL_SCALE
	add_child(_symbol_node)
	_decal_node.position = Vector3(0, 0.03, 1.9)
	_decal_node.rotation = Vector3(-PI / 2, -rotation.y, 0)
	_decal_node.scale = Vector3.ONE * DECAL_SCALE
	add_child(_decal_node)


func _make_symbol(col: Color) -> Node3D:
	var n: Node3D = null
	if not hidden_effect and symbol != C.DoorSymbol.NONE:
		n = AssetLib.symbol_node(symbol)
	if n == null:
		var q := Label3D.new()
		q.text = "?"
		q.font_size = 160
		q.pixel_size = 0.006
		q.outline_size = 0
		q.shaded = false
		q.double_sided = true
		n = q
	_tint(n, col)
	return n


static var _sym_mats := {}


## Néon plein, double face (lisible de face ET couché au sol, quelle que soit
## l'orientation des faces du modèle), partagé par couleur.
static func _symbol_material(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if not _sym_mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = col * 2.6
		_sym_mats[key] = m
	return _sym_mats[key]


## Couleur unique et forte par symbole (remplace les couleurs du .glb).
func _tint(n: Node, col: Color) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = _symbol_material(col)
	elif n is Label3D:
		(n as Label3D).modulate = col * 1.6
	for child in n.get_children():
		_tint(child, col)


func set_locked(v: bool) -> void:
	locked = v
	_refresh()
	if not v:
		# Le joueur attend peut-être déjà devant la porte
		for b in get_overlapping_bodies():
			_on_body_entered(b)


func _refresh() -> void:
	var mat := AssetLib.neon_material(_state_color(), 2.5, true)
	for p in _glow_parts:
		p.material_override = mat


func _process(delta: float) -> void:
	if cycle.size() > 1 and not _used:
		_cycle_t += delta
		if _cycle_t >= C.DOOR_CYCLE_PERIOD:
			_cycle_t = 0.0
			_cycle_index = (_cycle_index + 1) % cycle.size()
			symbol = cycle[_cycle_index]
			_show_symbol()
			_refresh()
	if _symbol_node:
		# Pulsation légère (pas de rotation : le symbole reste toujours lisible de face)
		var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.004) * 0.05
		_symbol_node.scale = Vector3.ONE * SYMBOL_SCALE * pulse
		# Clignote juste avant de changer : le joueur peut viser le bon moment
		if cycle.size() > 1:
			var on := _cycle_t < C.DOOR_CYCLE_PERIOD - 0.4 or fmod(_cycle_t, 0.1) < 0.05
			_symbol_node.visible = on
			_decal_node.visible = on


func _on_body_entered(body: Node) -> void:
	if _used or locked or not body is Player:
		return
	_used = true
	entered.emit(self)
