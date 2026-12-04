class_name AssetLib
extends RefCounted
## Charge les modèles Blender (glTF 2.0 .glb) depuis res://assets/models/.
## Si un modèle n'existe pas encore, un mesh primitif néon est utilisé à la place :
## le jeu reste jouable pendant que les artistes produisent les assets.

const MODEL_DIR := "res://assets/models/"
const FLOOR_SHADER := "res://shaders/neon_grid.gdshader"

static var _materials := {}
static var _scenes := {}


static func neon_material(color: Color, energy := 1.5, unshaded := false) -> StandardMaterial3D:
	var key := "%s_%.2f_%s" % [color.to_html(), energy, unshaded]
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color.darkened(0.55)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.6
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = color * energy
	_materials[key] = m
	return m


## Instancie "<name>.glb" ou, à défaut, un MeshInstance3D avec le mesh de secours.
static func model(model_name: String, fallback: Mesh, color: Color, energy := 1.5) -> Node3D:
	var path := MODEL_DIR + model_name + ".glb"
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	var ps: PackedScene = _scenes[path]
	if ps:
		return ps.instantiate()
	var mi := MeshInstance3D.new()
	mi.mesh = fallback
	mi.material_override = neon_material(color, energy)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func sphere(radius: float, segments := 12) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = segments
	s.rings = segments / 2
	return s


static func cylinder(radius: float, height: float, segments := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = segments
	return c


## Police système avec glyphes symboles (secours tant que les modèles Blender manquent).
static func symbol_font() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Segoe UI Symbol", "Segoe UI Emoji", "Noto Sans Symbols 2", "Noto Sans Symbols", "Noto Color Emoji", "Apple Symbols", "Apple Color Emoji"])
	return f


static func floor_material() -> Material:
	if ResourceLoader.exists(FLOOR_SHADER):
		var sm := ShaderMaterial.new()
		sm.shader = load(FLOOR_SHADER)
		return sm
	return neon_material(GameConfig.COLOR_PANEL, 0.2)


## Symbole de porte : modèle Blender dédié, ou glyphe Label3D néon en secours.
static func symbol_node(symbol: int) -> Node3D:
	var names := {
		GameConfig.DoorSymbol.REVERSE: ["symbol_reverse", "⇄", GameConfig.NEON_CYAN],
		GameConfig.DoorSymbol.HOURGLASS: ["symbol_hourglass", "⌛", GameConfig.NEON_GOLD],
		GameConfig.DoorSymbol.SKULL: ["symbol_skull", "☠", GameConfig.NEON_RED],
		GameConfig.DoorSymbol.STAR: ["symbol_star", "★", GameConfig.NEON_VIOLET],
		GameConfig.DoorSymbol.SOUND: ["symbol_sound", "♪", GameConfig.NEON_VIOLET],
		GameConfig.DoorSymbol.SCRAMBLE: ["symbol_scramble", "✣", GameConfig.NEON_CYAN],
	}
	if not names.has(symbol):
		return null
	var info: Array = names[symbol]
	var path: String = MODEL_DIR + info[0] + ".glb"
	if ResourceLoader.exists(path):
		return (load(path) as PackedScene).instantiate()
	var l := Label3D.new()
	l.font = symbol_font()
	l.text = info[1]
	l.font_size = 160
	l.pixel_size = 0.006
	l.modulate = info[2]
	l.outline_size = 0
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.shaded = false
	return l
