extends Control
## BoardCell — 5×5 转盘单格（课时/玩耍/行为/题目/空位）
## V14 v4 定案（评审 P0#1/改1 + 改3）：全盘统一暖纸底（course f3ecd4/play f5dfcf/gen efe7d6/long ebe6cf），
## 墨描边 2px + 右下 2px 像素投影（_draw 自绘——Control 无 "panel" stylebox 主题项，旧 override 从未渲染）；
## 空格弱化态（e7dcc0 底/a89a78 描边/无投影）——已回池/待落位与定格可区分（评审 P1#3 状态机）。
## v8/v9 图标接线：科目/行为/答题牌/玩耍格优先像素贴图（assets/icons），无纹理回退 emoji。

signal cell_clicked(idx: int)

# P2 token 收敛：与 UiKit 色板同值的硬编码色改走常量（等价重构，零视觉变化；格底 tint 等非色板色保留字面量）
const UiKit := preload("res://scripts/ui/ui_kit.gd")
const ExamThemeScript := preload("res://scripts/ui/exam_theme.gd")
const C_INK := UiKit.C_INK
const C_GOLD_HI := UiKit.C_GOLD_HI
const C_RED := UiKit.C_RED

var idx := 0
var cell_data: Dictionary = {}
var cell_style := StyleBoxFlat.new()
var neighbor_hl := false  # R3：8 邻域高亮（选中行为卡时）
var selected := false
var base_border := C_INK
var is_empty := false     # v4 改3：空格扁平弱化态
var ink_override = null   # V13 修复批 C 项：考试主题字色（null=日常墨色）——redraw 前由 main_ui 按静态 exam_stage 置


## V13 修复批 C 项（考试主题）：考试局（phase=exam）盘面配色随学段切换——
## main_ui._refresh 棋盘刷新前置本静态变量（""=日常羊皮纸；"junior"/"senior"=主题键）。
## 静态而非逐格属性：25 格同盘必然同主题，且 setup() 签名不动（verify 兼容）。
static var exam_stage := ""


func _init() -> void:
	custom_minimum_size = Vector2(84, 44)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_NONE


func setup(p_idx: int, data: Dictionary) -> void:
	idx = p_idx
	cell_data = data
	_redraw()


## v2 起底色/描边自绘：像素右下投影 + stylebox（属性变更后 queue_redraw 即刻生效）
func _draw() -> void:
	if not is_empty:
		draw_rect(Rect2(Vector2(2, 2), size), Color(0.145, 0.13, 0.1, 0.32))   # 像素右下投影（重设计稿浮雕感）
	draw_style_box(cell_style, Rect2(Vector2.ZERO, size))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _redraw() -> void:
	for c in get_children():
		c.queue_free()
	ink_override = null   # 每次重绘重置（考试局→日常切换回退墨色）
	var kind: String = str(cell_data.get("kind", ""))
	var bclass: String = str(cell_data.get("bclass", ""))
	# 底色按格类（v4 改1：全盘暖纸系——消除冷白 APP 表感；空格弱化待结算/已回池态）
	var bg := Color("f3ecd4")
	var border := C_INK
	var dot := Color("c8c2b4")
	var flat := false
	# V13 修复批 C 项：考试局主题覆盖（phase=exam 才套——天结考试日 daily 相位保持羊皮纸日常色）
	var th = null
	if exam_stage != "":
		th = ExamThemeScript
	if kind == "play":
		bg = Color("f5dfcf")
	elif kind == "question":
		# V15 P1a(评审 1.5-g/1.3-c):daily 相位题格旧纸色与行为格不可辨——改 junior 主题题格底+accent 蓝描边,
		# 任意相位一眼可辨;Boss 局考试主题覆盖分支在其后(th != null),不受影响
		bg = Color("eaf1fa")
		border = Color("2c6cb0")
	elif kind == "behavior":
		bg = Color("efe7d6") if bclass == "gen" else Color("ebe6cf")   # gen 淡暖 / long 淡绿（长期行为）
	elif kind == "interest":
		bg = Color("e4efdc")
		border = Color("65856b")
	elif kind == "blank":
		# V12 批 2 §15.2.1：空白时间格（习惯作用空间）——淡青纸底与柔格区分
		bg = Color("e9e2cc") if cell_data.get("absorb") == null else Color("e3ecd9")   # 已吸收格淡绿
	elif kind == "state_cell":
		# V12 批 2 §15.2.3：状态格（昨日之镜）——按档位着色（元气淡金/疲惫淡灰/焦虑淡红/平静淡纸/暖淡粉）
		var sk := str(cell_data.get("content", "calm"))
		bg = {"vigor": Color("f5e9c8"), "tired": Color("e2ddd2"), "anxious": Color("f2ddd6"), "calm": Color("f0e8d8"), "warm": Color("f5dcd8")}.get(sk, Color("f0e8d8"))
	elif kind == "impulse":
		# V12 批 2 §15.1.2：冲动格（盲盒）——淡橙警示底
		bg = Color("f6e3cf")
	elif kind == "empty" or (kind == "" and cell_data.get("behavior") == null and cell_data.get("question") == null):
		bg = Color("e7dcc0")   # 空格弱化（评审改3）
		dot = Color("c4b694")
		border = Color("a89a78")
		flat = true
	# V13 修复批 C 项：考试局主题覆盖——只覆盖考试局实际出现的格类（question/behavior/empty），
	# blank/state_cell/impulse/play 不进考试盘；弱化空格态保留（换主题底色后仍无投影）
	if th != null and (kind == "question" or kind == "behavior" or kind == "empty" or (kind == "" and flat)):
		var t: Dictionary = th.THEMES.get(exam_stage, th.THEMES["junior"])
		bg = Color(str(t.get("question_bg" if kind == "question" else ("cell_bg" if kind == "behavior" else "empty_bg"), t.get("cell_bg"))))
		border = Color(str(t.get("border", th.THEMES["junior"].get("border"))))
		ink_override = Color(str(t.get("ink", th.THEMES["junior"].get("ink"))))
	# V14 T3 列条纹分区提示：时间列（第 2/4 列=课表/考题槽）微偏暖金、其他列原纸色——
	# 分类分区一眼可辨（非考试主题态才叠；越淡越好，不打架格类色）
	elif th == null:
		if idx % 5 == 1 or idx % 5 == 3:
			bg = bg.lerp(Color("e6d9ae"), 0.30)
		else:
			bg = bg.lerp(Color("dfe8d2"), 0.16)
	is_empty = flat
	cell_style.bg_color = bg
	base_border = border
	cell_style.set_corner_radius_all(3)
	_update_border()
	# 内容：VBox（icon 上 / 名下），负向行为红名 + tier 角标
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 1)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vb)
	var icon_lbl := Label.new()
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_lbl.add_theme_font_size_override("font_size", 15)
	icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", ink_override if ink_override != null else C_INK)   # V13 修复批 C 项：考试主题字色（夜自习浅字/蓝白深墨字）
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(80, 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon_txt := ""
	var txt := ""
	var is_neg := false
	var b = cell_data.get("behavior")
	if kind == "course":
		var subject: String = str(cell_data.get("content", ""))
		icon_txt = subject_icon(subject)
		txt = subject_name(subject)
		if cell_data.get("replacedBy") != null:
			txt = "↻ " + txt
	elif kind == "play":
		var sym: String = str(cell_data.get("content", "play"))
		icon_txt = play_icon(sym)
		txt = play_name(sym)
	elif kind == "interest":
		var lesson: Dictionary = interest_cache.get(str(cell_data.get("content", "")), {})
		icon_txt = str(lesson.get("icon", "🎨"))
		txt = str(lesson.get("name", "兴趣课"))
	elif kind == "question":
		var q_raw = cell_data.get("question")
		var q: Dictionary = q_raw if q_raw is Dictionary else {}   # null/缺键都安全(异常档/桥接路径)
		# V13 修复批 P1②（视觉审计 V1 渲染层守卫）：q 可能无 solved 键（天结考试日题格旧档/守卫网外）——
		# bool(null) 在 GDScript 4 炸「Nonexistent 'bool' constructor」且 _redraw 从此中断（题格空白+每帧 SCRIPT ERROR）。
		# 改 == true 比较式:null/缺失/false 全走未解分支,渲染回退 📝+「题」。
		icon_txt = str(q.get("icon", "📝"))
		txt = str(q.get("name", "题"))
		if q.has("base"):
			txt += " %d" % int(round(float(q.get("base", 0.0))))   # Boss 局题带基础分;天结考试日题格(引擎 V1① 补)无 base 只显名字
		if q.get("solved", false) == true:
			txt = "✔ " + txt # V12 批 2 B 档：已解标记（两层模型层 1；单向不可逆）
	elif kind == "blank":
		# V12 批 2：空白格/吸收格（惯性卡）
		var ab = cell_data.get("absorb")
		if ab != null:
			var ab_h: Dictionary = _absorb_habit_def(str(ab.get("habit", "")))
			icon_txt = str(ab_h.get("icon", "🃏"))
			var ab_subj := str(ab.get("subj", ""))
			txt = "%s·%s%s" % [str(ab_h.get("name", str(ab.get("habit", "")))), ab_subj, "（大卡）" if bool(ab.get("weekly")) else ""]
		else:
			icon_txt = "☀"
			txt = "空白"
	elif kind == "state_cell":
		var sc: Dictionary = _state_cell_map(str(cell_data.get("content", "calm")))
		icon_txt = str(sc.get("icon", "☀️"))
		txt = str(sc.get("name", cell_data.get("content", "")))
	elif kind == "impulse":
		var ip: Dictionary = _impulse_def(str(cell_data.get("content", "")))
		icon_txt = str(ip.get("icon", "⚡"))
		txt = str(ip.get("name", "冲动"))
	elif b != null:
		var bid: String = str(b.get("id", ""))
		var def: Dictionary = behaviors_cache.get(bid, {})
		if def.is_empty():
			def = answers_cache.get(bid, {})   # B33：考试答题牌走 ANSWER_POOL 中文名（此前裸显示英文 key）
		icon_txt = str(def.get("icon", ""))
		txt = str(def.get("name", bid))
		is_neg = (not def.get("positive", true)) if def.has("positive") else (str(def.get("kind")) == "negative")
		var tier := float(b.get("tier", 1.0))
		if tier > 1.0:
			txt += " ·%d" % int(tier)
	else:
		txt = "·"
	icon_lbl.text = icon_txt
	label.text = txt
	if is_neg:
		label.add_theme_color_override("font_color", C_RED)
	if txt == "·":
		label.add_theme_color_override("font_color", dot)   # 空点浅化
	# v8/v9：科目/行为/玩耍格优先像素图标纹理（agnes 生图切片），无纹理回退 emoji
	var tex: Texture2D = subject_tex(str(cell_data.get("content", ""))) if kind == "course" else null
	if tex == null and b != null:
		tex = behavior_tex(str(b.get("id", "")))   # 行为/答题牌像素图标（behaviors 优先，answers 兜底）
	if tex == null and kind == "play":
		tex = play_tex(str(cell_data.get("content", "play")))   # 玩耍像素图标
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


## 科目像素图标（subjects 目录，无则 null → 调用方回退 emoji）
static func subject_tex(s: String) -> Texture2D:
	var path := "res://assets/icons/subjects/%s.png" % s
	return load(path) if ResourceLoader.exists(path) else null


## 行为/答题牌像素图标（behaviors 目录优先，answers 目录兜底）
static func behavior_tex(bid: String) -> Texture2D:
	for dir in ["behaviors", "answers"]:
		var path := "res://assets/icons/%s/%s.png" % [dir, bid]
		if ResourceLoader.exists(path):
			return load(path)
	return null


## 玩耍格像素图标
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


## V12 批 2：习惯定义表（吸收格渲染；Game 注入）+ 状态格映射/冲动池（引擎常量镜像只读）
static var habits_cache := {}
static var impulse_cache := {}
static var interest_cache := {}

const STATE_CELL_UI := {
	"vigor": {"name": "元气", "icon": "✨"},
	"tired": {"name": "疲惫", "icon": "😴"},
	"anxious": {"name": "焦虑", "icon": "😖"},
	"calm": {"name": "平静", "icon": "☀️"},
	"warm": {"name": "暖", "icon": "😊"},
}

static func _absorb_habit_def(bid: String) -> Dictionary:
	return habits_cache.get(bid, {"name": bid, "icon": "🃏"})


static func _state_cell_map(kind_id: String) -> Dictionary:
	return STATE_CELL_UI.get(kind_id, {"name": kind_id, "icon": "☀️"})


static func _impulse_def(imp_id: String) -> Dictionary:
	return impulse_cache.get(imp_id, {"name": "冲动", "icon": "⚡"})


## R3：8 邻域高亮开关（金褐描边；v2 _draw 自绘，queue_redraw 即刻生效）
func set_neighbor_highlight(on: bool) -> void:
	if neighbor_hl == on:
		return
	neighbor_hl = on
	_update_border()


func set_selected(on: bool) -> void:
	if selected != on:
		selected = on
		_update_border()


func _update_border() -> void:
	cell_style.border_color = UiKit.C_GOLD_TX if selected else (C_GOLD_HI if neighbor_hl else base_border)
	cell_style.set_border_width_all(4 if selected else 2)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		cell_clicked.emit(idx)
