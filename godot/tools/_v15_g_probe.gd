extends SceneTree
## V15 P2 收尾探针(2027-01-02;登记保留):1.5-g 定级——主 checkout(.godot/imported 完整)
## 实测期末考试日题格是否落盘+可辨(评审帧来自探针 worktree,其 imported 为空有贴图缺失嫌疑)。
## 跑法:APPDATA=$(cygpath -am $(mktemp -d /tmp/godot-v15g.XXXXXX)) Godot --path godot --script res://tools/_v15_g_probe.gd
## 覆盖:W6D4 期末日(D4=语数英 3 题格)题格数量+accent 描边;帧 v15p2_final_board.png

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


func _dispose() -> bool:
	var st: Dictionary = G.state
	var ic: Dictionary = st.get("impulseChoice") if st.get("impulseChoice") is Dictionary else {}
	if not ic.is_empty() and ic.get("chosen") == null:
		G.choose_impulse(0)
		await process_frame
		return true
	var pend: Variant = st.get("pendingChoiceOptions")
	if pend is Dictionary and not (pend as Dictionary).is_empty():
		var opts: Array = (pend as Dictionary).get("options", [])
		if opts.is_empty():
			return false
		G.choose_option(str((opts[opts.size() - 1] as Dictionary).get("id")))
		await process_frame
		return true
	return false


func _wait_pb() -> void:
	var pb = main.get("settle_playback")
	var g := 0
	while g < 600:
		g += 1
		if pb == null or not bool(pb.get("playing")):
			break
		await process_frame


func _days(n: int) -> void:
	var done := 0
	var g := 0
	while done < n and g < n * 40 + 900:
		g += 1
		if await _dispose():
			continue
		var st: Dictionary = G.state
		if str(st.get("phase")) == "daily" and bool(st.get("settled")) != true:
			G.settle_current_round()
			await _wait_pb()
			done += 1
			continue
		elif str(st.get("phase")) == "daily" and bool(st.get("settled")):
			G.next_round()
			await process_frame
			continue
		await process_frame


func _run() -> void:
	Engine.time_scale = 8.0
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
	await _frames(30)
	var adv := 0
	while adv < 40:   # 自适应逐天推进至 W6D4(事件/冲动跳拍容差)
		var stx: Dictionary = G.state
		if int(stx.get("round", 1)) == 6 and int(stx.get("dayIndex", 1)) == 4:
			break
		await _days(1)
		adv += 1
	var s: Dictionary = G.state
	var r_now := int(s.get("round", 1))
	var d_now := int(s.get("dayIndex", 1))
	_check(r_now == 6 and d_now == 4, "快进至 W6D4 期末日(r=%d d=%d)" % [r_now, d_now])
	if r_now != 6 or d_now != 4:
		print("V15G: %d checks, %d failures" % [checks, fails])
		quit(1)
		return
	_check(str(G.F.day_kind_of(s)) == "final", "day_kind=final")
	var q_n := 0
	var q_border_ok := true
	var q_icon_n := 0
	var board_arr: Array = s.get("board", [])
	var cells: Array = main.board_cells
	for i in range(board_arr.size()):
		if str(board_arr[i].get("kind")) == "question":
			q_n += 1
			var sbx = (cells[i] as Object).get("cell_style")
			if sbx is StyleBoxFlat and not is_equal_approx((sbx as StyleBoxFlat).border_color.g, Color("2c6cb0").g):
				q_border_ok = false
			var sub_txt := ""
			for c in (cells[i] as Control).get_children():
				for cc in (c as Control).get_children():
					if cc is Label:
						sub_txt += str((cc as Label).text)
			if sub_txt.contains("题") or sub_txt.contains("语") or sub_txt.contains("数") or sub_txt.contains("英"):
				q_icon_n += 1
	_check(q_n >= 3, "期末 D4 题格 ≥3(实际 %d)" % q_n)
	_check(q_border_ok, "题格 accent 蓝描边可辨")
	_check(q_icon_n >= 1, "题格文案含科目/题名(实际 %d)" % q_icon_n)
	_shot("v15p2_final_board.png")
	print("V15G: %d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)
