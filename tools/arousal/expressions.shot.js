// In-game half of tools/arousal/expressions.mjs (runs inside tools/play.mjs): a head-and-shoulders plate for each facial
// expression the heroine's face actually carries. The rig writes an expression straight into a morph of that name, so a name
// with no morph is silently invisible — the shot list is filtered against the model's own morph dictionary and the json
// says which of the 情欲 set (blush/shy/breath/daze) the asset does NOT have.
const P = G.player, sleep = (ms) => T.wait(ms), OUT = { shots: [], morphs: [], missing: [] };
const TH = G.THREE;
const WANT = ['joy', 'fun', 'angry', 'sorrow', 'surprised', 'blush', 'shy', 'breath', 'daze'];
const LAYER = 7;
try { G.env.setHour?.(10.5); } catch (e) { /* */ }

// every morph name the face meshes carry
const names = new Set();
P.rig.group.traverse((o) => { if (o.morphTargetDictionary) for (const k of Object.keys(o.morphTargetDictionary)) names.add(k); });
OUT.morphs = [...names].sort();
OUT.missing = WANT.filter((n) => !names.has(n));

await P.setOutfit('apprentice', { quiet: true });   // no hat: the brim shadows the eyes await sleep(1200);
P.rig.fidgets = false; P.rig.play?.('idle', { restart: true }); await sleep(1200);

// hold the pose, hide everything but her, frame the head
const ts = G.time.scale; G.time.scale = 0; await T.frames(3);
const vis = [];
P.rig.group.traverse((o) => { if (o.layers.test(G.camera.layers)) { vis.push(o); o.layers.enable(LAYER); } });
const lights = []; G.scene.traverse((o) => { if (o.isLight && !o.layers.isEnabled(LAYER)) { o.layers.enable(LAYER); lights.push(o); } });
const camMask = G.camera.layers.mask; G.camera.layers.set(LAYER);
const hidden = [];
for (let n = G.renderer.domElement; n && n.parentElement; n = n.parentElement) for (const sib of n.parentElement.children) if (sib !== n && sib.style.opacity !== '0') { hidden.push(sib); sib.style.opacity = '0'; }
const keepBg = G.scene.background; G.scene.background = new TH.Color(0x2b2b33);
const fw = P.rig.group.getWorldDirection(new TH.Vector3());
const a = Math.atan2(fw.x, fw.z) + 0.26;
const p = P.pos;
const cam = () => T.viewCam(p.x + Math.sin(a) * 0.52, p.y + 1.4, p.z + Math.cos(a) * 0.52, p.x, p.y + 1.36, p.z);
// the hat brim shadows half the face: take it off for these plates
const hat = [];
P.rig.group.traverse((o) => { if (o.isMesh && /hat|Hat|witchHat/i.test(o.name)) { hat.push(o); o.visible = false; } });

for (const nm of WANT) {
  if (!names.has(nm)) continue;
  for (const k in P.rig.expressions) { const x = P.rig.expressions[k]; x.target = 0; x.cur = 0; }
  P.rig.setExpression(nm, 1, 60);
  { const st = P.rig.expressions[nm]; if (st) st.cur = 1; }   // the clock is held at 0: snap the morph, do not damp toward it
  cam(); await T.frames(4); cam(); await T.frames(2);
  await T.shot(nm);
  OUT.shots.push(nm);
}
for (const k in P.rig.expressions) P.rig.expressions[k].target = 0;
for (const o of hat) o.visible = true;
G.scene.background = keepBg; G.camera.layers.mask = camMask;
for (const o of lights) o.layers.disable(LAYER); for (const o of vis) o.layers.disable(LAYER);
for (const e of hidden) e.style.opacity = '';
G.time.scale = ts; T.cam();
OUT.errors = T.errors();
return OUT;
