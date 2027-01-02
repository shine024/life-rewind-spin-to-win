extends SceneTree
## V15 §3.2 试玩反馈批探针(2027-01-02;登记保留,沿 _v15_walk 惯例)
## 覆盖:①learn_card 高度修复+源行为名 ②dayPlayback 步数→步进自适应 ③买即用/库存消耗品可见性
##       ④购买→右栏/背包高亮 ⑤考试日历 tooltip
## 跑法: headless 断言 / 真窗口出帧(v15fb_*.png)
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

func _initialize() -> void:
	call_deferred("_run")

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
	G.start_new_life(4242)
	await _frames(10)
	G.story_skip()
	await _frames(40)

	# ---- A: 天结步进自适应(反馈③)——结算第一天并读步长 ----
	print("SEC A begin")
	G.settle_current_round()
	while main.settle_playback.playing:
		await process_frame
	var dpb: Array = G.state.lastSummary.get("dayPlayback", [])
	var n_steps := 0
	for st in dpb:
		if str((st as Dictionary).get("kind")) != "banner":
			n_steps += 1
	var sl: float = main.settle_playback._step_len
	var expect: float = clampf(2.6 / float(maxi(n_steps, 1)), 0.42, 0.60)
	_check(absf(sl - expect) < 0.001, "步进自适应: %d 步 → %.2fs/步(公式 clamp(2.6/n,0.42,0.60))" % [n_steps, sl])
	_check(sl >= 0.42 and sl <= 0.60, "步长 %.2f ∈ [0.42, 0.60](短链放缓上限 0.60,长链保底 0.42)" % sl)
	G.open_day_plan()
	await _frames(4)
	var pend: Dictionary = G.ui_flags.get("choice_pending") if G.ui_flags.get("choice_pending") is Dictionary else {}
	if not pend.is_empty():
		G.choose_option(str((pend.get("options", [{}]) as Array)[0].get("id")))
	await _frames(4)
	G.next_round()
	await _frames(8)

	print("SEC B begin")
	# ---- B: learn_card 高度修复(反馈①)+源行为名(反馈②) ----
	# 注入前先关 choice/impulse 分量(否则按 P0 互斥挂起,120 帧轮询超时=夹具误报)
	var ic0 = G.state.get("impulseChoice")
	if ic0 is Dictionary and not (ic0 as Dictionary).is_empty() and (ic0 as Dictionary).get("chosen") == null:
		G.state.impulseChoice = {"evId": (ic0 as Dictionary).get("evId", ""), "chosen": "closedByProbe"}
	G.ui_flags.choice_pending = {}
	G.state_changed.emit()
	await _frames(4)
	main._learn_queue.clear()
	main._show_learn_card({"kind": "method", "id": "mindmap", "epiphany": true})
	var found := false
	for i in range(120):
		found = false
		for c in main.get_children():
			if str(c.name).begins_with("LearnCard") and (c as Control).visible:
				found = true
		if found:
			break
		await process_frame
	_check(found, "learn_card 注入后弹出")
	for c in main.get_children():
		if str(c.name).begins_with("LearnCard") and (c as Control).visible:
			var sz: Vector2 = c.size
			_check(sz.y < 400.0, "learn_card 高度 %.0f < 400(修复前 1658;=内容 min)" % sz.y)
			_check(sz.y > 80.0, "learn_card 高度 %.0f > 80(非零内容)" % sz.y)
			var vb: Control = c.get_child(0)
			var body: Label = vb.get_child(1)
			_check(str(body.text).contains("获得来源：顿悟进度攒满"), "method 顿悟卡含实例来源行: %s" % [str(body.text).substr(str(body.text).find("获得来源"), 40)])
			_shot("v15fb_learn_fixed.png")
			break
	# 第二张:自然淡出后自弹(手动 queue_free 会挂起卡自身 tween 回调=夹具缺陷,不仿真实链);
	# 首卡生命周期 0.15+2.2+0.4=2.75s(缩放时间),轮询窗须覆盖其全程+二卡淡入
	var ic9 = G.state.get("impulseChoice")
	if ic9 is Dictionary and not (ic9 as Dictionary).is_empty() and (ic9 as Dictionary).get("chosen") == null:
		G.state.impulseChoice = {"evId": (ic9 as Dictionary).get("evId", ""), "chosen": "closedByProbe"}
		G.state_changed.emit()
	await _frames(2)
	main._show_learn_card({"kind": "habit", "id": "listen"})
	var foot_found := ""
	var t0 := Time.get_ticks_msec()
	while foot_found == "" and Time.get_ticks_msec() - t0 < 15000:
		await process_frame
		for c in main.get_children():
			if str(c.name).begins_with("LearnCard") and (c as Control).visible:
				var vb2: Control = c.get_child(0)
				var foot: Label = vb2.get_child(2)
				if str(foot.text).contains("认真听讲"):
					foot_found = str(foot.text)
	_check(foot_found != "", "habit 卡 foot 含源行为名: %s" % foot_found)

	print("SEC C begin")
	# ---- C: 购买→可见性(反馈⑤) ----
	G.state.sp = 400.0
	G.state.review = 60.0
	G.state.settled = false
	main._open_shop()   # 真实 UI 开层链(shop_toggle 只开 state.shop,ShopLayer.visible 由 _open_shop 置)
	await _frames(3)
	# C1 装备:购买后右栏物品档出现 ⬜ chip + 待放置区
	var equip_id := ""
	for k in G.F.BAG_EQUIPS:
		var ek: Dictionary = G.F.BAG_EQUIPS[k]
		if not (ek.get("fx") is Dictionary and ek.fx.get("expand")):
			equip_id = str(k)
			break
	if equip_id == "":
		equip_id = "clock"
	var r1: Dictionary = G.buy_item(equip_id)
	_check(bool(r1.get("ok")), "购买装备 %s 成功(%s)" % [equip_id, str(r1.get("error", ""))])
	await _frames(4)
	var right: Control = main.get_node("Supervision")
	var itemrow: HBoxContainer = right.get_meta("itemrow")
	var equip_nm: String = str(G.F.BAG_EQUIPS.get(equip_id, {}).get("name", equip_id))
	var seen_chip := false
	for c in itemrow.get_children():
		if c is Button and str((c as Button).text).contains(equip_nm):
			seen_chip = true
	_check(seen_chip, "右栏物品档出现新装备 chip「%s」" % equip_nm)
	# C2 库存消耗品:买订正贴(无负向)→右栏按钮常驻可见+置灰;背包消耗品区 chip
	var r2: Dictionary = G.buy_item("sticker")
	_check(bool(r2.get("ok")), "购买订正贴成功")
	await _frames(4)
	var consume_hb: HBoxContainer = right.get_meta("consume_hb")
	G.state.habitPool = []   # 置灰路径定性:池内无负向
	G.state_changed.emit()
	await _frames(3)
	var seen_st := false
	var st_disabled := false
	var st_txt := ""
	for c in consume_hb.get_children():
		if c is Button and str((c as Button).text).contains("订正贴"):
			seen_st = true
			st_disabled = (c as Button).disabled
			st_txt = str((c as Button).text)
	_check(seen_st, "右栏消耗品条常驻可见「订正贴」(修复前无负向时全局不可见): %s" % st_txt)
	_check(st_disabled, "无负向时订正贴置灰(有券即显示、条件不满足时说明原因)")
	# C3 背包:装备在待放置区+消耗品区 chip
	main._new_purchase_beat(equip_id)   # 模拟商城行回调的标记调用(真实链=购买钮 pressed→_new_purchase_beat)
	main._new_purchase_beat("sticker")
	G.ui_flags.bag_open = true
	main.get_node("BagLayer").visible = true
	main._bag_refresh(main.get_node("BagLayer"))
	# 高亮在 _bag_refresh 同步置位——同拍即查(等帧后 tween 已回落,真实窗口 60fps 下必然竞态)
	var bag: Control = main.get_node("BagLayer")
	var stash_hb: HFlowContainer = bag.get_meta("stash")
	var st_seen := false
	for c in stash_hb.get_children():
		if str(c.text).contains(equip_nm):
			st_seen = true
			_check((c as Control).modulate != Color.WHITE, "新购物高亮中(modulate 过曝非白)")
	_check(st_seen, "背包待放置区含新装备「%s」" % equip_nm)
	var cons_flow: HFlowContainer = bag.get_meta("cons_flow")
	var cons_seen := false
	for c in cons_flow.get_children():
		if str(c.text).contains("订正贴"):
			cons_seen = true
			_check((c as Control).modulate != Color.WHITE, "新购物消耗品高亮中")
	_check(cons_seen, "背包消耗品区含「订正贴 ×1」chip")
	await _frames(2)   # 模态刚置 visible 时渲染在下一帧上屏——隔 2 帧拍摄(高亮断言已同帧完成)
	_shot("v15fb_bag_newbuy.png")
	# C4 真实关店链(hide→shop_toggle(false)→state_changed→_refresh 尾清标记)
	print("SEC C4 begin")
	main._close_shop()
	await _frames(2)
	_check(main._new_purchase_ids.is_empty(), "商城关闭后首拍清高亮标记")
	# C5 买即用效果文本进状态行(引擎 🛒 行纯读)
	G.shop_toggle(true)
	await _frames(2)
	var r3: Dictionary = G.buy_item("coffee")
	_check(bool(r3.get("ok")), "购买买即用型 coffee 成功")
	await _frames(2)
	var msg_seen := ""
	var notes: Array = G.state.get("roundNotes") if G.state.get("roundNotes") is Array else []
	for ni in range(notes.size() - 1, -1, -1):
		var nt: String = str((notes[ni] as Dictionary).get("text", "")) if notes[ni] is Dictionary else ""
		if nt.begins_with("🛒 使用「"):
			msg_seen = nt
			break
	_check(msg_seen != "", "买即用型效果文本可读(%s——商城回调展示用)" % msg_seen)

	print("SEC D begin")
	# ---- D: 考试日历 tooltip(反馈⑥) ----
	var stage_lbl: Label = main.get_node("TopBar").get_meta("stage_lbl")
	_check(str(stage_lbl.tooltip_text).contains("学期日历") and str(stage_lbl.tooltip_text).contains("月考=第 3 周周五"), "顶栏日历格 tooltip 含考试日历规则")

	print("V15FB: %d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)
