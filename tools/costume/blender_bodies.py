"""从零构建骨董堂四个角色的人体。

    blender -b --python tools/costume/blender_bodies.py

不用任何现成模型，全部按三视图的比例和轮廓放样出来。
身高 1.55，七头身（头高 0.22）。Z 向上，脚底 Z=0，面朝 -Y。
"""
import bpy
import bmesh
import math
import os

OUT = os.path.abspath("E:/魔女之旅游戏开发/assets/models/chars/antq_bodies.glb")

# ---- 七头身比例（身高 1.55）-------------------------------------------------
H = 1.55
HEAD_TOP = H
CHIN = 1.33
SHOULDER = 1.255
BUST = 1.150
WAIST = 1.020
HIP = 0.920
KNEE = 0.470
ANKLE = 0.080


def new_mesh(name):
    me = bpy.data.meshes.new(name)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob, me


def finish(ob, rgb, rough=0.85, sub=2):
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
    ob.data.materials.append(mat)


def loft(name, rows, segs=32, closed_ends=True):
    """rows = [(z, rx, rz, y_offset)]，绕 Z 轴放样一圈闭合截面。"""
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
            a = grid[r][s]
            b = grid[r][(s + 1) % segs]
            c = grid[r + 1][s]
            d = grid[r + 1][(s + 1) % segs]
            try:
                bm.faces.new((a, b, d, c))
            except ValueError:
                pass
    if closed_ends:
        for row, flip in ((grid[0], True), (grid[-1], False)):
            try:
                f = bm.faces.new(list(reversed(row)) if flip else row)
            except ValueError:
                pass
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    return ob


def limb(name, pts, radii, segs=20, closed=True):
    """沿一串 3D 点放样。pts = [(x,y,z)]，radii = [(rx,rz)] 等长。"""
    ob, me = new_mesh(name)
    bm = bmesh.new()
    grid = []
    n = len(pts)
    for i, (p, rad) in enumerate(zip(pts, radii)):
        # 用相邻点求切线，构造截面基
        if i == 0:
            d = [pts[1][k] - p[k] for k in range(3)]
        elif i == n - 1:
            d = [p[k] - pts[i - 1][k] for k in range(3)]
        else:
            d = [pts[i + 1][k] - pts[i - 1][k] for k in range(3)]
        ln = math.sqrt(sum(v * v for v in d)) or 1.0
        d = [v / ln for v in d]
        # 任取一个正交向量
        up = [0, 0, 1] if abs(d[2]) < 0.9 else [1, 0, 0]
        u = [d[1] * up[2] - d[2] * up[1], d[2] * up[0] - d[0] * up[2], d[0] * up[1] - d[1] * up[0]]
        lu = math.sqrt(sum(v * v for v in u)) or 1.0
        u = [v / lu for v in u]
        v = [d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0]]
        row = []
        for s in range(segs):
            a = 2 * math.pi * s / segs
            off = [u[k] * math.sin(a) * rad[0] + v[k] * math.cos(a) * rad[1] for k in range(3)]
            row.append(bm.verts.new((p[0] + off[0], p[1] + off[1], p[2] + off[2])))
        grid.append(row)
    for r in range(n - 1):
        for s in range(segs):
            a = grid[r][s]
            b = grid[r][(s + 1) % segs]
            c = grid[r + 1][s]
            d2 = grid[r + 1][(s + 1) % segs]
            try:
                bm.faces.new((a, b, d2, c))
            except ValueError:
                pass
    if closed:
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


SKIN = (0.83, 0.70, 0.60)

# ---- 躯干：肩到胯，截面按解剖曲线收放 ----------------------------------------
torso = loft(
    "antq_body_torso",
    [
        (SHOULDER + 0.020, 0.130, 0.082, 0.000),
        (SHOULDER, 0.155, 0.093, 0.000),
        (1.215, 0.152, 0.096, 0.004),
        (BUST, 0.138, 0.108, 0.010),   # 胸前略前凸
        (1.090, 0.126, 0.100, 0.006),
        (WAIST, 0.106, 0.086, 0.000),
        (0.975, 0.112, 0.090, -0.002),
        (HIP + 0.030, 0.132, 0.100, -0.004),
        (HIP, 0.138, 0.104, -0.004),
        (0.880, 0.132, 0.100, -0.002),
    ],
    segs=40,
)
finish(torso, SKIN)

# ---- 颈 + 头 ----------------------------------------------------------------
neck = loft(
    "antq_body_neck",
    [
        (SHOULDER + 0.010, 0.052, 0.048, 0.004),
        (1.290, 0.048, 0.045, 0.006),
        (CHIN + 0.005, 0.050, 0.047, 0.004),
    ],
    segs=24,
)
finish(neck, SKIN)

# 头：球体拉成蛋形，下巴收窄
head = loft(
    "antq_body_head",
    [
        (CHIN - 0.010, 0.038, 0.042, 0.004),
        (CHIN + 0.012, 0.062, 0.070, 0.004),
        (1.365, 0.082, 0.090, 0.002),
        (1.400, 0.092, 0.100, 0.000),
        (1.440, 0.098, 0.106, -0.002),
        (1.480, 0.096, 0.104, -0.004),
        (1.515, 0.084, 0.092, -0.006),
        (1.540, 0.058, 0.064, -0.008),
        (HEAD_TOP - 0.004, 0.026, 0.030, -0.008),
    ],
    segs=40,
)
finish(head, SKIN)

# ---- 手臂：肩关节到手腕，两段略微弯曲 ----------------------------------------
def make_arm(side):
    s = side
    pts = [
        (s * 0.150, 0.000, 1.245),
        (s * 0.200, -0.004, 1.235),
        (s * 0.270, -0.006, 1.225),
        (s * 0.345, -0.006, 1.215),
        (s * 0.420, -0.004, 1.208),
        (s * 0.480, 0.000, 1.202),
        (s * 0.520, 0.002, 1.198),
    ]
    radii = [
        (0.055, 0.052), (0.049, 0.047), (0.044, 0.042),
        (0.040, 0.038), (0.036, 0.034), (0.032, 0.030), (0.028, 0.027),
    ]
    ob = limb("antq_body_arm" + ('L' if s > 0 else 'R'), pts, radii, segs=20)
    finish(ob, SKIN)
    return ob


# ---- 手：简化成掌 + 拇指凸起 --------------------------------------------------
def make_hand(side):
    s = side
    pts = [
        (s * 0.520, 0.002, 1.198),
        (s * 0.545, 0.002, 1.196),
        (s * 0.570, 0.000, 1.192),
        (s * 0.590, -0.002, 1.187),
    ]
    radii = [(0.028, 0.027), (0.030, 0.020), (0.028, 0.018), (0.018, 0.012)]
    ob = limb("antq_body_hand" + ('L' if s > 0 else 'R'), pts, radii, segs=16)
    finish(ob, SKIN)
    return ob


# ---- 腿：胯到脚踝，膝略有弯曲 ------------------------------------------------
def make_leg(side):
    s = side
    pts = [
        (s * 0.072, -0.004, HIP + 0.010),
        (s * 0.076, -0.006, 0.820),
        (s * 0.078, -0.008, 0.700),
        (s * 0.078, -0.006, 0.560),
        (s * 0.076, -0.002, KNEE),
        (s * 0.074, 0.004, 0.400),
        (s * 0.072, 0.008, 0.280),
        (s * 0.070, 0.010, 0.170),
        (s * 0.068, 0.010, ANKLE),
    ]
    radii = [
        (0.088, 0.090), (0.082, 0.084), (0.072, 0.074),
        (0.060, 0.062), (0.052, 0.054), (0.048, 0.050),
        (0.042, 0.044), (0.034, 0.036), (0.028, 0.030),
    ]
    ob = limb("antq_body_leg" + ('L' if s > 0 else 'R'), pts, radii, segs=20)
    finish(ob, SKIN)
    return ob


# ---- 脚 ---------------------------------------------------------------------
def make_foot(side):
    s = side
    pts = [
        (s * 0.068, 0.010, ANKLE),
        (s * 0.068, 0.010, 0.050),
        (s * 0.068, -0.020, 0.024),
        (s * 0.068, -0.070, 0.018),
        (s * 0.068, -0.105, 0.016),
    ]
    radii = [(0.028, 0.030), (0.032, 0.034), (0.036, 0.040), (0.034, 0.036), (0.026, 0.026)]
    ob = limb("antq_body_foot" + ('L' if s > 0 else 'R'), pts, radii, segs=16)
    finish(ob, SKIN)
    return ob


make_arm(1)
make_arm(-1)
make_hand(1)
make_hand(-1)
make_leg(1)
make_leg(-1)
make_foot(1)
make_foot(-1)

for o in bpy.context.scene.objects:
    if o.type == 'MESH':
        o.data.name = o.name

print("OBJECTS:", sorted(o.name for o in bpy.context.scene.objects if o.type == 'MESH'))

bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=False, export_apply=True)
print("EXPORTED", OUT, os.path.getsize(OUT) if os.path.exists(OUT) else 0)
