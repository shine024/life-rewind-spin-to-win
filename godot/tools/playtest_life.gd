extends SceneTree
## V10 全随机盘面语义 · 自动深度试玩（B33 版扩展）：headless 多 seed × 双策略
## 命令（-- 后传 user args）：
##   默认（无参数）= 「ui smart 20261228,777,31337」B33 兼容口径
##   ui  <smart|random|reroll> <seed[,seed...]>   Game 手挂 + main.tscn 实例，UI 信号链照跑
##   sim <smart|random|reroll> <seed[,seed...]>   引擎级（parity.gd 同款策略），快，出逐学段曲线
##   probe                                        v2_ 盘外驱动权重/落位分布探针（可感知性度量）
##   Godot_v4.5.1-stable_win64_console.exe --headless --path godot --script res://tools/playtest_life.gd -- sim smart 20261228,777
## 策略：
##   smart  = 负向清除/选最优项/免费抽取必用/商城扩容+装备（同 parity smart；B27 随机落位制下手牌放置已死代码）
##   random = 各节点按 seed rng 随机（选卡/任务 80% 接/选科/选校）
##   reroll = smart 基础 + 每周免费重摇必用（重摇价值 A/B 对照）
## 输出行：
##   STAGE|seed|stageId|weeks|tier|total|sp|brain|stamina|mood|stress|eff|habitsN|negN|burnout|thinking|academic
##   LIFE|seed|结局名|lifeScore|周数|异常数|endingId|uniId|mindset
##   ANOM|seed|级别|描述；PROBE|...；末行 PLAYTEST_SUMMARY p0=...
## 退出码 1 = 出现 P0（guard 触发 / 未到结局 / 崩溃路径），0 = 无 P0。
## V10 语义注记（2026-12-29 核对 engine.gd）：
##   - 盘面 25 格 spin 期全随机落位（course/play/gen/long）；日常周无 empty 行为格，手牌链
##     （redraw_hand/place_hand_card/discard_hand_card）在 UI 层零调用——抽取=入池（考试周 land_behaviors 自动落盘）。
##   - Game.result_next() 已于 game.gd 定义（B33 T-1 记录过时），_pc_shot*.gd 可用。

const RngScript := preload("res://scripts/rng.gd")
const ConfigLoaderScript := preload("res://scripts/config_loader.gd")
const ParityScript := preload("res://scripts/parity.gd")

const DEFAULT_SEEDS: Array = [20261228, 777, 31337]
const TRACK_POOL3: Array = [
	["physics", "chemistry", "biology"], ["physics", "chemistry", "geography"], ["history", "politics", "geography"],
	["physics", "biology", "politics"], ["history", "geography", "chemistry"],
]

var G
var main: Control
var p0_happened := false
var mode := "ui"
var policy := "smart"
var seeds: Array = DEFAULT_SEEDS


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		mode = str(args[0])
	if mode == "probe":
		_run_probe()
		quit(0)
		return
	if mode != "ui" and mode != "sim":
		printerr("未知模式: %s（ui|sim|probe）" % mode)
		quit(2)
		return
	if args.size() >= 2:
		policy = str(args[1])
	if args.size() >= 3:
		seeds = []
		for t in str(args[2]).split(",", false):
			if int(t) > 0:
				seeds.append(int(t))
		if seeds.is_empty():
			seeds = DEFAULT_SEEDS
	if mode == "sim":
		var cfg := ConfigLoaderScript.new()
		var F = preload("res://scripts/engine.gd").new(cfg.files)
		for s in seeds:
			await _sim_one_life(F, int(s))
		print("PLAYTEST_SUMMARY p0=%s" % str(p0_happened))
		quit(1 if p0_happened else 0)
		return
	# ---- ui 模式（原 B33 驱动 + V10 扩展：免费抽取/考前冲刺/商城采购/随机策略）----
	var game_script := load("res://scripts/game.gd")
	var game := Node.new()
	game.set_script(game_script)
	game.name = "Game"
	root.add_child(game)
	await process_frame
	G = root.get_node("Game")
	var scene := load("res://scenes/main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await process_frame

	for i in range(seeds.size()):
		await _play_one_life(int(seeds[i]))

	print("PLAYTEST_SUMMARY p0=%s" % str(p0_happened))
	if p0_happened:
		quit(1)
	else:
		quit(0)


func _or0(v) -> float:
	return v if (v != null and v) else 0.0


func _health_check(s: Dictionary, logs: Array, where: String) -> void:
	if is_nan(float(s.get("sp", 0.0))):
		logs.append("P1 NaN：sp=%s @%s" % [str(s.get("sp")), where])
	if is_nan(float(s.get("round", 0.0))):
		logs.append("P1 NaN：round=%s @%s" % [str(s.get("round")), where])
	var st: Dictionary = s.get("stats") if s.get("stats") is Dictionary else {}
	for k in st.keys():
		if is_nan(float(st[k])):
			logs.append("P1 NaN：stats.%s=%s @%s" % [str(k), str(st[k]), where])


## 学段快照行（学段节奏/资源曲线数据点）
func _stage_line(seed_v: int, s: Dictionary, weeks: int) -> void:
	var r: Dictionary = s.get("result") if s.get("result") is Dictionary else {}
	var t: Dictionary = r.get("tier") if r.get("tier") is Dictionary else {}
	var st: Dictionary = s.get("stats") if s.get("stats") is Dictionary else {}
	print("STAGE|%d|%s|%d|%s|%s|%s|%s|%s|%s|%s|%s|%d|%d|%s|%s|%s" % [
		seed_v, str(s.get("stageId")), weeks,
		str(t.get("name", "-")), str(r.get("total", "-")), str(_or0(s.get("sp"))),
		str(_or0(st.get("brain"))), str(_or0(st.get("stamina"))), str(_or0(st.get("mood"))),
		str(_or0(st.get("stress"))), str(_or0(st.get("efficiency"))),
		int((s.get("habits") as Array).size() if s.get("habits") is Array else 0),
		int((s.get("negativeHabits") as Array).size() if s.get("negativeHabits") is Array else 0),
		str(_or0(s.get("burnout"))), str(_or0(s.get("thinking"))),
		str(F_compute_academic(s))])


var _F_engine = null


func F_compute_academic(s: Dictionary) -> float:
	if _F_engine != null:
		return float(_F_engine.compute_academic(s))
	return -1.0


# ==================== sim 模式（引擎级；结构对齐 parity.play_life，加逐学段记录） ====================
func _sim_one_life(F, seed_v: int) -> void:
	_F_engine = F
	var par = ParityScript.new(F)
	var smart: bool = policy != "random"   # smart/reroll 均走 smart 策略，reroll 只加免费重摇必用
	var use_reroll: bool = policy == "reroll"
	var rng_obj := RngScript.new(seed_v)
	var rng := Callable(rng_obj, "next")
	var meta: Dictionary = F.default_meta()
	var logs: Array[String] = []
	var stages: Array = []
	var retained_total := 0.0
	var life_rounds := 0
	var ending := {}
	var guard := 0
	while guard < 30:
		guard += 1
		var cr: Dictionary = F.create_run(meta, rng)
		var state: Dictionary = cr.state
		if state.phase == "story":
			F.begin_life(state, rng)
		var g2 := 0
		var stage_rounds := 0
		var sig := ""
		var stuck := 0
		while g2 < 500:
			g2 += 1
			if state.phase == "result":
				break
			if state.phase == "story":
				F.begin_life(state, rng)
				continue
			var trk: Array = state.get("track") if state.get("track") is Array else []
			if state.phase == "daily" and F.STAGE_CONFIG[state.stageId].get("trackChoose") and trk.is_empty():
				var t: Array = TRACK_POOL3[0] if smart else TRACK_POOL3[int(rng.call() * float(TRACK_POOL3.size()))]
				var tr: Dictionary = F.set_track(state, t)
				if not tr.ok and not str(tr.get("error", "")).contains("不能选科"):
					logs.append("P1 选科失败：%s" % str(tr.get("error")))
			# reroll 变体：免费重摇必用（settle 前介入）
			if use_reroll and not bool(state.get("settled")) and (state.phase == "daily" or state.phase == "exam"):
				if _or0(state.get("rerollsThisWeek")) > 0.0:
					var rr: Dictionary = F.reroll_board(state, rng)
					if not rr.ok:
						logs.append("P1 重摇失败：%s" % str(rr.get("error")))
			par.settle_step(state, rng, smart)
			if state.is_empty():
				logs.append("P0 sim state 空（guard%d g%d）" % [guard, g2])
				p0_happened = true
				break
			stage_rounds += 1
			life_rounds += 1
			_health_check(state, logs, "sim%s周%d" % [str(state.get("stageId")), stage_rounds])
			var cur := "%s|%s|%s|%s" % [str(state.get("phase")), str(int(_or0(state.get("round")))), str(int(_or0(state.get("spin")))), str(state.get("settled"))]
			stuck = stuck + 1 if cur == sig else 0
			sig = cur
			if stuck > 60:
				logs.append("P0 sim 卡死守卫：phase=%s round=%s settled=%s >60 拍无推进" % [str(state.get("phase")), str(state.get("round")), str(state.get("settled"))])
				p0_happened = true
				break
		if p0_happened:
			break
		var stage_id: String = state.stageId
		var result: Dictionary = state.get("result") if state.get("result") is Dictionary else {}
		var tier_name: String = "?"
		if result.get("tier") is Dictionary:
			tier_name = str(result.tier.name)
		stages.append({"stageId": stage_id, "tier": tier_name, "total": result.get("total"), "school": state.get("schoolName")})
		var after = state.get("stageAfter")
		if after == "ending":
			ending = F.compute_ending(state, meta)
			break
		# 选校节点（parity 同款）
		if after == "school":
			var opts: Array = []
			for o in F.school_options(state, 0.0):
				if o.eligible:
					opts.append(o)
			if not opts.is_empty():
				var pick_o: Dictionary = opts[0] if smart else opts[int(rng.call() * float(opts.size()))]
				var prev_school: Dictionary = meta.currentSchool if meta.get("currentSchool") is Dictionary else {}
				var r: Dictionary = F.choose_school(state, pick_o.id, 0.0)
				if r.ok:
					meta.currentSchool = {"id": pick_o.id, "name": r.school.name, "bonus": r.school.bonus if r.school.get("bonus") is Dictionary else {}}
					if not prev_school.is_empty():
						var ranks := {"s_putong": 1.0, "s_teyi": 2.0, "s_zhongdian": 2.0, "s_guoji": 3.0, "s_wenke": 3.0, "s_lique": 4.0}
						if float(ranks.get(str(pick_o.id), 0.0)) > float(ranks.get(str(prev_school.get("id")), 0.0)) and str(prev_school.get("id")).contains("putong"):
							meta.schoolJump = true
					if not meta.get("schoolHistory") is Array:
						meta.schoolHistory = []
					meta.schoolHistory.append({"stage": stage_id, "school": pick_o.id})
			else:
				logs.append("P2 选校节点无可报学校（保底也未开）")
		# 学段继承（对齐 app finalizeRun / parity.play_life）
		var carry: Dictionary = F.end_stage(state)
		meta.statsCarry = carry.statsCarry
		meta.thinking = carry.thinking
		meta.logic = carry.logic
		meta.logics = carry.logics
		meta.prep = carry.prep
		meta.exp = carry.exp
		meta.habits = state.habits.duplicate()
		meta.habitTrack = state.habitTrack.duplicate()
		meta.genericTrack = state.genericTrack.duplicate()
		meta.negativeHabits = state.negativeHabits.duplicate()
		meta.negativeTrack = state.negativeTrack.duplicate()
		meta.counters = state.counters.duplicate()
		meta.eraFlags = (state.get("eraFlags") if state.get("eraFlags") is Array else []).duplicate()
		meta.methods = []
		for m in state.methods:
			meta.methods.append({"id": m.id, "lv": m.lv, "progress": _or0(m.get("progress"))})
		meta.equippedMethods = state.equippedMethods.duplicate()
		meta.bag = {"level": state.bag.level, "placed": []}
		for p in state.bag.placed:
			meta.bag.placed.append({"id": p.id, "x": p.x, "y": p.y, "rot": p.rot, "prof": _or0(p.get("prof"))})
		var trk2: Array = state.get("track") if state.get("track") is Array else []
		meta.track = trk2.duplicate() if not trk2.is_empty() else null
		var tier_rank: float = _or0(result.get("tier", {}).get("rank")) if result.get("tier") is Dictionary else 0.0
		if tier_rank == 0.0:
			meta.retainedThisLife = _or0(meta.get("retainedThisLife")) + 1.0
			retained_total += 1.0
		else:
			var nid = F.next_stage_id(meta.stageId)
			if nid == null:
				logs.append("P0 next_stage_id 空且未到结局（stage=%s）" % stage_id)
				p0_happened = true
				break
			meta.stageId = nid
		_stage_line(seed_v, state, stage_rounds)
	if ending.is_empty() and not p0_happened:
		logs.append("P0 30 段守卫耗尽未到结局（最后 stage=%s）" % str(meta.get("stageId")))
		p0_happened = true
	for x in logs:
		print("ANOM|%d|%s" % [seed_v, x])
	if ending.is_empty():
		print("LIFE|%d|（未到结局）|-|%d|%d|-|-|-" % [seed_v, life_rounds, logs.size()])
	else:
		print("LIFE|%d|%s|%s|%d|%d|%s|%s|%s" % [seed_v, str(ending.get("name")), str(ending.get("lifeScore")), life_rounds, logs.size(), str(ending.get("id")), str(ending.get("uni")), str(ending.get("mindset"))])


# ==================== ui 模式（B33 驱动 + V10 扩展） ====================
func _play_one_life(seed_v: int) -> void:
	_F_engine = G.F
	var logs: Array[String] = []
	var rng_ui_obj := RngScript.new(seed_v + 7)
	var rng_ui := Callable(rng_ui_obj, "next")
	# fresh meta（隔离真实 user:// 存档跨世继承；storySeen=true 即「序章跳过」；
	# 注入 C 档开局知识保证流程通路——无行为落位的空驱动分数密度不足会留级循环）
	var fresh: Dictionary = G.F.default_meta()
	fresh.storySeen = true
	fresh.exp["chinese"] = 300.0
	fresh.exp["math"] = 300.0
	fresh.exp["english"] = 300.0
	G.SV.save_meta(fresh)
	G.start_new_life(seed_v)
	await process_frame
	var g0 := 0
	while str(G.state.get("phase")) == "story" and g0 < 40:
		g0 += 1
		G.story_advance()
		await process_frame

	var sig := ""
	var stuck := 0
	var steps := 0
	var stage_weeks := 0
	var rounds := 0
	var gaokao_retries := 0
	var finalize_calls := 0
	var effective_finalizes := 0
	var idempotent_blocks := 0
	var stage_nodes := 0
	var ending_name := ""
	var life_score := ""
	var ending_id := ""
	var uni_id := ""
	var mindset := ""
	var saw_result_layer := false
	var draws_total := 0
	var rerolls_total := 0
	var shops_total := 0
	var buys_total := 0
	var sprints_total := 0
	while steps < 30000:
		steps += 1
		var s: Dictionary = G.state
		if s.is_empty():
			logs.append("P0 state 为空（步 %d）" % steps)
			p0_happened = true
			break
		# ---- 弹层优先：选择事件卡 ----
		var choice_layer: Control = main.get_node("ChoiceLayer")
		if choice_layer.visible:
			var pend: Dictionary = G.ui_flags.get("choice_pending") if G.ui_flags.get("choice_pending") is Dictionary else {}
			var opts: Array = pend.get("options") if pend.get("options") is Array else []
			for o in opts:
				var lb := str(o.get("label", ""))
				var ds := str(o.get("desc", ""))
				if lb.contains("{") or ds.contains("{") or lb == "fx" or ds == "fx":
					logs.append("P1 choice 选项暴露内部结构（label=%s desc=%s）" % [lb.substr(0, 60), ds.substr(0, 60)])
			if opts.is_empty():
				logs.append("P0 ChoiceLayer 挂起但无可选项（步 %d，最后 phase=%s round=%s）" % [steps, str(s.get("phase")), str(s.get("round"))])
				p0_happened = true
				break
			var pick_i := 0
			if policy == "random":
				pick_i = int(rng_ui.call() * float(opts.size()))
			G.choose_option(str(opts[pick_i].get("id")))
			await process_frame
			continue
		var phase = s.get("phase")
		if phase == "result":
			if not saw_result_layer and main.get_node("ResultLayer").visible:
				saw_result_layer = true
			stage_nodes += 1
			_stage_line(seed_v, s, stage_weeks)
			# ---- ResultLayer 等效点「继续」：after_kind 同 main_ui._result_refresh ----
			var r0: Dictionary = s.get("result") if s.get("result") is Dictionary else {}
			var t0: Dictionary = r0.get("tier") if r0.get("tier") is Dictionary else {}
			var is_pass := float(t0.get("rank", 1.0)) > 0.0
			var is_makeup := str(r0.get("examType", "")) == "makeup"
			var after_v := str(s.get("stageAfter"))
			if not is_pass and not is_makeup and r0.has("scores"):
				G.start_makeup()
				await process_frame
				continue
			if not is_pass and is_makeup and after_v == "ending":
				if gaokao_retries < 1:
					gaokao_retries += 1
					G.gaokao_retry()   # 玩家流：复读高三后段（内部 start_new_life 走时间种子，一世 seed 语义在此后失效，报告注明）
					var g1 := 0
					while str(G.state.get("phase")) == "story" and g1 < 40:
						g1 += 1
						G.story_advance()
						await process_frame
					continue
				# 二次仍未过 → 接受专科结局（等效 dialog confirmed 分支）
			var _pre_finalized: bool = G.state.get("_finalized") == true
			var after: String = G.finalize_stage()
			finalize_calls += 1
			if not _pre_finalized and G.state.get("_finalized") == true:
				effective_finalizes += 1
			if after == "ending":
				var e: Dictionary = G.last_ending()
				ending_name = str(e.get("name", ""))
				life_score = str(e.get("lifeScore", ""))
				ending_id = str(e.get("id", ""))
				uni_id = str(e.get("uni", ""))
				mindset = str(e.get("mindset", ""))
				if ending_name.is_empty():
					logs.append("P0 结局名为空（seed=%d）" % seed_v)
					p0_happened = true
				break
			elif after == "school":
				# 等效「进入选校」→ SchoolLayer → 点可报学校卡（main_ui L1261-1264 同顺序）
				var opts2: Array = G.school_options()
				var elig: Array = []
				for o in opts2:
					if o.get("eligible", false):
						elig.append(o)
				if not elig.is_empty():
					var pick2: Dictionary = elig[0]
					if policy == "random":
						pick2 = elig[int(rng_ui.call() * float(elig.size()))]
					if not G.choose_school(str(pick2.get("id"))):
						logs.append("P1 选校失败：%s" % str(pick2.get("id")))
				else:
					logs.append("P2 选校节点无任何可报学校（保底也未开）")
				var _pre2: bool = G.state.get("_finalized") == true
				var after2: String = G.finalize_stage()
				finalize_calls += 1
				if _pre2:
					idempotent_blocks += 1
				if after2 == "ending":
					var e2: Dictionary = G.last_ending()
					ending_name = str(e2.get("name", ""))
					life_score = str(e2.get("lifeScore", ""))
					ending_id = str(e2.get("id", ""))
					uni_id = str(e2.get("uni", ""))
					mindset = str(e2.get("mindset", ""))
					break
				G.start_next_run(seed_v)
				stage_weeks = 0
				await process_frame
				continue
			else:
				G.start_next_run(seed_v)
				stage_weeks = 0
				await process_frame
				continue
		if phase == "daily" or phase == "exam":
			var stg_cfg: Dictionary = G.F.stage_of(s)
			var trk: Array = s.get("track") if s.get("track") is Array else []
			if phase == "daily" and stg_cfg.get("trackChoose") and trk.is_empty():
				var t: Array = TRACK_POOL3[0]
				if policy == "random":
					t = TRACK_POOL3[int(rng_ui.call() * float(TRACK_POOL3.size()))]
				var r: Dictionary = G.set_track(t)
				if not r.ok and not str(r.get("error", "")).contains("不能选科"):
					logs.append("P1 选科失败：%s" % str(r.get("error")))
			if s.get("questOffer") != null:
				var q: Dictionary = G.F.QUESTS[s.questOffer]
				var accept: bool = true
				if policy == "random":
					accept = rng_ui.call() < 0.8 or q.kind == "warn"
				if accept:
					G.accept_quest(s.questOffer)
				else:
					G.reject_quest()
			# V10 手感链：免费抽取必用（smart/reroll）；random=50% 用
			if not bool(s.get("settled")):
				var want_draw := true
				if policy == "random":
					want_draw = rng_ui.call() < 0.5
				var draw_guard := 0
				while want_draw and _or0(s.get("weeklyDraws")) > 0.0 and draw_guard < 4:
					draw_guard += 1
					var dr: Dictionary = G.draw_behavior()
					if not dr.get("ok"):
						logs.append("P1 免费抽取失败：%s" % str(dr.get("error", "")))
						break
					draws_total += 1
			# 考前冲刺（smart）：prep 够就冲数学
			if phase == "exam" and policy != "random" and not bool(s.get("examPrepUsed")) and _or0(s.get("prep")) >= _or0(G.F.PREP_SPRINT_COST):
				if G.use_prep_sprint("math").get("ok"):
					sprints_total += 1
			# reroll 策略：免费重摇必用
			if policy == "reroll" and not bool(s.get("settled")) and _or0(s.get("rerollsThisWeek")) > 0.0:
				if G.reroll():
					rerolls_total += 1
				else:
					logs.append("P1 重摇失败（reroll 策略）")
			if not s.get("settled"):
				if not G.settle_current_round():
					logs.append("P0 结算失败 phase=%s round=%s" % [str(phase), str(s.get("round"))])
					p0_happened = true
					break
				rounds += 1
				stage_weeks += 1
				_health_check(G.state, logs, "round%s" % str(G.state.get("round")))
			else:
				if not G.next_round():
					logs.append("P0 next_round 失败 phase=%s round=%s" % [str(phase), str(s.get("round"))])
					p0_happened = true
					break
				stage_weeks += 1
			# 结算周商城采购（smart/reroll；random 50% 开店）——同 parity 商店策略精简版
			if phase == "daily" and int(_or0(s.get("round"))) % int(_or0(G.F.SHOP_EVERY)) == 0 and bool(s.get("settled")):
				if policy == "random" and rng_ui.call() < 0.5:
					pass
				else:
					var sb := _ui_shop_round()
					buys_total += int(sb.get("buys", 0))
					shops_total += 1
					for e3 in (sb.get("errs") as Array):
						logs.append("P1 商城：%s" % str(e3))
			await process_frame
			# ---- stuck 守卫（sig/stuck 同 _pc_shot_ending.gd）----
			var cur := "%s|%s|%s|%s" % [str(G.state.get("phase")), str(int(float(G.state.get("round", 0)))), str(int(float(G.state.get("spin", 0)))), str(G.state.get("settled"))]
			stuck = stuck + 1 if cur == sig else 0
			sig = cur
			if stuck > 300:
				logs.append("P0 守卫触发：phase=%s round=%s settled=%s 卡死 >300 拍" % [str(G.state.get("phase")), str(G.state.get("round")), str(G.state.get("settled"))])
				p0_happened = true
				break
			continue
		if str(phase) == "story":
			G.story_advance()
			await process_frame
			continue
		logs.append("P0 未知 phase=%s（步 %d）" % [str(phase), steps])
		p0_happened = true
		break

	if ending_name.is_empty() and not p0_happened:
		logs.append("P0 循环耗尽未到结局（最后 phase=%s round=%s steps=%d）" % [str(G.state.get("phase")), str(G.state.get("round")), steps])
		p0_happened = true
	if effective_finalizes > stage_nodes:
		logs.append("P2 幂等挡失效：真实收尾 %d 次 > 学段节点 %d 次（meta.runs 仍会多计）" % [effective_finalizes, stage_nodes])
	if finalize_calls > effective_finalizes and idempotent_blocks == 0:
		logs.append("P2 幂等挡失效：二次调用 %d 次全未被挡（_finalized 未生效）" % [finalize_calls - effective_finalizes])
	for x in logs:
		print("ANOM|%d|%s" % [seed_v, x])
	print("LIFE|%d|%s|%s|%d|%d|%s|%s|%s|draws=%d rerolls=%d shops=%d buys=%d sprints=%d" % [
		seed_v, ending_name, life_score, rounds, logs.size(), ending_id, uni_id, mindset,
		draws_total, rerolls_total, shops_total, buys_total, sprints_total])


## UI 路径商城一轮（shop_toggle → buy → bag_place → close；返回 {buys, errs}）
func _ui_shop_round() -> Dictionary:
	var errs: Array[String] = []
	var buys := 0
	G.shop_toggle(true)
	var s: Dictionary = G.state
	var want: Array = ["bag1", "bag2", "bookset", "gym", "printer"]
	for id in want:
		var def: Dictionary = G.F.BAG_EQUIPS.get(id, {})
		if def.is_empty():
			def = G.F.ITEMS.get(id, {})
		if def.is_empty() or _or0(s.get("sp")) < _or0(def.get("price")):
			continue
		if str(id).begins_with("bag") and id != "bagpack":
			var lv := float(str(id).substr(3))
			if _or0(s.get("bag", {}).get("level")) != lv - 1.0:
				continue
		if G.F.BAG_EQUIPS.has(id):
			var dup := false
			for p in (s.get("bag", {}).get("placed") as Array):
				if str(p.get("id")) == id:
					dup = true
					break
			if dup:
				continue
		var r: Dictionary = G.buy_item(id)
		if r.get("ok"):
			buys += 1
			s = G.state
		else:
			errs.append("%s → %s" % [id, str(r.get("error", ""))])
	# stash 待放置装备摆进背包（贴底行；同 parity auto_place_stash 口径）
	s = G.state
	var stash: Array = s.get("bagStash") if s.get("bagStash") is Array else []
	for id2 in stash.duplicate():
		var size: Dictionary = G.F.bag_size(s)
		var done := false
		var y := int(size.h) - 1
		while y >= 0 and not done:
			var x := 0
			while x < int(size.w) and not done:
				for rot in [0, 1]:
					if G.F.can_place_bag(s, str(id2), float(x), float(y), rot):
						G.bag_place(str(id2), float(x), float(y), rot)
						done = true
						break
				x += 1
			y -= 1
	G.shop_toggle(false)
	return {"buys": buys, "errs": errs}


# ==================== probe 模式（v2_ 盘外驱动可感知性度量） ====================
## 度量两件事：
##   1) v2_spawn_weights 各配置读数（方法佩戴/装备摆放/习惯点亮/负面固化的权重面）
##   2) 同 seed 大样本 spin 落位分布（gen/long/play 格占比——玩家盘面上「看得见」的差异）
func _run_probe() -> void:
	var cfg := ConfigLoaderScript.new()
	var F = preload("res://scripts/engine.gd").new(cfg.files)
	_F_engine = F
	var rng_obj := RngScript.new(424242)
	var rng := Callable(rng_obj, "next")
	var configs: Array = [
		{"tag": "base（开局默认）", "equip": [], "bag": [], "habits": [], "negs": []},
		{"tag": "+方法 xueba+cuotiben", "equip": ["xueba", "cuotiben"], "bag": [], "habits": [], "negs": []},
		{"tag": "+装备 bookset+printer", "equip": [], "bag": ["bookset", "printer"], "habits": [], "negs": []},
		{"tag": "+习惯×3", "equip": [], "bag": [], "habits": ["listen", "homework", "notes"], "negs": []},
		{"tag": "+负面×2", "equip": [], "bag": [], "habits": [], "negs": ["fidget", "distract"]},
		{"tag": "全叠加", "equip": ["xueba", "cuotiben"], "bag": ["bookset", "printer"], "habits": ["listen", "homework", "notes"], "negs": ["fidget", "distract"]},
	]
	var N := 400
	for c in configs:
		var meta: Dictionary = F.default_meta()
		meta.equippedMethods = c.equip.duplicate()
		var cr: Dictionary = F.create_run(meta, rng)
		var st: Dictionary = cr.state
		st.equippedMethods = c.equip.duplicate()
		st.habits = c.habits.duplicate()
		st.negativeHabits = c.negs.duplicate()
		var placed: Array = []
		for bid in c.bag:
			placed.append({"id": bid, "x": 0.0, "y": 0.0, "rot": 0, "prof": 0.0})
		st.bag = {"level": 2.0, "placed": placed}
		var w: Dictionary = F.v2_spawn_weights(st)
		print("PROBE_WEIGHT|%s|gen=%.2f long=%.2f play=%.2f" % [c.tag, float(w.gen), float(w.long), float(w.play)])
		var counts := {"course": 0, "play": 0, "gen": 0, "long": 0}
		var total_cells := 0
		for i in range(N):
			var events: Array = []
			F.spin_daily_board(st, rng, events)
			for cell in st.board:
				var k := str(cell.get("kind"))
				if k == "course":
					counts.course += 1
				elif k == "play":
					counts.play += 1
				elif k == "behavior":
					var bc := str(cell.get("bclass"))
					counts[bc] = int(counts.get(bc, 0)) + 1
				total_cells += 1
		var pct := func(v: int) -> String:
			return "%.1f%%" % (float(v) * 100.0 / float(total_cells))
		print("PROBE_DIST|%s|25格×%d spin|course=%s play=%s gen=%s long=%s" % [
			c.tag, N, pct.call(counts.course), pct.call(counts.play), pct.call(counts.gen), pct.call(counts.long)])
