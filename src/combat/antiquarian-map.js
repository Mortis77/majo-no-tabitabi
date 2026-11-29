// 骨董堂营地的地图标注 —— 只在开发者模式下显示。
//
// 这些点位是给开发 / 维护者核对刷怪点用的，玩家在地图上不应该看到。
// 打开方式：在地址后加 ?devmap=1（或 #devmap=1），例如
//   index.html?devmap=1
// 不带这个参数时 antiquarianCampMarkers() 返回空数组，地图上什么都不会多出来。
//
// 由 gameplay.js / story.js 的 providers.mapMarkers 链调用，返回格式同 wilds / errands 的 markers。
import { CAMPS } from '../data/camps.js';
import { G } from '../core/game.js';
import { t, has } from '../core/i18n.js';

/** 开发者模式下才返回的骨董堂营地标记：{ x, z, icon, label, kind, color }[] */
export function antiquarianCampMarkers() {
  if (G.params?.devmap !== '1') return [];
  const out = [];
  for (const c of CAMPS) {
    if (!c.id || !c.id.startsWith('antique_')) continue;
    const key = 'ui.map.camp.' + c.id;
    const label = has(key) ? t(key) : c.id;
    out.push({ x: c.x, z: c.z, icon: 'pin', label, kind: 'place', color: '#c8553d' });
  }
  return out;
}
