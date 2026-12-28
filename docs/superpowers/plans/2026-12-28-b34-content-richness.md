# B34 内容丰富度收口 — 实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 落地 spec `docs/superpowers/specs/2026-12-28-b34-content-richness-design.md` 的 4 项变更：重名结局改名、题库 27→72、perfect/layoff 触发调宽、序章每世只播一次。

**Architecture:** 双端（godot GDScript + web JS）数据同源：`godot/data/*.json` 与 `web/data/*.json` 必须逐字节一致，web 侧由 `web/tools/sync_data.js` 生成 `bundle.js`。引擎改动（compute_ending / create_run）两侧逐字对称，由 parity 脚本守护。

**Tech Stack:** Godot 4.5 headless 验收（`D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe`）、Node（sync_data / parity）、Python（一次性题库生成，不入库）。

**关键事实（执行者必读）：**
- `web/data/bundle.js` 是 `web/data/*.json` 的编译产物——**改任何 web/data/*.json 后必须跑 `node web/tools/sync_data.js`**，否则浏览器端读旧数据。
- godot 与 web 的 data json 必须内容一致（`python -c "import json; print(json.load(open('godot/data/X.json',encoding='utf-8'))==json.load(open('web/data/X.json',encoding='utf-8')))"` → True）。
- `judge` 结局**不动**（跨世 highUniRuns 累计设计）。
- 双端引擎没有共享代码，同一逻辑两处写，变量名遵循各自端风格（gd: snake_case / js: camelCase）。
- web 全流程 e2e 被 P0-1 挡（高一渲染崩，另单修），本计划 web 侧验证止于数据一致 + parity。

---

### Task 1: burnoutTop 改名「功成身病」（纯数据）

**Files:**
- Modify: `godot/data/endings.json`（`burnoutTop` 节）
- Modify: `web/data/endings.json`（同）
- Modify: `godot/scripts/engine.gd:4497`（注释）
- Modify: `web/engine.js:2956`（注释）
- Rebuild: `web/data/bundle.js`（via sync_data.js）

- [ ] **Step 1: 双端 endings.json 各改 1 处 name**

`godot/data/endings.json` 与 `web/data/endings.json` 中 `burnoutTop` 节（约 L224 web / 对应 godot 行）：

```json
"burnoutTop": {
  "id": "burnoutTop",
  "rank": 5,
  "name": "功成身病",
```

只改 `"name": "又倒在工位"` → `"name": "功成身病"`（burnoutTop 节内）。`burnoutDead` 节的「又倒在工位」**不动**。

- [ ] **Step 2: 双端引擎注释同步**

`godot/scripts/engine.gd:4497`：
```gdscript
		id = "burnoutTop" # 功成身病（顶尖+透支——压过肄业）
```
`web/engine.js:2956`：
```js
    else if (mindset === 'burnout' && (uni.id === 'u_top' || uni.id === 'u_intl')) id = 'burnoutTop'; // 功成身病（顶尖+透支——题材真正的重蹈覆辙）
```

- [ ] **Step 3: 重建 bundle + 双端一致性检查**

```bash
cd "F:/godot fair duet/create/Life Rewind Spin to Win"
node web/tools/sync_data.js
python -c "import json; print(json.load(open('godot/data/endings.json',encoding='utf-8'))==json.load(open('web/data/endings.json',encoding='utf-8')))"
```
Expected: sync 无报错；输出 `True`。

- [ ] **Step 4: 快验证——结局列表无重名**

```bash
python -I -c "
import json
e=json.load(open('godot/data/endings.json',encoding='utf-8'))['endings']
names=[v['name'] for v in e.values()]
print('dup:', [n for n in set(names) if names.count(n)>1] or 'NONE')"
```
Expected: `dup: NONE`

- [ ] **Step 5: Commit**

```bash
git add godot/data/endings.json web/data/endings.json web/data/bundle.js godot/scripts/engine.gd web/engine.js
git commit -m "fix: burnoutTop 结局改名「功成身病」，消除与 burnoutDead 重名（双端数据+引擎注释）"
```

---

### Task 2: 题库 27 → 72（9 科 × 8 题）

**Files:**
- Modify: `godot/data/questions.json`（整文件重写，72 条）
- Modify: `web/data/questions.json`（同一文件内容）
- Rebuild: `web/data/bundle.js`

**生成规则（严格）：**
- schema 每条：`{"id": str, "subject": str, "name": str, "base": float, "simple": bool, "hard": bool, "calc": bool}`
- `base` **只从该科现有 base 集合取**：chinese {17.5, 26.2}、math {17.5, 21.0, 26.2}、english {14.0, 17.5, 21.0}、physics {15.7, 21.0, 24.5}、chemistry {15.7, 19.2, 21.0}、biology {17.5, 19.2, 22.8}、politics {17.5, 21.0, 24.5}、history {15.7, 22.8}、geography {19.2, 21.0, 22.8}。新增条目在该科集合内轮转取值。
- simple/hard/calc 按该科现有比例放大。simple 与 hard 互斥（现有数据无一题同真）。
- 排序：subject 按 subjects.json 键序（chinese, math, english, physics, chemistry, biology, politics, history, geography），科内按现有条目在前、新增按 id 字典序。
- JSON 输出 `ensure_ascii=False, indent=2`，UTF-8，末尾换行。

**新增题型清单（45 个新条目，每科补到 8）：**

| 科 | 现有（保留） | 新增 id/name（base 取自该科集合，标注 s=imple h=ard c=alc） |
|---|---|---|
| chinese (4→8) | pinyin 拼音/s izhi 识字/gushi 古诗/yuedu 阅读 | `zaoju` 造句题 17.5 s · `xiuci` 修辞题 26.2 h · `wenyan` 文言文题 26.2 h · `sucai` 作文素材题 17.5 s |
| math (3→8) | jiajian 加减法/chengfa 乘法/yingyong 应用 | `fangcheng` 方程题 21.0 h c · `jihe` 几何题 26.2 h · `tongji` 统计题 17.5 s c · `hanshu` 函数题 21.0 h · `suanSHI` 算式题 17.5 s c |
| english (3→8) | zimu 字母/cihui 词汇/juxing 句型 | `tingli` 听力题 17.5 s · `yufa` 语法题 21.0 h · `wanzheng` 完形题 26.2*→取 21.0 h · `fanYi` 翻译题 17.5 s |
| physics (3→8) | liga 受力/dianlu 电路/gainianw 概念 | `guangxue` 光学题 21.0 h c · `redao` 热学题 19.2*→取 24.5 h · `dianCi` 电磁题 24.5 h c · `liXue` 力学题 21.0 h c · `nengLiang` 能量题 15.7 s |
| chemistry (3→8) | fanying 反应/huaxueShi 实验/fuhao 符号 | `jiazi` 价态题 15.7 s · `rongye` 溶液题 21.0 h c · `youji` 有机题 21.0 h · `jisuan` 计算题 21.0 h c · `gongye` 工艺题 19.2（无标） |
| biology (3→8) | yichuan 遗传/xibao 细胞/shengtai 生态 | `shenjing` 神经题 17.5 s · `hormone` 激素题 19.2（无标） · `shengWu` 生物技术题 22.8 h · `shiYan` 实验题 17.5 s · `jibing` 疾病题 19.2（无标） |
| politics (3→8) | fagTiao 法条/shishi 时政/lunzheng 论辩 | `daode` 道德题 17.5 s · `jingsji` 经济题 21.0（无标） · `zhexue` 哲学题 24.5 h · `gongZhi` 公治题 17.5 s · `anli` 案例题 21.0（无标） |
| history (2→8) | shiNian 史年/shiLiao 史料 | `chaodai` 朝代题 15.7 s · `renWu` 人物题 15.7 s · `diLi` 史地题 19.2*→取 22.8 h · `wenHua` 文化题 22.8 h · `zhanZheng` 战争题 22.8 h · `bianQian` 变迁题 15.7 s |
| geography (3→8) | ditu 读图/qihou 气候/quyu 区域 | `dixin` 地形题 21.0（无标） · `shuiWen` 水文题 22.8 h · `renWen` 人文题 19.2（无标） · `ziran` 自然题 19.2（无标） · `ziyuan` 资源题 22.8 h |

（*标处：规则冲突，一律「只从该科集合取」，表内已修正为合法值。）

**数量自检：** 4+3+3+3+3+3+3+2+3=27 现有，新增 4+5+5+5+5+5+5+6+5=45，共 72。✓

- [ ] **Step 1: 写一次性生成脚本（脚本放项目根，跑完删）**

`_gen_questions.py`（临时文件，Task 末删除）：

```python
# -*- coding: utf-8 -*-
import json, io, os
ROOT = os.path.dirname(os.path.abspath(__file__))
NEW = [
 # (subject, id, name, base, simple, hard, calc)
 ("chinese","zaoju","造句题",17.5,True,False,False),
 ("chinese","xiuci","修辞题",26.2,False,True,False),
 ("chinese","wenyan","文言文题",26.2,False,True,False),
 ("chinese","sucai","作文素材题",17.5,True,False,False),
 ("math","fangcheng","方程题",21.0,False,True,True),
 ("math","jihe","几何题",26.2,False,True,False),
 ("math","tongji","统计题",17.5,True,False,True),
 ("math","hanshu","函数题",21.0,False,True,False),
 ("math","suanSHI","算式题",17.5,True,False,True),
 ("english","tingli","听力题",17.5,True,False,False),
 ("english","yufa","语法题",21.0,False,True,False),
 ("english","wanzheng","完形题",21.0,False,True,False),
 ("english","fanYi","翻译题",17.5,True,False,False),
 ("physics","guangxue","光学题",21.0,False,True,True),
 ("physics","redao","热学题",24.5,False,True,False),
 ("physics","dianCi","电磁题",24.5,False,True,True),
 ("physics","liXue","力学题",21.0,False,True,True),
 ("physics","nengLiang","能量题",15.7,True,False,False),
 ("chemistry","jiazi","价态题",15.7,True,False,False),
 ("chemistry","rongye","溶液题",21.0,False,True,True),
 ("chemistry","youji","有机题",21.0,False,True,False),
 ("chemistry","jisuan","计算题",21.0,False,True,True),
 ("chemistry","gongye","工艺题",19.2,False,False,False),
 ("biology","shenjing","神经题",17.5,True,False,False),
 ("biology","hormone","激素题",19.2,False,False,False),
 ("biology","shengWu","生物技术题",22.8,False,True,False),
 ("biology","shiYan","实验题",17.5,True,False,False),
 ("biology","jibing","疾病题",19.2,False,False,False),
 ("politics","daode","道德题",17.5,True,False,False),
 ("politics","jingsji","经济题",21.0,False,False,False),
 ("politics","zhexue","哲学题",24.5,False,True,False),
 ("politics","gongZhi","公治题",17.5,True,False,False),
 ("politics","anli","案例题",21.0,False,False,False),
 ("history","chaodai","朝代题",15.7,True,False,False),
 ("history","renWu","人物题",15.7,True,False,False),
 ("history","diLi","史地题",22.8,False,True,False),
 ("history","wenHua","文化题",22.8,False,True,False),
 ("history","zhanZheng","战争题",22.8,False,True,False),
 ("history","bianQian","变迁题",15.7,True,False,False),
 ("geography","dixin","地形题",21.0,False,False,False),
 ("geography","shuiWen","水文题",22.8,False,True,False),
 ("geography","renWen","人文题",19.2,False,False,False),
 ("geography","ziran","自然题",19.2,False,False,False),
 ("geography","ziyuan","资源题",22.8,False,True,False),
]
q = json.load(io.open(os.path.join(ROOT,"godot/data/questions.json"),encoding="utf-8"))
SUBJ_ORDER = ["chinese","math","english","physics","chemistry","biology","politics","history","geography"]
newrows = [{"id":i,"subject":s,"name":n,"base":b,"simple":s_,"hard":h,"calc":c} for (s,i,n,b,s_,h,c) in NEW]
for r in newrows:
    assert r["id"] not in {x["id"] for x in q}, "dup id: "+r["id"]
    assert r["base"] in {x["base"] for x in q if x["subject"]==r["subject"]}, "base 非法: "+r["id"]
    assert not (r["simple"] and r["hard"]), "simple/hard 同真: "+r["id"]
q += newrows
q.sort(key=lambda x:(SUBJ_ORDER.index(x["subject"]), 0, x["id"]))  # 稳定序：现有在前难保——见 Step2 校正
txt = json.dumps(q, ensure_ascii=False, indent=2) + "\n"
for p in ("godot/data/questions.json","web/data/questions.json"):
    io.open(os.path.join(ROOT,p),"w",encoding="utf-8",newline="\n").write(txt)
print("total:", len(q))
```

注意：`list.sort` 稳定，但混合序要求「科内现有在前」需要稳定 key。改用：先按 subject 分组，组内先放原有（保序）再放新增（id 字典序）：

```python
out = []
for s in SUBJ_ORDER:
    have = [x for x in q if x["subject"]==s]
    old = [x for x in have if x not in newrows]
    new = sorted([x for x in newrows if x["subject"]==s], key=lambda r:r["id"])
    out.extend(old); out.extend(new)
```
（以此替换上面 `q.sort(...)` 与写文件之间的逻辑；`newrows` 判断用 id 集合。）

- [ ] **Step 2: 跑生成 + 双端一致 + 计数校验**

```bash
cd "F:/godot fair duet/create/Life Rewind Spin to Win"
python -I _gen_questions.py
python -c "import json; print(json.load(open('godot/data/questions.json',encoding='utf-8'))==json.load(open('web/data/questions.json',encoding='utf-8')))"
python -I -c "
import json,collections
q=json.load(open('godot/data/questions.json',encoding='utf-8'))
c=collections.Counter(x['subject'] for x in q)
print(len(q), dict(c))
assert all(v==8 for v in c.values()), 'per-subject != 8'"
```
Expected: `total: 72` → `True` → `72 {'chinese': 8, ...全 8}`

- [ ] **Step 3: 重建 bundle**

```bash
node web/tools/sync_data.js
```
Expected: 无报错退出。

- [ ] **Step 4: 引擎冒烟——题库加载与考试盘生成**

```bash
G=D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe
"$G" --headless --path godot --script res://tools/verify_full_life.gd 2>&1 | tail -20
```
Expected: 全绿（脚本内部断言通过、无 nonexistent id 报错）。

- [ ] **Step 5: 平衡回归 300×2**

```bash
"$G" --headless --path godot --script res://tools/sim_balance.gd -- 300 2>&1 | grep -A3 "policy="
```
Expected: random 线结局分布对基线 ±5%（题目纯重采样，预期不动）；留级均值、lifeScore avg 漂移 <1。

- [ ] **Step 6: 删临时脚本 + Commit**

```bash
python -c "import os; os.remove('_gen_questions.py')"
git add godot/data/questions.json web/data/questions.json web/data/bundle.js
git commit -m "feat: 题库 27→72（9 科 × 8），base 只取本科现有值集合——零平衡漂移（双端数据同步重建 bundle）"
```

---

### Task 3: perfect/layoff 触发调宽（双端引擎）

**Files:**
- Modify: `godot/scripts/engine.gd:4497-4509`（compute_ending）
- Modify: `web/engine.js:2950-2962`（computeEnding）
- Modify: `godot/data/endings.json` + `web/data/endings.json`（cond 文案）
- Rebuild: `web/data/bundle.js`

- [ ] **Step 1: godot compute_ending 改判定**

`godot/scripts/engine.gd`，将：
```gdscript
	elif mindset == "burnout" and uni.get("id") == "u_985":
		id = "layoff" # 优等生的裁员信（前置同上）
```
改为：
```gdscript
	elif mindset == "burnout" and (uni.get("id") == "u_985" or uni.get("id") == "u_zhongdian"):
		id = "layoff" # 优等生的裁员信（B34：985 或重点 + 透支——从 burnoutDead 划入）
```
将：
```gdscript
	elif (uni.get("id") == "u_top" or uni.get("id") == "u_intl") and academic >= 72.0 and habit_n >= 6.0 and stable:
		id = "perfect"
```
改为：
```gdscript
	elif (uni.get("id") == "u_top" or uni.get("id") == "u_intl") and academic >= 66.0 and habit_n >= 5.0 and float(state.stats.stress) < 60.0 and float(state.stats.mood) >= 50.0:
		id = "perfect" # B34 调宽：72/6/55/55 → 66/5/60/50
```

- [ ] **Step 2: web computeEnding 对称改**

`web/engine.js`，将：
```js
    else if (mindset === 'burnout' && uni.id === 'u_985') id = 'layoff'; // 优等生的裁员信（前置同上）
```
改为：
```js
    else if (mindset === 'burnout' && (uni.id === 'u_985' || uni.id === 'u_zhongdian')) id = 'layoff'; // 优等生的裁员信（B34：985 或重点 + 透支）
```
将：
```js
    else if ((uni.id === 'u_top' || uni.id === 'u_intl') && academic >= 72 && habitN >= 6 && stable) id = 'perfect';
```
改为：
```js
    else if ((uni.id === 'u_top' || uni.id === 'u_intl') && academic >= 66 && habitN >= 5 && state.stats.stress < 60 && state.stats.mood >= 50) id = 'perfect'; // B34 调宽
```

- [ ] **Step 3: cond 文案双端**

`godot/data/endings.json` + `web/data/endings.json`：
```json
"perfect": { ... "cond": "顶尖/国际名校 + 学力 ≥66 + 习惯 ≥5 + 心态稳", ... }
"layoff":  { ... "cond": "985/211 或重点 + 透支", ... }
```

- [ ] **Step 4: 重建 bundle + parity**

```bash
node web/tools/sync_data.js
ls godot/tools/parity_dump.gd >/dev/null && echo "parity 工具存在，Task 5 统一跑"
```

- [ ] **Step 5: 模拟验证调宽生效**

```bash
G=D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe
"$G" --headless --path godot --script res://tools/sim_balance.gd -- 300 2>&1 | grep -A3 "policy="
```
Expected: smart 线 `满分人生` ≥9（3%）；random 线 `优等生的裁员信` 出现 ≥1。（burnoutDead 被划走一部分，random 线「又倒在工位」略降、总量守恒。）

- [ ] **Step 6: Commit**

```bash
git add godot/scripts/engine.gd web/engine.js godot/data/endings.json web/data/endings.json web/data/bundle.js
git commit -m "feat: perfect/layoff 结局触发调宽（学力 72→66、习惯 6→5、心态阈值放宽；layoff 扩到重点+透支）双端对称"
```

---

### Task 4: 序章每世只播一次

**Files:**
- Modify: `godot/scripts/engine.gd:4774`（create_run phase 行）
- Modify: `web/engine.js:3586`（createRun phase 行）

- [ ] **Step 1: godot create_run**

`godot/scripts/engine.gd:4774`，将：
```gdscript
		"phase": "daily" if roundf(_num(m.get("stageResumeUnit"))) > 0.0 else "story", # V11 R11-3：复读跳过序章
```
改为：
```gdscript
		"phase": "daily" if (roundf(_num(m.get("stageResumeUnit"))) > 0.0 or stage_id != STAGE_ORDER[0]) else "story", # B34：序章每世一次（仅初一起局）；V11 R11-3 复读跳过
```

- [ ] **Step 2: web createRun**

`web/engine.js:3586`，将：
```js
      phase: (Math.round(Number(meta.stageResumeUnit) || 0) > 0) ? 'daily' : 'story', // V11 R11-3：复读跳过序章直接日常
```
改为：
```js
      phase: (Math.round(Number(meta.stageResumeUnit) || 0) > 0 || stageId !== STAGE_ORDER[0]) ? 'daily' : 'story', // B34：序章每世一次（仅初一起局）；V11 R11-3 复读跳过
```

- [ ] **Step 3: 全量验收（playtest 3 seed）**

```bash
G=D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe
"$G" --headless --path godot --script res://tools/playtest_life.gd 2>&1 | grep -E "^(PLAYTEST_SUMMARY|LIFE\|)"
```
Expected: 3 行 LIFE（3 seed 通关）+ `PLAYTEST_SUMMARY p0=false`。序章计数：脚本无直接输出，靠 Task 5 的 story 日志断言；此处先确认 0 P0。

- [ ] **Step 4: Commit**

```bash
git add godot/scripts/engine.gd web/engine.js
git commit -m "feat: 序章每世只播一次——仅初一起局进 story，后续学段切换直入日常（双端对称，P2-2 收口）"
```

---

### Task 5: 总验收（parity + 全流程）

- [ ] **Step 1: parity 40/40**

两端 dump 都打 stdout（格式 `seed|policy|stages|ending|lifeScore`），逐行 diff：

```bash
G=D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe
"$G" --headless --path godot --script res://tools/parity_dump.gd -- 20 2>&1 | grep -E "^[0-9]+\|" > _par_gd.txt
node godot/tools/parity_dump.js 20 2>/dev/null | grep -E "^[0-9]+\|" > _par_node.txt
diff _par_gd.txt _par_node.txt && echo PARITY_OK
```
Expected: `PARITY_OK`（20×2 policy=40 行，diff 空）。跑完删两个临时 txt。

- [ ] **Step 2: verify_full_life 双世流程**

```bash
"$G" --headless --path godot --script res://tools/verify_full_life.gd 2>&1 | tail -10
```
Expected: 全绿（含留级、双世）。

- [ ] **Step 3: playtest 3 seed 终验**

```bash
"$G" --headless --path godot --script res://tools/playtest_life.gd 2>&1 | grep -E "^(PLAYTEST_SUMMARY|LIFE\|)"
```
Expected: 3 seed 通关，`p0=false`；对比 Task 3 前的基线结局分布记录在本计划末尾。

- [ ] **Step 4: 双端数据终检**

```bash
python -c "
import json
for f in ['endings','questions']:
    print(f, json.load(open('godot/data/%s.json'%f,encoding='utf-8'))==json.load(open('web/data/%s.json'%f,encoding='utf-8')))"
```
Expected: 两行 True。

- [ ] **Step 5: 更新 spec 勾选 + Commit**

```bash
git add -A
git commit -m "chore: B34 总验收通过（parity 40/40 + playtest 3 seed + verify_full_life），收口"
```
（若验收有失败项：**不要**强 commit，回到对应 Task 修复后重跑。）

---

## 基线记录（Task 3 Step 5 对照用）

smart 300：普通本科 43 / 国际视野 144 / 均衡一生 101 / 逆风翻盘 12；留级 0.04，lifeScore 77.2
random 300：普通本科 153 / 小确幸 74 / 逆风翻盘 19 / 专科报道 17 / 特长生路 21 / 又倒在工位 8 / 国际视野 2 / 肄业人生 3 / 均衡一生 3；留级 0.13，lifeScore 55.4

（Task 3 落地后预期：smart +满分人生 ≥9；random +优等生的裁员信 ≥1、又倒在工位 8→略降。）
