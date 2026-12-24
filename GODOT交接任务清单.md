# 《重开人生：转盘逆袭》V9 → Godot 交接任务清单

> 网页母版 V9 已冻结（2026-12-24）。本文件是给 Godot 移植执行者的任务单；
> 详细资产映射/规则/结构见 `web/GODOT_HANDOFF.md`，玩法说明见 `项目文件.md`，规格见 `满分转盘设定.md`。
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
| 随机对照 | 待 Godot 侧验证：同 seed → 学段档位序列与结局一致 |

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

### T1 工程骨架 + 数据加载
- **输入**：`web/data/*.json`、`web/GODOT_HANDOFF.md §1`
- **产出**：`res://data/` 下全部 JSON；`ConfigLoader` 自动扫描加载为 `Dictionary`；`VERSION = 9`
- **验收**：加载后 `subjects` 9 项、`methods` 10 项、`logics` 10 项、`habits` 9 项、`items.equips` 18 项、`endings` 8 条、`questions` 27 项、`stages.order` 8 学段

### T2 规则引擎移植（纯函数，无场景依赖）
- **输入**：`web/engine.js`
- **产出**：`Engine.gd`（或按 system 拆分：Daily/Exam/School/Track/Ending）
- **必须导出**（与 `GODOT_HANDOFF.md §2` 同名语义）：`create_meta / create_run / begin_life / setup_daily_round / spin_daily_board / settle_round / advance / start_exam / spin_exam_board / compute_exam_round / apply_exam / compute_result / rank_by_ratio / school_options / choose_school / set_track / schedule_of / compute_daily / apply_daily / compute_academic / compute_life_score / compute_ending / new_life_reset / end_stage`
- **随机**：移植 `Mulberry32`，全部 `rng` 可注入（`sim_v9.js` 同种子对照）
- **验收**：Node 侧 `playLife(seed)` 与 GDScript 侧同 seed 的学段档位序列 + 结局完全一致（对照至少 20 个 seed）

### T3 存档（save schema）
- **输入**：`GODOT_HANDOFF.md §3`
- **产出**：`user://fmr_run_v9.json` / `user://fmr_meta_v9.json`；`VERSION=9` 换键不迁移
- **验收**：存档退出→继续恢复当前周；meta 跨世字段（habits/methods/bag/endings/life…）完整

### T4 序章 + 毒舌系统
- **输入**：`data/story.json`（3 幕 13 beats）、`data/system_lines.json`（11 触发 ×3）
- **产出**：序章场景（可点击推进/跳过）、`sys_line(trigger)` 台词气泡
- **验收**：3 幕播完或跳过 → 进入小学低第 1 周；11 个触发点均能出随机台词

### T5 日常周（5×5 盘面 / 背包 / 周事件 / 任务 / 商城）
- **输入**：`GODOT_HANDOFF.md §5`、`engine.js` 的 `spinDailyBoard/computeDaily/applyDaily/bagEffects/buyItem`
- **产出**：盘面节点（25 格，中央 3×3 课时+玩耍、外圈 12 行为、四角方法）、背包网格（旋转/占格/触出口生效）、周事件/8 任务/6 分区商城
- **验收**：一周全操作流（抽取→落位→结算→下一周）无卡死；任务可选无强制弹窗；商城 18 装备/12 消耗可购可用

### T6 考试（日常考试局 + 6 周爬坡 + 高考 6 科）
- **输入**：`engine.js` `startExam/spinExamBoard/computeExamRound/applyExam/previewExamQuestion`
- **产出**：考试盘（9 题 + 答题行为落位）、单题明细、单科封顶 1000、考前休整、模考黑马/失利、答题行为（审题/检查/专注/蒙题/紧张/跳过）
- **验收**：每科满 1000 停止刷新；题目难度第 1 周 ×0.5 → 第 6 周 ×1.0；高考计分 = 语数英 + 选科 3 门

### T7 学段流转 + 选校 + 选科
- **输入**：`data/stages.json`（8 学段 units 序列）、`data/tiers.json`（junior 5 档 / senior 6 档 / gaokao 6 档）
- **产出**：units 状态机（daily/exam 混排）；学段收尾 `stageAfter`（stage/school/ending）；小升初/中考选校界面（门槛判定 + 校风加成）；高二选科 3+1+2（物/史二选一，可改 1 次 20 积分）
- **验收**：`e2e_v9.js` 用例 2/3 等效通过；校风加成写入影响后续结算/考试/学段恢复；留级重修本学段 meta 保留；选科后课表/高考计分生效

### T8 结局页
- **输入**：`data/endings.json`（8 条：cond/text/art/sysLine/past）
- **产出**：`computeEnding` + 结局 UI（正文+简图元素+系统台词+前世对照+lifeScore/学力/习惯/选科/距满分差值+历世列表）；下一世（`newLifeReset`、life+1、序章重播可跳）
- **验收**：至少 5 条不同结局可触发（构造数据或用 `sim_v9.js` 跑出）；结局后「下一世」回序章

### T9 平衡对照 + 全流程验收
- **输入**：`docs/sim_v9_report_2000.txt`、`tools/e2e_v9.js` 验收项
- **验收**：
  - 同 seed 20 例 Godot vs Node 学段档位/结局一致
  - Godot 版 2000 局：smart 顶尖 ~65%、random 顶尖 ~30% / 留级 ~0.07/世（±5% 可接受）
  - 全流程 0 报错；竖屏 390px 等效无横向溢出；小剧场不阻塞

### T10 i18n + 文档收尾
- **输入**：`web/data/i18n_keys.csv`、`GODOT_HANDOFF.md §6`
- **产出**：Godot Translation 资源；剩余中文按 `data/*.json` 的 name/desc 抽取为 key
- **验收**：切换语言后 UI 关键文案（菜单/序章/选校/选科/结局）可翻译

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
