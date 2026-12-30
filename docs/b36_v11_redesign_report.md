# B36 · V11 盘面经济重设计 · 交付报告（引擎批）

> 日期：2026-12-30。分支 `shine024/b36-board-economy-redesign`（基线 main f1ff30d + ui-audit-fix-20261229 剧场资产，报告前已 merge 双源零冲突）。
> 设计文档：`docs/superpowers/specs/2026-12-30-b36-board-economy-redesign.md`。VERSION 10→11，旧档拒载。

## 一、机制逐条落地表

| 制作人机制 | V11 落地 | 引擎锚点 |
|---|---|---|
| ① 摇≠重摆（幸运房东式） | 拉杆=加转：课表格+玩家池行为格驻留，play/gen/long 内容物重摇（P1-2 seat 块同形态）；课表一周一定不再随重摇重抽；考试局重摇语义不变 | `engine.gd spin_extra_board` / `reroll_board` daily 分支 |
| ① 结算内容物消失 | 系统副本（uid "s"）结算即弃、玩家行为回池、下周全新盘——V10 既有语义补断言（V5） | `reclaim_hand` / `make_board` |
| ① 转一定次数产生持久物 | `counters.spinCount`（setup+加转各 +1），每 3 转窗口+组合满足（某科课时邻接正向行为 ≥2）→ 联动候选 | `_check_link_pick` / `_link_combo_ready` |
| ② 每学期每科基础保底分 | 每学段首周每科 +10 经验（grantStage 幂等门，含未开考科），roundNotes 播报 | `setup_daily_round` 保底块 |
| ② 考试按科目封顶 | 单科 min(FULL_SCORE=300)（既有），补断言（V7） | `compute_exam_round` |
| ② 积累可超（180/150） | 三选一取**转化**：单科超 S 线(730)溢出 ×10% → 评价分，学期末 `end_stage.reviewGain` 返回、调用方累加 meta.review；转化不扣经验（继承语义零改动） | `subject_overflow_review` / `end_stage` / `game.gd finalize_stage` / `parity.gd` |
| ③ 日常评价分 | 新货币 review（state+meta）：周结算 `reviewGain = 2 + totalExp×4% + 零负向 1 + 感叹号加成 ≤2`（典型 3.5-5/周）；new_life_reset 清零；顶栏 ⭐ pill + 结算流水行 | `compute_daily` / `apply_daily` / `default_meta` |
| ③ 商城并用计价 | 装备 12 件+扩容+学霸笔记+春游 = 评价分价签（`REVIEW_PRICES`，≈原积分价 ÷6，data 字节门不动）；消耗品+付费抽取保留积分（消费口）；装备无卖出路径（V10 语义）；buy 先验规则后扣费（拒绝不白扣，本批修） | `_pay_shop` / `buy_item` |
| ④ 联动选择 | 每 3 转弹候选 3 选 1：方法进度+1 / 习惯点+1 / 评价分+4；复用 choice 弹层零新 UI；未选 settle 兜底选项 0（sim/parity 零改动） | `apply_choice` linkPick 分支 |
| 加转货币链 | 免费 1 次/周 → 重摇券（积分商品，消费口保留）→ 评价分 8/次（周上限 2，paidSpinsThisWeek） | `reroll_board` |

## 二、验收结果（终态）

| 门 | 结果 |
|---|---|
| verify_board_v11（红基线先行 15 PASS/23 FAIL→43 断言） | **43/43 全绿** |
| 十二脚本终态 | config/save/full_life/legacy_save/content/achievements/title/secondary_ui(115)/training_reincarnation(92)/ui_flow/main_v14/board_v11 **全绿** |
| probe_matrix_v11（13 结局判定链矩阵） | **14/14 全过** |
| 13 结局实际可达 | sim_balance 200×2 档内 **13 结局全部出现** |
| 同 seed 确定性 | sim_balance 60 档双跑 **逐字节全等** |
| smart vs random 顶尖差（985/211+国际） | **93.0% vs 25.0%（+68pp ≥ +20pp 门）** |
| playtest 默认 3 seed（20261228/777/31337） | 3 世全到结局 **p0=false**（ANOM=「池满 12 张」既有工具口径 + 「评价分不足」合理拒绝） |
| parity 基线 | `docs/v10_parity_baseline.md` 重生成记录③：40 行全漂移，来源=V11 机制变更（保底抬学力/评价分加转 rng 分叉/联动兜底）；lifeScore 44.0-97.0 |

既有验收按 V11 修断言清单（不为过测试改机制）：verify_config（行尾归一比对修 d234073 CRLF/LF 门误报 + VERSION 期望 11）、verify_secondary_ui（复读保底叠加 123+10、评价分 fixture）、verify_main_v14（读数窗长文本改「省略截断+tooltip 全文」口径——V11 加转改变 rng 流后课表可达 7 格）。

## 三、分布漂移（200×2=400 档，样本小仅供定性；全面再平衡=后续批）

| 指标 | B27 基线（4000 档） | V11 实测（400 档） | 备注 |
|---|---|---|---|
| smart 顶尖率 | 99.85% | 93.0% | 仍远超 random +20pp 门 |
| random 顶尖率 | 23.8% | 25.0% | 保底分抬 random 下限，符合机制本义 |
| smart 满分人生 | 7.0% | 22.0% | 保底+溢出转化抬学力→perfect 学力门易过；**平衡批主盯** |
| smart 判官好评 | 44.8% | 27.0% | perfect 分流 |
| random 普通本科 | 46.6% | 55.5% | 保底分垫底效应 |
| 人均留级 smart/random | 0.05/0.13 | 0.06/0.05 | random 留级降（保底+评价分反馈） |
| 学力 avg smart/random | 59.1(B27 报告引用)→smart 48.8/random 43.0 | 200 档口径不同，勿直比 | |

主要漂移源：①SUBJECT_BASE_GRANT 10/科/学段（135 经验/学段注入）；②评价分加转给 smart 额外重摇资源；③溢出转化回流。平衡批可调旋钮：SUBJECT_BASE_GRANT、OVERFLOW_REVIEW_RATE、EXTRA_SPIN_REVIEW_COST、REVIEW_PRICES 表、reviewGain 公式系数。

## 四、红线与遗留

- 红线遵守：web/ 零改动；achievements.gd / cloud_save_adapter.gd / save_manager.gd 零改动；main_ui.gd playStage/剧场带区（_build_theater/_play_stage/_spawn_stage_* 一带）零触碰；godot/data 字节门绿（REVIEW_PRICES 价签在引擎侧）。
- 遗留登记：①装备评价分价签与 items.json 原积分价并存（items.json 原价仅作对照不再消费——后续可考虑 data 增列，字节门批处理）；②playtest ui 策略的商城 ANOM「评价分不足」为合理拒绝非异常，后续可在 playtest 策略里给 review 灌底；③random 策略未接加转（策略不对称=深度梯度设计，平衡批可复评）；④本机临时件 `godot/tools/_probe_week.gd` 已 git rm，工作区如仍有残件请制作人手动删。
- 测试 user:// 收尾：verify 落盘的测试 run 残留（fmr_run_v9.json senior_y3 测试档）已删，meta 未动。
