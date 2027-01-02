extends Node
## Game — 全局游戏单例：持有引擎/存档/当前局，驱动 UI 场景
## 事件流：engine 函数返回 events 数组 → handle_events 分发 → UI 层订阅信号刷新

signal state_changed          # 任何 state 变更后（UI 全量刷新用）
signal sys_line_shown(text: String)  # 毒舌台词气泡
signal stage_event(text: String, tone: String)  # 小剧场/演出带事件
signal learn_card(card: Dictionary)  # V14 批2：首获弹卡——方法首解锁/习惯首点亮「你学会了什么」卡片

var _seen_unit := -1   # V14 批3：unitIndex 变更跟踪——学期切换此前零提示（天计数归 1 无开学演出），handle_events 检测弹开学卡

const ConfigLoaderScript := preload("res://scripts/config_loader.gd")
const SaveScript := preload("res://scripts/save_manager.gd")
const RngScript := preload("res://scripts/rng.gd")
const SettingsScript := preload("res://scripts/settings_store.gd")
const AchievementsScript := preload("res://scripts/achievements.gd")

class RunEngine extends "res://scripts/engine.gd":
	func _init(files: Dictionary) -> void:
		super(files)

	func apply_meta_to_state(run_state: Dictionary, run_meta) -> void:
		super(run_state, run_meta)
		# create_run 在此之后生成首周盘面，校风必须先于首周生效。
		var school = run_meta.get("currentSchool") if run_meta is Dictionary else null
		if school is Dictionary and school.get("id") is String and not school.id.is_empty():
			run_state.schoolId = school.id
			run_state.schoolName = school.get("name")
			run_state.schoolBonus = (school.bonus as Dictionary).duplicate(true) if school.get("bonus") is Dictionary else {}

var F  # 引擎
var SV  # 存档
var ACH   # V14 批5：成就层（achievements.gd stub 后端；进程内解锁记录）
var SET  # B35 设置（音量/全屏；设备级，不动 meta 数值字段）
var meta: Dictionary = {}
var state: Dictionary = {}
var open_gallery_on_title := false
var requested_gallery_ending := ""
var rng_obj = null
var rng := Callable()
var ui_flags := {
	"story_act": 0, "story_beat": 0,
	"shop_open": false, "bag_open": false,
	"mindcard_pick": false, "sticker_pick": false,   # R5：消耗品点选模式
	"draw_replace": false,   # P1-1 修复：池满替换点选模式（needReplace → UI 置 pendingPick → 池中点一张 → complete_draw_replace；对齐 web V9 'draw'/'draw-replace' 分支）
	"choice_pending": null,   # B34.2 清理：sprint_pick/prep_pick/hand_sel 全项目零消费已删（冲刺走 _subject_picked 直调；手牌 UI 于 B27 随机落位制退役）
}

var _stage_queue: Array = []   # 演出带队列（R3）：[{text, tone}]
var _stage_busy := false
var main_ui = null   # R9：main_ui._ready 注册——play_stage 桥（headless verify 经 Game 直驱演出带）
var last_error: String = ""   # UI 审计 2026-12-29：最近一次失败桥接（返回 bool 的 reroll 等）的引擎原因，供 UI 层提示；成功即清空


func _ready() -> void:
	var cfg = ConfigLoaderScript.new()
	if not cfg.errors.is_empty():
		push_error("数据加载错误: %s" % str(cfg.errors))
	F = RunEngine.new(cfg.files)
	SV = SaveScript.new(F)
	# B35：设置实例（读盘 + 应用音量/全屏）
	SET = SettingsScript.new()
	SET.load_and_apply()
	# V14 批5：成就层接线（achievements.gd 骨架批既定挂点——本进程内存态，Steamworks 实装批再换后端/持久化）。
	# 注：achievements.gd 为 RefCounted(非 Node)，纯成员持有不进树——add_child 会在 headless 刷
	# SCRIPT ERROR 并破坏同跑事件链用例状态（verify_event_chain 实证）
	ACH = AchievementsScript.new()


# ============ RNG ============
func seed_rng(seed_value: int) -> void:
	rng_obj = RngScript.new(seed_value)
	rng = Callable(rng_obj, "next")


# ============ B35 标题页 ============
## 清除存档（标题「清除存档」确认后）：run + meta 全删，内存清空（设置文件保留）
func wipe_saves() -> void:
	SV.clear_run()
	SV.clear_meta()
	state = {}
	meta = F.default_meta()


## 复位易失 UI 态（返回标题时）——对齐 start_new_life/start_next_run 的跨场景残留防护
func reset_ui_flags() -> void:
	ui_flags.story_act = 0
	ui_flags.story_beat = 0
	ui_flags.shop_open = false
	ui_flags.bag_open = false
	ui_flags.mindcard_pick = false
	ui_flags.sticker_pick = false
	ui_flags.draw_replace = false
	ui_flags.aim_pick = false # V15 D4-B：定向落位选格模式随场景复位
	ui_flags.choice_pending = null


# ============ 生命周期 ============
## 新的一世（标题页「开始」）：读 meta → createRun → 序章
func start_new_life(seed_value: int = -1) -> void:
	seed_rng(seed_value if seed_value >= 0 else int(Time.get_unix_time_from_system() * 1000.0))
	meta = SV.load_meta()
	var cr: Dictionary = F.create_run(meta, rng)
	state = cr.state
	SV.save_run(state)
	ui_flags.story_act = 0
	ui_flags.story_beat = 0
	ui_flags.choice_pending = null   # B34.1：跨世残留防护——上一世未答弹卡不得泄入新世
	if not meta.get("storySeen"):
		state.phase = "story"
	state_changed.emit()


## 继续游戏：读 run + meta（无档返回 false）
func continue_run() -> bool:
	var loaded = SV.load_run()
	if loaded == null:
		return false
	seed_rng(int(Time.get_unix_time_from_system() * 1000.0))
	meta = SV.load_meta()
	state = loaded
	_resume_pending_choice()
	state_changed.emit()
	return true


## B34.1 续档补弹：弹卡未答时退出，choice_pending（易失 UI 态）丢失但 pendingChoiceOptions 在档里——
## 从档内重建弹卡（title/text 从事件表查，flashback 固定文案），否则玩家永久失去该周选择权
func _resume_pending_choice() -> void:
	ui_flags.choice_pending = null
	var wco: Dictionary = state.get("pendingChoiceOptions") if state.get("pendingChoiceOptions") is Dictionary else {}
	if wco.is_empty() or not wco.get("options") is Array:
		return
	var ev_id := str(wco.get("id", ""))
	if ev_id == "dayPlan":
		ui_flags.choice_pending = F.day_plan_event(wco.options)
		return
	if ev_id == "yimo":
		ui_flags.choice_pending = F.yimo_card_event()
		return
	var saved_event: Dictionary = state.get("weekEvent", {}) if state.get("weekEvent") is Dictionary else {}
	if str(saved_event.get("id", "")) == ev_id:
		ui_flags.choice_pending = F.weekly_choice_event(state, saved_event, wco.options)
		return
	var title := ""
	var text := ""
	if ev_id == "flashback":
		title = "23:47 的工位"
		text = "你伏在工位上，忽而回到前世的深夜。屏幕的光照着体检报告。"
	else:
		for ev in F.WEEK_EVENTS:
			if str(ev.get("id")) == ev_id:
				title = str(ev.get("name", ev_id))
				text = str(ev.get("desc", "")) + "（本周内选择；未选默认第一项）"
				break
		if title.is_empty():
			for ev in F.EXTRA_WEEK_EVENTS:
				if str(ev.get("id")) == ev_id:
					title = str(ev.get("name", ev_id))
					text = str(ev.get("desc", "")) + "（本周内选择；未选默认第一项）"
					break
	if title.is_empty():
		title = ev_id   # 兜底：表里查不到也照样弹（选项数据在档内）
	ui_flags.choice_pending = {"type": "choice", "id": ev_id, "title": title, "text": text, "options": wco.get("options")}


# ============ 序章 ============
func story_advance() -> void:
	var acts: Array = F.STORY.prologue
	var act_idx: int = ui_flags.story_act
	var act: Dictionary = acts[act_idx]
	if ui_flags.story_beat < act.beats.size() - 1:
		ui_flags.story_beat += 1
	elif act_idx < acts.size() - 1:
		ui_flags.story_act = act_idx + 1
		ui_flags.story_beat = 0
	else:
		finish_story()
		return
	state_changed.emit()


func story_skip() -> void:
	finish_story()


func finish_story() -> void:
	meta.storySeen = true
	SV.save_meta(meta)
	var r: Dictionary = F.begin_life(state, rng)
	if not r.ok:
		push_error("beginLife: %s" % str(r.get("error")))
		return
	handle_events(r.events)
	SV.save_run(state)
	state_changed.emit()


# ============ 日常操作（UI 调用入口，全部带事件分发与存档） ============
func settle_current_round() -> bool:
	var r: Dictionary = F.settle_round(state, rng)
	if not r.ok:
		return false
	handle_events(r.events)
	# 日常只播到账提示；具体的行为与课格关系留在盘面。
	if state.get("phase") == "daily":
		_queue_stage("今日知识已结算 · 在盘头查看各科账目", "info")
	else:
		var summary = r.get("summary")
		if summary is Dictionary and summary.get("lines") is Array and not summary.lines.is_empty():
			var head: Dictionary = summary.lines[0]
			_queue_stage(str(head.get("text", "")), str(head.get("tone", "info")))
		elif not state.get("roundNotes", []).is_empty():
			_queue_stage(str(state.roundNotes[0].get("text", "")), "info")
	# 毒舌：结算后按状态播一条（对齐 app.js settle 后 sysToast）
	var st: Dictionary = state.get("stats", {})
	if float(st.get("stress", 0)) > 70.0:
		sys_line_shown.emit(F.sys_line("stressHigh", rng))
	elif float(st.get("mood", 0)) < 30.0:
		sys_line_shown.emit(F.sys_line("moodLow", rng))
	else:
		sys_line_shown.emit(F.sys_line("questDone", rng))
	SV.save_run(state)
	state_changed.emit()
	return true


func open_day_plan() -> bool:
	var ev: Dictionary = F.make_day_plan(state, rng)
	if ev.is_empty():
		return false
	# V14 快赢批 QW1：第 4 张中性卡「按昨天节奏」（fx 空=零落地）。只在 UI 入口追加——
	# sim/parity 不经此路径，三组抽取与 rng 流逐位不变（组5 WIP 基线零污染）。
	# ev.options 与 state.pendingChoiceOptions.options 为同一 Array 引用（day_plan_event 直传），追加一次两侧同生效。
	(ev.options as Array).append({"id": "day_keep", "label": "按昨天节奏", "desc": "不额外安排，跟着昨天的惯性走", "fx": {}})
	ui_flags.choice_pending = ev
	SV.save_run(state)
	state_changed.emit()
	return true


func next_round() -> bool:
	var r: Dictionary = F.next_round(state, rng)
	if not r.ok:
		return false
	handle_events(r.events)
	SV.save_run(state)
	state_changed.emit()
	return true


func accept_quest(id: String) -> bool:
	var r: Dictionary = F.accept_quest(state, id)
	if not r.ok:
		return false
	handle_events(r.events)
	sys_line_shown.emit(F.sys_line("questOffer", rng))
	SV.save_run(state)
	state_changed.emit()
	return true


func reject_quest() -> bool:
	var r: Dictionary = F.reject_quest(state)
	if not r.ok:
		return false
	handle_events(r.events)
	sys_line_shown.emit(F.sys_line("questReject", rng))
	SV.save_run(state)
	state_changed.emit()
	return true


func draw_behavior() -> Dictionary:
	var r: Dictionary = F.draw_behavior_pick(state, rng)
	if r.ok:
		if r.get("event") is Dictionary:
			handle_events([r.event])
		SV.save_run(state)
		state_changed.emit()
	return r


## P1-1 修复：池满替换完成桥——needReplace 后 UI 置 state.pendingPick、玩家点池中一张，走此桥完成抽取
##（引擎 complete_draw_replace 的唯一 UI 消费者；免费票扣除在 UI 层完成时结算——对齐 parity.gd 完成后扣票口径）
func complete_draw_replace(uid) -> Dictionary:
	var r: Dictionary = F.complete_draw_replace(state, uid, rng)
	if r.ok:
		if r.get("event") is Dictionary:
			handle_events([r.event])
		SV.save_run(state)
		state_changed.emit()
	return r


func reroll() -> bool:
	var r: Dictionary = F.reroll_board(state, rng)
	if not r.ok:
		last_error = str(r.get("error", ""))   # 供 UI 提示（此前失败原因在此被吞，玩家点拉杆毫无反馈）
		return false
	last_error = ""
	handle_events(r.events)
	SV.save_run(state)
	state_changed.emit()
	return true



func use_sticker(uid) -> bool:
	var r: Dictionary = F.use_sticker(state, uid)
	if not r.ok:
		return false
	handle_events(r.events)
	SV.save_run(state)
	state_changed.emit()
	return true


func buy_item(item_id: String) -> Dictionary:
	var r: Dictionary = F.buy_item(state, item_id)
	if r.ok:
		handle_events(r.events)
		sys_line_shown.emit(F.sys_line("buyItem", rng))
		SV.save_run(state)
		state_changed.emit()
	return r


# ============ R5：物品/互动收口桥 ============
## 商城卖出（半价返还）
func shop_sell(item_id: String) -> Dictionary:
	var r: Dictionary = F.sell_item(state, item_id)
	if r.get("ok"):
		handle_events(r.get("events", []))
		SV.save_run(state)
		state_changed.emit()
	return r


## 背包物品排序（dir=-1 上移 / +1 下移）
func item_move(item_id: String, dir: int) -> Dictionary:
	var r: Dictionary = F.move_item(state, item_id, dir)
	if r.get("ok"):
		SV.save_run(state)
		state_changed.emit()
	return r


## 方法佩戴/卸下（对齐 web toggle-equip：纯 meta 层操作；makeBoard 读 state.equippedMethods，
## state 在下局 createRun 的 applyMetaToState 时更新——godot 对齐：只写 meta + save_meta）
func toggle_equip(id: String) -> String:
	if not meta.get("equippedMethods") is Array:
		meta.equippedMethods = []
	if meta.equippedMethods.has(id):
		var kept: Array = []
		for x in meta.equippedMethods:
			if x != id:
				kept.append(x)
		meta.equippedMethods = kept
	else:
		if meta.equippedMethods.size() >= int(meta.get("equipSlots", 3)):
			return "佩戴槽已满（%d），先卸下一个" % int(meta.get("equipSlots", 3))
		meta.equippedMethods.append(id)
	# B37：本周佩戴轮换标记（R35 修炼配方条件「卸一装一」；state 在局内直接记）
	if state is Dictionary and not state.is_empty():
		state.equipSwappedFlag = 1.0
	SV.save_meta(meta)
	state_changed.emit()
	return ""


## 付费再抽（对齐 web draw-paid：扣费 + 抽取；免费次数门在 UI 按钮层）
func draw_behavior_paid() -> Dictionary:
	if float(state.get("sp", 0.0)) < F.DRAW_PRICE:
		return {"ok": false, "error": "积分不足（需 %d）" % int(F.DRAW_PRICE)}
	var r: Dictionary = F.draw_behavior_pick(state, rng)
	if r.get("ok"):
		state.sp = F.r1(float(state.sp) - float(F.DRAW_PRICE))
		if r.get("event") is Dictionary:
			handle_events([r.event])
		SV.save_run(state)
		state_changed.emit()
	return r


## 消耗品使用桥（use_sticker 已有；R5 补齐缺口）
func use_mindcard(uid) -> Dictionary:
	var r: Dictionary = F.use_mindcard(state, uid)
	if r.get("ok"):
		handle_events(r.get("events", []))
		SV.save_run(state)
		state_changed.emit()
	return r


func use_prep_sprint(subject: String) -> Dictionary:
	var r: Dictionary = F.use_prep_sprint(state, subject)
	if r.get("ok"):
		handle_events(r.get("events", []))
		SV.save_run(state)
		state_changed.emit()
	return r


func use_lock_ticket() -> Dictionary:
	var r: Dictionary = F.use_lock_ticket(state)
	if r.get("ok"):
		handle_events(r.get("events", []))
		SV.save_run(state)
		state_changed.emit()
	return r


func use_sprint_card(subject: String) -> Dictionary:
	var r: Dictionary = F.use_sprint_card(state, subject)
	if r.get("ok"):
		handle_events(r.get("events", []))
		SV.save_run(state)
		state_changed.emit()
	return r


func use_talk() -> Dictionary:
	var r: Dictionary = F.use_talk(state)
	if r.get("ok"):
		handle_events(r.get("events", []))
		SV.save_run(state)
		state_changed.emit()
	return r


# ============ 演出带队列（R3） ============
## 入队一条演出（busy 时排队，UI StageBand 淡出回调 stage_done 弹下一条）
func _queue_stage(text: String, tone: String) -> void:
	_stage_queue.append({"text": text, "tone": tone})
	_emit_next_stage()


## V15 P1b①：演出带队列还有下一条？（剧场带停高决策用——有则不闪缩，_play_stage 立即扩高）
func has_queued_stage() -> bool:
	return not _stage_queue.is_empty()


func _emit_next_stage() -> void:
	if _stage_busy or _stage_queue.is_empty():
		return
	_stage_busy = true
	var head: Dictionary = _stage_queue.pop_front()
	stage_event.emit(str(head.text), str(head.tone))


## UI 演出带淡出回调：结束当前条 → 立即弹下一条（若有）
func stage_done() -> void:
	_stage_busy = false
	_emit_next_stage()


## R9：playStage 桥（对齐 web app.js L1651 playStage(G.lastSummary.lines)）。
## 真流程由 main_ui._refresh 在 settled 时直调；此桥供 verify/headless 经 Game 驱动。
func play_stage(lines: Array) -> void:
	if main_ui != null:
		main_ui._play_stage(lines)


# ============ 事件分发 ============
func handle_events(events: Array) -> void:
	var last_choice: Dictionary = {}
	var trait_added := false
	# V14 批3：开学演出——unitIndex 变更（含开局首入 daily）弹「新学期开学」卡；story/考试相位不弹。
	# events 到达时 state 已切换，比较 _seen_unit 即可（首拍 -1→0 也弹 = 初一开学第一课，正好补开局仪式感）
	if str(state.get("phase")) == "daily" and state.get("unitIndex") != null:
		var ui_now := int(state.unitIndex)
		if ui_now != _seen_unit:
			_seen_unit = ui_now
			learn_card.emit({"kind": "semester"})
	for e in events:
		var t: String = str(e.get("type", ""))
		if t == "questOffer":
			sys_line_shown.emit(F.sys_line("questOffer", rng))
		elif t == "habitAwaken":
			sys_line_shown.emit("💡 习惯点亮！")
			_queue_stage("✨ " + habit_text(e), "hobby")
			learn_card.emit({"kind": "habit", "id": str(e.get("id"))})   # V14 批2：首获弹卡（habitAwaken 仅首次点亮发，升档走 roundNotes 不走此）
		elif t == "negHabit":
			_queue_stage("💢 " + neg_text(e), "bad")
		elif t == "methodUnlock":
			_queue_stage("🔓 " + method_text(e), "item")
			learn_card.emit({"kind": "method", "id": str(e.get("id")), "epiphany": bool(e.get("epiphany"))})   # V14 批2 首获弹卡（仅未 owned 发）；V15 反馈②：epiphany 通道实例来源随卡传递
		elif t == "methodUp":
			_queue_stage("🔼 " + method_text(e), "item")
		elif t == "shopHint":
			sys_line_shown.emit("每 4 周系统兑换刷新——要看看商城吗？")
		elif t == "choice":
			last_choice = e
			ui_flags.choice_pending = e
			state_changed.emit()
		elif t == "traitDiscovered":
			var discovered: Array = meta.get("discoveredTraits") if meta.get("discoveredTraits") is Array else []
			var id := str(e.get("id", ""))
			if F.HIDDEN_TRAITS.has(id) and not discovered.has(id):
				discovered.append(id)
				meta.discoveredTraits = discovered
				trait_added = true
			_queue_stage(str(e.get("text", "")), "hobby")
			continue
		elif t == "psychProfile":
			_queue_stage(str(e.get("text", "")), "hobby") # V14 T8：周结心理侧写卡（剧场带逐条演出）
		elif t == "weekEvent":
			pass  # 盘面渲染已表达
		if state.get("stats") is Dictionary:
			var st: Dictionary = state.stats
			if float(st.stress) > 70.0:
				sys_line_shown.emit(F.sys_line("stressHigh", rng))
			elif float(st.mood) < 30.0:
				sys_line_shown.emit(F.sys_line("moodLow", rng))
	if trait_added:
		SV.save_meta(meta)
	# 同批若另有周事件卡，保留既有最后一张展示的行为及其待选数据。
	if last_choice.get("id") == "yimo":
		state.pendingChoiceOptions = {"id": "yimo", "options": last_choice.options}


func habit_text(e: Dictionary) -> String:
	var h: Dictionary = F.HABITS.get(str(e.get("id")), {})
	if h.is_empty():
		return "新习惯点亮"
	return "习惯点亮：%s" % str(h.name)


func neg_text(e: Dictionary) -> String:
	var n: Dictionary = F.NEG_HABITS.get(str(e.get("id")), {})
	if n.is_empty():
		return "负面固化"
	return "负面固化：%s" % str(n.name)


func method_text(e: Dictionary) -> String:
	var m: Dictionary = F.METHODS.get(str(e.get("id")), {})
	if m.is_empty():
		return "方法进展"
	return "方法：%s Lv%s" % [str(m.name), str(e.get("lv", 1))]


# ============ T7/T8：学段收尾 / 选校 / 选科 / 结局 ============
## 结算报告确认后调用（对齐 app.js finalizeRun，返回 stageAfter 供 UI 分支）
const TRAINING_PASS_SCORE := 75
var open_reincarnation := false


func training_passed(ending: Dictionary) -> bool:
	return int(ending.get("lifeScore", 0)) >= TRAINING_PASS_SCORE and str(ending.get("mindset", "")) in ["healthy", "struggle"]


func training_certificate() -> Dictionary:
	var certificate = meta.get("trainingCertificate")
	return certificate if certificate is Dictionary and certificate.get("ending") is Dictionary else {}


func claim_training_certificate() -> bool:
	var certificate := training_certificate()
	if certificate.is_empty() or not training_passed(certificate.ending):
		return false
	if certificate.get("claimed", false):
		return true
	return _write_certificate_field("claimed")


func finish_reincarnation_ceremony() -> bool:
	var certificate := training_certificate()
	if not certificate.get("claimed", false):
		return false
	return certificate.get("ceremonySeen", false) or _write_certificate_field("ceremonySeen")


func _write_certificate_field(field: String) -> bool:
	var updated := training_certificate().duplicate(true)
	updated[field] = true
	var snapshot := meta.duplicate(true)
	snapshot.trainingCertificate = updated
	if not SV.save_meta(snapshot):
		return false
	meta.trainingCertificate = updated
	return true


func finalize_stage() -> String:
	var result: Dictionary = state.get("result") if state.get("result") is Dictionary else {}
	if result.is_empty():
		return ""
	# P2-1 修：幂等挡（对齐 web ui.resultFinalized）——选校流对同学段收尾曾调两次，meta.runs 多计 1
	if state.get("_finalized") == true:
		return str(state.get("stageAfter", "stage"))
	state._finalized = true
	var after: String = str(state.get("stageAfter", "stage"))
	var failed: bool = result.get("tier") is Dictionary and float(result.tier.get("rank", 0)) == 0.0 and not state.get("makeupBail") # V11 R11-3：补考保底不算失败
	# hobbies 去重并入
	for h in result.get("hobbies", []):
		if not meta.hobbies.has(h):
			meta.hobbies.append(h)
	meta.runs = float(meta.get("runs", 0)) + 1.0
	if result.get("tier") is Dictionary and float(result.tier.get("rank", 0)) > float(meta.get("bestTierRank", 0)):
		meta.bestTierRank = result.tier.rank
		meta.bestTierName = result.tier.name
	# 学段继承
	var carry: Dictionary = F.end_stage(state)
	meta.statsCarry = carry.statsCarry
	meta.thinking = carry.thinking
	meta.logic = carry.logic
	meta.logics = carry.logics
	meta.prep = carry.prep
	meta.exp = carry.exp
	meta.review = F.r1(float(meta.get("review", 0.0)) + float(carry.get("reviewGain", 0.0))) # B36/V11 M2：溢出转化入评价分
	# V10.2 局内字段回写（end_stage 已写 state.lastTierRank；eraFlags 跨学段保留）
	meta.lastTierRank = state.get("lastTierRank")
	meta.eraFlags = (state.get("eraFlags") if state.get("eraFlags") is Array else []).duplicate()
	for key in ["activeChains", "chainOutcomes", "hiddenTraits", "traitProgress", "interestSkills", "values"]:
		var data: Variant = state.get(key)
		meta[key] = data.duplicate() if data is Dictionary or data is Array else null
	meta.interestClass = str(state.get("interestClass", ""))
	meta.selfId = str(state.get("selfId", "探索中的我"))
	meta.happiness = float(state.get("happiness", 50.0))
	meta.luck = float(state.get("luck", 50.0))
	meta.sarsWeeks = max(0.0, F._num(state.get("sarsWeeks")))
	meta.weekEventUp = true if state.get("weekEventUp") else false
	# R1 家庭物品/学区房回写（跨学段延续；ending 分支 new_life_reset 清零）
	meta.familyItems = (state.get("familyItems") if state.get("familyItems") is Array else []).duplicate()
	meta.houseOwned = true if state.get("houseOwned") else false
	if after == "ending":
		var ending: Dictionary = F.compute_ending(state, meta)
		ending.finalAssessment = F.final_assessment(state, ending, rng)
		# B37 E1：最强方法快照（lv 最高 tie 取最早获得）——epilogue methodBeat 渲染用
		var best_m := ""
		var best_lv := -1.0
		for m2 in state.methods:
			if float(m2.lv) > best_lv:
				best_lv = float(m2.lv)
				best_m = str(m2.id)
		if best_m != "":
			var md: Dictionary = F.METHODS.get(best_m, {})
			var lv_names: Array = F.METHOD_LV_NAMES
			meta.lastMethod = {"id": best_m, "name": str(md.get("name", best_m)), "lvName": str(lv_names[int(best_lv) - 1]) if int(best_lv) >= 1 and int(best_lv) <= lv_names.size() else ""}
		var training_round := int(meta.get("life", 1))
		ending.trainingRound = training_round
		ending.voluntaryRetrain = int(meta.get("trainingVoluntaryRound", 0)) == training_round
		meta.lastEnding = ending
		if not meta.get("endings") is Array:
			meta.endings = []
		meta.endings.append({"life": training_round, "id": ending.id, "baseId": ending.baseId, "name": ending.name, "score": ending.lifeScore})
		# V14 批5：成就接线（achievements.gd 头注释既定挂点「finalize 入图鉴处」）——首解弹成就卡；
		# 重复达成不弹（ach_r.first 门），stub 后端进程内去重
		var ach_r: Dictionary = ACH.notify_ending(str(ending.id), training_round)
		if ach_r.get("ok") == true and ach_r.get("first") == true:
			var adef: Dictionary = ACH.ENDING_ACH.get(str(ending.id), {})
			learn_card.emit({"kind": "ach", "name": str(adef.get("name", "")), "desc": str(adef.get("desc", "")), "life": training_round})
		ending.ultimateUnlocked = F.claim_ultimate_ending(meta, training_round, int(ending.lifeScore))
		if training_passed(ending) and training_certificate().is_empty():
			meta.trainingCertificate = {
				"ending": ending.duplicate(true), "round": training_round,
				"claimed": false, "ceremonySeen": false,
			}
		if result.get("tier") is Dictionary and float(result.tier.get("rank", 0)) >= 3.0:
			meta.highUniRuns = float(meta.get("highUniRuns", 0)) + 1.0
		F.new_life_reset(meta)
		meta.storySeen = false  # 每世重播序章（可跳过）
	else:
		var tier_rank: float = float(result.tier.get("rank", 0)) if result.get("tier") is Dictionary else 0.0
		if state.get("track") is Array and not state.track.is_empty():
			meta.track = state.track.duplicate()
		if not failed:
			var nid = F.next_stage_id(str(state.stageId))
			if nid != null:
				meta.stageId = nid
		meta.habits = state.habits.duplicate()
		meta.habitTrack = state.habitTrack.duplicate()
		meta.genericTrack = state.genericTrack.duplicate()
		meta.negativeHabits = state.negativeHabits.duplicate()
		meta.negativeTrack = state.negativeTrack.duplicate()
		meta.counters = state.counters.duplicate()
		meta.methods = []
		for m in state.methods:
			meta.methods.append({"id": m.id, "lv": m.lv, "progress": float(m.get("progress", 0))})
		meta.bag = {"level": state.bag.level, "placed": []}
		for pl in state.bag.placed:
			meta.bag.placed.append({"id": pl.id, "x": pl.x, "y": pl.y, "rot": pl.rot, "prof": float(pl.get("prof", 0))})
		# B37 H2/H3：三能力回写（学段保底 +5 已在 end_stage）+ equipSlots 派生化——
		# 旧「选校档位升格 2→3→4」线废止（E18），格数每学段按三能力重算覆盖
		meta.memory = carry.memory
		meta.learning = carry.learning
		if meta.get("habitLv") is Dictionary:
			meta.habitLv = (state.get("habitLv") if state.get("habitLv") is Dictionary else {}).duplicate() # B37 B0：习惯档位跨学段保留
		meta.equipSlots = F.derived_equip_slots({"thinking": carry.thinking, "memory": carry.memory, "learning": carry.learning})
	SV.save_meta(meta)
	SV.clear_run()
	# 毒舌反馈
	if failed:
		sys_line_shown.emit(F.sys_line("retained", rng))
	elif result.get("tier") is Dictionary and float(result.tier.get("rank", 0)) >= 2.0:
		sys_line_shown.emit(F.sys_line("highScore", rng))
	return after


## T-1 补：工具层 API——结果页「继续」等效（--script 截图/试玩工具用；UI 层走各按钮既有路径不变）
func result_next() -> String:
	var kind := str(state.get("resultKind", ""))
	if kind == "makeup-offer":
		start_makeup()
		state_changed.emit()
		return "makeup"
	if kind == "gaokao-fail":
		# 工具口径：高考补考未过直接复读（UI 层保留确认弹窗路径）
		gaokao_retry()
		state_changed.emit()
		return "retry"
	var after: String = finalize_stage()
	if after == "school":
		var opts: Array = school_options()   # 工具口径：自动选第一所（UI 层玩家手选）
		if not opts.is_empty():
			choose_school(opts[0])
	state_changed.emit()
	return after


## 选校（result 阶段）：返回可选项列表供 UI 渲染
func school_options() -> Array:
	var opts: Array = F.school_options(state, 0.0)
	return opts


## 选定学校：写 state 校风 + meta 记录（本学段收尾由 UI 的 finalize 按钮统一触发）
func choose_school(school_id: String) -> bool:
	var r: Dictionary = F.choose_school(state, school_id, 0.0)
	if not r.ok:
		return false
	# V11 R10-1 逆袭标记：普通校 → 更高档（须在覆盖 currentSchool 前取 prev；对齐 web app.js school-pick）
	var prev_school: Dictionary = meta.currentSchool if meta.get("currentSchool") is Dictionary else {}
	meta.currentSchool = {"id": school_id, "name": r.school.name, "bonus": r.school.bonus if r.school.get("bonus") is Dictionary else {}}
	if not prev_school.is_empty():
		var ranks := {"s_putong": 1.0, "s_teyi": 2.0, "s_zhongdian": 2.0, "s_guoji": 3.0, "s_wenke": 3.0, "s_lique": 4.0}
		if float(ranks.get(str(school_id), 0.0)) > float(ranks.get(str(prev_school.get("id")), 0.0)) and str(prev_school.get("id")).contains("putong"):
			meta.schoolJump = true
	if not meta.get("schoolHistory") is Array:
		meta.schoolHistory = []
	meta.schoolHistory.append({"stage": str(state.stageId), "school": school_id})
	SV.save_meta(meta)
	state_changed.emit()
	return true


## V11 R10-2：「带什么回下一世」候选科（本世 exp 最高 3 科，零 rng）
func knowledge_keep_candidates() -> Array:
	return F.knowledge_keep_candidates(meta)


## V11 R10-2：确认跨世知识（免修科 ×0.6 / 其余 ×0.3）并落盘
func choose_knowledge_carry(keep_id, voluntary_retrain: bool = false) -> void:
	F.apply_knowledge_carry(meta, keep_id)
	if voluntary_retrain:
		meta.trainingVoluntaryRound = int(meta.get("life", 1))
	SV.save_meta(meta)


## V11 R11-3：选择事件卡确认（UI 调用）：应用 fx + 存档 + 刷新
func choose_option(choice_id: String) -> Dictionary:
	var pending = state.get("pendingChoiceOptions")
	var is_day_plan: bool = pending is Dictionary and pending.get("id") == "dayPlan"
	var is_yimo: bool = pending is Dictionary and pending.get("id") == "yimo"
	# 引擎先匹配周事件存档选项；一模需走后面的即时效果分支。
	if is_yimo:
		state.pendingChoiceOptions = null
	var r: Dictionary = F.apply_choice(state, choice_id)
	if r.get("ok"):
		ui_flags.choice_pending = null
		if is_day_plan:
			state_changed.emit() # 先关今天的卡，推进时才能弹出明天的周事件。
			r.advanced = next_round()
		else:
			SV.save_run(state)
			state_changed.emit()
	elif is_yimo:
		state.pendingChoiceOptions = pending
	return r


## V12 批 2 §15.1.2：冲动卡应对（UI 弹层选项路由；未应对=压一天，天结心情 -1）
func choose_impulse(opt_idx: int) -> Dictionary:
	var r: Dictionary = F.apply_impulse(state, opt_idx)
	if r.get("ok"):
		SV.save_run(state)
		state_changed.emit()
	return r


## V12 批 2 托管双层级（T2.11 瘦身版）：普通日连续「天结+推进」直至决策点或天数用尽；
## 决策日（周事件选项/冲动卡未应对）自动停下弹层——由玩家处置后继续。
## 确定性：只走 settle_round/next_round 引擎序列（同 rng 流），不替玩家做改位/加转/抽卡等主动操作（D9 断言锚）。
func run_autoplay(max_days: int = 5) -> Dictionary:
	var moved := 0
	var stopped := ""
	for n in range(int(max_days)):
		# 决策点检查：周事件/联动候选待选、冲动卡待应对
		var pend = state.get("pendingChoiceOptions")
		if pend is Dictionary and not (pend as Dictionary).is_empty():
			stopped = str(pend.get("id", "choice"))
			break
		var ic: Dictionary = state.get("impulseChoice") if state.get("impulseChoice") is Dictionary else {}
		if not ic.is_empty() and ic.get("chosen") == null:
			stopped = "impulse"
			break
		if state.get("settled") != true:
			if not settle_current_round():
				stopped = "settle_fail"
				break
			moved += 1
			continue
		if not next_round():
			stopped = "advance_fail"
			break
		moved += 1
	return {"ok": stopped != "settle_fail" and stopped != "advance_fail", "moved": moved, "stopped": stopped}


## V11 R11-3：进入补考局（UI 调用）
func start_makeup() -> Array:
	var evs: Array = F.start_makeup_exam(state, rng)
	SV.save_run(state)
	state_changed.emit()
	return evs


## V12 R12-5：跨世遗产确认（UI 调用）——V15 D3-A：apply_legacy 门槛复检未过则不写 meta 不落盘
func choose_legacy(legacy_id: String) -> void:
	var r: Dictionary = F.apply_legacy(meta, legacy_id)
	if not bool(r.get("ok", false)):
		return
	SV.save_meta(meta)


## V11 R11-3：高考复读（重开高三后段，从日常 3 周起；知识与习惯全保留）
func gaokao_retry() -> void:
	# 复读不开新世；保留高三本局已经获得的知识、选科和习惯。
	for key in ["exp", "track", "habits", "habitTrack", "genericTrack", "negativeHabits", "negativeTrack"]:
		var source = state.get(key)
		if source is Array or source is Dictionary:
			meta[key] = source.duplicate(true)
	meta.storySeen = true
	meta.stageResumeUnit = 1.0
	meta.stageId = "senior_y3"
	SV.save_meta(meta)
	start_new_life()


## V11 R11-1/B6：高一换课（系统建议：课时最多科 → 课时最少科，平衡化；每周 1 次免费）
func swap_course_auto() -> Dictionary:
	var sch: Dictionary = F.schedule_of(state)
	var top := ""
	var top_n := -1.0
	var low := ""
	var low_n := INF
	for k in sch:
		var n: float = float(sch[k])
		if n > top_n:
			top_n = n
			top = str(k)
		if n > 0.0 and n < low_n:
			low_n = n
			low = str(k)
	if top == "" or low == "" or top == low:
		return {"ok": false, "error": "课表无需平衡"}
	var r: Dictionary = F.swap_course(state, top, low)
	if r.get("ok"):
		SV.save_run(state)
		state_changed.emit()
	return r


# ============ R3：商城 / 背包桥（UI 调用，引擎函数已就绪） ============
## 商城开关（UI 弹窗态）：daily/exam 开门置 state.shop（对齐 web open-shop G.shop={open:true,afterRound:G.round}）；
## 关闭走引擎 close_shop（对齐 web close-shop action）；result 阶段不给开（UI 入口已拦，双保险）
func shop_toggle(open: bool) -> void:
	if open:
		ui_flags.shop_open = true
		if state.get("phase") == "daily" or state.get("phase") == "exam":
			state.shop = {"open": true, "afterRound": state.round}
	else:
		ui_flags.shop_open = false
		if state.get("shop") is Dictionary and state.shop.get("open"):
			var r: Dictionary = F.close_shop(state)
			if r.get("ok"):
				handle_events(r.get("events", []))
	SV.save_run(state)
	state_changed.emit()


## 背包：只有待放置区持有该装备时可摆放，成功消耗一份。
func bag_place(item_id: String, x: float, y: float, rot: int) -> Dictionary:
	var stash: Array = state.get("bagStash") if state.get("bagStash") is Array else []
	var index := stash.find(item_id)
	if index < 0:
		return {"ok": false, "error": "待放置区没有这件装备"}
	var r: Dictionary = F.place_bag_item(state, item_id, x, y, rot)
	if r.get("ok"):
		stash.remove_at(index)
		SV.save_run(state)
		state_changed.emit()
	return r


## 旧调用按装备 ID 取回第一件同名装备。
func bag_remove(uid: String) -> Dictionary:
	var r: Dictionary = F.remove_bag_item(state, uid)
	return _stash_removed_bag_item(r.item) if r.get("ok") else r


## 按左上角锚点取回指定实例，非锚点的占用格不匹配。
func bag_remove_at(x: int, y: int) -> Dictionary:
	var bag: Dictionary = state.get("bag") if state.get("bag") is Dictionary else {}
	var placed: Array = bag.get("placed") if bag.get("placed") is Array else []
	for i in range(placed.size()):
		if placed[i].get("x") == x and placed[i].get("y") == y:
			return _stash_removed_bag_item(placed.pop_at(i))
	return {"ok": false, "error": "该锚点没有装备"}


func _stash_removed_bag_item(item: Dictionary) -> Dictionary:
	if not state.get("bagStash") is Array:
		state.bagStash = []
	state.bagStash.append(str(item.id))
	SV.save_run(state)
	state_changed.emit()
	return {"ok": true, "item": item}


## finalize_stage 之后调（= app.js startNewRun）：用已推进的 meta 开新 run
## after_ending=true 时走 start_new_life（序章重播可跳）
func start_next_run(seed_value: int = -1) -> void:
	seed_rng(seed_value if seed_value >= 0 else int(Time.get_unix_time_from_system() * 1000.0))
	var cr: Dictionary = F.create_run(meta, rng)
	state = cr.state
	SV.save_run(state)
	ui_flags.choice_pending = null   # B34.1：学段切换换 state，上一学段未答弹卡不得泄入新学段
	state_changed.emit()


## 选科（高二）：返回校验+设置结果
func set_track(track: Array) -> Dictionary:
	var r: Dictionary = F.set_track(state, track)
	if r.ok:
		SV.save_run(state)
		state_changed.emit()
	return r


## 高考结算后的结局（在 finalize_stage 里已算，UI 直接取 meta.lastEnding）
func last_ending() -> Dictionary:
	return meta.get("lastEnding") if meta.get("lastEnding") is Dictionary else {}


## epilogue beats（R7）：返回当前结局的尾声 4 拍文本（%d 已替换为下一世代号）。
## 纯表现层：只读 endings.json 死文本，零 rng。
func epilogue_beats() -> Array:
	var e: Dictionary = last_ending()
	if e.is_empty():
		return []
	var eps = e.get("epilogue")
	if not eps is Dictionary:
		return []
	var beats_in: Array = eps.get("beats", [])
	if beats_in.is_empty():
		return []
	# 下一世代号：finalize 时 new_life_reset 已把 meta.life 推进到下一世，
	# endings 末条 life = 当前世序 → 下一世 = 末条 life + 1（endings 空则退 meta.life + 1）
	var n := int(float(meta.get("life", 1))) + 1
	var endings_list: Array = meta.get("endings") if meta.get("endings") is Array else []
	if not endings_list.is_empty():
		n = int(float(endings_list[endings_list.size() - 1].get("life", 1))) + 1
	var out: Array = []
	for b in beats_in:
		out.append(str(b).replace("%d", str(n)))
	# B37 E1：方法回扣拍——第 3 拍后插入（methodBeat 模板双 %s：方法名/Lv 名，顺序替换）
	var mb: String = str(eps.get("methodBeat", ""))
	var lm: Dictionary = meta.get("lastMethod") if meta.get("lastMethod") is Dictionary else {}
	if mb != "" and not lm.is_empty():
		var mtxt: String = mb
		var i1 := mtxt.find("%s")
		if i1 >= 0:
			mtxt = mtxt.substr(0, i1) + str(lm.get("name", "")) + mtxt.substr(i1 + 2)
		var i2 := mtxt.find("%s")
		if i2 >= 0:
			mtxt = mtxt.substr(0, i2) + str(lm.get("lvName", "")) + mtxt.substr(i2 + 2)
		if out.size() >= 3:
			out.insert(3, mtxt)
		else:
			out.append(mtxt)
	# V12 R12-4 双声部：第 5 拍「现世回响」——按结局 id 定制（对齐 web epilogueBeats 的 ECHO 表）
	var echoes := {
		"ordinary": "前世的工位改成了绿植位。你的猫继承了你的加班日程。",
		"relapse": "前世的课桌上多了一本没写完的日记。再没有人翻开它，包括你。",
		"judge": "判官的 KPI 报表上，你的名字被单独钉了一行——「最难缠的魂魄」。",
		"perfect": "前世的母校把你做成了光荣榜。没人知道你重开过一次。",
		"intl": "前世的航班延误广播换成了你听不懂的语言。世界很大，你终于不赶时间。",
		"specialty": "前世的画室招新海报上写着你放弃的专业。有人在替你热爱它。",
		"comeback": "前世的班主任退休了。最后一节课她讲了你的故事，删掉了成绩那一页。",
		"balanced": "前世的台灯还亮着，照着空椅子。新主人准时下班。",
		"zhuanke": "前世的专科院校多了一行招生语：「在这里，活着不是 exception。」",
		"burnoutTop": "前世的工位空了出来，新来的年轻人坐了上去。屏幕的光，一模一样。",
		"layoff": "前世那家大厂换了一批工牌。裁员邮件的模板，一字未改。",
		"smallJoy": "前世的公园长椅上，有人替你喂了流浪猫。你终于活成了能喂猫的人。",
	}
	out.append(str(echoes.get(str(e.get("id")), "前世的世界悄悄变了一点。")) + " 【第 %d 世 · 现世回响】".replace("%d", str(n)))
	return out


## 结局页「下一世」按钮
func start_next_life(seed_value: int = -1) -> void:
	start_new_life(seed_value)


## 退出/切后台：兜底存档
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and SV != null and not state.is_empty() and not state.get("_finalized", false):
		SV.save_run(state)
