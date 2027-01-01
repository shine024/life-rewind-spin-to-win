extends RefCounted
## 成年短结局只作展示：读取已有结算，不重算分数、不写档、不消耗 RNG。

const PASS_SCORE := 75.0 # 与 game.gd 的训练通过分数一致。
const BURNOUT_IDS := ["burnoutTop", "layoff", "burnoutDead"]
const STORIES := {
	"ordinary_light": {
		"title": "有光的普通日子",
		"text": "下班路过菜场，卖豆腐的阿姨把最后一块给你留着。回到家，窗台上的葱长歪了，隔壁在练一首总弹错的曲子。你把汤盛出来，等自己慢慢吃完。窗外还有一点光。",
	},
	"late_arrival": {
		"title": "晚一点也算到达",
		"text": "三十四岁那年，你第一次以自己的名字领到一张工牌。合照时大家等了你一下，你低头把松开的鞋带系好，这才站过去。那天没有谁问你怎么才来。",
	},
	"success_at_a_cost": {
		"title": "功成身病",
		"text": "奖杯送到病房时，你还戴着项目庆功宴的手环。医生问上一次睡足是什么时候，你下意识想翻日历，却只翻到一排排交付日期。奖杯被护士挪到床头柜最里面，给你的水杯让了个位置。",
	},
	"after_the_rush": {
		"title": "等忙完这阵",
		"text": "你给家里发的最后几条语音，开头都是「等忙完这阵」。又一个周日，妈妈说汤不留了，冰箱放不下。你坐在公司的楼梯间，拇指按住录音键很久，第一次没把这句话发出去。",
	},
	"their_own_answer": {
		"title": "不替别人答题",
		"text": "女儿把志愿表推过来，你差点圈出那个最稳妥的选项。她问：「如果是我填呢？」你把笔还给她，只替她把翘起来的纸角压平。后来她改了两遍，你都等她写完。",
	},
	"shop_closed_today": {
		"title": "小店今天不营业",
		"text": "街角那间店终于不再赔钱，你却在最忙的周日挂出了休息牌。老客人隔着玻璃指指牌子，你举起手里的半个包子，笑着点了头。开店第三年，你第一次坐在自家窗边，把早饭吃热了。",
	},
	"refund_the_ticket": {
		"title": "退掉那张机票",
		"text": "外派邀约的薪水比现在高不少。你和家人算了一晚房租和机票，把舍不得的事也一项项说完，才点下退票。以前你以为走得远才算有本事；这一次，是你自己选了要留在哪里。",
	},
	"pe_paid_off": {
		"title": "体育课没白上",
		"text": "社区接力缺一棒，你把买菜的袋子交给邻居就上了场。最后十米，那口气还真接上了，虽然你们还是倒数第二。散场后，你把周四晚上的加班提醒删掉，改成了下周训练。",
	},
	"second_resignation": {
		"title": "第二次离职",
		"text": "第一次离职，公司把你的名字从名单上划掉。第二次，你主动递了信。下一份工作没着落，房租只够付三个月；可这回交接表的最后一格，你没填「随时可以找我」，只写了归还工牌的时间。",
	},
	"first_contact": {
		"title": "通讯录第一位",
		"text": "办入职时，表上又问紧急联系人。你想起那些只会说「我都行」的年头，先给朋友打了电话：「我能把你写上吗？」对方说好，又问你晚上吃什么。你把名字填上，顺便约了晚饭。",
	},
	"reply_tomorrow": {
		"title": "已读明天回",
		"text": "你带的团队拿了年度奖。领奖那天，新同事凌晨发消息道歉，说家里有事，明早才能交。你回：「明早交就行。」过一会儿，对方又发来一个问题，你还是起来开了电脑。第二天，同事睡了个好觉，在会上把问题讲得很清楚。你没听完，趴在会议桌上睡着了。",
	},
	"unsent_application": {
		"title": "没有寄出的报名表",
		"text": "成人夜校的报名表在抽屉里过了期。你把它翻过来，背面记着修水管的号码和这周替同事换的班。周四，那位同事来接班，说下一期还招人。你问他，周四以后能不能也这么换。",
	},
	"home_visit": {
		"title": "这次我来家访",
		"text": "第一次评审通过后，你没有离开训练室，而是回来试了另一条路。多年后你敲开学生家的门，家长已经把卷子摊在桌上。你收起红笔，挪了把矮凳坐过去，问那个孩子：「这星期，哪天最难熬？」",
	},
	"write_this_line": {
		"title": "请把这行也写上",
		"text": "评优材料列了你三年带过的项目，却没提那句「谁把晚班接了」。你把表退回去，请他们把替班的人和那些没算进工时的晚上也写上。不是为了把辛苦印在奖状上，是为了明年排班时有据可查。",
	},
	"saturday_second_show": {
		"title": "周六的第二场",
		"text": "社区小剧场的第一场来了四个人，第二场多了一个，是隔壁来借折叠椅的阿姨。她借完没走，坐到字幕全滚完。收摊时她问下周还演不演。你把椅子从库房搬出来，给她留了同一个位置。",
	},
	"boss_day_off": {
		"title": "老板今天请假",
		"text": "你在团队群里请了整整一天假。有人问要不要把会议改到晚上，你回：「不用，明天再说。」傍晚，群里有人把修好的报表发了出来，最后一条是提醒接班的人关灯。没人等你批准，你也没抢着回。",
	},
	"no_signature_this_time": {
		"title": "这回不用你签字",
		"text": "签字笔递到你手里，你才想起自己小时候，每张卷子都得带回去给人签名。眼前是你打算换工作的申请，最下一栏写着「申请人」。你没再拍照发回家。在那一栏，你写下自己的名字。",
	},
	"return_the_perfect_score": {
		"title": "把满分还给判官",
		"text": "判官把满分卷宗递给你，说可以换一回重开。你把卷宗推还给他：「分留你归档，我不换了。」手机上有人问今晚回不回来吃饭。你没再问系统这个选项能加多少分，只回了一个字：回。",
	},
}


static func select(ending: Dictionary, retrained: bool = false) -> Dictionary:
	if str(ending.get("baseId", ending.get("id", ""))) != str(ending.get("id", "")):
		return {"key": str(ending.id), "title": str(ending.name), "text": str(ending.text)}
	var key := _select_key(ending, retrained)
	var story: Dictionary = STORIES[key]
	return {"key": key, "title": story.title, "text": story.text}


static func _select_key(ending: Dictionary, retrained: bool) -> String:
	# 老历世记录只有 score 和 id；不把缺失的身心状态当成健康。
	var score := _number(ending.get("lifeScore"), _number(ending.get("score")))
	var id := str(ending.get("id", ""))
	var mindset := str(ending.get("mindset", ""))
	var uni := str(ending.get("uni", ""))
	if mindset == "burnout" or ending.get("burnoutEver") == true or id in BURNOUT_IDS:
		if id == "burnoutTop" or uni == "u_top":
			return "success_at_a_cost"
		return "reply_tomorrow" if score >= 82.0 else ("second_resignation" if id == "layoff" else "after_the_rush")

	var healthy := mindset == "healthy" or (mindset.is_empty() and id == "smallJoy")
	# 轮次大于一不等于自愿重训：只认调用方的确认或本世的持久化标记。
	if (retrained or ending.get("voluntaryRetrain") == true) and score >= PASS_SCORE and (mindset == "healthy" or mindset == "struggle"):
		return "home_visit"

	var personalities: Array = ending.get("personalities") if ending.get("personalities") is Array else []
	var habits := _number(ending.get("habitN"), 0.0)
	var international := id == "intl" or uni == "u_intl"
	var specialty := id == "specialty" or uni == "u_teyi"
	if score >= 100.0:
		return "return_the_perfect_score" if healthy else "no_signature_this_time"
	if score >= 98.0:
		return "no_signature_this_time"
	if score >= 95.0:
		if international:
			return "refund_the_ticket"
		if healthy:
			if personalities.has("arts"):
				return "saturday_second_show"
			return "pe_paid_off" if specialty or personalities.has("sunny") else "boss_day_off"
		return "their_own_answer"
	if score >= 92.0:
		if id == "comeback":
			return "late_arrival"
		if healthy:
			if id == "smallJoy":
				return "ordinary_light"
			return "shop_closed_today" if habits >= 5.0 or personalities.has("balanced") else "first_contact"
		return "write_this_line"

	if id in ["relapse", "zhuanke"] or (score >= 0.0 and score < PASS_SCORE):
		return "unsent_application"
	if id == "comeback":
		return "late_arrival"
	if international:
		return "refund_the_ticket"
	if specialty or (healthy and personalities.has("sunny")):
		return "saturday_second_show" if personalities.has("arts") else "pe_paid_off"
	if healthy:
		return "ordinary_light"
	return "first_contact" if mindset == "struggle" and habits >= 4.0 else "late_arrival"


static func _number(value: Variant, fallback: float = -1.0) -> float:
	if value is int or value is float or (value is String and value.is_valid_float()):
		var number := float(value)
		if is_finite(number):
			return number
	return fallback
