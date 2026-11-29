// 骨董堂四个角色的手臂绑定在 A-pose（垂臂）上，而 anim_ual / anim_miko 的剪辑按 T-pose 创作。
// 播放前把手臂骨的角度补一个固定偏移，两组姿势就能对上。
//
// 原理：骨架的 rest 旋转是单位四元数（VRoid 惯例），骨的"朝向"由子骨偏移表达。
//   A-pose 子骨偏移 d_a 指向斜下方，T-pose 偏移 d_t 指向水平，d_t = Q · d_a。
//   剪辑给的局部旋转 R，在实际骨架上让子骨指向 R·d_a；
//   要让它等同于 VRoid 的 R·d_t = R·Q·d_a，就取 R' = R·Q。
//   所以每个关键帧四元数右乘 Q。
//
// 用法（在绑定剪辑的地方，按角色开关）：
//   import { aposeArmOffset, retargetClipForAposeArms } from './apose-arms.js';
//   if (model.userData?.aposeArms) retargetClipForAposeArms(clip, 78);
//
// Q 的轴是 Z（世界坐标，因为 rest 旋转是单位）。左臂 +78°，右臂 -78°。

import { Quaternion } from 'three';

/** 手臂从水平下垂的角度（度），和 rig_gen.mjs 的 ARM_DROP_DEG 保持一致 */
export const A_POSE_ARM_DROP = 78;

/** 左臂 / 右臂各自的校正四元数 */
export function aposeArmOffset(dropDeg = A_POSE_ARM_DROP) {
  const a = (dropDeg * Math.PI) / 180;
  const axis = { x: 0, y: 0, z: 1 };
  const qL = new Quaternion().setFromAxisAngle(axis, a);
  const qR = new Quaternion().setFromAxisAngle(axis, -a);
  return { qL, qR };
}

const ARM_BONES = (S) => [
  `J_Bip_${S}_Shoulder`,
  `J_Bip_${S}_UpperArm`,
  `J_Bip_${S}_LowerArm`,
  `J_Bip_${S}_Hand`,
];

const NAMES_L = new Set(ARM_BONES('L'));
const NAMES_R = new Set(ARM_BONES('R'));

/**
 * 就地改写一个 AnimationClip：给手臂骨的 quaternion 轨道右乘校正四元数。
 * 只动四元数轨道，位置/缩放轨道不碰。
 */
export function retargetClipForAposeArms(clip, dropDeg = A_POSE_ARM_DROP) {
  const { qL, qR } = aposeArmOffset(dropDeg);
  const tmp = new Quaternion();
  let touched = 0;

  for (const track of clip.tracks) {
    const m = /^([^.]+)\.quaternion$/.exec(track.name);
    if (!m) continue;
    const bone = m[1];
    let q = null;
    if (NAMES_L.has(bone)) q = qL;
    else if (NAMES_R.has(bone)) q = qR;
    else continue;

    const v = track.values;
    for (let i = 0; i < v.length; i += 4) {
      tmp.set(v[i], v[i + 1], v[i + 2], v[i + 3]);
      tmp.multiply(q);            // R' = R · Q
      tmp.normalize();
      v[i] = tmp.x; v[i + 1] = tmp.y; v[i + 2] = tmp.z; v[i + 3] = tmp.w;
    }
    touched++;
  }
  return touched;
}
