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
