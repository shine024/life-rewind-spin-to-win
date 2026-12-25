# 《重开人生：转盘逆袭》V9 → Godot 交接任务清单

> 网页母版 V9 已冻结（2026-12-24）。本文件是任务状态单（T1-T10 已全部完成，见下表）；
> **工程交接总入口：`godot/GODOT交接文档.md`**（结构/复现命令/验收快照/剩余工作/铁律）。
> 详细资产映射见 `web/GODOT_HANDOFF.md`，玩法说明见 `项目文件.md`（§3.1 主界面定案），规格见 `满分转盘设定.md`。
> 规则事实来源：`web/engine.js`（VERSION=9）+ `web/data/*.json`。

---

## 一、交接状态

| 项 | 状态 |
| --- | --- |
| 网页母版 | ✅ V9 完成：序章 → 小学低/中/高 → 小升初 → 初一/初二三（期中+中考）→ 高一/高二选科/高三（一模二模+高考）→ 8 结局 |
| 数据配置 | ✅ `web/data/*.json` 13 份（+ `i18n_keys.csv` 占位）；`node tools/sync_data.js` 生成 `bundle.js` |
| 规则引擎 | ✅ `web/engine.js` 纯函数 UMD，Node 可 require，rng 可播种 |
| 平衡 | ✅ `node tools/sim_v9.js 2000` 报告见 `docs/sim_v9_report_2000.txt`（smart 顶尖 ~65%、random 顶尖 ~30% / 留级 0.07/世；random 结局 6 种） |
| e2e | ✅ `node tools/e2e_v9.js` 全流程 0 error；`e2e.js all` / `e2e_actions.js` 回归全绿；390px 溢出 0 |
| Godot T1 | ✅ 工程骨架 + ConfigLoader + 13 JSON 同源，headless 验收全绿（2026-12-24） |
| Godot T2 | ✅ engine.gd 1:1 移植 + Mulberry32 + parity 驱动；**同 seed 20 例×双策略 PARITY PASS 40/40**（2026-12-24） |
| Godot T3-T8 | ✅ 存档/序章+毒舌/主界面 UI/考试/学段流转/选校选科/结局 链路全通（headless 全流程 2 世验收） |
| 主界面定案 | ✅ 2026-12-24：开罗像素+手账风、v7 布局、方法/习惯图标化、演出带方案（见 `项目文件.md §3.1` + `原型/生图/主界面定案_v7_1280x720.png`） |
| T9/T10 | ✅ 平衡对照（parity 40/40 保证分布一致）+ i18n 骨架；UI 全量打磨批待做（拖拽/背包摆放/商城/选校选科/结局页界面/390px） |

---

## 二、交接物清单

| 路径 | 用途 | Godot 侧怎么用 |
| --- | --- | --- |
| `web/engine.js` | 规则层（VERSION=9） | 逐函数移植为 GDScript `RefCounted` 单例；详见 `GODOT_HANDOFF.md §2` |
| `web/data/*.json` | 配置层（13 份） | 直接作为 `res://data/*.json` 加载；字段即逻辑，无需改写 |
| `web/data/i18n_keys.csv` | i18n 键占位（17 条） | 接入 Godot `Translation`；其余文案按 `data/*.json` name/desc 抽取 |
| `web/app.js` | 界面交互参考 | 序章/选校/选科/结局页/盘面交互流参考；非逻辑源 |
| `web/style.css` | 手账+像素占位风参考 | 视觉参考 |
| `web/GODOT_HANDOFF.md` | 详细交接清单 | data/engine/规则/时间轴/布局/i18n/save schema/平衡杠杆 |
| `docs/sim_v9_report_2000.txt` | 平衡基线 | Godot 版同 seed 对照 |
| `项目文件.md` | 1.0 实现版设定/机制/数据关系 | 玩法总览 |
| `满分转盘设定.md` | V9 原始规格 | 需求验收依据 |
| `web/tools/sim_v9.js` / `sim.js` | 模拟脚本 | 对照测试的 oracle |
| `web/tools/e2e_v9.js` | 全流程 e2e | 验收对应用例 |

---

## 三、Godot 移植任务清单（按序执行）

### T1 工程骨架 + 数据加载 ✅（2026-12-24）
- **输入**：`web/data/*.json`、`web/GODOT_HANDOFF.md §1`
- **产出**：`godot/project.godot` + `godot/data/`（13 JSON 字节级同源）+ `scripts/config_loader.gd`（自动扫描）+ autoload Config + `tools/verify_config.gd`
- **验收**：headless 8 项计数全过（subjects 9 / methods 10 / logics 10 / habits 9 / equips 18 / endings 8 / questions 27 / stages.order 8）+ web/data 13 份字节一致 + VERSION=9 ✓

### T2 规则引擎移植 ✅（2026-12-24，PARITY PASS 40/40）
- **输入**：`web/engine.js`
- **产出**：`godot/scripts/engine.gd`（~3500 行 1:1 移植，§2 全部导出函数语义同名）+ `scripts/rng.gd`（Mulberry32 逐位一致）+ `scripts/parity.gd`（sim.js 策略 + sim_v9.js playLife 驱动移植）
- **随机**：Mulberry32 移植完成，rng 以 Callable 注入
- **验收**：同 seed 20 例（5000+i×91）× smart/random 双策略：学段档位序列 + 结局 + lifeScore 与 Node oracle 逐行 diff=0（`node godot/tools/parity_dump.js 20` vs `Godot --headless --script res://tools/parity_dump.gd -- 20`）✓

### T3 存档（save schema）✅（2026-12-25）
- **输入**：`GODOT_HANDOFF.md §3`
- **产出**：`godot/scripts/save_manager.gd`（schema 逐条对齐 app.js loadMeta/saveRun/loadRun：字段级清洗/钳制/version 校验/result 不存档）+ `tools/verify_save.gd`
- **验收**：headless 全绿——meta 脏数据清洗（未知 hobby/habit/装备滤除、lv/prep/equipSlots/bag.level 钳制）、run 往返（sp/round/stageId/settled 一致）+ **读档续玩第 3 周→第 4 周**、phase=result 拒存、clear_run ✓

### T4 序章 + 毒舌系统 ✅（2026-12-25）
- **输入**：`data/story.json`（3 幕 13 beats）、`data/system_lines.json`（11 触发 ×3）
- **产出**：`scripts/game.gd`（story_advance/story_skip/finish_story + sys_line_shown 信号 + handle_events 分发）+ `scripts/ui/main_ui.gd` 序章覆盖层（beats 逐条推进/跳过/幕指示）
- **验收**：headless 14 beats 推进 → 进入小学低第 1 周；毒舌信号（questOffer/questDone/stressHigh/moodLow/retained/highScore/buyItem…）在 UI 流程触发 ✓

### T5 日常周（5×5 盘面 / 顶栏 / 督导台 / 底部抽屉）✅ 基础版（2026-12-25）
- **输入**：`项目文件.md §3.1 主界面定案`（v7 布局/图标化/演出带/机制语义）
- **产出**：`scripts/ui/main_ui.gd`（v7 布局骨架：顶栏 76px 督导终端含方法/习惯图标条、左 484×484 轮盘、右督导台含工单/毒舌/考试进度条/流水、底部抽屉含抽取/商城/技能入口/重摇/结算/下一周、演出带浮层）+ `scripts/ui/board_cell.gd`（课时/玩耍/行为/题目四态渲染）+ `scenes/main.tscn` + `scripts/game.gd`（settle/next/draw/reroll/accept/reject/buy 全操作）
- **验收**：headless 全流程——序章→盘面 25 格（中央 6 课时+3 玩耍）→接任务→结算（演出带事件≥1）→毒舌气泡→第 1→2 周流转→存档往返 ✓（拖拽落位/背包摆放/商城完整界面属 T5 打磨项，随正式像素素材一起做）

### T6 考试（日常考试局 + 6 周爬坡 + 高考 6 科）✅ 引擎层（2026-12-25）
- **输入**：`engine.js` `startExam/spinExamBoard/computeExamRound/applyExam`
- **产出**：engine.gd 考试全链（9 题/答题行为/封顶 1000/难度爬坡 0.5→1.0/考前休整/模考黑马失利/元认知首周复盘）+ main_ui 右栏考试进度条（科目分/满分 ✓/总分/答题数）
- **验收**：parity 40/40 含全部考试路径（smart 策略打满高考 6 局）；headless 全流程 2 世到结局均途经全部考试节点 ✓（单题明细 tooltip 属 UI 打磨项）

### T7 学段流转 + 选校 + 选科 ✅（2026-12-25）
- **产出**：game.gd `finalize_stage()`（对齐 app.js finalizeRun：hobbies 并入/endStage 继承/槽位成长/留级 stageId 不动/ending 记 endings+newLifeReset）+ `choose_school/school_options/set_track/start_next_run`
- **验收**：headless 全流程 2 世——8 学段全序列（primary_low→…→senior_y3）、小升初选 j_zhongdian、中考选 s_putong、高二选科物化生、留级重修后 meta 保留、结局后 life+1 stageId 归零 ✓

### T8 结局页 ✅ 引擎层（2026-12-25）
- **产出**：engine.gd `compute_ending/compute_life_score/compute_academic`（8 条判定优先序）+ game.gd endings 记录/lastEnding/next-life
- **验收**：全流程 2 世均产出结局（ordinary×2，random 策略可触发 relapse/perfect 等其余 6 条——见 parity 报告分布）；结局正文/简图/前世对照/历世列表 UI 属 T5 同批打磨

### T9 平衡对照 + 全流程验收 ✅ 核心项（2026-12-25）
- **验收**：
  - 同 seed 20 例 Godot vs Node 学段档位/结局一致 → **PARITY PASS 40/40** ✓
  - Godot 版 sim_balance.gd（同 seeds 5000+i×91，与 Node 逐 seed 一致故分布必然一致；100 局 smart 对照 Node：满分 58/顶尖 67/留级 0.00/lifeScore 84.2）
  - 全流程 0 报错（verify_full_life 2 世全学段）✓；390px 适配与 2000 局全量分布快照留正式 UI 批

### T10 i18n ✅ 骨架（2026-12-25）
- **产出**：`godot/i18n/translations.csv`（17 key × zh/en 骨架，en 占位=key）+ project.godot translation 注册；剩余中文按 data/*.json name/desc 抽 key 随 UI 全量批

## V10 内容修订（2026-12-25）
- [x] 去小学三学段，开局直接初一（划片普通初中，无小升初选校）——stages/tiers 数据 + 引擎 junior 链删除（a547372/2359961/4ebf6ea/f42c27f）
- [x] 序章第四幕"醒来"：墙上 LED 电子钟 2001-09-03 06:58（web .led-clock 4d0d0eb + godot RichTextLabel 2561d00）
- [x] 2001 年代审计：AI学习机→系统植入记忆卡（source:system 不落地）、错题打印机→错题活页夹；全部装备标 source（ac371c5）
- [x] 经典学习内容：装备《怎样解题》/《新概念英语》/黄冈密卷/自制记忆卡片（Leitner）+ 方法 Polya 解题四步法（ac371c5/4ebf6ea/f42c27f）
- [x] 验收全面更新：verify_config 11/22/5、序章 19 beats、学段 5×2 断言；parity 40/40 重跑全等；T9 平衡 V10 新基线（smart 普通本科 83/重蹈覆辙 17）（a547372/64fdca6/745da28）

## V10.2 内容大扩充（2026-12-25）
- [x] 周事件 10→20（A 温和批 14）+ EXTRA 4→22（B 年代 8 / C 同学 5 / D 家庭 5）+ EXTRA_NEG +1（父母吵架）；eraNow 日历插值层（初一 2001-09 → 高考 2007-06）+ eraFlags 一次性事件门 + sarsWeeks 两周停课 + lastTierRank 签字门 + 同学名池 8（5daad70…699088d + d8bfe79）
- [x] 任务 8→16（挑战 3/周常 3/警告 2，mood/stress penalty + expEngMult/stamina 奖励链）+ 4 个新 summary 统计键（negPlacedCount/posNeighborCount/engAdjCount/playCells）（d8bfe79）
- [x] godot 镜像全量同步（ed155f3）：事件表/QUESTS/era 层/四局内字段链（default_meta/apply_meta_to_state/create_run/end_stage/new_life_reset/sanitize_meta/finalize_stage）+ verify_content 内容验收（16 任务/42 周事件池/8 名池/5 学段 era 映射）
- [x] parity 40/40 重跑全等 + T9 平衡新基线 godot 与 web 逐项全等（smart 普通本科 80/重蹈覆辙 20/留级 0.79）；parity 归一化 diff 工具入库（22fbab6）

## R1-R4 完善批（2026-12-25 晚）
- [x] 家庭物品 9 件获得链 + 兜底首触减半 + buy_item 实装（web 98448e6 / godot be166b9；parity 40/40）
- [x] P0 UI 批 2：商城/背包面板 + 拖拽 + 摇盘动画 + 演出队列（a225a07；verify_ui_flow 12 PASS）
- [x] 同学名池接演出文案（R4）

---

## 四、已知留待项（网页母版未收口，Godot 可按需补）

1. `items.json.family` 9 件家庭/社会物品已备数据，事件来源（压岁钱/学区房/父母的期望/同学关系/游戏机）尚未接线 → Godot 可补事件触发（`meta.houseOwned` 通道已预留，学区房 -10% 选校门槛已生效）。
2. 家庭变故「每世系统兜底一次」标记未实装（现为 4% 条件周事件，纯扣压力/积分）。
3. `behaviors.json` / `events.json` / `tasks.json` 目前内嵌在 `engine.js`（未拆成独立 json）；Godot 移植时可选择对接 `GODOT_HANDOFF.md §1` 的内嵌索引或拆出。
4. 装备「同类最多 2 件」按 id 精确计（升级装如 `book`/`bookset` 视为不同物品）。
5. 元认知复盘「每场重算 1 题」简化为考试首周触发一次。

---

## 五、交接缺省约定

- 数值冻结：所有数值以 `web/data/*.json` 当前内容 + `engine.js` 当前常量为准（`docs/sim_v9_report_2000.txt` 为基线快照）。
- 改动任何 `data/*.json` 后须 `node tools/sync_data.js` 重新生成 `bundle.js` 再跑 `e2e_v9.js`。
- 交接完毕后网页侧冻结，Godot 侧如发现数值偏差以网页 `engine.js` 为 oracle 并同步回写 `data/*.json`。
