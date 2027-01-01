extends SceneTree
## Godot --headless --path godot --script res://tools/verify_hidden_traits.gd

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
	var rng := func() -> float: return 0.5
	var state: Dictionary = F.create_run(F.default_meta(), rng).state
	F.begin_life(state, rng)
	check(F.HIDDEN_TRAITS.size() == 7, "七种性格定义")
	var profiles := {
		"focused": ["listen", "notes", "homework"],
		"curious": ["handup"],
		"restKeeper": ["sleep"],
		"connector": ["chatBeh"],
		"explorer": ["reading"],
		"balancedDay": ["listen", "homework", "sleep"],
		"hardDriver": ["listen", "notes", "homework"],
	}
	for id in F.HIDDEN_TRAITS:
		var s := state.duplicate(true)
		_set_board(s, profiles[id])
		s.stats.stress = 80.0 if id == "hardDriver" else 30.0
		var required: int = F.HIDDEN_TRAITS[id].days
		for day in range(required - 1):
			F._observe_traits(s, [])
		check(not s.hiddenTraits.has(id), "%s 未到门槛不解锁" % id)
		_set_board(s, [])
		F._observe_traits(s, [])
		check(s.traitProgress[id] == 0, "%s 连续记录中断清零" % id)
		_set_board(s, profiles[id])
		var events: Array = []
		for day in range(required + 1):
			F._observe_traits(s, events)
		check(s.hiddenTraits.has(id), "%s 满足条件后发现" % id)
		check(events.filter(func(e): return e.type == "traitDiscovered" and e.id == id).size() == 1, "%s 通知不重复" % id)
		check(str(F.HIDDEN_TRAITS[id].name) in str(F.psych_profile_lines(s)[0].text), "%s 进入周结侧写" % id)
	var settled := state.duplicate(true)
	_set_board(settled, ["chatBeh"])
	settled.hand = []
	settled.traitProgress = {"connector": 3}
	var result := F.settle_day(settled, rng)
	check(result.ok and settled.hiddenTraits.has("connector"), "真实天结路径触发发现")
	check(not F.settle_day(settled, rng).ok, "重复天结不计次数")
	var meta := F.default_meta()
	meta.stageId = "junior_y2"
	meta.hiddenTraits = settled.hiddenTraits.duplicate()
	meta.traitProgress = {"focused": 2}
	meta.discoveredTraits = ["connector"]
	var saved: Dictionary = JSON.parse_string(JSON.stringify(meta))
	var next_stage: Dictionary = F.create_run(saved, rng).state
	check(next_stage.hiddenTraits.has("connector") and next_stage.traitProgress.focused == 2, "跨学段保留性格和计数")
	F.new_life_reset(saved)
	check(saved.hiddenTraits.is_empty() and saved.traitProgress.is_empty() and saved.discoveredTraits.has("connector"), "轮回重置本世倾向，保留历世发现")
	print("HIDDEN_TRAITS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _set_board(state: Dictionary, ids: Array) -> void:
	state.board = F.make_board([])
	state.dayKind = "teach"
	state.bondEventToday = false
	for i in range(ids.size()):
		var cell: Dictionary = state.board[i]
		if ids[i] == "reading":
			cell.kind = "play"
			cell.content = "reading"
		else:
			cell.kind = "behavior"
			cell.bclass = "gen"
			cell.behavior = {"id": ids[i], "uid": "s%d" % i, "tier": 1.0}
