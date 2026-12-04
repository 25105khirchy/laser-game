extends Node3D
## Maquettes visuelles du NOUVEAU carrefour (intersection en +) rendues avec le
## renderer Mobile du jeu, textures PBR CC0 (Poly Haven) :
##   godot --path . res://tests/mockups/mockup.tscn -- style=bunker|arene|souterrain
## Sorties : docs/propositions/<style>_jeu.png et <style>_ambiance.png

const TEX := "res://assets/textures/%s/%s.jpg"
const A := 2.5      # demi-largeur des couloirs
const E := 7.5      # fin des bras (face intérieure du mur de porte)
const T := 0.4      # épaisseur des murs
const H := 3.0      # hauteur réaliste des murs
const B := 5.5      # longueur du couloir d'arrivée (derrière le joueur)
const CUT := 0.6    # murs proches de la caméra abaissés (technique "cutaway")
const DOOR_W := 1.8
const DOOR_H := 2.5

var style := "bunker"
var cfg := {}
var cam: Camera3D


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("style="):
			style = a.substr(6)
	cfg = _style_config(style)
	_build_env()
	_build_level()
	_build_player(Vector3(0, 0, 0.6))
	cam = Camera3D.new()
	add_child(cam)
	cam.current = true
	await _wait(2.0)   # génération des textures / shaders
	await _shot("jeu", Vector3(0, 11.5, 8.5), Vector3(0, 0, -1.8), 52.0)
	await _shot("ambiance", Vector3(0.6, 2.4, 5.2), Vector3(0, 1.3, -6.0), 62.0)
	get_tree().quit()


# ------------------------------------------------------------------ Styles

func _style_config(s: String) -> Dictionary:
	match s:
		"arene":
			return {
				"wall": _pbr("painted_metal_shutter", 0.5, Color(0.42, 0.36, 0.55)),
				"top": _pbr("factory_wall", 0.4, Color(0.12, 0.1, 0.16)),
				"floor": _pbr("anti_slip_concrete", 0.6, Color(0.35, 0.3, 0.45)),
				"door": _pbr("metal_plate_02", 1.0, Color(0.15, 0.15, 0.2), 0.7),
				"frame": _pbr("metal_plate", 1.0, Color(0.08, 0.08, 0.1), 0.8),
				"uv_paint": true,
				"accent": Color(1.0, 0.15, 0.75), "accent2": Color(0.1, 0.9, 1.0),
				"light": Color(0.7, 0.55, 1.0), "light_energy": 3.5,
				"ambient": Color(0.3, 0.2, 0.5), "ambient_energy": 1.0,
				"fog": Color(0.12, 0.04, 0.2), "fog_density": 0.012,
				"lasers": true, "neon_tubes": true,
			}
		"souterrain":
			return {
				"wall": _pbr("brick_wall_10", 0.45, Color(0.85, 0.8, 0.78)),
				"top": _pbr("concrete_wall_008", 0.4, Color(0.35, 0.35, 0.38)),
				"floor": _pbr("concrete_floor_worn_001", 0.35, Color(0.55, 0.55, 0.6), 0.0, 0.35),
				"door": _pbr("rusty_metal_02", 0.8, Color.WHITE, 0.6),
				"frame": _pbr("rusty_metal_02", 1.2, Color(0.6, 0.6, 0.6), 0.7),
				"accent": Color(1.0, 0.12, 0.08), "accent2": Color(1.0, 0.55, 0.2),
				"light": Color(1.0, 0.62, 0.3), "light_energy": 4.0,
				"ambient": Color(0.12, 0.14, 0.2), "ambient_energy": 0.7,
				"fog": Color(0.06, 0.07, 0.1), "fog_density": 0.025,
				"wet": true, "pipes": true,
			}
		_:
			return {
				"wall": _pbr("concrete_wall_008", 0.4, Color(0.8, 0.8, 0.82)),
				"top": _pbr("factory_wall", 0.4, Color(0.4, 0.4, 0.42)),
				"floor": _pbr("metal_plate", 0.5, Color(0.55, 0.57, 0.6), 0.85),
				"door": _pbr("painted_metal_shutter", 0.7, Color(0.75, 0.8, 0.85), 0.4),
				"frame": _pbr("metal_plate_02", 1.0, Color(0.35, 0.37, 0.4), 0.85),
				"accent": Color(0.0, 1.0, 0.61), "accent2": Color(1.0, 0.82, 0.0),
				"light": Color(1.0, 0.9, 0.78), "light_energy": 5.0,
				"ambient": Color(0.18, 0.2, 0.25), "ambient_energy": 0.9,
				"fog": Color(0.1, 0.12, 0.15), "fog_density": 0.018,
				"pipes": true, "hazard": true, "floor_plates": true,
			}


func _pbr(id: String, scale: float, tint := Color.WHITE, metallic := 0.0, rough := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX % [id, "diff"])
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(TEX % [id, "nor"])
	m.normal_scale = 1.2
	m.roughness_texture = load(TEX % [id, "rough"])
	m.roughness = rough
	m.metallic = metallic
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	return m


func _emissive(c: Color, energy := 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c.darkened(0.3)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


# ------------------------------------------------------------------ Environnement

func _build_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = cfg.ambient
	env.ambient_light_energy = cfg.ambient_energy
	env.tonemap_mode = 4 if ClassDB.class_has_integer_constant("Environment", "TONE_MAPPER_AGX") else Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = cfg.fog
	env.fog_density = cfg.fog_density
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	if cfg.get("wet", false):
		var probe := ReflectionProbe.new()
		probe.size = Vector3(20, 6, 20)
		probe.position = Vector3(0, 2, -1)
		probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
		probe.box_projection = true
		probe.interior = true
		add_child(probe)


func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _cyl(r: float, h: float, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 12
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	return mi


func _spot(pos: Vector3, target: Vector3, color: Color, energy: float, angle := 50.0, rng := 12.0, shadow := false) -> void:
	var s := SpotLight3D.new()
	s.light_color = color
	s.light_energy = energy
	s.spot_angle = angle
	s.spot_range = rng
	s.spot_attenuation = 0.8
	s.shadow_enabled = shadow
	add_child(s)
	s.position = pos
	s.look_at(target, Vector3.FORWARD if absf(pos.x - target.x) + absf(pos.z - target.z) < 0.01 else Vector3.UP)


func _omni(pos: Vector3, color: Color, energy: float, rng: float) -> void:
	var o := OmniLight3D.new()
	o.light_color = color
	o.light_energy = energy
	o.omni_range = rng
	o.position = pos
	add_child(o)


# ------------------------------------------------------------------ Niveau

func _in_floor(x: float, z: float) -> bool:
	return (absf(z) <= A and absf(x) <= E) or (absf(x) <= A and z >= -E and z <= B)


func _build_level() -> void:
	var O := E + T
	# Sol
	if cfg.get("floor_plates", false):
		var gap := 0.03
		for ix in range(-8, 8):
			for iz in range(-8, 6):
				var cx := ix + 0.5
				var cz := iz + 0.5
				if _in_floor(cx, cz):
					_box(Vector3(1.0 - gap, 0.06, 1.0 - gap), Vector3(cx, -0.03, cz), cfg.floor)
		_box(Vector3(2 * O, 0.02, 2 * O), Vector3(0, -0.07, -1), _emissive(Color(0, 0, 0), 0.0))
	else:
		_box(Vector3(2 * E, 0.1, 2 * A), Vector3(0, -0.05, 0), cfg.floor)
		_box(Vector3(2 * A, 0.1, E + B), Vector3(0, -0.05, (B - E) / 2.0), cfg.floor)

	# Bâtiment plein dans lequel le carrefour est "creusé" (CSG) + coupe côté caméra
	_carved_building()
	# Portes : symboles visibles / porte mystère
	_door(Vector3(0, 0, -E), 0.0, GameConfig.DoorSymbol.STAR)
	_door(Vector3(-E, 0, 0), PI / 2, GameConfig.DoorSymbol.SKULL)
	_door(Vector3(E, 0, 0), -PI / 2, GameConfig.DoorSymbol.NONE)

	# Éclairage principal (plafond implicite)
	_spot(Vector3(0, 6, 0), Vector3(0, 0, 0), cfg.light, cfg.light_energy * 3.0, 60.0, 14.0, true)
	for p in [Vector3(-5, 5, 0), Vector3(5, 5, 0), Vector3(0, 5, -5)]:
		_spot(p, Vector3(p.x, 0, p.z), cfg.light, cfg.light_energy * 2.2, 55.0, 10.0)
	_spot(Vector3(0, 5, 4), Vector3(0, 0, 4), cfg.light, cfg.light_energy * 0.8, 45.0, 9.0)

	# Bandes LED au pied des murs (lisibilité du chemin)
	var led := _emissive(cfg.accent, 2.0)
	for sx in [-1, 1]:
		_box(Vector3(0.05, 0.04, E - A - 0.3), Vector3(sx * (A - 0.03), 0.03, -(A + E) / 2), led)
		_box(Vector3(E - A - 0.3, 0.04, 0.05), Vector3(sx * (A + E) / 2, 0.03, -(A - 0.03)), led)
		_box(Vector3(E - A - 0.3, 0.04, 0.05), Vector3(sx * (A + E) / 2, 0.03, A - 0.03), led)

	if cfg.get("pipes", false):
		_pipes()
	if cfg.get("neon_tubes", false):
		_neon_tubes()
	if cfg.get("lasers", false):
		_lasers()
	if cfg.get("wet", false):
		_puddles()


func _carved_building() -> void:
	var mass := CSGBox3D.new()
	mass.size = Vector3(44, H, 44)
	mass.position = Vector3(0, H / 2, -6)
	mass.material = cfg.top
	add_child(mass)
	# Trous en coordonnées MONDE : [taille, centre, matériau des faces creusées]
	var holes := [
		[Vector3(2 * E, H + 2, 2 * A), Vector3(0, H / 2, 0), cfg.wall],              # bras gauche-droite
		[Vector3(2 * A, H + 2, E + 30), Vector3(0, H / 2, (30 - E) / 2), cfg.wall],  # bras avant + couloir d'arrivée
		[Vector3(60, H, 40), Vector3(0, CUT + H / 2, A + 20), cfg.top],             # coupe : moitié proche abaissée
	]
	# Niches des portes (profondeur 0.6 dans le mur de fond)
	for d in [[Vector3(0, 0, -E), false], [Vector3(-E, 0, 0), true], [Vector3(E, 0, 0), true]]:
		var at: Vector3 = d[0]
		var size := Vector3(DOOR_W + 0.4, DOOR_H + 0.15, 1.2)
		if d[1]:
			size = Vector3(size.z, size.y, size.x)
		holes.append([size, at + Vector3(0, size.y / 2, 0), cfg.wall])
	for h in holes:
		var sub := CSGBox3D.new()
		sub.operation = CSGShape3D.OPERATION_SUBTRACTION
		sub.size = h[0]
		sub.position = h[1] - mass.position
		sub.material = h[2]   # les faces creusées prennent le matériau du soustracteur
		mass.add_child(sub)
	# Plafond visible seulement d'en bas (vue "ambiance") : invisible en vue de dessus
	var ceil := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2 * E + 1, 2 * E + B + 1)
	pm.flip_faces = true
	ceil.mesh = pm
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.04, 0.04, 0.05)
	cm.roughness = 0.9
	ceil.material_override = cm
	ceil.position = Vector3(0, H, (B - E) / 2.0)
	add_child(ceil)


## Peinture UV fluorescente (arène laser game) : traînées néon sur fond noir.
## Générée de façon synchrone (NoiseTexture2D est asynchrone => blanc au 1er rendu).
func _uv_paint_texture() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.02
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_DIV
	var img := noise.get_seamless_image(256, 256)
	img.convert(Image.FORMAT_RGB8)
	var pink := Color(1, 0.1, 0.75)
	var green := Color(0.2, 1, 0.4)
	for y in 256:
		for x in 256:
			var v := img.get_pixel(x, y).r
			var c := Color.BLACK
			if v > 0.6 and v < 0.66:
				c = pink
			elif v > 0.8 and v < 0.84:
				c = green
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _door(at: Vector3, rot: float, symbol: int) -> void:
	var basis := Basis(Vector3.UP, rot)
	var root := Node3D.new()
	add_child(root)
	root.position = at
	root.rotation.y = rot
	# Cadre métallique
	for s in [-1, 1]:
		_child_box(root, Vector3(0.18, DOOR_H + 0.1, 0.5), Vector3(s * (DOOR_W / 2 + 0.05), DOOR_H / 2, 0.0), cfg.frame)
	_child_box(root, Vector3(DOOR_W + 0.3, 0.22, 0.5), Vector3(0, DOOR_H + 0.05, 0.0), cfg.frame)
	# Deux battants coulissants
	for s in [-1, 1]:
		_child_box(root, Vector3(DOOR_W / 2 - 0.02, DOOR_H - 0.05, 0.1), Vector3(s * DOOR_W / 4, DOOR_H / 2, -0.12), cfg.door)
	# Liseré lumineux du cadre (même couleur pour toutes : contenu inconnu)
	var glow := _emissive(cfg.accent2, 2.5)
	for s in [-1, 1]:
		_child_box(root, Vector3(0.04, DOOR_H, 0.04), Vector3(s * (DOOR_W / 2 - 0.02), DOOR_H / 2, 0.22), glow)
	_child_box(root, Vector3(DOOR_W, 0.04, 0.04), Vector3(0, DOOR_H - 0.02, 0.22), glow)
	# Panneau au-dessus de la porte avec le symbole (ou "?")
	_child_box(root, Vector3(1.0, 0.55, 0.08), Vector3(0, DOOR_H + 0.48, 0.3), _emissive(Color(0.02, 0.02, 0.03), 0.0))
	var sym: Node3D = AssetLib.symbol_node(symbol)
	if sym == null:
		var q := Label3D.new()
		q.text = "?"
		q.font_size = 96
		q.pixel_size = 0.005
		q.modulate = cfg.accent2
		q.shaded = false
		sym = q
	else:
		sym.scale = Vector3.ONE * 0.45
	root.add_child(sym)
	sym.position = Vector3(0, DOOR_H + 0.48, 0.38)
	# Lumière colorée qui "déborde" sur le sol devant la porte
	_spot(at + basis * Vector3(0, 2.9, 1.0), at + basis * Vector3(0, 0, 2.5), cfg.accent2, 3.0, 40.0, 6.0)
	if cfg.get("wet", false):
		_omni(at + basis * Vector3(0, DOOR_H + 0.9, 0.5), cfg.accent, 2.0, 4.0)
		_child_box(root, Vector3(0.25, 0.15, 0.15), Vector3(0, DOOR_H + 0.9, 0.3), _emissive(cfg.accent, 4.0))
	if cfg.get("hazard", false):
		var hz := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(DOOR_W + 0.6, 0.5)
		hz.mesh = pm
		hz.material_override = _hazard_material()
		root.add_child(hz)
		hz.position = Vector3(0, 0.005, 0.55)


func _child_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


func _hazard_material() -> StandardMaterial3D:
	var img := Image.create(128, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 128:
			var band := int((x + y) / 12.0) % 2 == 0
			img.set_pixel(x, y, Color(0.95, 0.72, 0.05) if band else Color(0.05, 0.05, 0.05))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 0.7
	return m


func _pipes() -> void:
	var metal := _pbr("rusty_metal_02" if style == "souterrain" else "metal_plate_02", 1.0, Color(0.6, 0.6, 0.6), 0.8, 0.6)
	for sx in [-1, 1]:
		_cyl(0.09, E - A, Vector3(sx * (A - 0.15), 2.6, -(A + E) / 2), Vector3(PI / 2, 0, 0), metal)
		_cyl(0.06, E - A, Vector3(sx * (A - 0.12), 2.3, -(A + E) / 2), Vector3(PI / 2, 0, 0), metal)
		_cyl(0.09, E - A, Vector3(sx * (A + E) / 2, 2.6, -(A - 0.15)), Vector3(0, 0, PI / 2), metal)


func _neon_tubes() -> void:
	var pink := _emissive(cfg.accent, 4.0)
	var cyan := _emissive(Color(0.1, 0.9, 1.0), 4.0)
	for sx in [-1, 1]:
		_cyl(0.03, E - A, Vector3(sx * (A - 0.05), 2.2, -(A + E) / 2), Vector3(PI / 2, 0, 0), pink)
		_cyl(0.03, E - A, Vector3(sx * (A + E) / 2, 1.2, -(A - 0.05)), Vector3(0, 0, PI / 2), cyan)
		_cyl(0.03, E - A, Vector3(sx * (A + E) / 2, 2.2, A - 0.05), Vector3(0, 0, PI / 2), pink)


func _lasers() -> void:
	var red := _emissive(Color(1, 0.05, 0.1), 6.0)
	# Faisceaux tendus d'un mur à l'autre (restent dans les couloirs)
	var beams := [
		[Vector3(-E, 1.9, -1.6), Vector3(E, 2.3, 1.4)],
		[Vector3(-E, 2.5, 1.8), Vector3(E, 1.7, -1.9)],
		[Vector3(-A, 2.1, -6.5), Vector3(A, 2.4, -3.2)],
	]
	for b in beams:
		var p0: Vector3 = b[0]
		var p1: Vector3 = b[1]
		var mi := _box(Vector3(0.02, 0.02, p0.distance_to(p1)), (p0 + p1) / 2, red)
		mi.look_at_from_position((p0 + p1) / 2, p1, Vector3.UP)
		_box(Vector3(0.08, 0.08, 0.06), p0, red)
		_box(Vector3(0.08, 0.08, 0.06), p1, red)


func _puddles() -> void:
	# Flaque = film translucide très lisse : le sol reste visible, les lumières s'y reflètent
	var water := StandardMaterial3D.new()
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.1, 0.11, 0.13, 0.45)
	water.roughness = 0.02
	water.metallic = 0.0
	water.metallic_specular = 1.0
	for p in [Vector3(-1.2, 0.006, -1.0), Vector3(1.4, 0.006, -4.5), Vector3(-4.8, 0.006, 0.8), Vector3(0.6, 0.006, 2.4)]:
		var mi := _cyl(randf_range(0.5, 0.9), 0.01, p, Vector3.ZERO, water)
		mi.scale = Vector3(1.6, 1, 1)


# ------------------------------------------------------------------ Joueur (laser game)

func _build_player(at: Vector3) -> void:
	var root := Node3D.new()
	add_child(root)
	root.position = at
	var suit := StandardMaterial3D.new()
	suit.albedo_color = Color(0.12, 0.13, 0.16)
	suit.roughness = 0.75
	var vest := StandardMaterial3D.new()
	vest.albedo_color = Color(0.05, 0.05, 0.06)
	vest.roughness = 0.4
	vest.metallic = 0.3
	var glow := _emissive(Color(0.0, 1.0, 0.61), 4.0)
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.55, 0.38, 0.28)
	for s in [-1, 1]:
		_capsule(root, 0.1, 0.9, Vector3(s * 0.12, 0.45, 0), Vector3.ZERO, suit)          # jambes
		_child_box(root, Vector3(0.14, 0.08, 0.26), Vector3(s * 0.12, 0.04, -0.04), vest)  # chaussures
	_capsule(root, 0.2, 0.7, Vector3(0, 1.22, 0), Vector3.ZERO, suit)                     # torse
	_child_box(root, Vector3(0.46, 0.5, 0.34), Vector3(0, 1.28, 0), vest)                  # plastron laser game
	_child_box(root, Vector3(0.3, 0.06, 0.02), Vector3(0, 1.4, -0.18), glow)
	for s in [-1, 1]:
		_child_box(root, Vector3(0.12, 0.05, 0.3), Vector3(s * 0.2, 1.52, 0), glow)         # épaulettes lumineuses
		_capsule(root, 0.065, 0.55, Vector3(s * 0.2, 1.25, -0.2), Vector3(-1.2, 0, 0), suit) # bras vers l'avant
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.26
	head.mesh = sm
	head.material_override = skin
	root.add_child(head)
	head.position = Vector3(0, 1.72, 0)
	_child_box(root, Vector3(0.26, 0.1, 0.27), Vector3(0, 1.8, 0), vest)                   # casque
	_child_box(root, Vector3(0.22, 0.04, 0.02), Vector3(0, 1.74, -0.13), glow)              # visière
	_child_box(root, Vector3(0.08, 0.12, 0.55), Vector3(0, 1.22, -0.55), vest)              # pistolet laser
	_child_box(root, Vector3(0.05, 0.05, 0.05), Vector3(0, 1.24, -0.84), _emissive(Color(1, 0.1, 0.1), 6.0))
	var ring := _emissive(Color(0.0, 1.0, 0.61), 1.2)
	var r := _cyl(0.55, 0.01, at + Vector3(0, 0.01, 0), Vector3.ZERO, ring)                 # repère au sol
	r.transparency = 0.6


func _capsule(parent: Node3D, r: float, h: float, pos: Vector3, rot: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)


# ------------------------------------------------------------------ Capture

func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()


func _shot(shot: String, pos: Vector3, target: Vector3, fov: float) -> void:
	cam.position = pos
	cam.fov = fov
	cam.look_at(target, Vector3.UP)
	await _wait(0.5)
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://docs/propositions")
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [dir, style, shot])
