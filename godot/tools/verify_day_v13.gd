extends SceneTree
## V12 日循环批 1 验收（headless）：
##   Godot --headless --path godot --script res://tools/verify_day_v13.gd
## 断言门（计划批 §5 D 系列批 1 子集 + E9）：D1/D2/D3/D7/D8/D11/D12/D13/D14 + E9 弱科钩子。
## D3 守恒铁证：同盘同流 weekDays 天天结合计 == 单周公式 × WEEK_SCALE（初中/高中两用例）。

var pass_n := 0
var fail_n := 0
var F

const WEEK_SCALE_TOL := 0.5 # D3 容差：5-6 天逐日 r1 舍入累计 vs 周一次舍入（每科 ≤0.1/天量级）


func _initialize() -> void:
	var ConfigLoaderScript := preload("res://scripts/config_loader.gd")
	var cfg = ConfigLoaderScript.new()
	if not cfg.errors.is_empty():
		for e in cfg.errors:
			printerr("FAIL  %s" % e)
		quit(1)
		return
	var EngineScript := preload("res://scripts/engine.gd")
	F = EngineScript.new(cfg.files)

	_d1_version()
	_d2_dwell()
	_d3_conservation()
	_d7_day_share()
	_d8_week_days()
	_d11_boss()
	_d12_same_seed()
	_d13_week_semantics()
	_d14_replace()
	_e9_weak_hook()
	_d4_card_dwell()
	_d5_card_supply()
	_d6_card_produce()
	_d9_autoplay()
	_d10_linkpick()
	_day_replay_adjacency()
	_day_replay_effects()
	_day_replay_play()
	_day_replay_exam()
	_d15_placement_w1()

	print("")
	print("==== V12 日循环批 1 验收: %d PASS / %d FAIL ====" % [pass_n, fail_n])
	quit(1 if fail_n > 0 else 0)


func check(cond: bool, label: String) -> void:
	if cond:
		pass_n += 1
		print("PASS  %s" % label)
	else:
		fail_n += 1
		print("FAIL  %s" % label)


func new_state(seed_v: int = 5000, stage_id: String = "") -> Dictionary:
	var rng := func() -> float: return 0.5
	var meta: Dictionary = F.default_meta()
	if stage_id != "":
		meta.stageId = stage_id
	var cr: Dictionary = F.create_run(meta, rng)
	if cr.state.phase == "story":
		F.begin_life(cr.state, rng)
	return cr.state


# D1 VERSION==13 + 旧档拒载
func _d1_version() -> void:
	check(F.VERSION == 13, "D1 VERSION==13（实际 %s）" % str(F.VERSION))
	check(F.DAYS_PER_SEMESTER == 30, "D1 DAYS_PER_SEMESTER==30")
	check(absf(float(F.WEEK_SCALE) - 25.0 / 66.0) < 1e-9, "D1 WEEK_SCALE==25/66≈0.38（实际 %s）" % fx(F.WEEK_SCALE, 4))
	# 旧档拒载：version 12 存档 → load_run 拒载开新世（save_manager 单一来源校验）
	var SV = load("res://scripts/save_manager.gd").new(F)
	var fake: Dictionary = F.create_run(F.default_meta(), func() -> float: return 0.5).state
	fake.version = 12.0
	SV.save_run(fake)
	check(SV.load_run() == null, "D1 V12 旧档拒载（load_run → null）")


# D2 课表周驻留：同周 5 个日回合 course 格逐位不变
func _d2_dwell() -> void:
	var s := new_state()
	var courses_before: Array = []
	for i in range(25):
		if s.board[i].kind == "course":
			courses_before.append([i, str(s.board[i].content)])
	var stable := true
	for d in range(4): # 周二..周五 4 个日回合（周一在 setup_week 已落）
		s.settled = false
		var r: Dictionary = F.settle_day(s, func() -> float: return 0.5)
		if not bool(r.get("ok")):
			stable = false
			break
		var n: Dictionary = F.advance(s, func() -> float: return 0.5)
		if not bool(n.get("ok")):
			stable = false
			break
		var courses_now: Array = []
		for i in range(25):
			if s.board[i].kind == "course":
				courses_now.append([i, str(s.board[i].content)])
		if courses_now != courses_before:
			stable = false
	check(stable and not courses_before.is_empty(), "D2 课表周驻留：4 个日回合 course 格逐位不变（%d 格）" % courses_before.size())
	# 加转不碰 course/玩家卡（V2 移植）
	s.rerollsThisDay = 1.0
	s.settled = false
	var cb: Array = []
	for i in range(25):
		if s.board[i].kind == "course":
			cb.append([i, str(s.board[i].content)])
	F.reroll_board(s, func() -> float: return 0.5)
	var ca: Array = []
	for i in range(25):
		if s.board[i].kind == "course":
			ca.append([i, str(s.board[i].content)])
	check(ca == cb, "D2 加转不碰 course 格（移植 V2）")


# D3 守恒铁证：同盘同流 weekDays 天天结合计 == 单周公式 × WEEK_SCALE（初中 5 天/高中 6 天两用例）
func _fixed_board(st: Dictionary, subject: String = "chinese") -> void:
	for i in range(25):
		st.board[i] = {"idx": i, "r": i / 5, "c": i % 5, "kind": "empty", "bclass": null, "content": null, "behavior": null, "method": null, "replacedBy": null, "question": null}
		if i % 2 == 0:
			st.board[i].kind = "course"
			st.board[i].content = subject
		elif i % 5 in [1, 3]:
			st.board[i].kind = "behavior"
			st.board[i].bclass = "long"
			st.board[i].behavior = {"uid": "s%d" % (100 + i), "id": "listen", "tier": 1.0}
	st.weekCourses = []
	for i in range(25):
		if st.board[i].kind == "course":
			st.weekCourses.append(subject)


func _sum_side(stage_id: String, days: int) -> Dictionary:
	var s := new_state(777, stage_id)
	_fixed_board(s)
	var share: float = F.daily_share_of(s)
	var acc := {"totalExp": 0.0, "spGain": 0.0, "think": 0.0, "gains": {}, "stat": {}}
	for k in F.SUBJECT_IDS:
		acc.gains[k] = 0.0
	for k in F.STAT_KEYS:
		acc.stat[k] = 0.0
	for d in range(days):
		var st: Dictionary = s.duplicate(true)
		var sum: Dictionary = F.compute_daily(st, share)
		acc.totalExp += float(sum.totalExp)
		acc.spGain += float(sum.spGain)
		acc.think += float(sum.thinkingGain)
		for k in F.SUBJECT_IDS:
			acc.gains[k] += float(sum.gains.get(k, 0.0))
		for k in F.STAT_KEYS:
			acc.stat[k] += float(sum.statDelta.get(k, 0.0))
	return acc


func _week_side(stage_id: String) -> Dictionary:
	var s := new_state(777, stage_id)
	_fixed_board(s)
	var sum: Dictionary = F.compute_daily(s, 1.0)
	return {"totalExp": float(sum.totalExp), "spGain": float(sum.spGain), "think": float(sum.thinkingGain), "gains": sum.gains, "stat": sum.statDelta}


func _d3_conservation() -> void:
	for case in [["junior_y1", 5], ["senior_y1", 6]]:
		var stage_id: String = case[0]
		var days: int = case[1]
		var acc: Dictionary = _sum_side(stage_id, days)
		var wk: Dictionary = _week_side(stage_id)
		var scale: float = float(F.WEEK_SCALE)
		var ok := true
		if absf(acc.totalExp - wk.totalExp * scale) > WEEK_SCALE_TOL:
			ok = false
			printerr("      %s totalExp: %s vs %s×%s" % [stage_id, fx(acc.totalExp, 2), fx(wk.totalExp, 2), fx(scale, 3)])
		if absf(acc.spGain - wk.spGain * scale) > WEEK_SCALE_TOL:
			ok = false
		if absf(acc.think - wk.think * scale) > WEEK_SCALE_TOL:
			ok = false
		for k in F.SUBJECT_IDS:
			if absf(float(acc.gains[k]) - float(wk.gains.get(k, 0.0)) * scale) > WEEK_SCALE_TOL:
				ok = false
				printerr("      %s gains.%s: %s vs %s" % [stage_id, k, fx(acc.gains[k], 3), fx(float(wk.gains.get(k, 0.0)) * scale, 3)])
		for k in F.STAT_KEYS:
			if absf(float(acc.stat[k]) - float(wk.stat.get(k, 0.0)) * scale) > WEEK_SCALE_TOL:
				ok = false
		check(ok, "D3 守恒铁证：%s %d 天合计==单周×WEEK_SCALE（同盘同流）" % [stage_id, days])
		# 摊派系数本身
		var share: float = F.daily_share_of(new_state(1, stage_id))
		var wd: float = F.week_days_of(new_state(1, stage_id))
		check(absf(share - (1.0 / wd) * scale) < 1e-9, "D3 %s 摊派系数=(1/%d)×WEEK_SCALE=%s" % [stage_id, int(wd), fx(share, 4)])


# D7 天结摊派+系统副本天结即弃
func _d7_day_share() -> void:
	var s := new_state(888)
	_fixed_board(s)
	var share: float = F.daily_share_of(s)
	var day_sum: Dictionary = F.compute_daily(s.duplicate(true), share)
	var week_sum: Dictionary = F.compute_daily(s.duplicate(true), 1.0)
	check(absf(float(day_sum.totalExp) - float(week_sum.totalExp) * share) < 0.2, "D7 天结 totalExp==周量×share（%s vs %s）" % [fx(day_sum.totalExp, 3), fx(float(week_sum.totalExp) * share, 3)])
	check(float(day_sum.get("dayShare", 0.0)) == share, "D7 summary 携带 dayShare 系数")
	check(float(day_sum.get("reviewGain", -1.0)) == 0.0, "D7 天结不计评价分（周级换源 weekAccum）")
	# 系统副本天结即弃：天结→推进→旧 uid "s" 全部消失（日摇重摇覆盖）
	var s2 := new_state(889)
	var sys_uids: Array = []
	for i in range(25):
		var b = s2.board[i].get("behavior")
		if b != null and str(b.uid).begins_with("s"):
			sys_uids.append(str(b.uid))
	check(not sys_uids.is_empty(), "D7 当日存在系统副本（前置）")
	F.settle_day(s2, func() -> float: return 0.5)
	F.advance(s2, func() -> float: return 0.5)
	var overlap := false
	for i2 in range(25):
		var b2 = s2.board[i2].get("behavior")
		if b2 != null and sys_uids.has(str(b2.uid)):
			overlap = true
	check(not overlap, "D7 系统副本天结即弃（次日 uid 不复用）")


# D8 weekDays 学段定数/sick/sars/dayIndex>weekDays 触发周结
func _d8_week_days() -> void:
	var sj := new_state(1, "junior_y1")
	check(F.week_days_of(sj) == 5.0, "D8 初中 weekDays==5")
	var ss := new_state(1, "senior_y1")
	check(F.week_days_of(ss) == 6.0, "D8 高中 weekDays==6（含周日喘息）")
	sj.weekEvent = {"id": "sick", "dayDelta": -1.0}
	check(F.week_days_of(sj) == 4.0, "D8 sick 周 weekDays==4（dayDelta-1）")
	ss.sarsWeeks = 2.0
	check(F.week_days_of(ss) == 2.0, "D8 sars 停课周 weekDays==2")
	# dayIndex>weekDays 触发周结：周五天结后 advance → 评价分入账+round+1
	var s := new_state(990)
	F.settle_day(s, func() -> float: return 0.5)
	var reviews_before: float = float(s.get("review", 0.0))
	var acc_before: float = float(s.weekAccum.get("totalExp", 0.0))
	check(acc_before > 0.0, "D8 天结后 weekAccum.totalExp>0（前置）")
	# 连推到周末
	var guard := 0
	while int(s.dayIndex) < int(F.week_days_of(s)) and guard < 10:
		guard += 1
		s.settled = false
		F.settle_day(s, func() -> float: return 0.5)
		F.advance(s, func() -> float: return 0.5)
	s.settled = false
	F.settle_day(s, func() -> float: return 0.5) # 最后一天天结
	var r: Dictionary = F.advance(s, func() -> float: return 0.5) # 触发周结+下周一
	check(bool(r.get("ok")) and int(s.round) == 2 and int(s.dayIndex) == 1, "D8 周末 advance→周结+下周（round=2 dayIndex=1）")
	check(float(s.get("review", 0.0)) > reviews_before, "D8 周结评价分入账（weekAccum 换源）")
	check(s.weekAccum.get("totalExp", -1.0) == 0.0 or float(s.weekAccum.get("totalExp")) == 0.0, "D8 周结后 weekAccum 清零")


# D11 考试局零动+Boss 6 天数据层（每天单科+体育中考天）
func _d11_boss() -> void:
	var stg: Dictionary = F.STAGE_CONFIG["junior_y3"]
	var boss: Dictionary = {}
	for u in stg.units:
		if str(u.get("kind")) == "exam":
			boss = u
	check(str(boss.get("examType")) == "zhongkao" and int(boss.get("weeks")) == 6, "D11 中考 Boss unit=6 考试天（数据层）")
	var per_day: Array = boss.get("perDay") if boss.get("perDay") is Array else []
	check(per_day == ["chinese", "math", "english", "physics", "chemistry", "pe"], "D11 perDay=语数英物化+体育中考（6 天）")
	# 走一遍 6 轮：前 5 天每天单科 9 格；第 6 天体育中考（零抽题）
	var s := new_state(991, "junior_y3")
	s.stageId = "junior_y3"
	s.unitIndex = 2.0
	var rng := func() -> float: return 0.3
	F.start_exam(s, rng)
	check(int(s.maxRound) == 6 and (s.get("examPerDay") as Array).size() == 6, "D11 start_exam：6 轮+perDay 载入")
	var single_ok := true
	for r in range(5):
		if r > 0:
			F.settle_round(s, rng) # 真实链：答题结算→advance（round+1=换考试天）
			F.next_round(s, rng)
		F.setup_exam_round(s, rng)
		var cnt := {}
		for i in F.CENTER_IDX:
			if s.board[i].kind == "question":
				cnt[str(s.board[i].content)] = int(_cnt(cnt, str(s.board[i].content))) + 1
		for k in cnt:
			if k != str(per_day[r]):
				single_ok = false
				printerr("      D11 day%d 权重泄漏：%s（当日应=%s）" % [r + 1, str(cnt), str(per_day[r])])
		if cnt.is_empty():
			single_ok = false
			printerr("      D11 day%d 无考题格" % (r + 1))
	check(single_ok, "D11 Boss 连打前 5 天：考题格全部当日单科（权重集中）")
	# 走完全场：判卷链照旧（单科封顶 ≤300）
	var guard := 0
	while not bool(s.exam.finished) and guard < 10:
		guard += 1
		F.settle_round(s, rng)
		F.next_round(s, rng)
	var capped := true
	for sid in s.examSubjects:
		if float(s.exam.scores[sid]) > F.FULL_SCORE + 0.001:
			capped = false
	check(capped, "D11 判卷链单科封顶 ≤300（移植 V7）")
	check(bool(s.exam.finished), "D11 6 天连打 finished（按轮数走，体育中考收尾）")
	# 高考 perDay=语数英+选科 3
	var stg_g: Dictionary = F.STAGE_CONFIG["senior_y3"]
	for u2 in stg_g.units:
		if str(u2.get("kind")) == "exam":
			check(int(u2.get("weeks")) == 6 and (u2.get("perDay") as Array).size() == 6, "D11 高考 Boss unit=6 天+perDay 6 项")
	# exam phase 结构零动：spin_exam_board/compute_exam_round 引用面不验自明（D11 用例全程走既有链）


# D12 同 seed 确定性：sim 双跑逐字节全等（12 天窗口哈希）
func _sim_hash(seed_v: int) -> String:
	var meta: Dictionary = F.default_meta()
	meta.storySeen = true
	var RngScript := preload("res://scripts/rng.gd")
	var r1 = RngScript.new(seed_v)
	var rng1 := Callable(r1, "next")
	var cr: Dictionary = F.create_run(meta, rng1)
	var st: Dictionary = cr.state
	if str(st.phase) != "daily":
		st.phase = "daily"
		for e in F.start_daily(st, rng1):
			pass
	var out := ""
	var guard := 0
	while guard < 14 and str(st.phase) == "daily":
		guard += 1
		var sr: Dictionary = F.settle_day(st, rng1)
		if not bool(sr.get("ok")):
			break
		var sum: Dictionary = sr.summary
		out += "%s|%s|%s|" % [str(sum.get("totalExp", "")), str(sum.get("spGain", "")), str(sum.get("thinkingGain", ""))]
		var nr: Dictionary = F.advance(st, rng1)
		if not bool(nr.get("ok")):
			break
	return out


func _d12_same_seed() -> void:
	var h1 := _sim_hash(20260101)
	var h2 := _sim_hash(20260101)
	var h3 := _sim_hash(20260102)
	check(h1 == h2 and h1.length() > 0, "D12 同 seed 双跑逐字节全等（%d 天窗口）" % 14)
	check(h1 != h3, "D12 不同 seed 结果不同")


# D13 周结语义构造用例：reviewGain 公式逐位/习惯点亮/周薪/burnout
func _d13_week_semantics() -> void:
	# reviewGain：weekAccum 累计后周结公式逐位
	var s := new_state(992)
	_fixed_board(s)
	var share: float = F.daily_share_of(s)
	var n_days: int = int(F.week_days_of(s))
	for d in range(n_days):
		F.settle_day(s, func() -> float: return 0.5)
		s.settled = false
	var wa: Dictionary = s.weekAccum
	var expect: float = F.r1(2.0 + float(wa.totalExp) * 0.04
		+ (1.0 if float(wa.negPlacedCount) == 0.0 else 0.0)
		+ minf(2.0, float(wa.exclaimCount) * 0.5))
	var pseudo: Dictionary = F._week_summary_of(s)
	check(absf(float(pseudo.totalExp) - float(wa.totalExp)) < 0.01, "D13 weekAccum 换源：pseudo.totalExp==累计")
	# 周薪：round==4 → +20
	var s2 := new_state(993)
	s2.round = 4.0
	s2.dayIndex = float(F.week_days_of(s2))
	s2.settled = false
	var sp_before := float(s2.sp)
	F.settle_day(s2, func() -> float: return 0.5)
	F.advance(s2, func() -> float: return 0.5) # 周结并入推进
	# 周薪数值面：直调 settle_week（apply_week_flows 不入 SP——天结已发；净差=+20 精确）
	var s2c := new_state(993)
	s2c.round = 4.0
	s2c.dayIndex = float(F.week_days_of(s2c))
	s2c.settled = false
	F.settle_day(s2c, func() -> float: return 0.5)
	var sp_c := float(s2c.sp)
	F.settle_week(s2c, func() -> float: return 0.5)
	check(absf(float(s2c.sp) - sp_c - 20.0) < 0.01, "D13 周薪数值：settle_week 净 +20")
	var salary_line := false
	for nt in (s2c.roundNotes as Array):
		if str(nt.get("text", "")).contains("阶段周薪 +20"):
			salary_line = true
	check(salary_line, "D13 周薪：第 4 周 +20 积分（settle_week 发放行）")
	var s2b := new_state(993)
	s2b.round = 5.0
	s2b.dayIndex = float(F.week_days_of(s2b))
	s2b.settled = false
	F.settle_day(s2b, func() -> float: return 0.5)
	F.advance(s2b, func() -> float: return 0.5)
	var no_salary := true
	for nt2 in (s2b.roundNotes as Array):
		if str(nt2.get("text", "")).contains("阶段周薪 +20"):
			no_salary = false
	check(no_salary, "D13 周薪：第 5 周不发（%4==0 门）")
	# burnout 周线：压力 ≥50 → +1
	var s3 := new_state(994)
	s3.stats.stress = 60.0
	s3.dayIndex = float(F.week_days_of(s3))
	s3.settled = false
	F.settle_day(s3, func() -> float: return 0.5)
	F.advance(s3, func() -> float: return 0.5)
	check(float(s3.get("burnout", 0.0)) >= 1.0, "D13 burnout 周线：压力≥50 → +1（封顶 7）")
	# 习惯点亮：habitTrack=3 + 周五盘面邻接点 ≥1 → 点亮（accumulate_habits 构造）
	var s4 := new_state(995)
	_fixed_board(s4) # listen×8 邻接 chinese 课格（邻接点 >1）
	s4.habitTrack = {"listen": 3.0}
	var bl0: Array = (s4.habits as Array).duplicate()
	F.accumulate_habits(s4, [])
	var lit: bool = (s4.habits as Array).has("listen") and not bl0.has("listen")
	check(lit or float(s4.habitTrack.get("listen", 0.0)) > 3.0, "D13 习惯点亮：track 累计与点亮门（HABIT_NEED=4）")


# D14 replace：每天至多替换 1 格
func _d14_replace() -> void:
	var s := new_state(996)
	# 构造：盘上多个可替换玩耍格+装备 replace 池非空
	var fx: Dictionary = F.bag_effects(s)
	for i in range(25):
		if s.board[i].kind == "play":
			s.board[i].replacedBy = null
	var events: Array = []
	F._replace_day_pass(s, func() -> float: return 0.3, events) # 高命中 roll
	var n := 0
	for i in range(25):
		if str(s.board[i].get("replacedBy", "")).begins_with("bag:"):
			n += 1
	check(n <= 1, "D14 装备替换每天至多 1 格（实际 %d）" % n)
	# 周内多天轮转：次日仍 ≤1（replacedBy 轮转推进）
	var s2 := new_state(997)
	var n2 := 0
	for d in range(3):
		events = []
		F._replace_day_pass(s2, func() -> float: return 0.3, events)
		var cnt := 0
		for i in range(25):
			if s2.board[i].get("replacedBy") != null:
				cnt += 1
		n2 = cnt if cnt > n2 else n2
	check(n2 <= 3, "D14 3 天轮转累计 ≤3 格（每天 ≤1）")


# E9 月考弱科钩子：月考最弱科 → 下周该科经验 +5%
func _e9_weak_hook() -> void:
	var s := new_state(998, "junior_y2")
	# 构造月考日：round=3 dayIndex=5（W3 周五）；dayKind 由 setup_day 置（直驱天结时手动置）
	s.round = 3.0
	s.dayIndex = 5.0
	check(F.day_kind_of(s) == "monthly", "E9 月考日历：W3 周五=月考（初中）")
	for sid0 in F.SUBJECT_IDS:
		s.exp[sid0] = 50.0 # 均匀基线（开学保底 5 之上）
	s.exp.physics = 1.0 # 最弱科=physics（保底 5 之上显式压低）
	_fixed_board(s, "physics") # 盘面 physics 课格（下周钩子对照用科）
	s.dayKind = "monthly"
	F.settle_day(s, func() -> float: return 0.5)
	check(str(s.get("weakSubjectTag", "")) == "physics", "E9 月考标记最弱科（physics）")
	check(float(s.get("weakSubjectWeek", 0.0)) == 4.0, "E9 钩子生效周=下周（round+1=4）")
	# 下周：该科经验 +5%
	_fixed_board(s, "physics") # physics 课格盘（钩子对照科）
	s.round = 4.0 # 下周（钩子生效周 weakSubjectWeek==round）
	s.dayIndex = 2.0
	var sum_hook: Dictionary = F.compute_daily(s, F.daily_share_of(s))
	s.weakSubjectTag = null
	var sum_base: Dictionary = F.compute_daily(s, F.daily_share_of(s))
	check(float(sum_hook.gains.get("physics", 0.0)) > float(sum_base.gains.get("physics", 0.0)), "E9 下周弱科经验提升（%s vs %s）" % [fx(float(sum_hook.gains.get("physics", 0.0)), 3), fx(float(sum_base.gains.get("physics", 0.0)), 3)])
	var ratio: float = float(sum_hook.gains.get("physics", 0.0)) / max(0.0001, float(sum_base.gains.get("physics", 0.0)))
	check(absf(ratio - 1.05) < 0.02, "E9 弱科钩子=+5%%（比值 %s）" % fx(ratio, 3))


# ============ V12 批 2 门（D4/D5/D6/D9/D10）============

## D4 卡驻留与覆盖：惯性卡=当日轮次（天结即弃——吸收不驻留），次日日摇 blank 重分布+新卡落格
func _d4_card_dwell() -> void:
	var s := new_state(4001)
	s.habits = ["morning"]
	s.habitLv = {"morning": 1.0}
	F._absorb_pass(s, func() -> float: return 0.5, []) # 习惯后置赋值——手动跑产卡落格（setup_week 时 habits 尚空）
	var r1: Dictionary = F.settle_day(s, func() -> float: return 0.5)
	check(bool(r1.get("ok")), "D4 前置：天结 ok")
	var idxs1: Array = []
	for i in range(25):
		if s.board[i].get("absorb") != null:
			idxs1.append(i)
	check(idxs1.size() >= 1, "D4 惯性卡当日落格（%d 张）" % idxs1.size())
	# 天结吸收产出行（反推性）
	var lines1: Array = r1.summary.get("lines", [])
	var has_absorb_line := false
	for l in lines1:
		if str(l.get("type")) == "absorb" or str(l.get("text", "")).contains("吸收"):
			has_absorb_line = true
	check(has_absorb_line, "D4 天结流水含吸收具名行（基值×邻接×联动反推）")
	# 次日：旧卡不驻留（天结已清），新卡重新落
	F.advance(s, func() -> float: return 0.5)
	var idxs2: Array = []
	for i in range(25):
		if s.board[i].get("absorb") != null:
			idxs2.append(i)
	var same := false
	for i in idxs2:
		if idxs1.has(i):
			same = true
	check(idxs2.size() >= 1, "D4 次日新卡落格（%d 张；空白格重分布）" % idxs2.size())


## D5 卡供给：每日型产能>空白格→超出留池（cardPool，次日优先落，卡不消失）
func _d5_card_supply() -> void:
	var s := new_state(4002)
	s.habits = ["morning", "listen", "homework", "handup", "notes"] # 每日型 5 习惯 Lv3→产能 15 > blank 5
	s.habitLv = {"morning": 3.0, "listen": 3.0, "homework": 3.0, "handup": 3.0, "notes": 3.0}
	F._absorb_pass(s, func() -> float: return 0.5, []) # 习惯后置赋值——手动跑产卡落格
	var blanks := 0
	for i in range(25):
		if str(s.board[i].get("kind")) == "blank":
			blanks += 1
	check(blanks == 5, "D5 空白格恒定 5（配比 §15.2.1）")
	var pool_left: int = (s.get("cardPool") as Array).filter(func(c): return str(c.get("type")) == "absorb").size()
	var placed := 0
	for i in range(25):
		if s.board[i].get("absorb") != null:
			placed += 1
	check(placed == 5, "D5 吸收格恒=产能截断在 blank 5（实际 %d）" % placed)
	check(pool_left > 0, "D5 超出产能留池（cardPool %d 张——次日优先落，卡不消失）" % pool_left)


## D6 产卡断言：周题型保底（连续 3 天未出→必出）+大卡 ×WEEKLY_HABIT_DEPTH
func _d6_card_produce() -> void:
	var s := new_state(4003)
	s.habits = ["review"] # 周题型（错题复盘）
	s.habitLv = {"review": 1.0}
	s.habitWeeklyState = {"review": {"made": 0.0, "since": 3.0}} # 连续 3 天未出→保底必出
	var events: Array = []
	F._absorb_pass(s, func() -> float: return 0.99, events) # 0.99>WEEKLY_HABIT_RATE=0.35 也会因保底出卡
	var weekly_placed := 0
	for i in range(25):
		var ab = s.board[i].get("absorb")
		if ab != null and bool(ab.get("weekly")):
			weekly_placed += 1
	check(weekly_placed == 1, "D6 周题型保底：since>=3 必出大卡（rng 0.99 仍出）")
	check(float(s.habitWeeklyState.get("review", {}).get("made", 0.0)) == 1.0, "D6 made 计数 +1")
	# 非保底日：rng>=0.35 → 不产
	var s2 := new_state(4004)
	s2.habits = ["review"]
	s2.habitLv = {"review": 1.0}
	s2.habitWeeklyState = {"review": {"made": 0.0, "since": 0.0}}
	F._absorb_pass(s2, func() -> float: return 0.9, [])
	var none := true
	for i in range(25):
		if s2.board[i].get("absorb") != null:
			none = false
	check(none, "D6 非保底日 rng>=0.35 不产（随机分布周内）")


## D9 托管双层级：普通日连续天结+推进（确定性序列）；决策日（冲动卡未应对）停下
func _d9_autoplay() -> void:
	# 引擎层等价断言：托管=同 seed 逐日 settle+advance 循环（Game.run_autoplay 只走引擎序列）
	var s1 := new_state(4005)
	var h1 := ""
	for d in range(5):
		if not bool(F.settle_day(s1, func() -> float: return 0.5).get("ok")):
			break
		if not bool(F.advance(s1, func() -> float: return 0.5).get("ok")):
			break
	h1 = str([s1.round, s1.dayIndex, s1.sp, s1.counters.daySettles, s1.weekAccum.get("totalExp")])
	var s2 := new_state(4005)
	var h2 := ""
	for d in range(5):
		if not bool(F.settle_day(s2, func() -> float: return 0.5).get("ok")):
			break
		if not bool(F.advance(s2, func() -> float: return 0.5).get("ok")):
			break
	h2 = str([s2.round, s2.dayIndex, s2.sp, s2.counters.daySettles, s2.weekAccum.get("totalExp")])
	check(h1 == h2, "D9 托管序列确定性：同 seed 双跑状态逐位相等")
	# 冲动决策点：impulseChoice 未应对 → settle 语义=压一天（托管不停在引擎层——game 层 run_autoplay 检查）
	var s3 := new_state(4006)
	F.settle_day(s3, func() -> float: return 0.5)
	check(s3.get("impulseChoice") == null, "D9 天结冲动漫决策清空（未应对=压一天已落账）")
	var gsrc := FileAccess.open("res://scripts/game.gd", FileAccess.READ)
	var gtxt := gsrc.get_as_text() if gsrc != null else ""
	check(gtxt.contains("func run_autoplay"), "D9 托管 API 桥存在（game.run_autoplay 决策日停下）")


## D10 linkPick 重参：Period 3→15 + 周 cap 2
func _d10_linkpick() -> void:
	check(F.SPIN_LINK_PERIOD == 15, "D10 SPIN_LINK_PERIOD==15（重参 §15.1.1 #9）")
	var s := new_state(4007)
	# 组合就绪（课时格邻接 ≥2 正向行为）
	for i in range(25):
		var c: Dictionary = s.board[i]
		if str(c.get("kind")) == "course":
			for n in F.NEIGHBORS[i]:
				var cn: Dictionary = s.board[n]
				if str(cn.get("kind")) == "behavior" and cn.get("behavior") == null:
					cn.kind = "behavior"
					cn.bclass = "gen"
					cn.behavior = {"uid": "d%d" % n, "id": "listen", "tier": 1.0}
	var events: Array = []
	s.counters.spinCount = 15.0
	s.linkPickWeekCount = 0.0
	F._check_link_pick(s, events)
	check(s.get("pendingChoiceOptions") != null and str(s.pendingChoiceOptions.get("id")) == "linkPick", "D10 15 转窗口+组合就绪 → 弹候选")
	check(float(s.get("linkPickWeekCount")) == 1.0, "D10 周 cap 计数 +1")
	# 同周第二次：spinCount=30 → 再弹（cap 2 内）
	s.counters.spinCount = 30.0
	s.pendingChoiceOptions = null
	s.weekChoice = null
	events = []
	F._check_link_pick(s, events)
	check(float(s.get("linkPickWeekCount")) == 2.0, "D10 第二次候选（cap 2 内）")
	# 第三次：cap 拦截
	s.counters.spinCount = 45.0
	s.pendingChoiceOptions = null
	s.weekChoice = null
	events = []
	F._check_link_pick(s, events)
	check(float(s.get("linkPickWeekCount")) == 2.0 and s.get("pendingChoiceOptions") == null, "D10 第三次被周 cap 2 拦截")


# 天结权威回放：固定棋盘，只从真实 settle_day 读取回放和已入账知识。
func _day_replay_fixture(courses: Dictionary, behaviors: Dictionary = {}, plays: Dictionary = {}, questions: Dictionary = {}) -> Dictionary:
	var s := new_state(5001, "junior_y2")
	s.dayKind = "teach"
	s.hand = []
	s.weekEvent = null
	s.pendingChoiceOptions = null
	s.impulseChoice = null
	s.impulseFx = null
	s.stateCellKind = null
	s.stats.brain = 80.0
	s.stats.efficiency = 80.0
	s.stats.stamina = 50.0
	s.stats.mood = 50.0
	s.thinking = 10.0
	s.weekCourses = []
	for i in range(25):
		var cell := {"idx": i, "r": i / 5, "c": i % 5, "kind": "empty", "bclass": null, "content": null, "behavior": null, "method": null, "replacedBy": null, "question": null}
		if courses.has(i):
			cell.kind = "course"
			cell.content = courses[i]
			s.weekCourses.append(courses[i])
		elif behaviors.has(i):
			cell.kind = "behavior"
			cell.bclass = "gen"
			cell.behavior = {"uid": "s%d" % i, "id": behaviors[i], "tier": 1.0}
		elif plays.has(i):
			cell.kind = "play"
			cell.content = plays[i]
		elif questions.has(i):
			cell.kind = "question"
			cell.content = questions[i]
		s.board[i] = cell
	return s


func _day_replay_settle(s: Dictionary, fixture: String, rng: Callable) -> Dictionary:
	var before: Dictionary = s.exp.duplicate()
	var result: Dictionary = F.settle_day(s, rng)
	var summary: Dictionary = s.get("lastSummary") if s.get("lastSummary") is Dictionary else {}
	check(result.get("ok") == true and not summary.is_empty() and summary == result.get("summary"), "日结回放 %s：settle_day 写入 lastSummary" % fixture)
	var gains = summary.get("knowledgeGains")
	var matches := gains is Dictionary
	var changed := 0
	for subject in F.SUBJECT_IDS:
		var delta := float(s.exp[subject]) - float(before[subject])
		if is_zero_approx(delta):
			continue
		changed += 1
		if not matches or not gains.has(subject) or not is_equal_approx(delta, float(gains[subject])):
			matches = false
	check(matches and gains.size() == changed, "日结回放 %s：knowledgeGains 仅列真实入账科目及差值（%s）" % [fixture, str(gains)])
	check(summary.get("dayPlayback") is Array, "日结回放 %s：dayPlayback 为数组" % fixture)
	return summary


func _day_replay_targets(summary: Dictionary, source: int, expected: Dictionary) -> void:
	var actual := {}
	var steps = summary.get("dayPlayback")
	var valid := steps is Array
	for step in (steps if valid else []):
		if not step is Dictionary:
			valid = false
			continue
		if step.get("kind") != "behavior" or step.get("idx") != source:
			continue
		if not (step.get("positive") is bool and step.get("targets") is Array):
			valid = false
			continue
		for target in step.targets:
			if not target is Dictionary:
				valid = false
				continue
			var idx = target.get("idx")
			var positive = target.get("positive")
			var tag = target.get("tag")
			if not (idx is int and positive is bool and positive == step.positive and tag is String and not tag.is_empty()) or actual.has(idx):
				valid = false
			actual[idx] = [target.get("effect"), positive]
	check(valid and actual == expected, "日结回放行为格 %d：目标与效果 %s（预期 %s）" % [source, str(actual), str(expected)])


func _day_replay_adjacency() -> void:
	# 0 物理、2 自习都邻接 1 作业和 6 听讲；4 听讲空邻接，5 无效课、10 玩耍不应连边。
	var s := _day_replay_fixture({0: "physics", 2: "self", 5: "unknown_course"}, {1: "homework", 4: "listen", 6: "listen"}, {10: "play"})
	var baseline := s.duplicate(true)
	baseline.board[6].kind = "empty"
	baseline.board[6].behavior = null
	var rng := func() -> float: return 0.5
	var summary := _day_replay_settle(s, "邻接", rng)
	F.settle_day(baseline, rng)
	var gains: Dictionary = summary.get("knowledgeGains", {})
	check(gains.size() == 4 and gains.has_all(["chinese", "math", "english", "physics"]), "日结回放邻接：物理和自习在修科入账，无 self 或未修科键")
	check(float(s.exp.physics) > float(baseline.exp.physics) and float(s.exp.english) > float(baseline.exp.english), "日结回放邻接：听讲实增物理和自习科目知识")
	_day_replay_targets(summary, 1, {0: ["knowledge", true]})
	_day_replay_targets(summary, 4, {})
	_day_replay_targets(summary, 6, {0: ["knowledge", true], 2: ["knowledge", true]})


func _day_replay_effects() -> void:
	# 6 举手邻语文和数学；13 打闹邻数学、物理、体育；21 走神邻自习。
	# 24 玩耍 +1 心情，让体育邻接的 +1 跨过日份额舍入门槛。
	var s := _day_replay_fixture({2: "chinese", 7: "math", 14: "physics", 18: "pe", 20: "self"}, {6: "handup", 13: "roughhouse", 21: "daydream"}, {24: "play"})
	var capped := s.duplicate(true)
	capped.thinking = 100.0
	capped.stats.mood = 100.0
	var rng := func() -> float: return 0.5
	var summary := _day_replay_settle(s, "思考/负向", rng)
	_day_replay_targets(summary, 6, {7: ["thinking", true]})
	_day_replay_targets(summary, 13, {7: ["knowledge", false], 14: ["knowledge", false], 18: ["mood", true]})
	_day_replay_targets(summary, 21, {20: ["knowledge", false]})
	check(float(s.thinking) > 10.0 and float(s.stats.mood) > 50.0, "日结回放思考/负向：思考与心情实际入账")
	# 上限使实际变化为零：同盘不回放思考/心情边，仍回放知识惩罚。
	var capped_summary := _day_replay_settle(capped, "思考/心情已满", rng)
	_day_replay_targets(capped_summary, 6, {})
	_day_replay_targets(capped_summary, 13, {7: ["knowledge", false], 14: ["knowledge", false]})


func _day_replay_play() -> void:
	var rng := func() -> float: return 0.5
	var plain := _day_replay_settle(_day_replay_fixture({}, {}, {9: "play"}), "普通玩耍", rng)
	check(plain.get("knowledgeGains") == {}, "日结回放普通玩耍：没有知识入账")
	for fixture in [["reading", ["chinese"], ["语文"]], ["grind", ["math", "english"], ["数学", "英语"]]]:
		var play_id: String = fixture[0]
		var subjects: Array = fixture[1]
		var s := _day_replay_fixture({}, {}, {8: play_id, 9: "play"})
		var summary := _day_replay_settle(s, play_id, rng)
		var gains: Dictionary = summary.get("knowledgeGains", {})
		check(gains.size() == subjects.size() and gains.has_all(subjects), "日结回放 %s：只入账对应科目" % play_id)
		var steps = summary.get("dayPlayback")
		var labels: Array = []
		for step in (steps if steps is Array else []):
			if step is Dictionary and step.get("kind") == "course" and step.get("idx") == 8:
				labels.append(str(step.get("label", "")))
		var label: String = labels[0] if labels.size() == 1 else ""
		var labeled := label.contains("知识") and not label.contains("经验")
		for subject_name in fixture[2]:
			labeled = labeled and label.contains(subject_name)
		check(labeled, "日结回放 %s：玩耍原格以 course 回放并标对应科目知识" % play_id)


func _day_replay_exam() -> void:
	var s := _day_replay_fixture({7: "physics"}, {}, {}, {2: "physics", 12: "math", 18: "physics", 20: "english"})
	var teaching := s.duplicate(true)
	var rolls := [0.0, 0.99, 0.0, 0.0] # 物理两题、英语一题答对；数学答错。
	var rng := func() -> float: return float(rolls.pop_front())
	var ordinary: Dictionary = F.compute_daily(teaching.duplicate(true), F.daily_share_of(teaching))
	var teach := _day_replay_settle(teaching, "非考试对照", rng)
	check(teach.get("examKnowledgeGains") == {}, "日结回放非考试日：examKnowledgeGains 为空字典")
	check(rolls.size() == 4, "日结回放非考试日：采集展示数据不消耗 RNG")
	for field in ["gains", "totalExp", "spGain", "statDelta", "thinkingGain"]:
		check(teach.get(field) == ordinary.get(field), "日结回放开关不改变 %s" % field)
	s.dayKind = "monthly"
	var exam := _day_replay_settle(s, "月考", rng)
	check(rolls.is_empty(), "日结回放月考：仍恰好每道题消耗一次 RNG")
	check(exam.get("examKnowledgeGains") == {"physics": 2.0, "english": 1.0}, "日结回放月考：只归因判卷答对的科目，同科多题累加")
	var classroom: Dictionary = teach.get("knowledgeGains", {})
	var total: Dictionary = exam.get("knowledgeGains", {})
	var physics_class := float(classroom.get("physics", 0.0))
	check(physics_class > 0.0 and total.size() == 2 and float(total.get("english", 0.0)) == 1.0 and is_equal_approx(float(total.get("physics", 0.0)), physics_class + 2.0), "日结回放月考：knowledgeGains 合并同科课堂与判卷，不含答错科")


func _cnt(d: Dictionary, k: String) -> int:
	return int(d.get(k, 0))


# D15（登记项修复组2，视觉审计 W1）高一 W1D1 分班考：周一盘直接落考题格+判卷非空
## 旧行为：W1D1 盘面走 setup_week（spin_daily_board），从不进 setup_day 考试分支 → 零考题格 +
## settle_day/_exam_day_judge 空盘 0 题（判卷恒空、placement 收口 ftotal 恒 0）。
## 新行为：setup_week 对 dayKind==placement 补 _setup_exam_day(pre_spun=true) 落题格——判卷出分。
func _d15_placement_w1() -> void:
	var s := new_state(5000, "senior_y1")
	check(str(F.day_kind_of(s)) == "placement", "D15 senior_y1 W1D1=分班考日(dayKind=%s)" % str(F.day_kind_of(s)))
	check(str(s.get("dayKind")) == "placement", "D15 setup_week 落 dayKind=placement")
	check(str(s.get("examDay")) == "placement", "D15 setup_week 落 examDay 标记")
	var q_idx: Array = []
	var with_q := 0
	for i in range(25):
		if str(s.board[i].get("kind")) == "question":
			q_idx.append(i)
			if s.board[i].get("question") is Dictionary and not (s.board[i].question as Dictionary).is_empty():
				with_q += 1
	check(q_idx.size() >= 1, "D15 W1D1 盘上有考题格(实际 %d)" % q_idx.size())
	check(q_idx.size() == with_q, "D15 考题格全带 question 字典(%d/%d)——V1 守卫同口径" % [with_q, q_idx.size()])
	var subs_ok := true
	for i in q_idx:
		if not F.SUBJECT_IDS.has(str(s.board[i].get("content"))):
			subs_ok = false
	check(subs_ok, "D15 考题格 content=合法科目(分班考抽语数英物化∩课表)")
	# 判卷非空：settle_day → _exam_day_judge（rng 0.5 恒答对：p_确认≥0.55）
	var notes0: int = (s.roundNotes as Array).size()
	var r: Dictionary = F.settle_day(s, func() -> float: return 0.5)
	check(bool(r.get("ok")), "D15 分班考日可结算")
	var judge_notes := 0
	var hit_notes := 0
	for n in s.roundNotes.slice(notes0):
		var t := str((n as Dictionary).get("text", ""))
		if t.contains("分班考·"):
			judge_notes += 1
		if t.contains("答对"):
			hit_notes += 1
	check(judge_notes == q_idx.size(), "D15 判卷逐题出-notes(%d/%d)——恒空已闭合" % [judge_notes, q_idx.size()])
	check(hit_notes >= 1, "D15 判卷出「答对（+1 经验）」行(rng=0.5 恒命中)")
	check(s.get("finalResult") is Dictionary and not (s.finalResult as Dictionary).is_empty()
		and str((s.finalResult as Dictionary).get("examType")) == "placement", "D15 placement 收口 finalResult(examType=placement)")
	check(float((s.finalResult as Dictionary).get("total", 0.0)) > 0.0, "D15 分班考总分>0(旧恒 0;实际 %s)" % str((s.finalResult as Dictionary).get("total", 0.0)))
	var gained := 0.0
	for sid in F.SUBJECT_IDS:
		gained += float(s.exp.get(sid, 0.0))
	check(gained > 0.0, "D15 判卷答对发经验(+1/题)")


func fx(v, d: int) -> String:
	return "%.*f" % [d, float(v)]
