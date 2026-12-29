extends SceneTree
## V10 旧档拒载验收（V14 v2 版本单一来源=F.VERSION）：user:// 里残留 version=9 的旧档 →
##   load_run 必须拒载（返回 null）→ 标题页落入「无档态」→「开始新一世」路径可用（start_new_life 正常开新世）。
## 用法：Godot_v4.5.1-stable_win64_console.exe --headless --path godot --script res://tools/verify_legacy_save.gd

var fails: Array = []


func _initialize() -> void:
	var game_script := load("res://scripts/game.gd")
	var game := Node.new()
	game.set_script(game_script)
	game.name = "Game"
	root.add_child(game)
	await process_frame
	var G = root.get_node("Game")

	# ---- 1) 造一份 V9 旧档（结构合法：25 格 board + phase，仅版本号是旧的） ----
	var fake_board: Array = []
	for i in range(25):
		fake_board.append({"idx": i, "r": i / 5, "c": i % 5, "zone": "habit", "kind": "habit", "method": null})
	var old_run: Dictionary = {
		"version": 9, "board": fake_board, "phase": "daily", "settled": false,
		"round": 3.0, "spin": 0.0, "sp": 40.0, "stageId": "junior_y1",
	}
	var ok_w: bool = G.SV._write_json("user://fmr_run_v9.json", old_run)
	if not ok_w:
		fails.append("写旧档失败")
	if G.SV.load_run() != null:
		fails.append("V9 旧档未被拒载（load_run 应返回 null）")
	else:
		print("PASS  V9 旧档拒载（load_run → null）")

	# ---- 2) 同结构新版本档（V10）应正常读回 ----
	old_run["version"] = int(G.F.VERSION)
	G.SV._write_json("user://fmr_run_v9.json", old_run)
	var loaded = G.SV.load_run()
	if loaded == null:
		fails.append("V%d 新档被误拒（load_run 应读回）" % int(G.F.VERSION))
	elif int(loaded.get("round", -1.0)) != 3:
		fails.append("V%d 新档读回字段不符 round=%s" % [int(G.F.VERSION), str(loaded.get("round"))])
	else:
		print("PASS  V%d 新档正常读回（round=3）" % int(G.F.VERSION))

	# ---- 3) 拒载后「开始新一世」路径：start_new_life 正常开局 ----
	var fresh: Dictionary = G.F.default_meta()
	fresh.storySeen = true
	G.SV.save_meta(fresh)
	G.start_new_life(4242)
	await process_frame
	var s: Dictionary = G.state
	if s.is_empty() or str(s.get("phase")) == "":
		fails.append("旧档拒载后 start_new_life 未开出新世")
	else:
		print("PASS  旧档拒载 → 开始新一世：phase=%s stage=%s round=%s" % [str(s.get("phase")), str(s.get("stageId")), str(int(float(s.get("round", 0.0))))])

	# 清场：删掉测试档，避免污染真机 user://（run 已是测试写入的 V10 结构）
	DirAccess.remove_absolute("user://fmr_run_v9.json")

	if fails.is_empty():
		print("V10 旧档拒载验收：全部通过 ✓")
		quit(0)
	else:
		for f in fails:
			printerr("FAIL  %s" % f)
		print("V10 旧档拒载验收：失败 %d 项" % fails.size())
		quit(1)
