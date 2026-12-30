class_name TheaterStage
extends Control
## 小剧场舞台组件(独立批 2026-12-30):AI 生图场景背景层。
##
## 职责:剧场带「背后那张画」——静态场景(1024² 方图,COVERED 自动中带裁切)
## 或 sprite sheet 帧动画(竖排 5 行切帧,1024×204,3.2fps 慢循环微妙动态)。
## 飘字/横幅/感叹号/跳过 overlay/演出队列等演出逻辑仍在 main_ui.gd
## (_spawn_stage_actor / _spawn_stage_banner / _play_stage*),本组件不碰。
##
## 接线(main_ui.gd 合并后 follow-up,本批未动该文件):
##   var stage := TheaterStage.new()
##   var body: Control = stage.build_into(box)      # box = TheaterBox 面板
##   stage.set_scene_for_event("course", "math", "", "junior_y1", false, day_kind, month)
## 原任务: 替代 _build_theater 中 bg TextureRect / warm / dim_tex / body 四段;
## 其余(meta body/playing/text、Timer、点击跳过)由接线方照旧挂 box。
## 剧场扩容接线批(#17+补图批):场景选路两层——产线 16 张 6:1 图(theater_scene_map.gd
## 常量表,月分/课型/节点/日类型映射)+ 既有 10 张生图场景兜底(回退链不断)。

const SCENE_DIR := "res://assets/theater/"
const FALLBACK_STATIC := "res://assets/classroom_wide.png"

## 产线场景映射表(剧场扩容接线批 #17+考试族补图批):16 张 6:1 图常量+纯函数选路,
## set_scene_for_event 先查表命中用新图,未命中回退既有 10 张生图场景(链不断)
const SceneMapScript := preload("res://scripts/ui/theater_scene_map.gd")

## 静态场景 id(assets/theater/<id>.png,1024² 方图)
const STATIC_SCENES := [
	"classroom_listen",   # 初中白天课堂(默认)
	"classroom_exam",     # 考试
	"gate_dusk",          # 放学前
	"evening_study",      # 高中晚自习(静态)
	"prize_award",        # 获奖/好评
]

## 帧动画场景 id(assets/theater/<id>/frame_00..04.png,竖排 5 行 sheet 切帧)
const SHEET_SCENES := [
	"chalk_dust",         # 上课:粉笔灰飘+头部轻晃
	"rain_window",        # 雨天:雨滴滑窗+窗帘摆
	"sports_day",         # 运动会:彩旗飘+人物奔跑
	"festival_stage",     # 文艺汇演:彩带飘+人群起伏
	"evening_lamp",       # 晚自习:台灯光晕呼吸
]
const SHEET_ROWS := 5
const SHEET_FRAME_W := 1024
const SHEET_FRAME_H := 204
const SHEET_FPS := 3.2   # 微妙动态:慢速循环,不做快闪

## 晚自习感学段(course 夜感切换用)
const SENIOR_NIGHT_IDS := ["senior_y2", "senior_y3"]

## 当前场景 id(verify 断言用;"" = 未设置)
var current_scene_id := ""
## sheet 播放帧率(可调)
var fps := SHEET_FPS

var _scene_layer: Control
var _anim: AnimatedSprite2D
var _static_bg: TextureRect
var _body: Control


## 建进剧场带面板:场景层(底)+ 暖压暗 + 上下渐变 + 演出叠层 body(顶)。
## 视觉层序与原 main_ui._build_theater 一致;返回 body 供接线方挂演出件。
func build_into(box: Control) -> Control:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 场景层(静态 TextureRect / AnimatedSprite2D 二选一,由 set_scene 决定)
	_scene_layer = Control.new()
	_scene_layer.name = "SceneLayer"
	_scene_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scene_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_layer.clip_contents = true
	add_child(_scene_layer)
	# 轻压暗+暖色调(复刻原 warm ColorRect,保证叠层可读)
	var warm := ColorRect.new()
	warm.name = "WarmDim"
	warm.color = Color(0.12, 0.08, 0.04, 0.16)
	warm.set_anchors_preset(Control.PRESET_FULL_RECT)
	warm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(warm)
	# 上下压暗渐变(复刻原 dim_tex:顶 .30 / 底 .24,中段透明)
	var dim_tex := TextureRect.new()
	dim_tex.name = "EdgeDim"
	var dg := Gradient.new()
	dg.colors = PackedColorArray([Color(0.12, 0.08, 0.04, 0.30), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.12, 0.08, 0.04, 0.24)])
	dg.offsets = PackedFloat32Array([0.0, 0.24, 0.72, 1.0])
	var dgt := GradientTexture2D.new()
	dgt.gradient = dg
	dgt.fill_from = Vector2(0, 0)
	dgt.fill_to = Vector2(0, 1)
	dgt.width = 32
	dgt.height = 64
	dim_tex.texture = dgt
	dim_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim_tex.stretch_mode = TextureRect.STRETCH_SCALE
	dim_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim_tex)
	# 演出叠层(飘字/横幅/小人挂这——接线方持有)
	_body = Control.new()
	_body.name = "StageBody"
	_body.set_anchors_preset(Control.PRESET_FULL_RECT)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	# 场景尺寸变化(首帧布局/窗口缩放)→ sheet 重算 cover 缩放
	item_rect_changed.connect(_layout_scene)
	box.add_child(self)
	return _body


## 切场景:id ∈ PROD_SCENES → 产线 6:1 静态图(art_prod/theater/);
## id ∈ SHEET_SCENES → AnimatedSprite2D 帧动画(循环);
## id ∈ STATIC_SCENES → 静态 TextureRect;
## 资产缺失 → 宽幅教室 fallback → 什么都不画(纯色底由面板 StyleBox 兜)。
func set_scene(id: String) -> void:
	_clear_scene_layer()
	current_scene_id = id
	var prod_path := ""
	if SceneMapScript.PROD_SCENES.has(id):
		prod_path = SceneMapScript.PROD_DIR + id + ".png"
	if prod_path != "" and ResourceLoader.exists(prod_path):
		_show_static(prod_path)   # 产线命中(优先于同名旧场景:sports_day/gate_dusk 两代同名,新图胜出;产线图缺失则继续下探旧链,回退不断)
	elif SHEET_SCENES.has(id) and _sheet_frames_exist(id):
		_show_sheet(id)
	elif ResourceLoader.exists(SCENE_DIR + id + ".png"):
		_show_static(SCENE_DIR + id + ".png")
	elif ResourceLoader.exists(FALLBACK_STATIC):
		current_scene_id = "classroom_wide"
		_show_static(FALLBACK_STATIC)
	_layout_scene()


## 按演出要素选场景(映射规则,verify_theater_stage 逐条断言):
##   pe 课 / 运动会 → sports_day(sheet)
##   course·高中晚感学段 → evening_lamp(sheet);course 其余 → chalk_dust(sheet)
##   事件·坏结局 → rain_window(sheet);事件其余 → festival_stage(sheet)
##   prep(放学前) → gate_dusk;考试 → classroom_exam
##   negative/bad → rain_window(sheet);好评事件 → prize_award
##   fallback → senior 静态 evening_study / 其余 classroom_listen
func pick_scene_id(type: String, subject: String, tone: String, stage_id: String, is_exam: bool) -> String:
	if is_exam:
		return "classroom_exam"
	if subject == "pe":
		return "sports_day"
	if type == "course":
		return "evening_lamp" if SENIOR_NIGHT_IDS.has(stage_id) else "chalk_dust"
	if type == "event":
		if tone == "bad":
			return "rain_window"
		return "festival_stage"
	if type == "prep":
		return "gate_dusk"
	if type == "negative" or tone == "bad":
		return "rain_window"
	if type == "habit" and tone == "good":
		return "prize_award"
	return "evening_study" if SENIOR_NIGHT_IDS.has(stage_id) else "classroom_listen"


## 组合:先算 id 再切。接线方一行调用。
## 剧场扩容接线批(#17):新增可选 day_kind(V13 日类型)/month(era_month 月分)——
## 先查产线映射表(TheaterSceneMap.pick_prod_id),命中 → 产线 6:1 新图;
## 未命中/产线图缺失 → 回退 pick_scene_id 既有 10 张生图链(考试日族
## exam/final/monthly/placement 视同 is_exam;补图批起考试族命中产线考试图,缺图下探旧链 classroom_exam 兜底,链不断)。
## 默认参保持旧五参调用兼容(verify/截图桥不破)。
func set_scene_for_event(type: String, subject: String, tone: String, stage_id: String, is_exam: bool, day_kind: String = "", month: int = 0) -> void:
	var pid: String = SceneMapScript.pick_prod_id(type, subject, tone, stage_id, day_kind, month)
	if pid != "" and ResourceLoader.exists(SceneMapScript.PROD_DIR + pid + ".png"):
		set_scene(pid)
		return
	set_scene(pick_scene_id(type, subject, tone, stage_id, is_exam or SceneMapScript.is_exam_kind(day_kind)))


## 播/停 sheet 动画(静态场景无操作)。跳过演出不撤背景,无需接。
func set_playing(on: bool) -> void:
	if _anim != null:
		if on:
			_anim.play("idle")
		else:
			_anim.stop()


# ---- 内部 ----

func _show_static(path: String) -> void:
	_static_bg = TextureRect.new()
	_static_bg.name = "StaticScene"
	_static_bg.texture = load(path)
	_static_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_static_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_static_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_static_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_layer.add_child(_static_bg)


func _show_sheet(id: String) -> void:
	var frames := SpriteFrames.new()
	frames.add_animation("idle")
	frames.set_animation_speed("idle", fps)
	frames.set_animation_loop("idle", true)
	for i in range(SHEET_ROWS):
		var p := "%s%s/frame_%02d.png" % [SCENE_DIR, id, i]
		if not ResourceLoader.exists(p):
			continue
		frames.add_frame("idle", load(p))
	_anim = AnimatedSprite2D.new()
	_anim.name = "SheetAnim"
	_anim.sprite_frames = frames
	_anim.centered = true   # Node2D 无 GUI 输入参与,拦截由 _scene_layer 包办
	_scene_layer.add_child(_anim)
	_anim.play("idle")


func _layout_scene() -> void:
	if _anim == null:
		return
	# AnimatedSprite2D 手动 cover:满铺场景层,超出裁切(clip_contents)
	var sz := _scene_layer.size
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	var s: float = max(sz.x / float(SHEET_FRAME_W), sz.y / float(SHEET_FRAME_H))
	_anim.scale = Vector2(s, s)
	_anim.position = sz / 2.0


func _sheet_frames_exist(id: String) -> bool:
	for i in range(SHEET_ROWS):
		if not ResourceLoader.exists("%s%s/frame_%02d.png" % [SCENE_DIR, id, i]):
			return false
	return true


func _clear_scene_layer() -> void:
	_anim = null
	_static_bg = null
	if _scene_layer == null:
		return
	for c in _scene_layer.get_children():
		_scene_layer.remove_child(c)
		c.free()   # 立即释放:同帧连续 set_scene 时新节点可复用同名(queue_free 会占名一帧)
