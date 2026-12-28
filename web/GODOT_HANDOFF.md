# 《重开人生：转盘逆袭》网页母版 V9 → Godot 交接清单

> 网页母版 VERSION=9（2026-12-24 冻结）。本文列出 Godot 复刻所需的全部资产映射。
> 事实来源：`web/engine.js`（规则层）+ `web/data/*.json`（配置层）。本文只做索引。

## 1. 数据（data/*.json → Godot Resource/Dictionary）

| 文件 | 内容 | Godot 建议 |
| --- | --- | --- |
| `subjects.json` | 9 科：id/名/图标/色/courseBase（课时基础产出） | `Dictionary[String, SubjectDef]` |
| `knowledge.json` | 等级表 F-S（coeff 考试系数）+ `levelExp` 累计经验阈值 [0,60,150,260,390,550,730] | 常量表 |
| `stages.json` | 8 学段 × units 序列（daily/exam、周数、examType、计分科目）+ 周课表 schedule + scheduleTrackEach + after（stage/school gate/ending） | 学段状态机配置 |
| `tiers.json` | grades 评价档 / junior 选校 5 档 / senior 6 档 / gaokao 6 档；门槛 minRatio×满分 + req（单科等级/思考/属性/爱好） | 选校与录取判定 |
| `questions.json` | 72 题型（subject/base/simple/hard/calc） | 考试题池 |
| `behaviors.json`（内嵌 engine，见 BEHAVIORS） | 9 日常行为（正向 6/负向 3）邻接效果 | 行为定义 |
| `methods.json` | 10 学习方法：order/starters/maxLv/unlock（声明式 cond）/desc | 方法系统 |
| `habits.json` | 9 习惯（fx 日常效果 + examFx 考试效果 + 点亮条件） | 习惯系统 |
| `negatives.json` | 4 负面固化（fidget/distract/chatter/nightOwl）+ 阈值 debuff 表 + 随机事件源 | 负面三层 |
| `logics.json` | 10 逻辑（§7.2）声明式解锁，logic 总值 = 10×数量 | 逻辑系统 |
| `items.json` | equips 18 装备（形状 w×h/fx 出口效果）/consumables 12 消耗品/family 9 家庭社会物品 | 商城+背包 |
| `events.json`（内嵌 engine，见 WEEK_EVENTS/EXTRA_*） | 10 常规 + 5 扩充 + 4 条件负面周事件 | 周事件池 |
| `tasks.json`（内嵌 engine，见 QUESTS） | 8 任务（kind: main/challenge/warn/hidden）+ reward/penalty | 周任务 |
| `story.json` | 序章 3 幕（beats/art）+ 前世评定 D- | 序章演出 |
| `system_lines.json` | 毒舌系统 11 触发 × 3 台词 | 台词库 |
| `endings.json` | 8 结局：cond/text(150-300字)/art 元素清单/sysLine 触发/past 前世对照 | 结局页 |

## 2. 引擎规则层（engine.js 必须移植的纯函数）

```
存档：fmr_run_v9（局内 state）/ fmr_meta_v9（跨世 meta），VERSION=9
随机：Mulberry32 可播种（sim 复现），网页与 Godot 对照必须同种子同结果

流程核心：
  createRun(meta, rng) → state（phase：仅初一起局='story'，学段切换/复读='daily'——B34 序章每世一次）
  beginLife(state, rng)              序章结束 → 第一个 unit
  setupDailyRound / spinDailyBoard   周盘面（课表权重抽 6 课时 + 玩耍、装备替换、行为落位）
  settleRound → computeDaily/applyDaily + evaluateQuest + accumulateHabits/Negative + checkMethodUnlocks + checkLogicUnlocks
  advance → endDaily / finishExamUnit（多考试局 mock→mock→gaokao）/ finishStage（学段收尾 stageAfter=stage|school|ending）
  startExam / spinExamBoard / computeExamRound / applyExam   （难度爬坡 EXAM_WEEK_BASE 0.5→1.0、mock 黑马/失利、考前休整）
  computeResult → rankByRatio（评价/高考档）

节点系统：
  schoolOptions/chooseSchool/schoolFeature   选校（minRatio×满分×(1-学区房折扣) + tierReqMet）
  setTrack/validateTrack/scheduleOf          选科 3+1+2，课时 +4/科、考题权重、gaokao 计分科目=语数英+track
  computeAcademic/computeLifeScore/computeEnding/newLifeReset   结局

数值通道（结算乘法链，顺序重要）：
  gain = 课时base × 行为等效(邻接) × 属性expMod(brain/50×eff/50× cornell×ebing×校风×…) × 方法 × 习惯 × 春游 × 校风科目
  examRaw = 题base × 冲刺 × 等级coeff × (1+思考/100) × (1+逻辑/200) × 属性statMod × 方法 × 习惯 × 答题行为
  封顶：单科 1000；EXAM_WEEK_BASE 随考试周爬坡；mock 事件 ×1.2
```

## 3. 状态结构（save schema）

meta（跨世）：`version=9, stageId, life, runs, track, habits[], habitTrack, genericTrack, negativeHabits[], methods[{id,lv,progress}], equippedMethods[], equipSlots, bag{level,placed[{id,x,y,rot,prof}]}, prep, statsCarry{5维}, thinking, logic, logics[], exp{9科}, counters{}, schoolHistory[], currentSchool{}, bestTierRank, endings[], pastLife{}, houseOwned, schoolJump, highUniRuns, retainedThisLife, lastEnding, storySeen`

state（局内）：见 `createRun`（stageId/unitIndex/phase story|daily|exam|result/track/trackChanged/round/maxRound/stats/thinking/logic/sp/exp/9科/bag/consumables{9种}/exam{scores,subjects,pool…}/board[25]/habitPool/questOffer/weekEvent/mockEvent/schoolId/schoolBonus/result/stageAfter…）

## 4. 时间轴（每世 19 局 / ~168 周）

```
序章(3幕) → 小学低[d8,d8,期末6] → 小学中[d8,d8,期末6] → 小学高[d8,d8,期末6] → 小升初选校(初中5档)
→ 初一[d12,期中6] → 初二三[d12,中考6] → 中考选校(高中6档)
→ 高一[d12] → 高二[d12,选科] → 高三[d12,一模6,二模6,高考6] → 结局(8条)
留级（评价 rank 0）→ 重修本学段，meta 全保留；高考后 → 下一世（life+1，序章重播可跳）
```

## 5. 布局（5×5 盘面）

```
行0 [方法0]  [习惯1]  [习惯2]  [习惯3]  [方法4]
行1 [习惯5]  [课时6]  [课时7]  [课时8]  [习惯9]
行2 [习惯10] [课时11] [课时12] [课时13] [习惯14]
行3 [习惯15] [课时16] [课时17] [课时18] [习惯19]
行4 [方法20] [习惯21] [习惯22] [习惯23] [方法24]
中央9格：日常 6 课时+3 玩耍（校风可 +1 课时）；考试 9 题
外圈12格：行为/答题行为落位（8邻域 NEIGHBORS 生效）
四角4格：佩戴学习方法
背包：Lv0 2×2 → 3×2(80) → 3×3(120) → 4×3(180) → 4×4(成就)；装备触底边出口行生效
390px 适配已验证（e2e_v9 溢出=0）
```

## 6. i18n

`data/i18n_keys.csv` 占位未启用；文案现散于 engine/app 内嵌中文。Godot 移植时建议以 data/*.json 的 name/desc 字段为键抽取。

## 7. 验证工具（移植时对照）

- `tools/sim_v9.js`：全流程可播种模拟（策略 smart/random），2000 局报告 `docs/sim_v9_report_2000.txt`
- `tools/e2e_v9.js`：浏览器全流程（序章→选校→选科→结局→下一世）+ 390px + bundle 一致性
- Godot 对照验收：同 seed 下 `simulate`/`playLife` 的学段档位序列与结局一致

## 8. 平衡结论（2026-12-24 冻结）

- smart 策略：顶尖名校 ~65%，满分人生 ~58%，0 留级
- random 策略：顶尖 ~30%，985 ~36%，留级 ~0.07/世；结局 6+ 种可触发
- 主杠杆：courseBase（subjects.json）、EXAM_WEEK_BASE、questions.base、tiers.minRatio、scheduleTrackEach

## 9. 版本与存档

- VERSION=9，存档键 `fmr_run_v9` / `fmr_meta_v9`；V9 换键不迁移旧档。
- 随机数：所有 `rng` 参数可注入种子 rng（Mulberry32）；Godot 用同种子 + 同引擎逻辑 → 学段档位序列与结局必须与 `tools/sim_v9.js` 对照一致。

## 10. 平衡杠杆速查（冻结数值 2026-12-24）

| 杠杆 | 位置 | 当前值/范围 | 影响 |
| --- | --- | --- | --- |
| courseBase | `subjects.json` | 语数 4.8 / 英 4.2 / 理化生 3.3 / 政史地 2.4 | 日常课时产出 |
| EXAM_WEEK_BASE | engine | 0.5 → 1.0（6 周爬坡） | 考试难度节奏 |
| questions.base | `questions.json` | 72 题型 14.0-26.2 | 单题基础分 |
| tiers.minRatio | `tiers.json` | grades 0.22-0.72 / gaokao 0.44-0.87 | 录取与大学档门槛 |
| scheduleTrackEach | `stages.json` | 4（选科每科课时 +4） | 选科科目经验速率 |
| SP_PER_EXP | engine | 2.0 | 商城货币速率 |

模拟对照基准：`node tools/sim_v9.js 2000` → smart 顶尖 65%、random 顶尖 30% / 留级 0.07/世。
