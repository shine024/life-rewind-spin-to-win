extends SceneTree
## PC UI 单屏审计截图：真实窗口渲染（非 headless），1280×720
##   Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/_pc_shot.gd
## 产出：godot/ui_review/pc_*.png（菜单/日常/考试/选校/结局 五屏）

func _initialize() -> void:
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

	var out := "res://ui_review"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))

	# 1) 菜单/序章初始屏
	await _shot(out + "/pc_01_menu.png", 12)

	# 2) 日常局盘面
	G.start_new_life(4242)
	var guard := 0
	while G.state.get("phase") == "story" and guard < 40:
		guard += 1
		G.story_advance()
		await process_frame
	await _shot(out + "/pc_02_daily.png", 90)  # 等轮盘演出结束

	# 3) 考试局盘面（推进到考试周）
	guard = 0
	while guard < 200:
		guard += 1
		if G.state.get("phase") == "exam":
			break
		if G.state.get("phase") == "result":
			G.result_next()
		G.next_round()
		await process_frame
	await _shot(out + "/pc_03_exam.png", 90)

	# 4) 结局页（快速推到 senior_y3 高考结束）
	guard = 0
	while guard < 600:
		guard += 1
		if str(G.state.get("stageAfter")) == "ending":
			break
		if G.state.get("phase") == "result":
			G.result_next()
		else:
			G.next_round()
		await process_frame
	await _shot(out + "/pc_04_ending.png", 20)

	print("PC_SHOTS_DONE")
	quit(0)

func _shot(path: String, frames: int) -> void:
	for i in range(frames):
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("shot: ", path)
