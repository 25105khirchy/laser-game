"""
Neon Maze — NDI 2026 : ennemis = mini-monstres armés (Blender 4.x / 5.x).

Usage (depuis la racine du projet Godot) :
    blender -b --factory-startup -P tools/blender/generate_monsters.py -- assets/models

Exporte (glTF 2.0 binaire, Y-up) :
  enemy.glb          gobelin cornu : massue à pointes + bouclier (ennemi standard)
  enemy_weak.glb     slime violet à œil unique : bâton qui ralentit (labyrinthe mouvant)
  enemy_shooter.glb  diablotin cyclope : blaster laser (bot qui tire)

Conventions : 1 unité = 1 m, ORIGINE AU SOL, l'avant regarde +Y dans Blender
(= -Z dans Godot). Hauteur ~1,1 m (mini-monstres, plus petits que le joueur).
Le canon du blaster est à 1,0 m de haut (= BEAM_HEIGHT : les tirs partent de là).
Matériaux : couleurs mates + émission uniquement sur yeux / armes (lisibles de loin).
"""
import bpy
import math
import os
import sys

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else "assets/models")
os.makedirs(OUT, exist_ok=True)

_mats = {}


def mat(name, color, emission=0.0, metallic=0.0, rough=0.6):
    if name in _mats:
        return _mats[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    key = "Emission Color" if "Emission Color" in bsdf.inputs else "Emission"
    bsdf.inputs[key].default_value = (*color, 1)
    bsdf.inputs["Emission Strength"].default_value = emission
    _mats[name] = m
    return m


def _done(o, material, scale=None):
    if scale:
        o.scale = scale
        bpy.ops.object.transform_apply(scale=True, rotation=True)
    o.data.materials.clear()
    o.data.materials.append(material)
    return o


def ico(r, loc, material, sub=2, scale=None):
    bpy.ops.mesh.primitive_ico_sphere_add(radius=r, subdivisions=sub, location=loc)
    return _done(bpy.context.active_object, material, scale)


def cyl(r, depth, loc, material, rot=(0, 0, 0), verts=12, scale=None):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=depth, vertices=verts, location=loc, rotation=rot)
    return _done(bpy.context.active_object, material, scale)


def cone(r1, r2, depth, loc, material, rot=(0, 0, 0), verts=10):
    bpy.ops.mesh.primitive_cone_add(radius1=r1, radius2=r2, depth=depth, vertices=verts, location=loc, rotation=rot)
    return _done(bpy.context.active_object, material)


def box(size, loc, material, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    return _done(bpy.context.active_object, material, size)


def export(name, objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = name
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")   # origine au sol
    bpy.ops.object.shade_smooth()
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB",
                              use_selection=True, export_apply=True, export_yup=True)
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    bpy.data.objects.remove(obj, do_unlink=True)
    print("exporté : %s (%d triangles)" % (name, tris))


bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()

DARK = mat("dark", (0.05, 0.05, 0.06), rough=0.8)
METAL = mat("metal", (0.45, 0.46, 0.5), metallic=0.9, rough=0.35)
BONE = mat("bone", (0.85, 0.80, 0.66), rough=0.7)
WHITE = mat("eye_white", (0.95, 0.95, 0.92), rough=0.3)
WOOD = mat("wood", (0.35, 0.2, 0.1), rough=0.9)

# =============================================================================
# 1. Gobelin cornu (ennemi standard, rouge) : massue à pointes + bouclier
# =============================================================================
SKIN = mat("goblin_skin", (0.62, 0.12, 0.10), rough=0.7)
EYE_Y = mat("goblin_eye", (1.0, 0.85, 0.1), emission=6.0)
SPIKE = mat("goblin_spike", (1.0, 0.18, 0.3), emission=4.0)
g = []
for s in (-1, 1):
    g.append(cyl(0.085, 0.32, (s * 0.13, 0, 0.17), SKIN))                       # jambes
    g.append(box((0.15, 0.24, 0.08), (s * 0.13, 0.04, 0.04), DARK))              # pieds
    g.append(cyl(0.06, 0.34, (s * 0.36, 0.06, 0.6), SKIN, rot=(0.35, s * 0.3, 0)))   # bras
    g.append(ico(0.08, (s * 0.39, 0.13, 0.45), SKIN, sub=1))                     # mains
    g.append(cone(0.065, 0.0, 0.24, (s * 0.17, 0.0, 1.2), BONE, rot=(0, s * 0.5, 0)))   # cornes
    g.append(cone(0.07, 0.0, 0.2, (s * 0.27, 0.0, 1.0), SKIN, rot=(0, s * math.radians(80), 0)))  # oreilles
    g.append(ico(0.055, (s * 0.09, 0.25, 1.0), EYE_Y, sub=1))                    # yeux lumineux
    g.append(box((0.035, 0.03, 0.07), (s * 0.06, 0.24, 0.86), BONE))              # crocs
g.append(ico(0.32, (0, 0, 0.56), SKIN, scale=(1.0, 0.85, 1.0)))                  # corps
g.append(box((0.62, 0.52, 0.07), (0, 0, 0.42), DARK))                            # ceinture
g.append(box((0.1, 0.04, 0.09), (0, 0.27, 0.42), METAL))                          # boucle
g.append(ico(0.26, (0, 0.04, 0.98), SKIN))                                        # tête
# Massue à pointes (main droite)
g.append(cyl(0.035, 0.5, (0.39, 0.22, 0.62), WOOD, rot=(-0.6, 0, 0)))
g.append(ico(0.12, (0.39, 0.36, 0.84), METAL, sub=1))
for a in range(6):
    ang = a * math.tau / 6
    g.append(cone(0.035, 0.0, 0.12, (0.39 + 0.13 * math.cos(ang), 0.36, 0.84 + 0.13 * math.sin(ang)),
                  SPIKE, rot=(0, math.pi / 2 - ang, 0), verts=6))
g.append(cone(0.035, 0.0, 0.14, (0.39, 0.36, 0.99), SPIKE, verts=6))
# Bouclier rond (bras gauche)
g.append(cyl(0.2, 0.05, (-0.44, 0.12, 0.6), METAL, rot=(0, math.pi / 2, 0), verts=16))
g.append(cyl(0.07, 0.06, (-0.47, 0.12, 0.6), SPIKE, rot=(0, math.pi / 2, 0), verts=10))
export("enemy", g)

# =============================================================================
# 2. Slime violet (ennemi faible : ralentit) : œil unique + bâton de givre
# =============================================================================
GOO = mat("slime_goo", (0.42, 0.16, 0.7), emission=0.25, rough=0.25)
ORB = mat("slime_orb", (0.75, 0.4, 1.0), emission=6.0)
PUPIL = mat("slime_pupil", (0.05, 0.0, 0.1), rough=0.2)
w = [ico(0.42, (0, 0, 0.36), GOO, sub=3, scale=(1.0, 1.0, 0.85))]               # corps gélatineux
for a in range(7):                                                                # gouttes au sol
    ang = a * math.tau / 7
    w.append(ico(0.1, (0.38 * math.cos(ang), 0.38 * math.sin(ang), 0.06), GOO, sub=1))
w.append(ico(0.15, (0, 0.3, 0.5), WHITE))                                        # grand œil
w.append(ico(0.07, (0, 0.43, 0.52), PUPIL, sub=1))
for s in (-1, 1):
    w.append(cyl(0.02, 0.28, (s * 0.15, -0.05, 0.78), GOO, rot=(0, s * 0.4, 0), verts=6))   # antennes
    w.append(ico(0.045, (s * 0.21, -0.05, 0.91), ORB, sub=1))
w.append(ico(0.09, (0.36, 0.12, 0.45), GOO, sub=1))                              # "main"
w.append(cyl(0.03, 0.95, (0.4, 0.12, 0.5), WOOD))                                # bâton
w.append(ico(0.11, (0.4, 0.12, 1.02), ORB, sub=2))                               # orbe de givre
for a in range(4):
    ang = a * math.tau / 4
    w.append(cone(0.03, 0.0, 0.1, (0.4 + 0.11 * math.cos(ang), 0.12 + 0.11 * math.sin(ang), 1.02),
                  ORB, rot=(math.pi / 2, 0, ang - math.pi / 2), verts=5))
export("enemy_weak", w)

# =============================================================================
# 3. Diablotin cyclope (bot tireur, orange) : blaster laser à 1 m de haut
# =============================================================================
IMP = mat("imp_skin", (0.75, 0.36, 0.08), rough=0.65)
GLOW = mat("imp_glow", (1.0, 0.55, 0.12), emission=6.0)
GUN = mat("imp_gun", (0.12, 0.12, 0.14), metallic=0.8, rough=0.4)
sh = []
for s in (-1, 1):
    sh.append(cyl(0.08, 0.3, (s * 0.12, -0.02, 0.17), IMP, rot=(-0.2, 0, 0)))    # jambes
    sh.append(box((0.13, 0.22, 0.07), (s * 0.12, 0.04, 0.035), DARK))            # pieds
    sh.append(cone(0.05, 0.0, 0.16, (s * 0.12, -0.02, 1.2), DARK, rot=(0, s * 0.35, 0)))  # petites cornes
sh.append(ico(0.3, (0, 0, 0.6), IMP, scale=(1.0, 0.9, 1.1)))                     # corps
sh.append(ico(0.21, (0, 0.04, 1.03), IMP))                                       # tête
sh.append(ico(0.085, (0, 0.21, 1.05), WHITE, sub=2))                             # œil cyclope
sh.append(ico(0.045, (0, 0.28, 1.05), GLOW, sub=1))                              # pupille lumineuse
sh.append(cyl(0.12, 0.35, (0, -0.3, 0.68), GUN, verts=10))                       # réservoir dorsal
sh.append(cyl(0.05, 0.37, (0, -0.3, 0.68), GLOW, verts=8))                       # énergie visible
# Blaster tenu à deux mains, canon vers l'avant (+Y) à 1,0 m de haut
sh.append(box((0.14, 0.32, 0.16), (0.14, 0.24, 0.97), GUN))
sh.append(cyl(0.055, 0.42, (0.14, 0.58, 1.0), GUN, rot=(math.pi / 2, 0, 0), verts=12))
sh.append(cyl(0.07, 0.06, (0.14, 0.8, 1.0), GLOW, rot=(math.pi / 2, 0, 0), verts=12))   # bouche du canon
sh.append(box((0.04, 0.2, 0.03), (0.14, 0.3, 1.07), GLOW))                       # jauge
sh.append(box((0.06, 0.08, 0.16), (0.14, 0.16, 0.84), GUN))                      # poignée
for s in (-1, 1):
    sh.append(cyl(0.055, 0.32, (s * 0.2 if s < 0 else 0.26, 0.12, 0.84), IMP, rot=(1.1, s * 0.4, 0)))   # bras
export("enemy_shooter", sh)
