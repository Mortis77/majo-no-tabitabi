"""测试蒙皮：加载绑好骨的角色，摆一个抬臂+转头的姿势渲染。

    blender -b --python tools/costume/blender_pose_test.py -- <glb> <输出目录>
"""
import bpy
import math
import mathutils
import os
import sys

argv = sys.argv
glb = argv[-2]
outdir = argv[-1]
os.makedirs(outdir, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
for o in list(scene.objects):
    bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.import_scene.gltf(filepath=glb)

rigs = [o for o in scene.objects if o.type == 'ARMATURE']
print("ARMATURES:", [r.name for r in rigs])
if rigs:
    r = rigs[0]
    bpy.context.view_layer.objects.active = r
    bpy.ops.object.mode_set(mode='POSE')
    # 抬左臂：绕局部 X 转 -75 度（把垂下的手臂抬成水平）
    for name, axis, deg in [
        ('J_Bip_L_UpperArm', 'Z', 78),
        ('J_Bip_R_UpperArm', 'Z', -30),
        ('J_Bip_C_Head', 'Z', 25),
        ('J_Bip_L_LowerArm', 'Z', 30),
    ]:
        pb = r.pose.bones.get(name)
        if not pb:
            print("  missing bone", name)
            continue
        pb.rotation_mode = 'XYZ'
        e = list(pb.rotation_euler)
        idx = {'X': 0, 'Y': 1, 'Z': 2}[axis]
        e[idx] = math.radians(deg)
        pb.rotation_euler = e
        print("  posed", name, axis, deg)
    bpy.ops.object.mode_set(mode='OBJECT')

# 取景
mn = [1e9] * 3
mx = [-1e9] * 3
for o in scene.objects:
    if o.type != 'MESH':
        continue
    for c in o.bound_box:
        w = o.matrix_world @ mathutils.Vector(c)
        for k in range(3):
            mn[k] = min(mn[k], w[k])
            mx[k] = max(mx[k], w[k])
H = mx[2] - mn[2]
cx = (mn[0] + mx[0]) / 2
cy = (mn[1] + mx[1]) / 2
cz = (mn[2] + mx[2]) / 2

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
scene.render.resolution_x = 640
scene.render.resolution_y = int(640 * max(1.0, H * 1.2))
scene.eevee.taa_render_samples = 28

dist = H * 1.9
cam.location = (cx, cy - dist, cz)
d = (cx - cam.location[0], cy - cam.location[1], cz - cam.location[2])
cam.rotation_euler = mathutils.Vector(d).to_track_quat('-Z', 'Y').to_euler()
scene.render.filepath = os.path.join(outdir, "posed.png")
bpy.ops.render.render(write_still=True)
print("RENDERED", scene.render.filepath)
