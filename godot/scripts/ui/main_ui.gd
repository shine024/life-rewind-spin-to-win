extends Control
## Main — 主场景根（v7 定案布局）
## 结构：TopBar(76) / 左棋盘 BoardGrid(484×484) / 右督导台 SupervisionPanel / 底部抽屉 BottomDock
##       + 演出带 StageBand（浮层） + 序章 PrologueLayer（覆盖层） + 毒舌气泡 SysBubble（顶部浮出）

const BoardCellScript := preload("res://scripts/ui/board_cell.gd")

var board_cells: Array = []   # 25 个 Panel
var cells_by_idx := {}
var rng_ui := RandomNumberGenerator.new()


func _ready() -> void:
	_ensure_game()
	Game.state_changed.connect(_refresh)
	Game.sys_line_shown.connect(_show_sys_bubble)
	Game.stage_event.connect(_show_stage_event)
	Game.stage_event.connect(func(_t, _tone): $StageBand/Timer.start())
	_build_static_ui()
	_refresh()


func _ensure_game() -> void:
	# BoardCell 需要 behavior 表
	BoardCellScript.behaviors_cache = Game.F.BEHAVIORS


# ============ 静态骨架（v7 定案坐标） ============
func _build_static_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# 纸底
	var paper := ColorRect.new()
	paper.color = Color("f3eee2")
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(paper)
	move_child(paper, 0)
	# 分区容器
	var top := _panel("TopBar", Vector2(0, 0), Vector2(1280, 76))
	var board_wrap := _panel("BoardWrap", Vector2(24, 92), Vector2(516, 516))
	var right := _panel("Supervision", Vector2(560, 96), Vector2(696, 500))
	var bottom := _panel("BottomDock", Vector2(0, 616), Vector2(1280, 104))
	var stage_band := _panel("StageBand", Vector2(560, 560), Vector2(696, 140))
	var prologue := _panel("PrologueLayer", Vector2(0, 0), Vector2(1280, 720))
	prologue.mouse_filter = Control.MOUSE_FILTER_STOP
	_build_top(top)
	_build_board(board_wrap)
	_build_right(right)
	_build_bottom(bottom)
	_build_stage_band(stage_band)
	_build_prologue(prologue)


func _panel(node_name: String, pos: Vector2, size: Vector2) -> Control:
	var p := PanelContainer.new()
	p.name = node_name
	p.position = pos
	p.size = size
	add_child(p)
	return p


func _label(parent: Control, text: String, size: int, color: Color = Color("25211a")) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, font_size: int, bg: Color, fg: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", fg)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(2)
	sb.border_color = Color("25211a")
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	parent.add_child(b)
	return b


# ---- 顶栏 ----
func _build_top(top: Control) -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 18)
	top.add_child(hb)
	var stage_lbl := _label(hb, "小学中年级·三年级\n第3周/8 · 第1世", 14)
	stage_lbl.custom_minimum_size = Vector2(150, 0)
	var stats_lbl := _label(hb, "体 46  脑 52  情 61  压 38  效 55", 13)
	stats_lbl.custom_minimum_size = Vector2(300, 0)
	var res_lbl := _label(hb, "积分 126", 16, Color("9e711c"))
	var sub_lbl := _label(hb, "思考12 逻辑20 准备4/20", 12)
	sub_lbl.custom_minimum_size = Vector2(170, 0)
	var icons_lbl := _label(hb, "方法[错][阅][+][+]  习惯[听][作][笔][…]", 13, Color("223b5e"))
	var sys_btn := _button(hb, "系统", 13, Color("d2cdc0"), Color("25211a"))
	sys_btn.pressed.connect(func(): pass)
	top.set_meta("stage_lbl", stage_lbl)
	top.set_meta("stats_lbl", stats_lbl)
	top.set_meta("res_lbl", res_lbl)
	top.set_meta("sub_lbl", sub_lbl)
	top.set_meta("icons_lbl", icons_lbl)


# ---- 棋盘 ----
func _build_board(wrap: Control) -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	wrap.add_child(margin)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	margin.add_child(grid)
	for i in range(25):
		var cell = BoardCellScript.new()
		cell.setup(i, {})
		cell.cell_clicked.connect(_on_cell_clicked)
		grid.add_child(cell)
		board_cells.append(cell)
	# 双层装裱：外框
	var wrap_style := StyleBoxFlat.new()
	wrap_style.bg_color = Color("e2dccc")
	wrap_style.border_color = Color("25211a")
	wrap_style.set_border_width_all(3)
	wrap_style.set_corner_radius_all(14)
	wrap.add_theme_stylebox_override("panel", wrap_style)
	var title := _label(wrap, "人生轮盘 · 第 3 周", 13, Color("857c6d"))
	wrap.move_child(title, 0)


func _on_cell_clicked(idx: int) -> void:
	# T5 交互最小版：先只发演出提示（完整拖拽在 T5 后续）
	var data: Dictionary = board_cells[idx].cell_data
	Game.stage_event.emit("点击格子 %d：%s" % [idx, str(data.get("kind", "?"))], "info")


# ---- 右督导台 ----
func _build_right(right: Control) -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.add_theme_constant_override("separation", 10)
	right.add_child(vb)
	var event_lbl := _label(vb, "📝 周事件：—", 13)
	var quest_title := _label(vb, "【本周督导工单】", 15)
	var quest_lbl := _label(vb, "（本周没有任务）", 13, Color("4b463c"))
	var quest_hb := HBoxContainer.new()
	vb.add_child(quest_hb)
	var accept_btn := _button(quest_hb, "接取", 13, Color("b83730"), Color("fffdf8"))
	var reject_btn := _button(quest_hb, "跳过", 13, Color("f3eee2"), Color("25211a"))
	accept_btn.pressed.connect(func():
		if Game.state.get("questOffer") != null:
			Game.accept_quest(Game.state.questOffer))
	reject_btn.pressed.connect(func(): Game.reject_quest())
	var bubble := _panel("SysBubble", Vector2.ZERO, Vector2.ZERO)
	bubble.visible = false
	var bubble_lbl := _label(bubble, "", 13)
	bubble.set_meta("lbl", bubble_lbl)
	right.set_meta("event_lbl", event_lbl)
	right.set_meta("quest_lbl", quest_lbl)
	right.set_meta("bubble", bubble)
	quest_lbl.custom_minimum_size = Vector2(0, 60)
	var exam_lbl := _label(vb, "", 13, Color("9e711c"))
	right.set_meta("exam_lbl", exam_lbl)
	var log_lbl := _label(vb, "本周结算流水\n（结算后显示）", 13, Color("4b463c"))
	log_lbl.custom_minimum_size = Vector2(0, 140)
	right.set_meta("log_lbl", log_lbl)


# ---- 底部抽屉 ----
func _build_bottom(bottom: Control) -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 16)
	bottom.add_child(hb)
	_label(hb, "背包 2×2", 12)
	_label(hb, "行为池（抽取）", 12)
	var draw_btn := _button(hb, "抽取 ×1", 13, Color("fbf0d4"), Color("25211a"))
	draw_btn.pressed.connect(func(): Game.draw_behavior())
	var shop_btn := _button(hb, "商城", 13, Color("d2cdc0"), Color("25211a"))
	var skill_btn := _button(hb, "技能面板", 13, Color("d2cdc0"), Color("25211a"))
	shop_btn.pressed.connect(func(): Game.stage_event.emit("商城（T5 后续接入）", "info"))
	skill_btn.pressed.connect(func(): Game.stage_event.emit("技能面板（T5 后续接入）", "info"))
	var reroll_btn := _button(hb, "重摇", 14, Color("223b5e"), Color("f7f2e6"))
	reroll_btn.pressed.connect(func(): Game.reroll())
	var settle_btn := _button(hb, "结算本周", 14, Color("b83730"), Color("fffdf8"))
	settle_btn.pressed.connect(_on_settle)
	var next_btn := _button(hb, "下一周 →", 14, Color("2b9367"), Color("f7fff9"))
	next_btn.pressed.connect(_on_next)
	bottom.set_meta("settle_btn", settle_btn)
	bottom.set_meta("next_btn", next_btn)


func _on_settle() -> void:
	if not Game.settle_current_round():
		Game.stage_event.emit("本周已经结算过了", "info")


func _on_next() -> void:
	if not Game.next_round():
		Game.stage_event.emit("请先结算本周", "info")


# ---- 演出带 ----
func _build_stage_band(band: Control) -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	band.add_child(vb)
	var title := _label(vb, "演出带 · 结算时刻", 11, Color("785a32"))
	var text := _label(vb, "（结算后出现重要事件）", 13)
	band.set_meta("text", text)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.94, 0.82, 0.63, 0.88)
	sb.set_corner_radius_all(12)
	sb.set_border_width_all(2)
	sb.border_color = Color("25211a")
	band.add_theme_stylebox_override("panel", sb)
	var t := Timer.new()
	t.name = "Timer"
	t.wait_time = 2.5
	t.one_shot = true
	t.timeout.connect(func():
		var tw := create_tween()
		tw.tween_property(band, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_SINE))
	band.add_child(t)
	band.modulate.a = 0.0


func _show_stage_event(text: String, tone: String) -> void:
	var band := $StageBand
	var text_lbl: Label = band.get_meta("text")
	text_lbl.text = text
	band.modulate.a = 1.0


# ---- 序章覆盖层 ----
func _build_prologue(layer: Control) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.05, 0.04, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = Vector2(340, 80)
	card.size = Vector2(600, 560)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = Color("25211a")
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)
	var title := _label(vb, "", 20)
	var scene_lbl := _label(vb, "", 13, Color("857c6d"))
	var beats := _label(vb, "", 15)
	beats.custom_minimum_size = Vector2(560, 320)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	var adv_btn := _button(hb, "继续 ▸", 15, Color("b83730"), Color("fffdf8"))
	var skip_btn := _button(hb, "跳过序章 ≫", 13, Color("f3eee2"), Color("25211a"))
	adv_btn.pressed.connect(Game.story_advance)
	skip_btn.pressed.connect(Game.story_skip)
	layer.set_meta("title", title)
	layer.set_meta("scene", scene_lbl)
	layer.set_meta("beats", beats)
	layer.set_meta("adv", adv_btn)


# ============ 刷新 ============
func _refresh() -> void:
	var s: Dictionary = Game.state
	if s.is_empty() or s.get("stats") == null or not s.get("board") is Array:
		return  # 空态（未开局）不刷新
	var top := $TopBar
	(top.get_meta("stage_lbl") as Label).text = "%s\n第%s周/共%s · 第%s世" % [
		Game.F.stage_of(s).get("name", ""), str(int(s.get("round", 0))), str(int(s.get("maxRound", 0))), str(int(Game.meta.get("life", 1)))]
	var st: Dictionary = s.get("stats", {})
	(top.get_meta("stats_lbl") as Label).text = "体 %d  脑 %d  情 %d  压 %d  效 %d" % [
		st.get("stamina", 0), st.get("brain", 0), st.get("mood", 0), st.get("stress", 0), st.get("efficiency", 0)]
	(top.get_meta("res_lbl") as Label).text = "积分 %d" % int(s.get("sp", 0))
	(top.get_meta("sub_lbl") as Label).text = "思考%d 逻辑%d 准备%d/20" % [
		int(s.get("thinking", 0)), int(s.get("logic", 0)), int(s.get("prep", 0))]
	# 方法/习惯图标
	var eqm: Array = s.get("equippedMethods", [])
	var hab: Array = s.get("habits", [])
	var eq_txt := ""
	for i in range(4):
		eq_txt += "[%s]" % (str(eqm[i]) if i < eqm.size() else "+")
	var hb_txt := ""
	for i in range(4):
		hb_txt += "[%s]" % (str(hab[i]).substr(0, 1) if i < hab.size() else "…")
	(top.get_meta("icons_lbl") as Label).text = "方法%s  习惯%s" % [eq_txt, hb_txt]
	# 右栏
	var right := $Supervision
	var ev: Dictionary = s.get("weekEvent") if s.get("weekEvent") is Dictionary else {}
	(right.get_meta("event_lbl") as Label).text = "%s 周事件：%s" % [str(ev.get("icon", "—")), str(ev.get("name", "无"))] if not ev.is_empty() else "周事件：本周平静无事"
	var qo = s.get("questOffer")
	var qst = s.get("quest")
	var quest_lbl: Label = right.get_meta("quest_lbl")
	if qo != null:
		var q: Dictionary = Game.F.QUESTS.get(str(qo), {})
		quest_lbl.text = "%s %s\n%s\n奖励：%s" % [str(q.get("icon")), str(q.get("name")), str(q.get("desc")), str(q.get("rewardText"))]
	elif qst is Dictionary and qst.get("accepted"):
		var q: Dictionary = Game.F.QUESTS.get(str(qst.get("id")), {})
		quest_lbl.text = "✅ 进行中：%s" % str(q.get("name", ""))
	else:
		quest_lbl.text = "（本周没有待选任务）"
	# 考试进度（T6）
	var exam_lbl: Label = right.get_meta("exam_lbl")
	if s.get("phase") == "exam" and s.get("exam") is Dictionary:
		var ex: Dictionary = s.exam
		var parts: Array = []
		var subs2: Array = s.get("examSubjects", [])
		for sub_id in subs2:
			var sc := float(ex.scores.get(sub_id, 0))
			var full_flag: String = " ✓" if ex.full.get(sub_id) else ""
			parts.append("%s %d/1000%s" % [BoardCellScript.subject_name(str(sub_id)).substr(0, 1), int(sc), full_flag])
		exam_lbl.text = "期末 %s 题 | %s | 总分 %d/%d" % [str(int(ex.get("answered", 0))), " · ".join(parts), int(ex.total), int(s.get("examFull", 0))]
	else:
		exam_lbl.text = ""
	# 日志
	var log_lines: Array = []
	var last = s.get("lastSummary")
	if last is Dictionary and last.get("lines") is Array:
		for line in last.lines.slice(0, 6):
			log_lines.append(str(line.get("text", "")))
	(right.get_meta("log_lbl") as Label).text = "\n".join(log_lines) if not log_lines.is_empty() else "本周结算流水\n（结算后显示）"
	# 棋盘
	var board: Array = s.get("board", [])
	for i in range(25):
		var data: Dictionary = board[i] if i < board.size() else {}
		board_cells[i].setup(i, data)
	# 序章层
	var prologue := $PrologueLayer
	if s.get("phase") == "story":
		prologue.visible = true
		var acts: Array = Game.F.STORY.prologue
		var act: Dictionary = acts[Game.ui_flags.story_act]
		(prologue.get_meta("title") as Label).text = "%s %s" % [str(act.icon), str(act.title)]
		(prologue.get_meta("scene") as Label).text = str(act.scene)
		var beats_txt := ""
		for i in range(act.beats.size()):
			if i <= Game.ui_flags.story_beat:
				beats_txt += "▸ %s\n\n" % str(act.beats[i].text)
		(prologue.get_meta("beats") as Label).text = beats_txt
		var adv: Button = prologue.get_meta("adv")
		var is_last: bool = Game.ui_flags.story_act >= acts.size() - 1 and Game.ui_flags.story_beat >= act.beats.size() - 1
		adv.text = "系统绑定完成 · 开启新人生 →" if is_last else "继续 ▸"
	else:
		prologue.visible = false
	# 按钮
	(bottom_btn($BottomDock, "settle_btn") as Button).disabled = (true if s.get("settled") else false)
	(bottom_btn($BottomDock, "next_btn") as Button).disabled = (false if s.get("settled") else true)


func bottom_btn(bottom: Control, key: String) -> Button:
	return bottom.get_meta(key)


func _show_sys_bubble(text: String) -> void:
	var right := $Supervision
	var bubble: Control = right.get_meta("bubble")
	var lbl: Label = bubble.get_meta("lbl")
	lbl.text = "督导仪：%s" % text
