// People of the road: bandit mages who fight like duelling witches, the 黑帚 raiders who chase brooms through the sky,
// and a pickpocket witch who grabs a purse and runs for it on her broom.
//   caster  拦路魔法使 — volleys of luminous bullets, an element signature (fire seals, ice lances, lightning calls, water
//                        bubbles, rock barrages, gusts), counter-casts that meet her spells mid-air, a shield against
//                        bombardment, sidesteps; after a big cast there is a short counter window (破绽).
//   raider  黑帚强盗   — the same duel kit on a broom: circles, strafes, swoops through her; wind / thunder or a broken
//                        stance knocks him off the broom, and on the ground he is just a slower bandit mage.
//   thief   扒手魔女   — sneaks up on a walker, lifts some stardust (or a dango) and flees on a broom. Every hit shakes
//                        some loot loose; bring her down and the purse comes back with interest.
import * as THREE from 'three';
import { G } from '../core/game.js';
import { t } from '../core/i18n.js';
import { clamp, TAU, angleDiff } from '../core/util.js';
import { addItem } from '../core/save.js';
import { createBroom } from '../player/broom.js';
import { moveToward, fleeFrom, distP, headPos } from './types.js';
import { after, flatDir, playerAlive, hurtPlayer, warnAt } from './attacks.js';
import { front } from './beasts.js';
import { dressRogue } from './bodies.js';
import { volley, lightning, rockBarrage, starRain, seal, counterCast, incomingAt, bolt, EL_COL, ANSWER } from './patterns.js';

const _v = new THREE.Vector3(), _w = new THREE.Vector3(), _d = new THREE.Vector3(), _o = new THREE.Vector3();
const LOOKS = {
  caster: { cloak: 0x6e4f86, hat: 0x46345a, band: 0xd0703a, scarf: 0x8a7458 },
  raider: { cloak: 0x33303e, hat: 0x26232e, band: 0xb83a3a, scarf: 0x5a2a2e, feather: 0x15151c },
  thief: { cloak: 0x6a9a4a, hat: null, scarf: 0xd8c27a },
  // 骨董堂: the guild's own garb, taken from ep 11 — a violet wide-brim witch hat and cape over pale inner clothes,
  // with a thick off-white cloth wrapped over the mouth and nose so only the eyes show. Still no wand: they are
  // anti-mages and fight with props. The sample box on the hip and the 香盒 in the off hand are what they fight with.
  antiquarian: { cloak: 0x6a5a9e, hat: 0x554688, band: 0x9a8ac8, trim: 0x9a8ac8, mask: 0xf2efe8, pouch: 0x6b5440, box: 0x8a6a3a, wand: false },
};
const MAGE_ELS = ['fire', 'ice', 'thunder', 'water', 'wind', 'earth'];

// ---- body & mount ------------------------------------------------------------------------------------------------------
function dress(e, look) {
  const a = e.actor;
  if (!a) return;
  if (a._rogueLook !== look) {
    a._rogueLook = look;
    a._rogueParts = dressRogue(a, LOOKS[look]);
    a.setTint({ color: look === 'thief' ? 0xd8dcc8 : 0xb8b0c4 });
    if (look === 'antiquarian') a.setTint({ color: 0xe0dce8 });   // 骨董堂的偏冷紫调（新增）
  }
}
function broomOf(e) {
  const a = e.actor;
  if (!a) return null;
  if (!a._rogueBroom) a._rogueBroom = createBroom({}, { tilt: a.group, rig: a }).holder;
  return a._rogueBroom;
}
function mount(e, on) {
  const a = e.actor, b = broomOf(e);
  e.data.mounted = on;
  e.fly = on;
  if (b) { b.visible = on; b.scale.setScalar(1); }
  if (a) {
    a.travellerSeat = on ? b : null;
    a.stop?.('upper', 0.1);
    a.play(on ? 'sit_broom' : 'idle', { fade: 0.2 });
  }
}
function castCtx(e) {
  if (!e.data.ctx) e.data.ctx = { owner: e, team: 'enemy', alive: () => !e.dead && !e.data.down, dmgK: 1, hand: (out) => hand(e, out) };
  e.data.ctx.dmgK = (e.atkMul || 1) * (e.camp ? 0.75 : 1);
  return e.data.ctx;
}
function hand(e, out) { return out.set(e.pos.x + Math.sin(e.yaw) * 0.45 + Math.cos(e.yaw) * 0.25, e.pos.y + (e.data.mounted ? 1.45 : 1.3), e.pos.z + Math.cos(e.yaw) * 0.45 - Math.sin(e.yaw) * 0.25); }
function gesture(e, name) { e.actor?.play(name, { layer: 'upper', restart: true }); }
function tellAt(e, el, dur, big = false) {
  hand(e, _o);
  G.fx?.burst('charge_done', _o, { color: EL_COL[el] ?? 0xffe9b0, scale: big ? 1.2 : 0.7 });
  // a rune circle stands up in front of the wand, facing her; it flares when the spell leaves
  const P = G.player;
  if (P) { _d.set(P.pos.x - _o.x, P.pos.y + 1 - _o.y, P.pos.z - _o.z).normalize(); G.fx?.circle?.(_w.copy(_o).addScaledVector(_d, 0.35), { normal: _d, radius: big ? 1.15 : 0.62, color: EL_COL[el] ?? 0xffe9b0, dur, out: 'flare', draw: Math.min(0.3, dur * 0.4) }); }
  if (!e.data.mounted) G.fx?.sigil?.(e.pos, { color: EL_COL[el] ?? 0xffe9b0, radius: big ? 2.2 : 1.3, dur, intensity: big ? 1.8 : 1.2 });
  G.audio?.sfx('charge', { pos: e.pos, vol: big ? 0.8 : 0.5 });
}
/** after a committed cast: a short window where hits land ×1.5 (combat.damage reads exposedT) */
function opening(e, sec) { e.exposedT = Math.max(e.exposedT || 0, sec); }

// ---- defence: counter-cast, shield, sidestep ----------------------------------------------------------------------------
function defend(e, dt, cfg) {
  const D = e.data;
  D.ccd -= dt; D.gcd -= dt; D.dcd -= dt;
  if (D.guard) { D.guardT -= dt; if (D.guardT <= 0 || e.stunT > 0) { try { D.guard.stop?.(); } catch (er) { /* */ } D.guard = null; e.actor?.stop('upper', 0.15); opening(e, 1.0); } return !!D.guard; }
  e.centerOut(_v);
  const inc = incomingAt(_v, 14, 0.82);
  // bombardment: three or more of her bolts in the air at once -> shield up
  let volleyIn = 0;
  const list = G.spells?.projectiles || [];
  for (let i = 0; i < list.length && volleyIn < 3; i++) { const p = list[i]; if (p.alive && p.team === 'player' && p.pos.distanceToSquared(_v) < 196) volleyIn++; }
  if (!inc && volleyIn < 3) return false;
  const r = Math.random();
  if (inc && D.ccd <= 0 && ANSWER[inc.el] && r < cfg.counter) {
    D.ccd = cfg.ccd ?? 3.2;
    gesture(e, 'cast_throw');
    counterCast(castCtx(e), inc, { el: ANSWER[inc.el], power: 1.2 });
    return true;
  }
  if (D.gcd <= 0 && (volleyIn >= 3 || r < cfg.counter + cfg.guard)) {
    D.gcd = 3.4;
    e.dir.set(Math.sin(e.yaw), 0, Math.cos(e.yaw));
    try { D.guard = G.spells?.cast('guard', 'small', { caster: e, team: 'enemy', dir: e.dir }) || null; } catch (er) { D.guard = null; }
    D.guardT = volleyIn >= 3 ? 1.5 : 1.0;
    e.actor?.play('guard', { layer: 'upper' });
    return true;
  }
  if (!D.mounted && D.dcd <= 0 && inc && r < cfg.counter + cfg.guard + cfg.dodge) {
    D.dcd = 2.4;
    flatDir(G.player.pos, e.pos, _d);
    const s = Math.random() < 0.5 ? 1 : -1;
    e.vel.x += -_d.z * s * 11; e.vel.z += _d.x * s * 11;
    e.iframes = 0.35;
    e.actor?.play('dodge', { once: true });
    G.fx?.burst('dash', e.pos, { dir: _w.set(-_d.z * s, 0, _d.x * s) });
    G.audio?.sfx('dodge', { pos: e.pos });
    return true;
  }
  return false;
}

// ---- the move book ------------------------------------------------------------------------------------------------------
/** Pick and start one move for a mage of element el. Returns true when a move started. */
function castMove(e, el, d) {
  const P = G.player, D = e.data;
  const c = castCtx(e);
  const big = D.bigCd <= 0 && d < 22;
  const mounted = D.mounted;
  // signature moves (the "big" casts) come round every ~7 s; between them, volleys
  if (big) {
    D.bigCd = 6.5 + Math.random() * 2.5;
    let windup = 0.95, fire;
    const target = P.pos.clone();
    const air = P.onBroom && P.pos.y - G.world.groundAt(P.pos.x, P.pos.z, P.pos.y + 1) > 3;
    if (mounted && !P.onBroom) { fire = () => starRain(c, P.pos.clone(), { n: 7, radius: 5, el, damage: 9, delay: 0.85 }); }
    else if (mounted || (air && (el === 'thunder' || el === 'fire'))) fire = () => volley(c, P, { n: 7, fan: 0.6, gap: 0.05, el, speed: 24, radius: 0.6, damage: 7, turn: 0.5 });
    else if (el === 'thunder') fire = () => {
      const pts = [P.pos.clone(), P.pos.clone().addScaledVector(_d.set(P.vel.x, 0, P.vel.z), 0.8), P.pos.clone().add(_w.set((Math.random() - 0.5) * 7, 0, (Math.random() - 0.5) * 7))];
      lightning(c, pts, { delay: 0.9, radius: 2.3, damage: 13 });
    };
    else if (el === 'earth') fire = () => rockBarrage(c, P, { n: 5, rise: 0.7, speed: 22, damage: 11 });
    else if (el === 'fire') fire = () => { seal(c, target, { el: 'fire', radius: 1.9, delay: 1.4, damage: 14, answer: ['water', 'ice'] }); volley(c, P, { n: 3, fan: 0.3, el: 'fire', speed: 17, damage: 9, delay: 0.5 }); };
    else if (el === 'ice') fire = () => volley(c, P, { n: 5, fan: 0.12, gap: 0.13, el: 'ice', shape: 'lance', speed: 30, size: 0.5, damage: 8, turn: 0.15, sweep: true });
    else if (el === 'water') fire = () => volley(c, P, { n: 4, fan: 1.1, gap: 0.12, el: 'water', speed: 9, size: 0.55, damage: 9, turn: 1.4, life: 4.5, splash: 1.2 });
    else if (el === 'wind') fire = () => {
      // a gust she has to brace for (guard holds her ground), then bullets riding it
      hand(e, _o); flatDir(e.pos, P.pos, _d);
      G.elements?.apply('wind', _o, 14, 1.0, { team: 'enemy', source: e, dir: _d.clone(), halfAngle: 0.45, damage: 6, noGround: true });
      G.fx?.burst('hit_wind', _o, { scale: 1.6, dir: _d });
      G.audio?.sfx('gust', { pos: _o });
      volley(c, P, { n: 4, fan: 0.4, el: 'wind', speed: 20, damage: 7, delay: 0.25 });
    };
    else fire = () => volley(c, P, { n: 6, fan: 0.7, el, speed: 16, damage: 8 });
    e.attack('big', windup, 0.9, (en) => { gesture(en, 'cast_raise'); fire(); opening(en, 1.2); }, {
      tell: (en) => { gesture(en, 'cast_channel'); tellAt(en, el, windup, true); if (el !== 'thunder' && !mounted) warnAt(target, 1.6, windup, EL_COL[el]); },
      during: (en) => en.face(P.pos.x, P.pos.z, 0.016, 10),
    });
    return true;
  }
  // a volley of magic bullets in her own colour
  const n = mounted ? 4 : 5;
  e.attack('volley', 0.55, 0.45, (en) => {
    gesture(en, 'cast_throw');
    volley(c, P, { n, fan: mounted ? 0.22 : 0.5, gap: 0.075, el: el === 'earth' ? 'sun' : el, color: EL_COL[el], speed: mounted ? 24 : 18, size: 0.3, radius: mounted ? 0.6 : undefined, damage: 7, turn: 0.4 });
  }, { tell: (en) => { gesture(en, 'cast_raise'); tellAt(en, el, 0.55); }, during: (en) => en.face(P.pos.x, P.pos.z, 0.016, 10) });
  return true;
}

// ---- ground mage brain --------------------------------------------------------------------------------------------------
const MAGE_CFG = { counter: 0.45, guard: 0.3, dodge: 0.25, range: [8, 14] };
function mageThink(e, dt) {
  const D = e.data;
  e.dir.set(Math.sin(e.yaw), 0, Math.cos(e.yaw));
  if (D.aura) D.aura.pos.copy(e.pos);
  const s = front(e, dt);
  if (s !== 'fight') { if (s === 'idle') locomote(e); return; }
  const P = G.player, d = distP(e);
  const hdt = dt * (e.haste || 1);
  D.cd -= hdt; D.bigCd -= hdt;
  if (defend(e, dt, e.def.cfg || MAGE_CFG)) { e.face(P.pos.x, P.pos.z, dt, 10); e.move.set(0, 0, 0); return; }
  if (D.cd <= 0 && d < 26) { D.cd = 1.6 + Math.random() * 1.2; castMove(e, D.el, d); return; }
  footwork(e, dt, d, (e.def.cfg || MAGE_CFG).range);
  locomote(e);
}
function footwork(e, dt, dist, range) {
  const P = G.player, D = e.data;
  const [rmin, rmax] = range;
  if ((D.sideT -= dt) <= 0) { D.sideT = 1.8 + Math.random() * 2; D.side = Math.random() < 0.5 ? 1 : -1; }
  const dx = e.pos.x - P.pos.x, dz = e.pos.z - P.pos.z, dd = Math.max(0.01, Math.hypot(dx, dz));
  const rx = dx / dd, rz = dz / dd;
  const pull = dist > rmax ? -1 : dist < rmin ? 1 : 0;
  const sp = (e.def.speed ?? 3.6) * e.speedMul * e.slow;
  e.move.set((-rz * D.side + rx * pull) * sp * 0.75, 0, (rx * D.side + rz * pull) * sp * 0.75);
  e.face(P.pos.x, P.pos.z, dt, 9);
}
function locomote(e) {
  const a = e.actor;
  if (!a || e.data.mounted) return;
  const mv = Math.hypot(e.move.x, e.move.z);
  const rel = mv > 0.4 ? angleDiff(e.yaw, Math.atan2(e.move.x, e.move.z)) : 0;
  const back = Math.abs(rel) > 1.95;
  a.legYaw = back ? clamp(angleDiff(Math.PI, rel), -0.95, 0.95) : clamp(rel, -1.05, 1.05);
  if (!a.busy || a.current === 'move') a.move(mv, { back });
}

// ---- raider brain -------------------------------------------------------------------------------------------------------
const RAIDER_CFG = { counter: 0.35, guard: 0.25, dodge: 0, range: [9, 14], ccd: 4 };
function raiderThink(e, dt) {
  const D = e.data, P = G.player;
  e.dir.set(Math.sin(e.yaw), 0, Math.cos(e.yaw));
  if (D.down) {
    // knocked off: lie there until the stun wears off, then fight on foot; remount after a while
    if (!e.grounded || e.stunT > 0) { e.move.set(0, 0, 0); return; }
    if (D.down === 1) { D.down = 2; e.actor?.play('land_hard', { once: true }); D.remountT = 8 + Math.random() * 3; }
    D.remountT -= dt;
    if (D.remountT <= 0 && !e.atk) {
      D.down = 0;
      G.fx?.burst('summon', e.centerOut(_v), { color: 0xffd27a, scale: 0.8 });
      G.audio?.sfx('broom_summon', { pos: e.pos, vol: 0.7 });
      mount(e, true);
      e.vel.y = 6;
      return;
    }
    mageThink(e, dt);
    return;
  }
  const s = front(e, dt);
  if (D.leaving) return;
  if (s !== 'fight') {
    const gy = G.world.groundAt(e.pos.x, e.pos.z, e.pos.y + 2);
    D.dy = clamp(gy + 7 - gy - e.hover, -e.hover + 1, 40);
    return;
  }
  const d = distP(e);
  const hdt = dt * (e.haste || 1);
  D.cd -= hdt; D.bigCd -= hdt; D.swoopCd -= hdt;
  // altitude: a rider is met at her own height, a walker is circled from above
  const gy = G.world.groundAt(e.pos.x, e.pos.z, e.pos.y + 2);
  const wantY = P.onBroom ? P.pos.y + 1.5 + Math.sin(G.time.t * 0.9 + e.id) * 2 : G.world.groundAt(P.pos.x, P.pos.z, P.pos.y + 2) + 7;
  if (D.swoop > 0) {
    D.swoop -= dt;
    e.move.copy(D.swoopV);
    D.dy = clamp(D.swoopY - gy - e.hover, -e.hover + 0.6, 60);
    _v.set(P.pos.x, P.pos.y + 1, P.pos.z);
    if (!D.hit && e.centerOut(_w).distanceTo(_v) < 2.4) { D.hit = true; hurtPlayer(e, 10, { knock: 6, element: 'wind' }); G.fx?.burst('hit_wind', _v, { scale: 1 }); }
    if (D.swoop <= 0) D.cd = Math.max(D.cd, 0.8);
    e.face(e.pos.x + D.swoopV.x, e.pos.z + D.swoopV.z, dt, 10);
    return;
  }
  D.dy = clamp(wantY - gy - e.hover, -e.hover + 1, 80);
  if (defend(e, dt, RAIDER_CFG)) { orbit(e, dt, 0.4); return; }
  if (D.swoopCd <= 0 && d < 22 && d > 6) {
    D.swoopCd = 6 + Math.random() * 3;
    const target = new THREE.Vector3();
    e.attack('swoop', 0.65, 0.1, (en) => {
      target.set(P.pos.x + P.vel.x * 0.3, P.pos.y + 0.6, P.pos.z + P.vel.z * 0.3);
      _d.subVectors(target, en.pos); _d.y = 0;
      const len = Math.max(0.1, _d.length());
      en.data.swoopV = new THREE.Vector3(_d.x / len * 21, 0, _d.z / len * 21);
      en.data.swoopY = target.y - 0.8;
      en.data.swoop = (len + 8) / 21;
      en.data.hit = false;
      G.audio?.sfx('broom_boost', { pos: en.pos });
      G.fx?.burst('dash', en.pos, { color: 0x8a2a2a, scale: 0.9 });
    }, { tell: (en) => { G.fx?.burst('charge_done', en.centerOut(_v), { color: 0xff6a4a, scale: 0.8 }); G.audio?.sfx('whoosh', { pos: en.pos, pitch: 0.8 }); gesture(en, 'cast_raise'); },
      during: (en) => en.face(P.pos.x, P.pos.z, 0.016, 10) });
    return;
  }
  if (D.cd <= 0 && d < 28) { D.cd = 2.0 + Math.random() * 1.2; castMove(e, D.el, d); return; }
  orbit(e, dt, 1);
}
function orbit(e, dt, k) {
  const P = G.player, D = e.data;
  if (P.onBroom && P.speed > 6) {
    // a broom chase: fly alongside her, a little ahead and above, trading spells; a boosting broom (28) leaves him behind
    if ((D.sideT -= dt) <= 0) { D.sideT = 4 + Math.random() * 4; D.side = Math.random() < 0.5 ? 1 : -1; }
    const hx = Math.sin(P.yaw), hz = Math.cos(P.yaw);
    const tx = P.pos.x + P.vel.x * 0.5 + hz * 10 * D.side, tz = P.pos.z + P.vel.z * 0.5 - hx * 10 * D.side;
    const dx = tx - e.pos.x, dz = tz - e.pos.z, dd = Math.hypot(dx, dz);
    const sp = Math.min(22, 8 + dd * 1.6) * e.speedMul * k;
    if (dd > 0.3) e.move.set(dx / dd * sp, 0, dz / dd * sp); else e.move.set(P.vel.x, 0, P.vel.z);
    e.face(P.pos.x, P.pos.z, dt, 8);
    return;
  }
  const dx = e.pos.x - P.pos.x, dz = e.pos.z - P.pos.z, dd = Math.max(0.01, Math.hypot(dx, dz));
  const rx = dx / dd, rz = dz / dd, R = 14;
  if ((D.sideT -= dt) <= 0) { D.sideT = 3 + Math.random() * 3; D.side = Math.random() < 0.5 ? 1 : -1; }
  const pull = clamp((dd - R) * 0.25, -1, 1);
  // she flies at 16: on her broom a raider keeps pace by cutting the corner toward where she is heading
  const lead = P.onBroom ? 0.8 : 0;
  const sp = (P.onBroom ? 13.5 : 10) * e.speedMul * k;
  e.move.set((-rz * D.side - rx * pull) * sp + P.vel.x * lead * 0.5, 0, (rx * D.side - rz * pull) * sp + P.vel.z * lead * 0.5);
  e.face(P.pos.x, P.pos.z, dt, 8);
}
function knockOff(e) {
  const D = e.data;
  if (!D.mounted || D.down) return;
  mount(e, false);
  D.down = 1;
  e.stun(2.2);
  opening(e, 3.5);
  e.vel.y = 2;
  e.actor?.play('fall', { fade: 0.1 });
  e.centerOut(_v);
  G.fx?.burst('hit_wind', _v, { scale: 1.3 });
  G.fx?.text?.(_v.setY(e.pos.y + 2.2), t('combat.knocked'), { kind: 'word', target: e, color: 0xffe7a4, size: 1.05, dur: 1.4 });
  G.fx?.starburst?.(e.centerOut(_v), { color: 0xffe7a4, radius: 1.8 });
  G.audio?.sfx('broom_dismiss', { pos: e.pos });
  G.events.emit('enemy:knocked', { enemy: e });
}

// ---- thief brain ---------------------------------------------------------------------------------------------------------
function thiefThink(e, dt) {
  const D = e.data, P = G.player;
  e.dir.set(Math.sin(e.yaw), 0, Math.cos(e.yaw));
  if (!playerAlive() || G.mode !== 'play') { e.move.set(0, 0, 0); return; }
  if (G.combat?.calm) { G.combat.despawn(e); return; }
  const d = distP(e);
  if (D.state === 'sneak') {
    // creep up from behind; if she turns and spots her close, or hits her, run
    // quick feet: faster than her walk (5.5), slower than her sprint (8.5) — a heroine who hears her can outrun her
    moveToward(e, P.pos.x, P.pos.z, 6.6, dt, 1.0);
    if (e.actor && !e.actor.busy) e.actor.move(6.6);
    if (G.time.t - e.lastHitT < 0.3) { flee(e, false); return; }
    if (d < 1.6 && !P.onBroom) { grab(e); return; }
    if (P.onBroom || (D.sneakT -= dt) <= 0) { G.combat?.despawn(e); return; }
    return;
  }
  if (D.state === 'grabbed') { e.move.set(0, 0, 0); return; }
  if (D.state === 'down') {
    e.move.set(0, 0, 0);
    if (e.grounded && e.stunT <= 0) { D.state = 'flee'; mount(e, true); e.vel.y = 5; }
    return;
  }
  // flee: up and away on the broom, weaving, slower than a boosting broom but faster than a cruising one
  D.fleeT += dt;
  const gy = G.world.groundAt(e.pos.x, e.pos.z, e.pos.y + 2);
  D.dy = clamp(gy + 9 + Math.sin(D.fleeT * 1.3) * 2 - gy - e.hover, -e.hover + 1, 40);
  flatDir(P.pos, e.pos, _d);
  const wv = Math.sin(D.fleeT * 1.7) * 0.6;
  const dx = _d.x * Math.cos(wv) - _d.z * Math.sin(wv), dz = _d.x * Math.sin(wv) + _d.z * Math.cos(wv);
  const sp = 17.5 * e.speedMul;
  e.move.set(dx * sp, 0, dz * sp);
  e.face(e.pos.x + dx, e.pos.z + dz, dt, 6);
  D.pelletT -= dt;
  if (D.pelletT <= 0 && d < 30) {
    D.pelletT = 2.6 + Math.random();
    // a puff of glitter thrown back over her shoulder: it dazzles more than it hurts
    hand(e, _o); _d.subVectors(_v.set(P.pos.x, P.pos.y + 1, P.pos.z), _o).normalize();
    bolt(castCtx(e), _o.clone(), _d.clone(), { el: 'wind', color: 0xc8f0a0, speed: 14, size: 0.35, damage: 3, turn: 0.6, target: P, life: 2.5 });
  }
  if (D.fleeT > 45 || d > 150) {
    if (D.loot > 0) G.ui?.toast?.(t('combat.thief.escaped', { n: D.loot }), { dur: 3.5 });
    G.fx?.burst('summon', e.centerOut(_v), { color: 0xc8f0a0, scale: 1 });
    G.combat?.despawn(e);
  }
}
function grab(e) {
  const D = e.data;
  const inv = G.state?.inventory || {};
  const dust = inv.stardust || 0;
  let n = 0;
  if (dust >= 10) { n = Math.min(45, Math.max(6, Math.floor(dust * 0.22))); addItem(G, 'stardust', -n); D.loot = n; G.ui?.toast?.(t('combat.thief.stole', { n }), { dur: 3 }); }
  else if ((inv.dango || 0) > 0) { addItem(G, 'dango', -1); D.dango = 1; G.ui?.toast?.(t('combat.thief.stoleDango'), { dur: 3 }); }
  e.actor?.play('pickup', { once: true });
  G.audio?.sfx('coin', { pos: e.pos });
  G.fx?.burst('pickup', e.centerOut(_v), { color: 0xffd76a });
  after(0.6, () => { if (!e.dead) flee(e, true); }, e);
  D.state = 'grabbed';
}
function flee(e, told) {
  const D = e.data;
  D.state = 'flee'; D.fleeT = 0; D.pelletT = 2;
  e.aggro = true;
  mount(e, true);
  e.vel.y = 6;
  if (told || D.loot || D.dango) G.ui?.toast?.(t('combat.thief.fled'), { dur: 3 });
  G.events.emit('enemy:thief', { enemy: e, state: 'flee' });
}
function thiefHit(e, amount, info) {
  const D = e.data;
  if (D.state === 'sneak') return;
  if (D.loot > 0 && !info.dot) {
    const n = Math.max(1, Math.ceil(D.loot * 0.3));
    D.loot -= n;
    addItem(G, 'stardust', n);
    G.fx?.text?.(_v.set(e.pos.x, e.pos.y + 2.3, e.pos.z), t('combat.thief.dropped', { n }), { kind: 'word', target: e, color: 0xffd76a, size: 0.85 });
    G.audio?.sfx('coin', { pos: e.pos });
  }
  if (D.mounted && (info.element === 'wind' || info.element === 'thunder' || e.hp < e.maxHp * 0.45)) {
    mount(e, false);
    D.state = 'down';
    e.stun(2.5);
    e.vel.y = 1;
    G.fx?.text?.(_v.set(e.pos.x, e.pos.y + 2.2, e.pos.z), t('combat.knocked'), { kind: 'word', target: e, color: 0xffe7a4, size: 1.0 });
  }
}

// ---- 骨董堂 brain --------------------------------------------------------------------------------------------------------
// Two lives. Disguised they are just townsfolk minding a stall — no cape, no hat, no wand, nothing to tell them apart — and
// all they do is shuffle around their patch. Cast a spell near one, or crowd one, and a cloth goes over the mouth: from
// then on they close in, toss 乱身糖果 at her feet and crack open the 迷情烟雾 box. That is the guild's whole fighting
// style, and it is the faithful one: 骨董堂 hate mages, so they fight as people with props, never as witches.
const ANTIQ_CLOSE = 6;      // she can stand this close before they stop pretending
const ANTIQ_WITCH = 1.7;    // …and they watch a witch's garb from much further off
const CANDY_R = 1.4;        // 乱身糖果 bursts this wide where it lands
const SMOKE_R = 5;          // 迷情烟雾: anyone inside this radius starts to feel it
const SMOKE_T = 8;          // one puff hangs in the air this long
const CHARM_R = 3.2;        // 催情魔法 sigil radius
const CHARM_T = 5;          // and the meter it leaves behind runs this long

/** A witch is spotted from further off — the guild picks witches out of the crowd for a living. */
function exposeRange(e) {
  const P = G.player;
  const witch = P && P.outfit === 'elaina';
  return ANTIQ_CLOSE * (witch ? ANTIQ_WITCH : 1) * (e.sightMul ?? 1);
}

/** 只有穿魔女袍（outfit 'elaina'）才会被认出来；日常衣、泳装都只是路人，可以照常搭话买东西。 */
function wearingWitchRobe(P) { return !!P && P.outfit === 'elaina'; }

/** 骨董堂的四个"露脸"成员：完整模型（混元 3D 生成），自带行头，不再叠程序化蒙面。 */
const ANTQ_FULL = ['antq_a', 'antq_b', 'antq_c', 'antq_d'];

function expose(e, quiet) {
  const D = e.data;
  if (D.exposed) return;
  D.exposed = true;
  // only the mask and the props: no cape, no hat, no wand.
  // 四个完整模型本身穿的就是骨董堂行头，翻脸时不需要再挂蒙面
  if (!ANTQ_FULL.includes(e.type)) dress(e, 'antiquarian');
  gesture(e, 'cast_raise');
  G.fx?.burst('charge_done', e.centerOut(_v), { color: 0xc9a227, scale: 0.9 });
  G.fx?.ring(_w.copy(e.pos), { color: 0xc9a227, radius: 1.3, dur: 0.7, intensity: 1.5, thickness: 0.08 });
  G.fx?.burst('dust_ring', _w.copy(e.pos).setY(e.pos.y + 0.1), { color: 0x8a7458, scale: 1.1 });
  G.audio?.sfx('charge', { pos: e.pos, vol: 0.6 });
  if (!quiet) G.ui?.toast?.(t('combat.antiquarian.exposed'), { dur: 2.8 });
}

function throwCandy(e) {
  const P = G.player, D = e.data;
  D.candyCd = 7 + Math.random() * 3;
  const at = P.pos.clone();
  at.y = G.world.groundAt(at.x, at.z, at.y + 1) + 0.06;
  gesture(e, 'cast_throw');
  hand(e, _o);
  G.fx?.burst('glint_burst', _o, { color: 0xffd166, scale: 0.6 });
  warnAt(at, CANDY_R, 0.5, 0xffd166);
  G.audio?.sfx('charge', { pos: e.pos, vol: 0.45 });
  after(0.5, () => {
    if (e.dead || !playerAlive()) return;
    G.fx?.burst('hit_sun', _w.copy(at).setY(at.y + 0.5), { color: 0xffd166, scale: 0.9 });
    // the candy leaves a sticky ring on the ground and a few grains hanging in the air
    G.fx?.ring(at, { color: 0xffd166, radius: CANDY_R, dur: 0.55, intensity: 1.5, thickness: 0.06 });
    G.fx?.burst('sparkle_hang', _w.copy(at).setY(at.y + 0.3), { color: 0xffe9a8, scale: 0.7 });
    const gp = G.player.pos;
    if (Math.hypot(gp.x - at.x, gp.z - at.z) > CANDY_R) return;
    // 乱身糖果: for three seconds every direction she picks walks her the other way
    if (G.player.confuse?.(3)) {
      G.ui?.toast?.(t('combat.antiquarian.confused'), { dur: 2.4 });
      G.audio?.sfx('pickup', { pos: at });
    }
    hurtPlayer(e, 3, { element: 'sun', from: at });
  }, e);
}

function puffSmoke(e) {
  const P = G.player, D = e.data;
  D.smokeCd = 13 + Math.random() * 4;
  const at = P.pos.clone();
  at.y = G.world.groundAt(at.x, at.z, at.y + 1) + 1;
  gesture(e, 'cast_raise');
  hand(e, _o);
  // the lid comes off: a spark at the box, a flat ring out of it, then petals of sweet smoke spreading
  G.fx?.burst('charge_done', _o, { color: 0xffc0dd, scale: 0.7 });
  G.fx?.ring(at, { color: 0xffc0dd, radius: 0.7, dur: 0.6, intensity: 2.0, thickness: 0.05 });
  G.fx?.burst('petals', at, { color: 0xffc0dd, scale: 1.8 });
  const em = G.fx?.emitter?.('smoke', { pos: at, color: 0xffb8d8, color2: 0xffe6f2, scale: 2.8, count: 20 });
  if (em) after(SMOKE_T, () => { try { em.remove?.(); } catch (er) { /* */ } }, e);
  G.fx?.burst('purify', at, { color: 0xffb8d8, scale: 1.5 });
  G.audio?.sfx('gust', { pos: at, vol: 0.7 });
  D.smoke = { x: at.x, y: at.y, z: at.z, t: SMOKE_T };
  G.ui?.toast?.(t('combat.antiquarian.smoke'), { dur: 2.6 });
}

/** 催情魔法: the guild's own charm — a pink sigil under her feet, then +15/s for 5 s on whoever stands in it. */
function castCharm(e) {
  const P = G.player, D = e.data;
  D.charmCd = 10 + Math.random() * 4;
  const at = P.pos.clone();
  at.y = G.world.groundAt(at.x, at.z, at.y + 1) + 0.06;
  gesture(e, 'cast_raise');
  hand(e, _o);
  G.fx?.burst('charge_done', _o, { color: 0xff8ac4, scale: 0.8 });
  warnAt(at, CHARM_R, 0.8, 0xff8ac4);
  G.fx?.sigil?.(at, { color: 0xff8ac4, radius: CHARM_R, dur: 0.8, intensity: 1.6 });
  G.audio?.sfx('charge', { pos: e.pos, vol: 0.5 });
  after(0.8, () => {
    if (e.dead || !playerAlive()) return;
    const gp = G.player.pos;
    if (Math.hypot(gp.x - at.x, gp.z - at.z) > CHARM_R) return;
    if (G.player.arouseBySpell?.(CHARM_T)) {
      G.ui?.toast?.(t('combat.antiquarian.charmed'), { dur: 2.4 });
      G.fx?.burst('hit_sun', _w.copy(gp).setY(gp.y + 1.1), { color: 0xff8ac4, scale: 1 });
    }
  }, e);
}

function antiquarianThink(e, dt) {
  const D = e.data, P = G.player;
  e.dir.set(Math.sin(e.yaw), 0, Math.cos(e.yaw));
  if (!playerAlive() || G.mode !== 'play') return;
  const d = distP(e);

  if (!D.exposed) {
    // still a shopkeeper: 只有穿魔女袍靠得太近、或当面施法，才会被认出来；穿别的衣装可以安心看货
    if ((wearingWitchRobe(P) && d < exposeRange(e)) || P.debuffs?.().casting) { expose(e); return; }
    D.wanderT -= dt;
    if (D.wanderT <= 0) { D.wanderT = 2.5 + Math.random() * 3; D.wanderYaw = Math.random() * TAU; }
    let tx = D.home.x + Math.sin(D.wanderYaw) * 3.5;
    let tz = D.home.z + Math.cos(D.wanderYaw) * 3.5;
    if (Math.hypot(e.pos.x - D.home.x, e.pos.z - D.home.z) > 11) { tx = D.home.x; tz = D.home.z; }
    const dx = tx - e.pos.x, dz = tz - e.pos.z, dd = Math.hypot(dx, dz);
    if (dd > 0.5) {
      const sp = 1.4 * e.speedMul * e.slow;
      e.move.set(dx / dd * sp, 0, dz / dd * sp);
      e.face(tx, tz, dt, 4);
    } else e.move.set(0, 0, 0);
    locomote(e);
    return;
  }

  const hdt = dt * (e.haste || 1);
  D.candyCd -= hdt; D.smokeCd -= hdt; D.charmCd -= hdt;

  // 她的兴奋度（玩家版催情魔法给的）：涨到 100 就锁 10 秒，然后减半
  if (D.arouseT > 0) {
    D.arouseT = Math.max(0, D.arouseT - hdt);
    D.arouseMeter = Math.min(100, (D.arouseMeter || 0) + 15 * hdt);
    if (D.arouseMeter >= 100) {
      D.arouseMeter = 50;
      e.stunT = Math.max(e.stunT || 0, 10);
    }
  } else if (D.arouseMeter > 0) {
    D.arouseMeter = Math.max(0, D.arouseMeter - hdt);
  }

  // the cloud keeps working on anyone who stays inside it
  if (D.smoke) {
    D.smoke.t -= hdt;
    if (D.smoke.t <= 0) D.smoke = null;
    else if (Math.hypot(P.pos.x - D.smoke.x, P.pos.z - D.smoke.z) <= SMOKE_R) P.arouse?.();
  }

  // close the distance, then hold it so the smoke keeps her inside
  const slower = (e.data.arouseMeter || 0) > 0 ? 0.9 : 1;
  const hold = D.smoke ? 2.2 : 2.6;
  if (d > hold) {
    const sp = (e.def?.speed ?? 3.4) * e.speedMul * e.slow * slower;
    const dx = P.pos.x - e.pos.x, dz = P.pos.z - e.pos.z, dd = Math.max(0.01, Math.hypot(dx, dz));
    e.move.set(dx / dd * sp, 0, dz / dd * sp);
    e.face(P.pos.x, P.pos.z, dt, 8);
  } else {
    e.move.set(0, 0, 0);
    e.face(P.pos.x, P.pos.z, dt, 8);
  }
  locomote(e);

  if (D.smokeCd <= 0 && d < 11) { puffSmoke(e); return; }
  if (D.charmCd <= 0 && d < 12) { castCharm(e); return; }
  if (D.candyCd <= 0 && d < 9) { throwCandy(e); }
}

// ---- defs ----------------------------------------------------------------------------------------------------------------
export function installRogues(TYPES) {
  TYPES.caster = {
    humanoid: true, asset: 'char_villager_c', tint: 'rogue_caster', hp: 440, radius: 0.45, height: 1.7, speed: 3.8, sight: 22, material: 'flesh', ranged: true,
    drops: { stardust: [5, 8], heart: 0.4 }, poise: 175, staggerT: 1.3, cfg: MAGE_CFG,
    onSpawn(e) {
      dress(e, 'caster');
      e.dir = new THREE.Vector3(0, 0, 1);
      Object.assign(e.data, { el: e.opts.element || MAGE_ELS[(e.id * 5) % MAGE_ELS.length], cd: 1.5, bigCd: 3 + Math.random() * 2, ccd: 1, gcd: 0, dcd: 0, side: 1, sideT: 0 });
      const aura = G.fx?.emitter?.('aura_' + e.data.el, { color: EL_COL[e.data.el], scale: 0.5 });
      if (aura) { e.data.aura = aura; e.own(() => aura.remove()); }
      e.own(() => { try { e.data.guard?.stop?.(); } catch (er) { /* */ } });
    },
    think: mageThink,
  };
  TYPES.raider = {
    humanoid: true, asset: 'char_town_a', tint: 'rogue_raider', hp: 640, radius: 0.5, height: 1.7, speed: 3.6, sight: 30, material: 'flesh', ranged: true,
    fly: true, hover: 1.2, drops: { stardust: [6, 9], heart: 0.4 }, poise: 130, staggerT: 1.3, cfg: { ...MAGE_CFG, range: [7, 12] },
    onSpawn(e) {
      dress(e, 'raider');
      e.dir = new THREE.Vector3(0, 0, 1);
      Object.assign(e.data, { el: e.opts.element || (e.id % 2 ? 'wind' : 'thunder'), cd: 1.8, bigCd: 4 + Math.random() * 2, ccd: 1.5, gcd: 0, dcd: 0, side: 1, sideT: 0, swoopCd: 3 + Math.random() * 2, down: 0 });
      mount(e, true);
      e.own(() => { try { e.data.guard?.stop?.(); } catch (er) { /* */ } if (e.actor) { e.actor.travellerSeat = null; if (e.actor._rogueBroom) e.actor._rogueBroom.visible = false; } });
    },
    think: raiderThink,
    onDamaged(e, amount, info) {
      if (e.dead) return;
      if (e.data.mounted && (info.element === 'wind' || info.element === 'thunder' || info.heavy)) knockOff(e);
    },
  };
  TYPES.thief = {
    humanoid: true, asset: 'char_villager_b', tint: 'rogue_thief', hp: 64, radius: 0.42, height: 1.6, speed: 4.4, sight: 0, material: 'flesh',
    fly: false, hover: 1.2, drops: { stardust: [2, 3] }, poise: 22, noKnock: false, rally: false,
    onSpawn(e) {
      dress(e, 'thief');
      e.dir = new THREE.Vector3(0, 0, 1);
      Object.assign(e.data, { state: 'sneak', sneakT: 40, loot: 0, dango: 0, fleeT: 0, pelletT: 2 });
      mount(e, false);
      e.persistent = true;
      e.own(() => { if (e.actor) { e.actor.travellerSeat = null; if (e.actor._rogueBroom) e.actor._rogueBroom.visible = false; } });
      e.onZero = () => {
        const D = e.data;
        const back = (D.loot || 0) + 15;
        addItem(G, 'stardust', back);
        if (D.dango) addItem(G, 'dango', D.dango + 1);
        D.loot = 0;
        G.ui?.toast?.(t('combat.thief.caught'), { dur: 3 });
        G.fx?.burst('pickup', e.centerOut(_v), { color: 0xffd76a, scale: 1.4 });
        G.audio?.sfx('coin', { pos: e.pos });
        G.combat?.kill(e, 'caught', { noDrop: true });
      };
    },
    think: thiefThink,
    onDamaged: thiefHit,
  };
  TYPES.antiquarian = {
    humanoid: true, asset: 'char_villager_b', tint: 'rogue_antiquarian', hp: 95, radius: 0.44, height: 1.68, speed: 3.4, sight: ANTIQ_CLOSE, material: 'flesh', ranged: true,
    drops: { stardust: [6, 10], heart: 0.5 }, poise: 30, staggerT: 1.1, cfg: { range: [2, 5] },
    onSpawn(e) {
      // deliberately NOT dressed here: looking like anyone else in town is the whole disguise
      e.dir = new THREE.Vector3(0, 0, 1);
      Object.assign(e.data, {
        exposed: false, home: { x: e.pos.x, z: e.pos.z }, wanderT: 0, wanderYaw: Math.random() * TAU,
        candyCd: 1.5 + Math.random() * 2, smokeCd: 3 + Math.random() * 3, smoke: null,
        charmCd: 8 + Math.random() * 5, arouseT: 0, arouseMeter: 0,
      });
      // 玩家版催情魔法落在她身上：5 秒的兴奋度，之后自行消退
      e.arouseBySpell = (sec = 5) => { e.data.arouseT = Math.max(e.data.arouseT || 0, sec); };
      e.mercyFloor = 25;   // 骨董堂 wants her caught, not killed — they never take her below this
      try { e.actor?.setTint({ color: 0xd9d2c4 }); } catch (er) { /* */ }
    },
    think: antiquarianThink,
  };
  // 骨董堂的四个可见成员（混元 3D 生成的完整模型，见 assets/manifest.json 的 antq_gen_*）。
  // 它们一出生就穿着堂里的行头，所以不做"伪装→翻脸换装"，但破防逻辑和掮客一样：
  // 没被识破前照常闲逛，玩家当面施法才敌对。
  const ANTQ_FOUR = {
    antq_a: { asset: 'antq_gen_a', hp: 130, height: 1.53, radius: 0.44, speed: 3.6, poise: 36, drops: { stardust: [6, 10], heart: 0.4 } },
    antq_b: { asset: 'antq_gen_b', hp: 90, height: 1.44, radius: 0.40, speed: 3.4, poise: 28, drops: { stardust: [5, 8] } },
    antq_c: { asset: 'antq_gen_c', hp: 165, height: 1.48, radius: 0.50, speed: 3.0, poise: 42, drops: { stardust: [7, 11], heart: 0.5 } },
    antq_d: { asset: 'antq_gen_d', hp: 205, height: 1.55, radius: 0.52, speed: 3.2, poise: 48, drops: { stardust: [8, 12], heart: 0.5 } },
  };
  for (const [id, look] of Object.entries(ANTQ_FOUR)) {
    TYPES[id] = {
      humanoid: true, asset: look.asset, hp: look.hp, radius: look.radius, height: look.height,
      speed: look.speed, sight: ANTIQ_CLOSE, material: 'flesh', ranged: true,
      drops: look.drops, poise: look.poise, staggerT: 1.1, cfg: { range: [2, 5] },
      onSpawn(e) {
        // 完整模型自带配色，不再套 tint
        e.dir = new THREE.Vector3(0, 0, 1);
        Object.assign(e.data, {
          exposed: false, home: { x: e.pos.x, z: e.pos.z }, wanderT: 0, wanderYaw: Math.random() * TAU,
          candyCd: 1.5 + Math.random() * 2, smokeCd: 3 + Math.random() * 3, smoke: null,
          charmCd: 8 + Math.random() * 5, arouseT: 0, arouseMeter: 0,
        });
        e.arouseBySpell = (sec = 5) => { e.data.arouseT = Math.max(e.data.arouseT || 0, sec); };
        e.mercyFloor = 25;
      },
      think: antiquarianThink,
    };
  }
  // the stagger of a mounted rider throws him off the broom too
  G.events.on('enemy:stagger', ({ enemy }) => { if (enemy?.type === 'raider') knockOff(enemy); });
}
export { mount, knockOff };
