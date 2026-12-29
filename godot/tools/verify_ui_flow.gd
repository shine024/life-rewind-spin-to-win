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
	G.meta.storySeen = false   # V14 v7：断言前提=新玩家档（storySeen 门后，复用测试档 meta 会直进 daily）
	G.SV.save_meta(G.meta)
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

	# ---- 2) 盘面结构（V14 v2 全随机：全盘散布断言，无固定分区） ----
	var board: Array = G.state.board
	if board.size() != 25:
		fails.append("board 不是 25 格: %d" % board.size())
	var course_n := 0
	var play_n := 0
	var gen_n := 0
	var long_n := 0
	for c in board:
		if c.kind == "course":
			course_n += 1
		elif c.kind == "play":
			play_n += 1
		elif c.kind == "behavior":
			if c.bclass == "gen":
				gen_n += 1
			elif c.bclass == "long":
				long_n += 1
	if course_n < 4 or course_n > 10:
		fails.append("v2 课时数越界: %d" % course_n)
	elif gen_n + long_n < 3:
		fails.append("v2 行为格过少: gen %d + long %d" % [gen_n, long_n])
	else:
		print("PASS  v2 全随机盘面：%d 课时 + %d 玩耍 + gen %d / long %d（全盘散布）" % [course_n, play_n, gen_n, long_n])

	# ---- 3) 周流程 ----
	var stage_events := {"n": 0}
	G.stage_event.connect(func(_t, _tone): stage_events["n"] = stage_events["n"] + 1)
	if G.state.get("questOffer") != null:
		if not G.accept_quest(G.state.questOffer):
			fails.append("接取任务失败")
	# V11 R11-2 手牌制适配：settle 前全放手牌（工具驱动）
	while (G.state.get("hand") is Array) and not (G.state.hand as Array).is_empty():
		var emps: Array = G.F.empty_habit_slots(G.state)
		if emps.is_empty():
			break
		if not G.F.place_hand_card(G.state, str((G.state.hand as Array)[0].uid), int(emps[0])).get("ok"):
			break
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

	# ---- 6) R3：背包放置/取回桥（printer 形状 1×2，开局 2×2 可放；R12-6 后 book 已删）----
	var bag_before: int = G.state.bag.placed.size()
	var bp: Dictionary = G.bag_place("printer", 0, 0, 0)
	if not bp.get("ok", false):
		fails.append("bag_place 报错: %s" % str(bp.get("error")))
	elif G.state.bag.placed.size() != bag_before + 1:
		fails.append("bag_place 后 placed 未 +1")
	else:
		print("PASS  bag_place：placed %d → %d" % [bag_before, G.state.bag.placed.size()])
	var br: Dictionary = G.bag_remove("printer")
	if not br.get("ok", false):
		fails.append("bag_remove 报错: %s" % str(br.get("error")))
	elif not (G.state.get("bagStash", []) as Array).has("printer"):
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

	# ---- 8) R5：卖出/佩戴/消耗品桥 ----
	# 8a 卖出往返：正常流程 state.items 恒空（无 replace 物品），构造持有后测引擎语义
	G.shop_toggle(true)
	var items_before: int = (G.state.get("items", []) as Array).size()
	if items_before == 0:
		G.state.items.append({"id": "energy", "prof": 0.0})
		items_before = 1
	var sell_id: String = str(G.state.items[0].get("id"))
	var sp_before: float = float(G.state.sp)
	var sr: Dictionary = G.shop_sell(sell_id)
	if not sr.get("ok"):
		fails.append("shop_sell 失败: %s" % str(sr.get("error")))
	else:
		if (G.state.get("items", []) as Array).size() != items_before - 1:
			fails.append("卖出后 items 未减")
		elif float(G.state.sp) <= sp_before:
			fails.append("卖出未回款")
		else:
			print("PASS  商城卖出（+%s 积分，返还 %s）" % [str(float(G.state.sp) - sp_before), str(sr.get("refund"))])
	# 8b 卖出门：商城关闭时卖出应失败（引擎 shop open 门）
	if not (G.state.get("items", []) as Array).is_empty():
		var sell_id2: String = str(G.state.items[0].get("id"))
		var sp_mid: float = float(G.state.sp)
		G.shop_toggle(false)
		var sr2: Dictionary = G.shop_sell(sell_id2)
		if sr2.get("ok"):
			fails.append("商城关门后卖出不应成功")
		G.shop_toggle(true)
	# 8c 背包物品排序（move_item：先加两件测换序）
	(G.state.get("items", []) as Array).append({"id": "energy", "prof": 0.0})
	(G.state.get("items", []) as Array).append({"id": "talk", "prof": 0.0})
	var first_id: String = str(G.state.items[0].get("id"))
	var mr: Dictionary = G.item_move(first_id, 1)
	if not mr.get("ok"):
		fails.append("item_move 失败: %s" % str(mr.get("error")))
	elif str(G.state.items[0].get("id")) == first_id:
		fails.append("item_move 后顺序未变")
	else:
		print("PASS  背包物品排序（move_item 换序）")
	var mr2: Dictionary = G.item_move(str(G.state.items[1].get("id")), -1)
	if not mr2.get("ok"):
		fails.append("item_move(-1) 失败: %s" % str(mr2.get("error")))
	# 8d 方法佩戴/卸下往返
	var any_method: String = "cuotiben"
	var eq_arr: Array = G.meta.get("equippedMethods", []) if G.meta.get("equippedMethods") is Array else []
	var worn_before: bool = eq_arr.has(any_method)
	var eq_err: String = G.toggle_equip(any_method)
	if eq_err != "":
		print("NOTE  toggle_equip 返回提示: %s（槽满场景，按非佩戴处理）" % eq_err)
	var eq_arr2: Array = G.meta.get("equippedMethods", []) if G.meta.get("equippedMethods") is Array else []
	var worn_now: bool = eq_arr2.has(any_method)
	G.toggle_equip(any_method)
	var eq_arr3: Array = G.meta.get("equippedMethods", []) if G.meta.get("equippedMethods") is Array else []
	if worn_now == eq_arr3.has(any_method):
		fails.append("toggle_equip 往返未复位")
	elif worn_now == worn_before and eq_err == "":
		fails.append("toggle_equip 第一次未翻转佩戴状态")
	else:
		print("PASS  方法佩戴/卸下往返")
	# 8e 锁定券桥（无券时给一张再调）
	G.state.consumables.lockticket = 1.0
	var lt: Dictionary = G.use_lock_ticket()
	if not lt.get("ok"):
		fails.append("use_lock_ticket 失败: %s" % str(lt.get("error")))
	elif not G.state.get("lockTicketActive"):
		fails.append("锁定券使用后 lockTicketActive 未置位")
	else:
		print("PASS  锁定券使用")
	# 8f 付费再抽桥存在性（不强跑——rng 依赖）
	if not G.has_method("draw_behavior_paid"):
		fails.append("draw_behavior_paid 桥缺失")
	else:
		print("PASS  draw_behavior_paid 桥存在")
	G.shop_toggle(false)

	# ---- 9) R7：epilogue 尾声幕（数据直查 + 桥 + compute_ending 返回键）----
	# 9a 数据直查：8 结局各有 epilogue.beats 4 拍，末拍含 %d 占位符
	var ep_bad := 0
	for eid in G.F.D.endings.order:
		var epd: Dictionary = G.F.D.endings.endings[eid].get("epilogue", {})
		var ep_beats: Array = epd.get("beats", []) if epd.get("beats") is Array else []
		if ep_beats.size() != 4 or not String(ep_beats[3]).contains("%d"):
			ep_bad += 1
			printerr("FAIL  epilogue 数据 %s: beats=%d" % [eid, ep_beats.size()])
	if ep_bad > 0:
		fails.append("epilogue 数据不完整 %d/8" % ep_bad)
	else:
		print("PASS  epilogue 数据 8 结局 × 4 拍（末拍含 %d）")
	# 9b 桥：塞 lastEnding 后 epilogue_beats 返回 4 拍且 %d 已替换为下一世代号
	G.meta.lastEnding = {"id": "perfect", "epilogue": G.F.D.endings.endings.perfect.epilogue}
	var beats: Array = G.epilogue_beats()
	if beats.size() != 5:
		fails.append("epilogue beats = %d，应为 5（R12-4 现世回响第 5 拍）" % beats.size())
	else:
		print("PASS  epilogue beats 5 拍（含现世回响）")
	var beat_str := ""
	for b in beats:
		if String(b).contains("%d"):
			fails.append("epilogue beat 未替换占位符: %s" % b)
			break
		beat_str = String(b)
	# 9c compute_ending 返回键：构造最小 state（低学力 → relapse）验引擎真带出 epilogue
	var ep_state := {
		"result": {"tier": {"id": "u_top", "rank": 4.0, "name": "顶尖名校"}},
		"stats": {"stress": 30.0, "mood": 70.0},
		"habits": [], "negativeHabits": [], "hobbies": [], "track": [],
		"thinking": 0.0, "logic": 0.0, "retainedThisLife": 0.0,
		"exp": {}, "methods": [],
	}
	for sid in G.F.SUBJECT_IDS:
		ep_state.exp[sid] = 0.0
	var le: Dictionary = G.F.compute_ending(ep_state, {"life": 1})
	if le.get("epilogue") is Dictionary and (le.get("epilogue") as Dictionary).get("beats", []).size() == 4:
		print("PASS  compute_ending 返回携带 epilogue（%s，桥末拍「%s」）" % [str(le.id), beat_str])
	else:
		fails.append("compute_ending 未携带 epilogue")
	# 清理：不留测试残留（9b 塞的 lastEnding 还原）
	G.meta.lastEnding = {}

	# ---- 10) R9：playStage 演出带（小人/飘字/横幅 + info 过滤 + 点击跳过清场）----
	var band: Control = main.get("stage_band")
	# V14 v2 几何断言：StageBand 挂 TheaterBand 顶层（横贯全宽剧场带），底边不压 NarrationBar(600)
	var parent_name := str(band.get_parent().name)
	var narr_top: float = (main.narration_bar as Control).global_position.y
	if parent_name != "TheaterBand":
		fails.append("StageBand 应挂 TheaterBand 顶层（v2 横贯剧场带），实际父: %s" % parent_name)
	elif narr_top < band.global_position.y or narr_top + main.narration_bar.size.y > band.global_position.y + band.size.y:
		fails.append("旁白未落在剧场底部（剧场底边 %s，旁白顶边 %d）" % [str(int(band.global_position.y + band.size.y)), int(narr_top)])
	else:
		print("PASS  StageBand v2 剧场带几何：TheaterBand 顶层横贯（旁白位于剧场底部）")
	print("INFO  StageBand 几何：global_y=%s 高=%s 底边=%s" % [
		str(int(band.global_position.y)), str(int(band.size.y)), str(int(band.global_position.y + band.size.y))])
	var body: Control = band.get_meta("body")
	var lines_in: Array = [
		{"type": "course", "subject": "math", "value": 2.5, "cellIdx": 7.0, "text": "🔢 数学课×2：+2.5", "tone": "gain"},
		{"type": "negative", "value": -1.0, "text": "💢 测试负面固化", "tone": "bad"},
		{"type": "event", "text": "🎲 周事件测试：演出带横幅", "tone": "event"},
		{"type": "info", "text": "info 不该出现"},
	]
	G.play_stage(lines_in)
	if not bool(band.get_meta("playing", false)):
		fails.append("play_stage 后 playing 应为 true")
	else:
		print("PASS  playStage 桥接（Game.play_stage → 演出带 playing=true）")
	await create_timer(0.75).timeout   # 真实时间：3 拍全生成（0/0.22/0.44s 节拍；headless 帧率不锁，不能按帧等）
	var actor_n := 0
	var fx_n := 0
	var banner_n := 0
	for c in body.get_children():
		if c is VBoxContainer:
			actor_n += 1
		elif c is Label:
			if str((c as Label).text).begins_with("🎲"):
				banner_n += 1
			else:
				fx_n += 1
	if actor_n != 3:
		fails.append("演出带应 3 个小人（info 被过滤），实际 %d" % actor_n)
	else:
		print("PASS  playStage 演出件：3 小人生成（info 过滤 + 220ms 节拍）")
	if fx_n < 5:
		fails.append("感叹号/飘字应 ≥5 件（2+2+1），实际 %d" % fx_n)
	else:
		print("PASS  playStage 飘字/感叹号：mark+float 共 %d 件" % fx_n)
	if banner_n != 1:
		fails.append("事件横幅应 1 条，实际 %d" % banner_n)
	else:
		print("PASS  playStage 横幅：周事件置顶展示")
	# 等 3.4s+：飘字 1.1s/感叹号 1.4s/横幅 2.8s 自清，小人持留台上（对齐 web actor 不删）
	await create_timer(3.4).timeout
	var actor_n2 := 0
	var fx_n2 := 0
	for c in body.get_children():
		if c is VBoxContainer:
			actor_n2 += 1
		else:
			fx_n2 += 1
	if fx_n2 != 0:
		fails.append("飘字/横幅应已自清，残留 %d 件" % fx_n2)
	elif actor_n2 != 3:
		fails.append("小人应持留台上（3 个），实际 %d" % actor_n2)
	else:
		print("PASS  playStage 生命周期：飘字/横幅按时自清，小人持留")
	# 点击跳过：重播 → 立即 stop → 清场 + pending 拍丢弃
	G.play_stage(lines_in)
	await create_timer(0.1).timeout   # 仅首拍可能落地
	main._play_stage_stop()
	if bool(band.get_meta("playing", false)):
		fails.append("stop 后 playing 应为 false")
	await create_timer(0.15).timeout   # queue_free 生效
	if not (body.get_children() as Array).is_empty():
		fails.append("stop 后 body 应清空，实际 %d 件" % body.get_children().size())
	else:
		print("PASS  playStage 点击跳过：body 清空 + playing=false")
	await create_timer(0.6).timeout   # 后续节拍（0.22/0.44s）应被会话号守卫丢弃
	if not (body.get_children() as Array).is_empty():
		fails.append("stop 后 pending 拍未丢弃（body %d 件）" % body.get_children().size())
	else:
		print("PASS  playStage pending 拍丢弃（stop 期间不再生成）")

	if fails.is_empty():
		print("T4+T5+R3 UI 全流程验收：全部通过 ✓")
		quit(0)
	else:
		for x in fails:
			printerr("FAIL  %s" % x)
		print("T4+T5 验收：失败 %d 项" % fails.size())
		quit(1)
