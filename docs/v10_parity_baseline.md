# V10 全随机盘面 parity 基线（Godot 独占语义）

> 生成：2026-12-29，`parity_dump.gd -- 20`（seed 5000+91i × smart/random 双策略，40 行）。
> **重生成记录**：2026-12-29 二次生成——P1 修复批把周事件「换座位」（seat）从死事件按 desc 既有语义
> 落实为「行为落位强制重摇一次」（engine.gd spin_daily_board seat 块）。seat 命中周额外消费 rng 流，
> 40 行中 9 世命中、8 行漂移（其余 32 行逐行不变）；漂移行与 seat 命中一一对应
> （无 seat 世逐位一致，violations=0，验证探针 tools/_probe_seat.gd），漂移仅源于 seat 生效、零数值调整。
> 闸门：probe_matrix_v10 13 结局可达性矩阵 14/14 全过（重生成后复跑确认）。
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

5000|smart|junior_y1:普通,junior_y23:稳步向上,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|layoff|69.0
5000|random|junior_y1:普通,junior_y23:稳步向上,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|layoff|52.0
5091|smart|junior_y1:普通,junior_y23:稳步向上,senior_y1:学段标兵,senior_y2:学段报告,senior_y3:985/211|layoff|73.0
5091|random|junior_y1:普通,junior_y23:普通,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:重点本科|ordinary|76.0
5182|smart|junior_y1:普通,junior_y23:稳步向上,senior_y1:学段标兵,senior_y2:学段报告,senior_y3:985/211|layoff|69.0
5182|random|junior_y1:普通,junior_y23:稳步向上,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:重点本科|layoff|57.0
5273|smart|junior_y1:普通,junior_y23:稳步向上,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|ordinary|92.0
5273|random|junior_y1:普通,junior_y23:稳步向上,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|layoff|67.0
5364|smart|junior_y1:普通,junior_y23:稳步向上,senior_y1:学段标兵,senior_y2:学段报告,senior_y3:985/211|layoff|72.0
5364|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|ordinary|70.0
5455|smart|junior_y1:普通,junior_y23:稳步向上,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|layoff|72.0
5455|random|junior_y1:普通,junior_y23:稳步向上,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|layoff|53.0
5546|smart|junior_y1:普通,junior_y23:稳步向上,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|layoff|70.0
5546|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|layoff|50.0
5637|smart|junior_y1:普通,junior_y23:学段标兵,senior_y1:学段标兵,senior_y2:学段报告,senior_y3:985/211|layoff|72.0
5637|random|junior_y1:普通,junior_y23:稳步向上,senior_y1:普通,senior_y2:学段报告,senior_y3:国际名校|intl|68.0
5728|smart|junior_y1:普通,junior_y23:稳步向上,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|ordinary|89.0
5728|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|ordinary|63.0
5819|smart|junior_y1:普通,junior_y23:稳步向上,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|layoff|71.0
5819|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|layoff|57.0
5910|smart|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|ordinary|88.0
5910|random|junior_y1:普通,junior_y23:稳步向上,senior_y1:普通,senior_y2:学段报告,senior_y3:985/211|ordinary|71.0
6001|smart|junior_y1:普通,junior_y23:稳步向上,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|ordinary|90.0
6001|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|ordinary|61.0
6092|smart|junior_y1:普通,junior_y23:稳步向上,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|ordinary|90.0
6092|random|junior_y1:普通,junior_y23:稳步向上,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|layoff|52.0
6183|smart|junior_y1:普通,junior_y23:稳步向上,senior_y1:学段标兵,senior_y2:学段报告,senior_y3:985/211|ordinary|88.0
6183|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|ordinary|69.0
6274|smart|junior_y1:普通,junior_y23:学段标兵,senior_y1:学段标兵,senior_y2:学段报告,senior_y3:985/211|ordinary|89.0
6274|random|junior_y1:普通,junior_y23:稳步向上,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|layoff|53.0
6365|smart|junior_y1:普通,junior_y23:稳步向上,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|ordinary|88.0
6365|random|junior_y1:普通,junior_y23:稳步向上,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:重点本科|layoff|49.0
6456|smart|junior_y1:普通,junior_y23:稳步向上,senior_y1:学段标兵,senior_y2:学段报告,senior_y3:985/211|ordinary|92.0
6456|random|junior_y1:普通,junior_y23:稳步向上,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:国际名校|intl|77.0
6547|smart|junior_y1:普通,junior_y23:学段标兵,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|ordinary|91.0
6547|random|junior_y1:普通,junior_y23:稳步向上,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:国际名校|burnoutTop|62.0
6638|smart|junior_y1:普通,junior_y23:学段标兵,senior_y1:稳步向上,senior_y2:学段报告,senior_y3:985/211|ordinary|90.0
6638|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:重点本科|layoff|51.0
6729|smart|junior_y1:普通,junior_y23:稳步向上,senior_y1:学段标兵,senior_y2:学段报告,senior_y3:985/211|ordinary|90.0
6729|random|junior_y1:普通,junior_y23:普通,senior_y1:普通,senior_y2:学段报告,senior_y3:国际名校|burnoutTop|60.0

## 分布摘要

- 结局：layoff 18 / ordinary 18 / burnoutTop 2 / intl 2（sim 策略不练 thinking/logic，
  perfect/specialty/comeback 等构造可达——见 probe_matrix_v10 结局可达性矩阵 14/14 全过）
- 高三终档：985/211 22 / 重点本科 14 / 国际名校 4
- lifeScore 区间：49.0–92.0
- 相对上一版（seat 生效前）漂移 8 行：5182|smart 71→69、5546|smart 88(ordinary)→70(layoff)、
  5546|random 53→50、5637|smart 94(ordinary)→72(layoff)、5728|smart 70→89、5819|smart 92(ordinary)→71(layoff)、
  5910|random 70(重点本科)→71(985/211)、6638|random 52→51——全部落在 seat 命中世（9/40），
  漂移仅源于换座位事件按既有语义生效，零平衡数值调整
- 复现命令：`Godot_v4.5.1-stable_win64_console.exe --headless --path godot --script res://tools/parity_dump.gd -- 20`
  （引擎确定性 rng 注入，同版本输出应与本表逐行一致；语义改动后重新生成并替换本表）
