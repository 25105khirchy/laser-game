class_name ArenaStyle
extends RefCounted
## Style visuel "Arène laser game" (validé sur maquette) : matériaux PBR CC0
## (Poly Haven) en projection triplanaire monde (aucun UV nécessaire, pas d'étirement),
## néons émissifs + glow, ambiance violette. Matériaux mis en cache (partagés).

const C = preload("res://scripts/core/game_config.gd")
const TEX := "res://assets/textures/%s/%s.jpg"
const NEON_PINK := Color(1.0, 0.15, 0.75)
const NEON_TUBE := Color(0.1, 0.9, 1.0)

static var _cache := {}


static func pbr(id: String, scale: float, tint: Color, metallic := 0.0, rough := 1.0) -> StandardMaterial3D:
	var key := "%s_%.2f_%s_%.2f_%.2f" % [id, scale, tint.to_html(), metallic, rough]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX % [id, "diff"])
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(TEX % [id, "nor"])
	m.roughness_texture = load(TEX % [id, "rough"])
	m.roughness = rough
	m.metallic = metallic
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	_cache[key] = m
	return m


static func wall() -> StandardMaterial3D:
	return pbr("painted_metal_shutter", 0.5, Color(0.62, 0.54, 0.82))


## Dessus des murs : nettement plus clair que le sol (vue de dessus = lisibilité du chemin).
static func wall_top() -> StandardMaterial3D:
	return pbr("factory_wall", 0.4, Color(0.55, 0.47, 0.72))


static func floor_mat() -> StandardMaterial3D:
	return pbr("anti_slip_concrete", 0.6, Color(0.24, 0.2, 0.32))


static func door() -> StandardMaterial3D:
	return pbr("metal_plate_02", 1.0, Color(0.22, 0.22, 0.28), 0.7)


static func frame() -> StandardMaterial3D:
	return pbr("metal_plate", 1.0, Color(0.1, 0.1, 0.13), 0.8)


static func environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.01, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.22, 0.52)
	env.ambient_light_energy = 1.5
	env.tonemap_mode = 4 if ClassDB.class_has_integer_constant("Environment", "TONE_MAPPER_AGX") \
		else Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.12, 0.04, 0.2)
	env.fog_density = 0.008
	env.fog_sky_affect = 0.0
	return env


## Tubes néon le long des faces de murs qui donnent sur une case libre.
## Une MultiMesh par hauteur/couleur (1 draw call chacune).
static func neon_strips(parent: Node3D, grid: MazeGrid, cells: Array[Vector2i], y: float, color: Color, thickness := 0.045) -> void:
	var xforms: Array[Transform3D] = []
	var half := C.TILE * 0.5 + thickness * 0.5
	for c in cells:
		var base := grid.cell_to_world(c)
		for d in MazeGrid.DIRS:
			if not grid.is_open(c + d):
				continue
			var t := Transform3D(Basis(), base + Vector3(d.x * half, y, d.y * half))
			if d.x != 0:   # face orientée X : tube le long de Z
				t.basis = Basis(Vector3.UP, PI / 2)
			xforms.append(t)
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = AssetLib.box(Vector3(C.TILE, thickness, thickness))
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = AssetLib.neon_material(color, 3.0, true)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
