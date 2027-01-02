extends SceneTree
## T9 平衡对照（headless）：Godot 版 N 局 sim，输出结局/大学档/留级分布
##   Godot --headless --path godot --script res://tools/sim_balance.gd -- [runs] [policy]
## 与 docs/sim_v9_report_2000.txt 基线对照（±5% 可接受）：
##   smart: 顶尖 ~65% 满分 ~58% 留级 0 | random: 顶尖 ~30% 985 ~36% 留级 ~0.07/世

const ParityScript := preload("res://scripts/parity.gd")


func _initialize() -> void:
	var runs := 200
	var policy := ""
	var offset := 0 # 分段复测用:seed 偏移(seed=5000+(offset+i)*91)——2000 档拆 4 段绕后台 30 分钟上限
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("o") and int(arg.substr(1)) >= 0:
			offset = int(arg.substr(1))
			continue
		var n := int(arg)
		if n > 0:
			runs = n
		elif arg == "smart" or arg == "random":
			policy = arg
	var ConfigLoaderScript := preload("res://scripts/config_loader.gd")
	var cfg = ConfigLoaderScript.new()
	var EngineScript := preload("res://scripts/engine.gd")
	var F = EngineScript.new(cfg.files)
	var par = ParityScript.new(F)
	var policies: Array = [policy] if policy != "" else ["smart", "random"]
	for pol in policies:
		var endings := {}
		var uni := {}
		var retained_total := 0.0
		var academics: Array = []
		var life_scores: Array = []
		var habits_n: Array = []
		var two_a := 0
		var top_family := 0
		for i in range(runs):
			var r: Dictionary = par.play_life(5000 + (offset + i) * 91, pol)
			retained_total += float(r.retainedTotal)
			if bool(r.get("twoCoreA", false)):
				two_a += 1
			var uni_name := str(r.get("ending", {}).get("uniName", "")) if r.get("ending") is Dictionary else ""
			if uni_name in ["顶尖名校", "顶尖名校·清北线", "巅峰名校·全国榜"]:
				top_family += 1 # V15 D1-B 顶尖合并=u_top+u_qh+u_peak
			if r.ending != null and not r.ending.is_empty():
				var e: Dictionary = r.ending
				endings[e.name] = int(endings.get(e.name, 0)) + 1
				uni[e.uniName] = int(uni.get(e.uniName, 0)) + 1
				academics.append(float(e.academic))
				life_scores.append(float(e.lifeScore))
				habits_n.append(float(e.habitN))
			else:
				endings["(未到结局)"] = int(endings.get("(未到结局)", 0)) + 1
		var avg := func(a: Array) -> String:
			if a.is_empty():
				return "-"
			var s := 0.0
			for x in a:
				s += x
			return "%.1f" % (s / a.size())
		print("======== policy=%s | runs=%d ========" % [pol, runs])
		print("结局分布: %s" % str(endings))
		print("大学档: %s" % str(uni))
		print("人均留级: %.2f | 学力 avg=%s | lifeScore avg=%s | 习惯 avg=%s" % [retained_total / max(1.0, runs), avg.call(academics), avg.call(life_scores), avg.call(habits_n)])
		print("双A局: %d/%d (%.2f%%) | 顶尖合并: %d/%d (%.2f%%)" % [two_a, runs, 100.0 * float(two_a) / max(1.0, float(runs)), top_family, runs, 100.0 * float(top_family) / max(1.0, float(runs))]) # V15 D1 验收指标（§3.6 2000×2 合并复测口径）
	quit(0)
