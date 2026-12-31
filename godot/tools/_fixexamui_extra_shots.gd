extends SceneTree
## V13 修复批补帧探针(标题族/规则页/冲动弹层/结算剧场;窗口渲染非 headless,登记自用)
##   scratch=$(mktemp -d "${TMPDIR:-/tmp}/godot-fixexamui.XXXXXX")
##   APPDATA=$(cygpath -am "$scratch") D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/_fixexamui_extra_shots.gd
## 产出 godot/ui_review/fixexamui_*.png 追加帧(verify 主脚本 --capture 已出仪表盘/月考盘头/喘息日/p2_misc 7 帧,本探针不重复)。
## 帧单:fixexamui_title_have(V8 chip 版本口径)/fixexamui_title_gallery(V9 条件行字号)
##   /fixexamui_title_nosave(V17 纸黄便签统一)/fixexamui_title_reject(P1③ V3 拒载弹层)
##   /fixexamui_rules_top(V7 标题去内部版本号+V16 行距 3→5)/fixexamui_impulse(V5 回退终态:固定 604 居中)
##   /fixexamui_play_final(V6 剧场流水 sub 截 8 字+结算剧场+旁白条)
## 零引擎改动,仅 UI 夹具;任一节失败 print 继续,watchdog 兜底。

const OUT := "res://ui_review"
const MAIN := "res://scenes/main.tscn"
const TITLE := "res://scenes/title.tscn"
const RUN := "user://fmr_run_v9.json"
const META := "user://fmr_meta_v9.json"

var G
var main: Node = null
var shots := 0
var notes: Array[String] = []


func _initialize() -> void:
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path().trim_suffix("/")
	var user_dir := ProjectSettings.globalize_path("user://").replace("\\", "/").simplify_path().trim_suffix("/")
	if not appdata.get_file().begins_with("godot-fixexamui.") or not DirAccess.dir_exists_absolute(appdata) \
			or not user_dir.to_lower().begins_with(appdata.to_lower() + "/"):
		print("EXTRA_ABORT: APPDATA not isolated (%s) — use fresh godot-fixexamui.* scratch" % appdata)
		quit(2)
		return
	print("Isolated user:// = %s" % user_dir)
	# 窗口 buffer 先手 1280×720(屏 1024×768 会 clamp;截图时机 _shot 内再自愈兜底)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await process_frame
	var wd := Timer.new()
	wd.one_shot = true
	wd.timeout.connect(func():
		print("EXTRA_WATCHDOG_TIMEOUT shots=%d notes=%s" % [shots, str(notes)])
		quit(3))
	root.add_child(wd)
	wd.start(900.0)
	G = root.get_node_or_null("Game")
	if G == null:
		G = Node.new()
		G.name = "Game"
		G.set_script(load("res://scripts/game.gd"))
		root.add_child(G)
	await process_frame
	if G.F == null or G.SV == null:
		print("EXTRA_ABORT: Game did not init")
		quit(2)
		return

	await _sec_title()
	await _sec_reject()
	await _sec_rules()
	await _sec_impulse()
	await _sec_settle()
	wd.queue_free()
	print("EXTRA_DONE shots=%d notes=%s" % [shots, str(notes)])
	quit(0)


# ============ 工具 ============

func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _shot(fname: String, frames: int = 8) -> void:
	for i in range(frames):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	# 窗口自愈(视觉审计批 §二-1 口径):非 1280×720 即重设再截
	if img != null and (img.get_width() != 1280 or img.get_height() != 720):
		DisplayServer.window_set_size(Vector2i(1280, 720))
		for i in range(6):
			await process_frame
		await RenderingServer.frame_post_draw
		img = root.get_texture().get_image()
	if img != null and (img.get_width() != 1280 or img.get_height() != 720):
		notes.append("%s 尺寸 %dx%d≠1280x720" % [fname, img.get_width(), img.get_height()])
	if img != null and not img.is_empty() and img.save_png(ProjectSettings.globalize_path(OUT.path_join(fname))) == OK:
		shots += 1
		print("FRAME %s" % fname)
	else:
		notes.append("截图失败 " + fname)


func _rm(p: String) -> void:
	var gp := ProjectSettings.globalize_path(p)
	if FileAccess.file_exists(gp):
		DirAccess.remove_absolute(gp)


func _open_title():
	if is_instance_valid(current_scene):
		unload_current_scene()
		await process_frame
	if change_scene_to_file(TITLE) != OK:
		return null
	await process_frame
	await process_frame
	return current_scene


func _load_main(stage_id: String = "junior_y1") -> bool:
	if is_instance_valid(current_scene):
		unload_current_scene()
		await process_frame
	G.reset_ui_flags()
	G.meta = G.F.default_meta()
	G.meta.storySeen = true
	G.meta.stageId = stage_id
	G.seed_rng(4242)
	var created: Dictionary = G.F.create_run(G.meta, G.rng)
	G.state = created.state
	if G.state.phase == "story":
		G.F.begin_life(G.state, G.rng)
	main = null
	if change_scene_to_file(MAIN) != OK:
		notes.append("主场景加载失败 " + stage_id)
		return false
	for i in range(4):
		await process_frame
	main = current_scene
	return main != null


## 序章推进到日常(周一台)
func _skip_story() -> void:
	var guard := 0
	while str(G.state.get("phase")) == "story" and guard < 40:
		guard += 1
		G.story_advance()
		await process_frame


# ============ §T 标题族(V8 chip/V9 图鉴/V17 空档卡) ============

func _sec_title() -> void:
	print("---- §T title ----")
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
	var st: Dictionary = cr.state
	G.F.begin_life(st, rng)
	for i in range(2):
		if st.get("questOffer") != null:
			G.F.accept_quest(st, str(st.questOffer))
		G.F.settle_round(st, rng)
		G.F.next_round(st, rng)
	G.SV.save_run(st)

	var t = await _open_title()
	await _shot("fixexamui_title_have.png", 30)
	t.get_node("BtnDock/Row/btn_gallery").pressed.emit()
	await _shot("fixexamui_title_gallery.png", 10)
	t.get_node("GalleryLayer").visible = false
	t.free()
	await _frames(2)

	# 无档态(V17 纸黄便签)
	_rm(RUN)
	_rm(META)
	t = await _open_title()
	await _shot("fixexamui_title_nosave.png", 30)
	t.free()
	await _frames(2)


# ============ §R 旧档拒载弹层(P1③ V3) ============

func _sec_reject() -> void:
	print("---- §R reject ----")
	_rm(RUN)
	var m: Dictionary = G.F.default_meta()
	m.life = 3.0
	m.storySeen = true
	G.SV.save_meta(m)
	var f := FileAccess.open(RUN, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 12, "phase": "daily", "board": [], "round": 3.0}))
	f.close()
	var t = await _open_title()
	# 真实用户路径:盘上拒载档 → refresh_all has_save=false → 继续钮 disabled → _on_continue 早退,
	# 弹层不可达(P1③ 真实路径缺口,登记报告;探针照按真实路径按一遍并记录现场)
	var rej_b: Button = t.get_node("BtnDock/Row/btn_continue")
	print("REJECT_PATH continue_disabled=%s has_save=%s" % [str(rej_b.disabled), str(t.get("has_save"))])
	rej_b.pressed.emit()
	await _frames(6)
	var rn0: Control = t.get_node_or_null("RejectNote")
	if rn0 == null or not rn0.visible:
		notes.append("P1③ 真实路径缺口:拒载档下继续钮 disabled,_on_continue 早退,RejectNote 未弹(继续钮在盘上有拒载档时永不可点,continue_run false 分支不可达)")
	# 对照帧:直调弹层本体(verify §C 同口径)——弹层自身渲染/文案/按钮齐全性由本帧呈现
	t._reject_note_open({"reason": "version", "version": 12})
	await _frames(4)
	var rn: Control = t.get_node_or_null("RejectNote")
	if rn == null or not rn.visible:
		notes.append("RejectNote 直调也未弹出")
	await _shot("fixexamui_title_reject.png", 12)
	t.free()
	await _frames(2)


# ============ §U 规则页(V7 标题/V16 行距) ============

func _sec_rules() -> void:
	print("---- §U rules ----")
	if not await _load_main("junior_y1"):
		return
	main.get_node("TopBar").get_meta("sys_btn").pressed.emit()
	await _shot("fixexamui_rules_top.png", 10)
	main.get_node("RulesLayer").visible = false


# ============ §I 冲动卡弹层(V5 回退终态:固定 604 居中) ============

func _sec_impulse() -> void:
	print("---- §I impulse ----")
	if not await _load_main("junior_y1"):
		return
	if G.ui_flags is Dictionary:
		G.ui_flags["choice_pending"] = {}
	G.state.impulseChoice = {"evId": "gameTempt"}
	G.state_changed.emit()
	await _shot("fixexamui_impulse.png", 10)
	G.state.impulseChoice = {}
	if main != null and main.get_node_or_null("ImpulseLayer") != null:
		main.get_node("ImpulseLayer").visible = false


# ============ §S 结算播放(V6 剧场流水 sub 8 字) ============

func _sec_settle() -> void:
	print("---- §S settle ----")
	if not await _load_main("junior_y1"):
		return
	await _skip_story()
	await _frames(90)
	for i in range(3):
		G.draw_behavior()
		await _frames(4)
	G.settle_current_round()
	await process_frame
	var pb = main.get("settle_playback")
	await _frames(16)
	var guard := 0
	while pb != null and bool(pb.get("playing")) and guard < 1200:
		guard += 1
		await process_frame
	await _frames(70)
	await _shot("fixexamui_play_final.png", 4)
