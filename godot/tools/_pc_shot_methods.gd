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

	# 截前清挂起浮层（v5 坑：ChoiceLayer/选科层挂起态会盖住方法弹层）
	var G2 = root.get_node("Game")
	G2.ui_flags["choice_pending"] = {}
	for layer_name in ["ChoiceLayer", "TrackLayer", "KeepLayer", "SchoolLayer", "ResultLayer", "EndingLayer", "PrologueLayer"]:
		var ln: Node = main.get_node_or_null(layer_name)
		if ln != null:
			ln.visible = false
	var methods_layer: Control = main.get_node("MethodsLayer")
	methods_layer.visible = true
	main._methods_refresh(methods_layer)
	for i in range(12):
		await process_frame
	var img: Image = main.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://ui_review/pc_methods.png"))

	# B31：背包合并托盘帧（升包 + 直放两件：2×2 大托盘触出口 / 2×1 横托盘，验证合并渲染）
	var s2: Dictionary = G.state
	s2.bag.level = 2.0
	var pr1: Dictionary = G.F.place_bag_item(s2, "bookset", 0, 0, false)
	var pr2: Dictionary = G.F.place_bag_item(s2, "gym", 2, 1, true)
	print("bag place: %s %s" % [str(pr1.get("ok")), str(pr2.get("ok"))])
	var bag_layer: Control = main.get_node("BagLayer")
	methods_layer.visible = false
	bag_layer.visible = true
	main._bag_refresh(bag_layer)
	for i in range(12):
		await process_frame
	var img2: Image = main.get_viewport().get_texture().get_image()
	img2.save_png(ProjectSettings.globalize_path("res://ui_review/pc_bag.png"))

	# B33：规则与系统说明层帧
	bag_layer.visible = false
	var rules_layer: Control = main.get_node("RulesLayer")
	rules_layer.visible = true
	for i in range(12):
		await process_frame
	var img3: Image = main.get_viewport().get_texture().get_image()
	img3.save_png(ProjectSettings.globalize_path("res://ui_review/pc_rules.png"))
	rules_layer.visible = false
	# B33：商城弹层帧（最后一个未亲验的弹层）
	G.shop_toggle(true)
	main._shop_refresh(main.get_node("ShopLayer"))
	main.get_node("ShopLayer").visible = true
	for i in range(12):
		await process_frame
	var img4: Image = main.get_viewport().get_texture().get_image()
	img4.save_png(ProjectSettings.globalize_path("res://ui_review/pc_shop.png"))
	main.get_node("ShopLayer").visible = false
	G.shop_toggle(false)
	print("METHODS_SHOT_DONE")
	quit(0)
