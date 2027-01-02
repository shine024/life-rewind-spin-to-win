extends SceneTree
## V15 P1b①+P1c①② 探针:剧场带双态几何(空置 86/激活 204)+抽取面板供给缺口行+演算带
## top3 归因行(+天结带尾接线/今日流水完整块);帧证(登记保留,沿 _v15_walk 惯例)
## 跑法: headless 断言 / 真窗口出帧 v15p1b_{idle,active}.png + v15p1c_{settled,daylog}.png
var G
var main
var fails := 0
var checks := 0

func _frames(n: int) -> void:
	for i in range(n):
		await process_frame

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + label)
	else:
		print("PASS  " + label)

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://ui_review/" + name)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	Engine.time_scale = 4.0
	var gs := load("res://scripts/game.gd")
	var game := Node.new()
	game.set_script(gs)
	game.name = "Game"
	root.add_child(game)
	await process_frame
	G = root.get_node("Game")
	var scene := load("res://scenes/main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await _frames(2)
	G.start_new_life(4242)
	await _frames(10)
	G.story_skip()
	await _frames(40)
	var band: Control = main.get_node("TheaterBox")
	# 空置态几何(86/720=11.9% ≤15% 门)
	_check(band.position == Vector2(16, 578) and band.size == Vector2(1248, 86), "空置态几何 1248×86 @(16,578)(底边 664 恒不压旁白条 670): %s %s" % [str(band.position), str(band.size)])
	_check(float(band.size.y) <= 720.0 * 0.15, "空置态高 %.0f ≤ 15%%屏高" % band.size.y)
	# 底边恒定
	_check(band.global_position.y + band.size.y == 664.0, "两态底边恒 664")
	_shot("v15p1b_idle.png")
	# 激活:真实演出链(settle→day playback→stage)——直接 play_stage 桥验双态
	var lines_in: Array = [
		{"type": "course", "subject": "math", "value": 2.5, "cellIdx": 7.0, "text": "🔢 数学课×2：+2.5", "tone": "gain"},
		{"type": "event", "text": "🎲 周事件测试：演出带横幅", "tone": "event"},
	]
	G.play_stage(lines_in)
	# 激活检查须早于自然结束(2.5s 缩放≈0.625s 实)——300ms 内扩高 tween(0.045s 实)已落定
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 300:
		await process_frame
	_check(band.position == Vector2(16, 460) and band.size == Vector2(1248, 204), "激活态几何 1248×204 @(16,460): %s %s" % [str(band.position), str(band.size)])
	_shot("v15p1b_active.png")
	# 停演回落:自然结束(Timer 0.625s 实)后带回空置态
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 4000:
		await process_frame
		if not bool(band.get_meta("playing", false)) and band.position == Vector2(16, 578):
			break
	await _frames(30)   # 回落 tween 0.18s 落定
	_check(band.position == Vector2(16, 578) and band.size == Vector2(1248, 86), "停演回落空置态: %s %s" % [str(band.position), str(band.size)])
	# ---- V15 P1c①：抽取面板「当前供给缺口」行（纯读聚合，评审 1.2-b） ----
	var right: Control = main.get_node("Supervision")
	var supply_lbl: Label = right.get_meta("supply_gap")
	_check(supply_lbl != null, "P1c① 供给缺口行节点存在（supply_gap meta）")
	_check(supply_lbl.visible and str(supply_lbl.text).contains("供给"), "P1c① 供给缺口行日常可见且含「供给」: %s" % str(supply_lbl.text))
	var gap_txt := str(main._supply_gap_text(G.state))
	_check(gap_txt.contains("供给缺口") or gap_txt.contains("供给充足"), "P1c① _supply_gap_text 纯读返回合法文案: %s" % gap_txt)
	# ---- V15 P1c②：演算带尾部「本日加成来源 top3」归因行（评审 1.2-c；天结态才聚合，fixture 在 settle 后注入） ----
	# 天结态带尾接线：天结→_settled_hint 带文本含归因尾巴
	var s2: Dictionary = G.state
	G.settle_current_round()
	await _frames(10)
	s2.habitPool = ["listen", "handup", "roughhouse"]   # 供给 fixture：全科+数学单科+玩耍类（后者应被 exp 门排除）
	s2.recipeFx = {"expAllPct": 0.03}                    # 周配方 fx fixture（settle 周级覆写，故天结后注入再刷带文本）
	var b3: Array = main._bonus_top3_detail(s2)
	_check(b3.size() >= 2, "P1c② top3 聚合 ≥2 源（实际 %d）" % b3.size())
	var sorted_ok := true
	for i in range(1, b3.size()):
		if float(b3[i].power) > float(b3[i - 1].power):
			sorted_ok = false
	_check(sorted_ok, "P1c② top3 强度降序")
	var sup_names := ""
	var habit_why := ""
	for it in b3:
		sup_names += str(it.name) + ","
		if str(it.name) == "习惯":
			habit_why = str(it.why)
	_check(sup_names.contains("习惯") and habit_why.contains("2 个"), "P1c② 玩耍类池条目不计供给（why=%s）" % habit_why)
	var tail := str(main._bonus_top3_text(s2))
	_check(tail.begins_with("✨ 加成来源") and tail.contains("配方"), "P1c② 演算带尾部紧凑串: %s" % tail)
	main._settled_hint()
	await _frames(2)
	var band_txt: Label = main.get_node("NarrBar").get_meta("text")
	_check(str(band_txt.text).contains("加成来源"), "P1c② 天结带尾含归因行: %s" % str(band_txt.text))
	_shot("v15p1c_settled.png")
	# 今日流水完整归因块（展开后逐子件扫）
	var log_body: VBoxContainer = right.get_meta("log_body")
	log_body.visible = true
	main._daylog_refresh(right)
	await _frames(2)
	var found_top3 := false
	for c in log_body.get_children():
		if c is Label and str(c.text).contains("本日加成来源"):
			found_top3 = true
	_check(found_top3, "P1c② 今日流水含 top3 完整归因块")
	_shot("v15p1c_daylog.png")
	print("V15P1B: %d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)
