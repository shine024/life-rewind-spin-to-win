extends RefCounted
class_name EndingCardMap
## 结局卡面映射表(V13 批 4 卡片化,2026-12-31)。
##
## 职责:13 张 16:9 结局卡面(assets/art_prod/endings/,1028×578,男主统一参考脸版,
## 量产批 2 产物)的选路常量 + 情绪色表 + 纯函数加载器。
## 接线点:main_ui._ending_refresh 结局报告页「尾声三段卡」区——
##   简图(卡面)+ methodBeat 文字拍 + 前世对照行(现世回响拍)。
## 回退链(theater_scene_map 同款做法):id 不在表 / 文件缺失 / 加载失败 →
##   ending_card_texture 返回 null → UI 不挂图(卡框隐藏),既有 art emoji 行
##   (ART_MAP 旧链)原样保留,不因缺图断流程。
## 边界:零 engine 改动、零平衡改动、不碰 rng——本文件只读常量与纯函数;
## verify_v13_batch4 对 13 条映射逐条断言(文件存在 + 16:9 尺寸 + 情绪色命中)。
## methodBeat 嵌套位(遗留钉子,量产批 2 报告 §六.1):endings.json 正确嵌套位 =
##   endings.<id>.epilogue.methodBeat(不是顶层;批 2 美术管线顶层读取才取 None)。
##   引擎读取点 = game.gd epilogue_beats() 的 eps.get("methodBeat")(数据无需搬动)。

## 产线卡面目录(只引用不修改)
const ENDINGS_DIR := "res://assets/art_prod/endings/"

## 结局 id 注册表(13,与 engine ENDINGS 键集相等——verify_v13_batch4 断言)
const ENDING_IDS := [
	"perfect", "comeback", "balanced", "specialty", "intl", "ordinary",
	"zhuanke", "relapse", "judge", "burnoutTop", "layoff", "smallJoy", "burnoutDead",
]

## 情绪色表(按量产批 2 报告 §二逐结局定调;卡面边框/文字强调色)
##   perfect 暖金 / comeback 逆光暖橙 / balanced 夕阳平和 / specialty 舞台追光金 /
##   intl 蓝天开阔 / ordinary 午后平实暖褐 / zhuanke 阴天微暖 / relapse 冷灰空教室 /
##   judge 紫金卷宗 / burnoutTop 金蓝对撞 / layoff 冷雨蓝灰 / smallJoy 暖黄 /
##   burnoutDead 冷灰烛光
const MOOD_COLORS := {
	"perfect": Color("c9971d"),
	"comeback": Color("d07830"),
	"balanced": Color("c07a3a"),
	"specialty": Color("b8902f"),
	"intl": Color("3f7fae"),
	"ordinary": Color("8a7752"),
	"zhuanke": Color("7d8a96"),
	"relapse": Color("6f757c"),
	"judge": Color("8f6bb5"),
	"burnoutTop": Color("a8842c"),
	"layoff": Color("5d7285"),
	"smallJoy": Color("c9a13b"),
	"burnoutDead": Color("655a52"),
}

## 未注册 id 的兜底情绪色(与结局页金框同系)
const MOOD_FALLBACK := Color("b08d2f")


## 结局 id → 卡面路径;未注册 id 返回 ""(回退 emoji 旧链)
static func ending_card_path(ending_id: String) -> String:
	if not ENDING_IDS.has(ending_id):
		return ""
	return ENDINGS_DIR + ending_id + ".png"


## 结局 id → 情绪色;未注册 id 走 MOOD_FALLBACK
static func mood_color(ending_id: String) -> Color:
	return MOOD_COLORS.get(ending_id, MOOD_FALLBACK)


## 卡面纹理加载(文件存在才 load;任何缺失/失败返回 null → UI 走回退链)
static func ending_card_texture(ending_id: String) -> Texture2D:
	var path := ending_card_path(ending_id)
	if path.is_empty() or not ResourceLoader.exists(path, "Texture2D"):
		return null
	var tex = load(path)
	return tex as Texture2D
