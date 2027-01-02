extends Control
## B35 标题画面 — 「舞台转盘」C 布局（spec《2026-12-29-b35-title-screen-design.md》）
## 结构：背景/压暗 + 顶部 chips + 绶带标题 + 手写批注 + 转盘徽记(28s 自转) + 档案便签/空档案卡
##       + 底部按钮坞 + 4 浮层（新开确认 / 结局图鉴 / 设置 / 玩法指南）
## 铁律：标题只经 Game 现有入口管理训练存档，只读 SV/F，不碰引擎。
##       许可入口只设 open_reincarnation，不加载或新建训练局。
##       进出场景用 change_scene_to_file；进入标题即清 Game.main_ui 引用并复位 ui_flags。

const UiKit := preload("res://scripts/ui/ui_kit.gd")
const RulesBuilder := preload("res://scripts/ui/rules_builder.gd")
const EndingCardMapScript := preload("res://scripts/ui/ending_card_map.gd")

## 图鉴固定显示序：评级降序，隐藏结局恒末位（将来新结局按评级插在 judge 之前）
const GALLERY_ORDER: Array = [
	"perfect", "comeback", "intl", "balanced", "specialty", "burnoutTop",
	"ordinary", "layoff", "smallJoy", "burnoutDead", "relapse", "zhuanke", "judge",
]
const WHEEL_PERIOD := 28.0   # 转盘自转周期（秒/圈）
const TITLE_GREEN := Color("216c4c")
const PAPER_SECONDARY := Color("655b4d")
const PAPER_GOLD := Color("795716")

var has_save := false        # 盘上有 run 档
var run_data: Dictionary = {}      # 只读快照（便签/确认弹层用）
var meta_data: Dictionary = {}     # 只读快照（训练轮次/图鉴/许可用）
var wheel: Control
var gallery_ids: Array = []        # 当前图鉴显示序（含解锁判定后的详情选中游标）
var gallery_page := -1
var gallery_sel := 0               # 详情选中游标（对 gallery_ids 下标）
var sfx_streams := {}


func _ready() -> void:
	# 局内返回标题的复位语义（main_ui._exit_tree 同职责——本次批 main_ui 冻结，由标题侧兜底）
	Game.main_ui = null
	Game.reset_ui_flags()
	for k in ["ui_click"]:
		var path := "res://assets/sfx/%s.wav" % k
		if ResourceLoader.exists(path):
			sfx_streams[k] = load(path)
	_build_main()
	_build_confirm_new()
	_build_gallery()
	_build_settings()
	_build_guide()
	refresh_all()
	# 主画面进入时主按钮获焦
	var focus_btn: Button = get_node("BtnDock/Row/btn_continue") if has_save else get_node("BtnDock/Row/btn_new")
	focus_btn.grab_focus()
	if Game.open_gallery_on_title:
		Game.open_gallery_on_title = false
		_open_gallery()
		if gallery_ids.has(Game.requested_gallery_ending):
			_select(Game.requested_gallery_ending)
		Game.requested_gallery_ending = ""


func _process(delta: float) -> void:
	if wheel != null:
		wheel.rotation += TAU * delta / WHEEL_PERIOD


# ============ 盘面刷新（进入场景 / 关浮层 / 清档后重读盘） ============
func refresh_all() -> void:
	# 登记项修复(fixexamui §八①):has_save 语义改「盘上有 run 文件」——旧版本/损坏档 load_run()
	# 返回 null 但文件在盘,「继续人生」保持可点;按下走 continue_run() 失败→last_reject 快照→拒载
	# 弹层(旧判定 has_save=读档成功,拒载档按钮 disabled,弹层经真实路径永不可达)。
	# load_run 只调一次(旧三目写法双调,第二次调用会把第一次记下的 last_reject 清空)。
	var loaded: Variant = Game.SV.load_run()
	run_data = loaded if loaded is Dictionary else {}
	has_save = FileAccess.file_exists(Game.SV.RUN_PATH)
	meta_data = Game.SV.load_meta()
	_refresh_header()
	_refresh_notes()
	_refresh_dock()


func _stage_line() -> String:
	## 档案进度行：phase==story 显「序章」，否则「学段 · 第 D 天 / 30」（V12 日循环：一转=一天，学期 30 天）
	if run_data.is_empty():
		return "在盘旧档"   # 登记项修复(fixexamui §八①):拒载场景占位(新开确认弹层不再出空括号)
	if str(run_data.get("phase")) == "story":
		return "序章"
	var stg: Dictionary = Game.F.stage_of(run_data)
	var unit_days := int(Game.F._unit_days(Game.F.unit_of(run_data), str(run_data.get("stageId", ""))))
	var day := int(Game.F.era_unit_day_of(run_data))
	return "%s · 第 %d 天 / %d" % [str(stg.get("name", "")), day, unit_days]


func _save_time_line() -> String:
	var t := FileAccess.get_modified_time(Game.SV.RUN_PATH)
	if t <= 0:
		return ""
	# 修（UI 审计 2026-12-29）：get_datetime_dict_from_unix_time 返回 UTC（实测 19:02 存档显示「11:02」），加本地时区偏移
	var tz_min: int = int(Time.get_time_zone_from_system().get("bias", 0))   # 返回 {bias: 分钟, name}
	var d := Time.get_datetime_dict_from_unix_time(t + tz_min * 60)
	return "自动存档 %02d-%02d %02d:%02d" % [d.month, d.day, d.hour, d.minute]


# ============ 主画面 ============
## 墨底横条（非容器 Panel——子节点绝对定位，供浮层顶栏/底提示条；UiKit.panel "ink" 是
## PanelContainer 会重排子节点，不能用于顶栏）
func _ink_bar(parent: Control, bar_name: String, pos: Vector2, size_v: Vector2) -> Control:
	var p := Panel.new()
	p.name = bar_name
	p.position = pos
	p.size = size_v
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiKit.C_INK_BG
	sb.set_corner_radius_all(0)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


func _build_main() -> void:
	# 背景 cover + 上下压暗渐变（顶 墨66% → 中段透 → 底 墨88%）
	var bg := TextureRect.new()
	bg.texture = load("res://assets/classroom_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var shade := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(0.145, 0.129, 0.102, 0.66), Color(0.145, 0.129, 0.102, 0.0), Color(0.145, 0.129, 0.102, 0.0), Color(0.145, 0.129, 0.102, 0.88)])
	gr.offsets = PackedFloat32Array([0.0, 0.38, 0.62, 1.0])
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	# 左上 chip：地府 · 满分系统 v{版本}（V13 修复批 V8：补存档格式版本——玩家可见版本与存档 schema
	# 版本（引擎 VERSION）口径分开，报障/测试沟通不再混淆）
	var ver := str(ProjectSettings.get_setting("application/config/version", ""))
	var chip := UiKit.panel(self, "ChipCorner", Vector2(16, 16), Vector2(0, 0))
	(chip.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_left = 12
	(chip.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_right = 12
	(chip.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_top = 4
	(chip.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_bottom = 4
	UiKit.label(chip, "地府 · 满分系统　v%s（存档 v%d）" % [ver, Game.F.VERSION], 13, UiKit.C_INK)

	# 右上 chips：已完成 N 轮训练（N>0 才显示）+ 📖 玩法指南
	var chip_lives := UiKit.panel(self, "ChipLives", Vector2(0, 16), Vector2(0, 0))
	var sb_l: StyleBoxFlat = chip_lives.get_theme_stylebox("panel")
	sb_l.content_margin_left = 12
	sb_l.content_margin_right = 12
	sb_l.content_margin_top = 4
	sb_l.content_margin_bottom = 4
	UiKit.label(chip_lives, "已完成 0 轮训练", 13, UiKit.C_INK)
	var guide := UiKit.button(self, "📖 玩法指南", 13, UiKit.C_CARD, UiKit.C_INK, true)
	guide.name = "btn_guide"
	guide.position = Vector2(1120, 16)
	guide.pressed.connect(_open_guide)
	guide.pressed.connect(_sfx.bind("ui_click"))

	# 绶带标题（320,78）640×80：纸卡 + 墨边 + 金尾
	for pts in [[Vector2(330, 96), Vector2(294, 122), Vector2(330, 148)], [Vector2(950, 96), Vector2(986, 122), Vector2(950, 148)]]:
		var tail := Polygon2D.new()
		tail.polygon = PackedVector2Array(pts)
		tail.color = Color("9e711c")
		add_child(tail)
	var card := UiKit.panel(self, "TitleCard", Vector2(320, 78), Vector2(640, 84))
	var csb: StyleBoxFlat = card.get_theme_stylebox("panel")
	csb.set_content_margin_all(2)
	csb.set_corner_radius_all(6)
	var cvb := VBoxContainer.new()
	cvb.alignment = BoxContainer.ALIGNMENT_CENTER
	cvb.add_theme_constant_override("separation", -2)
	card.add_child(cvb)
	var main_l := UiKit.title_label(cvb, "重开人生：转盘逆袭", 50, UiKit.C_INK)
	main_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := UiKit.title_label(cvb, "L I F E  R E W I N D :  S P I N  T O  W I N", 15, UiKit.C_GOLD_TX)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_constant_override("outline_size", 0)

	# 手写批注（110,300）楷体 23 旋转 -2°
	var scrawl := UiKit.kai_label(self, "社畜猝死后\n被地府「满分系统」绑定——\n模拟训练，从初一卷到高考。", 23, Color("3a352c"))
	scrawl.name = "Scrawl"
	scrawl.add_theme_constant_override("outline_size", 3)
	scrawl.add_theme_color_override("font_outline_color", UiKit.C_CARD)
	scrawl.position = Vector2(110, 300)
	scrawl.size = Vector2(330, 130)
	scrawl.rotation_degrees = -2.0

	# 转盘徽记（490,250）300×300：投影 + 圆形转盘 + 28s 自转
	wheel = Control.new()
	wheel.name = "Wheel"
	wheel.position = Vector2(490, 250)
	wheel.size = Vector2(300, 300)
	wheel.pivot_offset = Vector2(150, 150)
	add_child(wheel)
	var shadow := Panel.new()
	var sb_sh := StyleBoxFlat.new()
	sb_sh.bg_color = Color(0.145, 0.129, 0.102, 0.35)
	sb_sh.set_corner_radius_all(150)
	shadow.add_theme_stylebox_override("panel", sb_sh)
	shadow.position = Vector2(6, 10)
	shadow.size = Vector2(300, 300)
	wheel.add_child(shadow)
	var tex := TextureRect.new()
	# 圆形裁切：icon.png 是方形图标（转盘圆约占 84%），AtlasTexture 取中心盘区 + shader 内切圆 discard
	var at := AtlasTexture.new()
	at.atlas = load("res://icon.png")
	at.region = Rect2(34, 34, 188, 188)
	var clip := Shader.new()
	clip.code = "shader_type canvas_item;\nvoid fragment(){ if (length(UV - vec2(0.5)) > 0.497) discard; COLOR = texture(TEXTURE, UV); }"
	var mat := ShaderMaterial.new()
	mat.shader = clip
	tex.material = mat
	tex.texture = at
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.size = Vector2(300, 300)
	wheel.add_child(tex)

	# 训练档案便签（850,346）250×196 旋转 3° + 红图钉
	# 图钉必须是纸卡的兄弟节点——PanelContainer 会把子节点拉伸进内容区（图钉会糊成全卡红块）
	var note_wrap := Control.new()
	note_wrap.name = "ArchiveNote"
	note_wrap.position = Vector2(850, 346)
	note_wrap.size = Vector2(250, 196)
	note_wrap.rotation_degrees = 3.0
	note_wrap.pivot_offset = Vector2(125, 98)
	add_child(note_wrap)
	var note := UiKit.panel(note_wrap, "NoteCard", Vector2.ZERO, Vector2(250, 196))
	var nsb: StyleBoxFlat = note.get_theme_stylebox("panel")
	nsb.bg_color = UiKit.C_NOTE
	nsb.border_color = UiKit.C_NOTE_EDGE
	nsb.set_corner_radius_all(4)
	nsb.set_content_margin_all(14)
	var pin := Panel.new()
	var sb_pin := StyleBoxFlat.new()
	sb_pin.bg_color = UiKit.C_RED
	sb_pin.set_corner_radius_all(7)
	pin.add_theme_stylebox_override("panel", sb_pin)
	pin.position = Vector2(112, -8)
	pin.size = Vector2(14, 14)
	note_wrap.add_child(pin)
	var nvb := VBoxContainer.new()
	nvb.add_theme_constant_override("separation", 6)
	note.add_child(nvb)
	var nt := UiKit.title_label(nvb, "训练轮次", 16, UiKit.C_GOLD_TX)
	nt.name = "LTitle"
	var ni := UiKit.label(nvb, "", 14, UiKit.C_INK)
	ni.name = "LInfo"
	var ns := UiKit.label(nvb, "", 11, UiKit.C_GRAY)
	ns.name = "LSave"
	note_wrap.set_meta("title", nt)
	note_wrap.set_meta("info", ni)
	note_wrap.set_meta("save", ns)

	# 无档空档案卡（850,346）250×196 旋转 3°（V13 修复批 V17：样式与有档便签统一——纸黄底+暖棕边，
	# 此前白底灰边与有档「纸黄便签」同位异款）
	var empty := UiKit.panel(self, "EmptyNote", Vector2(850, 346), Vector2(250, 196))
	var esb: StyleBoxFlat = empty.get_theme_stylebox("panel")
	esb.bg_color = UiKit.C_NOTE
	esb.border_color = UiKit.C_NOTE_EDGE
	esb.set_corner_radius_all(4)
	esb.set_border_width_all(2)
	empty.rotation_degrees = 3.0
	empty.pivot_offset = Vector2(125, 98)
	var evb := VBoxContainer.new()
	evb.alignment = BoxContainer.ALIGNMENT_CENTER
	evb.add_theme_constant_override("separation", 8)
	empty.add_child(evb)
	var e_icon := UiKit.label(evb, "📁", 34, PAPER_GOLD)
	e_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var e1 := UiKit.title_label(evb, "暂无进行中的训练", 16, UiKit.C_INK)
	e1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var e2 := UiKit.label(evb, "绑定系统，开始模拟训练", 12, PAPER_SECONDARY)
	e2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# 底部按钮坞（0,624）1280×96 墨底
	var dock := UiKit.panel(self, "BtnDock", Vector2(0, 624), Vector2(1280, 96), "ink")
	var dsb: StyleBoxFlat = dock.get_theme_stylebox("panel")
	dsb.set_corner_radius_all(0)
	dsb.set_content_margin_all(10)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	dock.add_child(row)
	var b_cont := UiKit.button(row, "▶ 继续人生", 18, TITLE_GREEN, UiKit.C_CARD, true)
	b_cont.name = "btn_continue"
	var disabled_style: StyleBoxFlat = b_cont.get_theme_stylebox("disabled")
	disabled_style.bg_color = Color("403d36")
	disabled_style.border_color = Color("625b50")
	b_cont.add_theme_color_override("font_disabled_color", UiKit.C_DIM_FG)
	b_cont.pressed.connect(_on_continue)
	var b_new := UiKit.button(row, "开始新人生", 18, UiKit.C_RED, UiKit.C_CARD, true)
	b_new.name = "btn_new"
	b_new.pressed.connect(_on_new_life)
	var b_cert := UiKit.button(row, "领取轮回许可", 16, UiKit.C_CARD, PAPER_GOLD, true)
	b_cert.name = "btn_certificate"
	b_cert.hide()
	b_cert.pressed.connect(_on_open_certificate)
	var b_gal := UiKit.button(row, "结局图鉴", 16, UiKit.C_NAVY, UiKit.C_CARD, true)
	b_gal.name = "btn_gallery"
	b_gal.pressed.connect(_open_gallery)
	var b_set := UiKit.button(row, "⚙ 设置", 16, UiKit.C_CARD, UiKit.C_INK, true)
	b_set.name = "btn_settings"
	b_set.pressed.connect(_open_settings)
	var b_quit := UiKit.button(row, "退出", 16, Color("3d372d"), UiKit.C_DIM_FG, true)
	b_quit.name = "btn_quit"
	b_quit.pressed.connect(func(): get_tree().quit())
	for b in [b_cont, b_new, b_cert, b_gal, b_set, b_quit]:
		b.pressed.connect(_sfx.bind("ui_click"))


func _refresh_header() -> void:
	var lives: Array = meta_data.get("endings") if meta_data.get("endings") is Array else []
	var chip: Control = get_node("ChipLives")
	if (lives as Array).size() > 0:
		chip.visible = true
		(chip.get_node_in_children("Label") if chip.has_node("Label") else _chip_label(chip)).text = "已完成 %d 轮训练%s" % [lives.size(), " · 🔑 真·重活一次" if _gallery_records().has(Game.F.ULTIMATE_ENDING) else ""]
	else:
		chip.visible = false
	get_node("ChipLives").position = Vector2(1280 - 16 - (chip.get_combined_minimum_size().x if chip.visible else 0) - 170, 16)


func _chip_label(chip: Control) -> Label:
	for c in chip.get_children():
		if c is Label:
			return c
	return null


func _refresh_notes() -> void:
	var note: Control = get_node("ArchiveNote")
	var empty: Control = get_node("EmptyNote")
	note.visible = has_save
	empty.visible = not has_save
	if has_save:
		var round_n := int(float(meta_data.get("life", 1)))
		(note.get_meta("title") as Label).text = "训练轮次 · 第 %d 轮" % round_n
		if run_data.is_empty():
			# 登记项修复(fixexamui §八①):档在盘但当前版本读不了(拒载场景)——占位说明,不给假数据
			(note.get_meta("info") as Label).text = "存档在盘,当前版本无法读取\n点「继续人生」查看详情"
		else:
			var hab_n := (run_data.get("habits") as Array).size() if run_data.get("habits") is Array else 0
			var met_n := (run_data.get("methods") as Array).size() if run_data.get("methods") is Array else 0
			(note.get_meta("info") as Label).text = "%s\n积分 %d · 习惯 %d · 方法 %d" % [_stage_line(), int(float(run_data.get("sp", 0))), hab_n, met_n]
		(note.get_meta("save") as Label).text = _save_time_line()


func _training_certificate() -> Dictionary:
	var certificate: Variant = meta_data.get("trainingCertificate")
	return certificate if certificate is Dictionary else {}


func _refresh_dock() -> void:
	var cont: Button = get_node("BtnDock/Row/btn_continue")
	var newb: Button = get_node("BtnDock/Row/btn_new")
	var cert: Button = get_node("BtnDock/Row/btn_certificate")
	var gal: Button = get_node("BtnDock/Row/btn_gallery")
	gal.text = "结局图鉴 · %d/%d" % [_gallery_unlocked_n(), _gallery_order().size()]
	var certificate := _training_certificate()
	cert.visible = not certificate.is_empty()
	cert.text = "查看轮回许可" if certificate.get("claimed", false) else "领取轮回许可"
	cont.disabled = not has_save
	cont.text = "▶ 继续人生" if has_save else "继续人生"
	var order := ["btn_continue", "btn_new"] if has_save else ["btn_new", "btn_continue"]
	order.append_array(["btn_certificate", "btn_gallery", "btn_settings", "btn_quit"])
	_dock_order(order)
	var new_bg := UiKit.C_RED if has_save else TITLE_GREEN
	var sb: StyleBoxFlat = newb.get_theme_stylebox("normal")
	sb.bg_color = new_bg
	var sbh: StyleBoxFlat = newb.get_theme_stylebox("hover")
	sbh.bg_color = new_bg.lightened(0.10)
	var sbp: StyleBoxFlat = newb.get_theme_stylebox("pressed")
	sbp.bg_color = new_bg.darkened(0.12)


func _dock_order(names: Array) -> void:
	var row: HBoxContainer = get_node("BtnDock/Row")
	for i in range(names.size()):
		var c: Node = row.get_node(NodePath(str(names[i])))
		if c.get_index() != i:
			row.move_child(c, i)


# ============ 行为 ============
func _on_continue() -> void:
	if not has_save:
		return
	if Game.continue_run():
		# V16-6:旧档不迁移(D-15),续玩也进 V16 新局
		get_tree().change_scene_to_file("res://scenes/v2_slice.tscn")
	else:
		# V13 修复批 P1③（视觉审计 V3）：拒载不再静默——旧版本/损坏档给玩家可见提示弹层
		# （天口径文案：旧版本存档不支持，原档保留；引导「开始新训练」一键开新世）。
		# 登记项修复(fixexamui §八①)后 refresh_all 的 load_run 单调不再清 last_reject,快照仍取在刷前。
		# 兜底:文件在盘但结构坏到 load_run 未记原因时,按 corrupt 呈现(弹层路径必达,拒载场景自洽)。
		var rej: Dictionary = Game.SV.last_reject if Game.SV.last_reject is Dictionary else {}
		if rej.is_empty():
			rej = {"reason": "corrupt", "version": 0}
		refresh_all()
		_reject_note_open(rej)


## V13 修复批 P1③：拒载提示弹层（UiKit.confirm_overlay 复用；确认=开始新训练，取消=知道了）
func _reject_note_open(rej: Dictionary) -> void:
	var ver := int(rej.get("version", 0))
	var body := "检测到旧版本存档（存档格式 v%d，当前 v%d）。\n旧版本存档不支持直接加载，已保留在原位——结局图鉴与跨世进度不受影响。" % [ver, Game.F.VERSION]
	var warn := "点「开始新训练」将开一局新的模拟训练；或点「知道了」稍后处理。"
	if str(rej.get("reason")) == "corrupt":
		body = "检测到存档文件结构损坏，无法加载。\n原档已保留在原位；结局图鉴与跨世进度不受影响。"
		warn = "建议开始新训练；如需保留文件请自行备份存档目录。"
	var rn: Dictionary = UiKit.confirm_overlay(self, "RejectNote", "旧版本存档不支持", body, warn, "开始新训练")
	(rn["cancel"] as Button).text = "知道了"
	(rn["ok"] as Button).pressed.connect(func():
		rn["layer"].hide()
		# V16-6:入口一律进 V16(旧 main 归档不可达)
		get_tree().change_scene_to_file("res://scenes/v2_slice.tscn"))
	(rn["cancel"] as Button).pressed.connect(func(): rn["layer"].hide())
	_show_modal(rn["layer"], get_node("BtnDock/Row/btn_continue"))


func _on_open_certificate() -> void:
	if _training_certificate().is_empty():
		return
	# V16-6:轮回许可(旧成就页)入口一并进 V16;图鉴见判官复盘页
	get_tree().change_scene_to_file("res://scenes/v2_slice.tscn")


func _on_new_life() -> void:
	if has_save:
		# 有档 → 先确认（覆盖警告）
		var cf: Control = get_node("ConfirmNew")
		var round_n := int(float(meta_data.get("life", 1)))
		(cf.get_meta("info") as Label).text = "第 %d 轮训练（%s）尚未完成。\n新开训练会覆盖当前自动存档；累计进度与结局图鉴保留。" % [round_n, _stage_line()]
		_show_modal(cf, get_node("BtnDock/Row/btn_new"))
	else:
		# V16-6(唯一解冻点):新训练进 V16 核心循环(v2_slice);旧 main 归档不可达
		get_tree().change_scene_to_file("res://scenes/v2_slice.tscn")


func _sfx(key: String) -> void:
	# B35b：委托 UiKit.play_sfx（挂 root 播放，切场景瞬间安全；与局内 _sfx 同一入口）
	UiKit.play_sfx(sfx_streams, key)


func _show_modal(layer: Control, opener: Control) -> void:
	layer.set_meta("opener", opener)
	layer.show()
	UiKit.focus_modal(layer)


func _close_modal(layer: Control) -> void:
	layer.hide()
	var opener: Control = layer.get_meta("opener", null)
	if is_instance_valid(opener) and opener.is_visible_in_tree():
		opener.grab_focus()


func _active_modal() -> Control:
	# 清档确认关闭后，设置页仍在。
	for layer_name in [&"ConfirmNew", &"WipeConfirm", &"GuideLayer", &"SettingsLayer", &"GalleryLayer"]:
		var layer: Control = get_node_or_null(NodePath(layer_name))
		if layer != null and layer.is_visible_in_tree():
			return layer
	return null


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed:
		return
	var key: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
	# 在 GUI 消费按键前拦截，图鉴方向键首按与重复走同一路径。
	if key == KEY_F11:
		get_viewport().set_input_as_handled()
		if not event.echo:
			_set_fullscreen(not Game.SET.fullscreen)
		return
	var layer := _active_modal()
	if layer == null:
		return
	match key:
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if not event.echo:
				_close_modal(layer)
		KEY_TAB:
			get_viewport().set_input_as_handled()
			UiKit.focus_modal(layer, -1 if event.shift_pressed else 1)
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
			UiKit.focus_modal(layer)
			var horizontal := key == KEY_LEFT or key == KEY_RIGHT
			# 音量滑杆保留原生左右键，其余方向键不能穿透到下层按钮。
			if horizontal and get_viewport().gui_get_focus_owner() is HSlider:
				return
			get_viewport().set_input_as_handled()
			if horizontal and layer.name == &"GalleryLayer":
				_gallery_move(-1 if key == KEY_LEFT else 1)
			else:
				UiKit.focus_modal(layer, -1 if key == KEY_LEFT or key == KEY_UP else 1)


# ============ 新开确认 ============
func _build_confirm_new() -> void:
	var r := UiKit.confirm_overlay(self, "ConfirmNew", "开始新一轮模拟训练？",
		"", "⚠ 单存档：覆盖后无法找回", "确认新开")
	var layer: Control = r.layer
	layer.set_meta("info", r.info)
	layer.set_meta("cancel", r.cancel)
	layer.set_meta("ok", r.ok)
	(r.ok as Button).pressed.connect(func():
		layer.visible = false
		# V16-6:入口一律进 V16(旧 main 归档不可达)
		get_tree().change_scene_to_file("res://scenes/v2_slice.tscn"))
	(r.cancel as Button).pressed.connect(_close_modal.bind(layer))


# ============ 结局图鉴 ============
func _gallery_records() -> Dictionary:
	return Game.F.ending_archive(meta_data)


func _gallery_order() -> Array:
	return GALLERY_ORDER + Game.F.ENDING_VARIANTS.keys() + [Game.F.ULTIMATE_ENDING]


func _gallery_unlocked_n() -> int:
	return _gallery_records().size()


func _build_gallery() -> void:
	var layer := UiKit.panel(self, "GalleryLayer", Vector2(0, 0), Vector2(1280, 720), "bare")
	layer.visible = false
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	# 纸底
	var paper := ColorRect.new()
	paper.color = UiKit.C_PAPER
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(paper)
	# 顶栏墨底：[← 返回] 结局图鉴 | 已收集 k/13 + 金进度条
	var top := _ink_bar(layer, "Top", Vector2(0, 0), Vector2(1280, 60))
	var back := UiKit.button(top, "← 返回", 15, UiKit.C_BTN_DARK, UiKit.C_FG_LIGHT, true)
	back.position = Vector2(12, 8)
	back.pressed.connect(_close_modal.bind(layer))
	UiKit.title_label(top, "结局图鉴", 20, UiKit.C_FG_LIGHT).position = Vector2(120, 14)
	var prog := UiKit.label(top, "已收集", 15, UiKit.C_GOLD_HI)
	prog.position = Vector2(762, 18)
	var bar_bg := ColorRect.new()
	bar_bg.name = "BarBg"
	bar_bg.color = Color("4b4437")
	bar_bg.position = Vector2(1060, 26)
	bar_bg.size = Vector2(200, 10)
	top.add_child(bar_bg)
	var bar := ColorRect.new()
	bar.name = "Bar"
	bar.color = UiKit.C_GOLD
	bar.position = Vector2(0, 0)
	bar.size = Vector2(0, 10)
	bar_bg.add_child(bar)
	# 底提示条
	var foot := _ink_bar(layer, "Foot", Vector2(0, 684), Vector2(1280, 36))
	UiKit.label(foot, "← → 切换条目　Esc 返回标题", 12, UiKit.C_DIM_FG).position = Vector2(16, 6)
	UiKit.label(foot, "图鉴跨轮次保留 · 重复达成计入次数", 12, UiKit.C_GOLD_HI).position = Vector2(1002, 6)   # V15 D3-C(评审 1.5-k):右下角贴边截断感修——1020→1002 留 14px 右余量(12px×20 字≈250px→尾缘 1262<1280)
	var prev_page := UiKit.button(foot, "上一页", 12, UiKit.C_BTN_DARK, UiKit.C_FG_LIGHT, true)
	prev_page.position = Vector2(510, 3)
	prev_page.pressed.connect(func(): _gallery_page_move(-1))
	var page := UiKit.label(foot, "", 12, UiKit.C_FG_LIGHT)
	page.position = Vector2(585, 7)
	var next_page := UiKit.button(foot, "下一页", 12, UiKit.C_BTN_DARK, UiKit.C_FG_LIGHT, true)
	next_page.position = Vector2(665, 3)
	next_page.pressed.connect(func(): _gallery_page_move(1))
	layer.set_meta("gallery_page", page)
	layer.set_meta("gallery_prev_page", prev_page)
	layer.set_meta("gallery_next_page", next_page)
	# 网格 5 列（格 156×168）
	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.columns = 5
	grid.position = Vector2(16, 76)
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 12)
	layer.add_child(grid)
	# 详情面板（868,76）396×532
	var detail := UiKit.panel(layer, "Detail", Vector2(868, 76), Vector2(396, 532))
	var dsb: StyleBoxFlat = detail.get_theme_stylebox("panel")
	dsb.set_content_margin_all(16)
	dsb.set_corner_radius_all(14)
	dsb.set_border_width_all(3)
	_build_detail(detail)
	layer.set_meta("grid", grid)
	layer.set_meta("progress", prog)
	layer.set_meta("detail", detail)
	layer.set_meta("detail_name", detail.get_meta("name"))
	layer.set_meta("detail_meta", detail.get_meta("statline"))
	_refresh_gallery()


func _cell_of(layer: Control, id: String) -> Control:
	return layer.get_node("Grid").get_node_or_null(NodePath("cell_" + id))


func _build_cell(layer: Control, id: String, unlocked: bool, hidden_card: bool, rec: Dictionary, ed: Dictionary) -> void:
	var grid: Container = layer.get_node("Grid")
	var cell := PanelContainer.new()
	cell.name = "cell_" + id
	cell.custom_minimum_size = Vector2(156, 168)
	var sb := StyleBoxFlat.new()
	sb.set_content_margin_all(10)
	sb.set_corner_radius_all(10)
	if unlocked:
		sb.bg_color = UiKit.C_CARD
		sb.set_border_width_all(3)
		sb.border_color = UiKit.C_GOLD
	else:
		sb.bg_color = Color(UiKit.C_CARD.r, UiKit.C_CARD.g, UiKit.C_CARD.b, 0.55)
		sb.set_border_width_all(2)
		sb.border_color = UiKit.C_GRAY
	cell.add_theme_stylebox_override("panel", sb)
	grid.add_child(cell)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	cell.add_child(vb)
	var icon := UiKit.label(vb, str(ed.get("icon", "❓")) if unlocked else ("？？" if hidden_card else "？"), 30, UiKit.C_RED)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var nm := UiKit.title_label(vb, str(ed.get("name", id)) if unlocked else ("隐藏结局" if hidden_card else "未达成"), 14, UiKit.C_INK)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var stars_l := UiKit.label(vb, UiKit.stars(int(float(ed.get("rank", 0)))) if unlocked else "", 11, PAPER_GOLD)
	stars_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var cond_l := UiKit.label(vb, "", 9, PAPER_SECONDARY)   # V13 修复批 V9：10→9 号消「国际名校+…证书」折行孤字（条件行字号 -1 案）
	cond_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cond_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cond_l.custom_minimum_size = Vector2(136, 0)
	if unlocked:
		cond_l.text = "首次 第 %d 轮 · 达成 ×%d" % [int(rec.first), int(rec.times)]
	else:
		cond_l.text = "多轮训练，让判官记住你的名字" if hidden_card and id == "judge" else str(ed.get("cond", ""))
	cell.set_meta("id", id)
	cell.set_meta("unlocked", unlocked)
	cell.set_meta("hidden", hidden_card)
	cell.set_meta("name_label", nm)
	cell.set_meta("cond_label", cond_l)
	cell.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_select(id))
	cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _build_detail(detail: Control) -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	detail.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	vb.add_child(head)
	var d_icon := UiKit.label(head, "", 26, UiKit.C_INK)
	d_icon.name = "DIcon"
	var d_name := UiKit.title_label(head, "", 22, UiKit.C_INK)
	d_name.name = "DName"
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var badge := UiKit.panel(head, "Badge", Vector2.ZERO, Vector2(0, 0))
	var bsb: StyleBoxFlat = badge.get_theme_stylebox("panel")
	bsb.set_border_width_all(2)
	bsb.border_color = UiKit.C_GOLD
	bsb.set_corner_radius_all(10)
	bsb.content_margin_left = 10
	bsb.content_margin_right = 10
	bsb.content_margin_top = 3
	bsb.content_margin_bottom = 3
	var b_label := UiKit.label(badge, "", 13, PAPER_GOLD)
	b_label.name = "DStamp"
	var d_stars := UiKit.label(vb, "", 13, PAPER_GOLD)
	d_stars.name = "DStars"
	var d_stat := UiKit.label(vb, "", 12, PAPER_SECONDARY)
	d_stat.name = "DStat"
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	var body := VBoxContainer.new()
	body.name = "DBody"
	body.add_theme_constant_override("separation", 8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)
	var prev := UiKit.button(row, "◀ 上一条", 14, UiKit.C_CARD, UiKit.C_INK, true)
	prev.pressed.connect(func(): _gallery_move(-1))
	var next := UiKit.button(row, "下一条 ▶", 14, UiKit.C_CARD, UiKit.C_INK, true)
	next.pressed.connect(func(): _gallery_move(1))
	detail.set_meta("name", d_name)
	detail.set_meta("icon", d_icon)
	detail.set_meta("stars", d_stars)
	detail.set_meta("statline", d_stat)
	detail.set_meta("stamp", b_label)
	detail.set_meta("body", body)


func _section_block(parent: VBoxContainer, title: String, text: String) -> void:
	UiKit.label(parent, title, 14, UiKit.C_RED)
	var l := UiKit.label(parent, text, 12, Color("3a352c"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(340, 0)


func _refresh_gallery() -> void:
	var layer: Control = get_node("GalleryLayer")
	var recs := _gallery_records()
	gallery_ids = _gallery_order()
	gallery_page = -1
	gallery_sel = 0
	for i in range(gallery_ids.size()):
		if recs.has(gallery_ids[i]):
			gallery_sel = i
			break
	var k := recs.size()
	var core: int = Game.F.core_ending_count(recs)
	var core_total: int = Game.F.CORE_ENDINGS.size()
	(layer.get_meta("progress") as Label).text = "已收集 %d / %d　·　核心 %d/%d" % [k, gallery_ids.size(), core, core_total]
	(layer.get_node("Top/BarBg/Bar") as ColorRect).size.x = 200.0 * core / float(core_total)
	_select(str(gallery_ids[gallery_sel]))


func _render_gallery_page(layer: Control, recs: Dictionary, page: int) -> void:
	if page == gallery_page:
		return
	gallery_page = page
	var page_size := GALLERY_ORDER.size()
	var grid: Container = layer.get_node("Grid")
	for c in grid.get_children():
		c.free()
	for id in gallery_ids.slice(page * page_size, (page + 1) * page_size):
		var unlocked: bool = recs.has(id)
		_build_cell(layer, id, unlocked, not unlocked and id in ["judge", Game.F.ULTIMATE_ENDING], recs.get(id, {}), Game.F.ENDINGS[id])
	var total := ceili(float(gallery_ids.size()) / float(page_size))
	(layer.get_meta("gallery_page") as Label).text = "第 %d/%d 页" % [page + 1, total]
	(layer.get_meta("gallery_prev_page") as Button).disabled = page == 0
	(layer.get_meta("gallery_next_page") as Button).disabled = page + 1 >= total


func _gallery_page_move(dir: int) -> void:
	var idx := (gallery_page + dir) * GALLERY_ORDER.size()
	if idx >= 0 and idx < gallery_ids.size():
		_select(str(gallery_ids[idx]))


func _select(id: String) -> void:
	var layer: Control = get_node("GalleryLayer")
	var detail: Control = layer.get_node("Detail")
	var recs := _gallery_records()
	var rec: Dictionary = recs.get(id, {})
	var unlocked: bool = not rec.is_empty()
	var ed: Dictionary = Game.F.ENDINGS.get(id, {})
	gallery_sel = gallery_ids.find(id) if gallery_ids.has(id) else gallery_sel
	_render_gallery_page(layer, recs, floori(float(gallery_sel) / float(GALLERY_ORDER.size())))
	(detail.get_meta("icon") as Label).text = str(ed.get("icon", "❓")) if unlocked else "？"
	(detail.get_meta("name") as Label).text = str(ed.get("name", id)) if unlocked else ("隐藏结局" if id in ["judge", Game.F.ULTIMATE_ENDING] else "未达成")
	(detail.get_meta("stars") as Label).text = ("评级　" + UiKit.stars(int(float(ed.get("rank", 0))))) if unlocked else ""
	var stamp: Label = detail.get_meta("stamp")
	var stat: Label = detail.get_meta("statline")
	stamp.text = ("已收录 ×%d" % int(rec.times)) if unlocked else "未达成"
	# 高亮选中格
	var grid: Container = layer.get_node("Grid")
	for c in grid.get_children():
		if not str(c.name).begins_with("cell_"):
			continue
		var sb: StyleBoxFlat = c.get_theme_stylebox("panel")
		if str(c.name) == "cell_" + id:
			sb.set_border_width_all(4)
			sb.border_color = UiKit.C_GREEN if unlocked else UiKit.C_INK
		else:
			sb.set_border_width_all(3 if bool(c.get_meta("unlocked")) else 2)
			sb.border_color = UiKit.C_GOLD if bool(c.get_meta("unlocked")) else UiKit.C_GRAY
	var body: VBoxContainer = detail.get_meta("body")
	for c in body.get_children():
		c.free()
	if unlocked:
		stat.text = "首次达成 第 %d 轮 · 最高 %d 分 · 最近 第 %d 轮" % [int(rec.first), int(rec.best), int(rec.last)]
		var tex := EndingCardMapScript.ending_card_texture(str(ed.get("art_group", id)))
		if tex != null:
			var art := TextureRect.new()
			art.texture = tex
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			art.custom_minimum_size.y = 126.0
			body.add_child(art)
		_section_block(body, "达成条件", str(ed.get("cond", "")))
		_section_block(body, "本轮训练", str(ed.get("text", "")))
		_section_block(body, "前世对照", str(ed.get("past", "")))
		var beats: Array = ed.get("epilogue", {}).get("beats", []) if ed.get("epilogue") is Dictionary else []
		_section_block(body, "判官尾声", "

".join(beats) if id == Game.F.ULTIMATE_ENDING else (str(beats[0]) if not beats.is_empty() else ""))
	else:
		stat.text = ""
		_section_block(body, "达成条件", str(ed.get("cond", "")) if id != "judge" else "多轮训练，让判官记住你的名字")
		UiKit.label(body, "尚未达成，再试一轮训练", 12, PAPER_SECONDARY)


func _gallery_move(dir: int) -> void:
	var layer: Control = get_node("GalleryLayer")
	if not layer.visible:
		return
	gallery_sel = clampi(gallery_sel + dir, 0, gallery_ids.size() - 1)
	_select(str(gallery_ids[gallery_sel]))
	_sfx("ui_click")


func _open_gallery() -> void:
	_refresh_gallery()
	_show_modal(get_node("GalleryLayer"), get_node("BtnDock/Row/btn_gallery"))


# ============ 设置 ============
func _build_settings() -> void:
	var layer := UiKit.panel(self, "SettingsLayer", Vector2(0, 0), Vector2(1280, 720), "bare")
	layer.visible = false
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var paper := ColorRect.new()
	paper.color = UiKit.C_PAPER
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(paper)
	var top := _ink_bar(layer, "Top", Vector2(0, 0), Vector2(1280, 60))
	var back := UiKit.button(top, "← 返回", 15, UiKit.C_BTN_DARK, UiKit.C_FG_LIGHT, true)
	back.position = Vector2(12, 8)
	back.pressed.connect(_close_modal.bind(layer))
	UiKit.title_label(top, "设置", 20, UiKit.C_FG_LIGHT).position = Vector2(120, 14)
	UiKit.label(top, "改动即时生效 · 自动保存", 13, UiKit.C_GOLD_HI).position = Vector2(1074, 18)
	var foot := _ink_bar(layer, "Foot", Vector2(0, 684), Vector2(1280, 36))
	UiKit.label(foot, "Esc 返回标题", 12, UiKit.C_DIM_FG).position = Vector2(16, 6)
	var reset := UiKit.button(foot, "恢复默认", 13, UiKit.C_BTN_DARK, UiKit.C_DIM_FG, true)
	reset.name = "btn_reset"
	reset.position = Vector2(1186, 2)
	# 中央卡
	var card := UiKit.panel(layer, "Card", Vector2(190, 120), Vector2(900, 480))
	var csb: StyleBoxFlat = card.get_theme_stylebox("panel")
	csb.set_content_margin_all(24)
	csb.set_border_width_all(3)
	csb.set_corner_radius_all(14)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	card.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var hicon := UiKit.label(head, "⚙ 设置", 20, UiKit.C_INK)
	var hsp := Control.new()
	hsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hsp)
	UiKit.label(head, "存档位置　user://（本机）", 12, UiKit.C_GRAY)
	# 音量
	var row_v := HBoxContainer.new()
	row_v.add_theme_constant_override("separation", 14)
	vb.add_child(row_v)
	UiKit.label(row_v, "🔊 音量", 16, UiKit.C_INK).custom_minimum_size = Vector2(150, 0)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.value = Game.SET.volume
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row_v.add_child(slider)
	var vol_tx := UiKit.label(row_v, "%d%%" % Game.SET.volume, 15, UiKit.C_GOLD_TX)
	vol_tx.custom_minimum_size = Vector2(52, 0)
	slider.value_changed.connect(func(v: float):
		Game.SET.set_volume(v)
		vol_tx.text = "%d%%" % int(v))
	# 全屏
	var row_f := HBoxContainer.new()
	row_f.add_theme_constant_override("separation", 14)
	vb.add_child(row_f)
	UiKit.label(row_f, "🖥 全屏", 16, UiKit.C_INK).custom_minimum_size = Vector2(150, 0)
	var fsp = Control.new()
	fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_f.add_child(fsp)
	var check := CheckButton.new()
	check.button_pressed = Game.SET.fullscreen
	row_f.add_child(check)
	check.toggled.connect(_set_fullscreen)
	# 系统入口（meta.uiPro 二段）
	var row_u := HBoxContainer.new()
	row_u.add_theme_constant_override("separation", 14)
	vb.add_child(row_u)
	var u_vb := VBoxContainer.new()
	u_vb.custom_minimum_size = Vector2(150, 0)
	row_u.add_child(u_vb)
	UiKit.label(u_vb, "⏱ 功能显示", 16, UiKit.C_INK)   # 审计：原「系统入口」与右侧「渐进解锁/全部显示」开关文不对题
	UiKit.label(u_vb, "首轮训练先隐藏部分高级功能（如抽取卡）", 12, UiKit.C_GRAY)
	var usp = Control.new()
	usp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_u.add_child(usp)
	var u_row := HBoxContainer.new()
	u_row.add_theme_constant_override("separation", 0)
	row_u.add_child(u_row)
	var u_off := UiKit.button(u_row, "渐进解锁", 13, UiKit.C_NAVY, UiKit.C_CARD, true)
	var u_on := UiKit.button(u_row, "全部显示", 13, UiKit.C_CARD, UiKit.C_INK, true)
	var u_sync := func():
		var pro: bool = Game.meta.get("uiPro") if Game.meta.get("uiPro") is bool else false
		u_off.add_theme_stylebox_override("normal", _seg_sb(UiKit.C_NAVY if not pro else UiKit.C_CARD))
		u_on.add_theme_stylebox_override("normal", _seg_sb(UiKit.C_NAVY if pro else UiKit.C_CARD))
		u_off.add_theme_color_override("font_color", UiKit.C_CARD if not pro else UiKit.C_INK)
		u_on.add_theme_color_override("font_color", UiKit.C_CARD if pro else UiKit.C_INK)
	u_off.pressed.connect(func(): Game.SET.set_ui_pro(false); u_sync.call())
	u_on.pressed.connect(func(): Game.SET.set_ui_pro(true); u_sync.call())
	u_sync.call()
	# 清除存档
	var sep := HSeparator.new()
	vb.add_child(sep)
	var row_w := HBoxContainer.new()
	row_w.add_theme_constant_override("separation", 14)
	vb.add_child(row_w)
	UiKit.label(row_w, "🗑 清除存档", 16, UiKit.C_RED).custom_minimum_size = Vector2(150, 0)
	var wsp = Control.new()
	wsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_w.add_child(wsp)
	UiKit.label(row_w, "删除训练存档、累计进度、结局图鉴和轮回许可，不可恢复", 11, UiKit.C_GRAY)
	var wipe := UiKit.button(row_w, "清除…", 14, UiKit.C_CARD, UiKit.C_RED, true)
	wipe.name = "btn_wipe"
	# 清档确认
	var wr := UiKit.confirm_overlay(self, "WipeConfirm", "清除存档？",
		"将删除训练存档、累计进度、结局图鉴和轮回许可，不可恢复。", "⚠ 不可恢复", "确认清除")
	var wlayer: Control = wr.layer
	wlayer.set_meta("cancel", wr.cancel)
	wlayer.set_meta("ok", wr.ok)
	(wr.ok as Button).pressed.connect(func():
		Game.wipe_saves()
		refresh_all()
		_close_modal(wlayer))
	(wr.cancel as Button).pressed.connect(_close_modal.bind(wlayer))
	wipe.pressed.connect(_show_modal.bind(wlayer, wipe))
	# 恢复默认：只重置音量与全屏，不动 uiPro；同步控件
	reset.pressed.connect(func():
		Game.SET.reset_audio_video()
		slider.set_value_no_signal(Game.SET.volume)
		vol_tx.text = "%d%%" % Game.SET.volume
		_sync_fullscreen())
	layer.move_child(foot, -1)
	layer.set_meta("volume", slider)
	layer.set_meta("fullscreen", check)
	layer.set_meta("wipe", wipe)
	layer.set_meta("reset", reset)


func _seg_sb(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(0)
	sb.set_border_width_all(2)
	sb.border_color = UiKit.C_INK
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


func _open_settings() -> void:
	_sync_fullscreen()
	_show_modal(get_node("SettingsLayer"), get_node("BtnDock/Row/btn_settings"))


func _set_fullscreen(on: bool) -> void:
	Game.SET.set_fullscreen(on)
	_sync_fullscreen()


func _sync_fullscreen() -> void:
	var layer: Control = get_node("SettingsLayer")
	var check: CheckButton = layer.get_meta("fullscreen")
	check.set_pressed_no_signal(Game.SET.fullscreen)


# ============ 玩法指南（正文与局内 ⚙系统 RulesLayer 逐字同源） ============
func _build_guide() -> void:
	var layer := UiKit.panel(self, "GuideLayer", Vector2(0, 0), Vector2(1280, 720), "bare")
	layer.visible = false
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var paper := ColorRect.new()
	paper.color = UiKit.C_PAPER
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(paper)
	var top := _ink_bar(layer, "Top", Vector2(0, 0), Vector2(1280, 60))
	var back := UiKit.button(top, "← 返回", 15, UiKit.C_BTN_DARK, UiKit.C_FG_LIGHT, true)
	back.position = Vector2(12, 8)
	back.pressed.connect(_close_modal.bind(layer))
	UiKit.title_label(top, "玩法指南", 20, UiKit.C_FG_LIGHT).position = Vector2(120, 14)
	# 纸卡 + 滚动正文（样式同局内：节标题 15 砖红 / 正文 12 / 表格行「k　v」）
	var card := PanelContainer.new()
	# 修（UI 审计 2026-12-29）：原 FULL_RECT 锚点 + 手动 size——建卡时父层尺寸未就绪，offset 按零宽算，入场后卡片被撑成
	# 2380×1426（滚动区 1295px 高、屏幕上只见 610px）→ 第七节以后永远滚不到、长行被屏幕右缘截断。改左上角锚点 + 绝对尺寸
	card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	card.position = Vector2(90, 74)
	card.size = Vector2(1100, 632)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = UiKit.C_INK
	sb.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	UiKit.label(vb, "《重开人生：转盘逆袭》PC 版 1.0 · 初一到高三 5 学段 · 每轮训练约 12–15 分钟 · 13 种结局 · 学段资产跨轮次继承", 12, UiKit.C_GRAY)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var secs: Array = RulesBuilder.sections(Game.F)
	for sec in secs:
		var head: Label = UiKit.label(body, str(sec.title), 15, UiKit.C_RED)
		head.name = "Sec_" + str(body.get_child_count())
		var sec_vb := VBoxContainer.new()
		sec_vb.add_theme_constant_override("separation", 3)
		body.add_child(sec_vb)
		for r in sec.rows:
			var txt := ""
			if r is Array:
				txt = "%s　%s" % [str(r[0]), str(r[1])]
			else:
				txt = str(r)
			RulesBuilder.add_row(sec_vb, txt)
	layer.set_meta("section_n", secs.size())


func _open_guide() -> void:
	_show_modal(get_node("GuideLayer"), get_node("btn_guide"))
