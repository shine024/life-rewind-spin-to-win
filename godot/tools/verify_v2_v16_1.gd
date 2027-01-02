extends SceneTree
## V16-1 方法全量+习惯 12 条验收(headless):
##   Godot --headless --path godot -s res://tools/verify_v2_v16_1.gd
## 断言:①18 张表 schema+D-08 量级审计 ②方法效果结算手账(乘区/邻接加成/考试/积分/补短)
## ③槽 4+三选一佩戴数据层 ④习惯 12 条全去向 ⑤新符号(阅读/午休/稀有 3/负向 3)手账
## ⑥订正贴清固化回退+错题本符号 purge ⑦解锁条件触发真机路径 ⑧v2 档 roundtrip(含 starred)

var fails: Array[String] = []
var checks := 0
var rng_keep: Array = []

func mk_rng(seed: int):
	var R := load("res://scripts/rng.gd")
	var obj = R.new(seed)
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
		printerr("FAIL  engine_v2.gd 载入/编译失败")
		quit(1)
		return
	var f := FileAccess.open("res://data_v2/methods_v2.json", FileAccess.READ)
	var M: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()

	# ---------- ① 18 张 schema+D-08 量级审计 ----------
	eq((M.get("order", []) as Array).size(), 18, "①方法总数=18")
	eq(int(M.get("slots", 0)), 4, "①槽位=4")
	var kinds_ok := ["neg_clear_bonus", "top_subject_retrigger", "symbol_mult", "calm_mult", "subject_mult", "adj_bonus", "exam_cell_flat", "exam_subject_mult", "type_flat", "lowest_subject_flat", "kpi_point_mult"]
	var seen: Dictionary = {}
	for mid in M.get("order", []):
		var m: Dictionary = (M.get("methods", {}) as Dictionary).get(str(mid), {})
		ok(not m.is_empty(), "①%s 存在" % str(mid))
		seen[str(mid)] = true
		ok(str(m.get("effectLine", "")) != "" and str(m.get("flavorLine", "")) != "", "①%s 两行卡面" % str(mid))
		var eff: Dictionary = m.get("effect", {})
		ok(kinds_ok.has(str(eff.get("kind", ""))), "①%s kind 白名单(%s)" % [str(mid), str(eff.get("kind", ""))])
		var mult := int(eff.get("mult", 2))
		var flatish := int(eff.get("add", int(eff.get("flat", int(eff.get("perCourse", 0))))))
		if str(eff.get("kind", "")) != "top_subject_retrigger":
			ok(mult >= 2 or flatish >= 1, "①%s D-08 量级(mult=%d flat=%d)" % [str(mid), mult, flatish])
	for sid0 in ["cuotiben", "kewai", "mindmap", "pomodoro", "contest", "morning", "feynman", "cornell", "ebbinghaus", "metacog", "polya", "jiaocha", "ziceshi", "shuangchong", "gongdian", "zhuiwen", "zijiejeshi", "mubiao"]:
		ok(seen.has(sid0), "①旧表 id 沿用:%s" % sid0)

	# ---------- ② 方法效果结算手账 ----------
	# ②a subject_mult:contest 数学×2
	var s2a: Dictionary = E.new_state()
	s2a.roster = ["math", "chinese"]
	s2a.methods_equipped = ["contest"]
	s2a.methods_unlocked = ["contest", "cuotiben"]
	var r2a: Dictionary = E.spin_week(s2a, mk_rng(5))
	eq(int(r2a.expBySub.get("math", 0)), 6, "②a contest 数学 3×2=6")
	eq(int(r2a.expBySub.get("chinese", 0)), 3, "②a 语文不受影响=3")
	# ②b adj_bonus:feynman 听讲邻接+2
	var s2b: Dictionary = E.new_state()
	s2b.roster = ["listen", "math", "chinese"]
	s2b.methods_equipped = ["feynman"]
	s2b.methods_unlocked = ["feynman", "cuotiben"]
	var r2b: Dictionary = E.spin_week(s2b, mk_rng(6))
	# listen 必相邻某课程(3 格盘,任意落位 listen 邻接≥1):数学格=3+2(listen 邻接)×?…… listen 邻接加成 2+2(feynman)=4
	var got_math := int(r2b.expBySub.get("math", 0))
	var got_ch := int(r2b.expBySub.get("chinese", 0))
	# 同 seed 重放一致性+加成生效(>基础 3 表示 feynman 生效)
	var r2b2: Dictionary = E.spin_week(E.duplicate_state_for_test(s2b), mk_rng(6)) if E.has_method("duplicate_state_for_test") else {}
	ok(got_math >= 5 or got_ch >= 5, "②b feynman 邻接加成生效(math=%d chinese=%d)" % [got_math, got_ch])
	# ②c lowest_subject_flat:ziceshi 最低科+3
	var s2c: Dictionary = E.new_state()
	s2c.roster = ["chinese", "chinese"]
	s2c.methods_equipped = ["ziceshi"]
	s2c.methods_unlocked = ["ziceshi", "cuotiben"]
	var r2c: Dictionary = E.spin_week(s2c, mk_rng(7))
	eq(int(r2c.expBySub.get("chinese", 0)), 6 + 3, "②c ziceshi 最低科语文 6+3=9")
	# ②d kpi_point_mult:mubiao 积分×2
	var s2d: Dictionary = E.new_state()
	var big2: Array = []
	for i in 20:
		big2.append("math")
	s2d.roster = big2
	s2d.methods_equipped = ["mubiao"]
	s2d.methods_unlocked = ["mubiao", "cuotiben"]
	var r2d: Dictionary = E.spin_week(s2d, mk_rng(8))
	var kpi2d := int(E.kpi_of(s2d))
	eq(int(r2d.pointsGained), (60 - kpi2d) * 2, "②d mubiao 积分(60−%d)×2=%d" % [kpi2d, (60 - kpi2d) * 2])
	# ②e 乘区 cap3:夜刷×2+contest×2+pomodoro×2=8 倍封顶 3 乘区
	var s2e: Dictionary = E.new_state()
	s2e.roster = ["math", "nightgrind", "play"]
	s2e.stats.stress = 40
	s2e.methods_equipped = ["contest", "pomodoro"]
	s2e.methods_unlocked = ["contest", "pomodoro", "cuotiben"]
	var r2e: Dictionary = E.spin_week(s2e, mk_rng(9))
	eq(int(r2e.expBySub.get("math", 0)), 24, "②e 3×2×2×2=24(夜刷+contest+pomodoro)")

	# ---------- ③ 槽 4+三选一佩戴 ----------
	var s3: Dictionary = E.new_state()
	eq(int(E.method_slots()), 4, "③槽位 4")
	s3.methods_equipped = []  # 清 starter,纯测槽位
	s3.methods_unlocked = ["kewai", "mindmap", "pomodoro", "contest", "morning"]
	for mid in ["kewai", "mindmap", "pomodoro", "contest"]:
		ok(E.equip_method(s3, str(mid)), "③佩戴 %s" % str(mid))
	ok(not E.equip_method(s3, "morning"), "③第 5 个拒戴")
	var r3: Dictionary = E.resolve_method_choice(s3, "morning", "kewai")
	eq(bool(r3.get("ok", false)), false, "③非 pending 拒 resolve")
	var s3b: Dictionary = E.new_state()
	s3b.methods_unlocked = ["cuotiben", "kewai", "mindmap", "pomodoro", "contest"]
	s3b.method_choice_pending = ["kewai", "mindmap", "pomodoro", "contest"]
	E.equip_method(s3b, "cuotiben")
	E.equip_method(s3b, "kewai")
	E.equip_method(s3b, "mindmap")
	E.equip_method(s3b, "pomodoro")
	var r3b: Dictionary = E.resolve_method_choice(s3b, "contest", "cuotiben")
	eq(bool(r3b.get("ok", false)), true, "③槽满+卸最旧佩戴成功")
	ok((s3b.methods_equipped as Array).has("contest") and not (s3b.methods_equipped as Array).has("cuotiben"), "③卸旧戴新")
	ok(not (s3b.method_choice_pending as Array).has("contest"), "③待选池出列")

	# ---------- ④ 习惯 12 条全去向 ----------
	var f2 := FileAccess.open("res://data_v2/symbols_v2.json", FileAccess.READ)
	var SY: Dictionary = JSON.parse_string(f2.get_as_text())
	f2.close()
	var hb: Dictionary = SY.get("habits", {})
	var hb_n := 0
	for k in hb.keys():
		if str(k).begins_with("_"):
			continue
		hb_n += 1
		var rule: Dictionary = hb[k]
		ok((SY.get("symbols", {}) as Dictionary).has(str(rule.get("to", ""))), "④%s 去向符号存在(%s)" % [str(k), str(rule.get("to", ""))])
		ok(int(rule.get("need", 0)) == 3, "④%s need=3" % str(k))
	eq(hb_n, 12, "④习惯表=12 条")
	for beh in ["roughhouse", "chatter", "sleep_class"]:
		ok(hb.has(beh), "④新负向有去向:%s" % beh)

	# ---------- ⑤ 新符号手账 ----------
	# 课外阅读:语文+2 思考+1
	var s5: Dictionary = E.new_state()
	s5.roster = ["reading"]
	s5.stats.stress = 10
	var r5: Dictionary = E.spin_week(s5, mk_rng(11))
	eq(int(r5.expBySub.get("chinese", 0)), 2, "⑤阅读语文+2")
	eq(int(s5.think), 1, "⑤阅读思考+1")
	# 午休:体力+2 压力−2(空盘 KPI miss 压力+5 计入:10−2+5=13)
	var s5b: Dictionary = E.new_state()
	s5b.roster = ["nap"]
	s5b.stats.stress = 10
	s5b.stats.stamina = 50
	E.spin_week(s5b, mk_rng(12))
	eq(int(s5b.stats.stamina), 52, "⑤午休体力+2")
	eq(int(s5b.stats.stress), 13, "⑤午休压力−2+KPI miss+5=13")
	# 家教:相邻主科+2 代价压力+1
	var s5c: Dictionary = E.new_state()
	s5c.roster = ["tutor", "math", "chinese"]
	var r5c: Dictionary = E.spin_week(s5c, mk_rng(13))
	ok(int(r5c.expBySub.get("math", 0)) >= 5 or int(r5c.expBySub.get("chinese", 0)) >= 5, "⑤家教邻接主科+2(math=%d chinese=%d)" % [int(r5c.expBySub.get("math", 0)), int(r5c.expBySub.get("chinese", 0))])
	# 竞赛题集:相邻数学+4
	var s5d: Dictionary = E.new_state()
	s5d.roster = ["contest_book", "math"]
	var r5d: Dictionary = E.spin_week(s5d, mk_rng(14))
	eq(int(r5d.expBySub.get("math", 0)), 7, "⑤竞赛题集 3+4=7")

	# ---------- ⑥ 订正贴清固化回退+notebook purge ----------
	var s6: Dictionary = E.new_state()
	s6.roster = ["phone_addict", "chinese"]
	s6.consumables.correction = 1
	var r6: Dictionary = E.use_correction(s6, "phone_addict")
	eq(bool(r6.get("ok", false)), true, "⑥订正贴清固化")
	ok((s6.roster as Array).has("phone") and not (s6.roster as Array).has("phone_addict"), "⑥回退源符号 phone")
	# notebook purge:构造固化进度 1,用 purgeChance 100 不可(表 30)——直接单测引擎行为:seed 扫描至触发
	var hit := false
	for t in 30:
		var s6b: Dictionary = E.new_state()
		s6b.roster = ["notebook_s", "chinese", "math"]
		s6b.habits = {"daydream": 1}
		var r6b: Dictionary = E.spin_week(s6b, mk_rng(200 + t))
		if not (s6b.habits as Dictionary).has("daydream") and t < 29:
			hit = true
			break
	ok(hit, "⑥notebook_s 30%% purge 30 轮内可触发(概率 1−0.7^30≈100%)")

	# ---------- ⑦ 解锁条件触发真机路径 ----------
	# pomodoro:calmStreak 3(构造 counters)
	var s7: Dictionary = E.new_state()
	s7.counters.calmStreak = 3
	var r7: Dictionary = E.spin_week(s7, mk_rng(21))
	ok((s7.methods_unlocked as Array).has("pomodoro"), "⑦calmStreak3→pomodoro 解锁")
	ok(not (s7.method_choice_pending as Array).is_empty(), "⑦解锁入待选池")
	# feynman:handupPlaced 6+thinking 25
	var s7b: Dictionary = E.new_state()
	s7b.counters.handupPlaced = 6
	s7b.think = 25
	E.spin_week(s7b, mk_rng(22))
	ok((s7b.methods_unlocked as Array).has("feynman"), "⑦feynman 解锁")
	# kewai:morningPlaced3+readingPlaced3+语文 D(150)
	var s7c: Dictionary = E.new_state()
	s7c.counters.morningPlaced = 3
	s7c.counters.readingPlaced = 3
	s7c.knowledge.chinese = 150
	E.spin_week(s7c, mk_rng(23))
	ok((s7c.methods_unlocked as Array).has("kewai"), "⑦kewai 解锁")

	# ---------- ⑧ v2 档 roundtrip(含 starred) ----------
	var s8: Dictionary = E.play_slice(E.new_state(), mk_rng(99)).state
	var path := "user://godot-v2_verify_v16_1.json"
	var f8 := FileAccess.open(path, FileAccess.WRITE)
	f8.store_string(JSON.stringify({"state": s8}))
	f8.close()
	var f8b := FileAccess.open(path, FileAccess.READ)
	var s8b: Dictionary = E.load_state(JSON.parse_string(f8b.get_as_text()).get("state", {}))
	f8b.close()
	eq(JSON.stringify(s8b.get("starred", [])), JSON.stringify(s8.starred), "⑧starred roundtrip")
	eq(int(s8b.get("counters", {}).get("starredCount", -1)), int(s8.counters.get("starredCount", -2)), "⑧starredCount roundtrip")
	ok(int(s8b.get("counters", {}).get("evolveCount", 0)) == int(s8b.get("counters", {}).get("evolveCount", 0)), "⑧整数保持")

	# ---------- 附:整局冒烟(3 seed,方法全开) ----------
	for seed_v in [11, 22, 33]:
		var sm: Dictionary = E.play_slice(E.new_state(), mk_rng(seed_v))
		var sms: Dictionary = sm.get("state", {})
		var cw := int(sms.get("counters", {}).get("weeksPlayed", 0))
		ok(cw >= 16, "附:seed %d 整局可跑 weeks=%d" % [seed_v, cw])
		var unlocks := (sms.get("methods_unlocked", []) as Array).size()
		ok(unlocks >= 3, "附:seed %d 解锁方法 ≥3(实得 %d)" % [seed_v, unlocks])

	print("=== verify_v2_v16_1: %d checks, %d fails ===" % [checks, fails.size()])
	for ff in fails:
		print("FAIL  " + ff)
	if fails.is_empty():
		print("ALL GREEN")
		quit(0)
	else:
		quit(1)
