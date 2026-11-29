"""骨董堂四种成员的外衣部件（三视图参考建模）。

    blender -b --python tools/costume/blender_antiquarian4.py

四套对应现有四个敌人：
  robe    深绿短袍 + 灰褐披肩      → raider（黑帚强盗）
  cloak   深蓝连帽短斗篷 + 围裙    → thief（扒手魔女）
  gown    枣红长袍 + 米色围裙      → antiquarian（骨董堂掮客）
  jacket  深棕盘扣短夹克 + 腰带    → caster（拦路魔法使）

坐标与 char_villager_b 对齐：脚底 Z=0，头球中心 1.400 半径 0.112，头顶 1.512。
导出 glb 时 Blender 自动转 glTF 的 Y-up。
"""
import bpy
import bmesh
import math
import os

OUT = os.path.abspath("E:/魔女之旅游戏开发/assets/models/chars/antq_four_parts.glb")

bpy.ops.wm.read_factory_settings(use_empty=True)

# ---- 人体参考（只用于对齐，导出前会删掉） -----------------------------------
HEAD_C, HEAD_R = 1.400, 0.112
SHOULDER_Y = 1.28
HIP_Y = 0.92
KNEE_Y = 0.48
CHEST_RX, CHEST_RZ = 0.135, 0.105


def new_mesh(name):
    me = bpy.data.meshes.new(name)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob, me


def finish(ob, rgb, rough=0.9, metallic=0.0, sub=1):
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
        b.inputs["Metallic"].default_value = metallic
    ob.data.materials.append(mat)


def ring_body(name, rows, segs=80, gap=0.0, gap_center=0.0, folds=None, sag=0.0):
    """按 [z, rx, rz, cz] 行放样一圈布料。gap 是开口半角（弧度）。"""
    ob, me = new_mesh(name)
    bm = bmesh.new()
    grid = []
    for r, (z, rx, rz, cz) in enumerate(rows):
        t = r / max(1, len(rows) - 1)
        row = []
        span = 2 * math.pi - 2 * gap
        for s in range(segs + (0 if gap > 0 else 1)):
            u = s / segs
            ang = gap_center + gap + span * u
            f = 1.0
            if folds is not None:
                f = 1.0 + folds(t, ang)
            dz = sag * math.sin(u * math.pi) * (t ** 1.6)
            row.append(bm.verts.new((math.sin(ang) * rx * f, math.cos(ang) * rz * f, z - dz)))
        grid.append(row)
    n = len(grid[0])
    for r in range(len(rows) - 1):
        for s in range(n - 1 if gap > 0 else n):
            a = grid[r][s]
            b = grid[r][(s + 1) % n]
            c = grid[r + 1][s]
            d = grid[r + 1][(s + 1) % n]
            try:
                bm.faces.new((a, b, d, c))
            except ValueError:
                pass
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    return ob


ARM_Y = 1.200      # 实测：手臂顶点最密集的一层
ARM_Z = -0.038     # 实测：手臂在前后方向略偏后


def ring_arm(name, rows, segs=24):
    """沿 +X 轴放样一只袖子。rows = [x, ry, rz]，y/z 由 ARM_Y / ARM_Z 固定。"""
    ob, me = new_mesh(name)
    bm = bmesh.new()
    grid = []
    for r, (x, ry, rz) in enumerate(rows):
        t = r / max(1, len(rows) - 1)
        row = []
        for s in range(segs + 1):
            a = 2 * math.pi * s / segs
            f = 1.0 + 0.022 * math.cos(7 * a + 0.9 * t)
            row.append(bm.verts.new((x, ARM_Y + math.sin(a) * ry * f, ARM_Z + math.cos(a) * rz * f)))
        grid.append(row)
    for r in range(len(rows) - 1):
        for s in range(segs):
            a = grid[r][s]
            b = grid[r][s + 1]
            c = grid[r + 1][s]
            d = grid[r + 1][s + 1]
            try:
                bm.faces.new((a, b, d, c))
            except ValueError:
                pass
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    return ob


def mirror_x(ob):
    ob.scale.x = -1
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    ob.select_set(False)


# ---- 1. 黑发青年：深绿短袍 + 灰褐披肩 ----------------------------------------
# 短袍：肩到下摆，V 领，袖口宽大（袖子另做）
robe = ring_body(
    "antqA_robe",
    [
        [SHOULDER_Y, 0.128, 0.100, 0.0],
        [1.22, 0.140, 0.110, 0.0],
        [1.10, 0.146, 0.116, 0.0],
        [0.98, 0.151, 0.121, 0.0],
        [0.86, 0.161, 0.130, 0.0],
        [0.74, 0.174, 0.140, 0.0],
        [0.66, 0.184, 0.149, 0.0],
    ],
    segs=96,
    gap=0.30,
    gap_center=math.pi,
    folds=lambda t, a: 0.020 * math.cos(7 * a + 0.6 * t) * (0.35 + 0.65 * t) + 0.008 * math.cos(13 * a + 2.1) * t,
    sag=0.012,
)
finish(robe, (0.13, 0.24, 0.19), rough=0.92)

# 披肩：盖住肩，脑后垂一片
shawl = ring_body(
    "antqA_shawl",
    [
        [1.315, 0.095, 0.086, 0.0],
        [1.285, 0.148, 0.118, 0.0],
        [1.240, 0.172, 0.137, 0.005],
        [1.185, 0.178, 0.142, 0.008],
        [1.135, 0.172, 0.138, 0.010],
    ],
    segs=96,
    gap=0.0,
    folds=lambda t, a: 0.026 * math.cos(5 * a + 1.1) * (0.3 + 0.7 * t) + 0.012 * math.cos(11 * a) * t,
    sag=0.0,
)
finish(shawl, (0.20, 0.18, 0.15), rough=0.95)

# 脑后垂布：从披肩后缘往下挂一片
tail = ring_body(
    "antqA_tail",
    [
        [1.34, 0.120, 0.095, 0.010],
        [1.24, 0.150, 0.105, 0.020],
        [1.12, 0.168, 0.112, 0.028],
        [0.98, 0.180, 0.116, 0.032],
        [0.86, 0.184, 0.118, 0.034],
        [0.80, 0.170, 0.110, 0.034],
    ],
    segs=48,
    gap=1.15,
    gap_center=0.0,          # 开口朝 +Y（背面留空，只挂后片）
    folds=lambda t, a: 0.012 * math.cos(9 * a) * t,
    sag=0.010,
)
finish(tail, (0.19, 0.17, 0.14), rough=0.95)

# 腰带
belt = ring_body(
    "antqA_belt",
    [
        [1.010, 0.182, 0.142, 0.0],
        [0.975, 0.188, 0.147, 0.0],
        [0.945, 0.184, 0.144, 0.0],
    ],
    segs=64,
    gap=0.0,
)
finish(belt, (0.22, 0.14, 0.09), rough=0.7, sub=0)

# ---- 2. 编发少女：深蓝连帽短斗篷 + 米色围裙 ----------------------------------
cloak2 = ring_body(
    "antqB_cloak",
    [
        [1.300, 0.132, 0.106, 0.0],
        [1.255, 0.152, 0.121, 0.0],
        [1.200, 0.164, 0.130, 0.0],
        [1.150, 0.170, 0.135, 0.0],
        [1.105, 0.166, 0.132, 0.0],
    ],
    segs=96,
    gap=0.0,
    folds=lambda t, a: 0.014 * math.cos(6 * a + 0.4) * (0.4 + 0.6 * t),
    sag=0.006,
)
finish(cloak2, (0.10, 0.12, 0.20), rough=0.94)

# 兜帽：半球壳扣在脑后
hood, hme = new_mesh("antqB_hood")
hb = bmesh.new()
SEG, RING = 48, 12
verts = []
RC, RZ, HOOD_Z = 0.138, 0.148, 1.405
for r in range(RING + 1):
    t = r / RING
    phi = math.pi * 0.5 * t
    rr = math.cos(phi)
    zz = math.sin(phi) * 0.20
    row = []
    for s in range(SEG):
        ang = 2 * math.pi * s / SEG
        # 只保留后侧 240°，前面开口让脸露出来
        row.append(hb.verts.new((math.sin(ang) * RC * rr, math.cos(ang) * RZ * rr + 0.02, HOOD_Z + zz)))
    verts.append(row)
for r in range(RING):
    for s in range(SEG):
        a, b = verts[r][s], verts[r][(s + 1) % SEG]
        c, d = verts[r + 1][s], verts[r + 1][(s + 1) % SEG]
        try:
            hb.faces.new((a, b, d, c))
        except ValueError:
            pass
bmesh.ops.recalc_face_normals(hb, faces=hb.faces)
hb.normal_update()
hb.to_mesh(hme)
hb.free()
finish(hood, (0.10, 0.12, 0.20), rough=0.94)

# 围裙（前后两片 + 腰带）
apron = ring_body(
    "antqB_apron",
    [
        [1.020, 0.176, 0.138, 0.0],
        [0.950, 0.180, 0.142, 0.0],
        [0.870, 0.186, 0.147, 0.0],
        [0.790, 0.190, 0.150, 0.0],
        [0.730, 0.186, 0.148, 0.0],
    ],
    segs=72,
    gap=0.85,
    gap_center=0.0,
    folds=lambda t, a: 0.010 * math.cos(8 * a) * t,
    sag=0.004,
)
finish(apron, (0.72, 0.68, 0.60), rough=0.95)

# ---- 3. 枣红妇人：长袍 + 米色围裙 --------------------------------------------
gown = ring_body(
    "antqC_gown",
    [
        [1.290, 0.135, 0.110, 0.0],
        [1.230, 0.160, 0.130, 0.0],
        [1.150, 0.176, 0.146, 0.0],
        [1.060, 0.186, 0.154, 0.0],
        [0.980, 0.194, 0.161, 0.0],
        [0.900, 0.200, 0.166, 0.0],
        [0.820, 0.203, 0.168, 0.0],
        [0.760, 0.196, 0.163, 0.0],
    ],
    segs=96,
    gap=0.0,
    folds=lambda t, a: 0.016 * math.cos(7 * a + 0.3) * (0.3 + 0.7 * t),
    sag=0.010,
)
finish(gown, (0.34, 0.18, 0.22), rough=0.93)

apron3 = ring_body(
    "antqC_apron",
    [
        [1.030, 0.198, 0.164, 0.0],
        [0.960, 0.202, 0.168, 0.0],
        [0.880, 0.206, 0.171, 0.0],
        [0.760, 0.212, 0.176, 0.0],
        [0.640, 0.218, 0.181, 0.0],
        [0.540, 0.222, 0.184, 0.0],
    ],
    segs=72,
    gap=0.80,
    gap_center=math.pi,
    folds=lambda t, a: 0.008 * math.cos(9 * a) * t,
    sag=0.004,
)
finish(apron3, (0.76, 0.72, 0.62), rough=0.95)

# ---- 4. 红发壮妇：深棕盘扣短夹克 ---------------------------------------------
jacket = ring_body(
    "antqD_jacket",
    [
        [1.290, 0.140, 0.113, 0.0],
        [1.245, 0.163, 0.132, 0.0],
        [1.180, 0.174, 0.142, 0.0],
        [1.110, 0.179, 0.147, 0.0],
        [1.045, 0.176, 0.144, 0.0],
        [0.970, 0.174, 0.142, 0.0],
        [0.900, 0.178, 0.146, 0.0],
        [0.860, 0.180, 0.148, 0.0],
    ],
    segs=96,
    gap=0.26,
    gap_center=math.pi,
    folds=lambda t, a: 0.018 * math.cos(6 * a + 0.8) * (0.4 + 0.6 * t),
    sag=0.008,
)
finish(jacket, (0.19, 0.14, 0.11), rough=0.90)

belt4 = ring_body(
    "antqD_belt",
    [
        [1.020, 0.212, 0.166, 0.0],
        [0.990, 0.218, 0.170, 0.0],
        [0.960, 0.214, 0.167, 0.0],
    ],
    segs=64,
    gap=0.0,
)
finish(belt4, (0.14, 0.11, 0.09), rough=0.65, sub=0)

# ---- 袖子（左右各一，全部按 T-pose 平伸）--------------------------------------
SLEEVES = {
    'A': [(0.108, 0.049, 0.047), (0.180, 0.047, 0.045), (0.260, 0.045, 0.043),
          (0.340, 0.043, 0.041), (0.420, 0.042, 0.040), (0.610, 0.047, 0.045)],
    'B': [(0.096, 0.047, 0.045), (0.170, 0.047, 0.045), (0.250, 0.046, 0.044),
          (0.330, 0.048, 0.046), (0.400, 0.052, 0.050), (0.450, 0.045, 0.043)],
    'C': [(0.100, 0.050, 0.048), (0.170, 0.048, 0.046), (0.250, 0.046, 0.044),
          (0.330, 0.045, 0.043), (0.400, 0.054, 0.052)],
    'D': [(0.104, 0.048, 0.046), (0.170, 0.049, 0.047), (0.250, 0.046, 0.044),
          (0.330, 0.046, 0.044), (0.400, 0.049, 0.047), (0.450, 0.050, 0.048)],
}
SLEEVE_COLOR = {'A': (0.13, 0.24, 0.19), 'B': (0.10, 0.12, 0.20), 'C': (0.34, 0.18, 0.22), 'D': (0.19, 0.14, 0.11)}
for tag, rows in SLEEVES.items():
    s1 = ring_arm('antq' + tag + '_sleeveR', rows)
    finish(s1, SLEEVE_COLOR[tag], rough=0.92)
    s2 = ring_arm('antq' + tag + '_sleeveL', rows)
    finish(s2, SLEEVE_COLOR[tag], rough=0.92)
    mirror_x(s2)

# ---- 导出 --------------------------------------------------------------------
for o in bpy.context.scene.objects:
    if o.type == 'MESH':
        o.data.name = o.name

print("OBJECTS:", sorted(o.name for o in bpy.context.scene.objects if o.type == 'MESH'))

bpy.ops.export_scene.gltf(
    filepath=OUT,
    export_format='GLB',
    use_selection=False,
    export_apply=True,
)
print("EXPORTED", OUT, os.path.getsize(OUT) if os.path.exists(OUT) else 0)
