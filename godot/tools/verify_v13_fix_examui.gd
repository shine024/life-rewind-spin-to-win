extends SceneTree
## V13 修复批验收(视觉审计 P1×4+P2×8+考试仪表盘+初高中考试主题;headless):
##   scratch=$(mktemp -d "${TMPDIR:-/tmp}/godot-fixexamui.XXXXXX")
##   APPDATA=$(cygpath -am "$scratch") Godot --headless --path godot --script res://tools/verify_v13_fix_examui.gd
## 窗口截图:去掉 --headless 并追加 `-- --capture`(帧入 godot/ui_review/fixexamui_*.png)。
## 覆盖:
##   §A 主题表静态:THEMES 两学段键齐/stage_key 映射/主科表/color_of 回退(零引擎)
##   §B P1① 守卫:月考日(W3D5)落题格带 question 字典(引擎侧根因修复)+board_cell 空/缺键题面渲染不炸不空
##   §C P1③ 拒载提示:last_reject 记录(version/corrupt/坏 JSON)+标题弹层文案+「开始新训练」路由+按钮路径端到端(登记项修复)
##   §D 考试仪表盘(senior/junior 两学段):考试态右栏独占切换+真条形+九科格(主科突出)+已解/确定性+增益按钮+主题底色
##   §E 主题切换:日常态还原羊皮纸+月考日(daily 相位)不套主题但盘头有徽标+日历格强调色
##   §G 考试日剧场接线(登记项修复组4):真实链 settle→盘面回放→band——月考→exam_monthly/期末→exam_final/
##      分班考→exam_zhongkao/Boss 高考(exam)→exam_gaokao/teach 日教室底图防残留
##   §H 放榜演出+横幅让位(V14 快赢批 QW2/QW3):判卷产物(逐科聚合线+📊 快照/🎓 成绩)进 summary.lines;
##      分班考 W1D1(开学 note 滞留首周的确定性复现帧)横幅=放榜线,不再播「📖 学期开学」
##   §F P2 静态:rules 标题/title 版本口径/V17 空档卡/V2 剧场墨底垫层/V6 截 8 字/V12 Lv 整数/V11 换课禁用
## 边界:W1(高一开局分班考 W1D1 空盘空判)属引擎域——只登记不测(主控定夺,本批不修)。

const MAIN := "res://scenes/main.tscn"
const TITLE := "res://scenes/title.tscn"
const ETS := preload("res://scripts/ui/exam_theme.gd")
const BCS := preload("res://scripts/ui/board_cell.gd")
const UK := preload("res://scripts/ui/ui_kit.gd")

var G
var main: Node = null
var capture := false
var fails: Array[String] = []
var checks := 0


func _initialize() -> void:
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path().trim_suffix("/")
	var user_dir := ProjectSettings.globalize_path("user://").replace("\\", "/").simplify_path().trim_suffix("/")
	if not appdata.get_file().begins_with("godot-fixexamui.") or not DirAccess.dir_exists_absolute(appdata) \
			or not user_dir.to_lower().begins_with(appdata.to_lower() + "/"):
		_setup_error("Refusing to run: use a fresh godot-fixexamui.* APPDATA; user:// is %s" % user_dir)
		return
	capture = "--capture" in OS.get_cmdline_user_args()
	if capture and DisplayServer.get_name() == "headless":
		_setup_error("--capture requires the windowed renderer (drop --headless)")
		return
	print("Isolated user:// = %s" % user_dir)
	await process_frame
	var watchdog := Timer.new()
	watchdog.one_shot = true
	watchdog.timeout.connect(func(): _setup_error("verify_v13_fix_examui timed out"))
	root.add_child(watchdog)
	watchdog.start(120.0)
	G = root.get_node_or_null("Game")
	if G == null:
		G = Node.new()
		G.name = "Game"
		G.set_script(load("res://scripts/game.gd"))
		root.add_child(G)
	await process_frame
	if G.F == null or G.SV == null:
		_setup_error("Game did not initialize")
		return
	_a_theme_statics()
	await _b_question_guard()
	await _c_reject_note()
	await _d_exam_dashboard("senior_y1", "senior")
	await _d_exam_dashboard("junior_y1", "junior")
	await _e_theme_daily_restore()
	await _g_exam_theater()
	await _h_exam_release()
	await _f_p2_statics()
	watchdog.queue_free()
	if is_instance_valid(current_scene):
		unload_current_scene()
	await process_frame
	_finish()


func _setup_error(msg: String) -> void:
	printerr("SETUP_ERROR  %s" % msg)
	quit(2)


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		fails.append(label)
	return ok


func _finish() -> void:
	if fails.is_empty():
		print("FIXEXAMUI: %d checks, 0 failures — ALL PASS" % checks)
		quit(0)
	else:
		for x in fails:
			printerr("FAIL  %s" % x)
		print("FIXEXAMUI: %d checks, %d failures" % [checks, fails.size()])
		quit(1)


func _shot(fname: String) -> void:
	if not capture:
		return
	# 截图卫生:真实开局链可能掷出冲动/选择弹层(_load_main begin_life 非确定性),不清会盖住目标帧
	if G != null and G.state is Dictionary:
		G.state["impulseChoice"] = {}
	if G != null and G.ui_flags is Dictionary:
		G.ui_flags["choice_pending"] = {}
	if is_instance_valid(main) and main != null:
		for ln in ["ImpulseLayer", "ChoiceLayer"]:
			var n: Node = main.get_node_or_null(ln)
			if n != null:
				n.visible = false
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	# 窗口自愈(视觉审计批 §二-1 口径):本机屏 1024×768 把窗口 clamp 到 1028×578,
	# 场景就绪后 window_set_size(1280,720) 生效——非全尺寸即重设再截。
	if img != null and (img.get_width() != 1280 or img.get_height() != 720):
		DisplayServer.window_set_size(Vector2i(1280, 720))
		for i in range(6):
			await process_frame
		await RenderingServer.frame_post_draw
		img = root.get_texture().get_image()
	var png := "res://ui_review".path_join(fname)
	if img != null and not img.is_empty() and img.save_png(ProjectSettings.globalize_path(png)) == OK:
		print("FRAME  %s" % ProjectSettings.globalize_path(png))
	else:
		fails.append("截图失败 %s" % fname)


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
	if not _check(change_scene_to_file(MAIN) == OK, "主场景加载"):
		return false
	for i in range(4):
		await process_frame
	main = current_scene
	return _check(main != null and main.scene_file_path == MAIN, "主场景就绪")


## exam 态 fixture(在 _load_main 之上覆写;bars/题面满足仪表盘与主题断言)
func _exam_fixture() -> void:
	var s: Dictionary = G.state
	s.phase = "exam"
	s.examType = "gaokao"
	var subjects := ["chinese", "math", "english", "physics"]
	s.examSubjects = subjects.duplicate()
	s.exam = {
		"examType": "gaokao", "subjects": subjects.duplicate(),
		"bars": {"k": {"chinese": 70.0, "math": 50.0, "english": 80.0}, "l": 55.0, "s": 66.0, "kUse": {"math": -8.0}, "lUse": -3.0},
		"solvedQids": {"q10": true, "q12": true}, "answered": 5.0, "pool": [], "scores": {}, "total": 120.0,
		"sprintSubject": null, "sprintMult": 1.1, "full": {}, "finished": false, "rawTotal": 120.0, "rawBySubject": {},
	}
	for i in range(25):
		s.board[i] = {"kind": "empty", "content": null, "bclass": null, "behavior": null, "question": null, "replacedBy": null}
	var qdefs := [[10, "chinese", false, false], [11, "math", false, false], [12, "english", true, false], [15, "physics", false, false], [16, "math", false, true], [17, "english", false, false], [20, "chinese", false, false], [21, "math", true, false], [22, "english", false, false]]
	for qd in qdefs:
		s.board[qd[0]] = {"kind": "question", "content": qd[1], "bclass": null, "behavior": null, "replacedBy": null,
			"question": {"id": "q%d" % qd[0], "subject": qd[1], "name": "题面", "base": 30.0, "simple": qd[2], "hard": qd[3], "calc": false, "icon": "📘", "solved": (qd[0] == 10 or qd[0] == 12)}}
	s.board[6] = {"kind": "behavior", "content": null, "bclass": "gen", "behavior": {"id": "solve", "tier": 1, "uid": "s2", "notes": []}, "question": null, "replacedBy": null}
	s.consumables = {"sprint": 1.0}
	s.prep = 12.0
	s.examPrepUsed = false


# ============ §A 主题表静态 ============
func _a_theme_statics() -> void:
	for key in ["junior", "senior"]:
		var t: Dictionary = ETS.THEMES.get(key, {})
		_check(not t.is_empty(), "§A 主题 %s 存在" % key)
		for f in ["cell_bg", "question_bg", "empty_bg", "border", "ink", "panel_bg", "panel_border", "narrbar", "accent", "bar_fill", "bar_track"]:
			_check(t.has(f), "§A %s.%s 键齐" % [key, f])
	_check(ETS.stage_key("junior_y1") == "junior" and ETS.stage_key("junior_y3") == "junior", "§A stage_key 初中→junior")
	_check(ETS.stage_key("senior_y1") == "senior" and ETS.stage_key("senior_y3") == "senior", "§A stage_key 高中→senior")
	_check(ETS.stage_key("weird_x") == "junior", "§A stage_key 未知学段回退 junior")
	_check(ETS.CORE_SUBJECTS == ["chinese", "math", "english"], "§A 主科=语数英")
	_check(str(ETS.THEMES["junior"]["narrbar"]) != str(ETS.THEMES["senior"]["narrbar"]), "§A 两学段公式行底色不同")
	_check(str(ETS.theme_of({"stageId": "senior_y2"}).get("ink")) != "", "§A theme_of 缺键回退链补齐")
	_check(ETS.exam_phase({"phase": "exam"}) and not ETS.exam_phase({"phase": "daily"}), "§A 主题只套 exam 相位")


# ============ §B P1① 守卫 ============
func _b_question_guard() -> void:
	# 引擎侧:月考日(W3D5)落题格必须带 question 字典(V1 根因=只写 kind/content → bool(null) 炸)
	if not await _load_main("junior_y1"):
		return
	var s: Dictionary = G.state
	s.round = 3.0
	s.dayIndex = 5.0
	# 月考转题格只转非课格(引擎 2765:course/question 跳过)——盘需含玩耍/行为/空格;真实日盘结构
	for i in range(25):
		s.board[i] = {"kind": "course", "content": "chinese", "bclass": null, "behavior": null, "question": null, "replacedBy": null}
	s.board[0] = {"kind": "play", "content": "reading", "bclass": null, "behavior": null, "question": null, "replacedBy": null}
	s.board[1] = {"kind": "behavior", "content": null, "bclass": "gen", "behavior": {"id": "listen", "tier": 1, "uid": "s1", "notes": []}, "question": null, "replacedBy": null}
	s.board[2] = {"kind": "empty", "content": null, "bclass": null, "behavior": null, "question": null, "replacedBy": null}
	var evs: Array = G.F.setup_day(s, G.rng)
	_check(str(G.F.day_kind_of(s)) == "monthly", "§B W3D5=月考日(dayKind=%s)" % str(G.F.day_kind_of(s)))
	_check(evs.any(func(e): return str(e.get("type")) == "examDay"), "§B setup_day 产 examDay 事件")
	var q_cells := 0
	var with_q := 0
	for i in range(25):
		if str(s.board[i].get("kind")) == "question":
			q_cells += 1
			if s.board[i].get("question") is Dictionary and not (s.board[i].question as Dictionary).is_empty():
				with_q += 1
	_check(q_cells >= 1, "§B 月考日落至少 1 考题格(实际 %d)" % q_cells)
	_check(q_cells == with_q, "§B 全部考题格带 question 字典(%d/%d)——V1 根因闭合" % [with_q, q_cells])
	# 渲染侧:空/缺键题面不炸不空(此前 bool(null) 炸断 _redraw=题格空白)
	var c1 = BCS.new()
	c1.setup(0, {"kind": "question", "content": "math", "bclass": null, "behavior": null, "question": {}, "replacedBy": null})
	var texts: Array = _cell_texts(c1)
	_check(texts.any(func(t: String): return t.contains("题")), "§B 空题面渲染回退「📝题」不空(实际 %s)" % str(texts))
	var c2 = BCS.new()
	c2.setup(0, {"kind": "question", "content": "math", "bclass": null, "behavior": null, "question": null, "replacedBy": null})
	var texts2: Array = _cell_texts(c2)
	_check(texts2.any(func(t: String): return t.contains("题")), "§B question=null 渲染回退不炸")
	var c3 = BCS.new()
	c3.setup(0, {"kind": "question", "content": "math", "bclass": null, "behavior": null, "question": {"name": "数列题", "base": 30.0, "icon": "🔢", "solved": true}, "replacedBy": null})
	var texts3: Array = _cell_texts(c3)
	_check(texts3.any(func(t: String): return t.contains("✔")), "§B 已解题 ✔ 标记渲染")
	_check(texts3.any(func(t: String): return t.contains("30")), "§B Boss 局题面基础分显示")


func _cell_texts(c: Control) -> Array:
	var out: Array = []
	for l in c.find_children("*", "Label", true, false):
		out.append(str((l as Label).text))
	return out


# ============ §C P1③ 拒载提示 ============
func _c_reject_note() -> void:
	if not await _load_main():
		return
	G.SV.save_run(G.state)
	var ok_state: Dictionary = G.SV.load_run()
	_check(ok_state != null and (G.SV.last_reject as Dictionary).is_empty(), "§C 合法档 load_run 成功且 last_reject 清空")
	var broken: Dictionary = ok_state.duplicate(true)
	broken["version"] = 12
	G.SV.save_run(broken)
	var r1 = G.SV.load_run()
	_check(r1 == null, "§C 版本不符拒载 return null")
	_check(int(G.SV.last_reject.get("version")) == 12 and str(G.SV.last_reject.get("reason")) == "version", "§C last_reject 记录 version=12/reason=version")
	var corrupt: Dictionary = ok_state.duplicate(true)
	corrupt["version"] = int(G.F.VERSION)
	corrupt["board"] = 42
	G.SV.save_run(corrupt)
	G.SV.load_run()
	_check(str(G.SV.last_reject.get("reason")) == "corrupt", "§C 结构损坏记 reason=corrupt")
	# 登记项修复(fixexamui §八①):文件在盘但坏 JSON/空文件——同样记 corrupt(此前返回 null 且无记录,按下继续无提示)
	var fj := FileAccess.open(G.SV.RUN_PATH, FileAccess.WRITE)
	fj.store_string("{not json")
	fj.close()
	G.SV.load_run()
	_check(G.SV.load_run() == null and str(G.SV.last_reject.get("reason")) == "corrupt", "§C 坏 JSON/空文件也记 corrupt(登记项修复)")
	# 标题弹层:可见+文案+路由
	if is_instance_valid(current_scene):
		unload_current_scene()
		await process_frame
	G.reset_ui_flags()
	G.meta = G.F.default_meta()
	G.meta.storySeen = true
	if not _check(change_scene_to_file(TITLE) == OK, "标题场景加载"):
		return
	for i in range(4):
		await process_frame
	var title := current_scene
	title._reject_note_open({"reason": "version", "version": 12})
	await process_frame
	var rn: Control = title.get_node_or_null("RejectNote")
	_check(rn != null and rn.visible, "§C 拒载弹层可见")
	if rn != null:
		var texts: Array = []
		for l in rn.find_children("*", "Label", true, false):
			texts.append(str((l as Label).text))
		_check(texts.any(func(t: String): return t.contains("旧版本存档不支持")), "§C 弹层文案含「旧版本存档不支持」")
		_check(texts.any(func(t: String): return t.contains("v12") and t.contains("v%d" % int(G.F.VERSION))), "§C 弹层带版本号口径")
		var found_ok: Button = null
		var found_cancel := false
		for b in rn.find_children("*", "Button", true, false):
			if str((b as Button).text) == "开始新训练":
				found_ok = b
			if str((b as Button).text) == "知道了":
				found_cancel = true
		_check(found_ok != null, "§C 确认钮「开始新训练」在")
		_check(found_cancel, "§C 取消钮「知道了」在")
		if found_ok != null:
			found_ok.pressed.emit()
			await process_frame
			_check(not (G.state as Dictionary).is_empty() and str(G.state.get("phase")) != "",
				"§C 确认后开新世(state 就绪 phase=%s)" % str(G.state.get("phase")))
	# 登记项修复(fixexamui §八①):按钮路径端到端——拒载档在盘时「继续人生」可点,按下弹拒载层
	# (旧判定 has_save=读档成功,拒载档按钮 disabled,弹层经按钮永不可达)
	if is_instance_valid(current_scene):
		unload_current_scene()
		await process_frame
	G.reset_ui_flags()
	G.meta = G.F.default_meta()
	G.meta.storySeen = true
	G.SV.save_run(broken)   # version=12 拒载档回盘
	if not _check(change_scene_to_file(TITLE) == OK, "§C 标题场景加载(按钮路径)"):
		return
	for i in range(4):
		await process_frame
	var title2 := current_scene
	_check(bool(title2.has_save), "§C 拒载档在盘 has_save=true(文件存在语义)")
	var cont2: Button = title2.get_node("BtnDock/Row/btn_continue")
	_check(not cont2.disabled, "§C 拒载档在盘「继续人生」可点")
	_check((title2.run_data as Dictionary).is_empty(), "§C 拒载档 run_data 退化为空快照(便签走占位)")
	var note2_texts: Array = []
	for l in (title2.get_node("ArchiveNote") as Control).find_children("*", "Label", true, false):
		note2_texts.append(str((l as Label).text))
	_check(note2_texts.any(func(t: String): return t.contains("当前版本无法读取")), "§C 拒载档便签占位说明(实际 %s)" % str(note2_texts))
	cont2.pressed.emit()
	await process_frame
	var rn2: Control = title2.get_node_or_null("RejectNote")
	_check(rn2 != null and rn2.visible, "§C 按钮路径拒载弹层弹出(端到端)")
	if rn2 != null and rn2.visible:
		var know2: Button = null
		for b in rn2.find_children("*", "Button", true, false):
			if str((b as Button).text) == "知道了":
				know2 = b
		_check(know2 != null, "§C 按钮路径弹层「知道了」在")
		if know2 != null:
			know2.pressed.emit()
			await process_frame
			_check(not rn2.visible, "§C 按钮路径弹层可关闭")


# ============ §G 考试日剧场接线(登记项修复组4) ============
## 真实链核查:G.settle_current_round→settle_playback 盘面回放(_skip 快进)→_after_daily_replay band 分流——
## 月考→exam_monthly / 期末→exam_final / 分班考→exam_zhongkao / 非考试日教室底图;Boss 高考走 _refresh 既有分流。
func _g_exam_theater() -> void:
	# 月考:junior_y1 W3D5
	if not await _load_main("junior_y1"):
		return
	var s: Dictionary = G.state
	s.round = 3.0
	s.dayIndex = 5.0
	G.F.setup_day(s, G.rng)
	_check(str(G.F.day_kind_of(s)) == "monthly", "§G junior W3D5=月考日")
	if not await _g_settle_band("exam_monthly", "月考"):
		return
	await _shot("v14_exam_theater_monthly.png")
	# 期末:junior_y1 W6D4
	if not await _load_main("junior_y1"):
		return
	s = G.state
	s.round = 6.0
	s.dayIndex = 4.0
	G.F.setup_day(s, G.rng)
	_check(str(G.F.day_kind_of(s)) == "final", "§G junior W6D4=期末日")
	if not await _g_settle_band("exam_final", "期末"):
		return
	await _shot("v14_exam_theater_final.png")
	# 分班考:senior_y1 W1D1(组2 修复后有题格+判卷线)
	if not await _load_main("senior_y1"):
		return
	s = G.state
	_check(str(G.F.day_kind_of(s)) == "placement", "§G senior W1D1=分班考日")
	if not await _g_settle_band("exam_zhongkao", "分班考"):
		return
	await _shot("v14_exam_theater_placement.png")
	# Boss 高考:senior_y3 unit2(phase=exam)走 _refresh settled 分流(既有路径,day_kind=exam→gaokao 图)
	if not await _load_main("senior_y3"):
		return
	_exam_fixture()
	s = G.state
	s.unitIndex = 2.0
	s.settled = true
	s.lastSummary = {"lines": [{"type": "exam", "text": "📝 高考作答：已解 2/5 题", "tone": "info"}]}
	(main.get("stage_band") as Control).set_meta("played", "")
	main._refresh()
	await process_frame
	_check(str(G.F.day_kind_of(s)) == "exam", "§G senior_y3 unit2=exam Boss 日型")
	var comp_g: Control = (main.get("stage_band") as Control).get_meta("stage_comp")
	_check(comp_g.current_scene_id == "exam_gaokao", "§G Boss 高考(exam)→exam_gaokao(实际 %s)" % comp_g.current_scene_id)
	await _shot("v14_exam_theater_gaokao.png")
	# 非考试日:teach 日只换教室底图(防考试图残留过夜;月分四季/课型/晚自习走 #17 映射)
	if not await _load_main("junior_y1"):
		return
	s = G.state
	s.round = 3.0
	s.dayIndex = 2.0
	G.F.setup_day(s, G.rng)
	_check(str(G.F.day_kind_of(s)) == "teach", "§G junior W3D2=teach 日")
	(main.get("stage_band") as Control).get_meta("stage_comp").set_scene_for_event(
		"course", "", "", str(s.get("stageId", "")), false, "monthly", int(G.F.era_month(s)))   # 先摆考试图当残留现场
	if not await _g_settle_band_classroom("teach 日"):
		return
	await _shot("v14_exam_theater_teach.png")


## 结算→快进回放→断 band 场景(考试族)——走真实 UI 链 main._on_daily_action
func _g_settle_band(expected: String, label: String) -> bool:
	var band: Control = main.get("stage_band")
	var comp: Control = band.get_meta("stage_comp")
	G.state.hand = []   # 清负向手牌(开局盘可能掷负卡,拦结算)
	main._on_daily_action()
	if not _check(G.state.get("settled") == true, "§G[%s] settle_current_round 成功" % label):
		return false
	var playback = main.get("settle_playback")
	_check(playback != null and playback.playing, "§G[%s] 盘面回放播放中" % label)
	if playback != null and playback.playing:
		playback._skip()   # 快进=自然收尾路径(_fire_done→_after_daily_replay)
		await process_frame
		await process_frame
	_check(comp.current_scene_id == expected, "§G[%s] 剧场带场景→%s(实际 %s)" % [label, expected, comp.current_scene_id])
	return comp.current_scene_id == expected


## 结算→快进回放→断 band 场景(非考试日:教室族底图,防考试图残留)
func _g_settle_band_classroom(label: String) -> bool:
	var band: Control = main.get("stage_band")
	var comp: Control = band.get_meta("stage_comp")
	_check(comp.current_scene_id == "exam_monthly", "§G[%s] 前置:考试日图残留现场(实际 %s)" % [label, comp.current_scene_id])
	G.state.hand = []
	main._on_daily_action()
	if not _check(G.state.get("settled") == true, "§G[%s] settle_current_round 成功" % label):
		return false
	var playback = main.get("settle_playback")
	if playback != null and playback.playing:
		playback._skip()
		await process_frame
		await process_frame
	var sid := str(comp.current_scene_id)
	var classroom_ok := sid in ["classroom_spring", "classroom_summer", "classroom_autumn", "classroom_winter", "lesson_math", "lesson_english", "lab_science", "evening_selfstudy"]
	_check(classroom_ok, "§G[%s] 底图换教室族(实际 %s,不再残留考试图)" % [label, sid])
	return classroom_ok


# ============ §H 放榜演出+横幅让位(V14 快赢批 QW2/QW3) ============
## QW2 判卷产物追加进 summary.lines（逐科聚合线=examKnowledgeGains 科数、📊 快照线在列）；
## QW3 分班考 W1D1 横幅让位——band.banner_text 必须是放榜线（🎓/📊），不再被「📖 学期开学」滞留线占用
func _h_exam_release() -> void:
	# 月考:junior_y1 W3D5——放榜线进 summary.lines
	if not await _load_main("junior_y1"):
		return
	var s: Dictionary = G.state
	s.round = 3.0
	s.dayIndex = 5.0
	G.F.setup_day(s, G.rng)
	_check(str(G.F.day_kind_of(s)) == "monthly", "§H junior W3D5=月考日")
	s.hand = []
	main._on_daily_action()
	if not _check(G.state.get("settled") == true, "§H[月考] settle_current_round 成功"):
		return
	var sum_h: Dictionary = G.state.get("lastSummary")
	var lines_h: Array = sum_h.get("lines") if sum_h.get("lines") is Array else []
	var snap_n := 0
	var subj_n := 0
	for l in lines_h:
		if l is Dictionary and str(l.get("type", "")) == "exam":
			var txt := str(l.get("text", ""))
			if txt.begins_with("📊"):
				snap_n += 1
			elif txt.contains("月考·") and not txt.contains("答"):
				subj_n += 1
	_check(snap_n >= 1, "§H[月考] 放榜线进 summary.lines:📊 学力快照在列(实际 %d)" % snap_n)
	var gains_h: Dictionary = sum_h.get("examKnowledgeGains", {})
	_check(subj_n == gains_h.size(), "§H[月考] 逐科聚合放榜线=答题所得科数(%d==%d)" % [subj_n, gains_h.size()])
	var playback = main.get("settle_playback")
	if playback != null and playback.playing:
		playback._skip()
		await process_frame
		await process_frame
	await _shot("v14_exam_release_monthly.png")
	# 分班考:senior_y1 W1D1——横幅让位(开学 note 滞留首周的确定性复现帧)
	if not await _load_main("senior_y1"):
		return
	s = G.state
	_check(str(G.F.day_kind_of(s)) == "placement", "§H senior W1D1=分班考日")
	s.hand = []
	main._on_daily_action()
	if not _check(G.state.get("settled") == true, "§H[分班考] settle_current_round 成功"):
		return
	playback = main.get("settle_playback")
	if playback != null and playback.playing:
		playback._skip()
		await process_frame
		await process_frame
	var banner_txt := str((main.get("stage_band") as Control).get_meta("banner_text", ""))
	_check(not banner_txt.begins_with("📖 学期开学"), "§H[分班考] 横幅让位:不再播开学说明(实际「%s」)" % banner_txt)
	_check(banner_txt.begins_with("🎓") or banner_txt.begins_with("📊") or banner_txt.contains("分班考·"),
		"§H[分班考] 横幅=放榜线(🎓/📊/逐科聚合,实际「%s」)" % banner_txt)
	await _shot("v14_exam_release_placement.png")
func _d_exam_dashboard(stage_id: String, key: String) -> void:
	if not await _load_main(stage_id):
		return
	_exam_fixture()
	main._refresh()
	await process_frame
	var right: Control = main.get_node("Supervision")
	var vb: Control = right.get_meta("vb")
	var ex_panel: Control = right.get_meta("exam_panel")
	_check(not vb.visible, "§D[%s] 日常面板(chips/物品档/池)隐藏" % key)
	_check(ex_panel.visible, "§D[%s] 考试统计面板可见" % key)
	# 真条形:体力 66/逻辑 55-3=52
	var bar_meta: Array = right.get_meta("exam_bars")
	_check(bar_meta.size() == 2, "§D[%s] 条形×2" % key)
	var fill0: ColorRect = bar_meta[0]["fill"]
	var fill1: ColorRect = bar_meta[1]["fill"]
	_check(absf(fill0.anchor_right - 0.66) < 0.001, "§D[%s] 体力条 66%%(实际 %.3f)" % [key, fill0.anchor_right])
	_check(absf(fill1.anchor_right - 0.52) < 0.001, "§D[%s] 逻辑条 52%%(l=55+lUse=-3;实际 %.3f)" % [key, fill1.anchor_right])
	_check(str((bar_meta[0]["val"] as Label).text) == "66" and str((bar_meta[1]["val"] as Label).text) == "52", "§D[%s] 条形数值标签" % key)
	# 九科格:恒 9(缺科 exp/7.3 纯函数补齐);主科 3 格 accent 框
	var grid: GridContainer = right.get_meta("exam_grid")
	_check(grid.get_child_count() == int(G.F.SUBJECT_IDS.size()), "§D[%s] 知识格=SUBJECT_IDS 数(实际 %d/%d)" % [key, grid.get_child_count(), int(G.F.SUBJECT_IDS.size())])
	var core_hi := 0
	var core_n := 0
	for sid in G.F.SUBJECT_IDS:
		if ETS.CORE_SUBJECTS.has(sid):
			core_n += 1
	for cp in grid.get_children():
		var sb := (cp as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
		if sb != null and sb.border_color == Color(str(ETS.THEMES[key]["accent"])):
			core_hi += 1
	_check(core_hi == core_n and core_n == 3, "§D[%s] 主科 %d 格突出框(实际 %d)" % [key, core_n, core_hi])
	# 已解/已答/确定性行
	var prog: Label = right.get_meta("exam_prog")
	_check(prog.text.contains("已解 2/5"), "§D[%s] 已解 2/5(solvedQids/answered;实际 %s)" % [key, prog.text])
	_check(prog.text.contains("答对率 40%"), "§D[%s] 答对率(实际 %s)" % [key, prog.text])
	_check(prog.text.contains("确定性基准"), "§D[%s] 确定性基准显示" % key)
	_check(str((right.get_meta("exam_check") as Label).text).contains("检查"), "§D[%s] 检查递进提示行" % key)
	# 增益按钮:冲刺卡可达
	var gain_hb: HBoxContainer = right.get_meta("exam_gain_hb")
	var btn_txts: Array = []
	for b in gain_hb.find_children("*", "Button", true, false):
		btn_txts.append(str((b as Button).text))
	_check(btn_txts.any(func(t: String): return t.contains("冲刺卡")), "§D[%s] 冲刺卡按钮可达(实际 %s)" % [key, str(btn_txts)])
	# 主题色:右栏面板底/旁白条底
	var rsb := right.get_theme_stylebox("panel") as StyleBoxFlat
	_check(rsb != null and rsb.bg_color == Color(str(ETS.THEMES[key]["panel_bg"])), "§D[%s] 右栏面板底=主题" % key)
	var nsb := main.get_node("NarrBar").get_theme_stylebox("panel") as StyleBoxFlat
	_check(nsb != null and nsb.bg_color == Color(str(ETS.THEMES[key]["narrbar"])), "§D[%s] 公式行(旁白条)底=主题" % key)
	# 登记项修复(fixexamui §八②):4 处硬编码 C_INK 标签(面板标题/条形行名/条形端数值/已解行)按主题 ink 重挂
	var t_ink := Color(str(ETS.THEMES[key]["ink"]))
	_check((right.get_meta("exam_title") as Label).get_theme_color("font_color") == t_ink, "§D[%s] 面板标题字色=主题 ink" % key)
	var bars_ink_ok := true
	for m2 in right.get_meta("exam_bars"):
		if (m2["nm"] as Label).get_theme_color("font_color") != t_ink or (m2["val"] as Label).get_theme_color("font_color") != t_ink:
			bars_ink_ok = false
	_check(bars_ink_ok, "§D[%s] 条形行名+端数值字色=主题 ink" % key)
	_check((right.get_meta("exam_prog") as Label).get_theme_color("font_color") == t_ink, "§D[%s] 已解/确定性行字色=主题 ink" % key)
	# 盘面格主题色(board_cell 静态接线)
	_check(BCS.exam_stage == key, "§D[%s] board_cell.exam_stage 接线" % key)
	var q_cell = null
	for bc in main.board_cells:
		if str(bc.cell_data.get("kind")) == "question":
			q_cell = bc
			break
	_check(q_cell != null, "§D[%s] 盘上题格存在" % key)
	if q_cell != null:
		_check(q_cell.cell_style.bg_color == Color(str(ETS.THEMES[key]["question_bg"])), "§D[%s] 题格底=主题(实际 %s)" % [key, str(q_cell.cell_style.bg_color)])
		var ink_hit := false
		for l in q_cell.find_children("*", "Label", true, false):
			if (l as Label).get_theme_color("font_color") == Color(str(ETS.THEMES[key]["ink"])):
				ink_hit = true
				break
		_check(ink_hit, "§D[%s] 格字色=主题" % key)
	await _shot("fixexamui_dashboard_%s.png" % key)
	await _shot("fixexamui_examboard_%s.png" % key)
	if key == "senior":
		# 登记项修复(fixexamui §八②)帧证:senior 深底 4 处标签逐一对照(帧名序=修复点位序:标题/条形行名/端数值/已解行)
		await _shot("v14_senior_ink_1_title.png")
		await _shot("v14_senior_ink_2_bars.png")
		await _shot("v14_senior_ink_3_vals.png")
		await _shot("v14_senior_ink_4_prog.png")


# ============ §E 日常态还原+月考日盘头 ============
func _e_theme_daily_restore() -> void:
	if not await _load_main("junior_y1"):
		return
	main._refresh()
	await process_frame
	var right: Control = main.get_node("Supervision")
	_check((right.get_meta("vb") as Control).visible, "§E 日常面板可见")
	_check(not (right.get_meta("exam_panel") as Control).visible, "§E 考试面板隐藏")
	_check(BCS.exam_stage == "", "§E 日常态 exam_stage 空(羊皮纸)")
	var rsb := right.get_theme_stylebox("panel") as StyleBoxFlat
	_check(rsb != null and rsb.bg_color == Color("f4eedd"), "§E 右栏面板底还原米色")
	var nsb := main.get_node("NarrBar").get_theme_stylebox("panel") as StyleBoxFlat
	_check(nsb != null and nsb.bg_color == Color(0.16, 0.14, 0.11, 0.88), "§E 旁白条底还原深褐")
	# 天结考试日(monthly=W3D5)不套主题但盘头有徽标+日历格强调色
	var s: Dictionary = G.state
	s.round = 3.0
	s.dayIndex = 5.0
	G.F.setup_day(s, G.rng)
	main._refresh()
	await process_frame
	_check(str(G.F.day_kind_of(s)) == "monthly", "§E W3D5=月考日")
	_check(BCS.exam_stage == "", "§E 月考日(daily 相位)不套考试主题")
	var readout: Label = main.get_node("BoardWrap").get_meta("readout")
	_check(readout.text.contains("月考日"), "§E 盘头考试日徽标(实际 %s)" % readout.text)
	var stage_lbl: Label = main.get_node("TopBar").get_meta("stage_lbl")
	_check(stage_lbl.get_theme_color("font_color") == Color(str(ETS.THEMES["junior"]["accent"])), "§E 考试日历格=主题强调色")
	await _shot("fixexamui_monthly_head.png")
	# rest 日盘头文案(V10):senior_y1 W1D6
	if not await _load_main("senior_y1"):
		return
	var s2: Dictionary = G.state
	s2.round = 1.0
	s2.dayIndex = 6.0
	main._refresh()
	await process_frame
	_check(str(G.F.day_kind_of(s2)) == "rest", "§E senior W1D6=喘息日")
	var readout2: Label = main.get_node("BoardWrap").get_meta("readout")
	_check(readout2.text.contains("周日喘息日"), "§E V10 喘息日课表行文案(实际 %s)" % readout2.text)
	# V11:喘息日换课禁用
	var swap_b: Button = main.bottom_btn(main.get_node("NarrBar"), "swap_btn")
	_check(swap_b.visible and swap_b.disabled, "§F V11 喘息日换课按钮禁用")
	# V11:换课反馈路由走旁白条 stage_event 而非督导气泡(sys_line_shown);喘息日按钮已 disabled
	# (rest 日 swap_course_auto 本身可成功——courseOverride 语义,反馈=成功 info 走旁白条)
	var stage_ev: Array = []
	G.stage_event.connect(func(t, tone): stage_ev.append([str(t), str(tone)]))
	var sys_ev: Array = []
	G.sys_line_shown.connect(func(t): sys_ev.append(str(t)))
	swap_b.pressed.emit()
	await process_frame
	_check(not stage_ev.is_empty(), "§F V11 换课反馈走 stage_event(实际 %s)" % str(stage_ev))
	_check(sys_ev.is_empty(), "§F V11 换课反馈不再进督导气泡(sys_line)")
	# 已用态(used)=错误路径走 bad
	G.state.weekSwapUsed = true
	swap_b.pressed.emit()
	await process_frame
	var used_bad := false
	for e in stage_ev:
		if e[1] == "bad":
			used_bad = true
	_check(used_bad, "§F V11 已用态错误走旁白条红字(实际 %s)" % str(stage_ev))
	await _shot("fixexamui_rest_day.png")


# ============ §F P2 静态 ============
func _f_p2_statics() -> void:
	# V7 规则页标题无内部版本号
	var secs: Array = preload("res://scripts/ui/rules_builder.gd").sections(G.F)
	var t2: String = str(secs[1]["title"])
	_check(t2 == "二、天回合与转盘", "§F V7 规则页标题无「(V11 …)」(实际 %s)" % t2)
	# V8 版本口径 + V17 空档卡样式(标题场景)
	if is_instance_valid(current_scene):
		unload_current_scene()
		await process_frame
	G.reset_ui_flags()
	G.meta = G.F.default_meta()
	G.meta.storySeen = true
	if not _check(change_scene_to_file(TITLE) == OK, "§F 标题场景加载"):
		return
	for i in range(4):
		await process_frame
	var title := current_scene
	var chip_txt := ""
	for l in title.get_node("ChipCorner").find_children("*", "Label", true, false):
		chip_txt = str((l as Label).text)
	_check(chip_txt.contains("存档 v%d" % int(G.F.VERSION)), "§F V8 title chip 版本口径(实际 %s)" % chip_txt)
	var found_sb: StyleBoxFlat = title.get_node("EmptyNote").get_theme_stylebox("panel") as StyleBoxFlat
	_check(found_sb != null and found_sb.bg_color == UK.C_NOTE and found_sb.border_color == UK.C_NOTE_EDGE, "§F V17 空档案卡纸黄便签样式")
	# V9 图鉴条件行字号 9(孤字修)
	var cond_sz := -1
	for c in title.get_node("GalleryLayer").find_children("*", "Label", true, false):
		if (c as Label).custom_minimum_size == Vector2(136, 0):
			cond_sz = int((c as Label).get_theme_font_size("font_size"))
			break
	_check(cond_sz == 9, "§F V9 图鉴条件行字号 9(实际 %d)" % cond_sz)
	# V2 剧场带墨底垫层 + V6 sub 截 8 字(源码口径)+ V12 Lv 整数(主场景)
	if not await _load_main():
		return
	var theater: Control = main.get_node("TheaterBox")
	var underlay: Control = theater.get_node_or_null("TheaterUnderlay")
	_check(underlay != null and underlay is PanelContainer, "§F V2 剧场带墨底垫层 PanelContainer")
	if underlay != null:
		var usb := (underlay as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
		_check(usb != null and usb.bg_color == Color("1a140e"), "§F V2 墨底色 #1a140e")
	var src := FileAccess.open("res://scripts/ui/main_ui.gd", FileAccess.READ)
	var src_txt := src.get_as_text() if src != null else ""
	_check(src_txt.contains("sub = btxt.substr(0, 8)"), "§F V6 剧场流水 sub 截 8 字(源码口径)")
	var src2 := FileAccess.open("res://scripts/engine.gd", FileAccess.READ)
	var eng_txt := src2.get_as_text() if src2 != null else ""
	_check(eng_txt.contains("升到 Lv%d" ) and not eng_txt.contains("升到 Lv%s"), "§F V12 方法升级旁白整数口径(源码)")
	# V12 行为级:method_gain_epiphany 升级 roundNotes 无小数
	var s: Dictionary = G.state
	s.methods = [{"id": "cuotiben", "lv": 1.0, "progress": 0.0, "notes": [], "uid": "u1"}]
	var evs12: Array = []
	G.F.method_gain_epiphany(s, "cuotiben", 9999.0, evs12, "verify")
	var lv_line := ""
	for n in s.get("roundNotes", []):
		if str(n.get("type")) == "method" and str(n.get("text")).contains("升到 Lv"):
			lv_line = str(n.get("text"))
	_check(lv_line != "" and not lv_line.contains(".0") and not lv_line.contains(".5"), "§F V12 升级行为级无小数(实际 %s)" % lv_line)
	_check(lv_line.contains("Lv%d" % int(float(s.methods[0].lv))), "§F V12 升级后 Lv 整数(实际 %s)" % lv_line)
	# V5 弹层卡自适应(源码口径:CenterContainer+自适应高)
	_check(src_txt.contains("func _overlay_stack") and src_txt.contains("CardCenter"), "§F V5 弹层卡 CenterContainer 自适应(源码)")
	await _shot("fixexamui_p2_misc.png")
