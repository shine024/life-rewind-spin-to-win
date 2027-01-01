extends SceneTree
## V15 评审走查·续跑探针(自用;第 8 屏起:读档链/期末盘/高一分班考+喘息/中考 Boss/高考/结局/跨世)
## 跑法: D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/_v15_walk2.gd
## 产出: godot/ui_review/v15w2_*.png
## 依赖: user:// 有 walk1 遗留档(初一学期末 result 态)→先测读档链,再弃档重跑 seed 999 快进

const RUN := "user://fmr_run_v9.json"
const META := "user://fmr_meta_v9.json"
const SETF := "user://fmr_settings_v1.json"
const BAK := "user://_v15walk_bak/"

var G
var out := "res://ui_review"
var seen := {}


func _initialize() -> void:
	Engine.time_scale = 6.0
	_backup()
	var gs := load("res://scripts/game.gd")
	var game := Node.new()
	game.set_script(gs)
	game.name = "Game"
	root.add_child(game)
	await process_frame
	G = root.get_node("Game")
	var scene := load("res://scenes/main.tscn")
	var main = scene.instantiate()
	root.add_child(main)
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))

	# ---- 0. 读档链(有档态 title+continue→result 层再现) ----
	var has_run := FileAccess.file_exists(RUN)
	var t = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(t)
	current_scene = t
	await _frames(20)
	_shot("v15w2_00_title_havesave.png")
	t.free()
	await process_frame
	if has_run:
		var ok: bool = G.continue_run()
		await _frames(30)
		print("probe: continue_run=", ok, " phase=", str(G.state.get("phase", "")), " round=", str(int(G.state.get("round", 0))))
		_shot("v15w2_01_resume_result.png")

	# ---- 1. 弃档重跑 seed 999:快进到期末考试日(初一 W6D4) ----
	_rm(RUN)
	G.start_new_life(999)
	await process_frame
	G.story_skip()
	await _frames(60)
	await _ff_day_in_semester(6, 4)   # 初一 W6D4=期末①(语数英日)
	await _frames(40)
	_shot("v15w2_02_final_board.png")
	G.settle_current_round()
	await _wait_playback()
	await _frames(30)
	_shot("v15w2_03_final_day1_result.png")
	await _auto_dayplan()
	# D5 期末②
	if await _dispose_pending():
		pass
	G.next_round()
	await _frames(60)
	_shot("v15w2_04_final_board_d2.png")
	G.settle_current_round()
	await _wait_playback()
	await _frames(30)
	_shot("v15w2_05_final_day2_result.png")
	await _auto_dayplan()
	# 学期收口→选校层(先截再选)
	await _to_result()
	await _frames(40)
	_shot("v15w2_06_semester_result.png")
	await _dispose_result_chain(true)
	await _frames(40)
	_shot("v15w2_07_next_semester.png")

	# ---- 2. 快进高一:分班考/喘息日 ----
	await _ff_stage("senior_y1", 500)
	await _frames(50)
	_shot("v15w2_08_placement_board.png")
	G.settle_current_round()
	await _wait_playback()
	await _frames(30)
	_shot("v15w2_09_placement_result.png")
	await _auto_dayplan()
	await _days_to(1, 6)   # 高一 W1D6=周日喘息
	await _frames(40)
	_shot("v15w2_10_rest_day.png")
	G.settle_current_round()
	await _wait_playback()
	await _frames(30)
	_shot("v15w2_11_rest_settled.png")
	await _auto_dayplan()

	# ---- 3. 快进中考 Boss 局 ----
	await _ff_exam_unit("zhongkao", 1200)
	await _frames(60)
	_shot("v15w2_12_boss_preview.png")
	_shot("v15w2_13_zhongkao_board.png")
	await _rounds(6)
	await _frames(30)
	_shot("v15w2_14_zhongkao_after.png")
	await _to_result()
	await _dispose_result_chain(true)
	await _frames(40)
	_shot("v15w2_15_after_zhongkao.png")

	# ---- 4. 快进高考 ----
	await _ff_exam_unit("gaokao", 2000)
	await _frames(60)
	_shot("v15w2_16_gaokao_preview.png")
	_shot("v15w2_17_gaokao_board.png")
	await _rounds(6)
	await _frames(30)
	_shot("v15w2_18_gaokao_after.png")
	await _to_result()
	await _frames(60)
	_shot("v15w2_19_ending.png")
	await _dispose_result_chain(true)
	await _frames(60)
	_shot("v15w2_20_after_ending.png")

	# ---- 5. 跨世:知识保留候选/下一世 ----
	var cands: Array = G.knowledge_keep_candidates()
	print("probe: keep_candidates=", str(cands))
	if not cands.is_empty():
		G.choose_knowledge_carry(str((cands[0] as Dictionary).get("id", cands[0])), false)
	G.start_next_life(4242)
	await _frames(90)
	_shot("v15w2_21_next_life.png")

	# ---- 6. 图鉴(title 有档态第 2 次) ----
	G.start_new_life(4242)
	G.story_skip()
	await _frames(30)
	# 造一条结局记录入 meta 便于图鉴有内容
	var m: Dictionary = G.meta
	if not (m.get("endings") is Array):
		m.endings = []
	if (m.endings as Array).is_empty():
		m.endings.append({"life": 1.0, "id": "ordinary", "name": "普通本科", "score": 68.0})
		G.SV.save_meta(m)
	G.open_gallery_on_title = true
	t = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(t)
	current_scene = t
	await _frames(30)
	_shot("v15w2_22_gallery.png")
	t.free()
	await process_frame

	_restore()
	print("V15_WALK2_DONE")
	quit(0)


# ============ 通用处置(同 walk1) ============

func _dispose_pending() -> bool:
	var st: Dictionary = G.state
	if str(st.get("phase")) == "story":
		G.story_skip()
		await process_frame
		return true
	var ic: Dictionary = st.get("impulseChoice") if st.get("impulseChoice") is Dictionary else {}
	if not ic.is_empty() and ic.get("chosen") == null:
		_snap_once("impulse", "v15w2_impulse.png")
		G.choose_impulse(0)
		await process_frame
		return true
	var pend: Variant = st.get("pendingChoiceOptions")
	if pend is Dictionary and not (pend as Dictionary).is_empty():
		var pid := str(pend.get("id", ""))
		if pid == "dayPlan":
			var opts: Array = pend.get("options", [])
			if not opts.is_empty():
				G.choose_option(str(opts[0].id))
				await process_frame
				return true
			return false
		_snap_once("choice_" + pid, "v15w2_choice_%s.png" % pid)
		var opts2: Array = pend.get("options", [])
		if not opts2.is_empty():
			G.choose_option(str(opts2[0].id))
			await process_frame
			return true
	return false


func _auto_dayplan() -> void:
	if str(G.state.get("phase")) == "daily" and bool(G.state.get("settled")) == true:
		var pend: Variant = G.state.get("pendingChoiceOptions")
		if not (pend is Dictionary):
			if G.open_day_plan():
				await process_frame
				var p2: Variant = G.state.get("pendingChoiceOptions")
				if p2 is Dictionary:
					var opts: Array = p2.get("options", [])
					if not opts.is_empty():
						_snap_once("dayplan", "v15w2_dayplan.png")
						G.choose_option(str(opts[0].id))
						await process_frame


## result 链:result_next(含选校自动第一所)→仍 result 则 start_next_run 推进新学段
func _dispose_result_chain(_show_school := false) -> void:
	var guard := 0
	while guard < 40:
		guard += 1
		var phase := str(G.state.get("phase", ""))
		if phase == "result":
			_snap_once("result", "v15w2_result_stage.png")
			G.result_next()
			await process_frame
			if str(G.state.get("phase", "")) == "result":
				if str(G.state.get("stageAfter", "")) == "ending":
					G.start_next_life()   # 结局链:finalize 已入图鉴/重置 meta,直接开下一世
				else:
					G.start_next_run()   # 选校已由 result_next 工具口径自动完成;推进新学段
				await process_frame
			continue
		if phase == "daily" or phase == "exam":
			# 升段成功;高二起选科兜底(3+1+2 理科默认)
			var st2: Dictionary = G.state
			if str(st2.get("stageId", "")).begins_with("senior") and not (st2.get("track") is Array):
				var r2: Dictionary = G.set_track(["physics", "chemistry", "biology"])
				print("probe: set_track=", str(r2.get("ok")))
			return
		if G.state.get("result") is Dictionary or G.ui_flags.get("choice_pending") is Dictionary:
			G.result_next()
			await process_frame
			continue
		await process_frame


func _to_result() -> void:
	var guard := 0
	while str(G.state.get("phase", "")) != "result" and guard < 30:
		guard += 1
		if await _dispose_pending():
			continue
		if bool(G.state.get("settled")) != true:
			G.settle_current_round()
			await _wait_playback()
			continue
		G.next_round()
		await process_frame


func _days(n: int) -> void:
	var done := 0
	var guard := 0
	while done < n and guard < n * 10 + 300:
		guard += 1
		if await _dispose_pending():
			continue
		var st: Dictionary = G.state
		var phase := str(st.get("phase", ""))
		if phase == "result":
			await _dispose_result_chain()
			continue
		if phase == "daily" or phase == "exam":
			if bool(st.get("settled")) != true:
				G.settle_current_round()
				await _wait_playback()
				done += 1
				await _auto_dayplan()
				continue
			G.next_round()
			await process_frame
			continue
		await process_frame


## 快进到本学期第 w 周 第 d 天(初一 W6D4=期末①)
func _ff_day_in_semester(w: int, d: int) -> void:
	var guard := 0
	while guard < 260:
		guard += 1
		var st: Dictionary = G.state
		if str(st.get("phase", "")) == "daily" and int(st.get("round", 0)) == w and int(st.get("dayIndex", 0)) == d and not bool(st.get("settled")):
			return
		if await _dispose_pending():
			continue
		var phase := str(st.get("phase", ""))
		if phase == "result":
			await _dispose_result_chain()
			continue
		if phase == "daily" or phase == "exam":
			if bool(st.get("settled")) != true:
				G.settle_current_round()
				await _wait_playback()
				await _auto_dayplan()
				continue
			G.next_round()
			await process_frame
			continue
		await process_frame


## 快进到指定 stage 的第 w 周(喘息日定位)
func _days_to(w: int, d: int) -> void:
	var guard := 0
	while guard < 80:
		guard += 1
		var st: Dictionary = G.state
		if str(st.get("phase", "")) == "daily" and int(st.get("round", 0)) == w and int(st.get("dayIndex", 0)) == d and not bool(st.get("settled")):
			return
		if await _dispose_pending():
			continue
		if bool(st.get("settled")) != true:
			G.settle_current_round()
			await _wait_playback()
			await _auto_dayplan()
			continue
		G.next_round()
		await process_frame


func _ff_stage(target: String, max_days: int) -> void:
	var guard := 0
	while str(G.state.get("stageId", "")) != target and guard < max_days:
		guard += 1
		if await _dispose_pending():
			continue
		var st: Dictionary = G.state
		var phase := str(st.get("phase", ""))
		if phase == "result":
			await _dispose_result_chain()
			continue
		if phase == "daily" or phase == "exam":
			if bool(st.get("settled")) != true:
				G.settle_current_round()
				await _wait_playback()
				await _auto_dayplan()
				continue
			G.next_round()
			await process_frame
			continue
		await process_frame


func _ff_exam_unit(kind: String, max_days: int) -> void:
	var guard := 0
	while guard < max_days:
		guard += 1
		var st: Dictionary = G.state
		if str(st.get("phase")) == "exam" and str(st.get("examType", "")) == kind:
			return
		# 高中选科兜底(3+1+2 理科默认;探针自动化,不影响评审结论)
		if str(st.get("stageId", "")).begins_with("senior") and not (st.get("track") is Array):
			var r0: Dictionary = G.set_track(["physics", "chemistry", "biology"])
			print("probe: set_track(early)=", str(r0.get("ok")))
		if await _dispose_pending():
			continue
		var phase := str(st.get("phase", ""))
		if phase == "result":
			await _dispose_result_chain()
			continue
		if phase == "daily" or phase == "exam":
			if bool(st.get("settled")) != true:
				G.settle_current_round()
				await _wait_playback()
				await _auto_dayplan()
				continue
			G.next_round()
			await process_frame
			continue
		await process_frame


func _rounds(n: int) -> void:
	var done := 0
	var guard := 0
	while done < n and guard < n * 12 + 60:
		guard += 1
		if await _dispose_pending():
			continue
		if str(G.state.get("phase")) != "exam":
			return
		if bool(G.state.get("settled")) != true:
			G.draw_behavior()
			await process_frame
			G.settle_current_round()
			await _wait_playback()
			done += 1
			continue
		G.next_round()
		await process_frame


func _wait_playback() -> void:
	var pb = G.main_ui.get("settle_playback") if G.main_ui != null else null
	var guard := 0
	while guard < 600:
		guard += 1
		if pb == null or not bool(pb.get("playing")):
			break
		await process_frame


func _snap_once(key: String, path: String) -> void:
	if seen.has(key):
		return
	seen[key] = 1
	_shot(path)


func _shot(path: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(out + "/" + path))
	print("shot: ", path)


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _rm(p: String) -> void:
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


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


func _restore() -> void:
	for p in [RUN, META, SETF]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		if FileAccess.file_exists(BAK + p.get_file()):
			var f := FileAccess.open(BAK + p.get_file(), FileAccess.READ)
			var raw := f.get_as_text()
			f.close()
			var w := FileAccess.open(p, FileAccess.WRITE)
			w.store_string(raw)
			w.close()
			DirAccess.remove_absolute(ProjectSettings.globalize_path(BAK + p.get_file()))
