# V10 全随机盘面 · 自动深度试玩问题报告（godot 单端；web 冻结不跑）

- 工单：V10 版全面试玩批（制作人不在场，代理试玩员）。任务性质：QA 试玩 + 工具修复——游戏本体零改动（engine.gd/save_manager.gd/game.gd/achievements.gd/cloud_save_adapter.gd 未动，web/ 未动）。
- 驱动：`godot/tools/playtest_life.gd`（本批扩展：sim/ui 双模式 × smart/random/reroll 三策略 + 逐学段 STAGE 记录 + probe 盘外驱动探针；B33 版 3 seed 口径保留为默认参数）。执行日期 2026-12-29。
- Seed 组：`20261228, 777, 31337, 42, 1001, 20241225, 55555, 90210`（8 seed × 3 策略 × 2 驱动 = 48 条完整一世，全部到结局，无卡死、无异常栈、无 NaN、无内部结构暴露）。
- 视觉抽查：`_pc_shot*.gd` 系列重抓 30+ 帧（**注：截图工具必须带窗口跑**——`--headless` 是 dummy 渲染器，`get_texture().get_image()` 返回 null，`save_png` 必炸；去掉 `--headless` 正常出 1028×578 帧，见 P2-8）。
- 存档链路：`verify_save.gd` PASS（读档续玩 第3.0周→第4.0周）+ `verify_legacy_save.gd` 3 PASS（V9 旧档拒载 / V10 读回 / 拒载后「开始新一世」正常开新世）。
- 对照 B33 报告：P1-1（RulesLayer 双 add_child 刷日志）已修复——本批 24 条 UI 世 0 条该 ERROR；P2-1（finalize 幂等挡失效）已修复——本批幂等挡观察 0 触发；T-1（`Game.result_next()` 无定义）已过时——game.gd:522 已实现。

---

## P0（崩溃 / 卡死 / 不可通关）

**无。** 48 条完整一世（16 sim 引擎级 + 24 UI 真信号链 + 8 reroll 变体）全部到达结局；同 seed 复跑 sim 与 UI 输出逐行全等（确定性 ✓）；退出码全 0。

---

## P1（功能异常 / 玩家可感知的断裂）

### P1-1 【godot·全部 24 条 UI 世】抽取链断裂：免费票常年空转 + 池满 379 次报错无 UI 解法 + 抽取反馈是假动画

- **实测**：UI 三策略 24 世共 379 次「免费抽取失败：池子已满 12 张，请在池子里选一张替换」（smart 161 / random 58 / reroll 160）——每世 15~20 周，玩家每周点抽取卡都只得到一条报错 toast。
- **链路核对**（代码定位）：
  1. `engine.gd:3743`：池 ≥12 时 `draw_behavior_pick` 返回 `needReplace`；
  2. `main_ui.gd:1163-1172`：`_on_draw_pressed` 对 `needReplace` 只发一条 `stage_event` 报错——**全 UI 没有任何「选一张替换」的入口**（B33 语义里替换走手牌，V10 手牌链死代码，见 P2-4）；
  3. 抽取卡 tooltip（`main_ui.gd:869`）写「定向抽取：重摇行为落位（每周 1 次免费…）」——V10 里抽取只是**入池**（`draw_behavior_pick` 尾部 `pool.append`），不动盘面落位；且抽取成功后播 `_board_spin_anim()` 轮盘动画（`main_ui.gd:1162`）——**盘面数据实际一格未变，动画是假反馈**。
- **玩家视角**：点了「抽取」→ 盘面重转一圈 → 什么都没变 → 第二周再点 → 「池子已满」报错 → 免费票变废纸。B27「看得见反馈」专项的直接反例。
- **附**：V10 里池的唯一兑现口是考试周 `land_behaviors` 自动落盘（exam 空 格）——日常周 25 格 spin 后全满（course+play+behavior 无 empty），玩家池货在考试前完全不可见。抽取→兑现链路跨 2~5 周且全程无提示。

### P1-2 【godot】周事件「换座位」是死事件——文案承诺强制重摇，全引擎无消费者

- `engine.gd:299`：`{"id": "seat", "name": "换座位", "icon": "🔄", "desc": "本周行为落位强制重摇一次"}`——grep 全 engine.gd，`seat` 无任何效果代码（pick_week_event 抽到后只展示文案，本周落位不重摇）。
- 玩家读到文案会等「落位变化」，实际零效果。V9 移植时效果丢失或从未实现；V10 随机落位后「换座位=重摇」语义与拉杆重摇高度重叠，建议改文案或改效果（归属 B27/B 工具批后内容批）。

### P1-3 【godot】商城副标「装备触底边出口行才生效」与 V10 引擎摆放即生效直接矛盾——B24 的修正方向装反了

- **引擎侧（唯一真相）**：`engine.gd:996-1006 bag_effects`：V14 v2 起「装备常驻驱动——摆放即生效（原『触底边出口行』门槛废除）」，`v2_spawn_weights` 同样遍历全部 `bag.placed` 不看坐标。
- **UI 侧矛盾**：
  - 商城副标 `main_ui.gd:2664`：「背包 LvN（w×h）· **装备触底边出口行才生效** · 购买后到「背包」托盘放置」——B23/B24 批按 web V9 出口行语义改的这句，与 godot V10 引擎相反（B24 工单记载原句「摆放即常驻生效」被判与出口行矛盾而改成出口行口径——改反了）；
  - 背包屏提示（pc_extra_bag.png）写「装备摆放进背包即常驻生效；双击装备任一格回收」——这句是对的；
  - 背包托盘底部仍渲染绿色虚线**出口行**（pc_extra_bag.png 可见）——死机制的视觉残留，玩家会把装备刻意摆到底行。
- 同一句商城文案 web 侧（出口行机制）与 godot 侧（摆放即生效）语义本就应分叉——镜像审计把 web 口径带进了 godot。

### P1-4 【godot·视觉】选科卡文本左溢出被裁切——标题图标/副标/当前组合行三处开头被卡片左边缘吃掉

- pc_extra_track.png：副标「…物/史二选一（首选）+ 再选两门…」首字「物理/历」被裁；「当前组合（0/3）：未选」行首同样被裁；标题「高二选科·3+1+2」前的表盘图标半出。
- 复现：`_pc_shot_extra.gd` 的 track 帧，或实机进高二选科。v14 密度批把四卡改「内容垂直居中+CTA 沉底」时内容区左边距被压没（同批 result/school 卡需要一并复看——result 卡见 P2-3）。

---

## P2（文案 / 显示 / 平衡观察）

### P2-1 【godot·全部 UI 世】工单卡标题重复：「章目标：章目标·选科分叉」

- pc_02_daily.png / pc_extra_settled.png 右下工单卡：「章目标：章目标·锁格取舍」「章目标：章目标·选科分叉」——章目标 quest 的 name 自带「章目标·」前缀（engine.gd QUESTS 表），渲染层又拼了一层「章目标：」（main_ui 工单行 meta.quest_title 链）。main_ui 去重即可。

### P2-2 【godot】考试结算公式行是「倍率汤」：13+ 个乘数无归组、两个无名裸乘数、🧭 emoji 豆腐块、与底栏按钮重叠

- pc_04c_ending_layer.png 底部：「数学·乘法题：基础 10.5 ×等级 1.60 ×思考 1.86 ×属性 2.12 ×方法 ⏱番茄钟×1.070 📐解题四步法×1.16 [🧭豆腐]×1.05 ×1.30 ×习惯 👂专注听讲 ×1.015 📝笔记习惯×1.015 … 🔄错题复盘×1.020 ×1.121」
- 三个子问题：①`🧭`（思维导图，engine.gd:3211 追加）在该 strip 字体下缺字形渲染为豆腐块（右栏 chips 同 emoji 因不显示 emoji 而未暴露）；②`×1.30`（🎯专注）与行尾 `×1.121`（总乘数）无名称标签——factors 拼接时分段乘数裸奔（engine.gd:3390-3400）；③该两行文字延展进底栏按钮区（点击跳过/指南/结算本周 下方），视觉上互相穿插。
- 玩家会整段跳过。建议 B27 后的文案批：乘数分组（基础/属性/方法/习惯）+ 补名称 + 截断折叠。

### P2-3 【godot·视觉】高考报告卡（result detail）约 90% 空白——信息密度失衡

- pc_04c_ending_layer.png：卡片中央偏左一小块原始文本（「gaokao · 985/211 / 总分 3000.0/1500 / 知识等级：… / 思考 86.0 逻辑 30.0 习惯 9 项 / 距「顶尖名校」：数学需 A 级」），无大字号档位标题、无分数条、无分科布局，四周大片留白，底部红条「查看人生结局」。
- v6 密度批「result detail 取消 360 强制高」后内容未重排。非渲染异常（无黑块/错位），属版面未完成感，归内容/视觉批。

### P2-4 【godot·代码层】V10 手牌链三函数零调用——UI 永远没有手牌，日常周 0 个可放置格

- `redraw_hand` / `place_hand_card` / `discard_hand_card`（engine.gd:1770/1795/1819）全项目无调用方（grep scripts/ 仅 engine 自身）；`draw_hand` 仅被 `redraw_hand` 调。V10 spin 后日常盘 25 格全满（无 behavior 空格），即使有手牌也无处可放。
- 影响：playtest UI 驱动里保留的「手牌放置循环」永远空转；规则文本若提「手牌」即是空头支票（当前规则文本未提，暂无文案债）。建议：后续内容批要么把「重抽手牌」接到 UI（重摇经济已就位：rerollsThisWeek 双键共享），要么从引擎删链（B27 不动语义，此处仅登记）。

### P2-5 【godot·代码层】习惯点亮判据把邻接点数无条件折算成 1——邻接计算在习惯链里已成死码味道

- `engine.gd:1072`：`var pts: int = 1 if behavior_interactions(state, idx, b.id) >= 0 and HABIT_SOURCE_ORDER.has(b.id) else 0`——`behavior_interactions`（邻接课时点数）算了但只判 `>= 0`（恒真），等效「落盘即 +1」。同文件结算经验（settle_steps L3544-3563、compute_daily L2314-2323）仍用邻接加成。
- 结果：**两套并存口径**——经验=邻接生效，习惯/负面=落盘即累计。规则文本第四/六/七节确实分别写了两个口径（v6 纠错后），与实现一致，但玩家极难区分「哪个行为哪种生效」。建议文案批在行为图鉴逐条标注「经验按邻接 / 点亮按落盘」。（负面侧 L3571-3582 演出层 negTrack 步骤仍带 `touches` 邻接条件——不邻接课时的负面照样累计但不显示进度步，演出与引擎不同步。）

### P2-6 【godot·文案】自习课汇总行残留「错题本邻接 ×…」措辞

- `engine.gd:2779`：「📕 错题本邻接 ×%s（%s 格）」——V10 里 cuotiben 对自习已是全局生效（L2312 `v2_method_equipped`），「邻接」二字失实；`agg.self.cuotibenTiles` 计的是自习格数。改「错题本 ×%s（自习 %s 格）」级别的小修。

### P2-7 【godot·文案】隐藏结局 judge 的展示条件与引擎不符：「多世累计高分」≠唯一触发

- `endings.json judge.cond`：「多世累计高分（判官 KPI 达标）」；引擎 `engine.gd:4612`：`high_runs >= 2.0 or life_score >= 95.0`——**单世 95 分也触发**。本批 sim reroll seed 777（lifeScore 95）单世即出 judge。文案建议补「或单世满分 95+」。

### P2-8 【godot·工具链】截图工具必须带窗口跑——`--headless` 下 `save_png` 必炸（本批踩坑记录）

- Godot 4.5 `--headless` 用 dummy 渲染器，`get_viewport().get_texture().get_image()` 返回 null，`_pc_shot*.gd`/`verify_main_v14.gd` 的 save_png 报 `Cannot call method 'save_png' on a null value`。去掉 `--headless` 直接跑（本机桌面环境）正常出 1028×578 帧。此前批次帧为 1280×720（窗口模式分辨率差异，帧字节漂移不入库——按「_pc_shot 出帧推进存档」纪律，本批重抓帧仅目视核对不提交）。

### P2-9 【godot·平衡观察】burnoutEver 的负面习惯通道一枝独秀，压力通道几乎不触发

- 引擎（engine.gd:4591）：`burnout_ever = burnout ≥ 3 或 neg_n ≥ 3`。实测 48 世：
  - **不清负面**（UI 驱动无 clearing，24 世）：negN 一路涨到 3 → mindset burnout **24/24=100%**，结局 layoff/burnoutTop；
  - **每周清负面**（sim parity 策略，16 世）：burnout 5/16=31%；
  - 压力通道：stage 末端 stress 最高 62（UI 777 senior_y3）——按周 stress≥65 累计 burnout 的路径在常规节奏下几乎到不了 3（考前休整 +10 脑/体力 -5 压还压着）。
- 结论：**「订正贴/错题本清除」是结局分布的第一杠杆**——清与不清是「好结局 vs 必然坏结局」的分水岭，中间态不存在。B27 若想拉开分布，优先调 neg≥3 触发线（→4？）或清除手段强度/成本。

### P2-10 【godot·平衡观察】结局分布过窄：48 世 0 次 perfect/comeback/specialty/balanced/smallJoy/zhuanke/relapse/burnoutDead

- 全 48 世结局：layoff 27（56%）/ ordinary 11 / burnoutTop 7 / intl 2 / judge 1；大学档：u_985 为主，smart 全 8 世 u_985。
- 留级 0 次（retainedTotal 全 0）→ relapse 链（retained≥2）完全不触发；perfect（66/5/60/50）差口气（stress<60 与 habit≥5 同时达成难）。
- sim 阶段末端数据（777 smart）：habit 5-8 项稳定、academic 12→36 线性爬、stress 0-45 区间——「学段末端 stress 普遍 <60」使 healthy 结局判定（stress≤50+mood≥55）在 smart 下几乎必过，healthy 加成 +8 又推高 lifeScore。
- B27 建议旋钮（数据支撑见下表）：①u_intl/u_zhongdian 档位 req 与 hobby/英语档联动已存在但 sample 里 intl 只在 random 出——smart 策略永远选物理化学生物 → intl 链对「认真玩」玩家不可达，建议给 smart 轨道留 intl 分叉（英语 req 放宽或 hobby 触发）；②relapse 需要 retained≥2 但补考保底（makeupBail 普高保底）使留级几乎不可能——低学力线 academic<16 也几乎不触发（C 档开局注入后 12+）——若要保 relapse 存在感，须压开局注入或调 16 线。

### P2-11 【godot·平衡观察】积分重度通胀：期末 sp 上千，无消费出口

- UI 777 smart：sp 54 → 524 → 596 → 1195 → **1977**（期末）；sim 同量级（senior_y2 末端 682~1269）。商城每结算周一轮 smart 采购只花 ~200-400（5 件封顶：扩容+装备 22 件 + 消耗品），后期纯囤积。
- B27 建议引入晚期消费口（高三特供高价品/积分→抽卡转化的沉没池），或压 sp 产出乘区（SP_PER_EXP / 习惯 spMult）。

### P2-12 【godot·手感数据】重摇 A/B：方差旋钮，非收益旋钮——系统副本不回池是反直觉点

- sim smart vs reroll（同 8 seed，唯一差异=每周免费重摇必用）：lifeScore 均值 85.6 → 84.4（-1.2），但单 seed 波动 -20 ~ +22：777 +22（73→95 出 judge）、20241225 +1、31337 -14（88→74）、55555 -20（91→71）。
- 机制解释：`reroll_board` → `reclaim_hand` 系统副本（uid s 前缀）**直接丢弃不回池**（engine.gd:1849-1852），已落的好格重摇即蒸发；新盘全随机。重摇是「再赌一把」而非「优化」——设计上成立，但规则文本「整盘重来」未提「已落行为会消失」，玩家第一次重摇大概率亏损，建议文案补一句或把系统副本改回池（后者动平衡，归属 B27 拍板）。
- 重摇次数经济：免费 1 次/周 × ~33 周 = 25 次/世（UI reroll 实测 25/世全用满），付费 15 积分/张在通胀下无约束力（见 P2-11）。

### P2-13 【godot·手感数据】盘外驱动可感知性度量（probe 模式 400 spin 大样本）

| 配置 | 权重 gen/long/play | 盘面占比 gen | long | play | 相对 base 变化 |
|---|---|---|---|---|---|
| base（开局默认） | 1.00/0.70/0.65 | 32.3% | 22.9% | 20.8% | — |
| +方法 xueba+cuotiben | 1.30/0.70/0.65 | **37.7%** | 20.1% | 18.4% | gen +5.4pp（约 +1.3 格/盘） |
| +装备 bookset+printer | 1.25/1.00/0.65 | 32.9% | **26.4%** | 16.8% | long +3.5pp（约 +0.9 格/盘） |
| +习惯×3 | 1.15/0.70/0.65 | 34.9% | 21.1% | 20.0% | gen +2.6pp（约 +0.7 格/盘） |
| +负面×2 | 1.00/0.70/0.75 | 31.8% | 21.4% | **22.8%** | play +2.0pp（约 +0.5 格/盘） |
| 全叠加 | 1.70/1.00/0.75 | **37.6%** | 21.7% | 16.6% | gen +5.3pp |
- 结论：方法/装备（大权重）**盘面可感知**；习惯点亮/负面固化（0.05/项线性）**单盘不可感知**（≤0.7 格），只有累计到 5+ 项才接近方法级。玩家「点亮习惯→盘面变化」的因果预期会落空——建议 B27 把习惯盘外驱动从 0.05 提到 0.08-0.10，或改给「点亮瞬间一次性奖励+盘面高亮」的强反馈。

---

## 数据表

### 1) sim 模式（引擎级，parity 策略；「周数」=settle_step 调用数≈2×真实周+任务步，仅横向可比）

| seed | smart | random | reroll |
|---|---|---|---|
| 20261228 | 普通本科 91 healthy u_985 | 国际视野 83 healthy u_intl | 普通本科 92 healthy u_985 |
| 777 | 优等生的裁员信 73 burnout u_985 | 功成身病 61 burnout u_intl | **隐藏·判官好评 95 healthy u_985** |
| 31337 | 普通本科 88 healthy u_985 | 国际视野 71 struggle u_intl | 优等生的裁员信 74 burnout u_985 |
| 42 | 优等生的裁员信 72 burnout u_985 | 功成身病 65 burnout u_intl | 优等生的裁员信 71 burnout u_985 |
| 1001 | 普通本科 90 healthy u_985 | 普通本科 63 struggle u_zhongdian | 普通本科 91 healthy u_985 |
| 20241225 | 普通本科 89 healthy u_985 | 优等生的裁员信 53 burnout u_zhongdian | 普通本科 90 healthy u_985 |
| 55555 | 普通本科 91 healthy u_985 | 优等生的裁员信 54 burnout u_zhongdian | 优等生的裁员信 71 burnout u_985 |
| 90210 | 普通本科 91 healthy u_985 | 优等生的裁员信 64 burnout u_985 | 普通本科 91 healthy u_985 |
| 均值 lifeScore | 85.6 | 63.9 | 84.4 |

### 2) UI 模式（真信号链；rounds=结算周数=真实周；draws/rerolls/shops/buys/sprints=工具动作计数）

| seed | smart | random | reroll |
|---|---|---|---|
| 20261228 | 裁员信 68/34周 draws59 buys5 | 裁员信 58/34 draws47 | 功成身病 75/34 rerolls25 |
| 777 | 功成身病 73/33 draws60 u_top | 裁员信 63/34 draws44 | 功成身病 76/33 rerolls25 u_top |
| 31337 | 裁员信 68/34 draws60 | 裁员信 67/34 draws44 | 裁员信 69/34 rerolls25 |
| 42 | 裁员信 69/34 draws66 | 裁员信 68/34 draws57 | 裁员信 70/34 rerolls25 |
| 1001 | 功成身病 73/34 draws65 u_top | 裁员信 68/34 draws44 | 裁员信 70/33 rerolls25 |
| 20241225 | 裁员信 67/34 draws67 | 裁员信 61/34 draws50 shops0 | 裁员信 71/33 rerolls25 |
| 55555 | 裁员信 67/34 draws59 sprints1 | 裁员信 61/34 draws53 | 功成身病 75/33 rerolls25 u_top |
| 90210 | 裁员信 67/34 draws61 | 裁员信 67/34 draws44 | 裁员信 69/33 rerolls25 |
| 均值 | 68.9 | 64.6 | 71.9 |

- UI 三策略 mindset 全部 burnout（24/24）——UI 驱动未实现清负面对策（工具口径，非游戏缺陷）；与 sim（有 clearing，5/16）对照反证 P2-9 结论。

### 3) 学段节奏 + 资源曲线（UI 777 smart；stage_weeks÷2=真实周）

| 学段 | 周 | 档 | sp | 体力 | 心情 | 压力 | 习惯/负面 | 学力(academic) |
|---|---|---|---|---|---|---|---|---|
| 初一 | 6 | 普通 | 54 | 72 | 84 | 27 | 6/1 | 16 |
| 初二三 | 8 | 学段标兵 | 524 | 80 | 92 | 34 | 6/3 | 28 |
| 高一 | 5 | 学段标兵 | 596 | 97 | 85 | 44 | 7/3 | 37 |
| 高二 | 5 | 学段报告 | 1195 | 100 | 100 | 53 | 7/3 | 49 |
| 高三 | 9 | 顶尖名校 | 1977 | 85 | 99 | 62 | 8/3 | 61 |

- 学段节奏：初一 6 / 初二三 8 / 高一 5 / 高二 5 / 高三 9 周（8 seed 全同——周数固定无留级波动）；压力单调爬升 27→62，期末逼近 65（burnout 累计线）但未过；sp 单调通胀。

### 4) 章目标完成率探针（20 run × 20 周，随机 seed 1000-1019）

- 章目标 chAdj3（邻接课时总数 ≥3）：**20/20 完成**——V10 随机盘下邻接类目标靠运气即过，失去 V9「玩家摆位」的技巧性（登记为设计现状，归属 B27 判断是否改判定口径）。
- 任务投放分布：engCorner/langAcc 10、steady 9、peGoal/cuoZero/mathBoost 7、zeroNeg 5、warnMind/purify/fullNeighbor/exclaim/perfectWeek 1。

### 5) 确定性验收

- sim smart seed 777 双跑：STAGE×4+LIFE 逐行全等 ✓；UI smart seed 777 双跑：STAGE×5+LIFE 逐行全等 ✓。

### 6) 存档链路

- verify_save.gd PASS（周 3→4 续玩）；verify_legacy_save.gd 3 PASS（V9 拒载 / V10 读回 / 拒载后开新世 phase=story junior_y1）。
- 试玩期间写入 user:// 的测试档已清理：fmr_meta_v9.json 恢复原快照，fmr_run_v9.json 已删。

---

## 工具变更（godot/tools/playtest_life.gd，游戏本体零改动）

1. **参数化**：`-- sim|ui <smart|random|reroll> <seeds_csv>`；无参默认保持 B33 口径（ui smart 3 seed）。
2. **sim 模式**（引擎级）：对齐 parity.play_life 的学段继承链 + reroll 变体钩子（免费重摇必用）+ 逐学段 `_health_check` NaN 体检 + 60 拍卡死守卫；修复：原「30 段守卫耗尽」判据误置 guard 循环内（每段误置 p0 中断后续段）→ 移到循环外。
3. **ui 模式扩展**：策略化（random=seed rng 随机选卡/任务 80%/选科池/选校）；免费抽取必用（smart）/50%（random）；考前冲刺（smart）；reroll 策略拉杆必用；结算周商城采购+背包贴底放置（同 parity 口径）；逐学段 STAGE 行（学段节奏/资源曲线）；LIFE 行扩列（endingId/uniId/mindset/draws/rerolls/shops/buys/sprints）。
4. **probe 模式**（新增）：v2_spawn_weights 六配置读数 + 400 spin 落位分布大样本（P2-13 数据源）。
5. 注释勘误：B33 T-1「Game.result_next() 全项目无定义」已过时（game.gd:522 已实现），标注。
6. 已知工具口径限制：UI 驱动未实现清负面（订正贴/错题本）——为保持 B33 行为兼容 + 突出 P2-9 对照；后续若要「全对策 UI 世」可在 smart 分支补 use_removals 等效链。
7. 临时探针 `godot/tools/_dbg777.gd`（章目标完成率/相位调试）未入库留本机待删。

## 本机复验命令

```bash
G=D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe
# 默认 B33 口径
"$G" --headless --path godot --script res://tools/playtest_life.gd
# sim 三策略 × 8 seed（各约 1 分钟）
S=20261228,777,31337,42,1001,20241225,55555,90210
"$G" --headless --path godot --script res://tools/playtest_life.gd -- sim smart "$S"
"$G" --headless --path godot --script res://tools/playtest_life.gd -- sim random "$S"
"$G" --headless --path godot --script res://tools/playtest_life.gd -- sim reroll "$S"
# UI 真信号链（慢，各 5-7 分钟；写 user:// 测试档跑后需恢复快照）
"$G" --headless --path godot --script res://tools/playtest_life.gd -- ui smart "$S"
# 盘外驱动探针
"$G" --headless --path godot --script res://tools/playtest_life.gd -- probe
# 截图（注意：不要 --headless，dummy 渲染器出不了帧）
"$G" --path godot --script res://tools/_pc_shot.gd
"$G" --path godot --script res://tools/_pc_shot_extra.gd
# 存档链
"$G" --headless --path godot --script res://tools/verify_save.gd
"$G" --headless --path godot --script res://tools/verify_legacy_save.gd
```

## 截图引用（godot/ui_review/，本批重抓仅目视核对，帧不入库）

- pc_02_daily.png：日常盘 V10 四色格/顶栏胶囊/盘外驱动右栏/工单卡（P2-1 标题重复）
- pc_03_exam.png：考试盘题面格+答题行为格（紧张/蒙题负面落盘可见）
- pc_04a_result.png：结算后定格+装备替换 sys 行「装备生效：阅读 → 阅读课外书」（v2_ 反馈正面样本）
- pc_04c_ending_layer.png：高考报告卡（P2-2 倍率汤/P2-3 空白）
- pc_extra_shop.png：商城扩容分区（只显下一档✓/已有更高档置灰✓/P1-3 副标文案）
- pc_extra_bag.png：背包托盘（P1-3 出口行残留/「摆放即生效」提示✓）
- pc_extra_track.png：选科卡（P1-4 左溢出）
- pc_extra_settled.png：已结算周+邻接弧线悬停预览
- pc_extra_rules.png：规则弹层 V10 口径全文（拉杆重摇/落位/佩戴全局/摆放即生效）
- pc_vfx_summary.png：中央金色汇总「📖 经验 +23 ✩ 积分 +12」（v2 修复后生效✓）+ 顶部双缎带重叠

---

## P1 修复批回执（2026-12-29，四件全修；纯 bug 不调平衡）

### P1-1 抽取链断裂+假动画 —— 已修（main_ui.gd + game.gd 桥；engine.gd 零改动）

- **needReplace 不再是死路**：UI 置 `state.pendingPick` + 进入池点选替换模式（对齐 web V9 `draw`/`draw-replace` 分支语义）——池 chips 全量可点（≤12 张）带「换掉」标记，点一张走 `complete_draw_replace` 完成抽取（game.gd 新桥；引擎 `complete_draw_replace` 此前仅 parity 调用且 pendingPick 从未武装）。替换态池标题提示「点击要替换掉的卡片」，结算自动退模式并清 pendingPick。
- **票务口径**：免费票在替换**完成时**扣除（有票扣票、无票扣 20 积分——对齐 parity 完成后扣票口径）；付费路径 needReplace 不预扣积分（引擎原语义保留）。
- **假动画撤除**：抽取成功不再播盘面轮转动画（V10 抽取=入池，盘面一格未动），改真实反馈 toast「🎣 抽到「x」已入池（n/12）——考试周自动落盘」；30% 方法研读分支同报（含升档播报）。抽取卡 tooltip「重摇行为落位」（V9 语义残留）→「抽 1 张行为入池…池满 12 张时点池中一张替换」。
- **边界**：抽取→考试周自动落盘的跨周引导仅到「池标题+toast 尾注」为止，更强的兑现提示留 B27；rules 文本本无失实措辞，未动。
- **验收**：`tools/_probe_p1fix.gd`（临时件未入库）六段全过（入池+扣票+无动画断言/灌满→needReplace/武装态 pendingPick+池标+12/12 可点/替换完成池守恒+旧卡离池+票扣+pendingPick 清/付费替换扣 20/结算退场）；verify_ui_flow、verify_main_v14 绿；武装态帧 `ui_review/pc_p1fix_replace.png`（未入库）。

### P1-2 换座位死事件 —— 已修（engine.gd；owner 拍板 A 案+闸门条件）

- `spin_daily_board` seat 块：课节格保持原落位，其余格（play/gen/long）按同一盘外驱动权重**重新落位一遍**（desc「本周行为落位强制重摇一次」的既有语义走通），并追加结算笔记「🔄 换座位生效：本周行为落位已强制重摇一次」。位置在装备替换/爱好段之前，后续结算链路不受影响。
- **基线重生成**（按 docs/v10_parity_baseline.md 自带规则）：40 行中 **9 世命中 seat、8 行漂移**（5182s/5546s/5546r/5637s/5728s/5819s/5910r/6638r），其余 32 行逐位不变；**漂移行与 seat 命中一一对应**（`tools/_probe_seat.gd` 只读探针：漂移⇒seat 命中，violations=0；5091 命中但离散桶未翻故同分——lifeScore 为离散函数）。**漂移仅源于 seat 生效，零平衡数值调整**。分布：layoff 16→18 / ordinary 20→16 / intl、burnoutTop 不变；lifeScore 区间 49.0–92.0。
- **闸门**：probe_matrix_v10 13 结局可达性矩阵 **14/14 全过**（重生成后复跑），未触发 B 回退。
- 附带：parity.gd `play_life` 加只读 `probe_counters` 参数（默认 null 完全旁路，基线生成器行为不变）。
- 附带发现：arc1/2/3 关系弧周会覆写 weekEvent 显示但 seat 效果照常生效（探针首轮漏计的根因，已按 roundNotes 标记口径修正计数）。

### P1-3 商城副标+出口行残留 —— 已修（main_ui.gd）

- 商城副标改回 V10 引擎真语义「装备摆放进背包即常驻生效 · 购买后到「背包」托盘放置」。
- 出口行死机制视觉残留三处撤除：绿色发光底槽/⬇ 删除，底行降级普通空格（放置交互不变）；物品描边统一墨色（原「触出口绿描边」）；tooltip 去「触出口生效中」改附「摆放即常驻生效」。
- **边界**：`data/items.json` 11 条装备 desc 的「触出口：…」前缀**未动**——data 层与 web 字节同源锁死（verify_config 字节比对门 + web 冻结红线），登记后续内容批统一处理；engine.gd 两处「触出口」注释未动（零行为，避免 engine diff 混入非 seat 内容）。

### P1-4 选科卡左溢出 —— 已修（main_ui.gd 一处）

- `_build_track` card StyleBoxFlat 补四向 content_margin（28/28/24/20）——v14 密度批「内容垂直居中+CTA 沉底」改造时压掉的边距回归，标题图标/副标/当前组合行三处首字裁切全消（帧目视核对 ✓）。
- 登记同构风险：`_build_subject_pick` 卡同为零边距结构（内容短未暴露），留视觉批复看（本批未动，防过度工程）。

### 全量回归与帧对照

- 六脚本（config / save / full_life / title / main_v14 / ui_flow）+ verify_achievements **全绿**；probe_matrix_v10 **14/14**；playtest 默认 3 seed 全到结局、与 V10 报告 UI smart 行逐值一致（UI 驱动直调 `G.draw_behavior` 不经新 UI 链路，行为零变化）；parity 40 行重生成后逐行可复现。
- 帧：窗口模式重抓五帧（1028×578）——shop/bag/track 内容变化三帧**入库**，rules/settled 内容一致（仅分辨率漂移，按纪律不入库已还原）。
- 本机临时件待删：`tools/_probe_p1fix.gd`、`tools/_probe_seat.gd`、`tools/_pc_shot_p1fix.gd`、`ui_review/_old_pc_extra_*.png`×5、`ui_review/pc_p1fix_replace.png`、项目根 `_parity_new_tmp.txt`。
- 红线遵守：VERSION 未动；无平衡数值调整、结局阈值未动（结局分布漂移仅 seat 生效所致，见 P1-2）；未碰 web/、achievements.gd、cloud_save_adapter.gd；engine.gd 仅 seat 块（owner 批准的既有语义走通）。
