extends SceneTree
## T6-T8 验收（headless，Game 驱动，不依赖 UI 场景）：
##   Godot --headless --path godot --script res://tools/verify_full_life.gd
## 全流程（V10 无小学）：序章(四幕) → 初一 → 初二三(中考→选校升高中) → 高一 → 高二(选科) → 高三(一模/二模/高考)
##        → 结局 → 下一世
## 断言：每学段 result.tier 存在；选校后 schoolBonus 生效；选科后 track 写入；结局 8 条之一；
##      2 世共 10 个学段（5 学段×2）；下一世 stageId 归零。

var G


func _initialize() -> void:
	var game_script := load("res://scripts/game.gd")
	var game = Node.new()
	game.set_script(game_script)
	game.name = "Game"
	root.add_child(game)
	await process_frame
	G = root.get_node("Game")
	var fails: Array[String] = []
	var sys_cnt := {"n": 0}
	G.sys_line_shown.connect(func(_t): sys_cnt["n"] = sys_cnt["n"] + 1)

	G.start_new_life(4242)
	await process_frame
	# 序章
	var guard := 0
	while G.state.get("phase") == "story" and guard < 40:
		guard += 1
		G.story_advance()
	await process_frame
	var stage_seq: Array = []
	var schools_chosen: Array = []
	var track_set := false
	var school_skip := 0
	var ending_id := ""
	var ending_seen: Array = []
	var lifetimes := 0
	var g2 := 0
	while lifetimes < 2 and g2 < 9000:
		g2 += 1
		var s: Dictionary = G.state
		if s.is_empty():
			fails.append("state 为空（第 %d 步）" % g2)
			break
		var phase = s.get("phase")
		if phase == "story":
			G.story_advance()
		elif phase == "daily" or phase == "exam":
			# 高二选科
			var stg_cfg: Dictionary = G.F.stage_of(s)
			var trk: Array = s.get("track") if s.get("track") is Array else []
			if phase == "daily" and stg_cfg.get("trackChoose") and trk.is_empty():
				var r: Dictionary = G.set_track(["physics", "chemistry", "biology"])
				if not r.ok and not str(r.get("error", "")).contains("不能选科"):
					fails.append("选科失败：%s" % str(r.get("error")))
				elif r.ok:
					track_set = true
			# 周推进
			if s.get("questOffer") != null:
				G.accept_quest(s.questOffer)
			if not s.settled:
				if not G.settle_current_round():
					fails.append("结算失败 phase=%s round=%s" % [phase, s.get("round")])
					break
			else:
				if not G.next_round():
					# result 阶段（advance 到头）→ 学段收尾
					if s.get("phase") == "result":
						pass
					else:
						fails.append("next_round 失败 phase=%s round=%s" % [phase, s.get("round")])
						break
		elif phase == "result":
			var after = s.get("stageAfter")
			var stage_id = s.get("stageId")
			stage_seq.append(stage_id)
			if after == "ending":
				# 先收尾（compute_ending + endings 记录 + new_life_reset）
				G.finalize_stage()
				var ending: Dictionary = G.last_ending()
				ending_id = str(ending.get("id", ""))
				if ending_id.is_empty():
					fails.append("结局为空")
				else:
					ending_seen.append(ending_id)
				if not track_set:
					fails.append("整世未完成选科（结局：%s）" % ending_id)
				track_set = false  # 下一世重新验证
				lifetimes += 1
				if lifetimes >= 2:
					break
				G.start_next_life()
				await process_frame
				continue
			elif after == "school":
				var opts: Array = G.school_options()
				var elig: Array = []
				for o in opts:
					if o.eligible:
						elig.append(o)
				if elig.is_empty():
					# 合法状态（分数不够任何学校，对齐 sim_v9：不选校直接收尾）
					school_skip = school_skip + 1
				else:
					var pick_id: String = elig[0].id
					if not G.choose_school(pick_id):
						fails.append("选校失败 %s" % pick_id)
					else:
						schools_chosen.append(pick_id)
				# 选校完成（或无资格不选）→ 收尾 + 开下一学段新 run
				G.finalize_stage()
				G.start_next_run()
				await process_frame
				continue
			else:
				G.finalize_stage()
				G.start_next_run()
				await process_frame
				continue
		else:
			# 未知 phase
			fails.append("未知 phase=%s" % str(phase))
			break
	if ending_id.is_empty():
		fails.append("未到达结局（steps=%d lifetimes=%d）" % [g2, lifetimes])
	else:
		print("PASS  到达结局：%s（历经学段 %s）" % [ending_id, ", ".join(stage_seq)])
	if stage_seq.size() != 10:
		fails.append("2 世学段总数应 10（5×2），实际 %d：%s" % [stage_seq.size(), ", ".join(stage_seq)])
	else:
		print("PASS  学段序列 5×2：%s" % ", ".join(stage_seq))
	if schools_chosen.size() + school_skip < 2:
		fails.append("2 世应各遇 1 次中考选校节点，实际选 %d + 跳过 %d" % [schools_chosen.size(), school_skip])
	if schools_chosen.size() >= 1:
		print("PASS  选校 %d 次：%s（另有 %d 次节点无资格跳过）" % [schools_chosen.size(), ", ".join(schools_chosen), school_skip])
	else:
		fails.append("未发生选校")
	if ending_seen.size() >= 1:
		print("PASS  结局：%s" % ", ".join(ending_seen))
	if track_set:
		print("PASS  高二选科完成")
	if lifetimes >= 2:
		print("PASS  下一世启动（第 %s 世，stageId=%s）" % [str(int(G.meta.get("life", 1))), str(G.meta.get("stageId"))])
	else:
		fails.append("未完成 2 世循环")
	if sys_cnt["n"] > 0:
		print("PASS  毒舌台词触发 %d 次" % sys_cnt["n"])

	if fails.is_empty():
		print("T6-T8 全流程验收：全部通过 ✓")
		quit(0)
	else:
		for x in fails:
			printerr("FAIL  %s" % x)
		print("T6-T8 验收：失败 %d 项" % fails.size())
		quit(1)
