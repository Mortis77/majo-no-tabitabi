"""权重质量测试：分别转脖子、抬手、弯腰，各渲一张，看关节处有没有糊。

    blender -b --python tools/costume/blender_weight_test.py -- <glb> <输出目录>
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

POSES = {
    'rest': [],
    'neck': [('J_Bip_C_Neck', 'Z', 30), ('J_Bip_C_Head', 'Z', 15)],
    'arm': [('J_Bip_L_UpperArm', 'Y', -60)],
    'bend': [('J_Bip_C_Spine', 'X', 25), ('J_Bip_C_Chest', 'X', 15)],
    'leg': [('J_Bip_L_UpperLeg', 'X', 40)],
}


def load():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    for o in list(scene.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.ops.import_scene.gltf(filepath=glb)
    return scene


def setup_render(scene, cam_target, h):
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
    cam.data.lens = 65
    scene.render.engine = 'BLENDER_EEVEE_NEXT'
    scene.render.resolution_x = 480
    scene.render.resolution_y = 860
    scene.eevee.taa_render_samples = 24
    d = h * 2.1
    cam.location = (cam_target[0], cam_target[1] - d, cam_target[2])
    dd = (cam_target[0] - cam.location[0], cam_target[1] - cam.location[1], cam_target[2] - cam.location[2])
    cam.rotation_euler = mathutils.Vector(dd).to_track_quat('-Z', 'Y').to_euler()
    return cam


for name, rots in POSES.items():
    scene = load()
    rigs = [o for o in scene.objects if o.type == 'ARMATURE']
    if rigs:
        r = rigs[0]
        bpy.context.view_layer.objects.active = r
        bpy.ops.object.mode_set(mode='POSE')
        for bone, axis, deg in rots:
            pb = r.pose.bones.get(bone)
            if not pb:
                print('  missing', bone)
                continue
            pb.rotation_mode = 'XYZ'
            e = list(pb.rotation_euler)
            e[{'X': 0, 'Y': 1, 'Z': 2}[axis]] = math.radians(deg)
            pb.rotation_euler = e
        bpy.ops.object.mode_set(mode='OBJECT')

    mn = [1e9] * 3
    mx = [-1e9] * 3
    for o in scene.objects:
        if o.type != 'MESH':
            continue
        for c in o.bound_box:
            wv = o.matrix_world @ mathutils.Vector(c)
            for k in range(3):
                mn[k] = min(mn[k], wv[k])
                mx[k] = max(mx[k], wv[k])
    h = mx[2] - mn[2]
    if not (0.5 < h < 4):
        h = 1.53
    cam_target = ((mn[0] + mx[0]) / 2, (mn[1] + mx[1]) / 2, (mn[2] + mx[2]) / 2)
    setup_render(scene, cam_target, h if h < 3 else 1.53)
    scene.render.filepath = os.path.join(outdir, name + '.png')
    bpy.ops.render.render(write_still=True)
    print('RENDERED', name)
