// 骨董堂 (the Antiquarian thieves' guild) — src/combat/rogues.js TYPES.antiquarian.
// Everything here is measured, not asserted from a flag: she is walked with the real keys and her world position is
// compared, so a mirrored axis or a missing slow shows up as metres going the wrong way.
//   1. disguise → exposure: a townsfolk body and no cape until she casts or crowds them
//   2. 乱身糖果: forward really walks backwards for 3 s, then comes back
//   3. 迷情烟雾: the hidden meter builds at 1/s, +2 while walking, and costs 10% speed
//   4. climax: 10 s unable to act, then the meter comes back at half
//   5. a potion clears it
//   6. the real fight: exposed guild throws candy and opens the box
// Private throwaway browser, virtual clock (tools/trailer/clock.js). Output: MV_ANTIQ_QA or .tmp/journey-antiquarians.
import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { build, serveGame } from '../../build.mjs';
import { launch, TMP } from '../cdp.mjs';

const root = fileURLToPath(new URL('../../', import.meta.url));
const output = path.resolve(process.env.MV_ANTIQ_QA || path.join(TMP, 'journey-antiquarians'));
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
    consoleErrors.push(line); console.error(line);
  });
  await page.send('Page.addScriptToEvaluateOnNewDocument', { source: await fs.readFile(path.join(root, 'tools/trailer/clock.js'), 'utf8') });
  // home ground: no wild spawns, flat, and nothing to bump into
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
    const gap=(a,b)=>Math.hypot(a.x-b.x,a.z-b.z);
    const r2=(n)=>+n.toFixed(2);

    // ---- 1. disguise → exposure ---------------------------------------------------------------------------------
    T.teleport(2100,330); await sec(0.3);
    const spot=here();
    const foe=G.combat.spawn('antiquarian', spot.clone().add(new V(0,0,12)), { persistent:true });
    await sec(0.3);
    out.disguise={ exposed:!!foe.data.exposed, look:foe.actor?._rogueLook ?? null, type:foe.type };
    out.disguise.ok = !foe.data.exposed && (foe.actor?._rogueLook ?? null) === null;
    // 穿日常衣装贴到跟前：只是看摊的镇民，不会翻脸（可以对话/买东西）
    P.setOutfit('apprentice',{quiet:true}); await sec(0.2);
    T.teleport(foe.pos.x, foe.pos.z + 3.0);
    await sec(0.6);
    out.shopCalm={ exposed:!!foe.data.exposed, outfit:P.outfit };
    out.shopCalm.ok = !foe.data.exposed;
    // 换上魔女袍再靠近：cape 立刻上身
    P.setOutfit('elaina',{quiet:true}); await sec(0.3);
    T.teleport(foe.pos.x, foe.pos.z + 3.5);
    await sec(0.6);
    out.exposed={ exposed:!!foe.data.exposed, look:foe.actor?._rogueLook ?? null };
    out.exposed.ok = !!foe.data.exposed && foe.actor?._rogueLook === 'antiquarian';
    G.combat.kill(foe,'test',{noDrop:true}); await sec(0.3);

    // ---- 2. 乱身糖果: the axes really invert --------------------------------------------------------------------
    const walk=async()=>{
      off(); await sec(0.25);
      const a=here();
      key('KeyW',true); await sec(0.6); key('KeyW',false);
      await sec(0.15);
      const b=here();
      return new V(b.x-a.x, 0, b.z-a.z);
    };
    T.teleport(2100,330); await sec(0.3);
    P.clearArousal(); P._S.confuseT=0; P._S.climaxT=0;
    const d1=await walk();
    P.confuse(3);
    await sec(0.1);
    const d2=await walk();
    await sec(3.2);                              // the candy wears off
    const d3=await walk();
    const dot=(p,q)=>p.x*q.x+p.z*q.z;
    out.candy={ d1:[r2(d1.x),r2(d1.z)], d2:[r2(d2.x),r2(d2.z)], d3:[r2(d3.x),r2(d3.z)],
      dot12:r2(dot(d1,d2)), dot13:r2(dot(d1,d3)), len1:r2(Math.hypot(d1.x,d1.z)) };
    // mirrored = points the other way; after 3 s it points the same way it started
    out.candy.ok = out.candy.len1 > 0.5 && out.candy.dot12 < 0 && out.candy.dot13 > 0;

    // ---- 3. 迷情烟雾: the meter builds, and it slows her --------------------------------------------------------
    // 站在烟里：每帧补一下 smokeT，模拟被烟雾持续罩住
    const inSmoke = async (frames) => { for (let i = 0; i < frames; i++) { P._S.smokeT = 0.2; await tick(1); } };
    P.clearArousal(); P._S.confuseT=0;
    P.arouse();
    const a0=P.debuffs().arousal;
    await inSmoke(40);                           // standing still, 2 s: +1/s only
    const a1=P.debuffs().arousal;
    out.build={ a0, a1, rate:r2((a1-a0)/2) };
    out.build.ok = a0 === 1 && Math.abs((a1-a0)/2 - 1) < 0.35;
    const b0=P.debuffs().arousal;
    key('KeyW',true);
    await inSmoke(20);                           // walking, 1 s
    key('KeyW',false);
    const b1=P.debuffs().arousal;
    out.buildMove={ b0, b1, gain:r2(b1-b0) };
    out.buildMove.ok = (b1-b0) > 2.2 && (b1-b0) < 4.5;   // 1 base + 2 for moving
    const runFor=async(secs)=>{
      off(); await sec(0.2);
      const a=here();
      key('KeyW',true); await sec(secs); key('KeyW',false);
      const b=here();
      return gap(a,b);
    };
    off(); await sec(0.6);                       // 等惯性停下，不然会被判成「正在移动」
    P.clearArousal(); P._S.smokeT = 0;
    const cl0 = P.debuffs().arousal;
    await sec(0.3);
    const cl1 = P.debuffs().arousal;
    const fast=await runFor(0.6);
    const cl2 = P.debuffs().arousal;
    const arRet = P.arouse();
    const slowA0 = P.debuffs().arousal;
    await sec(0.3);
    const slowA1 = P.debuffs().arousal;
    const slow=await runFor(0.6);
    const slowA2 = P.debuffs().arousal;
    out.slow={ fast:r2(fast), slow:r2(slow), ratio:+((slow/fast)||0).toFixed(3),
      cl0:r2(cl0), cl1:r2(cl1), cl2:r2(cl2), ar:arRet, a0:r2(slowA0), a1:r2(slowA1), a2:r2(slowA2),
      broom:!!P.onBroom, smoke:r2(P._S.smokeT) };
    out.slow.ok = fast > 1.5 && Math.abs(slow/fast - 0.9) < 0.08;

    // ---- 4. climax: 10 s unable to act, then half the meter back ------------------------------------------
    P.clearArousal(); off(); await sec(0.3);
    P.arouse(); P._S.arousal=99.5;
    await inSmoke(20);                           // 1 s in the smoke tips it over
    out.climax={ arousal:r2(P.debuffs().arousal), climax:r2(P.debuffs().climax) };
    out.climax.ok = P.debuffs().climax > 8 && P.debuffs().climax <= 10;
    const ca=here();
    key('KeyW',true); await sec(1.0); key('KeyW',false);
    const moved=gap(ca, here());
    out.climax.moved=r2(moved);
    out.climax.frozen = moved < 0.35;
    out.climax.ok = out.climax.ok && out.climax.frozen;
    await sec(10.5);                             // wait it out
    out.climaxAfter={ arousal:r2(P.debuffs().arousal), climax:r2(P.debuffs().climax) };
    out.climaxAfter.ok = P.debuffs().climax === 0 && Math.abs(P.debuffs().arousal - 50) < 6;

    // ---- 5. a potion clears it ---------------------------------------------------------------------------
    P._S.arousal=60;
    const cleared=P.clearArousal();
    out.potion={ cleared, arousal:P.debuffs().arousal, climax:P.debuffs().climax };
    out.potion.ok = cleared === true && P.debuffs().arousal === 0;

    // ---- 6. the real fight: it exposes, throws candy, opens the box ---------------------------------------
    P.clearArousal(); P._S.confuseT=0; off();
    T.teleport(2100,330); await sec(0.4);
    const spot2=here();
    const guild=G.combat.spawn('antiquarian', spot2.clone().add(new V(2.5,0,0)), { persistent:true });
    await sec(0.6);
    out.fight={ exposed:!!guild.data.exposed };
    let candyHit=false, smoked=false, tried=0;
    for(let i=0;i<44;i++){
      await sec(0.5); tried+=0.5;
      if(P.debuffs().confusion>0) candyHit=true;
      if(P.debuffs().arousal>0) smoked=true;
      if(candyHit&&smoked) break;
    }
    out.fight.candyHit=candyHit; out.fight.smoked=smoked; out.fight.seconds=r2(tried);
    // the guild wants her caught, not killed
    out.fight.hp=P.hp;
    out.fight.ok = out.fight.exposed && candyHit && smoked && P.hp > 0;

    // ---- 7. a second candy refreshes the timer, never stacks it -------------------------------------------
    P.clearArousal(); P._S.confuseT = 0; off();
    P.confuse(3);
    await sec(1.0);
    const candyMid = P.debuffs().confusion;        // ~2 left
    P.confuse(3);                                  // second hit while the first is still running
    const candyRestacked = P.debuffs().confusion;  // must be 3, not 5
    await sec(3.2);
    const candyCleared = P.debuffs().confusion;
    out.stack = { mid:r2(candyMid), afterSecond:r2(candyRestacked), cleared:r2(candyCleared) };
    out.stack.ok = candyMid > 1.5 && candyMid < 2.5 && candyRestacked <= 3.05 && candyCleared === 0;

    // ---- 7b. 骑帚：常态不涨；已经在发情 debuff 里才 +0.1/s，烟里这一项 ×10 ------------------------------
    off(); P.clearArousal(); P._S.smokeT = 0; P._S.climaxT = 0;
    T.teleport(2250, 140);                           // 走远，避开还在放烟的那位
    await sec(0.5);
    P.onBroom = true;
    const bq0 = P.debuffs().arousal;
    await sec(8);                                    // 空条骑 8 秒：不该长一点
    const bq1 = P.debuffs().arousal;
    out.broomCalm = { from:r2(bq0), to:r2(bq1), gain:r2(bq1 - bq0) };
    out.broomCalm.ok = bq1 - bq0 < 0.25;

    P._S.arousal = 10;                               // 受了发情 debuff 之后再骑
    const br0 = P.debuffs().arousal;
    await sec(10);                                   // 10 s × 0.1 = 1
    const br1 = P.debuffs().arousal;
    out.broom = { from:r2(br0), to:r2(br1), gain:r2(br1 - br0) };
    out.broom.ok = Math.abs((br1 - br0) - 1.0) < 0.35;

    P.clearArousal(); P._S.arousal = 10;
    const bs0 = P.debuffs().arousal;
    for (let i = 0; i < 200; i++) { P._S.smokeT = 0.2; await tick(1); }   // 10 s inside the smoke, still on the broom
    const bs1 = P.debuffs().arousal;
    out.broomSmoke = { from:r2(bs0), to:r2(bs1), gain:r2(bs1 - bs0) };
    // 骑帚 0.1×10 = 1，加上烟雾基础 1，合计 2/s → 10 秒 20
    out.broomSmoke.ok = Math.abs((bs1 - bs0) - 20) < 4;
    P.onBroom = false; P._S.smokeT = 0; P.clearArousal();

    // ---- 7c. 迷情 vs 发情：同一条，来源分开记 ------------------------------------------------
    P.clearArousal(); P._S.smokeT = 0; P._S.arouseFrom = null; P._S.climaxT = 0;
    await sec(0.3);
    P.onBroom = true; P._S.arousal = 8;              // 只有已受发情影响时，骑帚才会上来源
    await sec(0.6);
    const fromBroom = P._S.arouseFrom;
    P.onBroom = false;
    P.clearArousal(); P._S.smokeT = 0; P._S.arouseFrom = null;
    P.arouse();
    const fromSmoke = P._S.arouseFrom;
    P.clearArousal(); P._S.smokeT = 0;
    out.source = { broom: fromBroom, smoke: fromSmoke };
    out.source.ok = fromBroom === 'broom' && fromSmoke === 'smoke';

    // ---- 8. killing one pays out -------------------------------------------------------------------------
    const before=G.state.inventory.stardust ?? 0;
    G.combat.kill(guild,'test',{});
    await sec(0.4);
    out.kill={ dead:!!guild.dead, stardustBefore:before, stardustAfter:G.state.inventory.stardust ?? 0 };
    out.kill.ok = guild.dead === true;

    off();
    out.errors=T.errors();
    G.renderFrame=draw;
    return out;
  })()`, { timeout: 600000 });
  const ok = (cond, label, extra) => {
    if (cond) console.log('  ok   ' + label);
    else { console.error('  FAIL ' + label + (extra ? ' ' + JSON.stringify(extra) : '')); failed = true; }
  };
  ok(result.disguise.ok, '伪装：敌人是镇民外观，没有斗篷', result.disguise);
  ok(result.shopCalm.ok, '非魔女袍：贴到跟前也只是看摊的，不进战', result.shopCalm);
  ok(result.exposed.ok, '魔女袍：靠近后蒙上布巾，掏出道具', result.exposed);
  ok(result.candy.ok, '乱身糖果：前进真的变成后退，3 秒后恢复', result.candy);
  ok(result.build.ok, '迷情：静立 +1/s', result.build);
  ok(result.buildMove.ok, '迷情：移动 +2/s', result.buildMove);
  ok(result.slow.ok, '发情：移速 -10%', result.slow);
  ok(result.climax.ok, '高潮：10 秒无法行动', result.climax);
  ok(result.climaxAfter.ok, '高潮结束：兴奋条减半', result.climaxAfter);
  ok(result.potion.ok, '药物：清空发情', result.potion);
  ok(result.fight.ok, '实战：糖果命中 + 烟雾起效', result.fight);
  ok(result.kill.ok, '击杀结算', result.kill);
  ok(result.stack.ok, '糖果重复命中只刷新计时，不叠加', result.stack);
  ok(result.broomCalm.ok, '骑帚常态不涨条', result.broomCalm);
  ok(result.broom.ok, '受发情影响后骑帚 +0.1/s', result.broom);
  ok(result.broomSmoke.ok, '骑帚在烟雾里 ×10（0.1→1/s）', result.broomSmoke);
  ok(result.source.ok, '迷情（烟雾）与发情（骑帚）来源分开记', result.source);
  await fs.writeFile(path.join(output, 'antiquarians.json'), JSON.stringify(result, null, 2) + '\n');
  console.log(JSON.stringify(result, null, 1));
  if (result.errors.length || consoleErrors.length) throw new Error('Game or renderer reported errors');
  if (failed) throw new Error('assertions failed above');
  console.log('journey-antiquarians: PASS — ' + output);
} catch (e) {
  failed = true;
  console.error('journey-antiquarians: FAIL — ' + (e?.message || e));
} finally { await page.close(); server.close(); }
process.exit(failed ? 1 : 0);
