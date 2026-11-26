// 情欲表情：现有面部只有 joy/fun/angry/sorrow/surprised 五个 morph（外加 blink 与 a/i/u/e/o 口型），
// 没有 blush/shy/breath/daze。这里不新增模型资产，用两样东西拼出四阶段可见的反应：
//   · 一块程序化腮红贴片（billboard，贴在脸前，跟着头骨走）
//   · 现成的 blink / a 口型通道：眼睑压低、嘴微张，随阶段加深并带呼吸起伏
// 阶段 4 另由 player.js 把 rig.exert 压到 0.8（身体微颤）。
import * as THREE from 'three';
import { G } from '../core/game.js';

const STAGE = {
  1: { blush: 0.40, blink: 0.10, mouth: 0.00, w: 0.155, h: 0.052 },
  2: { blush: 0.58, blink: 0.28, mouth: 0.10, w: 0.166, h: 0.056 },
  3: { blush: 0.64, blink: 0.36, mouth: 0.26, w: 0.176, h: 0.060 },
  4: { blush: 0.82, blink: 0.52, mouth: 0.40, w: 0.186, h: 0.064 },
};

function blushTexture() {
  const w = 256, h = 96, c = document.createElement('canvas');
  c.width = w; c.height = h;
  const x = c.getContext('2d');
  x.clearRect(0, 0, w, h);
  for (const cx of [w * 0.24, w * 0.76]) {
    const g = x.createRadialGradient(cx, h * 0.5, 0, cx, h * 0.5, w * 0.17);
    g.addColorStop(0, 'rgba(255,96,132,0.95)');
    g.addColorStop(0.55, 'rgba(255,96,132,0.45)');
    g.addColorStop(1, 'rgba(255,96,132,0)');
    x.fillStyle = g;
    x.fillRect(cx - w * 0.17, 0, w * 0.34, h);
  }
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  t.needsUpdate = true;
  return t;
}

export function createArousalFace(P) {
  const rig0 = P && P.rig;
  if (!rig0) return null;
  const tex = blushTexture();
  const mat = new THREE.MeshBasicMaterial({
    map: tex, transparent: true, opacity: 0, depthWrite: false, depthTest: false,
    blending: THREE.NormalBlending, side: THREE.DoubleSide, toneMapped: false,
  });
  const mesh = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), mat);
  mesh.name = 'Arousal_blush';
  mesh.frustumCulled = false;
  mesh.renderOrder = 6;
  mesh.visible = false;
  (G.scene || rig0.group).add(mesh);

  let faceMesh = null;
  rig0.group.traverse((o) => { if (!faceMesh && o.morphTargetDictionary && o.morphTargetDictionary.blink !== undefined) faceMesh = o; });
  const box = new THREE.Box3(), center = new THREE.Vector3();
  let stage = 0, breathe = 0, cur = 0, curBlink = 0, curMouth = 0;
  const headPos = new THREE.Vector3(), fwd = new THREE.Vector3(), up = new THREE.Vector3(0, 1, 0), tmp = new THREE.Vector3(), _q = new THREE.Quaternion();

  function set(s) {
    const v = Math.max(0, Math.min(4, s | 0));
    if (v === stage) return;
    stage = v;
    mesh.visible = stage > 0;
    if (stage > 0) {
      const d = STAGE[stage];
      mesh.scale.set(d.w, d.h, 1);
    }
  }

  function update(dt) {
    breathe += dt * (stage >= 3 ? 3.6 : 2.2);
    const d = STAGE[stage] || null;
    const want = d ? d.blush : 0;
    cur += (want - cur) * Math.min(1, dt * 5);
    mat.opacity = cur;
    const r = P.rig || rig0;
    const head = r.bones?.head;
    if (head && stage > 0) {
      head.getWorldPosition(headPos);
      r.group.getWorldQuaternion(_q);
      fwd.set(0, 0, 1).applyQuaternion(_q).normalize();
      tmp.copy(headPos).addScaledVector(fwd, 0.06).addScaledVector(up, 0.014);
      mesh.position.copy(tmp);
      mesh.quaternion.copy(G.camera.quaternion);
    }
    if (stage > 0 && d) {
      const pulse = Math.sin(breathe) * (stage >= 3 ? 0.07 : 0.03);
      const wb = Math.max(0, Math.min(1, d.blink + pulse * 0.4));
      const wm = Math.max(0, Math.min(1, d.mouth + pulse));
      curBlink += (wb - curBlink) * Math.min(1, dt * 8);
      curMouth += (wm - curMouth) * Math.min(1, dt * 8);
      r.setExpression('blink', curBlink, 30);
      r.setExpression('a', curMouth, 30);
    } else if (curBlink || curMouth) {
      curBlink = curMouth = 0;
      r.setExpression('blink', 0, 20);
      r.setExpression('a', 0, 20);
    }
  }

  function dispose() {
    mesh.parent?.remove(mesh);
    mat.dispose(); tex.dispose();
  }

  return { set, update, dispose, mesh, get stage() { return stage; } };
}
