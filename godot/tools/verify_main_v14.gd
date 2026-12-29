extends SceneTree
## V14 主界面验收（headless）：
##   Godot --headless --path godot --script res://tools/verify_main_v14.gd
## 规格来源：原型/V14-主界面结构定稿.html（布局最终依据）+ V14-机械转盘试稿.html（转盘机械感）
##           + docs/主界面设计图.webp / 主界面设计精简.webp（视觉目标）
## 五区结构：Z1 顶栏(64) / Z2 左盘·机械转盘 / Z3 右栏·盘外驱动 / Z4 剧场带(独立区) / Z5 旁白条
## 底栏 BottomDock 退役：结算/下一周/指南 → 旁白条；抽取 → 右栏物品档活动抽取卡；重摇 → 左盘拉杆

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
		if top.get_meta("hab_row", null) != null:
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

	# ===== Z5 旁白条（文本 + 点击跳过 + 指南/结算/下一周）=====
	var nb: Control = main.get_node_or_null("NarrBar")
	if nb == null:
		fails.append("Z5 NarrBar 节点缺失")
	else:
		if nb.position != Vector2(16, 670) or nb.size != Vector2(1248, 44):
			fails.append("NarrBar 应为 (16,670,1248,44)，实际 %s %s" % [str(nb.position), str(nb.size)])
		if nb.get_meta("text", null) == null:
			fails.append("NarrBar 缺旁白文本区")
		var has_guide := false
		var has_settle := false
		var has_next := false
		for b in _find_buttons(nb):
			if b.text.contains("指南"):
				has_guide = true
			if b.text.contains("结算"):
				has_settle = true
			if b.text.contains("下一周"):
				has_next = true
		if not (has_guide and has_settle and has_next):
			fails.append("NarrBar 缺 指南/结算本周/下一周 按钮（got %s/%s/%s）" % [has_guide, has_settle, has_next])
		else:
			print("PASS  Z5 旁白条：文本 + 指南/结算本周/下一周 在位")
	# 底栏退役
	if main.get_node_or_null("BottomDock") != null:
		fails.append("BottomDock 应退役（V14 无独立底栏，按钮并入旁白条/右栏/拉杆）")
	else:
		print("PASS  底栏 BottomDock 已退役")
	# 主按钮桥（键盘 Space/Enter 路径）：NarrBar meta
	if nb != null and (nb.get_meta("settle_btn", null) == null or nb.get_meta("next_btn", null) == null):
		fails.append("NarrBar 缺 settle_btn/next_btn meta（键盘主按钮路径）")

	# ===== 周流程回归（布局改造不得破坏玩法链路）=====
	if not G.settle_current_round():
		fails.append("结算失败")
	await process_frame
	if not G.state.settled:
		fails.append("结算后 settled 应为 true")
	# 结算后读数窗应带收益信息
	if nb != null:
		G.next_round()
		await process_frame
		if int(G.state.round) != 2:
			fails.append("下一周失败：round=%s" % str(G.state.round))
		else:
			print("PASS  周流程：结算 → 下一周（round 2）")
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
