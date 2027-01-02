extends SceneTree
## V16-2 选科弹窗截图:构造高二上首周局,触发 pendingTrackChoose
func _initialize() -> void:
	var scene := load("res://scenes/v2_slice.tscn")
	var ui: Control = scene.instantiate()
	root.add_child(ui)
	await process_frame
	await process_frame
	root.set_size(Vector2i(1280, 720))
	var E := load("res://scripts/engine_v2.gd")
	var obj = load("res://scripts/rng.gd").new(777)
	var rng := Callable(obj, "next")
	ui.state.semester_idx = 8
	ui.state.week = 1
	ui.state.examTargetBase = {"chinese": 14, "math": 14, "english": 14, "physics": 5}
	for sid in ["history", "politics", "biology", "geography"]:
		for i in 2:
			ui.state.roster.append(str(sid))
	ui.spin_btn.text = "摇(本周)"
	ui.refresh_all()
	ui._on_spin()
	var g := 0
	while ui.playback_active and g < 600:
		g += 1
		await process_frame
	g = 0
	while not bool(ui.state.get("pendingTrackChoose", false)) and g < 200:
		g += 1
		await process_frame
		if ui.playback_active:
			continue
		break
	ui._show_track_choose()
	for i in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://ui_review/v2_walk_09_track.png"))
	print("shot: v2_walk_09_track.png")
	quit(0)
