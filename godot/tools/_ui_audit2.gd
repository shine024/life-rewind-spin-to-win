extends SceneTree
## UI 审计补拍（2026-12-29 第二轮）：标题有档态/新开确认/首启、悬停错位特写、
## 玩家实际分辨率帧（1024×768 屏 → 窗口 1028×578）、真实事件卡、原生 tooltip 桌面抓屏。
##   Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/_ui_audit2.gd
## 需配合 godot/override.cfg 隔离 user://（运行后删除）。产出 frames2/NN_*.png

const RUN := "user://fmr_run_v9.json"
const META := "user://fmr_meta_v9.json"
const SETF := "user://fmr_settings_v1.json"
const BAK := "user://_ui_audit_bak/"

var G
var out := ""
var n_shot := 0


func _initialize() -> void:
	await process_frame
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	DisplayServer.window_set_size(Vector2i(1280, 720))
	DisplayServer.window_set_position(Vector2i(0, 0))
	await process_frame
	var wd := Timer.new()
	wd.wait_time = 240.0
	wd.one_shot = true
	wd.timeout.connect(func():
		print("AUDIT2_WATCHDOG_TIMEOUT")
		quit(2))
	root.add_child(wd)
	wd.start()
	var game_script := load("res://scripts/game.gd")
	var game = Node.new()
	game.set_script(game_script)
	game.name = "Game"
	root.add_child(game)
	await process_frame
	G = root.get_node("Game")
	out = ProjectSettings.globalize_path("res://").path_join("../docs/评审/UI审计-20261229/frames2")
	DirAccess.make_dir_recursive_absolute(out)

	await _title()
	await _main()
	print("UI_AUDIT2_DONE shots=%d" % n_shot)
	quit(0)


func _title() -> void:
	# 夹具：第 3 世 / 图鉴 7 条 / 有效在世档（序章走完 → 日常第 2 周）
	_rm(RUN)
	_rm(META)
	var m: Dictionary = G.F.default_meta()
	m.life = 3.0
	m.endings = [
		{"life": 2.0, "id": "perfect", "name": "满分人生", "score": 912.0},
		{"life": 3.0, "id": "comeback", "name": "逆风翻盘", "score": 82.0},
		{"life": 4.0, "id": "balanced", "name": "均衡一生", "score": 75.0},
		{"life": 5.0, "id": "ordinary", "name": "普通本科", "score": 68.0},
		{"life": 6.0, "id": "smallJoy", "name": "小确幸", "score": 64.0},
		{"life": 7.0, "id": "relapse", "name": "肄业人生", "score": 30.0},
	]
	G.SV.save_meta(m)
	G.start_new_life(4242)
	await process_frame
	if G.state.get("phase") == "story":
		G.story_skip()
	await process_frame
	var qo = G.state.get("questOffer")
	if qo != null:
		G.accept_quest(str(qo))
	G.settle_current_round()
	await _frames(8)
	G.next_round()
	await _frames(8)
	print("fixture run: valid=", G.SV.load_run() != null, " phase=", G.state.get("phase"), " round=", G.state.get("round"))
	var t = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(t)
	await process_frame
	await process_frame
	await _shot("01_title_have_save.png", 30)
	print("title has_save=", t.get("has_save"), " life=", (t.get("meta_data") as Dictionary).get("life"))
	t.get_node("BtnDock/Row/btn_new").pressed.emit()
	await _shot("07_title_confirm_new.png", 12)
	t.get_node("ConfirmNew").get_meta("cancel").pressed.emit()
	await process_frame
	G.SV.clear_run()
	_rm(META)
	t.refresh_all()
	await _shot("08_title_first_launch.png", 20)
	t.queue_free()
	await process_frame
	await process_frame


func _main() -> void:
	var scene := load("res://scenes/main.tscn")
	var main = scene.instantiate()
	root.add_child(main)
	await process_frame
	G.start_new_life(4242)
	await process_frame
	if G.state.get("phase") == "story":
		G.story_skip()
	await _frames(90)
	for ln in ["ChoiceLayer", "TrackLayer", "KeepLayer", "SchoolLayer", "ResultLayer", "EndingLayer", "EpilogueLayer", "PrologueLayer"]:
		var n: Node = main.get_node_or_null(ln)
		if n != null:
			n.visible = false
	var narr: Label = main.get_node("NarrBar").get_meta("text")
	await _shot("13_daily_week1.png", 4)

	# 悬停错位特写：找一个「不在对角线」且带行为的格，触发真实 mouse_entered
	var target := -1
	var board: Array = G.state.board
	for i in range(25):
		if i % 5 == i / 5:
			continue
		if (board[i] as Dictionary).get("behavior") != null:
			target = i
			break
	print("hover target idx=", target)
	if target >= 0:
		var cell = main.board_cells[target]
		var shown: String = str(BoardCellName(main, target))
		main.board_cells[target].mouse_entered.emit()
		await _shot("15_hover_behavior_cell.png", 8)
		print("HOVER cell idx=%d shows=[%s] but tooltip says=[%s]" % [target, shown, narr.text])
		main.board_cells[target].mouse_exited.emit()
		await _frames(2)

	# 玩家实际看到的画面：1024×768 屏幕上窗口被限制为 1028×578（canvas_items 默认缩放）
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	DisplayServer.window_set_size(Vector2i(1028, 578))
	await _shot("13b_daily_as_seen_1028x578.png", 12)
	print("as-seen frame size=", root.get_viewport().get_texture().get_size())
	# 恢复 1:1 渲染
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	await _frames(10)

	# 真实事件卡（引擎 flashback 事件原文）
	var fb := {"type": "choice", "id": "flashback", "title": "23:47 的工位",
		"text": "你伏在工位上，忽而回到前世的深夜。屏幕的光照着体检报告。",
		"options": [
			{"id": "fb_push", "label": "继续硬撑", "desc": "思考 +2、压力 +5", "fx": {"think": 2.0, "stress": 5.0}},
			{"id": "fb_rest", "label": "请一天假", "desc": "心情 +10", "fx": {"mood": 10.0}}]}
	G.ui_flags.choice_pending = fb
	main._choice_show()
	await _shot("39_choice_card.png", 10)
	main.get_node("ChoiceLayer").visible = false
	G.ui_flags.choice_pending = null

	# 高二级背包（3×3）多件：看网格在大背包下的观感
	G.shop_toggle(true)
	G.state.sp = 600.0
	G.state_changed.emit()
	G.state.bag.level = 2.0
	for id in ["bookset", "gym", "printer", "lockclip"]:
		var r: Dictionary = G.buy_item(id)
		print("buy %s -> %s" % [id, str(r.get("ok"))])
	G.state.sp = 600.0
	var bag: Control = main.get_node("BagLayer")
	bag.visible = true
	main._bag_refresh(bag)
	await _shot("33b_bag_lv2_stash.png", 10)
	G.F.place_bag_item(G.state, "bookset", 0, 0, false)
	G.F.place_bag_item(G.state, "gym", 1, 1, true)
	main._bag_refresh(bag)
	await _shot("35b_bag_lv2_placed.png", 10)
	bag.visible = false
	G.shop_toggle(false)


func BoardCellName(main, idx: int) -> String:
	# 该格当前显示的名称（取格子内第二个 Label 的文本）
	for c in main.board_cells[idx].get_children():
		var labels: Array = []
		for cc in c.get_children():
			if cc is Label:
				labels.append(cc)
		if labels.size() >= 2:
			return str((labels[1] as Label).text)
	return "?"


func _shot(fname: String, frames: int) -> void:
	for i in range(frames):
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out.path_join(fname))
	n_shot += 1
	print("shot #%d %s %dx%d" % [n_shot, fname, img.get_width(), img.get_height()])


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _rm(p: String) -> void:
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
