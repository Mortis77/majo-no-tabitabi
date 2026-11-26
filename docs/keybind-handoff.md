# 自定义键位 · 开发交接（新会话从这里开始）

> 这份文档交给**新开的专用会话**。读完即可动手，不需要重新问背景。
> 主会话只负责验收、统合与上传。

---

## 0. 一句话

让玩家能在游戏里改键位，改完存进存档、重启还在。

---

## 1. 环境

- 工作区：`E:\魔女之旅游戏开发`
- 分支：从 `feat/antiquarian-bandits` 新建 `feat/keybind-config`
- 主文档：`docs/JOURNEY.md`

## 2. 铁律（违反会被打回）

1. **不得删改上游 `main` 已有的内容，只允许新增。** 需要改行为时在原行下面新起一行补。
   - 检查：`git diff main -- src/ | grep "^-" | grep -v "^---"`，基线是 1 行（`readInput` 里 `const ok`，已批准）。
2. **不得擅自增加用户没说的内容。** 见 §6。
3. 玩家可见文字一律进 `src/locales/zh-CN/`，交付前跑 `node tools/check-i18n.mjs src`。
4. 存档键 `majo_no_tabitabi_episodes_save_v1` 不改；新增字段在 `src/core/save.js` 的 `defaultSettings()` 给默认值。
5. 测试只用 `tools/play.mjs` 与 `tools/acceptance/*`。

## 3. 现有输入系统（已核实）

### 3.1 数据源只有一个

`src/core/input.js` 第 10 行：

```js
export const BINDINGS = {
  forward: ['KeyW', 'ArrowUp'], back: ['KeyS', 'ArrowDown'], ...
  attack: ['Mouse0'], cast: ['Mouse2'], lock: ['Mouse1', 'KeyT'],
  ...
};
```

一个 action 可以绑多个 code，数组顺序就是优先级。

### 3.2 两个读取路径，都指向同一个对象

| 用途 | 函数 | 读的是 |
|---|---|---|
| 输入判定 | `held/pressed/released(action)`（input.js:72-74） | 内部直接读 `BINDINGS[action]` |
| UI 显示 | `keyLabels(action)`（src/ui/dom.js:52） | **`G.input.bindings[action]`** |

而 `input.bindings = BINDINGS`（input.js:59，同一个对象引用）。

**结论**：只要改掉 `BINDINGS` 里某个 action 的数组内容，输入判定和所有界面显示会同时生效，不需要碰第二处。

### 3.3 键帽显示

- `keyLabel(action)`（input.js:41）：取第一个绑定的可读名，走 `core.key.<code>` 的翻译
- `codeLabel(code)`（src/ui/dom.js）：把 `KeyW` 变成 `W`、`Mouse0` 变成鼠标左键的文案
- `keycap(label, parent, cls)`（src/ui/dom.js:74）：生成一个键帽 span，**可以做点击目标**

### 3.4 触屏不受影响

`src/ui/touch.js` 通过 `G.input.virtual.down('cast')` 按 **action 名**驱动，不碰 code。所以改键位不会破坏手机操作，这点必须在实现里保持。

### 3.5 操作说明页

`src/ui/panels.js:341` 的 `controlGroups()` 是硬编码的分组表：

```js
{ head: 'move', rows: [['move', ['W','A','S','D']], ['jump', 'jump'], ...] }
```

`createControls(parent)`（第 349 行）遍历它渲染，键位从 `keyLabels()` 取。**改键 UI 就挂在这里最自然**。

## 4. 实现路径（建议顺序）

1. **存档**：`src/core/save.js` 的 `defaultSettings()` 加 `bindings: {}`（用户覆盖，默认空）
2. **应用**：在 `createInput(G)` 里，启动时把 `G.settings.bindings` 合并进 `BINDINGS`（只覆盖有值的 action，没改的保持默认）
3. **改键 UI**：`createControls` 里让 `keycap` 可点击 → 进入捕获态 → 监听下一次 `keydown`/`mousedown` → 存进 `G.settings.bindings[action]` → 重新合并 → `render()` 刷新
4. **冲突检测**：新键已被别的 action 占用时，提示并让玩家选择（替换 / 取消）。**具体交互等 §6 确认**
5. **恢复默认**：加一个按钮把 `G.settings.bindings` 清空

## 5. 关键细节

- code 的形态是 `KeyW` / `ArrowUp` / `Mouse0` / `Digit1` / `ShiftLeft`，**不是** `'W'`
- 已经有 `core.key.<code>` 的翻译表，新出现的键要补进去
- `PREVENT` 集合（input.js:109）拦掉 Tab/Space/方向键的浏览器默认行为，改键时要注意别让捕获被它吞掉
- 捕获态要屏蔽游戏输入（否则按 W 会一边改键一边走路）
- 一个 action 允许绑多个键（数组），UI 上要能显示多个键帽

## 6. 需要用户拍板（动手前必须问）

1. **改键入口放哪**：操作说明页（`createControls`）直接点键帽改，还是单独开一个「键位设置」页
2. **一个 action 允许几个键**：保留现在的多键，还是改成只允许一个
3. **鼠标键能不能改**：`attack` 绑 `Mouse0`、`cast` 绑 `Mouse2`，要不要允许玩家换
4. **冲突怎么处理**：直接替换对方、还是弹窗让玩家选
5. **哪些 action 不给改**：`confirm`/`cancel`/`uiUp` 这类 UI 键要不要锁死
6. **要不要预设方案**：比如「键盘」「手柄友好」几套一键切换

## 7. 验收

```bash
cd /e/魔女之旅游戏开发
node tools/check-i18n.mjs src
```

需要新写一条验收（建议 `tools/acceptance/keybinds.mjs`），至少覆盖：

- 改键后 `held/pressed` 生效（用 `G.input.sim.down('新code')` 验证 action 被触发）
- 界面显示跟着变（`keyLabels` 返回新键）
- 存档往返：改键 → 存 → 读 → 还是新键
- 恢复默认能回退
- 触屏路径不受影响（`virtual.down('cast')` 仍然有效）

## 8. 开工前自检

- [ ] 读过本文与 `docs/JOURNEY.md`
- [ ] §6 的六条已从用户那里拿到答案
- [ ] 确认当前工作区状态（**现在有一批未提交改动，见下**）
- [ ] 分支从 `feat/antiquarian-bandits` 新建

---

## ⚠️ 开工前必须知道的工作区状态

截至本文写成时，`feat/antiquarian-bandits` 的工作区里**有另一批未提交改动**（31 个文件、804 行新增），是睡衣和情欲系统两个会话的产出，包括 `src/player/player.js`、`src/core/input.js`、`src/data/outfits.js` 等。

**直接在这里开工会让第三份改动混进去，届时三份改动无法拆分。**

开工前二选一：

- 等那批改动被提交或挪走
- 或者给本会话单独开一份 checkout（`git worktree`）

这一条不解决，不要开始写代码。

---

## 9. 现状核查（接手时实测，2026-11-24）

**§4 的实现路径在 `main` 上已经做完了**，只是本文写成时没核对 `createSettings`：

| 本文说的 | 实际 |
|---|---|
| `BINDINGS` 是唯一数据源 | 是。`applyKeyBindings()`（panels.js:146）把 `G.settings.keys` 写回它，`keyLabels` 直接读同一个数组 |
| 存档加 `bindings: {}` | 实际字段叫 **`keys`**，已在 `defaultSettings()` 补上默认 `{}` |
| 改键 UI 挂 `createControls` | 实际挂在 **设置页**（`settingRows()` 的 `ui.settings.keys` 分组，panels.js:124），21 个 action |
| 冲突怎么处理 | 原来是**自动换位**（`rebind` 第 165-166 行） |
| 鼠标键能不能改 | 能。`onCapMouse`（panels.js:297）捕获 `Mouse0/1/2` |
| 哪些锁死 | `REBIND` 白名单之外全部锁死：`confirm` / `cancel` / `uiUp` / `uiDown` / `uiLeft` / `uiRight` / `pause` / `el1..el8` / `allure` |

## 10. §6 六条的最终决定（用户已拍板）

1. **改键入口** —— 保持现状：只在设置页改，操作说明页只读。
2. **一个 action 几个键** —— 保持现状：只改首选键，默认副键（方向键 / ShiftRight / Mouse1）在没被占用时自动保留。
3. **鼠标键** —— 可以改（现状已是）。
4. **冲突** —— **改成弹窗让玩家选**（替换 / 取消），不再静默换位。
5. **锁死的键** —— 保持现状的白名单。
6. **预设方案** —— 不做。

## 11. 本轮交付（feat 分支上只新增，零删除行）

- `src/ui/panels.js`
  - `keyOwner()` / `askKeySwap()`：捕获到已被别的 action 占用的键时，先用 `confirmBox` 问一句；「换过来」= 原 `rebind` 的换位，「算了」= 一个绑定都不动。
  - `take()` 里只插了两行分支，原 `rebind` 调用原样保留。
  - `createControlsKeyed()` / `liveKeyLabels()`：操作说明页的行走行（W A S D）和法术数字行（1 – 8）改成从 `keyLabels()` 取，不再写死。
- `src/locales/zh-CN/ui.js`：`ui.settings.keyTakenTitle` / `keyTakenText` / `keySwapYes` / `keySwapNo`。
- `src/core/save.js`：`defaultSettings()` 新增 `keys: {}`。
- `tools/acceptance/keybinds.mjs`：10 项断言，见下。

## 12. 验收

```bash
export CHROME_BIN="C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"   # 本机只装了 Edge
node tools/check-i18n.mjs src
node tools/acceptance/keybinds.mjs
```

覆盖：设置页 21 行、改键后存档 / bindings / 键帽、`held/pressed` 跟着新键（并确认旧键不再触发）、冲突弹窗选「算了」两边不动、选「换过来」两边换位、触屏 `virtual.down('cast')` 仍有效、`writeSettings` 落盘、重开页面键位还在、操作说明页键帽跟随、「按键还原如初」回退。

**注意**：`virtual` / `sim` 这类输入只在 `G.mode === 'play'` 时才被 `held()` 认，测的时候要先 `G.ui.closeMenu()`，否则永远是 false。

## 13. 还没做的（本次范围外，别当成漏了）

- 一个 action 手动增删多个键（存档结构要变成 `keys[action] = [code]`，要写迁移）。
- 预设方案（§6-6 决定不做）。
- `applyKeyBindings` 只让副键给「首选键」让路；两个 action 的副键理论上仍可重合（实际被 `used()` 挡掉，暂未发现能造出来的输入）。

---

## 14. 第二轮：疾跑方式 + 一键向前（2026-11-24）

### 14.1 疾跑按住 / 切换

- 存档字段 `G.settings.sprintMode`：`'hold'`（默认，保持原手感）或 `'toggle'`。
- 设置页新增「移动」分组，一行 `疾跑：按住 / 切换`（`panels.js settingRows()` 末尾 push，没动上面已有的行）。
- `player.js readInput()`：原行 `I.sprint = ok && inp.held('sprint');` 保留，下面接一段覆盖——
  切换式用 `S.sprintOn` 锁存，`pressed('sprint')` 翻转；按住式直接跟随 `held`。
  菜单 / 死亡 / 眩晕时**不动锁存**（`ok` 已经让那一帧的 `I.sprint` 为 false），回来接着跑。
- 扫帚 / 滑翔读的是同一个 `I.sprint`，所以切换式在那儿同样生效（疾飞）。

### 14.2 一键向前

- `BINDINGS.autoForward = []` —— **默认不绑键**（§6 的「不擅自增加内容」：玩家自己在设置页挑）。
- 进 `REBIND`（`panels.js` 里 `REBIND.push('autoForward')`），所以它走同一套捕获 / 冲突弹窗 / 还原。
- 设置页那一行在没绑键时显示「未设」：`codeLabel('')` 兜底成 `ui.settings.keyUnbound`；`keyLabel()` 对空绑定返回 `''`。
- 行为（`readInput()`）：开关式。`pressed('autoForward')` 翻转 `S.autoFwd`，`held('back')`（S / ↓）一按就解；
  锁着时 `I.my = Math.max(I.my, 1)`。
- 乱身糖果**不颠倒**自动前进——它算她的意志，不算一根被扭过的键（所以那段插在 confuse 之后）。

### 14.3 验收

`tools/acceptance/keybinds.mjs` 现在 16 项，新增的 6 项：一键向前默认未绑定、「未设」显示、改键成 L、
设置里切成「切换」、开关式行为（走 / 停 / 后退解除）、疾跑切换（按一下开 / 松手还在 / 再按关），
外加重开页面后 `sprintMode` 仍是 `toggle`。

**踩过的坑**：`G.player.sprinting` 是 `I.sprint && I.wish && !air`，按 Shift 之前得先真的在走；
而且测试里 forward 已被改成 `KeyI`，别再去按 `KeyW`。


