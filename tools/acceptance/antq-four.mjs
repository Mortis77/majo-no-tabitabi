// 验证骨董堂四个新成员能刷出来、挂上真模型、外观正确。
//   node tools/acceptance/antq-four.mjs
// 输出截图到 MV_ANTQ4_QA 或 .tmp/antq-four
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { build, serveGame } from '../../build.mjs';
import { launch, TMP } from '../cdp.mjs';

const root = fileURLToPath(new URL('../../', import.meta.url));
const output = path.resolve(process.env.MV_ANTQ4_QA || path.join(TMP, 'antq-four'));
await fs.mkdir(output, { recursive: true });

const bundle = await build({});
if (!bundle.ok) throw new Error(bundle.errors);
const { url, server } = await serveGame({ getBuild: async () => bundle });
const page = await launch({ width: 1280, height: 800 });

const lines = [];
const say = (s) => { lines.push(s); console.log(s); };

try {
  const errs = [];
  page.on('Runtime.consoleAPICalled', (m) => {
    if (m.type !== 'error') return;
    errs.push(m.args.map((a) => a.value ?? a.description).join(' ').slice(0, 300));
  });

  // 家门外那块平地（已有验收脚本用它当基准）
  await page.goto(url + '?autostart=1&mute=1&quality=high&pr=1&dynres=0&foes=1&pos=2100,330');
  const deadline = Date.now() + 180000;
  while (!(await page.evaluate('window.__mvReady===true&&!!window.__game.player&&window.__game.mode==="play"'))) {
    if (Date.now() > deadline) throw new Error('boot timed out');
    await new Promise((r) => setTimeout(r, 200));
  }
  await page.evaluate(`(()=>{
    const s=document.createElement('style'); s.textContent='.mv-ui,.mv-ui *{visibility:hidden!important}';
    document.head.appendChild(s); return true;
  })()`);

  say('玩家位置: ' + JSON.stringify(await page.evaluate(
    `(()=>{const P=window.__game.player; return {x:+P.pos.x.toFixed(2),y:+P.pos.y.toFixed(2),z:+P.pos.z.toFixed(2)};})()`
  )));

  const spawned = await page.evaluate(`(async()=>{
    const G = window.__game, P = G.player;
    const types = ['antq_a','antq_b','antq_c','antq_d'];
    const out = [];
    for (let i = 0; i < types.length; i++) {
      const p = P.pos.clone();
      p.x += (i - 1.5) * 2.0;
      p.z -= 1.2;
      p.y = G.world.groundAt(p.x, p.z, P.pos.y + 1);
      const e = G.combat.spawn(types[i], p, {});
      out.push({ type: types[i], ok: !!e, y: e ? +e.pos.y.toFixed(2) : null, keys: e ? Object.keys(e).slice(0, 14) : null });
    }
    return out;
  })()`);
  say('生成: ' + JSON.stringify(spawned));

  await new Promise((r) => setTimeout(r, 4000));

  const info = await page.evaluate(`(()=>{
    const G = window.__game;
    const es = (G.combat?.enemies||[]).filter(e=>e&&!e.dead&&String(e.type).startsWith('antq_'));
    return es.map(e=>{
      let meshes=0, skins=0, tris=0;
      const r = e.actor?.root || e.actor?.model || e.actor?.obj;
      if (r && r.traverse) r.traverse(o=>{
        if (o.isSkinnedMesh) { skins++; meshes++; tris += (o.geometry?.index?.count||0)/3; }
        else if (o.isMesh) meshes++;
      });
      return {
        type: e.type, asset: e.actor?.assetId, hasActor: !!e.actor,
        actorKeys: e.actor ? Object.keys(e.actor).slice(0,12) : null,
        meshes, skins, tris: Math.round(tris),
        y: +e.pos.y.toFixed(2),
      };
    });
  })()`);
  say('模型: ' + JSON.stringify(info));

  await page.screenshot(path.join(output, 'spawned.png'));

  const aimed = await page.evaluate(`(()=>{
    const G = window.__game;
    const es = (G.combat?.enemies||[]).filter(e=>e&&!e.dead&&String(e.type).startsWith('antq_'));
    if (!es.length) return null;
    const mid = es.reduce((a,e)=>({x:a.x+e.pos.x/es.length, y:a.y+e.pos.y/es.length, z:a.z+e.pos.z/es.length}), {x:0,y:0,z:0});
    if (G.test && G.test.viewCam) G.test.viewCam(mid.x, mid.y+1.2, mid.z+3.2, mid.x, mid.y+0.85, mid.z);
    return { n: es.length, x:+mid.x.toFixed(2), y:+mid.y.toFixed(2), z:+mid.z.toFixed(2) };
  })()`);
  say('对准: ' + JSON.stringify(aimed));

  // 把玩家挪到敌人正前方 3 米，用正常第三人称镜头看
  const moved = await page.evaluate(`(()=>{
    const G = window.__game, P = G.player;
    const es = (G.combat?.enemies||[]).filter(e=>e&&!e.dead&&String(e.type).startsWith('antq_'));
    if (!es.length) return false;
    const mid = es.reduce((a,e)=>({x:a.x+e.pos.x/es.length, z:a.z+e.pos.z/es.length}), {x:0,z:0});
    G.debug?.teleport?.(mid.x, mid.z - 5.2);
    if (P) P.yaw = 0;
    return true;
  })()`);
  say('拉近: ' + moved);
  await new Promise((r) => setTimeout(r, 2000));
  await page.screenshot(path.join(output, 'closeup.png'));

  if (errs.length) {
    say('控制台错误 ' + errs.length + ' 条');
    for (const e of errs.slice(0, 6)) console.error(e);
  } else {
    say('控制台无错误');
  }
} finally {
  await fs.writeFile(path.join(output, 'report.txt'), lines.join('\n') + '\n', 'utf8');
  await page.close();
  server.close();
}
console.log('done ->', output);
