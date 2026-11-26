// 情欲系统新增项（docs/arousal-handoff.md §8 第 2、4 步）：催情魔法、情趣道具、自然衰减、buff 图标。
// 全部虚拟时钟实测：比数字、比速度、比 DOM，不看 flag。
//   1. 催情魔法：+15/s，持续 5 秒
//   2. 跳蛋：关 +2/s，开 +6/s
//   3. 乳夹：+3/s，且移速 -5%
//   4. 离开刺激源 30 秒后自然衰减 -1/s
//   5. buff 栏里的圆形兴奋度图标会亮起、进度环跟着条走
// 输出：MV_AROUSAL_QA 或 .tmp/journey-arousal
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { build, serveGame } from '../../build.mjs';
import { launch, TMP } from '../cdp.mjs';

const root = fileURLToPath(new URL('../../', import.meta.url));
const output = path.resolve(process.env.MV_AROUSAL_QA || path.join(TMP, 'journey-arousal'));
await fs.mkdir(output, { recursive: true });
const bundle = await build({});
if (!bundle.ok) throw new Error(bundle.errors);
const { url, server } = await serveGame({ getBuild: async () => bundle });
const page = await launch({ width: 1280, height: 720 });
let failed = false;
try {
  const consoleErrors = [];
  page.on('Runtime.consoleAPICalled', (m) => {
    if (m.type !== 'error') return;
    const line = m.args.map((a) => a.value ?? a.description).join(' ').slice(0, 600);
    consoleErrors.push(line);
    console.error(line);
  });
  await page.send('Page.addScriptToEvaluateOnNewDocument', { source: await fs.readFile(path.join(root, 'tools/trailer/clock.js'), 'utf8') });
  await page.goto(url + '?autostart=1&mute=1&quality=high&pr=1&dynres=0&allspells=1&pos=2100,330');
  const deadline = Date.now() + 150000;
  while (!(await page.evaluate('window.__mvReady===true&&window.__rigClock.mode==="virtual"&&!!window.__game.player'))) {
    if (Date.now() > deadline) throw new Error('boot timed out');
    await new Promise((r) => setTimeout(r, 150));
  }
  const result = await page.evaluate(`(async()=>{
    const G=__game,P=G.player,T=__T,clock=__rigClock,V=G.THREE.Vector3;
    const draw=G.renderFrame.bind(G);G.renderFrame=()=>{};
    const tick=async(n=1)=>{for(let i=0;i<n;i++)await clock.step(50);};
    const sec=(s)=>tick(Math.round(s*20));
    const out={}, keys=new Set();
    const key=(k,b)=>{ if(b===keys.has(k)) return; T.key(k,b); if(b)keys.add(k); else keys.delete(k); };
    const off=()=>{ for(const k of [...keys]) key(k,false); };
    const here=()=>new V(P.pos.x,P.pos.y,P.pos.z);
    const r2=(n)=>+n.toFixed(2);
    const reset=()=>{ off(); P.clearArousal(); P._S.smokeT=0; P._S.castT=0; P.onBroom=false; P.setGear('egg',false); P.setGear('clamp',false); };

    // ---- 1. 催情魔法 +15/s × 5 s ------------------------------------------------------------------------------
    T.teleport(2100,330); await sec(0.3); reset();
    const a0=P.debuffs().arousal;
    P.arouseBySpell(5);
    await sec(1.0);
    const a1=P.debuffs().arousal;
    out.spell={ from:r2(a0), to:r2(a1), gain:r2(a1-a0) };
    out.spell.ok = out.spell.gain > 13 && out.spell.gain < 17;
    await sec(5.5);
    out.spellEnds = { ok: r2(P.debuffs().arousal) === r2(a1) || P.debuffs().arousal >= a1 };

    // ---- 2. 跳蛋：关 +2/s、开 +6/s -----------------------------------------------------------------------------
    reset();
    P.setGear('egg',true);
    const e0=P.debuffs().arousal;
    await sec(1.0);
    const e1=P.debuffs().arousal;
    P.setEggOn(true);
    const e2=P.debuffs().arousal;
    await sec(1.0);
    const e3=P.debuffs().arousal;
    out.egg={ offGain:r2(e1-e0), onGain:r2(e3-e2), on:e3>e1 };
    out.egg.ok = out.egg.offGain > 1.4 && out.egg.offGain < 2.6 && out.egg.onGain > 5.4 && out.egg.onGain < 6.6;

    // ---- 3. 乳夹：+3/s 且移速 -5%（兴奋时另有 ×0.9，两项相乘） -------------------------------------------------
    reset();
    const walk=async()=>{ off(); await sec(0.2); const a=here(); key('KeyW',true); await sec(0.5); key('KeyW',false); await sec(0.1); const b=here(); return Math.hypot(b.x-a.x,b.z-a.z); };
    const dBase=await walk();
    reset();
    P.setGear('clamp',true);
    await sec(0.3);
    const c0=P.debuffs().arousal;
    const dClamp=await walk();
    const c1=P.debuffs().arousal;
    out.clamp={ base:r2(dBase), clamped:r2(dClamp), ratio:r2(dClamp/dBase), gain:r2(c1-c0) };
    out.clamp.ok = dClamp < dBase * 0.9 && dClamp > dBase * 0.8 && (c1-c0) > 1.4 && (c1-c0) < 4.2;

    // ---- 4. 30 秒静置后 -1/s -----------------------------------------------------------------------------------
    reset();
    P.setGear('clamp',true); await sec(12); P.setGear('clamp',false);
    const r0=P.debuffs().arousal;
    await sec(25);                       // 还没到 30 秒：不动
    const r1=P.debuffs().arousal;
    await sec(12);                       // 越过 30 秒，开始掉
    const r2v=P.debuffs().arousal;
    out.decay={ after25:r2(r1), after37:r2(r2v), from:r2(r0) };
    out.decay.ok = Math.abs(r1-r0) < 0.6 && r2v < r1 - 3 && r2v > r1 - 14;

    // ---- 5. buff 图标 -------------------------------------------------------------------------------------------
    reset();
    P.setGear('clamp',true);
    await sec(1.5);
    const node=document.querySelector('.hud-vit .st.arous');
    out.hud={ found:!!node, on:!!node?.classList.contains('on'), ring:node?node.style.getPropertyValue('--p'):null };
    out.hud.ok = !!node && out.hud.on && Number(out.hud.ring) > 0;
    reset();

    // ---- 6. 首次被烟雾沾上、脱战后挂起「迷情烟雾的源头」 -------------------------------------------------------
    reset();
    G.state.quests = G.state.quests || {};
    delete G.state.quests.arousal_source;
    P._S.smokeSeen = false; P._S.smokeQuest = false;
    P.arouse();                       // 沾上烟雾
    await sec(0.5);                   // 烟头 0.15 s 就散了 → 相当于脱战
    const q = G.state.quests.arousal_source;
    out.quest = { active: !!q, state: q?.state || null, step: q?.step ?? null };
    out.quest.ok = !!q && q.state === 'active';

    // ---- 7. 存档字段：道具穿脱状态有默认值 --------------------------------------------------------------
    out.save = { gear: !!G.state.gear, egg: G.state.gear?.egg === false, clamp: G.state.gear?.clamp === false };
    out.save.ok = out.save.gear && out.save.egg && out.save.clamp;

    out.errors = [];
    return out;
  })()`);
  const ok = (label, cond, extra) => { if (!cond) failed = true; console.log((cond ? '  ok   ' : '  FAIL ') + label + (cond ? '' : ' ' + JSON.stringify(extra ?? ''))); };
  ok('催情魔法：+15/s', result.spell.ok, result.spell);
  ok('跳蛋：关 +2/s / 开 +6/s', result.egg.ok, result.egg);
  ok('乳夹：+3/s 且移速 -5%', result.clamp.ok, result.clamp);
  ok('静置 30 秒后 -1/s', result.decay.ok, result.decay);
  ok('buff 图标随条亮起', result.hud.ok, result.hud);
  ok('首次烟雾后挂起任务', result.quest.ok, result.quest);
  ok('存档有道具穿脱默认值', result.save.ok, result.save);
  console.log(JSON.stringify(result, null, 1));
  if (consoleErrors.length) { failed = true; console.error('console errors:', consoleErrors); }
  await fs.writeFile(path.join(output, 'result.json'), JSON.stringify(result, null, 1));
  console.log((failed ? 'FAIL' : 'PASS') + ' — ' + output);
} finally {
  await page.close();
  await server.close();
}
process.exit(failed ? 1 : 0);
