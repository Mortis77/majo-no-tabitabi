# 自定义键位 · 交付单（给主会话）

> 承接 `docs/keybind-handoff.md`。这份是**交接给主会话验收 / 统合 / 上传**用的，读完即可提交，不需要重新问背景。
> 专用会话（键位）已完成两轮开发 + 打包版同步。主会话只做验收与提交。

---

## 1. 交付范围

两轮，都是往 `feat/antiquarian-bandits` 上**只新增**：

**第一轮 —— 把 handoff §6 的六条落实**

1. 改键入口：设置页（保持现状），操作说明页只读。
2. 一个 action 一个首选键，副键自动保留（保持现状）。
3. 鼠标键可改（原本就是）。
4. 冲突：**静默换位 → 弹窗问玩家**（替换 / 取消）。
5. 锁死的键：白名单不变（`confirm` / `cancel` / `uiUp..uiRight` / `pause` / `el1..el8` / `allure`）。
6. 预设方案：不做。
   顺手修：操作说明页写死的 `W A S D` 和 `1 – 8` 改成跟 `keyLabels()` 走。

**第二轮 —— 疾跑方式 + 一键向前**

1. 疾跑可自选「按住 / 切换」，存 `G.settings.sprintMode`。
2. 一键向前：**默认不绑键**，进设置页「按键」第 22 行，显示「未设」，玩家自己挑。
   开关式：按一下持续向前，再按停；按后退键（S / ↓）解除；乱身糖果不颠倒它。

---

## 2. 文件清单

新增：

| 文件 | 说明 |
|---|---|
| `tools/acceptance/keybinds.mjs` | 16 项验收（真实 UI + 真实按键，不看 flag） |
| `docs/keybind-handoff.md` | 开发交接文档，§9–§14 是本会话补的现状与决策 |
| `docs/keybind-delivery.md` | 本文件 |

改动（**全部只加行，本任务零删除行**）：

| 文件 | 本任务做了什么 |
|---|---|
| `src/core/input.js` | `BINDINGS.autoForward = []`；`keyLabel()` 对空绑定返回 `''` |
| `src/ui/dom.js` | `codeLabel('')` 兜底成 `ui.settings.keyUnbound` |
| `src/ui/panels.js` | `keyOwner()` / `askKeySwap()` / `take()` 里的冲突分支；`REBIND.push('autoForward')`；`applyKeyBindings()` 里空绑定的清理；`createControlsKeyed()` / `liveKeyLabels()`；设置页「移动」分组 |
| `src/core/save.js` | `defaultSettings()` 加 `keys: {}`、`sprintMode: 'hold'` |
| `src/locales/zh-CN/ui.js` | `ui.settings.keyUnbound` / `movement` / `sprintMode*` / `keyTaken*` / `keySwap*` / `key.autoForward` |
| `src/player/player.js` | `S.sprintOn` / `S.autoFwd` 两个字段；`readInput()` 里疾跑模式与一键向前两段 |

> ⚠️ **审查时注意**：`src/player/player.js` 与 `src/locales/zh-CN/ui.js` 里**混着其他会话的未提交改动**（睡衣 / 情欲系统）。`git diff` 里那 3 行删除（`smokeT` / `grow` / `arouseFrom`）属于情欲系统会话，**不是本任务造成的**。
> 本任务的 hunk 是纯 `+`，位置：`player.js` 的 `@@ -84,0 +96`、`@@ -459,0 +508,7`、`@@ -460,0 +516,6`。

---

## 3. 验收

```bash
cd /e/魔女之旅游戏开发

# 本机只装了 Edge，acceptance 需要 CHROME_BIN（tools/cdp.mjs 的候选列表里没有 Windows 路径）
export CHROME_BIN="C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"

node tools/check-i18n.mjs src          # => i18n OK
node tools/acceptance/keybinds.mjs     # => PASS
```

最近一次结果（16/16）：

```
  ok   设置页列出 22 个可改键
  ok   attack 改成 K：存档 / bindings / 键帽都变
  ok   held / pressed 跟着新键走
  ok   冲突弹窗出现，选「算了」两边不动
  ok   选「换过来」两边换位
  ok   一键向前默认未绑定（显示「未设」）
  ok   一键向前改成 L
  ok   设置里疾跑改成「切换」
  ok   触屏按 action 名驱动仍有效
  ok   写入 settings
  ok   一键向前：按一下走 / 再按停 / 后退解除
  ok   疾跑切换：按一下开、松手还在、再按关
  ok   重开页面后键位还在且已应用
  ok   重开页面后疾跑方式仍是切换
  ok   操作说明页行走键帽跟随改键
  ok   「按键还原如初」回退
PASS
```

铁律 §1 自查：

```bash
git diff main -- src/ | grep "^-" | grep -v "^---"      # 基线 1 行（已批准的 readInput const ok）+ 其他会话的 3 行
git diff -- src/ui/panels.js src/core/input.js src/ui/dom.js | grep "^-" | grep -v "^---" | wc -l   # => 0
```

`sprintMode` / `keys` 都有默认值（`defaultSettings()`），旧存档不需要迁移：读的时候 `keys` 缺失按空处理，`sprintMode` 缺失按 `'hold'`。

---

## 4. 提交（只 add 本任务的文件）

工作区里有 40+ 条其他会话的未提交改动，**不要 `git add -A`**：

```bash
git add src/core/input.js src/ui/dom.js src/ui/panels.js src/core/save.js \
        src/player/player.js src/locales/zh-CN/ui.js \
        tools/acceptance/keybinds.mjs docs/keybind-handoff.md docs/keybind-delivery.md

git commit -m "Custom key bindings: conflict prompt, live controls sheet, sprint mode, auto-forward"
```

> 注意 `src/player/player.js` 和 `src/locales/zh-CN/ui.js` 是文件级 add，会连带同文件里其他会话的改动。若要拆干净，用 `git add -p` 只拣本任务的 hunk（见 §2 标注的行号）。这一步**由主会话决定**，键位会话没有提交。

---

## 5. 打包版已同步（不是源码改动，但影响验收观感）

桌面快捷方式指向 `release/魔女之旅-win32-x64/魔女之旅.exe`，它读的是 `resources/app/dist`。
该目录已用新构建替换：

```bash
node build.mjs --release --out desktop/stage/dist      # 已执行
# 再把 desktop/stage/dist 覆盖到 release/魔女之旅-win32-x64/resources/app/dist
```

已确认 `game.js` 里含 `sprintMode` / `autoForward`。**玩家要完全退出应用再打开**才生效。

注意：这次重建把工作区**所有未提交改动**（含其他会话的）一起打进了桌面版，与 16:57 那次的行为一致。若要只打本任务，得先有一个干净的工作区。

---

## 6. 没做的（明确范围外）

- 一个 action 手动增删多个键（存档结构要变成 `keys[action] = [code]`，要写迁移）。
- 预设方案（§6-6 决定不做）。
- 一键向前的 HUD 提示：目前它没有 HUD 键帽，也没进操作说明页的表格（因为它默认没绑键，行里显示的「未设」只在设置页）。
- 疾跑切换式没有视觉标记（HUD 不显示"疾跑锁着"）。
