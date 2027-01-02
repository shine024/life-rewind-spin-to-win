extends Control
## Main — 主场景根（V14 结构定稿布局）
## 五区：Z1 TopBar(64 徽章胶囊条) / Z2 BoardWrap(546×378 机械转盘：木壳+读数窗+5列reel+拉杆)
##       / Z3 Supervision(694×378 盘外驱动单面板：方法习惯槽+物品档+事件工单) / Z4 TheaterBox(1248×204 宽幅教室剧场带·独立区)
##       / Z5 NarrBar(1248×44 旁白条+指南/结算/下一天)
## 退役：BottomDock（结算/下一天/指南→旁白条；抽取→右栏物品档活动抽取卡；重摇→左盘拉杆）
##       + 序章 PrologueLayer（覆盖层） + 毒舌气泡 SysBubble（右栏浮出）

const BoardCellScript := preload("res://scripts/ui/board_cell.gd")
const SettlePlaybackScript := preload("res://scripts/ui/settle_playback.gd")
const TheaterStageScript := preload("res://scripts/ui/theater_stage.gd") # --script 模式 class_name 不入全局缓存（B28 注记同款纪律）：类名引用改 preload
const TheaterSceneMapScript := preload("res://scripts/ui/theater_scene_map.gd") # 登记项修复组4:考试日族 band 接线判 day_kind 用(#17 映射表)
const UiKit := preload("res://scripts/ui/ui_kit.gd")
const RulesBuilder := preload("res://scripts/ui/rules_builder.gd")
# V13 批 4 卡片化:结局卡面/习惯徽章映射(--script 模式 class_name 不入全局缓存,preload 纪律同上)
const EndingCardMapScript := preload("res://scripts/ui/ending_card_map.gd")
const HabitBadgeMapScript := preload("res://scripts/ui/habit_badge_map.gd")
# V13 修复批 C 项:初高中考试主题常量表(考试板/仪表盘/公式行/日历格随学段切换;零引擎)
const ExamThemeScript := preload("res://scripts/ui/exam_theme.gd")
# V14 T5:学段目标链常量表(顶栏目标胶囊/D1-D3 今日 3 件事单一来源;零引擎)
const GoalChainScript := preload("res://scripts/ui/goal_chain.gd")

# P2 token 收敛：与 UiKit 色板（:root 对应物·单一来源）同值的硬编码色改走常量——
# 纯等价重构（字面量→常量，值不变零视觉差异）；非色板色（一次性调色 tint）保留字面量
const C_INK := UiKit.C_INK
const C_INK_BG := UiKit.C_INK_BG
const C_BADGE_BG := UiKit.C_BADGE_BG
const C_BTN_DARK := UiKit.C_BTN_DARK
const C_PAPER := UiKit.C_PAPER
const C_FG_LIGHT := UiKit.C_FG_LIGHT
const C_RED := UiKit.C_RED
const C_NAVY := UiKit.C_NAVY
const C_GREEN := UiKit.C_GREEN
const C_GOLD_TX := UiKit.C_GOLD_TX
const C_GOLD := UiKit.C_GOLD
const C_GOLD_HI := UiKit.C_GOLD_HI
const C_GRAY := UiKit.C_GRAY
const C_DIM_FG := UiKit.C_DIM_FG
const C_NOTE := UiKit.C_NOTE
const C_NOTE_EDGE := UiKit.C_NOTE_EDGE

var board_cells: Array = []   # 25 个 Panel
var settle_playback = null   # B28 结算连锁演出层（棋盘区 overlay；SettlePlaybackScript 实例。注：--script 模式 class_name 不入全局缓存，勿用类名注解）
var _aim_uid: String = ""    # V15 D4-B：定向落位选格模式的待选卡 uid（每周 1 次）
var _day_replay_summary: Dictionary = {}
var _day_skip_key := KEY_NONE
var sfx_streams := {}   # B33 最简音效（godot/assets/sfx/ 程序生成 wav）


## B33 音效：一次性 player 播完自焚；流缺失（未导入/缺文件）静默跳过
## B35b：实现委托 UiKit.play_sfx（挂 root 播放，切场景瞬间安全；调用点零改动）
## V14 快赢批 QW2：可选 pitch 透传（放榜逐科音调爬升），默认 1.0 行为不变
func _sfx(key: String, vol_db: float = -6.0, pitch: float = 1.0) -> void:
	UiKit.play_sfx(sfx_streams, key, vol_db, pitch)
var cells_by_idx := {}
var rng_ui := RandomNumberGenerator.new()
var stage_band: Control   # R9.1 演出带常驻卡（Supervision 流内，非浮层）


func _ready() -> void:
	# B33 最简音效：预载（缺失文件自动跳过）
	for k in ["ui_click", "chime", "habit", "bad", "spin"]:
		var path := "res://assets/sfx/%s.wav" % k
		if ResourceLoader.exists(path):
			sfx_streams[k] = load(path)
	_ensure_game()
	Game.main_ui = self   # R9：Game.play_stage 桥用（headless verify 经 Game 直驱演出带）
	Game.state_changed.connect(_refresh)
	Game.sys_line_shown.connect(_show_sys_bubble)
	Game.stage_event.connect(_show_stage_event)
	Game.learn_card.connect(_show_learn_card)   # V14 批2：首获弹卡——「学会了什么/得到了什么」卡片
	Game.stage_event.connect(func(_t, _tone): (stage_band.get_node("Timer") as Timer).start())
	_build_static_ui()
	if Game.open_reincarnation:
		Game.open_reincarnation = false
		Game.meta = Game.SV.load_meta()
		_viewing_certificate = true
		if Game.training_certificate().is_empty():
			_return_to_title.call_deferred()
		else:
			_show_certificate()
		return
	# B33 上线收口：启动流——有档续玩，无档开新世（此前无 boot 流程，F5 直进空壳层）
	if Game.state.is_empty():
		if not Game.continue_run():
			Game.start_new_life()
	_refresh()


func _ensure_game() -> void:
	# BoardCell 需要 behavior 表 + 答题牌表（考试局外圈，B33 中文名）
	BoardCellScript.behaviors_cache = Game.F.BEHAVIORS
	var ans := {}
	for a in Game.F.ANSWER_POOL:
		ans[str(a.get("id"))] = a
	BoardCellScript.answers_cache = ans
	# V12 批 2：习惯表（惯性卡吸收格渲染）+ 冲动盲盒池（冲动格/应对弹层）
	BoardCellScript.habits_cache = Game.F.HABITS
	BoardCellScript.impulse_cache = Game.F.IMPULSE_POOL
	BoardCellScript.interest_cache = Game.F.INTEREST_CLASSES


# ============ 静态骨架（v7 定案坐标） ============
func _build_static_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# 纸底
	var paper := ColorRect.new()
	paper.color = C_PAPER
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(paper)
	move_child(paper, 0)
	# 分区容器（V14 五区：顶栏墨底框架，其余=纸/木卡）
	var top := _panel("TopBar", Vector2(0, 0), Vector2(1280, 64), "ink")
	var board_wrap := _panel("BoardWrap", Vector2(16, 70), Vector2(546, 378))
	var right := _panel("Supervision", Vector2(570, 70), Vector2(694, 378))
	var theater := _panel("TheaterBox", Vector2(16, 460), Vector2(1248, 204), "bare")
	var narr := _panel("NarrBar", Vector2(16, 670), Vector2(1248, 44))
	var prologue := _panel("PrologueLayer", Vector2(0, 0), Vector2(1280, 720), "bare")
	prologue.mouse_filter = Control.MOUSE_FILTER_STOP
	prologue.visible = false   # B33：默认隐藏（启动流就绪前不露出空层；_refresh 按 phase 置显）
	_build_top(top)
	_build_board(board_wrap)
	# B28 结算连锁演出层：rect 覆盖棋盘区（与 BoardWrap 同位）、后 add_child 置于 board_cells 之上
	var playback = SettlePlaybackScript.new()
	playback.name = "SettlePlayback"
	playback.position = board_wrap.position
	playback.size = board_wrap.size
	add_child(playback)
	settle_playback = playback
	set_meta("playback", playback)
	_build_right(right)
	_build_theater(theater)   # V14 Z4：剧场带 = 根级独立区（原 Supervision 流内常驻卡退役）
	_theater_band_height(false)   # V15 P1b①：开局即空置态 12% 高（28%→12% 降级项落地；演出激活自动恢复全高）
	_build_narrbar(narr)      # V14 Z5：旁白条（原 BottomDock 按钮并流入）
	theater.set_meta("text", narr.get_meta("text"))   # stage_band "text" meta → 旁白条文本（Timer/跳过回调共用）
	_build_prologue(prologue)
	# B29：弹层/全屏层全部 bare——各构建器自绘底与卡，容器不再铺排子节点（修复历史拉伸）
	var school_layer := _panel("SchoolLayer", Vector2(90, 60), Vector2(1100, 600), "bare")
	school_layer.visible = false
	var track_layer := _panel("TrackLayer", Vector2(90, 60), Vector2(1100, 600), "bare")
	track_layer.visible = false
	var ending_layer := _panel("EndingLayer", Vector2(0, 0), Vector2(1280, 720), "bare")
	ending_layer.visible = false
	var result_layer := _panel("ResultLayer", Vector2(90, 60), Vector2(1100, 600), "bare")
	result_layer.visible = false
	var shop_layer := _panel("ShopLayer", Vector2(90, 60), Vector2(1100, 600), "bare")
	shop_layer.visible = false
	var bag_layer := _panel("BagLayer", Vector2(180, 100), Vector2(920, 520), "bare")
	bag_layer.visible = false
	var methods_layer := _panel("MethodsLayer", Vector2(180, 100), Vector2(920, 520), "bare")
	methods_layer.visible = false
	# V14 批2：九科学力面板——「各科知识在哪看」反馈的常驻答案（档位/经验/进度条+今日到账）
	var knowledge_layer := _panel("KnowledgeLayer", Vector2(240, 110), Vector2(800, 500), "bare")
	knowledge_layer.visible = false
	var subject_layer := _panel("SubjectPickLayer", Vector2(360, 240), Vector2(560, 240), "bare")   # 审计：原 440×200 放不下 9 科按钮
	subject_layer.visible = false
	# V14 T2：错题复盘层（考试日结算后弹——错题一行一句错因+应得分，点行展开完整公式；答对折叠「稳了」组）
	var exam_review_layer := _panel("ExamReviewLayer", Vector2(140, 40), Vector2(1000, 640), "bare")
	exam_review_layer.visible = false
	_build_exam_review(exam_review_layer)
	# V14 批3：Boss 预告页——进考试局（中考/高考）先看每日科目/满分口径/黑天鹅/紧张提示再开考
	#（报告#8/Slice&Dice 意图透明：Boss perDay 数据层已定，缺的只是开局展示）
	var boss_preview := _panel("BossPreviewLayer", Vector2(290, 90), Vector2(700, 540), "bare")
	boss_preview.visible = false
	_build_boss_preview(boss_preview)
	_build_school(school_layer)
	_build_track(track_layer)
	_build_ending(ending_layer)
	_build_result(result_layer)
	_build_shop(shop_layer)
	_build_bag(bag_layer)
	_build_methods(methods_layer)
	_build_knowledge(knowledge_layer)   # V14 批2：学力面板
	_build_subject_pick(subject_layer)
	# B33 上线收口：规则与系统说明层（⚙系统入口；此前 Godot 无任何玩法说明，web 规则页镜像精简版）
	var rules_layer := _panel("RulesLayer", Vector2(90, 60), Vector2(1100, 600))
	rules_layer.visible = false
	_build_rules(rules_layer)
	# R7 epilogue 尾声幕（全屏黑场，盖 EndingLayer）
	var epilogue_layer := _panel("EpilogueLayer", Vector2(0, 0), Vector2(1280, 720), "bare")
	epilogue_layer.visible = false
	epilogue_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_build_epilogue(epilogue_layer)
	# V11 R10-2 「带什么回下一世」选择层（epilogue 后；3 科选 1 免修）
	var keep_layer := _panel("KeepLayer", Vector2(0, 0), Vector2(1280, 720), "bare")
	keep_layer.visible = false
	keep_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_build_keep_layer(keep_layer)
	# V11 R11-3 选择事件卡层（一模卡等；复用 KeepLayer 构建模式）
	var choice_layer := _panel("ChoiceLayer", Vector2(0, 0), Vector2(1280, 720), "bare")
	choice_layer.visible = false
	choice_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_build_choice_layer(choice_layer)
	# V12 批 2 §15.1.2：冲动卡应对弹层（复用 choice 层构建模式；选项走 Game.choose_impulse）
	var impulse_layer := _panel("ImpulseLayer", Vector2(0, 0), Vector2(1280, 720), "bare")
	impulse_layer.visible = false
	impulse_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_build_choice_layer(impulse_layer)
	# V11 R11-3 序章快剪 Timer（2 世起每 0.7s 自动推进一拍）
	var story_timer := Timer.new()
	story_timer.name = "StoryAutoTimer"
	story_timer.wait_time = 0.7
	story_timer.autostart = false
	story_timer.timeout.connect(func():
		if Game.state.get("phase") == "story" and float(Game.meta.get("life", 1.0)) >= 2.0:
			Game.story_advance()
		else:
			story_timer.stop())
	add_child(story_timer)
	# 修（UI 审计 2026-12-29）：弹层模态背景——此前商城/背包/方法/规则/报告/选校/选科弹层背后主界面全亮且仍可点
	#（旁白条「结算今天」「下一天」、顶栏按钮在弹层打开时照样触发）。暗化背景 + 拦截输入；_process 按弹层可见性自动显隐。
	# 层序：主界面之上、全部弹层之下（紧贴 SchoolLayer 之前）
	var modal_dim := ColorRect.new()
	modal_dim.name = "ModalDim"
	modal_dim.color = Color(0.07, 0.06, 0.05, 0.52)
	modal_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_dim.visible = false
	add_child(modal_dim)
	move_child(modal_dim, school_layer.get_index())
	_build_return_title_confirm()
	for layer_name in MODAL_LAYERS + FLOW_LAYERS + ["ReturnTitleConfirm"]:
		var layer := get_node(NodePath(layer_name)) as Control
		layer.visibility_changed.connect(_modal_visibility_changed.bind(layer))


## 触发模态背景的弹层（任一可见即暗化）
const MODAL_LAYERS := ["SchoolLayer", "TrackLayer", "ResultLayer", "ShopLayer", "BagLayer", "MethodsLayer", "SubjectPickLayer", "RulesLayer", "ExamReviewLayer", "KnowledgeLayer", "BossPreviewLayer"]
const FLOW_LAYERS := ["PrologueLayer", "EndingLayer", "EpilogueLayer", "KeepLayer", "ChoiceLayer", "ImpulseLayer"]
var _modal_returns: Dictionary = {}


func _top_modal() -> Control:
	for i in range(get_child_count() - 1, -1, -1):
		var layer := get_child(i) as Control
		if layer != null and layer.visible and (str(layer.name) in MODAL_LAYERS or str(layer.name) in FLOW_LAYERS or layer.name == &"ReturnTitleConfirm"):
			return layer
	return null


func _focus_top_modal() -> void:
	var layer := _top_modal()
	var owner := get_viewport().gui_get_focus_owner()
	if layer != null and (owner == null or owner.is_queued_for_deletion() or not layer.is_ancestor_of(owner)):
		UiKit.focus_modal(layer)


func _modal_visibility_changed(layer: Control) -> void:
	if layer.visible:
		var owner := get_viewport().gui_get_focus_owner()
		if owner != null and not layer.is_ancestor_of(owner):
			_modal_returns[layer] = weakref(owner)
	else:
		var saved: WeakRef = _modal_returns.get(layer)
		_modal_returns.erase(layer)
		var previous: Control = saved.get_ref() if saved != null else null
		var top := _top_modal()
		if is_instance_valid(previous) and previous.is_visible_in_tree() and (top == null or top.is_ancestor_of(previous)):
			previous.grab_focus()
	_focus_top_modal.call_deferred()


func _process(_delta: float) -> void:
	# V15 P0:短弹层高度自适应的确定性执行点——show 函数挂标记,次帧布局落定后量(同步量虚高,deferred 在
	# headless --script 下实测不落,走本路径必达)
	if _fit_pending != null:
		var fl: Control = _fit_pending
		_fit_pending = null
		if is_instance_valid(fl):
			_fit_modal_height(fl)
	_focus_top_modal()
	var dim: Node = get_node_or_null("ModalDim")
	if dim == null:
		return
	var any := false
	for n in MODAL_LAYERS:
		var ln: Node = get_node_or_null(NodePath(n))
		if ln != null and (ln as CanvasItem).visible:
			any = true
			break
	if (dim as CanvasItem).visible != any:
		(dim as CanvasItem).visible = any


## B29 UI 质感批：variant = "card"（纸白卡）| "ink"（墨底框架）| "bare"（裸 Control——覆盖层自绘底/卡，容器不铺排子节点）
func _panel(node_name: String, pos: Vector2, size: Vector2, variant: String = "card") -> Control:
	# B35b：委托 UiKit（色板/样式单一来源）；签名与行为保持不变，调用点零改动
	return UiKit.panel(self, node_name, pos, size, variant)


func _label(parent: Control, text: String, size: int, color: Color = C_INK) -> Label:
	# B35b：委托 UiKit
	return UiKit.label(parent, text, size, color)


## B29：按钮三态（hover 提亮 / 按下压暗 / 置灰）+ 手型光标 + 统一内边距
## B35b：样式委托 UiKit.button（with_focus=false 与原 focus=StyleBoxEmpty 等价）；
## B33 全按钮统一点击音仍在本侧接线（title 侧按钮各自接线，避免双播）
func _button(parent: Control, text: String, font_size: int, bg: Color, fg: Color) -> Button:
	var b := UiKit.button(parent, text, font_size, bg, fg, true)
	b.pressed.connect(_sfx.bind("ui_click"))
	return b


# ---- 顶栏（v4 改2：纸面墨描边像素胶囊——评审 P0#2，弃深褐半透明 APP 观感）----
## agnes 像素图标查询（目录下存在即加载；v9）
func _icon_tex(dir: String, id: String) -> Texture2D:
	var path := "res://assets/icons/%s/%s.png" % [dir, id]
	return load(path) if ResourceLoader.exists(path) else null


func _icon_tex_any(dir_a: String, dir_b: String, id: String) -> Texture2D:
	var t := _icon_tex(dir_a, id)
	return t if t != null else _icon_tex(dir_b, id)


## 胶囊 pill（v4 纸面 f3eee2 底 + 2px 墨描边 + 圆角 4 + 墨字；越阈砖红见 _refresh）
## 返回 {root, panel, num(数值 Label)}；tex!=null 时 icon Label 换像素贴图（v9）
func _pill(parent: Control, icon: String, gold: bool = false, tex: Texture2D = null) -> Dictionary:
	var pill := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_PAPER
	sb.border_color = UiKit.C_GOLD_HI if gold else C_INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	pill.add_theme_stylebox_override("panel", sb)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(pill)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 3)
	pill.add_child(hb)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(14, 14)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(tr)
	else:
		_label(hb, icon, 12, C_INK)
	var num := _label(hb, "0", 16 if gold else 15, C_INK)
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return {"root": pill, "panel": pill, "num": num}


func _build_top(top: Control) -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 6)
	top.add_child(hb)
	var stage_lbl := _label(hb, "初一·七年级\n第1天/共%d · 第1世" % int(Game.F.DAYS_PER_SEMESTER), 15, C_FG_LIGHT) # V13 日循环：初始串天口径（真值由 _refresh 按 era_unit_day_of/_unit_days 动态刷；V15 P2 轮→世）
	stage_lbl.custom_minimum_size = Vector2(150, 0)
	stage_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stage_lbl.tooltip_text = "一学年=上·下两学期，各约 30 个天回合；学期末结算后升学\n「第 N 世」=走到结局后转生重来的次数（跨世保留方法/习惯/背包）"   # V14 批1：试玩反馈「顶栏没悬浮」；V15 P2:「轮」措辞随主显示改「世」
	# 五属性胶囊（stats 像素贴图 v9；越阈数值砖红见 _refresh）
	var stat_lbls: Array = []
	# V14 批1：顶栏 tooltip 补足——原只写资源名两个字≈没标（试玩反馈「最上一行没标也没悬浮」），补含义与警戒线
	var stat_tips := ["体力：行动与学习消耗；≤35 越阈（顶栏/三选一参照行同口径描红）", "脑力：学习与思考的核心资源，不足拖累效率", "心情：过低易触发负面事件；<30 越阈描红", "压力：≥65 越阈描红，长期高压走向 burnout", "效率：经验获取与行动结算倍率"]
	var stat_icons := ["stamina", "brain", "mood", "stress", "efficiency"]
	for i in range(5):
		var pd := _pill(hb, ["🌙", "🧠", "😊", "😰", "⚡"][i], false, _icon_tex("stats", stat_icons[i]))
		pd.panel.tooltip_text = stat_tips[i]
		stat_lbls.append(pd.num)
	var vsep := ColorRect.new()
	vsep.color = Color("4a4136")
	vsep.custom_minimum_size = Vector2(2, 26)
	vsep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(vsep)
	# 状态胶囊（思考/逻辑/准备）+ 资源胶囊（积分/评价分）——B36/V11 M3：评价分 = 日常表现货币（商城大件+付费加转）
	var sub_lbls: Array = []
	# 顶栏右侧留出弹性空间
	var spacer := Control.new()
	# V14 批1：货币胶囊语义写明——「积分 vs 评价分」双币口径是商城被骗感的另一半根因
	var sub_tips := ["思考：方法解锁与顿悟的积累资源", "逻辑：理科引擎资源，解题与考试消耗", "准备：考试冲刺资源（x/20，答题卡与冲刺消耗）", "积分 💰：日常通用货币——转盘/周薪/周任务获得，商城大部分商品支付", "评价分 ⭐：周表现折算+单科溢出获得——装备/扩容/学霸笔记/春游等大件用它买（与积分是两种货币）"]
	for i in range(5):
		var cfg: Array = [["🤔", false], ["🧩", false], ["🎒", false], ["💰", true], ["⭐", true]][i]
		var icon_ids := ["thinking", "logic", "prep", "sp", "prep"]
		var sb := _pill(hb, str(cfg[0]), cfg[1], _icon_tex("stats", icon_ids[i]))
		sb.panel.tooltip_text = sub_tips[i]
		sub_lbls.append(sb.num)
	# V14 T9：幸运值独立胶囊（随机事件/考试黑马概率的可见状态）
	var luck_pill := _pill(hb, "🍀", true, _icon_tex("stats", "luck"))
	luck_pill.panel.tooltip_text = "幸运值：影响随机事件与意外转机"
	top.set_meta("luck_lbl", luck_pill.num)
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(spacer)
	# V14 批2：九科学力常驻入口——「各科知识在哪看」反馈；档位/经验/进度条/今日到账一屏
	var know_btn := _button(hb, "📊 学力", 13, C_BTN_DARK, C_FG_LIGHT)
	know_btn.name = "KnowBtn"
	know_btn.tooltip_text = "九科当前档位与经验——分科知识从这里看（今日到账也在这）"
	know_btn.pressed.connect(func():
		$KnowledgeLayer.visible = true
		_knowledge_layer_refresh($KnowledgeLayer))
	# V14 T5：学段目标链胶囊——「现在为什么努力」常驻顶栏（点击看玩法说明；文案 _refresh 按学段刷）
	var goal_chip := _button(hb, "🎯 目标", 13, C_BTN_DARK, C_FG_LIGHT)
	goal_chip.name = "GoalChip"
	goal_chip.tooltip_text = "当前学段目标（点击打开玩法说明）"
	goal_chip.pressed.connect(func():
		$RulesLayer.visible = true)
	top.set_meta("goal_chip", goal_chip)
	var track_btn := _button(hb, "调整选科", 14, C_BTN_DARK, C_FG_LIGHT)
	track_btn.hide()
	track_btn.pressed.connect(_open_track_change)
	top.set_meta("track_btn", track_btn)
	var sys_btn := _nav_button(hb, "系统", "consumables", "intel")
	sys_btn.tooltip_text = "玩法说明与系统规则"   # V14 批1：导航按钮悬浮补足
	sys_btn.pressed.connect(func():
		$RulesLayer.visible = not $RulesLayer.visible)   # B33：规则与系统说明（原死占位）
	# 修（UI 审计 2026-12-29）：商城入口自 12-29 12:33 V14 五区重构（4ace8a4，底栏退役）起消失——
	# 全工程无任何按钮调用 shop_toggle(true)，商城/扩容/装备/消耗品/重摇券在真实游玩中不可达（各处提示却让玩家「去商城」）。
	var shop_btn := _nav_button(hb, "商城", "stats", "sp")
	shop_btn.name = "ShopBtn"
	shop_btn.tooltip_text = "系统商城：💰 积分 / ⭐ 评价分双币——价签图标=支付币种，余额在商城头部"   # V14 批1
	shop_btn.pressed.connect(_open_shop)
	var bag_btn := _nav_button(hb, "背包", "equips", "bagpack")
	bag_btn.tooltip_text = "背包：装备摆进格子才常驻生效；托盘「待放置区」的装备未生效"   # V14 批1
	bag_btn.pressed.connect(func():
		Game.ui_flags.bag_open = true
		$BagLayer.visible = true
		_bag_refresh($BagLayer))
	top.set_meta("stage_lbl", stage_lbl)
	top.set_meta("stat_lbls", stat_lbls)
	top.set_meta("res_lbl", sub_lbls[3])
	top.set_meta("review_lbl", sub_lbls[4])
	top.set_meta("sub_lbls", sub_lbls)
	top.set_meta("shop_btn", shop_btn)
	top.set_meta("sys_btn", sys_btn)
	top.set_meta("bag_btn", bag_btn)


func _nav_button(parent: Control, text: String, icon_dir: String, icon_id: String) -> Button:
	var b := _button(parent, text, 14, C_BTN_DARK, C_FG_LIGHT)
	b.icon = _icon_tex(icon_dir, icon_id)
	b.add_theme_constant_override("icon_max_width", 18)
	return b


## 打开商城（顶栏入口）：引擎 buy_item 要求 state.shop.open——必须先走 Game.shop_toggle(true) 再显层刷新
func _open_shop() -> void:
	Game.shop_toggle(true)
	$ShopLayer.visible = true
	_shop_refresh($ShopLayer)


# ---- 左盘（V14 机械转盘试稿：木壳机器身 + 读数窗 + 5 列 reel 卷轴 + 右侧拉杆）----
func _build_board(wrap: Control) -> void:
	# 木壳机身：对角渐变 #68513b→#2b2119(64%)→#493323 + 金褐 ridge 边
	var wood_sb := StyleBoxFlat.new()
	wood_sb.bg_color = Color("2b2119")
	wood_sb.border_color = Color("98764c")
	wood_sb.set_border_width_all(4)
	wood_sb.set_corner_radius_all(12)
	wood_sb.shadow_color = Color(0.098, 0.071, 0.055, 0.7)
	wood_sb.shadow_size = 6
	wrap.add_theme_stylebox_override("panel", wood_sb)
	var wood_tex := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color("68513b"), Color("2b2119"), Color("493323")])
	gr.offsets = PackedFloat32Array([0.0, 0.64, 1.0])
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 1)
	gt.width = 64
	gt.height = 64
	wood_tex.texture = gt
	wood_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	wood_tex.stretch_mode = TextureRect.STRETCH_SCALE
	wood_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(wood_tex)
	# 内容流（右侧留 44px 拉杆位）
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 44)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 10)
	wrap.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	margin.add_child(col)
	# 金飘带标题（设计图：人生轨迹 · 5×5 全随机转盘）
	var title := _label(col, "人生轨迹 · 5×5 全随机转盘", 14, Color("f6d58a"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 读数窗（V14 reel-readout：黑底金字，课表计数/答题进度/结算摘要）
	var readout_wrap := PanelContainer.new()
	readout_wrap.name = "Readout"
	var ro_sb := StyleBoxFlat.new()
	ro_sb.bg_color = Color("1b2019")
	ro_sb.set_corner_radius_all(6)
	ro_sb.set_border_width_all(3)
	ro_sb.border_color = Color("9b7848")
	ro_sb.content_margin_left = 12
	ro_sb.content_margin_right = 12
	ro_sb.content_margin_top = 3
	ro_sb.content_margin_bottom = 3
	readout_wrap.add_theme_stylebox_override("panel", ro_sb)
	readout_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(readout_wrap)
	var readout := _label(readout_wrap, "本次收益 ｜ 待结算", 16, Color("f9df9b"))
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	readout.clip_text = true
	readout.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	readout.mouse_filter = Control.MOUSE_FILTER_STOP
	readout.set_meta("readout", "本局收益读数窗（黑底金字）")
	wrap.set_meta("readout", readout)
	# 深色滚筒框 + 5 列 reel + 右侧拉杆
	_build_board_grid(col)
	# v4b：机械角件（重设计稿金属角牌+金铆钉）——纯 draw 零素材，补齐木壳框体特征
	var frame_deco := Control.new()
	frame_deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame_deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame_deco.draw.connect(func():
		var w := wrap.size.x
		var hgt := wrap.size.y
		var ink := Color("191410")
		var plate := Color("6b5335")
		var gold := Color("e8c96a")
		for c in [Vector2(5, 5), Vector2(w - 5, 5), Vector2(5, hgt - 5), Vector2(w - 5, hgt - 5)]:
			var p: Vector2 = c
			var dx := -1.0 if p.x > w * 0.5 else 1.0
			var dy := -1.0 if p.y > hgt * 0.5 else 1.0
			frame_deco.draw_rect(Rect2(Vector2(minf(p.x, p.x + dx * 26), minf(p.y, p.y + dy * 7)), Vector2(26, 7)), ink)
			frame_deco.draw_rect(Rect2(Vector2(minf(p.x, p.x + dx * 7), minf(p.y, p.y + dy * 26)), Vector2(7, 26)), ink)
			frame_deco.draw_rect(Rect2(Vector2(minf(p.x + dx * 2, p.x + dx * 24), minf(p.y + dy * 2, p.y + dy * 5)), Vector2(22, 3)), plate)
			frame_deco.draw_rect(Rect2(Vector2(minf(p.x + dx * 2, p.x + dx * 5), minf(p.y + dy * 2, p.y + dy * 24)), Vector2(3, 22)), plate)
			frame_deco.draw_rect(Rect2(Vector2(minf(p.x + dx * 7, p.x + dx * 12), minf(p.y + dy * 7, p.y + dy * 12)), Vector2(4, 4)), gold))
	wrap.add_child(frame_deco)
	_build_lever(wrap)


var reel_boxes: Array = []   # 5 列 reel 容器（V14 机械转盘）


func _build_board_grid(col: VBoxContainer) -> void:
	var drum := PanelContainer.new()
	var drum_sb := StyleBoxFlat.new()
	drum_sb.bg_color = Color("211811")
	drum_sb.set_corner_radius_all(6)
	drum_sb.set_border_width_all(2)
	drum_sb.border_color = Color("8e6b46")
	drum_sb.set_content_margin_all(4)
	drum.add_theme_stylebox_override("panel", drum_sb)
	drum.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(drum)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	drum.add_child(row)
	# 5 列 reel（竖列卷轴：每列独立容器装 5 格）
	# 修（UI 审计 2026-12-29）：此前按列 append（c 外层/r 内层）→ board_cells 为列优先序，而 _refresh 按行优先
	# board_cells[i].setup(i, board[i]) 重编号：盘面实际是引擎盘面的转置，且悬停 lambda 捕获的建盘下标 ≠ 当前格 idx，
	# 悬停说明指向对角镜像格。改为按盘面下标定位写入：board_cells[i] ↔ 物理格 (i/5, i%5) ↔ state.board[i]
	board_cells.resize(25)
	for c in range(5):
		var reel := VBoxContainer.new()
		reel.name = "Reel%d" % c
		var reel_sb := StyleBoxFlat.new()
		reel_sb.bg_color = Color("72614a")
		reel_sb.set_corner_radius_all(5)
		reel_sb.set_border_width_all(1)
		reel_sb.border_color = Color("916c43")
		reel_sb.set_content_margin_all(2)
		reel.add_theme_stylebox_override("panel", reel_sb)
		reel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		reel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(reel)
		reel_boxes.append(reel)
		# V14 批4：列语义标签——第 2/4 列=时间列（课时/考题，engine ZONE_TIME_SLOTS 恒占 idx%5∈{1,3}），
		# 其余=内容列（行为/玩耍/冲动/空白）。拍板 B 的「时间列每周轮换」踩组5 冻结红线
		# （改 _zone_relayout=邻接/联动分布变=平衡面），登记组5 解冻后做——本批先把既有列语义标出来
		#（报告#13：列条纹仅底纹，注意力不分层）
		var reel_tag := _label(reel, "⏰ 时间" if c == 1 or c == 3 else "🎲 内容", 9, Color("d8c9a8"))
		reel_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		reel_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for r in range(5):
			var i := r * 5 + c
			var cell = BoardCellScript.new()
			cell.setup(i, {})
			cell.cell_clicked.connect(_on_cell_clicked)
			# B26 PC hover：悬停即出格说明——取悬停时刻的 cell.idx（不依赖建盘下标）
			cell.mouse_entered.connect(func():
				var d: Dictionary = _cell_data_now(cell.idx)
				if not d.is_empty():
					_show_cell_tooltip(cell.idx, d))
			reel.add_child(cell)
			board_cells[i] = cell


## 拉杆（v4 改8 像素化重绘：方槽+矩形杆+块面球+墨牌金字「重摇」——评审 P2#8 弃光滑渐变圆球）
## 注：挂 Main 根（BoardWrap 是 PanelContainer，子节点会被容器布局拉满，绝对定位失效）
func _build_lever(wrap: Control) -> void:
	var lever := Button.new()
	lever.name = "Lever"
	lever.position = wrap.position + Vector2(546 - 42, 112)
	lever.size = Vector2(36, 164)
	# V14 T16：日常拉杆=结算并推进，考试态才是内容重摇
	lever.tooltip_text = "日常：拉杆自动结算，选一张安排卡后进入新一天\n考试：拉杆重摇考试盘（今天免费 %d 次 → 重摇券）" % int(Game.F.FREE_REROLL_PER_DAY)   # V15 P2：常量化引用（交接 §三④）
	lever.focus_mode = Control.FOCUS_NONE
	lever.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "disabled"]:
		lever.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var main := wrap.get_parent()
	main.add_child(lever)
	# 修（UI 审计 2026-12-29）：序章层先建、拉杆后加 → 拉杆曾画在序章正文之上（三幕文字被红球杆横穿）。把序章层抬到拉杆之上
	var pro: Node = main.get_node_or_null("PrologueLayer")
	if pro != null and pro.get_index() < lever.get_index():
		main.move_child(pro, lever.get_index() + 1)
	lever.set_meta("pull", 0.0)   # 压杆偏移 px（动画驱动，_draw_pixels 读取）
	lever.draw.connect(func(): _draw_lever_pixels(lever))
	# 点击：压杆动画 + V14 T16 日推进（拉杆=自动结算今天→进入新一天；考试态保留原重摇语义）
	lever.pressed.connect(func():
		if board_lock or not _day_replay_summary.is_empty() or _top_modal() != null:
			return
		_lever_pull_anim(lever)
		_sfx("spin", -8.0)
		if str(Game.state.get("phase")) == "daily":
			_on_daily_action()
		elif not Game.reroll():
			Game.stage_event.emit(Game.last_error if str(Game.last_error) != "" else "当前不能重摇", "bad")
		else:
			_clear_board_selection())


## 拉杆剩余次数（展示用）：今日免费次数 + 消耗品「重摇券」持有数（与 engine.reroll_board 的扣减顺序一致）
func _reroll_left() -> int:
	var s: Dictionary = Game.state
	var cons: Dictionary = s.get("consumables") if s.get("consumables") is Dictionary else {}
	return int(float(s.get("rerollsThisDay", 0.0))) + int(float(cons.get("reroll", 0.0))) # V12 §7.4：免费加转 1 次/天


## 拉杆像素件绘制（draw_rect 块面叠：槽道/杆身/六段红球/重摇墨牌；墨牌带剩余次数）
func _draw_lever_pixels(lever: Button) -> void:
	var x := lever.size.x * 0.5
	var pull := float(lever.get_meta("pull", 0.0))
	var y := 22.0 + pull + (16.0 if board_lock else 0.0)
	var daily: bool = Game.state.get("phase") == "daily"
	var left := int(Game.F.FREE_REROLL_PER_DAY) if daily else _reroll_left()   # V15 P2：常量化引用（交接 §三④；日常态仅展示色,拉杆=结算语义）
	var ball_col := Color("b84d38") if left > 0 else Color("6b4a40")   # 无次数：球面变暗
	var plate_fg := Color("e8c96a") if left > 0 else Color("9c8f78")
	# 方槽（墨壳 + 深膛）
	lever.draw_rect(Rect2(x - 7, 34, 14, 58), Color("191410"))
	lever.draw_rect(Rect2(x - 5, 36, 10, 54), Color("352619"))
	# 矩形杆身（墨芯 + 黄铜面）
	lever.draw_rect(Rect2(x - 6, y, 12, 100 - y), Color("191410"))
	lever.draw_rect(Rect2(x - 4, y, 8, 98 - y), Color("c7a16b"))
	# 块面球：6 段矩形叠出圆形轮廓（深红底 + 亮红面 + 左上高光）
	var rows := [[9.0, 0.0], [13.0, 3.0], [15.0, 6.0], [15.0, 9.0], [13.0, 12.0], [9.0, 15.0]]
	for r in rows:
		lever.draw_rect(Rect2(x - r[0] / 2 - 2, y - 2 + r[1], r[0] + 4, 5), Color("53251c"))
	for r in rows:
		lever.draw_rect(Rect2(x - r[0] / 2, y - 2 + r[1], r[0], 5), ball_col)
	if left > 0:
		lever.draw_rect(Rect2(x - 5, y + 1, 4, 3), Color("e18961"))
	# 两行墨牌：窄拉杆位不压缩剩余次数字号。
	lever.draw_rect(Rect2(x - 24, 118, 48, 42), Color("191410"))
	lever.draw_rect(Rect2(x - 22, 120, 44, 38), C_BADGE_BG)
	var font := get_theme_default_font()
	lever.draw_string(font, Vector2(x - 22, 135), "过天" if daily else "重摇", HORIZONTAL_ALIGNMENT_CENTER, 44, 14, plate_fg)
	lever.draw_string(font, Vector2(x - 22, 153), ("明天" if daily else "×%d" % left), HORIZONTAL_ALIGNMENT_CENTER, 44, 14 if daily else 18, plate_fg)


## 拉杆压下回弹（pull 偏移 0→16→0，逐帧重绘像素件）
func _lever_pull_anim(lever: Button) -> void:
	var tw := create_tween()
	tw.tween_method(func(v: float):
		lever.set_meta("pull", v)
		lever.queue_redraw(), 0.0, 16.0, 0.10)
	tw.tween_method(func(v: float):
		lever.set_meta("pull", v)
		lever.queue_redraw(), 16.0, 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


var selected_cell := -1  # 选中的行为卡格（-1 无）

## B26：hover 时取当前格数据（与点击路径同源：state.board[idx]）
func _cell_data_now(idx: int) -> Dictionary:
	var board: Array = Game.state.get("board", []) if Game.state.get("board") is Array else []
	return board[idx] if idx < board.size() else {}


func _on_cell_clicked(idx: int) -> void:
	if board_lock:
		return
	# V15 D4-B：定向落位选格模式优先（每周 1 次；点空行为格=定向，其他格=礼貌取消）
	if bool(Game.ui_flags.get("aim_pick", false)):
		_handle_aim_pick(idx)
		return
	var s: Dictionary = Game.state
	# B27 随机落位制：手牌放置分支已删（hand_sel 全项目无设置点，分支不可达——V11 手牌 UI 退役遗留）
	if s.get("settled"):
		Game.stage_event.emit("本周最后一天已结算——点「下一天」并入周结、进入下周" if _is_week_end(s) else "今天已结算，请点「下一天」", "info")
		return
	var board: Array = s.get("board", [])
	var data: Dictionary = board[idx] if idx < board.size() else {}
	var b = data.get("behavior")
	if selected_cell < 0:
		# 第一次点击：行为卡 → 选中；课时/玩耍 → tooltip
		if b != null:
			selected_cell = idx
			board_cells[idx].set_selected(true)
			for n in Game.F.NEIGHBORS[idx]:
				board_cells[n].set_neighbor_highlight(true)
			var def: Dictionary = BoardCellScript.behaviors_cache.get(str(b.get("id")), {})
			Game.stage_event.emit("已选中「%s」——点击目标格交换位置，再点自己取消" % str(def.get("name", "")), "item")
		else:
			_show_cell_tooltip(idx, data)
	else:
		# 第二次点击：交换或取消
		if idx == selected_cell:
			_clear_board_selection()
			return
		var sel_data: Dictionary = board[selected_cell]
		var tgt_kind := str(data.get("kind", ""))
		if sel_data.get("behavior") != null and (data.get("behavior") != null or tgt_kind == "behavior" or tgt_kind == "empty"):
			# 交换两格 behavior（V14 v2：全盘行为格↔行为格；行为格→空位）
			var tmp = sel_data.behavior
			sel_data.behavior = data.get("behavior")
			data.behavior = tmp
			_clear_board_selection()
			Game.SV.save_run(s)
			Game.state_changed.emit()
			# V14 T7 落位即时预估：纯读 describe_daily_behavior——旁白条直接给出新位置的邻接收益预估
			var est: Dictionary = Game.F.describe_daily_behavior(s, {"id": str(tmp.get("id", "")), "placedAt": idx, "tier": float(tmp.get("tier", 1.0))})
			Game.stage_event.emit((str(est.get("text", "行为落位调整完成")) if not est.is_empty() else "行为落位调整完成"), str(est.get("tone", "item")))
		else:
			_clear_board_selection()
			_show_cell_tooltip(idx, data)


func _clear_board_selection() -> void:
	if selected_cell < 0:
		return
	board_cells[selected_cell].set_selected(false)
	selected_cell = -1
	for c in board_cells:
		c.set_neighbor_highlight(false)


func _show_cell_tooltip(idx: int, data: Dictionary) -> void:
	## 单格说明（对齐 engine inspectDailyCell 语义的轻量版）
	var txt := ""
	var cell_kind := str(data.get("kind", ""))
	if cell_kind == "behavior" or data.get("behavior") != null:
		var b = data.get("behavior")
		if b == null:
			txt = "行为格：行为池里的行为卡会随机落进全盘空位"
		else:
			var def: Dictionary = BoardCellScript.behaviors_cache.get(str(b.get("id")), {})
			txt = "%s %s（%s）：%s" % [str(def.get("icon", "")), str(def.get("name", "")), ("正向" if def.get("positive") else "负向"), str(def.get("desc", ""))]
			# V15 P2(评审 1.5-i):「·通用」后缀首见即释——通用=邻接任意科目课时都生效(相对专属科目行为)
			if str(def.get("name", "")).contains("·通用"):
				txt += "\n·通用：邻接任意科目课时都生效（专属行为只加成特定科目）"
	elif data.kind == "course":
		txt = "%s：%s" % [BoardCellScript.subject_name(str(data.get("content", ""))), "与相邻行为卡产生加成（8 邻域）"]
	elif data.kind == "play":
		txt = "%s：%s" % [BoardCellScript.play_name(str(data.get("content", "play"))), "可被装备/爱好替换"]
	elif data.kind == "interest":
		var id := str(data.get("content", ""))
		var lesson: Dictionary = Game.F.INTEREST_CLASSES.get(id, {})
		var skills: Dictionary = Game.state.get("interestSkills", {})
		txt = "%s · 熟练度 %d/%d · %s" % [str(lesson.get("name", "兴趣班")), int(skills.get(id, 0)), Game.F.INTEREST_SKILL_CAP, str(lesson.get("desc", ""))]
	elif data.kind == "question":
		var q: Dictionary = data.get("question", {})
		txt = "%s · 基础 %s 分%s%s" % [str(q.get("name", "")), str(q.get("base", 0)), "（计算题）" if q.get("calc") else "", "（难题）" if q.get("hard") else ""]
	Game.stage_event.emit(txt, "info")


# ---- 右督导台（B29：分区卡片化——事件/工单/池子/流水各归位）----
## 督导台内嵌小节卡：返回 body VBox（调用方往里放内容）
func _section_card(parent: Control, title: String) -> VBoxContainer:
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ea")
	sb.border_color = Color("ddd3bd")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 3
	sb.content_margin_bottom = 5
	card.add_theme_stylebox_override("panel", sb)
	parent.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)
	_label(v, title, 12, C_GOLD_TX)
	# v8：羊皮纸卡角铆钉（重设计稿手账夹页感；draw 零素材，加在内容之上）
	var rivets := Control.new()
	rivets.set_anchors_preset(Control.PRESET_FULL_RECT)
	rivets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rivets.draw.connect(func():
		var w := card.size.x
		var h := card.size.y
		var dk := Color("8a6a3c")
		for p in [Vector2(3, 3), Vector2(w - 7, 3), Vector2(3, h - 7), Vector2(w - 7, h - 7)]:
			rivets.draw_rect(Rect2(p, Vector2(4, 4)), dk))
	rivets.resized.connect(rivets.queue_redraw)
	card.add_child(rivets)
	return v


func _build_right(right: Control) -> void:
	# V14 右栏单面板（纸面质感：米色 + 墨边 3px）
	var drive_sb := StyleBoxFlat.new()
	drive_sb.bg_color = Color("f4eedd")
	drive_sb.border_color = C_INK
	drive_sb.set_border_width_all(3)
	drive_sb.set_corner_radius_all(14)
	drive_sb.shadow_color = Color(0.098, 0.071, 0.055, 0.45)
	drive_sb.shadow_size = 6
	right.add_theme_stylebox_override("panel", drive_sb)
	# B26b：VBox 包进 ScrollContainer——内容超高时滚动兜底
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	sc.add_child(vb)
	# 面板标题（楷体感居中 + 双侧引线）
	var title := _label(vb, "───  盘外驱动 · 方法 / 习惯 / 物品  ───", 15, C_INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 段1【学习方法 · 习惯槽】chips（V14 chiprow）+ 管理 ▸
	var seg1 := _seg_head(vb, "【学习方法 · 习惯槽】", "管理 ▸")
	seg1.pressed.connect(func():
		$MethodsLayer.visible = true
		_methods_refresh($MethodsLayer))
	var chiprow := FlowContainer.new()
	chiprow.name = "ChipRow"
	chiprow.add_theme_constant_override("h_separation", 4)
	chiprow.add_theme_constant_override("v_separation", 3)
	vb.add_child(chiprow)
	chiprow.set_meta("chip_n", 0)
	# 段2【常驻物品档】itemrow（活动抽取大卡 + 装备卡）+ 背包 ▸
	var seg2 := _seg_head(vb, "【常驻物品档】", "🎒 背包 ▸")
	seg2.pressed.connect(func():
		Game.ui_flags.bag_open = true
		$BagLayer.visible = true
		_bag_refresh($BagLayer))
	var itemrow := HBoxContainer.new()
	itemrow.name = "ItemRow"
	itemrow.add_theme_constant_override("separation", 6)
	vb.add_child(itemrow)
	# V15 P1c①（评审 1.2-b）：当前供给缺口行——抽取入口旁的落位预期提示（纯读聚合零引擎改动：
	# weekCourses 课时格数 vs habitPool×HABIT_ABSORB_GAIN.subj 供给映射）。考试周/无课表隐藏
	var supply_lbl := _label(vb, "", 11, C_GRAY)
	supply_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	supply_lbl.visible = false
	right.set_meta("supply_gap", supply_lbl)
	# 周事件 / 督导工单 duo（并排双卡）
	var duo := HBoxContainer.new()
	duo.add_theme_constant_override("separation", 6)
	duo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(duo)
	var ev_body := _duo_box(duo, "🗓 周事件", 38)
	var event_lbl := _label(ev_body, "本周平静无事", 12)
	event_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	event_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var q_body := _duo_box(duo, "📋 督导工单", 62)
	q_body.add_theme_constant_override("separation", 6)   # v4 改4':行间距放宽,三级层级可扫读
	var quest_title := _label(q_body, "", 13, Color("c9403a"))   # v4 改4':章目标砖红加粗级
	var quest_lbl := _label(q_body, "（本周没有任务）", 12, C_INK)   # 条件正文墨色级
	quest_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var quest_reward := _label(q_body, "", 13, C_GOLD)   # 奖励金色级（扫视 3 秒定位）
	var quest_hb := HBoxContainer.new()
	quest_hb.alignment = BoxContainer.ALIGNMENT_END
	q_body.add_child(quest_hb)
	var accept_btn := _button(quest_hb, "接取", 12, C_RED, Color("fffdf8"))
	var reject_btn := _button(quest_hb, "跳过", 12, C_PAPER, C_INK)
	accept_btn.pressed.connect(func():
		if Game.state.get("questOffer") != null:
			Game.accept_quest(Game.state.questOffer))
	reject_btn.pressed.connect(func(): Game.reject_quest())
	# 行为池卡（R5 chips：neg 红样式；消耗品点选模式时可点负向）
	var p_body := _section_card(vb, "🎴 行为池")
	var pool_lbl := _label(p_body, "", 11, C_GRAY)
	pool_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# V14 批1：联动窗口/冲动风险可见化行（报告#16/快赢7）——SPIN_LINK_PERIOD=15 转一查全隐藏是「转盘相互不起作用」体感根因
	var link_lbl := _label(p_body, "", 11, C_GRAY)
	right.set_meta("link_lbl", link_lbl)
	var pool_flow := FlowContainer.new()
	pool_flow.add_theme_constant_override("h_separation", 4)
	pool_flow.add_theme_constant_override("v_separation", 3)
	p_body.add_child(pool_flow)
	# 消耗品使用条（按持有数与阶段动态渲染）
	var consume_hb := HBoxContainer.new()
	consume_hb.add_theme_constant_override("separation", 5)
	p_body.add_child(consume_hb)
	# V14 批2：今日流水可折叠卡——「当天应有个日志可折叠放那里看」反馈；数据=lastSummary.lines
	#（批0 放榜线/逐科聚合也在内）；默认收起防挤，头行动作钮带条数引导
	var log_head := _seg_head(vb, "【今日流水】", "—")
	var log_body := VBoxContainer.new()
	log_body.add_theme_constant_override("separation", 2)
	log_body.visible = false
	vb.add_child(log_body)
	right.set_meta("log_head", log_head)
	right.set_meta("log_body", log_body)
	log_head.pressed.connect(func():
		var lb: VBoxContainer = right.get_meta("log_body")
		lb.visible = not lb.visible
		_daylog_refresh(right))
	# V15 P1a(评审 1.2-a「月考成绩存活 <3 秒」):上次成绩折叠卡——考试出分的常驻回看入口;
	# 数据=UI 进程内缓存(_exam_last,考试日天结后抓取 lastSummary 的 exam 线;纯读零引擎)
	var exlast_head := _seg_head(vb, "【📈 上次成绩】", "—")
	var exlast_body := VBoxContainer.new()
	exlast_body.add_theme_constant_override("separation", 2)
	exlast_body.visible = false
	vb.add_child(exlast_body)
	right.set_meta("exlast_head", exlast_head)
	right.set_meta("exlast_body", exlast_body)
	exlast_head.pressed.connect(func():
		var eb: VBoxContainer = right.get_meta("exlast_body")
		eb.visible = not eb.visible
		_exam_last_refresh(right))
	# 修（UI 审计 2026-12-29）：督导仪毒舌气泡——此前建成 0×0 且 visible=false 的根级面板，_show_sys_bubble 只改文字从不显示，
	# 全部 13 处 sys_line 台词（接单/结算/买道具/留级/高分/换课…）在游戏里从未露出过。改挂进周事件卡正文：
	# 常驻显示最近一句（墨底浅字），既补回人格化反馈，也用掉该卡下方的大片空白；mouse_filter 全 IGNORE 不挡点击
	var bubble := PanelContainer.new()
	bubble.name = "SysBubble"
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bub_sb := StyleBoxFlat.new()
	bub_sb.bg_color = C_INK_BG
	bub_sb.set_corner_radius_all(8)
	bub_sb.set_border_width_all(2)
	bub_sb.border_color = Color("e8c96a")
	bub_sb.content_margin_left = 10
	bub_sb.content_margin_right = 10
	bub_sb.content_margin_top = 5
	bub_sb.content_margin_bottom = 6
	bubble.add_theme_stylebox_override("panel", bub_sb)
	bubble.visible = false
	var bubble_lbl := _label(bubble, "", 12, C_FG_LIGHT)
	bubble_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble_lbl.custom_minimum_size = Vector2(0, 0)
	bubble.set_meta("lbl", bubble_lbl)
	ev_body.add_child(bubble)
	right.set_meta("event_lbl", event_lbl)
	right.set_meta("quest_lbl", quest_lbl)
	right.set_meta("quest_title", quest_title)
	right.set_meta("quest_reward", quest_reward)
	right.set_meta("quest_hb", quest_hb)
	right.set_meta("bubble", bubble)
	right.set_meta("pool_lbl", pool_lbl)
	right.set_meta("pool_flow", pool_flow)
	right.set_meta("consume_hb", consume_hb)
	right.set_meta("vb", vb)
	right.set_meta("chiprow", chiprow)
	right.set_meta("itemrow", itemrow)
	right.set_meta("draw_card", null)   # _itemrow_refresh 重建时回填
	quest_lbl.custom_minimum_size = Vector2(0, 24)
	# V13 修复批 B 项（制作人拍板，零引擎）：考试态（phase=exam）右侧督导台整体切换为「考试统计面板」独占——
	# 体力/逻辑真条形 + 九科知识快照格 + 已解/确定性/检查提示 + 考试增益按钮行；数据全读 state.exam。
	# 物品 chips/习惯池/抽取卡入口（日常 vb 整块）在考试态隐藏——V4「Boss 局答题池+三能量条被 chips 挤出」根治。
	# 非考试态 exam_panel.visible=false，右侧照旧。
	var ex_panel := VBoxContainer.new()
	ex_panel.name = "ExamPanel"
	ex_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ex_panel.add_theme_constant_override("separation", 6)
	ex_panel.visible = false
	sc.add_child(ex_panel)
	right.set_meta("exam_panel", ex_panel)
	var ex_title := _label(ex_panel, "───  考试统计  ───", 15, C_INK)
	ex_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.set_meta("exam_title", ex_title)   # 登记项修复(fixexamui §八②):刷新时按主题 ink 重挂字色
	# 真条形×2（体力/逻辑）：轨道 Panel + 填充 ColorRect（比 ProgressBar 省主题接线），数值 Label 右置
	var ex_bars := VBoxContainer.new()
	ex_bars.add_theme_constant_override("separation", 3)
	ex_panel.add_child(ex_bars)
	var ex_bar_defs := [["💪 体力", "stamina"], ["🧩 逻辑", "logic"]]
	var ex_bar_meta := []
	for bd in ex_bar_defs:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		ex_bars.add_child(row)
		var nm := _label(row, str(bd[0]), 12, C_INK)
		nm.custom_minimum_size = Vector2(58, 0)
		var track := Panel.new()
		track.custom_minimum_size = Vector2(0, 14)
		track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var t_sb := StyleBoxFlat.new()
		t_sb.bg_color = Color("c5d8ec")
		t_sb.set_corner_radius_all(4)
		track.add_theme_stylebox_override("panel", t_sb)
		row.add_child(track)
		var fill := ColorRect.new()
		fill.color = Color("3f7fc0")
		# 百分比填充：anchor_right=进度（相对 track 宽）——刷新时只改 anchor_right，无需算像素
		fill.anchor_left = 0.0
		fill.anchor_top = 0.0
		fill.anchor_bottom = 1.0
		fill.anchor_right = 0.0
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track.add_child(fill)
		var val := _label(row, "0", 13, C_INK)
		val.custom_minimum_size = Vector2(30, 0)
		ex_bar_meta.append({"track": track, "fill": fill, "val": val, "nm": nm})
	right.set_meta("exam_bars", ex_bar_meta)
	# V14 批3：九科格图例——报告#14 实证「3×3 网格无标签」的配套说明（金框=主科/数字口径）
	var ex_legend := _label(ex_panel, "金框=主科（语数英） · 数字=知识快照 0-100", 10, C_GRAY)
	right.set_meta("exam_legend", ex_legend)
	# 九科知识快照格（3×3 Grid：icon+数值，主科语数英金框突出）——数据=bars.k 快照
	var ex_grid := GridContainer.new()
	ex_grid.columns = 3
	ex_grid.add_theme_constant_override("h_separation", 4)
	ex_grid.add_theme_constant_override("v_separation", 4)
	ex_panel.add_child(ex_grid)
	right.set_meta("exam_grid", ex_grid)
	# 进度/确定性/检查提示行
	var ex_prog := _label(ex_panel, "", 12, C_INK)
	ex_prog.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var ex_check := _label(ex_panel, "", 11, C_GRAY)
	ex_check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.set_meta("exam_prog", ex_prog)
	right.set_meta("exam_check", ex_check)
	# 考试增益按钮行（冲刺卡/准备冲刺——原 _consume_refresh 考试态按钮在此处可达，不再被日常面板藏掉）
	var ex_gain_hb := HBoxContainer.new()
	ex_gain_hb.add_theme_constant_override("separation", 5)
	ex_panel.add_child(ex_gain_hb)
	right.set_meta("exam_gain_hb", ex_gain_hb)


## V14 段头（seg-h：左侧楷体段题 + 右侧金字说明/入口按钮）
func _seg_head(parent: Control, title: String, action_text: String) -> Button:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	parent.add_child(hb)
	_label(hb, title, 13, Color("4a3a12"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(spacer)
	var b := Button.new()
	b.text = action_text
	b.flat = true
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", C_GOLD)
	b.add_theme_color_override("font_hover_color", Color("8a5a12"))
	b.add_theme_color_override("font_pressed_color", Color("8a5a12"))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hb.add_child(b)
	return b


## V14 duo 双卡（周事件/督导工单并排：ratio=横向占比百分数）
func _duo_box(parent: Control, title: String, ratio: int) -> VBoxContainer:
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6e8")
	sb.set_corner_radius_all(9)
	sb.set_border_width_all(2)
	sb.border_color = Color("5a5248")
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 6
	box.add_theme_stylebox_override("panel", sb)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = float(ratio) / 100.0
	parent.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	box.add_child(v)
	_label(v, title, 12, Color("8a5a12"))
	return v


# ---- V14 盘外驱动刷新（方法/习惯槽 chips + 常驻物品档 itemrow）----
## V14 chip 样式底色表：方法佩戴蓝 / 方法未佩金 / 习惯绿 / 习惯进行中米 / 负面红
func _chip_btn(text: String, bg: Color, border: Color, fg: Color, tip: String = "") -> Button:
	var chip := Button.new()
	chip.text = text
	chip.add_theme_font_size_override("font_size", 11)
	chip.add_theme_color_override("font_color", fg)
	chip.add_theme_color_override("font_hover_color", fg)
	chip.add_theme_color_override("font_pressed_color", fg)
	chip.add_theme_color_override("font_disabled_color", fg)
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(7)
	sb.set_border_width_all(2)
	sb.bg_color = bg
	sb.border_color = border
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	chip.add_theme_stylebox_override("normal", sb)
	chip.add_theme_stylebox_override("hover", sb)
	chip.add_theme_stylebox_override("pressed", sb)
	chip.add_theme_stylebox_override("disabled", sb)
	chip.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	chip.disabled = true
	chip.focus_mode = Control.FOCUS_NONE
	chip.tooltip_text = tip
	return chip


func _dots(cur: int, full: int) -> String:
	var s := ""
	for i in range(full):
		s += "●" if i < cur else "○"
	return s


## 方法/习惯槽 chips（V14 chiprow：佩戴方法蓝、未佩金、点亮习惯绿、积累中米、负面红）
func _driver_chips_refresh(right: Control) -> void:
	var chiprow: FlowContainer = right.get_meta("chiprow")
	for c in chiprow.get_children():
		c.queue_free()
	var n := 0
	# 方法：owned（佩戴加 ★）
	var owned: Array = Game.meta.get("methods", [])
	var equipped: Array = Game.meta.get("equippedMethods", []) if Game.meta.get("equippedMethods") is Array else []
	for m in owned:
		var mid := str(m.get("id"))
		var md: Dictionary = Game.F.METHODS.get(mid, {})
		if md.is_empty():
			continue
		var worn: bool = equipped.has(mid)
		var lv := int(float(m.get("lv", 1)))
		var max_lv := int(float(md.get("maxLv", 3)))
		var chip := _chip_btn("%s %s Lv%d %s%s" % [str(md.get("icon", "")), str(md.get("name", mid)), lv, _dots(lv, max_lv), " ★" if worn else ""],
			Color("e3e9f5") if worn else Color("f5edd9"), Color("5a8ab4") if worn else C_GOLD,
			Color("2c4a68") if worn else Color("6b4e0e"), str(md.get("desc", "")))
		chip.disabled = false   # 点击开方法面板
		chip.pressed.connect(func():
			$MethodsLayer.visible = true
			_methods_refresh($MethodsLayer))
		chiprow.add_child(chip)
		n += 1
	# 习惯：已点亮（绿，满点）+ 积累中（米，habitTrack x/4）
	# V13 批 4:已点亮习惯挂豪华版徽章图(Button.icon,档位=引擎 habit_lv_of);缺图回退 emoji 旧链
	# V15 P1b(评审 1.5-f:中局 20+ 徽章溢出首屏):习惯类(点亮+积累+负面)合计 >6 枚时默认折叠为
	# 「💡 习惯 ×N ▸」展开钮,展开后可收起;≤6 或 batch4 §E 夹具量(5)不受影响(断言直遍 chiprow)
	var habits: Array = Game.state.get("habits", []) if Game.state.get("habits") is Array else []
	var negs: Array = Game.state.get("negativeHabits", []) if Game.state.get("negativeHabits") is Array else []
	var acc_n := 0
	for bid in Game.F.HABIT_SOURCE_ORDER:
		if not habits.has(str(bid)) and int(Game.F.habit_track_of(Game.state, str(bid))) > 0:
			acc_n += 1
	var hab_total: int = habits.size() + acc_n + negs.size()
	var hab_fold: bool = hab_total > 6 and not _chips_hab_open
	if hab_fold:
		var fold_btn := _chip_btn("💡 习惯/负面 ×%d ▸ 展开" % hab_total,
			Color("f6efdd"), Color("a3843a"), Color("6b4e0e"),
			"习惯与负面固化徽章已折叠——点开逐枚查看(点方法/习惯 chips 本身开方法面板)")
		fold_btn.disabled = false
		fold_btn.pressed.connect(func():
			_chips_hab_open = true
			_driver_chips_refresh(right))
		chiprow.add_child(fold_btn)
		n += 1
		chiprow.set_meta("chip_n", n)
		if n == 0:
			_label(chiprow, "（暂无方法/习惯）", 11, C_GRAY)
		return
	for hid in habits:
		var hd: Dictionary = Game.F.HABITS.get(str(hid), {})
		var lv: int = Game.F.habit_lv_of(Game.state, str(hid))
		var badge_tex: Texture2D = HabitBadgeMapScript.badge_texture(str(hid), lv)
		var tip2 := str(hd.get("desc", ""))
		var chip2: Button
		if badge_tex != null:
			var tds: Array = hd.get("tierDescs") if hd.get("tierDescs") is Array else []
			var tier_txt := str(tds[clampi(lv, 1, tds.size()) - 1]) if not tds.is_empty() else ""
			tip2 += "\n徽章 · %s(Lv%d)%s" % [HabitBadgeMapScript.lv_name(lv), lv, ("：" + tier_txt) if tier_txt != "" else ""]
			chip2 = _chip_btn("%s %s" % [str(hd.get("name", hid)), _dots(4, 4)],
				Color("e8f0e4"), C_GREEN, Color("1e5b3f"), tip2)
			chip2.icon = badge_tex
			chip2.add_theme_constant_override("icon_max_width", 16)
			chip2.expand_icon = false
		else:
			chip2 = _chip_btn("%s %s %s" % [str(hd.get("icon", "💡")), str(hd.get("name", hid)), _dots(4, 4)],
				Color("e8f0e4"), C_GREEN, Color("1e5b3f"), tip2)
		chiprow.add_child(chip2)
		n += 1
	for bid in Game.F.HABIT_SOURCE_ORDER:
		if habits.has(bid):
			continue
		var track := int(Game.F.habit_track_of(Game.state, str(bid)))
		if track <= 0:
			continue
		var hd2: Dictionary = Game.F.HABITS.get(str(bid), {})
		var chip3 := _chip_btn("%s %s %s" % [str(hd2.get("icon", "💡")), str(hd2.get("name", bid)), _dots(track, 4)],
			Color("f6efdd"), Color("a3843a"), Color("6b4e0e"), str(hd2.get("desc", "")))
		chiprow.add_child(chip3)
		n += 1
	# 负面固化（红）
	#（negs 已在折叠判定区声明——V15 P1b）
	for nid in negs:
		var nd: Dictionary = Game.F.NEG_HABITS.get(str(nid), {})
		var chip4 := _chip_btn("%s %s" % [str(nd.get("icon", "💢")), str(nd.get("name", nid))],
			Color("f6e0dc"), Color("c9403a"), Color("8c2a24"), str(nd.get("desc", "")))
		chiprow.add_child(chip4)
		n += 1
	# V15 P1b:展开态且超阈值 → 尾部「收起」钮(习惯区可再折叠)
	if hab_total > 6 and _chips_hab_open:
		var fold_close := _chip_btn("▴ 收起习惯区", Color("f6efdd"), Color("a3843a"), Color("6b4e0e"), "收起习惯/负面徽章带,腾出右栏首屏")
		fold_close.disabled = false
		fold_close.pressed.connect(func():
			_chips_hab_open = false
			_driver_chips_refresh(right))
		chiprow.add_child(fold_close)
		n += 1
	chiprow.set_meta("chip_n", n)
	if n == 0:
		_label(chiprow, "（暂无方法/习惯）", 11, C_GRAY)


## 常驻物品档 itemrow（V14：活动抽取大卡 = 抽取入口 + 装备/物品卡点击开背包）
func _itemrow_refresh(right: Control) -> void:
	var row: HBoxContainer = right.get_meta("itemrow")
	for c in row.get_children():
		c.queue_free()
	# 活动抽取大卡（V14 drawcard 金底——底栏抽取按钮的物品档化身）
	var draw_card := Button.new()
	draw_card.name = "DrawCard"
	var s: Dictionary = Game.state
	var free_left := int(float(s.get("weeklyDraws", 0)))
	var draw_armed: bool = Game.ui_flags.get("draw_replace") and not s.get("settled")   # P1-1：池满替换待点选——抽取卡禁用防叠加
	if s.get("settled"):
		draw_card.text = "🎟 活动\n抽取（已结算）"
	elif draw_armed:
		draw_card.text = "🎟 活动\n抽取（选池中卡替换）"
	elif free_left > 0:
		draw_card.text = "🎟 活动抽取\n（免费票 %d）" % free_left
	elif float(s.get("sp", 0)) >= Game.F.DRAW_PRICE:
		draw_card.text = "🎲 再抽\n（%d 积分）" % int(Game.F.DRAW_PRICE)
	else:
		draw_card.text = "🎲 再抽\n（需 %d 积分）" % int(Game.F.DRAW_PRICE)
	draw_card.add_theme_font_size_override("font_size", 13)   # v4 改6：首要行动点放大强调
	draw_card.add_theme_color_override("font_color", Color("2a2109"))
	draw_card.add_theme_color_override("font_hover_color", Color("2a2109"))
	draw_card.add_theme_color_override("font_pressed_color", Color("2a2109"))
	draw_card.add_theme_color_override("font_disabled_color", Color(0.16, 0.13, 0.035, 0.5))
	var d_sb := StyleBoxFlat.new()
	d_sb.bg_color = Color("e0b84a")
	d_sb.set_corner_radius_all(10)
	d_sb.set_border_width_all(2)
	d_sb.border_color = Color("8a6a1c")
	d_sb.content_margin_left = 10
	d_sb.content_margin_right = 10
	d_sb.content_margin_top = 6
	d_sb.content_margin_bottom = 6
	d_sb.shadow_color = Color(0.83, 0.72, 0.29, 0.45)
	d_sb.shadow_size = 5
	draw_card.add_theme_stylebox_override("normal", d_sb)
	var d_h: StyleBoxFlat = d_sb.duplicate()
	d_h.bg_color = Color("eac65e")
	draw_card.add_theme_stylebox_override("hover", d_h)
	var d_p: StyleBoxFlat = d_sb.duplicate()
	d_p.bg_color = Color("cfa83e")
	draw_card.add_theme_stylebox_override("pressed", d_p)
	var d_d: StyleBoxFlat = d_sb.duplicate()
	d_d.bg_color = Color(d_sb.bg_color.r, d_sb.bg_color.g, d_sb.bg_color.b, 0.45)
	draw_card.add_theme_stylebox_override("disabled", d_d)
	draw_card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	draw_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	draw_card.disabled = true if (s.get("settled") or draw_armed) else false
	draw_card.tooltip_text = "定向抽取：抽 1 张行为入池（每周 %d 次免费，之后 %d 积分/次）；池满 12 张时点池中一张替换完成抽取\n抽取的卡下周随机落进盘面（落哪格不受直接控制）——想调整落位形态可用重摇" % [int(Game.F.DRAW_FREE_PER_WEEK), int(Game.F.DRAW_PRICE)]   # V15 P1c(评审 1.2-b):两层随机明示——「抽了会怎样」至少有说明;P1-1 原语义保留
	draw_card.custom_minimum_size = Vector2(104, 60)   # v4 改6：核心行动点扩尺寸
	draw_card.pressed.connect(_on_draw_pressed)
	row.add_child(draw_card)
	right.set_meta("draw_card", draw_card)
	# V11 R11-5 渐进解锁：抽取卡按学段显隐（老玩家 runs>=1 || uiPro 全量）
	var unlocked_all: bool = float(Game.meta.get("runs", 0.0)) >= 1.0 or (Game.meta.get("uiPro") == true)
	var sid_now: String = str(s.get("stageId", "junior_y1"))
	draw_card.visible = unlocked_all or sid_now in ["junior_y2", "junior_y3", "senior_y1", "senior_y2", "senior_y3"] # V12：初二物理入场起（junior_y23 拆章）
	# V14 批1：placed/stash 视觉分态——「没放格子的东西外面看也在常驻档」误导根因=混排同色仅后缀区分。
	# 现已摆放=绿「✔」常驻生效；待放置=灰「⬜」未生效（bag_effects 只读 placed），tooltip 写明
	var F = Game.F
	var placed: Array = s.get("bag", {}).get("placed", []) if s.get("bag") is Dictionary else []
	var stash: Array = s.get("bagStash", []) if s.get("bagStash") is Array else []
	var total := placed.size() + stash.size()
	var ids: Array = []
	for p in placed:
		ids.append(str(p.get("id")))
	for z in stash:
		ids.append(str(z))
	var shown := 0
	var extra := 0
	var open_bag := func():
		Game.ui_flags.bag_open = true
		$BagLayer.visible = true
		_bag_refresh($BagLayer)
	for i in range(ids.size()):
		if shown >= 6:
			extra = total - shown
			break
		var uid := str(ids[i])
		var d: Dictionary = F.BAG_EQUIPS.get(uid, {})
		var it: Button
		if i < placed.size():
			it = _chip_btn("✔ %s %s" % [str(d.get("icon", "📦")), str(d.get("name", uid))],
				Color("e8f0e4"), C_GREEN, Color("1e5b3f"), "已摆放 · 常驻生效：%s" % _equip_desc(d))
		else:
			it = _chip_btn("⬜ %s %s" % [str(d.get("icon", "📦")), str(d.get("name", uid))],
				Color("efe9d8"), Color("c9c0aa"), C_GRAY, "待放置 · 尚未摆放不生效——点开背包放进格子后生效：%s" % _equip_desc(d))
		it.disabled = false
		it.pressed.connect(open_bag)
		row.add_child(it)
		_flash_if_new(it, uid)   # V15 反馈⑤：新购物首现高亮一拍
		shown += 1
	if extra > 0:
		var more := _chip_btn("…+%d" % extra, Color("efe9d8"), Color("c9c0aa"), C_GRAY, "更多装备在背包")
		more.disabled = false
		more.pressed.connect(func():
			Game.ui_flags.bag_open = true
			$BagLayer.visible = true
			_bag_refresh($BagLayer))
		row.add_child(more)
	if total == 0:
		_label(row, "（背包空——商城购买装备后在此常驻）", 11, C_GRAY)
	# V15 P1c①：供给缺口行刷新（抽取卡下方的落位预期提示；考试周/无课表隐藏）
	var supply_lbl: Label = right.get_meta("supply_gap")
	var sup_txt := _supply_gap_text(s)
	supply_lbl.text = sup_txt
	supply_lbl.visible = sup_txt != ""
	supply_lbl.tooltip_text = "供给口径：本科周课时数（课表）vs 行为池内供给该科的行为数（习惯吸收空格产经验；全科均摊习惯供给所有在修科）。缺口大=该科产出更依赖课时格直接产出——抽取/点亮供给该科的行为（如数学→举手/作业）可补"


## V15 P1c①（评审 1.2-b）：当前供给缺口文案——纯读聚合，零引擎改动。
## 口径（计划§3.3 指定 schedule_of 读入口）：周课表各科课时数（schedule_of）vs 池内供给该科的
## 行为数（habitPool × HABIT_ABSORB_GAIN；仅 exp>0 的吸收行为算供给，玩耍类条目不算；
## subj 空=全科均摊→供给全部在修科）。展示缺口最大科「数学 3 格，池内仅 1 行为供给」；
## 无缺口给确认文案；考试周/空课表返回 ""（隐藏）。
func _supply_gap_text(s: Dictionary) -> String:
	if str(s.get("phase")) == "exam":
		return ""
	var sch: Dictionary = Game.F.schedule_of(s)
	if sch.is_empty():
		return ""
	var slots := {}
	for k in sch:
		if int(float(sch[k])) > 0:
			slots[str(k)] = int(float(sch[k]))
	var pool: Array = s.get("habitPool") if s.get("habitPool") is Array else []
	var sup := {}
	for k in slots:
		var n := 0
		for hid in pool:
			var gain: Dictionary = Game.F.HABIT_ABSORB_GAIN.get(str(hid), {})
			if gain.is_empty() or float(gain.get("exp", 0.0)) <= 0.0:
				continue   # 玩耍类池条目（roughhouse/daydream，表中无行）不供给科目经验
			var sub: Array = gain.get("subj") if gain.get("subj") is Array else []
			if sub.is_empty() or sub.has(k):
				n += 1
		sup[k] = n
	var best_k := ""
	var best_gap := 0
	for k in slots:
		var gap := int(slots[k]) - int(sup[k])
		if gap > best_gap or (gap == best_gap and best_k != "" and int(slots[k]) > int(slots[best_k])):
			best_gap = gap
			best_k = k
	if best_k == "":
		return "📦 供给充足：各科课时均有池内行为覆盖"
	return "📦 供给缺口：%s %d 格，池内仅 %d 行为供给——可优先抽供给该科的行为" % [
		str(Game.F.COURSES.get(best_k, {}).get("name", best_k)), int(slots[best_k]), int(sup[best_k])]


## V15 P1c②（评审 1.2-c）：本日加成来源 top3——纯读聚合，零引擎改动（计划§3.3 口径：
## 「配方/装备/习惯乘区来源排序，数据 eval_recipes/bag_effects 已有」）。
## 三类乘区来源各取代表项按纯读近似强度排序（配方 pct 键绝对值和 / 装备生效 fx 键权重和 /
## 习惯吸收基值和）；引擎未存逐日逐乘区精确分摊（登记项 bb3896b 口径），文案一律标「≈」。
## 仅日常天结态返回非空；考试天返回 []。
func _bonus_top3_detail(s: Dictionary) -> Array:
	if str(s.get("phase")) != "daily" or not bool(s.get("settled", false)):
		return []
	var F = Game.F
	var items: Array = []
	# 1) 配方：本周 recipeFx（eval_recipes 周级评估写入，compute_daily 当日消费）
	var rfx: Dictionary = s.get("recipeFx") if s.get("recipeFx") is Dictionary else {}
	if not rfx.is_empty():
		var pw := 0.0
		var best_v := 0.0
		var best_txt := ""
		var pct_map := {"expAllPct": "全课经验", "thinkPct": "深思", "hwAdjPct": "作业邻接", "selfMultAdd": "自习"}
		for k in pct_map:
			var v := float(rfx.get(k, 0.0))
			if v != 0.0:
				pw += absf(v)
				if absf(v) > best_v:
					best_v = absf(v)
					best_txt = "%s%s%.0f%%" % [str(pct_map[k]), "+" if v > 0.0 else "-", absf(v) * 100.0]
		var eb: Dictionary = rfx.get("expBy") if rfx.get("expBy") is Dictionary else {}
		for k in eb:
			var v2 := absf(float(eb[k]))
			pw += v2
			if v2 > best_v:
				best_v = v2
				best_txt = "%s经验%s%.0f%%" % [str(F.COURSES.get(str(k), {}).get("name", k)), "+" if float(eb[k]) > 0.0 else "-", v2 * 100.0]
		if pw <= 0.0:
			pw = 0.1   # 周状态类 fx（think/brain 等 flat 值）——保底可见
			best_txt = "周 fx 生效中"
		items.append({"power": pw, "icon": "🔥", "name": "配方", "why": "本周配方达成：%s（≈）" % best_txt})
	# 2) 装备：bag_effects 只读 placed（摆放即常驻生效）；取生效权重最大者
	var bag: Dictionary = s.get("bag") if s.get("bag") is Dictionary else {}
	var best_pw := 0.0
	var best_e := {}
	for p in bag.get("placed", []) if bag.get("placed") is Array else []:
		var d: Dictionary = F.BAG_EQUIPS.get(str(p.get("id")), {})
		if d.is_empty():
			continue
		var fx: Dictionary = d.get("fx") if d.get("fx") is Dictionary else {}
		var pw2 := 0.0
		if str(p.get("id")) == "aiTablet" and not (fx.get("replace") is Dictionary):
			pw2 += 0.35   # B27 引擎侧默认替换率的同源近似
		for k in fx:
			var val = fx[k]
			if val is Dictionary:
				for sk in val:
					pw2 += absf(float(val[sk]) - 1.0) if k == "courseWeight" else absf(float(val[sk]))
			else:
				pw2 += absf(float(val))
		if pw2 > best_pw:
			best_pw = pw2
			best_e = d
	if not best_e.is_empty():
		items.append({"power": best_pw, "icon": "📦", "name": "装备", "why": "「%s」已摆放常驻生效：%s" % [str(best_e.get("name", "")), _equip_desc(best_e)]})
	# 3) 习惯：habitPool × HABIT_ABSORB_GAIN 吸收供给（exp>0 的供给行为聚合一档）
	var pool: Array = s.get("habitPool") if s.get("habitPool") is Array else []
	var sup_pw := 0.0
	var sup_n := 0
	var sup_best := ""
	var sup_best_v := 0.0
	for hid in pool:
		var g: Dictionary = F.HABIT_ABSORB_GAIN.get(str(hid), {})
		var e := float(g.get("exp", 0.0))
		if e > 0.0:
			sup_n += 1
			sup_pw += e
			if e > sup_best_v:
				sup_best_v = e
				sup_best = str(F.BEHAVIORS.get(str(hid), {}).get("name", hid))
	if sup_n > 0:
		items.append({"power": sup_pw, "icon": "🌱", "name": "习惯", "why": "池内 %d 个吸收行为供给经验（最强 %s 基值×%.1f，≈）" % [sup_n, sup_best, sup_best_v]})
	items.sort_custom(func(a, b): return float(a.power) > float(b.power))
	return items.slice(0, 3)


## 演算带尾部归因行的紧凑串（_settled_hint 用；detail 为空返回 ""）
func _bonus_top3_text(s: Dictionary) -> String:
	var items := _bonus_top3_detail(s)
	if items.is_empty():
		return ""
	var parts: Array = []
	for it in items:
		parts.append("%s%s" % [str(it.icon), str(it.name)])
	return "✨ 加成来源≈：" + " · ".join(parts)


## 池子条目定义（对齐 web poolDefOf/isNegDef：daily=BEHAVIORS，exam=ANSWER_POOL）
func _pool_def(id: String) -> Dictionary:
	var F = Game.F
	if str(Game.state.get("phase")) == "exam":
		for a in F.ANSWER_POOL:
			if str(a.get("id")) == id:
				return a
		return {}
	return F.BEHAVIORS.get(id, {})


func _pool_neg(id: String) -> bool:
	var d: Dictionary = _pool_def(id)
	if str(Game.state.get("phase")) == "exam":
		return str(d.get("kind", "")) == "negative"
	return not d.get("positive", false)


# R5：行为池 chips 渲染（点选模式下负向可点 → 用卡）
func _pool_refresh(right: Control) -> void:
	var s: Dictionary = Game.state
	if s.is_empty() or s.get("stats") == null:
		return
	var is_exam := str(s.get("phase")) == "exam"
	var pool: Array = s.get("exam", {}).get("pool", []) if is_exam else s.get("habitPool", [])
	if not pool is Array:
		pool = []
	var flow: FlowContainer = right.get_meta("pool_flow")
	for c in flow.get_children():
		c.queue_free()
	var lbl: Label = right.get_meta("pool_lbl")
	var picking: String = ""
	# P1-1：结算后强制退出替换点选模式（清 stale pendingPick）
	if Game.ui_flags.get("draw_replace") and s.get("settled"):
		Game.ui_flags.draw_replace = false
		s.pendingPick = null
	if bool(Game.ui_flags.get("aim_pick", false)) and (s.get("settled") or str(s.get("phase")) != "daily"):
		Game.ui_flags.aim_pick = false
		_aim_uid = "" # V15 D4-B：结算/换相位强制退出选格模式（清 stale）
	if Game.ui_flags.get("mindcard_pick"):
		picking = "mindcard"
	elif Game.ui_flags.get("sticker_pick"):
		picking = "sticker"
	elif Game.ui_flags.get("draw_replace"):
		picking = "draw_replace"
	if is_exam:
		# V12 批 2 §15.11.3：三能量条显性化（考试局快照 bars——体力/逻辑=局内条终值，知识=各科快照−答题消耗）
		var bars: Dictionary = s.get("exam", {}).get("bars", {}) if s.get("exam", {}) is Dictionary else {}
		if not bars.is_empty():
			var k_parts: Array = []
			for ks in (bars.get("k", {}) if bars.get("k", {}) is Dictionary else {}).keys():
				var k_now := float(bars.k[ks]) + float(bars.get("kUse", {}).get(ks, 0.0))
				k_parts.append("%s%s" % [str(Game.F.SUBJECTS[ks].icon), str(int(k_now))])
			lbl.text = "📊 体力 %s · 逻辑 %s · 知识 %s" % [str(int(float(bars.get("s", 0.0)))), str(int(maxf(0.0, float(bars.get("l", 0.0)) + float(bars.get("lUse", 0.0))))), "、".join(k_parts)]
	# V14 批1：命名统一——区块标题「🎴 行为池」vs 计数行「习惯池」两称谓并存（试玩反馈「到底叫什么」）；
	# tooltip 写明池子语义（习惯点亮带来源行为 / 抽取规则）
	lbl.tooltip_text = "行为池：可落进盘面空位的行为卡——习惯点亮会带来其源行为；每周 %d 次免费定向抽取，池满 %d 张时点池中一张替换" % [int(Game.F.DRAW_FREE_PER_WEEK), int(Game.F.OUTER_SLOTS)]
	# V14 批1：联动窗口/冲动可见化（非考试态）——「再 N 转开查」倒计时给转盘节奏感 + 冲动风险档
	if right.has_meta("link_lbl"):
		var link_lbl: Label = right.get_meta("link_lbl")
		if is_exam:
			link_lbl.visible = false
		else:
			var spins := int(float(Game.F._or0(Game.state.counters.get("spinCount"))))
			var to_win: int = int(Game.F.SPIN_LINK_PERIOD) - (spins % int(Game.F.SPIN_LINK_PERIOD))
			var wk_cnt := int(float(Game.F._or0(Game.state.get("linkPickWeekCount"))))
			var imp_txt := "中（约 35%/日）"
			if float(Game.F._or0(Game.state.get("impulseStreak"))) >= 2.0:
				imp_txt = "低（连出 2 天后冷却 ×0.3）"
			link_lbl.visible = true
			link_lbl.text = "🔗 联动窗口：再 %d 转开查（本周 %d/2）· ⚡ 冲动：%s" % [to_win, wk_cnt, imp_txt]
			link_lbl.tooltip_text = "盘面内容物每 %d 转查一次联动——「课时旁正向行为 ≥2」的组合会弹 3 选 1 收获（每周至多 2 次）\n冲动=每日可能入手的盲盒事件卡；未应对：心情 -1、压力 +2" % int(Game.F.SPIN_LINK_PERIOD)
	if pool.is_empty():
		lbl.text = lbl.text if is_exam and lbl.text.begins_with("📊") else "%s：空" % ("答题池" if is_exam else "行为池")
		return
	lbl.text = lbl.text if is_exam and lbl.text.begins_with("📊") else "%s（%d/%d）%s" % ["答题池" if is_exam else "行为池", pool.size(),
		Game.F.OUTER_SLOTS, "——点击要替换掉的卡片，完成本次抽取" if picking == "draw_replace" else ("——点击要移除的负向行为 ✕" if picking != "" else "")]
	# B29b 单屏纪律：普通态封顶 8 枚 + 「+N」尾标（全量构成见 count 标签，无需逐枚铺开）；
	# 点选态（订正贴/吞噬卡）只列负向——保可点性同时天然收敛高度；
	# 池满替换态（P1-1）全量可点（≤12 张，任选一张替换完成抽取——对齐 web V9 chips 换掉标记）
	var shown: Array = []
	var tail := 0
	if picking == "draw_replace":
		shown = pool
	elif picking != "":
		for inst in pool:
			if _pool_neg(str(inst.get("id"))):
				shown.append(inst)
	else:
		shown = pool.slice(0, 8)
		tail = pool.size() - shown.size()
	for inst in shown:
		var id := str(inst.get("id"))
		var neg := _pool_neg(id)
		var d: Dictionary = _pool_def(id)
		var chip := Button.new()
		chip.text = "%s %s" % [str(d.get("icon", "")), str(d.get("name", id))]
		chip.add_theme_font_size_override("font_size", 11)
		chip.add_theme_color_override("font_disabled_color", Color("8c2a24") if neg else Color("1e5b3f"))   # disabled 态字色保持可读（默认灰=空色块）
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(6)
		sb.set_border_width_all(1)
		if neg:
			sb.bg_color = Color("f6e0dc")
			sb.border_color = C_RED
			chip.add_theme_color_override("font_color", Color("8c2a24"))
		else:
			sb.bg_color = Color("e8f0e4")
			sb.border_color = C_GREEN
			chip.add_theme_color_override("font_color", Color("1e5b3f"))
		chip.add_theme_stylebox_override("normal", sb)
		chip.add_theme_stylebox_override("hover", sb)
		chip.add_theme_stylebox_override("pressed", sb)
		chip.add_theme_stylebox_override("disabled", sb)
		chip.tooltip_text = str(d.get("desc", ""))
		if picking == "draw_replace" and not s.get("settled"):
			var uid = inst.get("uid")
			var pid := id
			chip.text = chip.text + " 换掉"
			chip.pressed.connect(func():
				_on_draw_replace_pick(uid, pid))
		elif picking != "" and neg and not s.get("settled"):
			var uid = inst.get("uid")
			var mode := picking
			var pid := id
			chip.pressed.connect(func():
				_on_consume_pick(mode, uid, pid))
		else:
			chip.disabled = true
		flow.add_child(chip)
	if tail > 0:
		var more := Button.new()
		more.text = "…+%d" % tail
		more.add_theme_font_size_override("font_size", 11)
		more.add_theme_color_override("font_color", C_GRAY)
		more.add_theme_color_override("font_disabled_color", C_GRAY)
		var msb := StyleBoxFlat.new()
		msb.set_corner_radius_all(6)
		msb.set_border_width_all(1)
		msb.bg_color = Color("f0ead9")
		msb.border_color = Color("c9c0aa")
		more.add_theme_stylebox_override("disabled", msb)
		more.disabled = true
		more.focus_mode = Control.FOCUS_NONE
		flow.add_child(more)


## 点选负向完成：用吞噬卡/订正贴后清模式（use_sticker 桥返回 bool，use_mindcard 返回 Dictionary）
func _on_consume_pick(mode: String, uid, removed_id: String) -> void:
	var ok := false
	if mode == "mindcard":
		var r: Dictionary = Game.use_mindcard(uid)
		ok = r.get("ok", false)
		if not ok:
			Game.stage_event.emit(str(r.get("error")), "bad")
	else:
		ok = Game.use_sticker(uid)
		if not ok:
			Game.stage_event.emit("使用订正贴失败", "bad")
	Game.ui_flags.mindcard_pick = false
	Game.ui_flags.sticker_pick = false
	if ok:
		var d: Dictionary = _pool_def(removed_id)
		var icon := "🌀" if mode == "mindcard" else "🩹"
		Game.stage_event.emit("%s 已移除「%s」%s" % [icon, str(d.get("icon", "")), str(d.get("name", ""))], "item")


# R5：消耗品使用条（对齐 web 按钮出现条件；结算后全禁用）
func _consume_refresh(right: Control) -> void:
	var s: Dictionary = Game.state
	if s.is_empty() or s.get("stats") == null:
		return
	var F = Game.F
	var hb: HBoxContainer = right.get_meta("consume_hb")
	for c in hb.get_children():
		c.queue_free()
	var cons: Dictionary = s.get("consumables", {})
	var phase := str(s.get("phase"))
	var settled: bool = true if s.get("settled") else false
	var is_exam := phase == "exam"
	var pool: Array = s.get("exam", {}).get("pool", []) if is_exam else s.get("habitPool", [])
	if not pool is Array:
		pool = []
	var neg_cnt := 0
	for inst in pool:
		if _pool_neg(str(inst.get("id"))):
			neg_cnt += 1
	# 锁定券（web lockBtn：有券即常驻可见——V15 反馈⑤「买了的东西要能看到」；daily 相位、未生效、未结算才可用）
	if not is_exam and float(cons.get("lockticket", 0)) > 0:
		var b1 := _button(hb, "🔒 锁定券 ×%d%s" % [int(cons.get("lockticket", 0)),
			"（已生效）" if s.get("lockTicketActive") else ("（今天已结算）" if settled else "")], 12, C_NAVY, Color("f7f2e6"))
		b1.disabled = settled or s.get("lockTicketActive")
		b1.pressed.connect(func(): Game.use_lock_ticket())
		_flash_if_new(b1, "lockticket")
	# 订正贴（有券即常驻可见；无负向/已结算置灰——V15 反馈⑤；P1-1：池满替换点选态让位）
	if float(cons.get("sticker", 0)) > 0 and not Game.ui_flags.get("draw_replace"):
		var b2 := _button(hb, "🩹 订正贴 ×%d%s%s" % [int(cons.get("sticker", 0)),
			" ✕点负向" if Game.ui_flags.get("sticker_pick") else "",
			"（池内无负向）" if neg_cnt <= 0 else ("（今天已结算）" if settled else "")], 12, C_NOTE, C_INK)
		b2.disabled = settled or neg_cnt <= 0
		b2.pressed.connect(func():
			Game.ui_flags.sticker_pick = not Game.ui_flags.sticker_pick
			Game.ui_flags.mindcard_pick = false
			Game.ui_flags.draw_replace = false
			if Game.ui_flags.sticker_pick:
				Game.stage_event.emit("🩹 点击池子里带 ✕ 的负向行为，用订正贴永久移除（再点按钮取消）", "info")
			_refresh())
		_flash_if_new(b2, "sticker")
	# 吞噬卡（有券即常驻可见；无负向/已结算置灰——V15 反馈⑤；P1-1：池满替换点选态让位）
	if float(cons.get("mindcard", 0)) > 0 and not Game.ui_flags.get("draw_replace"):
		var b3 := _button(hb, "🌀 吞噬卡 ×%d%s%s" % [int(cons.get("mindcard", 0)),
			" ✕点负向" if Game.ui_flags.mindcard_pick else "",
			"（池内无负向）" if neg_cnt <= 0 else ("（今天已结算）" if settled else "")], 12, C_NOTE, C_INK)
		b3.disabled = settled or neg_cnt <= 0
		b3.pressed.connect(func():
			Game.ui_flags.mindcard_pick = not Game.ui_flags.mindcard_pick
			Game.ui_flags.sticker_pick = false
			Game.ui_flags.draw_replace = false
			if Game.ui_flags.mindcard_pick:
				Game.stage_event.emit("🌀 点击池子里带 ✕ 的负向行为，用心魔吞噬卡永久移除（再点按钮取消）", "info")
			_refresh())
		_flash_if_new(b3, "mindcard")
	# 冲刺卡（有券即常驻可见，考试外置灰标注——V15 反馈⑤；考试中 未结算 才可用）
	if float(cons.get("sprint", 0)) > 0:
		var b4 := _button(hb, "🎯 冲刺卡 ×%d%s" % [int(cons.get("sprint", 0)),
			"" if (is_exam and not settled) else ("（考试中可用）" if not is_exam else "（本场已结算）")], 12, C_RED, Color("fffdf8"))
		b4.disabled = not (is_exam and not settled)
		b4.pressed.connect(func(): _subject_pick_open("sprint", "🎯 考前冲刺卡：指定单科基础分 ×1.2（选科目）"))
		_flash_if_new(b4, "sprint")
	# 准备度冲刺（考试中 未用 准备度够 未结算——对齐 web sprintAvail）
	if is_exam and not settled and not s.get("examPrepUsed") and float(s.get("prep", 0)) >= F.PREP_SPRINT_COST:
		var b5 := _button(hb, "🎒 准备冲刺（%d 准备度）" % int(float(s.get("prep", 0))), 12, C_RED, Color("fffdf8"))
		b5.pressed.connect(func(): _subject_pick_open("prep", "🎒 学习准备度冲刺：消耗 3 点，指定单科基础分 ×1.1（每场 1 次）"))
	# 谈心（有券 未结算）
	if float(cons.get("talk", 0)) > 0:
		var b6 := _button(hb, "💬 谈心 ×%d" % int(cons.get("talk", 0)), 12, C_DIM_FG, C_INK)
		b6.disabled = settled
		b6.pressed.connect(func():
			var r: Dictionary = Game.use_talk()
			if r.get("ok"):
				Game.stage_event.emit("💬 家长会谈心：压力 -5，心情 +5", "item"))


## V15 反馈⑤：新购物首现高亮——买完关闭商城后的第一拍，右栏物品档/背包对应条目金色过曝闪 0.7s 回落
func _new_purchase_beat(id: String) -> void:
	_new_purchase_ids.append(id)
	_refresh()   # 标记入列后本拍重建（右栏在商城弹层后面看不见，高亮在关闭商城后的首拍才落到玩家眼里）


func _flash_if_new(btn: Control, id: String) -> void:
	# 标记不清在本函数（弹层遮挡期反复重建反复闪无害）；清点在 _refresh 尾段「商城已关」分支
	if _new_purchase_ids.has(id):
		btn.modulate = Color(1.75, 1.62, 0.95)
		var tw := create_tween()
		tw.tween_property(btn, "modulate", Color.WHITE, 0.7)


# ---- V13 修复批 B 项：考试统计面板（phase=exam 右栏独占；数据全读 state.exam，零引擎改动）----
## 刷新：主题底/描边随学段（ExamThemeScript）→ 体力/逻辑真条形 → 九科知识快照格（主科金框）→
## 已解/已答/答对率 + 确定性基准 → 检查/思考静态提示 → 考试增益按钮行（冲刺卡/准备冲刺）
func _exam_panel_refresh(s: Dictionary) -> void:
	var right := $Supervision
	var ex: Dictionary = s.get("exam") if s.get("exam") is Dictionary else {}
	var bars: Dictionary = ex.get("bars") if ex.get("bars") is Dictionary else {}
	var th_key := ExamThemeScript.stage_key(str(s.get("stageId", "")))
	var t: Dictionary = ExamThemeScript.THEMES.get(th_key, ExamThemeScript.THEMES["junior"])
	# 面板底/描边随主题（build 时存的共享 stylebox 直接改属性——右栏同一 PanelContainer）
	var sb := right.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.bg_color = Color(str(t.get("panel_bg")))
		sb.border_color = Color(str(t.get("panel_border")))
	# 登记项修复(fixexamui §八②):build 期硬编码 C_INK 的 4 处标签(面板标题/条形行名/条形端数值/
	# 已解·答对率行)按主题 ink 重挂字色——senior 深底(#1a1f30)上深墨字近不可读;junior 浅底两色皆可读。
	# ex_check(检查/思考行)本就 C_GRAY 可读,不动。
	var ink_col := Color(str(t.get("ink")))
	(right.get_meta("exam_title") as Label).add_theme_color_override("font_color", ink_col)
	var bar_meta: Array = right.get_meta("exam_bars")
	for m0 in bar_meta:
		(m0["nm"] as Label).add_theme_color_override("font_color", ink_col)
		(m0["val"] as Label).add_theme_color_override("font_color", ink_col)
	(right.get_meta("exam_prog") as Label).add_theme_color_override("font_color", ink_col)
	# 体力/逻辑真条形（0-100 量程；anchor_right=进度）
	var stm := clampf(float(bars.get("s", 0.0)), 0.0, 100.0)
	var lgc := clampf(maxf(0.0, float(bars.get("l", 0.0)) + float(bars.get("lUse", 0.0))), 0.0, 100.0)
	var bar_fill := Color(str(t.get("bar_fill")))
	var bar_track := Color(str(t.get("bar_track")))
	var bar_vals := [stm, lgc]
	for bi in range(2):
		var m: Dictionary = bar_meta[bi]
		var fill_cr: ColorRect = m["fill"]
		fill_cr.color = bar_fill
		fill_cr.anchor_right = clampf(float(bar_vals[bi]) / 100.0, 0.0, 1.0)
		var t_sb := (m["track"] as Panel).get_theme_stylebox("panel") as StyleBoxFlat
		if t_sb != null:
			t_sb.bg_color = bar_track
		(m["val"] as Label).text = str(int(round(float(bar_vals[bi]))))
	# 九科知识快照格（bars.k 优先，缺科按引擎同式 exp/EXAM_SNAP_K_SCALE 纯函数补齐；主科=语数英金框突出）
	var grid: GridContainer = right.get_meta("exam_grid")
	for c in grid.get_children():
		c.queue_free()
	var kb: Dictionary = bars.get("k") if bars.get("k") is Dictionary else {}
	var ku: Dictionary = bars.get("kUse") if bars.get("kUse") is Dictionary else {}
	var exps: Dictionary = s.get("exp") if s.get("exp") is Dictionary else {}
	var grid_tip: Array = []
	for sid in Game.F.SUBJECT_IDS:
		var sub: Dictionary = Game.F.SUBJECTS[sid]
		var kv := float(kb.get(sid, -1.0))
		if kv < 0.0:
			kv = minf(100.0, float(exps.get(sid, 0.0)) / float(Game.F.EXAM_SNAP_K_SCALE))
		var kv_now := clampf(kv + float(ku.get(sid, 0.0)), 0.0, 100.0)
		var core: bool = ExamThemeScript.CORE_SUBJECTS.has(sid)
		var cellp := PanelContainer.new()
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(str(t.get("question_bg")))
		csb.set_border_width_all(2)
		csb.border_color = Color(str(t.get("accent"))) if core else Color(str(t.get("border")))
		csb.set_corner_radius_all(4)
		csb.content_margin_left = 4
		csb.content_margin_right = 4
		csb.content_margin_top = 2
		csb.content_margin_bottom = 2
		cellp.add_theme_stylebox_override("panel", csb)
		cellp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hbc := HBoxContainer.new()
		hbc.add_theme_constant_override("separation", 3)
		cellp.add_child(hbc)
		var sub_name := str(sub.get("name", sid))
		_label(hbc, str(sub.get("icon", "")), 12, ink_col)
		_label(hbc, sub_name.substr(0, 2), 11, ink_col)   # V14 批3：格内科名标签——报告#14 实证「3×3 网格无标签=全屏可读性最差区」
		var num := _label(hbc, str(int(round(kv_now))), 13, ink_col)
		num.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cellp.tooltip_text = "%s知识快照 %d/100%s" % [sub_name, int(round(kv_now)), "（主科）" if core else "（每考试日按 exp/7.3 重快照）"]
		grid.add_child(cellp)
		grid_tip.append("%s%s%d" % [str(sub.get("icon", "")), sub_name.substr(0, 1), int(round(kv_now))])
	# 已解/已答/答对率 + 确定性基准（盘上题面逐题 p，checkN=0、不含紧张——估算口径 tooltip 注明）
	var solved: Dictionary = ex.get("solvedQids") if ex.get("solvedQids") is Dictionary else {}
	var answered := int(float(ex.get("answered", 0.0)))
	var solved_n := int(solved.size())
	var rate_txt := "—"
	if answered > 0:
		rate_txt = "%d%%" % int(round(100.0 * float(solved_n) / float(answered)))
	var p_avg := _exam_panel_p_avg(s, bars)
	var prog: Label = right.get_meta("exam_prog")
	var p_txt := "—" if p_avg < 0 else "%d%%" % p_avg
	prog.text = "已解 %d/%d 题 · 答对率 %s · 确定性基准 ≈%s" % [solved_n, answered, rate_txt, p_txt]
	prog.tooltip_text = "已解=本局两层模型已解题数（solvedQids）；已答=作答过的题数；确定性基准=盘上题面按知识快照与难度档估算的确认概率均值（不含紧张/检查递进）"
	var chk: Label = right.get_meta("exam_check")
	chk.text = "✅检查：已解题确认度 +0.15/次（至多 2 次，第 2 次起体力 -2）\n🤔思考：难度档 -1（逻辑 -3）· 📌已解不可逆，跨轮保持"
	# 考试增益按钮行（对齐 _consume_refresh 考试态两键——日常面板隐藏后在此可达）
	var hb: HBoxContainer = right.get_meta("exam_gain_hb")
	for c in hb.get_children():
		c.queue_free()
	var settled_x: bool = true if s.get("settled") else false
	var cons: Dictionary = s.get("consumables") if s.get("consumables") is Dictionary else {}
	if float(cons.get("sprint", 0)) > 0 and not settled_x:
		var b4 := _button(hb, "🎯 冲刺卡 ×%d" % int(cons.get("sprint", 0)), 12, C_RED, Color("fffdf8"))
		b4.pressed.connect(func(): _subject_pick_open("sprint", "🎯 考前冲刺卡：指定单科基础分 ×1.2（选科目）"))
	if not settled_x and not s.get("examPrepUsed") and float(s.get("prep", 0)) >= Game.F.PREP_SPRINT_COST:
		var b5 := _button(hb, "🎒 准备冲刺（%d 准备度）" % int(float(s.get("prep", 0))), 12, C_RED, Color("fffdf8"))
		b5.pressed.connect(func(): _subject_pick_open("prep", "🎒 学习准备度冲刺：消耗 3 点，指定单科基础分 ×1.1（每场 1 次）"))
	if hb.get_child_count() == 0:
		_label(hb, "（无可用考试增益）", 11, C_GRAY)


## 确定性基准估算：盘上题面逐题 p_确认 = clamp(0.55 + 0.35×K/100 − 0.10×难度档, 0.30, 0.95) 的均值（×100 取整）；
## 检查递进（+0.15/次）与紧张（−0.10）不进估算（UI 拿不到轮内临时态）——无题面返回 -1（显示「—」）
func _exam_panel_p_avg(s: Dictionary, bars: Dictionary) -> int:
	var board: Array = s.get("board", [])
	var qs: Array = []
	for i in range(25):
		var c: Dictionary = board[i] if i < board.size() else {}
		if str(c.get("kind")) == "question" and c.get("question") is Dictionary:
			qs.append(c.question)
	if qs.is_empty():
		return -1
	var kb: Dictionary = bars.get("k") if bars.get("k") is Dictionary else {}
	var ku: Dictionary = bars.get("kUse") if bars.get("kUse") is Dictionary else {}
	var tot := 0.0
	for q0 in qs:
		var subj := str(q0.get("subject", ""))
		var kn := clampf(float(kb.get(subj, 0.0)) + float(ku.get(subj, 0.0)), 0.0, 100.0)
		var diff := 1 if bool(q0.get("hard")) else 0
		if bool(q0.get("calc")):
			diff = 2
		tot += clampf(Game.F.EXAM_CONFIRM_P_BASE + Game.F.EXAM_CONFIRM_P_SLOPE * kn / 100.0 - 0.10 * float(diff), Game.F.EXAM_CONFIRM_P_FLOOR, Game.F.EXAM_CONFIRM_P_CEIL)
	return int(round(100.0 * tot / float(qs.size())))


# ---- 旁白条（V14 Z5：旁白文本 + 点击跳过 + 换课/指南/结算/下一天——原 BottomDock 并流）----
func _build_narrbar(bar: Control) -> void:
	# v4 改5：深褐半透明旁白条（评审 P1#6：浅米底淹没文字→深底米白字对比 7:1+，地府黑色幽默氛围）
	var nb_sb := StyleBoxFlat.new()
	nb_sb.bg_color = Color(0.16, 0.14, 0.11, 0.88)
	nb_sb.set_corner_radius_all(8)
	nb_sb.set_border_width_all(2)
	nb_sb.border_color = Color("191410")
	nb_sb.content_margin_left = 14
	nb_sb.content_margin_right = 10
	nb_sb.content_margin_top = 4
	nb_sb.content_margin_bottom = 4
	bar.add_theme_stylebox_override("panel", nb_sb)
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 8)
	bar.add_child(hb)
	# 修（UI 审计 2026-12-29）：旁白条改单行——此前自动换行，考试周的结算公式一行 200+ 字被折成三行挤出 44px 的条外。
	# 现单行 + 末尾省略号，全文挂 tooltip；颜色由 _show_stage_event 按提示类型切换
	var text := _label(hb, "阳光洒进教室……", 13, C_PAPER)
	text.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.clip_text = true
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.custom_minimum_size = Vector2(0, 0)
	# 修：「点击跳过」此前常驻——空闲态没有任何可跳过的演出。改为仅在小剧场演出进行中显示（_play_stage/_play_stage_stop 切换）
	var tip := _label(hb, "点击跳过", 11, Color("e8c96a"))
	tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tip.visible = false
	bar.set_meta("skip_tip", tip)
	# V11 R11-1/B6：高一换课按钮（系统建议：最多课时科 → 最少科平衡化）
	var swap_btn := _button(hb, "🗓 换课", 12, C_GREEN, Color("f7fff9"))
	swap_btn.visible = false
	swap_btn.pressed.connect(func():
		var r: Dictionary = Game.swap_course_auto()
		# V13 修复批（视觉审计 V11）：换课错误串此前 emit sys_line_shown 被统一加「督导仪：」前缀包装成
		# 毒舌台词（喘息日点换课必报「督导仪：🗓 未知科目」）——改走旁白条 stage_event：错误=红字❗、成功=金字
		if not r.get("ok"):
			Game.stage_event.emit("🗓 " + str(r.get("error", "换课失败")), "bad")
		else:
			Game.stage_event.emit("🗓 换课成功：课表已平衡", "info"))
	var guide_btn := _nav_button(hb, "指南", "subjects", "self")
	guide_btn.pressed.connect(func():
		$RulesLayer.visible = true)
	# V14 T5：可见的今日三步入口（不用新手遮罩；点开复用规则页，悬停先给极短行动清单）
	var today_btn := _button(hb, "今日 3 步", 12, C_NAVY, C_FG_LIGHT)
	today_btn.name = "TodaySteps"
	today_btn.tooltip_text = "\n".join(GoalChainScript.today_things())
	today_btn.pressed.connect(func():
		$RulesLayer.visible = true)
	bar.set_meta("today_btn", today_btn)
	var week_btn := _button(hb, "结算今天", 17, C_RED, UiKit.C_CARD)
	week_btn.name = "WeekAction"
	week_btn.custom_minimum_size.x = 144
	week_btn.disabled = true
	week_btn.pressed.connect(_on_week_action)
	# V12 批 2 托管双层级：普通日可托管（连跑 ≤5 天结+推进），决策日（周事件选项/冲动卡）自动停下弹层
	var auto_btn := _button(hb, "托管 ▶▶", 17, C_NAVY, UiKit.C_CARD)
	auto_btn.name = "AutoPlay"
	auto_btn.custom_minimum_size.x = 96
	auto_btn.disabled = true
	auto_btn.pressed.connect(_on_autoplay)
	bar.set_meta("text", text)
	bar.set_meta("week_btn", week_btn)
	bar.set_meta("auto_btn", auto_btn)
	bar.set_meta("swap_btn", swap_btn)


## B27 随机落位制：无手牌 UI（行为由转盘随机落位；保留函数避免其他调用点报错）
func _hand_refresh(_bottom: Control) -> void:
	return


## R5：抽取按钮（免费次数在 UI 层扣——对齐 web case 'draw'；用尽走付费再抽）
## P1-1 修复：needReplace 不再是死路 toast——UI 置 pendingPick + 进入池点选替换模式（对齐 web V9 'draw' 分支）；
## 抽取成功不再播盘面重转动画（V10 抽取=入池，盘面一格未变，轮盘动画是假反馈）——改池内真实反馈 toast
func _on_draw_pressed() -> void:
	var s: Dictionary = Game.state
	if s.get("settled"):
		Game.stage_event.emit("本周最后一天已结算——点「下一天」并入周结、进入下周" if _is_week_end(s) else "今天已结算，请点「下一天」", "info")
		return
	var free_left := int(float(s.get("weeklyDraws", 0)))
	if free_left > 0:
		var r: Dictionary = Game.draw_behavior()
		if r.get("ok"):
			s.weeklyDraws = float(free_left) - 1.0
			Game.SV.save_run(s)
			Game.state_changed.emit()
			_draw_feedback(r)
		elif r.get("needReplace"):
			_draw_replace_arm()
		else:
			Game.stage_event.emit(str(r.get("error")), "bad")
	else:
		var r2: Dictionary = Game.draw_behavior_paid()
		if r2.get("ok"):
			_draw_feedback(r2)
		elif r2.get("needReplace"):
			_draw_replace_arm()
		else:
			Game.stage_event.emit(str(r2.get("error")), "bad")


## P1-1：池满 → 进入替换点选模式（置 state.pendingPick 供引擎 complete_draw_replace 校验；web 同构）
func _draw_replace_arm() -> void:
	var s: Dictionary = Game.state
	s.pendingPick = {"kind": "draw"}
	Game.ui_flags.draw_replace = true
	Game.ui_flags.sticker_pick = false
	Game.ui_flags.mindcard_pick = false
	Game.state_changed.emit()
	Game.stage_event.emit("池子已满 %d 张：点击池子里任意一张把它替换掉，完成本次抽取" % Game.F.OUTER_SLOTS, "info")


## P1-1：抽取成功真实反馈（入池 toast；盘面未动故不播轮盘动画）
func _draw_feedback(r: Dictionary, replaced_name := "") -> void:
	var s: Dictionary = Game.state
	var pool: Array = s.get("exam", {}).get("pool", []) if str(s.get("phase")) == "exam" else s.get("habitPool", [])
	if not pool is Array:
		pool = []
	if r.get("method"):
		var ev: Dictionary = r.get("event") if r.get("event") is Dictionary else {}
		var md: Dictionary = Game.F.METHODS.get(str(ev.get("id", "")), {}) if Game.F.METHODS.has(str(ev.get("id", ""))) else {}
		var txt := "📖 定向抽取触发方法研读「%s%s」" % [str(md.get("icon", "")), str(md.get("name", str(ev.get("id", ""))))] if not md.is_empty() else "📖 定向抽取触发方法研读"
		if str(ev.get("type")) == "methodUp":
			txt += "——升到 Lv%d！" % int(float(ev.get("lv", 0.0)))
		Game.stage_event.emit(txt, "item")
		return
	var d: Dictionary = _pool_def(str(r.get("id", "")))
	var pre := "♻️ 换掉「%s」→ 抽到「" % replaced_name if replaced_name != "" else "🎣 抽到「"
	Game.stage_event.emit("%s%s%s」已入池（%d/%d）——考试周自动落盘" % [
		pre, str(d.get("icon", "")), str(d.get("name", str(r.get("id", "")))), pool.size(), Game.F.OUTER_SLOTS], "item")
	# V15 D4-B：定向落位可选步骤——抽到卡后（每周 1 次）进选格模式（点盘面空行为格选址；点其他格=取消）
	# 计划原文「抽卡确认弹层」取轻量态：反馈条指引+盘面点选，避免全屏弹层遮挡盘面（P0 批教训同源）
	_start_aim_pick(str(r.get("uid", "")), str(d.get("icon", "")), str(d.get("name", str(r.get("id", "")))))


## V15 D4-B：定向落位选格模式（每周 1 次；uid=抽到的新卡；可跳过=不点盘面直接做别的）
func _start_aim_pick(uid: String, icon: String, name: String) -> void:
	if uid == "" or bool(Game.state.get("aimPlaceUsedWeek", false)):
		return
	if str(Game.state.get("phase")) != "daily":
		return
	if _top_modal() != null:
		return
	Game.ui_flags.aim_pick = true
	_aim_uid = uid
	Game.stage_event.emit("🎯 可定向落位（本周 1 次）：点击盘面空行为格，为「%s%s」选址；点其他格=跳过" % [icon, name], "item")


## V15 D4-B：选格点击处理——空行为格=定向（set_aim_place 校验同条件）；其他格=礼貌取消
func _handle_aim_pick(idx: int) -> void:
	var s: Dictionary = Game.state
	var r: Dictionary = Game.F.set_aim_place(s, _aim_uid, idx)
	if bool(r.get("ok")):
		Game.ui_flags.aim_pick = false
		_aim_uid = ""
		Game.SV.save_run(s)
		Game.state_changed.emit()
		Game.stage_event.emit(str(r.get("applied", "定向落位已指定")), "item")
	else:
		Game.ui_flags.aim_pick = false
		_aim_uid = ""
		Game.stage_event.emit("已跳过定向落位", "info")
		_show_cell_tooltip(idx, s.get("board", [])[idx] if idx < (s.get("board", []) as Array).size() else {})


## P1-1：池满替换点选完成（对齐 web 'draw-replace' 分支）——
## 完成时结算本次抽取代价：免费票未耗先扣票，无票扣积分（对齐 parity.gd 完成后扣票口径）
func _on_draw_replace_pick(uid, replaced_id: String) -> void:
	var s: Dictionary = Game.state
	if s.get("settled"):
		Game.ui_flags.draw_replace = false
		s.pendingPick = null
		Game.state_changed.emit()
		return
	var replaced_name := str(_pool_def(replaced_id).get("name", replaced_id))
	var r: Dictionary = Game.complete_draw_replace(uid)
	Game.ui_flags.draw_replace = false
	if not r.get("ok"):
		s.pendingPick = null
		Game.state_changed.emit()
		Game.stage_event.emit(str(r.get("error")), "bad")
		return
	if int(float(s.get("weeklyDraws", 0))) > 0:
		s.weeklyDraws = float(s.get("weeklyDraws")) - 1.0
	else:
		s.sp = Game.F.r1(float(s.get("sp", 0.0)) - float(Game.F.DRAW_PRICE))
	Game.SV.save_run(s)
	Game.state_changed.emit()
	_draw_feedback(r, replaced_name)


func _can_use_week_action() -> bool:
	var week_btn: Button = bottom_btn($NarrBar, "week_btn")
	if week_btn.disabled or not _day_replay_summary.is_empty():
		return false
	return _top_modal() == null


## V12 批 2：托管（普通日连跑 ≤5 天结+推进；决策日停下弹层——run_autoplay 引擎序列确定性）
func _on_autoplay() -> void:
	if not _day_replay_summary.is_empty():
		return
	var r: Dictionary = Game.run_autoplay(5)
	var st := str(r.get("stopped", ""))
	if st == "impulse":
		Game.stage_event.emit("⚡ 托管暂停：冲动卡待应对——处置后继续", "info")
	elif st == "linkPick" or st == "flashback":
		Game.stage_event.emit("🔗 托管暂停：%s 待选——处置后继续" % st, "info")
	elif st != "":
		Game.stage_event.emit("⏸ 托管暂停（%s）" % st, "info")
	else:
		Game.stage_event.emit("▶▶ 托管完成：推进 %s 天" % str(int(r.get("moved", 0))), "info")


## V13 日循环：当天是否本周最后一天（天结后推进=并入周结进入下周；exam 局轮即天，dayIndex 不适用→false）
func _is_week_end(s: Dictionary) -> bool:
	if str(s.get("phase")) != "daily":
		return false
	return int(float(s.get("dayIndex", 1.0))) >= int(Game.F.week_days_of(s))


func _on_week_action() -> void:
	if not _can_use_week_action():
		return
	if Game.state.get("phase") == "daily":
		_on_daily_action()
	elif Game.state.get("settled"):
		_on_next()
	else:
		_on_settle()


func _on_daily_action() -> void:
	if not _day_replay_summary.is_empty():
		return
	if Game.state.get("settled"):
		Game.open_day_plan()
		return
	if not Game.settle_current_round():
		Game.stage_event.emit("今天暂时不能自动结算，请先放置负向手牌", "bad")
		return
	_sfx("chime")
	_clear_board_selection()
	var summary: Dictionary = Game.state.lastSummary
	_day_replay_summary = summary
	var steps: Array = summary.get("dayPlayback", [])
	var day_text := _knowledge_text(summary, true)
	settle_playback.play(steps, board_cells, func(): _after_daily_replay.call_deferred(summary), {"dayText": day_text})
	# 仍在结算后立即抽卡并存盘：回放只控制显隐，退出或快进不改变随机顺序。
	_show_stage_event("盘面结算中 · 点击棋盘或按回车跳过", "info")
	if not Game.open_day_plan():
		_refresh()


func _after_daily_replay(summary: Dictionary) -> void:
	if not is_same(summary, _day_replay_summary) or not is_same(Game.state.get("lastSummary"), summary):
		return
	_day_replay_summary = {}
	# 登记项修复组4（考试族剧场接线缺口）：天结考试日结算原经 _refresh 的 settled band 分流切考试图，
	# V14 日结改版后该分流被「daily+knowledgeGains」条件跳过——exam_monthly/exam_final/exam_zhongkao
	# 三张产线图经真实用户路径不可达（#17 只验过 set_scene_for_event 直调，实跑缺口）。补：盘面回放
	# 结束后按日类型分流——考试族日补演 band 流水（判卷/学力快照等 exam 线，day_kind 命中产线考试图）；
	# 非考试日只换底图不播流水（四季教室/课型/图书馆自习随日类型/月分，防上一场考试图残留过夜）；
	# Boss 局（phase=exam）既有 _refresh 分流不变。
	if str(Game.state.get("phase")) == "daily" and Game.F != null and not Game.state.is_empty():
		var dkn := str(Game.F.day_kind_of(Game.state))
		if TheaterSceneMapScript.is_exam_kind(dkn):
			var lines: Array = summary.get("lines") if summary.get("lines") is Array else []
			_play_stage(lines)
			if not bool(stage_band.get_meta("playing", false)) and stage_band.has_meta("stage_comp"):
				# 流水无可演条目（lines 全 info/空）也要切考试图——直接按日类型换底
				(stage_band.get_meta("stage_comp") as Control).set_scene_for_event(
					"course", "", "", str(Game.state.get("stageId", "")), false,
					dkn, int(Game.F.era_month(Game.state)))
				if not bool(stage_band.get_meta("playing", false)):
					(stage_band.get_meta("stage_comp") as Control).visible = false # V15 试玩修：带在空置 86px（P1b①）时塞场景图=压扁错位，收干净暗带
		elif stage_band.has_meta("stage_comp"):
			# V15 试玩修（小剧场图片位置坏）：P1b① 空置带=86px 暗带——原「换四季底图防考试图残留过夜」
			# 在瘦带里把场景图压扁错位；改为隐藏演出层（空置态=干净暗带，场景图只在演出展开时显示）
			(stage_band.get_meta("stage_comp") as Control).visible = false
	_settled_hint()
	_refresh()


func _on_settle() -> void:
	if Game.settle_current_round():
		_sfx("chime")   # B33：结算钟音
		_clear_board_selection()
		# V14 T2：考试日结算后弹错题复盘层（错题一句错因+应得分，点开看完整公式）
		if str(Game.state.get("phase")) == "exam":
			_exam_review_show()
	else:
		Game.stage_event.emit("今天已经结算过了", "info")


func _on_next() -> void:
	if Game.state.get("phase") == "daily":
		Game.open_day_plan()
		return
	if not Game.next_round():
		Game.stage_event.emit("请先结算今天", "info")
	else:
		# 审计：进入新天时换上当日操作提示（此前旁白条会一直停留在上一天的旧提示，如「今天已结算，请点『下一天』」）
		_clear_board_selection()
		if str(Game.state.get("phase")) == "exam":
			Game.stage_event.emit("考试第 %d 天 · 盘面已重新落位：可点行为格调整位置、拉杆重摇，然后「结算今天」" % int(Game.state.get("round", 0)), "info")
		else:
			Game.stage_event.emit("第 %d 周 第 %d 天 · 盘面已重新落位：可点行为格调整位置、拉杆重摇，然后「结算今天」" % [int(Game.state.get("round", 0)), int(Game.state.get("dayIndex", 1))], "info")
		_board_spin_anim()


## 旁白条「点击跳过」显隐（仅小剧场演出进行中显示）
func _set_skip_tip(on: bool) -> void:
	var bar: Node = get_node_or_null("NarrBar")
	if bar != null and bar.has_meta("skip_tip"):
		(bar.get_meta("skip_tip") as Label).visible = on


# ---- 摇盘动画（R3 → B26 PC 版轮盘三段式）----
var board_lock := false

## 抽取/下一天成功后：B26 轮盘演出——第一段乱序快闪+微缩（~0.64s 高速轮转感），间隙 0.1s，
## 第二段按序波浪弹回（减速定格感，末格 ~1.49s 收），锁至二段启（~0.74s）。
## 格子 icon 为 setup() 时动态重建的 Label（无稳定引用），故取工单授权的纯闪烁+弹跳方案。
func _board_spin_anim() -> void:
	if board_lock:
		return
	board_lock = true
	_lever_redraw()   # v4 改8：锁盘期拉杆像素件下垂态
	_sfx("spin", -8.0)   # B33：轮盘棘轮音
	for i in range(board_cells.size()):
		var c0: Control = board_cells[i]
		c0.pivot_offset = c0.size / 2.0
		c0.modulate.a = 1.0
	# V14 批4：真「轮盘感」——旧版全盘乱序快闪被试玩反馈（「轮盘没轮盘感，要像幸运房东那样滚动」）与对标评审
	# 双实锤为「假转盘」。改 5 列 reel 滚动：每列滚动期→按列逐列停格（列 1→5 间隔 0.09s，BACK 回弹定格）
	# ——LbL「逐列停轮」节奏。零 icon 引用（沿工单授权口径），纯 transform/alpha。
	# V15 反馈④（制作人实机：纵向滚动感仍不足）：滚动相从「±4px 抖动+频闪」升级为真实 y 轴位移循环
	# ——每圈 icon 从上往下扫 44px（±22），出底压暗→瞬跳回顶（压暗掩护）→复亮再扫；列内 5 行同相位
	# =整列一条下行 reel 带（旧 0.03*r 行错拍会让列读成波浪，弃）；停格节奏/总时长不动（末列 ~1.2s<1.5s）。
	# board_cells 按行优先编号（i=r*5+c）——列 col 的 5 格=board_cells[r*5+col]。
	for col in range(5):
		var tw := create_tween()
		tw.set_parallel(true)
		var stop_t := 0.5 + 0.09 * col
		for r in range(5):
			var c: Control = board_cells[r * 5 + col]
			var base_y := c.position.y
			var loops := int((stop_t - 0.08) / 0.15)
			for j in range(loops):
				var d0 := 0.15 * j
				tw.tween_property(c, "modulate:a", 0.25, 0.03).set_delay(d0 + 0.11)   # 出底压暗（掩护回卷瞬跳）
				tw.tween_property(c, "position:y", base_y - 22.0, 0.0).set_delay(d0 + 0.14)   # 回卷到顶（压暗中不可见）
				tw.tween_property(c, "modulate:a", 1.0, 0.04).set_delay(d0 + 0.15)   # 回顶复亮
				tw.tween_property(c, "position:y", base_y + 22.0, 0.09).set_delay(d0 + 0.16)   # 上→下扫 44px（真实纵向滚动）
			tw.tween_property(c, "position:y", base_y, 0.05).set_delay(stop_t)
			tw.tween_property(c, "modulate:a", 1.0, 0.05).set_delay(stop_t)
			tw.tween_property(c, "scale", Vector2(1.05, 1.05), 0.12).set_delay(stop_t).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(c, "scale", Vector2.ONE, 0.10).set_delay(stop_t + 0.12)
		if col == 4:
			# 全列停格后解锁盘面（末列收尾拍）
			tw.chain().tween_interval(0.12)
			tw.chain().tween_callback(func():
				board_lock = false
				_lever_redraw())


## 拉杆像素件重绘（board_lock 状态切换时同步下垂/回位）
func _lever_redraw() -> void:
	var lv := get_node_or_null("Lever")
	if lv != null:
		lv.queue_redraw()


# ---- 剧场带（V14 Z4：根级独立区 1248×204——宽幅教室背景 + 演出叠层；点击跳过）----
func _build_theater(box: Control) -> void:
	# 剧场外框（墨边 3px 圆角 14 + 阴影）
	var th_sb := StyleBoxFlat.new()
	th_sb.bg_color = Color("1a140e")
	th_sb.border_color = C_INK
	th_sb.set_border_width_all(3)
	th_sb.set_corner_radius_all(14)
	th_sb.shadow_color = Color(0.098, 0.071, 0.055, 0.5)
	th_sb.shadow_size = 6
	# V13 修复批 P1②（视觉审计 V2）：TheaterBox 经 UiKit.panel(variant="bare") 创建返回裸 Control——
	# Control 没有 "panel" stylebox 槽，此前 box.add_theme_stylebox_override("panel", …) 从未渲染
	# （与 board_cell 头注释记载的同类历史坑完全同款），待机态墨底缺失=透纸灰。改为垫底 PanelContainer
	# 承同一 stylebox（真渲染圆角墨底+边框），演出叠层照常盖其上。
	var underlay := PanelContainer.new()
	underlay.name = "TheaterUnderlay"
	underlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	underlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	underlay.add_theme_stylebox_override("panel", th_sb)
	box.add_child(underlay)
	box.clip_contents = true
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	# 宽幅舞台：AI 生图场景组件接线（20261230 批）——场景层（AI 生图静态/sprite sheet
	# 帧动画）+ 轻压暗 + 上下渐变 + 演出叠层由 TheaterStage 复刻原四段手搭；
	# 每场演出经 set_scene_for_event 按类型/科目/语气/学段切 10 个生图场景（_play_stage）
	var stage_comp: Control = TheaterStageScript.new()
	var body: Control = stage_comp.build_into(box)   # 演出叠层（小人/飘字/感叹号/横幅挂这）——verify 依赖此 meta
	box.set_meta("body", body)
	box.set_meta("stage_comp", stage_comp)
	# V14 批1：剧场角标——日期+日类型常驻（试玩反馈「左上角时间不对/剧场与盘面内容对不上」：
	# 与盘头/顶栏同读一份 state，杜绝错位）；悬停=流水图标图例。挂 box（剧场根）而非 body——
	# _play_stage_stop 会清空 body 全部子节点（verify 断言「点击跳过：body 清空」），挂 body 会被释放成死引用
	var corner := _label(box, "", 11, Color("f5edd9"))
	corner.position = Vector2(10, 6)
	corner.mouse_filter = Control.MOUSE_FILTER_PASS
	corner.add_theme_color_override("font_outline_color", Color("1a140e"))
	corner.add_theme_constant_override("outline_size", 3)
	corner.tooltip_text = "小剧场：按日类型换景演出\n小人/图标=当日结算流水：🎭 事件 · 🌱 习惯点亮 · 💢 负面 · 🧭 方法 · 🎓 成绩 · 📊 学力快照 · ✏️ 逐科聚合"
	box.set_meta("theater_corner", corner)
	box.set_meta("playing", false)
	# text meta → 旁白条文本（_show_stage_event / Timer 回调写；V14 旁白独立 Z5）
	# 共享 Timer：R3 队列条 / R9 整场演出的收尾节拍
	# （超时 → 复位时长 + playing=false + 清队列文本 + stage_done 弹下一条；无面板淡出）
	var t := Timer.new()
	t.name = "Timer"
	t.wait_time = 2.5
	t.one_shot = true
	t.timeout.connect(func():
		var tm := stage_band.get_node("Timer") as Timer
		tm.wait_time = 2.5   # 复位（play_stage 曾为整场演出加长）
		stage_band.set_meta("playing", false)
		(stage_band.get_meta("text") as Label).text = ""
		_set_skip_tip(false)   # 审计：演出自然超时结束也要收「点击跳过」（此前只在手动跳过 _play_stage_stop 里收）
		_settled_hint()   # 审计：结算演出收尾后旁白条空着——已结算天补「下一天」指引
		Game.stage_done()   # R3 演出队列：弹下一条（若有）
		# V15 P1b①：自然结束且无后续演出→带回 12% 空置高（stage_done 弹下一条时 _play_stage 已扩高，不闪缩）
		if not bool(stage_band.get_meta("playing", false)) and not Game.has_queued_stage():
			_theater_band_height(false))
	box.add_child(t)
	# 点击跳过（web stage-skip）：剧场带整块可点
	box.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			_play_stage_stop()
			_settled_hint())
	stage_band = box


## V14 金飘带横幅（设计图「习惯点亮」：金渐变底 + 墨字，顶部居中 2.8s 消失）
func _spawn_stage_banner(l: Dictionary, body: Control) -> void:
	var is_event: bool = str(l.get("type", "")) == "event"
	var bad: bool = is_event and str(l.get("tone", "")) == "bad"
	var wrap := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("c9403a") if bad else Color("e0b84a")
	sb.border_color = Color("7d211d") if bad else Color("8a6a1c")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 5
	wrap.add_theme_stylebox_override("panel", sb)
	var b := Label.new()
	b.text = str(l.get("text", "")).substr(0, 44)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color("fff6e0") if bad else Color("4a3a10"))
	wrap.add_child(b)
	body.add_child(wrap)
	# 底部居中（评审 P2#7：顶部大飘带压角色上半身 → 下移至腰部以下；anchor 方式无需等布局算宽）
	wrap.anchor_left = 0.5
	wrap.anchor_right = 0.5
	wrap.anchor_top = 1.0
	wrap.anchor_bottom = 1.0
	wrap.grow_horizontal = Control.GROW_DIRECTION_BOTH
	wrap.grow_vertical = Control.GROW_DIRECTION_BEGIN
	wrap.offset_bottom = -6.0
	_auto_free_after(wrap, 2.8)


func _show_stage_event(text: String, tone: String) -> void:
	# 修（UI 审计 2026-12-29）：此前 tone 被直接丢弃——剧情旁白、格子说明、操作指引、错误提示（「今天已经结算过了」
	# 「积分不足」）全是同一种白字。现在按类型着色：bad=错误/警告 浅红+❗｜item=物品/操作指引 金｜habit/hobby=习惯 绿｜info=旁白 米白
	var lbl: Label = $NarrBar.get_meta("text")
	var col := C_PAPER
	var prefix := ""
	match tone:
		"bad":
			col = Color("ff9d8f")
			prefix = "❗ "
		"item":
			col = Color("e8c96a")
		"habit", "hobby":
			col = Color("a9e3a0")
		_:
			col = C_PAPER
	lbl.add_theme_color_override("font_color", col)
	lbl.text = prefix + text
	lbl.tooltip_text = text   # 单行省略后悬停看全文


# ---- R9 playStage（对齐 web app.js playStage L928-985）----
const STAGE_COURSE_ICONS := {"chinese": "📖", "math": "🔢", "english": "🔤", "pe": "⚽", "self": "📝"}
var _stage_play_id := 0   # 演出会话号：stop/重播递增，pending 拍据此丢弃
# V15 P1b①（评审 1.5-c 降级项落地）：剧场带空置态高度 28%→12%——空置=一行旁白高 86px（86/720=11.9%），
# 演出激活恢复全高 204；底边恒 664（旁白条 670-6，两态都不压旁白条），顶边在 460/578 间切换。
# settle_playback 锚在盘面区（board_wrap 同位）与剧场带零耦合；带内子件全 FULL_RECT 锚自动随高。
const THEATER_BAND_IDLE_H := 86.0
const THEATER_BAND_FULL_H := 204.0
const THEATER_BAND_BOTTOM := 664.0
var _theater_band_tw: Tween = null


## V15 P1b①：剧场带双态高度——active=演出中全高 204@y460；空置=12% 高 86@y578（0.18s 顶边上滑/下滑）
func _theater_band_height(active: bool) -> void:
	var band := stage_band
	if band == null:
		return
	var h := THEATER_BAND_FULL_H if active else THEATER_BAND_IDLE_H
	var target := Vector2(16.0, THEATER_BAND_BOTTOM - h)
	if band.has_meta("stage_comp"):
		(band.get_meta("stage_comp") as Control).visible = active # V15 试玩修：空置暗带不显示场景图（压扁错位根因），演出展开时再亮
	if band.position == target and band.size == Vector2(1248.0, h):
		return
	if _theater_band_tw != null and _theater_band_tw.is_valid():
		_theater_band_tw.kill()
	_theater_band_tw = create_tween()
	_theater_band_tw.set_parallel(true)
	_theater_band_tw.tween_property(band, "position", target, 0.18)
	_theater_band_tw.tween_property(band, "size", Vector2(1248.0, h), 0.18)


## 限时自清：Timer 挂件自己名下——queue_free 时子 Timer 一并销毁，
## 连接随之失效（无 lambda 捕获、无已释放实例回调风险）
func _auto_free_after(node: Control, delay: float) -> void:
	var t := Timer.new()
	t.wait_time = delay
	t.one_shot = true
	t.timeout.connect(node.queue_free)
	node.add_child(t)
	t.start()


func _play_stage(lines: Array) -> void:
	_play_stage_stop()   # 清上一场残留（playing=false + body 清场）
	var band := stage_band
	var body: Control = band.get_meta("body")
	var list: Array = []
	for l in lines:
		if l == null or not (l is Dictionary):
			continue
		var ty: String = str(l.get("type", ""))
		if ty == "" or ty == "info":
			continue
		list.append(l)
	var capped: Array = list.slice(0, 14)   # web cap 14 条
	if capped.is_empty():
		return
	# 按演出线切场景（20261230 批接线 + #17 剧场扩容批扩容）：首条有效线兜底，event 线覆盖优先；
	# 类型/科目/语气 + 当前学段 + 考试周 → 产线映射表(TheaterSceneMap:月分四季教室/课型/节点/日类型)
	# 命中用 art_prod 6:1 新图；未命中回退既有 10 场景生图链（组件 pick_scene_id）
	if band.has_meta("stage_comp"):
		var sc: Control = band.get_meta("stage_comp")
		sc.visible = true # V15 试玩修：演出展开时场景层重新点亮（收缩时隐藏，见 _theater_band_height）
		var lt := ""
		var lsub := ""
		var ltone := ""
		var got_first := false
		for l in capped:
			var t2 := str(l.get("type", ""))
			if not got_first:
				lt = t2   # 首条有效线兜底
				lsub = str(l.get("subject", ""))
				ltone = str(l.get("tone", ""))
				got_first = true
			if t2 == "event":
				lt = t2   # event 线覆盖（与横幅事件优先同向）
				lsub = str(l.get("subject", ""))
				ltone = str(l.get("tone", ""))
				break
		# #17：V13 日循环状态(day_kind_of/era_month)作映射输入——纯读 state,零 rng 零平衡
		var dk := ""
		var mon := 0
		if not Game.state.is_empty() and Game.F != null:
			dk = str(Game.F.day_kind_of(Game.state))
			mon = int(Game.F.era_month(Game.state))
		sc.set_scene_for_event(lt, lsub, ltone, str(Game.state.get("stageId", "")), str(Game.state.get("phase")) == "exam", dk, mon)
	_stage_play_id += 1
	var sid := _stage_play_id
	band.set_meta("playing", true)
	_theater_band_height(true)   # V15 P1b①：演出激活→带高恢复全高 204（空置态 86）
	_set_skip_tip(true)   # 审计：「点击跳过」仅演出中显示
	# 逐条 220ms 节拍生成（web i*220ms setTimeout）
	for i in range(capped.size()):
		var l: Dictionary = capped[i]
		var tm := get_tree().create_timer(0.22 * float(i))
		tm.timeout.connect(_spawn_stage_actor.bind(sid, l, i, body))
	# 横幅：事件优先，无则习惯（web 在原始 lines 里 find，非 capped）
	# V14 快赢批 QW3：放榜线让位——判卷出分是考试日主事件，🎓 成绩 > 📊 学力快照 优先于
	# setup 期滞留 event 线（月考帧实证「开学保底机制说明」错占横幅）；非考试日 lines 无
	# 🎓/📊 型 exam 线，行为不变。banner_text meta 供验收/调试读取。
	var banner_line = null
	for l in lines:
		if l is Dictionary and str(l.get("type", "")) == "exam" and str(l.get("text", "")).begins_with("🎓"):
			banner_line = l
			break
	if banner_line == null:
		for l in lines:
			if l is Dictionary and str(l.get("type", "")) == "exam" and str(l.get("text", "")).begins_with("📊"):
				banner_line = l
				break
	if banner_line == null:
		for l in lines:
			if l is Dictionary and str(l.get("type", "")) == "event":
				banner_line = l
				break
	if banner_line == null:
		for l in lines:
			if l is Dictionary and str(l.get("type", "")) == "habit":
				banner_line = l
				break
	band.set_meta("banner_text", str(banner_line.get("text", "")) if banner_line is Dictionary else "")
	if banner_line != null:
		_spawn_stage_banner(banner_line, body)
	# 收尾接管 R3 Timer：超时回调统一做 stage_done + 淡出（wait_time 加长盖过整场演出）
	var t: Timer = band.get_node("Timer")
	t.stop()
	t.wait_time = 0.22 * float(capped.size()) + 2.0
	t.start()


func _play_stage_stop() -> void:
	_stage_play_id += 1   # 本会话所有 pending 拍全部作废
	var band := stage_band
	band.set_meta("playing", false)
	_set_skip_tip(false)
	var body: Control = band.get_meta("body")
	for c in body.get_children():
		c.queue_free()
	(band.get_meta("text") as Label).text = ""   # R3 队列文本一并收（跳过 = 全清）
	var t: Timer = band.get_node("Timer")
	t.stop()
	t.wait_time = 2.5
	Game.stage_done()   # 释放 R3 busy（队列有下一条则立即弹）
	# V15 P1b①：无后续演出时带回空置态 12% 高；队列还有下一条时 _play_stage 会立即扩高（不闪缩）
	if not bool(band.get_meta("playing", false)) and not Game.has_queued_stage():
		_theater_band_height(false)


## 单条演出：小人 actor（sub 小字上 + icon 下）+ mark 感叹号 + float 飘字（web 每条 DOM 三件）
func _spawn_stage_actor(sid: int, l: Dictionary, i: int, body: Control) -> void:
	var band := stage_band
	if not bool(band.get_meta("playing", false)) or sid != _stage_play_id:
		return   # stop 后 pending 拍丢弃
	var t: String = str(l.get("type", ""))
	var neg: bool = str(l.get("tone", "")) == "bad"
	var v_raw = l.get("value")
	var v: float = absf(float(v_raw)) if v_raw != null else 0.0
	# 横向落位（web：cellIdx%5*18+4+rand*4，否则 i%14*6.6+3；纯表现层随机）
	var x_pct := 0.0
	if l.get("cellIdx") != null:
		x_pct = float(int(l.get("cellIdx")) % 5) * 18.0 + 4.0 + randf() * 4.0
	else:
		x_pct = float(i % 14) * 6.6 + 3.0
	var x := x_pct / 100.0 * body.size.x
	# icon/sub 映射（逐字对齐 web if 链）
	var icon := "🧑‍🎓"
	var sub := ""
	if t == "course":
		icon = str(STAGE_COURSE_ICONS.get(str(l.get("subject", "")), "🏫"))
		if v > 0.0:
			sub = "+%.1f" % v
	elif t == "behavior":
		icon = "😿" if neg else "🧑‍🏫"
		var btxt := str(l.get("text", ""))
		var sp := btxt.find(" ")
		if sp >= 0:
			btxt = btxt.substr(sp + 1)
		# V13 修复批（视觉审计 V6）：无 cellIdx 线落位间距≈82px，sub 截 16 字（10px 字≈160px）相邻压叠不可读——
		# 收紧到 8 字（≈80px < 82px 间距）；行满仍读不完整时整条文本在旁白条/流水里可见
		sub = btxt.substr(0, 8)
	elif t == "method":
		icon = "🧭"
	elif t == "replace":
		icon = "🔄"
	elif t == "negative":
		icon = "💢"
	elif t == "habit":
		icon = "🌱"
	elif t == "stat":
		icon = "📊"
	elif t == "exam":
		# V14 快赢批 QW2：放榜线徽标——🎓 成绩 / 📊 学力快照 / ✏️ 逐科聚合
		var et := str(l.get("text", ""))
		icon = "🎓" if et.begins_with("🎓") else ("📊" if et.begins_with("📊") else "✏️")
	elif t == "event":
		icon = "🎪"
	elif t == "prep":
		icon = "🎒"
	# 组装 actor（web：actor-sub 上、icon 下，贴底）
	var actor := VBoxContainer.new()
	var sub_lbl := Label.new()
	sub_lbl.text = sub
	sub_lbl.add_theme_font_size_override("font_size", 10)
	sub_lbl.add_theme_color_override("font_color", Color("5a5245"))
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.visible = sub != ""
	actor.add_child(sub_lbl)
	var icon_lbl := Label.new()
	icon_lbl.text = icon
	icon_lbl.add_theme_font_size_override("font_size", 22)
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	actor.add_child(icon_lbl)
	body.add_child(actor)
	actor.position = Vector2(x, body.size.y - 48.0)
	# mark 值分级（web stageMark：neg→💢 / v≥3→💥 / v≥2→‼️ / v≥1→❗），小人右上 1.4s 消失
	var mk := ""
	if neg:
		mk = "💢"
	elif v >= 3.0:
		mk = "💥"
	elif v >= 2.0:
		mk = "‼️"
	elif v >= 1.0:
		mk = "❗"
	if mk != "":
		var m := Label.new()
		m.text = mk
		m.add_theme_font_size_override("font_size", 16)
		body.add_child(m)
		m.position = Vector2(x + 14.0, body.size.y - 46.0)
		_auto_free_after(m, 1.4)
	# float 飘字（web：±值 / prep「1🎒」/ 其余「…」，bottom 44px 区，1.1s 上浮淡出）
	if t == "exam":
		_sfx("chime", -7.0, 1.0 + 0.12 * float(mini(i, 8)))   # V14 快赢批 QW2：放榜逐拍音调随序号爬升
	var fnum := "…"
	if v > 0.0:
		fnum = "%.1f" % v
	elif t == "prep":
		fnum = "1🎒"
	var fl := Label.new()
	fl.text = ("-" if neg else "+") + fnum
	fl.add_theme_font_size_override("font_size", 12)
	fl.add_theme_color_override("font_color", Color("b3403a") if neg else Color("2b7a56"))
	body.add_child(fl)
	fl.position = Vector2(x + 2.0, body.size.y - 64.0)
	var ftw := create_tween()
	ftw.tween_property(fl, "position:y", fl.position.y - 18.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	ftw.parallel().tween_property(fl, "modulate:a", 0.0, 1.1)
	_auto_free_after(fl, 1.1)


## R9 读数窗刷新（V14：课表计数/答题进度 → 左盘 reel-readout；原剧场带 head 行职责并入）
func _stage_head_refresh(s: Dictionary) -> void:
	var readout: Label = $BoardWrap.get_meta("readout")
	var head_left := ""
	if str(s.get("phase")) == "exam":
		# 修（UI 审计 2026-12-29）：此前不分考试类型一律写「期末作答」（期中/中考/高考都叫期末）
		head_left = "📝 %s" % _exam_type_name(str(s.get("examType", "")))
		if s.get("exam") is Dictionary:
			var ex0: Dictionary = s.exam
			head_left += " · 已答 %s 题 · 得分 %d / 满分 %d" % [str(int(ex0.get("answered", 0))), int(ex0.total), int(s.get("examFull", 0))]
	else:
		var counts := {}
		var wc = s.get("weekCourses")
		if wc is Array:
			for c in wc:
				var k := str(c)
				counts[k] = int(counts.get(k, 0)) + 1
		var parts: Array = []
		for k in counts:
			parts.append("%s×%d" % [str(Game.F.COURSES.get(k, {}).get("name", k)), int(counts[k])])
		head_left = "本周课表" + (" · " + " ".join(parts) if not parts.is_empty() else "")
		# V13 修复批（视觉审计 V14）：月考/期末/分班考天结考试日盘面无「今日考试」标识（此前题格=唯一标识）——
		# 读数窗（盘头）补徽标一次到位；day_kind_of 纯函数读法（state.dayKind 在 start_exam 路径残留旧值）
		var dk := str(Game.F.day_kind_of(s))
		if dk == "monthly":
			head_left = "📝 月考日 · 半考半课（天结出成绩） · " + head_left
		elif dk == "final":
			head_left = "📝 期末考试日%s · " % ("（第 2 天）" if int(Game.F._final_day_no_now(s)) == 2 else "（第 1 天：语数英）") + head_left
		elif dk == "placement":
			head_left = "📝 分班考日 · " + head_left
		# V13 修复批（视觉审计 V10）：周日喘息日课表行=纯黑空条无标识——补「周日喘息日」文案
		elif dk == "rest":
			head_left = "🌙 周日喘息日 · 无课（惯性卡主场，冲动 ×2）"
	# 周事件在督导台显示，给盘面读数留出整行。
	var settled := bool(s.get("settled", false))
	if not _day_replay_summary.is_empty():
		head_left = "盘面结算中 · 点击棋盘或按回车跳过"
	elif settled and s.get("lastSummary") is Dictionary:
		if str(s.get("phase")) == "exam" and s.get("exam") is Dictionary:
			var ex1: Dictionary = s.exam
			head_left = "已答 %d 题 · 得分 %d / 满分 %d%s" % [int(ex1.get("answered", 0)), int(ex1.total), int(s.get("examFull", 0)), _settled_gains_text(s)]
		elif str(s.get("phase")) == "daily" and s.lastSummary.has("knowledgeGains"):
			head_left = _knowledge_text(s.lastSummary)
		else:
			head_left = "今天已结算" + _settled_gains_text(s)
	var plate: StyleBoxFlat = readout.get_parent().get_theme_stylebox("panel")
	# V13 修复批 C 项⑤：考试局读数窗描边随主题（金=已结算高亮仅日常态）；日常还原棕/金
	if str(s.get("phase")) == "exam":
		plate.border_color = Color(str(ExamThemeScript.THEMES.get(ExamThemeScript.stage_key(str(s.get("stageId", ""))), ExamThemeScript.THEMES["junior"]).get("accent")))
	else:
		plate.border_color = UiKit.C_GOLD_HI if settled else Color("9b7848")
	# V14 批1：剧场角标同步——日期+日类型与盘头同源同刷（含考试局相位），修「左上角时间不对」体感
	if stage_band.has_meta("theater_corner"):
		var corner_l: Label = stage_band.get_meta("theater_corner")
		if str(s.get("phase")) == "exam":
			corner_l.text = "📝 %s · 第 %d/%d 天" % [_exam_type_name(str(s.get("examType", ""))), int(s.get("round", 1)), int(s.get("maxRound", 1))]
		else:
			var dk0 := str(Game.F.day_kind_of(s))
			var dk_name: String = {"monthly": "📝 月考日", "final": "📝 期末考试日", "placement": "📝 分班考日", "rest": "🌙 喘息日"}.get(dk0, "📖 上课日")
			corner_l.text = "第 %d/%d 天 · %s" % [int(Game.F.era_unit_day_of(s)), int(Game.F._unit_days(Game.F.unit_of(s), str(s.get("stageId", "")))), dk_name]
	# V15 P1b(评审 1.5-c):剧场带空置态降存在感——非演出时整带压暗 28%(仅一行旁白常驻的常态);
	# 「空置态高度 28%→12%」降级登记:全页绝对拼版(顶栏/盘面/右栏/剧场/NarrBar 皆绝对坐标),高度
	# 联动牵连广,宜与 UI 大改批或 D 线一起拍板;本批做注意力减法不动版面
	var th_under: Control = stage_band.get_node_or_null("TheaterUnderlay")
	if th_under != null:
		th_under.modulate = Color(0.72, 0.72, 0.72, 1.0) if not bool(stage_band.get_meta("playing", false)) else Color.WHITE
	readout.text = head_left
	readout.tooltip_text = head_left # 多科和完整课表可悬停查看，盘头宽度保持不变。


func _knowledge_parts(gains: Dictionary) -> PackedStringArray:
	var parts := PackedStringArray()
	for subject in Game.F.SUBJECT_IDS:
		if gains.has(subject):
			var delta := float(gains[subject])
			parts.append("%s知识 %s%s" % [_subj_name(subject), "+" if delta > 0.0 else "", _n1(delta)])
	return parts


func _knowledge_text(summary: Dictionary, stacked: bool = false) -> String:
	var parts := _knowledge_parts(summary.get("knowledgeGains", {}))
	var exam_parts := _knowledge_parts(summary.get("examKnowledgeGains", {}))
	var exam_text := "（含答题所得：%s）" % " · ".join(exam_parts) if not exam_parts.is_empty() else ""
	if parts.is_empty():
		return "今日知识 · 无新增"
	if not stacked:
		return "今日知识 · %s%s" % [" · ".join(parts), exam_text]
	var rows := PackedStringArray(["今日知识到账"])
	for i in range(0, parts.size(), 3):
		rows.append("  ".join(parts.slice(i, i + 3)))
	if not exam_parts.is_empty():
		for i in range(0, exam_parts.size(), 3):
			rows.append(("含答题：" if i == 0 else "　　　　") + "  ".join(exam_parts.slice(i, i + 3)))
	return "
".join(rows)


## 已结算天的当日收益串（" · 经验 +35.7 · 积分 +71.4"；未结算/无摘要返回 ""）——读数窗与结算收尾指引共用
func _settled_gains_text(s: Dictionary) -> String:
	if not s.get("lastSummary") is Dictionary:
		return ""
	var ls: Dictionary = s.lastSummary
	var gains := ""
	if str(s.get("phase")) == "daily" and ls.has("knowledgeGains"):
		return " · " + _knowledge_text(ls)
	if ls.get("totalExp") != null:
		gains += " · 经验 +%s" % _n1(ls.get("totalExp"))
	if ls.get("spGain") != null:
		gains += " · 积分 +%s" % _n1(ls.get("spGain"))
	elif ls.get("spDelta") != null:
		gains += " · %s" % str(ls.get("spDelta"))
	return gains


## 审计：结算演出收尾（自然超时 / 点击跳过）后旁白条空着、也不告诉玩家下一步——已结算的日常/考试天补一句「下一天」指引
func _settled_hint() -> void:
	var s: Dictionary = Game.state
	var ph := str(s.get("phase"))
	if not bool(s.get("settled", false)) or (ph != "daily" and ph != "exam"):
		return
	# V13 日循环：区分天结/周结落点——周末那天（最后一天）天结后，推进即并入周结进入下周（保「本周」字样）
	# V15 P1c②（评审 1.2-c）：演算带尾部补「本日加成来源 top3」归因行（纯读聚合，日常天结态；完整版在今日流水卡）
	var hint := ("本周最后一天已结算%s —— 点「下一天 ▸」并入周结、进入下周" if _is_week_end(s) else "今天已结算%s —— 点「下一天 ▸」继续") % _settled_gains_text(s)
	var tail := _bonus_top3_text(s)
	(stage_band.get_meta("text") as Label).text = hint + ("　" + tail if tail != "" else "")


## 结算流水演出启动后的分流：有演出 → 指引由剧场 Timer 收尾回调给；无可演条目（_play_stage 直接返回）→ 当场给
func _after_settle_stage() -> void:
	if not bool(stage_band.get_meta("playing", false)):
		_settled_hint()


## 考试类型 id → 中文（修：报告标题/读数窗此前直接显示内部 id「zhongkao · 稳步向上」「gaokao · 985/211」）
const EXAM_TYPE_NAMES := {"midterm": "学期考", "final": "期末考", "mock": "模拟考", "zhongkao": "中考", "gaokao": "高考", "makeup": "补考", "placement": "入学摸底考"}   # V15 P2(评审 1.5-d):midterm「期中考」→「学期考」——V12 天循环下该考试=学期末收口,旧名是 V11 周结构语义残留,与「学期」认知冲突


func _exam_type_name(t: String) -> String:
	if t == "":
		return "学段报告"
	return str(EXAM_TYPE_NAMES.get(t, "学段考试"))


## 装备描述（显示层）：data/items.json 的 11 件背包装备 desc 仍以 web 旧机制前缀「触出口：」开头（数据与 web 字节同源，不在数据侧改），
## 而 godot 引擎 V14 v2 起装备摆放即常驻生效——同一屏里规则页写「无出口行门槛」、商城每行却写「触出口：」。显示时剥掉前缀
func _equip_desc(def: Dictionary) -> String:
	var t := str(def.get("desc", ""))
	for p in ["触出口：", "触出口:", "触底边出口行："]:
		if t.begins_with(p):
			return t.substr(p.length()).strip_edges()
	return t


## 数字显示：去掉无意义的 .0（引擎数值多为 float：20.0 → "20"，44.9 → "44.9"）
func _n1(v) -> String:
	var f := 0.0
	if v is float or v is int:
		f = float(v)
	if is_equal_approx(f, roundf(f)):
		return str(int(roundf(f)))
	return "%.1f" % f


# ---- 序章覆盖层 ----
func _build_prologue(layer: Control) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.05, 0.04, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	# B29：序章构图——居中叙事卡（眉题/大标题/金分隔线/正文/右下主按钮）
	var card := PanelContainer.new()
	card.position = Vector2(360, 70)
	card.size = Vector2(560, 580)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(3)
	sb.border_color = C_INK
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 26
	sb.content_margin_bottom = 22
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)
	var pad_top := Control.new()   # 修（UI 审计 2026-12-29）：正文块垂直居中（原顶部对齐——首拍只有一行时卡片下方 80% 空白）
	pad_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(pad_top)
	var overline := _label(vb, "· 序　章 ·", 13, C_GOLD_TX)
	overline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var title := _label(vb, "", 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var scene_lbl := _label(vb, "", 13, C_GRAY)
	scene_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rule := ColorRect.new()
	rule.color = C_GOLD_HI
	rule.custom_minimum_size = Vector2(0, 2)
	vb.add_child(rule)
	var beats := RichTextLabel.new()
	beats.bbcode_enabled = true
	beats.fit_content = true   # 审计：高度随正文（配合上下弹性垫居中；原固定 340px 顶对齐）
	beats.scroll_active = false
	beats.custom_minimum_size = Vector2(0, 0)
	beats.add_theme_font_size_override("normal_font_size", 15)
	beats.add_theme_color_override("default_color", Color("3a352c"))
	vb.add_child(beats)
	var pad_mid := Control.new()
	pad_mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(pad_mid)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	vb.add_child(hb)
	var skip_btn := _button(hb, "跳过序章 ≫", 13, C_PAPER, C_INK)
	var autoplay := _button(hb, "暂停自动播放", 13, C_PAPER, C_INK)
	autoplay.hide()
	autoplay.pressed.connect(func():
		var paused: bool = not layer.get_meta("autoplay_paused", false)
		layer.set_meta("autoplay_paused", paused)
		autoplay.text = "恢复自动播放" if paused else "暂停自动播放"
		var timer := $StoryAutoTimer as Timer
		if paused: timer.stop()
		else: timer.start())
	layer.set_meta("autoplay", autoplay)
	var adv_btn := _button(hb, "继续 ▸", 16, C_RED, Color("fffdf8"))
	adv_btn.pressed.connect(Game.story_advance)
	skip_btn.pressed.connect(Game.story_skip)
	layer.set_meta("title", title)
	layer.set_meta("scene", scene_lbl)
	layer.set_meta("beats", beats)
	layer.set_meta("adv", adv_btn)


# ---- 选校页（result + stageAfter=school） ----
func _build_school(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = C_INK
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	_label(vb, "升学选校", 22)
	_label(vb, "按总分与单科门槛报考；校风加成将影响下一学段", 14, Color("655745"))
	var list := _scroll_column(vb)
	layer.set_meta("list", list)
	layer.set_meta("body_scroll", list.get_parent())
	var confirm_row := HBoxContainer.new()
	vb.add_child(confirm_row)
	var confirm_btn := _button(confirm_row, "确认报考 →", 15, C_RED, Color("fffdf8"))
	confirm_btn.disabled = true
	layer.set_meta("confirm", confirm_btn)
	confirm_btn.pressed.connect(func():
		var pick = layer.get_meta("pick")
		if pick != null and Game.choose_school(str(pick)):
			layer.visible = false
			Game.finalize_stage()
			Game.start_next_run()
			Game.stage_event.emit("已选定学校，进入下一学段", "item"))

## B26：选校行 bonus 字典 → 可读校风串（如「 · 校风：压力 -5」「 · 校风：科目经验 数学课×1.12、物理课×1.12」）
## 修（UI 审计 2026-12-29）：statMult 子键（stamina/mood…）此前走 subject_name 查不到 → 原样露出内部字段名「属性 stamina×1.1、mood×1.1」
func _bonus_readable(b: Dictionary) -> String:
	if b.is_empty():
		return ""
	var names := {
		"stress": "压力", "brain": "脑力", "mood": "心情", "stamina": "体力", "efficiency": "效率",
		"expMult": "经验", "spMult": "积分", "subjectExp": "科目经验", "statMult": "属性",
		"thinkMult": "思考", "moodRecover": "心情恢复",
		"thinking": "思考", "global": "全局", "language": "语言", "special": "特长"}
	var parts: Array = []
	for k in b:
		var v = b[k]
		if v is Dictionary:
			var sub: Array = []
			for kk in v:
				var sub_name := str(names.get(str(kk), ""))
				if sub_name == "":
					sub_name = BoardCellScript.subject_name(str(kk))
				sub.append("%s×%.2f" % [sub_name, float(v[kk])])
			parts.append("%s %s" % [str(names.get(k, str(k))), "、".join(sub)])
		else:
			# 倍率键（*Mult / subjectExp / moodRecover）显式带「×」，加值键（stress/mood…每周直接加减）带正负号——
			# 原先「经验 1.08」「心情 5」分不清倍率还是加值
			var key := str(k)
			var is_mult: bool = key.ends_with("Mult") or key.ends_with("Recover") or key == "subjectExp"
			var num := "%.2f" % float(v) if is_mult else _n1(v)
			var shown := ("×" + num) if is_mult else (("+" + num) if float(v) >= 0.0 else num)
			parts.append("%s %s" % [str(names.get(k, str(k))), shown])
	return " · 校风：" + "，".join(parts)


## 选校门槛可读串（修（UI 审计 2026-12-29）：此前不论总分是否过线都写「✗ 未达（需 750 分 / 总分 965）」——
## 分数已过线却显示未达、自相矛盾，而真正卡住的单科/属性/思考门槛从不展示。按 tiers.json 的 req 逐条翻译并标注当前值）
func _school_req_text(o: Dictionary) -> String:
	var tier := {}
	for t in Game.F.SENIOR_TIERS:
		if str(t.get("id")) == str(o.get("id")):
			tier = t
			break
	var req: Dictionary = tier.get("req") if tier.get("req") is Dictionary else {}
	var st: Dictionary = Game.state
	var know_idx := {}
	for x in Game.F.get_knowledge(st):
		know_idx[str(x.subject)] = int(x.idx)
	var lvk := func(i: int) -> String:
		var arr: Array = Game.F.LEVELS
		if arr.is_empty():
			return str(i)
		return str(arr[clampi(i, 0, arr.size() - 1)].key)
	var stat_names := {"stress": "压力", "brain": "脑力", "mood": "心情", "stamina": "体力", "efficiency": "效率"}
	var gaps: Array = []
	if req.get("subjects") is Array:
		for r in req.subjects:
			gaps.append("%s需 %s 级（当前 %s 级）" % [BoardCellScript.subject_name(str(r.subject)), lvk.call(int(r.get("levelIdx", 0))), lvk.call(int(know_idx.get(str(r.subject), 0)))])
	if req.get("subjectsOne") is Array and not (req.subjectsOne as Array).is_empty():
		var any_ok := false
		var alts: Array = []
		for r in req.subjectsOne:
			alts.append("%s %s 级" % ["任一科" if str(r.subject) == "any" else BoardCellScript.subject_name(str(r.subject)), lvk.call(int(r.get("levelIdx", 0)))])
			if str(r.subject) == "any":
				for sid in Game.F.SUBJECT_IDS:
					if int(know_idx.get(str(sid), 0)) >= int(r.get("levelIdx", 0)):
						any_ok = true
			elif int(know_idx.get(str(r.subject), 0)) >= int(r.get("levelIdx", 0)):
				any_ok = true
		if not any_ok:
			gaps.append("需 " + " 或 ".join(alts))
	if req.get("subjectsCount") is Dictionary:
		var sc: Dictionary = req.subjectsCount
		var n := 0
		for sid in Game.F.SUBJECT_IDS:
			if int(know_idx.get(str(sid), 0)) >= int(sc.get("levelIdx", 0)):
				n += 1
		if n < int(sc.get("count", 1)):
			gaps.append("需 %s 科达 %s 级（当前 %d 科）" % [str(int(sc.get("count", 1))), lvk.call(int(sc.get("levelIdx", 0))), n])
	var stats: Dictionary = st.get("stats") if st.get("stats") is Dictionary else {}
	if req.get("thinking") != null and float(st.get("thinking", 0.0)) < float(req.thinking):
		gaps.append("思考需 ≥%s（当前 %s）" % [_n1(req.thinking), _n1(st.get("thinking", 0.0))])
	if req.get("stats") is Dictionary:
		for k in req.stats:
			if float(stats.get(k, 0.0)) < float(req.stats[k]):
				gaps.append("%s需 ≥%s（当前 %s）" % [str(stat_names.get(str(k), str(k))), _n1(req.stats[k]), _n1(stats.get(k, 0.0))])
	if req.get("statsAny") is Array:
		var any2 := false
		var alts2: Array = []
		for cond in req.statsAny:
			var ok := true
			var names2: Array = []
			for k in cond:
				names2.append("%s ≥%s" % [str(stat_names.get(str(k), str(k))), _n1(cond[k])])
				if float(stats.get(k, 0.0)) < float(cond[k]):
					ok = false
			alts2.append("、".join(names2))
			if ok:
				any2 = true
		if not any2:
			gaps.append("需 " + " 或 ".join(alts2))
	if req.get("hobby") and (st.get("hobbies", []) as Array).is_empty():
		gaps.append("需已觉醒爱好")
	return "；".join(gaps)


func _school_refresh(layer: Control) -> void:
	var list: VBoxContainer = layer.get_meta("list")
	for c in list.get_children():
		c.queue_free()
	var opts: Array = Game.school_options()
	layer.set_meta("pick", null)
	var confirm_btn: Button = layer.get_meta("confirm")
	confirm_btn.disabled = true
	confirm_btn.text = "确认报考 →"
	for o in opts:
		# V13 批 4 T4.1 选校卡片化:6 档高中卡(入学门槛/校风/可得物品,数据驱动渲染)
		list.add_child(_school_card(layer, o, confirm_btn))


## 选校卡(T4.1,2026-12-31):单校卡面 = 档位头行(icon/校名/档位星/达标 tag)
## + 入学门槛行(总分线 + tiers.json req 可读缺口) + 校风行(feature + bonus 可读)
## + 可得物品行(tiers.json gives) + 报考按钮。
## 数据源 = engine school_options 输出(零引擎改动);交互契约保留:
## 报考/🛟 保底报考按钮文字、layer pick/confirm meta、确认报考流转不变
## (verify_secondary_ui._school_bail 与旧链依赖)。
func _school_card(layer: Control, o: Dictionary, confirm_btn: Button) -> Control:
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("fffdf6")
	sb.set_corner_radius_all(12)
	sb.set_border_width_all(2)
	sb.border_color = Color("ddd3bd")
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", sb)
	card.set_meta("idle_border", sb.border_color)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	card.add_child(vb)
	var bailed: bool = bool(o.get("bailed", false))   # B26：中考补考保底徽章镜像
	var bail_txt: String = "🛟 保底录取 · " if bailed else ""
	# 头行:icon + 校名 + 档位星 + 达标 tag(文案沿 UI 审计 2026-12-29 旧串)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)
	_label(head, str(o.get("icon", "🏫")), 20)
	_label(head, "%s%s" % [bail_txt, str(o.get("name", ""))], 17, C_INK)
	_label(head, "★".repeat(clampi(int(o.get("rank", 1)), 1, 4)), 12, C_GOLD_TX)
	var tag_spacer := Control.new()
	tag_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tag_spacer)
	# 修（UI 审计 2026-12-29）：达标/未达标签按真实原因分流（见 _school_req_text）
	var tag := ""
	var col := C_INK
	if o.eligible:
		tag = "✓ 达标（需 %d 分 / 总分 %d）" % [int(o.need), int(o.total)]
		col = C_GREEN
	elif not bool(o.get("meetScore", false)):
		tag = "✗ 总分未达（需 %d 分 / 当前 %d）" % [int(o.need), int(o.total)]
		col = C_RED
	else:
		# 分数过线但门槛未达:tag 只报状态,缺口细节归入学门槛行(避免同卡双行重复展开)
		tag = "✗ 分数已过线（%d ≥ %d），门槛未达 ↓" % [int(o.total), int(o.need)]
		col = Color("b5561f")
	var tag_lbl := _label(head, tag, 13, col)
	tag_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	# 入学门槛行:总分线 + 单科/属性缺口(未达标才展开缺口;达标行只留线位)
	var gate_parts: Array = ["总分需 %d 分（当前 %d）" % [int(o.need), int(o.total)]]
	if not o.eligible:
		var why2 := _school_req_text(o)
		gate_parts.append(why2 if why2 != "" else "单科/属性条件未达")
	var gate := _label(vb, "🎓 入学门槛：" + "；".join(gate_parts), 12, Color("655745"))
	gate.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# 校风行:feature + bonus 可读串
	var bonus: Dictionary = o.get("bonus") if o.get("bonus") is Dictionary else {}
	var feat := _label(vb, "🌿 校风：%s%s" % [str(o.get("feature", "")), _bonus_readable(bonus)], 12, Color("4b463c"))
	feat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# 可得物品行:tiers.json gives(物品名直列)——V14 批5 图标化(报告#21④:名称反查 ITEMS/BAG_EQUIPS 的 icon,缺名回退 📦)
	var gives: Array = o.get("gives") if o.get("gives") is Array else []
	var gi_map := {}
	for iid in Game.F.ITEMS.keys():
		var idef: Dictionary = Game.F.ITEMS[iid]
		var inm := str(idef.get("name", ""))
		if inm != "":
			gi_map[inm] = str(idef.get("icon", "📦"))
	for eid in Game.F.BAG_EQUIPS.keys():
		var edef: Dictionary = Game.F.BAG_EQUIPS[eid]
		var enm := str(edef.get("name", ""))
		if enm != "" and not gi_map.has(enm):
			gi_map[enm] = str(edef.get("icon", "📦"))
	var give_names: Array = []
	for g in gives:
		var gn := str(g)
		give_names.append("%s %s" % [str(gi_map.get(gn, "📦")), gn])
	var gives_lbl := _label(vb, "🎒 可得物品：%s" % ("、".join(give_names) if not give_names.is_empty() else "—"), 12, Color("655745"))
	gives_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# 报考按钮(右对齐;文字契约不变:报考 / 🛟 保底报考)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	vb.add_child(foot)
	var btn_t: String = "🛟 保底报考" if bailed else "报考"
	var btn := _button(foot, btn_t, 12, C_NAVY, Color("f7f2e6"))
	btn.disabled = not o.eligible
	btn.pressed.connect(func():
		layer.set_meta("pick", o.id)
		confirm_btn.disabled = false
		confirm_btn.text = "确认报考：%s →" % str(o.name)
		_school_mark_pick(layer, card))
	return card


## 选校卡选中态:当前卡红框,其余回落 idle 边框
func _school_mark_pick(layer: Control, picked: Control) -> void:
	var list: VBoxContainer = layer.get_meta("list")
	for c in list.get_children():
		if c is PanelContainer and c.get_meta("idle_border", null) != null:
			(c.get_theme_stylebox("panel") as StyleBoxFlat).border_color = c.get_meta("idle_border")
	if picked.get_meta("idle_border", null) != null:
		(picked.get_theme_stylebox("panel") as StyleBoxFlat).border_color = C_RED

# ---- 选科页（高二 trackChoose） ----
## B24-C 镜像：科目 id → 中文名（预览行用）
const TRACK_SUBJ_NAMES := {"physics": "物理", "history": "历史", "chemistry": "化学", "politics": "政治", "biology": "生物", "geography": "地理"}

func _build_track(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = C_INK
	# P1-4 修复：v14 密度批改「内容垂直居中+CTA 沉底」时压掉了内容区边距（StyleBoxFlat 零 content_margin）
	# ——标题图标/副标/当前组合行首字被卡片左缘裁切，补回四向边距
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 24
	sb.content_margin_bottom = 20
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)
	var pad_top := Control.new()   # v6：内容垂直居中 + CTA 沉底
	pad_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(pad_top)
	_label(vb, "🧭 高二选科 · 3+1+2", 22)
	_label(vb, "物/史二选一（首选）+ 再选两门；影响课表与高考计分；高二内可改 1 次（20 积分）", 12, C_GRAY)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN   # 审计：原 SHRINK_CENTER——标题/副标/预览行左对齐而按钮居中，同卡混排
	vb.add_child(grid)
	var icons := {"physics": "🧲 物理", "history": "🏛️ 历史", "chemistry": "⚗️ 化学", "politics": "⚖️ 政治", "biology": "🧬 生物", "geography": "🗺️ 地理"}
	var sel_store: Array = []
	layer.set_meta("sel", sel_store)
	for sid in ["physics", "history", "chemistry", "politics", "biology", "geography"]:
		var btn := _button(grid, str(icons[sid]), 15, Color("e7edf6"), C_INK)
		btn.name = sid
		btn.toggle_mode = true
		btn.pressed.connect(func():
			if btn.button_pressed:
				sel_store.append(sid)
			else:
				sel_store.erase(sid)
			_refresh_track_btns(layer))
	layer.set_meta("grid", grid)
	# B24-C 镜像（web renderTrackPicker track-preview）：当前组合（n/3）+ valid 时列高考科目
	var prev1 := _label(vb, "", 13, C_INK)
	var prev2 := _label(vb, "", 13, C_GREEN)
	prev2.visible = false
	layer.set_meta("prev1", prev1)
	layer.set_meta("prev2", prev2)
	var pad_mid := Control.new()
	pad_mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(pad_mid)
	var confirm_btn := _button(vb, "确认选科 →", 15, C_RED, Color("fffdf8"))
	confirm_btn.pressed.connect(func():
		var r: Dictionary = Game.set_track((layer.get_meta("sel") as Array).duplicate())
		if r.ok:
			layer.visible = false
			Game.stage_event.emit("选科完成", "item")
		else:
			Game.stage_event.emit(str(r.get("error")), "bad"))
	layer.set_meta("confirm", confirm_btn)
	var cancel := _button(vb, "保留原组合", 14, C_DIM_FG, C_INK)
	cancel.hide()
	cancel.pressed.connect(layer.hide)
	layer.set_meta("cancel", cancel)
	_refresh_track_btns(layer)


func _open_track_change() -> void:
	var layer := $TrackLayer
	layer.set_meta("change_mode", true)
	var sel: Array = layer.get_meta("sel")
	sel.assign(Game.state.get("track", []))
	for b in layer.get_meta("grid").get_children():
		b.set_pressed_no_signal(sel.has(str(b.name)))
	_refresh_track_btns(layer)
	layer.show()


func _refresh_track_btns(layer: Control) -> void:
	var sel: Array = layer.get_meta("sel")
	var confirm_btn: Button = layer.get_meta("confirm")
	var changing: bool = layer.get_meta("change_mode", false)
	(layer.get_meta("cancel") as Button).visible = changing
	var first_ok: bool = sel.has("physics") != sel.has("history")
	var valid: bool = first_ok and bool(Game.F.validate_track(sel).get("ok"))
	for b in layer.get_meta("grid").get_children():
		var sid := str(b.name)
		b.disabled = not sel.has(sid) and (sel.size() >= 3 or (sid == "physics" and sel.has("history")) or (sid == "history" and sel.has("physics")))
	var unchanged: bool = changing and sel.size() == 3 and sel.all(func(s): return Game.state.get("track", []).has(s))
	confirm_btn.disabled = not valid or unchanged
	confirm_btn.text = ("确认调整（20 积分）→" if changing else "确认选科 →") if valid else "已选 %d/3（物理与历史二选一）" % sel.size()
	# B24-C 镜像：预览行——当前组合（n/3）<names>（✓ 可确认）；valid 时第二行列「高考科目」全 6 门
	var parts: Array = []
	for s in sel:
		parts.append(str(TRACK_SUBJ_NAMES.get(str(s), str(s))))
	var prev1: Label = layer.get_meta("prev1")
	prev1.text = "当前组合（%d/3）：%s%s" % [sel.size(), " + ".join(parts) if not parts.is_empty() else "未选", " ✓ 可确认" if valid else ""]
	var prev2: Label = layer.get_meta("prev2")
	prev2.visible = valid
	if valid:
		prev2.text = "高考科目：语文 + 数学 + 英语 + " + " + ".join(parts)

# ---- 结局页（R7 对齐 web renderEndingPage：art 场景 / 六行统计 / 知识 chips / 毒舌台词 / 历世） ----
const ART_MAP := {
	"school_gate": "🏫", "sunshine": "☀️", "figure": "🧑‍🎓", "sys_bubble": "🤖",
	"arrow_up": "📈", "classroom": "🪟", "sunset": "🌇", "easel": "🎨", "field": "⚽",
	"plane": "✈️", "globe": "🌏", "office": "🏢", "trees": "🌳", "desk": "🖥️",
	"hell_gate": "👺", "dark": "🌑", "judge": "⚖️", "book": "📜", "gold_light": "✨",
}

func _scroll_column(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	parent.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)
	return content


func _build_ending(layer: Control) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.03, 0.9)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var card := PanelContainer.new()
	card.position = Vector2(190, 24)
	card.size = Vector2(900, 672)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = C_GOLD
	sb.set_content_margin_all(30)   # 修（UI 审计 2026-12-29）：此前零内边距，正文贴着卡片左边框
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	card.add_child(vb)
	var icon_title := UiKit.title_label(vb, "", 30)
	var overview := _label(vb, "", 18, Color("79551d"))
	overview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var gallery_hint := _label(vb, "", 13, C_NAVY)
	gallery_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layer.set_meta("gallery_hint", gallery_hint)
	var assessment := _label(vb, "", 15, C_INK)
	assessment.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layer.set_meta("assessment", assessment)
	vb.add_child(HSeparator.new())
	var content := _scroll_column(vb)
	var breakdown := _button(content, "成长总评 ▸", 14, C_PAPER, C_INK)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 6)
	details.hide()
	content.add_child(details)
	breakdown.pressed.connect(func(): details.visible = not details.visible)
	layer.set_meta("assessment_button", breakdown)
	layer.set_meta("assessment_details", details)
	# V13 批 4 T4.2 尾声三段卡:①结局卡面简图(情绪色框) ②methodBeat 文字拍 ③前世对照行
	# 数据源 = EndingCardMap 映射(art_prod/endings 13 张 16:9)+引擎 epilogue_beats();
	# 缺图/数据缺 → 各段隐藏,emoji 旧链(art 行)保留,不因缺图断流程
	var card_frame := PanelContainer.new()
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color("241f18")
	card_sb.set_corner_radius_all(10)
	card_sb.set_border_width_all(3)
	card_sb.border_color = C_GOLD
	card_sb.content_margin_left = 5
	card_sb.content_margin_right = 5
	card_sb.content_margin_top = 5
	card_sb.content_margin_bottom = 5
	card_frame.add_theme_stylebox_override("panel", card_sb)
	var art_rect := TextureRect.new()
	art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art_rect.custom_minimum_size = Vector2(0, 170)
	card_frame.add_child(art_rect)
	content.add_child(card_frame)
	var method_lbl := _label(content, "", 15, C_INK)
	method_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var echo_lbl := _label(content, "", 14, C_NAVY)
	echo_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var cond_lbl := _label(content, "", 14, Color("655745"))
	cond_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var art_lbl := _label(content, "", 24)
	art_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var body := _label(content, "", 16)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_constant_override("line_spacing", 4)
	var sys_lbl := _label(content, "", 15, C_RED)
	sys_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var past_lbl := _label(content, "", 15, C_NAVY)
	past_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(HSeparator.new())
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 4)
	content.add_child(grid)
	var stat_lbls: Array = []
	for i in range(5):
		stat_lbls.append(_label(grid, "", 14, Color("4b463c")))
	var know_lbl := _label(content, "", 14, C_NAVY)
	know_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var hist_lbl := _label(content, "", 14, Color("655745"))
	hist_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(HSeparator.new())
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	vb.add_child(actions)
	var retrain := _button(actions, "保留资格，再练一轮", 15, C_PAPER, C_INK)
	retrain.pressed.connect(_epilogue_start)
	layer.set_meta("retrain", retrain)
	var gallery_btn := _button(actions, "打开结局图鉴", 15, C_NAVY, Color("f7f2e6"))
	gallery_btn.pressed.connect(func():
		Game.open_gallery_on_title = true
		Game.requested_gallery_ending = str(layer.get_meta("gallery_target", ""))
		get_tree().change_scene_to_file("res://scenes/title.tscn"))
	layer.set_meta("gallery_btn", gallery_btn)
	var back := _button(actions, "返回标题", 15, C_PAPER, C_INK)
	back.pressed.connect(_on_certificate_back)
	layer.set_meta("back", back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)
	var next_btn := _button(actions, "开始下一轮训练 →", 16, C_RED, UiKit.C_CARD)
	next_btn.pressed.connect(_on_ending_primary)
	layer.set_meta("next", next_btn)
	layer.set_meta("overview", overview)
	layer.set_meta("body_scroll", content.get_parent())
	layer.set_meta("icon_title", icon_title)
	layer.set_meta("card_frame", card_frame)
	layer.set_meta("art_rect", art_rect)
	layer.set_meta("method_lbl", method_lbl)
	layer.set_meta("echo_lbl", echo_lbl)
	layer.set_meta("cond", cond_lbl)
	layer.set_meta("art", art_lbl)
	layer.set_meta("body", body)
	layer.set_meta("sys", sys_lbl)
	layer.set_meta("past", past_lbl)
	layer.set_meta("stats", stat_lbls)
	layer.set_meta("know", know_lbl)
	layer.set_meta("hist", hist_lbl)


func _subj_name(s: String) -> String:
	var sub: Dictionary = Game.F.SUBJECTS.get(s, {})
	return str(sub.get("name", s)) if not sub.is_empty() else s


const TrainingEpilogues := preload("res://scripts/ui/training_epilogues.gd")

var _viewing_certificate := false
var _showing_certificate := false
var _ceremony_done := false
var _reincarnation_film := false
var _ending_film: Array = []
var _ep_closing := false


func _ending_breakdown(layer: Control, data: Dictionary) -> void:
	var btn: Button = layer.get_meta("assessment_button")
	var details: VBoxContainer = layer.get_meta("assessment_details")
	btn.visible = not data.is_empty()
	details.hide()
	for child in details.get_children():
		details.remove_child(child)
		child.queue_free()
	if data.is_empty():
		return
	btn.text = "成长总评 %d/100 · 查看五项评分与终局插曲" % int(data.get("score", 0))
	var names := {}
	for axis in data.get("rows", []):
		names[axis.id] = axis.name
		var row := HBoxContainer.new()
		details.add_child(row)
		var name_lbl := _label(row, "%s（权重 %d%%）" % [axis.name, axis.weight], 13, C_INK)
		name_lbl.custom_minimum_size.x = 165.0
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.value = float(axis.score)
		row.add_child(bar)
		var score_lbl := _label(row, "%d/100" % int(axis.score), 13, C_NAVY)
		score_lbl.custom_minimum_size.x = 64.0
		score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label(details, "终局插曲 · 已计入上方分项，不改录取或轮回资格", 13, C_GOLD_TX)
	for moment in data.get("moments", []):
		_label(details, "%s：%s %+d" % [moment.title, names.get(moment.axis, ""), int(moment.delta)], 13, C_INK)


func _ending_refresh(layer: Control, certificate_view: bool = false) -> void:
	var cert: Dictionary = Game.training_certificate()
	var e: Dictionary = cert.get("ending", {}) if certificate_view else Game.last_ending()
	if e.is_empty():
		return
	var endings_list: Array = Game.meta.get("endings") if Game.meta.get("endings") is Array else []
	var story := TrainingEpilogues.select(e, e.get("voluntaryRetrain", false) == true)
	var round_no := int(e.get("trainingRound", cert.get("round", 1) if certificate_view else endings_list.size()))
	(layer.get_meta("icon_title") as Label).text = str(story.title) + " · 第 %d 轮" % round_no
	(layer.get_meta("overview") as Label).text = "人生评分 %d/100　｜　录取：%s" % [int(e.lifeScore), str(e.uniName)]
	var archive: Dictionary = Game.F.ending_archive(Game.meta)
	var ultimate: bool = e.get("ultimateUnlocked") == true
	layer.set_meta("gallery_target", Game.F.ULTIMATE_ENDING if ultimate else str(e.id))
	(layer.get_meta("gallery_btn") as Button).text = "🔑 阅读终极尾声" if ultimate else "打开结局图鉴"
	var gallery_hint: Label = layer.get_meta("gallery_hint")
	gallery_hint.text = "结局图鉴 %d/%d　·　核心 %d/%d" % [archive.size(), Game.F.ENDINGS.size(), Game.F.core_ending_count(archive), Game.F.CORE_ENDINGS.size()]
	if ultimate:
		gallery_hint.text += "　·　已解锁「真·重活一次」"
	_ending_breakdown(layer, e.get("finalAssessment", {}))
	var qualified: bool = Game.training_passed(e)
	var assessed := _training_assessment(e, qualified, cert)
	var assessment: Label = layer.get_meta("assessment")
	assessment.text = assessed
	assessment.add_theme_color_override("font_color", Color("285c46") if qualified else C_RED)
	var next_btn: Button = layer.get_meta("next")
	next_btn.visible = not certificate_view or not _ceremony_done
	next_btn.text = ("重看轮回尾声" if cert.get("claimed", false) else "领取轮回许可") if qualified else "开始下一轮训练 →"
	if certificate_view and cert.get("claimed", false):
		if not cert.get("ceremonySeen", false):
			next_btn.text = "继续轮回尾声"
		elif not _ceremony_done:
			assessment.text = "已获轮回许可　｜　可重看正式轮回尾声"
	if qualified and not certificate_view and cert.get("claimed", false):
		next_btn.text = "查看轮回许可"
	(layer.get_meta("retrain") as Button).visible = qualified and not certificate_view
	var back: Button = layer.get_meta("back")
	back.visible = certificate_view
	back.text = "返回标题" if _viewing_certificate or _ceremony_done else "返回本轮报告"
	(layer.get_meta("cond") as Label).text = "原结局档案：%s" % str(e.get("name", ""))
	(layer.get_meta("body_scroll") as ScrollContainer).scroll_vertical = 0
	# V13 批 4 尾声三段卡接线:卡面(情绪色框)+methodBeat+前世对照。
	# 回退链:卡面缺图 → 卡框整块隐藏,emoji 旧链(下方 art 行)保留;文字拍数据缺 → 单独隐藏。
	# 轮回许可查看(certificate_view)显示的是历史合格世,与 lastEnding 可能不同世——
	# 文字拍数据源引擎 epilogue_beats() 只读 lastEnding,为免错世文案,此视图只挂卡面简图。
	var eid := str(e.get("art_group", e.get("id", "")))
	var card_frame: PanelContainer = layer.get_meta("card_frame")
	var art_rect: TextureRect = layer.get_meta("art_rect")
	var method_lbl: Label = layer.get_meta("method_lbl")
	var echo_lbl: Label = layer.get_meta("echo_lbl")
	var mood := EndingCardMapScript.mood_color(eid)
	(card_frame.get_theme_stylebox("panel") as StyleBoxFlat).border_color = mood
	var tex := EndingCardMapScript.ending_card_texture(eid)
	art_rect.texture = tex
	card_frame.visible = tex != null
	var beats: Array = Game.epilogue_beats()
	# 引擎契约(B37 起):epilogue 4 拍 + methodBeat 插第 4 位 + 现世回响末拍 = 6 拍
	var beats_ok: bool = beats.size() >= 6 and not certificate_view
	method_lbl.visible = beats_ok
	echo_lbl.visible = beats_ok
	if beats_ok:
		method_lbl.text = "✦ " + str(beats[3])
		echo_lbl.text = str(beats[beats.size() - 1])
		method_lbl.add_theme_color_override("font_color", mood.darkened(0.35))
	# art 场景行（web ART_MAP 同款 emoji 表）
	var art_arr: Array = e.art if e.art is Array else []
	var art_parts: Array = []
	for a in art_arr:
		art_parts.append(str(ART_MAP.get(str(a), "✨")))
	(layer.get_meta("art") as Label).text = "  ".join(art_parts)
	(layer.get_meta("body") as Label).text = "高考结束后，转盘没有再转。\n判官说：‘考卷交了，人生还没交卷。活着不是每次都选对，是选了以后，肯为它负责。’\n判官把卷宗翻过一页。再往下看，是你后来的人生。\n\n%s" % str(story.text)
	# 毒舌行：渲染实际台词（对齐 web F.sysLine(e.sysLine, Math.random)），非原始 key
	(layer.get_meta("sys") as Label).text = "判官：%s" % ("恭喜。这轮合格。想去轮回，或者想再试一条路，都由你。" if qualified else "这轮卷宗留档。下次，先补评审没过的那一项。")
	(layer.get_meta("past") as Label).text = ""
	# 人生评分已在卷宗页首，其余统计收进正文。
	var track_arr: Array = e.track if e.track is Array else []
	var track_txt := "—"
	if not track_arr.is_empty():
		var tnames: Array = []
		for s in track_arr:
			tnames.append(_subj_name(str(s)))
		track_txt = "+".join(tnames)
	var stat_lines: Array = [
		"学力 %d" % int(e.academic),
		"习惯 %d 项" % int(e.habitN),
		"选科 %s" % track_txt,
		"负面残留 %d 项" % int(e.negN),
		"距满分 %d 分" % int(e.nextGap),
	]
	var stat_lbls: Array = layer.get_meta("stats")
	for i in range(stat_lines.size()):
		(stat_lbls[i] as Label).text = str(stat_lines[i])
	# 知识 chips：exp>0 →「语 B+」（subject 首字 + 等级 key，对齐 web ending-know）
	var know: Array = e.knowledge if e.knowledge is Array else []
	var know_parts: Array = []
	for k in know:
		if k is Dictionary and float(k.get("exp", 0)) > 0:
			var kidx := int(float(k.get("idx", 0)))
			var lvl: Dictionary = Game.F.LEVELS[kidx] if kidx >= 0 and kidx < Game.F.LEVELS.size() else {}
			know_parts.append("%s %s" % [_subj_name(str(k.get("subject", ""))).substr(0, 1), str(lvl.get("key", ""))])
	(layer.get_meta("know") as Label).text = ("知识：" + "  ".join(know_parts)) if not know_parts.is_empty() else ""
	# 历世 chips（对齐 web ending-history：第 N 世 · name · score 分）
	var hist_parts: Array = []
	for h in endings_list.slice(-6):
		hist_parts.append("第 %d 轮 · %s · %d 分" % [int(float(h.get("life", 1))), str(h.get("name", "")), int(float(h.get("score", 0)))])
	(layer.get_meta("hist") as Label).text = ("训练记录：\n" + "\n".join(hist_parts)) if not hist_parts.is_empty() else ""


func _training_assessment(e: Dictionary, qualified: bool, cert: Dictionary) -> String:
	if _ceremony_done:
		return "正式轮回 · 培训结业"
	var score := int(e.get("lifeScore", 0))
	var condition := str(e.get("mindset", ""))
	var wellbeing := "健康" if condition == "healthy" else ("透支" if condition == "burnout" else "非透支")
	var verdict := "结业合格" if qualified else "本轮需返训"
	if not qualified and not cert.is_empty():
		verdict += "（已有轮回资格仍有效）"
	return "%s　｜　评分 %d / 门槛 %d　｜　身心：%s" % [verdict, score, Game.TRAINING_PASS_SCORE, wellbeing]


func _on_ending_primary() -> void:
	if _showing_certificate:
		_start_reincarnation_film()
	elif Game.training_passed(Game.last_ending()):
		_show_certificate()
		if not Game.training_certificate().get("claimed", false):
			_start_reincarnation_film()
	else:
		_epilogue_start()


func _show_certificate() -> void:
	_showing_certificate = true
	_ending_refresh($EndingLayer, true)
	$EndingLayer.show()


func _on_certificate_back() -> void:
	if _viewing_certificate or _ceremony_done:
		_return_to_title()
	else:
		_showing_certificate = false
		_ending_refresh($EndingLayer)

const TRAINING_PROLOGUE_LINES := {
	"hell": {4: "判官提笔批了两个字：返训。‘先去练一遍。模拟里的一辈子，你可以重来。’", 5: "‘什么时候真能轮回？等你交得出一份合格的人生卷宗。’"},
	"bind": {2: "‘高考结束后，我会给你看后来的人生。录取通知书不是结业证。’", 3: "‘人生评分至少 %d 分，且没有透支，才有资格正式轮回。没通过，可以再练。’"},
	"wake": {3: "你攥了攥拳。不是重生，是模拟训练已经开始了。"},
}


func _training_prologue_line(act_id: String, beat_index: int, original: String) -> String:
	var line := str(TRAINING_PROLOGUE_LINES.get(act_id, {}).get(beat_index, original))
	return line % Game.TRAINING_PASS_SCORE if act_id == "bind" and beat_index == 3 else line


func _return_to_title() -> void:
	get_tree().change_scene_to_file("res://scenes/title.tscn")


# ---- R7 epilogue 尾声幕（结局确认 → 判官合卷 → 下一世预告；纯表现层零 rng） ----
var _ep_idx := 0
var _ep_tween: Tween = null


func _build_epilogue(layer: Control) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.035, 0.03, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bg)
	# 本世高光回放行（三件，渲染层从 ending 已有字段拼）
	var hl := _label(layer, "", 12, Color("8a7d63"))
	hl.position = Vector2(240, 288)
	hl.custom_minimum_size = Vector2(800, 0)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 中央 beat 文字（15px 居中，maxwidth 800 ≈ web 640 文字区）
	var beat := _label(layer, "", 15, Color("f7f2e6"))
	beat.position = Vector2(240, 320)
	beat.custom_minimum_size = Vector2(800, 0)
	beat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	beat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 底部提示 + 右上「跳过 »」
	var tip := _label(layer, "点击快进 · Esc 跳过", 14, C_DIM_FG)
	tip.position = Vector2(520, 672)
	var skip_btn := _button(layer, "跳过 »", 12, Color("2a251d"), Color("f7f2e6"))
	skip_btn.position = Vector2(1170, 14)
	skip_btn.pressed.connect(func(): _epilogue_end())
	# 点击层任意处：快速过（直接跳到末拍）
	layer.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_epilogue_tap())
	layer.set_meta("hl", hl)
	layer.set_meta("beat", beat)


# ---- V11 R11-3 选择事件卡（一模卡；两选项确定性 fx） ----
func _overlay_stack(layer: Control) -> VBoxContainer:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.035, 0.03, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	# V13 修复批（视觉审计 V5）：冲动卡/联动选择/KeepLayer 卡居中化（原固定锚位）。高度保 604：
	# 首版自适应 360 保底曾把 KeepLayer 长菜单的「不选免修」挤出可视区——真人要点滚动、验收脚本
	# 坐标点击直接落空（training 链 retrain 断言挂），已回退固定高度；自适应高度收空白的做法待
	# 重做（clamp(内容 min 高, 360, 604) 于各 show() 填充后拟合），登记交接文档。
	var center := CenterContainer.new()
	center.name = "CardCenter"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(center)
	var card := UiKit.panel(center, "Card", Vector2.ZERO, Vector2.ZERO, "ink")
	card.custom_minimum_size = Vector2(720, 604)
	var style := card.get_theme_stylebox("panel") as StyleBoxFlat
	style.set_content_margin_all(26)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	card.add_child(stack)
	layer.set_meta("card", card)   # V15 P0:高度自适应用(_fit_modal_height;短弹层收空白,审计 V5 重做)
	layer.set_meta("stack", stack)
	return stack


## V15 P0(审计 V5「弹层下半 60% 空白」重做·收窄版):短弹层(选择/冲动)卡片高度按内容自适应——
## 固定 604 在冲动层≈65% 空白。只在本函数调用点覆盖的层用(ChoiceLayer/ImpulseLayer);
## KeepLayer/ExamReview 长菜单维持固定 604(自适应曾把「不选免修」挤出视区的回归教训,见 _overlay_stack 注释)。
func _fit_modal_height(layer: Control) -> void:
	if not (layer.has_meta("card") and layer.has_meta("menu")):
		return
	var card: Control = layer.get_meta("card")
	var menu_c: Control = layer.get_meta("menu")
	if menu_c == null or menu_c.get_parent() == null:
		return
	var content_vb := menu_c.get_parent()   # _scroll_column 的内容 VBox(menu HBox 的父)
	var need := float(content_vb.get_combined_minimum_size().y) + 96.0   # 标题行+内外边距
	card.custom_minimum_size.y = clampf(need, 330.0, 604.0)


func _build_choice_layer(layer: Control) -> void:
	var stack := _overlay_stack(layer)
	var title := UiKit.title_label(stack, "", 24, C_FG_LIGHT)
	var menu := _scroll_column(stack)
	var tip := _label(menu, "", 16, C_DIM_FG)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 12)
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_child(options)
	layer.set_meta("menu", options)
	layer.set_meta("title", title)
	layer.set_meta("tip", tip)


# ---- V14 T2 错题复盘层（考试日结算后弹：错题一句错因+应得分；点行展开完整公式；答对折叠「稳了」组）----
func _build_exam_review(layer: Control) -> void:
	var stack := _overlay_stack(layer)
	var title := UiKit.title_label(stack, "📝 错题复盘", 24, C_FG_LIGHT)
	var menu := _scroll_column(stack)
	layer.set_meta("menu", menu)
	layer.set_meta("title", title)
	var tip := _label(menu, "今天这套卷子，错题都在这里。点每一题可展开完整公式。", 14, C_DIM_FG)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layer.set_meta("tip", tip)
	var close_btn := _button(stack, "合上错题本", 14, C_BTN_DARK, C_FG_LIGHT)
	close_btn.pressed.connect(func(): layer.hide())


## 结算后接线：考试日且 phase 仍为 exam（未收口）→ 填充并弹出错题复盘层
func _exam_review_show() -> void:
	var layer := get_node_or_null("ExamReviewLayer") as Control
	if layer == null:
		return
	var summary: Dictionary = Game.state.get("lastSummary") if Game.state.get("lastSummary") is Dictionary else {}
	var answers: Array = summary.get("answers") if summary.get("answers") is Array else []
	if answers.is_empty():
		return   # 非考试结算或无题面：不弹
	var menu: Control = layer.get_meta("menu")
	for c in menu.get_children():
		c.queue_free()
	(layer.get_meta("title") as Label).text = "📝 错题复盘 · 第 %s 场" % str(int(Game.state.get("round", 0)))
	var wrong: Array = []
	var solved_ok: Array = []
	for a in answers:
		var ad: Dictionary = a
		if bool(ad.get("skip")):
			wrong.append(ad)
		elif bool(ad.get("solved")) and bool(ad.get("confirmOk")):
			solved_ok.append(ad)
		else:
			wrong.append(ad)
	var F = Game.F
	# 错题组（默认展开就是它——重点前置）
	if wrong.is_empty():
		_label(menu, "全对！这页没有要抄的题。", 15, C_GREEN)
	else:
		var head := _label(menu, "❌ 错题（%d）——先看错因，再看公式" % wrong.size(), 15, C_RED)
		head.add_theme_font_size_override("font_size", 15)
		for a in wrong:
			_review_row(menu, a, F, true)
	# 「稳了」组（答对已确认——折叠）
	if not solved_ok.is_empty():
		var folded := VBoxContainer.new()
		menu.add_child(folded)
		var fhead := _button(folded, "✓ 稳了（%d）▸ 点开看" % solved_ok.size(), 13, Color("e8f0e4"), C_INK)
		var fbody := VBoxContainer.new()
		fbody.visible = false
		folded.add_child(fbody)
		fhead.pressed.connect(func():
			fbody.visible = not fbody.visible
			fhead.text = "✓ 稳了（%d）▴ 收起" % solved_ok.size() if fbody.visible else "✓ 稳了（%d）▸ 点开看" % solved_ok.size())
		for a in solved_ok:
			_review_row(fbody, a, F, false)
	layer.show()


## 单题行：主行「科目·题型：错因一句 + 应得 X 分」，点开展开完整公式（answer.detail）
func _review_row(parent: Control, a: Dictionary, F, is_wrong: bool) -> void:
	var q: Dictionary = a.get("q") if a.get("q") is Dictionary else {}
	var sub_id := str(a.get("subject", ""))
	var sub_name: String = str(F.SUBJECTS.get(sub_id, {}).get("name", sub_id)) if str(F.SUBJECTS.get(sub_id, {}).get("name", "")) != "" else sub_id
	var q_name := str(q.get("name", "?"))
	var gain_i := int(round(float(a.get("gain", 0.0))))
	var raw_i := int(round(float(a.get("raw", 0.0))))
	# 错因一句（V14 T2：从结构化字段推断，不新造引擎字段）
	var cause := ""
	if bool(a.get("skip")):
		cause = "跳过没做"
	elif not bool(a.get("solved")):
		cause = "没答完（草稿分）"
	elif not bool(a.get("confirmOk")):
		cause = "做完了但做错了"
	elif bool(a.get("nervous")):
		cause = "太紧张，确认度被动摇"
	else:
		cause = "方法/邻接加成没吃满"
	var row := VBoxContainer.new()
	parent.add_child(row)
	var btn := _button(row, "%s·%s：%s，应得 %d 分（这题本可拿 %d 分）" % [sub_name, q_name, cause, gain_i, raw_i], 14,
		Color("f6e8e4") if is_wrong else Color("f0f0e8"), C_RED if is_wrong else C_INK)
	btn.clip_text = true
	var detail_lbl := _label(row, str(a.get("detail", "")), 12, C_GRAY)
	detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_lbl.visible = false
	btn.pressed.connect(func():
		detail_lbl.visible = not detail_lbl.visible)


func _choice_show() -> void:
	var ev: Dictionary = Game.ui_flags.get("choice_pending") if Game.ui_flags.get("choice_pending") is Dictionary else {}
	if ev.is_empty():
		return
	var layer := $ChoiceLayer
	(layer.get_meta("title") as Label).text = str(ev.get("title", ""))
	var tip := str(ev.get("text", ""))
	var summary = Game.state.get("lastSummary")
	var is_day_plan: bool = str(ev.get("id")) == "dayPlan"
	if is_day_plan and summary is Dictionary and summary.has("knowledgeGains"):
		tip = _knowledge_text(summary) + "\n" + tip
	(layer.get_meta("tip") as Label).text = tip
	var menu: Control = layer.get_meta("menu")
	for c in menu.get_children():
		menu.remove_child(c)
		c.queue_free()
	# V14 快赢批 QW1：日计划弹窗重做——menu 包装下挂单内容 VBox（状态参照行 / 横排卡 / 明日预览），
	# menu.get_child_count()==1 口径不变；其余 choice（linkPick 等）保持原直挂 options 结构
	var host: Control = menu
	if is_day_plan:
		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 12)
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		menu.add_child(content)
		content.add_child(_day_plan_status_row())
		host = content
	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 12)
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.add_child(options)
	for o in (ev.get("options") if ev.get("options") is Array else []):
		var oid := str(o.get("id"))
		# V14 T18：三选一横排卡片——选项并排，文案放卡内；不再让玩家上下滚动猜差异
		var card := VBoxContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size.y = 150.0
		options.add_child(card)
		# B33 修：按钮文案=label；desc 在同一张卡内，不暴露 fx 字典
		var olabel := str(o.get("label", oid))
		var odesc := str(o.get("desc", ""))
		var btn := _button(card, olabel, 15, C_BTN_DARK, C_FG_LIGHT)
		btn.custom_minimum_size = Vector2(0, 62)
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.tooltip_text = olabel
		btn.pressed.connect(func(): _choice_pick(oid))
		if odesc != "":
			if is_day_plan and odesc.contains("、"):
				# V14 快赢批 QW1：效果数值行分条加图例（图例语义与顶栏胶囊同源）
				for seg in odesc.split("、"):
					_label(card, "%s %s" % [_plan_fx_icon(seg), seg.strip_edges()], 13, C_DIM_FG)
			else:
				var detail := _label(card, odesc, 13, C_DIM_FG)
				detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if is_day_plan:
		_day_plan_preview_panel(host)   # UiKit.panel 内部已挂 parent，外层不可再 add_child
	_fit_pending = layer   # V15 P0:短弹层高度自适应收空白(审计 V5)——_process 下帧兜底执行
	#（deferred 实测在 headless --script 下未落,改走 _process 确定性路径;同步量会被未布局 label 虚估顶满,必须下一帧）
	layer.modulate.a = 1.0
	layer.visible = true


## V14 快赢批 QW1：日计划效果行图例（体力/心情/压力/效率/思考/羁绊/幸福感，与顶栏图标语义同源）
const PLAN_FX_ICONS := {"体力": "🌙", "脑力": "🧠", "心情": "😊", "压力": "😰", "效率": "⚡", "思考": "🤔", "羁绊": "🤝", "幸福感": "💖"}


func _plan_fx_icon(seg: String) -> String:
	for kw in PLAN_FX_ICONS:
		if seg.begins_with(str(kw)):
			return str(PLAN_FX_ICONS[kw])
	return "·"


## V14 快赢批 QW1：选卡前状态参照行——五维当前值，越阈描红（阈值与顶栏 _refresh 同口径：体≤35/脑<30/情<30/压≥65）
func _day_plan_status_row() -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	var s: Dictionary = Game.state.get("stats", {})
	_label(hb, "当前", 13, C_DIM_FG)
	var names := ["体力", "脑力", "心情", "压力", "效率"]
	var keys := ["stamina", "brain", "mood", "stress", "efficiency"]
	for i in range(5):
		var v := int(s.get(keys[i], 0))
		var warn: bool = (str(keys[i]) == "stamina" and v <= 35) or (str(keys[i]) == "brain" and v < 30) \
				or (str(keys[i]) == "mood" and v < 30) or (str(keys[i]) == "stress" and v >= 65)
		_label(hb, "%s %d" % [names[i], v], 13, C_RED if warn else C_INK)
	return hb


## V14 快赢批 QW1：空白区改放「明日预览」——本周进度位 + 本周课表计数（读数窗同拼法）。
## 明日盘面尚未摇出（advance 后才 spin），不伪造数据；只摆已确定的事实。
func _day_plan_preview_panel(parent: Control) -> Control:
	var panel := UiKit.panel(parent, "DayPlanPreview", Vector2.ZERO, Vector2.ZERO, "ink")
	var s: Dictionary = Game.state
	var wd := int(Game.F.week_days_of(s))
	var di := int(s.get("dayIndex", 1))
	var head := "📅 明日预览：明天是本周第 %d/%d 天" % [mini(di + 1, wd), wd]
	if di + 1 >= wd:
		head += "（明晚周结）"
	_label(panel, head, 13, C_FG_LIGHT)
	var counts := {}
	var wc = s.get("weekCourses")
	if wc is Array:
		for c in wc:
			var k := str(c)
			counts[k] = int(counts.get(k, 0)) + 1
	var parts: Array = []
	for k in counts:
		parts.append("%s×%d" % [str(Game.F.COURSES.get(k, {}).get("name", k)), int(counts[k])])
	_label(panel, "本周课表" + (" · " + " ".join(parts) if not parts.is_empty() else " · 无课"), 13, C_DIM_FG)
	return panel


func _choice_pick(oid: String) -> void:
	var result: Dictionary = Game.choose_option(oid)
	if result.get("advanced"):
		_board_spin_anim()
		Game.stage_event.emit("明天的安排已生效：" + str(result.get("applied", "")), "gain")
	elif not bool(result.get("ok", false)):
		# V15 试玩修（无法过下一天）：选卡/推进失败不再静默——旁白条直报原因（此前静默=玩家视角"点了没反应"）
		Game.stage_event.emit("未能推进：%s" % str(result.get("error", "未知原因")), "bad")


# ---- V12 批 2 §15.1.2：冲动卡应对弹层（盲盒选项=IMPULSE_POOL[evId].options；选一后 Game.choose_impulse） ----
func _impulse_show() -> void:
	var ic: Dictionary = Game.state.get("impulseChoice") if Game.state.get("impulseChoice") is Dictionary else {}
	if ic.is_empty():
		return
	var def: Dictionary = Game.F.IMPULSE_POOL.get(str(ic.get("evId", "")), {})
	var opts: Array = def.get("options", []) if def.get("options") is Array else []
	var layer := $ImpulseLayer
	(layer.get_meta("title") as Label).text = "⚡ 冲动卡：%s" % str(def.get("name", ""))
	(layer.get_meta("tip") as Label).text = "今天冒出来的冲动——应对一次；不应对：心情 -1、压力 +2（压一天）"   # V14 批4：口径对齐 M3a（IMPULSE_UNHANDLED_STRESS——旧文案漏压力 +2 与引擎不一致）
	var menu: Control = layer.get_meta("menu")
	for c in menu.get_children():
		menu.remove_child(c)   # V15 P0:remove_child 先行(对齐 _choice_show)——仅 queue_free 时旧子节点滞留到帧末,
		c.queue_free()         # _fit_modal_height 量到虚高(实测 1611→clamp 顶 604,自适应失效)
	# V15 P0(评审 1.5-a,五阶段无条件复现):menu 自 T18 起是 HBox(横排卡容器),旧代码仍按竖排
	# 直塞「按钮+长 desc 标签」进 HBox——全部横向挤进一行,被压成 1 字宽竖条/逐字换行,选项不可读。
	# 修法:与 _choice_show 卡片布局对齐——content VBox(占满) → options HBox → 每选项一张卡
	# (按钮 + desc 在卡内竖排,autowrap 不再逐字换行)。
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_child(content)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 12)
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(cards)
	for oi in range(opts.size()):
		var o: Dictionary = opts[oi]
		var olabel := str(o.get("label", ""))
		var odesc := str(o.get("desc", ""))
		var card := VBoxContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size.y = 96.0
		cards.add_child(card)
		var btn := _button(card, olabel, 15, C_BTN_DARK, C_FG_LIGHT)
		btn.custom_minimum_size = Vector2(0, 44)
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.pressed.connect(func(): _impulse_pick(oi))
		if odesc != "":
			var detail := _label(card, odesc, 13, C_DIM_FG)
			detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fit_pending = layer   # V15 P0:短弹层高度自适应收空白(审计 V5)——_process 下帧兜底执行
	#（deferred 实测在 headless --script 下未落,改走 _process 确定性路径;同步量会被未布局 label 虚估顶满,必须下一帧）
	layer.modulate.a = 1.0
	layer.visible = true


func _impulse_pick(oi: int) -> void:
	var result: Dictionary = Game.choose_impulse(oi)
	if result.get("ok"):
		$ImpulseLayer.hide()


# ---- V11 R10-2 「带什么回下一世」：3 科选 1 免修（×0.6），其余 ×0.3（零 rng 确定性） ----
func _build_keep_layer(layer: Control) -> void:
	var stack := _overlay_stack(layer)
	UiKit.title_label(stack, "带什么回下一轮训练？", 24, C_FG_LIGHT)
	layer.set_meta("menu", _scroll_column(stack))


func _keep_show() -> void:
	var layer := $KeepLayer
	var menu: Control = layer.get_meta("menu")
	for c in menu.get_children():
		c.queue_free()
	_label(menu, "跨世遗产（三选一互斥）", 16, C_FG_LIGHT)
	var group := ButtonGroup.new()
	group.allow_unpress = true
	layer.set_meta("legacy_group", group)
	# V15 D3-A：遗产池表驱动（LEGACIES 11 条按图鉴收录数分级投放；V11 规格书 R12-5 约束
	# 「1 项互斥遗产」不变——只扩池子）。锁定项折叠为一行灰字——全部平铺会把知识免修段推出
	# 折叠区可视范围（坐标点击金标准 verify_training 10_keep_required 帧抓到的可点性回归）
	var locked_n := 0
	for lg in Game.F.legacy_options(Game.meta):
		if bool(lg.locked):
			locked_n += 1
			continue
		var opt_text := "%s（%s）" % [str(lg.name), str(lg.desc)]
		var option := _button(menu, opt_text, 15, C_BTN_DARK, C_FG_LIGHT)
		option.toggle_mode = true
		option.button_group = group
		option.set_meta("legacy_id", str(lg.id))
	var total_n: int = Game.F.legacy_options(Game.meta).size()
	if locked_n > 0:
		_label(menu, "🔒 更多遗产将随图鉴收录逐步解锁（已解锁 %d/%d）" % [total_n - locked_n, total_n], 12, C_DIM_FG)
	menu.add_child(HSeparator.new())
	_label(menu, "免修科目 · 选中科目保留 60%，其余保留 30%", 15, C_DIM_FG)
	for c in Game.knowledge_keep_candidates():
		var sid := str(c.s)
		var btn := _button(menu, "%s · %.0f 经验 → 下一轮" % [_subj_name(sid), float(c.e)], 15, C_BTN_DARK, C_FG_LIGHT)
		btn.pressed.connect(func(): _keep_pick(sid))
	var skip := _button(menu, "不选免修（全部保留 30%）→", 15, C_BTN_DARK, C_FG_LIGHT)
	skip.pressed.connect(func(): _keep_pick(null))
	layer.modulate.a = 1.0
	layer.show()


func _keep_pick(keep_id) -> void:
	var group: ButtonGroup = $KeepLayer.get_meta("legacy_group")
	var choice := group.get_pressed_button()
	if choice != null:
		Game.choose_legacy(str(choice.get_meta("legacy_id")))
	Game.choose_knowledge_carry(keep_id, Game.training_passed(Game.last_ending()))
	$KeepLayer.visible = false
	_epilogue_next_life()


func _epilogue_start() -> void:
	_play_ending_film([
		"判官合上这一轮的卷宗。",
		"成绩和评语已经留档。接下来，选一件想带回训练室的东西。",
	], false)


func _start_reincarnation_film() -> void:
	if not Game.claim_training_certificate():
		($EndingLayer.get_meta("assessment") as Label).text = "轮回许可保存失败，请重试。"
		return
	_play_ending_film([
		"判官在合格卷宗上盖了章。",
		"训练系统关闭。那扇原先锁着的门，现在开了。",
		"门外没有转盘。这一次，是真正的人生。",
	], true)


func _play_ending_film(beats: Array, reincarnation: bool) -> void:
	_ending_film = beats
	_reincarnation_film = reincarnation
	_ep_closing = false
	_ep_idx = 0
	var layer := $EpilogueLayer
	(layer.get_meta("hl") as Label).text = "轮回许可 · 已签发" if reincarnation else _epilogue_highlights()
	layer.modulate.a = 1.0
	layer.visible = true
	_epilogue_beat_show(0, false)


func _epilogue_beat_show(i: int, fast: bool) -> void:
	var beats := _ending_film
	if beats.is_empty():
		return
	_ep_idx = i
	var beat: Label = $EpilogueLayer.get_meta("beat")
	beat.modulate.a = 0.0
	beat.text = str(beats[i])
	if _ep_tween:
		_ep_tween.kill()
	_ep_tween = create_tween()
	var fade_in := 0.2 if fast else 0.6   # 每拍淡入 600ms（快进 200ms）
	var hold := 0.45 if fast else 1.4      # 停 1400ms
	_ep_tween.tween_property(beat, "modulate:a", 1.0, fade_in)
	_ep_tween.tween_interval(hold)
	if i + 1 < beats.size():
		_ep_tween.tween_callback(func(): _epilogue_beat_show(i + 1, fast))
	else:
		_ep_tween.tween_interval(0.8)      # 末拍后 800ms 淡出
		_ep_tween.tween_callback(func(): _epilogue_end())


func _epilogue_tap() -> void:
	if not $EpilogueLayer.visible:
		return
	var beats := _ending_film
	if _ep_idx >= beats.size() - 1:
		_epilogue_end()
	else:
		_epilogue_beat_show(beats.size() - 1, true)   # 快速过：直接跳到末拍


func _epilogue_end() -> void:
	if not $EpilogueLayer.visible or _ep_closing:
		return
	_ep_closing = true
	if _ep_tween:
		_ep_tween.kill()
		_ep_tween = null
	var layer := $EpilogueLayer
	var tw := create_tween()
	tw.tween_property(layer, "modulate:a", 0.0, 0.4)   # 层 0.4s 淡出
	tw.tween_callback(func():
		layer.visible = false
		layer.modulate.a = 1.0
		if _reincarnation_film:
			_ceremony_done = Game.finish_reincarnation_ceremony()
			_show_certificate()
			if not _ceremony_done:
				($EndingLayer.get_meta("assessment") as Label).text = "轮回许可已领取，尾声进度未保存。"
			elif not _viewing_certificate:
				($EndingLayer.get_meta("retrain") as Button).show()
		else:
			_keep_show())


func _epilogue_next_life() -> void:
	$EndingLayer.hide()
	_showing_certificate = false
	_ceremony_done = false
	Game.start_next_life()


## 本世三件高光（录取/选科/最强科，对齐 web epilogueHighlights；零 rng 固定拼法）
func _epilogue_highlights() -> String:
	var e: Dictionary = Game.last_ending()
	if e.is_empty():
		return ""
	var hl: Array = []
	var uni := str(e.get("uniName", "—"))
	if uni != "—" and uni != "":
		hl.append("录取 " + uni)
	var track_arr: Array = e.track if e.track is Array else []
	if not track_arr.is_empty():
		var tnames: Array = []
		for s in track_arr:
			tnames.append(_subj_name(str(s)))
		hl.append("选科 " + "+".join(tnames))
	var know: Array = e.knowledge if e.knowledge is Array else []
	var best: Dictionary = {}
	for k in know:
		if k is Dictionary and float(k.get("exp", 0)) > 0:
			if best.is_empty() or float(k.get("idx", 0)) > float(best.get("idx", 0)):
				best = k
	if not best.is_empty():
		var lvl: Dictionary = Game.F.LEVELS[int(float(best.get("idx", 0)))]
		hl.append("%s %s" % [_subj_name(str(best.get("subject", ""))), str(lvl.get("key", ""))])
	return ("本世 · " + " · ".join(hl)) if not hl.is_empty() else ""


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not _day_replay_summary.is_empty():
		if not settle_playback.get_global_rect().has_point(event.position):
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey:
		return
	var key: int = event.keycode
	if _day_skip_key != KEY_NONE and key == _day_skip_key:
		if not event.pressed or event.echo:
			if not event.pressed:
				_day_skip_key = KEY_NONE
			get_viewport().set_input_as_handled()
			return
		_day_skip_key = KEY_NONE
	if not event.pressed:
		return
	if key == KEY_F11 and not event.echo:
		Game.SET.set_fullscreen(not Game.SET.fullscreen)
		get_viewport().set_input_as_handled()
		return
	if not _day_replay_summary.is_empty():
		get_viewport().set_input_as_handled()
		if not event.echo and key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			_day_skip_key = key
			settle_playback._skip()
		return
	var layer := _top_modal()
	if layer == null:
		return
	if layer == $EpilogueLayer:
		if not event.echo and key == KEY_ESCAPE:
			_epilogue_end()
		elif not event.echo and (key == KEY_SPACE or key == KEY_ENTER):
			_epilogue_tap()
		get_viewport().set_input_as_handled()
	elif key == KEY_ESCAPE:
		# 必经流程不允许隐藏；其他层与关闭按钮共用清理入口。
		if not event.echo:
			match layer.name:
				&"ShopLayer": _close_shop()
				&"BagLayer": _close_bag()
				&"MethodsLayer", &"RulesLayer", &"SubjectPickLayer", &"ReturnTitleConfirm", &"ExamReviewLayer": layer.hide()
				&"TrackLayer":
					if layer.get_meta("change_mode", false):
						layer.hide()
		get_viewport().set_input_as_handled()
	elif key == KEY_TAB:
		UiKit.focus_modal(layer, -1 if event.shift_pressed else 1)
		get_viewport().set_input_as_handled()
	else:
		_focus_top_modal()
		if get_viewport().gui_get_focus_owner() == null:
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key: int = event.keycode
	# 主按钮：键盘和鼠标共用同一入口。
	if (key == KEY_SPACE or key == KEY_ENTER) and _can_use_week_action():
		(bottom_btn($NarrBar, "week_btn") as Button).pressed.emit()
		get_viewport().set_input_as_handled()

# ---- 学段报告页（result 确认） ----
func _build_result(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = C_INK
	sb.set_content_margin_all(28)   # 修（UI 审计 2026-12-29）：此前零内边距，标题/正文贴着卡片左边框被裁
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	var title := _label(vb, "", 24)
	var content := _scroll_column(vb)
	var detail := _label(content, "", 16, Color("4b463c"))
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_constant_override("line_spacing", 5)
	layer.set_meta("body_scroll", content.get_parent())
	var after_btn := _button(vb, "继续 →", 16, C_RED, Color("fffdf8"))
	layer.set_meta("title", title)
	layer.set_meta("detail", detail)
	layer.set_meta("after", after_btn)
	layer.set_meta("after_kind", "normal")
	after_btn.pressed.connect(func():
		# V11 R11-3：补考制路由（rank 0 → 补考 / 高考补考败 → 复读或专科）
		var kind: String = str(layer.get_meta("after_kind", "normal"))
		if kind == "makeup-offer":
			Game.start_makeup()
			return
		if kind == "gaokao-fail":
			_gaokao_fail_dialog(layer)
			return
		layer.hide()
		# 先让玩家选校，等按下确认再收尾和清档。
		if str(Game.state.get("stageAfter")) == "school":
			_school_refresh($SchoolLayer)
			$SchoolLayer.show()
			return
		var after: String = Game.finalize_stage()
		if after == "ending":
			_ending_refresh($EndingLayer)
			$EndingLayer.show()
		else:
			Game.start_next_run()
		Game.state_changed.emit())

func _result_refresh(layer: Control) -> void:
	var s: Dictionary = Game.state
	var r: Dictionary = s.get("result") if s.get("result") is Dictionary else {}
	if r.is_empty():
		return
	(layer.get_meta("title") as Label).text = "%s · %s" % [_exam_type_name(str(r.get("examType", ""))), str(r.tier.name)]
	var lines: Array = []
	if r.get("scores") is Dictionary:
		var parts: Array = []
		for k in r.scores:
			parts.append("%s %d" % [BoardCellScript.subject_name(str(k)).substr(0, 1), int(r.scores[k])])
		# 修（UI 审计 2026-12-29）：此前显示「总分 3000.0 / 1500」——带小数且总分超出「满分」令人困惑。
		# full 是引擎按考试周数缩放的基准分（examFull），各科加成后可超出；改为整数并标明口径
		var tot := float(r.get("total", 0.0))
		var ful := float(r.get("full", 0.0))
		var total_txt := "总分 %d / 基准 %d" % [int(roundf(tot)), int(roundf(ful))]
		if tot > ful:
			total_txt += "（含加成，超出基准）"
		lines.append("%s（%s）" % [total_txt, " · ".join(parts)])
	if r.get("knowledge") is Dictionary:
		var lv_parts: Array = []
		for k in r.knowledge:
			lv_parts.append("%s%s" % [BoardCellScript.subject_name(str(k)).substr(0, 1), str(r.knowledge[k].key)])
		lines.append("知识等级：" + " ".join(lv_parts))
	# V15 P2(评审 1.5-d):档位说明行——帧实证「总分 240/基准 500」数字读差而档名读好,同屏自相矛盾无解释。
	# 两条路径分开说:stageReport(无大考学期)=按平时积累直接升学;考试路径=档位按总分/基准比例评定
	if r.get("stageReport") == true:
		lines.append("档位说明：本学期无大考收口——按平时积累直接升学，以上为九科学力快照")
	elif r.get("total") != null and r.get("full") != null and float(r.full) > 0.0:
		var tier_ratio := int(roundf(100.0 * float(r.total) / float(r.full)))
		lines.append("档位说明：「%s」按 总分/基准 %d%% 评定（基准=按考试天数缩放的标准分；超出基准=装备/方法加成，不算考砸）" % [str(r.tier.name), tier_ratio])
	var habits_n: int = (r.get("habits") as Array).size() if r.get("habits") is Array else 0
	lines.append("思考 %s · 逻辑 %s · 习惯 %d 项" % [_n1(r.get("thinking", 0)), _n1(r.get("logic", 0)), habits_n])
	var nt = r.get("nextTier")
	if nt is Dictionary and nt.get("tier") is Dictionary:
		lines.append("距「%s」：%s" % [str(nt.tier.name), "；".join(nt.gaps)])
	(layer.get_meta("detail") as Label).text = "\n".join(lines)
	var after_btn: Button = layer.get_meta("after")
	# V11 R11-3 补考制：rank 0 按钮分流（补考 → 保底选校 → 高考复读/专科 → 原留级）
	var r0: Dictionary = s.get("result") if s.get("result") is Dictionary else {}
	var t0: Dictionary = r0.get("tier") if r0.get("tier") is Dictionary else {}
	var is_pass: bool = float(t0.get("rank", 1.0)) > 0.0
	var is_makeup: bool = str(r0.get("examType", "")) == "makeup"
	var kind := "normal"
	var destination := str(s.get("stageAfter"))
	if not is_pass and not is_makeup and r0.has("scores"):
		after_btn.text = "申请补考（1 回合）→"
		kind = "makeup-offer"
	elif destination == "ending" and not is_pass and is_makeup:
		after_btn.text = "高考补考未过：复读 / 专科 →"
		kind = "gaokao-fail"
	elif destination == "school":
		after_btn.text = "保底录取 · 进入选校 →" if not is_pass and is_makeup else "进入选校 →"
	elif destination == "ending":
		after_btn.text = "查看人生结局 →"
	else:
		after_btn.text = "系统重启：开启下一学段 →"
	layer.set_meta("after_kind", kind)


# ---- V11 R11-3：高考补考未过 → 复读/专科 二选 ----
func _gaokao_fail_dialog(layer: Control) -> void:
	var dlg := AcceptDialog.new()
	dlg.title = "高考补考未过"
	dlg.dialog_text = "「接受专科」进入保底专科结局；「复读」重开高三后段（日常 3 周 + 高考，知识与习惯全保留），两者都不计入留级。"
	dlg.ok_button_text = "接受专科结局"
	dlg.add_button("复读高三后段", true, "retry")
	dlg.confirmed.connect(func():
		dlg.queue_free()
		layer.visible = false
		var after: String = Game.finalize_stage()
		if after == "ending":
			_ending_refresh($EndingLayer)
			$EndingLayer.visible = true
		Game.state_changed.emit())
	dlg.custom_action.connect(func(action: String):
		if action == "retry":
			dlg.queue_free()
			layer.visible = false
			Game.gaokao_retry())
	layer.add_child(dlg)
	dlg.popup_centered()


# ---- 方法佩戴面板（R5，对齐 web open-methods 弹窗）----
func _build_methods(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = C_INK
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 24)
	vb.add_child(head)
	_label(head, "🧭 方法 · 习惯", 22)
	var slots_lbl := _label(head, "", 14, C_GOLD_TX)
	slots_lbl.size_flags_horizontal = Control.SIZE_SHRINK_END
	_label(vb, "方法位于盘外技能树：满足组合条件自动解锁；佩戴后全局生效（无盘内落位门槛）。", 12, C_GRAY)
	var content := _scroll_column(vb)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	var foot := HBoxContainer.new()
	# B29c：习惯栏并入方法弹层（此前习惯只有顶栏计数与演出，无集中查看处）
	var habit_card := PanelContainer.new()
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color("faf6ea")
	hsb.border_color = Color("ddd3bd")
	hsb.set_border_width_all(1)
	hsb.set_corner_radius_all(9)
	hsb.content_margin_left = 10
	hsb.content_margin_right = 10
	hsb.content_margin_top = 5
	hsb.content_margin_bottom = 6
	habit_card.add_theme_stylebox_override("panel", hsb)
	content.add_child(habit_card)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 4)
	habit_card.add_child(hv)
	var habit_head := _label(hv, "💡 习惯栏", 12, C_GOLD_TX)
	var habit_flow := FlowContainer.new()
	habit_flow.add_theme_constant_override("h_separation", 4)
	habit_flow.add_theme_constant_override("v_separation", 4)
	hv.add_child(habit_flow)
	layer.set_meta("habit_head", habit_head)
	layer.set_meta("habit_flow", habit_flow)
	content.add_child(list)
	vb.add_child(foot)
	var close_btn := _button(foot, "✕ 关闭", 14, C_RED, Color("fffdf8"))
	close_btn.pressed.connect(func():
		layer.visible = false)
	layer.set_meta("slots_lbl", slots_lbl)
	layer.set_meta("list", list)


func _methods_refresh(layer: Control) -> void:
	var F = Game.F
	var meta: Dictionary = Game.meta
	var owned: Array = meta.get("methods", [])
	var equipped: Array = meta.get("equippedMethods", []) if meta.get("equippedMethods") is Array else []
	var slots: int = int(meta.get("equipSlots", 2))
	(layer.get_meta("slots_lbl") as Label).text = "已解锁 %d/%d · 佩戴槽 %d/%d" % [
		owned.size(), F.METHOD_ORDER.size(), equipped.size(), slots]
	var list: VBoxContainer = layer.get_meta("list")
	for c in list.get_children():
		c.queue_free()
	for id in F.METHOD_ORDER:
		list.add_child(_method_row(layer, str(id), owned, equipped, slots))
	# B29c 习惯栏：已点亮 + 负面固化 chips（悬停看描述与期末效果）
	var habit_head: Label = layer.get_meta("habit_head")
	var habit_flow: FlowContainer = layer.get_meta("habit_flow")
	for c in habit_flow.get_children():
		c.queue_free()
	var habits: Array = Game.state.get("habits", []) if Game.state.get("habits") is Array else []
	var negs: Array = Game.state.get("negativeHabits", []) if Game.state.get("negativeHabits") is Array else []
	# V14 批1：未点亮习惯也列出+解锁方式——habits.json 每条 how 字段（获得方式）此前全项目 0 行读取；
	# 试玩反馈「没解锁的只写没解锁，应备注获得方式」落地（纯数据接线，零引擎零平衡）
	var order: Array = []
	for bid in F.HABIT_SOURCE_ORDER:
		order.append(str(bid))
	for k in F.HABITS.keys():
		if not order.has(str(k)):
			order.append(str(k))
	var unlit := 0
	for bid in order:
		if habits.has(str(bid)):
			continue
		var hud: Dictionary = F.HABITS.get(str(bid), {})
		if hud.is_empty():
			continue
		unlit += 1
		var hchip := _chip_btn("🔒 %s %s" % [str(hud.get("icon", "💡")), str(hud.get("name", bid))],
			Color("f2eee2"), Color("b3aa92"), Color("6b6350"),
			"未点亮——解锁方式：%s\n%s" % [str(hud.get("how", "长期对应行为落盘累计")), str(hud.get("desc", ""))])
		hchip.disabled = false   # disabled 不响应 hover（无 tooltip），保持可悬停
		habit_flow.add_child(hchip)
	habit_head.text = "💡 习惯栏（已点亮 %d · 负面固化 %d · 待点亮 %d）" % [habits.size(), negs.size(), unlit]
	for hid in habits:
		habit_flow.add_child(_habit_chip(str(hid), true))
	for nid in negs:
		habit_flow.add_child(_habit_chip(str(nid), false))
	if habits.is_empty() and negs.is_empty():
		_label(habit_flow, "（还没有习惯——长期行为落盘即累计点亮）", 12, C_GRAY)


## 习惯 chip（对齐池子 chips 样式；正向绿/负向红，悬停出描述）
## V13 批 4:已点亮正向习惯挂豪华版徽章图(档位=引擎 habit_lv_of 1-3,萌芽→成型→本能);
## 缺图/未注册族回退 emoji 默认框(旧链),不因缺图断流程
func _habit_chip(id: String, positive: bool) -> Control:
	var F = Game.F
	var d: Dictionary = (F.HABITS if positive else F.NEG_HABITS).get(id, {})
	var chip := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(6)
	sb.set_border_width_all(1)
	sb.bg_color = Color("e8f0e4") if positive else Color("f6e0dc")
	sb.border_color = C_GREEN if positive else C_RED
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	chip.add_theme_stylebox_override("panel", sb)
	var tex: Texture2D = null
	var lv := 0
	if positive:
		lv = F.habit_lv_of(Game.state, id)
		tex = HabitBadgeMapScript.badge_texture(id, lv)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	chip.add_child(row)
	if tex != null:
		var icon := TextureRect.new()
		icon.texture = tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(20, 20)
		row.add_child(icon)
		_label(row, str(d.get("name", id)), 12, Color("1e5b3f"))
	else:
		_label(row, "%s %s" % [str(d.get("icon", "")), str(d.get("name", id))], 12,
			Color("1e5b3f") if positive else Color("8c2a24"))
	var tip := str(d.get("desc", ""))
	var exam := str(d.get("examDesc", ""))
	if exam != "":
		tip += "　期末：" + exam
	if tex != null:
		# 档位行:档名读映射表,档位文案读 habits.json tierDescs(引擎数据,零写死)
		var tds: Array = d.get("tierDescs") if d.get("tierDescs") is Array else []
		var tier_txt := str(tds[clampi(lv, 1, tds.size()) - 1]) if not tds.is_empty() else ""
		tip += "\n徽章 · %s(Lv%d)%s" % [HabitBadgeMapScript.lv_name(lv), lv, ("：" + tier_txt) if tier_txt != "" else ""]
	chip.tooltip_text = tip
	return chip


## 单张方法卡行（对齐 web renderMethodsConfigModal：锁定显解锁条件；佩戴中加色标）
func _method_row(layer: Control, id: String, owned: Array, equipped: Array, slots: int) -> Control:
	var F = Game.F
	var m: Dictionary = F.METHODS.get(id, {})
	if m.is_empty():
		return PanelContainer.new()
	var row := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	var worn: bool = equipped.has(id)
	var cur = null
	for x in owned:
		if str(x.get("id")) == id:
			cur = x
			break
	if cur == null:
		sb.bg_color = Color("ece8e0")
	else:
		sb.bg_color = Color("e8f0e4") if worn else Color("fffdf8")
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = C_GREEN if worn else C_DIM_FG
	row.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	row.add_child(hb)
	var mtex := _icon_tex("methods", id)   # v9：方法像素图标
	if mtex != null:
		var mtr := TextureRect.new()
		mtr.texture = mtex
		mtr.custom_minimum_size = Vector2(30, 30)
		mtr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mtr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mtr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(mtr)
	else:
		var icon := _label(hb, str(m.get("icon", "")), 22)
		icon.custom_minimum_size = Vector2(34, 0)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(mid)
	# B29c 修：cur==null（未解锁）时旧代码直接 cur.get → Nil 报错整行渲染中断（老 bug，全锁列表首次开出必炸）
	var lv_txt: String = "1" if cur == null else str(int(float(cur.get("lv", 1))))
	var name_txt: String = "%s Lv%s%s" % [str(m.get("name", id)), lv_txt, "  ●佩戴中" if worn else " 🔒" if cur == null else ""]
	var name_col := C_INK if cur != null else C_GRAY
	_label(mid, name_txt, 15, name_col)
	if cur == null:
		var cond: Dictionary = F.METHOD_UNLOCK.get(id, {})
		_label(mid, str(cond.get("desc", "尚未解锁")), 12, C_GRAY)
		var c: Dictionary = Game.meta.get("counters", {})
		# B37：解锁进度文本通用化（cond.countersGe 首键直读；per-id 特写保留）
		var prog_txt: String = ""
		var cond_d: Dictionary = cond.get("cond") if cond.get("cond") is Dictionary else {}
		if id == "mindmap":
			prog_txt = "数学思考 %d/30" % int(float(c.get("mathThink", 0)))
		elif id == "pomodoro":
			prog_txt = "连续平静周 %d/3" % int(float(c.get("calmStreak", 0)))
		elif id == "contest":
			prog_txt = "佩戴竞赛结算周 %d/2" % int(float(c.get("contestEvents", 0)))
		elif cond_d.get("countersGe") is Dictionary and not (cond_d.countersGe as Dictionary).is_empty():
			var cg: Dictionary = cond_d.countersGe
			var k0: String = str((cg.keys())[0])
			prog_txt = "%s %d/%d" % [k0, int(float(c.get(k0, 0))), int(float(cg[k0]))]
		else:
			prog_txt = "晨读落位 %d/6" % int(float(c.get("morningPlaced", 0)))
		_label(mid, prog_txt, 11, C_GOLD_TX)
	else:
		# B37：Lv 名（入门→大师）+ Lv4/Lv5 配方门提示
		var lv_names: Array = F.METHOD_LV_NAMES
		var lv_i := int(float(cur.get("lv", 1)))
		var lv_disp: String = str(lv_names[lv_i - 1]) if lv_i >= 1 and lv_i <= lv_names.size() else str(lv_i)
		var max_lv := float(m.get("maxLv", F.METHOD_LV_MAX))
		var prog_txt2: String
		if float(cur.get("lv")) >= max_lv:
			prog_txt2 = "满级 · 大师"
		elif lv_i >= 3:
			var gate_need: int = int(F.METHOD_UP_RECIPE_NEED.lv4) if lv_i == 3 else int(F.METHOD_UP_RECIPE_NEED.lv5)
			var hits_src: Dictionary = Game.state if (Game.state is Dictionary and not Game.state.is_empty()) else Game.meta
			prog_txt2 = "%s · 顿悟 %d/%d（配方达成 %d/%d）" % [lv_disp, int(float(cur.get("progress", 0))), int(F.method_up_need(float(cur.get("lv", 1)))), int(F.method_recipe_hits_total(hits_src, id)), gate_need]
		else:
			prog_txt2 = "%s · 顿悟进度 %d/%d" % [lv_disp, int(float(cur.get("progress", 0))), int(F.method_up_need(float(cur.get("lv", 1))))]
		# V14 T1：默认只显一句话效果（short 优先，回退 desc 首段）；
		# 五级阶梯/现实建议全文收进「详情 ▸」点开层（错题本术语过载反馈）
		var desc_full := str(m.get("desc", ""))
		var short_txt := str(m.get("short", ""))
		if short_txt.is_empty():
			short_txt = desc_full.get_slice("\n", 0)
		var description := _label(mid, short_txt, 14, Color("4b463c"))
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# V14 批4：方法卡四行化（报告#17/快赢#8）——「最擅长科目」行直读 METHOD_SUBJECT_MULT 顶二倍率；
		# 「今天做什么」=short/desc 既有，「代价/时长」已含在 desc 全文（B37 口径）与详情层，不重复铺
		var mults: Dictionary = F.METHOD_SUBJECT_MULT.get(id, {})
		if not mults.is_empty():
			var best: Array = []
			for k in mults.keys():
				best.append(str(k))
			best.sort_custom(func(a, b): return float(mults[a]) > float(mults[b]))
			var mp: Array = []
			for bi in range(mini(2, best.size())):
				var sid_b := str(best[bi])
				var mv := str(mults[sid_b])
				if mv.ends_with(".0"):
					mv = mv.trim_suffix(".0")
				mp.append("%s ×%s" % [str(F.SUBJECTS.get(sid_b, {}).get("name", sid_b)), mv])
			_label(mid, "最擅长科目：" + " · ".join(mp), 12, Color("4b6a8a"))
		var detail_lbl := _label(mid, desc_full, 12, C_GRAY)
		detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail_lbl.visible = false
		var toggle_btn := _button(mid, "详情 ▸", 11, Color("efe9dc"), C_INK)
		toggle_btn.custom_minimum_size = Vector2(0, 24)
		toggle_btn.pressed.connect(func():
			detail_lbl.visible = not detail_lbl.visible
			toggle_btn.text = "收起 ▴" if detail_lbl.visible else "详情 ▸")
		_label(mid, prog_txt2, 11, C_GOLD_TX)
	var btn := _button(hb, "", 12,
		C_GREEN if worn else C_NAVY,
		Color("f7fff9") if worn else Color("f7f2e6"))
	btn.custom_minimum_size = Vector2(90, 34)
	if cur == null:
		btn.disabled = true
		btn.text = "未解锁"
	elif worn:
		btn.text = "卸下"
	elif equipped.size() >= slots:
		btn.disabled = true
		btn.text = "槽已满"
	else:
		btn.text = "佩戴"
	var mid_id := id
	if not btn.disabled:
		btn.pressed.connect(func():
			var err: String = Game.toggle_equip(mid_id)
			if err != "":
				Game.stage_event.emit(err, "bad")
			_methods_refresh(layer))
	return row


# ---- 科目选取层（R5：冲刺卡/准备冲刺共用，对齐 web exam 左栏三科按钮）----
# ---- 规则与系统说明（B33 上线收口：web 规则页镜像精简版；数据表从引擎表直读，零硬编码数值） ----
func _rules_section(vb: VBoxContainer, title: String) -> VBoxContainer:
	var h := _label(vb, title, 15, C_RED)   # P1-1 修：_label 内部已 add_child，此前手动再挂一次 → 引擎 ERROR 刷 11 行/启动
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 5)   # V13 修复批 V16：正文行距 3→5（13px 字行高 ~18px 过紧）
	vb.add_child(body)
	return body


func _rules_row(parent: Control, txt: String) -> void:
	RulesBuilder.add_row(parent, txt)

func _rules_table(parent: Control, rows: Array) -> void:
	for r in rows:
		_rules_row(parent, "%s　%s" % [str(r[0]), str(r[1])])


func _build_rules(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = C_INK
	sb.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	_label(head, "📖 规则与系统说明", 20)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var back_title_btn := _button(head, "← 返回标题", 14, C_PAPER, C_INK)
	back_title_btn.name = "BackTitle"
	back_title_btn.pressed.connect(_open_return_title_confirm)
	var close_btn := _button(head, "✕ 关闭", 14, C_RED, Color("fffdf8"))
	close_btn.pressed.connect(func(): layer.visible = false)
	_label(vb, "《重开人生：转盘逆袭》PC 版 · 地府模拟训练 · 初一到高三六个学段 · 高考后完成人生评审", 13, C_GRAY)
	var traits := _label(vb, "", 13, C_NAVY)
	traits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layer.visibility_changed.connect(func():
		if layer.visible:
			var current: String = Game.F.trait_names(Game.state.get("hiddenTraits", []))
			var discovered: String = Game.F.trait_names(Game.meta.get("discoveredTraits", []))
			traits.text = "本世性格：%s　｜　历世发现：%s" % [current if not current.is_empty() else "仍在探索", discovered if not discovered.is_empty() else "尚未发现"])

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)

	# B35b：正文委托 RulesBuilder（与标题「玩法指南」逐字同源；节数 11 与节点名不变）
	for sec in RulesBuilder.sections(Game.F):
		var s: VBoxContainer = _rules_section(body, str(sec.title))
		for r in sec.rows:
			if r is Array:
				_rules_table(s, [r])
			else:
				_rules_row(s, str(r))


func _build_return_title_confirm() -> void:
	var dialog := UiKit.confirm_overlay(self, "ReturnTitleConfirm", "返回标题？", "", "当前画面不会另存为检查点。", "返回标题")
	var layer: Control = dialog.layer
	var cancel: Button = dialog.cancel
	cancel.text = "留在游戏"
	cancel.pressed.connect(layer.hide)
	(dialog.ok as Button).pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/title.tscn"))
	layer.set_meta("info", dialog.info)


func _open_return_title_confirm() -> void:
	var layer := $ReturnTitleConfirm
	var saved = Game.SV.load_run()
	var text := "当前没有可继续的本世存档。已保存的跨世记录仍会保留。"
	if saved is Dictionary and not saved.is_empty():
		if str(saved.get("phase")) == "story":
			text = "再次继续时，将回到已保存的序章进度。"
		else:
			var stage: Dictionary = Game.F.stage_of(saved)
			var checkpoint := "考试" if saved.get("phase") == "exam" else "第 %d 天" % int(Game.F.era_unit_day_of(saved)) # V12 日循环：checkpoint 日粒度
			text = "再次继续时，将回到已保存的「%s · %s」。" % [str(stage.get("name", "")), checkpoint]
	(layer.get_meta("info") as Label).text = text
	layer.show()


func _build_subject_pick(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(14)
	sb.set_border_width_all(3)
	sb.border_color = C_INK
	sb.set_content_margin_all(16)   # 修（UI 审计 2026-12-29）：此前零内边距，标题贴边
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)
	var title := _label(vb, "", 15)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 修（UI 审计 2026-12-29）：此前 9 个 110px 按钮塞在一行 HBox（总宽 >1000px）横向溢出 440px 的弹层；
	# 改 5 列 Grid（5+4 两行）居中排布
	var row := GridContainer.new()
	row.columns = 5
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(row)
	var cancel := _button(vb, "取消", 12, C_DIM_FG, C_INK)
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel.pressed.connect(func(): layer.visible = false)
	layer.set_meta("title", title)
	layer.set_meta("row", row)
	layer.set_meta("mode", "")


func _subject_pick_open(mode: String, title: String) -> void:
	var layer := $SubjectPickLayer
	layer.set_meta("mode", mode)
	(layer.get_meta("title") as Label).text = title
	var row: GridContainer = layer.get_meta("row")
	for c in row.get_children():
		c.queue_free()
	var exam: Dictionary = Game.state.get("exam") if Game.state.get("exam") is Dictionary else {}
	var subjects: Array = exam.get("subjects", Game.state.get("examSubjects", []))
	for s in subjects:
		var sid := str(s)
		var sub: Dictionary = Game.F.SUBJECTS.get(sid, {})
		# 修（UI 审计 2026-12-29）：按钮此前只写「冲刺」×9，全靠 14px 小图标区分科目——现在带科目名
		var b := _button(row, "%s %s" % [str(sub.get("icon", "")), str(sub.get("name", sid))], 13, C_NAVY, Color("f7f2e6"))
		b.custom_minimum_size = Vector2(92, 40)
		var subject := sid
		b.pressed.connect(func():
			layer.visible = false
			_subject_picked(mode, subject))
	layer.visible = true


func _subject_picked(mode: String, subject: String) -> void:
	var r: Dictionary
	if mode == "sprint":
		r = Game.use_sprint_card(subject)
	else:
		r = Game.use_prep_sprint(subject)
	if r.get("ok"):
		Game.stage_event.emit("🎯 已对「%s」启用冲刺加成" % str(Game.F.SUBJECTS.get(subject, {}).get("name", subject)), "item")
	else:
		Game.stage_event.emit(str(r.get("error")), "bad")



func _build_shop(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = C_INK
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 24)
	vb.add_child(head)
	_label(head, "系统商城", 22)
	var sp_lbl := _label(head, "", 18, Color("79551d"))
	sp_lbl.size_flags_horizontal = Control.SIZE_SHRINK_END
	var sub_lbl := _label(vb, "", 12, C_GRAY)
	var main_row := HBoxContainer.new()
	main_row.add_theme_constant_override("separation", 12)
	main_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(main_row)
	var secs := VBoxContainer.new()
	secs.add_theme_constant_override("separation", 6)
	main_row.add_child(secs)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	main_row.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var foot := HBoxContainer.new()
	vb.add_child(foot)
	var close_btn := _button(foot, "关闭商城 →", 14, C_RED, Color("fffdf8"))
	close_btn.pressed.connect(_close_shop)
	var status := _label(foot, "", 14, C_INK)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.clip_text = true
	layer.set_meta("status", status)
	layer.set_meta("sp_lbl", sp_lbl)
	layer.set_meta("sub_lbl", sub_lbl)
	layer.set_meta("secs", secs)
	layer.set_meta("list", list)
	layer.set_meta("cur_sec", 0)


func _close_shop() -> void:
	_shop_status($ShopLayer, "")
	$ShopLayer.hide()
	Game.shop_toggle(false)


func _shop_status(layer: Control, message: String, failed: bool = false) -> void:
	var status: Label = layer.get_meta("status")
	status.text = message
	status.tooltip_text = message
	status.add_theme_color_override("font_color", C_RED if failed else C_INK)


func _shop_refresh(layer: Control) -> void:
	var F = Game.F
	var s: Dictionary = Game.state
	# V14 批1：商城头部双币并显——只显示「积分 30」而大件扣评价分，是「积分30买10的东西说评价分不足」被骗感根因
	(layer.get_meta("sp_lbl") as Label).text = "💰 积分 %d · ⭐ 评价分 %d" % [int(s.get("sp", 0.0)), int(s.get("review", 0.0))]
	var size: Dictionary = F.bag_size(s)
	# P1-3 修复：shop-sub 放置指引回归 V10 引擎真语义（bag_effects v2：摆放即常驻生效，
	# 「触底边出口行」门槛已废除——B24 按 web V9 出口行口径改的这句与 godot 引擎相反，改反了）
	# V14 批1：货币口径写进商城副行——两种货币各自怎么获得/花在哪（价签 ⭐/💰 图标=支付币种）
	var sub_l: Label = layer.get_meta("sub_lbl")
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_l.text = "💰 积分=转盘/周薪/周任务 · ⭐ 评价分=周表现折算+单科溢出；价签图标=支付币种\n背包 Lv%d（%d×%d）· 装备摆放进背包即常驻生效 · 购买后到「背包」托盘放置" % [
		int(s.get("bag", {}).get("level", 0)), int(size.w), int(size.h)]
	# 分区按钮列
	var secs: VBoxContainer = layer.get_meta("secs")
	for c in secs.get_children():
		c.queue_free()
	var cur: int = int(layer.get_meta("cur_sec"))
	for i in range(F.SHOP_SECTIONS.size()):
		var sec: Dictionary = F.SHOP_SECTIONS[i]
		var active := (i == cur)
		var b := _button(secs, str(sec.get("name", "")), 13,
			C_NAVY if active else C_DIM_FG,
			Color("f7f2e6") if active else C_INK)
		b.custom_minimum_size = Vector2(120, 34)
		var idx := i
		b.pressed.connect(func():
			layer.set_meta("cur_sec", idx)
			_shop_status(layer, "")
			_shop_refresh(layer)
			var list_scroll: ScrollContainer = layer.get_meta("list").get_parent()
			list_scroll.scroll_vertical = 0)
	# 当前分区卡片
	var list: VBoxContainer = layer.get_meta("list")
	for c in list.get_children():
		c.queue_free()
	# R5：已拥有物品（kind=replace 持有物）半价卖出块——双侧补齐，为空不渲染
	var owned_items: Array = s.get("items", [])
	if owned_items is Array and not owned_items.is_empty():
		_label(list, "📦 已拥有物品（卖出返还 50% 积分）", 15, C_GOLD_TX)
		for it in owned_items:
			var row := _shop_sell_row(layer, str(it.get("id")))
			if row != null:
				list.add_child(row)
		var sep := HSeparator.new()
		list.add_child(sep)
	var sec: Dictionary = F.SHOP_SECTIONS[cur]
	# 装备留在目录里；是否还能买由每行的实际持有数决定。
	var ids: Array = (sec.get("ids", []) as Array).duplicate()
	if str(sec.get("name", "")) == "背包扩容":
		var next_bag := "bag%d" % (int(s.get("bag", {}).get("level", 0.0)) + 1)
		ids = ids.filter(func(id): return str(id) == next_bag)
		if ids.is_empty():
			_label(list, "背包扩容已满级", 16, Color("655745"))
	for id in ids:
		var row := _shop_card_row(layer, str(id))
		if row != null:
			list.add_child(row)


## 单张商城卡片行（对齐 web renderShopCard：装备限 2 / 扩容顺序 / 一次性 / 持有数显示）
func _shop_card_row(layer: Control, id: String) -> Control:
	var F = Game.F
	var s: Dictionary = Game.state
	var eq: Dictionary = F.BAG_EQUIPS.get(id, {})
	var is_class: bool = F.INTEREST_CLASSES.has(id)
	var skills: Dictionary = s.get("interestSkills", {})
	var def: Dictionary = F.INTEREST_CLASSES[id] if is_class else (eq if not eq.is_empty() else F.ITEMS.get(id, {}))
	if def.is_empty():
		return null
	# B36/V11 M3 双币价签：REVIEW_PRICES 商品（装备/扩容/学霸笔记/春游）显示并扣评价分，其余积分
	var use_review: bool = (F.REVIEW_PRICES as Dictionary).has(id)
	var price: float = 0.0 if is_class and skills.has(id) else float((F.REVIEW_PRICES as Dictionary).get(id, def.get("price", 0.0)))
	var cur_name: String = "评价分" if use_review else "积分"
	var have: float = float(s.get("review", 0.0)) if use_review else float(s.get("sp", 0.0))
	var affordable: bool = have >= price
	var row := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("fffdf8")
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = Color("a8946f")   # v6：行轮廓加深可读
	row.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	row.add_child(hb)
	var itex := _icon_tex("plays", id) if id == "hobbyact" else null
	if itex == null:
		itex = _icon_tex("equips", id)
	if itex == null:
		itex = _icon_tex("consumables", id)
	if itex == null:
		itex = _icon_tex("family", id)
	if itex != null:
		var itr := TextureRect.new()
		itr.texture = itex
		itr.custom_minimum_size = Vector2(30, 30)
		itr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		itr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		itr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(itr)
	else:
		var icon := _label(hb, str(def.get("icon", "")), 22)
		icon.custom_minimum_size = Vector2(34, 0)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(mid)
	var item_head := HBoxContainer.new()
	item_head.add_theme_constant_override("separation", 10)
	mid.add_child(item_head)
	_label(item_head, str(def.get("name", id)), 16)
	_label(item_head, ("⭐ %d 评价分" if use_review else "💰 %d 积分") % int(price), 16, Color("79551d"))
	var desc_lbl := _label(mid, _equip_desc(def), 12, Color("4b463c"))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var btn := _button(hb, "", 14, C_NAVY, Color("f7f2e6"))
	btn.custom_minimum_size = Vector2(150, 36)
	var meta_text := ""
	if is_class:
		meta_text = "熟练度 %d/%d · 同一周只排一门" % [int(skills.get(id, 0)), F.INTEREST_SKILL_CAP]
		if s.get("interestClass") == id:
			btn.disabled = true
			btn.text = "已排入计划"
		elif s.get("phase") != "daily" or not affordable:
			btn.disabled = true
			btn.text = "教学日报名" if s.get("phase") != "daily" else "积分不足"
		else:
			btn.text = "下周改上这门" if skills.has(id) else "报名 · %d" % int(price)
	elif not eq.is_empty():
		# 背包装备：形状 + 同类限 2
		var count := 0
		for p in s.get("bag", {}).get("placed", []):
			if str(p.get("id")) == id:
				count += 1
		for z in s.get("bagStash", []):
			if str(z) == id:
				count += 1
		meta_text = "形状 %d×%d · 已拥有 %d/2（购买后进背包摆放）" % [
			int(eq.get("w", 0)), int(eq.get("h", 0)), count]
		if count >= 2:
			btn.disabled = true
			btn.text = "已达上限 2 件"
		elif eq.get("fx", {}).get("expand") and float(F.bag_size(s).w) >= 6.0:
			btn.disabled = true
			btn.text = "背包列数已满"
		elif not affordable:
			btn.disabled = true
			btn.text = "%s不足（需 %d）" % [cur_name, int(price)]
		else:
			btn.text = "购买 · %d" % int(price)
	elif str(def.get("kind", "")) == "bagup":
		var target: float = float(id.substr(3))
		var cur_lv: float = float(s.get("bag", {}).get("level", 0.0))
		if cur_lv >= target:
			btn.disabled = true
			btn.text = "已拥有更高级"
		elif cur_lv != target - 1.0:
			btn.disabled = true
			btn.text = "需先扩容到 Lv%d" % int(target - 1.0)
		elif not affordable:
			btn.disabled = true
			btn.text = "%s不足（需 %d）" % [cur_name, int(price)]
		else:
			btn.text = "购买 · %d" % int(price)
	elif str(def.get("kind", "")) == "onetime":
		if s.get("springTripUsed"):
			btn.disabled = true
			btn.text = "本局已参加"
		elif not affordable:
			btn.disabled = true
			btn.text = "%s不足（需 %d）" % [cur_name, int(price)]
		else:
			btn.text = "购买 · %d" % int(price)
	else:
		# 消耗品 / 方法 / 家庭·社会
		if id == "energy":
			var er: float = float(s.get("energyRounds", 0.0))
			meta_text = "生效中：剩余 %d 周" % int(er) if er > 0.0 else "当前未生效"
		elif id == "xueba":
			var methods: Array = s.get("methods", [])
			meta_text = "已解锁方法 %d/%d" % [methods.size(), F.METHOD_ORDER.size()]
			if methods.is_empty():
				btn.disabled = true
				btn.text = "尚未解锁方法"
			elif methods.all(func(m): return float(m.get("lv", 0)) >= float(F.METHODS.get(str(m.get("id")), {}).get("maxLv", 3))):
				btn.disabled = true
				btn.text = "已解锁方法均满级"
		elif s.get("consumables", {}).has(id):
			meta_text = "已拥有 ×%d" % int(s.get("consumables", {}).get(id, 0.0))
		elif F.FAMILY_ITEM_IDS.has(id):
			var fam_owned: Array = s.get("familyItems", [])
			meta_text = "本世获得后跨学段生效"
			if fam_owned.has(id):
				btn.disabled = true
				btn.text = "本世已拥有"
		if not btn.disabled:
			if not affordable:
				btn.disabled = true
				btn.text = "%s不足（需 %d）" % [cur_name, int(price)]
			else:
				btn.text = "购买 · %d" % int(price)
	if meta_text != "":
		_label(mid, meta_text, 11, C_GOLD_TX)
	var item_id := id
	if not btn.disabled:
		btn.pressed.connect(func():
			var r: Dictionary = Game.buy_item(item_id)
			if r.get("ok"):
				# V15 反馈⑤：买即用型（coffee/looseleaf 等 EDU 消耗品）效果文本进弹层状态行——
				# 此前效果只落剧场带流水行，而商城弹层全屏遮挡剧场带，玩家全程看不到「买了发生什么」
				var msg := str(r.get("message", "已购买「%s」" % str(def.get("name", item_id))))
				var notes: Array = Game.state.get("roundNotes") if Game.state.get("roundNotes") is Array else []
				for ni in range(notes.size() - 1, -1, -1):
					var nt: String = str((notes[ni] as Dictionary).get("text", "")) if notes[ni] is Dictionary else ""
					if nt.begins_with("🛒 使用「"):
						msg = nt   # engine 落的「🛒 使用「X」：<效果>」行=买即用效果文本（纯读，零引擎改动）
						break
				_shop_status(layer, msg)
				_new_purchase_beat(item_id)   # V15 反馈⑤：新购物首现高亮一拍（右栏/背包）
				# V14 批2：装备入手弹卡——「得到了什么」卡片（消耗品低值高频不弹）
				if Game.F.BAG_EQUIPS.has(item_id):
					_show_learn_card({"kind": "equip", "id": item_id})
			else:
				_shop_status(layer, str(r.get("error", "购买失败")), true))
	return row


## R5：已拥有物品卖出行（对齐 web renderShopModal 卖出分区——返还 Math.floor(price*0.5)）
func _shop_sell_row(layer: Control, id: String) -> Control:
	var F = Game.F
	var def: Dictionary = F.ITEMS.get(id, {})
	if def.is_empty():
		return null
	var refund := int(floor(float(def.get("price", 0.0)) * 0.5))
	var row := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("f0ead8")
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = C_GOLD_TX
	row.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	row.add_child(hb)
	var stex := _icon_tex("consumables", id)   # v9：像素图标（consumables→equips→family 回退）
	if stex == null:
		stex = _icon_tex("equips", id)
	if stex == null:
		stex = _icon_tex("family", id)
	if stex != null:
		var str2 := TextureRect.new()
		str2.texture = stex
		str2.custom_minimum_size = Vector2(30, 30)
		str2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		str2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		str2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(str2)
	else:
		var icon := _label(hb, str(def.get("icon", "")), 22)
		icon.custom_minimum_size = Vector2(34, 0)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(mid)
	_label(mid, "%s（已拥有）" % str(def.get("name", id)), 15)
	_label(mid, _equip_desc(def), 12, Color("4b463c"))
	var btn := _button(hb, "卖出 · 返还 %d 积分" % refund, 12, C_GOLD_TX, Color("fffdf8"))
	btn.custom_minimum_size = Vector2(150, 36)
	var sell_id := id
	btn.pressed.connect(func():
		var r: Dictionary = Game.shop_sell(sell_id)
		if r.get("ok"):
			_shop_status(layer, "已卖出，返还 %d 积分" % int(r.get("refund", 0)))
		else:
			_shop_status(layer, str(r.get("error", "卖出失败")), true))
	return row


# ---- 背包摆放（R3）----
func _build_bag(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = C_INK
	sb.set_content_margin_all(22)   # 修（UI 审计 2026-12-29）：此前零内边距——标题/网格贴着卡片左上角
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	# 修（UI 审计 2026-12-29）：整列内容改为水平居中（原全部左对齐挤在 920px 弹层的左上角，右下 80% 空白）
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(head)
	_label(head, "🎒 背包", 22)
	var bag_lbl := _label(head, "", 13, C_GRAY)
	var grid_holder := VBoxContainer.new()
	grid_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(grid_holder)
	var hint := _label(vb, "装备摆放进背包即常驻生效；双击装备任一格取回", 12, C_GRAY)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var feedback := _label(vb, "待放置装备", 14, Color("655745"))
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback.clip_text = true
	feedback.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	layer.set_meta("feedback", feedback)
	# V15 反馈⑤：消耗品常驻区——「买的东西背包里看得到」。此前消耗品唯一可见位=右栏使用条，
	# 且按钮按使用条件显隐（订正贴/吞噬卡须池内有负向、锁定券须未结算）——条件不满足时买了像没买。
	var cons_head := _label(vb, "消耗品", 14, Color("655745"))
	cons_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cons_head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var cons_flow := HFlowContainer.new()
	cons_flow.add_theme_constant_override("h_separation", 8)
	cons_flow.add_theme_constant_override("v_separation", 6)
	cons_flow.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(cons_flow)
	layer.set_meta("cons_flow", cons_flow)
	var holder := _scroll_column(vb)
	var stash_hb := HFlowContainer.new()
	stash_hb.add_theme_constant_override("h_separation", 8)
	stash_hb.add_theme_constant_override("v_separation", 6)
	holder.add_child(stash_hb)
	layer.set_meta("stash_scroll", holder.get_parent())
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	foot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(foot)
	var rot_btn := _button(foot, "旋转", 13, C_DIM_FG, C_INK)
	var close_btn := _button(foot, "关闭", 13, C_RED, Color("fffdf8"))
	close_btn.pressed.connect(_close_bag)
	rot_btn.pressed.connect(func():
		var placing: String = str(layer.get_meta("placing"))
		if placing == "":
			Game.stage_event.emit("先从待放置区选一件装备", "info")
		else:
			layer.set_meta("rot", 1 - int(layer.get_meta("rot")))
			_bag_refresh(layer))
	layer.set_meta("bag_lbl", bag_lbl)
	layer.set_meta("grid_holder", grid_holder)
	layer.set_meta("stash", stash_hb)
	layer.set_meta("rot_btn", rot_btn)
	layer.set_meta("placing", "")
	layer.set_meta("rot", 0)
	layer.set_meta("last_click", {})


func _close_bag() -> void:
	var layer := $BagLayer
	Game.ui_flags.bag_open = false
	layer.set_meta("placing", "")
	layer.set_meta("rot", 0)
	layer.set_meta("last_click", {})
	(layer.get_meta("feedback") as Label).text = "待放置装备"
	(layer.get_meta("feedback") as Label).modulate = Color.WHITE
	layer.hide()


func _bag_refresh(layer: Control) -> void:
	var F = Game.F
	var s: Dictionary = Game.state
	var size: Dictionary = F.bag_size(s)
	var w := int(size.w)
	var h := int(size.h)
	var bag: Dictionary = s.get("bag") if s.get("bag") is Dictionary else {}
	(layer.get_meta("bag_lbl") as Label).text = "Lv%d · %d×%d" % [int(bag.get("level", 0.0)), w, h]
	var placing: String = str(layer.get_meta("placing"))
	var rot: int = int(layer.get_meta("rot"))
	# 审计：按钮文案改写「按下后的结果朝向」（原「旋转（竖放）」标注的是当前态，点一下却变成横放，读起来相反）
	(layer.get_meta("rot_btn") as Button).text = ("旋转为%s" % ("竖放" if rot == 1 else "横放")) if placing != "" else "旋转"
	# 占格映射（uid=装备 id；remove_bag_item 按 id 取第一件）
	var occupied := {}
	var anchor := {}
	var palette := ["e8f0e4", "f0e8d8", "e4ecf0", "f0e4ec", "ece8f0", "f4f0d8"]
	var uid_color := {}
	var placed: Array = bag.get("placed", [])
	for p in placed:
		var uid := str(p.get("id"))
		if not uid_color.has(uid):
			uid_color[uid] = Color(str(palette[uid_color.size() % palette.size()]))
		for cell in F.equip_cells(p).cells:
			occupied["%d,%d" % [int(cell[0]), int(cell[1])] ] = uid
			if int(cell[0]) == int(p.get("x")) and int(cell[1]) == int(p.get("y")):
				anchor["%d,%d" % [int(cell[0]), int(cell[1])] ] = true
	# 网格重建（cols = 背包宽）
	var holder: Control = layer.get_meta("grid_holder")
	for c in holder.get_children():
		c.queue_free()
	# B31 合并托盘：一件物品 = 一整块（w×h 合并边框 + icon/名居中）；全网格空格可点放置
	# P1-3 修复：撤除「出口行」视觉残留（发光绿凹槽/⬇ 底槽）——V10 起装备摆放即常驻生效，
	# 出口行是死机制残留，玩家会误把装备刻意摆到底行；底行降级为普通空格（放置交互不变）
	# 修（UI 审计 2026-12-29）：步长按背包尺寸自适应（原固定 48px：2×2 背包只有 92px 见方，塞在 920×520 弹层角落）
	var step := clampf(290.0 / float(maxi(w, h)), 48.0, 96.0)
	var pad := 4.0
	var board := Control.new()
	board.custom_minimum_size = Vector2(w * step - pad, h * step - pad)
	holder.add_child(board)
	# 空格按钮（全网格含底行）
	for y in range(h):
		for x in range(w):
			var key := "%d,%d" % [x, y]
			if occupied.has(key):
				continue
			var cellbtn := BagCellBtn.new()
			cellbtn.gx = x
			cellbtn.gy = y
			cellbtn.position = Vector2(x * step, y * step)
			cellbtn.size = Vector2(step - pad, step - pad)
			cellbtn.add_theme_font_size_override("font_size", 13)
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("efe9d8")
			sb.set_corner_radius_all(8)
			sb.set_border_width_all(1)
			sb.border_color = Color("d2c9b2")
			for st in ["normal", "hover", "pressed", "disabled"]:
				cellbtn.add_theme_stylebox_override(st, sb)
			cellbtn.text = "·"
			cellbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			board.add_child(cellbtn)
			cellbtn.drop_at.connect(func(px, py, item): _on_bag_place(layer, px, py, item))
			if placing != "":
				var px2 := x
				var py2 := y
				cellbtn.pressed.connect(func(): _on_bag_place(layer, px2, py2))
	# 物品托盘块（叠在空格层之上）
	for p in placed:
		var uid: String = str(p.get("id"))
		var d: Dictionary = F.BAG_EQUIPS.get(uid, {})
		var iw := int(float(d.get("w", 1)))
		var ih := int(float(d.get("h", 1)))
		if int(float(p.get("rot", 0))) == 1:   # B31：旋转后宽高互换（与 equip_cells 同口径）
			var tmp := iw
			iw = ih
			ih = tmp
		var px0 := int(float(p.get("x")))
		var py0 := int(float(p.get("y")))
		var tray := Button.new()
		tray.position = Vector2(px0 * step + 1, py0 * step + 1)
		tray.size = Vector2(iw * step - pad + 2, ih * step - pad + 2)
		var tsb := StyleBoxFlat.new()
		tsb.bg_color = Color("fdf9ec")
		tsb.set_corner_radius_all(10)
		tsb.set_border_width_all(3)
		tsb.border_color = C_INK   # P1-3：出口行门槛废除，全部装备同一墨色描边（原「触出口绿描边」死机制残留）
		tsb.shadow_color = Color(0.145, 0.129, 0.102, 0.28)
		tsb.shadow_size = 5
		for st in ["normal", "hover", "pressed", "disabled"]:
			tray.add_theme_stylebox_override(st, tsb)
		tray.text = ""
		tray.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tray.tooltip_text = "%s（%d×%d） · 双击取回\n%s" % [str(d.get("name", uid)), iw, ih, _equip_desc(d)]
		var tv := VBoxContainer.new()
		tv.set_anchors_preset(Control.PRESET_FULL_RECT)
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", 0)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tray.add_child(tv)
		var btex := _icon_tex("equips", uid)   # v11：背包托盘像素图标（uid=装备 id）
		if btex != null:
			var btr := TextureRect.new()
			btr.texture = btex
			btr.custom_minimum_size = Vector2(30, 30)
			btr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			btr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			btr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tv.add_child(btr)
		else:
			var tic := _label(tv, str(d.get("icon", "?")), 24 if ih > 1 else 16)
			tic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var tnm := _label(tv, "%s %d×%d" % [str(d.get("name", uid)), iw, ih], 10, Color("4b463c"))
		tnm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tnm.clip_text = true
		tnm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		board.add_child(tray)
		var px := px0
		var py := py0
		tray.pressed.connect(func(): _on_bag_occupied(layer, uid, px, py))
	# 待放置区（点击选中进摆放模式；可拖拽进网格）
	var stash_hb: HFlowContainer = layer.get_meta("stash")
	for c in stash_hb.get_children():
		c.queue_free()
	# V15 反馈⑤：消耗品常驻区渲染（纯读 state.consumables；零使用逻辑——使用入口仍在右栏消耗品条）
	var cons_flow: HFlowContainer = layer.get_meta("cons_flow")
	for c in cons_flow.get_children():
		c.queue_free()
	var cons_all: Dictionary = s.get("consumables") if s.get("consumables") is Dictionary else {}
	var cons_n := 0
	for cid in cons_all.keys():
		var cnt := float(cons_all.get(cid))
		if cnt <= 0.0:
			continue
		var cd: Dictionary = F.ITEMS.get(str(cid), {})
		var cchip := _chip_btn("%s %s ×%d" % [str(cd.get("icon", "🧰")), str(cd.get("name", cid)), int(cnt)],
			Color("f0ead8"), Color("a28e5f"), C_INK,
			"%s\n使用入口：右栏「消耗品」条（条件满足时亮起可点）" % str(cd.get("desc", "")))
		cons_flow.add_child(cchip)
		_flash_if_new(cchip, str(cid))
		cons_n += 1
	if cons_n == 0:
		_label(cons_flow, "（无消耗品——商城可购订正贴/重摇券/锁定券/谈心等）", 11, C_GRAY)
	var stash: Array = s.get("bagStash", [])
	if stash.is_empty():
		_label(stash_hb, "（待放置区空：商城购买的装备会先到这里）", 12, C_GRAY)
	for z in stash:
		var zid := str(z)
		var d: Dictionary = F.BAG_EQUIPS.get(zid, {})
		var b := StashBtn.new()
		b.item_id = zid
		b.text = "%s %s（%s）" % [str(d.get("icon", "")), str(d.get("name", zid)),
			"点击空格放置" if zid == placing else "待放置·点我"]
		_flash_if_new(b, zid)   # V15 反馈⑤：新购物首现高亮一拍
		b.add_theme_font_size_override("font_size", 12)
		var pick_id := zid
		var pick_name := str(d.get("name", zid))
		b.pressed.connect(func():
			layer.set_meta("placing", pick_id)
			layer.set_meta("rot", 0)
			_bag_refresh(layer)
			var feedback: Label = layer.get_meta("feedback")
			feedback.modulate = Color.WHITE
			feedback.text = "待放置：%s" % pick_name)
		stash_hb.add_child(b)


## 网格空格：点选 / 拖拽放置（共用入口）
func _on_bag_place(layer: Control, x: int, y: int, dropped_id: String = "") -> void:
	var selected: String = layer.get_meta("placing")
	var placing := dropped_id if dropped_id != "" else selected
	if placing == "":
		return
	var rot: int = int(layer.get_meta("rot")) if placing == selected else 0
	var r: Dictionary = Game.bag_place(placing, x, y, rot)
	var feedback: Label = layer.get_meta("feedback")
	if r.get("ok"):
		layer.set_meta("placing", "")
		layer.set_meta("rot", 0)
		_bag_refresh(layer)
		feedback.text = "已放置「%s」" % str(Game.F.BAG_EQUIPS.get(placing, {}).get("name", placing))
		feedback.modulate = Color.WHITE
	else:
		feedback.text = str(r.get("error", "无法放置"))
		feedback.modulate = Color("b85b55")


## 以锚点区分同 ID 的两件装备。
func _on_bag_occupied(layer: Control, uid: String, x: int = -1, y: int = -1) -> void:
	var last: Dictionary = layer.get_meta("last_click", {})
	var key := "%s:%d,%d" % [uid, x, y]
	var now := Time.get_ticks_msec()
	var feedback: Label = layer.get_meta("feedback")
	feedback.modulate = Color.WHITE
	if last.get("key") == key and now - int(last.get("t", 0)) < 500:
		layer.set_meta("last_click", {})
		var r: Dictionary = Game.bag_remove_at(x, y) if x >= 0 and y >= 0 else Game.bag_remove(uid)
		feedback.text = "已取回装备" if r.get("ok") else str(r.get("error", "无法取回"))
	else:
		layer.set_meta("last_click", {"key": key, "t": now})
		feedback.text = "双击取回「%s」" % str(Game.F.BAG_EQUIPS.get(uid, {}).get("name", uid))


# ============ 刷新 ============
func _refresh() -> void:
	var s: Dictionary = Game.state
	if not _day_replay_summary.is_empty() and (s.get("phase") != "daily" or not s.get("settled") or not is_same(s.get("lastSummary"), _day_replay_summary)):
		settle_playback.cancel()
		_day_replay_summary = {}
	if s.is_empty() or s.get("stats") == null or not s.get("board") is Array:
		return  # 空态（未开局）不刷新
	# V13 修复批 C 项：考试主题键（phase=exam 才套主题——天结考试日 daily 相位保持羊皮纸）。
	# 棋盘 25 格静态接线（board_cell.exam_stage，setup 后逐格 _redraw 消费）+ 顶栏日历/读数窗/旁白条着色
	var th_key := ExamThemeScript.stage_key(str(s.get("stageId", "")))
	var ex_phase := str(s.get("phase")) == "exam"
	BoardCellScript.exam_stage = th_key if ex_phase else ""
	var thm: Dictionary = ExamThemeScript.THEMES.get(th_key, ExamThemeScript.THEMES["junior"])
	var top := $TopBar
	# V14 批1：stage 名补「上/下」学期位——「玩很久一直初一」体感根因之一=天计数按学期归 1 而无学期标识
	var stage_nm := "%s·%s" % [str(Game.F.stage_of(s).get("name", "")), ("上" if int(Game.F._or0(s.get("unitIndex"))) == 0 else "下")]
	(top.get_meta("stage_lbl") as Label).text = "序章\n· 第%s世" % str(int(Game.meta.get("life", 1))) if str(s.get("phase")) == "story" else "%s\n第%s天/共%s · 第%s世" % [
		stage_nm, str(int(Game.F.era_unit_day_of(s))), str(int(Game.F._unit_days(Game.F.unit_of(s), str(s.get("stageId", ""))))), str(int(Game.meta.get("life", 1)))] # V12 日循环：顶栏日粒度（一转=一天）；V15 P2(评审 1.5-h 定性:「轮」=跨世计数,与周号/学期无关非 bug)——「轮」改「世」,与 tooltip 口径一致直白化
	# V14 T5：目标链常驻——短目标放按钮，完整目标+今日三步放 tooltip；图鉴进度给终极方向
	var goal_chip: Button = top.get_meta("goal_chip", null)
	if goal_chip != null:
		var stage_name := str(Game.F.stage_of(s).get("name", "当前学段"))
		var ending_seen: Dictionary = Game.F.ending_archive(Game.meta)
		var ending_total: int = Game.F.ENDINGS.size()
		goal_chip.text = "🎯 %s目标" % stage_name
		goal_chip.tooltip_text = "%s\n图鉴：%d/%d\n\n%s" % [GoalChainScript.goal_text(str(s.get("stageId", ""))), ending_seen.size(), ending_total, "\n".join(GoalChainScript.today_things())]
	var st: Dictionary = s.get("stats", {})
	# V13 修复批 C 项④（考试日历格）：月考/期末/分班考日顶栏学期日历字色=主题强调色（考试日一眼可辨），日常还原
	var stage_lbl_now: Label = top.get_meta("stage_lbl")
	if not ex_phase and str(s.get("phase")) == "daily" and str(Game.F.day_kind_of(s)) in ["monthly", "final", "placement"]:
		stage_lbl_now.add_theme_color_override("font_color", Color(str(thm.get("accent"))))
	else:
		stage_lbl_now.add_theme_color_override("font_color", C_FG_LIGHT)
	# V15 反馈⑥（「没有考试」口径可读性）：考试日历规则常驻 tooltip——新档前两周无考试的疑惑在悬停即解；
	# 考试日当天的变蓝+盘头考试名照旧（零引擎，纯显示）
	stage_lbl_now.tooltip_text = "学期日历：月考=第 3 周周五；期末=最后一周（初中第 6 周/高中第 5 周周四起）；分班考=高一开学首日\n新学期前两周没有考试属正常；考试日此栏转考试主题色、盘面变考题盘（📝 格=考题）"
	# v4 纸面胶囊顶栏——墨字（越阈深红 b83730：体≤35/脑<30/情<30/压≥65，burnout 同源阈值）
	var stat_lbls: Array = top.get_meta("stat_lbls")
	var stat_vals: Array = [int(st.get("stamina", 0)), int(st.get("brain", 0)), int(st.get("mood", 0)), int(st.get("stress", 0)), int(st.get("efficiency", 0))]
	var stat_warn: Array = [
		float(st.get("stamina", 0)) <= 35.0, float(st.get("brain", 0)) < 30.0,
		float(st.get("mood", 0)) < 30.0, float(st.get("stress", 0)) >= 65.0, false]
	for i in range(stat_lbls.size()):
		var sl: Label = stat_lbls[i]
		sl.text = str(stat_vals[i])
		sl.add_theme_color_override("font_color", C_RED if stat_warn[i] else C_INK)
	(top.get_meta("res_lbl") as Label).text = str(int(s.get("sp", 0)))
	# B36/V11 M3：评价分顶栏显示
	if top.get_meta("review_lbl", null) != null:
		(top.get_meta("review_lbl") as Label).text = str(int(float(s.get("review", 0.0))))
	var sub_lbls: Array = top.get_meta("sub_lbls")
	(sub_lbls[0] as Label).text = str(int(s.get("thinking", 0)))
	(sub_lbls[1] as Label).text = str(int(s.get("logic", 0)))
	(sub_lbls[2] as Label).text = "%d/20" % int(s.get("prep", 0))
	var luck_lbl: Label = top.get_meta("luck_lbl", null)
	if luck_lbl != null:
		luck_lbl.text = str(int(float(s.get("luck", 50.0))))
	# 右栏
	var right := $Supervision
	# V13 修复批 B 项：考试态（phase=exam）右栏=考试统计面板独占（V4「答题池+三能量条被 chips 挤出」根治：
	# 物品 chips/习惯池/抽取卡入口整块隐藏）；非考试态日常面板照旧。隐藏侧刷新链保留（零行为差异）。
	var ex_show := ex_phase and s.get("exam") is Dictionary
	(right.get_meta("vb") as Control).visible = not ex_show
	(right.get_meta("exam_panel") as Control).visible = ex_show
	if ex_show:
		_exam_panel_refresh(s)
	# V13 修复批 C 项③（考试结算公式行）：旁白条考试局底色随主题（明快蓝白夜/墨夜），日常还原深褐
	var narr_sb := $NarrBar.get_theme_stylebox("panel") as StyleBoxFlat
	if narr_sb != null:
		narr_sb.bg_color = Color(str(thm.get("narrbar"))) if ex_phase else Color(0.16, 0.14, 0.11, 0.88)
	# V14 右栏盘外驱动：方法/习惯槽 chips + 常驻物品档
	_driver_chips_refresh(right)
	_itemrow_refresh(right)
	var ev: Dictionary = s.get("weekEvent") if s.get("weekEvent") is Dictionary else {}
	(right.get_meta("event_lbl") as Label).text = "%s 周事件：%s" % [str(ev.get("icon", "—")), str(ev.get("name", "无"))] if not ev.is_empty() else "周事件：本周平静无事"
	var qo = s.get("questOffer")
	var qst = s.get("quest")
	var quest_lbl: Label = right.get_meta("quest_lbl")
	var quest_title: Label = right.get_meta("quest_title")
	var quest_reward: Label = right.get_meta("quest_reward")
	var quest_hb: HBoxContainer = right.get_meta("quest_hb")
	# B29b 单屏纪律：无待选任务时收掉按钮行（卡片折叠，右栏任何状态不出滚动条）
	quest_hb.visible = qo != null
	if qo != null:
		var q: Dictionary = Game.F.QUESTS.get(str(qo), {})
		# v4 改4'：三级层级——章目标砖红 / 条件正文墨 / 奖励金加粗（玩家扫视 3 秒定位奖励）
		# 修（UI 审计 2026-12-29）：数据里的 name 自带类别前缀（「章目标·邻接布局」），此前再拼「章目标：」→「章目标：章目标·邻接布局」
		quest_title.text = "%s %s" % [str(q.get("icon")), _quest_title_text(str(q.get("name", "")))]
		quest_lbl.text = str(q.get("desc", ""))
		quest_reward.text = "◆ 奖励：%s" % str(q.get("rewardText"))
	elif qst is Dictionary and qst.get("accepted"):
		var q: Dictionary = Game.F.QUESTS.get(str(qst.get("id")), {})
		quest_title.text = "✅ 进行中"
		quest_lbl.text = str(q.get("name", ""))
		quest_reward.text = "◆ 奖励：%s" % str(q.get("rewardText"))
	else:
		quest_title.text = ""
		quest_lbl.text = "（本周没有待选任务）"
		quest_reward.text = ""
	# B32：考试进度并入小剧场头行（_stage_head_refresh），流水卡退役
	# 棋盘
	var board: Array = s.get("board", [])
	for i in range(25):
		var data: Dictionary = board[i] if i < board.size() else {}
		board_cells[i].setup(i, data)
	# B33：离开日常周（进考试/结算页）时停掉残留的结算连锁演出（此前飘字会叠到考试盘上）
	if settle_playback.playing and str(s.get("phase")) != "daily":
		settle_playback.cancel()
	# R9 演出带：头行刷新（课表计数 + 周事件）
	_stage_head_refresh(s)
	var band := stage_band
	# R9 结算流水演出（对齐 web render() L1649-1651：settled + lines + round:spin 去重键）
	if s.get("settled") and s.get("lastSummary") is Dictionary and not (s.get("phase") == "daily" and s.lastSummary.has("knowledgeGains")):
		var ls: Dictionary = s.lastSummary
		if ls.get("lines") is Array and not (ls.lines as Array).is_empty():
			var pkey := "%s:%s" % [str(int(s.get("round", 0))), str(int(s.get("spin", 0)))]
			if str(band.get_meta("played", "")) != pkey:
				band.set_meta("played", pkey)
				var steps = s.get("lastSteps")
				if steps is Array and not (steps as Array).is_empty():
					# B28：逐格连锁演出跑完再接演算带流水；若期间已进未结算新天（headless verify 快进路径），
					# 保持演出带稳态不补播旧流水（真实游玩中演出层挡输入，结算态不可能被推进）
					var cb := func():
						if Game.state.get("settled"):
							_play_stage(ls.lines)
							_after_settle_stage()
					# V14 v2：summary 第 4 参——收尾盘中央金色汇总飘字（totalExp/spGain）。
					# 修：cab9b47 曾把「, ls)」错落进 lambda 体（parse 恰好平衡），summary 从未传入→飘字哑火
					settle_playback.play(steps, board_cells, cb, ls)
				else:
					_play_stage(ls.lines)   # exam 或无数据时原行为不变
					_after_settle_stage()
	# 序章层
	var prologue := $PrologueLayer
	if s.get("phase") == "story":
		prologue.visible = true
		var acts: Array = Game.F.STORY.prologue
		var act: Dictionary = acts[Game.ui_flags.story_act]
		(prologue.get_meta("title") as Label).text = "%s %s" % [str(act.icon), str(act.title)]
		(prologue.get_meta("scene") as Label).text = str(act.scene)
		var beats_lbl: RichTextLabel = prologue.get_meta("beats")
		beats_lbl.clear()
		for i in range(act.beats.size()):
			if i <= Game.ui_flags.story_beat:
				beats_lbl.append_text("▸ %s\n\n" % _training_prologue_line(str(act.get("id", "")), i, str(act.beats[i].text)))
				if str(act.beats[i].get("art", "")) == "clock":
					# LED 电子钟（story.json wake 幕；web 侧 .led-clock 红字黑底）
					beats_lbl.append_text("[bgcolor=#140907][color=#ff5c4d]  ▌ 2 0 0 1 - 0 9 - 0 3   0 6 : 5 8 ▐[/color][/bgcolor]\n\n")   # 审计：红字改压黑底（LED 样式；原红字压米色纸对比不足）
		var adv: Button = prologue.get_meta("adv")
		var is_last: bool = Game.ui_flags.story_act >= acts.size() - 1 and Game.ui_flags.story_beat >= act.beats.size() - 1
		adv.text = "醒来 · 开始本轮训练 →" if is_last else "继续 ▸"
	else:
		prologue.visible = false
	var autoplay: Button = prologue.get_meta("autoplay")
	var timer := $StoryAutoTimer as Timer
	autoplay.visible = Game.meta.get("life", 1.0) >= 2.0 and s.get("phase") == "story"
	if autoplay.visible:
		if timer.is_stopped() and not prologue.get_meta("autoplay_paused", false):
			timer.start()
	else:
		timer.stop()
		prologue.set_meta("autoplay_paused", false)
		autoplay.text = "暂停自动播放"
	# result 阶段 → 学段报告页
	if s.get("phase") == "result":
		if not $ResultLayer.visible and not $SchoolLayer.visible and not $EndingLayer.visible:
			_result_refresh($ResultLayer)
			$ResultLayer.visible = true
	else:
		$ResultLayer.visible = false
		if not $SchoolLayer.visible:
			$SchoolLayer.visible = false
	# 高二选科入口
	var track_layer := $TrackLayer
	var trk_now: Array = s.get("track") if s.get("track") is Array else []
	var track_week: bool = s.get("phase") == "daily" and Game.F.stage_of(s).get("trackChoose", false) == true and not s.get("settled")
	var change_btn: Button = top.get_meta("track_btn")
	change_btn.visible = track_week and trk_now.size() == 3 and not s.get("trackChanged")
	change_btn.disabled = float(s.get("sp", 0)) < 20.0
	change_btn.tooltip_text = "调整选科需要 20 积分"
	if track_week and trk_now.is_empty():
		if not track_layer.visible:
			track_layer.set_meta("change_mode", false)
			(track_layer.get_meta("sel") as Array).clear()
			for b in track_layer.get_meta("grid").get_children():
				b.set_pressed_no_signal(false)
			_refresh_track_btns(track_layer)
			track_layer.show()
	elif not (change_btn.visible and track_layer.get_meta("change_mode", false)):
		track_layer.hide()
	var week_btn: Button = bottom_btn($NarrBar, "week_btn")
	var settled := bool(s.get("settled", false))
	var active_week := str(s.get("phase")) in ["daily", "exam"]
	var neg_lock: bool = active_week and not settled and Game.F.has_unplaced_negative(s)
	var replaying := not _day_replay_summary.is_empty()
	week_btn.text = "盘面结算中…" if replaying else ("下一天 →" if settled else "结算今天")
	week_btn.disabled = not active_week or neg_lock or replaying
	# V13 日循环：tooltip 区分天结/周结落点（周末那天推进=并入周结进入下周）
	week_btn.tooltip_text = "还有未落位的负面习惯" if neg_lock else ("今天已结算——本周最后一天：点「下一天」并入周结、进入下周" if settled and _is_week_end(s) else ("今天已结算——点「下一天」进入明天" if settled else ""))
	# V12 批 2：托管按钮随结算态刷新（未结算可托管=先天结再推进；决策弹层出现时引擎自动停）
	var auto_b: Button = bottom_btn($NarrBar, "auto_btn")
	auto_b.disabled = not active_week or replaying
	auto_b.tooltip_text = "托管：连续「结算+推进」至多 5 天；遇到待选事件/冲动卡会停下等你处置（D9 确定性序列）" 
	# V11 R11-1/B6：高一章换课按钮显隐（每周 1 次免费；已用则置灰）
	# V13 修复批（视觉审计 V11）：喘息日（课表空）点换课必报错=按钮 enabled 与语义打架——rest/考试相位禁用
	var sid_now: String = str(s.get("stageId", "junior_y1"))
	var swap_b: Button = bottom_btn($NarrBar, "swap_btn")
	var dk_swap := str(Game.F.day_kind_of(s))
	swap_b.visible = sid_now == "senior_y1" and str(s.get("phase")) == "daily"
	swap_b.disabled = (s.get("weekSwapUsed") == true) or (s.get("settled") == true) or dk_swap == "rest"
	swap_b.tooltip_text = "周日喘息日无课可换——换课在教学日开放" if dk_swap == "rest" else ("本周免费换课已用（最多课时科 → 最少科平衡化）" if s.get("weekSwapUsed") == true else "系统建议：最多课时科 → 最少科平衡化（每周 1 次免费）")
	# 审计：拉杆剩余次数/锁盘态随状态刷新（重摇、跨天后墨牌数字与球面明暗同步）
	var lever_now: Node = get_node_or_null("Lever")
	if lever_now != null:
		lever_now.queue_redraw()
	# R5：行为池 chips + 消耗品使用条（右督导台动态区）
	_pool_refresh($Supervision)
	_consume_refresh($Supervision)
	_daylog_refresh($Supervision)   # V14 批2：今日流水折叠卡（计数随结算刷新）
	_exam_last_refresh($Supervision)   # V15 P1a：上次成绩折叠卡（考试日天结后抓取缓存）
	# V14 批3：考试族日开场播报——日 key 首见时旁白一条（仪式化补强；盘头徽标/剧场角标/考试底图常驻已有）
	if str(s.get("phase")) == "daily" and not s.get("settled"):
		var dk_a := str(Game.F.day_kind_of(s))
		if dk_a == "monthly" or dk_a == "final" or dk_a == "placement":
			var dkey := "W%dD%d" % [int(s.get("round", 1)), int(s.get("dayIndex", 1))]
			if _exam_day_key != dkey:
				_exam_day_key = dkey
				var nm_a: String = {"monthly": "月考日", "final": "期末考试日", "placement": "分班考日"}.get(dk_a, "")
				_show_stage_event("📝 今天是%s——盘上 📝 格=考题，今天结出成绩" % nm_a, "item")
	# V14 批3：Boss 预告页——真 Boss 大考（中考/高考）开局先看日程（每日科目/满分口径/紧张提示），点「开考」继续；
	# 仅 examType∈{zhongkao,gaokao} 触发——phase=exam 的非 Boss 夹具/模考不误弹（不抢顶层弹层、不拦结算主按钮）；
	# 读档进考试局再看一遍无害；非考试相位复位标记（下一场 Boss 重新预告）。
	# V15 P0(评审 1.5-j,帧 v15w2_08/10/19 实证):旧 else 分支只复位标记不关层——中考后 result→start_next_run
	# 全程残留遮挡(跨学段 6 相位+结局层被压);显隐改相位驱动单一来源:离开考试相位即强制关层。
	if str(s.get("phase")) == "exam" and (str(s.get("examType")) == "zhongkao" or str(s.get("examType")) == "gaokao"):
		if not _boss_preview_done:
			$BossPreviewLayer.visible = true
			_boss_preview_refresh($BossPreviewLayer)
	else:
		_boss_preview_done = false
		if $BossPreviewLayer.visible:
			$BossPreviewLayer.visible = false
	# V15 P0(learn_card 互斥续弹):选择/冲动层关闭 → state_changed → 此处续弹挂起的首获卡
	if not _learn_queue.is_empty() and not _learn_showing and not _modal_choice_open():
		_learn_pop_next()
	# R3 面板开着时同步刷新（state_changed 全量刷新链）
	if $ShopLayer.visible:
		_shop_refresh($ShopLayer)
	if $BagLayer.visible:
		_bag_refresh($BagLayer)
	if $MethodsLayer.visible:
		_methods_refresh($MethodsLayer)
	# V15 反馈⑤：新购物高亮标记清点——商城层已关＝右栏/消耗品条本拍已闪过（弹层遮挡期不清，
	# 保证玩家关掉商城后第一眼看到的是闪亮中的新购物）
	if not $ShopLayer.visible and not _new_purchase_ids.is_empty():
		_new_purchase_ids = []
	# V11 R11-3：选择事件卡弹出（choice_pending 非空时显示，确认后 game.choose_option 清空）
	var pend: Dictionary = Game.ui_flags.get("choice_pending") if Game.ui_flags.get("choice_pending") is Dictionary else {}
	if not replaying and not pend.is_empty() and not $ChoiceLayer.visible:
		_choice_show()
	elif (replaying or pend.is_empty()) and $ChoiceLayer.visible:
		$ChoiceLayer.visible = false
	# V12 批 2：冲动卡应对弹层（impulseChoice 待应对时弹出；ImpulseLayer 与 ChoiceLayer 互斥显隐）
	var ic: Dictionary = s.get("impulseChoice") if s.get("impulseChoice") is Dictionary else {}
	if not ic.is_empty() and ic.get("chosen") == null and not $ImpulseLayer.visible and not $ChoiceLayer.visible:
		_impulse_show()
	elif (ic.is_empty() or ic.get("chosen") != null) and $ImpulseLayer.visible:
		$ImpulseLayer.visible = false


## 工单标题归一：数据 name 自带类别前缀（「章目标·邻接布局」「周常·错题清零」）→「章目标：邻接布局」「周常：错题清零」，不重复类别词
func _quest_title_text(name: String) -> String:
	var sp := name.find("·")
	if sp < 0:
		return "章目标：%s" % name
	return "%s：%s" % [name.substr(0, sp).strip_edges(), name.substr(sp + 1).strip_edges()]


func bottom_btn(bottom: Control, key: String) -> Button:
	return bottom.get_meta(key)


func _show_sys_bubble(text: String) -> void:
	var right := $Supervision
	var bubble: Control = right.get_meta("bubble")
	var lbl: Label = bubble.get_meta("lbl")
	lbl.text = "督导仪：%s" % text
	# 修（UI 审计 2026-12-29）：此前从不置显——气泡永久不可见。现在显示并做一次短促弹入，提示「换了一句」
	if not bubble.is_inside_tree():
		return
	bubble.visible = true
	bubble.pivot_offset = Vector2(bubble.size.x * 0.5, bubble.size.y)
	bubble.scale = Vector2(0.94, 0.94)
	var tw := create_tween()
	tw.tween_property(bubble, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---- R3 背包网格格 / 待放置按钮（Godot Control 拖拽三件） ----
class BagCellBtn extends Button:
	var gx := 0
	var gy := 0
	var occupied_uid := ""
	signal drop_at(gx: int, gy: int, item_id: String)

	func _can_drop_data(_pos: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.get("bag_item", "") != "" and occupied_uid == ""

	func _drop_data(_pos: Vector2, data: Variant) -> void:
		if _can_drop_data(_pos, data):
			drop_at.emit(gx, gy, str(data.bag_item))


class StashBtn extends Button:
	var item_id := ""

	func _get_drag_data(_pos: Vector2) -> Variant:
		var lb := Label.new()
		lb.text = text
		lb.modulate = Color(1.0, 1.0, 1.0, 0.6)
		set_drag_preview(lb)
		return {"bag_item": item_id}


# ============ V14 批2：学会与看得到闭环（首获弹卡 / 学力面板 / 今日流水） ============

## 首获弹卡队列——同一拍可能来多条（周结算解锁方法+点亮习惯），当前张淡出后弹下一张
var _learn_queue: Array = []
var _learn_showing := false
var _learn_seq := 0   # V15 反馈①伴生修：获得卡命名序号——连弹时前卡 queue_free 延迟一帧仍持有旧名，后卡同名碰撞会被
                      # Godot 改写成匿名 @PanelContainer@N(实测帧转储)，递增序号永不碰撞、检测契约稳定
var _exam_day_key := ""   # V14 批3：考试族日开场播报去重键（W{r}D{d}）
var _boss_preview_done := false   # V14 批3：Boss 预告页本局已看标记（UI 本地量，不写 state——sim/parity 零涉）
var _fit_pending: Control = null   # V15 P0：短弹层高度自适应待执行层（_process 次帧兜底）
var _chips_hab_open := false   # V15 P1b：右栏习惯区折叠态（>6 枚默认折叠）
var _new_purchase_ids: Array = []   # V15 反馈⑤：新购物首现高亮标记——购买拍记入，商城层关闭后的首拍右栏/背包闪亮即清


func _show_learn_card(card: Dictionary) -> void:
	_learn_queue.append(card)
	if _learn_showing:
		return
	_learn_pop_next()


## V15 P0(评审 1.5-b,帧 v15_walk_choice_phone):learn_card 盖住周事件选项区——
## choice_pending / impulseChoice 在场时弹卡挂起,选择层关闭后由 _refresh 续弹。
## 按 ui_flags+state 判(emit 时选择层可能尚未 visible,层可见性会滞后一拍)
func _modal_choice_open() -> bool:
	var cp = Game.ui_flags.get("choice_pending")
	if cp is Dictionary and not (cp as Dictionary).is_empty():
		return true
	var ic = Game.state.get("impulseChoice")
	if ic is Dictionary and not (ic as Dictionary).is_empty() and (ic as Dictionary).get("chosen") == null:
		return true
	return false


func _learn_pop_next() -> void:
	if _learn_queue.is_empty():
		_learn_showing = false
		return
	if _modal_choice_open():
		_learn_showing = false   # 队列挂起;选择层关闭后的 state_changed → _refresh 续弹
		return
	_learn_showing = true
	var card: Dictionary = _learn_queue.pop_front()
	var kind: String = str(card.get("kind", ""))
	var id := str(card.get("id", ""))
	var title := ""
	var body_txt := ""
	var foot := ""
	if kind == "method":
		var m: Dictionary = Game.F.METHODS.get(id, {})
		title = "🎓 方法解锁：%s" % str(m.get("name", id))
		body_txt = str(m.get("desc", ""))
		if m.get("unlock") is Dictionary and str(m.unlock.get("desc", "")) != "":
			body_txt += "\n解锁方式：%s" % str(m.unlock.desc)
		if bool(card.get("epiphany")):
			# V15 反馈②（如何获得）：顿悟通道的实例来源与静态解锁条件不同——静态行说明常规路径，本行说明本次来源
			body_txt += "\n获得来源：顿悟进度攒满（任务/章目标奖励的顿悟点自动解锁）"
		foot = "已入方法库——到「方法」面板佩戴后全局生效"
	elif kind == "habit":
		var h: Dictionary = Game.F.HABITS.get(id, {})
		title = "💡 习惯点亮：%s" % str(h.get("name", id))
		body_txt = str(h.get("desc", ""))
		if str(h.get("how", "")) != "":
			body_txt += "\n点亮方式：%s" % str(h.get("how", ""))
		# V15 反馈②（如何获得）：写明实例来源行为（抽卡入池→盘面落位→累计点亮）；通用习惯无源行为，保留原口径
		var src_b: Dictionary = Game.F.BEHAVIORS.get(id, {})
		foot = "源行为「%s」已入行为池——抽卡定向供给落位，累计可升档" % str(src_b.get("name", id)) \
			if not src_b.is_empty() else "其源行为已加入行为池——盘面落位累计可升档"
	elif kind == "semester":
		# V14 批3：开学演出——学期切换此前零提示（「玩很久一直初一」感知根因之一），弹学期卡补仪式感
		var st0: Dictionary = Game.state
		var unit0: Dictionary = Game.F.unit_of(st0)
		var days_n := int(Game.F._unit_days(unit0, str(st0.get("stageId", ""))))
		var sem0 := "上" if int(Game.F._or0(st0.get("unitIndex"))) == 0 else "下"
		title = "📅 %s·%s学期开学" % [str(Game.F.stage_of(st0).get("name", "")), sem0]
		body_txt = "新学期共 %d 个天回合——月考在第 3 周，期末在学期最后一周；天结出分看盘头读数窗" % days_n
		foot = "顶栏日期常驻可查进度；学期末结算后升学"
	elif kind == "ach":
		# V14 批5：成就解锁卡——结局首解（重复达成不弹），接 learn_card 弹出
		title = "🏆 成就解锁：%s" % str(card.get("name", ""))
		body_txt = str(card.get("desc", ""))
		foot = "第 %s 世达成 · 已入结局图鉴" % str(card.get("life", 1))
	else:
		var e: Dictionary = Game.F.BAG_EQUIPS.get(id, {})
		title = "🎒 装备入手：%s" % str(e.get("name", id))
		body_txt = _equip_desc(e)
		body_txt += "\n获得来源：商城购买"   # V15 反馈②（如何获得）：装备卡唯一发卡通道=商城购买（main_ui 购买回调）
		foot = "到「背包」放进格子才常驻生效"
	var panel := PanelContainer.new()
	_learn_seq += 1
	panel.name = "LearnCard%d" % _learn_seq   # V15 反馈①伴生修:递增序号(旧「队列长度+1」在连弹时同名碰撞→匿名化)
	panel.custom_minimum_size = Vector2(360, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf3df")
	sb.border_color = Color("c9a44a")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0.5, 0.4, 0.1, 0.35)
	sb.shadow_size = 8
	panel.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)
	_label(vb, title, 17, Color("79551d"))
	var bl := _label(vb, body_txt, 13, C_INK)
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# V15 反馈①（看不到下边框）：autowrap 标签在「入树同步帧」按 ~1px 可用宽计算换行——40 字正文被拆成
	# ~100 行 → 瞬态最小高 ~1600px，PanelContainer 入树即取该值为 size 且非容器父节点下永不回缩
	# （打点实测：入树帧 min=(1,1080)→size(360,1658)，次帧 min 回落 41 但 size 滞留）——卡下半成
	# 空白面板一直铺到屏幕外，底边框出屏、foot 行被裁。修法：给正文标签固定卡内净宽 324（360-左右边距
	# 36），wrap 首帧即按真实宽算，入树 size=内容 min（实测 118/长文 161），底部边框回屏。同款模式
	# 全库扫描：其余 autowrap 均在容器内（容器每布局趟回缩自愈），仅此卡直挂 Main 需显式锚宽。
	bl.custom_minimum_size = Vector2(324.0, 0.0)
	_label(vb, foot, 12, C_GRAY)
	add_child(panel)
	panel.position = Vector2((size.x - 380.0) * 0.5, 120.0)
	panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.15)
	tw.tween_interval(2.2)
	tw.tween_property(panel, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func():
		panel.queue_free()
		_learn_pop_next())
	panel.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			tw.kill()
			panel.queue_free()
			_learn_pop_next())
	_sfx("habit")


## 九科学力面板（V14 批2：「各科知识在哪看」——顶栏 📊 学力按钮进）
func _build_knowledge(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf6ec")
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = C_INK
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 24)
	vb.add_child(head)
	_label(head, "📊 九科学力", 22)
	var head_sp := Control.new()
	head_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(head_sp)
	var close_btn := _button(head, "✕ 关闭", 14, C_RED, Color("fffdf8"))
	close_btn.pressed.connect(func(): layer.visible = false)
	var tip_lbl := _label(vb, "", 12, C_GRAY)
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(list)
	vb.add_child(sc)
	layer.set_meta("klist", list)
	layer.set_meta("ktip", tip_lbl)


func _knowledge_layer_refresh(layer: Control) -> void:
	var F = Game.F
	var s: Dictionary = Game.state
	var list: VBoxContainer = layer.get_meta("klist")
	for c in list.get_children():
		c.queue_free()
	var know: Array = F.get_knowledge(s)
	for x in know:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var sub: Dictionary = F.SUBJECTS.get(str(x.subject), {})
		_label(row, "%s %s" % [str(sub.get("icon", "")), str(sub.get("name", x.subject))], 14)
		var lv_lbl := _label(row, str(x.key), 14, Color("8a6a1c"))
		lv_lbl.custom_minimum_size = Vector2(28, 0)
		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 1.0
		bar.value = float(x.progress)
		bar.custom_minimum_size = Vector2(150, 14)
		bar.show_percentage = false
		row.add_child(bar)
		var next_txt := "满档" if x.nextExp == null else str(int(float(x.nextExp)))
		var exp_lbl := _label(row, "%d / %s" % [int(float(x.exp)), next_txt], 12, C_GRAY)
		exp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(row)
	var tip: String = "档位=该科答题确认率基线；经验来自上课/自习/答题/复习落位——考试出分看盘头读数窗"
	if str(s.get("phase")) == "daily" and s.get("lastSummary") is Dictionary and s.lastSummary.has("knowledgeGains"):
		tip = _knowledge_text(s.lastSummary) + "\n" + tip
	(layer.get_meta("ktip") as Label).text = tip


## 今日流水折叠卡（V14 批2：「当天应有个日志可折叠」——结算后回看当日全部 lines）
func _daylog_refresh(right: Control) -> void:
	if not right.has_meta("log_body"):
		return
	var head: Button = right.get_meta("log_head")
	var body: VBoxContainer = right.get_meta("log_body")
	for c in body.get_children():
		c.queue_free()
	var s: Dictionary = Game.state
	var lines: Array = []
	if str(s.get("phase")) == "daily" and s.get("settled") and s.get("lastSummary") is Dictionary:
		var ls: Dictionary = s.lastSummary
		if ls.get("lines") is Array:
			lines = ls.lines
	if lines.is_empty():
		head.text = "（今天还没结算）"
		body.visible = false
		return
	head.text = "%d 条 · ▾ 收起" % lines.size() if body.visible else "%d 条 · ▸ 展开" % lines.size()
	for l in lines:
		if not l is Dictionary:
			continue
		var txt := str(l.get("text", ""))
		if txt == "":
			continue
		var row_h := HBoxContainer.new()
		row_h.add_theme_constant_override("separation", 4)
		_label(row_h, _note_icon(str(l.get("type", "info"))), 11, C_GRAY)
		var tl := _label(row_h, txt, 11, C_INK)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(row_h)
	# V15 P1c②（评审 1.2-c）：今日流水卡尾部的加成归因完整版（演算带尾部行为其紧凑串；纯读聚合零引擎）
	var b3: Array = _bonus_top3_detail(s)
	if not b3.is_empty():
		var h3 := _label(body, "✨ 本日加成来源 top3（按生效强度，≈）", 11, C_GOLD_TX)
		h3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		for it in b3:
			var r3 := HBoxContainer.new()
			r3.add_theme_constant_override("separation", 4)
			_label(r3, str(it.icon), 11, C_GRAY)
			var tl3 := _label(r3, "%s——%s" % [str(it.name), str(it.why)], 11, C_INK)
			tl3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tl3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			body.add_child(r3)


## 流水行 type → 图标（与剧场小人 _spawn_stage_actor 的 icon 分支同源）
func _note_icon(t: String) -> String:
	match t:
		"method":
			return "🧭"
		"replace":
			return "🔄"
		"negative":
			return "💢"
		"habit":
			return "🌱"
		"event":
			return "🎪"
		"stat":
			return "📊"
		"prep":
			return "🎒"
		"course":
			return "📚"
		"state":
			return "✨"
		"impulse":
			return "⚡"
		"absorb":
			return "📖"
		"exam":
			return "🎓"
		_:
			return "·"


## Boss 预告页（V14 批3：进考试局先看日程——报告#8/Slice&Dice 敌意透明；数据全读 state 纯展示零引擎）
func _build_boss_preview(layer: Control) -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("1a140e")   # 大考墨底金字——仪式感
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = Color("c9a44a")
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	card.add_theme_stylebox_override("panel", sb)
	layer.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)
	var title := _label(vb, "", 22, Color("f5edd9"))
	layer.set_meta("bp_title", title)
	var body := _label(vb, "", 14, Color("e8dcc0"))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layer.set_meta("bp_body", body)
	var warn_lbl := _label(vb, "", 13, Color("ff9d8f"))
	warn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layer.set_meta("bp_warn", warn_lbl)
	var tip_lbl := _label(vb, "答题池手牌每回合补充；「检查」提升已解题确认度，「思考」降难度档；📌 已解不可逆", 12, Color("b8ab90"))
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var foot := HBoxContainer.new()
	vb.add_child(foot)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)
	var go_btn := _button(foot, "开考 ▸", 16, C_RED, Color("fffdf8"))
	go_btn.pressed.connect(func():
		layer.visible = false
		_boss_preview_done = true)
	layer.set_meta("bp_go", go_btn)


func _boss_preview_refresh(layer: Control) -> void:
	var s: Dictionary = Game.state
	var F = Game.F
	var et := str(s.get("examType", "final"))
	(layer.get_meta("bp_title") as Label).text = "📝 %s · %d 天连打" % [_exam_type_name(et), int(s.get("maxRound", 6))]
	var per: Array = s.get("examPerDay", []) if s.get("examPerDay") is Array else []
	var day_rows: Array = []
	for i in range(per.size()):
		var pid := str(per[i])
		if pid == "pe":
			day_rows.append("第 %d 天：体育中考（体力判定，零解题）" % (i + 1))
			continue
		var nm: String = str(F.SUBJECTS.get(pid, {}).get("name", ""))
		if nm == "":
			nm = str(F.COURSES.get(pid, {}).get("name", pid))
		day_rows.append("第 %d 天：%s" % [(i + 1), nm])
	var body_txt := "每日科目安排：\n" + "\n".join(day_rows)
	body_txt += "\n\n满分口径：%d 分（随科目数与天数缩放）；天结判卷出分" % int(s.get("examFull", 0))
	(layer.get_meta("bp_body") as Label).text = body_txt
	var warn := ""
	var stress_now := float(s.get("stats", {}).get("stress", 0.0)) if s.get("stats") is Dictionary else 0.0
	if stress_now > 70.0:
		warn = "⚠ 压力 %d > 70：开局答题池正向卡全变「紧张」——先想办法降压力再进考场" % int(stress_now)
	(layer.get_meta("bp_warn") as Label).text = warn


## V15 P1a(评审 1.2-a):最近一次考试成绩缓存——「演出即蒸发」的回看锚。
## 抓取:daily+settled 且 lastSummary.lines 含 type=="exam" 行(判卷产物:🔤逐科聚合/📊学力快照/🔖弱科复盘;
## 月考无 🎓 收口行,🎓 只在 final/placement——判据按 type 不按文案,探针 _v15_q_dbg 实证);
## 缓存 UI 进程内(不写存档/sim 零涉),重开游戏丢失可接受(诉求=考完随时回看,非跨会话)。
var _exam_last: Dictionary = {}


func _exam_last_refresh(right: Control) -> void:
	if not right.has_meta("exlast_body"):
		return
	var s: Dictionary = Game.state
	if str(s.get("phase")) == "daily" and s.get("settled") and s.get("lastSummary") is Dictionary:
		var ls: Dictionary = s.lastSummary
		var ex_lines: Array = []
		if ls.get("lines") is Array:
			for l in ls.lines:
				if l is Dictionary and str(l.get("type")) == "exam":
					ex_lines.append(l)
		if not ex_lines.is_empty():
			var dk := str(Game.F.day_kind_of(s))
			_exam_last = {"kind": {"monthly": "月考", "final": "期末", "placement": "分班考"}.get(dk, dk),
				"when": "W%d·D%d" % [int(s.get("round", 1)), int(s.get("dayIndex", 1))],
				"lines": ex_lines.duplicate(true)}
	var head: Button = right.get_meta("exlast_head")
	var body: VBoxContainer = right.get_meta("exlast_body")
	for c in body.get_children():
		c.queue_free()
	if _exam_last.is_empty():
		head.text = "【📈 上次成绩】（还没有考试成绩）"
		body.visible = false
		return
	var tag := "%s（%s）" % [str(_exam_last.kind), str(_exam_last.when)]
	head.text = tag + ("· ▾ 收起" if body.visible else "· ▸ 展开")
	for l in (_exam_last.get("lines") as Array):
		var row_h := HBoxContainer.new()
		row_h.add_theme_constant_override("separation", 4)
		var txt := str((l as Dictionary).get("text", ""))
		_label(row_h, "🎓" if txt.begins_with("🎓") else "📊", 11, C_GRAY)
		var tl := _label(row_h, txt, 11, C_INK)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(row_h)
