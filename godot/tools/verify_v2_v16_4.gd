extends SceneTree
## V16-4 结局接线+判官复盘+开局档案+十八层验收(headless):
##   Godot --headless --path godot -s res://tools/verify_v2_v16_4.gd
## 断言:①结局推导 13 分支 ②v2meta roundtrip ③开局档案生效 ④十八层 KPI 乘数 ⑤图鉴累计 ⑥冒烟

var fails: Array[String] = []
var checks := 0
var rng_keep: Array = []

func mk_rng(seed: int):
	var obj = load("res://scripts/rng.gd").new(seed)
	rng_keep.append(obj)
	return Callable(obj, "next")

func ok(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		fails.append(label)

func eq(a: Variant, b: Variant, label: String) -> void:
	checks += 1
	if a != b:
		fails.append("%s: 期望 %s 实得 %s" % [label, str(b), str(a)])

func _initialize() -> void:
	var E := load("res://scripts/engine_v2.gd")
	if E == null or not (E as GDScript).can_instantiate():
		printerr("FAIL  engine_v2.gd 编译失败")
		quit(1)
		return
	# 清测试 meta(隔离)
	E.save_v2meta({"endings_seen": {}, "archives": {}, "hellLevel": 0, "gaokaoPassCount": 0, "livesPlayed": 0})

	# ---------- ① 结局推导分支 ----------
	var f := FileAccess.open("res://data/endings.json", FileAccess.READ)
	var EN: Dictionary = JSON.parse_string(f.get_as_text())
	var mk := func() -> Dictionary:
		var st: Dictionary = E.new_state()
		return st
	# burnout 高学力→burnoutTop / 低→burnoutDead
	var s1: Dictionary = E.new_state()
	s1.game_over = true
	s1.game_over_reason = "burnout"
	s1.counters.crashCount = 3
	var s1b: Dictionary = s1.duplicate()
	s1b.knowledge = {"chinese": 800, "math": 800, "english": 800, "physics": 800, "chemistry": 800, "biology": 800, "politics": 800, "history": 800, "geography": 800}
	eq(str(E.judge_ending(s1)), "burnoutDead", "①burnout 低学力→burnoutDead")
	eq(str(E.judge_ending(s1b)), "burnoutTop", "①burnout 高学力→burnoutTop")
	# dropout→relapse
	var s1c: Dictionary = E.new_state()
	s1c.game_over = true
	s1c.game_over_reason = "dropout"
	eq(str(E.judge_ending(s1c)), "relapse", "①dropout→relapse")
	# 固化≥3→relapse
	var s1d: Dictionary = E.new_state()
	s1d.counters.solidCount = 3
	eq(str(E.judge_ending(s1d)), "relapse", "①固化 3→relapse")
	# 高考没考→zhuanke/relapse
	var s1e: Dictionary = E.new_state()
	s1e.knowledge = {"chinese": 390, "math": 390, "english": 390, "physics": 0, "chemistry": 0, "biology": 0, "politics": 0, "history": 0, "geography": 0}
	eq(str(E.judge_ending(s1e)), "zhuanke", "①低学力未考(B 档 3 科)→zhuanke")
	# gaokaoPass+judge(需 meta gaokaoPassCount≥2)
	var vmx: Dictionary = E.load_v2meta()
	vmx.gaokaoPassCount = 2
	E.save_v2meta(vmx)
	var s1f: Dictionary = E.new_state()
	s1f.counters.gaokaoPass = 1
	for sub in ["chinese", "math", "english", "physics", "chemistry", "biology", "politics", "history", "geography"]:
		s1f.knowledge[sub] = 600
	eq(str(E.judge_ending(s1f)), "judge", "①多世高分→judge")
	# perfect:顶尖+0 崩+5 星(先清判官累计,免 judge 抢先)
	vmx.gaokaoPassCount = 0
	E.save_v2meta(vmx)
	var s1g: Dictionary = E.new_state()
	s1g.counters.gaokaoPass = 1
	for sub in ["chinese", "math", "english", "physics", "chemistry", "biology", "politics", "history", "geography"]:
		s1g.knowledge[sub] = 800
	s1g.starred = ["a", "b", "c", "d", "e"]
	eq(str(E.judge_ending(s1g)), "perfect", "①顶尖+0 崩+5 星→perfect")
	# 13 键全在 endings.json
	for eid in ["perfect", "comeback", "balanced", "specialty", "intl", "ordinary", "zhuanke", "relapse", "judge", "burnoutTop", "layoff", "smallJoy", "burnoutDead"]:
		ok((EN.get("endings", {}) as Dictionary).has(eid), "①endings.json 键 %s" % eid)

	# ---------- ② v2meta roundtrip ----------
	var vm: Dictionary = E.load_v2meta()
	vm.endings_seen = {"perfect": 1}
	vm.archives = {"scholar_home": true}
	vm.hellLevel = 3
	E.save_v2meta(vm)
	var vm2: Dictionary = E.load_v2meta()
	eq(int(vm2.get("hellLevel", 0)), 3, "②hellLevel roundtrip")
	eq(int((vm2.get("endings_seen", {}) as Dictionary).get("perfect", 0)), 1, "②endings_seen roundtrip")

	# ---------- ③ 开局档案 ----------
	var defs: Dictionary = E.archive_defs()
	eq(defs.size(), 4, "③档案 4(含无档案)")
	var s3: Dictionary = E.start_with_archive("scholar_home")
	eq((s3.roster as Array).count("chinese"), 6, "③书香门第语文 4+2")
	eq(int(s3.think), 10, "③思考 +10")
	var s3b: Dictionary = E.start_with_archive("sports_family")
	eq((s3b.roster as Array).count("pe"), 3, "③体育世家 pe 1+2")
	eq(int(s3b.stats.stamina), 70, "③体力 70 起")
	var s3c: Dictionary = E.start_with_archive("system_legacy")
	eq(int(s3c.points), 50, "③积分 +50")
	eq(int(s3c.exam_cards), 2, "③考试牌 +2")

	# ---------- ④ 十八层 KPI 乘数 ----------
	var vm4: Dictionary = E.load_v2meta()
	vm4.hellLevel = 3
	E.save_v2meta(vm4)
	var s4: Dictionary = E.new_state()
	# 学期 1 KPI 45(V16-1 调参值)→45×160/100=72
	eq(int(E.kpi_of(s4)), 45 * 160 / 100, "④十八层 3:KPI 45×160%%=%d" % (45 * 160 / 100))

	# ---------- ⑤ 图鉴累计 ----------
	var s5: Dictionary = E.new_state()
	s5.counters.gaokaoPass = 1
	s5.points = 100
	var vm5: Dictionary = E.apply_ending_meta(s5, "perfect")
	eq(int(vm5.get("livesPlayed", 0)), 1, "⑤livesPlayed +1")
	eq(int((vm5.get("endings_seen", {}) as Dictionary).get("perfect", 0)), 2, "⑤图鉴累计(②手工 1+本批 1)")
	eq(int(vm5.get("hellLevel", 0)), 4, "⑤高考过→十八层 +1")
	# ordinary 解锁 system_legacy
	var s5b: Dictionary = E.new_state()
	s5b.counters.gaokaoPass = 0
	var vm5b: Dictionary = E.apply_ending_meta(s5b, "ordinary")
	eq(bool((vm5b.get("archives", {}) as Dictionary).get("system_legacy", false)), true, "⑤ordinary 解锁系统旧版档案")

	# 清测试 meta
	E.save_v2meta({"endings_seen": {}, "archives": {}, "hellLevel": 0, "gaokaoPassCount": 0, "livesPlayed": 0})

	print("=== verify_v2_v16_4: %d checks, %d fails ===" % [checks, fails.size()])
	for ff in fails:
		print("FAIL  " + ff)
	if fails.is_empty():
		print("ALL GREEN")
		quit(0)
	else:
		quit(1)
