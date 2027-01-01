extends SceneTree
## Godot --headless --path godot --script res://tools/verify_endings_v2.gd

const Loader := preload("res://scripts/config_loader.gd")
const EngineScript := preload("res://scripts/engine.gd")
const Cards := preload("res://scripts/ui/ending_card_map.gd")
const Stories := preload("res://scripts/ui/training_epilogues.gd")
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
	var meta := F.default_meta()
	var plain: Dictionary = F.create_run(meta, rng).state
	plain.result = {"tier": {"id": "u_putong", "name": "普通本科", "rank": 1}}
	plain.thinking = 55.0
	plain.hobbies = []
	plain.values = {"freedom": 50.0, "connection": 50.0, "achievement": 50.0}
	var original := F.compute_ending(plain, meta)
	check(original.id == "ordinary", "无附加经历仍可达成原结局")
	check(F.ENDINGS.size() == 32 and F.ENDING_VARIANTS.size() == 18, "13 个原结局、18 个新结局和 1 个终极尾声")
	for id in F.ENDING_VARIANTS:
		var s := plain.duplicate(true)
		var req: Dictionary = F.ENDING_VARIANTS[id].when
		if req.has("skill"):
			s.interestSkills[req.skill] = req.min
		if req.has("chain"):
			s.chainOutcomes[req.chain] = req.choice
		if req.has("trait"):
			s.hiddenTraits.append(req.trait)
		if req.has("value"):
			s.values[req.value] = req.min
		if req.has("thinkingMin"):
			s.thinking = req.thinkingMin
		if req.has("happinessMin"):
			s.happiness = req.happinessMin
		if req.has("luckMin"):
			s.luck = req.luckMin
		var ending := F.compute_ending(s, meta)
		check(ending.id == id, "%s 可以由完整判定选出，实际 %s" % [id, ending.id])
		check(ending.baseId == "ordinary" and ending.uni == original.uni, "%s 不改录取档位" % id)
		check(Cards.ending_card_texture(ending.art_group) != null, "%s 可加载复用卡面" % id)
		check(Stories.select(ending).text == F.ENDING_VARIANTS[id].text, "%s 使用独立人生文案" % id)
		check(ending.epilogue.beats.size() == 4 and ending.epilogue.beats[0] == ending.text, "%s 使用独立尾声开头" % id)
		s.burnout = 4.0
		check(F.compute_ending(s, meta).id == "burnoutDead", "%s 不会遮住透支结局" % id)
	var review := F.final_assessment(plain, original, rng)
	check(review.rows.size() == 5 and review.moments.size() == 3, "五项评分和三条插曲")
	var contributions := 0
	var weights := 0
	for axis in review.rows:
		weights += int(axis.weight)
		contributions += int(axis.score) * int(axis.weight)
		check(int(axis.score) >= 0 and int(axis.score) <= 100, "%s 分数在 0–100" % axis.id)
	check(weights == 100 and review.score == roundi(contributions / 100.0), "总分按可见权重计算")
	var high := plain.duplicate(true)
	high.luck = 100.0
	var low := plain.duplicate(true)
	low.luck = 0.0
	var scenario := func() -> float: return 0.55
	check(F.final_assessment(high, original, scenario).moments[0].delta > 0 and F.final_assessment(low, original, scenario).moments[0].delta < 0, "相同抽样点受幸运值影响")
	check(F.final_assessment(plain, original, rng) == review, "同输入与同随机序列得分一致")
	var completed := F.default_meta()
	for id in F.CORE_ENDINGS.slice(0, 7):
		completed.endings.append({"id": id, "life": completed.endings.size() + 1, "score": 80})
	check(F.core_ending_count(F.ending_archive(completed)) == 7 and not F.claim_ultimate_ending(completed, 7, 80), "缺一个核心时终极仍锁住")
	completed.endings.append({"id": "judge", "life": 8, "score": 90})
	check(F.claim_ultimate_ending(completed, 8, 90), "集齐八个核心只解锁一次")
	check(not F.claim_ultimate_ending(completed, 9, 100), "不能用后续轮次覆盖首次解锁记录")
	check(F.ending_archive(completed)[F.ULTIMATE_ENDING].first == 8, "终极档案保留解锁轮次")
	check(F.ENDINGS[F.ULTIMATE_ENDING].epilogue.beats.size() == 4, "终极结局有独立四拍")
	F.new_life_reset(completed)
	check(F.ending_archive(completed).has(F.ULTIMATE_ENDING), "开启新一世后终极徽记仍在")
	print("ENDINGS_V2: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
