extends SceneTree
## UI 审计统一驱动（2026-12-29）：真窗口 1280×720，一次启动产出全部界面 + 信息提示帧。
##   D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/_ui_audit.gd
## 产出：../docs/评审/UI审计-20261229/frames/NN_*.png（工程外——不产生 .import 侧车、不动 ui_review/ 已入库帧）
## 纪律：走玩家真实按钮路径（after 按钮 / 拉杆 / 抽取卡），仅推进用 Game 直驱；
##       开头备份 user:// 三档、结束恢复（看门狗超时也恢复），不动存量档。

const RUN := "user://fmr_run_v9.json"
const META := "user://fmr_meta_v9.json"
const SETF := "user://fmr_settings_v1.json"
const BAK := "user://_ui_audit_bak/"
const OVERLAYS := ["ChoiceLayer", "TrackLayer", "KeepLayer", "SchoolLayer", "ResultLayer", "EndingLayer", "EpilogueLayer", "PrologueLayer", "ShopLayer", "BagLayer", "MethodsLayer", "SubjectPickLayer", "RulesLayer"]

var G
var out := ""
var n_shot := 0
var restored := false


func _initialize() -> void:
	await process_frame
	# 屏幕 1024×768 放不下 1280×720 窗口：根视口固定 1280×720 渲染（VIEWPORT 缩放），截图即 1:1 设计分辨率
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	DisplayServer.window_set_size(Vector2i(1280, 720))
	DisplayServer.window_set_position(Vector2i(0, 0))
	await process_frame
	_backup()
	var wd := Timer.new()
	wd.wait_time = 480.0
	wd.one_shot = true
	wd.timeout.connect(func():
		print("AUDIT_WATCHDOG_TIMEOUT after %d shots" % n_shot)
		_restore()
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
	out = ProjectSettings.globalize_path("res://").path_join("../docs/评审/UI审计-20261229/frames")
	DirAccess.make_dir_recursive_absolute(out)

	await _title_frames()
	await _main_frames()

	_restore()
	print("UI_AUDIT_DONE shots=%d" % n_shot)
	quit(0)


# ====================== A. 标题 ======================
func _title_frames() -> void:
	# 夹具：第 3 世 / 已见序章 / 图鉴 7 条（贴近设计稿数值便于对照）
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
	]
	G.SV.save_meta(m)
	G.start_new_life(4242)
	await process_frame
	if G.state.get("phase") == "story":
		G.story_skip()   # 新世一律从序章开始（board 为空 → load_run 拒载）；走完序章才是有效在世档
		await process_frame
	var qo = G.state.get("questOffer")
	if qo != null:
		G.accept_quest(str(qo))
	G.settle_current_round()
	await _frames(8)
	G.next_round()
	await _frames(8)

	var t = await _open_title()
	await _shot("01_title_have_save.png", 30)
	# 玩法指南：顶 / 中 / 底
	t.get_node("btn_guide").pressed.emit()
	await _shot("02_title_guide_top.png", 12)
	var sc: ScrollContainer = _find_scroll(t.get_node("GuideLayer"))
	if sc != null:
		sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value * 0.5)
		await _shot("03_title_guide_mid.png", 8)
		sc.scroll_vertical = 999999
		await _shot("04_title_guide_bottom.png", 8)
		print("guide scroll max=", sc.get_v_scroll_bar().max_value, " page=", sc.get_v_scroll_bar().page)
	t.get_node("GuideLayer").visible = false
	t.get_node("BtnDock/Row/btn_gallery").pressed.emit()
	await _shot("05_title_gallery.png", 12)
	t.get_node("GalleryLayer").visible = false
	t.get_node("BtnDock/Row/btn_settings").pressed.emit()
	await _shot("06_title_settings.png", 12)
	t.get_node("SettingsLayer").visible = false
	t.get_node("BtnDock/Row/btn_new").pressed.emit()
	await _shot("07_title_confirm_new.png", 10)
	t.get_node("ConfirmNew").get_meta("cancel").pressed.emit()
	await process_frame
	# 无档首启：复用同一标题实例刷新（立即 free 后重建会留下悬空 current_scene → 段错误）
	G.SV.clear_run()
	_rm(META)
	t.refresh_all()
	await _shot("08_title_first_launch.png", 30)
	t.queue_free()
	await process_frame
	await process_frame


func _open_title():
	var t = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(t)
	await process_frame
	await process_frame
	return t


# ====================== B. 主场景 ======================
func _main_frames() -> void:
	var scene := load("res://scenes/main.tscn")
	var main = scene.instantiate()
	root.add_child(main)
	await process_frame
	var narr: Label = main.get_node("NarrBar").get_meta("text")
	var rl: Control = main.get_node("ResultLayer")

	# ---- 序章（首世：storySeen=false）----
	G.start_new_life(4242)
	await _shot("10_prologue_first_beat.png", 12)
	var acts: Array = G.F.STORY.prologue
	var clock_act := -1
	var clock_beat := 0
	for a in range(acts.size()):
		var beats: Array = acts[a].beats
		for b in range(beats.size()):
			if str(beats[b].get("art", "")) == "clock":
				clock_act = a
				clock_beat = b
	var guard := 0
	while clock_act >= 0 and guard < 40 and (int(G.ui_flags.story_act) < clock_act or (int(G.ui_flags.story_act) == clock_act and int(G.ui_flags.story_beat) < clock_beat)):
		guard += 1
		G.story_advance()
		await process_frame
	if clock_act >= 0:
		await _shot("11_prologue_clock_beat.png", 8)
	guard = 0
	while G.state.get("phase") == "story" and guard < 40 and not _story_is_last(acts):
		guard += 1
		G.story_advance()
		await process_frame
	await _shot("12_prologue_last_beat.png", 8)
	if G.state.get("phase") == "story":
		G.story_skip()
	await _frames(4)
	_clean(main)
	await _shot("13_daily_week1.png", 90)
	print("week1 phase=%s round=%s questOffer=%s weekEvent=%s rerolls=%s draws=%s sp=%s" % [
		str(G.state.get("phase")), str(G.state.get("round")), str(G.state.get("questOffer")),
		str((G.state.get("weekEvent") if G.state.get("weekEvent") is Dictionary else {}).get("name", "无")),
		str(G.state.get("rerollsThisWeek")), str(G.state.get("weeklyDraws")), str(G.state.get("sp"))])

	# ---- 信息提示：格说明 / 悬停 / 点选 ----
	guard = 0
	while main.board_lock and guard < 200:
		guard += 1
		await process_frame
	var course_idx := -1
	var beh_idx := -1
	var board: Array = G.state.board
	for i in range(25):
		var d: Dictionary = board[i]
		if d.get("behavior") != null and beh_idx < 0:
			beh_idx = i
		elif str(d.get("kind")) == "course" and course_idx < 0:
			course_idx = i
	if course_idx >= 0:
		main._show_cell_tooltip(course_idx, main._cell_data_now(course_idx))
		await _shot("14_tip_course_cell.png", 8)
		print("tip course: ", narr.text)
	if beh_idx >= 0:
		main.board_cells[beh_idx].mouse_entered.emit()
		await _shot("15_hover_behavior_cell.png", 8)
		print("tip behavior: ", narr.text)
		main.board_cells[beh_idx].mouse_exited.emit()
		await _frames(2)
		main._on_cell_clicked(beh_idx)
		await _shot("16_select_behavior_cell.png", 8)
		print("select prompt: ", narr.text)
		main._on_cell_clicked(beh_idx)
	else:
		print("note: no behavior cell on board week1")

	# ---- 工单接取 → 督导仪气泡 ----
	var qo = G.state.get("questOffer")
	if qo != null:
		G.accept_quest(str(qo))
		await _shot("17_quest_accepted_bubble.png", 10)

	# ---- 结算：连锁演出采样 + 结算后 ----
	G.settle_current_round()
	for k in range(3):
		await _frames(14)
		await _shot("19_settle_play_%d.png" % (k + 1), 1)
	var pb = main.get("settle_playback")
	guard = 0
	while guard < 1800 and pb != null and bool(pb.get("playing")):
		guard += 1
		await process_frame
	await _shot("20_settled.png", 80)
	print("settled narr: ", narr.text)
	main._on_cell_clicked(0)
	await _shot("21_tip_click_when_settled.png", 6)
	print("click-when-settled: ", narr.text)
	main._on_settle()
	await _shot("22_tip_settle_twice.png", 6)
	print("settle-twice: ", narr.text)
	main._on_draw_pressed()
	print("draw-when-settled: ", narr.text)

	# ---- 下一周 ----
	G.next_round()
	await _frames(90)
	_clean(main)
	await _shot("23_daily_week2.png", 1)

	# ---- 拉杆：无重摇次数（静默失效核查）----
	G.state.rerollsThisWeek = 0.0
	if G.state.get("consumables") is Dictionary:
		G.state.consumables.reroll = 0.0
	var lever: Button = main.get_node("Lever")
	var before_txt: String = narr.text
	lever.pressed.emit()
	await _frames(12)
	await _shot("24_lever_pull_no_reroll.png", 1)
	await _frames(70)
	print("LEVER no-reroll: before=[%s] after=[%s] unchanged=%s spin=%s" % [before_txt, narr.text, str(before_txt == narr.text), str(G.state.get("spin"))])
	# 有重摇次数时
	G.state.rerollsThisWeek = 1.0
	G.state_changed.emit()
	await process_frame
	lever.pressed.emit()
	await _frames(6)
	await _shot("25_lever_pull_ok.png", 1)
	guard = 0
	while main.board_lock and guard < 300:
		guard += 1
		await process_frame
	await _frames(10)

	# ---- 抽取：免费耗尽 + 积分不足 ----
	G.state.weeklyDraws = 0.0
	var sp_bak = G.state.sp
	G.state.sp = 0.0
	G.state_changed.emit()
	await process_frame
	main._on_draw_pressed()
	await _shot("26_tip_draw_no_sp.png", 6)
	print("draw-no-sp: ", narr.text)
	G.state.sp = 300.0 if sp_bak == null else maxf(300.0, float(sp_bak))
	G.state.weeklyDraws = 3.0
	G.state_changed.emit()
	await process_frame

	# ---- 商城：六分区 + 积分不足态 ----
	var shop: Control = main.get_node("ShopLayer")
	G.shop_toggle(true)
	shop.visible = true
	for i in range(G.F.SHOP_SECTIONS.size()):
		shop.set_meta("cur_sec", i)
		main._shop_refresh(shop)
		await _shot("30_shop_sec%d.png" % i, 10)
	shop.set_meta("cur_sec", 1)
	G.state.sp = 0.0
	main._shop_refresh(shop)
	await _shot("31_shop_no_sp.png", 10)
	G.state.sp = 300.0
	shop.visible = false

	# ---- 背包：空 / 有暂存 / 摆放选中 / 已放置 ----
	var s: Dictionary = G.state
	var bag: Control = main.get_node("BagLayer")
	bag.visible = true
	main._bag_refresh(bag)
	await _shot("32_bag_empty.png", 10)
	var r1: Dictionary = G.buy_item("bookset")
	var r2: Dictionary = G.buy_item("gym")
	print("buy bookset=%s gym=%s stash=%s" % [str(r1.get("ok")), str(r2.get("ok")), str(s.get("bagStash"))])
	main._bag_refresh(bag)
	await _shot("33_bag_stash.png", 10)
	var stash: Array = s.get("bagStash", []) if s.get("bagStash") is Array else []
	if not stash.is_empty():
		bag.set_meta("placing", str(stash[0]))
		bag.set_meta("rot", 0)
		main._bag_refresh(bag)
		G.stage_event.emit("已选中「%s」——点网格空格放置（「旋转」换向）" % str(stash[0]), "item")
		await _shot("34_bag_placing_mode.png", 10)
		main._on_bag_place(bag, 0, 0)
		await _shot("35_bag_placed.png", 10)
		print("bag place narr: ", narr.text)
		# 已放置托盘单击 → NarrBar「双击取回」提示
		if not (s.bag.placed as Array).is_empty():
			var first_uid: String = str((s.bag.placed as Array)[0].get("id"))
			main._on_bag_occupied(bag, first_uid)
			await _shot("36_bag_takeback_hint.png", 8)
			print("bag takeback hint: ", narr.text)
	bag.visible = false
	G.shop_toggle(false)

	# ---- 方法·习惯 / 规则 / 选科冲刺 / 事件卡 / 跨世 ----
	var methods: Control = main.get_node("MethodsLayer")
	methods.visible = true
	main._methods_refresh(methods)
	await _shot("36_methods_habits.png", 10)
	methods.visible = false
	var rules: Control = main.get_node("RulesLayer")
	rules.visible = true
	await _shot("37_rules_top.png", 10)
	var rsc: ScrollContainer = _find_scroll(rules)
	if rsc != null:
		print("rules scroll max=", rsc.get_v_scroll_bar().max_value, " page=", rsc.get_v_scroll_bar().page)
		rsc.scroll_vertical = int(rsc.get_v_scroll_bar().max_value * 0.35)
		await _shot("37_rules_mid.png", 8)
		rsc.scroll_vertical = int(rsc.get_v_scroll_bar().max_value * 0.7)
		await _shot("37_rules_low.png", 8)
		rsc.scroll_vertical = 999999
		await _shot("37_rules_bottom.png", 8)
	rules.visible = false
	main._subject_pick_open("sprint", "考前冲刺卡：选择科目")
	await _shot("38_subject_pick.png", 10)
	main.get_node("SubjectPickLayer").visible = false
	var cev := {}
	for ev in G.F.WEEK_EVENTS:
		if ev is Dictionary and ev.get("options") is Array and not (ev.options as Array).is_empty():
			cev = ev
			break
	if cev.is_empty() and G.F.get("EXTRA_WEEK_EVENTS") is Array:
		for ev in G.F.EXTRA_WEEK_EVENTS:
			if ev is Dictionary and ev.get("options") is Array and not (ev.options as Array).is_empty():
				cev = ev
				break
	if not cev.is_empty():
		G.ui_flags.choice_pending = {"type": "choice", "id": str(cev.get("id")), "title": str(cev.get("name")), "text": str(cev.get("desc")), "options": cev.get("options")}
		main._choice_show()
		await _shot("39_choice_card.png", 10)
		main.get_node("ChoiceLayer").visible = false
		G.ui_flags.choice_pending = {}
	else:
		print("note: no choice event with options found")
	main._keep_show()
	await _shot("40_keep_legacy_layer.png", 10)
	main.get_node("KeepLayer").visible = false
	_clean(main)

	# ---- 自然推进到高考结局（走玩家按钮路径）----
	var shot_exam := false
	var shot_exam_p := false
	var shot_track := false
	var shot_school := false
	var shot_kinds := {}
	guard = 0
	var stuck_sig := ""
	var stuck_n := 0
	while guard < 2400:
		guard += 1
		if str(G.state.get("stageAfter")) == "ending":
			break
		var sig := "%s|%s|%s|%s" % [str(G.state.get("phase")), str(int(G.state.get("round", 0))), str(int(G.state.get("spin", 0))), str(G.state.get("settled"))]
		stuck_n = stuck_n + 1 if sig == stuck_sig else 0
		stuck_sig = sig
		if stuck_n > 300:
			print("STUCK at ", sig)
			break
		var ph := str(G.state.get("phase"))
		if ph == "exam":
			if not shot_exam:
				_clean(main)
				await _shot("41_exam_board.png", 30)
				shot_exam = true
			if bool(G.state.get("settled")) and not shot_exam_p:
				_clean(main)
				await _shot("42_exam_answered.png", 60)
				shot_exam_p = true
		if main.get_node("TrackLayer").visible and not shot_track:
			_clean(main, ["TrackLayer"])
			await _shot("43_track_pick.png", 10)
			shot_track = true
			var tr: Dictionary = G.set_track(["physics", "chemistry", "biology"])
			print("set_track ok=", str(tr.get("ok")), " err=", str(tr.get("error")))
			if not tr.get("ok"):
				main.get_node("TrackLayer").visible = false
		if ph == "result":
			var kind := str(rl.get_meta("after_kind"))
			if not shot_kinds.has(kind + str(G.state.get("stageAfter"))):
				shot_kinds[kind + str(G.state.get("stageAfter"))] = true
				_clean(main, ["ResultLayer"])
				await _shot("44_result_%s.png" % kind, 10)
			if kind == "gaokao-fail":
				G.gaokao_retry()
			else:
				(rl.get_meta("after") as Button).pressed.emit()
				await process_frame
				var sl: Control = main.get_node("SchoolLayer")
				if sl.visible:
					if not shot_school:
						_clean(main, ["SchoolLayer"])
						await _shot("45_school_pick.png", 10)
						shot_school = true
					var pick := ""
					for o in G.school_options():
						if o.eligible:
							pick = str(o.id)
							break
					if pick != "":
						sl.set_meta("pick", pick)
						(sl.get_meta("confirm") as Button).disabled = false
						(sl.get_meta("confirm") as Button).pressed.emit()
					else:
						sl.visible = false
						G.finalize_stage()
						G.start_next_run()
		elif not bool(G.state.get("settled")):
			G.settle_current_round()
		else:
			G.next_round()
		await process_frame
	print("flow end guard=%d phase=%s stageAfter=%s stageId=%s kinds=%s" % [guard, str(G.state.get("phase")), str(G.state.get("stageAfter")), str(G.state.get("stageId")), str(shot_kinds.keys())])

	# ---- 结局：报告 → 人生结局页 → 尾声 ----
	if str(G.state.get("stageAfter")) == "ending":
		_clean(main, ["ResultLayer"])
		await _shot("46_result_ending.png", 10)
		if str(rl.get_meta("after_kind")) != "gaokao-fail":
			(rl.get_meta("after") as Button).pressed.emit()
			await _shot("47_ending_layer.png", 16)
			main._epilogue_start()
			await _shot("48_epilogue_first.png", 16)
			for i in range(3):
				main._epilogue_tap()
				await _frames(8)
			await _shot("49_epilogue_beats.png", 10)
			print("epilogue visible=", main.get_node("EpilogueLayer").visible)


# ====================== 工具 ======================
func _story_is_last(acts: Array) -> bool:
	var la: int = acts.size() - 1
	return int(G.ui_flags.story_act) >= la and int(G.ui_flags.story_beat) >= (acts[la].beats as Array).size() - 1


func _clean(main: Node, keep: Array = []) -> void:
	if G.ui_flags is Dictionary:
		G.ui_flags["choice_pending"] = null
	for layer_name in OVERLAYS:
		if keep.has(layer_name):
			continue
		var ln: Node = main.get_node_or_null(layer_name)
		if ln != null:
			ln.visible = false


func _find_scroll(node: Node) -> ScrollContainer:
	if node is ScrollContainer:
		return node
	for c in node.get_children():
		var r = _find_scroll(c)
		if r != null:
			return r
	return null


func _shot(fname: String, frames: int) -> void:
	for i in range(frames):
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out.path_join(fname))
	n_shot += 1
	print("shot #%d %s" % [n_shot, fname])


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _backup() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BAK))
	for p in [RUN, META, SETF]:
		if FileAccess.file_exists(p):
			_copy(p, BAK + p.get_file())


func _restore() -> void:
	if restored:
		return
	restored = true
	for p in [RUN, META, SETF]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		if FileAccess.file_exists(BAK + p.get_file()):
			_copy(BAK + p.get_file(), p)
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(BAK)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BAK))


func _copy(from_p: String, to_p: String) -> void:
	var f := FileAccess.open(from_p, FileAccess.READ)
	var raw := f.get_as_text()
	f.close()
	var w := FileAccess.open(to_p, FileAccess.WRITE)
	w.store_string(raw)
	w.close()


func _rm(p: String) -> void:
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
