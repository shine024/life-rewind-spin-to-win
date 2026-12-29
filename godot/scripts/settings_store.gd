extends RefCounted
## SettingsStore — B35 设置（设备级，不属于 meta / run，不影响 parity）
## schema：{"version": 1, "volume": 70, "fullscreen": false} → user://fmr_settings_v1.json
## 音量走 Master 总线（现有音效全走 Master）；全屏走 window.mode（F11 与设置页共用本函数）

const SETTINGS_PATH := "user://fmr_settings_v1.json"
const DEFAULT_VOLUME := 70

var volume: int = DEFAULT_VOLUME
var fullscreen: bool = false


func load_defaults() -> void:
	## 重读盘（损坏/非法 → 回默认）
	volume = DEFAULT_VOLUME
	fullscreen = false
	var v: Variant = _read()
	if v is Dictionary:
		var d: Dictionary = v
		if d.get("volume") is float or d.get("volume") is int:
			volume = clampi(int(float(d.volume)), 0, 100)
		if d.get("fullscreen") is bool:
			fullscreen = d.fullscreen
	apply()


func load_and_apply() -> void:
	load_defaults()


func set_volume(v: float) -> void:
	volume = clampi(int(roundf(v)), 0, 100)
	apply_volume()
	save()


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	apply_fullscreen()
	save()


## 与 F11 共用：标题设置页 / 标题 F11 / 局内 F11 三处都调这里
func apply_fullscreen() -> void:
	var w := Engine.get_main_loop()
	if w is SceneTree and (w as SceneTree).root != null:
		(w as SceneTree).root.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED


func set_ui_pro(on: bool) -> void:
	## 系统入口显隐（渐进解锁 / 全部显示）——meta 层字段，经 SV.save_meta 落盘
	var G = _game()
	if G == null:
		return
	# 标题态内存 meta 可能未载（Game.meta 为空 dict）：先从盘读，防覆盖
	if G.meta.is_empty():
		G.meta = G.SV.load_meta()
	G.meta.uiPro = on
	G.SV.save_meta(G.meta)


## 恢复默认：只重置音量与全屏，不动 meta.uiPro
func reset_audio_video() -> void:
	volume = DEFAULT_VOLUME
	fullscreen = false
	apply()
	save()


func apply() -> void:
	apply_volume()
	apply_fullscreen()


func apply_volume() -> void:
	var idx := AudioServer.get_bus_index("Master")
	if idx < 0:
		idx = 0
	if volume <= 0:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(float(volume) / 100.0))


func save() -> bool:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"version": 1, "volume": volume, "fullscreen": fullscreen}))
	f.close()
	return true


# ============ 内部 ============
func _read() -> Variant:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return null
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return null
	var raw := f.get_as_text()
	f.close()
	if raw.is_empty():
		return null
	return JSON.parse_string(raw)


func _game():
	## --script 模式无 autoload：从 root 找 Game 节点
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var nodes := (loop as SceneTree).root.get_node_or_null("Game")
		return nodes
	return null
