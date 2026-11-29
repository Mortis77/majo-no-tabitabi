// 验证设置里的「成人内容」开关：关掉后骨董堂的迷情烟雾与催情魔法完全不累积兴奋度。
//   node tools/acceptance/arousal-toggle.mjs
import path from 'node:path';
import fs from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { build, serveGame } from '../../build.mjs';
import { launch, TMP } from '../cdp.mjs';

const root = fileURLToPath(new URL('../../', import.meta.url));
const out = path.resolve(path.join(TMP, 'arousal-toggle'));
await fs.mkdir(out, { recursive: true });

const bundle = await build({});
const { url, server } = await serveGame({ getBuild: async () => bundle });
const page = await launch({ width: 900, height: 620 });
const say = (s) => console.log(s);

try {
  await page.goto(url + '?autostart=1&mute=1&quality=low&pr=1&dynres=0&foes=1&pos=-180,-260');
  const deadline = Date.now() + 180000;
  while (!(await page.evaluate('window.__mvReady===true&&!!window.__game.player&&window.__game.mode==="play"'))) {
    if (Date.now() > deadline) throw new Error('boot timed out');
    await new Promise((r) => setTimeout(r, 200));
  }

  const run = async (mature) => {
    return await page.evaluate(`(()=>{
      const G = window.__game, P = G.player;
      G.settings.mature = ${mature};
      P.clearArousal();
      // 催情魔法
      const bySpell = P.arouseBySpell(5);
      // 迷情烟雾
      const bySmoke = P.arouse();
      // 情趣道具
      const gearEgg = P.setGear('egg', true);
      const S = P._S;
      return { mature: G.settings.mature, bySpell, bySmoke, gearEgg, meter: +(S.arousal || 0).toFixed(2), spellT: +(S.spellArouseT || 0).toFixed(2), egg: !!S.itemEgg };
    })()`);
  };

  const on = await run(true);
  say('开关打开: ' + JSON.stringify(on));
  const off = await run(false);
  say('开关关闭: ' + JSON.stringify(off));

  // 关闭状态下等一会儿，确认阀门保持 0
  await page.evaluate(`(()=>{ const P = window.__game.player; P.clearArousal(); P._S.smokeT = 3; return true; })()`);
  await new Promise((r) => setTimeout(r, 1800));
  const held = await page.evaluate(`(()=>{ const S = window.__game.player._S; return { meter: +(S.arousal||0).toFixed(2), climax: +(S.climaxT||0).toFixed(2) }; })()`);
  say('关闭后静置 1.8s: ' + JSON.stringify(held));

  const pass = on.bySmoke === true && on.meter > 0 && on.gearEgg === true
    && off.bySmoke === false && off.bySpell === false && off.gearEgg === false && off.meter === 0
    && held.meter === 0;

  // 这台浏览器会保留设置：跑完必须把开关拨回去，否则后面所有验收都会拿到关闭状态
  await page.evaluate(`(()=>{
    const G = window.__game;
    G.settings.mature = true;
    G.save?.writeSettings?.();
    window.__game.player?.clearArousal();
    return true;
  })()`);

  say(pass ? 'PASS — 开关有效' : 'FAIL — 开关未拦住');
} finally {
  await page.close();
  server.close();
}
