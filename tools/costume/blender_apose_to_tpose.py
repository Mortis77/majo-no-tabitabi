"""把 A-pose 网格摆成 T-pose（Blender 骨骼热量权重 + 变形烘焙）。

    blender -b --python tools/costume/blender_apose_to_tpose.py -- <输入glb> <输出glb>

为什么用 Blender 的热量权重：它沿曲面扩散，披肩虽然贴近手臂但连在躯干上，
会拿到躯干权重；而纯距离权重会把披肩判给手臂，转成 T-pose 时撕成翅膀。

输出只有几何（无骨骼），骨骼由 rig_gen.mjs 在 Node 里重建。
"""
import bpy
import math
import mathutils
import os
import sys

argv = sys.argv
src = argv[-2]
dst = argv[-1]

# 和 rig_gen.mjs 保持一致的 VRoid 比例
V = {
    'hips': (0, 0.5720, 0.0033), 'spine': (0, 0.6040, 0.0098), 'chest': (0, 0.6729, 0.0182),
    'upperChest': (0, 0.7486, 0.0098), 'neck': (0, 0.8176, -0.0104), 'head': (0, 0.8612, -0.0046),
    'shoulder': (0.0137, 0.8013, -0.0065), 'upperArm': (0.0658, 0.7922, -0.0033),
    'lowerArm': (0.1980, 0.7857, -0.0026), 'hand': (0.3277, 0.7857, 0.0085),
    'upperLeg': (0.0463, 0.5479, 0.0013), 'lowerLeg': (0.0345, 0.3342, -0.0026),
    'foot': (0.0280, 0.0834, -0.0150), 'toes': (0.0280, 0.0300, -0.0750),
}
ARM_DROP = 78  # 度

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
for o in list(scene.objects):
    bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.import_scene.gltf(filepath=src)

meshes = [o for o in scene.objects if o.type == 'MESH']
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
body = bpy.context.view_layer.objects.active

mn = [1e9] * 3
mx = [-1e9] * 3
for c in body.bound_box:
    w = body.matrix_world @ mathutils.Vector(c)
    for k in range(3):
        mn[k] = min(mn[k], w[k])
        mx[k] = max(mx[k], w[k])
H = mx[2] - mn[2]
# Blender 是 Z 向上：off = (中心x, 中心y深度, 脚底z)
off = ((mn[0] + mx[0]) / 2, (mn[1] + mx[1]) / 2, mn[2])
print(f"MESH h={H:.3f} off={off}")


def P(key, sgn=1):
    v = V[key]
    # V 的 [1] 是向上，[2] 是前后，映射到 Blender 的 z / y
    return (off[0] + sgn * v[0] * H,
            off[1] + v[2] * H,
            off[2] + v[1] * H)


# --- A-pose 骨架 ---
drop = math.radians(ARM_DROP)
bones = [
    ('Root', (off[0], off[1], off[2]), None),
    ('J_Bip_C_Hips', P('hips'), 'Root'),
    ('J_Bip_C_Spine', P('spine'), 'J_Bip_C_Hips'),
    ('J_Bip_C_Chest', P('chest'), 'J_Bip_C_Spine'),
    ('J_Bip_C_UpperChest', P('upperChest'), 'J_Bip_C_Chest'),
    ('J_Bip_C_Neck', P('neck'), 'J_Bip_C_UpperChest'),
    ('J_Bip_C_Head', P('head'), 'J_Bip_C_Neck'),
]
for S, sgn in (('L', 1), ('R', -1)):
    sh = P('upperArm', sgn)
    l1 = math.dist(P('lowerArm', sgn), sh)
    l2 = math.dist(P('hand', sgn), P('lowerArm', sgn))
    d = (sgn * math.cos(drop), -math.sin(drop), 0.0)
    el = (sh[0] + d[0] * l1, sh[1] + d[1] * l1, sh[2])
    wr = (el[0] + d[0] * l2, el[1] + d[1] * l2, el[2])
    bones += [
        (f'J_Bip_{S}_Shoulder', P('shoulder', sgn), 'J_Bip_C_UpperChest'),
        (f'J_Bip_{S}_UpperArm', sh, f'J_Bip_{S}_Shoulder'),
        (f'J_Bip_{S}_LowerArm', el, f'J_Bip_{S}_UpperArm'),
        (f'J_Bip_{S}_Hand', wr, f'J_Bip_{S}_LowerArm'),
        (f'J_Bip_{S}_UpperLeg', P('upperLeg', sgn), 'J_Bip_C_Hips'),
        (f'J_Bip_{S}_LowerLeg', P('lowerLeg', sgn), f'J_Bip_{S}_UpperLeg'),
        (f'J_Bip_{S}_Foot', P('foot', sgn), f'J_Bip_{S}_LowerLeg'),
        (f'J_Bip_{S}_Toes', P('toes', sgn), f'J_Bip_{S}_Foot'),
    ]

arm = bpy.data.armatures.new('Armature')
rig = bpy.data.objects.new('Armature', arm)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode='EDIT')
made = {}
for name, head, parent in bones:
    b = arm.edit_bones.new(name)
    # 尾：指向第一个子骨的头部，没有子骨就给个短的
    child = next((x for x in bones if x[2] == name), None)
    if child:
        tail = child[1]
    elif name == 'J_Bip_C_Head':
        tail = (head[0], head[1] + 0.06 * H, head[2])
    elif name.endswith('_Toes'):
        tail = (head[0], head[1], head[2] - 0.04 * H)
    else:
        tail = (head[0], head[1] - 0.04 * H, head[2])
    b.head = head
    b.tail = tail
    b.use_connect = False
    if parent and parent in made:
        b.parent = made[parent]
    made[name] = b
bpy.ops.object.mode_set(mode='OBJECT')

# --- 热量自动权重 ---
body.select_set(True)
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type='ARMATURE_AUTO')
print("自动权重完成，顶点组:", len(body.vertex_groups))

# --- 摆成 T-pose ---
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode='POSE')
theta = drop  # 从下垂转回水平
for S, sign in (('L', 1), ('R', -1)):
    pb = rig.pose.bones.get(f'J_Bip_{S}_UpperArm')
    if not pb:
        continue
    pb.rotation_mode = 'QUATERNION'
    q = mathutils.Quaternion((0, 0, 1), sign * theta)
    pb.rotation_quaternion = q
bpy.ops.object.mode_set(mode='OBJECT')

# --- 烘焙变形 ---
bpy.context.view_layer.objects.active = body
mods = [m for m in body.modifiers if m.type == 'ARMATURE']
for m in mods:
    bpy.ops.object.modifier_apply(modifier=m.name)
# 删掉骨骼
bpy.data.objects.remove(rig, do_unlink=True)

# 应用变换
body.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

os.makedirs(os.path.dirname(dst), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=dst, export_format='GLB', use_selection=False, export_apply=True)
print("TPOSED", dst, os.path.getsize(dst) if os.path.exists(dst) else 0)
