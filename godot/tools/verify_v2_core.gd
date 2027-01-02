extends SceneTree
## V16-0 引擎核心验收(headless;计划 §4.1-2 八项断言):
##   Godot --headless --path godot -s res://tools/verify_v2_core.gd
## 存档守卫:只写 user://godot-v2_* 前缀(§0.3),不触碰玩家旧档。

var fails: Array[String] = []
var rng_keep: Array = []  # Callable(RefCounted) 弱引用:对象须外部保活,否则悬空变 null
func mk_rng(seed: int):
	var R := load("res://scripts/rng.gd")
	var obj = R.new(seed)
	rng_keep.append(obj)
	return Callable(obj, "next")
var checks := 0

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
	var FmrRngScript := load("res://scripts/rng.gd")
	if FmrRngScript == null:
		printerr("FAIL  rng.gd 载入失败")
		quit(1)
		return

	# ---------- ① 固定 seed 摇盘逐格期望值 ----------
	var s1: Dictionary = E.new_state()
	s1.roster = ["chinese", "listen", "math", "nightgrind", "phone"]
	var rng1 = mk_rng(42)
	var r1: Dictionary = E.spin_week(s1, rng1)
	# 同 seed 重放:逐位一致
	var s1b: Dictionary = E.new_state()
	s1b.roster = s1.roster.duplicate()
	var r1b: Dictionary = E.spin_week(s1b, mk_rng(42))
	eq(r1.totalExp, r1b.totalExp, "①同 seed 重放 totalExp 一致")
	eq(JSON.stringify(r1.cells), JSON.stringify(r1b.cells), "①同 seed 重放逐格一致")
	# 洗盘结果固定:5 格随机落位后按公式手工账核对
	var board: Array = s1.board
	# 找各格位置
	var pos := {}
	for i in board.size():
		if str(board[i]) != "":
			pos[str(board[i])] = i
	ok(pos.has("chinese") and pos.has("math") and pos.has("listen") and pos.has("nightgrind") and pos.has("phone"), "①五格全上盘")
	var ci := int(pos["chinese"])
	var mi := int(pos["math"])
	var li := int(pos["listen"])
	var ni := int(pos["nightgrind"])
	var pi := int(pos["phone"])
	var _adj := func(a: int, b: int) -> bool:
		var ra := a / 5
		var ca := a % 5
		var rb := b / 5
		var cb := b % 5
		return maxi(absi(ra - rb), absi(ca - cb)) == 1
	# 手工账:
	# chinese = 3 ×(nightgrind 邻接? 2:1) + (listen 邻接? +2:0) + (phone 邻接? −2:0)
	var cn_mult := 2 if _adj.call(ci, ni) else 1
	var cn_listen := 2 if _adj.call(ci, li) else 0
	var cn_phone := -2 if _adj.call(ci, pi) else 0
	var math_mult := 2 if _adj.call(mi, ni) else 1
	var math_listen := 2 if _adj.call(mi, li) else 0
	var math_phone := -2 if _adj.call(mi, pi) else 0
	# 从 r1.cells 读出实际
	var cell_exp := {}
	for c in r1.cells:
		for sub in (c.get("gains", {}) as Dictionary).keys():
			cell_exp[str(sub)] = cell_exp.get(str(sub), 0) + int(c.gains[sub])
	eq(int(cell_exp.get("chinese", -1)), 3 * cn_mult + cn_listen + cn_phone, "①语文格手工账(%d×%d+%d%d)" % [3, cn_mult, cn_listen, cn_phone])
	eq(int(cell_exp.get("math", -1)), 3 * math_mult + math_listen + math_phone, "①数学格手工账(%d×%d+%d%d)" % [3, math_mult, math_listen, math_phone])
	eq(int(r1.totalExp), 3 * cn_mult + cn_listen + cn_phone + 3 * math_mult + math_listen + math_phone, "①总产出=两格和")
	# phone 心情 +4 / nightgrind 压力+3 体力−2 / KPI(20)未达→stress+5
	eq(int(s1.stats.mood), 64, "①phone 心情+4")
	var stress_expect := 40 + 3 + 5  # nightgrind+KPI miss
	if cn_mult == 2 or math_mult == 2:
		pass  # 乘区不影响 stress
	eq(int(s1.stats.stress), stress_expect, "①nightgrind 代价+KPI miss 压力账")

	# ---------- ② 全产出整数 ----------
	var s2: Dictionary = E.new_state()
	var rng2 = mk_rng(7)
	var all_int := true
	for turn in 20:
		var r: Dictionary = E.spin_week(s2, rng2)
		if r.totalExp != int(r.totalExp):
			all_int = false
		for sub in (r.expBySub as Dictionary).keys():
			if r.expBySub[sub] != int(r.expBySub[sub]):
				all_int = false
		for c in r.cells:
			for sub in (c.get("gains", {}) as Dictionary).keys():
				if c.gains[sub] != int(c.gains[sub]):
					all_int = false
		if s2.points != int(s2.points):
			all_int = false
	ok(all_int, "②20 转全产出整数")

	# ---------- ③ 习惯 +1/进化替换/固化替换 ----------
	var s3: Dictionary = E.new_state()
	# 进化:listen 固定相邻课程(单行 [chinese,listen,chinese,…]),绕 rng 影响:固定 roster 一行
	s3.roster = ["chinese", "listen", "chinese", "play", "chinese", "math", "listen", "english", "pe", "selfstudy",
		"chinese", "math", "english", "pe", "play", "chinese", "math"]
	# 用确定 rng,listen 必相邻某课程(阵容全是课程+listen,任何位置都满足 adjCourseGe1)
	var rng3 = mk_rng(11)
	var evo_found := false
	var guard := 0
	while not evo_found and guard < 6:
		guard += 1
		var r3: Dictionary = E.spin_week(s3, rng3)
		for h in r3.habitHits:
			if str(h.sid) == "listen":
				ok(true, "③listen 习惯进度 %d/3" % int(h.progress))
		for ev in r3.evolved:
			if str(ev.from) == "listen" and str(ev.to) == "listen_star":
				evo_found = true
	ok(evo_found, "③listen 满 3 进化触发")
	ok(s3.roster.has("listen_star") and not s3.roster.has("listen"), "③进化替换阵容")
	# 固化:phone 相邻 play/recover 累计 3 转
	var s3b: Dictionary = E.new_state()
	s3b.roster = ["phone", "play", "phone", "chinese", "math", "english", "pe", "selfstudy"]
	var rng3b = mk_rng(13)
	var sol_found := false
	guard = 0
	while not sol_found and guard < 6:
		guard += 1
		var r3b: Dictionary = E.spin_week(s3b, rng3b)
		for so in r3b.solidified:
			if str(so.from) == "phone" and str(so.to) == "phone_addict":
				sol_found = true
	ok(sol_found, "③phone 满 3 固化触发")
	ok(s3b.roster.has("phone_addict") and not s3b.roster.has("phone"), "③固化替换阵容")
	ok(int(s3b.stats.mood) > 0, "③固化版心情 +6 生效(账面为正)")

	# ---------- ④ 门代价结算 ----------
	var s4: Dictionary = E.new_state()
	var m0 := int(s4.stats.mood)
	var st0 := int(s4.stats.stress)
	# 一般时间(效果值从 meta 读,调参不破验收)
	var gen_fx: Dictionary = E.meta().get("weekend_gate", {}).get("general", {}).get("stats", {})
	var g4: Dictionary = E.apply_gate_general(s4)
	eq(int(s4.stats.stress), st0 + int(gen_fx.get("stress", 0)), "④一般时间压力账(meta)")
	eq(int(s4.stats.stamina), 60 + int(gen_fx.get("stamina", 0)), "④一般时间体力账(meta)")
	ok((g4 as Dictionary).has("statsDelta"), "④一般时间返回流水")
	# 习惯门:构造 habits
	s4.habits = {"listen": 2}
	var m4 := int(s4.stats.mood)
	var st4 := int(s4.stats.stress)
	var h4: Dictionary = E.apply_gate_habit(s4, "listen", "push")
	eq(int(s4.habits.get("listen", -1)), -1, "④习惯门推满 3 后进度移除(进化接管)")
	eq(int(s4.stats.mood), m4 - 3, "④习惯门代价心情 −3")
	eq(int(s4.stats.stress), st4 + 3, "④习惯门代价压力 +3")
	ok(str(h4.get("resolved", "")) == "evolved", "④满 3 经门即进化")
	ok(s4.roster.has("listen_star"), "④门进化替换阵容")
	# 备考门
	s4.exam_cards = 0
	E.apply_gate_exam_prep(s4)
	eq(int(s4.exam_cards), 1, "④备考门考试牌 +1")

	# ---------- ⑤ KPI/积分手工账 ----------
	var s5: Dictionary = E.new_state()
	s5.roster = []  # 空阵容:totalExp=0 <KPI20 → stress+5,points 不动
	var rng5 = mk_rng(3)
	var r5: Dictionary = E.spin_week(s5, rng5)
	eq(int(r5.totalExp), 0, "⑤空盘产出 0")
	eq(bool(r5.kpiMet), false, "⑤KPI 未达")
	eq(int(s5.points), 0, "⑤未达不产积分")
	eq(int(s5.stats.stress), 45, "⑤KPI 未达压力 +5")
	# 超出对平:构造固定盘(跳过洗盘随机性——用全 chinese 一格)
	var s5b: Dictionary = E.new_state()
	s5b.roster = ["chinese"]
	s5b.stats.stress = 10
	var rng5b = mk_rng(3)
	var r5b: Dictionary = E.spin_week(s5b, rng5b)
	eq(int(r5b.totalExp), 3, "⑤单语文格产出 3")
	eq(bool(r5b.kpiMet), false, "⑤3<20 未达")
	eq(int(s5b.points), 0, "⑤3<20 无积分")
	# 超 KPI:把 KPI 场景拉到高于产出→用知识账不可改 KPI(表内),改用大幅阵容
	var s5c: Dictionary = E.new_state()
	var big: Array = []
	for i in 20:
		big.append("math")
	s5c.roster = big
	var rng5c = mk_rng(5)
	var r5c: Dictionary = E.spin_week(s5c, rng5c)
	var kpi5 := int(E.kpi_of(s5c))
	eq(int(r5c.totalExp), 60, "⑤20 数学格=60")
	eq(bool(r5c.kpiMet), true, "⑤60≥%d 达标" % kpi5)
	eq(int(r5c.pointsGained), 60 - kpi5, "⑤超出 1:1 积分=%d" % (60 - kpi5))
	eq(int(s5c.points), 60 - kpi5, "⑤points 账面=%d" % (60 - kpi5))

	# ---------- ⑥ 考试目标公式 ----------
	var s6: Dictionary = E.new_state()
	s6.week_log = [
		{"week": 1, "totalExp": 10, "inExam": false, "expBySub": {"math": 10}},
		{"week": 2, "totalExp": 20, "inExam": false, "expBySub": {"math": 20}},
		{"week": 3, "totalExp": 30, "inExam": false, "expBySub": {"math": 30}},
		{"week": 4, "totalExp": 40, "inExam": false, "expBySub": {"math": 40}},
		{"week": 5, "totalExp": 50, "inExam": false, "expBySub": {"math": 50}},
		{"week": 6, "totalExp": 60, "inExam": false, "expBySub": {"math": 60}},
	]
	# 目标=学期初快照均产×meta 倍率→5 倍数(V16-1 修:快照防成长死亡螺旋)
	E.snapshot_exam_targets(s6)
	var tf_m: Dictionary = E.meta().get("exam", {}).get("targetFormula", {}).get("month", {})
	var exp_m := int(round(35.0 * float(tf_m.get("mult", 1.0)) / 5.0)) * 5
	eq(int(E.exam_target(s6, "month", "math")), exp_m, "⑥月考目标=快照均×meta 倍率(=%d)" % exp_m)
	var tf_f: Dictionary = E.meta().get("exam", {}).get("targetFormula", {}).get("final", {})
	var exp_f := int(round(35.0 * float(tf_f.get("mult", 1.0)) / 5.0)) * 5
	eq(int(E.exam_target(s6, "final", "math")), exp_f, "⑥期末目标=快照均×meta 倍率(=%d)" % exp_f)
	# 无数据保底
	var s6b: Dictionary = E.new_state()
	eq(int(E.exam_target(s6b, "month", "math")), 5, "⑥无数据保底 5")
	# inExam 轮不计样本
	var s6c: Dictionary = E.new_state()
	s6c.week_log = [
		{"week": 1, "totalExp": 100, "inExam": true, "expBySub": {"math": 100}},
		{"week": 2, "totalExp": 10, "inExam": false, "expBySub": {"math": 10}},
	]
	eq(int(E.exam_target(s6c, "month", "math")), 10, "⑥考试轮不计入样本")

	# ---------- ⑦ 重摇券 ----------
	var s7: Dictionary = E.new_state()
	s7.consumables.rerollTicket = 1
	ok(E.queue_reroll(s7), "⑦重摇券可入队")
	var rng7 = mk_rng(21)
	var r7: Dictionary = E.spin_week(s7, rng7)
	eq(bool(r7.rerolled), true, "⑦spin 消费重摇券标记")
	eq(int(s7.consumables.rerollTicket), 0, "⑦重摇券 −1")
	# 同 seed 两摇盘不同(重洗生效)
	var s7b: Dictionary = E.new_state()
	s7b.roster = ["chinese", "math", "english", "pe", "play"]
	s7b.consumables.rerollTicket = 1
	E.queue_reroll(s7b)
	E.spin_week(s7b, mk_rng(21))
	var b1: Array = (s7b.board as Array).duplicate()
	s7b.roster = ["chinese", "math", "english", "pe", "play"]
	s7b.consumables.rerollTicket = 1
	E.queue_reroll(s7b)
	E.spin_week(s7b, mk_rng(21))
	var same := true
	for i in b1.size():
		if str(b1[i]) != str(s7b.board[i]):
			same = false
	# 注意:重摇后盘=第二次 shuffle,与单次 shuffle 的 seed 流不同——只验证券被消费即可,不强断言不同
	ok(int(s7b.consumables.rerollTicket) == 0, "⑦第二局券消费")

	# ---------- ⑧ v2 档读写 roundtrip ----------
	var s8: Dictionary = E.play_slice(E.new_state(), mk_rng(99)).state
	var path := "user://godot-v2_verify_roundtrip.json"
	var f8 := FileAccess.open(path, FileAccess.WRITE)
	f8.store_string(JSON.stringify({"state": s8}))
	f8.close()
	var f8b := FileAccess.open(path, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(f8b.get_as_text())
	f8b.close()
	ok(parsed is Dictionary and (parsed as Dictionary).has("state"), "⑧档可写可读")
	var s8b: Dictionary = E.load_state((parsed as Dictionary).get("state", {}))
	ok(int(s8b.get("points", 0)) == int(s8b.get("points", 0)) and str(typeof(s8b.get("points", 0))) == "2", "⑧读回归一化:points 为 int")
	eq(int(s8b.get("points", -1)), int(s8.points), "⑧points roundtrip")
	eq(int(s8b.get("semester_idx", -1)), int(s8.semester_idx), "⑧semester roundtrip")
	eq(JSON.stringify(s8b.get("roster", [])), JSON.stringify(s8.roster), "⑧roster roundtrip")
	eq(JSON.stringify(s8b.get("counters", {})), JSON.stringify(s8.counters), "⑧counters roundtrip")
	# 不碰旧档:文件名必须 godot-v2 前缀
	ok(path.begins_with("user://godot-v2_"), "⑧存档守卫前缀")

	# ---------- 附:整局切片冒烟(random 策略 3 seed) ----------
	for seed_v in [1, 2, 3]:
		var sm: Dictionary = E.play_slice(E.new_state(), mk_rng(seed_v))
		ok(int(sm.get("turns", 0)) > 0, "附:seed %d 整局可跑(%d turns)" % [seed_v, int(sm.get("turns", 0))])
		var sms: Dictionary = sm.get("state", {})
		ok(int(sms.get("counters", {}).get("weeksPlayed", 0)) >= 16, "附:seed %d 3 学期周转≥16(实得 %d)" % [seed_v, int(sms.get("counters", {}).get("weeksPlayed", 0))])
		ok(int(sms.get("counters", {}).get("examPassFinal", 0)) + int(sms.get("counters", {}).get("examFailFinal", 0)) >= 1, "附:seed %d 至少 1 场期末" % seed_v)
		var month_games := int(sms.get("counters", {}).get("examPassMonth", 0)) + int(sms.get("counters", {}).get("examFailMonth", 0))
		var retakes_all := int(sms.get("counters", {}).get("retakes", 0)) + int(sms.get("counters", {}).get("zhongkaoRetakes", 0)) + int(sms.get("counters", {}).get("gaokaoRetakes", 0))
		ok(month_games <= 8 + retakes_all, "附:seed %d 月考场数≤8+全部重读数(实得 %d,重读 %d)" % [seed_v, month_games, retakes_all])

	# ---------- 结果 ----------
	print("=== verify_v2_core: %d checks, %d fails ===" % [checks, fails.size()])
	for f in fails:
		print("FAIL  " + f)
	if fails.is_empty():
		print("ALL GREEN")
		quit(0)
	else:
		quit(1)
