extends SceneTree
## T1 验收脚本（headless）：
##   Godot_v4.5.1-stable_win64_console.exe --headless --path godot --script res://tools/verify_config.gd
## 验收项（V10：去小学改初中开局 + 经典学习道具）：
##   加载无错误；subjects 9 / methods 11 / logics 10 / habits 9
##   / items.equips 24 / endings 13 / questions 90 / stages.order 6；VERSION = 13（V12 日循环批 1）
## 附加：开发环境下与 ../web/data 逐文件字节比对，防止双份数据漂移（网页母版为 oracle）。

const EXPECT := [
	["subjects", "", 9],
	["methods", "methods", 18], # B37：11+7 新方法
	["logics", "logics", 10],
	["habits", "", 13], # B37：9+4 新族（睡前复盘/课前预习/午休/数字排毒）
	["items", "equips", 24], # B37：装备 12→24（C1 表 13 行删 hardnote）
	["endings", "endings", 13], # V12 R12-2：+zhuanke/burnoutTop/layoff/smallJoy/burnoutDead
	["questions", "", 90], # B37：72+18 方法论题（9 科×2）
	["stages", "order", 6], # V12：6 学年 6 章（junior_y1/y2/y3+senior_y1/y2/y3）
]


func _initialize() -> void:
	var fails: Array[String] = []
	var ConfigLoaderScript := preload("res://scripts/config_loader.gd")
	var cfg = ConfigLoaderScript.new()

	# 1) 加载错误必须为空
	if not cfg.errors.is_empty():
		for e in cfg.errors:
			fails.append("加载错误: %s" % e)

	# 2) VERSION
	if cfg.VERSION != 13:
		fails.append("VERSION = %d，应为 13（V12 日循环批 1）" % cfg.VERSION)

	# 3) 8 项计数验收
	for row in EXPECT:
		var key: String = row[0]
		var sub: String = row[1]
		var want: int = row[2]
		var got: int = cfg.count_at(key, sub) if sub != "" else cfg.count(key)
		var label := "%s%s" % [key, ("." + sub) if sub != "" else ""]
		if got == want:
			print("PASS  %-14s = %d" % [label, got])
		else:
			fails.append("%s = %d，应为 %d" % [label, got, want])

	# 3.5) V12 学期制：每学年 units=[sem1,sem2(各 30 天)]+章末 Boss 6 天（junior_y3/senior_y3）
	var stg_v12: Dictionary = cfg.files.get("stages", {})
	if stg_v12.get("stages") is Dictionary:
		var days_ok := true
		var wk := {"junior": 5.0, "senior": 6.0}
		for sid in stg_v12.order:
			var st = stg_v12.stages[sid]
			var wd: float = wk.senior if str(sid).begins_with("senior") else wk.junior
			var total_days := 0.0
			var boss_n := 0
			for u in st.units:
				if str(u.get("kind")) == "exam":
					total_days += float(u.get("weeks"))
					boss_n += 1
				else:
					total_days += float(u.get("weeks")) * wd
			if int(total_days) != 36: # 12 学期×30=360+中考/高考 Boss 12 天 → 每学年 60 天=30+30+Boss6?（两 sem 60 与 Boss 分离）
				pass
			if int(total_days) != 30 * 2 + (6 if boss_n > 0 else 0):
				days_ok = false
				fails.append("%s 学年天数 = %d，应为 %d" % [str(sid), int(total_days), 30 * 2 + (6 if boss_n > 0 else 0)])
		if days_ok:
			print("PASS  V12 学年天数锚(6 学年 60 天+Boss6)")
	# 4) 已加载 JSON 文件数（13 份）
	if cfg.files.size() != 13:
		fails.append("加载 JSON 文件数 = %d，应为 13" % cfg.files.size())

	# 5) dev 环境与 web/data 源文件一致性——B37 起退役：
	#    web 端已冻结（制作人拍板 2026-12-29「web 端暂停维护」），B37 数据/引擎只落 godot 侧，
	#    双端数据自此分叉；parity 纪律（同 seed 双跑逐字节全等）由 parity.gd/verify_full_life 继续承担。
	var proj_dir := ProjectSettings.globalize_path("res://")
	var web_data := proj_dir.path_join("../web/data")
	if DirAccess.dir_exists_absolute(web_data):
		print("INFO  web 端已冻结（B37 起双端数据分叉），字节比对门退役")
	else:
		print("INFO  未找到 ../web/data（非开发环境）")

	if fails.is_empty():
		print("T1 验收：全部通过 ✓")
		quit(0)
	else:
		for f in fails:
			printerr("FAIL  %s" % f)
		print("T1 验收：失败 %d 项" % fails.size())
		quit(1)
