extends SceneTree
## V14 T1 公式显示验收（headless）：
##   Godot --headless --path godot --script res://tools/verify_formula_fmt.gd
## 覆盖（试玩反馈「全是说明和公式、小数点后两位、看不出重点」）：
##   §A fmt_i 显示整数 helper（内部浮点不动，显示层四舍五入整数）
##   §B 考试逐题主行：心算整数两栏「基础 ± 加成 = 得分 分」无小数点；完整乘区链收进 line.detail/answer.detail（点开详看层）
##   §C 日结行：课时/自习/吸收主行整数无小数点；乘区链在 detail
##   §D 方法卡短文案回退：short 缺省时取 desc 首行（五级阶梯收详情层）
##   §E 规则页公式节简版文案守卫（源码级：第三节「基础 + 邻接行为加成」/第九节「= 得分」）
## 数值守恒护栏：数值断言仍由 verify_day_v13 / verify_exam_b_v13 把守（本脚本只看显示层）。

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

	_a_fmt_i()
	_b_exam_lines()
	_c_daily_lines()
	_d_method_short()
	_e_rules_source()

	print("")
	print("==== V14 T1 公式显示验收: %d PASS / %d FAIL ====" % [pass_n, fail_n])
	quit(1 if fail_n > 0 else 0)


func check(cond: bool, label: String) -> void:
	if cond:
		pass_n += 1
		print("PASS  %s" % label)
	else:
		fail_n += 1
		print("FAIL  %s" % label)


# ---- §A fmt_i ----
func _a_fmt_i() -> void:
	check(F.fmt_i(2.6) == "3", "A fmt_i(2.6)=3（js_round 四舍五入）")
	check(F.fmt_i(2.4) == "2", "A fmt_i(2.4)=2")
	check(F.fmt_i(0.0) == "0", "A fmt_i(0)=0")
	check("." not in F.fmt_i(123.456), "A fmt_i 无小数点")
	check(F.to_fixed(2.6, 2) == "2.60", "A to_fixed 原样保留（内部精度不动）")


# ---- §B 考试逐题主行/详情层 ----
# 夹具对齐 verify_exam_b_v13：3 题格（6/7/8 基础题）final 三科
func _exam_state() -> Dictionary:
	var rng := func() -> float: return 0.5
	var cr: Dictionary = F.create_run(F.default_meta(), rng)
	var s: Dictionary = cr.state
	if s.phase == "story":
		F.begin_life(s, rng)
	s.logic = 40.0
	s.phase = "exam"
	s.examType = "final"
	s.examSubjects = ["chinese", "math", "english"]
	s.examFull = 900.0
	s.examPerDay = []
	s.exam = {"sprintSubject": null, "sprintMult": 1.1, "examType": "final", "subjects": ["chinese", "math", "english"],
		"scores": {"chinese": 0.0, "math": 0.0, "english": 0.0}, "full": {"chinese": false, "math": false, "english": false},
		"answered": 0.0, "finished": false, "total": 0.0, "rawTotal": 0.0,
		"rawBySubject": {"chinese": 0.0, "math": 0.0, "english": 0.0}, "pool": [], "solvedQids": {}}
	s.board = []
	for i in range(25):
		s.board.append({"idx": i, "r": i / 5, "c": i % 5, "kind": "empty", "bclass": null, "content": null, "behavior": null, "method": null, "replacedBy": null, "question": null, "absorb": null})
	for qi in [6, 7, 8]:
		var q: Dictionary = {"id": "basic%d" % qi, "name": "基础题", "base": 100.0, "simple": false, "hard": false, "calc": false, "subject": "chinese", "icon": "📝"}
		s.board[qi].kind = "question"
		s.board[qi].content = "chinese"
		s.board[qi].question = q
	return s


func _b_exam_lines() -> void:
	var s := _exam_state()
	var r: Dictionary = F.compute_exam_round(s, func() -> float: return 0.0)
	var answers: Array = r.get("answers", [])
	check(answers.size() == 3, "B 逐题 answers 3 条")
	var all_detail := true
	for a in answers:
		var d := str(a.get("detail", ""))
		if d == "" or (not ("×" in d)) or (not ("分" in d)):
			all_detail = false
	check(all_detail, "B answer.detail 全带完整乘区链（×与分齐）")

	var q_lines: Array = []
	for l in r.get("lines", []):
		var ld: Dictionary = l
		if str(ld.get("type")) == "course" and ld.has("cellIdx"):
			q_lines.append(ld)
	check(q_lines.size() == 3, "B 逐题主行 3 条")
	var no_dot := true
	var has_eq := true
	var line_detail := true
	for l in q_lines:
		var t := str(l.get("text", ""))
		if "." in t:
			no_dot = false
		if (not ("=" in t)) or (not ("分" in t)):
			has_eq = false
		if str(l.get("detail", "")) == "":
			line_detail = false
	check(no_dot, "B 逐题主行无小数点（基础 ± 加成 = 得分）")
	check(has_eq, "B 主行含心算算式（= 与 分）")
	check(line_detail, "B line.detail 非空（点开详看层挂上）")

	# 初一主行不附关键乘数（分层：junior_y1/y2 纯加减）
	var no_paren := true
	for l in q_lines:
		if "（" in str(l.get("text", "")):
			no_paren = false
	check(no_paren, "B 初一主行不附关键乘数（分层：初一初二纯加减）")

	# 跳过题主行同样无小数
	var s2 := _exam_state()
	s2.board[7].behavior = {"uid": "bs", "id": "skip", "tier": 1.0}
	s2.board[7].kind = "behavior"
	s2.board[7].bclass = "gen"
	var r2: Dictionary = F.compute_exam_round(s2, func() -> float: return 0.0)
	var skip_clean := false
	for l in r2.get("lines", []):
		var ld: Dictionary = l
		if str(ld.get("type")) == "behavior" and "跳过" in str(ld.get("text", "")):
			skip_clean = "." not in str(ld.get("text", ""))
	check(skip_clean, "B 跳过题主行无小数")


# ---- §C 日结行 ----
func _c_daily_lines() -> void:
	var rng := func() -> float: return 0.5
	var cr: Dictionary = F.create_run(F.default_meta(), rng)
	var s: Dictionary = cr.state
	if s.phase == "story":
		F.begin_life(s, rng)
	var r: Dictionary = F.settle_day(s, rng)
	check(bool(r.get("ok")), "C D1 天结 ok")
	var lines: Array = (r.get("summary", {}) as Dictionary).get("lines", [])
	var course_n := 0
	var no_dot := true
	var detail_ok := true
	for l in lines:
		var ld: Dictionary = l
		var ty := str(ld.get("type"))
		if ty == "course" and not ld.has("cellIdx"):
			course_n += 1
			if "." in str(ld.get("text", "")):
				no_dot = false
		if ty == "absorb":
			if "." in str(ld.get("text", "")) or str(ld.get("detail", "")) == "":
				detail_ok = false
	check(course_n >= 1, "C 日结课时行 ≥1 条（有内容可查）")
	check(no_dot, "C 课时/自习主行无小数点")
	check(detail_ok, "C 吸收行主行整数+detail 挂上")


# ---- §D 方法卡短文案回退 ----
func _d_method_short() -> void:
	var all_ok := true
	var n := 0
	for mid in F.METHOD_ORDER:
		var md: Dictionary = F.METHODS.get(mid, {})
		var short_txt := str(md.get("short", ""))
		if short_txt.is_empty():
			short_txt = str(md.get("desc", "")).get_slice("\n", 0)
		if short_txt.strip_edges() == "":
			all_ok = false
		n += 1
	check(all_ok and n >= 18, "C 方法 %d 条短文案全非空（short/回退 desc 首行）" % n)


# ---- §E 规则页简版公式文案守卫（源码级；UI 全文渲染由 fixexamui §F/阶段收口覆盖） ----
func _e_rules_source() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/ui/rules_builder.gd")
	check("基础 + 邻接行为加成" in src, "E 规则页三节简版整数加减文案在")
	check("（详）完整公式" in src, "E 规则页三节完整公式降为详行")
	check("= 得分" in src, "E 规则页九节两栏算式口径在")
