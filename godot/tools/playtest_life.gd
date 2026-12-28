extends SceneTree
## B33 版自动深度试玩（工单变更 2）：headless 3 seed 各完整一世——只找问题，不修问题
##   D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe --headless --path godot --script res://tools/playtest_life.gd
## 模式：verify_full_life.gd 的 Game 手挂（--script 模式 autoload 不载入）
##      + main.tscn 实例（headless 无渲染但信号链照跑：ChoiceLayer/ResultLayer visible 可检测）
##      + _pc_shot_ending.gd 的 sig/stuck 守卫
## 推进循环：ChoiceLayer visible → choose_option 第一项；ResultLayer visible → 等效点「继续」
##      （main_ui after_kind 同款分流：补考→start_makeup、高考补考未过→gaokao_retry(限1次)、
##        正常→finalize_stage 分流 school/ending/next_run）
##      注：工具族 _pc_shot*.gd 调的 Game.result_next() 全项目无定义（运行时炸点，已另记录），
##          本脚本用真实 UI 同路径等效实现，不重蹈。
## 每轮结算后体检：sp/round/stats NaN；choice_pending options 的 label/desc 暴露内部结构；
##      phase 长时间不变（stuck 守卫 >300 拍）。
## 产出：stdout 每异常一行 `ANOM|seed|级别|描述`，每世一行 `LIFE|seed|结局名|lifeScore|周数|异常计数`；
##      退出码 1 = 出现 P0（guard 触发 / 未到结局 / 崩溃路径），0 = 无 P0。

const SEEDS: Array = [20261228, 777, 31337]

var G
var main: Control
var p0_happened := false


func _initialize() -> void:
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

	for i in range(SEEDS.size()):
		await _play_one_life(int(SEEDS[i]))

	print("PLAYTEST_SUMMARY p0=%s" % str(p0_happened))
	if p0_happened:
		quit(1)
	else:
		quit(0)


## 每轮结算后 state 体检（工单指定项）：NaN / fx 暴露由调用处另行记录
func _health_check(s: Dictionary, logs: Array, where: String) -> void:
	if is_nan(float(s.get("sp", 0.0))):
		logs.append("P1 NaN：sp=%s @%s" % [str(s.get("sp")), where])
	if is_nan(float(s.get("round", 0.0))):
		logs.append("P1 NaN：round=%s @%s" % [str(s.get("round")), where])
	var st: Dictionary = s.get("stats") if s.get("stats") is Dictionary else {}
	for k in st.keys():
		if is_nan(float(st[k])):
			logs.append("P1 NaN：stats.%s=%s @%s" % [str(k), str(st[k]), where])


func _play_one_life(seed_v: int) -> void:
	var logs: Array[String] = []
	# fresh meta（同 verify_full_life.gd：隔离真实 user:// 存档的跨世继承；storySeen=true 即工单「序章跳过」；
	# 注入 C 档开局知识保证流程通路——无行为落位的空驱动分数密度不足会留级循环）
	var fresh: Dictionary = G.F.default_meta()
	fresh.storySeen = true
	fresh.exp["chinese"] = 300.0
	fresh.exp["math"] = 300.0
	fresh.exp["english"] = 300.0
	G.SV.save_meta(fresh)
	G.start_new_life(seed_v)
	await process_frame
	# 兜底：万一仍落进序章，推完
	var g0 := 0
	while str(G.state.get("phase")) == "story" and g0 < 40:
		g0 += 1
		G.story_advance()
		await process_frame

	var sig := ""
	var stuck := 0
	var steps := 0
	var rounds := 0
	var gaokao_retries := 0
	var finalize_calls := 0
	var effective_finalizes := 0
	var idempotent_blocks := 0
	var stage_nodes := 0
	var ending_name := ""
	var life_score := ""
	var saw_result_layer := false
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
			G.choose_option(str(opts[0].get("id")))
			await process_frame
			continue
		var phase = s.get("phase")
		if phase == "result":
			if not saw_result_layer and main.get_node("ResultLayer").visible:
				saw_result_layer = true
			stage_nodes += 1
			# ---- ResultLayer 等效点「继续」：after_kind 同 main_ui._result_refresh ----
			var r0: Dictionary = s.get("result") if s.get("result") is Dictionary else {}
			var t0: Dictionary = r0.get("tier") if r0.get("tier") is Dictionary else {}
			var is_pass := float(t0.get("rank", 1.0)) > 0.0
			var is_makeup := str(r0.get("examType", "")) == "makeup"
			var after_v := str(s.get("stageAfter"))
			if not is_pass and not is_makeup and r0.has("scores"):
				# 玩家流：申请补考（ResultLayer 按钮 kind == makeup-offer）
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
				effective_finalizes += 1   # 本次调用执行了真实收尾（false→true 跃迁）
			if after == "ending":
				var e: Dictionary = G.last_ending()
				ending_name = str(e.get("name", ""))
				life_score = str(e.get("lifeScore", ""))
				if ending_name.is_empty():
					logs.append("P0 结局名为空（seed=%d）" % seed_v)
					p0_happened = true
				break
			elif after == "school":
				# 等效「进入选校」→ SchoolLayer → 点第一张可报学校卡（main_ui L1261-1264 同顺序：choose → finalize → next_run）
				var opts2: Array = G.school_options()
				var elig: Array = []
				for o in opts2:
					if o.get("eligible", false):
						elig.append(o)
				if not elig.is_empty():
					if not G.choose_school(str(elig[0].get("id"))):
						logs.append("P1 选校失败：%s" % str(elig[0].get("id")))
				else:
					logs.append("P2 中考选校节点无任何可报学校（保底也未开）")
				var _pre2: bool = G.state.get("_finalized") == true
				var after2: String = G.finalize_stage()   # UI 真实路径的第二次 finalize（幂等挡生效性观察）
				finalize_calls += 1
				if _pre2:
					idempotent_blocks += 1   # 调用前已置位 → 本次被幂等挡吞掉（正确行为）
				if after2 == "ending":
					var e2: Dictionary = G.last_ending()
					ending_name = str(e2.get("name", ""))
					life_score = str(e2.get("lifeScore", ""))
					break
				G.start_next_run(seed_v)
				await process_frame
				continue
			else:
				G.start_next_run(seed_v)
				await process_frame
				continue
		if phase == "daily" or phase == "exam":
			var stg_cfg: Dictionary = G.F.stage_of(s)
			var trk: Array = s.get("track") if s.get("track") is Array else []
			if phase == "daily" and stg_cfg.get("trackChoose") and trk.is_empty():
				var r: Dictionary = G.set_track(["physics", "chemistry", "biology"])
				if not r.ok and not str(r.get("error", "")).contains("不能选科"):
					logs.append("P1 选科失败：%s" % str(r.get("error")))
			if s.get("questOffer") != null:
				G.accept_quest(s.questOffer)
			while (s.get("hand") is Array) and not (s.hand as Array).is_empty():
				var emps: Array = G.F.empty_habit_slots(s)
				if emps.is_empty():
					break
				if not G.F.place_hand_card(s, str((s.hand as Array)[0].uid), int(emps[0])).get("ok"):
					break
			if not s.get("settled"):
				if not G.settle_current_round():
					logs.append("P0 结算失败 phase=%s round=%s" % [str(phase), str(s.get("round"))])
					p0_happened = true
					break
				rounds += 1
				_health_check(G.state, logs, "round%s" % str(G.state.get("round")))
			else:
				if not G.next_round():
					logs.append("P0 next_round 失败 phase=%s round=%s" % [str(phase), str(s.get("round"))])
					p0_happened = true
					break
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
	# 附加观察（P2-1 修复后口径）：幂等挡应吞掉选校流的二次 finalize——真实收尾数须等于学段节点数
	if effective_finalizes > stage_nodes:
		logs.append("P2 幂等挡失效：真实收尾 %d 次 > 学段节点 %d 次（meta.runs 仍会多计）" % [effective_finalizes, stage_nodes])
	if finalize_calls > effective_finalizes and idempotent_blocks == 0:
		logs.append("P2 幂等挡失效：二次调用 %d 次全未被挡（_finalized 未生效）" % [finalize_calls - effective_finalizes])
	for x in logs:
		print("ANOM|%d|%s" % [seed_v, x])
	print("LIFE|%d|%s|%s|%d|%d" % [seed_v, ending_name, life_score, rounds, logs.size()])
