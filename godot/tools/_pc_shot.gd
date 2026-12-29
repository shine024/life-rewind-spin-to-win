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

	# 1) 启动流初始屏（B33：真实 boot——main._ready 内有档续玩/无档开新世；本帧即玩家 F5 所见）
	_clean_overlays()
	await _shot(out + "/pc_01_menu.png", 12)

	# 2) 日常局盘面
	G.start_new_life(4242)
	var guard := 0
	while G.state.get("phase") == "story" and guard < 40:
		guard += 1
		G.story_advance()
		await process_frame
	_clean_overlays()
	await _shot(out + "/pc_02_daily.png", 90)  # 等轮盘演出结束

	# 3) 考试局盘面（推进到考试周；B33 修：未结算先结算——此前 next_round 一直被「请先结算」挡住）
	guard = 0
	while guard < 400:
		guard += 1
		if G.state.get("phase") == "exam":
			break
		if G.state.get("phase") == "result":
			G.result_next()
		elif not G.state.get("settled"):
			G.settle_current_round()
		else:
			G.next_round()
		await process_frame
	_clean_overlays()
	await _shot(out + "/pc_03_exam.png", 90)

	# 4) 结局页（快速推到 senior_y3 高考结束；B33：考试回合同日常——先结算再推进；同轮 300 拍无进展即弃）
	guard = 0
	var result_shot := false
	var school_shot := false
	var stuck_sig := ""
	var stuck_n := 0
	while guard < 2400:
		guard += 1
		if str(G.state.get("stageAfter")) == "ending":
			break
		var sig := "%s|%s|%s" % [str(G.state.get("phase")), str(int(G.state.get("round", 0))), str(int(G.state.get("spin", 0)))]
		stuck_n = stuck_n + 1 if sig == stuck_sig else 0
		stuck_sig = sig
		if stuck_n > 300:
			break
		if G.state.get("phase") == "result":
			# 选校分流（verify_full_life 口径）：result_next 的自动选校分支传 Dictionary 会炸
			var after := str(G.state.get("stageAfter"))
			if after == "school":
				var opts: Array = G.school_options()
				var elig: Array = []
				for o in opts:
					if o.eligible:
						elig.append(o)
				if not elig.is_empty():
					G.choose_school(str(elig[0].id))
				G.finalize_stage()
				G.start_next_run()
			elif after == "ending":
				G.finalize_stage()
			else:
				G.result_next()
		elif not G.state.get("settled"):
			G.settle_current_round()
		else:
			G.next_round()
		await process_frame
		if not result_shot and main.get_node("ResultLayer").visible:
			_clean_overlays()
			await _shot(out + "/pc_04a_result.png", 8)
			result_shot = true
		if not school_shot and main.get_node("SchoolLayer").visible:
			_clean_overlays()
			await _shot(out + "/pc_04b_school.png", 8)
			school_shot = true
	_clean_overlays()
	await _shot(out + "/pc_04_ending.png", 20)

	print("PC_SHOTS_DONE")
	quit(0)

## 截前清挂起浮层（v5 审计坑：引擎对未选事件自动取默认项，ChoiceLayer/选科层挂起态纯 UI——
## 不清会盖住盘面帧；choice_pending 一并清防 _refresh 复弹）
func _clean_overlays() -> void:
	var G = root.get_node_or_null("Game")
	if G != null and G.ui_flags is Dictionary:
		G.ui_flags["choice_pending"] = {}
	var main := root.get_node_or_null("Main")
	if main == null:
		return
	for layer_name in ["ChoiceLayer", "TrackLayer", "KeepLayer", "SchoolLayer", "ResultLayer", "EndingLayer", "PrologueLayer"]:
		var ln: Node = main.get_node_or_null(layer_name)
		if ln != null:
			ln.visible = false


func _shot(path: String, frames: int) -> void:
	for i in range(frames):
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("shot: ", path)
