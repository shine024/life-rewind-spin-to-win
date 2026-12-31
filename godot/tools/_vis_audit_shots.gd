extends SceneTree
## V13 全界面 UI 视觉审计截图探针(只读 QA 批,窗口渲染非 headless)
##   scratch=$(mktemp -d "${TMPDIR:-/tmp}/godot-visaudit.XXXXXX")
##   APPDATA=$(cygpath -am "$scratch") D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/_vis_audit_shots.gd
## 产出 godot/ui_review/va_*.png(新文件名,不覆盖历史帧)。零引擎改动,仅 UI 夹具。
## 分节:§T 标题/§B 日常+弹层/§D 结算/§E 剧场/§F 考试/§G 喘息异常/§H 结局批4/收尾
## 任一节失败 print 继续,watchdog 兜底;最后 VIS_AUDIT_DONE 汇总。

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
	# APPDATA 隔离自检(批 4 verify 纪律同款):user:// 必须落在 godot-visaudit.* scratch
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path().trim_suffix("/")
	var user_dir := ProjectSettings.globalize_path("user://").replace("\\", "/").simplify_path().trim_suffix("/")
	if not appdata.get_file().begins_with("godot-visaudit."):
		print("VIS_AUDIT_ABORT: APPDATA not isolated (%s) — use godot-visaudit.* scratch" % appdata)
		quit(2)
		return
	print("Isolated user:// = %s" % user_dir)
	# 窗口 buffer 强制 1280×720:屏幕 1024×768 会把初始窗口 clamp 到 1028 宽,
	# 实测 window_set_size(1280,720) 可超屏保留完整 buffer(不碰 content_scale,防 aspect 二次缩放)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await process_frame
	var wd := Timer.new()
	wd.one_shot = true
	wd.timeout.connect(func():
		print("VIS_AUDIT_WATCHDOG_TIMEOUT shots=%d" % shots)
		quit(3))
	root.add_child(wd)
	wd.start(2400.0)
	G = root.get_node_or_null("Game")
	if G == null:
		G = Node.new()
		G.name = "Game"
		G.set_script(load("res://scripts/game.gd"))
		root.add_child(G)
	await process_frame
	if G.F == null:
		print("VIS_AUDIT_ABORT: Game did not init")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))

	await _sec_title()
	await _sec_daily()
	await _sec_settle()
	await _sec_theater()
	await _sec_exam_line()
	await _sec_senior_line()
	await _sec_ending_line()
	wd.queue_free()
	print("VIS_AUDIT_DONE shots=%d notes=%s" % [shots, str(notes)])
	quit(0)


# ============ 工具 ============

func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _shot(fname: String, frames: int = 8, keep_popups: bool = false) -> void:
	for i in range(frames):
		await process_frame
	# 截图前清决策弹层(冲动/选择):推进 rng 命中时弹层会盖住目标帧;清 state 防下一步 _refresh 重弹
	if not keep_popups:
		if G != null and G.state is Dictionary and (G.state.get("impulseChoice") is Dictionary) and not (G.state.get("impulseChoice") as Dictionary).is_empty():
			G.state.impulseChoice = {}
		if G != null and G.ui_flags is Dictionary and (G.ui_flags.get("choice_pending") is Dictionary) and not (G.ui_flags.get("choice_pending") as Dictionary).is_empty():
			G.ui_flags["choice_pending"] = {}
		if current_scene != null and current_scene.get_node_or_null("ImpulseLayer") != null:
			current_scene.get_node("ImpulseLayer").visible = false
		if current_scene != null and current_scene.get_node_or_null("ChoiceLayer") != null:
			current_scene.get_node("ChoiceLayer").visible = false
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	# 自愈:窗口被屏幕 clamp 压成 1028×578 时重设 buffer 再截(实测 window_set_size 可超屏保留 1280×720)
	if img != null and (img.get_width() != 1280 or img.get_height() != 720):
		print("WINDBG resize: img=%dx%d window=%s" % [img.get_width(), img.get_height(), str(DisplayServer.window_get_size())])
		DisplayServer.window_set_size(Vector2i(1280, 720))
		for i in range(6):
			await process_frame
		await RenderingServer.frame_post_draw
		img = root.get_texture().get_image()
		if img.get_width() != 1280 or img.get_height() != 720:
			print("WINDBG still wrong: img=%dx%d window=%s" % [img.get_width(), img.get_height(), str(DisplayServer.window_get_size())])
	if img != null and (img.get_width() != 1280 or img.get_height() != 720):
		notes.append("%s 尺寸 %dx%d≠1280x720" % [fname, img.get_width(), img.get_height()])
	if img != null and not img.is_empty() and img.save_png(ProjectSettings.globalize_path(OUT.path_join(fname))) == OK:
		shots += 1
		print("FRAME %s" % fname)
	else:
		notes.append("截图失败 " + fname)


func _clean_overlays() -> void:
	if G != null and G.ui_flags is Dictionary:
		G.ui_flags["choice_pending"] = {}
	var m := root.get_node_or_null("Main") if current_scene == null else current_scene
	if m == null or m.get("ImpulseLayer") == null:
		return
	for ln in ["ChoiceLayer", "TrackLayer", "KeepLayer", "SchoolLayer", "ResultLayer", "EndingLayer", "PrologueLayer", "ImpulseLayer", "ShopLayer", "BagLayer", "MethodsLayer", "RulesLayer", "SubjectPickLayer", "ReturnTitleConfirm"]:
		var n: Node = m.get_node_or_null(ln)
		if n != null:
			n.visible = false


## 通用推进:cond 满足即停;否则按 result 分流(选校/结局)/结算/推进推进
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
			notes.append(tag + ": state 空")
			return false
		var sig := "%s|%s|%s|%s" % [str(s.get("phase")), str(int(s.get("round", 0))), str(int(s.get("spin", 0))), str(int(s.get("dayIndex", 0)))]
		stuck_n = stuck_n + 1 if sig == stuck_sig else 0
		stuck_sig = sig
		if stuck_n > 80:
			notes.append("%s: 卡在 %s" % [tag, sig])
			return false
		if str(s.get("phase")) == "story":
			# 升段后新世序章(storySeen=false 每世重播)——探针按玩家「跳过序章」走
			G.story_skip()
		elif str(s.get("phase")) == "result":
			# 复刻 ResultLayer after handler 路由(不能依赖 result_next:school 分支传 Dictionary 会炸;stage 分支幂等后不进新学段)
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
		elif not s.get("settled"):
			G.settle_current_round()
		else:
			G.next_round()
		if G.ui_flags is Dictionary:
			G.ui_flags["choice_pending"] = {}
		if guard % 150 == 0:
			print("DRIVE %s g=%d phase=%s unit=%s day=%s dayKind=%s" % [tag, guard, str(s.get("phase")), str(s.get("unitIndex")), str(s.get("dayIndex")), str(G.F.day_kind_of(s))])
		await process_frame
	notes.append("%s: 步数耗尽(%d)" % [tag, max_steps])
	return false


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


## 序章推进到日常(周一台)——begin_life 后 phase=story
func _skip_story() -> void:
	var guard := 0
	while str(G.state.get("phase")) == "story" and guard < 40:
		guard += 1
		G.story_advance()
		await process_frame


func _find_button(parent: Node, text: String) -> Button:
	if parent == null:
		return null
	for c in parent.find_children("*", "Button", true, false):
		var b := c as Button
		if b != null and b.is_visible_in_tree() and not b.is_queued_for_deletion() and b.text.contains(text):
			return b
	return null


# ============ §T 标题/开始/存读档/版本/拒载 ============

func _sec_title() -> void:
	print("---- §T title ----")
	# 夹具:第 3 世 meta+8 结局图鉴+2 周进度 run(title_shot 同口径)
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
	print("title have: continue_disabled=%s" % str((t.get_node("BtnDock/Row/btn_continue") as Button).disabled))
	await _shot("va_title_have.png", 30)
	# 图鉴/设置/新开确认(同一实例逐个开关)
	t.get_node("BtnDock/Row/btn_gallery").pressed.emit()
	await _shot("va_title_gallery.png", 10)
	t.get_node("GalleryLayer").visible = false
	t.get_node("BtnDock/Row/btn_settings").pressed.emit()
	await _shot("va_title_settings.png", 10)
	t.get_node("SettingsLayer").visible = false
	t.get_node("BtnDock/Row/btn_new").pressed.emit()
	await _shot("va_title_confirm.png", 10)
	t.get_node("ConfirmNew").get_meta("cancel").pressed.emit()
	t.free()
	await _frames(2)

	# 旧档拒载:version=12 的 run + 正常 meta → 点「继续」观察表现
	_rm(RUN)
	var f := FileAccess.open(RUN, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 12, "phase": "daily", "board": [], "round": 3.0}))
	f.close()
	G.SV.save_meta(m)
	t = await _open_title()
	var rej_b := t.get_node("BtnDock/Row/btn_continue") as Button
	print("reject: continue_disabled=%s text=%s" % [str(rej_b.disabled), rej_b.text])
	rej_b.pressed.emit()
	await _shot("va_title_reject.png", 12)
	await _shot("va_title_reject.png", 12)
	t.free()
	await _frames(2)

	# 无档态
	_rm(RUN)
	_rm(META)
	t = await _open_title()
	await _shot("va_title_nosave.png", 30)
	t.free()
	await _frames(2)


func _open_title():
	if is_instance_valid(current_scene):
		unload_current_scene()
		await process_frame
	if change_scene_to_file(TITLE) != OK:
		return null
	await process_frame
	await process_frame
	return current_scene


# ============ §B 日常主界面+弹层族 ============

func _sec_daily() -> void:
	print("---- §B daily ----")
	if not await _load_main("junior_y1"):
		return
	# 真实开局链(同 _pc_shot):start_new_life 走引擎接线,序章逐拍——待机剧场带由序章演出留下场景
	G.start_new_life(4242)
	await _skip_story()
	await _frames(90)   # 轮盘落位演出
	await _shot("va_daily_day1.png", 10)

	# 抽取 3 次(免费定向抽取入池)
	for i in range(3):
		G.draw_behavior()
		await _frames(6)
	await _shot("va_daily_drawn.png", 10)

	# 特殊格夹具:状态格 5 档×5 + 冲动格 + 已解题格 + 吸收格(截完还原)
	var board: Array = G.state.get("board") if G.state.get("board") is Array else []
	var saved := board.duplicate(true)
	var picks := [0, 5, 10, 15, 20, 1, 2, 3]
	var kinds := [
		{"kind": "state_cell", "content": "vigor"}, {"kind": "state_cell", "content": "tired"},
		{"kind": "state_cell", "content": "anxious"}, {"kind": "state_cell", "content": "calm"},
		{"kind": "state_cell", "content": "warm"},
		{"kind": "impulse", "content": "gameTempt"},
		{"kind": "question", "question": {"id": "fx", "name": "已解题", "icon": "🧩", "base": 6.0, "solved": true, "subj": "math"}},
		{"kind": "blank", "absorb": {"habit": "handup", "subj": "数学", "weekly": false}},
	]
	for i in range(picks.size()):
		var cell: Dictionary = board[picks[i]]
		for k in kinds[i]:
			cell[k] = kinds[i][k]
		board[picks[i]] = cell
	G.state_changed.emit()
	await _shot("va_daily_board_fix.png", 10)
	G.state.board = saved
	G.state_changed.emit()

	# 冲动应对弹层(清 choice 互斥)
	if G.ui_flags is Dictionary:
		G.ui_flags["choice_pending"] = {}
	G.state.impulseChoice = {"evId": "gameTempt"}
	G.state_changed.emit()
	await _shot("va_impulse.png", 10, true)
	G.state.impulseChoice = {}
	if main != null:
		main.get_node("ImpulseLayer").visible = false

	# linkPick 选择窗(weekChoice 弹层)
	G.ui_flags["choice_pending"] = {"type": "choice", "id": "linkPick", "title": "🔗 转盘联动", "text": "本次联动可指定一项安排,选哪样?", "options": [
		{"id": "a", "label": "明日多一节数学课", "desc": "数学经验 +6"},
		{"id": "b", "label": "明日多一节英语课", "desc": "英语经验 +6"},
		{"id": "c", "label": "获得一次免费加转", "desc": "重摇次数 +1"},
	]}
	G.state_changed.emit()
	await _shot("va_linkpick.png", 10, true)
	G.ui_flags["choice_pending"] = {}
	if main != null:
		main.get_node("ChoiceLayer").visible = false

	# 商城/背包/规则/方法面板
	var shop_b: Button = main.get_node("TopBar").get_meta("shop_btn")
	shop_b.pressed.emit()
	await _shot("va_shop.png", 10)
	main.get_node("ShopLayer").visible = false
	main.get_node("TopBar").get_meta("bag_btn").pressed.emit()
	await _shot("va_bag.png", 10)
	main.get_node("BagLayer").visible = false
	main.get_node("TopBar").get_meta("sys_btn").pressed.emit()
	await _shot("va_rules_top.png", 10)
	var scroll: ScrollContainer = main.get_node("RulesLayer").find_child("ScrollContainer", true, false)
	if scroll != null:
		scroll.scroll_vertical = 10000
		await _shot("va_rules_bottom.png", 10)
	main.get_node("RulesLayer").visible = false

	# 方法面板(徽章展示位①:习惯栏 chips;档位夹具 1/2/3+未注册族回退)
	# 顺序纪律:visible=true 在前、emit 在后(state_changed 时层已可见 _refresh 才会刷层内容)
	G.state.habits = ["handup", "exercise", "morning", "sleep", "notafam"]
	G.state.habitLv = {"handup": 3.0, "exercise": 2.0, "morning": 1.0, "sleep": 2.0}
	main.get_node("MethodsLayer").visible = true
	G.state_changed.emit()
	await _shot("va_methods_badges.png", 10)
	main.get_node("MethodsLayer").visible = false
	G.state.habits = []
	G.state.habitLv = {}
	G.state_changed.emit()

	# 驱动槽 chips 已点亮徽章(展示位②)同夹具
	G.state.habits = ["handup", "exercise", "morning", "sleep", "notafam"]
	G.state.habitLv = {"handup": 3.0, "exercise": 2.0, "morning": 1.0, "sleep": 2.0}
	G.state_changed.emit()
	await _shot("va_drivers_badges.png", 10)
	G.state.habits = []
	G.state.habitLv = {}
	G.state_changed.emit()


# ============ §D 结算播放(天结轻动画/周结全量/收尾) ============

func _sec_settle() -> void:
	print("---- §D settle ----")
	if not await _load_main("junior_y1"):
		return
	await _skip_story()
	await _frames(90)
	for i in range(3):
		G.draw_behavior()
		await _frames(4)
	# 天结:settle → 播放中 3 帧 + 收尾
	G.settle_current_round()
	await process_frame
	var pb = main.get("settle_playback")
	await _frames(16)
	await _shot("va_play_a.png", 2)
	await _frames(30)
	await _shot("va_play_b.png", 2)
	var guard := 0
	while pb != null and bool(pb.get("playing")) and guard < 1200:
		guard += 1
		await process_frame
	await _frames(70)
	await _shot("va_play_final.png", 4)
	# 期末 D4(未结算)→ 结算轻动画;推进 D5 → settle = 周结全量
	var ok := await _drive_until(func(): return str(G.state.get("dayKind")) == "final" and not bool(G.state.get("settled")), 400, "期末定位")
	if ok:
		await _shot("va_exam_final.png", 10)
		G.settle_current_round()
		await process_frame
		var pb1 = main.get("settle_playback")
		var g1 := 0
		while pb1 != null and bool(pb1.get("playing")) and g1 < 1200:
			g1 += 1
			await process_frame
		await _frames(50)
		G.next_round()
		await _frames(30)
		G.settle_current_round()
		await process_frame
		var pb2 = main.get("settle_playback")
		await _frames(24)
		await _shot("va_weekplay_a.png", 2)
		await _frames(40)
		await _shot("va_weekplay_b.png", 2)
		var g2 := 0
		while pb2 != null and bool(pb2.get("playing")) and g2 < 1500:
			g2 += 1
			await process_frame
		await _frames(70)
		await _shot("va_weekplay_final.png", 4)


# ============ §E 剧场(16 产线图游戏内实际裁切+演出横幅) ============

func _sec_theater() -> void:
	print("---- §E theater ----")
	if main == null or not is_instance_valid(main):
		if not await _load_main("junior_y1"):
			return
		await _skip_story()
		await _frames(60)
	var box: Node = main.get_node("TheaterBox")
	var stage_comp: Node = box.get_meta("stage_comp")
	var ids := ["lesson_math", "lesson_english", "lab_science", "classroom_spring", "classroom_summer", "classroom_autumn", "classroom_winter", "evening_selfstudy", "library_study", "sports_day", "award_stage", "gate_dusk", "exam_monthly", "exam_final", "exam_zhongkao", "exam_gaokao"]
	for sid in ids:
		stage_comp.set_scene(sid)
		await _shot("va_theater_%s.png" % sid, 8)
	# 演出叠层横幅(event good → 金飘带;走桥,真实链)
	G.play_stage([
		{"type": "course", "subject": "math", "value": 1.2},
		{"type": "event", "tone": "good", "text": "月考进步表彰"},
	])
	await _shot("va_theater_banner.png", 14)
	stage_comp.set_scene("classroom_listen")
	await _frames(30)


# ============ §F 考试线(junior 推进:月考/期末/中考/result) ============

func _sec_exam_line() -> void:
	print("---- §F exam ----")
	if not await _load_main("junior_y1"):
		return
	await _skip_story()
	await _frames(60)
	# 月考:W3D5
	var ok := await _drive_until(func(): return str(G.state.get("dayKind")) == "monthly" and not bool(G.state.get("settled")), 400, "月考")
	if ok:
		await _shot("va_exam_monthly.png", 10)
	# 期末:W6D4(final)
	ok = await _drive_until(func(): return str(G.state.get("dayKind")) == "final" and not bool(G.state.get("settled")), 400, "期末")
	if ok:
		await _shot("va_exam_final.png", 10)
	# 中考 Boss:junior_y3 exam unit day1(直开初三省 75 天推进)
	if not await _load_main("junior_y3"):
		return
	await _skip_story()
	ok = await _drive_until(func(): return str(G.F.day_kind_of(G.state)) == "exam" and str(G.state.get("stageId")) == "junior_y3" and not bool(G.state.get("settled")), 800, "中考")
	if ok:
		await _shot("va_exam_zhongkao.png", 10)
		# 考试中抽卡(答题池)+已解题格实景
		for i in range(2):
			G.draw_behavior()
			await _frames(6)
		await _shot("va_exam_zhongkao_drawn.png", 10)
	# 考试结算公式行:推完 6 天到 result
	ok = await _drive_until(func(): return str(G.state.get("phase")) == "result", 800, "中考result")
	if ok:
		await _shot("va_result.png", 10)
		# 选校页(真实 6 档卡)
		var after := str(G.state.get("stageAfter"))
		if after == "school":
			var ab := main.get_node("ResultLayer").get_meta("after") as Button
			if ab != null:
				ab.pressed.emit()
			await _frames(6)
			await _shot("va_school_cards.png", 10)
			# 选中态:点第一张可报卡
			var btn := _find_button(main.get_node("SchoolLayer"), "报考")
			if btn != null:
				btn.pressed.emit()
				await _frames(6)
				await _shot("va_school_sel.png", 10)
	# 低分夹具(未达标 disabled+保底报考):须在 junior_y3 上下文(非中考段 school_table null → options 空)
	if not await _load_main("junior_y3"):
		return
	_fixture_result(400.0, true)
	await _frames(6)
	var ab2 := main.get_node("ResultLayer").get_meta("after") as Button
	if ab2 != null:
		ab2.pressed.emit()
	await _frames(6)
	await _shot("va_school_low.png", 10)


## 报告页夹具(verify_secondary_ui/批4 _report 同款)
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


# ============ §G senior 线(分班考/喘息日/晚自习/换课/异常天) ============

func _sec_senior_line() -> void:
	print("---- §G senior ----")
	# senior_y1 开局 W1D1=分班考(半考半课)
	if not await _load_main("senior_y1"):
		return
	await _skip_story()
	await _frames(60)
	await _shot("va_exam_placement.png", 10)
	# 周日喘息日:W1D6
	var ok := await _drive_until(func(): return str(G.state.get("dayKind")) == "rest" and not bool(G.state.get("settled")), 300, "喘息日")
	if ok:
		await _shot("va_rest_day.png", 10)
	# 换课按钮(senior_y1 旁白条常驻):推到 W2D1 上课日再点(喘息日课表空,换课必报「未知科目」)
	var ok2 := await _drive_until(func(): return str(G.state.get("dayKind")) == "teach" and not bool(G.state.get("settled")), 300, "teach日")
	await _shot("va_swap_idle.png", 6)
	if ok2:
		var swap_b: Button = main.get_node("NarrBar").get_meta("swap_btn")
		if swap_b.visible and not swap_b.disabled:
			swap_b.pressed.emit()
			await _frames(10)
			await _shot("va_swap_done.png", 8)
	# sick 夹具:weekEvent 键(周事件卡读 state.weekEvent)+weekDays 同步修正
	var s: Dictionary = G.state
	s.weekEvent = {"id": "sick", "name": "生病请假", "icon": "🤒", "desc": "本周课时少 1 格,体力 -5"}
	s.weekDays = maxf(1.0, float(G.F.week_days_of(s)) - 1.0)
	G.state_changed.emit()
	await _shot("va_sick.png", 10)
	# sars 夹具
	s.sarsWeeks = 1.0
	s.weekEvent = {"id": "sars", "name": "非典停课", "icon": "😷", "desc": "停课两周(产出 ×0.8):在家自习还是通宵游戏?"}
	s.weekDays = 2.0
	G.state_changed.emit()
	await _shot("va_sars.png", 10)

	# senior_y2 晚自习剧场(夜晚学段实景帧):开局自动弹高二选科层,先关
	if not await _load_main("senior_y2"):
		return
	await _skip_story()
	await _frames(60)
	if main.get_node_or_null("TrackLayer") != null:
		main.get_node("TrackLayer").visible = false
	await _frames(4)
	await _shot("va_senior2_daily.png", 10)

	# senior_y3 高考 Boss:_load_main 直开 senior_y3 推到 exam unit
	if not await _load_main("senior_y3"):
		return
	await _skip_story()
	ok = await _drive_until(func(): return str(G.F.day_kind_of(G.state)) == "exam" and str(G.state.get("stageId")) == "senior_y3" and not bool(G.state.get("settled")), 800, "高考")
	if ok:
		await _shot("va_exam_gaokao.png", 10)


# ============ §H 结局线(真实推到高考结局+三段卡+许可查看) ============

func _sec_ending_line() -> void:
	print("---- §H ending ----")
	if not await _load_main("senior_y3"):
		return
	await _skip_story()
	var ok := await _drive_until(func(): return str(G.state.get("stageAfter")) == "ending" or str(G.state.get("phase")) == "result", 800, "高考结局")
	if ok and str(G.state.get("phase")) == "result":
		# result → 结局(直接 finalize)
		G.finalize_stage()
		await _frames(6)
	if ok and main != null and is_instance_valid(main) and main.get_node("EndingLayer").visible:
		await _shot("va_ending_card.png", 16)
		# 尾声幕(next 按钮 → EpilogueLayer)逐拍
		var nb := main.get_node("EndingLayer").get_meta("next") as Button
		if nb != null:
			nb.pressed.emit()
			await _frames(10)
			for i in range(3):
				await _shot("va_ending_beat%d.png" % (i + 1), 10)
				main._epilogue_tap()
				await _frames(10)
		# 许可查看视图(报告页 certificate 切换)
		main._show_certificate()
		await _shot("va_ending_permitted.png", 10)


# ============ 杂 ============

func _rm(p: String) -> void:
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
