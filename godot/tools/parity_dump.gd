extends SceneTree
## T2 parity dump（headless）：
##   Godot_v4.5.1-stable_win64_console.exe --headless --path godot --script res://tools/parity_dump.gd -- [runs]
## 输出格式：seed|policy|stageId:tier,...|endingId|lifeScore
## V10 全随机盘面起（owner 已解除 parity 约束）：引擎语义 Godot 独占、与 web V9 分叉——
## 本工具只产出 Godot V10 基线记录（见 docs/v10_parity_baseline.md），
## 不再与 parity_dump.js（web V9 冻结 oracle）断言相等；parity_diff.js 保留仅供历史对照。

const RUNS_DEFAULT := 20


func _initialize() -> void:
	var runs := RUNS_DEFAULT
	for arg in OS.get_cmdline_user_args():
		var n := int(arg)
		if n > 0:
			runs = n
	var ConfigLoaderScript := preload("res://scripts/config_loader.gd")
	var cfg = ConfigLoaderScript.new()
	if not cfg.errors.is_empty():
		for e in cfg.errors:
			printerr("FAIL  %s" % e)
		quit(1)
		return
	var EngineScript := preload("res://scripts/engine.gd")
	var eng = EngineScript.new(cfg.files)
	var ParityScript := preload("res://scripts/parity.gd")
	var par = ParityScript.new(eng)
	for i in range(runs):
		var seed := 5000 + i * 91
		for policy in ["smart", "random"]:
			var r: Dictionary = par.play_life(seed, policy)
			var stage_parts: Array = []
			for s in r.stages:
				stage_parts.append("%s:%s" % [str(s.stageId), str(s.tier)])
			var ending_id := "-"
			var life_score := "-"
			if r.ending != null and not r.ending.is_empty():
				ending_id = str(r.ending.id)
				life_score = str(r.ending.lifeScore)
			print("%d|%s|%s|%s|%s" % [seed, policy, ",".join(stage_parts), ending_id, life_score])
	quit(0)
