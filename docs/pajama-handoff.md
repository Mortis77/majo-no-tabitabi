# 睡衣衣装 · 开发交接（新会话从这里开始）

> 这份文档交给**新开的专用会话**。读完即可动手，不需要重新问背景。
> 主会话只负责验收、统合与上传。

---

## 0. 一句话

给伊蕾娜加第五套可换衣装：睡衣。

---

## 1. 环境

- 工作区：`E:\魔女之旅游戏开发`
- 分支：从 `feat/antiquarian-bandits` 新建 `feat/outfit-nightgown`
- 主文档：`docs/JOURNEY.md`；衣装见 §5「衣装」那一节

## 2. 铁律（违反会被打回）

1. **不得删改上游 `main` 已有的内容，只允许新增。**
   - 检查：`git diff main -- src/ | grep "^-" | grep -v "^---"`，现在只有 1 行已批准项（`readInput` 里的 `const ok`），你做完后这个数不能变大。
2. **不得擅自增加用户没说的内容。** 款式、颜色、解锁条件都要用户先拍板，见 §5。
3. 玩家可见文字一律进 `src/locales/zh-CN/`，交付前跑 `node tools/check-i18n.mjs src`。
4. 新内容按 `low/med/high` 分档（衣装本身不分档，但新增特效/粒子要分）。
5. 测试只用 `tools/play.mjs` 与 `tools/acceptance/*`。

## 3. 现状事实（已核实）

### 3.1 衣装系统怎么工作

`src/data/outfits.js` 里 `OUTFITS` 数组，每套七个字段：

```js
{
  id: 'swim_a',                              // 存进 G.state.outfit
  asset: 'char_elaina_swim_a',               // manifest 里的模型 id
  name: 'ui.wardrobe.swim_a.name',           // locale key
  desc: 'ui.wardrobe.swim_a.desc',           // locale key
  icon: 'outfit_swim_a',                     // src/ui/icons.js 里的图标名
  pic: 'ui_outfit_swim_a',                   // 衣装页卡片图（manifest id）
  unlock: 'majo_finished',                   // 剧情标记：解锁条件
}
```

- `HEROINE_ASSETS` 由 `OUTFITS` 自动派生，加新衣装不用单独改
- `outfitUnlocked(o, state)` 按 `unlock` 判断能不能选
- 剧情期间由 `storyOutfit(state)` 强制指定，通关后才是玩家自己选

### 3.2 模型怎么来

**项目里没有现成睡衣模型。** 有三条路，第三条是正路：

| 路子 | 可行性 |
| --- | --- |
| 找现成 glb | 没有。`assets/models/journey/` 只有 elaina / apprentice / father / mother / swim_a / swim_b / exam_witch / fran / innkeeper / saya |
| 从水着改 | 水着是泳装，改成睡衣要重做整套服装层，不如新做 |
| **用程序化制衣工具链新做** | **可行**，见 §3.3 |

### 3.3 程序化制衣工具链（关键）

`tools/journey/` 下这套是水着用的那套的**新一代**，更适合做常服：

| 文件 | 作用 |
|---|---|
| `tailor.mjs` | 参数化服装件的底层：`torso(x,y)` 按高度返回骨骼权重，`arm/leg` 同理，`TAU`、骨骼名常量 |
| `garments.mjs` | 具体服装函数：`sleeves(g, who)` 做袖子、`garments(g, who)` 做整身（按 `who` 分支：`saya`/`fran`/`exam`/`apprentice`） |
| `build-cast.mjs` | 构建入口：第 150 行有 cast 配置 `apprentice: { height: 1, iris: [133,144,218] }`，第 486 行调 `garments(g, who)` |
| `stockings.mjs` | 袜子（可参考布料贴合写法） |
| `hair-hats.mjs` | 发型与帽子 |

**新增睡衣的正确做法**：在 `garments.mjs` 里加一个新分支（比如 `who === 'nightgown'`），写睡衣的服装层；在 `build-cast.mjs` 的 cast 配置里注册新角色；构建出 `assets/models/journey/elaina_nightgown.glb`；在 `assets/manifest.json` 加条目。

### 3.4 图标与卡片图

- `icon`：`src/ui/icons.js` 里的 SVG/字形名，要新建一个
- `pic`：衣装页的手绘卡片图，由 `tools/costume/wardrobe-pics.mjs` 产出（看它的现状再决定睡衣的图怎么出）

## 4. 实现路径（建议顺序）

1. 读 `docs/JOURNEY.md` 衣装节 + `src/data/outfits.js` + `src/ui/wardrobe.js`
2. 读 `tools/journey/tailor.mjs`、`garments.mjs`、`build-cast.mjs`，看懂 `sleeves()` 和 `garments()` 怎么按高度贴骨骼
3. 在 `garments.mjs` 加睡衣函数
4. 在 `build-cast.mjs` 注册新 cast，构建出 glb，检查文件存在
5. `outfits.js` 加一条（**等 §5 确认后再写**）
6. `icons.js` 加图标、`wardrobe-pics.mjs` 出卡片图
7. locales 加 `ui.wardrobe.nightgown.name` / `.desc`
8. 验收

## 5. 需要用户拍板（动手前必须问）

逐条列出来，**不要自己决定**：

1. **款式**：连衣长裙式 / 上下分体（上衣 + 短裤）/ 睡袍款
2. **颜色**：主色、辅色、有没有滚边
3. **长度**：到小腿 / 到脚踝 / 及膝
4. **袖长**：长袖 / 七分 / 无袖
5. **有没有配饰**：睡帽、拖鞋、腰带
6. **解锁条件**：挂 `majo_named`（授名后）还是 `majo_finished`（通关后）还是别的
7. **名字与描述文案**：两句话，给个方向或直接用用户给的

## 6. 验收

```bash
cd /e/魔女之旅游戏开发
node tools/check-i18n.mjs src
node tools/costume/check.mjs          # 如果存在，检查模型完整性
node tools/journey/check-fit.mjs      # 检查角色模型尺寸
```

现有衣装验收脚本在 `tools/acceptance/` 里没有专门的衣装测试（`feat/wardrobe-acceptance` 分支作废了），所以睡衣的验收至少要：
- `check-i18n` 过
- `check-fit` 过
- 用 `tools/play.mjs` 起一次游戏，截图确认睡衣能穿上、不穿模

## 7. 开工前自检

- [ ] 读过本文与 `docs/JOURNEY.md`
- [ ] §5 的七条都已从用户那里拿到答案
- [ ] 确认分支从 `feat/antiquarian-bandits` 新建
- [ ] 知道 `git diff main -- src/ | grep "^-"` 现在只有 1 行
