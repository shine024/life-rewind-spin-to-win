extends SceneTree
## B33 定向结局截图：gaokao_retry 直跳高三尾段 → 结算/推进到高考结局 → 抓结局页 + 尾声幕
##   Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/_pc_shot_ending.gd
## 产出 godot/ui_review/pc_04_ending.png / pc_05_epilogue.png

func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))   # 锁目标分辨率（防系统缩放/记忆窗口改帧尺寸）
	DisplayServer.window_set_position(Vector2i(40, 40))
	var game_script := load("res://scripts/game.gd")
	var game = Node.new()
	game.set_script(game_script)
	game.name = "Game"
	root.add_child(game)
	await process_frame
	var G = root.get_node("Game")
	var scene := load("res://scenes/main.tscn")
	var main = scene.instantiate()
	root.add_child(main)
	await process_frame

	G.start_new_life(4242)
	var guard := 0
	while G.state.get("phase") == "story" and guard < 40:
		guard += 1
		G.story_advance()
		await process_frame
	# 直跳高三尾段（V11 R11-3 高考复读通道；知识与习惯保留）
	G.gaokao_retry()
	guard = 0
	while G.state.get("phase") == "story" and guard < 40:
		guard += 1
		G.story_advance()
		await process_frame

	# 推进到结局（settle→next；B33 同款防死转）
	guard = 0
	var sig := ""
	var stuck := 0
	while guard < 900:
		guard += 1
		if str(G.state.get("stageAfter")) == "ending":
			break
		var cur := "%s|%s|%s" % [str(G.state.get("phase")), str(int(G.state.get("round", 0))), str(int(G.state.get("spin", 0)))]
		stuck = stuck + 1 if cur == sig else 0
		sig = cur
		if stuck > 200:
			break
		if G.state.get("phase") == "result":
			G.result_next()
		elif not G.state.get("settled"):
			G.settle_current_round()
		else:
			G.next_round()
		await process_frame
	for i in range(20):
		await process_frame
	# B33 修：选项卡挂着时先选第一项（此前截图抓到的是事件选择卡而非结局页）
	var cl: Control = main.get_node("ChoiceLayer")
	var cguard := 0
	while cl.visible and cguard < 10:
		cguard += 1
		var pend: Dictionary = G.ui_flags.get("choice_pending") if G.ui_flags.get("choice_pending") is Dictionary else {}
		var opts: Array = pend.get("options") if pend.get("options") is Array else []
		if opts.is_empty():
			break
		G.choose_option(str(opts[0].get("id")))
		await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://ui_review/pc_04_ending.png"))
	print("ending shot ok, phase=%s stageAfter=%s" % [str(G.state.get("phase")), str(G.state.get("stageAfter"))])

	# B33 补：查看人生结局 → EndingLayer（人生结局页正体）帧
	G.result_next()
	for i in range(15):
		await process_frame
		if main.get_node("EndingLayer").visible:
			break
	var img1: Image = root.get_viewport().get_texture().get_image()
	img1.save_png(ProjectSettings.globalize_path("res://ui_review/pc_04c_ending_layer.png"))
	print("ending layer shot ok, visible=%s" % str(main.get_node("EndingLayer").visible))

	# 尾声幕（结局后下一世按钮 → 黑场逐拍）
	guard = 0
	while guard < 120:
		guard += 1
		if main.get_node("EpilogueLayer").visible:
			break
		if G.state.get("phase") == "result":
			G.result_next()
		else:
			G.next_round()
		await process_frame
	if main.get_node("EpilogueLayer").visible:
		for i in range(10):
			await process_frame
		var img2: Image = root.get_viewport().get_texture().get_image()
		img2.save_png(ProjectSettings.globalize_path("res://ui_review/pc_05_epilogue.png"))
		print("epilogue shot ok")
	else:
		print("epilogue not reached (flow差异，结论文本由 T8 覆盖)")
	print("ENDING_SHOTS_DONE")
	quit(0)
