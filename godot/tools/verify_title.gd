extends SceneTree
## B35 标题画面验收（headless，先于实现编写——验收即规格）：
##   Godot --headless --path godot --script res://tools/verify_title.gd
## 覆盖 spec《2026-12-29-b35-title-screen-design.md》验收 1-9、11（10 存量回归另跑、12 截图另跑）。
## 开头备份 user:// 现有 run / meta / settings → user://_b35_bak/，跑完恢复（存量档不动）。
##
## title_ui.gd 节点约定（实现须一致）：
##   根 Control name="Title"；按钮 btn_continue/btn_new/btn_gallery/btn_settings/btn_quit/btn_guide
##   便签 ArchiveNote（meta: title/info/save）+ EmptyNote；确认层 ConfirmNew（meta: info；按钮 btn_confirm/btn_cancel）
##   清档确认 WipeConfirm（按钮 btn_confirm/btn_cancel）；图鉴 GalleryLayer（meta: grid/progress/detail/detail_name/detail_meta）
##   每格 name="cell_<id>" meta: unlocked/hidden；设置 SettingsLayer（meta: volume/fullscreen/wipe/reset/guide_info）
##   指南 GuideLayer（meta: section_n）；Game.SET（SettingsStore）/ Game.wipe_saves() / Game.reset_ui_flags()

const RUN := "user://fmr_run_v9.json"
const META := "user://fmr_meta_v9.json"
const SETF := "user://fmr_settings_v1.json"
const BAK := "user://_b35_bak/"

var G  # Game 单例
var fails: Array[String] = []


func _initialize() -> void:
	_backup()
	var game_script := load("res://scripts/game.gd")
	var game = Node.new()
	game.set_script(game_script)
	game.name = "Game"
	root.add_child(game)
	await process_frame
	G = root.get_node("Game")
	if G.F == null:
		fails.append("Game 初始化失败")

	await _t1_no_save()
	await _t2_with_save()
	await _t3_continue()
	await _t4_confirm_new()
	await _t5_gallery()
	await _t6_settings()
	await _t7_wipe()
	await _t8_guide()
	await _t9_back_to_title()
	await _t10_keyboard()
	await _t11_certificate()
	await _t12_gallery_reachable()

	_restore()
	if fails.is_empty():
		print("B35 标题验收：全部通过 ✓")
		quit(0)
	else:
		for x in fails:
			printerr("FAIL  %s" % x)
		print("B35 标题验收：失败 %d 项" % fails.size())
		quit(1)


# ============ 备份 / 恢复 ============
func _backup() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BAK))
	for p in [RUN, META, SETF]:
		if FileAccess.file_exists(p):
			var f := FileAccess.open(p, FileAccess.READ)
			var raw := f.get_as_text()
			f.close()
			var b := FileAccess.open(BAK + p.get_file(), FileAccess.WRITE)
			b.store_string(raw)
			b.close()
		elif FileAccess.file_exists(BAK + p.get_file()):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(BAK + p.get_file()))


func _restore() -> void:
	for p in [RUN, META, SETF]:
		_rm(p)
		if FileAccess.file_exists(BAK + p.get_file()):
			var f := FileAccess.open(BAK + p.get_file(), FileAccess.READ)
			var raw := f.get_as_text()
			f.close()
			var w := FileAccess.open(p, FileAccess.WRITE)
			w.store_string(raw)
			w.close()
	_rm(BAK + "marker")  # noop 保目录引用
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BAK))


func _rm(p: String) -> void:
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _rm_all() -> void:
	for p in [RUN, META, SETF]:
		_rm(p)


func _hash(p: String) -> String:
	if not FileAccess.file_exists(p):
		return ""
	var f := FileAccess.open(p, FileAccess.READ)
	var raw := f.get_as_text()
	f.close()
	return str(raw.hash())


# ============ 场景挂载助手 ============
func _clear_world() -> void:
	# 卸掉现有场景（含 change_scene 遗留），回到干净 root
	if current_scene != null and is_instance_valid(current_scene):
		current_scene.queue_free()
	await process_frame
	for c in root.get_children():
		if c.name != "Game":
			c.free()
	await process_frame
	G.state = {}
	G.main_ui = null


func _open_title():
	var sc := load("res://scenes/title.tscn")
	if sc == null:
		fails.append("title.tscn 加载失败")
		return null
	var t = sc.instantiate()
	root.add_child(t)
	current_scene = t
	await process_frame
	await process_frame
	return t


# ============ 标题键盘回归 ============
func _key(code: Key, shift := false, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.shift_pressed = shift
	event.pressed = true
	event.echo = echo
	root.push_input(event)
	if not echo:
		var release := event.duplicate() as InputEventKey
		release.pressed = false
		root.push_input(release)


func _focus_is_in(layer: Control) -> bool:
	var owner := root.gui_get_focus_owner()
	return owner != null and layer.is_ancestor_of(owner)


func _contrast(fg: Color, bg: Color) -> float:
	var bg_lum := bg.srgb_to_linear().get_luminance()
	var fg_lum := bg.blend(fg).srgb_to_linear().get_luminance()
	return (maxf(fg_lum, bg_lum) + 0.05) / (minf(fg_lum, bg_lum) + 0.05)


# ============ 夹具 ============
func _fixture_run() -> Dictionary:
	var meta: Dictionary = G.SV.load_meta()
	meta.storySeen = true
	var rng_obj = load("res://scripts/rng.gd").new(4242)
	var rng := Callable(rng_obj, "next")
	var cr: Dictionary = G.F.create_run(meta, rng)
	var state: Dictionary = cr.state
	G.F.begin_life(state, rng)
	# 推到第 3 天（V12 日循环：日常 3 天走 2 次 next_round=天推进）
	for i in range(2):
		if state.get("questOffer") != null:
			G.F.accept_quest(state, state.questOffer)
		while (state.get("hand") is Array) and not (state.hand as Array).is_empty():
			var emps: Array = G.F.empty_habit_slots(state)
			if emps.is_empty():
				break
			if not G.F.place_hand_card(state, str((state.hand as Array)[0].uid), int(emps[0])).get("ok"):
				break
		G.F.settle_round(state, rng)
		G.F.next_round(state, rng)
	G.SV.save_run(state)
	return state


func _fixture_meta() -> Dictionary:
	var m: Dictionary = G.F.default_meta()
	m.life = 3.0
	m.storySeen = true
	m.endings = [
		{"life": 1.0, "id": "ordinary", "name": "普通本科", "score": 70.0},
		{"life": 2.0, "id": "smallJoy", "name": "小确幸", "score": 60.0},
		{"life": 2.0, "id": "smallJoy", "name": "小确幸", "score": 75.0},
	]
	G.SV.save_meta(m)
	return m


# ============ 1) 无档态 ============
func _t1_no_save() -> void:
	await _clear_world()
	_rm_all()
	G.SET.load_defaults()   # 设置文件也清了：重读默认
	var t = await _open_title()
	if t == null:
		return
	var cont: Button = t.get_node("BtnDock/Row/btn_continue")
	var newb: Button = t.get_node("BtnDock/Row/btn_new")
	if not newb.has_focus():
		fails.append("1 无档：主按钮应默认获焦")
	var disabled_bg := (cont.get_theme_stylebox("disabled") as StyleBoxFlat).bg_color
	var hover_bg := (newb.get_theme_stylebox("hover") as StyleBoxFlat).bg_color
	if _contrast(cont.get_theme_color("font_disabled_color"), disabled_bg) < 4.5 or _contrast(newb.get_theme_color("font_hover_color"), hover_bg) < 4.5:
		fails.append("1 无档：禁用继续按钮与新开按钮悬停态的文字对比应至少 4.5:1")
	if not cont.disabled:
		fails.append("1 无档：继续按钮应禁用")
	if newb.disabled or not str(newb.text).contains("开始模拟训练"):
		fails.append("1 无档：主按钮应为「开始模拟训练」可用，实际「%s」disabled=%s" % [str(newb.text), str(newb.disabled)])
	if not t.get_node("EmptyNote").visible:
		fails.append("1 无档：空档案卡应显示")
	if t.get_node("ArchiveNote").visible:
		fails.append("1 无档：在世档案便签应隐藏")
	if G.SET.volume != 70 or G.SET.fullscreen:
		fails.append("1 无档：设置默认应为 70/关，实际 %s/%s" % [str(G.SET.volume), str(G.SET.fullscreen)])
	print("PASS  1 无档态（继续禁用 / 主按钮新开 / 空档案卡）")
	t.free()
	await process_frame


# ============ 2) 有档态 ============
func _t2_with_save() -> void:
	await _clear_world()
	_fixture_meta()
	_fixture_run()
	var t = await _open_title()
	if t == null:
		return
	var note = t.get_node("ArchiveNote")
	if not note.visible:
		fails.append("2 有档：便签应显示")
	var title_s: String = str(note.get_meta("title").text)
	var info_s: String = str(note.get_meta("info").text)
	if not title_s.contains("训练轮次 · 第 3 轮"):
		fails.append("2 有档：便签应含「训练轮次 · 第 3 轮」，实际「%s」" % title_s)
	if not info_s.contains("初一") or not info_s.contains("第 3 天"): # V12：一转=一天（便签日粒度）
		fails.append("2 有档：便签应含学段与天数，实际「%s」" % info_s)
	var save_s: String = str(note.get_meta("save").text)
	if not save_s.contains("自动存档"):
		fails.append("2 有档：便签应有自动存档时间行，实际「%s」" % save_s)
	var cont = t.get_node("BtnDock/Row/btn_continue")
	if cont.disabled:
		fails.append("2 有档：继续按钮应可用")
	if not t.get_node("BtnDock/Row/btn_gallery").text.contains("2/%d" % G.F.ENDINGS.size()):
		fails.append("2 有档：图鉴按钮应为 2/结局总数，实际「%s」" % str(t.get_node("BtnDock/Row/btn_gallery").text))
	if t.get_node("EmptyNote").visible:
		fails.append("2 有档：空档案卡应隐藏")
	print("PASS  2 有档态（便签学段、周数和轮次 + 继续可用 + 图鉴进度）")
	t.free()
	await process_frame


# ============ 11) 标题许可入口 ============
func _t11_certificate() -> void:
	await _clear_world()
	_rm_all()
	var m: Dictionary = _fixture_meta()
	var t = await _open_title()
	if t == null:
		return
	var cert := t.get_node("BtnDock/Row/btn_certificate") as Button
	var cont := t.get_node("BtnDock/Row/btn_continue") as Button
	if cert.visible:
		fails.append("11 许可：缺字段时应隐藏")
	for invalid in ["无效", {}]:
		m.trainingCertificate = invalid
		G.SV.save_meta(m)
		t.refresh_all()
		if cert.visible:
			fails.append("11 许可：非字典或空字典时应隐藏")
	var rng_obj = load("res://scripts/rng.gd").new(4242)
	var run: Dictionary = G.F.create_run(m, Callable(rng_obj, "next")).state
	var ending: Dictionary = G.F.compute_ending(run, m)
	ending.lifeScore = 100
	ending.mindset = "healthy"
	ending.nextGap = 0
	m.trainingCertificate = {
		"ending": ending,
		"round": 3, "claimed": false, "ceremonySeen": false,
	}
	G.SV.save_meta(m)
	t.refresh_all()
	if not cert.visible or cert.text != "领取轮回许可" or not cont.disabled:
		fails.append("11 许可：无训练档时也可领取，继续仍应禁用")
	_fixture_run()
	m.trainingCertificate.claimed = true
	G.SV.save_meta(m)
	t.refresh_all()
	await process_frame
	await process_frame
	if not cert.visible or cert.text != "查看轮回许可" or cont.disabled:
		fails.append("11 许可：有训练档时可查看，且继续仍可用")
	var dock := t.get_node("BtnDock") as Control
	var row := dock.get_node("Row") as Control
	if not dock.get_global_rect().encloses(row.get_global_rect()) or row.get_combined_minimum_size().x > row.size.x:
		fails.append("11 许可：六个按钮应留在按钮坞内")
	var run_hash := _hash(RUN)
	var meta_hash := _hash(META)
	G.state = {"title_certificate_sentinel": true}
	cert.pressed.emit()
	if not G.open_reincarnation:
		fails.append("11 许可：切场景前应立起 open_reincarnation")
	await process_frame
	await process_frame
	if current_scene == null or str(current_scene.name) != "Main" or G.open_reincarnation:
		fails.append("11 许可：应切到 Main 并消费 open_reincarnation")
	else:
		var layer := current_scene.get_node("EndingLayer") as Control
		if not layer.visible or (layer.get_meta("back") as Button).text != "返回标题":
			fails.append("11 许可：Main 应显示从标题进入的许可页")
	if G.state != {"title_certificate_sentinel": true} or _hash(RUN) != run_hash or _hash(META) != meta_hash:
		fails.append("11 许可：打开时不应改写当前训练状态、run 或 meta")
	await _clear_world()
	print("PASS  11 许可入口（显示条件 / 领看文案 / 按钮坞 / 切场景 / 保留存档）")

# ============ 3) 继续 → 切主场景 ============

func _t3_continue() -> void:
	await _clear_world()
	_fixture_meta()
	_fixture_run()
	var t = await _open_title()
	if t == null:
		return
	t.get_node("BtnDock/Row/btn_continue").pressed.emit()
	await process_frame
	await process_frame
	await process_frame
	if G.state.is_empty():
		fails.append("3 继续：Game.state 应非空")
	if current_scene == null or str(current_scene.name) != "Main":
		fails.append("3 继续：current_scene 应为 Main，实际 %s" % str(current_scene.name if current_scene != null else "null"))
	if is_instance_valid(t):
		fails.append("3 继续：标题节点应已释放")
	print("PASS  3 继续 → main.tscn（state 非空 / 场景已切 / 标题已释放）")


# ============ 4) 新开确认 ============
func _t4_confirm_new() -> void:
	# 4a 有档：点新一世只弹确认，取消不动，确认覆盖
	await _clear_world()
	_fixture_meta()
	var st := _fixture_run()
	var run_hash := _hash(RUN)
	var t = await _open_title()
	if t == null:
		return
	t.get_node("BtnDock/Row/btn_new").pressed.emit()
	await process_frame
	var cf = t.get_node("ConfirmNew")
	if not cf.visible:
		fails.append("4a 有档新开：应弹确认层")
	if not G.state.is_empty():
		fails.append("4a 有档新开：弹确认时不应已开局")
	if _hash(RUN) != run_hash:
		fails.append("4a 有档新开：弹确认时 run 不应被改写")
	if not str(cf.get_meta("info").text).contains("覆盖当前自动存档"):
		fails.append("4a 确认文案应含「覆盖当前自动存档」")
	# 默认焦点在取消（破坏性保护）
	if cf.get_meta("cancel") != null and not (cf.get_meta("cancel") as Button).has_focus():
		fails.append("4a 确认层默认焦点应在「取消」")
	(cf.get_meta("cancel") as Button).pressed.emit()
	await process_frame
	if cf.visible:
		fails.append("4a 取消后确认层应关闭")
	if _hash(RUN) != run_hash:
		fails.append("4a 取消后 run 不应被改写")
	# 确认 → 新局覆盖
	t.get_node("BtnDock/Row/btn_new").pressed.emit()
	await process_frame
	(cf.get_meta("ok") as Button).pressed.emit()
	await process_frame
	await process_frame
	await process_frame
	if G.state.is_empty():
		fails.append("4a 确认后应已开局")
	# 新局从序章起（create_run 初始 phase=story；B34 起序章每世一次，storySeen 档不影响新世重播）
	if str(G.state.get("phase")) != "story":
		fails.append("4a 确认后新局应从序章起，实际 phase=%s" % str(G.state.get("phase")))
	if _hash(RUN) == run_hash:
		fails.append("4a 确认后 run 应被新局覆盖")
	if current_scene == null or str(current_scene.name) != "Main":
		fails.append("4a 确认后应切到 Main")
	print("PASS  4a 有档新开确认（弹层/取消不动/确认覆盖切场景）")

	# 4b 无档：点新一世直接开局
	await _clear_world()
	_rm(RUN)
	var t2 = await _open_title()
	if t2 == null:
		return
	t2.get_node("BtnDock/Row/btn_new").pressed.emit()
	await process_frame
	await process_frame
	if G.state.is_empty():
		fails.append("4b 无档新开：应直接开局")
	if is_instance_valid(t2) and t2.get_node("ConfirmNew").visible:
		fails.append("4b 无档新开：不应弹确认")
	if current_scene == null or str(current_scene.name) != "Main":
		fails.append("4b 无档新开：应切到 Main")
	print("PASS  4b 无档新开直进")


# ============ 5) 结局图鉴 ============
func _t5_gallery() -> void:
	await _clear_world()
	_fixture_meta()   # endings: ordinary ×1 + smallJoy ×2
	var t = await _open_title()
	if t == null:
		return
	t.get_node("BtnDock/Row/btn_gallery").pressed.emit()
	await process_frame
	var gl = t.get_node("GalleryLayer")
	if not gl.visible:
		fails.append("5 图鉴：层应打开")
	var grid: Container = gl.get_meta("grid")
	var n := 0
	for c in grid.get_children():
		if str(c.name).begins_with("cell_"):
			n += 1
	if n != 13:
		fails.append("5 图鉴：应 13 格，实际 %d" % n)
	if not str(gl.get_meta("progress").text).contains("2 / %d" % G.F.ENDINGS.size()):
		fails.append("5 图鉴：进度应 2 / 结局总数，实际「%s」" % str(gl.get_meta("progress").text))
	var cell_o = gl.get_node("Grid/cell_ordinary")
	var cell_j = gl.get_node("Grid/cell_judge")
	var cell_p = gl.get_node("Grid/cell_perfect")
	if not bool(cell_o.get_meta("unlocked")):
		fails.append("5 图鉴：ordinary 应已收录")
	if bool(cell_j.get_meta("unlocked")):
		fails.append("5 图鉴：judge 未达成应标未收录")
	if not bool(cell_j.get_meta("hidden")):
		fails.append("5 图鉴：judge 未收录应标隐藏")
	if str(cell_j.get_meta("name_label").text).contains("判官"):
		fails.append("5 图鉴：隐藏结局不应露名字")
	if str(cell_j.get_meta("cond_label").text).contains("KPI"):
		fails.append("5 图鉴：隐藏结局不应露 cond")
	if str(cell_p.get_meta("cond_label").text).is_empty():
		fails.append("5 图鉴：未达成格应显示 cond")
	var locked_cond: Label = cell_p.get_meta("cond_label")
	var locked_bg := (cell_p.get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	var paper: ColorRect = gl.get_child(0)
	var foot: Panel = gl.get_node("Foot")
	var foot_note := foot.get_child(1) as Label
	var foot_bg := (foot.get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	if _contrast(locked_cond.get_theme_color("font_color"), paper.color.blend(locked_bg)) < 4.5 or _contrast(foot_note.get_theme_color("font_color"), foot_bg) < 4.5:
		fails.append("5 图鉴：未达成条件与底栏提示的文字对比应至少 4.5:1")
	# 详情面板：默认选中第一条已收录（显示序 perfect 未收录 → ordinary）
	var dname := str(gl.get_meta("detail_name").text)
	if not dname.contains("普通本科"):
		fails.append("5 图鉴：详情默认应选中第一条已收录（普通本科），实际「%s」" % dname)
	# 选中 smallJoy：重复达成 ×2（徽章在详情头部的 stamp）
	t._select("smallJoy")
	await process_frame
	var dmeta := str((gl.get_meta("detail") as Control).get_meta("stamp").text)
	if not dmeta.contains("×2"):
		fails.append("5 图鉴：smallJoy 详情应含达成 ×2，实际「%s」" % dmeta)
	(gl.get_meta("gallery_next_page") as Button).pressed.emit()
	await process_frame
	if t.gallery_page != 1 or grid.get_child_count() != 13 or grid.get_node_or_null("cell_pianoEncore") == null:
		fails.append("5 图鉴：下一页应显示第一批经历型结局")
	(gl.get_meta("gallery_next_page") as Button).pressed.emit()
	await process_frame
	if t.gallery_page != 2 or grid.get_node_or_null("cell_rainLucky") == null:
		fails.append("5 图鉴：末页可见幸运尾声")
	# Esc 关层
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	if gl.visible:
		fails.append("5 图鉴：Esc 应关闭图鉴")
	print("PASS  5 结局图鉴（原始结局页 13 格 / 动态进度 / ×2 聚合 / cond / judge 隐藏 / Esc 关）")
	t.free()
	await process_frame


# ============ 6) 设置 ============
func _t6_settings() -> void:
	await _clear_world()
	_rm(SETF)
	var t = await _open_title()
	if t == null:
		return
	t.get_node("BtnDock/Row/btn_settings").pressed.emit()
	await process_frame
	var sl = t.get_node("SettingsLayer")
	if not sl.visible:
		fails.append("6 设置：层应打开")
	var slider: Slider = sl.get_meta("volume")
	if int(slider.value) != 70:
		fails.append("6 设置：音量默认应 70，实际 %s" % str(slider.value))
	# 音量 50 → Master dB
	G.SET.set_volume(50.0)
	await process_frame
	var db := AudioServer.get_bus_volume_db(0)
	if absf(db - linear_to_db(0.5)) > 0.01 or AudioServer.is_bus_mute(0):
		fails.append("6 设置：音量 50 应为 linear_to_db(0.5)，实际 %s dB mute=%s" % [str(db), str(AudioServer.is_bus_mute(0))])
	# 音量 0 → 静音
	G.SET.set_volume(0.0)
	if not AudioServer.is_bus_mute(0):
		fails.append("6 设置：音量 0 应静音 Master")
	# 落盘重读一致
	var f := FileAccess.open(SETF, FileAccess.READ)
	var raw: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	if int(raw.get("volume", -1)) != 0:
		fails.append("6 设置：音量应落盘（实际文件 volume=%s）" % str(raw.get("volume")))
	G.SET.load_defaults()
	if G.SET.volume != 0:
		fails.append("6 设置：重读后音量应 0")
	# 恢复默认（只动音量/全屏）
	sl.get_meta("reset").pressed.emit()
	await process_frame
	if G.SET.volume != 70 or AudioServer.is_bus_mute(0):
		fails.append("6 设置：恢复默认应为 70 / 非静音")
	# 系统入口 → meta.uiPro 落盘
	G.SET.set_ui_pro(true)
	await process_frame
	var mf := FileAccess.open(META, FileAccess.READ)
	var m: Dictionary = JSON.parse_string(mf.get_as_text())
	mf.close()
	if not bool(m.get("uiPro", false)):
		fails.append("6 设置：系统入口应写 meta.uiPro 并落盘")
	# 全屏开关：headless（DisplayServer dummy）下 window.mode 不生效，只验标志翻转；
	# 真窗口模式行为由 _title_shot 真窗口审计覆盖
	G.SET.set_fullscreen(true)
	if not G.SET.fullscreen:
		fails.append("6 设置：全屏标志应翻转")
	if DisplayServer.get_name() != "headless":
		if root.mode != Window.MODE_FULLSCREEN:
			fails.append("6 设置：全屏开关应切 window.mode")
	G.SET.set_fullscreen(false)
	if G.SET.fullscreen:
		fails.append("6 设置：关全屏标志应翻转")
	if DisplayServer.get_name() != "headless" and root.mode != Window.MODE_WINDOWED:
		fails.append("6 设置：关全屏应回窗口")
	print("PASS  6 设置（默认 70/关 / dB 换算 / 0=静音 / 落盘 / 恢复默认 / uiPro / 全屏）")
	t.free()
	await process_frame


# ============ 7) 清除存档 ============
func _t7_wipe() -> void:
	await _clear_world()
	_fixture_meta()
	_fixture_run()
	var settings_hash := _hash(SETF)
	var t = await _open_title()
	if t == null:
		return
	t.get_node("BtnDock/Row/btn_settings").pressed.emit()
	await process_frame
	var sl = t.get_node("SettingsLayer")
	sl.get_meta("wipe").pressed.emit()
	await process_frame
	var wc = t.get_node("WipeConfirm")
	if not wc.visible:
		fails.append("7 清档：应先弹确认")
	if not FileAccess.file_exists(RUN) or not FileAccess.file_exists(META):
		fails.append("7 清档：确认前文件不应被删")
	t.get_node("WipeConfirm").get_meta("ok").pressed.emit()
	await process_frame
	await process_frame
	if FileAccess.file_exists(RUN):
		fails.append("7 清档：run 文件应删除")
	if FileAccess.file_exists(META):
		fails.append("7 清档：meta 文件应删除")
	if not FileAccess.file_exists(SETF) or _hash(SETF) != settings_hash:
		fails.append("7 清档：设置文件应保留")
	if not t.get_node("EmptyNote").visible:
		fails.append("7 清档：标题应回无档态")
	if not t.get_node("BtnDock/Row/btn_continue").disabled:
		fails.append("7 清档：继续按钮应回禁用")
	if wc.visible or not sl.visible or not (sl.get_meta("wipe") as Button).has_focus():
		fails.append("7 清档：确认清除后应回设置，并聚焦清除按钮")
	print("PASS  7 清除存档（确认 / run+meta 删 / settings 留 / 无档态刷新）")
	t.free()
	await process_frame


# ============ 8) 玩法指南 ============
func _t8_guide() -> void:
	await _clear_world()
	var t = await _open_title()
	if t == null:
		return
	t.get_node("btn_guide").pressed.emit()
	await process_frame
	var gd = t.get_node("GuideLayer")
	if not gd.visible:
		fails.append("8 指南：层应打开")
	var n := int(gd.get_meta("section_n"))
	# 局内 RulesLayer 节数（main.tscn 实例对照）
	var main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var rules = main.get_node("RulesLayer")
	var inner_n := 0
	var stack: Array = [rules]
	while not stack.is_empty():
		var c = stack.pop_back()
		if c is VBoxContainer and c.get_parent() is VBoxContainer and c.get_child_count() > 0 and c.get_child(0) is Label:
			inner_n += 1
		for cc in c.get_children():
			stack.append(cc)
	if n != inner_n or n < 11:
		fails.append("8 指南：正文节数应与局内 RulesLayer 一致（title=%d 局内=%d）" % [n, inner_n])
		# 逐字同源抽查：两处都含首节标题与键盘节
		var found_head := _find_label_text(rules, "一、一天怎么过")
		if found_head.is_empty():
			fails.append("8 指南：局内 RulesLayer 首节标题抽查失败")
		if _find_label_text(gd, "一、一天怎么过") != found_head:
			fails.append("8 指南：首节标题与局内不同源")
	main.free()
	t.free()
	await process_frame
	print("PASS  8 玩法指南（开/关 + 节数与局内一致 = %d）" % n)


func _find_label_text(root_node: Node, needle: String) -> String:
	var stack: Array = [root_node]
	while not stack.is_empty():
		var c = stack.pop_back()
		if c is Label and str(c.text).contains(needle):
			return str(c.text)
		for cc in c.get_children():
			stack.append(cc)
	return ""


# ============ 9) 返回标题（复位语义） ============
func _t9_back_to_title() -> void:
	await _clear_world()
	# 模拟局内态：挂 main（其 _ready 注册 Game.main_ui），弄脏 ui_flags
	var main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	if G.main_ui == null:
		fails.append("9 返回标题：main._ready 应注册 Game.main_ui")
	G.ui_flags.shop_open = true
	G.ui_flags.choice_pending = {"type": "choice"}
	G.ui_flags.story_act = 2
	main.free()
	await process_frame
	var t = await _open_title()
	if t == null:
		return
	if G.main_ui != null:
		fails.append("9 返回标题：进标题后 Game.main_ui 应为 null")
	if G.ui_flags.shop_open or G.ui_flags.choice_pending != null or int(G.ui_flags.story_act) != 0:
		fails.append("9 返回标题：ui_flags 应复位，实际 %s" % str(G.ui_flags))
	print("PASS  9 返回标题（main_ui 清空 + ui_flags 复位；局内按钮接线随 main_ui 批另列）")
	t.free()
	await process_frame


# ============ 10) 标题键盘：真实视口派发，不直接调用输入回调 ============
func _t10_keyboard() -> void:
	await _clear_world()
	_rm_all()
	G.SET.load_defaults()
	_fixture_meta()
	_fixture_run()
	var run_hash := _hash(RUN)
	var meta_hash := _hash(META)
	var t = await _open_title()
	if t == null:
		return
	var opener := t.get_node("BtnDock/Row/btn_new") as Button
	opener.grab_focus()
	_key(KEY_ENTER)
	var fresh: Control = t.get_node("ConfirmNew")
	var cancel: Button = fresh.get_meta("cancel")
	var ok: Button = fresh.get_meta("ok")
	if not fresh.visible or not cancel.has_focus():
		fails.append("10 新开确认：Enter 应打开并立即聚焦取消")
	_key(KEY_TAB, true)
	if not ok.has_focus():
		fails.append("10 新开确认：Shift+Tab 应从取消环回确认")
	await process_frame
	if not ok.has_focus():
		fails.append("10 新开确认：延迟操作不应抢回已经移入确认的焦点")
	_key(KEY_TAB)
	if not cancel.has_focus():
		fails.append("10 新开确认：Tab 应从确认环回取消")
	_key(KEY_ESCAPE)
	if fresh.visible or not opener.has_focus():
		fails.append("10 新开确认：Esc 应取消并归还入口焦点")

	var gallery_opener: Button = t.get_node("BtnDock/Row/btn_gallery")
	var gallery: Control = t.get_node("GalleryLayer")
	gallery_opener.pressed.emit()
	var gallery_start := root.gui_get_focus_owner()
	if not _focus_is_in(gallery):
		fails.append("10 图鉴：打开应立即入层获焦")
	_key(KEY_TAB, true)
	if not _focus_is_in(gallery) or root.gui_get_focus_owner() == gallery_start:
		fails.append("10 图鉴：Shift+Tab 应环到层内末项")
	_key(KEY_TAB)
	if root.gui_get_focus_owner() != gallery_start:
		fails.append("10 图鉴：Tab 应环回层内首项")
	var initial: int = t.gallery_sel
	_key(KEY_RIGHT)
	if t.gallery_sel != initial + 1 or not _focus_is_in(gallery):
		fails.append("10 图鉴：首按右键应移动详情一项，且焦点仍在图鉴")
	_key(KEY_LEFT)
	if t.gallery_sel != initial:
		fails.append("10 图鉴：首按左键应回到原条目")
	_key(KEY_LEFT, false, true)
	if t.gallery_sel != initial - 1:
		fails.append("10 图鉴：方向键重复也应逐项移动")
	_key(KEY_ESCAPE)
	if gallery.visible or not gallery_opener.has_focus():
		fails.append("10 图鉴：Esc 应关闭并归还入口焦点")

	var settings_opener: Button = t.get_node("BtnDock/Row/btn_settings")
	var settings: Control = t.get_node("SettingsLayer")
	var fullscreen: CheckButton = settings.get_meta("fullscreen")
	_key(KEY_F11)
	if not G.SET.fullscreen or not fullscreen.button_pressed:
		fails.append("10 设置：标题 F11 应立即同步未打开的全屏开关")
	settings_opener.pressed.emit()
	var settings_start := root.gui_get_focus_owner()
	_key(KEY_TAB, true)
	if not _focus_is_in(settings) or root.gui_get_focus_owner() != settings.get_meta("reset"):
		fails.append("10 设置：Shift+Tab 应环到层内最后的恢复默认")
	_key(KEY_TAB)
	if root.gui_get_focus_owner() != settings_start:
		fails.append("10 设置：Tab 应从末项环到返回按钮")
	_key(KEY_F11, false, true)
	if not G.SET.fullscreen or not fullscreen.button_pressed:
		fails.append("10 设置：F11 兜底应忽略重复按键")
	_key(KEY_F11)
	if G.SET.fullscreen or fullscreen.button_pressed:
		fails.append("10 设置：层内 F11 应同步关全屏")
	fullscreen.grab_focus()
	_key(KEY_SPACE)
	var stored = JSON.parse_string(FileAccess.get_file_as_string(SETF))
	if not fullscreen.button_pressed or not G.SET.fullscreen or not (stored is Dictionary and stored.get("fullscreen") == true):
		fails.append("10 设置：键盘操作开关应同步全屏并落盘")
	(settings.get_meta("reset") as Button).pressed.emit()
	if G.SET.fullscreen or fullscreen.button_pressed:
		fails.append("10 设置：恢复默认也应同步关全屏")

	var wipe: Button = settings.get_meta("wipe")
	wipe.pressed.emit()
	var confirm: Control = t.get_node("WipeConfirm")
	if not (confirm.get_meta("cancel") as Button).has_focus():
		fails.append("10 清档确认：打开应聚焦取消")
	_key(KEY_TAB)
	if not (confirm.get_meta("ok") as Button).has_focus():
		fails.append("10 清档确认：Tab 应在最上层移动")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE, false, true)
	if confirm.visible or not settings.visible or not wipe.has_focus():
		fails.append("10 清档确认：Esc 只关闭确认并还焦清除按钮，长按不关设置")
	_key(KEY_ESCAPE)
	if settings.visible or not settings_opener.has_focus():
		fails.append("10 设置：再次 Esc 应关闭设置并还焦入口")

	var guide_opener: Button = t.get_node("btn_guide")
	var guide: Control = t.get_node("GuideLayer")
	guide_opener.pressed.emit()
	_key(KEY_TAB)
	_key(KEY_TAB, true)
	if not _focus_is_in(guide):
		fails.append("10 指南：Tab 与 Shift+Tab 应始终留在层内")
	_key(KEY_ENTER)
	if guide.visible or not guide_opener.has_focus():
		fails.append("10 指南：返回按钮应关闭并还焦入口")
	guide_opener.pressed.emit()
	_key(KEY_ESCAPE)
	if guide.visible or not guide_opener.has_focus():
		fails.append("10 指南：Esc 应关闭并还焦入口")
	if _hash(RUN) != run_hash or _hash(META) != meta_hash:
		fails.append("10 键盘回归：取消确认及查看各层不应改写 run/meta")
	t.free()
	await process_frame


# ============ V15 D3-C（评审 1.5-k）：图鉴收敛 ============
## 32 格=真实可达池（13 基础+18 变体+1 终局，全部输入面在当前内容表可解析=无死格）；
## cond 全量非空且无「心态崩」类歧义表述；变体 skill/chain+choice/trait/value 逐一查表；
## 右下角底栏提示留右余量（1020→1002 贴边截断修）
func _t12_gallery_reachable() -> void:
	var F = G.F
	var total: int = F.ENDINGS.size()
	if total != 32:
		fails.append("12 图鉴收敛：ENDINGS 库应 13 基础+18 变体+1 终局=32，实际 %d" % total)
	for id in F.ENDINGS:
		if str(F.ENDINGS[id].get("cond", "")).is_empty():
			fails.append("12 图鉴收敛：%s cond 空（未达成卡将无可读条件）" % str(id))
		if str(F.ENDINGS[id].get("cond", "")).contains("心态崩"):
			fails.append("12 图鉴收敛：%s cond 含歧义表述「心态崩」" % str(id))
	# 变体输入面存活（真实可达池前提）：任何一项查不到表=死格→须从图鉴移除或修内容
	var valid_choice_ids := {}
	for step_id in F.CHAIN_EVENTS:
		var step: Dictionary = F.CHAIN_EVENTS[step_id]
		for key in ["choices", "options"]:
			var arr: Array = step.get(key) if step.get(key) is Array else []
			for o in arr:
				if o is Dictionary and o.has("id"):
					valid_choice_ids[str(o.id)] = true
	var n_variant := 0
	for vid in F.ENDING_VARIANTS:
		n_variant += 1
		var w: Dictionary = F.ENDING_VARIANTS[vid].get("when", {})
		if w.has("skill") and not F.INTEREST_CLASSES.has(str(w.skill)):
			fails.append("12 图鉴收敛：变体 %s skill「%s」不在兴趣班表（死格）" % [str(vid), str(w.skill)])
		if w.has("chain"):
			if not F.EVENT_CHAINS.has(str(w.chain)):
				fails.append("12 图鉴收敛：变体 %s chain「%s」不在事件链表（死格）" % [str(vid), str(w.chain)])
			elif not valid_choice_ids.has(str(w.get("choice", ""))):
				fails.append("12 图鉴收敛：变体 %s choice「%s」不在链选项集（死格）" % [str(vid), str(w.get("choice", ""))])
		if w.has("trait") and not F.HIDDEN_TRAITS.has(str(w.trait)):
			fails.append("12 图鉴收敛：变体 %s trait「%s」不在隐藏特质表（死格）" % [str(vid), str(w.trait)])
		if w.has("value") and not ["achievement", "freedom", "connection"].has(str(w.value)):
			fails.append("12 图鉴收敛：变体 %s value「%s」不在价值观键集（死格）" % [str(vid), str(w.value)])
	if n_variant != 18:
		fails.append("12 图鉴收敛：变体应 18 条，实际 %d" % n_variant)
