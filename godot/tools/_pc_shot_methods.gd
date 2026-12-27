extends SceneTree
## B29c「方法 · 习惯」弹层截图（真实窗口渲染）：
##   Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/_pc_shot_methods.gd
## 产出 godot/ui_review/pc_methods.png（打开 MethodsLayer 并刷新习惯栏）

func _initialize() -> void:
	var game_script := load("res://scripts/game.gd")
	var game = Node.new()
	game.set_script(game_script)
	game.name = "Game"
	root.add_child(game)
	await process_frame
	var G = root.get_node("Game")
	var scene := load("res://scenes/main.tscn")
	var main = scene.instantiate()
	root.add_child(main)
	await process_frame

	G.start_new_life(4242)
	var guard := 0
	while G.state.get("phase") == "story" and guard < 40:
		guard += 1
		G.story_advance()
		await process_frame
	# 推 2 周让盘面有点习惯进度（免费抽取填池 → 落位 → 结算）
	for d in range(3):
		G.draw_behavior()
		await process_frame
	G.settle_current_round()
	for i in range(30):
		await process_frame
	G.next_round()
	for i in range(90):
		await process_frame

	var methods_layer: Control = main.get_node("MethodsLayer")
	methods_layer.visible = true
	main._methods_refresh(methods_layer)
	for i in range(12):
		await process_frame
	var img: Image = main.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://ui_review/pc_methods.png"))
	print("METHODS_SHOT_DONE")
	quit(0)
