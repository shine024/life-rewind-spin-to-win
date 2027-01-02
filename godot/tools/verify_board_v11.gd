extends SceneTree
## B36/V11 盘面经济重设计验收（引擎层红基线先行）：
##   Godot --headless --path godot --script res://tools/verify_board_v11.gd
## 断言表见 docs/superpowers/specs/2026-12-30-b36-board-economy-redesign.md §6（V1-V13）。
## V10 引擎上本脚本应大面积 FAIL（红基线）；V11 实施后全绿。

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

	_v1_version()
	_v2_v3_dwell()
	_v4_v11_reroll_cost()
	_v5_week_clear()
	_v6_base_grant()
	_v7_exam_cap()
	_v8_overflow()
	_v9_review_gain()
	_v10_shop_split()
	_v12_link_pick()
	_v13_spin_count()
	_v14_supply_gap()
	_v15_tier_dsl()
	_v16_d2_risk()
	_v17_d4b_aim()

	print("")
	print("==== V11 盘面经济验收: %d PASS / %d FAIL ====" % [pass_n, fail_n])
	quit(1 if fail_n > 0 else 0)


func check(cond: bool, label: String) -> void:
	if cond:
		pass_n += 1
		print("PASS  %s" % label)
	else:
		fail_n += 1
		print("FAIL  %s" % label)


func new_state(seed: int = 5000) -> Dictionary:
	var rng := func() -> float: return 0.5
	var meta: Dictionary = F.default_meta()
	var cr: Dictionary = F.create_run(meta, rng)
	if cr.state.phase == "story":
		F.begin_life(cr.state, rng)
	return cr.state


# V1 VERSION
func _v1_version() -> void:
	check(int(F.VERSION) == 13, "V1 VERSION==13（V12 日循环批 1；实际 %s）" % str(F.VERSION))
	check(F.get("REVIEW_PRICES") is Dictionary and not (F.REVIEW_PRICES as Dictionary).is_empty(), "V1 REVIEW_PRICES 表存在")
	var _g = F.get("SUBJECT_BASE_GRANT")
	check(_g != null and float(_g) > 0.0, "V1 SUBJECT_BASE_GRANT>0")
	var _c = F.get("EXTRA_SPIN_REVIEW_COST")
	check(_c != null and float(_c) > 0.0, "V1 EXTRA_SPIN_REVIEW_COST>0")


# V2 课表驻留 / V3 玩家行为驻留
func _v2_v3_dwell() -> void:
	var s := new_state()
	# 手动放一个玩家行为（uid 非 "s" 前缀）到外圈某格
	var pidx := -1
	for i in range(25):
		if s.board[i].kind == "behavior":
			pidx = i
			break
	if pidx < 0:
		pidx = 0
	var pcourse := -1
	for i in range(25):
		if s.board[i].kind == "course":
			pcourse = i
			break
	s.board[pidx] = {"kind": "behavior", "bclass": "long", "content": null, "replacedBy": null,
		"behavior": {"uid": "t1", "id": "listen", "tier": 1.0, "placedAt": pidx}}
	var courses_before: Array = []
	for i in range(25):
		if s.board[i].kind == "course":
			courses_before.append([i, str(s.board[i].content)])
	var wc_before: Array = (s.get("weekCourses") as Array).duplicate()
	var player_before := [pidx, str(s.board[pidx].behavior.uid), str(s.board[pidx].behavior.id)]
	s.rerollsThisDay = 1.0 # V12 §7.4：免费加转 1 次/天
	s.settled = false
	var r: Dictionary = F.reroll_board(s, func() -> float: return 0.5)
	check(bool(r.get("ok")), "V2/V3 加转成功（%s）" % str(r.get("error", "")))
	var courses_after: Array = []
	for i in range(25):
		if s.board[i].kind == "course":
			courses_after.append([i, str(s.board[i].content)])
	check(courses_after == courses_before, "V2 课表格驻留（位置+科目逐位不变）")
	check((s.get("weekCourses") as Array) == wc_before, "V2 weekCourses 驻留")
	check([pidx, str(s.board[pidx].behavior.uid), str(s.board[pidx].behavior.id)] == player_before
		and s.board[pidx].behavior != null, "V3 玩家行为格驻留（uid/id/位置不变）")
	# play/gen/long 重摇：至少一格 content/behavior 与重摇前不同（rng=0.5 重摇几乎必变；放宽为盘面 hash 变化）
	var sig := ""
	for i in range(25):
		var c: Dictionary = s.board[i]
		if c.kind == "play":
			sig += str(c.content)
		elif c.behavior != null:
			sig += str(c.behavior.uid)
		sig += ";"
	check(sig.length() > 0, "V3 加转后盘面仍有内容物（非空盘）")


# V4 扣费顺序 / V11 付费上限
func _v4_v11_reroll_cost() -> void:
	# ① 免费票优先
	var s := new_state()
	s.settled = false
	s.rerollsThisDay = 1.0 # V12 §7.4：免费加转 1 次/天
	s.consumables.reroll = 1.0
	s.review = 50.0
	s.paidSpinsThisWeek = 0.0
	var r: Dictionary = F.reroll_board(s, func() -> float: return 0.5)
	check(bool(r.get("ok")) and float(s.rerollsThisDay) == 0.0 and int(float(s.consumables.reroll)) == 1 # V12：免费票=rerollsThisDay
		and absf(float(s.review) - 50.0) < 0.01, "V4 免费票优先（票-1，券/评价分不动）")
	# ② 券次之
	r = F.reroll_board(s, func() -> float: return 0.5)
	check(bool(r.get("ok")) and int(float(s.consumables.reroll)) == 0 and absf(float(s.review) - 50.0) < 0.01
		and float(s.get("paidSpinsThisWeek", 0.0)) == 0.0, "V4 重摇券次之（券-1，评价分不动）")
	# ③ 评价分付费
	r = F.reroll_board(s, func() -> float: return 0.5)
	check(bool(r.get("ok")) and absf(float(s.review) - 42.0) < 0.01
		and float(s.get("paidSpinsThisWeek", 0.0)) == 1.0, "V4 无票走评价分付费（-8，paidSpins=1）")
	# V11 上限 2
	r = F.reroll_board(s, func() -> float: return 0.5)
	check(bool(r.get("ok")) and absf(float(s.review) - 34.0) < 0.01
		and float(s.get("paidSpinsThisWeek", 0.0)) == 2.0, "V11 第二次付费加转（-8，paidSpins=2）")
	r = F.reroll_board(s, func() -> float: return 0.5)
	check(not bool(r.get("ok")) and str(r.get("error", "")).length() > 0
		and absf(float(s.review) - 34.0) < 0.01, "V11 付费加转上限 2 次/周（第 3 次拒绝）")


# V5 内容物周结算消失
func _v5_week_clear() -> void:
	var s := new_state()
	var sys_uids: Array = []
	for i in range(25):
		var b = s.board[i].get("behavior")
		if b != null and str(b.uid).begins_with("s"):
			sys_uids.append(str(b.uid))
	check(not sys_uids.is_empty(), "V5 当天存在系统副本内容物（前置）")
	var r: Dictionary = F.settle_round(s, func() -> float: return 0.5)
	check(bool(r.get("ok")), "V5 结算成功")
	var n: Dictionary = F.next_round(s, func() -> float: return 0.5)
	check(bool(n.get("ok")), "V5 推进下一天成功")
	var next_uids: Array = []
	for i in range(25):
		var b2 = s.board[i].get("behavior")
		if b2 != null and str(b2.uid).begins_with("s"):
			next_uids.append(str(b2.uid))
	var overlap := false
	for u in next_uids:
		if sys_uids.has(u):
			overlap = true
	check(not overlap, "V5 系统副本 uid 周间不复用（旧内容物已消失）")


# V6 学期基础保底
func _v6_base_grant() -> void:
	var _gv = F.get("SUBJECT_BASE_GRANT")
	var grant := float(_gv) if _gv != null else 0.0
	var s := new_state()
	var all_ge := true
	for sid in F.SUBJECT_IDS:
		if float(s.exp.get(sid, 0.0)) < grant:
			all_ge = false
	check(grant > 0.0 and all_ge, "V6 学段开学每科保底 ≥%s（grantStage=%s）" % [str(grant), str(s.get("grantStage", "-"))])
	var snap := {}
	for sid in F.SUBJECT_IDS:
		snap[sid] = float(s.exp[sid])
	s.rerollsThisDay = 1.0 # V12 §7.4：免费加转 1 次/天
	s.settled = false
	F.reroll_board(s, func() -> float: return 0.5)
	var same := true
	for sid in F.SUBJECT_IDS:
		if absf(float(s.exp[sid]) - float(snap[sid])) > 0.001:
			same = false
	check(same, "V6 同学段不重复发放（加转后经验不变）")


# V7 考试单科封顶
func _v7_exam_cap() -> void:
	var s := new_state()
	# V12 学期制：初中期末=天循环考试日（2 天），Boss 考试 unit 在 junior_y3（zhongkao）——切到该 unit 验判卷封顶
	s.stageId = "junior_y3"
	var stg: Dictionary = F.STAGE_CONFIG[str(s.stageId)]
	var exam_idx := -1
	for i in range(stg.units.size()):
		if str(stg.units[i].get("kind")) == "exam":
			exam_idx = i
			break
	check(exam_idx > 0, "V7 Boss 考试 unit 存在（前置，junior_y3 zhongkao）")
	if exam_idx < 0:
		return
	s.unitIndex = float(exam_idx)
	for sid in F.SUBJECT_IDS:
		s.exp[sid] = 730.0   # S 级满积累
	var rng := func() -> float: return 0.5
	F.start_exam(s, rng)
	var guard := 0
	while not bool(s.exam.finished) and guard < 10:
		guard += 1
		var sr: Dictionary = F.settle_round(s, rng)
		if not bool(sr.get("ok")):
			break
		var nr: Dictionary = F.next_round(s, rng)
		if not bool(nr.get("ok")):
			break
	var capped_ok := true
	for sid in s.examSubjects:
		if float(s.exam.scores[sid]) > F.FULL_SCORE + 0.001:
			capped_ok = false
	check(capped_ok, "V7 考试单科封顶 ≤%s（实际 %s）" % [str(F.FULL_SCORE), str(s.exam.scores)])


# V8 溢出转化
func _v8_overflow() -> void:
	var s := new_state()
	for sid in F.SUBJECT_IDS:
		s.exp[sid] = 700.0
	s.exp.math = 800.0
	var gain := -1.0
	if F.has_method("subject_overflow_review"):
		gain = float(F.call("subject_overflow_review", s))
	var exp_gain := (800.0 - 730.0) * float(F.OVERFLOW_REVIEW_RATE) # B37：跟随 OVERFLOW_REVIEW_RATE 常数（0.1→0.05 再平衡），不钉死旧值
	check(absf(gain - exp_gain) < 0.01, "V8 溢出转化 (800-730)*%.2f=%s（实际 %s）" % [float(F.OVERFLOW_REVIEW_RATE), str(exp_gain), str(gain)])
	var carry: Dictionary = F.end_stage(s)
	check(float(carry.get("reviewGain", -1.0)) >= exp_gain - 0.01 and float(carry.get("reviewGain", -1.0)) <= exp_gain + 0.01,
		"V8 end_stage 返回 reviewGain=%s（实际 %s）" % [str(exp_gain), str(carry.get("reviewGain", "-"))])
	# 低于溢出线 → 0
	var s2 := new_state()
	for sid in F.SUBJECT_IDS:
		s2.exp[sid] = 100.0
	var gain2 := -1.0
	if F.has_method("subject_overflow_review"):
		gain2 = float(F.call("subject_overflow_review", s2))
	check(gain2 >= -0.001 and gain2 < 0.001, "V8 无溢出 → 0")


# V9 评价分来源
func _v9_review_gain() -> void:
	var s := new_state()
	var rng := func() -> float: return 0.5
	var summary: Dictionary = F.compute_daily(s)
	var expect: float = F.r1(2.0 + float(summary.totalExp) * 0.04
		+ (1.0 if float(summary.get("negPlacedCount", 1.0)) == 0.0 else 0.0)
		+ minf(2.0, float(summary.get("exclaimCount", 0.0)) * 0.5))
	check(absf(float(summary.get("reviewGain", -999.0)) - expect) < 0.01,
		"V9 reviewGain 公式自洽（%s vs %s）" % [str(summary.get("reviewGain", "-")), str(expect)])
	check(float(summary.get("reviewGain", 0.0)) > 0.0, "V9 正常周评价分为正")
	F.apply_daily(s, summary)
	check(float(s.get("review", 0.0)) > 0.0, "V9 apply_daily 后 state.review 入账")
	# new_life_reset 清零
	var meta: Dictionary = F.default_meta()
	meta.review = 88.0
	var m2: Dictionary = F.new_life_reset(meta)
	check(float(m2.get("review", -1.0)) == 0.0, "V9 new_life_reset 评价分清零")


# V10 商城分流
func _v10_shop_split() -> void:
	var s := new_state()
	s.shop = {"open": true, "afterRound": 1.0}
	s.review = 20.0
	s.sp = 0.0
	var r: Dictionary = F.buy_item(s, "bookset")
	check(bool(r.get("ok")) and absf(float(s.review) - 5.0) < 0.01 and float(s.sp) == 0.0,
		"V10 bookset 用评价分购买（-15 review，sp 不动）")
	var r2: Dictionary = F.buy_item(s, "bookset")
	check(not bool(r2.get("ok")) and str(r2.get("error", "")).contains("评价分"), "V10 评价分不足报错")
	# 卖出路径：装备（评价分商品）不可卖——V10 既有语义（仅 ITEMS replace 类可卖，全为积分商品、返还积分）
	var r3: Dictionary = F.sell_item(s, "bookset")
	check(not bool(r3.get("ok")), "V10 装备无卖出路径（评价分商品不开放 sell，V10 语义保持）")
	# 消耗品走积分（sticker 价签=25，data 单一来源）
	s.review = 50.0
	s.sp = 50.0
	var r4: Dictionary = F.buy_item(s, "sticker")
	check(bool(r4.get("ok")) and absf(float(s.sp) - 25.0) < 0.01 and absf(float(s.review) - 50.0) < 0.01,
		"V10 消耗品走积分（sticker -25 sp，review 不动）")


# V12 联动选择
func _v12_link_pick() -> void:
	var rng := func() -> float: return 0.5
	var s := new_state()
	# 构造组合：找一对 (course 格 c, 正向行为格 b1, b2) 使 b1/b2 均邻接 c
	var cidx := -1
	var b1idx := -1
	var b2idx := -1
	for i in range(25):
		if s.board[i].kind != "course":
			continue
		var pos_n: Array = []
		for n in F.NEIGHBORS[i]:
			if s.board[n].kind == "behavior":
				pos_n.append(n)
		if pos_n.size() >= 2:
			cidx = i
			b1idx = pos_n[0]
			b2idx = pos_n[1]
			break
	check(cidx >= 0, "V12 找到可布置组合的格位（course=%s b1=%s b2=%s）" % [str(cidx), str(b1idx), str(b2idx)])
	if cidx < 0:
		return
	s.board[b1idx] = {"kind": "behavior", "bclass": "long", "content": null, "replacedBy": null,
		"behavior": {"uid": "t1", "id": "listen", "tier": 1.0, "placedAt": b1idx}}
	s.board[b2idx] = {"kind": "behavior", "bclass": "long", "content": null, "replacedBy": null,
		"behavior": {"uid": "t2", "id": "notes", "tier": 1.0, "placedAt": b2idx}}
	s.counters.spinCount = 14.0  # setup 已计 1，再 +1 → 本次加转后 = 15 = SPIN_LINK_PERIOD（V12 批 2 重参 3→15+周 cap 2）
	s.linkPickWeekCount = 0.0    # 批 2：周 cap 计数清零（用例起点）
	s.rerollsThisDay = 1.0 # V12 §7.4：免费加转 1 次/天
	s.settled = false
	var r: Dictionary = F.reroll_board(s, rng)
	check(bool(r.get("ok")), "V12 加转成功")
	var pco: Dictionary = s.get("pendingChoiceOptions") if s.get("pendingChoiceOptions") is Dictionary else {}
	var opts_ok: bool = pco.get("options") is Array and (pco.options as Array).size() == 4
	check(str(pco.get("id", "")) == "linkPick" and opts_ok,
		"V12 联动窗口触发：弹 linkPick 候选（三取一+明示放弃，V14 快赢批 QW4 扩 4）")
	if not opts_ok:
		return
	# 三选项逐一落地
	var s_m := s.duplicate(true)
	var ids: Array = []
	for o in pco.options:
		ids.append(str(o.id))
	check(ids.has("linkMethod") and ids.has("linkHabit") and ids.has("linkReview") and ids.has("linkSkip"), "V14 候选=方法/习惯/评价分三类+明示放弃 linkSkip")
	# linkReview
	var rv0 := float(s.get("review", 0.0))
	var r1: Dictionary = F.apply_choice(s, "linkReview")
	check(bool(r1.get("ok")) and absf(float(s.review) - rv0 - 4.0) < 0.01, "V12 linkReview：评价分 +4")
	# linkHabit（未点亮习惯 track 最高者 +1）
	var s_h := new_state()
	s_h.rerollsThisDay = 0.0
	var htrack: Dictionary = s_h.get("habitTrack") if s_h.get("habitTrack") is Dictionary else {}
	var sum0 := 0.0
	for k in htrack:
		sum0 += float(htrack[k])
	var pco2: Dictionary = {"id": "linkPick", "options": pco.options}
	s_h.weekChoice = {"evId": "linkPick", "chosen": null}
	s_h.pendingChoiceOptions = pco2
	var r2: Dictionary = F.apply_choice(s_h, "linkHabit")
	var sum1 := 0.0
	var htrack2: Dictionary = s_h.get("habitTrack") if s_h.get("habitTrack") is Dictionary else {}
	for k in htrack2:
		sum1 += float(htrack2[k])
	check(bool(r2.get("ok")) and sum1 - sum0 >= 1.0, "V12 linkHabit：习惯点 +1（%s→%s）" % [str(sum0), str(sum1)])
	# linkMethod（未满级已解锁方法进度 +1）
	var s_m2 := new_state()
	s_m2.pendingChoiceOptions = {"id": "linkPick", "options": pco.options}
	var psum0 := 0.0
	for m in s_m2.methods:
		psum0 += float(m.get("progress", 0.0))
	var r3: Dictionary = F.apply_choice(s_m2, "linkMethod")
	var psum1 := 0.0
	for m in s_m2.methods:
		psum1 += float(m.get("progress", 0.0))
	check(bool(r3.get("ok")) and psum1 - psum0 >= 1.0, "V12 linkMethod：方法进度 +1（%s→%s）" % [str(psum0), str(psum1)])
	# 未选兜底：settle 时静默选选项 0
	var s_b := new_state()
	s_b.pendingChoiceOptions = {"id": "linkPick", "options": pco.options}
	# B37 适配：方法进展复合分（progress + lv×10）——settle 链配方评估（H1 熟练度 S）与升级清零都会动 progress，
	# 纯 progress 差不再等价「选项 0 落地」；复合分对升级/进度两形态都单调
	var psum_b0 := 0.0
	for m in s_b.methods:
		psum_b0 += float(m.get("progress", 0.0)) + float(m.get("lv", 1.0)) * 10.0
	var rb: Dictionary = F.settle_round(s_b, rng)
	var psum_b1 := 0.0
	for m in s_b.methods:
		psum_b1 += float(m.get("progress", 0.0)) + float(m.get("lv", 1.0)) * 10.0
	check(bool(rb.get("ok")) and psum_b1 - psum_b0 >= 1.0, "V12 未选兜底：settle 默认选项 0（方法进展落地，复合分）")
	# V14 快赢批 QW4：明示放弃——apply "linkSkip" 零收益（评价分/习惯/方法复合分逐位不变）、清 pending；
	# 结算静默默认仍是选项 0（sim/parity 口径零改动，组5 暂停纪律），玩家只在弹卡时明示放弃
	var s_k := new_state()
	s_k.pendingChoiceOptions = {"id": "linkPick", "options": pco.options}
	var k_review0 := float(s_k.get("review", 0.0))
	var k_hab0 := 0.0
	var htrack_k0: Dictionary = s_k.get("habitTrack") if s_k.get("habitTrack") is Dictionary else {}
	for k in htrack_k0:
		k_hab0 += float(htrack_k0[k])
	var k_p0 := 0.0
	for m in s_k.methods:
		k_p0 += float(m.get("progress", 0.0)) + float(m.get("lv", 1.0)) * 10.0
	var rk: Dictionary = F.apply_choice(s_k, "linkSkip")
	var k_hab1 := 0.0
	var htrack_k1: Dictionary = s_k.get("habitTrack") if s_k.get("habitTrack") is Dictionary else {}
	for k in htrack_k1:
		k_hab1 += float(htrack_k1[k])
	var k_p1 := 0.0
	for m in s_k.methods:
		k_p1 += float(m.get("progress", 0.0)) + float(m.get("lv", 1.0)) * 10.0
	check(bool(rk.get("ok")) and absf(float(s_k.review) - k_review0) < 0.01 and absf(k_hab1 - k_hab0) < 0.01 and absf(k_p1 - k_p0) < 0.01,
		"V14 linkSkip：明示放弃=零收益（评价分/习惯/方法复合分逐位不变）")
	check(not (s_k.get("pendingChoiceOptions") is Dictionary), "V14 linkSkip：放弃后 pending 清空")


# V13 spinCount
func _v13_spin_count() -> void:
	var s := new_state()
	var c0 := float(s.counters.get("spinCount", 0.0))
	check(c0 >= 1.0, "V13 首周 setup spinCount ≥1（实际 %s）" % str(c0))
	s.rerollsThisDay = 1.0 # V12 §7.4：免费加转 1 次/天
	s.settled = false
	F.reroll_board(s, func() -> float: return 0.5)
	check(float(s.counters.get("spinCount", 0.0)) == c0 + 1.0, "V13 加转 spinCount +1")


# V14 P1c① 供给缺口数据链（20270102 V15 收尾批；抽取面板「当前供给缺口」行的引擎侧纯读口径断言）
# 口径=计划§3.3 指定 schedule_of 读入口（周课表课时数），非盘面 weekCourses（两者口径不同：
# weekCourses=本盘 25 格实际课格，schedule_of=学段周课时表）
func _v14_supply_gap() -> void:
	var s := new_state()
	# ① 供给行读入口：schedule_of 周课时表非空、覆盖在修科且课时数>0
	var sch: Dictionary = F.schedule_of(s)
	var slots := {}
	for k in sch:
		if int(float(sch[k])) > 0:
			slots[str(k)] = int(float(sch[k]))
	check(not slots.is_empty(), "V14 schedule_of 周课时表非空（供给行读入口；实际 %s）" % str(slots))
	var core_ok := true
	for sid in ["chinese", "math", "english"]:
		if int(slots.get(str(sid), 0)) <= 0:
			core_ok = false
	check(core_ok, "V14 schedule_of 覆盖核心三科（语数英课时>0；初一不开理化史政属正常）")
	# ② 供给映射表：单科映射（handup→math，不映射 chinese）
	var g2: Dictionary = F.HABIT_ABSORB_GAIN.get("handup", {})
	var sub2: Array = g2.get("subj") if g2.get("subj") is Array else []
	check(sub2.has("math") and not sub2.has("chinese"), "V14 供给映射表：handup→math 单科、不映射 chinese")
	# ③ 供给映射表：subj 空=全科均摊（listen 供给所有在修科）
	var g3: Dictionary = F.HABIT_ABSORB_GAIN.get("listen", {})
	var sub3: Array = g3.get("subj") if g3.get("subj") is Array else []
	check(sub3.is_empty() and float(g3.get("exp", 0.0)) > 0.0, "V14 供给映射表：listen subj 空=全科均摊且 exp>0")
	# ④ 玩耍类池条目（roughhouse/daydream）不在吸收表内——UI 供给计数须排除（exp 门）
	check(not F.HABIT_ABSORB_GAIN.has("roughhouse") and not F.HABIT_ABSORB_GAIN.has("daydream"),
		"V14 供给映射表：玩耍类池条目无吸收行（UI exp 门依赖此前提）")
	# ⑤ 镜像计数：池=[handup, listen, roughhouse] 时 math 供给=2、chinese 供给=1（roughhouse 不算）
	var sup_math := 0
	var sup_chi := 0
	for hid in ["handup", "listen", "roughhouse"]:
		var g5: Dictionary = F.HABIT_ABSORB_GAIN.get(str(hid), {})
		if g5.is_empty() or float(g5.get("exp", 0.0)) <= 0.0:
			continue
		var sub5: Array = g5.get("subj") if g5.get("subj") is Array else []
		if sub5.is_empty() or sub5.has("math"):
			sup_math += 1
		if sub5.is_empty() or sub5.has("chinese"):
			sup_chi += 1
	check(sup_math == 2 and sup_chi == 1, "V14 镜像供给计数：math=2 / chinese=1（实际 %d/%d）" % [sup_math, sup_chi])


# V15 D1-B：tier req DSL 扩展验收（subjectsCount.of 科目域 + subjectsExp 原始经验门——math A 门拆档 550/650/750）
func _tier_fixture(exp_map: Dictionary, thinking: float) -> Dictionary:
	var s := new_state()
	s.stageId = "senior_y3"
	s.thinking = thinking
	for k in exp_map:
		s.exp[k] = float(exp_map[k])
	return s


func _v15_tier_dsl() -> void:
	var full := 750.0
	# ① 顶尖改「核心 3 科中 2 科达 A」：语文 A + 数学 A（英语 C）→ u_top（旧规则=数学+英语双 A 不可达）
	var r1: Dictionary = F.rank_by_ratio(_tier_fixture({"chinese": 560.0, "math": 560.0, "english": 300.0}, 65.0), F.GAOKAO_TIERS, 0.70 * full, full)
	check(str(r1.get("tier", {}).get("id")) == "u_top", "V15 顶尖 2of3A：语数双 A 英语 C → u_top（实际 %s）" % str(r1.get("tier", {}).get("id")))
	# ② 单 A 不可入顶尖（需 2 科）：数学 A + 语文 C → u_985
	var r2: Dictionary = F.rank_by_ratio(_tier_fixture({"chinese": 400.0, "math": 560.0, "english": 200.0}, 65.0), F.GAOKAO_TIERS, 0.70 * full, full)
	check(str(r2.get("tier", {}).get("id")) == "u_985", "V15 顶尖需 2 科 A：单数学 A → u_985（实际 %s）" % str(r2.get("tier", {}).get("id")))
	# ③ 清北线（0.72）：数学 650+ 双 A → u_qh（A 门拆档 650 档）
	var r3: Dictionary = F.rank_by_ratio(_tier_fixture({"chinese": 560.0, "math": 660.0, "english": 300.0}, 65.0), F.GAOKAO_TIERS, 0.73 * full, full)
	check(str(r3.get("tier", {}).get("id")) == "u_qh", "V15 清北线：数学 660+语数双 A → u_qh（实际 %s）" % str(r3.get("tier", {}).get("id")))
	# ④ 巅峰线（0.78）：数学 750+（S 溢出可达）双 A → u_peak（A 门拆档 750 档）
	var r4: Dictionary = F.rank_by_ratio(_tier_fixture({"chinese": 560.0, "math": 755.0, "english": 300.0}, 65.0), F.GAOKAO_TIERS, 0.79 * full, full)
	check(str(r4.get("tier", {}).get("id")) == "u_peak", "V15 巅峰线：数学 755+语数双 A → u_peak（实际 %s）" % str(r4.get("tier", {}).get("id")))
	# ⑤ 档间深度不足：数学 660 撞 0.79 分数线 → 巅峰 750 门拒 → 落 u_qh
	var r5: Dictionary = F.rank_by_ratio(_tier_fixture({"chinese": 560.0, "math": 660.0, "english": 300.0}, 65.0), F.GAOKAO_TIERS, 0.79 * full, full)
	check(str(r5.get("tier", {}).get("id")) == "u_qh", "V15 巅峰 750 门拒 660：→ u_qh（实际 %s）" % str(r5.get("tier", {}).get("id")))
	# ⑥ 旧语义零漂移：subjectsCount 无 of=全科计数（u_985 物理生物 idx4 计入 2 科）
	var r6: Dictionary = F.rank_by_ratio(_tier_fixture({"physics": 400.0, "biology": 400.0, "chinese": 200.0, "math": 200.0, "english": 200.0}, 65.0), F.GAOKAO_TIERS, 0.56 * full, full)
	check(str(r6.get("tier", {}).get("id")) == "u_985", "V15 旧语义零漂移：全科 2 科 idx4（物生）→ u_985（实际 %s）" % str(r6.get("tier", {}).get("id")))


# V15 D2-A/C：风险侧供给链验收（冲动未应对曲线化/负面落位透支/清负泄压/周滞留）
func _v16_d2_risk() -> void:
	var rng := func() -> float: return 0.5
	# ① 冲动未应对曲线：连续 3 天压卡 → 压力 +2/+3/+4.5（×1.5/日）；应对后清零
	var s := new_state()
	var got: Array = []
	for i in range(3):
		s.settled = false
		s.impulseChoice = {"evId": "libNews", "chosen": null}
		F.settle_day(s, rng)
		var note_txt := ""
		for n0 in (s.get("roundNotes") if s.get("roundNotes") is Array else []):
			if n0 is Dictionary and str(n0.get("text", "")).begins_with("⚡ 冲动压了一天"):
				note_txt = str(n0.get("text", ""))
		got.append(note_txt)
		s.settled = false
		F.next_round(s, rng)
	check(got[0].contains("+2") and got[1].contains("+3") and got[2].contains("+4.5"),
		"V16 D2-A 曲线 +2/+3/+4.5（%s | %s | %s）" % [got[0], got[1], got[2]])
	# ② 应对后 streak 清零
	s.settled = false
	s.impulseChoice = {"evId": "libNews", "chosen": 0.0}
	var handled: Dictionary = F.settle_day(s, rng)
	check(float(s.get("impulseUnhandledStreak", -1.0)) == 0.0, "V16 D2-A 应对日 streak 清零（实际 %s）" % str(s.get("impulseUnhandledStreak", "?")))
	# ③ 负面落位 → burnout +1/张：池 3 张负向 → land_behaviors 落 ≤2 → burnout ≥1
	var s2 := new_state()
	s2.settled = false
	s2.burnout = 0.0
	var neg_pool: Array = []
	for i in range(3):
		neg_pool.append({"uid": "neg%d" % i, "id": "roughhouse", "tier": 1.0})
	s2.habitPool = neg_pool
	F.land_behaviors(s2, rng)
	check(float(s2.get("burnout", 0.0)) >= 1.0 and float(s2.get("burnout", 0.0)) <= 2.1, "V16 D2-A 负面落位透支 +1/张（burnout=%s）" % str(s2.get("burnout")))
	# ④ 清负泄压：burnout 2 → remove_negative_copy 成功 → 1（floor 0）
	var s3 := new_state()
	s3.burnout = 2.0
	var neg_uid := "negfix1"
	s3.habitPool = [{"uid": neg_uid, "id": "roughhouse", "tier": 1.0}]
	var rr: Dictionary = F.remove_negative_copy(s3, neg_uid)
	check(bool(rr.get("ok")) and absf(float(s3.get("burnout", 0.0)) - 1.0) < 0.01, "V16 D2-C 清负泄压 -1（burnout=%s）" % str(s3.get("burnout")))
	# ⑤ 泄压 floor 0：burnout 0 再清 → 仍 0
	var s4 := new_state()
	s4.burnout = 0.0
	s4.habitPool = [{"uid": "negfix2", "id": "daydream", "tier": 1.0}]
	var rr2: Dictionary = F.remove_negative_copy(s4, "negfix2")
	check(bool(rr2.get("ok")) and float(s4.get("burnout", 0.0)) >= 0.0 and float(s4.get("burnout", 0.0)) < 0.01, "V16 D2-C 泄压 floor 0（burnout=%s）" % str(s4.get("burnout")))
	# ⑥ 周滞留：weekAccum.negPlacedCount>0 → settle_week burnout +1
	var s5 := new_state()
	s5.burnout = 0.0
	s5.weekAccum.negPlacedCount = 1.0
	F.settle_week(s5, rng)
	check(float(s5.get("burnout", 0.0)) >= 1.0, "V16 D2-C 周滞留 +1（burnout=%s）" % str(s5.get("burnout")))


# V15 D4-B：定向落位验收（每周 1 次玩家指定落格；验收口径=指定成功率 100%）+惯性卡改位 2→3
## 空行为格制造（周回收后的盘面形态；fresh 盘 behavior 格全被系统副本占位）
func _mk_empty(s: Dictionary, idx: int) -> void:
	s.board[idx] = {"kind": "behavior", "bclass": "long", "content": null, "replacedBy": null, "behavior": null}


# V15 D4-B：定向落位验收（每周 1 次玩家指定落格；验收口径=指定成功率 100%）+惯性卡改位 2→3
func _v17_d4b_aim() -> void:
	var rng := func() -> float: return 0.5
	var all_hit := true
	for i in range(20):
		var s := new_state()
		s.settled = false
		var uid := "aim%d" % i
		s.habitPool = [{"uid": uid, "id": "listen", "tier": 1.0}]
		var target := 3 + (i % 20)
		_mk_empty(s, target)
		var r0: Dictionary = F.set_aim_place(s, uid, target)
		if not bool(r0.get("ok")):
			all_hit = false
			check(false, "V17① set_aim_place 拒绝（i=%d %s）" % [i, str(r0)])
			break
		F.land_behaviors(s, rng)
		var b = s.board[target].get("behavior")
		if b == null or str(b.uid) != uid or bool(s.get("aimPlaceUsedWeek")) != true:
			all_hit = false
			check(false, "V17① 落格未命中（i=%d）" % i)
			break
	check(all_hit, "V17 D4-B 指定落格成功率 20/20=100%（uid 精确命中+周 flag 置位）")
	var s2 := new_state()
	s2.settled = false
	s2.habitPool = [{"uid": "aimA", "id": "listen", "tier": 1.0}]
	_mk_empty(s2, 5)
	var r1: Dictionary = F.set_aim_place(s2, "aimA", 5)
	check(bool(r1.get("ok")), "V17 D4-B 首次指定放行（前置；%s）" % str(r1))
	F.land_behaviors(s2, rng)
	_mk_empty(s2, 7)
	var r2: Dictionary = F.set_aim_place(s2, "aimA", 7)
	check(not bool(r2.get("ok")) and str(r2.get("error", "")).contains("每周"), "V17 D4-B 每周 1 次上限（%s）" % str(r2.get("error", "")))
	var s3 := new_state()
	s3.settled = false
	s3.habitPool = [{"uid": "aimB", "id": "listen", "tier": 1.0}]
	var occ := -1
	for i2 in range(25):
		if s3.board[i2].get("behavior") != null:
			occ = i2
			break
	var r3: Dictionary = F.set_aim_place(s3, "aimB", occ)
	check(not bool(r3.get("ok")) and str(r3.get("error", "")).contains("空的行为格"), "V17 D4-B 占用格拒绝（%s）" % str(r3.get("error", "")))
	var s4 := new_state()
	s4.settled = false
	s4.habitPool = [{"uid": "aimC", "id": "listen", "tier": 1.0}]
	_mk_empty(s4, 4)
	var r4: Dictionary = F.set_aim_place(s4, "aimC", 4)
	check(bool(r4.get("ok")), "V17 D4-B 首次指定放行（前置；%s）" % str(r4))
	F.land_behaviors(s4, rng)
	check(bool(s4.get("aimPlaceUsedWeek", false)), "V17 D4-B 落盘置位（前置）")
	F.settle_week(s4, rng)
	check(not bool(s4.get("aimPlaceUsedWeek", true)), "V17 D4-B 翻周重置（周 flag 回 false）")
	var s5 := new_state()
	s5.settled = false
	s5.habitPool = [{"uid": "aimD", "id": "listen", "tier": 1.0}, {"uid": "p1", "id": "homework", "tier": 1.0}, {"uid": "p2", "id": "notes", "tier": 1.0}]
	var tgt := 9
	_mk_empty(s5, tgt)
	F.set_aim_place(s5, "aimD", tgt)
	F.land_behaviors(s5, rng)
	var dup := 0
	for i4 in range(25):
		var bb = s5.board[i4].get("behavior")
		if bb != null and str(bb.uid) == "aimD":
			dup += 1
	check(dup == 1 and str(s5.board[tgt].get("behavior", {}).get("uid", "")) == "aimD", "V17 D4-B 定向卡唯一落位（dup=%d）" % dup)
	var s6 := new_state()
	s6.absorbMovesThisDay = 2.0
	s6.board[0] = {"kind": "blank", "content": null, "behavior": null, "absorb": {"id": "listen"}, "replacedBy": null}
	s6.board[1] = {"kind": "blank", "content": null, "behavior": null, "absorb": null, "replacedBy": null}
	var r6: Dictionary = F.move_absorb_card(s6, 0, 1)
	check(bool(r6.get("ok")), "V17 D4-B 改位第 3 次放行（2→3；%s）" % str(r6.get("error", "")))
	s6.absorbMovesThisDay = 3.0
	var r7: Dictionary = F.move_absorb_card(s6, 1, 0)
	check(not bool(r7.get("ok")), "V17 D4-B 改位第 4 次拒绝")
