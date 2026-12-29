extends SceneTree
## V14 丢失批修订审计补屏（真实窗口渲染，1280×720）：商城/背包/规则/选科/结算后五屏
##   Godot_v4.5.1-stable_win64_console.exe --path godot --script res://tools/_pc_shot_extra.gd
## 产出：godot/ui_review/pc_extra_*.png

func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	DisplayServer.window_set_position(Vector2i(40, 40))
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

	var out := "res://ui_review"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))

	G.start_new_life(4242)
	var guard := 0
	while G.state.get("phase") == "story" and guard < 40:
		guard += 1
		G.story_advance()
		await process_frame
	await _frames(90)

	# 1) 商城（弹层 + 刷新）
	main.get_node("ShopLayer").visible = true
	G.shop_toggle(true)
	main._shop_refresh(main.get_node("ShopLayer"))
	await _shot(out + "/pc_extra_shop.png", 12)
	main.get_node("ShopLayer").visible = false
	G.shop_toggle(false)

	# 2) 背包（弹层 + 刷新）
	main.get_node("BagLayer").visible = true
	main._bag_refresh(main.get_node("BagLayer"))
	await _shot(out + "/pc_extra_bag.png", 12)
	main.get_node("BagLayer").visible = false

	# 3) 规则说明（弹层）
	main.get_node("RulesLayer").visible = true
	await _shot(out + "/pc_extra_rules.png", 12)
	main.get_node("RulesLayer").visible = false

	# 4) 选科卡（手动显层——结构审计帧；正常流程高二自动弹）
	main.get_node("TrackLayer").visible = true
	await _shot(out + "/pc_extra_track.png", 12)
	main.get_node("TrackLayer").visible = false

	# 5) 结算后（settled 态：顶窗真实收益 + 空格弱化与定格区分）
	G.settle_current_round()
	await _frames(160)   # 等逐格连锁演出跑完
	await _shot(out + "/pc_extra_settled.png", 20)

	print("PC_EXTRA_DONE")
	quit(0)


func _shot(path: String, frames: int) -> void:
	for i in range(frames):
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("shot: ", path)


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame
