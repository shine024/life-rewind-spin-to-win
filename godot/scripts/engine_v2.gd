extends RefCounted
## EngineV2 — V16 核心循环引擎(纯逻辑,零 UI 引用;§0.7)
## 一转=一周(D-01);洗盘=阵容全量随机落位(D-02);逐格结算+两账(1.3);
## 全整数(§0.5);rng 以 Callable 注入(sim/verify 确定性重放)。
## 数值全部来自 data_v2/*.json(§0.5-3),本文件禁止调参常量。
##
## phase 机:week(摇)→[事件]→weekend(门+商店)→week…;考试周:week 摇完→exam
## (跳过周末屏)→放牌/摇×rounds→exam_result→(过:examWeekend 精简周末屏 |
## 期末不过:留级重读)→week…;崩溃≥3/切片完→game_over。

const DATA_DIR := "res://data_v2/"

# ============ 数据加载(静态共享) ============
static var _sym_data: Dictionary = {}
static var _method_data: Dictionary = {}
static var _event_data: Dictionary = {}
static var _meta_data: Dictionary = {}
static var _exam_data: Dictionary = {}

static func _load_all() -> void:
	if not _sym_data.is_empty():
		return
	_sym_data = _read_json(DATA_DIR + "symbols_v2.json")
	_method_data = _read_json(DATA_DIR + "methods_v2.json")
	_event_data = _read_json(DATA_DIR + "events_v2.json")
	_meta_data = _read_json(DATA_DIR + "meta_v2.json")
	_exam_data = _read_json(DATA_DIR + "exams_v2.json")

static func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("engine_v2: 打不开 %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}

## ============ V16-4 跨周目档案(user://godot-v2.meta.json;旧档零接触) ============
static func load_v2meta() -> Dictionary:
	var path := "user://godot-v2.meta.json"
	if not FileAccess.file_exists(path):
		return {"endings_seen": {}, "archives": {}, "hellLevel": 0, "gaokaoPassCount": 0, "livesPlayed": 0}
	var f := FileAccess.open(path, FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return d if d is Dictionary else {"endings_seen": {}, "archives": {}, "hellLevel": 0, "gaokaoPassCount": 0, "livesPlayed": 0}

static func save_v2meta(meta: Dictionary) -> void:
	var f := FileAccess.open("user://godot-v2.meta.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(meta, "  "))
	f.close()

## 结局推导(1.3 两本账;13 结局沿 endings.json 文案;优先级从上到下)
static func judge_ending(state: Dictionary) -> String:
	_load_all()
	var cnt: Dictionary = state.get("counters", {})
	var knowledge: Dictionary = state.get("knowledge", {})
	var lv_table := level_exp_table()
	var grade_sum := 0
	for sub in knowledge.keys():
		var sexp := int(knowledge[sub])
		var slv := 0
		for i in lv_table.size():
			if sexp >= int(lv_table[i]):
				slv = i
		grade_sum += slv
	var crashed := int(cnt.get("crashCount", 0))
	var gaokao_pass := int(cnt.get("gaokaoPass", 0)) >= 1
	var star_n := (state.get("starred", []) as Array).size()
	var solid_n := int(cnt.get("solidCount", 0))
	var retakes := int(cnt.get("retakes", 0)) + int(cnt.get("zhongkaoRetakes", 0)) + int(cnt.get("gaokaoRetakes", 0))
	var rc := 0
	for sid in state.get("roster", []):
		if str(sym(str(sid)).get("type", "")) == "recover":
			rc += 1
	# 硬线:透支/肄业
	if bool(state.get("game_over", false)) and str(state.get("game_over_reason", "")) == "burnout":
		return "burnoutTop" if grade_sum >= 44 else "burnoutDead"
	if bool(state.get("game_over", false)) and str(state.get("game_over_reason", "")) == "dropout":
		return "relapse"
	if solid_n >= 3 or retakes >= 4:
		return "relapse"
	if not gaokao_pass:
		return "zhuanke" if grade_sum >= 10 else "relapse"
	var v2meta := load_v2meta()
	if int(v2meta.get("gaokaoPassCount", 0)) >= 2 and grade_sum >= 36:
		return "judge"
	if grade_sum >= 44:
		return "perfect" if crashed == 0 and star_n >= 5 else "burnoutTop"
	if grade_sum >= 36:
		if retakes >= 1:
			return "comeback"
		if crashed >= 1:
			return "layoff"
		if int(state.get("knowledge", {}).get("english", 0)) >= int(lv_table[3]) and rc >= 3:
			return "intl"
		return "ordinary"
	if grade_sum >= 28:
		if crashed >= 1:
			return "layoff"
		if rc >= 4 and int(state.get("stats", {}).get("stamina", 0)) >= 70:
			return "specialty"
		return "balanced"
	if grade_sum >= 18 and crashed == 0 and star_n >= 4:
		return "smallJoy"
	return "ordinary" if grade_sum >= 12 else "zhuanke"

## 结局入档(图鉴/解锁/十八层/判官累计)
static func apply_ending_meta(state: Dictionary, ending_id: String) -> Dictionary:
	var vm := load_v2meta()
	var seen: Dictionary = vm.get("endings_seen", {})
	seen[ending_id] = int(seen.get(ending_id, 0)) + 1
	vm.endings_seen = seen
	vm.livesPlayed = int(vm.get("livesPlayed", 0)) + 1
	var cnt: Dictionary = state.get("counters", {})
	var gk := int(cnt.get("gaokaoPass", 0))
	if gk >= 1:
		vm.gaokaoPassCount = int(vm.get("gaokaoPassCount", 0)) + 1
		vm.hellLevel = mini(int(vm.get("hellLevel", 0)) + 1, 18)
	var unlock_map := {"judge": "scholar_home", "specialty": "sports_family", "ordinary": "system_legacy"}
	var archives: Dictionary = vm.get("archives", {})
	if unlock_map.has(ending_id):
		archives[str(unlock_map[ending_id])] = true
	vm.archives = archives
	save_v2meta(vm)
	return vm

## 开局档案(§4.5 首版 3)
static func archive_defs() -> Dictionary:
	return {
		"none": {"id": "none", "name": "无档案", "icon": "🪶", "desc": "白纸开局"},
		"scholar_home": {"id": "scholar_home", "name": "书香门第", "icon": "📚", "desc": "语文课 +2 格;思考 +10", "cost": {}},
		"sports_family": {"id": "sports_family", "name": "体育世家", "icon": "⚽", "desc": "体育课 +2 格;体力 70 起", "cost": {}},
		"system_legacy": {"id": "system_legacy", "name": "系统旧版", "icon": "💾", "desc": "积分 +50;考试牌 +2", "cost": {}}
	}

static func start_with_archive(archive_id: String) -> Dictionary:
	var st := new_state()
	var defs := archive_defs()
	var a: Dictionary = defs.get(str(archive_id), {})
	match str(archive_id):
		"scholar_home":
			for i in 2:
				st.roster.append("chinese")
			st.think = int(st.think) + 10
		"sports_family":
			for i in 2:
				st.roster.append("pe")
			st.stats.stamina = 70
		"system_legacy":
			st.points = int(st.points) + 50
			st.exam_cards = int(st.exam_cards) + 2
	return st

## 十八层(D-12):KPI×(100+20L)/100 整数 + 层修正
static func hell_mod(state: Dictionary, key: String) -> int:
	var vm := load_v2meta()
	var lvl := int(vm.get("hellLevel", 0))
	if lvl <= 0:
		return 0
	var cycle := (lvl - 1) % 8
	var mods := {"crashStressDown": 1, "eventRateUp": 1, "shopPriceUp": 1, "stressPerMissUp": 1, "recoverWeak": 1, "adjDown": 1, "examTargetUp": 1, "pointsTax": 1}
	return int(mods.get(key, 0)) if lvl > cycle + 1 else 0

## 旧 knowledge.json 等级线(只读转换数据源,§0.4 允许)
static func level_exp_table() -> Array:
	var f := FileAccess.open("res://data/knowledge.json", FileAccess.READ)
	if f == null:
		return [0, 60, 150, 260, 390, 550, 730]
	var d: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if d is Dictionary and (d as Dictionary).get("levelExp") is Array:
		return (d as Dictionary).get("levelExp")
	return [0, 60, 150, 260, 390, 550, 730]

static func sym(id: String) -> Dictionary:
	_load_all()
	return (_sym_data.get("symbols", {}) as Dictionary).get(id, {})

static func method_def(mid: String) -> Dictionary:
	_load_all()
	return (_method_data.get("methods", {}) as Dictionary).get(mid, {})

static func method_slots() -> int:
	_load_all()
	return int(_method_data.get("slots", 4))

static func habit_rules() -> Dictionary:
	_load_all()
	return _sym_data.get("habits", {})

static func meta() -> Dictionary:
	_load_all()
	return _meta_data

# ============ 状态构建 ============
static func new_state() -> Dictionary:
	_load_all()
	var start: Dictionary = meta().get("start", {})
	var stats: Dictionary = start.get("stats", {})
	return {
		"version": "v2-0",
		"semester_idx": 0,
		"week": 1,
		"board": [],
		"roster": (start.get("roster", []) as Array).duplicate(),
		"knowledge": {"chinese": 0, "math": 0, "english": 0, "physics": 0, "chemistry": 0, "biology": 0, "politics": 0, "history": 0, "geography": 0},
		"stats": {
			"stamina": int(stats.get("stamina", 60)),
			"mood": int(stats.get("mood", 60)),
			"stress": int(stats.get("stress", 40)),
		},
		"points": int(start.get("points", 0)),
		"think": int(start.get("think", 0)),
		"habits": {},
		"methods_unlocked": (start.get("methods", []) as Array).duplicate(),
		"methods_equipped": (start.get("methods", []) as Array).duplicate(),
		"counters": {
			"calmStreak": 0, "calmStreak2": 0, "contestEvents": 0, "morningPlaced": 0,
			"readingPlaced": 0, "listenHomework": 0, "handupPlaced": 0, "notesPlaced": 0,
			"homeworkPlaced": 0, "examsTaken": 0,
			"negCleared": 0, "crashCount": 0, "retakes": 0, "weeksPlayed": 0,
			"examPassMonth": 0, "examFailMonth": 0, "examPassFinal": 0, "examFailFinal": 0, "evolveCount": 0, "solidCount": 0, "starredCount": 0,
		},
		"starred": [],
		"consumables": {"correction": 0, "rerollTicket": 0},
		"exam_cards": int(start.get("examCards", 0)),
		"flags": {"tired": false, "aversion": false, "crashed": false},
		"negBonus": 0,
		"week_log": [],
		"event_gate_used": false,
		"pending_exam": "",
		"exam": {},
		"examWeekend": false,
		"shop_offer": [],
		"trackSubjects": [],
		"pendingTrackChoose": false,
		"passives": [],
		"pendingLock": {},
		"endSemesterShop": false,
		"mission_current": {},
		"mission_result": {},
		"phase": "week",
		"game_over": false,
		"game_over_reason": "",
		"last_spin": {},
		"last_exam_spin": {},
	}

## 存档读回:JSON 数字一律 float(§0.5 整数纪律)——递归把整值 float 归一化回 int
static func load_state(raw: Dictionary) -> Dictionary:
	var s: Dictionary = _norm_ints(raw)
	# 关键容器兜底(旧/残档)
	for sub in ["chinese", "math", "english", "physics", "chemistry", "biology", "politics", "history", "geography"]:
		if not (s.get("knowledge", {}) as Dictionary).has(sub):
			s.knowledge[sub] = 0
	return s

static func _norm_ints(v: Variant) -> Variant:
	if v is float:
		var f := float(v)
		return int(f) if is_equal_approx(f, float(int(f))) else f
	if v is Array:
		var out_a: Array = []
		for x in v:
			out_a.append(_norm_ints(x))
		return out_a
	if v is Dictionary:
		var out_d: Dictionary = {}
		for k in v.keys():
			out_d[str(k)] = _norm_ints(v[k])
		return out_d
	return v

static func semester_def(state: Dictionary) -> Dictionary:
	_load_all()
	var ids: Array = meta().get("slice_semesters", [])
	var idx := int(state.get("semester_idx", 0))
	if idx >= ids.size():
		return {}
	return (meta().get("semesters", {}).get(str(ids[idx]), {}) as Dictionary)

static func kpi_of(state: Dictionary) -> int:
	var base := int(semester_def(state).get("kpi", 0))
	# 十八层(D-12):KPI×(100+20L)/100,整数
	var vm := load_v2meta()
	var lvl := int(vm.get("hellLevel", 0))
	if lvl > 0:
		base = base * (100 + 20 * lvl) / 100
	return base

static func clamp_stat(v: int) -> int:
	return clampi(v, 0, 100)

# ============ 洗盘(D-02:全阵容随机落位) ============
static func shuffle_board(state: Dictionary, rng: Callable) -> void:
	var start: Dictionary = meta().get("start", {})
	var cap := int(start.get("rosterCap", 25))
	var cells := int(start.get("boardSize", 25))
	var roster: Array = (state.get("roster", []) as Array).duplicate()
	# 超上限:删最旧玩耍类,仍超截断(§2.2)
	if roster.size() > cap:
		var need := roster.size() - cap
		var kept: Array = []
		for sid in roster:
			if need > 0 and str(sid) == "play":
				need -= 1
				continue
			kept.append(sid)
		roster = kept
		while roster.size() > cap:
			roster.pop_back()
	var board: Array = []
	board.resize(cells)
	for i in cells:
		board[i] = ""
	var idxs: Array = []
	for i in roster.size():
		idxs.append(i)
	for i in range(roster.size() - 1, 0, -1):
		var j := int(float(rng.call()) * float(i + 1)) % (i + 1)
		var tmp = idxs[i]
		idxs[i] = idxs[j]
		idxs[j] = tmp
	for i in mini(roster.size(), cells):
		board[i] = str(roster[idxs[i]])
	state.board = board

# ============ 邻接(8 邻域) ============
static func neighbors(idx: int) -> Array:
	var out: Array = []
	var row := idx / 5
	var col := idx % 5
	for dr in range(-1, 2):
		for dc in range(-1, 2):
			if dr == 0 and dc == 0:
				continue
			var r := row + dr
			var c := col + dc
			if r >= 0 and r < 5 and c >= 0 and c < 5:
				out.append(r * 5 + c)
	return out

static func is_course(sid: String) -> bool:
	var info := sym(sid)
	return str(info.get("type", "")) == "course" and not (info.get("fx", {}).get("exp", {}) as Dictionary).is_empty()

static func cell_subject(sid: String) -> String:
	## 课程格主科(自习=多科,返回 "multi")
	var info := sym(sid)
	var exp_fx: Dictionary = info.get("fx", {}).get("exp", {})
	if exp_fx.size() == 1:
		return str(exp_fx.keys()[0])
	return "multi" if exp_fx.size() > 1 else ""

# ============ 一转结算(spin_week) ============
## 返回结算单(UI 据此做逐格演出;sim 只读汇总)。
## 乘区链(≤3,§0.5-2):邻接熬夜类 ×2 / 番茄钟 ×2(压力≤50)/ 刻意练习数学 ×2 / 崩溃减半(int 整除)
static func spin_week(state: Dictionary, rng: Callable, skip_reroll := false) -> Dictionary:
	_load_all()
	var res: Dictionary = {
		"cells": [], "expBySub": {}, "totalExp": 0, "kpi": kpi_of(state),
		"kpiMet": false, "pointsGained": 0, "stressKpi": 0,
		"statsDelta": {"stamina": 0, "mood": 0, "stress": 0},
		"thinkGained": 0, "habitHits": [], "evolved": [], "solidified": [],
		"banners": [], "sprintExpired": [], "rerolled": false, "negBonus": 0,
	}
	# 重摇券:结算前重洗(§2.5)
	if not skip_reroll and int((state.get("consumables", {}) as Dictionary).get("rerollTicket", 0)) > 0 \
			and bool((state.get("consumables", {}) as Dictionary).get("_pendingReroll", false)):
		state.consumables._pendingReroll = false
		state.consumables.rerollTicket = int(state.consumables.rerollTicket) - 1
		res.rerolled = true
	# 锁定券:洗盘前记录该符号的格
	var lock_sid := str((state.get("pendingLock", {}) as Dictionary).get("sid", ""))
	var lock_cell := int((state.get("pendingLock", {}) as Dictionary).get("cell", -1))
	shuffle_board(state, rng)
	# 锁定券生效:符号回到原格(占位则与占格者交换)
	if lock_cell >= 0 and lock_cell < 25 and not lock_sid.is_empty():
		var boardL: Array = state.get("board", [])
		var new_cell := boardL.find(lock_sid)
		if new_cell >= 0 and new_cell != lock_cell:
			var occ := str(boardL[lock_cell])
			boardL[lock_cell] = lock_sid
			boardL[new_cell] = occ
			res.banners.append({"id": "lock", "text": "锁定券:%s 落回原位" % str(sym(lock_sid).get("name", lock_sid))})
	state.pendingLock = {}
	var board: Array = state.get("board", [])
	var stats: Dictionary = state.get("stats", {})
	var flags: Dictionary = state.get("flags", {})
	var tired := bool(flags.get("tired", false))
	var aversion := bool(flags.get("aversion", false))
	var crashed := bool(flags.get("crashed", false))
	var equipped: Array = state.get("methods_equipped", [])
	var neg_bonus := int(state.get("negBonus", 0))
	if neg_bonus > 0:
		res.negBonus = neg_bonus
	state.negBonus = 0
	var gains: Array = []
	gains.resize(25)
	for i in 25:
		gains[i] = {}
	var gains_raw: Array = []  # 裸产出(不含方法乘区):快照口径=知识底盘
	gains_raw.resize(25)
	for i in 25:
		gains_raw[i] = {}
	var cell_meta: Array = []
	cell_meta.resize(25)
	for i in 25:
		cell_meta[i] = {"sid": "", "statsApplied": {}, "costApplied": {}, "skipped": false}

	# —— 第一遍:课程格产出 + 恢复/负向自身 stats + 代价 + 思考 + 倒计时 + 习惯 ——
	for i in 25:
		var sid := str(board[i])
		if sid.is_empty():
			continue
		var info := sym(sid)
		var fx: Dictionary = info.get("fx", {})
		var stype := str(info.get("type", ""))
		var blocked := tired and stype == "behavior"
		cell_meta[i].sid = sid
		cell_meta[i].skipped = blocked
		if blocked:
			continue
		# 课程产出(课程+含产出的恢复类,如课外阅读;负向除外)
		if stype != "negative" and not (fx.get("exp", {}) as Dictionary).is_empty():
			var exp_fx: Dictionary = fx.get("exp", {})
			var g: Dictionary = {}
			for sub in exp_fx.keys():
				var v := int(exp_fx[sub])
				if v == 0:
					continue
				var mults: Array = []
				for nidx in neighbors(i):
					var nid := str(board[nidx])
					if nid == "nightgrind" or nid == "grind_addict":
						if not mults.has(2):
							mults.append(2)
				# 方法乘区(calm_mult/subject_mult/symbol_mult):mults 全量入账,method_mults 留差集=裸产出
				var method_mults: Array = []
				for mid in equipped:
					var meff: Dictionary = method_def(str(mid)).get("effect", {})
					var mk := str(meff.get("kind", ""))
					if mk == "calm_mult" and int(stats.get("stress", 100)) <= 50:
						mults.append(int(meff.get("mult", 2)))
						method_mults.append(int(meff.get("mult", 2)))
					elif mk == "subject_mult" and str(meff.get("subject", "")) == str(sub):
						mults.append(int(meff.get("mult", 2)))
						method_mults.append(int(meff.get("mult", 2)))
					elif mk == "symbol_mult" and str(meff.get("symbolId", "")) == sid:
						mults.append(int(meff.get("mult", 2)))
						method_mults.append(int(meff.get("mult", 2)))
				while mults.size() > 3:
					# 从尾部裁剪:优先裁方法乘区(裸底盘优先保留)
					var trimmed := false
					for j in range(method_mults.size() - 1, -1, -1):
						if mults.has(method_mults[j]):
							mults.erase(method_mults[j])
							method_mults.erase(method_mults[j])
							trimmed = true
							break
					if not trimmed:
						mults.pop_back()
				var v2 := v
				for m in mults:
					v2 = v2 * int(m)
				# 裸乘区=mults 去掉 method_mults 各一份实例
				var raw_mults: Array = mults.duplicate()
				for mm in method_mults:
					raw_mults.erase(int(mm))
				var v2raw := v
				for m in raw_mults:
					v2raw = v2raw * int(m)
				if neg_bonus > 0:
					v2 += 2 * neg_bonus  # 清负奖励:+2 加成(非乘区)
				if aversion:
					v2 = v2 / 2  # 厌学减半(int 整除,D-05)
				if crashed:
					v2 = v2 / 2  # 崩溃减半(int 整除,D-05)
				g[str(sub)] = v2
				var graw: Dictionary = gains_raw[i]
				var v2r := v2raw
				if neg_bonus > 0:
					v2r += 2 * neg_bonus
				graw[str(sub)] = v2r
			gains[i] = g
		# 自身 stats(pe/play/ballgame 恢复;phone 心情)
		var sfx: Dictionary = fx.get("stats", {})
		for k in sfx.keys():
			var dv := int(sfx[k])
			if dv == 0:
				continue
			stats[str(k)] = clamp_stat(int(stats.get(str(k), 0)) + dv)
			cell_meta[i].statsApplied[str(k)] = dv
			res.statsDelta[str(k)] = int(res.statsDelta.get(str(k), 0)) + dv
		# 代价
		var cost: Dictionary = info.get("cost", {})
		for k in cost.keys():
			var dv2 := int(cost[k])
			if dv2 == 0:
				continue
			stats[str(k)] = clamp_stat(int(stats.get(str(k), 0)) + dv2)
			cell_meta[i].costApplied[str(k)] = dv2
			res.statsDelta[str(k)] = int(res.statsDelta.get(str(k), 0)) + dv2
		# 思考
		var tv := int(fx.get("think", 0))
		if tv != 0:
			state.think = int(state.get("think", 0)) + tv
			res.thinkGained += tv
		# 倒计时(sprint:本转计入,3 转后自毁)
		var cd := int(fx.get("countdown", 0))
		if cd > 0:
			var cnt0: Dictionary = state.get("counters", {})
			var key := "cd_" + sid
			var left := int(cnt0.get(key, cd)) - 1
			cnt0[key] = left
			if left <= 0:
				res.sprintExpired.append(sid)
		# 习惯进度
		habit_progress_tick(state, sid, board, i, res)
		# 错题本符号特效:每转 30% 清 1 固化进度(purgeChance,§4.2 稀有)
		var purge := int(fx.get("purgeChance", 0))
		if purge > 0 and float(rng.call()) * 100.0 < float(purge):
			var hb2: Dictionary = state.get("habits", {})
			var best_sid := ""
			var best_p := 0
			for hsid in hb2.keys():
				var hrule: Dictionary = habit_rules().get(str(hsid), {})
				if str(hrule.get("kind", "")) == "solidify" and int(hb2[hsid]) > best_p:
					best_p = int(hb2[hsid])
					best_sid = str(hsid)
			if best_sid != "":
				hb2[best_sid] = best_p - 1
				if int(hb2[best_sid]) <= 0:
					hb2.erase(best_sid)
				res.banners.append({"id": "purge", "text": "错题本符号:清 1 段固化进度(%s)" % str(sym(best_sid).get("name", best_sid))})

	# —— 第二遍:邻接加成/减益(行为/负向 → 课程格)+方法 adj_bonus ——
	for i in 25:
		var sid2 := str(board[i])
		if sid2.is_empty():
			continue
		var info2 := sym(sid2)
		if cell_meta[i].skipped:
			continue
		var stype2 := str(info2.get("type", ""))
		if stype2 != "behavior" and stype2 != "negative":
			continue
		var fx2: Dictionary = info2.get("fx", {})
		var adj_all := int(fx2.get("adjCourse", 0))
		var adj_subj: Dictionary = fx2.get("adjSubject", {})
		# 方法 adj_bonus:作用于该行为(含⭐版,from 链)
		var base_id := sid2
		for mid in equipped:
			var meff2: Dictionary = method_def(str(mid)).get("effect", {})
			if str(meff2.get("kind", "")) == "adj_bonus":
				var beh := str(meff2.get("behavior", ""))
				var star_of := str(sym(sid2).get("from", ""))
				if beh == base_id or beh == star_of:
					adj_all += int(meff2.get("add", 0))
		if adj_all == 0 and adj_subj.is_empty():
			continue
		for nidx in neighbors(i):
			var nid2 := str(board[nidx])
			if nid2.is_empty() or not is_course(nid2):
				continue
			var nexp: Dictionary = sym(nid2).get("fx", {}).get("exp", {})
			var sub_hit := ""
			var bonus := adj_all
			for sub in adj_subj.keys():
				if nexp.has(str(sub)):
					sub_hit = str(sub)
					bonus = int(adj_subj[sub])
			if sub_hit == "" and adj_all == 0:
				continue
			# 邻接加成作用于该课程格产出的每一个科目(定向型只对命中科)
			var g2: Dictionary = gains[nidx]
			for sub in nexp.keys():
				if sub_hit != "" and str(sub) != sub_hit:
					continue
				g2[str(sub)] = int(g2.get(str(sub), 0)) + bonus

	# —— 第三遍:汇总入账(全量+裸产出双通道) ——
	res.rawBySub = {}
	for i in 25:
		var sid3 := str(board[i])
		if sid3.is_empty():
			continue
		var g3: Dictionary = gains[i]
		if not g3.is_empty():
			for sub in g3.keys():
				var v3 := int(g3[sub])
				if v3 == 0:
					continue
				state.knowledge[str(sub)] = int((state.get("knowledge", {}) as Dictionary).get(str(sub), 0)) + v3
				res.expBySub[str(sub)] = int(res.expBySub.get(str(sub), 0)) + v3
				res.totalExp += v3
			var g3r: Dictionary = gains_raw[i]
			for sub in g3r.keys():
				var v3r := int(g3r[sub])
				if v3r == 0:
					continue
				res.rawBySub[str(sub)] = int(res.rawBySub.get(str(sub), 0)) + v3r
		if not cell_meta[i].sid.is_empty():
			res.cells.append({
				"idx": i, "sid": sid3, "kind": str(sym(sid3).get("type", "")),
				"verb": str(sym(sid3).get("verb", "")),
				"gains": (g3 as Dictionary).duplicate(),
				"stats": (cell_meta[i].statsApplied as Dictionary).duplicate(),
				"cost": (cell_meta[i].costApplied as Dictionary).duplicate(),
				"skipped": bool(cell_meta[i].skipped),
			})
	# sprint 自毁(离开阵容)
	for sid4 in res.sprintExpired:
		var roster4: Array = state.get("roster", [])
		while roster4.has(sid4):
			roster4.erase(sid4)
		state.counters.erase("cd_" + str(sid4))
		res.banners.append({"id": "sprint_over", "text": "考前冲刺燃尽,离开了阵容"})

	# 单转最大单格产出(§5.1 数字会跳指标)
	var max_cell := 0
	for i in 25:
		var gt: Dictionary = gains[i]
		var cv := 0
		for sub in gt.keys():
			cv += int(gt[sub])
		if cv > max_cell:
			max_cell = cv
	res.maxCell = max_cell
	# ziceshi:结算后最低科 +3(有产出的科中取最低)
	for mid in equipped:
		var meff3: Dictionary = method_def(str(mid)).get("effect", {})
		if str(meff3.get("kind", "")) == "lowest_subject_flat" and not res.expBySub.is_empty():
			var lo_sub := ""
			var lo_v := 2147483647
			for sub in res.expBySub.keys():
				if int(res.expBySub[sub]) < lo_v:
					lo_v = int(res.expBySub[sub])
					lo_sub = str(sub)
			if lo_sub != "":
				var add_lo := int(meff3.get("flat", 3))
				state.knowledge[lo_sub] = int(state.knowledge.get(lo_sub, 0)) + add_lo
				res.expBySub[lo_sub] = lo_v + add_lo
				res.totalExp += add_lo
				res.banners.append({"id": "lowest_flat", "text": "自我测试:%s +%d" % [lo_sub, add_lo]})
	# —— KPI 对账(D-10) ——
	var kpi := int(res.kpi)
	if res.totalExp >= kpi:
		res.kpiMet = true
		res.pointsGained = res.totalExp - kpi
		for mid in equipped:
			var meff4: Dictionary = method_def(str(mid)).get("effect", {})
			if str(meff4.get("kind", "")) == "kpi_point_mult":
				res.pointsGained *= int(meff4.get("mult", 2))
		state.points = int(state.get("points", 0)) + res.pointsGained
	else:
		res.stressKpi = int(meta().get("thresholds", {}).get("stressPerKpiMiss", 5))
		stats.stress = clamp_stat(int(stats.get("stress", 0)) + res.stressKpi)
		res.statsDelta.stress += res.stressKpi

	# —— 周流水(目标分近 N 轮数据源) ——
	var wl: Array = state.get("week_log", [])
	wl.append({"week": int(state.get("week", 0)), "totalExp": int(res.totalExp), "inExam": false, "expBySub": (res.expBySub as Dictionary).duplicate(), "rawBySub": (res.get("rawBySub", {}) as Dictionary).duplicate()})
	while wl.size() > 8:
		wl.pop_front()

	# —— 装备被动(§4.4):expFlat/statsPerWeek ——
	for pid in state.get("passives", []):
		var pe: Dictionary = ((meta().get("shop", {}) as Dictionary).get("equipPassives", {}) as Dictionary).get("items", {}).get(str(pid), {}).get("effect", {})
		if (pe as Dictionary).has("expFlat"):
			var ef: Dictionary = pe.expFlat
			for sub in ef.keys():
				var ev := int(ef[sub])
				state.knowledge[str(sub)] = int((state.get("knowledge", {}) as Dictionary).get(str(sub), 0)) + ev
				res.expBySub[str(sub)] = int(res.expBySub.get(str(sub), 0)) + ev
				res.totalExp += ev
		if (pe as Dictionary).has("statsPerWeek"):
			var sp: Dictionary = pe.statsPerWeek
			for k in sp.keys():
				stats[str(k)] = clamp_stat(int(stats.get(str(k), 0)) + int(sp[k]))
				res.statsDelta[str(k)] = int(res.statsDelta.get(str(k), 0)) + int(sp[k])
	# —— 督导任务检定(§4.4) ——
	settle_mission(state, res)
	state.counters.negClearedThisWeek = 0
	# —— 阈值事件(D-05,结算尾判定) ——
	_threshold_check(state, res)

	# —— counters ——
	var cnt: Dictionary = state.get("counters", {})
	cnt.weeksPlayed = int(cnt.get("weeksPlayed", 0)) + 1
	if int(stats.get("stress", 100)) <= 50:
		cnt.calmStreak = int(cnt.get("calmStreak", 0)) + 1
	else:
		cnt.calmStreak = 0
	if int(stats.get("stress", 100)) <= 60:
		cnt.calmStreak2 = int(cnt.get("calmStreak2", 0)) + 1
	else:
		cnt.calmStreak2 = 0
	if board.has("morning") or board.has("morning_star"):
		cnt.morningPlaced = int(cnt.get("morningPlaced", 0)) + 1
	if board.has("reading"):
		cnt.readingPlaced = int(cnt.get("readingPlaced", 0)) + 1
	if board.has("listen") or board.has("listen_star"):
		cnt.listenHomework = int(cnt.get("listenHomework", 0)) + 1
	if board.has("homework") or board.has("homework_star"):
		cnt.listenHomework = int(cnt.get("listenHomework", 0)) + 1
		cnt.homeworkPlaced = int(cnt.get("homeworkPlaced", 0)) + 1
	if board.has("handup") or board.has("handup_star"):
		cnt.handupPlaced = int(cnt.get("handupPlaced", 0)) + 1
	if board.has("notes") or board.has("notes_star"):
		cnt.notesPlaced = int(cnt.get("notesPlaced", 0)) + 1
	# 方法佩戴代价(每转一次)
	for mid in equipped:
		var mcost: Dictionary = method_def(str(mid)).get("effect", {}).get("cost", {})
		for k in mcost.keys():
			stats[str(k)] = clamp_stat(int(stats.get(str(k), 0)) + int(mcost[k]))
			res.statsDelta[str(k)] = int(res.statsDelta.get(str(k), 0)) + int(mcost[k])
	_check_method_unlocks(state, res)
	_advance_calendar(state, res)
	state.last_spin = res
	return res

# ============ 阈值事件(D-05) ============
static func _threshold_check(state: Dictionary, res: Dictionary) -> void:
	var th: Dictionary = meta().get("thresholds", {})
	var stats: Dictionary = state.get("stats", {})
	if int(stats.get("stamina", 100)) <= int(th.get("tiredStamina", 20)):
		state.flags.tired = true
		res.banners.append({"id": "tired", "text": "疲惫:下周行为符号全不触发"})
	if int(stats.get("mood", 100)) <= int(th.get("aversionMood", 20)):
		state.flags.aversion = true
		res.banners.append({"id": "aversion", "text": "厌学:下周课程减半"})
	if int(stats.get("stress", 0)) >= int(th.get("crashStress", 80)):
		stats.stress = int(th.get("crashRecoverStress", 50))
		var cnt: Dictionary = state.get("counters", {})
		cnt.crashCount = int(cnt.get("crashCount", 0)) + 1
		state.flags.crashed = true
		res.banners.append({"id": "crash", "text": "崩溃!下周产出减半(崩溃 %d/%d)" % [int(cnt.crashCount), int(th.get("crashCap", 3))]})
		if int(cnt.crashCount) >= int(th.get("crashCap", 3)):
			state.game_over = true
			state.game_over_reason = "burnout"
			state.phase = "game_over"

# ============ 习惯进度(D-07/§2.3) ============
static func habit_progress_tick(state: Dictionary, sid: String, board: Array, idx: int, res: Dictionary) -> void:
	var rule: Dictionary = habit_rules().get(sid, {})
	if rule.is_empty():
		return
	if not _habit_cond_met(rule, board, idx):
		return
	var habits: Dictionary = state.get("habits", {})
	var p := int(habits.get(sid, 0)) + 1
	habits[sid] = p
	res.habitHits.append({"sid": sid, "progress": p, "condText": str(rule.get("condText", ""))})
	if p >= int(rule.get("need", 3)):
		var to := str(rule.get("to", ""))
		if not to.is_empty():
			_replace_symbol(state, sid, to)
			var entry := {"from": sid, "to": to}
			if str(rule.get("kind", "")) == "solidify":
				res.solidified.append(entry)
				var cs2: Dictionary = state.get("counters", {})
				cs2.solidCount = int(cs2.get("solidCount", 0)) + 1
				res.banners.append({"id": "solidify", "text": "固化:%s → %s" % [str(sym(sid).get("name", sid)), str(sym(to).get("name", to))]})
			else:
				res.evolved.append(entry)
				var cs1: Dictionary = state.get("counters", {})
				cs1.evolveCount = int(cs1.get("evolveCount", 0)) + 1
				var starred: Array = state.get("starred", [])
				if not starred.has(sid):
					starred.append(sid)
				state.starred = starred
				cs1.starredCount = starred.size()
				res.banners.append({"id": "evolve", "text": "进化:%s → %s" % [str(sym(sid).get("name", sid)), str(sym(to).get("name", to))]})
			habits.erase(sid)

static func _habit_cond_met(rule: Dictionary, board: Array, idx: int) -> bool:
	var cond := str(rule.get("cond", ""))
	if cond == "trig3":
		return true
	var adj_course := 0
	var adj_recover := 0
	var adj_subject := {}
	for nidx in neighbors(idx):
		var nid := str(board[nidx])
		if nid.is_empty():
			continue
		var ninfo := sym(nid)
		if is_course(nid):
			adj_course += 1
		if str(ninfo.get("type", "")) == "recover" or nid == "play":
			adj_recover += 1
		var nexp: Dictionary = ninfo.get("fx", {}).get("exp", {})
		for sub in nexp.keys():
			adj_subject[str(sub)] = int(adj_subject.get(str(sub), 0)) + 1
	if cond == "adjCourseGe1":
		return adj_course >= 1
	if cond.begins_with("adjSubjectGe1:"):
		for sub in cond.substr(14).split("|"):
			if int(adj_subject.get(str(sub), 0)) >= 1:
				return true
		return false
	if cond.begins_with("adjTypeGe1:"):
		for t in cond.substr(11).split("|"):
			if (t == "recover" or t == "play") and adj_recover >= 1:
				return true
		return false
	return false

static func _replace_symbol(state: Dictionary, from: String, to: String) -> void:
	var roster: Array = state.get("roster", [])
	for i in roster.size():
		if str(roster[i]) == from:
			roster[i] = to
	var board: Array = state.get("board", [])
	for i in board.size():
		if str(board[i]) == from:
			board[i] = to

# ============ 方法解锁(§2.8,解锁条件沿原表) ============
static func _check_method_unlocks(state: Dictionary, res: Dictionary) -> void:
	_load_all()
	var cnt: Dictionary = state.get("counters", {})
	var tbl := level_exp_table()
	var unlocked: Array = state.get("methods_unlocked", [])
	for mid in _method_data.get("order", []):
		if unlocked.has(mid):
			continue
		var m: Dictionary = (_method_data.get("methods", {}) as Dictionary).get(mid, {})
		var cond: Dictionary = m.get("unlock", {}).get("cond", {})
		if cond.is_empty():
			continue
		var ok := true
		var cg: Dictionary = cond.get("countersGe", {})
		for k in cg.keys():
			if int(cnt.get(str(k), 0)) < int(cg[k]):
				ok = false
		# thinking 门:全局思考累计
		if cond.has("thinking") and int(state.get("think", 0)) < int(cond.thinking):
			ok = false
		# starred 门:某符号已进化 ⭐
		if cond.has("starred") and not (state.get("starred", []) as Array).has(str(cond.starred)):
			ok = false
		# level 门:知识值→等级序(0=F,1=E,2=D,3=C…),need 即该序
		var lv: Dictionary = cond.get("level", {})
		for sub in lv.keys():
			var sexp := int((state.get("knowledge", {}) as Dictionary).get(str(sub), 0))
			var slv := 0
			for i in tbl.size():
				if sexp >= int(tbl[i]):
					slv = i
			if slv < int(lv[sub]):
				ok = false
		if ok:
			unlocked.append(mid)
			# 解锁即挂待选池(三选一佩戴事件数据层,§4.2)
			var pend: Array = state.get("method_choice_pending", [])
			if not pend.has(mid):
				pend.append(mid)
			state.method_choice_pending = pend
			if res != null and res.has("banners"):
				res.banners.append({"id": "method_unlock", "text": "方法解锁:%s" % str(m.get("name", mid))})

## 选科(§4.3):三轨三选一,改阵容课程符号(加选科×2,移除未选科)
static func resolve_track_choose(state: Dictionary, track_id: String) -> Dictionary:
	_load_all()
	var tracks: Dictionary = meta().get("tracks", {})
	var t: Dictionary = tracks.get(str(track_id), {})
	if (t as Dictionary).is_empty():
		return {"ok": false, "reason": "no_track"}
	var roster: Array = state.get("roster", [])
	for rid in (t.get("remove", []) as Array):
		while roster.has(str(rid)):
			roster.erase(str(rid))
		var board: Array = state.get("board", [])
		for i in board.size():
			if str(board[i]) == str(rid):
				board[i] = ""
	for aid in (t.get("add", []) as Array):
		for i in int(t.get("addCount", 2)):
			roster.append(str(aid))
	state.trackSubjects = (t.get("add", []) as Array).duplicate()
	state.pendingTrackChoose = false
	return {"ok": true, "track": str(track_id), "subjects": state.trackSubjects}

## 三选一佩戴(§4.2):从待选池选 1 佩戴(槽满须先卸);返回佩戴/失败原因
static func resolve_method_choice(state: Dictionary, mid: String, unequip_first := "") -> Dictionary:
	var pend: Array = state.get("method_choice_pending", [])
	if not pend.has(mid):
		return {"ok": false, "reason": "not_pending"}
	var equipped: Array = state.get("methods_equipped", [])
	if not equipped.has(mid) and equipped.size() >= method_slots():
		if unequip_first != "" and equipped.has(unequip_first):
			equipped.erase(unequip_first)
		else:
			return {"ok": false, "reason": "slots_full"}
	if not equipped.has(mid):
		equipped.append(mid)
	pend.erase(mid)
	state.method_choice_pending = pend
	return {"ok": true, "equipped": mid, "unequipped": unequip_first}

static func equip_method(state: Dictionary, mid: String) -> bool:
	var unlocked: Array = state.get("methods_unlocked", [])
	var equipped: Array = state.get("methods_equipped", [])
	if not unlocked.has(mid) or equipped.has(mid):
		return false
	if equipped.size() >= method_slots():
		return false
	equipped.append(mid)
	return true

static func unequip_method(state: Dictionary, mid: String) -> bool:
	var equipped: Array = state.get("methods_equipped", [])
	if not equipped.has(mid):
		return false
	equipped.erase(mid)
	return true

# ============ 清负/订正贴闭环(§2.5) ============
## 清 1 负向/固化:出阵容+盘;固化版回退源符号;佩戴错题本时下一转全部课程 +2/个
static func apply_neg_clear(state: Dictionary, sid: String) -> Dictionary:
	var info := sym(sid)
	var out := {"removed": false, "restored": ""}
	var is_neg := str(info.get("type", "")) == "negative" or str(info.get("rarity", "")) == "solid"
	if not is_neg:
		return out
	var roster: Array = state.get("roster", [])
	while roster.has(sid):
		roster.erase(sid)
	var board: Array = state.get("board", [])
	for i in board.size():
		if str(board[i]) == sid:
			board[i] = ""
	var cnt: Dictionary = state.get("counters", {})
	cnt.negCleared = int(cnt.get("negCleared", 0)) + 1
	cnt.negClearedThisWeek = int(cnt.get("negClearedThisWeek", 0)) + 1
	var solid_src := {"grind_addict": "nightgrind", "phone_addict": "phone", "daydream_lost": "daydream"}
	if solid_src.has(sid):
		var src := str(solid_src[sid])
		roster.append(src)
		(state.get("habits", {}) as Dictionary).erase(src)
		out.restored = src
	out.removed = true
	if (state.get("methods_equipped", []) as Array).has("cuotiben"):
		state.negBonus = int(state.get("negBonus", 0)) + 1
	return out

static func use_correction(state: Dictionary, sid: String) -> Dictionary:
	if int((state.get("consumables", {}) as Dictionary).get("correction", 0)) <= 0:
		return {"ok": false, "reason": "no_item"}
	var info := sym(sid)
	var is_neg := str(info.get("type", "")) == "negative" or str(info.get("rarity", "")) == "solid"
	if not is_neg:
		return {"ok": false, "reason": "not_negative"}
	state.consumables.correction = int(state.consumables.correction) - 1
	var r := apply_neg_clear(state, sid)
	r["ok"] = bool(r.get("removed", false))
	return r

## 锁定券(§4.4):指定 1 符号下转洗盘后落原位
static func use_lock_ticket(state: Dictionary, sid: String) -> Dictionary:
	if int((state.get("consumables", {}) as Dictionary).get("lockTicket", 0)) <= 0:
		return {"ok": false, "reason": "no_item"}
	var roster: Array = state.get("roster", [])
	var board: Array = state.get("board", [])
	var cell := board.find(sid)
	if cell < 0:
		return {"ok": false, "reason": "not_on_board"}
	state.consumables.lockTicket = int(state.consumables.lockTicket) - 1
	state.pendingLock = {"sid": str(sid), "cell": cell}
	return {"ok": true, "sid": str(sid), "cell": cell}

## 装备被动购买(§4.4 章末大商店):3 槽
static func buy_passive(state: Dictionary, pid: String) -> Dictionary:
	_load_all()
	var items: Dictionary = (meta().get("shop", {}) as Dictionary).get("equipPassives", {}).get("items", {})
	var item: Dictionary = items.get(str(pid), {})
	if (item as Dictionary).is_empty():
		return {"ok": false, "reason": "no_item"}
	var passives: Array = state.get("passives", [])
	if passives.has(str(pid)):
		return {"ok": false, "reason": "owned"}
	if passives.size() >= int((meta().get("shop", {}) as Dictionary).get("equipPassives", {}).get("slots", 3)):
		return {"ok": false, "reason": "slots_full"}
	var price := int(item.get("price", 0))
	if int(state.get("points", 0)) < price:
		return {"ok": false, "reason": "points"}
	state.points = int(state.points) - price
	passives.append(str(pid))
	state.passives = passives
	return {"ok": true, "passive": str(pid)}

## 督导任务(§4.4):周末发 1 条
static func offer_mission(state: Dictionary, rng: Callable) -> Dictionary:
	_load_all()
	var list: Array = (meta().get("missions", {}) as Dictionary).get("list", [])
	if list.is_empty():
		return {}
	var m: Dictionary = list[int(float(rng.call()) * float(list.size())) % list.size()]
	state.mission_current = {"id": str(m.get("id", "")), "name": str(m.get("name", "")), "desc": str(m.get("desc", "")), "check": str(m.get("check", ""))}
	return state.mission_current

## 督导任务检定(spin 结算尾):达成+积分
static func settle_mission(state: Dictionary, res: Dictionary) -> void:
	var cur: Dictionary = state.get("mission_current", {})
	if (cur as Dictionary).is_empty():
		return
	var check := str(cur.get("check", ""))
	var cnt: Dictionary = state.get("counters", {})
	var met := false
	match check:
		"rosterRecoverGe2":
			var rc := 0
			for sid in state.get("roster", []):
				if str(sym(str(sid)).get("type", "")) == "recover":
					rc += 1
			met = rc >= 2
		"kpiMet": met = bool(res.get("kpiMet", false))
		"negClearedGe1": met = int(cnt.get("negClearedThisWeek", 0)) >= 1
		"evolvedThisWeek": met = (res.get("evolved", []) as Array).size() >= 1
		"examCardsGe2": met = int(state.get("exam_cards", 0)) >= 2
		"pointsGe50": met = int(state.get("points", 0)) >= 50
		"rosterLe20": met = (state.get("roster", []) as Array).size() <= 20
		"methodsGe2": met = (state.get("methods_equipped", []) as Array).size() >= 2
	var reward := int((meta().get("missions", {}) as Dictionary).get("reward", 15))
	if met:
		state.points = int(state.get("points", 0)) + reward
		res.banners.append({"id": "mission", "text": "督导任务达成:%s(积分 +%d)" % [str(cur.get("name", "")), reward]})
	else:
		res.banners.append({"id": "mission_fail", "text": "督导任务未达成:%s" % str(cur.get("name", ""))})
	state.mission_result = {"id": str(cur.get("id", "")), "met": met, "reward": reward if met else 0}
	state.mission_current = {}

## 重摇券:标记,下次 spin 结算前重洗盘
static func queue_reroll(state: Dictionary) -> bool:
	if int((state.get("consumables", {}) as Dictionary).get("rerollTicket", 0)) <= 0:
		return false
	state.consumables._pendingReroll = true
	return true

# ============ 周末屏(D-06/§2.5) ============
static func gate_options(state: Dictionary) -> Array:
	_load_all()
	var wg: Dictionary = meta().get("weekend_gate", {})
	if bool(state.get("examWeekend", false)):
		return [{"gate": "general", "name": "一般时间", "fxText": "压力 −10 体力 +10 心情 +2", "available": true}]
	var out: Array = []
	out.append({"gate": "general", "name": "一般时间", "fxText": "压力 −10 体力 +10 心情 +2", "available": true})
	var habits: Dictionary = state.get("habits", {})
	var habit_list: Array = []
	for sid in habits.keys():
		var rule: Dictionary = habit_rules().get(str(sid), {})
		if not rule.is_empty():
			habit_list.append({"sid": str(sid), "progress": int(habits[sid]), "need": int(rule.get("need", 3)), "kind": str(rule.get("kind", "")), "condText": str(rule.get("condText", ""))})
	out.append({"gate": "habit", "name": "习惯", "fxText": "推 +1 / 戒 −2(代价 心情 −3 压力 +3)", "available": not habit_list.is_empty(), "habits": habit_list})
	out.append({"gate": "event", "name": "随机事件", "fxText": "抽 1 张事件,结果未知", "available": not bool(state.get("event_gate_used", false))})
	var to_exam := _weeks_to_exam(state)
	out.append({"gate": "exam_prep", "name": "备考", "fxText": "考试牌 +1(代价 心情 −3)", "available": to_exam >= 0 and to_exam <= int(wg.get("examPrepWindow", 2))})
	return out

static func _weeks_to_exam(state: Dictionary) -> int:
	_load_all()
	var sd := semester_def(state)
	if sd.is_empty():
		return -1
	var week := int(state.get("week", 1))
	var exam: Dictionary = sd.get("exam", {})
	var best := -1
	var month: Dictionary = exam.get("month", {}) if exam.get("month") is Dictionary else {}
	if not month.is_empty():
		var d := int(month.get("afterWeek", 0)) - week + 1
		if d >= 0 and (best < 0 or d < best):
			best = d
	if (exam.get("final", {}) as Dictionary).is_empty() == false:
		var d2 := int(sd.get("weeks", 0)) - week + 1
		if d2 >= 0 and (best < 0 or d2 < best):
			best = d2
	return best

static func apply_gate_general(state: Dictionary) -> Dictionary:
	_load_all()
	var fx: Dictionary = meta().get("weekend_gate", {}).get("general", {}).get("stats", {})
	var stats: Dictionary = state.get("stats", {})
	var delta := {}
	for k in fx.keys():
		var dv := int(fx[k])
		stats[str(k)] = clamp_stat(int(stats.get(str(k), 0)) + dv)
		delta[str(k)] = dv
	return {"gate": "general", "statsDelta": delta}

static func apply_gate_habit(state: Dictionary, sid: String, action: String) -> Dictionary:
	_load_all()
	var hg: Dictionary = meta().get("habit_gate", {})
	var cost: Dictionary = hg.get("cost", {})
	var stats: Dictionary = state.get("stats", {})
	var delta := {}
	for k in cost.keys():
		var dv := int(cost[k])
		stats[str(k)] = clamp_stat(int(stats.get(str(k), 0)) + dv)
		delta[str(k)] = dv
	var habits: Dictionary = state.get("habits", {})
	var step := int(hg.get("push", 1)) if action == "push" else int(hg.get("quit", -2))
	var p := int(habits.get(sid, 0)) + step
	var out := {"gate": "habit", "sid": sid, "action": action, "statsDelta": delta, "resolved": ""}
	var rule: Dictionary = habit_rules().get(sid, {})
	if p >= int(rule.get("need", 3)):
		var to := str(rule.get("to", ""))
		if not to.is_empty():
			_replace_symbol(state, sid, to)
			out.resolved = "solidified" if str(rule.get("kind", "")) == "solidify" else "evolved"
			habits.erase(sid)
	elif p <= 0:
		habits.erase(sid)
		out.resolved = "reset"
		if str(rule.get("kind", "")) == "solidify":
			var cnt: Dictionary = state.get("counters", {})
			cnt.negCleared = int(cnt.get("negCleared", 0)) + 1
	else:
		habits[sid] = p
	return out

static func apply_gate_exam_prep(state: Dictionary) -> Dictionary:
	_load_all()
	var eg: Dictionary = meta().get("weekend_gate", {}).get("examPrep", {})
	var stats: Dictionary = state.get("stats", {})
	var delta := {}
	var cost: Dictionary = eg.get("cost", {})
	for k in cost.keys():
		var dv := int(cost[k])
		stats[str(k)] = clamp_stat(int(stats.get(str(k), 0)) + dv)
		delta[str(k)] = dv
	state.exam_cards = int(state.get("exam_cards", 0)) + int(eg.get("examCards", 1))
	return {"gate": "exam_prep", "statsDelta": delta, "cards": int(state.exam_cards)}

# ============ 事件层(§2.9,fx 六类白名单) ============
static func roll_event(state: Dictionary, rng: Callable) -> Dictionary:
	_load_all()
	var evs: Dictionary = _event_data.get("events", {})
	var order: Array = _event_data.get("order", [])
	var total_w := 0
	for eid in order:
		total_w += int(((evs.get(str(eid), {}) as Dictionary).get("w", 1)))
	if total_w <= 0:
		return {}
	var roll := int(float(rng.call()) * float(total_w)) % total_w
	var acc := 0
	for eid in order:
		var ev: Dictionary = evs.get(str(eid), {})
		acc += int(ev.get("w", 1))
		if roll < acc:
			return ev
	return {}

static func resolve_event(state: Dictionary, ev: Dictionary, opt_idx: int) -> Dictionary:
	var opts: Array = ev.get("options", [])
	if opt_idx < 0 or opt_idx >= opts.size():
		return {"ok": false, "reason": "opt_idx"}
	var opt: Dictionary = opts[opt_idx]
	var fx: Dictionary = opt.get("fx", {})
	var out := {"ok": true, "label": str(opt.get("label", "")), "fxText": str(opt.get("fxText", "")), "applied": []}
	if fx.has("add_symbol"):
		var sid := str(fx.add_symbol)
		state.roster.append(sid)
		out.applied.append("add:" + sid)
	if fx.has("remove_symbol"):
		apply_neg_clear(state, str(fx.remove_symbol))
		out.applied.append("remove:" + str(fx.remove_symbol))
	if fx.has("transform_symbol"):
		var tf: Dictionary = fx.transform_symbol
		_replace_symbol(state, str(tf.get("from", "")), str(tf.get("to", "")))
		out.applied.append("transform")
	if fx.has("add_consumable"):
		var ac: Dictionary = fx.add_consumable
		for k in ac.keys():
			state.consumables[str(k)] = int((state.get("consumables", {}) as Dictionary).get(str(k), 0)) + int(ac[k])
		out.applied.append("consumable")
	if fx.has("stats"):
		var sf: Dictionary = fx.stats
		var stats: Dictionary = state.get("stats", {})
		for k in sf.keys():
			stats[str(k)] = clamp_stat(int(stats.get(str(k), 0)) + int(sf[k]))
		out.applied.append("stats")
	if fx.has("add_method_progress"):
		var mid := str(fx.add_method_progress)
		var cnt: Dictionary = state.get("counters", {})
		if mid == "contest":
			cnt.contestEvents = int(cnt.get("contestEvents", 0)) + 1
		elif mid == "kewai":
			cnt.morningPlaced = int(cnt.get("morningPlaced", 0)) + 1
		out.applied.append("progress:" + mid)
	_check_method_unlocks(state, {})
	return out

# ============ 商店(§2.5) ============
static func shop_offer(state: Dictionary, rng: Callable) -> Array:
	_load_all()
	var pool: Dictionary = (_sym_data.get("shop_pool", {}) as Dictionary).get("weights", {})
	var bag: Array = []
	for sid in pool.keys():
		var w := int(pool[sid])
		for i in w:
			bag.append(str(sid))
	var picked: Array = []
	for i in 3:
		if bag.is_empty():
			break
		var j := int(float(rng.call()) * float(bag.size())) % bag.size()
		var pick := str(bag[j])
		picked.append(pick)
		bag = bag.filter(func(x): return x != pick)
	state.shop_offer = picked
	return picked

static func shop_pick(state: Dictionary, sid: String) -> bool:
	var offer: Array = state.get("shop_offer", [])
	if not offer.has(sid):
		return false
	if (state.get("roster", []) as Array).size() >= int(meta().get("start", {}).get("rosterCap", 25)):
		return false
	state.roster.append(sid)
	offer.erase(sid)
	state.shop_offer = offer
	return true

static func shop_skip(state: Dictionary) -> void:
	state.shop_offer = []

static func shop_reroll(state: Dictionary, rng: Callable) -> bool:
	var price := int(meta().get("shop", {}).get("rerollPrice", 10))
	if int(state.get("points", 0)) < price:
		return false
	state.points = int(state.get("points", 0)) - price
	shop_offer(state, rng)
	return true

static func shop_remove(state: Dictionary, sid: String) -> bool:
	var price := int(meta().get("shop", {}).get("removePrice", 15))
	if int(state.get("points", 0)) < price:
		return false
	var roster: Array = state.get("roster", [])
	if not roster.has(sid):
		return false
	state.points = int(state.get("points", 0)) - price
	roster.erase(sid)
	return true

static func shop_buy_consumable(state: Dictionary, cid: String) -> bool:
	_load_all()
	var cons: Dictionary = (meta().get("shop", {}) as Dictionary).get("consumables", {}).get(cid, {})
	if (cons as Dictionary).is_empty():
		return false
	var price := int(cons.get("price", 0))
	if int(state.get("points", 0)) < price:
		return false
	state.points = int(state.get("points", 0)) - price
	state.consumables[str(cid)] = int((state.get("consumables", {}) as Dictionary).get(str(cid), 0)) + 1
	return true

# ============ 日历推进 ============
static func _advance_calendar(state: Dictionary, res: Dictionary) -> void:
	_load_all()
	if bool(state.get("game_over", false)):
		return
	var sd := semester_def(state)
	if sd.is_empty():
		state.game_over = true
		state.game_over_reason = "slice_complete"
		state.phase = "game_over"
		return
	var week := int(state.get("week", 1))
	var exam: Dictionary = sd.get("exam", {})
	var month: Dictionary = exam.get("month", {}) if exam.get("month") is Dictionary else {}
	var final: Dictionary = exam.get("final", {}) if exam.get("final") is Dictionary else {}
	# 学段爬坡:新学期第 1 摇前加课程符号(§2.2)
	var addc: Dictionary = sd.get("addCourse", {}) if sd.get("addCourse") is Dictionary else {}
	if week == 1 and bool(state.get("_retakeFlag", false)):
		state._retakeFlag = false  # 重读:不重拍目标快照
	elif week == 1:
		snapshot_exam_targets(state)
	if week == 1 and int(state.get("semester_idx", 0)) > 0:
		for sid in addc.keys():
			for i in int(addc[sid]):
				state.roster.append(str(sid))
		if not addc.is_empty():
			res.banners.append({"id": "new_course", "text": "新课程加入阵容:%s" % _add_course_text(addc)})
	# 选科(senior_y2s1 第 1 周前挂起,§4.3)
	var sid_now: String = str((meta().get("slice_semesters", [])[int(state.get("semester_idx", 0))]) if int(state.get("semester_idx", 0)) < (meta().get("slice_semesters", []) as Array).size() else "")
	if week == 1 and sid_now == str(meta().get("trackChooseAt", "##")) and (state.get("trackSubjects", []) as Array).is_empty():
		state.pendingTrackChoose = true
	# 多考试类型:month/final/zhongkao/gaokao 按各自 afterWeek 触发
	for etype in ["gaokao", "zhongkao", "final", "month"]:
		var ed2: Dictionary = exam.get(etype, {}) if exam.get(etype) is Dictionary else {}
		if not (ed2 as Dictionary).is_empty() and week == int(ed2.get("afterWeek", -1)):
			state.pending_exam = etype
			state.phase = "exam"
			return
	state.week = week + 1
	state.phase = "weekend"
	state.event_gate_used = false

static func _add_course_text(addc: Dictionary) -> String:
	var parts: Array = []
	for sid in addc.keys():
		parts.append("%s×%d" % [str(sym(str(sid)).get("name", sid)), int(addc[sid])])
	return "、".join(parts)

## 普通周末屏处理完→下一摇或进考试(考试周跳过周末屏)
static func finish_weekend(state: Dictionary) -> void:
	if str(state.get("pending_exam", "")) != "":
		state.phase = "exam"
	else:
		state.phase = "week"

# ============ 考试局(§2.6 最小版) ============
static func start_exam(state: Dictionary, rng: Callable) -> Dictionary:
	_load_all()
	var etype := str(state.get("pending_exam", "final"))
	var sd := semester_def(state)
	var ed: Dictionary = (sd.get("exam", {}) as Dictionary).get(etype, {})
	var ex: Dictionary = (_exam_data.get("exams", {}) as Dictionary).get(etype, {})
	var subjects: Array = []
	if str(ed.get("subjects", "")) == "track":
		subjects = ["chinese", "math", "english"] + (state.get("trackSubjects", []) as Array)
	else:
		subjects = (ed.get("subjects", []) as Array).duplicate()
	var boss_id := _pick_boss(state, etype, sd.get("bossPool", []), rng)
	var exam := {
		"type": etype, "name": str(ex.get("name", etype)), "icon": str(ex.get("icon", "")),
		"rounds": int(ed.get("rounds", 1)), "round": 0,
		"subjects": subjects,
		"targets": {}, "examAcc": {},
		"boss": (meta().get("exam", {}) as Dictionary).get("bossRules", {}).get(boss_id, {}),
		"bossId": boss_id, "hand": [], "placed": {}, "finished": false, "passed": false,
	}
	var mult_key := str(ex.get("multKey", etype))
	for sub in subjects:
		exam.targets[str(sub)] = exam_target(state, mult_key, str(sub))
		exam.examAcc[str(sub)] = 0
	state.exam = exam
	var cntx: Dictionary = state.get("counters", {})
	cntx.examsTaken = int(cntx.get("examsTaken", 0)) + 1
	state.pending_exam = ""
	_start_exam_round(state, rng)
	return exam

static func _pick_boss(state: Dictionary, etype: String, _pool: Array, rng: Callable) -> String:
	_load_all()
	var rules: Dictionary = (_exam_data.get("bossRules", {}) as Dictionary)
	var avail: Array = []
	for bid in rules.keys():
		var pools: Array = (rules[str(bid)] as Dictionary).get("pool", [])
		if pools.has(etype):
			avail.append(str(bid))
	if avail.is_empty():
		return "exam_nerves"
	var idx := int(float(rng.call()) * float(avail.size())) % avail.size()
	return avail[idx]

## 考试目标分(§2.6 + V16-1 修):学期初快照均产×倍率,取 5 的倍数。
## 动态定标原公式(近 N 轮实时的)在方法加成后目标追涨→成长死亡螺旋(V16-1 sim smart 留级 89% 实证),
## 改为学期开始时快照(examTargetBase),期末考兑现成长;留级重读沿用同快照(KPI 不变,目标同稳)。
static func snapshot_exam_targets(state: Dictionary) -> void:
	var base: Dictionary = state.get("examTargetBase", {})
	for sub in ["chinese", "math", "english", "physics", "chemistry", "biology", "politics", "history", "geography"]:
		base[str(sub)] = _recent_subject_avg(state, str(sub))
	state.examTargetBase = base

static func _recent_subject_avg(state: Dictionary, subject: String) -> int:
	_load_all()
	var tf: Dictionary = (meta().get("exam", {}) as Dictionary).get("targetFormula", {})
	var weeks := 8
	var wl: Array = state.get("week_log", [])
	var sum := 0
	var n := 0
	for i in range(wl.size() - 1, -1, -1):
		var row: Dictionary = wl[i]
		if bool(row.get("inExam", false)):
			continue
		var by: Dictionary = row.get("rawBySub", {}) if (row.get("rawBySub", {}) as Dictionary).is_empty() == false else row.get("expBySub", {})
		if by.has(subject):
			sum += int(by[subject])
			n += 1
		if n >= weeks:
			break
	if n == 0:
		return 5
	return maxi(5, int(round(float(sum) / float(n))))

static func exam_target(state: Dictionary, etype: String, subject: String) -> int:
	_load_all()
	var tf: Dictionary = (meta().get("exam", {}) as Dictionary).get("targetFormula", {}).get(etype, {})
	var mult := float(tf.get("mult", 1.0))
	var base: Dictionary = state.get("examTargetBase", {})
	var avg := float(int(base.get(subject, 0)))
	if avg <= 0.0:
		avg = float(_recent_subject_avg(state, subject))
	var raw := avg * mult
	var t := int(round(raw / 5.0)) * 5
	return maxi(t, 5)

static func _start_exam_round(state: Dictionary, rng: Callable) -> void:
	_load_all()
	var exam: Dictionary = state.get("exam", {})
	var boss0: Dictionary = exam.get("boss", {})
	var stats0: Dictionary = state.get("stats", {})
	if str(boss0.get("apply", "")) == "staminaDrain":
		stats0.stamina = clamp_stat(int(stats0.get("stamina", 0)) - 5)
	if str(boss0.get("apply", "")) == "moodSwing":
		var swing := 10 if float(rng.call()) < 0.5 else -10
		stats0.mood = clamp_stat(int(stats0.get("mood", 0)) + swing)
	if str(boss0.get("apply", "")) == "gkMarathon":
		stats0.stress = clamp_stat(int(stats0.get("stress", 0)) + 5)
	var cards_per := int((meta().get("exam", {}) as Dictionary).get("cardsPerRound", 2))
	shuffle_board(state, rng)
	var card_pool: Array = (_exam_data.get("cards", {}) as Dictionary).keys()
	var hand: Array = exam.get("hand", [])
	while int(state.get("exam_cards", 0)) > 0:
		state.exam_cards = int(state.exam_cards) - 1
		hand.append(str(card_pool[int(float(rng.call()) * float(card_pool.size())) % card_pool.size()]))
	while hand.size() < cards_per:
		hand.append(str(card_pool[int(float(rng.call()) * float(card_pool.size())) % card_pool.size()]))
	while hand.size() > cards_per + 2:
		hand.pop_front()
	exam.hand = hand
	exam.placed = {}

## 放考试牌(玩家决策点):即时型牌立即生效且不占格;占位型上盘
static func exam_place_card(state: Dictionary, card_id: String, cell_idx: int) -> bool:
	var exam: Dictionary = state.get("exam", {})
	var hand: Array = exam.get("hand", [])
	if not hand.has(card_id):
		return false
	var board: Array = state.get("board", [])
	if cell_idx < 0 or cell_idx >= board.size():
		return false
	var cdef: Dictionary = (_exam_data.get("cards", {}) as Dictionary).get(str(card_id), {})
	var fx: Dictionary = cdef.get("fx", {})
	var stats: Dictionary = state.get("stats", {})
	var boss_apply := str((exam.get("boss", {}) as Dictionary).get("apply", ""))
	var cost_mult := 2 if boss_apply == "cardCostX2" else 1
	# 跳过:清除该格符号(变空格)+体力(优先判定,fx 含 stats+clearCell 双键)
	if (fx as Dictionary).has("clearCell"):
		var sv: Dictionary = fx.stats
		for k in sv.keys():
			stats[str(k)] = clamp_stat(int(stats.get(str(k), 0)) + int(sv[k]) * cost_mult)
		board[cell_idx] = ""
		hand.erase(card_id)
		exam.hand = hand
		return true
	# 即时型:纯 stats 牌(深呼吸/送水)立即生效不占格
	if (fx as Dictionary).has("stats") and not (fx as Dictionary).has("adjExamSubjectMult"):
		var sf: Dictionary = fx.stats
		for k in sf.keys():
			stats[str(k)] = clamp_stat(int(stats.get(str(k), 0)) + int(sf[k]))
		hand.erase(card_id)
		exam.hand = hand
		return true
	if str(board[cell_idx]) != "":
		return false
	# 占位型:体力代价入账(理综消耗 ×2)
	var sv2: Dictionary = fx.get("stats", {})
	for k in sv2.keys():
		stats[str(k)] = clamp_stat(int(stats.get(str(k), 0)) + int(sv2[k]) * cost_mult)
	board[cell_idx] = "card_" + str(card_id)
	hand.erase(card_id)
	exam.hand = hand
	var placed: Dictionary = exam.get("placed", {})
	placed[cell_idx] = str(card_id)
	exam.placed = placed
	return true

## 考试轮摇:只结考试科目格;其余符号照常洗位、行为照常作用但不产知识(§2.6)
static func exam_spin(state: Dictionary, rng: Callable) -> Dictionary:
	_load_all()
	var exam: Dictionary = state.get("exam", {})
	var subjects: Array = exam.get("subjects", [])
	var stats: Dictionary = state.get("stats", {})
	var board: Array = state.get("board", [])
	var equipped: Array = state.get("methods_equipped", [])
	var boss: Dictionary = exam.get("boss", {})
	var boss_apply := str(boss.get("apply", ""))
	var res: Dictionary = {"cells": [], "expBySub": {}, "roundTotal": 0, "banners": [], "checkRetrigger": 0}
	# 考试牌:即时型(深呼吸/送水:stats;跳过:清格+体力)+占位型(审题/冲刺/蒙题/检查/深度审题)
	var mult_cells: Dictionary = {}
	var bonus_cells: Dictionary = {}
	var weak_cells: Dictionary = {}
	var has_check := false
	var placed: Dictionary = exam.get("placed", {})
	for cidx in placed.keys():
		var cid := str(placed[cidx])
		var cdef: Dictionary = (_exam_data.get("cards", {}) as Dictionary).get(cid, {})
		var fx: Dictionary = cdef.get("fx", {})
		if (fx as Dictionary).has("stats"):
			var sf: Dictionary = fx.stats
			for k in sf.keys():
				stats[str(k)] = clamp_stat(int(stats.get(str(k), 0)) + int(sf[k]))
		if (fx as Dictionary).has("adjExamSubjectMult"):
			for nidx in neighbors(int(cidx)):
				var nid := str(board[nidx])
				if not nid.is_empty() and is_course(nid) and subjects.has(cell_subject(nid)):
					mult_cells[int(nidx)] = int(fx.adjExamSubjectMult)
		if (fx as Dictionary).has("adjExamSubject") and boss_apply != "reviewCardsOff":
			for nidx in neighbors(int(cidx)):
				var nid2 := str(board[nidx])
				if not nid2.is_empty() and is_course(nid2) and subjects.has(cell_subject(nid2)):
					bonus_cells[int(nidx)] = int(fx.adjExamSubject)
		if (fx as Dictionary).has("retriggerTopCell"):
			has_check = true
		if (fx as Dictionary).has("adjWeakSubject"):
			for nidx in neighbors(int(cidx)):
				var nid3 := str(board[nidx])
				if not nid3.is_empty() and is_course(nid3) and subjects.has(cell_subject(nid3)):
					var wsub := str(cell_subject(nid3))
					if int(exam.examAcc.get(wsub, 0)) < int(exam.targets.get(wsub, 0)):
						weak_cells[int(nidx)] = int(fx.adjWeakSubject)
	var gains: Array = []
	gains.resize(25)
	for i in 25:
		gains[i] = {}
	# 第一遍:考试科目格基础+乘区
	for i in 25:
		var sid := str(board[i])
		if sid.is_empty() or sid.begins_with("card_"):
			continue
		var info := sym(sid)
		if str(info.get("type", "")) != "course":
			continue
		var exp_fx: Dictionary = info.get("fx", {}).get("exp", {})
		var g: Dictionary = {}
		var any_sub := false
		for sub in exp_fx.keys():
			if subjects.has(str(sub)):
				any_sub = true
		if not any_sub:
			continue
		if str(cell_subject(sid)) == "multi":
			continue  # 自习课非考试科目:考试轮不产知识(§2.6 只摇考试科目格)
		var v := 0
		for sub in exp_fx.keys():
			if subjects.has(str(sub)):
				v += int(exp_fx[sub])
		# Boss 数值面
		var cell_sub := str(cell_subject(sid))
		if boss_apply == "stemMinus" and (cell_sub == "physics" or cell_sub == "chemistry"):
			v -= 2
		if boss_apply == "zkPressure" and int(stats.get("stress", 0)) > 60:
			v -= 2
		var track_no_adj := boss_apply == "trackNoAdj" and (state.get("trackSubjects", []) as Array).has(cell_sub)
		var mults: Array = []
		for nidx in neighbors(i):
			var nid3 := str(board[nidx])
			if nid3 == "nightgrind" or nid3 == "grind_addict":
				if not mults.has(2):
					mults.append(2)
		# 方法乘区(calm_mult/subject_mult/exam_subject_mult/symbol_mult)
		for mid in equipped:
			var meff: Dictionary = method_def(str(mid)).get("effect", {})
			if str(meff.get("kind", "")) == "exam_subject_mult" and str(meff.get("subject", "")) == str(cell_subject(sid)):
				mults.append(int(meff.get("mult", 2)))
		if mult_cells.has(i) and not mults.has(int(mult_cells[i])):
			mults.append(int(mult_cells[i]))
		while mults.size() > 3:
			mults.pop_back()
		for m in mults:
			v = v * int(m)
		if bonus_cells.has(i) and not track_no_adj:
			v += int(bonus_cells[i])
		if weak_cells.has(i) and not track_no_adj:
			v += int(weak_cells[i])
		for mid in equipped:
			var meff2: Dictionary = method_def(str(mid)).get("effect", {})
			if str(meff2.get("kind", "")) == "exam_cell_flat":
				v += int(meff2.get("flat", 3))
		g[str(cell_subject(sid))] = v
		gains[i] = g
	# 第二遍:行为/负向邻接(作用于考试科格)
	for i in 25:
		var sid2 := str(board[i])
		if sid2.is_empty() or sid2.begins_with("card_"):
			continue
		var info2 := sym(sid2)
		var stype2 := str(info2.get("type", ""))
		if stype2 != "behavior" and stype2 != "negative":
			continue
		# Boss 考场紧张:压力>70 时行为符号 50% 触发(rng 注入)
		if stype2 == "behavior" and boss_apply == "behaviorHalfOnStress70" and int(stats.get("stress", 0)) > 70:
			if float(rng.call()) < 0.5:
				res.banners.append({"id": "boss_behavior_skip", "text": "考场紧张:%s 没发挥出来" % str(info2.get("name", sid2))})
				continue
		# Boss 记忆测试:晨读/阅读不触发
		if boss_apply == "memoryOff" and (sid2 == "morning" or sid2 == "morning_star" or sid2 == "reading"):
			continue
		var fx2: Dictionary = info2.get("fx", {})
		var adj_all := int(fx2.get("adjCourse", 0))
		if boss_apply == "negativeAlways" and stype2 == "negative":
			adj_all *= 2
		var adj_subj: Dictionary = fx2.get("adjSubject", {})
		if boss_apply == "trackNoAdj":
			var trk: Array = state.get("trackSubjects", [])
			for tsub in trk:
				adj_subj.erase(str(tsub))
		if adj_all == 0 and (adj_subj as Dictionary).is_empty():
			continue
		for nidx in neighbors(i):
			var nid4 := str(board[nidx])
			if nid4.is_empty() or not is_course(nid4):
				continue
			var sub := str(cell_subject(nid4))
			if not subjects.has(sub):
				continue
			var bonus := adj_all
			if (adj_subj as Dictionary).has(sub):
				bonus = int(adj_subj[sub])
			elif adj_all == 0:
				continue
			gains[nidx][sub] = int(gains[nidx].get(sub, 0)) + bonus
	# 行为代价照常(考试轮)
	for i in 25:
		var sid5 := str(board[i])
		if sid5.is_empty() or sid5.begins_with("card_"):
			continue
		var info5 := sym(sid5)
		if str(info5.get("type", "")) != "behavior":
			continue
		var cost: Dictionary = info5.get("cost", {})
		for k in cost.keys():
			var dv := int(cost[k])
			if dv == 0:
				continue
			stats[str(k)] = clamp_stat(int(stats.get(str(k), 0)) + dv)
	# 汇总
	for i in 25:
		var g3: Dictionary = gains[i]
		if (g3 as Dictionary).is_empty():
			continue
		for sub in g3.keys():
			var v3 := int(g3[sub])
			if v3 == 0:
				continue
			state.knowledge[str(sub)] = int((state.get("knowledge", {}) as Dictionary).get(str(sub), 0)) + v3
			res.expBySub[str(sub)] = int(res.expBySub.get(str(sub), 0)) + v3
			res.roundTotal += v3
			exam.examAcc[str(sub)] = int(exam.examAcc.get(str(sub), 0)) + v3
		if str(board[i]) != "":
			res.cells.append({"idx": i, "sid": str(board[i]), "gains": (g3 as Dictionary).duplicate()})
	# 检查牌:重触发本次最高格
	if has_check and res.roundTotal > 0:
		var best_i := -1
		var best_v := 0
		for c in res.cells:
			var cv := 0
			for sub in (c.get("gains", {}) as Dictionary).keys():
				cv += int(c.gains[sub])
			if cv > best_v:
				best_v = cv
				best_i = int(c.idx)
		if best_i >= 0:
			var sub2 := str(cell_subject(str(board[best_i])))
			if sub2 != "" and sub2 != "multi":
				state.knowledge[sub2] = int(state.knowledge.get(sub2, 0)) + best_v
				res.expBySub[sub2] = int(res.expBySub.get(sub2, 0)) + best_v
				res.roundTotal += best_v
				exam.examAcc[sub2] = int(exam.examAcc.get(sub2, 0)) + best_v
				res.checkRetrigger = best_v
				res.banners.append({"id": "check", "text": "检查:重触发 +%d" % best_v})
	# 周流水(考试轮标记 inExam,不进 KPI/目标分样本)
	var wl: Array = state.get("week_log", [])
	wl.append({"week": int(state.get("week", 0)), "totalExp": int(res.roundTotal), "inExam": true, "expBySub": (res.expBySub as Dictionary).duplicate()})
	while wl.size() > 8:
		wl.pop_front()
	# 轮推进
	exam.round = int(exam.get("round", 0)) + 1
	for i in board.size():
		if str(board[i]).begins_with("card_"):
			board[i] = ""
	exam.placed = {}
	var cnt: Dictionary = state.get("counters", {})
	cnt.weeksPlayed = int(cnt.get("weeksPlayed", 0)) + 1
	if int(exam.round) >= int(exam.get("rounds", 1)):
		exam.finished = true
		_finish_exam(state)
	else:
		_start_exam_round(state, rng)
	state.last_exam_spin = res
	return res

static func _finish_exam(state: Dictionary) -> void:
	var exam: Dictionary = state.get("exam", {})
	var passed := true
	for sub in (exam.get("targets", {}) as Dictionary).keys():
		if int(exam.examAcc.get(str(sub), 0)) < int(exam.targets[str(sub)]):
			passed = false
	exam.passed = passed
	var cnt: Dictionary = state.get("counters", {})
	if str(exam.get("type", "")) == "month":
		if passed:
			cnt.examPassMonth = int(cnt.get("examPassMonth", 0)) + 1
		else:
			cnt.examFailMonth = int(cnt.get("examFailMonth", 0)) + 1
	else:
		if passed:
			cnt.examPassFinal = int(cnt.get("examPassFinal", 0)) + 1
		else:
			cnt.examFailFinal = int(cnt.get("examFailFinal", 0)) + 1
	if str(exam.get("type", "")) == "gaokao" and passed:
		cnt.gaokaoPass = int(cnt.get("gaokaoPass", 0)) + 1
	state.phase = "exam_result"

## 考完:过→考后精简周末屏;期末不过→留级重读;中考/高考不过→复读学年,复读再败→肄业线(D-11);月考不过→压力 +5
static func exam_next(state: Dictionary) -> Dictionary:
	var exam: Dictionary = state.get("exam", {})
	var etype := str(exam.get("type", "final"))
	var out := {"passed": bool(exam.get("passed", false)), "action": "", "text": ""}
	if bool(exam.get("passed", true)):
		out.action = "exam_weekend"
		out.text = "%s通过!" % str(exam.get("name", ""))
		state.examWeekend = true
		# 章末大商店(§4.4):期末通过 → 免费删 1 标记
		if etype == "final":
			state.endSemesterShop = true
		state.exam = {}
		state.phase = "weekend"
	else:
		var stats: Dictionary = state.get("stats", {})
		var cnt: Dictionary = state.get("counters", {})
		if etype == "zhongkao" or etype == "gaokao":
			# 复读学年:回该学年首学期;复读再败→肄业线
			var ids: Array = meta().get("slice_semesters", [])
			var ystart := 4 if etype == "zhongkao" else 10  # junior_y3s1=4 / senior_y3s1=10
			var retry_key := "zhongkaoRetakes" if etype == "zhongkao" else "gaokaoRetakes"
			cnt[retry_key] = int(cnt.get(retry_key, 0)) + 1
			stats.stress = clamp_stat(int(stats.get("stress", 0)) + 10)
			if int(cnt[retry_key]) >= 2:
				state.game_over = true
				state.game_over_reason = "dropout"
				state.phase = "game_over"
				out.action = "dropout"
				out.text = "%s复读再败:肄业线" % str(exam.get("name", ""))
			else:
				state.semester_idx = ystart
				state.week = 1
				state._retakeFlag = true
				out.action = "retake_year"
				out.text = "%s不过:复读%s" % [str(exam.get("name", "")), str(semester_def(state).get("name", ""))]
			state.exam = {}
			state.phase = "week" if out.action == "retake_year" else "game_over"
			state.event_gate_used = false
			return out
		if etype == "final":
			var retry: Dictionary = (meta().get("retry", {}) as Dictionary).get("finalFail", {})
			stats.stress = clamp_stat(int(stats.get("stress", 0)) + int(retry.get("stress", 10)))
			cnt.retakes = int(cnt.get("retakes", 0)) + 1
			state.week = 1
			out.action = "retake"
			out.text = "期末不过,留级重读 %s" % str(semester_def(state).get("name", ""))
			state.exam = {}
			state.phase = "week"  # 留级立即重开,精简周末屏取消
			state.event_gate_used = false
			state._retakeFlag = true  # 重读沿用学期初目标快照
		else:
			stats.stress = clamp_stat(int(stats.get("stress", 0)) + 5)
			out.action = "exam_weekend"
			out.text = "月考未达标:压力 +5"
			state.examWeekend = true
			state.exam = {}
			state.phase = "weekend"
	return out

## 考后精简周末屏结束:推进日历(week+1 或升学期)
static func exam_weekend_done(state: Dictionary) -> void:
	_load_all()
	state.examWeekend = false
	if bool(state.get("game_over", false)):
		return
	var sd := semester_def(state)
	if sd.is_empty():
		state.game_over = true
		state.game_over_reason = "slice_complete"
		state.phase = "game_over"
		return
	var week := int(state.get("week", 1))
	if week >= int(sd.get("weeks", 0)):
		state.semester_idx = int(state.get("semester_idx", 0)) + 1
		state.week = 1
		if semester_def(state).is_empty():
			state.game_over = true
			state.game_over_reason = "slice_complete"
			state.phase = "game_over"
			return
		state.phase = "week"
	else:
		state.week = week + 1
		state.phase = "week"
	state.pending_exam = ""
	state.event_gate_used = false

# ============ sim 钩子:整局自动跑(策略可注入) ============
## strategy: Callable(state, phase_ctx) -> Dictionary 可选注入;缺省=random。
## 返回 {decisions, weeks, done}
static func play_slice(state: Dictionary, rng: Callable, strategy := Callable(), max_turns := 400) -> Dictionary:
	var decisions := 0
	var turns := 0
	while not bool(state.get("game_over", false)) and turns < max_turns:
		turns += 1
		var phase := str(state.get("phase", "week"))
		match phase:
			"week":
				spin_week(state, rng)
				# 事件 30%(≤1/周)
				var rate := float((meta().get("weekend_gate", {}) as Dictionary).get("eventRate", 0.30))
				if rng.call() < rate:
					state.event_gate_used = true
					var ev := roll_event(state, rng)
					if not ev.is_empty():
						var opts: Array = ev.get("options", [])
						var oi := int(float(rng.call()) * float(opts.size())) % opts.size()
						if strategy.is_valid():
							oi = _strategy_event(strategy, state, ev)
						resolve_event(state, ev, oi)
						decisions += 1
			"weekend":
				var gates := gate_options(state)
				var avail: Array = []
				for o in gates:
					if bool(o.get("available", false)):
						avail.append(o)
				if avail.is_empty():
					apply_gate_general(state)
				else:
					var gi := int(float(rng.call()) * float(avail.size())) % avail.size()
					if strategy.is_valid():
						gi = _strategy_gate(strategy, state, avail)
					var pick: Dictionary = avail[gi]
					var gate := str(pick.get("gate", "general"))
					if gate == "habit":
						var hl: Array = pick.get("habits", [])
						var h: Dictionary = hl[int(float(rng.call()) * float(hl.size())) % hl.size()]
						var act := "quit" if str(h.get("kind", "")) == "solidify" else "push"
						apply_gate_habit(state, str(h.get("sid", "")), act)
					elif gate == "event":
						state.event_gate_used = true
						var ev2 := roll_event(state, rng)
						if not ev2.is_empty():
							var o2: Array = ev2.get("options", [])
							resolve_event(state, ev2, int(float(rng.call()) * float(o2.size())) % o2.size())
					elif gate == "exam_prep":
						apply_gate_exam_prep(state)
					else:
						apply_gate_general(state)
				decisions += 1
				# 商店
				shop_offer(state, rng)
				var si := int(float(rng.call()) * float(state.shop_offer.size() + 1))  # +1=跳过
				if strategy.is_valid():
					si = _strategy_shop(strategy, state)
				if si < state.shop_offer.size():
					var sid := str(state.shop_offer[si])
					if shop_pick(state, sid):
						decisions += 1
				else:
					shop_skip(state)
				if bool(state.get("examWeekend", false)):
					exam_weekend_done(state)
				else:
					finish_weekend(state)
			"exam":
				if (state.get("exam", {}) as Dictionary).is_empty():
					start_exam(state, rng)
				var exam: Dictionary = state.get("exam", {})
				if not bool(exam.get("finished", false)):
					# 放牌决策:每张手牌放第一个空格(random);strategy 可覆盖
					var hand: Array = exam.get("hand", [])
					var cards: Array = hand.duplicate()
					for cid in cards:
						var cell := _first_empty(state)
						if strategy.is_valid():
							cell = _strategy_card(strategy, state, str(cid))
						if cell >= 0:
							exam_place_card(state, str(cid), cell)
							decisions += 1
					exam_spin(state, rng)
			"exam_result":
				exam_next(state)
				decisions += 1
			_:
				break
	return {"decisions": decisions, "turns": turns, "done": bool(state.get("game_over", false)) or str(state.get("game_over_reason", "")) == "slice_complete", "state": state}

static func _first_empty(state: Dictionary) -> int:
	var board: Array = state.get("board", [])
	for i in board.size():
		if str(board[i]) == "":
			return i
	return -1

static func _strategy_event(_strategy: Callable, _state: Dictionary, _ev: Dictionary) -> int:
	return 0

static func _strategy_gate(_strategy: Callable, _state: Dictionary, _avail: Array) -> int:
	return 0

static func _strategy_shop(_strategy: Callable, _state: Dictionary) -> int:
	return 0

static func _strategy_card(_strategy: Callable, _state: Dictionary, _cid: String) -> int:
	return _first_empty(_state)
