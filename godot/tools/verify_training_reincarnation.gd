extends SceneTree
## Git Bash on Windows, from the repo root. Use a new directory for every run:
##   scratch=$(mktemp -d "${TMPDIR:-/tmp}/godot-training-reincarnation.XXXXXX")
##   APPDATA=$(cygpath -am "$scratch") D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe --headless --path godot --script res://tools/verify_training_reincarnation.gd
## Exit: 0 passed, 1 regression, 2 invalid setup or timeout.

const MAIN := "res://scenes/main.tscn"
const TITLE := "res://scenes/title.tscn"
const CERT := "BtnDock/Row/btn_certificate"
const CONTINUE := "BtnDock/Row/btn_continue"
const SEED := 4242

var G
var checks := 0
var failures := 0


func _initialize() -> void:
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path().trim_suffix("/")
	var user_dir := ProjectSettings.globalize_path("user://").replace("\\", "/").simplify_path().trim_suffix("/")
	if not appdata.get_file().begins_with("godot-training-reincarnation.") or not DirAccess.dir_exists_absolute(appdata) \
			or not user_dir.to_lower().begins_with(appdata.to_lower() + "/"):
		_setup_error("Use a fresh godot-training-reincarnation.* APPDATA; resolved user:// is %s" % user_dir)
		return
	for file in ["fmr_run_v9.json", "fmr_meta_v9.json", "fmr_settings_v1.json"]:
		if FileAccess.file_exists("user://" + file):
			_setup_error("Refusing to overwrite existing %s" % file)
			return
	print("Isolated APPDATA = %s" % appdata)
	print("Isolated user:// = %s" % user_dir)
	await process_frame
	create_timer(20.0).timeout.connect(_setup_error.bind("Test timed out"))
	G = root.get_node_or_null("Game")
	if G == null:
		var game_script := load("res://scripts/game.gd") as Script
		if game_script == null or not game_script.can_instantiate():
			_setup_error("Game script could not be loaded")
			return
		G = game_script.new()
		G.name = "Game"
		root.add_child(G)
	if G.F == null or G.SV == null:
		_setup_error("Game did not initialize")
		return
	for path in ["res://scripts/ui/main_ui.gd", "res://scripts/ui/title_ui.gd"]:
		var ui := load(path) as Script
		if ui == null or not ui.can_instantiate():
			_setup_error("UI script could not be loaded: %s" % path)
			return
	root.content_scale_size = Vector2i(1280, 720)
	_test_thresholds()
	await _test_retrain_and_title()
	await _test_ending_primary()
	if is_instance_valid(current_scene):
		unload_current_scene()
	await _frames()
	print("TRAINING_REINCARNATION: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _test_thresholds() -> void:
	for mindset in ["healthy", "struggle", "burnout"]:
		for score in [74, 75, 100]:
			var expected: bool = score >= 75 and mindset != "burnout"
			_expect(G.training_passed({"lifeScore": score, "mindset": mindset}) == expected,
				"training_passed(%d, %s) = %s" % [score, mindset, expected])
	_expect(not G.training_passed({"lifeScore": 100}), "missing mindset cannot qualify")
	_expect(not G.claim_training_certificate(), "cannot claim a missing certificate")
	_expect(not G.finish_reincarnation_ceremony(), "cannot finish an unclaimed ceremony")


func _test_retrain_and_title() -> void:
	if not await _qualified_report():
		return
	var ending := _layer("EndingLayer")
	var original: Dictionary = G.training_certificate().duplicate(true)
	_expect(not G.finish_reincarnation_ceremony(), "unclaimed qualification cannot complete the ceremony")
	if not _click(_meta_button(ending, "retrain"), "click EndingLayer.retrain"):
		return
	await _frames()
	if not await _skip_film("voluntary retraining shows its epilogue"):
		return
	var keep := _layer("KeepLayer")
	if not _expect(_shown(keep), "retrain epilogue opens knowledge carry"):
		return
	if not _click(_find_button(keep, "不选免修"), "confirm retraining without an exempt subject"):
		return
	await _frames()
	var ok_prologue := _expect(_shown(_layer("PrologueLayer")), "retrain: prologue shown")
	var ok_phase := _expect(G.state.get("phase") == "story", "retrain: phase=story")
	var ok_life := _expect(int(G.meta.get("life", 0)) == 2, "retrain: meta.life==2")
	var ok_vol := _expect(int(G.meta.get("trainingVoluntaryRound", 0)) == 2, "retrain: trainingVoluntaryRound==2")
	if not (ok_prologue and ok_phase and ok_life and ok_vol):
		return
	if not _click(_find_button(_layer("PrologueLayer"), "跳过序章"), "skip the new prologue to save its first playable week"):
		return
	await _frames()
	var active_run = G.SV.load_run()
	var run_bytes := _run_bytes()
	if not _expect(active_run is Dictionary and active_run.get("phase") == "daily" and not run_bytes.is_empty(),
			"voluntary retraining has an active daily checkpoint"):
		return
	var stored := _disk_certificate()
	_expect(stored == _normalized(original), "unclaimed certificate survives voluntary retraining unchanged")
	if not await _restart_to_title() or not await _open_title_certificate():
		return
	_expect(not _shown(_layer("EpilogueLayer")) and _disk_certificate() == stored,
		"opening the certificate page does not claim it")
	if not _click(_meta_button(_layer("EndingLayer"), "back"), "return from the unclaimed certificate page"):
		return
	await _frames()
	if not _in_scene(TITLE, "certificate Back returns to title"):
		return
	_expect(_run_bytes() == run_bytes, "viewing and leaving an unclaimed certificate leaves run bytes unchanged")
	if not await _open_title_certificate():
		return
	if not _click(_meta_button(_layer("EndingLayer"), "next"), "claim via the certificate page's EndingLayer.next"):
		return
	await _frames()
	if not _expect(_shown(_layer("EpilogueLayer")), "claim starts the reincarnation film"):
		return
	_expect(_certificate_flags(true, false), "claim persists before the film completes")
	_expect(_run_bytes() == run_bytes, "claim does not rewrite the active run")
	# Simulate an exit mid-film: discard memory, keep disk, and reopen through the real title CTA.
	if not await _restart_to_title() or not await _open_title_certificate():
		return
	_expect(_certificate_flags(true, false) and not _shown(_layer("EpilogueLayer")),
		"claimed but unfinished ceremony is restored after reopening")
	if not _click(_meta_button(_layer("EndingLayer"), "next"), "resume the persisted unfinished film"):
		return
	await _frames()
	if not await _skip_film("resumed reincarnation film is visible"):
		return
	_expect(_shown(_layer("EndingLayer")) and not _shown(_layer("KeepLayer")),
		"formal ceremony returns to the certificate rather than starting another training round")
	_expect(_certificate_flags(true, true), "ceremony completion persists")
	_expect(_run_bytes() == run_bytes, "resuming and completing the ceremony does not rewrite the active run")
	if not _click(_meta_button(_layer("EndingLayer"), "back"), "return from the completed certificate"):
		return
	await _frames()
	if not _in_scene(TITLE, "completed certificate Back returns to title") or not await _open_title_certificate():
		return
	_expect(_certificate_flags(true, true) and not _shown(_layer("EpilogueLayer")),
		"reopening a completed certificate preserves completion without auto-playing")
	if not _click(_meta_button(_layer("EndingLayer"), "back"), "leave the completed certificate without replaying it"):
		return
	await _frames()
	if not _in_scene(TITLE, "return to the title with an active checkpoint"):
		return
	if not _click(current_scene.get_node_or_null(CONTINUE) as Button, "title Continue resumes the active training"):
		return
	await _frames()
	if not _in_scene(MAIN, "Continue actually enters gameplay"):
		return
	_expect(G.state == active_run and _run_bytes() == run_bytes and _certificate_flags(true, true),
		"Continue restores the full prior checkpoint and completed certificate")
	await _test_later_failure()


func _test_later_failure() -> void:
	var first := _disk_certificate()
	if not await _report(74):
		return
	var ending: Dictionary = G.last_ending()
	_expect(int(ending.get("lifeScore", 0)) == 74 and int(ending.get("trainingRound", 0)) == 2
		and ending.get("voluntaryRetrain", false) and not G.training_passed(ending),
		"round 2 records an actual voluntary 74-point failure")
	_expect(_disk_certificate() == first, "failed retraining cannot replace the original certificate")
	var layer := _layer("EndingLayer")
	_expect(not _shown(_meta_button(layer, "retrain")), "unsuccessful ending does not offer voluntary retraining")
	if _click(_meta_button(layer, "next"), "click unsuccessful EndingLayer.next"):
		await _frames()
		if await _skip_film("unsuccessful ending shows the training epilogue"):
			_expect(_shown(_layer("KeepLayer")) and _disk_certificate() == first,
				"unsuccessful ending routes to knowledge carry with the prior certificate intact")


func _test_ending_primary() -> void:
	if is_instance_valid(current_scene):
		unload_current_scene()
		await _frames()
	G.wipe_saves()
	if not await _qualified_report():
		return
	if not _click(_meta_button(_layer("EndingLayer"), "next"), "click qualified EndingLayer.next directly from the new report"):
		return
	await _frames()
	if await _skip_film("qualified ending opens the formal reincarnation film"):
		_expect(_certificate_flags(true, true) and not _shown(_layer("KeepLayer")) and not G.SV.has_run(),
			"qualified ending completes the license without starting a new training save")


func _qualified_report() -> bool:
	if not await _report(75):
		return false
	var layer := _layer("EndingLayer")
	var body := layer.get_meta("body") as Label if layer.has_meta("body") else null
	_expect(_shown(body) and body.text.contains("活着不是每次都选对，是选了以后，肯为它负责。"),
		"live ending body renders the responsibility line")
	var grade_button: Button = layer.get_meta("assessment_button")
	var grade_details: Control = layer.get_meta("assessment_details")
	_expect(grade_button.visible and not grade_details.visible and grade_button.text.contains("成长总评"),
		"five-axis score is visible without crowding the report")
	grade_button.pressed.emit()
	_expect(grade_details.visible and grade_details.get_child_count() == 9,
		"expanded report lists five scores and three closing moments")
	grade_button.pressed.emit()
	var ending: Dictionary = G.last_ending()
	var disk := _disk_certificate()
	return _expect(int(ending.get("lifeScore", 0)) == 75 and ending.get("mindset") == "healthy"
		and G.training_passed(ending) and int(disk.get("round", 0)) == 1
		and disk.get("ending") == _normalized(ending) and _certificate_flags(false, false),
		"real finalize_stage persists first-round qualification at exactly 75, without claiming it")


func _report(score: int) -> bool:
	if is_instance_valid(current_scene):
		unload_current_scene()
		await _frames()
	if G.meta.is_empty():
		G.meta = G.F.default_meta()
	G.reset_ui_flags()
	G.seed_rng(SEED)
	G.meta.stageId = "senior_y3"
	G.meta.storySeen = true
	G.meta.knowledgeNorm = true
	var created: Dictionary = G.F.create_run(G.meta, G.rng)
	G.state = created.state
	var s: Dictionary = G.state
	# 批 3 适配：B27 心态修正 ±10→±6 + lifeScore 权重校准（academic×0.24/habit×0.8）后，
	# 原 fixture（th50/lg33→academic 25/22）给出 70/69 低于资格线 75——换 thinking/logic 输入重造 75/74 边界。
	for subject in s.exp:
		s.exp[subject] = 0.0
	s.thinking = 53.0 if score == 75 else 40.0
	s.logic = 100.0
	s.habits = []
	s.hobbies = []
	s.negativeHabits = []
	s.burnout = 0.0
	s.stats.stress = 30.0
	s.stats.mood = 70.0
	s.counters.classBond = 3.0
	s.track = ["physics", "chemistry", "biology"]
	s.phase = "result"
	s.examType = "gaokao"
	s.examSubjects = ["chinese", "math", "english"] + s.track
	s.stageAfter = "ending"
	s.result = {"examType": "gaokao", "scores": {"chinese": 120}, "total": 660, "full": 750,
		"tier": {"id": "u_top", "name": "验收录取", "rank": 4}}
	if not await _go(MAIN):
		return false
	if not _click(_meta_button(_layer("ResultLayer"), "after"), "confirm real result report for %d-point fixture" % score):
		return false
	await _frames()
	return _expect(_shown(_layer("EndingLayer")) and s.get("_finalized", false), "report confirmation finalizes and shows EndingLayer")


func _restart_to_title() -> bool:
	if is_instance_valid(current_scene):
		unload_current_scene()
		await _frames()
	G.state = {}
	G.meta = {}
	G.reset_ui_flags()
	G.open_reincarnation = false
	return await _go(TITLE)


func _open_title_certificate() -> bool:
	var cont := current_scene.get_node_or_null(CONTINUE) as Button
	if not _expect(_shown(cont) and not cont.disabled and G.SV.has_run(), "title Continue is available alongside the certificate"):
		return false
	if not _click(current_scene.get_node_or_null(CERT) as Button, "click title certificate with an active run"):
		return false
	await _frames()
	return _in_scene(MAIN, "title certificate enters main's certificate route") \
		and _expect(_shown(_layer("EndingLayer")) and not G.open_reincarnation
			and _shown(_meta_button(_layer("EndingLayer"), "back")) and not _shown(_layer("PrologueLayer")),
			"open_reincarnation is consumed and shows the certificate, not resumed gameplay")


func _skip_film(label: String) -> bool:
	var film := _layer("EpilogueLayer")
	if not _expect(_shown(film), label):
		return false
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = down
		root.push_input(event, true)
	await create_timer(0.50).timeout # Production fade is 0.4 seconds.
	return _expect(not _shown(film), "Esc dismisses the film after its fade")


func _certificate_flags(claimed: bool, seen: bool) -> bool:
	var live: Dictionary = G.training_certificate()
	var disk := _disk_certificate()
	return not live.is_empty() and not disk.is_empty() and live.get("claimed") == claimed \
		and live.get("ceremonySeen") == seen and disk.get("claimed") == claimed and disk.get("ceremonySeen") == seen


func _disk_certificate() -> Dictionary:
	var disk = JSON.parse_string(FileAccess.get_file_as_string(G.SV.META_PATH))
	return disk.trainingCertificate if disk is Dictionary and disk.get("trainingCertificate") is Dictionary else {}


func _normalized(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))


func _run_bytes() -> PackedByteArray:
	return FileAccess.get_file_as_bytes(G.SV.RUN_PATH)


func _go(path: String) -> bool:
	if not _expect(change_scene_to_file(path) == OK, "load %s" % path):
		return false
	await _frames()
	return _in_scene(path, "enter %s" % path)


func _in_scene(path: String, label: String) -> bool:
	return _expect(is_instance_valid(current_scene) and current_scene.scene_file_path == path, label)


func _layer(name: String) -> Control:
	return current_scene.get_node_or_null(NodePath(name)) as Control if is_instance_valid(current_scene) else null


func _meta_button(layer: Control, name: String) -> Button:
	return layer.get_meta(name) as Button if layer != null and layer.has_meta(name) else null


func _find_button(layer: Control, text: String) -> Button:
	for node in layer.find_children("*", "Button", true, false):
		var button := node as Button
		if _shown(button) and not button.is_queued_for_deletion() and button.text.contains(text):
			return button
	return null


func _shown(control: Control) -> bool:
	return is_instance_valid(control) and control.is_visible_in_tree()


func _click(button: Button, label: String) -> bool:
	if not _expect(_shown(button) and not button.disabled, label):
		return false
	var point := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.position = point
		event.global_position = point
		event.pressed = down
		root.push_input(event, true)
	return true


func _frames() -> void:
	for _i in range(3):
		await process_frame


func _expect(ok: bool, label: String) -> bool:
	checks += 1
	if ok:
		print("PASS  " + label)
	else:
		failures += 1
		printerr("FAIL  " + label)
	return ok


func _setup_error(message: String) -> void:
	printerr("TRAINING_REINCARNATION SETUP: " + message)
	quit(2)
