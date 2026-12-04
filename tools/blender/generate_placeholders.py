"""
Neon Maze — NDI 2026 : génération des assets low-poly placeholder (Blender 4.x).

Usage (depuis la racine du projet Godot) :
    blender -b -P tools/blender/generate_placeholders.py -- assets/models

Chaque asset est exporté en glTF 2.0 binaire (.glb), Y-up, transforms appliqués.
Conventions attendues par le code Godot (voir docs/BLENDER_ASSETS.md) :
  - 1 unité = 1 m, tuile = 2 m, mur = 1.4 m de haut (bas : la caméra 2.5D voit le joueur)
  - murs / bombe / badge / ennemis / orbe / symboles : origine au CENTRE
  - joueur / porte / dalle : origine au SOL
  - l'avant du personnage regarde +Y dans Blender (= -Z dans Godot)
"""
import bpy
import bmesh
import math
import os
import sys

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else "assets/models")
os.makedirs(OUT, exist_ok=True)

GREEN = (0.0, 1.0, 0.61)
GOLD = (1.0, 0.82, 0.0)
RED = (1.0, 0.18, 0.30)
CYAN = (0.15, 0.88, 1.0)
VIOLET = (0.70, 0.36, 1.0)
DARK = (0.02, 0.03, 0.05)
WALL = (0.10, 0.50, 0.42)

_mats = {}


def mat(name, color, strength=2.0):
    if name in _mats:
        return _mats[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*[c * 0.3 for c in color], 1)
    key = "Emission Color" if "Emission Color" in bsdf.inputs else "Emission"
    bsdf.inputs[key].default_value = (*color, 1)
    bsdf.inputs["Emission Strength"].default_value = strength
    bsdf.inputs["Roughness"].default_value = 0.6
    _mats[name] = m
    return m


def assign(obj, material):
    obj.data.materials.clear()
    obj.data.materials.append(material)
    return obj


def cube(size, loc=(0, 0, 0), material=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.active_object
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return assign(o, material) if material else o


def cyl(r, depth, loc=(0, 0, 0), verts=12, material=None, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=depth, vertices=verts, location=loc, rotation=rot)
    o = bpy.context.active_object
    return assign(o, material) if material else o


def cone(r1, r2, depth, loc=(0, 0, 0), verts=10, material=None, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(radius1=r1, radius2=r2, depth=depth, vertices=verts, location=loc, rotation=rot)
    o = bpy.context.active_object
    return assign(o, material) if material else o


def ico(r, sub=1, loc=(0, 0, 0), material=None):
    bpy.ops.mesh.primitive_ico_sphere_add(radius=r, subdivisions=sub, location=loc)
    o = bpy.context.active_object
    return assign(o, material) if material else o


def export(name, objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = name
    # join() garde l'origine du 1er objet : on la remet à l'origine du monde,
    # là où la géométrie a été construite (centre ou sol selon l'asset).
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.object.shade_flat()
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT, name + ".glb"),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
    )
    bpy.data.objects.remove(obj, do_unlink=True)
    print("exporté :", name)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()


clear_scene()
H = 1.4

# --- Murs (origine au centre, 2 × 2 × 1.4) -----------------------------------
# Dessus sombre + fin liseré néon sur le pourtour (vu du dessus, pas d'aplat éblouissant)
def wall_edges(edge_mat, z, t=0.07):
    return [cube((2.02, t, t), loc=(0, 1.0 - t / 2, z), material=edge_mat),
            cube((2.02, t, t), loc=(0, -1.0 + t / 2, z), material=edge_mat),
            cube((t, 2.02, t), loc=(1.0 - t / 2, 0, z), material=edge_mat),
            cube((t, 2.02, t), loc=(-1.0 + t / 2, 0, z), material=edge_mat)]


for name, edge in (("wall_solid", WALL), ("wall_shift", VIOLET)):
    body = cube((2, 2, H), material=mat("wall_body", DARK, 0.2))
    em = mat(name + "_edge", edge, 2.5)
    export(name, [body] + wall_edges(em, H / 2) + wall_edges(em, -H / 2 + 0.04))

# Mur cassable : briques séparées par des joints lumineux dorés
parts = [cube((1.9, 1.9, H - 0.1), material=mat("seam", GOLD, 3.0))]
for i in range(3):
    z = -H / 2 + 0.24 + i * 0.46
    parts.append(cube((1.96, 1.96, 0.4), loc=(0, 0, z), material=mat("brick", (0.25, 0.18, 0.02), 0.4)))
export("wall_breakable", parts)

# --- Porte (origine au sol) -----------------------------------------------------
fm = mat("door_frame", CYAN, 3.0)
export("door_frame", [
    cube((0.2, 0.3, 1.9), loc=(-0.9, 0, 0.95), material=fm),
    cube((0.2, 0.3, 1.9), loc=(0.9, 0, 0.95), material=fm),
    cube((2.0, 0.3, 0.2), loc=(0, 0, 2.0), material=fm),
    cube((2.0, 2.0, 0.05), loc=(0, 0, 0.025), material=mat("door_floor", CYAN, 0.8)),
])

# --- Bombe (centre) ------------------------------------------------------------------
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.35, segments=12, ring_count=8)
b = assign(bpy.context.active_object, mat("bomb", (0.08, 0.08, 0.1), 0.2))
export("bomb", [
    b,
    cyl(0.37, 0.06, material=mat("bomb_band", RED, 3.0)),
    cyl(0.04, 0.25, loc=(0, 0, 0.45), verts=6, material=mat("fuse", GOLD, 4.0)),
])

# --- Badge cible (centre, disque vertical face caméra) ------------------------------
rot = (math.radians(90), 0, 0)
export("badge", [
    cyl(0.6, 0.1, verts=16, rot=rot, material=mat("badge_outer", GOLD, 3.0)),
    cyl(0.4, 0.14, verts=16, rot=rot, material=mat("badge_mid", DARK, 0.1)),
    cyl(0.2, 0.18, verts=12, rot=rot, material=mat("badge_core", RED, 4.0)),
])

# --- Joueur (origine au sol, avant = +Y) -------------------------------------------
export("player", [
    cyl(0.35, 0.9, loc=(0, 0, 0.75), verts=8, material=mat("player_body", GREEN, 1.2)),
    cube((0.5, 0.45, 0.4), loc=(0, 0, 1.45), material=mat("player_head", DARK, 0.1)),
    cube((0.42, 0.06, 0.12), loc=(0, 0.24, 1.48), material=mat("player_visor", GOLD, 4.0)),
    cyl(0.12, 0.3, loc=(0, 0, 0.15), verts=6, material=mat("player_body", GREEN, 1.2)),
])

# --- Ennemis (centre) --------------------------------------------------------------
core = ico(0.4, 1, material=mat("enemy", RED, 2.5))
spikes = [cone(0.12, 0, 0.35, loc=(math.cos(a) * 0.45, math.sin(a) * 0.45, 0), verts=4,
               rot=(0, math.radians(90), a), material=mat("enemy", RED, 2.5))
          for a in [i * math.tau / 6 for i in range(6)]]
export("enemy", [core] + spikes)
export("enemy_weak", [ico(0.38, 1, material=mat("enemy_weak", VIOLET, 2.0)),
                      cyl(0.5, 0.05, verts=12, material=mat("enemy_weak_ring", VIOLET, 3.0))])

# --- Orbe "+" (centre) et dalle d'énigme (sol) --------------------------------------
om = mat("orb_cross", (1, 1, 1), 5.0)
export("plus_orb", [ico(0.35, 2, material=mat("orb", GREEN, 4.0)),
                    cube((0.12, 0.8, 0.12), material=om), cube((0.8, 0.12, 0.12), material=om)])
export("button_pad", [cyl(0.6, 0.1, loc=(0, 0, 0.05), verts=16, material=mat("pad", CYAN, 1.5)),
                      cyl(0.45, 0.12, loc=(0, 0, 0.06), verts=16, material=mat("pad_core", DARK, 0.1))])

# --- Symboles de portes (centre, lisibles de loin, sans texte) -----------------------
sm_c = mat("sym_reverse", CYAN, 4.0)
export("symbol_reverse", [
    cube((0.7, 0.08, 0.1), loc=(0, 0, 0.18), material=sm_c),
    cone(0.18, 0, 0.25, loc=(0.45, 0, 0.18), verts=3, rot=(0, math.radians(90), 0), material=sm_c),
    cube((0.7, 0.08, 0.1), loc=(0, 0, -0.18), material=sm_c),
    cone(0.18, 0, 0.25, loc=(-0.45, 0, -0.18), verts=3, rot=(0, math.radians(-90), 0), material=sm_c),
])
sm_g = mat("sym_hourglass", GOLD, 4.0)
export("symbol_hourglass", [
    cone(0.3, 0.03, 0.4, loc=(0, 0, 0.2), verts=8, material=sm_g),
    cone(0.03, 0.3, 0.4, loc=(0, 0, -0.2), verts=8, material=sm_g),
    cyl(0.36, 0.06, loc=(0, 0, 0.43), verts=8, material=sm_g),
    cyl(0.36, 0.06, loc=(0, 0, -0.43), verts=8, material=sm_g),
])
sm_r = mat("sym_skull", RED, 4.0)
sk_dark = mat("sym_skull_eyes", DARK, 0.0)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.32, segments=10, ring_count=6, location=(0, 0, 0.08))
export("symbol_skull", [
    assign(bpy.context.active_object, sm_r),
    cube((0.34, 0.26, 0.16), loc=(0, 0, -0.25), material=sm_r),
    ico(0.08, 1, loc=(-0.12, 0.28, 0.08), material=sk_dark),
    ico(0.08, 1, loc=(0.12, 0.28, 0.08), material=sk_dark),
])

# Étoile à 5 branches extrudée
me = bpy.data.meshes.new("star")
bm = bmesh.new()
pts = []
for i in range(10):
    a = math.pi / 2 + i * math.pi / 5
    r = 0.45 if i % 2 == 0 else 0.19
    pts.append(bm.verts.new((math.cos(a) * r, 0, math.sin(a) * r)))
face = bm.faces.new(pts)
ext = bmesh.ops.extrude_face_region(bm, geom=[face])
bmesh.ops.translate(bm, verts=[v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)], vec=(0, 0.12, 0))
bm.to_mesh(me)
bm.free()
star = bpy.data.objects.new("symbol_star", me)
bpy.context.collection.objects.link(star)
assign(star, mat("sym_star", VIOLET, 4.0))
export("symbol_star", [star])

# --- Nouveaux symboles (brief Lasergame Evolution) ---------------------------------
bpy.ops.mesh.primitive_torus_add(major_radius=0.35, minor_radius=0.06, major_segments=16, minor_segments=6,
                                 rotation=(math.radians(90), 0, 0))
tor = assign(bpy.context.active_object, mat("sym_teleport", CYAN, 4.0))
export("symbol_teleport", [tor, ico(0.12, 1, material=mat("sym_teleport", CYAN, 4.0))])

sm_i = mat("sym_invert", RED, 4.0)
export("symbol_invert", [cube((0.6, 0.1, 0.12), loc=(0, 0, 0.25), material=sm_i),
                         cube((0.12, 0.1, 0.6), loc=(0, 0, 0.25), material=sm_i),
                         cube((0.6, 0.1, 0.12), loc=(0, 0, -0.3), material=sm_i)])

sm_w = mat("sym_weapon", GOLD, 4.0)
export("symbol_weapon", [cone(0.08, 0, 0.7, loc=(x, 0, 0), verts=4, material=sm_w) for x in (-0.25, 0, 0.25)]
       + [cube((0.7, 0.1, 0.1), loc=(0, 0, -0.35), material=sm_w)])

sm_s = mat("sym_sound", VIOLET, 4.0)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.15, segments=8, ring_count=6, location=(-0.12, 0, -0.3))
export("symbol_sound", [assign(bpy.context.active_object, sm_s),
                        cube((0.06, 0.06, 0.65), loc=(0.0, 0, 0.0), material=sm_s),
                        cube((0.28, 0.06, 0.08), loc=(0.13, 0, 0.3), material=sm_s)])

sm_a = mat("sym_accessory", GREEN, 4.0)
export("symbol_accessory", [cone(0.35, 0, 0.45, loc=(0, 0, -0.2), verts=4, rot=(math.pi, 0, 0), material=sm_a),
                            cone(0.35, 0.2, 0.2, loc=(0, 0, 0.12), verts=4, material=sm_a)])

sm_x = mat("sym_scramble", CYAN, 4.0)
arrows = []
for k in range(4):
    a = k * math.pi / 2
    arrows.append(cube((0.35, 0.08, 0.08), loc=(math.cos(a) * 0.17, 0, math.sin(a) * 0.17), material=sm_x))
    arrows[-1].rotation_euler = (0, -a, 0)
    arrows.append(cone(0.12, 0, 0.18, loc=(math.cos(a) * 0.42, 0, math.sin(a) * 0.42), verts=3,
                       rot=(0, math.pi / 2 - a, 0), material=sm_x))
export("symbol_scramble", arrows)

# --- Bot tireur, projectile, accessoires -------------------------------------------
orange = (1.0, 0.54, 0.12)
export("enemy_shooter", [ico(0.38, 1, material=mat("shooter", orange, 2.5)),
                         cyl(0.07, 0.5, loc=(0, 0.4, 0), rot=(math.radians(90), 0, 0), verts=6,
                             material=mat("shooter_gun", GOLD, 4.0))])
export("projectile", [ico(0.18, 1, material=mat("projectile", orange, 5.0))])
bpy.ops.mesh.primitive_torus_add(major_radius=0.7, minor_radius=0.03, major_segments=20, minor_segments=4)
export("acc_shield", [assign(bpy.context.active_object, mat("acc_shield", CYAN, 2.0))])
export("acc_boots", [cube((0.22, 0.32, 0.14), loc=(x, 0.03, 0.07), material=mat("acc_boots", GOLD, 3.0))
                     for x in (-0.15, 0.15)])
export("acc_scope", [cyl(0.03, 0.5, verts=6, material=mat("acc_scope", RED, 3.0)),
                     ico(0.07, 1, loc=(0, 0, 0.27), material=mat("acc_scope", RED, 3.0))])

print("Terminé ->", OUT)
