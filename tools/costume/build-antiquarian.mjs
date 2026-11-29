// 骨董堂 (the Antiquarian guild) — a proper garment build instead of the runtime kit.
//
//   node tools/costume/build-antiquarian.mjs
//
// Reads char_villager_b.glb, adds the guild's half-face cloth as a real skinned surface (same
// Tailor machinery the cast uses: rings, weighted to the standard MMD biped), then writes
// assets/models/chars/char_antiquarian.glb. The body, face, hair and clothes of the villager are
// kept as they are — only the cloth over the mouth is new. No cloak, no hat.
//
// Geometry notes:
//   * rings() takes rows of [y, radiusX, radiusZ, centreZ, halfOpeningAngle]; the fifth value
//     leaves a gap at +z, which is what makes the cape open at the front instead of closing
//     into a barrel.
//   * the cloth over the mouth is a short open ring; its gap faces the back of the head.
import fs from 'node:fs/promises';
import { NodeIO } from '@gltf-transform/core';
import { prune } from '@gltf-transform/functions';
import { Tailor, TAU, head, torso } from '../journey/tailor.mjs';

const SRC = 'assets/models/chars/char_villager_b.glb';
const OUT = 'assets/models/chars/char_antiquarian.glb';

/** The guild's wardrobe. `g` is a Tailor bound to the villager's skin.
 *  No cloak and no hat: a guild member walks the town dressed like anyone else and only pulls the
 *  cloth over the face when they stop pretending. */
export function antiquarian(g) {
  // ---- half-face cloth: covers mouth and nose, open at the back -------------------------------
  // The gap faces the back of the head, so the cloth wraps the front of the face and stops before
  // the ears. The folds keep it from reading as a smooth band.
  // Oval cross-section (the face is ~0.20 wide, ~0.14 deep), tapering under the chin, with a hem that
  // sags in the middle and gathers across the cloth so it does not read as a band around the mouth.
  g.rings('mask', [
    [1.398, 0.100, 0.090, 0.026, 1.02],
    [1.374, 0.112, 0.099, 0.030, 1.02],
    [1.346, 0.117, 0.103, 0.030, 1.02],
    [1.318, 0.110, 0.097, 0.026, 1.02],
    [1.292, 0.092, 0.081, 0.020, 1.02],
  ], {
    fold: 0.016,
    pleats: 11,
    seg: 44,
    weight: head,
    offset: Math.PI,
    warp: (a, v) => Math.sin(3 * a + 0.5) * 0.005 * v * v + Math.sin(9 * a + 1.2) * 0.0015 * (1 - v),
  });
}

const io = new NodeIO();
const doc = await io.read(SRC);
const root = doc.getRoot();
const skin = root.listSkins()[0];
const g = new Tailor(doc, skin, 'antq');
antiquarian(g);
// bake() reads the colours from here: [hex, finish]. 'woven' takes the cloth grain texture,
// 'brass' is the metal trim that reads as the guild's gold braid.
g.palette = {
  mask: [0xf2efe8, 'woven'],
};
await g.bake();

// prune is skipped: it strips the cloth texture baked above, which leaves the mesh untextured
const buf = await io.writeBinary(doc);
await fs.mkdir('assets/models/chars', { recursive: true });
await fs.writeFile(OUT, Buffer.from(buf));
console.log('wrote', OUT, buf.byteLength, 'bytes');
console.log('meshes:', root.listMeshes().map((m) => m.getName()).join(', '));
