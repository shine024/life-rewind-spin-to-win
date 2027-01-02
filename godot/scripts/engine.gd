extends RefCounted
## FmrEngine — 《重开人生：转盘逆袭》V9 规则引擎
## web/engine.js（VERSION=9，2026-12-24 冻结）1:1 移植：纯函数、无场景依赖、rng 以 Callable 注入。
## 所有数值/调用顺序/取整均与网页母版对齐（oracle = engine.js + tools/sim.js）。
## 注意：Godot JSON 解析数字一律为 float；本引擎全程按 f64 运算，与 JS Number 一致。

# ============ 可调参数（冻结数值） ============
const VERSION := 13   # V12 日循环批 1：一转=一天/学期制（12 学期×30 天+中考高考 Boss≈372 转）/天周两级结算守恒（WEEK_SCALE=25/66≈0.38；旧档拒载开新世——B37 V12=12 已拒载链承接）
const DAYS_PER_SEMESTER := 30 # V12 §15.10：一学期=30 天回合（一转=一天）；初中 6 周×5 天、高中 5 周×6 天=学期 30 天
const WEEK_SCALE := 25.0 / 66.0 # V12 §15.10.1 守恒系数：66 教学周（初中 6 学期×6 周+高中 6 学期×5 周）vs 原日常周 25——天结摊派=(1/weekDays)×WEEK_SCALE≈0.38，一世经验总量锚定原 34 周结构（批 3 全量复测）
const WEEK_DAYS_BY_STAGE := {"junior": 5, "senior": 6} # V12 §3.1：学段天/周定数（高中 6 天含周日喘息日；sick/sars 周事件按 DAY_DELTA 修）
const FULL_SCORE := 300.0 # B27 口径换算：单科基准 300（总分 900 = 海南 900 分制同构；出分同步 ×EXAM_SCORE_SCALE，比率/分档逐位不变）
const EXAM_SCORE_SCALE := 0.3 # B27 口径换算：与 FULL_SCORE 1000→300 等比配对（300/1000），档线比率不受影响
const SP_PER_EXP := 1.4 # B27 平衡批：2.0→1.4——SP 产出乘区收紧（晚期通胀主阀；报告 P2-11 建议口径）
const EXAM_ROUNDS := 6
const SHOP_EVERY := 4
const WEEK_EVENT_RATE := 0.35
const NEG_EVENT_RATE := 0.30 # 批 3：0.15→0.30（burnout/负面供给方向面；实测对 sim 负卡落盘频率无效，登记报告 §5.2，值保留）
const MATH_SUPPLY_SHARE := 1.45 # 登记项修复组5（§5.1-A 数学单科供给份额，守恒形式）：compute_daily 内数学经验行 ×1.45、其余科目按因子缩回——当日经验总量逐位不变（一世 WEEK_SCALE 总量锚/D3 天周恒等式两侧同变换不受影响），数学相对供给加权（顶尖 req math A 590+ 的主供杠杆；动因=v13 批 3 报告 §5.1 数学 A smart/random 同质稀缺）
const IMPULSE_UNHANDLED_STRESS := 2.0 # 登记项修复组5（§5.2 burnout 供给锚·焦虑面）：未应对冲动=焦虑滞留——settle_day 压力 +2（旧只 mood -1+negPlacedCount；现实教育立意：回避的冲动不会消失，变成压力）
const IMPULSE_UNHANDLED_STRESS_CURVE := 1.5 # V15 D2-A：连续未应对按日放大系数（首日 2.0→次日 3.0→4.5…棘轮曲线）
const IMPULSE_UNHANDLED_STRESS_CAP := 9.0 # V15 D2-A：滞留压力单日封顶（曲线有界）
const NEG_LAND_BURNOUT := 1.0 # V15 D2-A：负面卡落位透支 +1/张（burnout 计数接入落位面；封顶沿既有 7 上限）
const NEG_CLEAR_BURNOUT_RELIEF := 1.0 # V15 D2-C：清负向泄压阀——错题本/订正贴/吞噬卡每清 1 张 burnout -1（floor 0）
const NEG_STALL_BURNOUT := 1.0 # V15 D2-C：负面滞留——本周有负向落盘未清 → 周结 burnout +1
const PREP_MAX := 20.0
const PREP_SPRINT_COST := 3.0
const DRAW_FREE_PER_WEEK := 3 # V11 R11-6：每周免费定向抽取 3 次
const DRAW_PRICE := 30 # B27 平衡批：20→30——晚期消费口（抽取/重摇单价上调，积压积分转化为实际消耗）
const BOSS_MATH_WEIGHT := 2.0 # 期末 Boss：数学题刷新权重 ×2
const EXAM_STAKES := {"gaokao": 0.98, "zhongkao": 0.65} # 批 3 终态：gaokao 0.75→0.98（B 档 answer 卡限量解题折损补偿 ×1.31+985 带回位；random 国际带扩容接 ordinary 流量）；zhongkao 0.435→0.65（批 2 B 档中考 raw 塌方致系统性留级 smart 97%/random 33%，回 V11 留级带 0.00-0.07+保复起链活性）
const OUTER_SLOTS := 12
const DAILY_PLAY_CELLS := 3
const OFFER_COUNT := 3
const MAX_METHODS := 4
const METHOD_OFFER_RATE := 0.3
const HABIT_NEED := 4
const HABIT_ROUND_CAP := 3
const HABIT_MAX_OFFER := 3
const EPIPHANY_RATE := 0.05
# ============ B37/V12 教育深度常量区 ============
const METHOD_LV_MAX := 5
const METHOD_LV_NAMES := ["入门", "基础", "熟练", "精通", "大师"]
const METHOD_UP_RECIPE_NEED := {"lv4": 2.0, "lv5": 5.0} # A1：Lv4/Lv5 附加配方门（counters.recipeHits 达成次数）
const METHOD_BENCH_RATE := 0.4 # H4：备用（已解锁未佩戴）主线效果档——「方法要一直用才一直灵」的生锈隐喻
const ABILITY_TIERS := {"thresholds": [20.0, 45.0, 70.0], "stageFloorGain": 5.0, "grain": 1.0} # H2：三能力档位（<20→0；20-44→1；45-69→2；≥70→3）
const METHOD_SLOTS_CFG := {"start": 3, "cap": 6} # H3：佩戴格数公式参数 equipSlots=clamp(3+floor(tierSum/2),3,6)
const HABIT_LV_NEED := [4.0, 8.0, 8.0] # B0：习惯档位消耗（点亮 4 点；每再累计 8 点升 1 档，cap 3）
const HABIT_TIER_SCALE := [1.0, 1.5, 2.0] # B0：档位 fx 放大（个别族带真实代价曲线另行处理）
## A5：方法效果表（显式 5 值数组 vals[Lv1..Lv5]）。Lv1-3 = V11 代码现值逐位冻结（E2 铁律）；
## Lv4/Lv5 = 设计文档 §A2 数值阶梯（feynman.adjThink 为唯一例外：A2 表值 +1.0/+1.2 低于现 Lv3=1.2，倒退不合法，按 A1「同一 perLv 系数续写」修正为 +1.6/+2.0，已在批注报告登记）。
const METHOD_EFFECT := {
	"kewai": {"langMult": [1.5, 1.6, 1.7, 1.8, 1.9], "examLang": [1.15, 1.17, 1.19, 1.21, 1.23]},
	"cuotiben": {"selfMult": [2.0, 2.5, 3.0, 3.5, 4.0], "examClearNeg": [1.0, 1.0, 1.0, 1.0, 2.0]},
	"mindmap": {"mathThink": [0.5, 0.75, 1.0, 1.25, 1.5], "mathFlat": [0.4, 0.8, 1.2, 1.6, 2.0], "examMath": [1.08, 1.11, 1.14, 1.16, 1.18]},
	"pomodoro": {"adjMult": [1.15, 1.18, 1.21, 1.24, 1.27], "stressCut": [0.5, 0.5, 0.5, 0.75, 1.0], "examAll": [1.04, 1.055, 1.07, 1.08, 1.09]},
	"contest": {"mathMult": [1.2, 1.25, 1.3, 1.35, 1.4], "examMath": [1.15, 1.19, 1.23, 1.26, 1.29]},
	"morning": {"chineseMult": [1.15, 1.2, 1.25, 1.3, 1.35], "chineseThink": [0.3, 0.6, 0.9, 1.2, 1.5], "examChinese": [1.15, 1.19, 1.23, 1.26, 1.29]},
	"feynman": {"adjThink": [0.4, 0.8, 1.2, 1.6, 2.0], "examExp": [0.03, 0.03, 0.03, 0.035, 0.04]},
	"cornell": {"allMult": [1.06, 1.07, 1.08, 1.09, 1.1], "brainUp": [0.3, 0.3, 0.3, 0.4, 0.5]},
	"ebbinghaus": {"spBase": 1.1, "weekExpExtra": [0.02, 0.03, 0.04, 0.05, 0.06]},
	"metacog": {"examAll": [1.04, 1.05, 1.06, 1.07, 1.08], "recalcCount": [1.0, 1.0, 1.0, 2.0, 2.0]},
	"polya": {"adjThink": [0.3, 0.5, 0.7, 0.9, 1.1], "examMath": [1.1, 1.13, 1.16, 1.2, 1.24]},
	# 新增 7 方法（设计文档 §A3 未给基础效果数值，实施批按存量量级裁量；matrix 倍率照 §A4 全表）
	"jiaocha": {"hwAdjMult": [1.02, 1.03, 1.04, 1.05, 1.06], "examSci": [1.02, 1.03, 1.04, 1.05, 1.06]},
	"ziceshi": {"selfMult": [1.06, 1.08, 1.1, 1.12, 1.14], "examMem": [1.03, 1.045, 1.06, 1.075, 1.09]},
	"shuangchong": {"spaceMult": [1.04, 1.06, 1.08, 1.1, 1.12], "examSpace": [1.02, 1.03, 1.04, 1.05, 1.06]},
	"gongdian": {"itemMult": [1.05, 1.07, 1.09, 1.11, 1.13], "examItem": [1.03, 1.04, 1.05, 1.06, 1.07]},
	"zhuiwen": {"listenThink": [0.2, 0.3, 0.4, 0.5, 0.6], "examSci": [1.02, 1.025, 1.03, 1.04, 1.05]},
	"zijiejeshi": {"hwAdjMult": [1.03, 1.045, 1.06, 1.075, 1.09], "examSci": [1.02, 1.03, 1.04, 1.05, 1.06]},
	"mubiao": {"workMult": [1.03, 1.04, 1.05, 1.06, 1.07], "questSp": [0.0, 0.0, 0.0, 5.0, 8.0]},
}
## A4：9 科差异矩阵（效果尺寸科目倍率；1.0=标准；逐行「为什么」见设计文档——禁一行九个 1.0）
## 口径：矩阵倍率只乘方法效果尺寸；考试乘区在 exam_method 同位查表（防止 B27 分布被二次放大）。
const METHOD_SUBJECT_MULT := {
	"cuotiben":   {"chinese": 0.8, "math": 2.0, "english": 1.0, "physics": 1.8, "chemistry": 1.6, "biology": 1.2, "politics": 0.9, "history": 0.9, "geography": 1.0},
	"kewai":      {"chinese": 1.8, "math": 0.7, "english": 2.0, "physics": 0.8, "chemistry": 1.0, "biology": 1.4, "politics": 1.5, "history": 1.5, "geography": 1.3},
	"mindmap":    {"chinese": 1.5, "math": 1.2, "english": 1.0, "physics": 1.1, "chemistry": 1.2, "biology": 1.5, "politics": 1.8, "history": 1.8, "geography": 1.6},
	"pomodoro":   {"chinese": 0.9, "math": 1.1, "english": 0.9, "physics": 1.1, "chemistry": 1.1, "biology": 1.0, "politics": 1.0, "history": 1.0, "geography": 1.0},
	"contest":    {"chinese": 0.7, "math": 2.0, "english": 0.7, "physics": 1.7, "chemistry": 1.4, "biology": 1.0, "politics": 0.8, "history": 0.8, "geography": 0.8},
	"morning":    {"chinese": 1.0, "math": 1.1, "english": 1.0, "physics": 1.2, "chemistry": 1.2, "biology": 1.1, "politics": 1.0, "history": 1.0, "geography": 1.0},
	"feynman":    {"chinese": 1.5, "math": 1.0, "english": 1.8, "physics": 0.9, "chemistry": 1.2, "biology": 1.4, "politics": 1.6, "history": 1.5, "geography": 1.2},
	"cornell":    {"chinese": 1.2, "math": 0.9, "english": 1.1, "physics": 1.0, "chemistry": 1.0, "biology": 1.2, "politics": 1.5, "history": 1.4, "geography": 1.3},
	"ebbinghaus": {"chinese": 1.5, "math": 0.7, "english": 1.6, "physics": 0.8, "chemistry": 1.0, "biology": 1.2, "politics": 1.5, "history": 1.4, "geography": 1.2},
	"metacog":    {"chinese": 0.8, "math": 1.5, "english": 1.1, "physics": 1.4, "chemistry": 1.2, "biology": 1.0, "politics": 0.9, "history": 0.9, "geography": 1.0},
	"polya":      {"chinese": 0.7, "math": 2.2, "english": 0.8, "physics": 1.4, "chemistry": 1.0, "biology": 0.8, "politics": 0.7, "history": 0.8, "geography": 0.8},
	"jiaocha":    {"chinese": 0.8, "math": 1.8, "english": 1.0, "physics": 1.7, "chemistry": 1.5, "biology": 1.2, "politics": 0.9, "history": 1.0, "geography": 1.2},
	"ziceshi":    {"chinese": 1.1, "math": 1.0, "english": 1.6, "physics": 1.0, "chemistry": 1.3, "biology": 1.5, "politics": 1.8, "history": 1.8, "geography": 1.4},
	"shuangchong": {"chinese": 0.9, "math": 1.2, "english": 1.0, "physics": 1.5, "chemistry": 1.4, "biology": 1.8, "politics": 0.9, "history": 1.3, "geography": 2.0},
	"gongdian":   {"chinese": 1.0, "math": 0.6, "english": 1.2, "physics": 0.7, "chemistry": 1.3, "biology": 1.5, "politics": 1.6, "history": 2.0, "geography": 1.4},
	"zhuiwen":    {"chinese": 0.8, "math": 1.5, "english": 0.9, "physics": 1.8, "chemistry": 1.6, "biology": 1.5, "politics": 1.0, "history": 1.2, "geography": 1.2},
	"zijiejeshi": {"chinese": 0.9, "math": 1.7, "english": 1.0, "physics": 1.6, "chemistry": 1.4, "biology": 1.3, "politics": 0.9, "history": 1.0, "geography": 1.1},
	"mubiao":     {"chinese": 0.8, "math": 1.2, "english": 1.3, "physics": 1.0, "chemistry": 1.1, "biology": 1.0, "politics": 1.2, "history": 1.1, "geography": 1.1},
}
## 新方法科目组（考试乘区用）
const METHOD_SUBJ_GROUP := {
	"sci": ["math", "physics", "chemistry"],      # 理科（刷题/推理）
	"mem": ["chinese", "english", "politics", "history"], # 记忆论述科
	"space": ["physics", "chemistry", "biology", "geography"], # 空间/结构/过程科
	"item": ["politics", "history", "biology", "english"], # 条目记忆科
}
## D0：联动配方表（36 条 = D1 R01-R32 + H5 修炼配方 R33-R36）。conds 求值语义见 _recipe_conds_ok；
## fx 键：think/expAllPct/selfMult/adjMult/expBy/courseThink/examSubjectPct/examAllPct/sp/brain/stress/mood/stamina/methodS/famHalf。
const RECIPES := [
	{"id": "R01", "name": "教学相长", "group": "equip", "conds": [{"methodEq": "feynman"}, {"behaviorAdjCourse": {"bid": "handup", "min": 2.0}}], "fx": {"think": 1.0, "adjExpPct": 0.05}, "tip": "讲给别人听是最深的加工——费曼法的行为形态就是发言"},
	{"id": "R02", "name": "三刷闭环", "group": "equip", "conds": [{"methodEq": "cuotiben"}, {"behaviorAdjCell": {"bid": "review", "kind": "self"}}], "fx": {"selfMultAdd": 0.15}, "tip": "当周做+隔周做+考前做，三刷法缺一环就只是抄题"},
	{"id": "R03", "name": "画图解题", "group": "equip", "conds": [{"methodEq": "mindmap"}, {"behaviorAdjCourse": {"bid": "homework", "course": "math"}}], "fx": {"courseThink": {"math": 0.5}}, "tip": "先画结构再动笔，作业是导图的落地"},
	{"id": "R04", "name": "跟读复习", "group": "equip", "conds": [{"methodEq": "kewai"}, {"behaviorAdjCourse": {"bid": "morning", "course": "english"}}], "fx": {"expBy": {"english": 0.06}}, "tip": "单词的间隔重复，现实形态就是每天跟读"},
	{"id": "R05", "name": "笔记自问", "group": "equip", "conds": [{"methodEq": "cornell"}, {"behaviorAdjCourse": {"bid": "notes", "anyCourse": true}}], "fx": {"brain": 0.5}, "tip": "康奈尔线索栏=把笔记变成自测题"},
	{"id": "R06", "name": "闭卷默写", "group": "equip", "conds": [{"methodEq": "ziceshi"}, {"behaviorPlaced": {"bid": "review"}}], "fx": {"selfMultAdd": 0.08}, "tip": "合上书能写出来的才算学会"},
	{"id": "R07", "name": "混刷防骗", "group": "equip", "conds": [{"methodEq": "jiaocha"}, {"behaviorAdjTwoCourse": {"bid": "homework"}}], "fx": {"expBy2": 0.04}, "tip": "混合练习逼你先判断题型，判断本身就是复习"},
	{"id": "R08", "name": "追问三连", "group": "equip", "conds": [{"methodEq": "zhuiwen"}, {"behaviorAdjCourse": {"bid": "listen", "min": 2.0}}], "fx": {"adjExpPct": 0.04, "think": 0.3}, "tip": "听课听「为什么」，不只是听「是什么」"},
	{"id": "R09", "name": "检索间隔双引擎", "group": "equip", "conds": [{"methodEq": "ziceshi"}, {"methodEq": "kewai"}], "fx": {"examSubjectPct": {"subjects": ["chinese", "english"], "pct": 0.03}}, "tip": "检索+间隔是记忆研究里被重复验证最多的黄金组合"},
	{"id": "R10", "name": "图文互证", "group": "equip", "conds": [{"methodEq": "shuangchong"}, {"methodEq": "mindmap"}], "fx": {"thinkPct": 0.05}, "tip": "导图是结构，配图是表象，两个编码通道互相校验"},
	{"id": "R11", "name": "环环相扣", "group": "equip", "conds": [{"methodEq": "morning"}, {"methodEq": "cornell"}], "fx": {"expAllPct": 0.03}, "tip": "预习的框架进笔记，笔记的线索栏进复习——闭环闭合"},
	{"id": "R12", "name": "双保险复盘", "group": "equip", "conds": [{"methodEq": "metacog"}, {"methodEq": "polya"}], "fx": {"recalcAdd": 1.0}, "tip": "策略层（先四步）+监控层（回头算）双层防错"},
	{"id": "R13", "name": "有目标的番茄", "group": "equip", "conds": [{"methodEq": "pomodoro"}, {"methodEq": "mubiao"}], "fx": {"methodAdjMultAdd": {"id": "pomodoro", "add": 0.03}}, "tip": "没有目标的 25 分钟只是发呆的定时版"},
	{"id": "R14", "name": "番茄实体化", "group": "equip", "conds": [{"methodEq": "pomodoro"}, {"itemOwned": "timer"}], "fx": {"methodAdjMultAdd": {"id": "pomodoro", "add": 0.02}, "stress": -0.5}, "tip": "机械计时把专注从意志力问题变成机械问题"},
	{"id": "R15", "name": "复读跟读机", "group": "equip", "conds": [{"methodEq": "kewai"}, {"itemOwned": "repeatmachine"}], "fx": {"expBy": {"english": 0.08}}, "tip": "跟读-对比-再读，间隔重复的语言版"},
	{"id": "R16", "name": "灯下自习", "group": "equip", "conds": [{"itemOwned": "lamp"}, {"selfTilesGe": 2.0}], "fx": {"selfMultAdd": 0.05}, "tip": "照度拉起警觉度，晚自习不再昏沉"},
	{"id": "R17", "name": "卡片检索盒", "group": "equip", "conds": [{"methodEq": "ziceshi"}, {"usedItem": "wordcard"}], "fx": {"examSubjectPct": {"subjects": ["english"], "pct": 0.02}}, "tip": "卡片盒按「不会的」收缩复习量，检索密度翻倍"},
	{"id": "R18", "name": "波利亚书桌", "group": "equip", "conds": [{"methodEq": "polya"}, {"itemOwned": "polyaBook"}], "fx": {"examHardPct": 0.03}, "tip": "读《怎样解题》的人，桌上得真摆着它"},
	{"id": "R19", "name": "地理角", "group": "equip", "conds": [{"methodEq": "shuangchong"}, {"itemOwned": "globe"}], "fx": {"expBy": {"geography": 0.06}}, "tip": "转地球仪就是双重编码的空间通道"},
	{"id": "R20", "name": "归档流水线", "group": "equip", "conds": [{"methodEq": "cuotiben"}, {"itemOwned": "printer"}], "fx": {"selfMultAdd": 0.2, "clearAdd": 1.0}, "tip": "整理摩擦归零后，错题法才跑得起来"},
	{"id": "R21", "name": "晨读卡片组", "group": "equip", "conds": [{"behaviorPlaced": {"bid": "morning"}}, {"usedItem": "wordcard"}], "fx": {"expBy": {"english": 0.05}}, "tip": "早读+卡片，输入和检索各一次"},
	{"id": "R22", "name": "查证作业", "group": "equip", "conds": [{"behaviorPlaced": {"bid": "homework"}}, {"itemOwned": "dict"}], "fx": {"expBy": {"chinese": 0.04, "english": 0.04}}, "tip": "作业里的生词当场查=两次检索（先猜后查）"},
	{"id": "R23", "name": "牛奶睡前仪式", "group": "equip", "conds": [{"behaviorPlaced": {"bid": "sleep"}}, {"usedItem": "milk"}], "fx": {"stress": -3.0, "nextStamina": 1.0}, "tip": "固定睡前仪式是可靠的「心理开关」"},
	{"id": "R24", "name": "活页笔记", "group": "equip", "conds": [{"behaviorPlaced": {"bid": "notes"}}, {"usedItem": "looseleaf"}], "fx": {"brain": 0.5}, "tip": "摩擦降低，习惯才养得成"},
	{"id": "R25", "name": "字帖热身", "group": "equip", "conds": [{"courseOnBoard": "chinese"}, {"itemOwned": "copybook"}], "fx": {"expBy": {"chinese": 0.03}, "examSubjectPct": {"subjects": ["chinese"], "pct": 0.01}}, "tip": "描红当开机仪式，手热了再写作业"},
	{"id": "R26", "name": "双格攻坚", "group": "equip", "conds": [{"selfTilesGe": 2.0}, {"methodEq": "cuotiben"}], "fx": {"selfMultAdd": 0.3}, "tip": "一周给出两格自习，三刷法的第三刷才有地方发生"},
	{"id": "R27", "name": "玩耍清零周", "group": "equip", "conds": [{"playCellsZero": true}, {"methodEq": "pomodoro"}], "fx": {"examAllPct": 0.01}, "tip": "时间分配全给正事，专注方法才全功率"},
	{"id": "R28", "name": "稳压复盘", "group": "equip", "conds": [{"counterGe": {"key": "calmStreak", "v": 3.0}}, {"methodEq": "metacog"}], "fx": {"recalcAdd": 1.0}, "tip": "冷静才复盘得动——焦虑中的反思是反刍不是复盘"},
	{"id": "R29", "name": "深耕课表周", "group": "equip", "conds": [{"sameScheduleThirdWeek": true}, {"methodEq": "jiaocha"}], "fx": {"expAllPct": 0.02}, "tip": "稳定的课表让交叉安排成为可能，飘摇的周程只能救火"},
	{"id": "R30", "name": "透支遮蔽", "group": "equip", "conds": [{"negHabitActive": "nightOwl"}, {"usedItem": "coffee"}], "fx": {"efficiency": 10.0, "nextStamina": -3.0}, "tip": "咖啡因挡住困觉信号，不消除疲劳——债后付"},
	{"id": "R31", "name": "划重点错觉", "group": "equip", "conds": [{"usedItem": "highlighter"}, {"noBehaviorPlaced": {"bid": "ziceshi"}}], "fx": {"mood": 2.0}, "tip": "标记≠记住；这条配方达成的意义是让玩家看见它什么都没给"},
	{"id": "R32", "name": "崩溃干预", "group": "equip", "conds": [{"stressAbove": 85.0}, {"usedItem": "talk"}], "fx": {"stress": -8.0}, "tip": "崩溃边缘先接住人，再谈方法——社会支持是真实的减压变量"},
	# —— H5 修炼配方（备用即可达成；效果减半；奖熟练度 S——「备用方法也在积累，只是打折」）——
	{"id": "R33", "name": "备用亦修", "group": "bench", "conds": [{"methodBench": "feynman"}, {"behaviorAdjCourse": {"bid": "handup", "min": 2.0}}], "fx": {"methodS": {"id": "feynman", "n": 2.0}}, "tip": "没佩戴也在讲题——方法在生活里，不只是格子里"},
	{"id": "R34", "name": "温故常备", "group": "bench", "conds": [{"methodBench": "kewai"}, {"usedItem": "wordcard"}], "fx": {"examSubjectPct": {"subjects": ["chinese", "english"], "pct": 0.01}}, "tip": "备用记忆法+实体词卡，半功率也在转"},
	{"id": "R35", "name": "轮换驻守", "group": "bench", "conds": [{"equipSwapped": true}, {"benchCountGe": 2.0}], "fx": {"benchSAll": 1.0}, "tip": "按考试科目切换方法，轮换本身是元技能"},
	{"id": "R36", "name": "满编阵型", "group": "bench", "conds": [{"slotsFull": true}], "fx": {"expAllPct": 0.03}, "tip": "槽位满编=成长属性的即时期待"},
]
const METHOD_QUESTION_LINK := 0.5 # E2：methodLink 题型权重 ×(1+0.5) if 对应方法佩戴
# ============ B36/V11 盘面经济 ============
const SUBJECT_BASE_GRANT := 5.0 # M2：每学段开学每科基础保底经验（「每学期固定可得一个基础分」）；B37 再平衡 10→5：保底垫高 random 中段（重点 56%/ordinary 41.5% 超门）——机制保留、量减半
const OVERFLOW_REVIEW_RATE := 0.05 # M2：单科积累超 S 线(730)溢出部分→评价分转化率（转化不扣经验）；B37 再平衡 0.1→0.05：评价分通胀减半，装备购买反馈减弱
const EXTRA_SPIN_REVIEW_COST := 8.0 # M1/M3：付费加转评价分单价（免费 1 次→重摇券→评价分）
const EXTRA_SPIN_PAID_CAP := 2 # M1：每周付费加转上限
const SPIN_LINK_PERIOD := 15 # M1/M4：转盘联动窗口周期——V12 批 2 重参 3→15（§15.1.1 #9：大件 5-8 次/世≈每学期 1 次；日循环 12-25 转/周下 3 转一查=弹层轰炸）+周 cap 2（_check_link_pick/linkPickWeekCount）
const FREE_REROLL_PER_DAY := 1.0 # §7.4 免费加转次数/天（交接 §三④ 常量化——原 setup_week/setup_day 两处字面量 1.0+UI 拉杆墨牌/tooltip 写死「1」；重摇核心 rerollBonus 在此基数上叠加）
const LINK_REVIEW_REWARD := 4.0 # M4：联动候选「表现加分」额度
const REVIEW_PRICES := { # M3：评价分商品价签（装备/扩容/学霸笔记/春游；≈原积分价 ÷6；data 字节门不动，价签在引擎侧）
	# B37 再平衡：×2 试探过冲（smart 985 带塌缩/ordinary 50.2% 更糟）——回 ÷6 基准，经济取舍敏感性由 i2 探针数据存证
	"bookset": 15.0, "gym": 13.0, "aiTablet": 17.0, "hobbyact": 9.0, "bagpack": 8.0,
	"lockclip": 5.0, "rerollcore": 6.0, "printer": 15.0, "artset": 12.0, "labkit": 14.0,
	"polyaBook": 15.0, "nce": 15.0,
	"bag1": 14.0, "bag2": 20.0, "bag3": 30.0,
	"xueba": 12.0, "spring": 10.0,
	# B37 §C1 新装备（同 ≈积分价÷6 口径）
	"lamp": 2.0, "whitemag": 2.0, "timer": 1.5, "dict": 2.0, "globe": 2.5, "chart": 1.5,
	"bookstand": 1.5, "copybook": 1.5, "alarmclock": 1.5, "calcu": 2.5, "basketball": 2.0, "repeatmachine": 2.5,
}

const HABIT_START_POOL := ["listen", "listen", "homework", "roughhouse", "daydream"]
const EXAM_START_POOL := ["review", "review", "answer", "answer", "check", "focus", "guess", "nervous", "skip"] # V12 批 2 B 档：+answer 答题（两层模型层 1 状态标记——未解→已解；开局池 9 张保答题供给）
const BASE_PLAY_IDS := ["play", "daze", "chat"]
const STAT_KEYS := ["stamina", "brain", "mood", "stress", "efficiency"]
const SENIOR_IDS := ["senior_y1", "senior_y2", "senior_y3"]
const TRACK_POOL := ["physics", "history", "chemistry", "politics", "biology", "geography"]
const HABIT_SOURCE_ORDER := ["listen", "homework", "handup", "sleep", "notes", "morning", "eveningReview", "preview"] # B37：+睡前复盘/课前预习
const GENERIC_HABIT_ORDER := ["timemanage", "review", "exercise", "nap", "digitalDetox"] # B37：+午休小睡/数字排毒
const HOBBY_ORDER := ["reading", "sports", "grind", "hobby"]
const CENTER_IDX := [6, 7, 8, 11, 12, 13, 16, 17, 18]
const HABIT_IDX := [1, 2, 3, 5, 9, 10, 14, 15, 19, 21, 22, 23]
const METHOD_IDX := [0, 4, 20, 24]
const BAG_EQUIP_ORDER := ["bookset", "gym", "aiTablet", "hobbyact", "bagpack", "lockclip", "rerollcore", "printer", "artset", "labkit", "polyaBook", "nce", "lamp", "whitemag", "timer", "dict", "globe", "chart", "bookstand", "copybook", "alarmclock", "calcu", "basketball", "repeatmachine"] # B37 §C1：装备 12→24（C1 表 13 行删 hardnote——与 cornell/notebook 语义最近，开放问题 3 裁决）
const SHOP_ORDER := ["bag1", "bag2", "bag3", "bookset", "gym", "aiTablet", "hobbyact", "bagpack", "lockclip", "rerollcore", "xueba", "spring", "sticker", "reroll", "energy"] # V12 R12-6：锁定券并入章节规则（孤儿购买链移除）
const BAG_LEVELS := [
	{"lv": 0, "w": 2.0, "h": 2.0, "price": 0.0},
	{"lv": 1, "w": 3.0, "h": 2.0, "price": 80.0},
	{"lv": 2, "w": 3.0, "h": 3.0, "price": 120.0},
	{"lv": 3, "w": 4.0, "h": 3.0, "price": 180.0},
	{"lv": 4, "w": 4.0, "h": 4.0, "price": 0.0},
]
const INIT_STATS := {"stamina": 60.0, "brain": 50.0, "mood": 60.0, "stress": 40.0, "efficiency": 50.0}
const BEHAVIOR_OFFER_W := {"listen": 18.0, "homework": 18.0, "handup": 16.0, "sleep": 14.0, "notes": 14.0, "morning": 14.0, "eveningReview": 12.0, "preview": 12.0, "roughhouse": 11.0, "daydream": 11.0, "chatBeh": 11.0}
const ANSWER_OFFER_W := {"review": 18.0, "answer": 14.0, "check": 16.0, "focus": 16.0, "guess": 10.0, "nervous": 10.0, "skip": 6.0} # V12 批 2：+answer 答题牌（B 档两层模型）
const ANSWER_POOL_START_N := 9 # 考试局开局手牌池张数（=EXAM_START_POOL.size()；批 2 B 档 +answer 后 7→9）

# ============ V12 批 2：放置系统+习惯盘内+考试 B 档（§15.1/§15.2/§15.4/§15.11 终稿） ============
const HABIT_ABSORB := {1: 1, 2: 2, 3: 3} # §15.2.4A 习惯 Lv→每日产惯性卡张数=吸收空白格数（每日型；产能=吸收，HABIT_CARD_CADENCE 退役）
const WEEKLY_HABIT_DEPTH := 2.5 # §15.4 周题型大卡深耕系数（单次效果=每日型基值×2.5）
const HABIT_CADENCE_WEEKLY := ["review", "timemanage", "exercise", "digitalDetox"] # §15.4 周题型（错题复盘/时间管理/运动/数字排毒——每周起效 Lv 次；nap 午休=每日型）
const LINK_BOOST_PER_LV := 0.12 # §15.2.4C 惯性卡效果联动：每级 +12%（佩戴亲和方法最高 Lv）
const LINK_BOOST_CAP := 0.6 # §15.2.4C 联动封顶 +60%（Lv5）
const HABIT_METHOD_LINK := { # §15.2.4C 习惯→亲和方法映射（首批草案；批 3 校准；空表=无联动 ×1.0）
	"listen": ["pomodoro"],
	"homework": ["polya"],
	"handup": ["feynman"],
	"sleep": [],
	"notes": ["cornell"],
	"morning": ["kewai", "ebbinghaus"],
	"eveningReview": ["cuotiben"],
	"preview": ["morning"],
	"timemanage": ["pomodoro", "mubiao"],
	"review": ["metacog", "cuotiben"],
	"exercise": ["pomodoro"],
	"nap": ["pomodoro"],
	"digitalDetox": ["pomodoro"],
}
const HABIT_ABSORB_GAIN := { # §15.2.4D 吸收格基值（守恒换算：原 habit_fx 全局乘区退役→格产 flat；锚=Lv2 每日型习惯每日产 2 格×基值≈V11 habit_fx 日等效 ×4-5% 量级；批 3 校准旋钮）
	"listen": {"exp": 1.2, "subj": []}, # 专注听讲：全科均摊（当期在修科）
	"homework": {"exp": 3.0, "subj": ["chinese", "math", "english"]}, # 批 3：1.5→3.0（核心科同步） # 今日事今日毕：核心科
	"handup": {"exp": 6.0, "subj": ["math"], "think": 0.15}, # 批 3：1.2→6.0（数学主供给；批 2 锚「≈V11 habit_fx 日等效 ×4-5%」自标校准旋钮）
	"sleep": {"stats": {"stamina": 0.5, "stress": -0.5}, "subj": []}, # 状态类：吸收=作息占满空白
	"notes": {"exp": 1.2, "subj": []},
	"morning": {"exp": 1.5, "subj": ["chinese", "english"]}, # 晨读：语英
	"eveningReview": {"exp": 1.2, "subj": []},
	"preview": {"exp": 1.2, "subj": []},
	"timemanage": {"exp": 1.2, "subj": []}, # 周题型大卡
	"review": {"exp": 1.6, "subj": []}, # 周题型大卡（错题复盘：自习语义）
	"exercise": {"stats": {"stamina": 0.8, "stress": -0.8}, "subj": []}, # 周题型大卡
	"nap": {"stats": {"brain": 0.5, "mood": 0.3}, "subj": []},
	"digitalDetox": {"stats": {"efficiency": 0.8}, "subj": []}, # 周题型大卡
}
const HABIT_ABSORB_ADJ := 0.5 # 吸收格邻接加成/格（关联科邻接课时；behavior_interactions 既有 0.2×tier 同源）——批 3：0.2→0.5（数学 A 级供给缺口二次杠杆，顶尖 req 门 math A；单科 A 仍不可达见报告 §5.1）
const WEEKLY_HABIT_GRACE := 3 # 周题型保底：连续 3 天未出→下次必出（§15.1.1 #4 念头池保底权重）
const WEEKLY_HABIT_RATE := 0.35 # 周题型每日产出判定率（随机分布周内+保底）
const BLANK_CELLS := 5 # §15.2.1 日盘空白时间格（习惯作用空间；无冲动日 +1 保持 25 格恒定）
const STATE_CELL_IDX := [0, 24] # §15.2.3 状态格固定两角 r0c0/r4c4（零 rng 读盘稳定）
const STATE_CELL_MAP := { # §15.2.3 昨日快照→今日状态格（零 rng；判定顺序自上而下取首个命中；fx 见 compute_daily 状态格段）
	"vigor": {"name": "元气", "icon": "✨", "cond": "mood>=70&stamina>=60", "fx": "adjExpPct5"},
	"tired": {"name": "疲惫", "icon": "😴", "cond": "stamina<30", "fx": "adjExpX095"},
	"anxious": {"name": "焦虑", "icon": "😖", "cond": "stress>60", "fx": "impulseRate15"},
	"calm": {"name": "平静", "icon": "☀️", "cond": "else", "fx": ""},
	"warm": {"name": "暖", "icon": "😊", "cond": "unionBond", "fx": "mood+1"},
}
const IMPULSE_RATE := 0.35 # §15.1.2 冲动盲盒每日入手率
const IMPULSE_COOL_MULT := 0.3 # 连续 2 天入手→次日入手率 ×0.3（盲盒疲劳冷却；批 2 口径登记）
const IMPULSE_POOL := { # §15.1.2 冲动盲盒池首批 8 条（weighted rng；应对选项 fx 天结落账）
	"buddyBall": {"name": "同学约球", "icon": "🏀", "w": 3.0, "kind": "机会", "options": [
		{"label": "去", "desc": "心情 +4 / 体力 -3", "fx": {"mood": 4.0, "stamina": -3.0}},
		{"label": "婉拒", "desc": "思考 +1", "fx": {"think": 1.0}}]},
	"libNews": {"name": "图书馆新书到", "icon": "📚", "w": 2.0, "kind": "机会", "options": [
		{"label": "去", "desc": "语文课今日 ×1.1", "fx": {"chineseMult": 1.1}},
		{"label": "错过", "desc": "无", "fx": {}}]},
	"contestMsg": {"name": "竞赛报名截止提醒", "icon": "🏆", "w": 1.0, "kind": "机会", "options": [
		{"label": "报名", "desc": "思考 +2 / 压力 +2", "fx": {"think": 2.0, "stress": 2.0}},
		{"label": "放弃", "desc": "心情 -1", "fx": {"mood": -1.0}}]},
	"gameTempt": {"name": "游戏机在抽屉里响", "icon": "🎮", "w": 3.0, "kind": "诱惑", "options": [
		{"label": "玩", "desc": "心情 +6 / 当日效率 -5%", "fx": {"mood": 6.0, "effPct": -0.05}},
		{"label": "按住", "desc": "评价分 +1", "fx": {"reviewPt": 1.0}}]},
	"comicTempt": {"name": "新漫画到了", "icon": "📖", "w": 2.0, "kind": "诱惑", "options": [
		{"label": "看", "desc": "心情 +3 / 自习经验今日 -10%", "fx": {"mood": 3.0, "selfPct": -0.10}},
		{"label": "按住", "desc": "评价分 +1", "fx": {"reviewPt": 1.0}}]},
	"netTempt": {"name": "放学去网吧？", "icon": "🕹️", "w": 2.0, "kind": "诱惑", "options": [
		{"label": "去", "desc": "心情 +8 / 压力 +3 / 积分 -10", "fx": {"mood": 8.0, "stress": 3.0, "sp": -10.0}},
		{"label": "不去了", "desc": "心情 -2", "fx": {"mood": -2.0}}]},
	"teased2": {"name": "被起哄", "icon": "💢", "w": 2.0, "kind": "麻烦", "options": [
		{"label": "怼回去", "desc": "压力 +3 / 心情 +2", "fx": {"stress": 3.0, "mood": 2.0}},
		{"label": "不理", "desc": "思考 +1", "fx": {"think": 1.0}}]},
	"lostItem": {"name": "借出的书没还", "icon": "📕", "w": 1.0, "kind": "麻烦", "options": [
		{"label": "找", "desc": "体力 -2，次日状态格保底「平静+」", "fx": {"stamina": -2.0, "stateGrace": 1.0}},
		{"label": "算了", "desc": "心情 -2", "fx": {"mood": -2.0}}]},
}
const DAY_REACTIONS := [ # T2.7 日级同线反应专表（零 rng 评估器 _day_reactions；具名流水行可反推——飘字即证据）
	{"id": "morningEn", "cond": "absorb:morning|adj:english", "text": "📖 晨读×英语：早读过的单词，课上一开口就冒出来", "tone": "hobby"},
	{"id": "morningCn", "cond": "absorb:morning|adj:chinese", "text": "📖 晨读×语文：课文读顺了，今天回答问题不磕巴", "tone": "hobby"},
	{"id": "homeworkMath", "cond": "absorb:homework|adj:math", "text": "✍️ 作业×数学：昨晚的题今天课上讲到了——提前一步", "tone": "hobby"},
	{"id": "listenAny", "cond": "absorb:listen|adj:course", "text": "👂 惯性听课：坐下来就入戏，笔记都没断过", "tone": "info"},
	{"id": "reviewSelf", "cond": "absorb:review|adj:self", "text": "🔁 错题复盘×自习：把错题过了一遍，手都顺了", "tone": "hobby"},
	{"id": "exercisePe", "cond": "absorb:exercise|adj:pe", "text": "🏃 运动×体育：身体是热的，测验都不喘", "tone": "hobby"},
	{"id": "eveningCourse", "cond": "absorb:eveningReview|adj:course", "text": "🌙 睡前复盘：昨夜想过一遍的课，今天像开了二倍速", "tone": "hobby"},
	{"id": "previewCourse", "cond": "absorb:preview|adj:course", "text": "🔭 预习×课程：带着问题听课，处处是答案", "tone": "hobby"},
	{"id": "vigorAbsorb", "cond": "state:vigor|absorb:any", "text": "✨ 状态好，连惯性都在加速", "tone": "gain"},
	{"id": "tiredAbsorb", "cond": "state:tired|absorb:any", "text": "😴 累归累，惯性还在转", "tone": "info"},
]
const EXAM_B_COMPENSATION := 2.5 # §15.11.5 判卷补偿（raw 乘区；批 3 校准 1.25→2.5：B 档 answer 卡限量解题的未解×0.25/失败×0.3 结构折损补偿——原「mock 全成功=×1.25 守恒锚」未反映解题率折损，实证中考塌方 97% 留级；值锚 E7 同步）
const EXAM_CONFIRM_P_BASE := 0.55 # 批 3 提取自行内字面量（三处同式：B 档确认/期末/月考判卷）；纯提取零行为变化，T3.2 单变量开关位
const EXAM_CONFIRM_P_SLOPE := 0.35 # p_确认 斜率（K/100 权重）——批 3 P3 试 0.45 实测 K 中端全升反压 smart，回锚
const EXAM_CONFIRM_P_FLOOR := 0.30 # p_确认 下限
const EXAM_CONFIRM_P_CEIL := 0.95 # p_确认 上限
const JUDGE_SCORE_GATE := 90.0 # 批 3 提取自行内字面量（B37 92→90 门值常量化）；值终态保 90（P11/P12 实测 92 门在 V13 supply avg≈88.5 分布下 ordinary 洪水 81.8%——judge/ordinary 双门 Pareto 前沿=90，剩余超门登记报告 §5.3）
const PERFECT_ACAD_GATE := 75.0 # 批 3 提取（perfect 学力门，B27 40→B37 45 的现值）——终态 45→75（V13 学力通胀 avg 69 下 45 门全过、perfect 纹理失稀缺；gao 0.98 国际带扩容后 75 门拦 random perfect→≤5 纹理带）
const PERFECT_HABIT_GATE := 5.0 # 批 3 提取（perfect 习惯门，值不动）
const PERFECT_STRESS_GATE := 70.0 # 批 3 提取（perfect 压力门，值不动）
const PERFECT_MOOD_GATE := 50.0 # 批 3 提取（perfect 心情门，值不动）
const EXAM_GUESS_MODE := "B" # C 档接口预留：改 "C"=蒙题百分比制（×(K/100)，EXAM_ROUNDS 改函数同批二期）
const EXAM_SNAP_K_SCALE := 7.3 # §15.11.5 知识条换算 K=min(100, exp/7.3)（S 线 730→100）
const EXAM_COST := { # §15.11.5 行为消耗表（体力=真实 stats；逻辑/知识=考试局内条不动长期资产）
	"review": {"stamina": -1.0, "logic": 0.0, "knowledge": 0.0},
	"check": {"stamina": -1.0, "logic": -2.0, "knowledge": 0.0}, # 递进次 -2 体（检查第 2 次起）
	"checkPro": {"stamina": -2.0, "logic": -2.0, "knowledge": 0.0},
	"focus": {"stamina": 0.0, "logic": -3.0, "knowledge": 0.0},
	"answer": {"stamina": -3.0, "logic": -4.0, "knowledge": -8.0},
	"guess": {"stamina": 0.0, "logic": 0.0, "knowledge": 0.0}, # 免费
	"skip": {"stamina": 1.0, "logic": 0.0, "knowledge": 0.0},
	"nervous": {"stamina": 0.0, "logic": 0.0, "knowledge": 0.0},
}
const ABSORB_MOVES_PER_DAY := 3 # §15.2.4A 惯性卡改位 ≤3 次/天（V15 D4-B 拍板：2→3；可选微调）

# ============ 内嵌基础定义（engine.js 字面量表） ============
const PLAY_SYMBOLS := {
	"play": {"id": "play", "name": "课间玩耍", "icon": "🎈", "short": "玩耍", "weight": 45.0, "base": true, "sub": "心情+1", "desc": "每格：心情 +1，无知识产出"},
	"daze": {"id": "daze", "name": "发呆", "icon": "💭", "short": "发呆", "weight": 30.0, "base": true, "sub": "无产出", "desc": "每格：无产出，占格位"},
	"chat": {"id": "chat", "name": "闲聊", "icon": "💬", "short": "闲聊", "weight": 25.0, "base": true, "sub": "心情+0.5 效-0.5", "desc": "每格：心情 +0.5，效率 -0.5"},
	"reading": {"id": "reading", "name": "阅读课外书", "icon": "📚", "short": "阅读", "base": false, "sub": "语文+1 脑+0.5", "desc": "每格：语文经验 +1，脑力 +0.5"},
	"sports": {"id": "sports", "name": "体育运动", "icon": "🏃", "short": "运动", "base": false, "sub": "体+1 效+1 压-0.5", "desc": "每格：体力 +1，效率 +1，压力 -0.5"},
	"grind": {"id": "grind", "name": "刷题机", "icon": "💻", "short": "刷题", "base": false, "sub": "数/英+1 压+0.5", "desc": "每格：数学经验 +1，英语经验 +1，压力 +0.5"},
	"hobbyact": {"id": "hobbyact", "name": "爱好活动", "icon": "🎨", "short": "爱好", "base": false, "sub": "心情+2 思考+0.5", "desc": "每格：心情 +2，思考 +0.5，学习点 +0.3"},
}
const BEHAVIORS := {
	"listen": {"id": "listen", "name": "认真听讲", "icon": "👂", "positive": true, "pool": true, "desc": "每邻接一格课时，该格经验等效 +0.3×等级（多格叠加）；心情 -0.5/回合"},
	"homework": {"id": "homework", "name": "按时作业", "icon": "✍️", "positive": true, "pool": true, "desc": "邻接语/数/英课时经验 +等级/格；无副作用"},
	"handup": {"id": "handup", "name": "举手发言", "icon": "🙋", "positive": true, "pool": true, "desc": "邻接数学课思考 +等级/格；压力 +0.5/回合"},
	"sleep": {"id": "sleep", "name": "早睡早起", "icon": "🌙", "positive": true, "pool": true, "desc": "全局：体力 +1，压力 -1，效率 +1"},
	"roughhouse": {"id": "roughhouse", "name": "课间打闹", "icon": "💥", "positive": false, "pool": true, "desc": "邻接课时经验 -1/格；心情 +2，体力 -1，脑力 -1；邻接体育课额外心情 +1/格"},
	"daydream": {"id": "daydream", "name": "走神发呆", "icon": "🌫️", "positive": false, "pool": true, "desc": "每邻接一格课时，该格经验等效 -0.5（多格叠加）；脑力 -1"},
	"chatBeh": {"id": "chatBeh", "name": "闲聊", "icon": "🗣️", "positive": false, "pool": true, "desc": "全局：心情 +1；无知识产出"},
	"notes": {"id": "notes", "name": "整理笔记", "icon": "📝", "positive": true, "pool": true, "desc": "每邻接一格课时，该格经验等效 +0.25×等级（多格叠加）；脑力 +0.5/回合"},
	"morning": {"id": "morning", "name": "晨读", "icon": "☀️", "positive": true, "pool": true, "desc": "每邻接一格语文课/英语课，该格经验等效 +0.2×等级（多格叠加）；心情 -0.3/回合"},
	"eveningReview": {"id": "eveningReview", "name": "睡前复盘", "icon": "🌙", "positive": true, "pool": true, "desc": "每邻接一格自习/课时，该格经验等效 +0.15×等级（多格叠加）；心情 -0.3/回合（占用睡眠时间的小代价）"},
	"preview": {"id": "preview", "name": "课前预习", "icon": "👀", "positive": true, "pool": true, "desc": "每邻接一格课时，该格经验等效 +0.2×等级（铺垫效应）"},
}
const ANSWER_BEHAVIORS := {
	"review": {"id": "review", "name": "审题", "icon": "🔍", "kind": "positive", "desc": "邻接题目 ×1.2（应用题再 ×1.1）；消耗 1 体力（B 档：预读作用于任意题）"},
	"answer": {"id": "answer", "name": "答题", "icon": "✍️", "kind": "positive", "desc": "邻接题目 未解→已解（单向标记）；消耗 3 体力 4 逻辑 8 知识——做完了才谈做没做对"},
	"check": {"id": "check", "name": "检查", "icon": "✅", "kind": "positive", "desc": "只作用于已解题：确定性 +0.15/次（至多 2 次）；消耗 1 体力 2 逻辑（递进次 2 体力）"},
	"focus": {"id": "focus", "name": "思考", "icon": "🎯", "kind": "positive", "desc": "邻接题目难度档 -1（确定性公式 −0.10×档）；消耗 3 逻辑（失败照扣）"},
	"guess": {"id": "guess", "name": "蒙题", "icon": "🎲", "kind": "negative", "desc": "只作用于未解题 ×0.6（蒙=草稿分兜底）；免费"},
	"nervous": {"id": "nervous", "name": "紧张", "icon": "😰", "kind": "negative", "desc": "邻接已解题 确定性 −0.10（动摇确认度，不打回未解）；压力 +1"},
	"skip": {"id": "skip", "name": "跳过", "icon": "⏭️", "kind": "negative", "desc": "邻接题目中基础分最高的一题记 0 分，返还 1 体力"},
}
const HOBBIES := {
	"reading": {"id": "reading", "name": "喜爱阅读", "icon": "📖", "symbol": "reading", "desc": "每回合自动 1 格玩耍变阅读；脑力 +0.5/回合，思考 +1/回合"},
	"sports": {"id": "sports", "name": "喜爱运动", "icon": "🏃", "symbol": "sports", "desc": "每回合自动 1 格玩耍变体育；体力 +0.5/回合，压力 -0.5/回合"},
	"grind": {"id": "grind", "name": "习惯刷题", "icon": "🧠", "symbol": "grind", "desc": "每回合自动 1 格玩耍变刷题机；数学/英语经验 +0.5/回合，脑力 -0.3/回合"},
	"hobby": {"id": "hobby", "name": "有爱好", "icon": "🎨", "symbol": "hobbyact", "desc": "每回合自动 1 格玩耍变爱好活动；心情 +1/回合，思考 +0.5/回合"},
}
const PERSONALITIES := [
	{"id": "nerd", "name": "书呆子", "icon": "🤓", "combo": ["reading", "grind"], "desc": "思考获得 ×1.15；心情 -0.5/回合"},
	{"id": "sunny", "name": "阳光少年", "icon": "🌞", "combo": ["sports", "hobby"], "desc": "压力 -1/回合，心情 +1/回合；知识经验 -5%"},
	{"id": "balanced", "name": "均衡发展", "icon": "⚖️", "combo": ["reading", "sports"], "desc": "所有经验与考试属性修正 +5%"},
	{"id": "talent", "name": "特长生", "icon": "🎯", "combo": ["grind", "hobby"], "desc": "所有学习方法的效果 +10%"},
	{"id": "arts", "name": "文艺少年", "icon": "🎭", "combo": ["reading", "hobby"], "desc": "语文经验 +8%；思考 +0.3/回合"},
	{"id": "doer", "name": "行动派", "icon": "⚡", "combo": ["sports", "grind"], "desc": "体力 +0.5/回合，效率 +1/回合"},
]
const QUEST_ORDER := ["mathBoost", "langAcc", "exclaim", "purify", "steady", "warnStamina", "warnMind", "combo",
	"perfectWeek", "zeroNeg", "fullNeighbor", "engCorner", "peGoal", "cuoZero", "warnMood", "warnStress"]
const QUESTS := {
	"mathBoost": {"id": "mathBoost", "kind": "main", "name": "周常·数学强化", "icon": "🔢", "desc": "本周让 ≥2 个正向行为落在数学课时旁——定向抽取入池后按落位概率生效，可配合重摇调整", "rewardText": "本周数学经验 ×1.15", "reward": {"expMathMult": 1.15}},
	"langAcc": {"id": "langAcc", "kind": "main", "name": "周常·语言积累", "icon": "📖", "desc": "本周让「晨读」或「阅读课外书」有机会落在语文/英语课时旁——抽取入池+重摇提高落位概率", "rewardText": "思考 +2", "reward": {"think": 2.0}},
	"exclaim": {"id": "exclaim", "kind": "challenge", "name": "挑战·感叹号", "icon": "❗", "desc": "本周结算触发 ≥3 次感叹号（单格加成 ≥1.0）", "rewardText": "思考 +2、积分 +20", "reward": {"think": 2.0, "sp": 20.0}},
	"purify": {"id": "purify", "kind": "challenge", "name": "挑战·净化", "icon": "🧹", "desc": "本周清除 ≥2 张负向行为", "rewardText": "错题本顿悟进度 +1", "reward": {"methodProgress": "cuotiben"}},
	"steady": {"id": "steady", "kind": "main", "name": "状态·稳心态", "icon": "🧘", "desc": "周末结算时压力 ≤45", "rewardText": "积分 +25", "reward": {"sp": 25.0}},
	"warnStamina": {"id": "warnStamina", "kind": "warn", "name": "警告·体能", "icon": "⚠️", "desc": "体力 <35 时发布：本周课表含体育课（高一可用每周免费换课调整；初中课表随机，无把握可拒绝）", "rewardText": "完成无奖励；拒绝 → 效率 -10", "penalty": {"efficiency": -10.0}},
	"warnMind": {"id": "warnMind", "kind": "warn", "name": "警告·心魔", "icon": "🌀", "desc": "负面 ≥2 时发布：本周用消耗品或错题本清除 ≥1 张负向行为", "rewardText": "完成无奖励；拒绝 → 下周积分 -20", "penalty": {"spNext": -20.0}},
	"combo": {"id": "combo", "kind": "hidden", "name": "隐藏·三科联动", "icon": "🔮", "desc": "本周同时触发语文/英语方法加成与数学方法加成", "rewardText": "顿悟进度 +1（最低级未满级方法）", "reward": {"methodProgressAny": 1}},
	"perfectWeek": {"id": "perfectWeek", "kind": "challenge", "name": "挑战·满分周", "icon": "💯", "desc": "本周盘面不落负向行为（消耗品/锁格可挡）且结算 ≥2 次感叹号", "rewardText": "思考 +2、积分 +30", "reward": {"think": 2.0, "sp": 30.0}},
	"zeroNeg": {"id": "zeroNeg", "kind": "challenge", "name": "挑战·心无杂念", "icon": "🧘", "desc": "本周盘面负向行为 0 落位——用消耗品与锁格挡住入盘负卡", "rewardText": "顿悟进度 +1", "reward": {"methodProgressAny": 1}},
	"fullNeighbor": {"id": "fullNeighbor", "kind": "challenge", "name": "挑战·全邻接", "icon": "🔗", "desc": "本周 ≥4 个正向行为都落在课时旁——抽够正向卡+重摇提高整组落位", "rewardText": "思考 +3", "reward": {"think": 3.0}},
	"engCorner": {"id": "engCorner", "kind": "main", "name": "周常·英语角", "icon": "🗣️", "desc": "本周让 ≥2 个正向行为落在英语课时旁（抽取入池+重摇）", "rewardText": "本周英语经验 ×1.1", "reward": {"expEngMult": 1.1}},
	"peGoal": {"id": "peGoal", "kind": "main", "name": "周常·体育达标", "icon": "⚽", "desc": "本周课表含体育课且结算体力回升（高一可换课排入体育；体力靠特训/休息向行为回升）", "rewardText": "体力 +5", "reward": {"stamina": 5.0}},
	"cuoZero": {"id": "cuoZero", "kind": "main", "name": "周常·错题清零", "icon": "📕", "desc": "本周错题本清除 ≥1 张负向", "rewardText": "积分 +15", "reward": {"sp": 15.0}},
	"warnMood": {"id": "warnMood", "kind": "warn", "name": "警告·心情", "icon": "💔", "desc": "心情 <35 时发布：本周盘面爱好/玩耍格 ≥2 个（重摇可整盘重随机，无把握可拒绝）", "rewardText": "完成无奖励；拒绝 → 心情 -5", "penalty": {"mood": -5.0}},
	"warnStress": {"id": "warnStress", "kind": "warn", "name": "警告·压力", "icon": "🌡️", "desc": "压力 >70 时发布：本周盘面玩耍格 ≤1 个（重摇可整盘重随机，无把握可拒绝）", "rewardText": "完成无奖励；拒绝 → 压力 +5", "penalty": {"stress": 5.0}},
	# V11 R11-1 章节制：5 学段章目标（章开局确定性注入，零 rng）
	"chAdj3": {"id": "chAdj3", "kind": "chapter", "name": "章目标·邻接布局", "icon": "⛓️", "desc": "【初一章】本周正向行为的邻接课时总数 ≥3——抽取入池+重摇可提高落位概率", "rewardText": "积分 +15", "reward": {"sp": 15.0}},
	"chLock": {"id": "chLock", "kind": "chapter", "name": "章目标·锁格取舍", "icon": "🔒", "desc": "【初二三章】本周使用 1 次免费锁格，保住课时旁的正向落位", "rewardText": "积分 +15", "reward": {"sp": 15.0}},
	"chSwap": {"id": "chSwap", "kind": "chapter", "name": "章目标·课表自选", "icon": "🗓️", "desc": "【高一章】累计换课 2 次，为选科试课", "rewardText": "积分 +15", "reward": {"sp": 15.0}},
	"chTrack": {"id": "chTrack", "kind": "chapter", "name": "章目标·选科分叉", "icon": "🧭", "desc": "【高二章】体验选科专属规则 2 周（物理检查强化/历史心情放宽）", "rewardText": "积分 +15", "reward": {"sp": 15.0}},
	"chSprint": {"id": "chSprint", "kind": "chapter", "name": "章目标·冲刺窗口", "icon": "🔥", "desc": "【高三章】冲刺周顶住压力：冲刺状态且结算压力 ≥60", "rewardText": "积分 +20", "reward": {"sp": 20.0}},
}

# ============ V10.2 年代与同学点缀 ============
const CLASSMATE_NAMES := ["林小雨", "陈皓", "王梦琪", "赵子轩", "李思远", "周婷婷", "吴宇森", "郑凯"]

# ============ 运行时构建（依赖 data/*.json） ============
var JUNIOR_PLUS := []
var D := {}
var SUBJECT_IDS: Array = []
var LEVELS: Array = []
var LEVEL_EXP: Array = []
var SUBJECTS := {}
var COURSES := {}
var METHODS := {}
var METHODS_DATA := {}
var METHOD_ORDER: Array = []
var STARTER_METHODS: Array = []
var METHOD_UNLOCK := {}
var QUESTION_TYPES: Array = []
var STAGE_DATA := {}
var STAGE_CONFIG := {}
var STAGE_ORDER: Array = []
var TIERS := {}
var GRADE_TIERS: Array = []
var SENIOR_TIERS: Array = []
var GAOKAO_TIERS: Array = []
var RETAINED_TIER := {}
var NEG_HABITS := {}
var NEG_HABIT_ORDER: Array = []
var LOGICS := {}
var LOGIC_ORDER: Array = []
var BAG_EQUIPS := {}
var ITEMS := {}
var FAMILY_ITEMS := {}
# ============ V10.2 R1：家庭/社会物品获得链 ============
var FAMILY_ITEM_IDS: Array = []
var SHOP_SECTIONS: Array = []
var INTEREST_CLASSES: Dictionary = {}
const INTEREST_SKILL_CAP := 8
const INTEREST_HOBBY_GATE := 4
var HABITS := {}
var HABIT_ORDER: Array = []
var STORY := {}
var SYS_LINES := {}
var ENDINGS := {}
var ENDING_VARIANTS: Dictionary = {}
const CORE_ENDINGS := ["perfect", "comeback", "balanced", "specialty", "intl", "ordinary", "relapse", "judge"]
const ULTIMATE_ENDING := "trueRewind"
var NEIGHBORS: Array = []
var WEEK_EVENTS: Array = []
var EXTRA_WEEK_EVENTS: Array = []
var EXTRA_NEG_EVENTS: Array = []
var NEG_WEEK_EVENTS: Array = []
var BEHAVIOR_POOL: Array = []
var ANSWER_POOL: Array = []
var ANSWER_POSITIVE: Array = []
var ANSWER_NEGATIVE: Array = []


func _init(files: Dictionary) -> void:
	D = files
	SUBJECT_IDS = D.subjects.keys()
	LEVELS = D.knowledge.levels
	LEVEL_EXP = D.knowledge.levelExp
	SUBJECTS = D.subjects
	STAGE_DATA = D.stages
	STAGE_CONFIG = STAGE_DATA.stages
	STAGE_ORDER = STAGE_DATA.order
	QUESTION_TYPES = D.questions
	TIERS = D.tiers
	GRADE_TIERS = TIERS.grades
	SENIOR_TIERS = TIERS.senior
	GAOKAO_TIERS = TIERS.gaokao
	RETAINED_TIER = {}
	for t in GRADE_TIERS:
		if float(t.rank) == 0.0:
			RETAINED_TIER = t
			break
	NEG_HABITS = D.negatives.negatives
	NEG_HABIT_ORDER = D.negatives.order
	LOGICS = D.logics.logics
	LOGIC_ORDER = D.logics.order
	METHODS_DATA = D.methods.methods
	METHOD_ORDER = D.methods.order
	STARTER_METHODS = D.methods.starters
	HABITS = D.habits
	HABIT_ORDER = []
	for h in HABIT_SOURCE_ORDER:
		HABIT_ORDER.append(h)
	for h in GENERIC_HABIT_ORDER:
		HABIT_ORDER.append(h)
	BAG_EQUIPS = D.items.equips
	FAMILY_ITEMS = D.items.family
	FAMILY_ITEM_IDS = []
	for k in FAMILY_ITEMS:
		FAMILY_ITEM_IDS.append(k)
	STORY = D.story
	SYS_LINES = D.system_lines
	ENDINGS = D.endings.endings.duplicate(true)
	ENDING_VARIANTS = D.endings.get("variants", {})
	for id in ENDING_VARIANTS:
		var variant: Dictionary = ENDING_VARIANTS[id]
		var group := str(variant.art_group)
		var entry: Dictionary = ENDINGS[group].duplicate(true)
		entry.merge(variant, true)
		entry.id = id
		entry.epilogue.beats[0] = str(variant.text)
		ENDINGS[id] = entry
	ENDINGS[ULTIMATE_ENDING] = D.endings.ultimate
	JUNIOR_PLUS = ["junior_y1", "junior_y2", "junior_y3"] # V12 §15.9.4：初中 6 章拆分（同学关系从初一就有）
	for s in SENIOR_IDS:
		JUNIOR_PLUS.append(s)

	# COURSES：学科课 + 体育/自习/班会
	COURSES = {}
	for sid in SUBJECT_IDS:
		var s: Dictionary = SUBJECTS[sid]
		COURSES[sid] = {
			"id": sid, "name": str(s.name) + "课", "icon": s.icon, "base": float(s.courseBase),
			"sub": str(s.name) + " +" + str(s.courseBase),
			"desc": "每格：" + str(s.name) + "经验 +" + str(s.courseBase) + "/回合", "subject": sid,
		}
	COURSES.pe = {"id": "pe", "name": "体育课", "icon": "⚽", "base": 0.0, "sub": "体力+2 压力-1", "desc": "每格：体力 +2，压力 -1；邻接课间打闹额外心情 +1", "subject": null}
	COURSES.self = {"id": "self", "name": "自习课", "icon": "📝", "base": 1.0, "sub": "在修科目各 +1.0", "desc": "每格：当前学段在修科目各 +1.0 经验；邻接错题本 ×2", "subject": null}
	COURSES.meeting = {"id": "meeting", "name": "班会课", "icon": "🧑‍🏫", "base": 0.0, "sub": "心情+1 压力-1", "desc": "每格：心情 +1，压力 -1", "subject": null}

	# METHODS：dailyDesc/examDesc 统一折叠为 desc（显示文案随 T5 界面再细化）
	METHODS = {}
	for id in METHOD_ORDER:
		var d: Dictionary = METHODS_DATA[id]
		METHODS[id] = {"id": id, "name": d.name, "icon": d.icon, "maxLv": float(d.maxLv), "specRef": d.get("specRef"), "desc": d.desc}
	METHOD_UNLOCK = {}
	for id in METHOD_ORDER:
		var u: Variant = METHODS_DATA[id].get("unlock")
		if u == null:
			continue
		METHOD_UNLOCK[id] = {"desc": u.desc, "cond": u.cond}

	# ITEMS：消耗品 + 背包扩容 + 家庭代售
	ITEMS = {}
	for k in D.items.consumables:
		ITEMS[k] = D.items.consumables[k]
	ITEMS.bag1 = {"id": "bag1", "name": "背包扩容 Lv1", "icon": "🧰", "price": 80.0, "kind": "bagup", "tag": "系统商城", "desc": "背包扩到 3×2（6 格）"}
	ITEMS.bag2 = {"id": "bag2", "name": "背包扩容 Lv2", "icon": "🧰", "price": 120.0, "kind": "bagup", "tag": "系统商城", "desc": "背包扩到 3×3（9 格）"}
	ITEMS.bag3 = {"id": "bag3", "name": "背包扩容 Lv3", "icon": "🧰", "price": 180.0, "kind": "bagup", "tag": "系统商城", "desc": "背包扩到 4×3（12 格）"}
	ITEMS.tutor = FAMILY_ITEMS.tutor
	ITEMS.cram = FAMILY_ITEMS.cram
	ITEMS.phone = FAMILY_ITEMS.phone
	# B37 §C3：家庭/社会物品上架（真实机制注释 9 件；grandpaBooks/quietroom 事件主源，商城兜底可购）
	for fid in ["deskcorner", "eveningtalk", "librarytrip", "magazine", "rulecorner", "rewardcontract", "grandpaBooks", "cousinTutor", "quietroom"]:
		ITEMS[fid] = FAMILY_ITEMS[fid]
	SHOP_SECTIONS = [
		{"name": "背包扩容", "ids": ["bag1", "bag2", "bag3"]},
		{"name": "背包装备", "ids": BAG_EQUIP_ORDER},
		{"name": "方法", "ids": ["xueba"]},
		{"name": "一次性", "ids": ["spring"]},
		{"name": "消耗品", "ids": ["sticker", "reroll", "energy", "mindcard", "checkup", "sprint", "talk", "coffee", "mint", "looseleaf", "wordcard", "highlighter", "eyedrop", "milk", "mockpaper", "penrefill", "timetape", "puzzlebook", "fruit"]}, # B37 §C2：+12 教育消耗品（买即用）
		{"name": "家庭·社会", "ids": ["tutor", "cram", "phone", "deskcorner", "eveningtalk", "librarytrip", "magazine", "rulecorner", "rewardcontract", "grandpaBooks", "cousinTutor", "quietroom"]}, # B37 §C3：+9
	]
	INTEREST_CLASSES = D.items.get("interestClasses", {})
	if not INTEREST_CLASSES.is_empty():
		SHOP_SECTIONS.append({"name": "兴趣班", "ids": INTEREST_CLASSES.keys()})

	# 行为池 / 答题池（保持 JS 对象插入顺序）
	BEHAVIOR_POOL = []
	for k in BEHAVIORS:
		if BEHAVIORS[k].pool:
			BEHAVIOR_POOL.append(BEHAVIORS[k])
	ANSWER_POOL = []
	for k in ANSWER_BEHAVIORS:
		ANSWER_POOL.append(ANSWER_BEHAVIORS[k])
	ANSWER_POSITIVE = []
	ANSWER_NEGATIVE = []
	for a in ANSWER_POOL:
		if a.kind == "positive":
			ANSWER_POSITIVE.append(a)
		else:
			ANSWER_NEGATIVE.append(a)

	# 8 邻域
	NEIGHBORS = []
	for i in range(25):
		var r := i / 5
		var c := i % 5
		var arr: Array = []
		for dr in range(-1, 2):
			for dc in range(-1, 2):
				if dr == 0 and dc == 0:
					continue
				var nr := r + dr
				var nc := c + dc
				if nr >= 0 and nr < 5 and nc >= 0 and nc < 5:
					arr.append(nr * 5 + nc)
		NEIGHBORS.append(arr)

	# 周事件表（cond 为 Callable；判定顺序与 engine.js 一致）
	WEEK_EVENTS = [
		{"id": "quiz", "name": "突击小测", "icon": "📝", "desc": "本周数学课时经验 ×1.3，压力 +2"},
		{"id": "seat", "name": "换座位", "icon": "🔄", "desc": "本周行为落位强制重摇一次"},
		{"id": "activity", "name": "课外活动", "icon": "🎨", "desc": "本周多 1 个玩耍格"},
		{"id": "praise", "name": "老师表扬", "icon": "🌟", "desc": "本周心情 +5，思考 +1"},
		{"id": "sick", "name": "生病请假", "icon": "🤒", "desc": "本周课时少 1 格，体力 -5", "dayDelta": -1.0}, # V12 D8：病假周少上 1 天（weekDays-1）
		{"id": "parent", "name": "家长会", "icon": "🏫", "desc": "本周压力 +3，下周积分获取 +20%"},
		# V10.2 A 批（无条件池，温和档）
		{"id": "buddyHelp", "name": "同学互助", "icon": "🤝", "desc": "本周积分 +10，心情 +3"},
		{"id": "canteen", "name": "食堂新窗口", "icon": "🍜", "desc": "本周心情 +4"},
		{"id": "blackout", "name": "停电晚自习", "icon": "🕯️", "desc": "本周思考 +2，压力 +2"},
		{"id": "rankSwing", "name": "月考排名波动", "icon": "📊", "desc": "本周心情随机 ±5"},
		{"id": "sprint", "name": "期末冲刺周", "icon": "🔥", "desc": "本周经验 ×1.1，压力 +3"},
		{"id": "sportsMeet", "name": "运动会", "icon": "🏃", "desc": "本周心情 +8，体力 -4"},
		{"id": "fluSeason", "name": "换季感冒潮", "icon": "🤧", "desc": "本周体力 -4"},
		{"id": "library", "name": "图书馆新书", "icon": "📚", "desc": "本周语文课经验 ×1.1"},
		{"id": "newYear", "name": "元旦联欢", "icon": "🎉", "desc": "本周心情 +10，压力 -5"},
		{"id": "contestSign", "name": "竞赛报名", "icon": "✍️", "desc": "本周思考 +2，压力 +3"},
		{"id": "selfCheck", "name": "自习小灶", "icon": "💡", "desc": "本周自习课经验 ×1.15"},
		{"id": "morningRun", "name": "晨跑打卡", "icon": "🌅", "desc": "本周体力 +5，压力 -2"},
		{"id": "boardNews", "name": "黑板报征稿", "icon": "🖌️", "desc": "本周心情 +5，积分 +8"},
		{"id": "rainDay", "name": "连绵阴雨", "icon": "🌧️", "desc": "本周心情 -3"},
	]
	EXTRA_WEEK_EVENTS = [
		{"id": "contestEv", "name": "竞赛机会", "icon": "🏆", "desc": "本周数学课时经验 ×1.15。报名还是让贤？（数学 ≥B 时出现）", "cond": func(s): return level_of_exp(_or(s.exp.get("math"), 0.0)) >= 4.0, "choices": [
			{"id": "contest_go", "label": "报名参赛", "desc": "思考 +3、压力 +4", "fx": {"think": 3.0, "stress": 4.0}, "chainNext": "contestPrep"},
			{"id": "contest_pass", "label": "专心课内", "desc": "心情 +4、积分 +10", "fx": {"mood": 4.0, "sp": 10.0}, "chainEnd": true}
		]},
		{"id": "artFest", "name": "艺术节", "icon": "🎭", "desc": "本周心情 +10、积分 +20。登台还是幕后？（有爱好时出现）", "cond": func(s): return (s.hobbies if s.hobbies else []).size() > 0, "choices": [
			{"id": "art_stage", "label": "登台表演", "desc": "心情 +6、体力 -4", "fx": {"mood": 6.0, "stamina": -4.0}},
			{"id": "art_help", "label": "幕后帮忙", "desc": "同学羁绊 +1、积分 +10", "fx": {"classBond": 1.0, "sp": 10.0}}
		]},
		{"id": "love", "name": "早恋/暗恋", "icon": "💌", "desc": "青春期的心事：递纸条还是憋着？", "cond": func(s): return JUNIOR_PLUS.has(s.stageId), "choices": [
			{"id": "love_note", "label": "递纸条", "desc": "心情 +10、效率 -5", "fx": {"mood": 10.0, "eff": -5.0}, "chainNext": "loveMeet"},
			{"id": "love_hold", "label": "憋着", "desc": "压力 +8、思考 +2", "fx": {"stress": 8.0, "think": 2.0}, "chainEnd": true}
		]},
		{"id": "peExam", "name": "体育中考", "icon": "🏅", "desc": "初三体测：突击特训还是保文化课？（体力 ≥60 结算心情 +5；<40 心情 -3）", "cond": func(s): return s.stageId == "junior_y3", "choices": [
			{"id": "pe_train", "label": "突击特训", "desc": "体力 +6、压力 +3", "fx": {"stamina": 6.0, "stress": 3.0}},
			{"id": "pe_keep", "label": "保文化课", "desc": "思考 +2、心情 -2", "fx": {"think": 2.0, "mood": -2.0}}
		]},
		# V10.2 B 批 · 年代事件线（era_year/era_month 判定；一次性事件 once 键）
		{"id": "olympicBid", "name": "北京申奥成功", "icon": "🎆", "desc": "申奥之夜，本夜如何度过？（一次性）", "cond": func(s): return not era_once(s, "olympic") and _or(s.get("round"), 1.0) <= 2.0 and era_year(s) >= 2001, "once": "olympic", "choices": [
			{"id": "olympic_sq", "label": "去广场欢庆", "desc": "心情 +15、全科经验 ×0.9（熬夜）", "fx": {"mood": 15.0, "expAllMult": 0.9}},
			{"id": "olympic_study", "label": "在家刷题", "desc": "本周数学经验 ×1.3、心情 -5", "fx": {"mathExpMult": 1.3, "mood": -5.0}},
			{"id": "olympic_tv", "label": "同学家看 TV", "desc": "心情 +8、同学羁绊 +1", "fx": {"mood": 8.0, "classBond": 1.0}}
		]},
		{"id": "qqChat", "name": "QQ 网聊", "icon": "💬", "desc": "小企鹅头像在闪：聊还是不聊？", "cond": func(s): return JUNIOR_PLUS.has(s.stageId), "choices": [
			{"id": "qq_allnight", "label": "聊个通宵", "desc": "心情 +8、效率 -5", "fx": {"mood": 8.0, "eff": -5.0}},
			{"id": "qq_quiet", "label": "只看不说", "desc": "心情 +4", "fx": {"mood": 4.0}}
		]},
		{"id": "jayAlbum", "name": "周杰伦新专辑", "icon": "🎧", "desc": "随身听单曲循环：心情 +8", "cond": func(s): return era_year(s) >= 2002},
		{"id": "yaoNba", "name": "姚明登陆 NBA", "icon": "🏀", "desc": "本周体育课热血加倍（体育产出隐含）", "cond": func(s): return era_year(s) >= 2002},
		{"id": "superGirl", "name": "超级女声", "icon": "🎤", "desc": "全班都在追：追直播还是偷偷练歌？", "cond": func(s): return era_year(s) == 2005, "choices": [
			{"id": "sg_watch", "label": "全班追直播", "desc": "心情 +8", "fx": {"mood": 8.0}},
			{"id": "sg_practice", "label": "偷偷练歌", "desc": "思考 +2、心情 +3", "fx": {"think": 2.0, "mood": 3.0}}
		]},
		{"id": "phs", "name": "家里买了小灵通", "icon": "📞", "desc": "联系方便：心情 +3，积分 +10（一次）", "cond": func(s): return not era_once(s, "phs") and era_year(s) >= 2003, "once": "phs"},
		{"id": "sars", "name": "非典停课", "icon": "😷", "desc": "停课两周（产出 ×0.8）：在家自习还是通宵游戏？", "cond": func(s): return era_year(s) == 2003 and era_month(s) >= 2 and era_month(s) <= 6, "choices": [
			{"id": "sars_study", "label": "在家自习", "desc": "思考 +3、心情 -8", "fx": {"think": 3.0, "mood": -8.0}},
			{"id": "sars_game", "label": "通宵游戏", "desc": "心情 +15、压力 +5", "fx": {"mood": 15.0, "stress": 5.0}}
		]},
		{"id": "netBan", "name": "网吧严查", "icon": "🚫", "desc": "查得严：还去吗？", "cond": func(s): return era_year(s) >= 2002, "neg": true, "choices": [
			{"id": "netban_go", "label": "翻墙去", "desc": "心情 +12、压力 +8", "fx": {"mood": 12.0, "stress": 8.0}},
			{"id": "netban_no", "label": "不去了", "desc": "积分 +10、心情 -6", "fx": {"sp": 10.0, "mood": -6.0}}
		]},
		# V10.2 C 批 · 同学点缀
		{"id": "noteLend", "name": "同学借笔记", "icon": "📒", "desc": "TA 借走了你的笔记，还回来时夹了张字条", "cond": func(s): return JUNIOR_PLUS.has(s.stageId)},
		{"id": "dutyTogether", "name": "一起值日", "icon": "🧹", "desc": "和同学打扫卫生：心情 +5，体力 -3", "cond": func(s): return JUNIOR_PLUS.has(s.stageId)},
		{"id": "paperNote", "name": "传纸条", "icon": "📄", "desc": "上课传纸条被没收：心情 +4，压力 -2", "cond": func(s): return JUNIOR_PLUS.has(s.stageId)},
		{"id": "teased", "name": "被起哄", "icon": "😜", "desc": "同学起哄你和 TA：心情 -3", "cond": func(s): return JUNIOR_PLUS.has(s.stageId)},
		{"id": "birthday", "name": "同学生日", "icon": "🎂", "desc": "凑份子买礼物：心情 +6，积分 -10", "cond": func(s): return JUNIOR_PLUS.has(s.stageId)},
		# V10.2 D 批 · 家庭事件链
		{"id": "reportGood", "name": "成绩单签字·进步", "icon": "✍️", "desc": "爸妈很满意：积分 +20，心情 +5", "cond": func(s): return s.get("lastTierRank") != null and float(s.lastTierRank) >= 2.0},
		{"id": "reportBad", "name": "成绩单签字·下滑", "icon": "📉", "desc": "爸妈脸色不好：压力 +8，本周积分 -10%", "cond": func(s): return s.get("lastTierRank") != null and float(s.lastTierRank) == 0.0, "neg": true},
		{"id": "houseTalk", "name": "学区房话题", "icon": "🏠", "desc": "饭桌话题：好学校与学区房", "cond": func(s): return s.stageId == "junior_y1"},
		{"id": "newYearMoney", "name": "压岁钱", "icon": "🧧", "desc": "过年的压岁钱：积分 +30", "cond": func(s): return (era_month(s) == 1 or era_month(s) == 2) and era_year(s) >= 2002},
		{"id": "siblingShare", "name": "哥哥的旧教辅", "icon": "📖", "desc": "旧书不旧：语/数课经验 ×1.05（一世）", "cond": func(s): return not era_once(s, "sibling") and s.stageId == "junior_y1", "once": "sibling"},
		{"id": "tutorOffer", "name": "爸妈请家教", "icon": "👩‍🏫", "desc": "成绩单之后：单科经验 +15%/周（一世）", "cond": func(s): return (s.get("lastTierRank") != null and float(s.lastTierRank) == 0.0) and not era_once(s, "tutor"), "once": "tutor"},
		{"id": "consoleGift", "name": "考试季的游戏机", "icon": "🎮", "desc": "爸妈松口买了游戏机：心情 +10，压力 -5（一世）", "cond": func(s): return s.stageId == "senior_y1" and not era_once(s, "console"), "once": "console"},
		{"id": "expectTalk", "name": "父母的期望", "icon": "🎯", "desc": "望子成龙：任务奖励 +10%，压力 +3/周（一世）", "cond": func(s): return not era_once(s, "expect") and (s.get("lastTierRank") != null and float(s.lastTierRank) >= 2.0), "once": "expect"},
		# ===== V14 T10 新增单发事件（10 条；千禧年代感续池）=====
		{"id": "mp3Share", "name": "同学的 MP3", "icon": "🎵", "desc": "一副耳机分两半：一起听完这张专辑？", "cond": func(s): return era_year(s) >= 2003, "choices": [
			{"id": "mp3_listen", "label": "一起听", "desc": "心情 +8、同学羁绊 +1", "fx": {"mood": 8.0, "classBond": 1.0}},
			{"id": "mp3_return", "label": "先还回去", "desc": "思考 +2、积分 +5", "fx": {"think": 2.0, "sp": 5.0}}
		]},
		{"id": "blackboardDuty", "name": "板报任务", "icon": "🖌️", "desc": "老师点名你画板报：接还是推？", "cond": func(s): return JUNIOR_PLUS.has(s.stageId), "choices": [
			{"id": "bb_accept", "label": "接下画", "desc": "心情 +5、羁绊 +1、效率 -3", "fx": {"mood": 5.0, "classBond": 1.0, "eff": -3.0}},
			{"id": "bb_pass", "label": "推荐别人", "desc": "压力 +2、积分 +8", "fx": {"stress": 2.0, "sp": 8.0}}
		]},
		{"id": "lostEraser", "name": "橡皮失踪案", "icon": "🔍", "desc": "同桌的橡皮又没了——你帮着找吗？", "cond": func(s): return true, "choices": [
			{"id": "le_help", "label": "翻遍教室", "desc": "羁绊 +1、体力 -2", "fx": {"classBond": 1.0, "stamina": -2.0}},
			{"id": "le_away", "label": "装没看见", "desc": "心情 +2", "fx": {"mood": 2.0}}
		]},
		{"id": "basketballPick", "name": "放学球局", "icon": "🏀", "desc": "三缺一等你——去不去？", "cond": func(s): return float(s.stats.stamina) >= 40.0, "choices": [
			{"id": "bb_go", "label": "上场", "desc": "体力 -4、心情 +8、羁绊 +1", "fx": {"stamina": -4.0, "mood": 8.0, "classBond": 1.0}},
			{"id": "bb_home", "label": "回家刷题", "desc": "思考 +3、心情 -2", "fx": {"think": 3.0, "mood": -2.0}}
		]},
		{"id": "hallwayNotice", "name": "广播站招新", "icon": "📻", "desc": "你的声音不错——试试播音员？", "cond": func(s): return JUNIOR_PLUS.has(s.stageId), "choices": [
			{"id": "hn_try", "label": "去试音", "desc": "心情 +6、效率 -4", "fx": {"mood": 6.0, "eff": -4.0}},
			{"id": "hn_skip", "label": "不凑热闹", "desc": "积分 +8", "fx": {"sp": 8.0}}
		]},
		{"id": "examPaperSwap", "name": "同桌的卷子递过来了", "icon": "📄", "desc": "考完对答案：同桌想和你逐题对——你刚考砸了一科", "cond": func(s): return s.stageId != "junior_y1", "choices": [
			{"id": "ep_face", "label": "硬着头皮对", "desc": "思考 +3、心情 -4", "fx": {"think": 3.0, "mood": -4.0}},
			{"id": "ep_dodge", "label": "先出去走走", "desc": "心情 +3、压力 -2", "fx": {"mood": 3.0, "stress": -2.0}}
		]},
		{"id": "momCall", "name": "妈妈来电话", "icon": "☎️", "desc": "「最近怎么样？」——报喜还是说实话？", "cond": func(s): return true, "choices": [
			{"id": "mc_good", "label": "都挺好的", "desc": "心情 +3、压力 +2", "fx": {"mood": 3.0, "stress": 2.0}},
			{"id": "mc_true", "label": "说实话", "desc": "压力 -5、羁绊 +1", "fx": {"stress": -5.0, "classBond": 1.0}}
		]},
		{"id": "studyGroup", "name": "组队自习邀约", "icon": "👥", "desc": "学霸邀你组队自习：去还是自己学？", "cond": func(s): return float(s.stats.brain) >= 45.0, "choices": [
			{"id": "sg_join", "label": "一起学", "desc": "思考 +2、羁绊 +1", "fx": {"think": 2.0, "classBond": 1.0}},
			{"id": "sg_solo", "label": "自己刷", "desc": "思考 +3、心情 -1", "fx": {"think": 3.0, "mood": -1.0}}
		]},
		{"id": "rainNoUmbrella", "name": "暴雨没带伞", "icon": "🌧️", "desc": "放学暴雨：淋回家还是等雨停？", "cond": func(s): return true, "choices": [
			{"id": "rn_run", "label": "冲进雨里", "desc": "体力 -3、心情 +6", "fx": {"stamina": -3.0, "mood": 6.0}},
			{"id": "rn_wait", "label": "多学一节课", "desc": "思考 +2、体力 -1", "fx": {"think": 2.0, "stamina": -1.0}}
		]},
		{"id": "chartPaper", "name": "偷看的成绩单", "icon": "🧾", "desc": "成绩单提前发到你手里：撕掉排名那一栏吗？", "cond": func(s): return s.get("lastTierRank") != null, "choices": [
			{"id": "cp_keep", "label": "原样交给爸妈", "desc": "压力 +4、思考 +2", "fx": {"stress": 4.0, "think": 2.0}},
			{"id": "cp_tear", "label": "撕了再交", "desc": "心情 +5、压力 -3", "fx": {"mood": 5.0, "stress": -3.0}}
		]},
		# V14 T10 班长线链头（EVENT_CHAINS.monitorPick[0]）
		{"id": "monitorPick", "name": "被点名当班长", "icon": "🎖️", "desc": "老师点你当班长：接，还是让贤？", "cond": func(s): return JUNIOR_PLUS.has(s.stageId) and float(s.counters.get("classBond", 0.0)) >= 2.0, "choices": [
			{"id": "mp_accept", "label": "接下", "desc": "羁绊 +1、心情 +6、压力 +3", "fx": {"classBond": 1.0, "mood": 6.0, "stress": 3.0}, "chainNext": "monitorServe"},
			{"id": "mp_refuse", "label": "婉拒", "desc": "压力 -2、思考 +1", "fx": {"stress": -2.0, "think": 1.0}, "chainEnd": true}
		]},
	]
	EXTRA_NEG_EVENTS = [
		{"id": "familyStorm", "name": "家庭变故", "icon": "⛈️", "neg": true, "desc": "家里的难处：咬牙扛还是投奔同学？（每世首次损失减半）", "cond": func(_s): return true, "rate": 0.04, "relief": "familyRelief", "choices": [
			{"id": "storm_hold", "label": "咬牙扛住", "desc": "压力 +10、积分 -20", "fx": {"stress": 10.0, "sp": -20.0}},
			{"id": "storm_friend", "label": "同学家借住", "desc": "心情 -5、同学羁绊 +2", "fx": {"mood": -5.0, "classBond": 2.0}}
		]},
		{"id": "parentsFight", "name": "父母吵架", "icon": "💢", "neg": true, "desc": "门外的争吵：躲进题海还是找他们谈？（每世首次损失减半）", "cond": func(_s): return true, "rate": 0.03, "relief": "fightRelief", "choices": [
			{"id": "fight_hide", "label": "躲进题海", "desc": "压力 +5、思考 +3", "fx": {"stress": 5.0, "think": 3.0}},
			{"id": "fight_talk", "label": "找他们谈", "desc": "积分 -20、压力 -10", "fx": {"sp": -20.0, "stress": -10.0}}
		]},
	]
	NEG_WEEK_EVENTS = [
		{"id": "phone", "name": "沉迷手机", "icon": "📱", "neg": true, "cond": func(s): return _or0(s.counters.get("playHeavyStreak")) >= 3.0, "desc": "本周多 1 玩耍格、积分 -10%。上交还是躲着刷？", "choices": [
			{"id": "phone_hand", "label": "主动上交", "desc": "思考 +2、心情 -5、压力 +3", "fx": {"think": 2.0, "mood": -5.0, "stress": 3.0}},
			{"id": "phone_keep", "label": "躲着继续刷", "desc": "心情 +6、效率 -5", "fx": {"mood": 6.0, "eff": -5.0}}
		]},
		{"id": "rebel", "name": "叛逆期", "icon": "😤", "neg": true, "cond": func(s): return s.stats.stress > 60.0 and s.stats.mood < 40.0, "desc": "本周正向权重减半、心情 -2。硬刚还是冷静？", "choices": [
			{"id": "rebel_clash", "label": "硬刚一场", "desc": "心情 +5、压力 +6", "fx": {"mood": 5.0, "stress": 6.0}},
			{"id": "rebel_calm", "label": "冷静回避", "desc": "压力 -3、思考 +2", "fx": {"stress": -3.0, "think": 2.0}}
		]},
		{"id": "doubt", "name": "心魔反问", "icon": "🌀", "neg": true, "cond": func(s): return (s.negativeHabits if s.negativeHabits else []).size() >= 2, "desc": "本周思考获取减半。「我还行吗？」——硬扛还是透气？", "choices": [
			{"id": "doubt_push", "label": "咬牙硬扛", "desc": "思考 +3、压力 +5", "fx": {"think": 3.0, "stress": 5.0}},
			{"id": "doubt_rest", "label": "请假透气", "desc": "压力 -8、心情 +3", "fx": {"stress": -8.0, "mood": 3.0}}
		]},
		{"id": "cold", "name": "感冒请假", "icon": "🤧", "neg": true, "cond": func(s): return s.stats.stamina < 40.0, "desc": "本周体力 -6、落位少 1 张。卧床还是硬扛？", "choices": [
			{"id": "cold_rest", "label": "卧床休息", "desc": "体力 +8、心情 +2", "fx": {"stamina": 8.0, "mood": 2.0}},
			{"id": "cold_hard", "label": "带病硬扛", "desc": "思考 +2、体力 -4、压力 +3", "fx": {"think": 2.0, "stamina": -4.0, "stress": 3.0}}
		]},
	]
	_init_event_chains()


# V14 T10：后续事件只由已选分支触发，链头和单发继续走普通周事件池。
func _init_event_chains() -> void:
	for step in CHAIN_STEP_EVENTS:
		CHAIN_EVENTS[str(step.id)] = step
	for row in EXTRA_EVENT_SCENES:
		EXTRA_WEEK_EVENTS.append(_school_event(row))
	for scene in SHORT_CHAIN_ENDINGS:
		var root: String = scene[0]
		var step := _school_event(scene[1])
		CHAIN_EVENTS[str(step.id)] = step
		EVENT_CHAINS[root] = [root, step.id]
	for ev in EXTRA_WEEK_EVENTS:
		var id := str(ev.id)
		if not EVENT_CHAINS.has(id):
			continue
		ev.once = "eventChain:" + id
		var options: Array = ev.choices
		options[1 if id == "momCall" else 0].chainNext = EVENT_CHAINS[id][1]


func _school_event(row: Array) -> Dictionary:
	var choices: Array = []
	var fx_names := {"mood": "心情", "stress": "压力", "think": "思考", "stamina": "体力", "sp": "积分", "classBond": "羁绊"}
	for i in range(2):
		var opt: Array = row[4 + i]
		var fx: Dictionary = opt[1]
		var parts := PackedStringArray()
		for k in fx:
			parts.append("%s %+d" % [fx_names[k], int(fx[k])])
		choices.append({"id": "%s_%d" % [row[0], i], "label": opt[0], "desc": "、".join(parts), "fx": fx})
	return {"id": row[0], "name": row[1], "icon": row[2], "desc": row[3], "choices": choices, "react": row[6]}


# ============ V14 T10 事件链 ============
var CHAIN_EVENTS := {}
var EVENT_CHAINS := {
	"love": ["love", "loveMeet", "loveDecide"],            # 暗恋线：递纸条 → 回信 → 表白抉择
	"contestEv": ["contestEv", "contestPrep", "contestFinal"],   # 竞赛线：报名 → 备赛 → 决赛
	"monitorPick": ["monitorPick", "monitorServe", "monitorTalk"], # 班长线：被点名 → 干事 → 与老师谈心
}


## 链后续步骤事件（V14 T10；链头=既有事件，仅后续步在此定义）
var CHAIN_STEP_EVENTS := [
	# —— 暗恋线后续 ——
	{"id": "loveMeet", "name": "回信了", "icon": "💌", "desc": "纸条有了回音：放学校门口见？", "cond": func(s): return JUNIOR_PLUS.has(s.stageId), "choices": [
		{"id": "love_meet_go", "label": "去见面", "desc": "心情 +12、效率 -4", "fx": {"mood": 12.0, "eff": -4.0}, "chainNext": "loveDecide"},
		{"id": "love_meet_no", "label": "装作不知道", "desc": "压力 +6、思考 +3", "fx": {"stress": 6.0, "think": 3.0}, "chainEnd": true}
	]},
	{"id": "loveDecide", "name": "表白抉择", "icon": "💗", "desc": "关系到了要说破的时候。说，还是留在朋友位？", "cond": func(s): return JUNIOR_PLUS.has(s.stageId), "choices": [
		{"id": "love_confess", "label": "说出口", "desc": "心情 +15、压力 +6、羁绊 +2", "fx": {"mood": 15.0, "stress": 6.0, "classBond": 2.0}, "chainEnd": true},
		{"id": "love_keep", "label": "留在朋友位", "desc": "思考 +4、心情 -3、压力 -4", "fx": {"think": 4.0, "mood": -3.0, "stress": -4.0}, "chainEnd": true}
	]},
	# —— 竞赛线后续 ——
	{"id": "contestPrep", "name": "备赛冲刺", "icon": "📚", "desc": "初赛在即：一天两套题还是按课表走？", "cond": func(s): return level_of_exp(_or(s.exp.get("math"), 0.0)) >= 4.0, "choices": [
		{"id": "cp_hard", "label": "一天两套题", "desc": "数学 ×1.2、体力 -6、压力 +5", "fx": {"mathExpMult": 1.2, "stamina": -6.0, "stress": 5.0}, "chainNext": "contestFinal"},
		{"id": "cp_calm", "label": "按课表走", "desc": "压力 -3、思考 +2", "fx": {"stress": -3.0, "think": 2.0}, "chainNext": "contestFinal"}
	]},
	{"id": "contestFinal", "name": "决赛日", "icon": "🥇", "desc": "走进考场前，最后看一眼错题本。", "cond": func(s): return true, "choices": [
		{"id": "cf_win", "label": "放手一搏", "desc": "思考 +5、积分 +30、压力 +8", "fx": {"think": 5.0, "sp": 30.0, "stress": 8.0}, "chainEnd": true},
		{"id": "cf_steady", "label": "稳字当头", "desc": "思考 +3、心情 +5", "fx": {"think": 3.0, "mood": 5.0}, "chainEnd": true}
	]},
	# —— 班长线后续 ——
	{"id": "monitorServe", "name": "班务第一周", "icon": "📋", "desc": "收作业、出板报、协调值日——忙得过来吗？", "cond": func(s): return JUNIOR_PLUS.has(s.stageId), "choices": [
		{"id": "ms_allin", "label": "事事亲力", "desc": "羁绊 +2、体力 -5、效率 -3", "fx": {"classBond": 2.0, "stamina": -5.0, "eff": -3.0}, "chainNext": "monitorTalk"},
		{"id": "ms_delegate", "label": "学会分工", "desc": "羁绊 +1、思考 +3", "fx": {"classBond": 1.0, "think": 3.0}, "chainNext": "monitorTalk"}
	]},
	{"id": "monitorTalk", "name": "办公室谈心", "icon": "🫖", "desc": "班主任说：当班长，是耽误你，还是成全你？", "cond": func(s): return true, "choices": [
		{"id": "mt_keep", "label": "继续干", "desc": "羁绊 +1、心情 +8、压力 +4", "fx": {"classBond": 1.0, "mood": 8.0, "stress": 4.0}, "chainEnd": true},
		{"id": "mt_quit", "label": "让贤", "desc": "压力 -6、思考 +2、心情 -2", "fx": {"stress": -6.0, "think": 2.0, "mood": -2.0}, "chainEnd": true}
	]},
]





# id、标题、图标、情境、两项选择、性格反应主题。
const EXTRA_EVENT_SCENES := [
	["stationeryStall", "校门口的文具摊", "✏️", "新到的自动铅笔只剩一支，同桌也看中了。", ["让给同桌", {"classBond": 1}], ["用旧的就好", {"sp": 4}], "people"],
	["libraryStamp", "借书卡最后一格", "📚", "本月只剩一次借书机会，小说和练习册只能挑一本。", ["借小说", {"mood": 5}], ["借练习册", {"think": 2}], "study"],
	["busLastSeat", "末班车的空位", "🚌", "车上只剩一个座位，站一天的脚已经有点酸。", ["坐下歇一会", {"stamina": 4}], ["请更累的人坐", {"mood": 3, "stamina": -1}], "people"],
	["deskPlant", "窗台上的绿豆芽", "🌱", "自然课剩下几颗绿豆。你想看看它们能长多高。", ["带回家种", {"mood": 4}], ["画进观察本", {"think": 2}], "creative"],
	["cassetteRepair", "卡带卷进去了", "📼", "随身听突然不响了，磁带缠在转轴上。", ["用铅笔慢慢卷", {"think": 2, "stress": -1}], ["借同桌的听", {"classBond": 1}], "creative"],
	["canteenChange", "饭卡余额不够", "🍜", "阿姨已经把面盛好。后面的同学掏出了一枚硬币。", ["接受并约好还钱", {"classBond": 1, "sp": -2}], ["换一小碗", {"stamina": -2, "sp": 2}], "people"],
	["chalkDust", "黑板上的另一种解法", "🧮", "课后还有一道题没擦，老师的解法和你的不一样。", ["留一会儿推推看", {"think": 3, "stamina": -2}], ["抄下来明天再试", {"stress": -2}], "study"],
	["kiteWind", "操场起风了", "🪁", "运动会散场，有人翻出一只折好的纸风筝。", ["一起放一回", {"mood": 5, "stamina": -2}], ["坐台阶上看", {"stress": -3}], "creative"],
	["raincoatHook", "走廊滴答响", "☔", "雨衣把过道滴湿了。值日生找不到拖把。", ["一起擦干", {"classBond": 1, "stamina": -1}], ["提醒大家绕开", {"mood": 2}], "people"],
	["filmPhoto", "胶卷还剩一张", "📷", "春游结束，班里的傻瓜相机只剩最后一张。", ["拍全班背影", {"classBond": 1}], ["把镜头转向山顶", {"mood": 5}], "creative"],
	["bookCover", "包书皮的下午", "📕", "发了新课本，剩下的旧挂历刚好够包两本。", ["分给同桌一张", {"classBond": 1}], ["自己画张封面", {"mood": 4}], "creative"],
	["payphoneQueue", "公用电话排长队", "☎️", "零钱只够打一次，你还得告诉家里今天晚点回来。", ["排队打完再走", {"stress": -3}], ["托邻居捎个口信", {"classBond": 1}], "people"],
	["bellOff", "铃声慢了一分钟", "🔔", "墙上的钟比走廊铃声快一点，你以为已经迟到。", ["进门先稳一稳", {"stress": -2}], ["帮值日生对一下钟", {"think": 2}], "study"],
	["comicLend", "借出去的漫画", "📚", "一直没还的漫画回来了，末页夹着一张手绘书签。", ["回赠一张书签", {"classBond": 1}], ["趁课间重看结尾", {"mood": 4}], "creative"],
	["pencilBox", "铁笔盒掉下桌", "🖊️", "考试前，笔盒带着所有笔哗啦一声掉在地上。", ["慢慢捡齐", {"stress": -2}], ["借一支先用", {"classBond": 1}], "study"],
]

const SHORT_CHAIN_ENDINGS := [
	["blackboardDuty", ["blackboardShow", "板报终于完成了", "🖌️", "上一周答应画的板报引来隔壁班围观，署名处还空着。", ["写上所有人的名字", {"classBond": 2}], ["留下画室的小印章", {"mood": 6}], "creative"]],
	["studyGroup", ["studyGroupReview", "自习搭档来复盘", "📚", "上次组队留下了一道谁都没解出的题。今天有人带来第二种解法。", ["轮流讲给对方听", {"think": 3, "classBond": 1}], ["把不同解法抄进本子", {"think": 4}], "study"]],
	["hallwayNotice", ["hallwayBroadcast", "广播第一次开麦", "📻", "试音过了。录好的片头被临时换掉，只剩一张空白提词卡。", ["讲一件真正想讲的事", {"mood": 6}], ["念完新闻稳稳下台", {"stress": -4}], "creative"]],
	["momCall", ["momLetter", "包裹里多了一封信", "✉️", "上周那通电话之后，家里寄来吃的和一张没催分数的便条。", ["寄回一张近照", {"classBond": 1, "mood": 4}], ["把便条夹在课本里", {"stress": -4}], "people"]],
	["basketballPick", ["basketballRematch", "他们约你再打一场", "🏀", "一起打过的球友还记得你的传球。这回有人提议换个位置试试。", ["上场带新人", {"classBond": 2, "stamina": -3}], ["在场边替他们加油", {"mood": 6}], "people"]],
]


# ============ V10.2 R1：家庭/社会物品获得链 ============
## 本世已获得的家庭物品（去重、一世一次）；state.familyItems 局内字段
func grant_family_item(state: Dictionary, id: String, events) -> bool:
	if not FAMILY_ITEMS.has(id):
		return false
	if not (state.get("familyItems") is Array):
		state.familyItems = []
	if state.familyItems.has(id):
		return false
	state.familyItems.append(id)
	if id == "house" and not state.get("houseOwned"):
		state.houseOwned = true
	if events is Array:
		events.append({"type": "familyItem", "id": id})
	state.roundNotes.append({"type": "event", "text": "%s 获得家庭物品「%s」：%s" % [str(FAMILY_ITEMS[id].icon), str(FAMILY_ITEMS[id].name), str(FAMILY_ITEMS[id].desc)], "tone": "item"})
	return true


func fam_course_weight(state: Dictionary, cid) -> float:
	var fam = state.get("familyItems") if state.get("familyItems") is Array else []
	var w := 1.0
	if fam.has("tutor") and cid == "math":
		w *= 1.15
	if fam.has("cram") and (cid == "chinese" or cid == "english"):
		w *= 1.15
	return w


# ============ JS 语义工具 ============
## v || fallback（0/null/""/false 视为假值）
static func _or(v, fallback):
	return v if (v != null and v) else fallback


static func _or0(v) -> float:
	return _or(v, 0.0)


static func _num(v) -> float:
	return 0.0 if v == null else float(v)


## Math.round(x)（JS：x+0.5 取整，与四舍五入在 .5 处一致）
static func js_round(x: float) -> float:
	return floor(x + 0.5)


func r1(v) -> float:
	return js_round(float(v) * 10.0) / 10.0


func r2(v) -> float:
	return js_round(float(v) * 100.0) / 100.0


static func shuffle(arr: Array, rng: Callable) -> Array:
	var i := arr.size() - 1
	while i > 0:
		var j := int(floor(rng.call() * float(i + 1)))
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t
		i -= 1
	return arr


func pick_one(arr: Array, rng: Callable):
	if arr.is_empty():
		return null
	return arr[int(floor(rng.call() * float(arr.size())))]


## 稳定排序：rank 降序（JS Array.sort 稳定语义，插排实现）
static func stable_sort_rank_desc(arr: Array) -> Array:
	var out := arr.duplicate()
	for i in range(1, out.size()):
		var j := i
		while j > 0 and float(out[j - 1]["rank"]) < float(out[j]["rank"]):
			var t = out[j - 1]
			out[j - 1] = out[j]
			out[j] = t
			j -= 1
	return out


## 稳定排序：rank 升序
static func stable_sort_rank_asc(arr: Array) -> Array:
	var out := arr.duplicate()
	for i in range(1, out.size()):
		var j := i
		while j > 0 and float(out[j - 1]["rank"]) > float(out[j]["rank"]):
			var t = out[j - 1]
			out[j - 1] = out[j]
			out[j] = t
			j -= 1
	return out


func level_of_exp(exp) -> int:
	var e := _num(exp)
	var idx := 0
	for i in range(LEVEL_EXP.size()):
		if e >= float(LEVEL_EXP[i]):
			idx = i
	return idx


func get_knowledge(state: Dictionary) -> Array:
	var out: Array = []
	for s in SUBJECT_IDS:
		var exp: float = r1(state.exp.get(s))
		var idx := level_of_exp(exp)
		var cur := float(LEVEL_EXP[idx])
		var next_e: Variant = float(LEVEL_EXP[idx + 1]) if idx < LEVEL_EXP.size() - 1 else null
		var progress := 1.0
		if next_e != null:
			progress = clamp(float(exp - cur) / float(next_e - cur), 0.0, 1.0)
		out.append({
			"subject": s, "exp": exp, "idx": idx, "key": LEVELS[idx].key, "coeff": float(LEVELS[idx].coeff), "tier": float(LEVELS[idx].tier),
			"nextExp": next_e, "curExp": cur, "progress": progress,
		})
	return out


func get_methods(state: Dictionary) -> Dictionary: # JS Map → {id: lv}
	var out := {}
	for m in state.get("methods", []):
		out[m.id] = _or(m.get("lv"), 1)
	return out


func method_lv(state: Dictionary, id: String) -> float:
	for m in state.get("methods", []):
		if m.id == id:
			return _or(m.get("lv"), 1.0)
	return 0.0


## B37/V12：METHOD_EFFECT 查表（显式 5 值 vals[Lv1..Lv5]；Lv1-3 与 V11 逐位冻结）
func method_effect_val(id: String, key: String, lv: float) -> float:
	var tab: Dictionary = METHOD_EFFECT.get(id, {})
	var vals: Array = tab.get(key, [])
	if vals.is_empty():
		return 0.0
	return float(vals[clampi(int(lv) - 1, 0, vals.size() - 1)])


## B37/V12：9 科差异矩阵（A4 全表；1.0=标准）
func method_subj_mult(id: String, course: String) -> float:
	var row: Dictionary = METHOD_SUBJECT_MULT.get(id, {})
	return float(row.get(course, 1.0))


## B37/V12 H4：三态生效档——佩戴 1.0 / 备用（已解锁未佩戴）METHOD_BENCH_RATE / 未拥有 0
func method_rate_of(state: Dictionary, id: String) -> float:
	if v2_method_equipped(state, id):
		return 1.0
	for m in state.get("methods", []):
		if m.id == id:
			return METHOD_BENCH_RATE
	return 0.0


func method_power(state: Dictionary) -> float:
	for p in get_personalities(state):
		if p.id == "talent":
			return 1.10
	return 1.0


func get_personalities(state: Dictionary) -> Array:
	var hs: Array = state.get("hobbies", [])
	var out: Array = []
	for p in PERSONALITIES:
		if hs.has(p.combo[0]) and hs.has(p.combo[1]):
			out.append(p)
	return out


func method_up_need(lv: float) -> float:
	return lv + 1.0


## B37 H2/H3：三能力档位（<20→0；20-44→1；45-69→2；≥70→3）
func ability_tier(v: float) -> int:
	var th: Array = ABILITY_TIERS.thresholds
	if v >= float(th[2]):
		return 3
	if v >= float(th[1]):
		return 2
	if v >= float(th[0]):
		return 1
	return 0


## B37 H2/H3：佩戴格数公式（纯函数）——tierSum=tier(thinking)+tier(memory)+tier(learning)
## equipSlots = clamp(3 + floor(tierSum/2), 3, 6)；(0,0,0)→3；(3,2,2)→6；(3,0,0)→4（E15）
func derived_equip_slots(abilities: Dictionary) -> float:
	var tsum := ability_tier(_num(abilities.get("thinking"))) + ability_tier(_num(abilities.get("memory"))) + ability_tier(_num(abilities.get("learning")))
	return float(clampi(int(METHOD_SLOTS_CFG.start) + int(tsum / 2.0), int(METHOD_SLOTS_CFG.start), int(METHOD_SLOTS_CFG.cap)))

# ============ 学段 / 课表 ============
func stage_of(state: Dictionary) -> Dictionary:
	return STAGE_CONFIG.get(state.stageId, STAGE_CONFIG[STAGE_ORDER[0]])


func unit_of(state: Dictionary) -> Dictionary:
	return stage_of(state).units[int(_or0(state.get("unitIndex")))]


## 选科后课表：三门各加 scheduleTrackEach（键顺序：原课表 + 新增）；V12：unit 级 schedule 覆盖优先（高三下 S12 纯冲刺课表）
func schedule_of(state: Dictionary) -> Dictionary:
	var stg := stage_of(state)
	var unit: Dictionary = unit_of(state)
	var sch: Dictionary = (unit.get("schedule") if unit.get("schedule") is Dictionary else stg.schedule).duplicate()
	if stg.get("scheduleTrackEach") and state.get("track") is Array:
		for sid in state.track.slice(0, 3):
			sch[sid] = _or0(sch.get(sid)) + float(stg.scheduleTrackEach)
	return sch


# ============ V12 日循环：时间地基（一转=一天；学期=30 天；天/周两级） ============
## unit 天数：daily unit=weeks×weekDays（初中 6×5=30 / 高中 5×6=30）；exam unit（Boss）=weeks=6 天
func _unit_days(unit: Dictionary, stage_id: String = "") -> float:
	if str(unit.get("kind")) == "exam":
		return _or(unit.get("weeks"), 6.0)
	return _or(unit.get("weeks"), 6.0) * week_days_of_stage(stage_id)


## 学段天/周定数（junior 5 / senior 6；高中含周日喘息日）
func week_days_of_stage(stage_id: String) -> float:
	return float(WEEK_DAYS_BY_STAGE.senior) if str(stage_id).begins_with("senior") else float(WEEK_DAYS_BY_STAGE.junior)


## 本周上课天数：学段定数+sick 周事件 dayDelta-1+sars 停课周=2 天（D8 断言锚）
func week_days_of(state: Dictionary) -> float:
	var wd := week_days_of_stage(str(state.stageId))
	var ev: Dictionary = state.weekEvent if state.weekEvent is Dictionary else {}
	wd += _or0(ev.get("dayDelta"))
	if _or0(state.get("sarsWeeks")) > 0.0:
		wd = minf(wd, 2.0) # 非典停课：本周只上 2 天（其余在家自习，产出 ×0.8 由 sars_mult 管）
	return max(1.0, wd)


## 本 unit 已过天数（exam unit=round 即天；daily unit=(round-1)×weekDays+dayIndex）
func era_unit_day_of(state: Dictionary) -> float:
	var unit: Dictionary = unit_of(state)
	if str(unit.get("kind")) == "exam":
		return _or0(state.get("round"))
	var wd := week_days_of(state)
	return (_or0(state.get("round")) - 1.0) * wd + _or0(state.get("dayIndex"))


## 天结摊派系数=(1/weekDays)×WEEK_SCALE≈0.38（§15.10.1 守恒：初中≈0.0758/高中≈0.0631）
func daily_share_of(state: Dictionary) -> float:
	return (1.0 / week_days_of(state)) * WEEK_SCALE


## 学期日历：天类型（§15.8.2 学年日历=学期日历；确定性查表零 rng）
##   junior 30 天=[teach×24|月考①(W3 周五)|复习×3|期末×2]；senior 30 天=[上课21|喘息5(每周第6天)|月考①(W3 周五)|复习①|期末×2]
##   分班考=高一 S7 第 1 周第 1 天（考试日，非 Boss）
func day_kind_of(state: Dictionary) -> String:
	var unit: Dictionary = unit_of(state)
	if str(unit.get("kind")) == "exam":
		return "exam"
	var junior := not str(state.stageId).begins_with("senior")
	var w := int(_or0(state.get("round")))
	var d := int(_or0(state.get("dayIndex")))
	if not junior:
		if str(state.stageId) == "senior_y1" and w == 1 and d == 1:
			return "placement" # 分班考：高一第 1 学期第 1 天（占上课 1 天，总量 21 不破）
		if d >= int(week_days_of(state)):
			if w == 5 and (d == 4 or d == 5):
				return "final" # 期末考试日（W5 周四五；第 6 天仍喘息）
			return "rest" # 周日喘息日（高中专属，每周第 6 天）
		if w == 3 and d == 5:
			return "monthly" # 月考：第 3 周周五（1 天制）
		if w == 5 and d == 3:
			return "review" # 期末前复习日（W5 周三）
		return "teach"
	# 初中
	if w == 3 and d == 5:
		return "monthly"
	if w == 6:
		return "review" if d <= 3 else "final" # W6：复习 3 天+期末考试日 2 天
	return "teach"


## 当天在本学期的期末考试日序号（1=语数英日/2=综合日）——W 内 final 天计数
func _final_day_no_now(state: Dictionary) -> int:
	var d := int(_or0(state.get("dayIndex")))
	return 1 if d <= 4 else 2 # W6(junior)/W5(senior)：D4=期末①，D5=期末②


## 期末考试日考题科目（day1 语数英/day2 综合：初中物化、高中物化+选科第 1 门）
func final_day_subjects(state: Dictionary, day_no: int) -> Array:
	if day_no == 1:
		return ["chinese", "math", "english"]
	var subs: Array = ["physics", "chemistry"]
	if str(state.stageId).begins_with("senior"):
		var trk: Array = state.get("track") if state.get("track") is Array else []
		for s in trk.slice(0, 3):
			if not subs.has(s):
				subs.append(s)
	return subs


## 考试计分科目：gaokao = 语数英 + 选科 3；只考本学段课表开过的科目
func exam_subjects_of(state: Dictionary, unit: Dictionary) -> Array:
	var subs: Array
	if str(unit.get("subjects")) == "gaokao":
		subs = ["chinese", "math", "english"]
		var trk: Array = state.get("track") if state.get("track") is Array else []
		for s in trk.slice(0, 3):
			subs.append(s)
	else:
		subs = unit.get("subjects") if unit.get("subjects") is Array else ["chinese", "math", "english"] # V12 B21：数组同陷阱修复
	var sch := schedule_of(state)
	var learned: Array = []
	for s in subs:
		if sch.get(s):
			learned.append(s)
	return learned if not learned.is_empty() else subs.slice(0, 3)


func next_stage_id(stageId: String):
	var i := STAGE_ORDER.find(stageId)
	return STAGE_ORDER[i + 1] if i >= 0 and i < STAGE_ORDER.size() - 1 else null


func school_feature(state: Dictionary) -> Dictionary:
	var id: String = str(state.get("schoolId")) if state.get("schoolId") != null else ""
	return {
		"courseBonus": 1.0 if id == "s_zhongdian" else 0.0,
		"weightMod": (
			{"chinese": 1.3, "english": 1.3} if id == "s_wenke"
			else ({"math": 1.3, "physics": 1.3} if id == "s_lique" else null)
		),
	}


# ============ 棋盘几何（V14 v2：zone 分区已废，见 make_board / v2_* 辅助） ============
## V14 v2 构图：5×5 全随机盘面——废三区（中央课节/四角方法槽/外圈习惯区）。
## 25 格统一 {kind: course|play|behavior|question|empty, bclass: gen|long|rand|null}；
## 方法/习惯出盘（盘外驱动：权重/事件/全局修正，见 v2_method_mod / habit track-by-id）。
func make_board(_methods) -> Array:
	var board: Array = []
	for i in range(25):
		var r := i / 5
		var c := i % 5
		board.append({
			"idx": i, "r": r, "c": c,
			"kind": "empty", "bclass": null,
			"content": null, "behavior": null, "method": null,
			"replacedBy": null,
		})
	return board


# ============ V14 v2 盘外驱动（方法/习惯/物品出盘后的全局修正） ============
## 佩戴中的方法（id 命中 equippedMethods 即全局生效——原四角槽邻接判定废除）
func v2_method_equipped(state: Dictionary, id: String) -> bool:
	var eq: Array = state.get("equippedMethods") if state.get("equippedMethods") is Array else []
	for m in eq:
		if (str(m) if m is String else str(m.get("id"))) == id:
			return true
	return false

## 方法 → 行为类别生成权重修正（spec「+刷新加成」；引擎内映射表，data 文件不动保 T1 字节同源）
const V2_METHOD_SPAWN := {
	"cuotiben": {"gen": 0.15},
	"mindmap": {"long": 0.15},
	"pomodoro": {"gen": 0.10},
	"cornell": {"long": 0.10},
	"feynman": {"gen": 0.10},
	"polya": {"gen": 0.10},
	"xueba": {"gen": 0.15},
}

## 背包装备 → 行为类别生成权重修正（spec「+行为概率」；书房套装=长期、健身角=随机、活页夹=一般）
const V2_ITEM_SPAWN := {
	"bookset": {"long": 0.30},
	"gym": {"play": 0.30},
	"printer": {"gen": 0.25},
	"labkit": {"gen": 0.15},
	"artset": {"play": 0.15},
}

## 三类行为格生成权重（spec 基准 gen 1.0 / long 0.7 / play 0.65 + 盘外驱动；习惯/负面微调）
func v2_spawn_weights(state: Dictionary) -> Dictionary:
	var w := {"gen": 1.0, "long": 0.7, "play": 0.65}
	var eq: Array = state.get("equippedMethods") if state.get("equippedMethods") is Array else []
	for m in eq:
		var mid := str(m) if m is String else str(m.get("id"))
		for k in V2_METHOD_SPAWN.get(mid, {}).keys():
			w[k] = float(w[k]) + float(V2_METHOD_SPAWN[mid][k])
	for p in (state.get("bag", {}).get("placed", []) if state.get("bag", {}) is Dictionary else []):
		for k in V2_ITEM_SPAWN.get(str(p.get("id")), {}).keys():
			w[k] = float(w[k]) + float(V2_ITEM_SPAWN[str(p.get("id"))][k])
	# 习惯盘外驱动：已点亮习惯 +gen；负面固化 +play（更多玩耍/负向机会）
	var habits: Array = state.get("habits") if state.get("habits") is Array else []
	w.gen += 0.08 * float(habits.size()) # B27 平衡批：习惯盘外驱动 0.05→0.08（试玩 P2-13：0.05 单盘不可感知）
	var negs: Array = state.get("negativeHabits") if state.get("negativeHabits") is Array else []
	w.play += 0.05 * float(negs.size())
	return w

## 加权抽行为格类别（rng 注入保确定性）
func v2_pick_behavior_class(state: Dictionary, rng: Callable) -> String:
	var w := v2_spawn_weights(state)
	var total := 0.0
	for k in w.keys():
		total += float(w[k])
	var r := float(rng.call()) * total
	var acc := 0.0
	for k in ["gen", "long", "play"]:
		acc += float(w[k])
		if r <= acc:
			return k
	return "gen"


## V14 v2：全盘「有行为」的格 idx（替代旧 HABIT_IDX 外圈遍历；考试局 empty 格落牌后同样命中）
func v2_behavior_cells(state: Dictionary) -> Array:
	var out: Array = []
	for i in range(25):
		if state.board[i].get("behavior") != null:
			out.append(i)
	return out


## V14 v2：全盘课节格 idx（替代旧 CENTER_IDX 课节遍历；考试局仍用 CENTER_IDX 落题）
func v2_course_cells(state: Dictionary) -> Array:
	var out: Array = []
	for i in range(25):
		if str(state.board[i].get("kind")) == "course":
			out.append(i)
	return out


## V14 v2：可落行为的空格（behavior 预留格 / 考试局 empty 格，且 behavior 为空）
func v2_empty_behavior_slots(state: Dictionary) -> Array:
	var out: Array = []
	for i in range(25):
		var c: Dictionary = state.board[i]
		var k := str(c.get("kind"))
		if (k == "behavior" or k == "empty") and not (c.get("behavior") != null):
			out.append(i)
	return out


## V14 v2：gen/long 格内联系统行为抽取——gen 用 BEHAVIOR_OFFER_W 全表（含负向），long 用习惯源行为
func v2_pick_behavior_id(state: Dictionary, bclass: String, rng: Callable) -> String:
	var weights: Dictionary = {}
	if bclass == "long":
		for id in HABIT_SOURCE_ORDER:
			weights[id] = float(_or(BEHAVIOR_OFFER_W.get(id), 10.0))
	else:
		weights = BEHAVIOR_OFFER_W.duplicate()
		# gen 格：正/负都出（负面权重随负面习惯微调，与 draw_behavior_pick 同源思路）
		var neg_mod := 1.15 if state.get("negativeHabits", []).size() > 0 else 1.0
		var tidy_mod: float = 1.0 - minf(_or0(bag_effects(state).tidy), 0.5) # B37：书立与文件盒——桌面整洁降低无关线索（daydream 抽取率 -10%）
		for id in weights.keys():
			if not BEHAVIORS[id].positive:
				weights[id] = float(weights[id]) * neg_mod * (tidy_mod if id == "daydream" else 1.0)
	var total := 0.0
	for k in weights.keys():
		total += float(weights[k])
	var x := float(rng.call()) * total
	var pick: String = weights.keys()[0]
	for k in weights.keys():
		x -= float(weights[k])
		if x <= 0.0:
			pick = k
			break
	return pick


## 系统副本判定（uid "s" 前缀——周生成内联行为；结算消耗后即弃，不回池）
func v2_is_system_copy(b) -> bool:
	if b == null or not (b is Dictionary):
		return false
	return str(b.get("uid", "")).begins_with("s")


# ============ meta / state 桥 ============
func default_meta() -> Dictionary:
	var exp := {}
	for s in SUBJECT_IDS:
		exp[s] = 0.0
	var starters: Array = []
	for id in STARTER_METHODS:
		starters.append({"id": id, "lv": 1.0, "progress": 0.0})
	return {
		"version": VERSION,
		"stageId": STAGE_ORDER[0],
		"life": 1.0, "runs": 0.0,
		"track": null,
		"hobbies": [], "personalities": [],
		"habits": [], "habitTrack": {}, "genericTrack": {},
		"negativeHabits": [], "negativeTrack": {},
		"methods": starters,
		"equippedMethods": STARTER_METHODS.duplicate(),
		"equipSlots": 2.0,
		"bag": {"level": 0.0, "placed": []},
		"prep": 0.0,
		"statsCarry": {"stamina": 0.0, "brain": 0.0, "mood": 0.0, "stress": 0.0, "efficiency": 0.0},
		"thinking": 0.0, "logic": 0.0, "logics": [],
		"exp": exp,
		"counters": {"clears": 0.0, "readingHits": 0.0, "mathThink": 0.0, "calmStreak": 0.0, "contestEvents": 0.0, "morningPlaced": 0.0, "playHeavyStreak": 0.0, "weekClears": 0.0, "genericTimemanage": 0.0, "genericReview": 0.0, "genericExercise": 0.0, "listenHomework": 0.0, "handupPlaced": 0.0, "notesPlaced": 0.0},
		"eraFlags": [], "sarsWeeks": 0.0, "weekEventUp": false, "lastTierRank": null, "burnout": 0.0,
		"familyItems": [], "houseOwned": false,
		"schoolHistory": [], "currentSchool": null,
		"bestTierRank": 0.0, "bestTierName": "", "endings": [],
		"pastLife": {"grade": "D-", "examGrade": "D", "habits": 0.0, "mindset": "心态崩了", "ending": "加班猝死"},
		"review": 0.0, # B36/V11：日常评价分（M3；跨学段保留，new_life_reset 清零）
		"knowledgeNorm": false, "knowledgeKeep": null, "expPending": false, "cineFast": false, "uiPro": false,
		"storySeen": false,
	}


func apply_meta_to_state(state: Dictionary, meta) -> void:
	var m: Dictionary = meta if meta is Dictionary else {}
	var habits_in: Array = m.get("habits", [])
	var h_out: Array = []
	for h in habits_in:
		if HABITS.has(h):
			h_out.append(h)
	state.habits = h_out
	state.habitTrack = (m.get("habitTrack") if m.get("habitTrack") is Dictionary else {}).duplicate()
	state.genericTrack = (m.get("genericTrack") if m.get("genericTrack") is Dictionary else {}).duplicate()
	var neg_in: Array = m.get("negativeHabits", [])
	var n_out: Array = []
	for h in neg_in:
		if NEG_HABITS.has(h):
			n_out.append(h)
	state.negativeHabits = n_out
	state.negativeTrack = (m.get("negativeTrack") if m.get("negativeTrack") is Dictionary else {}).duplicate()
	var m_in: Array = m.get("methods", [])
	var owned: Array = []
	if m_in is Array and not m_in.is_empty():
		for x in m_in:
			if METHODS.has(x.id):
				owned.append({"id": x.id, "lv": clamp((1.0 if x.get("lv") == null else _num(x.get("lv"))), 1.0, float(METHODS[x.id].maxLv)), "progress": _or0(x.get("progress"))})
	else:
		for id in STARTER_METHODS:
			owned.append({"id": id, "lv": 1.0, "progress": 0.0})
	state.methods = owned
	var eq_in: Array = m.get("equippedMethods") if m.get("equippedMethods") is Array else STARTER_METHODS.duplicate()
	var eq_out: Array = []
	for id in eq_in:
		var has := false
		for x in owned:
			if x.id == id:
				has = true
				break
		if has and eq_out.size() < 4:
			eq_out.append(id)
	state.equippedMethods = eq_out
	# B37 H2：三能力（meta 跨世继承；缺省 20——档位表 20/45/70 的起步档）
	state.memory = clamp(r1(_num(m.get("memory")) if m.get("memory") != null else 20.0), 0.0, 100.0)
	state.learning = clamp(r1(_num(m.get("learning")) if m.get("learning") != null else 20.0), 0.0, 100.0)
	# B37 B0：习惯档位（meta.habitLv 新键；缺省 1）
	state.habitLv = (m.get("habitLv") if m.get("habitLv") is Dictionary else {}).duplicate()
	state.counters = {
		"clears": 0.0, "readingHits": 0.0, "mathThink": 0.0, "calmStreak": 0.0, "contestEvents": 0.0, "morningPlaced": 0.0, "playHeavyStreak": 0.0, "weekClears": 0.0, "genericTimemanage": 0.0, "genericReview": 0.0, "genericExercise": 0.0, "listenHomework": 0.0, "handupPlaced": 0.0, "notesPlaced": 0.0, "spinCount": 0.0,
	}
	var mc: Dictionary = m.get("counters") if m.get("counters") is Dictionary else {}
	for k in mc:
		state.counters[k] = mc[k]
	# V10.2 局内字段（跨学段延续：eraFlags 一次性事件标记 / 停课余周 / 排名波动方向 / 成绩单签字依据）
	state.eraFlags = (m.get("eraFlags") if m.get("eraFlags") is Array else []).duplicate()
	state.burnout = _num(m.get("burnout")) # V12 R12-1 透支值
	# V12 R12-5：跨世遗产消费（一次性；bond→羁绊+2 / era→开局积分+30）
	if m.get("legacyBond") == true:
		state.counters.classBond = float(_or0(state.counters.get("classBond"))) + 2.0
		m.legacyBond = false
	if m.get("legacySp") == true:
		state.sp = r1(float(_or0(state.get("sp"))) + 30.0)
		state.roundNotes.append({"type": "event", "text": "🎁 遗产「年代线索」：开局积分 +30", "tone": "item"})
		m.legacySp = false
	# V12 R12-3 同学关系线：每世从 8 人名池确定性轮转选 3（零 rng：按世号偏移）
	var nm_shift: int = int(float(_num(m.get("life"))) * 3.0) % CLASSMATE_NAMES.size()
	var nm_out: Array = []
	for k in range(3):
		nm_out.append(str(CLASSMATE_NAMES[(nm_shift + k) % CLASSMATE_NAMES.size()]))
	state.mateNames = nm_out
	if _or0(state.counters.get("classBond")) == 0.0 and not state.counters.has("classBond"):
		state.counters.classBond = 0.0
	state.sarsWeeks = max(0.0, _num(m.get("sarsWeeks")))
	state.weekEventUp = true if m.get("weekEventUp") else false
	if m.get("lastTierRank") != null:
		state.lastTierRank = _num(m.get("lastTierRank"))
	else:
		state.lastTierRank = null
	var fam_in: Array = m.get("familyItems") if m.get("familyItems") is Array else []
	var fam_out: Array = []
	for fid in fam_in:
		if FAMILY_ITEMS.has(fid):
			fam_out.append(fid)
	state.familyItems = fam_out
	state.houseOwned = true if m.get("houseOwned") else false
	state.review = _num(m.get("review")) # B36/V11：评价分跨学段带入
	state.grantStage = null # B36/V11：学期保底发放标记（每学段首周 setup 注入）
	state.paidSpinsThisWeek = 0.0 # B36/V11：本周付费加转计数
	state.prep = clamp(_num(m.get("prep")), 0.0, PREP_MAX)
	var bag: Dictionary = m.get("bag") if m.get("bag") is Dictionary else {}
	var placed_in: Array = bag.get("placed") if bag.get("placed") is Array else []
	var placed: Array = []
	for p in placed_in:
		if p is Dictionary and BAG_EQUIPS.has(p.get("id")):
			placed.append({"id": p.id, "x": _num(p.get("x")), "y": _num(p.get("y")), "rot": 1 if p.get("rot") else 0, "prof": _num(p.get("prof"))})
	state.bag = {"level": clamp(_num(bag.get("level")), 0.0, 4.0), "placed": placed}
	# V15 D3-A：扩容遗产开局消费（一次性；旧档缺字段 get 默认跳过=存档兼容；review 在上 1428 行已终值故置于此）
	if m.get("legacyReview") == true:
		state.review = r1(float(_num(state.get("review"))) + 15.0)
		state.roundNotes.append({"type": "event", "text": "🎁 遗产「学霸笔记残页」：开局评价分 +15", "tone": "item"})
		m.legacyReview = false
	if m.get("legacyKit") == true:
		state.consumables.sticker = _or0(state.consumables.get("sticker")) + 1.0
		state.consumables.sprint = _or0(state.consumables.get("sprint")) + 1.0
		state.roundNotes.append({"type": "event", "text": "🎁 遗产「抽屉补给包」：订正贴×1、冲刺卡×1", "tone": "item"})
		m.legacyKit = false
	if m.get("legacyDraw") == true:
		state.drawTicketPending = true # setup_week 首周消费：weeklyDraws +1（旗子走 state，周设置无 meta 入参）
		m.legacyDraw = false
	if m.get("legacyTrain") == true:
		for mm in state.methods:
			mm.progress = _or0(mm.get("progress")) + 3.0
		state.roundNotes.append({"type": "event", "text": "🎁 遗产「修炼残卷」：全部已解锁方法进度 +3", "tone": "item"})
		m.legacyTrain = false
	if m.get("legacySp2") == true:
		state.sp = r1(float(_or0(state.get("sp"))) + 60.0)
		state.roundNotes.append({"type": "event", "text": "🎁 遗产「压岁钱信封」：开局积分 +60", "tone": "item"})
		m.legacySp2 = false
	if m.get("legacyClub") == true:
		if not state.hobbies.has("hobby"):
			state.hobbies.append("hobby") # 兴趣类凭证（钢琴/绘画/编程/写作班同款 id；intl 爱好凭证同源判定）
		state.roundNotes.append({"type": "event", "text": "🎁 遗产「旧社团证」：开局自带 1 个爱好凭证", "tone": "item"})
		m.legacyClub = false
	if m.get("legacyBond2") == true:
		state.counters.classBond = float(_or0(state.counters.get("classBond"))) + 3.0
		state.roundNotes.append({"type": "event", "text": "🎁 遗产「老朋友的信」：开局羁绊 +3", "tone": "item"})
		m.legacyBond2 = false
	if m.get("legacyStamina") == true:
		state.stats.stamina = clamp(r1(float(state.stats.stamina) + 10.0), 0.0, 100.0)
		state.roundNotes.append({"type": "event", "text": "🎁 遗产「体力银行」：开局体力 +10", "tone": "item"})
		m.legacyStamina = false
	normalize_bag(state.bag)


func normalize_bag(bag) -> void:
	if bag == null:
		return
	for p in bag.get("placed", []):
		p.x = clamp(float(int(p.x)), 0.0, 5.0)
		p.y = clamp(float(int(p.y)), 0.0, 3.0)
		p.rot = 1 if p.get("rot") else 0
		p.prof = _num(p.get("prof"))


## 学段结束：自然恢复 + 继承（app 层写回 meta）
func end_stage(state: Dictionary) -> Dictionary:
	# B36/V11 M2：单科积累超 S 线(730)溢出 → 评价分转化（纯算不改 state；调用方写 meta.review）
	var review_gain := subject_overflow_review(state)
	var st: Dictionary = state.stats
	# V10.2：成绩单签字依据（reportGood/reportBad 门）——tier rank 回写
	var res: Dictionary = state.get("result") if state.get("result") is Dictionary else {}
	if not res.is_empty() and res.get("tier") is Dictionary:
		state.lastTierRank = _or(res.tier.get("rank"), 0.0)
	else:
		state.lastTierRank = null
	var sbon: Dictionary = state.get("schoolBonus") if state.get("schoolBonus") is Dictionary else {}
	var recover: float = _or(sbon.get("moodRecover"), 1.0)
	st.stamina = clamp(r1(st.stamina + 10.0), 0.0, 100.0)
	st.stress = clamp(r1(st.stress - 8.0), 0.0, 100.0)
	st.mood = clamp(r1(st.mood + 8.0 * recover), 0.0, 100.0)
	var b: Dictionary = sbon
	if b.get("stress"):
		st.stress = clamp(r1(st.stress + float(b.stress)), 0.0, 100.0)
	if b.get("brain"):
		st.brain = clamp(r1(st.brain + float(b.brain)), 0.0, 100.0)
	if b.get("mood"):
		st.mood = clamp(r1(st.mood + float(b.mood)), 0.0, 100.0)
	var exp := {}
	for s in SUBJECT_IDS:
		exp[s] = r1(max(0.0, _num(state.exp.get(s))))
	# B37 H2：三能力学段收尾——学段保底 +5/能力（防死锁）+行为粒度累计
	var mem_gain := float(ABILITY_TIERS.stageFloorGain)
	var lrn_gain := float(ABILITY_TIERS.stageFloorGain)
	return {
		"statsCarry": {
			"stamina": r1((st.stamina - 50.0) * 0.5),
			"brain": r1((st.brain - 50.0) * 0.7),
			"mood": r1((st.mood - 60.0) * 0.5),
			"stress": r1((st.stress - 40.0) * 0.5),
			"efficiency": r1((st.efficiency - 50.0) * 0.7),
		},
		"thinking": r1(state.thinking),
		"logic": r1(_or0(state.get("logic"))),
		"logics": (state.get("logics") if state.get("logics") is Array else []).duplicate(),
		"prep": clamp(_or0(state.get("prep")), 0.0, PREP_MAX),
		"exp": exp,
		"reviewGain": r1(review_gain), # B36/V11 M2：溢出转化额（调用方累加进 meta.review）
		"memory": clamp(r1(_num(state.get("memory")) + mem_gain), 0.0, 100.0), # B37 H2/H3：学段保底成长
		"learning": clamp(r1(_num(state.get("learning")) + lrn_gain), 0.0, 100.0),
		"methodUpsTotal": _num(state.get("methodUpsTotal")), # B37 H2：学习能力供给（方法升级总次数）
	}


# ============ B36/V11 M2：分科积累溢出 ============
## 「积累可以超（180/150）」：单科经验超 S 级线(LEVEL_EXP 顶格 730)的部分按 OVERFLOW_REVIEW_RATE
## 转化为评价分（转化不扣经验——经验 100% 继承语义零改动，评价分是溢出的「利息」）。
## 考试单科封顶由 compute_exam_round 的 min(FULL_SCORE) 承担（既有语义，本批补断言）。
func subject_overflow_review(state: Dictionary) -> float:
	var top_exp: float = float(LEVEL_EXP[LEVEL_EXP.size() - 1]) if not LEVEL_EXP.is_empty() else 730.0
	var total := 0.0
	for sid in SUBJECT_IDS:
		total += max(0.0, float(state.exp.get(sid, 0.0)) - top_exp)
	return r1(total * OVERFLOW_REVIEW_RATE)


# ============ 背包工具 ============
func bag_size(state: Dictionary) -> Dictionary:
	var bag: Dictionary = state.get("bag") if state.get("bag") is Dictionary else {}
	var lvl: float = clamp(_or0(bag.get("level")), 0.0, 4.0)
	var bl: Dictionary = BAG_LEVELS[int(lvl)]
	var w := float(bl.w)
	var h := float(bl.h)
	var placed: Array = bag.get("placed") if bag.get("placed") is Array else []
	for p in placed:
		if p.id == "bagpack":
			w = min(6.0, w + 1.0)
	return {"w": w, "h": h}


func equip_cells(p: Dictionary) -> Dictionary:
	var d: Dictionary = BAG_EQUIPS[p.id]
	var w: float = float(d.h) if p.get("rot") else float(d.w)
	var h: float = float(d.w) if p.get("rot") else float(d.h)
	var cells: Array = []
	for dy in range(int(h)):
		for dx in range(int(w)):
			cells.append([p.x + float(dx), p.y + float(dy)])
	return {"w": w, "h": h, "cells": cells}


func can_place_bag(state: Dictionary, id, x: float, y: float, rot) -> bool:
	if not BAG_EQUIPS.has(id):
		return false
	var d: Dictionary = BAG_EQUIPS[id]
	var size := bag_size(state)
	var ew := float(d.h) if rot else float(d.w)
	var eh := float(d.w) if rot else float(d.h)
	if x < 0.0 or y < 0.0 or x + ew > size.w or y + eh > size.h:
		return false
	var occupied := {}
	for p in state.bag.placed:
		for cell in equip_cells(p).cells:
			occupied["%d,%d" % [cell[0], cell[1]]] = true
	for dy in range(int(eh)):
		for dx in range(int(ew)):
			if occupied.has("%d,%d" % [x + float(dx), y + float(dy)]):
				return false
	return true


func place_bag_item(state: Dictionary, id, x: float, y: float, rot) -> Dictionary:
	if not can_place_bag(state, id, x, y, rot):
		return {"ok": false, "error": "放不下（空间被占用或越界），试试旋转或换位置"}
	state.bag.placed.append({"id": id, "x": x, "y": y, "rot": 1 if rot else 0, "prof": 0.0})
	return {"ok": true}


func remove_bag_item(state: Dictionary, pid) -> Dictionary:
	var i := -1
	for j in range(state.bag.placed.size()):
		if state.bag.placed[j].id == pid:
			i = j
			break
	if i < 0:
		return {"ok": false, "error": "背包里没有这件装备"}
	return {"ok": true, "item": state.bag.placed.pop_at(i)}


## 背包效果汇总：V14 v2 装备常驻驱动——摆放即生效（原「触底边出口行」门槛废除；h 保留供装备校验）
func bag_effects(state: Dictionary) -> Dictionary:
	var out := {"replace": {}, "courseWeight": {}, "perWeek": {}, "lockCells": 0.0, "rerollBonus": 0.0, "cuoBonus": 0.0, "clearBonus": 0.0, "nightSelf": 0.0, "noiseShield": 0.0, "tidy": 0.0, "pomodoroAux": 0.0, "examChineseBonus": 0.0, "calcPenalty": 0.0, "kewaiRepeat": 0.0, "sleepBoost": 0.0}
	if state == null or not state.get("bag") is Dictionary:
		return out
	var h: float = bag_size(state).h
	for p in state.bag.placed:
		if not BAG_EQUIPS.has(p.id):
			continue
		var d: Dictionary = BAG_EQUIPS[p.id]
		# V14 v2：装备常驻驱动——摆放即生效（原「触底边出口行」门槛废除；h 保留供装备校验）
		var _unused_depth := h
		var fx: Dictionary = d.get("fx") if d.get("fx") is Dictionary else {}
		# B27 死链修复（seat 同类）：aiTablet 数据缺 replace fx → grind 玩耍格永不生成 → grind 爱好/夜枭链不可达。
		# 引擎侧补默认替换率（desc「每回合自动 1 格玩耍变刷题机」既有语义走通；data 字节门不动）
		if p.id == "aiTablet" and not (fx.get("replace") is Dictionary):
			fx = {"replace": {"grind": 0.35}}
		if fx.get("replace") is Dictionary:
			for k in fx.replace:
				out.replace[k] = r2(_or0(out.replace.get(k)) + float(fx.replace[k]))
		if fx.get("courseWeight") is Dictionary:
			for k in fx.courseWeight:
				out.courseWeight[k] = r2(_or(out.courseWeight.get(k), 1.0) * float(fx.courseWeight[k]))
		if fx.get("perWeek") is Dictionary:
			for k in fx.perWeek:
				out.perWeek[k] = r2(_or0(out.perWeek.get(k)) + float(fx.perWeek[k]))
		if fx.get("lockCells"):
			out.lockCells += float(fx.lockCells)
		if fx.get("rerollBonus"):
			out.rerollBonus += float(fx.rerollBonus)
		if fx.get("cuoBonus"):
			out.cuoBonus = r2(out.cuoBonus + float(fx.cuoBonus))
		if fx.get("clearBonus"):
			out.clearBonus += float(fx.clearBonus)
		# B37 §C 新 fx 键（真实机制注释物品）
		if fx.get("nightSelf"):
			out.nightSelf = _or0(out.nightSelf) + float(fx.nightSelf)          # lamp：邻接自习经验 +%
		if fx.get("noiseShield"):
			out.noiseShield = maxf(_or0(out.noiseShield), float(fx.noiseShield)) # whitemag：负面邻接惩罚减半
		if fx.get("tidy"):
			out.tidy = maxf(_or0(out.tidy), float(fx.tidy))                    # bookstand：daydream 抽取率 -%
		if fx.get("pomodoroAux"):
			out.pomodoroAux = _or0(out.pomodoroAux) + float(fx.pomodoroAux)    # timer：番茄钟邻接 mult +
		if fx.get("examChineseBonus"):
			out.examChineseBonus = _or0(out.examChineseBonus) + float(fx.examChineseBonus) # copybook：考试语文 +%
		if fx.get("calcPenalty"):
			out.calcPenalty = maxf(_or0(out.calcPenalty), float(fx.calcPenalty)) # calcu：考试 calc 题 -%（真实代价）
		if fx.get("kewaiRepeat"):
			out.kewaiRepeat = _or0(out.kewaiRepeat) + float(fx.kewaiRepeat)    # repeatmachine：kewai 佩戴英语课 +%
		if fx.get("sleepBoost"):
			out.sleepBoost = _or0(out.sleepBoost) + float(fx.sleepBoost)       # alarmclock：早睡落位产效 +
	return out

# ============ 习惯系统 ============
func get_active_habits(state: Dictionary) -> Array:
	var out: Array = []
	for id in state.get("habits", []):
		if HABITS.has(id):
			out.append(HABITS[id])
	return out


## 某个落位行为与「安排」（课时）的交互点数
func behavior_interactions(state: Dictionary, idx: int, bid: String) -> int:
	var def: Dictionary = BEHAVIORS.get(bid, {})
	if def.is_empty() or not def.positive:
		return 0
	var count_courses := func(fn: Callable) -> int:
		var n := 0
		for m in NEIGHBORS[idx]:
			var c: Dictionary = state.board[m]
			if c.kind == "course" and fn.call(c.content):
				n += 1
		return n
	if bid == "listen" or bid == "notes":
		return count_courses.call(func(c): return c == "chinese" or c == "math" or c == "english" or c == "self")
	if bid == "homework":
		return count_courses.call(func(c): return c == "chinese" or c == "math" or c == "english")
	if bid == "handup":
		return count_courses.call(func(c): return c == "math")
	if bid == "morning":
		return count_courses.call(func(c): return c == "chinese" or c == "english")
	if bid == "sleep":
		return 1
	return 0


func compute_habit_interactions(state: Dictionary) -> Dictionary:
	var out := {}
	for idx in v2_behavior_cells(state):
		var cell: Dictionary = state.board[idx]
		var b = cell.get("behavior")
		if b == null:
			continue
		# V14 v2：习惯出盘——习惯源行为落盘即 +1（原「外圈格邻接课时」触发废除）
		# B37 B0：已点亮族继续累计（升档消耗走 HABIT_LV_NEED），不再跳过
		var pts: int = 1 if behavior_interactions(state, idx, b.id) >= 0 and HABIT_SOURCE_ORDER.has(b.id) else 0
		if pts > 0:
			out[b.id] = _or0(out.get(b.id)) + pts
	for k in out:
		out[k] = min(float(HABIT_ROUND_CAP), out[k])
	return out


## B37 B0：习惯档位（1-3；state.habitLv / meta.habitLv 跨学段保留；缺省 1）
func habit_lv_of(state: Dictionary, bid: String) -> int:
	var lv: Dictionary = state.get("habitLv") if state.get("habitLv") is Dictionary else {}
	if lv.get(bid) == null:
		return 1
	return clampi(int(_or0(lv.get(bid))), 1, 3)


func set_habit_lv(state: Dictionary, bid: String, lv: int) -> void:
	if not state.get("habitLv") is Dictionary:
		state.habitLv = {}
	state.habitLv[bid] = float(lv)


func habit_track_of(state: Dictionary, bid: String) -> float:
	var t: Dictionary = state.get("habitTrack") if state.get("habitTrack") is Dictionary else {}
	return max(0.0, min(float(HABIT_NEED), _or0(t.get(bid))))


func ready_habit_behaviors(state: Dictionary) -> Array:
	var habits: Array = state.get("habits", [])
	var out: Array = []
	for bid in HABIT_SOURCE_ORDER:
		if not habits.has(bid) and habit_track_of(state, bid) >= HABIT_NEED:
			out.append(bid)
	return out


## 交互点满自动点亮（0.6 起无三选一），跨周跨学段累计
func accumulate_habits(state: Dictionary, events: Array) -> Array:
	if not state.get("habitTrack") is Dictionary:
		state.habitTrack = {}
	if not state.get("genericTrack") is Dictionary:
		state.genericTrack = {}
	var inc := compute_habit_interactions(state)
	for bid in inc:
		var before: float = _or0(state.habitTrack.get(bid))
		if state.habits.has(bid):
			# B37 B0：已点亮族继续累计升档（每再累计 HABIT_LV_NEED[lv] 点升 1 档，cap 3）
			var lv_now := habit_lv_of(state, bid)
			if lv_now >= HABIT_LV_NEED.size():
				continue
			var acc: float = before + inc[bid]
			if acc >= float(HABIT_LV_NEED[lv_now]):
				set_habit_lv(state, bid, lv_now + 1)
				state.habitTrack[bid] = r1(acc - float(HABIT_LV_NEED[lv_now]))
				var h2: Dictionary = HABITS[bid]
				var tdesc := str(_habit_tier_desc(h2, lv_now + 1))
				state.roundNotes.append({"type": "habit", "text": "⬆ 习惯升档：「%s」→ %s档——%s" % [str(h2.name), str(lv_now + 1), tdesc], "tone": "hobby"})
				events.append({"type": "habitUp", "id": bid, "lv": float(lv_now + 1)})
			else:
				state.habitTrack[bid] = acc
			continue
		var after: float = min(float(HABIT_NEED), before + inc[bid])
		state.habitTrack[bid] = after
		if after >= HABIT_NEED and before < HABIT_NEED and not state.habits.has(bid):
			state.habits.append(bid)
			state.habitTrack[bid] = 0.0
			var h: Dictionary = HABITS[bid]
			state.roundNotes.append({"type": "habit", "text": "💡 习惯点亮：「%s」——%s" % [h.name, h.desc], "tone": "hobby"})
			events.append({"type": "habitAwaken", "id": bid})
	# 通用习惯（时间管理/错题复盘/运动/午休/数字排毒）——累计在 applyDaily/操作处
	for gid in GENERIC_HABIT_ORDER:
		var track: float = _or0(state.genericTrack.get(gid))
		if state.habits.has(gid):
			# B37 B0：已点亮通用族升档（累计点即升档进度）
			var glv := habit_lv_of(state, gid)
			if glv >= HABIT_LV_NEED.size() or track < float(HABIT_LV_NEED[glv]):
				continue
			set_habit_lv(state, gid, glv + 1)
			state.genericTrack[gid] = r1(track - float(HABIT_LV_NEED[glv]))
			var g2: Dictionary = HABITS[gid]
			state.roundNotes.append({"type": "habit", "text": "⬆ 习惯升档：「%s」→ %s档——%s" % [str(g2.name), str(glv + 1), str(_habit_tier_desc(g2, glv + 1))], "tone": "hobby"})
			events.append({"type": "habitUp", "id": gid, "lv": float(glv + 1)})
			continue
		if track >= HABIT_NEED and not state.habits.has(gid):
			state.habits.append(gid)
			state.genericTrack[gid] = 0.0
			var h: Dictionary = HABITS[gid]
			state.roundNotes.append({"type": "habit", "text": "💡 习惯点亮：「%s」——%s" % [h.name, h.desc], "tone": "hobby"})
			events.append({"type": "habitAwaken", "id": gid})
	if state.get("usedLockOrReroll"):
		state.genericTrack.timemanage = _or0(state.genericTrack.get("timemanage")) + 1.0
		state.usedLockOrReroll = false
	return events


## B37 B0/B6：习惯档位文案（habits.json tierDescs[lv-1]；缺省 fx 描述）
func _habit_tier_desc(h: Dictionary, lv: int) -> String:
	var td = h.get("tierDescs")
	if td is Array and (td as Array).size() >= lv:
		return str(td[lv - 1])
	return str(h.get("desc", ""))


func draw_habit_offer(state: Dictionary, rng: Callable):
	var habits: Array = state.get("habits", [])
	var ready := ready_habit_behaviors(state)
	var cards: Array = []
	for bid in ready.slice(0, HABIT_MAX_OFFER):
		cards.append("h:" + bid)
	for gid in GENERIC_HABIT_ORDER:
		if cards.size() >= HABIT_MAX_OFFER:
			break
		if not habits.has(gid):
			cards.append("g:" + gid)
	if rng.is_valid() and cards.size() > 1:
		shuffle(cards, rng)
	return cards if not cards.is_empty() else null


## B37 B0：习惯档位 fx——fxTiers 显式三档（nap/digitalDetox 代价曲线）优先；否则按 HABIT_TIER_SCALE 放大
func habit_fx_at(state: Dictionary, h: Dictionary) -> Dictionary:
	var ft = h.get("fxTiers")
	if ft is Array and not (ft as Array).is_empty():
		var lv := habit_lv_of(state, str(h.get("id")))
		var pick: Dictionary = ft[minf(int(lv) - 1, (ft as Array).size() - 1)] if (ft as Array).size() > 0 else {}
		return pick if pick is Dictionary else {}
	var fx: Dictionary = h.get("fx") if h.get("fx") is Dictionary else {}
	var lv2 := habit_lv_of(state, str(h.get("id")))
	var scale: float = float(HABIT_TIER_SCALE[clampi(int(lv2) - 1, 0, HABIT_TIER_SCALE.size() - 1)])
	if scale == 1.0:
		return fx
	var out := {}
	for k in fx:
		var v: float = float(fx[k])
		if k in ["expAll", "expCore", "expMath", "expLang", "spMult", "selfMult"]:
			out[k] = 1.0 + (v - 1.0) * scale
		else:
			out[k] = v * scale
	return out


## 习惯效果汇总（含负面习惯 debuff）
## V12 批 2 §15.2.8：正习惯全局经验乘区退役迁入吸收（HABIT_ABSORB_GAIN）——expAll/expCore/expMath/expLang/spMult/selfMult
## 六键不再由点亮习惯提供（避免一条习惯两处给数值双重计算）；状态 flat（stamina/stress/mood/efficiency/brain/think）保留；
## 负面固化 fx（brainMult/posDrawMod/spMult）照用（负面不走吸收，§15.2.8 迁移表）。
func habit_fx_of(state: Dictionary) -> Dictionary:
	var out := {"expAll": 1.0, "expCore": 1.0, "expMath": 1.0, "expLang": 1.0, "think": 0.0, "stamina": 0.0, "stress": 0.0, "mood": 0.0, "efficiency": 0.0, "brain": 0.0, "spMult": 1.0, "selfMult": 1.0, "brainMult": 1.0, "posDrawMod": 1.0}
	for h in get_active_habits(state):
		var fx: Dictionary = habit_fx_at(state, h)
		# 批 2：expAll/expCore/expMath/expLang/spMult/selfMult 六键退役跳过（乘区迁 HABIT_ABSORB_GAIN 吸收产出）
		for k in ["think", "stamina", "stress", "mood", "efficiency", "brain"]:
			if fx.get(k):
				out[k] += float(fx[k])
	for nid in state.get("negativeHabits", []):
		var n: Dictionary = NEG_HABITS.get(nid, {})
		if n.is_empty() or not n.get("fx") is Dictionary:
			continue
		if n.fx.get("brainMult"):
			out.brainMult *= float(n.fx.brainMult)
		if n.fx.get("posDrawMod"):
			out.posDrawMod *= float(n.fx.posDrawMod)
		if n.fx.get("spMult"):
			out.spMult *= float(n.fx.spMult)
		for k in ["think", "stamina", "stress", "mood", "efficiency", "brain"]: # V12 B20：负向直压 fx（与 engine.js 同构）
			if n.fx.get(k):
				out[k] += float(n.fx[k])
	return out


## 习惯对某科考试题目的得分乘数
func exam_habit(state: Dictionary, subject: String) -> Dictionary:
	var mult := 1.0
	var notes: Array = []
	for h in get_active_habits(state):
		var ex: Dictionary = h.get("examFx") if h.get("examFx") is Dictionary else {}
		var ft = h.get("fxTiers") # B37 B0：档位化 examFx（fxTiers[lv-1].examFx 优先）
		if ft is Array and not (ft as Array).is_empty():
			var lvi := habit_lv_of(state, str(h.get("id")))
			var ti = ft[minf(int(lvi) - 1, (ft as Array).size() - 1)]
			if ti is Dictionary and ti.get("examFx") is Dictionary:
				ex = ti.examFx
		var m := 1.0
		if ex.get("all"):
			m *= float(ex.all)
		if ex.get("math") and subject == "math":
			m *= float(ex.math)
		if ex.get("lang") and (subject == "chinese" or subject == "english"):
			m *= float(ex.lang)
		if m != 1.0:
			mult *= m
			notes.append("%s%s×%s" % [str(h.icon), str(h.name), to_fixed(m, 3)])
	return {"mult": mult, "notes": notes}


# ============ 负面习惯 ============
func _neg_by_source(bid: String):
	for id in NEG_HABIT_ORDER:
		if NEG_HABITS[id].get("source") == bid:
			return NEG_HABITS[id]
	return null


func compute_negative_interactions(state: Dictionary) -> Dictionary:
	var out := {}
	for idx in v2_behavior_cells(state):
		var cell: Dictionary = state.board[idx]
		var b = cell.get("behavior")
		if b == null:
			continue
		var def: Dictionary = BEHAVIORS.get(b.id, {})
		if def.is_empty() or def.positive:
			continue
		# V14 v2：负面习惯出盘——负向行为落盘即累计（原「邻接课时」触发废除）
		if _neg_by_source(b.id) == null:
			continue
		out[b.id] = _or0(out.get(b.id)) + 1.0
	for k in out:
		out[k] = min(float(HABIT_ROUND_CAP), out[k])
	return out


func accumulate_negative_habits(state: Dictionary, events: Array) -> void:
	if not state.get("negativeTrack") is Dictionary:
		state.negativeTrack = {}
	var inc := compute_negative_interactions(state)
	for bid in inc:
		var src2 = _neg_by_source(bid)
		if src2 == null or state.negativeHabits.has(src2.id):
			continue
		var before: float = _or0(state.negativeTrack.get(bid))
		var after: float = min(float(HABIT_NEED), before + inc[bid])
		state.negativeTrack[bid] = after
		if after >= HABIT_NEED and before < HABIT_NEED:
			state.negativeHabits.append(src2.id)
			state.negativeTrack[bid] = 0.0
			state.roundNotes.append({"type": "negative", "text": "💢 负面固化：「%s」——%s" % [src2.name, src2.desc], "tone": "bad"})
			events.append({"type": "negHabit", "id": src2.id})


# ============ 方法解锁 / 逻辑解锁 ============
func unlock_cond_met(state: Dictionary, cond: Variant) -> bool:
	if cond == null:
		return true
	var c: Dictionary = cond
	if c.get("level") is Dictionary:
		for s in c.level:
			if level_of_exp(_or0(state.exp.get(s))) < float(c.level[s]):
				return false
	if c.get("levelAny") is Dictionary:   # B37：多科或门（A3-N03 双重编码 unlock）
		var any_ok := false
		for s in c.levelAny:
			if level_of_exp(_or0(state.exp.get(s))) >= float(c.levelAny[s]):
				any_ok = true
				break
		if not any_ok:
			return false
	if c.get("countersGe") is Dictionary:
		for k in c.countersGe:
			if _or0(state.counters.get(k)) < float(c.countersGe[k]):
				return false
	if c.get("thinking") != null and state.thinking < float(c.thinking):
		return false
	if c.get("habit") and not state.get("habits", []).has(c.habit):
		return false
	if c.get("prep") != null and _or0(state.get("prep")) < float(c.prep):
		return false
	return true


func _recipe_by_id(rid: String):
	for r in RECIPES:
		if str(r.id) == rid:
			return r
	return null


## B37 A1：Lv4/Lv5 升级配方门（精通=会在真实组合里用 ×2；大师=方法已长进生活方式 ×5）
## 计数口径：该方法相关的全部配方达成次数合计（recipeHits 键=配方 id）
func method_recipe_gate_ok(state: Dictionary, id: String, next_lv: int) -> bool:
	if next_lv < 4:
		return true
	var rh: Dictionary = state.counters.get("recipeHits") if state.counters.get("recipeHits") is Dictionary else {}
	var total := 0.0
	for rid in rh:
		var r = _recipe_by_id(str(rid))
		if r != null and _recipe_method_of(r) == id:
			total += _or0(rh.get(rid))
	var gate: float = float(METHOD_UP_RECIPE_NEED.lv4) if next_lv == 4 else float(METHOD_UP_RECIPE_NEED.lv5)
	return total >= gate


## B37：该方法相关配方达成总次数（UI 门进度显示用）
func method_recipe_hits_total(state: Dictionary, id: String) -> float:
	var rh: Dictionary = state.counters.get("recipeHits") if state.counters.get("recipeHits") is Dictionary else {}
	var total := 0.0
	for rid in rh:
		var r = _recipe_by_id(str(rid))
		if r != null and _recipe_method_of(r) == id:
			total += _or0(rh.get(rid))
	return total


## B37 H1：熟练度经验 S 接入（配方达成/方法论题命中/教学事件；抽取/任务重复学会走既有链）
func method_gain_epiphany(state: Dictionary, id: String, n: float, events: Array, src: String = "") -> void:
	for m in state.methods:
		if m.id != id:
			continue
		if float(m.lv) >= float(METHODS[id].maxLv):
			return
		m.progress = _or0(m.get("progress")) + n
		while float(m.progress) >= method_up_need(float(m.lv)) and float(m.lv) < float(METHODS[id].maxLv):
			var nxt := int(float(m.lv)) + 1
			if not method_recipe_gate_ok(state, id, nxt):
				m.progress = minf(float(m.progress), method_up_need(float(m.lv)))
				return
			m.progress = r1(float(m.progress) - method_up_need(float(m.lv)))
			m.lv = float(nxt)
			state.roundNotes.append({"type": "method", "text": "🔼 %s %s 升到 Lv%d（%s）" % [str(METHODS[id].icon), str(METHODS[id].name), int(round(float(nxt))), src], "tone": "item"})   # V13 修复批 V12：lv 存 float,「Lv3.0」旁白小数改整数口径
			events.append({"type": "methodUp", "id": id, "lv": float(nxt), "src": src})
		return


func check_method_unlocks(state: Dictionary, rng: Callable, events: Array) -> Array:
	var satisfied := 0
	for id in METHOD_ORDER:
		if not METHOD_UNLOCK.has(id):
			continue
		var cond: Dictionary = METHOD_UNLOCK[id]
		var met := unlock_cond_met(state, cond.cond)
		var owned = null
		for m in state.methods:
			if m.id == id:
				owned = m
				break
		if owned == null:
			if met:
				satisfied += 1
				state.methods.append({"id": id, "lv": 1.0, "progress": 0.0})
				state.roundNotes.append({"type": "method", "text": "🔓 方法解锁：%s %s Lv1（%s）" % [str(METHODS[id].icon), str(METHODS[id].name), str(cond.desc)], "tone": "item"})
				events.append({"type": "methodUnlock", "id": id})
		elif float(owned.lv) < float(METHODS[id].maxLv) and met:
			satisfied += 1
			owned.progress = _or0(owned.get("progress")) + 1.0
			# B37 A1：Lv4/Lv5 需配方门（recipeHits ≥2/≥5）；门未过进度封顶保留
			if float(owned.progress) >= method_up_need(float(owned.lv)) and not method_recipe_gate_ok(state, id, int(float(owned.lv)) + 1):
				owned.progress = minf(float(owned.progress), method_up_need(float(owned.lv)))
				events.append({"type": "methodProgress", "id": id, "progress": owned.progress, "gateBlocked": true})
			elif float(owned.progress) >= method_up_need(float(owned.lv)):
				owned.lv = float(owned.lv) + 1.0
				owned.progress = 0.0
				state.roundNotes.append({"type": "method", "text": "🔼 %s %s 升到 Lv%d（条件达成）" % [str(METHODS[id].icon), str(METHODS[id].name), int(round(float(owned.lv)))], "tone": "item"})   # V13 修复批 V12：同上,去小数
				events.append({"type": "methodUp", "id": id, "lv": owned.lv, "byCondition": true})
			else:
				events.append({"type": "methodProgress", "id": id, "progress": owned.progress})
	# 顿悟：本周 ≥2 个方法同时满足条件 → 5% 直获进展
	if satisfied >= 2 and rng.call() < EPIPHANY_RATE:
		var cands: Array = []
		for id in METHOD_ORDER:
			if not METHOD_UNLOCK.has(id):
				continue
			var owned2 = null
			for m in state.methods:
				if m.id == id:
					owned2 = m
					break
			if unlock_cond_met(state, METHOD_UNLOCK[id].cond) and (owned2 == null or float(owned2.lv) < float(METHODS[id].maxLv)):
				cands.append({"id": id, "owned": owned2})
		if not cands.is_empty():
			var pick: Dictionary = pick_one(cands, rng)
			var p_owned = pick.owned
			if p_owned == null:
				state.methods.append({"id": pick.id, "lv": 1.0, "progress": 0.0})
				events.append({"type": "methodUnlock", "id": pick.id, "epiphany": true})
			else:
				p_owned.progress = _or0(p_owned.get("progress")) + 1.0
				if float(p_owned.progress) >= method_up_need(float(p_owned.lv)) and not method_recipe_gate_ok(state, pick.id, int(float(p_owned.lv)) + 1):
					p_owned.progress = minf(float(p_owned.progress), method_up_need(float(p_owned.lv)))  # B37：Lv4/Lv5 配方门
				elif float(p_owned.progress) >= method_up_need(float(p_owned.lv)):
					p_owned.lv = float(p_owned.lv) + 1.0
					p_owned.progress = 0.0
					events.append({"type": "methodUp", "id": pick.id, "lv": p_owned.lv, "epiphany": true})
				else:
					events.append({"type": "methodProgress", "id": pick.id, "progress": p_owned.progress, "epiphany": true})
			state.roundNotes.append({"type": "method", "text": "💡 顿悟！%s %s 直获进展" % [str(METHODS[pick.id].icon), str(METHODS[pick.id].name)], "tone": "item"})
	return events


func check_logic_unlocks(state: Dictionary, events: Array) -> void:
	if not state.get("logics") is Array:
		state.logics = []
	for id in LOGIC_ORDER:
		if state.logics.has(id):
			continue
		var def: Dictionary = LOGICS[id]
		var cond: Variant = def.get("unlock", {}).get("cond") if def.get("unlock") is Dictionary else null
		var met := true
		if cond != null:
			var c: Dictionary = cond
			if c.get("level") is Dictionary:
				for s in c.level:
					if level_of_exp(_or0(state.exp.get(s))) < float(c.level[s]):
						met = false
			if c.get("countersGe") is Dictionary:
				for k in c.countersGe:
					if _or0(state.counters.get(k)) < float(c.countersGe[k]):
						met = false
			if c.get("school") and state.get("schoolId") != c.school:
				met = false
		if met:
			state.logics.append(id)
			state.logic = clamp(r1(_or0(state.get("logic")) + 10.0), 0.0, 100.0)
			state.roundNotes.append({"type": "method", "text": "%s 逻辑解锁「%s」：逻辑 +10（%s）" % [str(def.icon), str(def.name), str(def.unlock.desc)], "tone": "item"})
			events.append({"type": "logicUnlock", "id": id})


# ============ 任务系统 ============
## rng 兜底：无注入时用全局随机（不影响 parity 路径——驱动始终注入）
func _randf() -> float:
	return randf()


func draw_quest_offer(state: Dictionary, rng: Callable) -> Array:
	var events: Array = []
	var r: Callable = rng if rng.is_valid() else Callable(self, "_randf")
	# V11 R11-1 章节制：每章第 1 周注入章目标（零 rng，不进随机池）
	var chapter_goals := {"junior_y1": "chAdj3", "junior_y2": "chLock", "junior_y3": "chSprint", "senior_y1": "chSwap", "senior_y2": "chTrack", "senior_y3": "chSprint"} # V12 §15.9.2：6 章重排——初二=分化定位(chLock)/初三=中考冲刺(chSprint)；chLock 原 junior_y23 拆双锁的初二半
	var goal_id: String = str(chapter_goals.get(str(state.stageId), ""))
	var done_goals: Array = state.get("chapterGoalsDone") if state.get("chapterGoalsDone") is Array else []
	if goal_id != "" and float(_or0(state.get("round"))) <= 1.0 and state.get("quest") == null and state.get("questOffer") == null and not done_goals.has(goal_id):
		state.questOffer = goal_id
		events.append({"type": "questOffer", "id": goal_id})
		return events
	var warn_stamina_ok: bool = float(state.stats.stamina) < 35.0
	var warn_mind_ok: bool = state.negativeHabits.size() >= 2
	var warn_mood_ok: bool = float(state.stats.mood) < 35.0
	var warn_stress_ok: bool = float(state.stats.stress) > 70.0
	var challenge_ok: bool = r.call() < 0.22
	var pool: Array = []
	for id in QUEST_ORDER:
		var k: String = QUESTS[id].kind
		if k != "challenge" and k != "hidden" and k != "warn":
			pool.append(id)
	if challenge_ok:
		pool = []
		for id in QUEST_ORDER:
			if QUESTS[id].kind == "challenge":
				pool.append(id)
	if warn_stamina_ok and r.call() < 0.5:
		pool = ["warnStamina"]
	if warn_mind_ok and r.call() < 0.5:
		pool = ["warnMind"]
	if warn_mood_ok and r.call() < 0.5:
		pool = ["warnMood"]
	if warn_stress_ok and r.call() < 0.5:
		pool = ["warnStress"]
	if pool.is_empty():
		return events
	var id: String = pick_one(pool, r)
	state.questOffer = id
	events.append({"type": "questOffer", "id": id})
	return events


func accept_quest(state: Dictionary, id: String) -> Dictionary:
	if state.get("questOffer") == null or state.questOffer != id:
		return {"ok": false, "error": "没有这个任务"}
	state.quest = {"id": id, "accepted": true}
	state.questOffer = null
	return {"ok": true, "events": [{"type": "questAccept", "id": id}]}


func reject_quest(state: Dictionary) -> Dictionary:
	var q: Dictionary = QUESTS.get(state.get("questOffer"), {})
	state.questOffer = null
	var events: Array = [{"type": "questReject", "id": q.get("id") if not q.is_empty() else null}]
	if not q.is_empty() and q.get("penalty") is Dictionary and q.penalty.get("efficiency"):
		state.stats.efficiency = clamp(r1(state.stats.efficiency + float(q.penalty.efficiency)), 0.0, 100.0)
		events.append({"type": "questPenalty", "id": q.id})
	if not q.is_empty() and q.get("penalty") is Dictionary and q.penalty.get("spNext"):
		state.pendingSpMult = 1.0 + float(q.penalty.spNext) / 100.0 * 2.0
		events.append({"type": "questPenalty", "id": q.id, "spNext": true})
	if not q.is_empty() and q.get("penalty") is Dictionary and q.penalty.get("mood"):
		state.stats.mood = clamp(r1(float(state.stats.mood) + float(q.penalty.mood)), 0.0, 100.0)
		events.append({"type": "questPenalty", "id": q.id})
	if not q.is_empty() and q.get("penalty") is Dictionary and q.penalty.get("stress"):
		state.stats.stress = clamp(r1(float(state.stats.stress) + float(q.penalty.stress)), 0.0, 100.0)
		events.append({"type": "questPenalty", "id": q.id})
	return {"ok": true, "events": events}


func evaluate_quest(state: Dictionary, summary: Dictionary, events: Array) -> void:
	var qst = state.get("quest")
	if not (qst is Dictionary):
		return
	if not qst.accepted:
		return
	var q: Dictionary = QUESTS.get(qst.id, {})
	if q.is_empty():
		state.quest = null
		return
	var done := false
	if q.id == "mathBoost":
		done = _or0(summary.get("mathBoostCount")) >= 2.0
	if q.id == "langAcc":
		done = _or0(summary.get("langAccCount")) >= 1.0
	if q.id == "exclaim":
		done = _or0(summary.get("exclaimCount")) >= 3.0
	if q.id == "purify":
		done = _or0(state.counters.get("weekClears")) >= 2.0
	if q.id == "warnMind":
		done = _or0(state.counters.get("weekClears")) >= 1.0
	if q.id == "combo":
		done = true if summary.get("comboOk") else false
	if q.id == "steady":
		done = state.stats.stress <= 45.0
	if q.id == "warnStamina":
		done = state.get("weekCourses", []).has("pe")
	if q.id == "perfectWeek":
		done = _or0(summary.get("negPlacedCount")) == 0.0 and _or0(summary.get("exclaimCount")) >= 2.0
	if q.id == "zeroNeg":
		done = _or0(summary.get("negPlacedCount")) == 0.0
	if q.id == "fullNeighbor":
		done = _or0(summary.get("posNeighborCount")) >= 4.0
	if q.id == "engCorner":
		done = _or0(summary.get("engAdjCount")) >= 2.0
	if q.id == "peGoal":
		done = state.get("weekCourses", []).has("pe") and float(summary.statDelta.stamina) > 0.0
	if q.id == "cuoZero":
		done = _or0(state.counters.get("weekClears")) >= 1.0
	if q.id == "warnMood":
		done = _or0(summary.get("playCells")) >= 2.0
	if q.id == "warnStress":
		done = _or0(summary.get("playCells")) <= 1.0
	# V11 R11-1 章目标判定
	if q.id == "chAdj3":
		done = _or0(summary.get("posNeighborCount")) >= 3.0
	if q.id == "chLock":
		done = bool(state.get("weekLockUsed"))
	if q.id == "chSwap":
		done = _or0(state.counters.get("swapCount")) >= 2.0
	if q.id == "chTrack":
		done = float(_or0(state.get("round"))) >= 2.0
	if q.id == "chSprint":
		done = state.get("sprintSubject") != null and float(state.stats.get("stress", 0.0)) >= 60.0
	if not done:
		return
	state.quest = null
	if str(q.get("kind")) == "chapter":
		var gd_list: Array = state.get("chapterGoalsDone") if state.get("chapterGoalsDone") is Array else []
		gd_list.append(str(q.id))
		state.chapterGoalsDone = gd_list
	var reward: Dictionary = q.get("reward") if q.get("reward") is Dictionary else {}
	if reward.get("expMathMult"):
		summary.pendingMathMult = float(reward.expMathMult)
	if reward.get("expEngMult"):
		summary.pendingEngMult = float(reward.expEngMult)
	if reward.get("stamina"):
		state.stats.stamina = clamp(r1(float(state.stats.stamina) + float(reward.stamina)), 0.0, 100.0)
	if reward.get("think"):
		state.thinking = clamp(r1(state.thinking + float(reward.think)), 0.0, 100.0)
	if reward.get("sp"):
		var expect_mult := 1.1 if (state.get("familyItems") is Array and state.familyItems.has("expect")) else 1.0
		state.sp = r1(state.sp + float(reward.sp) * expect_mult)
		var mb_lv := method_lv(state, "mubiao") # B37：目标拆解 Lv4/5——周任务完成额外 SP（反馈环）
		if mb_lv >= 4.0:
			state.sp = r1(state.sp + method_effect_val("mubiao", "questSp", mb_lv))
	if reward.get("methodProgress"):
		for m in state.methods:
			if m.id == reward.methodProgress:
				m.progress = _or0(m.get("progress")) + 1.0
				break
	if reward.get("methodProgressAny"):
		var best = null
		for m in state.methods:
			if float(m.lv) >= float(METHODS[m.id].maxLv):
				continue
			if best == null or float(m.lv) < float(best.lv):
				best = m
		if best != null:
			best.progress = _or0(best.get("progress")) + 1.0
			events.append({"type": "methodProgress", "id": best.id, "progress": best.progress})
	state.roundNotes.append({"type": "event", "text": "✅ 任务完成「%s」：%s" % [str(q.name), str(q.rewardText)], "tone": "gain"})
	events.append({"type": "questDone", "id": q.id})


# ============ 显示辅助（toFixed） ============
static func to_fixed(v, d: int) -> String:
	var f := float(v)
	var s := "%.*f" % [d, f]
	return s

# ============ V14 T1 显示整数化（主线只露心算整数；内部数值不动，仍走 r1/r2/to_fixed） ============
static func fmt_i(v) -> String:
	return str(int(js_round(float(v))))

# ============ V10.2 年代层（eraNow 日历插值） ============
static func era_range_of(stage_id: String) -> Dictionary:
	match stage_id:
		"junior_y1": return {"y0": 2001, "m0": 9, "y1": 2002, "m1": 7}
		"junior_y2": return {"y0": 2002, "m0": 9, "y1": 2003, "m1": 7} # V12：6 章拆分（原 junior_y23 2002.9-2004.6 一段拆两学年）
		"junior_y3": return {"y0": 2003, "m0": 9, "y1": 2004, "m1": 7}
		"senior_y1": return {"y0": 2004, "m0": 9, "y1": 2005, "m1": 7}
		"senior_y2": return {"y0": 2005, "m0": 9, "y1": 2006, "m1": 7}
		"senior_y3": return {"y0": 2006, "m0": 9, "y1": 2007, "m1": 6}
	return {"y0": 2001, "m0": 9, "y1": 2002, "m1": 7}


# 当前天在学年内的进度 0~1（V12 日循环：total=全学年总天数=Σ unit 天数；cur=已过天数——
# 单位从「周」换「天」，插值粒度对齐一转=一天；exam unit（Boss 6 天）也计天）
func era_progress(state: Dictionary) -> float:
	var units: Array = STAGE_CONFIG.get(state.stageId, {}).get("units", [{}])
	var ui := clampi(int(state.get("unitIndex", 0)), 0, units.size() - 1)
	var before := 0.0
	var total := 0.0
	for i in range(units.size()):
		total += _unit_days(units[i], str(state.stageId))
	for i in range(ui):
		before += _unit_days(units[i], str(state.stageId))
	var cur: float = min(era_unit_day_of(state), _unit_days(units[ui], str(state.stageId)))
	return min(1.0, (before + cur) / max(1.0, total))


# 日历年月插值：学段日历段 × 进度
func era_now(state: Dictionary) -> Vector2i:
	var r := era_range_of(str(state.stageId))
	var p := era_progress(state)
	var start_m := (int(r.y0) - 2000) * 12 + int(r.m0)
	var end_m := (int(r.y1) - 2000) * 12 + int(r.m1)
	var cur := int(js_round(start_m + (end_m - start_m) * p))
	return Vector2i(2000 + int((cur - 1) / 12), (cur - 1) % 12 + 1)


func era_year(state: Dictionary) -> int:
	return era_now(state).x


func era_month(state: Dictionary) -> int:
	return era_now(state).y


func era_once(state: Dictionary, flag: String) -> bool:
	var flags = state.get("eraFlags")
	return flags is Array and flags.has(flag)


func era_mark(state: Dictionary, flag: String) -> void:
	if not (state.get("eraFlags") is Array):
		state.eraFlags = []
	if not state.eraFlags.has(flag):
		state.eraFlags.append(flag)

# ============ 周事件 / 日常盘面 ============
func _week_cond_met(ev: Dictionary, state: Dictionary) -> bool:
	var flag := str(ev.get("once", ""))
	if not flag.is_empty() and era_once(state, flag):
		return false
	var c = ev.get("cond")
	return not (c is Callable) or bool(c.call(state))


func pick_week_event(state: Dictionary, rng: Callable):
	# 每周最多续一条；未抽中则保留进度。后续步不会混入普通事件池。
	var chains: Dictionary = state.get("activeChains", {}) if state.get("activeChains") is Dictionary else {}
	for chain_id in EVENT_CHAINS:
		var step: Dictionary = CHAIN_EVENTS.get(str(chains.get(chain_id, "")), {})
		if step.is_empty() or not _week_cond_met(step, state):
			continue
		if float(rng.call()) < 0.9:
			return step
		break
	var all_neg := NEG_WEEK_EVENTS.duplicate()
	for e in EXTRA_NEG_EVENTS:
		all_neg.append(e)
	for ev in all_neg:
		var rate: float = _or(ev.get("rate"), NEG_EVENT_RATE)
		var luck: float = clampf(float(state.get("luck", 50.0)), 0.0, 100.0)
		rate *= 1.15 - luck * 0.003
		if _week_cond_met(ev, state) and rng.call() < rate:
			if ev.get("once") != null:
				era_mark(state, str(ev.get("once")))
			return ev
	if rng.call() < WEEK_EVENT_RATE * (0.85 + clampf(float(state.get("luck", 50.0)), 0.0, 100.0) * 0.003):
		var pool := WEEK_EVENTS.duplicate()
		for ev in EXTRA_WEEK_EVENTS:
			if _week_cond_met(ev, state):
				pool.append(ev)
		var picked = pick_one(pool, rng)
		if picked != null and picked.get("once") != null:
			era_mark(state, str(picked.get("once")))
		return picked
	return null


const EVENT_REACTIONS := {
	"nerd": ["你想先弄明白来龙去脉。", "你开始在心里推演每种做法。", "你想知道作品是怎么做出来的。"],
	"sunny": ["你庆幸这件事不用独自面对。", "你打算先透口气，再回来想。", "你已经想找朋友一起试试。"],
	"balanced": ["你想帮忙，也想给自己留点时间。", "你想先做一小步，不打乱今天的节奏。", "你想试试看，但不必样样都接。"],
	"talent": ["你想用自己擅长的方式帮忙。", "你想把这次机会变成一项拿手本领。", "你想趁机试试练了很久的技巧。"],
	"arts": ["你更在意那句没说出口的话。", "你记住的先是当时的气氛。", "你忍不住想把这一幕记下来。"],
	"doer": ["你决定先做一件能帮上忙的事。", "你想立刻动手试一次。", "你想先做个小样，再决定下一步。"],
}


func weekly_choice_event(state: Dictionary, ev: Dictionary, options: Array) -> Dictionary:
	var id := str(ev.id)
	var topic := str(ev.get("react", ""))
	if topic.is_empty():
		topic = "study" if id in EVENT_CHAINS.contestEv else ("creative" if id in ["mp3Share", "artFest", "hallwayNotice", "blackboardDuty"] else "people")
	var topic_idx: int = {"people": 0, "study": 1, "creative": 2}.get(topic, 0)
	var text := str(ev.get("desc", ""))
	var personalities := get_personalities(state)
	if not personalities.is_empty():
		var person: Dictionary = personalities[(int(state.get("round", 1)) - 1) % personalities.size()]
		text += "
%s：%s" % [person.name, EVENT_REACTIONS[person.id][topic_idx]]
	return {"type": "choice", "id": id, "title": str(ev.get("name", id)), "text": text, "options": options}


func _record_chain_choice(state: Dictionary, event_id: String, option: Dictionary) -> void:
	for root in EVENT_CHAINS:
		if not (EVENT_CHAINS[root] as Array).has(event_id):
			continue
		var active: Dictionary = state.get("activeChains") if state.get("activeChains") is Dictionary else {}
		var next := str(option.get("chainNext", ""))
		if CHAIN_EVENTS.has(next) and (EVENT_CHAINS[root] as Array).has(next):
			active[root] = next
		else:
			active.erase(root)
			var outcomes: Dictionary = state.get("chainOutcomes") if state.get("chainOutcomes") is Dictionary else {}
			outcomes[root] = str(option.id)
			state.chainOutcomes = outcomes
		state.activeChains = active
		return


func build_week_course_pool(state: Dictionary, rng: Callable) -> Array:
	var fx := bag_effects(state)
	var sch := schedule_of(state)
	var feat := school_feature(state)
	var pool: Array = []
	# V11 R11-1 高一章换课覆写：from 的课时换成 to
	var ovr: Dictionary = state.get("courseOverride") if state.get("courseOverride") is Dictionary else {}
	if not ovr.is_empty():
		for f in ovr:
			var t = ovr[f]
			if float(_or(sch.get(f), 0.0)) > 0.0:
				sch[t] = float(_or(sch.get(t), 0.0)) + float(sch[f])
				sch[f] = 0.0
	for cid in sch:
		var fam_w := fam_course_weight(state, cid)
		var w: float = _or(fx.courseWeight.get(cid), 1.0) * fam_w
		if feat.get("weightMod") is Dictionary and feat.weightMod.get(cid):
			w *= float(feat.weightMod[cid])
		var times: int = int(max(1.0, js_round(float(sch[cid]) * w))) if float(sch[cid]) > 0.0 else 0 # V11 R11-1：换课覆写归零的科目不再保底 1 课时
		for i in range(times):
			pool.append(cid)
	return shuffle(pool, rng)


func play_weight_pick(rng: Callable) -> String:
	var total := 0.0
	for id in BASE_PLAY_IDS:
		total += float(PLAY_SYMBOLS[id].weight)
	var x: float = rng.call() * total
	for id in BASE_PLAY_IDS:
		x -= float(PLAY_SYMBOLS[id].weight)
		if x <= 0.0:
			return id
	return "play"


## 行为副本随机落进外圈
func behavior_pool_landing(state: Dictionary, copies: Variant, rng: Callable, max_slots: int) -> Array:
	var list: Array = copies.duplicate() if copies is Array else []
	if list.size() > max_slots:
		list = shuffle(list, rng).slice(0, max_slots)
	var slots := shuffle(v2_empty_behavior_slots(state), rng).slice(0, list.size())
	for i in range(list.size()):
		state.board[slots[i]].behavior = {"uid": list[i].uid, "id": list[i].id, "tier": _or(list[i].get("tier"), 1.0)}
	return slots.duplicate()


## ============ V11 R11-2 手牌放置制：每周从池抽 3 张，玩家放置；负向必打；用后回池 ============
func empty_habit_slots(state: Dictionary) -> Array:
	return v2_empty_behavior_slots(state)


func has_unplaced_negative(state: Dictionary) -> bool:
	var hand: Array = state.get("hand") if state.get("hand") is Array else []
	for c in hand:
		var def: Dictionary = pool_def(state, str(c.id))
		if state.phase == "exam":
			if def.get("kind") == "negative":
				return true
		else:
			if not def.get("positive"):
				return true
	return false


## B27 随机落位制 v2：转盘旋转后行为从池子落进外圈——系统落位辅助（负向落「邻接课时最少」格、
## 正向/答题牌落「邻接最多」格；同类格内用随机键排序保持随机感）；玩家不摆放，影响力=经营池子
## （与 engine.js landBehaviors 逐字镜像）
func land_behaviors(state: Dictionary, rng: Callable) -> void:
	var pool := pool_of(state)
	var empties: Array = []
	for i in range(25):
		# V14 v2：行为落位格 = 全盘 behavior 格（日常周生成预留）+ 考试局 empty 格（沿用现有题面制）
		var c: Dictionary = state.board[i]
		var k := str(c.get("kind"))
		if (k == "behavior" or k == "empty") and not (c.get("behavior") != null):
			empties.append(i)
	var keys := {}
	var adj := {}
	var sched: Dictionary = schedule_of(state) if state.phase != "exam" else {}
	for i in empties:
		keys[i] = rng.call()
		var a := 0
		for n in NEIGHBORS[i]:
			var c: Dictionary = state.board[n]
			if state.phase == "exam":
				if str(c.get("kind")) == "question":
					a += 1
			elif str(c.get("kind")) == "course" and sched.has(str(c.get("content"))):
				a += 1
		adj[i] = a
	var negs: Array = []
	var poss: Array = []
	for card in pool:
		var def: Dictionary = ANSWER_BEHAVIORS.get(str(card.id), {}) if state.phase == "exam" else BEHAVIORS.get(str(card.id), {})
		var is_neg: bool = (str(def.get("kind")) == "negative") if state.phase == "exam" else (not def.get("positive", false))
		if is_neg:
			negs.append(card)
		else:
			poss.append(card)
	var by_neg: Array = empties.duplicate()
	by_neg.sort_custom(func(a, b):
		if int(adj[a]) != int(adj[b]):
			return int(adj[a]) < int(adj[b])
		return float(keys[a]) < float(keys[b]))
	var by_pos: Array = empties.duplicate()
	by_pos.sort_custom(func(a, b):
		if int(adj[a]) != int(adj[b]):
			return int(adj[b]) < int(adj[a])
		return float(keys[a]) < float(keys[b]))
	var taken := {}
	# V15 D4-B：定向落位优先——指定卡落指定空格（落位前插一次玩家指定；成功落格率 100% 口径：
	# 仅当目标格此刻仍为空行为格才消费，否则整笔放弃回自动落位——UI 侧 set_aim_place 已预校验同一条件）
	var aim: Dictionary = state.get("aimPlace") if state.get("aimPlace") is Dictionary else {}
	var aim_uid := ""
	if not aim.is_empty():
		aim_uid = str(aim.get("uid", ""))
		var aim_idx := int(float(aim.get("idx", -1.0)))
		var aim_card: Dictionary = {}
		for card in pool:
			if str(card.get("uid")) == aim_uid:
				aim_card = card
				break
		var aim_free: bool = aim_idx >= 0 and aim_idx < 25 and not taken.has(aim_idx) 			and state.board[aim_idx].get("behavior") == null 			and str(state.board[aim_idx].get("kind")) in ["behavior", "empty"]
		if not aim_card.is_empty() and aim_free:
			taken[aim_idx] = true
			state.board[aim_idx].behavior = {"uid": aim_uid, "id": str(aim_card.get("id")), "tier": _or(aim_card.get("tier"), 1.0)}
			state.aimPlaceUsedWeek = true
			state.roundNotes.append({"type": "event", "text": "🎯 定向落位：「%s」落进指定格（本周 1 次已用）" % str(BEHAVIORS.get(str(aim_card.get("id")), {}).get("name", aim_uid)), "tone": "item"})
		state.aimPlace = null
	var ni := 0
	var pi := 0
	var neg_landed := 0 # 负向落位上限保持 2（B27 平衡批实测：→1 会让负面堆积在池、触发清除 10 张/周截断，固化反而加速——回滚）
	for card in pool:
		if aim_uid != "" and str(card.get("uid")) == aim_uid:
			continue # V15 D4-B：定向卡已落指定格，跳过自动落位
		var def2: Dictionary = ANSWER_BEHAVIORS.get(str(card.id), {}) if state.phase == "exam" else BEHAVIORS.get(str(card.id), {})
		var is_neg2: bool = (str(def2.get("kind")) == "negative") if state.phase == "exam" else (not def2.get("positive", false))
		if is_neg2:
			if neg_landed >= 2:
				continue
			neg_landed += 1
			state.burnout = minf(7.0, float(_or0(state.get("burnout"))) + NEG_LAND_BURNOUT) # V15 D2-A：负面落位透支计数
		var idx = null
		if is_neg2:
			while ni < by_neg.size() and taken.has(by_neg[ni]):
				ni += 1
			if ni < by_neg.size():
				idx = by_neg[ni]
				ni += 1
		else:
			while pi < by_pos.size() and taken.has(by_pos[pi]):
				pi += 1
			if pi < by_pos.size():
				idx = by_pos[pi]
				pi += 1
		if idx == null:
			break
		taken[idx] = true
		state.board[idx].behavior = {"uid": card.uid, "id": card.id, "tier": _or(card.get("tier"), 1.0)}
	state.behaviorLanding = []

func draw_hand(state: Dictionary, rng: Callable) -> Array:
	var pool := pool_of(state)
	var n := int(min(3.0, float(pool.size())))
	var idxs: Array = []
	var order: Array = []
	for i in range(pool.size()):
		order.append(i)
	order = shuffle(order, rng)
	for oi in order.slice(0, n):
		idxs.append(pool[oi])
	var hand: Array = []
	for c in idxs:
		hand.append({"uid": c.uid, "id": c.id, "tier": _or(c.get("tier"), 1.0)})
	state.hand = hand
	# 抽走的从池移除（放置/弃牌时回池或上盘）
	for c in hand:
		for pi in range(pool.size()):
			if pool[pi].uid == c.uid:
				pool.pop_at(pi)
				break
	state.behaviorLanding = []
	return hand.duplicate()


func place_hand_card(state: Dictionary, uid, idx) -> Dictionary:
	if state.settled:
		return {"ok": false, "error": "今天已结算"}
	if state.phase != "daily" and state.phase != "exam":
		return {"ok": false, "error": "当前阶段不能放置"}
	var k := str(state.board[idx].get("kind")) if idx >= 0 and idx < 25 else ""
	if not (k == "behavior" or k == "empty"):
		return {"ok": false, "error": "只能放在行为格"}
	var cell: Dictionary = state.board[idx]
	if cell.get("behavior") != null:
		return {"ok": false, "error": "该格已有行为"}
	var hand: Array = state.get("hand") if state.get("hand") is Array else []
	var hi := -1
	for i in range(hand.size()):
		if hand[i].uid == uid:
			hi = i
			break
	if hi < 0:
		return {"ok": false, "error": "这张牌不在手牌里"}
	state.board[idx].behavior = {"uid": hand[hi].uid, "id": hand[hi].id, "tier": _or(hand[hi].get("tier"), 1.0)}
	hand.pop_at(hi)
	state.hand = hand
	var landing: Array = state.get("behaviorLanding") if state.get("behaviorLanding") is Array else []
	landing.append(idx)
	state.behaviorLanding = landing
	return {"ok": true, "placed": idx}


func discard_hand_card(state: Dictionary, uid) -> Dictionary:
	var hand: Array = state.get("hand") if state.get("hand") is Array else []
	var hi := -1
	for i in range(hand.size()):
		if hand[i].uid == uid:
			hi = i
			break
	if hi < 0:
		return {"ok": false, "error": "这张牌不在手牌里"}
	var c: Dictionary = hand[hi]
	var def: Dictionary = pool_def(state, str(c.id))
	var is_neg: bool = (def.get("kind") == "negative") if state.phase == "exam" else not def.get("positive")
	if is_neg:
		return {"ok": false, "error": "负向手牌必须放置（不能弃）"}
	var pool := pool_of(state)
	pool.append({"uid": c.uid, "id": c.id, "tier": _or(c.get("tier"), 1.0)})
	hand.pop_at(hi)
	state.hand = hand
	return {"ok": true}


func redraw_hand(state: Dictionary, rng: Callable) -> Dictionary:
	if state.settled:
		return {"ok": false, "error": "今天已经结算"}
	if state.phase != "daily" and state.phase != "exam":
		return {"ok": false, "error": "当前阶段不能重抽"}
	if _or0(state.get("rerollsThisDay")) > 0.0: # V12 §7.4：免费加转 1 次/天
		state.rerollsThisDay = float(state.rerollsThisDay) - 1.0
	elif float(state.consumables.reroll) > 0.0:
		state.consumables.reroll = float(state.consumables.reroll) - 1.0
	else:
		return {"ok": false, "error": "没有重摇次数了（商城 15 积分/张，重摇核心每周 +1）"}
	# 未放的手牌回池，盘上已放置的行为撤回池（重抽=整手重来）
	var pool := pool_of(state)
	var hand: Array = state.get("hand") if state.get("hand") is Array else []
	for c in hand:
		pool.append({"uid": c.uid, "id": c.id, "tier": _or(c.get("tier"), 1.0)})
	for hi in v2_behavior_cells(state):
		var b = state.board[hi].get("behavior")
		if b != null:
			if not v2_is_system_copy(b):   # V14 v2：系统副本即弃不回池
				pool.append({"uid": b.uid, "id": b.id, "tier": _or(b.get("tier"), 1.0)})
			state.board[hi].behavior = null
	state.behaviorLanding = []
	draw_hand(state, rng)
	return {"ok": true, "hand": state.hand}


## V11 R11-2：回收手牌与盘上行为回池（settle / reroll_board 时调用，保证牌库守恒；错题本永删的副本不在此列）
func reclaim_hand(state: Dictionary) -> void:
	var pool := pool_of(state)
	var hand: Array = state.get("hand") if state.get("hand") is Array else []
	for c in hand:
		pool.append({"uid": c.uid, "id": c.id, "tier": _or(c.get("tier"), 1.0)})
	state.hand = []
	for hi in v2_behavior_cells(state):
		var b = state.board[hi].get("behavior")
		if b != null:
			if not v2_is_system_copy(b):   # V14 v2：系统副本即弃不回池
				pool.append({"uid": b.uid, "id": b.id, "tier": _or(b.get("tier"), 1.0)})
			state.board[hi].behavior = null
	state.behaviorLanding = []


func spin_daily_board(state: Dictionary, rng: Callable, events: Array) -> Array:
	state.board = make_board(state.equippedMethods)
	state.roundNotes = []
	# 周随机事件（负面条件事件优先）
	state.weekEvent = null
	state.weekChoice = null
	state.pendingChoiceOptions = null
	# V12 R12-1 透支暗线：burnout≥4 一次性前世闪回卡；≥7 一次性住院周
	if float(_or0(state.get("burnout"))) >= 4.0 and not era_once(state, "flashback"): # B21 排查：原 if false 潜伏雷——burnout≥4 时两侧分叉（现与 web 同构）
		era_mark(state, "flashback")
		var fb_options: Array = [
			{"id": "fb_push", "label": "继续硬撑", "desc": "思考 +2、压力 +5", "fx": {"think": 2.0, "stress": 5.0}},
			{"id": "fb_rest", "label": "请一天假", "desc": "心情 +10", "fx": {"mood": 10.0}}
		]
		state.weekChoice = {"evId": "flashback", "chosen": null}
		state.pendingChoiceOptions = {"id": "flashback", "options": fb_options}
		events.append({"type": "choice", "id": "flashback", "title": "23:47 的工位", "text": "你伏在工位上，忽而回到前世的深夜。屏幕的光照着体检报告。", "options": fb_options})
	if float(_or0(state.get("burnout"))) >= 7.0 and not state.get("hospitalDone"): # B21 排查：原 if false 使住院周结构性不触发（与 web 同构）
		state.hospitalDone = true
		state.hospitalWeek = true
		state.roundNotes.append({"type": "event", "text": "🏥 透支到极限：本周住院（全科经验 ×0.5、心情 -10）", "tone": "bad"})
	var ev = pick_week_event(state, rng)
	if ev != null:
		state.weekEvent = ev
		state.roundNotes.append({"type": "event", "text": "%s 周事件「%s」：%s" % [str(ev.icon), str(ev.name), str(ev.desc)], "tone": "bad" if ev.get("neg") else "event"})
		events.append({"type": "weekEvent", "id": ev.id, "neg": (true if ev.get("neg") else false)})
	# V12 R12-3 同学关系弧：3 拍按学段+周次确定性触发（零 rng；命中即 bond+1；对齐 web arc 块）
	var arc_mates: Array = state.get("mateNames") if state.get("mateNames") is Array else ["林小雨", "陈皓", "王梦琪"]
	var mate0: String = str(arc_mates[0]) if arc_mates.size() > 0 else "林小雨"
	var mate2: String = str(arc_mates[2]) if arc_mates.size() > 2 else "王梦琪"
	if str(state.stageId) == "junior_y1" and int(state.round) == 2 and not era_once(state, "arc1"):
		era_mark(state, "arc1")
		for e2 in EXTRA_WEEK_EVENTS:
			if str(e2.get("id")) == "noteLend":
				if not (ev is Dictionary and ev.get("choices") is Array):
					state.weekEvent = e2
				break
		state.roundNotes.append({"type": "event", "text": "📒 关系弧·第 1 拍：" + mate0 + " 借走了你的笔记（羁绊 +1）", "tone": "hobby"})
		state.counters.classBond = float(_or0(state.counters.get("classBond"))) + 1.0
	if str(state.stageId) == "junior_y2" and int(state.round) == 2 and not era_once(state, "arc2"): # V12 §15.9.4：arc2=初二第 2 周（原 junior_y23）
		era_mark(state, "arc2")
		for e2 in EXTRA_WEEK_EVENTS:
			if str(e2.get("id")) == "dutyTogether":
				if not (ev is Dictionary and ev.get("choices") is Array):
					state.weekEvent = e2
				break
		state.roundNotes.append({"type": "event", "text": "🧹 关系弧·第 2 拍：和 " + mate0 + " 一起值日（羁绊 +1）", "tone": "hobby"})
		state.counters.classBond = float(_or0(state.counters.get("classBond"))) + 1.0
		state.bondEventToday = true # 批 2 §15.2.3：羁绊事件次日状态格「暖」输入
	if str(state.stageId) == "senior_y3" and int(state.round) >= int(_or0(state.get("maxRound"))) and not era_once(state, "arc3"):
		era_mark(state, "arc3")
		if not (ev is Dictionary and ev.get("choices") is Array):
			state.weekEvent = {"id": "gradMem", "name": "毕业纪念", "icon": "🎓", "desc": "关系弧·终拍"}
		state.roundNotes.append({"type": "event", "text": "🎓 关系弧·终拍：毕业前夜，" + mate2 + " 在你的同学录上写下「下一世也做同学」（羁绊 +1、心情 +10）", "tone": "hobby"})
		state.counters.classBond = float(_or0(state.counters.get("classBond"))) + 1.0
		state.bondEventToday = true # 批 2 §15.2.3：羁绊事件次日状态格「暖」输入
		state.bondGradMem = true
	var ev_id = ev.get("id") if ev is Dictionary else null
	if ev_id == "rankSwing":
		state.weekEventUp = rng.call() < 0.5
	# V10.2 非典停课：一次性置 2，apply_daily 结算时递减（不能放 compute_daily——悬停预览会反复调它）
	if ev_id == "sars":
		state.sarsWeeks = 2.0
	# V12 R12-1：选项化事件 → 置 weekChoice 待玩家选（apply_daily 兜底选项 0）
	if ev != null and ev.get("choices") is Array:
		state.weekChoice = {"evId": ev_id, "chosen": null}
		state.pendingChoiceOptions = {"id": ev_id, "options": ev.choices}
		events.append(weekly_choice_event(state, ev, ev.choices))
	var feat := school_feature(state)
	var base_course_n: float = 6.0 + _or0(feat.get("courseBonus"))
	var course_n := base_course_n - 1.0 if (ev_id == "sick" or ev_id == "activity" or ev_id == "phone") else base_course_n
	var course_pool := build_week_course_pool(state, rng).slice(0, int(course_n))
	# V14 v2 全随机落位 → V12 批 2 日盘配比（§15.2.1 v4 定案）：状态格 2 固定两角（零 rng）+课 course_n
	# +空白 BLANK_CELLS=5（习惯作用空间）+柔格余量（无冲动日 12/冲动日 11）+冲动 0-1=25 恒定。
	#（rng 流变化=批 3 parity 重生成记录⑥预期；course_n 校正向柔格取，空白恒 5）
	var non_state: Array = []
	for i in range(25):
		if not STATE_CELL_IDX.has(i):
			non_state.append(i)
	var order: Array = shuffle(non_state, rng)
	# 冲动盲盒判定（§15.1.2）：35% × 冷却（连续 2 天入手→×0.3）+ 焦虑 +15%（昨日快照 stress>60，§15.2.3）
	var imp_rate := IMPULSE_RATE
	if float(_or0(state.get("impulseStreak"))) >= 2.0:
		imp_rate *= IMPULSE_COOL_MULT
	var snap_imp: Dictionary = state.get("prevDaySnap") if state.get("prevDaySnap") is Dictionary else {}
	if float(_or0(snap_imp.get("stress"))) > 60.0:
		imp_rate += 0.15
	var has_impulse := float(rng.call()) < imp_rate
	state.impulseStreak = _or0(state.get("impulseStreak")) + 1.0 if has_impulse else 0.0
	_state_cell_pass(state) # 状态格两角（§15.2.3 零 rng 映射——期待感 #6 前后日耦合）
	var course_set: Array = []
	var ci := 0
	var placed_kinds := {}
	var blank_n := int(BLANK_CELLS)
	var soft_n := 23 - int(course_n) - blank_n - (1 if has_impulse else 0)
	var k_cursor := 0
	for k in range(non_state.size()):
		var idx: int = order[k]
		var cell: Dictionary = state.board[idx]
		if k < int(course_n):
			var course: String = course_pool[ci] if ci < course_pool.size() else "self"
			ci += 1
			cell.kind = "course"
			cell.bclass = null
			cell.content = course
			cell.absorb = null
			cell.replacedBy = null
			course_set.append(course)
			placed_kinds[idx] = "course"
		elif k < int(course_n) + blank_n:
			# 空白时间格（§15.2.1）：惯性卡作用对象（吸收产出=compute_daily 惯性卡段；期待感 #2 落格悬念）
			cell.kind = "blank"
			cell.bclass = null
			cell.content = null
			cell.behavior = null
			cell.absorb = null
			cell.replacedBy = null
			placed_kinds[idx] = "blank"
		elif k < int(course_n) + blank_n + soft_n:
			var kind := v2_pick_behavior_class(state, rng)
			if kind == "play":
				cell.kind = "play"
				cell.bclass = "rand"
				cell.content = play_weight_pick(rng)
				cell.behavior = null
			else:
				# V14 v2：gen/long 格内联系统行为副本（uid "s" 前缀——结算消耗、不回池；玩家池行为可落位/交换覆盖）
				cell.kind = "behavior"
				cell.bclass = kind   # "gen" | "long"
				var bid := v2_pick_behavior_id(state, kind, rng)
				cell.behavior = {"uid": "s%d" % int(state.nextUid), "id": bid, "tier": 1.0}
				state.nextUid = float(state.nextUid) + 1.0
			cell.replacedBy = null
			cell.absorb = null
			placed_kinds[idx] = cell.kind
		else:
			# 冲动格（0-1，§15.1.2 盲盒池）：玩家应对=apply_impulse；天结未应对=压了一天
			var imp_id := _pick_impulse(state, rng)
			cell.kind = "impulse"
			cell.bclass = null
			cell.content = imp_id
			cell.behavior = null
			cell.absorb = null
			cell.replacedBy = null
			state.impulseChoice = {"evId": imp_id, "chosen": null}
			var imp_def: Dictionary = IMPULSE_POOL.get(imp_id, {})
			state.roundNotes.append({"type": "impulse", "text": "⚡ 冲动卡：「%s」——%s（今天不应对=压一天，心情 -1）" % [str(imp_def.get("name", imp_id)), _impulse_options_text(imp_id)], "tone": "bad", "cellIdx": int(idx)})
			events.append({"type": "impulse", "id": imp_id})
			placed_kinds[idx] = "impulse"
		k_cursor += 1
	state.weekCourses = course_set

	# P1-2 修复（seat 既有语义走通）：周事件「换座位」desc 承诺「本周行为落位强制重摇一次」，
	# 此前全引擎无消费者（死事件）。实现=课节格保持原落位，其余格（play/gen/long）按同一盘外驱动
	# 权重重新落位一遍（一次额外重摇；位于装备替换/爱好段之前，后续结算链路不受影响）。
	if ev_id == "seat":
		for k in range(order.size()):
			var idx: int = order[k]
			if k < int(course_n):
				continue
			var cell0: Dictionary = state.board[idx]
			if str(cell0.get("kind")) == "blank" or str(cell0.get("kind")) == "impulse":
				continue # 批 2：空白/冲动格不参与换座位重摇（配比恒定）
			var cell: Dictionary = state.board[idx]
			var kind := v2_pick_behavior_class(state, rng)
			if kind == "play":
				cell.kind = "play"
				cell.bclass = "rand"
				cell.content = play_weight_pick(rng)
				cell.behavior = null
			else:
				cell.kind = "behavior"
				cell.bclass = kind   # "gen" | "long"
				var bid := v2_pick_behavior_id(state, kind, rng)
				cell.behavior = {"uid": "s%d" % int(state.nextUid), "id": bid, "tier": 1.0}
				state.nextUid = float(state.nextUid) + 1.0
			cell.replacedBy = null
			cell.absorb = null
			placed_kinds[idx] = cell.kind
		state.roundNotes.append({"type": "event", "text": "🔄 换座位生效：本周行为落位已强制重摇一次", "tone": "event"})

	# V14 T3 列条纹重排：课表归位第 2/4 列、其他格归类第 1/3/5 列——后续锁定/替换/爱好/落卡段全按新布局写 idx
	_zone_relayout(state, events, 0)

	# 1) 玩耍替换（V12 §7.2 例外①/D14）：锁定=周级；替换=每天至多 1 格确定性轮转（周一为本周第 1 次）
	var fx := bag_effects(state)
	var lock_n: float = _or0(fx.get("lockCells")) + (1.0 if state.get("lockTicketActive") else 0.0)
	var play_idxs: Array = []
	for i in range(25):
		if state.board[i].kind == "play":
			play_idxs.append(i)
	var lock_pick := shuffle(play_idxs.duplicate(), rng).slice(0, int(lock_n))
	var locked_cells: Dictionary = state.get("lockedCells") if state.get("lockedCells") is Dictionary else {}
	for i in lock_pick:
		locked_cells[int(i)] = true
		state.roundNotes.append({"type": "replace", "text": "🔒 锁定：%s 本周不被替换" % str(PLAY_SYMBOLS[state.board[int(i)].content].name), "tone": "info", "cellIdx": int(i)})
	state.lockedCells = locked_cells
	state.lockTicketActive = false
	_replace_day_pass(state, rng, events)

	# 2) 已觉醒爱好：每周自动把 1 个尚未替换的玩耍格变成对应符号
	for hid in HOBBY_ORDER:
		if not state.hobbies.has(hid):
			continue
		var candidates: Array = []
		for idx in range(25):
			var c: Dictionary = state.board[idx]
			if c.kind == "play" and c.get("replacedBy") == null:
				candidates.append(idx)
		if candidates.is_empty():
			continue
		var idx = pick_one(candidates, rng)
		var cell: Dictionary = state.board[idx]
		var from: String = cell.content
		var to: String = HOBBIES[hid].symbol
		cell.content = to
		cell.replacedBy = "hobby:" + str(hid)
		state.roundNotes.append({"type": "replace", "text": "%s 爱好·%s：%s → %s" % [str(HOBBIES[hid].icon), str(HOBBIES[hid].name), str(PLAY_SYMBOLS[from].name), str(PLAY_SYMBOLS[to].name)], "tone": "hobby", "cellIdx": idx})
		events.append({"type": "hobbyConvert", "hobby": hid, "from": from, "to": to})

	# B27 随机落位制：外圈行为由转盘随机落进外圈空格
	land_behaviors(state, rng)
	return events


# ============ V12 日循环：周/日两设置（原 setup_daily_round 三拆——§9.3 实施地图 T1.3） ============
func _empty_week_accum() -> Dictionary:
	return {"totalExp": 0.0, "negPlacedCount": 0.0, "exclaimCount": 0.0, "gainsBySubject": {}, "statDelta": {}, "spGain": 0.0, "thinkingGain": 0.0, "logicGain": 0.0, "mathThinkGain": 0.0, "morningPlaced": 0.0, "impulseUnhandled": 0.0}


## 周一（周设置=唯一重决策日，§3.2）：事件判定/课表周驻留（spin_daily_board 全盘=含事件/锁定/爱好/替换首轮/land_behaviors）/
## 任务/保底/weekAccum 清零/周键重置。round=周号语义不变（maxRound=unit weeks）。
func setup_week(state: Dictionary, rng: Callable) -> Array:
	var events := spin_daily_board(state, rng, [])
	state.weekDays = week_days_of(state) # 事件落定后定天/周（sick dayDelta -1/sars 停课周=2 天，D8）
	state.dayIndex = 1.0
	state.dayKind = day_kind_of(state)
	state.weekAccum = _empty_week_accum() # 周累计缓存清零（§7.3 五键+扩展键）
	state.settled = false
	state.lastSummary = null
	state.lastSteps = null
	state.energyUsedThisRound = false
	var fx := bag_effects(state)
	state.weeklyDraws = DRAW_FREE_PER_WEEK + (1.0 if bool(state.get("drawTicketPending", false)) else 0.0) # V15 D3-A：遗产「旧彩票根」首周 +1（apply_meta_to_state 置 state.drawTicketPending，本处一次性消费）
	if bool(state.get("drawTicketPending", false)):
		state.drawTicketPending = false
	state.rerollsThisDay = FREE_REROLL_PER_DAY + _or0(fx.get("rerollBonus")) # V12 §7.4：免费加转/天（重摇核心 +1 折算每天；FREE_REROLL_PER_DAY 常量化——交接 §三④）；rerollsThisWeek 键退役保留
	state.rerollsThisWeek = 0.0
	state.paidSpinsThisWeek = 0.0 # B36/V11：付费加转计数周重置（评价分经济口不动）
	state.weekLockUsed = false # V11 R11-1 章节周标志
	state.weekSwapUsed = false
	state.linkPickWeekCount = 0.0 # 批 2 T2.8：linkPick 周 cap 2 计数清零
	state.lockedCells = {}
	# B36/V11 M2 学期基础保底：「每学年开学第 1 天」每科基础保底（§15.8.4 新锚；grantStage 幂等门照用——
	# 一学年 1 次/世 6 次，9 科全发含未开考科目）
	if str(state.get("grantStage", "")) != str(state.stageId):
		state.grantStage = str(state.stageId)
		for sid in SUBJECT_IDS:
			state.exp[sid] = r1(float(state.exp.get(sid, 0.0)) + SUBJECT_BASE_GRANT)
		state.roundNotes.append({"type": "event", "text": "📖 学期开学：每科基础保底 +%s 经验（积累可超考试封顶，溢出学期末转评价分）" % to_fixed(SUBJECT_BASE_GRANT, 0), "tone": "gain"})
	# 登记项修复组2（视觉审计 W1，引擎域双路径闭合）：高一 W1D1 分班考=周一日——盘面走 setup_week
	# （spin_daily_board 全摇），此前从不进 setup_day 的考试日分支 _setup_exam_day → 零考题格 +
	# settle_day/_exam_day_judge 判卷恒空（空盘 0 题面，placement 收口 ftotal 恒 0）。补：周一盘已摇，
	# pre_spun=true 只落考题格不重摇软内容（语义=半考半课盘，与月考/期末同构）；惯性卡落格在题格之后，
	# 只落剩余空白格不再被题格吞掉。
	if str(state.dayKind) == "placement":
		_setup_exam_day(state, rng, events, "placement", true)
	state.quest = state.get("quest")
	for e in draw_quest_offer(state, rng):
		events.append(e)
	_schedule_interest_class(state)
	_absorb_pass(state, rng, events) # 批 2 §15.2.4A：周一惯性卡落空白格（配比段已含冲动内联）
	_day_reactions(state) # 批 2 T2.7：日级同线反应
	state.spin = _or0(state.get("spin")) + 1.0
	state.counters.spinCount = float(_or0(state.counters.get("spinCount"))) + 1.0 # B36/V11：转盘计数（M4 联动窗口）
	return events


## 周二..weekDays（日设置=日摇核，§3.3①）：course 格+玩家卡驻留不动，play/gen/long 重摇（核=spin_extra_board）；
## 日变体：周日喘息日（高中第 6 天全空白格）/月考 1 天制/期末 2 考试日/分班考（半考半课考题格盘）；装备替换日轮转
func setup_day(state: Dictionary, rng: Callable) -> Array:
	var events: Array = []
	var note0 := (state.roundNotes as Array).size()   # V14 T3：重排引用重映射锚（只映射本次 setup 新增的 cellIdx）
	var kind := day_kind_of(state)
	state.dayKind = kind
	if kind == "rest":
		_setup_rest_day(state, events) # 周日喘息日（高中专属）：全空白格盘
		_absorb_pass(state, rng, events) # 批 2：惯性卡主场（全盘空白——吸收大日）
		_impulse_pass(state, rng, events, 2.0) # 冲动 ×2（§15.8.5：入手率 ×2）
		_day_reactions(state)
	elif kind == "monthly" or kind == "final" or kind == "placement":
		_setup_exam_day(state, rng, events, kind) # 考试日（天结形态）：半考半课考题格盘，不动 spin_exam_board
	else:
		spin_extra_board(state, rng) # 普通教学日/复习日：课节驻留+软内容重摇
		_blank_repass(state, rng) # 批 2 §15.2.1：空白格每天重新分布（BLANK_CELLS 恒定）
		_replace_day_pass(state, rng, events)
		_state_cell_pass(state) # 批 2 §15.2.3：状态格零 rng 映射（昨日→今日）
		_absorb_pass(state, rng, events) # 批 2 §15.2.4A：惯性卡产卡+落空白格
		_impulse_pass(state, rng, events) # 批 2 §15.1.2：冲动盲盒 35%
		_day_reactions(state) # 批 2 T2.7：日级同线反应（零 rng）
		if kind == "review":
			state.roundNotes.append({"type": "event", "text": "✏️ 复习日：期末临近，照常上课（复习周）", "tone": "info"})
	# V14 T3 列条纹重排（三日型汇合点）：吸收/冲动 pass 已落卡——cardSource/notes 引用随格重映射
	_zone_relayout(state, events, note0)
	# V14 T9：幸运值只做轻微日波动，所有随机仍走注入 rng；不改变既有经验守恒
	state.luck = clamp(r1(float(state.get("luck", 50.0)) + (float(rng.call()) - 0.5) * 6.0), 0.0, 100.0)
	state.settled = false
	state.lastSummary = null
	state.lastSteps = null
	state.energyUsedThisRound = false
	var fx := bag_effects(state)
	state.rerollsThisDay = FREE_REROLL_PER_DAY + _or0(fx.get("rerollBonus")) # V12 §7.4：免费加转/天（FREE_REROLL_PER_DAY 常量化——交接 §三④）
	state.spin = _or0(state.get("spin")) + 1.0
	state.counters.spinCount = float(_or0(state.counters.get("spinCount"))) + 1.0
	return events


## 周日喘息日（高中每周第 6 天，§15.8.5）：全空白格盘（课格 0）——冲动 ×2/惯性卡主场批 2 落地；
## 恢复 fx（体力 +5/压力 -3）在天结发放（settle_day），语义=「休息也是时间管理」
func _setup_rest_day(state: Dictionary, events: Array) -> void:
	state.board = make_board(state.equippedMethods)
	state.weekCourses = []
	for i in range(25):
		var cell: Dictionary = state.board[i]
		cell.kind = "empty"
		cell.bclass = null
		cell.content = null
		cell.behavior = null
		cell.replacedBy = null
	state.roundNotes.append({"type": "event", "text": "☀️ 周日喘息日：一整天空白时间——怎么分配就是时间管理题本身（体力 +5、压力 -3）", "tone": "stat"})
	events.append({"type": "restDay"})


## 考试日（月考/期末/分班考=天结形态，红线：考试局不动）：在当日盘上落考题格（kind="question"，复用 exam 盘格种）——
## 月考=半考半课 1 天制（3 考题格+课表照常缩）；期末=考题格盘（day1 语数英/day2 综合）；分班考=高一 S7 第 1 天
## pre_spun=true：调用方已自摇日盘（setup_week 分班考=周一日 spin_daily_board 已摇）——只落题格不重摇软内容
func _setup_exam_day(state: Dictionary, rng: Callable, events: Array, kind: String, pre_spun := false) -> void:
	if not pre_spun:
		spin_extra_board(state, rng) # 先照常日摇（课格驻留+软内容），再把部分格转考题格
	var subs: Array = []
	if kind == "monthly":
		var sch := schedule_of(state)
		var learnable: Array = []
		for s in sch:
			if _or0(sch[s]) > 0.0 and SUBJECT_IDS.has(s):
				learnable.append(s)
		for q in range(3):
			subs.append(str(weighted_subject_pick(_uniform_w(learnable), rng))) # 月考 3 题抽当期在修科
	elif kind == "placement":
		subs = exam_subjects_of(state, {"subjects": ["chinese", "math", "english", "physics", "chemistry"]}).slice(0, 3)
	else: # final：day1 语数英/day2 综合（初中物化、高中物化+选科）
		var day_no := 2 if int(_or0(state.get("dayIndex"))) >= 5 else 1
		state.finalDayNo = float(day_no)
		subs = final_day_subjects(state, day_no)
	var order: Array = shuffle(range(25), rng)
	var qi := 0
	for k in range(25):
		if qi >= subs.size():
			break
		var idx: int = order[k]
		var cell: Dictionary = state.board[idx]
		if cell.kind == "course" or cell.kind == "question":
			continue
		cell.kind = "question"
		cell.content = subs[qi]
		# V13 修复批 P1①（视觉审计 V1）：天结考试日题格必须带 question 字典——此前只写 kind/content，
		# board_cell._redraw 读 q.get("solved") 拿 null 传 bool() 炸「Nonexistent 'bool' constructor」，
		# 图标/文字段中断 → 题格空白无内容（月考/期末/分班考天结形态全中招；Boss 局 spin_exam_board
		# 路径带完整 question 不受影响）。判卷 _exam_day_judge 只读 content 科目，不消费本字典——
		# 无 base 键（天结题不计分），UI 侧 base 缺失时只渲染「科目名+题」不渲染数字。
		cell.question = {"name": "%s题" % str(SUBJECTS[subs[qi]].name), "icon": str(SUBJECTS[subs[qi]].icon), "solved": false}
		cell.behavior = null
		cell.replacedBy = null
		qi += 1
	state.examDay = kind
	var names := {"monthly": "月考", "final": "期末考试", "placement": "分班考"}
	state.roundNotes.append({"type": "event", "text": "📝 %s日：%s（半考半课，天结出成绩）" % [str(names[kind]), "、".join(subs)], "tone": "event"})
	events.append({"type": "examDay", "kind": kind, "subjects": subs.duplicate()})


func _uniform_w(arr: Array) -> Dictionary:
	var w := {}
	for a in arr:
		w[str(a)] = 1.0
	return w


## V12 §7.2 例外①/D14：装备玩耍替换=每天至多 1 格（确定性轮转：候选格按 idx 升序取首个未替换未锁定格；
## 装备间按 fx.replace 表序 roll（率值保留=竞争优先序）；爱好觉醒链随命中可达）
func _replace_day_pass(state: Dictionary, rng: Callable, events: Array) -> void:
	var locked: Dictionary = state.get("lockedCells") if state.get("lockedCells") is Dictionary else {}
	var target := -1
	for i in range(25):
		var c0: Dictionary = state.board[i]
		if c0.kind != "play" or locked.has(i) or c0.get("replacedBy") != null:
			continue
		if not (c0.content == "play" or c0.content == "daze" or c0.content == "chat"):
			continue
		target = i
		break
	if target < 0:
		return
	var cell: Dictionary = state.board[target]
	var fx: Dictionary = bag_effects(state)
	for sym in fx.replace:
		var rate := float(fx.replace[sym])
		if rng.call() < rate:
			var from: String = str(cell.content)
			cell.content = sym
			cell.replacedBy = "bag:" + str(sym)
			var eq_id = null
			for e in BAG_EQUIP_ORDER:
				var e_def: Dictionary = BAG_EQUIPS[e]
				var e_fx: Dictionary = e_def.get("fx") if e_def.get("fx") is Dictionary else {}
				if e_fx.get("replace") is Dictionary and e_fx.replace.has(sym):
					eq_id = e
					break
			if eq_id != null:
				var eq: Dictionary = BAG_EQUIPS[eq_id]
				var placed_p = null
				for p in state.bag.placed:
					if p.id == eq_id:
						placed_p = p
						break
				if placed_p != null:
					placed_p.prof = _or0(placed_p.get("prof")) + 1.0
					if eq.get("hobby") and float(placed_p.prof) >= float(_or(eq.get("profNeed"), 10.0)) and not state.hobbies.has(eq.hobby):
						state.hobbies.append(eq.hobby)
						var h: Dictionary = HOBBIES[eq.hobby]
						state.roundNotes.append({"type": "habit", "text": "✨ 爱好觉醒：%s —— %s" % [str(h.name), str(h.desc)], "tone": "hobby"})
						events.append({"type": "hobby", "hobby": eq.hobby})
			if sym == "reading":
				state.counters.readingHits = _or0(state.counters.get("readingHits")) + 1.0
			state.roundNotes.append({"type": "replace", "text": "🎒 装备生效：%s → %s" % [str(PLAY_SYMBOLS[from].name), str(PLAY_SYMBOLS[sym].name)], "tone": "item", "cellIdx": target})
			events.append({"type": "replace", "to": sym, "from": from})
			break
	return




# ============ B36/V11 M1 加转核：课节保位 + 玩家行为驻留，play/gen/long 重摇 ============
## 「摇不是重摆」：课表一周一定（course 格保位）；玩家池行为（uid 非 "s" 前缀）布局成果驻留；
## 玩耍格与系统行为副本（gen/long，uid "s" 前缀）按同一盘外驱动权重重摇。周事件/任务/课表全部不重抽。
## 与 P1-2 seat 块同形态（seat=课节保位全摇，本函数=课节+玩家行为保位）。
# ============ V14 T3 盘面列条纹（试玩反馈「乱」：分类换行重排） ============
# 第 2/4 列（idx%5∈{1,3}）=时间类槽：课表/考题按列自上而下相连；
# 第 1/3/5 列（idx%5∈{0,2,4}）=其他槽：玩耍→一般→长期→冲动→空白 按列相连，放不下溢入时间槽尾。
# 零 rng（确定性：同 seed 同布局）；玩家池行为卡/锁定格/状态格钉住不动（保布局成果与周锁定语义）；
# 引用重映射：本次调用内新增的 roundNotes.cellIdx / events.idx / cardSource 键随格移动；
# lockedCells 键无需映射（锁定格钉住不动）。调用点：spin_daily_board 配比段后（锁定/替换/爱好/落卡前）、
# setup_day 三日型分支尾（吸收/冲动 pass 后）、reroll_board 日常段（联动判定前）。
const ZONE_TIME_SLOTS := [1, 6, 11, 16, 21, 3, 8, 13, 18, 23]   # 列 2 自上而下，再列 4
const ZONE_OTHER_SLOTS := [5, 10, 15, 20, 2, 7, 12, 17, 22, 4, 9, 14, 19]   # 列 1（跳过状态格 0），再列 3、列 5（跳过 24）
func _zone_relayout(state: Dictionary, events: Array, note_start: int) -> void:
	var locked: Dictionary = state.get("lockedCells") if state.get("lockedCells") is Dictionary else {}
	var pinned := {}
	for i in range(25):
		var c: Dictionary = state.board[i]
		if STATE_CELL_IDX.has(i) or locked.has(i) or c.kind == "interest":
			pinned[i] = true
		elif str(c.get("kind")) == "behavior" and c.get("behavior") != null and not str(c.behavior.get("uid", "")).begins_with("s"):
			pinned[i] = true   # 玩家池行为卡：布局成果，不动
	var course_cells: Array = []
	var question_cells: Array = []
	var play_cells: Array = []
	var gen_cells: Array = []
	var long_cells: Array = []
	var imp_cells: Array = []
	var blank_cells: Array = []
	var misc_cells: Array = []
	for i in range(25):
		if pinned.has(i):
			continue
		var c: Dictionary = state.board[i]
		var k := str(c.get("kind"))
		if k == "course":
			course_cells.append(c)
		elif k == "question":
			question_cells.append(c)
		elif k == "play":
			play_cells.append(c)
		elif k == "behavior":
			if str(c.get("bclass")) == "long":
				long_cells.append(c)
			else:
				gen_cells.append(c)
		elif k == "impulse":
			imp_cells.append(c)
		elif k == "blank":
			blank_cells.append(c)
		else:
			misc_cells.append(c)
	var time_cells: Array = course_cells + question_cells
	var other_cells: Array = play_cells + gen_cells + long_cells + imp_cells + misc_cells + blank_cells
	var free_time: Array = []
	for s in ZONE_TIME_SLOTS:
		if not pinned.has(s):
			free_time.append(s)
	var free_other: Array = []
	for s in ZONE_OTHER_SLOTS:
		if not pinned.has(s):
			free_other.append(s)
	var assign := {}
	# 时间类=稳定优先：已在时间槽的课表/考题原位保持（课表周驻留语义——同 seed 下逐日逐位不变），
	# 未在位的新格（周一首发/考试日新增考题）按槽序填空位，溢出接其他槽尾
	var free_time_set := {}
	for s in free_time:
		free_time_set[int(s)] = true
	var taken_time := {}
	var rem_time: Array = []
	for c in time_cells:
		var old := int(c.get("idx", -1))
		if free_time_set.has(old) and not taken_time.has(old):
			taken_time[old] = true
			assign[old] = c
		else:
			rem_time.append(c)
	var ti := 0
	var oi := 0
	for c in rem_time:
		while ti < free_time.size() and taken_time.has(int(free_time[ti])):
			ti += 1
		if ti < free_time.size():
			assign[int(free_time[ti])] = c
			ti += 1
		else:
			assign[int(free_other[oi])] = c
			oi += 1
	# 其他类=分组重排（软内容本就日重摇）：玩耍→一般→长期→冲动→空白 按槽序相连，溢出接时间槽尾
	for c in other_cells:
		if oi < free_other.size():
			assign[int(free_other[oi])] = c
			oi += 1
		else:
			while ti < free_time.size() and taken_time.has(int(free_time[ti])):
				ti += 1
			assign[int(free_time[ti])] = c
			ti += 1
	var move_map := {}
	for i in range(25):
		if pinned.has(i):
			move_map[i] = i
			continue
		var cell: Dictionary = assign[i]
		move_map[int(cell.get("idx", i))] = i
		state.board[i] = cell
	for i in range(25):
		var c2: Dictionary = state.board[i]
		c2.idx = i
		c2.r = i / 5
		c2.c = i % 5
	# 引用重映射（随格移动；lockedCells 键钉住不动免映射）
	var src: Dictionary = state.get("cardSource") if state.get("cardSource") is Dictionary else {}
	if not src.is_empty():
		var new_src := {}
		for k in src:
			var ki := int(k)
			new_src[int(move_map.get(ki, ki))] = src[k]
		state.cardSource = new_src
	for ni in range(note_start, (state.roundNotes as Array).size()):
		var n: Dictionary = state.roundNotes[ni]
		if n.has("cellIdx"):
			n.cellIdx = int(move_map.get(int(n.cellIdx), int(n.cellIdx)))
	for e in events:
		var ed: Dictionary = e
		if ed.has("idx"):
			ed.idx = int(move_map.get(int(ed.idx), int(ed.idx)))
		if ed.has("cellIdx"):
			ed.cellIdx = int(move_map.get(int(ed.cellIdx), int(ed.cellIdx)))


func spin_extra_board(state: Dictionary, rng: Callable, keep_interest := false) -> void:
	var order: Array = shuffle(range(25), rng)
	var course_n: float = 0.0
	for i in range(25):
		if state.board[i].kind == "course":
			course_n += 1.0
	var k2 := 0
	for k in range(25):
		var idx: int = order[k]
		var cell: Dictionary = state.board[idx]
		if cell.kind == "course" or (keep_interest and cell.kind == "interest"):
			continue # 课表周驻留，兴趣课当天加转不动
		if cell.kind == "blank":
			continue # 批 2：空白格驻留（吸收卡附着其上；日间重分布由 _blank_repass 专管——加转不碰空白/惯性卡）
		if cell.kind == "behavior" and cell.get("behavior") != null and not str(cell.behavior.uid).begins_with("s"):
			continue # 玩家池行为驻留（布局成果）
		var kind := v2_pick_behavior_class(state, rng)
		if kind == "play":
			cell.kind = "play"
			cell.bclass = "rand"
			cell.content = play_weight_pick(rng)
			cell.behavior = null
		else:
			cell.kind = "behavior"
			cell.bclass = kind
			var bid := v2_pick_behavior_id(state, kind, rng)
			cell.behavior = {"uid": "s%d" % int(state.nextUid), "id": bid, "tier": 1.0}
			state.nextUid = float(state.nextUid) + 1.0
		cell.replacedBy = null
		cell.absorb = null # 批 2：日摇重摇格清吸收（昨日惯性卡不留——吸收=当日轮次，§15.4）


# ============ V12 批 2：放置系统盘面件（§15.1/§15.2/§15.4——状态格/空白/惯性卡/冲动盲盒/日级反应） ============

## 状态格（§15.2.3 零 rng 映射）：昨日快照→今日状态，固定两角 r0c0/r4c4（判定顺序自上而下取首个命中）
func _state_cell_kind(snap: Dictionary) -> String:
	var mood := float(_or0(snap.get("mood")))
	var stamina := float(_or0(snap.get("stamina")))
	var stress := float(_or0(snap.get("stress")))
	if mood >= 70.0 and stamina >= 60.0:
		return "vigor"
	if stamina < 30.0:
		return "tired"
	if stress > 60.0 and not bool(_or0(snap.get("grace"))): # lostItem「找」次日保底跳过焦虑（平静+）
		return "anxious"
	if bool(_or0(snap.get("unionBond"))):
		return "warm"
	return "calm"


func _state_cell_pass(state: Dictionary) -> void:
	var snap: Dictionary = state.get("prevDaySnap") if state.get("prevDaySnap") is Dictionary else {}
	var kind_id := _state_cell_kind(snap)
	state.stateCellKind = kind_id
	for i in STATE_CELL_IDX:
		var cell: Dictionary = state.board[i]
		cell.kind = "state_cell"
		cell.bclass = null
		cell.content = kind_id
		cell.behavior = null
		cell.absorb = null
		cell.replacedBy = null


## 冲动盲盒（§15.1.2）：weighted rng 抽 1 条；冷却/焦虑率逻辑与周一配比段同源
func _impulse_rate_of(state: Dictionary) -> float:
	var rate := IMPULSE_RATE
	if float(_or0(state.get("impulseStreak"))) >= 2.0:
		rate *= IMPULSE_COOL_MULT
	var snap: Dictionary = state.get("prevDaySnap") if state.get("prevDaySnap") is Dictionary else {}
	if float(_or0(snap.get("stress"))) > 60.0:
		rate += 0.15
	return rate


func _pick_impulse(state: Dictionary, rng: Callable) -> String:
	var total := 0.0
	for k in IMPULSE_POOL:
		total += float(IMPULSE_POOL[k].get("w", 1.0))
	var x := float(rng.call()) * total
	for k in IMPULSE_POOL:
		x -= float(IMPULSE_POOL[k].get("w", 1.0))
		if x <= 0.0:
			return str(k)
	return IMPULSE_POOL.keys()[0]


func _impulse_options_text(imp_id: String) -> String:
	var def: Dictionary = IMPULSE_POOL.get(imp_id, {})
	var parts: Array = []
	var opts: Array = def.get("options", []) if def.get("options") is Array else []
	for o in opts:
		parts.append("%s(%s)" % [str(o.get("label", "")), str(o.get("desc", ""))])
	return " / ".join(parts)


## 周二起日摇核后：空白格重摇（§15.2.1 空白=习惯空间，每天重新分布；课/玩家行为/状态格驻留不碰）
## 昨日 blank 先转软（吸收卡回 cardPool 留池不消失——次日 _absorb_pass 优先落回），再重抽 BLANK_CELLS 格
func _blank_repass(state: Dictionary, rng: Callable) -> void:
	if not (state.get("cardPool") is Array):
		state.cardPool = []
	for i in range(25):
		var cell0: Dictionary = state.board[i]
		if str(cell0.get("kind")) == "blank":
			if cell0.get("absorb") != null:
				state.cardPool.append({"type": "absorb", "habit": str(cell0.absorb.get("habit", "")), "weekly": bool(cell0.absorb.get("weekly"))}) # 卡回池（§15.2.4A：卡不消失）
				state.cardSource.erase(i)
			cell0.kind = "behavior"
			cell0.bclass = "gen"
			cell0.content = null
			cell0.behavior = null
			cell0.absorb = null
			cell0.replacedBy = null
	var cands: Array = []
	for i in range(25):
		var cell: Dictionary = state.board[i]
		var k := str(cell.get("kind"))
		if k == "play" or k == "empty" or (k == "behavior" and cell.get("behavior") != null and str(cell.behavior.uid).begins_with("s")):
			cands.append(i)
	var picks := shuffle(cands, rng).slice(0, int(BLANK_CELLS))
	for i in picks:
		var cell2: Dictionary = state.board[int(i)]
		cell2.kind = "blank"
		cell2.bclass = null
		cell2.content = null
		cell2.behavior = null
		cell2.absorb = null
		cell2.replacedBy = null


## 惯性卡产出+落格（§15.2.4A 产能=吸收；§15.4 分型双轨；§15.1.1 #2 合格位=top-3 邻接关联科 rng 抽 1）
func habit_link_boost(state: Dictionary, bid: String) -> float:
	# §15.2.4C 效果系数联动：佩戴亲和方法最高 Lv ×LINK_BOOST_PER_LV，封顶 LINK_BOOST_CAP
	var mids: Array = HABIT_METHOD_LINK.get(bid, []) if HABIT_METHOD_LINK.has(bid) else []
	var best := 0.0
	for mid in mids:
		if not v2_method_equipped(state, str(mid)):
			continue
		best = maxf(best, method_lv(state, str(mid)))
	if best <= 0.0:
		return 1.0
	return 1.0 + minf(LINK_BOOST_PER_LV * best, LINK_BOOST_CAP)


func _absorb_subject_of(state: Dictionary, bid: String, idx: int) -> String:
	var gain_def: Dictionary = HABIT_ABSORB_GAIN.get(bid, {}) if HABIT_ABSORB_GAIN.has(bid) else {}
	var subs: Array = gain_def.get("subj", []) if gain_def.get("subj") is Array else []
	for n in NEIGHBORS[idx]:
		var c: Dictionary = state.board[n]
		if str(c.get("kind")) == "course" and subs.has(str(c.content)):
			return str(c.content)
	return "通用"


func _absorb_pass(state: Dictionary, rng: Callable, events: Array) -> void:
	var habits: Array = state.get("habits", []) if state.get("habits") is Array else []
	if not state.get("habitWeeklyState") is Dictionary:
		state.habitWeeklyState = {}
	var produced: Array = []
	for bid in habits:
		var lv := int(habit_lv_of(state, str(bid)))
		if lv <= 0:
			continue
		if HABIT_CADENCE_WEEKLY.has(str(bid)):
			# §15.4 周题型：每周起效 Lv 次，随机分布周内+连续 3 天未出保底（§15.1.1 #4）
			var ws: Dictionary = state.habitWeeklyState.get(str(bid), {}) if state.habitWeeklyState.get(str(bid)) is Dictionary else {}
			var made := int(_or0(ws.get("made")))
			var since := int(_or0(ws.get("since")))
			if made >= lv:
				continue
			if since < WEEKLY_HABIT_GRACE and float(rng.call()) >= WEEKLY_HABIT_RATE:
				state.habitWeeklyState[str(bid)] = {"made": float(made), "since": float(since + 1)}
				continue
			state.habitWeeklyState[str(bid)] = {"made": float(made) + 1.0, "since": 0.0}
			produced.append({"type": "absorb", "habit": str(bid), "weekly": true})
		else:
			for n in range(int(HABIT_ABSORB.get(lv, 1))):
				produced.append({"type": "absorb", "habit": str(bid), "weekly": false})
	# 池内遗留卡优先落（空白不足日留池次日先落，卡不消失——§15.2.4A）
	var queue: Array = []
	var keep_pool: Array = []
	var pool: Array = state.get("cardPool") if state.get("cardPool") is Array else []
	for c in pool:
		if str(c.get("type")) == "absorb":
			queue.append(c)
		else:
			keep_pool.append(c)
	for p in produced:
		queue.append(p)
	queue.sort_custom(func(a, b): return bool(a.get("weekly")) and not bool(b.get("weekly"))) # 周题型大卡先落（§15.4）
	var placed: Array = []
	var leftover: Array = []
	for card in queue:
		var bid2 := str(card.get("habit"))
		var gain_def2: Dictionary = HABIT_ABSORB_GAIN.get(bid2, {}) if HABIT_ABSORB_GAIN.has(bid2) else {}
		var subs2: Array = gain_def2.get("subj", []) if gain_def2.get("subj") is Array else []
		var scored: Array = []
		for bi in range(25):
			var cell: Dictionary = state.board[bi]
			if str(cell.get("kind")) != "blank" or cell.get("absorb") != null:
				continue
			var sc := 0.0
			for n2 in NEIGHBORS[bi]:
				var c2: Dictionary = state.board[n2]
				if str(c2.get("kind")) != "course":
					continue
				if subs2.is_empty():
					sc += 0.5
				elif subs2.has(str(c2.content)):
					sc += 1.0
			scored.append({"i": bi, "s": sc})
		if scored.is_empty():
			leftover.append(card)
			continue
		scored.sort_custom(func(a, b):
			if float(a.s) != float(b.s):
				return float(a.s) > float(b.s)
			return int(a.i) < int(b.i))
		var top: Array = scored.slice(0, minf(3, scored.size()))
		var pick_i := int(rng.call() * 1000.0) % top.size() # 合格位 top-3 rng 抽 1（每卡恒消耗 1 次 rng 保确定性）
		var chosen: Dictionary = top[pick_i]
		var idx2 := int(chosen.i)
		var cell3: Dictionary = state.board[idx2]
		var subj := _absorb_subject_of(state, bid2, idx2)
		var h_def: Dictionary = HABITS.get(bid2, {})
		var subj_txt := str(SUBJECTS[subj].name) if SUBJECTS.has(subj) else "通用"
		cell3.absorb = {"habit": bid2, "subj": subj, "weekly": bool(card.get("weekly"))}
		state.cardSource[idx2] = {"type": "absorb", "habit": bid2}
		placed.append({"idx": idx2, "habit": bid2, "subj": subj})
		var link_txt := ""
		var lb := habit_link_boost(state, bid2)
		if lb != 1.0:
			link_txt = "×方法联动%s" % to_fixed(lb, 2)
		state.roundNotes.append({"type": "absorb", "text": "🃏 惯性卡「%s%s」落在空白格（邻接%s）%s" % [str(h_def.get("name", bid2)), "·大卡" if bool(card.get("weekly")) else "", subj_txt, link_txt], "tone": "hobby", "cellIdx": idx2})
		events.append({"type": "absorb", "habit": bid2, "idx": idx2})
	state.cardPool = leftover
	state.cardPool.append_array(keep_pool)
	return


## 冲动盲盒日判定（周二起；喘息日 ×2——「冲动 ×2」批 2 口径=入手率 ×2，登记报告）
func _impulse_pass(state: Dictionary, rng: Callable, events: Array, rate_mult: float = 1.0) -> void:
	if state.impulseChoice != null: # 同日已置（周一配比内联）不重复
		return
	if float(rng.call()) >= _impulse_rate_of(state) * rate_mult:
		state.impulseStreak = 0.0
		return
	state.impulseStreak = _or0(state.get("impulseStreak")) + 1.0
	var cands: Array = []
	for i in range(25):
		var cell: Dictionary = state.board[i]
		var k := str(cell.get("kind"))
		if (k == "play" or k == "behavior") and STATE_CELL_IDX.has(i) == false and cell.get("absorb") == null:
			cands.append(i)
	if cands.is_empty():
		return
	var idx := int(shuffle(cands, rng)[0])
	var imp_id := _pick_impulse(state, rng)
	var cell2: Dictionary = state.board[idx]
	cell2.kind = "impulse"
	cell2.bclass = null
	cell2.content = imp_id
	cell2.behavior = null
	cell2.absorb = null
	cell2.replacedBy = null
	state.impulseChoice = {"evId": imp_id, "chosen": null}
	state.roundNotes.append({"type": "impulse", "text": "⚡ 冲动卡：「%s」——%s（今天不应对=压一天，心情 -1）" % [str(IMPULSE_POOL.get(imp_id, {}).get("name", imp_id)), _impulse_options_text(imp_id)], "tone": "bad", "cellIdx": idx})
	events.append({"type": "impulse", "id": imp_id})


## 日级同线反应（T2.7 零 rng 评估器；DAY_REACTIONS 具名流水行——飘字可反推）
func _day_reactions(state: Dictionary) -> void:
	var state_kind := str(state.get("stateCellKind", ""))
	var absorb_cells: Array = []
	for i in range(25):
		var cell: Dictionary = state.board[i]
		if cell.get("absorb") != null:
			absorb_cells.append({"idx": i, "habit": str(cell.absorb.get("habit", ""))})
	for r in DAY_REACTIONS:
		var cond := str(r.get("cond", ""))
		var parts := cond.split("|")
		var ok := true
		for p0 in parts:
			var p := str(p0)
			if p.begins_with("state:"):
				ok = ok and state_kind == p.substr(6)
			elif p.begins_with("absorb:"):
				var ab := p.substr(7)
				var has := false
				for a in absorb_cells:
					if ab == "any" or str(a.habit) == ab:
						has = true
						break
				ok = ok and has
			elif p.begins_with("adj:"):
				var adj := p.substr(4)
				var hit := false
				for a2 in absorb_cells:
					var cell2: Dictionary = state.board[int(a2.idx)]
					for n in NEIGHBORS[int(a2.idx)]:
						var c2: Dictionary = state.board[n]
						if str(c2.get("kind")) != "course":
							continue
						if adj == "course" or str(c2.content) == adj or (adj == "self" and str(c2.content) == "self"):
							hit = true
							break
					if hit:
						break
				ok = ok and hit
			if not ok:
				break
		if ok:
			state.roundNotes.append({"type": "reaction", "text": str(r.get("text", "")), "tone": str(r.get("tone", "info"))})


## V15 D4-B：定向落位——每周 1 次，抽卡后可指定该卡下次落盘的目标格（可跳过=零操作零 rng；
## 指定在 land_behaviors 落位前插一次玩家指定；验收口径=指定成功率 100%）
func set_aim_place(state: Dictionary, uid, idx: int) -> Dictionary:
	if bool(state.get("aimPlaceUsedWeek", false)):
		return {"ok": false, "error": "本周的定向落位已经用过（每周 1 次）"}
	if bool(state.get("settled", false)):
		return {"ok": false, "error": "本回合已结算"}
	if idx < 0 or idx >= 25:
		return {"ok": false, "error": "格位不存在"}
	var c: Dictionary = state.board[idx]
	var k := str(c.get("kind"))
	if not ((k == "behavior" or k == "empty") and c.get("behavior") == null):
		return {"ok": false, "error": "目标格不是空的行为格"}
	var found := false
	for card in pool_of(state):
		if str(card.get("uid")) == str(uid):
			found = true
			break
	if not found:
		return {"ok": false, "error": "池里没有这张卡"}
	state.aimPlace = {"uid": str(uid), "idx": float(idx)}
	return {"ok": true, "applied": "定向落位已指定——该卡下次落盘将落在所选格（每周 1 次）"}


## 惯性卡改位（§15.2.4A 可改位 ≤3/天，可选不动=零操作）
func move_absorb_card(state: Dictionary, from_idx: int, to_idx: int) -> Dictionary:
	if int(_or0(state.get("absorbMovesThisDay"))) >= ABSORB_MOVES_PER_DAY:
		return {"ok": false, "error": "今天的改位次数已用完（≤3 次/天）"}
	if from_idx == to_idx:
		return {"ok": false, "error": "目标格与原格相同"}
	var cf: Dictionary = state.board[from_idx] if from_idx >= 0 and from_idx < 25 else {}
	if cf.is_empty() or cf.get("absorb") == null:
		return {"ok": false, "error": "起点不是惯性卡格"}
	var ct: Dictionary = state.board[to_idx] if to_idx >= 0 and to_idx < 25 else {}
	if ct.is_empty() or str(ct.get("kind")) != "blank" or ct.get("absorb") != null:
		return {"ok": false, "error": "目标必须是空白格（无吸收）"}
	ct.absorb = cf.absorb
	cf.absorb = null
	var src: Dictionary = state.get("cardSource") if state.get("cardSource") is Dictionary else {}
	if src.has(from_idx):
		src[to_idx] = src[from_idx]
		src.erase(from_idx)
	state.cardSource = src
	state.absorbMovesThisDay = _or0(state.get("absorbMovesThisDay")) + 1.0
	var a: Dictionary = ct.absorb
	var h_def: Dictionary = HABITS.get(str(a.get("habit", "")), {})
	state.roundNotes.append({"type": "absorb", "text": "🃏 改位：「%s」移到新空白格（今天第 %s/2 次）" % [str(h_def.get("name", "")), str(int(state.absorbMovesThisDay))], "tone": "info", "cellIdx": int(to_idx)})
	return {"ok": true}


## 冲动应对（§15.1.2 选一；fx 天结落账 apply_daily 冲动段；未应对=压一天）
func apply_impulse(state: Dictionary, opt_idx: int) -> Dictionary:
	var ic: Dictionary = state.get("impulseChoice") if state.get("impulseChoice") is Dictionary else {}
	if ic.is_empty():
		return {"ok": false, "error": "今天没有待应对的冲动卡"}
	var imp_id := str(ic.get("evId", ""))
	var def: Dictionary = IMPULSE_POOL.get(imp_id, {})
	var opts: Array = def.get("options", []) if def.get("options") is Array else []
	if opt_idx < 0 or opt_idx >= opts.size():
		return {"ok": false, "error": "没有这个选项"}
	var opt: Dictionary = opts[opt_idx]
	ic.chosen = float(opt_idx)
	state.impulseChoice = ic
	state.impulseFx = {"id": imp_id, "opt": opt_idx, "fx": opt.get("fx", {})}
	state.roundNotes.append({"type": "impulse", "text": "⚡ 冲动应对：「%s」→ %s（%s）" % [str(def.get("name", imp_id)), str(opt.get("label", "")), str(opt.get("desc", ""))], "tone": "info"})
	return {"ok": true, "fx": opt.get("fx", {})}


# ============ 日常结算描述 ============
func describe_course_list(state: Dictionary, cell_idx: int, filter_fn: Callable = Callable()) -> Dictionary:
	var counts := {}
	for n in NEIGHBORS[cell_idx]:
		var c: Dictionary = state.board[n]
		if c.kind != "course":
			continue
		if filter_fn.is_valid() and not filter_fn.call(c.content):
			continue
		counts[c.content] = _or0(counts.get(c.content)) + 1.0
	var parts: Array = []
	for k in counts:
		parts.append("%s×%s" % [str(COURSES[k].name), str(counts[k])])
	return {"counts": counts, "text": "、".join(parts)}


func describe_daily_behavior(state: Dictionary, b: Dictionary) -> Dictionary:
	var r := _describe_daily_behavior_inner(state, b)
	if not r.is_empty():
		r.type = "behavior"
	return r


func _describe_daily_behavior_inner(state: Dictionary, b: Dictionary) -> Dictionary:
	var idx = b.get("placedAt")
	if idx == null:
		return {}
	var bid: String = b.id
	var def: Dictionary = BEHAVIORS.get(bid, {})
	var t: float = _or(b.get("tier"), 1.0)
	var exp_course := func(c): return c == "chinese" or c == "math" or c == "english"
	var any_exp_course := func(c): return exp_course.call(c) or c == "self"
	if bid == "listen":
		var a := describe_course_list(state, idx, any_exp_course)
		return {"text": "👂 认真听讲·F → 邻接 %s：每格经验等效 +%s；心情 -0.5" % [a.text, to_fixed(0.3 * t, 1)] if a.text else "👂 认真听讲·F → 未邻接课时（无经验加成）；心情 -0.5", "tone": "gain" if a.text else "info"}
	if bid == "homework":
		var a := describe_course_list(state, idx, exp_course)
		return {"text": "✍️ 按时作业·F → 邻接 %s：经验 +%s/格" % [a.text, str(t)] if a.text else "✍️ 按时作业·F → 未邻接语/数/英课时（无经验加成）", "tone": "gain" if a.text else "info"}
	if bid == "handup":
		var a := describe_course_list(state, idx, func(c): return c == "math")
		var n: float = _or0(a.counts.get("math"))
		return {"text": "🙋 举手发言·F → 邻接数学课×%s：思考 +%s；压力 +0.5" % [str(int(n)), str(t * n)] if n else "🙋 举手发言·F → 未邻接数学课：无思考加成；压力 +0.5", "tone": "gain" if n else "info"}
	if bid == "sleep":
		return {"text": "🌙 早睡早起 → 全局：体力 +1，压力 -1，效率 +1", "tone": "gain"}
	if bid == "roughhouse":
		var a := describe_course_list(state, idx, exp_course)
		var pe := describe_course_list(state, idx, func(c): return c == "pe")
		var pe_n: float = _or0(pe.counts.get("pe"))
		return {"text": "💥 课间打闹 → %s；心情 +2，体力 -1，脑力 -1%s" % ["邻接 %s：经验 -1/格" % a.text if a.text else "未邻接语/数/英课时", ("；邻体育课×%s 额外心情 +%s" % [str(int(pe_n)), str(int(pe_n))]) if pe_n else ""], "tone": "bad"}
	if bid == "daydream":
		var a := describe_course_list(state, idx, any_exp_course)
		return {"text": "🌫️ 走神发呆 → %s；脑力 -1" % ("邻接 %s：每格经验等效 -0.5" % a.text if a.text else "未邻接课时（无经验惩罚）"), "tone": "bad"}
	if bid == "chatBeh":
		return {"text": "🗣️ 闲聊 → 全局：心情 +1", "tone": "info"}
	if bid == "notes":
		var a := describe_course_list(state, idx, any_exp_course)
		return {"text": "📝 整理笔记·F → 邻接 %s：每格经验等效 +%s；脑力 +0.5" % [a.text, to_fixed(0.25 * t, 2)] if a.text else "📝 整理笔记·F → 未邻接课时（无经验加成）；脑力 +0.5", "tone": "gain" if a.text else "info"}
	if bid == "morning":
		var a := describe_course_list(state, idx, func(c): return c == "chinese" or c == "english")
		return {"text": "☀️ 晨读·F → 邻接 %s：每格经验等效 +%s；心情 -0.3" % [a.text, to_fixed(0.2 * t, 1)] if a.text else "☀️ 晨读·F → 未邻接语文/英语课（无经验加成）；心情 -0.3", "tone": "gain" if a.text else "info"}
	return {"text": "%s %s·F" % [str(def.get("icon", "")), str(def.get("name", ""))], "tone": "gain" if def.get("positive") else "bad"}

# ============ 日常结算（纯函数） ============
func compute_daily(state: Dictionary, share: float = 1.0, record_playback: bool = false) -> Dictionary:
	## V12 日循环：share=天结摊派系数（(1/weekDays)×WEEK_SCALE≈0.38；默认 1.0=周公式全量，兼容悬停预览/V11 语义）。
	## 守恒原则（§7.2）：乘区系数（邻接/方法 mult/习惯 expAll/事件倍率）数值不动；经验/flat/状态/思考/积分按 share 摊派。
	## share==1.0 时输出与 V11 周公式逐位相等（D3 铁证的「单周」侧）。
	var st: Dictionary = state.stats
	var pers := get_personalities(state)
	var pers_ids: Array = []
	for p in pers:
		pers_ids.append(p.id)
	var power := 1.15 if pers_ids.has("talent") else 1.0
	var exp_all_fam_mult: float = 1.03 if (state.get("familyItems") if state.get("familyItems") is Array else []).has("librarytrip") else 1.0 # B37：周末图书馆 全课时经验+3%/周
	var eff_eff: float = (st.efficiency + (10.0 if state.energyRounds > 0 else 0.0)) * (0.95 if state.negativeHabits.has("nightOwl") else 1.0)
	# B37 §C3：书桌角/学习角家规——情境一致与权威型教养的效率加成
	if (state.get("familyItems") if state.get("familyItems") is Array else []).has("deskcorner"):
		eff_eff *= 1.05
	if (state.get("familyItems") if state.get("familyItems") is Array else []).has("rulecorner"):
		eff_eff *= 1.04
	var pers_exp_mod := (1.05 if pers_ids.has("balanced") else 1.0) * (0.95 if pers_ids.has("sunny") else 1.0)
	var habits_on := get_active_habits(state)
	var habit_fx := habit_fx_of(state)
	# 周事件
	var ev: Dictionary = state.weekEvent if state.weekEvent is Dictionary else {}
	var ev_id = ev.get("id") if not ev.is_empty() else null
	var week_math_mult := 1.3 if ev_id == "quiz" else (1.15 if ev_id == "contestEv" else 1.0)
	var sp_event_mod := 0.9 if ev_id == "phone" else 1.0
	# V10.2 周事件倍率（sprint 经验 ×1.1 / library 语文 ×1.1 / selfCheck 自习 ×1.15）+ sars 停课 ×0.8
	var v102_exp_mult := 1.1 if ev_id == "sprint" else 1.0
	var v102_chinese_mult := 1.1 if ev_id == "library" else 1.0
	var v102_self_mult := 1.15 if ev_id == "selfCheck" else 1.0
	var sars_mult := 0.8 if _or0(state.get("sarsWeeks")) > 0.0 else 1.0
	# 负面 debuff：脑雾
	var brain_fog := 0.7 if st.brain < 30.0 else 1.0
	var eq_lvs := {}
	for id in state.get("equippedMethods", []):
		var lv := 1.0
		for m in state.methods:
			if m.id == id:
				lv = _or(m.get("lv"), 1.0)
				break
		eq_lvs[id] = lv
	var sch_bonus: Dictionary = state.schoolBonus if state.schoolBonus is Dictionary else {}
	var rfx: Dictionary = state.get("recipeFx") if state.get("recipeFx") is Dictionary else {} # B37：配方当周 fx（settle_round 评估写入）
	var fam_items: Array = state.get("familyItems") if state.get("familyItems") is Array else [] # B37：家庭物品（课时乘区+全局段共用）
	var cornell_base := 1.05 if eq_lvs.has("cornell") else 1.0
	var lv_ebing_pre: float = _or(eq_lvs.get("ebbinghaus"), 0.0)
	var ebing_exp_base := (1.0 + 0.01 + 0.01 * lv_ebing_pre) if lv_ebing_pre else 1.0
	var exp_mod: float = (st.brain / 50.0) * (eff_eff / 50.0) * pers_exp_mod * brain_fog * _or(habit_fx.get("brainMult"), 1.0) * cornell_base * ebing_exp_base * _or(sch_bonus.get("expMult"), 1.0) * exp_all_fam_mult
	if _or0(rfx.get("expAllPct")) != 0.0: # B37：配方 expAllPct（R11/R29/R36 全课时经验+%）
		exp_mod *= 1.0 + _or0(rfx.get("expAllPct"))
	var subj_exp_mult = sch_bonus.get("subjectExp") if sch_bonus.get("subjectExp") is Dictionary else null
	# 疲惫：行为等效 ×0.7
	var tired := (1.0 if _or0(state.get("eyedropUsed")) > 0.0 else (0.7 if st.stamina < 30.0 else 1.0)) # B37：eyedrop 清除疲惫（当周免疫）
	var spring: float = 0.9 if state.get("springTripActive") else 1.0
	# 双轨：佩戴（邻接/全局倍率） vs 已解锁（盘外小加成）
	var un_eq := {}
	for m in state.methods:
		un_eq[m.id] = m.lv
	# B37/V12：方法效果查表化（METHOD_EFFECT 显式 5 值）+ 三态生效档 method_rate（H4：佩戴 1.0/备用 0.4/未拥有 0）
	# + 9 科差异矩阵 _msm（A4：效果尺寸科目倍率）。Lv1-3 数值逐位冻结（E2）。
	var _me := func(id: String, key: String, lv: float) -> float:
		var tab: Dictionary = METHOD_EFFECT.get(id, {})
		var vals: Array = tab.get(key, [])
		var i: int = clampi(int(lv) - 1, 0, vals.size() - 1)
		return float(vals[i]) if i >= 0 else 0.0
	var _msm := func(id: String, course: String) -> float:
		var row: Dictionary = METHOD_SUBJECT_MULT.get(id, {})
		return float(row.get(course, 1.0))
	var _rate := func(id: String) -> float:
		if v2_method_equipped(state, id):
			return 1.0
		return METHOD_BENCH_RATE if un_eq.has(id) else 0.0
	# 主线乘区统一构造：mult 类 = 1+(val-1)×rate×msm×power（cornell 例外不乘 power，单独构造）；flat/think 类 = val×rate×msm×power
	var _mk_mult := func(id: String, key: String, course: String) -> float:
		var lv: float = method_lv(state, id)
		if lv <= 0.0:
			return 1.0
		return 1.0 + (_me.call(id, key, lv) - 1.0) * _rate.call(id) * _msm.call(id, course) * power
	var _mk_flat := func(id: String, key: String, course: String) -> float:
		var lv: float = method_lv(state, id)
		if lv <= 0.0:
			return 0.0
		return _me.call(id, key, lv) * _rate.call(id) * _msm.call(id, course) * power
	var lv_kewai: float = _or(un_eq.get("kewai"), 0.0)
	var lv_mind: float = _or(un_eq.get("mindmap"), 0.0)
	var lv_feyn: float = _or(un_eq.get("feynman"), 0.0)
	var kewai_mult_cn: float = _mk_mult.call("kewai", "langMult", "chinese")
	var kewai_mult_en: float = _mk_mult.call("kewai", "langMult", "english")
	var kewai_mult: float = minf(kewai_mult_cn, kewai_mult_en)  # 展示用近似（实际逐科目乘）
	var cuo_mult: float = _mk_mult.call("cuotiben", "selfMult", "")
	var mind_think: float = _mk_flat.call("mindmap", "mathThink", "math")
	var mind_flat: float = _mk_flat.call("mindmap", "mathFlat", "math")
	var polya_think: float = _mk_flat.call("polya", "adjThink", "math")
	var pomo_mult: float = _mk_mult.call("pomodoro", "adjMult", "")  # 通用值（自习格/展示）；课时循环内逐科目乘矩阵
	var contest_mult: float = _mk_mult.call("contest", "mathMult", "math")
	var morning_mult: float = _mk_mult.call("morning", "chineseMult", "chinese")
	var morning_think: float = _mk_flat.call("morning", "chineseThink", "chinese")
	var feyn_adj_think: float = _mk_flat.call("feynman", "adjThink", "")  # 课时循环内逐科目乘矩阵
	var zhuiwen_think: float = _mk_flat.call("zhuiwen", "listenThink", "")  # 听课邻接（循环内逐科目乘矩阵）
	var jiaocha_mult: float = _mk_mult.call("jiaocha", "hwAdjMult", "")    # 作业邻接（循环内逐科目乘矩阵）
	var zijie_mult: float = _mk_mult.call("zijiejeshi", "hwAdjMult", "")  # 作业邻接（循环内逐科目乘矩阵）
	var shuang_mult: float = _mk_mult.call("shuangchong", "spaceMult", "") # 空间科课时（循环内逐科目乘矩阵）
	var gongdian_mult: float = _mk_mult.call("gongdian", "itemMult", "")  # 条目科课时（循环内逐科目乘矩阵）
	var ziceshi_mult: float = _mk_mult.call("ziceshi", "selfMult", "")    # 自习格（不挂科，矩阵=1.0）
	var mubiao_mult: float = _mk_mult.call("mubiao", "workMult", "")      # 自习/作业（不挂科）
	var kewai_base := 1.05 if un_eq.has("kewai") else 1.0
	var contest_base := 1.08 if un_eq.has("contest") else 1.0
	var mind_think_base := 1.10 if un_eq.has("mindmap") else 1.0
	var morning_base := 1.05 if un_eq.has("morning") else 1.0
	var feyn_think_base := 1.08 if un_eq.has("feynman") else 1.0
	var ebing_sp_base := 1.10 if un_eq.has("ebbinghaus") else 1.0
	var cornell_mult_base := method_lv(state, "cornell")  # cornell 不乘 power（原式 1+0.05+0.01*lv 无 talent 放大）
	var cornell_mult: float = (1.0 + (method_effect_val("cornell", "allMult", maxf(1.0, cornell_mult_base)) - 1.0) * method_rate_of(state, "cornell")) if cornell_mult_base else 1.0  # 课时循环内逐科目乘矩阵
	var bag_fx := bag_effects(state)
	var d_logic := 0.0
	var d_exp := {}
	for s in SUBJECT_IDS:
		d_exp[s] = 0.0
	var d_stat := {"stamina": 0.0, "brain": 0.0, "mood": 0.0, "stress": 0.0, "efficiency": 0.0}
	var d_think := 0.0
	var sp_bonus := 0.0
	var combo_kewai := false
	var combo_math := false
	var lines: Array = []
	for note in state.get("roundNotes", []):
		lines.append({"type": _or(note.get("type"), "info"), "value": note.get("value"), "subject": note.get("subject"), "cellIdx": note.get("cellIdx"), "text": note.get("text"), "tone": _or(note.get("tone"), "info")})

	# V10.2 任务统计（负向落位 / 全邻接 / 英语邻接 / 玩耍格数）
	var neg_placed_count := 0.0
	var pos_neighbor_count := 0.0
	var eng_adj_count := 0.0
	var play_cells := 0.0
	var placed: Array = []
	var by_cell := {}
	for idx in v2_behavior_cells(state):
		var cell: Dictionary = state.board[idx]
		var b = cell.get("behavior")
		if b == null:
			continue
		var inst: Dictionary = {"uid": b.uid, "id": b.id, "tier": _or(b.get("tier"), 1.0), "placedAt": idx}
		placed.append(inst)
		by_cell[idx] = inst
		var bdef: Dictionary = BEHAVIORS.get(b.id, {})
		if bdef.get("positive"):
			for n in NEIGHBORS[idx]:
				if state.board[n].kind == "course":
					pos_neighbor_count += 1.0
					break
		else:
			neg_placed_count += 1.0
	var cell_info := {}
	var day_steps := {}
	var stat_edges: Array = []
	# 同一来源合并目标；一张卡可有正、负两种效果，分两拍显示。
	var record_edge := func(source: int, target: int, effect: String, delta: float) -> void:
		if is_zero_approx(delta):
			return
		var positive := delta > 0.0
		var key := source * 2 + (0 if positive else 1)
		if not day_steps.has(key):
			var def: Dictionary = BEHAVIORS[by_cell[source].id]
			day_steps[key] = {"kind": "behavior", "idx": source, "name": def.name, "icon": def.icon, "positive": positive, "statOnly": true, "targets": []}
		var tag := "思考" if effect == "thinking" else ("心情" if effect == "mood" else "知识")
		if effect == "knowledge":
			day_steps[key].statOnly = false
		day_steps[key].targets.append({"idx": target, "effect": effect, "tag": ("+" if positive else "−") + tag, "positive": positive})
	# V14 v2：方法出盘——佩戴中的方法即全局生效（原四角槽邻接判定废除）
	var has_method_at := func(_idx: int, id: String) -> bool:
		return v2_method_equipped(state, id)
	# 任务统计
	var math_boost_tiles := 0.0
	var lang_acc_tiles := 0.0
	var exclaim_count := 0.0
	var math_think_gain := 0.0
	var morning_placed := 0.0
	var adj_positive_count := func(idx: int) -> int:
		var n := 0
		for i in NEIGHBORS[idx]:
			var b = by_cell.get(i)
			if b != null and BEHAVIORS.get(b.id, {}).get("positive"):
				n += 1
		return n
	var adj_lang_acc := func(idx: int) -> bool:
		for i in NEIGHBORS[idx]:
			var b = by_cell.get(i)
			if b != null and b.id == "morning":
				return true
			var c: Dictionary = state.board[i]
			if c.kind == "play" and c.content == "reading":
				return true
		return false

	# 当前学段在修科目
	var active_subjects: Array = []
	for s in schedule_of(state):
		if SUBJECT_IDS.has(s):
			active_subjects.append(s)
	var agg := {"self": {"tiles": 0.0, "expBy": {}, "cuotibenTiles": 0.0, "pomoTiles": 0.0, "habitMult": 1.0}, "pe": {"tiles": 0.0, "roughBonus": 0.0}, "meeting": {"tiles": 0.0}}
	for s in active_subjects:
		agg.self.expBy[s] = 0.0
	var beh_tags := func(idx: int, filter_fn: Callable) -> Array:
		var out: Array = []
		for n in NEIGHBORS[idx]:
			var b = by_cell.get(n)
			if b == null:
				continue
			if filter_fn.is_valid() and not filter_fn.call(b):
				continue
			if b.id == "listen":
				out.append("👂+" + to_fixed(0.3 * float(b.tier), 1))
			elif b.id == "notes":
				out.append("📝+" + to_fixed(0.25 * float(b.tier), 2))
			elif b.id == "morning":
				out.append("☀️+" + to_fixed(0.2 * float(b.tier), 1))
			elif b.id == "homework":
				out.append("✍️+" + str(b.tier))
			elif b.id == "daydream":
				out.append("🌫️-0.5")
			elif b.id == "roughhouse":
				out.append("💥-1")
			elif b.id == "handup":
				out.append("🙋思考+" + str(b.tier))
		return out

	for idx in v2_course_cells(state):
		var cell: Dictionary = state.board[idx]
		if cell.kind != "course":
			continue
		var course: String = cell.content
		if course == "pe":
			agg.pe.tiles += 1.0
			d_stat.stamina += 2.0
			d_stat.stress -= 1.0
			var rough := 0
			for n in NEIGHBORS[idx]:
				var b = by_cell.get(n)
				if b != null and b.id == "roughhouse":
					d_stat.mood += 1.0
					agg.pe.roughBonus += 1.0
					rough += 1
					if record_playback:
						stat_edges.append([n, idx, "mood", 1.0])
			cell_info[idx] = {
				"title": "⚽ 体育课：体力 +2，压力 -1",
				"text": ("邻接：%s → 打闹额外心情 +%s" % ["、".join(beh_tags.call(idx, func(b): return b.id == "roughhouse")), str(rough)]) if rough else "邻接课间打闹可额外心情 +1/格",
				"tone": "stat", "type": "course", "subject": "pe", "value": 0.0, "cellIdx": idx,
			}
		elif course == "self":
			agg.self.tiles += 1.0
			var self_base := float(COURSES.self.base)
			var mult := 1.0
			var has_cuo: bool = method_lv(state, "cuotiben") > 0.0   # B37：备用也按 40% 档生效（rate 已并入 cuo_mult）
			var has_pomo: bool = method_lv(state, "pomodoro") > 0.0
			var self_edges: Array = []
			for n in NEIGHBORS[idx]:
				var b = by_cell.get(n)
				if b == null:
					continue
				var prev_mult := mult
				if b.id == "listen":
					mult += 0.3 * float(b.tier)
				elif b.id == "notes":
					mult += 0.25 * float(b.tier)
				elif b.id == "eveningReview":
					mult += 0.15 * float(b.tier)   # B37：睡前复盘（邻接自习/课时加点）
				elif b.id == "preview":
					mult += 0.2 * float(b.tier)    # B37：课前预习（自习格同吃铺垫）
				elif b.id == "daydream":
					mult -= 0.5
				if record_playback and mult != prev_mult:
					self_edges.append([n, mult - prev_mult])
			var raw_mult := mult
			mult = max(0.0, mult)
			var m_mult := 1.0
			var m_parts_zi := false
			if has_cuo and cuo_mult != 1.0:
				m_mult *= cuo_mult
				agg.self.cuotibenTiles += 1.0
			if has_pomo and pomo_mult != 1.0:
				m_mult *= pomo_mult
				agg.self.pomoTiles += 1.0
			if _or0(rfx.get("selfMultAdd")) != 0.0: # B37：配方 selfMultAdd（R02/R06/R16/R20/R26）
				m_mult *= 1.0 + _or0(rfx.get("selfMultAdd"))
				m_parts_zi = true
			if ziceshi_mult != 1.0:   # B37：自我测试——自习检索
				m_mult *= ziceshi_mult
				m_parts_zi = true
			if mubiao_mult != 1.0:    # B37：目标拆解——自习任务化
				m_mult *= mubiao_mult
			if _or0(bag_fx.nightSelf) > 0.0:   # B37：护眼台灯——照度拉起警觉（邻接自习 +5%）
				m_mult *= 1.0 + _or0(bag_fx.nightSelf)
				m_parts_zi = true
			if fam_items.has("quietroom"):  # B37：安静的里屋——自习经验 +5%
				m_mult *= 1.05
				m_parts_zi = true
			var b_mult := float(habit_fx.expAll) * float(habit_fx.selfMult)
			agg.self.habitMult = b_mult
			var per := 0.0
			for s in active_subjects:
				var gain := self_base * mult * tired * exp_mod * m_mult * b_mult * spring * v102_exp_mult * v102_self_mult * sars_mult
				d_exp[s] += gain
				agg.self.expBy[s] = _or0(agg.self.expBy.get(s)) + gain
				per = gain
			if not self_edges.is_empty() and not active_subjects.is_empty() and not [self_base, tired, exp_mod, m_mult, b_mult, spring, v102_exp_mult, v102_self_mult, sars_mult, share].has(0.0):
				for edge in self_edges:
					record_edge.call(int(edge[0]), idx, "knowledge", mult - maxf(0.0, raw_mult - float(edge[1])))
			if per >= 1.0:
				exclaim_count += 1.0
			var tags: Array = beh_tags.call(idx, func(b): return b.id == "listen" or b.id == "notes" or b.id == "daydream")
			var m_parts: Array = []
			if has_cuo and cuo_mult != 1.0:
				m_parts.append("📕错题本×" + to_fixed(cuo_mult, 2))
			if has_pomo and pomo_mult != 1.0:
				m_parts.append("⏱️番茄钟×" + to_fixed(pomo_mult, 2))
			if m_parts_zi:
				m_parts.append("🎯自我测试×" + to_fixed(ziceshi_mult, 2))
			if mubiao_mult != 1.0:
				m_parts.append("🪜目标拆解×" + to_fixed(mubiao_mult, 2))
			var m_txt := "、".join(m_parts)
			cell_info[idx] = {
				"title": "📝 自习课：在修科目各 +%s" % fmt_i(per),
				"text": "邻接：%s%s%s → 等效 ×%s" % ["、".join(tags) if not tags.is_empty() else "无", ("、" + m_txt) if m_txt else "", ("、习惯 ×%s" % to_fixed(b_mult, 2)) if b_mult != 1.0 else "", to_fixed(mult, 2)],
				"tone": "gain", "type": "course", "subject": "self", "value": r1(per), "cellIdx": idx,
			}
		elif course == "meeting":
			agg.meeting.tiles += 1.0
			d_stat.mood += 1.0
			d_stat.stress -= 1.0
			cell_info[idx] = {
				"title": "🧑‍🏫 班会课：心情 +1，压力 -1",
				"text": "每格：心情 +1，压力 -1",
				"tone": "stat", "type": "course", "subject": "meeting", "value": 0.0, "cellIdx": idx,
			}
		else:
			if not COURSES.has(course) or not SUBJECT_IDS.has(course):
				continue
			var def: Dictionary = COURSES[course]
			var base := float(def.base)
			if not agg.has(course):
				agg[course] = {"tiles": 0.0, "base": 0.0, "rawBase": 0.0, "exp": 0.0, "methodParts": [], "habitMult": 1.0}
			var a: Dictionary = agg[course]
			a.tiles += 1.0
			a.base += base
			var mult := 1.0
			var flat := 0.0
			var hw_adj := false    # B37：邻接按时作业（jiaocha/zijiejeshi 挂点）
			var listen_adj := false  # B37：邻接认真听讲（zhuiwen 挂点）
			var course_edges: Array = []
			for n in NEIGHBORS[idx]:
				var b = by_cell.get(n)
				if b == null:
					continue
				var prev_mult := mult
				var prev_flat := flat
				if b.id == "listen":
					mult += 0.3 * float(b.tier)
					listen_adj = true
				elif b.id == "notes":
					mult += 0.25 * float(b.tier)
				elif b.id == "eveningReview":
					mult += 0.15 * float(b.tier)   # B37：睡前复盘（邻接自习/课时加点）
				elif b.id == "preview":
					mult += 0.2 * float(b.tier)    # B37：课前预习（铺垫效应）
				elif b.id == "homework":
					flat += float(b.tier)
					hw_adj = true
				elif b.id == "daydream":
					mult -= 0.5 * (1.0 - minf(_or0(bag_fx.noiseShield), 0.5)) # B37：白噪音磁带机——负面惩罚减半
				elif b.id == "roughhouse":
					flat -= 1.0 * (1.0 - minf(_or0(bag_fx.noiseShield), 0.5))
				elif b.id == "morning" and (course == "chinese" or course == "english"):
					mult += 0.2 * float(b.tier)
				elif b.id == "handup" and course == "math":
					d_think += float(b.tier) * mind_think_base
					math_think_gain += float(b.tier)
					if record_playback:
						stat_edges.append([n, idx, "thinking", float(b.tier) * mind_think_base])
				if record_playback and (mult != prev_mult or flat != prev_flat):
					course_edges.append([n, mult - prev_mult, flat - prev_flat])
			var raw_mult := mult
			mult = max(0.0, mult)
			var method_mult := 1.0
			var m_parts: Array = []
			if course == "chinese" or course == "english":
				var kx: float = kewai_mult_cn if course == "chinese" else kewai_mult_en  # B37：分科矩阵（语文/英语行倍率不同）
				if course == "english" and _or0(bag_fx.kewaiRepeat) > 0.0 and v2_method_equipped(state, "kewai"):
					kx += _or0(bag_fx.kewaiRepeat) # B37：复读机——间隔重复佩戴时英语课再 +3%
				if kx != 1.0:
					method_mult *= kx
					m_parts.append("课外阅读×" + to_fixed(kx, 2))
					combo_kewai = true
			if course == "math":
				if contest_mult != 1.0:
					method_mult *= contest_mult
					m_parts.append("竞赛训练×" + to_fixed(contest_mult, 2))
					combo_math = true
			if course == "chinese":
				if morning_mult != 1.0:
					method_mult *= morning_mult
					m_parts.append("晨读计划×" + to_fixed(morning_mult, 2))
			var pomo_m: float = _mk_mult.call("pomodoro", "adjMult", course)  # B37：逐科矩阵（P04 番茄钟行）
			if _or0(bag_fx.pomodoroAux) > 0.0 and v2_method_equipped(state, "pomodoro"):
				pomo_m += _or0(bag_fx.pomodoroAux) # B37：厨房计时器——番茄实体化 +0.02
			if has_method_at.call(idx, "pomodoro") and pomo_m != 1.0:
				method_mult *= pomo_m
				m_parts.append("番茄钟×" + to_fixed(pomo_m, 2))
			var cornell_m: float = 1.0 + (method_effect_val("cornell", "allMult", maxf(1.0, cornell_mult_base)) - 1.0) * method_rate_of(state, "cornell") * method_subj_mult("cornell", course) if cornell_mult_base else 1.0
			if has_method_at.call(idx, "cornell") and cornell_m != 1.0:
				method_mult *= cornell_m
				m_parts.append("康奈尔×" + to_fixed(cornell_m, 2))
			if has_method_at.call(idx, "feynman") and feyn_adj_think != 0.0:
				d_think += feyn_adj_think * _msm.call("feynman", course)  # B37：费曼思考挂点（逐科矩阵）
			if course == "math" and has_method_at.call(idx, "polya") and polya_think > 0.0:
				d_think += polya_think
			# —— B37 新方法主线乘区 ——
			var _eb: Dictionary = rfx.get("expBy") if rfx.get("expBy") is Dictionary else {}
			if _eb.has(course) and _or0(_eb.get(course)) != 0.0: # B37：配方 expBy（R04/R15/R19/R21/R22/R25 逐科目+%）
				var ebv: float = _or0(_eb.get(course))
				method_mult *= 1.0 + ebv
				m_parts.append("🔥配方×" + to_fixed(1.0 + ebv, 2))
			if hw_adj and _or0(rfx.get("hwAdjPct")) != 0.0: # B37：配方 hwAdjPct（R07 两课各+4%）
				method_mult *= 1.0 + _or0(rfx.get("hwAdjPct"))
				m_parts.append("🔥配方×" + to_fixed(1.0 + _or0(rfx.get("hwAdjPct")), 2))
			var _ct: Dictionary = rfx.get("courseThink") if rfx.get("courseThink") is Dictionary else {}
			if course == "math" and _or0(_ct.get("math")) != 0.0: # B37：配方 courseThink（R03 画图解题）
				d_think += _or0(_ct.get("math"))
			# —— B37 §C3 家庭物品课时乘区 ——
			if course == "chinese" and fam_items.has("magazine"):
				method_mult *= 1.06 # 杂志订阅：语文课 ×1.06/周
			if course in ["politics", "history", "geography"] and fam_items.has("grandpaBooks"):
				method_mult *= 1.03 # 旧百科：政史地经验 +3%
			if fam_items.has("cousinTutor") and course == SUBJECT_IDS[int(state.round) % SUBJECT_IDS.size()]:
				method_mult *= 1.10 # 大学生家教：单科经验 +10%/周（按周轮转科，零 rng）
			if hw_adj and jiaocha_mult != 1.0:
				method_mult *= jiaocha_mult * _msm.call("jiaocha", course)
				m_parts.append("🔀交叉学习×" + to_fixed(jiaocha_mult * _msm.call("jiaocha", course), 2))
			if hw_adj and zijie_mult != 1.0:
				method_mult *= zijie_mult * _msm.call("zijiejeshi", course)
				m_parts.append("💬自我解释×" + to_fixed(zijie_mult * _msm.call("zijiejeshi", course), 2))
			if listen_adj and zhuiwen_think > 0.0:
				d_think += zhuiwen_think * _msm.call("zhuiwen", course)
			if METHOD_SUBJ_GROUP.space.has(course) and shuang_mult != 1.0:
				method_mult *= shuang_mult * _msm.call("shuangchong", course)
				m_parts.append("🖼️双重编码×" + to_fixed(shuang_mult * _msm.call("shuangchong", course), 2))
			if METHOD_SUBJ_GROUP.item.has(course) and gongdian_mult != 1.0:
				method_mult *= gongdian_mult * _msm.call("gongdian", course)
				m_parts.append("🏛️记忆宫殿×" + to_fixed(gongdian_mult * _msm.call("gongdian", course), 2))
			var method_flat := 0.0
			if course == "math" and has_method_at.call(idx, "mindmap") and mind_flat > 0.0:
				method_flat += mind_flat
				m_parts.append("思维导图+" + to_fixed(mind_flat, 1))
			var habit_mult := float(habit_fx.expAll)
			if course == "math":
				habit_mult *= float(habit_fx.expCore) * float(habit_fx.expMath)
			else:
				habit_mult *= float(habit_fx.expCore)
			if course == "chinese" or course == "english":
				habit_mult *= float(habit_fx.expLang)
			a.habitMult = habit_mult
			for p in m_parts:
				if not a.methodParts.has(p):
					a.methodParts.append(p)
			var tile_base: float = max(0.0, base * mult * tired + flat + method_flat)
			a.rawBase += tile_base
			# 周事件数学 ×1.3；盘外小加成
			var base_mod := 1.0
			if course == "math":
				base_mod *= contest_base * week_math_mult
			if course == "chinese" or course == "english":
				base_mod *= kewai_base
			if course == "chinese":
				base_mod *= morning_base
			var subj_mult: float = float(subj_exp_mult.get(course)) if (subj_exp_mult is Dictionary and subj_exp_mult.get(course)) else 1.0
			# V10.2：siblingShare（哥哥的旧教辅，一世）语/数 ×1.05
			var sibling_mult := 1.05 if (state.get("eraFlags") is Array and state.eraFlags.has("sibling") and (course == "chinese" or course == "math")) else 1.0
			var gain: float = tile_base * exp_mod * base_mod * method_mult * habit_mult * spring * subj_mult * v102_exp_mult * (v102_chinese_mult if course == "chinese" else 1.0) * sibling_mult * sars_mult
			d_exp[course] += gain
			a.exp += gain
			if not course_edges.is_empty() and not [exp_mod, base_mod, method_mult, habit_mult, spring, subj_mult, v102_exp_mult, sibling_mult, sars_mult, share].has(0.0) and (course != "chinese" or v102_chinese_mult != 0.0):
				# 仅判断去掉这一项是否改变课时基础；不把整课产出归给单张卡。
				for edge in course_edges:
					var without := maxf(0.0, base * maxf(0.0, raw_mult - float(edge[1])) * tired + (flat - float(edge[2])) + method_flat)
					record_edge.call(int(edge[0]), idx, "knowledge", tile_base - without)
			if course == "math" and adj_positive_count.call(idx) >= 2:
				math_boost_tiles += 1.0
			if (course == "chinese" or course == "english") and adj_lang_acc.call(idx):
				lang_acc_tiles += 1.0
			if course == "english" and adj_positive_count.call(idx) >= 1:
				eng_adj_count += 1.0
			if gain >= 1.0:
				exclaim_count += 1.0
			var tags: Array = beh_tags.call(idx, func(b): return b.id == "listen" or b.id == "notes" or b.id == "homework" or b.id == "daydream" or b.id == "roughhouse" or (b.id == "morning" and (course == "chinese" or course == "english")) or (b.id == "handup" and course == "math"))
			cell_info[idx] = {
				"title": "%s %s：%s经验 +%s" % [str(def.icon), str(def.name), str(SUBJECTS[course].name), fmt_i(gain)],
				"text": "邻接：%s → 基础 %s × 等效 %s%s%s" % ["、".join(tags) if not tags.is_empty() else "无", str(base), to_fixed(tile_base / base if base else 1.0, 2), ("，方法 " + " ".join(m_parts)) if not m_parts.is_empty() else "", ("，习惯 ×" + to_fixed(habit_mult, 2)) if habit_mult != 1.0 else ""],
				"tone": "gain" if gain > 0 else "info", "type": "course", "subject": course, "value": r1(gain), "cellIdx": idx,
			}

	# 玩耍 / 被替换的玩耍格
	var play_counts := {}
	for idx in range(25):
		var cell: Dictionary = state.board[idx]
		if cell.kind != "play":
			continue
		var c: String = cell.content
		play_counts[c] = _or0(play_counts.get(c)) + 1.0
		play_cells += 1.0
		if c == "play":
			d_stat.mood += 1.0
		elif c == "chat":
			d_stat.mood += 0.5
			d_stat.efficiency -= 0.5
		elif c == "reading":
			d_exp.chinese += 1.0 * exp_mod
			d_stat.brain += 0.5
		elif c == "sports":
			d_stat.stamina += 1.0
			d_stat.efficiency += 1.0
			d_stat.stress -= 0.5
		elif c == "grind":
			d_exp.math += 1.0 * exp_mod
			d_exp.english += 1.0 * exp_mod
			d_stat.stress += 0.5
		elif c == "hobbyact":
			d_stat.mood += 2.0
			d_think += 0.5
			sp_bonus += 0.3
		var pdef: Dictionary = PLAY_SYMBOLS[c]
		if record_playback and not is_zero_approx(exp_mod * share) and c in ["reading", "grind"]:
			var label := "语文知识" if c == "reading" else "数学、英语知识"
			day_steps[idx * 2] = {"kind": "course", "idx": idx, "label": "%s → %s" % [str(pdef.name), label], "tone": "gain"}
		var src := ""
		var rep = cell.get("replacedBy")
		if rep is String and rep.begins_with("item:"):
			var it: Dictionary = ITEMS.get(rep.substr(5), {})
			if not it.is_empty():
				src = "（由「%s」替换而来）" % str(it.name)
		elif rep is String and rep.begins_with("hobby:"):
			var hb: Dictionary = HOBBIES.get(rep.substr(6), {})
			if not hb.is_empty():
				src = "（由爱好「%s」转化）" % str(hb.name)
		cell_info[idx] = {
			"title": "%s %s%s" % [str(pdef.icon), str(pdef.name), src],
			"text": str(pdef.desc) + ((" → 当前属性下约 +%s/格" % to_fixed(r1(exp_mod), 2)) if (c == "reading" or c == "grind") else ""),
			"tone": "info" if (c == "daze" or c == "chat") else ("stat" if c == "play" else "gain"),
			"type": "course", "subject": null, "value": 0.0, "cellIdx": idx,
		}

	# 行为全局副作用
	for b in placed:
		if b.id == "morning":
			morning_placed += 1.0
		if b.id == "listen":
			d_stat.mood -= 0.5
		elif b.id == "notes":
			d_stat.brain += 0.5
		elif b.id == "morning":
			d_stat.mood -= 0.3
		elif b.id == "handup":
			d_stat.stress += 0.5
		elif b.id == "sleep":
			d_stat.stamina += 1.0 + _or0(bag_fx.sleepBoost) + (1.0 if _or0(state.get("milkUsed")) > 0.0 else 0.0) # B37：alarmclock 睡眠锚点 +0.5/格；milk 睡眠仪式 +1/格
			d_stat.stress -= 1.0
			d_stat.efficiency += 1.0
		elif b.id == "roughhouse":
			d_stat.mood += 2.0
			d_stat.stamina -= 1.0
			d_stat.brain -= 1.0
		elif b.id == "daydream":
			d_stat.brain -= 1.0
		elif b.id == "chatBeh":
			d_stat.mood += 1.0
		elif b.id == "eveningReview":
			d_stat.mood -= 0.3 # B37：睡前复盘占用睡眠时间的小代价（B1）
		elif b.id == "preview":
			pass # B37：课前预习无副作用（B2）

	# 已觉醒爱好（回合末效果）
	var hobbies: Array = state.get("hobbies", [])
	if hobbies.has("reading"):
		d_stat.brain += 0.5
		d_think += 1.0
	if hobbies.has("sports"):
		d_stat.stamina += 0.5
		d_stat.stress -= 0.5
	if hobbies.has("grind"):
		d_exp.math += 0.5 * exp_mod
		d_exp.english += 0.5 * exp_mod
		d_stat.brain -= 0.3
	if hobbies.has("hobby"):
		d_stat.mood += 1.0
		d_think += 0.5

	# 学习方法：全局属性/思考部分（B37：查表+三态 rate；基础小加成段保留原判定）
	if method_lv(state, "cornell") > 0.0:
		d_stat.brain += _me.call("cornell", "brainUp", method_lv(state, "cornell")) * _rate.call("cornell")
	if method_lv(state, "pomodoro") > 0.0:
		d_stat.stress -= _me.call("pomodoro", "stressCut", method_lv(state, "pomodoro")) * _rate.call("pomodoro")
	if un_eq.has("pomodoro"):
		d_stat.stress -= 1.0
	if method_lv(state, "contest") > 0.0:
		d_stat.stress += 1.0 * _rate.call("contest")
	if method_lv(state, "mindmap") > 0.0:
		d_think += mind_think
	if method_lv(state, "morning") > 0.0:
		d_think += morning_think
		d_stat.mood += 0.3 * _rate.call("morning")
	d_think += _or0(rfx.get("think")) # B37：配方 think（R01/R08）
	if _or0(rfx.get("thinkPct")) != 0.0: # B37：配方 thinkPct（R10 思考获取+5%）
		d_think *= 1.0 + _or0(rfx.get("thinkPct"))
	d_think *= feyn_think_base * _or(sch_bonus.get("thinkMult"), 1.0)
	for rk in ["brain", "stress", "mood", "efficiency", "stamina"]: # B37：配方属性项（R05/R14/R23/R30/R31/R32…）
		if _or0(rfx.get(rk)) != 0.0:
			d_stat[rk] += _or0(rfx.get(rk))

	# 背包装备每周效果（触出口）
	if bag_fx.perWeek.get("stress"):
		d_stat.stress += float(bag_fx.perWeek.stress)
	if bag_fx.perWeek.get("mood"):
		d_stat.mood += float(bag_fx.perWeek.mood)
	if bag_fx.perWeek.get("brain"):
		d_stat.brain += float(bag_fx.perWeek.brain)
	if bag_fx.perWeek.get("stamina"):
		d_stat.stamina += float(bag_fx.perWeek.stamina)
	if bag_fx.perWeek.get("efficiency"):
		d_stat.efficiency += float(bag_fx.perWeek.efficiency)
	if bag_fx.perWeek.get("logic"):
		d_logic = d_logic + float(bag_fx.perWeek.logic)
	if bag_fx.perWeek.get("hobby"):
		for p in state.bag.placed:
			p.prof = _or0(p.get("prof")) + float(bag_fx.perWeek.hobby)

	# V10.2 R1：家庭/社会物品每周效果
	if fam_items.has("friends"):
		d_stat.mood += 5.0
	if fam_items.has("love"):
		d_stat.mood += 10.0
		d_stat.efficiency -= 5.0
	if fam_items.has("console"):
		d_stat.mood += 10.0
		d_stat.stress -= 5.0
	if fam_items.has("expect"):
		d_stat.stress += 3.0
	if fam_items.has("cram"):
		d_stat.stress += 1.0
	# B37 §C3：家庭/社会新 9 件（真实机制注释物品）
	if fam_items.has("deskcorner"):
		d_stat.mood += 2.0 # 效率+5% 在 eff_eff 段落
	if fam_items.has("eveningtalk"):
		d_stat.stress -= 4.0
		d_stat.mood += 4.0
	if fam_items.has("librarytrip"):
		d_stat.mood += 3.0
	if fam_items.has("rulecorner"):
		d_stat.mood -= 2.0 # 效率+4% 在 eff_eff 段落
	if fam_items.has("grandpaBooks"):
		d_think += 1.0
	if fam_items.has("cousinTutor"):
		d_stat.mood += 2.0 # 单科+10% 在课时乘区（按周轮转科）
	if fam_items.has("magazine"):
		d_think += 0.2

	# 周事件固定效果
	if ev_id == "quiz":
		d_stat.stress += 2.0
	if ev_id == "praise":
		d_stat.mood += 5.0
		d_think += 1.0
	if ev_id == "sick":
		d_stat.stamina -= 5.0
	if ev_id == "parent":
		d_stat.stress += 3.0
	if ev_id == "rebel":
		d_stat.mood -= 2.0
	if ev_id == "cold":
		d_stat.stamina -= 6.0
	if ev_id == "doubt":
		d_think *= 0.5
	if ev_id == "artFest":
		d_stat.mood += 10.0
		sp_bonus += 20.0
	if ev_id == "love":
		d_stat.mood += 10.0
		d_stat.efficiency -= 5.0
	if ev_id == "peExam":
		d_stat.mood += 5.0 if st.stamina >= 60.0 else (-3.0 if st.stamina < 40.0 else 0.0)
	if ev_id == "familyStorm":  # R1 兜底：每世首次损失减半
		var first_fs := not era_once(state, "familyRelief")
		d_stat.stress += 5.0 if first_fs else 10.0
		sp_bonus -= 10.0 if first_fs else 20.0
		if first_fs:
			era_mark(state, "familyRelief")
			state.roundNotes.append({"type": "event", "text": "🛡️ 系统兜底：家庭变故首次损失减半", "tone": "item"})
	if ev_id == "parentsFight":  # R1 兜底：每世首次损失减半
		var first_pf := not era_once(state, "fightRelief")
		d_stat.mood -= 3.0 if first_pf else 6.0
		d_stat.stress += 2.0 if first_pf else 4.0
		if first_pf:
			era_mark(state, "fightRelief")
			state.roundNotes.append({"type": "event", "text": "🛡️ 系统兜底：父母吵架首次损失减半", "tone": "item"})
	# V10.2 A 批周事件
	if ev_id == "buddyHelp":
		sp_bonus += 10.0
		d_stat.mood += 3.0
	if ev_id == "canteen":
		d_stat.mood += 4.0
	if ev_id == "blackout":
		d_think += 2.0
		d_stat.stress += 2.0
	if ev_id == "rankSwing":
		d_stat.mood += 5.0 if state.get("weekEventUp") else -5.0
	if ev_id == "sprint":
		d_stat.stress += 3.0
	if ev_id == "sportsMeet":
		d_stat.mood += 8.0
		d_stat.stamina -= 4.0
	if ev_id == "fluSeason":
		d_stat.stamina -= 4.0
	if ev_id == "newYear":
		d_stat.mood += 10.0
		d_stat.stress -= 5.0
	if ev_id == "contestSign":
		d_think += 2.0
		d_stat.stress += 3.0
		state.counters.contestEvents = _or0(state.counters.get("contestEvents")) + 1.0
	if ev_id == "morningRun":
		d_stat.stamina += 5.0
		d_stat.stress -= 2.0
	if ev_id == "boardNews":
		d_stat.mood += 5.0
		sp_bonus += 8.0
	if ev_id == "rainDay":
		d_stat.mood -= 3.0
	# V10.2 B 批年代事件（sarsWeeks=2 已在 spin_daily_board 落定处赋值，此处只管心情）
	if ev_id == "gradMem":
		d_stat.mood += 10.0 # V12 R12-3 关系弧终拍
	if ev_id == "olympicBid":
		d_stat.mood += 10.0
	if ev_id == "qqChat":
		d_stat.mood += 6.0
	if ev_id == "jayAlbum":
		d_stat.mood += 8.0
	if ev_id == "yaoNba":
		d_stat.stamina += 1.0
		d_stat.mood += 3.0
	if ev_id == "superGirl":
		d_stat.mood += 8.0
	if ev_id == "phs":
		d_stat.mood += 3.0
		sp_bonus += 10.0
	if ev_id == "sars":
		d_stat.mood += 5.0
	if ev_id == "netBan":
		d_stat.stress += 4.0
		sp_bonus -= 10.0
	# V10.2 C 批同学事件
	if ev_id == "noteLend":
		d_stat.mood += 3.0
		sp_bonus += 5.0
	if ev_id == "dutyTogether":
		d_stat.mood += 5.0
		d_stat.stamina -= 3.0
	if ev_id == "paperNote":
		d_stat.mood += 4.0
		d_stat.stress -= 2.0
	if ev_id == "teased":
		d_stat.mood -= 3.0
	if ev_id == "birthday":
		d_stat.mood += 6.0
		sp_bonus -= 10.0
	# R4：同学点缀个性化演出（名池确定性选取：round 轮转，零 rng）
	if ev_id == "noteLend" or ev_id == "dutyTogether" or ev_id == "paperNote" or ev_id == "teased" or ev_id == "birthday":
		var mate_name: String = str(CLASSMATE_NAMES[int(state.round + ev_id.length()) % CLASSMATE_NAMES.size()])
		var mate_lines := {
			"noteLend": "%s 借走了你的笔记，还回来时夹了张字条：「下次小测帮我占座！」" % mate_name,
			"dutyTogether": "和 %s 一起值日，扫完地两人蹲在走廊看了会儿云" % mate_name,
			"paperNote": "上课给 %s 传纸条，被老师截获当众念了出来" % mate_name,
			"teased": "同学们起哄你和 %s，全班都在拍桌子" % mate_name,
			"birthday": "%s 过生日，大家凑份子买了礼物" % mate_name,
		}
		state.roundNotes.append({"type": "event", "text": "👤 " + str(mate_lines[ev_id]), "tone": "item"})
	# V10.2 D 批家庭事件
	if ev_id == "reportGood":
		sp_bonus += 20.0
		d_stat.mood += 5.0
		grant_family_item(state, "friends", [])
	if ev_id == "reportBad":
		d_stat.stress += 8.0
		sp_event_mod = min(sp_event_mod, 0.9)
	if ev_id == "houseTalk":
		grant_family_item(state, "house", [])  # 学区房话题：获得「名校学区房」通道（一世一次）
	if ev_id == "newYearMoney":
		sp_bonus += 30.0
		grant_family_item(state, "money", [])
	if ev_id == "tutorOffer":
		grant_family_item(state, "tutor", [])
	if ev_id == "consoleGift":
		grant_family_item(state, "console", [])
	if ev_id == "expectTalk":
		grant_family_item(state, "expect", [])

	# V12 批 2 §15.2.3 状态格 fx（守恒注记同源：量级≈每周 ±1-2% 总经验；邻接权重=两角邻接课格数/课时格总数——邻接语义保留）
	var sc_kind := str(state.get("stateCellKind", ""))
	var sc_adj_n := 0.0
	for si in STATE_CELL_IDX:
		for n in NEIGHBORS[si]:
			if str(state.board[n].get("kind")) == "course":
				sc_adj_n += 1.0
	var sc_course_total := float(v2_course_cells(state).size())
	var sc_mult := 1.0
	if sc_course_total > 0.0 and sc_kind == "vigor":
		sc_mult = 1.0 + 0.05 * sc_adj_n / sc_course_total
	elif sc_course_total > 0.0 and sc_kind == "tired":
		sc_mult = 1.0 - 0.05 * sc_adj_n / sc_course_total
	if sc_mult != 1.0:
		for s3 in SUBJECT_IDS:
			d_exp[s3] = r1(float(d_exp[s3]) * sc_mult)
		var sc_icon := "✨" if sc_kind == "vigor" else "😴"
		lines.append({"type": "state", "text": "%s 状态格·%s：课时经验 ×%s（邻接 %s 课格）" % [sc_icon, str(STATE_CELL_MAP.get(sc_kind, {}).get("name", sc_kind)), to_fixed(sc_mult, 3), str(int(sc_adj_n))], "tone": "gain" if sc_mult > 1.0 else "bad"})
	if sc_kind == "warm":
		d_stat.mood += 1.0 # §15.2.3 暖：心情 +1（天结）
		lines.append({"type": "state", "text": "😊 状态格·暖：有人惦记你（心情 +1）", "tone": "hobby"})
	# V12 批 2 §15.2.4D 惯性卡吸收产出：基值×邻接加成×联动乘区（周题型 ×WEEKLY_HABIT_DEPTH）；share 摊派同构（D3 覆盖）
	var absorb_lines: Array = []
	for i in range(25):
		var cell_a: Dictionary = state.board[i]
		var ab = cell_a.get("absorb")
		if ab == null:
			continue
		var bid_a := str(ab.get("habit", ""))
		var gdef: Dictionary = HABIT_ABSORB_GAIN.get(bid_a, {}) if HABIT_ABSORB_GAIN.has(bid_a) else {}
		if gdef.is_empty():
			continue
		var adj_n := 0.0
		var subs_a: Array = gdef.get("subj", []) if gdef.get("subj") is Array else []
		for n in NEIGHBORS[i]:
			var c: Dictionary = state.board[n]
			if str(c.get("kind")) != "course":
				continue
			if subs_a.is_empty() or subs_a.has(str(c.content)):
				adj_n += 1.0
		var adj_mult := 1.0 + HABIT_ABSORB_ADJ * adj_n
		var lb := habit_link_boost(state, bid_a)
		var weekly_mult := WEEKLY_HABIT_DEPTH if bool(ab.get("weekly")) else 1.0
		var base_exp := float(gdef.get("exp", 0.0))
		var h_name := str(HABITS.get(bid_a, {}).get("name", bid_a))
		var subj_a := str(ab.get("subj", "通用"))
		if base_exp > 0.0:
			var per := r1(base_exp * adj_mult * lb * weekly_mult)
			var subj_txt := ""
			if subj_a == "通用" or not SUBJECTS.has(subj_a):
				var any_subs: Array = active_subjects.duplicate() if (active_subjects is Array and not active_subjects.is_empty()) else SUBJECT_IDS.duplicate()
				for s5 in any_subs:
					d_exp[s5] = r1(float(d_exp[s5]) + per / float(any_subs.size()))
				subj_txt = "全科"
			else:
				d_exp[subj_a] = r1(float(d_exp[subj_a]) + per)
				subj_txt = str(SUBJECTS[subj_a].name)
			absorb_lines.append({"text": "🃏 吸收：%s·%s → %s 经验 +%s" % [h_name, subj_txt, subj_txt, fmt_i(per)], "detail": "基值%s × 邻接%s × 联动%s%s" % [to_fixed(base_exp, 1), to_fixed(adj_mult, 2), to_fixed(lb, 2), " × 大卡%s" % to_fixed(WEEKLY_HABIT_DEPTH, 1) if weekly_mult != 1.0 else ""]})
		var stats_fx: Dictionary = gdef.get("stats", {}) if gdef.get("stats") is Dictionary else {}
		for k in stats_fx:
			if d_stat.has(k):
				d_stat[k] += float(stats_fx[k]) * weekly_mult
		if gdef.get("think"):
			d_think += float(gdef.think) * weekly_mult
	for l2 in absorb_lines:
		lines.append({"type": "absorb", "text": str(l2.get("text", "")), "detail": str(l2.get("detail", "")), "tone": "hobby"})
	# V12 批 2 §15.1.2 冲动应对 fx 落账（当日乘区/flat；逐格语义简化为全科后处理——量级同源，登记报告）
	var ifx_all = state.get("impulseFx")
	var ifx: Dictionary = (ifx_all.get("fx", {}) if ifx_all is Dictionary and ifx_all.get("fx") is Dictionary else {})
	if not ifx.is_empty():
		if ifx.get("mood"):
			d_stat.mood += float(ifx.mood)
		if ifx.get("stamina"):
			d_stat.stamina += float(ifx.stamina)
		if ifx.get("stress"):
			d_stat.stress += float(ifx.stress)
		if ifx.get("think"):
			d_think += float(ifx.think)
		if ifx.get("sp"):
			sp_bonus += float(ifx.sp)
		if float(_or0(ifx.get("effPct"))) != 0.0:
			for s6 in SUBJECT_IDS:
				d_exp[s6] = r1(float(d_exp[s6]) * (1.0 + float(ifx.effPct)))
		if float(_or0(ifx.get("selfPct"))) != 0.0:
			for s7 in SUBJECT_IDS:
				d_exp[s7] = r1(float(d_exp[s7]) * (1.0 + float(ifx.selfPct)))
		if float(_or0(ifx.get("chineseMult"))) != 0.0:
			d_exp["chinese"] = r1(float(d_exp.get("chinese", 0.0)) * float(ifx.chineseMult))
		lines.append({"type": "impulse", "text": "⚡ 冲动应对效果落账（%s）" % str(ifx.keys()), "tone": "info"})
	# 习惯：全局属性/思考部分
	d_stat.stamina += float(habit_fx.stamina)
	d_stat.stress += float(habit_fx.stress)
	d_stat.mood += float(habit_fx.mood)
	d_stat.efficiency += float(habit_fx.efficiency)
	d_stat.brain += float(habit_fx.brain)
	d_think += float(habit_fx.think)

	# 性格
	if pers_ids.has("nerd"):
		d_stat.mood -= 0.5
	if pers_ids.has("sunny"):
		d_stat.stress -= 1.0
		d_stat.mood += 1.0
	if pers_ids.has("arts"):
		d_think += 0.3
		d_exp.chinese *= 1.08
	if pers_ids.has("doer"):
		d_stat.stamina += 0.5
		d_stat.efficiency += 1.0
	if pers_ids.has("nerd"):
		d_think *= 1.15

	# 登记项修复组5（§5.1-A 数学单科供给份额，守恒形式）：数学经验 ×MATH_SUPPLY_SHARE、其余科目按因子
	# f=(T−M×W)/(T−M) 缩回——当日经验总量逐位不变（顶层后处理：覆盖课时/自习/行为邻接/吸收全部来源；
	# 天结摊派与周公式两侧同变换，D3 天周恒等式/一世 WEEK_SCALE 总量锚不受影响）
	if MATH_SUPPLY_SHARE != 1.0:
		var m_raw: float = float(d_exp.get("math", 0.0))
		var t_raw := 0.0
		for s9 in SUBJECT_IDS:
			t_raw += float(d_exp.get(s9, 0.0))
		var rest_raw := t_raw - m_raw
		if m_raw > 0.0 and rest_raw > 0.0:
			var f_back: float = (t_raw - m_raw * MATH_SUPPLY_SHARE) / rest_raw
			if f_back < 0.0:
				f_back = 0.0
			for s10 in SUBJECT_IDS:
				if s10 != "math":
					d_exp[s10] = float(d_exp[s10]) * f_back
			d_exp["math"] = m_raw * MATH_SUPPLY_SHARE

	# 日志（学科课时汇总）
	for cid in active_subjects:
		var a: Dictionary = agg.get(cid, {})
		if a.is_empty() or a.tiles == 0.0:
			continue
		var beh_factor := float(a.rawBase) / float(a.base) if float(a.base) else 1.0
		var parts: Array = ["行为等效 ×" + to_fixed(beh_factor, 2), "属性 ×" + to_fixed(exp_mod, 2)]
		if not a.methodParts.is_empty():
			parts.append("方法 " + " ".join(a.methodParts))
		if float(a.habitMult) != 1.0:
			parts.append("习惯 ×" + to_fixed(a.habitMult, 2))
		if spring != 1.0:
			parts.append("春游 ×" + to_fixed(spring, 2))
		# V14 T1：主行只露整数收益；乘区链收进 detail（点开详看）
		lines.append({"type": "course", "subject": cid, "value": r1(a.exp), "text": "%s %s×%s：%s经验 +%s" % [str(COURSES[cid].icon), str(COURSES[cid].name), str(int(a.tiles)), str(SUBJECTS[cid].name), fmt_i(a.exp)], "detail": "，".join(parts), "tone": "gain"})
	var self_agg: Dictionary = agg.self
	if self_agg.tiles > 0.0:
		var parts: Array = ["属性 ×" + to_fixed(exp_mod, 2)]
		if self_agg.cuotibenTiles > 0.0:
			parts.append("错题本邻接 ×%s（%s 格）" % [to_fixed(cuo_mult, 2), str(int(self_agg.cuotibenTiles))])
		if self_agg.pomoTiles > 0.0:
			parts.append("番茄钟邻接 ×%s（%s 格）" % [to_fixed(pomo_mult, 2), str(int(self_agg.pomoTiles))])
		if float(self_agg.habitMult) != 1.0:
			parts.append("习惯 ×" + to_fixed(self_agg.habitMult, 2))
		if spring != 1.0:
			parts.append("春游 ×" + to_fixed(spring, 2))
		var by_txt_parts: Array = []
		var by_sum := 0.0
		for sid in active_subjects:
			by_txt_parts.append("%s +%s" % [str(SUBJECTS[sid].name), fmt_i(self_agg.expBy.get(sid, 0.0))])
			by_sum += r1(self_agg.expBy.get(sid, 0.0))
		# V14 T1：主行整数；乘区链收 detail
		lines.append({"type": "course", "subject": "self", "value": r1(by_sum), "text": "📝 自习课×%s：%s" % [str(int(self_agg.tiles)), "、".join(by_txt_parts)], "detail": "，".join(parts), "tone": "gain"})
	var meeting_agg: Dictionary = agg.meeting
	if meeting_agg.tiles > 0.0:
		lines.append({"type": "course", "subject": "meeting", "value": 0.0, "text": "🧑‍🏫 班会课×%s：心情 +%s，压力 -%s" % [str(int(meeting_agg.tiles)), str(int(meeting_agg.tiles)), str(int(meeting_agg.tiles))], "tone": "stat"})
	var pe_agg: Dictionary = agg.pe
	if pe_agg.tiles > 0.0:
		lines.append({"type": "course", "subject": "pe", "value": 0.0, "text": "⚽ 体育课×%s：体力 +%s，压力 -%s%s" % [str(int(pe_agg.tiles)), str(int(pe_agg.tiles) * 2), str(int(pe_agg.tiles)), ("；邻接打闹额外心情 +%s" % str(int(pe_agg.roughBonus))) if pe_agg.roughBonus else ""], "tone": "stat"})
	for pid in play_counts:
		var n := float(play_counts[pid])
		if pid == "play":
			lines.append({"type": "replace", "text": "🎈 课间玩耍×%s：心情 +%s" % [str(int(n)), str(int(n))], "tone": "stat"})
		elif pid == "daze":
			lines.append({"type": "negative", "text": "💭 发呆×%s：占格，无产出" % str(int(n)), "tone": "info"})
		elif pid == "chat":
			lines.append({"type": "negative", "text": "💬 闲聊×%s：心情 +%s，效率 -%s" % [str(int(n)), str(r1(n * 0.5)), str(r1(n * 0.5))], "tone": "bad"})
		elif pid == "reading":
			lines.append({"type": "replace", "text": "📚 阅读课外书×%s：语文经验 +%s，脑力 +%s" % [str(int(n)), fmt_i(n * exp_mod), str(r1(n * 0.5))], "tone": "gain"})
		elif pid == "sports":
			lines.append({"type": "replace", "text": "🏃 体育运动×%s：体力 +%s，效率 +%s，压力 -%s" % [str(int(n)), str(int(n)), str(int(n)), str(r1(n * 0.5))], "tone": "stat"})
		elif pid == "grind":
			lines.append({"type": "replace", "text": "💻 刷题机×%s：数学 +%s、英语 +%s，压力 +%s" % [str(int(n)), fmt_i(n * exp_mod), fmt_i(n * exp_mod), str(r1(n * 0.5))], "tone": "gain"})
		elif pid == "hobbyact":
			lines.append({"type": "replace", "text": "🎨 爱好活动×%s：心情 +%s，思考 +%s，积分 +%s" % [str(int(n)), str(int(n * 2)), str(r1(n * 0.5)), str(r1(n * 0.3))], "tone": "hobby"})
	for b in placed:
		var line := describe_daily_behavior(state, b)
		if not line.is_empty():
			lines.append(line)
	if hobbies.has("reading"):
		lines.append({"type": "habit", "text": "📖 爱好·喜爱阅读：思考 +1，脑力 +0.5", "tone": "hobby"})
	if hobbies.has("sports"):
		lines.append({"type": "habit", "text": "🏃 爱好·喜爱运动：体力 +0.5，压力 -0.5", "tone": "hobby"})
	if hobbies.has("grind"):
		lines.append({"type": "habit", "text": "🧠 爱好·习惯刷题：数学 +%s、英语 +%s，脑力 -0.3" % [fmt_i(0.5 * exp_mod), fmt_i(0.5 * exp_mod)], "tone": "hobby"})
	if hobbies.has("hobby"):
		lines.append({"type": "habit", "text": "🎨 爱好·有爱好：心情 +1，思考 +0.5", "tone": "hobby"})
	for mm in state.get("methods", []):
		var md: Dictionary = METHODS.get(mm.id, {})
		if md.is_empty():
			continue
		var worn: bool = state.get("equippedMethods", []).has(mm.id)
		lines.append({"type": "method", "text": "%s 方法·%s Lv%d%s%s" % [str(md.icon), str(md.name), int(round(float(mm.lv))), ("（佩戴中）：%s" % str(md.desc)) if worn else "（已解锁·未佩戴，仅盘外小加成）", ("（特长生 +10% 已计入）" if power != 1.0 else "")], "tone": "item"})   # V13 修复批 V12：lv float 小数口径统一整数
	for h in habits_on:
		lines.append({"type": "habit", "text": "%s 习惯·%s：%s" % [str(h.icon), str(h.name), str(h.desc)], "tone": "hobby"})
	for p in pers:
		lines.append({"type": "habit", "text": "🎭 性格·%s：%s" % [str(p.name), str(p.desc)], "tone": "hobby"})

	var gains := {}
	for s in SUBJECT_IDS:
		gains[s] = r1(d_exp[s])
	# V12 R12-1：选项化事件乘区 + 住院周（compute_daily 读取本周选择；apply_daily 只管数值类）
	var wc_ev: Dictionary = state.weekEvent if state.weekEvent is Dictionary else {}
	if not wc_ev.is_empty() and wc_ev.get("choices") is Array:
		var chosen_id: String = str(state.weekChoice.get("chosen")) if (state.get("weekChoice") is Dictionary and state.weekChoice.get("chosen")) else str((wc_ev.choices as Array)[0].id)
		var wopt: Dictionary = {}
		for o in wc_ev.choices:
			if str(o.get("id")) == chosen_id:
				wopt = o
				break
		if wopt.is_empty() and not (wc_ev.choices as Array).is_empty():
			wopt = wc_ev.choices[0]
		var wfx: Dictionary = wopt.get("fx") if wopt.get("fx") is Dictionary else {}
		if float(_or0(wfx.get("mathExpMult"))) > 0.0:
			d_exp["math"] = r1(float(d_exp.get("math", 0.0)) * float(wfx.mathExpMult))
		if float(_or0(wfx.get("expAllMult"))) > 0.0:
			for ss in SUBJECT_IDS:
				d_exp[ss] = r1(float(d_exp.get(ss, 0.0)) * float(wfx.expAllMult))
	if state.get("hospitalWeek"): # B21 排查：原 if false 潜伏雷——住院周不生效（现与 web 同构）
		for ss in SUBJECT_IDS:
			d_exp[ss] = r1(float(d_exp.get(ss, 0.0)) * 0.5)
		d_stat.mood -= 10.0
		state.hospitalWeek = false
		state.roundNotes.append({"type": "event", "text": "🏥 住院周：全科经验 ×0.5、心情 -10", "tone": "bad"})
	var total_exp := 0.0
	for s in SUBJECT_IDS:
		total_exp += float(gains[s])
	total_exp = r1(total_exp)
	# B36/V11 M3 日常评价分：周表现折算（公式全用既有 summary 字段；纯函数，apply_daily 入账）
	# V12 日循环：评价分=周级结算物（输入换源 weekAccum，§7.3）——天结（share<1.0）不算不计；
	# share==1.0（周公式全量，V11 语义/悬停对照）保持逐位
	var review_gain := 0.0
	if share >= 1.0:
		review_gain = r1(2.0 + total_exp * 0.04
			+ (1.0 if neg_placed_count == 0 else 0.0)
			+ minf(2.0, float(exclaim_count) * 0.5))
		lines.append({"type": "event", "text": "🎓 日常评价分 +%s（表现折算：基础 2 + 经验产出 + 零负向 +1 + 感叹号加成）" % fmt_i(review_gain), "tone": "gain"})
	var neg_sp_mult := 0.95 if state.negativeHabits.has("chatter") else 1.0
	var sp_gain: float = r1(total_exp * SP_PER_EXP * float(habit_fx.spMult) * neg_sp_mult * sp_event_mod * ebing_sp_base * _or(sch_bonus.get("spMult"), 1.0) * (1.05 if fam_items.has("phone") else 1.0) + sp_bonus)
	var stat_delta := {"stamina": r1(d_stat.stamina), "brain": r1(d_stat.brain), "mood": r1(d_stat.mood), "stress": r1(d_stat.stress), "efficiency": r1(d_stat.efficiency)}
	var thinking_gain := r1(d_think)
	# V12 日循环：天结摊派——量类（经验/SP/状态/思考/逻辑/数学思考）×share；计数类（感叹号/落位数/格数）不摊派；
	# 弱科钩子（月考最弱科→下周该科经验 +5%，§15.5/E9）在摊派后终乘（乘区后一次，语义=「下周该科经验 +5%」）
	if share < 1.0:
		for s2 in SUBJECT_IDS:
			gains[s2] = r1(float(gains[s2]) * share)
		total_exp = r1(total_exp * share)
		sp_gain = r1(sp_gain * share)
		for k2 in stat_delta:
			stat_delta[k2] = r1(float(stat_delta[k2]) * share)
		thinking_gain = r1(thinking_gain * share)
		var weak := str(state.get("weakSubjectTag", ""))
		if weak != "" and int(_or0(state.get("weakSubjectWeek", 0.0))) == int(_or0(state.get("round", 0.0))) and gains.has(weak):
			var weak_before: float = float(gains[weak])
			gains[weak] = r1(weak_before * 1.05)
			total_exp = r1(total_exp + weak_before * 0.05) # 弱科钩子：下周该科经验 +5%（E9；对总量的增量=原值×0.05）

	var day_playback: Array = []
	if record_playback:
		for edge in stat_edges:
			var effect: String = edge[2]
			var raw := d_think if effect == "thinking" else float(d_stat[effect])
			var current := float(state.thinking if effect == "thinking" else state.stats[effect])
			var after := clampf(r1(current + r1(r1(raw) * share)), 0.0, 100.0)
			var without := clampf(r1(current + r1(r1(raw - float(edge[3])) * share)), 0.0, 100.0)
			record_edge.call(int(edge[0]), int(edge[1]), effect, after - without)
		var sources := day_steps.keys()
		sources.sort()
		for key in sources:
			day_playback.append(day_steps[key])

	var week_event_out = null
	if state.weekEvent is Dictionary and not state.weekEvent.is_empty():
		var we: Dictionary = state.weekEvent
		week_event_out = {"id": we.id, "name": we.name, "icon": we.icon, "desc": we.desc, "neg": (true if we.get("neg") else false)}

	return {
		"round": state.round, "weekEvent": week_event_out,
		"weekCourses": (state.get("weekCourses", []) if state.get("weekCourses") is Array else []).duplicate(),
		"gains": gains, "totalExp": total_exp, "spGain": sp_gain, "spBonus": r1(sp_bonus * share), "statDelta": stat_delta, "thinkingGain": thinking_gain, "logicGain": r1(d_logic * share),
		"reviewGain": review_gain,
		"lines": lines, "expMod": r2(exp_mod), "effEff": eff_eff, "spring": spring,
		"habits": habits_on.map(func(h): return h.id), "personalities": pers_ids.duplicate(),
		"playCounts": play_counts, "cellInfo": cell_info, "placedCount": placed.size(),
		"mathThinkGain": r1(math_think_gain * share), "morningPlaced": morning_placed, "exclaimCount": exclaim_count,
		"mathBoostCount": math_boost_tiles, "langAccCount": lang_acc_tiles,
		"negPlacedCount": neg_placed_count, "posNeighborCount": pos_neighbor_count, "engAdjCount": eng_adj_count, "playCells": play_cells,
		"comboOk": combo_kewai and combo_math,
		"dayShare": share, # V12：摊派系数随 summary 走（验收 D3/D7 断言锚）
		"dayPlayback": day_playback,
	}


func apply_daily(state: Dictionary, summary: Dictionary) -> void:
	# V12 R12-1：选项化事件数值类 fx（选项卡玩家选择；sim/parity 恒选 0 双侧同构；乘区类在 compute_daily 消费）
	var wc_ev2: Dictionary = state.weekEvent if state.weekEvent is Dictionary else {}
	if not wc_ev2.is_empty() and wc_ev2.get("choices") is Array:
		var chosen_id3: String = str(state.weekChoice.get("chosen")) if (state.get("weekChoice") is Dictionary and state.weekChoice.get("chosen")) else str((wc_ev2.choices as Array)[0].id)
		var wopt2: Dictionary = {}
		for o in wc_ev2.choices:
			if str(o.get("id")) == chosen_id3:
				wopt2 = o
				break
		if wopt2.is_empty() and not (wc_ev2.choices as Array).is_empty():
			wopt2 = wc_ev2.choices[0]
		var wfx2: Dictionary = wopt2.get("fx") if wopt2.get("fx") is Dictionary else {}
		if float(_or0(wfx2.get("mood"))):
			state.stats.mood = clamp(r1(float(state.stats.mood) + float(wfx2.mood)), 0.0, 100.0)
		if float(_or0(wfx2.get("stress"))):
			state.stats.stress = clamp(r1(float(state.stats.stress) + float(wfx2.stress)), 0.0, 100.0)
		if float(_or0(wfx2.get("stamina"))):
			state.stats.stamina = clamp(r1(float(state.stats.stamina) + float(wfx2.stamina)), 0.0, 100.0)
		if float(_or0(wfx2.get("eff"))):
			state.stats.efficiency = clamp(r1(float(state.stats.efficiency) + float(wfx2.eff)), 0.0, 100.0)
		if float(_or0(wfx2.get("think"))):
			state.thinking = clamp(r1(float(state.thinking) + float(wfx2.think)), 0.0, 100.0)
		if float(_or0(wfx2.get("sp"))):
			state.sp = r1(float(state.sp) + float(wfx2.sp))
		if float(_or0(wfx2.get("classBond"))):
			state.counters.classBond = float(_or0(state.counters.get("classBond"))) + float(wfx2.classBond)

	for s in SUBJECT_IDS:
		var gsum: Dictionary = summary.get("gains") if summary.get("gains") is Dictionary else {}
		state.exp[s] = r1(float(state.exp[s]) + float(_or0(gsum.get(s))))
	state.sp = r1((float(state.sp) + float(summary.spGain)) * float(_or(summary.get("spMultEvent"), 1.0)))
	state.review = r1(float(state.get("review", 0.0)) + float(summary.get("reviewGain", 0.0))) # B36/V11 M3：评价分入账
	state.thinking = clamp(r1(float(state.thinking) + float(summary.thinkingGain)), 0.0, 100.0)
	state.logic = clamp(r1(_or0(state.get("logic")) + _or0(summary.get("logicGain"))), 0.0, 100.0)
	var sd0: Dictionary = summary.get("statDelta") if summary.get("statDelta") is Dictionary else {}
	for k in STAT_KEYS:
		state.stats[k] = clamp(r1(float(state.stats[k]) + float(_or0(sd0.get(k)))), 0.0, 100.0)
	if state.energyRounds > 0:
		state.energyRounds -= 1.0
	state.pendingSpMult = 1.0
	# V10.2 sars：本周已按停课结算，剩余停课周数 -1（放 apply_daily：compute_daily 被悬停预览反复调用）
	if _or0(state.get("sarsWeeks")) > 0.0:
		state.sarsWeeks = _or0(state.get("sarsWeeks")) - 1.0
	# 任务奖励：数学强化（当周数学经验 ×1.15）
	if summary.get("pendingMathMult"):
		state.exp.math = r1(float(state.exp.math) + float(summary.gains.math) * (float(summary.pendingMathMult) - 1.0))
	# V10.2 任务奖励：英语角（当周英语经验 ×1.1）
	if summary.get("pendingEngMult"):
		state.exp.english = r1(float(state.exp.english) + float(summary.gains.english) * (float(summary.pendingEngMult) - 1.0))
	# counters
	var placed_ids: Array = []
	for i in v2_behavior_cells(state):
		var b = state.board[i].get("behavior")
		if b != null:
			placed_ids.append(b.id)
	if placed_ids.has("listen") or placed_ids.has("homework"):
		state.counters.listenHomework = _or0(state.counters.get("listenHomework")) + 1.0
	if placed_ids.has("handup"):
		state.counters.handupPlaced = _or0(state.counters.get("handupPlaced")) + 1.0
	if placed_ids.has("notes"):
		state.counters.notesPlaced = _or0(state.counters.get("notesPlaced")) + 1.0
	if placed_ids.has("homework"):
		state.counters.homeworkPlaced = _or0(state.counters.get("homeworkPlaced")) + 1.0 # B37：A3-N01 交叉学习 unlock 独立计数
	state.counters.mathThink = r1(_or0(state.counters.get("mathThink")) + _or0(summary.get("mathThinkGain")))
	state.counters.morningPlaced = _or0(state.counters.get("morningPlaced")) + _or0(summary.get("morningPlaced"))
	if state.get("equippedMethods", []).has("contest"):
		state.counters.contestEvents = _or0(state.counters.get("contestEvents")) + 1.0
	state.counters.calmStreak = _or0(state.counters.get("calmStreak")) + 1.0 if state.stats.stress <= 50.0 else 0.0
	# B37 B0：新通用族累计——nap=早睡落位（白天小睡节律操作化）；digitalDetox=本周零负向落位（克制周）
	var sleep_n37 := 0
	var neg_n37 := 0
	for i2 in v2_behavior_cells(state):
		var b2 = state.board[i2].get("behavior")
		if b2 == null:
			continue
		if str(b2.id) == "sleep":
			sleep_n37 += 1
		if not (BEHAVIORS.get(str(b2.id), {}).get("positive", false)):
			neg_n37 += 1
	if sleep_n37 > 0:
		state.genericTrack.nap = _or0(state.genericTrack.get("nap")) + float(sleep_n37)
	if neg_n37 == 0:
		state.genericTrack.digitalDetox = _or0(state.genericTrack.get("digitalDetox")) + 1.0
	# B37 H2：三能力成长（行为粒度 grain 1.0/学段保底 5 在 end_stage）——
	# 记忆力：晨读落位/睡前复盘/间隔记忆方法佩戴/规律作息；学习能力：配方达成数/方法论题命中/佩戴轮换
	var mem_gain := 0.0
	if placed_ids.has("morning"):
		mem_gain += 1.0
	if placed_ids.has("eveningReview"):
		mem_gain += 1.0
	if v2_method_equipped(state, "kewai") or v2_method_equipped(state, "gongdian"):
		mem_gain += 0.5
	var lrn_gain := 0.0
	var rh37: Dictionary = state.counters.get("recipeHits") if state.counters.get("recipeHits") is Dictionary else {}
	if not rh37.is_empty():
		lrn_gain += 1.0
	if _or0(state.get("equipSwappedFlag")) > 0.0:
		lrn_gain += 1.0
	state.memory = clamp(r1(_num(state.get("memory")) + mem_gain), 0.0, 100.0)
	state.learning = clamp(r1(_num(state.get("learning")) + lrn_gain), 0.0, 100.0)
	# 通用习惯累计：错题复盘=自习课时格；运动习惯=体育运动玩耍格
	if state.get("weekCourses", []).has("self"):
		state.genericTrack.review = _or0(state.genericTrack.get("review")) + 1.0
	var sports_plays := 0
	for i in range(25):
		var c: Dictionary = state.board[i]
		if c.kind == "play" and c.content == "sports":
			sports_plays += 1
	if sports_plays > 0:
		state.genericTrack.exercise = _or0(state.genericTrack.get("exercise")) + sports_plays
	# 熬夜成瘾：连续 3 周刷题格 ≥2 固化；固化后连续 3 周早睡自愈
	var grind_n := 0
	for i in range(25):
		var c: Dictionary = state.board[i]
		if c.kind == "play" and c.content == "grind":
			grind_n += 1
	var sleep_n := 0
	for i in v2_behavior_cells(state):
		var b = state.board[i].get("behavior")
		if b != null and b.id == "sleep":
			sleep_n += 1
	state.counters.nightStreak = _or0(state.counters.get("nightStreak")) + 1.0 if grind_n >= 2 else 0.0
	state.counters.earlySleepStreak = _or0(state.counters.get("earlySleepStreak")) + 1.0 if sleep_n >= 1 else 0.0
	if not state.negativeHabits.has("nightOwl") and _or0(state.counters.get("nightStreak")) >= 2.0: # B27 平衡批：夜枭固化周数 3→2（负面第 4 通道活性；自愈条件不动）
		state.negativeHabits.append("nightOwl")
		state.counters.nightStreak = 0.0
		state.roundNotes.append({"type": "negative", "text": "💢 负面固化：「熬夜成瘾」——效率 -5%，连续 3 周早睡可自愈", "tone": "bad"})
	elif state.negativeHabits.has("nightOwl") and _or0(state.counters.get("earlySleepStreak")) >= 3.0:
		var nh: Array = []
		for h in state.negativeHabits:
			if h != "nightOwl":
				nh.append(h)
		state.negativeHabits = nh
		state.counters.earlySleepStreak = 0.0
		state.thinking = clamp(r1(float(state.thinking) + 2.0), 0.0, 100.0)
		state.roundNotes.append({"type": "negative", "text": "🌅 连续 3 周早睡：「熬夜成瘾」自愈，转化为思考 +2", "tone": "gain"})
	# 沉迷手机统计：本周未替换的玩耍格过半
	var play_cells: Array = []
	for i in range(25):
		if state.board[i].kind == "play":
			play_cells.append(i)
	var unreplaced := 0
	for i in play_cells:
		if state.board[i].get("replacedBy") == null:
			unreplaced += 1
	if not play_cells.is_empty() and unreplaced >= ceil(float(play_cells.size()) / 2.0):
		state.counters.playHeavyStreak = _or0(state.counters.get("playHeavyStreak")) + 1.0
	else:
		state.counters.playHeavyStreak = 0.0
	# 学习准备度：无负向落位 且 压力≤50 且 心情≥50 → +1
	var has_neg := false
	var landing: Array = state.get("behaviorLanding") if state.get("behaviorLanding") is Array else []
	for idx in landing:
		var b = state.board[idx].get("behavior")
		if b != null and BEHAVIORS.get(b.id, {}).get("positive") == false:
			has_neg = true
			break
	if not has_neg and state.stats.stress <= 50.0 and state.stats.mood >= 50.0 and float(state.prep) < PREP_MAX:
		state.prep = float(state.prep) + 1.0
		summary.prepGain = 1.0
		state.roundNotes.append({"type": "prep", "text": "🎒 学习准备度 +%s（%s/%s）：本周无负向行为、压力≤50、心情≥50" % [str(int(state.prep)), str(int(state.prep)), str(int(PREP_MAX))], "tone": "gain"})

# ============ 考试局 ============
func weighted_subject_pick(weights: Dictionary, rng: Callable):
	var total := 0.0
	for k in SUBJECT_IDS:
		total += max(0.0, _or0(weights.get(k)))
	if total <= 0.0:
		return null
	var x: float = rng.call() * total
	for k in SUBJECT_IDS:
		x -= max(0.0, _or0(weights.get(k)))
		if x <= 0.0:
			return k
	return SUBJECT_IDS[0]


func exam_week_base(round) -> float:
	return 0.5 + 0.1 * (max(1.0, float(round)) - 1.0)


func spin_exam_board(state: Dictionary, rng: Callable, events: Array) -> Array:
	state.board = make_board(state.methods)
	state.roundNotes = []
	var subs: Array = state.examSubjects if state.examSubjects is Array else ["chinese", "math", "english"]
	var weights := {}
	var per_day: Array = state.get("examPerDay") if state.get("examPerDay") is Array else []
	var day_subj := ""
	if not per_day.is_empty() and int(_or0(state.get("round"))) >= 1 and int(_or0(state.get("round"))) <= per_day.size():
		day_subj = str(per_day[int(_or0(state.get("round"))) - 1]) # V12 §15.10.3 连打：Boss 6 天每天换单科权重（数据层）
	if day_subj == "pe":
		# 体育中考 Boss 天（第 6 天）：纯考场不抽题（不计入总分链；体力判定挂 setup_exam_round）
		state.examPeDay = true
		return events
	state.examPeDay = false
	for s in subs:
		if state.exam.full.get(s):
			weights[s] = 0.0
		elif day_subj != "" and s == day_subj:
			weights[s] = 1.0 # 当日单科权重集中，其余趋零（§15.10.3）
		else:
			weights[s] = 0.0 if day_subj != "" else (BOSS_MATH_WEIGHT if s == "math" else 1.0)
	var mock_star: bool = state.get("mockEvent") is Dictionary and state.mockEvent.id == "mockStar"
	var week_base: float = exam_week_base(state.round) * (1.2 if mock_star else 1.0)
	for idx in CENTER_IDX:
		var cell: Dictionary = state.board[idx]
		var subject = weighted_subject_pick(weights, rng)
		if subject == null:
			cell.kind = "empty"
			cell.content = null
			continue
		var types: Array = []
		for q in QUESTION_TYPES:
			if q.subject == subject:
				types.append(q)
		# B37 E2：methodLink 题型权重 ×(1+0.5) if 对应方法佩戴（题型亲和,可反推）
		var qt: Dictionary
		var any_link := false
		var wts := {}
		for t2 in types:
			var ml = t2.get("methodLink")
			var w := 1.0
			if ml != null and str(ml) != "" and v2_method_equipped(state, str(ml)):
				w = 1.0 + METHOD_QUESTION_LINK
				any_link = true
			wts[str(t2.id)] = w
		if any_link:
			var tot2 := 0.0
			for t3 in types:
				tot2 += float(wts[str(t3.id)])
			var x2: float = rng.call() * tot2
			qt = types[0]
			for t4 in types:
				x2 -= float(wts[str(t4.id)])
				if x2 <= 0.0:
					qt = t4
					break
		else:
			qt = pick_one(types, rng)
		cell.kind = "question"
		cell.content = subject
		cell.question = {"id": qt.id, "subject": qt.subject, "name": qt.name, "base": r1(float(qt.base) * week_base), "simple": (true if qt.get("simple") else false), "hard": (true if qt.get("hard") else false), "calc": (true if qt.get("calc") else false), "icon": str(SUBJECTS[qt.subject].icon), "solved": bool((state.exam.get("solvedQids", {}) if state.exam.get("solvedQids") is Dictionary else {}).get(str(qt.id), false))} # 批 2 B 档：已解随题保留（同题重现保持已解）
	land_behaviors(state, rng) # B27 随机落位制
	return events


func setup_exam_round(state: Dictionary, rng: Callable) -> Array:
	spin_exam_board(state, rng, [])
	# 体育中考 Boss 天（perDay 第 6 天=pe，§15.10.3）：零抽题；体力判定即出（批 1 简化——peExam 事件语义「结算」时点）
	if state.get("examPeDay"):
		var stm := float(state.stats.stamina)
		var pe_txt := "🏅 体育中考：体测通过，状态不错（心情 +5）" if stm >= 60.0 else ("🏅 体育中考：勉强及格（无额外影响）" if stm >= 40.0 else "🏅 体育中考：体力不济（心情 -3）")
		state.stats.mood = clamp(r1(float(state.stats.mood) + (5.0 if stm >= 60.0 else (-3.0 if stm < 40.0 else 0.0))), 0.0, 100.0)
		state.roundNotes.append({"type": "exam", "text": pe_txt, "tone": "gain" if stm >= 60.0 else ("info" if stm >= 40.0 else "bad")})
	state.settled = false
	state.lastSummary = null
	state.lastSteps = null
	state.spin = _or0(state.get("spin")) + 1.0
	return []


func start_exam(state: Dictionary, rng: Callable) -> Array:
	var events: Array = [{"type": "examStart"}]
	var unit := unit_of(state)
	state.phase = "exam"
	state.round = 1.0
	state.maxRound = _or(unit.get("weeks"), 6.0)
	state.examType = _or(unit.get("examType"), "final")
	state.examSubjects = exam_subjects_of(state, unit)
	var per_day_u = unit.get("perDay")
	state.examPerDay = (per_day_u.duplicate() if per_day_u is Array else []) # V12 Boss 连打：每天单科权重表（zhongkao 语数英物化+pe/gaokao 语数英+选科 3）
	if str(state.examType) == "gaokao":
		var trk_g: Array = state.get("track") if state.get("track") is Array else []
		var resolved_g: Array = []
		for pd in state.examPerDay:
			var ps := str(pd)
			if ps.begins_with("track") and trk_g.size() > 0:
				var ti := int(ps.substr(5)) - 1
				ps = str(trk_g[minf(ti, trk_g.size() - 1)])
			resolved_g.append(ps)
		state.examPerDay = resolved_g
	# V11 R11-3：满分口径随考试周数缩放（6 周基准；与 web engine.startExam 同构）
	state.examFull = float(state.examSubjects.size()) * FULL_SCORE * (float(_or(unit.get("weeks"), 6.0)) / 6.0)
	# 考前休整
	state.stats.brain = clamp(r1(float(state.stats.brain) + 10.0), 0.0, 100.0)
	state.stats.stamina = clamp(r1(float(state.stats.stamina) + 5.0), 0.0, 100.0)
	state.stats.stress = clamp(r1(float(state.stats.stress) - 5.0), 0.0, 100.0)
	state.sessionLog = []
	state.usedClearing = false
	state.recipeExamFx = null # B37：配方考试加成一场一清
	state.shop = null
	state.settled = false
	state.awaitingOffer = false
	state.offer = null
	state.awaitingHabitOffer = false
	state.habitOffer = null
	state.lastSummary = null
	state.lastSteps = null
	state.hand = []
	state.examPrepUsed = false
	state.sprintSubject = null
	# 考场紧张：压力>70 首回合答题池正向全变「紧张」
	var start_pool: Array = EXAM_START_POOL.duplicate()
	if float(state.stats.stress) > 70.0:
		var mapped: Array = []
		for id in start_pool:
			mapped.append("nervous" if (id == "review" or id == "check" or id == "focus") else id)
		start_pool = mapped
	# 模考事件：12% 黑马 / 10% 失利（B37：mockpaper 模拟卷 +5% 黑马判定）
	if unit.get("examType") == "mock":
		var roll: float = rng.call()
		var star_gate: float = 0.12 + _or0(state.get("mockPaperBonus"))
		if roll < star_gate:
			state.mockEvent = {"id": "mockStar", "name": "模考黑马", "mult": 1.2}
		elif roll < star_gate + 0.10:
			state.mockEvent = {"id": "mockFail", "name": "模考失利", "stress": 8.0}
			state.stats.stress = clamp(r1(float(state.stats.stress) + 8.0), 0.0, 100.0)
		else:
			state.mockEvent = null
		state.mockPaperBonus = 0.0 # 一次性消费
		if state.get("mockEvent") is Dictionary:
			events.append({"type": "mockEvent", "mock": state.mockEvent})
	else:
		state.mockEvent = null
	var scores := {}
	var full := {}
	var raw_by := {}
	for s in state.examSubjects:
		scores[s] = 0.0
		full[s] = false
		raw_by[s] = 0.0
	var pool: Array = []
	for id in start_pool:
		pool.append({"uid": "a" + str(int(state.nextUid)), "id": id})
		state.nextUid = float(state.nextUid) + 1.0
	state.exam = {
		"sprintSubject": null,
		"sprintMult": 1.1,
		"examType": state.examType,
		"subjects": state.examSubjects.duplicate(),
		"scores": scores,
		"full": full,
		"answered": 0.0,
		"finished": false,
		"total": 0.0,
		"rawTotal": 0.0,
		"rawBySubject": raw_by,
		"pool": pool,
		"solvedQids": {}, # V12 批 2 B 档：已解题 id 集（同题重现保持已解，§15.11.3）
	}
	if float(state.stats.stress) > 70.0:
		events.append({"type": "examNervous"})
	for e in setup_exam_round(state, rng):
		events.append(e)
	return events


func stat_mods(st: Dictionary) -> Dictionary:
	return {
		"brain": r2(max(0.5, float(st.brain) / 50.0)),
		"mood": 1.2 if float(st.mood) >= (60.0 if (st.get("track") is Array and (st.track as Array).has("history")) else 70.0) else (0.8 if float(st.mood) < (25.0 if (st.get("track") is Array and (st.track as Array).has("history")) else 30.0) else 1.0), # V11 R11-1 选科分叉：历史生心情阈值放宽（调用方传整个 state，st.track 可用）
		"stress": ((0.9 if float(_or0(st.get("burnout"))) >= 3.0 else 0.65) if float(st.stress) > 55.0 else 1.0), # B27 平衡批：高压折损阈值 70→55、系数 0.8→0.65——累进（高压弱局多扣、档位下移；低压力局不碰；透支豁免 ×0.9 保持）
		"stamina": ((0.9 if float(_or0(st.get("burnout"))) >= 3.0 else 0.8) if float(st.stamina) < 30.0 else 1.0),
	}


func exam_stat(state: Dictionary) -> Dictionary:
	var st_snap: Dictionary = state.stats.duplicate()
	if state.negativeHabits.has("fidget"):
		st_snap.brain = r1(float(st_snap.brain) * 0.95)
	var sm := stat_mods(st_snap)
	var bal := 1.0
	for p in get_personalities(state):
		if p.id == "balanced":
			bal = 1.05
	var stat_mod := float(sm.brain) * float(sm.mood) * float(sm.stress) * float(sm.stamina) * bal
	return {"sm": sm, "bal": bal, "statMod": stat_mod}


func exam_method(state: Dictionary, subject: String) -> Dictionary:
	var power := method_power(state)
	var un_eq := {}
	for m in state.methods:
		un_eq[m.id] = m.lv
	var _me := func(id: String, key: String, lv: float) -> float:
		var tab: Dictionary = METHOD_EFFECT.get(id, {})
		var vals: Array = tab.get(key, [])
		var i: int = clampi(int(lv) - 1, 0, vals.size() - 1)
		return float(vals[i]) if i >= 0 else 0.0
	var _msm := func(id: String, course: String) -> float:
		var row: Dictionary = METHOD_SUBJECT_MULT.get(id, {})
		return float(row.get(course, 1.0))
	var _rate := func(id: String) -> float:
		if v2_method_equipped(state, id):
			return 1.0
		return METHOD_BENCH_RATE if un_eq.has(id) else 0.0
	var _mk := func(id: String, key: String) -> float:
		var lv: float = method_lv(state, id)
		if lv <= 0.0:
			return 1.0
		return 1.0 + (_me.call(id, key, lv) - 1.0) * _rate.call(id) * _msm.call(id, subject) * power
	var mult := 1.0
	var notes: Array = []
	# B37/V12：查表化（Lv1-3 与 V11 逐位等价）+9 科矩阵（考试侧同位查表）+三态 rate（H4）
	var m_pomo: float = _mk.call("pomodoro", "examAll")
	if m_pomo != 1.0:
		mult *= m_pomo
		notes.append("⏱️番茄钟×" + to_fixed(m_pomo, 3))
	if subject == "chinese" or subject == "english":
		var m_kewai: float = _mk.call("kewai", "examLang")
		if m_kewai != 1.0:
			mult *= m_kewai
			notes.append("📗课外阅读×" + to_fixed(m_kewai, 2))
	if subject == "chinese":
		var m_morning: float = _mk.call("morning", "examChinese")
		if m_morning != 1.0:
			mult *= m_morning
			notes.append("☀️晨读计划×" + to_fixed(m_morning, 2))
	if subject == "math":
		var m_polya: float = _mk.call("polya", "examMath")
		if m_polya != 1.0:
			mult *= m_polya
			notes.append("📐解题四步法×" + to_fixed(m_polya, 2))
		var m_mind: float = _mk.call("mindmap", "examMath")
		if m_mind != 1.0:
			mult *= m_mind
			notes.append("🧭思维导图×" + to_fixed(m_mind, 2))
		var m_contest: float = _mk.call("contest", "examMath")
		if m_contest != 1.0:
			mult *= m_contest
			notes.append("🏆竞赛训练×" + to_fixed(m_contest, 2))
	# —— B37 新方法考试乘区（科目组查表）+ 费曼考试经验（desc 承诺段,现状未实现,本批补齐）——
	var m_feyn: float = _mk.call("feynman", "examExp")
	if m_feyn != 1.0:
		mult *= m_feyn
		notes.append("🗣️费曼×" + to_fixed(m_feyn, 3))
	if METHOD_SUBJ_GROUP.sci.has(subject):
		for mid in ["jiaocha", "zhuiwen", "zijiejeshi"]:
			var mm: float = _mk.call(mid, "examSci")
			if mm != 1.0:
				mult *= mm
				notes.append("%s×%s" % [str(METHODS.get(mid, {}).get("icon", "")), to_fixed(mm, 3)])
	if METHOD_SUBJ_GROUP.mem.has(subject):
		var mm2: float = _mk.call("ziceshi", "examMem")
		if mm2 != 1.0:
			mult *= mm2
			notes.append("🎯自我测试×" + to_fixed(mm2, 3))
	if METHOD_SUBJ_GROUP.space.has(subject):
		var mm3: float = _mk.call("shuangchong", "examSpace")
		if mm3 != 1.0:
			mult *= mm3
			notes.append("🖼️双重编码×" + to_fixed(mm3, 3))
	if METHOD_SUBJ_GROUP.item.has(subject):
		var mm4: float = _mk.call("gongdian", "examItem")
		if mm4 != 1.0:
			mult *= mm4
			notes.append("🏛️记忆宫殿×" + to_fixed(mm4, 3))
	# B37 §C1 装备考试段：字帖卷面（考试语文 +1%）
	var bfx: Dictionary = bag_effects(state)
	if subject == "chinese" and _or0(bfx.examChineseBonus) > 0.0:
		mult *= 1.0 + _or0(bfx.examChineseBonus)
		notes.append("✒️字帖卷面×" + to_fixed(1.0 + _or0(bfx.examChineseBonus), 3))
	return {"mult": mult, "notes": notes}


## B 档难度档（§15.11.5：简单 0 / 困难 1 / 计算 2——一题多旗取 max；思考可降 1 档）
func _exam_diff_tier(q: Dictionary) -> int:
	var tier := 0
	if bool(q.get("hard")):
		tier = 1
	if bool(q.get("calc")):
		tier = max(tier, 2)
	return tier


func compute_exam_round(state: Dictionary, rng: Callable) -> Dictionary:
	var st: Dictionary = state.stats
	var bfx_exam: Dictionary = bag_effects(state) # B37：装备考试段（calcPenalty）
	var es := exam_stat(state)
	var sm: Dictionary = es.sm
	var stat_mod := float(es.statMod)
	var pers := get_personalities(state)
	# 崩溃边缘（压力>85）思考减半
	var thinking_mult := (1.0 + float(state.thinking) / 100.0) * (0.5 if float(st.stress) > 85.0 else 1.0)
	var logic_mult: float = 1.0 + _or0(state.get("logic")) / 200.0
	var sprint_subject = state.exam.get("sprintSubject")
	var temp_scores := {}
	for k in state.exam.scores:
		temp_scores[k] = state.exam.scores[k]
	var answers: Array = []
	var lines: Array = []
	var d_stamina := 0.0
	var d_stress := 0.0
	var gain_by_subject := {}
	var raw_by_subject := {}
	for s in state.examSubjects:
		gain_by_subject[s] = 0.0
		raw_by_subject[s] = 0.0
	var raw_total := 0.0

	# ============ V12 批 2 考试 B 档（§15.11.3/§15.11.5 定稿）============
	# 三能量条显性快照（每考试日重快照；体力跨天携带=stats.stamina 真动，逻辑/知识=局内条不动长期资产）：
	#   K 知识条 = min(100, 该科 exp / EXAM_SNAP_K_SCALE)（S 线 730→100）
	#   L 逻辑条 = state.logic 直读     S 体力条 = stats.stamina
	# 消耗表 EXAM_COST：审题 体-1 / 检查 体-1 逻-2（递进次 体-2） / 思考 逻-3 / 答题 体-3 逻-4 知-8 / 蒙题 免费 / 跳过 体+1
	# 两层模型：答题=未解→已解单向标记；已解题每轮 roll p_确认=clamp(0.55+0.35K−0.10难度+0.15检查−0.10紧张,0.30,0.95)；
	#   成功=raw 全额，失败=×0.3 部分分；未解=×0.25 草稿分（蒙题 ×0.6 只作用未解）；
	#   负面（紧张）只压确定性不打回未解；检查递进 +0.15/次至多 2 次；思考=难度档 -1（p_思考 roll）
	# 判卷补偿 ×EXAM_B_COMPENSATION（raw 乘区）；roll 全走注入 rng（mock 必成功=存量判定链零重写）
	var bars: Dictionary = {"k": {}, "l": _or0(state.get("logic")), "s": float(st.stamina), "kUse": {}, "lUse": 0.0}
	for s in state.examSubjects:
		var kbar := minf(100.0, float(state.exp.get(s, 0.0)) / EXAM_SNAP_K_SCALE)
		bars.k[s] = r1(kbar)
		bars.kUse[s] = 0.0
	state.exam.bars = bars
	var k_avail: Dictionary = bars.k.duplicate()
	var l_avail := float(bars.l)
	lines.append({"type": "event", "text": "📊 能量条快照：体力 %s / 逻辑 %s / 知识 %s（每考试日重快照；体力跨天携带）" % [to_fixed(bars.s, 0), to_fixed(bars.l, 0), "、".join(state.examSubjects.map(func(ss): return "%s %s" % [str(SUBJECTS[ss].icon), to_fixed(bars.k[ss], 0)]))], "tone": "info"})

	var q_cells: Array = []
	for i in CENTER_IDX:
		if state.board[i].kind == "question":
			q_cells.append(i)
	var q_map := {}
	for qc in q_cells:
		q_map[qc] = {"idx": qc, "mult": 1.0, "skip": false, "notes": [], "checkHit": false, "checkTried": false, "checkP": 0.0, "checkN": 0.0, "diffDown": 0.0, "nervous": false, "reviewed": false, "guessed": false, "solved": false}
	var stamina_left := float(st.stamina)
	var behavior_infos: Array = []

	for idx in v2_behavior_cells(state):
		var b = state.board[idx].get("behavior")
		if b == null:
			continue
		var def: Dictionary = ANSWER_BEHAVIORS[b.id]
		var affected: Array = []
		for n in NEIGHBORS[idx]:
			if q_map.has(n):
				affected.append(n)
		var info := {"idx": idx, "id": b.id, "name": def.name, "icon": def.icon, "kind": def.kind, "affected": affected.duplicate(), "triggered": false, "note": ""}
		if affected.is_empty():
			info.note = "未邻接题目，未触发"
			behavior_infos.append(info)
			continue
		if b.id == "review":
			# B 档审题：体 -1；×1.2 raw 乘区保留（应用题再 ×1.1）；预读作用于任意邻接题（不涉已解状态）
			var cost_r: Dictionary = EXAM_COST.review
			if stamina_left >= 1.0:
				stamina_left += float(cost_r.stamina)
				d_stamina += float(cost_r.stamina)
				info.triggered = true
				for qc in affected:
					var q: Dictionary = state.board[qc].question
					var m := 1.2 * 1.1 if q.id == "yingyong" else 1.2
					q_map[qc].mult *= m
					q_map[qc].reviewed = true
					q_map[qc].notes.append("🔍审题×" + to_fixed(m, 1))
				info.note = "邻接 %s 题，体力 -1" % str(affected.size())
			else:
				info.note = "体力不足，未能审题"
		elif b.id == "answer":
			# B 档答题（两层模型层 1）：未解→已解单向标记；消耗 体-3/逻-4/知-8（局内条）
			var cost_a: Dictionary = EXAM_COST.answer
			var solved_n := 0
			var blocked := false
			for qc in affected:
				var q: Dictionary = state.board[qc].question
				var subj := str(q.get("subject"))
				if bool(q.get("solved", false)) or q_map[qc].solved:
					continue # 已解题再答=无操作（状态单向不可逆）
				if stamina_left < 3.0:
					blocked = true
					continue # 体力不足：本题保持未解（草稿分；「没力气答题」真实语义）
				# 逻辑/知识消耗 clamp 扣（有则扣足、无则扣到 0——开局 logic/exp 低也能答题，p_确认 自然低；批 2 口径登记）
				var lg_cost := minf(4.0, maxf(0.0, l_avail))
				var kn_cost := minf(8.0, maxf(0.0, float(k_avail.get(subj, 0.0))))
				stamina_left += float(cost_a.stamina)
				l_avail -= lg_cost
				k_avail[subj] = r1(float(k_avail.get(subj, 0.0)) - kn_cost)
				bars.kUse[subj] = r1(float(bars.kUse.get(subj, 0.0)) - kn_cost)
				bars.lUse = r1(float(bars.lUse) - lg_cost)
				q_map[qc].solved = true
				q.solved = true # 题对象落已解标记（本轮内持久；跨轮经 solvedQids 恢复）
				q_map[qc].notes.append("✍️答题·已解")
				if not (state.exam.get("solvedQids") is Dictionary):
					state.exam.solvedQids = {} # 兼容旧构造（存档/桥接路径）
				state.exam.solvedQids[str(q.get("id"))] = true # 已解随题保留（同题重现保持已解，§15.11.3）
				solved_n += 1
			d_stamina += float(cost_a.stamina) * float(solved_n)
			info.triggered = solved_n > 0
			if solved_n > 0:
				info.note = "答题 %s 题未解→已解（体力 -3 逻辑 -4 知识 -8/题）" % str(solved_n)
			elif blocked:
				info.note = "体力不足，未能答题"
			else:
				info.note = "邻接题均已解或无邻接题"
		elif b.id == "check":
			# B 档检查：只作用于已解题——确定性 +0.15/次（递进至多 2 次）；消耗 体-1 逻-2（递进次 体-2 逻-2）
			var first := true
			var chk_n := 0
			for qc in affected:
				var q: Dictionary = state.board[qc].question
				if not (bool(q.get("solved", false)) or q_map[qc].solved):
					continue # 未解题不吃检查（草稿层）
				if q_map[qc].checkN >= 2.0:
					continue
				var cost_c: Dictionary = EXAM_COST.check if first and chk_n == 0 else EXAM_COST.checkPro
				if stamina_left < absf(float(cost_c.stamina)):
					break
				stamina_left += float(cost_c.stamina)
				l_avail = maxf(0.0, l_avail + minf(float(cost_c.logic), l_avail)) # 逻辑 clamp 扣（不为负）
				d_stamina += float(cost_c.stamina)
				bars.lUse = r1(float(bars.lUse) + float(cost_c.logic))
				q_map[qc].checkN += 1.0
				q_map[qc].checkTried = true
				q_map[qc].notes.append("✅检查确认 +%s（第 %s 次）" % [to_fixed(0.15, 2), str(int(q_map[qc].checkN))])
				chk_n += 1
				first = false
			info.triggered = chk_n > 0
			info.note = ("检查 %s 题确认度递进（体力 -%s 逻辑 -2）" % [str(chk_n), str(chk_n)]) if chk_n > 0 else "邻接无已解题可检查（答题后才吃检查）"
			# 多题邻接消耗按次累计已在循环内扣（体力/逻辑双条）
		elif b.id == "focus":
			# B 档思考：逻辑 -3；p_思考=clamp(0.75+0.25×L/100−0.05×难度,0.4,1.0) roll 降难度档（失败逻辑照扣）
			var cost_f: Dictionary = EXAM_COST.focus
			if true:
				l_avail = maxf(0.0, l_avail + minf(float(cost_f.logic), l_avail)) # 逻辑 clamp 扣（不为负）
				bars.lUse = r1(float(bars.lUse) + float(cost_f.logic))
				info.triggered = true
				var down_n := 0
				for qc in affected:
					var q: Dictionary = state.board[qc].question
					var diff0 := _exam_diff_tier(q)
					var p_think: float = clampf(0.75 + 0.25 * l_avail / 100.0 - 0.05 * float(diff0), 0.4, 1.0)
					if q_map[qc].diffDown >= 1.0:
						continue # 已降档
					if float(rng.call()) < p_think:
						q_map[qc].diffDown = 1.0
						q_map[qc].notes.append("🎯思考·难度档 -1")
						down_n += 1
				var all_hard := true
				for qc in affected:
					if not state.board[qc].question.get("hard"):
						all_hard = false
						break
				var stress_add := 0.5 if all_hard else 1.0
				d_stress += stress_add
				info.note = "思考降档 %s 题（逻辑 -3），压力 +%s" % [str(down_n), str(stress_add)]
			else:
				info.note = "逻辑不足，未能思考"
		elif b.id == "guess":
			# B 档蒙题：只作用于未解题 ×0.6（草稿层兜底）；免费（EXAM_GUESS_MODE=="C"=百分比制，二期接口）
			info.triggered = true
			for qc in affected:
				var q: Dictionary = state.board[qc].question
				if bool(q.get("solved", false)) or q_map[qc].solved:
					continue # 蒙题不作用于已解题（§15.11.5）
				q_map[qc].mult *= 0.6
				q_map[qc].guessed = true
				q_map[qc].notes.append("🎲蒙题×0.6")
			info.note = "邻接未解题蒙 ×0.6（已解题不吃蒙）"
		elif b.id == "nervous":
			# B 档紧张：邻接已解题确定性 −0.10（动摇确认度，不打回未解）；压力 +1 照旧
			info.triggered = true
			for qc in affected:
				var q: Dictionary = state.board[qc].question
				if bool(q.get("solved", false)) or q_map[qc].solved:
					q_map[qc].nervous = true
					q_map[qc].notes.append("😰紧张·确认度 -0.1")
			var all_simple := true
			for qc in affected:
				if not state.board[qc].question.get("simple"):
					all_simple = false
					break
			var stress_add := 0.5 if all_simple else 1.0
			d_stress += stress_add
			info.note = "紧张动摇 %s 邻接已解题（压力 +%s）" % [str(affected.size()), str(stress_add)]
		elif b.id == "skip":
			info.triggered = true
			var target = affected[0]
			for qc in affected:
				if float(state.board[qc].question.base) > float(state.board[target].question.base):
					target = qc
			q_map[target].skip = true
			q_map[target].notes.append("⏭️跳过")
			d_stamina += 1.0
			stamina_left += 1.0
			info.skipTarget = target
			info.note = "跳过邻接题目中基础分最高的一题（%s），体力 +1" % str(state.board[target].question.name)
		behavior_infos.append(info)

	for qc in q_cells:
		var cell: Dictionary = state.board[qc]
		var q: Dictionary = cell.question
		var sub: Dictionary = SUBJECTS[q.subject]
		var lvl_idx: int = level_of_exp(state.exp.get(q.subject))
		var k_coeff := float(LEVELS[lvl_idx].coeff)
		var em := exam_method(state, q.subject)
		var method_mult := float(em.mult)
		var method_notes: Array = em.notes
		var lv_meta_e := method_lv(state, "metacog")
		if lv_meta_e:
			var rfx_e: Dictionary = state.get("recipeFx") if state.get("recipeFx") is Dictionary else {}
			var mm_e: float = 1.0 + (method_effect_val("metacog", "examAll", lv_meta_e) - 1.0) * method_rate_of(state, "metacog") * method_subj_mult("metacog", q.subject) + _or0(rfx_e.get("examAllPct"))
			method_mult *= mm_e
			method_notes.append("🪞元认知×" + to_fixed(mm_e, 2))
		# B37：配方考试加成（R09/R17/R18/R25/R27/R34/R36；recipeExamFx 自达成周起持续至本场考试结束）
		var refx: Dictionary = state.get("recipeExamFx") if state.get("recipeExamFx") is Dictionary else {}
		if _or0(refx.get("examAllPct")) != 0.0:
			method_mult *= 1.0 + _or0(refx.get("examAllPct"))
		var esx: Dictionary = refx.get("examSubjectPct") if refx.get("examSubjectPct") is Dictionary else {}
		if (esx.get("subjects") is Array) and (esx.subjects as Array).has(q.subject) and _or0(esx.get("pct")) != 0.0:
			method_mult *= 1.0 + _or0(esx.get("pct"))
		if (true if q.get("hard") else false) and _or0(refx.get("examHardPct")) != 0.0:
			method_mult *= 1.0 + _or0(refx.get("examHardPct"))
		# B37 §C1：计算器真实代价——考试 calc 题 -3%（外包计算的计算流畅度税）
		if (true if q.get("calc") else false) and _or0(bfx_exam.calcPenalty) > 0.0:
			method_mult *= 1.0 - bfx_exam.calcPenalty
		var hm := exam_habit(state, q.subject)
		var habit_mult := float(hm.mult)
		var habit_notes: Array = hm.notes
		var qm: Dictionary = q_map[qc]
		var behavior_mult := 0.0 if qm.skip else float(qm.mult)
		var sprint_mult: float = _or(state.exam.get("sprintMult"), 1.1)
		var sprint := sprint_mult if sprint_subject == q.subject else 1.0
		# V12 批 2 B 档 raw 公式：行为乘区退役出 raw（check/focus/nervous 迁两层模型/难度档/压确认度），
		# 保留审题 ×1.2（预读乘区）与蒙题 ×0.6（只作用未解）；+判卷补偿 EXAM_B_COMPENSATION（§15.11.5）
		var raw: float = r1(float(q.base) * sprint * float(EXAM_STAKES.get(str(_or(state.get("examType"), "final")), 1.0)) * EXAM_SCORE_SCALE * k_coeff * thinking_mult * logic_mult * stat_mod * method_mult * habit_mult * behavior_mult * EXAM_B_COMPENSATION)
		var remaining: float = max(0.0, r1(FULL_SCORE - float(temp_scores[q.subject])))
		var gain: float
		var solved_now: bool = bool(q.get("solved", false)) or bool(qm.solved)
		var confirm_p := 0.0
		var confirm_ok := true
		if qm.skip:
			gain = 0.0 # 跳过记 0（照旧）
		elif solved_now:
			# 已解题：确定性 roll（p_确认=0.55+0.35×(K/100)−0.10×难度档+0.15×检查递进−0.10×紧张，clamp 0.30-0.95）
			var k_now: float = maxf(0.0, float(k_avail.get(q.subject, 0.0)))
			var diff_tier := maxf(0.0, float(_exam_diff_tier(q)) - qm.diffDown)
			confirm_p = clampf(EXAM_CONFIRM_P_BASE + EXAM_CONFIRM_P_SLOPE * k_now / 100.0 - 0.10 * diff_tier + 0.15 * qm.checkN - (0.10 if qm.nervous else 0.0), EXAM_CONFIRM_P_FLOOR, EXAM_CONFIRM_P_CEIL)
			confirm_ok = float(rng.call()) < confirm_p # roll 全走注入 rng（mock 必成功=存量判定链零重写）
			gain = r1(raw if confirm_ok else raw * 0.3) # 成功全额 / 失败 ×0.3 部分分（做完了但没做对）
		else:
			# 未解题：蒙 ×0.6 兜底（替代草稿分——「蒙=未解的兜底」，§15.11.5）/ 无蒙 ×0.25 草稿分
			gain = r1(raw * (0.6 if qm.guessed else 0.25))
		gain = r1(min(gain, remaining))
		temp_scores[q.subject] = r1(min(FULL_SCORE, float(temp_scores[q.subject]) + gain))
		gain_by_subject[q.subject] = r1(float(gain_by_subject[q.subject]) + gain)
		raw_by_subject[q.subject] = r1(float(raw_by_subject[q.subject]) + raw)
		raw_total = r1(raw_total + raw)
		# B37 E2/H1：方法论题命中——methodLink 题作答得分（非跳过）→ 对应方法熟练度 S+1（「考过的才是会的」）
		var ml_id = q.get("methodLink")
		if ml_id != null and str(ml_id) != "" and not qm.skip and gain > 0.0:
			var ev_ml: Array = []
			method_gain_epiphany(state, str(ml_id), 1.0, ev_ml, "方法论题「%s」命中" % str(q.name))

		# V14 T1 公式分层：detail=完整乘区链（点开详看层）先建；主行=心算整数两栏（基础 ±加成 = 得分）。
		# 数值本体不动（raw/gain 仍 r1 精度）；初一初二主行纯加减，初三起附 1 个最大关键乘数。
		var factors: Array = []
		factors.append(("基础 %s 🎒冲刺×1.10" % str(q.base)) if sprint != 1.0 else ("基础 %s" % str(q.base)))
		factors.append("等级 ×" + to_fixed(k_coeff, 2))
		factors.append("思考 ×" + to_fixed(thinking_mult, 2))
		factors.append("属性 ×" + to_fixed(stat_mod, 2))
		if method_mult != 1.0:
			factors.append("方法 %s ×%s" % [" ".join(method_notes), to_fixed(method_mult, 2)])
		if habit_mult != 1.0:
			factors.append("习惯 %s ×%s" % [" ".join(habit_notes), to_fixed(habit_mult, 3)])
		if not qm.notes.is_empty():
			factors.append("行为 %s = ×%s" % [" ".join(qm.notes), to_fixed(qm.mult, 2)])
		factors.append("判卷补偿 ×" + to_fixed(EXAM_B_COMPENSATION, 2))
		var detail := "%s %s·%s：%s = %s 分" % [str(sub.icon), str(sub.name), str(q.name), " × ".join(factors), to_fixed(raw, 1)]
		if solved_now:
			# 两层模型层 2：确定性 roll 结果具名行（「做完了≠做对了」——检查习惯价值机制化）
			if confirm_ok:
				detail += " → 确认通过（p=%s）+" % to_fixed(confirm_p, 2) + to_fixed(gain, 1)
			else:
				detail += " → 确认失败（p=%s）×0.3 部分分 +" % to_fixed(confirm_p, 2) + to_fixed(gain, 1)
		else:
			detail += " → 未解·草稿分 ×0.25 +" + to_fixed(gain, 1)
		if gain < raw * (0.25 if not solved_now else 1.0):
			detail += "（封顶）"

		answers.append({
			"cellIdx": qc, "subject": q.subject, "q": q, "behaviors": qm.notes.duplicate(), "skip": qm.skip, "checkHit": qm.checkHit, "checkTried": qm.checkTried,
			"solved": solved_now, "confirmP": r2(confirm_p), "confirmOk": confirm_ok, "checkN": qm.checkN, "diffTier": _exam_diff_tier(q), "nervous": qm.nervous,
			"base": q.base, "kCoeff": k_coeff, "thinkingMult": r2(thinking_mult), "statMod": r2(stat_mod), "methodMult": r2(method_mult), "methodNotes": method_notes.duplicate(), "habitMult": r2(habit_mult), "habitNotes": habit_notes.duplicate(), "behaviorMult": r2(behavior_mult),
			"raw": raw, "gain": gain, "capped": raw > gain + 1e-9, "detail": detail,
		})

		if qm.skip:
			lines.append({"type": "behavior", "value": 0.0, "text": "⏭️ %s %s·%s：跳过，放弃作答记 0 分" % [str(sub.icon), str(sub.name), str(q.name)], "tone": "bad"})
		else:
			var base_i := int(js_round(float(q.base)))
			var gain_i := int(js_round(float(gain)))
			var bonus := gain_i - base_i
			var bonus_txt := ("+ %d" % bonus) if bonus >= 0 else ("- %d" % -bonus)
			var t := "%s %s·%s：%d %s = %d 分" % [str(sub.icon), str(sub.name), str(q.name), base_i, bonus_txt, gain_i]
			if solved_now:
				t += " ✓" if confirm_ok else " ✗ 部分分"
			else:
				t += " 草稿（蒙题）" if qm.guessed else " 草稿"
			if gain < raw * (0.25 if not solved_now else 1.0):
				t += "（封顶）"
			# 初三起：附 1 个最大关键乘数（心算辅助信息，不进主行算式；初一初二不附）
			var sid := str(state.get("stageId"))
			if not (sid == "junior_y1" or sid == "junior_y2"):
				var key_name := ""
				var key_val := 1.0
				var key_dist := 0.0
				for kp in [["等级", k_coeff], ["思考", thinking_mult], ["属性", stat_mod], ["方法", method_mult], ["习惯", habit_mult]]:
					var kv := absf(float(kp[1]) - 1.0)
					if kv > key_dist and kv > 0.04:
						key_dist = kv
						key_name = str(kp[0])
						key_val = float(kp[1])
				if key_name != "":
					t += "（%s ×%s）" % [key_name, to_fixed(key_val, 2)]
			lines.append({"type": "course", "subject": q.subject, "value": gain, "cellIdx": qc, "text": t, "detail": detail, "tone": "gain" if gain > 0 else "bad"})

	for info in behavior_infos:
		var is_neg: bool = info.kind == "negative"
		lines.append({"type": "behavior", "value": 0.0, "text": "%s %s：%s" % [str(info.icon), str(info.name), str(info.note)], "tone": ("bad" if is_neg else "gain") if info.triggered else "info"})

	for s in state.examSubjects:
		if float(state.exam.scores[s]) < FULL_SCORE and float(temp_scores[s]) >= FULL_SCORE:
			lines.append({"type": "event", "text": "🎉 %s已达满分 %s，之后不再刷新%s题！" % [str(SUBJECTS[s].name), str(int(FULL_SCORE)), str(SUBJECTS[s].name)], "tone": "hobby"})

	# 元认知复盘：每场重算次数 = METHOD_EFFECT.recalcCount[lv]（B37：Lv4/Lv5 各 2 次）+ 配方 recalcAdd（R12/R28）
	var lv_meta_d := method_lv(state, "metacog")
	var rfx_d: Dictionary = state.get("recipeFx") if state.get("recipeFx") is Dictionary else {}
	var recalc_n := (int(method_effect_val("metacog", "recalcCount", lv_meta_d)) + int(_or0(rfx_d.get("recalcAdd")))) if lv_meta_d else 0
	if recalc_n > 0 and float(state.round) <= float(recalc_n):
		var low = null
		for a in answers:
			if a.skip:
				continue
			if low == null or float(a.kCoeff) < float(low.kCoeff):
				low = a
		if low != null:
			var bonus := r1(float(low.raw) * 1.25 - float(low.raw))
			var sub: String = low.subject
			var remain: float = max(0.0, r1(FULL_SCORE - float(temp_scores[sub])))
			var add: float = r1(min(bonus, remain))
			temp_scores[sub] = r1(float(temp_scores[sub]) + add)
			gain_by_subject[sub] = r1(float(gain_by_subject[sub]) + add)
			raw_total = r1(raw_total + bonus)
			low.methodNotes.append("🪞复盘重算×1.25")
			low.raw = r1(float(low.raw) * 1.25)
			low.gain = r1(float(low.gain) + add)
			lines.append({"type": "method", "text": "🪞 元认知复盘：%s·%s 重算 ×1.25（+%s）" % [str(SUBJECTS[sub].name), str(low.q.name), fmt_i(add)], "tone": "gain"})

	var total_before := r1(float(state.exam.total))
	var total_gain := 0.0
	for s in state.examSubjects:
		total_gain += _or0(gain_by_subject.get(s))
	total_gain = r1(total_gain)
	return {
		"round": state.round, "answers": answers, "behaviors": behavior_infos, "lines": lines, "gainBySubject": gain_by_subject, "totalGain": total_gain, "totalBefore": total_before,
		"rawBySubject": raw_by_subject, "rawTotal": raw_total, "rawGainBySubject": raw_by_subject.duplicate(),
		"totalAfter": r1(total_before + total_gain),
		"statDelta": {"stamina": r1(d_stamina), "stress": r1(d_stress)},
		"statMod": r2(stat_mod), "statMods": sm, "thinkingMult": r2(thinking_mult),
		"bars": bars, # V12 批 2 B 档：三能量条（UI 显性化；体力/逻辑=局内条终值，知识=各科 k_avail）
	}


func apply_exam(state: Dictionary, summary: Dictionary) -> void:
	var subs: Array = state.examSubjects
	for s in subs:
		state.exam.scores[s] = r1(clamp(float(state.exam.scores[s]) + _or0(summary.gainBySubject.get(s)), 0.0, FULL_SCORE))
		if float(state.exam.scores[s]) >= FULL_SCORE - 1e-9:
			state.exam.scores[s] = FULL_SCORE
			state.exam.full[s] = true
	var total := 0.0
	for s in subs:
		total += float(state.exam.scores[s])
	state.exam.total = r1(total)
	state.exam.rawTotal = r1(_or0(state.exam.get("rawTotal")) + float(summary.rawTotal))
	for s in subs:
		state.exam.rawBySubject[s] = r1(_or0(state.exam.rawBySubject.get(s)) + _or0(summary.rawBySubject.get(s)))
	state.exam.answered = float(state.exam.answered) + summary.answers.size()
	state.stats.stamina = clamp(r1(float(state.stats.stamina) + float(summary.statDelta.stamina)), 0.0, 100.0)
	state.stats.stress = clamp(r1(float(state.stats.stress) + float(summary.statDelta.stress)), 0.0, 100.0)
	var all_full := true
	for s in subs:
		if not state.exam.full[s]:
			all_full = false
			break
	var per_day2: Array = state.get("examPerDay") if state.get("examPerDay") is Array else []
	if not per_day2.is_empty():
		state.exam.finished = float(state.round) >= float(state.maxRound) # Boss 连打（§15.10.3）：6 天按轮数走（第 6 天=体育中考收尾，单科天 day 满不提前结束）
	elif all_full:
		state.exam.finished = true
	state.exam.sprintSubject = null
	summary.totalAfter = float(state.exam.total)
	var full_now: Array = []
	for s in subs:
		if state.exam.full[s]:
			full_now.append(s)
	summary.fullNow = full_now
	summary.allFull = all_full

# ============ 推进 / 结算 ============
func advance(state: Dictionary, rng: Callable) -> Dictionary:
	# V12 日循环：天推进分支（T1.3）——dayIndex<weekDays → 下一天 setup_day；
	# dayIndex 达 weekDays（最后一天已天结）→ 周结并入推进（settle_week）→ 下周一 setup_week / 学期收口 end_daily。
	# 翻周键（recipeFx/usedItemsWeek/腺苷债等）已挪 settle_week 末尾（周级翻，天推进不触碰）。
	var events: Array = []
	if state.phase == "daily":
		var wd := int(week_days_of(state))
		if int(_or0(state.get("dayIndex"))) < wd:
			state.dayIndex = float(int(_or0(state.get("dayIndex"))) + 1)
			for e in setup_day(state, rng):
				events.append(e)
			return {"ok": true, "events": events}
		for e in settle_week(state, rng):
			events.append(e)
		state.dayIndex = 1.0
		if float(state.round) < float(state.maxRound):
			state.round = float(state.round) + 1.0
			for e in setup_week(state, rng):
				events.append(e)
			return {"ok": true, "events": events}
		for e in end_daily(state, rng):
			events.append(e)
		return {"ok": true, "events": events}
	if state.phase == "exam":
		if float(state.round) < float(state.maxRound) and not state.exam.finished:
			state.round = float(state.round) + 1.0
			for e in setup_exam_round(state, rng):
				events.append(e)
			return {"ok": true, "events": events}
		# 考试局结束 → 下一 unit / 学段收尾
		var stg := stage_of(state)
		var next_idx: int = int(_or0(state.get("unitIndex"))) + 1
		if next_idx < stg.units.size():
			state.unitIndex = next_idx
			var unit: Dictionary = stg.units[next_idx]
			if unit.kind == "exam":
				for e in start_exam(state, rng):
					events.append(e)
			else:
				state.phase = "daily"
				events.append({"type": "newDaily", "dailyIndex": next_idx})
				for e in start_daily(state, rng):
					events.append(e)
			return {"ok": true, "events": events}
		for e in finish_stage(state):
			events.append(e)
		return {"ok": true, "events": events}
	return {"ok": false, "error": "当前阶段无法推进"}


# B28：结算逐格连锁演出数据（纯读：不改数值、不消耗 rng；settle_round 在 reclaim_hand 前调用并存 state.lastSteps）
# web 侧锚点 = inspectDailyCell 定义之前（engine.js settleSteps 逐字镜像；GD 无 inspect_daily_cell，锚 settle_round 前）。
# 步骤序 = 阅读序（左→右、上→下），空格跳过；末尾追加 点亮/固化 横幅步。
func settle_steps(state: Dictionary, summary: Dictionary) -> Array:
	var info: Dictionary = summary.get("cellInfo") if summary.get("cellInfo") is Dictionary else {}
	var steps: Array = []
	var exp_course := func(c) -> bool: return c == "chinese" or c == "math" or c == "english" or c == "self"
	var pure_exp := func(c) -> bool: return c == "chinese" or c == "math" or c == "english"
	var course_at := func(n) -> String:
		var c: Dictionary = state.board[n]
		return str(c.content) if c.kind == "course" else ""
	for idx in range(25):
		if idx >= (state.board as Array).size():
			continue
		var cell: Dictionary = state.board[idx]
		var b = cell.get("behavior")
		if b != null:
			var bid := str(b.get("id"))
			var def: Dictionary = BEHAVIORS.get(bid, {})
			var t := float(b.get("tier", 1.0))
			var targets: Array = []
			for n in NEIGHBORS[idx]:
				var c: String = str(course_at.call(n))
				if c == "":
					continue
				if bid == "listen" and exp_course.call(c):
					targets.append({"idx": n, "tag": "+%.1f/格" % (0.3 * t), "bad": false})
				elif bid == "notes" and exp_course.call(c):
					targets.append({"idx": n, "tag": "+%.1f/格" % (0.25 * t), "bad": false})
				elif bid == "morning" and (c == "chinese" or c == "english"):
					targets.append({"idx": n, "tag": "+%.1f/格" % (0.2 * t), "bad": false})
				elif bid == "homework" and pure_exp.call(c):
					targets.append({"idx": n, "tag": "+%d/格" % int(t), "bad": false})
				elif bid == "handup" and c == "math":
					targets.append({"idx": n, "tag": "思考+%d" % int(t), "bad": false})
				elif bid == "daydream" and exp_course.call(c):
					targets.append({"idx": n, "tag": "-0.5/格", "bad": true})
				elif bid == "roughhouse" and pure_exp.call(c):
					targets.append({"idx": n, "tag": "-1/格", "bad": true})
				elif bid == "roughhouse" and c == "pe":
					targets.append({"idx": n, "tag": "心情+1", "bad": false})
			var step := {"kind": "behavior", "idx": idx, "id": bid, "icon": str(def.get("icon", "")), "name": str(def.get("name", bid)), "positive": bool(def.get("positive", false)), "targets": targets, "habit": null, "negTrack": null}
			var habits: Array = state.get("habits") if state.get("habits") is Array else []
			if bool(def.get("positive", false)) and not habits.has(bid):
				var pts := behavior_interactions(state, idx, bid)
				if pts > 0:
					var htrk: Dictionary = state.get("habitTrack") if state.get("habitTrack") is Dictionary else {}
					step.habit = {"gained": pts, "track": minf(float(HABIT_ROUND_CAP), float(htrk.get(bid, 0.0))), "need": HABIT_NEED}
			if not bool(def.get("positive", false)):
				var touches := false
				for n in NEIGHBORS[idx]:
					var cn: Dictionary = state.board[n]
					if cn.kind == "course":
						touches = true
						break
				var src2 = _neg_by_source(bid)
				var neg_habits: Array = state.get("negativeHabits") if state.get("negativeHabits") is Array else []
				if touches and src2 != null and not neg_habits.has(str(src2.get("id"))):
					var ntrk: Dictionary = state.get("negativeTrack") if state.get("negativeTrack") is Dictionary else {}
					step.negTrack = {"track": minf(float(HABIT_ROUND_CAP), float(ntrk.get(bid, 0.0))), "need": HABIT_NEED}
			steps.append(step)
		elif info.has(idx):
			var ci: Dictionary = info[idx]
			steps.append({"kind": "course", "idx": idx, "label": str(ci.get("title", "")), "value": float(ci.get("value", 0.0)), "tone": str(ci.get("tone", "info")), "subject": ci.get("subject")})
	var slines: Array = summary.get("lines") if summary.get("lines") is Array else []
	for line in slines:
		var l: Dictionary = line if line is Dictionary else {}
		var txt := str(l.get("text", ""))
		if str(l.get("type", "")) == "habit" and txt.contains("习惯点亮"):
			steps.append({"kind": "banner", "tone": "hobby", "text": txt})
		elif str(l.get("type", "")) == "negative" and txt.contains("固化"):
			steps.append({"kind": "banner", "tone": "bad", "text": txt})
	return steps


# ============ V12 天/周两级结算（§7 分工总表——T1.5：weekAccum 五键+reviewGain 输入换源） ============
## 周累计合并（Σ 量类 / max 盘面峰值类 / OR 组合类——D13 构造断言锚）
func week_accumulate(state: Dictionary, summary: Dictionary) -> void:
	var wa: Dictionary = state.weekAccum if state.weekAccum is Dictionary else _empty_week_accum()
	wa.totalExp = r1(float(_or0(wa.get("totalExp"))) + float(_or0(summary.get("totalExp"))))
	wa.spGain = r1(float(_or0(wa.get("spGain"))) + float(_or0(summary.get("spGain"))))
	wa.thinkingGain = r1(float(_or0(wa.get("thinkingGain"))) + float(_or0(summary.get("thinkingGain"))))
	wa.logicGain = r1(float(_or0(wa.get("logicGain"))) + float(_or0(summary.get("logicGain"))))
	wa.mathThinkGain = r1(float(_or0(wa.get("mathThinkGain"))) + float(_or0(summary.get("mathThinkGain"))))
	wa.morningPlaced = float(_or0(wa.get("morningPlaced"))) + float(_or0(summary.get("morningPlaced")))
	wa.negPlacedCount = float(_or0(wa.get("negPlacedCount"))) + float(_or0(summary.get("negPlacedCount")))
	wa.exclaimCount = float(_or0(wa.get("exclaimCount"))) + float(_or0(summary.get("exclaimCount")))
	wa.mathBoostCount = maxf(float(_or0(wa.get("mathBoostCount"))), float(_or0(summary.get("mathBoostCount")))) # 课格类峰值=本周单日最大（课格驻留，V11 一次扫描同值）
	wa.langAccCount = maxf(float(_or0(wa.get("langAccCount"))), float(_or0(summary.get("langAccCount"))))
	wa.posNeighborCount = maxf(float(_or0(wa.get("posNeighborCount"))), float(_or0(summary.get("posNeighborCount"))))
	wa.engAdjCount = maxf(float(_or0(wa.get("engAdjCount"))), float(_or0(summary.get("engAdjCount"))))
	wa.playCells = maxf(float(_or0(wa.get("playCells"))), float(_or0(summary.get("playCells"))))
	if summary.get("comboOk"):
		wa.comboOk = true
	var gb: Dictionary = wa.get("gainsBySubject") if wa.get("gainsBySubject") is Dictionary else {}
	var gains: Dictionary = summary.get("gains") if summary.get("gains") is Dictionary else {}
	for s in SUBJECT_IDS:
		gb[s] = r1(float(_or0(gb.get(s))) + float(_or0(gains.get(s))))
	wa.gainsBySubject = gb
	var sd: Dictionary = wa.get("statDelta") if wa.get("statDelta") is Dictionary else {}
	var sum_sd: Dictionary = summary.get("statDelta") if summary.get("statDelta") is Dictionary else {}
	for k in STAT_KEYS:
		sd[k] = r1(float(_or0(sd.get(k))) + float(_or0(sum_sd.get(k))))
	wa.statDelta = sd
	state.weekAccum = wa


## 周结 pseudo summary：weekAccum 合成（公式输入换源 §7.3；evaluate_quest/apply_daily 原函数消费，公式一字不动）
func _week_summary_of(state: Dictionary) -> Dictionary:
	var wa: Dictionary = state.weekAccum if state.weekAccum is Dictionary else _empty_week_accum()
	var gb_full: Dictionary = {}
	for s0 in SUBJECT_IDS:
		gb_full[s0] = float(_or0((wa.get("gainsBySubject") if wa.get("gainsBySubject") is Dictionary else {}).get(s0)))
	return {
		"round": state.round, "weekEvent": state.weekEvent,
		"weekCourses": (state.get("weekCourses", []) if state.get("weekCourses") is Array else []).duplicate(),
		"gains": gb_full,
		"totalExp": float(_or0(wa.get("totalExp"))),
		"spGain": float(_or0(wa.get("spGain"))),
		"spBonus": 0.0,
		"statDelta": (wa.get("statDelta") if wa.get("statDelta") is Dictionary else {}).duplicate(),
		"thinkingGain": float(_or0(wa.get("thinkingGain"))),
		"logicGain": float(_or0(wa.get("logicGain"))),
		"reviewGain": 0.0, # settle_week 在 evaluate 后按 weekAccum 重算（§7.3）
		"lines": [], "expMod": 1.0, "effEff": 0.0, "spring": false,
		"habits": [], "personalities": [], "playCounts": {}, "cellInfo": {}, "placedCount": 0,
		"mathThinkGain": float(_or0(wa.get("mathThinkGain"))),
		"morningPlaced": float(_or0(wa.get("morningPlaced"))),
		"exclaimCount": float(_or0(wa.get("exclaimCount"))),
		"mathBoostCount": float(_or0(wa.get("mathBoostCount"))),
		"langAccCount": float(_or0(wa.get("langAccCount"))),
		"negPlacedCount": float(_or0(wa.get("negPlacedCount"))),
		"posNeighborCount": float(_or0(wa.get("posNeighborCount"))),
		"engAdjCount": float(_or0(wa.get("engAdjCount"))),
		"playCells": float(_or0(wa.get("playCells"))),
		"comboOk": wa.get("comboOk") == true,
	}


## V12：天结数值类入账（经验/SP/思考/逻辑/状态——§7.1 天结算管；评价分/任务/counters/习惯=周级）
func apply_daily_day(state: Dictionary, summary: Dictionary) -> void:
	for s in SUBJECT_IDS:
		state.exp[s] = r1(float(state.exp[s]) + float(_or0(summary.gains.get(s))))
	state.sp = r1(float(state.sp) + float(_or0(summary.get("spGain"))))
	state.thinking = clamp(r1(float(state.thinking) + float(_or0(summary.get("thinkingGain")))), 0.0, 100.0)
	state.logic = clamp(r1(_or0(state.get("logic")) + _or0(summary.get("logicGain"))), 0.0, 100.0)
	var sd: Dictionary = summary.get("statDelta") if summary.get("statDelta") is Dictionary else {}
	for k in STAT_KEYS:
		state.stats[k] = clamp(r1(float(state.stats[k]) + float(_or0(sd.get(k)))), 0.0, 100.0)
	# V14 T8：心理侧写随真实行为轻量更新（不参与既有经验公式；只影响后续文案/结局轴）
	var vals: Dictionary = state.get("values") if state.get("values") is Dictionary else {"achievement": 50.0, "freedom": 50.0, "connection": 50.0}
	var study_n := 0
	var play_n := 0
	var social_n := 0
	for i in v2_behavior_cells(state):
		var b = state.board[i].get("behavior")
		if b == null:
			continue
		var bid := str(b.get("id", ""))
		if ["listen", "notes", "homework", "review", "answer"].has(bid):
			study_n += 1
		if ["play", "hobbyact", "sleep", "sports"].has(bid):
			play_n += 1
		if ["handup", "chatBeh", "help"].has(bid):
			social_n += 1
	vals.achievement = clamp(r1(float(vals.get("achievement", 50.0)) + study_n * 0.4 - maxf(0.0, float(state.stats.stress) - 70.0) * 0.05), 0.0, 100.0)
	vals.freedom = clamp(r1(float(vals.get("freedom", 50.0)) + play_n * 0.5 - study_n * 0.1), 0.0, 100.0)
	vals.connection = clamp(r1(float(vals.get("connection", 50.0)) + social_n * 0.6), 0.0, 100.0)
	state.values = vals
	var mood := float(state.stats.get("mood", 50.0))
	var stress := float(state.stats.get("stress", 50.0))
	state.happiness = clamp(r1(float(state.get("happiness", 50.0)) + (mood - 50.0) * 0.04 - (stress - 50.0) * 0.03 + play_n * 0.2), 0.0, 100.0)
	if float(vals.get("achievement", 50.0)) >= 65.0 and float(vals.get("connection", 50.0)) >= 60.0:
		state.selfId = "既努力又有人陪的我"
	elif float(vals.get("achievement", 50.0)) >= 65.0:
		state.selfId = "一步一步变强的我"
	elif float(vals.get("freedom", 50.0)) >= 65.0:
		state.selfId = "按自己的节奏生活的我"
	else:
		state.selfId = "还在探索自己的我"


## V12：周结流程应用（apply_daily 的周级子集；V12 主链用本函数——数值类 exp/sp/thinking/逻辑/状态由天结按摊派
## 入账，周结不重复；评价分/任务奖励/周键翻转/counters/习惯 track/三能力/负面固化/prep 保留 V11 逐位语义）
func apply_week_flows(state: Dictionary, summary: Dictionary) -> void:
	var wc_ev2: Dictionary = state.weekEvent if state.weekEvent is Dictionary else {}
	if not wc_ev2.is_empty() and wc_ev2.get("choices") is Array: # 选项化事件数值 fx：周结消费一次（V11 每周一次语义）
		var chosen_id3: String = str(state.weekChoice.get("chosen")) if (state.get("weekChoice") is Dictionary and state.weekChoice.get("chosen")) else str((wc_ev2.choices as Array)[0].id)
		var wopt2: Dictionary = {}
		for o in wc_ev2.choices:
			if str(o.get("id")) == chosen_id3:
				wopt2 = o
				break
		if wopt2.is_empty() and not (wc_ev2.choices as Array).is_empty():
			wopt2 = wc_ev2.choices[0]
		# 托管/旧档没有选项时，和默认奖励共用同一分支，不把故事卡在当前步。
		if not wopt2.is_empty() and (not (state.get("weekChoice") is Dictionary) or state.weekChoice.get("chosen") == null):
			_record_chain_choice(state, str(wc_ev2.id), wopt2)
		var wfx2: Dictionary = wopt2.get("fx") if wopt2.get("fx") is Dictionary else {}
		if float(_or0(wfx2.get("mood"))):
			state.stats.mood = clamp(r1(float(state.stats.mood) + float(wfx2.mood)), 0.0, 100.0)
		if float(_or0(wfx2.get("stress"))):
			state.stats.stress = clamp(r1(float(state.stats.stress) + float(wfx2.stress)), 0.0, 100.0)
		if float(_or0(wfx2.get("stamina"))):
			state.stats.stamina = clamp(r1(float(state.stats.stamina) + float(wfx2.stamina)), 0.0, 100.0)
		if float(_or0(wfx2.get("eff"))):
			state.stats.efficiency = clamp(r1(float(state.stats.efficiency) + float(wfx2.eff)), 0.0, 100.0)
		if float(_or0(wfx2.get("think"))):
			state.thinking = clamp(r1(float(state.thinking) + float(wfx2.think)), 0.0, 100.0)
		if float(_or0(wfx2.get("sp"))):
			state.sp = r1(float(state.sp) + float(wfx2.sp))
		if float(_or0(wfx2.get("classBond"))):
			state.counters.classBond = float(_or0(state.counters.get("classBond"))) + float(wfx2.classBond)
	state.review = r1(float(state.get("review", 0.0)) + float(summary.get("reviewGain", 0.0))) # B36/V11 M3：评价分入账（周结一次）
	if state.energyRounds > 0:
		state.energyRounds -= 1.0
	state.pendingSpMult = 1.0
	if _or0(state.get("sarsWeeks")) > 0.0: # V10.2 sars：本周已按停课结算，剩余停课周数 -1
		state.sarsWeeks = _or0(state.get("sarsWeeks")) - 1.0
	if summary.get("pendingMathMult"):
		var gmath: Dictionary = summary.get("gains") if summary.get("gains") is Dictionary else {}
		state.exp.math = r1(float(state.exp.math) + float(_or0(gmath.get("math"))) * (float(summary.pendingMathMult) - 1.0)) # 任务奖励：数学强化（按周累计差额）
	if summary.get("pendingEngMult"):
		var geng: Dictionary = summary.get("gains") if summary.get("gains") is Dictionary else {}
		state.exp.english = r1(float(state.exp.english) + float(_or0(geng.get("english"))) * (float(summary.pendingEngMult) - 1.0)) # V10.2 任务奖励：英语角
	var placed_ids: Array = []
	for i in v2_behavior_cells(state):
		var b = state.board[i].get("behavior")
		if b != null:
			placed_ids.append(b.id)
	if placed_ids.has("listen") or placed_ids.has("homework"):
		state.counters.listenHomework = _or0(state.counters.get("listenHomework")) + 1.0
	if placed_ids.has("handup"):
		state.counters.handupPlaced = _or0(state.counters.get("handupPlaced")) + 1.0
	if placed_ids.has("notes"):
		state.counters.notesPlaced = _or0(state.counters.get("notesPlaced")) + 1.0
	if placed_ids.has("homework"):
		state.counters.homeworkPlaced = _or0(state.counters.get("homeworkPlaced")) + 1.0 # B37：A3-N01 交叉学习 unlock 独立计数
	state.counters.mathThink = r1(_or0(state.counters.get("mathThink")) + _or0(summary.get("mathThinkGain")))
	state.counters.morningPlaced = _or0(state.counters.get("morningPlaced")) + _or0(summary.get("morningPlaced"))
	if state.get("equippedMethods", []).has("contest"):
		state.counters.contestEvents = _or0(state.counters.get("contestEvents")) + 1.0
	state.counters.calmStreak = _or0(state.counters.get("calmStreak")) + 1.0 if state.stats.stress <= 50.0 else 0.0
	var sleep_n37 := 0
	var neg_n37 := 0
	for i2 in v2_behavior_cells(state):
		var b2 = state.board[i2].get("behavior")
		if b2 == null:
			continue
		if str(b2.id) == "sleep":
			sleep_n37 += 1
		if not (BEHAVIORS.get(str(b2.id), {}).get("positive", false)):
			neg_n37 += 1
	if sleep_n37 > 0:
		state.genericTrack.nap = _or0(state.genericTrack.get("nap")) + float(sleep_n37)
	if neg_n37 == 0:
		state.genericTrack.digitalDetox = _or0(state.genericTrack.get("digitalDetox")) + 1.0
	var mem_gain := 0.0
	if placed_ids.has("morning"):
		mem_gain += 1.0
	if placed_ids.has("eveningReview"):
		mem_gain += 1.0
	if v2_method_equipped(state, "kewai") or v2_method_equipped(state, "gongdian"):
		mem_gain += 0.5
	var lrn_gain := 0.0
	var rh37: Dictionary = state.counters.get("recipeHits") if state.counters.get("recipeHits") is Dictionary else {}
	if not rh37.is_empty():
		lrn_gain += 1.0
	if _or0(state.get("equipSwappedFlag")) > 0.0:
		lrn_gain += 1.0
	state.memory = clamp(r1(_num(state.get("memory")) + mem_gain), 0.0, 100.0)
	state.learning = clamp(r1(_num(state.get("learning")) + lrn_gain), 0.0, 100.0)
	if state.get("weekCourses", []).has("self"):
		state.genericTrack.review = _or0(state.genericTrack.get("review")) + 1.0
	var sports_plays := 0
	for i in range(25):
		var c: Dictionary = state.board[i]
		if c.kind == "play" and c.content == "sports":
			sports_plays += 1
	if sports_plays > 0:
		state.genericTrack.exercise = _or0(state.genericTrack.get("exercise")) + sports_plays
	var grind_n := 0
	for i in range(25):
		var c2: Dictionary = state.board[i]
		if c2.kind == "play" and c2.content == "grind":
			grind_n += 1
	var sleep_n := 0
	for i in v2_behavior_cells(state):
		var b3 = state.board[i].get("behavior")
		if b3 != null and b3.id == "sleep":
			sleep_n += 1
	state.counters.nightStreak = _or0(state.counters.get("nightStreak")) + 1.0 if grind_n >= 2 else 0.0
	state.counters.earlySleepStreak = _or0(state.counters.get("earlySleepStreak")) + 1.0 if sleep_n >= 1 else 0.0
	if not state.negativeHabits.has("nightOwl") and _or0(state.counters.get("nightStreak")) >= 2.0:
		state.negativeHabits.append("nightOwl")
		state.counters.nightStreak = 0.0
		state.roundNotes.append({"type": "negative", "text": "💢 负面固化：「熬夜成瘾」——效率 -5%，连续 3 周早睡可自愈", "tone": "bad"})
	elif state.negativeHabits.has("nightOwl") and _or0(state.counters.get("earlySleepStreak")) >= 3.0:
		var nh: Array = []
		for h in state.negativeHabits:
			if h != "nightOwl":
				nh.append(h)
		state.negativeHabits = nh
		state.counters.earlySleepStreak = 0.0
		state.thinking = clamp(r1(float(state.thinking) + 2.0), 0.0, 100.0)
		state.roundNotes.append({"type": "negative", "text": "🌅 连续 3 周早睡：「熬夜成瘾」自愈，转化为思考 +2", "tone": "gain"})
	var play_cells: Array = []
	for i in range(25):
		if state.board[i].kind == "play":
			play_cells.append(i)
	var unreplaced := 0
	for i in play_cells:
		if state.board[i].get("replacedBy") == null:
			unreplaced += 1
	if not play_cells.is_empty() and unreplaced >= ceil(float(play_cells.size()) / 2.0):
		state.counters.playHeavyStreak = _or0(state.counters.get("playHeavyStreak")) + 1.0
	else:
		state.counters.playHeavyStreak = 0.0
	var has_neg := false
	var landing: Array = state.get("behaviorLanding") if state.get("behaviorLanding") is Array else []
	for idx in landing:
		var b4 = state.board[idx].get("behavior")
		if b4 != null and BEHAVIORS.get(b4.id, {}).get("positive") == false:
			has_neg = true
			break
	if not has_neg and state.stats.stress <= 50.0 and state.stats.mood >= 50.0 and float(state.prep) < PREP_MAX:
		state.prep = float(state.prep) + 1.0
		summary.prepGain = 1.0
		state.roundNotes.append({"type": "prep", "text": "🎒 学习准备度 +%s（%s/%s）：本周无负向行为、压力≤50、心情≥50" % [str(int(state.prep)), str(int(state.prep)), str(int(PREP_MAX))], "tone": "gain"})


# V14 T11：连续数日的可解释行为才揭示性格。标签不加减考试分，也不是心理诊断。
const HIDDEN_TRAITS := {
	"focused": {"name": "专注型", "days": 5, "hint": "连续五天安排了听讲、笔记或作业，习惯把注意力收回手头的事。"},
	"curious": {"name": "追问者", "days": 4, "hint": "连续四天举手发言或读课外书，对没弄明白的事情会再问一步。"},
	"restKeeper": {"name": "节奏守护者", "days": 4, "hint": "连续四天为运动或休息留出位置，懂得恢复也是一天的正事。"},
	"connector": {"name": "同伴型", "days": 4, "hint": "连续四天在盘面或事件里与人交流，比起独自扛，更愿意找搭档。"},
	"explorer": {"name": "兴趣探索者", "days": 4, "hint": "连续四天投入爱好或课外阅读，会给课表之外的好奇心留位置。"},
	"balancedDay": {"name": "平衡安排者", "days": 5, "hint": "连续五天兼顾课业和休息，习惯把两件重要的事都排进日程。"},
	"hardDriver": {"name": "紧绷的冲刺者", "days": 3, "hint": "连续三天在高压下仍把时间排给学习。很能扛，但也值得给自己留一点余地。"},
}


func _observe_traits(state: Dictionary, events: Array) -> void:
	var behavior_ids := {}
	var play_ids := {}
	for cell in state.board:
		if cell.get("behavior") is Dictionary:
			var id := str(cell.behavior.id)
			behavior_ids[id] = int(behavior_ids.get(id, 0)) + 1
		if cell.kind == "play" or cell.kind == "interest":
			play_ids[str(cell.content) if cell.kind == "play" else "hobbyact"] = true
	var study := int(behavior_ids.get("listen", 0)) + int(behavior_ids.get("notes", 0)) + int(behavior_ids.get("homework", 0))
	var rest: bool = behavior_ids.has("sleep") or play_ids.has("sports") or state.get("dayKind") == "rest"
	var interest: bool = play_ids.has("hobbyact") or play_ids.has("reading")
	var signals := {
		"focused": study >= 3,
		"curious": behavior_ids.has("handup") or play_ids.has("reading"),
		"restKeeper": rest,
		"connector": behavior_ids.has("chatBeh") or state.get("bondEventToday", false) == true,
		"explorer": interest,
		"balancedDay": study >= 2 and rest,
		"hardDriver": study >= 3 and not rest and float(state.stats.stress) >= 70.0,
	}
	var progress: Dictionary = state.get("traitProgress") if state.get("traitProgress") is Dictionary else {}
	var found: Array = state.get("hiddenTraits") if state.get("hiddenTraits") is Array else []
	for id in HIDDEN_TRAITS:
		if found.has(id):
			continue
		progress[id] = int(progress.get(id, 0)) + 1 if signals[id] else 0
		var trait_def: Dictionary = HIDDEN_TRAITS[id]
		if int(progress[id]) >= int(trait_def.days):
			found.append(id)
			events.append({"type": "traitDiscovered", "id": id, "text": "🪞 自我发现 · %s：%s" % [trait_def.name, trait_def.hint]})
	state.traitProgress = progress
	state.hiddenTraits = found


func trait_names(ids: Array) -> String:
	var names := PackedStringArray()
	for id in ids:
		if HIDDEN_TRAITS.has(id):
			names.append(str(HIDDEN_TRAITS[id].name))
	return "、".join(names)


func _knowledge_delta(before: Dictionary, after: Dictionary) -> Dictionary:
	var gains := {}
	for subject in SUBJECT_IDS:
		var delta := r1(float(after[subject]) - float(before[subject]))
		if delta != 0.0:
			gains[subject] = delta
	return gains


## 天结算（每天 1 次；share=(1/weekDays)×WEEK_SCALE≈0.38——D3/D7 断言主体；天结纯读不算 rng，考试日判卷除外）
func settle_day(state: Dictionary, rng: Callable) -> Dictionary:
	if state.settled:
		return {"ok": false, "error": "今天已经结算过了"}
	if has_unplaced_negative(state):
		return {"ok": false, "error": "负向手牌必须放置后才能结算（正向可弃）"}
	var events: Array = []
	# B36/V11 M4：linkPick 联动候选未选 → 静默选选项 0（「未选默认第一项」既有语义；sim/parity 零改动）
	var lco: Dictionary = state.get("pendingChoiceOptions") if state.get("pendingChoiceOptions") is Dictionary else {}
	if str(lco.get("id", "")) == "linkPick" and (lco.get("options") is Array) and not (lco.options as Array).is_empty():
		apply_choice(state, str((lco.options as Array)[0].id))
	var summary := compute_daily(state, daily_share_of(state), true)
	var before: Dictionary = state.exp.duplicate()
	apply_daily_day(state, summary)
	week_accumulate(state, summary)
	var kind := str(state.get("dayKind", ""))
	summary.examKnowledgeGains = {}
	if kind == "monthly" or kind == "final" or kind == "placement":
		var before_judge: Dictionary = state.exp.duplicate()
		var note0 := (state.roundNotes as Array).size()   # V14 快赢批 QW2：判卷前锚——判卷产物全在其后
		_exam_day_judge(state, rng, events) # 考试日：判卷+学力快照+排名反馈+弱科标记（抽题走注入 rng）
		summary.examKnowledgeGains = _knowledge_delta(before_judge, state.exp)
		# V14 快赢批 QW2：放榜演出数据线。根因——判卷发生在 compute_daily 拷 lines 之后，逐科出分/学力快照
		# 结构性进不了 summary.lines，剧场横幅永远被 setup 期滞留 event 线（如「📖 学期开学」）占用。
		# 修法——纯展示追加（不回写 roundNotes、不动任何数值；sim 读 gains/knowledgeGains 字段，零平衡）：
		# ① 逐科聚合线（examKnowledgeGains ≤9 条，净增科才进 band，不逐题轰炸）②判卷产物中的
		# 📊 学力快照 / 🔖 弱科复盘 / 🎓 成绩收口（逐题行不进 band）。
		if summary.get("lines") is Array:
			var exam_name := str({"monthly": "月考", "final": "期末", "placement": "分班考"}.get(kind, kind))
			for subject in summary.examKnowledgeGains:
				var g_sub := str(subject)
				summary.lines.append({"type": "exam", "subject": g_sub,
					"text": "%s %s·%s：+%s 经验" % [str(SUBJECTS[g_sub].icon), exam_name, str(SUBJECTS[g_sub].name), to_fixed(float(summary.examKnowledgeGains[subject]), 0)],
					"tone": "gain"})
			for i in range(note0, (state.roundNotes as Array).size()):
				var n: Dictionary = state.roundNotes[i]
				var n_text := str(n.get("text", ""))
				if str(n.get("type", "")) == "exam" and (n_text.begins_with("📊") or n_text.begins_with("🔖") or n_text.begins_with("🎓")):
					summary.lines.append(n.duplicate())
	if kind == "rest":
		state.stats.stamina = clamp(r1(float(state.stats.stamina) + 5.0), 0.0, 100.0) # 周日喘息日恢复（§15.8.5）
		state.stats.stress = clamp(r1(float(state.stats.stress) - 3.0), 0.0, 100.0)
		summary.statDelta.stamina = r1(float(_or0(summary.statDelta.get("stamina"))) + 5.0)
		summary.statDelta.stress = r1(float(_or0(summary.statDelta.get("stress"))) - 3.0)
		summary.totalExp = float(summary.get("totalExp", 0.0))
	# V12 批 2 §15.1.2：冲动未应对=「冲动压了一天」（小额心情 -1+负面累积 weekAccum.negPlacedCount；已应对 fx 已在 compute_daily 落账）
	# 登记项修复组5（§5.2 burnout 供给锚·焦虑面）：未应对再加压力 +2+周计数 weekAccum.impulseUnhandled
	# （现实立意：回避的冲动不会消失，滞留成焦虑——周线在 settle_week 接 burnout 判定）
	var ic_end: Dictionary = state.get("impulseChoice") if state.get("impulseChoice") is Dictionary else {}
	if not ic_end.is_empty() and ic_end.get("chosen") == null:
		# V15 D2-A：连续未应对曲线化——首日 +2.0，此后 ×1.5/日（封顶 9；回避的冲动滚雪球）
		state.impulseUnhandledStreak = float(_or0(state.get("impulseUnhandledStreak"))) + 1.0
		var stress_hit: float = minf(IMPULSE_UNHANDLED_STRESS_CAP, IMPULSE_UNHANDLED_STRESS * pow(IMPULSE_UNHANDLED_STRESS_CURVE, float(int(state.impulseUnhandledStreak) - 1)))
		state.stats.mood = clamp(r1(float(state.stats.mood) - 1.0), 0.0, 100.0)
		summary.statDelta.mood = r1(float(_or0(summary.statDelta.get("mood"))) - 1.0)
		state.stats.stress = clamp(r1(float(state.stats.stress) + stress_hit), 0.0, 100.0)
		summary.statDelta.stress = r1(float(_or0(summary.statDelta.get("stress"))) + stress_hit)
		state.weekAccum.negPlacedCount = float(_or0(state.weekAccum.get("negPlacedCount"))) + 1.0
		state.weekAccum.impulseUnhandled = float(_or0(state.weekAccum.get("impulseUnhandled"))) + 1.0
		state.roundNotes.append({"type": "impulse", "text": "⚡ 冲动压了一天（心情 -1，压力 +%s）" % str(r1(stress_hit)), "tone": "bad"})
	else:
		state.impulseUnhandledStreak = 0.0 # V15 D2-A：应对/无冲动日=滞留清零
	_settle_interest_class(state, summary)
	_observe_traits(state, events)
	# V12 批 2 §15.2.3：昨日快照写入（明日状态格零 rng 映射输入——期待感 #6 前后日耦合）
	var grace_end: float = 0.0
	var ifx_end = state.get("impulseFx")
	if ifx_end is Dictionary and ifx_end.get("fx") is Dictionary:
		grace_end = _or0(ifx_end.get("fx", {}).get("stateGrace"))
	state.prevDaySnap = {"mood": float(state.stats.mood), "stamina": float(state.stats.stamina), "stress": float(state.stats.stress), "unionBond": 1.0 if float(_or0(state.get("bondEventToday"))) > 0.0 else 0.0, "grace": grace_end}
	state.bondEventToday = false
	state.impulseChoice = null
	state.impulseFx = null
	state.absorbMovesThisDay = 0.0
	state.stateCellKind = null
	state.counters.daySettles = float(_or0(state.counters.get("daySettles"))) + 1.0 # 探针/成就钩子（§9.1）
	summary.knowledgeGains = _knowledge_delta(before, state.exp)
	state.lastSummary = summary
	state.lastSteps = null # 日结盘面使用本次实算记录；lastSteps 仍留给周结。
	state.settled = true
	# 系统副本（gen/long uid "s"）天结即弃不回池（D7）：次日日摇重摇覆盖，uid 不复用
	var day_lines: Array = ((summary.get("lines") as Array) if summary.get("lines") is Array else []).slice(0, 3)
	state.sessionLog.append({"round": "%d-%d" % [int(state.round), int(state.dayIndex)], "title": "第 %d 周 第 %d 天 · 天结算" % [int(state.round), int(state.dayIndex)], "lines": day_lines, "summary": {"totalExp": summary.totalExp, "spGain": summary.spGain, "statDelta": summary.statDelta, "thinkingGain": summary.thinkingGain, "gains": summary.gains}})
	return {"ok": true, "summary": summary, "events": events}


## 周结算（每周 1 次，周五天结后由 advance 并入推进——不单独停顿，§15.10.5 达标杠杆）：
## 习惯点亮/负面固化/配方评估/任务/评价分（读 weekAccum）/周薪/burnout 周线/回池——公式逐位照 V11（D13）
# ============ V14 T8：周结心理侧写卡（纯读零 rng——变体按整周状态哈希确定性抽样，不扰动下游 rng 流） ============
func psych_profile_lines(state: Dictionary) -> Array:
	var vals: Dictionary = state.get("values") if state.get("values") is Dictionary else {"achievement": 50.0, "freedom": 50.0, "connection": 50.0}
	var ach := float(vals.get("achievement", 50.0))
	var free := float(vals.get("freedom", 50.0))
	var conn := float(vals.get("connection", 50.0))
	var hap := float(state.get("happiness", 50.0))
	var stress := float(state.stats.get("stress", 0.0))
	var pers: Array = get_personalities(state)
	var pers_ids: Array = []
	for p in pers:
		pers_ids.append(str(p.get("id", "")))
	# 变体抽样：确定性状态哈希（同 seed 同周同状态 → 同文案；跨周随数值变化 → 换文案）
	var pick := func(pool: Array) -> String:
		var h := int(js_round(float(state.get("round", 0.0)) * 7.0 + hap * 3.0 + ach + free * 2.0 + conn + stress * 0.5))
		return str(pool[absi(h) % pool.size()])
	var finds: Array = []
	if stress >= 70.0:
		var tip: String = pick.call(["连轴转的弦绷得太紧——下周至少留两格空白给自己喘口气。", "身体在报警：把一节复习换成体育或玩耍，效率反而回来。"])
		if pers_ids.has("sunny"):
			tip = pick.call(["约同学操场打一局，笑完再回来学。", "压力快见顶——阳光少年的回血方式：动起来。"])
		elif pers_ids.has("nerd"):
			tip = pick.call(["高压周：把「必须全对」换成「错题本 +2 条」。", "弦太紧——用番茄钟切开休息，别硬撑。"])
		finds.append("🌡️ 压力 %d——%s" % [int(stress), tip])
	if hap < 40.0:
		finds.append("💔 幸福感 %d——%s" % [int(hap), str(pick.call([
			"这周笑得有点少：留一格给爱好活动，别把日子全卖给课表。",
			"心情低水位：下周把玩耍格摆在课表旁，邻接也能回血。"]))])
	if ach >= 65.0 and free <= 40.0:
		finds.append("🎯 成就 %d / 自由 %d——%s" % [int(ach), int(free), str(pick.call([
			"成绩在涨，但你是被课表推着走的：给自己留一格「想干什么就干什么」。",
			"目标感很强，自由感在掉——下周的空白格，留一张给兴趣。"]))])
	if conn <= 35.0:
		finds.append("👥 联结 %d——%s" % [int(conn), str(pick.call([
			"和同学的联结有点淡：举手发言或一起值日，比想象中回血。",
			"一个人扛久了——约同学打个球、借个笔记，羁绊也是资源。"]))])
	if free >= 65.0 and ach <= 45.0:
		finds.append("🎈 自由 %d / 成就 %d——%s" % [int(free), int(ach), str(pick.call([
			"过得轻松，但方向感在流失：下周给一个小目标（比如弱科 +5）。",
			"舒服的日子要有锚：挑一科想赢的，认真摆一周。"]))])
	if finds.is_empty():
		finds.append("😊 幸福感 %d——%s" % [int(hap), str(pick.call([
			"这周节奏不错：保持住，把好状态攒成习惯。",
			"状态在线：可以试着冲一档更高的目标。"]))])
	var out: Array = []
	var traits := trait_names(state.get("hiddenTraits", []))
	var identity := str(state.get("selfId", ""))
	if not traits.is_empty():
		identity += " · " + traits
	out.append({"type": "psych", "text": "🪞 心理侧写 · 「%s」" % identity, "tone": "hobby"})
	for i in range(mini(2, finds.size())):
		out.append({"type": "psych", "text": str(finds[i]), "tone": "hobby"})
	return out


func settle_week(state: Dictionary, rng: Callable) -> Array:
	var events: Array = []
	var pseudo := _week_summary_of(state)
	accumulate_habits(state, events) # 习惯点亮/升档（周五盘面扫描一次=V11 频率；每日吸收=批 2 HABIT_ABSORB）
	accumulate_negative_habits(state, events)
	eval_recipes(state, events) # B37 D0：配方评估（周级）
	evaluate_quest(state, pseudo, events) # 任务（输入=weekAccum 合成，公式不动）
	# B36/V11 M3 评价分：公式不变、输入换源 weekAccum（§7.3/D13 逐位断言锚）
	pseudo.reviewGain = r1(2.0 + float(_or0(state.weekAccum.get("totalExp"))) * 0.04
		+ (1.0 if float(_or0(state.weekAccum.get("negPlacedCount"))) == 0.0 else 0.0)
		+ minf(2.0, float(_or0(state.weekAccum.get("exclaimCount"))) * 0.5))
	apply_week_flows(state, pseudo) # 周级流程（评价分入账/任务奖励/周键翻转/counters/习惯 track/三能力/负面固化/prep——V11 语义逐位；exp/sp/状态数值类天结已按摊派入账，不重复）
	check_method_unlocks(state, rng, events)
	check_logic_unlocks(state, events)
	state.counters.weekClears = 0.0
	state.lastSteps = settle_steps(state, pseudo) # B28：周结演出数据（天结轻放对比）
	state.lastSummary = pseudo
	reclaim_hand(state) # V11 R11-2：结算后手牌/盘上行为回池
	var wk_lines: Array = pseudo.get("lines") if pseudo.get("lines") is Array else []
	state.sessionLog.append({"round": state.round, "title": "第 %s 周 · 周结算" % str(int(state.round)), "lines": wk_lines.slice(0, 6), "summary": {"totalExp": pseudo.totalExp, "spGain": pseudo.spGain, "statDelta": pseudo.statDelta, "thinkingGain": pseudo.thinkingGain, "gains": pseudo.gains}})
	# 登记项修复组5（§5.2 burnout 供给锚·周缓冲）：周末压力均值回归（向 15 回归 15%——V11 压力经济
	# 有周级回落带，V13 天循环换源后缺失；无回落=压力棘轮，任何供给锚都会推全员穿线）
	state.stats.stress = clamp(r1(float(state.stats.stress) + (15.0 - float(state.stats.stress)) * 0.15), 0.0, 100.0)
	# V12 R12-1 透支暗线：压力 ≥50 或体力 ≤35 的周 +1（封顶 7）——B27 阈值照用
	if float(state.stats.stress) >= 50.0 or float(state.stats.stamina) <= 35.0:
		state.burnout = minf(7.0, float(_or0(state.get("burnout"))) + 1.0)
	# V15 D2-C：负面滞留——本周有负向落盘未清（weekAccum.negPlacedCount>0）→ 周结再 +1（清除走 -1 泄压阀）
	if float(_or0(state.weekAccum.get("negPlacedCount"))) > 0.0:
		state.burnout = minf(7.0, float(_or0(state.get("burnout"))) + NEG_STALL_BURNOUT)
	# V11 R11-6 周薪：V12 学期制锚=每学年第 4 周（sem1 W4，§15.8.4：6 次/世 vs V11 5-6 次同带——round 为学期内周号，
	# round%4 会变每学期 1 次=12 次/世双倍 SP 通胀，故挂学年半判定）
	if int(state.round) == 4 and int(_or0(state.get("unitIndex"))) % 2 == 0:
		state.sp = r1(float(state.sp) + 20.0)
		state.roundNotes.append({"type": "event", "text": "💰 阶段周薪 +20 积分（每学年第 4 周发放）", "tone": "gain"})
	if int(state.round) == 4 and int(_or0(state.get("unitIndex"))) % 2 == 0:
		events.append({"type": "shopHint"}) # 商城跟随周薪节拍（SHOP_EVERY 学期制重锚）
	# 翻周键（原 advance 开头周级段——日推进不再触碰）：配方当周 fx/消耗品周记录/佩戴轮换标记/腺苷债结算/一次性 debuff
	state.recipeFx = null
	state.usedItemsWeek = []
	state.aimPlaceUsedWeek = false # V15 D4-B：定向落位每周 1 次，翻周重置
	state.equipSwappedFlag = 0.0
	if _or0(state.get("nextWeekStamina")) != 0.0:
		state.stats.stamina = clamp(r1(float(state.stats.stamina) + _or0(state.nextWeekStamina)), 0.0, 100.0)
		state.nextWeekStamina = 0.0
	state.eyedropUsed = false
	state.milkUsed = false
	# V14 T8：周结心理侧写卡——2-3 条「状态结论+建议」入 roundNotes（存档留痕）+ psychProfile 事件（剧场带演出）
	var psych_lines := psych_profile_lines(state)
	for pl in psych_lines:
		state.roundNotes.append(pl)
		events.append({"type": "psychProfile", "text": str(pl.get("text", ""))})
	return events


## 考试日判卷（批 1 轻量路径，红线：spin_exam_board/compute_exam_round 结构零动——批 2 B 档两层模型重做）：
## 每考题格抽题判卷（对题该科经验 +1/题）+9 科学力快照+排名反馈（rankSwing 叙事落地）+月考弱科标记（§15.5/E9）
func _exam_day_judge(state: Dictionary, rng: Callable, events: Array) -> void:
	var kind := str(state.get("dayKind", ""))
	var names := {"monthly": "月考", "final": "期末", "placement": "分班考"}
	var q_cells: Array = []
	for i in range(25):
		if state.board[i].kind == "question":
			q_cells.append(i)
	var hit_n := 0
	for idx in q_cells:
		var subject := str(state.board[idx].content)
		if not SUBJECT_IDS.has(subject):
			continue
		# 批 2 B 档（§15.11.5）：月考判卷换 p_确认 公式（K=该科 exp/7.3 快照；难度档 0；roll 走注入 rng 可 mock——存量判定链零重写）
		var k_snap := minf(100.0, float(state.exp.get(subject, 0.0)) / EXAM_SNAP_K_SCALE)
		var hit: bool = float(rng.call()) < clampf(EXAM_CONFIRM_P_BASE + EXAM_CONFIRM_P_SLOPE * k_snap / 100.0, EXAM_CONFIRM_P_FLOOR, EXAM_CONFIRM_P_CEIL)
		if hit:
			hit_n += 1
			state.exp[subject] = r1(float(state.exp.get(subject, 0.0)) + 1.0)
		state.roundNotes.append({"type": "exam", "text": "%s %s·%s：%s" % [str(SUBJECTS[subject].icon), str(names.get(kind, kind)), str(SUBJECTS[subject].name), "答对（+1 经验）" if hit else "答错"], "tone": "gain" if hit else "info"})
	# 学力快照（9 科 exp 分档+排名；快照式不发新经验——§15.5①）
	var total := 0.0
	var lv_parts: Array = []
	var lowest := {"s": "", "v": 1e18}
	var sch := schedule_of(state)
	for s in SUBJECT_IDS:
		var v := float(state.exp.get(s, 0.0))
		total += v
		lv_parts.append("%s Lv%s" % [str(SUBJECTS[s].name), str(level_of_exp(v))])
		if _or0(sch.get(s)) > 0.0 and v < float(lowest.v):
			lowest = {"s": s, "v": v}
	var rank: Dictionary = rank_by_ratio(state, (SENIOR_TIERS if str(state.stageId).begins_with("senior") else GRADE_TIERS), total, 900.0) # 学力快照排名表（初中 grades/高中 senior）
	var r0 := float(_or0(state.get("lastTierRank")))
	var rank_now := float(rank.get("rank", 0.0))
	var rank_note := ""
	if rank_now > r0 and r0 > 0.0 or (r0 == 0.0 and rank_now >= 2.0):
		state.stats.mood = clamp(r1(float(state.stats.mood) + 3.0), 0.0, 100.0) # 排名↑心情 +3（§15.5③）
		rank_note = "（排名↑ 心情 +3）"
	elif rank_now < r0 or (r0 >= 2.0 and rank_now < 2.0):
		state.stats.stress = clamp(r1(float(state.stats.stress) + 2.0), 0.0, 100.0) # 排名↓压力 +2
		rank_note = "（排名↓ 压力 +2）"
	state.roundNotes.append({"type": "exam", "text": "📊 学力快照：%s · 总分 %s/900 · %s%s" % ["、".join(lv_parts), to_fixed(total, 0), str(rank.get("name", "-")), rank_note], "tone": "info"})
	# 月考弱科标记：最弱在修科 → 下周该科经验 +5%（「考后复盘指向复习」教育闭环；E9 断言锚）
	if kind == "monthly" and str(lowest.s) != "":
		state.weakSubjectTag = str(lowest.s)
		state.weakSubjectWeek = float(int(state.round) + 1)
		state.roundNotes.append({"type": "exam", "text": "🔖 月考复盘：%s 是弱科——下周该科经验 +5%%" % str(SUBJECTS[lowest.s].name), "tone": "info"})
	# 期末/分班考产分+收口评估（T1.7 期末学期收口；对齐 V11 midterm/placement tier 链——留级面不变）：
	# 评估点=初一学年末(S2 期末,examType midterm,对齐 V11 初一考试轮)+高一 S7 分班考(placement,对齐 V11 placement)；
	# 其余期末=学期收口快照(无 tier 评估,=V11 初二/高二「无考试直接升学」同构)。批 2 B 档判卷精化,批 3 数值复测。
	if kind == "final" or kind == "placement":
		var eval_year := false
		var exam_type := ""
		var day_full := 0.0
		if kind == "placement":
			eval_year = true
			exam_type = "placement"
			day_full = 450.0 # V11 placement 满分口径(9 科×300×1/6 周)
		elif str(state.stageId) == "junior_y1" and int(_or0(state.get("unitIndex"))) == 1:
			eval_year = true # 初一下(S2)学年末=V11 midterm 评估点
			exam_type = "midterm"
			day_full = 500.0 # V11 midterm 满分口径(5 科×300×2/6 周)
		if eval_year:
			if not (state.get("finalScores") is Dictionary):
				state.finalScores = {}
			if not (state.get("finalSubjects") is Array):
				state.finalSubjects = []
			var per_q := 100.0 if kind == "placement" else 60.0
			for idx in q_cells:
				var subj := str(state.board[idx].content)
				if not SUBJECT_IDS.has(subj):
					continue
				# 批 2 B 档：期末/分班考判卷换 p_确认 公式（K=该科 exp/7.3 快照；roll 走注入 rng 可 mock——mock 必成功判定链语义不变）
				var k_snap2 := minf(100.0, float(state.exp.get(subj, 0.0)) / EXAM_SNAP_K_SCALE)
				var hit_p: float = clampf(EXAM_CONFIRM_P_BASE + EXAM_CONFIRM_P_SLOPE * k_snap2 / 100.0, EXAM_CONFIRM_P_FLOOR, EXAM_CONFIRM_P_CEIL)
				if rng.call() < hit_p:
					state.finalScores[subj] = r1(float(_or0(state.finalScores.get(subj))) + per_q)
				if not state.finalSubjects.has(subj):
					state.finalSubjects.append(subj)
			var fsub: Array = state.finalSubjects
			var fscore: Dictionary = state.finalScores
			for s7 in fsub:
				fscore[s7] = float(_or0(fscore.get(s7))) # 全科补零（0 分科也要进 compute_result 的 scores 访问面）
			var ftotal := 0.0
			for s5 in fsub:
				ftotal += float(_or0(fscore.get(s5)))
			var day_no_f := 2 if kind == "final" else 1
			var day2_now: bool = kind == "final" and _final_day_no_now(state) == 2
			if day2_now or kind == "placement":
				# 期末=2 天判卷累计完(day2 无条件收口——分数只决定 tier,不决定是否收口);分班考=1 天即收口
				var res: Dictionary
				if exam_type == "placement":
					# 分班考：senior 档表直评（无留级面——3 题小样本不作留级闸；分班考语义=schoolBonus 分班档，批 4 卡片化）
					var ranked_p: Dictionary = rank_by_ratio(state, SENIOR_TIERS, ftotal, day_full)
					res = {"examType": "placement", "examSubjects": fsub.duplicate(), "total": r1(ftotal), "full": day_full,
						"scores": fscore.duplicate(), "fullScore": FULL_SCORE, "stats": state.stats.duplicate(),
						"tier": ranked_p.tier, "nextTier": ranked_p.nextTier, "spLeft": float(state.sp), "answered": 0.0, "examRounds": 1.0,
						"rawTotal": r1(ftotal), "rawBySubject": fscore.duplicate()}
				else:
					var mock_exam := {"examType": exam_type, "examSubjects": fsub, "scores": fscore, "examFull": day_full, "examRounds": 2.0}
					var keep_phase := str(state.phase)
					var keep_exam = state.get("exam")
					var keep_subj = state.get("examSubjects")
					var keep_full = state.get("examFull")
					var keep_type = state.get("examType")
					state.exam = mock_exam
					state.examSubjects = fsub
					state.examFull = day_full
					state.examType = exam_type
					res = compute_result(state) # 期末 midterm：grades 表（留级面保留——V11 初一考试轮同构）
					state.exam = keep_exam
					state.examSubjects = keep_subj
					state.examFull = keep_full
					state.examType = keep_type
					state.phase = keep_phase
				state.finalResult = res
				state.finalScores = {}
				state.finalSubjects = []
				var tr: Dictionary = res.get("tier") if res.get("tier") is Dictionary else {}
				state.roundNotes.append({"type": "exam", "text": "🎓 %s成绩：%s（总分 %s/%s）——学期结转" % [str({"midterm": "期末", "placement": "分班考"}[exam_type]), str(tr.get("name", "-")), to_fixed(ftotal, 0), to_fixed(day_full, 0)], "tone": "gain" if float(tr.get("rank", 0.0)) >= 1.0 else "bad"})
				events.append({"type": "examDayResult", "kind": kind, "tier": str(tr.get("name", "")), "total": r1(ftotal)})
				return
	if kind == "final":
		state.roundNotes.append({"type": "exam", "text": "🎓 期末收口：学期成绩已出，学期结转即到来", "tone": "gain"})
	events.append({"type": "examDayResult", "kind": kind, "hits": hit_n, "total": r1(total)})


func settle_round(state: Dictionary, rng: Callable) -> Dictionary:
	if state.settled:
		return {"ok": false, "error": "本周已经结算过了"}
	if has_unplaced_negative(state):
		return {"ok": false, "error": "负向手牌必须放置后才能结算（正向可弃）"}
	if state.phase == "daily":
		return settle_day(state, rng) # V12 日循环：日常结算=天结算（周结由 advance 在周五天结后并入推进，§15.10.5）
	if state.phase == "exam":
		var summary := compute_exam_round(state, rng)
		apply_exam(state, summary)
		state.lastSummary = summary
		state.settled = true
		reclaim_hand(state) # V11 R11-2：结算后手牌/盘上行为回池
		state.sessionLog.append({"round": state.round, "title": "第 %s 周 · 期末作答" % str(int(state.round)), "lines": summary.lines, "summary": {"totalGain": summary.totalGain, "totalAfter": summary.totalAfter, "gainBySubject": summary.gainBySubject, "statDelta": summary.statDelta}})
		return {"ok": true, "summary": summary, "events": []}
	return {"ok": false, "error": "当前阶段无法结算"}


# 拉杆天结后按休息 / 学业 / 人际三类各抽一张；效果仅应用一次，作为明天的起点。
const DAY_PLAN_OPTIONS := [
	[["早点睡", "体力 +4、压力 -2", {"stamina": 4, "stress": -2}], ["散步再回家", "心情 +3、压力 -3", {"mood": 3, "stress": -3}]],
	[["订正一道错题", "思考 +2、体力 -1", {"think": 2, "stamina": -1}], ["先做明天的提纲", "效率 +3、压力 +1", {"efficiency": 3, "stress": 1}]],
	[["找同桌聊一聊", "心情 +3、羁绊 +1", {"mood": 3, "classBond": 1}], ["给朋友回一封信", "幸福感 +2、羁绊 +1", {"happiness": 2, "classBond": 1}]],
]


func make_day_plan(state: Dictionary, rng: Callable) -> Dictionary:
	if state.get("settled") != true or state.get("phase") != "daily" or state.get("pendingChoiceOptions") is Dictionary:
		return {}
	var options: Array = []
	for i in range(DAY_PLAN_OPTIONS.size()):
		var group: Array = DAY_PLAN_OPTIONS[i]
		var n := mini(group.size() - 1, floori(float(rng.call()) * group.size()))
		var option: Array = group[n]
		options.append({"id": "day_%d_%d" % [i, n], "label": option[0], "desc": option[1], "fx": option[2]})
	state.pendingChoiceOptions = {"id": "dayPlan", "options": options}
	return day_plan_event(options)


func day_plan_event(options: Array) -> Dictionary:
	return {"type": "choice", "id": "dayPlan", "title": "明天怎么开始？", "text": "今天已结算。选一张安排卡，带着它进入下一天。", "options": options}


func _apply_day_plan(state: Dictionary, option: Dictionary) -> void:
	var effects: Dictionary = option.fx
	var snap: Dictionary = state.get("prevDaySnap") if state.get("prevDaySnap") is Dictionary else {}
	for key in effects:
		var delta := float(effects[key])
		if key in STAT_KEYS:
			state.stats[key] = clampf(r1(float(state.stats[key]) + delta), 0.0, 100.0)
			if snap.has(key):
				snap[key] = state.stats[key]
		elif key == "classBond":
			state.counters.classBond = _or0(state.counters.get("classBond")) + delta
			snap.unionBond = 1.0
		elif key in ["think", "happiness"]:
			var field := "thinking" if key == "think" else "happiness"
			state[field] = clampf(r1(float(state.get(field, 50.0 if key == "happiness" else 0.0)) + delta), 0.0, 100.0)
	state.prevDaySnap = snap


func next_round(state: Dictionary, rng: Callable) -> Dictionary:
	if not state.settled:
		return {"ok": false, "error": "请先结算本周"}
	var pending: Variant = state.get("pendingChoiceOptions")
	if pending is Dictionary and pending.get("id") == "dayPlan":
		return {"ok": false, "error": "请先选择明天的安排"}
	return advance(state, rng)


func start_daily(state: Dictionary, rng: Callable) -> Array:
	var events: Array = []
	var unit := unit_of(state)
	state.phase = "daily"
	state.round = 1.0
	state.maxRound = _or(unit.get("weeks"), 8.0)
	state.sessionLog = []
	state.shop = null
	state.usedClearing = false
	state.posDryStreak = 0.0
	state.springTripActive = false
	state.settled = false
	state.awaitingOffer = false
	state.offer = null
	state.awaitingHabitOffer = false
	state.habitOffer = null
	state.lastSummary = null
	state.lastSteps = null
	state.hand = []
	state.dayIndex = 1.0
	state.finalResult = null # V12：unit 切换清收口结果（防跨学期泄漏）
	for e in setup_week(state, rng): # V12 日循环：unit 起=周一起（周设置；round=周号，dayIndex=1）
		events.append(e)
	return events


func end_daily(state: Dictionary, rng: Callable) -> Array:
	var events: Array = []
	state.sessionLog.append({
		"round": "转换", "title": "本局结束",
		"lines": [{"type": "stat", "text": "📚 知识经验、积分、背包与方法直接带入下一局；自然恢复改到学段结束（体力 +10 / 压力 -8 / 心情 +8）", "tone": "stat"}],
		"summary": null,
	})
	var stg := stage_of(state)
	var next_idx: int = int(_or0(state.get("unitIndex"))) + 1
	if next_idx < stg.units.size():
		state.unitIndex = next_idx
		var unit: Dictionary = stg.units[next_idx]
		# V11 R11-3：高三日常第 4 周结束 → 一模选择事件卡（零 rng；每经过触发一次）
		if str(state.stageId) == "senior_y3" and next_idx == 1:
			events.append(yimo_card_event())
		if unit.kind == "exam":
			for e in start_exam(state, rng):
				events.append(e)
		else:
			state.phase = "daily"
			events.append({"type": "newDaily", "dailyIndex": next_idx})
			for e in start_daily(state, rng):
				events.append(e)
		return events
	for e in finish_stage(state):
		events.append(e)
	return events


func finish_stage(state: Dictionary) -> Array:
	var events: Array = []
	var stg := stage_of(state)
	var unit: Dictionary = stg.units[int(_or0(state.get("unitIndex")))]
	if not unit.is_empty() and unit.kind == "exam" and state.phase == "exam":
		state.result = compute_result(state)
		events.append({"type": "examFinished", "result": state.result})
		if unit.get("examType") == "gaokao":
			state.stageAfter = "ending"
	elif state.get("finalResult") is Dictionary and not (state.finalResult as Dictionary).is_empty():
		# V12 日循环：期末/分班考=天循环考试日收口（_exam_day_judge 已产 tier）——学年末直接用该结果（留级/选校档链对齐 V11）
		state.result = state.finalResult
		state.finalResult = null
		events.append({"type": "examFinished", "result": state.result})
	else:
		state.result = stage_report(state)
		events.append({"type": "stageFinished", "result": state.result})
	state.phase = "result"
	state.stageAfter = stg.after.type if stg.get("after") is Dictionary else "stage"
	state.shop = null
	return events


# ============ 抽取 / 移除 / 消耗品 ============
func draw_method_pick(state: Dictionary, rng: Callable):
	var owned: Array = state.get("methods", [])
	var equipped: Array = state.get("equippedMethods", [])
	var cands: Array = []
	for m in owned:
		if float(m.lv) < float(METHODS[m.id].maxLv):
			cands.append({"id": m.id, "w": 6.0 if equipped.has(m.id) else 4.0})
	if cands.is_empty():
		return null
	var total := 0.0
	for c in cands:
		total += float(c.w)
	var x: float = rng.call() * total
	var pick: Dictionary = cands[cands.size() - 1]
	for c in cands:
		x -= float(c.w)
		if x <= 0.0:
			pick = c
			break
	return pick.id


func draw_behavior_pick(state: Dictionary, rng: Callable) -> Dictionary:
	var is_exam: bool = state.phase == "exam"
	var pool: Array = state.exam.pool if is_exam else state.habitPool
	if pool.size() >= OUTER_SLOTS:
		return {"ok": false, "needReplace": true, "error": "池子已满 12 张，请在池子里选一张替换"}
	if rng.call() < METHOD_OFFER_RATE:
		var mid = draw_method_pick(state, rng)
		if mid != null:
			var cur = null
			for m in state.methods:
				if m.id == mid:
					cur = m
					break
			cur.progress = _or0(cur.get("progress")) + 1.0
			var ev: Dictionary
			if float(cur.progress) >= method_up_need(float(cur.lv)) and not method_recipe_gate_ok(state, mid, int(float(cur.lv)) + 1):
				cur.progress = minf(float(cur.progress), method_up_need(float(cur.lv)))  # B37：Lv4/Lv5 配方门
				ev = {"type": "methodProgress", "id": mid, "progress": cur.progress, "gateBlocked": true}
			elif float(cur.progress) >= method_up_need(float(cur.lv)):
				cur.lv = float(cur.lv) + 1.0
				cur.progress = 0.0
				ev = {"type": "methodUp", "id": mid, "lv": cur.lv, "byDraw": true}
			else:
				ev = {"type": "methodProgress", "id": mid, "progress": cur.progress}
			return {"ok": true, "method": true, "event": ev}
	var weights: Dictionary = ANSWER_OFFER_W if is_exam else BEHAVIOR_OFFER_W
	var all: Array = ANSWER_POOL if is_exam else BEHAVIOR_POOL
	var neg_habits: Array = state.get("negativeHabits", [])
	var week_ev: Dictionary = state.get("weekEvent") if state.get("weekEvent") is Dictionary else {}
	var pos_mod: float = (0.5 if float(state.stats.mood) < 30.0 else 1.0) * (0.5 if week_ev.get("id") == "rebel" else 1.0) * (0.9 if neg_habits.has("distract") else 1.0)
	var weighted: Array = []
	for b in all:
		var w: float = _or(weights.get(b.id), 10.0)
		var is_neg: bool = (b.kind == "negative") if is_exam else (not b.positive)
		weighted.append({"b": b, "w": w * (1.0 if is_neg else pos_mod)})
	var total := 0.0
	for wv in weighted:
		total += float(wv.w)
	var x: float = rng.call() * total
	var pick: Dictionary = weighted[weighted.size() - 1]
	for wv in weighted:
		x -= float(wv.w)
		if x <= 0.0:
			pick = wv
			break
	var id: String = pick.b.id
	var new_uid: String = ""
	if is_exam:
		new_uid = "a" + str(int(state.nextUid))
		pool.append({"uid": new_uid, "id": id})
	else:
		new_uid = "h" + str(int(state.nextUid))
		pool.append({"uid": new_uid, "id": id, "tier": 1.0})
	state.nextUid = float(state.nextUid) + 1.0
	return {"ok": true, "id": id, "uid": new_uid, "event": {"type": "pick", "kind": state.phase, "id": id}} # V15 D4-B：+uid（定向落位选格用）


func complete_draw_replace(state: Dictionary, uid, rng: Callable) -> Dictionary:
	if state.get("pendingPick") == null:
		return {"ok": false, "error": "没有待完成的抽取"}
	var pool: Array = state.exam.pool if state.phase == "exam" else state.habitPool
	var idx := -1
	for i in range(pool.size()):
		if pool[i].uid == uid:
			idx = i
			break
	if idx < 0:
		return {"ok": false, "error": "找不到要替换的行为"}
	pool.pop_at(idx)
	state.pendingPick = null
	var r := draw_behavior_pick(state, rng)
	if not r.ok:
		state.pendingPick = {"kind": "draw"}
		return r
	return r


func pool_of(state: Dictionary) -> Array:
	# V12 B21 修复：数组不得走 _or 真值判断——GDScript 空数组为 falsy，池清空时 _or 会返回临时数组，
	# reclaim/抽卡写入临时副本全部丢失（web JS 空数组为 truthy，无此问题）→ 结局分叉的根因
	if state.phase == "exam":
		if state.get("exam") is Dictionary and state.exam.get("pool") is Array:
			return state.exam.pool
		return []
	if not (state.get("habitPool") is Array):
		state.habitPool = []
	return state.habitPool


func pool_def(state: Dictionary, id: String) -> Dictionary:
	return ANSWER_BEHAVIORS.get(id, {}) if state.phase == "exam" else BEHAVIORS.get(id, {})


func is_negative_copy(state: Dictionary, copy: Dictionary) -> bool:
	var def := pool_def(state, copy.id)
	return def.get("kind") == "negative" if state.phase == "exam" else not def.get("positive")


## V11 R11-2 手牌制：抽走的副本可能还在手牌或已放上盘面（不在池里）——三处查找，删除即永删（不再回池）
func remove_negative_copy(state: Dictionary, uid) -> Dictionary:
	var pool := pool_of(state)
	var idx := -1
	for i in range(pool.size()):
		if pool[i].uid == uid:
			idx = i
			break
	var hand_ref: Dictionary = {}
	var hand: Array = state.get("hand") if state.get("hand") is Array else []
	if idx < 0:
		for c in hand:
			if c.uid == uid:
				hand_ref = c
				break
	var board_ref: Dictionary = {}
	for ci in v2_behavior_cells(state):
		var b = state.board[ci].get("behavior")
		if b != null and b.uid == uid:
			board_ref = b
			break
	if idx < 0 and hand_ref.is_empty() and board_ref.is_empty():
		return {"ok": false, "error": "池子里找不到这张行为"}
	var copy: Dictionary = pool[idx] if idx >= 0 else (hand_ref if not hand_ref.is_empty() else board_ref)
	if not is_negative_copy(state, copy):
		return {"ok": false, "error": "只能移除负向行为"}
	# V11 R11-2：错题本永删——池中同 uid 副本一并移除（不再回池）
	if idx >= 0:
		pool.pop_at(idx)
	if not hand_ref.is_empty():
		var nh2: Array = []
		for c in hand:
			if c.uid != uid:
				nh2.append(c)
		state.hand = nh2
	for ci in v2_behavior_cells(state):
		var b = state.board[ci].get("behavior")
		if b != null and b.uid == uid:
			state.board[ci].behavior = null
	state.counters.weekClears = _or0(state.counters.get("weekClears")) + 1.0
	state.counters.clears = _or0(state.counters.get("clears")) + 1.0
	var cured = null
	var src2 = _neg_by_source(copy.id)
	var still_has := false
	for c in pool:
		if c.id == copy.id:
			still_has = true
			break
	if not still_has:
		var post_hand: Array = state.get("hand") if state.get("hand") is Array else []
		for c in post_hand:
			if c.id == copy.id:
				still_has = true
				break
	if not still_has:
		for ci in v2_behavior_cells(state):
			var b2 = state.board[ci].get("behavior")
			if b2 != null and b2.id == copy.id:
				still_has = true
				break
	if src2 != null and state.negativeHabits.has(src2.id) and not still_has:
		var nh: Array = []
		for x in state.negativeHabits:
			if x != src2.id:
				nh.append(x)
		state.negativeHabits = nh
		state.negativeTrack[copy.id] = 0.0
		cured = src2.id
		state.thinking = clamp(r1(float(state.thinking) + 2.0), 0.0, 100.0)
	state.burnout = maxf(0.0, float(_or0(state.get("burnout"))) - NEG_CLEAR_BURNOUT_RELIEF) # V15 D2-C：主动清负=泄压（错题本/订正贴/吞噬卡同源）
	return {"ok": true, "copy": copy, "cured": cured}


func use_sticker(state: Dictionary, uid) -> Dictionary:
	if state.settled:
		return {"ok": false, "error": "本回合已经结算"}
	if state.phase != "daily" and state.phase != "exam":
		return {"ok": false, "error": "当前阶段不能使用"}
	if float(state.consumables.sticker) <= 0.0:
		return {"ok": false, "error": "没有错题订正贴了（小卖部 25 学习点/张）"}
	var r := remove_negative_copy(state, uid)
	if not r.ok:
		return r
	state.consumables.sticker = float(state.consumables.sticker) - 1.0
	var events: Array = [{"type": "sticker", "id": r.copy.id, "kind": state.phase}]
	if r.cured != null:
		events.append({"type": "negCured", "id": r.cured})
	return {"ok": true, "events": events}


func use_mindcard(state: Dictionary, uid) -> Dictionary:
	if state.settled:
		return {"ok": false, "error": "本回合已经结算"}
	if float(state.consumables.mindcard) <= 0.0:
		return {"ok": false, "error": "没有心魔吞噬卡了（商城 60 积分）"}
	var r := remove_negative_copy(state, uid)
	if not r.ok:
		return r
	state.consumables.mindcard = float(state.consumables.mindcard) - 1.0
	state.thinking = clamp(r1(float(state.thinking) + 2.0), 0.0, 100.0)
	var events: Array = [{"type": "sticker", "id": r.copy.id, "kind": state.phase, "mindcard": true}]
	if r.cured != null:
		events.append({"type": "negCured", "id": r.cured})
	events.append({"type": "mindcard", "think": 2.0})
	return {"ok": true, "events": events}


func use_checkup(state: Dictionary) -> Dictionary:
	if float(state.consumables.checkup) <= 0.0:
		return {"ok": false, "error": "没有体检卡了（商城 40 积分）"}
	state.consumables.checkup = float(state.consumables.checkup) - 1.0
	state.stats.stamina = clamp(r1(float(state.stats.stamina) + 15.0), 0.0, 100.0)
	state.stats.brain = clamp(r1(float(state.stats.brain) + 15.0), 0.0, 100.0)
	state.stats.stress = clamp(r1(float(state.stats.stress) - 15.0), 0.0, 100.0)
	return {"ok": true, "events": [{"type": "checkup"}]}


func use_sprint_card(state: Dictionary, subject: String) -> Dictionary:
	if state.phase != "exam":
		return {"ok": false, "error": "只能在考试中使用"}
	if state.settled:
		return {"ok": false, "error": "今天已结算，请明天再用"} # V13 日循环：settled 门=天结（考试 6 天连打，次日用=下一考试天）
	if float(state.consumables.sprint) <= 0.0:
		return {"ok": false, "error": "没有考前冲刺卡了（商城 30 积分）"}
	if not SUBJECT_IDS.has(subject):
		return {"ok": false, "error": "未知科目"}
	state.consumables.sprint = float(state.consumables.sprint) - 1.0
	state.exam.sprintSubject = subject
	state.exam.sprintMult = 1.2
	return {"ok": true, "events": [{"type": "prepSprint", "subject": subject, "mult": 1.2}]}


func use_quest_refresh(state: Dictionary, rng: Callable) -> Dictionary:
	if float(state.consumables.questRefresh) <= 0.0:
		return {"ok": false, "error": "没有任务刷新券了（商城 20 积分）"}
	if state.get("questOffer") == null and state.get("quest") == null:
		return {"ok": false, "error": "本周没有任务可刷新"}
	state.consumables.questRefresh = float(state.consumables.questRefresh) - 1.0
	state.questOffer = null
	state.quest = null
	var events := draw_quest_offer(state, rng)
	events.append({"type": "questRefresh"})
	return {"ok": true, "events": events}


func use_talk(state: Dictionary) -> Dictionary:
	if float(state.consumables.talk) <= 0.0:
		return {"ok": false, "error": "没有谈心次数了（商城 25 积分）"}
	state.consumables.talk = float(state.consumables.talk) - 1.0
	state.stats.stress = clamp(r1(float(state.stats.stress) - 5.0), 0.0, 100.0)
	state.stats.mood = clamp(r1(float(state.stats.mood) + 5.0), 0.0, 100.0)
	# B37：谈心计「当周用过」（R32 崩溃干预配方条件输入）
	if not state.get("usedItemsWeek") is Array:
		state.usedItemsWeek = []
	state.usedItemsWeek.append("talk")
	return {"ok": true, "events": [{"type": "talk"}]}


func use_method_clear(state: Dictionary, uid, _rng: Callable) -> Dictionary:
	if state.settled:
		return {"ok": false, "error": "本回合已经结算"}
	if state.phase != "daily" and state.phase != "exam":
		return {"ok": false, "error": "当前阶段不能使用错题本"}
	if not state.get("equippedMethods", []).has("cuotiben"):
		return {"ok": false, "error": "错题本未佩戴（主菜单「学习方法」里佩戴）"}
	if state.usedClearing:
		return {"ok": false, "error": ("错题本本场已经用过了" if state.phase == "exam" else "错题本本局已经用过了")}
	var r := remove_negative_copy(state, uid)
	if not r.ok:
		return r
	state.usedClearing = true
	var events: Array = [{"type": "clear", "from": r.copy.id, "kind": state.phase}]
	if r.cured != null:
		events.append({"type": "negCured", "id": r.cured})
	return {"ok": true, "events": events}


func use_prep_sprint(state: Dictionary, subject: String) -> Dictionary:
	if state.phase != "exam":
		return {"ok": false, "error": "只能在期末考试中使用"}
	if state.settled:
		return {"ok": false, "error": "今天已结算，请明天再用"} # V13 日循环：settled 门=天结
	if state.get("examPrepUsed"):
		return {"ok": false, "error": "本场冲刺已经用过了"}
	if not SUBJECT_IDS.has(subject):
		return {"ok": false, "error": "未知科目"}
	if _or0(state.get("prep")) < PREP_SPRINT_COST:
		return {"ok": false, "error": "准备度不足（需 %s，当前 %s）" % [str(int(PREP_SPRINT_COST)), str(int(_or0(state.get("prep"))))]}
	state.prep = float(state.prep) - PREP_SPRINT_COST
	state.examPrepUsed = true
	state.exam.sprintSubject = subject
	# V11 R11-1：高三冲刺窗口——资源冲突（额外体力/压力代价）
	if str(state.stageId) == "senior_y3":
		state.stats.stamina = clamp(r1(float(state.stats.stamina) - 5.0), 0.0, 100.0)
		state.stats.stress = clamp(r1(float(state.stats.stress) + 3.0), 0.0, 100.0)
	return {"ok": true, "events": [{"type": "prepSprint", "subject": subject}]}


func use_lock_ticket(state: Dictionary) -> Dictionary:
	if state.settled:
		return {"ok": false, "error": "今天已经结算"}
	if state.phase != "daily":
		return {"ok": false, "error": "只能在日常局使用"}
	# V11 R11-1：初二三章锁格免费化——每周 1 次免费（不耗券）
	if str(state.stageId) == "junior_y2": # V12 §15.9.2：章锁免费化=初二分化章（原 junior_y23）
		if state.get("weekLockUsed"):
			return {"ok": false, "error": "本周免费锁格已用（1 次/周）"}
		state.weekLockUsed = true
	else:
		if _or0(state.consumables.get("lockticket")) <= 0.0:
			return {"ok": false, "error": "没有锁定券了（商城 20 积分/张）"}
		state.consumables.lockticket = float(state.consumables.lockticket) - 1.0
	state.lockTicketActive = true
	state.usedLockOrReroll = true
	return {"ok": true, "events": [{"type": "lockTicket"}]}


## V11 R11-1：高一章课表自选——每周 1 次免费换 1 门课（章外不可用）
func swap_course(state: Dictionary, from: String, to: String) -> Dictionary:
	if str(state.stageId) != "senior_y1":
		return {"ok": false, "error": "换课仅高一章开放"}
	if state.get("weekSwapUsed"):
		return {"ok": false, "error": "本周换课已用（1 次/周）"}
	var sch := schedule_of(state)
	if float(_or(sch.get(from), 0.0)) <= 0.0:
		return {"ok": false, "error": "课表里没有这门课"}
	if not SUBJECT_IDS.has(to):
		return {"ok": false, "error": "未知科目"}
	state.weekSwapUsed = true
	var ovr: Dictionary = state.get("courseOverride") if state.get("courseOverride") is Dictionary else {}
	ovr[from] = to
	state.courseOverride = ovr
	state.counters.swapCount = float(_or0(state.counters.get("swapCount"))) + 1.0
	return {"ok": true}


func reroll_board(state: Dictionary, rng: Callable) -> Dictionary:
	if state.settled:
		return {"ok": false, "error": "今天已经结算"} # V13 日循环：settled 门=天结
	if state.phase != "daily" and state.phase != "exam":
		return {"ok": false, "error": "当前阶段不能重摇"}
	# B36/V11 M1 加转扣费链：免费 1 次/天（V12 §7.4 日化）→ 重摇券（积分消费口）→ 评价分付费（每周上限 EXTRA_SPIN_PAID_CAP，真周保留）
	var paid := false
	if state.phase == "daily":
		if _or0(state.get("rerollsThisDay")) > 0.0: # V12 §7.4：免费加转 1 次/天
			state.rerollsThisDay = float(state.rerollsThisDay) - 1.0
		elif float(state.consumables.reroll) > 0.0:
			state.consumables.reroll = float(state.consumables.reroll) - 1.0
		elif float(state.get("paidSpinsThisWeek", 0.0)) < float(EXTRA_SPIN_PAID_CAP) and float(state.get("review", 0.0)) >= EXTRA_SPIN_REVIEW_COST:
			state.paidSpinsThisWeek = float(state.get("paidSpinsThisWeek", 0.0)) + 1.0
			state.review = r1(float(state.review) - EXTRA_SPIN_REVIEW_COST)
			paid = true
		else:
			var cap_txt := "" if float(state.get("paidSpinsThisWeek", 0.0)) < float(EXTRA_SPIN_PAID_CAP) else "（本周付费加转已到上限 %d 次）" % int(EXTRA_SPIN_PAID_CAP)
			return {"ok": false, "error": "没有加转次数了：今天免费 1 次 → 重摇券 → 评价分 %s/次%s" % [to_fixed(EXTRA_SPIN_REVIEW_COST, 0), cap_txt]} # V13 日循环：免费配额日化；cap_txt「本周付费上限」真周保留
	else:
		if _or0(state.get("rerollsThisDay")) > 0.0: # V12 §7.4：免费加转 1 次/天
			state.rerollsThisDay = float(state.rerollsThisDay) - 1.0
		elif float(state.consumables.reroll) > 0.0:
			state.consumables.reroll = float(state.consumables.reroll) - 1.0
		else:
			return {"ok": false, "error": "没有重摇次数了（商城 15 积分/张，重摇核心每周 +1）"}
	state.usedLockOrReroll = true
	var events: Array = []
	var note0 := (state.roundNotes as Array).size()   # V14 T3：重排引用重映射锚
	if state.phase == "daily":
		# B36/V11 M1：加转=内容物重摇（课表+玩家行为驻留），不再全盘重摆/重抽课表；
		# 手牌无涉（B27 随机落位制无手牌），不调 reclaim_hand。
		spin_extra_board(state, rng, true)
		state.spin = _or0(state.get("spin")) + 1.0
		state.counters.spinCount = float(_or0(state.counters.get("spinCount"))) + 1.0
		events.append({"type": "reroll"})
		if paid:
			state.roundNotes.append({"type": "event", "text": "🎲 付费加转：评价分 -%s（本周第 %s 次）" % [to_fixed(EXTRA_SPIN_REVIEW_COST, 0), str(int(state.paidSpinsThisWeek))], "tone": "info"})
		# V14 T3 列条纹重排：软内容重摇后归类回位（联动判定按新布局邻接）
		_zone_relayout(state, events, note0)
		# B36/V11 M1+M4：转一定次数后，盘上组合联动产生持久物候选（方法/习惯/评价分 3 选 1）
		_check_link_pick(state, events)
	else:
		reclaim_hand(state) # 考试局重摇 = 整手重来（既有语义不变）
		spin_exam_board(state, rng, events)
		state.spin = _or0(state.get("spin")) + 1.0
		events.append({"type": "reroll"})
	return {"ok": true, "events": events}


# ============ B36/V11 M4 联动选择 ============
## 组合条件（「相邻/组合可相互产生」最小可解释形态）：本周盘面存在某科目课时格，
## 其邻接的正向行为格 ≥2 → 该科已形成联动组合。
func _link_combo_ready(state: Dictionary) -> bool:
	for i in range(25):
		var c: Dictionary = state.board[i]
		if c.kind != "course":
			continue
		var pos_n := 0
		for n in NEIGHBORS[i]:
			var cn: Dictionary = state.board[n]
			if cn.kind == "behavior" and cn.get("behavior") != null:
				var def: Dictionary = BEHAVIORS.get(str(cn.behavior.id), {})
				if def.get("positive", false):
					pos_n += 1
		if pos_n >= 2:
			return true
	return false


## 联动窗口：spinCount % SPIN_LINK_PERIOD == 0 且组合满足 → 弹候选 3 选 1（复用 choice 弹层机制）。
## 未选兜底：settle_round 静默选选项 0（对齐「未选默认第一项」既有语义）。
## V12 批 2 T2.8 重参：Period 3→15（§15.1.1 #9 大件 5-8 次/世）+周 cap 2（linkPickWeekCount，setup_week 清零）。
func _check_link_pick(state: Dictionary, events: Array) -> void:
	if state.get("pendingChoiceOptions") is Dictionary and not (state.pendingChoiceOptions as Dictionary).is_empty():
		return # 已有待选弹卡（周事件/闪回等），不叠加
	var sc := float(_or0(state.counters.get("spinCount")))
	if sc <= 0.0 or int(sc) % SPIN_LINK_PERIOD != 0:
		return
	if float(_or0(state.get("linkPickWeekCount"))) >= 2.0:
		return # 批 2：周 cap 2（弹层频率治理；§15.1.1 #9 频率锚）
	if not _link_combo_ready(state):
		return
	var options: Array = [
		{"id": "linkMethod", "label": "研读方法", "desc": "联动领悟：最低级未满级已解锁方法进度 +1"},
		{"id": "linkHabit", "label": "巩固习惯", "desc": "联动养成：未点亮习惯中累计最高者点数 +1"},
		{"id": "linkReview", "label": "表现加分", "desc": "联动奖励：评价分 +%s" % to_fixed(LINK_REVIEW_REWARD, 0)},
	]
	# B37 D0：本周已达成配方 → 第 4 候选「配方深化」（选了给配方 fx ×1.5 当周强化；不稀释三选一框架）
	if state.get("recipeFx") is Dictionary and not (state.recipeFx as Dictionary).is_empty():
		options.append({"id": "recipeDeepen", "label": "配方深化", "desc": "本周达成配方强化：配方效果 ×1.5（当周）"})
	# V14 快赢批 QW4：尾部追加「明示放弃」——把「不选会怎样」从暗规变明牌（零收益，周 slot 照常消耗）。
	# 结算静默默认仍是选项 0（settle_day 兜底，sim/parity 口径零改动——组5 暂停纪律）
	options.append({"id": "linkSkip", "label": "放弃本次联动", "desc": "本次不取任何候选，记零收益"})
	state.pendingChoiceOptions = {"id": "linkPick", "options": options}
	state.linkPickWeekCount = _or0(state.get("linkPickWeekCount")) + 1.0 # 批 2：周 cap 计数
	state.roundNotes.append({"type": "event", "text": "🔗 盘面联动：内容物组合产生了新机会，选择一项收获", "tone": "hobby"})
	events.append({"type": "choice", "id": "linkPick", "title": "盘面联动", "text": "转盘内容物相互作用产生了持久物候选——选择一项，或明示放弃（今天内不选则默认第一项）", "options": options}) # V13 日循环：兜底挪 settle_day（天结静默选 0），选择窗=今天


# ============ B37/V12 D0 联动配方评估器（数据驱动，RECIPES 36 条） ============
## 周结算时评估（settle_round → compute_daily 前调一次）：达成 → 结算流水具名行（反推性硬验收）
## +counters.recipeHits[配方id]+1 +fx 当周落地（state.recipeFx；考试项累积 state.recipeExamFx 至本场考试）。
## 修炼配方（R33-R36，H5）：备用可达成/效果按半额设计/多数奖熟练度 S（H1）。
func eval_recipes(state: Dictionary, events: Array) -> void:
	if not state.counters.get("recipeHits") is Dictionary:
		state.counters.recipeHits = {}
	var placed_ids: Array = []
	for i in v2_behavior_cells(state):
		var b = state.board[i].get("behavior")
		if b != null and not placed_ids.has(str(b.id)):
			placed_ids.append(str(b.id))
	var bag_ids: Array = []
	var bag: Dictionary = state.get("bag") if state.get("bag") is Dictionary else {}
	for p in bag.get("placed", []) if bag.get("placed") is Array else []:
		if not bag_ids.has(str(p.get("id"))):
			bag_ids.append(str(p.get("id")))
	var used: Array = state.get("usedItemsWeek") if state.get("usedItemsWeek") is Array else []
	var self_tiles := 0.0
	var wco: Array = state.get("weekCourses") if state.get("weekCourses") is Array else []
	for c in wco:
		if c == "self":
			self_tiles += 1.0
	var play_cells := 0
	for i in range(25):
		if state.board[i].kind == "play":
			play_cells += 1
	var rfx: Dictionary = {}
	var exam_fx: Dictionary = state.get("recipeExamFx") if state.get("recipeExamFx") is Dictionary else {}
	for r in RECIPES:
		var ok := true
		for cond in r.conds:
			if not _recipe_cond_ok(state, cond, placed_ids, bag_ids, used, self_tiles, play_cells):
				ok = false
				break
		if not ok:
			continue
		var rname: String = str(r.name)
		var rtip: String = str(r.tip)
		state.roundNotes.append({"type": "recipe", "text": "🔥 配方达成：%s——%s" % [rname, rtip], "tone": "item"})
		events.append({"type": "recipeHit", "id": str(r.id), "name": rname})
		state.counters.recipeHits[str(r.id)] = _or0(state.counters.recipeHits.get(str(r.id))) + 1.0
		var mid := _recipe_method_of(r)
		if mid != "":
			method_gain_epiphany(state, mid, 1.0, events, "配方「%s」达成" % rname)  # H1：在真实组合里用才算练
		var fx: Dictionary = r.get("fx") if r.get("fx") is Dictionary else {}
		for k in fx:
			var v = fx[k]
			match k:
				"think", "brain", "stress", "mood", "efficiency", "stamina":
					rfx[k] = _or0(rfx.get(k)) + float(v)
				"thinkPct":
					rfx["thinkPct"] = _or0(rfx.get("thinkPct")) + float(v)
				"expAllPct":
					rfx["expAllPct"] = _or0(rfx.get("expAllPct")) + float(v)
				"expBy":
					var eb: Dictionary = rfx.get("expBy") if rfx.get("expBy") is Dictionary else {}
					for s in v:
						eb[s] = _or0(eb.get(s)) + float(v[s])
					rfx["expBy"] = eb
				"expBy2":
					rfx["hwAdjPct"] = _or0(rfx.get("hwAdjPct")) + float(v)
				"selfMultAdd":
					rfx["selfMultAdd"] = _or0(rfx.get("selfMultAdd")) + float(v)
				"courseThink":
					var ct: Dictionary = rfx.get("courseThink") if rfx.get("courseThink") is Dictionary else {}
					for s2 in v:
						ct[s2] = _or0(ct.get(s2)) + float(v[s2])
					rfx["courseThink"] = ct
				"methodAdjMultAdd":
					rfx["pomoAdjAdd"] = _or0(rfx.get("pomoAdjAdd")) + float(v.get("add"))
				"nextStamina":
					# 腺苷债语义：下周体力结算（advance 消费 nextWeekStamina），不是当周
					state.nextWeekStamina = _or0(state.get("nextWeekStamina")) + float(v)
				"recalcAdd":
					rfx["recalcAdd"] = _or0(rfx.get("recalcAdd")) + float(v)
				"clearAdd":
					rfx["clearAdd"] = _or0(rfx.get("clearAdd")) + float(v)
				"methodS":
					method_gain_epiphany(state, str(v.get("id")), float(v.get("n")), events, "配方「%s」修炼" % rname)
				"benchSAll":
					for m3 in state.methods:
						if not v2_method_equipped(state, str(m3.id)):
							method_gain_epiphany(state, str(m3.id), float(v), events, "配方「%s」轮换" % rname)
				"examSubjectPct", "examAllPct", "examHardPct":
					exam_fx[k] = v
				_:
					pass
	if not rfx.is_empty():
		state.recipeFx = rfx
	if not exam_fx.is_empty():
		state.recipeExamFx = exam_fx


func _recipe_method_of(r: Dictionary) -> String:
	for cond in r.conds:
		if cond.get("methodEq") != null:
			return str(cond.methodEq)
		if cond.get("methodBench") != null:
			return str(cond.methodBench)
	return ""


## 配方条件求值（数据驱动；输入=本周盘面快照。R29「同课表第 3 周」V11 无驻留周数计数器，
## 操作化为「本周零加转」——登记实施报告）
func _recipe_cond_ok(state: Dictionary, cond: Dictionary, placed_ids: Array, bag_ids: Array, used: Array, self_tiles: float, play_cells: int) -> bool:
	if cond.get("methodEq") != null:
		return v2_method_equipped(state, str(cond.methodEq))
	if cond.get("methodBench") != null:
		var id := str(cond.methodBench)
		return not v2_method_equipped(state, id) and method_lv(state, id) > 0.0
	if cond.get("behaviorPlaced") != null:
		return placed_ids.has(str(cond.get("behaviorPlaced").get("bid")))
	if cond.get("noBehaviorPlaced") != null:
		return not v2_method_equipped(state, str(cond.get("noBehaviorPlaced").get("bid")))
	if cond.get("behaviorAdjCourse") != null:
		var cd: Dictionary = cond.behaviorAdjCourse
		var bid: String = str(cd.get("bid"))
		var minn: float = float(cd.get("min", 1.0))
		var want_course: String = str(cd.get("course", ""))
		var n := 0
		for i in v2_behavior_cells(state):
			var b = state.board[i].get("behavior")
			if b == null or str(b.id) != bid:
				continue
			for nb in NEIGHBORS[i]:
				var c: Dictionary = state.board[nb]
				if c.kind != "course":
					continue
				if want_course != "" and c.content != want_course:
					continue
				n += 1
				break
		return float(n) >= minn
	if cond.get("behaviorAdjCell") != null:
		var bid2: String = str(cond.get("behaviorAdjCell").get("bid"))
		for i2 in v2_behavior_cells(state):
			var b2 = state.board[i2].get("behavior")
			if b2 == null or str(b2.id) != bid2:
				continue
			for nb2 in NEIGHBORS[i2]:
				if state.board[nb2].kind == "course" and state.board[nb2].content == "self":
					return true
		return false
	if cond.get("behaviorAdjTwoCourse") != null:
		var bid3: String = str(cond.get("behaviorAdjTwoCourse").get("bid"))
		var courses := {}
		for i3 in v2_behavior_cells(state):
			var b3 = state.board[i3].get("behavior")
			if b3 == null or str(b3.id) != bid3:
				continue
			for nb3 in NEIGHBORS[i3]:
				var c3: Dictionary = state.board[nb3]
				if c3.kind == "course" and SUBJECT_IDS.has(c3.content):
					courses[c3.content] = true
		return courses.size() >= 2
	if cond.get("itemOwned") != null:
		return bag_ids.has(str(cond.itemOwned))
	if cond.get("usedItem") != null:
		return used.has(str(cond.usedItem))
	if cond.get("selfTilesGe") != null:
		return self_tiles >= float(cond.selfTilesGe)
	if cond.get("playCellsZero") != null:
		return play_cells == 0
	if cond.get("counterGe") != null:
		return _or0(state.counters.get(str(cond.get("counterGe").get("key")))) >= float(cond.get("counterGe").get("v"))
	if cond.get("sameScheduleThirdWeek") != null:
		# 「本周零加转」=未消耗任何加转（免费配额未动 + 无付费加转）；V11 无课表驻留周数计数器（登记实施报告）
		return _or0(state.get("rerollsThisDay")) >= 1.0 and _or0(state.get("paidSpinsThisWeek")) == 0.0 # V12：免费加转 1 次/天
	if cond.get("negHabitActive") != null:
		return state.get("negativeHabits", []).has(str(cond.negHabitActive))
	if cond.get("stressAbove") != null:
		return float(state.stats.stress) > float(cond.stressAbove)
	if cond.get("equipSwapped") != null:
		return _or0(state.get("equipSwappedFlag")) > 0.0
	if cond.get("benchCountGe") != null:
		var bn := 0
		for m2 in state.methods:
			if not v2_method_equipped(state, str(m2.id)):
				bn += 1
		return float(bn) >= float(cond.benchCountGe)
	if cond.get("slotsFull") != null:
		var slots := float(state.get("equipSlots", 3.0))
		return slots >= float(METHOD_SLOTS_CFG.cap) and float(state.get("equippedMethods", []).size()) >= slots
	if cond.get("courseOnBoard") != null:
		return wco_has(state, str(cond.courseOnBoard))
	return false


func wco_has(state: Dictionary, course: String) -> bool:
	for c in state.get("weekCourses", []) if state.get("weekCourses") is Array else []:
		if c == course:
			return true
	return false


func close_shop(state: Dictionary) -> Dictionary:
	var shop: Dictionary = state.get("shop") if state.get("shop") is Dictionary else {}
	if shop.is_empty() or not shop.get("open"):
		return {"ok": false, "error": "商城没有打开"}
	state.shop = null
	return {"ok": true, "events": []}

# ============ 商城 ============
## B36/V11 M3 双币支付：REVIEW_PRICES 商品（装备/扩容/学霸笔记/春游）扣评价分，其余扣积分（消耗品+付费抽取=积分消费口保留）。
## 价签单一来源=REVIEW_PRICES（评价分商品）；积分商品价签仍走 data（items.json 字节门不动）。
func _pay_shop(state: Dictionary, item_id: String, price: float) -> Dictionary:
	var use_review: bool = REVIEW_PRICES.has(item_id)
	var have: float = float(state.get("review", 0.0)) if use_review else float(state.sp)
	var cur: String = "评价分" if use_review else "积分"
	if have < price:
		return {"ok": false, "error": "%s不足（需要 %s，当前 %s）" % [cur, to_fixed(price, 0), to_fixed(have, 0)]}
	if use_review:
		state.review = r1(float(state.get("review", 0.0)) - price)
	else:
		state.sp = r1(float(state.sp) - price)
	return {"ok": true}


# 兴趣班报名后从下周一开始。先腾一格空白，再放惯性卡；不覆盖课表、状态或玩家卡。
func _schedule_interest_class(state: Dictionary) -> void:
	var id := str(state.get("interestClass", ""))
	if not INTEREST_CLASSES.has(id):
		return
	for idx in ZONE_TIME_SLOTS + ZONE_OTHER_SLOTS:
		var cell: Dictionary = state.board[idx]
		if cell.kind != "blank" or cell.get("absorb") != null:
			continue
		cell.kind = "interest"
		cell.content = id
		return


func _settle_interest_class(state: Dictionary, summary: Dictionary) -> void:
	var skills: Dictionary = state.get("interestSkills") if state.get("interestSkills") is Dictionary else {}
	for cell in state.board:
		var id := str(cell.get("content", ""))
		if cell.kind != "interest" or not INTEREST_CLASSES.has(id):
			continue
		var def: Dictionary = INTEREST_CLASSES[id]
		var before := int(skills.get(id, 0))
		skills[id] = mini(INTEREST_SKILL_CAP, before + 1)
		state.interestSkills = skills
		var mood_before := float(state.stats.mood)
		state.stats.mood = minf(100.0, r1(mood_before + 2.0))
		summary.statDelta.mood = r1(float(summary.statDelta.get("mood", 0.0)) + float(state.stats.mood) - mood_before)
		state.happiness = minf(100.0, r1(float(state.get("happiness", 50.0)) + 1.0))
		state.values.freedom = minf(100.0, r1(float(state.values.freedom) + 1.0))
		var text := "%s %s：熟练度 %d/%d · 心情 +%s" % [def.icon, def.name, skills[id], INTEREST_SKILL_CAP, fmt_i(float(state.stats.mood) - mood_before)]
		if before < INTEREST_HOBBY_GATE and int(skills[id]) >= INTEREST_HOBBY_GATE and not state.hobbies.has(def.hobby):
			state.hobbies.append(def.hobby)
			text += " · 养成新爱好"
		summary.lines.push_front({"type": "interest", "text": text, "tone": "hobby"})
		return


func _choose_interest_class(state: Dictionary, id: String) -> Dictionary:
	var shop: Dictionary = state.get("shop") if state.get("shop") is Dictionary else {}
	if not shop.get("open", false) or state.get("phase") != "daily":
		return {"ok": false, "error": "教学日可在商城报名兴趣班"}
	if state.get("interestClass") == id:
		return {"ok": false, "error": "这门兴趣班已排入计划"}
	var skills: Dictionary = state.get("interestSkills") if state.get("interestSkills") is Dictionary else {}
	if not skills.has(id):
		var pay := _pay_shop(state, id, float(INTEREST_CLASSES[id].price))
		if not pay.ok:
			return pay
		skills[id] = 0
	state.interestSkills = skills
	state.interestClass = id
	return {"ok": true, "events": [], "message": "已选「%s」，下周一上课" % str(INTEREST_CLASSES[id].name)}


func buy_item(state: Dictionary, item_id: String) -> Dictionary:
	if INTEREST_CLASSES.has(item_id):
		return _choose_interest_class(state, item_id)
	# 背包装备
	if BAG_EQUIPS.has(item_id):
		var d: Dictionary = BAG_EQUIPS[item_id]
		var price_e: float = float(REVIEW_PRICES.get(item_id, d.price)) # B36/V11：评价分价签
		var shop: Dictionary = state.get("shop") if state.get("shop") is Dictionary else {}
		if shop.is_empty() or not shop.get("open"):
			return {"ok": false, "error": "只能在商城营业时购买"}
		# 先验规则后扣费（B36/V11 修：扣费必须在全部规则门之后，拒绝不得白扣）
		var stash: Array = state.get("bagStash", [])
		var count := 0
		for p in state.bag.placed:
			if p.id == item_id:
				count += 1
		for x in stash:
			if x == item_id:
				count += 1
		if count >= 2:
			return {"ok": false, "error": "同类装备最多 2 件"}
		var fx: Dictionary = d.get("fx") if d.get("fx") is Dictionary else {}
		if fx.get("expand"):
			var w: float = bag_size(state).w
			if w >= 6.0:
				return {"ok": false, "error": "背包列数已达上限 6"}
		var pay1: Dictionary = _pay_shop(state, item_id, price_e)
		if not bool(pay1.get("ok")):
			return pay1
		if fx.get("expand"):
			state.bag.placed.append({"id": item_id, "x": bag_size(state).w, "y": 0.0, "rot": 0.0, "prof": 0.0})
			return {"ok": true, "events": [{"type": "buyEquip", "item": item_id, "autoPlaced": true}]}
		if not state.get("bagStash") is Array:
			state.bagStash = []
		state.bagStash.append(item_id)
		return {"ok": true, "events": [{"type": "buyEquip", "item": item_id}]}
	var def: Dictionary = ITEMS.get(item_id, {})
	if def.is_empty():
		return {"ok": false, "error": "未知物品"}
	var shop: Dictionary = state.get("shop") if state.get("shop") is Dictionary else {}
	if shop.is_empty() or not shop.get("open"):
		return {"ok": false, "error": "只能在商城营业时购买"}
	# B36/V11：价签按货币取（REVIEW_PRICES 评价分 / data 积分）；先验规则后扣费（防规则分支拒绝时白扣）
	var price_i: float = float(REVIEW_PRICES.get(item_id, def.price))
	if def.get("kind") == "bagup":
		var target := float(item_id.substr(3))
		if float(state.bag.level) >= target:
			return {"ok": false, "error": "背包已经是更高级了"}
		if float(state.bag.level) != target - 1.0:
			return {"ok": false, "error": "请先购买更低级的扩容"}
		var pay2: Dictionary = _pay_shop(state, item_id, price_i)
		if not bool(pay2.get("ok")):
			return pay2
		state.bag.level = target
		return {"ok": true, "events": [{"type": "bagUp", "lv": target}]}
	if def.get("kind") == "replace":
		for i in state.items:
			if i.id == item_id:
				return {"ok": false, "error": "已经拥有这件物品了"}
		var pay3: Dictionary = _pay_shop(state, item_id, price_i)
		if not bool(pay3.get("ok")):
			return pay3
		state.items.append({"id": item_id, "prof": 0.0})
		return {"ok": true, "events": [{"type": "buy", "item": item_id}]}
	if item_id == "spring":
		if state.get("springTripUsed"):
			return {"ok": false, "error": "春游每局只能去一次"}
		var pay4: Dictionary = _pay_shop(state, item_id, price_i)
		if not bool(pay4.get("ok")):
			return pay4
		state.springTripUsed = true
		state.springTripActive = true
		state.stats.mood = clamp(r1(float(state.stats.mood) + 20.0), 0.0, 100.0)
		state.stats.stress = clamp(r1(float(state.stats.stress) - 10.0), 0.0, 100.0)
		return {"ok": true, "events": [{"type": "buy", "item": item_id}, {"type": "spring"}]}
	# B37 §C2：教育消耗品（买即用）——先扣费后落 fx（即时效果无拒绝分支）
	var EDU_CONSUMABLES: Array = ["coffee", "mint", "looseleaf", "wordcard", "highlighter", "eyedrop", "milk", "mockpaper", "penrefill", "timetape", "puzzlebook", "fruit"]
	if EDU_CONSUMABLES.has(item_id):
		var payc: Dictionary = _pay_shop(state, item_id, price_i)
		if not bool(payc.get("ok")):
			return payc
		var evc: Array = [{"type": "buy", "item": item_id}]
		var fx_txt := apply_edu_consumable(state, item_id, evc)
		state.roundNotes.append({"type": "event", "text": "🛒 使用「%s」：%s" % [str(ITEMS[item_id].get("name", item_id)), fx_txt], "tone": "item"})
		return {"ok": true, "events": evc}
	var pay5: Dictionary = _pay_shop(state, item_id, price_i)
	if not bool(pay5.get("ok")):
		return pay5
	if item_id == "sticker":
		state.consumables.sticker = float(state.consumables.sticker) + 1.0
		return {"ok": true, "events": [{"type": "buy", "item": item_id}]}
	if item_id == "reroll":
		state.consumables.reroll = float(state.consumables.reroll) + 1.0
		return {"ok": true, "events": [{"type": "buy", "item": item_id}]}
	if item_id == "energy":
		state.energyRounds = float(state.energyRounds) + 2.0
		return {"ok": true, "events": [{"type": "buy", "item": item_id}]}
	if item_id == "lockticket":
		state.consumables.lockticket = float(state.consumables.lockticket) + 1.0
		return {"ok": true, "events": [{"type": "buy", "item": item_id}]}
	if item_id == "mindcard":
		state.consumables.mindcard = float(state.consumables.mindcard) + 1.0
		return {"ok": true, "events": [{"type": "buy", "item": item_id}]}
	if item_id == "checkup":
		var r := use_checkup(state)
		if not r.ok:
			state.sp = r1(float(state.sp) + float(def.price))
			return r
		r.events.push_front({"type": "buy", "item": item_id})
		return {"ok": true, "events": r.events}
	if item_id == "sprint":
		state.consumables.sprint = float(state.consumables.sprint) + 1.0
		return {"ok": true, "events": [{"type": "buy", "item": item_id}]}
	if item_id == "questRefresh":
		var r := use_quest_refresh(state, Callable())
		if not r.ok:
			state.sp = r1(float(state.sp) + float(def.price))
			return r
		r.events.push_front({"type": "buy", "item": item_id})
		return {"ok": true, "events": r.events}
	if item_id == "talk":
		var r := use_talk(state)
		if not r.ok:
			state.sp = r1(float(state.sp) + float(def.price))
			return r
		r.events.push_front({"type": "buy", "item": item_id})
		return {"ok": true, "events": r.events}
	if item_id == "intel":
		state.consumables.intel = float(state.consumables.intel) + 1.0
		return {"ok": true, "events": [{"type": "buy", "item": item_id}]}
	if item_id == "xueba":
		var owned: Array = state.get("methods", [])
		var best = null
		for m in owned:
			if float(m.lv) >= float(METHODS[m.id].maxLv):
				continue
			if best == null or float(m.lv) < float(best.lv) or (float(m.lv) == float(best.lv) and _or0(m.get("progress")) < _or0(best.get("progress"))):
				best = m
		if best == null:
			state.review = r1(float(state.get("review", 0.0)) + price_i) # B36/V11：pay5 已扣,拒绝退款(评价分)
			return {"ok": false, "error": "所有已解锁方法都已满级，不需要再买了"}
		best.progress = _or0(best.get("progress")) + 1.0
		if float(best.progress) >= method_up_need(float(best.lv)) and not method_recipe_gate_ok(state, best.id, int(float(best.lv)) + 1):
			best.progress = minf(float(best.progress), method_up_need(float(best.lv)))  # B37：Lv4/Lv5 配方门
		elif float(best.progress) >= method_up_need(float(best.lv)):
			best.lv = float(best.lv) + 1.0
			best.progress = 0.0
			return {"ok": true, "events": [{"type": "buy", "item": item_id}, {"type": "methodUp", "id": best.id, "lv": best.lv, "fromShop": true}]}
		return {"ok": true, "events": [{"type": "buy", "item": item_id}, {"type": "methodProgress", "id": best.id, "progress": best.progress, "fromShop": true}]}
	if FAMILY_ITEMS.has(item_id) and ITEMS.has(item_id) and _num(ITEMS[item_id].get("price")) > 0.0:
		# B37 §C3：家庭/社会物品上架购买（tutor/cram/phone 既有 + 新 9 件；事件物无价签不走此分支）
		var fam_owned = state.get("familyItems") if state.get("familyItems") is Array else []
		if fam_owned.has(item_id):
			state.sp = r1(float(state.sp) + price_i) # B36/V11:pay5 已扣,拒绝退款
			return {"ok": false, "error": "本世已经拥有这件家庭物品了"}
		var granted := grant_family_item(state, item_id, null)
		if not granted:
			state.sp = r1(float(state.sp) + price_i)
			return {"ok": false, "error": "获得失败"}
		return {"ok": true, "events": [{"type": "buy", "item": item_id}]}
	return {"ok": false, "error": "该物品尚未实装"}


## B37 §C2：教育消耗品（买即用型）——购买立即落 fx + 记入 usedItemsWeek（配方条件输入；
## advance 翻周清零）。荧光笔经验 +0 是反直觉教育点（E7 断言）。
func apply_edu_consumable(state: Dictionary, item_id: String, events: Array) -> String:
	if not state.get("usedItemsWeek") is Array:
		state.usedItemsWeek = []
	state.usedItemsWeek.append(item_id)
	match item_id:
		"coffee":
			state.stats.efficiency = clamp(r1(float(state.stats.efficiency) + 10.0), 0.0, 100.0)
			state.nextWeekStamina = _or0(state.get("nextWeekStamina")) - 3.0 # 腺苷债：下周体力 -3
			return "效率 +10（当周）；下周体力 -3"
		"mint":
			if state.phase == "exam":
				state.stats.stress = clamp(r1(float(state.stats.stress) - 2.0), 0.0, 100.0)
				state.stats.mood = clamp(r1(float(state.stats.mood) + 2.0), 0.0, 100.0)
				return "考试周：压力 -2，心情 +2"
			return "非考试周（效果未触发）"
		"looseleaf":
			method_gain_epiphany(state, "cuotiben", 1.0, events, "活页补充纸")
			return "错题本顿悟进度 +1"
		"wordcard":
			method_gain_epiphany(state, "ziceshi", 1.0, events, "单词卡套装")
			method_gain_epiphany(state, "kewai", 1.0, events, "单词卡套装")
			_recipe_exam_acc(state, "examSubjectPct", {"subjects": ["english"], "pct": 0.01})
			return "自我测试/间隔重复进度 +1；考试英语题 +1%（本场）"
		"highlighter":
			state.stats.mood = clamp(r1(float(state.stats.mood) + 2.0), 0.0, 100.0)
			return "心情 +2，经验 +0（标记≠记住）" # 反直觉教育点：无经验收益
		"eyedrop":
			state.eyedropUsed = true
			return "本周「疲惫」debuff 清除一次"
		"milk":
			state.stats.stress = clamp(r1(float(state.stats.stress) - 3.0), 0.0, 100.0)
			state.milkUsed = true
			return "压力 -3；本周早睡落位产效 +1"
		"mockpaper":
			state.mockPaperBonus = 0.05
			return "下场考试黑马判定 +5%"
		"penrefill":
			state.stats.mood = clamp(r1(float(state.stats.mood) + 3.0), 0.0, 100.0)
			state.stats.stress = clamp(r1(float(state.stats.stress) - 1.0), 0.0, 100.0)
			return "心情 +3，压力 -1"
		"timetape":
			var rfx_t: Dictionary = state.get("recipeFx") if state.get("recipeFx") is Dictionary else {}
			rfx_t["selfMultAdd"] = _or0(rfx_t.get("selfMultAdd")) + 0.1
			state.recipeFx = rfx_t
			return "本周错题本邻接自习倍率 +0.1"
		"puzzlebook":
			state.thinking = clamp(r1(float(state.thinking) + 2.0), 0.0, 100.0)
			state.stats.mood = clamp(r1(float(state.stats.mood) + 2.0), 0.0, 100.0)
			return "思考 +2，心情 +2"
		"fruit":
			state.stats.stamina = clamp(r1(float(state.stats.stamina) + 4.0), 0.0, 100.0)
			state.stats.brain = clamp(r1(float(state.stats.brain) + 2.0), 0.0, 100.0)
			return "体力 +4，脑力 +2"
	return ""


## B37：配方考试 fx 累积（同键同类合并：subjects 并集，pct 取 max——多来源不叠乘）
func _recipe_exam_acc(state: Dictionary, key: String, val) -> void:
	var refx: Dictionary = state.get("recipeExamFx") if state.get("recipeExamFx") is Dictionary else {}
	if key == "examSubjectPct" and (val is Dictionary):
		var cur: Dictionary = refx.get(key) if refx.get(key) is Dictionary else {}
		var subs: Array = (cur.get("subjects") if cur.get("subjects") is Array else []).duplicate()
		for s in val.get("subjects", []):
			if not subs.has(s):
				subs.append(s)
		cur["subjects"] = subs
		cur["pct"] = maxf(_or0(cur.get("pct")), _or0(val.get("pct")))
		refx[key] = cur
	else:
		refx[key] = _or0(refx.get(key)) + _num(val)
	state.recipeExamFx = refx


# R5：卖出（镜像 web sellItem——半价返还；纯状态操作，零 rng）
func sell_item(state: Dictionary, item_id: String) -> Dictionary:
	var idx := -1
	for i in range(state.items.size()):
		if state.items[i].id == item_id:
			idx = i
			break
	if idx < 0:
		return {"ok": false, "error": "没有这件物品"}
	if not (state.get("shop") is Dictionary and state.shop.get("open")):
		return {"ok": false, "error": "只能在商店营业时卖出"}
	var def: Dictionary = ITEMS.get(item_id, {})
	var refund := int(floor(float(def.get("price", 0.0)) * 0.5))
	state.items.remove_at(idx)
	state.sp = r1(float(state.sp) + float(refund))
	return {"ok": true, "refund": refund, "events": [{"type": "sell", "item": item_id, "refund": refund}]}


# R5：背包物品排序（镜像 web moveItem——数组内换序，dir=-1 上移 / +1 下移；零 rng）
func move_item(state: Dictionary, item_id: String, dir: int) -> Dictionary:
	var idx := -1
	for i in range(state.items.size()):
		if state.items[i].id == item_id:
			idx = i
			break
	if idx < 0:
		return {"ok": false, "error": "没有这件物品"}
	var j := idx + dir
	if j < 0 or j >= state.items.size():
		return {"ok": false, "error": "已经到顶了"}
	var t = state.items[idx]
	state.items[idx] = state.items[j]
	state.items[j] = t
	return {"ok": true}


# ============ 结算 / 录取 ============
func tier_req_met(state: Dictionary, tier: Dictionary, know_idx: Dictionary) -> bool:
	var req: Dictionary = tier.get("req") if tier.get("req") is Dictionary else {}
	if req.get("subjects") is Array:
		for r in req.subjects:
			if _or0(know_idx.get(r.subject)) < _or0(r.get("levelIdx")):
				return false
	if req.get("subjectsOne") is Array:
		var ok := false
		for r in req.subjectsOne:
			if r.subject == "any":
				for s in SUBJECT_IDS:
					if _or0(know_idx.get(s)) >= _or0(r.get("levelIdx")):
						ok = true
						break
			elif _or0(know_idx.get(r.subject)) >= _or0(r.get("levelIdx")):
				ok = true
			if ok:
				break
		if not ok:
			return false
	if req.get("subjectsCount") is Dictionary:
		# V15 D1-B：可选 of 科目域（缺省=全科 SUBJECT_IDS 原语义零漂移）——「核心 3 科中 2 科达 A」表达
		var scope: Array = req.subjectsCount.get("of") if req.subjectsCount.get("of") is Array else SUBJECT_IDS
		var n := 0
		for s in scope:
			if _or0(know_idx.get(s)) >= _or0(req.subjectsCount.get("levelIdx")):
				n += 1
		if n < _or0(req.subjectsCount.get("count", 1.0)):
			return false
	# V15 D1-B：原始经验门（A 门拆档 550/650/750——know_idx 只有整数档，档间深度用 state.exp 直读；
	# 溢出转化后 exp 可超 S 线 730，750 档可达）
	if req.get("subjectsExp") is Array:
		for r in req.subjectsExp:
			if float(state.exp.get(str(r.get("subject")), 0.0)) < float(r.get("min", 0.0)):
				return false
	if req.get("thinking") != null and float(state.thinking) < float(req.thinking):
		return false
	if req.get("stats") is Dictionary:
		for k in req.stats:
			if _or0(state.stats.get(k)) < float(req.stats[k]):
				return false
	if req.get("statsAny") is Array:
		var ok := false
		for cond in req.statsAny:
			var all_met := true
			for k in cond:
				if _or0(state.stats.get(k)) < float(cond[k]):
					all_met = false
					break
			if all_met:
				ok = true
				break
		if not ok:
			return false
	if req.get("hobby") and state.get("hobbies", []).is_empty():
		return false
	return true


## 通用分档：ratio + req 判（评价/选校/高考共用）
func rank_by_ratio(state: Dictionary, table: Array, total: float, full: float) -> Dictionary:
	var know := get_knowledge(state)
	var know_idx := {}
	for k in know:
		know_idx[k.subject] = k.idx
	var sorted := stable_sort_rank_desc(table)
	var tier: Dictionary = sorted[sorted.size() - 1]
	for t in sorted:
		if total >= r1(_or0(t.get("minRatio")) * full) and tier_req_met(state, t, know_idx):
			tier = t
			break
	var next_tier = null
	var higher: Array = []
	for t in sorted:
		if float(t.rank) > float(tier.rank):
			higher.append(t)
	higher = stable_sort_rank_asc(higher)
	if not higher.is_empty():
		var h: Dictionary = higher[0]
		var gaps: Array = []
		var need: float = r1(_or0(h.get("minRatio")) * full)
		if total < need:
			gaps.append("总分还差 %s 分" % str(r1(need - total)))
		var hreq: Dictionary = h.get("req") if h.get("req") is Dictionary else {}
		for r in hreq.get("subjects", []):
			if _or0(know_idx.get(r.subject)) < _or0(r.get("levelIdx")):
				gaps.append("%s需 %s 级（当前 %s 级）" % [str(SUBJECTS[r.subject].name), str(LEVELS[int(_or0(r.get("levelIdx")))].key), str(LEVELS[int(_or0(know_idx.get(r.subject)))].key)])
		if hreq.get("thinking") != null and float(state.thinking) < float(hreq.thinking):
			gaps.append("思考需 ≥%s（当前 %s）" % [str(hreq.thinking), str(r1(float(state.thinking)))])
		if hreq.get("stats") is Dictionary:
			for k in hreq.stats:
				if _or0(state.stats.get(k)) < float(hreq.stats[k]):
					var names := {"stamina": "体力", "brain": "脑力", "mood": "心情", "stress": "压力", "efficiency": "效率"}
					gaps.append("%s需 ≥%s" % [str(names.get(k, k)), str(hreq.stats[k])])
		if hreq.get("hobby") and state.get("hobbies", []).is_empty():
			gaps.append("需要一项爱好凭证")
		next_tier = {"tier": h, "gaps": gaps}
	return {"tier": tier, "nextTier": next_tier}


func compute_result(state: Dictionary) -> Dictionary:
	var scores: Dictionary = state.exam.scores.duplicate()
	var subs: Array = state.examSubjects if state.examSubjects is Array else ["chinese", "math", "english"]
	var total := 0.0
	for s in subs:
		total += float(scores[s])
	total = r1(total)
	var full: float = float(_num(state.get("examFull"))) if _num(state.get("examFull")) > 0.0 else float(subs.size()) * FULL_SCORE # V11 R11-3：用 start_exam 缩放后的满分口径
	var know := get_knowledge(state)
	var know_map := {}
	for k in know:
		know_map[k.subject] = k
	var exam_type: String = _or(state.get("examType"), "final")
	var table: Array = GAOKAO_TIERS if exam_type == "gaokao" else TIERS.grades
	if exam_type == "makeup":
		# V12 B20：补考只有过/不过两档。高考补考线 = 本科线 ×0.8（原 grades ×0.9 过松），其余学段维持 grades pass ×0.9（与 engine.js 同构）
		var is_gaokao_makeup: bool = str(state.get("makeupFrom", "")) == "gaokao"
		var pass_line := 0.09
		if is_gaokao_makeup:
			for t2 in GAOKAO_TIERS:
				if float(t2.get("rank", 1.0)) == 1.0:
					pass_line = float(t2.get("minRatio", 0.16)) * 1.8 # B27 平衡批：高考补考线 ×0.95→×1.8（本科线溢价——补考更严→专科保底档 zhuanke 活性）
					break
		else:
			for t2 in TIERS.grades:
				if float(t2.get("rank", 0.0)) == 1.0:
					pass_line = r1(float(t2.get("minRatio", 0.1)) * 2.5) # B27 平衡批：中考补考线 ×0.9→×2.5（补考非自动过关→真留存→retained==1 复起链=comeback/relapse 活性）
					break
		var mk: Array = []
		for t2 in TIERS.grades:
			var rk: float = float(t2.get("rank", 0.0))
			if rk == 1.0:
				var t3: Dictionary = t2.duplicate()
				t3.minRatio = pass_line
				t3.stamp = "压线"
				if is_gaokao_makeup:
					t3.id = "u_putong"
					t3.name = "普通本科"
					t3.icon = "🎓"
					t3.desc = "高考补考压线：普通本科报道"
				else:
					t3.desc = "补考压线通过：升学成功，但只差一点点"
				mk.append(t3)
			elif rk > 1.0:
				var t4: Dictionary = t2.duplicate()
				t4.minRatio = 1.01
				mk.append(t4)
			else:
				mk.append(t2)
		table = mk
	var ranked := rank_by_ratio(state, table, total, full)
	# V12 R12-4 判官期中盖章：每次考试出分 1 行批语（数据槽：最弱科 + 压力）
	var judge_stamp := ""
	var weakest := ""
	var wv := INF
	for s2 in subs:
		if float(scores.get(s2, 0.0)) < wv:
			wv = float(scores.get(s2, 0.0))
			weakest = str(s2)
	var wname: String = str(D.subjects.get(weakest, {}).get("name")) if D.subjects.get(weakest, {}) is Dictionary else weakest
	var rk := int(ranked.get("rank", 0.0)) if ranked.get("rank") != null else 0
	var stamp_pool: Array = []
	if rk == 1:
		stamp_pool = ["「%s 分。%s 拖了后腿。拿命换分，不划算。」" % [str(int(total)), wname], "「勉强及格。地府的及格线是活着。」"]
	elif rk == 2:
		stamp_pool = ["「%s 分，稳步向上。压力 %d——别把自己绷成一根弦。」" % [str(int(total)), int(float(state.stats.get("stress", 0.0)))], "「过关。%s 的账，判官记下了。」" % wname]
	elif rk >= 3:
		stamp_pool = ["「%s 分，标兵。天资与命都硬。继续保持，别飘。」" % str(int(total))]
	if not stamp_pool.is_empty():
		judge_stamp = str(stamp_pool[min(int(state.round) - 1, stamp_pool.size() - 1)])
	return {
		"examType": exam_type, "examSubjects": subs.duplicate(), "total": total, "full": full,
		"scores": scores, "fullScore": FULL_SCORE, "knowledge": know_map, "thinking": r1(float(state.thinking)), "logic": r1(_or0(state.get("logic"))),
		"stats": state.stats.duplicate(), "hobbies": state.hobbies.duplicate(), "items": (state.bag.get("placed", []) if state.bag is Dictionary else []).map(func(i): return i.duplicate()),
		"methods": state.get("methods", []).map(func(m): return m.duplicate()), "personalities": get_personalities(state).map(func(p): return p.id),
		"habits": state.get("habits", []).duplicate(), "habitTrack": (state.get("habitTrack") if state.get("habitTrack") is Dictionary else {}).duplicate(),
		"tier": ranked.tier, "nextTier": ranked.nextTier, "spLeft": float(state.sp), "answered": float(_or0(state.exam.get("answered"))), "examRounds": float(state.round), # V12：天循环期末收口 mock exam 无 answered 键——防御读
		"rawTotal": _or0(state.exam.get("rawTotal")), "rawBySubject": (state.exam.get("rawBySubject") if state.exam.get("rawBySubject") is Dictionary else {}).duplicate(),
	}


const STAGE_REPORT_TIER := {"id": "report", "rank": 1.0, "name": "学段报告", "stamp": "进行中", "desc": "本学段无考试，直接升学"}


func stage_report(state: Dictionary) -> Dictionary:
	var know := get_knowledge(state)
	var know_map := {}
	for k in know:
		know_map[k.subject] = k
	return {
		"stageReport": true, "tier": STAGE_REPORT_TIER, "nextTier": null, "total": null, "scores": null, "fullScore": FULL_SCORE, "knowledge": know_map,
		"stats": state.stats.duplicate(), "thinking": r1(float(state.thinking)), "spLeft": float(state.sp),
		"habits": state.get("habits", []).duplicate(), "methods": state.get("methods", []).map(func(m): return m.duplicate()),
		"hobbies": state.get("hobbies", []).duplicate(), "personalities": get_personalities(state).map(func(p): return p.id),
		"items": [], "answered": 0.0, "examRounds": 0.0, "rawTotal": 0.0, "rawBySubject": {},
	}


# ============ 选校 / 选科 ============
func school_gate_of(state: Dictionary):
	var after: Dictionary = stage_of(state).get("after") if stage_of(state).get("after") is Dictionary else {}
	return after.get("gate") if after.get("type") == "school" else null


func school_table_of(state: Dictionary):
	var gate = school_gate_of(state)
	return SENIOR_TIERS if gate == "senior" else null


func school_options(state: Dictionary, discount: float) -> Array:
	var table = school_table_of(state)
	if table == null:
		return []
	var r: Dictionary = state.result if state.result is Dictionary else {}
	var total: float = _or0(r.get("total"))
	var full: float = _or0(r.get("full"))
	if not full:
		var es: Array = r.get("examSubjects") if r.get("examSubjects") is Array else []
		full = float(es.size()) * FULL_SCORE
	var out: Array = []
	for t in table:
		var need: float = r1(_or0(t.get("minRatio")) * full * (1.0 - discount))
		var know_idx := {}
		for x in get_knowledge(state):
			know_idx[x.subject] = x.idx
		var req_ok := tier_req_met(state, t, know_idx)
		# V12 B22：中考补考保底普高（startMakeupExam 设计意图落地——补考不过也有学上，防软锁；与 engine.js 同构）
		var bail_putong: bool = (true if state.get("makeupBail") else false) and str(state.get("makeupFrom", "")) == "zhongkao"
		var bailed: bool = bail_putong and str(t.get("id")) == "s_putong"
		out.append({"id": t.id, "name": t.name, "icon": t.icon, "rank": t.rank, "need": need, "total": total, "meetScore": total >= need or bailed, "meetReq": req_ok, "eligible": (total >= need or bailed) and req_ok, "bonus": t.bonus, "feature": t.feature, "gives": t.gives, "bailed": bailed})
	return stable_sort_rank_desc(out)


func choose_school(state: Dictionary, school_id: String, discount: float) -> Dictionary:
	var opts := school_options(state, discount)
	var t = null
	for o in opts:
		if o.id == school_id:
			t = o
			break
	if t == null:
		return {"ok": false, "error": "没有这所学校"}
	if not t.eligible:
		return {"ok": false, "error": "未达到该校门槛（总分/单科/属性）"}
	var def = null
	var tbl = school_table_of(state)
	for x in tbl:
		if x.id == school_id:
			def = x
			break
	state.schoolId = school_id
	state.schoolName = def.name
	state.schoolBonus = def.bonus if def.get("bonus") is Dictionary else {}
	return {"ok": true, "school": def, "events": [{"type": "schoolChosen", "id": school_id, "name": def.name}]}


func validate_track(track) -> Dictionary:
	if not (track is Array) or track.size() != 3:
		return {"ok": false, "error": "需选择 3 门科目"}
	var seen := {}
	for s in track:
		if not TRACK_POOL.has(s):
			return {"ok": false, "error": "不可选科目：%s" % str(s)}
		if seen.has(s):
			return {"ok": false, "error": "科目重复"}
		seen[s] = true
	if track.has("physics") and track.has("history"):
		return {"ok": false, "error": "物理与历史只能二选一（3+1+2）"}
	return {"ok": true}


func set_track(state: Dictionary, track: Array) -> Dictionary:
	var v := validate_track(track)
	if not v.ok:
		return v
	var stg := stage_of(state)
	if not stg.get("trackChoose"):
		return {"ok": false, "error": "本学段不能选科"}
	var cur_track: Array = state.get("track") if state.get("track") is Array else []
	if not cur_track.is_empty():
		if state.get("trackChanged"):
			return {"ok": false, "error": "调整机会已用完"}
		if float(state.sp) < 20.0:
			return {"ok": false, "error": "调整选科需 20 积分"}
		state.sp = r1(float(state.sp) - 20.0)
		state.trackChanged = true
	state.track = track.slice(0, 3)
	return {"ok": true, "track": state.track.duplicate(), "events": [{"type": "trackSet", "track": state.track.duplicate()}]}


# ============ 学力 / 结局 ============
func compute_academic(state: Dictionary) -> float:
	var know := get_knowledge(state)
	var idx_sum := 0.0
	for k in know:
		idx_sum += float(k.idx)
	return clamp(js_round(idx_sum * 1.6 + float(state.thinking) * 0.3 + _or0(state.get("logic")) * 0.3), 0.0, 100.0)


func compute_life_score(state: Dictionary, uni_rank) -> float:
	var uni_w_table := [0.0, 22.0, 32.0, 38.0, 40.0] # B27 平衡批：985 36→38、重点 30→32（批 3 P12 试 37.5 回撤保 38）
	var uni_w: float = _or(uni_w_table[int(clamp(_or0(uni_rank), 0.0, 4.0))], 20.0)
	var academic := compute_academic(state)
	var habit_n: float = float(state.get("habits", []).size())
	var pers: Array = get_personalities(state).map(func(p): return p.id)
	var pers_match := 80.0 if pers.has("balanced") else (60.0 if not pers.is_empty() else 30.0) # 批 3：60 保持（P12 试 58 回撤）
	var neg_n: float = float(state.get("negativeHabits", []).size())
	var neg_penalty: float = clamp(neg_n * 20.0, 0.0, 60.0)
	var track: Array = state.get("track") if state.get("track") is Array else []
	var track_match := 100.0 if track.size() == 3 else 40.0
	return clamp(js_round(uni_w + academic * 0.24 + habit_n * 0.8 + pers_match * 0.1 + (100.0 - neg_penalty) * 0.1 + track_match * 0.05), 0.0, 100.0) # 批 3 clamp 洪峰回调：academic 0.28→0.24、habit 1.5→0.8（B27 1.3→1.5 回调；habit_n 12 通胀主源）


func ending_archive(meta: Dictionary) -> Dictionary:
	var archive := {}
	for record in meta.get("endings", []) if meta.get("endings") is Array else []:
		if not (record is Dictionary):
			continue
		var id := str(record.get("id", ""))
		if not ENDINGS.has(id) or id == ULTIMATE_ENDING:
			continue
		_add_ending_record(archive, id, record)
		var base := str(record.get("baseId", ""))
		if base != id and CORE_ENDINGS.has(base):
			_add_ending_record(archive, base, record)
	if core_ending_count(archive) == CORE_ENDINGS.size():
		var unlock: Dictionary = meta.get("ultimateEnding") if meta.get("ultimateEnding") is Dictionary else {}
		_add_ending_record(archive, ULTIMATE_ENDING, unlock)
	return archive


func _add_ending_record(archive: Dictionary, id: String, record: Dictionary) -> void:
	var life := int(record.get("life", 1))
	var score := int(record.get("score", 0))
	var stats: Dictionary = archive.get(id, {"times": 0, "first": life, "last": life, "best": score})
	stats.times = int(stats.times) + 1
	stats.first = mini(int(stats.first), life)
	stats.last = maxi(int(stats.last), life)
	stats.best = maxi(int(stats.best), score)
	archive[id] = stats


func core_ending_count(archive: Dictionary) -> int:
	var count := 0
	for id in CORE_ENDINGS:
		if archive.has(id):
			count += 1
	return count


func claim_ultimate_ending(meta: Dictionary, life: int, score: int) -> bool:
	if meta.get("ultimateEnding") is Dictionary or not ending_archive(meta).has(ULTIMATE_ENDING):
		return false
	meta.ultimateEnding = {"life": life, "score": score}
	return true


## 先定大类（录取、身心风险等），再从你的具体经历里挑一个尾声，不改录取与总分。
func ending_variant(state: Dictionary, base: String) -> String:
	if base not in ["ordinary", "smallJoy", "balanced", "specialty"]:
		return base
	var skills: Dictionary = state.get("interestSkills", {})
	var chains: Dictionary = state.get("chainOutcomes", {})
	var values: Dictionary = state.get("values", {})
	var traits: Array = state.get("hiddenTraits", [])
	for id in ENDING_VARIANTS:
		var req: Dictionary = ENDING_VARIANTS[id].when
		if req.has("skill") and int(skills.get(req.skill, 0)) < int(req.min):
			continue
		if req.has("chain") and str(chains.get(req.chain, "")) != str(req.choice):
			continue
		if req.has("trait") and not traits.has(req.trait):
			continue
		if req.has("value") and float(values.get(req.value, 50.0)) < float(req.min):
			continue
		if float(state.get("thinking", 0.0)) < float(req.get("thinkingMin", 0.0)):
			continue
		if float(state.get("happiness", 50.0)) < float(req.get("happinessMin", 0.0)):
			continue
		if float(state.get("luck", 50.0)) < float(req.get("luckMin", 0.0)):
			continue
		return id
	return base


# 成长总评与轮回资格分并列展示，旧档和已发许可不因新增分项而改判。
const LIFE_AXES := {"academic": ["学力", 35], "wellbeing": ["身心", 25], "identity": ["自我认同", 15], "happiness": ["幸福感", 15], "luck": ["幸运", 10]}
const FINAL_MOMENTS := [
	["老师借你空教室复习", "academic", 3], ["同学给你留了一张车票", "wellbeing", 3],
	["旧爱好重新派上用场", "identity", 3], ["终于收到等了很久的回信", "happiness", 4],
	["临时顺路搭到一趟车", "luck", 4], ["临场少了一页复习提纲", "academic", -2],
	["末班车比平常早开", "wellbeing", -3], ["计划很久的聚会改期了", "happiness", -3],
	["报名表要多跑一趟盖章", "luck", -3], ["舞台临时调了你的顺序", "identity", -2],
]


func final_assessment(state: Dictionary, ending: Dictionary, rng: Callable) -> Dictionary:
	var values: Dictionary = state.get("values", {})
	var traits: Array = state.get("hiddenTraits", [])
	var interests: Dictionary = state.get("interestSkills", {})
	var skill := 0
	for n in interests.values():
		skill = maxi(skill, int(n))
	var identity := maxf(float(values.get("achievement", 50.0)), maxf(float(values.get("freedom", 50.0)), float(values.get("connection", 50.0))))
	var luck := clampi(int(js_round(float(state.get("luck", 50.0)))), 0, 100)
	var axes := {
		"academic": int(ending.get("academic", compute_academic(state))),
		"wellbeing": clampi(int(js_round((float(state.stats.stamina) + float(state.stats.mood) + 100.0 - float(state.stats.stress)) / 3.0)), 0, 100),
		"identity": clampi(int(js_round(identity + mini(10, traits.size() * 2) + skill)), 0, 100),
		"happiness": clampi(int(js_round(float(state.get("happiness", 50.0)))), 0, 100),
		"luck": luck,
	}
	var pool := FINAL_MOMENTS.duplicate()
	var moments: Array = []
	for i in range(3):
		var weights := PackedFloat32Array()
		var total := 0.0
		for item in pool:
			var weight := 0.5 + (float(luck) if int(item[2]) > 0 else 100.0 - luck) / 100.0
			weights.append(weight)
			total += weight
		var pick := float(rng.call()) * total
		var idx := 0
		while idx + 1 < pool.size() and pick >= weights[idx]:
			pick -= weights[idx]
			idx += 1
		var moment: Array = pool.pop_at(idx)
		var axis: String = moment[1]
		var before: int = axes[axis]
		axes[axis] = clampi(before + int(moment[2]), 0, 100)
		moments.append({"title": moment[0], "axis": axis, "delta": int(axes[axis]) - before})
	var weighted := 0
	var rows: Array = []
	for id in LIFE_AXES:
		var spec: Array = LIFE_AXES[id]
		weighted += int(axes[id]) * int(spec[1])
		rows.append({"id": id, "name": spec[0], "weight": spec[1], "score": axes[id]})
	return {"rows": rows, "moments": moments, "score": int(js_round(weighted / 100.0))}


func compute_ending(state: Dictionary, meta) -> Dictionary:
	var m: Dictionary = meta if meta is Dictionary else {}
	var r: Dictionary = state.result if state.result is Dictionary else {}
	var uni: Dictionary = r.get("tier") if r.get("tier") is Dictionary else {}
	var academic := compute_academic(state)
	var habit_n: float = float(state.get("habits", []).size())
	var neg_n: float = float(state.get("negativeHabits", []).size())
	var pers: Array = get_personalities(state).map(func(p): return p.id)
	# V12 R12-2 结局矩阵：身心态三档（透支/健康/勉强）
	# B27 平衡批：负面线 3→4（neg3 不再直接透支；第 4 负面 nightOwl 可达性同步放宽）；
	# 优等生透支线：985/重点 + 心态修正前 lifeScore≥82 + 负面 3 项 = 透支（B34「优等生+透支=裁员信」设计本义——高分优等生脆断，
	# 为 92-94 分带的 985 局提供 judge/ordinary 之外的第三出口 layoff；逆袭候选豁免，防抢 comeback）
	var life_score_pre: float = compute_life_score(state, uni.get("rank")) # 心态修正前口径（healthy ±10 后置——阈值按 pre 基线标定）
	var top_student: bool = (uni.get("id") == "u_985" or uni.get("id") == "u_zhongdian") and life_score_pre >= 82.0
	var neg_line: float = 3.0 if (top_student and not ((true if m.get("schoolJump") else false) or max(_or0(state.get("retainedThisLife")), _or0(m.get("retainedThisLife"))) >= 1.0 or float(_or0((state.get("counters") if state.get("counters") is Dictionary else {}).get("makeupBailEver"))) > 0.0)) else 4.0
	var burnout_ever: bool = float(_or0(state.get("burnout"))) >= 3.0 or neg_n >= neg_line
	var state_counters: Dictionary = state.get("counters") if state.get("counters") is Dictionary else {}
	var healthy: bool = float(state.stats.stress) <= 60.0 and float(state.stats.mood) >= 50.0 and (not state.get("hobbies", []).is_empty() or float(_or0(state_counters.get("classBond"))) >= 3.0) # B27 平衡批：压力门 50→60、心情门 55→50（健康档/小确幸供血；probe 钉的基底 stress30/mood70 仍远在线内）
	var mindset: String = "burnout" if burnout_ever else ("healthy" if healthy else "struggle")
	var life_score: float = compute_life_score(state, uni.get("rank"))
	life_score = clampf(life_score + (6.0 if mindset == "healthy" else (-6.0 if mindset == "burnout" else 0.0)), 0.0, 100.0) # 批 3：B27 ±8→±10 回调 ±6（clamp 洪峰回调）
	var high_runs: float = _or0(m.get("highUniRuns")) + (1.0 if _or0(uni.get("rank")) >= 3.0 else 0.0)
	var retained_n: float = max(_or0(state.get("retainedThisLife")), _or0(m.get("retainedThisLife")))
	# B27 平衡批：逆袭候选（schoolJump/留级复起/补考保底爬升）完全豁免单世判官门——V12 设计本意「留级仍上重点=单世逆袭」，
	# 复起局 lifeScore 95-98 原被判官全数截胡，comeback 恒不可达（顶尖/国际局同享豁免：已有 perfect/intl 出口）
	var comeback_candidate: bool = (true if m.get("schoolJump") else false) or retained_n >= 1.0 or float(_or0((state.get("counters") if state.get("counters") is Dictionary else {}).get("makeupBailEver"))) > 0.0
	var id: String
	if state.get("makeupBail") and float(uni.get("rank", 0.0)) == 0.0:
		id = "zhuanke" # V11 R11-3：高考补考不过 → 保底专科
	elif mindset == "burnout" and (uni.get("id") == "u_top" or uni.get("id") == "u_intl"):
		id = "burnoutTop" # 功成身病（顶尖+透支——压过肄业）
	elif mindset == "burnout" and (uni.get("id") == "u_985" or uni.get("id") == "u_zhongdian"):
		id = "layoff" # 优等生的裁员信（B34：985 或重点 + 透支——从 burnoutDead 划入）
	elif mindset == "burnout":
		id = "burnoutDead" # V12 平衡微调：又倒在工位·普通社畜版（题材本义）
	elif retained_n >= 2.0 or academic < 16.0 or neg_n >= 4.0: # 肄业档（B27 平衡批：负面线与 burnout_ever 同步 3→4，防 neg3 涌入肄业）
		id = "relapse"
	elif mindset == "healthy" and uni.get("id") == "u_putong" and habit_n >= 4.0:
		id = "smallJoy" # 小确幸（普通+健康）
	elif not comeback_candidate and (high_runs >= 2.0 or ((uni.get("id") != "u_top" and uni.get("id") != "u_intl") and life_score >= JUDGE_SCORE_GATE)): # B37 再平衡 92→90：V11 lifeScore 分布下移（smart avg 87.5 vs B27 中位 93），92 门脱靶→ordinary 洪水主源=90-92 分带 985 局；同旋钮数值再校准
		id = "judge" # B27 平衡批：单世高分门 95→92；逆袭候选完全豁免（comeback 出口）、顶尖/国际局单世完全豁免（perfect/intl 出口，judge 仅认多世 high_runs）——判官不抢功（V11 按上下文取门先例；smart 中位 lifeScore≈93）
	elif (uni.get("id") == "u_top" or uni.get("id") == "u_intl") and academic >= PERFECT_ACAD_GATE and habit_n >= PERFECT_HABIT_GATE and float(state.stats.stress) < PERFECT_STRESS_GATE and float(state.stats.mood) >= PERFECT_MOOD_GATE: # B37 再平衡 学力门 40→45：V11 保底/评价分学力通胀下 40 门脱靶（perfect 合并 17% vs B27 3.5%）——满分回归稀缺纹理；失配者落 intl 既有出口
		id = "perfect" # B27 平衡批：完美档校准 66/5/60/50→40/5/<70/≥50（学力/压力门放宽；习惯门保持）
	elif uni.get("id") == "u_intl" and level_of_exp(state.exp.get("english")) >= 2 and not state.get("hobbies", []).is_empty(): # B27 平衡批：英语门 C 档(3)→B 档(2)（国际带变窄后结局口径同步；档位 req 本身 data 不动）
		id = "intl"
	elif uni.get("id") == "u_teyi" and (not state.get("hobbies", []).is_empty() or float(state.stats.stamina) >= 70.0):
		id = "specialty"
	elif (uni.get("id") == "u_985" or uni.get("id") == "u_zhongdian") and habit_n >= 4.0 and comeback_candidate:
		id = "comeback" # B27 平衡批：逆袭触发 +makeupBailEver（中考落榜→补考保底→爬回 985/重点=既有语义的同构逆袭；保底经历经 counters 跨学段携带）
	elif uni.get("id") == "u_zhongdian" and pers.has("balanced"):
		id = "balanced"
	else:
		id = "ordinary"
	var base_id := id
	id = ending_variant(state, id)
	var def: Dictionary = ENDINGS[id]
	var track: Array = state.get("track") if state.get("track") is Array else []
	return {
		"id": id, "baseId": base_id, "art_group": str(def.get("art_group", id)), "name": def.name, "icon": def.icon, "rank": def.rank, "text": def.text, "art": def.art,
		"sysLine": def.sysLine, "past": def.past, "cond": def.cond,
		# R7：epilogue 尾声幕数据（纯表现层，零 rng；%d 由渲染层替换下一世代号）
		"epilogue": def.get("epilogue"),
		"lifeScore": life_score, "academic": academic, "habitN": habit_n, "negN": neg_n, "mindset": mindset, "burnoutEver": burnout_ever, "uni": _or(uni.get("id"), "none"), "uniName": _or(uni.get("name"), "—"),
		"nextGap": clamp(100.0 - life_score, 0.0, 100.0),
		"track": track.duplicate(), "personalities": pers.duplicate(),
		"interestSkills": (state.get("interestSkills", {}) as Dictionary).duplicate(),
		"hiddenTraits": (state.get("hiddenTraits", []) as Array).duplicate(),
		"chainOutcomes": (state.get("chainOutcomes", {}) as Dictionary).duplicate(),
		"stats": state.stats.duplicate(), "knowledge": get_knowledge(state), "thinking": r1(float(state.thinking)), "logic": r1(_or0(state.get("logic"))),
	}


# ============ 毒舌台词 / 下一世 / 序章 ============
func sys_line(trigger: String, rng: Callable = Callable()) -> String:
	var arr: Array = SYS_LINES.get(trigger, [])
	if arr.is_empty():
		return ""
	var i := 0
	if arr.size() > 1:
		i = int(floor((rng.call() if rng.is_valid() else randf()) * float(arr.size())))
	return str(arr[i])


## V15 D3-A：跨世遗产池扩容（V11 规格书 R12-5 约束=「1 项互斥遗产、偏改路径不加乘数、设携带槽上限」
## ——保持三选一互斥不变，只扩池子；全部新遗产=开局一次性授予，无乘区）。gate=图鉴收录数门槛
## （ending_archive(meta).size()，含终局；分级投放按 D3-A 拍板「按图鉴收录数/成就解锁分级」）。
## bond/method/era 三条 id 冻结（V12 既有存档 meta.legacyBond/legacySp 兼容）。
const LEGACIES := [
	{"id": "bond", "name": "关系记忆", "desc": "开局与同学的羁绊 +2", "gate": 0},
	{"id": "method", "name": "初始方法", "desc": "错题本 Lv1（已有则转开局积分 +30）", "gate": 0},
	{"id": "era", "name": "年代线索", "desc": "开局积分 +30", "gate": 0},
	{"id": "reviewKick", "name": "学霸笔记残页", "desc": "开局评价分 +15", "gate": 3},
	{"id": "supplyKit", "name": "抽屉补给包", "desc": "开局消耗品：订正贴×1、冲刺卡×1", "gate": 4},
	{"id": "drawTicket", "name": "旧彩票根", "desc": "首周免费抽取票 +1", "gate": 5},
	{"id": "trainScroll", "name": "修炼残卷", "desc": "开局全部已解锁方法进度 +3", "gate": 6},
	{"id": "spEnvelope", "name": "压岁钱信封", "desc": "开局积分 +60", "gate": 7},
	{"id": "clubCard", "name": "旧社团证", "desc": "开局自带 1 个爱好凭证（兴趣类）", "gate": 8},
	{"id": "letters", "name": "老朋友的信", "desc": "开局羁绊 +3", "gate": 9},
	{"id": "staminaBank", "name": "体力银行", "desc": "开局体力 +10", "gate": 10},
]


## 遗产 id → 表行（未知返回 {}）
func legacy_def(legacy_id: String) -> Dictionary:
	for lg in LEGACIES:
		if str(lg.get("id")) == legacy_id:
			return lg
	return {}


## 分级投放：按 meta 图鉴收录数给出可选池（locked 项 UI 禁用并展示解锁条件；apply_legacy 复检）
func legacy_options(meta: Dictionary) -> Array:
	var n: int = ending_archive(meta).size()
	var out: Array = []
	for lg in LEGACIES:
		var gate := int(lg.get("gate", 0))
		out.append({"id": str(lg.get("id")), "name": str(lg.get("name")), "desc": str(lg.get("desc")),
			"gate": gate, "locked": n < gate,
			"unlock": ("图鉴收录 ≥%d 解锁（当前 %d/%d）" % [gate, n, total_gallery_count()]) if gate > 0 else ""})
	return out


## 图鉴收录总数（=ENDINGS 全库 32；真实可达池口径见 D3-C）
func total_gallery_count() -> int:
	return ENDINGS.size()


## V12 R12-5：跨世遗产（三选一互斥；与知识免修科并存）——V15 D3-A 扩容为表驱动池（11 条）
func apply_legacy(meta: Dictionary, legacy_id: String) -> Dictionary:
	var m: Dictionary = meta
	var lg := legacy_def(legacy_id)
	if lg.is_empty():
		return {"ok": false, "error": "未知遗产"}
	var gate := int(lg.get("gate", 0))
	if gate > 0 and ending_archive(m).size() < gate:
		return {"ok": false, "error": "尚未解锁：图鉴收录 ≥%d" % gate}
	if legacy_id == "bond":
		m.legacyBond = true
		return {"ok": true, "applied": "关系记忆：开局与同学的羁绊 +2"}
	if legacy_id == "method":
		var owned: Array = []
		for x in (m.get("methods") if m.get("methods") is Array else []):
			owned.append(str(x.get("id")))
		if not owned.has("cuotiben"):
			var ms: Array = m.get("methods") if m.get("methods") is Array else []
			ms.append({"id": "cuotiben", "lv": 1.0, "progress": 0.0})
			m.methods = ms
			return {"ok": true, "applied": "初始方法：错题本 Lv1"}
		m.legacySp = true
		return {"ok": true, "applied": "已有错题本 → 转化为开局积分 +30"}
	if legacy_id == "era":
		m.legacySp = true
		return {"ok": true, "applied": "年代线索：开局积分 +30"}
	# V15 D3-A：扩容遗产（一次性标记位；apply_meta_to_state 开局消费；setup_week 消费 drawTicket）
	match legacy_id:
		"reviewKick":
			m.legacyReview = true
		"supplyKit":
			m.legacyKit = true
		"drawTicket":
			m.legacyDraw = true
		"trainScroll":
			m.legacyTrain = true
		"spEnvelope":
			m.legacySp2 = true
		"clubCard":
			m.legacyClub = true
		"letters":
			m.legacyBond2 = true
		"staminaBank":
			m.legacyStamina = true
		_:
			return {"ok": false, "error": "未知遗产"}
	return {"ok": true, "applied": "%s：%s" % [str(lg.get("name")), str(lg.get("desc"))]}


## V11 R11-3：留级补考局（单回合；及格线 = grades pass 档 ×0.9；与 web engine.startMakeupExam 同构）
func start_makeup_exam(state: Dictionary, rng: Callable) -> Array:
	var events: Array = []
	var prev: Dictionary = state.get("exam") if state.get("exam") is Dictionary else {}
	var subs_src: Array = prev.get("subjects") if (prev.get("subjects") is Array and not (prev.get("subjects") as Array).is_empty()) else (state.get("examSubjects") if state.get("examSubjects") is Array else ["chinese", "math", "english"])
	var subs: Array = []
	for s in subs_src:
		subs.append(str(s))
	state.phase = "exam"
	state.round = 1.0
	state.maxRound = 1.0
	state.examType = "makeup"
	state.examSubjects = subs
	state.examFull = float(subs.size()) * FULL_SCORE * (1.0 / 6.0)
	state.makeupFrom = str(prev.get("examType", "")) # V12 B20：补考分级线判定（gaokao 用本科线 ×0.8）
	if str(prev.get("examType", "")) == "zhongkao" or str(prev.get("examType", "")) == "gaokao":
		state.makeupBail = true
		state.counters.makeupBailEver = true # B27 平衡批：补考保底经历写入 counters（meta 继承链自带字段；state.makeupBail 不跨学段，中考保底世到高考会丢——comeback 判定读这里）
	state.stats.brain = clamp(r1(float(state.stats.brain) + 10.0), 0.0, 100.0)
	state.stats.stamina = clamp(r1(float(state.stats.stamina) + 5.0), 0.0, 100.0)
	state.stats.stress = clamp(r1(float(state.stats.stress) - 5.0), 0.0, 100.0)
	state.sessionLog = []
	state.usedClearing = false
	state.recipeExamFx = null # B37：配方考试加成一场一清
	state.shop = null
	state.settled = false
	state.awaitingOffer = false
	state.offer = null
	state.awaitingHabitOffer = false
	state.habitOffer = null
	state.lastSummary = null
	state.lastSteps = null
	state.hand = []
	state.examPrepUsed = false
	state.sprintSubject = null
	state.mockEvent = null
	var scores := {}
	var full_d := {}
	var raw_by := {}
	for s in subs:
		scores[s] = 0.0
		full_d[s] = false
		raw_by[s] = 0.0
	state.exam = {
		"sprintSubject": null, "sprintMult": 1.1, "examType": "makeup",
		"subjects": subs.duplicate(), "scores": scores, "full": full_d, "answered": 0.0, "finished": false, "total": 0.0, "rawTotal": 0.0, "rawBySubject": raw_by,
		"pool": []
	}
	var pool_arr: Array = []
	for id in EXAM_START_POOL:
		pool_arr.append({"uid": "a" + str(int(_or0(state.get("nextUid")))), "id": str(id)})
		state.nextUid = float(_or0(state.get("nextUid"))) + 1.0
	state.exam.pool = pool_arr
	events.append({"type": "makeupStart", "subjects": subs.duplicate()})
	for e in setup_exam_round(state, rng):
		events.append(e)
	return events


## V11 R11-3：一模选择事件卡（零 rng 确定性 fx；与 web engine.yimoCardEvent 同构）
func yimo_card_event() -> Dictionary:
	return {
		"type": "choice", "id": "yimo",
		"title": "一模放榜", "text": "高三年级第一次模拟考出分。成绩单上的名次，比想象中更诚实。",
		"options": [
			{"id": "yimo_fail", "label": "就这样吧", "desc": "认了。压力 +8", "fx": "压力 +8"},
			{"id": "yimo_review", "label": "逐题复盘", "desc": "把卷子钉起来重做一遍。思考 +3、积分 -15", "fx": "思考 +3、积分 -15"}
		]
	}


## V11 R11-3：选择事件 fx 应用（与 web engine.applyChoice 同构）
func apply_choice(state: Dictionary, choice_id: String) -> Dictionary:
	# B36/V11 M4：linkPick 联动候选（fx 非直改字典，专门分支落地；落 weekChoice 与 pendingChoiceOptions 清理）
	var lco: Dictionary = state.get("pendingChoiceOptions") if state.get("pendingChoiceOptions") is Dictionary else {}
	if str(lco.get("id", "")) == "linkPick" and (lco.get("options") is Array):
		var found := false
		for o in lco.options:
			if str(o.get("id")) == choice_id:
				found = true
				break
		if found:
			if state.get("weekChoice") is Dictionary and str(state.weekChoice.get("evId")) == "linkPick":
				state.weekChoice.chosen = choice_id
			state.pendingChoiceOptions = null
			if choice_id == "linkSkip":
				# V14 快赢批 QW4：明示放弃——零收益落地（weekChoice 已记账=周 slot 照常消耗，pending 已清）
				return {"ok": true, "applied": "放弃本次联动（记零收益）"}
			if choice_id == "linkMethod":
				var best_m = null
				for m in state.methods:
					if float(m.lv) >= float(METHODS[m.id].maxLv):
						continue
					if best_m == null or float(m.lv) < float(best_m.lv) or (float(m.lv) == float(best_m.lv) and _or0(m.get("progress")) < _or0(best_m.get("progress"))):
						best_m = m
				if best_m != null:
					best_m.progress = _or0(best_m.get("progress")) + 1.0
					if float(best_m.progress) >= method_up_need(float(best_m.lv)) and not method_recipe_gate_ok(state, best_m.id, int(float(best_m.lv)) + 1):
						best_m.progress = minf(float(best_m.progress), method_up_need(float(best_m.lv)))  # B37：Lv4/Lv5 配方门
					elif float(best_m.progress) >= method_up_need(float(best_m.lv)):
						best_m.lv = float(best_m.lv) + 1.0
						best_m.progress = 0.0
					return {"ok": true, "applied": "方法进度 +1"}
				return {"ok": true, "applied": "方法都已满级（联动空转）"}
			if choice_id == "linkHabit":
				var best_b := ""
				var best_v := -1.0
				var htrk: Dictionary = state.get("habitTrack") if state.get("habitTrack") is Dictionary else {}
				var lit: Array = state.get("habits") if state.get("habits") is Array else []
				for bid in HABIT_SOURCE_ORDER:
					if lit.has(bid):
						continue
					var v := float(_or0(htrk.get(bid)))
					if v > best_v:
						best_v = v
						best_b = bid
				if best_b == "":
					for bid in GENERIC_HABIT_ORDER:
						if lit.has(bid):
							continue
						var v2 := float(_or0(htrk.get(bid)))
						if v2 > best_v:
							best_v = v2
							best_b = bid
				if best_b != "":
					state.habitTrack[best_b] = float(_or0(htrk.get(best_b))) + 1.0
					return {"ok": true, "applied": "习惯点 +1"}
				return {"ok": true, "applied": "习惯已全部点亮（联动空转）"}
			if choice_id == "linkReview":
				state.review = r1(float(state.get("review", 0.0)) + LINK_REVIEW_REWARD)
				return {"ok": true, "applied": "评价分 +%s" % to_fixed(LINK_REVIEW_REWARD, 0)}
			if choice_id == "recipeDeepen":
				# B37 D0/E9：配方深化——本周 recipeFx 各值 ×1.5（数值项+字典项均放大；考试项走 recipeExamFx 不动）
				var rfxd: Dictionary = state.get("recipeFx") if state.get("recipeFx") is Dictionary else {}
				for k3 in rfxd:
					if rfxd[k3] is Dictionary:
						var dd: Dictionary = rfxd[k3]
						for k4 in dd:
							dd[k4] = _or0(dd.get(k4)) * 1.5
						continue
					rfxd[k3] = _or0(rfxd.get(k3)) * 1.5
				state.recipeFx = rfxd
				return {"ok": true, "applied": "配方深化：本周配方效果 ×1.5"}
	# V12 R12-1：选项化周事件（pending_choice_options 由 spin 落定处写入）
	var wco: Dictionary = state.get("pendingChoiceOptions") if state.get("pendingChoiceOptions") is Dictionary else {}
	if not wco.is_empty() and wco.get("options") is Array:
		for o in wco.options:
			if str(o.get("id")) == choice_id:
				if wco.get("id") == "dayPlan":
					_apply_day_plan(state, o)
					state.pendingChoiceOptions = null
					return {"ok": true, "applied": str(o.desc)}
				if state.get("weekChoice") is Dictionary and (str(state.weekChoice.get("evId")) == str(wco.id) or str(wco.id) == "flashback"):
					state.weekChoice.chosen = choice_id
				state.pendingChoiceOptions = null
				_record_chain_choice(state, str(wco.id), o)
				return {"ok": true, "applied": str(o.get("desc", o.get("label", "")))}

	if choice_id == "yimo_fail":
		var st: Dictionary = state.stats
		st.stress = r1(clampf(float(st.get("stress", 0.0)) + 8.0, 0.0, 100.0))
		state.stats = st
		return {"ok": true, "applied": "压力 +8"}
	if choice_id == "yimo_review":
		state.thinking = r1(clampf(float(state.get("thinking", 0.0)) + 3.0, 0.0, 100.0))
		state.sp = maxf(0.0, r1(_num(state.get("sp")) - 15.0))
		return {"ok": true, "applied": "思考 +3、积分 -15"}
	return {"ok": false, "error": "未知选项"}


func new_life_reset(meta: Dictionary) -> Dictionary:
	var m := meta
	m.life = _or0(m.get("life")) + 1.0
	m.stageId = STAGE_ORDER[0]
	m.track = null
	m.schoolId = null
	m.currentSchool = null
	m.schoolHistory = []
	m.retainedThisLife = 0.0
	m.statsCarry = {"stamina": 0.0, "brain": 0.0, "mood": 0.0, "stress": 0.0, "efficiency": 0.0}
	m.prep = 0.0
	# V10.2 本世局内字段清零（eraFlags 按"一世"语义清空）
	m.lastTierRank = null
	m.eraFlags = []
	m.activeChains = {}
	m.chainOutcomes = {}
	m.traitProgress = {}
	m.interestSkills = {}
	m.interestClass = ""
	m.hiddenTraits = []
	m.burnout = 0.0 # V12 R12-1
	m.sarsWeeks = 0.0
	m.weekEventUp = false
	# R1 本世家庭物品清零（一世语义）；学区房一并清
	m.familyItems = []
	m.houseOwned = false
	m.review = 0.0 # B36/V11 M3：评价分一世语义清零（新的人生=新的日常表现）
	# V11 R10-2 知识跨世（C 方案）：折扣在结局页选择后 apply_knowledge_carry 执行；
	# expPending=true = 当前 exp 为未打折世末原值（未选科退出 → 加载时 knowledge_normalize 兜底 3 折）
	m.knowledgeKeep = null
	m.expPending = true
	return m


## V11 R10-2：跨世知识折扣（结局页「带什么回下一世」确认后调用）：免修科 exp×0.6 / 其余 ×0.3（keep_id 为空全 ×0.3）
func apply_knowledge_carry(meta: Dictionary, keep_id) -> Dictionary:
	var m := meta
	var exp_d: Dictionary = m.get("exp") if m.get("exp") is Dictionary else {}
	for s in SUBJECT_IDS:
		var mult := 0.6 if (keep_id != null and str(keep_id) == str(s)) else 0.3
		exp_d[s] = r1(max(0.0, _num(exp_d.get(s)) * mult))
	m.exp = exp_d
	m.knowledgeKeep = str(keep_id) if (keep_id != null and SUBJECT_IDS.has(str(keep_id))) else null
	m.expPending = false
	return m


## V11 R10-2：老存档一次性 3 折归一化（V10.2 跨世全保留 → life>1 的档全 exp×0.3）+ expPending 兜底。
## 幂等（knowledgeNorm 标记）；返回是否有修改（调用方据此 save_meta）
func knowledge_normalize(meta: Dictionary) -> bool:
	var m := meta
	var changed := false
	if _num(m.get("knowledgeNorm")) == 0.0 and float(m.get("life", 1.0)) > 1.0:
		_exp_cut_all(m, 0.3)
		changed = true
	if m.get("expPending"):
		_exp_cut_all(m, 0.3)
		m.expPending = false
		changed = true
	m.knowledgeNorm = true
	return changed


func _exp_cut_all(meta: Dictionary, mult: float) -> void:
	var exp_d: Dictionary = meta.get("exp") if meta.get("exp") is Dictionary else {}
	for s in SUBJECT_IDS:
		exp_d[s] = r1(max(0.0, _num(exp_d.get(s)) * mult))
	meta.exp = exp_d


## V11 R10-2：「带什么回下一世」候选科 = 本世 exp 最高 3 科（exp 降序，同分按 SUBJECT_IDS 顺序；零 rng 稳定排序）
func knowledge_keep_candidates(meta: Dictionary) -> Array:
	var m := meta
	var exp_d: Dictionary = m.get("exp") if m.get("exp") is Dictionary else {}
	var arr: Array = []
	for i in SUBJECT_IDS.size():
		var s = SUBJECT_IDS[i]
		arr.append({"s": str(s), "e": _num(exp_d.get(s)), "i": float(i)})
	arr.sort_custom(func(a, b): return float(a.e) > float(b.e) if float(a.e) != float(b.e) else float(a.i) < float(b.i))
	return arr.slice(0, 3)


func begin_life(state: Dictionary, rng: Callable) -> Dictionary:
	if state.phase != "story":
		return {"ok": false, "error": "序章已经结束"}
	var events := start_daily(state, rng)
	return {"ok": true, "events": events}


func create_run(meta, rng: Callable) -> Dictionary:
	var m: Dictionary = meta if meta is Dictionary else {}
	var carry: Dictionary = m.get("statsCarry") if m.get("statsCarry") is Dictionary else {}
	var m_exp: Dictionary = m.get("exp") if m.get("exp") is Dictionary else {}
	var stage_id: String = m.get("stageId") if STAGE_CONFIG.has(m.get("stageId")) else STAGE_ORDER[0]
	var exp := {}
	for s in SUBJECT_IDS:
		exp[s] = r1(max(0.0, _num(m_exp.get(s))))
	var track_in: Array = m.get("track") if m.get("track") is Array else []
	var track_out: Array = []
	for s in track_in:
		if SUBJECT_IDS.has(s):
			track_out.append(s)
	var logics_in: Array = m.get("logics") if m.get("logics") is Array else []
	var logics_out: Array = []
	for id in logics_in:
		if LOGICS.has(id):
			logics_out.append(id)
	var hobbies_in: Array = m.get("hobbies") if m.get("hobbies") is Array else []
	var hobbies_out: Array = []
	for h in hobbies_in:
		if HOBBIES.has(h):
			hobbies_out.append(h)
	var state := {
		"version": VERSION,
		"stageId": stage_id,
		"unitIndex": clampf(roundf(_num(m.get("stageResumeUnit"))), 0.0, float(STAGE_CONFIG[stage_id].units.size() - 1)), # V11 R11-3：高考复读从指定 unit 起跑
		"track": track_out.slice(0, 3) if not track_out.is_empty() else null,
		"trackChanged": false,
		"retainedThisLife": clamp(_num(m.get("retainedThisLife")), 0.0, 9.0),
		"dailyIndex": 0.0,
		"phase": "daily" if (roundf(_num(m.get("stageResumeUnit"))) > 0.0 or stage_id != STAGE_ORDER[0]) else "story", # B34：序章每世一次（仅初一起局）；V11 R11-3 复读跳过
		"round": 0.0,
		"maxRound": _or(STAGE_CONFIG[stage_id].units[int(clampf(roundf(_num(m.get("stageResumeUnit"))), 0.0, float(STAGE_CONFIG[stage_id].units.size() - 1)))].get("weeks"), 8.0),
		# B37 H2/H3：equipSlots 派生化——旧档值 clamp 3-6 兼容读取，学段进入按三能力重算覆盖（升学升格线废止）
		"equipSlots": clamp(_num(m.get("equipSlots")) if m.get("equipSlots") != null else 3.0, 3.0, 6.0),
		"stats": {
			"stamina": clamp(r1(float(INIT_STATS.stamina) + _num(carry.get("stamina"))), 0.0, 100.0),
			"brain": clamp(r1(float(INIT_STATS.brain) + _num(carry.get("brain"))), 0.0, 100.0),
			"mood": clamp(r1(float(INIT_STATS.mood) + _num(carry.get("mood"))), 0.0, 100.0),
			"stress": clamp(r1(float(INIT_STATS.stress) + _num(carry.get("stress"))), 0.0, 100.0),
			"efficiency": clamp(r1(float(INIT_STATS.efficiency) + _num(carry.get("efficiency"))), 0.0, 100.0),
		},
		"thinking": clamp(r1(_num(m.get("thinking"))), 0.0, 100.0),
		"logic": clamp(r1(_num(m.get("logic"))), 0.0, 100.0),
		# V14 T8/T9：心理与幸运基础状态（旧档缺键时按默认值补齐；不影响既有数值引擎）
		"selfId": str(m.get("selfId", "探索中的我")),
		"values": {
			"achievement": clamp(r1(_num((m.get("values") as Dictionary).get("achievement", 50.0)) if m.get("values") is Dictionary else 50.0), 0.0, 100.0),
			"freedom": clamp(r1(_num((m.get("values") as Dictionary).get("freedom", 50.0)) if m.get("values") is Dictionary else 50.0), 0.0, 100.0),
			"connection": clamp(r1(_num((m.get("values") as Dictionary).get("connection", 50.0)) if m.get("values") is Dictionary else 50.0), 0.0, 100.0),
		},
		"happiness": clamp(r1(_num(m.get("happiness", 50.0))), 0.0, 100.0),
		"luck": clamp(r1(_num(m.get("luck", 50.0))), 0.0, 100.0),
		"logics": logics_out,
		"sp": 0.0,
		"review": 0.0, # B36/V11：日常评价分（apply_meta_to_state 从 meta 带入）
		"grantStage": null, "paidSpinsThisWeek": 0.0, # B36/V11：学期保底标记 / 本周付费加转计数
		"exp": exp,
		"items": [],
		"hobbies": hobbies_out,
		"methods": [],
		"equippedMethods": [],
		"equipSlotsView": 0.0,
		"bag": {"level": 0.0, "placed": []},
		"bagStash": [],
		"counters": {},
		"eraFlags": [], "sarsWeeks": 0.0, "weekEventUp": false, "lastTierRank": null,
		"familyItems": [], "houseOwned": false,
		"prep": 0.0,
		"consumables": {"sticker": 0.0, "reroll": 0.0, "lockticket": 0.0, "mindcard": 0.0, "checkup": 0.0, "sprint": 0.0, "questRefresh": 0.0, "talk": 0.0, "intel": 0.0, "coffee": 0.0, "mint": 0.0, "looseleaf": 0.0, "wordcard": 0.0, "highlighter": 0.0, "eyedrop": 0.0, "milk": 0.0, "mockpaper": 0.0, "penrefill": 0.0, "timetape": 0.0, "puzzlebook": 0.0, "fruit": 0.0},
		"usedItemsWeek": [], # B37：消耗品「当周用过」记录（配方条件输入；advance 清）
		"recipeFx": null, # B37：配方当周 fx（settle_round 评估写入）
		"recipeExamFx": null, # B37：配方考试 fx（持续至本场考试）
		"equipSwappedFlag": 0.0, # B37：本周佩戴轮换标记（R35 条件）
		"memory": 0.0, "learning": 0.0, # B37 H2：记忆力/学习能力（0-100；meta 跨世继承）
		"habitLv": {}, # B37 B0：习惯档位（1-3；meta.habitLv 跨世保留）
		"energyRounds": 0.0,
		"springTripUsed": false,
		"springTripActive": false,
		"board": [],
		"habitPool": [],
		"offer": null,
		"awaitingOffer": false,
		"habits": [],
		"habitTrack": {},
		"genericTrack": {},
		"negativeHabits": [],
		"negativeTrack": {},
		"weeklyDraws": 0.0,
		"rerollsThisWeek": 0.0, # V12 退役键（旧档兼容读）；免费加转改 rerollsThisDay 1 次/天
		"rerollsThisDay": 1.0, # V12 §7.4：当日免费加转次数（1+rerollBonus）
		"dayIndex": 1.0, # V12 §9.1：本周第几天（1-based；>weekDays 触发周结）
		"weekDays": 5.0, # V12 §9.1：本周上课天数（学段定数 5/6；sick dayDelta/sars 停课周 2）
		"weekAccum": {}, # V12 §7.3：周累计缓存（五键+扩展键；周一清零）
		"cardPool": [], # V12 §9.1：行为层卡池（念头/惯性/冲动/计划待落）——批 2 供给源，schema 先行
		"cardSource": {}, # V12 §9.1：盘上卡来源标签（审计+UI 用色）——批 2
		"absorbMovesThisDay": 0.0, # 批 2 §15.2.4A：惯性卡改位次数（≤2/天）
		"impulseChoice": null, # 批 2 §15.1.2：冲动卡待应对 {evId, chosen}（天结未应对=压了一天）
		"impulseStreak": 0.0, # 批 2：连续入手冲动天数（冷却输入）
		"activeChains": (m.activeChains as Dictionary).duplicate() if m.get("activeChains") is Dictionary else {},
		"interestClass": str(m.get("interestClass", "")),
		"interestSkills": (m.interestSkills as Dictionary).duplicate() if m.get("interestSkills") is Dictionary else {},
		"chainOutcomes": (m.chainOutcomes as Dictionary).duplicate() if m.get("chainOutcomes") is Dictionary else {},
		"hiddenTraits": (m.hiddenTraits as Array).duplicate() if m.get("hiddenTraits") is Array else [],
		"traitProgress": (m.traitProgress as Dictionary).duplicate() if m.get("traitProgress") is Dictionary else {},
		"linkPickWeekCount": 0.0, # 批 2 T2.8：本周 linkPick 候选次数（cap 2）
		"prevDaySnap": null, # 批 2 §15.2.3：昨日快照 {mood,stamina,stress,unionBond,grace}（状态格零 rng 映射输入）
		"habitWeeklyState": {}, # 批 2 §15.4：周题型产出状态 {bid: {made, lastDay}}（保底权重）
		"impulseFx": null, # 批 2：冲动应对当日 fx（compute_daily 消费）
		"bondEventToday": false, # 批 2 §15.2.3：今日羁绊事件标记（settle_day 快照输入——明日状态格「暖」）
		"stateCellKind": null, # 批 2 §15.2.3：今日状态格档位（vigor/tired/anxious/calm/warm）
		"dayKind": "teach", # V12：当日天类型（teach/rest/monthly/review/final/placement）
		"lockedCells": {}, # V12：锁定格（周级，锁定夹/锁定券）
		"examDay": null, # V12：考试日标记（monthly/final/placement）
		"finalDayNo": 1.0, # V12：期末第几天（1 语数英/2 综合）
		"weakSubjectTag": null, # V12 §15.5：月考最弱科（下周该科经验 +5%）
		"weakSubjectWeek": 0.0, # V12 §15.5：钩子生效周号（=月考周+1）
		"examPerDay": [], # V12 §15.10.3：Boss 连打每天单科权重表
		"examPeDay": false, # V12：体育中考 Boss 天标记
		"finalScores": {}, # V12：期末/分班考天循环判卷累计分（收口评估输入）
		"finalSubjects": [], # V12：期末判卷科目集
		"finalResult": null, # V12：期末/分班考收口结果（finish_stage 消费；=V11 学年考试轮 tier 链）
		"quest": null,
		"questOffer": null,
		"lockTicketActive": false,
		"usedLockOrReroll": false,
		"examPrepUsed": false,
		"sprintSubject": null,
		"pendingPick": null,
		"weekEvent": null,
		"weekCourses": [],
		"pendingSpMult": 1.0,
		"habitOffer": null,
		"awaitingHabitOffer": false,
		"spin": 0.0,
		"settled": false,
		"lastSummary": null,
		"lastSteps": null,
		"roundNotes": [],
		"sessionLog": [],
		"usedClearing": false,
		"posDryStreak": 0.0,
		"shop": null,
		"exam": null,
		"result": null,
		"nextUid": 1.0,
		"schoolBonus": {},
		"schoolId": null,
		"schoolName": null,
		"mockEvent": null,
		"behaviorLanding": [],
		"hand": [],
	}
	apply_meta_to_state(state, m)
	# B37 H2/H3：equipSlots 派生化——学段进入按三能力重算覆盖（旧档值仅兼容读取）
	state.equipSlots = derived_equip_slots({"thinking": state.thinking, "memory": state.memory, "learning": state.learning})
	var habit_pool: Array = []
	for id in HABIT_START_POOL:
		habit_pool.append({"uid": "h" + str(int(state.nextUid)), "id": id, "tier": 1.0})
		state.nextUid = float(state.nextUid) + 1.0
	state.habitPool = habit_pool
	var events: Array = []
	if state.phase != "story":
		for e in start_daily(state, rng):
			events.append(e)
	return {"state": state, "events": events}

