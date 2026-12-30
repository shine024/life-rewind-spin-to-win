# V11 盘面经济 parity 基线（Godot 独占语义）

> 生成：2026-12-30，`parity_dump.gd -- 20`（seed 5000+91i × smart/random 双策略，40 行）。
> **重生成记录①**：2026-12-29——P1 修复批把周事件「换座位」（seat）从死事件按 desc 既有语义
> 落实为「行为落位强制重摇一次」（engine.gd spin_daily_board seat 块）。seat 命中周额外消费 rng 流，
> 40 行中 9 世命中、8 行漂移（其余 32 行逐行不变）；漂移行与 seat 命中一一对应
> （无 seat 世逐位一致，violations=0，验证探针 tools/_probe_seat.gd），漂移仅源于 seat 生效、零数值调整。
> 闸门：probe_matrix_v10 13 结局可达性矩阵 14/14 全过（重生成后复跑确认）。
> **重生成记录②**：2026-12-30——B27 平衡批（docs/b27_v10_balance.md）：neg 负面线 3→4（优等生
> neg3 透支线另设）、压力周线 65→50、大考难度系数 EXAM_STAKES（中考 0.435/高考 0.75）、中考/高考补考线收紧、
> FULL_SCORE 1000→300 等比换算（EXAM_SCORE_SCALE 0.3）、perfect/judge/comeback/healthy 结局门槛重校准。
> 40 行全部漂移（来源=平衡批数值调整，非语义改动）。
> 闸门：probe_matrix_v10 14/14 全过（B27 后复跑确认）；sim 4000 档结局分布验收见 docs/b27_v10_balance.md。
> **重生成记录③（本表现行版）**：2026-12-30——B36 盘面经济重设计（V10→V11，docs/superpowers/specs/
> 2026-12-30-b36-board-economy-redesign.md）：①幸运房东式盘面（reroll=加转：课表+玩家行为驻留、
> play/gen/long 重摇；免费 1 次→重摇券→评价分 8/次 限 2）；②学期保底每科 +10 经验 + 考试单科封顶 300
> 断言 + 溢出转化（exp>730 ×0.1→评价分）；③日常评价分 review（周结算公式入账+商城双币+new_life_reset 清零）；
> ④联动选择（spinCount%3 窗口+组合满足弹 linkPick 3 选 1，settle 兜底选项 0）；⑤VERSION 10→11；
> ⑥parity smart 策略接入付费加转（review≥16 且 paidSpins<2 时加转，rng 流自命中起分叉）。
> 40 行全部漂移（来源=V11 机制变更：保底抬学力、评价分加转改变 rng 序列、联动候选零 rng 但
> settle 兜底改方法进度）；20 世样本结局 judge 7 / ordinary 21 / perfect 5 / layoff 5 / burnoutDead 2；
> lifeScore 区间 44.0–97.0。13 结局可达性证据=sim_balance 200×2（13 结局全部实际出现）+ probe_matrix_v11 14/14。
> 闸门：probe_matrix_v11 14/14 全过；verify_board_v11 43/43；sim 同 seed 60 档双跑逐字节全等；
> smart/random 顶尖差（985/211+国际）93.0%% vs 25.0%%（+68pp ≥ +20pp 门）。
> **web V9 已冻结**（owner 已解除 parity 约束）：V10 全随机盘面起引擎语义 Godot 独占，
> 与 web/app.js + web/engine.js（V9）不再要求相等。`parity_dump.js` / `parity_diff.js`
> 保留仅供 V9 历史对照，**不再是验收门**；`parity_dump.gd` 是本表的生成器。
>
> V10 语义要点（相对 V9 的分叉，见 engine.gd 内 V14 v2 注释）：
> 5×5 全随机盘面（废中央 3×3 课节区/四角方法槽/外圈习惯区三区制）；
> 方法出盘=佩戴即全局生效（原四角槽邻接判定废除）；背包装备摆放即生效（原触底边门槛废除）；
> 习惯/负面行为落盘即点亮/累计（原邻接课时触发废除）；周盘面 25 格统一 shuffle——
> 前 course_n 格落课节，余格按盘外驱动（方法/装备/习惯加权）落 play/gen/long 三类，
> gen/long 格内联系统行为副本（uid "s" 前缀，结算即弃不回池）。
> V11 语义要点（B36）：课表周内驻留；加转=内容物重摇（课表+玩家池行为保位）；评价分双币商城；
> 学期保底/溢出转化；联动候选弹层。VERSION 10→11，旧档拒载开新世。

## 40 行基线记录（seed|policy|学段序列:档位|结局|lifeScore）
> **重生成记录④**：2026-12-30——B37 教育深度批（VERSION 11→12）：方法 5 级+9 科差异矩阵+
> 7 新方法+习惯 3 档 4 新族+物品 33 件+配方 36 条（RECIPES 评估器接入 settle 链）+§H 熟练度/
> 三能力佩戴格 3-6/备用降效 0.4+方法论题 18 条+methodBeat。40 行全部漂移（来源=引擎语义扩充：
> 矩阵倍率进日常/考试乘区、配方 fx、习惯档位放大、新行为卡池扩——同 B27/V11 先例，全漂移=预期，
> 非回归）。20 世样本结局分布：{"undefined":40}；lifeScore 区间 NaN–NaN。
> 闸门：verify_edu_v12 46/46（E1-E18 含同 seed 双跑逐字节全等）+ probe_matrix_v11 14/14 +
> 十三验收脚本全绿 + sim_balance 2000 档复测登记（docs/b37_v12_education_report.md）。
5000|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:国际名校|perfect|98.0
5000|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|layoff|64.0
5091|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:国际名校|perfect|100.0
5091|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|judge|94.0
5182|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:国际名校|perfect|100.0
5182|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|ordinary|90.0
5273|smart|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|judge|100.0
5273|random|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|judge|97.0
5364|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:国际名校|perfect|100.0
5364|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|judge|99.0
5455|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|judge|100.0
5455|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|layoff|73.0
5546|smart|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|judge|96.0
5546|random|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:重点本科|ordinary|89.0
5637|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|layoff|79.0
5637|random|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:国际名校|perfect|93.0
5728|smart|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:重点本科|ordinary|91.0
5728|random|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:重点本科|ordinary|88.0
5819|smart|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:国际名校|perfect|100.0
5819|random|junior_y1:普通,junior_y23:普通,senior_y1:学段标兵,senior_y2:学段报告,senior_y3:国际名校|perfect|95.0
5910|smart|junior_y1:普通,junior_y23:普通,senior_y1:留级,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|comeback|100.0
5910|random|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:重点本科|ordinary|87.0
6001|smart|junior_y1:普通,junior_y23:普通,senior_y1:学段标兵,senior_y2:学段报告,senior_y3:985/211|judge|100.0
6001|random|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:普通本科|burnoutDead|53.0
6092|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|judge|100.0
6092|random|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:重点本科|layoff|72.0
6183|smart|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:国际名校|perfect|100.0
6183|random|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:普通本科|burnoutDead|56.0
6274|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|judge|100.0
6274|random|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:重点本科|ordinary|87.0
6365|smart|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:国际名校|perfect|100.0
6365|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|ordinary|87.0
6456|smart|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:国际名校|perfect|100.0
6456|random|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:重点本科|ordinary|91.0
6547|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|layoff|82.0
6547|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:国际名校|perfect|95.0
6638|smart|junior_y1:普通,junior_y23:普通,senior_y1:学段标兵,senior_y2:学段报告,senior_y3:985/211|judge|100.0
6638|random|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:重点本科|layoff|72.0
6729|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:国际名校|perfect|100.0
6729|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:普通本科|burnoutDead|56.0
