extends SceneTree
func _initialize() -> void:
	var ConfigLoaderScript := preload("res://scripts/config_loader.gd")
	var cfg = ConfigLoaderScript.new()
	var EngineScript := preload("res://scripts/engine.gd")
	var F = EngineScript.new(cfg.files)
	var rng_obj = load("res://scripts/rng.gd").new(1234)
	var rng := Callable(rng_obj, "next")
	var meta: Dictionary = F.default_meta()
	var cr: Dictionary = F.create_run(meta, rng)
	var s: Dictionary = cr.state
	if s.phase == "story":
		F.begin_life(s, rng)
	print("weekCourses=", s.get("weekCourses"))
	print("course_n=", (s.get("weekCourses") as Array).size())
	quit(0)
