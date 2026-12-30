# V12 日循环批 1 交付报告:日循环地基+学期制+守恒

> 日期:2026-12-30。分支:shine024/v12-day-loop-batch1(基 b1d406c=main 含 B37 V12)。
> 依据:docs/superpowers/plans/2026-12-30-v12-day-loop-implementation.md 批 1(T1.1-T1.9)+设计终稿 docs/superpowers/specs/2026-12-30-v12-day-loop-board.md §15.10。
> 范围:一转=一天模型;12 学期×30 天+中考/高考 Boss≈372 转/世;天/周两级结算守恒(WEEK_SCALE=25/66≈0.38);VERSION 12→13 旧档拒载;HTTP 无关;web/ 零改动。

---

## 1. 任务落地表(T1.1-T1.9)

| # | 任务 | 落地 | 锚 |
|---|---|---|---|
| T1.1 | stages.json 重构 | 6 学年(junior_y1/y2/y3+senior_y1/y2/y3,junior_y23 拆章);每学年 units=[sem1,sem2(各 weeks 6/5=30 天)]+章末 Boss(zhongkao/gaokao weeks=6);perDay 数据层(中考=语数英物化+pe 6 天/高考=语数英+选科 3 动态解析);课表差异=初二 physics 2 入场/初三 chemistry 2/初一无物化/高一 S7 分班考=W1D1 考试日/高三下 S12 unit 级 schedule 覆盖=纯冲刺(self 3+语数英 1+pe 1) | data/stages.json 全量重写 |
| T1.2 | 常量+schema | DAYS_PER_SEMESTER=30/WEEK_SCALE=25/66/WEEK_DAYS_BY_STAGE{junior 5,senior 6};state 新键 dayIndex/weekDays/weekAccum(五键+扩展)/rerollsThisDay/cardPool/cardSource/dayKind/lockedCells/examDay/weakSubjectTag/weakSubjectWeek/examPerDay/examPeDay/counters.daySettles;rerollsThisWeek 退役保留;create_run schema 全量;save_manager version==13 拒载旧档 | engine.gd 常量区+schema |
| T1.3 | 三拆 | setup_daily_round 拆 setup_week(周一:事件/课表全盘/任务/保底/weekAccum 清零/周键)+setup_day(周二..:spin_extra_board 日摇核/喘息日/考试日变体/替换日轮转);settle_day(天结)+settle_week(周结)新函数;settle_round=daily→settle_day(exam 分支零动);advance=天推进分支(dayIndex<weekDays→下一天;周末→settle_week 并入推进→下周一/学期收口);start_daily=unit 起跑 setup_week | engine 循环区 |
| T1.4 | 摊派系数 | compute_daily(state,share:=1.0):share<1.0 时经验/SP/状态/思考/逻辑×share(乘区不动);share==1.0=周公式全量(V11 逐位,悬停/B37 用例兼容);daily_share_of=(1/weekDays)×WEEK_SCALE(初中 0.0758/高中 0.0631) | compute_daily 尾段 |
| T1.5 | weekAccum | 五键(totalExp/negPlacedCount/exclaimCount/gainsBySubject/statDelta)+扩展(spGain/thinkingGain/logicGain/mathThinkGain/morningPlaced+盘面峰值类 max:mathBoost/langAcc/posNeighbor/engAdj/playCells+comboOk OR);week_accumulate 天累计;_week_summary_of 合成 pseudo(reviewGain 公式输入换源,公式一字不动);apply_week_flows=apply_daily 周级子集(评价分/任务奖励/counters/习惯 track/三能力/负面固化/prep——数值类不重复入账) | settle_week 链 |
| T1.6 | 周日喘息日 | 高中每周第 6 天:全空白格盘(课格 0/25 empty)+天结体力+5 压力-3+roundNotes 播报;冲动 ×2/惯性卡主场=批 2(T2.5 供给源) | _setup_rest_day/settle_day |
| T1.7 | 月考/期末/Boss | 月考 1 天制=W3 周五(day_kind monthly):半考半课(3 考题格+课表照常)+学力快照(9 科 Lv 分档行)+排名反馈(心情+3/压力+2)+弱科标记(weakSubjectTag,下周该科经验+5%);期末 2 考试日(W6 junior D4-5/W5 senior D4-5):day1 语数英/day2 综合(物化+高中选科);分班考=高一 W1D1;Boss 6 天连打=perDay 每天单科权重集中(其余趋零)+第 6 天体育中考(零抽题+体力判定)+finished 按轮数走;exam phase 结构(spin_exam_board/compute_exam_round/EXAM_STAKES/300 封顶)零动 | day_kind_of/_setup_exam_day/_exam_day_judge/spin_exam_board/start_exam |
| T1.8 | 托管+轻动画 | 托管=B27 随机落位制既有路径(land_behaviors 摇盘内落位,天结直结零新操作);天结 sessionLog 日行(lines 截 ≤3 行=轻动画数据,完整播放批 2 UI);周结并入周五天结后 advance(不单独停顿);天结 lastSteps=null(轻放对比周结 settle_steps 全量) | settle_day/settle_week/advance |
| T1.9 | VERSION+sessionLog | VERSION 12→13(engine+config_loader 双单一来源);旧档拒载开新世(save_manager 既有校验);sessionLog 日行「第 N 周 第 D 天 · 天结算」+周行「第 N 周 · 周结算」 | VERSION/save_manager/sessionLog |

## 2. 守恒终态(D3 铁证)

- 天结=周公式×(1/weekDays)×WEEK_SCALE:初中 0.2×0.3788≈0.0758/高中 0.1667×0.3788≈0.0631;
- verify_day_v13 D3:同盘同流初中 5 天合计==单周×WEEK_SCALE、高中 6 天同(逐项:totalExp/SP/思考/九科 gains/五状态,容差 0.5=逐日 r1 舍入累计上限);
- 学期锚:30 天=初中 6 周×5/高中 5 周×6;12 学期 360 转+Boss 12 天=372 转/世(verify_config 学年天数锚断言);
- B37 旋钮零动:SUBJECT_BASE_GRANT/OVERFLOW_REVIEW_RATE/judge 门/REVIEW_PRICES/EXTRA_SPIN_*/reviewGain 公式/EXAM_STAKES 全照用;B37 断言 E1-E18 全绿(46/46)。

## 3. 验收终态

| 脚本 | 结果 |
|---|---|
| verify_day_v13(新,D/E 门) | 45 PASS / 0 FAIL(D1 版本+旧档拒载/D2 课表周驻留/D3 守恒两用例/D7 天结摊派+副本即弃/D8 weekDays 定数+sick 4 天+sars 2 天+周末周结/D11 Boss 6 天单科+判卷封顶+finished 轮数/D12 同 seed 逐字节/D13 周结语义(reviewGain 换源/周薪 20/burnout/习惯点亮)/D14 替换日轮转 ≤1 格/E9 弱科钩子 +5%) |
| verify_config | 全绿(+V12 学年天数锚断言,stages.order 6) |
| verify_save / verify_legacy_save | 全绿(旧档拒载/续玩) |
| verify_full_life | 全绿(2 世 12 学段全序列+选校 2 次+双结局+第 3 世) |
| verify_content / verify_achievements | 全绿 |
| verify_title | 全绿(基线 FAIL 9/11=871c85d TheaterStage parse 预存在回归,本批 preload 纪律顺手修复) |
| verify_secondary_ui | 115 checks / 0 failures(中考链路 junior_y23→junior_y3 适配) |
| verify_training_reincarnation | 92 checks / 0 failures |
| verify_ui_flow | 全绿(天推进口径/一模续档学期末触发适配) |
| verify_main_v14 | 全绿(V14 五区零移位;顶栏/checkpoint 日粒度) |
| verify_board_v11 | 43 PASS / 0 FAIL(B36 经济判卷链移植回归) |
| verify_theater_stage | 17 PASS / 0 FAIL(TheaterBand 零触碰;导入缓存刷新后全绿) |
| verify_edu_v12 | 46 PASS / 0 FAIL(B37 E1-E18 全绿含同 seed 逐字节) |
| probe_matrix_v11 | 14 PASS / 0 FAIL(13 结局可达) |
| sim_balance 2000 档 | 跑 1 次登记(见 §5;超门不硬调,批 3 统一调平衡) |

## 4. 偏差登记(设计内定案+实施裁量,批 3 复测锚)

1. **点数类输入=周五盘面扫描一次**(习惯点亮/负面固化/counters.listenHomework 等):批 1 行为全为系统副本(天摇天弃,无玩家驻留卡),V11「周盘一次扫描」语义过渡为「周五当日值」——频率与 V11 同(每周一次);批 2 惯性卡(HABIT_ABSORB 每日吸收)落地后按设计重标。
2. **reviewGain 输入 negPlacedCount=天级 Σ**:整周任何一天有负向落位即非零(V11=周五盘面扫描)——「零负向 +1」判定更严,评价分期望略降;批 3 平衡复测点。
3. **月考/期末/分班考判卷=批 1 轻量路径**:0.55 命中 roll(注入 rng)+对题 +1 经验/题;学力快照/排名反馈/弱科钩子全落地;批 2 B 档两层模型(T2.9)重做判卷。
4. **复习日=照常上课**(日历格子+流水行,无额外复习加成);高三下模考节奏未做(批 2)。
5. **体育中考=第 6 天零抽题+体力判定即时**(setup 时点,peExam 事件语义保留);pe 不计入总分链(rank 链 5 科)。
6. **免费定向抽取 weeklyDraws 保持周重置 3 次**(设计 §7.4 只明写加转日化;抽取保守保周,批 2 评估)。
7. **付费加转 cap 2/周不动**(§7.4 表:开放问题批 3)。
8. **replace 语义**:每天至多 1 格确定性轮转(候选格 idx 升序取首个,装备按 fx 表序 roll,率值=竞争优先序);锁定=周级(lockedCells);爱觉醒链随命中可达(D14)。
9. **era_progress 周口径→天口径**(era_unit_day_of/unit 天数)——年代插值粒度对齐一转=一天,2001-2007 日历不变。
10. **JUNIOR_PLUS/chapter_goals/peExam/arc2 拆章迁移**:junior_y2(分化 chLock)/junior_y3(冲刺 chSprint+体育中考+arc2 第 2 周);6 章全序列 verify_full_life 断言。
11. **rng 流全变**(日摇+周结链重排):parity 基线重生成记录⑥=批 3(T3.4);D12 同 seed 门+verify_edu_v12 E12 双跑门全绿。
12. **verify_title/secondary_ui 的 TheaterStage parse 回归修复**(main_ui 类名引用→preload 常量,871c85d 预存在):本批顺手修复,title/secondary 恢复全绿。

## 5. 2000 档分布复测(批 3 前基线登记;超门不硬调,批 3 统一调平衡——T3.1/T3.2)

**smart 2000 局**(期末/分班考收口链修复后终态代码):
- 结局分布:判官好评 1114(55.7%)/裁员信 851(42.6%)/逆风翻盘 18(0.9%)/满分人生 17(0.85%)
- 大学档:985/211 1983(99.15%)/国际 3(0.15%)/**顶尖 14(0.7%)**
- 人均留级 0.00|学力 avg=72.5|lifeScore avg=92.9|习惯 avg=12.1

**终版 sim(周薪锚修正后,2000×{smart,random} 各 1 次)**:

| 项 | smart | random | B37 门/基线 |
|---|---|---|---|
| judge 好评 | 1150(57.5%) | 909(45.45%) | 池门单策略 ≤35% → **超门** |
| 裁员信 layoff | 793(39.65%) | 7(0.35%) | — |
| 满分人生 perfect | 37(1.85%) | 945(47.25%) | ≈5% 纹理 → random **超门** |
| 逆风翻盘 comeback | 20(1.0%) | 137(6.85%) | 4-6% 带 |
| ordinary 普通本科 | 0 | 1(0.05%) | ≤35% 门 → random **低于带**(结局被 judge/perfect 吸走) |
| 肄业 relapse | 0 | 1(0.05%) | — |
| 顶尖名校 | 6(0.3%) | 10(0.5%) | smart 顶尖差 ≥+20pp → **超门** |
| 人均留级 | 0.00 | 0.04 | V11 random 0.07/世带内 ✓ |
| 学力/lifeScore avg | 71.5 / 93.3 | 69.6 / 99.1 | — |
| 出现结局数 | 4 | 6 | 13 结局全现 → **超门**(6/13) |

**周薪锚修正(实现错位,非平衡旋钮)**:round%4 在学期制下=每学期 1 次=12 次/世 SP 双倍通胀(V11 5-6 次/世)——已修为「每学年第 4 周(sem1 W4)」=6 次/世,对齐 §15.8.4 设计锚(修正前后 judge 55.7%→57.5%,该门漂移主因不在周薪)。

**超门登记(批 3 旋钮候选;本批不硬调)**:
1. **judge 池超门(双策略 57.5%/45.45% vs ≤35%)**:judge 结局面(lifeScore 90 门/多世 tier 判定)在天循环下过量供给——批 3 首选旋钮 judge 门/结局判定面复测。
2. **perfect 纹理超门(random 47.25% vs ≈5%)**:满分线与天结评价分/周结 reviewGain 换源后的评价分供给联动——批 3 满分线复测。
3. **顶尖差崩(0.3-0.5% vs smart 顶尖差 ≥+20pp)**:gaokao Boss 判卷总量守恒但贴线(total≈0.648×full vs 顶尖线 0.65;week_base 6 天均值 0.75 vs V11 3 轮 0.6+每科 9 格封顶 300 组合压缩高分带)——批 3 候选:gaokao week_base/EXAM_STAKES.gaokao/满分口径一次性重锚。
4. **结局出现 6/13(<全现门)**:ordinary/intl/specialty/balanced/zhuanke/burnoutDead/burnoutTop 等 7 结局在 2000 档未现——judge/perfect 双高吸走分布质量;批 3 全量复测统一调。
5. 留级带 ✓(random 0.04 vs V11 0.07);≥5% 结局 ≥6 门=random 侧 3 个(翻盘/判官/满分)超门。

批 3(T3.1/T3.2)以本表为复测基线。

## 6. 红线自检

- web/ 零改动 ✓;TheaterBand 剧场带零触碰 ✓(verify_theater_stage 17/0);
- achievements.gd/cloud_save_adapter.gd/save_manager.gd 未动(VERSION 校验既有) ✓;
- 考试局结构零动(spin_exam_board/compute_exam_round/EXAM_STAKES/FULL_SCORE) ✓(D11 全程走既有链);
- B37 平衡数值只引用不改 ✓(E1-E18 全绿);
- V14 五区布局零移位 ✓(verify_main_v14 全绿);HTTP 无关 ✓。

## 7. 停止点

- 未合并 main(主控审后合);未导 exe(统一导出=批 4 后);
- 批 1 分支:shine024/v12-day-loop-batch1;临时件已自删(_probe_e9.gd);基线对照 worktree(_v12_baseline)已清理。
- 批 2 接口就位:dayKind/cardPool/cardSource/rerollsThisDay/weakSubjectTag/日历函数(day_kind_of)供惯性卡/冲动盲盒/B 档判卷直接挂接。
