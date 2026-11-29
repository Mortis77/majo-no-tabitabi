// 四个骨董堂成员的游戏内多角度合影：绕 4 个方向各拍一张，挑受光/正面最好的一张。
//   node tools/acceptance/antq-gallery.mjs
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { build, serveGame } from '../../build.mjs';
import { launch, TMP } from '../cdp.mjs';

const root = fileURLToPath(new URL('../../', import.meta.url));
const output = path.resolve(process.env.MV_ANTQ_GALLERY || path.join(TMP, 'antq-gallery'));
await fs.mkdir(output, { recursive: true });

const bundle = await build({});
if (!bundle.ok) throw new Error(bundle.errors);
const { url, server } = await serveGame({ getBuild: async () => bundle });
const page = await launch({ width: 1400, height: 900 });

const say = (s) => console.log(s);

try {
  // 换到路上，草矮一点，人物不会被草挡住
  await page.goto(url + '?autostart=1&mute=1&quality=high&pr=1&dynres=0&foes=1&pos=620,-150');
  const deadline = Date.now() + 180000;
  while (!(await page.evaluate('window.__mvReady===true&&!!window.__game.player&&window.__game.mode==="play"'))) {
    if (Date.now() > deadline) throw new Error('boot timed out');
    await new Promise((r) => setTimeout(r, 200));
  }
  await page.evaluate(`(()=>{
    const s=document.createElement('style'); s.textContent='.mv-ui,.mv-ui *{visibility:hidden!important}';
    document.head.appendChild(s); return true;
  })()`);

  const setup = await page.evaluate(`(()=>{
    const G = window.__game, P = G.player;
    const types = ['antq_a','antq_b','antq_c','antq_d'];
    const base = P.pos.clone();
    const out = [];
    for (let i = 0; i < 4; i++) {
      const p = base.clone();
      p.x += (i - 1.5) * 0.95;
      p.z -= 6.0;
      p.y = G.world.groundAt(p.x, p.z, base.y + 1);
      const e = G.combat.spawn(types[i], p, {});
      if (e) { e.yaw = 0; e.persistent = true; }
      out.push({ t: types[i], ok: !!e });
    }
    G.debug.teleport(base.x - 12, base.z + 4);
    return { out, n: out.filter(o=>o.ok).length };
  })()`);
  say('布置: ' + JSON.stringify(setup));

  await new Promise((r) => setTimeout(r, 3500));

  const geo = await page.evaluate(`(()=>{
    const G = window.__game;
    const es = (G.combat?.enemies||[]).filter(e=>e&&!e.dead&&String(e.type).startsWith('antq_'));
    if (!es.length) return null;
    let minY = 1e9, sx = 0, sz = 0;
    for (const e of es) { minY = Math.min(minY, e.pos.y); sx += e.pos.x; sz += e.pos.z; }
    return { n: es.length, x: sx/es.length, y: minY, z: sz/es.length };
  })()`);
  say('中心: ' + JSON.stringify(geo));
  if (!geo) throw new Error('no enemies');

  const R = 3.9, H = 1.85, LOOK = 0.88;
  const dirs = [
    ['south', 0, -1],
    ['north', 0, 1],
    ['east', 1, 0],
    ['west', -1, 0],
  ];
  for (const [name, dx, dz] of dirs) {
    await page.evaluate(`(()=>{
      const T = window.__T;
      T.viewCam(${geo.x + dx * R}, ${geo.y + H}, ${geo.z + dz * R}, ${geo.x}, ${geo.y + LOOK}, ${geo.z});
      return true;
    })()`);
    await new Promise((r) => setTimeout(r, 1100));
    await page.screenshot(path.join(output, 'lineup-' + name + '.png'));
    say('拍了 ' + name);
  }

  // 四个单人特写：把该类型的移动速度临时归零，站定后再取景
  for (const t of ['antq_a', 'antq_b', 'antq_c', 'antq_d']) {
    const ok = await page.evaluate(`(()=>{
      const G = window.__game, P = G.player, T = window.__T;
      for (const e of (G.combat?.enemies||[]).slice()) {
        if (e && !e.dead && e.type === '${t}') e.dead = true;
      }
      if (G.TYPES && G.TYPES['${t}']) G.TYPES['${t}'].speed = 0;
      const p = P.pos.clone();
      p.z += 2.4;
      p.y = G.world.groundAt(p.x, p.z, P.pos.y + 1);
      const e = G.combat.spawn('${t}', p, {});
      if (!e) return false;
      e.yaw = 0;
      if (e.def) e.def.speed = 0;
      e.speed = 0;
      return { x:+p.x.toFixed(2), y:+p.y.toFixed(2), z:+p.z.toFixed(2) };
    })()`);
    if (!ok) { say(t + ' 取不到'); continue; }
    await new Promise((r) => setTimeout(r, 1200));
    const now = await page.evaluate(`(()=>{
      const G = window.__game, T = window.__T;
      const e = (G.combat?.enemies||[]).find(x=>x&&!x.dead&&x.type==='${t}');
      if (!e) return null;
      T.viewCam(e.pos.x + 0.25, e.pos.y + 1.25, e.pos.z + 2.7, e.pos.x, e.pos.y + 0.82, e.pos.z);
      return { x:+e.pos.x.toFixed(2), z:+e.pos.z.toFixed(2) };
    })()`);
    await new Promise((r) => setTimeout(r, 350));
    await page.screenshot(path.join(output, t + '.png'));
    say(t + ' 特写 ' + JSON.stringify(now));
  }
} finally {
  await page.close();
  server.close();
}
console.log('done ->', output);
