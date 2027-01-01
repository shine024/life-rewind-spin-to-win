extends SceneTree
## _v15_ec_probe.gd —— 一次性定性探针(2027-01-02):event_chain 既有红
## 「周结按选中项发放心情 -3、压力 -4」断言期望值 26 是否被组5 M3b
## 周缓冲(settle_week 压力向 15 回归 15%,engine.gd:6264)改写。
## 跑法:Godot --headless --path godot --script res://tools/_v15_ec_probe.gd
## 定性后保留登记(沿 _b5_topdiag_probe.gd 惯例),下批复现用。

const Loader := preload("res://scripts/config_loader.gd")
const EngineScript := preload("res://scripts/engine.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var cfg := Loader.new()
	if not cfg.errors.is_empty():
		printerr(cfg.errors)
		quit(1)
		return
	var F: EngineScript = EngineScript.new(cfg.files)
	var baseline := func() -> float: return 0.5
	var start: Dictionary = F.create_run(F.default_meta(), baseline).state
	F.begin_life(start, baseline)
	var reward_state := start.duplicate(true)
	reward_state.stats.mood = 50.0
	reward_state.stats.stress = 30.0
	reward_state.weekEvent = F.CHAIN_EVENTS.loveDecide
	reward_state.weekChoice = {"evId": "loveDecide", "chosen": null}
	reward_state.pendingChoiceOptions = {"id": "loveDecide", "options": F.CHAIN_EVENTS.loveDecide.choices}
	var ok: Dictionary = F.apply_choice(reward_state, "love_keep")
	print("apply_choice ok=", ok.get("ok"), " chosen=", str(reward_state.weekChoice.get("chosen")))
	F.settle_week(reward_state, baseline)
	var mood := float(reward_state.stats.mood)
	var stress := float(reward_state.stats.stress)
	print("mood=%.2f (期望 47=50-3)" % mood)
	print("stress=%.2f (旧期望 26=30-4;M3b 后理论=%.2f)" % [stress, 26.0 + (15.0 - 26.0) * 0.15])
	print("fx 生效判定: mood==47 → %s;stress 与 24.35 邻近 → %s" % [
		str(is_equal_approx(mood, 47.0)), str(absf(stress - 24.35) < 0.06)])
	quit(0)
