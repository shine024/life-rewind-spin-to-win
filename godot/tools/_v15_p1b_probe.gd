extends SceneTree
## V15 P1b① 探针:剧场带双态几何(空置 86/激活 204)+帧证(登记保留,沿 _v15_walk 惯例)
## 跑法: headless 断言 / 真窗口出帧 v15p1b_{idle,active}.png
var G
var main
var fails := 0
var checks := 0

func _frames(n: int) -> void:
	for i in range(n):
		await process_frame

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  " + label)
	else:
		print("PASS  " + label)

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://ui_review/" + name)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	Engine.time_scale = 4.0
	var gs := load("res://scripts/game.gd")
	var game := Node.new()
	game.set_script(gs)
	game.name = "Game"
	root.add_child(game)
	await process_frame
	G = root.get_node("Game")
	var scene := load("res://scenes/main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await _frames(2)
	G.start_new_life(4242)
	await _frames(10)
	G.story_skip()
	await _frames(40)
	var band: Control = main.get_node("TheaterBox")
	# 空置态几何(86/720=11.9% ≤15% 门)
	_check(band.position == Vector2(16, 578) and band.size == Vector2(1248, 86), "空置态几何 1248×86 @(16,578)(底边 664 恒不压旁白条 670): %s %s" % [str(band.position), str(band.size)])
	_check(float(band.size.y) <= 720.0 * 0.15, "空置态高 %.0f ≤ 15%%屏高" % band.size.y)
	# 底边恒定
	_check(band.global_position.y + band.size.y == 664.0, "两态底边恒 664")
	_shot("v15p1b_idle.png")
	# 激活:真实演出链(settle→day playback→stage)——直接 play_stage 桥验双态
	var lines_in: Array = [
		{"type": "course", "subject": "math", "value": 2.5, "cellIdx": 7.0, "text": "🔢 数学课×2：+2.5", "tone": "gain"},
		{"type": "event", "text": "🎲 周事件测试：演出带横幅", "tone": "event"},
	]
	G.play_stage(lines_in)
	# 激活检查须早于自然结束(2.5s 缩放≈0.625s 实)——300ms 内扩高 tween(0.045s 实)已落定
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 300:
		await process_frame
	_check(band.position == Vector2(16, 460) and band.size == Vector2(1248, 204), "激活态几何 1248×204 @(16,460): %s %s" % [str(band.position), str(band.size)])
	_shot("v15p1b_active.png")
	# 停演回落:自然结束(Timer 0.625s 实)后带回空置态
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 4000:
		await process_frame
		if not bool(band.get_meta("playing", false)) and band.position == Vector2(16, 578):
			break
	await _frames(30)   # 回落 tween 0.18s 落定
	_check(band.position == Vector2(16, 578) and band.size == Vector2(1248, 86), "停演回落空置态: %s %s" % [str(band.position), str(band.size)])
	print("V15P1B: %d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)
