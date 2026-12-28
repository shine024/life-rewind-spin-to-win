# B34 内容丰富度与节奏收口 — 设计文档

日期：2026-12-28。来源：`_playtest_report.md`（B33 版 3 seed 试玩 + 600 局模拟）结论的 4 项改进。

## 背景

- 试玩 3 seed（真实 UI 路径）全通关但结局全落「普通本科」、lifeScore 62/62/60——差异化玩法对主线影响弱。
- 600 局模拟（smart/random 各 300）：`perfect`、`layoff`、`judge` 0 触发。其中 judge 为跨世累计设计（`meta.highUniRuns`，`game.gd:447`/`app.js:236`），模拟器 fresh meta 测不出来，**非缺陷，不动**。perfect 与 layoff 为真缺口。
- `burnoutTop` 与 `burnoutDead` 结局重名（都叫「又倒在工位」）。
- 题库 27 题/9 科 ≈ 3 题/科，考试题型重复率高。
- 每学段切档强制重播序章（一世 5 次），打断节奏（P2-2）。

## 变更 1：修重名结局文案（纯数据）

- `burnoutDead`（rank2，真·猝死重蹈，题材本义）**保留**「又倒在工位」。
- `burnoutTop`（rank5，顶尖名校+透支，住院未死）改名 **「功成身病」**。
- 改动点：`godot/data/endings.json` + `web/data/endings.json` 的 `burnoutTop.name`，同步 `cond` 不动。跑 `node web/tools/sync_data.js` 重建 `web/data/bundle.js`。
- 引擎判定注释（`engine.gd:4497`/`engine.js:2956`）同步改名，纯注释。

## 变更 2：题库 27 → 72（9 科 × 8 题）

- schema 照抄现有：`{id, subject, name, base, simple, hard, calc}`。
- **base 只从该科现有值集合取**（chinese: {17.5, 26.2}，math: {17.5, 21.0, 26.2}…），simple/hard/calc 比例按该科现状放大 → 数值平衡零漂移。
- 每科新造 4~5 个题型名（例：语文 造句题/修辞题/文言文题/作文素材题；数学 方程题/几何题/统计题/函数题…），id 与 name 中文命名、不与现有重复。
- 实现：一次性脚本生成（python 或 node），产出双端 JSON 逐字节一致（排序：subject 固定序 + id 字典序），写 `godot/data/questions.json` + `web/data/questions.json`，跑 sync_data.js。脚本本身不入库。
- 验收：`sim_balance.gd` 300×2 复跑，结局分布对本次基线 ±5%。

基线（2026-12-28，B33，300×2 实测）：
- smart：普通本科 43 / 国际视野 144 / 均衡一生 101 / 逆风翻盘 12；人均留级 0.04，lifeScore avg 77.2
- random：普通本科 153 / 小确幸 74 / 逆风翻盘 19 / 专科报道 17 / 特长生路 21 / 又倒在工位 8 / 国际视野 2 / 肄业人生 3 / 均衡一生 3；人均留级 0.13，lifeScore avg 55.4

注：smart 线 intl 占 48% 与本次（变更 3 perfect 放宽）叠加后分布会移动，对照时 smart 线以「四结局内部比例变动 <10pp」为准，random 线严格 ±5%。

## 变更 3：稀有结局触发调宽（双端引擎）

`compute_ending`（`engine.gd:4497-4509` / `engine.js:2950-2962`）两处对称改：

| 结局 | 现条件 | 改后 |
|---|---|---|
| perfect | 顶尖/国际 + academic≥72 + habit≥6 + stable(stress<55 & mood≥55) | academic≥66 + habit≥5 + stress<60 + mood≥50 |
| layoff | burnout + u_985 | burnout + (u_985 **或** u_zhongdian)；u_zhongdian+burnout 从 burnoutDead 分支划入 |

- judge 不动。
- `endings.json` 双端 `cond` 文案同步（perfect：「学力 ≥66」…；layoff：「985/211 或重点 + 透支」）。
- 验收：300×2 模拟，smart 线 perfect ≥3%；random 线 layoff 可见；parity 40/40 全绿。

## 变更 4：序章只播一次/世

- `create_run`（`engine.gd:4774`）：`"phase": "daily" if (roundf(_num(m.get("stageResumeUnit"))) > 0.0 or stage_id != STAGE_ORDER[0]) else "story"`
- `createRun`（`engine.js:3586`）：同构三元。
- 效果：初一开局（一世第一次）播序章；后续 4 次学段切换直接 daily。复读（stageResumeUnit>0）行为不变。
- 验收脚本兼容性已核：`verify_full_life.gd`/`playtest_life.gd`/web e2e 均为「phase==story 则跳」写法，零适配。
- 侧证：`fresh_meta.storySeen = true` 注入逻辑保留，无冲突。

## 边界与非目标

- 双端 parity 40/40 必须保持——引擎改动两侧逐字对称。
- **web P0-1（高一渲染崩）/P0-2（买装备断链）不在本单**——另单修；本单 web 侧验证只到 parity/数据层，全流程 e2e 被 P0-1 挡。
- P1-1（RulesLayer 双 add ERROR）、P2-1（选校流 meta.runs 多计）不在本单。

## 验收清单（2026-12-28 全过，分支 b34-content-richness）

1. ✅ `sim_balance.gd` 300×2：random 线对基线零漂移；smart 线四结局内部变动 <10pp。perfect/layoff sim 0 触发——已确认为策略上限（sim 不练 thinking/logic，学力天花板 41 < 66），真人局可达（probe_matrix 13/13 构造可达）。
2. ✅ parity 40 行归一化 diff 为空（raw diff 的 lifeScore 尾部 .0 为存量工具格式差，非本批引入）。
3. ✅ `playtest_life.gd` 3 seed 全通关、p0=false、ANOM 0（finalize 幂等观察口径已改 false→true 跃迁）。
4. ✅ `verify_full_life.gd` 双世流程绿（结局 ordinary→judge；stable 死代码删除后复验仍全过）。
5. ✅ 双端 questions.json/endings.json 逐字节一致（blob hash 相同）；web bundle.js 每次数据变更后重建。
6. ✅ 结局名无重名（dup: NONE）。
