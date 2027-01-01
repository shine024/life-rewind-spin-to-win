extends SceneTree
## V15 深度可玩性评审·实机走查探针(自用;评审报告登记;跑完可删)
## 跑法: D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/_v15_walk.gd
## 产出: godot/ui_review/v15_walk_*.png (1280×720 真窗口)
## 只读评审:引擎/游戏代码零改动;user:// 三档备份/恢复;固定 seed=4242;决策点自动选第 0 项
## 路线: 序章→初一W1 细走(抽取/冲动/月考/期末/学期收口)→选校→快进高一(分班考/喘息日)
##       →初三→中考 Boss 局→…→高考→结局→图鉴→转世仪式

const RUN := "user://fmr_run_v9.json"
const META := "user://fmr_meta_v9.json"
const SETF := "user://fmr_settings_v1.json"
const BAK := "user://_v15walk_bak/"

var G
var out := "res://ui_review"
var seen := {}


func _initialize() -> void:
	Engine.time_scale = 6.0 # 动画加速(rng 无涉;结算演出等待照常轮询 playing)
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
	_rm(RUN)
	_rm(META)
	G.start_new_life(4242)
	await process_frame
	await _frames(20)

	# ---- A. 序章/开学(上手曲线) ----
	_shot("v15_walk_01_prologue.png")
	G.story_skip()
	await _frames(90)
	_shot("v15_walk_02_first_board.png")

	# ---- B. 日常细走:抽取/冲动/月考/期末/学期收口 ----
	await _days(6, [])           # W1 剩余+W2,途中弹层自动截帧
	G.draw_behavior()            # 免费定向抽取(入池)
	await _frames(30)
	_shot("v15_walk_03_draw.png")
	await _days(8, [])           # 到 W3D5 月考日
	_shot("v15_walk_04_monthly_board.png")
	G.settle_current_round()
	await _wait_playback()
	await _frames(40)
	_shot("v15_walk_05_monthly_result.png")
	await _auto_dayplan()
	await _days(16, [])          # W4..W6:商城(shop_open 由 UI 商城节拍点弹,探针手动开)
	G.shop_toggle(true)
	await _frames(30)
	_shot("v15_walk_06_shop.png")
	G.shop_toggle(false)
	await _days(30, [])          # 推到期末+学期收口
	_shot("v15_walk_07_final_result.png")

	# ---- C. result 链自动处置(选校/知识/升初二) ----
	await _dispose_result_chain()
	await _frames(60)
	_shot("v15_walk_08_next_semester.png")

	# ---- D. 快进到高一(分班考/喘息日) ----
	await _ff_stage("senior_y1", 400)
	await _frames(60)
	_shot("v15_walk_09_placement.png")
	await _days(11, [])
	_shot("v15_walk_10_senior_rest.png")

	# ---- E. 快进到中考 Boss 局 ----
	await _ff_exam_unit("zhongkao", 400)
	await _frames(60)
	_shot("v15_walk_11_boss_preview.png")
	_shot("v15_walk_12_zhongkao_board.png")
	await _rounds(6)
	_shot("v15_walk_13_zhongkao_after.png")
	await _dispose_result_chain()

	# ---- F. 快进到高考 ----
	await _ff_exam_unit("gaokao", 900)
	await _frames(60)
	_shot("v15_walk_14_gaokao_board.png")
	await _rounds(6)
	await _dispose_result_chain()   # ending 链
	await _frames(90)
	_shot("v15_walk_15_ending.png")

	# ---- G. 图鉴/转世 ----
	G.start_next_life(777)
	await _frames(90)
	_shot("v15_walk_16_next_life.png")

	_restore()
	print("V15_WALK_DONE")
	quit(0)


# ============ 通用处置 ============

## 冲动/周事件/安排卡等弹层处置(截帧一次)
func _dispose_pending() -> bool:
	var st: Dictionary = G.state
	var ic: Dictionary = st.get("impulseChoice") if st.get("impulseChoice") is Dictionary else {}
	if not ic.is_empty() and ic.get("chosen") == null:
		_snap_once("impulse", "v15_walk_impulse.png")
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
		_snap_once("choice_" + pid, "v15_walk_choice_%s.png" % pid)
		var opts2: Array = pend.get("options", [])
		if not opts2.is_empty():
			G.choose_option(str(opts2[0].id))
			await process_frame
			return true
	return false


## 结算后主动开安排卡(自动开+选第 0)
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
						_snap_once("dayplan", "v15_walk_dayplan.png")
						G.choose_option(str(opts[0].id))
						await process_frame


## result 链:result_next(含选校自动第一所)→知识保留→升段
func _dispose_result_chain() -> void:
	var guard := 0
	while guard < 40:
		guard += 1
		var phase := str(G.state.get("phase", ""))
		if phase == "result":
			_snap_once("result", "v15_walk_result_stage.png")
			G.result_next()
			await process_frame
			continue
		if phase == "school":
			var opts: Array = G.school_options()
			_snap_once("school", "v15_walk_school.png")
			if not opts.is_empty():
				G.choose_school(str((opts[0] as Dictionary).get("id", "")))
			await process_frame
			continue
		if phase == "daily" or phase == "exam":
			# 升段成功;若挂在知识保留(meta.expPending)由 begin 链处理,这里退出
			return
		# 兜底:再试一次 result_next(可能 pending 弹层在 ui_flags)
		if G.state.get("result") is Dictionary or G.ui_flags.get("choice_pending") is Dictionary:
			G.result_next()
			await process_frame
			continue
		await process_frame


## 快进 N 天(自动处置全部弹层;结算演出等待)
func _days(n: int, _tags: Array) -> void:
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


## 快进到指定 stageId(如 senior_y1)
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
				continue
			G.next_round()
			await process_frame
			continue
		await process_frame


## 快进到 Boss 考试局(zhongkao/gaokao:exam unit phase=exam)
func _ff_exam_unit(kind: String, max_days: int) -> void:
	var guard := 0
	while guard < max_days:
		guard += 1
		var st: Dictionary = G.state
		if str(st.get("phase")) == "exam" and str(st.get("examType", "")) == kind:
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
				continue
			G.next_round()
			await process_frame
			continue
		await process_frame


## 考试局推进 N 轮(轮间自动抽取入池:考试局节奏=抽 answer 牌)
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
			G.draw_behavior() # 考试局定向抽取(answer 供给)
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
