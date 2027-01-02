extends SceneTree
## V16-2 考试局全量+留级复读验收(headless):
##   Godot --headless --path godot -s res://tools/verify_v2_v16_2.gd
## 断言:①12 学期全表 ②中考/高考 3 轮+选科科 ③Boss 12 条生效 ④考试牌 8 张
## ⑤留级/复读/肄业链 ⑥选科改阵容 ⑦快照学期轮换 ⑧12 学期整局冒烟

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
	var fE := FileAccess.open("res://data_v2/exams_v2.json", FileAccess.READ)
	var EX: Dictionary = JSON.parse_string(fE.get_as_text())
	var fM := FileAccess.open("res://data_v2/meta_v2.json", FileAccess.READ)
	var M: Dictionary = JSON.parse_string(fM.get_as_text())

	# ---------- ① 12 学期全表 ----------
	var sems: Dictionary = M.get("semesters", {})
	var n := 0
	var kpis: Array = []
	var weeks_sum := 0
	for sid in M.get("slice_semesters", []):
		var sd: Dictionary = sems.get(str(sid), {})
		n += 1
		ok(int(sd.get("weeks", 0)) >= 5, "①%s 周数≥5" % str(sid))
		ok(int(sd.get("kpi", 0)) > 0, "①%s KPI 有值" % str(sid))
		kpis.append(int(sd.get("kpi", 0)))
		weeks_sum += int(sd.get("weeks", 0))
	eq(n, 12, "①学期数=12")
	eq(weeks_sum, 90, "①总周转=90(D-01)")
	# V16-4:前段沿用 V16-1 校准 45,末段爬坡 210(§2.7 sim 校准可改表,登记)
	eq(int(kpis[0]), 45, "①KPI 首=45(V16-1 校准)")
	eq(int(kpis[11]), 210, "①KPI 末=210")
	ok(int(kpis[11]) > int(kpis[0]), "①KPI 爬坡")
	# 月考 8 场(第 2..9 学期)
	var month_n := 0
	for sid in M.get("slice_semesters", []):
		var m: Dictionary = (sems.get(str(sid), {}) as Dictionary).get("exam", {}).get("month", {}) if (sems.get(str(sid), {}) as Dictionary).get("exam", {}).get("month") is Dictionary else {}
		if not (m as Dictionary).is_empty():
			month_n += 1
	eq(month_n, 8, "①月考 8 场")
	# 中考/高考挂载
	ok(((sems.get("junior_y3s2", {}) as Dictionary).get("exam", {}) as Dictionary).has("zhongkao"), "①初三下挂中考")
	ok(((sems.get("senior_y3s2", {}) as Dictionary).get("exam", {}) as Dictionary).has("gaokao"), "①高三下挂高考")
	ok(not (((sems.get("junior_y3s2", {}) as Dictionary).get("exam", {}) as Dictionary).has("final")), "①初三下无期末(中考取代)")
	ok(not (((sems.get("senior_y3s2", {}) as Dictionary).get("exam", {}) as Dictionary).has("final")), "①高三下无期末(高考取代)")

	# ---------- ② 中考/高考 3 轮+高考选科科 ----------
	eq(int((EX.get("exams", {}) as Dictionary).get("zhongkao", {}).get("rounds", 0)), 3, "②中考 3 轮")
	eq(int((EX.get("exams", {}) as Dictionary).get("gaokao", {}).get("rounds", 0)), 3, "②高考 3 轮")
	var s2: Dictionary = E.new_state()
	s2.semester_idx = 11
	s2.week = int((sems.get("senior_y3s2", {}) as Dictionary).get("weeks", 10))
	s2.trackSubjects = ["physics", "biology", "geography"]
	s2.pending_exam = "gaokao"
	var exam2: Dictionary = E.start_exam(s2, mk_rng(1))
	eq(int(exam2.get("rounds", 0)), 3, "②高考 3 轮实例")
	var subs: Array = exam2.get("subjects", [])
	for need in ["chinese", "math", "english", "physics", "biology", "geography"]:
		ok(subs.has(need), "②高考科目含 %s" % need)
	eq(subs.size(), 6, "②高考 6 科(语数英+选科 3)")

	# ---------- ③ Boss 12 条 ----------
	var rules: Dictionary = EX.get("bossRules", {})
	eq(rules.size(), 12, "③Boss 12 条")
	var pool_count := {"month": 0, "final": 0, "zhongkao": 0, "gaokao": 0}
	for bid in rules.keys():
		for p in (rules[bid] as Dictionary).get("pool", []):
			pool_count[str(p)] = int(pool_count.get(str(p), 0)) + 1
	ok(int(pool_count.zhongkao) >= 2, "③中考生效 Boss≥2")
	ok(int(pool_count.gaokao) >= 3, "③高考专属+通用 Boss≥3")
	# staminaDrain:轮开始体力−5
	var s3: Dictionary = E.new_state()
	s3.semester_idx = 5
	s3.week = 6
	s3.pending_exam = "zhongkao"
	var ex3: Dictionary = E.start_exam(s3, mk_rng(2))
	ex3.boss = rules.get("stamina_drain", {})
	ex3.bossId = "stamina_drain"
	ex3.finished = false
	ex3.round = 0
	s3.stats.stamina = 50
	# 触发下一轮:exam_spin 完一轮→_start_exam_round
	s3.board[0] = "math"
	var rr3: Dictionary = E.exam_spin(s3, mk_rng(3))
	eq(int(s3.stats.stamina), 45, "③体力战:轮开始 −5")
	# gkMarathon:轮开始压力+5(直接打 _start_exam_round)
	var s3b: Dictionary = E.new_state()
	s3b.semester_idx = 11
	s3b.week = 10
	s3b.pending_exam = "gaokao"
	s3b.trackSubjects = ["physics", "chemistry", "biology"]
	E.start_exam(s3b, mk_rng(4))
	var ex3b: Dictionary = s3b.get("exam", {})
	ex3b.boss = rules.get("gk_marathon", {})
	ex3b.bossId = "gk_marathon"
	ex3b.finished = false
	var st0 := int(s3b.stats.stress)
	E._start_exam_round(s3b, mk_rng(5))
	eq(int(s3b.stats.stress), int(clamp(st0 + 5, 0, 100)), "③高考马拉松:轮开始压力 +5")
	# memoryOff:晨读不触发
	var s3c: Dictionary = E.new_state()
	s3c.semester_idx = 0
	s3c.week = 5
	s3c.pending_exam = "final"
	var ex3c: Dictionary = E.start_exam(s3c, mk_rng(6))
	ex3c.boss = rules.get("memory_test", {})
	ex3c.bossId = "memory_test"
	ex3c.subjects = ["chinese"]
	ex3c.targets = {"chinese": 1}
	ex3c.examAcc = {"chinese": 0}
	s3c.board = []
	for i in 25:
		s3c.board.append("")
	s3c.board[0] = "chinese"
	s3c.board[1] = "morning"
	var r3c: Dictionary = E.exam_spin(s3c, mk_rng(7))
	eq(int(r3c.expBySub.get("chinese", 0)), 3, "③记忆测试:晨读不触发(语文裸 3)")

	# ---------- ④ 考试牌 8 张 ----------
	eq((EX.get("cards", {}) as Dictionary).size(), 8, "④考试牌 8 张")
	for cid in ["review", "check", "sprintC", "deepBreath", "guess", "skipCard", "parentWater", "reviewDeep"]:
		ok((EX.get("cards", {}) as Dictionary).has(cid), "④牌 %s" % cid)
	# 即时型不占格:深呼吸
	var s4: Dictionary = E.new_state()
	s4.semester_idx = 0
	s4.week = 5
	s4.pending_exam = "final"
	var ex4: Dictionary = E.start_exam(s4, mk_rng(8))
	var hand4: Array = ex4.get("hand", [])
	if not hand4.has("deepBreath"):
		hand4.append("deepBreath")
		ex4.hand = hand4
	s4.board[3] = ""
	var st4 := int(s4.stats.stress)
	ok(E.exam_place_card(s4, "deepBreath", 3), "④深呼吸可放")
	eq(int(s4.stats.stress), int(clamp(st0 - 15 if false else st4 - 15, 0, 100)), "④深呼吸压力 −15")
	eq(str(s4.board[3]), "", "④即时牌不占格")
	# 跳过:清格+体力
	var s4b: Dictionary = E.new_state()
	s4b.semester_idx = 0
	s4b.week = 5
	s4b.pending_exam = "final"
	var ex4b: Dictionary = E.start_exam(s4b, mk_rng(9))
	ex4b.hand = ["skipCard"]
	ex4b.placed = {}
	s4b.board[5] = "chinese"
	s4b.stats.stamina = 40
	ok(E.exam_place_card(s4b, "skipCard", 5), "④跳过可放")
	eq(str(s4b.board[5]), "", "④跳过清格")
	eq(int(s4b.stats.stamina), 43, "④跳过返还体力 +3")

	# ---------- ⑤ 留级/复读/肄业链 ----------
	# 期末不过→留级学期
	var s5: Dictionary = E.new_state()
	s5.semester_idx = 2
	s5.week = 6
	s5.exam = {"type": "final", "passed": false}
	var r5: Dictionary = E.exam_next(s5)
	eq(str(r5.get("action", "")), "retake", "⑤期末不过→留级")
	eq(int(s5.semester_idx), 2, "⑤留级同学期")
	# 中考不过→复读初三;再败→肄业
	var s5b: Dictionary = E.new_state()
	s5b.semester_idx = 5
	s5b.week = 6
	s5b.exam = {"type": "zhongkao", "passed": false}
	var r5b: Dictionary = E.exam_next(s5b)
	eq(str(r5b.get("action", "")), "retake_year", "⑤中考不过→复读学年")
	eq(int(s5b.semester_idx), 4, "⑤复读回初三上")
	var s5c: Dictionary = E.new_state()
	s5c.semester_idx = 5
	s5c.counters.zhongkaoRetakes = 1
	s5c.exam = {"type": "zhongkao", "passed": false}
	var r5c: Dictionary = E.exam_next(s5c)
	eq(str(r5c.get("action", "")), "dropout", "⑤复读再败→肄业线")
	eq(str(s5c.get("game_over_reason", "")), "dropout", "⑤game_over=dropout")
	# 高考同理
	var s5d: Dictionary = E.new_state()
	s5d.semester_idx = 11
	s5d.counters.gaokaoRetakes = 1
	s5d.exam = {"type": "gaokao", "passed": false}
	var r5d: Dictionary = E.exam_next(s5d)
	eq(str(r5d.get("action", "")), "dropout", "⑤高考复读再败→肄业")

	# ---------- ⑥ 选科改阵容 ----------
	var s6: Dictionary = E.new_state()
	s6.roster = ["chinese", "math", "english", "physics", "chemistry", "politics", "history", "geography"]
	var r6: Dictionary = E.resolve_track_choose(s6, "science")
	eq(bool(r6.get("ok", false)), true, "⑥选科成功")
	ok(not (s6.roster as Array).has("politics"), "⑥未选科出阵(政治)")
	ok(not (s6.roster as Array).has("history"), "⑥未选科出阵(历史)")
	eq(JSON.stringify(s6.get("trackSubjects", [])), JSON.stringify(["physics", "chemistry", "biology"]), "⑥trackSubjects 记录")
	eq(bool(s6.get("pendingTrackChoose", true)), false, "⑥挂起清除")

	# ---------- ⑦ 快照学期轮换 ----------
	var s7: Dictionary = E.new_state()
	s7.week_log = [
		{"week": 1, "totalExp": 10, "inExam": false, "expBySub": {"math": 10}, "rawBySub": {"math": 10}},
		{"week": 2, "totalExp": 20, "inExam": false, "expBySub": {"math": 20}, "rawBySub": {"math": 20}},
	]
	E.snapshot_exam_targets(s7)
	eq(int((s7.get("examTargetBase", {}) as Dictionary).get("math", 0)), 15, "⑦快照=裸均产 15")
	# rawBySub 优先:expBySub 高(方法加成)不影响
	s7.week_log = [
		{"week": 1, "totalExp": 100, "inExam": false, "expBySub": {"math": 100}, "rawBySub": {"math": 20}},
	]
	E.snapshot_exam_targets(s7)
	eq(int((s7.get("examTargetBase", {}) as Dictionary).get("math", 0)), 20, "⑦裸口径:方法加成不入快照")

	# ---------- ⑧ 12 学期整局冒烟 ----------
	for seed_v in [7, 8]:
		var sm: Dictionary = E.play_slice(E.new_state(), mk_rng(seed_v), Callable(), 1200)
		var sms: Dictionary = sm.get("state", {})
		var cnt: Dictionary = sms.get("counters", {})
		var wk := int(cnt.get("weeksPlayed", 0))
		# 12 学期链可达:推进 ≥55 周(初三)或中考/高考触发过;选科链由⑥单测+sim 表核对(random 早死=真实平衡信号,登记)
		var zg := int(cnt.get("examPassMonth", 0)) + int(cnt.get("examFailMonth", 0)) + int(cnt.get("examPassFinal", 0)) + int(cnt.get("examFailFinal", 0))
		ok(wk >= 55 and zg >= 8, "⑧seed %d 考试链可达(weeks=%d 场次=%d)" % [seed_v, wk, zg])
		print("seed %d: weeks=%d retakes=%d zkRetakes=%d gkRetakes=%d reason=%s pts=%d" % [seed_v, wk, int(cnt.get("retakes", 0)), int(cnt.get("zhongkaoRetakes", 0)), int(cnt.get("gaokaoRetakes", 0)), str(sms.get("game_over_reason", "")), int(sms.get("points", 0))])

	print("=== verify_v2_v16_2: %d checks, %d fails ===" % [checks, fails.size()])
	for ff in fails:
		print("FAIL  " + ff)
	if fails.is_empty():
		print("ALL GREEN")
		quit(0)
	else:
		quit(1)
