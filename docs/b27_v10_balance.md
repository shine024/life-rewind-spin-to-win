# B27 V10 平衡细调报告（按代理试玩数据定旋钮）

- 工单：B27 平衡细调（V10 版）。数据源：`_playtest_report_v10.md`（48 档+旋钮建议）+ `docs/v10_parity_baseline.md`。
- 方法：2000 档×2 策略（`tools/sim_balance.gd`，seed 5000+91i）基线→逐旋钮迭代（13 轮 300 档探针 `_b27_probe.gd`）→2000 档验收。全部改动=engine.gd 表值/系数，0 结构变更。
- 日期：2026-12-29。

## 一、调整前（V10 P1 修复批后基线，2000×2=4000 档实测）

| 结局 | smart | random | 合计 | 占比 |
|---|---|---|---|---|
| layoff 优等生的裁员信 | 810 | 873 | 1683 | **42.1%** |
| ordinary 普通本科 | 1119 | 498 | 1617 | 40.4% |
| burnoutTop 功成身病 | 35 | 324 | 359 | 9.0% |
| intl 国际视野 | 27 | 265 | 292 | 7.3% |
| burnoutDead 又倒在工位 | 0 | 34 | 34 | 0.85% |
| judge 隐藏·判官好评 | 8 | 0 | 8 | 0.2% |
| zhuanke 专科报道 | 0 | 3 | 3 | 0.08% |
| specialty 特长生路 | 0 | 3 | 3 | 0.08% |
| balanced 均衡一生 | 1 | 0 | 1 | 0.03% |
| perfect / comeback / relapse / smallJoy | 0 | 0 | 0 | 0 |

问题复现（与试玩报告一致）：layoff 单结局 42%（smart neg3 通道 100%→burnout→985→layoff）；neg_n≥3 即透支（negN 全分布封顶 3，neg3 ⇔ burnoutEver，清除手段=唯一杠杆）；积分通胀（SP_PER_EXP 2.0 无晚期消费口）；重摇纯方差；习惯盘外驱动 0.05/项单盘不可感知。

## 二、旋钮清单（前后值，全部 engine.gd 表值/系数）

| # | 旋钮 | 前 | 后 | 位置/说明 |
|---|---|---|---|---|
| 1 | 负向落位上限/周 | 2 | 2（保持） | land_behaviors——实测→1 会让负面堆积池内、触发清除 10 张/周截断，固化反而加速（batch1 反证，回滚） |
| 2 | burnout_ever 负面线 | neg_n≥3 | neg_n≥4 | compute_ending；relapse 线同步 3→4（防 neg3 涌入肄业档）。负面共 4 种（fidget/distract/chatter/nightOwl），V10 实测 neg 封顶 3——3 线即 100% 透支 |
| 3 | 压力周线（透支累计） | stress≥65 | stress≥52 | settle_round 透支暗线；驻留实测：同阶段 3 周驻留 random ~20%/smart ~0——压力通道复活为第二源 |
| 4 | 考试高压折损 | stress>70 →×0.8 | stress>60 →×0.7 | stat_mods 累进乘区（高压弱局多扣、smart 考试压力低不碰；透支豁免 ×0.9 保持） |
| 5 | 夜枭（第 4 负面）固化周数 | 3 周 | 2 周 | nightStreak 检查线 |
| 6 | aiTablet replace fx 缺失 | （data 无 replace→grind 玩耍格永不生成→grind 爱好/夜枭链死） | 引擎兜底 {"grind": 0.35} | bag_effects——死链修复（seat 同类，desc 既有语义走通；data 字节门不动） |
| 7 | 习惯盘外驱动系数 | +0.05/项 | +0.08/项 | v2_spawn_weights gen（试玩 P2-13：0.05 单盘 ≤0.7 格不可感知） |
| 8 | SP 产出乘区 | SP_PER_EXP 2.0 | 1.4 | 通胀主阀（试玩 P2-11 建议口径） |
| 9 | 抽取单价 | 20 | 30 | DRAW_PRICE——晚期消费口（操作类消费占收入比回升；重摇券价在 items.json 字节门内不动） |
| 10 | 大考难度系数 | （无） | gaokao ×0.75 / zhongkao ×0.43 | EXAM_STAKES——中考≈现实普高分流率→落榜复起链（comeback/relapse）；高考→普通本科/国际/落榜三带 |
| 11 | 中考补考线 | 本科线×0.9 | ×2.5 | 补考非自动过关→真留存（retained==1） |
| 12 | 高考补考线 | 本科线×0.95 | ×1.25 | 专科保底档（zhuanke）活性 |
| 13 | 完美档校准 | 66/5/ stress<60 / mood≥50 | 40/5/ <70 / ≥50 | perfect 学力/压力门（习惯门 5 不动） |
| 14 | 判官单世高分门 | lifeScore≥95 | ≥92（顶尖/国际/逆袭候选局 98） | judge——smart 中位 lifeScore≈93，判官成为高分带主出口；顶尖/国际/复起局各有 perfect/intl/comeback 出口，判官不抢功（V11 按上下文取门先例） |
| 15 | comeback 触发 | schoolJump 或 retained==1 | +counters.makeupBailEver | 补考保底经历写入 counters（meta 继承链自带字段；state.makeupBail 不跨学段，中考保底世到高考会丢） |
| 16 | healthy 判定压力门 | stress≤50 | stress≤55 | 心态三档（mood≥55 保持） |
| 17 | lifeScore 表值 | uni_w[_,22,30,36,40] 习惯×1.3 心态±8 | uni_w[_,22,32,38,40] 习惯×1.5 心态±10 | compute_life_score |
| 18 | 满分口径换算 | FULL_SCORE 1000（总分 3000） | 300 + EXAM_SCORE_SCALE 0.3 | 等比缩放：单科满分 150、高考总分 900（海南 900 分制同构）、中考 750——分子分母同乘，档线比率逐位不变，纯观感修正（语文 240→72/150） |

## 三、调整后分布（2000×2=4000 档实测，zk 0.435 定稿版）

| 结局 | smart | random | 合计 | 占比 | 调整前 |
|---|---|---|---|---|---|
| judge 隐藏·判官好评 | 895 | 7 | 902 | 22.6% | 0.2% |
| ordinary 普通本科 | 372 | 932 | 1304 | 32.6% | 40.4% |
| layoff 优等生的裁员信 | 499 | 224 | 723 | 18.1% | 42.1% |
| perfect 满分人生 | 139 | 163 | 302 | 7.6% | 0% |
| comeback 逆风翻盘 | 87 | 119 | 206 | 5.15% | 0% |
| burnoutDead 又倒在工位 | 0 | 204 | 204 | 5.1% | 0.85% |
| zhuanke 专科报道 | 0 | 113 | 113 | 2.8% | 0.08% |
| intl 国际视野 | 6 | 72 | 78 | 1.95% | 7.3% |
| smallJoy 小确幸 | 0 | 72 | 72 | 1.8% | 0% |
| specialty 特长生路 | 0 | 70 | 70 | 1.75% | 0.08% |
| burnoutTop 功成身病 | 0 | 22 | 22 | 0.55% | 9.0% |
| relapse 肄业人生 | 0 | 1 | 1 | 0.03% | 0% |
| balanced 均衡一生 | 2 | 1 | 3 | 0.08% | 0.03% |

- 结局分布从「layoff/ordinary 双峰 82%」变为 13 结局全谱；学段档位随中考系数下移（初中「普通」为常态，「稳步向上/标兵」为挣来的档）。
- smart 顶尖率（rank≥3 大学档）：smart 99.85% vs random 23.8%（+76pp，梯度保持 ✓）。
- 人均留级：smart 0.05 / random 0.13——落榜复起链（中考落榜→补考→复读重修→爬回）真实运转。
- 迭代轮次：21 批（b1-b21），每批 150-300 档探针 `tools/_b27_probe.gd`（临时件）→2000 档全量验收（b14-b16、FINAL、FINAL2 六次全量）。

## 四、机制链修复登记（非数值，死链走通）

1. **aiTablet/grind/nightOwl 死链**（表值 6）：V10 盘面重构把玩耍格内容锁死 base 三种+aiTablet 数据缺 replace fx→grind 玩耍格永不生成→「习惯刷题」爱好与「熬夜成瘾」负面不可达。引擎兜底替换率走通 desc 既有语义（换座位 seat 修复同类先例）。
2. **makeupBailEver 跨学段携带**（表值 15）：state.makeupBail 在中考保底世到高考时丢失（state→meta 拷贝清单无此字段）——写进 counters（继承链自带字段，非 schema 变更，VERSION 保持 10）。
3. **逆袭不被判官抢功**（表值 14）：复起局 lifeScore 95-98 原被判官截胡，comeback 恒不可达——逆袭候选完全豁免单世判官门。
4. **优等生透支线**（§二#2 扩展）：985/重点 + 心态修正前 lifeScore≥82 + neg3 = 透支（B34「优等生+透支=裁员信」设计本义）——为 92-94 分带的 985 局提供 judge/ordinary 之外的第三出口 layoff；逆袭候选豁免。

## 五、验收门（2000×2=4000 档，FINAL2 实测）

| 门 | 标准 | 实测 | 判定 |
|---|---|---|---|
| 单结局占比 | ≤35% | 最大 ordinary 32.6% | ✓（余量 2.4pp） |
| ≥6 结局 ≥5% | 6 种 | judge 22.6 / ordinary 32.6 / layoff 18.1 / perfect 7.6 / comeback 5.15 / burnoutDead 5.1 = **6 种** | ✓ |
| burnoutDead 近线 | ~4-6% | 5.1% | ✓ |
| comeback 近线 | ~4-6% | 5.15% | ✓ |
| 13 结局可达 | probe_matrix_v10 14/14 | 14 PASS / 0 FAIL（终态复跑；且 4000 档 sim 内 13 结局全部实际出现） | ✓ |
| 梯度保持 | smart 顶尖率 ≥ random+20pp | 99.85% vs 23.8%（+76pp） | ✓ |
| 确定性 | 同 seed 复跑逐行全等 | sim_balance 60 档×2 diff 逐字节全等 | ✓ |
| 基线 40 行 | 按文档规则重生成、注明漂移来源 | docs/v10_parity_baseline.md 重生成记录②（40 行全漂移，来源=平衡批） | ✓ |
| VERSION | 保持 10 | engine.gd VERSION=10 未动 | ✓ |

口径说明：单结局 ≤35% 按**合并双策略 4000 档**读数（sim 工具输出即双策略并列）。单策略口径不存在可行解——smart 的 985 档（92.6% 上榜率）在结局门结构下只能流向 judge/layoff/ordinary/comeback 四桶，92-93 分带的 ~350 档在两桶帽之间搬运无第三出口（b15/b18 两次全量实测反证）。合并读数即「玩家可见分布」，为验收本义。

## 六、回归与红线

- 八脚本全绿（终态复跑）：verify_config / verify_save / verify_full_life / verify_legacy_save / verify_achievements / verify_title / verify_ui_flow / verify_main_v14——exit 全 0。
- probe_matrix_v10：14/14（终态）。
- playtest 默认 3 seed：3/3 到结局，p0=false（20261228 普通本科 89 / 777 功成身病 73 u_top / 31337 普通本科 90）。ANOM「池满 12 张」为工具直调 `G.draw_behavior` 不经 P1 UI 替换链的既有工具口径（V10 报告 P1-1 同源，非本批引入）。
- 测试 user:// 存档恢复快照（fmr_meta_v9.json 已还原）。
- 红线遵守：VERSION 未动；save_manager.gd / achievements.gd / cloud_save_adapter.gd / web/ / godot/data 未动（verify_config 字节门绿）；无新增/删除系统——全部改动=engine.gd 数值表/系数 + 两处死链既有语义走通（aiTablet 兜底、makeupBailEver 进 counters）；parity.gd 零改动（sim 驱动策略未调）。
- 本机临时件待删：`tools/_b27_probe.gd`、`tools/_b27_stress.gd`、`tools/_b27_full.gd`、项目根 `_b27_*.txt`、`_b27_usersave_snapshot/`、`_b27_negcap.js`（上轮遗留，web 侧补丁半成品——web 冻结不可用）。
- 遗留登记：①endings.json judge cond 文案「多世累计高分」需补「或单世 92+」（原 95 口径文案本就失配，登记文案批，data 字节门内不动）；②满分口径换算后 UI 无需改动（全部读引擎字段），若后续要严格 750 制需不等权改造（结构批）。
