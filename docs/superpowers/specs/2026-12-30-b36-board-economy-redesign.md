# B36 · V11 盘面经济重设计（制作人试玩反馈机制 1/2/3/4 引擎批）

> 日期：2026-12-30。依据：`docs/试玩反馈-20261230.md`（制作人原话）+ `项目文件.md` §3.1 铁律。
> 基线：main d234073 + ui-audit-fix-20261229（人生评审与轮回 b0d698e）。
> 本批 = 引擎语义升级 V10→V11（旧档拒载）+ 对应 UI 接线。web/ 冻结不碰；achievements.gd / cloud_save_adapter.gd / save_manager.gd 不动；main_ui.gd 的 playStage/剧场带区域（_build_theater/_play_stage/_spawn_stage_* 一带）不动（剧场 worker 并行中）。
> 全面再平衡是后续批：本批只保「13 结局可达 + smart/random 梯度 ≥+20pp + 同 seed 确定性」，分布漂移记录进报告。

---

## 0. 制作人原话 → 机制映射

| # | 原话 | 机制 |
|---|---|---|
| 1 | 「摇不是重摆，是相互起作用；不是按结算本周才计数，是一周一定的课，结算就消失了，就你幸运房东一样；转一定次数后，可相互产生方法/习惯等」 | M1 盘面幸运房东式（课表驻留 + 加转 + 内容物周清 + 转次联动） |
| 2 | 「学习分科，每学期固定可得一个基础分，超过就按超过的计，如语文考试上限 150，但积累可以是 180/150」 | M2 分科积累封顶（学期保底 + 考试封顶 + 溢出转化） |
| 3 | 「系统里购买东西，来个日常评价分，用这个分购买」 | M3 日常评价分（新货币，商城并用计价） |
| 4 | 「转盘联动可产生事件/习惯/方法类，每隔几轮让选择一下，得到几个（选一）」 | M4 联动选择（候选 3 选 1 弹层） |

---

## 1. M1 盘面幸运房东式

### 1.1 周课表驻留（「一周一定的课」）
- V10 现状：`spin_daily_board` 每次全盘重建——课表（course_pool）与全部落位一起重摇，`reroll_board` 连课表一起重来。
- V11：**同周内课表驻留**。周首转（`setup_daily_round`）定课表（写入 `state.weekCourses` 与 course 格，现状已如此）；**加转不重抽课表、不动 course 格**。课表内容只在「下一周」重新摇。
- 与 V10 语义对应：`reroll_board` daily 分支从「调 `spin_daily_board` 全盘重摆」改为「调 `spin_extra_board` 局部重摇」（见 1.2）。

### 1.2 加转 = 摇内容物（「摇不是重摆」）
- 新引擎函数 `spin_extra_board(state, rng, events)`（`reroll_board` daily 分支与付费加转共用的内容物重摇核）：
  - **保位**：course 格（一周定的课）；玩家池行为格（`behavior` 且 uid 非 `"s"` 前缀——玩家资产，手动布局成果驻留）。
  - **重摇**：play 格（`play_weight_pick` 重抽）、gen/long 格（系统行为副本重抽，uid 仍走 "s" 前缀消耗制）。
  - 实现复用 P1-2 seat 修复的「课节保位、其余重摇」代码路径形态（seat 块保留不动，spin_extra 独立成函数；二者差别=spin_extra 额外保玩家行为格）。
- **加转货币链**（`reroll_board` 扣费顺序）：本周免费 1 次（`rerollsThisWeek`，现状语义保留）→ 重摇券（消耗品，积分买的消费口保留）→ **付费加转：评价分 `EXTRA_SPIN_REVIEW_COST = 8` /次，每周上限 `EXTRA_SPIN_PAID_CAP = 2` 次（`state.paidSpinsThisWeek`）**。全部不足 → 报错文案列出三条路径。
- 考试局 reroll（`spin_exam_board`）不动（考试盘结构另属考试批；任务机制 1 仅指日常盘）。

### 1.3 内容物周结算消失（「结算就消失了」）
- V10 已成立的部分补齐验收断言：gen/long 系统副本结算即弃（uid "s" 不回池）；玩家池行为周结算 `reclaim_hand` 回池；下一周 `make_board` 全新盘。
- V11 新增：**加转产生的只是当周盘面临时落位，不产生任何盘外持久物**（方法/习惯等持久物只能经 M4 联动候选获得）。

### 1.4 相互作用即时可视
- 加转后 UI 全量刷新（现状 `_refresh` 已做），结算前可反复「调格 → 加转」迭代布局——这就是「转盘内容物相互作用」的玩家表达。

### 1.5 转一定次数产生持久物（接 M4）
- 新计数器 `state.counters.spinCount`：`setup_daily_round`、`reroll_board`（daily 分支）成功后 +1。
- 加转成功后检查联动窗口：`spinCount > 0 且 spinCount % SPIN_LINK_PERIOD == 0`（`SPIN_LINK_PERIOD = 3`）→ 组合满足（见 M4）即弹候选。

---

## 2. M2 分科积累封顶

### 2.1 学期基础保底分（「每学期固定可得一个基础分」）
- 常量 `SUBJECT_BASE_GRANT := 10.0`（经验/科/学段）。
- 注入点：学段首次进入日常周时（引擎 `setup_daily_round` 内幂等门：`state.grantStage != state.stageId` 时注入并置标记；续档/重摇不重复发）。9 科全部发放（含未开考科目——「每学期每科都有基础分」）。
- 播报：`roundNotes` 加「📖 学期开学：每科基础保底 +10 经验」。
- 数值说明：9 科×10=135 经验/学段，≈半个 F 级；抬的是 random 下限（保底语义本义），smart 高位不敏感。分布漂移记录进报告，平衡批再调。

### 2.2 考试按科目封顶计（「语文考试上限 150」）
- V10 已成立：`compute_exam_round` 单科 `min(FULL_SCORE=300, ...)` 封顶 + `exam.scores` 封顶——**补断言**（`capped` 标志已有，验收断言单科 scores ≤ 300）。

### 2.3 积累可超 + 溢出转化（「180/150，超出部分你设计」）
- 三选一取**转化**（最简单可解释：学有余力，积累变评价分；「加成」会动考试乘区破坏 B27 平衡，「结转」与经验 100% 继承语义冲突）。
- 溢出线 = `LEVEL_EXP` 顶格 S 线 730。新纯函数 `subject_overflow_review(state) -> float`：`Σ max(0, exp[s]-730) × OVERFLOW_REVIEW_RATE(0.1)`。
- 触发点：学段收尾 `end_stage` 返回 dict 新增 `reviewGain` 字段（纯算不改 state）；调用方（`game.gd finalize_stage` / `parity.gd play_life` 学段继承段）执行 `meta.review += carry.reviewGain`。
- 口径：**转化不扣经验**（经验继承语义零改动；评价分是溢出的「利息」）。

---

## 3. M3 日常评价分

### 3.1 定义
- 新货币 `review`（日常表现评价分，UI 图标 ⭐）：`state.review`（局内）+ `meta.review`（跨学段）。`default_meta()` 加 `"review": 0.0`（save_manager sanitize_meta 以 default_meta 为底自动兼容，零改动）。
- **清零点**：`new_life_reset`（新的一世=新的人生，评价分清零；跨学段保留）。

### 3.2 来源（周结算，按表现）
- `compute_daily` 返回 dict 新增 `reviewGain`；`apply_daily` 执行 `state.review += reviewGain`（结算流水加行）。
- 公式（全部复用既有 summary 字段，零新计数器）：
  `reviewGain = r1(2.0 + totalExp*0.04 + (1.0 if negPlacedCount==0 else 0.0) + minf(2.0, exclaimCount*0.5))`
  → 典型 3.5-5/周，学段 12 周 ≈ 45-60；负向周、摆烂周趋近 2——「表现分」语义成立。

### 3.3 消费（「商城并用」定案）
- **评价分商品**（新引擎常量表 `REVIEW_PRICES`，data 字节门不动）：
  `bookset 15 / gym 13 / aiTablet 17 / hobbyact 9 / bagpack 8 / lockclip 5 / rerollcore 6 / printer 15 / artset 12 / labkit 14 / polyaBook 15 / nce 15`（≈原积分价 ÷6，四舍五入取整）+ 扩容 `bag1 14 / bag2 20 / bag3 30` + `xueba 12` + `spring 10`。
- **积分商品**（消费口保留）：全部消耗品（sticker/reroll/energy/lockticket/mindcard/checkup/sprintcard/questRefresh/talk）+ 付费抽取 `DRAW_PRICE 30`。
- `buy_item` 按 `REVIEW_PRICES.has(item_id)` 分流扣费货币；余额不足报错文案区分「评价分不足/积分不足」。
- 卖出路径校正（实施期定案）：V10 既有语义=仅 ITEMS replace 类可卖（tutor/cram/phone 家族物品，全为积分商品）→ 卖出返还积分不变；**评价分商品（装备）无卖出路径，V10 语义保持**（装备买断不回收）。
- 加转付费 = 评价分 8/次（见 1.2）——两大消费口互相咬合：评价分买装备/加转，积分买消耗品/抽取。

### 3.4 UI
- 顶栏积分旁新增评价分 pill（⭐）；商城价签按货币显示「⭐x / 💰x」；结算流水「🎓 评价分 +x」行；rules 弹层补 V11 机制表行。

---

## 4. M4 联动选择

- 触发：加转成功后（1.5 窗口）+ 组合满足：`_link_combo_ready(state)` = 本周盘面存在某科目，其 course 格邻接的正向行为格 ≥2（「相邻/组合相互产生」的最小可解释形态）。
- 弹层复用现有 choice 弹层（`pendingChoiceOptions` + `weekChoice` 桥，UI 零新组件）：
  `state.weekChoice = {"evId": "linkPick", "chosen": null}`，`state.pendingChoiceOptions = {"id": "linkPick", "options": [3 项]}`，events 追加 `{"type": "choice", "id": "linkPick", ...}`。
- 候选 3 选 1（确定性生成，零 rng）：
  1. `linkMethod` 研读方法：最低级未满级已解锁方法进度 +1；
  2. `linkHabit` 巩固习惯：未点亮习惯中 `habitTrack` 累计最高者点数 +1；
  3. `linkReview` 表现加分：评价分 +4。
- `apply_choice` 加 `linkPick` 专门分支（三项 fx 落地）。
- **未选兜底**：`settle_round` daily 分支发现 `pendingChoiceOptions.id=="linkPick"` 且未选 → 静默选选项 0（对齐现有「未选默认第一项」语义；sim/parity 零改动）。

---

## 5. VERSION 10→11

- `engine.gd VERSION := 11`。旧档拒载开新世（save_manager 校验 `version==F.VERSION` 单一来源已就绪，零改动）。
- 新 state 字段清单（schema）：`review`(f64)、`grantStage`(String)、`paidSpinsThisWeek`(f64)、`counters.spinCount`(f64)。均进 default/create/sanitize 自动兼容链。
- sim/parity：`parity.gd` 仅两处最小接入——①学段继承段执行 `meta.review += carry.reviewGain`（对齐 finalize_stage）；②smart 策略在 `review≥16 且 paidSpins<2` 时做一次付费加转（让评价分消费口真实进入平衡模拟；random 不加转）。其余 sim 语义零改动。

---

## 6. 验收标准（逐条）

新 `tools/verify_board_v11.gd`（红基线先行，全部断言引擎层）：

| # | 断言 |
|---|---|
| V1 | `VERSION == 11` |
| V2 | 课表驻留：同周加转后 `weekCourses` 与 course 格 content 逐位不变 |
| V3 | 玩家行为驻留：加转后池行为格（非 "s" uid）位置/id 不变；play/gen/long 重摇变化 |
| V4 | 加转扣费顺序：免费票 → 重摇券 → 评价分 8；付费上限 2 次/周；三条全空报错 |
| V5 | 内容物周清：结算后下一周盘面重建、系统副本不回池 |
| V6 | 学期保底：新学段首周每科 exp ≥10；同学段不重复发（重摇/续档幂等） |
| V7 | 考试单科封顶：构造满乘区 state 跑 6 轮，单科 scores ≤300 |
| V8 | 溢出转化：exp=800 → `end_stage.reviewGain == 7.0`；finalize/学段继承后 `meta.review` +7 |
| V9 | 评价分来源：构造 state 验 `reviewGain` 公式逐项；`apply_daily` 后 `state.review` 增加；new_life_reset 清零 |
| V10 | 商城分流：bookset 扣 review 不扣 sp；sticker 扣 sp 不扣 review；评价分不足报错；sell 半价按原货币返还 |
| V11 | 加转付费路径：扣 review 8、paidSpinsThisWeek 计数、上限拦截 |
| V12 | 联动候选：构造组合 + spinCount≥3 加转后 `pendingChoiceOptions.id=="linkPick"`；三选项 fx 各自落地；未选 settle 兜底选 0 |
| V13 | `counters.spinCount` 每次 setup/reroll +1 |

闸门（任务门）：
1. verify_board_v11 全绿 + 既有验收凡编码 V10 盘面语义处按 V11 修断言，八脚本全绿；
2. `probe_matrix_v11.gd`（= probe_matrix_v10 判定链矩阵复用 + V11 链路用例）14/14 → 13 结局全可达；
3. 同 seed 确定性：`sim_balance 60` 双跑逐字节全等；
4. smart vs random 顶尖（rank≥3）差 ≥ +20pp；
5. `docs/v10_parity_baseline.md` 按 V11 重生成（文档自带规则，追加重生成记录③，漂移来源=V11 机制变更）。

---

## 7. UI 接线点（main_ui.gd；剧场带红线区零触碰）

| 位置 | 改动 |
|---|---|
| `_build_top` / `_refresh` 顶栏 | 积分旁加评价分 pill（⭐ 前缀徽章，同款样式） |
| `_build_lever` | 拉杆 tooltip 改「转盘加转：免费 1 次 → 重摇券 → ⭐8/次（每周限 2）」；失败文案走既有 last_error 通道 |
| `_shop_card_row` | 价签按 `F.REVIEW_PRICES.has(id)` 显示 ⭐/💰 前缀 |
| `_refresh` 结算流水 | reviewGain 行渲染（lines 数据驱动，加 type 或复用 event 行） |
| `_build_rules` | 补 V11 机制说明行（数据驱动表加行） |
| choice 弹层 | 零改动（linkPick 走既有 pendingChoiceOptions 渲染） |

## 8. 实施顺序

1. 设计文档（本件）commit；
2. `verify_board_v11.gd` 红基线（跑出 FAIL 清单）commit；
3. engine.gd 机制块（VERSION/M1 spin_extra/M2 保底封顶溢出/M3 评价分/M4 联动）commit；
4. parity.gd / game.gd 接线 + main_ui.gd 接线 commit；
5. 既有验收修断言 + 全门跑绿 + parity 基线重生成 commit；
6. `git merge main`（并行防护）→ 停止点报告（机制落地表/验收结果/分布漂移），不合并 main、不导出 exe。
