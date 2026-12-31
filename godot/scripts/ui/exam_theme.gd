extends RefCounted
class_name ExamTheme
## 考试主题常量表(V13 修复批 C 项,2026-12-31;制作人拍板 UI 主题层)。
##
## 职责:初高中考试态配色集中在一张常量表(参照 habit_badge_map.gd 独立常量文件模式),
## 不散落 magic color。初中考试态=明快蓝白校服感;高中=深色夜自习冲刺感。
## 应用面(随 Game.F 学段 stageId junior_y*/senior_y* 切换):
##   ① 考试板配色——phase=exam 棋盘格底/描边/字色(board_cell.gd 静态 exam_stage 接线)
##   ② 考试仪表盘底色——main_ui 考试统计面板(bg/border)
##   ③ 考试结算公式行——旁白条(narrbar)考试局底色变体
##   ④ 考试日历格——顶栏学期日历(stage_lbl)考试日强调字色
##   ⑤ 读数窗边框——考试局 readout 描边
## 边界:零 engine 改动、零平衡改动、不碰 rng、不碰美术资产——本文件只读常量与纯函数。
## 日常态(daily)不套主题:羊皮纸暖色系保持不变。

## 主题值表(两学段)。色值用 hex 字符串存,theme() 取用时转 Color——常量保持可读。
const THEMES := {
	"junior": {
		"name": "明快蓝白 · 校服",
		"cell_bg": "e3edf8",        # 考试板行为牌底(明快蓝白)
		"question_bg": "eaf1fa",    # 题格底(比行为牌更亮的蓝白)
		"empty_bg": "d8e4f2",       # 空格底
		"border": "4a7ab5",         # 格描边(校服蓝)
		"ink": "1e2a3a",            # 格上文字(深墨蓝)
		"panel_bg": "dfeaf6",       # 考试仪表盘底色
		"panel_border": "3f6ea6",   # 仪表盘描边
		"narrbar": "1e3a5f",        # 结算公式行(旁白条)底色——深蓝校服夜
		"accent": "2c6cb0",         # 强调色(考试日历格/条形填充)
		"bar_fill": "3f7fc0",       # 体力/逻辑真条形填充
		"bar_track": "c5d8ec",      # 条形轨道底
	},
	"senior": {
		"name": "深色夜自习 · 冲刺",
		"cell_bg": "232a3d",        # 行为牌底(夜自习深蓝黑)
		"question_bg": "1f2536",    # 题格底
		"empty_bg": "181d2c",       # 空格底
		"border": "8a97c4",         # 格描边(月夜蓝灰)
		"ink": "eef1fb",            # 格上文字(夜灯浅色)
		"panel_bg": "1a1f30",       # 仪表盘底色
		"panel_border": "5f6c9e",   # 仪表盘描边
		"narrbar": "12141f",        # 公式行底色——墨夜
		"accent": "8fa8d8",         # 强调色
		"bar_fill": "7f9dd0",       # 条形填充
		"bar_track": "2c3450",      # 条形轨道
	},
}

## 主科 id 集(九科快照格里突出显示——语数英恒主科)
const CORE_SUBJECTS := ["chinese", "math", "english"]


## stageId → 主题键;非初高中(异常/未来学段 id)回退 junior(明快蓝白为中性安全色)
static func stage_key(stage_id: String) -> String:
	if str(stage_id).begins_with("senior"):
		return "senior"
	return "junior"


## state → 主题 Dictionary(缺 key 时逐键回退 junior;保证接线侧零判空负担)
static func theme_of(state: Dictionary) -> Dictionary:
	var key := stage_key(str(state.get("stageId", "")))
	var th: Dictionary = THEMES.get(key, THEMES["junior"])
	var base: Dictionary = THEMES["junior"]
	for k in base:
		if not th.has(k):
			th[k] = base[k]
	return th


## 主题键 → Color(接线侧便捷;未知 field 回退 junior 同键,再缺回退透明白)
static func color_of(key: String, field: String) -> Color:
	var th: Dictionary = THEMES.get(key, THEMES["junior"])
	var fallback: Dictionary = THEMES["junior"]
	var v: Variant = th.get(field, fallback.get(field, "ffffff"))
	return Color(str(v))


## state → 考试局是否套主题(仅 phase=exam;天结考试日 monthly/final/placement 属 daily 相位,
## 盘面仍有考题格但保持羊皮纸日常色——主题只服务 Boss 考试局的沉浸态)
static func exam_phase(state: Dictionary) -> bool:
	return str(state.get("phase", "")) == "exam"
