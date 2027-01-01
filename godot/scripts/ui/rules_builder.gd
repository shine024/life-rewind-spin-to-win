extends RefCounted
## RulesBuilder — 「规则与系统说明」11 节正文（数据驱动，零硬编码数值）
## 从 main_ui._build_rules 原样抽出（B35 标题「玩法指南」与局内 ⚙系统 逐字同源）。
## 局内 main_ui 后续改为委托本类（本次批 main_ui.gd 冻结，见交接报告）。

const UiKit := preload("res://scripts/ui/ui_kit.gd")


static func add_row(parent: Control, text: String) -> void:
	var is_detail := text.begins_with("（详）")
	var toggle: Button
	if is_detail:
		toggle = UiKit.button(parent, "展开公式 ▸", 12, UiKit.C_PAPER, UiKit.C_INK, true)
		toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var row := UiKit.label(parent, text.trim_prefix("（详）"), 12, Color("3a352c"))
	row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_theme_constant_override("line_spacing", 3)
	if is_detail:
		row.hide()
		toggle.pressed.connect(func():
			row.visible = not row.visible
			toggle.text = "收起公式 ▾" if row.visible else "展开公式 ▸")


## 返回 [{title, rows}]；rows 元素为 String（普通行）或 Array [k, v]（表格行）
static func sections(F) -> Array:
	var out: Array = []
	# 一、核心循环
	# V14 T5：先讲「一天怎么过」，把目标和动作放在公式前面（新手引导暂缓，不另起遮罩层）。
	out.append({"title": "一、一天怎么过", "rows": [
		"今天只做三件事：①看课表 ②把行为放到课时旁边 ③拉杆结算，看哪些格子起了作用，再选一张安排带到明天。",
		"行为是投入方式，课时格是时间投入。看清哪些行为影响了哪些课，再看语文、数学等各科积累了多少知识。知识影响考试分数；思考、心情等另算。",
		"你的长期目标：先攒九科经验，过中考和高考，再用人生评分收集不同结局；图鉴集齐核心结局，会打开终极隐藏结局。",
		"拉杆不会重置课表：第 2、4 列是时间类课表/考题，第 1、3、5 列是行为、玩耍、冲动和空白。",
	]})
	# 二、周回合（v5 重写：V14 全随机盘语义——废中央 3×3/外圈/四角分区）
	# 修（UI 审计 2026-12-29）：抽取次数/价格改读引擎常量（原写死「每周 1 次免费」，引擎 DRAW_FREE_PER_WEEK=3）
	# V13 日循环文案：一转=一天；免费加转 1 次/天（引擎 rerollsThisDay 内联 1.0 无常量）；付费加转周上限/定向抽取/系统任务为引擎真周节拍，保周口径
	out.append({"title": "二、天回合与转盘", "rows": [   # V13 修复批 V7：去「（V11 幸运房东式）」内部迭代号括注——玩家不可解
		"5×5 全随机盘：每周首摇定课表（一周一定的课），其余格落玩耍 / 一般行为 / 长期行为（负向也在其中）；日常拉杆结算并准备下一天；考试拉杆只重摇试题，先用当日免费次数，再扣重摇券。部分事件有额外选择；不同选择会改变之后的故事。定向抽取每周 %d 次免费、%d 积分可再抽；周事件 35%% 正面；系统任务每周 1 单（警告任务拒绝 → 效率 -10%%）。日结会在旧盘点亮实际生效的关系，随后按科展示知识；可点棋盘或按回车跳过，再从横排安排卡里选一张。每周最后一天推进时并入周结。" % [int(F.DRAW_FREE_PER_WEEK), int(F.DRAW_PRICE)],
	]})
	# 三、结算
	# V14 T1：简版整数加减打头，完整乘区链降为「详」行（公式过载反馈；数值本体不变）
	out.append({"title": "三、结算与阈值", "rows": [
		"课时经验 = 基础 + 邻接行为加成（简示：8 + 2 = 10；实际也会受状态与学习方法影响）。",
		"（详）完整公式：基础 × 行为等效 × 属性修正 × 方法倍率 × 习惯倍率 × 事件修正。体力<30 疲惫（行为 ×0.7）、脑力<30 脑雾（经验 ×0.7）、压力>85 崩溃（思考减半）、心情<30 厌学。结算产出经验/积分/评价分/思考/属性，逐格数字见盘面飘字。",
		"评价分 ⭐ = 日常表现货币：周结算按表现折算（基础 2 + 经验产出 4%% + 零负向落位 +1 + 感叹号加成 ≤2），商城大件与付费加转用它支付；每学期开学每科另有基础保底经验，单科积累超 S 级的溢出部分按 10%% 转化为评价分（转化不扣经验）。",
	]})
	# 四、行为邻接表
	var brows: Array = []
	for bid in F.BEHAVIORS:
		var bd: Dictionary = F.BEHAVIORS[bid]
		brows.append(["%s %s" % [str(bd.get("icon", "")), str(bd.get("name", bid))], str(bd.get("desc", ""))])
	out.append({"title": "四、行为（随机落位 · 邻接课时生效）", "rows": brows})
	# 五、背包
	# 修（UI 审计 2026-12-29）：items.json 的装备 desc 带 web 旧机制前缀「触出口：」，与本节「摆放即常驻生效（无出口行门槛）」同屏矛盾——显示层剥掉
	var grous: Array = []
	for gid in F.BAG_EQUIPS:
		var gd: Dictionary = F.BAG_EQUIPS[gid]
		var gdesc := str(gd.get("desc", ""))
		for p in ["触出口：", "触出口:", "触底边出口行："]:
			if gdesc.begins_with(p):
				gdesc = gdesc.substr(p.length()).strip_edges()
				break
		var gprice: float = float((F.REVIEW_PRICES as Dictionary).get(gid, gd.get("price", 0.0)))
		var gcur: String = "评价分" if (F.REVIEW_PRICES as Dictionary).has(gid) else "积分"
		grous.append(["%s %s（%d×%d · ⭐%d %s）" % [str(gd.get("icon", "")), str(gd.get("name", gid)), int(float(gd.get("w", 1))), int(float(gd.get("h", 1))), int(gprice), gcur], gdesc])
	out.append({"title": "五、背包（装备占格 · 摆放即生效）", "rows": [
		"装备按形状占格（可旋转），摆放进背包即刻常驻生效（无出口行门槛）；同类最多 2 件；背包扩容在商城购买。商城大件（装备/扩容/学霸笔记/春游）用评价分 ⭐ 支付，消耗品与付费抽取用积分 💰。",
	]})
	(out[out.size() - 1] as Dictionary).rows.append_array(grous)
	# 六、习惯
	var hab_rows: Array = []
	for hid in F.HABITS:
		var hd: Dictionary = F.HABITS[hid]
		var exam := str(hd.get("examDesc", ""))
		hab_rows.append(["%s %s" % [str(hd.get("icon", "")), str(hd.get("name", hid))], str(hd.get("desc", "")) + (("　期末：" + exam) if exam != "" else "")])
	out.append({"title": "六、习惯（自动点亮 · 跨周跨学段）", "rows": [
		"长期行为落盘即累计习惯点（每枚 +1，满 4 点自动点亮并常驻加成）；通用习惯：时间管理（锁定/重摇类操作）、错题复盘（课表含自习）、运动习惯（体育运动格）。",
	]})
	(out[out.size() - 1] as Dictionary).rows.append_array(hab_rows)
	# 七、负面
	var neg_rows: Array = []
	for nid in F.NEG_HABIT_ORDER:
		var nd: Dictionary = F.NEG_HABITS.get(nid, {})
		neg_rows.append(["%s %s" % [str(nd.get("icon", "")), str(nd.get("name", nid))], str(nd.get("desc", ""))])
	out.append({"title": "七、负面系统（固化 · 阈值 · 根治）", "rows": [
		"负向行为落盘即累计纠缠点，满 4 点固化；订正贴/吞噬卡移除来源行为且池中清空时解除固化并转化为思考 +2。",
	]})
	(out[out.size() - 1] as Dictionary).rows.append_array(neg_rows)
	# 八、方法
	var mrows: Array = []
	for mid in F.METHOD_ORDER:
		var md: Dictionary = F.METHODS.get(mid, {})
		var ud: Dictionary = F.METHOD_UNLOCK.get(mid, {})
		mrows.append(["%s %s" % [str(md.get("icon", "")), str(md.get("name", mid))], str(ud.get("desc", "初始解锁")) + "　" + str(md.get("desc", ""))])
	out.append({"title": "八、学习方法（组合解锁 · 佩戴全局生效）", "rows": [
		"满足组合条件自动解锁；佩戴后全局生效（无盘内落位门槛），条件再达成攒顿悟进度升级。",
	]})
	(out[out.size() - 1] as Dictionary).rows.append_array(mrows)
	# 九、考试
	# V14 T1：简版两栏算式打头（与结算逐题主行同口径），完整链降为「详」行
	out.append({"title": "九、期末考试与录取", "rows": [
		"单科满分 300（高考总分 900）。每题一行心算算式：基础 ± 加成 = 得分（如「26 + 19 = 45 分」）；点开题目可见完整公式。",
		"（详）完整公式：基础 × 冲刺 × 等级系数 × 思考 × 属性修正 × 佩戴方法 × 习惯 × 邻接答题牌。答题牌落在盘面空位、与题目相邻才提供加成；考前冲刺耗 3 准备度指定单科 ×1.1（每场 1 次）。准备度每周「无负向落位 + 压力≤50 + 心情≥50」+1，上限 20，跨学段继承。",
	]})
	# 十、跨世与结局
	out.append({"title": "十、人生评审与轮回", "rows": [
		"人生评分至少 %d 分，且身心状态不是透支，即获得轮回资格。合格后可以领证，也可保留资格再练一轮；以后未达标不会撤销资格。" % Game.TRAINING_PASS_SCORE,
		"学段之间继续继承知识、习惯、方法和背包；进入下一轮训练前可选一科免修。后来的人生按录取、习惯、身心等结果展开，不增加新的回合。",
	]})
	# 键盘
	out.append({"title": "键盘操作", "rows": [
		"F11 全屏 ｜ 空格·回车 = 主按钮（结算/推进）｜ Esc 关弹层 ｜ 序章 Space/Enter 快进 ｜ 小剧场点击跳过。",
	]})
	return out
