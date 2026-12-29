# V10 全随机盘面 parity 基线（Godot 独占语义）

> 生成：2026-12-29，`parity_dump.gd -- 20`（seed 5000+91i × smart/random 双策略，40 行）。
> **重生成记录①**：2026-12-29——P1 修复批把周事件「换座位」（seat）从死事件按 desc 既有语义
> 落实为「行为落位强制重摇一次」（engine.gd spin_daily_board seat 块）。seat 命中周额外消费 rng 流，
> 40 行中 9 世命中、8 行漂移（其余 32 行逐行不变）；漂移行与 seat 命中一一对应
> （无 seat 世逐位一致，violations=0，验证探针 tools/_probe_seat.gd），漂移仅源于 seat 生效、零数值调整。
> 闸门：probe_matrix_v10 13 结局可达性矩阵 14/14 全过（重生成后复跑确认）。
> **重生成记录②（本表现行版）**：2026-12-30——B27 平衡批（docs/b27_v10_balance.md）：neg 负面线 3→4（优等生
> neg3 透支线另设）、压力周线 65→50、大考难度系数 EXAM_STAKES（中考 0.435/高考 0.75）、中考/高考补考线收紧、
> FULL_SCORE 1000→300 等比换算（EXAM_SCORE_SCALE 0.3）、perfect/judge/comeback/healthy 结局门槛重校准。
> 40 行全部漂移（来源=平衡批数值调整，非语义改动）；新分布：judge 10 / ordinary 16 / layoff 5 / comeback 3 /
> perfect 2 / zhuanke 2 / smallJoy 1 / burnoutDead 1；lifeScore 区间 39.0–98.0；复读世（junior 段留级重修）在
> 5000|random、6183|random、6729|random 可见（中考落榜→补考→复起=comeback 链落地）。
> 闸门：probe_matrix_v10 14/14 全过（B27 后复跑确认）；sim 4000 档结局分布验收见 docs/b27_v10_balance.md。
> **web V9 已冻结**（owner 已解除 parity 约束）：V10 全随机盘面起引擎语义 Godot 独占，
> 与 web/app.js + web/engine.js（V9）不再要求相等。`parity_dump.js` / `parity_diff.js`
> 保留仅供 V9 历史对照，**不再是验收门**；`parity_dump.gd` 是本表的生成器。
>
> V10 语义要点（相对 V9 的分叉，见 engine.gd 内 V14 v2 注释）：
> 5×5 全随机盘面（废中央 3×3 课节区/四角方法槽/外圈习惯区三区制）；
> 方法出盘=佩戴即全局生效（原四角槽邻接判定废除）；背包装备摆放即生效（原触底边门槛废除）；
> 习惯/负面行为落盘即点亮/累计（原邻接课时触发废除）；周盘面 25 格统一 shuffle——
> 前 course_n 格落课节，余格按盘外驱动（方法/装备/习惯加权）落 play/gen/long 三类，
> gen/long 格内联系统行为副本（uid "s" 前缀，结算即弃不回池）；VERSION 9→10，旧档拒载开新世。

## 40 行基线记录（seed|policy|学段序列:档位|结局|lifeScore）

5000|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:国际名校|perfect|92.0
5000|random|junior_y1:留级,junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:重点本科|comeback|75.0
5091|smart|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|judge|95.0
5091|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|ordinary|74.0
5182|smart|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|ordinary|91.0
5182|random|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:重点本科|ordinary|79.0
5273|smart|junior_y1:普通,junior_y23:普通,senior_y1:学段标兵,senior_y2:学段报告,senior_y3:985/211|ordinary|90.0
5273|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|ordinary|75.0
5364|smart|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|ordinary|90.0
5364|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:国际名校|perfect|82.0
5455|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|judge|94.0
5455|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|ordinary|75.0
5546|smart|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|judge|98.0
5546|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:留级|zhuanke|40.0
5637|smart|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|judge|93.0
5637|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|ordinary|75.0
5728|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|judge|94.0
5728|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|ordinary|75.0
5819|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|judge|92.0
5819|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|ordinary|79.0
5910|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|ordinary|90.0
5910|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|ordinary|83.0
6001|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|ordinary|91.0
6001|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:普通本科|smallJoy|65.0
6092|smart|junior_y1:普通,junior_y23:普通,senior_y1:学段标兵,senior_y2:学段报告,senior_y3:985/211|layoff|73.0
6092|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:普通本科|ordinary|53.0
6183|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|judge|92.0
6183|random|junior_y1:留级,junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:重点本科|layoff|56.0
6274|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|judge|92.0
6274|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:普通本科|burnoutDead|47.0
6365|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|layoff|72.0
6365|random|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:留级|zhuanke|39.0
6456|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|layoff|72.0
6456|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|ordinary|76.0
6547|smart|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|judge|92.0
6547|random|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:重点本科|ordinary|74.0
6638|smart|junior_y1:普通,junior_y23:普通,senior_y1:学段标兵,senior_y2:学段报告,senior_y3:985/211|layoff|72.0
6638|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|ordinary|71.0
6729|smart|junior_y1:普通,junior_y23:普通,senior_y1:学段标兵,senior_y2:学段报告,senior_y3:985/211|judge|95.0
6729|random|junior_y1:普通,junior_y23:留级,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|comeback|88.0

## 分布摘要

- 结局：judge 10 / ordinary 16 / layoff 5 / comeback 3 / perfect 2 / zhuanke 2 / smallJoy 1 / burnoutDead 1
- 高三终档：985/211 25 / 重点本科 12 / 国际名校 3（含留级重修世；中考落榜复起链在 5000|random、6183|random、6729|random、5546|random、6365|random 可见）
- lifeScore 区间：39.0–98.0
- 相对上一版（P1 修复批版）40 行全部漂移——来源=B27 平衡批数值调整（旋钮清单见 docs/b27_v10_balance.md §二），零语义结构改动
- 复现命令：`Godot_v4.5.1-stable_win64_console.exe --headless --path godot --script res://tools/parity_dump.gd -- 20`
  （引擎确定性 rng 注入，同版本输出应与本表逐行一致；语义改动后重新生成并替换本表）
