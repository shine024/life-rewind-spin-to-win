extends SceneTree
## V15 试玩回归探针：真窗口按玩家链复现「小剧场图片位置坏/无法过下一天」
## 结算今天 → 播完 → 下一天 ×3 天；每步截图剧场带区 + 打印几何/按钮态
var G
var main
var fails := 0
var checks := 0

func _frames(n: int) -> void:
	for i in range(n):
		await process_frame

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + label)
	else:
		print("PASS  " + label)

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://ui_review/" + name)

func _day_replay_cleared() -> bool:
	var v = main.get("_day_replay_summary")
	return v == null or (v as Dictionary).is_empty()



func _click_real(btn: Button) -> void:
	var pt: Vector2 = btn.get_global_rect().get_center()
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		ev.position = pt
		ev.global_position = pt
		ev.pressed = down
		root.push_input(ev, true)


func _week_btn() -> Button:
	return main.get_node("NarrBar").get_meta("week_btn") if main.get_node("NarrBar").has_meta("week_btn") else null

func _band_state() -> String:
	var band: Control = main.get_node("TheaterBox")
	return "pos=%s size=%s playing=%s" % [str(band.position), str(band.size), str(band.get_meta("playing", false))]

func _wait_settled(sec: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(sec * 1000.0):
		await process_frame
		if bool(G.state.get("settled", false)) and not bool(main.get_node("TheaterBox").get_meta("playing", false)):
			return true
	return bool(G.state.get("settled", false))

func _first_button(node: Node) -> Button:
	if node is Button:
		return node
	for c in node.get_children():
		var b := _first_button(c)
		if b != null:
			return b
	return null


func _dismiss_modals() -> void:
	for attempt in range(6):
		var cl: Control = main.get_node("ChoiceLayer")
		var il: Control = main.get_node("ImpulseLayer")
		if cl.visible:
			var pending = G.ui_flags.get("choice_pending")
			if not pending is Dictionary or (pending.get("options", []) as Array).is_empty():
				break
			var card := _first_button(cl)
			if card == null:
				break
			print("  选卡前: pending_id=%s first_card=%s" % [str(pending.get("id")), str(card.text).replace("
", " ")])
			_click_real(card)
			await _frames(8)
		elif il.visible:
			G.choose_impulse(0)
		else:
			break
		await _frames(4)



func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	Engine.time_scale = 4.0
	var gs := load("res://scripts/game.gd")
	var game := Node.new()
	game.set_script(gs)
	game.name = "Game"
	root.add_child(game)
	await _frames(2)
	G = root.get_node("Game")
	var scene := load("res://scenes/main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await _frames(4)
	G.start_new_life(4242)
	await _frames(10)
	G.story_skip()
	await _frames(30)
	var band: Control = main.get_node("TheaterBox")
	print("BAND 开局: " + _band_state())
	# 三天循环
	for day in range(1, 4):
		var s0: Dictionary = G.state
		print("DAY %d 起: round=%s dayIndex=%s settled=%s | %s" % [day, str(s0.get("round")), str(s0.get("dayIndex")), str(s0.get("settled")), _band_state()])
		# ① 结算今天
		var wb := _week_btn()
		if wb == null:
			fails += 1
			print("FAIL  DAY %d 找不到 week_btn" % day)
			break
		print("  按钮: text=%s disabled=%s visible=%s" % [str(wb.text).replace("\n", " "), str(wb.disabled), str(wb.visible)])
		_click_real(wb)
		await _frames(6)
		_shot("v15r_day%d_settle.png" % day)
		print("  结算后: settled=%s | %s" % [str(G.state.get("settled")), _band_state()])
		var ok_settle: bool = await _wait_settled(14.0)
		_check(ok_settle, "DAY %d 结算完成（播完+settled）" % day)
		_shot("v15r_day%d_played.png" % day)
		await _dismiss_modals()
		var t1 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t1 < 10000 and not _day_replay_cleared():
			await _frames(4)
		_check(_day_replay_cleared(), "DAY %d 盘面回放回调完成（玩家可推进）" % day)
		_shot("v15r_day%d_replayed.png" % day)
		print("  播完: %s | %s" % [_band_state(), str(main.get_node("NarrBar").get_meta("week_btn").text).replace("\n", " ")])
		# ② 下一天
		var wb2 := _week_btn()
		var pt: Vector2 = wb2.get_global_rect().get_center()
		var blockers: Array = []
		var stack: Array = [root]
		while not stack.is_empty():
			var nd: Node = stack.pop_back()
			for c in nd.get_children():
				stack.append(c)
				if c is Control and (c as Control).get_global_rect().has_point(pt) and (c as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
					blockers.append("%s(%s)" % [str(c.name), str((c as Control).mouse_filter)])
		print("  按钮点覆盖: %s | choice_pending=%s replay_empty=%s" % [str(blockers), str(G.ui_flags.get("choice_pending")), str(_day_replay_cleared())])
		if not wb2.has_meta("hooked"):
			wb2.set_meta("hooked", true)
			wb2.pressed.connect(func(): print("  >>> week_btn FIRED, settled=%s phase=%s" % [str(G.state.get("settled")), str(G.state.get("phase"))]))
		print("  下一天前: disabled=%s visible=%s | phase=%s" % [str(wb2.disabled), str(wb2.visible), str(G.state.get("phase"))])
		_click_real(wb2)
		await _frames(8)
		await _dismiss_modals()
		await _frames(20)
		await _frames(20)
		var s1: Dictionary = G.state
		var advanced: bool = bool(s1.get("settled")) == false and str(s1.get("phase")) == "daily"
		_check(advanced, "DAY %d 下一天推进成功（dayIndex=%s round=%s）" % [day, str(s1.get("dayIndex")), str(s1.get("round"))])
		_shot("v15r_day%d_next.png" % day)
		print("  推进后: %s | %s" % [str({"phase": s1.get("phase"), "settled": s1.get("settled"), "dayIndex": s1.get("dayIndex")}), _band_state()])
	print("V15REGR: %d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)
