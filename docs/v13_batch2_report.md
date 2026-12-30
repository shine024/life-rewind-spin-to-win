# V13 批 2 交付报告:放置系统+习惯盘内+考试 B 档(2026-12-31)

> 依据:`docs/superpowers/plans/2026-12-30-v12-day-loop-implementation.md` 批 2(T2.1-T2.11 瘦身版)+设计终稿 `docs/superpowers/specs/2026-12-30-v12-day-loop-board.md` §15.2/§15.4/§15.11。
> 基座:merge 90d345d(V13 批 1 日循环地基)入批 2 分支,零冲突。
> 停止点:不合并 main、不导 exe、临时件自删(符合任务口径)。

## 1. 机制落地表(T2.1-T2.11)

| # | 任务 | 落地 | 触点 |
|---|---|---|---|
| T2.1 | HABIT_ABSORB 分型双轨+映射专表 | `HABIT_ABSORB{1:1,2:2,3:3}`+`HABIT_CADENCE_WEEKLY`(review/timemanage/exercise/digitalDetox)+`WEEKLY_HABIT_DEPTH=2.5`+`WEEKLY_HABIT_RATE=0.35`+`WEEKLY_HABIT_GRACE=3`(3 天未出保底)+`HABIT_METHOD_LINK` 13 条映射(§15.2.4C 首批草案) | engine 常量区 |
| T2.2 | 惯性卡产卡+落空白格+改位 | `_absorb_pass`(每日型每日产 Lv 张/周题型每周 Lv 次随机分布+保底;合格位=邻接关联科启发式 top-3 rng 抽 1;周题型大卡先落;超出留池 cardPool 次日优先落,卡不消失)+`move_absorb_card`(≤2 次/天)+`cardPool`/`cardSource` schema(批 1 预留键启用) | engine 盘面区 |
| T2.3 | LINK_BOOST 接线 | `habit_link_boost`:`1+min(0.12×最高亲和佩戴方法 Lv, 0.6)`;吸收产出乘区接线(compute_daily 惯性卡段) | engine |
| T2.4 | habit_fx→HABIT_ABSORB_GAIN 迁移 | 正习惯全局乘区**六键退役**(expAll/expCore/expMath/expLang/spMult/selfMult——habit_fx_of 跳过);`HABIT_ABSORB_GAIN` 13 条基值表(flat 经验/状态,锚=Lv2 每日型 ≈V11 habit_fx 日等效 4-5% 量级);状态 flat(stamina/stress/mood/brain/efficiency/think)保留 habit_fx;负面固化 fx(brainMult/posDrawMod/spMult)照用 | engine 习惯区 |
| T2.5 | 冲动盲盒池 | `IMPULSE_POOL` 8 条(机会 3/诱惑 3/麻烦 2,weighted rng)+`IMPULSE_RATE=0.35`+`IMPULSE_COOL_MULT=0.3`(连续 2 天入手→次日 ×0.3)+焦虑 +15%(昨日快照 stress>60);应对=`apply_impulse`(fx 天结落账);未应对=压一天(心情 -1+weekAccum.negPlacedCount+1) | engine 常量区+盘面区+settle_day |
| T2.6 | 状态格 STATE_CELL_MAP | `STATE_CELL_IDX=[0,24]` 固定两角(零 rng)+`STATE_CELL_MAP` 5 档(元气/疲惫/焦虑/平静/暖,判定顺序自上而下)+`prevDaySnap` 昨日快照(settle_day 末写)——前后日耦合(期待感 #6);lostItem「找」次日保底跳过焦虑 | engine |
| T2.7 | DAY_REACTIONS | 专表 10 条(morning×英/晨读×语文/作业×数学/听课/复盘×自习/运动×体育/睡前复盘/预习/状态格联动×2)+`_day_reactions` 零 rng 评估器(吸收卡/状态格组合具名流水行——飘字可反推) | engine |
| T2.8 | linkPick 重参 | `SPIN_LINK_PERIOD 3→15`+周 cap 2(`linkPickWeekCount`,setup_week 清零) | engine+setup_week |
| T2.9 | 考试 B 档 | 见 §2 | engine 考试区 |
| T2.10 | UI | board_cell:空白格(淡青)/已吸收格(淡绿)/状态格(5 档着色)/冲动格(淡橙)/已解题「✔」标记渲染;main_ui:考试三能量条(督导台行,📊 体力/逻辑/知识)+冲动应对弹层(ImpulseLayer,复用 choice 层构建)+托管按钮(旁白条「托管 ▶▶」);TheaterBand 零触碰 | ui/board_cell.gd+ui/main_ui.gd |
| T2.11 | 托管双层级 | `game.run_autoplay(5)`:普通日连续「天结+推进」至多 5 天;决策点(周事件选项/linkPick/冲动卡未应对)自动停下弹层;确定性=只走引擎 settle/advance 序列(D9 同 seed 逐位) | game.gd |

## 2. 考试 B 档(§15.11.3/§15.11.5 终稿细则)

- **三能量条显性快照**(每考试日重快照):`K=min(100, 该科 exp/7.3)`(S 线 730→100)/`L=logic 直读`/`S=stamina`;存 `state.exam.bars`(UI 督导台显性化)。
- **消耗表 EXAM_COST**:审题 体-1 / 检查 体-1 逻-2(递进次 体-2)/ 思考 逻-3 / **答题 体-3 逻-4 知-8** / 蒙题 免费 / 跳过 体+1;体力=真实 stats(V11 语义照用,不足 blocked);**逻辑/知识=考试局内条不动长期资产**(clamp 扣,不为负——开局 logic=0 也能答题,p_确认 自然低;登记偏差 D-03)。
- **两层模型**:答题=未解→已解**单向标记**(题对象 `solved`+`exam.solvedQids`——同题重现保持已解);已解题每轮 roll `p_确认=clamp(0.55+0.35×(K/100)−0.10×难度档+0.15×检查递进−0.10×紧张, 0.30, 0.95)`(难度档:简单 0/困难 1/计算 2,思考可降 1 档);成功=raw 全额,失败=×0.3 部分分(「做完了≠做对了」);未解=×0.25 草稿分;蒙题 ×0.6 兜底只作用未解(替代草稿分);负面(紧张)只压确定性不打回未解。
- **raw 公式**:行为乘区退役出 raw(check/focus/nervous),保留审题 ×1.2(预读)与蒙题 ×0.6(未解);+`EXAM_B_COMPENSATION=1.25` 判卷补偿。
- **保留**:摆位邻接/单科 300 封顶/EXAM_STAKES/EXAM_ROUNDS=6 固定/exam phase 结构(批 1 红线遵守)/Boss 6 天连打(每天单科权重+体力跨天携带)。
- **月考/期末/分班考判卷 B 档化**(`_exam_day_judge`):批 1 轻量 0.55/0.4+0.0055exp → `p_确认`(K=该科快照);mock 必成功=存量判定链零重写。
- **C 档接口预留**:`EXAM_GUESS_MODE="B"` 常量(改 "C"=蒙题百分比制);EXAM_ROUNDS 改函数=二期一行。
- **E2 methodLink/元认知复盘/配方考试加成/装备考试段**:全保留(乘区链零动)。

## 3. 偏差登记(批 2 实施口径与设计字面差;批 3 平衡复测可调)

| # | 偏差 | 理由 |
|---|---|---|
| D-01 | 无冲动日空白格恒 5、柔格 12(设计表「柔 11+冲动 0-1」的浮动落在柔格) | 25 格恒定原则+空白=习惯空间恒定供给 |
| D-02 | 喘息日「冲动 ×2」=入手率 ×2(0.7) | 单格盘语境;登记 |
| D-03 | 逻辑/知识消耗 clamp 扣(有则扣足无则扣到 0),体力保留 blocked | 设计未定义条不足 blocked 语义;开局 logic=0 时 blocked=答题全程不可用(游戏性塌);clamp 下 p_确认 自然低=弱局草稿分兜底 |
| D-04 | 状态格 fx=课时经验总量乘区 ×(1±0.05×邻接课格数/课时格总数) | 邻接语义保留(邻接权重入系数);设计守恒注记自己锚 ±1-2% 总经验,全量乘区正中量级;逐格乘区改动面(10 分支)不成比例 |
| D-05 | 冲动 fx 当日乘区(effPct/selfPct/chineseMult)=全科后处理近似 | 逐格语义(语文课 ×1.1/自习 -10%)改造成本不成比例;量级同源;登记 |
| D-06 | E7 断言=「mock 全成功裸题 gain==1.25×无补偿 raw」(补偿系数接线断言) | 设计「≈V11 基线 ±5%」期望守恒是真 rng 期望命题(1.25×(0.3+0.7p)),留批 3 2000 档复测验证;mock 口径下精确断言=系数接线 |
| D-07 | 蒙题 ×0.6=替代草稿分(未解+蒙=0.6raw>0.25 草稿) | 设计「蒙=未解的兜底」直读——若叠加(0.15)蒙比草稿分还低=语义拧 |
| D-08 | HABIT_ABSORB_GAIN 基值=批 2 定值表(每日型 1.2-1.5/格,状态类 0.5-0.8/格,周题型 ×2.5) | 设计「同源换算」给出锚(≈V11 habit_fx 周等效 4-5% 量级),精确值=平衡批校准旋钮(T3.2 回补候选) |
| D-09 | _exam_day_judge p_确认 无检查递进/难度档 0(月考 1 天制轻量) | 天结形态无玩家逐行为消耗;考试 B 档全量走正式考试局(compute_exam_round) |
| D-10 | 加转不碰空白格/惯性卡(spin_extra_board blank 驻留);空白每日重分布由 _blank_repass 专管(昨日吸收卡回 cardPool 留池,次日优先落回——卡不消失) | 加转=重摇柔格内容物,不该摇掉玩家改位成果;空白重分布与卡生命周期解耦 |

## 4. 验收终态

| 门 | 结果 |
|---|---|
| **verify_day_v13(D 系列)** | **63 PASS / 0 FAIL**——批 1 门 D1/D2/D3/D7/D8/D11/D12/D13/D14+E9 全保;批 2 新门 D4 卡驻留(惯性卡当日轮次+次日重分布+吸收具名行反推)/D5 卡供给(产能截断 blank 5+留池 10 张)/D6 产卡(周题型保底+made 计数)/D9 托管确定性(同 seed 逐位+决策清空+API 桥)/D10 linkPick(15 窗口+周 cap 2 拦截)全绿 |
| **verify_exam_b_v13(E 系列,新建)** | **50 PASS / 0 FAIL**——E1 三快照公式+Boss 跨天体力携带/E2 消耗表逐行为/E3 已解单向+同题重现保持/E4 p_确认 逐项(0.872/0.672/0.772/下限 0.30)+mock 必成功+失败 ×0.3/E5 检查递进封顶+E5 未解不吃检查/E6 草稿分+蒙题兜底+E6 蒙不作用已解/E7 补偿接线/E8 Boss 连打(perDay+体力跨天递减+每考试日重快照);E9 弱科钩子=day_v13 E9 全绿(+5% 经验钩子,批 1 已断言) |
| **verify_edu_v12(B37 E1-E18)** | 46 PASS / 0 FAIL(E9 联动窗口断言适配 15 重参;退役乘区不影响——B37 断言走方法乘区/配方/习惯档位路径) |
| **verify_board_v11(判卷链+盘面经济)** | 43 PASS / 0 FAIL(V12 联动窗口断言适配 15 窗口;其余 42 门零重写) |
| **十四既有脚本** | config 9/0+save 1/0+content 3/0+achievements ✓+full_life 6/0+legacy_save 3/0+training_reincarnation 92/0+secondary_ui 115/0+title 11/0(其余 theater_stage/ui_flow/main_v14 见 §4 续) |
| **同 seed 双跑逐字节** | D12:14 天窗口双跑逐字节全等(含全部批 2 机制——惯性卡/冲动/状态格/B 档判卷) |
| **probe_matrix_v11(13 结局判定链)** | **14 PASS / 0 FAIL**——13 结局全部实际可达(2000 档存量判定链用例零重写达成;blank 语义修正后引擎复验) |

## 5. 分布复测登记(批 3 输入;超门登记不硬调——任务口径「留批 3」)

- sim_balance 分段复测(smart 500 档+random 500 档,seed 偏移 o0 起;分段=绕后台 30 分钟执行上限,sim_balance 加 offset 参数;**2000×2 全量复测留批 3 T3.1**):
  - **smart 500**:逆风翻盘 93.2%/肄业 3.8%/判官好评 1.0%/满分 1.2%;重点本科 97.0%;留级 1.03/世;lifeScore avg 99.0;习惯 12.1。
  - **random 500**:肄业 54.4%/逆风翻盘 38.2%/特长生 5.0%/小确幸 2.2%;重点本科 90.0%;留级 1.57/世;lifeScore avg 99.5;习惯 11.5。
- **超门登记**(对照批 1 终态:B37 门 judge ≤35%/ordinary ≥5%/perfect ≈5%/13 结局全现):
  1. smart 带「逆风翻盘」93.2%(批 1 judge 57.5% 已超门,批 2 进一步集中)——B 档 p_确认 对高知识局(K≥90→p≥0.87+检查递进封顶 0.95)稳定通过,smart 收敛单结局;
  2. random 肄业 54.4%(批 1 random 超门 45.45%)——低知识局 K 小→p 贴 0.30 下限→失败 ×0.3 部分分占比升,考试期望下移;
  3. 结局池收窄(sim 抽样 6/13;**判定链可达性 13/13 由 probe_matrix 14/0 保证**——分布塌缩非链断)。
- **批 3 旋钮候选**(T3.2,按影响面排序):EXAM_B_COMPENSATION 1.25↓(直接压考试期望)/p_确认 下限 0.30↓ 或公式斜率 0.35↓(压 smart 收敛)/judge 门 90→89(批 1 首选候选保留)/HABIT_ABSORB_GAIN 全表校准(吸收净新增量)/冲动卡/惯性卡日盘占比对 random 局的习惯供给。
- B 档判卷「mock 必成功」保证存量判定链零重写:probe_matrix 14/0 全绿=13 结局全部实际可达。

## 6. 红线遵守

- web/ 零改动 ✓;TheaterBand 零触碰(theater_stage.gd 未动)✓;achievements.gd/cloud_save_adapter.gd/save_manager.gd 未动(state 新键走 `state.get(key, default)` 兼容链+load_run 全量 JSON 往返)✓;B37 平衡数值只引用(METHOD_EFFECT/矩阵/习惯档位未动)✓。
- 不合并 main、不导 exe ✓;临时探针(_probe_d5/_probe_e2)已删 ✓。
