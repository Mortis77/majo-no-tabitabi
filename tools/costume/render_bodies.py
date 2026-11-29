"""渲染从零构建的人体四视图。

    blender -b --python tools/costume/render_bodies.py
"""
import bpy
import math
import mathutils
import os

GLB = "E:/魔女之旅游戏开发/assets/models/chars/antq_bodies.glb"
OUTDIR = "E:/魔女之旅游戏开发/.tmp/blender-body"
os.makedirs(OUTDIR, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
# 删掉所有非 antq_ 开头的物体（glb 里混进了默认 Cube）
bpy.ops.import_scene.gltf(filepath=GLB)
for o in list(scene.objects):
    if o.type == 'MESH' and not o.name.startswith('antq_'):
        print('REMOVING', o.name)
        bpy.data.objects.remove(o, do_unlink=True)

bpy.ops.object.light_add(type='SUN', location=(3, -4, 6))
sun = bpy.context.object
sun.data.energy = 2.2
sun.rotation_euler = (math.radians(52), 0, math.radians(30))
bpy.ops.object.light_add(type='AREA', location=(-3, -2.5, 2.5))
fill = bpy.context.object
fill.data.energy = 90
fill.data.size = 5
fill.rotation_euler = (math.radians(68), 0, math.radians(-42))

world = bpy.data.worlds.new("w")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.11, 0.11, 0.13, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.7

bpy.ops.object.camera_add()
cam = bpy.context.object
scene.camera = cam
cam.data.lens = 62

scene.render.engine = 'BLENDER_EEVEE_NEXT'
scene.render.resolution_x = 520
scene.render.resolution_y = 900
scene.eevee.taa_render_samples = 32

TARGET = (0, 0, 0.86)
views = {
    'front': (0, -3.5, 0.95),
    'side': (3.5, 0, 0.95),
    'back': (0, 3.5, 0.95),
}
for name, loc in views.items():
    cam.location = loc
    d = (TARGET[0] - loc[0], TARGET[1] - loc[1], TARGET[2] - loc[2])
    cam.rotation_euler = mathutils.Vector(d).to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = os.path.join(OUTDIR, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED", scene.render.filepath)
