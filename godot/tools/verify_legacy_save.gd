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

	# ---- 4) V15 D3-A 遗产池扩容验收（表驱动 11 条/图鉴分级投放/一次性消费/存档兼容） ----
	var rng := func() -> float: return 0.5
	# ① 池子规模与门槛：11 条；空图鉴时前 3 条解锁、新遗产锁定带解锁条件文案
	var opts: Array = G.F.legacy_options(G.F.default_meta())
	if opts.size() < 10:
		fails.append("D3-A 遗产池应 ≥10 条，实际 %d" % opts.size())
	var locked_n := 0
	for o in opts:
		if bool(o.get("locked")):
			locked_n += 1
			if str(o.get("unlock", "")).is_empty():
				fails.append("D3-A 锁定遗产缺解锁条件文案：%s" % str(o.get("id")))
	if locked_n != opts.size() - 3:
		fails.append("D3-A 空图鉴应恰好前 3 条解锁，实际锁定 %d/%d" % [locked_n, opts.size()])
	else:
		print("PASS  D3-A 遗产池 %d 条（空图鉴解锁 3，锁定 %d 带文案）" % [opts.size(), locked_n])
	# ② 门槛复检：图鉴 0 时 apply 锁定遗产被拒；图鉴 ≥3 时放行
	var m_gate: Dictionary = G.F.default_meta()
	var r_locked: Dictionary = G.F.apply_legacy(m_gate, "reviewKick")
	if bool(r_locked.get("ok")):
		fails.append("D3-A 图鉴 0 申请 reviewKick 应被拒（gate=3）")
	var m_open: Dictionary = G.F.default_meta()
	m_open.endings = [
		{"life": 1.0, "id": "ordinary", "score": 60.0},
		{"life": 2.0, "id": "smallJoy", "score": 65.0},
		{"life": 3.0, "id": "balanced", "score": 70.0},
	]
	var r_open: Dictionary = G.F.apply_legacy(m_open, "reviewKick")
	if not bool(r_open.get("ok")) or m_open.get("legacyReview") != true:
		fails.append("D3-A 图鉴 3 申请 reviewKick 应放行并置 flag（%s）" % str(r_open))
	else:
		print("PASS  D3-A 门槛复检：gate=3 锁定拒/解锁放行")
	# ③ 一次性消费：create_run 消费遗产授予并回写 flag=false；再跑一次不双发
	var st: Dictionary = G.F.create_run(m_open, rng).state
	var ok_review := absf(float(st.get("review", -1.0)) - 15.0) < 0.01
	var flag_off: bool = m_open.get("legacyReview") != true
	var noted := false
	for n0 in (st.get("roundNotes") if st.get("roundNotes") is Array else []):
		if n0 is Dictionary and str(n0.get("text", "")).contains("学霸笔记残页"):
			noted = true
	if not (ok_review and flag_off and noted):
		fails.append("D3-A reviewKick 消费不完整（review=%s flag_off=%s note=%s）" % [str(st.get("review")), str(flag_off), str(noted)])
	var sp0 := float(st.get("sp", -1.0))
	var st2: Dictionary = G.F.create_run(m_open, rng).state
	if absf(float(st2.get("sp", -1.0)) - sp0) > 0.01 or bool(m_open.get("legacyReview", false)):
		fails.append("D3-A 遗产应一次性（二次 create_run 双发或 flag 复活）")
	else:
		print("PASS  D3-A reviewKick 一次性消费（+15 评价分/flag 翻回/再跑不双发）")
	# ④ 存档兼容：旧 meta（无任何新字段）开局零遗产零崩溃零 roundNote 遗产行
	var m_old: Dictionary = G.F.default_meta()
	# 模拟旧档：剥掉 V15 新字段（default_meta 若已含新键）
	for k in ["legacyReview", "legacyKit", "legacyDraw", "legacyTrain", "legacySp2", "legacyClub", "legacyBond2", "legacyStamina", "drawTicketPending"]:
		m_old.erase(k)
	var st_old: Dictionary = G.F.create_run(m_old, rng).state
	var leak := false
	for n1 in (st_old.get("roundNotes") if st_old.get("roundNotes") is Array else []):
		if n1 is Dictionary and str(n1.get("text", "")).begins_with("🎁 遗产"):
			leak = true
	if bool(st_old.get("drawTicketPending", false)) or leak:
		fails.append("D3-A 旧档（无新字段）不应触发任何遗产消费")
	else:
		print("PASS  D3-A 存档兼容：旧 meta 缺新字段 → 零遗产零崩溃")
	# ⑤ 供给包+社团证+抽票：多遗产并存消费（互斥=每世选 1，但 meta 可历史累积；消费互不干扰）
	var m_multi: Dictionary = G.F.default_meta()
	m_multi.endings = m_open.endings.duplicate(true)
	# 图鉴补到 10 条（staminaBank gate=10 全解锁；gate 复检会拒不足者——②已验）
	var ten_ids := ["perfect", "comeback", "balanced", "specialty", "intl", "ordinary", "relapse", "judge", "burnoutTop", "layoff"]
	for i in range(ten_ids.size()):
		m_multi.endings.append({"life": float(4 + i), "id": ten_ids[i], "score": 60.0})
	for lg_id in ["supplyKit", "clubCard", "drawTicket", "letters", "staminaBank", "trainScroll", "spEnvelope"]:
		if not bool(G.F.apply_legacy(m_multi, lg_id).get("ok")):
			fails.append("D3-A 图鉴 10 申请 %s 应放行" % lg_id)
	var m_base: Dictionary = m_multi.duplicate(true)
	for k in ["legacyReview", "legacyKit", "legacyDraw", "legacyTrain", "legacySp2", "legacyClub", "legacyBond2", "legacyStamina"]:
		m_base.erase(k) # 无遗产基线（同图鉴，剥掉 flag——duplicate 会连 flag 一起复制）
	var st_base: Dictionary = G.F.create_run(m_base, rng).state
	var st_m: Dictionary = G.F.create_run(m_multi, rng).state
	var kit_ok := float(st_m.consumables.get("sticker", 0.0)) - float(st_base.consumables.get("sticker", 0.0)) >= 1.0 		and float(st_m.consumables.get("sprint", 0.0)) - float(st_base.consumables.get("sprint", 0.0)) >= 1.0
	var club_ok := (st_m.get("hobbies") as Array).has("hobby") and not (st_base.get("hobbies") as Array).has("hobby")
	var bond_ok := absf(float(st_m.counters.get("classBond", 0.0)) - float(st_base.counters.get("classBond", 0.0)) - 3.0) < 0.01
	var stam_ok := absf(float(st_m.stats.get("stamina", 0.0)) - float(st_base.stats.get("stamina", 0.0)) - 10.0) < 0.01
	var sp_ok := absf(float(st_m.get("sp", 0.0)) - float(st_base.get("sp", 0.0)) - 60.0) < 0.01
	var tick_pending: bool = bool(st_m.get("drawTicketPending", false))
	if not (kit_ok and club_ok and bond_ok and stam_ok and sp_ok and tick_pending):
		fails.append("D3-A 多遗产并存消费不完整（kit=%s club=%s bond=%s stamina=%s sp=%s ticket=%s）" % [str(kit_ok), str(club_ok), str(bond_ok), str(stam_ok), str(sp_ok), str(tick_pending)])
	else:
		print("PASS  D3-A 多遗产并存消费（消耗品/爱好凭证/羁绊/体力/抽票 pending 全落地）")
	# ⑥ 抽票首周一次性：setup_week 消费 +1，第二次 setup_week 不再 +1
	G.F.setup_week(st_m, rng)
	var draws1 := float(st_m.get("weeklyDraws", 0.0))
	var tick_consumed: bool = not bool(st_m.get("drawTicketPending", true)) # 首次 setup_week 应翻 false
	G.F.setup_week(st_m, rng)
	var draws2 := float(st_m.get("weeklyDraws", 0.0))
	if not tick_consumed or draws1 != float(int(G.F.DRAW_FREE_PER_WEEK)) + 1.0 or draws2 != float(int(G.F.DRAW_FREE_PER_WEEK)):
		fails.append("D3-A 抽票应首周一次性（draws1=%s draws2=%s pending_after=%s）" % [str(draws1), str(draws2), str(tick_consumed)])
	else:
		print("PASS  D3-A 抽票首周一次性（weeklyDraws %s→+1→回落）" % str(int(G.F.DRAW_FREE_PER_WEEK)))
	print("")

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
