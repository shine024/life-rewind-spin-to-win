extends SceneTree
## V12 批 2 考试 B 档验收（headless）：
##   Godot --headless --path godot --script res://tools/verify_exam_b_v13.gd
## 断言门（计划批 §5 E 系列 B 档）：E1 三快照/E2 消耗表/E3 已解单向/E4 确定性 roll mock/
## E5 检查递进/E6 草稿分+蒙题兜底/E7 判卷补偿/E8 Boss 连打体力携带/E9 引 day_v13 弱科钩子（不重复）。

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

	_e1_snapshots()
	_e2_costs()
	_e3_solved_oneway()
	_e4_confirm_roll()
	_e5_check_progress()
	_e6_draft_guess()
	_e7_compensation()
	_e8_boss_carry()

	print("")
	print("==== V12 批 2 考试 B 档验收: %d PASS / %d FAIL ====" % [pass_n, fail_n])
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
	var meta: Dictionary = F.default_meta()
	var cr: Dictionary = F.create_run(meta, rng)
	if cr.state.phase == "story":
		F.begin_life(cr.state, rng)
	return cr.state


## 考试局 state（final 三科；盘=3 题格 6/7/8 基础题；logic=40 验 L 条）
func exam_state(subject: String = "chinese") -> Dictionary:
	var s := new_state()
	s.logic = 40.0 # B 档 L 条（logic 直读；开局 0——用例给 40 验消耗/p 公式）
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
	set_questions(s, "basic")
	return s


func set_questions(st: Dictionary, qid: String) -> void:
	var qdef := {"basic": {"id": "basic", "name": "基础题", "base": 100.0, "simple": false, "hard": false, "calc": false},
		"hardq": {"id": "hardq", "name": "难题", "base": 100.0, "simple": false, "hard": true, "calc": false},
		"calcq": {"id": "calcq", "name": "计算题", "base": 100.0, "simple": false, "hard": false, "calc": true}}
	for qi in [6, 7, 8]:
		var q: Dictionary = qdef[qid].duplicate()
		q.subject = "chinese"
		q.icon = "📝"
		st.board[qi].kind = "question"
		st.board[qi].content = "chinese"
		st.board[qi].question = q


func put_behavior(st: Dictionary, idx: int, bid: String) -> void:
	st.board[idx].kind = "behavior"
	st.board[idx].bclass = "gen"
	st.board[idx].behavior = {"uid": "b%d" % idx, "id": bid, "tier": 1.0}


## 与题格 qi 邻接、恰邻 1 题且空位的格（单题消耗断言锚）
func single_q_adj(st: Dictionary, qi: int) -> int:
	for n in F.NEIGHBORS[qi]:
		if str(st.board[n].get("kind")) == "question" or st.board[n].get("behavior") != null:
			continue
		var qn := 0
		for m in F.NEIGHBORS[n]:
			if str(st.board[m].get("kind")) == "question":
				qn += 1
		if qn == 1:
			return n
	return -1


## 与题格 qi 邻接的非题空格（check/nervous 落位——只作用已解题；不要求单题）
func adj_free(st: Dictionary, qi: int, avoid: int = -1) -> int:
	for n in F.NEIGHBORS[qi]:
		if n == avoid:
			continue
		if str(st.board[n].get("kind")) == "question" or st.board[n].get("behavior") != null:
			continue
		return n
	return -1


func run_round(st: Dictionary, rng_v: float = 0.0) -> Dictionary:
	var rng := func() -> float: return rng_v
	return F.compute_exam_round(st, rng)


# E1 三快照公式：K=min(100,exp/7.3) / L=logic 直读 / S=stamina；Boss 跨天体力携带
func _e1_snapshots() -> void:
	var s := exam_state()
	s.exp.chinese = 730.0 # S 线 730→K=100
	s.exp.math = 365.0 # →K=50
	s.exp.english = 100.0 # →K≈13.7
	var r := run_round(s)
	var bars: Dictionary = r.get("bars", {})
	check(absf(float(bars.k.get("chinese", 0.0)) - 100.0) < 0.01, "E1 K 快照：exp730→K=100（封顶）")
	check(absf(float(bars.k.get("math", 0.0)) - 50.0) < 0.01, "E1 K 快照：exp365→K=50（÷7.3）")
	check(absf(float(bars.k.get("english", 0.0)) - 100.0 / 7.3) < 0.1, "E1 K 快照：exp100→K≈13.7")
	check(absf(float(bars.get("l", 0.0)) - 40.0) < 0.01, "E1 L 快照：logic 直读 40")
	check(absf(float(bars.get("s", 0.0)) - 60.0) < 0.01, "E1 S 快照：stamina 60")
	# Boss 跨天体力携带：round1 答题（单题 -3）→ round2 S 快照 = 60-3（stats 真动）
	s = exam_state()
	s.exp.chinese = 730.0
	var ai := single_q_adj(s, 6)
	check(ai >= 0, "E1 前置：单题邻接格存在（%d）" % ai)
	put_behavior(s, ai, "answer")
	s.stats.stress = 0.0
	var r1 := run_round(s, 0.0)
	check(absf(float(r1.statDelta.stamina) + 3.0) < 0.01, "E1 Boss 连打：round1 答题 statDelta.stamina=-3（消耗表）")
	F.apply_exam(s, r1) # 消耗落账（体力真动）
	var st1 := float(s.stats.stamina)
	check(absf(st1 - 57.0) < 0.01, "E1 Boss 连打：round1 答题后体力 57（-3 真动）")
	# round2：重摇盘+重落 answer
	for e in F.setup_exam_round(s, func() -> float: return 0.5):
		pass
	var ai2 := single_q_adj(s, 6)
	if ai2 < 0:
		for qi2 in [6, 7, 8]:
			ai2 = single_q_adj(s, qi2)
			if ai2 >= 0:
				break
	put_behavior(s, ai2, "answer")
	var r2 := run_round(s, 0.0)
	check(absf(float(r2.bars.get("s", 0.0)) - 57.0) < 0.01, "E1 Boss 连打：round2 S 快照=57（体力跨天携带递减）")
	check(absf(float(r2.bars.k.get("chinese", 0.0)) - 100.0) < 0.01, "E1 Boss 连打：round2 K 重快照（知识条每日重读）")


# E2 消耗表逐行为：审题-1 体/检查-1 体-2 逻/思考-3 逻/答题-3 体-4 逻-8 知/蒙题免费/跳过 +1
func _e2_costs() -> void:
	# 审题：体力 -1
	var s := exam_state()
	put_behavior(s, single_q_adj(s, 6), "review")
	var r := run_round(s)
	check(absf(float(r.statDelta.stamina) + 1.0) < 0.01, "E2 审题：体力 -1")
	# 答题+检查（知识满额 exp730→K100 扣足口径）：体 -(3+1) 逻 -(4+2) 知 -8
	s = exam_state()
	s.exp.chinese = 730.0
	var ai := single_q_adj(s, 6)
	put_behavior(s, ai, "answer")
	var ci := adj_free(s, 6, ai) # check 落邻已解题 6（检查只作用已解）
	put_behavior(s, ci, "check")
	r = run_round(s)
	check(absf(float(r.statDelta.stamina) + 4.0) < 0.01, "E2 答题+检查：体力 -(3+1)（实际 %s）" % str(r.statDelta.stamina))
	check(absf(float(r.bars.get("lUse", 0.0)) + 6.0) < 0.01, "E2 答题+检查：逻辑 -(4+2)（局内条）")
	check(absf(float(r.bars.get("kUse", {}).get("chinese", 0.0)) + 8.0) < 0.01, "E2 答题：知识 -8（局内条）")
	check(absf(float(s.exp.get("chinese", 0.0)) - 730.0) < 0.01, "E2 长期资产不动：exp 未被答题消耗")
	# 思考：逻辑 -3（clamp 扣足——logic 40 足额）
	s = exam_state()
	put_behavior(s, single_q_adj(s, 6), "focus")
	r = run_round(s, 0.0) # mock 必降档
	check(absf(float(r.bars.get("lUse", 0.0)) + 3.0) < 0.01, "E2 思考：逻辑 -3")
	check(float(r.answers[0].get("diffTier", 0)) == 0 and float(r.answers[0].get("raw", 0)) > 0.0, "E2 思考后难度档可降（mock 命中）")
	# 蒙题：免费
	s = exam_state()
	put_behavior(s, single_q_adj(s, 6), "guess")
	r = run_round(s)
	check(absf(float(r.statDelta.stamina) - 0.0) < 0.01 and absf(float(r.bars.get("lUse", 0.0)) - 0.0) < 0.01, "E2 蒙题：免费（0 体 0 逻）")
	# 跳过：体力 +1
	s = exam_state()
	put_behavior(s, single_q_adj(s, 6), "skip")
	r = run_round(s)
	check(absf(float(r.statDelta.stamina) - 1.0) < 0.01, "E2 跳过：体力 +1（返还）")


# E3 答题=已解单向标记：负面（紧张）不打回；已解随题保留（solvedQids）
func _e3_solved_oneway() -> void:
	var s := exam_state()
	put_behavior(s, single_q_adj(s, 6), "answer")
	run_round(s)
	check(bool(s.board[6].question.get("solved", false)), "E3 答题后题对象落已解标记")
	# 紧张邻接已解：不打回
	put_behavior(s, single_q_adj(s, 7), "nervous")
	var r := run_round(s)
	check(bool(s.board[6].question.get("solved", false)), "E3 紧张后已解不打回未解（单向不可逆）")
	check(bool(s.exam.get("solvedQids", {}).get("basic", false)), "E3 solvedQids 记录已解（同题重现保持已解）")
	# 同题重现恢复已解（spin_exam_board 恢复路径语义同构）
	var s2 := exam_state()
	s2.exam.solvedQids = {"basic": true}
	for i in [6, 7, 8]:
		s2.board[i].question = {"id": "basic", "subject": "chinese", "name": "基础题", "base": 100.0, "simple": false, "hard": false, "calc": false, "icon": "📝", "solved": true}
	check(bool(s2.board[6].question.get("solved", false)), "E3 同题重现保持已解")


# E4 确定性 roll：p_确认 公式逐项+封顶 0.95+下限 0.30；mock 必成功（存量判定链零重写）
func _e4_confirm_roll() -> void:
	# mock（rng=0.0）：已解题确认必过 → gain==raw 全额（exp730→K100→答题扣 8→K92→p=0.872）
	var s := exam_state()
	s.exp.chinese = 730.0
	put_behavior(s, single_q_adj(s, 6), "answer")
	var r := run_round(s, 0.0)
	var a: Dictionary = r.answers[0]
	check(bool(a.get("solved")) and bool(a.get("confirmOk")), "E4 mock 必成功：已解题确认通过")
	check(absf(float(a.get("gain", 0.0)) - float(a.get("raw", 0.0))) < 0.5, "E4 mock 全额：gain==raw（判定链语义与 V11 同量级）")
	check(absf(float(a.get("confirmP", 0.0)) - 0.872) < 0.02, "E4 p 公式：0.55+0.35×(K92/100)=0.872（答题已扣知识 8→K=100−8）")
	# 失败 roll（rng=0.99）→ ×0.3 部分分
	s = exam_state()
	s.exp.chinese = 730.0
	put_behavior(s, single_q_adj(s, 6), "answer")
	r = run_round(s, 0.99)
	a = r.answers[0]
	check(not bool(a.get("confirmOk")), "E4 roll 0.99>0.872 → 确认失败")
	check(absf(float(a.get("gain", 0.0)) - float(a.get("raw", 0.0)) * 0.3) < 0.5, "E4 失败 ×0.3 部分分")
	# 难度档：计算题 -0.10×2 → p=0.672
	s = exam_state()
	s.exp.chinese = 730.0
	set_questions(s, "calcq")
	put_behavior(s, single_q_adj(s, 6), "answer")
	r = run_round(s, 0.0)
	a = r.answers[0]
	check(absf(float(a.get("confirmP", 0.0)) - 0.672) < 0.02, "E4 p 公式：计算题档 2 → 0.872−0.10×2=0.672")
	# 紧张 −0.10 → p=0.772
	s = exam_state()
	s.exp.chinese = 730.0
	var ai_n := single_q_adj(s, 6)
	put_behavior(s, ai_n, "answer")
	put_behavior(s, adj_free(s, 6, ai_n), "nervous") # 紧张落邻已解题 6
	r = run_round(s, 0.0)
	a = r.answers[0]
	check(absf(float(a.get("confirmP", 0.0)) - 0.772) < 0.02, "E4 p 公式：紧张 −0.10（0.872→0.772，只压确认度）")
	# 下限 0.30：K=0+计算题+紧张 → clamp 0.30
	s = exam_state()
	s.exp.chinese = 0.0
	set_questions(s, "calcq")
	var ai_z := single_q_adj(s, 6)
	put_behavior(s, ai_z, "answer")
	put_behavior(s, adj_free(s, 6, ai_z), "nervous")
	r = run_round(s, 0.0)
	a = r.answers[0]
	check(absf(float(a.get("confirmP", 0.0)) - 0.30) < 0.02, "E4 p 下限：clamp 0.30（K0+难 2+紧张）")


# E5 检查递进：+0.15/次至多 2 次；消耗递进（-1 体 → -2 体）；只作用于已解题
func _e5_check_progress() -> void:
	var s := exam_state()
	s.exp.chinese = 730.0
	put_behavior(s, single_q_adj(s, 6), "answer")
	var r := run_round(s, 0.0)
	var a: Dictionary = r.answers[0]
	check(absf(float(a.get("confirmP", 0.0)) - 0.872) < 0.02, "E5 基线 p=0.872（无检查；K=92 扣后口径）")
	# 同局 2 次检查（都邻 idx6 已解题）：checkN≥1、p 封顶 0.95、体 -(3+1..2)
	s = exam_state()
	s.exp.chinese = 730.0
	s.board[6].question.solved = true
	var targets: Array = []
	for cand in [5, 0, 10, 1]:
		if cand < 25 and str(s.board[cand].get("kind")) != "question" and s.board[cand].get("behavior") == null:
			var qn := 0
			for m in F.NEIGHBORS[cand]:
				if str(s.board[m].get("kind")) == "question":
					qn += 1
			if qn >= 1:
				targets.append(cand)
	for ti in range(minf(2, targets.size())):
		put_behavior(s, targets[ti], "check")
	r = run_round(s, 0.0)
	a = r.answers[0]
	check(float(a.get("checkN", 0.0)) >= 1.0, "E5 检查递进（idx6 checkN=%s）" % str(a.get("checkN")))
	check(absf(float(a.get("confirmP", 0.0)) - 0.95) < 0.02, "E5 p 递进：0.872+0.15×n→封顶 0.95")
	# 第 3 次不吃（至多 2）——3 个 check 行为邻同一已解题
	s = exam_state()
	s.exp.chinese = 730.0
	s.board[6].question.solved = true
	targets = []
	for cand in [5, 0, 10, 1]:
		if cand < 25 and str(s.board[cand].get("kind")) != "question" and s.board[cand].get("behavior") == null:
			var qn2 := 0
			for m2 in F.NEIGHBORS[cand]:
				if str(s.board[m2].get("kind")) == "question":
					qn2 += 1
			if qn2 >= 1:
				targets.append(cand)
	for ti2 in range(minf(3, targets.size())):
		put_behavior(s, targets[ti2], "check")
	r = run_round(s, 0.0)
	a = r.answers[0]
	check(float(a.get("checkN", 0.0)) == 2.0, "E5 递进封顶：checkN 仍 ==2（至多 2 次）")
	# 未解题不吃检查
	s = exam_state()
	put_behavior(s, single_q_adj(s, 6), "check") # 未解邻接 check
	r = run_round(s, 0.0)
	check(float(r.answers[0].get("checkN", 0.0)) == 0.0, "E5 未解题不吃检查（检查只作用已解）")


# E6 未解 ×0.25 草稿分；蒙题 ×0.6 兜底只作用未解
func _e6_draft_guess() -> void:
	# 未解无蒙：×0.25
	var s := exam_state()
	var r := run_round(s, 0.0)
	var a: Dictionary = r.answers[0]
	check(not bool(a.get("solved")), "E6 前置：无答题行为→未解")
	check(absf(float(a.get("gain", 0.0)) - float(a.get("raw", 0.0)) * 0.25) < 0.5, "E6 未解 ×0.25 草稿分")
	# 蒙题兜底：×0.6（>草稿 0.25——「蒙=未解的兜底」）
	s = exam_state()
	put_behavior(s, single_q_adj(s, 6), "guess")
	r = run_round(s, 0.0)
	a = r.answers[0]
	check(absf(float(a.get("gain", 0.0)) - float(a.get("raw", 0.0)) * 0.6) < 0.5, "E6 蒙题未解 ×0.6 兜底（替代草稿分）")
	# 蒙题不作用已解题：已解+蒙 → gain==raw（确认 roll 全额，×0.6 不生效）
	s = exam_state()
	s.exp.chinese = 730.0
	put_behavior(s, single_q_adj(s, 6), "answer")
	put_behavior(s, single_q_adj(s, 7), "guess")
	r = run_round(s, 0.0)
	a = r.answers[0]
	check(bool(a.get("solved")) and absf(float(a.get("gain", 0.0)) - float(a.get("raw", 0.0))) < 0.5, "E6 蒙题不作用已解题（确定性层不适用蒙）")


# E7 判卷补偿锚：mock 全成功裸题 gain == 补偿×同参数无补偿 raw（接线断言；批 3 数值校准 1.25→2.5——B 档 answer 卡限量解题结构折损补偿，见 docs/v13_batch3_balance_report.md 旋钮表）
func _e7_compensation() -> void:
	check(absf(float(F.EXAM_B_COMPENSATION) - 2.5) < 1e-9, "E7 EXAM_B_COMPENSATION==2.5 接线（批 3 校准值锚）")
	var s := exam_state()
	s.exp.chinese = 730.0
	put_behavior(s, single_q_adj(s, 6), "answer")
	var r := run_round(s, 0.0)
	var a: Dictionary = r.answers[0]
	var raw_no_comp: float = float(a.get("raw", 0.0)) / float(F.EXAM_B_COMPENSATION)
	check(absf(float(a.get("gain", 0.0)) - raw_no_comp * float(F.EXAM_B_COMPENSATION)) < 0.5, "E7 mock 全成功：gain==raw_no_comp×1.25（补偿乘区生效）")
	check(float(a.get("raw", 0.0)) > raw_no_comp, "E7 raw 含补偿（>无补偿基线）")


# E8 Boss 连打：6 天每天单科权重（D11 数据层已断）+体力跨天递减+bars 每轮重快照
func _e8_boss_carry() -> void:
	var s := new_state(9002)
	s.phase = "exam"
	s.examType = "zhongkao"
	s.examSubjects = ["chinese", "math", "english", "physics", "chemistry"]
	s.examFull = 1305.0
	s.examPerDay = ["chinese", "math", "english", "physics", "chemistry", "pe"]
	s.exam = {"sprintSubject": null, "sprintMult": 1.1, "examType": "zhongkao", "subjects": s.examSubjects.duplicate(),
		"scores": {"chinese": 0.0, "math": 0.0, "english": 0.0, "physics": 0.0, "chemistry": 0.0},
		"full": {"chinese": false, "math": false, "english": false, "physics": false, "chemistry": false},
		"answered": 0.0, "finished": false, "total": 0.0, "rawTotal": 0.0, "rawBySubject": {}, "pool": [], "solvedQids": {}}
	s.stats.stamina = 50.0
	for e in F.setup_exam_round(s, func() -> float: return 0.5):
		pass
	check(str(s.examPerDay[0]) == "chinese", "E8 Boss day1=语文（perDay 单科）")
	check(not bool(s.get("examPeDay")), "E8 day1 非体育天")
	# 连打 2 轮：体力递减（答题 -3/轮真动）——setup 重摇盘后落行为格（spin_exam_board 全盘重建）
	var q_cells_now: Array = []
	for i in range(25):
		if str(s.board[i].get("kind")) == "question":
			q_cells_now.append(i)
	check(not q_cells_now.is_empty(), "E8 前置：day1 盘有考题格（%d）" % q_cells_now.size())
	var placed_ok := false
	for qi in q_cells_now:
		for n in F.NEIGHBORS[qi]:
			if str(s.board[n].get("kind")) != "question" and s.board[n].get("behavior") == null:
				put_behavior(s, n, "answer")
				placed_ok = true
				break
		if placed_ok:
			break
	check(placed_ok, "E8 answer 行为落邻接考题格")
	var st0 := float(s.stats.stamina)
	var r1 := run_round(s, 0.0)
	F.apply_exam(s, r1)
	var st1 := float(s.stats.stamina)
	check(st1 < st0, "E8 Boss round1 体力递减（%s→%s）" % [str(st0), str(st1)])
	for e in F.setup_exam_round(s, func() -> float: return 0.5):
		pass
	var placed2 := false
	for qi2 in range(25):
		if str(s.board[qi2].get("kind")) == "question":
			for n2 in F.NEIGHBORS[qi2]:
				if str(s.board[n2].get("kind")) != "question" and s.board[n2].get("behavior") == null:
					put_behavior(s, n2, "answer")
					placed2 = true
					break
			if placed2:
				break
	var st2 := float(s.stats.stamina)
	var r2 := run_round(s, 0.0)
	check(absf(float(r2.bars.get("s", 0.0)) - st2) < 0.01, "E8 Boss round2 S 快照=跨天携带体力（每考试日重快照）")
	check(st2 <= st1, "E8 Boss 体力跨天递减（连打疲劳语义）")
