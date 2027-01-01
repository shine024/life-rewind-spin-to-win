extends SceneTree
## V15 P0 弹层批·实拍+断言探针(2027-01-02;登记保留,沿 _v15_walk 惯例)
## 跑法(真窗口,fresh APPDATA;headless 可跑断言,截图自动跳过):
##   scratch=$(mktemp -d /tmp/godot-v15p0.XXXXXX)
##   APPDATA=$(cygpath -am "$scratch") Godot --path godot --script res://tools/_v15_p0_probe.gd
## 产出: godot/ui_review/v15p0_impulse.png / v15p0_dayplan.png;断言打印 PASS/FAIL;exit 0/1
## 覆盖(评审 1.5-a/1.5-b/1.5-j + 审计 V5):
##   A 冲动弹窗横排卡可读(宽度>200px)+高度自适应收紧——P0 崩坏复现锚
##   B 日计划弹窗(真实链:settle→dayplan)高度自适应
##   C learn_card 与 choice 互斥:choice 在场挂起、关闭后续弹
##   D BossPreview 非考试相位强制关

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
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://ui_review/" + name)


func _run() -> void:
	Engine.time_scale = 4.0
	var gs := load("res://scripts/game.gd")
	var game := Node.new()
	game.set_script(gs)
	game.name = "Game"
	root.add_child(game)
	await process_frame
	G = root.get_node("Game")
	var scene := load("res://scenes/main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await _frames(2)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ui_review"))
	G.start_new_life(4242)
	await _frames(10)
	G.story_skip()
	await _frames(40)

	# ---- A: 冲动弹窗(P0 1.5-a) ----
	G.state.impulseChoice = {"evId": "comicTempt", "chosen": null}
	G.state_changed.emit()
	await _frames(8)
	var layer: Control = main.get_node("ImpulseLayer")
	_check(layer.visible, "冲动弹窗置入后可见")
	var card: Control = layer.get_meta("card")
	_check(card.custom_minimum_size.y >= 330.0 and card.custom_minimum_size.y <= 604.0, "冲动卡高度自适应 %.0f∈[330,604]" % card.custom_minimum_size.y)
	var menu_hb: Control = layer.get_meta("menu")
	var content: Control = menu_hb.get_child(0)
	var cards_hb: Control = content.get_child(0)
	var opts_n: int = (G.F.IMPULSE_POOL.comicTempt.options as Array).size()
	_check(cards_hb.get_child_count() == opts_n, "选项卡数=%d 与条目一致" % opts_n)
	for c in cards_hb.get_children():
		var w := (c as Control).size.x
		_check(w > 200.0, "选项卡宽 %.0f > 200(旧崩坏态≈1 字宽)" % w)
	_check(card.size.y < 480.0, "冲动卡实高 %.0f < 480(自适应收紧;旧恒 604+40%% 空白)" % card.size.y)
	_shot("v15p0_impulse.png")
	G.choose_impulse(0)
	await _frames(6)
	_check(not layer.visible, "选择后冲动层关闭")

	# ---- B: 日计划弹窗(真实链:settle → dayplan) ----
	G.settle_current_round()
	while main.settle_playback.playing:
		await process_frame
	await _frames(20)
	G.open_day_plan()
	await _frames(8)
	var ch_layer: Control = main.get_node("ChoiceLayer")
	var pend0: Dictionary = G.ui_flags.get("choice_pending") if G.ui_flags.get("choice_pending") is Dictionary else {}
	_check(ch_layer.visible and str(pend0.get("id", "")) == "dayPlan", "结算后日计划弹窗可见(dayPlan)")
	if ch_layer.visible:
		var ch_card: Control = ch_layer.get_meta("card")
		_check(ch_card.custom_minimum_size.y >= 330.0 and ch_card.custom_minimum_size.y <= 604.0, "选择卡高度自适应 %.0f∈[330,604]" % ch_card.custom_minimum_size.y)
	_shot("v15p0_dayplan.png")

	# ---- C: learn_card 与 choice 互斥(1.5-b)——纯 UI 驱动,不触发引擎推进 ----
	# 先选掉日计划(真实推进一天),再构造 fake choice 验互斥
	var dp_opts: Array = pend0.get("options", [])
	if not dp_opts.is_empty():
		G.choose_option(str((dp_opts[dp_opts.size() - 1] as Dictionary).get("id")))
		await _frames(10)
	G.ui_flags.choice_pending = {"id": "fakeEvent", "title": "互斥测试", "text": "", "options": [
		{"id": "optA", "label": "选项甲", "desc": ""}, {"id": "optB", "label": "选项乙", "desc": ""}]}
	G.state_changed.emit()
	await _frames(8)
	_check(main.get_node("ChoiceLayer").visible, "choice_pending 置入后选择层可见")
	main._show_learn_card({"kind": "habit", "id": "listen"})
	await _frames(12)
	var learn_vis := false
	for c in main.get_children():
		if str(c.name).begins_with("LearnCard") and (c as Control).visible:
			learn_vis = true
	_check(not learn_vis, "choice 在场时 learn_card 挂起不弹")
	# B 段 settle 推进新一天可能掷出新冲动(35%)——先置 chosen 关掉冲动分量,再验续弹
	var ic2 = G.state.get("impulseChoice")
	if ic2 is Dictionary and not (ic2 as Dictionary).is_empty():
		G.state.impulseChoice = {"evId": (ic2 as Dictionary).get("evId", ""), "chosen": "closedByProbe"}
	G.ui_flags.choice_pending = {}
	G.state_changed.emit()
	await _frames(4)
	print("DBG resume: queue=", main._learn_queue.size(), " showing=", main._learn_showing, " modal_open=", main._modal_choice_open())
	learn_vis = false
	for i in range(120):   # 轮询至 2s:卡随 _refresh 续弹,即见即真(headless/窗口双模式稳)
		for c in main.get_children():
			if str(c.name).begins_with("LearnCard") and (c as Control).visible:
				learn_vis = true
		if learn_vis:
			break
		await process_frame
	_check(learn_vis, "choice 关闭后 learn_card 续弹")

	# ---- D: BossPreview 非考试相位强制关(1.5-j) ----
	main.get_node("BossPreviewLayer").visible = true
	main._boss_preview_done = true
	G.state.phase = "daily"
	G.state_changed.emit()
	await _frames(6)
	_check(not main.get_node("BossPreviewLayer").visible, "离开考试相位 BossPreview 强制关层")
	_check(not main._boss_preview_done, "标记随相位复位")

	print("V15P0: %d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)
