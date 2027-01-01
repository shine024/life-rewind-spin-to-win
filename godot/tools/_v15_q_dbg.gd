extends SceneTree
var G
var main
func _initialize() -> void:
	call_deferred("_run")
func _frames(n: int) -> void:
	for i in range(n):
		await process_frame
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
	while done < n and g < n * 40 + 600:
		g += 1
		if await _dispose():
			continue
		var st: Dictionary = G.state
		if str(st.get("phase")) != "daily":
			await process_frame
			continue
		if bool(st.get("settled")) != true:
			G.settle_current_round()
			await _wait_pb()
			done += 1
			continue
		G.next_round()
		await process_frame
func _run() -> void:
	Engine.time_scale = 6.0
	var game := Node.new()
	game.set_script(load("res://scripts/game.gd"))
	game.name = "Game"
	root.add_child(game)
	await process_frame
	G = root.get_node("Game")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(2)
	G.start_new_life(4242)
	await _frames(10)
	G.story_skip()
	await _frames(30)
	await _days(15)
	var st: Dictionary = G.state
	print("r=%d d=%d kind(W3D5)=%s" % [int(st.round), int(st.dayIndex), str(G.F.day_kind_of(st))])
	var cells: Array = main.board_cells
	var board_arr: Array = st.get("board", [])
	for i in range(board_arr.size()):
		if str(board_arr[i].get("kind")) == "question":
			var c: Control = cells[i]
			var sbx = c.get_theme_stylebox("panel")
			print("Q%d sb=%s" % [i, str(sbx)])
			var bc: Control = c
			print("Q%d base_border meta? cell_style.border=%s" % [i, str(c.get("cell_style").border_color) if c.get("cell_style") != null else "?"])
	# 月考天结看 exam lines
	await _dispose()
	G.settle_current_round()
	await _wait_pb()
	await _frames(8)
	var ls: Dictionary = G.state.get("lastSummary") if G.state.get("lastSummary") is Dictionary else {}
	var lines: Array = ls.get("lines", []) if ls.get("lines") is Array else []
	var exam_n := 0
	for l in lines:
		if l is Dictionary and str(l.get("type")) == "exam":
			exam_n += 1
			print("EXAMLINE: %s" % str(l.get("text", "")).substr(0, 60))
	print("exam_lines=%d settled=%s dayIndex=%d" % [exam_n, str(st.get("settled")), int(G.state.get("dayIndex", 1))])
	quit(0)
