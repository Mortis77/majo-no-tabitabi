"""把四套骨董堂外衣渲染成并排预览。

    blender -b --python tools/costume/render_antiquarian4.py
"""
import bpy
import math
import mathutils
import os

GLB = "E:/魔女之旅游戏开发/assets/models/chars/antq_four_parts.glb"
OUTDIR = "E:/魔女之旅游戏开发/.tmp/blender-render4"
os.makedirs(OUTDIR, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
bpy.ops.import_scene.gltf(filepath="E:/魔女之旅游戏开发/assets/models/chars/char_villager_b.glb")
bpy.ops.import_scene.gltf(filepath=GLB)

HEAD_C, HEAD_R = 1.400, 0.112


def ref(name, kind, loc, scale, color):
    if kind == "cyl":
        bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=scale[0], depth=scale[2], location=loc)
    else:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=14, radius=scale[0], location=loc)
    ob = bpy.context.object
    ob.name = name
    m = bpy.data.materials.new(name + "_m")
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    if b:
        b.inputs["Base Color"].default_value = (*color, 1)
        b.inputs["Roughness"].default_value = 0.85
    ob.data.materials.append(m)
    for p in ob.data.polygons:
        p.use_smooth = True




# 灯光
bpy.ops.object.light_add(type='SUN', location=(3, -4, 6))
sun = bpy.context.object
sun.data.energy = 1.7
sun.rotation_euler = (math.radians(50), 0, math.radians(35))
bpy.ops.object.light_add(type='AREA', location=(-3, -2, 3))
fill = bpy.context.object
fill.data.energy = 60
fill.data.size = 4
fill.rotation_euler = (math.radians(65), 0, math.radians(-40))

world = bpy.data.worlds.new("w")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.10, 0.10, 0.12, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.55

bpy.ops.object.camera_add()
cam = bpy.context.object
scene.camera = cam
cam.data.lens = 55

scene.render.engine = 'BLENDER_EEVEE_NEXT'
scene.render.resolution_x = 560
scene.render.resolution_y = 760
scene.eevee.taa_render_samples = 32

TARGET = (0, 0, 0.95)
# 四套按前缀分组渲染：A 正面 / B 正面 / C 正面 / D 正面
for tag in ['A', 'B', 'C', 'D']:
    # 只显示这一套
    for o in scene.objects:
        if o.type == 'MESH' and o.name.startswith('antq') and len(o.name) > 4:
            o.hide_render = not o.name.startswith('antq' + tag + '_')
    loc = (0, -3.2, 1.15)
    cam.location = loc
    d = (TARGET[0] - loc[0], TARGET[1] - loc[1], TARGET[2] - loc[2])
    cam.rotation_euler = mathutils.Vector(d).to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = os.path.join(OUTDIR, tag + ".png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED", scene.render.filepath)
