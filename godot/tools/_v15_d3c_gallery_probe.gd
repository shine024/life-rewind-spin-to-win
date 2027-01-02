extends SceneTree
## V15 D3-C 图鉴帧证(评审 1.5-k):锁定卡新 cond 文案+右下角余量+32 格分页
## 跑法: 真窗口出帧 v15d3c_gallery_{p1,p2}.png(headless 只走断言链无帧)
var G

func _frames(n: int) -> void:
	for i in range(n):
		await process_frame

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://ui_review/" + name)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var gs := load("res://scripts/game.gd")
	var game := Node.new()
	game.set_script(gs)
	game.name = "Game"
	root.add_child(game)
	await _frames(2)
	G = root.get_node("Game")
	# fixture:2 条已收录(ordinary+smallJoy)——与 verify_title _t5 同构,锁定卡占多数以验新 cond 文案
	var m: Dictionary = G.F.default_meta()
	m.life = 3.0
	m.storySeen = true
	m.endings = [
		{"life": 1.0, "id": "ordinary", "name": "普通本科", "score": 70.0},
		{"life": 2.0, "id": "smallJoy", "name": "小确幸", "score": 75.0},
	]
	G.SV.save_meta(m)
	var t = load("res://scenes/title.tscn").instantiate()
	root.add_child(t)
	await _frames(4)
	t.get_node("BtnDock/Row/btn_gallery").pressed.emit()
	await _frames(4)
	_shot("v15d3c_gallery_p1.png")
	(t.get_node("GalleryLayer").get_meta("gallery_next_page") as Button).pressed.emit()
	await _frames(4)
	_shot("v15d3c_gallery_p2.png")
	print("V15D3C: frames done")
	quit(0)
