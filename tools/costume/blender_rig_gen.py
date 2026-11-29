"""给生成的四个角色绑 VRoid 命名的人形骨架。

    blender -b --python tools/costume/blender_rig_gen.py -- <glb 输入> <glb 输出>

骨架按模型自身的 A-pose 摆放（手臂自然下垂），这样自动权重才对得上；
动画剪辑里的骨骼旋转是绝对局部旋转，不依赖绑定姿势，所以 T-pose 的库动画照样能用。
"""
import bpy
import math
import mathutils
import os
import sys

argv = sys.argv
src = argv[-2]
dst = argv[-1]

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
for o in list(scene.objects):
    bpy.data.objects.remove(o, do_unlink=True)

bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in scene.objects if o.type == 'MESH']
if not meshes:
    raise SystemExit("no mesh")

# 合并成一个物体（自动权重对多物体也能做，但单物体更稳）
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
body = bpy.context.view_layer.objects.active
body.name = "body"

# 包围盒
mn = [1e9] * 3
mx = [-1e9] * 3
for c in body.bound_box:
    w = body.matrix_world @ mathutils.Vector(c)
    for k in range(3):
        mn[k] = min(mn[k], w[k])
        mx[k] = max(mx[k], w[k])
H = mx[2] - mn[2]
cx = (mn[0] + mx[0]) / 2
cz = (mn[1] + mx[1]) / 2
z0 = mn[2]
print(f"MESH bbox h={H:.3f} center=({cx:.3f},{cz:.3f}) z0={z0:.3f}")

# 量一下躯干宽度：取身高 0.6-0.75 之间的 x 范围
verts = [body.matrix_world @ v.co for v in body.data.vertices]
torso = [v for v in verts if z0 + H * 0.55 < v.z < z0 + H * 0.80]
if torso:
    tx = [v.x for v in torso]
    print(f"torso x range {min(tx):.3f} .. {max(tx):.3f} (width {max(tx)-min(tx):.3f})")

# ---- 骨架（VRoid / MMD 命名）------------------------------------------------
def P(x, fy, z):
    """相对坐标 -> 世界：x 以 cx 为中线，fy 是身高比例，z 是前后偏移"""
    return (cx + x * H, cz + z * H, z0 + fy * H)


BONES = [
    # (名字, 头, 尾, 父)
    ("J_Bip_C_Hips",       P(0, 0.530, 0.000), P(0, 0.585, 0.000), None),
    ("J_Bip_C_Spine",      P(0, 0.585, 0.000), P(0, 0.660, 0.000), "J_Bip_C_Hips"),
    ("J_Bip_C_Chest",      P(0, 0.660, 0.000), P(0, 0.720, 0.000), "J_Bip_C_Spine"),
    ("J_Bip_C_UpperChest", P(0, 0.720, 0.000), P(0, 0.790, 0.000), "J_Bip_C_Chest"),
    ("J_Bip_C_Neck",       P(0, 0.790, 0.000), P(0, 0.845, 0.000), "J_Bip_C_UpperChest"),
    ("J_Bip_C_Head",       P(0, 0.845, 0.000), P(0, 0.945, 0.000), "J_Bip_C_Neck"),
]

for S, sgn in (("L", 1), ("R", -1)):
    BONES += [
        (f"J_Bip_{S}_Shoulder", P(sgn * 0.030, 0.775, 0.000), P(sgn * 0.085, 0.780, 0.000), "J_Bip_C_UpperChest"),
        (f"J_Bip_{S}_UpperArm", P(sgn * 0.085, 0.780, 0.000), P(sgn * 0.115, 0.640, 0.000), f"J_Bip_{S}_Shoulder"),
        (f"J_Bip_{S}_LowerArm", P(sgn * 0.115, 0.640, 0.000), P(sgn * 0.132, 0.520, 0.000), f"J_Bip_{S}_UpperArm"),
        (f"J_Bip_{S}_Hand",     P(sgn * 0.132, 0.520, 0.000), P(sgn * 0.140, 0.450, 0.000), f"J_Bip_{S}_LowerArm"),
        (f"J_Bip_{S}_UpperLeg", P(sgn * 0.055, 0.520, 0.000), P(sgn * 0.060, 0.290, 0.000), "J_Bip_C_Hips"),
        (f"J_Bip_{S}_LowerLeg", P(sgn * 0.060, 0.290, 0.000), P(sgn * 0.062, 0.055, 0.000), f"J_Bip_{S}_UpperLeg"),
        (f"J_Bip_{S}_Foot",     P(sgn * 0.062, 0.055, 0.000), P(sgn * 0.062, 0.015, -0.055), f"J_Bip_{S}_LowerLeg"),
        (f"J_Bip_{S}_Toes",     P(sgn * 0.062, 0.015, -0.055), P(sgn * 0.062, 0.010, -0.095), f"J_Bip_{S}_Foot"),
    ]

arm = bpy.data.armatures.new("Armature")
rig = bpy.data.objects.new("Armature", arm)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode='EDIT')

made = {}
for name, head, tail, parent in BONES:
    b = arm.edit_bones.new(name)
    b.head = head
    b.tail = tail
    b.use_connect = False
    if parent and parent in made:
        b.parent = made[parent]
    made[name] = b

bpy.ops.object.mode_set(mode='OBJECT')

# ---- 自动权重 ---------------------------------------------------------------
body.select_set(True)
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.parent_set(type='ARMATURE_AUTO')

# glTF 只支持 4 个影响，归一化
# 4 权重上限：在 OBJECT 模式下用 data API 处理，避免 WEIGHT_PAINT 模式的上下文问题
bpy.context.view_layer.objects.active = body
if bpy.context.object.mode != 'OBJECT':
    bpy.ops.object.mode_set(mode='OBJECT')


# 确保 armature 修改器在
if not any(m.type == 'ARMATURE' for m in body.modifiers):
    m = body.modifiers.new("Armature", 'ARMATURE')
    m.object = rig

# 诊断
print('BODY parent:', body.parent.name if body.parent else None)
print('BODY modifiers:', [(m.type, getattr(m, 'object', None).name if getattr(m, 'object', None) else None) for m in body.modifiers])
print('BODY vgroups:', [g.name for g in body.vertex_groups])
print('RIG in scene:', rig.name, rig.parent)
for o in scene.objects:
    print('  obj', o.name, o.type, 'parent=', o.parent.name if o.parent else None)

os.makedirs(os.path.dirname(dst), exist_ok=True)
bpy.ops.export_scene.gltf(
    filepath=dst,
    export_format='GLB',
    use_selection=False,
    export_apply=False,
    export_skins=True,
    export_yup=True,
)
print("RIGGED", dst, os.path.getsize(dst) if os.path.exists(dst) else 0)
