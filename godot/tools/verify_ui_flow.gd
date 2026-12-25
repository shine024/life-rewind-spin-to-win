extends SceneTree
## T4+T5 验收（headless）：
##   Godot --headless --path godot --script res://tools/verify_ui_flow.gd
## 注：--script 模式不加载 autoload，这里手动把 Game 实例挂到 root（与 autoload 等价），
##     main_ui.gd 里的 `Game` 标识符通过 root 下同名节点解析（GDScript 全局标识符
##     在运行时由 autoload 注入；headless 脚本模式需手动 add_child 使其生效）。

var G  # Game 单例（headless --script 模式无 autoload，运行时手动挂载）

func _initialize() -> void:
	var game_script := load("res://scripts/game.gd")
	var game = Node.new()
	game.set_script(game_script)
	game.name = "Game"
	root.add_child(game)
	# 等 G._ready（引擎/存档初始化）
	await process_frame
	G = root.get_node("Game")
	var fails: Array[String] = []
	var scene := load("res://scenes/main.tscn")
	if scene == null:
		printerr("FAIL  main.tscn 加载失败")
		quit(1)
		return
	var main = scene.instantiate()
	root.add_child(main)
	await process_frame  # _ready 跑完

	# ---- 1) 序章 ----
	G.start_new_life(1234)
	await process_frame
	if G.state.get("phase") != "story":
		fails.append("新人生应为 story 阶段，实际 %s" % str(G.state.get("phase")))
	var beats_total := 0
	var acts: Array = G.F.STORY.prologue
	for a in acts:
		beats_total += a.beats.size()
	var sys_cnt := {"n": 0}
	G.sys_line_shown.connect(func(_t): sys_cnt["n"] = sys_cnt["n"] + 1)
	var guard := 0
	while G.state.get("phase") == "story" and guard < 40:
		guard += 1
		G.story_advance()
		await process_frame
	if G.state.get("phase") != "daily":
		fails.append("序章走完应为 daily，实际 %s" % str(G.state.get("phase")))
	else:
		print("PASS  序章 %d beats 推进 → 进入 %s 第 %s 周" % [beats_total, G.F.stage_of(G.state).get("name"), str(int(G.state.round))])

	# ---- 2) 盘面结构 ----
	var board: Array = G.state.board
	if board.size() != 25:
		fails.append("board 不是 25 格: %d" % board.size())
	var course_n := 0
	var play_n := 0
	for idx in [6, 7, 8, 11, 12, 13, 16, 17, 18]:
		var c: Dictionary = board[idx]
		if c.kind == "course":
			course_n += 1
		elif c.kind == "play":
			play_n += 1
	if course_n + play_n != 9:
		fails.append("中央 3×3 应 9 格，实际课时 %d + 玩耍 %d" % [course_n, play_n])
	else:
		print("PASS  中央 3×3：%d 课时 + %d 玩耍" % [course_n, play_n])

	# ---- 3) 周流程 ----
	var stage_events := {"n": 0}
	G.stage_event.connect(func(_t, _tone): stage_events["n"] = stage_events["n"] + 1)
	if G.state.get("questOffer") != null:
		if not G.accept_quest(G.state.questOffer):
			fails.append("接取任务失败")
	if not G.settle_current_round():
		fails.append("结算失败")
	await process_frame
	if not G.state.settled:
		fails.append("结算后 settled 应为 true")
	if stage_events["n"] <= 0:
		fails.append("演出带事件数应 ≥1，实际 %d" % stage_events["n"])
	else:
		print("PASS  结算触发演出事件 %d 次" % stage_events["n"])
	if sys_cnt["n"] <= 0:
		fails.append("毒舌台词未触发")
	else:
		print("PASS  毒舌台词气泡已触发")
	if not G.next_round():
		fails.append("下一周失败")
	elif int(G.state.round) != 2:
		fails.append("应为第 2 周，实际 %s" % str(G.state.round))
	else:
		print("PASS  周流转：第 1 周 → 第 %s 周" % str(int(G.state.round)))
	await process_frame

	# ---- 4) 存档往返 ----
	var sp_snapshot := float(G.state.sp)
	if not G.SV.has_run():
		fails.append("UI 流程后应有存档")
	var reloaded = G.SV.load_run()
	if reloaded == null or float(reloaded.sp) != sp_snapshot:
		fails.append("存档往返失败")
	else:
		print("PASS  存档往返（sp=%s）" % str(sp_snapshot))

	# ---- 5) R3：商城开关桥 ----
	G.shop_toggle(true)
	if not (G.state.get("shop") is Dictionary and G.state.shop.get("open")):
		fails.append("shop_toggle(true) 未开 state.shop")
	else:
		print("PASS  商城开门 state.shop.open")
	G.shop_toggle(false)
	if G.state.get("shop") != null:
		fails.append("shop_toggle(false) 未关 state.shop")
	else:
		print("PASS  商城关门 state.shop=null")

	# ---- 6) R3：背包放置/取回桥（book 形状 1×2，开局 2×2 可放）----
	var bag_before: int = G.state.bag.placed.size()
	var bp: Dictionary = G.bag_place("book", 0, 0, 0)
	if not bp.get("ok", false):
		fails.append("bag_place 报错: %s" % str(bp.get("error")))
	elif G.state.bag.placed.size() != bag_before + 1:
		fails.append("bag_place 后 placed 未 +1")
	else:
		print("PASS  bag_place：placed %d → %d" % [bag_before, G.state.bag.placed.size()])
	var br: Dictionary = G.bag_remove("book")
	if not br.get("ok", false):
		fails.append("bag_remove 报错: %s" % str(br.get("error")))
	elif not (G.state.get("bagStash", []) as Array).has("book"):
		fails.append("bag_remove 后装备未回 bagStash")
	else:
		print("PASS  bag_remove：装备回 bagStash")
	# 复原（placed 恢复 + stash 不留测试残留）
	G.state.bagStash = []
	G.SV.save_run(G.state)

	# ---- 7) R3：演出带队列（第一条立即播、后续排队、stage_done 弹下一条）----
	while G._stage_busy or not G._stage_queue.is_empty():
		G.stage_done()
	G._queue_stage("队列测试 A", "info")
	G._queue_stage("队列测试 B", "info")
	if G._stage_queue.size() != 1:
		fails.append("演出队列：A 播出后 B 应在队（size=1），实际 %d" % G._stage_queue.size())
	else:
		print("PASS  演出队列：A 立即播出、B 在队（size=1）")
	G.stage_done()
	if not G._stage_queue.is_empty():
		fails.append("stage_done 后队列应为空，实际 %d" % G._stage_queue.size())
	else:
		print("PASS  演出队列：stage_done 弹出 B → 队列清空")
	G.stage_done()  # 清 busy，交还演出带稳态

	if fails.is_empty():
		print("T4+T5+R3 UI 全流程验收：全部通过 ✓")
		quit(0)
	else:
		for x in fails:
			printerr("FAIL  %s" % x)
		print("T4+T5 验收：失败 %d 项" % fails.size())
		quit(1)
