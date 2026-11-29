// 打开游戏自带地图，等底板绘制完成后截图，确认骨董堂三个营地标在上面。
//   node tools/acceptance/antq-map.mjs
import path from 'node:path';
import fs from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { build, serveGame } from '../../build.mjs';
import { launch, TMP } from '../cdp.mjs';

const root = fileURLToPath(new URL('../../', import.meta.url));
const out = path.resolve(path.join(TMP, 'antq-map'));
await fs.mkdir(out, { recursive: true });

const bundle = await build({});
const { url, server } = await serveGame({ getBuild: async () => bundle });
const page = await launch({ width: 1280, height: 800 });
const say = (s) => console.log(s);

try {
  await page.goto(url + '?autostart=1&mute=1&quality=high&pr=1&dynres=0&foes=1&devmap=1&pos=180,-208');
  const deadline = Date.now() + 180000;
  while (!(await page.evaluate('window.__mvReady===true&&!!window.__game.player&&window.__game.mode==="play"'))) {
    if (Date.now() > deadline) throw new Error('boot timed out');
    await new Promise((r) => setTimeout(r, 200));
  }

  // 按 M 打开地图
  await page.evaluate(`(()=>{ window.__T.press('KeyM'); return true; })()`);

  // 等底板画完（.mp-wait 被隐藏）
  let painted = false;
  for (let i = 0; i < 90; i++) {
    painted = await page.evaluate(`(()=>{
      const w = document.querySelector('.mp-wait');
      if (!w) return false;
      return getComputedStyle(w).display === 'none';
    })()`);
    if (painted) break;
    await new Promise((r) => setTimeout(r, 500));
  }
  say('底板绘制完成: ' + painted);

  // 缩到全景，把九个营地都框进来（键盘 Minus 是缩小）
  for (let i = 0; i < 10; i++) {
    await page.evaluate(`(()=>{ window.__T.press('Minus'); return true; })()`);
    await new Promise((r) => setTimeout(r, 180));
  }
  await new Promise((r) => setTimeout(r, 1500));

  const state = await page.evaluate(`(()=>{
    const G = window.__game;
    const mk = [...document.querySelectorAll('.mp-mk')];
    const labels = mk.map(n => { const tx = n.querySelector('.tx'); return tx ? tx.textContent : ''; }).filter(Boolean);
    const vis = mk.filter(n => { const tx = n.querySelector('.tx'); return tx && getComputedStyle(tx).display !== 'none'; }).length;
    return { mode: G.mode, markers: mk.length, visibleLabels: vis, labels, waiting: !!document.querySelector('.mp-wait') && getComputedStyle(document.querySelector('.mp-wait')).display !== 'none' };
  })()`);
  say('地图: ' + JSON.stringify(state));

  await page.screenshot(path.join(out, 'map.png'));

  // 再放大三档看细节
  for (let i = 0; i < 3; i++) {
    await page.evaluate(`(()=>{ window.__T.press('Equal'); return true; })()`);
    await new Promise((r) => setTimeout(r, 180));
  }
  await new Promise((r) => setTimeout(r, 1200));
  await page.screenshot(path.join(out, 'map-zoom.png'));

  // 关键验证：不带 devmap 时玩家看不到这些标记
  await page.goto(url + '?autostart=1&mute=1&quality=high&pr=1&dynres=0&foes=1&pos=180,-208');
  const d2 = Date.now() + 180000;
  while (!(await page.evaluate('window.__mvReady===true&&!!window.__game.player&&window.__game.mode==="play"'))) {
    if (Date.now() > d2) throw new Error('boot timed out (no-devmap)');
    await new Promise((r) => setTimeout(r, 200));
  }
  const plain = await page.evaluate(`(()=>{
    const G = window.__game;
    const all = (G.ui?.providers?.mapMarkers?.() || []);
    return { total: all.length, camps: all.filter(m => m && typeof m.label === 'string' && m.label.includes('骨董堂')).length };
  })()`);
  say('不带 devmap: ' + JSON.stringify(plain) + (plain.camps === 0 ? '  ✓ 玩家看不到' : '  ✗ 仍然可见'));
} finally {
  await page.close();
  server.close();
}
console.log('done ->', out);
