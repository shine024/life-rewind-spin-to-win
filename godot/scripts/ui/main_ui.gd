extends Control
## Main — 主场景根（v7 定案布局）
## 结构：TopBar(76) / 左棋盘 BoardGrid(484×484) / 右督导台 SupervisionPanel / 底部抽屉 BottomDock
##       + 演出带 StageBand（Supervision 流内常驻卡） + 序章 PrologueLayer（覆盖层） + 毒舌气泡 SysBubble（顶部浮出）

const BoardCellScript := preload("res://scripts/ui/board_cell.gd")
const SettlePlaybackScript := preload("res://scripts/ui/settle_playback.gd")

var board_cells: Array = []   # 25 个 Panel
var settle_playback = null   # B28 结算连锁演出层（棋盘区 overlay；SettlePlaybackScript 实例。注：--script 模式 class_name 不入全局缓存，勿用类名注解）
var sfx_streams := {}   # B33 最简音效（godot/assets/sfx/ 程序生成 wav）


## B33 音效：一次性 player 播完自焚；流缺失（未导入/缺文件）静默跳过
func _sfx(key: String, vol_db: float = -6.0) -> void:
	if not sfx_streams.has(key):
		return
	var p := AudioStreamPlayer.new()
	p.stream = sfx_streams[key]
	p.volume_db = vol_db
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()
var cells_by_idx := {}
var rng_ui := RandomNumberGenerator.new()
var stage_band: Control   # R9.1 演出带常驻卡（V14 v2：横贯全宽 TheaterBand 顶层）
var narration_bar: Control   # V14 v2：单行旁白条（剧场底行迁出）


func _ready() -> void:
	# B33 最简音效：预载（缺失文件自动跳过）
	for k in ["ui_click", "chime", "habit", "bad", "spin"]:
		var path := "res://assets/sfx/%s.wav" % k
		if ResourceLoader.exists(path):
			sfx_streams[k] = load(path)
	_ensure_game()
	Game.main_ui = self   # R9：Game.play_stage 桥用（headless verify 经 Game 直驱演出带）
	Game.state_changed.connect(_refresh)
	Game.sys_line_shown.connect(_show_sys_bubble)
	Game.stage_event.connect(_show_stage_event)
	Game.stage_event.connect(func(_t, _tone): (stage_band.get_node("Timer") as Timer).start())
	_build_static_ui()
	# B33 上线收口：启动流——有档续玩，无档开新世（此前无 boot 流程，F5 直进空壳层）
	if Game.state.is_empty():
		if not Game.continue_run():
			Game.start_new_life()
	_refresh()


func _ensure_game() -> void:
	# BoardCell 需要 behavior 表 + 答题牌表（考试局外圈，B33 中文名）
	BoardCellScript.behaviors_cache = Game.F.BEHAVIORS
	var ans := {}
	for a in Game.F.ANSWER_POOL:
		ans[str(a.get("id"))] = a
	BoardCellScript.answers_cache = ans


# ============ 静态骨架（V14 v2：spec 节点树 VBox 流式 + 深褐木外框——对齐概念图基本框架） ============
func _build_static_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# 深褐木质外框底（概念图：纸面手账板挂在木墙上）
	var paper := ColorRect.new()
	paper.color = Color("3a3128")
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(paper)
	move_child(paper, 0)
	# spec 节点树：VBoxRoot → TopBar / MiddleSplit / TheaterBox / NarrationBar / BottomBar
	var vbox := VBoxContainer.new()
	vbox.name = "VBoxRoot"
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 6)
	add_child(vbox)
	# TopBar（全宽贴顶）
	var top := PanelContainer.new()
	top.name = "TopBar"
	top.custom_minimum_size = Vector2(0, 64)
	var top_sb := _ink_stylebox()
	top.add_theme_stylebox_override("panel", top_sb)
	vbox.add_child(top)
	# MiddleSplit（左右 16 缩进；BoardWrap 560 + Supervision 弹性）
	var mid_wrap := MarginContainer.new()
	mid_wrap.name = "MiddleSplit"
	mid_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_wrap.add_theme_constant_override("margin_left", 16)
	mid_wrap.add_theme_constant_override("margin_right", 16)
	vbox.add_child(mid_wrap)
	var mid := HBoxContainer.new()
	mid.name = "MiddleSplitRow"
	mid.add_theme_constant_override("separation", 8)
	mid_wrap.add_child(mid)
	var board_wrap := PanelContainer.new()
	board_wrap.name = "BoardWrap"
	board_wrap.custom_minimum_size = Vector2(560, 0)
	board_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_wrap.add_theme_stylebox_override("panel", _card_stylebox())
	mid.add_child(board_wrap)
	var right := PanelContainer.new()
	right.name = "Supervision"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_stylebox_override("panel", _card_stylebox())
	mid.add_child(right)
	# TheaterBand（全宽缩进）
	var th_wrap := MarginContainer.new()
	th_wrap.name = "TheaterBox"
	th_wrap.add_theme_constant_override("margin_left", 16)
	th_wrap.add_theme_constant_override("margin_right", 16)
	vbox.add_child(th_wrap)
	var theater := PanelContainer.new()
	theater.name = "TheaterBand"
	theater.custom_minimum_size = Vector2(0, 232)
	theater.size_flags_vertical = Control.SIZE_SHRINK_END
	theater.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	th_wrap.add_child(theater)
	# Match the theater width and keep narration and actions on one baseline.
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	var footer_margin := MarginContainer.new()
	footer_margin.add_theme_constant_override("margin_left", 8)
	footer_margin.add_theme_constant_override("margin_right", 8)
	footer_margin.add_theme_constant_override("margin_bottom", 6)
	footer_margin.size_flags_vertical = Control.SIZE_SHRINK_END
	footer_margin.z_index = 2
	theater.add_child(footer_margin)
	footer_margin.add_child(footer)
	var narration := PanelContainer.new()
	narration.name = "NarrationBar"
	narration.custom_minimum_size = Vector2(0, 42)
	narration.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(narration)
	var bottom := PanelContainer.new()
	bottom.name = "BottomDock"
	bottom.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	footer.add_child(bottom)
	var prologue := _panel("PrologueLayer", Vector2(0, 0), Vector2(1280, 720), "bare")
	prologue.mouse_filter = Control.MOUSE_FILTER_STOP
	prologue.visible = false   # B33：默认隐藏（启动流就绪前不露出空层；_refresh 按 phase 置显）
	_build_top(top)
	_build_board(board_wrap)
	# B28 结算连锁演出层：挂 BoardWrap 内满矩形（VBox 流式下 rect 跟随容器，不再抄静态坐标）
	var playback = SettlePlaybackScript.new()
	playback.name = "SettlePlayback"
	playback.set_anchors_preset(Control.PRESET_FULL_RECT)
	board_wrap.add_child(playback)
	settle_playback = playback
	set_meta("playback", playback)
	_build_right(right)
	_build_stage_band(theater)   # V14 v2：剧场带横贯全宽（TheaterBand 顶层，宽幅教室）
	_build_narration(narration)   # V14 v2：单行旁白条
	_build_bottom(bottom)
	_build_prologue(prologue)
	# B29：弹层/全屏层全部 bare——各构建器自绘底与卡，容器不再铺排子节点（修复历史拉伸）
	var school_layer := _panel("SchoolLayer", Vector2(90, 60), Vector2(1100, 600), "bare")
	school_layer.visible = false
	var track_layer := _panel("TrackLayer", Vector2(90, 60), Vector2(1100, 600), "bare")
	track_layer.visible = false
	var ending_layer := _panel("EndingLayer", Vector2(0, 0), Vector2(1280, 720), "bare")
	ending_layer.visible = false
	var result_layer := _panel("ResultLayer", Vector2(90, 60), Vector2(1100, 600), "bare")
	result_layer.visible = false
	var shop_layer := _panel("ShopLayer", Vector2(90, 60), Vector2(1100, 600), "bare")
	shop_layer.visible = false
	var bag_layer := _panel("BagLayer", Vector2(180, 100), Vector2(920, 520), "bare")
	bag_layer.visible = false
	var methods_layer := _panel("MethodsLayer", Vector2(180, 100), Vector2(920, 520), "bare")
	methods_layer.visible = false
	var subject_layer := _panel("SubjectPickLayer", Vector2(420, 260), Vector2(440, 200), "bare")
	subject_layer.visible = false
	_build_school(school_layer)
	_build_track(track_layer)
	_build_ending(ending_layer)
	_build_result(result_layer)
	_build_shop(shop_layer)
	_build_bag(bag_layer)
	_build_methods(methods_layer)
	_build_subject_pick(subject_layer)
	# B33 上线收口：规则与系统说明层（⚙系统入口；此前 Godot 无任何玩法说明，web 规则页镜像精简版）
	var rules_layer := _panel("RulesLayer", Vector2(90, 60), Vector2(1100, 600))
	rules_layer.visible = false
	_build_rules(rules_layer)
	# R7 epilogue 尾声幕（全屏黑场，盖 EndingLayer）
	var epilogue_layer := _panel("EpilogueLayer", Vector2(0, 0), Vector2(1280, 720), "bare")
	epilogue_layer.visible = false
	epilogue_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_build_epilogue(epilogue_layer)
	# V11 R10-2 「带什么回下一世」选择层（epilogue 后；3 科选 1 免修）
	var keep_layer := _panel("KeepLayer", Vector2(0, 0), Vector2(1280, 720), "bare")
	keep_layer.visible = false
	keep_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_build_keep_layer(keep_layer)
	# V11 R11-3 选择事件卡层（一模卡等；复用 KeepLayer 构建模式）
	var choice_layer := _panel("ChoiceLayer", Vector2(0, 0), Vector2(1280, 720), "bare")
	choice_layer.visible = false
	choice_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_build_choice_layer(choice_layer)
	# V11 R11-3 序章快剪 Timer（2 世起每 0.7s 自动推进一拍）
	var story_timer := Timer.new()
	story_timer.name = "StoryAutoTimer"
	story_timer.wait_time = 0.7
	story_timer.autostart = false
	story_timer.timeout.connect(func():
		if Game.state.get("phase") == "story" and float(Game.meta.get("life", 1.0)) >= 2.0:
			Game.story_advance()
		else:
			story_timer.stop())
	add_child(story_timer)


## B29 UI 质感批：variant = "card"（纸白卡）| "ink"（墨底框架）| "bare"（裸 Control——覆盖层自绘底/卡，容器不铺排子节点）
## V14 v2 骨架样式：墨底（顶/底栏）与纸卡（中段）——与 _panel 同源，供流式容器复用
func _ink_stylebox() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("2a2620")
	sb.border_color = Color("25211a")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(8)
	return sb


func _card_stylebox() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("f3e5c5")
	sb.border_color = Color("25211a")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(10)
	return sb


## V14 v2 属性徽章专属色（概念图：体=红/脑=蓝/情=金/压=橙/效=紫；底色微暗衬米字）
func _stat_bg_color(icon: String) -> Color:
	match icon:
		"💪": return Color("7d4a43")
		"🧠": return Color("4a6a8c")
		"😊": return Color("8c7a3a")
		"😰": return Color("8c5a2a")
		"⚡": return Color("6a4a8c")
		_: return Color("3d372d")


func _stat_ring_color(icon: String) -> Color:
	match icon:
		"💪": return Color("d99a90")
		"🧠": return Color("8ab2d9")
		"😊": return Color("d9c26a")
		"😰": return Color("d9a05a")
		"⚡": return Color("b48ad9")
		_: return Color("8a9a6b")


func _panel(node_name: String, pos: Vector2, size: Vector2, variant: String = "card") -> Control:
	if variant == "bare":
		var c := Control.new()
		c.name = node_name
		c.position = pos
		c.size = size
		add_child(c)
		return c
	var p := PanelContainer.new()
	p.name = node_name
	p.position = pos
	p.size = size
	var sb := StyleBoxFlat.new()
	sb.border_color = Color("25211a")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	if variant == "ink":
		sb.bg_color = Color("2a2620")
		sb.set_content_margin_all(8)
	else:
		sb.bg_color = Color("f3e5c5")
		sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	add_child(p)
	return p


## V14 v2：五区节点挪进容器嵌套后的按名取用（全树一次查找+缓存）
var _zone_cache := {}
func _zone(name: String) -> Node:
	if _zone_cache.has(name):
		return _zone_cache[name]
	var v := find_child(name, true, false)
	_zone_cache[name] = v
	return v


func _label(parent: Control, text: String, size: int, color: Color = Color("25211a")) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


## B29：按钮三态（hover 提亮 / 按下压暗 / 置灰）+ 手型光标 + 统一内边距
func _button(parent: Control, text: String, font_size: int, bg: Color, fg: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.42))
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = Color("25211a")
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	var sb_h: StyleBoxFlat = sb.duplicate()
	sb_h.bg_color = bg.lightened(0.10)
	var sb_p: StyleBoxFlat = sb.duplicate()
	sb_p.bg_color = bg.darkened(0.12)
	var sb_d: StyleBoxFlat = sb.duplicate()
	sb_d.bg_color = Color(bg.r, bg.g, bg.b, 0.45)
	sb_d.border_color = Color(0.145, 0.129, 0.102, 0.4)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb_h)
	b.add_theme_stylebox_override("pressed", sb_p)
	b.add_theme_stylebox_override("disabled", sb_d)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(_sfx.bind("ui_click"))   # B33：全按钮统一点击音
	parent.add_child(b)
	return b


# ---- 顶栏（B31：徽章化——属性圆徽章/状态小金环/习惯方法方牌章）----
## 圆徽章：返回 {root, num(角标 Label), ring(外环 Panel)}；dia=直径；tag=左上角中文小标签
func _badge(parent: Control, icon: String, dia: float, ring_color: Color, tag: String = "", bg_color: Color = Color("3d372d")) -> Dictionary:
	var root := Control.new()
	root.custom_minimum_size = Vector2(dia, dia)
	root.size = Vector2(dia, dia)
	root.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # 防 HBox fill 拉伸：徽章定尺寸居中，tag 悬牌不越 TopBar 顶
	parent.add_child(root)
	var ring := Panel.new()
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = bg_color
	rsb.set_corner_radius_all(int(dia / 2.0))
	rsb.set_border_width_all(3)
	rsb.border_color = ring_color
	ring.add_theme_stylebox_override("panel", rsb)
	ring.position = Vector2.ZERO
	ring.size = Vector2(dia, dia)
	root.add_child(ring)
	var ic := _label(ring, icon, int(dia * 0.36), Color("f5efdd"))
	ic.position = Vector2.ZERO
	ic.size = Vector2(dia, dia)
	ic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ic.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# 数值角标牌（右下，悬挂出徽章缘）
	var plate := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color("25211a")
	psb.border_color = Color("d4b95e")
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(7)
	psb.content_margin_left = 4
	psb.content_margin_right = 4
	psb.content_margin_top = 0
	psb.content_margin_bottom = 0
	plate.add_theme_stylebox_override("panel", psb)
	root.add_child(plate)
	var num := _label(plate, "0", 11, Color("f5efdd"))
	plate.reset_size()
	plate.position = Vector2(dia - plate.size.x * 0.5, dia - plate.size.y * 0.55)
	if tag != "":
		var tagl := _label(root, tag, 10, Color("d8d2c2"))
		tagl.position = Vector2(-4, -9)
	return {"root": root, "num": num, "ring": ring}


## 方牌章（习惯/方法）：返回 {root, num}；gold=金边点亮，red=红边负面
func _square_badge(parent: Control, icon: String, gold: bool, red: bool, tag: String = "", tex: Texture2D = null) -> Dictionary:
	var root := Control.new()
	root.custom_minimum_size = Vector2(34, 34)
	root.size = Vector2(34, 34)
	root.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # 同 _badge：防 fill 拉伸
	parent.add_child(root)
	var ring := Panel.new()
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = Color("3d372d")
	rsb.set_corner_radius_all(10)
	rsb.set_border_width_all(2)
	rsb.border_color = Color("b83730") if red else (Color("d4b95e") if gold else Color("5a8ab4"))
	ring.add_theme_stylebox_override("panel", rsb)
	ring.position = Vector2.ZERO
	ring.size = Vector2(34, 34)
	root.add_child(ring)
	if tex != null:   # V14 v9：习惯像素徽标（先 expand 后 size——默认 KEEP_SIZE 会把 size 钳到纹理原尺寸）
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.position = Vector2(8, 8)
		tr.size = Vector2(18, 18)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.add_child(tr)
	else:
		var ic := _label(ring, icon, 14, Color("f5efdd"))
		ic.position = Vector2.ZERO
		ic.size = Vector2(34, 34)
		ic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ic.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var num: Variant = null
	if tag != "":
		var plate := PanelContainer.new()
		var psb := StyleBoxFlat.new()
		psb.bg_color = Color("25211a")
		psb.border_color = Color("d4b95e") if gold else Color("8a9a6b")
		psb.set_border_width_all(1)
		psb.set_corner_radius_all(7)
		psb.content_margin_left = 4
		psb.content_margin_right = 4
		psb.content_margin_top = 0
		psb.content_margin_bottom = 0
		plate.add_theme_stylebox_override("panel", psb)
		root.add_child(plate)
		num = _label(plate, tag, 11, Color("f5efdd"))
		plate.reset_size()
		plate.position = Vector2(34 - plate.size.x * 0.5, 34 - plate.size.y * 0.55)
	return {"root": root, "num": num}


## V14 v3：顶栏横向胶囊（icon + 数值）；返回 {panel, lbl}
## V14 v9：agnes 图标纹理查询（目录下存在即加载）
func _icon_tex(dir: String, id: String) -> Texture2D:
	var path := "res://assets/icons/%s/%s.png" % [dir, id]
	return load(path) if ResourceLoader.exists(path) else null


func _icon_tex_any(dir_a: String, dir_b: String, id: String) -> Texture2D:
	var t := _icon_tex(dir_a, id)
	return t if t != null else _icon_tex(dir_b, id)


func _pill(parent: Control, icon: String, val: String, val_color: Color, tex: Texture2D = null) -> Dictionary:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("f3eee2")   # V14 v4：纸面胶囊（评审改2：墨描边像素风，去 APP 观感）
	sb.border_color = Color("25211a")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	panel.add_theme_stylebox_override("panel", sb)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	panel.add_child(h)
	if tex != null:   # V14 v9：agnes 像素图标（stats）
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(14, 14)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.add_child(tr)
	else:
		_label(h, icon, 12, Color("25211a"))
	var lbl := _label(h, val, 13, val_color)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return {"panel": panel, "lbl": lbl}


func _build_top(top: Control) -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 6)
	top.add_child(hb)
	var stage_lbl := _label(hb, "初一·七年级\n第1周/12 · 第1世", 12, Color("f5efdd"))
	stage_lbl.custom_minimum_size = Vector2(118, 0)
	stage_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# V14 v3：属性改横向胶囊（对齐设计稿顶栏 pill：icon+暖白数值；越阈砖红边，见 _refresh）
	var stat_lbls: Array = []
	var stat_pills: Array = []
	var stat_names := ["体力", "脑力", "心情", "压力", "效率"]
	for i in range(5):
		var p := _pill(hb, ["💪", "🧠", "😊", "😰", "⚡"][i], "0", Color("25211a"), _icon_tex("stats", ["stamina", "brain", "mood", "stress", "efficiency"][i]))
		p.panel.tooltip_text = stat_names[i]
		stat_lbls.append(p.lbl)
		stat_pills.append(p.panel)
	var vsep := Control.new()
	vsep.custom_minimum_size = Vector2(2, 38)
	vsep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(vsep)
	# 思考/逻辑/准备/积分小胶囊（金值）
	var sub_lbls: Array = []
	for cfg in [["🤔", "思考"], ["🧩", "逻辑"], ["🎒", "准备"], ["💰", "积分"]]:
		var sp := _pill(hb, cfg[0], "0", Color("25211a"), _icon_tex("stats", ["thinking", "logic", "prep", "sp"][sub_lbls.size()]))
		sp.panel.tooltip_text = cfg[1]
		sub_lbls.append(sp.lbl)
	var vsep2 := Control.new()
	vsep2.custom_minimum_size = Vector2(2, 38)
	vsep2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(vsep2)
	# 习惯·方法方牌章区（refresh 重建：已点亮金边 / 负面红边 / 佩戴蓝环+计数）
	var hab_row := HBoxContainer.new()
	hab_row.add_theme_constant_override("separation", 6)
	hb.add_child(hab_row)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(spacer)
	var sys_btn := _button(hb, "⚙ 系统", 13, Color("4b4437"), Color("f5efdd"))
	sys_btn.pressed.connect(func():
		$RulesLayer.visible = not $RulesLayer.visible)   # B33：规则与系统说明（原死占位）
	var bag_btn := _button(hb, "🎒 背包", 13, Color("4b4437"), Color("f5efdd"))
	bag_btn.pressed.connect(func():
		Game.ui_flags.bag_open = true
		$BagLayer.visible = true
		_bag_refresh($BagLayer))
	top.set_meta("stage_lbl", stage_lbl)
	top.set_meta("stat_lbls", stat_lbls)
	top.set_meta("stat_pills", stat_pills)
	top.set_meta("stats_lbl", stat_lbls[0])   # 兼容旧 meta 名（现指首个属性胶囊值）
	top.set_meta("res_lbl", sub_lbls[3])
	top.set_meta("sub_lbls", sub_lbls)
	top.set_meta("hab_row", hab_row)


# ---- 棋盘 ----
func _build_board(wrap: Control) -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 14)
	wrap.add_child(margin)
	# B29：标题入流（V14 v2 对齐概念图：「人生轨迹·5×5 全随机转盘」固定标 + 周数右注）
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	margin.add_child(col)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	col.add_child(title_row)
	var lead := Control.new()
	lead.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(lead)
	var window := PanelContainer.new()
	var bezel := StyleBoxFlat.new()   # V14 v4：纸面顶窗（评审改4：墨描边+大字提高对比）
	bezel.bg_color = Color("f3eee2")
	bezel.border_color = Color("25211a")
	bezel.set_border_width_all(3)
	bezel.set_corner_radius_all(6)
	window.add_theme_stylebox_override("panel", bezel)
	window.custom_minimum_size = Vector2(320, 0)
	title_row.add_child(window)
	var title := _label(window, "本次收益 · 待结算", 14, Color("25211a"))
	reel_readout = title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tail := Control.new()
	tail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(tail)
	var title_week := _label(title_row, "第 1 周", 12, Color("e4c385"))
	title_week.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	col.add_child(body)
	for i in range(5):
		var slot := PanelContainer.new()
		slot.clip_contents = true
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var slot_style := StyleBoxFlat.new()
		slot_style.bg_color = Color("1f160e")
		slot_style.border_color = Color("996d43")
		slot_style.set_border_width_all(2)
		slot_style.set_corner_radius_all(4)
		slot.add_theme_stylebox_override("panel", slot_style)
		body.add_child(slot)
		var track := VBoxContainer.new()
		track.add_theme_constant_override("separation", 2)
		slot.add_child(track)
		reel_tracks.append(track)
	reel_lever = _button(body, "重摇", 13, Color("493222"), Color("f6d58a"))
	reel_lever.custom_minimum_size = Vector2(42, 126)
	var blank := StyleBoxEmpty.new()
	for style_name in ["normal", "hover", "pressed", "disabled"]:
		reel_lever.add_theme_stylebox_override(style_name, blank)
	reel_lever.add_theme_color_override("font_color", Color.TRANSPARENT)
	reel_lever.add_theme_color_override("font_hover_color", Color.TRANSPARENT)
	reel_lever.add_theme_color_override("font_pressed_color", Color.TRANSPARENT)
	reel_lever.add_theme_color_override("font_disabled_color", Color.TRANSPARENT)
	reel_lever.draw.connect(_draw_reel_lever)
	reel_lever.button_down.connect(reel_lever.queue_redraw)
	reel_lever.button_up.connect(reel_lever.queue_redraw)
	reel_lever.tooltip_text = "重摇转盘"
	reel_lever.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reel_lever.pressed.connect(_on_reel_pulled)
	for i in range(25):
		var cell = BoardCellScript.new()
		cell.setup(i, {})
		cell.cell_clicked.connect(_on_cell_clicked)
		# B26 PC hover：悬停即出格说明（复用点击 tooltip 路径；lambda 按值捕获 i）
		cell.mouse_entered.connect(func():
			var d: Dictionary = _cell_data_now(i)
			if not d.is_empty():
				_show_cell_tooltip(i, d)
			# V14 v7：悬停行为格 → 8 邻域金描边（邻接课时可视化，对齐设计稿箭头语义；选中态/转盘动画期不抢）
			if selected_cell < 0 and not board_lock and d.get("behavior") != null:
				for n in Game.F.NEIGHBORS[i]:
					board_cells[n].set_neighbor_highlight(true))
		cell.mouse_exited.connect(func():
			if selected_cell < 0:
				_clear_neighbor_hl())
		cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
		reel_tracks[i % 5].add_child(cell)
		board_cells.append(cell)
	# 双层装裱：外框（B29：米纸托底 + 墨边，标题已在 VBox 头行）
	wrap.set_meta("title_week", title_week)   # V14 v2：周数动态刷（旧标题恒显「第 3 周」硬编码 bug 顺修）
	# V14 v4：机械角件（对齐重设计稿金属角牌+金铆钉）——纯 draw 零素材
	var frame_deco := Control.new()
	frame_deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame_deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame_deco.draw.connect(func():
		var w := wrap.size.x
		var hgt := wrap.size.y
		var ink := Color("191410")
		var plate := Color("6b5335")
		var gold := Color("e8c96a")
		for c in [Vector2(5, 5), Vector2(w - 5, 5), Vector2(5, hgt - 5), Vector2(w - 5, hgt - 5)]:
			var p: Vector2 = c
			var dx := -1.0 if p.x > w * 0.5 else 1.0
			var dy := -1.0 if p.y > hgt * 0.5 else 1.0
			frame_deco.draw_rect(Rect2(Vector2(minf(p.x, p.x + dx * 26), minf(p.y, p.y + dy * 7)), Vector2(26, 7)), ink)
			frame_deco.draw_rect(Rect2(Vector2(minf(p.x, p.x + dx * 7), minf(p.y, p.y + dy * 26)), Vector2(7, 26)), ink)
			frame_deco.draw_rect(Rect2(Vector2(minf(p.x + dx * 2, p.x + dx * 24), minf(p.y + dy * 2, p.y + dy * 5)), Vector2(22, 3)), plate)
			frame_deco.draw_rect(Rect2(Vector2(minf(p.x + dx * 2, p.x + dx * 5), minf(p.y + dy * 2, p.y + dy * 24)), Vector2(3, 22)), plate)
			frame_deco.draw_rect(Rect2(Vector2(minf(p.x + dx * 7, p.x + dx * 12), minf(p.y + dy * 7, p.y + dy * 12)), Vector2(4, 4)), gold))
	wrap.add_child(frame_deco)
	var wrap_style := StyleBoxFlat.new()
	wrap_style.bg_color = Color("493222")
	wrap_style.border_color = Color("a78251")
	wrap_style.set_border_width_all(3)
	wrap_style.set_corner_radius_all(14)
	wrap.add_theme_stylebox_override("panel", wrap_style)


var selected_cell := -1  # 选中的行为卡格（-1 无）

## B26：hover 时取当前格数据（与点击路径同源：state.board[idx]）
func _cell_data_now(idx: int) -> Dictionary:
	var board: Array = Game.state.get("board", []) if Game.state.get("board") is Array else []
	return board[idx] if idx < board.size() else {}


func _on_cell_clicked(idx: int) -> void:
	if board_lock:
		return
	var s: Dictionary = Game.state
	# V11 R11-2：手牌放置模式——选中手牌后点外圈空格 = 放置（优先于既有点击语义）
	var hs = Game.ui_flags.get("hand_sel")
	if hs != null and not s.get("settled") and (s.get("phase") == "daily" or s.get("phase") == "exam"):
		var pr: Dictionary = Game.F.place_hand_card(s, str(hs), idx)
		if pr.get("ok"):
			Game.ui_flags.hand_sel = null
			Game.SV.save_run(s)
			Game.state_changed.emit()
			Game.stage_event.emit("🖐 手牌已放置", "item")
		else:
			Game.stage_event.emit(str(pr.get("error")), "bad")
		return
	if s.get("settled"):
		Game.stage_event.emit("本周已结算，请进入下一周", "info")
		return
	var board: Array = s.get("board", [])
	var data: Dictionary = board[idx] if idx < board.size() else {}
	var b = data.get("behavior")
	if selected_cell < 0:
		# 第一次点击：行为卡 → 选中；课时/玩耍 → tooltip
		if b != null:
			selected_cell = idx
			board_cells[idx].modulate = Color(1.0, 1.0, 0.6, 1.0)
			for n in Game.F.NEIGHBORS[idx]:
				board_cells[n].set_neighbor_highlight(true)
			var def: Dictionary = BoardCellScript.behaviors_cache.get(str(b.get("id")), {})
			Game.stage_event.emit("已选中「%s」——点击目标格交换位置，再点自己取消" % str(def.get("name", "")), "item")
		else:
			_show_cell_tooltip(idx, data)
	else:
		# 第二次点击：交换或取消
		if idx == selected_cell:
			board_cells[selected_cell].modulate = Color.WHITE
			_clear_neighbor_hl()
			selected_cell = -1
			return
		var sel_data: Dictionary = board[selected_cell]
		if sel_data.get("behavior") != null and (data.zone == "habit" or data.get("behavior") != null):
			# 交换两格 behavior（外圈↔外圈；外圈→空位）
			var tmp = sel_data.behavior
			sel_data.behavior = data.get("behavior")
			data.behavior = tmp
			board_cells[selected_cell].modulate = Color.WHITE
			_clear_neighbor_hl()
			selected_cell = -1
			Game.SV.save_run(s)
			Game.state_changed.emit()
			Game.stage_event.emit("行为落位调整完成", "item")
		else:
			board_cells[selected_cell].modulate = Color.WHITE
			_clear_neighbor_hl()
			selected_cell = -1
			_show_cell_tooltip(idx, data)


func _clear_neighbor_hl() -> void:
	for c in board_cells:
		c.set_neighbor_highlight(false)


func _show_cell_tooltip(idx: int, data: Dictionary) -> void:
	## 单格说明（V14 v2：board 无 zone 字段——按 behavior/kind 分支；旧 data.zone 访问自 v2 起必炸，tooltip 曾全程哑火）
	var txt := ""
	var b0 = data.get("behavior")
	if b0 != null:
		var def0: Dictionary = BoardCellScript.behaviors_cache.get(str(b0.get("id")), {})
		txt = "%s %s（%s）：%s　效果作用于 8 邻域课时格（悬停金边即受影响格）" % [str(def0.get("icon", "")), str(def0.get("name", "")), ("正向" if def0.get("positive") else "负向"), str(def0.get("desc", ""))]
	elif data.kind == "course":
		txt = "%s：%s" % [BoardCellScript.subject_name(str(data.get("content", ""))), "与相邻行为卡产生加成（8 邻域）"]
	elif data.kind == "play":
		txt = "%s：%s" % [BoardCellScript.play_name(str(data.get("content", "play"))), "可被装备/爱好替换"]
	elif data.kind == "question":
		var q: Dictionary = data.get("question", {})
		txt = "%s · 基础 %s 分%s%s" % [str(q.get("name", "")), str(q.get("base", 0)), "（计算题）" if q.get("calc") else "", "（难题）" if q.get("hard") else ""]
	Game.stage_event.emit(txt, "info")


# ---- 右督导台（B29：分区卡片化——事件/工单/池子/流水各归位）----
## 督导台内嵌小节卡：返回 body VBox（调用方往里放内容）
func _section_card(parent: Control, title: String) -> VBoxContainer:
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ea")
	sb.border_color = Color("ddd3bd")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 3
	sb.content_margin_bottom = 5
	card.add_theme_stylebox_override("panel", sb)
	parent.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)
	_label(v, title, 12, Color("e4c385"))
	# V14 v7：羊皮纸卡角铆钉（对齐重设计稿；draw 零素材，加在内容之上）
	var rivets := Control.new()
	rivets.set_anchors_preset(Control.PRESET_FULL_RECT)
	rivets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rivets.draw.connect(func():
		var w := card.size.x
		var h := card.size.y
		var dk := Color("8a6a3c")
		for p in [Vector2(3, 3), Vector2(w - 7, 3), Vector2(3, h - 7), Vector2(w - 7, h - 7)]:
			rivets.draw_rect(Rect2(p, Vector2(4, 4)), dk))
	rivets.resized.connect(rivets.queue_redraw)
	card.add_child(rivets)
	return v


func _build_right(right: Control) -> void:
	# V14 v2 盘外驱动面板：方法·习惯槽 / 装备物品档（含消耗品条）/ 周事件 / 督导工单
	# B26b：VBox 包进 ScrollContainer——内容超高时滚动兜底
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL   # 内容不足一屏时压满视口（对齐设计稿：事件/工单贴面板底）
	vb.add_theme_constant_override("separation", 5)
	sc.add_child(vb)
	# 盘外驱动卡（标题右注：+行升级/刷新加成）
	var d_body := _section_card(vb, "🧭 盘外驱动 · 方法 / 习惯")
	var meth_flow := FlowContainer.new()
	meth_flow.add_theme_constant_override("h_separation", 4)
	meth_flow.add_theme_constant_override("v_separation", 4)
	d_body.add_child(meth_flow)
	# 装备物品档卡（背包 placed 常驻卡横排 + 消耗品使用条；spec「+行为概率/刷新加成」）
	var i_body := _section_card(vb, "🎒 当前装备物品档（常驻驱动）")
	var items_flow := FlowContainer.new()
	items_flow.add_theme_constant_override("h_separation", 5)
	items_flow.add_theme_constant_override("v_separation", 5)
	i_body.add_child(items_flow)
	var consume_hb := HBoxContainer.new()
	consume_hb.add_theme_constant_override("separation", 6)
	i_body.add_child(consume_hb)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 6)
	vb.add_child(actions)
	var draw_btn := _button(actions, "🎰 定向抽取", 14, Color("e5b54b"), Color("2a2620"))   # 评审改6：首要行动点放大强调
	draw_btn.custom_minimum_size = Vector2(150, 36)
	draw_btn.pressed.connect(func():
		_on_draw_pressed())
	# V11 R11-1/B6：高一换课按钮（系统建议：最多课时科 → 最少科平衡化）
	var swap_btn := _button(actions, "🗓 换课", 13, Color("2b9367"), Color("f7fff9"))
	swap_btn.visible = false
	swap_btn.pressed.connect(func():
		var r: Dictionary = Game.swap_course_auto()
		Game.sys_line_shown.emit("🗓 " + (str(r.get("error", "换课成功")) if not r.get("ok") else "🗓 换课成功：课表已平衡")))
	var shop_btn := _button(actions, "🛒 商城", 13, Color("4b4437"), Color("f5efdd"))
	var skill_btn := _button(actions, "🧭 方法", 13, Color("4b4437"), Color("f5efdd"))
	shop_btn.pressed.connect(func():
		var ph: String = str(Game.state.get("phase"))
		if ph == "result":
			Game.stage_event.emit("结算页不可进商城", "info")
		else:
			Game.shop_toggle(true)
			$ShopLayer.visible = true
			_shop_refresh($ShopLayer))
	skill_btn.pressed.connect(func():
		$MethodsLayer.visible = true
		_methods_refresh($MethodsLayer))
	right.set_meta("draw_btn", draw_btn)
	right.set_meta("swap_btn", swap_btn)
	# 周事件卡
	var weekly := HBoxContainer.new()
	weekly.add_theme_constant_override("separation", 8)
	weekly.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(weekly)
	var event_col := VBoxContainer.new()
	event_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	event_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	weekly.add_child(event_col)
	var quest_col := VBoxContainer.new()
	quest_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quest_col.size_flags_stretch_ratio = 1.55
	quest_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	weekly.add_child(quest_col)
	var ev_body := _section_card(event_col, "🗓 本周事件")
	var event_lbl := _label(ev_body, "📝 周事件：—", 13)
	event_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# 督导工单卡
	var q_body := _section_card(quest_col, "📋 督导工单")
	(event_col.get_child(0) as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	(quest_col.get_child(0) as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	var quest_title := _label(q_body, "", 13, Color("c9403a"))   # V14 v4：工单三级层级（评审改4'）
	var quest_line := HBoxContainer.new()
	quest_line.add_theme_constant_override("separation", 8)
	q_body.add_child(quest_line)
	var quest_lbl := _label(quest_line, "（本周没有任务）", 13, Color("25211a"))
	quest_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var quest_hb := HBoxContainer.new()
	quest_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	quest_line.add_child(quest_hb)
	var accept_btn := _button(quest_hb, "接取", 13, Color("b83730"), Color("fffdf8"))
	var reject_btn := _button(quest_hb, "跳过", 13, Color("f3eee2"), Color("25211a"))
	var quest_reward := _label(q_body, "", 13, Color("b9831f"))
	accept_btn.pressed.connect(func():
		if Game.state.get("questOffer") != null:
			Game.accept_quest(Game.state.questOffer))
	reject_btn.pressed.connect(func(): Game.reject_quest())
	# 行为池卡（R5 chips：订正贴/吞噬卡点选负向的功能入口，保留）
	var p_body := _section_card(vb, "🎴 行为池")
	p_body.get_parent().hide()
	right.set_meta("pool_card", p_body.get_parent())
	var pool_lbl := _label(p_body, "", 12, Color("857c6d"))
	pool_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var pool_flow := FlowContainer.new()
	pool_flow.add_theme_constant_override("h_separation", 4)
	pool_flow.add_theme_constant_override("v_separation", 4)
	p_body.add_child(pool_flow)
	var bubble := _panel("SysBubble", Vector2.ZERO, Vector2.ZERO, "ink")
	bubble.visible = false
	var bubble_lbl := _label(bubble, "", 13, Color("f5efdd"))
	bubble.set_meta("lbl", bubble_lbl)
	right.set_meta("event_lbl", event_lbl)
	right.set_meta("quest_lbl", quest_lbl)
	right.set_meta("quest_hb", quest_hb)
	right.set_meta("quest_title", quest_title)
	right.set_meta("quest_reward", quest_reward)
	right.set_meta("bubble", bubble)
	right.set_meta("meth_flow", meth_flow)
	right.set_meta("items_flow", items_flow)
	right.set_meta("pool_lbl", pool_lbl)
	right.set_meta("pool_flow", pool_flow)
	right.set_meta("consume_hb", consume_hb)
	right.set_meta("vb", vb)   # 流末尾（历史 meta 名保留）
	quest_lbl.custom_minimum_size = Vector2(0, 24)
	quest_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## 池子条目定义（对齐 web poolDefOf/isNegDef：daily=BEHAVIORS，exam=ANSWER_POOL）
func _pool_def(id: String) -> Dictionary:
	var F = Game.F
	if str(Game.state.get("phase")) == "exam":
		for a in F.ANSWER_POOL:
			if str(a.get("id")) == id:
				return a
		return {}
	return F.BEHAVIORS.get(id, {})


func _pool_neg(id: String) -> bool:
	var d: Dictionary = _pool_def(id)
	if str(Game.state.get("phase")) == "exam":
		return str(d.get("kind", "")) == "negative"
	return not d.get("positive", false)


# V14 v2：盘外驱动 chips（佩戴方法金边 / 已点亮习惯绿边 / 负面固化红边 / 装备物品档卡）
func _drive_refresh(right: Control) -> void:
	var s: Dictionary = Game.state
	if s.is_empty() or s.get("stats") == null:
		return
	var F = Game.F
	var flow: FlowContainer = right.get_meta("meth_flow")
	for c in flow.get_children():
		c.queue_free()
	# 佩戴方法（金边）
	for m in (s.get("equippedMethods") if s.get("equippedMethods") is Array else []):
		var mid := str(m) if m is String else str(m.get("id"))
		var md: Dictionary = F.METHODS.get(mid, {})
		var lv := 1
		var prog := 0
		for mm in (s.get("methods") if s.get("methods") is Array else []):
			if str(mm.get("id")) == mid:
				lv = int(float(mm.get("lv", 1.0)))
				prog = int(float(mm.get("progress", 0.0)))
				break
		var need := int(Game.F.method_up_need(float(lv)))
		var dots := ""
		for d in range(need):
			dots += "●" if d < prog else "○"
		flow.add_child(_drive_chip("%s %s Lv%d\n%s" % [str(md.get("icon", "")), str(md.get("name", mid)), lv, dots],
			str(md.get("desc", "")), Color("f5edd9"), Color("b9831f"), Color("6b4e0e")))
	# 已点亮习惯（绿边，tooltip 带期末效果）
	for hid in (s.get("habits") if s.get("habits") is Array else []):
		var hd: Dictionary = F.HABITS.get(str(hid), {})
		var exam_fx: Dictionary = hd.get("examFx", {}) if hd.get("examFx") is Dictionary else {}
		var tip := str(hd.get("desc", ""))
		if not exam_fx.is_empty():
			tip += "　期末：" + str(exam_fx.get("all", ""))
		var tr := int(Game.F.habit_track_of(s, str(hid)))
		var hdots := ""
		for d in range(4):
			hdots += "●" if d < tr else "○"
		flow.add_child(_drive_chip("%s %s\n%s" % [str(hd.get("icon", "")), str(hd.get("name", hid)), hdots],
			tip, Color("e8f0e4"), Color("2b9367"), Color("1e5b3f")))
	# 负面固化（红边）
	for nid in (s.get("negativeHabits") if s.get("negativeHabits") is Array else []):
		var nd: Dictionary = F.NEG_HABITS.get(str(nid), {})
		flow.add_child(_drive_chip("%s %s" % [str(nd.get("icon", "💢")), str(nd.get("name", nid))],
			str(nd.get("desc", "")), Color("f6e0dc"), Color("b83730"), Color("8c2a24")))
	# 装备物品档卡（常驻驱动：摆放即生效）
	var iflow: FlowContainer = right.get_meta("items_flow")
	for c in iflow.get_children():
		c.queue_free()
	var bag: Dictionary = s.get("bag", {}) if s.get("bag", {}) is Dictionary else {}
	var placed: Array = bag.get("placed", []) if bag.get("placed") is Array else []
	for p in placed:
		var eq: Dictionary = F.BAG_EQUIPS.get(str(p.get("id")), {})
		if eq.is_empty():
			continue
		iflow.add_child(_drive_chip("%s %s %d×%d" % [str(eq.get("icon", "")), str(eq.get("name", "")), int(float(eq.get("w", 1))), int(float(eq.get("h", 1)))],
			str(eq.get("desc", "")), Color("e4f0e0"), Color("2b9367"), Color("1e5b3f"), 12))
	var stash: Array = s.get("bagStash", []) if s.get("bagStash") is Array else []
	if not stash.is_empty():
		iflow.add_child(_drive_chip("📦 待放置 ×%d" % stash.size(), "商城购买的装备会先到这里", Color("f0ead9"), Color("c9c0aa"), Color("857c6d"), 12))
	if placed.is_empty() and stash.is_empty():
		iflow.add_child(_drive_chip("（暂无装备）", "商城购买装备后常驻驱动", Color("f0ead9"), Color("c9c0aa"), Color("857c6d"), 12))


## 盘外驱动 chip 构造（bg/border/fg 三色 + 字号；tooltip 详情）
func _drive_chip(txt: String, tip: String, bg: Color, border: Color, fg: Color, font_size: int = 11) -> Button:
	var chip := Button.new()
	chip.text = txt
	chip.add_theme_font_size_override("font_size", font_size)
	chip.add_theme_color_override("font_color", fg)
	chip.add_theme_color_override("font_disabled_color", fg)
	chip.tooltip_text = tip
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(6)
	sb.set_border_width_all(1)
	sb.bg_color = bg
	sb.border_color = border
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	for st in ["normal", "hover", "pressed", "disabled"]:
		chip.add_theme_stylebox_override(st, sb)
	chip.disabled = true
	chip.focus_mode = Control.FOCUS_NONE
	return chip


# R5：行为池 chips 渲染（点选模式下负向可点 → 用卡）
func _pool_refresh(right: Control) -> void:
	var s: Dictionary = Game.state
	if s.is_empty() or s.get("stats") == null:
		return
	var is_exam := str(s.get("phase")) == "exam"
	var pool: Array = s.get("exam", {}).get("pool", []) if is_exam else s.get("habitPool", [])
	if not pool is Array:
		pool = []
	var flow: FlowContainer = right.get_meta("pool_flow")
	for c in flow.get_children():
		c.queue_free()
	var lbl: Label = right.get_meta("pool_lbl")
	var picking: String = ""
	if Game.ui_flags.get("mindcard_pick"):
		picking = "mindcard"
	elif Game.ui_flags.get("sticker_pick"):
		picking = "sticker"
	(right.get_meta("pool_card") as Control).visible = picking != ""
	if pool.is_empty():
		lbl.text = "%s：空" % ("答题池" if is_exam else "习惯池")
		return
	lbl.text = "%s（%d/%d）%s" % ["答题池" if is_exam else "习惯池", pool.size(),
		Game.F.OUTER_SLOTS, "——点击要移除的负向行为 ✕" if picking != "" else ""]
	# B29b 单屏纪律：普通态封顶 8 枚 + 「+N」尾标（全量构成见 count 标签，无需逐枚铺开）；
	# 点选态（订正贴/吞噬卡）只列负向——保可点性同时天然收敛高度
	var shown: Array = []
	var tail := 0
	if picking != "":
		for inst in pool:
			if _pool_neg(str(inst.get("id"))):
				shown.append(inst)
	else:
		shown = pool.slice(0, 8)
		tail = pool.size() - shown.size()
	for inst in shown:
		var id := str(inst.get("id"))
		var neg := _pool_neg(id)
		var d: Dictionary = _pool_def(id)
		var chip := Button.new()
		chip.text = "%s %s" % [str(d.get("icon", "")), str(d.get("name", id))]
		chip.add_theme_font_size_override("font_size", 11)
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(6)
		sb.set_border_width_all(1)
		if neg:
			sb.bg_color = Color("f6e0dc")
			sb.border_color = Color("b83730")
			chip.add_theme_color_override("font_color", Color("8c2a24"))
		else:
			sb.bg_color = Color("e8f0e4")
			sb.border_color = Color("2b9367")
			chip.add_theme_color_override("font_color", Color("1e5b3f"))
		chip.add_theme_stylebox_override("normal", sb)
		chip.add_theme_stylebox_override("hover", sb)
		chip.add_theme_stylebox_override("pressed", sb)
		chip.add_theme_stylebox_override("disabled", sb)
		chip.tooltip_text = str(d.get("desc", ""))
		if picking != "" and neg and not s.get("settled"):
			var uid = inst.get("uid")
			var mode := picking
			var pid := id
			chip.pressed.connect(func():
				_on_consume_pick(mode, uid, pid))
		else:
			chip.disabled = true
		flow.add_child(chip)
	if tail > 0:
		var more := Button.new()
		more.text = "…+%d" % tail
		more.add_theme_font_size_override("font_size", 11)
		more.add_theme_color_override("font_color", Color("857c6d"))
		more.add_theme_color_override("font_disabled_color", Color("857c6d"))
		var msb := StyleBoxFlat.new()
		msb.set_corner_radius_all(6)
		msb.set_border_width_all(1)
		msb.bg_color = Color("f0ead9")
		msb.border_color = Color("c9c0aa")
		more.add_theme_stylebox_override("disabled", msb)
		more.disabled = true
		more.focus_mode = Control.FOCUS_NONE
		flow.add_child(more)


## 点选负向完成：用吞噬卡/订正贴后清模式（use_sticker 桥返回 bool，use_mindcard 返回 Dictionary）
func _on_consume_pick(mode: String, uid, removed_id: String) -> void:
	var ok := false
	if mode == "mindcard":
		var r: Dictionary = Game.use_mindcard(uid)
		ok = r.get("ok", false)
		if not ok:
			Game.stage_event.emit(str(r.get("error")), "bad")
	else:
		ok = Game.use_sticker(uid)
		if not ok:
			Game.stage_event.emit("使用订正贴失败", "bad")
	Game.ui_flags.mindcard_pick = false
	Game.ui_flags.sticker_pick = false
	if ok:
		var d: Dictionary = _pool_def(removed_id)
		var icon := "🌀" if mode == "mindcard" else "🩹"
		Game.stage_event.emit("%s 已移除「%s」%s" % [icon, str(d.get("icon", "")), str(d.get("name", ""))], "item")


# R5：消耗品使用条（对齐 web 按钮出现条件；结算后全禁用）
func _consume_refresh(right: Control) -> void:
	var s: Dictionary = Game.state
	if s.is_empty() or s.get("stats") == null:
		return
	var F = Game.F
	var hb: HBoxContainer = right.get_meta("consume_hb")
	for c in hb.get_children():
		c.queue_free()
	var cons: Dictionary = s.get("consumables", {})
	var phase := str(s.get("phase"))
	var settled: bool = true if s.get("settled") else false
	var is_exam := phase == "exam"
	var pool: Array = s.get("exam", {}).get("pool", []) if is_exam else s.get("habitPool", [])
	if not pool is Array:
		pool = []
	var neg_cnt := 0
	for inst in pool:
		if _pool_neg(str(inst.get("id"))):
			neg_cnt += 1
	# 锁定券（web lockBtn：daily 且有券 且未生效 未结算）
	if not is_exam and float(cons.get("lockticket", 0)) > 0 and not settled and not s.get("lockTicketActive"):
		var b1 := _button(hb, "🔒 锁定券 ×%d" % int(cons.get("lockticket", 0)), 12, Color("223b5e"), Color("f7f2e6"))
		b1.pressed.connect(func(): Game.use_lock_ticket())
	# 订正贴（有负向 且未结算）
	if float(cons.get("sticker", 0)) > 0 and neg_cnt > 0:
		var b2 := _button(hb, "🩹 订正贴 ×%d%s" % [int(cons.get("sticker", 0)), " ✕点负向" if Game.ui_flags.get("sticker_pick") else ""],
			12, Color("fbf0d4"), Color("25211a"))
		b2.disabled = settled
		b2.pressed.connect(func():
			Game.ui_flags.sticker_pick = not Game.ui_flags.sticker_pick
			Game.ui_flags.mindcard_pick = false
			if Game.ui_flags.sticker_pick:
				Game.stage_event.emit("🩹 点击池子里带 ✕ 的负向行为，用订正贴永久移除（再点按钮取消）", "info")
			_refresh())
	# 吞噬卡（有负向 且未结算）
	if float(cons.get("mindcard", 0)) > 0 and neg_cnt > 0:
		var b3 := _button(hb, "🌀 吞噬卡 ×%d%s" % [int(cons.get("mindcard", 0)), " ✕点负向" if Game.ui_flags.get("mindcard_pick") else ""],
			12, Color("fbf0d4"), Color("25211a"))
		b3.disabled = settled
		b3.pressed.connect(func():
			Game.ui_flags.mindcard_pick = not Game.ui_flags.mindcard_pick
			Game.ui_flags.sticker_pick = false
			if Game.ui_flags.mindcard_pick:
				Game.stage_event.emit("🌀 点击池子里带 ✕ 的负向行为，用心魔吞噬卡永久移除（再点按钮取消）", "info")
			_refresh())
	# 冲刺卡（考试中 且有券 未结算）
	if is_exam and float(cons.get("sprint", 0)) > 0 and not settled:
		var b4 := _button(hb, "🎯 冲刺卡 ×%d" % int(cons.get("sprint", 0)), 12, Color("b83730"), Color("fffdf8"))
		b4.pressed.connect(func(): _subject_pick_open("sprint", "🎯 考前冲刺卡：指定单科基础分 ×1.2（选科目）"))
	# 准备度冲刺（考试中 未用 准备度够 未结算——对齐 web sprintAvail）
	if is_exam and not settled and not s.get("examPrepUsed") and float(s.get("prep", 0)) >= F.PREP_SPRINT_COST:
		var b5 := _button(hb, "🎒 准备冲刺（%d 准备度）" % int(float(s.get("prep", 0))), 12, Color("b83730"), Color("fffdf8"))
		b5.pressed.connect(func(): _subject_pick_open("prep", "🎒 学习准备度冲刺：消耗 3 点，指定单科基础分 ×1.1（每场 1 次）"))
	# 谈心（有券 未结算）
	if float(cons.get("talk", 0)) > 0:
		var b6 := _button(hb, "💬 谈心 ×%d" % int(cons.get("talk", 0)), 12, Color("d2cdc0"), Color("25211a"))
		b6.disabled = settled
		b6.pressed.connect(func():
			var r: Dictionary = Game.use_talk()
			if r.get("ok"):
				Game.stage_event.emit("💬 家长会谈心：压力 -5，心情 +5", "item"))


# ---- 底部抽屉 ----
func _build_bottom(bottom: Control) -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.add_theme_constant_override("separation", 4)
	bottom.add_child(vb)
	# B27 随机落位制：无手牌 UI（行为由转盘随机落位）
	# B29 重排：左=经营动作（抽取/换课）｜右=导航（商城/方法）+ 操作（重摇）+ 主按钮（结算红 / 下一周绿）
	var hb := HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 10)
	vb.add_child(hb)
	var guide_btn := _button(hb, "📖 指南", 13, Color("344e72"), Color("f5efdd"))
	guide_btn.pressed.connect(func(): $RulesLayer.visible = not $RulesLayer.visible)
	var settle_btn := _button(hb, "结算本周", 15, Color("b83730"), Color("fffdf8"))
	settle_btn.pressed.connect(_on_settle)
	var next_btn := _button(hb, "下一周 →", 15, Color("2b9367"), Color("f7fff9"))
	next_btn.pressed.connect(_on_next)
	bottom.set_meta("settle_btn", settle_btn)
	bottom.set_meta("next_btn", next_btn)


## B27 随机落位制：无手牌 UI（行为由转盘随机落位；保留函数避免其他调用点报错）
func _hand_refresh(_bottom: Control) -> void:
	return


## R5：抽取按钮（免费次数在 UI 层扣——对齐 web case 'draw'；用尽走付费再抽）
func _on_draw_pressed() -> void:
	if board_lock:
		return
	var s: Dictionary = Game.state
	if s.get("settled"):
		Game.stage_event.emit("本周已结算，请进入下一周", "info")
		return
	var free_left := int(float(s.get("weeklyDraws", 0)))
	if free_left > 0:
		var r: Dictionary = Game.draw_behavior()
		if r.get("ok"):
			s.weeklyDraws = float(free_left) - 1.0
			Game.SV.save_run(s)
			Game.state_changed.emit()
			_board_spin_anim()
		elif r.get("needReplace"):
			Game.stage_event.emit(str(r.get("error")), "bad")
		else:
			Game.stage_event.emit(str(r.get("error")), "bad")
	else:
		var r2: Dictionary = Game.draw_behavior_paid()
		if r2.get("ok"):
			_board_spin_anim()
		elif r2.get("needReplace"):
			Game.stage_event.emit(str(r2.get("error")), "bad")
		else:
			Game.stage_event.emit(str(r2.get("error")), "bad")


func _on_settle() -> void:
	if board_lock:
		return
	if Game.settle_current_round():
		_sfx("chime")   # B33：结算钟音
	else:
		Game.stage_event.emit("本周已经结算过了", "info")


func _on_next() -> void:
	if board_lock:
		return
	if not Game.next_round():
		Game.stage_event.emit("请先结算本周", "info")
	else:
		_board_spin_anim()


# ---- 摇盘动画（R3 → B26 PC 版轮盘三段式）----
var board_lock := false

var reel_tracks: Array[VBoxContainer] = []
var reel_readout: Label
var reel_lever: Button

func _draw_reel_lever() -> void:
	var x := reel_lever.size.x * 0.5
	var y := 22.0 if not reel_lever.button_pressed and not board_lock else 39.0
	# V14 v4：像素风拉杆（评审改8）——方槽+矩形杆+块面球+墨牌字，弃光滑渐变
	reel_lever.draw_rect(Rect2(x - 7, 30, 14, 58), Color("191410"))
	reel_lever.draw_rect(Rect2(x - 5, 32, 10, 54), Color("352619"))
	reel_lever.draw_rect(Rect2(x - 6, y, 12, 96 - y), Color("191410"))
	reel_lever.draw_rect(Rect2(x - 4, y, 8, 94 - y), Color("c7a16b"))
	var rows := [[9.0, 0.0], [13.0, 3.0], [15.0, 6.0], [15.0, 9.0], [13.0, 12.0], [9.0, 15.0]]
	for r in rows:
		reel_lever.draw_rect(Rect2(x - r[0] / 2 - 2, y - 2 + r[1], r[0] + 4, 5), Color("53251c"))
	for r in rows:
		reel_lever.draw_rect(Rect2(x - r[0] / 2, y - 2 + r[1], r[0], 5), Color("b84d38"))
	reel_lever.draw_rect(Rect2(x - 5, y + 1, 4, 3), Color("e18961"))
	reel_lever.draw_rect(Rect2(x - 24, 104, 48, 22), Color("191410"))
	reel_lever.draw_rect(Rect2(x - 22, 106, 44, 18), Color("3d372d"))
	reel_lever.draw_string(get_theme_default_font(), Vector2(x - 22, 120), "重摇", HORIZONTAL_ALIGNMENT_CENTER, 44, 13, Color("e8c96a"))


func _on_reel_pulled() -> void:
	if board_lock:
		return
	var previous: Array = Game.state.get("board", []).duplicate(true)
	if Game.reroll():
		_board_spin_anim(previous)
	else:
		Game.stage_event.emit("当前无法重摇", "info")


func _board_spin_anim(previous: Array = []) -> void:
	if board_lock or not is_visible_in_tree():
		return
	# 盘面仍由引擎生成。临时滚带只复制显示数据。
	board_lock = true
	reel_lever.disabled = true
	reel_lever.queue_redraw()
	reel_readout.text = "滚轴转动中…"
	_sfx("spin", -8.0)
	var tween := create_tween().set_parallel(true)
	for column in range(5):
		var track := reel_tracks[column]
		var strip := Control.new()
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track.add_child(strip)
		strip.top_level = true
		strip.global_position = track.global_position
		strip.size = track.size
		# 使用独立裁切窗口，滚带不会盖到顶窗或剧场。
		strip.clip_contents = true
		var tape := Control.new()
		tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.add_child(tape)
		var height := track.size.y + 2.0
		for page in range(3):
			for row in range(5):
				var index := row * 5 + column
				var destination: Control = board_cells[index]
				var tile = BoardCellScript.new()
				tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
				tape.add_child(tile)
				tile.setup(index, previous[index] if page == 0 and previous.size() == 25 else _cell_data_now(index))
				tile.size = destination.size
				tile.position = Vector2(0, destination.position.y + height * page)
		var duration := 0.8 + column * 0.1
		tween.tween_property(tape, "position:y", -2.0 * height, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_callback(strip.queue_free).set_delay(duration)
	await tween.finished
	board_lock = false
	reel_lever.queue_redraw()
	_refresh()

# ---- 演出带（V14 v2：横贯全宽 TheaterBand 顶层——宽幅教室小剧场）----
func _build_stage_band(theater: Control) -> void:
	# B32：宽幅教室小剧场——长条演出带+流水卡退役，叙事职责并入此卡（满员教室背景+演出叠层）
	var band := PanelContainer.new()
	band.name = "StageBand"
	band.set_anchors_preset(Control.PRESET_FULL_RECT)
	# 纸白主卡（金顶线强调——全督导台的视觉主角）
	var band_sb := StyleBoxFlat.new()
	band_sb.bg_color = Color("f3e5c5")
	band_sb.border_color = Color("25211a")
	band_sb.border_width_top = 3
	band_sb.border_width_bottom = 2
	band_sb.border_width_left = 2
	band_sb.border_width_right = 2
	band_sb.set_corner_radius_all(10)
	band_sb.content_margin_left = 2
	band_sb.content_margin_right = 2
	band_sb.content_margin_top = 2
	band_sb.content_margin_bottom = 2
	band.add_theme_stylebox_override("panel", band_sb)
	theater.add_child(band)
	stage_band = band
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	band.add_child(vb)
	# 头行：🎬 课表计数 / 期末 + 周事件（_stage_head_refresh 写）
	var head := _label(vb, "", 12, Color("e4c385"))
	head.hide()
	# 宽幅舞台：满员教室背景（godot/assets/classroom_bg.png，B32 生图资产）+ 演出叠层
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(0, 118)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.clip_contents = true
	vb.add_child(stage)
	# V14 v4：干净宽幅教室条（i2i 去烤字产物 classroom_wide.png）——横幅/气泡改由演出层运行时叠
	if ResourceLoader.exists("res://assets/classroom_wide.png"):
		var bg := TextureRect.new()
		bg.texture = load("res://assets/classroom_wide.png")
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(bg)
		var warm := ColorRect.new()   # 轻压暗+暖色调，保证叠层可读
		warm.color = Color(0.55, 0.38, 0.15, 0.14)
		warm.set_anchors_preset(Control.PRESET_FULL_RECT)
		warm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(warm)
	var body := Control.new()   # 演出叠层（小人/飘字/感叹号/横幅挂这）——verify_ui_flow 依赖此 meta
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(body)
	# 底行旁白迁出：V14 v2 独立 NarrationBar 单行条（_build_narration）
	band.set_meta("head", head)
	band.set_meta("body", body)
	band.set_meta("playing", false)
	# 共享 Timer：R3 队列条 / R9 整场演出的收尾节拍
	# （超时 → 复位时长 + playing=false + 清队列文本 + stage_done 弹下一条；无面板淡出）
	var t := Timer.new()
	t.name = "Timer"
	t.wait_time = 2.5
	t.one_shot = true
	t.timeout.connect(func():
		var tm := stage_band.get_node("Timer") as Timer
		tm.wait_time = 2.5   # 复位（play_stage 曾为整场演出加长）
		stage_band.set_meta("playing", false)
		(narration_bar.get_meta("text") as Label).text = ""
		Game.stage_done())   # R3 演出队列：弹下一条（若有）
	band.add_child(t)
	# 点击跳过（web stage-skip）：常驻卡整面板可点
	band.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			_play_stage_stop())


# ---- V14 v2：单行旁白条（剧场底行迁出——纸白卡单行文本 + 点击跳过 tip）----
func _build_narration(narr: Control) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.14, 0.11, 0.88)   # V14 v4：深褐旁白条（评审改5，对齐重设计稿）
	sb.border_color = Color("191410")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	narr.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 10)
	narr.add_child(hb)
	var text := _label(hb, "（结算后出现重要事件）", 13, Color("f3eee2"))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var tip := _label(hb, "点击跳过", 11, Color("e8c96a"))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	narr.set_meta("text", text)
	narr.set_meta("tip", tip)
	narration_bar = narr


func _show_stage_event(text: String, tone: String) -> void:
	(narration_bar.get_meta("text") as Label).text = text   # V14 v2：旁白行迁 NarrationBar


# ---- R9 playStage（对齐 web app.js playStage L928-985）----
const STAGE_COURSE_ICONS := {"chinese": "📖", "math": "🔢", "english": "🔤", "pe": "⚽", "self": "📝"}
# V14 v2 剧场对话气泡台词池（概念图小剧场修饰）
const STAGE_BUBBLE_GOOD := ["这节课听懂了！", "笔记记满了……", "又进步一点。", "举手就被点名了！", "晨读完神清气爽～"]
const STAGE_BUBBLE_BAD := ["下次一定要努力……", "又走神了……", "憋不住想讲话", "作业还没写完啊……", "好想睡觉……"]
var _stage_play_id := 0   # 演出会话号：stop/重播递增，pending 拍据此丢弃


## 限时自清：Timer 挂件自己名下——queue_free 时子 Timer 一并销毁，
## 连接随之失效（无 lambda 捕获、无已释放实例回调风险）
func _auto_free_after(node: Control, delay: float) -> void:
	var t := Timer.new()
	t.wait_time = delay
	t.one_shot = true
	t.timeout.connect(node.queue_free)
	node.add_child(t)
	t.start()


func _play_stage(lines: Array) -> void:
	_play_stage_stop()   # 清上一场残留（playing=false + body 清场）
	var band := stage_band
	var body: Control = band.get_meta("body")
	var list: Array = []
	for l in lines:
		if l == null or not (l is Dictionary):
			continue
		var ty: String = str(l.get("type", ""))
		if ty == "" or ty == "info":
			continue
		list.append(l)
	var capped: Array = list.slice(0, 14)   # web cap 14 条
	if capped.is_empty():
		return
	_stage_play_id += 1
	var sid := _stage_play_id
	band.set_meta("playing", true)
	# 逐条 220ms 节拍生成（web i*220ms setTimeout）
	for i in range(capped.size()):
		var l: Dictionary = capped[i]
		var tm := get_tree().create_timer(0.22 * float(i))
		tm.timeout.connect(_spawn_stage_actor.bind(sid, l, i, body))
	# 横幅：事件优先，无则习惯（web 在原始 lines 里 find，非 capped）
	var banner_line = null
	for l in lines:
		if l is Dictionary and str(l.get("type", "")) == "event":
			banner_line = l
			break
	if banner_line == null:
		for l in lines:
			if l is Dictionary and str(l.get("type", "")) == "habit":
				banner_line = l
				break
	if banner_line != null:
		_spawn_stage_banner(banner_line, body)
	# 收尾接管 R3 Timer：超时回调统一做 stage_done + 淡出（wait_time 加长盖过整场演出）
	var t: Timer = band.get_node("Timer")
	t.stop()
	t.wait_time = 0.22 * float(capped.size()) + 2.0
	t.start()


func _play_stage_stop() -> void:
	_stage_play_id += 1   # 本会话所有 pending 拍全部作废
	var band := stage_band
	band.set_meta("playing", false)
	var body: Control = band.get_meta("body")
	for c in body.get_children():
		c.queue_free()
	(narration_bar.get_meta("text") as Label).text = ""   # R3 队列文本一并收（跳过 = 全清）
	var t: Timer = band.get_node("Timer")
	t.stop()
	t.wait_time = 2.5
	Game.stage_done()   # 释放 R3 busy（队列有下一条则立即弹）


## 单条演出：小人 actor（sub 小字上 + icon 下）+ mark 感叹号 + float 飘字（web 每条 DOM 三件）
func _spawn_stage_actor(sid: int, l: Dictionary, i: int, body: Control) -> void:
	var band := stage_band
	if not bool(band.get_meta("playing", false)) or sid != _stage_play_id:
		return   # stop 后 pending 拍丢弃
	var t: String = str(l.get("type", ""))
	var neg: bool = str(l.get("tone", "")) == "bad"
	var v_raw = l.get("value")
	var v: float = absf(float(v_raw)) if v_raw != null else 0.0
	# 横向落位（web：cellIdx%5*18+4+rand*4，否则 i%14*6.6+3；纯表现层随机）
	var x_pct := 0.0
	if l.get("cellIdx") != null:
		x_pct = float(int(l.get("cellIdx")) % 5) * 18.0 + 4.0 + randf() * 4.0
	else:
		x_pct = float(i % 14) * 6.6 + 3.0
	var x := x_pct / 100.0 * body.size.x
	# icon/sub 映射（逐字对齐 web if 链）
	var icon := "🧑‍🎓"
	var sub := ""
	if t == "course":
		icon = str(STAGE_COURSE_ICONS.get(str(l.get("subject", "")), "🏫"))
		if v > 0.0:
			sub = "+%.1f" % v
	elif t == "behavior":
		icon = "😿" if neg else "🧑‍🏫"
		var btxt := str(l.get("text", ""))
		var sp := btxt.find(" ")
		if sp >= 0:
			btxt = btxt.substr(sp + 1)
		sub = btxt.substr(0, 16)
	elif t == "method":
		icon = "🧭"
	elif t == "replace":
		icon = "🔄"
	elif t == "negative":
		icon = "💢"
	elif t == "habit":
		icon = "🌱"
	elif t == "stat":
		icon = "📊"
	elif t == "event":
		icon = "🎪"
	elif t == "prep":
		icon = "🎒"
	# 组装 actor（web：actor-sub 上、icon 下，贴底）
	var actor := VBoxContainer.new()
	var sub_lbl := Label.new()
	sub_lbl.text = sub
	sub_lbl.add_theme_font_size_override("font_size", 10)
	sub_lbl.add_theme_color_override("font_color", Color("5a5245"))
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.visible = sub != ""
	actor.add_child(sub_lbl)
	var icon_lbl := Label.new()
	icon_lbl.text = icon
	icon_lbl.add_theme_font_size_override("font_size", 22)
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	actor.add_child(icon_lbl)
	body.add_child(actor)
	actor.position = Vector2(x, body.size.y - 48.0)
	# mark 值分级（web stageMark：neg→💢 / v≥3→💥 / v≥2→‼️ / v≥1→❗），小人右上 1.4s 消失
	var mk := ""
	if neg:
		mk = "💢"
	elif v >= 3.0:
		mk = "💥"
	elif v >= 2.0:
		mk = "‼️"
	elif v >= 1.0:
		mk = "❗"
	if mk != "":
		var m := Label.new()
		m.text = mk
		m.add_theme_font_size_override("font_size", 16)
		body.add_child(m)
		m.position = Vector2(x + 14.0, body.size.y - 46.0)
		_auto_free_after(m, 1.4)
	# float 飘字（web：±值 / prep「1🎒」/ 其余「…」，bottom 44px 区，1.1s 上浮淡出）
	var fnum := "…"
	if v > 0.0:
		fnum = "%.1f" % v
	elif t == "prep":
		fnum = "1🎒"
	var fl := Label.new()
	fl.text = ("-" if neg else "+") + fnum
	fl.add_theme_font_size_override("font_size", 12)
	fl.add_theme_color_override("font_color", Color("b3403a") if neg else Color("2b7a56"))
	body.add_child(fl)
	fl.position = Vector2(x + 2.0, body.size.y - 64.0)
	var ftw := create_tween()
	ftw.tween_property(fl, "position:y", fl.position.y - 18.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	ftw.parallel().tween_property(fl, "modulate:a", 0.0, 1.1)
	_auto_free_after(fl, 1.1)
	# V14 v2 剧场对话气泡（概念图「下次一定要要好……」）：behavior/negative 拍 40% 概率，白底圆角墨边，小人头顶 1.8s
	if t == "behavior" or t == "negative":
		var pool := STAGE_BUBBLE_BAD if neg else STAGE_BUBBLE_GOOD
		if randf() < 0.4:
			var bub := Label.new()
			bub.text = str(pool[randi() % pool.size()])
			bub.add_theme_font_size_override("font_size", 11)
			bub.add_theme_color_override("font_color", Color("3a3428"))
			var bsb := StyleBoxFlat.new()
			bsb.bg_color = Color(1, 0.99, 0.96, 0.95)
			bsb.border_color = Color("6b6152")
			bsb.set_border_width_all(1)
			bsb.set_corner_radius_all(7)
			bsb.content_margin_left = 7
			bsb.content_margin_right = 7
			bsb.content_margin_top = 3
			bsb.content_margin_bottom = 3
			bub.add_theme_stylebox_override("normal", bsb)
			bub.mouse_filter = Control.MOUSE_FILTER_IGNORE
			body.add_child(bub)
			bub.reset_size()
			bub.position = Vector2(clampf(x - bub.size.x / 2.0, 2.0, body.size.x - bub.size.x - 2.0), body.size.y - 96.0)
			var btw := create_tween()
			btw.tween_interval(1.2)
			btw.tween_property(bub, "modulate:a", 0.0, 0.6)
			_auto_free_after(bub, 1.8)


## 事件/习惯横幅：顶部居中 2.8s 消失（web .stage-banner；bad 红色）
func _spawn_stage_banner(l: Dictionary, body: Control) -> void:
	var is_event: bool = str(l.get("type", "")) == "event"
	var bad: bool = is_event and str(l.get("tone", "")) == "bad"
	var b := Label.new()
	b.text = str(l.get("text", "")).substr(0, 44)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", Color("a03530") if bad else Color("8a5a12"))
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(b)
	b.size = Vector2(body.size.x, 20.0)
	b.position = Vector2(0.0, 2.0)
	_auto_free_after(b, 2.8)


## R9 头行刷新（对齐 web renderStageShell stage-head：左课表计数/期末作答，右周事件）
func _stage_head_refresh(s: Dictionary) -> void:
	var band := stage_band
	var head: Label = band.get_meta("head")
	var head_left := ""
	if str(s.get("phase")) == "exam":
		head_left = "📝 期末作答"
		if s.get("exam") is Dictionary:
			var ex0: Dictionary = s.exam
			head_left += " · 已答 %s 题 · 总分 %d/%d" % [str(int(ex0.get("answered", 0))), int(ex0.total), int(s.get("examFull", 0))]
	else:
		var counts := {}
		var wc = s.get("weekCourses")
		if wc is Array:
			for c in wc:
				var k := str(c)
				counts[k] = int(counts.get(k, 0)) + 1
		var parts: Array = []
		for k in counts:
			parts.append("%s×%d" % [str(Game.F.COURSES.get(k, {}).get("name", k)), int(counts[k])])
		head_left = "🗓️ " + (" ".join(parts) if not parts.is_empty() else "本周课表")
	var we: Dictionary = s.get("weekEvent") if s.get("weekEvent") is Dictionary else {}
	var head_right := ""
	if not we.is_empty():
		head_right = "%s %s" % [str(we.get("icon", "")), str(we.get("name", ""))]
	head.visible = str(s.get("phase")) == "exam"   # V14 v4：日常隐藏（净剧场），考试相位恢复答题进度行
	(head as Label).text = head_left + ("　｜　" + head_right if head_right != "" else "")


# ---- 序章覆盖层 ----
func _build_prologue(layer: Control) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.05, 0.04, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	# B29：序章构图——居中叙事卡（眉题/大标题/金分隔线/正文/右下主按钮）
	var card := PanelContainer.new()
	card.position = Vector2(360, 70)
	card.size = Vector2(560, 580)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(3)
	sb.border_color = Color("25211a")
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 26
	sb.content_margin_bottom = 22
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)
	var overline := _label(vb, "· 序　章 ·", 13, Color("e4c385"))
	overline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var title := _label(vb, "", 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var scene_lbl := _label(vb, "", 13, Color("857c6d"))
	scene_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rule := ColorRect.new()
	rule.color = Color("d4b95e")
	rule.custom_minimum_size = Vector2(0, 2)
	vb.add_child(rule)
	var beats := RichTextLabel.new()
	beats.bbcode_enabled = true
	beats.fit_content = false
	beats.scroll_active = true
	beats.custom_minimum_size = Vector2(0, 340)
	beats.add_theme_font_size_override("normal_font_size", 15)
	beats.add_theme_color_override("default_color", Color("3a352c"))
	vb.add_child(beats)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	vb.add_child(hb)
	var skip_btn := _button(hb, "跳过序章 ≫", 13, Color("f3eee2"), Color("25211a"))
	var adv_btn := _button(hb, "继续 ▸", 16, Color("b83730"), Color("fffdf8"))
	adv_btn.pressed.connect(Game.story_advance)
	skip_btn.pressed.connect(Game.story_skip)
	layer.set_meta("title", title)
	layer.set_meta("scene", scene_lbl)
	layer.set_meta("beats", beats)
	layer.set_meta("adv", adv_btn)


# ---- 选校页（result + stageAfter=school） ----
func _build_school(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = Color("25211a")
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	_label(vb, "🏫 升学选校", 22)
	_label(vb, "按总分与单科门槛报考；校风加成将影响下一学段", 12, Color("857c6d"))
	var sch_pad_top := Control.new()   # V14 v4：内容垂直居中
	sch_pad_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sch_pad_top)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	vb.add_child(list)
	layer.set_meta("list", list)
	var confirm_row := HBoxContainer.new()
	var sch_pad_bottom := Control.new()
	sch_pad_bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sch_pad_bottom)
	vb.add_child(confirm_row)
	var confirm_btn := _button(confirm_row, "确认报考 →", 15, Color("b83730"), Color("fffdf8"))
	confirm_btn.disabled = true
	layer.set_meta("confirm", confirm_btn)
	confirm_btn.pressed.connect(func():
		var pick = layer.get_meta("pick")
		if pick != null and Game.choose_school(str(pick)):
			layer.visible = false
			Game.finalize_stage()
			Game.start_next_run()
			Game.stage_event.emit("已选定学校，进入下一学段", "item"))

## B26：选校行 bonus 字典 → 可读校风串（如「 · 校风：压力 -5」「 · 校风：科目经验 数学课×1.12、物理课×1.12」）
func _bonus_readable(b: Dictionary) -> String:
	if b.is_empty():
		return ""
	var names := {
		"stress": "压力", "brain": "脑力", "mood": "心情", "stamina": "体力", "efficiency": "效率",
		"expMult": "经验", "spMult": "积分", "subjectExp": "科目经验", "statMult": "属性",
		"thinking": "思考", "global": "全局", "language": "语言", "special": "特长"}
	var parts: Array = []
	for k in b:
		var v = b[k]
		if v is Dictionary:
			var sub: Array = []
			for kk in v:
				sub.append("%s×%s" % [BoardCellScript.subject_name(str(kk)), str(v[kk])])
			parts.append("%s %s" % [str(names.get(k, str(k))), "、".join(sub)])
		else:
			parts.append("%s %s" % [str(names.get(k, str(k))), str(v)])
	return " · 校风：" + "，".join(parts)


func _school_refresh(layer: Control) -> void:
	var list: VBoxContainer = layer.get_meta("list")
	for c in list.get_children():
		c.queue_free()
	var opts: Array = Game.school_options()
	layer.set_meta("pick", null)
	var confirm_btn: Button = layer.get_meta("confirm")
	confirm_btn.disabled = true
	confirm_btn.text = "确认报考 →"
	for o in opts:
		var row := HBoxContainer.new()
		list.add_child(row)
		var bailed: bool = bool(o.get("bailed", false))   # B26：中考补考保底徽章镜像
		var bail_txt: String = "🛟 保底录取 · " if bailed else ""
		var tag := "✓ 达标" if o.eligible else "✗ 未达"
		var col := Color("2b9367") if o.eligible else Color("b83730")
		var bonus: Dictionary = o.get("bonus") if o.get("bonus") is Dictionary else {}
		var info := _label(row, "%s%s %s %s（需 %s 分 / 总分 %s）· %s%s" % [
			bail_txt, str(o.icon), str(o.name), tag, str(int(o.need)), str(int(o.total)), str(o.feature), _bonus_readable(bonus)], 13, col)
		info.custom_minimum_size = Vector2(880, 0)
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var btn_t: String = "🛟 保底报考" if bailed else "报考"
		var btn := _button(row, btn_t, 12, Color("223b5e"), Color("f7f2e6"))
		btn.disabled = not o.eligible
		btn.pressed.connect(func():
			layer.set_meta("pick", o.id)
			confirm_btn.disabled = false
			confirm_btn.text = "确认报考：%s →" % str(o.name))

# ---- 选科页（高二 trackChoose） ----
func _build_track(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = Color("25211a")
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)
	_label(vb, "🧭 高二选科 · 3+1+2", 22)
	_label(vb, "物/史二选一（首选）+ 再选两门；影响课表与高考计分；高二内可改 1 次（20 积分）", 12, Color("857c6d"))
	var trk_pad_top := Control.new()   # V14 v4：内容垂直居中
	trk_pad_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(trk_pad_top)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(grid)
	var icons := {"physics": "🧲 物理", "history": "🏛️ 历史", "chemistry": "⚗️ 化学", "politics": "⚖️ 政治", "biology": "🧬 生物", "geography": "🗺️ 地理"}
	var sel_store: Array = []
	layer.set_meta("sel", sel_store)
	for sid in ["physics", "history", "chemistry", "politics", "biology", "geography"]:
		var btn := _button(grid, str(icons[sid]), 15, Color("e7edf6"), Color("25211a"))
		btn.toggle_mode = true
		btn.pressed.connect(func():
			if btn.button_pressed:
				sel_store.append(sid)
			else:
				sel_store.erase(sid)
			_refresh_track_btns(layer))
	layer.set_meta("grid", grid)
	var trk_pad_bottom := Control.new()
	trk_pad_bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(trk_pad_bottom)
	var confirm_btn := _button(vb, "确认选科 →", 15, Color("b83730"), Color("fffdf8"))
	confirm_btn.pressed.connect(func():
		var r: Dictionary = Game.set_track((layer.get_meta("sel") as Array).duplicate())
		if r.ok:
			layer.visible = false
			Game.stage_event.emit("选科完成", "item")
		else:
			Game.stage_event.emit(str(r.get("error")), "bad"))
	layer.set_meta("confirm", confirm_btn)

func _refresh_track_btns(layer: Control) -> void:
	var sel: Array = layer.get_meta("sel")
	var confirm_btn: Button = layer.get_meta("confirm")
	var has_first := false
	for s in sel:
		if s == "physics" or s == "history":
			has_first = true
	confirm_btn.disabled = not (sel.size() == 3 and has_first)
	confirm_btn.text = "确认选科 →" if sel.size() == 3 else "已选 %d/3（须含物理或历史）" % sel.size()

# ---- 结局页（R7 对齐 web renderEndingPage：art 场景 / 六行统计 / 知识 chips / 毒舌台词 / 历世） ----
const ART_MAP := {
	"school_gate": "🏫", "sunshine": "☀️", "figure": "🧑‍🎓", "sys_bubble": "🤖",
	"arrow_up": "📈", "classroom": "🪟", "sunset": "🌇", "easel": "🎨", "field": "⚽",
	"plane": "✈️", "globe": "🌏", "office": "🏢", "trees": "🌳", "desk": "🖥️",
	"hell_gate": "👺", "dark": "🌑", "judge": "⚖️", "book": "📜", "gold_light": "✨",
}

func _build_ending(layer: Control) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.03, 0.9)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var card := PanelContainer.new()
	card.position = Vector2(190, 24)
	card.size = Vector2(900, 672)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = Color("b9831f")
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	card.add_child(vb)
	var icon_title := _label(vb, "", 24, Color("b9831f"))
	var cond_lbl := _label(vb, "", 12, Color("857c6d"))
	var art_lbl := _label(vb, "", 28)
	art_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var body := _label(vb, "", 14)
	body.custom_minimum_size = Vector2(840, 122)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sys_lbl := _label(vb, "", 13, Color("b83730"))
	var past_lbl := _label(vb, "", 13, Color("223b5e"))
	past_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# 六行统计：2×3 网格（对齐 web ending-stats 六行）
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 2)
	vb.add_child(grid)
	var stat_lbls: Array = []
	for i in range(6):
		stat_lbls.append(_label(grid, "", 13, Color("4b463c")))
	var know_lbl := _label(vb, "", 13, Color("223b5e"))
	var hist_lbl := _label(vb, "", 12, Color("857c6d"))
	var next_btn := _button(vb, "判官合上卷宗 · 开启下一世 →", 15, Color("b83730"), Color("fffdf8"))
	# R7：首次点击不立即开新世——先播 epilogue 尾声幕（beats 空则直通）
	next_btn.pressed.connect(_epilogue_start)
	layer.set_meta("icon_title", icon_title)
	layer.set_meta("cond", cond_lbl)
	layer.set_meta("art", art_lbl)
	layer.set_meta("body", body)
	layer.set_meta("sys", sys_lbl)
	layer.set_meta("past", past_lbl)
	layer.set_meta("stats", stat_lbls)
	layer.set_meta("know", know_lbl)
	layer.set_meta("hist", hist_lbl)


func _subj_name(s: String) -> String:
	var sub: Dictionary = Game.F.SUBJECTS.get(s, {})
	return str(sub.get("name", s)) if not sub.is_empty() else s


func _ending_refresh(layer: Control) -> void:
	var e: Dictionary = Game.last_ending()
	if e.is_empty():
		return
	var endings_list: Array = Game.meta.get("endings") if Game.meta.get("endings") is Array else []
	(layer.get_meta("icon_title") as Label).text = "%s %s（第 %d 世）" % [str(e.icon), str(e.name), endings_list.size()]
	(layer.get_meta("cond") as Label).text = "%s · 录取：%s" % [str(e.cond), str(e.uniName)]
	# art 场景行（web ART_MAP 同款 emoji 表）
	var art_arr: Array = e.art if e.art is Array else []
	var art_parts: Array = []
	for a in art_arr:
		art_parts.append(str(ART_MAP.get(str(a), "✨")))
	(layer.get_meta("art") as Label).text = "  ".join(art_parts)
	(layer.get_meta("body") as Label).text = str(e.text)
	# 毒舌行：渲染实际台词（对齐 web F.sysLine(e.sysLine, Math.random)），非原始 key
	(layer.get_meta("sys") as Label).text = "🤖 %s" % Game.F.sys_line(str(e.sysLine), Game.rng)
	(layer.get_meta("past") as Label).text = "与前世的对照：%s" % str(e.past)
	# 六行统计（顺序对齐 web：评分/学力/习惯/选科/负面/距满分）
	var track_arr: Array = e.track if e.track is Array else []
	var track_txt := "—"
	if not track_arr.is_empty():
		var tnames: Array = []
		for s in track_arr:
			tnames.append(_subj_name(str(s)))
		track_txt = "+".join(tnames)
	var stat_lines: Array = [
		"人生评分 %d/100" % int(e.lifeScore),
		"学力 %d" % int(e.academic),
		"习惯 %d 项" % int(e.habitN),
		"选科 %s" % track_txt,
		"负面残留 %d 项" % int(e.negN),
		"距满分 %d 分" % int(e.nextGap),
	]
	var stat_lbls: Array = layer.get_meta("stats")
	for i in range(6):
		(stat_lbls[i] as Label).text = str(stat_lines[i])
	# 知识 chips：exp>0 →「语 B+」（subject 首字 + 等级 key，对齐 web ending-know）
	var know: Array = e.knowledge if e.knowledge is Array else []
	var know_parts: Array = []
	for k in know:
		if k is Dictionary and float(k.get("exp", 0)) > 0:
			var kidx := int(float(k.get("idx", 0)))
			var lvl: Dictionary = Game.F.LEVELS[kidx] if kidx >= 0 and kidx < Game.F.LEVELS.size() else {}
			know_parts.append("%s %s" % [_subj_name(str(k.get("subject", ""))).substr(0, 1), str(lvl.get("key", ""))])
	(layer.get_meta("know") as Label).text = ("知识：" + "  ".join(know_parts)) if not know_parts.is_empty() else ""
	# 历世 chips（对齐 web ending-history：第 N 世 · name · score 分）
	var hist_parts: Array = []
	for h in endings_list.slice(-6):
		hist_parts.append("第 %d 世 · %s · %d 分" % [int(float(h.get("life", 1))), str(h.get("name", "")), int(float(h.get("score", 0)))])
	(layer.get_meta("hist") as Label).text = ("历世：\n" + "\n".join(hist_parts)) if not hist_parts.is_empty() else ""


# ---- R7 epilogue 尾声幕（结局确认 → 判官合卷 → 下一世预告；纯表现层零 rng） ----
var _ep_idx := 0
var _ep_tween: Tween = null


func _build_epilogue(layer: Control) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.035, 0.03, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	# 本世高光回放行（三件，渲染层从 ending 已有字段拼）
	var hl := _label(layer, "", 12, Color("8a7d63"))
	hl.position = Vector2(240, 288)
	hl.custom_minimum_size = Vector2(800, 0)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 中央 beat 文字（15px 居中，maxwidth 800 ≈ web 640 文字区）
	var beat := _label(layer, "", 15, Color("f7f2e6"))
	beat.position = Vector2(240, 320)
	beat.custom_minimum_size = Vector2(800, 0)
	beat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	beat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 底部提示 + 右上「跳过 »」
	var tip := _label(layer, "点击快进 · Esc 跳过", 11, Color("5f5544"))
	tip.position = Vector2(520, 672)
	var skip_btn := _button(layer, "跳过 »", 12, Color("2a251d"), Color("f7f2e6"))
	skip_btn.position = Vector2(1170, 14)
	skip_btn.pressed.connect(func(): _epilogue_end())
	# 点击层任意处：快速过（直接跳到末拍）
	layer.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			_epilogue_tap())
	layer.set_meta("hl", hl)
	layer.set_meta("beat", beat)


# ---- V11 R11-3 选择事件卡（一模卡；两选项确定性 fx） ----
func _build_choice_layer(layer: Control) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.035, 0.03, 0.72)   # V14 v4：压暗但保留现场
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var card := PanelContainer.new()   # V14 v4：事件弹层纸卡化（弃暗色墨盒）
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(12)
	sb.set_border_width_all(3)
	sb.border_color = Color("25211a")
	sb.set_content_margin_all(18)
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(560, 0)
	center.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)
	var title := _label(vb, "", 18, Color("25211a"))
	var tip := _label(vb, "", 13, Color("4b463c"))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(520, 0)
	var menu := VBoxContainer.new()
	menu.name = "ChoiceMenu"
	menu.add_theme_constant_override("separation", 8)
	vb.add_child(menu)
	layer.set_meta("title", title)
	layer.set_meta("tip", tip)
	layer.set_meta("menu", menu)   # V14 v4：菜单入卡内嵌套，get_node 直子查找改 meta


func _choice_show() -> void:
	var ev: Dictionary = Game.ui_flags.get("choice_pending") if Game.ui_flags.get("choice_pending") is Dictionary else {}
	if ev.is_empty():
		return
	var layer := $ChoiceLayer
	(layer.get_meta("title") as Label).text = str(ev.get("title", ""))
	(layer.get_meta("tip") as Label).text = str(ev.get("text", ""))
	var menu: Control = layer.get_meta("menu")
	for c in menu.get_children():
		c.queue_free()
	var y := 0.0
	for o in (ev.get("options") if ev.get("options") is Array else []):
		var oid := str(o.get("id"))
		# B33 修：对齐 web——按钮文案 = label + desc（此前误拼原始 fx 字典，玩家看到内部结构）
		var olabel := str(o.get("label", oid))
		var odesc := str(o.get("desc", ""))
		var btn := _button(menu, olabel if odesc == "" else "%s\n%s" % [olabel, odesc], 14, Color("efe3c4"), Color("25211a"))
		btn.custom_minimum_size = Vector2(0, 44)
		btn.pressed.connect(func(): _choice_pick(oid))
	layer.modulate.a = 1.0
	layer.visible = true


func _choice_pick(oid: String) -> void:
	Game.choose_option(oid)
	$ChoiceLayer.visible = false


# ---- V11 R10-2 「带什么回下一世」：3 科选 1 免修（×0.6），其余 ×0.3（零 rng 确定性） ----
func _build_keep_layer(layer: Control) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.035, 0.03, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var title := _label(layer, "带什么回下一世？", 18, Color("f7f2e6"))
	title.position = Vector2(440, 180)
	var tip := _label(layer, "选 1 科「免修」：经验保留 60%；其余科目经验 3 折跨世", 13, Color("8a7d63"))
	tip.position = Vector2(340, 240)
	tip.custom_minimum_size = Vector2(600, 0)
	var menu := Control.new()
	menu.name = "KeepMenu"
	menu.position = Vector2(440, 300)
	menu.custom_minimum_size = Vector2(400, 260)
	layer.add_child(menu)


func _keep_show() -> void:
	var layer := $KeepLayer
	var menu: Control = layer.get_node("KeepMenu")
	for c in menu.get_children():
		c.queue_free()
	var y := 0.0
	for c in Game.knowledge_keep_candidates():
		var sid := str(c.s)
		var btn := _button(menu, "%s · 当前 %.0f exp（免修保留 60%%）" % [_subj_name(sid), float(c.e)], 14, Color("2a251d"), Color("f7f2e6"))
		btn.position = Vector2(0, y)
		y += 56.0
		btn.pressed.connect(func(): _keep_pick(sid))
	var skip := _button(menu, "不选（全部 3 折）", 13, Color("1c1914"), Color("8a7d63"))
	skip.position = Vector2(0, y)
	skip.pressed.connect(func(): _keep_pick(null))
	y += 56.0
	# V12 R12-5：跨世遗产三选一（互斥，下一世生效；与知识免修并存）
	var legacy_title := _label(menu, "⚖️ 再选 1 件跨世遗产（互斥，下一世生效）：", 12, Color("8a7d63"))
	legacy_title.position = Vector2(0, y)
	y += 34.0
	for lg in [["bond", "💌 关系记忆（羁绊 +2）"], ["method", "📕 初始方法（错题本 Lv1）"], ["era", "🕰 年代线索（积分 +30）"]]:
		var lg_btn := _button(menu, str(lg[1]), 13, Color("2a251d"), Color("f7f2e6"))
		lg_btn.position = Vector2(0, y)
		y += 44.0
		var lid := str(lg[0])
		lg_btn.pressed.connect(func(): _legacy_pick(lid))
	layer.modulate.a = 1.0
	layer.visible = true


func _legacy_pick(legacy_id: String) -> void:
	Game.choose_legacy(legacy_id)
	Game.sys_line_shown.emit("🎁 遗产已封存（下一世生效）")


func _keep_pick(keep_id) -> void:
	Game.choose_knowledge_carry(keep_id)
	$KeepLayer.visible = false
	_epilogue_next_life()


func _epilogue_start() -> void:
	var beats: Array = Game.epilogue_beats()
	if beats.is_empty():
		_keep_show()   # 老档无 epilogue 数据：直通选择
		return
	_ep_idx = 0
	var layer := $EpilogueLayer
	(layer.get_meta("hl") as Label).text = _epilogue_highlights()
	layer.modulate.a = 1.0
	layer.visible = true
	_epilogue_beat_show(0, false)


func _epilogue_beat_show(i: int, fast: bool) -> void:
	var beats: Array = Game.epilogue_beats()
	if beats.is_empty():
		return
	_ep_idx = i
	var beat: Label = $EpilogueLayer.get_meta("beat")
	beat.modulate.a = 0.0
	beat.text = str(beats[i])
	if _ep_tween:
		_ep_tween.kill()
	_ep_tween = create_tween()
	var fade_in := 0.2 if fast else 0.6   # 每拍淡入 600ms（快进 200ms）
	var hold := 0.45 if fast else 1.4      # 停 1400ms
	_ep_tween.tween_property(beat, "modulate:a", 1.0, fade_in)
	_ep_tween.tween_interval(hold)
	if i + 1 < beats.size():
		_ep_tween.tween_callback(func(): _epilogue_beat_show(i + 1, fast))
	else:
		_ep_tween.tween_interval(0.8)      # 末拍后 800ms 淡出
		_ep_tween.tween_callback(func(): _epilogue_end())


func _epilogue_tap() -> void:
	if not $EpilogueLayer.visible:
		return
	var beats: Array = Game.epilogue_beats()
	if _ep_idx >= beats.size() - 1:
		_epilogue_end()
	else:
		_epilogue_beat_show(beats.size() - 1, true)   # 快速过：直接跳到末拍


func _epilogue_end() -> void:
	if not $EpilogueLayer.visible:
		return
	if _ep_tween:
		_ep_tween.kill()
		_ep_tween = null
	var layer := $EpilogueLayer
	var tw := create_tween()
	tw.tween_property(layer, "modulate:a", 0.0, 0.4)   # 层 0.4s 淡出
	tw.tween_callback(func():
		layer.visible = false
		layer.modulate.a = 1.0
		_keep_show())


func _epilogue_next_life() -> void:
	$EndingLayer.visible = false
	Game.start_next_life()


## 本世三件高光（录取/选科/最强科，对齐 web epilogueHighlights；零 rng 固定拼法）
func _epilogue_highlights() -> String:
	var e: Dictionary = Game.last_ending()
	if e.is_empty():
		return ""
	var hl: Array = []
	var uni := str(e.get("uniName", "—"))
	if uni != "—" and uni != "":
		hl.append("录取 " + uni)
	var track_arr: Array = e.track if e.track is Array else []
	if not track_arr.is_empty():
		var tnames: Array = []
		for s in track_arr:
			tnames.append(_subj_name(str(s)))
		hl.append("选科 " + "+".join(tnames))
	var know: Array = e.knowledge if e.knowledge is Array else []
	var best: Dictionary = {}
	for k in know:
		if k is Dictionary and float(k.get("exp", 0)) > 0:
			if best.is_empty() or float(k.get("idx", 0)) > float(best.get("idx", 0)):
				best = k
	if not best.is_empty():
		var lvl: Dictionary = Game.F.LEVELS[int(float(best.get("idx", 0)))]
		hl.append("%s %s" % [_subj_name(str(best.get("subject", ""))), str(lvl.get("key", ""))])
	return ("本世 · " + " · ".join(hl)) if not hl.is_empty() else ""


func _unhandled_input(event: InputEvent) -> void:
	# B26 PC 键盘：F11 全屏 / 尾声幕快进 / Esc 依层关闭弹层 / Space·Enter 触发主按钮
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key: int = (event as InputEventKey).keycode
	# F11 全屏切换（任何时刻）
	if key == KEY_F11:
		var w := get_window()
		if w.mode == Window.MODE_FULLSCREEN:
			w.mode = Window.MODE_WINDOWED
		else:
			w.mode = Window.MODE_FULLSCREEN
		get_viewport().set_input_as_handled()
		return
	# 尾声幕：保留既有 Esc 直通；Space/Enter 快进（跳末拍）
	if $EpilogueLayer.visible:
		if key == KEY_ESCAPE:
			_epilogue_end()
			get_viewport().set_input_as_handled()
		elif key == KEY_SPACE or key == KEY_ENTER:
			_epilogue_tap()
			get_viewport().set_input_as_handled()
		return
	# 弹层优先：Esc 依层关闭（KeepLayer 除外——无重开入口，Esc 关掉会卡死跨世流程）
	# ChoiceLayer 关闭后由 _refresh 的 choice_pending 分支复开，安全
	for layer_name in ["ShopLayer", "BagLayer", "MethodsLayer", "ChoiceLayer", "ResultLayer", "SchoolLayer", "TrackLayer", "RulesLayer"]:
		var layer: Control = get_node_or_null(NodePath(layer_name))
		if layer != null and layer.visible:
			if key == KEY_ESCAPE:
				if layer_name == "ShopLayer":
					Game.shop_toggle(false)   # 走商城关闭按钮的现有路径（清 state.shop）
				layer.visible = false
				get_viewport().set_input_as_handled()
			return
	# 主按钮：Space/Enter 触发结算/推进（settle 优先，未结算时结算；已结算时推进）
	if key == KEY_SPACE or key == KEY_ENTER:
		var settle_b: Button = bottom_btn(_zone("BottomDock"), "settle_btn")
		var next_b: Button = bottom_btn(_zone("BottomDock"), "next_btn")
		if not settle_b.disabled:
			settle_b.pressed.emit()
			get_viewport().set_input_as_handled()
		elif not next_b.disabled:
			next_b.pressed.emit()
			get_viewport().set_input_as_handled()

# ---- 学段报告页（result 确认） ----
## examType 内部 key → 中文标签（数据源 bundle.js schedule.exam label；makeup 为引擎补考）
func _exam_type_label(t: String) -> String:
	match t:
		"midterm": return "期中考试"
		"final": return "期末考试"
		"zhongkao": return "中考"
		"gaokao": return "高考"
		"placement": return "分班考"
		"makeup": return "补考"
		_: return "学段结算" if t == "" else t

func _build_result(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = Color("25211a")
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	var res_pad_top := Control.new()   # V14 v4：报告内容垂直居中，CTA 沉底
	res_pad_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(res_pad_top)
	var title := _label(vb, "", 22)
	var detail := _label(vb, "", 14, Color("4b463c"))
	detail.custom_minimum_size = Vector2(1000, 0)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var res_pad_bottom := Control.new()
	res_pad_bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(res_pad_bottom)
	var after_btn := _button(vb, "继续 →", 16, Color("b83730"), Color("fffdf8"))
	layer.set_meta("title", title)
	layer.set_meta("detail", detail)
	layer.set_meta("after", after_btn)
	layer.set_meta("after_kind", "normal")
	after_btn.pressed.connect(func():
		# V11 R11-3：补考制路由（rank 0 → 补考 / 高考补考败 → 复读或专科）
		var kind: String = str(layer.get_meta("after_kind", "normal"))
		if kind == "makeup-offer":
			Game.start_makeup()
			return
		if kind == "gaokao-fail":
			_gaokao_fail_dialog(layer)
			return
		layer.visible = false
		var after: String = Game.finalize_stage()
		if after == "ending":
			_ending_refresh($EndingLayer)
			$EndingLayer.visible = true
		elif after == "school":
			_school_refresh($SchoolLayer)
			$SchoolLayer.visible = true
		else:
			Game.start_next_run()
		Game.state_changed.emit())

func _result_refresh(layer: Control) -> void:
	var s: Dictionary = Game.state
	var r: Dictionary = s.get("result") if s.get("result") is Dictionary else {}
	if r.is_empty():
		return
	(layer.get_meta("title") as Label).text = "%s · %s" % [_exam_type_label(str(r.get("examType", ""))), str(r.tier.name)]
	var lines: Array = []
	if r.get("scores") is Dictionary:
		var parts: Array = []
		for k in r.scores:
			parts.append("%s %d" % [BoardCellScript.subject_name(str(k)).substr(0, 1), int(r.scores[k])])
		lines.append("总分 %s / %s（%s）" % [str(r.get("total")), str(int(r.get("full"))), " · ".join(parts)])
	if r.get("knowledge") is Dictionary:
		var lv_parts: Array = []
		for k in r.knowledge:
			lv_parts.append("%s%s" % [BoardCellScript.subject_name(str(k)).substr(0, 1), str(r.knowledge[k].key)])
		lines.append("知识等级：" + " ".join(lv_parts))
	var habits_n: int = (r.get("habits") as Array).size() if r.get("habits") is Array else 0
	lines.append("思考 %s · 逻辑 %s · 习惯 %d 项" % [str(r.get("thinking", 0)), str(r.get("logic", 0)), habits_n])
	var nt = r.get("nextTier")
	if nt is Dictionary and nt.get("tier") is Dictionary:
		lines.append("距「%s」：%s" % [str(nt.tier.name), "；".join(nt.gaps)])
	(layer.get_meta("detail") as Label).text = "\n".join(lines)
	var after_btn: Button = layer.get_meta("after")
	# V11 R11-3 补考制：rank 0 按钮分流（补考 → 保底选校 → 高考复读/专科 → 原留级）
	var r0: Dictionary = s.get("result") if s.get("result") is Dictionary else {}
	var t0: Dictionary = r0.get("tier") if r0.get("tier") is Dictionary else {}
	var is_pass: bool = float(t0.get("rank", 1.0)) > 0.0
	var is_makeup: bool = str(r0.get("examType", "")) == "makeup"
	var kind := "normal"
	if str(s.get("stageAfter")) == "school":
		after_btn.text = "进入选校 →"
	elif str(s.get("stageAfter")) == "ending":
		after_btn.text = "查看人生结局 →"
	elif not is_pass and not is_makeup and r0.has("scores"):
		after_btn.text = "📝 申请补考（1 回合，及格线 -10%）→"
		kind = "makeup-offer"
	elif not is_pass and is_makeup and str(s.get("stageAfter")) == "school":
		after_btn.text = "🏫 保底录取 · 进入选校 →"
	elif not is_pass and is_makeup and str(s.get("stageAfter")) == "ending":
		after_btn.text = "高考补考未过：复读 / 专科 →"
		kind = "gaokao-fail"
	else:
		after_btn.text = "系统重启：开启下一学段 →"
	layer.set_meta("after_kind", kind)


# ---- V11 R11-3：高考补考未过 → 复读/专科 二选 ----
func _gaokao_fail_dialog(layer: Control) -> void:
	var dlg := AcceptDialog.new()
	dlg.title = "高考补考未过"
	dlg.dialog_text = "「接受专科」进入保底专科结局；「复读」重开高三后段（日常 3 周 + 高考，知识与习惯全保留），两者都不计入留级。"
	dlg.ok_button_text = "接受专科结局"
	dlg.add_button("复读高三后段", true, "retry")
	dlg.confirmed.connect(func():
		dlg.queue_free()
		layer.visible = false
		var after: String = Game.finalize_stage()
		if after == "ending":
			_ending_refresh($EndingLayer)
			$EndingLayer.visible = true
		Game.state_changed.emit())
	dlg.custom_action.connect(func(action: String):
		if action == "retry":
			dlg.queue_free()
			layer.visible = false
			Game.gaokao_retry())
	layer.add_child(dlg)
	dlg.popup_centered()


# ---- 方法佩戴面板（R5，对齐 web open-methods 弹窗）----
func _build_methods(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = Color("25211a")
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 24)
	vb.add_child(head)
	_label(head, "🧭 方法 · 习惯", 22)
	var slots_lbl := _label(head, "", 14, Color("e4c385"))
	slots_lbl.size_flags_horizontal = Control.SIZE_SHRINK_END
	_label(vb, "方法位于盘外技能树：满足组合条件自动解锁；佩戴后进入四角获得盘内倍率，未佩戴只保留盘外小加成。", 12, Color("857c6d"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var foot := HBoxContainer.new()
	# B29c：习惯栏并入方法弹层（此前习惯只有顶栏计数与演出，无集中查看处）
	var habit_card := PanelContainer.new()
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color("faf6ea")
	hsb.border_color = Color("ddd3bd")
	hsb.set_border_width_all(1)
	hsb.set_corner_radius_all(9)
	hsb.content_margin_left = 10
	hsb.content_margin_right = 10
	hsb.content_margin_top = 5
	hsb.content_margin_bottom = 6
	habit_card.add_theme_stylebox_override("panel", hsb)
	vb.add_child(habit_card)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 4)
	habit_card.add_child(hv)
	var habit_head := _label(hv, "💡 习惯栏", 12, Color("e4c385"))
	var habit_flow := FlowContainer.new()
	habit_flow.add_theme_constant_override("h_separation", 4)
	habit_flow.add_theme_constant_override("v_separation", 4)
	hv.add_child(habit_flow)
	layer.set_meta("habit_head", habit_head)
	layer.set_meta("habit_flow", habit_flow)
	vb.add_child(foot)
	var close_btn := _button(foot, "✕ 关闭", 14, Color("b83730"), Color("fffdf8"))
	close_btn.pressed.connect(func():
		layer.visible = false)
	layer.set_meta("slots_lbl", slots_lbl)
	layer.set_meta("list", list)


func _methods_refresh(layer: Control) -> void:
	var F = Game.F
	var meta: Dictionary = Game.meta
	var owned: Array = meta.get("methods", [])
	var equipped: Array = meta.get("equippedMethods", []) if meta.get("equippedMethods") is Array else []
	var slots: int = int(meta.get("equipSlots", 2))
	(layer.get_meta("slots_lbl") as Label).text = "已解锁 %d/%d · 佩戴槽 %d/%d" % [
		owned.size(), F.METHOD_ORDER.size(), equipped.size(), slots]
	var list: VBoxContainer = layer.get_meta("list")
	for c in list.get_children():
		c.queue_free()
	for id in F.METHOD_ORDER:
		list.add_child(_method_row(layer, str(id), owned, equipped, slots))
	# B29c 习惯栏：已点亮 + 负面固化 chips（悬停看描述与期末效果）
	var habit_head: Label = layer.get_meta("habit_head")
	var habit_flow: FlowContainer = layer.get_meta("habit_flow")
	for c in habit_flow.get_children():
		c.queue_free()
	var habits: Array = Game.state.get("habits", []) if Game.state.get("habits") is Array else []
	var negs: Array = Game.state.get("negativeHabits", []) if Game.state.get("negativeHabits") is Array else []
	habit_head.text = "💡 习惯栏（已点亮 %d · 负面固化 %d）" % [habits.size(), negs.size()]
	for hid in habits:
		habit_flow.add_child(_habit_chip(str(hid), true))
	for nid in negs:
		habit_flow.add_child(_habit_chip(str(nid), false))
	if habits.is_empty() and negs.is_empty():
		_label(habit_flow, "（还没有习惯——外圈行为与课时相邻积累点亮）", 12, Color("857c6d"))


## 习惯 chip（对齐池子 chips 样式；正向绿/负向红，悬停出描述）
func _habit_chip(id: String, positive: bool) -> Control:
	var F = Game.F
	var d: Dictionary = (F.HABITS if positive else F.NEG_HABITS).get(id, {})
	var chip := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(6)
	sb.set_border_width_all(1)
	sb.bg_color = Color("e8f0e4") if positive else Color("f6e0dc")
	sb.border_color = Color("2b9367") if positive else Color("b83730")
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	chip.add_theme_stylebox_override("panel", sb)
	_label(chip, "%s %s" % [str(d.get("icon", "")), str(d.get("name", id))], 12,
		Color("1e5b3f") if positive else Color("8c2a24"))
	var tip := str(d.get("desc", ""))
	var exam := str(d.get("examDesc", ""))
	if exam != "":
		tip += "　期末：" + exam
	chip.tooltip_text = tip
	return chip


## 单张方法卡行（对齐 web renderMethodsConfigModal：锁定显解锁条件；佩戴中加色标）
func _method_row(layer: Control, id: String, owned: Array, equipped: Array, slots: int) -> Control:
	var F = Game.F
	var m: Dictionary = F.METHODS.get(id, {})
	if m.is_empty():
		return PanelContainer.new()
	var row := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	var worn: bool = equipped.has(id)
	var cur = null
	for x in owned:
		if str(x.get("id")) == id:
			cur = x
			break
	if cur == null:
		sb.bg_color = Color("ece8e0")
	else:
		sb.bg_color = Color("e8f0e4") if worn else Color("fffdf8")
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = Color("2b9367") if worn else Color("d2cdc0")
	row.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	row.add_child(hb)
	var mtex := _icon_tex("methods", id)   # V14 v9：方法像素图标
	if mtex != null:
		var mtr := TextureRect.new()
		mtr.texture = mtex
		mtr.custom_minimum_size = Vector2(30, 30)
		mtr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mtr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hb.add_child(mtr)
	else:
		var icon := _label(hb, str(m.get("icon", "")), 22)
		icon.custom_minimum_size = Vector2(34, 0)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(mid)
	# B29c 修：cur==null（未解锁）时旧代码直接 cur.get → Nil 报错整行渲染中断（老 bug，全锁列表首次开出必炸）
	var lv_txt: String = "1" if cur == null else str(int(float(cur.get("lv", 1))))
	var name_txt: String = "%s Lv%s%s" % [str(m.get("name", id)), lv_txt, "  ●佩戴中" if worn else " 🔒" if cur == null else ""]
	var name_col := Color("25211a") if cur != null else Color("857c6d")
	_label(mid, name_txt, 15, name_col)
	if cur == null:
		var cond: Dictionary = F.METHOD_UNLOCK.get(id, {})
		_label(mid, str(cond.get("desc", "尚未解锁")), 12, Color("857c6d"))
		var c: Dictionary = Game.meta.get("counters", {})
		var prog_txt: String = ""
		if id == "mindmap":
			prog_txt = "数学思考 %d/30" % int(float(c.get("mathThink", 0)))
		elif id == "pomodoro":
			prog_txt = "连续平静周 %d/3" % int(float(c.get("calmStreak", 0)))
		elif id == "contest":
			prog_txt = "佩戴竞赛结算周 %d/2" % int(float(c.get("contestEvents", 0)))
		else:
			prog_txt = "晨读落位 %d/6" % int(float(c.get("morningPlaced", 0)))
		_label(mid, prog_txt, 11, Color("e4c385"))
	else:
		var prog_txt2: String = "满级" if float(cur.get("lv")) >= float(m.get("maxLv", 3)) else "顿悟进度 %d/%d" % [int(float(cur.get("progress", 0))), int(F.method_up_need(float(cur.get("lv", 1))))]
		_label(mid, "%s · 佩戴考试效果随等级提升" % [str(m.get("desc", ""))], 12, Color("4b463c"))
		_label(mid, prog_txt2, 11, Color("e4c385"))
	var btn := _button(hb, "", 12,
		Color("2b9367") if worn else Color("223b5e"),
		Color("f7fff9") if worn else Color("f7f2e6"))
	btn.custom_minimum_size = Vector2(90, 34)
	if cur == null:
		btn.disabled = true
		btn.text = "未解锁"
	elif worn:
		btn.text = "卸下"
	elif equipped.size() >= slots:
		btn.disabled = true
		btn.text = "槽已满"
	else:
		btn.text = "佩戴"
	var mid_id := id
	if not btn.disabled:
		btn.pressed.connect(func():
			var err: String = Game.toggle_equip(mid_id)
			if err != "":
				Game.stage_event.emit(err, "bad")
			_methods_refresh(layer))
	return row


# ---- 科目选取层（R5：冲刺卡/准备冲刺共用，对齐 web exam 左栏三科按钮）----
# ---- 规则与系统说明（B33 上线收口：web 规则页镜像精简版；数据表从引擎表直读，零硬编码数值） ----
func _rules_section(vb: VBoxContainer, title: String) -> VBoxContainer:
	var h := _label(vb, title, 15, Color("b83730"))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 3)
	vb.add_child(body)
	return body


func _rules_row(parent: Control, txt: String) -> void:
	var l := _label(parent, txt, 12, Color("3a352c"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(0, 0)


func _rules_table(parent: Control, rows: Array) -> void:
	for r in rows:
		_rules_row(parent, "%s　%s" % [str(r[0]), str(r[1])])


func _build_rules(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = Color("25211a")
	sb.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	_label(head, "📖 规则与系统说明", 20)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var close_btn := _button(head, "✕ 关闭", 14, Color("b83730"), Color("fffdf8"))
	close_btn.pressed.connect(func(): layer.visible = false)
	_label(vb, "《重开人生：转盘逆袭》PC 版 1.0 · 初一到高三 5 学段 · 每世约 12–15 分钟 · 13 种结局 · 学段资产跨世继承", 12, Color("857c6d"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)

	var F = Game.F
	# 一、核心循环
	var s1 := _rules_section(body, "一、核心循环")
	_rules_row(s1, "序章 → 5 学段（初一/初二三/高一/高二/高三）日常周 → 期中期末考试 → 升学选校 → 高考 → 结局（13 种）→ 尾声 → 下一世。每周：转盘随机落位（右侧拉杆可重摇）→ 经营（定向抽取/消耗品/背包/任务/商城）→ 结算本周 → 下一周。")
	# 二、周回合
	var s2 := _rules_section(body, "二、周回合与转盘")
	_rules_row(s2, "5×5 全盘随机落位：课时 / 玩耍 / 行为 / 答题混排，每周一摇；右侧拉杆 = 重摇（每周 1 次免费，可消耗重摇券/积分）。定向抽取每周 1 次免费、20 积分可再抽；周事件 35% 正面；系统任务每周 1 单（警告任务拒绝 → 效率 -10）。结算后盘面逐格连锁演出，收益见顶部结果窗，旁白见右下小剧场。")
	# 三、结算
	var s3 := _rules_section(body, "三、结算与阈值")
	_rules_row(s3, "课时经验 = 基础 × 行为等效 × 属性修正 × 方法倍率 × 习惯倍率 × 事件修正。体力<30 疲惫（行为 ×0.7）、脑力<30 脑雾（经验 ×0.7）、压力>85 崩溃（思考减半）、心情<30 厌学。结算产出经验/积分/思考/属性，逐格数字见盘面飘字。")
	# 四、行为邻接表
	var s4 := _rules_section(body, "四、行为（随机落位 · 邻接课时生效）")
	_rules_row(s4, "行为由转盘随机落位；结算时行为效果作用于相邻课时格——每邻接 1 格课时生效一次、多格叠加；负向行为落位即纠缠累积。")
	var brows: Array = []
	for bid in F.BEHAVIORS:
		var bd: Dictionary = F.BEHAVIORS[bid]
		brows.append(["%s %s" % [str(bd.get("icon", "")), str(bd.get("name", bid))], str(bd.get("desc", ""))])
	_rules_table(s4, brows)
	# 五、背包
	var s5 := _rules_section(body, "五、背包（装备常驻 · 可摆放）")
	_rules_row(s5, "装备购买/获得后常驻生效（V14 起无需触出口行）；背包网格支持摆放/旋转/双击取回；同类最多 2 件；背包扩容在商城购买。")
	var grous: Array = []
	for gid in F.BAG_EQUIPS:
		var gd: Dictionary = F.BAG_EQUIPS[gid]
		grous.append(["%s %s（%d×%d · %d 积分）" % [str(gd.get("icon", "")), str(gd.get("name", gid)), int(float(gd.get("w", 1))), int(float(gd.get("h", 1))), int(float(gd.get("price", 0)))], str(gd.get("desc", ""))])
	_rules_table(s5, grous)
	# 六、习惯
	var s6 := _rules_section(body, "六、习惯（自动点亮 · 跨周跨学段）")
	_rules_row(s6, "正向行为每落位 +1 点（单周每行为最多 3 点），满 4 点自动点亮；负向行为落位纠缠 +1。通用习惯：时间管理（锁定/重摇类操作）、错题复盘（课表含自习）、运动习惯（体育运动格）。")
	var hab_rows: Array = []
	for hid in F.HABITS:
		var hd: Dictionary = F.HABITS[hid]
		var exam := str(hd.get("examDesc", ""))
		hab_rows.append(["%s %s" % [str(hd.get("icon", "")), str(hd.get("name", hid))], str(hd.get("desc", "")) + (("　期末：" + exam) if exam != "" else "")])
	_rules_table(s6, hab_rows)
	# 七、负面
	var s7 := _rules_section(body, "七、负面系统（固化 · 阈值 · 根治）")
	_rules_row(s7, "负向行为落位纠缠累计满 4 点固化；订正贴/错题本移除来源行为且池中清空时解除固化并转化为思考 +2。")
	var neg_rows: Array = []
	for nid in F.NEG_HABIT_ORDER:
		var nd: Dictionary = F.NEG_HABITS.get(nid, {})
		neg_rows.append(["%s %s" % [str(nd.get("icon", "")), str(nd.get("name", nid))], str(nd.get("desc", ""))])
	_rules_table(s7, neg_rows)
	# 八、方法
	var s8 := _rules_section(body, "八、学习方法（组合解锁 · 佩戴全局生效）")
	_rules_row(s8, "满足组合条件自动解锁；佩戴后全局生效（V14 起无需四角落位）；条件再达成攒顿悟进度升级。")
	var mrows: Array = []
	for mid in F.METHOD_ORDER:
		var md: Dictionary = F.METHODS.get(mid, {})
		var ud: Dictionary = F.METHOD_UNLOCK.get(mid, {})
		mrows.append(["%s %s" % [str(md.get("icon", "")), str(md.get("name", mid))], str(ud.get("desc", "初始解锁")) + "　" + str(md.get("desc", ""))])
	_rules_table(s8, mrows)
	# 九、考试
	var s9 := _rules_section(body, "九、期末考试与录取")
	_rules_row(s9, "语数英各 1000 分；单题得分 = 基础 × 冲刺 × 等级系数 × 思考 × 属性修正 × 佩戴方法 × 习惯 × 邻接答题牌。答题牌与题目相邻才提供加成；考前冲刺耗 3 准备度指定单科 ×1.1（每场 1 次）。准备度每周「无负向落位 + 压力≤50 + 心情≥50」+1，上限 20，跨学段继承。")
	# 十、跨世与结局
	var s10 := _rules_section(body, "十、跨世继承与结局")
	_rules_row(s10, "学段结算继承：属性偏移/思考/知识等级/习惯/方法/背包/准备度。13 种结局（含隐藏）由最终学历、最强科、习惯数、心态等推导；结局后「带什么回下一世」三科选一免修。")
	# 键盘
	var s11 := _rules_section(body, "键盘操作")
	_rules_row(s11, "F11 全屏 ｜ 空格·回车 = 主按钮（结算/推进）｜ Esc 关弹层 ｜ 序章 Space/Enter 快进 ｜ 小剧场点击跳过。")


func _build_subject_pick(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(14)
	sb.set_border_width_all(3)
	sb.border_color = Color("25211a")
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)
	var title := _label(vb, "", 15)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)
	var cancel := _button(vb, "取消", 12, Color("d2cdc0"), Color("25211a"))
	cancel.pressed.connect(func(): layer.visible = false)
	layer.set_meta("title", title)
	layer.set_meta("row", row)
	layer.set_meta("mode", "")


func _subject_pick_open(mode: String, title: String) -> void:
	var layer := $SubjectPickLayer
	layer.set_meta("mode", mode)
	(layer.get_meta("title") as Label).text = title
	var row: HBoxContainer = layer.get_meta("row")
	for c in row.get_children():
		c.queue_free()
	for s in Game.F.SUBJECT_IDS:
		var sid := str(s)
		var sub: Dictionary = Game.F.SUBJECTS.get(sid, {})
		var b := _button(row, "%s 冲刺" % str(sub.get("icon", "")), 13, Color("223b5e"), Color("f7f2e6"))
		b.custom_minimum_size = Vector2(110, 40)
		var subject := sid
		b.pressed.connect(func():
			layer.visible = false
			_subject_picked(mode, subject))
	layer.visible = true


func _subject_picked(mode: String, subject: String) -> void:
	var r: Dictionary
	if mode == "sprint":
		r = Game.use_sprint_card(subject)
	else:
		r = Game.use_prep_sprint(subject)
	if r.get("ok"):
		Game.stage_event.emit("🎯 已对「%s」启用冲刺加成" % str(Game.F.SUBJECTS.get(subject, {}).get("name", subject)), "item")
	else:
		Game.stage_event.emit(str(r.get("error")), "bad")



func _build_shop(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = Color("25211a")
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 24)
	vb.add_child(head)
	_label(head, "🏪 系统商城", 22)
	var sp_lbl := _label(head, "", 16, Color("e4c385"))
	sp_lbl.size_flags_horizontal = Control.SIZE_SHRINK_END
	var sub_lbl := _label(vb, "", 12, Color("857c6d"))
	var main_row := HBoxContainer.new()
	main_row.add_theme_constant_override("separation", 12)
	main_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(main_row)
	var secs := VBoxContainer.new()
	secs.add_theme_constant_override("separation", 6)
	main_row.add_child(secs)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_row.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var foot := HBoxContainer.new()
	vb.add_child(foot)
	var close_btn := _button(foot, "关闭商城 →", 14, Color("b83730"), Color("fffdf8"))
	close_btn.pressed.connect(func():
		Game.shop_toggle(false)
		layer.visible = false)
	layer.set_meta("sp_lbl", sp_lbl)
	layer.set_meta("sub_lbl", sub_lbl)
	layer.set_meta("secs", secs)
	layer.set_meta("list", list)
	layer.set_meta("cur_sec", 0)


func _shop_refresh(layer: Control) -> void:
	var F = Game.F
	var s: Dictionary = Game.state
	(layer.get_meta("sp_lbl") as Label).text = "积分 %d" % int(s.get("sp", 0.0))
	var size: Dictionary = F.bag_size(s)
	(layer.get_meta("sub_lbl") as Label).text = "背包 Lv%d（%d×%d）· 装备常驻生效" % [
		int(s.get("bag", {}).get("level", 0)), int(size.w), int(size.h)]
	# 分区按钮列
	var secs: VBoxContainer = layer.get_meta("secs")
	for c in secs.get_children():
		c.queue_free()
	var cur: int = int(layer.get_meta("cur_sec"))
	for i in range(F.SHOP_SECTIONS.size()):
		var sec: Dictionary = F.SHOP_SECTIONS[i]
		var active := (i == cur)
		var b := _button(secs, str(sec.get("name", "")), 13,
			Color("223b5e") if active else Color("d2cdc0"),
			Color("f7f2e6") if active else Color("25211a"))
		b.custom_minimum_size = Vector2(120, 34)
		var idx := i
		b.pressed.connect(func():
			layer.set_meta("cur_sec", idx)
			_shop_refresh(layer))
	# 当前分区卡片
	var list: VBoxContainer = layer.get_meta("list")
	for c in list.get_children():
		c.queue_free()
	# R5：已拥有物品（kind=replace 持有物）半价卖出块——双侧补齐，为空不渲染
	var owned_items: Array = s.get("items", [])
	if owned_items is Array and not owned_items.is_empty():
		_label(list, "📦 已拥有物品（卖出返还 50% 积分）", 15, Color("e4c385"))
		for it in owned_items:
			var row := _shop_sell_row(layer, str(it.get("id")))
			if row != null:
				list.add_child(row)
		var sep := HSeparator.new()
		list.add_child(sep)
	var sec: Dictionary = F.SHOP_SECTIONS[cur]
	for id in sec.get("ids", []):
		var row := _shop_card_row(layer, str(id))
		if row != null:
			list.add_child(row)


## 单张商城卡片行（对齐 web renderShopCard：装备限 2 / 扩容顺序 / 一次性 / 持有数显示）
func _shop_card_row(layer: Control, id: String) -> Control:
	var F = Game.F
	var s: Dictionary = Game.state
	var eq: Dictionary = F.BAG_EQUIPS.get(id, {})
	var def: Dictionary = eq if not eq.is_empty() else F.ITEMS.get(id, {})
	if def.is_empty():
		return null
	var price: float = float(def.get("price", 0.0))
	var affordable: bool = float(s.get("sp", 0.0)) >= price
	var row := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("f3e5c5")
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = Color("a8946f")   # V14 v4：描边加深，行轮廓可读
	row.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	row.add_child(hb)
	var itex := _icon_tex("equips", id)
	if itex == null:
		itex = _icon_tex("consumables", id)
	if itex == null:
		itex = _icon_tex("family", id)   # V14 v9：家庭物品像素图标
	if itex != null:   # V14 v9：像素物品图标
		var itr := TextureRect.new()
		itr.texture = itex
		itr.custom_minimum_size = Vector2(30, 30)
		itr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		itr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hb.add_child(itr)
	else:
		var icon := _label(hb, str(def.get("icon", "")), 22)
		icon.custom_minimum_size = Vector2(34, 0)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(mid)
	_label(mid, "%s（%d 积分）" % [str(def.get("name", id)), int(price)], 15)
	var desc_lbl := _label(mid, str(def.get("desc", "")), 12, Color("4b463c"))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.custom_minimum_size = Vector2(520, 0)
	var btn := _button(hb, "", 12, Color("223b5e"), Color("f7f2e6"))
	btn.custom_minimum_size = Vector2(150, 36)
	var meta_text := ""
	if not eq.is_empty():
		# 背包装备：形状 + 同类限 2
		var count := 0
		for p in s.get("bag", {}).get("placed", []):
			if str(p.get("id")) == id:
				count += 1
		for z in s.get("bagStash", []):
			if str(z) == id:
				count += 1
		meta_text = "形状 %d×%d · 已拥有 %d/2（购买后进背包摆放）" % [
			int(eq.get("w", 0)), int(eq.get("h", 0)), count]
		if count >= 2:
			btn.disabled = true
			btn.text = "已达上限 2 件"
		elif not affordable:
			btn.disabled = true
			btn.text = "积分不足（需 %d）" % int(price)
		else:
			btn.text = "购买 · %d" % int(price)
	elif str(def.get("kind", "")) == "bagup":
		var target: float = float(id.substr(3))
		var cur_lv: float = float(s.get("bag", {}).get("level", 0.0))
		if cur_lv >= target:
			btn.disabled = true
			btn.text = "已拥有更高级"
		elif cur_lv != target - 1.0:
			btn.disabled = true
			btn.text = "需先扩容到 Lv%d" % int(target - 1.0)
		elif not affordable:
			btn.disabled = true
			btn.text = "积分不足（需 %d）" % int(price)
		else:
			btn.text = "购买 · %d" % int(price)
	elif str(def.get("kind", "")) == "onetime":
		if s.get("springTripUsed"):
			btn.disabled = true
			btn.text = "本局已参加"
		elif not affordable:
			btn.disabled = true
			btn.text = "积分不足（需 %d）" % int(price)
		else:
			btn.text = "购买 · %d" % int(price)
	else:
		# 消耗品 / 方法 / 家庭·社会
		if id == "energy":
			var er: float = float(s.get("energyRounds", 0.0))
			meta_text = "生效中：剩余 %d 周" % int(er) if er > 0.0 else "当前未生效"
		elif id == "xueba":
			meta_text = "已解锁方法 %d/%d" % [s.get("methods", []).size(), F.METHOD_ORDER.size()]
		elif s.get("consumables", {}).has(id):
			meta_text = "已拥有 ×%d" % int(s.get("consumables", {}).get(id, 0.0))
		elif F.FAMILY_ITEM_IDS.has(id):
			var fam_owned: Array = s.get("familyItems", [])
			meta_text = "本世获得后跨学段生效"
			if fam_owned.has(id):
				btn.disabled = true
				btn.text = "本世已拥有"
		if not btn.disabled:
			if not affordable:
				btn.disabled = true
				btn.text = "积分不足（需 %d）" % int(price)
			else:
				btn.text = "购买 · %d" % int(price)
	if meta_text != "":
		_label(mid, meta_text, 11, Color("e4c385"))
	var item_id := id
	if not btn.disabled:
		btn.pressed.connect(func():
			var r: Dictionary = Game.buy_item(item_id)
			if r.get("ok"):
				_shop_refresh(layer)
			else:
				Game.stage_event.emit(str(r.get("error")), "bad"))
	return row


## R5：已拥有物品卖出行（对齐 web renderShopModal 卖出分区——返还 Math.floor(price*0.5)）
func _shop_sell_row(layer: Control, id: String) -> Control:
	var F = Game.F
	var def: Dictionary = F.ITEMS.get(id, {})
	if def.is_empty():
		return null
	var refund := int(floor(float(def.get("price", 0.0)) * 0.5))
	var row := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("f0ead8")
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = Color("9e711c")
	row.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	row.add_child(hb)
	var itex := _icon_tex("consumables", id)
	if itex == null:
		itex = _icon_tex("equips", id)
	if itex == null:
		itex = _icon_tex("family", id)
	if itex != null:   # V14 v9：像素物品图标
		var itr := TextureRect.new()
		itr.texture = itex
		itr.custom_minimum_size = Vector2(30, 30)
		itr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		itr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hb.add_child(itr)
	else:
		var icon := _label(hb, str(def.get("icon", "")), 22)
		icon.custom_minimum_size = Vector2(34, 0)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(mid)
	_label(mid, "%s（已拥有）" % str(def.get("name", id)), 15)
	_label(mid, str(def.get("desc", "")), 12, Color("4b463c"))
	var btn := _button(hb, "卖出 · 返还 %d 积分" % refund, 12, Color("9e711c"), Color("fffdf8"))
	btn.custom_minimum_size = Vector2(150, 36)
	var sell_id := id
	btn.pressed.connect(func():
		var r: Dictionary = Game.shop_sell(sell_id)
		if r.get("ok"):
			Game.stage_event.emit("已卖出，返还 %d 积分" % int(r.get("refund", 0)), "item")
			_shop_refresh(layer)
		else:
			Game.stage_event.emit(str(r.get("error")), "bad"))
	return row


# ---- 背包摆放（R3）----
func _build_bag(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = Color("25211a")
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	vb.add_child(head)
	_label(head, "🎒 背包", 22)
	var bag_lbl := _label(head, "", 13, Color("857c6d"))
	var grid_holder := VBoxContainer.new()
	vb.add_child(grid_holder)
	_label(vb, "装备常驻生效（V14 起无需触出口行）；从待放置区选中装备后旋转/摆放，双击装备取回", 11, Color("857c6d"))
	var stash_hb := HBoxContainer.new()
	stash_hb.add_theme_constant_override("separation", 8)
	vb.add_child(stash_hb)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	vb.add_child(foot)
	var rot_btn := _button(foot, "旋转", 13, Color("d2cdc0"), Color("25211a"))
	var close_btn := _button(foot, "关闭", 13, Color("b83730"), Color("fffdf8"))
	# V14 v4：内容垂直居中，消除下半空板
	var bag_pad_top := Control.new()
	bag_pad_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(bag_pad_top)
	vb.move_child(bag_pad_top, 1)
	var bag_pad_bottom := Control.new()
	bag_pad_bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(bag_pad_bottom)
	close_btn.pressed.connect(func():
		Game.ui_flags.bag_open = false
		layer.visible = false)
	rot_btn.pressed.connect(func():
		var placing: String = str(layer.get_meta("placing"))
		if placing == "":
			Game.stage_event.emit("先从待放置区选一件装备", "info")
		else:
			layer.set_meta("rot", 1 - int(layer.get_meta("rot")))
			_bag_refresh(layer))
	layer.set_meta("bag_lbl", bag_lbl)
	layer.set_meta("grid_holder", grid_holder)
	layer.set_meta("stash", stash_hb)
	layer.set_meta("rot_btn", rot_btn)
	layer.set_meta("placing", "")
	layer.set_meta("rot", 0)
	layer.set_meta("last_click", {})


func _bag_refresh(layer: Control) -> void:
	var F = Game.F
	var s: Dictionary = Game.state
	var size: Dictionary = F.bag_size(s)
	var w := int(size.w)
	var h := int(size.h)
	var bag: Dictionary = s.get("bag") if s.get("bag") is Dictionary else {}
	(layer.get_meta("bag_lbl") as Label).text = "Lv%d · %d×%d" % [int(bag.get("level", 0.0)), w, h]
	var placing: String = str(layer.get_meta("placing"))
	var rot: int = int(layer.get_meta("rot"))
	(layer.get_meta("rot_btn") as Button).text = "旋转（%s）" % ("横放" if rot == 1 else "竖放") if placing != "" else "旋转"
	# 占格映射（uid=装备 id；remove_bag_item 按 id 取第一件）
	var occupied := {}
	var anchor := {}
	var palette := ["e8f0e4", "f0e8d8", "e4ecf0", "f0e4ec", "ece8f0", "f4f0d8"]
	var uid_color := {}
	var placed: Array = bag.get("placed", [])
	for p in placed:
		var uid := str(p.get("id"))
		if not uid_color.has(uid):
			uid_color[uid] = Color(str(palette[uid_color.size() % palette.size()]))
		for cell in F.equip_cells(p).cells:
			occupied["%d,%d" % [int(cell[0]), int(cell[1])] ] = uid
			if int(cell[0]) == int(p.get("x")) and int(cell[1]) == int(p.get("y")):
				anchor["%d,%d" % [int(cell[0]), int(cell[1])] ] = true
	# 网格重建（cols = 背包宽）
	var holder: Control = layer.get_meta("grid_holder")
	for c in holder.get_children():
		c.queue_free()
	# B31 合并托盘：一件物品 = 一整块（w×h 合并边框 + icon/名居中，触出口绿描边）；空格/出口行保留可点放置
	var step := 48.0
	var pad := 4.0
	var board := Control.new()
	board.custom_minimum_size = Vector2(w * step - pad, h * step - pad)
	holder.add_child(board)
	# 出口行底槽（发光绿凹槽）
	for x in range(w):
		var exit_slot := BagCellBtn.new()
		exit_slot.gx = x
		exit_slot.gy = h - 1
		exit_slot.position = Vector2(x * step, (h - 1) * step)
		exit_slot.size = Vector2(step - pad, step - pad)
		exit_slot.add_theme_font_size_override("font_size", 13)
		var xsb := StyleBoxFlat.new()
		xsb.bg_color = Color("e4f0e0")
		xsb.set_corner_radius_all(8)
		xsb.set_border_width_all(2)
		xsb.border_color = Color("2b9367")
		for st in ["normal", "hover", "pressed", "disabled"]:
			exit_slot.add_theme_stylebox_override(st, xsb)
		exit_slot.text = "⬇"
		exit_slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		board.add_child(exit_slot)
		exit_slot.drop_at.connect(func(px, py): _on_bag_place(layer, px, py))
		if placing != "":
			var ex := x
			exit_slot.pressed.connect(func(): _on_bag_place(layer, ex, h - 1))
	# 空格按钮（非出口行）
	for y in range(h - 1):
		for x in range(w):
			var key := "%d,%d" % [x, y]
			if occupied.has(key):
				continue
			var cellbtn := BagCellBtn.new()
			cellbtn.gx = x
			cellbtn.gy = y
			cellbtn.position = Vector2(x * step, y * step)
			cellbtn.size = Vector2(step - pad, step - pad)
			cellbtn.add_theme_font_size_override("font_size", 13)
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("efe9d8")
			sb.set_corner_radius_all(8)
			sb.set_border_width_all(1)
			sb.border_color = Color("d2c9b2")
			for st in ["normal", "hover", "pressed", "disabled"]:
				cellbtn.add_theme_stylebox_override(st, sb)
			cellbtn.text = "·"
			cellbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			board.add_child(cellbtn)
			cellbtn.drop_at.connect(func(px, py): _on_bag_place(layer, px, py))
			if placing != "":
				var px2 := x
				var py2 := y
				cellbtn.pressed.connect(func(): _on_bag_place(layer, px2, py2))
	# 物品托盘块（叠在空格层之上）
	for p in placed:
		var uid: String = str(p.get("id"))
		var d: Dictionary = F.BAG_EQUIPS.get(uid, {})
		var iw := int(float(d.get("w", 1)))
		var ih := int(float(d.get("h", 1)))
		if int(float(p.get("rot", 0))) == 1:   # B31：旋转后宽高互换（与 equip_cells 同口径）
			var tmp := iw
			iw = ih
			ih = tmp
		var px0 := int(float(p.get("x")))
		var py0 := int(float(p.get("y")))
		var touches_exit := (py0 + ih >= h)
		var tray := Button.new()
		tray.position = Vector2(px0 * step + 1, py0 * step + 1)
		tray.size = Vector2(iw * step - pad + 2, ih * step - pad + 2)
		var tsb := StyleBoxFlat.new()
		tsb.bg_color = Color("fdf9ec")
		tsb.set_corner_radius_all(10)
		tsb.set_border_width_all(3)
		tsb.border_color = Color("2b9367") if touches_exit else Color("25211a")
		tsb.shadow_color = Color(0.145, 0.129, 0.102, 0.28)
		tsb.shadow_size = 5
		for st in ["normal", "hover", "pressed", "disabled"]:
			tray.add_theme_stylebox_override(st, tsb)
		tray.text = ""
		tray.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tray.tooltip_text = "%s（%d×%d%s）——点击取回" % [str(d.get("name", uid)), iw, ih, " · 触出口生效中" if touches_exit else ""]
		var tv := VBoxContainer.new()
		tv.set_anchors_preset(Control.PRESET_FULL_RECT)
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", 0)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tray.add_child(tv)
		var btex := _icon_tex("equips", uid)   # V14 v9：背包托盘像素图标（uid=装备 id）
		if btex != null:
			var btr := TextureRect.new()
			btr.texture = btex
			btr.custom_minimum_size = Vector2(22, 22)
			btr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			btr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tv.add_child(btr)
		else:
			var tic := _label(tv, str(d.get("icon", "?")), 24 if ih > 1 else 16)
			tic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var tnm := _label(tv, "%s %d×%d" % [str(d.get("name", uid)), iw, ih], 10, Color("4b463c"))
		tnm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tnm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # 窄牌（1 格宽）按字换行，防溢出牌外
		board.add_child(tray)
		var take_uid := uid
		tray.pressed.connect(func(): _on_bag_occupied(layer, take_uid))
	# 待放置区（点击选中进摆放模式；可拖拽进网格）
	var stash_hb: HBoxContainer = layer.get_meta("stash")
	for c in stash_hb.get_children():
		c.queue_free()
	var stash: Array = s.get("bagStash", [])
	if stash.is_empty():
		_label(stash_hb, "（待放置区空：商城购买的装备会先到这里）", 12, Color("857c6d"))
	for z in stash:
		var zid := str(z)
		var d: Dictionary = F.BAG_EQUIPS.get(zid, {})
		var b := StashBtn.new()
		b.item_id = zid
		b.text = "%s %s（%s）" % [str(d.get("icon", "")), str(d.get("name", zid)),
			"点击空格放置" if zid == placing else "待放置·点我"]
		b.add_theme_font_size_override("font_size", 12)
		var pick_id := zid
		var pick_name := str(d.get("name", zid))
		b.pressed.connect(func():
			layer.set_meta("placing", pick_id)
			layer.set_meta("rot", 0)
			_bag_refresh(layer)
			Game.stage_event.emit("已选中「%s」——点网格空格放置（「旋转」换向）" % pick_name, "item"))
		stash_hb.add_child(b)


## 网格空格：点选 / 拖拽放置（共用入口）
func _on_bag_place(layer: Control, x: int, y: int) -> void:
	var placing: String = str(layer.get_meta("placing"))
	if placing == "":
		return
	var rot: int = int(layer.get_meta("rot"))
	var r: Dictionary = Game.bag_place(placing, x, y, rot)
	if r.get("ok"):
		layer.set_meta("placing", "")
		layer.set_meta("rot", 0)
		_bag_refresh(layer)
	else:
		Game.stage_event.emit(str(r.get("error")), "bad")


## 占用格：双击取回 → 回 stash（对齐 web remove-bag）
func _on_bag_occupied(layer: Control, uid: String) -> void:
	var last = layer.get_meta("last_click") if layer.has_meta("last_click") else {}
	var now := Time.get_ticks_msec()
	if last is Dictionary and str(last.get("uid")) == uid and now - int(last.get("t", 0)) < 500:
		layer.set_meta("last_click", {})
		var r: Dictionary = Game.bag_remove(uid)
		if r.get("ok"):
			_bag_refresh(layer)
			Game.stage_event.emit("已取回装备 → 待放置区", "item")
		else:
			Game.stage_event.emit(str(r.get("error")), "bad")
	else:
		layer.set_meta("last_click", {"uid": uid, "t": now})
		var d: Dictionary = Game.F.BAG_EQUIPS.get(uid, {})
		Game.stage_event.emit("双击取回「%s」" % str(d.get("name", uid)), "info")


# ============ 刷新 ============
func _refresh() -> void:
	var s: Dictionary = Game.state
	if s.is_empty() or s.get("stats") == null or not s.get("board") is Array:
		return  # 空态（未开局）不刷新
	if not board_lock:
		var summary = s.get("lastSummary")
		reel_readout.text = "本次收益 · 待结算"
		if s.get("settled") and summary is Dictionary:
			if summary.get("totalExp") != null and summary.get("spGain") != null:
				reel_readout.text = "经验 +%.1f   ｜   积分 +%s" % [float(summary.totalExp), str(summary.spGain)]
			else:
				reel_readout.text = "本周已结算"
		reel_lever.disabled = bool(s.get("settled", false)) or str(s.get("phase")) not in ["daily", "exam"]
	var top := _zone("TopBar")
	var bw := _zone("BoardWrap")
	if bw != null and bw.has_meta("title_week"):
		(bw.get_meta("title_week") as Label).text = "第 %d 周/%d" % [int(s.get("round", 0)), int(s.get("maxRound", 0))]
	(top.get_meta("stage_lbl") as Label).text = "序章\n· 第%s世" % str(int(Game.meta.get("life", 1))) if str(s.get("phase")) == "story" else "%s\n第%s周/共%s · 第%s世" % [
		Game.F.stage_of(s).get("name", ""), str(int(s.get("round", 0))), str(int(s.get("maxRound", 0))), str(int(Game.meta.get("life", 1)))]
	var st: Dictionary = s.get("stats", {})
	# B31→V14 v3：顶栏属性胶囊（越阈砖红边+红光：体≤35/脑<30/情<30/压≥65，burnout 同源阈值）
	var stat_lbls: Array = top.get_meta("stat_lbls")
	var stat_pills: Array = top.get_meta("stat_pills")
	var stat_vals: Array = [int(st.get("stamina", 0)), int(st.get("brain", 0)), int(st.get("mood", 0)), int(st.get("stress", 0)), int(st.get("efficiency", 0))]
	var stat_warn: Array = [
		float(st.get("stamina", 0)) <= 35.0, float(st.get("brain", 0)) < 30.0,
		float(st.get("mood", 0)) < 30.0, float(st.get("stress", 0)) >= 65.0, false]
	for i in range(stat_lbls.size()):
		var sl: Label = stat_lbls[i]
		sl.text = str(stat_vals[i])
		var pill: PanelContainer = stat_pills[i]
		var psb: StyleBoxFlat = pill.get_theme_stylebox("panel")
		var warn: bool = stat_warn[i]
		psb.border_color = Color("c9403a") if warn else Color("25211a")
		psb.set_border_width_all(2)
		psb.shadow_color = Color(0.79, 0.25, 0.23, 0.5) if warn else Color(0, 0, 0, 0)
		psb.shadow_size = 6 if warn else 0
	(top.get_meta("res_lbl") as Label).text = str(int(s.get("sp", 0)))
	var sub_lbls: Array = top.get_meta("sub_lbls")
	(sub_lbls[0] as Label).text = str(int(s.get("thinking", 0)))
	(sub_lbls[1] as Label).text = str(int(s.get("logic", 0)))
	(sub_lbls[2] as Label).text = "%d/20" % int(s.get("prep", 0))
	# B31 习惯·方法方牌章：已点亮金边 / 负面红边 / 佩戴蓝环+计数（refresh 重建）
	var hab_row: HBoxContainer = top.get_meta("hab_row")
	for c in hab_row.get_children():
		c.queue_free()
	var habits: Array = s.get("habits", []) if s.get("habits") is Array else []
	var negs: Array = s.get("negativeHabits", []) if s.get("negativeHabits") is Array else []
	for hid in habits.slice(0, 3):
		var hd: Dictionary = Game.F.HABITS.get(str(hid), {})
		var hb2 := _square_badge(hab_row, str(hd.get("icon", "💡")), true, false, "", _icon_tex_any("habits", "behaviors", str(hid)))
		(hb2.root as Control).tooltip_text = "%s %s：%s" % [str(hd.get("icon", "")), str(hd.get("name", hid)), str(hd.get("desc", ""))]
	if habits.size() > 3:
		_label(hab_row, "+%d" % (habits.size() - 3), 11, Color("d4b95e"))
	for nid in negs.slice(0, 2):
		var nd: Dictionary = Game.F.NEG_HABITS.get(str(nid), {})
		var nb := _square_badge(hab_row, "💢", false, true, "", _icon_tex("negatives", str(nid)))
		(nb.root as Control).tooltip_text = "%s：%s" % [str(nd.get("name", nid)), str(nd.get("desc", ""))]
	if negs.size() > 2:
		_label(hab_row, "+%d" % (negs.size() - 2), 11, Color("e8746a"))
	var eqm: Array = s.get("equippedMethods", [])
	var eqm_n: Array = eqm if eqm is Array else []
	var slots: int = int(Game.meta.get("equipSlots", 2))
	var mb := _square_badge(hab_row, "🧭", false, false, "%d/%d" % [eqm_n.size(), slots])
	(mb.root as Control).tooltip_text = "佩戴方法 %d/%d（点底栏「方法·习惯」查看）" % [eqm_n.size(), slots]
	# 右栏
	var right := _zone("Supervision")
	var ev: Dictionary = s.get("weekEvent") if s.get("weekEvent") is Dictionary else {}
	(right.get_meta("event_lbl") as Label).text = "%s 周事件：%s" % [str(ev.get("icon", "—")), str(ev.get("name", "无"))] if not ev.is_empty() else "周事件：本周平静无事"
	var qo = s.get("questOffer")
	var qst = s.get("quest")
	var quest_lbl: Label = right.get_meta("quest_lbl")
	var quest_hb: HBoxContainer = right.get_meta("quest_hb")
	# B29b 单屏纪律：无待选任务时收掉按钮行（卡片折叠，右栏任何状态不出滚动条）
	quest_hb.visible = qo != null
	if qo != null:
		var q: Dictionary = Game.F.QUESTS.get(str(qo), {})
		(right.get_meta("quest_title") as Label).text = "%s %s" % [str(q.get("icon")), str(q.get("name"))]
		quest_lbl.text = str(q.get("desc"))
		(right.get_meta("quest_reward") as Label).text = "奖励：%s" % str(q.get("rewardText"))
	elif qst is Dictionary and qst.get("accepted"):
		var q: Dictionary = Game.F.QUESTS.get(str(qst.get("id")), {})
		(right.get_meta("quest_title") as Label).text = "✅ 进行中"
		quest_lbl.text = str(q.get("name", ""))
		(right.get_meta("quest_reward") as Label).text = ""
	else:
		(right.get_meta("quest_title") as Label).text = ""
		quest_lbl.text = "（本周没有待选任务）"
		(right.get_meta("quest_reward") as Label).text = ""
	# B32：考试进度并入小剧场头行（_stage_head_refresh），流水卡退役
	# 棋盘
	var board: Array = s.get("board", [])
	for i in range(25):
		var data: Dictionary = board[i] if i < board.size() else {}
		board_cells[i].setup(i, data)
	# B33：离开日常周（进考试/结算页）时停掉残留的结算连锁演出（此前飘字会叠到考试盘上）
	if settle_playback.playing and str(s.get("phase")) != "daily":
		settle_playback._skip()
	# R9 演出带：头行刷新（课表计数 + 周事件）
	_stage_head_refresh(s)
	var band := stage_band
	# R9 结算流水演出（对齐 web render() L1649-1651：settled + lines + round:spin 去重键）
	if s.get("settled") and s.get("lastSummary") is Dictionary:
		var ls: Dictionary = s.lastSummary
		if ls.get("lines") is Array and not (ls.lines as Array).is_empty():
			var pkey := "%s:%s" % [str(int(s.get("round", 0))), str(int(s.get("spin", 0)))]
			if str(band.get_meta("played", "")) != pkey:
				band.set_meta("played", pkey)
				var steps = s.get("lastSteps")
				if steps is Array and not (steps as Array).is_empty():
					# B28：逐格连锁演出跑完再接演算带流水；若期间已进未结算新周（headless verify 快进路径），
					# 保持演出带稳态不补播旧流水（真实游玩中演出层挡输入，结算态不可能被推进）
					# V14 v2：lambda 先赋变量再传——内联字典会被吞进 lambda 体（汇总飘字曾因此不触发）
					var on_playback_done := func():
						if Game.state.get("settled"):
							_play_stage(ls.lines)
					settle_playback.play(steps, board_cells, on_playback_done, {"totalExp": ls.get("totalExp"), "spGain": ls.get("spGain")})
				else:
					_play_stage(ls.lines)   # exam 或无数据时原行为不变
	# 序章层
	var prologue := $PrologueLayer
	if s.get("phase") == "story":
		prologue.visible = true
		var acts: Array = Game.F.STORY.prologue
		var act: Dictionary = acts[Game.ui_flags.story_act]
		(prologue.get_meta("title") as Label).text = "%s %s" % [str(act.icon), str(act.title)]
		(prologue.get_meta("scene") as Label).text = str(act.scene)
		var beats_lbl: RichTextLabel = prologue.get_meta("beats")
		beats_lbl.clear()
		for i in range(act.beats.size()):
			if i <= Game.ui_flags.story_beat:
				beats_lbl.append_text("▸ %s\n\n" % str(act.beats[i].text))
				if str(act.beats[i].get("art", "")) == "clock":
					# LED 电子钟（story.json wake 幕；web 侧 .led-clock 红字黑底）
					beats_lbl.append_text("[color=#ff4136]  ▌ 2 0 0 1 - 0 9 - 0 3   0 6 : 5 8 ▐[/color]\n\n")
		var adv: Button = prologue.get_meta("adv")
		var is_last: bool = Game.ui_flags.story_act >= acts.size() - 1 and Game.ui_flags.story_beat >= act.beats.size() - 1
		adv.text = "醒来 · 开启新人生 →" if is_last else "继续 ▸"
	else:
		prologue.visible = false
	# V11 R11-3：2 世起序章快剪（每 0.7s 自动一拍；首世不启）
	if Game.meta.get("life", 1.0) >= 2.0 and Game.state.get("phase") == "story":
		($StoryAutoTimer as Timer).start()
	# result 阶段 → 学段报告页
	if s.get("phase") == "result":
		if not $ResultLayer.visible and not $SchoolLayer.visible and not $EndingLayer.visible:
			_result_refresh($ResultLayer)
			$ResultLayer.visible = true
	else:
		$ResultLayer.visible = false
		if not $SchoolLayer.visible:
			$SchoolLayer.visible = false
	# 高二选科入口
	var track_layer := $TrackLayer
	var trk_now: Array = s.get("track") if s.get("track") is Array else []
	if s.get("phase") == "daily" and Game.F.stage_of(s).get("trackChoose") and trk_now.is_empty() and s.get("settled") == false:
		if not track_layer.visible:
			track_layer.visible = true
	elif trk_now.size() == 3 or not Game.F.stage_of(s).get("trackChoose"):
		track_layer.visible = false
	# B27 随机落位制：行为由转盘随机落位（neg_lock 恒 false，保留判定零风险）
	var neg_lock := false
	if not s.get("settled") and (s.get("phase") == "daily" or s.get("phase") == "exam"):
		neg_lock = Game.F.has_unplaced_negative(s)
	(bottom_btn(_zone("BottomDock"), "settle_btn") as Button).disabled = (true if s.get("settled") else neg_lock)
	(bottom_btn(_zone("BottomDock"), "next_btn") as Button).disabled = (false if s.get("settled") else true)
	# R5：抽取按钮（免费次数 → 付费文案；对齐 web draw/draw-paid 按钮态）
	var draw_btn2: Button = right.get_meta("draw_btn")
	# V11 R11-5 渐进解锁：底栏系统入口按学段显隐（老玩家 runs>=1 || uiPro 全量）
	var unlocked_all: bool = float(Game.meta.get("runs", 0.0)) >= 1.0 or (Game.meta.get("uiPro") == true) or float(s.get("weeklyDraws", 0)) > 0
	var sid_now: String = str(s.get("stageId", "junior_y1"))
	draw_btn2.visible = unlocked_all or sid_now in ["junior_y23", "senior_y1", "senior_y2", "senior_y3"]
	# V11 R11-1/B6：高一章换课按钮显隐（每周 1 次免费；已用则置灰）
	var swap_b: Button = right.get_meta("swap_btn")
	swap_b.visible = sid_now == "senior_y1"
	swap_b.disabled = (s.get("weekSwapUsed") == true) or (s.get("settled") == true)
	if s.get("settled"):
		draw_btn2.disabled = true
		draw_btn2.text = "🎰 抽取（已结算）"
	else:
		draw_btn2.disabled = false
		var free_left := int(float(s.get("weeklyDraws", 0)))
		if free_left > 0:
			draw_btn2.text = "🎰 定向抽取（免费剩 %d）" % free_left
		elif float(s.get("sp", 0)) >= Game.F.DRAW_PRICE:
			draw_btn2.text = "🎲 再抽（%d 积分）" % int(Game.F.DRAW_PRICE)
		else:
			draw_btn2.text = "🎲 再抽（需 %d 积分）" % int(Game.F.DRAW_PRICE)
	# R5：行为池 chips + 消耗品使用条（右督导台动态区）
	_drive_refresh(_zone("Supervision"))   # V14 v2：盘外驱动 chips（方法/习惯/物品档）
	_pool_refresh(_zone("Supervision"))
	_consume_refresh(_zone("Supervision"))
	# B27 随机落位制：底部无手牌行（保留调用避免报错）
	_hand_refresh(_zone("BottomDock"))
	# R3 面板开着时同步刷新（state_changed 全量刷新链）
	if $ShopLayer.visible:
		_shop_refresh($ShopLayer)
	if $BagLayer.visible:
		_bag_refresh($BagLayer)
	if $MethodsLayer.visible:
		_methods_refresh($MethodsLayer)
	# V11 R11-3：选择事件卡弹出（choice_pending 非空时显示，确认后 game.choose_option 清空）
	var pend: Dictionary = Game.ui_flags.get("choice_pending") if Game.ui_flags.get("choice_pending") is Dictionary else {}
	if not pend.is_empty():
		# B34 对齐概念稿交互：choice 独占弹层——压着 result 时先藏 result（choose_option 后 _refresh 按 phase=result 复开）
		if $ResultLayer.visible:
			$ResultLayer.visible = false
		if not $ChoiceLayer.visible:
			_choice_show()
	elif pend.is_empty() and $ChoiceLayer.visible:
		$ChoiceLayer.visible = false


func bottom_btn(bottom: Control, key: String) -> Button:
	return bottom.get_meta(key)


func _show_sys_bubble(text: String) -> void:
	var right := _zone("Supervision")
	var bubble: Control = right.get_meta("bubble")
	var lbl: Label = bubble.get_meta("lbl")
	lbl.text = "督导仪：%s" % text


# ---- R3 背包网格格 / 待放置按钮（Godot Control 拖拽三件） ----
class BagCellBtn extends Button:
	var gx := 0
	var gy := 0
	var occupied_uid := ""
	signal drop_at(gx: int, gy: int)

	func _can_drop_data(_pos: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("bag_item") and occupied_uid == ""

	func _drop_data(_pos: Vector2, _data: Variant) -> void:
		drop_at.emit(gx, gy)


class StashBtn extends Button:
	var item_id := ""

	func _get_drag_data(_pos: Vector2) -> Variant:
		var lb := Label.new()
		lb.text = text
		lb.modulate = Color(1.0, 1.0, 1.0, 0.6)
		set_drag_preview(lb)
		return {"bag_item": item_id}
