extends SceneTree
## V13 批 4 卡片化验收(headless):
##   scratch=$(mktemp -d "${TMPDIR:-/tmp}/godot-batch4.XXXXXX")
##   APPDATA=$(cygpath -am "$scratch") Godot --headless --path godot --script res://tools/verify_v13_batch4.gd
## 窗口截图(选校卡/结局卡/徽章位)——去掉 --headless 并追加 `-- --capture`:
##   APPDATA=$(cygpath -am "$scratch") Godot --path godot --script res://tools/verify_v13_batch4.gd -- --capture
## 帧入 godot/ui_review/batch4_*.png(报告引用)。
## 覆盖:
##   §A 映射表静态:结局卡 13 条(存在/16:9/情绪色)/徽章 13 族×3 档=39 条(存在)/回退 null
##   §B methodBeat 嵌套位(遗留钉子):顶层无/epilogue 嵌套有/引擎 6 拍渲染 %s 替换
##   §C 选校卡片化:6 卡渲染(门槛/校风/可得物品)+报考契约(按钮文字/pick/confirm)+保底报考
##   §D 结局卡片化:三段卡(卡面情绪色框/methodBeat/前世对照)+缺图回退(卡框隐藏 emoji 旧链保留)+许可查看视图
##   §E 徽章挂 UI:两处展示位(习惯栏 chips/盘外驱动槽)档位图正确+未注册族回退 emoji 默认框
## 零引擎改动断言口径:本脚本只读引擎公开 API(F.* / game.*),不写引擎状态机。

const MAIN := "res://scenes/main.tscn"
const ECM := preload("res://scripts/ui/ending_card_map.gd")
const HBM := preload("res://scripts/ui/habit_badge_map.gd")
const SHOT_DIR := "res://ui_review"

var G   # Game 单例(--script 模式手动挂载)
var main: Node = null
var capture := false
var fails: Array[String] = []
var checks := 0


func _initialize() -> void:
	# APPDATA 隔离纪律(verify_secondary_ui 同款):拒绝脏档——本脚本 SV.save_meta 落盘
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path().trim_suffix("/")
	var user_dir := ProjectSettings.globalize_path("user://").replace("\\", "/").simplify_path().trim_suffix("/")
	if not appdata.get_file().begins_with("godot-batch4.") or not DirAccess.dir_exists_absolute(appdata) \
			or not user_dir.to_lower().begins_with(appdata.to_lower() + "/"):
		_setup_error("Refusing to run: use a fresh godot-batch4.* APPDATA; user:// is %s" % user_dir)
		return
	capture = "--capture" in OS.get_cmdline_user_args()
	if capture and DisplayServer.get_name() == "headless":
		_setup_error("--capture requires the windowed renderer (drop --headless)")
		return
	print("Isolated user:// = %s" % user_dir)
	await process_frame
	var watchdog := Timer.new()
	watchdog.one_shot = true
	watchdog.timeout.connect(func(): _setup_error("verify_v13_batch4 timed out"))
	root.add_child(watchdog)
	watchdog.start(90.0)
	# Game 桥:--script 模式下 project.godot 的 autoload Game 实际已实例化(4.5 实测)——
	# 直接取用 root/Game;只有缺席时才手动挂载(verify_ui_flow 旧注释误导,双实例会分叉状态)
	G = root.get_node_or_null("Game")
	if G == null:
		G = Node.new()
		G.name = "Game"
		G.set_script(load("res://scripts/game.gd"))
		root.add_child(G)
	await process_frame
	if G.F == null or G.SV == null:
		_setup_error("Game did not initialize")
		return
	# ---- §A 映射表静态 ----
	_a_map_statics()
	# ---- §B methodBeat 嵌套位 ----
	_b_methodbeat_nesting()
	# ---- UI 节(挂主场景) ----
	var scene := load(MAIN)
	if scene == null or scene.instantiate().get_script() == null:
		_setup_error("main.tscn 加载失败")
		return
	if not await _load_main():
		return
	await _c_school_cards()
	await _d_ending_cards()
	await _e_badge_ui()
	watchdog.queue_free()
	if is_instance_valid(current_scene):
		unload_current_scene()
	await process_frame
	_finish()


func _setup_error(msg: String) -> void:
	printerr("SETUP_ERROR  %s" % msg)
	quit(2)


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		fails.append(label)
	return ok


func _finish() -> void:
	if fails.is_empty():
		print("BATCH4: %d checks, 0 failures — ALL PASS" % checks)
		quit(0)
	else:
		for x in fails:
			printerr("FAIL  %s" % x)
		print("BATCH4: %d checks, %d failures" % [checks, fails.size()])
		quit(1)


# ============ §A 映射表静态 ============
func _a_map_statics() -> void:
	var ending_keys: Array = G.F.D.endings.endings.keys()
	ending_keys.sort()
	var map_ids: Array = ECM.ENDING_IDS.duplicate()
	map_ids.sort()
	_check(map_ids == ending_keys and map_ids.size() == 13,
		"§A ENDING_IDS 与引擎 ENDINGS 键集相等(13):map=%s engine=%s" % [str(map_ids), str(ending_keys)])
	for eid in ECM.ENDING_IDS:
		var path := ECM.ending_card_path(eid)
		_check(path != "", "§A %s 卡面路径非空" % eid)
		_check(ResourceLoader.exists(path, "Texture2D"), "§A %s 卡面文件存在 %s" % [eid, path])
		var tex := ECM.ending_card_texture(eid)
		_check(tex != null, "§A %s 卡面可加载" % eid)
		if tex != null:
			# 量产批 2 产物 1028×578(16:9 中心裁)——尺寸逐张断言
			_check(tex.get_width() == 1028 and tex.get_height() == 578,
				"§A %s 卡面 1028×578,实际 %dx%d" % [eid, tex.get_width(), tex.get_height()])
		_check(ECM.mood_color(eid) != ECM.MOOD_FALLBACK, "§A %s 情绪色已定调(非兜底)" % eid)
	# 回退链:id 未注册 → 路径空/纹理 null/色走兜底(emoji 旧链保留的依据)
	_check(ECM.ending_card_path("no_such_end") == "", "§A 未注册 id 路径空")
	_check(ECM.ending_card_texture("no_such_end") == null, "§A 未注册 id 纹理 null(回退链)")
	_check(ECM.mood_color("no_such_end") == ECM.MOOD_FALLBACK, "§A 未注册 id 情绪色兜底")
	# 徽章:13 族 × 3 档 = 39 条逐条
	var habit_keys: Array = G.F.HABITS.keys()
	var fam: Array = HBM.BADGE_FAMILY_IDS.duplicate()
	_check(fam.size() == 13 and habit_keys.size() == 13, "§A 徽章族数=13(实际 %d/引擎 %d)" % [fam.size(), habit_keys.size()])
	for hid in HBM.BADGE_FAMILY_IDS:
		_check(G.F.HABITS.has(hid), "§A 徽章族 %s 在引擎 HABITS" % hid)
		for lv in range(1, HBM.MAX_LV + 1):
			var bpath := HBM.badge_path(hid, lv)
			_check(ResourceLoader.exists(bpath, "Texture2D"), "§A 徽章文件存在 %s" % bpath)
			_check(HBM.badge_texture(hid, lv) != null, "§A 徽章可加载 %s" % bpath)
	_check(HBM.badge_path("eveningReview", 2).contains("eveningreview_lv2.png"), "§A camelCase 族 slug 小写化: %s" % HBM.badge_path("eveningReview", 2))
	_check(HBM.badge_path("digitalDetox", 1).contains("digitaldetox_lv1.png"), "§A digitalDetox slug 小写化")
	_check(HBM.badge_texture("ghost_family", 1) == null, "§A 未注册族徽章 null(emoji 默认框回退)")
	_check(HBM.badge_path("listen", 0) == HBM.badge_path("listen", 1) and HBM.badge_path("listen", 9) == HBM.badge_path("listen", 3), "§A 档位越界钳制 1-3")
	_check(HBM.lv_name(1) == "萌芽" and HBM.lv_name(2) == "成型" and HBM.lv_name(3) == "本能" and HBM.lv_name(7) == "本能" and HBM.lv_name(0) == "萌芽", "§A 档位名萌芽→成型→本能(越界钳制)")


# ============ §B methodBeat 嵌套位(遗留钉子) ============
func _b_methodbeat_nesting() -> void:
	# 前后对比断言:量产批 2 报告顶层读取取 None → 正确嵌套位 = endings.<id>.epilogue.methodBeat
	for eid in ECM.ENDING_IDS:
		var e: Dictionary = G.F.ENDINGS.get(eid, {})
		_check(not e.has("methodBeat"), "§B %s 顶层无 methodBeat(批 2 误读位,应保持为空)" % eid)
		var ep = e.get("epilogue")
		_check(ep is Dictionary and str(ep.get("methodBeat", "")) != "", "§B %s 嵌套位 epilogue.methodBeat 在库" % eid)
		_check((ep.get("beats") if ep is Dictionary else []).size() == 4, "§B %s epilogue.beats=4 拍" % eid)
	# 引擎渲染契约:4 拍 + methodBeat 插第 4 位 + 现世回响末拍 = 6 拍;%s 按序替换方法名/Lv 名
	G.meta = G.F.default_meta()
	G.meta.lastEnding = (G.F.ENDINGS.ordinary as Dictionary).duplicate(true)
	G.meta.lastMethod = {"id": "cuotiben", "name": "错题本", "lvName": "基础"}
	var beats: Array = G.epilogue_beats()
	_check(beats.size() == 6, "§B epilogue_beats 6 拍(实际 %d)" % beats.size())
	if beats.size() == 6:
		_check(str(beats[3]).contains("错题本") and str(beats[3]).contains("基础"), "§B 第 4 拍 methodBeat 双 %%s 顺序替换:%s" % str(beats[3]))
		_check(not str(beats[3]).contains("%s"), "§B methodBeat 无残留占位符")
		_check(str(beats[5]).contains("现世回响"), "§B 末拍=现世回响:%s" % str(beats[5]))


# ============ 通用:档具/驱动 ============
func _load_main(stage_id: String = "junior_y1") -> bool:
	if is_instance_valid(current_scene):
		unload_current_scene()
		await process_frame
	G.reset_ui_flags()
	G.meta = G.F.default_meta()
	G.meta.storySeen = true
	G.meta.stageId = stage_id
	G.seed_rng(4242)
	var created: Dictionary = G.F.create_run(G.meta, G.rng)
	G.state = created.state
	if G.state.phase == "story":
		G.F.begin_life(G.state, G.rng)
	main = null
	if not _check(change_scene_to_file(MAIN) == OK, "主场景加载") :
		return false
	for i in range(4):
		await process_frame
	main = current_scene
	return _check(main != null and main.scene_file_path == MAIN, "主场景就绪")


## 报告页 fixture(verify_secondary_ui._report 同款口径)
func _report(destination: String, exam: String, total: float, bail: bool) -> void:
	var subjects := ["chinese", "math", "english"]
	var s: Dictionary = G.state
	s.phase = "result"
	s.stageAfter = destination
	s.examType = exam
	s.examSubjects = subjects.duplicate()
	s.exam = {"examType": exam, "subjects": subjects.duplicate(), "pool": []}
	s.makeupFrom = "zhongkao" if bail else ""
	s.makeupBail = bail
	s.result = {"examType": exam, "scores": {"chinese": total, "math": total, "english": total},
		"total": total, "full": 900.0, "tier": {"id": "fixture", "name": "验收档位", "rank": 1}}
	G.state_changed.emit()


func _meta_button(parent: Node, key: String) -> Button:
	return parent.get_meta(key) as Button


func _find_button(parent: Node, text: String) -> Button:
	if parent != null:
		for candidate in parent.find_children("*", "Button", true, false):
			var b := candidate as Button
			if b.is_visible_in_tree() and not b.is_queued_for_deletion() and b.text.contains(text):
				return b
	return null


func _shot(fname: String) -> void:
	if not capture:
		return
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var png := SHOT_DIR.path_join(fname)
	if img != null and not img.is_empty() and img.save_png(ProjectSettings.globalize_path(png)) == OK:
		print("FRAME  %s" % ProjectSettings.globalize_path(png))
	else:
		fails.append("截图失败 %s" % fname)


# ============ §C 选校卡片化 ============
func _c_school_cards() -> void:
	if not await _load_main("junior_y3"):
		return
	_report("school", "zhongkao", 850.0, false)
	await process_frame
	var after_btn := _meta_button(main.get_node("ResultLayer"), "after")
	_check(after_btn != null, "§C ResultLayer after 按钮在")
	after_btn.pressed.emit()
	await process_frame
	var school := main.get_node("SchoolLayer")
	_check(school.visible, "§C 选校层已开")
	var list: VBoxContainer = school.get_meta("list")
	var opts: Array = G.school_options()
	_check(list.get_child_count() == opts.size() and opts.size() == 6, "§C 卡数=校数=6(实际 %d/%d)" % [list.get_child_count(), opts.size()])
	var enabled := 0
	for i in range(list.get_child_count()):
		var card := list.get_child(i) as PanelContainer
		var o: Dictionary = opts[i]
		var texts := _card_texts(card)
		_check(texts.has(str(o.get("name"))), "§C 卡 %s 校名入卡" % o.get("id"))
		_check(_has_prefix(texts, "🎓 入学门槛"), "§C 卡 %s 入学门槛行" % o.get("id"))
		_check(_has_prefix(texts, "🌿 校风"), "§C 卡 %s 校风行" % o.get("id"))
		_check(_has_prefix(texts, "🎒 可得物品"), "§C 卡 %s 可得物品行" % o.get("id"))
		_check(texts.any(func(t: String): return t.contains("需 %d 分" % int(o.get("need")))), "§C 卡 %s 总分线入卡" % o.get("id"))
		var gives: Array = o.get("gives") if o.get("gives") is Array else []
		if not gives.is_empty():
			_check(texts.any(func(t: String): return t.contains(str(gives[0]))), "§C 卡 %s gives 首件入卡" % o.get("id"))
		var btn := _find_button(card, "报考")
		_check(btn != null, "§C 卡 %s 报考按钮在" % o.get("id"))
		if btn == null:
			continue
		var want_t: String = "🛟 保底报考" if bool(o.get("bailed", false)) else "报考"
		_check(btn.text.contains(want_t), "§C 卡 %s 按钮文字契约(%s)" % [o.get("id"), btn.text])
		_check(btn.disabled == not bool(o.get("eligible")), "§C 卡 %s 按钮 disabled=非达标" % o.get("id"))
		if not btn.disabled:
			enabled += 1
	_check(enabled >= 1, "§C 850 分至少 1 校可报(实际 %d)" % enabled)
	# 报考契约:点达标卡 → pick meta + confirm 激活 + 选中态红框
	var pick_card: PanelContainer = null
	for i in range(list.get_child_count()):
		var o: Dictionary = opts[i]
		if bool(o.get("eligible")):
			pick_card = list.get_child(i)
			break
	if pick_card == null:
		fails.append("§C 无可报卡可点")
		return
	var pick_btn := _find_button(pick_card, "报考")
	pick_btn.pressed.emit()
	await process_frame
	var confirm_btn := _meta_button(school, "confirm")
	_check(school.get_meta("pick") != null, "§C pick meta 已置")
	_check(not confirm_btn.disabled, "§C confirm 已激活")
	_check(str(confirm_btn.text).contains(str(opts[list.get_children().find(pick_card)].get("name"))), "§C confirm 文案带校名:%s" % confirm_btn.text)
	var pick_sb := pick_card.get_theme_stylebox("panel") as StyleBoxFlat
	_check(pick_sb.border_color != pick_card.get_meta("idle_border"), "§C 选中态边框高亮")
	await _shot("batch4_school_cards.png")
	confirm_btn.pressed.emit()
	for i in range(4):
		await process_frame
	_check(not school.visible, "§C 确认后选校层关")
	_check(str(G.state.get("schoolId")) != "", "§C 确认后 schoolId 落位:%s" % str(G.state.get("schoolId")))
	_check(str(G.state.get("stageId")).begins_with("senior"), "§C 进入高中学段:%s" % str(G.state.get("stageId")))
	# 保底报考契约:makeupBail → 仅 s_putong 可报,按钮=🛟 保底报考
	if not await _load_main("junior_y3"):
		return
	_report("school", "makeup", 100.0, true)
	await process_frame
	_meta_button(main.get_node("ResultLayer"), "after").pressed.emit()
	await process_frame
	var school2 := main.get_node("SchoolLayer")
	_check(school2.visible, "§C 保底流选校层已开")
	var list2: VBoxContainer = school2.get_meta("list")
	var opts2: Array = G.school_options()
	var bail_enabled := 0
	for i in range(list2.get_child_count()):
		var card2 := list2.get_child(i) as PanelContainer
		var o2: Dictionary = opts2[i]
		var btn2 := _find_button(card2, "报考")
		if btn2 != null and not btn2.disabled:
			bail_enabled += 1
			_check(btn2.text.contains("🛟 保底报考"), "§C 保底卡按钮=🛟 保底报考:%s" % btn2.text)
			_check(str(o2.get("id")) == "s_putong", "§C 保底录取=普通高中(实际 %s)" % str(o2.get("id")))
	_check(bail_enabled == 1, "§C 保底流恰 1 卡可报(实际 %d)" % bail_enabled)


func _card_texts(card: Control) -> Array:
	var out: Array = []
	for l in card.find_children("*", "Label", true, false):
		out.append(str((l as Label).text))
	return out


func _has_prefix(texts: Array, prefix: String) -> bool:
	return texts.any(func(t: String): return t.begins_with(prefix))


# ============ §D 结局卡片化 ============
func _d_ending_cards() -> void:
	if not await _load_main("senior_y3"):
		return
	# 最强方法快照注入 → lastMethod → methodBeat %s 替换
	G.state.methods = [{"id": "cuotiben", "lv": 2.0}]
	_report("ending", "gaokao", 850.0, false)
	await process_frame
	_meta_button(main.get_node("ResultLayer"), "after").pressed.emit()
	for i in range(4):
		await process_frame
	var ending_layer := main.get_node("EndingLayer")
	_check(ending_layer.visible, "§D 结局层已开")
	var real_e: Dictionary = G.last_ending()
	var e: Dictionary = real_e
	var eid := str(e.get("id", ""))
	_check(ECM.ENDING_IDS.has(eid), "§D 结局 id 在映射表:%s" % eid)
	var card_frame: PanelContainer = ending_layer.get_meta("card_frame")
	var art_rect: TextureRect = ending_layer.get_meta("art_rect")
	var method_lbl: Label = ending_layer.get_meta("method_lbl")
	var echo_lbl: Label = ending_layer.get_meta("echo_lbl")
	var mood := ECM.mood_color(eid)
	_check(card_frame != null and art_rect != null, "§D 三段卡节点在")
	if card_frame == null:
		return
	_check(card_frame.visible, "§D 卡面挂载(已产 13/13,不应回退)")
	_check(art_rect.texture != null and str(art_rect.texture.resource_path).contains(eid + ".png"), "§D 卡面纹理=%s(实际 %s)" % [eid, str(art_rect.texture.resource_path) if art_rect.texture != null else "null"])
	_check((card_frame.get_theme_stylebox("panel") as StyleBoxFlat).border_color == mood, "§D 情绪色边框命中 %s" % eid)
	_check(method_lbl.visible and str(method_lbl.text).begins_with("✦ "), "§D methodBeat 段渲染:%s" % str(method_lbl.text))
	# 注:relapse 模板单 %s(只替换方法名,无 Lv 名位)——断言方法名替换+无残留占位符,不硬卡 Lv 名
	_check(str(method_lbl.text).contains("错题本（三刷法）") and not str(method_lbl.text).contains("%s"), "§D methodBeat 方法名已替换且无残留占位符")
	_check(echo_lbl.visible and str(echo_lbl.text).contains("现世回响"), "§D 前世对照行=现世回响:%s" % str(echo_lbl.text))
	var art_row: Label = ending_layer.get_meta("art")
	_check(art_row != null, "§D emoji 旧链 art 行仍在(并存)")
	await _shot("batch4_ending_card.png")
	# 回退链:未注册 id → 卡框隐藏、文字段隐藏、不崩、旧链保留
	# (夹具=真实结局快照改 id:字段全集走真数据,只有映射位断)
	var ghost: Dictionary = real_e.duplicate(true)
	ghost["id"] = "no_such_end"
	ghost.erase("art_group") # 缺图夹具也要去掉有效的复用图
	G.meta.lastEnding = ghost
	main._ending_refresh(ending_layer)
	await process_frame
	_check(not card_frame.visible, "§D 缺图回退:卡框隐藏")
	# 缺图只回退卡面段;文字拍跟随 beats 数据(ghost 夹具带 epilogue → 拍照常),断言一致性
	_check(method_lbl.visible == (G.epilogue_beats().size() >= 6) and echo_lbl.visible == (G.epilogue_beats().size() >= 6),
		"§D 文字段跟随 beats 数据(缺图不连带):beats=%d method=%s echo=%s" % [G.epilogue_beats().size(), str(method_lbl.visible), str(echo_lbl.visible)])
	_check(art_row != null and is_instance_valid(art_row), "§D emoji 旧链保留(不因缺图断流程)")
	# 许可查看视图:卡面挂载 + 文字段隐藏(历史世,防错世文案)
	G.meta.lastEnding = real_e.duplicate(true)
	G.meta.trainingCertificate = {"ending": real_e.duplicate(true), "round": 1, "claimed": true, "ceremonySeen": false}
	main._ending_refresh(ending_layer, true)
	await process_frame
	_check(card_frame.visible, "§D 许可视图卡面挂载")
	_check(not method_lbl.visible and not echo_lbl.visible, "§D 许可视图文字段隐藏(防错世文案)")
	G.meta.trainingCertificate = {}


# ============ §E 徽章挂 UI ============
func _e_badge_ui() -> void:
	if not await _load_main():
		return
	G.state.habits = ["listen", "eveningReview", "digitalDetox", "ghost_family"]
	G.state.habitLv = {"listen": 3.0, "eveningReview": 2.0, "digitalDetox": 1.0}
	G.state.negativeHabits = ["nightOwl"]
	var methods_layer := main.get_node("MethodsLayer")
	main._methods_refresh(methods_layer)
	methods_layer.visible = true
	await process_frame
	var habit_flow: FlowContainer = methods_layer.get_meta("habit_flow")
	var chips := habit_flow.get_children()
	# V14 批1 校准：未点亮习惯现在也列出（🔒 + 解锁方式备注，habits.json how 字段接线）——
	# 计数从「4 正向+1 负面」扩为「正向+负面+未点亮全列」；期望值按 fixture 实算（lit 里含不在 HABITS
	# 的未注册族 ghost_family，交集=3）；修即校准不退役（沿 f0b9040 probe 校准先例）
	var unlit_expect := 0
	for k in G.F.HABITS.keys():
		if not (G.state.habits as Array).has(str(k)):
			unlit_expect += 1
	_check(chips.size() == 5 + unlit_expect, "§E 习惯栏 chips=4 正向+1 负面+%d 未点亮(实际 %d)" % [unlit_expect, chips.size()])
	var lock_cnt := 0
	for c in chips:
		if str((c as Control).tooltip_text).contains("未点亮——解锁方式："):
			lock_cnt += 1
	_check(lock_cnt == unlit_expect, "§E 未点亮 chip=%d 均带解锁方式备注(实际 %d)" % [unlit_expect, lock_cnt])
	var want := {"listen": "listen_lv3.png", "eveningReview": "eveningreview_lv2.png", "digitalDetox": "digitaldetox_lv1.png"}
	for c in chips:
		var chip := c as PanelContainer
		if chip == null:
			continue
		var texts := _card_texts(chip)
		var matched := false
		for hid in want:
			if texts.any(func(t: String): return t.contains(str(G.F.HABITS.get(hid, {}).get("name", hid)))):
				matched = true
				var rects := chip.find_children("*", "TextureRect", true, false)
				_check(rects.size() == 1 and (rects[0] as TextureRect).texture != null \
					and str((rects[0] as TextureRect).texture.resource_path).contains(want[hid]),
					"§E %s 徽章图=%s(实际 %s)" % [hid, want[hid], str((rects[0] as TextureRect).texture.resource_path) if not rects.is_empty() else "无 TextureRect"])
				break
		if not matched:
			# 未注册族(ghost_family)/负面(nightOwl) → emoji 默认框回退:无 TextureRect
			var rects2 := chip.find_children("*", "TextureRect", true, false)
			_check(rects2.is_empty(), "§E 回退 chip 无徽章图(emoji 默认框):%s" % str(texts))
	# 悬停档位行(档名读映射表/档位文案读 tierDescs)
	var tip_listen := ""
	for c in chips:
		var texts := _card_texts(c)
		if texts.any(func(t: String): return t.contains("专注听讲")):
			tip_listen = str((c as Control).tooltip_text)
	_check(tip_listen.contains("徽章 · 本能(Lv3)"), "§E 徽章悬停档位行:%s" % tip_listen.replace("\n", "｜"))
	# 盘外驱动槽 chips:Button.icon 挂徽章
	main._refresh()
	await process_frame
	var chiprow: FlowContainer = main.get_node("Supervision").get_meta("chiprow")
	var icon_hit := false
	var ghost_hit := false
	for c in chiprow.get_children():
		var b := c as Button
		if b == null:
			continue
		if b.icon != null and str(b.icon.resource_path).contains("listen_lv3.png"):
			icon_hit = true
			_check(b.text.contains("专注听讲"), "§E 槽 chip 徽章+名并存:%s" % b.text)
		if b.text.contains("ghost_family"):
			ghost_hit = true
			_check(b.icon == null and b.text.contains("💡"), "§E 未注册族槽 chip emoji 回退:%s" % b.text)
	_check(icon_hit, "§E 盘外驱动槽 listen Lv3 徽章图挂载")
	_check(ghost_hit, "§E 未注册族槽 chip 存在")
	await _shot("batch4_badges.png")
	methods_layer.visible = false
