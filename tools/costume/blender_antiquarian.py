"""生成骨董堂（Antiquarian guild）的服装：斗篷、帽子、蒙面布。

    blender -b --python tools/costume/blender_antiquarian.py

坐标系和现有模型对齐：Z 向上，人物脚底在 Z=0，身高约 1.5，头部中心在 Z≈1.42。
导出 glb 时 Blender 自动转成 glTF 的 Y-up。
"""
import bpy
import bmesh
import math
import os
from mathutils import Vector

OUT = os.path.abspath("E:/魔女之旅游戏开发/assets/models/chars/char_antiquarian_parts.glb")

# ---------------------------------------------------------------------------
# 清场
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def new_mesh(name):
    me = bpy.data.meshes.new(name)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob, me


def shade_smooth(ob):
    for p in ob.data.polygons:
        p.use_smooth = True


def add_subsurf(ob, levels=2):
    m = ob.modifiers.new("subsurf", 'SUBSURF')
    m.levels = levels
    m.render_levels = levels
    return m


def add_material(ob, name, rgb, rough=0.9, metallic=0.0):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metallic
    ob.data.materials.append(mat)


# ---------------------------------------------------------------------------
# 斗篷：开口的锥形筒，越往下越宽，前襟留口，纵向褶皱靠半径调制
# ---------------------------------------------------------------------------
def make_cloak():
    ob, me = new_mesh("antq_cloak")
    bm = bmesh.new()

    ROWS = 28          # 纵向分段
    SEGS = 96          # 环向分段
    TOP, BOT = 1.28, 0.52
    GAP = 0.42        # 前襟半开口角（弧度）
    PLEATS = 11

    grid = []
    for r in range(ROWS + 1):
        t = r / ROWS
        z = TOP + (BOT - TOP) * t
        # 半径：肩部收，下摆散开
        shoulder = 0.145 if t < 0.10 else (0.145 + 0.005 * ((t - 0.10) / 0.14) if t < 0.24 else 0.150)
        base = shoulder + 0.175 * max(0.0, (t - 0.14) / 0.86) ** 1.25
        # 肩部横宽纵扁，往下逐渐接近圆形
        shoulder_mix = max(0.0, 1.0 - t / 0.30)
        rx = base * (1.06 + 0.28 * shoulder_mix)
        ry = base * (0.94 - 0.30 * shoulder_mix)
        row = []
        for s in range(SEGS + 1):
            u = s / SEGS
            ang = math.pi + GAP + (2 * math.pi - 2 * GAP) * u   # 开口朝 -Y（正面）
            # 褶皱：越往下越深，两组频率
            fold = (0.016 * math.sin(ang * PLEATS) + 0.007 * math.sin(ang * 23 + 1.4)) * (t ** 1.6)
            # 下摆垂坠：中段比两侧低
            sag = 0.020 * math.sin(u * math.pi) * (t ** 2)
            rr = 1.0 + fold / max(0.08, base)
            x = math.sin(ang) * rx * rr
            y = math.cos(ang) * ry * rr
            row.append(bm.verts.new((x, y, z - sag)))
        grid.append(row)

    for r in range(ROWS):
        for s in range(SEGS):
            a, b = grid[r][s], grid[r][s + 1]
            c, d = grid[r + 1][s], grid[r + 1][s + 1]
            bm.faces.new((a, b, d, c))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    shade_smooth(ob)
    add_subsurf(ob, 1)
    add_material(ob, "antq_cloak_mat", (0.24, 0.17, 0.45), rough=0.88)
    return ob


# ---------------------------------------------------------------------------
# 帽子：帽檐（带起伏的圆盘）+ 帽筒（弯折的锥）
# ---------------------------------------------------------------------------
def make_hat():
    # 帽檐
    ob, me = new_mesh("antq_brim")
    bm = bmesh.new()
    SEGS, RINGS = 96, 6
    R_OUT, R_IN = 0.315, 0.165
    Z0 = 1.515
    center = bm.verts.new((0, 0, Z0))
    rings = []
    for k in range(1, RINGS + 1):
        t = k / RINGS
        r = R_IN + (R_OUT - R_IN) * t
        row = []
        for s in range(SEGS):
            ang = 2 * math.pi * s / SEGS
            # 边缘下垂 + 三瓣起伏
            dz = -0.030 * t ** 1.7 + 0.012 * math.sin(ang * 3 + 0.7) * t ** 2 + 0.006 * math.sin(ang * 5 - 1.1) * t ** 2
            row.append(bm.verts.new((math.sin(ang) * r, math.cos(ang) * r, Z0 + dz)))
        rings.append(row)
    for s in range(SEGS):
        bm.faces.new((center, rings[0][s], rings[0][(s + 1) % SEGS]))
    for k in range(RINGS - 1):
        for s in range(SEGS):
            a, b = rings[k][s], rings[k][(s + 1) % SEGS]
            c, d = rings[k + 1][s], rings[k + 1][(s + 1) % SEGS]
            bm.faces.new((a, b, d, c))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    shade_smooth(ob)
    add_subsurf(ob, 1)
    add_material(ob, "antq_brim_mat", (0.18, 0.13, 0.34), rough=0.85)

    # 帽筒：底部在帽檐内圈，往上收成尖，尖端向后弯
    ob2, me2 = new_mesh("antq_crown")
    bm2 = bmesh.new()
    ROWS, SEGS2 = 22, 64
    rows = []
    for r in range(ROWS + 1):
        t = r / ROWS
        z = Z0 + 0.022 + 0.375 * t
        rad = 0.168 * (1 - t) ** 1.25 + 0.007
        # 尖端后弯
        bend = -0.10 * t ** 2.6
        row = []
        for s in range(SEGS2):
            ang = 2 * math.pi * s / SEGS2
            ripple = 1.0 + 0.012 * math.sin(ang * 9 + t * 2.0)
            row.append(bm2.verts.new((
                math.sin(ang) * rad * ripple,
                math.cos(ang) * rad * ripple + bend,
                z,
            )))
        rows.append(row)
    for r in range(ROWS):
        for s in range(SEGS2):
            a, b = rows[r][s], rows[r][(s + 1) % SEGS2]
            c, d = rows[r + 1][s], rows[r + 1][(s + 1) % SEGS2]
            bm2.faces.new((a, b, d, c))
    # 底部封口
    bm2.faces.new(list(reversed(rows[0])))
    bmesh.ops.recalc_face_normals(bm2, faces=bm2.faces)
    bm2.normal_update()
    bm2.to_mesh(me2)
    bm2.free()
    shade_smooth(ob2)
    add_subsurf(ob2, 1)
    add_material(ob2, "antq_crown_mat", (0.18, 0.13, 0.34), rough=0.85)

    # 帽带
    ob3, me3 = new_mesh("antq_band")
    bm3 = bmesh.new()
    SEGS3 = 64
    lo, hi = Z0 + 0.026, Z0 + 0.068
    r0, r1 = 0.173, 0.169
    for z, r in ((lo, r0), (hi, r1)):
        for s in range(SEGS3):
            ang = 2 * math.pi * s / SEGS3
            bm3.verts.new((math.sin(ang) * r, math.cos(ang) * r, z))
    vs = bm3.verts[:]
    for s in range(SEGS3):
        n = (s + 1) % SEGS3
        bm3.faces.new((vs[s], vs[n], vs[SEGS3 + n], vs[SEGS3 + s]))
    bmesh.ops.recalc_face_normals(bm3, faces=bm3.faces)
    bm3.normal_update()
    bm3.to_mesh(me3)
    bm3.free()
    shade_smooth(ob3)
    add_subsurf(ob3, 1)
    add_material(ob3, "antq_band_mat", (0.61, 0.54, 0.79), rough=0.35, metallic=0.55)
    return ob, ob2, ob3


# ---------------------------------------------------------------------------
# 蒙面布：只盖鼻下到下巴，两侧包到脸颊，前中下垂
# ---------------------------------------------------------------------------
def make_mask():
    ob, me = new_mesh("antq_mask")
    bm = bmesh.new()
    ROWS, SEGS = 16, 64
    TOP, BOT = 1.395, 1.335      # 眼下到鼻下（眼睛在 1.380）
    SPAN = 1.05 * math.pi        # 环向覆盖角
    rows = []
    for r in range(ROWS + 1):
        t = r / ROWS
        z = TOP + (BOT - TOP) * t
        # 半径按头球算：头部中心 (0, 0, 1.455)，半径 0.128
        dz = (z - 1.400) / 0.112
        sphere = max(0.72, math.sqrt(max(0.0, 1.0 - dz * dz)))
        rx = 0.112 * sphere + 0.010
        ry = 0.106 * sphere + 0.010
        # 下巴收一点
        taper = 1.0 - 0.14 * max(0, t - 0.65) / 0.35
        rx *= taper
        ry *= taper
        row = []
        for s in range(SEGS + 1):
            u = s / SEGS
            ang = math.pi - SPAN / 2 + SPAN * u   # 以 -Y（Blender 的正前）为中心，开口朝后脑
            # 布料褶皱
            fold = 0.0030 * math.sin(u * math.pi * 7) + 0.0016 * math.sin(u * math.pi * 17 + 0.9)
            # 前中下垂
            sag = 0.010 * math.sin(u * math.pi) ** 2 * t ** 1.4
            rr = 1.0 + fold / 0.10
            row.append(bm.verts.new((
                math.sin(ang) * rx * rr,
                math.cos(ang) * ry * rr,
                z - sag,
            )))
        rows.append(row)
    for r in range(ROWS):
        for s in range(SEGS):
            a, b = rows[r][s], rows[r][s + 1]
            c, d = rows[r + 1][s], rows[r + 1][s + 1]
            bm.faces.new((a, b, d, c))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    shade_smooth(ob)
    add_subsurf(ob, 1)
    add_material(ob, "antq_mask_mat", (0.95, 0.94, 0.91), rough=0.95)
    return ob


# ---------------------------------------------------------------------------
cloak = make_cloak()
brim, crown, band = make_hat()
mask = make_mask()

for o in bpy.context.scene.objects:
    if o.type == 'MESH':
        o.data.name = o.name
print("OBJECTS:", [(o.name, o.data.name) for o in bpy.context.scene.objects if o.type == 'MESH'])

bpy.ops.export_scene.gltf(
    filepath=OUT,
    export_format='GLB',
    use_selection=False,
    export_apply=True,
)
print("EXPORTED", OUT, os.path.getsize(OUT) if os.path.exists(OUT) else 0)
