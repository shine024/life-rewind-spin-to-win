extends SceneTree
## Windows / Git Bash, from the repo root (use a fresh APPDATA on every run):
##   scratch=$(mktemp -d "${TMPDIR:-/tmp}/godot-secondary-ui.XXXXXX")
##   APPDATA=$(cygpath -am "$scratch") Godot --headless --path godot --script res://tools/verify_secondary_ui.gd
## For PNGs remove --headless and append `-- --capture`. Add `--small-window` for the scaled desktop view.
## Frames go to user://secondary_ui_frames/.
## Exit: 0 assertions passed, 1 regression, 2 invalid isolation/setup or timeout.

const MAIN := "res://scenes/main.tscn"
const TITLE := "res://scenes/title.tscn"
const CANVAS := Vector2i(1280, 720)
const FRAME_DIR := "user://secondary_ui_frames"
const SEED := 4242
const TAIL := "历史末尾标记"

var G  # Game is mounted manually in --script mode.
var main: Node
var capture := false
var checks := 0
var failures := 0


func _initialize() -> void:
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path().trim_suffix("/")
	var user_dir := ProjectSettings.globalize_path("user://").replace("\\", "/").simplify_path().trim_suffix("/")
	if not appdata.get_file().begins_with("godot-secondary-ui.") or not DirAccess.dir_exists_absolute(appdata) \
			or not user_dir.to_lower().begins_with(appdata.to_lower() + "/"):
		_setup_error("Refusing to run: use a fresh godot-secondary-ui.* APPDATA; user:// is %s" % user_dir)
		return
	for file in ["fmr_run_v9.json", "fmr_meta_v9.json", "fmr_settings_v1.json"]:
		if FileAccess.file_exists("user://" + file):
			_setup_error("Refusing to overwrite existing %s; use a fresh APPDATA" % file)
			return
	print("Isolated user:// = %s" % user_dir)
	capture = "--capture" in OS.get_cmdline_user_args()
	if capture and DisplayServer.get_name() == "headless":
		_setup_error("--capture requires the windowed renderer")
		return
	if capture and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FRAME_DIR)) != OK:
		_setup_error("Could not create %s" % FRAME_DIR)
		return
	await process_frame
	var watchdog := Timer.new()
	watchdog.one_shot = true
	watchdog.timeout.connect(func(): _setup_error("Secondary UI verification timed out"))
	root.add_child(watchdog)
	watchdog.start(35.0)
	G = root.get_node_or_null("Game")
	if G == null:
		G = Node.new()
		G.name = "Game"
		G.set_script(load("res://scripts/game.gd"))
		root.add_child(G)
	if G.F == null or G.SV == null:
		_setup_error("Game did not initialize")
		return
	var ui := load("res://scripts/ui/main_ui.gd") as Script
	if ui == null or not ui.can_instantiate():
		_setup_error("Main UI script could not be loaded")
		return
	root.content_scale_size = CANVAS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var small := "--small-window" in OS.get_cmdline_user_args()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if small else Window.CONTENT_SCALE_MODE_VIEWPORT
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1028, 578) if small else Vector2i(960, 540)
	await _rules_and_continue()
	await _exam_first_offer("junior_y23", "school", "zhongkao")
	await _school_bail()
	await _track_and_choice()
	await _exam_first_offer("senior_y3", "ending", "gaokao")
	await _ending_and_keep()
	await _gaokao_retry()
	await _bag()
	await _shop_limits()
	watchdog.queue_free()
	if is_instance_valid(current_scene):
		unload_current_scene()
	await _frames()
	print("SECONDARY_UI: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


# Seed a normal run before overriding only the inputs needed to exercise each UI branch.
func _fresh_main(stage_id: String, setup: Callable = Callable()) -> bool:
	if is_instance_valid(current_scene):
		unload_current_scene()
		await process_frame
	G.reset_ui_flags()
	G.seed_rng(SEED)
	G.meta = G.F.default_meta()
	G.meta.stageId = stage_id
	G.meta.storySeen = true
	var created: Dictionary = G.F.create_run(G.meta, G.rng)
	G.state = created.state
	if G.state.phase == "story":
		G.F.begin_life(G.state, G.rng)
	if setup.is_valid():
		setup.call()
	main = null
	if not _expect(change_scene_to_file(MAIN) == OK, "load main scene for %s" % stage_id):
		return false
	await _frames()
	main = current_scene
	return _expect(main != null and main.scene_file_path == MAIN, "enter main scene for %s" % stage_id)


func _report(destination: String, exam: String, rank: int, source: String = "", long_body: bool = false) -> void:
	var subjects := ["chinese", "math", "english"]
	var s: Dictionary = G.state
	s.phase = "result"
	s.stageAfter = destination
	s.examType = exam
	s.examSubjects = subjects.duplicate()
	s.exam = {"examType": exam, "subjects": subjects.duplicate(), "pool": []}
	s.makeupFrom = source
	s.makeupBail = not source.is_empty()
	s.result = {"examType": exam, "scores": {"chinese": 0}, "total": 0, "full": 1,
		"tier": {"id": "fixture", "name": "验收档位", "rank": rank}}
	if long_body:
		var gaps := PackedStringArray()
		for i in range(65):
			gaps.append("第 %02d 项报告正文滚动压力测试（与实际分数阈值无关）" % i)
		gaps.append("报告末尾标记")
		s.result.nextTier = {"tier": {"name": "验收档位"}, "gaps": gaps}


func _rules_and_continue() -> void:
	if not await _fresh_main("junior_y1"):
		return
	var saved: Dictionary = G.state.duplicate(true)
	if not _expect(G.SV.save_meta(G.meta) and G.SV.save_run(saved), "write isolated checkpoint"):
		return
	# The return action should resume the saved round, not this unsaved screen state.
	G.state.round = int(saved.round) + 1
	var sys := _meta_button(main.get_node("TopBar"), "sys_btn")
	var rules := _layer("RulesLayer")
	var confirm := _layer("ReturnTitleConfirm")
	if not _activate(sys, "open rules") or rules == null or confirm == null:
		return
	var back := rules.find_child("BackTitle", true, false) as Button
	if not _activate(back, "open return-to-title confirmation"):
		return
	await _frames()
	var cancel := confirm.find_child("btn_cancel", true, false) as Button
	_expect(confirm.is_visible_in_tree() and cancel != null and root.gui_get_focus_owner() == cancel, "return confirmation focuses Cancel first")
	await _shot("01_return_title_confirm")
	await _key(KEY_ENTER)
	_expect(current_scene == main and rules.is_visible_in_tree() and not confirm.visible, "Enter cancels and returns to rules")
	if not is_instance_valid(main) or not _activate(back, "reopen return confirmation"):
		return
	await _frames()
	if not _activate(confirm.find_child("btn_confirm", true, false) as Button, "confirm return to title"):
		return
	await _frames()
	if not _expect(current_scene != null and current_scene.scene_file_path == TITLE, "confirm actually enters title"):
		return
	await _shot("02_title_with_checkpoint")
	if not _activate(current_scene.find_child("btn_continue", true, false) as Button, "click title Continue"):
		return
	await _frames()
	_expect(current_scene != null and current_scene.scene_file_path == MAIN and str(G.state.phase) == str(saved.phase)
		and str(G.state.stageId) == str(saved.stageId) and int(G.state.round) == int(saved.round), "Continue restores the saved screen state")


func _exam_first_offer(stage: String, after: String, exam: String) -> void:
	if not await _fresh_main(stage, func(): _report(after, exam, 0, "", exam == "zhongkao")):
		return
	var result := _layer("ResultLayer")
	await _esc_keeps(result)
	var button := _meta_button(result, "after")
	_expect(str(result.get_meta("after_kind", "")) == "makeup-offer", "%s rank 0 first offers makeup" % exam)
	if exam == "zhongkao":
		await _scroll_with_fixed_cta(result, button, "detail", "报告末尾标记", "03_zhongkao_report")
	else:
		await _shot("07_gaokao_makeup_offer")
	if not _click(button, "%s click first makeup offer" % exam):
		return
	await _frames()
	if not _expect(not result.visible and str(G.state.phase) == "exam" and str(G.state.get("examType")) == "makeup"
		and str(G.state.get("makeupFrom")) == exam, "%s offer routes into makeup exam" % exam):
		return
	if exam == "zhongkao":
		G.state.consumables.sprint = 1
		G.state_changed.emit()
		await _frames()
		if _activate(_find_button(main.get_node("Supervision"), "冲刺卡"), "open SubjectPick from sprint card"):
			var pick := _layer("SubjectPickLayer")
			_expect(pick != null and pick.is_visible_in_tree(), "SubjectPick opens from sprint card")
			await _shot("04_subject_pick")
			await _key(KEY_ESCAPE)
			_expect(pick != null and not pick.visible and int(G.state.consumables.sprint) == 1, "Esc closes SubjectPick without consuming card")


func _school_bail() -> void:
	if not await _fresh_main("junior_y23", func(): _report("school", "makeup", 0, "zhongkao")):
		return
	var result := _layer("ResultLayer")
	_expect(str(result.get_meta("after_kind", "")) == "normal", "failed Zhongkao makeup does not offer a second makeup")
	if not _activate(_meta_button(result, "after"), "continue from failed Zhongkao makeup"):
		return
	await _frames()
	var school := _layer("SchoolLayer")
	_expect(not result.visible and school != null and school.is_visible_in_tree(), "failed Zhongkao makeup reaches school selection")
	await _esc_keeps(school)
	await _shot("05_school_bail")
	var next_stage: String = G.F.next_stage_id(str(G.state.stageId))
	if _activate(_find_button(school, "保底报考"), "choose visible fallback school") \
			and _activate(_meta_button(school, "confirm"), "confirm fallback school"):
		await _frames()
		_expect(not school.visible and str(G.state.stageId) == next_stage, "school confirmation advances the stage")


func _track_and_choice() -> void:
	if await _fresh_main("senior_y2"):
		await _esc_keeps(_layer("TrackLayer"))
		var track: Variant = G.state.get("track")
		_expect(track == null or (track is Array and track.is_empty()), "Esc does not choose a track")
		await _shot("06_track_required")
	if await _fresh_main("senior_y3", func(): G.ui_flags.choice_pending = G.F.yimo_card_event()):
		var choice := _layer("ChoiceLayer")
		await _esc_keeps(choice)
		_expect(G.ui_flags.choice_pending is Dictionary, "Esc leaves the pending choice intact")
		await _shot("06b_choice_required")
		if _activate(_find_button(choice, "逐题复盘"), "answer the pending choice"):
			await _frames()
			_expect(not choice.visible and G.ui_flags.choice_pending == null, "answer closes and clears ChoiceLayer")


func _ending_and_keep() -> void:
	if not await _fresh_main("senior_y3", func():
		_report("ending", "makeup", 0, "gaokao")
		G.meta.life = 33
		var history: Array = []
		for i in range(1, 33):
			var name := "历世正文需要在卡片内换行并保持下一世操作固定。".repeat(18)
			history.append({"life": i, "id": "ordinary", "name": name + (TAIL if i == 32 else ""), "score": 50})
		G.meta.endings = history
	):
		return
	var result := _layer("ResultLayer")
	_expect(str(result.get_meta("after_kind", "")) == "gaokao-fail", "failed Gaokao makeup routes to retry/college choice")
	if not _activate(_meta_button(result, "after"), "open Gaokao makeup failure dialog"):
		return
	await _frames()
	var dialog: AcceptDialog
	for child in result.get_children():
		if child is AcceptDialog and child.visible:
			dialog = child
			break
	if not _expect(dialog != null and result.visible, "failed Gaokao makeup keeps report behind confirmation"):
		return
	await _shot("08_gaokao_makeup_failed")
	dialog.get_ok_button().pressed.emit()
	await _frames()
	var ending := _layer("EndingLayer")
	if not _expect(not result.visible and ending != null and ending.is_visible_in_tree() and not G.last_ending().is_empty(),
			"confirming college closes report and opens the real ending"):
		return
	var next := _meta_button(ending, "next")
	await _scroll_with_fixed_cta(ending, next, "hist", TAIL, "09_ending_history")
	if not _click(next, "click fixed ending CTA after scrolling"):
		return
	await _frames()
	if _layer("EpilogueLayer").visible:
		await _key(KEY_ESCAPE)
		await create_timer(0.45).timeout  # Production fade hands off to KeepLayer after 0.4s.
	var keep := _layer("KeepLayer")
	await _esc_keeps(keep)
	await _shot("10_keep_required")
	var next_life: int = int(G.meta.life)
	if _activate(_find_button(keep, "不选"), "finish carry choice"):
		await _frames()
		var prologue := _layer("PrologueLayer")
		_expect(not keep.visible and not ending.visible and prologue != null and prologue.is_visible_in_tree()
			and str(G.state.phase) == "story" and int(G.meta.life) == next_life, "carry choice opens the new life's prologue")
		if _activate(_find_button(prologue, "跳过序章"), "skip new life's prologue"):
			await _frames()
			_expect(not prologue.visible and str(G.state.phase) == "daily" and G.SV.has_run(), "new life saves a readable first-week checkpoint")


func _gaokao_retry() -> void:
	if not await _fresh_main("senior_y3", func():
		_report("ending", "makeup", 0, "gaokao")
		G.state.exp.chinese = 123.0
		G.state.track = ["physics", "chemistry", "biology"]
	):
		return
	var life := int(G.meta.life)
	var result := _layer("ResultLayer")
	if not _activate(_meta_button(result, "after"), "open repeat-or-college choice"):
		return
	await _frames()
	if not _activate(_find_button(result, "复读高三后段"), "choose to repeat senior year"):
		return
	await _frames()
	_expect(not result.visible and G.state.phase == "daily" and G.state.stageId == "senior_y3"
		and int(G.state.unitIndex) == 1 and int(G.meta.life) == life, "retry keeps the life and enters the last senior unit")
	# B36/V11:复读后新学期保底 +10(SUBJECT_BASE_GRANT)叠加在保留的 123 上(123+10=133)——断言按 V11 修
	_expect(float(G.state.exp.chinese) >= 123.0 and float(G.state.exp.chinese) < 200.0 and G.state.track == ["physics", "chemistry", "biology"],
		"retry preserves knowledge and chosen subjects")


func _bag() -> void:
	if not await _fresh_main("junior_y1", func():
		var placed: Dictionary = G.F.place_bag_item(G.state, "bookset", 0.0, 0.0, 0)
		var dims: Dictionary = G.F.bag_size(G.state)
		_expect(bool(placed.get("ok")) and G.F.equip_cells(G.state.bag.placed[0]).cells.size() == int(dims.w * dims.h), "fixture fills the entire starter bag")
		var ids: Array = G.F.BAG_EQUIPS.keys()
		ids.sort()
		ids.erase("bookset")
		G.state.bagStash = ids
	):
		return
	if not _activate(_meta_button(main.get_node("TopBar"), "bag_btn"), "open full bag from top bar"):
		return
	await _frames()
	var bag := _layer("BagLayer")
	var stash := bag.get_meta("stash", null) as Control
	var scroll := _scroll_ancestor(stash)
	if not _expect(bag.is_visible_in_tree() and scroll != null, "full BagLayer stash is inside a ScrollContainer"):
		return
	var cards := stash.find_children("*", "Button", true, false)
	if not _expect(not cards.is_empty() and cards.size() == G.state.bagStash.size(), "every pending equipment card is rendered"):
		return
	var tail := cards.back() as Button
	var tail_id: String = str(G.state.bagStash.back())
	scroll.ensure_control_visible(tail)
	await _frames()
	_expect(scroll.get_global_rect().intersection(bag.get_global_rect()).has_point(tail.get_global_rect().get_center()), "last stash card scrolls inside visible bag bounds")
	await _shot("11_full_bag_stash_tail")
	if _click(tail, "click last pending item after scrolling"):
		await _frames()
		_expect(str(bag.get_meta("placing", "")) == tail_id, "last pending equipment is actually selectable")
	await _key(KEY_ESCAPE)
	_expect(not bag.visible and str(bag.get_meta("placing", "")) == "", "Esc closes bag and clears placement mode")


func _shop_limits() -> void:
	if not await _fresh_main("junior_y1", func():
		G.state.sp = 5000.0
		G.state.review = 50.0 # B36/V11:装备价签=评价分(REVIEW_PRICES),fixture 同步给评价分
		G.state.bagStash = ["printer"]
	):
		return
	if not _activate(_meta_button(main.get_node("TopBar"), "shop_btn"), "open shop with one printer in stash"):
		return
	await _frames()
	var shop := _layer("ShopLayer")
	if not _activate(_find_button(shop, "背包装备"), "open equipment section"):
		return
	await _frames()
	var row := _shop_row(shop, "printer")
	var buy := _find_button(row, "购买")
	if not _activate(buy, "buy the second copy of an owned equipment"):
		return
	await _frames()
	var limit := _find_button(_shop_row(shop, "printer"), "已达上限")
	_expect(G.state.bagStash.count("printer") == 2 and limit != null and limit.disabled,
		"purchase adds exactly one copy and immediately shows the limit")
	var status := shop.get_meta("status") as Label
	_expect(status.text.contains("已购买"), "success feedback is visible inside the shop")
	await _shot("12_shop_equipment_limit")
	await _key(KEY_ESCAPE)
	_expect(not shop.visible and G.state.shop == null, "Esc also closes the shop in game state")


func _shop_row(layer: Control, id: String) -> Control:
	var name_text: String = G.F.BAG_EQUIPS[id].name
	for row in layer.get_meta("list").get_children():
		if row.is_queued_for_deletion():
			continue
		for label in row.find_children("*", "Label", true, false):
			if label.text == name_text:
				return row as Control
	return null


func _scroll_with_fixed_cta(layer: Control, button: Button, text_key: String, tail: String, shot: String) -> void:
	var scroll := layer.get_meta("body_scroll", null) as ScrollContainer
	var text := layer.get_meta(text_key, null) as Label
	if not _expect(scroll != null and button != null and text != null and scroll.is_ancestor_of(text)
			and not scroll.is_ancestor_of(button), "%s scrolls body independently of CTA" % layer.name):
		return
	var bounds := button.get_global_rect()
	var visible_bounds := layer.get_global_rect().intersection(Rect2(Vector2.ZERO, Vector2(CANVAS)))
	_expect(button.is_visible_in_tree() and visible_bounds.encloses(bounds) and not button.disabled,
		"%s CTA is enabled and inside the logical canvas" % layer.name)
	await _shot(shot + "_top")
	var bar := scroll.get_v_scroll_bar()
	var last_offset := int(ceilf(bar.max_value - bar.page))
	if not _expect(last_offset > 0 and text.text.contains(tail), "%s renders long text with vertical overflow and its terminal marker" % layer.name):
		return
	scroll.scroll_vertical = last_offset
	await _frames()
	_expect(scroll.scroll_vertical > 0 and text.get_global_rect().end.y <= scroll.get_global_rect().end.y + 2.0
		and text.get_global_rect().end.y > scroll.get_global_rect().position.y,
		"%s bottom of text is reachable" % layer.name)
	_expect(bounds.is_equal_approx(button.get_global_rect()) and button.is_visible_in_tree(), "%s CTA stays fixed when scrolling" % layer.name)
	await _shot(shot + "_bottom")


func _esc_keeps(layer: Control) -> void:
	if not _expect(layer != null and layer.is_visible_in_tree(), "required modal is visible before Esc"):
		return
	await _key(KEY_ESCAPE)
	_expect(layer.is_visible_in_tree(), "%s stays visible after real Esc" % layer.name)


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		root.push_input(ev, true)
	await _frames()


func _click(button: Button, description: String) -> bool:
	if not _expect(button != null and button.is_visible_in_tree() and not button.disabled, description):
		return false
	var point := button.get_global_rect().get_center()
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		ev.position = point
		ev.global_position = point
		ev.pressed = down
		root.push_input(ev, true)
	return true


func _activate(button: Button, description: String) -> bool:
	if not _expect(button != null and button.is_visible_in_tree() and not button.disabled, description):
		return false
	button.pressed.emit()
	return true


func _layer(name: String) -> Control:
	var layer := main.get_node_or_null(name) as Control
	_expect(layer != null, "find " + name)
	return layer


func _meta_button(parent: Node, key: String) -> Button:
	return parent.get_meta(key, null) as Button if parent != null else null


func _find_button(parent: Node, text: String) -> Button:
	if parent != null:
		for candidate in parent.find_children("*", "Button", true, false):
			var button := candidate as Button
			if button.is_visible_in_tree() and not button.is_queued_for_deletion() and button.text.contains(text):
				return button
	return null


func _scroll_ancestor(node: Node) -> ScrollContainer:
	while node != null:
		node = node.get_parent()
		if node is ScrollContainer:
			return node
	return null


func _frames(count: int = 3) -> void:
	for _i in range(count):
		await process_frame


func _shot(name: String) -> void:
	if not capture:
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var png := FRAME_DIR.path_join(name + ".png")
	if _expect(image != null and not image.is_empty() and image.save_png(png) == OK, "capture " + png):
		print("FRAME  %s (%dx%d)" % [ProjectSettings.globalize_path(png), image.get_width(), image.get_height()])


func _expect(ok: bool, label: String) -> bool:
	checks += 1
	if ok:
		print("PASS  " + label)
	else:
		failures += 1
		printerr("FAIL  " + label)
	return ok


func _setup_error(message: String) -> void:
	printerr("SECONDARY_UI SETUP: " + message)
	quit(2)
