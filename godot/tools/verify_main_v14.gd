extends SceneTree
## V14 主界面验收（headless）：
##   Godot --headless --path godot --script res://tools/verify_main_v14.gd
## 规格来源：原型/V14-主界面结构定稿.html（布局最终依据）+ V14-机械转盘试稿.html（转盘机械感）
##           + docs/主界面设计图.webp / 主界面设计精简.webp（视觉目标）
## 五区结构：Z1 顶栏(64) / Z2 左盘·机械转盘 / Z3 右栏·盘外驱动 / Z4 剧场带(独立区) / Z5 旁白条
## 底栏 BottomDock 退役：结算/下一天/指南 → 旁白条；抽取 → 右栏物品档活动抽取卡；重摇 → 左盘拉杆

var G  # Game 单例（headless --script 模式无 autoload，运行时手动挂载）

func _initialize() -> void:
	var game_script := load("res://scripts/game.gd")
	var game = Node.new()
	game.set_script(game_script)
	game.name = "Game"
	root.add_child(game)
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
	await process_frame

	# 开局走真实启动流（有档续玩/无档开新世）→ 推过序章到日常周
	G.start_new_life(1234)
	var guard := 0
	while G.state.get("phase") == "story" and guard < 40:
		guard += 1
		G.story_advance()
		await process_frame
	if G.state.get("phase") != "daily":
		fails.append("序章走完应为 daily，实际 %s" % str(G.state.get("phase")))
		_quit(fails)
		return
	# V14 T3/T16：等开局盘面机械动画完成，避免验收点击落在 board_lock 期间
	await create_timer(1.8).timeout

	# ===== Z1 顶栏（64px 徽章胶囊条）=====
	var top: Control = main.get_node_or_null("TopBar")
	if top == null:
		fails.append("Z1 TopBar 节点缺失")
	else:
		if top.position != Vector2(0, 0) or top.size != Vector2(1280, 64):
			fails.append("TopBar 应为 (0,0,1280,64)，实际 %s %s" % [str(top.position), str(top.size)])
		var pill_n := 0
		for c in top.get_children():
			pill_n += _count_pills(c)
		if pill_n < 9:
			fails.append("顶栏胶囊应 ≥9（五维5+思考/逻辑/准备3+积分1），实际 %d" % pill_n)
		else:
			print("PASS  Z1 顶栏：64px 徽章胶囊条 ×%d" % pill_n)
		if top.has_meta("hab_row"):
			fails.append("顶栏不应再有习惯·方法方牌章区（V14 移右栏 chips）")
		var has_sys := false
		var has_bag := false
		for b in _find_buttons(top):
			if b.text.contains("系统"):
				has_sys = true
			if b.text.contains("背包"):
				has_bag = true
		if not (has_sys and has_bag):
			fails.append("顶栏缺 系统/背包 按钮")
		else:
			print("PASS  Z1 顶栏：系统/背包入口在位")

	# ===== Z2 左盘（机械转盘：木壳 + 读数窗 + 5 列 reel + 拉杆）=====
	var bw: Control = main.get_node_or_null("BoardWrap")
	if bw == null:
		fails.append("Z2 BoardWrap 节点缺失")
	else:
		if bw.position != Vector2(16, 70) or bw.size != Vector2(546, 378):
			fails.append("BoardWrap 应为 (16,70,546,378)，实际 %s %s" % [str(bw.position), str(bw.size)])
		var cells: Array = main.get("board_cells")
		if cells == null or (cells as Array).size() != 25:
			fails.append("board_cells 应 25 格，实际 %s" % str((cells as Array).size() if cells != null else -1))
		else:
			var order_ok := true
			for i in range(25):
				var c = cells[i]
				if str(c.get("idx")) != str(i):
					order_ok = false
				if not _is_descendant_of(c, bw):
					order_ok = false
			if not order_ok:
				fails.append("25 格应全部装进 BoardWrap 且 idx 行优先连续")
			else:
				print("PASS  Z2 左盘：25 格入列（机械转盘）")
		# 5 列 reel 结构（V14 试稿：竖列卷轴，每列独立容器）
		var reel_n := 0
		for c in bw.get_children():
			reel_n += _count_reels(c)
		if reel_n < 5:
			fails.append("机械转盘应有 5 列 reel 容器，实际 %d" % reel_n)
		else:
			print("PASS  Z2 左盘：5 列 reel 卷轴结构")
		# 读数窗（reel-readout：黑底金字，本局收益读数）
		var readout: Control = _find_by_meta(bw, "readout")
		if readout == null:
			fails.append("读数窗缺失（reel-readout：黑底金字收益读数）")
		else:
			var ro_node: Control = readout.get_meta("readout")
			print("PASS  Z2 左盘：读数窗在位（「%s」）" % (str(ro_node.text) if ro_node is Label else "meta"))
		# 拉杆：日常手动结算，考试态保留重摇。
		var lever: Button = _find_lever(main)
		if lever == null:
			fails.append("拉杆缺失（V14 试稿 lever）")
		else:
			if not str(lever.tooltip_text + lever.text).contains("重摇"):
				fails.append("拉杆应保留考试态「重摇」语义")
			await _dismiss_daily_choices(main)
			var ro_label: Label = bw.get_meta("readout", null)
			await _capture_week_ui("daily-before-settle.png")
			var run := _begin_manual_day(main, func(): lever.pressed.emit(), "拉杆", fails)
			if not run.is_empty():
				if not await _wait_for_playback(main, true):
					fails.append("自然播放应在盘面显示「今日知识」小结")
				var cards := _finish_manual_day(main, run, ro_label, fails)
				if not cards.is_empty():
					await _capture_week_ui("daily-next-choice.png")
					await _confirm_day_plan(cards[0], run, fails)

	# ===== Z3 右栏（盘外驱动单面板：方法/习惯槽 + 物品档 + 事件工单）=====
	var right: Control = main.get_node_or_null("Supervision")
	if right == null:
		fails.append("Z3 Supervision 节点缺失")
	else:
		if right.position != Vector2(570, 70) or right.size != Vector2(694, 378):
			fails.append("Supervision 应为 (570,70,694,378)，实际 %s %s" % [str(right.position), str(right.size)])
		# 方法/习惯 chips（V14 chiprow：方法金/蓝 + 习惯进度点 + 负面红）
		var chiprow: Control = right.get_meta("chiprow", null)
		if chiprow == null:
			fails.append("右栏缺 方法·习惯槽 chiprow（V14 盘外驱动首段）")
		else:
			var chip_n: int = (chiprow.get_meta("chip_n", 0) if chiprow.has_meta("chip_n") else 0)
			if chip_n < 1:
				fails.append("方法·习惯槽 chips 应 ≥1（开局错题本方法在册），实际 %d" % chip_n)
			else:
				print("PASS  Z3 右栏：方法/习惯 chips ×%d（含进度点）" % chip_n)
		# 物品档（V14 itemrow：活动抽取大卡 + 装备/物品卡）
		var draw_card: Button = right.get_meta("draw_card", null)
		if draw_card == null:
			fails.append("物品档缺「活动抽取」大卡（V14 itemrow 首卡 = 定向抽取入口）")
		else:
			if not str(draw_card.text).contains("抽取"):
				fails.append("物品档首卡应为活动抽取卡，实际「%s」" % str(draw_card.text))
			else:
				print("PASS  Z3 右栏：物品档活动抽取卡在位「%s」" % str(draw_card.text))
		# 周事件 / 督导工单 duo
		if right.get_meta("event_lbl", null) == null or right.get_meta("quest_lbl", null) == null:
			fails.append("右栏缺 周事件/督导工单 duo")
		else:
			print("PASS  Z3 右栏：周事件 + 督导工单 duo（接取/跳过）")
		# 行为池 + 消耗品条（功能保留：负向点选/使用券入口）
		if right.get_meta("pool_flow", null) == null or right.get_meta("consume_hb", null) == null:
			fails.append("右栏行为池/消耗品条缺失（V14 布局仍须承载既有功能）")
		else:
			print("PASS  Z3 右栏：行为池 + 消耗品条功能保留")

	# ===== Z4 剧场带（独立横幅区：宽幅教室 + 演出叠层）=====
	var th: Control = main.get_node_or_null("TheaterBox")
	if th == null:
		fails.append("Z4 TheaterBox 节点缺失")
	else:
		# V15 P1b①：双态几何——此处检查点在演出桥之前=空置态 12%（1248×86@(16,578)）；演出激活回 204@(16,460)
		if th.position != Vector2(16, 578) or th.size != Vector2(1248, 86):
			fails.append("TheaterBox 空置态应为 (16,578,1248,86)（P1b① 12% 高），实际 %s %s" % [str(th.position), str(th.size)])
		# 独立区：父 = Main 根（不再是 Supervision 流内常驻卡）
		if th.get_parent() != main:
			fails.append("TheaterBox 应为根级独立区（V14 Z4），实际父 %s" % str(th.get_parent().name))
		if th.get_meta("body", null) == null:
			fails.append("TheaterBox 缺 演出叠层 body meta")
		else:
			print("PASS  Z4 剧场带：独立区 1248×204，教室背景 + 演出叠层在位")
		# 演出桥仍走 stage_band（Game.play_stage → 剧场带）
		var band = main.get("stage_band")
		if band == null or not _is_descendant_of(band, th):
			fails.append("stage_band 应挂在 TheaterBox 内（play_stage 桥目标）")
		else:
			if not bool(band.get_meta("playing", false)) and band.get_meta("body", null) == null:
				fails.append("stage_band meta 缺失")
			else:
				print("PASS  Z4 剧场带：play_stage 桥接正常")

	# ===== Z5 旁白条（指南 + 单个阶段主按钮）=====
	var nb: Control = main.get_node_or_null("NarrBar")
	var week_btn: Button
	var week_rect := Rect2()
	if nb == null:
		fails.append("Z5 NarrBar 节点缺失")
	else:
		if nb.position != Vector2(16, 670) or nb.size != Vector2(1248, 44):
			fails.append("NarrBar 应为 (16,670,1248,44)，实际 %s %s" % [str(nb.position), str(nb.size)])
		if nb.get_meta("text", null) == null:
			fails.append("NarrBar 缺旁白文本区")
		var has_guide := false
		var action_n := 0
		week_btn = nb.get_meta("week_btn", null)
		for b in _find_buttons(nb):
			if b.text.contains("指南"):
				has_guide = true
			if b.text.contains("结算") or b.text.contains("下一天"):
				action_n += 1
		if not has_guide or action_n != 1 or week_btn == null or week_btn.disabled or week_btn.text != "结算今天":
			fails.append("未结算天应只有一个可用的回合按钮「结算今天」")
		else:
			week_rect = week_btn.get_global_rect()
			if not nb.get_global_rect().encloses(week_rect):
				fails.append("回合按钮超出旁白条")
	if main.get_node_or_null("BottomDock") != null:
		fails.append("BottomDock 应退役（V14 无独立底栏）")

	# V13 批 2 遗留适配：冲动盲盒（35% rng，D1 seed 1234 命中）弹出 ImpulseLayer ∈ FLOW_LAYERS →
	# _can_use_week_action 被弹层拦死、结算簇 5 FAIL——先按真实按钮路径应对冲动卡（选项 0）
	var imp_layer: Control = main.get_node_or_null("ImpulseLayer")
	if imp_layer != null and imp_layer.visible:
		# V15 P0 校准：冲动卡重建为「menu → content VBox → cards HBox → 卡 VBox → Button+desc」横排卡结构
		#（评审 1.5-a 崩坏修复）——按钮深度 +3，旧直查 menu 子级找不到；改递归找首个可点选项按钮
		var imp_btn: Button = null
		for b in (imp_layer.get_meta("menu") as Control).find_children("*", "Button", true, false):
			if not (b as Button).disabled:
				imp_btn = b
				break
		if imp_btn == null:
			fails.append("冲动卡弹层无选项按钮")
		else:
			imp_btn.pressed.emit()
			await process_frame
			if imp_layer.visible:
				fails.append("冲动卡应对后 ImpulseLayer 未关闭")
			else:
				print("PASS  冲动卡应对：ImpulseLayer 弹出 → 选项 0 处置（真实按钮路径）")
	# 验证主按钮路径，而不是直接调用引擎。
	var ro_label: Label = bw.get_meta("readout", null) if bw != null else null
	_check_readout_width(ro_label, fails)
	if week_btn != null:
		var rules := main.get_node("RulesLayer") as Control
		rules.show()
		week_btn.pressed.emit()
		if G.state.settled:
			fails.append("弹层打开时不应执行主按钮")
		rules.hide()
		await _dismiss_daily_choices(main)
		var picked: Control
		for cell in main.get("board_cells"):
			if cell.get("cell_data").get("behavior") != null:
				picked = cell
				cell.cell_clicked.emit(cell.idx)
				break
		if picked == null or not picked.get("selected"):
			fails.append("点击行为格后没有选中态")
		var run := _begin_manual_day(main, func(): week_btn.pressed.emit(), "结算今天按钮", fails)
		if picked != null and picked.get("selected"):
			fails.append("结算后行为格仍处于选中态")
		if not run.is_empty():
			if week_btn.get_global_rect() != week_rect:
				fails.append("结算后回合按钮不应移动")
			if not _press_key(KEY_ENTER):
				fails.append("跳过演出的回车事件应被消费")
			await process_frame
			var cards := _finish_manual_day(main, run, ro_label, fails)
			if not cards.is_empty():
				await _capture_week_ui("daily-settled.png")
				await _confirm_day_plan(cards[0], run, fails)
				if week_btn.text != "结算今天":
					fails.append("选卡推进后应恢复「结算今天」按钮")
	# 定向抽取桥（物品档卡点击路径 = _on_draw_pressed；池满 needReplace 为合法态——卡 UI 层提示替换）
	var r: Dictionary = G.draw_behavior()
	if r.get("ok"):
		print("PASS  定向抽取桥（物品档活动抽取卡后端）")
	elif r.get("needReplace"):
		print("PASS  定向抽取桥（池满 → needReplace 合法态）")
	else:
		fails.append("draw_behavior 失败: %s" % str(r.get("error")))

	# ===== play_stage 桥（剧场带演出件）=====
	var th2: Control = main.get_node_or_null("TheaterBox")
	if th2 != null:
		var band2 = main.get("stage_band")
		var body: Control = band2.get_meta("body")
		G.play_stage([
			{"type": "course", "subject": "math", "value": 2.5, "cellIdx": 7.0, "text": "🔢 数学课×2：+2.5", "tone": "gain"},
			{"type": "event", "text": "🎲 周事件测试：剧场带横幅", "tone": "event"},
			{"type": "info", "text": "info 不该出现"},
		])
		await create_timer(0.6).timeout
		var actor_n := 0
		var banner_n := 0
		for c in body.get_children():
			if c is VBoxContainer:
				actor_n += 1
			elif c is PanelContainer:   # V14 金飘带横幅（PanelContainer 金底 + 内 Label）
				var bl: Label = (c as PanelContainer).get_child(0) as Label if (c as PanelContainer).get_child_count() > 0 else null
				if bl != null and str(bl.text).begins_with("🎲"):
					banner_n += 1
		if actor_n != 2:
			fails.append("剧场带应 2 个演出件（info 过滤），实际 %d" % actor_n)
		elif banner_n != 1:
			fails.append("剧场带事件横幅应 1 条，实际 %d" % banner_n)
		else:
			print("PASS  剧场带演出：2 小人 + 事件横幅（info 过滤）")
		main._play_stage_stop()

	if week_btn != null:
		await _verify_manual_input_and_resume(main, week_btn, ro_label, fails)
	_quit(fails)


func _dismiss_daily_choices(main: Node) -> void:
	for attempt in range(5):
		if main.get_node("ChoiceLayer").visible:
			var pending = G.ui_flags.get("choice_pending")
			if not pending is Dictionary or pending.get("id") == "dayPlan" or pending.get("options", []).is_empty():
				break
			G.choose_option(str(pending.options[0].id))
		elif main.get_node("ImpulseLayer").visible:
			G.choose_impulse(0)
		else:
			break
		await process_frame


func _begin_manual_day(main: Node, trigger: Callable, source: String, fails: Array[String]) -> Dictionary:
	var layer := main.get_node("ChoiceLayer") as Control
	var playback = main.get("settle_playback")
	if G.state.get("phase") != "daily" or G.state.get("settled") or playback == null or playback.playing or layer.visible:
		fails.append("%s：须从未结算且无弹卡的日常盘开始" % source)
		return {}
	var observed := {"shows": 0}
	var run := {"source": source, "round": int(G.state.round), "day": int(G.state.dayIndex),
		"spin": int(G.state.spin), "settles": int(G.state.counters.get("daySettles", 0)),
		"exp_before": G.state.exp.duplicate(), "observed": observed}
	var watch := func():
		if layer.visible:
			observed.shows += 1
			if playback.playing:
				fails.append("%s：演出播放时不可弹安排卡" % source)
	run.watch = watch
	layer.visibility_changed.connect(watch)
	trigger.call()
	var active := _pending_day_plan()
	if not _is_same_settled_day(run) or active.get("options", []).size() != 4:
		fails.append("%s 应立即只结算一次、抽三张安排卡+一张中性卡，并停留在原日原盘" % source)
		layer.visibility_changed.disconnect(watch)
		return {}
	run.options = JSON.parse_string(JSON.stringify(active.options))
	var saved = G.SV.load_run()
	var saved_plan: Variant = saved.get("pendingChoiceOptions") if saved is Dictionary else null
	if not saved_plan is Dictionary or saved_plan.get("id") != "dayPlan" or saved_plan.get("options") != run.options:
		fails.append("%s：演出期间存档应已有相同卡组，下次继续不用重抽" % source)
	if not playback.playing or layer.visible:
		fails.append("%s 应开始盘面结算演出，播放期间隐藏安排卡" % source)
	return run


func _wait_for_playback(main: Node, capture: bool = false) -> bool:
	var playback = main.get("settle_playback")
	var deadline := create_timer(12.0)
	var saw_summary := false
	var saw_link := false
	while playback.playing and deadline.time_left > 0.0:
		if capture and not saw_link:
			for arc in playback.get("_arcs"):
				if float(arc.get("progress", 0.0)) >= 1.0:
					saw_link = true
					await _capture_week_ui("daily-settling.png")
					break
		if not saw_summary and _visible_label_text(playback).contains("今日知识"):
			saw_summary = true
			if capture:
				await create_timer(0.33).timeout
				await _capture_week_ui("daily-knowledge.png")
		await process_frame
	await process_frame # 让选项卡完成容器布局。
	return saw_summary


func _finish_manual_day(main: Node, run: Dictionary, readout: Label, fails: Array[String]) -> Array:
	var layer := main.get_node("ChoiceLayer") as Control
	layer.visibility_changed.disconnect(run.watch)
	if main.get("settle_playback").playing or not layer.visible or int(run.observed.shows) != 1:
		fails.append("%s：演出结束后应恰好弹出一次安排卡" % run.source)
		return []
	if not _is_same_settled_day(run) or JSON.parse_string(JSON.stringify(_pending_day_plan().get("options"))) != run.options:
		fails.append("%s：弹卡前不得推进、重复结算或重抽" % run.source)
		return []
	_check_subject_summary(layer, readout, run.exp_before, fails)
	var menu: Control = layer.get_meta("menu", null)
	var row := _find_option_row(menu)
	var cards := _find_buttons(row) if row != null else []
	if cards.size() != 4:
		fails.append("次日安排应横排显示抽取卡+中性卡共四张（实际 %d）" % cards.size())
		return []
	for i in range(cards.size()):
		var card: Button = cards[i]
		if not card.is_visible_in_tree() or card.disabled or card.text != str(run.options[i].label) or (i > 0 and cards[i - 1].global_position.x >= card.global_position.x):
			fails.append("次日安排应按存档顺序横排显示四张可点击的卡")
			return []
	return cards


func _check_subject_summary(layer: Control, readout: Label, exp_before: Dictionary, fails: Array[String]) -> void:
	if readout == null or not readout.text.begins_with("今日知识"):
		fails.append("结算后的读数窗（含零增量）须以「今日知识」开头")
	var summary: Variant = G.state.get("lastSummary")
	var gains: Variant = summary.get("knowledgeGains") if summary is Dictionary else null
	if not gains is Dictionary:
		fails.append("lastSummary.knowledgeGains 应为实得学科增量字典")
		return
	for subject in exp_before:
		var actual := snappedf(float(G.state.exp[subject]) - float(exp_before[subject]), 0.1)
		if not is_equal_approx(float(gains.get(subject, 0.0)), actual):
			fails.append("学科 %s 的摘要知识量应等于结算实际增量 %s" % [subject, actual])
	var choice_text := _visible_label_text(layer)
	if not choice_text.contains("今日知识"):
		fails.append("安排卡层应显示同一份「今日知识」摘要")
	for subject in gains:
		var name := str(G.F.SUBJECTS.get(subject, {}).get("name", subject))
		var amount := float(gains[subject])
		if readout == null or not _has_subject_amount(readout.tooltip_text, name, amount):
			fails.append("读数窗悬停全文缺实得知识：%s %s" % [name, amount])
		if not _has_subject_amount(choice_text, name, amount):
			fails.append("安排卡层摘要缺实得知识：%s %s" % [name, amount])
	_check_readout_width(readout, fails)


func _has_subject_amount(text: String, subject: String, amount: float) -> bool:
	var pattern := RegEx.new()
	pattern.compile(subject + "(?:知识)?[\\s:：]*[+＋]?\\s*(-?\\d+(?:\\.\\d+)?)")
	var hit := pattern.search(text)
	return hit != null and is_equal_approx(float(hit.get_string(1)), amount)


func _visible_label_text(node: Node) -> String:
	if node is CanvasItem and not node.is_visible_in_tree():
		return ""
	var text := ""
	if node is Label:
		text = node.text + "\n"
	elif node is RichTextLabel:
		text = node.get_parsed_text() + "\n"
	for child in node.get_children():
		text += _visible_label_text(child)
	return text


func _confirm_day_plan(card: Button, run: Dictionary, fails: Array[String]) -> void:
	var last_day := int(run.day) == int(G.F.week_days_of(G.state))
	var before := float(G.state.stats.stamina)
	var fx: Dictionary = run.options[0].fx
	card.pressed.emit()
	await create_timer(1.8).timeout
	var next_day := 1 if last_day else int(run.day) + 1
	var next_week := int(run.round) + (1 if last_day else 0)
	if int(G.state.dayIndex) != next_day or int(G.state.round) != next_week or int(G.state.spin) != int(run.spin) + 1 or G.state.settled or not _pending_day_plan().is_empty() or int(G.state.counters.daySettles) != int(run.settles) + 1:
		fails.append("%s：选卡后应只推进一天、生成一次新盘" % run.source)
	elif not last_day and fx.has("stamina") and not is_equal_approx(float(G.state.stats.stamina), minf(before + float(fx.stamina), 100.0)):
		fails.append("次日状态应该计入选卡的体力变动")
	else:
		print("PASS  %s：天结演出 → 同一组安排卡 → 选卡恰好推进一天" % run.source)


## V14 快赢批 QW1：中性卡「按昨天节奏」（day_keep）——fx 恒空、零落地；推进口径与抽取卡一致。
## stats/思考/幸福/羁绊不变断言只在非周末日做（周结有压力均值回归等自然变动，与中性卡无关）。
func _confirm_day_keep(card: Button, run: Dictionary, fails: Array[String]) -> void:
	var keep: Dictionary = {}
	for o in run.options:
		if str(o.get("id")) == "day_keep":
			keep = o
	if keep.is_empty() or str(card.text) != str(keep.get("label", "")):
		fails.append("第 4 张中性卡应为 day_keep「%s」，实际「%s」" % [str(keep.get("label", "")), str(card.text)])
		return
	if not (keep.get("fx") is Dictionary) or not (keep.fx as Dictionary).is_empty():
		fails.append("中性卡 day_keep 的 fx 应为空字典（零落地）")
		return
	var last_day := int(run.day) == int(G.F.week_days_of(G.state))
	var before_stats: Dictionary = G.state.stats.duplicate()
	var before_think := float(G.state.get("thinking", 0.0))
	var before_happy := float(G.state.get("happiness", 0.0))
	var before_bond := float(G.state.counters.get("classBond", 0.0))
	card.pressed.emit()
	await create_timer(1.8).timeout
	var next_day := 1 if last_day else int(run.day) + 1
	var next_week := int(run.round) + (1 if last_day else 0)
	if int(G.state.dayIndex) != next_day or int(G.state.round) != next_week or int(G.state.spin) != int(run.spin) + 1 or G.state.settled or not _pending_day_plan().is_empty() or int(G.state.counters.daySettles) != int(run.settles) + 1:
		fails.append("中性卡：选卡后应只推进一天、生成一次新盘")
		return
	if not last_day and (G.state.stats != before_stats or not is_equal_approx(float(G.state.get("thinking", 0.0)), before_think) or not is_equal_approx(float(G.state.get("happiness", 0.0)), before_happy) or not is_equal_approx(float(G.state.counters.get("classBond", 0.0)), before_bond)):
		fails.append("中性卡：fx 为空，五维/思考/幸福/羁绊不应变动")
		return
	print("PASS  中性卡「按昨天节奏」：零 fx 落地，选卡恰好推进一天")


func _pending_day_plan() -> Dictionary:
	var pending: Variant = G.state.get("pendingChoiceOptions")
	return pending if pending is Dictionary and pending.get("id") == "dayPlan" else {}


func _is_same_settled_day(run: Dictionary) -> bool:
	return G.state.get("settled") and int(G.state.round) == run.round and int(G.state.dayIndex) == run.day \
		and int(G.state.spin) == run.spin and int(G.state.counters.daySettles) == int(run.settles) + 1


func _press_key(key: Key) -> bool:
	root.gui_release_focus()
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event, true)
	var consumed := root.is_input_handled()
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	root.push_input(release, true)
	return consumed


func _verify_manual_input_and_resume(main: Node, week_btn: Button, readout: Label, fails: Array[String]) -> void:
	await _dismiss_daily_choices(main)
	var run := _begin_manual_day(main, func(): _press_key(KEY_ENTER), "回车结算 / 空格跳过", fails)
	if run.is_empty():
		return
	if not _press_key(KEY_SPACE):
		fails.append("跳过演出的空格事件应被消费")
	await process_frame
	var cards := _finish_manual_day(main, run, readout, fails)
	if cards.is_empty():
		return
	await _confirm_day_plan(cards[0], run, fails)

	await _dismiss_daily_choices(main)
	run = _begin_manual_day(main, func(): week_btn.pressed.emit(), "点击旧盘跳过", fails)
	if run.is_empty():
		return
	var cell: Control = main.get("board_cells")[0]
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = cell.get_global_rect().get_center()
	click.pressed = true
	root.push_input(click, true)
	var release := click.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release, true)
	await process_frame
	cards = _finish_manual_day(main, run, readout, fails)
	if cards.is_empty():
		return
	# V14 快赢批 QW1：第二轮改点第 4 张中性卡——抽取卡推进口径已由第一轮（回车链）覆盖
	await _confirm_day_keep(cards[3], run, fails)

	await _dismiss_daily_choices(main)
	# 空盘没有邻接、课时和行为收益：仍须播放短小结，并能在播放时直接读同一份档。
	G.state.board = G.F.make_board([])
	G.state_changed.emit()
	run = _begin_manual_day(main, func(): week_btn.pressed.emit(), "空盘结算时续档", fails)
	if run.is_empty():
		return
	if G.state.lastSummary.get("knowledgeGains") != {}:
		fails.append("空盘夹具应无学科知识增量")
	await create_timer(0.75).timeout
	var layer := main.get_node("ChoiceLayer") as Control
	var playback = main.get("settle_playback")
	if not playback.playing or layer.visible or not _visible_label_text(playback).contains("今日知识"):
		fails.append("无连线的空盘也应有短学科小结，不能立即弹卡")
	if not G.continue_run():
		fails.append("结算演出期间应可以继续已存档的同一天")
		layer.visibility_changed.disconnect(run.watch)
		return
	await process_frame
	if main.get("settle_playback").playing or not layer.visible:
		fails.append("续档应取消旧演出并直接恢复已存的安排卡")
	var menu: Control = layer.get_meta("menu")
	var row := menu.get_child(0) if menu.get_child_count() == 1 else null
	# 等旧演出的完成回调原本应触发的时间，确保不会重建或重复弹卡。
	await create_timer(1.25).timeout
	cards = _finish_manual_day(main, run, readout, fails)
	if not cards.is_empty():
		if not is_instance_valid(row) or menu.get_child(0) != row:
			fails.append("续档后旧演出的回调不得重建安排卡")
		else:
			print("PASS  播放时续档：旧演出取消，直接恢复同一组已存档的安排卡")


func _check_readout_width(label: Label, fails: Array[String]) -> void:
	if label == null:
		return
	var font := label.get_theme_font("font")
	var text_width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	if text_width <= label.size.x:
		return
	# B36/V11：加转改变 rng 流后课表可达 7 格（496px>458px）——读数窗已有 OVERRUN_TRIM_ELLIPSIS 省略截断，
	# 此时验收口径=「省略截断生效且悬停可见全文」，不再要求整行放得下（V10 全重摆 rng 流下的窄课表口径退役）。
	if label.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS and str(label.tooltip_text) == str(label.text):
		print("PASS  读数窗长文本：省略截断+悬停全文（%.0f > %.0f）" % [text_width, label.size.x])
	else:
		fails.append("日常读数窗裁切且无省略截断：%.0f > %.0f（%s）" % [text_width, label.size.x, label.text])


## 窗口模式传 -- --capture-week-ui，PNG 存在本次 user:// 下。
## 追加 --capture-logical-size 可按 1280×720 逻辑画布抓帧，不受桌面尺寸限制。
func _capture_week_ui(filename: String) -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or not "--capture-week-ui" in args:
		return
	if "--capture-logical-size" in args:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path("user://" + filename)
	if img.save_png(path) == OK:
		print("CAPTURE %s %s" % [img.get_size(), path])


func _quit(fails: Array[String]) -> void:
	if fails.is_empty():
		print("V14 主界面验收：全部通过 ✓")
		quit(0)
	else:
		for x in fails:
			printerr("FAIL  %s" % x)
		print("V14 验收：失败 %d 项" % fails.size())
		quit(1)


# ---- 工具 ----
## 胶囊 pill：PanelContainer + 描边样式。V14 v4 改2 起为纸面墨描边像素胶囊（圆角 4 + 2px 墨边），
## 识别条件同步为「圆角 ≥4 且描边 ≥2」（仍强约束胶囊有描边轮廓，旧深褐胶囊亦兼容）
func _count_pills(c: Node) -> int:
	var n := 0
	if c is PanelContainer:
		var sb := (c as PanelContainer).get_theme_stylebox("panel")
		if sb is StyleBoxFlat and (sb as StyleBoxFlat).corner_radius_top_left >= 4 and (sb as StyleBoxFlat).border_width_top >= 2:
			n += 1
	for ch in c.get_children():
		n += _count_pills(ch)
	return n


## reel 列容器：容器名带 Reel 前缀且子节点为竖排（V14 每列独立 reel）
func _count_reels(c: Node) -> int:
	var n := 0
	if str(c.name).begins_with("Reel"):
		n += 1
	for ch in c.get_children():
		n += _count_reels(ch)
	return n


func _find_buttons(c: Node) -> Array:
	var out: Array = []
	if c is Button:
		out.append(c)
	for ch in c.get_children():
		out.append_array(_find_buttons(ch))
	return out


## V14 快赢批：安排卡层 menu 包 1 个内容 VBox（状态参照行/横排卡/明日预览，含 4 张卡按钮）；
## 其余 choice（linkPick 等）仍是直挂 options HBox——递归找「按钮 ≥3 的横排」两种结构通吃
func _find_option_row(c: Node) -> HBoxContainer:
	if c == null:
		return null
	if c is HBoxContainer and _find_buttons(c).size() >= 3:
		return c
	for ch in c.get_children():
		var inner := _find_option_row(ch)
		if inner != null:
			return inner
	return null


func _find_by_meta(c: Node, meta_key: String) -> Control:
	if c.has_meta(meta_key):
		return c
	for ch in c.get_children():
		var r: Control = _find_by_meta(ch, meta_key)
		if r != null:
			return r
	return null


func _find_lever(c: Node) -> Button:
	if c is Button and str(c.name).contains("Lever"):
		return c
	for ch in c.get_children():
		var r: Button = _find_lever(ch)
		if r != null:
			return r
	return null


func _is_descendant_of(n: Node, ancestor: Node) -> bool:
	var cur: Node = n
	while cur != null:
		if cur == ancestor:
			return true
		cur = cur.get_parent()
	return false
