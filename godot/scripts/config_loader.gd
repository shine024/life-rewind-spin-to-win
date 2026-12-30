extends RefCounted
## ConfigLoader — res://data/*.json 自动扫描加载（T1）
## 网页母版 V9 冻结数据，加载后供规则引擎/界面直接读取。
## 注意：Godot JSON 解析数字一律为 float，引擎侧取用时按需 int()。

const VERSION := 13 # V12 日循环批 1:随引擎版本(verify_config VERSION 期望单一来源对齐)
const DATA_DIR := "res://data"

## 文件名（不含 .json）-> 解析结果（Dictionary 或 Array）
var files := {}
## 加载过程中的错误（验收必须为空）
var errors: Array[String] = []


func _init() -> void:
	_scan()


func _scan() -> void:
	var dir := DirAccess.open(DATA_DIR)
	if dir == null:
		errors.append("data 目录不存在: %s" % DATA_DIR)
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var key := fname.get_basename()
			var path := "%s/%s" % [DATA_DIR, fname]
			var raw := FileAccess.get_file_as_string(path)
			if raw.is_empty() and not FileAccess.file_exists(path):
				errors.append("读取失败: %s" % path)
			else:
				var parsed: Variant = JSON.parse_string(raw)
				if parsed == null:
					errors.append("JSON 解析失败: %s" % path)
				else:
					files[key] = parsed
		fname = dir.get_next()
	dir.list_dir_end()


## 整份文件（root 为 Dictionary）
func d(key: String) -> Dictionary:
	var v: Variant = files.get(key)
	return v if v is Dictionary else {}


## 整份文件（root 为 Array，如 questions）
func arr(key: String) -> Array:
	var v: Variant = files.get(key)
	return v if v is Array else []


## 按 "a.b.c" 路径取嵌套值
func get_at(key: String, dot_path: String) -> Variant:
	var v: Variant = files.get(key)
	for part in dot_path.split("."):
		if v is Dictionary:
			v = v.get(part)
		else:
			return null
	return v


## 顶层条目数（dict.size() 或 array.size()）
func count(key: String) -> int:
	var v: Variant = files.get(key)
	if v is Dictionary:
		return v.size()
	if v is Array:
		return v.size()
	return -1


## "文件名.嵌套路径" 条目数，如 count_at("items", "equips")
func count_at(key: String, dot_path: String) -> int:
	var v: Variant = get_at(key, dot_path)
	if v is Dictionary:
		return v.size()
	if v is Array:
		return v.size()
	return -1
