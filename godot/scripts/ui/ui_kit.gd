extends RefCounted
## UiKit — B35 标题/局内共用手账 UI 构件（色值单一来源）
## 色值沿用 main_ui 实际色值（spec《2026-12-29-b35-title-screen-design.md》视觉约束节）。
## 局内 main_ui 的 _label/_button/_panel 后续改为委托本类（调用点零改动）——
## 本次批因 main_ui.gd 冻结（另一 worker 改 V14 主界面批）暂未接线，见交接报告。

# ============ 色板（单一来源） ============
const C_INK := Color("25211a")        # 墨（描边/正文）
const C_INK_BG := Color("2a2620")     # 墨底（顶/底栏）
const C_BADGE_BG := Color("3d372d")   # 徽章底
const C_BTN_DARK := Color("4b4437")   # 暗钮
const C_PAPER := Color("f3eee2")      # 纸底
const C_CARD := Color("fffdf8")       # 卡片白
const C_FG_LIGHT := Color("f5efdd")   # 浅字（墨底上）
const C_RED := Color("b83730")        # 砖红
const C_NAVY := Color("223b5e")       # 墨蓝
const C_GREEN := Color("2b9367")      # 绿（主按钮）
const C_GOLD_TX := Color("9e711c")    # 金字
const C_GOLD := Color("b9831f")       # 金边
const C_GOLD_HI := Color("d4b95e")    # 亮金
const C_GRAY := Color("857c6d")       # 灰字
const C_DIM_FG := Color("d2cdc0")     # 暗底浅字
const C_NOTE := Color("fbf0d4")       # 便签
const C_NOTE_EDGE := Color("e5b54b")  # 便签边


static func label(parent: Control, text: String, size: int, color: Color = C_INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


## 标题字：默认字体 + 2px 同色描边加粗（不依赖系统字体）
static func title_label(parent: Control, text: String, size: int, color: Color = C_INK) -> Label:
	var l := label(parent, text, size, color)
	l.add_theme_constant_override("outline_size", 2)
	l.add_theme_color_override("font_outline_color", color)
	return l


## 手写批注：系统楷体族，缺失回退默认字体
static func kai_label(parent: Control, text: String, size: int, color: Color = C_INK) -> Label:
	var l := label(parent, text, size, color)
	var f := SystemFont.new()
	f.font_names = ["KaiTi", "STKaiti", "SimKai", "楷体"]
	l.add_theme_font_override("font", f)
	return l


## 按钮三态（hover 提亮 / 按下压暗 / 置灰）+ 手型光标；
## with_focus=true 时启用键盘焦点 + 金色 3px 焦点框（spec：只给标题按钮）
static func button(parent: Control, text: String, font_size: int, bg: Color, fg: Color, with_focus: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_focus_color", fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.42))
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = C_INK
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
	if with_focus:
		b.focus_mode = Control.FOCUS_ALL
		var sb_f: StyleBoxFlat = sb.duplicate()
		sb_f.bg_color = Color(bg.r, bg.g, bg.b, 0.0)
		sb_f.set_border_width_all(3)
		sb_f.border_color = C_GOLD
		b.add_theme_stylebox_override("focus", sb_f)
	else:
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(b)
	return b


## 让 Tab 在最上层弹窗内循环，列表重建后也能回到可操作控件。
static func focus_modal(layer: Control, step: int = 0) -> void:
	if not layer.is_visible_in_tree():
		return
	var controls: Array[Control] = []
	_collect_focus(layer, controls)
	var current := layer.get_viewport().gui_get_focus_owner()
	if controls.is_empty():
		if current != null:
			current.release_focus()
		return
	var i := controls.find(current)
	if i >= 0 and step == 0:
		return
	i = posmod(i + step, controls.size()) if i >= 0 else (0 if step >= 0 else controls.size() - 1)
	controls[i].grab_focus()


static func _collect_focus(parent: Node, controls: Array[Control]) -> void:
	for child in parent.get_children():
		if child.is_queued_for_deletion() or child is Window:
			continue
		if child is Control:
			if not child.is_visible_in_tree():
				continue
			if child.focus_mode == Control.FOCUS_ALL and not (child is BaseButton and child.disabled):
				controls.append(child)
		_collect_focus(child, controls)


## 纸卡面板（card 白底 / ink 墨底 / bare 纯容器）——签名与 main_ui._panel 一致
static func panel(parent: Control, node_name: String, pos: Vector2, size: Vector2, variant: String = "card") -> Control:
	if variant == "bare":
		var c := Control.new()
		c.name = node_name
		c.position = pos
		c.size = size
		parent.add_child(c)
		return c
	var p := PanelContainer.new()
	p.name = node_name
	p.position = pos
	p.size = size
	var sb := StyleBoxFlat.new()
	sb.border_color = C_INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	if variant == "ink":
		sb.bg_color = C_INK_BG
		sb.set_content_margin_all(8)
	else:
		sb.bg_color = C_CARD
		sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


## 星级字符串（评级星）
static func stars(n: int) -> String:
	var s := ""
	for i in range(n):
		s += "★"
	return s


## 统一音效播放入口（main_ui._sfx / title_ui._sfx 委托这里）：
## 一次性 player 播完自焚，挂 root 而非调用场景——切场景瞬间调用方可能已出树
## V14 快赢批 QW2：可选 pitch（pitch_scale 音调爬升——放榜逐科音阶），默认 1.0 行为不变
static func play_sfx(streams: Dictionary, key: String, vol_db: float = -6.0, pitch: float = 1.0) -> void:
	if not streams.has(key):
		return
	var p := AudioStreamPlayer.new()
	p.stream = streams[key]
	p.volume_db = vol_db
	if pitch != 1.0:
		p.pitch_scale = clampf(pitch, 0.05, 16.0)
	p.finished.connect(p.queue_free)
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		(loop as SceneTree).root.add_child(p)
		p.play()


## 确认弹层（墨遮罩 58% + 居中纸卡 600 宽 + 红警示条 + [取消][确认]）。
## 默认焦点在取消（破坏性操作保护）。返回 {layer, info, ok, cancel}。
static func confirm_overlay(parent: Control, node_name: String, title: String, body: String, warn: String, ok_text: String) -> Dictionary:
	var layer := Control.new()
	layer.name = node_name
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.visible = false
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(layer)
	var shade := ColorRect.new()
	shade.color = Color(0.145, 0.129, 0.102, 0.58)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(600, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_CARD
	sb.set_corner_radius_all(14)
	sb.set_border_width_all(3)
	sb.border_color = C_INK
	sb.set_content_margin_all(24)
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)
	title_label(vb, title, 24)
	var info := label(vb, body, 15)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(540, 0)
	var warn_bar := PanelContainer.new()
	var sb_w := StyleBoxFlat.new()
	sb_w.bg_color = Color("f7e3e1")
	sb_w.set_corner_radius_all(8)
	sb_w.set_border_width_all(1)
	sb_w.border_color = C_RED
	sb_w.content_margin_left = 10
	sb_w.content_margin_right = 10
	sb_w.content_margin_top = 6
	sb_w.content_margin_bottom = 6
	warn_bar.add_theme_stylebox_override("panel", sb_w)
	vb.add_child(warn_bar)
	label(warn_bar, warn, 13, C_RED)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)
	var cancel := button(row, "取消", 15, C_DIM_FG, C_INK, true)
	cancel.name = "btn_cancel"
	var ok := button(row, ok_text, 15, C_RED, C_CARD, true)
	ok.name = "btn_confirm"
	# 打开时默认焦点在取消
	layer.set_meta("focus_default", cancel)
	layer.visibility_changed.connect(func():
		if layer.visible:
			var ref: WeakRef = weakref(layer)
			(func():
				var current := ref.get_ref() as Control
				if current != null:
					focus_modal(current)).call_deferred())
	return {"layer": layer, "info": info, "ok": ok, "cancel": cancel}
