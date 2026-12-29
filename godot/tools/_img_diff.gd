extends SceneTree
## P2 token 收敛（纯等价重构）验收工具：像素级双图对比
##   Godot ... --path godot --script res://tools/_img_diff.gd -- <a.png> <b.png>
## 输出：尺寸不等 / 差异像素数与占比（阈值 0：完全一致才 PASS）

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("FAIL 需要 2 个参数：<a.png> <b.png>")
		quit(1)
		return
	var a := Image.load_from_file(ProjectSettings.globalize_path(args[0]))
	var b := Image.load_from_file(ProjectSettings.globalize_path(args[1]))
	if a == null or b == null:
		print("FAIL 读图失败：%s / %s" % [args[0], args[1]])
		quit(1)
		return
	if a.get_size() != b.get_size():
		print("FAIL 尺寸不等：%s vs %s" % [a.get_size(), b.get_size()])
		quit(1)
		return
	var diff := 0
	var w := a.get_width()
	var h := a.get_height()
	var dm: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	var dm_filled := false
	if args.size() >= 3:
		dm_filled = true
		dm.fill(Color(0, 0, 0))
	for y in h:
		for x in w:
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				diff += 1
				if dm_filled:
					dm.set_pixel(x, y, Color(1, 0, 0))
	var total := w * h
	var pct := 100.0 * float(diff) / float(total)
	if diff == 0:
		print("PASS 完全一致（%d×%d）" % [w, h])
	else:
		print("FAIL 差异像素 %d/%d（%.4f%%）" % [diff, total, pct])
		if dm_filled:
			dm.save_png(ProjectSettings.globalize_path(args[2]))
			print("DIFFMAP " + args[2])
	quit(1 if diff > 0 else 0)
