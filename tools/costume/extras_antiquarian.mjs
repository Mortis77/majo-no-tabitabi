// 给 Blender 导出的骨董堂部件补 celmat 需要的材质 extras。
//
//   node tools/costume/extras_antiquarian.mjs
//
// Blender 的 Principled BSDF 只导得出 baseColor/roughness/metallic，仓库里决定「布料质感」的
// finish / garment / shadeAmbient / shadeColor 全部丢失，进游戏会退化成单色 lambert。
// 这个脚本只碰材质 extras，不动几何。
import { NodeIO } from '@gltf-transform/core';

const FILE = 'assets/models/chars/char_antiquarian_parts.glb';

// FINISH 表的合法值：stretch / voile / wool / linen / leather / brass / glass
// （没有 woven —— 写错会静默退成 linen）
const EXTRAS = {
  antq_cloak_mat: { garment: true, finish: 'wool', shadeAmbient: true, shadeColor: [0.42, 0.22, 0.58] },
  antq_brim_mat: { garment: true, finish: 'wool', shadeAmbient: true, shadeColor: [0.32, 0.18, 0.48] },
  antq_crown_mat: { garment: true, finish: 'wool' },
  antq_band_mat: { garment: true, finish: 'brass' },
  antq_mask_mat: { garment: true, finish: 'linen', shadeAmbient: true, shadeColor: [0.86, 0.86, 0.82] },
};

const io = new NodeIO();
const doc = await io.read(FILE);
const root = doc.getRoot();

let patched = 0;
for (const m of root.listMaterials()) {
  const e = EXTRAS[m.getName()];
  if (!e) {
    console.log('skip (no rule):', m.getName());
    continue;
  }
  m.setExtras({ ...(m.getExtras() || {}), ...e });
  patched++;
  console.log('patched', m.getName(), JSON.stringify(e));
}

// Blender 的 export_apply 会重建网格，data 名丢失，导出后按节点名补回来
let renamed = 0;
for (const node of root.listNodes()) {
  const mesh = node.getMesh();
  if (mesh && mesh.getName() !== node.getName()) {
    mesh.setName(node.getName());
    renamed++;
  }
}

await io.write(FILE, doc);
console.log('done,', patched, 'materials patched,', renamed, 'meshes renamed');
console.log('meshes:', root.listMeshes().map((m) => m.getName()).join(', '));
