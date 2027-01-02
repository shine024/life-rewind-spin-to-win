extends SceneTree
## V16 sim_v2 — §5.1 体验门指标(切片版:3 学期局;2000 局×2 策略)
##   Godot --headless --path godot -s res://tools/sim_v2.gd [-- N 局]
## 策略:random=全随机选;smart=围绕方法构筑的启发式(门/商店/事件/习惯)
## 输出:§5.1 八指标对照门限 + JSON 落 ui_review/v2_sim_log.json

var E = null
var RNGS = null

func _initialize() -> void:
	E = load("res://scripts/engine_v2.gd")
	RNGS = load("res://scripts/rng.gd")
	var n := 2000
	for i in OS.get_cmdline_user_args().size():
		if OS.get_cmdline_user_args()[i] == "--" and i + 1 < OS.get_cmdline_user_args().size():
			pass
	var uargs := OS.get_cmdline_user_args()
	if uargs.size() >= 2 and uargs[0] == "--":
		n = int(uargs[1])
	elif uargs.size() >= 1 and uargs[0].is_valid_int():
		n = int(uargs[0])
	var t0 := Time.get_ticks_msec()
	var res_random := _run_batch(n, "random")
	var res_smart := _run_batch(n, "smart")
	var dt := Time.get_ticks_msec() - t0
	_report(n, res_random, res_smart, dt)
	quit(0)

func _mk(seed: int):
	var obj = RNGS.new(seed)
	return Callable(obj, "next")  # 调用方须持有 obj 引用

func _run_batch(n: int, policy: String) -> Dictionary:
	var out := {
		"games": 0, "month_pass": 0, "month_total": 0,
		"final_pass": 0, "final_total": 0, "retake_games": 0,
		"crash_sum": 0, "evolve_sum": 0, "solid_sum": 0,
		"big_cell_turns": 0, "total_turns": 0,
		"slice_done": 0, "burnout": 0, "points_sum": 0, "retakes_sum": 0,
	}
	for g in n:
		var s: Dictionary = E.new_state()
		var rng_obj = RNGS.new(100000 + g * 7919)  # 保活:Callable 弱引用
		var rng: Callable = Callable(rng_obj, "next")
		var turns := 0
		while not bool(s.get("game_over", false)) and turns < 2000:
			turns += 1
			var phase := str(s.get("phase", "week"))
			match phase:
				"week":
					var r: Dictionary = E.spin_week(s, rng)
					out.total_turns += 1
					if int(r.get("maxCell", 0)) >= 10:
						out.big_cell_turns += 1
					var rate := 0.30
					if rng.call() < rate:
						var ev: Dictionary = E.roll_event(s, rng)
						if not ev.is_empty():
							var oi := _pick_event(policy, s, ev, rng)
							E.resolve_event(s, ev, oi)
				"weekend":
					if bool(s.get("pendingTrackChoose", false)):
						E.resolve_track_choose(s, "science" if policy == "smart" else ("liberal" if rng.call() < 0.5 else "science"))
					_do_methods(policy, s)
					_do_gate(policy, s, rng)
					E.shop_offer(s, rng)
					_do_shop(policy, s, rng)
					if bool(s.get("examWeekend", false)):
						E.exam_weekend_done(s)
					else:
						E.finish_weekend(s)
				"exam":
					if (s.get("exam", {}) as Dictionary).is_empty():
						E.start_exam(s, rng)
					var exam: Dictionary = s.get("exam", {})
					if not bool(exam.get("finished", false)):
						for cid0 in (exam.get("hand", []) as Array).duplicate():
							var cell := _pick_card_cell(policy, s, str(cid0))
							if cell >= 0:
								E.exam_place_card(s, str(cid0), cell)
						E.exam_spin(s, rng)
				"exam_result":
					E.exam_next(s)
				_:
					break
		out.games += 1
		var cnt: Dictionary = s.get("counters", {})
		out.month_total += int(cnt.get("examPassMonth", 0)) + int(cnt.get("examFailMonth", 0))
		out.final_total += int(cnt.get("examPassFinal", 0)) + int(cnt.get("examFailFinal", 0))
		out.final_pass += int(cnt.get("examPassFinal", 0))
		out.month_pass += int(cnt.get("examPassMonth", 0))
		if int(cnt.get("retakes", 0)) > 0:
			out.retake_games += 1
		out.crash_sum += int(cnt.get("crashCount", 0))
		out.retakes_sum += int(cnt.get("retakes", 0))
		out.evolve_sum += int(cnt.get("evolveCount", 0))
		out.solid_sum += int(cnt.get("solidCount", 0))
		out.points_sum += int(s.get("points", 0))
		if str(s.get("game_over_reason", "")) == "slice_complete":
			out.slice_done += 1
		if str(s.get("game_over_reason", "")) == "burnout":
			out.burnout += 1
	# 修正:month_pass 已含在累计,去重
	return out

func _pick_event(policy: String, s: Dictionary, ev: Dictionary, rng) -> int:
	var opts: Array = ev.get("options", [])
	if policy == "random" or opts.is_empty():
		return int(float(rng.call()) * float(opts.size())) % maxi(1, opts.size())
	# smart:选「无 add_symbol(负向入场)」且 fxText 温和(不含「压力 +」「体力 −10」)的项;退化选 1
	for i in opts.size():
		var fx: Dictionary = (opts[i] as Dictionary).get("fx", {})
		var txt := str((opts[i] as Dictionary).get("fxText", ""))
		if not fx.has("add_symbol") and not txt.contains("压力 +") and not txt.contains("体力 −10"):
			return i
	return opts.size() - 1

func _do_methods(policy: String, s: Dictionary) -> void:
	var pend: Array = s.get("method_choice_pending", [])
	if (pend as Array).is_empty() or policy == "random":
		return
	for mid0 in pend.duplicate():
		var equipped: Array = s.get("methods_equipped", [])
		var uneq := ""
		if (equipped as Array).size() >= 4 and not (equipped as Array).has(str(mid0)):
			# 卸非核心(cuotiben/pomodoro 保;卸其余第一个),全核心则卸末位
			for eq0 in equipped:
				if str(eq0) != "cuotiben" and str(eq0) != "pomodoro":
					uneq = str(eq0)
					break
			if uneq == "":
				uneq = str(equipped[(equipped as Array).size() - 1])
		E.resolve_method_choice(s, str(mid0), uneq)

func _do_gate(policy: String, s: Dictionary, rng) -> void:
	var gates: Array = E.gate_options(s)
	var avail: Array = []
	for g in gates:
		if bool(g.get("available", false)):
			avail.append(g)
	if avail.is_empty():
		E.apply_gate_general(s)
		return
	if policy == "random":
		var g0: Dictionary = avail[int(float(rng.call()) * float(avail.size())) % avail.size()]
		_apply_gate(g0, s, rng)
		return
	# smart 启发式:压力>50→一般时间(保番茄钟 ×2 压力线);距考≤2→备考;正向习惯 progress≥2→习惯推;否则事件门
	var stats: Dictionary = s.get("stats", {})
	var pick: Dictionary = avail[avail.size() - 1]
	for g in avail:
		var gate := str(g.get("gate", ""))
		if int(stats.get("stress", 0)) > 45 and gate == "general":
			pick = g
			break
		if int(stats.get("stress", 0)) <= 45 and gate == "exam_prep":
			pick = g
			break
		if gate == "habit":
			var ok_h := false
			for h in g.get("habits", []):
				if str(h.get("kind", "")) == "evolve" and int(h.get("progress", 0)) >= 2:
					ok_h = true
			if ok_h:
				pick = g
				break
		if gate == "event":
			pick = g
	_apply_gate(pick, s, rng)

func _apply_gate(g: Dictionary, s: Dictionary, rng) -> void:
	var gate := str(g.get("gate", "general"))
	if gate == "habit":
		var hl: Array = g.get("habits", [])
		# smart:推 progress 最高的正向;负向戒
		var best: Dictionary = {}
		var best_score := -1
		for h in hl:
			var kind := str(h.get("kind", ""))
			var p := int(h.get("progress", 0))
			var score := (10 + p) if kind == "evolve" else (5 - p)
			if score > best_score:
				best_score = score
				best = h
		if best.is_empty():
			E.apply_gate_general(s)
			return
		E.apply_gate_habit(s, str(best.get("sid", "")), "push" if str(best.get("kind", "")) == "evolve" else "quit")
	elif gate == "event":
		s.event_gate_used = true
		var ev: Dictionary = E.roll_event(s, rng)
		if not ev.is_empty():
			E.resolve_event(s, ev, _pick_event("smart", s, ev, rng))
	elif gate == "exam_prep":
		E.apply_gate_exam_prep(s)
	else:
		E.apply_gate_general(s)

func _do_shop(policy: String, s: Dictionary, rng) -> void:
	var offer: Array = s.get("shop_offer", [])
	if (offer as Array).is_empty():
		E.shop_skip(s)
		return
	if policy == "random":
		var idx := int(float(rng.call()) * float((offer as Array).size() + 1))
		if idx >= (offer as Array).size():
			E.shop_skip(s)
		else:
			E.shop_pick(s, str(offer[idx]))
		return
	# smart:优先序(行为>课程补充>恢复);负向/诱惑不选
	var pref := ["notes", "handup", "morning", "homework", "selfstudy", "reading", "ballgame", "nap", "pe", "play"]
	for pid in pref:
		if (offer as Array).has(pid) and E.shop_pick(s, str(pid)):
			return
	# 退化:选第一个非负向
	for sid1 in offer:
		var info: Dictionary = E.sym(str(sid1))
		if str(info.get("type", "")) != "negative":
			if E.shop_pick(s, str(sid1)):
				return
	E.shop_skip(s)

func _pick_card_cell(policy: String, s: Dictionary, cid: String) -> int:
	var board: Array = s.get("board", [])
	# 跳过牌:清有符号格(删格收益)
	var cdef: Dictionary = (E._exam_data.get("cards", {}) as Dictionary).get(str(cid), {})
	if (cdef.get("fx", {}) as Dictionary).has("clearCell"):
		for i in board.size():
			if str(board[i]) != "" and not str(board[i]).begins_with("card_"):
				return i
		return -1
	# smart:审题/冲刺放考试科邻位;简化=找相邻多考试科的空格
	var best_cell := -1
	var best_adj := -1
	for i in board.size():
		if str(board[i]) != "":
			continue
		var adj := 0
		for nidx in E.neighbors(i):
			if nidx < board.size() and str(board[nidx]) != "" and E.is_course(str(board[nidx])):
				adj += 1
		if adj > best_adj:
			best_adj = adj
			best_cell = i
	return best_cell

func _report(n: int, r: Dictionary, sm: Dictionary, dt_ms: int) -> void:
	var lines: Array = []
	lines.append("=== sim_v2 §5.1(切片 3 学期局 ×%d/策略,耗时 %d s)===" % [n, dt_ms / 1000])
	var mp_r := float(r.month_pass) / maxf(1.0, float(r.month_total)) * 100.0
	var mp_s := float(sm.month_pass) / maxf(1.0, float(sm.month_total)) * 100.0
	var fp_r := float(r.final_pass) / maxf(1.0, float(r.final_total)) * 100.0
	var fp_s := float(sm.final_pass) / maxf(1.0, float(sm.final_total)) * 100.0
	var ret_r := float(r.retake_games) / float(n) * 100.0
	var ret_s := float(sm.retake_games) / float(n) * 100.0
	var crash_r := float(r.crash_sum) / float(n)
	var crash_s := float(sm.crash_sum) / float(n)
	var evo_r := float(r.evolve_sum) / float(n)
	var evo_s := float(sm.evolve_sum) / float(n)
	var sol_r := float(r.solid_sum) / float(n)
	var sol_s := float(sm.solid_sum) / float(n)
	var big_r := float(r.big_cell_turns) / maxf(1.0, float(r.total_turns)) * 100.0
	var big_s := float(sm.big_cell_turns) / maxf(1.0, float(sm.total_turns)) * 100.0
	lines.append("月考通过率      random=%.1f%% smart=%.1f%%   门 70±15" % [mp_r, mp_s])
	lines.append("期末通过率      random=%.1f%% smart=%.1f%%   门 70±15;smart−random≥15pp" % [fp_r, fp_s])
	lines.append("留级率(局)     random=%.1f%% smart=%.1f%%   门 5-15" % [ret_r, ret_s])
	var retr_r := float(r.retakes_sum) / float(n)
	var retr_s := float(sm.retakes_sum) / float(n)
	lines.append("留级次数/局    random=%.2f smart=%.2f   (次数口径=期末挂/局)" % [retr_r, retr_s])
	lines.append("崩溃均值/世     random=%.2f smart=%.2f   门 0.5-2" % [crash_r, crash_s])
	lines.append("习惯进化/世     random=%.2f smart=%.2f   门 3-8" % [evo_r, evo_s])
	lines.append("负向固化/世     random=%.2f smart=%.2f   门 0.5-3" % [sol_r, sol_s])
	lines.append("单转≥10 格占比  random=%.1f%% smart=%.1f%%   门 ≥30" % [big_r, big_s])
	lines.append("切片完成率      random=%.1f%% smart=%.1f%%  burnout r=%.1f%% s=%.1f%%" % [float(r.slice_done) / float(n) * 100.0, float(sm.slice_done) / float(n) * 100.0, float(r.burnout) / float(n) * 100.0, float(sm.burnout) / float(n) * 100.0])
	lines.append("积分均值        random=%.0f smart=%.0f" % [float(r.points_sum) / float(n), float(sm.points_sum) / float(n)])
	lines.append("决策/分钟:探针 v2_walk_log.json(实机口径,另出)")
	var txt := "\n".join(lines)
	print(txt)
	var f := FileAccess.open("res://ui_review/v2_sim_log.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"n": n, "random": r, "smart": sm, "report": txt}, "  "))
	f.close()
