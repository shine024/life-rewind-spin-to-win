extends SceneTree
## B35 标题 5 帧截图审计（真窗口，非 headless）：
##   D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/_title_shot.gd
## 产出：godot/ui_review/title_01_have.png ~ title_05_confirm.png
## 对照：docs/开始界面设计/01~05*.png
## 夹具尽量贴设计稿数值（第 3 世 / 初一第 3 周 / 图鉴 7/13 / perfect×2 首选中），便于逐帧核对。
## 开头备份 user:// 三档，结束恢复（不动存量档）。

const RUN := "user://fmr_run_v9.json"
const META := "user://fmr_meta_v9.json"
const SETF := "user://fmr_settings_v1.json"
const BAK := "user://_b35shot_bak/"

var G


func _initialize() -> void:
	_backup()
	var game_script := load("res://scripts/game.gd")
	var game = Node.new()
	game.set_script(game_script)
	game.name = "Game"
	root.add_child(game)
	await process_frame
	G = root.get_node("Game")

	var out := "res://ui_review"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))

	# ---- 夹具：第 3 世 / 初一第 3 周 / 图鉴 7 结局 ----
	_rm(RUN)
	_rm(META)
	var m: Dictionary = G.F.default_meta()
	m.life = 3.0
	m.storySeen = true
	m.endings = [
		{"life": 2.0, "id": "perfect", "name": "满分人生", "score": 912.0},
		{"life": 2.0, "id": "perfect", "name": "满分人生", "score": 900.0},
		{"life": 3.0, "id": "comeback", "name": "逆风翻盘", "score": 82.0},
		{"life": 4.0, "id": "balanced", "name": "均衡一生", "score": 75.0},
		{"life": 5.0, "id": "ordinary", "name": "普通本科", "score": 68.0},
		{"life": 6.0, "id": "smallJoy", "name": "小确幸", "score": 64.0},
		{"life": 7.0, "id": "relapse", "name": "肄业人生", "score": 30.0},
		{"life": 8.0, "id": "zhuanke", "name": "专科报道", "score": 42.0},
	]
	G.SV.save_meta(m)
	var mm: Dictionary = G.SV.load_meta()
	var rng_obj = load("res://scripts/rng.gd").new(4242)
	var rng := Callable(rng_obj, "next")
	var cr: Dictionary = G.F.create_run(mm, rng)
	var state: Dictionary = cr.state
	G.F.begin_life(state, rng)
	for i in range(2):
		if state.get("questOffer") != null:
			G.F.accept_quest(state, str(state.questOffer))
		while (state.get("hand") is Array) and not (state.hand as Array).is_empty():
			var emps: Array = G.F.empty_habit_slots(state)
			if emps.is_empty():
				break
			if not G.F.place_hand_card(state, str((state.hand as Array)[0].uid), int(emps[0])).get("ok"):
				break
		G.F.settle_round(state, rng)
		G.F.next_round(state, rng)
	G.SV.save_run(state)

	# ---- 1) 有档 ----
	var t = await _open_title()
	await _shot(out + "/title_01_have.png", 30)

	# ---- 5) 新开确认（有档点开始新一世）----
	t.get_node("BtnDock/Row/btn_new").pressed.emit()
	await _shot(out + "/title_05_confirm.png", 10)
	t.get_node("ConfirmNew").get_meta("cancel").pressed.emit()

	# ---- 3) 图鉴（默认选中第一条已收录 = perfect）----
	t.get_node("BtnDock/Row/btn_gallery").pressed.emit()
	await _shot(out + "/title_03_gallery.png", 10)
	t.get_node("GalleryLayer").visible = false

	# ---- 4) 设置 ----
	t.get_node("BtnDock/Row/btn_settings").pressed.emit()
	await _shot(out + "/title_04_settings.png", 10)
	t.get_node("SettingsLayer").visible = false
	t.free()
	await process_frame

	# ---- 2) 无档 ----
	G.SV.clear_run()
	_rm(META)
	t = await _open_title()
	await _shot(out + "/title_02_nosave.png", 30)
	t.free()
	await process_frame

	_restore()
	print("TITLE_SHOTS_DONE")
	quit(0)


func _open_title():
	var t = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(t)
	current_scene = t
	await process_frame
	await process_frame
	return t


func _backup() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BAK))
	for p in [RUN, META, SETF]:
		if FileAccess.file_exists(p):
			var f := FileAccess.open(p, FileAccess.READ)
			var raw := f.get_as_text()
			f.close()
			var b := FileAccess.open(BAK + p.get_file(), FileAccess.WRITE)
			b.store_string(raw)
			b.close()


func _restore() -> void:
	for p in [RUN, META, SETF]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		if FileAccess.file_exists(BAK + p.get_file()):
			var f := FileAccess.open(BAK + p.get_file(), FileAccess.READ)
			var raw := f.get_as_text()
			f.close()
			var w := FileAccess.open(p, FileAccess.WRITE)
			w.store_string(raw)
			w.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BAK))


func _rm(p: String) -> void:
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _shot(path: String, frames: int) -> void:
	for i in range(frames):
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("shot: ", path)
