extends SceneTree
## V13 视觉审计补截:结局组(选校选中态/结局三段卡/尾声幕/许可查看)
##   APPDATA=$(mktemp -d godot-visaudit.XXXXXX) 隔离 + 窗口模式
## 产出 godot/ui_review/va_school_sel.png / va_ending_card.png / va_ending_beat1..3.png / va_ending_permitted.png

const MAIN := "res://scenes/main.tscn"

var G
var main: Node = null
var shots := 0


func _initialize() -> void:
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path().trim_suffix("/")
	if not appdata.get_file().begins_with("godot-visaudit."):
		print("END_ABORT: APPDATA not isolated")
		quit(2)
		return
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await process_frame
	var wd := Timer.new()
	wd.one_shot = true
	wd.timeout.connect(func():
		print("END_WATCHDOG shots=%d" % shots)
		quit(3))
	root.add_child(wd)
	wd.start(1800.0)
	G = root.get_node_or_null("Game")
	if G == null:
		G = Node.new()
		G.name = "Game"
		G.set_script(load("res://scripts/game.gd"))
		root.add_child(G)
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ui_review"))

	# ---- 选校选中态(fixture 850 分,junior_y3 上下文) ----
	if not await _load_main("junior_y3"):
		_finish()
		return
	_fixture_result(850.0, false)
	await _frames(6)
	var ab := main.get_node("ResultLayer").get_meta("after") as Button
	if ab != null:
		ab.pressed.emit()
	await _frames(6)
	await _shot("va_school_cards.png", 10)
	var school := main.get_node("SchoolLayer")
	var opts: Array = G.school_options()
	var pick_btn: Button = null
	# 找第一张可报卡的报考按钮
	for card in school.find_children("*", "PanelContainer", true, false):
		for b in card.find_children("*", "Button", true, false):
			var bb := b as Button
			if bb != null and bb.is_visible_in_tree() and bb.text.contains("报考") and not bb.disabled:
				pick_btn = bb
				break
		if pick_btn != null:
			break
	if pick_btn != null:
		pick_btn.pressed.emit()
		await _frames(6)
		await _shot("va_school_sel.png", 10)
	else:
		print("no pick button; opts=%d" % opts.size())

	# ---- 结局三段卡(fixture 式:高考落榜 result 直接 finalize,免真实推进) ----
	if not await _load_main("senior_y3"):
		_finish()
		return
	_fixture_ending()
	G.finalize_stage()
	await _frames(6)
	var el := main.get_node("EndingLayer")
	# 复刻 ResultLayer after handler:先 hide(ResultLayer 树序在 EndingLayer 之上,不藏会盖住)+ _ending_refresh + show
	main.get_node("ResultLayer").visible = false
	main._ending_refresh(el)
	el.visible = true
	await _frames(10)
	await _shot("va_ending_card.png", 16)
	var nb := el.get_meta("next") as Button
	if nb != null:
		nb.pressed.emit()
		await _frames(12)
		for i in range(3):
			await _shot("va_ending_beat%d.png" % (i + 1), 10)
			main._epilogue_tap()
			await _frames(12)
	if el.visible:
		# 尾声拍推进可能已弹「带什么回下一轮训练」(KeepLayer)——关掉再切证书视图
		var kl := main.get_node_or_null("KeepLayer")
		if kl != null:
			kl.visible = false
		main._show_certificate()
		await _shot("va_ending_permitted.png", 10)
	_finish()


func _finish() -> void:
	print("END_DONE shots=%d" % shots)
	quit(0)


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _shot(fname: String, frames: int = 8) -> void:
	for i in range(frames):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null and (img.get_width() != 1280 or img.get_height() != 720):
		DisplayServer.window_set_size(Vector2i(1280, 720))
		for i in range(6):
			await process_frame
		await RenderingServer.frame_post_draw
		img = root.get_texture().get_image()
	if img != null and not img.is_empty() and img.save_png(ProjectSettings.globalize_path("res://ui_review".path_join(fname))) == OK:
		shots += 1
		print("FRAME %s" % fname)


func _load_main(stage_id: String) -> bool:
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
		return false
	for i in range(4):
		await process_frame
	main = current_scene
	return main != null


## 高考落榜 result 夹具(触发 relapse 系结局+三段卡;rank 0 无保底=failed)
func _fixture_ending() -> void:
	var subjects := ["chinese", "math", "english", "physics", "chemistry", "biology"]
	var s: Dictionary = G.state
	s.phase = "result"
	s.stageAfter = "ending"
	s.examType = "gaokao"
	s.examSubjects = subjects.duplicate()
	s.exam = {"examType": "gaokao", "subjects": subjects.duplicate(), "pool": []}
	s.makeupFrom = ""
	s.makeupBail = false
	s.result = {"examType": "gaokao", "scores": {"chinese": 28.0, "math": 30.0, "english": 76.0, "physics": 1.0, "chemistry": 0.0, "biology": 0.0},
		"total": 135.0, "full": 900.0, "tier": {"id": "fixture", "name": "落榜线", "rank": 0}}
	G.state_changed.emit()


func _fixture_result(total: float, bail: bool) -> void:
	var subjects := ["chinese", "math", "english"]
	var s: Dictionary = G.state
	s.phase = "result"
	s.stageAfter = "school"
	s.examType = "zhongkao"
	s.examSubjects = subjects.duplicate()
	s.exam = {"examType": "zhongkao", "subjects": subjects.duplicate(), "pool": []}
	s.makeupFrom = "zhongkao" if bail else ""
	s.makeupBail = bail
	s.result = {"examType": "zhongkao", "scores": {"chinese": total, "math": total, "english": total},
		"total": total, "full": 900.0, "tier": {"id": "fixture", "name": "夹具档位", "rank": 1}}
	G.state_changed.emit()


func _drive_until(cond: Callable, max_steps: int, tag: String) -> bool:
	var guard := 0
	var stuck_sig := ""
	var stuck_n := 0
	while guard < max_steps:
		guard += 1
		if cond.call():
			return true
		var s: Dictionary = G.state
		if s == null or s.is_empty():
			return false
		var sig := "%s|%s|%s|%s" % [str(s.get("phase")), str(int(s.get("round", 0))), str(int(s.get("spin", 0))), str(int(s.get("dayIndex", 0)))]
		stuck_n = stuck_n + 1 if sig == stuck_sig else 0
		stuck_sig = sig
		if stuck_n > 80:
			print("STUCK %s sig=%s" % [tag, sig])
			return false
		if str(s.get("phase")) == "story":
			G.story_skip()
		elif str(s.get("phase")) == "result":
			var kind := str(s.get("resultKind", ""))
			if kind == "makeup-offer":
				G.start_makeup()
			elif kind == "gaokao-fail":
				G.gaokao_retry()
			elif str(s.get("stageAfter")) == "school":
				var pick := ""
				for o in G.school_options():
					if bool(o.get("eligible")):
						pick = str(o.get("id"))
						break
				if pick == "":
					for o in G.school_options():
						if bool(o.get("bailed", false)):
							pick = str(o.get("id"))
							break
				if pick == "":
					var allopts: Array = G.school_options()
					if not allopts.is_empty():
						pick = str(allopts[0].get("id"))
				if pick != "":
					G.choose_school(pick)
				G.finalize_stage()
				G.start_next_run()
			else:
				G.finalize_stage()
				G.start_next_run()
		elif not bool(s.get("settled")):
			G.settle_current_round()
		else:
			G.next_round()
		if G.ui_flags is Dictionary:
			G.ui_flags["choice_pending"] = {}
		if guard % 150 == 0:
			print("DRIVE %s g=%d phase=%s" % [tag, guard, str(s.get("phase"))])
		await process_frame
	print("EXHAUSTED %s" % tag)
	return false
