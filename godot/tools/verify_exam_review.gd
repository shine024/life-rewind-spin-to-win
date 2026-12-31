extends SceneTree
## V14 T2 错题复盘层验收（headless，UI 级）：
##   scratch=$(mktemp -d "${TMPDIR:-/tmp}/godot-examreview.XXXXXX")
##   APPDATA=$(cygpath -am "$scratch") Godot --headless --path godot --script res://tools/verify_exam_review.gd
## 覆盖：
##   §A 层在树且默认隐藏；MODAL_LAYERS 注册（Esc/ModalDim 生效面）
##   §B 考试态构造：结算后 ExamReviewLayer 自动弹出；错题组行数=错题数；「稳了」折叠组在位
##   §C 行为空 cellIdx 的 detail 挂载（T1 answer.detail）——点行可展开完整公式（字段层断言）
##   §D 关闭按钮隐藏层；再结算不重复弹（settled 门）
## 夹具：真实开局推到考试单元成本高——直接把日常态切 exam 并放题格（对齐 verify_exam_b_v13 夹具口径）。

var fails: Array[String] = []
var checks := 0
var G
var main: Node = null


func _initialize() -> void:
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").simplify_path().trim_suffix("/")
	var user_dir := ProjectSettings.globalize_path("user://").replace("\\", "/").simplify_path().trim_suffix("/")
	if not appdata.get_file().begins_with("godot-examreview.") or not DirAccess.dir_exists_absolute(appdata) \
			or not user_dir.to_lower().begins_with(appdata.to_lower() + "/"):
		_setup_error("Refusing to run: use a fresh godot-examreview.* APPDATA; user:// is %s" % user_dir)
		return
	await process_frame
	var watchdog := Timer.new()
	watchdog.one_shot = true
	watchdog.timeout.connect(func(): _setup_error("verify_exam_review timed out"))
	root.add_child(watchdog)
	watchdog.start(120.0)
	G = root.get_node_or_null("Game")
	if G == null:
		G = Node.new()
		G.name = "Game"
		G.set_script(load("res://scripts/game.gd"))
		root.add_child(G)
	await process_frame
	if G.F == null:
		_setup_error("Game did not initialize")
		return
	var scene := load("res://scenes/main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await process_frame
	G.start_new_life(4321)
	var guard := 0
	while str(G.state.get("phase")) == "story" and guard < 40:
		G.story_advance()
		await process_frame
	_a_layer_in_tree()
	await _b_exam_flow()
	_c_detail_fields()
	await _d_close_and_gate()
	watchdog.queue_free()
	if is_instance_valid(current_scene):
		unload_current_scene()
	await process_frame
	_finish()


func _setup_error(msg: String) -> void:
	printerr("SETUP_ERROR  %s" % msg)
	quit(2)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS  %s" % label)
	else:
		fails.append(label)
		print("FAIL  %s" % label)


func _finish() -> void:
	print("")
	if fails.is_empty():
		print("EXAMREVIEW: %d checks, 0 failures — ALL PASS" % checks)
		quit(0)
	else:
		for f in fails:
			print("FAIL  %s" % f)
		print("EXAMREVIEW: %d checks, %d failures" % [checks, fails.size()])
		quit(1)


# ---- §A ----
func _a_layer_in_tree() -> void:
	var layer := main.get_node_or_null("ExamReviewLayer")
	if layer == null:
		_check(false, "A ExamReviewLayer 节点在树")
		return
	_check(true, "A ExamReviewLayer 节点在树")
	_check(not layer.visible, "A 默认隐藏")
	var in_modal := false
	for n in main.get("MODAL_LAYERS"):
		if str(n) == "ExamReviewLayer":
			in_modal = true
	_check(in_modal, "A MODAL_LAYERS 注册（Esc/ModalDim 生效面）")


# ---- §B 考试态真实结算链 ----
func _make_exam() -> void:
	var s: Dictionary = G.state
	s.phase = "exam"
	s.examType = "final"
	s.examSubjects = ["chinese", "math", "english"]
	s.examFull = 900.0
	s.examPerDay = []
	s.exam = {"sprintSubject": null, "sprintMult": 1.1, "examType": "final", "subjects": ["chinese", "math", "english"],
		"scores": {"chinese": 0.0, "math": 0.0, "english": 0.0}, "full": {"chinese": false, "math": false, "english": false},
		"answered": 0.0, "finished": false, "total": 0.0, "rawTotal": 0.0,
		"rawBySubject": {"chinese": 0.0, "math": 0.0, "english": 0.0}, "pool": [], "solvedQids": {}}
	s.settled = false
	s.hand = []   # 清手牌：D1 真实开局可能带未放置负向卡，会被「负向手牌必须放置」结算门挡住
	s.board = []
	for i in range(25):
		s.board.append({"idx": i, "r": i / 5, "c": i % 5, "kind": "empty", "bclass": null, "content": null, "behavior": null, "method": null, "replacedBy": null, "question": null, "absorb": null})
	for qi in [6, 7, 8]:
		var q: Dictionary = {"id": "basic%d" % qi, "name": "基础题", "base": 100.0, "simple": false, "hard": false, "calc": false, "subject": "chinese", "icon": "📝"}
		s.board[qi].kind = "question"
		s.board[qi].content = "chinese"
		s.board[qi].question = q
	# 放一张答题行为卡（邻接 q6/q7）——制造「已解」题，验「稳了」折叠组分支
	s.board[1].kind = "behavior"
	s.board[1].bclass = "gen"
	s.board[1].behavior = {"uid": "b1", "id": "answer", "tier": 1.0}


func _b_exam_flow() -> void:
	_make_exam()
	var nb: Control = main.get_node_or_null("NarrBar")
	var settle_btn: Button = nb.get_meta("week_btn", null) if nb != null else null
	if settle_btn == null:
		_check(false, "B 「结算今天」按钮在位")
		return
	_check(true, "B 「结算今天」按钮在位")
	# 按钮初建为 disabled（未到可结算态），考试态直接启用走真实点击路径
	settle_btn.disabled = false
	# D1 真实开局链可能弹周事件选择层/冲动卡层（FLOW 层拦结算主按钮）：按玩家路径先处理
	var choice_layer := main.get_node_or_null("ChoiceLayer") as Control
	var cg := 0
	while choice_layer != null and choice_layer.visible and cg < 3:
		cg += 1
		var ev: Dictionary = G.ui_flags.get("choice_pending") if G.ui_flags.get("choice_pending") is Dictionary else {}
		var opts: Array = ev.get("options", []) if ev.get("options") is Array else []
		var oid := "0"
		if not opts.is_empty():
			oid = str((opts[0] as Dictionary).get("id", "0"))
		G.choose_option(oid)
		await process_frame
	# 真实开局链可能弹冲动卡层（FLOW 层拦结算主按钮——与 verify_main_v14 同款现象）：
	# 先按玩家路径应对冲动卡，再结算
	var impulse_layer := main.get_node_or_null("ImpulseLayer") as Control
	var ig := 0
	while impulse_layer != null and impulse_layer.visible and ig < 3:
		ig += 1
		G.choose_impulse(0)
		await process_frame
	settle_btn.pressed.emit()
	await process_frame
	var layer := main.get_node_or_null("ExamReviewLayer") as Control
	_check(layer != null and layer.visible, "B 考试结算后 ExamReviewLayer 弹出")
	if layer == null or not layer.visible:
		return
	var answers: Array = (G.state.get("lastSummary") as Dictionary).get("answers", [])
	_check(answers.size() == 3, "B answers 3 条（夹具 3 题）")
	var menu: Control = layer.get_meta("menu")
	var row_btns: Array = []
	_find_review_rows(menu, row_btns)
	_check(row_btns.size() == 3, "B 复盘行 3 行（错题+稳了展开前都渲染）")
	var has_wrong_head := false
	var has_fold := _find_close(menu, "稳了") != null   # 折叠组按钮嵌在 folded VBox 里——递归找
	for c in menu.get_children():
		if c is Label and "错题" in (c as Label).text:
			has_wrong_head = true
	_check(has_wrong_head, "B 「❌ 错题」组头在")
	# 「稳了」折叠组与实际答对数一致（confirm roll 走真实 rng——按数据断言而非写死）
	var solved_ok := 0
	for a in answers:
		var ad: Dictionary = a
		if not bool(ad.get("skip")) and bool(ad.get("solved")) and bool(ad.get("confirmOk")):
			solved_ok += 1
	_check(has_fold == (solved_ok > 0), "B 「✓ 稳了」折叠组与答对数一致（答对 %d）" % solved_ok)


func _find_review_rows(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c is Button and ("应得" in (c as Button).text or "做错了" in (c as Button).text or "草稿" in (c as Button).text or "跳过" in (c as Button).text):
			out.append(c)
		_find_review_rows(c, out)


func _find_main_button(tip: String) -> Button:
	var out: Button = null
	_find_btn_rec(main, tip, out)
	return out


func _find_btn_rec(node: Node, tip: String, out: Button) -> void:
	if out != null:
		return
	for c in node.get_children():
		if out != null:
			return
		if c is Button and tip in (c as Button).text and not (c as Button).disabled and (c as Button).visible:
			out = c
			return
		_find_btn_rec(c, tip, out)


# ---- §C detail 字段（T1 挂的点开层） ----
func _c_detail_fields() -> void:
	var summary_v = G.state.get("lastSummary")
	var answers: Array = []
	if summary_v is Dictionary and (summary_v as Dictionary).get("answers") is Array:
		answers = (summary_v as Dictionary).get("answers")
	var all := true
	for a in answers:
		var ad: Dictionary = a
		if str(ad.get("detail", "")) == "":
			all = false
	_check(all and answers.size() == 3, "C answer.detail 全非空（点开可看完整公式）")


# ---- §D 关闭与重复弹门 ----
func _d_close_and_gate() -> void:
	var layer := main.get_node_or_null("ExamReviewLayer") as Control
	if layer == null:
		_check(false, "D 层存在（关闭链）")
		return
	var close_btn := _find_close(layer)
	if close_btn == null:
		_check(false, "D 「合上错题本」按钮在位")
		return
	_check(true, "D 「合上错题本」按钮在位")
	close_btn.pressed.emit()
	await process_frame
	_check(not layer.visible, "D 点击后层隐藏")
	# 已结算再点结算：不重弹（settled 门）
	var nb2: Control = main.get_node_or_null("NarrBar")
	var settle_btn2: Button = nb2.get_meta("week_btn", null) if nb2 != null else null
	_check(settle_btn2 != null and (settle_btn2.disabled or "下一天" in settle_btn2.text), "D 结算完成后主按钮离开「结算今天」态（settled 门）")


func _find_close(node: Node, tip := "合上错题本") -> Button:
	for c in node.get_children():
		if c is Button and tip in (c as Button).text:
			return c
		var r := _find_close(c, tip)
		if r != null:
			return r
	return null
