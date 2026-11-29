// 生成的贴图把光照烘进去了，平均亮度只有 54–100（满值 255），进游戏就发黑。
// 按各自暗度做线性增益提亮（上限 2.05，避免把暗部噪点和脸部细节冲白）。
// 试过 gamma 曲线：会把整体颜色洗淡，不如线性。
//   node tools/costume/brighten_gen.mjs
import { NodeIO } from '@gltf-transform/core';
import sharp from 'sharp';
import fs from 'node:fs';

const DIR = 'E:/魔女之旅游戏开发/assets/models/chars';
const KEYS = ['A', 'B', 'C', 'D'];
const TARGET = 138;    // 目标平均亮度（0–255）
const CAP = 2.05;      // 增益上限
const io = new NodeIO();

for (const k of KEYS) {
  const path = `${DIR}/antq_gen_${k}.glb`;
  if (!fs.existsSync(path)) continue;
  const doc = await io.read(path);
  const root = doc.getRoot();
  const mat = root.listMaterials()[0];
  const tex = mat.getBaseColorTexture();
  if (!tex) { console.log(k, 'skip: no baseColor'); continue; }

  const src = Buffer.from(tex.getImage());
  const st = await sharp(src).stats();
  const meanMax = Math.max(...st.channels.slice(0, 3).map((c) => c.mean));
  const gain = Math.min(CAP, Math.max(1.15, TARGET / Math.max(1, meanMax)));

  const out = await sharp(src)
    .linear(gain, -(gain - 1) * 8)   // 提亮并轻微压回黑位
    .jpeg({ quality: 90, mozjpeg: true })
    .toBuffer();

  const st2 = await sharp(out).stats();
  const after = Math.max(...st2.channels.slice(0, 3).map((c) => c.mean));

  tex.setImage(new Uint8Array(out));
  tex.setMimeType('image/jpeg');
  await io.write(path, doc);
  console.log(`${k}: 平均 ${meanMax.toFixed(0)} -> ${after.toFixed(0)}  (gain ${gain.toFixed(2)})  ${(fs.statSync(path).size / 1048576).toFixed(2)} MB`);
}
