# B37 教育深度批交付报告（VERSION 11→12）

> 日期：2026-12-30。分支：`shine024/b37-education-depth`（基座 = main 871c85d + 设计分支 merge）。
> 设计依据：`docs/superpowers/specs/2026-12-30-b37-education-depth.md`（693 行，含 §H 深化章）。
> 立意：方法+时间+行为三轴联动——「让玩家真正学到东西」。

## 一、范围落地表（设计 §A-§H → 实现）

| 块 | 设计口径 | 落地 |
|---|---|---|
| §A1 方法五级 | maxLv 3→5，Lv1-3 冻结，Lv4/Lv5 配方门 | methods.json 18 条全 `maxLv:5`；`METHOD_LV_NAMES` 入门→大师；`METHOD_UP_RECIPE_NEED={lv4:2,lv5:5}`；升级门 `method_recipe_gate_ok` 接入全部 6 处升级链（条件达成/顿悟/抽取/学霸笔记/linkPick/check_unlocks），门未过进度封顶保留 |
| §A2/A5 系数常量化 | 公式体收进常量表 | `METHOD_EFFECT` 显式 5 值数组（Lv1-3=V11 代码现值逐位，E2 断言 17 组逐位相等全过）；公式区（compute_daily 课时/自习/全局段 + exam_method + metacog 判卷）全部改查表 |
| §A3 新增 7 方法 | 记忆宫殿/主动回忆系等 | jiaocha 交叉学习 / ziceshi 自我测试 / shuangchong 双重编码 / gongdian 记忆宫殿 / zhuiwen 追问法 / zijiejeshi 自我解释 / mubiao 目标拆解；unlock 新增 `levelAny` 或门类型（A3-N03）；`homeworkPlaced` 新计数器（开放问题 2 裁决：独立计数） |
| §A4 9 科矩阵 | 18×9 全格数值 | `METHOD_SUBJECT_MULT` 全 162 格；考试乘区在 exam_method 同位查表（防 B27 分布二次放大）；新方法科目组 `METHOD_SUBJ_GROUP`（sci/mem/space/item） |
| §B 习惯 3 档+4 族 | HABIT_LV_NEED/TIER_SCALE+睡前复盘/课前预习/午休/数字排毒 | `HABIT_LV_NEED=[4,8,8]`+`HABIT_TIER_SCALE=[1.0,1.5,2.0]`；habitLv 存 state/meta.habitLv（跨学段保留）；nap/digitalDetox 用 `fxTiers` 显式三档（nap Lv3 效率 -1 睡眠惯性真实代价；digitalDetox 心情 -0.5→0→+0.5 戒断曲线）；eveningReview/preview 新行为卡进 BEHAVIORS/池/落位产效；旧 9 族 `tierDescs` 档位文案 |
| §C 物品 33 件 | 装备 12/消耗 12/家庭 9，每件真实机制注释 | equips 24（C1 表 13 行删 hardnote，开放问题 3 裁决）/consumables 24/family 18；新 fx 键 `nightSelf/noiseShield/tidy/pomodoroAux/examChineseBonus/calcPenalty/kewaiRepeat/sleepBoost` 全挂点；消耗品买即用（`apply_edu_consumable`+`usedItemsWeek`）；荧光笔经验 +0 反直觉教育点；计算器 calc 题 -3% 真实代价；家庭 9 件商城上架+fx 全接（含 cousinTutor 按周轮转科零 rng） |
| §D 配方 36 条 | D1 32 条+D0 评估器 | `RECIPES` 常量表（R01-R32+H5 R33-R36）；`eval_recipes` 数据驱动评估器挂 settle_round（compute_daily 前），达成→流水具名行「🔥 配方达成：名——tip」+`counters.recipeHits[配方id]+1`+该方法熟练度 S+1+fx 当周落地（`state.recipeFx`，advance 翻周清）；考试项累积 `recipeExamFx` 至本场考试 |
| §D linkPick 第 4 候选 | 配方深化不稀释三选一 | 达成周 options 追加 `recipeDeepen`，选择后本周 recipeFx ×1.5；未选兜底选项 0 语义不变（verify_board_v11 适配复合分口径后 43/43） |
| §E1 methodBeat | 13 结局回扣最强方法 | endings.json 13 条 `methodBeat` 模板（%s 方法名+%s Lv 名）；finalize_stage 快照 `meta.lastMethod`（lv 最高 tie 取最早）；epilogue 第 3 拍后插入渲染拍 |
| §E2 方法论题 | 72→90，methodLink 权重 | questions.json +18 题（9 科×2，base 沿用 17.5/26.2 惯例）；抽题权重 ×(1+0.5) if 对应方法佩戴；判卷命中（非跳过且 gain>0）→该方法 S+1 |
| §H1 熟练度 | 学会≠永久满效 | 经验来源五路接齐：抽取重复/任务（既有链）+配方达成+方法论题命中（`method_gain_epiphany` 统一入口）；upNeed=lv+1 冻结；等级存 methods 本体与佩戴正交 |
| §H2/H3 三能力格数 | 3-6 格能力驱动 | meta.memory/meta.learning 新键（缺省 20）；`ABILITY_TIERS` 阈值 20/45/70；`derived_equip_slots=clamp(3+floor(tierSum/2),3,6)` 纯函数；create_run 学段进入派生覆盖；供给链=晨读/睡前复盘/记忆方法佩戴（memory）+配方达成/轮换（learning）+学段保底 +5（end_stage） |
| §H4 备用降效 | 40% 三态 | `METHOD_BENCH_RATE=0.4`；`method_rate_of` 三态查表（佩戴 1.0/备用 0.4/未拥有 0）；主线乘区全部 ×rate（邻接/考试/全局段）；盘外基础小加成段（un_eq base）保留原判定不并入（开放问题 8 采用保守口径） |
| §H5 修炼配方 | R33-R36 备用半额奖 S | 4 条入库；R33 备用 feynman+发言邻接→S+2；R35 轮换驻守（equipSwappedFlag 由 game.toggle_equip 置位）；R36 满编判定 |
| §H2 升格线废止 | game.gd 593 删 | 选校 tier_rank 升格 2→3→4 线已删除，equipSlots 全程派生（E16/E18 断言） |
| VERSION | 11→12 | engine.gd + config_loader 双处 bump；旧档拒载链不变（verify_legacy_save 全过）；methods lv clamp 到 maxLv=5 平滑保留（E1） |

## 二、实施裁量与设计偏差登记（制作人审阅点）

1. **feynman Lv4/Lv5 数值倒退修正**：设计 §A2-P07 表值「思考 +1.0(Lv4)/+1.2(Lv5)」低于代码现状 Lv3=+1.2（0.4×lv 线性）——等级升效果降不合法。按 §A1「同一 perLv 系数续写」铁律修正为 +1.6/+2.0。其余 16 组 Lv4/5 表值全部照设计采用（含 P11 考试 1.20/1.24、P03 考试 1.16/1.18 等非严格线性值，显式表落数）。
2. **metacog/ebbinghaus 考试侧续写基准**：设计表值基于 desc 文案口径（+3%→+5%），代码事实为 1.04→1.06 / +2%→+4%；Lv1-3 冻结优先，Lv4/5 按 perLv 续写（metacog 1.07/1.08；ebbing 周结算 +5%/+6%）。
3. **新方法基础效果量**：设计 §A3 只给叙事与矩阵，未给基础效果数值；7 条新方法的基础 fx（hwAdjMult/selfMult/spaceMult/itemMult/listenThink/workMult 及对应考试乘区）为实施批按存量方法量级裁量，矩阵倍率照 §A4 全表叠加。
4. **R29「同课表第 3 周」操作化**：V11 无课表驻留周数计数器，实现为「本周零加转」（免费配额未动+无付费加转）。
5. **web/data 字节门退役**：web 端已冻结（制作人拍板），B37 数据只落 godot 侧，verify_config 字节比对门改为冻结豁免提示（B34「三份同步」先例终止）；parity 纪律由 verify_edu E12 同 seed 双跑+v10_parity_baseline.md 继续承担。
6. **消耗品买即用**：C2 12 件采用「购买即使用并记 usedItemsWeek」而非入库存储（UI 消耗品栏不加新交互；talk 维持既有库存模型并补 usedItemsWeek 记录）。eyedrop「清除一次」实现为当周免疫（advance 翻周失效）。
7. **习惯 examFx 档位化范围**：fxTiers 内 examFx 生效（eveningReview Lv3 考试+1% 等）；存量 9 族 examFx 不随 HABIT_TIER_SCALE 放大（保守，防 B27 分布二次扰动，平衡批可复评）。
8. **装备取 12 条**：C1 表 13 行删 hardnote（与 cornell/notes 语义最近，设计建议项）。

## 三、验收终态

| 门 | 结果 |
|---|---|
| verify_edu_v12（新，E1-E18） | **46 PASS / 0 FAIL**（含 E12 同 seed 双跑逐字节全等、E2 Lv1-3 十七组逐位冻结、E8 36 配方全构造达成+具名行+R30 腺苷债+R31 零经验） |
| 十三既有脚本 | config/content/save/full_life/legacy_save/achievements/title/secondary_ui(115)/training_reincarnation(92)/ui_flow/main_v14/board_v11(43)/theater_stage 全绿（适配 3 处：config 计数与字节门退役、save lv clamp 5、board_v11 V12 兜底复合分口径） |
| probe_matrix_v11 | 14/14 |
| sim_balance 2000 档复测（random） | 登记：普通本科 51.25%/裁员信 13.75%/满分 12.3%/判官 6.65%/又倒工位 6.55%/专科 3.9%/特长 2.35%/小确幸 1.8%/逆风 1.0%/功成身病 0.35%/肄业 0.1%；人均留级 0.03；学力 avg 62.7；lifeScore avg 83.1；习惯 avg 10.3 |
| parity 基线 | v10_parity_baseline.md 重生成记录④：40 行全漂移（语义扩充预期，同 B27/V11 先例）；20 世样本 perfect 12/judge 10/ordinary 8/layoff 6/burnoutDead 3/comeback 1，lifeScore 53.0–100.0 |

**分布漂移定性（2000 档 vs V11 random 基线 55.5%）**：普通本科 51.25%（-4.25pp），满分/裁员信/判官带上移——来源=习惯 3 档放大+新行为卡 2 张（点亮数 avg 升至 10.3）+方法矩阵使强科更强调。方向=教育深度放大正向产出，无结局消失（11 结局全在）。**按任务口径登记不硬调，平衡微调留批 3**（可调旋钮：HABIT_TIER_SCALE 顶格、新方法基础效果量、矩阵考试侧参与度）。

## 四、教育语义审查清单（§G2 逐条）

- [x] **高中生可照做**：18 方法 desc 全部含五级阶梯具体动作（时长/频次/工具：「每天 12 词+周三周四各 1 篇」「周日晚上花 10 分钟写死在纸上」）；4 新习惯族 desc 含操作（闭眼 3 分钟过电影/定 20 分钟闹钟/游戏机放客厅）。
- [x] **真实机制**：每条可指名——检索练习（ziceshi）/间隔效应（kewai/ebbinghaus）/精细加工（zhuiwen）/睡眠巩固（eveningReview/nap）/照度警觉（lamp）/腺苷遮蔽（coffee/R30）/注意力残留（digitalDetox）/情境一致（deskcorner）/社会促进（librarytrip）/同伴脚手架（cousinTutor）/测试效应（mockpaper）/标记≠记住（highlighter）。
- [x] **科目差异可解释**：矩阵 18 行各附一行「为什么」（错因可归档 vs 语感弥散；序列记忆 vs 理解不按曲线衰减；输出即练习 vs 手上懂）；contest 数/语=2.86≈3 倍体感锚（E4 断言）。
- [x] **配方可反推**：36 条流水行格式「🔥 配方达成：名——tip」，条件全部具名（方法×行为/方法×方法/物品×方法/行为×物品/时间×方法/负面×物品六组）；E8 断言 36/36 具名行落地。
- [x] **代价真实**：nap Lv3 效率 -1（睡眠惯性）/coffee 下周体力 -3（腺苷债）/计算器 calc 题 -3%/digitalDetox Lv1 心情 -0.5（戒断不适）/rulecorner 心情 -2（规则摩擦）——E6/E7/E8 断言钉死。
- [x] **年代合规**：33 件 reality 物品全部 2001 年可购（白噪音磁带机/复读机/庞中华字帖/双铃闹钟）；digitalDetox desc 写「游戏机/电视」无智能手机词；系统物仅 aiTablet（既有）。
- [x] **不稀释 V11**：linkPick 三选一框架不变（仅追加第 4 候选）；课表驻留/加转/评价分语义零改动；habitTrack 点亮链复用；盘面结构零改动。

## 五、红线与遗留

- 红线：web/ 零改动（字节门退役是 godot 侧验收脚本适配）；engine 改动集中在常量区+公式查表点+配方评估器；不合并 main（由主控执行）；未导 exe。
- 遗留登记：
  1. 2000 档分布漂移（-4.25pp 普通本科）待批 3 平衡回补，旋钮见 §三；
  2. 方法面板 Lv 名/配方门进度已接线，习惯档位数 UI 显示未加（习惯栏结构不动边界内，后续批补）；
  3. 配方深化 ×1.5 对字典型 fx（expBy/courseThink）整体乘、对 recipeExamFx 不生效（本场考试项不加深）——如需深化考试项留批 3；
  4. R29 驻留周数计数器若后续要真「同课表 3 周」语义，需 counters 新键（本批操作化为零加转周）；
  5. grandpaBooks/quietroom 事件主源未接线（商城兜底可购），事件钩子留后续批。
- 临时件：`_b37_endings.js`/`_b37_parity.js` 已自删；无残留。
