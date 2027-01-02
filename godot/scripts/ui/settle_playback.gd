class_name SettlePlayback
extends Control
## SettlePlayback — B28 结算逐格连锁演出层（幸运房东式 one-by-one）
## main_ui 以代码实例化（无 .tscn），rect 覆盖棋盘区、置于 board_cells 之上（后 add_child 即在上层）。
## 安全约束：全程不写 Game.state、不发 state_changed、不动 board_cell.gd；
##   对格子本体只动 scale/pivot_offset（每步结束回 Vector2.ONE）；
##   所有 overlay 节点挂本层不挂格子，_refresh 重建格子内容不炸（rect 每步实时取）。
## headless 下 tween 正常跑不跳过（verify_ui_flow 靠它跑通不卡死；无 await 用户输入挂起点）。

# P2 token 收敛：与 UiKit 色板同值的硬编码色改走常量（等价重构，零视觉变化；非色板色保留字面量）
const UiKit := preload("res://scripts/ui/ui_kit.gd")
const C_INK := UiKit.C_INK
const C_RED := UiKit.C_RED
const C_GREEN := UiKit.C_GREEN
const C_GOLD_HI := UiKit.C_GOLD_HI
const C_FG_LIGHT := UiKit.C_FG_LIGHT

const GOLD := C_GOLD_HI   # 金描边（正向/收益步）
const RED := C_RED    # 红描边（负向步）
const INK := C_INK    # 墨底（stat/hobby 飘字、横幅底）
const GREEN := C_GREEN  # 墨绿底（gain 飘字）
const GREY := Color("8a7a5c")  # 灰底（info 飘字）
const CREAM := C_FG_LIGHT  # 米字
const STEP_LEN := 0.42         # 每步基长（下限——步数多的长链不再压得更短，点按跳过兜底）
const STEP_LEN_READABLE := 0.60  # V15 反馈③：每步上限（短链放缓，逐格点亮可读；0.42→最高 0.60）
const STEP_TOTAL_TARGET := 2.6   # V15 反馈③：步进段总时长目标（秒）——interval=clamp(目标/步数, 下限, 上限)
const BANNER_LEN := 1.0        # 横幅步长
const KNOWLEDGE_LEN := 1.25    # 科目到账读数停留

var playing := false
var _cells: Array = []          # main_ui.board_cells（25 个 BoardCell）
var _on_done: Callable = Callable()
var _fired := false            # on_done 只发一次
var _master: Tween = null      # 步进节拍链
var _spawned: Array = []        # 本场自建 tween（skip 时统一 kill；finish 后留残尾自清）
var _arcs: Array = []          # _draw 用弧线状态：{from,to,color,progress,alpha,label}
var _summary: Dictionary = {}  # 收尾中央汇总（旧 totalExp/spGain 或日结 dayText）
var _step_len := STEP_LEN      # V15 反馈③：本场步长（play 时按步数自适应，见 play()）


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = false


# ============ API ============
## steps = engine.settle_steps 产物；cells = main_ui.board_cells；on_done 全链跑完/跳过时回调一次
## 日结 summary 改传日结文案 dayText，汇总先显示，之后才交接到安排卡。
func play(steps: Array, cells: Array, on_done: Callable, summary: Dictionary = {}) -> void:
	if playing:
		return
	playing = true
	_fired = false
	_summary = summary
	mouse_filter = MOUSE_FILTER_STOP
	_cells = cells
	_on_done = on_done
	_clear_overlays()
	for c in _cells:
		if c is Control:
			(c as Control).scale = Vector2.ONE
	if steps.is_empty() and not _summary.has("dayText"):
		_finish()
		return
	var tw := create_tween()
	_master = tw
	var n_steps := 0
	for step in steps:
		if str(step.get("kind")) != "banner":
			n_steps += 1
	# V15 反馈③（天结生效减速可读）：步进间隔参数化自适应——短链放宽到 0.60/步（0.42 时逐格
	# 生效一闪而过看不清）、长链保底 0.42（同旧版节奏，点击跳过兜底）。实测 20 日 dayPlayback
	# 分布 1-10 步、均值 4.95：典型日 ≈0.52/步，步进段 ~2.6s + 读数窗 1.25s ≈3.9s，落在 2-4s 目标带。
	_step_len = clampf(STEP_TOTAL_TARGET / float(maxi(n_steps, 1)), STEP_LEN, STEP_LEN_READABLE)
	for step in steps:
		if str(step.get("kind")) == "banner":
			tw.tween_callback(_do_banner.bind(step))
			tw.tween_interval(BANNER_LEN)
		else:
			tw.tween_callback(_do_step.bind(step))
			tw.tween_interval(_step_len)
	if _summary.has("dayText"):
		tw.tween_callback(_spawn_center_summary)
		tw.tween_interval(KNOWLEDGE_LEN)
	tw.tween_callback(_finish)


## 跳过正常交接；离开当天则只清场，不调用旧盘的回调。
func _skip() -> void:
	if not playing:
		return
	_reset_playback()
	if not _summary.has("dayText"):
		_spawn_center_summary()
	_fire_done()


func cancel() -> void:
	_reset_playback()
	_on_done = Callable()


func _reset_playback() -> void:
	if _master != null:
		_master.kill()
	_master = null
	_clear_overlays()
	for c in _cells:
		if is_instance_valid(c) and c is Control:
			(c as Control).scale = Vector2.ONE
	playing = false
	mouse_filter = MOUSE_FILTER_IGNORE


func _gui_input(event: InputEvent) -> void:
	if not playing:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_skip()


func _unhandled_input(event: InputEvent) -> void:
	if not playing:
		return
	if event is InputEventKey and event.pressed and not event.echo \
			and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER):
		_skip()
		get_viewport().set_input_as_handled()


# ============ 几何：格子 rect 实时换算到本层局部坐标 ============
func _cell_rect(idx: int) -> Rect2:
	if idx < 0 or idx >= _cells.size():
		return Rect2()
	var c := _cells[idx] as Control
	if c == null:
		return Rect2()
	var gr := c.get_global_rect()
	var inv := get_global_transform().affine_inverse()
	return Rect2(inv * gr.position, gr.size)


func _cell_center(idx: int) -> Vector2:
	var r := _cell_rect(idx)
	return r.position + r.size / 2.0


# ============ 单步（course / behavior 共用：点亮 → 弧线 → 飘字 → 进度角标） ============
func _do_step(step: Dictionary) -> void:
	var kind := str(step.get("kind"))
	var idx := int(step.get("idx", -1))
	var rect := _cell_rect(idx)
	if rect.size == Vector2.ZERO:
		return   # 格子不在树/越界：跳过演出不炸
	var is_neg: bool = (kind == "behavior" and not bool(step.get("positive"))) or str(step.get("tone", "")) == "bad"
	var col := RED if is_neg else (Color("87abc9") if bool(step.get("statOnly")) else GOLD)
	# 1) 源格点亮：同 rect 描边 Panel + 源格本体 scale 脉冲（1.0→1.14→1.0，pivot 中心）
	var panel := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(panel)
	var ptw := create_tween()
	_spawned.append(ptw)
	ptw.tween_interval(_step_len)   # V15 反馈③：随本场步长
	ptw.tween_property(panel, "modulate:a", 0.0, 0.15)
	ptw.tween_callback(panel.queue_free)
	var src := _cells[idx] as Control
	if src != null:
		src.pivot_offset = src.size / 2.0
		var stw := create_tween()
		_spawned.append(stw)
		stw.tween_property(src, "scale", Vector2(1.14, 1.14), 0.18)
		stw.tween_property(src, "scale", Vector2.ONE, 0.18)
	# B28b 行为步幽灵符号章：结算时 reclaim 已把行为回池（源格盘上为空），
	# 演出时叠一枚 icon+名 chip 在格内还原「符号在盘上触发→收走」的观感（纯显示，数据 steps 自带）
	if kind == "behavior":
		var chip := PanelContainer.new()
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(1, 1, 1, 0.94)
		csb.border_color = col
		csb.set_border_width_all(2)
		csb.set_corner_radius_all(8)
		csb.set_content_margin_all(4)
		chip.add_theme_stylebox_override("panel", csb)
		var cl := Label.new()
		cl.text = "%s %s" % [str(step.get("icon", "")), str(step.get("name", ""))]
		cl.add_theme_font_size_override("font_size", 11)
		cl.add_theme_color_override("font_color", INK)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.add_child(cl)
		chip.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(chip)
		chip.reset_size()
		var csz := chip.size
		chip.position = Vector2(rect.position.x + rect.size.x / 2.0 - csz.x / 2.0, rect.position.y + rect.size.y - csz.y - 6.0)
		var ctw := create_tween()
		_spawned.append(ctw)
		ctw.tween_interval(_step_len)   # V15 反馈③：随本场步长
		ctw.tween_property(chip, "modulate:a", 0.0, 0.15)
		ctw.tween_callback(chip.queue_free)
	# 2) 相互作用弧线（仅 behavior 步有 targets）：源中心→各目标中心二次贝塞尔，端点小圆点
	var targets: Array = []
	if kind == "behavior":
		targets = step.get("targets") if step.get("targets") is Array else []
		var entries: Array = []
		for tgt in targets:
			entries.append({
				"from": _cell_center(idx),
				"to": _cell_center(int(tgt.get("idx", -1))),
				"color": col,
				"progress": 0.0,
				"alpha": 1.0,
				"label": str(tgt.get("tag", "")),   # V14 v2：弧线中点「+加成/−减益」标注（概念图修饰）
			})
		if not entries.is_empty():
			_arcs.append_array(entries)
			var atw := create_tween()
			_spawned.append(atw)
			var set_progress := func(p: float) -> void:
				for e in entries:
					e["progress"] = p
				queue_redraw()
			var set_alpha := func(a: float) -> void:
				for e in entries:
					e["alpha"] = a
				queue_redraw()
			var drop_arcs := func() -> void:
				for e in entries:
					_arcs.erase(e)
				queue_redraw()
			atw.tween_method(set_progress, 0.0, 1.0, 0.22)
			atw.tween_callback(_pulse_targets.bind(targets))
			atw.tween_interval(0.2)
			atw.tween_method(set_alpha, 1.0, 0.0, 0.15)
			atw.tween_callback(drop_arcs)
	# 3) 飘字（+进度角标）：行为步等弧线画出后再飘；无弧线课程步早飘
	var delay := 0.22 if kind == "behavior" and not targets.is_empty() else 0.08
	var ftw := create_tween()
	_spawned.append(ftw)
	ftw.tween_interval(delay)
	ftw.tween_callback(_spawn_float.bind(step, rect))


func _pulse_targets(targets: Array) -> void:
	for tgt in targets:
		var c := _cells[int(tgt.get("idx", -1))] as Control
		if c == null:
			continue
		c.pivot_offset = c.size / 2.0
		var tw := create_tween()
		_spawned.append(tw)
		tw.tween_property(c, "scale", Vector2(1.08, 1.08), 0.06)
		tw.tween_property(c, "scale", Vector2.ONE, 0.06)


func _spawn_float(step: Dictionary, rect: Rect2) -> void:
	var kind := str(step.get("kind"))
	var text := ""
	var tone := ""
	if kind == "course":
		tone = str(step.get("tone", "info"))
		text = str(step.get("label", ""))
		if text.length() > 16 and not _summary.has("dayText"):
			text = text.substr(0, 16) + "…"
	else:
		tone = "stat" if bool(step.get("statOnly")) else ("gain" if bool(step.get("positive")) else "bad")
		text = "%s %s" % [str(step.get("icon", "")), str(step.get("name", ""))]
		var targets: Array = step.get("targets") if step.get("targets") is Array else []
		if not targets.is_empty():
			text += " ×%d" % targets.size()
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 13)
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(6)
	match tone:
		"gain":
			sb.bg_color = GREEN
			lbl.add_theme_color_override("font_color", CREAM)
		"bad":
			sb.bg_color = RED
			lbl.add_theme_color_override("font_color", CREAM)
		"stat", "hobby":
			sb.bg_color = INK
			lbl.add_theme_color_override("font_color", CREAM)
		_:
			sb.bg_color = GREY
			lbl.add_theme_color_override("font_color", CREAM)
	lbl.add_theme_stylebox_override("normal", sb)
	lbl.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(lbl)
	lbl.reset_size()
	var sz := lbl.size
	lbl.position = Vector2(rect.position.x + rect.size.x / 2.0 - sz.x / 2.0, maxf(2.0, rect.position.y - sz.y - 8.0))
	# 4) 进度角标：习惯 ●track/need（满格 💡已点亮！ 金底）；负面 💢track/need 红底
	var badges: Array = []
	var hab = step.get("habit")
	if hab is Dictionary:
		var track := float(hab.get("track", 0.0))
		var need := float(hab.get("need", 0.0))
		var full := need > 0.0 and track >= need
		var bl := Label.new()
		bl.text = "💡已点亮！" if full else "●%d/%d" % [int(track), int(need)]
		bl.add_theme_font_size_override("font_size", 11)
		var bsb := StyleBoxFlat.new()
		bsb.set_corner_radius_all(8)
		bsb.set_content_margin_all(4)
		bsb.bg_color = GOLD if full else INK
		bl.add_theme_color_override("font_color", INK if full else CREAM)
		bl.add_theme_stylebox_override("normal", bsb)
		bl.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(bl)
		bl.reset_size()
		bl.position = Vector2(lbl.position.x, lbl.position.y + sz.y + 2.0)
		badges.append(bl)
	var neg = step.get("negTrack")
	if neg is Dictionary:
		var bl2 := Label.new()
		bl2.text = "💢%d/%d" % [int(float(neg.get("track", 0.0))), int(float(neg.get("need", 0.0)))]
		bl2.add_theme_font_size_override("font_size", 11)
		var bsb2 := StyleBoxFlat.new()
		bsb2.set_corner_radius_all(8)
		bsb2.set_content_margin_all(4)
		bsb2.bg_color = RED
		bl2.add_theme_color_override("font_color", CREAM)
		bl2.add_theme_stylebox_override("normal", bsb2)
		bl2.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(bl2)
		bl2.reset_size()
		bl2.position = Vector2(lbl.position.x, lbl.position.y + sz.y + 2.0)
		badges.append(bl2)
	# 上浮 20px + 淡出 0.7s 后 free（角标同批淡出）
	var tw := create_tween()
	_spawned.append(tw)
	tw.tween_property(lbl, "position:y", -20.0, 0.7).as_relative()
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.7)
	for b in badges:
		tw.parallel().tween_property(b, "position:y", -20.0, 0.7).as_relative()
		tw.parallel().tween_property(b, "modulate:a", 0.0, 0.7)
	var free_float := func() -> void:
		lbl.queue_free()
		for b in badges:
			b.queue_free()
	tw.tween_callback(free_float)


# ============ 横幅步（习惯点亮/负面固化）——V14 v2 缎带化：点亮金底墨字 / 负面红底米字 ============
func _do_banner(step: Dictionary) -> void:
	var bad := str(step.get("tone", "bad")) == "bad"
	_play_sfx("bad" if bad else "habit")   # B33：点亮琶音 / 负向闷响
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	if bad:
		sb.bg_color = RED
		sb.border_color = Color("7d211d")
	else:
		sb.bg_color = GOLD
		sb.border_color = Color("8a6a1c")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 8
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = str(step.get("text", ""))
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", CREAM if bad else Color("2a2109"))
	p.add_child(l)
	p.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(p)
	p.reset_size()
	var sz := p.size
	p.position = Vector2(size.x / 2.0 - sz.x / 2.0, size.y / 2.0 - sz.y / 2.0)
	p.pivot_offset = sz / 2.0
	p.scale = Vector2(0.8, 0.8)
	# V14 v2 缎带翼：左右三角旗端（亮金/暗红，Poly 贴缎带两端）
	var wing_col := RED if bad else Color("8a6a1c")
	for side in [-1.0, 1.0]:
		var wing := Polygon2D.new()
		var tip := Vector2(size.x / 2.0 + side * (sz.x / 2.0 + 18.0), size.y / 2.0)
		var top := Vector2(size.x / 2.0 + side * (sz.x / 2.0 - 2.0), size.y / 2.0 - sz.y / 2.0 + 6.0)
		var bot := Vector2(size.x / 2.0 + side * (sz.x / 2.0 - 2.0), size.y / 2.0 + sz.y / 2.0 - 6.0)
		wing.polygon = PackedVector2Array([top, tip, bot])
		wing.color = wing_col
		add_child(wing)
		var wtw := create_tween()
		_spawned.append(wtw)
		wtw.tween_interval(BANNER_LEN)
		wtw.tween_property(wing, "modulate:a", 0.0, 0.15)
		wtw.tween_callback(wing.queue_free)
	var tw := create_tween()
	_spawned.append(tw)
	tw.tween_property(p, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.15)
	tw.tween_callback(p.queue_free)


# ============ V14 v2：盘中央金色汇总飘字（「📖 经验 +10.7 ⭐ 积分 +3」，概念图修饰） ============
func _spawn_center_summary() -> void:
	if _summary.is_empty():
		return
	var parts := PackedStringArray()
	var te = _summary.get("totalExp")
	var daily := _summary.has("dayText")
	if daily:
		parts.append(str(_summary.dayText))
	elif te != null:
		parts.append("📖 经验 %s%s" % ["+" if float(te) >= 0.0 else "", str(r1c(float(te)))])
	var sg = _summary.get("spGain")
	if sg != null and float(sg) != 0.0:
		parts.append("⭐ 积分 %s%d" % ["+" if float(sg) >= 0.0 else "", int(float(sg))])
	if parts.is_empty():
		return
	var lbl := Label.new()
	lbl.text = "  ".join(parts)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 17 if daily else 22)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 0.99, 0.97, 0.94)
	sb.border_color = GOLD
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0.72, 0.51, 0.12, 0.45)
	sb.shadow_size = 10
	lbl.add_theme_stylebox_override("normal", sb)
	lbl.add_theme_color_override("font_color", Color("8a6a1c"))
	lbl.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(lbl)
	lbl.reset_size()
	var sz := lbl.size
	lbl.position = Vector2(size.x / 2.0 - sz.x / 2.0, size.y / 2.0 - sz.y / 2.0 - 10.0)
	lbl.pivot_offset = sz / 2.0
	lbl.scale = Vector2(0.7, 0.7)
	var tw := create_tween()
	_spawned.append(tw)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.6)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.5)
	tw.tween_callback(lbl.queue_free)


## r1 局部副本（不依赖引擎）
func r1c(v: float) -> String:
	var s := str(snappedf(v, 0.1))
	return s.trim_suffix(".0")


# ============ 收尾/清场 ============
## B33 横幅音效：一次性 player（流缺失静默跳过；headless 无声不炸）
func _play_sfx(key: String) -> void:
	var path := "res://assets/sfx/%s.wav" % key
	if not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.volume_db = -5.0
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


func _finish() -> void:
	_master = null
	_arcs = []
	queue_redraw()
	playing = false
	mouse_filter = MOUSE_FILTER_IGNORE
	if _summary.has("dayText"):
		_reset_playback()
	else:
		_spawn_center_summary()
	_fire_done()


func _fire_done() -> void:
	if _fired:
		return
	_fired = true
	if _on_done.is_valid():
		_on_done.call()


func _clear_overlays() -> void:
	for t in _spawned:
		if t is Tween:
			(t as Tween).kill()
	_spawned = []
	for c in get_children():
		c.queue_free()
	_arcs = []
	queue_redraw()


# ============ 弧线绘制（overlay 自定义 _draw；V14 v2 加中点标注） ============
func _draw() -> void:
	for a in _arcs:
		var p := float(a.get("progress", 0.0))
		if p <= 0.0:
			continue
		var col: Color = a.get("color")
		col.a *= float(a.get("alpha", 1.0))
		var from: Vector2 = a.get("from")
		var to: Vector2 = a.get("to")
		var ctrl := (from + to) / 2.0 + Vector2(0, 22)   # 控制点=中点下坠 22px
		var seg := 16
		var n: int = maxi(1, int(round(float(seg) * p)))
		var pts := PackedVector2Array()
		pts.resize(n + 1)
		for i in range(n + 1):
			var t := p * float(i) / float(n)
			var omt := 1.0 - t
			pts[i] = omt * omt * from + 2.0 * omt * t * ctrl + t * t * to   # 二次贝塞尔
		draw_polyline(pts, col, 3.0, true)
		draw_circle(pts[n], 4.0, col)   # 端点小圆点
		# V14 v2：弧线中点数值标注（tag 随弧线画出，色同弧、描米底衬保证可读）
		var lbl := str(a.get("label", ""))
		if lbl != "" and p >= 0.6:
			var mid := pts[n / 2] + Vector2(0, -6)
			var fs := 11
			var w := lbl.length() * fs + 8.0
			draw_rect(Rect2(mid - Vector2(w / 2.0, fs), Vector2(w, fs + 4)), Color(1, 0.99, 0.97, 0.85 * float(a.get("alpha", 1.0))), true)
			draw_string(ThemeDB.fallback_font, mid - Vector2(w / 2.0 - 4.0, 1.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
