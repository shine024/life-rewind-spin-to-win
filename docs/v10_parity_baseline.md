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

> **重生成记录⑤（本表现行版）**：2026-12-31——V12 日循环批 1（一转=一天/学期制 12 学期：junior_y23 拆 y2/y3、
> 学段序列 junior_y1→junior_y2→junior_y3→senior_*，档位表 grades/senior 换源）+V13 批 2（考试 B 档两层模型/
> 放置吸收/冲动盲盒）+V13 批 3 平衡校准（EXAM_B_COMPENSATION 1.25→2.5、EXAM_STAKES gaokao 0.75→0.98/zhongkao
> 0.435→0.65、HABIT_ABSORB_GAIN handup 1.2→6.0/homework 1.5→3.0、HABIT_ABSORB_ADJ 0.2→0.5、lifeScore 权重
> academic 0.28→0.24/habit 1.5→0.8/mindset ±10→±6、PERFECT_ACAD_GATE 45→75——旋钮逐项见
> docs/v13_batch3_balance_report.md）。40 行全部漂移（hit=0/drift=40；来源=批 1 学期制学段序列重构+批 2 rng 流
> 重排+批 3 数值面——同 B27/V11/B37 先例，全漂移=预期，非回归）。20 世样本结局分布：
> ordinary 17 / judge 15 / comeback 4 / intl 2 / layoff 2（lifeScore 76.0-93.0，P13 终态复生成）。闸门：probe_matrix_v11 14/14 +
> verify_day_v13 63/0 + verify_exam_b_v13 50/0 + verify_edu_v12 46/0 + verify_board_v11 43/0 + 全脚本链绿。
> **重生成记录⑦（本表现行版）**：2027-01-02——V15 D1-B 顶尖层化（拍板 D1=B+A）：tiers.json gaokao
> u_top req 改「核心 3 科中 2 科达 A」（subjectsCount.of 科目域=语/数/英；旧=数学+英语双 A）+
> 新增 u_qh「顶尖名校·清北线」0.72（math ≥650+双 A+thinking 60）/u_peak「巅峰名校·全国榜」0.78
> （math ≥750 溢出档+双 A+thinking 65），rank 5/6、bonus global 1.15/1.2；tier_req_met 增 subjectsExp
> 原始经验门（A 门拆档 550/650/750 的 650/750 档载体）与 subjectsCount.of 域参数（缺省全科零漂移）。
> MATH_SUPPLY_SHARE 1.45 保持——1.45→1.6 步进留 §3.6 合并复测口按门（双 A 差 ≥+2pp/顶尖合并 ≥2%%/留级带 0.00-0.07）判定。
> 40 行漂移 hit=0/drift=40（rng 流零改动）。漂移来源=两段累积：①记录⑤之后入库的 V14 阶段3（T10 事件链/
> T11 隐藏特质/T12 兴趣班/T13 结局 32 条/T14 五维总评——兴趣班与价值观/幸福感面改写普通世路径与变体命中，
> 当时未随批重生成基线，本批补账）；②本批 D1-B tier 判定面（顶尖段世档位/结局/lifeScore 重判）。
> 20 世×2 策略样本结局分布：gentleRhythm 14 / judge 13 / intl 7 / sharedWall 2 / layoff 2 / radioNight 2
> （变体名=结局 id 收录，普通本科族被变体替代所致；顶尖名校档 2 世=5091/5182 smart——2of3A 通路首个小样本信号）。闸门：verify_board_v11 57/0（含 V15 DSL 6 断言）+probe_matrix_v11 14/14。

> **重生成记录⑧（本表现行版）**：2027-01-02——V15 D2-A/C 风险侧供给链（拍板 D2=A+C）：冲动未应对
> 曲线化（IMPULSE_UNHANDLED_STRESS_CURVE 1.5/CAP 9.0——首日 +2 次日 +3 再 +4.5 棘轮，应对日清零）+
> 负面落位透支（NEG_LAND_BURNOUT 1.0/张）+清负泄压阀（NEG_CLEAR_BURNOUT_RELIEF 1.0——错题本/订正贴/
> 吞噬卡同源 remove_negative_copy）+负面滞留周结（NEG_STALL_BURNOUT 1.0——weekAccum.negPlacedCount>0
> 时 burnout +1）；新常量全在常量区+注释。40 行漂移 hit=0/drift=40（来源=D2 数值面：压力/
> burnout 曲线改写冲动滞留世与负卡落盘世的 stat 路径与判定；rng 流零改动）。
> 闸门：verify_board_v11 63/0（含 V16 D2 风险链 6 断言：曲线+2/+3/+4.5/应对清零/落位透支/泄压 floor0/周滞留）。

## 40 行基线记录（seed|policy|学段序列:档位|结局|lifeScore）（重生成记录⑧ 现行版，2027-01-02）
5000|smart|junior_y1:普通,junior_y2:学段报告,junior_y3:稳步向上,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:985/211|layoff|79.0
5000|random|junior_y1:稳步向上,junior_y2:学段报告,junior_y3:普通,senior_y1:体育/艺术特长,senior_y2:学段报告,senior_y3:顶尖名校|burnoutTop|78.0
5091|smart|junior_y1:学段标兵,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:顶尖名校|burnoutTop|82.0
5091|random|junior_y1:普通,junior_y2:学段报告,junior_y3:普通,senior_y1:体育/艺术特长,senior_y2:学段报告,senior_y3:顶尖名校|burnoutTop|82.0
5182|smart|junior_y1:学段标兵,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:顶尖名校|burnoutTop|82.0
5182|random|junior_y1:普通,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:985/211|layoff|77.0
5273|smart|junior_y1:学段标兵,junior_y2:学段报告,junior_y3:普通,senior_y1:普通高中,senior_y2:学段报告,senior_y3:顶尖名校|burnoutTop|81.0
5273|random|junior_y1:学段标兵,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:985/211|layoff|75.0
5364|smart|junior_y1:普通,junior_y2:学段报告,junior_y3:普通,senior_y1:普通高中,senior_y2:学段报告,senior_y3:985/211|layoff|75.0
5364|random|junior_y1:普通,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:国际名校|burnoutTop|78.0
5455|smart|junior_y1:普通,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:顶尖名校|burnoutTop|81.0
5455|random|junior_y1:普通,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:国际名校|burnoutTop|74.0
5546|smart|junior_y1:学段标兵,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:985/211|layoff|78.0
5546|random|junior_y1:学段标兵,junior_y2:学段报告,junior_y3:普通,senior_y1:体育/艺术特长,senior_y2:学段报告,senior_y3:国际名校|burnoutTop|75.0
5637|smart|junior_y1:普通,junior_y2:学段报告,junior_y3:普通,senior_y1:普通高中,senior_y2:学段报告,senior_y3:985/211|layoff|82.0
5637|random|junior_y1:稳步向上,junior_y2:学段报告,junior_y3:普通,senior_y1:体育/艺术特长,senior_y2:学段报告,senior_y3:985/211|layoff|79.0
5728|smart|junior_y1:学段标兵,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:985/211|layoff|76.0
5728|random|junior_y1:学段标兵,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:985/211|layoff|75.0
5819|smart|junior_y1:稳步向上,junior_y2:学段报告,junior_y3:普通,senior_y1:普通高中,senior_y2:学段报告,senior_y3:985/211|layoff|75.0
5819|random|junior_y1:学段标兵,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:顶尖名校|burnoutTop|83.0
5910|smart|junior_y1:稳步向上,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:985/211|layoff|77.0
5910|random|junior_y1:学段标兵,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:985/211|layoff|78.0
6001|smart|junior_y1:学段标兵,junior_y2:学段报告,junior_y3:普通,senior_y1:普通高中,senior_y2:学段报告,senior_y3:顶尖名校|burnoutTop|82.0
6001|random|junior_y1:普通,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:985/211|layoff|77.0
6092|smart|junior_y1:稳步向上,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:顶尖名校|burnoutTop|80.0
6092|random|junior_y1:普通,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:国际名校|burnoutTop|76.0
6183|smart|junior_y1:普通,junior_y2:学段报告,junior_y3:普通,senior_y1:普通高中,senior_y2:学段报告,senior_y3:顶尖名校|burnoutTop|80.0
6183|random|junior_y1:普通,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:985/211|layoff|79.0
6274|smart|junior_y1:普通,junior_y2:学段报告,junior_y3:普通,senior_y1:普通高中,senior_y2:学段报告,senior_y3:顶尖名校|burnoutTop|80.0
6274|random|junior_y1:学段标兵,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:985/211|layoff|77.0
6365|smart|junior_y1:普通,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:985/211|layoff|76.0
6365|random|junior_y1:学段标兵,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:国际名校|burnoutTop|75.0
6456|smart|junior_y1:学段标兵,junior_y2:学段报告,junior_y3:普通,senior_y1:普通高中,senior_y2:学段报告,senior_y3:985/211|layoff|80.0
6456|random|junior_y1:学段标兵,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:985/211|layoff|78.0
6547|smart|junior_y1:普通,junior_y2:学段报告,junior_y3:普通,senior_y1:普通高中,senior_y2:学段报告,senior_y3:顶尖名校|burnoutTop|81.0
6547|random|junior_y1:普通,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:985/211|layoff|79.0
6638|smart|junior_y1:学段标兵,junior_y2:学段报告,junior_y3:普通,senior_y1:普通高中,senior_y2:学段报告,senior_y3:985/211|layoff|80.0
6638|random|junior_y1:稳步向上,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:985/211|layoff|80.0
6729|smart|junior_y1:稳步向上,junior_y2:学段报告,junior_y3:普通,senior_y1:普通高中,senior_y2:学段报告,senior_y3:顶尖名校|burnoutTop|84.0
6729|random|junior_y1:稳步向上,junior_y2:学段报告,junior_y3:普通,senior_y1:文科重点高中,senior_y2:学段报告,senior_y3:国际名校|burnoutTop|77.0
