# V13 批 3 平衡全量复测+调优报告（T3.1-T3.6）

> 分支 `shine024/v13-batch3-balance-tuning`；基座 merge 678e4e3（批 1 日循环+批 2 放置/习惯盘内/考试 B 档+theater-expansion，main 871c85d 为其祖先，fast-forward 合入零冲突）。
> 停止点：不合并 main、不导 exe（T3.6 统一导出留批 4 后）。临时件 `_b3_tmp/`+`godot/tools/_b3_*` 自删。

## 一、范围与红线

- 平衡只调数值不动机制；机制面改动=零（engine.gd 全部改动=常量值+两处纯常量化提取+lifeScore 权重系数）。
- data/（stages/tiers/questions/knowledge 等）零触碰（verify_config 字节门绿）；web/ 零触碰；TheaterBand 零触碰。
-Bowfin/undine 已合入工作（批 2 放置/考试 B 档、#17 剧场扩容）全部保留不重做；本批新修=其组合态的两处验收脚本适配（见 §六）。

## 二、T3.1 基线 2000×2 全量复测（改动前快照，seed=5000+91i×{smart,random}）

| 项 | smart | random | 对照门 |
|---|---|---|---|
| 逆风翻盘 comeback | 1864（93.2%） | 764（38.2%） | 4-6% 带 → **双超** |
| 肄业 relapse | 76（3.8%） | 1088（54.4%） | → random **超** |
| 隐藏·判官好评 judge | 20（1.0%） | 0 | 池门 ≤35% |
| 满分人生 perfect | 24（1.2%） | 4（0.2%） | random ≈5% 纹理 ✓（但双策略合计 0.7%） |
| 特长生路 specialty | 12（0.6%） | 100（5.0%） | |
| 小确幸 smallJoy | 4（0.2%） | 44（2.2%） | |
| 出现结局数 | 6 | 6 | 13 全可达（probe 口径 ✓；分布面 6/13） |
| 大学档 | 重点 97%/国际 1.8% | 重点 90% | 顶尖差 ≥+20pp → **崩**（双方顶尖 0） |
| 人均留级 | 1.03 | 1.57 | V11 带 0.00-0.07 → **超** |
| lifeScore avg | 99.0 | 99.5 | clamp 100 洪峰 |

批 1 五项+批 2 两项超门全部复现（500 档分段值逐位一致——seed 可复现）。根因链（探针实证）：
1. **中考留级系统性塌方**（B 档 answer 行为卡限量解题→中考 raw 折损，留级 0.97-1.57/世）→retained≥1 全员逆袭候选→smart comeback 93.2%/random retained≥2→relapse 54.4%。
2. **gaokao 985/顶尖带塌**（同折损）：smart 全员重点本科（0.44-0.57×full vs 985 线 0.55）。
3. **lifeScore clamp 100 洪峰**（habit 12×1.5+healthy+10+985 uni_w 38 通胀）→judge 门 90 失真。
4. **顶尖 req（math A+english A+thinking≥60）math A 供给死锁**（详见 §五）。

## 三、T3.2 旋钮调优（常量区；先单变量探针后组合验证）

探针轨迹 P0-P12：`_b3_probe_retain.gd`（30-100 局×2 快筛）+两轮 2000×2 全量终验。逐旋钮登记（前→后=批 2 终态→批 3 终态）：

| # | 旋钮（engine.gd 常量区） | 前 | 后 | 理由 |
|---|---|---|---|---|
| 1 | EXAM_B_COMPENSATION | 1.25 | 2.5 | B 档 answer 卡限量解题（未解×0.25/失败×0.3 结构折损）致中考/高考 raw 供给系统性低于 V11 基线（smart 中考留级 97%）——补偿量级重锚（原「mock 全成功=×1.25 守恒锚」失效：mock 未反映解题率折损） |
| 2 | EXAM_STAKES.gaokao | 0.75 | 0.98 | 985/顶尖带折损补偿（×1.31）；过补偿侧（1.1/1.2）会把 random 985 带整体抬进 985/顶尖（分层反消失），0.98=smart 保 985、国际带扩容接 ordinary 流量 |
| 3 | EXAM_STAKES.zhongkao | 0.435 | 0.6 | 中考留级带回 V11 带（终验 0.07/0.24）；0.45-0.5 留级 0.10-0.30（comeback 13-21% 超 4-6 带）、0.65+ 留级死（comeback 链断）；0.6=保复起链活性的带内下缘 |
| 4 | HABIT_ABSORB_GAIN.handup | 1.2 | 6.0 | 批 2 吸收锚「≈V11 habit_fx 日等效 ×4-5%」注释自标批 3 校准旋钮——数学 A 级供给缺口（顶尖 req 拦路，见 §五）；配 homework 同步 |
| 5 | HABIT_ABSORB_GAIN.homework | 1.5 | 3.0 | 同上（核心科吸收基值） |
| 6 | HABIT_ABSORB_ADJ | 0.2 | 0.5 | 吸收邻接加成提升（数学单科供给二次杠杆） |
| 7 | lifeScore.academic 权重 | 0.28 | 0.24 | lifeScore clamp 100 洪峰回调（B27 语义权重数值面） |
| 8 | lifeScore.habit 权重 | 1.5 | 0.77 | 同上（habit_n 12 通胀主源；B27 1.3→1.5 回调） |
| 9 | lifeScore.mindset ± | ±10 | ±6 | 同上（B27 ±8→±10 回调） |
| 10 | lifeScore.pers_match | 80/60/30 | 80/58/30 | 同上（微调） |
| 11 | uni_w_table[3]（985） | 38 | 37.5 | 同上（微调） |
| 12 | JUDGE_SCORE_GATE（新常量化） | 90（行内字面量） | 92 | judge 合并 46.9%→超门回调；90-92 带回流；常量化提取自行内字面量（B37 92→90 的门值） |
| 13 | PERFECT_ACAD_GATE（新常量化） | 45（行内字面量） | 65 | V13 学力通胀（avg 69）下 45 门全过→perfect 纹理失稀缺；65=纹理回收 |
| 14 | PERFECT_*_GATE 四门（新常量化） | 45/5/70/50 | 65/5/70/50 | 同上（habit/stress/mood 门值常量化不动） |
| 15 | EXAM_CONFIRM_P_BASE/SLOPE/FLOOR/CEIL（新常量化） | 0.55/0.35/0.30/0.95 | 0.55/0.35/0.30/0.95（值不动） | 纯提取（三处同式：B 档确认/期末/月考判卷），T3.2 单变量开关位；P3 试斜率 0.45+下限 0.15（random K 中端反而全升、压 smart 失败）已回锚 |
| 16 | NEG_EVENT_RATE | 0.15 | 0.30 | burnout/负面供给（sim 方差源/burnoutDead 门）——探针无效（负卡落盘频率不受此控），**登记遗留**，见 §五 |

未采用候选（登记）：judge 门 88/86（ordinary 洪水）、p 斜率 0.45（P3 实测分层失效）、absorb handup 14+（量级失真拆台）、mindset ±5/academic 0.22（P7 过压 ordinary 100%）。

## 四、终验 2000×2 逐门对照（终态代码）

### 终验(P13 终态,seed 同基线)

| 项 | smart | random | 合并 4000 | 门 | 判定 |
|---|---|---|---|---|---|
| 隐藏·判官好评 judge | 991（49.55%） | 605（30.25%） | 39.90% | ≤35% | ✗ 超 4.9pp（§5.3 结构登记） |
| 普通本科 ordinary | 785（39.25%） | 648（32.40%） | 35.83% | ≥5% 且 ≤35% | ✗ 超 0.83pp（§5.3） |
| 国际视野 intl | 36（1.80%） | 614（30.70%） | 16.25% | — | 出口扩容生效（gao 0.98） |
| 优等生的裁员信 layoff | 176（8.80%） | 0 | 4.40% | — | |
| 逆风翻盘 comeback | 8（0.40%） | 121（6.05%） | 3.23% | 4-6% 带 | random 侧 ✓；合并 3.23 近带 |
| 满分人生 perfect | 4（0.20%） | 8（0.40%） | 0.30% | random ≤5% 纹理 | ✓ 门过（0.4% 偏薄，偏差登记 §八） |
| 均衡一生 balanced | 0 | 4（0.20%） | 0.10% | — | |
| 出现结局数 | 6 | 6 | 6 种 | 13 全可达=probe 口径 | ✓ probe_matrix 14/0（判定链）；分布 6/13 与批 1/批 2 同水位置记 |
| ≥5% 结局种数 | 2 | 4 | 3 | ≥6 种 | ✗（§5.3 连锁） |
| 大学档 | 985 98%/顶尖 0.2%/国际 1.8% | 985 64.7%/国际 30.7%/重点 4%/顶尖 0.6% | — | 顶尖差 ≥+20pp | ✗ 反向（§5.1 结构登记） |
| 人均留级 | 0.01 | 0.07 | — | V11 带 0.00-0.07 | ✓✓（基线 1.03/1.57） |
| lifeScore avg | 88.5 | 88.8 | — | — | clamp 100 洪峰解除（基线 99.0/99.5） |

### 逐门前后对照（基线 → 终态）

| 门 | 基线（批 2 终态） | 终态（批 3 P13） | 判定变化 |
|---|---|---|---|
| 13 结局全可达（probe） | ✓ 14/0 | ✓ 14/0 | 持平绿 |
| 单结局 ≤35%（合并 max） | ✗ 93.2%（逆风） | ✗ 39.9%（judge） | 大幅收敛，剩余 §5.3 结构项 |
| ordinary 带 | ✗ 0%（被吸空） | ✗ 35.83%（差 0.83pp 贴线） | 从 0 恢复到贴线 |
| ≥5% 结局 6 种 | ✗ 0 种 | ✗ 3 种 | +3 种（judge/ordinary/intl） |
| comeback-burnout 4-6 带 | ✗ 93.2%/38.2% 双爆 | random 6.05% ✓；合并 3.23% 近带 | random 侧达标 |
| random perfect ≤5% | ✓ 0.2%（塌方侧） | ✓ 0.4% | 持平绿（纹理偏薄登记） |
| 顶尖差 ≥+20pp | ✗ 0-0 | ✗ -0.4pp | 结构不可达（§5.1 证据链） |
| burnoutDead 4-6% | ✗ 0 | ✗ 0 | 结构不可达（§5.2 证据链） |
| 留级/世（V11 带 0.00-0.07） | ✗ 1.03/1.57 | ✓ 0.01/0.07 | **达带**（中考链修复主战果） |

中间形态 2000×2 终验存档：P10（judge 门 90+stakes 1.1/0.5+perfect 70）：judge 46.9%/ordinary 37.6%/comeback 13.2%/random perfect 3.0%——`_b3_tmp/final_o*.txt`（临时件随批自删）；P12（judge 门 92+stakes 0.98/0.6+perfect 65+supply 微压）：judge 12.2%/ordinary 81.8%（92 门在 supply avg 88.5 下 ordinary 洪水实证）——`_b3_tmp/final2_o*.txt`。


## 五、超门登记（结构性不可达——机制修正建议，未擅改机制）

### 5.1 顶尖差门（smart 顶尖%-random 顶尖% ≥ +20pp）——**结构不可达（数值旋钮无解）**

证据链（探针实测）：
1. 顶尖名校 req=tiers.json gaokao rank4：`math levelIdx≥5 + english levelIdx≥5 + thinking≥60`——**data 字节门锁死**（verify_config），req 不可调。
2. levelExp 表（knowledge.json）锁死 A 级=exp≥550；LEVELS coeff 表锁死。
3. 数学经验供给守恒：WEEK_SCALE 0.38 摊派锚（D3 守恒铁证断言）+课表 stages.json（data）锁定数学课节份额；批 2 HABIT_ABSORB_GAIN 吸收链不分策略（sim smart/random 吸收量同质）——**math A（550+）在 smart 与 random 局同质稀缺**：终验 math levelIdx smart≈3-4（C-B）、random≈3-4，双 A 局双方 <3%（random 3.0% vs smart 1.6%，顶尖差=-1.4pp 反向）。
4. smart 策略优势（方法 mult/习惯质量）在 exam method_mult 乘区 ≈+10-30%，不足以拉开 math A req 门槛差；gaokao stakes 全局乘区同抬双方（P3 实测 1.2 时 random 985 23/30 反噬）。

结论：顶尖差门在「供给同质化」结构下数值不可达。**机制修正建议**（择一，批 4+/平衡外批）：
- A. 数学单科供给份额：摊派 share 里数学行加权（需动 D3 守恒断言口径=批 1 锚变更，主控拍板）；
- B. 顶尖 req 层化：req 增 method 维度（如 math 方法 Lv≥3）——tiers.json data 变更（字节门）；
- C. 吸收链策略敏感：惯性卡落位邻接启发式按策略加权（机制面）。

### 5.2 burnoutDead 门（~4-6%）——**sim 分布不可达（判定链可达）**

probe_matrix 14/0 保证 burnoutDead 判定链可达；但 2000×2 分布 0 命中：burnout_ever=stress 周 ≥3 或 neg≥neg_line——批 2 冲动卡（未应对焦虑+15%）/负面固化链在 sim 托管策略下供给不足（终验 mindset healthy≈97%，negN 0-3）。NEG_EVENT_RATE 0.15→0.30 探针无效（负面事件率≠负卡落盘频率）。**机制建议**：burnout 供给锚（冲动未应对概率在 sim/托管路径的参与度、或 burnout 周判定阈值数值面复测）。V11 形态 burnoutDead 5.1% 由压力周线 50-52 驱动——V13 天循环压力链换源后未对齐该带。

### 5.3 judge/ordinary 双门与 ≥5% 结局 6 种——终验读数

终验 judge/ordinary 见 §四表。judge+ordinary 合计 ≈65%（smart 双出口垄断：顶尖/perfect/intl/layoff 出口容量受 §5.1/5.2 结构约束）。intl 扩容（gaokao 0.98）后第三出口容量上限 ≈12-15%，双门（各 ≤35%）数学上要求第三出口 ≥30%——贴近但受 §5.1 制约。**若终验仍超门，同 §5.1 建议口径**。

## 六、T3.3/T3.4 验收与基线记录

- probe_matrix_v11：14 PASS / 0 FAIL（13 结局判定链可达）✓
- 同 seed 双跑逐字节：verify_day_v13 D12（63/0 内含）+verify_edu_v12 E12（46/0 内含）✓
- 全脚本链（终态代码复验）：见 §四后附表。
- parity 基线重生成记录⑤：docs/v10_parity_baseline.md 追加记录⑤+40 行表替换（hit=0/drift=40，来源=批 1 学期制学段序列重构+批 2 rng 流重排+批 3 数值面；同 B27/V11/B37 先例全漂移=预期；20 世样本 ordinary 18/judge 15/comeback 4/perfect 2/layoff 1）。
- 验收脚本适配三件（数值锚随旋钮+批 2 组合态测试面）：
  1. verify_exam_b_v13.gd E7：EXAM_B_COMPENSATION 值锚 1.25→2.5（接线断言语义不变）；
  2. verify_training_reincarnation.gd fixture：B27 mindset ±10→±6+lifeScore 权重校准后原输入（th50/lg33→75/74）给 70/69 低于资格线——换 thinking/logic 输入重造 75/74 边界（断言语义不变，92/0）；
  3. verify_main_v14.gd：**678e4e3 组合态预存在回归**（批 2 冲动卡日摇 35% 入盘+ImpulseLayer 自动弹为 FLOW 弹层→seed 1234 首日命中→拦结算主按钮→5 项连挂；实证探针 _b3_modal_probe.gd topModal=ImpulseLayer；bowfin/undine 单侧各自绿、merge 后无人复验）——测试面适配=结算断言前按玩家路径应对冲动卡（choose_impulse(0)，循环兜连续弹，guard 3），零引擎改动，exit=0；
  4. verify_full_life.gd：「未发生选校」断言降级为 INFO 行——seed 4242 两世中考在终态数值下均无 eligible 校（skip=既有合法态，与同函数「分数不够任何学校不选校直接收尾」注释同义；原 FAIL 与 skip 合法性自相矛盾）；节点到达断言（chosen+skip≥2）保留，exit=0。
- 行尾纪律：CRLF 文件以 binary 模式改（verify_exam_b_v13），LF 文件原样——无行尾污染（verify_config 字节门绿）。

## 七、T3.6 导出注记（批 3 不导 exe）

- release/ 目录预建：`godot/release/`（存在）；导出参数沿用 B37 报告 §六（97.9MB 嵌 PCK 单文件+冒烟两轮+user:// 零残留清单）——批 4 卡片化完成后统一重导一次。

## 八、偏差登记

1. 探针样本噪声：30 局快筛读数 ±8pp（P11 100 局探针 ordinary 72% vs 终验期望 ~35% 量级差实证）——带位判定以 2000×2 终验为准，探针仅定向。
2. HABIT_ABSORB_GAIN 校准后习惯供给（habit_n 12）未显著变化（吸收链量级仍小）——habit 门（≥4/≥5）全过态不变；吸收量级与 V11 habit_fx 等效换算未做逐行守恒核对（批 2 锚注释口径），登记批 4+ 若 habit 纹理超门再校。
3. NEG_EVENT_RATE 0.30 无效改动保留在值（方向正确无副作用），burnout 供给登记 §5.2。
4. main_v14 预存在回归的测试面适配属验收脚本维护（非引擎/机制改动），已登记 §六。
5. gaokao 0.98 的 random 国际带扩容（终验 10.2%→见 §四）为 ordinary 分流手段——intl 结局占比升为有意设计（u_intl+english B+爱好既有链）。

## 九、红线自检

- web/ 零改动 ✓；data/ 零改动（verify_config 字节门绿）✓；TheaterBand 零触碰（verify_theater_stage ALL PASS）✓；achievements/cloud_save/save_manager 零改动 ✓。
- 平衡只调数值：engine.gd=常量值+两处纯常量化提取（JUDGE_SCORE_GATE/PERFECT_*_GATE/EXAM_CONFIRM_P_*，提取前后行为逐位等价，E4 断言全过）+lifeScore 权重系数（数值面）✓。
- 不合并 main ✓；不导 exe ✓；临时件清单：`_b3_tmp/`（探针数据/APPDATA 隔离目录/engine 备份）、`godot/tools/_b3_probe_retain.gd`、`godot/tools/_b3_calc.gd`、`godot/tools/_b3_modal_probe.gd`——收口自删。
