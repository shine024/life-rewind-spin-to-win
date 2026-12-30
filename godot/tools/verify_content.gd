extends SceneTree
## V10.2 内容验收（headless）：
##   Godot --headless --path godot --script res://tools/verify_content.gd
## 断言：QUEST_ORDER 16 条；周事件池 WEEK 20 + EXTRA 25 + NEG 4 + EXTRA_NEG 2；
##      同学名池 8；era 年月映射 5 学段；新任务/事件 id 存在。

func _initialize() -> void:
	var fails: Array[String] = []
	var game_script := load("res://scripts/game.gd")
	var game = Node.new()
	game.set_script(game_script)
	game.name = "Game"
	root.add_child(game)
	await process_frame
	var G = root.get_node("Game")
	var F = G.F

	# 1) 任务 16 条
	if F.QUEST_ORDER.size() != 16:
		fails.append("QUEST_ORDER = %d，应为 16" % F.QUEST_ORDER.size())
	else:
		print("PASS  QUEST_ORDER 16 条")
	for qid in ["perfectWeek", "zeroNeg", "fullNeighbor", "engCorner", "peGoal", "cuoZero", "warnMood", "warnStress"]:
		if not F.QUESTS.has(qid):
			fails.append("缺少任务 %s" % qid)

	# 2) 周事件池
	if F.WEEK_EVENTS.size() != 20:
		fails.append("WEEK_EVENTS = %d，应为 20" % F.WEEK_EVENTS.size())
	if F.EXTRA_WEEK_EVENTS.size() != 25:
		fails.append("EXTRA_WEEK_EVENTS = %d，应为 25（4 旧 + 8 年代 + 5 同学 + 5 家庭 + 3 R1）" % F.EXTRA_WEEK_EVENTS.size())
	if F.NEG_WEEK_EVENTS.size() != 4:
		fails.append("NEG_WEEK_EVENTS = %d，应为 4" % F.NEG_WEEK_EVENTS.size())
	if F.EXTRA_NEG_EVENTS.size() != 2:
		fails.append("EXTRA_NEG_EVENTS = %d，应为 2（familyStorm + parentsFight）" % F.EXTRA_NEG_EVENTS.size())
	if F.WEEK_EVENTS.size() == 20 and F.EXTRA_WEEK_EVENTS.size() == 25 and F.NEG_WEEK_EVENTS.size() == 4 and F.EXTRA_NEG_EVENTS.size() == 2:
		print("PASS  周事件池：%d" % (F.WEEK_EVENTS.size() + F.EXTRA_WEEK_EVENTS.size()))

	# 3) 同学名池
	if F.CLASSMATE_NAMES.size() != 8:
		fails.append("CLASSMATE_NAMES = %d，应为 8" % F.CLASSMATE_NAMES.size())

	# 4) era 年月映射（era_range_of 覆盖 5 学段）
	for sid in ["junior_y1", "junior_y23", "senior_y1", "senior_y2", "senior_y3"]:
		var r: Dictionary = F.era_range_of(sid)
		if r.is_empty() or not r.has("y0"):
			fails.append("era_range_of 缺 %s" % sid)
	if F.era_range_of("junior_y1").get("y0") != 2001:
		fails.append("era junior_y1 起点 %s，应为 2001" % str(F.era_range_of("junior_y1").get("y0")))

	# 5) 新事件 id 抽查
	for eid in ["sprint", "sportsMeet", "qqChat", "sars", "reportGood", "noteLend", "tutorOffer", "expectTalk"]:
		var found := false
		for ev in F.WEEK_EVENTS:
			if ev.get("id") == eid:
				found = true
		for ev in F.EXTRA_WEEK_EVENTS:
			if ev.get("id") == eid:
				found = true
		if not found:
			fails.append("缺少周事件 %s" % eid)

	# R1 家庭物品链
	if F.FAMILY_ITEM_IDS.size() != 18:
		fails.append("FAMILY_ITEM_IDS = %d，应为 18" % F.FAMILY_ITEM_IDS.size())

	if fails.is_empty():
		print("PASS  同学名池 8 / era 映射 5 学段 / 新事件抽查 8 项")
		print("V10.2 内容验收：全部通过 ✓")
		quit(0)
	else:
		for f in fails:
			printerr("FAIL  %s" % f)
		print("V10.2 内容验收：失败 %d 项" % fails.size())
		quit(1)
