"""把上一步生成的服装部件渲染成三视图预览。

    blender -b --python tools/costume/render_antiquarian.py
"""
import bpy
import math
import os

GLB = "E:/魔女之旅游戏开发/assets/models/chars/char_antiquarian_parts.glb"
OUTDIR = "E:/魔女之旅游戏开发/.tmp/blender-render"
os.makedirs(OUTDIR, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# 导入 glb（会带进它的材质）
bpy.ops.import_scene.gltf(filepath=GLB)

# 加一个简易人体参考：圆柱当躯干，球当头，方便看比例
def ref_prim(kind, name, loc, scale, color):
    if kind == "cyl":
        bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=scale[0], depth=scale[2], location=loc)
    else:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=scale[0], location=loc)
    ob = bpy.context.object
    ob.name = name
    mat = bpy.data.materials.new(name + "_mat")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*color, 1)
        bsdf.inputs["Roughness"].default_value = 0.8
    ob.data.materials.append(mat)
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob

ref_prim("cyl", "ref_body", (0, 0, 1.03), (0.115, 0.115, 0.62), (0.86, 0.72, 0.60))
ref_prim("cyl", "ref_legs", (0, 0, 0.38), (0.10, 0.10, 0.62), (0.86, 0.72, 0.60))
ref_prim("sph", "ref_head", (0, 0.005, 1.400), (0.112, 0, 0), (0.86, 0.72, 0.60))  # char_villager_b 头球中心

# 灯光
bpy.ops.object.light_add(type='SUN', location=(3, -4, 6))
sun = bpy.context.object
sun.data.energy = 1.6
sun.rotation_euler = (math.radians(50), 0, math.radians(35))

bpy.ops.object.light_add(type='AREA', location=(-3, -2, 3))
fill = bpy.context.object
fill.data.energy = 60
fill.data.size = 4
fill.rotation_euler = (math.radians(65), 0, math.radians(-40))

# 世界背景
world = bpy.data.worlds.new("w")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.09, 0.09, 0.11, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.6

# 相机
bpy.ops.object.camera_add()
cam = bpy.context.object
scene.camera = cam
cam.data.lens = 60

# 渲染设置
scene.render.engine = 'BLENDER_EEVEE_NEXT'
scene.render.resolution_x = 640
scene.render.resolution_y = 800
scene.render.film_transparent = False
scene.eevee.taa_render_samples = 32

TARGET = (0, 0, 1.05)
views = {
    "front": (0, -3.4, 1.25),
    "side": (3.4, 0, 1.25),
    "back": (0, 3.4, 1.25),
    "top": (0.9, -0.9, 3.4),
}
for name, loc in views.items():
    cam.location = loc
    # 朝目标看
    direction = (TARGET[0] - loc[0], TARGET[1] - loc[1], TARGET[2] - loc[2])
    import mathutils
    q = mathutils.Vector(direction).to_track_quat('-Z', 'Y')
    cam.rotation_euler = q.to_euler()
    scene.render.filepath = os.path.join(OUTDIR, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED", scene.render.filepath)
