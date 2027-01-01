extends SceneTree
## V14 v2（V10 全随机盘面）结局可达性矩阵验收：13 结局逐个构造最小 state，断言 compute_ending 返回对应 id
## 用法：Godot_v4.5.1-stable_win64_console.exe --headless --path godot --script res://tools/probe_matrix_v10.gd
## 移植自 web/tools/probe_matrix.js（V9 冻结 oracle 的构造思路）——「矩阵结构 + 判定链全路径覆盖」：
## 构造不经过盘面模拟，只钉判定链输入（tier/burnout/habits/retained/makeupBail/exp…），
## 故与盘面语义（V9 三区制 vs V10 全随机）解耦，可直接复用于 V10 基线复查。

var pass_n := 0
var fail_n := 0
var F


func _initialize() -> void:
	var ConfigLoaderScript := preload("res://scripts/config_loader.gd")
	var cfg = ConfigLoaderScript.new()
	if not cfg.errors.is_empty():
		for e in cfg.errors:
			printerr("FAIL  %s" % e)
		quit(1)
		return
	var EngineScript := preload("res://scripts/engine.gd")
	F = EngineScript.new(cfg.files)

	# 13 结局逐一构造（与 web/tools/probe_matrix.js 同表）
	expect("burnoutTop", {"over": {"burnout": 4.0, "negativeHabits": ["chatter", "doubt"], "stats": {"stamina": 30.0, "brain": 80.0, "mood": 40.0, "stress": 80.0, "efficiency": 60.0}}, "result": {"tier": {"id": "u_top", "rank": 4.0, "name": "顶尖名校"}}}, "顶尖+透支（功成身病）")
	expect("layoff", {"over": {"burnout": 4.0, "negativeHabits": ["chatter", "doubt"], "stats": {"stamina": 30.0, "brain": 80.0, "mood": 40.0, "stress": 80.0, "efficiency": 60.0}}, "result": {"tier": {"id": "u_985", "rank": 3.0, "name": "985/211"}}}, "985+透支（裁员信）")
	expect("layoff", {"over": {"burnout": 4.0, "negativeHabits": ["chatter", "doubt"], "stats": {"stamina": 30.0, "brain": 80.0, "mood": 40.0, "stress": 80.0, "efficiency": 60.0}}, "result": {"tier": {"id": "u_zhongdian", "rank": 2.0, "name": "重点本科"}}}, "重点+透支（B34 新路径）")
	expect("smallJoy", {"over": {"stats": {"stamina": 80.0, "brain": 70.0, "mood": 70.0, "stress": 30.0, "efficiency": 60.0}, "habits": ["sleep", "notes", "morning", "listen"]}}, "普通+健康+4 习惯")
	expect("relapse", {"over": {"retainedThisLife": 2.0}}, "留级 ≥2（肄业档）")
	expect("burnoutDead", {"over": {"burnout": 4.0, "negativeHabits": ["chatter", "doubt"], "stats": {"stamina": 30.0, "brain": 70.0, "mood": 45.0, "stress": 70.0, "efficiency": 50.0}}}, "透支+普本（普通社畜版）——B15 平衡微调新增")
	expect("zhuanke", {"over": {"makeupBail": true, "result": {"tier": {"id": "u_fail", "rank": 0.0, "name": "未过"}}}}, "高考补考不过保底专科")
	expect("judge", {"over": {"meta": {"highUniRuns": 2.0}}, "result": {"tier": {"id": "u_top", "rank": 4.0, "name": "顶尖名校"}}}, "多世顶尖（判官好评）")
	# 登记项修复组3（probe 校准，拍板=修即校准不退役）：perfect 用例按 V14 末真实平衡重校——
	# 校准基准 commit=8c46484（V14 末 9f92824 + 组1/组2 修复，引擎平衡层与 9f92824 同值）。
	# 口径：PERFECT_ACAD_GATE 批 3 提取后终值 75（B37 45→批 3 75，见 engine.gd 常量注释）；基底 exp 700=A 档
	# （idx_sum 45×1.6=72）+ default_meta thinking/logic=0 → academic=72<75 门，perfect 落空→ordinary
	#（V14 独立复核报告 §二登记的前置遗留红）。校准=9 科升 S 档 730（levelExp 顶档，idx_sum 54×1.6=86≥75），
	# 其余门原样：6 习惯≥5 / stress 30<70 / mood 70≥50 / u_top；judge 门 90、lifeScore 86<90 不截胡（顶尖局单世豁免不变）。
	expect("perfect", {"over": {"habits": ["sleep", "notes", "morning", "listen", "homework", "handup"], "exp": {"chinese": 730.0, "math": 730.0, "english": 730.0, "physics": 730.0, "chemistry": 730.0, "biology": 730.0, "politics": 730.0, "history": 730.0, "geography": 730.0}, "result": {"tier": {"id": "u_top", "rank": 4.0, "name": "顶尖名校"}}}}, "顶尖+高学力（S 档）+6 习惯+稳定")
	expect("intl", {"over": {"exp": {"english": 730.0}}, "result": {"tier": {"id": "u_intl", "rank": 4.0, "name": "国际名校"}}}, "国际+英语 S+爱好")
	expect("specialty", {"over": {"result": {"tier": {"id": "u_teyi", "rank": 2.0, "name": "艺术/体育院校"}}, "stats": {"stamina": 80.0, "brain": 70.0, "mood": 70.0, "stress": 30.0, "efficiency": 60.0}}}, "艺体校+体力 70")
	expect("comeback", {"over": {"result": {"tier": {"id": "u_985", "rank": 3.0, "name": "985/211"}}, "meta": {"schoolJump": true}, "habits": ["sleep", "notes", "morning", "listen"]}}, "985+逆袭+4 习惯")
	expect("balanced", {"over": {"result": {"tier": {"id": "u_zhongdian", "rank": 2.0, "name": "重点本科"}}, "hobbies": ["reading", "sports"], "habits": ["sleep", "notes", "morning", "listen"]}}, "重点+平衡性格（reading+sports 组合推导）")
	expect("ordinary", {"over": {}}, "普通本科基线")

	print("")
	print("==== V10 结局可达性矩阵（13 结局 / %d 用例）: %d PASS / %d FAIL ====" % [pass_n + fail_n, pass_n, fail_n])
	quit(1 if fail_n > 0 else 0)


func ending_of(over: Dictionary) -> Dictionary:
	var meta: Dictionary = F.default_meta()
	var rng := func() -> float: return 0.5
	var state: Dictionary = F.create_run(meta, rng).state   # create_run 返回 {state, meta} 包装（同 web 解构）
	state.stageId = "senior_y3"
	state.stageAfter = "ending"
	# 基底：健康、无负面、普通本科
	state.stats = {"stamina": 80.0, "brain": 70.0, "mood": 70.0, "stress": 30.0, "efficiency": 60.0}
	state.hobbies = ["run"]
	state.counters.classBond = 0.0
	state.burnout = 0.0
	state.negativeHabits = []
	state.retainedThisLife = 0.0
	state.track = ["physics", "chemistry", "biology"]
	for sid in F.SUBJECT_IDS:
		state.exp[sid] = 700.0   # A 档（academic 72+）
	state.makeupBail = false
	var base_over: Dictionary = over.get("over", {}) if over.get("over", {}) is Dictionary else {}
	for k in base_over.keys():
		state[k] = base_over[k]
	var result_over: Dictionary = over.get("result", {}) if over.get("result", {}) is Dictionary else {}
	var merged_result: Dictionary = {"tier": {"id": "u_putong", "rank": 1.0, "name": "普通本科"}, "examSubjects": ["chinese", "math", "english"], "scores": {}, "full": 3000.0, "knowledge": {}, "habits": state.habits, "negativeHabits": [], "stats": state.stats, "hobbies": state.hobbies}
	for k in result_over.keys():
		merged_result[k] = result_over[k]
	if base_over.has("result") and (base_over.result is Dictionary):
		for k in (base_over.result as Dictionary).keys():
			merged_result[k] = base_over.result[k]
	state.result = merged_result
	if base_over.has("exp") and (base_over.exp is Dictionary):
		for k in (base_over.exp as Dictionary).keys():
			state.exp[k] = base_over.exp[k]   # 覆盖科目
	for sid in F.SUBJECT_IDS:
		if not state.exp.has(sid):
			state.exp[sid] = 700.0   # assign 丢掉的基底科目补回
	var meta_over: Dictionary = over.get("meta", {}) if over.get("meta", {}) is Dictionary else {}
	if base_over.has("meta") and (base_over.meta is Dictionary):
		for k in (base_over.meta as Dictionary).keys():
			meta_over[k] = base_over.meta[k]
	for k in meta_over.keys():
		meta[k] = meta_over[k]
	return F.compute_ending(state, meta)


func expect(id: String, over: Dictionary, note: String = "") -> void:
	var e: Dictionary = ending_of(over)
	var got := str(e.get("id", ""))
	if got == id:
		pass_n += 1
		print("PASS  %s 可达 ✓ %s（lifeScore=%s）" % [id, note, str(e.get("lifeScore", "-"))])
	else:
		fail_n += 1
		print("FAIL  %s 期望但得 %s（lifeScore=%s）%s" % [id, got, str(e.get("lifeScore", "-")), note])
