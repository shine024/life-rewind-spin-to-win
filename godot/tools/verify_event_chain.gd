extends SceneTree
## Godot --headless --path godot --script res://tools/verify_event_chain.gd

const Loader := preload("res://scripts/config_loader.gd")
const EngineScript := preload("res://scripts/engine.gd")
var F: EngineScript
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
	F = EngineScript.new(cfg.files)
	var baseline := func() -> float: return 0.5
	var start: Dictionary = F.create_run(F.default_meta(), baseline).state
	F.begin_life(start, baseline)
	check(F.EVENT_CHAINS.size() == 8, "8 条故事线")
	var roots := {}
	var standalone := 0
	var ids := {}
	for e in F.WEEK_EVENTS + F.EXTRA_WEEK_EVENTS + F.NEG_WEEK_EVENTS + F.EXTRA_NEG_EVENTS:
		check(not ids.has(e.id), "周事件 ID 不重复：" + str(e.id))
		ids[e.id] = true
		if F.EVENT_CHAINS.has(e.id):
			roots[e.id] = e
	for e in F.EXTRA_EVENT_SCENES:
		if ids.has(e[0]):
			standalone += 1
	for id in ["mp3Share", "lostEraser", "examPaperSwap", "rainNoUmbrella", "chartPaper"]:
		if F.EXTRA_WEEK_EVENTS.any(func(e): return e.id == id):
			standalone += 1
	check(standalone == 20, "20 条独立新事件都进入普通池")
	for root_id in F.EVENT_CHAINS:
		var sequence: Array = F.EVENT_CHAINS[root_id]
		check(roots.has(root_id) and sequence.size() in [2, 3], "%s 链头和步数" % root_id)
		if not roots.has(root_id):
			continue
		var s := start.duplicate(true)
		s.exp.math = 730.0
		s.round = 1.0
		_mock_offer(s, roots[root_id])
		var advance_option: Dictionary = roots[root_id].choices[1 if root_id == "momCall" else 0]
		check(F.apply_choice(s, advance_option.id).ok and s.activeChains.get(root_id) == sequence[1], "%s 选中分支后登记下周" % root_id)
		check(not F.apply_choice(s, advance_option.id).ok, "%s 同一选项不能重复提交" % root_id)
		for i in range(1, sequence.size()):
			if i == 1:
				s.round = 2.0 # 固定同学剧情与故事续集同周
			var events := F.setup_week(s, baseline)
			check(s.weekEvent is Dictionary and s.weekEvent.id == sequence[i], "%s 第 %d 步优先续上" % [root_id, i + 1])
			var offered := events.filter(func(e): return e.type == "choice" and e.id == sequence[i])
			check(offered.size() == 1, "%s 续集确实弹出" % sequence[i])
			var step: Dictionary = F.CHAIN_EVENTS[sequence[i]]
			check(F.apply_choice(s, step.choices[0].id).ok, "%s 合法选择可提交" % step.id)
			F.settle_week(s, baseline)
		check(not s.activeChains.has(root_id) and s.chainOutcomes.has(root_id), "%s 完结记录可供结局使用" % root_id)
	var chosen_root: Dictionary = roots.love
	var declined := start.duplicate(true)
	_mock_offer(declined, chosen_root)
	check(F.apply_choice(declined, "love_hold").ok and not declined.activeChains.has("love"), "婉拒后不出现续集")
	check(F._week_cond_met(chosen_root, declined), "首次链头满足出场条件")
	F.era_mark(declined, str(chosen_root.once))
	check(not F._week_cond_met(chosen_root, declined), "同一世不会重复抽到已出现的链头")
	var reward_state := start.duplicate(true)
	reward_state.stats.mood = 50.0
	reward_state.stats.stress = 30.0
	_mock_offer(reward_state, F.CHAIN_EVENTS.loveDecide)
	check(F.apply_choice(reward_state, "love_keep").ok, "选择留在朋友位")
	F.settle_week(reward_state, baseline)
	# V15 P0 前定性校准(_v15_ec_probe.gd 实测 2027-01-02):组5 M3b 周缓冲(settle_week 压力向 15
	# 回归 15%,engine.gd:6264)在选项 fx 之后叠加——stress 实测 24.4=26+(15-26)*0.15,旧期望 26 为
	# M3b 前口径;「按选中项发放」语义不变(mood 47 实证,默认项无此 fx),批0 linkSkip 无关
	# (54a45a0 基线同红)。沿 f0b9040 修即校准先例。
	var stress_expect := F.r1(26.0 + (15.0 - 26.0) * 0.15)
	check(is_equal_approx(float(reward_state.stats.mood), 47.0) and is_equal_approx(float(reward_state.stats.stress), stress_expect), "周结按选中项发放心情 -3、压力 -4（含组5 M3b 周缓冲回归），而非默认项")
	var fallback := start.duplicate(true)
	_mock_offer(fallback, chosen_root)
	F.settle_week(fallback, baseline)
	check(fallback.activeChains.get("love") == "loveMeet", "未选择时按默认分支继续")
	var meta := F.default_meta()
	meta.stageId = "junior_y2"
	meta.activeChains = {"love": "loveMeet"}
	meta.chainOutcomes = {"contestEv": "cf_steady"}
	var decoded: Dictionary = JSON.parse_string(JSON.stringify(meta))
	var restored: Dictionary = F.create_run(decoded, baseline).state
	check(restored.chainOutcomes.get("contestEv") == "cf_steady", "跨学段保留已结束分支")
	check(restored.weekEvent is Dictionary and restored.weekEvent.id == "loveMeet", "跨学段可续链")
	F.new_life_reset(decoded)
	check(decoded.activeChains.is_empty() and decoded.chainOutcomes.is_empty(), "下一世不继承本世的待续剧情")
	var reaction_texts := {}
	for person in F.PERSONALITIES:
		start.hobbies = person.combo.duplicate()
		var ev := F.weekly_choice_event(start, chosen_root, chosen_root.choices)
		check(str(person.name) in ev.text, "%s 有具名反应" % person.name)
		reaction_texts[ev.text.get_slice("\n", 1).get_slice("：", 1)] = true
	check(reaction_texts.size() == 6, "六种性格的反应不同")
	print("EVENT_CHAIN: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _mock_offer(state: Dictionary, ev: Dictionary) -> void:
	state.weekEvent = ev
	state.weekChoice = {"evId": ev.id, "chosen": null}
	state.pendingChoiceOptions = {"id": ev.id, "options": ev.choices}
