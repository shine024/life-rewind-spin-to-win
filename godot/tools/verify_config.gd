extends SceneTree
## T1 验收脚本（headless）：
##   Godot_v4.5.1-stable_win64_console.exe --headless --path godot --script res://tools/verify_config.gd
## 验收项（V10：去小学改初中开局 + 经典学习道具）：
##   加载无错误；subjects 9 / methods 11 / logics 10 / habits 9
##   / items.equips 12 / endings 13 / questions 72 / stages.order 5；VERSION = 9
## 附加：开发环境下与 ../web/data 逐文件字节比对，防止双份数据漂移（网页母版为 oracle）。

const EXPECT := [
	["subjects", "", 9],
	["methods", "methods", 11],
	["logics", "logics", 10],
	["habits", "", 9],
	["items", "equips", 12], # V12 R12-6：22→12 全量瘦身
	["endings", "endings", 13], # V12 R12-2：+zhuanke/burnoutTop/layoff/smallJoy/burnoutDead
	["questions", "", 72],
	["stages", "order", 5],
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
	if cfg.VERSION != 11:
		fails.append("VERSION = %d，应为 11" % cfg.VERSION)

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

	# 4) 已加载 JSON 文件数（13 份）
	if cfg.files.size() != 13:
		fails.append("加载 JSON 文件数 = %d，应为 13" % cfg.files.size())

	# 5) dev 环境与 web/data 源文件一致性（导出包内 res:// 不可外读，自动跳过）
	var proj_dir := ProjectSettings.globalize_path("res://")
	var web_data := proj_dir.path_join("../web/data")
	if DirAccess.dir_exists_absolute(web_data):
		var dd := DirAccess.open("res://data")
		dd.list_dir_begin()
		var fname := dd.get_next()
		var checked := 0
		while fname != "":
			if fname.ends_with(".json"):
				var a := FileAccess.get_file_as_string("res://data/" + fname)
				var b := FileAccess.get_file_as_string(web_data.path_join(fname))
				# B36/V11:行尾归一后比对(行尾是编辑器噪音,不是内容漂移;修 d234073 CRLF/LF 双向抖动的门误报)
				var an := a.replace("\r\n", "\n")
				var bn := b.replace("\r\n", "\n")
				if an != bn:
					fails.append("数据漂移: godot/data/%s != web/data/%s（以网页母版为准同步）" % [fname, fname])
				checked += 1
			fname = dd.get_next()
		dd.list_dir_end()
		print("INFO  web/data 字节比对 %d 份通过" % checked)
	else:
		print("INFO  未找到 ../web/data（非开发环境），跳过源数据比对")

	if fails.is_empty():
		print("T1 验收：全部通过 ✓")
		quit(0)
	else:
		for f in fails:
			printerr("FAIL  %s" % f)
		print("T1 验收：失败 %d 项" % fails.size())
		quit(1)
