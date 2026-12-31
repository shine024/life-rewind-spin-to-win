extends RefCounted
## GoalChain — V14 T5 学段目标链常量表（顶栏目标胶囊单一来源；照 exam_theme.gd 常量表模式）。
## 让玩家随时看得到「现在为什么努力」：当前学段一句话目标 + 新手期「今天 3 件事」白话清单。

const STAGE_GOALS := {
	"junior_y1": "初一·把九科经验攒起来——中考只是远处的靶子",
	"junior_y2": "初二·分化前兆：守住弱科不掉队",
	"junior_y3": "初三·中考年：学年末过选校门",
	"senior_y1": "高一·分班考开局，两年后选科分叉",
	"senior_y2": "高二·选科已定：主攻大三门+选科",
	"senior_y3": "高三·高考冲刺：人生评分见真章",
}


static func goal_text(stage_id: String) -> String:
	return String(STAGE_GOALS.get(stage_id, "考过节点，攒人生评分"))


## D1-D3 新手期「今天 3 件事」（旁白播报/规则页首节共用——玩法不明反馈）
static func today_things() -> Array:
	return [
		"① 拉杆重摇盘面（每天免费 1 次；第 2/4 列课表驻留不动）",
		"② 把行为卡放到课时旁边吃加成（右栏「定向抽取」可指名要卡）",
		"③ 点「结算今天」看加减收益，再点「下一天」推进",
	]
