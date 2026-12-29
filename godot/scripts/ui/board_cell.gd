extends Control
## BoardCell — 5×5 转盘单格（课时/玩耍/行为/空位 四态）
## v7 定案：开罗式 2D 正视；行为卡=图标块+名称+4 点习惯进度；邻接连线由 BoardGrid 统一画

signal cell_clicked(idx: int)

var idx := 0
var cell_data: Dictionary = {}
var cell_style := StyleBoxFlat.new()
var neighbor_hl := false  # R3：8 邻域高亮（选中行为卡时）
var is_empty := false     # V14 v4：空格（已回池/待落位）扁平弱化态


func _init() -> void:
	custom_minimum_size = Vector2(86, 44)   # V14 v2 横卡（5×5 全随机盘：25 格 348 高区内 5 行）
	focus_mode = Control.FOCUS_NONE


func setup(p_idx: int, data: Dictionary) -> void:
	idx = p_idx
	cell_data = data
	_redraw()


## V14 v2：底色/描边自绘——Control 无 "panel" stylebox 主题项，旧 override 从未被渲染（格底一直透明）
func _draw() -> void:
	if not is_empty:
		draw_rect(Rect2(Vector2(2, 2), size), Color(0.145, 0.13, 0.1, 0.32))   # 像素右下投影（对齐重设计稿浮雕感）
	draw_style_box(cell_style, Rect2(Vector2.ZERO, size))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _redraw() -> void:
	for c in get_children():
		c.queue_free()
	var kind: String = str(cell_data.get("kind", ""))
	var bclass: String = str(cell_data.get("bclass", ""))
	# V14 v2 大卡：底色按格类（课节纸白/玩耍淡暖/一般淡蓝/长期淡绿/答题纸白/空格灰点）
	var bg := Color("f3ecd4")   # V14 v4：全盘统一暖纸底（评审改1：消除冷白 APP 表感）
	var border := Color("25211a")
	var dot := Color("c8c2b4")
	var flat := false
	if kind == "play":
		bg = Color("f5dfcf")
	elif kind == "behavior":
		bg = Color("efe7d6") if bclass == "gen" else Color("ebe6cf")
	elif kind == "empty" or (kind == "" and cell_data.get("behavior") == null and cell_data.get("question") == null):
		bg = Color("e7dcc0")   # 空格弱化：待结算/已回池状态可读（评审改3）
		dot = Color("c4b694")
		border = Color("a89a78")
		flat = true
	is_empty = flat
	cell_style.bg_color = bg
	cell_style.border_color = Color("d4b95e") if neighbor_hl else border
	cell_style.set_border_width_all(3 if neighbor_hl else 2)
	cell_style.set_corner_radius_all(3)
	queue_redraw()   # V14 v2：_draw 自绘 stylebox
	# 内容：VBox（icon 上 / 名下），负向行为红名
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vb)
	var icon_lbl := Label.new()
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_lbl.add_theme_font_size_override("font_size", 15)
	var name_lbl := Label.new()
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", Color("25211a"))
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.custom_minimum_size = Vector2(82, 0)
	var icon_txt := ""
	var name_txt := ""
	var is_neg := false
	var b = cell_data.get("behavior")
	if kind == "course":
		var subject: String = str(cell_data.get("content", ""))
		icon_txt = subject_icon(subject)
		name_txt = subject_name(subject)
		if cell_data.get("replacedBy") != null:
			name_txt = "↻ " + name_txt
	elif kind == "play":
		var sym: String = str(cell_data.get("content", "play"))
		icon_txt = play_icon(sym)
		name_txt = play_name(sym)
	elif kind == "question":
		var q: Dictionary = cell_data.get("question", {})
		icon_txt = str(q.get("icon", "📝"))
		name_txt = "%s %s" % [str(q.get("name", "题")), str(q.get("base", 0.0))]
	elif b != null:
		var bid: String = str(b.get("id", ""))
		var def: Dictionary = behaviors_cache.get(bid, {})
		if def.is_empty():
			def = answers_cache.get(bid, {})   # B33：考试答题牌走 ANSWER_POOL 中文名
		icon_txt = str(def.get("icon", ""))
		name_txt = str(def.get("name", bid))
		is_neg = (not def.get("positive", true)) if def.has("positive") else (str(def.get("kind")) == "negative")
		var tier := float(b.get("tier", 1.0))
		if tier > 1.0:
			name_txt += " ·%d" % int(tier)
	else:
		icon_txt = "·"
		name_txt = ""
	icon_lbl.text = icon_txt
	name_lbl.text = name_txt
	if is_neg:
		name_lbl.add_theme_color_override("font_color", Color("b83730"))
	if icon_txt == "·" and name_txt == "":
		icon_lbl.add_theme_color_override("font_color", dot)
	# V14 v8/v9：科目/行为/玩耍格优先像素图标纹理（agnes 生图切片），无纹理回退 emoji
	var tex: Texture2D = subject_tex(str(cell_data.get("content", ""))) if kind == "course" else null
	if tex == null and b != null:
		tex = behavior_tex(str(b.get("id", "")))   # V14 v8：行为/答题牌像素图标
	if tex == null and kind == "play":
		tex = play_tex(str(cell_data.get("content", "play")))   # V14 v9：玩耍像素图标
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(22, 22)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(tr)
	else:
		vb.add_child(icon_lbl)
	vb.add_child(name_lbl)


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


## V14 v8：agnes 生图切片的科目像素图标（无则 null → 调用方回退 emoji）
static func subject_tex(s: String) -> Texture2D:
	var path := "res://assets/icons/subjects/%s.png" % s
	return load(path) if ResourceLoader.exists(path) else null


## V14 v8：行为/答题牌像素图标（behaviors 目录优先，answers 目录兜底）
static func behavior_tex(bid: String) -> Texture2D:
	for dir in ["behaviors", "answers"]:
		var path := "res://assets/icons/%s/%s.png" % [dir, bid]
		if ResourceLoader.exists(path):
			return load(path)
	return null


## V14 v9：玩耍格像素图标
static func play_tex(sym: String) -> Texture2D:
	var path := "res://assets/icons/plays/%s.png" % sym
	return load(path) if ResourceLoader.exists(path) else null


static func play_name(s: String) -> String:
	var names := {"play": "课间玩耍", "daze": "发呆", "chat": "闲聊", "reading": "阅读", "sports": "运动", "grind": "刷题机", "hobbyact": "爱好活动"}
	return names.get(s, s)


static func play_icon(s: String) -> String:
	var icons := {"play": "🎈", "daze": "💭", "chat": "💬", "reading": "📚", "sports": "🏃", "grind": "💻", "hobbyact": "🎨"}
	return icons.get(s, "🎈")


## 行为定义表（Main._ensure_game 注入一次）；答题牌表（考试局外圈用，B33）
static var behaviors_cache := {}
static var answers_cache := {}


## R3：8 邻域高亮开关（浅金描边；v2 _draw 自绘，queue_redraw 即刻生效）
func set_neighbor_highlight(on: bool) -> void:
	if neighbor_hl == on:
		return
	neighbor_hl = on
	cell_style.border_color = Color("d4b95e") if on else Color("25211a")
	cell_style.set_border_width_all(3 if on else 2)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		cell_clicked.emit(idx)
