"""把混元 3D 生成的四个角色减面、缩放到游戏规格、压纹理。

    blender -b --python tools/costume/blender_prep_gen.py

输入：项目根目录的 2026112802xxxx_*.glb
输出：assets/models/chars/antq_gen_{A,B,C,D}.glb

Blender 导入 glTF 后是 Z 向上（Y-up 转了 -90° X），所以身高看 Z 轴。
"""
import bpy
import math
import os
import mathutils

SRC = "E:/魔女之旅游戏开发"
DST = os.path.join(SRC, "assets/models/chars")

JOBS = [
    ("antq_gen_A", "20261128021355_abbe0c88.glb", 1.530, 60000),
    ("antq_gen_B", "20261128021537_421a66d3.glb", 1.440, 40000),
    ("antq_gen_C", "20261128023210_30cf69e6.glb", 1.480, 42000),
    ("antq_gen_D", "20261128025744_38594390.glb", 1.550, 42000),
]


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for o in list(bpy.context.scene.objects):
        bpy.data.objects.remove(o, do_unlink=True)


def mesh_objects():
    return [o for o in bpy.context.scene.objects if o.type == 'MESH']


def bbox_world(objs):
    mn = [1e9, 1e9, 1e9]
    mx = [-1e9, -1e9, -1e9]
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ mathutils.Vector(c)
            for k in range(3):
                mn[k] = min(mn[k], w[k])
                mx[k] = max(mx[k], w[k])
    return mn, mx


def tri_count(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def shrink_textures(max_px=1024):
    """把贴图缩到 max_px 以内，避免 16MB 级别的 glb。"""
    n = 0
    for img in bpy.data.images:
        if not img.has_data or img.size[0] == 0:
            continue
        w, h = img.size
        if max(w, h) <= max_px:
            continue
        k = max_px / max(w, h)
        img.scale(max(1, int(w * k)), max(1, int(h * k)))
        n += 1
    return n


for name, srcfile, target_h, target_tris in JOBS:
    src = os.path.join(SRC, srcfile)
    out = os.path.join(DST, name + ".glb")
    print(f"\n=== {name}  <- {srcfile}")
    clear()
    bpy.ops.import_scene.gltf(filepath=src)
    objs = mesh_objects()
    if not objs:
        print("  NO MESH, skip")
        continue

    total = sum(tri_count(o) for o in objs)
    mn, mx = bbox_world(objs)
    h = mx[2] - mn[2]          # Z 是高度
    print(f"  in: {len(objs)} obj, {total} tris, height(z) {h:.3f}, bbox z [{mn[2]:.3f},{mx[2]:.3f}]")

    if h > 1e-6:
        s = target_h / h
        for o in objs:
            o.scale = (o.scale.x * s, o.scale.y * s, o.scale.z * s)
        bpy.context.view_layer.update()
        print(f"  scale {s:.4f}")

    # 落地到 z=0
    mn2, mx2 = bbox_world(objs)
    for o in objs:
        o.location.z -= mn2[2]
    bpy.context.view_layer.update()
    mn3, mx3 = bbox_world(objs)
    print(f"  after: height {mx3[2]-mn3[2]:.3f}, floor {mn3[2]:.4f}")

    # 减面
    for o in objs:
        n = tri_count(o)
        if n <= target_tris:
            continue
        ratio = max(0.005, min(1.0, target_tris / n))
        m = o.modifiers.new("dec", 'DECIMATE')
        m.decimate_type = 'COLLAPSE'
        m.ratio = ratio
        m.use_collapse_triangulate = True
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier=m.name)
    after = sum(tri_count(o) for o in objs)
    print(f"  decimated: {after} tris")

    tex = shrink_textures(1024)
    print(f"  textures shrunk: {tex}")

    for o in objs:
        o.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in objs:
        o.name = name + "_body"
        o.data.name = o.name

    os.makedirs(DST, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out,
        export_format='GLB',
        use_selection=False,
        export_apply=True,
        export_image_format='JPEG',
        export_jpeg_quality=82,
    )
    print(f"  wrote {out}  {os.path.getsize(out)/1048576:.2f} MB")

print("\nDONE")
