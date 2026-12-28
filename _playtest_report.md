# B33 版自动深度试玩问题报告（web + Godot 双端）

- 工单：`_wo_playtest.md`（变更 1~3）。任务性质：QA 试玩，**只找问题，不修问题**——游戏本体零改动。
- 驱动：`web/tools/playtest_v1.js`（浏览器真点，playwright-core + 本地 Chrome）与 `godot/tools/playtest_life.gd`（headless，Game 手挂 + main.tscn 实例，UI 信号链照跑）。
- Seed：20261228（正向抽取+用光消耗品+结算周采购）/ 777（少抽多存）/ 31337（弹层都选第二项扰动）。
- 执行日期：2026-12-28。**web 端 3 seed 全部真实跑至 P0 崩点（各 200~480 轮真点击）；godot 端 3 seed 全部完整一世通关。**

---

## P0（崩溃 / 卡死 / 不可通关）

### P0-1 【web·全部 3 seed】高一（senior_y1）日常页渲染必崩——`F.SUBJ_NAMES` 未定义，renderGame 中断，一世不可通关

- **现象**：中考选校（school-pick）→ 下一学段高一开局第一次渲染 `renderGame` 即抛 `Uncaught TypeError: Cannot read properties of undefined (reading 'chinese')`，`render()` 中断，`#screen` 半截（结算/推进主按钮 primary 不存在），游戏**软锁死，无法再推进任何一轮**。3 个 seed 全部在同一位置复现——**web 版当前上线包任何玩家一世都到不了结局**。
- **根因**（代码定位）：`web/app.js:575` 的 `renderSwapRow`（V11 R11-1 高一换课行）：
  ```js
  const fromChips = subjects.map(s => `...${F.SUBJ_NAMES[s] || s}...`)   // L576
  ```
  `SUBJ_NAMES` 是 `app.js` 内部本地常量（`app.js:1183` 定义），**`engine.js` 从未导出**，`F.SUBJ_NAMES` 为 `undefined`，`undefined['chinese']` 抛错。`stageId === 'senior_y1' && phase === 'daily' && !settled` 即渲染 → 高一每个日常周 100% 必现。
- **堆栈**（seed1/2/3 一致，节选）：
  ```
  at <anonymous> (web/app.js:575:151)
  at renderSwapRow (web/app.js:575:31)
  at renderGame (web/app.js:1063:53)
  at render (web/app.js:1815:25)
  at finishStory (web/app.js:1177:4)      ← story-skip 点击链
  at onClick (web/app.js:1850:25)
  ```
- **复现**：`node web/tools/playtest_v1.js 777`（约 4 分钟跑到崩点）；或人工玩：新档一路点到中考选校 → 进高一 → 页面残缺，控制台即见该 TypeError。
- **证据**：stdout `pageerror` 2~6 条/seed（含完整堆栈，见各 seed JSON errorSamples）；截图 `web/tools/shot_playtest_777_stuck.png`、`shot_playtest_20261228_stuck.png`、`shot_playtest_31337_stuck.png`（卡死时页面：run 已是高一日常 round=1，但盘面/主按钮未渲染，序章残页挂在最上层）。
- **双端差异**：godot 端同路径正常（3 世全通，高一学段正常过）——godot 的换课按钮（main_ui.gd `swap_btn`）走 engine.gd 的 `SUBJECTS` 表，无此问题。**web 独有**。
- 附：早期驱动版本跑挂时留下的 `shot_playtest_20261228_crash.png`（07:05）与 `shot_playtest_777_crash.png`（07:50）也记录了同类现场，为过程产物，以最终版 3 张 `_stuck.png` 为准。

### P0-2 【web·seed 20261228】商店购买「背包装备」类必崩——`F.ITEMS[id]` 缺装备条目，购买后 handler 断链，存在扣分回滚风险

- **现象**：商城购买任何一件**背包装备**（书包、错题本、运动套装、平板、错题夹、重摇核心、画板等，属 `F.BAG_EQUIPS` 表，不在 `F.ITEMS`）时，`buyItem` 引擎侧成功（扣积分、入待放置区），随后 buy 分支的 toast 行抛 `Uncaught TypeError: Cannot read properties of undefined (reading 'name')`，点击 handler 就地中断——**其后的 `saveRun(); render()` 不执行**：界面不刷新、本轮购买不落盘（若玩家此后直接关页，购买回滚、积分已扣）。
- **根因**（代码定位）：商店卡片用 `shopDefOf(id) = F.BAG_EQUIPS[id] || F.ITEMS[id]`（`app.js:1522`）渲染——装备与消耗品混卖；而 buy 分支只查 `F.ITEMS[id]`（`app.js:2248`）→ 装备类 `def` 为 `undefined` → `app.js:2255` `${def.name}` 抛错。
- **堆栈**（seed1 实测 4 次，买 4 件装备各崩一次）：
  ```
  at onClick (web/app.js:2254:35)   // 实际语句在 2255 列 35（def.name）
  ```
- **复现**：`node web/tools/playtest_v1.js 20261228`（结算周自动开商城采购，buys=10 其中 4 件为装备 → errors 含 4 条此栈）；或人工：任一日常周结算后开商城 → 买「🎒 书包」等装备类 → F12 控制台即见 TypeError。
- **证据**：seed1 JSON `errorSamples` 前 4 条；`shops=1, buys=10, bagPlaces=3`（说明驱动继续完成了购买与放置，但每次买装备都崩一次）。
- **双端差异**：godot 端商城购买走 `game.gd buy_item`→engine.gd `buy_item`，无此 handler；godot 正常。

### P0-3（工单口径）【web·3 seed】console/pageerror 计数：seed1=6、seed2=2、seed3=2 —— 按工单标准「failed request >0 即 P0 级记录」，pageerror 同理全部计入 P0 级

- 明细即 P0-1 与 P0-2 的堆栈（seed1：4×`ITEMS.name` + 2×`renderSwapRow`；seed2/seed3：2×`renderSwapRow`）。
- failed request：3 seed 均为 0（file:// 无网络请求）。
- **web 结局页断言（工单变更 1）无法执行**：结局页断言/终局截图（shot_playtest_{seed}.png）因 P0-1 阻断未到达——这本身是产出的一部分：**web 版当前不可通关**。godot 端结局断言由 playtest_life.gd 覆盖（见下）。

---

## P1（功能异常）

### P1-1 【godot】RulesLayer 构建重复 add_child——每次启动必刷 11 行引擎 ERROR

- **现象**：`main.tscn` 每次 `_ready`（游戏每次启动，headless 与 GUI、导出 exe 同）在错误日志输出 11 条：
  ```
  ERROR: Can't add child '@Label@295' to '@VBoxContainer@259', already has a parent '@VBoxContainer@259'.
    GDScript backtrace: [0] _rules_section (res://scripts/ui/main_ui.gd:2079) ... [2] _build_static_ui ... [3] _ready
  ```
- **根因**：`main_ui.gd:2078-2079`——`_label()`（L174-179）内部已执行 `parent.add_child(l)`，`_rules_section` 又手动 `vb.add_child(h)`，同节点二次挂载被引擎拒绝。`_build_rules` 共 11 个 section（一~十 + 键盘操作）逐个触发。B33 新增代码。
- **影响**：节点实际已在树（视觉无恙），但引擎 error log 每次启动污染 11 行；导出版同现，线上日志告警会长期刷。
- **复现**：`"D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe" --headless --path godot --script res://tools/playtest_life.gd`（本报告实测输出，stdout 开头连串 ERROR 即是；任何一次正常启动游戏同样输出）。
- **双端差异**：web 规则弹层无此问题。

### P1-2 【web·低概率路径，本次未复现，代码层推断待验证】高考补考未过「接受专科」后疑似卡结果页

- **推断链**：`app.js` `gaokao-fail` 确认框 onOk 只跑 `finalizeRun(G.result); render()`——不设 `ui.endingOpen`；而 `renderResult` 渲染不检查 `ui.resultFinalized`，且 `G.stageAfter` 不变 → 仍渲染 afterAct=`gaokao-fail` 的按钮 → 玩家再点再弹确认、`finalizeRun` 被幂等挡——理论上玩家在「接受专科」后停留在结果页无法跳转专科结局页。
- **godot 对照**：main_ui 的同分支 confirmed → `finalize_stage()` 返回 `ending` → EndingLayer 正常显示（我方 headless 脚本走通该逻辑分支语义）。
- **状态**：3 seed 均未触发高考补考未过（需要「高考挂 → 补考 → 补考再挂」链），列为待验证 P1 候选；建议主会话补一条定向测试（构造 `examType=makeup`、`rank=0`、`stageAfter=ending` 的 result 态真点验证）。

---

## P2（文案 / 显示 / 统计瑕疵）

### P2-1 【godot·3 seed 全中】finalize_stage 非幂等 + UI 选校流双调用 → `meta.runs` 每个选校学段多计 1

- **实测**：playtest_life.gd 记录一世 `finalize_stage` 调用 6 次 > 学段节点 5 次（3 seed 同值）。多出的 1 次来自选校学段的真实 UI 路径：ResultLayer「进入选校」→ finalize（`main_ui.gd:1802`）→ SchoolLayer 选校 → `choose_school → finalize_stage → start_next_run`（`main_ui.gd:1261-1264`）——一次学段收尾被调两次；第二次仍读到未清的 `state.result`，`meta.runs` 再 +1（其余字段同值幂等，无视觉影响）。
- **双端差异**：web `finalizeRun` 有 `ui.resultFinalized` 幂等挡（`app.js:201`），godot `finalize_stage` 无对应保护——同一次玩家操作流下 godot 的 runs 统计比 web 多 1（选校学段）。
- **影响面**：`meta.runs` 参与「V11 R11-5 渐进解锁 runs>=1 全量底栏」等判定，统计口径双端不一致。
- **复现**：godot 跑 playtest_life.gd，stdout `ANOM|<seed>|P2 观察：finalize_stage 调用 6 次 > 学段节点 5 次...`。

### P2-2 【双端·设计现状确认】createRun/create_run 每学段置 phase=story → 每次学段切换重播序章页

- **实测**：`engine.js:3586` `createRun` 无条件 `phase: 'story'`（仅复读 stageResumeUnit>0 例外）；godot engine 同构。玩家每次点「系统重启：开启下一学段」都会再次看到序章页（1 世共 5 次），与叙事文案「每世重播序章」不符；web 端 1 世无自动快进（2 世起 700ms 自动推进），玩家每学段须手动点一次「跳过序章」。本驱动在 web 端逐学段点了 5 次 story-skip 才走完一世流程。
- **建议归属**：若「每学段重播」非设计意图，属 P2 体验打断；若是有意设计，建议文案对齐。

### P2-3 【godot·复现性】gaokao_retry（复读）内部 `start_new_life()` 用时间种子——一世 seed 语义在复读后失效

- `game.gd:542-546`：`gaokao_retry()` → `start_new_life()` 不传 seed → `seed_rng(时间)`。试玩/回归层面：走复读分支的一世其后不可复现。设计上玩家复读用真随机可接受，记录供验收口径参考。

---

## 附带记录（测试工具层缺陷，非游戏本体）

### T-1 【godot tools】`Game.result_next()` 全项目无定义，两截图工具运行必炸

- `_pc_shot.gd:41,65`、`_pc_shot_ending.gd:47,71,87` 调用 `G.result_next()`，`game.gd` 全历史（`git log -S`）无此函数——GDScript 运行时报 nonexistent function、`_initialize` 协程就地中断。
- **实证**：06:04 跑 `_pc_shot_ending.gd` 产出了 `pc_04_ending.png`（L71 之前的循环恰在 stageAfter==ending 时 break 未触雷），但 `pc_04c_ending_layer.png` / `pc_05_epilogue.png` 缺失——脚本死于 L71 `G.result_next()`。B33 提交信息中「04 报告」截图实为 `_pc_shot.gd` 在炸点前抓到的 `pc_04a_result.png`。
- 本工单变更 2 的 `playtest_life.gd` 未重蹈：ResultLayer 等效「继续」按钮用 main_ui 同款 `finalize_stage()` 分流（补考→start_makeup、高考补考未过→gaokao_retry 限一次、否则 finalize→school/ending/next_run）。
- 修复建议（不在本单执行）：给 game.gd 补 `result_next()` 或改两截图脚本调用真实 API。

### T-2 【驱动迭代过程记录】web 驱动前期版本的 4 次自身问题（已修复于最终版，保留说明避免误读历史截图）

1. evaluate 形态 bug：本仓库 playwright-core 的 `evaluate(函数字面量字符串, arg)` 只求值不执行 → 点击全部无效（修为 IIFE 拼串）；
2. 消耗品按钮「库存为 0 时按钮仍 enabled、点击仅 toast」→ 驱动重试振荡（修为每类每局一次）；
3. 开店无去重 → 结算周重复开店（修为每结算周一次 + 崩后兜底关店）;
4. 序章页无处理 → stall（修为 story-skip 最高优先级之一，但弹层 backdrop 优先于它）。
- 注：宿主（本会话后台任务）对后台 node 进程存在 ~40s 后冻结现象（timer 停摆实证），故最终版改为前台单 seed 串行执行；这不是游戏问题，仅影响本报告的执行方式。

### T-3 【godot 噪音】`--script` 模式退出时的 `ObjectDB instances leaked` / `1 resources still in use`

- `verify_full_life.gd` 对照跑同样输出——`--script` 工具模式共性退出噪音，非本批新增问题，不计入游戏缺陷。

---

## 双端总体结论

| 端 | 跑通性 | 一句话结论 |
|---|---|---|
| **godot（headless）** | **3/3 seed 完整一世**（结局：普通本科，lifeScore 62 / 62 / 60；周数 34） | 核心循环健康：体检 0 NaN、0 fx 暴露、0 stuck；遗留 P1-1（RulesLayer 双 add ERROR 刷日志）与 P2-1（选校流 meta.runs 多计）需上线收口 |
| **web（浏览器真点）** | **3/3 seed 真点跑至中考选校后，全部崩于高一开局**（每 seed 200~480 轮真实点击） | **P0-1 高一渲染必崩（一世不可通关）+ P0-2 买装备断链**——已部署的 web 试玩包玩家将在进高一处全员卡死，需优先修复后重跑本驱动复验 |

- godot 端体检（工单指定项）全过：sp/round/stats NaN 0 例；`ui_flags.choice_pending` 选项 label/desc 无内部结构暴露（B33 fx 修复在 godot 端未回归）；phase stuck 守卫 0 触发。
- web 端文本命中扫描：崩点页与选择卡弹层共扫描，`[object`/`NaN`/`undefined`/`{"`/裸英文 key（guess/review/check/nervous/fx）**0 命中**——B33 中文化与 fx 字典修复在已渲染的页面上未回归。
- web 端 3 seed 差异化玩法均真实执行（seed1 draws=4/shops=1/buys=10/bagPlaces=3；seed2 draws=0；seed3 draws=13、弹层第二项）。

## 本机复验命令清单

```bash
# 1) godot 端 3 seed headless 全程跑世（约 2 分钟；P0/退出码 1 会体现在末行 PLAYTEST_SUMMARY）
G=D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe
"$G" --headless --path godot --script res://tools/playtest_life.gd
# 2) web 端浏览器真点（单 seed 一发一前台终端，约 4~8 分钟/seed；跑到高一 P0 崩点后自动产出 JSON）
node web/tools/playtest_v1.js            # 3 seed 全跑（串行）
node web/tools/playtest_v1.js 777        # 单 seed（777 / 20261228 / 31337 均可）
# 3) 对照：godot 既有验收脚本（本报告用于对照 ObjectDB 噪音与单 finalize 模式）
"$G" --headless --path godot --script res://tools/verify_full_life.gd
```

- web 端注意：`playtest_v1.js` 依赖 `web/tools/node_modules/playwright-core` 与本机 Chrome（`C:/Program Files/Google/Chrome/Application/chrome.exe`，同 e2e_v9 约定）；seed = 页内覆写 Math.random（mulberry32，同 sim.js 实现）。
- godot 端注意：脚本会向真实 `user://` 存档目录写入注入的 fresh meta（与既有 verify_full_life.gd 同模式）——测试机的玩家档会被覆盖为干净档，属既有工具链固有行为。

## 产出文件清单（本工单新建，游戏本体零改动）

- `web/tools/playtest_v1.js`（变更 1：web 真点驱动）
- `godot/tools/playtest_life.gd`（变更 2：godot headless 驱动）
- `_playtest_report.md`（变更 3：本报告）
- 截图：`web/tools/shot_playtest_777_stuck.png`、`shot_playtest_20261228_stuck.png`、`shot_playtest_31337_stuck.png`（3 seed 高一崩点现场）；`shot_playtest_20261228_crash.png`、`shot_playtest_777_crash.png`（驱动早期版本过程证据）
- 两端跑完 seed 数：**godot 3/3（全部到结局）；web 3/3（全部真实跑至高一 P0 崩点，无一到结局页——被 P0-1 阻断，非驱动未执行）**
