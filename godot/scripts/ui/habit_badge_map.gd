extends RefCounted
class_name HabitBadgeMap
## 习惯徽章映射表(V13 批 4 卡片化,2026-12-31)。
##
## 职责:豪华版习惯徽章 39 张(assets/art_prod/badges/,13 族 × 3 档,量产批 2 产物)
## 的徽章→图映射常量 + 纯函数加载器。视觉递进 = 萌芽 Lv1 → 成型 Lv2 → 本能 Lv3
## (简淡 → 完整细节 → 金边光效),族母题贯穿圆形徽章。
## 接线点:main_ui 两处习惯徽章展示位——
##   ① Supervision 盘外驱动习惯槽 chips(Button.icon)
##   ② MethodsLayer 习惯栏 chips(TextureRect)
## 档位数据源:引擎 F.habit_lv_of(state,id)(1-3,只读;引擎零改动)。
## 回退链:族 id 无徽章资产 / 文件缺失 / 加载失败 → badge_texture 返回 null →
##   UI 保持既有 emoji 图标 chip(默认框),不因缺图断流程。
## 文件名纪律:量产批 2 slug 全小写(eveningReview→eveningreview、
##   digitalDetox→digitaldetox)——映射统一 to_lower,不再逐族手写表;
##   verify_v13_batch4 对 13 族 × 3 档 = 39 条逐条断言文件存在。
## 边界:零 engine 改动、零平衡改动、不碰 rng——本文件只读常量与纯函数。

## 徽章目录(只引用不修改)
const BADGES_DIR := "res://assets/art_prod/badges/"

## 习惯族 id 注册表(13,与 habits.json / engine HABITS 键集相等——verify 断言)
const BADGE_FAMILY_IDS := [
	"listen", "homework", "handup", "sleep", "notes", "morning", "timemanage",
	"review", "exercise", "eveningReview", "preview", "nap", "digitalDetox",
]

## 档位上限(与引擎 HABIT_LV_NEED.size() 同义,verify 断言)
const MAX_LV := 3

## 档位名(视觉递进语义;UI 文案读引擎 tierDescs,本表仅用于徽章悬停补充行)
const LV_NAMES := {1: "萌芽", 2: "成型", 3: "本能"}


## 族 id + 档位 → 徽章路径(文件名 slug 全小写);未注册族返回 ""(回退 emoji)
static func badge_path(family_id: String, lv: int) -> String:
	if not BADGE_FAMILY_IDS.has(family_id):
		return ""
	var lvl := clampi(lv, 1, MAX_LV)
	return "%s%s_lv%d.png" % [BADGES_DIR, family_id.to_lower(), lvl]


## 档位名;越界回退「萌芽」
static func lv_name(lv: int) -> String:
	return LV_NAMES.get(clampi(lv, 1, MAX_LV), "萌芽")


## 徽章纹理加载(文件存在才 load;任何缺失/失败返回 null → UI 回退 emoji 默认框)
static func badge_texture(family_id: String, lv: int) -> Texture2D:
	var path := badge_path(family_id, lv)
	if path.is_empty() or not ResourceLoader.exists(path, "Texture2D"):
		return null
	var tex = load(path)
	return tex as Texture2D
