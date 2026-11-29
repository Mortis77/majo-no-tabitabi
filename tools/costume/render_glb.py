"""渲染一个 glb 的三视图，自动按包围盒取景。

    blender -b --python tools/costume/render_glb.py -- <输出目录> <glb 路径>
"""
import bpy
import math
import mathutils
import os
import sys

argv = sys.argv
outdir = argv[-2]
glb = argv[-1]
os.makedirs(outdir, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
for o in list(scene.objects):
    bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.import_scene.gltf(filepath=glb)

meshes = [o for o in scene.objects if o.type == 'MESH']
mn = [1e9] * 3
mx = [-1e9] * 3
for o in meshes:
    for c in o.bound_box:
        w = o.matrix_world @ mathutils.Vector(c)
        for k in range(3):
            mn[k] = min(mn[k], w[k])
            mx[k] = max(mx[k], w[k])
cx = (mn[0] + mx[0]) / 2
cy = (mn[1] + mx[1]) / 2
cz = (mn[2] + mx[2]) / 2
height = mx[2] - mn[2]
span = max(height, 0.4)
print(f"BBOX height {height:.3f} center ({cx:.3f},{cy:.3f},{cz:.3f})")

bpy.ops.object.light_add(type='SUN', location=(3, -4, 6))
sun = bpy.context.object
sun.data.energy = 2.6
sun.rotation_euler = (math.radians(52), 0, math.radians(28))
bpy.ops.object.light_add(type='AREA', location=(-2.5, -2.5, 2.6))
fill = bpy.context.object
fill.data.energy = 130
fill.data.size = 5
fill.rotation_euler = (math.radians(70), 0, math.radians(-45))

w = bpy.data.worlds.new("w")
scene.world = w
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.13, 0.13, 0.15, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.7

bpy.ops.object.camera_add()
cam = bpy.context.object
scene.camera = cam
cam.data.lens = 60

scene.render.engine = 'BLENDER_EEVEE_NEXT'
scene.render.resolution_x = 520
scene.render.resolution_y = int(520 * max(1.0, span * 1.35))
scene.eevee.taa_render_samples = 28

target = (cx, cy, cz)
dist = span * 1.9
for name, offset in {
    'front': (0, -dist, 0),
    'side': (dist, 0, 0),
    'back': (0, dist, 0),
}.items():
    cam.location = (target[0] + offset[0], target[1] + offset[1], target[2] + offset[2] * 0.06)
    d = (target[0] - cam.location[0], target[1] - cam.location[1], target[2] - cam.location[2])
    cam.rotation_euler = mathutils.Vector(d).to_track_quat('-Z', 'Y').to_euler()
    scene.render.filepath = os.path.join(outdir, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED", name)
