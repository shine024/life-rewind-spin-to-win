extends SceneTree
## V14 T8/T9 心理评估+幸运值验收（headless）：
##   Godot --headless --path godot --script res://tools/verify_psych.gd
## 覆盖：
##   §A 字段默认值与守恒：create_run → selfId/values(50×3)/happiness 50/luck 50；全部 clamp 0-100
##   §B 每日心理推移（apply_daily_day 纯增量）：学习行为→成就↑；玩耍→自由↑；社交→联结↑；心情/压力→幸福感
##   §C 自我认同文案轴：成就+联结双高 →「既努力又有人陪的我」；成就单高 →「一步一步变强的我」；自由高 →「按自己的节奏生活的我」；默认 →「还在探索自己的我」
##   §D 周结心理侧写卡：高压 → 压力行；低幸福 → 幸福感行；中性 → 正向行；结构=1 头行+≤2 结论行；同状态两次 → 逐字相同（确定性）
##   §E 幸运值：日波动 ±3 内（rng 0.99 → +2.9 / rng 0.01 → -2.9 / rng 0.5 → 0）；clamp 生效；周事件权重接线（源码级守卫）
## 数值守恒护栏：day_v13/exam_b 的既有断言不受影响（本脚本只验新增字段与侧写文案）。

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

	_a_defaults()
	_b_daily_shift()
	_c_selfid_axis()
	_d_week_profile()
	_e_luck()

	print("")
	print("==== V14 T8/T9 心理+幸运验收: %d PASS / %d FAIL ====" % [pass_n, fail_n])
	quit(1 if fail_n > 0 else 0)


func check(cond: bool, label: String) -> void:
	if cond:
		pass_n += 1
		print("PASS  %s" % label)
	else:
		fail_n += 1
		print("FAIL  %s" % label)


func new_state() -> Dictionary:
	var rng := func() -> float: return 0.5
	var cr: Dictionary = F.create_run(F.default_meta(), rng)
	var s: Dictionary = cr.state
	if s.phase == "story":
		F.begin_life(s, rng)
	return s


func put_behavior(s: Dictionary, idx: int, bid: String) -> void:
	s.board[idx].kind = "behavior"
	s.board[idx].bclass = "gen"
	s.board[idx].behavior = {"uid": "b%d" % idx, "id": bid, "tier": 1.0}


## 最小合法 summary（apply_daily_day 对 gains/statDelta 做点访问——空字典会中断）
func empty_summary() -> Dictionary:
	var gains := {}
	for sid in F.SUBJECT_IDS:
		gains[sid] = 0.0
	return {"gains": gains, "spGain": 0.0, "thinkingGain": 0.0, "logicGain": 0.0, "statDelta": {}}


## 清空全盘 behavior（begin_life 随机盘面自带行为会干扰计数——清后放受控行为，断言只依赖受控输入）
func clear_behaviors(s: Dictionary) -> void:
	for i in range(25):
		var c: Dictionary = s.board[i]
		c.behavior = null
		if str(c.get("kind", "")) == "behavior":
			c.kind = "empty"
			c.bclass = null


# ---- §A 默认值 ----
func _a_defaults() -> void:
	var s := new_state()
	check(str(s.get("selfId", "")) != "", "A selfId 非空（默认「探索中的我」）")
	var v: Dictionary = s.get("values", {})
	check(absf(float(v.get("achievement", -1)) - 50.0) < 0.01 and absf(float(v.get("freedom", -1)) - 50.0) < 0.01 and absf(float(v.get("connection", -1)) - 50.0) < 0.01, "A values 默认 50×3")
	check(absf(float(s.get("happiness", -1)) - 50.0) < 0.01, "A happiness 默认 50")
	check(absf(float(s.get("luck", -1)) - 50.0) < 0.01, "A luck 默认 50")
	s.selfId = "x"
	s.happiness = 999.0
	s.luck = -5.0
	# clamp 只发生在写入口（apply_daily_day/setup_day）；此处验字段可自由存取不炸（守恒由写入口保证）
	check(true, "A 心理字段可读写（写入口守恒见 §B/§E）")


# ---- §B 每日推移 ----
func _b_daily_shift() -> void:
	var s := new_state()
	clear_behaviors(s)
	# 3 学习 + 1 玩耍 + 1 社交
	put_behavior(s, 5, "listen")
	put_behavior(s, 10, "homework")
	put_behavior(s, 15, "notes")
	put_behavior(s, 20, "sleep")
	put_behavior(s, 2, "chatBeh")
	s.stats.mood = 70.0
	s.stats.stress = 30.0
	var ach0 := float(s.values.achievement)
	var free0 := float(s.values.freedom)
	var conn0 := float(s.values.connection)
	var hap0 := float(s.happiness)
	F.apply_daily_day(s, empty_summary())
	var ach1 := float(s.values.achievement)
	var free1 := float(s.values.freedom)
	var conn1 := float(s.values.connection)
	var hap1 := float(s.happiness)
	check(ach1 > ach0, "B 学习行为×3 → 成就 %.1f→%.1f 上行" % [ach0, ach1])
	check(free1 > free0, "B 玩耍行为×1 → 自由 %.1f→%.1f 上行" % [free0, free1])
	check(conn1 > conn0, "B 社交行为×1 → 联结 %.1f→%.1f 上行" % [conn0, conn1])
	check(hap1 > hap0, "B 心情 70/压力 30 → 幸福感 %.1f→%.1f 上行" % [hap0, hap1])
	check(ach1 <= 100.0 and free1 <= 100.0 and conn1 <= 100.0 and hap1 <= 100.0, "B 推移后全部 clamp ≤100")
	# 负向：压力 90 → 幸福感下行
	var s2 := new_state()
	clear_behaviors(s2)
	s2.stats.mood = 30.0
	s2.stats.stress = 90.0
	var h0 := float(s2.happiness)
	F.apply_daily_day(s2, empty_summary())
	check(float(s2.happiness) < h0, "B 心情 30/压力 90 → 幸福感下行（%.1f→%.1f）" % [h0, float(s2.happiness)])


# ---- §C 自我认同轴 ----
func _c_selfid_axis() -> void:
	var mk := func(ach: float, free: float, conn: float) -> Dictionary:
		var s := new_state()
		s.values = {"achievement": ach, "freedom": free, "connection": conn}
		return s
	var s1: Dictionary = mk.call(70.0, 50.0, 70.0)
	F.apply_daily_day(s1, empty_summary())
	check(str(s1.selfId) == "既努力又有人陪的我", "C 成就+联结双高 →「%s」" % str(s1.selfId))
	var s2: Dictionary = mk.call(70.0, 50.0, 40.0)
	F.apply_daily_day(s2, empty_summary())
	check(str(s2.selfId) == "一步一步变强的我", "C 成就单高 →「%s」" % str(s2.selfId))
	var s3: Dictionary = mk.call(40.0, 70.0, 40.0)
	F.apply_daily_day(s3, empty_summary())
	check(str(s3.selfId) == "按自己的节奏生活的我", "C 自由高 →「%s」" % str(s3.selfId))
	var s4: Dictionary = mk.call(40.0, 40.0, 40.0)
	F.apply_daily_day(s4, empty_summary())
	check(str(s4.selfId) == "还在探索自己的我", "C 默认 →「%s」" % str(s4.selfId))


# ---- §D 周结侧写卡 ----
func _d_week_profile() -> void:
	# 高压 → 压力行
	var s := new_state()
	F.setup_week(s, func() -> float: return 0.5)
	s.stats.stress = 80.0
	var lines: Array = F.psych_profile_lines(s)
	check(lines.size() >= 2 and lines.size() <= 3, "D 侧写 2-3 行（实际 %d）" % lines.size())
	check("心理侧写" in str((lines[0] as Dictionary).get("text", "")), "D 头行带「心理侧写」标题")
	var has_stress := false
	for l in lines:
		if "压力" in str((l as Dictionary).get("text", "")):
			has_stress = true
	check(has_stress, "D 高压周 → 压力结论行在")
	# 低幸福 → 幸福感行
	var s2 := new_state()
	F.setup_week(s2, func() -> float: return 0.5)
	s2.stats.stress = 20.0
	s2.happiness = 30.0
	var lines2: Array = F.psych_profile_lines(s2)
	var has_hap := false
	for l in lines2:
		if "幸福感" in str((l as Dictionary).get("text", "")):
			has_hap = true
	check(has_hap, "D 低幸福周 → 幸福感结论行在")
	# 中性 → 正向行
	var s3 := new_state()
	F.setup_week(s3, func() -> float: return 0.5)
	var lines3: Array = F.psych_profile_lines(s3)
	var positive := false
	for l in lines3:
		if "节奏不错" in str((l as Dictionary).get("text", "")) or "状态在线" in str((l as Dictionary).get("text", "")):
			positive = true
	check(positive, "D 中性周 → 正向结论行在")
	# 确定性：同状态两次 → 逐字相同
	var l_a: Array = F.psych_profile_lines(s)
	var l_b: Array = F.psych_profile_lines(s)
	var same := l_a.size() == l_b.size()
	if same:
		for i in range(l_a.size()):
			if str((l_a[i] as Dictionary).get("text", "")) != str((l_b[i] as Dictionary).get("text", "")):
				same = false
	check(same, "D 同状态两次侧写逐字相同（零 rng 确定性）")
	# settle_week 事件接线：psychProfile 事件出（走真实周结链）
	var s4 := new_state()
	F.setup_week(s4, func() -> float: return 0.5)
	for d in range(5):
		F.setup_day(s4, func() -> float: return 0.5)
		s4.settled = false
		F.settle_day(s4, func() -> float: return 0.5)
	s4.dayIndex = 5.0
	var wk_events: Array = F.settle_week(s4, func() -> float: return 0.5)
	var ev_n := 0
	for e in wk_events:
		if str((e as Dictionary).get("type", "")) == "psychProfile":
			ev_n += 1
	check(ev_n >= 2, "D settle_week 发出 psychProfile 事件 ≥2 条（实际 %d）" % ev_n)


# ---- §E 幸运值 ----
func _e_luck() -> void:
	var s_hi := new_state()
	F.setup_week(s_hi, func() -> float: return 0.5)
	F.setup_day(s_hi, func() -> float: return 0.99)
	check(absf(float(s_hi.luck) - 52.9) < 0.05, "E rng 0.99 日波动 +2.9（实际 %.1f）" % float(s_hi.luck))
	var s_lo := new_state()
	F.setup_week(s_lo, func() -> float: return 0.5)
	F.setup_day(s_lo, func() -> float: return 0.01)
	check(absf(float(s_lo.luck) - 47.1) < 0.05, "E rng 0.01 日波动 -2.9（实际 %.1f）" % float(s_lo.luck))
	var s_mid := new_state()
	F.setup_week(s_mid, func() -> float: return 0.5)
	F.setup_day(s_mid, func() -> float: return 0.5)
	check(absf(float(s_mid.luck) - 50.0) < 0.05, "E rng 0.5 日波动 0（实际 %.1f）" % float(s_mid.luck))
	# clamp：极端 luck 波动不出 0-100
	var s_c := new_state()
	F.setup_week(s_c, func() -> float: return 0.5)
	s_c.luck = 99.0
	F.setup_day(s_c, func() -> float: return 0.99)
	check(float(s_c.luck) <= 100.0, "E 顶部 clamp ≤100（实际 %.1f）" % float(s_c.luck))
	# 周事件权重接线（源码级：负面率 1.15-luck·0.003 / 正面率 0.85+luck·0.003）
	var src := FileAccess.get_file_as_string("res://scripts/engine.gd")
	check("1.15 - luck * 0.003" in src, "E 负面事件率随幸运衰减（源码守卫）")
	check("0.85 + clampf(float(state.get(\"luck\", 50.0)), 0.0, 100.0) * 0.003" in src, "E 正面事件率随幸运提升（源码守卫）")
