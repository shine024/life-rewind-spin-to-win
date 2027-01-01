extends SceneTree
## V15 P1a 验收探针(2027-01-02;登记保留):月考日题格可辨+上次成绩卡
## 跑法(真窗口截图;headless 只断言):
##   APPDATA=$(cygpath -am $(mktemp -d /tmp/godot-v15p1.XXXXXX)) Godot --path godot --script res://tools/_v15_p1_probe.gd
## 推进链沿 _v15_walk 模式(引擎侧 pendingChoiceOptions+next_round),与真实玩家路径同构。
## 覆盖(评审 1.5-g/1.2-a):
##   A W3D5 月考日:盘面 question 格 accent 蓝描边可辨
##   B 月考天结后:督导台【📈 上次成绩】卡缓存(标题含「月考」)
## 帧: godot/ui_review/v15p1_monthly_board.png / v15p1_exam_last.png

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


func _dispose_pending() -> bool:
	var st: Dictionary = G.state
	var ic: Dictionary = st.get("impulseChoice") if st.get("impulseChoice") is Dictionary else {}
	if not ic.is_empty() and ic.get("chosen") == null:
		G.choose_impulse(0)
		await process_frame
		return true
	var pend: Variant = st.get("pendingChoiceOptions")
	if pend is Dictionary and not (pend as Dictionary).is_empty():
		var pid := str((pend as Dictionary).get("id", ""))
		var opts: Array = (pend as Dictionary).get("options", [])
		if opts.is_empty():
			return false
		G.choose_option(str((opts[opts.size() - 1] as Dictionary).get("id")))
		await process_frame
		return true
	return false


func _wait_playback() -> void:
	var pb = main.get("settle_playback")
	var guard := 0
	while guard < 600:
		guard += 1
		if pb == null or not bool(pb.get("playing")):
			break
		await process_frame


func _days(n: int) -> void:
	var done := 0
	var guard := 0
	while done < n and guard < n * 40 + 600:
		guard += 1
		if await _dispose_pending():
			continue
		var st: Dictionary = G.state
		if str(st.get("phase")) != "daily":
			await process_frame
			continue
		if bool(st.get("settled")) != true:
			G.settle_current_round()
			await _wait_playback()
			done += 1
			continue
		G.next_round()
		await process_frame


func _run() -> void:
	Engine.time_scale = 6.0
	var gs := load("res://scripts/game.gd")
	var game := Node.new()
	game.set_script(gs)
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
	await _frames(30)
	await _days(15)   # W1 剩+W2+W3 前 4 天(周结/事件跳拍容差,以 r/d 断言兜底)
	# ---- A:月考日盘面(W3D5) ----
	var s: Dictionary = G.state
	var r_now := int(s.get("round", 1))
	var d_now := int(s.get("dayIndex", 1))
	_check(r_now == 3 and d_now == 5, "快进至 W3D5 月考日(r=%d d=%d)" % [r_now, d_now])
	if r_now != 3 or d_now != 5:
		print("V15P1: %d checks, %d failures" % [checks, fails])
		quit(1)
		return
	var q_n := 0
	var q_border_ok := true
	var board_arr: Array = s.get("board", [])
	var cells: Array = main.board_cells
	for i in range(board_arr.size()):
		if str(board_arr[i].get("kind")) == "question":
			q_n += 1
			# cell 自绘 cell_style(_draw 用 draw_style_box),get_theme_stylebox 拿到的是共享默认件——读 cell_style 直判
			var sbx = (cells[i] as Object).get("cell_style")
			if sbx is StyleBoxFlat and not is_equal_approx((sbx as StyleBoxFlat).border_color.g, Color("2c6cb0").g):
				q_border_ok = false
	_check(q_n >= 1, "月考日盘面题格 ≥1(实际 %d)" % q_n)
	_check(q_border_ok, "题格 accent 蓝描边可辨(评审 1.5-g)")
	_shot("v15p1_monthly_board.png")
	# ---- B:月考天结后 ----
	await _dispose_pending()
	G.settle_current_round()
	await _wait_playback()
	await _frames(10)
	var right: Control = main.get_node("Supervision")
	var head_b: Button = right.get_meta("exlast_head")
	_check(str(head_b.text).contains("月考"), "上次成绩卡标题含「月考」:%s" % str(head_b.text).substr(0, 30))
	var ex_cache: Dictionary = main._exam_last
	var ex_lines_n: int = (ex_cache.get("lines", []) as Array).size() if not ex_cache.is_empty() else 0
	_check(ex_lines_n >= 1, "成绩缓存 lines ≥1(实际 %d)" % ex_lines_n)
	_shot("v15p1_exam_last.png")
	print("V15P1: %d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)
