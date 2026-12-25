extends SceneTree
func _initialize() -> void:
	var cf := ConfigFile.new()
	var err := cf.load("res://export_presets.cfg")
	print("load err=", err, " errstr=", cf.get_error_string())
	print("sections=", cf.get_sections())
	var s: Variant = cf.get_value("preset.0", "platform", "?")
	print("platform=", s)
	quit(0)
