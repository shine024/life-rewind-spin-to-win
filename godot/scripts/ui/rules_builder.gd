extends RefCounted
## RulesBuilder — 「规则与系统说明」11 节正文（数据驱动，零硬编码数值）
## 从 main_ui._build_rules 原样抽出（B35 标题「玩法指南」与局内 ⚙系统 逐字同源）。
## 局内 main_ui 后续改为委托本类（本次批 main_ui.gd 冻结，见交接报告）。

## 返回 [{title, rows}]；rows 元素为 String（普通行）或 Array [k, v]（表格行）
static func sections(F) -> Array:
	var out: Array = []
	# 一、核心循环
	out.append({"title": "一、核心循环", "rows": [
		"序章 → 5 学段（初一/初二三/高一/高二/高三）日常周 → 期中期末考试 → 升学选校 → 高考 → 结局（13 种）→ 尾声 → 下一世。每周：摇盘落位 → 经营（定向抽取/消耗品/背包/任务/商城）→ 结算本周。",
	]})
	# 二、周回合
	out.append({"title": "二、周回合与转盘", "rows": [
		"中央 3×3 = 周课表课时 + 玩耍格；外圈 12 格 = 习惯池行为随机落位（负向优先落邻接课时最少格、正向最多格）；四角 = 佩戴的学习方法。定向抽取每周 1 次免费、20 积分可再抽；周事件 35% 正面；系统任务每周 1 单（警告任务拒绝 → 效率 -10）。结算后盘面逐格连锁演出，旁白见右下小剧场。",
	]})
	# 三、结算
	out.append({"title": "三、结算与阈值", "rows": [
		"课时经验 = 基础 × 行为等效 × 属性修正 × 方法倍率 × 习惯倍率 × 事件修正。体力<30 疲惫（行为 ×0.7）、脑力<30 脑雾（经验 ×0.7）、压力>85 崩溃（思考减半）、心情<30 厌学。结算产出经验/积分/思考/属性，逐格数字见盘面飘字。",
	]})
	# 四、行为邻接表
	var brows: Array = []
	for bid in F.BEHAVIORS:
		var bd: Dictionary = F.BEHAVIORS[bid]
		brows.append(["%s %s" % [str(bd.get("icon", "")), str(bd.get("name", bid))], str(bd.get("desc", ""))])
	out.append({"title": "四、行为（外圈落位）", "rows": brows})
	# 五、背包
	var grous: Array = []
	for gid in F.BAG_EQUIPS:
		var gd: Dictionary = F.BAG_EQUIPS[gid]
		grous.append(["%s %s（%d×%d · %d 积分）" % [str(gd.get("icon", "")), str(gd.get("name", gid)), int(float(gd.get("w", 1))), int(float(gd.get("h", 1))), int(float(gd.get("price", 0)))], str(gd.get("desc", ""))])
	out.append({"title": "五、背包（装备占格 · 出口行）", "rows": [
		"装备按形状占格（可旋转），任意格触到「底边绿框出口行」才生效；同类最多 2 件；背包扩容在商城购买。",
	]})
	(out[out.size() - 1] as Dictionary).rows.append_array(grous)
	# 六、习惯
	var hab_rows: Array = []
	for hid in F.HABITS:
		var hd: Dictionary = F.HABITS[hid]
		var exam := str(hd.get("examDesc", ""))
		hab_rows.append(["%s %s" % [str(hd.get("icon", "")), str(hd.get("name", hid))], str(hd.get("desc", "")) + (("　期末：" + exam) if exam != "" else "")])
	out.append({"title": "六、习惯（自动点亮 · 跨周跨学段）", "rows": [
		"正向行为每邻接 1 格有效课时 +1 点（单周每行为最多 3 点），满 4 点自动点亮；通用习惯：时间管理（锁定/重摇类操作）、错题复盘（课表含自习）、运动习惯（体育运动格）。",
	]})
	(out[out.size() - 1] as Dictionary).rows.append_array(hab_rows)
	# 七、负面
	var neg_rows: Array = []
	for nid in F.NEG_HABIT_ORDER:
		var nd: Dictionary = F.NEG_HABITS.get(nid, {})
		neg_rows.append(["%s %s" % [str(nd.get("icon", "")), str(nd.get("name", nid))], str(nd.get("desc", ""))])
	out.append({"title": "七、负面系统（固化 · 阈值 · 根治）", "rows": [
		"负向行为邻接课时纠缠累计满 4 点固化；订正贴/错题本移除来源行为且池中清空时解除固化并转化为思考 +2。",
	]})
	(out[out.size() - 1] as Dictionary).rows.append_array(neg_rows)
	# 八、方法
	var mrows: Array = []
	for mid in F.METHOD_ORDER:
		var md: Dictionary = F.METHODS.get(mid, {})
		var ud: Dictionary = F.METHOD_UNLOCK.get(mid, {})
		mrows.append(["%s %s" % [str(md.get("icon", "")), str(md.get("name", mid))], str(ud.get("desc", "初始解锁")) + "　" + str(md.get("desc", ""))])
	out.append({"title": "八、学习方法（组合解锁 · 佩戴四角）", "rows": [
		"满足组合条件自动解锁；佩戴后进入四角获得盘内倍率，未佩戴只保留盘外小加成；条件再达成攒顿悟进度升级。",
	]})
	(out[out.size() - 1] as Dictionary).rows.append_array(mrows)
	# 九、考试
	out.append({"title": "九、期末考试与录取", "rows": [
		"语数英各 1000 分；单题得分 = 基础 × 冲刺 × 等级系数 × 思考 × 属性修正 × 佩戴方法 × 习惯 × 邻接答题牌。答题牌与题目相邻才提供加成；考前冲刺耗 3 准备度指定单科 ×1.1（每场 1 次）。准备度每周「无负向落位 + 压力≤50 + 心情≥50」+1，上限 20，跨学段继承。",
	]})
	# 十、跨世与结局
	out.append({"title": "十、跨世继承与结局", "rows": [
		"学段结算继承：属性偏移/思考/知识等级/习惯/方法/背包/准备度。13 种结局（含隐藏）由最终学历、最强科、习惯数、心态等推导；结局后「带什么回下一世」三科选一免修。",
	]})
	# 键盘
	out.append({"title": "键盘操作", "rows": [
		"F11 全屏 ｜ 空格·回车 = 主按钮（结算/推进）｜ Esc 关弹层 ｜ 序章 Space/Enter 快进 ｜ 小剧场点击跳过。",
	]})
	return out
