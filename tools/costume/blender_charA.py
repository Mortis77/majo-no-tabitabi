"""角色 A（黑发短发，深绿短袍）—— 从零构建的完整人物。

    blender -b --python tools/costume/blender_charA.py

包含：人体、黑色短发、五官、深绿短袍、灰褐披肩、灰衬衫、腰带、长裤、短靴、匕首、小包。
身高 1.55，七头身。Z 向上，脚底 Z=0，面朝 -Y（Blender 惯例，导出后朝 +Z）。
"""
import bpy
import bmesh
import math
import os

OUT = os.path.abspath("E:/魔女之旅游戏开发/assets/models/chars/antq_charA.glb")

H = 1.55
CHIN = 1.33
SHOULDER = 1.255
BUST = 1.150
WAIST = 1.020
HIP = 0.920
KNEE = 0.470
ANKLE = 0.080

SKIN = (0.84, 0.71, 0.60)
HAIR = (0.10, 0.09, 0.11)
CLOTH_GREEN = (0.13, 0.24, 0.19)
CLOTH_SHAWL = (0.20, 0.18, 0.15)
CLOTH_SHIRT = (0.42, 0.40, 0.37)
CLOTH_PANTS = (0.19, 0.18, 0.17)
LEATHER = (0.22, 0.14, 0.09)
BOOT = (0.29, 0.21, 0.15)
BLADE = (0.62, 0.62, 0.64)

bpy.ops.wm.read_factory_settings(use_empty=True)
for o in list(bpy.context.scene.objects):
    if o.type == 'MESH':
        bpy.data.objects.remove(o, do_unlink=True)


# ---- 基础工具 ----------------------------------------------------------------
def new_mesh(name):
    me = bpy.data.meshes.new(name)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob, me


def finish(ob, rgb, rough=0.85, sub=2, metal=0.0):
    for p in ob.data.polygons:
        p.use_smooth = True
    if sub:
        m = ob.modifiers.new("subsurf", 'SUBSURF')
        m.levels = sub
        m.render_levels = sub
    mat = bpy.data.materials.get(ob.name + "_mat") or bpy.data.materials.new(ob.name + "_mat")
    mat.use_nodes = True
    b = mat.node_tree.nodes.get("Principled BSDF")
    if b:
        b.inputs["Base Color"].default_value = (*rgb, 1.0)
        b.inputs["Roughness"].default_value = rough
        b.inputs["Metallic"].default_value = metal
    ob.data.materials.append(mat)


def loft(name, rows, segs=32, caps=True):
    ob, me = new_mesh(name)
    bm = bmesh.new()
    grid = []
    for (z, rx, rz, dy) in rows:
        row = []
        for s in range(segs):
            a = 2 * math.pi * s / segs
            row.append(bm.verts.new((math.sin(a) * rx, math.cos(a) * rz + dy, z)))
        grid.append(row)
    for r in range(len(rows) - 1):
        for s in range(segs):
            try:
                bm.faces.new((grid[r][s], grid[r][(s + 1) % segs],
                              grid[r + 1][(s + 1) % segs], grid[r + 1][s]))
            except ValueError:
                pass
    if caps:
        for row, flip in ((grid[0], True), (grid[-1], False)):
            try:
                bm.faces.new(list(reversed(row)) if flip else row)
            except ValueError:
                pass
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    return ob


def limb(name, pts, radii, segs=18, caps=True):
    ob, me = new_mesh(name)
    bm = bmesh.new()
    grid = []
    n = len(pts)
    for i, (p, rad) in enumerate(zip(pts, radii)):
        if i == 0:
            d = [pts[1][k] - p[k] for k in range(3)]
        elif i == n - 1:
            d = [p[k] - pts[i - 1][k] for k in range(3)]
        else:
            d = [pts[i + 1][k] - pts[i - 1][k] for k in range(3)]
        ln = math.sqrt(sum(v * v for v in d)) or 1.0
        d = [v / ln for v in d]
        up = [0, 0, 1] if abs(d[2]) < 0.9 else [1, 0, 0]
        u = [d[1] * up[2] - d[2] * up[1], d[2] * up[0] - d[0] * up[2], d[0] * up[1] - d[1] * up[0]]
        lu = math.sqrt(sum(v * v for v in u)) or 1.0
        u = [v / lu for v in u]
        v2 = [d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0]]
        row = []
        for s in range(segs):
            a = 2 * math.pi * s / segs
            off = [u[k] * math.sin(a) * rad[0] + v2[k] * math.cos(a) * rad[1] for k in range(3)]
            row.append(bm.verts.new((p[0] + off[0], p[1] + off[1], p[2] + off[2])))
        grid.append(row)
    for r in range(n - 1):
        for s in range(segs):
            try:
                bm.faces.new((grid[r][s], grid[r][(s + 1) % segs],
                              grid[r + 1][(s + 1) % segs], grid[r + 1][s]))
            except ValueError:
                pass
    if caps:
        for row, flip in ((grid[0], True), (grid[-1], False)):
            try:
                bm.faces.new(list(reversed(row)) if flip else row)
            except ValueError:
                pass
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    return ob


def shell(name, rows, segs=32, span=2 * math.pi, start=0.0):
    """开口的壳（用于布料和头发）：只铺一段圆弧，不封口。"""
    ob, me = new_mesh(name)
    bm = bmesh.new()
    grid = []
    for (z, rx, rz, dy) in rows:
        row = []
        for s in range(segs + 1):
            a = start + span * s / segs
            row.append(bm.verts.new((math.sin(a) * rx, math.cos(a) * rz + dy, z)))
        grid.append(row)
    for r in range(len(rows) - 1):
        for s in range(segs):
            try:
                bm.faces.new((grid[r][s], grid[r][s + 1], grid[r + 1][s + 1], grid[r + 1][s]))
            except ValueError:
                pass
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    return ob


# ---- 人体 --------------------------------------------------------------------
torso = loft("antqA_torso", [
    (SHOULDER + 0.020, 0.130, 0.082, 0.000),
    (SHOULDER, 0.155, 0.093, 0.000),
    (1.215, 0.152, 0.096, 0.004),
    (BUST, 0.138, 0.108, 0.010),
    (1.090, 0.126, 0.100, 0.006),
    (WAIST, 0.106, 0.086, 0.000),
    (0.975, 0.112, 0.090, -0.002),
    (HIP + 0.030, 0.132, 0.100, -0.004),
    (HIP, 0.138, 0.104, -0.004),
    (0.880, 0.132, 0.100, -0.002),
], segs=40)
finish(torso, SKIN)

neck = loft("antqA_neck", [
    (SHOULDER + 0.010, 0.052, 0.048, 0.004),
    (1.290, 0.048, 0.045, 0.006),
    (CHIN + 0.005, 0.050, 0.047, 0.004),
], segs=24)
finish(neck, SKIN)

head = loft("antqA_head", [
    (CHIN - 0.010, 0.038, 0.042, 0.004),
    (CHIN + 0.012, 0.062, 0.070, 0.004),
    (1.365, 0.082, 0.090, 0.002),
    (1.400, 0.092, 0.100, 0.000),
    (1.440, 0.098, 0.106, -0.002),
    (1.480, 0.096, 0.104, -0.004),
    (1.515, 0.084, 0.092, -0.006),
    (1.540, 0.058, 0.064, -0.008),
    (H - 0.004, 0.026, 0.030, -0.008),
], segs=40)
finish(head, SKIN)


def arm(side):
    s = side
    pts = [(s * 0.150, 0, 1.245), (s * 0.200, -0.004, 1.235), (s * 0.270, -0.006, 1.225),
           (s * 0.345, -0.006, 1.215), (s * 0.420, -0.004, 1.208), (s * 0.480, 0, 1.202),
           (s * 0.520, 0.002, 1.198)]
    rad = [(0.055, 0.052), (0.049, 0.047), (0.044, 0.042), (0.040, 0.038),
           (0.036, 0.034), (0.032, 0.030), (0.028, 0.027)]
    finish(limb("antqA_arm" + ('L' if s > 0 else 'R'), pts, rad, segs=18), SKIN)


def hand(side):
    s = side
    pts = [(s * 0.520, 0.002, 1.198), (s * 0.545, 0.002, 1.196),
           (s * 0.570, 0, 1.192), (s * 0.590, -0.002, 1.187)]
    rad = [(0.028, 0.027), (0.030, 0.020), (0.028, 0.018), (0.018, 0.012)]
    finish(limb("antqA_hand" + ('L' if s > 0 else 'R'), pts, rad, segs=14), SKIN)


def leg(side):
    s = side
    pts = [(s * 0.072, -0.004, HIP + 0.010), (s * 0.076, -0.006, 0.820), (s * 0.078, -0.008, 0.700),
           (s * 0.078, -0.006, 0.560), (s * 0.076, -0.002, KNEE), (s * 0.074, 0.004, 0.400),
           (s * 0.072, 0.008, 0.280), (s * 0.070, 0.010, 0.170), (s * 0.068, 0.010, ANKLE)]
    rad = [(0.088, 0.090), (0.082, 0.084), (0.072, 0.074), (0.060, 0.062), (0.052, 0.054),
           (0.048, 0.050), (0.042, 0.044), (0.034, 0.036), (0.028, 0.030)]
    finish(limb("antqA_leg" + ('L' if s > 0 else 'R'), pts, rad, segs=18), SKIN)


def foot(side):
    s = side
    pts = [(s * 0.068, 0.010, ANKLE), (s * 0.068, 0.010, 0.050),
           (s * 0.068, -0.020, 0.024), (s * 0.068, -0.070, 0.018), (s * 0.068, -0.105, 0.016)]
    rad = [(0.028, 0.030), (0.032, 0.034), (0.036, 0.040), (0.034, 0.036), (0.026, 0.026)]
    finish(limb("antqA_foot" + ('L' if s > 0 else 'R'), pts, rad, segs=14), SKIN)


arm(1); arm(-1); hand(1); hand(-1)
leg(1); leg(-1); foot(1); foot(-1)

# ---- 五官 --------------------------------------------------------------------
# 眼：扁球 + 深色瞳孔
for s in (1, -1):
    eye = loft("antqA_eye" + ('L' if s > 0 else 'R'), [
        (1.398, 0.020, 0.014, -0.086),
        (1.404, 0.026, 0.019, -0.090),
        (1.410, 0.020, 0.014, -0.086),
    ], segs=20)
    eye.location = (s * 0.045, 0, 0)
    finish(eye, (0.96, 0.95, 0.94), rough=0.4, sub=1)
    pup = loft("antqA_pupil" + ('L' if s > 0 else 'R'), [
        (1.400, 0.011, 0.010, -0.098),
        (1.406, 0.013, 0.012, -0.100),
        (1.412, 0.010, 0.009, -0.098),
    ], segs=16)
    pup.location = (s * 0.045, 0, 0)
    finish(pup, (0.22, 0.18, 0.16), rough=0.3, sub=1)

# 眉
for s in (1, -1):
    brow = loft("antqA_brow" + ('L' if s > 0 else 'R'), [
        (1.428, 0.024, 0.006, -0.090),
        (1.432, 0.026, 0.007, -0.092),
    ], segs=12)
    brow.location = (s * 0.046, 0, 0)
    finish(brow, HAIR, rough=0.9, sub=1)

# 鼻：小凸起
nose = loft("antqA_nose", [
    (1.360, 0.012, 0.008, -0.096),
    (1.372, 0.016, 0.014, -0.104),
    (1.384, 0.012, 0.010, -0.100),
], segs=14)
finish(nose, SKIN, sub=1)

# 嘴：细横条
mouth = loft("antqA_mouth", [
    (1.336, 0.020, 0.005, -0.094),
    (1.339, 0.022, 0.006, -0.096),
], segs=12)
finish(mouth, (0.55, 0.40, 0.38), rough=0.7, sub=1)

# ---- 头发：黑色短发，中分刘海 + 两侧碎发 + 后脑 ------------------------------
# 头顶罩
cap = shell("antqA_hair_cap", [
    (1.420, 0.100, 0.108, -0.002),
    (1.450, 0.104, 0.112, -0.004),
    (1.490, 0.102, 0.110, -0.006),
    (1.528, 0.086, 0.094, -0.008),
    (1.552, 0.050, 0.056, -0.010),
    (1.562, 0.018, 0.020, -0.010),
], segs=40, span=2 * math.pi, start=0.0)
finish(cap, HAIR, rough=0.92, sub=1)

# 刘海：前额一片，中间分开
fringe = shell("antqA_hair_fringe", [
    (1.500, 0.098, 0.106, -0.004),
    (1.478, 0.104, 0.114, -0.004),
    (1.452, 0.106, 0.118, -0.002),
    (1.428, 0.104, 0.116, 0.000),
    (1.412, 0.098, 0.110, 0.002),
], segs=36, span=math.pi * 0.72, start=math.pi - math.pi * 0.36)
finish(fringe, HAIR, rough=0.92, sub=1)

# 两侧碎发
for s in (1, -1):
    sd = shell("antqA_hair_side" + ('L' if s > 0 else 'R'), [
        (1.470, 0.100, 0.104, -0.004),
        (1.430, 0.104, 0.108, -0.002),
        (1.390, 0.100, 0.104, 0.000),
        (1.352, 0.086, 0.090, 0.002),
        (1.330, 0.070, 0.074, 0.004),
    ], segs=16, span=math.pi * 0.30, start=(math.pi * 0.5 if s > 0 else -math.pi * 0.5) - math.pi * 0.15)
    finish(sd, HAIR, rough=0.92, sub=1)

# 后脑
back = shell("antqA_hair_back", [
    (1.480, 0.100, 0.106, -0.006),
    (1.440, 0.104, 0.112, -0.006),
    (1.395, 0.100, 0.108, -0.004),
    (1.350, 0.086, 0.094, -0.002),
    (1.318, 0.066, 0.072, 0.000),
], segs=24, span=math.pi * 0.62, start=-math.pi * 0.31)
finish(back, HAIR, rough=0.92, sub=1)

# ---- 衣服：衬衫（内层）--------------------------------------------------------
shirt = loft("antqA_shirt", [
    (1.268, 0.152, 0.096, 0.000),
    (1.220, 0.156, 0.100, 0.002),
    (1.150, 0.144, 0.112, 0.008),
    (1.080, 0.130, 0.102, 0.006),
    (WAIST, 0.112, 0.090, 0.000),
    (0.980, 0.118, 0.094, -0.002),
], segs=36)
finish(shirt, CLOTH_SHIRT, rough=0.94, sub=1)

# 袖子：宽袖，袖口挽起露出小臂
for s in (1, -1):
    sgn = s
    sleeve = limb("antqA_sleeve" + (chr(76) if sgn > 0 else chr(82)), [
        (sgn * 0.142, 0.000, 1.250),
        (sgn * 0.200, -0.004, 1.238),
        (sgn * 0.270, -0.006, 1.228),
        (sgn * 0.340, -0.006, 1.218),
        (sgn * 0.400, -0.004, 1.210),
        (sgn * 0.436, 0.000, 1.205),
    ], [(0.064, 0.062), (0.062, 0.060), (0.060, 0.058),
        (0.060, 0.058), (0.062, 0.060), (0.068, 0.066)],
        segs=18)
    finish(sleeve, CLOTH_GREEN, rough=0.92, sub=1)
    cuff = limb("antqA_cuff" + (chr(76) if sgn > 0 else chr(82)), [
        (sgn * 0.430, 0.000, 1.206),
        (sgn * 0.452, 0.000, 1.204),
    ], [(0.070, 0.068), (0.072, 0.070)], segs=18)
    finish(cuff, (0.095, 0.175, 0.140), rough=0.94, sub=1)

# 短袍：肩到膝上，前开襟
robe = shell("antqA_robe", [
    (1.268, 0.162, 0.104, 0.000),
    (1.220, 0.168, 0.108, 0.002),
    (1.150, 0.158, 0.120, 0.008),
    (1.080, 0.146, 0.112, 0.006),
    (WAIST, 0.128, 0.100, 0.000),
    (0.960, 0.140, 0.110, -0.002),
    (0.880, 0.156, 0.122, -0.004),
    (0.780, 0.172, 0.136, -0.004),
    (0.680, 0.184, 0.146, -0.004),
    (0.600, 0.190, 0.152, -0.004),
], segs=56, span=2 * math.pi - 0.52, start=math.pi + 0.26)
finish(robe, CLOTH_GREEN, rough=0.92, sub=1)

# 披肩：盖住肩，深灰褐
shawl = shell("antqA_shawl", [
    (1.300, 0.108, 0.078, -0.004),
    (1.272, 0.166, 0.110, -0.002),
    (1.238, 0.186, 0.124, 0.000),
    (1.196, 0.190, 0.128, 0.002),
    (1.176, 0.190, 0.130, 0.002),
    (1.148, 0.186, 0.128, 0.004),
    (1.112, 0.168, 0.116, 0.006),
], segs=48)
finish(shawl, CLOTH_SHAWL, rough=0.95, sub=1)

# 发束：前额与两侧的尖角发片，打破头盔感
_strands = [
    (-0.070, 1.462, 1.404, 0.018, 0.012),
    (-0.036, 1.470, 1.396, 0.020, 0.012),
    (0.000, 1.474, 1.392, 0.022, 0.013),
    (0.036, 1.470, 1.396, 0.020, 0.012),
    (0.070, 1.462, 1.404, 0.018, 0.012),
    (-0.100, 1.436, 1.340, 0.016, 0.011),
    (0.100, 1.436, 1.340, 0.016, 0.011),
]
for k, (ox, z0, z1, r0, r1) in enumerate(_strands):
    st = limb("antqA_hair_s%d" % k, [
        (ox, -0.098, z0),
        (ox * 1.06, -0.106, (z0 + z1) * 0.5),
        (ox * 1.12, -0.110, z1),
    ], [(r0, r0 * 0.72), (r0 * 0.78, r0 * 0.56), (r1 * 0.4, r1 * 0.3)], segs=10)
    finish(st, HAIR, rough=0.92, sub=1)

# 腰带 + 小包 + 匕首
belt = loft("antqA_belt", [
    (1.048, 0.140, 0.108, 0.000),
    (1.022, 0.144, 0.111, 0.000),
    (0.998, 0.140, 0.108, 0.000),
], segs=40)
finish(belt, LEATHER, rough=0.6, sub=0)

pouch = loft("antqA_pouch", [
    (1.000, 0.028, 0.020, 0.000),
    (0.960, 0.034, 0.026, 0.000),
    (0.910, 0.032, 0.024, 0.000),
], segs=16)
pouch.location = (0.150, -0.060, 0)
finish(pouch, LEATHER, rough=0.85, sub=1)

dagger = loft("antqA_dagger", [
    (0.960, 0.012, 0.006, 0.000),
    (0.900, 0.014, 0.007, 0.000),
    (0.800, 0.010, 0.005, 0.000),
    (0.740, 0.004, 0.002, 0.000),
], segs=10)
dagger.location = (-0.150, -0.070, 0)
finish(dagger, BLADE, rough=0.35, sub=1, metal=0.7)

# 长裤（裤脚延到 0.30，跟靴口 0.34 咬住）
for s in (1, -1):
    sgn = s
    pants = limb("antqA_pants" + (chr(76) if sgn > 0 else chr(82)), [
        (sgn * 0.072, -0.004, HIP + 0.005),
        (sgn * 0.076, -0.006, 0.800),
        (sgn * 0.078, -0.006, 0.620),
        (sgn * 0.076, -0.002, KNEE),
        (sgn * 0.074, 0.004, 0.480),
        (sgn * 0.072, 0.006, 0.400),
        (sgn * 0.071, 0.007, 0.340),
        (sgn * 0.070, 0.008, 0.300),
    ], [(0.094, 0.096), (0.086, 0.088), (0.076, 0.078), (0.062, 0.064),
        (0.058, 0.060), (0.056, 0.058), (0.055, 0.057), (0.055, 0.057)], segs=18)
    finish(pants, CLOTH_PANTS, rough=0.93, sub=1)

# 短靴
for s in (1, -1):
    sgn = s
    boot = limb("antqA_boot" + (chr(76) if sgn > 0 else chr(82)), [
        (sgn * 0.072, 0.004, 0.340),
        (sgn * 0.072, 0.006, 0.280),
        (sgn * 0.070, 0.008, 0.210),
        (sgn * 0.070, 0.008, 0.150),
        (sgn * 0.068, 0.006, 0.090),
        (sgn * 0.068, 0.000, 0.036),
        (sgn * 0.068, -0.040, 0.022),
        (sgn * 0.068, -0.092, 0.018),
    ], [(0.058, 0.060), (0.056, 0.058), (0.056, 0.058), (0.055, 0.057),
        (0.053, 0.055), (0.048, 0.052), (0.042, 0.046), (0.034, 0.034)], segs=16)
    finish(boot, BOOT, rough=0.8, sub=1)
# ---- 导出 --------------------------------------------------------------------
for o in bpy.context.scene.objects:
    if o.type == 'MESH':
        o.data.name = o.name

print("OBJECTS:", len([o for o in bpy.context.scene.objects if o.type == 'MESH']))
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=False, export_apply=True)
print("EXPORTED", OUT, os.path.getsize(OUT) if os.path.exists(OUT) else 0)
