extends SceneTree
## 接线后剧场演出截图(真实窗口渲染):Game.play_stage 桥驱动 _play_stage,
## 验证 set_scene_for_event 换背景+演出叠层共存。不 headless。
##   Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/_theater_wired_shot.gd
## 产出:godot/ui_review/theater_wired_*.png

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
	await process_frame

	var out := "res://ui_review"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))

	# 进日常局(考试 flag=false,学段 junior_y1)
	G.start_new_life(4242)
	var guard := 0
	while G.state.get("phase") == "story" and guard < 40:
		guard += 1
		G.story_advance()
		await process_frame
	print("phase=", G.state.get("phase"), " stageId=", G.state.get("stageId"))

	# ① course(math)→ 产线 lesson_math(#17:命中映射表,新图;junior_y1 teach 日)
	G.play_stage([
		{"type": "course", "subject": "math", "value": 1.2},
		{"type": "course", "subject": "chinese", "value": 0.8},
	])
	await _shot(out + "/theater_wired_1_course_lesson_math.png", 14)

	# ② event → festival_stage sheet 背景 + 金飘带横幅
	G.play_stage([
		{"type": "course", "subject": "english", "value": 0.5},
		{"type": "event", "tone": "good", "text": "文艺汇演登台"},
	])
	await _shot(out + "/theater_wired_2_event_festival.png", 14)

	# ③ prep → 产线 gate_dusk(#17:放学大门黄昏节点,新图)
	G.play_stage([
		{"type": "prep", "text": "放学收拾书包"},
		{"type": "habit", "tone": "good", "text": "整理书包"},
	])
	await _shot(out + "/theater_wired_3_prep_gate_prod.png", 14)

	# ④ tone=bad → rain_window sheet(对照负向映射)
	G.play_stage([
		{"type": "negative", "tone": "bad", "text": "被批评", "value": -1.0},
	])
	await _shot(out + "/theater_wired_4_bad_rain.png", 14)

	print("WIRED_SHOTS_DONE")
	quit(0)


func _shot(path: String, frames: int) -> void:
	for i in range(frames):
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("shot: ", path)
