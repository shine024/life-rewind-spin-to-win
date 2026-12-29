extends RefCounted
## CloudSaveAdapter — 云存档适配层（骨架 / Steamworks 准备批）
## 职责：把 SaveManager 产出的快照（meta / run Dictionary）打包为可上传 blob（JSON 文本），
##   带格式戳 + 版本戳 + 时间戳 + 设备戳 + payload 校验和；下行解析校验。
## 本批不装 SDK、不加依赖：上传/下载走 stub（内存镜像），headless 可测。
## 不改 save_manager.gd：入参即 save_manager.load_meta() / load_run() 的返回值
##   （meta 恒有值；run 为 {} 表示局中无档，云端只同步 meta）。

const BLOB_FMT := "fmr_cloud"
const BLOB_VERSION := 1

## "stub"（本批缺省，download 返回最近一次 upload 的内存镜像）| "steam"（实装批替换）
var backend: String = "stub"
## stub 后端上传流水（headless 验收用）
var stub_log: Array[String] = []
## stub 后端内存镜像：key = 上传 slot（本批恒 "_"），value = 序列化文本
var _stub_store: Dictionary = {}


## 打包可上传 blob。engine_version 必须传引擎 F.VERSION（存档版本单一来源=引擎，
## 与 save_manager.gd「旧档拒载开新世」同一判定口径）。
## 返回的 blob 即规范文档 docs/steamworks_cloud_save.md 中的表结构。
func make_blob(meta: Dictionary, run: Dictionary, engine_version: int) -> Dictionary:
	var payload := {"meta": meta, "run": run}
	var blob := {
		"fmt": BLOB_FMT,
		"blobVersion": BLOB_VERSION,
		"engineVersion": int(engine_version),
		"savedAt": float(Time.get_unix_time_from_system()),
		"deviceId": _device_id(),
		"payload": payload,
	}
	# 校验和：对 payload 的 JSON 归一化文本取 md5（见 _norm_md5）。仅防传输截断/手改；
	# 正式对接后可依赖 Steam Cloud 自带完整性，此字段保留作本地兜底（见文档「校验和」一节）。
	blob["payloadMd5"] = _norm_md5(payload)
	return blob


## 归一化校验文本：stringify∘parse∘stringify。直接 stringify 会把 int 序列化成
## "10" 而下载端 parse 回来已变 10.0（Godot JSON 数字一律 float），两端 md5 必失配；
## 归一化一遍让两端基于同一表示。
static func _norm_md5(payload: Dictionary) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(payload))).md5_text()


## blob → 上传文本（JSON 一行）
func serialize_blob(blob: Dictionary) -> String:
	return JSON.stringify(blob)


## 上传文本 → blob。校验：JSON / fmt / blobVersion / payloadMd5。
## 返回 {"ok": bool, "blob": Dictionary, "error": String}
## 注意：不校验 engineVersion 是否等于本机引擎版本——版本差按旧档策略处理，
## 决策归冲突合并层（本批 TODO，见文档「冲突合并」一节）。
func parse_blob(text: String) -> Dictionary:
	var raw: Variant = JSON.parse_string(text)
	if not (raw is Dictionary):
		return {"ok": false, "blob": {}, "error": "bad_json"}
	var blob: Dictionary = raw
	if str(blob.get("fmt", "")) != BLOB_FMT:
		return {"ok": false, "blob": {}, "error": "bad_fmt"}
	if int(blob.get("blobVersion", 0)) != BLOB_VERSION:
		return {"ok": false, "blob": {}, "error": "bad_blob_version"}
	var payload: Variant = blob.get("payload")
	if not (payload is Dictionary):
		return {"ok": false, "blob": {}, "error": "bad_payload"}
	var p: Dictionary = payload
	if str(blob.get("payloadMd5", "")) != _norm_md5(p):
		return {"ok": false, "blob": {}, "error": "checksum_mismatch"}
	if not (p.get("meta") is Dictionary):
		return {"ok": false, "blob": {}, "error": "bad_meta"}
	return {"ok": true, "blob": blob, "error": ""}


## 上传。stub：写入内存镜像并返回 ok；Steamworks 实装批替换为
##   Steam fileWrite / Remote Storage 共享目录（届时按 docs/steamworks_cloud_save.md 接线）。
## 返回 {"ok": bool, "error": String}
func upload_blob(blob: Dictionary) -> Dictionary:
	match backend:
		"stub":
			var text := serialize_blob(blob)
			_stub_store["_"] = text
			stub_log.append("upload %dB savedAt=%s" % [text.length(), str(blob.get("savedAt"))])
			print("[CLOUD][stub] %s" % stub_log[stub_log.size() - 1])
			return {"ok": true, "error": ""}
		_:
			# TODO(steamworks)：接入后失败须返回 ok=false 供调用方保留本地档
			stub_log.append("backend '%s' not implemented" % backend)
			return {"ok": false, "error": "backend_not_implemented"}


## 下载最近云端快照。stub：返回内存镜像解析结果（无上传历史 → ok=false "empty"）。
## 返回 {"ok": bool, "blob": Dictionary, "error": String}
func download_blob() -> Dictionary:
	match backend:
		"stub":
			if not _stub_store.has("_"):
				return {"ok": false, "blob": {}, "error": "empty"}
			return parse_blob(str(_stub_store["_"]))
		_:
			# TODO(steamworks)：Steam fileRead/Exists；云端无档返回 ok=false "empty"（≠错误）
			return {"ok": false, "blob": {}, "error": "backend_not_implemented"}


# ============ 冲突合并（本批 TODO，不实现） ============
## TODO(steamworks) 冲突合并策略：云端 blob 与本地 user:// 档并存时如何取舍。
## 候选（届时评审拍板，选定后在此落实现 + 补验收）：
##   A. savedAt 新者胜 —— 简单可靠；代价：慢设备同步延迟时新进度可能被旧档覆盖，
##      且 endings 图鉴可能回退（回退对单机重开游戏伤害有限）。
##   B. 字段级合并（推荐起点）—— meta 数值取 max（life/runs/exp/prep…）、
##      endings 取并集、methods 取高等级、bag/counters 按 updated 时间戳逐键；
##      run 整体取 savedAt 新者（局内态不可拆）。实现成本高，需引擎侧只读校验。
##   C. 双档保留 + 弹窗让玩家选 —— 最稳，但需 UI（表现层，另批）。
## 无论选哪个：合并前必须过 sanitize_meta 清洗（防云端脏数据），engineVersion 低于
## 本机 F.VERSION 的 blob 走「旧档拒载开新世」同款策略，禁止直接覆盖本地。


# ============ 内部 ============
## 设备标识：本批用 OS 唯一 ID 的十六进制文本（Windows=headcode），仅供冲突日志/调试展示，
## 不作为合并依据。实装批如需稳定跨重装标识，届时换 SteamID（文档已注）。
func _device_id() -> String:
	var uid: Variant = OS.get_unique_id()
	return str(uid).md5_text().substr(0, 8)
