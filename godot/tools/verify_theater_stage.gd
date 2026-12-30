extends SceneTree
## 小剧场舞台组件验收(headless):
##   Godot --headless --path godot --script res://tools/verify_theater_stage.gd
## 组件级断言(不依赖 main_ui/Game):资产完整性 / 映射表完整性 / 帧动画 /
## 静态退化 / fallback。组件经 load() 实例化,不依赖 class_name 缓存。

var fails: Array[String] = []


func check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS  " + msg)
	else:
		fails.append(msg)
		printerr("FAIL  " + msg)


func _initialize() -> void:
	# ---- 1) 资产完整性:5 静态 1024² + 5 sheet×5 帧 1024×204 ----
	var statics := ["classroom_listen", "classroom_exam", "gate_dusk", "evening_study", "prize_award"]
	var sheets := ["chalk_dust", "rain_window", "sports_day", "festival_stage", "evening_lamp"]
	var tex_all := true
	for sid in statics:
		var p := "res://assets/theater/%s.png" % sid
		if not ResourceLoader.exists(p):
			fails.append("缺静态场景 " + p)
			tex_all = false
			continue
		var t: Texture2D = load(p)
		if t.get_size() != Vector2(1024, 1024):
			fails.append("%s 尺寸 %s ≠ 1024×1024" % [p, t.get_size()])
	for sid in sheets:
		for i in range(5):
			var p2 := "res://assets/theater/%s/frame_%02d.png" % [sid, i]
			if not ResourceLoader.exists(p2):
				fails.append("缺帧 " + p2)
				continue
			var t2: Texture2D = load(p2)
			if t2.get_size() != Vector2(1024, 204):
				fails.append("%s 尺寸 %s ≠ 1024×204" % [p2, t2.get_size()])
	if tex_all:
		print("PASS  静态场景 5 张(1024²)")
	check(tex_all and fails.is_empty(), "资产完整性(静态 5 + sheet 25 帧,尺寸全对)")

	# ---- 1b) 产线资产完整性(剧场扩容接线批 #17+考试族补图批):16 张 6:1(1536×~256)----
	var smap := load("res://scripts/ui/theater_scene_map.gd")
	var prod_ok := true
	for pid in smap.PROD_SCENES:
		var pp: String = smap.PROD_DIR + str(pid) + ".png"
		if not ResourceLoader.exists(pp):
			fails.append("缺产线场景 " + pp)
			prod_ok = false
			continue
		var pt: Texture2D = load(pp)
		var psz := pt.get_size()
		if psz.x != 1536 or psz.y < 240 or psz.y > 280 or psz.x / psz.y < 5.5 or psz.x / psz.y > 6.5:
			fails.append("%s 尺寸 %s ≠ 6:1 带(1536×240-280)" % [pp, psz])
			prod_ok = false
	check(prod_ok and smap.PROD_SCENES.size() == 16, "产线资产完整性(16 张 6:1,1536×240-280)")

	# ---- 2) 映射表:定向断言 + 笛卡尔完整性 ----
	var stage: Control = load("res://scripts/ui/theater_stage.gd").new() # --script 模式 class_name 不入全局缓存：注解改 Control
	var cases := [
		["course", "pe", "", "junior_y1", false, "sports_day"],
		["course", "math", "", "junior_y1", false, "chalk_dust"],
		["course", "math", "", "senior_y2", false, "evening_lamp"],
		["course", "math", "", "senior_y3", false, "evening_lamp"],
		["event", "x", "", "senior_y1", false, "festival_stage"],
		["event", "x", "bad", "junior_y1", false, "rain_window"],
		["prep", "x", "", "junior_y1", false, "gate_dusk"],
		["course", "chinese", "", "junior_y23", true, "classroom_exam"],
		["negative", "x", "", "junior_y1", false, "rain_window"],
		["habit", "x", "good", "junior_y1", false, "prize_award"],
		["behavior", "x", "", "senior_y3", false, "evening_study"],
		["behavior", "x", "", "junior_y1", false, "classroom_listen"],
	]
	var map_ok := true
	for c in cases:
		var got: String = stage.pick_scene_id(c[0], c[1], c[2], c[3], c[4])
		if got != c[5]:
			fails.append("pick_scene_id(%s,%s,%s,%s,%s)=%s 期望 %s" % [c[0], c[1], c[2], c[3], c[4], got, c[5]])
			map_ok = false
	# 完整性:任意组合结果必属已知场景集
	var all_ids: Array = statics + sheets
	for ty in ["course", "behavior", "method", "replace", "negative", "habit", "stat", "event", "prep", "info", ""]:
		for sub in ["chinese", "math", "english", "pe", "self", "x"]:
			for tone in ["", "good", "bad"]:
				for st in ["junior_y1", "junior_y23", "senior_y1", "senior_y2", "senior_y3"]:
					for ex in [true, false]:
						var gid: String = stage.pick_scene_id(ty, sub, tone, st, ex)
						if not all_ids.has(gid):
							fails.append("映射越界 %s → %s" % [str([ty, sub, tone, st, ex]), gid])
							map_ok = false
	check(map_ok, "映射表(%d 定向 + 1650 组合完整性)" % cases.size())

	# ---- 2b) 产线映射表(剧场扩容接线批 #17,纯函数逐条断言)----
	var prod_map_ok := true
	# 月份→四季教室:逐月断言 3-5 春/6-8 夏/9-11 秋/12-2 冬
	var season_by_month := {
		1: "classroom_winter", 2: "classroom_winter", 3: "classroom_spring", 4: "classroom_spring",
		5: "classroom_spring", 6: "classroom_summer", 7: "classroom_summer", 8: "classroom_summer",
		9: "classroom_autumn", 10: "classroom_autumn", 11: "classroom_autumn", 12: "classroom_winter",
	}
	for m in range(1, 13):
		var got_season: String = smap.season_scene_of_month(m)
		if got_season != season_by_month[m]:
			fails.append("season_scene_of_month(%d)=%s 期望 %s" % [m, got_season, season_by_month[m]])
			prod_map_ok = false
	# 课型→场景:数学课/英语课/实验课(理化生);语文等无产线图 → 四季教室月分变体
	var subject_cases := [
		["math", "lesson_math"], ["english", "lesson_english"],
		["physics", "lab_science"], ["chemistry", "lab_science"], ["biology", "lab_science"],
	]
	for sc2 in subject_cases:
		var got_sub: String = smap.pick_prod_id("course", sc2[0], "", "junior_y1", "teach", 4)
		if got_sub != sc2[1]:
			fails.append("课型 %s → %s 期望 %s" % [sc2[0], got_sub, sc2[1]])
			prod_map_ok = false
	var got_chi: String = smap.pick_prod_id("course", "chinese", "", "junior_y1", "teach", 4)
	if got_chi != "classroom_spring":
		fails.append("课型 chinese(teach,M4) → %s 期望 classroom_spring(四季教室)" % got_chi)
		prod_map_ok = false
	# 节点→场景:pe 运动会 / prep 放学大门黄昏 / habit 好评 颁奖 / senior_y2y3 晚自习
	var node_cases := [
		["course", "pe", "", "junior_y1", "teach", 4, "sports_day"],
		["prep", "x", "", "junior_y1", "teach", 4, "gate_dusk"],
		["habit", "x", "good", "junior_y1", "teach", 4, "award_stage"],
		["course", "math", "", "senior_y2", "teach", 4, "evening_selfstudy"],
		["course", "x", "", "senior_y3", "teach", 4, "evening_selfstudy"],
		["behavior", "x", "", "senior_y2", "teach", 4, "evening_selfstudy"],
	]
	for nc in node_cases:
		var got_node: String = smap.pick_prod_id(nc[0], nc[1], nc[2], nc[3], nc[4], nc[5])
		if got_node != nc[6]:
			fails.append("节点 %s/%s/%s → %s 期望 %s" % [nc[0], nc[1], nc[3], got_node, nc[6]])
			prod_map_ok = false
	# 日类型→场景(V13 日循环;补图批起考试族命中产线考试图,exam Boss 按学段分流):
	#   monthly→exam_monthly / final→exam_final / placement→exam_zhongkao /
	#   exam+junior=中考→exam_zhongkao / exam+senior=高考→exam_gaokao / review·rest→图书馆自习
	var dayk_cases := [
		["monthly", "junior_y1", "exam_monthly"],
		["final", "junior_y1", "exam_final"],
		["placement", "senior_y1", "exam_zhongkao"],
		["exam", "junior_y23", "exam_zhongkao"],
		["exam", "senior_y3", "exam_gaokao"],
		["exam", "senior_y1", "exam_gaokao"],
		["review", "junior_y1", "library_study"],
		["rest", "senior_y2", "library_study"],
	]
	for dk2 in dayk_cases:
		var got_dk: String = smap.pick_prod_id("course", "chinese", "", dk2[1], dk2[0], 4)
		if got_dk != dk2[2]:
			fails.append("日类型 %s(%s) → %s 期望 %s" % [dk2[0], dk2[1], got_dk, dk2[2]])
			prod_map_ok = false
	# 未命中回退家族:event/prep 外事件线/负面线/初中默认 → ""(回退既有 10 张链)
	var miss_cases := [
		["event", "x", "", "junior_y1", "teach"],
		["event", "x", "bad", "junior_y1", "teach"],
		["negative", "x", "", "junior_y1", "teach"],
		["behavior", "x", "", "junior_y1", "teach"],
		["habit", "x", "bad", "junior_y1", "teach"],
	]
	for mc in miss_cases:
		var got_miss: String = smap.pick_prod_id(mc[0], mc[1], mc[2], mc[3], mc[4], 4)
		if got_miss != "":
			fails.append("未命中族 %s → %s 期望 \"\"(回退)" % [str(mc), got_miss])
			prod_map_ok = false
	# 组合完整性:全笛卡尔结果必属产线表 ∪ {""}(未命中回退)
	var all_prod: Array = smap.PROD_SCENES.duplicate()
	all_prod.append("")
	var combo_n := 0
	for ty2 in ["course", "behavior", "method", "replace", "negative", "habit", "stat", "event", "prep", "info", ""]:
		for sub2 in ["chinese", "math", "english", "physics", "pe", "self", "x"]:
			for tone2 in ["", "good", "bad"]:
				for st2 in ["junior_y1", "junior_y23", "senior_y1", "senior_y2", "senior_y3"]:
					for dkk in ["teach", "review", "rest", "monthly", "final", "exam", "placement", ""]:
						for mo in [0, 1, 4, 7, 10, 12]:
							var g3: String = smap.pick_prod_id(ty2, sub2, tone2, st2, dkk, mo)
							combo_n += 1
							if not all_prod.has(g3):
								fails.append("产线映射越界 %s → %s" % [str([ty2, sub2, tone2, st2, dkk, mo]), g3])
								prod_map_ok = false
	check(prod_map_ok, "产线映射表(12 逐月 + 5 课型 + 6 节点 + 8 日类型 + 5 未命中 + %d 组合完整性)" % combo_n)

	# ---- 3) 组件行为 ----
	var box := Panel.new()
	box.size = Vector2(1248, 204)
	root.add_child(box)
	var body: Control = stage.build_into(box)
	check(body != null and body.name == "StageBody", "build_into 返回演出叠层 StageBody")
	await process_frame
	await process_frame
	check(stage.get_node_or_null("SceneLayer") != null
		and stage.get_node_or_null("WarmDim") != null
		and stage.get_node_or_null("EdgeDim") != null, "视觉层序 SceneLayer/WarmDim/EdgeDim 齐")

	# sheet 帧动画
	stage.set_scene("chalk_dust")
	await process_frame
	var anim: AnimatedSprite2D = stage.get_node_or_null("SceneLayer/SheetAnim")
	check(anim != null and stage.current_scene_id == "chalk_dust", "sheet 场景 → AnimatedSprite2D(chalk_dust)")
	if anim != null:
		check(anim.sprite_frames.get_frame_count("idle") == 5, "SpriteFrames 5 帧")
		check(anim.sprite_frames.get_animation_loop("idle"), "循环开启")
		check(is_equal_approx(anim.sprite_frames.get_animation_speed("idle"), stage.fps), "帧速 = fps(%.1f)" % stage.fps)
		check(anim.is_playing(), "自动开播")
		check(anim.scale.x >= 1248.0 / 1024.0, "cover 缩放满铺(≥1248/1024)")
		var f0: int = anim.frame
		await create_timer(0.7).timeout
		check(anim.is_playing() and anim.frame != f0, "0.7s 内帧推进(动画在跑)")

	# 静态退化
	stage.set_scene("classroom_exam")
	await process_frame
	check(stage.get_node_or_null("SceneLayer/StaticScene") != null
		and stage.get_node_or_null("SceneLayer/SheetAnim") == null
		and stage.current_scene_id == "classroom_exam", "静态场景 → TextureRect(sheet 撤除)")
	var st: TextureRect = stage.get_node("SceneLayer/StaticScene")
	check(st.texture != null and st.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED, "静态 COVERED 满铺")

	# fallback 退化
	stage.set_scene("no_such_scene")
	await process_frame
	check(stage.current_scene_id == "classroom_wide", "未知 id → current_scene_id=classroom_wide(实际 %s)" % stage.current_scene_id)
	var sl: Control = stage.get_node("SceneLayer")
	var names := []
	for c in sl.get_children():
		names.append("%s(queued=%s)" % [c.name, c.is_queued_for_deletion()])
	check(stage.get_node_or_null("SceneLayer/StaticScene") != null, "fallback StaticScene 节点存在(子=%s)" % str(names))

	# set_scene_for_event 桥一致性
	stage.set_scene_for_event("course", "pe", "", "junior_y1", false)
	check(stage.current_scene_id == stage.pick_scene_id("course", "pe", "", "junior_y1", false), "set_scene_for_event 与 pick_scene_id 一致")

	# ---- 3b) 产线接线桥(#17):set_scene_for_event 带日循环上下文 ----
	# 产线命中:课型
	stage.set_scene_for_event("course", "math", "", "junior_y1", false, "teach", 4)
	await process_frame
	check(stage.current_scene_id == "lesson_math" and stage.get_node_or_null("SceneLayer/StaticScene") != null, "产线命中 course·math(teach,M4) → lesson_math 静态")
	var pnode: TextureRect = stage.get_node("SceneLayer/StaticScene")
	check(pnode.texture != null and pnode.texture.get_size().x == 1536, "产线图为 1536 宽 6:1 静态")
	# 产线命中:月分四季教室
	stage.set_scene_for_event("course", "chinese", "", "junior_y1", false, "teach", 7)
	await process_frame
	check(stage.current_scene_id == "classroom_summer", "月分映射 M7 → classroom_summer")
	# 产线命中:晚自习节点
	stage.set_scene_for_event("course", "chinese", "", "senior_y2", false, "teach", 4)
	await process_frame
	check(stage.current_scene_id == "evening_selfstudy", "晚自习节点 senior_y2 course → evening_selfstudy")
	# 产线命中:颁奖节点
	stage.set_scene_for_event("habit", "x", "good", "junior_y1", false, "teach", 4)
	await process_frame
	check(stage.current_scene_id == "award_stage", "颁奖节点 habit·good → award_stage")
	# 产线命中:复习日 → 图书馆自习
	stage.set_scene_for_event("course", "chinese", "", "junior_y1", false, "review", 4)
	await process_frame
	check(stage.current_scene_id == "library_study", "复习日 → library_study")
	# 产线命中:运动会节点(与旧 sheet 同名,新图胜出 → 无 SheetAnim)
	stage.set_scene_for_event("course", "pe", "", "junior_y1", false, "teach", 4)
	await process_frame
	check(stage.current_scene_id == "sports_day" and stage.get_node_or_null("SceneLayer/SheetAnim") == null, "运动会节点 → 产线 sports_day 静态(sheet 同名旧景不回落)")
	# 考试日族(补图批):is_exam=false 但 day_kind ∈ 考试族 → 产线考试图;exam Boss 按学段分流
	stage.set_scene_for_event("course", "math", "", "junior_y1", false, "final", 4)
	await process_frame
	check(stage.current_scene_id == "exam_final", "考试日族 final → exam_final(产线补图)")
	stage.set_scene_for_event("course", "math", "", "junior_y1", false, "monthly", 4)
	await process_frame
	check(stage.current_scene_id == "exam_monthly", "考试日族 monthly → exam_monthly(产线补图)")
	stage.set_scene_for_event("course", "math", "", "junior_y23", false, "exam", 4)
	await process_frame
	check(stage.current_scene_id == "exam_zhongkao", "Boss exam+junior → exam_zhongkao(中考)")
	stage.set_scene_for_event("course", "math", "", "senior_y3", false, "exam", 4)
	await process_frame
	check(stage.current_scene_id == "exam_gaokao", "Boss exam+senior → exam_gaokao(高考)")
	# 旧链兜底:产线考试 id 直接 set_scene 走产线;缺图场景由 set_scene_for_event exists 检查下探
	# pick_scene_id(旧链)本体未动——is_exam 直呼仍回 classroom_exam
	check(stage.pick_scene_id("course", "math", "", "junior_y23", true) == "classroom_exam", "旧链兜底:pick_scene_id is_exam → classroom_exam(链不断)")
	# 未命中回退:event/negative/初中 behavior → 既有生图链
	stage.set_scene_for_event("event", "x", "", "junior_y1", false, "teach", 4)
	await process_frame
	check(stage.current_scene_id == "festival_stage" and stage.get_node_or_null("SceneLayer/SheetAnim") != null, "未命中 event → festival_stage sheet(回退链)")
	stage.set_scene_for_event("negative", "x", "", "junior_y1", false, "teach", 4)
	await process_frame
	check(stage.current_scene_id == "rain_window", "未命中 negative → rain_window(回退链)")
	stage.set_scene_for_event("behavior", "x", "", "junior_y1", false, "teach", 4)
	await process_frame
	check(stage.current_scene_id == "classroom_listen", "未命中 junior behavior → classroom_listen(回退链)")
	# 选路确定性(同 seed 双跑逐字节):同一输入序列两实例 → 场景 id 序列逐字节相等
	var stage_b: Control = load("res://scripts/ui/theater_stage.gd").new()
	var box_b := Panel.new()
	box_b.size = Vector2(1248, 204)
	root.add_child(box_b)
	stage_b.build_into(box_b)
	var seq := [
		["course", "math", "", "junior_y1", false, "teach", 4],
		["course", "chinese", "", "junior_y1", false, "teach", 8],
		["prep", "x", "", "junior_y1", false, "teach", 4],
		["habit", "x", "good", "senior_y2", false, "rest", 4],
		["event", "x", "bad", "junior_y1", false, "teach", 4],
		["course", "chinese", "", "senior_y3", false, "monthly", 4],
	]
	var trace_a := ""
	var trace_b := ""
	for s in seq:
		stage.set_scene_for_event(s[0], s[1], s[2], s[3], s[4], s[5], s[6])
		stage_b.set_scene_for_event(s[0], s[1], s[2], s[3], s[4], s[5], s[6])
		trace_a += stage.current_scene_id + ";"
		trace_b += stage_b.current_scene_id + ";"
	check(trace_a == trace_b and trace_a.length() > 0, "同输入双跑场景序列逐字节全等(%d 步)" % seq.size())
	var seq2: Array = seq.duplicate()
	seq2[1][5] = "review"   # 改一处日类型 → 序列必不同
	var trace_c := ""
	for s in seq2:
		stage_b.set_scene_for_event(s[0], s[1], s[2], s[3], s[4], s[5], s[6])
		trace_c += stage_b.current_scene_id + ";"
	check(trace_c != trace_a, "输入变化 → 场景序列不同(映射有感)")

	# ---- 收尾 ----
	if fails.is_empty():
		print("ALL PASS  verify_theater_stage")
		quit(0)
	else:
		printerr("FAILED %d 项" % fails.size())
		for f in fails:
			printerr("  - " + f)
		quit(1)
