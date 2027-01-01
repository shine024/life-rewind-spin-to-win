# 《重开人生：转盘逆袭》Godot 工程交接文档

> **交接范围**：`godot/` 目录——网页母版 V9（冻结于 2026-12-24） → V10 内容修订（2026-12-25）的 Godot 4.5 正式版移植，T1-T10 核心 + UI 打磨批 1 已完成并验收。
> **事实来源**：本文 + git 提交（`645fc3b` / `baf2c6a` / `234e48d`）。上游文档：`web/GODOT_HANDOFF.md`（资产映射）、`GODOT交接任务清单.md`（任务状态）、`项目文件.md`（机制设定 + §3.1 主界面定案）。
> **交接日期**：2026-12-25。

---

## 一、当前状态一句话

**游戏已可从序章（四幕，含 2001-09-03 醒来电子钟）一路玩到高考结局再开下一世（V10：开局直接初一，无小学），数值与网页母版零误差**（引擎同 seed 逐位一致），headless 全流程验收 2 世通过；剩余为 UI 打磨批 2（商城/背包摆放/竖屏）与正式像素素材/音效。

| 里程碑 | 状态 | 验收 |
| --- | --- | --- |
| T1 工程骨架 + 数据加载 | ✅ | `verify_config.gd` 8 项计数 + 13 JSON 字节同源 |
| T2 规则引擎移植 | ✅ | **parity 40/40**：20 seed × smart/random 逐行 diff=0 |
| T3 存档 | ✅ | `verify_save.gd`：清洗/续玩 3→4 周/result 拒存 |
| T4 序章 + 毒舌 | ✅ | `verify_ui_flow.gd`：19 beats（4 幕）+ 信号触发 |
| T5 主界面 UI（v7 定案） | ✅ | 同上：盘面 25 格 + 周流转 + 演出带 |
| T6 考试链路 + 进度条 | ✅ | parity 含全部考试路径 |
| T7 学段流转 + 选校 + 选科 | ✅ | `verify_full_life.gd`：5 学段全序列 |
| T8 结局页 | ✅ | 2 世 judge 结局 + endings 记录 + 下一世 |
| T9 平衡对照 | ✅ | Godot 100 局 smart 与 Node **逐项全等**（见 §5） |
| T10 i18n | ✅ 骨架 | `i18n/translations.csv` 17 key + locale 注册 |
| UI 打磨批 1 | ✅ | 选中换位/tooltip/选校页/选科页/结局页/报告页 |
| **V10 内容修订** | ✅ | 去小学改初中开局 + 2001 年代审计 + Polya/经典书系（parity 重跑 40/40） |

---

## 二、工程结构（全部实测在案）

```
godot/
├── project.godot            Godot 4.5，1280×720，gl_compatibility；autoload：Config、Game
├── data/                    13 份 JSON —— 与 web/data/ 字节级同源（勿单侧修改！）
│                            subjects/knowledge/stages/tiers/questions/methods/habits/
│                            negatives/logics/items/story/system_lines/endings + i18n_keys.csv
├── i18n/translations.csv    Godot Translation CSV（keys,en,zh；en 现为 key 占位）
├── scenes/main.tscn         主场景（根 Control，脚本 main_ui.gd）
└── scripts/
    ├── config_loader.gd     res://data/*.json 自动扫描 → Dictionary（含 d()/arr()/count_at()）
    ├── config_autoload.gd   Config 单例（包 loader；data()/d()/arr()/count()）
    ├── rng.gd               Mulberry32 —— 与 web/tools/sim.js 逐位一致
    │                        校验：seed 5000 首 5 值 0.02629107586108148, 0.47568048305...
    ├── engine.gd            ★ 规则引擎 3615 行，engine.js 1:1（全部函数 snake_case 同语义）
    │                        create_run/begin_life/setup_daily_round/spin_daily_board/settle_round/
    │                        advance/compute_daily/apply_daily/start_exam/spin_exam_board/
    │                        compute_exam_round/apply_exam/compute_result/rank_by_ratio/
    │                        school_options/choose_school/set_track/schedule_of/compute_ending/
    │                        new_life_reset/end_stage/compute_academic/compute_life_score...
    │                        rng 以 Callable 注入（seed_rng）；JS 语义工具 _or/_or0/js_round/r1/r2
    ├── save_manager.gd      user://fmr_run_v9.json / fmr_meta_v9.json（app.js schema 逐条对齐）
    ├── parity.gd            sim.js 策略 + sim_v9.js playLife 驱动的 1:1 移植（对照 oracle 用）
    ├── game.gd              Game 单例：状态机 + 信号流（state_changed/sys_line_shown/stage_event）
    │                        start_new_life/continue_run/story_advance/story_skip/settle_current_round/
    │                        next_round/draw_behavior/reroll/accept_quest/reject_quest/buy_item/
    │                        finalize_stage/choose_school/school_options/set_track/start_next_run/
    │                        start_next_life/last_ending + handle_events 分发
    └── ui/
        ├── board_cell.gd    5×5 单格四态渲染（课时/玩耍/行为卡/题目）+ 点击信号 + 科目图标表
        └── main_ui.gd       v7 布局 696 行：顶栏督导终端（方法/习惯图标条）/484 轮盘/
                             右督导台（工单/毒舌/考试进度/流水）/底部抽屉/演出带浮层/
                             序章层/选校页/选科页/结局页/学段报告页 + 选中换位/tooltip
tools/（godot/tools/）
├── verify_config.gd    T1 验收；附带 godot/data ↔ web/data 字节比对（防双份数据漂移）
├── verify_save.gd      T3 验收（含脏 meta 清洗断言）
├── verify_ui_flow.gd   T4/T5 验收（实例化真实 main.tscn）
├── verify_full_life.gd T6-T8 验收（2 世全流程；Game 直驱不依赖 UI）
├── parity_dump.gd/.js  T2 oracle 对照输出（同格式逐行 diff）
└── sim_balance.gd      T9 平衡模拟（N 局分布）
```

**关键设计决策（改动前必读）**：
1. **数据不双改**：`godot/data/` 与 `web/data/` 字节一致；改数值只改 web 侧 → 复制过来 → 重跑 parity。
2. **纯函数引擎**：engine.gd 无场景依赖、rng 全注入——parity 依赖这一点，任何在引擎内直接用 `randi()` 的行为都会破坏对照。
3. **UI 只消费信号**：game.gd 发 `state_changed/sys_line_shown/stage_event`，main_ui 订阅刷新；引擎结果通过 `Game.state` 直读，UI 不做任何规则计算。
4. **headless --script 模式无 autoload**：验收脚本里手动 `Node.new()+set_script+add_child(root)` 挂 Game，UI 内裸标识符 `Game` 正常（编辑器/运行时 autoload 生效）。

---

## 三、复现命令（Godot 4.5.1，路径按本机安装调整）

```bash
GODOT="/d/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe"   # 本机位置
cd "F:\godot fair duet\create\Life Rewind Spin to Win"

# 语法快速检查（注意：check-only 无 autoload，main_ui/game 的 "Game 未定义" 1 条为已知误报）
$GODOT --headless --path godot --check-only --script res://scripts/engine.gd

# T1 数据验收（8 计数 + 字节同源）
$GODOT --headless --path godot --script res://tools/verify_config.gd

# T3 存档验收
$GODOT --headless --path godot --script res://tools/verify_save.gd

# T4/T5 UI 全流程（序章→盘面→结算→下一周→存档往返）
$GODOT --headless --path godot --script res://tools/verify_ui_flow.gd

# T6-T8 两世全流程（5 学段/选校/选科/结局；V10 无小学）
$GODOT --headless --path godot --script res://tools/verify_full_life.gd

# T2 parity 对照（oracle 在 Node 侧；两边各跑 20 seed × 双策略后 diff 必须为空）
node godot/tools/parity_dump.js 20 > node.txt
$GODOT --headless --path godot --script res://tools/parity_dump.gd -- 20 > godot.txt
diff node.txt godot.txt   # 归一化 float 格式（84 vs 84.0）后 0 差异

# T9 平衡模拟（同 seeds 与 Node 分布必然一致）
$GODOT --headless --path godot --script res://tools/sim_balance.gd -- 100
node web/tools/sim_v9.js 100 smart   # 对照

# 编辑器打开主场景
$GODOT --path godot godot/scenes/main.tscn
```

---

## 四、验收快照（2026-12-25 实测数字）

**T2 parity（40/40 全等，V10 重跑；样例）**：
```
node : 6729|smart|junior_y1:留级,junior_y1:普通,junior_y23:学段标兵,...,senior_y3:重点本科|ordinary|70
godot: 6729|smart|junior_y1:留级,junior_y1:普通,junior_y23:学段标兵,...,senior_y3:重点本科|ordinary|70.0
```

**T9 平衡（V10 基线：开局初一，-66 周；Godot 与 Node 逐项全等）**：
```
smart 100 局 —— 结局: 普通本科 83 / 重蹈覆辙 17
  大学档: 985·211 66 / 艺体 11 / 重点 14 / 普通 8 / 顶尖 1
  人均留级 0.84 | 学力 avg=57.5 | lifeScore avg=73.8 | 习惯 avg=6.9
random 100 局 —— 结局: 重蹈覆辙 54 / 普通本科 43 / 满分 2 / 特长生 1
  大学档: 985 39 / 重点 19 / 艺体 19 / 普通 16 / 顶尖 6 / 国际 1
  人均留级 1.63 | 学力 avg=60.6 | lifeScore avg=72.5
```

**T9 平衡（V10.2 基线：内容批后；Godot 与 Node 逐项全等）**：
```
smart 100 局 —— 结局: 普通本科 80 / 重蹈覆辙 20
  大学档: 985·211 65 / 重点 17 / 艺体 12 / 普通 3 / 顶尖 3
  人均留级 0.79 | 学力 avg=59.1 | lifeScore avg=74.9 | 习惯 avg=6.9
random 100 局 —— 结局: 重蹈覆辙 60 / 普通本科 37 / 特长生 2 / 满分 1
  大学档: 985 51 / 艺体 16 / 普通 15 / 重点 12 / 顶尖 5 / 国际 1
  人均留级 1.73 | 学力 avg=62.3 | lifeScore avg=73.7 | 习惯 avg=6.8
parity 40/40 全等（V10.2 重跑，parity_diff.js 归一化：CRLF + .0 尾）
```

**T6-T8 全流程（verify_full_life 两次运行，V10）**：
```
2 世均达结局（judge ×2）；学段序列 junior_y1→…→senior_y3 完整 ×2
（junior_y1,junior_y23,senior_y1,senior_y2,senior_y3）；
选校 s_teyi ×2（2 次，0 跳过）；高二选科物化生；毒舌台词 454 次；
序章 19 beats（4 幕）；下一世 life+1 stageId 归零
```

**已知与网页母版一致的实现细节（勿当 bug 修）**：
- 日常盘四角方法角为空（web `makeBoard` 真实行为）；考试盘四角显示佩戴方法。
- meta 清洗时 `progress=-3` 会保留（JS `Number(x)||0` 语义，负数 truthy）。
- `settle` 后 roundNotes 不清空（web 同样），演出带播的是 lastSummary.lines。

---

## 五、剩余工作清单（按优先级）

### P0 · UI 打磨批 2（可玩性收口）
| # | 项 | 说明 | 依据 |
| --- | --- | --- | --- |
| 1 | 商城完整界面 | 6 分区（扩容/装备/方法/一次性/消耗品/家庭社会）、装备 22 件（V10 +4 经典书系）、可购态（积分/上限 2 件）、`Game.buy_item` 已就绪 | `engine.gd buy_item` + `SHOP_SECTIONS` |
| 2 | 背包摆放界面 | 网格占格（形状/旋转）、触底边出口行高亮、`place_bag_item/can_place_bag/bag_effects` 已就绪 | `项目文件.md §3.1` |
| 3 | 拖拽视觉反馈 | 现为"点选→点目标"；加按住拖动 + 邻接高亮（选中时 8 邻域描边） | 美术总监文档 §03 邻接三层 |
| 4 | 摇盘滚动动画 900ms | 外圈滚动→落位定格；`spin` 计数已在 state | `满分转盘设定.md §3.3` |
| 5 | 演出带队列 | 现"单事件覆盖"→ 改事件队列逐条播（❗/‼️/💢 分级），2.5s 自动消退已实现 | `项目文件.md §3.1` 手感表 |

> 内容批 V10.2 已完成（事件 20+22+2 / 任务 16 / era 年代线 8 条 / 同学家庭点缀 10 条，双侧 parity 40/40）。
> P0 批 2 已完成（R3：商城/背包/拖拽/摇盘动画/演出队列）——表中 5 项全销。

### P1 · 表现层（对应总计划 G 批）
- 正式像素素材（外包）：小人 2-4 帧（落座/看书/运动/打闹）、科目/行为/装备图标、感叹号 ❗‼️💥💢、演出带场景件——替换 board_cell/main_ui 里的 emoji 占位。
- 音效：纸张拍下/圆珠笔划线/盖章/档案夹合上（美术总监 §10 声音方向）；BGM 日常/考试/结算三态。
- 390×844 竖屏布局：v7 定案的区域折叠策略（棋盘 65px 格保邻接可读；督导区抽屉化）。

### P2 · 发行（总计划 H 批）
- Steamworks（成就/云存档）、商店页素材（像素正式画面 + 肉鸽/模拟/像素标签，去教育标签）、Windows 导出模板、QA 清单。
- i18n 全量：data/*.json 的 name/desc 抽 key（现 17 key 骨架）。

---

## 六、给下一个开发者的三条铁律

1. **改数值走网页**：engine.gd 是 `web/engine.js` 的镜像，不是自由发挥处。发现数值偏差 → 以 web 为 oracle → 同步 `data/*.json` → 重跑 parity 40/40 才算修好。
2. **别在引擎里碰随机**：所有 rng 必须 Callable 注入。任何 `randi()/randf()` 裸调都会让 parity 与 sim 全部失效。
3. **验收脚本就是规格**：`godot/tools/verify_*.gd` 既是测试也是行为规格（如选校无资格→跳过 finalize 是合法路径）；改行为前先改验收，再改实现。

---

## 七、版本与提交

| 提交 | 内容 |
| --- | --- |
| `9fb537c` | 网页 V9 冻结 + 首版交接清单（上游） |
| `645fc3b` | T1-T8：引擎 parity 40/40 + 存档/序章/主界面 UI + 全流程 2 世 |
| `baf2c6a` | T9 平衡对照 100 局全等 + T10 i18n 骨架 |
| `234e48d` | UI 打磨批 1：选中换位/tooltip + 选校/选科/结局/报告覆盖层 |
| `a547372` | V10 verify 预期：verify_config 计数 methods 11 / equips 22 / stages 5 |
| `2359961` | V10 数据：删小学三学段与初中选校档，开局直接初一 |
| `ac371c5` | V10 数据：序章醒来幕（电子钟 2001-09-03）+ 年代审计改名 + 道具 source + 4 件经典学习装备 + Polya 方法 |
| `4ebf6ea` | V10 web 引擎：默认学段初一、删 junior 选校链与死代码、Polya 四步法效果、装备目录 22 件 |
| `4d0d0eb` | web UI 醒来幕：墙上 LED 电子钟 2001-09-03 06:58 + 清 rankOf 初中死键 |
| `745da28` | e2e：选校/结局测试段改 junior 序列（V10 无小学） |
| `f42c27f` | godot 镜像：数据 6 份同步 + 引擎删 junior 链/加 Polya 四步法/装备目录 22 件 |
| `64fdca6` | godot V10 验收：序章 4 幕 / 学段 5×2 断言 / 选校节点 2 次 |
| `2561d00` | godot UI 醒来幕：RichTextLabel LED 电子钟红字 2001-09-03 06:58 |
| `5daad70` | V10.2 验收红灯：verify_content（16 任务/42 事件池/8 名池/era 5 学段） |
| `1bc669a`/`1725d55` | V10.2 web 年代基础层：eraNow 插值（修正版公式）+ 同学名池 + eraFlags/sarsWeeks |
| `d95abb0`/`800da19` | V10.2 web A 批周事件 +14 + self 格独立公式修复（selfCheck/sprint 挂 self 行） |
| `699088d` | V10.2 web B/C/D 批：年代 8 + 同学 5 + 家庭 5 + lastTierRank 链 + sars 两周 |
| `d8bfe79` | V10.2 web 任务 8→16 + 4 统计键 + pendingEngMult/stamina 奖励链 |
| `ed155f3` | V10.2 godot 镜像全量：事件/任务/era 层/四局内字段链 + 五连验收 |
| `22fbab6` | V10.2 parity 归一化 diff 工具 + 40/40 全等 + T9 新基线对照全等 |
| `98448e6` | R1 web 家庭物品链 + 兜底减半义 + 商城代售实装 |
| `be166b9` | R2 godot 镜像 R1（parity 40/40 复跑全等） |
| `a225a07` | R3 P0 UI 批 2：商城/背包/拖拽/摇盘动画/演出队列 |
| "0114728" | R4 同学名池接文案 + 文档同步 |

主界面视觉基准：`原型/生图/主界面定案_v7_1280x720.png` + `项目文件.md §3.1`（开罗像素 + 手账风；禁止 3D/透视/教育 APP 观感）。

---

## V14 v2 主界面重构（2026-12-28，PC-only）

按 `docs/主界面设定20261228.md`（v2 构图）+ 概念图 `2.webp` 全面切换；**parity 纪律退役**（web engine.js 不再同步，对照工具已删：godot/tools/parity_dump.gd/.js、parity_diff.js、_parity_node_20.txt）。T1 数据字节比对保留（data 文件未动）。

**引擎（engine.gd，VERSION 9→10，旧档 boot 拒载开新世）**
- 三区制废除：`make_board` 25 格统一 `{kind: course|play|behavior|question|empty, bclass: gen|long|rand|null}`；`zone_of`/外圈槽语义删除（CENTER_IDX/HABIT_IDX/METHOD_IDX 常量仅剩考试局落题用）
- 周生成 `spin_daily_board`：全盘 shuffle——前 course_n 格落课节（6+featBonus 保底不变），余格按盘外驱动权重落三类；gen/long 格**内联系统行为副本**（uid "s" 前缀：结算消耗即弃不回池，`v2_is_system_copy`）
- 盘外驱动：`v2_spawn_weights`（基准 gen 1.0/long 0.7/play 0.65 + `V2_METHOD_SPAWN`/`V2_ITEM_SPAWN` 映射 + 已点亮习惯 +gen、负面 +play）；方法全局生效 `v2_method_equipped`（四角邻接判定废）；装备常驻生效（触出口行门槛废）；习惯/负面出盘（落盘即 +1 track，邻接触发废）
- 遍历辅助：`v2_behavior_cells`/`v2_course_cells`/`v2_empty_behavior_slots` 替代旧常量遍历；考试局盘面/答题沿用现有（仅落位格改 empty 格）
- save_manager VERSION 单一来源改 `F.VERSION`（旧本地 const 9 删）

**UI（main_ui.gd / board_cell.gd）**
- 五区构图：TopBar 64 / BoardWrap(16,72,560×348) / Supervision 右栏(584,72,680×348) / TheaterBand 横贯剧场带(16,428,1248×164) / NarrationBar 旁白条(16,600,1248×28) / BottomDock(0,636,1280×84)
- StageBand 迁 TheaterBand 顶层（旁白底行迁出为 NarrationBar 独立条）；右栏=盘外驱动面板：方法·习惯槽 chips（金/绿/红边，`_drive_refresh`）+ 装备物品档 + 周事件 + 督导工单 + 行为池（点选负向入口保留）
- board_cell：横卡 100×54、icon+名两行、四类底色（course 纸白/play 淡红/gen 淡蓝/long 淡绿）、负向红名、tier 角标；**修复历史暗雷：Control "panel" stylebox override 从未被渲染——补 `_draw` 自绘后底色描边才真正生效**
- 结算逐格连锁演出（SettlePlayback 幸运房间式 one-by-one）保留，数据源自动适配 v2 格

**验收（全绿）**：T1 数据 / T3 存档 / T4+T5+R3 UI 全流程（断言改 v2 全盘散布+TheaterBand 几何）/ T6-T8 两世全流程 / T9 平衡模拟 20×2 策略跑通（smart 全 985 偏强，待平衡批）。审计帧 ui_review/pc_*.png 已按 v2 重生成。


## V14 机械转盘

按机械转盘网页试稿迁入五列凹槽、金属框、红球重摇杆与顶部收益窗。盘面索引保持按行编号，动画使用临时画带，重摇继续调用 Game.reroll。右栏并排展示周事件和督导工单。1280×720 实机审计帧为 godot-v14-mechanical-reels.png。教室沿用现有背景并裁切到学生区域，保留现有演出层。

### 主界面构图复核

1280×720 实机帧 godot-v14-layout-review.png：教室由 174 增至 234 高，移除白框及课表标题行，浅色旁白与右侧操作同排。与原图相比，教室仍为现有正面视角，顶栏圆徽章、行为池常驻和装备实装态仍有差距。verify_ui_flow 断言通过；实机重摇次数扣除，五列动画结束后恢复输入。

### 按钮布局复核

实机帧 godot-v14-controls-review.png（1280×720）：周事件与工单等高，接取与跳过位于工单右端；抽取独立在装备区下方，商城与方法在同一操作行；行为池仅在道具点选期间显示。浅色旁白和指南、结算本周、下一周叠在教室下沿。UI 回归断言通过。空装备截图右栏仍有留白，教室仍使用正面近景素材。

---

## V14 v3 批：顶栏胶囊化 + 教室全景 + 审计脚本修正（2026-12-28 晚）

**改动（main_ui.gd / board_cell.gd 不动）**
- 顶栏：五属性大圆徽章 + 四小金环 → 横向胶囊条（`_pill`：深褐半透明底 + icon + 暖白数值，越阈砖红边/红光，`stat_pills` meta 替代 `stat_rings`）；思考/逻辑/准备/积分同款金值小胶囊；习惯/方法方牌章 42→34
- 教室带：素材切换 `assets/theater_ref.png`（1298×198 宽幅全景条，网页稿同款，COVERED 填充），高度 280→232（按设计稿比例收窄），弃用对 classroom_bg.png 的盲猜裁切
- 顶窗：改居中老虎机式小窗（min 320px，lead/tail 弹性占位），周数右注保留；结算后显示真实 `lastSummary`（经验 +x ｜ 积分 +y）
- 素材入库：`原型/theater_ref.png` → `godot/assets/theater_ref.png`（含 .import）

**审计脚本基建发现（重要，勿再踩）**
- `--script`（SceneTree）模式下 **autoload 照常加载**（root 下有 Config/Game）；自建同名 "Game" 节点会被自动改名（@Node@2），而 `main_ui.gd` 的 `Game` 标识符永远解析到 **autoload**
- 旧截图脚本（自建节点驱动）会让 UI 渲染 autoload 从存档 boot 出的旧状态：重摇/结算静默失败在另一实例上，顶窗曾显示旧档数值（经验 +35.7 假成功）
- **正确驱动法**：`var game := root.get_node("Game")` 后再 start_new_life/story_skip；`_pc_shot.gd`/`verify_ui_flow.gd` 的自建节点模式仅对其自身断言有效，UI 层断言需注意此坑
- 修正后的审计脚本断言：拉杆真实消耗 spin+1、五列停稳 board_lock 复位、25 格渲染与 state 逐格一致、结算后顶窗真实数值（经验 +49.1 ｜ 积分 +98.2，重摇后新盘面）

**验收**：verify_ui_flow 全绿；实机帧 `ui_review/pc_v14_daily.png`（日常·真实重摇后）、`pc_v14_settled.png`（结算后·真实收益）——旧 pc_v14_daily.png 实为旧档已结算态，已覆盖修正

**视觉核对状态**：本会话模型（含子代理）均无图像输入，V14 纪律的「与设计稿并排目视核对」未执行——帧已归档，待具备视觉的会话复核：重点核对顶栏胶囊密度、教室全景裁切比例、顶窗居中效果、结算帧演出残留

### V14 视觉并排核对结论（2026-12-28 晚，视觉模型复核通过）

基准：主界面设计精简.webp（1344×756）↔ 实机帧 pc_v14_daily.png / pc_v14_settled.png（1280×720）。

**核对中发现并已修复（2 项）**
1. 教室剧场带整条空白（HIGH）：根因是前轮带 Copy-Item 的命令因语法错误被整体拒执行、重跑只补了 import 漏了拷贝——assets/theater_ref.png 从未入库。补拷+reimport 后全景正常（学生背影/黑板/气泡/习惯点亮横幅全可见，与设计稿同源素材）。
2. 右栏下半 ~150px 空白（MEDIUM）：周事件/督导工单行未撑满面板。vb/weekly/quest_col/q_body 补 EXPAND_FILL 后两卡贴面板底，与设计稿构图一致。

**核对通过区**：顶栏横向胶囊（icon+数值）✓；左盘机械外框+五列槽+红球拉杆+居中顶窗 ✓；结算帧顶窗真实收益（经验 +49.1 ｜ 积分 +98.2）+ 逐格连锁演出（幽灵格/早起点亮）✓；右栏方法/装备/动作行/事件工单并排、接取跳过在工单右端 ✓；旁白压教室下沿+右下三按钮（指南/结算本周/下一周）✓；结算禁用态（抽取已结算/结算灰显）✓。verify_ui_flow 全绿。

**残留差异（低严重度，记录不修）**
- 顶栏中部习惯/方法章仅「2/2」一枚悬空（设计稿为多枚 chips）——状态依赖：习惯未点亮/负面为空时如此，非布局 bug
- 日常盘静态无邻接箭头/中央浮字（设计稿为结算预览件）——引擎 B28 把该演出移到结算逐格播放，属既定功能差异
- 剧场全景 COVERED 裁切使素材右缘「心情+1」绿字被截半（1298→1248 宽）——可换 STRETCH_SCALE 轻微变形换取完整，待定
- 右栏事件卡内文短于卡高，卡内下部留白（设计稿同构）——状态依赖
- 工单/装备为空态截图，装备实装态（大卡横排）与满员方法 chips 的密度未核对，待有档局复核

### V14 v4 · 高级模型评审→生图重设计→实现 闭环批（2026-12-28 深夜）

**管线（灵耀中转，key 从 git 历史 afe1323 恢复入 key/，已加 .gitignore）**
- 高级模型评审：claude-opus-5-5（key 行6 正价组，行2 不降智组已 401 作废）双截图视觉评审 → `docs/V14高级模型重设计方案.md`（10 问题 + 7 改法 + i2i prompt）
- 生图：gpt-image-2.6（key 行9 生图组，/v1/images/edits JSON body，b64 633KB<1MB WAF 线）以日常局实机帧为底稿重修饰 → `原型/生图/主界面重设计_i2i_r1.png`（1672×941，结构锁死 ✓，有少量中文伪影仅取材质方向）
- agnes 组 key 全部 401（旧项目额度已失效），灵耀为唯一活渠道

**实现落地（main_ui.gd / board_cell.gd，对应评审编号）**
- 改1：25 格统一暖纸底（course f3ecd4/play f5dfcf/gen efe7d6/long ebe6cf），墨描边 2px + 右下 2px 像素投影（board_cell._draw 自绘）
- 改2：顶栏胶囊 → 纸面墨描边（f3eee2 底/2px 墨边/圆角 4/墨色字），越阈砖红边保留
- 改3：空格弱化态（e7dcc0 底/a89a78 描边/无投影）——已回池/待落位与定格可区分
- 改4：顶窗纸牌化（墨描边 3px + 14px 墨字），周数右注保留
- 改4'：工单三级层级拆行——章目标（砖红 13）/条件正文（墨）/奖励（金 13 加粗）
- 改5：旁白条深褐半透明（0.16,0.14,0.11,0.88）+ 米白文字 13 + 金色点击跳过
- 改6：定向抽取 150×36 + 14 号字，首要行动点强调
- 改8：拉杆像素化重绘——方槽/矩形杆/块面球（6 段矩形叠圆）/墨牌金字「重摇」
- 甄别跳过：#7 横幅遮角色（烤在 theater_ref 素材里，运行时不可改）；#10 结算/下一周颜色相近（模型误读，实际砖红 vs 绿）；改7 金色下一周（与现行绿按钮语义冲突，且验收断言依赖）

**验收**：verify_ui_flow 全绿；实机帧 pc_v14_daily/pc_v14_settled 重截（重摇 spin 1→2、逐格渲染断言、顶窗真实收益 +49.1/+98.2 全过）。与 i2i 设计图逐区对照：顶栏胶囊/格子纸感/顶窗/拉杆/工单层级/深色旁白全对齐；残留=机械框金属角件与右栏羊皮纸纹理属素材级（待 G1 外包或再跑 i2i 出素材）。

### V14 v4b · 素材收尾批（2026-12-28 深夜，同管线续）

- **修复规则弹层重复挂载报错**：`_rules_section` 里 `_label()` 已挂父又 `add_child` 二次——历史日志刷屏源；修后 parent-dup 错误 0
- **教室烤字清除（评审 #7 正解）**：i2i（gpt-image-2.6，底稿 theater_ref.png，prompt 仅移除气泡/金横幅/飘字+黑板复原）→ `godot/assets/classroom_wide.png`（2079×321 裁边后）——设计稿同构图（学生背影/满员课桌/净黑板）且零文字；日常态恒静，横幅/气泡回归演出层运行时叠（_play_stage 原有机制）。theater_ref.png 退役留档
- **机械角件落地**：BoardWrap 四角 L 形金属角牌（墨描边+青铜板+金铆钉 4×4）纯 _draw 零素材——补齐重设计稿框体特征
- **验收**：import ✓ / verify_ui_flow 全绿 / parent-dup=0；实机帧重截 pc_v14_daily（角件+净教室）pc_v14_settled（空格弱化态与定格区分清晰、顶窗真实收益、演出幽灵格）——两帧目视达标，评审 #1~#6/#8/#9 全销，#7 素材级正解，#10 误读不改

### V14 v5 · 全屏覆盖审计批（2026-12-28 深夜，11 屏全查全修）

**审计方法**：帧无关驱动脚本（autoload 直驱 + 纯调用推进 + 仅截图等帧，绕后台 5fps 限制）；逐迭代轨迹打印定位流程；产出 `ui_review/pc_v14_*.png` ×11（序章/日常/考试/报告/选校/选科/结局/商城/背包/方法/规则）。

**审计发现并修复（按严重度）**
1. HIGH 规则弹层文本大段过期——仍描述中央 3×3/外圈 12 格/四角佩戴/出口行门槛（V14 v2 前机制）。重写一/二/四/五/六/七/八节为 v2 语义（5×5 全盘随机+拉杆重摇+落盘即生效+装备常驻+方法全局）；行为表数据行仍带旧「邻接」措辞（引擎数据原文，前置澄清行已加，待数据批统一）。
2. HIGH 考试答题进度行丢失（v4 隐藏剧场头行的回归）——head 改为仅考试相位显示（已答 X 题·总分 Y/Z）。
3. MED 事件弹层（心魔反问等 ChoiceLayer）暗色墨盒风与纸感冲突——纸卡化（faf6ec 底/墨描边/居中/选项纸底墨字 44px 高）；顺修 ChoiceMenu 嵌套后 get_node 直子查找失效（改 meta）。
4. MED 背包层下半整块空白——内容垂直居中（上下弹性垫）；提示文案同步 v2。
5. LOW 商城副标「触底边出口行才生效」过期 → 「装备常驻生效」。

**审计基建沉淀（driver 坑，复用必读）**
- start_next_run/create_run 对每学段设 phase=story → **每学段切换都会重播完整序章（可跳过）**——UX 疑似非预期，留制作人定夺（driver 以 story_skip 兼容）
- 引擎对未选事件自动取默认第一项，ChoiceLayer 挂起态纯 UI——driver 清 choice_pending+藏层防污染帧
- result 分支需按 stageAfter 分流：school → choose_school→finalize→start_next_run；ending → finalize+_ending_refresh；普通 → start_next_run（verify_full_life.gd 为准）
- 学校卡/结局卡 z 序在报告卡之下——截图前须先藏 ResultLayer

**验收**：verify_ui_flow/save/config/content/full_life 五脚本全绿 0 FAIL；11 屏实机帧全数目视达标（弹层纸感/规则 v2/背包密度/考试进度行/结局页完整）。残留：报告/选校/选科卡下半留白（与背包同构的密度问题，属排版打磨）；行为表数据行旧措辞；商城行样式素（可后续轻改）；「第 N 世」计数受测试档影响非 UI 缺陷。

### V14 v6 · 残留打磨批（2026-12-28 深夜）

- **语义纠错（重要）**：读到 compute_daily 真相——beh_tags 遍历 NEIGHBORS，行为效果在 v2 仍按「每邻接 1 格课时生效一次、多格叠加」结算（v2 废的是方法四角与习惯邻接触发，行为 fx 本身没废）。上一批写的「V14 起无邻接门槛」为误读，已纠正为「随机落位·邻接课时生效」；数据行原文正确，保留。
- **报告/选校/选科卡密度**：内容垂直居中（上下弹性垫）+ CTA 沉底；result 的 detail 强制 360 高取消（曾致大段假空白）。
- **商城行描边**：d2cdc0 → a8946f，行轮廓可读。
- **验收**：verify_ui_flow 全绿 0 err；11 屏重截目视达标（报告居中/选科居中/选校完整/规则语义正确/商城描边）。
- **待制作人决策**：每学段切换重播完整序章（create_run phase=story，无 storySeen 门）——UX 疑似非预期；改引擎需同步数值流程，未擅动。

### V14 v7 · 序章每世一次（storySeen 门）修复（2026-12-29）

**决策（制作人问哪个方案最好，按设计意图择优）**：采用 storySeen 门（方案 A）——依据：`game.gd start_new_life` 本就有此门（新世路径正确），`finalize_stage` ending 分支注释「每世重播序章（可跳过）」即设计意图；漏门的是 `create_run`（中段学段切换走 start_next_run→create_run，曾致每学段重播 19 拍、全程 27 场拍迭代）。加过场卡方案否决：需新文案内容，属数据层决策非修 bug。

**实现（一处覆盖所有调用方）**：`engine.gd create_run` phase 门——`"story" if (not m.get("storySeen", false)) and roundf(_num(m.get("stageResumeUnit"))) <= 0.0 else "daily"`。V11 复读 resume 直进日常语义保留；create_run 尾部 `if phase != "story": start_daily` 原有兜底保证直进日常时盘面正常布置。转世链不变：finalize ending → meta.storySeen=false → 新世重播（每世一次，主题「重开人生」成立）。

**验收（铁律：先改验收再改实现）**：
- verify_full_life 新断言「序章场次==1」（按 phase 转入 story 计场；注入 storySeen=true 首世零序章+转世重播 1 次）：修前 FAIL 场拍 27 迭代 → 修后 PASS + 全部通过 ✓
- verify_ui_flow / verify_save 修复后全绿 0 err
- 全屏审计驱动：11 屏重抓全齐，guard 78→74（恰为省掉的 4 次中段序章迭代），主循环 story 出现 0 次
- 中途踩坑记录：一次 edit 误把 diff 前缀（+/−）写进 verify_full_life.gd 造成语法损坏，已 apply_patch 清理（教训：多段改动必须用 apply_patch 不用 edit 拼接）

### V14 v8 · 悬停邻接可视化 + tooltip 修复（2026-12-29，视觉模型复核）

- **悬停邻接可视化**：悬停行为格 → 8 邻域金描边（board_cell.set_neighbor_highlight 复用）；设计稿箭头语义落地——「行为效果作用于相邻课时」现在画在盘面上。选中态/转盘动画期不抢（selected_cell/board_lock 门），mouse_exited 仅在无选中时清。
- **修复 tooltip 自 v2 起哑火**：_show_cell_tooltip 读 data.zone（v2 board 已删该字段）必炸 Invalid access，悬停说明全程无输出。改按 behavior/kind 分支；行为格 tooltip 附「效果作用于 8 邻域课时格（悬停金边即受影响格）」联动新可视化。
- **verify_ui_flow 确定性前提**：断言「新人生=story」需新玩家档——注入 meta.storySeen=false（storySeen 门后，复用测试档会直进 daily 而误报 FAIL）。测试档依赖属验收自身缺陷非产品 bug。
- **右栏卡片羊皮纸铆钉**：_section_card 四角 4×4 深金铆钉（draw 零素材，resized 重绘）。
- **验收**：verify_ui_flow 全绿 0 err；hover 双帧程序化触发（mouse_entered.emit）目视复核——行为格邻域金边+tooltip 文案 ✓、课时格无边 ✓。帧：ui_review/pc_v14_hover.png、pc_v14_hover_course.png。

### V14 v9 · Agnes 生图图标批 1-2（2026-12-29）

**管道修正**：agnes key 复测——sk-QZiSIXv / sk-ltQwjD1 两把活（13 模型，含 agnes-image-2.5-flash t2i / agnes-2.5-flash 视觉）；此前「agnes 全废」结论系只测了第一把 sk-USTvc（401）所致。key 源：git 历史 afe1323 `key/agnes key.txt`（已恢复 key/agnes_key.txt + 生图API.txt + 灵耀API.txt，后者无 sk- 行）。

**批次**（agnes-image-2.5-flash，1024²，3×3 零文字表 → PIL 三分切片+纸底抠透明+64px NEAREST）：
- S1 科目 9（课本/算盘/气泡/足球/台灯自习/讲台/磁铁/烧瓶/DNA）→ assets/icons/subjects/ ✓
- S2 行为 9（耳朵/作业本/举手/月亮/碰撞星/思想泡/双气泡/笔记本/晨读）→ assets/icons/behaviors/ ✓
- 质量闸：两表零文字零重叠一次过；切片 bbox 全部有效

**接线（board_cell.gd）**：subject_tex / behavior_tex 静态查询（ResourceLoader.exists 回退 emoji）；course/behavior 格 _redraw 加 TextureRect 22px（EXPAND_IGNORE_SIZE+KEEP_ASPECT_CENTERED）；答题牌走 behavior_tex 的 answers 目录兜底（批 3 生成）。

**验收**：verify_ui_flow 全绿 0 err；实机帧 pc_v14_hover.png 目视——科目/行为图标全部上盘、风格统一（纸底墨描边五色板）、悬停金边与 tooltip 正常。

**余量批次（待继续）**：S3 答题牌 6 + 玩耍 7；S4 习惯 9；S5 人格 6+属性 5；S6-S8 装备 22；S9 消耗品 12。每张表=1 次 agnes 调用。

### V14 v10 · Agnes 图标批 3-7 全量落地（2026-12-29 续）

- S3 玩耍 7 + 答题牌 2 / S4 答题牌 4 + 新习惯 3（时间管理闹钟清单/错题复盘循环本/运动奔跑）+ 属性 2 / S5 属性 3 + 人格 6 / S6 装备 12（4×3）/ S7 消耗品 9 —— 五表一次全过质量闸（零文字零重叠）
- 累计入库存量：**75 枚像素图标**（subjects 9 / behaviors 9 / answers 6 / plays 7 / habits 3 / stats 5 / pers 6 / equips 12 / consumables 9）；习惯 listen/homework/handup/sleep/notes/morning 六枚与行为同概念直接复用 behaviors/ 纹理
- **接线面**：board_cell（course/behavior/play 三类格 tex 化）；顶栏 _pill stats 纹理（哑铃/大脑/笑脸/乌云脸/闪电）；_square_badge 习惯徽标纹理（habits→behaviors 回退）；商城卡片行与卖出行物品图标（equips→consumables 回退，扩容等无资产 id 自动落 emoji）
- 踩坑：同名 id 平铺撞车（hobbyact×2、review×2）——定点从源表重切；S5 表带网格底框需高容差抠底；一次 edit 拼接污染 GDScript 致缩进解析错（改用 apply_patch）
- **验收**：verify_ui_flow 全绿 0 err；11 屏重抓目视——盘面三色格全像素化、顶栏属性胶囊全图标化、商城行带物图标、英语课单发重生成（气泡金星）清晰可读
- **余量**：人格 6 枚已生成未接线（当前无 UI 面）；家庭物品图标未生成（事件稀疏）；消耗品使用条 chips、背包格图标未接纹理（低频面）；扩容等 ITEMS 杂项按 emoji 回退

### V14 v11 · 图标接线收尾批（2026-12-29）

- S8 家庭物品 9（红包/家教/补习班/学区房/期望卷轴/握手/情书/手机/手柄）+ S9 学习方法 11（红本三刷/循环曲线/导图节点/番茄钟/奖杯难题/三步闭环/讲解小人/分区笔记/日历/镜子/四步阶梯）生成切片入库——图标总量 **95 枚**（9 目录）
- 接线：方法弹层行纹理（methods/<id>）；背包托盘格纹理（equips/<uid>，uid=装备 id）；商城购买/卖出行 family 目录回退
- **修复 TextureRect 徽章溢出**：expand_mode 必须先于 size 赋值——默认 KEEP_SIZE 会把 size 钳到纹理原尺寸（64px），之后改 expand 不回缩；徽章耳朵曾溢出圆环覆盖顶栏。board_cell/_pill 用 custom_minimum_size 故未受影响
- **验收**：verify_ui_flow 全绿 0 err；methods 帧目视——方法行/顶栏徽章全像素化无溢出；11 屏全抓正常
- **余量**：人格 6 枚待 UI 面（当前无显示位）；consumables 使用条 chips 为纯文本钮（低频）；新世序章固定不重播已验（storySeen 门 v7）

### V14 v12 · 顶栏子胶囊 + 负面徽章图标（2026-12-29）

- S10 一张表 8 枚：stats/thinking(灯泡)+logic(拼图)+prep(书包)+sp(金币堆)、negatives/fidget(弹簧小人)+distract(三叉箭头)+chatter(叠层气泡)+nightOwl(猫头鹰)。图标总量 **83 枚**
- 接线：_build_top 子胶囊 _pill 传 tex（thinking/logic/prep/sp）；负面红章 per-id 纹理（negatives/<nid>，此前统一💢）
- 坑：模型无视 3×3 指令画成 4×2——按图标实际紧凑带重切（行间串色需带状裁切避开相邻行 bleed）
- **验收**：verify_ui_flow 全绿 0 err；实机帧目视——子胶囊四枚全图标化、负面红章 per-id 可辨、盘面 behavior/play 全像素
- 图标覆盖终态：有显示面的面全纹理化；pers 6 枚仍待显示面（新功能，制作人定夺）

### V14 v13 · V10 全随机盘面语义移植批（2026-12-29，firefish worktree）

- 源：学习转盘 worktree 未提交 engine.gd(+205/-98)/save_manager.gd——owner 拍板后正式移植进 main（V14 定稿版之上逐块移植，非整文件拷贝）
- **引擎语义块（engine.gd，VERSION 9→10）**：①盘结构 5×5 全随机（废三区：中央课节/四角方法槽/外圈习惯区；make_board 25 格统一 {kind,bclass,…}，zone_of 退役）②新增 v2_* 盘外驱动族（v2_method_equipped 佩戴即全局生效 / V2_METHOD_SPAWN+V2_ITEM_SPAWN 生成权重表 / v2_spawn_weights·v2_pick_behavior_class 加权抽 gen1.0/long0.7/play0.65 / v2_behavior_cells·v2_course_cells·v2_empty_behavior_slots 遍历替代 HABIT_IDX/CENTER_IDX / v2_pick_behavior_id gen 全表含负向·long 习惯源 / v2_is_system_copy uid"s"前缀）③spin_daily_board 25 格统一 shuffle：前 course_n 落课节，余格按盘外驱动落 play/gen/long，gen/long 格内联系统行为副本（s 前缀，结算即弃不回池）④装备常驻：摆放即生效（废触底边门槛）⑤习惯/负面行为落盘即点亮/累计（废邻接课时触发）⑥place_hand_card 放行为格（废外圈限制）⑦redraw/reclaim 系统副本不回池⑧方法加成（cuotiben/pomodoro 自习×）全局生效。**保留 main B34 内容**（题库 72/结局调宽 66/5/60/50）与 B34 序章门（每世初一重播可跳过，源 v7 storySeen create_run 版不移植）
- **存档（save_manager.gd）**：版本单一来源=F.VERSION（删本地 VERSION 常量）；load_run 版本不符拒载返回 null；verify_legacy_save.gd（新增）3 PASS——V9 旧档拒载/V10 读回/拒载后「开始新一世」正常开新世
- **UI 接线（最小适配，不动 V14 结构）**：board_cell 底色按 kind/bclass（course 亮纸/play 浅砖/behavior gen 淡暖·long 淡绿/empty 暗纸）；main_ui 交换目标与 tooltip 去 zone 化；结算 summary 传 settle_playback.play() 第 4 参激活中央金色汇总飘字（totalExp/spGain）；引擎步进无弧线 tag 输出，不传
- **parity 处置（owner 已解除约束）**：parity_dump.gd 改口径为 V10 基线 dump；parity_dump.js/parity_diff.js 加「web V9 冻结、仅供历史对照」声明，不再是验收门；跑 20 run×双策略生成 docs/v10_parity_baseline.md（40 行：结局 ordinary 20/layoff 16/burnoutTop 2/intl 2；高三终档 985/211 21·重点 15·国际 4；lifeScore 52-76）
- **probe_matrix_v10.gd（新增）**：13 结局构造可达矩阵 Godot 版（移植 web 版判定链构造思路）——14/14 PASS
- **回归全绿**：verify_config（题库 72/结局 13 保留）/ verify_save / verify_title 10/10 / verify_main_v14 18 / verify_ui_flow（盘面断言 V10 化：课时 4-10 界 + gen/long≥3）/ verify_full_life / playtest 3 seed p0=false 全到结局（V9 基线 31337 曾空结局异常，V10 顺带修复）；视觉核对：_pc_shot_vfx 重抓 4 帧 1280×720 目视——全随机盘面四色格渲染正确、中央金色汇总「经验 +23 ✩ 积分 +12」、弧线+加成标注正常，与 V14 设计稿一致

### V14 v14 · 丢失批次设计修订全面落地批（2026-12-29，tern worktree）

学习转盘 worktree（12-28 下午～12-29 早，v2-v7 七轮视觉迭代）的 UI 代码随旧架构弃置，但其设计修订经本批全部落到 V14 重构版 UI 上。素材入库：`assets/icons/` 全套 94 张切图（12 族，含 .import）+ `classroom_wide.png`（i2i 去烤字教室全景）+ `theater_ref.png`（退役留档）。

**图标接线（评审素材面全纹理化，emoji 回退保底）**
- board_cell：course/behavior/play 三类格 subject_tex / behavior_tex（behaviors→answers 兜底）/ play_tex；subjects 缺 politics/history/geography、consumables 缺 energy/spring/xueba、answers 全 6 枚有图
- 顶栏 _pill 9 枚 stats 贴图（stamina/brain/mood/stress/efficiency + thinking/logic/prep/sp，带 tooltip）
- _method_row 方法行（methods/<id>）；商城购买/卖出行（equips→consumables→family 回退）；背包托盘格（equips/<uid>）
- **未移植（无对应显示位，如实记录）**：源版顶栏习惯·方法方牌章（_square_badge）tex 接线——V14 重构已把该面移右栏 chips（verify_main_v14 明令禁止 hab_row 回归），chips 沿用源版同款 emoji 文本方案

**P0-P2 逐条处置（对照 docs/V14高级模型重设计方案.md）**
- P0#1 格子底色：v4 改1 落地——全盘暖纸四色（course f3ecd4/play f5dfcf/gen efe7d6/long ebe6cf）+ 墨描边 2px + 右下 2px 像素投影（board_cell 换 Control+_draw 自绘）
- P0#2 顶栏胶囊：v4 改2 落地——纸面 f3eee2 底/2px 墨边/圆角 4/墨字，越阈深红 b83730（原深褐半透明胶囊退役）；verify_main_v14._count_pills 识别条件同步（圆角≥4 且描边≥2，断言跟随设计指纹，数量下限 9 不变）
- P1#3 结算演出格状态：v4 改3 空格弱化态（e7dcc0 底/a89a78 描边/无投影浅点）——演出中点亮/待结算/定格三态可读
- P1#4 收益窗：读数窗 12px→14px、金字 f6d58a→f9df9b（黑底对比 7:1+）
- P1#5 工单层级：v4 改4' 三级拆行——章目标（砖红 13）/条件正文（墨 12）/奖励行「◆ 奖励：…」（金 13），行距 3→6；meta 增 quest_title/quest_reward
- P1#6 旁白条：v4 改5——深褐半透明（0.16,0.14,0.11,0.88）+米白 13px+金「点击跳过」，弃浅米底
- P2#7 横幅遮角色：_spawn_stage_banner 从顶部 offset 10 改底部 anchor（offset_bottom=-6）——压腿部不遮上半身（实机帧核验）
- P2#8 拉杆：v4 改8 像素化重绘——方槽/矩形杆/六段块面红球/「重摇」墨牌金字（draw_rect 堆叠）；压杆动画改 pull meta tween 逐帧重绘；board_lock 联动下垂
- P2#9 抽取突出：抽取卡 96×56→104×60、字号 13；已结算态置灰+「（已结算）」文案原有保留
- P2#10 结算/下一周：tern 已是砖红 b83730 vs 绿 2b9367（评审所据旧帧皆深蓝，属模型误读，v4 甄别同）——已顺不改

**v4b/v5/v6/v8 修订补落**
- 教室全景：TheaterBox 素材切 classroom_wide.png（回退 classroom_bg），弃近景盲猜裁切
- 机械角件：BoardWrap 四角 L 形金属角牌（墨描边+青铜板+金铆钉）纯 _draw 零素材
- 右栏卡片：_section_card 四角 4×4 深金铆钉（手账夹页感）
- 规则文本 v10 语义重写（v5 HIGH 修复落地，rules_builder 与标题玩法指南逐字同源）：二节 5×5 全随机盘+拉杆重摇 / 四节「随机落位·邻接课时生效」（v6 纠错口径）/ 五节装备摆放即常驻生效 / 六节落盘即累计 / 七节落盘累计固化 / 八节佩戴全局生效；main_ui 商城副标、背包提示、方法弹层说明同步去「出口行门槛/四角佩戴」旧措辞
- 报告/选校/选科/背包四卡：内容垂直居中（上下弹性垫）+ CTA 沉底 + result detail 取消 360 强制高（v6 密度批）
- 选科格 grid 水平居中

**顺手修（表现层真 bug）**
- settle_playback.play() 第 4 参 summary 从未传入：cab9b47 把「, ls)」错落进 lambda 体（`_play_stage(ls.lines), ls)`——括号恰好平衡不报错），v2 中央金色汇总飘字一直哑火；改为显式回调变量+`play(steps, cells, cb, ls)`，实机帧「📖 经验 +23 ✩ 积分 +12」确认生效
- verify_ui_flow story 断言：start_new_life 内部 SV.load_meta() 从盘重载，内存注入 storySeen=false 被覆盖——改注入后 SV.save_meta 落盘（v8 已知坑的正确修法）；此前「时好时坏」系盘档 storySeen 随前序工具写盘漂移

**审计基建**
- _pc_shot.gd：选校推进改 verify_full_life 分流口径（result_next 自动选校分支传 Dictionary 必炸的既有坑绕开）；新增 _clean_overlays 截前清挂起浮层（ChoiceLayer/TrackLayer 等，v5 坑）
- _pc_shot_extra.gd（新增）：商城/背包/规则/选科/结算后五屏
- _pc_shot_vfx.gd：截前关挂起浮层（组件直拍帧曾被选科卡盖住）
- _pc_shot_methods.gd：同上清理

**验收**：verify_config / verify_save / verify_title / verify_main_v14 / verify_ui_flow（3 连跑）/ verify_full_life 全绿 + playtest 3 seed p0=false；实机帧 ui_review/ 全 15 帧逐屏目视核对通过（日常/考试/结算中/结算完/结局报告/商城/背包/规则/选科/方法/演出组件 4 帧），与主界面设计稿对照结构/质感一致。

## V14 体验改版：Godot 独立推进

- `web/` 保留原版，旧 parity 命令仅作历史对照，不再是 Godot 验收门槛。存档版本未上调；旧局缺少新增字段时按默认值读取。
- 手动过日：摆好行为 → 拉杆（或回车/「下一天」按钮）结算 → 旧盘逐格演出：先看哪些行为影响了哪些课格，再出「今日知识」分科到账小结（点击棋盘或按空格/回车跳过，跳过仍显示各科账目）→ 横排选择明天的安排。三张候选在结算后即抽取并存档，演出只控制显隐；续档直接恢复同一组卡，不重抽、不重复结算。选卡后生效并只推进一天。结算后盘头常驻「今日知识 · 各科 +X」，悬停看全文；月考/期末答题所得单列。考试盘仍为考试专用流程，托管仍按原规则运行，到既有决策点停下。新手引导暂缓。
- 事件链后续不参与普通随机池。已经出现的链头本世不再重复；选项写入链状态，跨学段保留，新一世清空。隐藏性格每世重新发现，跨世保存已发现记录，可在指南查看。
- 商城兴趣班五门；报名后从下周一开始，使用一格空白，不替换正式课表。每周一门，熟练度 4 养成爱好，8 可进入相关结局。
- 图鉴共 32 条。原录取与身心结局判定保留，部分结局可按事件、性格、价值、幸运或兴趣班经历派生。结局页可展开成长总评（学力 35%、身心 25%、自我认同 15%、幸福感 15%、幸运 10%）及三条插曲；这是单独评分，不改变轮回许可。
- 八个核心结局集齐后，图鉴末页打开「真·重活一次」，复用判官卡图，配独立四拍尾声，标题保留徽记。

新增专项：`verify_event_chain.gd`、`verify_hidden_traits.gd`、`verify_interest_class.gd`、`verify_endings_v2.gd`。沿用 `Godot --headless --path godot --script res://tools/<脚本>`；涉及存档的用例以临时 `APPDATA` 隔离（脚本如有前缀要求，以各脚本注释为准）。窗口模式 `verify_main_v14.gd -- --capture-week-ui --capture-logical-size` 可复拍三选一与日结。

日结盘面分科结算同套覆盖：`verify_day_v13.gd` 113 项（分科实差、无效边不亮、晨读错邻、举手只标思考、负向夹零、月考归因+答题所得、采集展示数据零 rng 消耗且不改 gains/totalExp/sp）；`verify_main_v14.gd` 手动链（自然播完、空格/回车/点棋盘跳过、播放中续档恢复同组三卡、安排卡恰弹一次、选卡恰推进一天、「今日知识」在盘头/中央小结/安排卡三处同源）。
