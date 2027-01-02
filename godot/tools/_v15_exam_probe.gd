extends SceneTree
## V15 考试入口验收探针(2027-01-02;登记保留):考试正常进入+右栏考试统计面板
## 跑法(真窗口截图;headless 只断言):
##   APPDATA=$(cygpath -am $(mktemp -d /tmp/godot-v15ex.XXXXXX)) Godot --path godot --script res://tools/_v15_exam_probe.gd
## 覆盖(试玩反馈「考试是不是能正常进入?考试右边界面」):
##   A Boss 局入口:examType=zhongkao 构造 → BossPreviewLayer 弹出(门控正确触发)
##   B 点「开考」→ 层关、_boss_preview_done 置位、不再弹
##   C 右栏考试统计面板:ExamPanel 可见+体力/逻辑条+九科格 9 枚(科名标签在)+图例行+已解/确定性行
##   D 真实答题:_place_answer 落一题 → 已答/得分读数窗刷新
## 帧: v15ex_boss_preview.png / v15ex_panel.png / v15ex_answered.png

var G
var main
var fails := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL  " + label)
	else:
		print("PASS  " + label)


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	root.get_viewport().get_texture().get_image().save_png("res://ui_review/" + name)


func _run() -> void:
	Engine.time_scale = 4.0
	var game := Node.new()
	game.set_script(load("res://scripts/game.gd"))
	game.name = "Game"
	root.add_child(game)
	await process_frame
	G = root.get_node("Game")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(2)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ui_review"))
	G.start_new_life(4242)
	await _frames(10)
	G.story_skip()
	await _frames(20)
	# ---- 构造中考 Boss 局(沿 verify_secondary_ui 考试态夹具模式;经 Game API 落,首见 zhongkao) ----
	var s: Dictionary = G.state
	s.phase = "exam"
	s.examType = "zhongkao"
	s.stageId = "junior_y3"
	s.examSubjects = ["chinese", "math", "english", "physics", "chemistry"]
	s.examFull = 900.0
	s.examPerDay = ["chinese", "math", "english", "physics", "chemistry", "pe"]
	var subs: Array = ["chinese", "math", "english", "physics", "chemistry"]
	var scores_d := {}
	var full_d := {}
	var raw_by := {}
	for sub in subs:
		scores_d[sub] = 0.0
		full_d[sub] = false
		raw_by[sub] = 0.0
	s.exam = {"sprintSubject": null, "sprintMult": 1.0, "examType": "zhongkao", "subjects": subs,
		"scores": scores_d, "full": full_d, "answered": 0.0, "finished": false, "total": 0.0, "rawTotal": 0.0,
		"rawBySubject": raw_by, "pool": [], "solvedQids": {}}
	s.settled = false
	s.board = []
	for i in range(25):
		s.board.append({"idx": i, "r": i / 5, "c": i % 5, "kind": "empty", "bclass": null, "content": null, "behavior": null, "method": null, "replacedBy": null, "question": null, "absorb": null})
	for qi in [6, 7, 8]:
		var q: Dictionary = {"id": "q%d" % qi, "name": "基础题", "base": 100.0, "simple": false, "hard": false, "calc": false, "subject": "math", "icon": "📝"}
		s.board[qi].kind = "question"
		s.board[qi].content = "math"
		s.board[qi].question = q
	G.state_changed.emit()
	await _frames(10)

	# ---- A: BossPreview 门控触发 ----
	var bp: Control = main.get_node_or_null("BossPreviewLayer")
	_check(bp != null and bp.visible, "中考构造后 BossPreview 弹出(门控正确)")
	if bp == null or not bp.visible:
		quit(1)
		return
	var bp_title: Label = bp.get_meta("bp_title")
	_check(str(bp_title.text).contains("中考"), "预告页标题含「中考」:%s" % str(bp_title.text))
	_shot("v15ex_boss_preview.png")
	# ---- B: 开考按钮 ----
	var go_btn: Button = bp.get_meta("bp_go")
	go_btn.pressed.emit()
	await _frames(6)
	_check(not bp.visible, "点「开考」后预告页关闭")
	_check(bool(main._boss_preview_done), "已看标记置位(考试局内不再弹)")
	G.state_changed.emit()
	await _frames(6)
	_check(not bp.visible, "考试局内 state_changed 不重弹预告页")

	# ---- C: 右栏考试统计面板 ----
	var right: Control = main.get_node("Supervision")
	var ex_panel: Control = right.get_meta("exam_panel")
	_check(ex_panel.visible, "右栏考试统计面板可见(考试态独占)")
	var grid: GridContainer = right.get_meta("exam_grid")
	_check(grid.get_child_count() == 9, "九科知识格 9 枚(实际 %d)" % grid.get_child_count())
	var labeled := 0
	for c in grid.get_children():
		var t := ""
		for cc in (c as Control).find_children("*", "Label", true, false):
			t += str((cc as Label).text)
		if t.length() >= 3:   # icon+科名2字+数字
			labeled += 1
	_check(labeled >= 9, "九科格均带科名标签(实际 %d)" % labeled)
	_check(right.has_meta("exam_legend"), "图例行在位(V14 批3)")
	var prog: Label = right.get_meta("exam_prog")
	_check(str(prog.text).contains("已解"), "已解/答对率/确定性行在位:%s" % str(prog.text).substr(0, 30))
	_shot("v15ex_panel.png")

	# ---- D: 真实答题链(与玩家同构):题格旁落 answer 卡 → settle_round 判卷 → 已解/已答刷新 ----
	# 考试答题=结算时按「answer 卡邻接题格」两层模型判卷(engine.gd:5321 B 档答题)——非点击题格
	s.board[1].kind = "behavior"   # idx1 与 idx6 相邻(8 邻域)
	s.board[1].bclass = "gen"
	s.board[1].behavior = {"uid": "a1", "id": "answer", "tier": 1.0}
	G.state_changed.emit()
	await _frames(4)
	G.settle_current_round()
	await _frames(8)
	var answered_n := int(float(s.exam.get("answered", 0.0)))
	var solved_n := (s.exam.get("solvedQids", {}) as Dictionary).size()
	_check(answered_n >= 1 and solved_n >= 1, "答题卡邻接题格判卷:已答 %d/已解 %d(真实结算链)" % [answered_n, solved_n])
	var readout2: Label = main.get_node("BoardWrap").get_meta("readout")
	_check(str(readout2.text).contains("已答"), "答题后读数窗刷新:%s" % str(readout2.text).substr(0, 50))
	var prog2: Label = right.get_meta("exam_prog")
	_check(str(prog2.text).contains("已解 2") and str(prog2.text).contains("答对率"), "右栏已解刷新:%s" % str(prog2.text).substr(0, 40))
	_shot("v15ex_answered.png")
	print("V15EX: %d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)
