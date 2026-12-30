extends RefCounted
class_name TheaterSceneMap
## 小剧场产线场景映射表(剧场扩容接线批 #17,2026-12-31)。
##
## 职责:16 张 6:1 产线静态图(assets/art_prod/theater/)的选路常量 + 纯函数
## (12 张基础批 + 4 张考试族补图批 2026-12-31)。
## theater_stage.set_scene_for_event 先查本表:命中 → 用产线新图;
## 未命中(返回 "")→ 回退既有 10 张生图场景(pick_scene_id 链,不得断裂)。
## 映射输入 = V13 日循环状态:era_month(state) 月分 / day_kind_of(state) 日类型
## (teach/review/rest/monthly/final/placement/exam)+ 演出线要素(type/subject/tone/学段)。
## 边界:零 engine.gd 改动、零平衡改动、不碰 rng——本文件只读常量与纯函数,
## verify_theater_stage 对每条映射逐条断言(月份→场景/课型→场景/节点→场景/日类型→场景)。

## 产线场景目录(与既有生图目录 res://assets/theater/ 并存,只引用不修改)
const PROD_DIR := "res://assets/art_prod/theater/"

## 产线场景注册表(16 张,1536×~256 ≈ 6:1 静态图;verify 逐张断言存在+尺寸):
##   四季教室上课(按月分变体) / 科目课型 / 时段节点 / 考试族(美术补图批 2026-12-31)
const PROD_SCENES := [
	"classroom_spring",    # 春季教室(3-5 月)
	"classroom_summer",    # 夏季教室(6-8 月)
	"classroom_autumn",    # 秋季教室(9-11 月)
	"classroom_winter",    # 冬季教室(12-2 月)
	"lesson_math",         # 数学课
	"lesson_english",      # 英语课
	"lab_science",         # 实验课(物理/化学/生物)
	"library_study",       # 图书馆自习(复习日/喘息日)
	"evening_selfstudy",   # 晚自习(senior_y2/y3 晚感学段)
	"gate_dusk",           # 放学大门黄昏(prep 放学前)
	"award_stage",         # 颁奖(习惯好评)
	"sports_day",          # 运动会(pe 课)
	"exam_monthly",        # 月考(monthly 日)
	"exam_final",          # 期末(final 日)
	"exam_zhongkao",       # 中考(placement 分班考/junior Boss exam)
	"exam_gaokao",         # 高考(senior Boss exam)
]

## 月分→四季教室变体:3-5 春 / 6-8 夏 / 9-11 秋 / 12-2 冬(纯函数,verify 逐月断言)
static func season_scene_of_month(month: int) -> String:
	if month >= 3 and month <= 5:
		return "classroom_spring"
	if month >= 6 and month <= 8:
		return "classroom_summer"
	if month >= 9 and month <= 11:
		return "classroom_autumn"
	return "classroom_winter"   # 12 / 1 / 2 月(含越界防御)

## 科目→课型场景;无产线图的科目(chinese/politics/history/geography 等)不入表
## → course 线落四季教室月分变体(数学课/英语课/实验课/图书馆自习按节点另选)
const SUBJECT_SCENE := {
	"math": "lesson_math",
	"english": "lesson_english",
	"physics": "lab_science",
	"chemistry": "lab_science",
	"biology": "lab_science",
}

## 考试日族(V13 日类型):月考/期末/分班考/Boss 考试同族;
## 补图批(2026-12-31)起考试族命中产线考试图(exam_scene_of),图缺失仍下探旧链 classroom_exam 兜底
const EXAM_DAY_KINDS := ["exam", "final", "monthly", "placement"]

static func is_exam_kind(day_kind: String) -> bool:
	return EXAM_DAY_KINDS.has(day_kind)

## 考试日族→产线考试场景(补图批映射,纯函数,verify 逐条断言):
##   monthly → exam_monthly;final → exam_final;
##   placement(高一 S7 W1D1 分班考,任务口径) → exam_zhongkao;
##   exam(Boss)按学段分流:junior=中考 → exam_zhongkao / senior=高考 → exam_gaokao
##   (senior_y1/y2 无 exam Boss unit,exam+senior 组合只可能是高三高考;识别不了返回 "" 走旧回退)
static func exam_scene_of(day_kind: String, stage_id: String) -> String:
	match day_kind:
		"monthly":
			return "exam_monthly"
		"final":
			return "exam_final"
		"placement":
			return "exam_zhongkao"
		"exam":
			return "exam_gaokao" if is_senior(stage_id) else "exam_zhongkao"
	return ""

static func is_senior(stage_id: String) -> bool:
	return str(stage_id).begins_with("senior")

## 高中晚感学段(与 theater_stage.SENIOR_NIGHT_IDS 同值;晚自习节点选路用)
const SENIOR_NIGHT_IDS := ["senior_y2", "senior_y3"]

static func is_senior_night(stage_id: String) -> bool:
	return SENIOR_NIGHT_IDS.has(stage_id)


## 产线选路总入口(纯函数):命中返回产线 id;未命中返回 ""(回退既有 10 张生图链)。
## 优先级镜像旧 pick_scene_id 链(exam > pe > course > event > prep > negative/bad
## > habit 好评 > 学段默认),日类型作为全天上下文插在考试族之后:
##   ① 考试日族(exam/final/monthly/placement) → 产线考试图 exam_scene_of(补图批;图缺失由 theater_stage 下探旧链 classroom_exam 兜底)
##   ② pe → sports_day(运动会节点)
##   ③ habit+good → award_stage(颁奖节点)
##   ④ review/rest(复习/喘息日) → library_study(图书馆自习;日类型规则)
##   ⑤ course:senior_y2/y3 → evening_selfstudy(晚自习节点)
##            科目入表 → lesson_math/lesson_english/lab_science(课型场景)
##            其余科目 → classroom_<月分四季>(四季教室上课变体)
##   ⑥ event → ""(回退 festival_stage/rain_window;产线无对应情绪图)
##   ⑦ prep → gate_dusk(放学大门黄昏节点)
##   ⑧ negative/tone=bad → ""(回退 rain_window)
##   ⑨ senior_y2/y3 默认(behavior/stat/method 等其余线) → evening_selfstudy
##   ⑩ 其余 → ""(回退 classroom_listen 等)
static func pick_prod_id(type: String, subject: String, tone: String, stage_id: String, day_kind: String, month: int) -> String:
	if is_exam_kind(day_kind):
		return exam_scene_of(day_kind, stage_id) # 考试日族:产线考试图(缺图由 set_scene_for_event 下探旧链兜底)
	if subject == "pe":
		return "sports_day"
	if type == "habit" and tone == "good":
		return "award_stage"
	if day_kind == "review" or day_kind == "rest":
		return "library_study"
	if type == "course":
		if is_senior_night(stage_id):
			return "evening_selfstudy"
		if SUBJECT_SCENE.has(subject):
			return SUBJECT_SCENE[subject]
		return season_scene_of_month(month)
	if type == "event":
		return "" # 回退 festival_stage / rain_window
	if type == "prep":
		return "gate_dusk"
	if type == "negative" or tone == "bad":
		return "" # 回退 rain_window
	if is_senior_night(stage_id):
		return "evening_selfstudy"
	return ""
