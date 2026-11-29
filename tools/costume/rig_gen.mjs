// 给生成的四个角色绑 VRoid 命名的人形骨架。
//
//   node tools/costume/rig_gen.mjs [--files A,B,C,D]
//
// 管线：
//   1. 在 A-pose 网格上摆 A-pose 骨架（骨骼落在手臂里），算权重
//   2. 用 LBS 把网格从 A-pose 变形到 T-pose（VRoid 比例）
//   3. 在 T-pose 网格上重建 T-pose 骨架，重新算权重（肘腕旋转中心对上了）
//   4. 写 skin + IBM
//
// 为什么必须先变形：glTF 蒙皮是 world = Σ w·jointWorld·IBM·v，旋转中心来自 jointWorld。
// A-pose 的手腕和 T-pose 的手腕差 20cm，直接绑会让前臂绕着一个不存在的支点甩。
import { NodeIO } from '@gltf-transform/core';
import fs from 'node:fs';

const DIR = 'E:/魔女之旅游戏开发/assets/models/chars';
const FILES = (() => {
  const i = process.argv.indexOf('--files');
  return i > 0 ? process.argv[i + 1].split(',') : ['A', 'B', 'C', 'D'];
})();

const io = new NodeIO();

// ---------------- 数学 ----------------
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
const mul = (a, s) => [a[0] * s, a[1] * s, a[2] * s];
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const len = (a) => Math.sqrt(dot(a, a));
const normv = (a) => { const l = len(a) || 1; return [a[0] / l, a[1] / l, a[2] / l]; };

const distToSegment = (p, a, b) => {
  const ab = sub(b, a);
  const ap = sub(p, a);
  const l2 = dot(ab, ab);
  const t = l2 > 1e-12 ? Math.max(0, Math.min(1, dot(ap, ab) / l2)) : 0;
  return len(sub(p, add(a, mul(ab, t))));
};

// VRoid T-pose 比例（除以身高 1.535）
const V = {
  hips: [0, 0.5720, 0.0033], spine: [0, 0.6040, 0.0098], chest: [0, 0.6729, 0.0182],
  upperChest: [0, 0.7486, 0.0098], neck: [0, 0.8176, -0.0104], head: [0, 0.8612, -0.0046],
  shoulder: [0.0137, 0.8013, -0.0065], upperArm: [0.0658, 0.7922, -0.0033],
  lowerArm: [0.1980, 0.7857, -0.0026], hand: [0.3277, 0.7857, 0.0085],
  upperLeg: [0.0463, 0.5479, 0.0013], lowerLeg: [0.0345, 0.3342, -0.0026],
  foot: [0.0280, 0.0834, -0.0150], toes: [0.0280, 0.0300, -0.0750],
};

/** A-pose 手臂下垂角（从水平算），实测生成模型手臂几乎垂直 */
const ARM_DROP_DEG = 78;

function buildBones(H, offset, mode) {
  const O = offset;
  const P = (v, sgn = 1) => add([sgn * v[0] * H, v[1] * H, v[2] * H], O);

  const list = [
    ['Root', add([0, 0, 0], O), null],
    ['J_Bip_C_Hips', P(V.hips), 'Root'],
    ['J_Bip_C_Spine', P(V.spine), 'J_Bip_C_Hips'],
    ['J_Bip_C_Chest', P(V.chest), 'J_Bip_C_Spine'],
    ['J_Bip_C_UpperChest', P(V.upperChest), 'J_Bip_C_Chest'],
    ['J_Bip_C_Neck', P(V.neck), 'J_Bip_C_UpperChest'],
    ['J_Bip_C_Head', P(V.head), 'J_Bip_C_Neck'],
  ];

  const drop = (ARM_DROP_DEG * Math.PI) / 180;
  for (const [S, sgn] of [['L', 1], ['R', -1]]) {
    const sh = P(V.upperArm, sgn);
    list.push([`J_Bip_${S}_Shoulder`, P(V.shoulder, sgn), 'J_Bip_C_UpperChest']);
    list.push([`J_Bip_${S}_UpperArm`, sh, `J_Bip_${S}_Shoulder`]);

    if (mode === 'tpose') {
      list.push([`J_Bip_${S}_LowerArm`, P(V.lowerArm, sgn), `J_Bip_${S}_UpperArm`]);
      list.push([`J_Bip_${S}_Hand`, P(V.hand, sgn), `J_Bip_${S}_LowerArm`]);
    } else {
      // A-pose：沿肩往下放
      const l1 = len(sub(P(V.lowerArm, sgn), sh));
      const l2 = len(sub(P(V.hand, sgn), P(V.lowerArm, sgn)));
      const dir = normv([sgn * Math.cos(drop), -Math.sin(drop), 0]);
      const el = add(sh, mul(dir, l1));
      const wr = add(el, mul(dir, l2));
      list.push([`J_Bip_${S}_LowerArm`, el, `J_Bip_${S}_UpperArm`]);
      list.push([`J_Bip_${S}_Hand`, wr, `J_Bip_${S}_LowerArm`]);
    }

    list.push(
      [`J_Bip_${S}_UpperLeg`, P(V.upperLeg, sgn), 'J_Bip_C_Hips'],
      [`J_Bip_${S}_LowerLeg`, P(V.lowerLeg, sgn), `J_Bip_${S}_UpperLeg`],
      [`J_Bip_${S}_Foot`, P(V.foot, sgn), `J_Bip_${S}_LowerLeg`],
      [`J_Bip_${S}_Toes`, P(V.toes, sgn), `J_Bip_${S}_Foot`],
    );
  }
  return list;
}

/** 补末端短骨，让每根骨的线段有长度 */
function withTails(list, H) {
  const byName = new Map(list.map(([n, w, p]) => [n, { n, w, p }]));
  const segs = [];
  for (const [name, w, parent] of list) {
    const child = list.find(([, , p]) => p === name);
    let tail;
    if (child) tail = child[1];
    else if (name === 'J_Bip_C_Head') tail = add(w, [0, 0.06 * H, 0]);
    else if (name.endsWith('_Toes')) tail = add(w, [0, 0, -0.04 * H]);
    else if (name === 'Root') tail = add(w, [0, 0.05 * H, 0]);
    else tail = add(w, [0, -0.04 * H, 0]);
    segs.push({ name, a: w, b: tail, parent });
  }
  return segs;
}

/** 距离衰减权重，返回 {J, W} 每顶点 4 个 */
function computeWeights(positions, segs, H, headY, jointNames, centerX, centerZ) {
  const nVerts = positions.length / 3;
  const JOINTS = new Uint16Array(nVerts * 4);
  const WEIGHTS = new Float32Array(nVerts * 4);
  const nSeg = segs.length;
  const wbuf = new Float64Array(nSeg);
  const headIdx = jointNames.indexOf('J_Bip_C_Head');
  const hipsIdx = jointNames.indexOf('J_Bip_C_Hips');
  const segJ = segs.map((s) => jointNames.indexOf(s.name));
  const sigma = segs.map((s) => {
    const L = len(sub(s.b, s.a));
    // 手臂骨收紧（否则会把手边的布料拽动），躯干略宽保证过渡平滑
    const arm = /_Shoulder$|_UpperArm$|_LowerArm$|_Hand$/.test(s.name);
    return Math.max(L * (arm ? 0.50 : 0.55), (arm ? 0.026 : 0.030) * H);
  });

  for (let v = 0; v < nVerts; v++) {
    const p = [positions[v * 3], positions[v * 3 + 1], positions[v * 3 + 2]];
    // 头部刚性：从颅底往下留一点点，并且限制在头部半径内（别把肩和披肩一起绑上）
    const dxC = p[0] - centerX, dzC = p[2] - centerZ;
    if (p[1] > headY - 0.036 * H && Math.hypot(dxC, dzC) < 0.175 * H) {
      JOINTS[v * 4] = headIdx; WEIGHTS[v * 4] = 1; continue;
    }
    let best = [0, 0, 0, 0];
    let bestW = [0, 0, 0, 0];
    let sum = 0;
    const isArm = (s) => /_Shoulder$|_UpperArm$|_LowerArm$|_Hand$/.test(segs[s].name);
    for (let s = 0; s < nSeg; s++) {
      // 躯干中轴附近不吃手臂权重（否则抬手会把胸口的布料拽走）
      if (isArm(s) && Math.abs(dxC) < 0.055 * H && p[1] > 0.55 * H) continue;
      const d = distToSegment(p, segs[s].a, segs[s].b);
      const sg = sigma[s];
      const w = Math.exp(-(d * d) / (sg * sg));
      if (w <= 0) continue;
      // 插到前四
      for (let k = 0; k < 4; k++) {
        if (w > bestW[k]) {
          for (let m = 3; m > k; m--) { bestW[m] = bestW[m - 1]; best[m] = best[m - 1]; }
          bestW[k] = w; best[k] = s;
          break;
        }
      }
    }
    for (let k = 0; k < 4; k++) sum += bestW[k];
    if (sum <= 1e-12) {
      JOINTS[v * 4] = hipsIdx; WEIGHTS[v * 4] = 1; continue;
    }
    for (let k = 0; k < 4; k++) {
      JOINTS[v * 4 + k] = segJ[best[k]] >= 0 ? segJ[best[k]] : hipsIdx;
      WEIGHTS[v * 4 + k] = bestW[k] / sum;
    }
  }
  return { JOINTS, WEIGHTS };
}

// ---------------- 主流程 ----------------
for (const key of FILES) {
  const path = `${DIR}/antq_gen_${key}.glb`;
  if (!fs.existsSync(path)) { console.log(`skip ${key}`); continue; }
  console.log(`\n=== ${key}`);
  const doc = await io.read(path);
  const root = doc.getRoot();
  const buffer = root.listBuffers()[0];
  const mesh = root.listMeshes()[0];
  const prim = mesh.listPrimitives()[0];
  const posAcc = prim.getAttribute('POSITION');
  const positions = Float32Array.from(posAcc.getArray());
  const nVerts = positions.length / 3;

  let mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9];
  for (let i = 0; i < positions.length; i += 3) {
    for (let k = 0; k < 3; k++) {
      const v = positions[i + k];
      if (v < mn[k]) mn[k] = v;
      if (v > mx[k]) mx[k] = v;
    }
  }
  const H = mx[1] - mn[1];
  const offset = [(mn[0] + mx[0]) / 2, mn[1], (mn[2] + mx[2]) / 2];

  // --- 1. A-pose 骨架与权重 ---
  const aBones = buildBones(H, offset, 'apose');
  const aSegs = withTails(aBones, H);
  const aNames = aBones.map(([n]) => n);
  const headY = add([0, V.head[1] * H, 0], offset)[1];
  const aw = computeWeights(positions, aSegs, H, headY, aNames, offset[0], offset[2]);
  console.log(`  A-pose: ${aSegs.length} segs, weights done`);

  // --- 2/3. 直接用 A-pose 骨架绑定（不转 T-pose） ---
  // 骨骼贴着真实手臂，权重自然；库动画的 rest 差异由 clip 偏移校正（见 tools/costume/clip_apose_offset.mjs）
  const tBones = aBones;
  const tSegs = aSegs;
  const tNames = aNames;
  const tWorld = new Map(aBones.map(([n, w]) => [n, w]));

  // --- 4. 写回 ---
  const acc = (type, arr) => doc.createAccessor().setType(type).setArray(arr).setBuffer(buffer);
  prim.setAttribute('JOINTS_0', acc('VEC4', aw.JOINTS));
  prim.setAttribute('WEIGHTS_0', acc('VEC4', aw.WEIGHTS));

  // 节点
  const scene = root.listScenes()[0] || doc.createScene();
  const nodes = new Map();
  const local = new Map();
  for (const [name, w, parent] of tBones) {
    const pw = parent ? tWorld.get(parent) : [0, 0, 0];
    local.set(name, sub(w, pw));
  }
  for (const [name, , parent] of tBones) {
    const n = doc.createNode(name).setTranslation(local.get(name));
    nodes.set(name, n);
    if (parent) nodes.get(parent).addChild(n);
    else scene.addChild(n);
  }

  // IBM
  const ibm = new Float32Array(tNames.length * 16);
  for (let j = 0; j < tNames.length; j++) {
    const w = tWorld.get(tNames[j]);
    ibm[j * 16] = 1; ibm[j * 16 + 5] = 1; ibm[j * 16 + 10] = 1; ibm[j * 16 + 15] = 1;
    ibm[j * 16 + 12] = -w[0];
    ibm[j * 16 + 13] = -w[1];
    ibm[j * 16 + 14] = -w[2];
  }

  for (const old of root.listSkins()) old.dispose();
  const skin = doc.createSkin(`antq_gen_${key}_skin`);
  for (const n of tNames) skin.addJoint(nodes.get(n));
  skin.setInverseBindMatrices(acc('MAT4', ibm));

  let meshNode = root.listNodes().find((n) => n.getMesh() === mesh);
  if (!meshNode) {
    meshNode = doc.createNode(`antq_gen_${key}_body`).setMesh(mesh);
    scene.addChild(meshNode);
  }
  meshNode.setName(`antq_gen_${key}_body`);
  meshNode.setSkin(skin);

  await io.write(path, doc);
  console.log(`  joints ${tNames.length}, verts ${nVerts}, ${(fs.statSync(path).size / 1048576).toFixed(2)} MB`);
}
console.log('\nDONE');
