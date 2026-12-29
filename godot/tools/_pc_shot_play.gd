extends SceneTree
## B28 结算逐格连锁演出截图（真实窗口渲染，非 headless）：
##   Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/_pc_shot_play.gd
## 流程：跳过序章 → 日常周 → Game.settle_current_round() → 演出 0.5s/0.9s/1.4s/2.6s 各截一帧
##       → 等演出完（settle_playback.playing=false）+ 演算带出字后截收尾帧 → quit。
## 产出：godot/ui_review/pc_play_1..5.png（帧等待一律 process_frame 循环，不死等固定秒数）

func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))   # 锁目标分辨率（防系统缩放/记忆窗口改帧尺寸）
	DisplayServer.window_set_position(Vector2i(40, 40))
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)   # V14：置顶防后台限帧（演出秒驱 tween 采样失真）
	DisplayServer.window_move_to_foreground()
	var game_script := load("res://scripts/game.gd")
	var game = Node.new()
	game.set_script(game_script)
	game.name = "Game"
	root.add_child(game)
	await process_frame
	var G = root.get_node("Game")
	var scene := load("res://scenes/main.tscn")
	var main = scene.instantiate()
	root.add_child(main)
	await process_frame

	var out := "res://ui_review"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))

	# 1) 跳过序章 → 日常周（第 1 周，盘面已随机落位）
	G.start_new_life(4242)
	var guard := 0
	while G.state.get("phase") == "story" and guard < 40:
		guard += 1
		G.story_advance()
		await process_frame
	# 等轮盘落位演出结束（同 _pc_shot 捷径：~1.5s 帧数）
	await _wait_frames(90)

	# 1b) 盘上无行为格 → 每周用免费抽取填池（B27：池中行为次周 spin 随机落位），推进到有落位的周再截
	var pb = main.get("settle_playback")
	print("probe: week=%s life=%s board_behaviors=%s pool=%s" % [
		str(int(G.state.get("round", 0))), str(int(G.meta.get("life", 1.0))),
		str(_count_board_behaviors(G)), str((G.state.get("habitPool") as Array).size()) if G.state.get("habitPool") is Array else "?"])
	guard = 0
	while guard < 4 and not _board_has_behavior(G):
		guard += 1
		for d in range(DRAWS_PER_WEEK):   # 免费定向抽取入池
			var dr: Dictionary = G.draw_behavior()
			if not dr.get("ok"):
				break
			await _wait_frames(6)
		G.settle_current_round()
		await _wait_playback_done(pb)
		await _wait_frames(30)   # 等演算带收尾
		G.next_round()
		await process_frame
		await _wait_frames(90)   # 等下一周轮盘落位演出


	# 2) 结算 → 连锁演出进行中每 ~14 帧截一帧（真机帧率有漂移，不折算秒数；
	#    密采样保证弧线（每步仅 ~0.57s 可见窗）与进度角标必入镜，工单要求的最少两帧天然覆盖）
	G.settle_current_round()
	await process_frame
	var pb2 = main.get("settle_playback")
	var shot_i := 0
	while shot_i < 16:
		await _wait_frames(14)
		shot_i += 1
		_shot(out + "/pc_play_%d.png" % shot_i)
		if pb2 == null or not bool(pb2.get("playing")):
			break

	# 3) 等连锁演出完（playing=false）+ 演算带出字节拍 → 收尾帧
	await _wait_playback_done(pb2)
	await _wait_frames(80)
	shot_i += 1
	_shot(out + "/pc_play_%d.png" % shot_i)

	print("PC_PLAY_SHOTS_DONE")
	quit(0)


const DRAWS_PER_WEEK := 3   # = 引擎 DRAW_FREE_PER_WEEK（每周免费定向抽取 3 次）

func _wait_frames(n: int) -> void:
	for i in range(n):
		await process_frame


## 等连锁演出层 playing=false（帧循环；1800 帧上限防卡死）
func _wait_playback_done(pb) -> void:
	var guard := 0
	while guard < 1800:
		guard += 1
		if pb == null or not bool(pb.get("playing")):
			break
		await process_frame


## 盘面外圈/任意格是否有落位行为（B27 随机落位）
func _board_has_behavior(G) -> bool:
	return _count_board_behaviors(G) > 0


func _count_board_behaviors(G) -> int:
	var board: Array = G.state.get("board", []) if G.state.get("board") is Array else []
	var n := 0
	for cell in board:
		if cell is Dictionary and cell.get("behavior") != null:
			n += 1
	return n


func _shot(path: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("shot: ", path)
