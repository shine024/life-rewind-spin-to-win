extends SceneTree
## T4+T5 验收（headless）：
##   Godot --headless --path godot --script res://tools/verify_ui_flow.gd
## 仅验证 Game 桥接、不实例化 UI：在命令末尾加 -- --game-bridges-only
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
	if OS.get_cmdline_user_args().has("--game-bridges-only"):
		G.meta = G.F.default_meta()
		G.meta.stageId = "senior_y1"
		G.start_next_run(1234)
		_verify_bag_stock(fails)
		_verify_stage_carry(fails)
		game.free()
		G = null
		_finish(fails, "Game 桥接")
		return
	var scene := load("res://scenes/main.tscn")
	if scene == null:
		printerr("FAIL  main.tscn 加载失败")
		quit(1)
		return
	var main = scene.instantiate()
	if main.get_script() == null:
		main.free()
		_finish(["main.tscn 的 UI 脚本未加载"], "T4+T5 UI 全流程")
		return
	root.add_child(main)
	await process_frame  # _ready 跑完

	# ---- 1) 序章 ----
	# v7 storySeen 门后：复用测试档（storySeen=true）会直进 daily 而误报——断言「新人生=story」
	# 需新玩家档。start_new_life 内部 SV.load_meta() 从盘重载，内存注入会被覆盖——必须落盘
	G.meta.storySeen = false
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
		fails.append("下一天失败")
	elif int(G.state.dayIndex) != 2: # V12 日循环：next_round=天推进（round=周号驻留）
		fails.append("应为第 2 天，实际 %s（round=%s）" % [str(G.state.dayIndex), str(G.state.round)])
	else:
		print("PASS  天流转：第 1 天 → 第 %s 天（周 %s）" % [str(int(G.state.dayIndex)), str(int(G.state.round))])
	await process_frame

	# ---- 3b) V15-P0：冲动弹层按钮可见断言（评审 1.5-a 回归锚;旧崩坏态=1 字宽竖排不可读） ----
	G.state.impulseChoice = {"evId": "comicTempt", "chosen": null}
	G.state_changed.emit()
	await process_frame
	await process_frame
	var imp_layer: Control = main.get_node("ImpulseLayer")
	if not imp_layer.visible:
		fails.append("冲动弹层置入后不可见")
	else:
		var imp_cards: Control = imp_layer.get_meta("menu").get_child(0).get_child(0)
		var imp_ok := imp_cards.get_child_count() > 0
		for c in imp_cards.get_children():
			if (c as Control).size.x <= 200.0:
				imp_ok = false
		if not imp_ok:
			fails.append("冲动选项卡宽 ≤200(1 字宽竖排崩坏回归)")
		else:
			print("PASS  冲动弹层选项卡 %d 张全宽 >200 可读" % imp_cards.get_child_count())
	G.choose_impulse(0)
	await process_frame
	await process_frame
	if imp_layer.visible:
		fails.append("冲动应对后弹层未关闭")
	else:
		print("PASS  冲动应对后弹层关闭")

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

	# ---- 6) 背包：显式备货，逐份摆放，按锚点取回第二件 ----
	_verify_bag_stock(fails)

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
	# 9b 桥：塞 lastEnding 后 epilogue_beats 末拍「现世回响」已拼上；
	# 拍数 5=4 拍+回响 / 6=4 拍+methodBeat+回响（B37 E1 契约：meta.lastMethod 非空时插第 4 位——
	# V14 T9 luck 移动 rng 流后测试流程会走到带方法数据的结局路径，两态均合法；main_ui beats_ok >= 6 同口径）
	G.meta.lastEnding = {"id": "perfect", "epilogue": G.F.D.endings.endings.perfect.epilogue}
	var beats: Array = G.epilogue_beats()
	if beats.size() != 5 and beats.size() != 6:
		fails.append("epilogue beats = %d，应为 5 或 6（4 拍+回响[+methodBeat]）" % beats.size())
	else:
		print("PASS  epilogue beats %d 拍（含现世回响%s）" % [beats.size(), "+方法回扣" if beats.size() == 6 else ""])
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
	# V15 P1b① 双态几何断言：根级独立区；此处=空置态 12%（1248×86 @ (16,578)，底边 664 恒不压旁白条 670）
	if band.get_parent() != main or str(band.name) != "TheaterBox":
		fails.append("演出带应为根级 TheaterBox 独立区（V14 Z4），实际父: %s" % str(band.get_parent().name))
	elif band.position != Vector2(16, 578) or band.size != Vector2(1248, 86):
		fails.append("TheaterBox 空置态应为 (16,578,1248,86)（P1b① 12% 高），实际 %s %s" % [str(band.position), str(band.size)])
	else:
		print("PASS  TheaterBox 空置态几何：根级 1248×86 @ (16,578)（P1b① 12%，底边 664 不压旁白条 670）")
	print("INFO  TheaterBox 几何：global_y=%s 高=%s 底边=%s" % [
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
	# V15 P1b①：演出激活态几何——带高恢复全高 204@(16,460)（扩高 tween 0.18s 早已落定；
	# 须在本 0.75s 拍内断言——再晚飘字自清计数与几何都会失准）
	if band.position != Vector2(16, 460) or band.size != Vector2(1248, 204):
		fails.append("TheaterBox 演出激活态应为 (16,460,1248,204)，实际 %s %s" % [str(band.position), str(band.size)])
	else:
		print("PASS  TheaterBox 演出激活态几何：1248×204 @ (16,460)（P1b① 空置 12%→激活全高）")
	var actor_n := 0
	var fx_n := 0
	var banner_n := 0
	for c in body.get_children():
		if c is VBoxContainer:
			actor_n += 1
		elif c is PanelContainer:   # V14 金飘带横幅（金底 PanelContainer + 内 Label）
			banner_n += 1
		elif c is Label:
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
		print("PASS  playStage 横幅：周事件金飘带置顶展示（V14）")
	# 等 3.4s+：飘字 1.1s/感叹号 1.4s/横幅 2.8s 自清，小人持留台上（对齐 web actor 不删）
	await create_timer(3.4).timeout
	var actor_n2 := 0
	var fx_n2 := 0
	for c in body.get_children():
		if c is VBoxContainer:
			actor_n2 += 1
		elif c is Label:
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

	# ---- 11) Game 学段交接：选校、选科与一模续档 ----
	_verify_stage_carry(fails)

	_finish(fails, "T4+T5+R3 UI 全流程")


func _finish(fails: Array[String], suite: String) -> void:
	if fails.is_empty():
		print("%s验收：全部通过" % suite)
		quit(0)
	else:
		for x in fails:
			printerr("FAIL  %s" % x)
		print("%s验收：失败 %d 项" % [suite, fails.size()])
		quit(1)


func _verify_bag_stock(fails: Array[String]) -> void:
	var failures_before := fails.size()
	var original_bag: Dictionary = G.state.bag
	var original_stash: Array = G.state.bagStash
	G.state.bag = {"level": 0.0, "placed": []}
	G.state.bagStash = []
	if G.bag_place("printer", 0, 0, 0).get("ok") or not G.state.bag.placed.is_empty():
		fails.append("背包：未持有时不得凭 ID 摆放")
	# printer 1×2：在 2×2 网格左右并排，显式为 fixture 备货两件。
	G.state.bagStash = ["printer", "printer"]
	if not G.bag_place("printer", 0, 0, 0).get("ok") or G.state.bagStash != ["printer"] or G.state.bag.placed.size() != 1:
		fails.append("背包：第一次摆放应只扣一份")
	if G.bag_place("printer", 0, 0, 0).get("ok") or G.state.bagStash != ["printer"]:
		fails.append("背包：重叠摆放失败不应扣库存")
	if not G.bag_place("printer", 1, 0, 0).get("ok") or not G.state.bagStash.is_empty() or G.state.bag.placed.size() != 2:
		fails.append("背包：第二份应能独立摆放")
	if G.bag_remove_at(1, 1).get("ok") or G.state.bag.placed.size() != 2:
		fails.append("背包：非锚点的占用格不应取回装备")
	var removed: Dictionary = G.bag_remove_at(1, 0)
	if not removed.get("ok") or removed.item.x != 1 or G.state.bag.placed.size() != 1 or G.state.bag.placed[0].x != 0 or G.state.bagStash != ["printer"]:
		fails.append("背包：按锚点只应取回第二件，并返还一份库存")
	var saved = G.SV.load_run()
	if saved == null or saved.bag.placed.size() != 1 or saved.bag.placed[0].x != 0 or saved.bagStash != ["printer"]:
		fails.append("背包：按锚点取回结果未落盘")
	if not G.bag_remove("printer").get("ok") or not G.state.bag.placed.is_empty() or G.state.bagStash != ["printer", "printer"]:
		fails.append("背包：旧按 ID 取回接口未返还装备")
	G.state.bag = original_bag
	G.state.bagStash = original_stash
	G.SV.save_run(G.state)
	if fails.size() == failures_before:
		print("PASS  背包库存校验、逐份扣减、按锚点取回第二件、旧接口与落盘")


func _verify_stage_carry(fails: Array[String]) -> void:
	G.meta = G.F.default_meta()
	G.meta.stageId = "junior_y3" # V12：中考链路在 junior_y3（junior_y23 拆章）
	G.meta.storySeen = true
	G.start_next_run(1234)
	G.state.exp.math = G.F.LEVEL_EXP[2]
	G.state.phase = "result"
	G.state.stageAfter = "school"
	G.state.result = {"total": 600.0, "full": 600.0, "tier": {"id": "fixture", "name": "测试", "rank": 1.0}}
	if not G.choose_school("s_zhongdian") or G.finalize_stage() != "school":
		fails.append("学段交接：选重点高中或结算失败")
		return
	G.meta = G.SV.load_meta()
	var school: Dictionary = G.meta.get("currentSchool", {})
	G.start_next_run(1234)
	if G.state.stageId != "senior_y1" or G.state.schoolId != "s_zhongdian" or G.state.schoolName != school.get("name") or G.state.schoolBonus.is_empty() or G.state.schoolBonus != school.get("bonus"):
		fails.append("学段交接：高一未从存档收到 currentSchool 的 id/name/bonus")
	else:
		var week_event: Dictionary = G.state.weekEvent if G.state.weekEvent is Dictionary else {}
		var expected := 6 if week_event.get("id") in ["sick", "activity", "phone"] else 7
		if G.state.weekCourses.size() != expected:
			fails.append("学段交接：重点高中校风未参与高一首周盘面生成")
		else:
			print("PASS  选校经存档传入高一，校风在首周盘面生效")

	G.meta.stageId = "senior_y2"
	G.start_next_run(1234)
	var chosen := ["history", "politics", "geography"]
	if not G.set_track(["physics", "chemistry", "biology"]).get("ok"):
		fails.append("学段交接：高二初选失败")
		return
	G.state.sp = 20.0
	if not G.set_track(chosen).get("ok"):
		fails.append("学段交接：高二改选失败")
		return
	G.F.finish_stage(G.state)
	if G.finalize_stage() != "stage":
		fails.append("学段交接：高二结算失败")
		return
	G.meta = G.SV.load_meta()
	G.start_next_run(1234)
	var gaokao: Dictionary = G.F.stage_of(G.state).units.back()
	var subjects: Array = G.F.exam_subjects_of(G.state, gaokao)
	if G.state.stageId != "senior_y3" or G.meta.get("track") != chosen or G.state.track != chosen or subjects != ["chinese", "math", "english"] + chosen:
		fails.append("学段交接：高三及高考科目未继承最后一次选科")
	else:
		print("PASS  高二改选经存档传入高三和高考科目")
	_verify_yimo_resume(fails)


func _verify_yimo_resume(fails: Array[String]) -> void:
	# 触发真实一模周切换；确定性 RNG 避免同周随机弹卡覆盖一模。
	# V12 日循环：推进到学期末=round=maxRound 且 dayIndex=weekDays（天推进链走到 end_daily→sem2→yimo）
	G.rng = func(): return 0.99
	G.state.round = G.state.maxRound
	G.state.dayIndex = G.F.week_days_of(G.state)
	G.state.settled = true
	if not G.next_round() or not G.ui_flags.choice_pending is Dictionary or G.ui_flags.choice_pending.get("id") != "yimo":
		fails.append("一模续档：正常周切换未弹一模卡")
		return
	G.reset_ui_flags()
	if not G.continue_run() or G.ui_flags.choice_pending != G.F.yimo_card_event():
		fails.append("一模续档：未确认时重新读档未恢复完整卡片")
		return
	var thinking: float = G.state.thinking
	G.state.sp = 30.0
	if not G.choose_option("yimo_review").get("ok") or not is_equal_approx(G.state.thinking, thinking + 3.0) or G.state.sp != 15.0:
		fails.append("一模续档：复盘未应用原有效果")
	elif not G.continue_run() or G.ui_flags.choice_pending != null or not is_equal_approx(G.state.thinking, thinking + 3.0) or G.state.sp != 15.0:
		fails.append("一模续档：已选卡重弹或效果未保存")
	else:
		print("PASS  一模未选读档补弹，复盘效果保存且不重弹")
