// 把生成角色的贴图压到游戏规格：baseColor 2048、其余 1024，几何不动。
//   node tools/costume/shrink_gen_tex.mjs
import { NodeIO } from '@gltf-transform/core';
import sharp from 'sharp';
import fs from 'node:fs';

const FILES = ['antq_gen_A', 'antq_gen_B', 'antq_gen_C', 'antq_gen_D'];
const DIR = 'E:/魔女之旅游戏开发/assets/models/chars';

const io = new NodeIO();

for (const name of FILES) {
  const path = `${DIR}/${name}.glb`;
  if (!fs.existsSync(path)) { console.log(`${name}: missing`); continue; }
  const before = fs.statSync(path).size;
  const doc = await io.read(path);
  const root = doc.getRoot();

  const baseColorTex = new Set();
  for (const m of root.listMaterials()) {
    const b = m.getBaseColorTexture();
    if (b) baseColorTex.add(b);
  }

  for (const tex of root.listTextures()) {
    const img = tex.getImage();
    if (!img) continue;
    const isBase = baseColorTex.has(tex);
    // baseColor 给 4096：脸和布料的花纹全在这一张上，压到 2048 会糊
    const maxPx = isBase ? 4096 : 2048;
    const q = isBase ? 90 : 88;
    const meta = await sharp(Buffer.from(img)).metadata();
    let pipe = sharp(Buffer.from(img));
    if (Math.max(meta.width, meta.height) > maxPx) {
      pipe = pipe.resize({ width: maxPx, height: maxPx, fit: 'inside', withoutEnlargement: true });
    }
    const out = await pipe.jpeg({ quality: q, mozjpeg: true }).toBuffer();
    tex.setImage(new Uint8Array(out));
    tex.setMimeType('image/jpeg');
    console.log(`  ${name} ${tex.getName() || '(noname)'} ${meta.width}x${meta.height} -> ${(out.byteLength / 1024).toFixed(0)} KB${isBase ? ' [base]' : ''}`);
  }

  await io.write(path, doc);
  const after = fs.statSync(path).size;
  console.log(`${name}: ${(before / 1048576).toFixed(2)} MB -> ${(after / 1048576).toFixed(2)} MB\n`);
}
