extends Control
## BoardCell — 5×5 转盘单格（课时/玩耍/行为/空位 四态）
## v7 定案：开罗式 2D 正视；行为卡=图标块+名称+4 点习惯进度；邻接连线由 BoardGrid 统一画

signal cell_clicked(idx: int)

var idx := 0
var cell_data: Dictionary = {}
var cell_style := StyleBoxFlat.new()
var neighbor_hl := false  # R3：8 邻域高亮（选中行为卡时）


func _init() -> void:
	custom_minimum_size = Vector2(100, 100)
	focus_mode = Control.FOCUS_NONE


func setup(p_idx: int, data: Dictionary) -> void:
	idx = p_idx
	cell_data = data
	_redraw()


func _redraw() -> void:
	for c in get_children():
		c.queue_free()
	var zone: String = str(cell_data.get("zone", ""))
	var kind: String = str(cell_data.get("kind", ""))
	# 底色（B29：分区可读——外圈空槽淡蓝、方法角淡金、中央空槽纸白，空点浅化）
	var bg := Color("fffdf8")
	var border := Color("25211a")
	var dot := Color("c8c2b4")   # 空点默认色
	if zone == "course":
		if kind == "course":
			bg = Color("fffdf8")
		elif kind == "play":
			bg = Color("fbe8e5")
		elif kind == "question":
			bg = Color("fffdf8")
		else:
			bg = Color("f7f3e6")
			dot = Color("d8d0bc")
	elif zone == "habit":
		bg = Color("e7edf6")
		dot = Color("b9c2cf")
	elif zone == "method":
		bg = Color("f5edd9")
		dot = Color("d3bd92")
	cell_style.bg_color = bg
	cell_style.border_color = Color("d4b95e") if neighbor_hl else border
	cell_style.set_border_width_all(3 if neighbor_hl else 2)
	cell_style.set_corner_radius_all(10)
	add_theme_stylebox_override("panel", cell_style)
	# 内容
	var label := Label.new()
	label.add_theme_color_override("font_color", Color("25211a")) # B26b：深色墨字（原默认白压浅底不可读）
	label.add_theme_font_size_override("font_size", 12)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector2(4, 4)
	label.size = Vector2(92, 92)   # B26b：定尺寸（原锚点在 cell 未入树时取 0 → 文字竖排溢出）
	var txt := ""
	var b = cell_data.get("behavior")
	if kind == "course":
		var subject: String = str(cell_data.get("content", ""))
		var icon := subject_icon(subject)
		var name := subject_name(subject)
		txt = "%s %s" % [icon, name]
		if cell_data.get("replacedBy") != null:
			txt = "↻ " + txt
	elif kind == "play":
		var sym: String = str(cell_data.get("content", "play"))
		txt = "%s %s" % [play_icon(sym), play_name(sym)]
	elif kind == "question":
		var q: Dictionary = cell_data.get("question", {})
		txt = "%s\n%s" % [str(q.get("name", "题")), str(q.get("base", 0.0))]
	elif b != null:
		var bid: String = str(b.get("id", ""))
		var def: Dictionary = behaviors_cache.get(bid, {})
		if def.is_empty():
			def = answers_cache.get(bid, {})   # B33：考试答题牌走 ANSWER_POOL 中文名（此前裸显示英文 key）
		txt = "%s %s" % [str(def.get("icon", "")), str(def.get("name", bid))]
	else:
		txt = "·"
	label.text = txt
	if txt == "·":
		label.add_theme_color_override("font_color", dot)   # B29：空点浅化（有内容时保持墨字）
	add_child(label)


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


## R3：8 邻域高亮开关（浅金描边；stylebox 属性变更即刻触发重绘）
func set_neighbor_highlight(on: bool) -> void:
	if neighbor_hl == on:
		return
	neighbor_hl = on
	cell_style.border_color = Color("d4b95e") if on else Color("25211a")
	cell_style.set_border_width_all(3 if on else 2)
	add_theme_stylebox_override("panel", cell_style)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		cell_clicked.emit(idx)
