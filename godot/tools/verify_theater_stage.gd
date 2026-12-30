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

	# ---- 收尾 ----
	if fails.is_empty():
		print("ALL PASS  verify_theater_stage")
		quit(0)
	else:
		printerr("FAILED %d 项" % fails.size())
		for f in fails:
			printerr("  - " + f)
		quit(1)
