extends SceneTree
## Steamworks 准备批验收（headless）：
##   Godot --headless --path godot --script res://tools/verify_achievements.gd
## 1) 成就表↔endings.json 一一对应（键集合相等 / API Name 命名规范 / 字段齐）
## 2) 成就骨架打点：13 结局全 notify → 全解锁 + 信号全触发 + stub 流水；重复去重；未知结局拒
## 3) 附：cloud_save_adapter 冒烟（blob 往返一致 / 各校验分支 / stub 上传下载）

const ACH_PATH := "res://data/endings.json"


func _initialize() -> void:
	var fails: Array[String] = []

	var AchScript := preload("res://scripts/achievements.gd")
	var CloudScript := preload("res://scripts/cloud_save_adapter.gd")

	# ---- 1) 成就表 ↔ endings.json 一一对应 ----
	var f := FileAccess.open(ACH_PATH, FileAccess.READ)
	if f == null:
		printerr("FAIL  endings.json 打不开")
		quit(1)
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	var endings: Dictionary = {}
	if parsed is Dictionary and (parsed as Dictionary).get("endings") is Dictionary:
		endings = (parsed as Dictionary).get("endings")
	var table: Dictionary = AchScript.ENDING_ACH
	if endings.size() != 13:
		fails.append("endings.json 结局数=%d ≠ 13" % endings.size())
	if table.size() != 13:
		fails.append("ENDING_ACH 成就数=%d ≠ 13" % table.size())
	for eid in endings.keys():
		if not table.has(eid):
			fails.append("结局 %s 无对应成就" % str(eid))
	for eid in table.keys():
		if not endings.has(eid):
			fails.append("成就键 %s 不在 endings.json（多映射）" % str(eid))
	var rx := RegEx.new()
	rx.compile("^[a-z][a-z0-9_]*$")
	var seen_ach_ids: Dictionary = {}
	for eid in table:
		var def: Dictionary = table[eid]
		var aid := str(def.get("id", ""))
		if rx.search(aid) == null:
			fails.append("成就 API Name 不合规: %s → %s" % [str(eid), aid])
		if seen_ach_ids.has(aid):
			fails.append("成就 API Name 重复: %s" % aid)
		seen_ach_ids[aid] = true
		if str(def.get("name", "")).is_empty() or str(def.get("desc", "")).is_empty():
			fails.append("成就 %s 缺 name/desc" % aid)
		if AchScript.ending_to_ach(str(eid)) != aid:
			fails.append("ending_to_ach 映射错: %s" % str(eid))
	if AchScript.ending_to_ach("not_an_ending") != "":
		fails.append("未知结局应映射空串")

	# ---- 2) 打点骨架（stub） ----
	var ach = AchScript.new()
	if ach.backend != "stub":
		fails.append("缺省后端应为 stub")
	var sig_count := {"n": 0, "last": ""}
	ach.achievement_unlocked.connect(func(aid: String, eid: String, life: int) -> void:
		sig_count.n = int(sig_count.n) + 1
		sig_count.last = "%s|%s|%d" % [aid, eid, life])
	var order: Array = endings.keys()
	order.sort()
	var first_cnt := 0
	for eid in order:
		var r: Dictionary = ach.notify_ending(str(eid), 3)
		if not bool(r.get("ok")):
			fails.append("notify(%s) 返回 ok=false: %s" % [str(eid), str(r.get("reason"))])
		elif bool(r.get("first")):
			first_cnt += 1
	if first_cnt != 13:
		fails.append("首次解锁数=%d ≠ 13" % first_cnt)
	if ach.unlocked.size() != 13:
		fails.append("unlocked 数=%d ≠ 13" % ach.unlocked.size())
	if int(sig_count.n) != 13:
		fails.append("信号触发 %d 次 ≠ 13" % int(sig_count.n))
	var spot: Dictionary = ach.unlocked.get("judges_favor", {})
	if str(spot.get("ending", "")) != "judge" or int(spot.get("life", 0)) != 3:
		fails.append("judges_favor 记录错: %s" % str(spot))
	if not ach.is_unlocked("desk_at_2347"):
		fails.append("is_unlocked(desk_at_2347) 应为 true")
	if ach.stub_log.size() != 13:
		fails.append("stub 流水 %d 条 ≠ 13（stub 打点未触发）" % ach.stub_log.size())
	# 重复通知去重
	var again: Dictionary = ach.notify_ending("perfect", 9)
	if bool(again.get("first")) or not bool(again.get("ok")):
		fails.append("重复 notify 应 first=false/ok=true")
	if ach.unlocked.size() != 13 or int(sig_count.n) != 13:
		fails.append("重复通知后计数应不变")
	# 未知结局拒
	var bad: Dictionary = ach.notify_ending("nope", 1)
	if bool(bad.get("ok")) or str(bad.get("reason")) != "unknown_ending":
		fails.append("未知结局应 ok=false/unknown_ending")
	if ach.unlocked.size() != 13:
		fails.append("未知结局不该入库")
	ach.reset_local()
	if not ach.unlocked.is_empty() or not ach.stub_log.is_empty():
		fails.append("reset_local 未清空")

	# ---- 3) cloud_save_adapter 冒烟 ----
	var cloud = CloudScript.new()
	var meta := {"version": 10, "life": 7, "endings": [{"life": 1, "id": "perfect"}], "habits": ["listen"]}
	var run := {"version": 10, "round": 12.0, "phase": "daily", "board": []}
	var blob: Dictionary = cloud.make_blob(meta, run, 10)
	for k in ["fmt", "blobVersion", "engineVersion", "savedAt", "deviceId", "payload", "payloadMd5"]:
		if not blob.has(k):
			fails.append("blob 缺字段 %s" % k)
	if int(blob.get("engineVersion", 0)) != 10 or int(blob.get("blobVersion", 0)) != 1:
		fails.append("blob 版本戳错: %s" % str(blob.get("engineVersion")))
	var text := cloud.serialize_blob(blob)
	var back: Dictionary = cloud.parse_blob(text)
	if not bool(back.get("ok")):
		fails.append("blob 往返 parse 失败: %s" % str(back.get("error")))
	else:
		var b2: Dictionary = back.get("blob")
		var p2: Dictionary = b2.get("payload")
		if Dictionary(p2.get("meta")).get("life") != 7 or int(Dictionary(p2.get("run")).get("round")) != 12:
			fails.append("blob 往返 payload 不一致")
	# 空 run（局中无档）合法
	if not bool(cloud.parse_blob(cloud.serialize_blob(cloud.make_blob(meta, {}, 10))).get("ok")):
		fails.append("空 run blob 应合法")
	# 校验分支
	if str(cloud.parse_blob("{{{nope").get("error")) != "bad_json":
		fails.append("坏 JSON 应 bad_json")
	var evil: Dictionary = blob.duplicate(true)
	evil.fmt = "other_game"
	if str(cloud.parse_blob(cloud.serialize_blob(evil)).get("error")) != "bad_fmt":
		fails.append("错 fmt 应 bad_fmt")
	var tamper: Dictionary = blob.duplicate(true)
	Dictionary(tamper.payload).meta.life = 99.0
	if str(cloud.parse_blob(cloud.serialize_blob(tamper)).get("error")) != "checksum_mismatch":
		fails.append("篡改 payload 应 checksum_mismatch")
	var oldv: Dictionary = blob.duplicate(true)
	oldv.blobVersion = 99
	if str(cloud.parse_blob(cloud.serialize_blob(oldv)).get("error")) != "bad_blob_version":
		fails.append("错 blobVersion 应 bad_blob_version")
	# stub 上传/下载
	if not bool(cloud.upload_blob(blob).get("ok")):
		fails.append("stub upload 应 ok")
	var dl: Dictionary = cloud.download_blob()
	if not bool(dl.get("ok")) or Dictionary(Dictionary(dl.get("blob")).get("payload")).get("meta").get("life") != 7:
		fails.append("stub download 往返失败")
	var empty_cloud = CloudScript.new()
	if str(empty_cloud.download_blob().get("error")) != "empty":
		fails.append("无上传历史应 empty")
	if cloud.stub_log.size() < 1:
		fails.append("cloud stub 流水为空")

	if fails.is_empty():
		print("Steamworks 准备批验收：全部通过 ✓（成就 13 对应 + stub 打点 + 云 blob 往返）")
		quit(0)
	else:
		for x in fails:
			printerr("FAIL  %s" % x)
		print("Steamworks 准备批验收：失败 %d 项" % fails.size())
		quit(1)
