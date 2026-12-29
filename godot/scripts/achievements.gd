extends RefCounted
## Achievements — Steamworks 成就适配层（骨架 / Steamworks 准备批）
## 本批不装 SDK、不加依赖：后端走 stub（print + stub_log 内存记录），headless 可测。
## 结局→成就映射：数据源 godot/data/endings.json（13 结局）；表的一致性由
##   tools/verify_achievements.gd 断言（键集合相等 + id 命名规范 + 通知打点全触发）。
## 【接线说明 · 本批不接线】引擎结算回调在 game.gd finalize 入图鉴处
##   （meta.endings.append 之后），届时加两行：
##     var ACH := preload("res://scripts/achievements.gd").new()
##     ACH.notify_ending(str(ending.id), int(meta.get("life", 1)))
##   （跨世持久化/一次性挂 autoload 等决策留待 Steamworks 实装批。）

## 成就解锁信号：后端实装批由 UI（成就弹窗）与 Steam 后端共同监听
signal achievement_unlocked(ach_id: String, ending_id: String, life: int)

## 结局 id → 成就定义。键必须与 endings.json 的 endings 键一一对应（verify 断言）。
## id = Steam 后台成就 API Name（小写蛇形，定稿后不再改，改则存档已解锁记录失配）；
## name = Steam 商店页展示名（中文）；hidden = 是否隐藏成就（Steam 后台需同勾 Hidden）。
const ENDING_ACH := {
	"perfect": {
		"id": "perfect_life", "name": "满分人生", "hidden": false,
		"desc": "达成「满分人生」：顶尖/国际名校 + 学力 66 + 习惯 5 + 心态稳。系统嘴硬，卷宗诚实。",
	},
	"comeback": {
		"id": "comeback_story", "name": "逆风翻盘", "hidden": false,
		"desc": "达成「逆风翻盘」：985/重点本科 + 中后段逆袭 + 习惯 4。上升的曲线不会说谎。",
	},
	"balanced": {
		"id": "balanced_life", "name": "均衡一生", "hidden": false,
		"desc": "达成「均衡一生」：重点本科 + 均衡发展性格。平凡不是平庸。",
	},
	"specialty": {
		"id": "specialty_path", "name": "特长生路", "hidden": false,
		"desc": "达成「特长生路」：艺术/体育院校 + 特长凭证。把『玩』变成了『志』。",
	},
	"intl": {
		"id": "going_global", "name": "国际视野", "hidden": false,
		"desc": "达成「国际视野」：国际名校 + 英语 C 档 + 爱好凭证。别丢系统的脸。",
	},
	"ordinary": {
		"id": "ordinary_life", "name": "普通本科", "hidden": false,
		"desc": "达成「普通本科」：普通但完整，比前世多活了几十年。",
	},
	"zhuanke": {
		"id": "junior_college", "name": "专科报道", "hidden": false,
		"desc": "达成「专科报道」：高考补考未过，保底专科。活的差生比死的天才强。",
	},
	"relapse": {
		"id": "relapse", "name": "肄业人生", "hidden": false,
		"desc": "达成「肄业人生」：多次留级 / 低学力 / 负面 3。下一世，别再走老路。",
	},
	"judge": {
		"id": "judges_favor", "name": "隐藏·判官好评", "hidden": true,
		"desc": "地府 KPI 达标：多世累计高分，判官给你开后门。",
	},
	"burnoutTop": {
		"id": "burnout_at_top", "name": "功成身病", "hidden": false,
		"desc": "达成「功成身病」：顶尖名校 + 透支。成绩满分，命不及格。",
	},
	"layoff": {
		"id": "layoff_letter", "name": "优等生的裁员信", "hidden": false,
		"desc": "达成「优等生的裁员信」：985/重点 + 透支。赢了高考，输了体检。",
	},
	"smallJoy": {
		"id": "small_joy", "name": "小确幸", "hidden": false,
		"desc": "达成「小确幸」：普通本科 + 健康毕业 + 习惯 4。无勋章，准点下班 200 天。",
	},
	"burnoutDead": {
		"id": "desk_at_2347", "name": "又倒在工位", "hidden": false,
		"desc": "达成「又倒在工位」：透支 + 普通人生。23:47，想着明天早点来——然后没有然后了。",
	},
}

## "stub"（本批缺省）| "steam"（Steamworks 实装批替换）
var backend: String = "stub"
## ach_id -> {"ending": str, "life": int, "first_time": bool}；stub 后端无跨进程持久化
var unlocked: Dictionary = {}
## stub 后端打点流水（headless 验收断言用；实装批换成 Steam 后端调用日志）
var stub_log: Array[String] = []


## 结局 id → 成就 API Name；未知结局返回 ""（调用方安全跳过）
static func ending_to_ach(ending_id: String) -> String:
	var def: Variant = ENDING_ACH.get(ending_id)
	if def is Dictionary:
		return str((def as Dictionary).get("id", ""))
	return ""


## 引擎回调处打点：结算出结局时调用一次。
## 返回 {"ok": bool, "ach": String, "first": bool, "reason": String}
##   ok=false 仅当 ending_id 不在 13 结局表（打点处传错 id 的哨兵，不炸引擎）；
##   重复结局去重返回 first=false（成就天然一次性，重复调用无害）。
func notify_ending(ending_id: String, life: int = 1) -> Dictionary:
	var def: Variant = ENDING_ACH.get(ending_id)
	if not (def is Dictionary):
		return {"ok": false, "ach": "", "first": false, "reason": "unknown_ending"}
	var ach_id := str((def as Dictionary).get("id", ""))
	var first := not unlocked.has(ach_id)
	if first:
		var ok := _unlock_backend(ach_id, ending_id)
		if not ok:
			return {"ok": false, "ach": ach_id, "first": false, "reason": "backend_refused"}
		unlocked[ach_id] = {"ending": ending_id, "life": int(life), "first_time": true}
		achievement_unlocked.emit(ach_id, ending_id, int(life))
	return {"ok": true, "ach": ach_id, "first": first, "reason": ""}


func is_unlocked(ach_id: String) -> bool:
	return unlocked.has(ach_id)


func get_unlocked_ids() -> Array[String]:
	var out: Array[String] = []
	for k in unlocked:
		out.append(str(k))
	return out


## 仅测试/设置页用：清空本进程内解锁记录（stub 后端无远端状态可清）
func reset_local() -> void:
	unlocked.clear()
	stub_log.clear()


## 后端解锁。stub：print + stub_log。Steamworks 实装批在此分支替换：
##   "steam": Steam.setAchievement(ach_id) + Steam.storeStats()（GodotSteam 接口，届时对文档）
func _unlock_backend(ach_id: String, ending_id: String) -> bool:
	match backend:
		"stub":
			var line := "unlock %s (ending=%s)" % [ach_id, ending_id]
			stub_log.append(line)
			print("[ACH][stub] %s" % line)
			return true
		_:
			# TODO(steamworks)：接入 GodotSteam 后实现；失败返回 false 走 backend_refused
			stub_log.append("backend '%s' not implemented" % backend)
			return false
