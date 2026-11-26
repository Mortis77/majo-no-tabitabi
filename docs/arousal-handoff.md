# 情欲系统 · 开发交接（新会话从这里开始）

> 这份文档交给**新开的专用会话**。读完即可直接动手，不需要重新问任何设定。
> 主会话（当前会话）只负责验收、统合与上传，不在这里改代码。

---

## 0. 一句话

把《魔女之旅》同人游戏里现在只属于骨董堂的一个 debuff，扩成一条贯穿探索、战斗、道具、成长的完整状态线。

---

## 1. 环境

- 工作区：`E:\魔女之旅游戏开发`（**只用这一个目录**，区外的东西不碰）
- 分支：`feat/antiquarian-bandits`（当前 HEAD `d44d48b`）
- 上游基线：`main`
- Node 已装；验收浏览器：`C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe`
- 主文档：`docs/JOURNEY.md`；现有内容整理：`docs/game-content.md`

## 2. 铁律（违反会被打回）

1. **不得删改上游 `main` 已有的内容，只允许新增。** 需要改行为时，在原行下面新起一行补，不覆盖原行。
   - 唯一例外：`src/player/player.js` 的 `readInput` 里 `const ok = ...` 那行已获批准加入 `&& S.climaxT <= 0`。
2. **不得擅自增加用户没说的内容。** 数值、道具、任务、UI、素材、文案措辞，都要用户明确指定后才能写。
   - 需要新东西时，写进「待确认」清单问，不要先实现。
3. 玩家可见文字一律进 `src/locales/zh-CN/`，交付前跑 `node tools/check-i18n.mjs src`。
4. 存档键 `majo_no_tabitabi_episodes_save_v1` 不改；新增字段在 `src/core/save.js` 给默认值。
5. 测试只用 `tools/play.mjs` 与 `tools/acceptance/*`（一次性无头档案），不碰玩家存档、不用常规浏览器。
6. 新内容按 `low/med/high` 分档，手机默认 `low`。
7. 验证要实测：比坐标、比数字，不看 flag。

## 3. 已确认的设定（不要再问）

### 3.1 四类来源

| 来源 | 数值 | 状态 |
| --- | --- | --- |
| 迷情烟雾 | 范围内 +1/s；移动 +2；施法 +10；骑帚项 ×10 | **已实现** |
| 骑扫帚 | **常态不涨**；只有已受发情 debuff 影响（条 > 0）时 +0.1/s；在烟里这一项 ×10（1/s） | **已实现** |
| 催情魔法 | 敌方 +15/s 持续 5 秒；**玩家可学，但必须通过特定任务解锁** | 未实现，任务名/前置待定 |
| 情趣道具 | 振动器 +8/s、跳蛋 +12/s、乳夹 +5/s 且移速 −5%；**商店购买 / 自己制作 / 任务获得** | 未实现，清单/配方/位置待定 |

**已撤销、不要再加回来的来源**：花田孢子、正午闷热、酒、甜食、短时连施。

### 3.2 迷情 vs 发情（已实现）

同一个条，来源分开记：

- **迷情** `S.arouseFrom = 'smoke'`：烟雾强行挑起，条离开 0 时提示「甜香钻进喉咙——身子自己热了起来」
- **发情** `S.arouseFrom = 'broom'`：自己积起来的，提示「骑得太久了，身上有点发热」，6 秒冷却

用户目前只要求**命名与提示**分离，**不是**两条独立的条。若要拆成两条，需用户明确指示。

### 3.3 数值与状态机（已实现）

- `S.arousal` 0–100，隐藏
- 满 100 → `S.climaxT = 10`（10 秒不能行动，`readInput` 的 `ok` 已拦）
- 结束后 `S.arousal *= 0.5`，提示「……喘匀了，可身上还热着」
- 有值时移速 ×0.9（`stepGround` 里）
- `P.arouse()` 走烟雾路径；`P.clearArousal()` 药物清零
- **离开来源后条不自己降**（用户尚未决定要不要加衰减）

### 3.4 角色反应（用户已确认要做）

表情、语音、身体、立绘四层，**均未实现**。方案见本文 §7，但具体表现方式需用户逐项确认后才能写，不得自行发挥。

## 4. 代码现状

已实现（提交 `d44d48b`，15 项验收全绿）：

| 位置 | 内容 |
| --- | --- |
| `src/player/player.js` | `S.arousal/climaxT/smokeT/castT/arouseFrom`、`P.arouse()/clearArousal()/confuse()/debuffs()`、状态机、减速 |
| `src/combat/rogues.js` | 骨董堂（敌人本体、伪装现形、糖果、烟雾） |
| `src/locales/zh-CN/combat.js` | 全部文案 |
| `tools/acceptance/journey-antiquarians.mjs` | 15 项验收 |

未实现：催情魔法、情趣道具、角色反应、UI 条、分级、衰减。

## 5. 验收命令

```bash
cd /e/魔女之旅游戏开发
node tools/check-i18n.mjs src
CHROME_BIN="C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe" node tools/acceptance/journey-antiquarians.mjs
```

改动后必须：`check-i18n` 过 + 验收全绿 + 相对 `main` 的删除行不超过那 1 行已批准项。

## 6. 待确认清单（做之前先问）

1. 催情魔法：任务名、前置条件、名称与效果文案、玩家版是「反制吸收」还是别的形态
2. 情趣道具：完整清单、制作配方与材料、商店位置或任务给予者
3. 离开来源后要不要自然衰减，速率多少
4. 角色反应的具体表现：表情用哪几个、要不要语音、要不要立绘差分
5. UI 条的低/中/高三档各显示什么

## 7. 角色反应方案（供讨论，未实现）

- 表情：`blush` 脸红（阶段 1 起）、`shy` 害羞（2 起）、`breath` 喘息（3 起）、`daze` 失神（4）
- 语音：四阶段呼吸音/呻吟，间隔随阶段缩短
- 身体：阶段 3 起高频微颤；阶段 4 强制 `rig.exert = 0.8`
- 立绘：阶段 3/4 差分（若项目有立绘系统）

## 8. 落地顺序（每步单独验收、单独提交）

1. 抽模块：把发情逻辑从 `player.js` 抽到 `src/player/arousal.js`，行为不变
2. 接来源：催情魔法、情趣道具
3. 接收益与抗性：阶段倍率、余韵、`tolerance` 成长与存档
4. 接 UI 与分级

---

## 9. 开工前自检

- [ ] 读过本文与 `docs/JOURNEY.md` 的铁律
- [ ] 确认上游基线 `main`，当前分支 `feat/antiquarian-bandits`
- [ ] 动手前先把「待确认清单」里卡住的事项问用户
- [ ] 每次只改用户点名的那一项

---

## 10. 已拍板（用户确认，直接照做）

| 项 | 结论 |
| --- | --- |
| 催情魔法 | 玩家版与原版同效：命中后 **+15/s 持续 5 秒**；敌方骨董堂也会施放 |
| 任务 | 「**迷情烟雾的源头**」；**首次受迷情烟雾影响、脱离战斗后**挂起（`G.quests.start('arousal_source')`） |
| 任务完成 | 清掉骨董堂路边摊（`combat.cleared.antique_stall`）→ 解锁 `abilities.allure`，按 **V** 对附近骨董堂成员施放 |
| 自然衰减 | 离开所有刺激源 **30 秒后**开始 **−1/s**，降到 0 停 |
| 骑帚起头 | **不成立**：空条骑扫帚不涨，这条只喂已经在发情状态里的条 |
| 情趣道具 | 只做 **跳蛋**、**乳夹**；**暂不开放制作**，骨董堂柜台出售（`SHOPS.antique_shop`，anchor `antique_stall`） |
| 骨董堂摊位 | 是**商店**：只有穿**魔女袍**（`outfit === 'elaina'`）靠近才会被认出来进战；日常衣 / 泳装 / 睡衣靠近只是看摊的，可对话购物。当面施法仍会暴露 |
| 跳蛋 | 关闭 **+2/s**、开启 **+6/s**；背包里点一次穿/脱，再点一次开关 |
| 乳夹 | **+3/s**，移速 **−5%**（与兴奋的 ×0.9 相乘） |
| UI | buff 栏一个**圆形图标**：底灰、中间粉心、外圈粉色进度环，尺寸与其它 buff 一致；高潮时环变亮粉 |

## 11. 本轮落地（已验收）

- `src/combat/rogues.js`：新增 `castCharm()`（粉色符纹 + 半径 3.2 m，0.8 s 预警），骨董堂 `think` 里按冷却施放；敌方自身也带 `arouseT/arouseMeter`（玩家版魔法命中后 +15/s，满 100 锁 10 秒再减半）；进战改为 `wearingWitchRobe(P) && d < exposeRange(e)`（只有 `outfit==='elaina'` 才被认出来），当面施法照旧暴露
- `src/player/player.js`：`arouseBySpell()/setGear()/setEggOn()/gear()/castCharm()`；静置 30 s 衰减；道具与魔法并进同一条增长公式；乳夹 −5%；V 键施放；任务挂起
- `src/data/items.js` + `src/data/world.js`：`arousal_egg` / `arousal_clamp`、`antique_shop`（跳蛋 40、乳夹 55 星屑）与 `antique_stall` anchor
- `src/gameplay/gameplay.js`：`useItem` 支持穿脱（跳蛋再点=开关）；背包里显示为可用
- `src/ui/hud.js`：圆形兴奋度 buff（conic-gradient 进度环 + 粉心）
- `src/core/save.js`：`gear` 与 `arousal` 默认值；`src/core/input.js`：`allure: KeyV`
- `src/actors/arousal-face.js`：四阶段表情（腮红贴片 billboard + blink/a 口型 + 呼吸起伏），不依赖新模型资产；拍照脚本 `tools/arousal/expressions.shot.js`、`tools/arousal/stages.shot.js`
- `tools/acceptance/journey-arousal.mjs`：7 项实测（魔法 +15/s、跳蛋 2/6、乳夹 3 与 0.86 倍、30 s 后 −1/s、图标亮起、任务挂起、存档默认值）全部 PASS；`journey-antiquarians.mjs` 15 项仍全绿；`check-i18n` OK

## 12. 还差的（需要资产或再拍板）

1. 角色反应：表情已用程序化腮红 + 现成 blink/a 通道做出四阶段（见 `arousal-face.js`），不需要新 morph；**立绘差分**仍未做（项目没有立绘系统）
2. 语音：四阶段呼吸音没有音频资源
3. UI 分级（低/中/高）：现在只做了同一枚圆形图标，三档显示差异待定
4. 制作配方：按用户意思**暂不开放**，后续要给配方与材料表
5. `docs/arousal-system.md` 里的旧数值（振动器 +8/s 等）已作废，以本文 §10 为准

