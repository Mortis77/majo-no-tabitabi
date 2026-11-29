// 给四个生成角色的材质补 celmat 需要的 extras，否则阴面会被压得很暗。
//   node tools/costume/extras_gen.mjs
// 合法 finish：stretch / voile / wool / linen / leather / brass / glass（写错会静默退成 linen）
import { NodeIO } from '@gltf-transform/core';
import fs from 'node:fs';

const DIR = 'E:/魔女之旅游戏开发/assets/models/chars';
const KEYS = ['A', 'B', 'C', 'D'];

// 每个角色整体偏布料，阴影色取该角色主色调的暗部
const SHADE = {
  A: [0.30, 0.34, 0.30],   // 深绿短袍 + 灰褐披肩
  B: [0.34, 0.34, 0.42],   // 深蓝斗篷 + 米白围裙
  C: [0.44, 0.26, 0.30],   // 枣红长袍 + 米色围裙
  D: [0.34, 0.26, 0.20],   // 深棕夹克
};

const io = new NodeIO();

for (const k of KEYS) {
  const path = `${DIR}/antq_gen_${k}.glb`;
  if (!fs.existsSync(path)) { console.log(`skip ${k}`); continue; }
  const doc = await io.read(path);
  const root = doc.getRoot();
  // 不写 shadeColor：这四个角色身上颜色多，单一暗部色会把所有阴面染成一块
  const extras = {
    garment: true,
    finish: 'linen',
    shadeAmbient: true,
  };
  let n = 0;
  for (const m of root.listMaterials()) {
    m.setExtras({ ...(m.getExtras() || {}), ...extras });
    n++;
  }
  await io.write(path, doc);
  console.log(`${k}: ${n} 个材质补了 extras`);
}
