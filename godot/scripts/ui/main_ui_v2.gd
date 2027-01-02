extends Control
## MainUIV2 — V16 垂直切片全界面(1280×720;§4.1-3)
## 布局:顶栏(3 状态条+积分+KPI+距考)/中央 5×5 emoji 盘/右窄栏(方法槽+本转流水)/底「摇」大按钮
## 演出:中央大计数器累计滚动+逐格亮起弹整数(可跳过,跳过不吞数值)
## 周末屏:上半三门+下半商店;考试局:目标 HUD+考试牌放 2+Boss 预告
## 纯代码构建子节点;数据全走 EngineV2(引擎无 UI 引用)

const EngineV2 := preload("res://scripts/engine_v2.gd")
const RNG_SCRIPT := preload("res://scripts/rng.gd")

var state: Dictionary = {}
var rng_obj = null
var rng: Callable
var sym_data: Dictionary = {}
var meta_data: Dictionary = {}
var event_data: Dictionary = {}
var exam_table: Dictionary = {}

# ---- 节点引用 ----
var top_labels := {}
var stat_bars := {}
var board_cells: Array = []
var board_root: Control
var right_root: VBoxContainer
var method_box: HBoxContainer
var log_label: RichTextLabel
var spin_btn: Button
var counter_label: Label          # 中央大计数器
var overlay: ColorRect            # 全屏覆盖层(周末屏/考试/事件/结算尾)
var overlay_root: VBoxContainer
var playback_active := false
var playback_skip := false
var decision_count := 0           # 本局有效决策数(§5.1)
var seed_val := 20270103
var pending_event: Dictionary = {}
var exam_pick_card := ""          # 考试牌放置:当前选中的手牌
var shots_dir := "res://ui_review"

func _ready() -> void:
	var S: GDScript = EngineV2
	meta_data = S.meta()
	sym_data = S._sym_data
	event_data = S._event_data
	var Ef := FileAccess.open("res://data_v2/exams_v2.json", FileAccess.READ)
	exam_table = JSON.parse_string(Ef.get_as_text())
	_build_ui()
	start_new_game(seed_val)

# ============ UI 构建 ============
func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("16181f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_build_topbar()
	_build_board()
	_build_right()
	_build_bottom()
	counter_label = Label.new()
	counter_label.add_theme_font_size_override("font_size", 56)
	counter_label.add_theme_color_override("font_color", Color("ffd75e"))
	counter_label.set_anchors_preset(Control.PRESET_CENTER)
	counter_label.position = Vector2(190, 300)
	counter_label.size = Vector2(240, 70)
	counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	counter_label.visible = false
	add_child(counter_label)
	overlay = ColorRect.new()
	overlay.color = Color(0.06, 0.07, 0.1, 0.96)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	add_child(overlay)

func _build_topbar() -> void:
	var bar := HBoxContainer.new()
	bar.position = Vector2(12, 8)
	bar.size = Vector2(1256, 52)
	bar.add_theme_constant_override("separation", 10)
	add_child(bar)
	top_labels.semester = _mk_label("", 16, Color("e8eaf0"))
	bar.add_child(top_labels.semester)
	for key in ["stamina", "mood", "stress"]:
		var vb := VBoxContainer.new()
		var lb := _mk_label(key, 11, Color("9aa2b1"))
		vb.add_child(lb)
		var pb := ProgressBar.new()
		pb.min_value = 0
		pb.max_value = 100
		pb.value = 60
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(110, 14)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("2a2e3a")
		pb.add_theme_stylebox_override("background", sb)
		var sb2 := StyleBoxFlat.new()
		sb2.bg_color = {"stamina": Color("4ade80"), "mood": Color("60a5fa"), "stress": Color("f87171")}[key]
		pb.add_theme_stylebox_override("fill", sb2)
		vb.add_child(pb)
		stat_bars[key] = {"bar": pb, "label": lb}
		bar.add_child(vb)
	top_labels.points = _mk_label("积分 0", 16, Color("ffd75e"))
	bar.add_child(top_labels.points)
	top_labels.kpi = _mk_label("KPI -", 16, Color("e8eaf0"))
	bar.add_child(top_labels.kpi)
	top_labels.exam = _mk_label("", 16, Color("f87171"))
	bar.add_child(top_labels.exam)
	top_labels.cards = _mk_label("", 14, Color("93c5fd"))
	bar.add_child(top_labels.cards)

func _mk_label(text: String, size: int, color: Color) -> Label:
	var lb := Label.new()
	lb.text = text
	lb.add_theme_font_size_override("font_size", size)
	lb.add_theme_color_override("font_color", color)
	return lb

func _build_board() -> void:
	board_root = Control.new()
	board_root.position = Vector2(24, 68)
	board_root.size = Vector2(504, 504)
	add_child(board_root)
	board_cells.resize(25)
	for i in 25:
		var cell := Panel.new()
		var r := i / 5
		var c := i % 5
		cell.position = Vector2(c * 100, r * 100)
		cell.size = Vector2(96, 96)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("222634")
		sb.set_corner_radius_all(8)
		cell.add_theme_stylebox_override("panel", sb)
		var lb := Label.new()
		lb.set_anchors_preset(Control.PRESET_FULL_RECT)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lb.add_theme_font_size_override("font_size", 34)
		cell.add_child(lb)
		var sub := Label.new()
		sub.position = Vector2(4, 66)
		sub.size = Vector2(88, 26)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 12)
		sub.add_theme_color_override("font_color", Color("8b93a5"))
		cell.add_child(sub)
		board_root.add_child(cell)
		board_cells[i] = {"panel": cell, "label": lb, "sub": sub, "style": sb}

func _build_right() -> void:
	right_root = VBoxContainer.new()
	right_root.position = Vector2(548, 68)
	right_root.size = Vector2(712, 504)
	right_root.add_theme_constant_override("separation", 6)
	add_child(right_root)
	var mh := HBoxContainer.new()
	mh.add_child(_mk_label("方法", 14, Color("9aa2b1")))
	method_box = HBoxContainer.new()
	method_box.add_theme_constant_override("separation", 8)
	mh.add_child(method_box)
	right_root.add_child(mh)
	right_root.add_child(HSeparator.new())
	right_root.add_child(_mk_label("本转流水", 14, Color("9aa2b1")))
	log_label = RichTextLabel.new()
	log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_label.add_theme_font_size_override("normal_font_size", 13)
	log_label.append_text("[color=#8b93a5]摇后在这里逐格结算…[/color]")
	right_root.add_child(log_label)

var _theater_folded := true

## 小剧场压缩带(§4.6):高 ≤15% 屏高(108px),空置折叠为一行;阈值/稀有事件展开全高
func _show_theater_band(text: String, expand: bool) -> void:
	for c in right_root.get_children():
		if c.has_meta("theater_band"):
			c.queue_free()
	var band := PanelContainer.new()
	band.set_meta("theater_band", true)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("1d2130")
	style.set_corner_radius_all(6)
	style.border_color = Color("3a3f4d")
	style.set_border_width_all(1)
	band.add_theme_stylebox_override("panel", style)
	band.custom_minimum_size = Vector2(0, 108 if expand else 26)
	var hb := HBoxContainer.new()
	band.add_child(hb)
	var head := _mk_label(("▾ " if expand else "▸ ") + "小剧场", 12, Color("6b7280"))
	hb.add_child(head)
	hb.add_child(_mk_label(text, 12, Color("9aa2b1")))
	right_root.add_child(band)

func _build_bottom() -> void:
	spin_btn = Button.new()
	spin_btn.text = "摇(本周)"
	spin_btn.position = Vector2(24, 596)
	spin_btn.size = Vector2(504, 64)
	spin_btn.add_theme_font_size_override("font_size", 26)
	spin_btn.pressed.connect(_on_spin)
	add_child(spin_btn)
	var hint := _mk_label("一转=一周;摇→看→选", 13, Color("6b7280"))
	hint.position = Vector2(560, 620)
	add_child(hint)


# ============ V16-5 juice:音效分层(程序化 tone,零音频资产) ============
var _sfx_player: AudioStreamPlayer
var _sfg_gen: AudioStreamGenerator
var _sfx_playing := false

func _ensure_sfx() -> void:
	if _sfx_player != null:
		return
	_sfg_gen = AudioStreamGenerator.new()
	_sfg_gen.mix_rate = 22050
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.stream = _sfg_gen
	_sfx_player.volume_db = -10.0
	add_child(_sfx_player)

## kind: pos(正)/neg(负)/big(大数字)/alarm(阈值)
func play_sfx(kind: String) -> void:
	_ensure_sfx()
	if _sfx_playing:
		return
	var freq := 880.0
	var dur := 0.08
	var shape := 0.6
	match kind:
		"pos": freq = 880.0; dur = 0.07
		"neg": freq = 220.0; dur = 0.1; shape = 0.35
		"big": freq = 1320.0; dur = 0.12
		"alarm": freq = 110.0; dur = 0.45; shape = 0.5
	var rate := int(_sfg_gen.mix_rate)
	var n := int(float(rate) * dur)
	_sfx_player.play()
	await get_tree().process_frame
	var pb: AudioStreamGeneratorPlayback = _sfx_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var buf: PackedVector2Array = PackedVector2Array()
	buf.resize(n)
	for i in n:
		var t := float(i) / float(rate)
		var envv := 1.0 - float(i) / float(n)
		var wave := sin(TAU * freq * t)
		if kind == "alarm":
			wave = signf(sin(TAU * freq * t)) * 0.5
		buf[i] = Vector2(wave * envv * shape, wave * envv * shape)
	pb.push_buffer(buf)
	_sfx_playing = true
	get_tree().create_timer(dur + 0.02).timeout.connect(func(): _sfx_playing = false)

## 屏震(阈值事件):board 抖动
func _shake_board() -> void:
	var orig := board_root.position
	var tw := create_tween()
	for i in 6:
		var dx := 8.0 if i % 2 == 0 else -8.0
		tw.tween_property(board_root, "position:x", orig.x + dx, 0.04)
	tw.tween_property(board_root, "position", orig, 0.05)

## 横幅重砸:中央大字落下
func _slam_banner(text: String) -> void:
	var lb := _mk_label(text, 30, Color("ff6b6b"))
	lb.position = Vector2(240, -40)
	lb.size = Vector2(800, 60)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.z_index = 20
	add_child(lb)
	var tw := create_tween()
	tw.tween_property(lb, "position:y", 300.0, 0.25).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.9)
	tw.tween_property(lb, "modulate:a", 0.0, 0.4)
	tw.tween_callback(lb.queue_free)
	play_sfx("alarm")

## 格子弹跳:≥10 金色放大
func _bounce_cell(idx: int, value: int) -> void:
	if idx < 0 or idx >= 25:
		return
	var panel: Panel = board_cells[idx].panel
	if value >= 10:
		panel.modulate = Color(1.35, 1.2, 0.75)
		play_sfx("big")
	elif value > 0:
		panel.modulate = Color(1.15, 1.15, 1.15)
		play_sfx("pos")
	elif value < 0:
		panel.modulate = Color(1.2, 0.85, 0.85)
		play_sfx("neg")
	var tw := create_tween()
	tw.tween_property(panel, "scale", Vector2(1.12, 1.12), 0.08)
	tw.tween_property(panel, "scale", Vector2(1.0, 1.0), 0.12)
	var tw2 := create_tween()
	tw2.tween_interval(0.35)
	tw2.tween_property(panel, "modulate", Color(1, 1, 1), 0.3)

# ============ 局启动/刷新 ============
func start_new_game(seed: int) -> void:
	seed_val = seed
	rng_obj = RNG_SCRIPT.new(seed)
	rng = Callable(rng_obj, "next")
	state = EngineV2.new_state()
	EngineV2.shuffle_board(state, rng)  # 开局即洗盘:玩家首屏见完整盘面
	decision_count = 0
	spin_btn.text = "摇(本周)"
	spin_btn.disabled = false
	refresh_all()
	log_label.clear()
	log_label.append_text("[color=#8b93a5]初一上·第 1 周:摇响开始。[/color]")

func refresh_all() -> void:
	var S := EngineV2
	var sd: Dictionary = S.semester_def(state)
	top_labels.semester.text = "%s·第 %d/%d 周" % [str(sd.get("name", "?")), int(state.get("week", 1)), int(sd.get("weeks", 0))]
	for key in stat_bars.keys():
		var v := int((state.get("stats", {}) as Dictionary).get(key, 0))
		stat_bars[key].bar.value = v
		stat_bars[key].label.text = {"stamina": "体力", "mood": "心情", "stress": "压力"}[key] + " " + str(v)
	top_labels.points.text = "积分 %d" % int(state.get("points", 0))
	top_labels.kpi.text = "本周 KPI %d/%d" % [int((state.get("last_spin", {}) as Dictionary).get("totalExp", 0)), int(S.kpi_of(state))]
	var to_exam := S._weeks_to_exam(state)
	top_labels.exam.text = "距考 %d 周" % to_exam if to_exam >= 0 else ""
	top_labels.cards.text = "考试牌 %d" % int(state.get("exam_cards", 0)) if int(state.get("exam_cards", 0)) > 0 else ""
	_refresh_methods()
	_refresh_board()

func _refresh_methods() -> void:
	for c in method_box.get_children():
		c.queue_free()
	var slot_lb := _mk_label("方法 %d/4" % int((state.get("methods_equipped", []) as Array).size()), 13, Color("9aa2b1"))
	method_box.add_child(slot_lb)
	var pending_ct := (state.get("method_choice_pending", []) as Array).size()
	if pending_ct > 0:
		var pend_lb := _mk_label("待佩戴 %d" % pending_ct, 13, Color("ffd75e"))
		method_box.add_child(pend_lb)
	for mid in state.get("methods_equipped", []):
		var m: Dictionary = _method_def(str(mid))
		var b := Button.new()
		b.text = "%s %s" % [str(m.get("icon", "")), str(m.get("name", mid))]
		b.tooltip_text = str(m.get("effectLine", ""))
		b.custom_minimum_size = Vector2(120, 30)
		method_box.add_child(b)
	var unlocked: Array = state.get("methods_unlocked", [])
	var equipped: Array = state.get("methods_equipped", [])
	for mid in unlocked:
		if equipped.has(mid):
			continue
		var m2 := _method_def(str(mid))
		var b2 := Button.new()
		b2.text = "戴 " + str(m2.get("name", mid))
		b2.tooltip_text = str(m2.get("effectLine", "")) + "(解锁:" + str(m2.get("unlock", {}).get("desc", "")) + ")"
		b2.custom_minimum_size = Vector2(110, 30)
		b2.pressed.connect(_on_equip.bind(str(mid)))
		method_box.add_child(b2)

func _method_def(mid: String) -> Dictionary:
	if _method_cache.is_empty():
		var f := FileAccess.open("res://data_v2/methods_v2.json", FileAccess.READ)
		_method_cache = JSON.parse_string(f.get_as_text())
	return (_method_cache.get("methods", {}) as Dictionary).get(mid, {})

var _method_cache: Dictionary = {}

const SUB_NAMES := {"chinese": "语文", "math": "数学", "english": "英语", "physics": "物理", "chemistry": "化学", "biology": "生物", "politics": "政治", "history": "历史", "geography": "地理"}

func _sub_name(sub: String) -> String:
	return SUB_NAMES.get(sub, sub)

func _on_equip(mid: String) -> void:
	decision_count += 1
	if EngineV2.equip_method(state, mid):
		refresh_all()
		log_label.append_text("\n[color=#4ade80]佩戴方法:%s[/color]" % str(_method_def(mid).get("name", mid)))
	else:
		log_label.append_text("\n[color=#f87171]方法槽已满(2),先卸下再换[/color]")

func _refresh_board(highlight_idx := -1, gained := 0) -> void:
	var S := EngineV2
	var board: Array = state.get("board", [])
	for i in 25:
		var cell: Dictionary = board_cells[i]
		var sid := str(board[i]) if i < board.size() else ""
		var label: Label = cell.label
		var sub: Label = cell.sub
		var sb: StyleBoxFlat = cell.style
		if sid == "":
			label.text = ""
			sub.text = ""
			sb.bg_color = Color("1b1e28")
			continue
		if sid.begins_with("card_"):
			var cid := sid.substr(5)
			var cdef: Dictionary = ((event_data.get("cards", {}) as Dictionary).get(cid, {}) as Dictionary)
			label.text = str(cdef.get("icon", "?"))
			sub.text = str(cdef.get("name", cid))
			sb.bg_color = Color("3b3054")
			continue
		var info: Dictionary = S.sym(sid)
		label.text = str(info.get("icon", "?"))
		sub.text = str(info.get("name", sid))
		var t := str(info.get("type", ""))
		sb.bg_color = {"course": Color("24304a"), "behavior": Color("1f3a2c"), "recover": Color("3a2f1f"), "negative": Color("3a1f24")}.get(t, Color("222634"))
		if str(info.get("rarity", "")) == "star":
			sb.bg_color = Color("4a3f1f")
		if i == highlight_idx:
			sb.bg_color = Color("6b5a24")
			if gained != 0:
				_float_text(board_root, Vector2((i % 5) * 100 + 48, (i / 5) * 100 + 20), ("+%d" % gained) if gained > 0 else str(gained))

func _float_text(parent: Control, pos: Vector2, text: String, color := Color("ffd75e")) -> void:
	var lb := _mk_label(text, 22, color)
	lb.position = pos
	lb.z_index = 10
	parent.add_child(lb)
	var tw := create_tween()
	tw.tween_property(lb, "position:y", pos.y - 40, 0.7)
	tw.parallel().tween_property(lb, "modulate:a", 0.0, 0.7)
	tw.tween_callback(lb.queue_free)

# ============ 摇/结算演出(跳过不吞数值) ============
func _on_spin() -> void:
	if playback_active:
		playback_skip = true
		return
	if bool(state.get("pendingTrackChoose", false)):
		_show_track_choose()
		return
	var phase := str(state.get("phase", ""))
	if phase == "week":
		var res: Dictionary = EngineV2.spin_week(state, rng)
		_play_settlement(res)
	elif phase == "exam":
		_on_exam_spin()

func _play_settlement(res: Dictionary) -> void:
	playback_active = true
	playback_skip = false
	spin_btn.text = "跳过演出"
	spin_btn.disabled = false
	log_label.clear()
	var total := 0
	_refresh_board()
	counter_label.visible = true
	# 逐格演出:每格亮起+弹数(空格跳过;演出只是回放,数值已在 res 里——跳过不吞)
	var delay := 0.14
	var idx := 0
	for c in res.get("cells", []):
		idx += 1
		var cell_total := 0
		for sub in (c.get("gains", {}) as Dictionary).keys():
			cell_total += int(c.gains[sub])
		if playback_skip:
			continue
		_refresh_board(int(c.get("idx", -1)), cell_total)
		_bounce_cell(int(c.get("idx", -1)), cell_total)
		if cell_total > 0:
			total += cell_total
			# 滚数加速曲线:前 60% 慢后 40% 快(ease-out 手感)
			var target := int(total * (1.6 if total < 30 else 1.0))
			counter_label.text = str(mini(target, total)) if total >= 30 else str(total)
			var tsc := create_tween()
			tsc.tween_property(counter_label, "scale", Vector2(1.15, 1.15), 0.06)
			tsc.tween_property(counter_label, "scale", Vector2(1.0, 1.0), 0.1)
			_float_text(board_root, Vector2((int(c.idx) % 5) * 100 + 48, (int(c.idx) / 5) * 100 + 20), "+%d" % cell_total)
		elif int(c.get("cost", {}).size()) > 0:
			var ct := ""
			for k in (c.get("cost", {}) as Dictionary).keys():
				ct += "%s%+d " % [{"stamina": "体", "mood": "心", "stress": "压"}.get(str(k), str(k)), int(c.cost[k])]
			_float_text(board_root, Vector2((int(c.idx) % 5) * 100 + 48, (int(c.idx) / 5) * 100 + 20), ct, Color("f87171"))
		var t := create_tween()
		t.tween_interval(delay)
		await t.finished
	if not playback_skip:
		# 结算尾:计数器落定+KPI 对账横幅
		var t2 := create_tween()
		t2.tween_interval(0.5)
		await t2.finished
	counter_label.visible = false
	# V16-5:阈值事件屏震+横幅重砸
	var slammed := false
	var band_text := ""
	var band_expand := false
	for b in res.get("banners", []):
		if band_text == "":
			band_text = str(b.text)
		if str(b.get("id", "")) in ["crash", "tired", "aversion", "solidify", "sprint_over"] and not slammed:
			_slam_banner(str(b.text))
			_shake_board()
			slammed = true
			band_expand = true
		elif str(b.get("id", "")) == "evolve":
			play_sfx("big")
			band_expand = true
	_show_theater_band(band_text if band_text != "" else "本转风平浪静", band_expand)
	_refresh_all_after_settle(res)
	playback_active = false
	spin_btn.text = "摇(本周)" if str(state.get("phase", "")) != "exam" else spin_btn.text
	_after_settlement(res)

func _refresh_all_after_settle(res: Dictionary) -> void:
	refresh_all()
	var lines: Array = []
	for b in res.get("banners", []):
		lines.append("[color=#ffd75e]%s[/color]" % str(b.text))
	for h in res.get("habitHits", []):
		lines.append("[color=#93c5fd]%s 进度 %d/3(%s)[/color]" % [str(EngineV2.sym(str(h.sid)).get("name", h.sid)), int(h.progress), str(h.condText)])
	for sub in (res.get("expBySub", {}) as Dictionary).keys():
		lines.append("%s +%d" % [_sub_name(str(sub)), int(res.expBySub[sub])])
	if res.has("kpi"):
		if bool(res.get("kpiMet", false)):
			lines.append("[color=#4ade80]KPI 达标:积分 +%d[/color]" % int(res.get("pointsGained", 0)))
		else:
			lines.append("[color=#f87171]KPI 未达:压力 +%d[/color]" % int(res.get("stressKpi", 0)))
	log_label.clear()
	log_label.append_text("\n".join(lines) + "\n")

func _after_settlement(res: Dictionary) -> void:
	# 选科(§4.3:高二上第 1 周前三选一)
	if bool(state.get("pendingTrackChoose", false)):
		_show_track_choose()
		return
	# 方法解锁三选一佩戴(§4.2:待选池非空先弹)
	if not (state.get("method_choice_pending", []) as Array).is_empty():
		_show_method_choice()
		return
	# 事件 30%(≤1/周;与周末事件门共享 weekly 限制)
	if not bool(state.get("event_gate_used", false)):
		var rate := float((meta_data.get("weekend_gate", {}) as Dictionary).get("eventRate", 0.30))
		if float(rng.call()) < rate:
			var ev: Dictionary = EngineV2.roll_event(state, rng)
			if not ev.is_empty():
				state.event_gate_used = true
				_show_event(ev)
				return
	_to_weekend_or_exam()

## 选科三选一(§4.3):改阵容课程符号
func _show_track_choose() -> void:
	overlay.visible = true
	for c in overlay.get_children():
		c.queue_free()
	var vb := VBoxContainer.new()
	vb.position = Vector2(340, 200)
	vb.size = Vector2(600, 320)
	vb.add_theme_constant_override("separation", 10)
	overlay.add_child(vb)
	vb.add_child(_mk_label("选科(改阵容:选科科 ×2 入阵,未选科出阵)", 22, Color("ffd75e")))
	for tid in ["science", "liberal", "mixed"]:
		var t: Dictionary = ((meta_data.get("tracks", {}) as Dictionary).get(tid, {}) as Dictionary)
		var b := Button.new()
		b.text = "%s
%s ×2 入阵;%s 出阵" % [str(t.get("name", "")), "、".join(_sub_names(t.get("add", []))), "、".join(_sub_names(t.get("remove", [])))]
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(_on_track_choose.bind(tid))
		vb.add_child(b)

func _sub_names(ids: Array) -> Array:
	var out: Array = []
	for i in ids:
		out.append(_sub_name(str(i)))
	return out

func _on_track_choose(tid: String) -> void:
	decision_count += 1
	var r: Dictionary = EngineV2.resolve_track_choose(state, tid)
	overlay.visible = false
	refresh_all()
	if bool(r.get("ok", false)):
		log_label.append_text("
[color=#4ade80]选科:%s(%s 入阵)[/color]" % [str(((meta_data.get("tracks", {}) as Dictionary).get(tid, {}) as Dictionary).get("name", "")), "、".join(_sub_names(r.get("subjects", [])))])

## 方法三选一佩戴弹窗(待选池 → 选 1 佩戴;槽满先卸最旧)
func _show_method_choice() -> void:
	overlay.visible = true
	for c in overlay.get_children():
		c.queue_free()
	var pend: Array = state.get("method_choice_pending", [])
	var vb := VBoxContainer.new()
	vb.position = Vector2(340, 200)
	vb.size = Vector2(600, 320)
	vb.add_theme_constant_override("separation", 10)
	overlay.add_child(vb)
	vb.add_child(_mk_label("方法解锁(%d/4 槽,三选一佩戴)" % int(state.get("methods_equipped", []).size()), 22, Color("ffd75e")))
	for mid in pend:
		var m: Dictionary = _method_def(str(mid))
		var b := Button.new()
		var full: bool = int(state.get("methods_equipped", []).size()) >= 4 and not (state.get("methods_equipped", []) as Array).has(mid)
		b.text = "%s %s\n%s%s" % [str(m.get("icon", "")), str(m.get("name", "")), str(m.get("effectLine", "")), "(槽满,佩戴将卸下最旧)" if full else ""]
		b.add_theme_font_size_override("font_size", 15)
		b.disabled = false
		b.pressed.connect(_on_method_choice.bind(str(mid)))
		vb.add_child(b)
	var skip := Button.new()
	skip.text = "暂不佩戴(留在待选池)"
	skip.pressed.connect(func():
		overlay.visible = false
		_to_weekend_or_exam())
	vb.add_child(skip)

func _on_method_choice(mid: String) -> void:
	decision_count += 1
	var equipped: Array = state.get("methods_equipped", [])
	var uneq := ""
	if int(equipped.size()) >= 4 and not equipped.has(mid):
		uneq = str(equipped[0])  # 卸最旧
	var r: Dictionary = EngineV2.resolve_method_choice(state, mid, uneq)
	overlay.visible = false
	refresh_all()
	if bool(r.get("ok", false)):
		log_label.append_text("\n[color=#4ade80]佩戴:%s%s[/color]" % [str(_method_def(mid).get("name", mid)), ("(卸下 " + str(_method_def(str(r.get("unequipped", ""))).get("name", "")) + ")") if uneq != "" else ""])
	_to_weekend_or_exam()

func _show_event(ev: Dictionary) -> void:
	pending_event = ev
	overlay.visible = true
	for c in overlay.get_children():
		c.queue_free()
	var vb := VBoxContainer.new()
	vb.position = Vector2(340, 220)
	vb.size = Vector2(600, 280)
	vb.add_theme_constant_override("separation", 12)
	overlay.add_child(vb)
	var title := _mk_label("%s %s" % [str(ev.get("icon", "")), str(ev.get("name", ""))], 26, Color("ffd75e"))
	vb.add_child(title)
	vb.add_child(_mk_label(str(ev.get("text", "")), 17, Color("e8eaf0")))
	for i in (ev.get("options", []) as Array).size():
		var opt: Dictionary = ev.options[i]
		var b := Button.new()
		b.text = "%s   (%s)" % [str(opt.get("label", "")), str(opt.get("fxText", ""))]
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(_on_event_pick.bind(i))
		vb.add_child(b)

func _on_event_pick(i: int) -> void:
	decision_count += 1
	EngineV2.resolve_event(state, pending_event, i)
	pending_event = {}
	overlay.visible = false
	refresh_all()
	if str(state.get("phase", "")) == "weekend":
		_show_weekend()
	else:
		_to_weekend_or_exam()

func _to_weekend_or_exam() -> void:
	if str(state.get("phase", "")) == "exam":
		_show_exam_intro()
	elif str(state.get("phase", "")) == "weekend":
		_show_weekend()
	elif bool(state.get("game_over", false)):
		_show_game_over()

# ============ 周末屏(D-06:上半三门+下半商店) ============
func _show_weekend() -> void:
	overlay.visible = true
	for c in overlay.get_children():
		c.queue_free()
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 40
	vb.offset_top = 20
	vb.offset_right = -40
	vb.offset_bottom = -20
	vb.add_theme_constant_override("separation", 10)
	overlay.add_child(vb)
	var gates: Array = EngineV2.gate_options(state)
	# 督导任务条(§4.4)
	var mission: Dictionary = state.get("mission_current", {})
	if (mission as Dictionary).is_empty():
		mission = EngineV2.offer_mission(state, rng)
	vb.add_child(_mk_label("督导任务:%s —— %s(下周末检定,达成积分 +15)" % [str(mission.get("name", "")), str(mission.get("desc", ""))], 14, Color("93c5fd")))
	var endshop := " | 章末大商店:免费删 1" if bool(state.get("endSemesterShop", false)) else ""
	vb.add_child(_mk_label("周末安排(选一门)" + endshop, 22, Color("ffd75e")))
	var gate_row := HBoxContainer.new()
	gate_row.add_theme_constant_override("separation", 12)
	vb.add_child(gate_row)
	for g in gates:
		var gb := Button.new()
		var avail := bool(g.get("available", false))
		gb.text = "%s\n%s" % [str(g.get("name", "")), str(g.get("fxText", ""))]
		gb.disabled = not avail
		gb.custom_minimum_size = Vector2(280, 96)
		gb.add_theme_font_size_override("font_size", 16)
		gb.pressed.connect(_on_gate.bind(str(g.get("gate", "")), g))
		gate_row.add_child(gb)
	vb.add_child(HSeparator.new())
	vb.add_child(_mk_label("商店", 22, Color("ffd75e")))
	var shop_row := HBoxContainer.new()
	shop_row.add_theme_constant_override("separation", 12)
	vb.add_child(shop_row)
	var offer: Array = state.get("shop_offer", [])
	if offer.is_empty() and str(state.get("phase", "")) == "weekend":
		offer = EngineV2.shop_offer(state, rng)
	for sid in offer:
		var info: Dictionary = EngineV2.sym(str(sid))
		var sb := Button.new()
		sb.text = "%s %s\n%s" % [str(info.get("icon", "")), str(info.get("name", "")), str(info.get("effectLine", ""))]
		sb.tooltip_text = str(info.get("flavorLine", ""))
		sb.custom_minimum_size = Vector2(220, 96)
		sb.add_theme_font_size_override("font_size", 14)
		# V16-5:稀有边框
		var rar := str(info.get("rarity", ""))
		var sb_style := StyleBoxFlat.new()
		sb_style.bg_color = Color("222634")
		sb_style.set_corner_radius_all(6)
		sb_style.set_border_width_all(2)
		sb_style.border_color = {"rare": Color("f59e0b"), "shop": Color("93c5fd"), "solid": Color("f87171"), "star": Color("ffd75e")}.get(rar, Color("3a3f4d"))
		sb.add_theme_stylebox_override("normal", sb_style)
		sb.pressed.connect(_on_shop_pick.bind(str(sid)))
		shop_row.add_child(sb)
	var op_row := HBoxContainer.new()
	op_row.add_theme_constant_override("separation", 8)
	vb.add_child(op_row)
	var rr := Button.new()
	rr.text = "重掷(10 分)"
	rr.pressed.connect(_on_shop_reroll)
	op_row.add_child(rr)
	var skip := Button.new()
	skip.text = "跳过三选一"
	skip.pressed.connect(_on_shop_skip)
	op_row.add_child(skip)
	var buy_c := Button.new()
	buy_c.text = "订正贴 25 分(清 1 负向)"
	buy_c.pressed.connect(_on_buy_consumable.bind("correction"))
	op_row.add_child(buy_c)
	var buy_r := Button.new()
	buy_r.text = "重摇券 15 分(下转重洗盘)"
	buy_r.pressed.connect(_on_buy_consumable.bind("rerollTicket"))
	op_row.add_child(buy_r)
	var buy_l := Button.new()
	buy_l.text = "锁定券 20 分(指定符号落原位)"
	buy_l.pressed.connect(_on_buy_consumable.bind("lockTicket"))
	op_row.add_child(buy_l)
	if int(state.get("consumables", {}).get("lockTicket", 0)) > 0:
		var use_l := Button.new()
		use_l.text = "用锁定券(点盘上符号)"
		use_l.pressed.connect(_on_lock_mode)
		op_row.add_child(use_l)
	if bool(state.get("endSemesterShop", false)):
		var free_rm := Button.new()
		free_rm.text = "章末免费删 1(点盘上符号)"
		free_rm.pressed.connect(func():
			overlay.visible = false
			_free_remove_mode = true
			log_label.append_text("\n[color=#ffd75e]章末免费删:点盘上一个符号[/color]"))
		op_row.add_child(free_rm)
	var passive_row := HBoxContainer.new()
	vb.add_child(passive_row)
	passive_row.add_child(_mk_label("装备(3 槽,%d/3):" % int((state.get("passives", []) as Array).size()), 13, Color("9aa2b1")))
	for pid in ["study_corner", "fitness_corner", "mood_lamp", "error_board", "word_wall", "tea_set"]:
		var pdef: Dictionary = ((meta_data.get("shop", {}) as Dictionary).get("equipPassives", {}) as Dictionary).get("items", {}).get(str(pid), {}) if (pid == "x" and false) else ((meta_data.get("shop", {}) as Dictionary).get("equipPassives", {}) as Dictionary).get("items", {}).get(str(pid), {})
		if (pdef as Dictionary).is_empty():
			continue
		var pb2 := Button.new()
		var owned: bool = (state.get("passives", []) as Array).has(str(pid))
		pb2.text = "%s %s %d 分
%s" % [str(pdef.get("icon", "")), str(pdef.get("name", "")), int(pdef.get("price", 0)), str(pdef.get("desc", ""))]
		pb2.tooltip_text = str(pdef.get("desc", ""))
		pb2.disabled = owned
		pb2.add_theme_font_size_override("font_size", 11)
		pb2.pressed.connect(_on_buy_passive.bind(str(pid)))
		passive_row.add_child(pb2)
	if int(state.get("consumables", {}).get("correction", 0)) > 0:
		var use_c := Button.new()
		use_c.text = "用订正贴(选盘上负向)"
		use_c.pressed.connect(_on_use_correction_mode)
		op_row.add_child(use_c)
	var next_btn := Button.new()
	next_btn.text = "下一周 →"
	next_btn.add_theme_font_size_override("font_size", 20)
	next_btn.pressed.connect(_on_weekend_done)
	vb.add_child(next_btn)
	# 删符号区(15 分)
	var rm_row := HBoxContainer.new()
	vb.add_child(rm_row)
	var rm := Button.new()
	rm.text = "删符号(15 分:点盘上格子)"
	rm.pressed.connect(func():
		overlay.visible = false
		_remove_mode = true
		log_label.append_text("\n[color=#ffd75e]删符号模式:点盘上一个符号(15 分)[/color]"))
	rm_row.add_child(rm)
	rm_row.add_child(_mk_label("积分 %d" % int(state.get("points", 0)), 14, Color("ffd75e")))
	_remove_mode = false
	_pending_gate_choice = ""

var _remove_mode := false
var _pending_gate_choice := ""

func _on_gate(gate: String, g: Dictionary) -> void:
	decision_count += 1
	if gate == "general":
		EngineV2.apply_gate_general(state)
		_refresh_weekend_after_gate("一般时间:压力 −10 体力 +10 心情 +2")
	elif gate == "exam_prep":
		EngineV2.apply_gate_exam_prep(state)
		_refresh_weekend_after_gate("备考:考试牌 +1,心情 −3")
	elif gate == "event":
		state.event_gate_used = true
		var ev: Dictionary = EngineV2.roll_event(state, rng)
		if ev.is_empty():
			_refresh_weekend_after_gate("事件门:无事发生")
		else:
			overlay.visible = false
			_show_event(ev)
	elif gate == "habit":
		_show_habit_picker(g)

func _refresh_weekend_after_gate(text: String) -> void:
	refresh_all()
	log_label.append_text("\n[color=#4ade80]" + text + "[/color]")

func _show_habit_picker(g: Dictionary) -> void:
	for c in overlay.get_children():
		c.queue_free()
	var vb := VBoxContainer.new()
	vb.position = Vector2(240, 120)
	vb.size = Vector2(800, 420)
	vb.add_theme_constant_override("separation", 8)
	overlay.add_child(vb)
	vb.add_child(_mk_label("习惯(推 +1 / 戒 −2;代价 心情 −3 压力 +3)", 20, Color("ffd75e")))
	for h in g.get("habits", []):
		var row := HBoxContainer.new()
		var info: Dictionary = EngineV2.sym(str(h.sid))
		row.add_child(_mk_label("%s %s %d/3(%s)" % [str(info.get("icon", "")), str(info.get("name", "")), int(h.progress), str(h.condText)], 15, Color("e8eaf0")))
		var kind := str(h.get("kind", ""))
		var pb := Button.new()
		pb.text = "推 +1" if kind != "solidify" else "(负向,建议戒)"
		pb.disabled = kind == "solidify"
		pb.pressed.connect(_on_habit_act.bind(str(h.sid), "push"))
		row.add_child(pb)
		var qb := Button.new()
		qb.text = "戒 −2" if kind == "solidify" else "戒 −2(回退)"
		qb.pressed.connect(_on_habit_act.bind(str(h.sid), "quit"))
		row.add_child(qb)
		vb.add_child(row)
	var back := Button.new()
	back.text = "返回"
	back.pressed.connect(func(): _show_weekend())
	vb.add_child(back)

func _on_habit_act(sid: String, action: String) -> void:
	decision_count += 1
	var r: Dictionary = EngineV2.apply_gate_habit(state, sid, action)
	var txt := "习惯 %s(%s):%s" % [sid, action, str(r.get("resolved", "进度更新"))]
	_show_weekend()
	refresh_all()
	log_label.append_text("\n[color=#93c5fd]" + txt + "[/color]")

func _on_shop_pick(sid: String) -> void:
	decision_count += 1
	if EngineV2.shop_pick(state, sid):
		refresh_all()
		log_label.append_text("\n[color=#4ade80]入阵:%s[/color]" % str(EngineV2.sym(sid).get("name", sid)))
		_show_weekend()

func _on_shop_reroll() -> void:
	decision_count += 1
	if not EngineV2.shop_reroll(state, rng):
		log_label.append_text("\n[color=#f87171]积分不足,重掷失败[/color]")
	_show_weekend()

func _on_shop_skip() -> void:
	decision_count += 1
	EngineV2.shop_skip(state)
	_show_weekend()

func _on_buy_consumable(cid: String) -> void:
	if EngineV2.shop_buy_consumable(state, cid):
		decision_count += 1
		refresh_all()
	_show_weekend()

func _on_use_correction_mode() -> void:
	_remove_mode = false
	_correction_mode = true
	overlay.visible = false
	log_label.append_text("\n[color=#ffd75e]点选盘上的负向/固化符号使用订正贴[/color]")

var _correction_mode := false

var _free_remove_mode := false

func _on_lock_mode() -> void:
	overlay.visible = false
	_lock_mode = true
	log_label.append_text("\n[color=#ffd75e]锁定券模式:点盘上一个符号(下转落回原位)[/color]")

var _lock_mode := false

func _on_buy_passive(pid: String) -> void:
	decision_count += 1
	var r: Dictionary = EngineV2.buy_passive(state, pid)
	_show_weekend()
	if bool(r.get("ok", false)):
		refresh_all()
		log_label.append_text("\n[color=#4ade80]装备:%s[/color]" % str(pid))
	elif str(r.get("reason", "")) == "slots_full":
		log_label.append_text("\n[color=#f87171]装备槽已满(3)[/color]")
	else:
		log_label.append_text("\n[color=#f87171]积分不足[/color]")

func _on_weekend_done() -> void:
	if bool(state.get("examWeekend", false)):
		EngineV2.exam_weekend_done(state)
	else:
		EngineV2.finish_weekend(state)
	overlay.visible = false
	spin_btn.text = "摇(本周)"
	spin_btn.disabled = false
	refresh_all()
	if str(state.get("phase", "")) == "exam":
		_show_exam_intro()
	elif bool(state.get("game_over", false)):
		_show_game_over()

# ============ 考试局(§2.6 最小版) ============
func _show_exam_intro() -> void:
	overlay.visible = true
	for c in overlay.get_children():
		c.queue_free()
	var exam: Dictionary = state.get("exam", {})
	if exam.is_empty():
		EngineV2.start_exam(state, rng)
		exam = state.get("exam", {})
	var vb := VBoxContainer.new()
	vb.position = Vector2(300, 180)
	vb.size = Vector2(680, 360)
	vb.add_theme_constant_override("separation", 12)
	overlay.add_child(vb)
	vb.add_child(_mk_label("%s %s" % [str(exam.get("icon", "")), str(exam.get("name", ""))], 30, Color("ffd75e")))
	var boss: Dictionary = exam.get("boss", {})
	vb.add_child(_mk_label("Boss 规则:%s —— %s" % [str(boss.get("name", "无")), str(boss.get("desc", ""))], 17, Color("f87171")))
	var tgt_lines: Array = []
	for sub in (exam.get("targets", {}) as Dictionary).keys():
		tgt_lines.append("%s 目标 %d" % [_sub_name(str(sub)), int(exam.targets[sub])])
	vb.add_child(_mk_label("、".join(tgt_lines), 17, Color("e8eaf0")))
	vb.add_child(_mk_label("每轮开始放 2 张考试牌入空格;只摇考试科目格;每科累计 ≥ 目标 → 过", 14, Color("9aa2b1")))
	var go := Button.new()
	go.text = "进考场"
	go.add_theme_font_size_override("font_size", 22)
	go.pressed.connect(_on_exam_start)
	vb.add_child(go)

func _on_exam_start() -> void:
	overlay.visible = false
	_show_exam_round()

func _show_exam_round() -> void:
	var exam: Dictionary = state.get("exam", {})
	refresh_all()
	spin_btn.text = "摇(考试第 %d/%d 轮)" % [int(exam.get("round", 0)) + 1, int(exam.get("rounds", 1))]
	spin_btn.disabled = false
	# 手持牌按钮
	for c in right_root.get_children():
		if c.has_meta("exam_hand"):
			c.queue_free()
	var hand: Array = exam.get("hand", [])
	if not hand.is_empty():
		var hb := HBoxContainer.new()
		hb.set_meta("exam_hand", true)
		hb.add_child(_mk_label("考试牌(点牌→点空格):", 13, Color("93c5fd")))
		for cid in hand:
			var cdef: Dictionary = ((exam_table.get("cards", {}) as Dictionary).get(str(cid), {}) as Dictionary)
			var b := Button.new()
			b.text = "%s %s" % [str(cdef.get("icon", "")), str(cdef.get("name", ""))]
			b.tooltip_text = _exam_card_fx_text(str(cid))
			b.pressed.connect(_on_exam_card_pick.bind(str(cid)))
			hb.add_child(b)
		right_root.add_child(hb)
	log_label.clear()
	var hud: Array = []
	for sub in (exam.get("targets", {}) as Dictionary).keys():
		var acc := int(exam.examAcc.get(str(sub), 0))
		var tgt := int(exam.targets[str(sub)])
		hud.append("%s %d/%d·还差 %d" % [_sub_name(str(sub)), acc, tgt, maxi(0, tgt - acc)])
	hud.append("剩 %d 轮" % maxi(0, int(exam.get("rounds", 1)) - int(exam.get("round", 0))))
	log_label.append_text("[color=#ffd75e]" + " · ".join(hud) + "[/color]\n")
	log_label.append_text("[color=#8b93a5]Boss:%s[/color]\n" % str(exam.get("boss", {}).get("desc", "")))

func _exam_card_fx_text(cid: String) -> String:
	var cdef: Dictionary = ((exam_table.get("cards", {}) as Dictionary).get(cid, {}) as Dictionary)
	var fx: Dictionary = cdef.get("fx", {})
	if fx.has("adjExamSubject"):
		return "相邻考试科目 +%d" % int(fx.adjExamSubject)
	if fx.has("adjWeakSubject"):
		return "相邻未达标科 +%d" % int(fx.adjWeakSubject)
	if fx.has("clearCell"):
		return "清除 1 格(体力 +3)"
	if fx.has("retriggerTopCell"):
		return "选 1 个已结算考试科格,重触发一次"
	if fx.has("adjExamSubjectMult"):
		return "相邻考试科目 ×%d;体力 −5" % int(fx.adjExamSubjectMult)
	if fx.has("stats"):
		return "压力 −15"
	return ""

func _on_exam_card_pick(cid: String) -> void:
	exam_pick_card = str(cid)
	log_label.append_text("\n[color=#93c5fd]已选 %s:点一个空格放置[/color]" % cid)

func _on_exam_spin() -> void:
	var exam: Dictionary = state.get("exam", {})
	var res: Dictionary = EngineV2.exam_spin(state, rng)
	_play_settlement_exam(res)

func _play_settlement_exam(res: Dictionary) -> void:
	playback_active = true
	playback_skip = false
	spin_btn.disabled = true
	var total := int(res.get("roundTotal", 0))
	counter_label.visible = true
	counter_label.text = str(total)
	_float_text(board_root, Vector2(252, 240), "+%d 总" % total, Color("ffd75e"))
	var t := create_tween()
	t.tween_interval(0.8)
	await t.finished
	if playback_skip:
		pass
	counter_label.visible = false
	playback_active = false
	refresh_all()
	var exam: Dictionary = state.get("exam", {})
	log_label.clear()
	for b in res.get("banners", []):
		log_label.append_text("[color=#ffd75e]%s[/color]\n" % str(b.text))
	for sub in (res.get("expBySub", {}) as Dictionary).keys():
		log_label.append_text("%s 本轮 +%d(累计 %d/%d)\n" % [_sub_name(str(sub)), int(res.expBySub[sub]), int(exam.examAcc.get(str(sub), 0)), int(exam.targets.get(str(sub), 0))])
	if bool(exam.get("finished", false)):
		state.phase = "exam_result"
		_show_exam_result()
	else:
		_show_exam_round()

func _show_exam_result() -> void:
	var r: Dictionary = EngineV2.exam_next(state)
	overlay.visible = true
	for c in overlay.get_children():
		c.queue_free()
	var vb := VBoxContainer.new()
	vb.position = Vector2(400, 260)
	vb.size = Vector2(480, 200)
	vb.add_theme_constant_override("separation", 12)
	overlay.add_child(vb)
	vb.add_child(_mk_label("通过!" if bool(r.get("passed", false)) else "未通过", 30, Color("4ade80") if bool(r.get("passed", false)) else Color("f87171")))
	vb.add_child(_mk_label(str(r.get("text", "")), 18, Color("e8eaf0")))
	vb.add_child(_mk_label("点击继续", 14, Color("6b7280")))
	var btn := Button.new()
	btn.text = "继续"
	btn.pressed.connect(func():
		overlay.visible = false
		refresh_all()
		if str(state.get("phase", "")) == "weekend":
			_show_weekend()
		elif bool(state.get("game_over", false)):
			_show_game_over()
		else:
			spin_btn.text = "摇(本周)"
			spin_btn.disabled = false)
	vb.add_child(btn)

# ============ 盘面点击(删符号/订正贴/考试牌放格) ============
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position
		if pos.x >= 24 and pos.x < 528 and pos.y >= 68 and pos.y < 572:
			var c := int((pos.x - 24) / 100)
			var r := int((pos.y - 68) / 100)
			_on_board_click(r * 5 + c)

func _on_board_click(idx: int) -> void:
	if overlay.visible:
		return
	var board: Array = state.get("board", [])
	var sid := str(board[idx]) if idx < board.size() else ""
	if exam_pick_card != "":
		if sid == "":
			if EngineV2.exam_place_card(state, exam_pick_card, idx):
				decision_count += 1
				exam_pick_card = ""
				refresh_all()
		return
	if _correction_mode:
		var info := EngineV2.sym(sid)
		var is_neg := str(info.get("type", "")) == "negative" or str(info.get("rarity", "")) == "solid"
		if is_neg:
			var r: Dictionary = EngineV2.use_correction(state, sid)
			_correction_mode = false
			log_label.append_text("\n[color=#4ade80]订正贴:%s(%s)[/color]" % [str(r.get("restored", "")), "回退源符号" if str(r.get("restored", "")) != "" else "移除"])
			refresh_all()
		else:
			log_label.append_text("\n[color=#f87171]订正贴只能对负向/固化符号使用[/color]")
		return
	if _remove_mode:
		if sid != "" and EngineV2.shop_remove(state, sid):
			decision_count += 1
			_remove_mode = false
			refresh_all()
			_show_weekend()
		return
	if _lock_mode:
		if sid != "":
			var lr: Dictionary = EngineV2.use_lock_ticket(state, sid)
			_lock_mode = false
			if bool(lr.get("ok", false)):
				log_label.append_text("\n[color=#4ade80]锁定:%s 下转落回原位[/color]" % str(EngineV2.sym(sid).get("name", sid)))
			else:
				log_label.append_text("\n[color=#f87171]锁定券不可用(%s)[/color]" % str(lr.get("reason", "")))
			refresh_all()
			_show_weekend()
		return
	if _free_remove_mode:
		if sid != "":
			var rosterF: Array = state.get("roster", [])
			while rosterF.has(sid):
				rosterF.erase(sid)
			var boardF: Array = state.get("board", [])
			for i in boardF.size():
				if str(boardF[i]) == sid:
					boardF[i] = ""
			_free_remove_mode = false
			state.endSemesterShop = false
			decision_count += 1
			refresh_all()
			_show_weekend()
		return

# ============ 结局/切片完 ============
func _show_game_over() -> void:
	var reason := str(state.get("game_over_reason", ""))
	var ending_id := EngineV2.judge_ending(state)
	var vm := EngineV2.apply_ending_meta(state, ending_id)
	var ed: Dictionary = _ending_def(ending_id)
	overlay.visible = true
	for c in overlay.get_children():
		c.queue_free()
	var vb := VBoxContainer.new()
	vb.position = Vector2(200, 24)
	vb.size = Vector2(880, 672)
	vb.add_theme_constant_override("separation", 8)
	overlay.add_child(vb)
	vb.add_child(_mk_label("判官复盘 · %s %s" % [str(ed.get("icon", "")), str(ed.get("name", ending_id))], 26, Color("ffd75e")))
	vb.add_child(_mk_label(str(ed.get("text", "")).replace("\n", " "), 13, Color("c8cdd8")))
	# 两账总览
	var cnt: Dictionary = state.get("counters", {})
	var grade_sum := 0
	var lv_table: Array = EngineV2.level_exp_table()
	for sub in (state.get("knowledge", {}) as Dictionary).keys():
		var sexp := int(state.knowledge[sub])
		for i in lv_table.size():
			if sexp >= int(lv_table[i]):
				grade_sum = maxi(grade_sum, 0) if false else grade_sum
		var slv := 0
		for i in lv_table.size():
			if sexp >= int(lv_table[i]):
				slv = i
		grade_sum += slv
	var hell := int(vm.get("hellLevel", 0))
	vb.add_child(_mk_label("学力账:总评 %d/54 · 身心账:崩溃 %d 固化 %d · 终值 体%d 心%d 压%d" % [grade_sum, int(cnt.get("crashCount", 0)), int(cnt.get("solidCount", 0)), int(state.stats.get("stamina", 0)), int(state.stats.get("mood", 0)), int(state.stats.get("stress", 0))], 14, Color("e8eaf0")))
	vb.add_child(_mk_label("周 %d · 留级 %d · 进化 %d · 月考 %d/%d · 期末 %d/%d · 中考复 %d · 高考复 %d" % [
		int(cnt.get("weeksPlayed", 0)), int(cnt.get("retakes", 0)), int(cnt.get("evolveCount", 0)),
		int(cnt.get("examPassMonth", 0)), int(cnt.get("examFailMonth", 0)),
		int(cnt.get("examPassFinal", 0)), int(cnt.get("examFailFinal", 0)),
		int(cnt.get("zhongkaoRetakes", 0)), int(cnt.get("gaokaoRetakes", 0))], 13, Color("9aa2b1")))
	# 习惯清单(D-13)
	var star_line := "习惯:"
	for sid0 in state.get("starred", []):
		star_line += str(EngineV2.sym(str(sid0)).get("name", sid0)) + " "
	if (state.get("starred", []) as Array).is_empty():
		star_line += "(无)"
	vb.add_child(_mk_label(star_line, 13, Color("93c5fd")))
	# 来世建议(两账短板)
	var advice := "来世建议:"
	if grade_sum < 30:
		advice += "学力不足——多囤课程符号,考试前留 2 周备考;"
	if int(cnt.get("crashCount", 0)) >= 1:
		advice += "透支过——压力 >50 就去周末选一般时间;"
	if (state.get("starred", []) as Array).size() < 3:
		advice += "习惯太少——行为符号放在课程旁养 3 转;"
	if advice == "来世建议:":
		advice += "两账俱佳,十八层等你。" if hell >= 18 else "两账俱佳,下一世更难。"
	vb.add_child(_mk_label(advice, 13, Color("93c5fd")))
	# 图鉴/十八层进度
	vb.add_child(_mk_label("图鉴 %d/13 结局 · 十八层 第 %d 层(KPI ×%d%%)" % [(vm.get("endings_seen", {}) as Dictionary).size(), hell, 100 + 20 * hell], 14, Color("ffd75e")))
	var unlocked: Dictionary = vm.get("archives", {})
	var arch_line := "开局档案:"
	for aid in ["scholar_home", "sports_family", "system_legacy"]:
		if bool(unlocked.get(str(aid), false)):
			arch_line += str(EngineV2.archive_defs().get(str(aid), {}).get("name", aid)) + " "
	vb.add_child(_mk_label(arch_line, 13, Color("4ade80") if (unlocked as Dictionary).size() > 0 else Color("6b7280")))
	var restart := Button.new()
	restart.text = "再来一局(选开局档案)"
	restart.add_theme_font_size_override("font_size", 18)
	restart.pressed.connect(func():
		overlay.visible = false
		_show_archive_pick(vm))
	vb.add_child(restart)

func _ending_def(eid: String) -> Dictionary:
	if _ending_cache.is_empty():
		var f := FileAccess.open("res://data/endings.json", FileAccess.READ)
		_ending_cache = JSON.parse_string(f.get_as_text())
	return ((_ending_cache.get("endings", {}) as Dictionary).get(eid, {}) as Dictionary)

var _ending_cache: Dictionary = {}

## 开局档案三选一(已解锁的亮起)
func _show_archive_pick(vm: Dictionary) -> void:
	overlay.visible = true
	for c in overlay.get_children():
		c.queue_free()
	var vb := VBoxContainer.new()
	vb.position = Vector2(340, 220)
	vb.size = Vector2(600, 300)
	vb.add_theme_constant_override("separation", 10)
	overlay.add_child(vb)
	vb.add_child(_mk_label("开局档案(结局解锁)", 22, Color("ffd75e")))
	var unlocked: Dictionary = vm.get("archives", {})
	for aid in ["none", "scholar_home", "sports_family", "system_legacy"]:
		var a: Dictionary = EngineV2.archive_defs().get(str(aid), {})
		var is_unlocked := str(aid) == "none" or bool(unlocked.get(str(aid), false))
		var b := Button.new()
		b.text = "%s %s
%s" % [str(a.get("icon", "")), str(a.get("name", "")), str(a.get("desc", ""))]
		b.disabled = not is_unlocked
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(_on_archive_pick.bind(str(aid)))
		vb.add_child(b)

func _on_archive_pick(aid: String) -> void:
	overlay.visible = false
	start_new_game(seed_val + 13)
	state = EngineV2.start_with_archive(aid)
	EngineV2.shuffle_board(state, rng)
	refresh_all()

func _evo_count() -> int:
	var n := 0
	for sid in state.get("roster", []):
		if str(sid).ends_with("_star"):
			n += 1
	return n

func _solid_count() -> int:
	var n := 0
	for sid in state.get("roster", []):
		var r := str(EngineV2.sym(str(sid)).get("rarity", ""))
		if r == "solid":
			n += 1
	return n
