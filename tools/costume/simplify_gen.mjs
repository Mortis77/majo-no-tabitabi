// UV 感知减面：用 meshoptimizer 的 simplifyWithAttributes，UV 接缝按权重保护，
// 避免 Blender Decimate 把 UV 岛压烂（裤子上那些斑块就是那么来的）。
//
//   node tools/costume/simplify_gen.mjs [--target 40000] [--files A,B,C,D]
import { NodeIO } from '@gltf-transform/core';
import { MeshoptSimplifier } from 'meshoptimizer';
import fs from 'node:fs';

const DIR = 'E:/魔女之旅游戏开发/assets/models/chars';
const SRC_DIR = 'E:/魔女之旅游戏开发';
const SRC = {
  A: '20261128021355_abbe0c88.glb',
  B: '20261128021537_421a66d3.glb',
  C: '20261128023210_30cf69e6.glb',
  D: '20261128025744_38594390.glb',
};
const HEIGHT = { A: 1.530, B: 1.440, C: 1.480, D: 1.550 };
const DEFAULT_TARGET = 42000;

const argTarget = (() => {
  const i = process.argv.indexOf('--target');
  return i > 0 ? Number(process.argv[i + 1]) : DEFAULT_TARGET;
})();
const argFiles = (() => {
  const i = process.argv.indexOf('--files');
  return i > 0 ? process.argv[i + 1].split(',') : ['A', 'B', 'C', 'D'];
})();

await MeshoptSimplifier.ready;
const io = new NodeIO();

function bboxOf(prim) {
  const a = prim.getAttribute('POSITION');
  const mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9];
  const arr = a.getArray();
  for (let i = 0; i < arr.length; i += 3) {
    for (let k = 0; k < 3; k++) {
      const v = arr[i + k];
      if (v < mn[k]) mn[k] = v;
      if (v > mx[k]) mx[k] = v;
    }
  }
  return { mn, mx };
}

for (const key of argFiles) {
  const srcPath = `${SRC_DIR}/${SRC[key]}`;
  const outPath = `${DIR}/antq_gen_${key}.glb`;
  console.log(`\n=== ${key}  <- ${SRC[key]}`);

  const doc = await io.read(srcPath);
  const root = doc.getRoot();
  const buffer = root.listBuffers()[0];

  for (const mesh of root.listMeshes()) {
    for (const prim of mesh.listPrimitives()) {
      const posAcc = prim.getAttribute('POSITION');
      const nrmAcc = prim.getAttribute('NORMAL');
      const uvAcc = prim.getAttribute('TEXCOORD_0');
      const idxAcc = prim.getIndices();
      if (!posAcc || !idxAcc) { console.log('  skip prim (no pos/idx)'); continue; }

      const positions = Float32Array.from(posAcc.getArray());
      const normals = nrmAcc ? Float32Array.from(nrmAcc.getArray()) : null;
      const uvs = uvAcc ? Float32Array.from(uvAcc.getArray()) : null;
      const nVerts = positions.length / 3;
      let indices = idxAcc.getArray();

      // 统一成 Uint32Array
      indices = indices instanceof Uint32Array ? indices : Uint32Array.from(indices);
      let triCount = indices.length / 3;
      console.log(`  in: ${nVerts} verts, ${triCount} tris, uv ${uvs ? 'yes' : 'no'}`);

      // 目标
      const targetIndexCount = Math.min(indices.length, argTarget * 3);
      if (triCount <= argTarget) {
        console.log('  already under target, skip simplify');
      } else {
        // UV 作为属性参与简化，权重高一点保护接缝
        const attrs = uvs ? uvs : new Float32Array(0);
        const attrStride = uvs ? 2 : 1;
        const weights = uvs ? [0.85] : [];
        const [simplified, error] = MeshoptSimplifier.simplifyWithAttributes(
          indices,
          positions,
          3,
          attrs,
          attrStride,
          weights,
          null,
          targetIndexCount,
          0.05,
          ['LockBorder'],
        );
        console.log(`  simplified -> ${simplified.length / 3} tris, error ${error.toFixed(5)}`);
        indices = simplified;
      }

      // 压缩：去掉没被引用的顶点
      const used = new Uint8Array(nVerts);
      for (let i = 0; i < indices.length; i++) used[indices[i]] = 1;
      let nOut = 0;
      const remap = new Int32Array(nVerts).fill(-1);
      for (let v = 0; v < nVerts; v++) if (used[v]) remap[v] = nOut++;
      const newIdx = new Uint32Array(indices.length);
      for (let i = 0; i < indices.length; i++) newIdx[i] = remap[indices[i]];

      const newPos = new Float32Array(nOut * 3);
      const newNrm = normals ? new Float32Array(nOut * 3) : null;
      const newUv = uvs ? new Float32Array(nOut * 2) : null;
      for (let v = 0; v < nVerts; v++) {
        const t = remap[v];
        if (t < 0) continue;
        newPos[t * 3] = positions[v * 3];
        newPos[t * 3 + 1] = positions[v * 3 + 1];
        newPos[t * 3 + 2] = positions[v * 3 + 2];
        if (newNrm) {
          newNrm[t * 3] = normals[v * 3];
          newNrm[t * 3 + 1] = normals[v * 3 + 1];
          newNrm[t * 3 + 2] = normals[v * 3 + 2];
        }
        if (newUv) {
          newUv[t * 2] = uvs[v * 2];
          newUv[t * 2 + 1] = uvs[v * 2 + 1];
        }
      }

      // 写回
      const acc = (type, arr) => doc.createAccessor().setType(type).setArray(arr).setBuffer(buffer);
      posAcc.setArray(newPos);
      if (newNrm && nrmAcc) nrmAcc.setArray(newNrm);
      if (newUv && uvAcc) uvAcc.setArray(newUv);
      idxAcc.setArray(newIdx);
      idxAcc.setType('SCALAR');
      console.log(`  out: ${nOut} verts, ${newIdx.length / 3} tris`);
    }
  }

  // 缩放 + 落地
  const allPrims = root.listMeshes().flatMap((m) => m.listPrimitives());
  const bb = bboxOf(allPrims[0]);
  const h = bb.mx[1] - bb.mn[1];
  const s = HEIGHT[key] / h;
  console.log(`  height ${h.toFixed(3)} -> ${HEIGHT[key]}  scale ${s.toFixed(4)}`);
  for (const prim of allPrims) {
    const a = prim.getAttribute('POSITION');
    const arr = Float32Array.from(a.getArray());
    const mnY = bb.mn[1];
    for (let i = 0; i < arr.length; i += 3) {
      arr[i] = arr[i] * s;
      arr[i + 1] = (arr[i + 1] - mnY) * s;   // 落地到 y=0
      arr[i + 2] = arr[i + 2] * s;
    }
    a.setArray(arr);
  }

  await io.write(outPath, doc);
  console.log(`  wrote ${outPath}  ${(fs.statSync(outPath).size / 1048576).toFixed(2)} MB`);
}
console.log('\nDONE');
