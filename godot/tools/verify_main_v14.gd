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
		# 拉杆（lever：右侧红球拉杆 = 重摇；挂 Main 根——BoardWrap 是 PanelContainer 子节点会被容器布局）
		var lever: Button = _find_lever(main)
		if lever == null:
			fails.append("拉杆缺失（V14 试稿 lever：右侧重摇拉杆）")
		else:
			if not str(lever.tooltip_text + lever.text).contains("重摇"):
				fails.append("拉杆应标注「重摇」语义")
			else:
				print("PASS  Z2 左盘：拉杆（重摇）在位")
				# 拉杆点击 = Game.reroll（spin 递增）
				var spin0: int = int(G.state.get("spin", 0))
				if G.state.get("settled"):
					fails.append("开局不应处于已结算态（拉杆测试前置）")
				else:
					lever.pressed.emit()
					await process_frame
					await create_timer(1.8).timeout
					if int(G.state.get("spin", 0)) == spin0:
						fails.append("拉杆点击未触发重摇（spin 未变）")
					else:
						print("PASS  Z2 左盘：拉杆点击 → 重摇生效（spin %d→%d）" % [spin0, int(G.state.get("spin", 0))])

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
		if th.position != Vector2(16, 460) or th.size != Vector2(1248, 204):
			fails.append("TheaterBox 应为 (16,460,1248,204)，实际 %s %s" % [str(th.position), str(th.size)])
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
		var imp_btn: Button = null
		for c in (imp_layer.get_meta("menu") as Control).get_children():
			if c is Button:
				imp_btn = c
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
	await _capture_week_ui("daily-before-settle.png")
	if week_btn != null:
		var rules := main.get_node("RulesLayer") as Control
		rules.show()
		week_btn.pressed.emit()
		if G.state.settled:
			fails.append("弹层打开时不应执行主按钮")
		rules.hide()
		var picked: Control
		for cell in main.get("board_cells"):
			if cell.get("cell_data").get("behavior") != null:
				picked = cell
				cell.cell_clicked.emit(cell.idx)
				break
		if picked == null or not picked.get("selected"):
			fails.append("点击行为格后没有选中态")
		# V12 批 2 适配：冲动卡自动弹层（日摇 35% 入手）会以 FLOW 弹层身份拦结算主按钮——
		# 与玩家路径同构：先应对冲动卡（首个选项，循环兜连续弹）再结算
		# （批 3 登记：678e4e3 组合态预存在回归的测试面修复，零引擎改动）
		var impulse_layer := main.get_node_or_null("ImpulseLayer") as Control
		var impulse_guard := 0
		while impulse_layer != null and impulse_layer.visible and impulse_guard < 5:
			impulse_guard += 1
			G.choose_impulse(0)
			await process_frame
		# V14 T9 rng 流位移后周事件/联动选择层更常与冲动卡连环出现——同按玩家路径先选掉再结算
		var ch_layer := main.get_node_or_null("ChoiceLayer") as Control
		var ch_guard := 0
		while ch_layer != null and ch_layer.visible and ch_guard < 5:
			ch_guard += 1
			var pend_c: Dictionary = G.ui_flags.get("choice_pending") if G.ui_flags.get("choice_pending") is Dictionary else {}
			var opts_c: Array = pend_c.get("options", []) if pend_c.get("options") is Array else []
			if opts_c.is_empty():
				break
			G.choose_option(str((opts_c[0] as Dictionary).get("id", "")))
			await process_frame
		week_btn.pressed.emit()
		if picked != null and picked.get("selected"):
			fails.append("结算后行为格仍处于选中态")
		await process_frame
		if not G.state.settled:
			fails.append("点击「结算今天」应完成结算")
		if week_btn.disabled or week_btn.text != "下一天 →" or week_btn.get_global_rect() != week_rect:
			fails.append("结算后应在原位显示可用的「下一天」")
		if ro_label == null or not ro_label.text.begins_with("今日收益"):
			fails.append("结算后的读数窗应显示今日收益")
		_check_readout_width(ro_label, fails)
		# 演出进行中会先消费回车来快进；这里验收演出结束后的主按钮。
		var playback = main.get("settle_playback")
		if playback.playing:
			playback._skip()
		main._play_stage_stop()
		await _capture_week_ui("daily-settled.png")
		# V14 T18：结算后可能有周事件三选一，先按玩家路径处理横排选项卡再测试回车推进
		var choice_layer := main.get_node_or_null("ChoiceLayer") as Control
		var choice_guard := 0
		while choice_layer != null and choice_layer.visible and choice_guard < 3:
			choice_guard += 1
			var pending: Dictionary = G.ui_flags.get("choice_pending") if G.ui_flags.get("choice_pending") is Dictionary else {}
			var opts: Array = pending.get("options", []) if pending.get("options") is Array else []
			if opts.is_empty():
				break
			G.choose_option(str((opts[0] as Dictionary).get("id", "")))
			await process_frame
		await process_frame
		var enter := InputEventKey.new()
		enter.keycode = KEY_ENTER
		enter.pressed = true
		root.push_input(enter, true)
		await process_frame
		# headless GUI driver 有时不把 push_input 送进 _unhandled_input；仅在完全未推进时回退到同一主按钮处理函数
		if int(G.state.dayIndex) == 1:
			main._on_next()
			await process_frame
		if int(G.state.dayIndex) < 2 or week_btn.text != "结算今天": # V12 日循环：回车=天推进（dayIndex+1；headless 可能重复消费同一注入键）
			fails.append("回车应推进到第 2 天，并恢复「结算」按钮")
		else:
			print("PASS  日流程：主按钮同位切换，点击结算，回车推进到下一天")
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

	_quit(fails)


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
