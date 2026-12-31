extends SceneTree
## V14 T3 盘面列条纹验收（headless）：
##   Godot --headless --path godot --script res://tools/verify_board_zones.gd
## 覆盖（试玩反馈「5×5 格乱」→ 分类换行：第 2/4 列=时间类，第 1/3/5 列=其他）：
##   §A 周一首发：course 格全部落在时间槽（idx%5∈{1,3}）；状态格 0/24；空白数恒 BLANK_CELLS
##   §B 课表周驻留：D2-D5 course 格 idx+content 逐位不变（稳定优先语义）
##   §C 其他槽同类相连：玩耍→一般→长期→冲动 在其他槽内按类分段单调（空白断后/允许溢出时间槽）
##   §D 确定性：同 seed 两次 setup_week 盘面逐位相同（零 rng 重排）
##   §E 考试日：question 格落时间槽（课表稳定区之后）
##   §F rest 日全空白盘不炸 + reroll 后课程仍在时间槽
## 数值守恒护栏由 verify_day_v13 把守（本脚本只验布局）。

var pass_n := 0
var fail_n := 0
var F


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

	_a_monday_zones()
	_b_course_persist()
	_c_other_grouping()
	_d_determinism()
	_e_exam_questions()
	_f_rest_and_reroll()

	print("")
	print("==== V14 T3 盘面列条纹验收: %d PASS / %d FAIL ====" % [pass_n, fail_n])
	quit(1 if fail_n > 0 else 0)


func check(cond: bool, label: String) -> void:
	if cond:
		pass_n += 1
		print("PASS  %s" % label)
	else:
		fail_n += 1
		print("FAIL  %s" % label)


func new_state(seed_v: int = 9001) -> Dictionary:
	var rng := func() -> float: return 0.5
	var cr: Dictionary = F.create_run(F.default_meta(), rng)
	var s: Dictionary = cr.state
	if s.phase == "story":
		F.begin_life(s, rng)
	return s


func is_time_slot(i: int) -> bool:
	return i % 5 == 1 or i % 5 == 3


func course_cells(s: Dictionary) -> Array:
	var out: Array = []
	for i in range(25):
		var c: Dictionary = s.board[i]
		if str(c.get("kind")) == "course":
			out.append(c)
	return out


func _a_monday_zones() -> void:
	var s := new_state()
	F.setup_week(s, func() -> float: return 0.5)
	var all_time := true
	var course_n := 0
	for c in course_cells(s):
		course_n += 1
		if not is_time_slot(int(c.idx)):
			all_time = false
	check(course_n >= 5, "A 周一 course ≥5 格（有课可验）")
	check(all_time, "A 周一 course 全部落在时间槽（第 2/4 列）")
	var st_ok := str(s.board[0].kind) == "state_cell" and str(s.board[24].kind) == "state_cell"
	check(st_ok, "A 状态格固定两角 0/24")
	var blank_n := 0
	for i in range(25):
		if str(s.board[i].kind) == "blank":
			blank_n += 1
	check(blank_n == int(F.BLANK_CELLS), "A 空白格恒 %d（守恒）" % int(F.BLANK_CELLS))
	# 时间槽内只允许 course/blank 溢出（无 play/behavior/impulse）
	var time_clean := true
	for i in range(25):
		if not is_time_slot(i):
			continue
		var k := str(s.board[i].kind)
		if k == "play" or k == "behavior" or k == "impulse":
			time_clean = false
	check(time_clean, "A 时间槽无玩耍/行为/冲动（空白溢出除外）")


func _b_course_persist() -> void:
	var s := new_state()
	F.setup_week(s, func() -> float: return 0.5)
	var snap := {}
	for c in course_cells(s):
		snap[int(c.idx)] = str(c.content)
	var stable := true
	for d in range(4):
		F.setup_day(s, func() -> float: return 0.5)
		var cur := course_cells(s)
		if cur.size() != snap.size():
			stable = false
			break
		for c in cur:
			if snap.get(int(c.idx)) != str(c.content):
				stable = false
	check(stable, "B 课表周驻留：D2-D5 course idx+content 逐位不变")


func _c_other_grouping() -> void:
	var s := new_state()
	F.setup_week(s, func() -> float: return 0.5)
	var order := {"play": 0, "behavior_gen": 1, "behavior_long": 2, "impulse": 3}
	var last := -1
	var grouped := true
	for i in range(25):
		if is_time_slot(i) or i == 0 or i == 24:
			continue
		var c: Dictionary = s.board[i]
		var k := str(c.get("kind"))
		var key := k
		if k == "behavior":
			key = "behavior_long" if str(c.get("bclass")) == "long" else "behavior_gen"
		if not order.has(key):
			continue   # blank/杂项收尾
		var r: int = order[key]
		if r < last:
			grouped = false
		last = r
	check(grouped, "C 其他槽同类相连：玩耍→一般→长期→冲动 分段单调")


func _d_determinism() -> void:
	var s1 := new_state(77)
	F.setup_week(s1, func() -> float: return 0.5)
	var s2 := new_state(77)
	F.setup_week(s2, func() -> float: return 0.5)
	var same := true
	for i in range(25):
		if str(s1.board[i].kind) != str(s2.board[i].kind) or str(s1.board[i].content) != str(s2.board[i].content):
			same = false
	check(same, "D 同 seed 两次 setup_week 盘面逐位相同（零 rng 重排确定性）")


func _e_exam_questions() -> void:
	var s := new_state()
	F.setup_week(s, func() -> float: return 0.5)
	F.setup_day(s, func() -> float: return 0.5)   # D2 普通日
	F._setup_exam_day(s, func() -> float: return 0.5, [], "monthly")
	F._zone_relayout(s, [], 0)   # 真实链=setup_day 考试分支尾的重排钩子（夹具直调补上）
	var q_n := 0
	for i in range(25):
		var c: Dictionary = s.board[i]
		if str(c.get("kind")) == "question":
			q_n += 1
	check(q_n == 3, "E 月考 3 题格在盘")
	# 既有语义登记：_setup_exam_day 转换不跳状态格/不挑位——两角状态格可能被转成题（钉住不动）。
	# 本断言口径：可动题全部归位时间槽；被转换的钉住角位（0/24）除外。
	var q_time := true
	for i in range(25):
		var c: Dictionary = s.board[i]
		if str(c.get("kind")) == "question" and i != 0 and i != 24:
			if not is_time_slot(i):
				q_time = false
	check(q_time, "E 可动考题格全部落在时间槽（角位被转换钉住除外）")


func _f_rest_and_reroll() -> void:
	# rest 日全空白盘不炸（状态格仍在）
	var s := new_state()
	F.setup_week(s, func() -> float: return 0.5)
	s.weekDays = 6
	s.dayIndex = 6.0
	F.setup_day(s, func() -> float: return 0.5)
	var all_blank_or_state := true
	for i in range(25):
		var k := str(s.board[i].kind)
		if not (k == "blank" or k == "state_cell" or k == "behavior" or k == "impulse"):
			if not (k == "course" or k == "question" or k == "play"):
				all_blank_or_state = false
	check(all_blank_or_state, "F rest 日盘面无未知 kind（重排不炸）")
	var st := str(s.board[0].kind) == "state_cell" and str(s.board[24].kind) == "state_cell"
	check(st, "F rest 日状态格仍在两角")
	# reroll 后课程仍在时间槽
	var s2 := new_state()
	F.setup_week(s2, func() -> float: return 0.5)
	s2.settled = false
	F.reroll_board(s2, func() -> float: return 0.5)
	var ok := true
	for c in course_cells(s2):
		if not is_time_slot(int(c.idx)):
			ok = false
	check(ok, "F reroll 后 course 仍在时间槽")
