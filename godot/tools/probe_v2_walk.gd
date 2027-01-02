extends SceneTree
## V16-0 探针:真窗口自动走 3 学期(固定 seed,决策脚本化),产出:
##   godot/ui_review/v2_walk_01..08.png(8 张)
##   godot/ui_review/v2_walk_log.json(每转决策数/总决策/每分钟决策数)
##   Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/probe_v2_walk.gd
## 决策口径(§5.1 有效决策):周末门 1/商店选 1/事件选项 1/考试牌放置 1;摇/跳过演出不计。

var ui: Control
var decisions_log: Array = []
var total_decisions := 0
var t_start := 0.0
var shot := {}  # 截图 flag:已截过的不再截

func _initialize() -> void:
	t_start = Time.get_ticks_msec() / 1000.0
	var scene := load("res://scenes/v2_slice.tscn")
	ui = scene.instantiate()
	root.add_child(ui)
	# seed 可从命令行:user args 第一个整数(缺省 20270103)
	var seed_override := 0
	for a in OS.get_cmdline_user_args():
		if str(a).is_valid_int():
			seed_override = int(a)
			break
	await process_frame
	await process_frame
	if seed_override > 0:
		ui.start_new_game(seed_override)
	root.set_size(Vector2i(1280, 720))
	await _shot("01_open", 8)
	var guard := 0
	while guard < 3000 and not bool(ui.state.get("game_over", false)):
		guard += 1
		var phase := str(ui.state.get("phase", "week"))
		var d0: int = ui.decision_count
		var wk := _week_key()
		if phase == "week":
			if bool(ui.state.get("pendingTrackChoose", false)):
				await _shot_once("09_track")
				ui._show_track_choose()
				await process_frame
				var sci := _find_button("理科轨")
				if sci != null:
					sci.emit_signal("pressed")
				else:
					var fb: Button = _find_btn(ui.overlay, "文科轨")
					if fb != null:
						fb.emit_signal("pressed")
				await process_frame
			ui._on_spin()
			await _wait_settle()
			await _handle_method_choice_if_any()
			await _handle_event_if_any()
			await _shot_once("03_settle_tail")
		elif phase == "weekend":
			await _auto_weekend()
		elif phase == "exam":
			await _auto_exam()
		else:
			break
		var dw: int = ui.decision_count - d0
		total_decisions += dw
		if dw > 0 or _week_key() != wk:
			decisions_log.append({"at": wk, "next": _week_key(), "decisions": dw})
		await process_frame
	# 结束统计
	var t_end := Time.get_ticks_msec() / 1000.0
	var weeks_played := int(ui.state.get("counters", {}).get("weeksPlayed", 0))
	var dpm := 0.0
	if weeks_played > 0:
		dpm = float(total_decisions) / (float(weeks_played) * 40.0 / 60.0)
	var log := {
		"seed": ui.seed_val,
		"weeks_played": weeks_played,
		"semesters_started": int(ui.state.get("semester_idx", 0)) + 1,
		"total_decisions": total_decisions,
		"elapsed_probe_sec": t_end - t_start,
		"decisions_per_min_assuming_40s_per_turn": dpm,
		"per_turn_decisions": total_decisions if weeks_played == 0 else float(total_decisions) / float(weeks_played),
		"turns_log": decisions_log,
		"game_over": bool(ui.state.get("game_over", false)),
		"game_over_reason": str(ui.state.get("game_over_reason", "")),
		"counters": ui.state.get("counters", {}),
		"points": int(ui.state.get("points", 0)),
	}
	var f := FileAccess.open("res://ui_review/v2_walk_log.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(log, "  "))
	f.close()
	print("probe done: weeks=%d decisions=%d dpm(40s/turn)=%.2f game_over=%s(%s)" % [weeks_played, total_decisions, dpm, str(log.game_over), str(log.game_over_reason)])
	await _shot("08_end", 6)
	quit(0)

func _week_key() -> String:
	return "S%dW%d" % [int(ui.state.get("semester_idx", 0)) + 1, int(ui.state.get("week", 0))]

func _wait_settle() -> void:
	var g := 0
	# 演出中截 02(第 4 拍)
	var shot_mid := false
	while ui.playback_active and g < 900:
		g += 1
		await process_frame
		if not shot_mid and g == 5:
			shot_mid = true
			await _shot_once("02_mid_settle")
	while ui.playback_active and g < 1200:
		g += 1
		await process_frame
	await process_frame

func _handle_method_choice_if_any() -> void:
	if not (ui.state.get("method_choice_pending", []) as Array).is_empty() and ui.overlay.visible:
		await _shot_once("05b_method")
		var pend: Array = ui.state.get("method_choice_pending", [])
		ui._on_method_choice(str(pend[0]))
		await process_frame

func _handle_event_if_any() -> void:
	if not (ui.pending_event as Dictionary).is_empty():
		await _shot_once("04_event")
		ui._on_event_pick(0)
		await process_frame

func _auto_weekend() -> void:
	if not ui.overlay.visible:
		ui._show_weekend()
	await process_frame
	await _shot_once("05_weekend")
	# 门:第一个 available
	var gates: Array = ui.EngineV2.gate_options(ui.state)
	for g in gates:
		if bool(g.get("available", false)):
			var gate := str(g.get("gate", ""))
			ui._on_gate(gate, g)
			await process_frame
			# 习惯门子页:点第一个推/戒
			var push_btn := _find_button("推 +1")
			if push_btn != null and not push_btn.disabled:
				push_btn.emit_signal("pressed")
			else:
				var quit_btn := _find_button("戒 −2")
				if quit_btn != null:
					quit_btn.emit_signal("pressed")
			await process_frame
			# 门若开事件
			await _handle_event_if_any()
			break
	# 商店
	var offer: Array = ui.state.get("shop_offer", [])
	if (offer as Array).is_empty():
		ui._on_shop_skip()
	else:
		ui._on_shop_pick(str(offer[0]))
	await process_frame
	ui._on_weekend_done()
	await process_frame
	# 若进考试 intro
	if str(ui.state.get("phase", "")) == "exam" and ui.overlay.visible:
		var go := _find_button("进考场")
		if go != null:
			await _shot_once("06_exam_intro")
			go.emit_signal("pressed")
			await process_frame

func _auto_exam() -> void:
	if ui.overlay.visible:
		var go := _find_button("进考场")
		if go != null:
			await _shot_once("06_exam_intro")
			go.emit_signal("pressed")
			await process_frame
			return
		var cont := _find_button("继续")
		if cont != null:
			cont.emit_signal("pressed")
			await process_frame
			return
	var exam: Dictionary = ui.state.get("exam", {})
	if (exam as Dictionary).is_empty():
		return
	if not bool(exam.get("finished", false)):
		var hand: Array = exam.get("hand", [])
		var placed := 0
		for cid0 in hand:
			var cid := str(cid0)
			var cell := _first_empty_ui()
			if cell >= 0 and ui.EngineV2.exam_place_card(ui.state, cid, cell):
				placed += 1
		ui.decision_count += placed
		if placed > 0:
			ui._refresh_board()
		await _shot_once("07_exam_round")
		ui._on_spin()
		await _wait_settle()
		await _handle_event_if_any()

func _first_empty_ui() -> int:
	var board: Array = ui.state.get("board", [])
	for i in board.size():
		if str(board[i]) == "":
			return i
	return -1

func _find_button(text_prefix: String) -> Button:
	return _find_btn(ui.overlay, text_prefix)

func _find_btn(n: Node, prefix: String) -> Button:
	for c in n.get_children():
		if c is Button and str(c.text).begins_with(prefix):
			return c
		var deep := _find_btn(c, prefix)
		if deep != null:
			return deep
	return null

func _shot_once(key: String) -> void:
	if shot.has(key):
		return
	shot[key] = true
	await _shot(key, 5)

func _shot(key: String, frames: int) -> void:
	for i in range(frames):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://ui_review/v2_walk_%s.png" % key))
	print("shot: v2_walk_%s.png" % key)
