class_name MazeBuilder
extends RefCounted
## Construit la géométrie d'une MazeGrid statique.
## Optimisation mobile : tous les murs solides = 1 MultiMeshInstance3D (1 draw call)
## + 1 seul StaticBody3D contenant une CollisionShape3D par tuile.

const C = preload("res://scripts/core/game_config.gd")


static func build_floor(parent: Node3D, grid: MazeGrid) -> void:
	var size := Vector2(grid.w * C.TILE, grid.h * C.TILE)
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	mi.mesh = plane
	mi.material_override = ArenaStyle.floor_mat()
	mi.name = "Floor"
	parent.add_child(mi)
	mi.position = grid.origin + Vector3((grid.w - 1) * C.TILE * 0.5, 0, (grid.h - 1) * C.TILE * 0.5)


## solid_group : "solid_wall" (pénalité au tir) ou "boundary" (bordure neutre des arènes).
## Retourne {Vector2i: DestructibleWall}.
static func build_static(parent: Node3D, grid: MazeGrid, border_group := "solid_wall") -> Dictionary:
	build_floor(parent, grid)
	var solids: Array[Vector2i] = []
	var borders: Array[Vector2i] = []
	var breakables := {}
	for y in grid.h:
		for x in grid.w:
			var c := Vector2i(x, y)
			var v := grid.get_at(c)
			if v == MazeGrid.SOLID:
				if grid.is_border(c) and border_group != "solid_wall":
					borders.append(c)
				else:
					solids.append(c)
			elif v == MazeGrid.BREAKABLE:
				var wall := DestructibleWall.new()
				wall.cell = c
				parent.add_child(wall)
				wall.position = grid.cell_to_world(c)
				breakables[c] = wall
	build_wall_batch(parent, grid, solids, "solid_wall")
	if not borders.is_empty():
		build_wall_batch(parent, grid, borders, border_group)
	return breakables


## Murs style "Arène" : corps en métal peint (PBR) + chapeau sombre (lisible vu de
## dessus) + tube néon au pied des faces qui donnent sur le chemin.
## 3 MultiMesh (corps, chapeau, néon) = 3 draw calls quel que soit le nombre de murs.
static func build_wall_batch(parent: Node3D, grid: MazeGrid, cells: Array[Vector2i], group: String, height := C.WALL_HEIGHT, neon := true) -> void:
	if cells.is_empty():
		return
	var cap_h := 0.06
	var body := StaticBody3D.new()
	body.name = "Walls_" + group
	body.collision_layer = C.L_WORLD
	body.collision_mask = 0
	body.add_to_group(group)
	parent.add_child(body)
	var shape := BoxShape3D.new()
	shape.size = Vector3(C.TILE, height, C.TILE)
	var mm_body := _multimesh(AssetLib.box(Vector3(C.TILE, height - cap_h, C.TILE)), cells.size())
	var mm_cap := _multimesh(AssetLib.box(Vector3(C.TILE + 0.02, cap_h, C.TILE + 0.02)), cells.size())
	for i in cells.size():
		var base := grid.cell_to_world(cells[i])
		mm_body.set_instance_transform(i, Transform3D(Basis(), base + Vector3.UP * (height - cap_h) * 0.5))
		mm_cap.set_instance_transform(i, Transform3D(Basis(), base + Vector3.UP * (height - cap_h * 0.5)))
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		cs.position = base + Vector3.UP * height * 0.5
	_add_mmi(parent, mm_body, ArenaStyle.wall())
	_add_mmi(parent, mm_cap, ArenaStyle.wall_top())
	if neon:
		ArenaStyle.neon_strips(parent, grid, cells, 0.04, ArenaStyle.NEON_TUBE, 0.04)
		ArenaStyle.neon_strips(parent, grid, cells, height - 0.04, ArenaStyle.NEON_PINK, 0.04)


static func _multimesh(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	return mm


static func _add_mmi(parent: Node3D, mm: MultiMesh, mat: Material) -> void:
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
