extends RefCounted
## FmrParity — web/tools/sim.js + sim_v9.js 驱动的 1:1 移植
## 用途：T2 同 seed 对照验收（Node `playLife(seed, policy)` vs GDScript `play_life(seed, policy)`）。
## 与 oracle 的 rng 消耗顺序逐调用对齐：改任何一处都可能破坏 parity。

const RngScript := preload("res://scripts/rng.gd")

const DAILY_PICK_SCORE := {"listen": 10.0, "homework": 9.0, "notes": 8.0, "morning": 8.0, "handup": 6.0, "sleep": 5.0, "roughhouse": 0.0, "daydream": 0.0, "chatBeh": 0.0}
const EXAM_PICK_SCORE := {"review": 9.0, "check": 8.0, "focus": 10.0, "guess": 0.0, "nervous": 0.0, "skip": 0.0}
const BAD_DAILY := ["daydream", "roughhouse", "chatBeh"]
const BAD_EXAM := ["skip", "guess", "nervous"]
const TRACK_SMART := ["physics", "chemistry", "biology"]
const TRACK_POOL3 := [
	["physics", "chemistry", "biology"], ["physics", "chemistry", "geography"], ["history", "politics", "geography"],
	["physics", "biology", "politics"], ["history", "geography", "chemistry"],
]

var F  # FmrEngine 实例


func _init(engine) -> void:
	F = engine


static func _or0(v) -> float:
	return v if (v != null and v) else 0.0


func pick(arr: Array, rng: Callable):
	return arr[int(floor(rng.call() * float(arr.size())))]


func pool_of(state: Dictionary) -> Array:
	return F.pool_of(state)


# ============ 错题本/订正贴移除策略 ============
func use_removals_smart(state: Dictionary, rng: Callable) -> void:
	var order: Array = BAD_EXAM if state.phase == "exam" else BAD_DAILY
	var guard := 0
	while guard < 10:
		guard += 1
		var pool := pool_of(state)
		var target = null
		for id in order:
			for c in pool:
				if c.id == id:
					target = c
					break
			if target != null:
				break
		if target == null:
			break
		var mset: Dictionary = F.get_methods(state)
		if not state.usedClearing and mset.has("cuotiben"):
			var r: Dictionary = F.use_method_clear(state, target.uid, rng)
			if r.ok:
				continue
		if float(state.consumables.sticker) > 0.0:
			var r: Dictionary = F.use_sticker(state, target.uid)
			if r.ok:
				continue
		break


func use_removals_random(state: Dictionary, rng: Callable) -> void:
	var order: Array = BAD_EXAM if state.phase == "exam" else BAD_DAILY
	var pool: Array = []
	for c in pool_of(state):
		if order.has(c.id):
			pool.append(c)
	if pool.is_empty():
		return
	if rng.call() > 0.5:
		return
	var target = pick(pool, rng)
	var mset: Dictionary = F.get_methods(state)
	if not state.usedClearing and mset.has("cuotiben"):
		if F.use_method_clear(state, target.uid, rng).ok:
			return
	if float(state.consumables.sticker) > 0.0:
		F.use_sticker(state, target.uid)


# ============ 商店策略 ============
func auto_place_stash(state: Dictionary) -> void:
	var stash: Array = (state.get("bagStash") if state.get("bagStash") is Array else []).duplicate()
	for id in stash:
		var size: Dictionary = F.bag_size(state)
		var done := false
		var y := int(size.h) - 1 # V12 B20：贴底优先（与 sim.js autoPlaceStash 同步——触出口行才激活）
		while y >= 0 and not done:
			var x := 0
			while x < int(size.w) and not done:
				for rot in [0, 1]:
					if F.can_place_bag(state, id, float(x), float(y), rot):
						F.place_bag_item(state, id, float(x), float(y), rot)
						var new_stash: Array = []
						for z in state.bagStash:
							if z != id:
								new_stash.append(z)
						state.bagStash = new_stash
						done = true
						break
				x += 1
			y -= 1


func shop_smart(state: Dictionary, _rng: Callable) -> void:
	for id in ["bag1", "bag2"]:
		var lv := float(id.substr(3))
		if float(state.bag.level) < lv and float(state.sp) >= float(F.ITEMS[id].price):
			F.buy_item(state, id)
	for id in ["bookset", "gym", "bagpack", "hobbyact"]: # V12 B20：与 sim.js shopSmart 同步
		var size: Dictionary = F.bag_size(state)
		var stash: Array = state.get("bagStash") if state.get("bagStash") is Array else []
		if float(state.bag.placed.size()) + float(stash.size()) >= size.w * size.h:
			break
		var has_placed := false
		for p in state.bag.placed:
			if p.id == id:
				has_placed = true
				break
		if not has_placed and not stash.has(id) and float(state.sp) >= float(F.BAG_EQUIPS[id].price):
			F.buy_item(state, id)
	auto_place_stash(state)
	if not state.springTripUsed and float(state.sp) >= float(F.ITEMS.spring.price) + 40.0:
		F.buy_item(state, "spring")
	if float(state.sp) >= float(F.ITEMS.xueba.price):
		F.buy_item(state, "xueba")
	if float(state.consumables.sticker) < 1.0 and float(state.sp) >= 25.0:
		F.buy_item(state, "sticker")
	if float(state.energyRounds) == 0.0 and float(state.sp) >= 20.0:
		F.buy_item(state, "energy")


func shop_random(state: Dictionary, rng: Callable) -> void:
	var guard := 0
	while guard < 10:
		guard += 1
		var affordable: Array = []
		for id in F.SHOP_ORDER:
			var d: Variant = F.ITEMS.get(id)
			if d == null or (d is Dictionary and d.is_empty()):
				d = F.BAG_EQUIPS.get(id, {})
			if d.is_empty() or float(state.sp) < float(d.price):
				continue
			if id.begins_with("bag") and id != "bagpack":
				var lv := float(id.substr(3))
				if float(state.bag.level) != lv - 1.0:
					continue
			if F.BAG_EQUIPS.has(id):
				var has_placed := false
				for p in state.bag.placed:
					if p.id == id:
						has_placed = true
						break
				if has_placed:
					continue
				var stash: Array = state.get("bagStash") if state.get("bagStash") is Array else []
				if stash.has(id):
					continue
			if id == "spring" and state.springTripUsed:
				continue
			affordable.append(id)
		if affordable.is_empty():
			break
		if rng.call() < 0.35:
			break
		F.buy_item(state, pick(affordable, rng))
	auto_place_stash(state)


# ============ 单步（对齐 sim_v9.js settleStep） ============
func settle_step(state: Dictionary, rng: Callable, smart: bool) -> void:
	if state.get("questOffer") != null:
		var q: Dictionary = F.QUESTS[state.questOffer]
		var accept: bool = smart or rng.call() < 0.8 or q.kind == "warn"
		var r: Dictionary = F.accept_quest(state, state.questOffer) if accept else F.reject_quest(state)
		if not r.ok:
			var err: String = str(r.get("error", ""))
			if not (err.contains("没有这个任务") or err.contains("已经")):
				push_error("quest: " + err)
		return
	if not state.settled:
		# B27 随机落位制：行为在 spin 时随机落位，无手牌放置
		if state.phase == "exam" and smart and not state.examPrepUsed and float(state.prep) >= F.PREP_SPRINT_COST:
			F.use_prep_sprint(state, "math")
		# B36/V11 M1+M3：smart 策略付费加转（评价分消费口进入平衡模拟；攒够 2 次的钱才转；random 不加转）
		if state.phase == "daily" and smart and float(state.get("review", 0.0)) >= 16.0 and float(state.get("paidSpinsThisWeek", 0.0)) < float(F.EXTRA_SPIN_PAID_CAP):
			var er: Dictionary = F.reroll_board(state, rng)
			if not er.ok:
				push_error("extraSpin: " + str(er.get("error")))
		if smart:
			use_removals_smart(state, rng)
		else:
			use_removals_random(state, rng)
		var draw_times := 1 if smart else (1 if rng.call() < 0.5 else 0)
		for d in range(draw_times):
			var free: bool = _or0(state.get("weeklyDraws")) > 0.0
			if not free and float(state.sp) < F.DRAW_PRICE:
				break
			if not free:
				state.sp = float(state.sp) - F.DRAW_PRICE
			var r: Dictionary = F.draw_behavior_pick(state, rng)
			if not r.ok and r.get("needReplace"):
				var pool: Array = state.exam.pool if state.phase == "exam" else state.habitPool
				var table: Dictionary = EXAM_PICK_SCORE if state.phase == "exam" else DAILY_PICK_SCORE
				var worst = pool[0]
				var worst_score := INF
				for c in pool:
					var sc: float = _or0(table.get(c.id))
					if sc < worst_score:
						worst_score = sc
						worst = c
				r = F.complete_draw_replace(state, worst.uid, rng)
			if not r.ok:
				break
			if free:
				state.weeklyDraws = float(state.weeklyDraws) - 1.0
		# V12 R12-1：选项化事件选择（smart=fx 正收益偏好；random=rng 选；与 sim_v9 同构）
		if state.get("weekChoice") is Dictionary and state.weekChoice.get("chosen") == null and state.get("pendingChoiceOptions") is Dictionary:
			var wopts: Array = state.pendingChoiceOptions.get("options") if state.pendingChoiceOptions.get("options") is Array else []
			if not wopts.is_empty():
				# V12 R12-1：smart=random 恒选选项 0（双侧零 rng，parity 稳定；选项化随机性由事件命中承担）
				var wpick: String = str(wopts[0].id)
				var cr: Dictionary = F.apply_choice(state, wpick)
				if not cr.get("ok"):
					push_error("weekChoice: " + str(cr.get("error")))
		var sr: Dictionary = F.settle_round(state, rng)
		if not sr.ok:
			push_error("settle: " + str(sr.get("error")))
		if state.phase == "daily" and int(state.round) % F.SHOP_EVERY == 0:
			state.shop = {"open": true, "afterRound": state.round}
			if smart:
				shop_smart(state, rng)
			else:
				shop_random(state, rng)
			F.close_shop(state)
	else:
		var nr: Dictionary = F.next_round(state, rng)
		if not nr.ok:
			push_error("next: " + str(nr.get("error")))
		# V12 B20 修复：rank0 结果产生于 next_round→finish_stage（原 settle_round 后补考块为死代码）——与 sim_v9.js 同构
		var res_n: Dictionary = state.get("result") if state.get("result") is Dictionary else {}
		var tier_n: Dictionary = res_n.get("tier") if res_n.get("tier") is Dictionary else {}
		if not res_n.is_empty() and float(tier_n.get("rank", 1.0)) == 0.0 and str(res_n.get("examType", "")) != "" and str(res_n.get("examType", "")) != "makeup":
			F.start_makeup_exam(state, rng)
			settle_step(state, rng, smart)
			settle_step(state, rng, smart)
		# V11 R11-3：一模选择卡（smart 复盘 / random 随机；rng 消费与 sim_v9 同构）
		for ev in (nr.get("events") if nr.get("events") is Array else []):
			if str(ev.get("type")) == "choice" and str(ev.get("id")) == "yimo":
				var pick_id := "yimo_review"
				if not smart:
					pick_id = "yimo_fail" if rng.call() < 0.5 else "yimo_review"
				var cr: Dictionary = F.apply_choice(state, pick_id)
				if not cr.get("ok"):
					push_error("choice: " + str(cr.get("error")))


# ============ 一整世（对齐 sim_v9.js playLife） ============
## probe_counters（P1-2 修复验证用，可空）：传入 Dictionary 则只读回填 seat 命中周数（seatWeeks），
## 零 rng 消费/零行为影响——parity_dump.gd 不传参，基线生成行为不变
## V15 D1 复测指标：双 A 局=终点核心 3 科（语/数/英）中 ≥2 科达 A（idx5=550+）——纯读最终 state，零 rng
func _two_core_a(state: Dictionary) -> bool:
	var n := 0
	for sid in ["chinese", "math", "english"]:
		if F.level_of_exp(float(state.exp.get(sid, 0.0))) >= 5:
			n += 1
	return n >= 2


func play_life(seed: int, policy: String, probe_counters = null) -> Dictionary:
	var rng_obj := RngScript.new(seed)
	var rng := Callable(rng_obj, "next")
	var smart: bool = policy == "smart"
	var meta: Dictionary = F.default_meta()
	var stages: Array = []
	var retained_total := 0.0
	var guard := 0
	while guard < 30:
		guard += 1
		var cr: Dictionary = F.create_run(meta, rng)
		var state: Dictionary = cr.state
		if state.phase == "story":
			F.begin_life(state, rng)
		var g2 := 0
		while g2 < 500:
			g2 += 1
			if state.phase == "result":
				break
			if state.phase == "story":
				F.begin_life(state, rng)
				continue
			var trk: Array = state.get("track") if state.get("track") is Array else []
			if state.phase == "daily" and F.STAGE_CONFIG[state.stageId].get("trackChoose") and trk.is_empty():
				var t: Array = TRACK_SMART if smart else pick(TRACK_POOL3, rng)
				var tr: Dictionary = F.set_track(state, t)
				if not tr.ok and not str(tr.get("error", "")).contains("不能选科"):
					push_error("track: " + str(tr.get("error")))
			# P1-2 只读探针：seat（换座位）命中计数——以 roundNotes 里的生效标记为准
			#（weekEvent 会被关系弧 arc1/2/3 同周覆写显示，读 weekEvent 会漏计；roundNotes 标记不受覆写影响）
			if probe_counters != null and state.phase == "daily":
				var notes_p: Array = state.get("roundNotes") if state.get("roundNotes") is Array else []
				var wk_p := str(state.stageId) + ":" + str(state.get("round"))
				for nn in notes_p:
					if not (nn is Dictionary):
						continue
					var tx_p: String = str(nn.get("text", ""))
					if tx_p.contains("换座位生效") and not probe_counters.has("seatWk:" + wk_p):
						probe_counters["seatWk:" + wk_p] = true
						probe_counters["seatWeeks"] = _or0(probe_counters.get("seatWeeks")) + 1.0
					# B37 探针：V11 体感门只读计数（零 rng；probe_counters 为空时零影响）
					if tx_p.contains("盘面联动"):
						probe_counters["linkPops"] = _or0(probe_counters.get("linkPops")) + 1.0
					if tx_p.contains("付费加转"):
						probe_counters["paidSpins"] = _or0(probe_counters.get("paidSpins")) + 1.0
			settle_step(state, rng, smart)
		var stage_id: String = state.stageId
		var result: Dictionary = state.get("result") if state.get("result") is Dictionary else {}
		var tier_name: String = "?"
		if result.get("tier") is Dictionary:
			tier_name = str(result.tier.name)
		stages.append({"stageId": stage_id, "tier": tier_name, "total": result.get("total"), "school": state.get("schoolName")})
		var after = state.get("stageAfter")
		if after == "ending":
			var ending: Dictionary = F.compute_ending(state, meta)
			return {"ending": ending, "meta": meta, "stages": stages, "retainedTotal": retained_total, "twoCoreA": _two_core_a(state)}
		# 选校节点
		if after == "school":
			var opts: Array = []
			for o in F.school_options(state, 0.0):
				if o.eligible:
					opts.append(o)
			if not opts.is_empty():
				var pick_o: Dictionary = opts[0] if smart else pick(opts, rng)
				var prev_school: Dictionary = meta.currentSchool if meta.get("currentSchool") is Dictionary else {}
				var r: Dictionary = F.choose_school(state, pick_o.id, 0.0)
				if r.ok:
					meta.currentSchool = {"id": pick_o.id, "name": r.school.name, "bonus": r.school.bonus if r.school.get("bonus") is Dictionary else {}}
					# V11 R10-1：schoolJump 与 app.js/sim_v9.js 同构（普通校 → 更高档）
					if not prev_school.is_empty():
						var ranks := {"s_putong": 1.0, "s_teyi": 2.0, "s_zhongdian": 2.0, "s_guoji": 3.0, "s_wenke": 3.0, "s_lique": 4.0}
						if float(ranks.get(str(pick_o.id), 0.0)) > float(ranks.get(str(prev_school.get("id")), 0.0)) and str(prev_school.get("id")).contains("putong"):
							meta.schoolJump = true
					if not meta.get("schoolHistory") is Array:
						meta.schoolHistory = []
					meta.schoolHistory.append({"stage": stage_id, "school": pick_o.id})
		# 学段继承（对齐 app finalizeRun）
		var carry: Dictionary = F.end_stage(state)
		meta.statsCarry = carry.statsCarry
		meta.thinking = carry.thinking
		meta.logic = carry.logic
		meta.logics = carry.logics
		meta.prep = carry.prep
		meta.exp = carry.exp
		meta.review = F.r1(_or0(meta.get("review")) + _or0(carry.get("reviewGain"))) # B36/V11 M2：溢出转化入评价分
		meta.habits = state.habits.duplicate()
		meta.habitTrack = state.habitTrack.duplicate()
		meta.genericTrack = state.genericTrack.duplicate()
		meta.negativeHabits = state.negativeHabits.duplicate()
		meta.negativeTrack = state.negativeTrack.duplicate()
		meta.counters = state.counters.duplicate()
		meta.eraFlags = (state.get("eraFlags") if state.get("eraFlags") is Array else []).duplicate()
		meta.methods = []
		for m in state.methods:
			meta.methods.append({"id": m.id, "lv": m.lv, "progress": _or0(m.get("progress"))})
		meta.equippedMethods = state.equippedMethods.duplicate()
		meta.bag = {"level": state.bag.level, "placed": []}
		for p in state.bag.placed:
			meta.bag.placed.append({"id": p.id, "x": p.x, "y": p.y, "rot": p.rot, "prof": _or0(p.get("prof"))})
		var trk2: Array = state.get("track") if state.get("track") is Array else []
		meta.track = trk2.duplicate() if not trk2.is_empty() else null
		var tier_rank: float = _or0(result.get("tier", {}).get("rank")) if result.get("tier") is Dictionary else 0.0
		if tier_rank == 0.0:
			meta.retainedThisLife = _or0(meta.get("retainedThisLife")) + 1.0
			retained_total += 1.0
		else:
			var nid = F.next_stage_id(meta.stageId)
			if nid == null:
				return {"ending": null, "meta": meta, "stages": stages, "retainedTotal": retained_total, "twoCoreA": _two_core_a(state)}
			meta.stageId = nid
	return {"ending": null, "meta": meta, "stages": stages, "retainedTotal": retained_total, "twoCoreA": false} # guard 耗尽兜底：state 循环作用域不可见，ending 已为 null
