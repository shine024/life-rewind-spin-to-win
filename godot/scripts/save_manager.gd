extends RefCounted
## SaveManager — T3 存档系统（schema 同 web：localStorage fmr_run_v9 / fmr_meta_v9 → Godot user://）
## 语义与 web/app.js loadMeta/saveRun/loadRun 逐条对齐：
##   run  = 整份局内 state，校验 version==F.VERSION（引擎单一来源；V10 旧档拒载开新世）/ board 25 格 / phase 存在；phase=='result' 时不保存
##   meta = defaultMeta() 清洗合并（hobbies/habits/negativeHabits/methods/bag/counters/exp/prep… 字段级防脏）

const RUN_PATH := "user://fmr_run_v9.json"
const META_PATH := "user://fmr_meta_v9.json"

var F  # FmrEngine 实例（default_meta/常量/表）


func _init(engine) -> void:
	F = engine


# ============ 底层读写 ============
static func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var raw := f.get_as_text()
	f.close()
	if raw.is_empty():
		return null
	return JSON.parse_string(raw)


static func _write_json(path: String, data) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	return true


static func _rm(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# ============ meta（跨世） ============
func load_meta() -> Dictionary:
	var m: Variant = _read_json(META_PATH)
	if m is Dictionary and not (m as Dictionary).is_empty():
		var merged: Dictionary = sanitize_meta(m)
		# V11 R10-2：老档一次性知识归一化（立即落盘防重复打折）
		if F.knowledge_normalize(merged):
			save_meta(merged)
		return merged
	return F.default_meta()


func save_meta(meta: Dictionary) -> bool:
	return _write_json(META_PATH, meta)


func sanitize_meta(m: Dictionary) -> Dictionary:
	var d: Dictionary = F.default_meta()
	var merged: Dictionary = {}
	for k in d:
		merged[k] = d[k]
	for k in m:
		merged[k] = m[k]
	# 字段级清洗（对齐 app.js loadMeta）
	var hobi: Array = []
	if m.get("hobbies") is Array:
		for h in m.hobbies:
			if F.HOBBIES.has(h):
				hobi.append(h)
	merged.hobbies = hobi
	var hab: Array = []
	if m.get("habits") is Array:
		for h in m.habits:
			if F.HABITS.has(h):
				hab.append(h)
	merged.habits = hab
	var neg: Array = []
	if m.get("negativeHabits") is Array:
		for h in m.negativeHabits:
			if F.NEG_HABITS.has(h):
				neg.append(h)
	merged.negativeHabits = neg
	var methods_in: Array = m.get("methods") if m.get("methods") is Array else []
	if not methods_in.is_empty():
		var mout: Array = []
		for x in methods_in:
			if x is Dictionary and F.METHODS.has(x.get("id")):
				mout.append({
					"id": x.id,
					"lv": clamp(float(x.get("lv") if x.get("lv") != null else 1.0), 1.0, float(F.METHODS[x.id].maxLv)),
					"progress": float(x.get("progress") if x.get("progress") != null else 0.0),
				})
		merged.methods = mout
	var eq_in: Array = m.get("equippedMethods") if m.get("equippedMethods") is Array else []
	var eq_out: Array = []
	for id in eq_in:
		var has := false
		for x in merged.methods:
			if x.id == id:
				has = true
				break
		if has:
			eq_out.append(id)
	merged.equippedMethods = eq_out if not eq_out.is_empty() else d.equippedMethods
	merged.equipSlots = clamp(float(m.get("equipSlots") if m.get("equipSlots") != null else 2.0), 2.0, 4.0)
	var bag: Dictionary = m.get("bag") if m.get("bag") is Dictionary else {}
	var placed_in: Array = bag.get("placed") if bag.get("placed") is Array else []
	var placed: Array = []
	for p in placed_in:
		if p is Dictionary and F.BAG_EQUIPS.has(p.get("id")):
			placed.append({
				"id": p.id, "x": float(p.get("x") if p.get("x") != null else 0.0),
				"y": float(p.get("y") if p.get("y") != null else 0.0),
				"rot": 1 if p.get("rot") else 0,
				"prof": float(p.get("prof") if p.get("prof") != null else 0.0),
			})
	merged.bag = {"level": clamp(float(bag.get("level") if bag.get("level") != null else 0.0), 0.0, 4.0), "placed": placed}
	var cnt: Dictionary = {}
	for k in d.counters:
		cnt[k] = d.counters[k]
	var mc: Dictionary = m.get("counters") if m.get("counters") is Dictionary else {}
	for k in mc:
		cnt[k] = mc[k]
	merged.counters = cnt
	var carry: Dictionary = {}
	for k in d.statsCarry:
		carry[k] = d.statsCarry[k]
	var msc: Dictionary = m.get("statsCarry") if m.get("statsCarry") is Dictionary else {}
	for k in msc:
		carry[k] = msc[k]
	merged.statsCarry = carry
	var exp: Dictionary = {}
	for k in d.exp:
		exp[k] = d.exp[k]
	var me: Dictionary = m.get("exp") if m.get("exp") is Dictionary else {}
	for k in me:
		exp[k] = me[k]
	merged.exp = exp
	merged.prep = clamp(float(m.get("prep") if m.get("prep") != null else 0.0), 0.0, F.PREP_MAX)
	merged.thinking = clamp(float(m.get("thinking") if m.get("thinking") != null else 0.0), 0.0, 100.0)
	merged.habitTrack = m.get("habitTrack") if m.get("habitTrack") is Dictionary else {}
	merged.genericTrack = m.get("genericTrack") if m.get("genericTrack") is Dictionary else {}
	merged.negativeTrack = m.get("negativeTrack") if m.get("negativeTrack") is Dictionary else {}
	# V10.2 局内字段
	var eraf: Array = []
	if m.get("eraFlags") is Array:
		for f in m.eraFlags:
			if f is String and f != "":
				eraf.append(f)
	merged.eraFlags = eraf
	merged.sarsWeeks = max(0.0, F._num(m.get("sarsWeeks")))
	merged.weekEventUp = true if m.get("weekEventUp") else false
	if m.get("lastTierRank") != null:
		merged.lastTierRank = max(0.0, F._num(m.get("lastTierRank")))
	else:
		merged.lastTierRank = null
	merged.cineFast = true if m.get("cineFast") else false
	merged.uiPro = true if m.get("uiPro") else false
	# R1 家庭物品
	var fami: Array = []
	if m.get("familyItems") is Array:
		for fi in m.familyItems:
			if fi is String and F.FAMILY_ITEMS.has(fi):
				fami.append(fi)
	merged.familyItems = fami
	merged.houseOwned = true if m.get("houseOwned") else false
	merged.bestTierRank = float(m.get("bestTierRank") if m.get("bestTierRank") != null else 0.0)
	merged.bestTierName = str(m.get("bestTierName") if m.get("bestTierName") != null else "")
	merged.runs = float(m.get("runs") if m.get("runs") != null else 0.0)
	merged.version = F.VERSION   # V14 v2：版本单一来源=引擎（9→10 旧档拒载开新世）
	return merged


# ============ run（局内） ============
func save_run(state: Dictionary) -> bool:
	if state.is_empty() or state.get("phase") == "result":
		return false
	return _write_json(RUN_PATH, state)


## V13 修复批 P1③（视觉审计 V3）：拒载原因记录——版本不符/结构损坏分别记，标题页读此给玩家可见提示
## （此前拒载 return null 静默，玩家视角=升级后存档凭空蒸发）。旧档保留在磁盘不动（每次进标题重复拒载可接受）。
var last_reject := {}   # {"reason": "version"|"corrupt", "version": <档内版本>}；成功读档后清空


func load_run():
	var s: Variant = _read_json(RUN_PATH)
	last_reject = {}
	if s is Dictionary and not (s as Dictionary).is_empty():
		var sd: Dictionary = s
		if int(sd.get("version")) == F.VERSION and sd.get("board") is Array and sd.board.size() == 25 and sd.get("phase") != null:
			return sd
		last_reject = {"reason": "version" if int(sd.get("version")) != F.VERSION else "corrupt", "version": int(sd.get("version", 0))}
	elif FileAccess.file_exists(RUN_PATH):
		# 登记项修复(fixexamui §八①):文件在盘但 JSON 解析失败/空文件——同样记 corrupt,
		# 让标题拒载弹层覆盖全部拒载路径(此前这类文件 load_run 返回 null 且 last_reject 为空,按下继续无提示)。
		last_reject = {"reason": "corrupt", "version": 0}
	return null


func clear_run() -> void:
	_rm(RUN_PATH)


## B35 标题「清除存档」：meta 全删（结局图鉴/跨世进度一并清；设置文件不在本管）
func clear_meta() -> void:
	_rm(META_PATH)


func has_run() -> bool:
	return load_run() != null
