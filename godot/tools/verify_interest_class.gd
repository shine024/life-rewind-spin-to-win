extends SceneTree
## Godot --headless --path godot --script res://tools/verify_interest_class.gd

const Loader := preload("res://scripts/config_loader.gd")
const EngineScript := preload("res://scripts/engine.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL  " + label)


func _run() -> void:
	var cfg := Loader.new()
	if not cfg.errors.is_empty():
		printerr(cfg.errors)
		quit(1)
		return
	var F := EngineScript.new(cfg.files)
	var rng := func() -> float: return 0.5
	var state: Dictionary = F.create_run(F.default_meta(), rng).state
	F.begin_life(state, rng)
	check(F.INTEREST_CLASSES.size() == 5, "五门课程在目录中")
	check(F.SHOP_SECTIONS[-1].name == "兴趣班", "商城独立分区")
	state.shop = {"open": true}
	state.sp = 0.0
	check(not F.buy_item(state, "basketballClass").ok and state.sp == 0.0, "余额不足拒绝购买且不扣费")
	state.sp = 100.0
	check(F.buy_item(state, "basketballClass").ok and state.sp == 84.0, "报名一次扣 16 积分")
	check(not F.buy_item(state, "basketballClass").ok and state.sp == 84.0, "同一门不可重复付费")
	check(_lesson_cells(state).is_empty(), "报名当日不挤占课时")
	var control := state.duplicate(true)
	control.interestClass = ""
	F.setup_week(control, rng)
	F.setup_week(state, rng)
	var lessons := _lesson_cells(state)
	check(lessons.size() == 1 and _course_slots(control) == _course_slots(state), "周一一格兴趣课，正式课表不变")
	check(state.board.filter(func(cell): return cell.kind == "blank").size() == F.BLANK_CELLS - 1, "只花费一格空白")
	check(F.reroll_board(state, rng).ok and _lesson_cells(state) == lessons, "加转保留这节兴趣班")
	state.interestSkills.basketballClass = 3
	state.hand = []
	var result := F.settle_day(state, rng)
	check(result.ok and state.interestSkills.basketballClass == 4, "上课结算增加熟练度")
	check(state.hobbies.has("sports"), "第四次上课养成运动爱好")
	check(result.summary.lines[0].type == "interest", "结算先展示上课结果")
	check(not F.settle_day(state, rng).ok and state.interestSkills.basketballClass == 4, "当天重复结算不涨熟练度")
	check(F.next_round(state, rng).ok and _lesson_cells(state).is_empty(), "第二天不会重复排课")
	state.shop = {"open": true}
	check(F.buy_item(state, "writingClass").ok, "可以再学一门兴趣班")
	var wallet := float(state.sp)
	check(F.buy_item(state, "basketballClass").ok and state.sp == wallet, "已报名的课程切换免费")
	check(state.interestSkills.basketballClass == 4, "切换不会重置原熟练度")
	var meta := F.default_meta()
	meta.stageId = "junior_y2"
	meta.interestClass = state.interestClass
	meta.interestSkills = state.interestSkills.duplicate()
	var reloaded: Dictionary = F.create_run(meta, rng).state
	check(reloaded.interestSkills.basketballClass == 4 and _lesson_cells(reloaded).size() == 1, "跨学段继续排课并保留进度")
	F.new_life_reset(meta)
	check(meta.interestSkills.is_empty() and meta.interestClass.is_empty(), "开启新一世重置报名")
	print("INTEREST_CLASS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _lesson_cells(state: Dictionary) -> Array:
	return state.board.filter(func(cell): return cell.kind == "interest").map(func(cell): return cell.idx)


func _course_slots(state: Dictionary) -> Array:
	return state.board.filter(func(cell): return cell.kind == "course").map(func(cell): return [cell.idx, cell.content])
