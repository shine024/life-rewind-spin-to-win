extends Node
## Config — 全局配置单例（autoload）
## 用法：Config.d("subjects") / Config.arr("questions") / Config.count("subjects") / Config.VERSION

const ConfigLoaderScript := preload("res://scripts/config_loader.gd")

var loader
var VERSION := 9


func _ready() -> void:
	loader = ConfigLoaderScript.new()
	if not loader.errors.is_empty():
		push_error("ConfigLoader 加载错误: %s" % str(loader.errors))


func data(key: String) -> Variant:
	return loader.files.get(key)


func d(key: String) -> Dictionary:
	return loader.d(key)


func arr(key: String) -> Array:
	return loader.arr(key)


func count(key: String) -> int:
	return loader.count(key)


func count_at(key: String, dot_path: String) -> int:
	return loader.count_at(key, dot_path)
