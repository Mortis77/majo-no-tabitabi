// In-game half of the 情欲 stage plates (tools/play.mjs --script): 4 arousal stages on the face, so the blush decal and the
// blink/mouth channels can be checked by eye. Same staging as tools/arousal/expressions.shot.js (pose held, only her drawn).
const P = G.player, sleep = (ms) => T.wait(ms), OUT = { shots: [] };
const TH = G.THREE, LAYER = 7;
try { G.env.setHour?.(10.5); } catch (e) { /* */ }
await P.setOutfit('apprentice', { quiet: true }); await sleep(1200);
P.rig.fidgets = false; P.rig.play?.('idle', { restart: true }); await sleep(1200);

const vis = P.rig.group;
const got = [];
vis.traverse((o) => { if (o.layers.test(G.camera.layers)) { got.push(o); o.layers.enable(LAYER); } });
const lights = []; G.scene.traverse((o) => { if (o.isLight && !o.layers.isEnabled(LAYER)) { o.layers.enable(LAYER); lights.push(o); } });
const camMask = G.camera.layers.mask; G.camera.layers.set(LAYER);
const hidden = [];
for (let n = G.renderer.domElement; n && n.parentElement; n = n.parentElement) for (const sib of n.parentElement.children) if (sib !== n && sib.style.opacity !== '0') { hidden.push(sib); sib.style.opacity = '0'; }
const keepBg = G.scene.background; G.scene.background = new TH.Color(0x2b2b33);
const fw = P.rig.group.getWorldDirection(new TH.Vector3());
const a = Math.atan2(fw.x, fw.z) + 0.26, p = P.pos;
const cam = () => T.viewCam(p.x + Math.sin(a) * 0.52, p.y + 1.4, p.z + Math.cos(a) * 0.52, p.x, p.y + 1.36, p.z);

for (const [nm, ar] of [['stage1', 20], ['stage2', 40], ['stage3', 65], ['stage4', 88]]) {
  P._S.arousal = ar; P._S.climaxT = 0;
  await sleep(900);                    // let the face layer settle
  P._S.arouseFace?.mesh?.layers?.enable(LAYER);
  cam(); await T.frames(3); cam(); await T.frames(2);
  await T.shot(nm);
  OUT.shots.push({ nm, arousal: P._S.arousal, stage: P._S.arouseStage, eyes: P.rig.expressions?.blink?.cur, mouth: P.rig.expressions?.a?.cur,
    dbg: (() => { const f = P._S.arouseFace; const m = f?.mesh; const c = new TH.Vector3(); P.rig.bones.head.getWorldPosition(c); return { has: !!f, vis: m?.visible, op: m?.material?.opacity, mp: m?.position?.toArray().map(v => +v.toFixed(2)), hp: c.toArray().map(v => +v.toFixed(2)), camq: !!m?.quaternion }; })() });
}

P._S.arousal = 0; P._S.arouseStage = -1;
G.scene.background = keepBg; G.camera.layers.mask = camMask;
for (const o of lights) o.layers.disable(LAYER); for (const o of got) o.layers.disable(LAYER);
for (const e of hidden) e.style.opacity = '';
T.cam();
OUT.errors = T.errors();
return OUT;
