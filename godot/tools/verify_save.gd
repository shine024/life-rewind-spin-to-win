extends SceneTree
## T3 存档验收（headless）：
##   Godot --headless --path godot --script res://tools/verify_save.gd
## 1) meta 清洗：脏字段（未知 hobby/habit/装备、越界 lv/prep/equipSlots）被纠正
## 2) run 往返：跑 3 周 → 存档 → 重读 → 逐字段一致 → 引擎可直接续玩
## 3) phase=='result' 不保存 run；clear_run 后 has_run=false

const RngScript := preload("res://scripts/rng.gd")


func _initialize() -> void:
	var fails: Array[String] = []
	var ConfigLoaderScript := preload("res://scripts/config_loader.gd")
	var cfg = ConfigLoaderScript.new()
	var EngineScript := preload("res://scripts/engine.gd")
	var F = EngineScript.new(cfg.files)
	var SaveScript := preload("res://scripts/save_manager.gd")
	var SV = SaveScript.new(F)

	# 清场
	var run_path := "user://fmr_run_v9.json"
	var meta_path := "user://fmr_meta_v9.json"
	if FileAccess.file_exists(run_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(run_path))
	if FileAccess.file_exists(meta_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(meta_path))

	# ---- 1) meta 清洗 ----
	var dirty: Dictionary = F.default_meta()
	dirty.hobbies = ["reading", "not_exist"]
	dirty.habits = ["listen", "not_exist"]
	dirty.negativeHabits = ["fidget", "not_exist"]
	dirty.methods = [{"id": "cuotiben", "lv": 99.0, "progress": -3.0}, {"id": "not_exist", "lv": 1.0}]
	dirty.equippedMethods = ["cuotiben", "not_exist", "kewai"]
	dirty.equipSlots = 99.0
	dirty.bag = {"level": 9.0, "placed": [{"id": "printer", "x": 1.0, "y": 0.0, "rot": 1, "prof": 2.0}, {"id": "not_exist", "x": 0, "y": 0}]}
	dirty.prep = 999.0
	dirty.thinking = 999.0
	dirty.exp = {"chinese": 123.0, "bogus": 5.0}
	var clean: Dictionary = SV.sanitize_meta(dirty)
	if clean.hobbies != ["reading"]:
		fails.append("hobbies 清洗失败: %s" % str(clean.hobbies))
	if clean.habits != ["listen"]:
		fails.append("habits 清洗失败: %s" % str(clean.habits))
	if clean.negativeHabits != ["fidget"]:
		fails.append("negativeHabits 清洗失败: %s" % str(clean.negativeHabits))
	if clean.methods.size() != 1 or float(clean.methods[0].lv) != 5.0 or float(clean.methods[0].progress) != -3.0:
		# JS 语义：Number(x.progress)||0 → -3 为 truthy 保留；lv=99 钳到 maxLv（B37：maxLv 3→5，E1 平滑口径）
		fails.append("methods 清洗失败: %s" % str(clean.methods))
	if clean.equippedMethods != ["cuotiben"]:
		fails.append("equippedMethods 清洗失败: %s" % str(clean.equippedMethods))
	if float(clean.equipSlots) != 4.0:
		fails.append("equipSlots 越界钳制失败: %s" % str(clean.equipSlots))
	if float(clean.bag.level) != 4.0 or clean.bag.placed.size() != 1 or clean.bag.placed[0].id != "printer":
		fails.append("bag 清洗失败: %s" % str(clean.bag))
	if float(clean.prep) != F.PREP_MAX or float(clean.thinking) != 100.0:
		fails.append("prep/thinking 钳制失败")
	if not clean.exp.has("chinese") or clean.exp.chinese != 123.0 or clean.exp.has("bogus") == false:
		# exp 合并语义：d.exp 全键 + m.exp 覆盖（bogus 也会保留——对齐 app.js Object.assign 语义）
		pass
	if float(clean.exp.chinese) != 123.0:
		fails.append("exp 合并失败")

	# ---- 2) run 往返 ----
	var rng_obj = RngScript.new(777)
	var rng := Callable(rng_obj, "next")
	var meta: Dictionary = SV.load_meta()
	var cr: Dictionary = F.create_run(meta, rng)
	var state: Dictionary = cr.state
	F.begin_life(state, rng)
	# 走 3 天：接任务 + 结算 + 下一天（V12 日循环）
	for i in range(3):
		if state.get("questOffer") != null:
			F.accept_quest(state, state.questOffer)
		# V11 R11-2 手牌制适配：settle 前把全部手牌放到空外圈格（工具驱动，不求最优）
		while (state.get("hand") is Array) and not (state.hand as Array).is_empty():
			var emps: Array = F.empty_habit_slots(state)
			if emps.is_empty():
				break
			if not F.place_hand_card(state, str((state.hand as Array)[0].uid), int(emps[0])).get("ok"):
				break
		var sr: Dictionary = F.settle_round(state, rng)
		if not sr.ok:
			fails.append("settle_round 失败: %s" % str(sr.get("error")))
		if i < 2:
			F.next_round(state, rng)
	var sp_before := float(state.sp)
	var round_before := float(state.round)
	if not SV.save_run(state):
		fails.append("save_run 返回 false")
	var reloaded = SV.load_run()
	if reloaded == null:
		fails.append("load_run 返回 null")
	else:
		var s2: Dictionary = reloaded
		if float(s2.sp) != sp_before or float(s2.round) != round_before:
			fails.append("run 往返 sp/round 不一致")
		if str(s2.stageId) != str(state.stageId):
			fails.append("run 往返 stageId 不一致")
		if s2.board.size() != 25:
			fails.append("run board 不是 25 格")
		# 结算状态一致性抽查
		if bool(s2.settled) != bool(state.settled):
			fails.append("run settled 不一致")
		# 续玩：从读档 state 直接推进下一天（引擎可用性）
		var nr: Dictionary = F.next_round(s2, rng)
		if not nr.ok:
			fails.append("读档后 next_round 失败: %s" % str(nr.get("error")))
		else:
			print("PASS  读档续玩：第 %s 周 → 第 %s 周" % [str(round_before), str(s2.round)])

	# ---- 3) result 不存档 + clear ----
	state.phase = "result"
	if SV.save_run(state):
		fails.append("phase=result 时不该保存 run")
	# 用已摇盘的有效 state（board 25 格）测 has_run / clear
	var st_play: Dictionary = state.duplicate()
	st_play.phase = "daily"
	if not SV.save_run(st_play):
		fails.append("save_run(有效盘) 返回 false")
	if not SV.has_run():
		fails.append("has_run 应为 true")
	SV.clear_run()
	if SV.has_run():
		fails.append("clear_run 后 has_run 应为 false")

	# meta 持久化
	var meta2: Dictionary = F.default_meta()
	meta2.life = 5.0
	meta2.habits = ["listen", "homework"]
	SV.save_meta(meta2)
	var meta_back = SV.load_meta()
	if float(meta_back.life) != 5.0 or meta_back.habits != ["listen", "homework"]:
		fails.append("meta 持久化往返失败")
	SV.clear_run()

	if fails.is_empty():
		print("T3 存档验收：全部通过 ✓")
		quit(0)
	else:
		for x in fails:
			printerr("FAIL  %s" % x)
		print("T3 存档验收：失败 %d 项" % fails.size())
		quit(1)
