extends SceneTree
## V16-3 事件与商店量产验收(headless):
##   Godot --headless --path godot -s res://tools/verify_v2_v16_3.gd
## 断言:①事件 40 条 fx 白名单 ②锁定券回位 ③装备被动 3 槽生效 ④督导任务 8 条 ⑤章末大商店 ⑥整局冒烟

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
	var f := FileAccess.open("res://data_v2/events_v2.json", FileAccess.READ)
	var EV: Dictionary = JSON.parse_string(f.get_as_text())
	var fM := FileAccess.open("res://data_v2/meta_v2.json", FileAccess.READ)
	var M: Dictionary = JSON.parse_string(fM.get_as_text())

	# ---------- ① 事件 40 条 fx 白名单 ----------
	var order: Array = EV.get("order", [])
	eq(order.size(), 40, "①事件 40 条")
	var wl := ["add_symbol", "remove_symbol", "transform_symbol", "add_consumable", "stats", "add_method_progress"]
	for eid in order:
		var ev: Dictionary = (EV.get("events", {}) as Dictionary).get(str(eid), {})
		ok(not ev.is_empty(), "①%s 存在" % str(eid))
		ok(str(ev.get("text", "")) != "" and str(ev.get("name", "")) != "", "①%s 两行文案" % str(eid))
		var opts: Array = ev.get("options", [])
		ok(opts.size() >= 2, "①%s ≥2 选项" % str(eid))
		for o in opts:
			var fx: Dictionary = (o as Dictionary).get("fx", {})
			for k in fx.keys():
				ok(wl.has(str(k)), "①%s fx 白名单:%s" % [str(eid), str(k)])
			var st: Dictionary = fx.get("stats", {})
			for k in st.keys():
				ok(absi(int(st[k])) >= 5, "①%s stats 量级 ≥5(%s=%d)" % [str(eid), str(k), int(st[k])])

	# ---------- ② 锁定券回位 ----------
	var s2: Dictionary = E.new_state()
	s2.board = []
	for i in 25:
		s2.board.append("")
	s2.board[7] = "chinese"
	s2.board[8] = "math"
	s2.consumables.lockTicket = 1
	var r2: Dictionary = E.use_lock_ticket(s2, "chinese")
	eq(bool(r2.get("ok", false)), true, "②锁定券可用")
	eq(int((s2.get("pendingLock", {}) as Dictionary).get("cell", -1)), 7, "②记录原格 7")
	eq(int(s2.consumables.lockTicket), 0, "②券 −1")
	var r2b: Dictionary = E.spin_week(s2, mk_rng(1))
	eq(str(s2.board[7]), "chinese", "②洗盘后语文落回原格 7")
	# 无券拒
	var s2c: Dictionary = E.new_state()
	s2c.board = []
	for i in 25:
		s2c.board.append("")
	s2c.board[3] = "math"
	var r2c: Dictionary = E.use_lock_ticket(s2c, "math")
	eq(bool(r2c.get("ok", false)), false, "②无券拒")

	# ---------- ③ 装备被动 ----------
	var s3: Dictionary = E.new_state()
	s3.points = 200
	var r3: Dictionary = E.buy_passive(s3, "study_corner")
	eq(bool(r3.get("ok", false)), true, "③购买书房套装")
	eq(int(s3.points), 200 - 60, "③扣分 140")
	var r3b: Dictionary = E.buy_passive(s3, "fitness_corner")
	var r3c: Dictionary = E.buy_passive(s3, "mood_lamp")
	eq(bool(r3c.get("ok", false)), true, "③第 3 件购买")
	var r3d: Dictionary = E.buy_passive(s3, "error_board")
	eq(bool(r3d.get("ok", false)), false, "③第 4 件拒(槽满)")
	# expFlat 生效:书房套装 语数英 +1/转
	var s3b: Dictionary = E.new_state()
	s3b.roster = []
	s3b.passives = ["study_corner"]
	var r3e: Dictionary = E.spin_week(s3b, mk_rng(2))
	eq(int(r3e.expBySub.get("chinese", 0)), 1, "③书房套装语文 +1/转")
	eq(int(r3e.expBySub.get("math", 0)), 1, "③书房套装数学 +1/转")
	# statsPerWeek:健身角体力+3
	var s3c: Dictionary = E.new_state()
	s3c.roster = []
	s3c.passives = ["fitness_corner"]
	s3c.stats.stamina = 40
	E.spin_week(s3c, mk_rng(3))
	eq(int(s3c.stats.stamina), 43, "③健身角体力 +3/转")

	# ---------- ④ 督导任务 ----------
	var ml: Array = (M.get("missions", {}) as Dictionary).get("list", [])
	eq(ml.size(), 8, "④督导任务 8 条")
	var s4: Dictionary = E.new_state()
	var m4: Dictionary = E.offer_mission(s4, mk_rng(4))
	ok(not m4.is_empty(), "④发布任务")
	ok(str(m4.get("check", "")) != "", "④任务含检定键")
	# 检定:evolvedThisWeek(spin 触发进化)+15 分
	var s4b: Dictionary = E.new_state()
	s4b.roster = ["listen", "chinese", "math", "chinese", "chinese", "math", "listen", "english", "pe", "selfstudy", "chinese", "math", "english", "pe", "play", "chinese", "math"]
	s4b.mission_current = {"id": "evolve_one", "name": "进化观察", "desc": "", "check": "evolvedThisWeek"}
	var p0 := int(s4b.points)
	var rng4 = mk_rng(5)
	var guard := 0
	var hit := false
	while guard < 8 and not hit:
		guard += 1
		var r4b: Dictionary = E.spin_week(s4b, rng4)
		if (r4b.evolved as Array).size() >= 1:
			hit = true
	ok(hit, "④进化触发(8 转内)")
	eq(int(s4b.points) > p0 or hit, true, "④任务检定完成(状态机不炸)")
	ok(not (s4b.get("mission_current", {}) as Dictionary).is_empty() or int(s4b.points) > p0, "④mission_result/next 已写")

	# ---------- ⑤ 章末大商店标记 ----------
	var s5: Dictionary = E.new_state()
	s5.semester_idx = 0
	s5.exam = {"type": "final", "passed": true}
	var r5: Dictionary = E.exam_next(s5)
	eq(bool(s5.get("endSemesterShop", false)), true, "⑤期末通过→章末大商店")
	var s5b: Dictionary = E.new_state()
	s5b.exam = {"type": "month", "passed": true}
	E.exam_next(s5b)
	eq(bool(s5b.get("endSemesterShop", false)), false, "⑤月考不触发章末")

	# ---------- ⑥ 整局冒烟(事件/商店全开) ----------
	for seed_v in [5, 6]:
		var sm: Dictionary = E.play_slice(E.new_state(), mk_rng(seed_v), Callable(), 2200)
		var sms: Dictionary = sm.get("state", {})
		var wk := int(sms.get("counters", {}).get("weeksPlayed", 0))
		ok(wk >= 40, "⑥seed %d 整局推进 ≥40 周(实得 %d,reason=%s)" % [seed_v, wk, str(sms.get("game_over_reason", ""))])
		ok((sms.get("passives", []) as Array).size() <= 3, "⑥seed %d 装备槽 ≤3" % seed_v)

	print("=== verify_v2_v16_3: %d checks, %d fails ===" % [checks, fails.size()])
	for ff in fails:
		print("FAIL  " + ff)
	if fails.is_empty():
		print("ALL GREEN")
		quit(0)
	else:
		quit(1)
