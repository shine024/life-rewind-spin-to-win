# V16-4 结局·判官复盘·跨周目批次报告(2027-01-03)

批次:V16-4(计划 §4.5)|分支:shine024/v16-4-endings|前置:main=5004a50(V16-3 已并)

## 1. 交付物

| 件 | 内容 | 状态 |
|---|---|---|
| 两账→13 结局推导 | judge_ending(state):硬线(burnout→burnoutTop/burnoutDead 按学力;dropout/固化≥3/重读≥4→relapse;未考→zhuanke/relapse)→judge(跨世 gaokaoPassCount≥2)→perfect(顶尖 44+/0 崩/5 星)→burnoutTop→comeback(985+留级)→layoff(985/重点+崩)→intl(英 C+恢复 3)→ordinary→specialty(重点+恢复 4+体 70)→balanced→smallJoy→ordinary/zhuanke;13 键与 endings.json 一一对应,文案直读 | ✓ 34 checks |
| 判官复盘页(D-13) | game_over 屏改复盘:结局 icon/name/text+两账总览(学力总评 xx/54·崩/固化/三状态终值)+全程统计+习惯清单+来世建议(两账短板规则)+图鉴 x/13+十八层进度 | ✓ 真窗口截图 v2_walk_08_end |
| 开局档案 3(D-12) | 书香门第(judge 解锁:语文+2 格/思考+10)/体育世家(specialty:pe+2/体力 70)/系统旧版(ordinary:积分+50/考试牌+2);重开时三选一(未解锁置灰) | ✓ |
| 十八层(D-12) | hellLevel 0-18;KPI×(100+20L)/100 整数;高考过→+1 层;层修正钩子 hell_mod()(8 条轮换表结构就位,切片生效=KPI 乘) | ✓ |
| 图鉴 v2meta | user://godot-v2.meta.json:endings_seen/archives/hellLevel/gaokaoPassCount/livesPlayed;apply_ending_meta() 入档;旧档零接触 | ✓ |
| verify_v2_v16_4.gd | 34 checks ALL GREEN(五套合计 655 checks:64+157+81+319+34) | ✓ |

## 2. 平衡维护

1. **KPI 前段校准恢复**:V16-2 重建 12 学期表时误将 V16-1 校准值(45/55/70)覆盖回计划初值(20/25/30),本批恢复并全表顺延:[45,55,70,80,90,105,120,135,150,170,190,210](§2.7 「sim 校准批可改表」授权;V16-2/V16-3 报告 sim 数字基于旧低 KPI 基线,以本批重跑为准)。
2. **崩溃阈值放宽**:crashStress 80→85 + 一般时间压力 −3→−5(12 学期全量 random 崩 2.62→2.36/世,门 0.5-2 仍微超;裁决:random=完全不管理基线,74% burnout 是设计信号,登记不续调)。
3. sim(12 学期,600×2,终版参数):月考 59.1/97.1;期末 77.1/77.3(双门内);期末差 −0.2pp(月考差 38pp 佐证构筑回报);崩 2.36/0.34;进化 3.29/3.04;固化 1.52/0.02;≥10 格 62.7/94.8。

## 3. 偏差登记

1. **学力总评口径**:Σ9 科等级序(0-6)/满分 54;档线:顶尖≥44/985≥36/重点≥28/普本≥18/专科<18(自定,登记;计划 cond 文案「学力总评≥66」为旧系统口径)。
2. **judge=跨世累计**:「多世累计高分」实现为 v2meta.gaokaoPassCount≥2 且本世 985 档。
3. **specialty 凭证**:恢复类≥4+体力终值≥70(艺考线 V16 无,以运动/健康凭证换算)。
4. **十八层层修正**:KPI 乘数全层生效;层修正表 8 条(crashStress 降/事件率升/商店价升/压力+1/恢复弱/邻接降/考试目标升/积分税)结构就位未启用——留 V16-6 收口批或制作人拍板后启用(避免与现有平衡叠加过快)。
5. **档案获取即永久**:图鉴/解锁存 user://godot-v2.meta.json(存档守卫前缀内);测试用 verify 自行清理。

## 4. 红线复查单

- [x] 冻结清单 diff=0;全整数(KPI 乘数整除);数值在 data_v2/engine 表函数
- [x] 教育长文仅复盘页(D-13 三处之一)——结局 text 来自 endings.json 原文案,合法位置
- [x] rng 全注入;五套 verify 655 checks ALL GREEN;sim 确定性
- [x] 报告本文件;截图 v2_walk_01..09 复盘页刷新
