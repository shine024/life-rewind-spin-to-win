# V10 实施计划：去小学改初中开局（2001-09-03）+ 年代审计 + 经典学习道具

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 网页母版 V10：删小学三学段（开局直接初一）、序章加"醒来"幕（墙上电子钟 2001-09-03 06:58）、道具 2001 年代审计（AI学习机→系统植入记忆卡、错题打印机→错题活页夹）、新增 4 件经典学习装备 + Polya 方法；godot 侧镜像同步并全验收重跑。

**Architecture:** web 为 oracle：先改 web/data/*.json + web/engine.js + web/app.js → 复制数据到 godot/data → engine.gd 1:1 镜像改 → 重跑 parity 40/40 + 全部 verify_*.gd。学段序列全数据驱动（`STAGE_ORDER[0]` = 初一），引擎流转零改动；唯二引擎语义改动 = 删 junior 选校档 + 新方法 polya 效果计算。

**Tech Stack:** Node 18+（web oracle 验证）、Godot 4.5.1 headless（`$GODOT` 命令见下）、JSON 数据 + 纯函数引擎（JS/GDScript 双镜像）。

**关键环境（Windows Git Bash）：**
```bash
GODOT="/d/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe"
cd "F:\godot fair duet\create\Life Rewind Spin to Win"
```

**对 spec 的两点执行说明（已确认口径）：**
1. spec §4"学段报告学校列显示—（划片）"：现有 UI（web app.js 与 godot main_ui.gd）均**无** schoolName 显示列，不加新列；"划片"由序章第四幕 beat 文案交代（叙事覆盖，YAGNI）。
2. `web/tools/sim.js shopSmart` 购买优先级表不含新装备 id——**不动** sim 策略（保持 sim/parity 两侧策略一致即可，新装备由 random 策略自然购买）。

---

### Task 1: 更新 verify_config 验收计数（先改验收，铁律 3）

**Files:**
- Modify: `godot/tools/verify_config.gd:2-18`

- [ ] **Step 1: 改 EXPECT 表与头注释**

`godot/tools/verify_config.gd` 头部（第 2-18 行）替换为：

```gdscript
## T1 验收脚本（headless）：
##   Godot_v4.5.1-stable_win64_console.exe --headless --path godot --script res://tools/verify_config.gd
## 验收项（V10：去小学改初中开局 + 经典学习道具）：
##   加载无错误；subjects 9 / methods 11 / logics 10 / habits 9
##   / items.equips 22 / endings 8 / questions 27 / stages.order 5；VERSION = 9
## 附加：开发环境下与 ../web/data 逐文件字节比对，防止双份数据漂移（网页母版为 oracle）。

const EXPECT := [
	["subjects", "", 9],
	["methods", "methods", 11],
	["logics", "logics", 10],
	["habits", "", 9],
	["items", "equips", 22],
	["endings", "endings", 8],
	["questions", "", 27],
	["stages", "order", 5],
]
```

- [ ] **Step 2: 跑一次确认按预期 FAIL**

Run: `$GODOT --headless --path godot --script res://tools/verify_config.gd 2>&1 | tail -15`
Expected: FAIL 数条（methods = 10，应为 11；items.equips = 18，应为 22；stages.order = 8，应为 5），字节比对项也可能报数据漂移（尚未改）。这正是 TDD 红灯。

- [ ] **Step 3: Commit**

```bash
git add godot/tools/verify_config.gd
git commit -m "test(godot): verify_config V10 计数预期 — methods 11/equips 22/stages 5"
```

---

### Task 2: web 数据层 — stages.json 删小学 + tiers.json 删 junior 档

**Files:**
- Modify: `web/data/stages.json`
- Modify: `web/data/tiers.json`

- [ ] **Step 1: stages.json 删三个小学学段**

`web/data/stages.json` 的 `"order"` 数组改为：

```json
  "order": [
    "junior_y1",
    "junior_y23",
    "senior_y1",
    "senior_y2",
    "senior_y3"
  ],
```

并整体删除 `"stages"` 对象里的 `"primary_low"`、`"primary_mid"`、`"primary_high"` 三个键值块（含各自 units/schedule/after），保留 `junior_y1 / junior_y23 / senior_y1 / senior_y2 / senior_y3` 五块原样。删除后 JSON 必须合法（逗号配平）。

- [ ] **Step 2: tiers.json 删 junior 组**

`web/data/tiers.json` 删除整个 `"junior": [ ... ]` 键值块（j_putong/j_zhongdian/j_shiyan/j_waiyu/j_yishu 五校，第 37-148 行），保留 `baseRatio / grades / senior / gaokao`。删除后 JSON 必须合法。

- [ ] **Step 3: Node 快速校验 JSON 合法**

Run: `node -e "const s=require('./web/data/stages.json');const t=require('./web/data/tiers.json');console.log(s.order.length, Object.keys(s.stages).length, Object.keys(t).join(','))"`
Expected: `5 5 baseRatio,grades,senior,gaokao`

- [ ] **Step 4: Commit**

```bash
git add web/data/stages.json web/data/tiers.json
git commit -m "feat(web): V10 数据 — 删小学三学段与初中选校档，开局直接初一"
```

---

### Task 3: web 数据层 — story.json 醒来幕 + endings.json 文案 + items.json 年代改名与新增

**Files:**
- Modify: `web/data/story.json`
- Modify: `web/data/endings.json:15`
- Modify: `web/data/items.json`

- [ ] **Step 1: story.json 加第四幕 wake**

`web/data/story.json` 的 `"prologue"` 数组在 `bind` 幕对象之后追加（注意逗号）：

```json
    ,{
      "id": "wake",
      "title": "第四幕 · 醒来",
      "icon": "⏰",
      "scene": "家中卧室 · 2001年9月3日 周一",
      "beats": [
        { "text": "刺耳的闹钟把你拽出黑暗。你猛地睁眼——天花板、窗帘、贴着海报的墙。这是……小时候的房间？", "art": "room" },
        { "text": "墙上电子钟红字安静地跳动：2001-09-03 06:58。", "art": "clock" },
        { "text": "日历翻在 9 月 3 日，周一。书包立在床边，里面的课本还是崭新的——初一开学第一天。", "art": "calendar" },
        { "text": "你攥了攥拳头。重生了……回到了初中报到这一天。", "art": "dark" },
        { "text": "「按学区划片，家门口的普通初中。督导，从今天开始。」系统的声音在耳边响起。", "art": "sys" }
      ]
    }
```

第二幕 `book` beat 的"小学上课走神"文案**保留**（前世回忆，非可玩学段）。其余不动。

- [ ] **Step 2: endings.json comeback 文案去小学**

`web/data/endings.json:15` 开头一句替换：

```json
      "text": "你不是天才。初中在普通学校里垫底过、留过级。但这一世你没有再放过任何一次机会：每一道错题、每一节自习、每一次早睡。录取结果出来的那晚，系统罕见地没有毒舌，只说了四个字：「卷宗已存。」上升的曲线不会说谎——你把一手普通的牌，打成了赢局。",
```

（只改第一句，其余原样。）

- [ ] **Step 3: items.json 年代审计改名（2 处）**

`web/data/items.json` 中：

`aiTablet` 条目改为（fx 数值不动）：

```json
    "aiTablet":   { "id": "aiTablet", "name": "系统植入记忆卡", "icon": "🧠", "w": 2, "h": 2, "price": 140,
                    "fx": { "courseWeight": { "math": 1.25, "english": 1.25 }, "perWeek": { "stress": 0.3 } },
                    "source": "system",
                    "desc": "触出口：数学/英语课时刷新 ×1.25，压力 +0.3/周（系统直接向宿主大脑推送课程；无实体，不产生现实交互）" },
```

`printer` 条目改为（fx 数值不动）：

```json
    "printer":    { "id": "printer", "name": "错题活页夹", "icon": "🗂️", "w": 1, "h": 2, "price": 90,
                    "fx": { "cuoBonus": 0.2, "clearBonus": 1 },
                    "source": "reality",
                    "desc": "触出口：错题本效果 +20%，每周可清除负向 +1（重点校获取）" },
```

- [ ] **Step 4: items.json 其余 equips 补 source 字段**

`equips` 区其余每件（book/bookset/sports/gym/tablet/hobbyact/bagpack/lockclip/rerollcore/lamp/timer/wordcard/bank/artset/codebook/labkit）在条目内加一行 `"source": "reality",`（id/name/fx 等不动，字段顺序随意，JSON 合法即可）。`consumables` / `family` 区不动。

- [ ] **Step 5: items.json 新增 4 件经典学习装备**

`equips` 对象末尾（`labkit` 之后）追加：

```json
    ,"polyaBook":  { "id": "polyaBook", "name": "《怎样解题》", "icon": "📘", "w": 1, "h": 2, "price": 85,
                    "fx": { "courseWeight": { "math": 1.18 }, "perWeek": { "brain": 0.2 } },
                    "source": "reality",
                    "desc": "触出口：数学课刷新权重 ×1.18，脑力 +0.2/周（波利亚，1982 中译本）" },
    "nce":         { "id": "nce", "name": "《新概念英语》", "icon": "📕", "w": 1, "h": 2, "price": 75,
                    "fx": { "courseWeight": { "english": 1.18 }, "perWeek": { "brain": 0.2 } },
                    "source": "reality",
                    "desc": "触出口：英语课刷新权重 ×1.18，脑力 +0.2/周（外研社 1997 新版）" },
    "huanggang":   { "id": "huanggang", "name": "黄冈密卷", "icon": "📗", "w": 1, "h": 1, "price": 65,
                    "fx": { "courseWeight": { "math": 1.10, "physics": 1.10 }, "perWeek": { "stress": 0.4 } },
                    "source": "reality",
                    "desc": "触出口：数学/物理课刷新 ×1.10，压力 +0.4/周（刷卷代价）" },
    "flashcard":   { "id": "flashcard", "name": "自制记忆卡片", "icon": "🗃️", "w": 1, "h": 2, "price": 70,
                    "fx": { "courseWeight": { "chinese": 1.12, "english": 1.12 }, "perWeek": { "brain": 0.2 } },
                    "source": "reality",
                    "desc": "自习课手工制作、按遗忘周期分盒复习（Leitner 卡片盒）：语/英课刷新 ×1.12，脑力 +0.2/周" }
```

- [ ] **Step 6: methods.json 加 polya 方法**

`web/data/methods.json` 的 `"order"` 数组末尾加 `"polya"`：

```json
  "order": ["cuotiben", "kewai", "mindmap", "pomodoro", "contest", "morning", "feynman", "cornell", "ebbinghaus", "metacog", "polya"],
```

`"methods"` 对象末尾（`metacog` 之后）追加（注意逗号）：

```json
    ,"polya": {
      "id": "polya", "name": "Polya 解题四步法", "icon": "📐", "maxLv": 3,
      "unlock": { "desc": "数学知识 ≥ C 级，且已养成错题复盘习惯", "cond": { "level": { "math": 3 }, "habit": "review" } },
      "desc": "考试数学题 ×1.10→×1.16；相邻数学课思考 +0.3→+0.7/格",
      "specRef": "§7.1 Polya 解题四步法"
    }
```

- [ ] **Step 7: Node 校验 JSON 合法 + 计数**

Run: `node -e "const it=require('./web/data/items.json');const m=require('./web/data/methods.json');const s=require('./web/data/story.json');console.log(Object.keys(it.equips).length, m.order.length, s.prologue.length, s.prologue[3].beats.length)"`
Expected: `22 11 4 5`

- [ ] **Step 8: 重新生成 bundle.js**

Run: `node web/tools/sync_data.js`
Expected: `bundle.js written: 13 data files -> web/data/bundle.js`

- [ ] **Step 9: Commit**

```bash
git add web/data/story.json web/data/endings.json web/data/items.json web/data/methods.json web/data/bundle.js
git commit -m "feat(web): V10 数据 — 序章醒来幕(电子钟 2001-09-03) + 年代审计改名 + 4 件经典学习装备 + Polya 方法"
```

---

### Task 4: web/engine.js — 删 junior 选校链 + STAGE_ID 默认初一 + polya 效果 + BAG_EQUIP_ORDER

**Files:**
- Modify: `web/engine.js:37,248,259,427?,451-457,1084,1258,1571,1668-1683,2222-2230,2336-2344,2987`

- [ ] **Step 1: STAGE_ID 默认学段改初一**

`web/engine.js:36-39` 改为：

```js
  const STAGE_ORDER = STAGES_DATA.order;
  const STAGE_ID = 'junior_y1';             // 默认学段（兼容旧导出；运行时以 state.stageId 为准）
  const STAGE = STAGE_CONFIG[STAGE_ID];
  const WEEK_SCHEDULE = STAGE.schedule;     // 兼容旧导出：默认学段课表
```

- [ ] **Step 2: BAG_EQUIP_ORDER 追加 4 件**

`web/engine.js:248` 改为：

```js
  const BAG_EQUIP_ORDER = ['book', 'bookset', 'sports', 'gym', 'tablet', 'aiTablet', 'hobbyact', 'bagpack', 'lockclip', 'rerollcore', 'printer', 'lamp', 'timer', 'wordcard', 'bank', 'artset', 'codebook', 'labkit', 'polyaBook', 'nce', 'huanggang', 'flashcard'];
```

- [ ] **Step 3: 删 JUNIOR_TIERS 常量**

`web/engine.js:451-457` 区块改为（删 JUNIOR_TIERS 行，注释同步）：

```js
  // 录取档（V10：开局初一划片入学，无小升初选校；仅中考后升高中 + 高考录取档）
  const TIERS = D.tiers;                    // web/data/tiers.json：grades/senior/gaokao
  const GRADE_TIERS = TIERS.grades;
  const SENIOR_TIERS = TIERS.senior;
  const GAOKAO_TIERS = TIERS.gaokao;
  const RETAINED_TIER = GRADE_TIERS.find(t => t.rank === 0);
```

- [ ] **Step 4: 删 schoolTableOf 的 junior 分支**

`web/engine.js:2222-2230` 区块改为：

```js
  // ============ V9 选校节点（V10：仅中考后升高中 §8.2 高中 6 档） ============
  function schoolGateOf(state) {
    const after = stageOf(state).after;
    return after && after.type === 'school' ? after.gate : null;
  }
  function schoolTableOf(state) {
    return schoolGateOf(state) === 'senior' ? SENIOR_TIERS : null;
  }
```

- [ ] **Step 5: schoolFeature 去 junior 死代码**

`web/engine.js:2336-2344` 改为（删 playBonus/hardBias/j_* 分支；hardBias 消费点下一步同步）：

```js
  function schoolFeature(state) {
    const id = state.schoolId;
    return {
      courseBonus: (id === 's_zhongdian') ? 1 : 0,
      weightMod: (id === 's_wenke' ? { chinese: 1.3, english: 1.3 } : (id === 's_lique' ? { math: 1.3, physics: 1.3 } : null))
    };
  }
```

`web/engine.js:1571` hardBias 消费点改为：

```js
    const weekBase = EXAM_WEEK_BASE(state.round) * (state.mockEvent && state.mockEvent.id === 'mockStar' ? 1.2 : 1);
```

- [ ] **Step 6: 导出表删 JUNIOR_TIERS**

`web/engine.js:2987` 该行删掉 `JUNIOR_TIERS, ` 一项，变为：

```js
    TIERS, GRADE_TIERS, SENIOR_TIERS, GAOKAO_TIERS, RETAINED_TIER, INIT_STATS, CENTER_IDX, HABIT_IDX, METHOD_IDX, NEIGHBORS,
```

- [ ] **Step 7: 日常效果加 polya（与 feynman 同型：静默 dThink）**

`web/engine.js:1084`（`const lvMeta = ...` 行）之后加一行：

```js
    const lvPolya = eqMap.get('polya') || 0;
```

`web/engine.js:1092`（`const morningThink = ...` 行）之后加一行：

```js
    const polyaThink = lvPolya ? (0.3 + 0.2 * (lvPolya - 1)) * power : 0;   // Polya：相邻数学课思考 +0.3→+0.7/格
```

`web/engine.js:1256`（费曼邻格思考行）之后加：

```js
        if (course === 'math' && hasMethodAt(idx, 'polya') && polyaThink > 0) { dThink += polyaThink; } // Polya 佩戴：邻格思考（对齐费曼，不进 mParts）
```

- [ ] **Step 8: 考试效果 examMethod 加 polya**

`web/engine.js:1670`（`const lvContest = ..., lvMorning = ...` 行）改为：

```js
    const lvContest = methodLv(state, 'contest'), lvMorning = methodLv(state, 'morning'), lvPolya = methodLv(state, 'polya');
```

`web/engine.js:1678-1681` math 分支（`if (subject === 'math') {` 块内、思维导图行**之前**）加：

```js
      if (lvPolya) { const m = 1 + (0.10 + 0.03 * (lvPolya - 1)) * power; mult *= m; notes.push(`📐解题四步法×${m.toFixed(2)}`); }
```

- [ ] **Step 9: Node 冒烟 — 引擎加载 + 一世跑通**

Run: `node -e "const F=require('./web/engine.js');console.log(F.VERSION, F.STAGE_ORDER[0], !!F.METHODS.polya, F.BAG_EQUIP_ORDER.length, Object.keys(F.schoolFeature({schoolId:'x'})))"`
Expected: `9 junior_y1 true 22 [ 'courseBonus', 'weightMod' ]`

Run: `node web/tools/sim_v9.js 3 smart 2>&1 | tail -12`
Expected: 无异常抛出；`policy=smart | runs=3`，学段统计只出现 `junior_y1/junior_y23/senior_y1/senior_y2/senior_y3` 五键，无 primary_*。

- [ ] **Step 10: Commit**

```bash
git add web/engine.js
git commit -m "feat(web): V10 引擎 — 默认学段初一、删 junior 选校链与死代码、Polya 四步法效果、装备目录 22 件"
```

---

### Task 5: web UI — 序章 LED 电子钟 + 醒来幕文案

**Files:**
- Modify: `web/app.js:1050-1073`
- Modify: `web/style.css:856-860` 附近追加

- [ ] **Step 1: app.js renderPrologue 加 art 键 + clock LED 分支**

`web/app.js:1050-1053` artMap 改为：

```js
    const artMap = {
      office: '🏢', msg: '💬', dark: '🌑', judge: '⚖️', book: '📜', brush: '🖌️',
      bind: '🔗', sys: '🤖', grade: '📉', room: '🛏️', clock: '⏰', calendar: '📅'
    };
```

`web/app.js:1054-1057` beatsHtml 改为（clock beat 追加 LED 条）：

```js
    const beatsHtml = act.beats.map((b, i) => {
      const shown = i <= (ui.storyBeat || 0);
      const clockLed = b.art === 'clock' ? '<div class="led-clock">2001-09-03 06:58</div>' : '';
      return `<div class="story-beat ${shown ? 'shown' : ''}"><span class="story-art">${artMap[b.art] || '✨'}</span><p>${esc(b.text)}</p>${clockLed}</div>`;
    }).join('');
```

`web/app.js:1066` 末幕按钮文案改为：

```js
            ? '<button class="btn primary big" data-act="story-advance">醒来 · 开启新人生 →</button>'
```

- [ ] **Step 2: style.css 加 LED 钟样式**

`web/style.css` 在 `.story-beat p { ... }`（859 行）之后追加：

```css
.led-clock { display: inline-block; margin: 6px 0 2px 30px; padding: 6px 12px;
  font-family: 'Consolas', 'Courier New', monospace; font-size: 16px; letter-spacing: 3px;
  color: #ff4136; background: #170605; border: 1px solid #40100c; border-radius: 4px;
  text-shadow: 0 0 6px rgba(255, 65, 54, .55); animation: ledblink 2s steps(2) infinite; }
@keyframes ledblink { 50% { opacity: .78; } }
```

- [ ] **Step 3: Node 语法冒烟**

Run: `node --check web/app.js`
Expected: 无输出（语法通过）。

- [ ] **Step 4: Commit**

```bash
git add web/app.js web/style.css
git commit -m "feat(web): 序章第四幕醒来 — 墙上 LED 电子钟 2001-09-03 06:58 + 末幕按钮文案"
```

---

### Task 6: web e2e 脚本改 junior 序列

**Files:**
- Modify: `web/tools/e2e_v9.js:97-124,170,224`

- [ ] **Step 1: 选校测试段改 junior_y23**

`web/tools/e2e_v9.js:97-104`（注释与 stageId）改为：

```js
  // 2) 选校页（推到 junior_y23 学段末：中考后升高中 gate=senior）
  {
    const rng = sim.mulberry32(4242);
    const meta = F.defaultMeta();
    const { state } = F.createRun(meta, rng);
    F.beginLife(state, rng);
    // 快进：直接建初中后段学段，推完初二三到 result
    meta.stageId = 'junior_y23';
```

（该块其余行不动。）

- [ ] **Step 2: 结局测试段 stageId 改 junior_y1**

`web/tools/e2e_v9.js:170` 改为：

```js
      metaWithEnding.stageId = 'junior_y1'; // finalizeRun 后的状态（newLifeReset 已跑）
```

- [ ] **Step 3: 390px 选校段改 junior_y23**

`web/tools/e2e_v9.js:224` 改为：

```js
    const school = mkState('junior_y23', 4242, (st, mt, rng) => advanceUntil(st, rng, s2 => s2.phase === 'result'));
```

- [ ] **Step 4: 语法冒烟 + Node 全量平衡重跑（记录新基线）**

Run: `node --check web/tools/e2e_v9.js`
Expected: 无输出。

Run: `node web/tools/sim_v9.js 100 smart 2>&1 | tail -10` 和 `node web/tools/sim_v9.js 100 random 2>&1 | tail -10`
Expected: 无异常；五学段统计键无 primary_*；把输出的"结局分布/大学档/人均留级/lifeScore avg"记录下来（Task 12 写入交接文档，代替旧基线 58/37/5）。

- [ ] **Step 5: Commit**

```bash
git add web/tools/e2e_v9.js
git commit -m "test(web): e2e 选校/结局测试段改 junior 序列（V10 无小学）"
```

---

### Task 7: godot 数据同步 + engine.gd 镜像

**Files:**
- Modify: `godot/data/stages.json`（复制 web）
- Modify: `godot/data/tiers.json`（复制 web）
- Modify: `godot/data/story.json`（复制 web）
- Modify: `godot/data/endings.json`（复制 web）
- Modify: `godot/data/items.json`（复制 web）
- Modify: `godot/data/methods.json`（复制 web）
- Modify: `godot/scripts/engine.gd:43,129,169,234-246,472-484,1497,1502,1736-1741,2181,2308-2339,3327`

- [ ] **Step 1: 复制 6 份 JSON（字节级同源）**

```bash
for f in stages.json tiers.json story.json endings.json items.json methods.json; do
  cp "web/data/$f" "godot/data/$f"
done
```

Run 校验: `node -e "const fs=require('fs');['stages','tiers','story','endings','items','methods'].forEach(k=>{const a=fs.readFileSync('web/data/'+k+'.json'),b=fs.readFileSync('godot/data/'+k+'.json');if(!a.equals(b))throw new Error(k+' 不一致')});console.log('6 份字节一致 ✓')"`
Expected: `6 份字节一致 ✓`

- [ ] **Step 2: engine.gd — 删 JUNIOR_TIERS 变量与初始化**

`godot/scripts/engine.gd:129` 删行 `var JUNIOR_TIERS: Array = []`。

`godot/scripts/engine.gd:169` 删行 `	JUNIOR_TIERS = TIERS.junior`。

- [ ] **Step 3: engine.gd — BAG_EQUIP_ORDER 常量（godot 是 const，与 web 数组同序）**

`godot/scripts/engine.gd:42` 整行替换为：

```gdscript
const BAG_EQUIP_ORDER := ["book", "bookset", "sports", "gym", "tablet", "aiTablet", "hobbyact", "bagpack", "lockclip", "rerollcore", "printer", "lamp", "timer", "wordcard", "bank", "artset", "codebook", "labkit", "polyaBook", "nce", "huanggang", "flashcard"]
```

（`SHOP_SECTIONS :236` 与背包遍历 `:1316` 均引用该常量，自动生效。）

- [ ] **Step 4: engine.gd — school_feature 镜像 web**

`godot/scripts/engine.gd:472-484` 整函数替换为：

```gdscript
func school_feature(state: Dictionary) -> Dictionary:
	var id: String = str(state.get("schoolId")) if state.get("schoolId") != null else ""
	return {
		"courseBonus": 1.0 if id == "s_zhongdian" else 0.0,
		"weightMod": (
			{"chinese": 1.3, "english": 1.3} if id == "s_wenke"
			else ({"math": 1.3, "physics": 1.3} if id == "s_lique" else null)
		),
	}
```

- [ ] **Step 5: engine.gd — hardBias 消费点简化**

`godot/scripts/engine.gd:2181` 改为：

```gdscript
	var week_base: float = exam_week_base(state.round) * (1.2 if mock_star else 1.0)
```

- [ ] **Step 6: engine.gd — school_table_of 删 junior 分支**

`godot/scripts/engine.gd:3327` 改为：

```gdscript
	return SENIOR_TIERS if gate == "senior" else null
```

- [ ] **Step 7: engine.gd — 日常 polya 效果镜像**

`godot/scripts/engine.gd:1498`（`var lv_corn` 行）之后加：

```gdscript
	var lv_polya: float = _or(eq_lvs.get("polya"), 0.0)
```

`godot/scripts/engine.gd:1502`（`var mind_flat` 行）之后加：

```gdscript
	var polya_think := ((0.3 + 0.2 * (lv_polya - 1.0)) * power) if lv_polya else 0.0
```

`godot/scripts/engine.gd:1736-1737`（费曼邻格思考块）之后加：

```gdscript
			if course == "math" and has_method_at.call(idx, "polya") and polya_think > 0.0:
				d_think += polya_think
```

- [ ] **Step 8: engine.gd — exam_method 加 polya**

`godot/scripts/engine.gd:2314`（`var lv_morning := method_lv(...)` 行）之后加：

```gdscript
	var lv_polya := method_lv(state, "polya")
```

`godot/scripts/engine.gd:2330-2334`（`if subject == "math":` 块内、思维导图行之前）加：

```gdscript
		if lv_polya:
			var mp := 1.0 + (0.10 + 0.03 * (lv_polya - 1.0)) * power
			mult *= mp
			notes.append("📐解题四步法×" + to_fixed(mp, 2))
```

注意：GDScript 同块内已有 `var m :=`，polya 用 `var mp :=` 避免重名（godot 4 同作用域变量不可重复声明）。

- [ ] **Step 9: 语法检查**

Run: `$GODOT --headless --path godot --check-only --script res://scripts/engine.gd`
Expected: 无 error 输出（"Game 未定义"类误报不存在于此文件）。

- [ ] **Step 10: verify_config 转绿**

Run: `$GODOT --headless --path godot --script res://tools/verify_config.gd 2>&1 | tail -15`
Expected: 8 项 PASS（subjects 9 / methods 11 / logics 10 / habits 9 / equips 22 / endings 8 / questions 27 / stages.order 5）+ `T1 验收：全部通过 ✓` + 字节比对通过。

- [ ] **Step 11: Commit**

```bash
git add godot/data/ godot/scripts/engine.gd
git commit -m "feat(godot): V10 镜像 — 数据 6 份同步 + 引擎删 junior 链/加 Polya 四步法/装备目录 22 件"
```

---

### Task 8: godot 验收脚本更新（verify_ui_flow / verify_full_life）

**Files:**
- Modify: `godot/tools/verify_ui_flow.gd:41`
- Modify: `godot/tools/verify_full_life.gd:2-6,27,128-131`

- [ ] **Step 1: verify_ui_flow 序章 guard 放宽**

`godot/tools/verify_ui_flow.gd:41` `while G.state.get("phase") == "story" and guard < 20:` 改为：

```gdscript
	while G.state.get("phase") == "story" and guard < 40:
```

（序章现在 4 幕 19 beats。）

- [ ] **Step 2: verify_full_life 头注释 + guard + 学段断言**

`godot/tools/verify_full_life.gd:2-6` 头注释改为：

```gdscript
## T6-T8 验收（headless，Game 驱动，不依赖 UI 场景）：
##   Godot --headless --path godot --script res://tools/verify_full_life.gd
## 全流程（V10 无小学）：序章(四幕) → 初一 → 初二三(中考→选校升高中) → 高一 → 高二(选科) → 高三(一模/二模/高考)
##        → 结局 → 下一世
## 断言：每学段 result.tier 存在；选校后 schoolBonus 生效；选科后 track 写入；结局 8 条之一；
##      2 世共 10 个学段（5 学段×2）；下一世 stageId 归零。
```

`godot/tools/verify_full_life.gd:27` `while G.state.get("phase") == "story" and guard < 20:` 改为：

```gdscript
	while G.state.get("phase") == "story" and guard < 40:
```

`godot/tools/verify_full_life.gd:128-131` 选校断言区之前（`if ending_id.is_empty():` 块之后）加学段计数断言：

```gdscript
	if stage_seq.size() != 10:
		fails.append("2 世学段总数应 10（5×2），实际 %d：%s" % [stage_seq.size(), ", ".join(stage_seq)])
	else:
		print("PASS  学段序列 5×2：%s" % ", ".join(stage_seq))
	if schools_chosen.size() + school_skip < 2:
		fails.append("2 世应各遇 1 次中考选校节点，实际选 %d + 跳过 %d" % [schools_chosen.size(), school_skip])
```

- [ ] **Step 3: 跑 verify_ui_flow**

Run: `$GODOT --headless --path godot --script res://tools/verify_ui_flow.gd 2>&1 | tail -8`
Expected: `PASS 序章 19 beats 推进 → 进入 初一 第 1 周` + 其余 PASS + `T4+T5 UI 全流程验收：全部通过 ✓`
（若序章 beats 计数不同，按 story.json 实际 beats 数核对：4+6+4+5=19。）

- [ ] **Step 4: 跑 verify_full_life**

Run: `$GODOT --headless --path godot --script res://tools/verify_full_life.gd 2>&1 | tail -12`
Expected: `PASS 到达结局`、`PASS 学段序列 5×2`（只含 junior_*/senior_* 共 10 项）、`PASS 选校`、`PASS 下一世启动`、`T6-T8 全流程验收：全部通过 ✓`

- [ ] **Step 5: 跑 verify_save**

Run: `$GODOT --headless --path godot --script res://tools/verify_save.gd 2>&1 | tail -6`
Expected: 全部通过（存档 schema 未变）。

- [ ] **Step 6: Commit**

```bash
git add godot/tools/verify_ui_flow.gd godot/tools/verify_full_life.gd
git commit -m "test(godot): V10 验收 — 序章 4 幕/学段 5×2 断言/选校节点 2 次"
```

---

### Task 9: godot UI — 序章 RichTextLabel + LED 电子钟

**Files:**
- Modify: `godot/scripts/ui/main_ui.gd:315-347,656-663`

- [ ] **Step 1: _build_prologue 的 beats Label 换 RichTextLabel**

`godot/scripts/ui/main_ui.gd:336-337`：

```gdscript
	var beats := _label(vb, "", 15)
	beats.custom_minimum_size = Vector2(560, 320)
```

替换为：

```gdscript
	var beats := RichTextLabel.new()
	beats.bbcode_enabled = true
	beats.fit_content = false
	beats.scroll_active = true
	beats.custom_minimum_size = Vector2(560, 320)
	vb.add_child(beats)
```

- [ ] **Step 2: _refresh 序章渲染加 LED 行**

`godot/scripts/ui/main_ui.gd:656-660`：

```gdscript
		var beats_txt := ""
		for i in range(act.beats.size()):
			if i <= Game.ui_flags.story_beat:
				beats_txt += "▸ %s\n\n" % str(act.beats[i].text)
		(prologue.get_meta("beats") as Label).text = beats_txt
```

替换为：

```gdscript
		var beats_lbl: RichTextLabel = prologue.get_meta("beats")
		beats_lbl.clear()
		for i in range(act.beats.size()):
			if i <= Game.ui_flags.story_beat:
				beats_lbl.append_text("▸ %s\n\n" % str(act.beats[i].text))
				if str(act.beats[i].get("art", "")) == "clock":
					# LED 电子钟（与 story.json wake 幕对应；web 侧为 .led-clock div）
					beats_lbl.append_text("[color=#ff4136]  ▌ 2 0 0 1 - 0 9 - 0 3   0 6 : 5 8 ▐[/color]\n\n")
```

- [ ] **Step 3: 末幕按钮文案**

`godot/scripts/ui/main_ui.gd:663` 改为：

```gdscript
		adv.text = "醒来 · 开启新人生 →" if is_last else "继续 ▸"
```

- [ ] **Step 4: 语法 + UI 流程回归**

Run: `$GODOT --headless --path godot --check-only --script res://scripts/ui/main_ui.gd`
Expected: 无 error（"Game 未定义" 1 条为已知误报，可忽略）。

Run: `$GODOT --headless --path godot --script res://tools/verify_ui_flow.gd 2>&1 | tail -8`
Expected: 全部通过（RichTextLabel 在实例化场景中正常工作）。

- [ ] **Step 5: Commit**

```bash
git add godot/scripts/ui/main_ui.gd
git commit -m "feat(godot): 序章醒来幕 — RichTextLabel LED 电子钟红字 2001-09-03 06:58"
```

---

### Task 10: parity 40/40 + 平衡对照重跑（V10 新基线）

**Files:**
- 无新改动；跑双侧对照并记录数字（Task 12 落文档）

- [ ] **Step 1: Node 侧 parity dump**

Run: `node godot/tools/parity_dump.js 20 > node.txt 2>&1; tail -3 node.txt`
Expected: 正常输出 40 行（20 seed × smart/random），学段序列以 junior_y1 开头。

- [ ] **Step 2: Godot 侧 parity dump**

Run: `$GODOT --headless --path godot --script res://tools/parity_dump.gd -- 20 > godot.txt 2>&1; tail -3 godot.txt`
Expected: 与 node.txt 同结构 40 行。

- [ ] **Step 3: diff 归一化比对**

Run: `diff node.txt godot.txt`
Expected: 每行仅 float 格式差异（如 `84` vs `84.0`），数值与字段零差异。若出现任何实质 diff → 修 engine.gd 镜像后重跑本 Task（不许带病通过）。

- [ ] **Step 4: T9 平衡对照 100 局**

Run: `$GODOT --headless --path godot --script res://tools/sim_balance.gd -- 100 2>&1 | tail -15`
Expected: 结局分布/大学档/留级率与 Task 6 Step 4 的 Node 侧 `sim_v9.js 100 smart` **逐项全等**；五学段统计键无 primary_*。记录数字备用。

- [ ] **Step 5: 清理临时文件 + Commit（如对照中发现修复）**

```bash
rm -f node.txt godot.txt
git status --short   # 若有修复改动则提交：
```

（无文件改动则跳过 commit。）

---

### Task 11: 三份文档同步（交接文档 / 任务清单 / 项目文件）

**Files:**
- Modify: `godot/GODOT交接文档.md`
- Modify: `GODOT交接任务清单.md`
- Modify: `项目文件.md`（文末追加）

- [ ] **Step 1: GODOT交接文档.md 状态与快照更新**

§一 第一段"当前状态一句话"改为（数字用 Task 10 实测结果替换尖括号处）：

```markdown
**游戏已可从序章（四幕，含 2001-09-03 醒来电子钟）一路玩到高考结局再开下一世（V10：开局直接初一，无小学），数值与网页母版零误差**（引擎同 seed 逐位一致），headless 全流程验收 2 世通过；剩余为 UI 打磨批 2（商城/背包摆放/竖屏）与正式像素素材/音效。
```

§一 里程碑表 `T7` 行"8 学段全序列"改"5 学段全序列"；`T10` 行保持。表下加一行：

```markdown
| **V10 内容修订** | ✅ | 去小学改初中开局 + 2001 年代审计 + Polya/经典书系（parity 重跑 40/40） |
```

§四 验收快照：T2 样例行改为（用 Task 10 实测）：

```
node : 7000|smart|junior_y1:学段标兵,...,senior_y3:顶尖名校|perfect|86
godot: 7000|smart|junior_y1:学段标兵,...,senior_y3:顶尖名校|perfect|86.0
```

（seed 与分数以实测为准替换。）T9 平衡块改为实测新数字（注明"V10 基线（开局初一，-66 周）"）。T6-T8 全流程块学段序列改 `junior_y1→…→senior_y3 完整 ×2`；"选校 j_shiyan/s_putong 各 ×2"改为实测（中考选 senior 档）。

§三 复现命令区 parity 命令注释不变；§五 剩余工作表第 1 行"商城完整界面 6 分区"的分区数核对 `SHOP_SECTIONS`（仍 6 分区，装备 22 件）。

§七 提交表追加本 V10 各 commit 行（Task 1-11 的实际 hash）。

- [ ] **Step 2: GODOT交接任务清单.md 追加 V10 变更行**

在任务状态区末尾追加：

```markdown
## V10 内容修订（2026-12-25）
- [x] 去小学三学段，开局直接初一（划片普通初中，无小升初选校）——stages/tiers 数据 + 引擎 junior 链删除
- [x] 序章第四幕"醒来"：墙上 LED 电子钟 2001-09-03 06:58（web .led-clock + godot RichTextLabel 红字）
- [x] 2001 年代审计：AI学习机→系统植入记忆卡（source:system 不落地）、错题打印机→错题活页夹；全部装备标 source
- [x] 经典学习内容：装备《怎样解题》/《新概念英语》/黄冈密卷/自制记忆卡片（Leitner）+ 方法 Polya 解题四步法
- [x] parity 40/40 重跑 + verify_config/ui_flow/full_life 更新通过 + T9 平衡新基线记录
```

- [ ] **Step 3: 项目文件.md 文末追加审计原则**

文末追加：

```markdown
---

## V10 · 2001 年代与道具审计原则（2026-12-25 定案）

**重生落点**：2001-09-03（周一）06:58，初一开学第一天；按学区划片入普通初中。电子钟仅出现在序章醒来幕。

**道具落地原则**：系统空间只发"超前"，一落地 = 现实物。
- `source: system`：系统侧道具，不落地、无实体、不产生现实交互（老师/同学/家长不可见），如「系统植入记忆卡」——唯一可超前的口子。
- `source: reality`：现实道具，必须 2001 年真实可买/可做（学习机=小霸王/步步高、听力机=复读机、错题活页夹、黄冈密卷、《怎样解题》1982 中译、《新概念英语》1997 版、Leitner 自制卡片）。AI 学习机等 2020 年代产品禁止以现实身份出现。
- **物品必须产生行为**：道具效果挂在人物行为链上（触底边出口/邻接/佩戴），不做纯 buff。所有新增道具过本审计线。

**学段**：小学三学段已删（-66 周）；5 学段 = 初一 → 初二三(中考选校升高中) → 高一 → 高二(选科) → 高三(高考)。开局无选校、无 bonus。
```

- [ ] **Step 4: Commit**

```bash
git add godot/GODOT交接文档.md GODOT交接任务清单.md 项目文件.md
git commit -m "docs: V10 交接同步 — 初一开局/醒来电子钟/年代审计原则/新基线数字"
```

---

### Task 12: 终验 — 全套验收一次跑齐

**Files:** 无新改动

- [ ] **Step 1: 依序跑全套**

```bash
$GODOT --headless --path godot --script res://tools/verify_config.gd    # T1
$GODOT --headless --path godot --script res://tools/verify_save.gd      # T3
$GODOT --headless --path godot --script res://tools/verify_ui_flow.gd   # T4/T5
$GODOT --headless --path godot --script res://tools/verify_full_life.gd # T6-T8
node godot/tools/parity_dump.js 20 > node.txt
$GODOT --headless --path godot --script res://tools/parity_dump.gd -- 20 > godot.txt
diff node.txt godot.txt && echo PARITY-OK
rm -f node.txt godot.txt
```

- [ ] **Step 2: 逐条确认输出**

Expected（全部）：
- verify_config：8 项 PASS + 字节比对通过 + `T1 验收：全部通过 ✓`
- verify_save：全部通过 ✓
- verify_ui_flow：`PASS 序章 19 beats 推进 → 进入 初一 第 1 周` + `T4+T5 UI 全流程验收：全部通过 ✓`
- verify_full_life：`PASS 学段序列 5×2` + `T6-T8 全流程验收：全部通过 ✓`
- diff：仅 float 格式差异，`PARITY-OK`

- [ ] **Step 3: git log 汇总核对**

Run: `git log --oneline -10`
Expected: Task 1-11 的提交按序在列；`git status` 干净。

---

## 自审记录（写计划后已核对）

1. **Spec 覆盖**：§3.1→Task 2；§3.2→Task 2；§3.3→Task 3；§3.4→Task 3（改名/新增/source）；§3.5→Task 3（methods.json）+ Task 4（引擎 5 点，比 spec 多 BAG_EQUIP_ORDER——spec"纯数据零改动"判断有误，装备目录是引擎常量，已纠偏）+ Task 7（godot 镜像）；§3.6→Task 3；§4→Task 5/9（学校列一项按执行说明 1 由叙事覆盖）；§5→Task 1/6/8/10；§6→Task 11；§7 不做项均未引入。
2. **占位扫描**：无 TBD/TODO；所有代码块完整可抄。
3. **类型/命名一致**：polyaBook/nce/huanggang/flashcard/polya 五个 id 在 JSON、BAG_EQUIP_ORDER、engine.js、engine.gd、verify 计数中一致（equips 18→22、methods 10→11）；GDScript `mp` 避免与同块 `m` 重名已标注。
