extends SceneTree
## V14 特效组件直拍（一次性）：不经演出链（低帧率窗口 tween 追帧失真），直接调组件静置截图
##   Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/_pc_shot_vfx.gd
## 产出：ui_review/pc_vfx_step.png（点亮+弧线+标签+气泡层） pc_vfx_banner.png（缎带横幅） pc_vfx_summary.png（中央汇总）

func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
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
	var out := "res://ui_review"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))

	G.start_new_life(4242)
	var guard := 0
	while G.state.get("phase") == "story" and guard < 40:
		guard += 1
		G.story_advance()
		await process_frame
	await _frames(20)

	var pb = main.get("settle_playback")
	var cells: Array = main.get("board_cells")
	pb._cells = cells
	pb._summary = {"totalExp": 23.0, "spGain": 12.0}
	# 组件直拍不走 _refresh——但 boot 续档可能已弹选科/事件层，盖住组件帧；先全关
	for layer_name in ["TrackLayer", "ChoiceLayer", "KeepLayer", "SchoolLayer", "ResultLayer", "EndingLayer", "PrologueLayer"]:
		var ln: Node = main.get_node_or_null(layer_name)
		if ln != null:
			ln.visible = false

	# 1) 点亮步：正向行为步（金描边+幽灵 chip+弧线+标签+目标脉冲）
	var step := {"kind": "behavior", "idx": 6, "id": "listen", "icon": "👂", "name": "认真听讲", "positive": true,
		"targets": [{"idx": 7, "tag": "+0.3/格", "bad": false}, {"idx": 11, "tag": "+0.3/格", "bad": false}, {"idx": 12, "tag": "-0.5/格", "bad": true}],
		"habit": {"track": 2, "need": 4}, "negTrack": null}
	# 临时把 6 号格摆上行为数据供 chip 渲染参照（_do_step 只读 step 本体，不读盘）
	G.state.board[6].behavior = {"uid": "s900", "id": "listen", "tier": 1.0}
	cells[6].setup(6, G.state.board[6])
	pb._do_step(step)
	await _frames(6)
	_shot(out + "/pc_vfx_step.png")
	# 弧线渐显中段再截一张
	await _frames(8)
	_shot(out + "/pc_vfx_arc.png")

	# 2) 缎带横幅
	pb._do_banner({"tone": "gain", "text": "💡 习惯点亮：《专注听讲》"})
	await _frames(5)
	_shot(out + "/pc_vfx_banner.png")

	# 3) 中央汇总
	pb._clear_overlays()
	pb._arcs = []
	pb.queue_redraw()
	pb._spawn_center_summary()
	await _frames(12)
	_shot(out + "/pc_vfx_summary.png")
	print("VFX_SHOTS_DONE")
	quit(0)


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _shot(path: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("shot: ", path)
