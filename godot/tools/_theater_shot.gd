extends SceneTree
## 小剧场组件视觉帧(真实窗口渲染,非 headless):
##   Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/_theater_shot.gd
## 产出:godot/ui_review/theater_*.png(5 静态 + 5 动画各 1 帧 + chalk 第二帧证变化)
## 组件级驱动,不加载 main.tscn、不碰 main_ui.gd。

const OUT := "res://ui_review"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var stage_scr := load("res://scripts/ui/theater_stage.gd")

	# 剧场带同规格面板:1248×204 深墨底(复刻 TheaterBox 外框观感)
	var box := Panel.new()
	box.size = Vector2(1248, 204)
	box.position = Vector2(16, 40)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("1a140e")
	sb.set_corner_radius_all(14)
	box.add_theme_stylebox_override("panel", sb)
	root.add_child(box)

	var stage: TheaterStage = stage_scr.new()
	var body: Control = stage.build_into(box)

	# 演出叠层摆两个样例件,证明兼容层可用(飘字/小人挂在 body)
	var sample := Label.new()
	sample.text = "🧑‍🎓"
	sample.add_theme_font_size_override("font_size", 22)
	body.add_child(sample)
	sample.position = Vector2(140, 128)

	await process_frame
	await process_frame

	var statics := ["classroom_listen", "classroom_exam", "gate_dusk", "evening_study", "prize_award"]
	var sheets := ["chalk_dust", "rain_window", "sports_day", "festival_stage", "evening_lamp"]

	for sid in statics:
		stage.set_scene(sid)
		await _shot("%s/theater_static_%s.png" % [OUT, sid], 8)

	# sheet:同一场景抓两帧证帧间动态(chalk_dust 3.2fps,0.9s ≈ 3 帧差)
	for sid in sheets:
		stage.set_scene(sid)
		await _shot("%s/theater_anim_%s_f0.png" % [OUT, sid], 5)
		await create_timer(0.9).timeout
		await _shot("%s/theater_anim_%s_f2.png" % [OUT, sid], 2)

	print("THEATER_SHOTS_DONE")
	quit(0)


func _shot(path: String, frames: int) -> void:
	for i in range(frames):
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("shot: ", path)
