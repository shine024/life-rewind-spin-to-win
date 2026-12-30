extends SceneTree
## UI 审计补拍 3（2026-12-29 第三轮）：结算演出「自然超时」之后的旁白条状态——
##   期望：旁白条 =「本周已结算 · 经验 +X · 积分 +Y —— 点「下一周 ▸」继续」，「点击跳过」已收。
##   Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/_ui_audit3.gd
## 需配合 godot/override.cfg 隔离 user://（运行后删除）。产出 frames2/50_settled_after_stage_timeout.png

var G
var out := ""


func _initialize() -> void:
	await process_frame
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await process_frame
	var wd := Timer.new()
	wd.wait_time = 90.0
	wd.one_shot = true
	wd.timeout.connect(func():
		print("AUDIT3_WATCHDOG_TIMEOUT")
		quit(2))
	root.add_child(wd)
	wd.start()
	var game = Node.new()
	game.set_script(load("res://scripts/game.gd"))
	game.name = "Game"
	root.add_child(game)
	await process_frame
	G = root.get_node("Game")
	out = ProjectSettings.globalize_path("res://").path_join("../docs/评审/UI审计-20261229/frames2")
	DirAccess.make_dir_recursive_absolute(out)

	G.start_new_life(4242)
	await process_frame
	if G.state.get("phase") == "story":
		G.story_skip()
	await process_frame
	var qo = G.state.get("questOffer")
	if qo != null:
		G.accept_quest(str(qo))
	var main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(30)
	var narr: Label = main.get_node("NarrBar").get_meta("text")
	var tip: Label = main.get_node("NarrBar").get_meta("skip_tip")
	print("before settle: playing=%s tip=%s narr=[%s]" % [str(bool(main.stage_band.get_meta("playing", false))), str(tip.visible), narr.text])
	main._on_settle()
	await _frames(20)
	print("mid chain:     chain=%s playing=%s tip=%s narr=[%s]" % [str(bool(main.settle_playback.playing)), str(bool(main.stage_band.get_meta("playing", false))), str(tip.visible), narr.text])
	# 等逐格连锁 + 剧场流水都自然结束（最多 20s）
	var waited := 0.0
	while (bool(main.settle_playback.playing) or bool(main.stage_band.get_meta("playing", false))) and waited < 20.0:
		await create_timer(0.25).timeout
		waited += 0.25
	await _frames(6)
	print("after chain:   chain=%s playing=%s tip=%s narr=[%s] waited=%.1fs" % [str(bool(main.settle_playback.playing)), str(bool(main.stage_band.get_meta("playing", false))), str(tip.visible), narr.text, waited])
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out.path_join("50_settled_after_stage_timeout.png"))
	print("shot 50_settled_after_stage_timeout.png %dx%d" % [img.get_width(), img.get_height()])
	# 手动跳过路径：下一周 → 立即结算 → 点剧场带跳过
	main._on_next()
	await _frames(20)
	main._on_settle()
	await _frames(15)
	main._play_stage_stop()
	main._settled_hint()
	print("after skip:    playing=%s tip=%s narr=[%s]" % [str(bool(main.stage_band.get_meta("playing", false))), str(tip.visible), narr.text])
	print("UI_AUDIT3_DONE")
	quit(0)


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame
