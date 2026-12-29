extends Panel
## BoardCell — 5×5 转盘单格（课时/玩耍/行为/空位 四态）
## V14 机械转盘试稿：纸卷轴格（米黄纸底 + 淡褐描边 + 圆角 4），icon 上名称下两行居中
## 注：extends Panel——stylebox "panel" override 才会真被绘制（Control 底色不渲染，旧版靠外层米底透出）

signal cell_clicked(idx: int)

var idx := 0
var cell_data: Dictionary = {}
var cell_style := StyleBoxFlat.new()
var neighbor_hl := false  # R3：8 邻域高亮（选中行为卡时）


func _init() -> void:
	custom_minimum_size = Vector2(84, 44)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_NONE


func setup(p_idx: int, data: Dictionary) -> void:
	idx = p_idx
	cell_data = data
	_redraw()


func _redraw() -> void:
	for c in get_children():
		c.queue_free()
	var kind: String = str(cell_data.get("kind", ""))
	var bclass: String = str(cell_data.get("bclass", ""))
	# 底色（V14 v2 全随机盘：课节亮纸 / 玩耍浅砖 / 行为格中纸[gen/long 分色] / 空槽暗纸——zone 分区已废）
	var bg := Color("eee1bf")
	var dot := Color("b7a98a")   # 空点默认色
	if kind == "play":
		bg = Color("f7e0cd")
	elif kind == "question":
		bg = Color("fff5db")
	elif kind == "course":
		bg = Color("fff5db")
	elif kind == "behavior":
		bg = Color("efe7d6") if bclass == "gen" else Color("e3e8d9")   # gen 淡暖 / long 淡绿（长期行为）
	cell_style.bg_color = bg
	cell_style.border_color = Color("a86b18") if neighbor_hl else Color("9b8460")
	cell_style.set_border_width_all(3 if neighbor_hl else 1)
	cell_style.set_corner_radius_all(4)
	add_theme_stylebox_override("panel", cell_style)
	# 内容：icon 上 + 名称下（V14 .cell 两行居中）
	var txt := ""
	var icon := ""
	var b = cell_data.get("behavior")
	if kind == "course":
		var subject: String = str(cell_data.get("content", ""))
		icon = subject_icon(subject)
		txt = subject_name(subject)
		if cell_data.get("replacedBy") != null:
			txt = "↻ " + txt
	elif kind == "play":
		var sym: String = str(cell_data.get("content", "play"))
		icon = play_icon(sym)
		txt = play_name(sym)
	elif kind == "question":
		var q: Dictionary = cell_data.get("question", {})
		icon = str(q.get("icon", "📝"))
		txt = "%s %s" % [str(q.get("name", "题")), str(q.get("base", 0.0))]
	elif b != null:
		var bid: String = str(b.get("id", ""))
		var def: Dictionary = behaviors_cache.get(bid, {})
		if def.is_empty():
			def = answers_cache.get(bid, {})   # B33：考试答题牌走 ANSWER_POOL 中文名（此前裸显示英文 key）
		icon = str(def.get("icon", ""))
		txt = str(def.get("name", bid))
	else:
		txt = "·"
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vb)
	if icon != "":
		var ic := Label.new()
		ic.text = icon
		ic.add_theme_font_size_override("font_size", 17)
		ic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(ic)
	var label := Label.new()
	label.text = txt
	label.add_theme_color_override("font_color", Color("25211a"))
	label.add_theme_font_size_override("font_size", 12)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if txt == "·":
		label.add_theme_color_override("font_color", dot)   # 空点浅化
	vb.add_child(label)


static func subject_name(s: String) -> String:
	var names := {
		"chinese": "语文课", "math": "数学课", "english": "英语课", "pe": "体育课",
		"self": "自习课", "meeting": "班会课", "physics": "物理课", "chemistry": "化学课",
		"biology": "生物课", "politics": "政治课", "history": "历史课", "geography": "地理课",
	}
	return names.get(s, s)


static func subject_icon(s: String) -> String:
	var icons := {
		"chinese": "📕", "math": "🔢", "english": "🔤", "pe": "⚽",
		"self": "📝", "meeting": "🧑‍🏫", "physics": "🧲", "chemistry": "⚗️",
		"biology": "🧬", "politics": "⚖️", "history": "🏛️", "geography": "🗺️",
	}
	return icons.get(s, "📘")


static func play_name(s: String) -> String:
	var names := {"play": "课间玩耍", "daze": "发呆", "chat": "闲聊", "reading": "阅读", "sports": "运动", "grind": "刷题机", "hobbyact": "爱好活动"}
	return names.get(s, s)


static func play_icon(s: String) -> String:
	var icons := {"play": "🎈", "daze": "💭", "chat": "💬", "reading": "📚", "sports": "🏃", "grind": "💻", "hobbyact": "🎨"}
	return icons.get(s, "🎈")


## 行为定义表（Main._ensure_game 注入一次）；答题牌表（考试局外圈用，B33）
static var behaviors_cache := {}
static var answers_cache := {}


## R3：8 邻域高亮开关（金褐描边；stylebox 属性变更即刻触发重绘）
func set_neighbor_highlight(on: bool) -> void:
	if neighbor_hl == on:
		return
	neighbor_hl = on
	cell_style.border_color = Color("a86b18") if on else Color("9b8460")
	cell_style.set_border_width_all(3 if on else 1)
	add_theme_stylebox_override("panel", cell_style)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		cell_clicked.emit(idx)
