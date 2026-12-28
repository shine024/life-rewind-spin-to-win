/* 《满分转盘 / Full Marks Reel》网页验证版 · 核心规则引擎（无 DOM 依赖，可在 Node 中直接跑模拟） */
(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    // Node：从 web/data/*.json 读取配置（相对 engine.js 解析）
    const D = {
      subjects: require('./data/subjects.json'),
      knowledge: require('./data/knowledge.json'),
      stages: require('./data/stages.json'),
      tiers: require('./data/tiers.json'),
      questions: require('./data/questions.json'),
      story: require('./data/story.json'),
      systemLines: require('./data/system_lines.json'),
      items: require('./data/items.json'),
      methods: require('./data/methods.json'),
      habits: require('./data/habits.json'),
      negatives: require('./data/negatives.json'),
      logics: require('./data/logics.json'),
      endings: require('./data/endings.json')
    };
    module.exports = factory(D);
  } else root.FMR = factory(root.FMR_DATA);
})(typeof globalThis !== 'undefined' ? globalThis : this, function (D) {
  'use strict';
  D = D || {};

  const VERSION = 9;

  // ============ 可调参数（验证版数值） ============
  const FULL_SCORE = 1000; // 语数英各 1000，总分 3000
  const SP_PER_EXP = 2.0; // 0.6：1 经验 = 1.5 积分（周制经验产出减半，保障商城经济）
  const EXAM_ROUNDS = 6; // 0.6：期末 6 周
  const SHOP_EVERY = 4; // 第 4 / 8 周结算后提示进商城
  // ============ 学段与周课表（V9：data/stages.json 驱动，units 序列）============
  const STAGES_DATA = D.stages;
  const STAGE_CONFIG = STAGES_DATA.stages;
  const STAGE_ORDER = STAGES_DATA.order;
  const STAGE_ID = 'junior_y1';             // 默认学段（兼容旧导出；运行时以 state.stageId 为准）
  const STAGE = STAGE_CONFIG[STAGE_ID];
  const WEEK_SCHEDULE = STAGE.schedule;      // 兼容旧导出：默认学段课表
  const DAILY_ROUNDS = 8;                    // 兼容旧导出：默认日常局周数
  const stageOf = (state) => STAGE_CONFIG[state.stageId] || STAGE;
  const unitOf = (state) => stageOf(state).units[state.unitIndex || 0];
  // 考试计分科目：gaokao = 语数英 + 选科 3 门；其余按 unit.subjects；只考本学段课表开过的科目
  const examSubjectsOf = (state, unit) => {
    let subs;
    if (unit.subjects === 'gaokao') subs = ['chinese', 'math', 'english'].concat((state.track || []).slice(0, 3));
    else subs = unit.subjects || ['chinese', 'math', 'english'];
    const sch = scheduleOf(state);
    const learned = subs.filter(s => sch[s]);
    return learned.length ? learned : subs.slice(0, 3);
  };
  // 周课表（V9）：选科后把选科三门各加 scheduleTrackEach；未选科（高二前默认全开）
  const scheduleOf = (state) => {
    const stg = stageOf(state);
    const sch = { ...stg.schedule };
    if (stg.scheduleTrackEach && Array.isArray(state.track)) {
      for (const sid of state.track.slice(0, 3)) sch[sid] = (sch[sid] || 0) + stg.scheduleTrackEach;
    }
    return sch;
  };
  const WEEK_EVENT_RATE = 0.35;                  // 正面周事件触发率
  const NEG_EVENT_RATE = 0.15;                   // 条件负面事件概率（逐个判）
  const WEEK_EVENTS = [
    { id: 'quiz',     name: '突击小测', icon: '📝', desc: '本周数学课时经验 ×1.3，压力 +2' },
    { id: 'seat',     name: '换座位',   icon: '🔄', desc: '本周行为落位强制重摇一次' },
    { id: 'activity', name: '课外活动', icon: '🎨', desc: '本周多 1 个玩耍格' },
    { id: 'praise',   name: '老师表扬', icon: '🌟', desc: '本周心情 +5，思考 +1' },
    { id: 'sick',     name: '生病请假', icon: '🤒', desc: '本周课时少 1 格，体力 -5' },
    { id: 'parent',   name: '家长会',   icon: '🏫', desc: '本周压力 +3，下周积分获取 +20%' },
    // V10.2 A 批（无条件池，温和档）
    { id: 'buddyHelp', name: '同学互助', icon: '🤝', desc: '本周积分 +10，心情 +3' },
    { id: 'canteen',   name: '食堂新窗口', icon: '🍜', desc: '本周心情 +4' },
    { id: 'blackout',  name: '停电晚自习', icon: '🕯️', desc: '本周思考 +2，压力 +2' },
    { id: 'rankSwing', name: '月考排名波动', icon: '📊', desc: '本周心情随机 ±5' },
    { id: 'sprint',    name: '期末冲刺周', icon: '🔥', desc: '本周经验 ×1.1，压力 +3' },
    { id: 'sportsMeet', name: '运动会', icon: '🏃', desc: '本周心情 +8，体力 -4' },
    { id: 'fluSeason', name: '换季感冒潮', icon: '🤧', desc: '本周体力 -4' },
    { id: 'library',   name: '图书馆新书', icon: '📚', desc: '本周语文课经验 ×1.1' },
    { id: 'newYear',   name: '元旦联欢', icon: '🎉', desc: '本周心情 +10，压力 -5' },
    { id: 'contestSign', name: '竞赛报名', icon: '✍️', desc: '本周思考 +2，压力 +3' },
    { id: 'selfCheck', name: '自习小灶', icon: '💡', desc: '本周自习课经验 ×1.15' },
    { id: 'morningRun', name: '晨跑打卡', icon: '🌅', desc: '本周体力 +5，压力 -2' },
    { id: 'boardNews', name: '黑板报征稿', icon: '🖌️', desc: '本周心情 +5，积分 +8' },
    { id: 'rainDay',   name: '连绵阴雨', icon: '🌧️', desc: '本周心情 -3' },
  ];
  const SENIOR_IDS = ['senior_y1', 'senior_y2', 'senior_y3'];
  const JUNIOR_PLUS = ['junior_y1', 'junior_y23'].concat(SENIOR_IDS);
  // V9 扩充周事件（§九）
  const EXTRA_WEEK_EVENTS = [
    { id: 'contestEv', name: '竞赛机会', icon: '🏆', desc: '本周数学课时经验 ×1.15。报名还是让贤？（数学 ≥B 时出现）', cond: s => levelOfExp(s.exp.math) >= 4, choices: [
      { id: 'contest_go', label: '报名参赛', desc: '思考 +3、压力 +4', fx: { think: 3, stress: 4 } },
      { id: 'contest_pass', label: '专心课内', desc: '心情 +4、积分 +10', fx: { mood: 4, sp: 10 } }
    ] },
    { id: 'artFest', name: '艺术节', icon: '🎭', desc: '本周心情 +10、积分 +20。登台还是幕后？（有爱好时出现）', cond: s => (s.hobbies || []).length > 0, choices: [
      { id: 'art_stage', label: '登台表演', desc: '心情 +6、体力 -4', fx: { mood: 6, stamina: -4 } },
      { id: 'art_help', label: '幕后帮忙', desc: '同学羁绊 +1、积分 +10', fx: { classBond: 1, sp: 10 } }
    ] },
    { id: 'love', name: '早恋/暗恋', icon: '💌', desc: '青春期的心事：递纸条还是憋着？', cond: s => JUNIOR_PLUS.includes(s.stageId), choices: [
      { id: 'love_note', label: '递纸条', desc: '心情 +10、效率 -5', fx: { mood: 10, eff: -5 } },
      { id: 'love_hold', label: '憋着', desc: '压力 +8、思考 +2', fx: { stress: 8, think: 2 } }
    ] },
    { id: 'peExam', name: '体育中考', icon: '🏅', desc: '初三体测：突击特训还是保文化课？（体力 ≥60 结算心情 +5；<40 心情 -3）', cond: s => s.stageId === 'junior_y23', choices: [
      { id: 'pe_train', label: '突击特训', desc: '体力 +6、压力 +3', fx: { stamina: 6, stress: 3 } },
      { id: 'pe_keep', label: '保文化课', desc: '思考 +2、心情 -2', fx: { think: 2, mood: -2 } }
    ] },
    // V10.2 B 批 · 年代事件线（eraYear/eraMonth 判定；一次性事件 once 键）
    { id: 'olympicBid', name: '北京申奥成功', icon: '🎆', desc: '申奥之夜，本夜如何度过？（一次性）', cond: s => !eraOnce(s, 'olympic') && s.round <= 2 && eraYear(s) >= 2001, once: 'olympic', choices: [
      { id: 'olympic_sq', label: '去广场欢庆', desc: '心情 +15、全科经验 ×0.9（熬夜）', fx: { mood: 15, expAllMult: 0.9 } },
      { id: 'olympic_study', label: '在家刷题', desc: '本周数学经验 ×1.3、心情 -5', fx: { mathExpMult: 1.3, mood: -5 } },
      { id: 'olympic_tv', label: '同学家看 TV', desc: '心情 +8、同学羁绊 +1', fx: { mood: 8, classBond: 1 } }
    ] },
    { id: 'qqChat', name: 'QQ 网聊', icon: '💬', desc: '小企鹅头像在闪：聊还是不聊？', cond: s => JUNIOR_PLUS.includes(s.stageId), choices: [
      { id: 'qq_allnight', label: '聊个通宵', desc: '心情 +8、效率 -5', fx: { mood: 8, eff: -5 } },
      { id: 'qq_quiet', label: '只看不说', desc: '心情 +4', fx: { mood: 4 } }
    ] },
    { id: 'jayAlbum', name: '周杰伦新专辑', icon: '🎧', desc: '随身听单曲循环：心情 +8', cond: s => eraYear(s) >= 2002 },
    { id: 'yaoNba', name: '姚明登陆 NBA', icon: '🏀', desc: '本周体育课热血加倍（体育产出隐含）', cond: s => eraYear(s) >= 2002 },
    { id: 'superGirl', name: '超级女声', icon: '🎤', desc: '全班都在追：追直播还是偷偷练歌？', cond: s => eraYear(s) === 2005, choices: [
      { id: 'sg_watch', label: '全班追直播', desc: '心情 +8', fx: { mood: 8 } },
      { id: 'sg_practice', label: '偷偷练歌', desc: '思考 +2、心情 +3', fx: { think: 2, mood: 3 } }
    ] },
    { id: 'phs', name: '家里买了小灵通', icon: '📞', desc: '联系方便：心情 +3，积分 +10（一次）', cond: s => !eraOnce(s, 'phs') && eraYear(s) >= 2003, once: 'phs' },
    { id: 'sars', name: '非典停课', icon: '😷', desc: '停课两周（产出 ×0.8）：在家自习还是通宵游戏？', cond: s => eraYear(s) === 2003 && eraMonth(s) >= 2 && eraMonth(s) <= 6, choices: [
      { id: 'sars_study', label: '在家自习', desc: '思考 +3、心情 -8', fx: { think: 3, mood: -8 } },
      { id: 'sars_game', label: '通宵游戏', desc: '心情 +15、压力 +5', fx: { mood: 15, stress: 5 } }
    ] },
    { id: 'netBan', name: '网吧严查', icon: '🚫', desc: '查得严：还去吗？', cond: s => eraYear(s) >= 2002, neg: true, choices: [
      { id: 'netban_go', label: '翻墙去', desc: '心情 +12、压力 +8', fx: { mood: 12, stress: 8 } },
      { id: 'netban_no', label: '不去了', desc: '积分 +10、心情 -6', fx: { sp: 10, mood: -6 } }
    ] },
    // V10.2 C 批 · 同学点缀
    { id: 'noteLend', name: '同学借笔记', icon: '📒', desc: 'TA 借走了你的笔记，还回来时夹了张字条', cond: s => JUNIOR_PLUS.includes(s.stageId) },
    { id: 'dutyTogether', name: '一起值日', icon: '🧹', desc: '和同学打扫卫生：心情 +5，体力 -3', cond: s => JUNIOR_PLUS.includes(s.stageId) },
    { id: 'paperNote', name: '传纸条', icon: '📄', desc: '上课传纸条被没收：心情 +4，压力 -2', cond: s => JUNIOR_PLUS.includes(s.stageId) },
    { id: 'teased', name: '被起哄', icon: '😜', desc: '同学起哄你和 TA：心情 -3', cond: s => JUNIOR_PLUS.includes(s.stageId) },
    { id: 'birthday', name: '同学生日', icon: '🎂', desc: '凑份子买礼物：心情 +6，积分 -10', cond: s => JUNIOR_PLUS.includes(s.stageId) },
    // V10.2 D 批 · 家庭事件链
    { id: 'reportGood', name: '成绩单签字·进步', icon: '✍️', desc: '爸妈很满意：积分 +20，心情 +5', cond: s => (s.lastTierRank != null && s.lastTierRank >= 2) },
    { id: 'reportBad', name: '成绩单签字·下滑', icon: '📉', desc: '爸妈脸色不好：压力 +8，本周积分 -10%', cond: s => (s.lastTierRank != null && s.lastTierRank === 0), neg: true },
    { id: 'houseTalk', name: '学区房话题', icon: '🏠', desc: '饭桌话题：好学校与学区房', cond: s => s.stageId === 'junior_y1' },
    { id: 'newYearMoney', name: '压岁钱', icon: '🧧', desc: '过年的压岁钱：积分 +30', cond: s => (eraMonth(s) === 1 || eraMonth(s) === 2) && eraYear(s) >= 2002 },
    { id: 'siblingShare', name: '哥哥的旧教辅', icon: '📖', desc: '旧书不旧：语/数课经验 ×1.05（一世）', cond: s => !eraOnce(s, 'sibling') && s.stageId === 'junior_y1', once: 'sibling' },
    { id: 'tutorOffer', name: '爸妈请家教', icon: '👩‍🏫', desc: '成绩单之后：单科经验 +15%/周（一世）', cond: s => (s.lastTierRank != null && s.lastTierRank === 0) && !eraOnce(s, 'tutor'), once: 'tutor' },
    { id: 'consoleGift', name: '考试季的游戏机', icon: '🎮', desc: '爸妈松口买了游戏机：心情 +10，压力 -5（一世）', cond: s => s.stageId === 'senior_y1' && !eraOnce(s, 'console'), once: 'console' },
    { id: 'expectTalk', name: '父母的期望', icon: '🎯', desc: '望子成龙：任务奖励 +10%，压力 +3/周（一世）', cond: s => !eraOnce(s, 'expect') && (s.lastTierRank != null && s.lastTierRank >= 2), once: 'expect' }
  ];
  const EXTRA_NEG_EVENTS = [
    { id: 'familyStorm', name: '家庭变故', icon: '⛈️', neg: true, desc: '家里的难处：咬牙扛还是投奔同学？（每世首次损失减半）', cond: () => true, rate: 0.04, relief: 'familyRelief', choices: [
      { id: 'storm_hold', label: '咬牙扛住', desc: '压力 +10、积分 -20', fx: { stress: 10, sp: -20 } },
      { id: 'storm_friend', label: '同学家借住', desc: '心情 -5、同学羁绊 +2', fx: { mood: -5, classBond: 2 } }
    ] },
    { id: 'parentsFight', name: '父母吵架', icon: '💢', neg: true, desc: '门外的争吵：躲进题海还是找他们谈？（每世首次损失减半）', cond: () => true, rate: 0.03, relief: 'fightRelief', choices: [
      { id: 'fight_hide', label: '躲进题海', desc: '压力 +5、思考 +3', fx: { stress: 5, think: 3 } },
      { id: 'fight_talk', label: '找他们谈', desc: '积分 -20、压力 -10', fx: { sp: -20, stress: -10 } }
    ] }
  ];
  const NEG_WEEK_EVENTS = [
    { id: 'phone',  name: '沉迷手机', icon: '📱', neg: true, cond: s => (s.counters.playHeavyStreak || 0) >= 3, desc: '本周多 1 玩耍格、积分 -10%。上交还是躲着刷？', choices: [
      { id: 'phone_hand', label: '主动上交', desc: '思考 +2、心情 -5、压力 +3', fx: { think: 2, mood: -5, stress: 3 } },
      { id: 'phone_keep', label: '躲着继续刷', desc: '心情 +6、效率 -5', fx: { mood: 6, eff: -5 } }
    ] },
    { id: 'rebel',  name: '叛逆期',   icon: '😤', neg: true, cond: s => s.stats.stress > 60 && s.stats.mood < 40, desc: '本周正向权重减半、心情 -2。硬刚还是冷静？', choices: [
      { id: 'rebel_clash', label: '硬刚一场', desc: '心情 +5、压力 +6', fx: { mood: 5, stress: 6 } },
      { id: 'rebel_calm', label: '冷静回避', desc: '压力 -3、思考 +2', fx: { stress: -3, think: 2 } }
    ] },
    { id: 'doubt',  name: '心魔反问', icon: '🌀', neg: true, cond: s => (s.negativeHabits || []).length >= 2, desc: '本周思考获取减半。「我还行吗？」——硬扛还是透气？', choices: [
      { id: 'doubt_push', label: '咬牙硬扛', desc: '思考 +3、压力 +5', fx: { think: 3, stress: 5 } },
      { id: 'doubt_rest', label: '请假透气', desc: '压力 -8、心情 +3', fx: { stress: -8, mood: 3 } }
    ] },
    { id: 'cold',   name: '感冒请假', icon: '🤧', neg: true, cond: s => s.stats.stamina < 40, desc: '本周体力 -6、落位少 1 张。卧床还是硬扛？', choices: [
      { id: 'cold_rest', label: '卧床休息', desc: '体力 +8、心情 +2', fx: { stamina: 8, mood: 2 } },
      { id: 'cold_hard', label: '带病硬扛', desc: '思考 +2、体力 -4、压力 +3', fx: { think: 2, stamina: -4, stress: 3 } }
    ] }
  ];
  // ============ V10.2 年代与同学点缀 ============
  const CLASSMATE_NAMES = ['林小雨', '陈皓', '王梦琪', '赵子轩', '李思远', '周婷婷', '吴宇森', '郑凯'];
  // 学段 → 日历段（重生 2001-09 初一开学；中考 2004-06、高考 2007-06）
  // junior_y1: 2001-09 ~ 2002-07 | junior_y23: 2002-09 ~ 2004-06
  // senior_y1: 2004-09 ~ 2005-07 | senior_y2: 2005-09 ~ 2006-07 | senior_y3: 2006-09 ~ 2007-06
  function eraRangeOf(state) {
    const sid = state.stageId;
    if (sid === 'junior_y1') return { y0: 2001, m0: 9, y1: 2002, m1: 7 };
    if (sid === 'junior_y23') return { y0: 2002, m0: 9, y1: 2004, m1: 6 };
    if (sid === 'senior_y1') return { y0: 2004, m0: 9, y1: 2005, m1: 7 };
    if (sid === 'senior_y2') return { y0: 2005, m0: 9, y1: 2006, m1: 7 };
    if (sid === 'senior_y3') return { y0: 2006, m0: 9, y1: 2007, m1: 6 };
    return { y0: 2001, m0: 9, y1: 2002, m1: 7 };
  }
  // 当前周在学段内的进度 0~1（unit 序 + round）
  function eraProgress(state) {
    const units = (STAGE_CONFIG[state.stageId] || { units: [{}] }).units;
    const ui = Math.min(state.unitIndex || 0, units.length - 1);
    let before = 0;
    let total = 0;
    for (let i = 0; i < units.length; i++) total += units[i].weeks || 8;
    for (let i = 0; i < ui; i++) before += units[i].weeks || 8;
    const cur = Math.min((state.round || 1) - 1, units[ui].weeks || 8);
    return Math.min(1, (before + cur) / Math.max(1, total));
  }
  // 日历年月插值：学段日历段 × 进度
  function eraNow(state) {
    const r = eraRangeOf(state);
    const p = eraProgress(state);
    const startM = (r.y0 - 2000) * 12 + r.m0;
    const endM = (r.y1 - 2000) * 12 + r.m1;
    const cur = Math.round(startM + (endM - startM) * p);
    return { y: 2000 + Math.floor((cur - 1) / 12), m: ((cur - 1) % 12) + 1 };
  }
  function eraYear(state) { return eraNow(state).y; }
  function eraMonth(state) { return eraNow(state).m; }
  function eraOnce(state, flag) { // 一次性年代事件门
    if (!state.eraFlags) state.eraFlags = [];
    return state.eraFlags.includes(flag);
  }
  function eraMark(state, flag) {
    if (!state.eraFlags) state.eraFlags = [];
    if (!state.eraFlags.includes(flag)) state.eraFlags.push(flag);
  }
  function classmateName(state, rng) { // 同学事件取名（同 seed 两侧一致）
    const pool = CLASSMATE_NAMES;
    const i = Math.floor(rng() * pool.length) % pool.length;
    return pool[i];
  }
  const PREP_MAX = 20;        // 学习准备度上限
  const PREP_SPRINT_COST = 3; // 考试冲刺消耗
  const DRAW_FREE_PER_WEEK = 3; // V11 R11-6：每周免费定向抽取 3 次（输入端不征税）
  const DRAW_PRICE = 20;        // 积分再抽价
  const COUNTER_KEYS = ['clears', 'readingHits', 'mathThink', 'calmStreak', 'contestEvents', 'morningPlaced', 'playHeavyStreak', 'weekClears', 'genericTimemanage', 'genericReview', 'genericExercise', 'listenHomework', 'handupPlaced', 'notesPlaced'];
  const BOSS_MATH_WEIGHT = 2; // 期末 Boss：数学题刷新权重 ×2
  const OUTER_SLOTS = 12; // 外圈 12 格：行为/答题行为随机落位，最多 12 张
  const DAILY_PLAY_CELLS = 3; // 中央 3×3：6 格当前课时（固定次数）+ 3 格玩耍
  const OFFER_COUNT = 3; // 每次三选一
  const HABIT_START_POOL = ['listen', 'listen', 'homework', 'roughhouse', 'daydream'];
  const EXAM_START_POOL = ['review', 'review', 'check', 'focus', 'guess', 'nervous', 'skip'];
  const BEHAVIOR_OFFER_W = { listen: 18, homework: 18, handup: 16, sleep: 14, notes: 14, morning: 14, roughhouse: 11, daydream: 11, chatBeh: 11 };
  const ANSWER_OFFER_W = { review: 18, check: 16, focus: 16, guess: 10, nervous: 10, skip: 6 };
  const MAX_METHODS = 4; // 四角方法槽位上限
  const METHOD_OFFER_RATE = 0.3; // 三选一里出现「学习方法牌」的概率
  const HABIT_NEED = 4; // 同一行为与安排累计 4 点交互 → 获得习惯养成资格
  const HABIT_ROUND_CAP = 3; // 单个行为每回合最多累计 3 点（避免一回合直接成熟）
  const HABIT_MAX_OFFER = 3; // （0.6 起习惯自动点亮，此值仅保留兼容）
  const BAG_LEVELS = [
    { lv: 0, w: 2, h: 2, price: 0 },
    { lv: 1, w: 3, h: 2, price: 80 },
    { lv: 2, w: 3, h: 3, price: 120 },
    { lv: 3, w: 4, h: 3, price: 180 },
    { lv: 4, w: 4, h: 4, price: 0 }   // 学段成就（实验档升学）解锁
  ];

  // ============ 基础定义 ============
  const SUBJECT_IDS = Object.keys(D.subjects); // V9：9 科
  const STAT_KEYS = ['stamina', 'brain', 'mood', 'stress', 'efficiency'];

  const LEVELS = D.knowledge.levels;      // web/data/knowledge.json
  const LEVEL_EXP = D.knowledge.levelExp; // F0/E60/D150/C260/B390/A550/S730

  const SUBJECTS = D.subjects; // web/data/subjects.json

  const COURSES = (function () {
    const out = {};
    for (const sid of SUBJECT_IDS) {
      const s = SUBJECTS[sid];
      out[sid] = { id: sid, name: s.name + '课', icon: s.icon, base: s.courseBase, sub: s.name + ' +' + s.courseBase, desc: '每格：' + s.name + '经验 +' + s.courseBase + '/回合', subject: sid };
    }
    out.pe = { id: 'pe', name: '体育课', icon: '⚽', base: 0, sub: '体力+2 压力-1', desc: '每格：体力 +2，压力 -1；邻接课间打闹额外心情 +1', subject: null };
    out.self = { id: 'self', name: '自习课', icon: '📝', base: 1.0, sub: '在修科目各 +1.0', desc: '每格：当前学段在修科目各 +1.0 经验；邻接错题本 ×2', subject: null };
    out.meeting = { id: 'meeting', name: '班会课', icon: '🧑‍🏫', base: 0, sub: '心情+1 压力-1', desc: '每格：心情 +1，压力 -1', subject: null };
    return out;
  })();

  // 0.6：周课表见 WEEK_SCHEDULE（每周各科名义次数，落位随机抽格）

  const PLAY_SYMBOLS = {
    play: { id: 'play', name: '课间玩耍', icon: '🎈', short: '玩耍', weight: 45, base: true, sub: '心情+1', desc: '每格：心情 +1，无知识产出' },
    daze: { id: 'daze', name: '发呆', icon: '💭', short: '发呆', weight: 30, base: true, sub: '无产出', desc: '每格：无产出，占格位' },
    chat: { id: 'chat', name: '闲聊', icon: '💬', short: '闲聊', weight: 25, base: true, sub: '心情+0.5 效-0.5', desc: '每格：心情 +0.5，效率 -0.5' },
    reading: { id: 'reading', name: '阅读课外书', icon: '📚', short: '阅读', base: false, sub: '语文+1 脑+0.5', desc: '每格：语文经验 +1，脑力 +0.5' },
    sports: { id: 'sports', name: '体育运动', icon: '🏃', short: '运动', base: false, sub: '体+1 效+1 压-0.5', desc: '每格：体力 +1，效率 +1，压力 -0.5' },
    grind: { id: 'grind', name: '刷题机', icon: '💻', short: '刷题', base: false, sub: '数/英+1 压+0.5', desc: '每格：数学经验 +1，英语经验 +1，压力 +0.5' },
    hobbyact: { id: 'hobbyact', name: '爱好活动', icon: '🎨', short: '爱好', base: false, sub: '心情+2 思考+0.5', desc: '每格：心情 +2，思考 +0.5，学习点 +0.3' }
  };
  const BASE_PLAY_IDS = ['play', 'daze', 'chat'];

  const BEHAVIORS = {
    listen: { id: 'listen', name: '认真听讲', icon: '👂', positive: true, pool: true, desc: '每邻接一格课时，该格经验等效 +0.3×等级（多格叠加）；心情 -0.5/回合' },
    homework: { id: 'homework', name: '按时作业', icon: '✍️', positive: true, pool: true, desc: '邻接语/数/英课时经验 +等级/格；无副作用' },
    handup: { id: 'handup', name: '举手发言', icon: '🙋', positive: true, pool: true, desc: '邻接数学课思考 +等级/格；压力 +0.5/回合' },
    sleep: { id: 'sleep', name: '早睡早起', icon: '🌙', positive: true, pool: true, desc: '全局：体力 +1，压力 -1，效率 +1' },
    roughhouse: { id: 'roughhouse', name: '课间打闹', icon: '💥', positive: false, pool: true, desc: '邻接课时经验 -1/格；心情 +2，体力 -1，脑力 -1；邻接体育课额外心情 +1/格' },
    daydream: { id: 'daydream', name: '走神发呆', icon: '🌫️', positive: false, pool: true, desc: '每邻接一格课时，该格经验等效 -0.5（多格叠加）；脑力 -1' },
    chatBeh: { id: 'chatBeh', name: '闲聊', icon: '🗣️', positive: false, pool: true, desc: '全局：心情 +1；无知识产出' },
    notes: { id: 'notes', name: '整理笔记', icon: '📝', positive: true, pool: true, desc: '每邻接一格课时，该格经验等效 +0.25×等级（多格叠加）；脑力 +0.5/回合' },
    morning: { id: 'morning', name: '晨读', icon: '☀️', positive: true, pool: true, desc: '每邻接一格语文课/英语课，该格经验等效 +0.2×等级（多格叠加）；心情 -0.3/回合' }
  };
  const BEHAVIOR_POOL = Object.values(BEHAVIORS).filter(b => b.pool);

  // V9：方法数据在 data/methods.json；desc 由数值模板生成
  const METHODS_DATA = D.methods.methods;
  const METHOD_ORDER = D.methods.order;
  const STARTER_METHODS = D.methods.starters;
  const METHODS = (function () {
    const out = {};
    for (const id of METHOD_ORDER) {
      const d = METHODS_DATA[id];
      out[id] = {
        id, name: d.name, icon: d.icon, maxLv: d.maxLv, specRef: d.specRef,
        dailyDesc: (lv) => d.desc,
        examDesc: (lv) => d.desc
      };
    }
    return out;
  })();
  const METHOD_UP_NEED = (lv) => lv + 1; // Lv1→2 需 2 点顿悟进度，Lv2→3 需 3 点
  const EPIPHANY_RATE = 0.05;            // 顿悟：本周 ≥2 个方法同时满足条件时触发

  // ============ 方法组合解锁（0.6）：盘外技能树 + 佩戴 ============
  // V9：声明式解锁条件解析（data/methods.json unlock.cond）
  // 支持：level{sub:idx} / countersGe{key:n} / thinking:n / habit:id / prep:n
  const METHOD_UNLOCK = {};
  for (const id of METHOD_ORDER) {
    const u = METHODS_DATA[id].unlock;
    if (!u) continue;
    METHOD_UNLOCK[id] = { desc: u.desc, cond: u.cond };
  }
  function unlockCondMet(state, cond) {
    if (!cond) return true;
    if (cond.level) for (const s of Object.keys(cond.level)) { if (levelOfExp(state.exp[s] || 0) < cond.level[s]) return false; }
    if (cond.countersGe) for (const k of Object.keys(cond.countersGe)) { if ((state.counters[k] || 0) < cond.countersGe[k]) return false; }
    if (cond.thinking != null && state.thinking < cond.thinking) return false;
    if (cond.habit && !(state.habits || []).includes(cond.habit)) return false;
    if (cond.prep != null && (state.prep || 0) < cond.prep) return false;
    return true;
  }
  // 每周结算后检查：解锁 / 顿悟进度 / 顿悟爆发
  function checkMethodUnlocks(state, rng, events) {
    events = events || [];
    let satisfied = 0;
    for (const id of METHOD_ORDER) {
      const cond = METHOD_UNLOCK[id];
      if (!cond) continue;
      const met = unlockCondMet(state, cond.cond);
      const owned = state.methods.find(x => x.id === id);
      if (!owned) {
        if (met) {
          satisfied += 1;
          state.methods.push({ id, lv: 1, progress: 0 });
          state.roundNotes.push({ type: 'method', text: `🔓 方法解锁：${METHODS[id].icon} ${METHODS[id].name} Lv1（${cond.desc}）`, tone: 'item' });
          events.push({ type: 'methodUnlock', id });
        }
      } else if (owned.lv < METHODS[id].maxLv && met) {
        satisfied += 1;
        owned.progress = (owned.progress || 0) + 1;
        if (owned.progress >= METHOD_UP_NEED(owned.lv)) {
          owned.lv += 1; owned.progress = 0;
          state.roundNotes.push({ type: 'method', text: `🔼 ${METHODS[id].icon} ${METHODS[id].name} 升到 Lv${owned.lv}（条件达成）`, tone: 'item' });
          events.push({ type: 'methodUp', id, lv: owned.lv, byCondition: true });
        } else {
          events.push({ type: 'methodProgress', id, progress: owned.progress });
        }
      }
    }
    // 顿悟：本周 ≥2 个方法同时满足条件 → 5% 直获进展
    if (satisfied >= 2 && rng() < EPIPHANY_RATE) {
      const cands = METHOD_ORDER.map(id => ({ id, owned: state.methods.find(x => x.id === id) }))
        .filter(x => METHOD_UNLOCK[x.id] && unlockCondMet(state, METHOD_UNLOCK[x.id].cond) && (!x.owned || x.owned.lv < METHODS[x.id].maxLv));
      if (cands.length) {
        const pick = pickOne(cands, rng);
        if (!pick.owned) {
          state.methods.push({ id: pick.id, lv: 1, progress: 0 });
          events.push({ type: 'methodUnlock', id: pick.id, epiphany: true });
        } else {
          pick.owned.progress = (pick.owned.progress || 0) + 1;
          if (pick.owned.progress >= METHOD_UP_NEED(pick.owned.lv)) { pick.owned.lv += 1; pick.owned.progress = 0; events.push({ type: 'methodUp', id: pick.id, lv: pick.owned.lv, epiphany: true }); }
          else events.push({ type: 'methodProgress', id: pick.id, progress: pick.owned.progress, epiphany: true });
        }
        state.roundNotes.push({ type: 'method', text: `💡 顿悟！${METHODS[pick.id].icon} ${METHODS[pick.id].name} 直获进展`, tone: 'item' });
      }
    }
    return events;
  }

  // ============ 背包装备（0.6）：按形状占格，触底边出口行生效 ============
  const BAG_EQUIP_ORDER = ['bookset', 'gym', 'aiTablet', 'hobbyact', 'bagpack', 'lockclip', 'rerollcore', 'printer', 'artset', 'labkit', 'polyaBook', 'nce'];
  const BAG_EQUIPS = D.items.equips; // web/data/items.json（V12 12 件装备，R12-6 全量瘦身）

  const ITEMS = (function () {
    const out = {};
    for (const k of Object.keys(D.items.consumables)) out[k] = D.items.consumables[k];
    out.bag1 = { id: 'bag1', name: '背包扩容 Lv1', icon: '🧰', price: 80, kind: 'bagup', tag: '系统商城', desc: '背包扩到 3×2（6 格）' };
    out.bag2 = { id: 'bag2', name: '背包扩容 Lv2', icon: '🧰', price: 120, kind: 'bagup', tag: '系统商城', desc: '背包扩到 3×3（9 格）' };
    out.bag3 = { id: 'bag3', name: '背包扩容 Lv3', icon: '🧰', price: 180, kind: 'bagup', tag: '系统商城', desc: '背包扩到 4×3（12 格）' };
    out.tutor = D.items.family.tutor; // 商城代售家庭物品
    out.cram = D.items.family.cram;
    out.phone = D.items.family.phone;
    return out;
  })();
  const FAMILY_ITEMS = D.items.family; // §6.3 家庭/社会物品（事件用）
  // ============ V10.2 R1：家庭/社会物品获得链 ============
  const FAMILY_ITEM_IDS = Object.keys(FAMILY_ITEMS);
  // 本世已获得的家庭物品（去重、一世一次）；state.familyItems 局内字段
  function grantFamilyItem(state, id, events) {
    if (!FAMILY_ITEMS[id]) return false;
    if (!state.familyItems) state.familyItems = [];
    if (state.familyItems.includes(id)) return false;
    state.familyItems.push(id);
    if (id === 'house' && !state.houseOwned) { state.houseOwned = true; }
    if (events) events.push({ type: 'familyItem', id });
    state.roundNotes.push({ type: 'event', text: `${FAMILY_ITEMS[id].icon} 获得家庭物品「${FAMILY_ITEMS[id].name}」：${FAMILY_ITEMS[id].desc}`, tone: 'item' });
    return true;
  }
  function famCourseWeight(state, cid) {
    const fam = state.familyItems || [];
    let w = 1;
    if (fam.includes('tutor') && cid === 'math') w *= 1.15;
    if (fam.includes('cram') && (cid === 'chinese' || cid === 'english')) w *= 1.15;
    return w;
  }
  const SHOP_ORDER = ['bag1', 'bag2', 'bag3', 'bookset', 'gym', 'aiTablet', 'hobbyact', 'bagpack', 'lockclip', 'rerollcore', 'xueba', 'spring', 'sticker', 'reroll', 'energy']; // V12 R12-6：装备 22→12；锁定券并入章节规则（孤儿购买链移除）
  const SHOP_SECTIONS = [
    { name: '背包扩容', ids: ['bag1', 'bag2', 'bag3'] },
    { name: '背包装备', ids: BAG_EQUIP_ORDER },
    { name: '方法', ids: ['xueba'] },
    { name: '一次性', ids: ['spring'] },
    { name: '消耗品', ids: ['sticker', 'reroll', 'energy', 'mindcard', 'checkup', 'sprint', 'talk'] }, // V11 R11-6：锁定券并入章节规则、任务刷新券/情报卡砍除
    { name: '家庭·社会', ids: ['tutor', 'cram', 'phone'] }
  ];

  const HOBBIES = {
    reading: { id: 'reading', name: '喜爱阅读', icon: '📖', symbol: 'reading', desc: '每回合自动 1 格玩耍变阅读；脑力 +0.5/回合，思考 +1/回合' },
    sports: { id: 'sports', name: '喜爱运动', icon: '🏃', symbol: 'sports', desc: '每回合自动 1 格玩耍变体育；体力 +0.5/回合，压力 -0.5/回合' },
    grind: { id: 'grind', name: '习惯刷题', icon: '🧠', symbol: 'grind', desc: '每回合自动 1 格玩耍变刷题机；数学/英语经验 +0.5/回合，脑力 -0.3/回合' },
    hobby: { id: 'hobby', name: '有爱好', icon: '🎨', symbol: 'hobbyact', desc: '每回合自动 1 格玩耍变爱好活动；心情 +1/回合，思考 +0.5/回合' }
  };
  const HOBBY_ORDER = ['reading', 'sports', 'grind', 'hobby'];

  // 性格：两个爱好组合觉醒（永久保留）
  const PERSONALITIES = [
    { id: 'nerd', name: '书呆子', icon: '🤓', combo: ['reading', 'grind'], desc: '思考获得 ×1.15；心情 -0.5/回合' },
    { id: 'sunny', name: '阳光少年', icon: '🌞', combo: ['sports', 'hobby'], desc: '压力 -1/回合，心情 +1/回合；知识经验 -5%' },
    { id: 'balanced', name: '均衡发展', icon: '⚖️', combo: ['reading', 'sports'], desc: '所有经验与考试属性修正 +5%' },
    { id: 'talent', name: '特长生', icon: '🎯', combo: ['grind', 'hobby'], desc: '所有学习方法的效果 +10%' },
    { id: 'arts', name: '文艺少年', icon: '🎭', combo: ['reading', 'hobby'], desc: '语文经验 +8%；思考 +0.3/回合' },
    { id: 'doer', name: '行动派', icon: '⚡', combo: ['sports', 'grind'], desc: '体力 +0.5/回合，效率 +1/回合' }
  ];
  function getPersonalities(state) {
    const hs = state.hobbies || [];
    return PERSONALITIES.filter(p => hs.includes(p.combo[0]) && hs.includes(p.combo[1]));
  }
  function methodPower(state) {
    return getPersonalities(state).some(p => p.id === 'talent') ? 1.10 : 1;
  }

  // ============ 习惯：行为 × 安排 多次交互后养成（三选一），整局长效生效 ============
  // 行为每回合只落位一次（短效）；习惯一旦养成，整局（两个日常局 + 期末）持续生效，不依赖落位/邻接。
  const HABIT_SOURCE_ORDER = ['listen', 'homework', 'handup', 'sleep', 'notes', 'morning'];
  const GENERIC_HABIT_ORDER = ['timemanage', 'review', 'exercise'];
  const HABITS = D.habits; // web/data/habits.json（V9 9 项习惯，§10.2）
  const HABIT_ORDER = HABIT_SOURCE_ORDER.concat(GENERIC_HABIT_ORDER);
  function getActiveHabits(state) {
    return (state.habits || []).map(id => HABITS[id]).filter(Boolean);
  }
  // 某个落位行为本回合与「安排」（课表课时）产生的交互点数
  function behaviorInteractions(state, idx, bid) {
    const def = BEHAVIORS[bid];
    if (!def || !def.positive) return 0;
    const countCourses = (fn) => {
      let n = 0;
      for (const m of NEIGHBORS[idx]) {
        const c = state.board[m];
        if (c.zone === 'course' && c.kind === 'course' && fn(c.content)) n += 1;
      }
      return n;
    };
    if (bid === 'listen' || bid === 'notes') return countCourses(c => c === 'chinese' || c === 'math' || c === 'english' || c === 'self');
    if (bid === 'homework') return countCourses(c => c === 'chinese' || c === 'math' || c === 'english');
    if (bid === 'handup') return countCourses(c => c === 'math');
    if (bid === 'morning') return countCourses(c => c === 'chinese' || c === 'english');
    if (bid === 'sleep') return 1;
    return 0;
  }
  // 本回合盘面上各正向行为与安排的交互点数（纯函数）
  function computeHabitInteractions(state) {
    const out = {};
    const habits = state.habits || [];
    for (const idx of HABIT_IDX) {
      const b = state.board[idx] && state.board[idx].behavior;
      if (!b) continue;
      if (habits.includes(b.id)) continue;
      const pts = behaviorInteractions(state, idx, b.id);
      if (pts > 0) out[b.id] = (out[b.id] || 0) + pts;
    }
    for (const k of Object.keys(out)) out[k] = Math.min(HABIT_ROUND_CAP, out[k]);
    return out;
  }
  function habitTrackOf(state, bid) {
    return Math.max(0, Math.min(HABIT_NEED, (state.habitTrack && state.habitTrack[bid]) || 0));
  }
  function readyHabitBehaviors(state) {
    const habits = state.habits || [];
    return HABIT_SOURCE_ORDER.filter(bid => !habits.includes(bid) && habitTrackOf(state, bid) >= HABIT_NEED);
  }
  // 0.6：交互点满自动点亮习惯（不再弹三选一），跨周跨学段累计
  function accumulateHabits(state, events) {
    events = events || [];
    if (!state.habitTrack) state.habitTrack = {};
    if (!state.genericTrack) state.genericTrack = {};
    const inc = computeHabitInteractions(state);
    for (const bid of Object.keys(inc)) {
      const before = state.habitTrack[bid] || 0;
      const after = Math.min(HABIT_NEED, before + inc[bid]);
      state.habitTrack[bid] = after;
      if (after >= HABIT_NEED && before < HABIT_NEED && !state.habits.includes(bid)) {
        state.habits.push(bid);
        state.habitTrack[bid] = 0;
        const h = HABITS[bid];
        state.roundNotes.push({ type: 'habit', text: `💡 习惯点亮：「${h.name}」——${h.desc}`, tone: 'hobby' });
        events.push({ type: 'habitAwaken', id: bid });
      }
    }
    // 通用习惯：时间管理（使用锁定/重摇类操作）、错题复盘（自习格）、运动习惯（运动格）——累计在 applyDaily/操作处
    for (const gid of GENERIC_HABIT_ORDER) {
      const track = state.genericTrack[gid] || 0;
      if (track >= HABIT_NEED && !state.habits.includes(gid)) {
        state.habits.push(gid);
        state.genericTrack[gid] = 0;
        const h = HABITS[gid];
        state.roundNotes.push({ type: 'habit', text: `💡 习惯点亮：「${h.name}」——${h.desc}`, tone: 'hobby' });
        events.push({ type: 'habitAwaken', id: gid });
      }
    }
    if (state.usedLockOrReroll) {
      state.genericTrack.timemanage = (state.genericTrack.timemanage || 0) + 1;
      state.usedLockOrReroll = false;
    }
    return events;
  }

  // 习惯三选一：已成熟的行为习惯优先（最多 3 张），不足用未养成的通用习惯补齐
  function drawHabitOffer(state, rng) {
    const habits = state.habits || [];
    const ready = readyHabitBehaviors(state);
    const cards = ready.slice(0, HABIT_MAX_OFFER).map(bid => 'h:' + bid);
    for (const gid of GENERIC_HABIT_ORDER) {
      if (cards.length >= HABIT_MAX_OFFER) break;
      if (!habits.includes(gid)) cards.push('g:' + gid);
    }
    if (rng && cards.length > 1) {
      for (let i = cards.length - 1; i > 0; i--) {
        const j = Math.floor(rng() * (i + 1));
        const t = cards[i]; cards[i] = cards[j]; cards[j] = t;
      }
    }
    return cards.length ? cards : null;
  }
  // 日常结算汇总的习惯效果
  function habitFxOf(state) {
    const out = { expAll: 1, expCore: 1, expMath: 1, expLang: 1, think: 0, stamina: 0, stress: 0, mood: 0, efficiency: 0, brain: 0, spMult: 1, selfMult: 1, brainMult: 1, posDrawMod: 1 };
    for (const h of getActiveHabits(state)) {
      const fx = h.fx || {};
      if (fx.expAll) out.expAll *= fx.expAll;
      if (fx.expCore) out.expCore *= fx.expCore;
      if (fx.expMath) out.expMath *= fx.expMath;
      if (fx.expLang) out.expLang *= fx.expLang;
      if (fx.spMult) out.spMult *= fx.spMult;
      if (fx.selfMult) out.selfMult *= fx.selfMult;
      for (const k of ['think', 'stamina', 'stress', 'mood', 'efficiency', 'brain']) if (fx[k]) out[k] += fx[k];
    }
    // 负面习惯 debuff
    for (const nid of (state.negativeHabits || [])) {
      const n = NEG_HABITS[nid];
      if (!n || !n.fx) continue;
      if (n.fx.brainMult) out.brainMult *= n.fx.brainMult;
      if (n.fx.posDrawMod) out.posDrawMod *= n.fx.posDrawMod;
      if (n.fx.spMult) out.spMult *= n.fx.spMult;
      for (const k of ['think', 'stamina', 'stress', 'mood', 'efficiency', 'brain']) if (n.fx[k]) out[k] += n.fx[k]; // V12 B20：负向直压 fx——熬夜成瘾 +1.5 压力/周等（透支暗线真实压力源）
    }
    return out;
  }
  // 习惯对某科考试题目的得分乘数
  function examHabit(state, subject) {
    let mult = 1; const notes = [];
    for (const h of getActiveHabits(state)) {
      const ex = h.examFx || {};
      let m = 1;
      if (ex.all) m *= ex.all;
      if (ex.math && subject === 'math') m *= ex.math;
      if (ex.lang && (subject === 'chinese' || subject === 'english')) m *= ex.lang;
      if (m !== 1) { mult *= m; notes.push(`${h.icon}${h.name}×${m.toFixed(3)}`); }
    }
    return { mult, notes };
  }

  const QUESTION_TYPES = D.questions; // web/data/questions.json（72 题型，base 已按等级链路调平）

  const ANSWER_BEHAVIORS = {
    review: { id: 'review', name: '审题', icon: '🔍', kind: 'positive', desc: '邻接题目 ×1.2（应用题再 ×1.1）；触发消耗 1 体力' },
    check: { id: 'check', name: '检查', icon: '✅', kind: 'positive', desc: '邻接题目 30% 重算取高分 ×1.25（计算题 50%）；触发消耗 1 体力' },
    focus: { id: 'focus', name: '专注', icon: '🎯', kind: 'positive', desc: '邻接题目 ×1.3；压力 +1（邻接全是难题只 +0.5）' },
    guess: { id: 'guess', name: '蒙题', icon: '🎲', kind: 'negative', desc: '邻接题目 ×0.6，不耗体力' },
    nervous: { id: 'nervous', name: '紧张', icon: '😰', kind: 'negative', desc: '邻接题目 ×0.8；压力 +1（邻接全是简单题只 +0.5）' },
    skip: { id: 'skip', name: '跳过', icon: '⏭️', kind: 'negative', desc: '邻接题目中基础分最高的一题记 0 分，返还 1 体力' }
  };
  const ANSWER_POOL = Object.values(ANSWER_BEHAVIORS);
  const ANSWER_POSITIVE = ANSWER_POOL.filter(a => a.kind === 'positive');
  const ANSWER_NEGATIVE = ANSWER_POOL.filter(a => a.kind === 'negative');

  // 录取档（V10：开局初一划片入学，无小升初选校；仅中考后升高中 + 高考录取档）
  const TIERS = D.tiers;                    // web/data/tiers.json：grades/senior/gaokao
  const GRADE_TIERS = TIERS.grades;
  const SENIOR_TIERS = TIERS.senior;
  const GAOKAO_TIERS = TIERS.gaokao;
  const RETAINED_TIER = GRADE_TIERS.find(t => t.rank === 0);

  const INIT_STATS = { stamina: 60, brain: 50, mood: 60, stress: 40, efficiency: 50 };

  // ============ 负面习惯（0.6）：负向行为与课时反复纠缠 → 直接固化 debuff ============
  const NEG_HABITS = D.negatives.negatives; // web/data/negatives.json（§10.1 三层负面）
  const NEG_HABIT_ORDER = D.negatives.order;
  // 负向行为落位且邻接课时 → 负向点 +1（每周每行为最多 HABIT_ROUND_CAP 点）
  function computeNegativeInteractions(state) {
    const out = {};
    for (const idx of HABIT_IDX) {
      const b = state.board[idx] && state.board[idx].behavior;
      if (!b) continue;
      const def = BEHAVIORS[b.id];
      if (!def || def.positive) continue;
      const touchesCourse = NEIGHBORS[idx].some(n => { const c = state.board[n]; return c.zone === 'course' && c.kind === 'course'; });
      if (!touchesCourse) continue;
      const src2 = Object.values(NEG_HABITS).find(h => h.source === b.id);
      if (!src2) continue;
      out[b.id] = (out[b.id] || 0) + 1;
    }
    for (const k of Object.keys(out)) out[k] = Math.min(HABIT_ROUND_CAP, out[k]);
    return out;
  }
  // 结算时累计负向点：满 HABIT_NEED 直接固化（不弹窗）
  function accumulateNegativeHabits(state, events) {
    events = events || [];
    if (!state.negativeTrack) state.negativeTrack = {};
    const inc = computeNegativeInteractions(state);
    for (const bid of Object.keys(inc)) {
      const src2 = Object.values(NEG_HABITS).find(h => h.source === bid);
      if (!src2 || state.negativeHabits.includes(src2.id)) continue;
      const before = state.negativeTrack[bid] || 0;
      const after = Math.min(HABIT_NEED, before + inc[bid]);
      state.negativeTrack[bid] = after;
      if (after >= HABIT_NEED && before < HABIT_NEED) {
        state.negativeHabits.push(src2.id);
        state.negativeTrack[bid] = 0;
        state.roundNotes.push({ type: 'negative', text: `💢 负面固化：「${src2.name}」——${src2.desc}`, tone: 'bad' });
        events.push({ type: 'negHabit', id: src2.id });
      }
    }
  }
  // ============ V9 逻辑/思考方式（§7.2）：声明式解锁，logic 总值 = 10×数量 ============
  const LOGICS = D.logics.logics;
  const LOGIC_ORDER = D.logics.order;
  function checkLogicUnlocks(state, events) {
    events = events || [];
    state.logics = state.logics || [];
    for (const id of LOGIC_ORDER) {
      if (state.logics.includes(id)) continue;
      const def = LOGICS[id];
      const cond = def.unlock && def.unlock.cond;
      let met = true;
      if (cond) {
        if (cond.level) for (const s of Object.keys(cond.level)) { if (levelOfExp(state.exp[s] || 0) < cond.level[s]) met = false; }
        if (cond.countersGe) for (const k of Object.keys(cond.countersGe)) { if ((state.counters[k] || 0) < cond.countersGe[k]) met = false; }
        if (cond.school && state.schoolId !== cond.school) met = false;
      }
      if (met) {
        state.logics.push(id);
        state.logic = clamp(r1((state.logic || 0) + 10), 0, 100);
        state.roundNotes.push({ type: 'method', text: `${def.icon} 逻辑解锁「${def.name}」：逻辑 +10（${def.unlock.desc}）`, tone: 'item' });
        events.push({ type: 'logicUnlock', id });
      }
    }
  }

  // ============ 系统任务（0.6）：每周可选，接受/跳过 ============
  const QUEST_ORDER = ['mathBoost', 'langAcc', 'exclaim', 'purify', 'steady', 'warnStamina', 'warnMind', 'combo',
    'perfectWeek', 'zeroNeg', 'fullNeighbor', 'engCorner', 'peGoal', 'cuoZero', 'warnMood', 'warnStress'];
  const QUESTS = {
    mathBoost: { id: 'mathBoost', kind: 'main', name: '周常·数学强化', icon: '🔢', desc: '本周数学课有 ≥2 格邻接 ≥2 个正向行为', rewardText: '本周数学经验 ×1.15', reward: { expMathMult: 1.15 } },
    langAcc:   { id: 'langAcc', kind: 'main', name: '周常·语言积累', icon: '📖', desc: '本周语文/英语课邻接「晨读」或「阅读课外书」', rewardText: '思考 +2', reward: { think: 2 } },
    exclaim:   { id: 'exclaim', kind: 'challenge', name: '挑战·感叹号', icon: '❗', desc: '本周结算触发 ≥3 次感叹号（单格加成 ≥1.0）', rewardText: '思考 +2、积分 +20', reward: { think: 2, sp: 20 } },
    purify:    { id: 'purify', kind: 'challenge', name: '挑战·净化', icon: '🧹', desc: '本周清除 ≥2 张负向行为', rewardText: '错题本顿悟进度 +1', reward: { methodProgress: 'cuotiben' } },
    steady:    { id: 'steady', kind: 'main', name: '状态·稳心态', icon: '🧘', desc: '周末结算时压力 ≤45', rewardText: '积分 +25', reward: { sp: 25 } },
    warnStamina: { id: 'warnStamina', kind: 'warn', name: '警告·体能', icon: '⚠️', desc: '体力 <35 时发布：本周课表必须包含体育课', rewardText: '完成无奖励；拒绝 → 效率 -10', penalty: { efficiency: -10 } },
    warnMind: { id: 'warnMind', kind: 'warn', name: '警告·心魔', icon: '🌀', desc: '负面 ≥2 时发布：本周必须清除 ≥1 张负向行为', rewardText: '完成无奖励；拒绝 → 下周积分 -20', penalty: { spNext: -20 } },
    combo: { id: 'combo', kind: 'hidden', name: '隐藏·三科联动', icon: '🔮', desc: '本周同时触发语文/英语方法加成与数学方法加成', rewardText: '顿悟进度 +1（最低级未满级方法）', reward: { methodProgressAny: 1 } },
    // V10.2 任务加厚
    perfectWeek: { id: 'perfectWeek', kind: 'challenge', name: '挑战·满分周', icon: '💯', desc: '本周零负向落位且 ≥2 次感叹号', rewardText: '思考 +2、积分 +30', reward: { think: 2, sp: 30 } },
    zeroNeg: { id: 'zeroNeg', kind: 'challenge', name: '挑战·心无杂念', icon: '🧘', desc: '本周负向行为 0 落位', rewardText: '顿悟进度 +1', reward: { methodProgressAny: 1 } },
    fullNeighbor: { id: 'fullNeighbor', kind: 'challenge', name: '挑战·全邻接', icon: '🔗', desc: '本周 ≥4 个正向行为全部邻接课时', rewardText: '思考 +3', reward: { think: 3 } },
    engCorner: { id: 'engCorner', kind: 'main', name: '周常·英语角', icon: '🗣️', desc: '本周 ≥2 格英语课邻接正向行为', rewardText: '本周英语经验 ×1.1', reward: { expEngMult: 1.1 } },
    peGoal: { id: 'peGoal', kind: 'main', name: '周常·体育达标', icon: '⚽', desc: '本周课表含体育课且结算体力回升', rewardText: '体力 +5', reward: { stamina: 5 } },
    cuoZero: { id: 'cuoZero', kind: 'main', name: '周常·错题清零', icon: '📕', desc: '本周错题本清除 ≥1 张负向', rewardText: '积分 +15', reward: { sp: 15 } },
    warnMood: { id: 'warnMood', kind: 'warn', name: '警告·心情', icon: '💔', desc: '心情 <35 时发布：本周课表须含爱好/玩耍 ≥2 格', rewardText: '完成无奖励；拒绝 → 心情 -5', penalty: { mood: -5 } },
    warnStress: { id: 'warnStress', kind: 'warn', name: '警告·压力', icon: '🌡️', desc: '压力 >70 时发布：本周玩耍格 ≤1 个', rewardText: '完成无奖励；拒绝 → 压力 +5', penalty: { stress: 5 } },
    // V11 R11-1 章节制：5 学段章目标（章开局确定性注入，零 rng）
    chAdj3:  { id: 'chAdj3', kind: 'chapter', name: '章目标·邻接布局', icon: '⛓️', desc: '【初一章】本周正向行为的邻接课时总数 ≥3——组一条 3 格链', rewardText: '积分 +15', reward: { sp: 15 } },
    chLock:  { id: 'chLock', kind: 'chapter', name: '章目标·锁格取舍', icon: '🔒', desc: '【初二三章】本周使用 1 次免费锁格，保住关键邻接', rewardText: '积分 +15', reward: { sp: 15 } },
    chSwap:  { id: 'chSwap', kind: 'chapter', name: '章目标·课表自选', icon: '🗓️', desc: '【高一章】累计换课 2 次，为选科试课', rewardText: '积分 +15', reward: { sp: 15 } },
    chTrack: { id: 'chTrack', kind: 'chapter', name: '章目标·选科分叉', icon: '🧭', desc: '【高二章】体验选科专属规则 2 周（物理检查强化/历史心情放宽）', rewardText: '积分 +15', reward: { sp: 15 } },
    chSprint:{ id: 'chSprint', kind: 'chapter', name: '章目标·冲刺窗口', icon: '🔥', desc: '【高三章】冲刺周顶住压力：冲刺状态且结算压力 ≥60', rewardText: '积分 +20', reward: { sp: 20 } },
  };
  function drawQuestOffer(state, rng) {
    const events = [];
    // V11 R11-1 章节制：每章第 1 周注入章目标（零 rng，不进随机池）
    const CHAPTER_GOALS = { junior_y1: 'chAdj3', junior_y23: 'chLock', senior_y1: 'chSwap', senior_y2: 'chTrack', senior_y3: 'chSprint' };
    const goalId = CHAPTER_GOALS[state.stageId];
    if (goalId && (state.round || 1) <= 1 && !state.quest && state.questOffer === null && !(state.chapterGoalsDone || []).includes(goalId)) {
      state.questOffer = goalId;
      events.push({ type: 'questOffer', id: goalId });
      return events;
    }
    const warnStaminaOk = state.stats.stamina < 35;
    const warnMindOk = (state.negativeHabits || []).length >= 2;
    const warnMoodOk = state.stats.mood < 35;
    const warnStressOk = state.stats.stress > 70;
    const challengeOk = rng() < 0.22;
    let pool = QUEST_ORDER.filter(id => QUESTS[id].kind !== 'challenge' && QUESTS[id].kind !== 'hidden' && QUESTS[id].kind !== 'warn');
    if (challengeOk) pool = QUEST_ORDER.filter(id => QUESTS[id].kind === 'challenge');
    if (warnStaminaOk && rng() < 0.5) pool = ['warnStamina'];
    if (warnMindOk && rng() < 0.5) pool = ['warnMind'];
    if (warnMoodOk && rng() < 0.5) pool = ['warnMood'];
    if (warnStressOk && rng() < 0.5) pool = ['warnStress'];
    if (!pool.length) return events;
    const id = pickOne(pool, rng);
    state.questOffer = id;
    events.push({ type: 'questOffer', id });
    return events;
  }
  function acceptQuest(state, id) {
    if (!state.questOffer || state.questOffer !== id) return { ok: false, error: '没有这个任务' };
    state.quest = { id, accepted: true };
    state.questOffer = null;
    return { ok: true, events: [{ type: 'questAccept', id }] };
  }
  function rejectQuest(state) {
    const q = QUESTS[state.questOffer];
    state.questOffer = null;
    const events = [{ type: 'questReject', id: q ? q.id : null }];
    if (q && q.penalty && q.penalty.efficiency) {
      state.stats.efficiency = clamp(r1(state.stats.efficiency + q.penalty.efficiency), 0, 100);
      events.push({ type: 'questPenalty', id: q.id });
    }
    if (q && q.penalty && q.penalty.spNext) {
      state.pendingSpMult = 1 + q.penalty.spNext / 100 * 2; // 下周积分约 -20%（×0.8）
      events.push({ type: 'questPenalty', id: q.id, spNext: true });
    }
    if (q && q.penalty && q.penalty.mood) {
      state.stats.mood = clamp(r1(state.stats.mood + q.penalty.mood), 0, 100);
      events.push({ type: 'questPenalty', id: q.id });
    }
    if (q && q.penalty && q.penalty.stress) {
      state.stats.stress = clamp(r1(state.stats.stress + q.penalty.stress), 0, 100);
      events.push({ type: 'questPenalty', id: q.id });
    }
    return { ok: true, events };
  }
  // settleRound 里评估完成（computeDaily 已输出统计）
  function evaluateQuest(state, summary, events) {
    events = events || [];
    if (!state.quest || !state.quest.accepted) return;
    const q = QUESTS[state.quest.id];
    if (!q) { state.quest = null; return; }
    let done = false;
    if (q.id === 'mathBoost') done = (summary.mathBoostCount || 0) >= 2;
    if (q.id === 'langAcc') done = (summary.langAccCount || 0) >= 1;
    if (q.id === 'exclaim') done = (summary.exclaimCount || 0) >= 3;
    if (q.id === 'purify') done = (state.counters.weekClears || 0) >= 2;
    if (q.id === 'warnMind') done = (state.counters.weekClears || 0) >= 1;
    if (q.id === 'combo') done = !!summary.comboOk;
    if (q.id === 'steady') done = state.stats.stress <= 45;
    if (q.id === 'warnStamina') done = (state.weekCourses || []).includes('pe');
    if (q.id === 'perfectWeek') done = (summary.negPlacedCount || 0) === 0 && (summary.exclaimCount || 0) >= 2;
    if (q.id === 'zeroNeg') done = (summary.negPlacedCount || 0) === 0;
    if (q.id === 'fullNeighbor') done = (summary.posNeighborCount || 0) >= 4;
    if (q.id === 'engCorner') done = (summary.engAdjCount || 0) >= 2;
    if (q.id === 'peGoal') done = ((state.weekCourses || []).includes('pe')) && (summary.statDelta.stamina > 0);
    if (q.id === 'cuoZero') done = (state.counters.weekClears || 0) >= 1;
    if (q.id === 'warnMood') done = (summary.playCells || 0) >= 2;
    if (q.id === 'warnStress') done = (summary.playCells || 0) <= 1;
    // V11 R11-1 章目标判定
    if (q.id === 'chAdj3') done = (summary.posNeighborCount || 0) >= 3;
    if (q.id === 'chLock') done = !!state.weekLockUsed;
    if (q.id === 'chSwap') done = ((state.counters.swapCount || 0) >= 2);
    if (q.id === 'chTrack') done = (state.round || 1) >= 2;
    if (q.id === 'chSprint') done = !!state.sprintSubject && state.stats.stress >= 60;
    if (!done) return;
    state.quest = null;
    if (q.kind === 'chapter') { state.chapterGoalsDone = (state.chapterGoalsDone || []).concat([q.id]); }
    if (q.reward && q.reward.expMathMult) summary.pendingMathMult = q.reward.expMathMult;
    if (q.reward && q.reward.expEngMult) summary.pendingEngMult = q.reward.expEngMult;
    if (q.reward && q.reward.stamina) state.stats.stamina = clamp(r1(state.stats.stamina + q.reward.stamina), 0, 100);
    if (q.reward && q.reward.think) state.thinking = clamp(r1(state.thinking + q.reward.think), 0, 100);
    if (q.reward && q.reward.sp) state.sp = r1(state.sp + q.reward.sp * ((state.familyItems || []).includes('expect') ? 1.1 : 1));
    if (q.reward && q.reward.methodProgress) { const m = state.methods.find(x => x.id === q.reward.methodProgress); if (m) m.progress = (m.progress || 0) + 1; }
    if (q.reward && q.reward.methodProgressAny) {
      let best = null;
      for (const m of state.methods) { if (m.lv >= METHODS[m.id].maxLv) continue; if (!best || m.lv < best.lv) best = m; }
      if (best) { best.progress = (best.progress || 0) + 1; events.push({ type: 'methodProgress', id: best.id, progress: best.progress }); }
    }
    state.roundNotes.push({ type: 'event', text: `✅ 任务完成「${q.name}」：${q.rewardText}`, tone: 'gain' });
    events.push({ type: 'questDone', id: q.id });
  }

  // ============ 背包工具（0.6）：网格占格 / 出口邻接 / 效果汇总 ============
  function bagSize(state) {
    const bl = BAG_LEVELS[clamp((state && state.bag && state.bag.level) || 0, 0, 4)];
    let w = bl.w, h = bl.h;
    for (const p of (state && state.bag && state.bag.placed) || []) if (p.id === 'bagpack') w = Math.min(6, w + 1);
    return { w, h };
  }
  function equipCells(p) {
    const d = BAG_EQUIPS[p.id];
    const w = p.rot ? d.h : d.w, h = p.rot ? d.w : d.h;
    const cells = [];
    for (let dy = 0; dy < h; dy++) for (let dx = 0; dx < w; dx++) cells.push([p.x + dx, p.y + dy]);
    return { w, h, cells };
  }
  function normalizeBag(bag) {
    if (!bag) return;
    for (const p of bag.placed || []) {
      p.x = clamp(p.x | 0, 0, 5); p.y = clamp(p.y | 0, 0, 3); p.rot = p.rot ? 1 : 0; p.prof = Number(p.prof) || 0;
    }
  }
  function canPlaceBag(state, id, x, y, rot) {
    const d = BAG_EQUIPS[id];
    if (!d) return false;
    const { w, h } = bagSize(state);
    const ew = rot ? d.h : d.w, eh = rot ? d.w : d.h;
    if (x < 0 || y < 0 || x + ew > w || y + eh > h) return false;
    const occupied = new Set();
    for (const p of state.bag.placed) for (const [cx, cy] of equipCells(p).cells) occupied.add(cx + ',' + cy);
    for (let dy = 0; dy < eh; dy++) for (let dx = 0; dx < ew; dx++) if (occupied.has((x + dx) + ',' + (y + dy))) return false;
    return true;
  }
  function placeBagItem(state, id, x, y, rot) {
    if (!canPlaceBag(state, id, x, y, rot)) return { ok: false, error: '放不下（空间被占用或越界），试试旋转或换位置' };
    state.bag.placed.push({ id, x, y, rot: rot ? 1 : 0, prof: 0 });
    return { ok: true };
  }
  function removeBagItem(state, pid) {
    const i = state.bag.placed.findIndex(p => p.id === pid);
    if (i < 0) return { ok: false, error: '背包里没有这件装备' };
    return { ok: true, item: state.bag.placed.splice(i, 1)[0] };
  }
  // 背包效果汇总：仅「触底边出口行」的装备生效
  function bagEffects(state) {
    const out = { replace: {}, courseWeight: {}, perWeek: {}, lockCells: 0, rerollBonus: 0, cuoBonus: 0, clearBonus: 0 };
    if (!state || !state.bag) return out;
    const { h } = bagSize(state);
    for (const p of state.bag.placed) {
      const d = BAG_EQUIPS[p.id];
      if (!d) continue;
      const ec = equipCells(p);
      const touchOutlet = ec.cells.some(([, cy]) => cy === h - 1);
      if (!touchOutlet) continue;
      const fx = d.fx || {};
      if (fx.replace) for (const k of Object.keys(fx.replace)) out.replace[k] = r2((out.replace[k] || 0) + fx.replace[k]);
      if (fx.courseWeight) for (const k of Object.keys(fx.courseWeight)) out.courseWeight[k] = r2((out.courseWeight[k] || 1) * fx.courseWeight[k]);
      if (fx.perWeek) for (const k of Object.keys(fx.perWeek)) out.perWeek[k] = r2((out.perWeek[k] || 0) + fx.perWeek[k]);
      if (fx.lockCells) out.lockCells += fx.lockCells;
      if (fx.rerollBonus) out.rerollBonus += fx.rerollBonus;
      if (fx.cuoBonus) out.cuoBonus = r2(out.cuoBonus + fx.cuoBonus);
      if (fx.clearBonus) out.clearBonus += fx.clearBonus;
    }
    return out;
  }

  // ============ 盘外资产（0.6）：meta <-> state 桥 ============
  function defaultMeta() {
    const exp = {};
    for (const s of SUBJECT_IDS) exp[s] = 0;
    return {
      version: VERSION,
      stageId: STAGE_ORDER[0],
      life: 1, runs: 0,
      track: null,
      hobbies: [], personalities: [],
      habits: [], habitTrack: {}, genericTrack: {},
      negativeHabits: [], negativeTrack: {},
      methods: STARTER_METHODS.map(id => ({ id, lv: 1, progress: 0 })),
      equippedMethods: STARTER_METHODS.slice(),
      equipSlots: 2,
      bag: { level: 0, placed: [] },
      prep: 0,
      statsCarry: { stamina: 0, brain: 0, mood: 0, stress: 0, efficiency: 0 },
      thinking: 0, logic: 0, logics: [],
      exp,
      counters: { clears: 0, readingHits: 0, mathThink: 0, calmStreak: 0, contestEvents: 0, morningPlaced: 0, playHeavyStreak: 0, weekClears: 0, genericTimemanage: 0, genericReview: 0, genericExercise: 0, listenHomework: 0, handupPlaced: 0, notesPlaced: 0 },
      eraFlags: [], sarsWeeks: 0, weekEventUp: false, lastTierRank: null, burnout: 0,
      familyItems: [],
      schoolHistory: [], currentSchool: null,
      bestTierRank: 0, bestTierName: '', endings: [],
      pastLife: { grade: 'D-', examGrade: 'D', habits: 0, mindset: '心态崩了', ending: '加班猝死' }, // §2.3 前世指标（结局对照用）
      knowledgeNorm: false, knowledgeKeep: null, expPending: false, cineFast: false, uiPro: false,
      storySeen: false
    };
  }
  // 把 meta 的盘外资产拷进 state（createRun 用）
  function applyMetaToState(state, meta) {
    const m = meta || {};
    state.habits = Array.isArray(m.habits) ? m.habits.filter(h => HABITS[h]) : [];
    state.habitTrack = Object.assign({}, m.habitTrack || {});
    state.genericTrack = Object.assign({}, m.genericTrack || {});
    state.negativeHabits = Array.isArray(m.negativeHabits) ? m.negativeHabits.filter(h => NEG_HABITS[h]) : [];
    state.negativeTrack = Object.assign({}, m.negativeTrack || {});
    const owned = Array.isArray(m.methods) && m.methods.length
      ? m.methods.filter(x => METHODS[x.id]).map(x => ({ id: x.id, lv: clamp(x.lv || 1, 1, METHODS[x.id].maxLv), progress: x.progress || 0 }))
      : STARTER_METHODS.map(id => ({ id, lv: 1, progress: 0 }));
    state.methods = owned;
    state.equippedMethods = (Array.isArray(m.equippedMethods) ? m.equippedMethods : STARTER_METHODS.slice())
      .filter(id => owned.some(x => x.id === id)).slice(0, 4);
    state.counters = Object.assign({ clears: 0, readingHits: 0, mathThink: 0, calmStreak: 0, contestEvents: 0, morningPlaced: 0, playHeavyStreak: 0, weekClears: 0, genericTimemanage: 0, genericReview: 0, genericExercise: 0, listenHomework: 0, handupPlaced: 0, notesPlaced: 0 }, m.counters || {});
    state.eraFlags = Array.isArray(m.eraFlags) ? m.eraFlags.slice() : [];
    state.burnout = Number(m.burnout) || 0; // V12 R12-1 透支值
    // V12 R12-5：跨世遗产消费（一次性）
    if (m.legacyBond) { state.counters.classBond = (state.counters.classBond || 0) + 2; m.legacyBond = false; }
    if (m.legacySp) { m.spBonus30 = true; m.legacySp = false; }
    // V12 R12-3 同学关系线：每世从 8 人名池确定性轮转选 3（零 rng：按世号偏移取连续 3 名）
    const nmShift = ((Number(m.life) || 1) * 3) % CLASSMATE_NAMES.length;
    state.mateNames = [0, 1, 2].map(k => CLASSMATE_NAMES[(nmShift + k) % CLASSMATE_NAMES.length]);
    if (state.counters.classBond == null) state.counters.classBond = 0;
    state.sarsWeeks = Number(m.sarsWeeks) || 0;
    state.weekEventUp = !!m.weekEventUp;
    state.lastTierRank = (m.lastTierRank === 0 || m.lastTierRank) ? m.lastTierRank : null;
    state.familyItems = (m.familyItems || []).filter(id => FAMILY_ITEMS[id]);
    state.houseOwned = !!m.houseOwned; // R1：学区房跨学段延续（newLifeReset 换世清零）
    state.prep = clamp(Number(m.prep) || 0, 0, PREP_MAX);
    const bag = m.bag && typeof m.bag === 'object' ? m.bag : {};
    state.bag = {
      level: clamp(Number(bag.level) || 0, 0, 4),
      placed: (Array.isArray(bag.placed) ? bag.placed : [])
        .filter(p => p && BAG_EQUIPS[p.id])
        .map(p => ({ id: p.id, x: Number(p.x) || 0, y: Number(p.y) || 0, rot: p.rot ? 1 : 0, prof: Number(p.prof) || 0 }))
    };
    normalizeBag(state.bag);
  }
  // 学段结束：自然恢复 + 计算继承（返回 carry，app.js 写 meta；V9：9 科经验全量继承）
  function endStage(state) {
    // V10.2：记录本学段 tier rank（≥2 进步 / 0 留级 / 1 平常），供下一学段 reportGood/reportBad 家庭事件判定；
    // 由 app.js finalizeRun / syncMetaFromState 带回 meta，newLifeReset 清零
    state.lastTierRank = (state.result && state.result.tier) ? (state.result.tier.rank || 0) : null;
    const st = state.stats;
    const recover = (state.schoolBonus && state.schoolBonus.moodRecover) || 1;
    st.stamina = clamp(r1(st.stamina + 10), 0, 100);
    st.stress = clamp(r1(st.stress - 8), 0, 100);
    st.mood = clamp(r1(st.mood + 8 * recover), 0, 100);
    const b = state.schoolBonus || {};
    if (b.stress) st.stress = clamp(r1(st.stress + b.stress), 0, 100);
    if (b.brain) st.brain = clamp(r1(st.brain + b.brain), 0, 100);
    if (b.mood) st.mood = clamp(r1(st.mood + b.mood), 0, 100);
    const exp = {};
    for (const s of SUBJECT_IDS) exp[s] = r1(Math.max(0, Number(state.exp[s]) || 0));
    return {
      statsCarry: {
        stamina: r1((st.stamina - 50) * 0.5),
        brain: r1((st.brain - 50) * 0.7),
        mood: r1((st.mood - 60) * 0.5),
        stress: r1((st.stress - 40) * 0.5),
        efficiency: r1((st.efficiency - 50) * 0.7)
      },
      thinking: r1(state.thinking),
      logic: r1(state.logic || 0),
      logics: (state.logics || []).slice(),
      prep: clamp(state.prep || 0, 0, PREP_MAX),
      exp
    };
  }

  // ============ 棋盘几何 ============
  const CENTER_IDX = [6, 7, 8, 11, 12, 13, 16, 17, 18];
  const HABIT_IDX = [1, 2, 3, 5, 9, 10, 14, 15, 19, 21, 22, 23];
  const METHOD_IDX = [0, 4, 20, 24];

  function zoneOf(r, c) {
    if (r >= 1 && r <= 3 && c >= 1 && c <= 3) return 'course';
    if ((r === 0 || r === 4) && (c === 0 || c === 4)) return 'method';
    return 'habit';
  }

  // 8 邻域（外圈习惯区 -> 中央课时/方法角）
  const NEIGHBORS = (function () {
    const out = [];
    for (let i = 0; i < 25; i++) {
      const r = Math.floor(i / 5), c = i % 5;
      const arr = [];
      for (let dr = -1; dr <= 1; dr++) for (let dc = -1; dc <= 1; dc++) {
        if (!dr && !dc) continue;
        const nr = r + dr, nc = c + dc;
        if (nr >= 0 && nr < 5 && nc >= 0 && nc < 5) arr.push(nr * 5 + nc);
      }
      out.push(arr);
    }
    return out;
  })();

  // ============ 工具 ============
  function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }
  function r1(v) { return Math.round(v * 10) / 10; }
  function r2(v) { return Math.round(v * 100) / 100; }
  function shuffle(arr, rng) {
    for (let i = arr.length - 1; i > 0; i--) {
      const j = Math.floor(rng() * (i + 1));
      const t = arr[i]; arr[i] = arr[j]; arr[j] = t;
    }
    return arr;
  }
  function pickOne(arr, rng) { return arr[Math.floor(rng() * arr.length)]; }
  function levelOfExp(exp) {
    let idx = 0;
    for (let i = 0; i < LEVEL_EXP.length; i++) if (exp >= LEVEL_EXP[i]) idx = i;
    return idx;
  }
  function getKnowledge(state) {
    return SUBJECT_IDS.map(s => {
      const exp = r1(state.exp[s]);
      const idx = levelOfExp(exp);
      const cur = LEVEL_EXP[idx];
      const next = idx < LEVEL_EXP.length - 1 ? LEVEL_EXP[idx + 1] : null;
      return {
        subject: s, exp, idx, key: LEVELS[idx].key, coeff: LEVELS[idx].coeff, tier: LEVELS[idx].tier,
        nextExp: next, curExp: cur, progress: next ? clamp((exp - cur) / (next - cur), 0, 1) : 1
      };
    });
  }
  function getMethods(state) {
    const map = new Map();
    for (const m of (state.methods || [])) map.set(m.id, m.lv || 1);
    return map;
  }
  function methodLv(state, id) {
    const m = (state.methods || []).find(x => x.id === id);
    return m ? m.lv : 0;
  }
  function makeBoard(methods) {
    const board = [];
    for (let i = 0; i < 25; i++) {
      const r = Math.floor(i / 5), c = i % 5;
      const zone = zoneOf(r, c);
      const cell = { idx: i, r, c, zone, kind: zone === 'method' ? 'method' : zone === 'habit' ? 'habit' : 'empty', method: null };
      board.push(cell);
    }
    const list = Array.isArray(methods) ? methods : [];
    for (let i = 0; i < METHOD_IDX.length && i < list.length; i++) board[METHOD_IDX[i]].method = list[i].id;
    return board;
  }
  function playWeightPick(rng) {
    const total = BASE_PLAY_IDS.reduce((s, id) => s + PLAY_SYMBOLS[id].weight, 0);
    let x = rng() * total;
    for (const id of BASE_PLAY_IDS) {
      x -= PLAY_SYMBOLS[id].weight;
      if (x <= 0) return id;
    }
    return 'play';
  }

  // ============ 转盘落位：把行为副本随机放进外圈 12 格 ============
  function behaviorPoolLanding(state, copies, rng, maxSlots) {
    let list = (copies || []).slice();
    if (list.length > maxSlots) list = shuffle(list, rng).slice(0, maxSlots);
    const slots = shuffle(HABIT_IDX.slice(), rng).slice(0, list.length);
    list.forEach((copy, i) => {
      state.board[slots[i]].behavior = { uid: copy.uid, id: copy.id, tier: copy.tier || 1 };
    });
    return slots.slice(0, list.length);
  }

  // ============ V11 R11-2 手牌放置制：每周从池抽 3 张，玩家放置；负向必打；用后回池 ============
  function emptyHabitSlots(state) {
    return HABIT_IDX.filter(i => !(state.board[i] && state.board[i].behavior));
  }
  function hasUnplacedNegative(state) {
    return (state.hand || []).some(c => {
      const def = state.phase === 'exam' ? ANSWER_BEHAVIORS[c.id] : BEHAVIORS[c.id];
      return def && state.phase === 'exam' ? def.kind === 'negative' : !def.positive;
    });
  }
  // B27 随机落位制 v2：转盘旋转后行为从池子落进外圈——系统落位辅助（负向落「邻接课时最少」格、
  // 正向/答题牌落「邻接最多」格；同类格内用随机键排序保持随机感）；玩家不摆放，影响力=经营池子
  function landBehaviors(state, rng) {
    const pool = poolOf(state);
    const empties = HABIT_IDX.filter(i => !(state.board[i] && state.board[i].behavior));
    const keys = {}, adj = {};
    const sched = state.phase === 'exam' ? null : new Set(Object.keys(scheduleOf(state) || {}));
    for (const i of empties) {
      keys[i] = rng();
      let a = 0;
      for (const n of NEIGHBORS[i]) {
        const c = state.board[n];
        if (state.phase === 'exam' ? (c.kind === 'question') : (c.kind === 'course' && sched.has(c.content))) a++;
      }
      adj[i] = a;
    }
    const isNegCard = (card) => {
      const def = state.phase === 'exam' ? ANSWER_BEHAVIORS[card.id] : BEHAVIORS[card.id];
      return state.phase === 'exam' ? !!(def && def.kind === 'negative') : !!(def && !def.positive);
    };
    const byNeg = empties.slice().sort((a, b) => (adj[a] - adj[b]) || (keys[a] - keys[b]));
    const byPos = empties.slice().sort((a, b) => (adj[b] - adj[a]) || (keys[a] - keys[b]));
    const taken = {};
    const ni = { i: 0 }, pi = { i: 0 };
    const nextEmpty = (arr, p) => { while (p.i < arr.length && taken[arr[p.i]]) p.i++; return p.i < arr.length ? arr[p.i++] : null; };
    let negLanded = 0; // B27 平衡旋钮：负向每周最多落 2 张，多出的留在池里（可被订正贴/错题本清除）
    for (const card of pool) {
      if (isNegCard(card)) {
        if (negLanded >= 2) continue;
        negLanded++;
      }
      const idx = isNegCard(card) ? nextEmpty(byNeg, ni) : nextEmpty(byPos, pi);
      if (idx == null) break;
      taken[idx] = true;
      state.board[idx].behavior = { uid: card.uid, id: card.id, tier: card.tier || 1 };
    }
    state.behaviorLanding = [];
  }

  function drawHand(state, rng) {
    const pool = state.phase === 'exam' ? state.exam.pool : state.habitPool;
    const n = Math.min(3, pool.length);
    const idxs = [];
    const order = shuffle(pool.map((_, i) => i), rng);
    for (const oi of order.slice(0, n)) idxs.push(pool[oi]);
    state.hand = idxs.map(c => ({ uid: c.uid, id: c.id, tier: c.tier || 1 }));
    // 抽走的从池移除（放置/弃牌时回池或上盘）
    for (const c of state.hand) {
      const pi = pool.findIndex(p => p.uid === c.uid);
      if (pi >= 0) pool.splice(pi, 1);
    }
    state.behaviorLanding = [];
    return state.hand.slice();
  }
  function placeHandCard(state, uid, idx) {
    if (state.settled) return { ok: false, error: '本周已结算' };
    if (state.phase !== 'daily' && state.phase !== 'exam') return { ok: false, error: '当前阶段不能放置' };
    if (!HABIT_IDX.includes(idx)) return { ok: false, error: '只能放在外圈格' };
    if (state.board[idx] && state.board[idx].behavior) return { ok: false, error: '该格已有行为' };
    const hi = (state.hand || []).findIndex(c => c.uid === uid);
    if (hi < 0) return { ok: false, error: '这张牌不在手牌里' };
    state.board[idx].behavior = { uid: state.hand[hi].uid, id: state.hand[hi].id, tier: state.hand[hi].tier };
    state.hand.splice(hi, 1);
    state.behaviorLanding = (state.behaviorLanding || []).concat([idx]);
    return { ok: true, placed: idx };
  }
  function discardHandCard(state, uid) {
    const hi = (state.hand || []).findIndex(c => c.uid === uid);
    if (hi < 0) return { ok: false, error: '这张牌不在手牌里' };
    const c = state.hand[hi];
    const def = state.phase === 'exam' ? ANSWER_BEHAVIORS[c.id] : BEHAVIORS[c.id];
    const isNeg = state.phase === 'exam' ? (def && def.kind === 'negative') : (def && !def.positive);
    if (isNeg) return { ok: false, error: '负向手牌必须放置（不能弃）' };
    const pool = state.phase === 'exam' ? state.exam.pool : state.habitPool;
    pool.push({ uid: c.uid, id: c.id, tier: c.tier || 1 });
    state.hand.splice(hi, 1);
    return { ok: true };
  }
  function redrawHand(state, rng) {
    if (state.settled) return { ok: false, error: '本周已经结算' };
    if (state.phase !== 'daily' && state.phase !== 'exam') return { ok: false, error: '当前阶段不能重抽' };
    if ((state.rerollsThisWeek || 0) > 0) {
      state.rerollsThisWeek -= 1;
    } else if (state.consumables.reroll > 0) {
      state.consumables.reroll -= 1;
    } else {
      return { ok: false, error: '没有重摇次数了（商城 15 积分/张，重摇核心每周 +1）' };
    }
    // 未放的手牌回池，再抽 3 张
    const pool = state.phase === 'exam' ? state.exam.pool : state.habitPool;
    for (const c of (state.hand || [])) pool.push({ uid: c.uid, id: c.id, tier: c.tier || 1 });
    // 盘上已放置的行为撤回池（重抽=整手重来）
    for (const hi of HABIT_IDX) {
      const b = state.board[hi] && state.board[hi].behavior;
      if (b) { pool.push({ uid: b.uid, id: b.id, tier: b.tier || 1 }); state.board[hi].behavior = null; }
    }
    state.behaviorLanding = [];
    drawHand(state, rng);
    return { ok: true, hand: state.hand.slice() };
  }
  // V11 R11-4：撤销最近一次手牌放置（结算前零成本）
  function undoPlaceHandCard(state) {
    if (state.settled) return { ok: false, error: '本周已结算' };
    const li = (state.behaviorLanding || []).length - 1;
    if (li < 0) return { ok: false, error: '没有可撤销的放置' };
    const idx = state.behaviorLanding[li];
    const b = state.board[idx] && state.board[idx].behavior;
    if (!b) return { ok: false, error: '该放置已不存在' };
    const hi = (state.hand || []).findIndex(c => c.uid === b.uid);
    if (hi >= 0) { state.hand[hi] = { uid: b.uid, id: b.id, tier: b.tier || 1 }; }
    else state.hand.push({ uid: b.uid, id: b.id, tier: b.tier || 1 });
    state.board[idx].behavior = null;
    state.behaviorLanding.splice(li, 1);
    return { ok: true, undone: idx };
  }
  // V11 R11-2：回收手牌与盘上行为回池（settle / rerollBoard 时调用，保证牌库守恒；错题本永删的副本不在此列）
  function reclaimHand(state) {
    const pool = state.phase === 'exam' ? state.exam.pool : state.habitPool;
    for (const c of (state.hand || [])) pool.push({ uid: c.uid, id: c.id, tier: c.tier || 1 });
    state.hand = [];
    for (const hi of HABIT_IDX) {
      const b = state.board[hi] && state.board[hi].behavior;
      if (b) { pool.push({ uid: b.uid, id: b.id, tier: b.tier || 1 }); state.board[hi].behavior = null; }
    }
    state.behaviorLanding = [];
  }

  // ============ 日常局：摇一次盘面（周课时池 + 玩耍格 + 装备替换 + 爱好 + 行为落位） ============
  function buildWeekCoursePool(state, rng) {
    const fx = bagEffects(state);
    const sch = scheduleOf(state);
    const feat = schoolFeature(state);
    const pool = [];
    // V11 R11-1 高一章换课覆写：from 的课时换成 to
    const ovr = state.courseOverride || {};
    if (Object.keys(ovr).length) {
      for (const f of Object.keys(ovr)) {
        const t = ovr[f];
        if (sch[f]) { sch[t] = (sch[t] || 0) + sch[f]; sch[f] = 0; }
      }
    }
    for (const cid of Object.keys(sch)) {
      const famW = famCourseWeight(state, cid);
      let w = ((fx.courseWeight && fx.courseWeight[cid]) || 1) * famW;
      if (feat.weightMod && feat.weightMod[cid]) w *= feat.weightMod[cid];
      const times = sch[cid] > 0 ? Math.max(1, Math.round(sch[cid] * w)) : 0; // V11 R11-1：换课覆写归零的科目不再保底 1 课时
      for (let i = 0; i < times; i++) pool.push(cid);
    }
    return shuffle(pool, rng);
  }

  // V11 R11-1：高一章课表自选——每周 1 次免费换 1 门课（章外不可用）
  function swapCourse(state, from, to) {
    if (state.stageId !== 'senior_y1') return { ok: false, error: '换课仅高一章开放' };
    if (state.weekSwapUsed) return { ok: false, error: '本周换课已用（1 次/周）' };
    const sch = scheduleOf(state);
    if (!sch[from]) return { ok: false, error: '课表里没有这门课' };
    if (!SUBJECT_IDS.includes(to)) return { ok: false, error: '未知科目' };
    state.weekSwapUsed = true;
    state.courseOverride = state.courseOverride || {};
    state.courseOverride[from] = to;
    state.counters.swapCount = (state.counters.swapCount || 0) + 1;
    return { ok: true };
  }

  function pickWeekEvent(state, rng) {
    for (const ev of NEG_WEEK_EVENTS.concat(EXTRA_NEG_EVENTS)) {
      const rate = ev.rate || NEG_EVENT_RATE;
      try { if (ev.cond(state) && rng() < rate) { if (ev.once) eraMark(state, ev.once); return ev; } } catch (e) { /* ignore */ }
    }
    if (rng() < WEEK_EVENT_RATE) {
      const pool = WEEK_EVENTS.concat(EXTRA_WEEK_EVENTS.filter(ev => { try { return ev.cond(state); } catch (e) { return false; } }));
      const ev = pickOne(pool, rng);
      if (ev && ev.once) eraMark(state, ev.once);
      return ev;
    }
    return null;
  }

  function spinDailyBoard(state, rng, events) {
    events = events || [];
    state.board = makeBoard(state.equippedMethods);
    // V12 R12-1 透支暗线：burnout≥4 一次性前世闪回卡；≥7 一次性住院周
    if ((state.burnout || 0) >= 4 && !eraOnce(state, 'flashback')) {
      eraMark(state, 'flashback');
      const fbOptions = [
        { id: 'fb_push', label: '继续硬撑', desc: '思考 +2、压力 +5', fx: { think: 2, stress: 5 } },
        { id: 'fb_rest', label: '请一天假', desc: '心情 +10', fx: { mood: 10 } }
      ];
      state.weekChoice = { evId: 'flashback', chosen: null };
      state.pendingChoiceOptions = { id: 'flashback', options: fbOptions };
      events.push({ type: 'choice', id: 'flashback', title: '23:47 的工位', text: '你伏在工位上，忽而回到前世的深夜。屏幕的光照着体检报告。', options: fbOptions });
    }
    if ((state.burnout || 0) >= 7 && !state.hospitalDone) {
      state.hospitalDone = true;
      state.hospitalWeek = true;
      state.roundNotes.push({ type: 'event', text: '🏥 透支到极限：本周住院（全科经验 ×0.5、心情 -10）', tone: 'bad' });
    }
    state.roundNotes = [];
    // 周随机事件（负面条件事件优先）
    state.weekEvent = null;
    const ev = pickWeekEvent(state, rng);
    if (ev) {
      state.weekEvent = ev;
      state.roundNotes.push({ type: 'event', text: `${ev.icon} 周事件「${ev.name}」：${ev.desc}`, tone: ev.neg ? 'bad' : 'event' });
      events.push({ type: 'weekEvent', id: ev.id, neg: !!ev.neg });
    }
    // V12 R12-3 同学关系弧：3 拍按学段+周次确定性触发（零 rng；命中即 bond+1）
    const mate0 = (state.mateNames || ['林小雨'])[0] || '林小雨';
    const mate2 = (state.mateNames || ['林小雨'])[2] || '林小雨';
    if (state.stageId === 'junior_y1' && state.round === 2 && !eraOnce(state, 'arc1')) {
      eraMark(state, 'arc1');
      state.weekEvent = EXTRA_WEEK_EVENTS.find(e => e.id === 'noteLend');
      state.roundNotes.push({ type: 'event', text: '📒 关系弧·第 1 拍：' + mate0 + ' 借走了你的笔记（羁绊 +1）', tone: 'hobby' });
      state.counters.classBond = (state.counters.classBond || 0) + 1;
    }
    if (state.stageId === 'junior_y23' && state.round === 2 && !eraOnce(state, 'arc2')) {
      eraMark(state, 'arc2');
      state.weekEvent = EXTRA_WEEK_EVENTS.find(e => e.id === 'dutyTogether');
      state.roundNotes.push({ type: 'event', text: '🧹 关系弧·第 2 拍：和 ' + mate0 + ' 一起值日（羁绊 +1）', tone: 'hobby' });
      state.counters.classBond = (state.counters.classBond || 0) + 1;
    }
    if (state.stageId === 'senior_y3' && state.round >= (state.maxRound || 3) && !eraOnce(state, 'arc3')) {
      eraMark(state, 'arc3');
      state.weekEvent = { id: 'gradMem', name: '毕业纪念', icon: '🎓', desc: '关系弧·终拍' };
      state.roundNotes.push({ type: 'event', text: '🎓 关系弧·终拍：毕业前夜，' + mate2 + ' 在你的同学录上写下「下一世也做同学」（羁绊 +1、心情 +10）', tone: 'hobby' });
      state.counters.classBond = (state.counters.classBond || 0) + 1;
      state.bondGradMem = true;
    }

    const evId = ev ? ev.id : null;
    if (evId === 'rankSwing') state.weekEventUp = rng() < 0.5;
    // V10.2 非典停课：本周起连续两周课时产出 ×0.8（在此一次性置 2，computeDaily 结算时于 applyDaily 递减；
    // 不能放 computeDaily 消费区——该函数被 inspectDailyCell 悬停路径反复调用）
    if (evId === 'sars') state.sarsWeeks = 2;
    // V12 R12-1：选项化事件 → 置 weekChoice 待玩家选（applyDaily 兜底选项 0）
    if (ev && ev.choices) {
      state.weekChoice = { evId: ev.id, chosen: null };
      state.pendingChoiceOptions = { id: ev.id, options: ev.choices };
      events.push({ type: 'choice', id: ev.id, title: ev.name, text: (ev.desc || '') + '（本周内选择；未选默认第一项）', options: ev.choices });
    }
    const feat = schoolFeature(state);
    const baseCourseN = 6 + (feat.courseBonus || 0);
    const courseN = (evId === 'sick' || evId === 'activity' || evId === 'phone') ? baseCourseN - 1 : baseCourseN;
    const playN = CENTER_IDX.length - courseN;
    const coursePool = buildWeekCoursePool(state, rng).slice(0, courseN);
    const shuffled = shuffle(CENTER_IDX.slice(), rng);
    const playSet = new Set(shuffled.slice(0, playN));
    const courseSet = [];
    let ci = 0;
    for (const idx of CENTER_IDX) {
      const cell = state.board[idx];
      if (playSet.has(idx)) {
        cell.kind = 'play'; cell.content = playWeightPick(rng); cell.replacedBy = null;
      } else {
        const course = coursePool[ci++] || 'self';
        cell.kind = 'course'; cell.content = course; cell.replacedBy = null;
        courseSet.push(course);
      }
    }
    state.weekCourses = courseSet;

    // 1) 玩耍替换：背包装备效果（触出口）+ 锁定夹/锁定券
    const fx = bagEffects(state);
    const locked = new Set();
    const lockN = (fx.lockCells || 0) + (state.lockTicketActive ? 1 : 0);
    const playIdxs = CENTER_IDX.filter(i => state.board[i].kind === 'play');
    shuffle(playIdxs.slice(), rng).slice(0, lockN).forEach(i => locked.add(i));
    state.lockTicketActive = false;
    for (const idx of playIdxs) {
      const cell = state.board[idx];
      if (locked.has(idx)) {
        state.roundNotes.push({ type: 'replace', text: `🔒 锁定：${PLAY_SYMBOLS[cell.content].name} 本周不被替换`, tone: 'info', cellIdx: idx });
        continue;
      }
      const replaceable = cell.content === 'play' || cell.content === 'daze' || cell.content === 'chat';
      if (!replaceable) continue;
      for (const sym of Object.keys(fx.replace)) {
        const rate = fx.replace[sym];
        if (rng() < rate) {
          const from = cell.content;
          cell.content = sym;
          cell.replacedBy = 'bag:' + sym;
          const eq = Object.values(BAG_EQUIPS).find(e => e.fx && e.fx.replace && e.fx.replace[sym]);
          if (eq) {
            const placed = state.bag.placed.find(p => p.id === eq.id);
            if (placed) {
              placed.prof += 1;
              if (eq.hobby && placed.prof >= (eq.profNeed || 10) && !state.hobbies.includes(eq.hobby)) {
                state.hobbies.push(eq.hobby);
                const h = HOBBIES[eq.hobby];
                state.roundNotes.push({ type: 'habit', text: `✨ 爱好觉醒：${h.name} —— ${h.desc}`, tone: 'hobby' });
                events.push({ type: 'hobby', hobby: eq.hobby });
              }
            }
          }
          if (sym === 'reading') state.counters.readingHits += 1;
          state.roundNotes.push({ type: 'replace', text: `🎒 装备生效：${PLAY_SYMBOLS[from].name} → ${PLAY_SYMBOLS[sym].name}`, tone: 'item', cellIdx: idx });
          events.push({ type: 'replace', to: sym, from });
          break;
        }
      }
    }

    // 2) 已觉醒爱好：每周自动把 1 个尚未替换的玩耍格变成对应符号
    for (const hid of HOBBY_ORDER) {
      if (!state.hobbies.includes(hid)) continue;
      const candidates = CENTER_IDX.filter(idx => state.board[idx].kind === 'play' && !state.board[idx].replacedBy);
      if (!candidates.length) continue;
      const idx = pickOne(candidates, rng);
      const cell = state.board[idx];
      const from = cell.content;
      const to = HOBBIES[hid].symbol;
      cell.content = to;
      cell.replacedBy = 'hobby:' + hid;
      state.roundNotes.push({ type: 'replace', text: `${HOBBIES[hid].icon} 爱好·${HOBBIES[hid].name}：${PLAY_SYMBOLS[from].name} → ${PLAY_SYMBOLS[to].name}`, tone: 'hobby', cellIdx: idx });
      events.push({ type: 'hobbyConvert', hobby: hid, from, to });
    }

    // B27 随机落位制：外圈行为由转盘随机落进外圈空格
    landBehaviors(state, rng);
    return events;
  }

  function setupDailyRound(state, rng) {
    const events = spinDailyBoard(state, rng, []);
    state.settled = false;
    state.lastSummary = null;
    state.lastSteps = null;
    state.energyUsedThisRound = false;
    const fx = bagEffects(state);
    state.weeklyDraws = DRAW_FREE_PER_WEEK;
    state.rerollsThisWeek = 1 + (fx.rerollBonus || 0); // V11 R11-2：免费重摇 1 次/周（重摇课表/重抽手牌两键共享），重摇核心装备 +1
    state.weekLockUsed = false; // V11 R11-1 章节周标志
    state.weekSwapUsed = false;
    state.quest = state.quest || null;
    events.push(...drawQuestOffer(state, rng));
    state.spin = (state.spin || 0) + 1;
    return events;
  }

  // ============ 日常局：结算（纯函数） ============
  function describeCourseList(state, cellIdx, filterFn) {
    const counts = {};
    for (const n of NEIGHBORS[cellIdx]) {
      const c = state.board[n];
      if (c.zone !== 'course' || c.kind !== 'course') continue;
      if (filterFn && !filterFn(c.content)) continue;
      counts[c.content] = (counts[c.content] || 0) + 1;
    }
    const parts = [];
    for (const k of Object.keys(counts)) parts.push(`${COURSES[k].name}×${counts[k]}`);
    return { counts, text: parts.join('、') };
  }

  function describeDailyBehavior(state, b) {
    const r = describeDailyBehaviorInner(state, b);
    if (r) r.type = 'behavior';
    return r;
  }
  function describeDailyBehaviorInner(state, b) {
    const idx = b.placedAt;
    const def = BEHAVIORS[b.id];
    if (idx == null) return null;
    const t = b.tier;
    const expCourse = (c) => c === 'chinese' || c === 'math' || c === 'english';
    const anyExpCourse = (c) => expCourse(c) || c === 'self';
    if (b.id === 'listen') {
      const a = describeCourseList(state, idx, anyExpCourse);
      return { text: a.text ? `👂 认真听讲·F → 邻接 ${a.text}：每格经验等效 +${(0.3 * t).toFixed(1)}；心情 -0.5` : '👂 认真听讲·F → 未邻接课时（无经验加成）；心情 -0.5', tone: a.text ? 'gain' : 'info' };
    }
    if (b.id === 'homework') {
      const a = describeCourseList(state, idx, expCourse);
      return { text: a.text ? `✍️ 按时作业·F → 邻接 ${a.text}：经验 +${t}/格` : '✍️ 按时作业·F → 未邻接语/数/英课时（无经验加成）', tone: a.text ? 'gain' : 'info' };
    }
    if (b.id === 'handup') {
      const a = describeCourseList(state, idx, c => c === 'math');
      const n = a.counts.math || 0;
      return { text: `🙋 举手发言·F → ${n ? `邻接数学课×${n}：思考 +${t * n}` : '未邻接数学课：无思考加成'}；压力 +0.5`, tone: n ? 'gain' : 'info' };
    }
    if (b.id === 'sleep') return { text: '🌙 早睡早起 → 全局：体力 +1，压力 -1，效率 +1', tone: 'gain' };
    if (b.id === 'roughhouse') {
      const a = describeCourseList(state, idx, expCourse);
      const pe = describeCourseList(state, idx, c => c === 'pe');
      const peN = pe.counts.pe || 0;
      return { text: `💥 课间打闹 → ${a.text ? `邻接 ${a.text}：经验 -1/格` : '未邻接语/数/英课时'}；心情 +2，体力 -1，脑力 -1${peN ? `；邻体育课×${peN} 额外心情 +${peN}` : ''}`, tone: 'bad' };
    }
    if (b.id === 'daydream') {
      const a = describeCourseList(state, idx, anyExpCourse);
      return { text: `🌫️ 走神发呆 → ${a.text ? `邻接 ${a.text}：每格经验等效 -0.5` : '未邻接课时（无经验惩罚）'}；脑力 -1`, tone: 'bad' };
    }
    if (b.id === 'chatBeh') return { text: '🗣️ 闲聊 → 全局：心情 +1', tone: 'info' };
    if (b.id === 'notes') {
      const a = describeCourseList(state, idx, anyExpCourse);
      return { text: a.text ? `📝 整理笔记·F → 邻接 ${a.text}：每格经验等效 +${(0.25 * t).toFixed(2)}；脑力 +0.5` : '📝 整理笔记·F → 未邻接课时（无经验加成）；脑力 +0.5', tone: a.text ? 'gain' : 'info' };
    }
    if (b.id === 'morning') {
      const a = describeCourseList(state, idx, c => c === 'chinese' || c === 'english');
      return { text: a.text ? `☀️ 晨读·F → 邻接 ${a.text}：每格经验等效 +${(0.2 * t).toFixed(1)}；心情 -0.3` : '☀️ 晨读·F → 未邻接语文/英语课（无经验加成）；心情 -0.3', tone: a.text ? 'gain' : 'info' };
    }
    return { text: `${def.icon} ${def.name}·F`, tone: def.positive ? 'gain' : 'bad' };
  }

  function computeDaily(state) {
    const st = state.stats;
    const pers = getPersonalities(state);
    const persIds = pers.map(p => p.id);
    const power = persIds.includes('talent') ? 1.15 : 1;
    const effEff = (st.efficiency + (state.energyRounds > 0 ? 10 : 0)) * ((state.negativeHabits || []).includes('nightOwl') ? 0.95 : 1);
    const persExpMod = (persIds.includes('balanced') ? 1.05 : 1) * (persIds.includes('sunny') ? 0.95 : 1);
    const habitsOn0 = getActiveHabits(state);
    const habitFx0 = habitFxOf(state);
    // 周事件
    const ev = state.weekEvent || null;
    const evId = ev ? ev.id : null;
    const weekMathMult = evId === 'quiz' ? 1.3 : (evId === 'contestEv' ? 1.15 : 1);
    const spMultEvent = state.pendingSpMult || 1;
    let spEventMod = evId === 'phone' ? 0.9 : 1; // V10.2：let — reportBad（成绩单签字·下滑）会在消费区再打折
    // 负面 debuff：脑雾（脑力<30 经验×0.7）
    const brainFog = st.brain < 30 ? 0.7 : 1;
    const eqLvs = new Map((state.equippedMethods || []).map(id => [id, (state.methods.find(m => m.id === id) || {}).lv || 1]));
    const schBonus = state.schoolBonus || {};
    const cornellBase = eqLvs.has('cornell') ? 1.05 : 1;
    const lvEbingPre = eqLvs.get('ebbinghaus') || 0;
    const ebingExpBase = lvEbingPre ? 1 + 0.01 + 0.01 * lvEbingPre : 1; // 艾宾浩斯佩戴：周结算额外经验
    let expMod = (st.brain / 50) * (effEff / 50) * persExpMod * brainFog * (habitFx0.brainMult || 1) * cornellBase * ebingExpBase * (schBonus.expMult || 1);
    const subjExpMult = schBonus.subjectExp || null;
    // 疲惫（体力<30）：行为等效产出 ×0.7
    const tired = st.stamina < 30 ? 0.7 : 1;
    const spring = state.springTripActive ? 0.9 : 1;
    const v102ExpMult = evId === 'sprint' ? 1.1 : 1;
    const v102ChineseMult = evId === 'library' ? 1.1 : 1;
    const v102SelfMult = evId === 'selfCheck' ? 1.15 : 1;
    const v102PeMult = 1; // Task 4 会用（yaoNba），本任务占位为 1
    // 0.6 双轨：佩戴（邻接/全局倍率） vs 已解锁（盘外小加成）
    const eqMap = new Map((state.equippedMethods || []).map(id => [id, (state.methods.find(m => m.id === id) || {}).lv || 1]));
    const unEq = new Map((state.methods || []).map(m => [m.id, m.lv]));
    const lvKewai = eqMap.get('kewai') || 0, lvCuo = eqMap.get('cuotiben') || 0;
    const lvMind = eqMap.get('mindmap') || 0, lvPomo = eqMap.get('pomodoro') || 0;
    const lvContest = eqMap.get('contest') || 0, lvMorning = eqMap.get('morning') || 0;
    const lvFeyn = eqMap.get('feynman') || 0, lvCorn = eqMap.get('cornell') || 0;
    const lvMeta = eqMap.get('metacog') || 0;
    const lvPolya = eqMap.get('polya') || 0;
    const kewaiMult = lvKewai ? 1 + (0.5 + 0.1 * (lvKewai - 1)) * power : 1;
    const cuoMult = lvCuo ? 1 + (1.0 + 0.5 * (lvCuo - 1)) * power : 1;
    const mindThink = lvMind ? (0.5 + 0.25 * (lvMind - 1)) * power : 0;
    const mindFlat = lvMind ? 0.4 * lvMind * power : 0;
    const pomoMult = lvPomo ? 1 + (0.15 + 0.03 * (lvPomo - 1)) * power : 1;
    const contestMult = lvContest ? 1 + (0.2 + 0.05 * (lvContest - 1)) * power : 1;
    const morningMult = lvMorning ? 1 + (0.15 + 0.05 * (lvMorning - 1)) * power : 1;
    const morningThink = lvMorning ? 0.3 * lvMorning * power : 0;
    const polyaThink = lvPolya ? (0.3 + 0.2 * (lvPolya - 1)) * power : 0;   // Polya：相邻数学课思考 +0.3→+0.7/格
    // 盘外基础效果（已解锁即生效）
    const kewaiBase = unEq.has('kewai') ? 1.05 : 1;
    const contestBase = unEq.has('contest') ? 1.08 : 1;
    const mindThinkBase = unEq.has('mindmap') ? 1.10 : 1;
    const morningBase = unEq.has('morning') ? 1.05 : 1;
    const feynThinkBase = unEq.has('feynman') ? 1.08 : 1;   // 费曼：思考获取 +8%
    const ebingSpBase = unEq.has('ebbinghaus') ? 1.10 : 1;   // 艾宾浩斯：SP +10%
    const cornellMult = lvCorn ? 1 + 0.05 + 0.01 * lvCorn : 1;    // 康奈尔佩戴：邻接课时 ×1.08→×1.14
    const habitsOn = habitsOn0;
    const habitFx = habitFx0;
    const bagFx = bagEffects(state);
    let dLogic = 0;
    const dExp = {};
    for (const s of SUBJECT_IDS) dExp[s] = 0;
    const dStat = { stamina: 0, brain: 0, mood: 0, stress: 0, efficiency: 0 };
    let dThink = 0;
    let spBonus = 0;
    let comboKewai = false, comboMath = false;
    const lines = [];
    for (const note of (state.roundNotes || [])) lines.push({ type: note.type || 'info', value: note.value, subject: note.subject, cellIdx: note.cellIdx, text: note.text, tone: note.tone || 'info' });

    const placed = [];
    const byCell = {};
    // 任务统计（0.6）：数学强化 / 语言积累 / 感叹号 / 思考累计；V10.2 加负向落位/正向邻接/英语邻接/玩耍格
    let mathBoostTiles = 0, langAccTiles = 0, exclaimCount = 0, mathThinkGain = 0, morningPlaced = 0, negPlacedCount = 0, posNeighborCount = 0, engAdjCount = 0, playCells = 0;
    for (const idx of HABIT_IDX) {
      const b = state.board[idx] && state.board[idx].behavior;
      if (!b) continue;
      const inst = { uid: b.uid, id: b.id, tier: b.tier || 1, placedAt: idx };
      placed.push(inst);
      byCell[idx] = inst;
      const bDef = BEHAVIORS[b.id];
      if (bDef && bDef.positive) posNeighborCount += (NEIGHBORS[idx].some(n => state.board[n].kind === 'course') ? 1 : 0);
      else negPlacedCount += 1;
    }
    const cellInfo = {};
    const hasMethodAt = (idx, id) => NEIGHBORS[idx].some(n => { const c = state.board[n]; return c.zone === 'method' && c.method === id; });
    const adjPositiveCount = (idx) => NEIGHBORS[idx].filter(n => { const b = byCell[n]; return b && BEHAVIORS[b.id] && BEHAVIORS[b.id].positive; }).length;
    const adjLangAcc = (idx) => NEIGHBORS[idx].some(n => {
      const b = byCell[n];
      if (b && b.id === 'morning') return true;
      const c = state.board[n];
      return c && c.kind === 'play' && c.content === 'reading';
    });

    // 当前学段在修科目（周课表中的学科）
    const activeSubjects = Object.keys(scheduleOf(state)).filter(s => SUBJECT_IDS.includes(s));
    const agg = {
      self: { tiles: 0, expBy: {}, cuotibenTiles: 0, pomoTiles: 0, habitMult: 1 },
      pe: { tiles: 0, roughBonus: 0 },
      meeting: { tiles: 0 }
    };
    for (const s of activeSubjects) agg.self.expBy[s] = 0;
    const getAgg = (course) => (agg[course] || (agg[course] = { tiles: 0, base: 0, rawBase: 0, exp: 0, methodParts: [], habitMult: 1 }));
    const addPart = (arr, s) => { if (s && !arr.includes(s)) arr.push(s); };

    const behTags = (idx, filterFn) => {
      const out = [];
      for (const n of NEIGHBORS[idx]) {
        const b = byCell[n];
        if (!b) continue;
        if (filterFn && !filterFn(b)) continue;
        if (b.id === 'listen') out.push(`👂+${(0.3 * b.tier).toFixed(1)}`);
        else if (b.id === 'notes') out.push(`📝+${(0.25 * b.tier).toFixed(2)}`);
        else if (b.id === 'morning') out.push(`☀️+${(0.2 * b.tier).toFixed(1)}`);
        else if (b.id === 'homework') out.push(`✍️+${b.tier}`);
        else if (b.id === 'daydream') out.push('🌫️-0.5');
        else if (b.id === 'roughhouse') out.push('💥-1');
        else if (b.id === 'handup') out.push(`🙋思考+${b.tier}`);
      }
      return out;
    };

    for (const idx of CENTER_IDX) {
      const cell = state.board[idx];
      if (cell.kind !== 'course') continue;
      const course = cell.content;
      if (course === 'pe') {
        agg.pe.tiles += 1;
        dStat.stamina += 2;
        dStat.stress -= 1;
        let rough = 0;
        for (const n of NEIGHBORS[idx]) {
          const b = byCell[n];
          if (b && b.id === 'roughhouse') { dStat.mood += 1; agg.pe.roughBonus += 1; rough += 1; }
        }
        cellInfo[idx] = {
          title: `⚽ 体育课：体力 +2，压力 -1`,
          text: rough ? `邻接：${behTags(idx, b => b.id === 'roughhouse').join('、')} → 打闹额外心情 +${rough}` : '邻接课间打闹可额外心情 +1/格',
          tone: 'stat', type: 'course', subject: 'pe', value: 0, cellIdx: idx
        };
      } else if (course === 'self') {
        agg.self.tiles += 1;
        const selfBase = COURSES.self.base;
        let mult = 1;
        let hasCuo = false, hasPomo = false;
        for (const n of NEIGHBORS[idx]) {
          const c = state.board[n];
          if (c.zone === 'method') {
            if (c.method === 'cuotiben') hasCuo = true;
            if (c.method === 'pomodoro') hasPomo = true;
          }
          const b = byCell[n];
          if (!b) continue;
          if (b.id === 'listen') mult += 0.3 * b.tier;
          else if (b.id === 'notes') mult += 0.25 * b.tier;
          else if (b.id === 'daydream') mult -= 0.5;
        }
        mult = Math.max(0, mult);
        let mMult = 1;
        if (hasCuo) { mMult *= cuoMult; agg.self.cuotibenTiles += 1; }
        if (hasPomo) { mMult *= pomoMult; agg.self.pomoTiles += 1; }
        const bMult = habitFx.expAll * habitFx.selfMult;
        agg.self.habitMult = bMult;
        let per = 0;
        for (const s of activeSubjects) {
          const gain = selfBase * mult * tired * expMod * mMult * bMult * spring * v102ExpMult * v102SelfMult * (state.sarsWeeks > 0 ? 0.8 : 1); // V10.2 sars 停课 ×0.8
          dExp[s] += gain;
          agg.self.expBy[s] = (agg.self.expBy[s] || 0) + gain;
          per = gain;
        }
        if (per >= 1) exclaimCount += 1;
        const tags = behTags(idx, b => b.id === 'listen' || b.id === 'notes' || b.id === 'daydream');
        const mTxt = [hasCuo ? `📕错题本×${cuoMult.toFixed(2)}` : '', hasPomo ? `⏱️番茄钟×${pomoMult.toFixed(2)}` : ''].filter(Boolean).join('、');
        cellInfo[idx] = {
          title: `📝 自习课：在修科目各 +${r1(per).toFixed(1)}`,
          text: `邻接：${tags.join('、') || '无'}${mTxt ? '、' + mTxt : ''}${bMult !== 1 ? `、习惯 ×${bMult.toFixed(2)}` : ''} → 等效 ×${mult.toFixed(2)}`,
          tone: 'gain', type: 'course', subject: 'self', value: r1(per), cellIdx: idx
        };
      } else if (course === 'meeting') {
        agg.meeting.tiles += 1;
        dStat.mood += 1;
        dStat.stress -= 1;
        cellInfo[idx] = {
          title: '🧑‍🏫 班会课：心情 +1，压力 -1',
          text: '每格：心情 +1，压力 -1',
          tone: 'stat', type: 'course', subject: 'meeting', value: 0, cellIdx: idx
        };
      } else {
        const def = COURSES[course];
        if (!def || !SUBJECT_IDS.includes(course)) continue;
        const base = def.base;
        const a = getAgg(course);
        a.tiles += 1;
        a.base += base;
        let mult = 1;
        let flat = 0;
        for (const n of NEIGHBORS[idx]) {
          const b = byCell[n];
          if (!b) continue;
          if (b.id === 'listen') mult += 0.3 * b.tier;
          else if (b.id === 'notes') mult += 0.25 * b.tier;
          else if (b.id === 'homework') flat += b.tier;
          else if (b.id === 'daydream') mult -= 0.5;
          else if (b.id === 'roughhouse') flat -= 1;
          else if (b.id === 'morning' && (course === 'chinese' || course === 'english')) mult += 0.2 * b.tier;
          else if (b.id === 'handup' && course === 'math') { dThink += b.tier * mindThinkBase; mathThinkGain += b.tier; }
        }
        mult = Math.max(0, mult);
        let methodMult = 1;
        const mParts = [];
        if (course === 'chinese' || course === 'english') { if (kewaiMult !== 1) { methodMult *= kewaiMult; mParts.push(`课外阅读×${kewaiMult.toFixed(2)}`); comboKewai = true; } }
        if (course === 'math') { if (contestMult !== 1) { methodMult *= contestMult; mParts.push(`竞赛训练×${contestMult.toFixed(2)}`); comboMath = true; } }
        if (course === 'chinese') { if (morningMult !== 1) { methodMult *= morningMult; mParts.push(`晨读计划×${morningMult.toFixed(2)}`); } }
        if (hasMethodAt(idx, 'pomodoro') && pomoMult !== 1) { methodMult *= pomoMult; mParts.push(`番茄钟×${pomoMult.toFixed(2)}`); }
        if (hasMethodAt(idx, 'cornell') && cornellMult !== 1) { methodMult *= cornellMult; mParts.push(`康奈尔×${cornellMult.toFixed(2)}`); }
        if (hasMethodAt(idx, 'feynman')) { dThink += 0.4 * lvFeyn; } // 费曼佩戴：邻格思考
        if (course === 'math' && hasMethodAt(idx, 'polya') && polyaThink > 0) { dThink += polyaThink; } // Polya 佩戴：邻格思考（对齐费曼，不进 mParts）
        let methodFlat = 0;
        if (course === 'math' && hasMethodAt(idx, 'mindmap') && mindFlat > 0) { methodFlat += mindFlat; mParts.push(`思维导图+${mindFlat.toFixed(1)}`); }
        let habitMult = habitFx.expAll;
        if (course === 'math') habitMult *= habitFx.expCore * habitFx.expMath;
        else habitMult *= habitFx.expCore;
        if (course === 'chinese' || course === 'english') habitMult *= habitFx.expLang;
        a.habitMult = habitMult;
        for (const p of mParts) addPart(a.methodParts, p);
        const tileBase = Math.max(0, base * mult * tired + flat + methodFlat);
        a.rawBase += tileBase;
        // 0.6：周事件数学 ×1.3；盘外小加成（竞赛 1.08 / 课外阅读语英 1.05 / 晨读语文 1.05）
        let baseMod = 1;
        if (course === 'math') baseMod *= contestBase * weekMathMult;
        if (course === 'chinese' || course === 'english') baseMod *= kewaiBase;
        if (course === 'chinese') baseMod *= morningBase;
        const subjMult = subjExpMult && subjExpMult[course] ? subjExpMult[course] : 1;
        // V10.2：siblingShare（哥哥的旧教辅，一世）语/数 ×1.05；sars（停课两周）课时 ×0.8
        const siblingMult = (state.eraFlags && state.eraFlags.includes('sibling') && (course === 'chinese' || course === 'math')) ? 1.05 : 1;
        const sarsMult = state.sarsWeeks > 0 ? 0.8 : 1;
        const gain = tileBase * expMod * baseMod * methodMult * habitMult * spring * subjMult * v102ExpMult * (course === 'chinese' ? v102ChineseMult : 1) * siblingMult * sarsMult;
        dExp[course] += gain;
        a.exp += gain;
        if (course === 'math') { mathBoostTiles += (adjPositiveCount(idx) >= 2 ? 1 : 0); }
        if ((course === 'chinese' || course === 'english') && adjLangAcc(idx)) langAccTiles += 1;
        if (course === 'english' && adjPositiveCount(idx) >= 1) engAdjCount += 1;
        if (gain >= 1) exclaimCount += 1;
        const tags = behTags(idx, b => b.id === 'listen' || b.id === 'notes' || b.id === 'homework' || b.id === 'daydream' || b.id === 'roughhouse' || (b.id === 'morning' && (course === 'chinese' || course === 'english')) || (b.id === 'handup' && course === 'math'));
        cellInfo[idx] = {
          title: `${def.icon} ${def.name}：${SUBJECTS[course].name}经验 +${r1(gain).toFixed(1)}`,
          text: `邻接：${tags.join('、') || '无'} → 基础 ${base} × 等效 ${(base ? tileBase / base : 1).toFixed(2)}${mParts.length ? '，方法 ' + mParts.join(' ') : ''}${habitMult !== 1 ? `，习惯 ×${habitMult.toFixed(2)}` : ''}`,
          tone: gain > 0 ? 'gain' : 'info', type: 'course', subject: course, value: r1(gain), cellIdx: idx
        };
      }
    }

    // 玩耍 / 被替换的玩耍格
    const playCounts = {};
    for (const idx of CENTER_IDX) {
      const cell = state.board[idx];
      if (cell.kind !== 'play') continue;
      const c = cell.content;
      playCounts[c] = (playCounts[c] || 0) + 1;
      playCells += 1;
      if (c === 'play') dStat.mood += 1;
      else if (c === 'chat') { dStat.mood += 0.5; dStat.efficiency -= 0.5; }
      else if (c === 'reading') { dExp.chinese += 1 * expMod; dStat.brain += 0.5; }
      else if (c === 'sports') { dStat.stamina += 1; dStat.efficiency += 1; dStat.stress -= 0.5; }
      else if (c === 'grind') { dExp.math += 1 * expMod; dExp.english += 1 * expMod; dStat.stress += 0.5; }
      else if (c === 'hobbyact') { dStat.mood += 2; dThink += 0.5; spBonus += 0.3; }
      const pdef = PLAY_SYMBOLS[c];
      let src = '';
      if (cell.replacedBy && cell.replacedBy.indexOf('item:') === 0) { const it = ITEMS[cell.replacedBy.slice(5)]; if (it) src = `（由「${it.name}」替换而来）`; }
      else if (cell.replacedBy && cell.replacedBy.indexOf('hobby:') === 0) { const hb = HOBBIES[cell.replacedBy.slice(6)]; if (hb) src = `（由爱好「${hb.name}」转化）`; }
      cellInfo[idx] = { title: `${pdef.icon} ${pdef.name}${src}`, text: pdef.desc + (c === 'reading' || c === 'grind' ? ` → 当前属性下约 +${r1(expMod).toFixed(2)}/格` : ''), tone: c === 'daze' || c === 'chat' ? 'info' : (c === 'play' ? 'stat' : 'gain'), type: 'course', subject: null, value: 0, cellIdx: idx };
    }

    // 行为全局副作用
    for (const b of placed) {
      if (b.id === 'morning') morningPlaced += 1;
      switch (b.id) {
        case 'listen': dStat.mood -= 0.5; break;
        case 'notes': dStat.brain += 0.5; break;
        case 'morning': dStat.mood -= 0.3; break;
        case 'handup': dStat.stress += 0.5; break;
        case 'sleep': dStat.stamina += 1; dStat.stress -= 1; dStat.efficiency += 1; break;
        case 'roughhouse': dStat.mood += 2; dStat.stamina -= 1; dStat.brain -= 1; break;
        case 'daydream': dStat.brain -= 1; break;
        case 'chatBeh': dStat.mood += 1; break;
        default: break;
      }
    }

    // 已觉醒爱好（回合末效果；自动转化在回合准备时已完成）
    const hobbies = state.hobbies || [];
    if (hobbies.includes('reading')) { dStat.brain += 0.5; dThink += 1; }
    if (hobbies.includes('sports')) { dStat.stamina += 0.5; dStat.stress -= 0.5; }
    if (hobbies.includes('grind')) { dExp.math += 0.5 * expMod; dExp.english += 0.5 * expMod; dStat.brain -= 0.3; }
    if (hobbies.includes('hobby')) { dStat.mood += 1; dThink += 0.5; }

    // 学习方法：全局属性/思考部分（乘数部分已计入各格）
    if (lvCorn) dStat.brain += 0.3;
    if (lvPomo) dStat.stress -= 0.5;
    if (unEq.has('pomodoro')) dStat.stress -= 1; // 0.6 盘外：番茄钟每周额外减压
    if (lvContest) dStat.stress += 1;
    if (lvMind) dThink += mindThink;
    if (lvMorning) { dThink += morningThink; dStat.mood += 0.3; }
    dThink *= feynThinkBase * (schBonus.thinkMult || 1); // 费曼盘外 +8% × 校风思考加成

    // 背包装备每周效果（触出口）
    if (bagFx.perWeek.stress) dStat.stress += bagFx.perWeek.stress;
    if (bagFx.perWeek.mood) dStat.mood += bagFx.perWeek.mood;
    if (bagFx.perWeek.brain) dStat.brain += bagFx.perWeek.brain;
    if (bagFx.perWeek.stamina) dStat.stamina += bagFx.perWeek.stamina;
    if (bagFx.perWeek.efficiency) dStat.efficiency += bagFx.perWeek.efficiency;
    if (bagFx.perWeek.logic) dLogic = (dLogic || 0) + bagFx.perWeek.logic;
    if (bagFx.perWeek.hobby) { // 爱好课/乐器：加速全部已放置装备熟练
      for (const p of (state.bag && state.bag.placed) || []) p.prof = (p.prof || 0) + bagFx.perWeek.hobby;
    }

    // V10.2 R1：家庭/社会物品每周效果
    const famItems = state.familyItems || [];
    if (famItems.includes('friends')) dStat.mood += 5;
    if (famItems.includes('love')) { dStat.mood += 10; dStat.efficiency -= 5; }
    if (famItems.includes('console')) { dStat.mood += 10; dStat.stress -= 5; }
    if (famItems.includes('expect')) dStat.stress += 3;
    if (famItems.includes('cram')) dStat.stress += 1;

    // 周事件固定效果
    if (evId === 'quiz') dStat.stress += 2;
    if (evId === 'praise') { dStat.mood += 5; dThink += 1; }
    if (evId === 'sick') dStat.stamina -= 5;
    if (evId === 'parent') dStat.stress += 3;
    if (evId === 'rebel') dStat.mood -= 2;
    if (evId === 'cold') dStat.stamina -= 6;
    if (evId === 'doubt') dThink *= 0.5;
    if (evId === 'artFest') { dStat.mood += 10; spBonus += 20; }
    if (evId === 'love') { dStat.mood += 10; dStat.efficiency -= 5; }
    if (evId === 'peExam') { dStat.mood += st.stamina >= 60 ? 5 : (st.stamina < 40 ? -3 : 0); }
    if (evId === 'familyStorm') { // R1 兜底：每世首次损失减半
      const first = !eraOnce(state, 'familyRelief');
      dStat.stress += first ? 5 : 10; spBonus -= first ? 10 : 20;
      if (first) { eraMark(state, 'familyRelief'); state.roundNotes.push({ type: 'event', text: '🛡️ 系统兜底：家庭变故首次损失减半', tone: 'item' }); }
    }
    if (evId === 'parentsFight') { // R1 兜底：每世首次损失减半
      const first = !eraOnce(state, 'fightRelief');
      dStat.mood -= first ? 3 : 6; dStat.stress += first ? 2 : 4;
      if (first) { eraMark(state, 'fightRelief'); state.roundNotes.push({ type: 'event', text: '🛡️ 系统兜底：父母吵架首次损失减半', tone: 'item' }); }
    }
    // V10.2 A 批周事件
    if (evId === 'buddyHelp') { spBonus += 10; dStat.mood += 3; }
    if (evId === 'canteen') dStat.mood += 4;
    if (evId === 'blackout') { dThink += 2; dStat.stress += 2; }
    if (evId === 'rankSwing') dStat.mood += (state.weekEventUp ? 5 : -5);
    if (evId === 'sprint') dStat.stress += 3;
    if (evId === 'sportsMeet') { dStat.mood += 8; dStat.stamina -= 4; }
    if (evId === 'fluSeason') dStat.stamina -= 4;
    if (evId === 'newYear') { dStat.mood += 10; dStat.stress -= 5; }
    if (evId === 'contestSign') { dThink += 2; dStat.stress += 3; state.counters.contestEvents = (state.counters.contestEvents || 0) + 1; }
    if (evId === 'morningRun') { dStat.stamina += 5; dStat.stress -= 2; }
    if (evId === 'boardNews') { dStat.mood += 5; spBonus += 8; }
    if (evId === 'rainDay') dStat.mood -= 3;
    // V10.2 B 批年代事件（sars 的 sarsWeeks=2 在 spinDailyBoard 事件落定处赋值，此处只管心情）
    if (evId === 'gradMem') dStat.mood += 10; // V12 R12-3 关系弧终拍
    if (evId === 'olympicBid') dStat.mood += 10;
    if (evId === 'qqChat') dStat.mood += 6;
    if (evId === 'jayAlbum') dStat.mood += 8;
    if (evId === 'yaoNba') { dStat.stamina += 1; dStat.mood += 3; } // 体育格走 dStat 无经验产出，不用 v102PeMult
    if (evId === 'superGirl') dStat.mood += 8;
    if (evId === 'phs') { dStat.mood += 3; spBonus += 10; }
    if (evId === 'sars') dStat.mood += 5;
    if (evId === 'netBan') { dStat.stress += 4; spBonus -= 10; }
    // V10.2 C 批同学事件
    if (evId === 'noteLend') { dStat.mood += 3; spBonus += 5; }
    if (evId === 'dutyTogether') { dStat.mood += 5; dStat.stamina -= 3; }
    if (evId === 'paperNote') { dStat.mood += 4; dStat.stress -= 2; }
    if (evId === 'teased') dStat.mood -= 3;
    if (evId === 'birthday') { dStat.mood += 6; spBonus -= 10; }
    // R4：同学点缀个性化演出（名池确定性选取：round 轮转，零 rng）
    if (evId === 'noteLend' || evId === 'dutyTogether' || evId === 'paperNote' || evId === 'teased' || evId === 'birthday') {
      const mateName = CLASSMATE_NAMES[(state.round + evId.length) % CLASSMATE_NAMES.length];
      const mateLines = {
        noteLend: `${mateName} 借走了你的笔记，还回来时夹了张字条：「下次小测帮我占座！」`,
        dutyTogether: `和 ${mateName} 一起值日，扫完地两人蹲在走廊看了会儿云`,
        paperNote: `上课给 ${mateName} 传纸条，被老师截获当众念了出来`,
        teased: `同学们起哄你和 ${mateName}，全班都在拍桌子`,
        birthday: `${mateName} 过生日，大家凑份子买了礼物`
      };
      state.roundNotes.push({ type: 'event', text: `👤 ${mateLines[evId]}`, tone: 'item' });
    }
    // V10.2 D 批家庭事件
    if (evId === 'reportGood') { spBonus += 20; dStat.mood += 5; grantFamilyItem(state, 'friends', []); }
    if (evId === 'reportBad') { dStat.stress += 8; spEventMod = Math.min(spEventMod, 0.9); }
    if (evId === 'houseTalk') { if (!grantFamilyItem(state, 'house', [])) {} } // 学区房话题：获得「名校学区房」通道（一世一次）
    if (evId === 'newYearMoney') { spBonus += 30; grantFamilyItem(state, 'money', []); }
    if (evId === 'tutorOffer') grantFamilyItem(state, 'tutor', []);
    if (evId === 'consoleGift') grantFamilyItem(state, 'console', []);
    if (evId === 'expectTalk') grantFamilyItem(state, 'expect', []);

    // 习惯习惯：全局属性/思考部分
    dStat.stamina += habitFx.stamina;
    dStat.stress += habitFx.stress;
    dStat.mood += habitFx.mood;
    dStat.efficiency += habitFx.efficiency;
    dStat.brain += habitFx.brain;
    dThink += habitFx.think;

    // 性格
    if (persIds.includes('nerd')) dStat.mood -= 0.5;
    if (persIds.includes('sunny')) { dStat.stress -= 1; dStat.mood += 1; }
    if (persIds.includes('arts')) { dThink += 0.3; dExp.chinese *= 1.08; }
    if (persIds.includes('doer')) { dStat.stamina += 0.5; dStat.efficiency += 1; }
    if (persIds.includes('nerd')) dThink *= 1.15;

    // 日志
    for (const cid of activeSubjects) {
      const a = agg[cid];
      if (!a || !a.tiles) continue;
      const behFactor = a.base ? a.rawBase / a.base : 1;
      const parts = [`行为等效 ×${behFactor.toFixed(2)}`, `属性 ×${expMod.toFixed(2)}`];
      if (a.methodParts.length) parts.push(`方法 ${a.methodParts.join(' ')}`);
      if (a.habitMult !== 1) parts.push(`习惯 ×${a.habitMult.toFixed(2)}`);
      if (spring !== 1) parts.push(`春游 ×${spring.toFixed(2)}`);
      lines.push({ type: 'course', subject: cid, value: r1(a.exp), text: `${COURSES[cid].icon} ${COURSES[cid].name}×${a.tiles}：${parts.join('，')} → ${SUBJECTS[cid].name}经验 +${r1(a.exp).toFixed(1)}`, tone: 'gain' });
    }
    if (agg.self.tiles) {
      const s = agg.self;
      const parts = [`属性 ×${expMod.toFixed(2)}`];
      if (s.cuotibenTiles) parts.push(`错题本邻接 ×${cuoMult.toFixed(2)}（${s.cuotibenTiles} 格）`);
      if (s.pomoTiles) parts.push(`番茄钟邻接 ×${pomoMult.toFixed(2)}（${s.pomoTiles} 格）`);
      if (s.habitMult !== 1) parts.push(`习惯 ×${s.habitMult.toFixed(2)}`);
      if (spring !== 1) parts.push(`春游 ×${spring.toFixed(2)}`);
      const byTxt = activeSubjects.map(sid => `${SUBJECTS[sid].name} +${r1(s.expBy[sid] || 0).toFixed(1)}`).join('、');
      const bySum = r1(activeSubjects.reduce((t, sid) => t + (s.expBy[sid] || 0), 0));
      lines.push({ type: 'course', subject: 'self', value: bySum, text: `📝 自习课×${s.tiles}：${byTxt}（${parts.join('，')}）`, tone: 'gain' });
    }
    if (agg.meeting.tiles) {
      lines.push({ type: 'course', subject: 'meeting', value: 0, text: `🧑‍🏫 班会课×${agg.meeting.tiles}：心情 +${agg.meeting.tiles}，压力 -${agg.meeting.tiles}`, tone: 'stat' });
    }
    if (agg.pe.tiles) {
      lines.push({ type: 'course', subject: 'pe', value: 0, text: `⚽ 体育课×${agg.pe.tiles}：体力 +${agg.pe.tiles * 2}，压力 -${agg.pe.tiles}${agg.pe.roughBonus ? `；邻接打闹额外心情 +${agg.pe.roughBonus}` : ''}`, tone: 'stat' });
    }
    for (const pid of Object.keys(playCounts)) {
      const n = playCounts[pid];
      if (pid === 'play') lines.push({ type: 'replace', text: `🎈 课间玩耍×${n}：心情 +${n}`, tone: 'stat' });
      else if (pid === 'daze') lines.push({ type: 'negative', text: `💭 发呆×${n}：占格，无产出`, tone: 'info' });
      else if (pid === 'chat') lines.push({ type: 'negative', text: `💬 闲聊×${n}：心情 +${r1(n * 0.5)}，效率 -${r1(n * 0.5)}`, tone: 'bad' });
      else if (pid === 'reading') lines.push({ type: 'replace', text: `📚 阅读课外书×${n}：语文经验 +${r1(n * expMod).toFixed(1)}，脑力 +${r1(n * 0.5)}`, tone: 'gain' });
      else if (pid === 'sports') lines.push({ type: 'replace', text: `🏃 体育运动×${n}：体力 +${n}，效率 +${n}，压力 -${r1(n * 0.5)}`, tone: 'stat' });
      else if (pid === 'grind') lines.push({ type: 'replace', text: `💻 刷题机×${n}：数学 +${r1(n * expMod).toFixed(1)}、英语 +${r1(n * expMod).toFixed(1)}，压力 +${r1(n * 0.5)}`, tone: 'gain' });
      else if (pid === 'hobbyact') lines.push({ type: 'replace', text: `🎨 爱好活动×${n}：心情 +${n * 2}，思考 +${r1(n * 0.5)}，积分 +${r1(n * 0.3)}`, tone: 'hobby' });
    }
    for (const b of placed) {
      const line = describeDailyBehavior(state, b);
      if (line) lines.push(line);
    }
    if (hobbies.includes('reading')) lines.push({ type: 'habit', text: `📖 爱好·喜爱阅读：思考 +1，脑力 +0.5`, tone: 'hobby' });
    if (hobbies.includes('sports')) lines.push({ type: 'habit', text: `🏃 爱好·喜爱运动：体力 +0.5，压力 -0.5`, tone: 'hobby' });
    if (hobbies.includes('grind')) lines.push({ type: 'habit', text: `🧠 爱好·习惯刷题：数学 +${r1(0.5 * expMod).toFixed(1)}、英语 +${r1(0.5 * expMod).toFixed(1)}，脑力 -0.3`, tone: 'hobby' });
    if (hobbies.includes('hobby')) lines.push({ type: 'habit', text: `🎨 爱好·有爱好：心情 +1，思考 +0.5`, tone: 'hobby' });
    for (const mm of (state.methods || [])) {
      const md = METHODS[mm.id];
      if (!md) continue;
      const worn = (state.equippedMethods || []).includes(mm.id);
      lines.push({ type: 'method', text: `${md.icon} 方法·${md.name} Lv${mm.lv}${worn ? `（佩戴中）：${md.dailyDesc(mm.lv)}` : '（已解锁·未佩戴，仅盘外小加成）'}${power !== 1 ? '（特长生 +10% 已计入）' : ''}`, tone: 'item' });
    }
    for (const h of habitsOn) lines.push({ type: 'habit', text: `${h.icon} 习惯·${h.name}：${h.desc}（期末：${h.examDesc}）`, tone: 'hobby' });
    for (const p of pers) lines.push({ type: 'habit', text: `🎭 性格·${p.name}：${p.desc}`, tone: 'hobby' });

    const gains = {};
    for (const s of SUBJECT_IDS) gains[s] = r1(dExp[s]);
    // V12 R12-1：选项化事件乘区 + 住院周（computeDaily 读取本周选择）
    const wcEv = state.weekEvent;
    if (wcEv && wcEv.choices) {
      const chosenId = (state.weekChoice && state.weekChoice.chosen) ? state.weekChoice.chosen : wcEv.choices[0].id;
      const wopt = wcEv.choices.find(o => o.id === chosenId) || wcEv.choices[0];
      const wfx = wopt.fx || {};
      if (wfx.mathExpMult) dExp.math = r1(dExp.math * wfx.mathExpMult);
      if (wfx.expAllMult) for (const ss of SUBJECT_IDS) dExp[ss] = r1(dExp[ss] * wfx.expAllMult);
    }
    if (state.hospitalWeek) {
      for (const ss of SUBJECT_IDS) dExp[ss] = r1(dExp[ss] * 0.5);
      dStat.mood -= 10;
      state.hospitalWeek = false;
      state.roundNotes.push({ type: 'event', text: '🏥 住院周：全科经验 ×0.5、心情 -10', tone: 'bad' });
    }
    const totalExp = r1(SUBJECT_IDS.reduce((t, s) => t + gains[s], 0));
    const negSpMult = (state.negativeHabits || []).includes('chatter') ? 0.95 : 1;
    const spGain = r1(totalExp * SP_PER_EXP * habitFx.spMult * negSpMult * spEventMod * ebingSpBase * (schBonus.spMult || 1) * (famItems.includes('phone') ? 1.05 : 1) + spBonus);
    const statDelta = { stamina: r1(dStat.stamina), brain: r1(dStat.brain), mood: r1(dStat.mood), stress: r1(dStat.stress), efficiency: r1(dStat.efficiency) };
    const thinkingGain = r1(dThink);

    return {
      round: state.round, weekEvent: state.weekEvent ? { id: state.weekEvent.id, name: state.weekEvent.name, icon: state.weekEvent.icon, desc: state.weekEvent.desc, neg: !!state.weekEvent.neg } : null,
      weekCourses: (state.weekCourses || []).slice(),
      gains, totalExp, spGain, spBonus: r1(spBonus), statDelta, thinkingGain, logicGain: r1(dLogic),
      lines, expMod: r2(expMod), effEff, spring,
      habits: habitsOn.map(h => h.id), personalities: persIds,
      playCounts, cellInfo, placedCount: placed.length,
      mathThinkGain: r1(mathThinkGain), morningPlaced, exclaimCount,
      mathBoostCount: mathBoostTiles, langAccCount: langAccTiles,
      negPlacedCount, posNeighborCount, engAdjCount, playCells,
      comboOk: comboKewai && comboMath
    };
  }

  function applyDaily(state, summary) {
    // V12 R12-1：选项化事件数值类 fx（选项卡玩家选择；sim/parity 恒选 0 双侧同构；乘区类在 computeDaily 消费）
    const wcEv2 = state.weekEvent;
    if (wcEv2 && wcEv2.choices) {
      const chosenId2 = (state.weekChoice && state.weekChoice.chosen) ? state.weekChoice.chosen : wcEv2.choices[0].id;
      const wopt2 = wcEv2.choices.find(o => o.id === chosenId2) || wcEv2.choices[0];
      const wfx2 = wopt2.fx || {};
      if (wfx2.mood) state.stats.mood = clamp(r1(state.stats.mood + wfx2.mood), 0, 100);
      if (wfx2.stress) state.stats.stress = clamp(r1(state.stats.stress + wfx2.stress), 0, 100);
      if (wfx2.stamina) state.stats.stamina = clamp(r1(state.stats.stamina + wfx2.stamina), 0, 100);
      if (wfx2.eff) state.stats.efficiency = clamp(r1(state.stats.efficiency + wfx2.eff), 0, 100);
      if (wfx2.think) state.thinking = clamp(r1(state.thinking + wfx2.think), 0, 100);
      if (wfx2.sp) state.sp = r1(state.sp + wfx2.sp);
      if (wfx2.classBond) state.counters.classBond = (state.counters.classBond || 0) + wfx2.classBond;
    }
    for (const s of SUBJECT_IDS) state.exp[s] = r1(state.exp[s] + summary.gains[s]);
    state.sp = r1((state.sp + summary.spGain) * (summary.spMultEvent || 1));
    state.thinking = clamp(r1(state.thinking + summary.thinkingGain), 0, 100);
    state.logic = clamp(r1((state.logic || 0) + (summary.logicGain || 0)), 0, 100);
    for (const k of STAT_KEYS) state.stats[k] = clamp(r1(state.stats[k] + summary.statDelta[k]), 0, 100);
    if (state.energyRounds > 0) state.energyRounds -= 1;
    state.pendingSpMult = 1; // parent 事件的下周积分+20% 已用
    // V10.2 sars：本周已按停课结算，剩余停课周数 -1（放 applyDaily 而非 computeDaily 末尾：后者被悬停预览反复调用）
    if (state.sarsWeeks > 0) state.sarsWeeks -= 1;
    // 任务奖励：数学强化（当周数学经验 ×1.15）
    if (summary.pendingMathMult) {
      state.exp.math = r1(state.exp.math + summary.gains.math * (summary.pendingMathMult - 1));
    }
    if (summary.pendingEngMult) {
      state.exp.english = r1(state.exp.english + summary.gains.english * (summary.pendingEngMult - 1));
    }
    // counters
    const placedIds = HABIT_IDX.map(i => state.board[i] && state.board[i].behavior).filter(Boolean).map(b => b.id);
    if (placedIds.includes('listen') || placedIds.includes('homework')) state.counters.listenHomework = (state.counters.listenHomework || 0) + 1;
    if (placedIds.includes('handup')) state.counters.handupPlaced = (state.counters.handupPlaced || 0) + 1;
    if (placedIds.includes('notes')) state.counters.notesPlaced = (state.counters.notesPlaced || 0) + 1;
    state.counters.mathThink = r1((state.counters.mathThink || 0) + (summary.mathThinkGain || 0));
    state.counters.morningPlaced = (state.counters.morningPlaced || 0) + (summary.morningPlaced || 0);
    if ((state.equippedMethods || []).includes('contest')) state.counters.contestEvents = (state.counters.contestEvents || 0) + 1;
    state.counters.calmStreak = state.stats.stress <= 50 ? (state.counters.calmStreak || 0) + 1 : 0;
    // 通用习惯累计：错题复盘=自习课时格；运动习惯=体育运动玩耍格
    if ((state.weekCourses || []).includes('self')) state.genericTrack.review = (state.genericTrack.review || 0) + 1;
    const sportsPlays = CENTER_IDX.filter(i => state.board[i].kind === 'play' && state.board[i].content === 'sports').length;
    if (sportsPlays) state.genericTrack.exercise = (state.genericTrack.exercise || 0) + sportsPlays;
    // 熬夜成瘾（V9）：连续 3 周刷题格 ≥2 → 固化；固化后连续 3 周有「早睡」落位 → 自愈转思考
    const grindN = CENTER_IDX.filter(i => state.board[i].kind === 'play' && state.board[i].content === 'grind').length;
    const sleepN = HABIT_IDX.filter(i => state.board[i].behavior && state.board[i].behavior.id === 'sleep').length;
    state.counters.nightStreak = grindN >= 2 ? (state.counters.nightStreak || 0) + 1 : 0;
    state.counters.earlySleepStreak = sleepN >= 1 ? (state.counters.earlySleepStreak || 0) + 1 : 0;
    if (!(state.negativeHabits || []).includes('nightOwl') && (state.counters.nightStreak || 0) >= 3) {
      state.negativeHabits.push('nightOwl');
      state.counters.nightStreak = 0;
      state.roundNotes.push({ type: 'negative', text: '💢 负面固化：「熬夜成瘾」——效率 -5%，连续 3 周早睡可自愈', tone: 'bad' });
    } else if ((state.negativeHabits || []).includes('nightOwl') && (state.counters.earlySleepStreak || 0) >= 3) {
      state.negativeHabits = state.negativeHabits.filter(h => h !== 'nightOwl');
      state.counters.earlySleepStreak = 0;
      state.thinking = clamp(r1(state.thinking + 2), 0, 100);
      state.roundNotes.push({ type: 'negative', text: '🌅 连续 3 周早睡：「熬夜成瘾」自愈，转化为思考 +2', tone: 'gain' });
    }
    // 沉迷手机统计：本周未替换的玩耍格过半
    const playCells = CENTER_IDX.filter(i => state.board[i].kind === 'play');
    const unreplaced = playCells.filter(i => !state.board[i].replacedBy).length;
    if (playCells.length && unreplaced >= Math.ceil(playCells.length / 2)) state.counters.playHeavyStreak = (state.counters.playHeavyStreak || 0) + 1;
    else state.counters.playHeavyStreak = 0;
    // 学习准备度：无负向落位 且 压力≤50 且 心情≥50 → +1
    const hasNeg = (state.behaviorLanding || []).some(idx => {
      const b = state.board[idx] && state.board[idx].behavior;
      return b && BEHAVIORS[b.id] && !BEHAVIORS[b.id].positive;
    });
    if (!hasNeg && state.stats.stress <= 50 && state.stats.mood >= 50 && state.prep < PREP_MAX) {
      state.prep += 1;
      summary.prepGain = 1;
      state.roundNotes.push({ type: 'prep', text: `🎒 学习准备度 +1（${state.prep}/${PREP_MAX}）：本周无负向行为、压力≤50、心情≥50`, tone: 'gain' });
    }
  }

  // B28：结算逐格连锁演出数据（纯读：不改数值、不消耗 rng；settle_round 在 reclaim_hand 前调用并存 state.lastSteps）
  // 步骤序 = 阅读序（左→右、上→下），空格跳过；末尾追加 点亮/固化 横幅步。
  function settleSteps(state, summary) {
    const info = summary && summary.cellInfo ? summary.cellInfo : {};
    const steps = [];
    const expCourse = (c) => c === 'chinese' || c === 'math' || c === 'english' || c === 'self';
    const pureExp = (c) => c === 'chinese' || c === 'math' || c === 'english';
    const courseAt = (n) => { const c = state.board[n]; return c && c.kind === 'course' ? c.content : null; };
    for (let idx = 0; idx < 25; idx++) {
      const cell = state.board[idx];
      if (!cell) continue;
      if (cell.behavior) {
        const b = cell.behavior;
        const def = BEHAVIORS[b.id] || {};
        const t = b.tier || 1;
        const targets = [];
        for (const n of NEIGHBORS[idx]) {
          const c = courseAt(n);
          if (!c) continue;
          if (b.id === 'listen' && expCourse(c)) targets.push({ idx: n, tag: `+${(0.3 * t).toFixed(1)}/格`, bad: false });
          else if (b.id === 'notes' && expCourse(c)) targets.push({ idx: n, tag: `+${(0.25 * t).toFixed(2)}/格`, bad: false });
          else if (b.id === 'morning' && (c === 'chinese' || c === 'english')) targets.push({ idx: n, tag: `+${(0.2 * t).toFixed(1)}/格`, bad: false });
          else if (b.id === 'homework' && pureExp(c)) targets.push({ idx: n, tag: `+${t}/格`, bad: false });
          else if (b.id === 'handup' && c === 'math') targets.push({ idx: n, tag: `思考+${t}`, bad: false });
          else if (b.id === 'daydream' && expCourse(c)) targets.push({ idx: n, tag: `-0.5/格`, bad: true });
          else if (b.id === 'roughhouse' && pureExp(c)) targets.push({ idx: n, tag: `-1/格`, bad: true });
          else if (b.id === 'roughhouse' && c === 'pe') targets.push({ idx: n, tag: `心情+1`, bad: false });
        }
        const step = { kind: 'behavior', idx, id: b.id, icon: def.icon || '', name: def.name || b.id, positive: !!def.positive, targets, habit: null, negTrack: null };
        if (def.positive && !(state.habits || []).includes(b.id)) {
          const pts = behaviorInteractions(state, idx, b.id);
          if (pts > 0) step.habit = { gained: pts, track: Math.min(HABIT_ROUND_CAP, ((state.habitTrack || {})[b.id]) || 0), need: HABIT_NEED };
        }
        if (!def.positive) {
          const touches = NEIGHBORS[idx].some(n => { const c = state.board[n]; return c.zone === 'course' && c.kind === 'course'; });
          const src2 = Object.values(NEG_HABITS).find(h => h.source === b.id);
          if (touches && src2 && !(state.negativeHabits || []).includes(src2.id)) {
            step.negTrack = { track: Math.min(HABIT_ROUND_CAP, ((state.negativeTrack || {})[b.id]) || 0), need: HABIT_NEED };
          }
        }
        steps.push(step);
      } else if (info[idx]) {
        const ci = info[idx];
        steps.push({ kind: 'course', idx, label: String(ci.title || ''), value: ci.value || 0, tone: ci.tone || 'info', subject: ci.subject || null });
      }
    }
    for (const line of ((summary && summary.lines) || [])) {
      const txt = String(line.text || '');
      if (line.type === 'habit' && txt.indexOf('习惯点亮') >= 0) steps.push({ kind: 'banner', tone: 'hobby', text: txt });
      else if (line.type === 'negative' && txt.indexOf('固化') >= 0) steps.push({ kind: 'banner', tone: 'bad', text: txt });
    }
    return steps;
  }

  // 悬停查看某个格子的效果与邻接关系
  function inspectDailyCell(state, cellIdx) {
    const cell = state.board[cellIdx];
    if (!cell) return null;
    if (cell.zone === 'habit') {
      if (!cell.behavior) return { kind: 'empty', title: '外圈空位', text: '习惯池里的行为会随机落进外圈 12 格；池子越大，落位越密（最多 12 张）。', tone: 'info', adj: [] };
      const b = cell.behavior;
      const def = BEHAVIORS[b.id];
      const line = describeDailyBehavior(state, { uid: b.uid, id: b.id, tier: b.tier || 1, placedAt: cellIdx });
      const hDef = HABITS[b.id];
      let hTxt = '';
      if (def.positive && hDef) {
        hTxt = (state.habits || []).includes(b.id)
          ? `｜已养成习惯「${hDef.name}」：${hDef.desc}`
          : `｜习惯进度 ${habitTrackOf(state, b.id)}/${HABIT_NEED}（本回合 +${behaviorInteractions(state, cellIdx, b.id)}）`;
      }
      return { kind: 'behavior', title: `${def.icon} ${def.name}·F`, text: (line ? line.text : def.desc) + hTxt, tone: line ? line.tone : (def.positive ? 'gain' : 'bad'), adj: NEIGHBORS[cellIdx].filter(n => state.board[n].zone === 'course') };
    }
    if (cell.zone === 'method') {
      if (!cell.method) return { kind: 'empty', title: '方法空位', text: '四角方法槽：初始拥有错题本与课外阅读；三选一可能刷出「学习方法牌」，小卖部「学霸笔记」也能学新方法或升级（最多 4 个，Lv3 满级）。', tone: 'info', adj: [] };
      const m = METHODS[cell.method];
      const lv = methodLv(state, cell.method) || 1;
      const desc = state.phase === 'exam' ? m.examDesc(lv) : m.dailyDesc(lv);
      return { kind: 'method', title: `${m.icon} ${m.name} Lv${lv}`, text: desc, tone: 'info', adj: NEIGHBORS[cellIdx].filter(n => state.board[n].zone === 'course') };
    }
    if (cell.kind === 'course' || cell.kind === 'play') {
      const summary = computeDaily(state);
      const info = summary.cellInfo[cellIdx];
      const adj = NEIGHBORS[cellIdx].filter(n => state.board[n].zone === 'habit' && state.board[n].behavior);
      return { kind: cell.kind, title: info ? info.title : '', text: info ? info.text : '', tone: info ? info.tone : 'info', adj };
    }
    return null;
  }

  // ============ 考试局 ============
  function weightedSubjectPick(weights, rng) {
    const total = SUBJECT_IDS.reduce((s, k) => s + Math.max(0, weights[k] || 0), 0);
    if (total <= 0) return null;
    let x = rng() * total;
    for (const k of SUBJECT_IDS) {
      x -= Math.max(0, weights[k] || 0);
      if (x <= 0) return k;
    }
    return SUBJECT_IDS[0];
  }

  // 摇一次考试盘面：中央 9 道题随机落位 + 答题池里的答题行为随机落进外圈
  // V9：难度爬坡——考试越到后面题目基础分越高（0.7 → 1.3），满分更晚封顶
  const EXAM_WEEK_BASE = (round) => 0.5 + 0.1 * (Math.max(1, round) - 1);
  function spinExamBoard(state, rng, events) {
    events = events || [];
    state.board = makeBoard(state.methods);
    state.roundNotes = [];
    const subs = state.examSubjects || ['chinese', 'math', 'english'];
    const weights = {};
    for (const s of subs) {
      if (state.exam.full[s]) weights[s] = 0;
      else weights[s] = s === 'math' ? BOSS_MATH_WEIGHT : 1;
    }
    const weekBase = EXAM_WEEK_BASE(state.round) * (state.mockEvent && state.mockEvent.id === 'mockStar' ? 1.2 : 1);
    for (const idx of CENTER_IDX) {
      const cell = state.board[idx];
      const subject = weightedSubjectPick(weights, rng);
      if (!subject) { cell.kind = 'empty'; cell.content = null; continue; }
      const types = QUESTION_TYPES.filter(q => q.subject === subject);
      const qt = pickOne(types, rng);
      cell.kind = 'question';
      cell.content = subject;
      cell.question = { id: qt.id, subject: qt.subject, name: qt.name, base: r1(qt.base * weekBase), simple: !!qt.simple, hard: !!qt.hard, calc: !!qt.calc, icon: SUBJECTS[qt.subject].icon };
    }
    landBehaviors(state, rng); // B27 随机落位制
    return events;
  }

  function setupExamRound(state, rng) {
    spinExamBoard(state, rng, []);
    state.settled = false;
    state.lastSummary = null;
    state.lastSteps = null;
    state.spin = (state.spin || 0) + 1;
    return [];
  }

  function startExam(state, rng) {
    const events = [{ type: 'examStart' }];
    const unit = unitOf(state);
    state.phase = 'exam';
    state.round = 1;
    state.maxRound = unit.weeks || 6;
    state.examType = unit.examType || 'final';
    state.examSubjects = examSubjectsOf(state, unit);
    // V11 R11-3：满分口径随考试周数缩放（6 周基准；34 回合压缩后 1/2/3 周考试的 ratio 判定不机械缩水）
    state.examFull = state.examSubjects.length * FULL_SCORE * ((unit.weeks || 6) / 6);
    // V9：考前休整——脑力 +10 / 体力 +5 / 压力 -5
    state.stats.brain = clamp(r1(state.stats.brain + 10), 0, 100);
    state.stats.stamina = clamp(r1(state.stats.stamina + 5), 0, 100);
    state.stats.stress = clamp(r1(state.stats.stress - 5), 0, 100);
    state.sessionLog = [];
    state.usedClearing = false;
    state.shop = null;
    state.settled = false;
    state.awaitingOffer = false;
    state.offer = null;
    state.awaitingHabitOffer = false;
    state.habitOffer = null;
    state.lastSummary = null;
    state.lastSteps = null;
    state.hand = [];
    state.examPrepUsed = false;
    state.sprintSubject = null;
    // 0.6 负面事件：考场紧张——压力>70 时首回合答题池全部变「紧张」
    let startPool = EXAM_START_POOL.slice();
    if (state.stats.stress > 70) startPool = startPool.map(id => (id === 'review' || id === 'check' || id === 'focus') ? 'nervous' : id);
    // V9 模考事件（§九）：模考局 12% 黑马（本场题目 base ×1.2）/ 10% 失利（压力 +8）
    if ((unit.examType === 'mock') && state.rng) { /* noop（占位说明：rng 在下方 setupExamRound 传递） */ }
    if (unit.examType === 'mock') {
      const roll = (rng ? rng() : Math.random());
      if (roll < 0.12) { state.mockEvent = { id: 'mockStar', name: '模考黑马', mult: 1.2 }; }
      else if (roll < 0.22) { state.mockEvent = { id: 'mockFail', name: '模考失利', stress: 8 }; state.stats.stress = clamp(r1(state.stats.stress + 8), 0, 100); }
      else state.mockEvent = null;
      if (state.mockEvent) events.push({ type: 'mockEvent', mock: state.mockEvent });
    } else state.mockEvent = null;
    const scores = {}, full = {}, rawBy = {};
    for (const s of state.examSubjects) { scores[s] = 0; full[s] = false; rawBy[s] = 0; }
    state.exam = {
      sprintSubject: null,
      sprintMult: 1.1,
      examType: state.examType,
      subjects: state.examSubjects.slice(),
      scores,
      full,
      answered: 0,
      finished: false,
      total: 0,
      rawTotal: 0,
      rawBySubject: rawBy,
      pool: startPool.map(id => ({ uid: 'a' + (state.nextUid++), id }))
    };
    if (state.stats.stress > 70) events.push({ type: 'examNervous' });
    events.push(...setupExamRound(state, rng));
    return events;
  }

  function statMods(st) {
    return {
      brain: r2(Math.max(0.5, st.brain / 50)), // V9：脑力惩罚下限 0.5（防低脑力全程考试残废）
      mood: st.mood >= ((st.track || []).includes('history') ? 60 : 70) ? 1.2 : (st.mood < ((st.track || []).includes('history') ? 25 : 30) ? 0.8 : 1.0), // V11 R11-1 选科分叉：历史生心情阈值放宽（调用方传整个 state，st.track 可用）
      stress: st.stress > 70 ? ((st.burnout || 0) >= 3 ? 0.9 : 0.8) : 1.0, // V12 平衡微调：透支状态「卷王意志」——stress 惩罚减半（带病上阵）
      stamina: st.stamina < 30 ? ((st.burnout || 0) >= 3 ? 0.9 : 0.8) : 1.0 // 同上
    };
  }
  // 考试属性修正（含「均衡发展」性格 +5% 与负面习惯折扣）
  function examStat(state) {
    const stSnap = Object.assign({}, state.stats);
    if ((state.negativeHabits || []).includes('fidget')) stSnap.brain = r1(stSnap.brain * 0.95);
    const sm = statMods(stSnap);
    const bal = getPersonalities(state).some(p => p.id === 'balanced') ? 1.05 : 1;
    return { sm, bal, statMod: sm.brain * sm.mood * sm.stress * sm.stamina * bal };
  }
  // 学习方法对某科题目的得分乘数（含「特长生」性格 +15% 方法效果）
  function examMethod(state, subject) {
    const power = methodPower(state);
    const lvKewai = methodLv(state, 'kewai'), lvMind = methodLv(state, 'mindmap'), lvPomo = methodLv(state, 'pomodoro');
    const lvContest = methodLv(state, 'contest'), lvMorning = methodLv(state, 'morning'), lvPolya = methodLv(state, 'polya');
    let mult = 1; const notes = [];
    if (lvPomo) { const m = 1 + (0.04 + 0.015 * (lvPomo - 1)) * power; mult *= m; notes.push(`⏱️番茄钟×${m.toFixed(3)}`); }
    if (subject === 'chinese' || subject === 'english') {
      if (lvKewai) { const m = 1 + (0.15 + 0.02 * (lvKewai - 1)) * power; mult *= m; notes.push(`📗课外阅读×${m.toFixed(2)}`); }
    }
    if (subject === 'chinese' && lvMorning) { const m = 1 + (0.15 + 0.04 * (lvMorning - 1)) * power; mult *= m; notes.push(`☀️晨读计划×${m.toFixed(2)}`); }
    if (subject === 'math') {
      if (lvPolya) { const m = 1 + (0.10 + 0.03 * (lvPolya - 1)) * power; mult *= m; notes.push(`📐解题四步法×${m.toFixed(2)}`); }
      if (lvMind) { const m = 1 + (0.08 + 0.03 * (lvMind - 1)) * power; mult *= m; notes.push(`🧭思维导图×${m.toFixed(2)}`); }
      if (lvContest) { const m = 1 + (0.15 + 0.04 * (lvContest - 1)) * power; mult *= m; notes.push(`🏆竞赛训练×${m.toFixed(2)}`); }
    }
    return { mult, notes };
  }

  // 考试结算：先处理外圈落位的答题行为（按格子顺序，决定邻接题目、体力/压力副作用），再逐题算分
  function computeExamRound(state, rng) {
    rng = rng || Math.random;
    const st = state.stats;
    const es = examStat(state);
    const sm = es.sm;
    const statMod = es.statMod;
    const pers = getPersonalities(state);
    // 0.6：崩溃边缘（压力>85）思考减半；冲刺单科基础 ×1.1
    const thinkingMult = (1 + state.thinking / 100) * (st.stress > 85 ? 0.5 : 1);
    const logicMult = 1 + (state.logic || 0) / 200; // §7.2：题型 ×(1+逻辑/200)
    const sprintSubject = state.exam.sprintSubject || null;
    const tempScores = { ...state.exam.scores };
    const answers = [];
    const lines = [];
    let dStamina = 0, dStress = 0;
    const gainBySubject = {}, rawBySubject = {};
    for (const s of state.examSubjects) { gainBySubject[s] = 0; rawBySubject[s] = 0; }
    let rawTotal = 0;

    const qCells = CENTER_IDX.filter(i => state.board[i].kind === 'question');
    const qMap = {};
    for (const qc of qCells) qMap[qc] = { idx: qc, mult: 1, skip: false, notes: [], checkHit: false, checkTried: false, checkP: 0 };
    let staminaLeft = st.stamina;
    const behaviorInfos = [];

    for (const idx of HABIT_IDX) {
      const b = state.board[idx].behavior;
      if (!b) continue;
      const def = ANSWER_BEHAVIORS[b.id];
      const affected = NEIGHBORS[idx].filter(n => qMap[n]);
      const info = { idx, id: b.id, name: def.name, icon: def.icon, kind: def.kind, affected: affected.slice(), triggered: false, note: '' };
      if (!affected.length) { info.note = '未邻接题目，未触发'; behaviorInfos.push(info); continue; }
      if (b.id === 'review') {
        if (staminaLeft >= 1) {
          staminaLeft -= 1; dStamina -= 1; info.triggered = true;
          for (const qc of affected) {
            const q = state.board[qc].question;
            const m = q.id === 'yingyong' ? 1.2 * 1.1 : 1.2;
            qMap[qc].mult *= m; qMap[qc].notes.push(`🔍审题×${m.toFixed(2)}`);
          }
          info.note = `邻接 ${affected.length} 题，体力 -1`;
        } else info.note = '体力不足，未能审题';
      } else if (b.id === 'check') {
        if (staminaLeft >= 1) {
          staminaLeft -= 1; dStamina -= 1; info.triggered = true;
          let hits = 0;
          for (const qc of affected) {
            const q = state.board[qc].question;
            const p = q.calc ? 0.5 : 0.3;
            qMap[qc].checkTried = true; qMap[qc].checkP = p;
            if (rng() < p) {
              qMap[qc].mult *= 1.25; qMap[qc].checkHit = true; qMap[qc].notes.push('✅检查×1.25');
              // V11 R11-1 选科分叉：物理生 check 数学题命中 +15%（与 gd compute_exam_round 同构——原只在悬停预览实现，实际计分漏写，B21 排查补齐）
              if (q.subject === 'math' && (state.track || []).includes('physics')) { qMap[qc].mult *= 1.15; qMap[qc].notes.push('🧭 物理生·检查强化 ×1.15'); }
              hits += 1;
            }
          }
          info.note = `邻接 ${affected.length} 题，重算命中 ${hits} 题，体力 -1`;
        } else info.note = '体力不足，未能检查';
      } else if (b.id === 'focus') {
        info.triggered = true;
        for (const qc of affected) { qMap[qc].mult *= 1.3; qMap[qc].notes.push('🎯专注×1.30'); }
        const allHard = affected.every(qc => state.board[qc].question.hard);
        const stress = allHard ? 0.5 : 1; dStress += stress;
        info.note = `邻接 ${affected.length} 题（×1.3），压力 +${stress}${allHard ? '（全是难题）' : ''}`;
      } else if (b.id === 'guess') {
        info.triggered = true;
        for (const qc of affected) { qMap[qc].mult *= 0.6; qMap[qc].notes.push('🎲蒙题×0.60'); }
        info.note = `邻接 ${affected.length} 题（×0.6）`;
      } else if (b.id === 'nervous') {
        info.triggered = true;
        for (const qc of affected) { qMap[qc].mult *= 0.8; qMap[qc].notes.push('😰紧张×0.80'); }
        const allSimple = affected.every(qc => state.board[qc].question.simple);
        const stress = allSimple ? 0.5 : 1; dStress += stress;
        info.note = `邻接 ${affected.length} 题（×0.8），压力 +${stress}${allSimple ? '（全是简单题）' : ''}`;
      } else if (b.id === 'skip') {
        info.triggered = true;
        let target = affected[0];
        for (const qc of affected) if (state.board[qc].question.base > state.board[target].question.base) target = qc;
        qMap[target].skip = true; qMap[target].notes.push('⏭️跳过');
        dStamina += 1; staminaLeft += 1;
        info.skipTarget = target;
        info.note = `跳过邻接题目中基础分最高的一题（${state.board[target].question.name}），体力 +1`;
      }
      behaviorInfos.push(info);
    }

    for (const qc of qCells) {
      const cell = state.board[qc];
      const q = cell.question;
      const sub = SUBJECTS[q.subject];
      const lvlIdx = levelOfExp(state.exp[q.subject]);
      const kCoeff = LEVELS[lvlIdx].coeff;
      const em = examMethod(state, q.subject);
      let methodMult = em.mult;
      const methodNotes = em.notes;
      const lvMetaE = methodLv(state, 'metacog');
      if (lvMetaE) { const m = 1 + 0.02 + 0.01 * lvMetaE; methodMult *= m; methodNotes.push(`🪞元认知×${m.toFixed(2)}`); }
      const hm = examHabit(state, q.subject);
      const habitMult = hm.mult;
      const habitNotes = hm.notes;
      const qm = qMap[qc];
      const behaviorMult = qm.skip ? 0 : qm.mult;
      const sprintMult = state.exam.sprintMult || 1.1;
      const sprint = sprintSubject === q.subject ? sprintMult : 1;
      const raw = r1(q.base * sprint * kCoeff * thinkingMult * logicMult * statMod * methodMult * habitMult * behaviorMult);
      const remaining = Math.max(0, r1(FULL_SCORE - tempScores[q.subject]));
      const gain = r1(Math.min(raw, remaining));
      tempScores[q.subject] = r1(Math.min(FULL_SCORE, tempScores[q.subject] + gain));
      gainBySubject[q.subject] = r1(gainBySubject[q.subject] + gain);
      rawBySubject[q.subject] = r1(rawBySubject[q.subject] + raw);
      rawTotal = r1(rawTotal + raw);

      answers.push({
        cellIdx: qc, subject: q.subject, q, behaviors: qm.notes.slice(), skip: qm.skip, checkHit: qm.checkHit, checkTried: qm.checkTried,
        base: q.base, kCoeff, thinkingMult: r2(thinkingMult), statMod: r2(statMod), methodMult: r2(methodMult), methodNotes: methodNotes.slice(), habitMult: r2(habitMult), habitNotes: habitNotes.slice(), behaviorMult: r2(behaviorMult),
        raw, gain, capped: raw > gain + 1e-9
      });

      if (qm.skip) {
        lines.push({ type: 'behavior', value: 0, text: `⏭️ ${sub.icon} ${sub.name}·${q.name}：邻接「跳过」，放弃作答记 0 分`, tone: 'bad' });
      } else {
        const factors = [sprint !== 1 ? '基础 ' + q.base + ' 🎒冲刺×1.10' : `基础 ${q.base}`, `等级 ×${kCoeff.toFixed(2)}`, `思考 ×${thinkingMult.toFixed(2)}`, `属性 ×${statMod.toFixed(2)}`];
        if (methodMult !== 1) factors.push(`方法 ${methodNotes.join(' ')} ×${methodMult.toFixed(2)}`);
        if (habitMult !== 1) factors.push(`习惯 ${habitNotes.join(' ')} ×${habitMult.toFixed(3)}`);
        if (qm.notes.length) factors.push(`行为 ${qm.notes.join(' ')} = ×${qm.mult.toFixed(2)}`);
        let t = `${sub.icon} ${sub.name}·${q.name}：${factors.join(' × ')} = ${raw.toFixed(1)} 分`;
        if (gain < raw) t += ` → 封顶 +${gain.toFixed(1)}`;
        else t += ` → +${gain.toFixed(1)}`;
        lines.push({ type: 'course', subject: q.subject, value: gain, cellIdx: qc, text: t, tone: gain > 0 ? 'gain' : 'bad' });
      }
    }

    for (const info of behaviorInfos) {
      const isNeg = info.kind === 'negative';
      lines.push({ type: 'behavior', value: 0, text: `${info.icon} ${info.name}：${info.note}`, tone: info.triggered ? (isNeg ? 'bad' : 'gain') : 'info' });
    }

    for (const s of state.examSubjects) {
      if (state.exam.scores[s] < FULL_SCORE && tempScores[s] >= FULL_SCORE) {
        lines.push({ type: 'event', text: `🎉 ${SUBJECTS[s].name}已达满分 ${FULL_SCORE}，之后不再刷新${SUBJECTS[s].name}题！`, tone: 'hobby' });
      }
    }

    // 元认知复盘：每场 1 次（首周触发）——把已答题目中等级系数最低的一题重算 ×1.25
    const lvMetaD = methodLv(state, 'metacog');
    if (lvMetaD && state.round === 1) {
      let low = null;
      for (const a of answers) { if (a.skip) continue; if (!low || a.kCoeff < low.kCoeff) low = a; }
      if (low) {
        const bonus = r1(low.raw * 1.25 - low.raw);
        const sub = low.subject;
        const remain = Math.max(0, r1(FULL_SCORE - tempScores[sub]));
        const add = r1(Math.min(bonus, remain));
        tempScores[sub] = r1(tempScores[sub] + add);
        gainBySubject[sub] = r1(gainBySubject[sub] + add);
        rawTotal = r1(rawTotal + bonus);
        low.methodNotes.push('🪞复盘重算×1.25');
        low.raw = r1(low.raw * 1.25);
        low.gain = r1(low.gain + add);
        lines.push({ type: 'method', text: `🪞 元认知复盘：${SUBJECTS[sub].name}·${low.q.name} 重算 ×1.25（+${add.toFixed(1)}）`, tone: 'gain' });
      }
    }

    const totalBefore = r1(state.exam.total);
    const totalGain = r1(state.examSubjects.reduce((t, s) => t + (gainBySubject[s] || 0), 0));
    return {
      round: state.round, answers, behaviors: behaviorInfos, lines, gainBySubject, totalGain, totalBefore,
      rawBySubject, rawTotal, rawGainBySubject: { ...rawBySubject },
      totalAfter: r1(totalBefore + totalGain),
      statDelta: { stamina: r1(dStamina), stress: r1(dStress) },
      statMod: r2(statMod), statMods: sm, thinkingMult: r2(thinkingMult)
    };
  }

  function applyExam(state, summary) {
    const subs = state.examSubjects;
    for (const s of subs) {
      state.exam.scores[s] = r1(clamp(state.exam.scores[s] + (summary.gainBySubject[s] || 0), 0, FULL_SCORE));
      if (state.exam.scores[s] >= FULL_SCORE - 1e-9) {
        state.exam.scores[s] = FULL_SCORE;
        state.exam.full[s] = true;
      }
    }
    state.exam.total = r1(subs.reduce((t, s) => t + state.exam.scores[s], 0));
    state.exam.rawTotal = r1((state.exam.rawTotal || 0) + summary.rawTotal);
    for (const s of subs) state.exam.rawBySubject[s] = r1((state.exam.rawBySubject[s] || 0) + (summary.rawBySubject[s] || 0));
    state.exam.answered += summary.answers.length;
    state.stats.stamina = clamp(r1(state.stats.stamina + summary.statDelta.stamina), 0, 100);
    state.stats.stress = clamp(r1(state.stats.stress + summary.statDelta.stress), 0, 100);
    if (subs.every(s => state.exam.full[s])) state.exam.finished = true;
    state.exam.sprintSubject = null;
    summary.totalAfter = state.exam.total;
    summary.fullNow = subs.filter(s => state.exam.full[s]);
    summary.allFull = subs.every(s => state.exam.full[s]);
  }

  // 单题期望得分（检查按期望乘数折算；用于悬停预览，不消耗 rng）
  function previewExamQuestion(state, qCellIdx) {
    const cell = state.board[qCellIdx];
    if (!cell || cell.kind !== 'question') return null;
    const q = cell.question;
    const st = state.stats;
    const es = examStat(state);
    const statMod = es.statMod;
    const thinkingMult = (1 + state.thinking / 100) * (st.stress > 85 ? 0.5 : 1);
    const kCoeff = LEVELS[levelOfExp(state.exp[q.subject])].coeff;
    const em = examMethod(state, q.subject);
    const methodMult = em.mult;
    const methodNotes = em.notes;
    const hm = examHabit(state, q.subject);
    let mult = 1, skip = false;
    const notes = [];
    let adjCount = 0;
    for (const n of NEIGHBORS[qCellIdx]) {
      const c = state.board[n];
      if (c.zone !== 'habit' || !c.behavior) continue;
      const bid = c.behavior.id;
      adjCount += 1;
      if (bid === 'review') { const m = q.id === 'yingyong' ? 1.2 * 1.1 : 1.2; mult *= m; notes.push(`🔍审题×${m.toFixed(2)}`); }
      else if (bid === 'check') { const p = q.calc ? 0.5 : 0.3; mult *= 1 + p * 0.25; notes.push(`✅检查期望×${(1 + p * 0.25).toFixed(2)}（${Math.round(p * 100)}%）`); if (q.subject === 'math' && (state.track || []).includes('physics')) { mult *= 1.15; notes.push('🧭 物理生·检查强化 ×1.15'); } }
      else if (bid === 'focus') { mult *= 1.3; notes.push('🎯专注×1.30'); }
      else if (bid === 'guess') { mult *= 0.6; notes.push('🎲蒙题×0.60'); }
      else if (bid === 'nervous') { mult *= 0.8; notes.push('😰紧张×0.80'); }
      else if (bid === 'skip') {
        // 跳过会作用于它邻接题目中基础分最高的一题
        const aff = NEIGHBORS[n].filter(m => state.board[m].kind === 'question');
        let target = aff[0];
        for (const m of aff) if (state.board[m].question.base > state.board[target].question.base) target = m;
        if (target === qCellIdx) { skip = true; notes.push('⏭️跳过（本题基础分最高）'); }
      }
    }
    const behMult = skip ? 0 : mult;
    const raw = r1(q.base * kCoeff * thinkingMult * statMod * methodMult * hm.mult * behMult);
    const remaining = Math.max(0, r1(FULL_SCORE - state.exam.scores[q.subject]));
    return {
      expected: r1(Math.min(raw, remaining)), raw, kCoeff, thinkingMult: r2(thinkingMult), statMod: r2(statMod),
      methodMult: r2(methodMult), methodNotes: methodNotes.slice(), habitMult: r2(hm.mult), habitNotes: hm.notes.slice(), behMult: r2(behMult), notes, skip, remaining: r1(remaining), adjCount
    };
  }

  // 悬停查看考试盘面某个格子（题目 / 答题行为）
  function inspectExamCell(state, cellIdx) {
    const cell = state.board[cellIdx];
    if (!cell) return null;
    if (cell.kind === 'question') {
      const q = cell.question, sub = SUBJECTS[q.subject];
      const pv = previewExamQuestion(state, cellIdx);
      const adj = NEIGHBORS[cellIdx].filter(n => state.board[n].zone === 'habit' && state.board[n].behavior);
      const qtip = `${sub.name}·${q.name}｜基础 ${q.base} 分` + (q.calc ? '｜计算题：检查重算率 50%' : '') + (q.hard ? '｜难题：专注只 +0.5 压力' : '') + (q.simple ? '｜简单题：紧张只 +0.5 压力' : '');
      return {
        kind: 'question', title: `${sub.icon} ${sub.name}·${q.name}`, text: qtip, tone: 'info', adj,
        preview: pv, subject: q.subject,
        notes: pv.notes
      };
    }
    if (cell.zone === 'habit') {
      if (!cell.behavior) return { kind: 'empty', title: '外圈空位', text: '答题池里的答题行为会随机落进外圈 12 格；邻接的题目会被它影响（最多 12 张落位）。', tone: 'info', adj: [] };
      const def = ANSWER_BEHAVIORS[cell.behavior.id];
      const adj = NEIGHBORS[cellIdx].filter(n => state.board[n].kind === 'question');
      return { kind: 'behavior', title: `${def.icon} ${def.name}`, text: def.desc + `（当前邻接 ${adj.length} 道题${adj.length ? '' : '，未触发'}）`, tone: def.kind === 'positive' ? 'gain' : 'bad', adj };
    }
    if (cell.zone === 'method') {
      if (!cell.method) return { kind: 'empty', title: '方法空位', text: '四角方法槽：初始拥有错题本与课外阅读；三选一可能刷出「学习方法牌」，小卖部「学霸笔记」也能学新方法或升级（最多 4 个，Lv3 满级）。', tone: 'info', adj: [] };
      const m = METHODS[cell.method];
      const lv = methodLv(state, cell.method) || 1;
      return { kind: 'method', title: `${m.icon} ${m.name} Lv${lv}`, text: m.examDesc(lv), tone: 'info', adj: [] };
    }
    return null;
  }

  // ============ 回合流转 / 幸运房东式三选一 ============
  function drawOffer(state, rng, kind) {
    const weights = kind === 'exam' ? ANSWER_OFFER_W : BEHAVIOR_OFFER_W;
    const all = kind === 'exam' ? ANSWER_POOL : BEHAVIOR_POOL;
    const isPos = (b) => kind === 'exam' ? b.kind === 'positive' : !!b.positive;
    const pool = all.slice();
    const chosen = [];
    while (chosen.length < OFFER_COUNT && pool.length) {
      const total = pool.reduce((s, b) => s + (weights[b.id] || 10), 0);
      let x = rng() * total, pick = pool[pool.length - 1];
      for (const b of pool) { x -= (weights[b.id] || 10); if (x <= 0) { pick = b; break; } }
      chosen.push(pick);
      pool.splice(pool.indexOf(pick), 1);
    }
    if (chosen.length && !chosen.some(isPos)) {
      const posPool = all.filter(isPos);
      chosen[Math.floor(rng() * chosen.length)] = pickOne(posPool, rng);
    }
    // 学习方法牌：一定概率替换其中一张（'m:' 前缀区分）
    if (chosen.length && rng() < METHOD_OFFER_RATE) {
      const mOffer = drawMethodOffer(state, rng);
      if (mOffer) chosen[Math.floor(rng() * chosen.length)] = mOffer;
    }
    return chosen.map(b => (typeof b === 'string' ? b : b.id));
  }

  // 抽一张学习方法牌：未拥有的新方法优先（权重 10），已拥有未满级的可升级（权重 6）
  function drawMethodOffer(state, rng) {
    const owned = state.methods || [];
    const ownedMap = new Map(owned.map(m => [m.id, m.lv]));
    const canNew = owned.length < MAX_METHODS;
    const cands = [];
    for (const id of METHOD_ORDER) {
      const lv = ownedMap.get(id) || 0;
      if (lv === 0) { if (canNew) cands.push({ id, w: 10 }); }
      else if (lv < METHODS[id].maxLv) cands.push({ id, w: 6 });
    }
    if (!cands.length) return null;
    const total = cands.reduce((s, c) => s + c.w, 0);
    let x = rng() * total, pick = cands[cands.length - 1];
    for (const c of cands) { x -= c.w; if (x <= 0) { pick = c; break; } }
    return 'm:' + pick.id;
  }

  // 推进：日常→下一周；考试→下一周或出结果（0.6：无强制弹窗，商城由 UI 打开）
  function advance(state, rng) {
    const events = [];
    if (state.phase === 'daily') {
      if (state.round < state.maxRound) {
        state.round += 1;
        events.push(...setupDailyRound(state, rng));
        return { ok: true, events };
      }
      // 本日常局最后一周已结算 → 进入下一日常局 / 期末
      events.push(...endDaily(state, rng));
      return { ok: true, events };
    }
    if (state.phase === 'exam') {
      if (state.round < state.maxRound && !state.exam.finished) {
        state.round += 1;
        events.push(...setupExamRound(state, rng));
        return { ok: true, events };
      }
      // 考试局结束 → 下一 unit（多考试局学段：mock→mock→gaokao）/ 学段收尾
      const stg = stageOf(state);
      const nextIdx = (state.unitIndex || 0) + 1;
      if (nextIdx < stg.units.length) {
        state.unitIndex = nextIdx;
        const unit = stg.units[nextIdx];
        if (unit.kind === 'exam') {
          events.push(...startExam(state, rng));
        } else {
          state.phase = 'daily';
          events.push({ type: 'newDaily', dailyIndex: nextIdx });
          events.push(...startDaily(state, rng));
        }
        return { ok: true, events };
      }
      // 最后一个 unit 完成 → 学段收尾（期末/中考 → 选校；高考 → 结局）
      events.push(...finishStage(state));
      return { ok: true, events };
    }
    return { ok: false, error: '当前阶段无法推进' };
  }


  function settleRound(state, rng) {
    rng = rng || Math.random;
    if (state.settled) return { ok: false, error: '本周已经结算过了' };
    if (hasUnplacedNegative(state)) return { ok: false, error: '负向手牌必须放置后才能结算（正向可弃）' };
    if (state.phase === 'daily') {
      const events = [];
      accumulateHabits(state, events);
      accumulateNegativeHabits(state, events);
      const summary = computeDaily(state);
      evaluateQuest(state, summary, events);
      applyDaily(state, summary);
      checkMethodUnlocks(state, rng, events);
      checkLogicUnlocks(state, events);
      state.counters.weekClears = 0;
      state.lastSteps = settleSteps(state, summary); // B28：演出数据须在回池前捕获
      state.lastSummary = summary;
      state.settled = true;
      reclaimHand(state); // V11 R11-2：结算后手牌/盘上行为回池
      state.sessionLog.push({ round: state.round, title: `第 ${state.round} 周 · 课程周结算`, lines: summary.lines, summary: { totalExp: summary.totalExp, spGain: summary.spGain, statDelta: summary.statDelta, thinkingGain: summary.thinkingGain, gains: summary.gains } });
      // V12 R12-1 透支暗线：压力 ≥75 或体力 ≤30 的周 +1（封顶 7）
      if (state.stats.stress >= 65 || state.stats.stamina <= 35) state.burnout = Math.min(7, (state.burnout || 0) + 1); // V12 平衡微调：65/35（透支更可达）
      // V11 R11-6：每 4 周阶段周薪 +20（可预期收入；事件/商城补充）
      if (state.round % 4 === 0) {
        state.sp = r1(state.sp + 20);
        state.roundNotes.push({ type: 'event', text: '💰 阶段周薪 +20 积分（每 4 周发放）', tone: 'gain' });
      }
      if (state.round % SHOP_EVERY === 0) events.push({ type: 'shopHint' });
      return { ok: true, summary, events };
    }
    if (state.phase === 'exam') {
      const summary = computeExamRound(state, rng);
      applyExam(state, summary);
      state.lastSummary = summary;
      state.settled = true;
      reclaimHand(state); // V11 R11-2：结算后手牌/盘上行为回池
      state.sessionLog.push({ round: state.round, title: `第 ${state.round} 周 · 期末作答`, lines: summary.lines, summary: { totalGain: summary.totalGain, totalAfter: summary.totalAfter, gainBySubject: summary.gainBySubject, statDelta: summary.statDelta } });
      return { ok: true, summary, events: [] };
    }
    return { ok: false, error: '当前阶段无法结算' };
  }


  // 三选一：id 为 null 表示跳过；池子满 12 张时需带 replaceUid（替换掉池里的一张）。
  // 选完后自动推进（开商店 / 下一回合 / 出结果）
  function pickOffer(state, id, rng, replaceUid) {
    rng = rng || Math.random;
    if (!state.awaitingOffer) return { ok: false, error: '现在没有待选的行为牌' };
    const events = [];
    const pool = poolOf(state);
    if (id != null) {
      if (!state.offer || !state.offer.includes(id)) return { ok: false, error: '这张牌不在本次备选里' };
      // 学习方法牌：学会新方法 / 升级已有方法（不占池子位置）
      if (typeof id === 'string' && id.indexOf('m:') === 0) {
        const mid = id.slice(2);
        const mdef = METHODS[mid];
        if (!mdef) return { ok: false, error: '未知的学习方法' };
        const owned = state.methods || (state.methods = []);
        const cur = owned.find(x => x.id === mid);
        if (cur) {
          if (cur.lv >= mdef.maxLv) return { ok: false, error: '这个方法已经满级了' };
          cur.lv += 1;
          events.push({ type: 'methodUp', id: mid, lv: cur.lv });
        } else {
          if (owned.length >= MAX_METHODS) return { ok: false, error: '方法槽已满 4 个，只能升级已有方法' };
          owned.push({ id: mid, lv: 1 });
          events.push({ type: 'methodLearn', id: mid, lv: 1 });
        }
        state.awaitingOffer = false;
        state.offer = null;
        const mAdv = advance(state, rng);
        if (!mAdv.ok) return mAdv;
        events.push(...mAdv.events);
        return { ok: true, events };
      }
      let replaced = null;
      if (pool.length >= OUTER_SLOTS) {
        if (replaceUid == null) return { ok: false, needReplace: true, error: '池子已满 12 张，请选择要替换掉的一张' };
        const ridx = pool.findIndex(c => c.uid === replaceUid);
        if (ridx < 0) return { ok: false, error: '找不到要替换的行为' };
        replaced = pool[ridx];
        pool.splice(ridx, 1);
      }
      if (state.phase === 'daily') {
        pool.push({ uid: 'h' + (state.nextUid++), id, tier: 1 });
        events.push({ type: 'pick', kind: 'daily', id, replaced: replaced ? replaced.id : null });
      } else if (state.phase === 'exam') {
        pool.push({ uid: 'a' + (state.nextUid++), id });
        events.push({ type: 'pick', kind: 'exam', id, replaced: replaced ? replaced.id : null });
      } else return { ok: false, error: '当前阶段不能选牌' };
    } else {
      events.push({ type: 'skipOffer', kind: state.phase });
    }
    state.awaitingOffer = false;
    state.offer = null;
    const adv = advance(state, rng);
    if (!adv.ok) return adv;
    events.push(...adv.events);
    return { ok: true, events };
  }

  // 习惯三选一：id 为 null 表示跳过（已成熟的行为习惯保留资格，下次结算后再出现）
  function pickHabitOffer(state, id, rng) {
    rng = rng || Math.random;
    if (!state.awaitingHabitOffer) return { ok: false, error: '现在没有待选的习惯' };
    const events = [];
    if (id != null) {
      if (!state.habitOffer || !state.habitOffer.includes(id)) return { ok: false, error: '这个习惯不在本次备选里' };
      const hid = String(id).slice(2);
      const def = HABITS[hid];
      if (!def) return { ok: false, error: '未知的习惯' };
      if ((state.habits || []).includes(hid)) return { ok: false, error: '这个习惯已经养成了' };
      if (def.kind === 'behavior' && def.source) state.habitTrack[def.source] = 0;
      state.habits.push(hid);
      events.push({ type: 'habitAwaken', id: hid });
    } else {
      events.push({ type: 'skipHabit' });
    }
    state.awaitingHabitOffer = false;
    state.habitOffer = null;
    const adv = advance(state, rng);
    if (!adv.ok) return adv;
    events.push(...adv.events);
    return { ok: true, events };
  }

  function startDaily(state, rng) {
    const events = [];
    const unit = unitOf(state);
    state.phase = 'daily';
    state.round = 1;
    state.maxRound = unit.weeks || 8;
    state.sessionLog = [];
    state.shop = null;
    state.usedClearing = false;
    state.posDryStreak = 0;
    state.springTripActive = false;
    state.settled = false;
    state.awaitingOffer = false;
    state.offer = null;
    state.awaitingHabitOffer = false;
    state.habitOffer = null;
    state.lastSummary = null;
    state.lastSteps = null;
    state.hand = [];
    events.push(...setupDailyRound(state, rng));
    return events;
  }

  // 学段 units 推进：当前 unit 结束 → 下一 unit / 学段收尾（V9）
  function endDaily(state, rng) {
    const events = [];
    state.sessionLog.push({
      round: '转换', title: '本局结束',
      lines: [{ type: 'stat', text: '📚 知识经验、积分、背包与方法直接带入下一局；自然恢复改到学段结束（体力 +10 / 压力 -8 / 心情 +8）', tone: 'stat' }],
      summary: null
    });
    const stg = stageOf(state);
    const nextIdx = (state.unitIndex || 0) + 1;
    if (nextIdx < stg.units.length) {
      state.unitIndex = nextIdx;
      const unit = stg.units[nextIdx];
      // V11 R11-3：高三日常第 4 周结束 → 一模选择事件卡（每经过一次触发一次，留级重开亦然；零 rng）
      if (state.stageId === 'senior_y3' && nextIdx === 1) events.push(yimoCardEvent());
      if (unit.kind === 'exam') {
        events.push(...startExam(state, rng));
      } else {
        state.phase = 'daily';
        events.push({ type: 'newDaily', dailyIndex: nextIdx });
        events.push(...startDaily(state, rng));
      }
      return events;
    }
    // units 用完 → 学段收尾：出报告（含 exam 结果或日常汇总），phase='result'
    events.push(...finishStage(state));
    return events;
  }

  // 学段收尾：生成报告并置 phase='result'；after.type 决定 app 下一动作（stage/school/ending）
  function finishStage(state) {
    const events = [];
    const stg = stageOf(state);
    const unit = stg.units[(state.unitIndex || 0)];
    if (unit && unit.kind === 'exam' && state.phase === 'exam') {
      state.result = computeResult(state);
      events.push({ type: 'examFinished', result: state.result });
      if ((unit.examType === 'gaokao') && typeof computeEnding === 'function') {
        // ending 由 app 层带 meta 调用（computeEnding 需 meta 上下文）
        state.stageAfter = 'ending';
      }
    } else {
      state.result = stageReport(state);
      events.push({ type: 'stageFinished', result: state.result });
    }
    state.phase = 'result';
    state.stageAfter = stg.after ? stg.after.type : 'stage';
    state.shop = null;
    return events;
  }

  // ============ V9 选校节点（V10：仅中考后升高中 §8.2 高中 6 档） ============
  function schoolGateOf(state) {
    const after = stageOf(state).after;
    return after && after.type === 'school' ? after.gate : null;
  }
  function schoolTableOf(state) {
    return schoolGateOf(state) === 'senior' ? SENIOR_TIERS : null;
  }
  function schoolOptions(state, discount) {
    const table = schoolTableOf(state);
    if (!table) return [];
    const r = state.result || {};
    const total = r.total || 0, full = r.full || (r.examSubjects ? r.examSubjects.length * FULL_SCORE : 0);
    const bailPutong = !!(state.makeupBail && state.makeupFrom === 'zhongkao'); // V12 B22：中考补考保底普高（startMakeupExam 设计意图落地——补考不过也有学上，防软锁）
    return table.map(t => {
      const need = r1((t.minRatio || 0) * full * (1 - (discount || 0)));
      const kIdx = {};
      getKnowledge(state).forEach(x => { kIdx[x.subject] = x.idx; });
      const reqOk = tierReqMet(state, t, kIdx);
      const bailed = bailPutong && t.id === 's_putong';
      return { id: t.id, name: t.name, icon: t.icon, rank: t.rank, need, total, meetScore: total >= need || bailed, meetReq: reqOk, eligible: (total >= need || bailed) && reqOk, bonus: t.bonus, feature: t.feature, gives: t.gives, bailed };
    }).sort((a, b) => b.rank - a.rank);
  }
  function chooseSchool(state, schoolId, discount) {
    const opts = schoolOptions(state, discount);
    const t = opts.find(o => o.id === schoolId);
    if (!t) return { ok: false, error: '没有这所学校' };
    if (!t.eligible) return { ok: false, error: '未达到该校门槛（总分/单科/属性）' };
    const def = schoolTableOf(state).find(x => x.id === schoolId);
    state.schoolId = schoolId;
    state.schoolName = def.name;
    state.schoolBonus = def.bonus || {};
    return { ok: true, school: def, events: [{ type: 'schoolChosen', id: schoolId, name: def.name }] };
  }
  // ============ V9 高中选科（§8.3）：3+1+2，物/史二选一 ============
  const TRACK_POOL = ['physics', 'history', 'chemistry', 'politics', 'biology', 'geography'];
  function validateTrack(track) {
    if (!Array.isArray(track) || track.length !== 3) return { ok: false, error: '需选择 3 门科目' };
    const seen = new Set();
    for (const s of track) {
      if (!TRACK_POOL.includes(s)) return { ok: false, error: `不可选科目：${s}` };
      if (seen.has(s)) return { ok: false, error: '科目重复' };
      seen.add(s);
    }
    if (track.includes('physics') && track.includes('history')) return { ok: false, error: '物理与历史只能二选一（3+1+2）' };
    return { ok: true };
  }
  // 选科：senior_y2 进入时免费；senior_y2/y3 内调整 1 次消耗 20 积分
  function setTrack(state, track) {
    const v = validateTrack(track);
    if (!v.ok) return v;
    const stg = stageOf(state);
    if (!stg.trackChoose) return { ok: false, error: '本学段不能选科' };
    if (state.track && state.track.length) {
      if (state.trackChanged) return { ok: false, error: '调整机会已用完' };
      if (state.sp < 20) return { ok: false, error: '调整选科需 20 积分' };
      state.sp -= 20;
      state.trackChanged = true;
    }
    state.track = track.slice(0, 3);
    return { ok: true, track: state.track.slice(), events: [{ type: 'trackSet', track: state.track.slice() }] };
  }

  // ============ V9 高考后简化结局（§11） ============
  // 学力：知识总等级 + 思考 + 逻辑（0-100）
  function computeAcademic(state) {
    const know = getKnowledge(state);
    const idxSum = know.reduce((t, k) => t + k.idx, 0); // 0-54（9 科 × S6）
    return clamp(Math.round(idxSum * 1.6 + state.thinking * 0.3 + (state.logic || 0) * 0.3), 0, 100);
  }
  // 结局评分（§11.2）：lifeScore 0-100
  function computeLifeScore(state, uniRank) {
    const uniW = [0, 22, 30, 36, 40][clamp(uniRank || 0, 0, 4)] || 20; // 大学档位权重 ×40
    const academic = computeAcademic(state);
    const habitN = (state.habits || []).length;
    const pers = getPersonalities(state).map(p => p.id);
    const persMatch = pers.includes('balanced') ? 80 : (pers.length ? 60 : 30);
    const negN = (state.negativeHabits || []).length;
    const negPenalty = clamp(negN * 20, 0, 60);
    const trackMatch = (Array.isArray(state.track) && state.track.length === 3) ? 100 : 40;
    return clamp(Math.round(uniW + academic * 0.28 + habitN * 1.3 + persMatch * 0.1 + (100 - negPenalty) * 0.1 + trackMatch * 0.05), 0, 100);
  }
  // 结局判定（优先序：重蹈覆辙 → 判官好评 → 满分 → 国际 → 特长 → 翻盘 → 均衡 → 普通）
  function computeEnding(state, meta) {
    const m = meta || {};
    const r = state.result || {};
    const uni = r.tier || {};
    const academic = computeAcademic(state);
    const habitN = (state.habits || []).length;
    const negN = (state.negativeHabits || []).length;
    const pers = getPersonalities(state).map(p => p.id);
    const stable = state.stats.stress < 55 && state.stats.mood >= 55;
    // V12 R12-2 结局矩阵：身心态三档（透支/健康/勉强）——透支=burnout 曾达 4 或负面 ≥2；健康=压力≤50 且心情≥55 且有爱好或同学羁绊
    const burnoutEver = (state.burnout || 0) >= 3 || negN >= 3; // B27 平衡：随机落位下负向累积加快，阈值 2→3 // V12 平衡微调：阈值 4→3
    const healthy = state.stats.stress <= 50 && state.stats.mood >= 55 && ((state.hobbies || []).length > 0 || (state.counters.classBond || 0) >= 3);
    const mindset = burnoutEver ? 'burnout' : (healthy ? 'healthy' : 'struggle');
    let lifeScore = computeLifeScore(state, uni.rank);
    const highRuns = (m.highUniRuns || 0) + ((uni.rank || 0) >= 3 ? 1 : 0);
    const retainedN = Math.max(state.retainedThisLife || 0, m.retainedThisLife || 0);
    // V12 R12-2 原型匹配度：身心态与人生结果的贴合度 ±8（压低大学单轴，≥20% 影响面）
    lifeScore = clamp(lifeScore + (mindset === 'healthy' ? 8 : mindset === 'burnout' ? -8 : 0), 0, 100);
    let id;
    if (state.makeupBail && (uni.rank || 0) === 0) id = 'zhuanke'; // V11 R11-3：高考补考不过 → 保底专科
    else if (mindset === 'burnout' && (uni.id === 'u_top' || uni.id === 'u_intl')) id = 'burnoutTop'; // 功成身病（顶尖+透支——题材真正的重蹈覆辙）
    else if (mindset === 'burnout' && (uni.id === 'u_985' || uni.id === 'u_zhongdian')) id = 'layoff'; // 优等生的裁员信（B34：985 或重点 + 透支）
    else if (mindset === 'burnout') id = 'burnoutDead'; // V12 平衡微调：又倒在工位·普通社畜版（题材本义：前世即普通社畜猝死）
    else if (retainedN >= 2 || academic < 16 || negN >= 3) id = 'relapse'; // 肄业档（留级过多/学力过低/负面过重）
    else if (mindset === 'healthy' && uni.id === 'u_putong' && habitN >= 4) id = 'smallJoy'; // 小确幸（普通+健康——准点下班的普通本科不再是兜底）
    else if (highRuns >= 2 || lifeScore >= 95) id = 'judge';
    else if ((uni.id === 'u_top' || uni.id === 'u_intl') && academic >= 66 && habitN >= 5 && state.stats.stress < 60 && state.stats.mood >= 50) id = 'perfect'; // B34 调宽：72/6/55/55 → 66/5/60/50
    else if (uni.id === 'u_intl' && levelOfExp(state.exp.english) >= 3 && (state.hobbies || []).length) id = 'intl'; // V12 B20：英语降 C 档(3)——对齐 s_guoji/intl 档位 req（B 档 sim 边缘不可达）
    else if (uni.id === 'u_teyi' && ((state.hobbies || []).length || state.stats.stamina >= 70)) id = 'specialty';
    else if ((uni.id === 'u_985' || uni.id === 'u_zhongdian') && habitN >= 4 && ((m.schoolJump || false) || retainedN === 1)) id = 'comeback'; // V12 B20：+留级 1 次仍上重点=单世逆袭（schoolJump=多世跳校）
    else if (uni.id === 'u_zhongdian' && pers.includes('balanced')) id = 'balanced';
    else id = 'ordinary';
    const def = D.endings.endings[id];
    return {
      id, name: def.name, icon: def.icon, rank: def.rank, text: def.text, art: def.art,
      sysLine: def.sysLine, past: def.past, cond: def.cond,
      // R7：epilogue 尾声幕数据（纯表现层，零 rng；%d 由渲染层替换下一世代号）
      epilogue: def.epilogue,
      lifeScore, academic, habitN, negN, uni: uni.id || 'none', uniName: uni.name || '—',
      nextGap: clamp(100 - lifeScore, 0, 100),
      track: (state.track || []).slice(), personalities: pers,
      stats: { ...state.stats }, knowledge: getKnowledge(state), thinking: r1(state.thinking), logic: r1(state.logic || 0)
    };
  }

  function schoolFeature(state) {
    const id = state.schoolId;
    return {
      courseBonus: (id === 's_zhongdian') ? 1 : 0,
      weightMod: (id === 's_wenke' ? { chinese: 1.3, english: 1.3 } : (id === 's_lique' ? { math: 1.3, physics: 1.3 } : null))
    };
  }

  // 无考试学段（高一/高二）的学段报告：知识等级 + 属性 + 思考概览
  const STAGE_REPORT_TIER = { id: 'report', rank: 1, name: '学段报告', stamp: '进行中', desc: '本学段无考试，直接升学' };
  // V12 R12-3：关系记忆回收（学段末日志行由 app 结算展示——此处提供文案函数）
  function bondMemoryLine(state) {
    const bond = (state.counters && state.counters.classBond) || 0;
    const m0 = (state.mateNames || ['林小雨'])[0];
    return '💌 同学记忆：与 ' + m0 + ' 的羁绊 ' + bond + ' 段——这些名字会跟你走进下一世。';
  }
  function stageReport(state) {
    const know = getKnowledge(state);
    const knowMap = {};
    for (const k of know) knowMap[k.subject] = k;
    return {
      stageReport: true, tier: STAGE_REPORT_TIER, nextTier: null, total: null, scores: null, fullScore: FULL_SCORE, knowledge: knowMap,
      stats: { ...state.stats }, thinking: r1(state.thinking), spLeft: state.sp,
      habits: (state.habits || []).slice(), methods: (state.methods || []).map(m => ({ ...m })),
      hobbies: (state.hobbies || []).slice(), personalities: getPersonalities(state).map(p => p.id),
      items: [], answered: 0, examRounds: 0, rawTotal: 0, rawBySubject: {}
    };
  }


  // 结算后由主按钮调用（0.6：无待选弹窗）
  function nextRound(state, rng) {
    rng = rng || Math.random;
    if (!state.settled) return { ok: false, error: '请先结算本周' };
    return advance(state, rng);
  }


  // 0.6：商城随时开关，不推进回合（推进由主按钮 nextRound → advance → endDaily）
  function closeShop(state) {
    if (!state.shop || !state.shop.open) return { ok: false, error: '商城没有打开' };
    state.shop = null;
    return { ok: true, events: [] };
  }


  // ============ 重摇 / 移除 / 商店 ============
  // 重摇（0.6）：优先消耗本周免费次数（重摇核心），再消耗重摇券
  function rerollBoard(state, rng) {
    rng = rng || Math.random;
    if (state.settled) return { ok: false, error: '本周已经结算' };
    if (state.phase !== 'daily' && state.phase !== 'exam') return { ok: false, error: '当前阶段不能重摇' };
    if ((state.rerollsThisWeek || 0) > 0) {
      state.rerollsThisWeek -= 1;
    } else if (state.consumables.reroll > 0) {
      state.consumables.reroll -= 1;
    } else {
      return { ok: false, error: '没有重摇次数了（商城 15 积分/张，重摇核心每周 +1）' };
    }
    state.usedLockOrReroll = true;
    const events = [];
    reclaimHand(state); // V11 R11-2：重摇课表 = 整手重来——当前手牌/盘上行为先回池，spin 内自然重抽
    if (state.phase === 'daily') spinDailyBoard(state, rng, events);
    else spinExamBoard(state, rng, events);
    state.spin = (state.spin || 0) + 1;
    events.push({ type: 'reroll' });
    return { ok: true, events };
  }

  // 锁定券：本周 1 个玩耍格不被替换（spin 时消费）
  function useLockTicket(state) {
    if (state.settled) return { ok: false, error: '本周已经结算' };
    if (state.phase !== 'daily') return { ok: false, error: '只能在日常局使用' };
    // V11 R11-1：初二三章锁格免费化——每周 1 次免费（不耗券）
    if (state.stageId === 'junior_y23') {
      if (state.weekLockUsed) return { ok: false, error: '本周免费锁格已用（1 次/周）' };
      state.weekLockUsed = true;
    } else {
      if ((state.consumables.lockticket || 0) <= 0) return { ok: false, error: '没有锁定券了（商城 20 积分/张）' };
      state.consumables.lockticket -= 1;
    }
    state.lockTicketActive = true;
    state.usedLockOrReroll = true;
    return { ok: true, events: [{ type: 'lockTicket' }] };
  }
  // 学习准备度冲刺：消耗 3 点，本回合指定单科基础分 ×1.1（每场 1 次）
  function usePrepSprint(state, subject) {
    if (state.phase !== 'exam') return { ok: false, error: '只能在期末考试中使用' };
    if (state.settled) return { ok: false, error: '本周已结算，请下周再用' };
    if (state.examPrepUsed) return { ok: false, error: '本场冲刺已经用过了' };
    if (!SUBJECT_IDS.includes(subject)) return { ok: false, error: '未知科目' };
    if ((state.prep || 0) < PREP_SPRINT_COST) return { ok: false, error: `准备度不足（需 ${PREP_SPRINT_COST}，当前 ${state.prep}）` };
    state.prep -= PREP_SPRINT_COST;
    state.examPrepUsed = true;
    state.exam.sprintSubject = subject;
    // V11 R11-1：高三冲刺窗口——资源冲突（额外体力/压力代价）
    if (state.stageId === 'senior_y3') {
      state.stats.stamina = clamp(r1(state.stats.stamina - 5), 0, 100);
      state.stats.stress = clamp(r1(state.stats.stress + 3), 0, 100);
    }
    return { ok: true, events: [{ type: 'prepSprint', subject }] };
  }

  // 定向抽取（0.6）：从行为/答题池按权重抽 1 张入池；方法顿悟牌按概率替换
  function drawMethodPick(state, rng) {
    const owned = state.methods || [];
    const equipped = state.equippedMethods || [];
    const cands = owned.filter(m => m.lv < METHODS[m.id].maxLv).map(m => ({ id: m.id, w: equipped.includes(m.id) ? 6 : 4 }));
    if (!cands.length) return null;
    const total = cands.reduce((s, c) => s + c.w, 0);
    let x = rng() * total, pick = cands[cands.length - 1];
    for (const c of cands) { x -= c.w; if (x <= 0) { pick = c; break; } }
    return pick.id;
  }

  function drawBehaviorPick(state, rng) {
    rng = rng || Math.random;
    const isExam = state.phase === 'exam';
    const pool = isExam ? state.exam.pool : state.habitPool;
    if (pool.length >= OUTER_SLOTS) return { ok: false, needReplace: true, error: '池子已满 12 张，请在池子里选一张替换' };
    if (rng() < METHOD_OFFER_RATE) {
      const mid = drawMethodPick(state, rng);
      if (mid) {
        const cur = state.methods.find(x => x.id === mid);
        cur.progress = (cur.progress || 0) + 1;
        let ev;
        if (cur.progress >= METHOD_UP_NEED(cur.lv)) { cur.lv += 1; cur.progress = 0; ev = { type: 'methodUp', id: mid, lv: cur.lv, byDraw: true }; }
        else ev = { type: 'methodProgress', id: mid, progress: cur.progress };
        return { ok: true, method: true, event: ev };
      }
    }
    const weights = isExam ? ANSWER_OFFER_W : BEHAVIOR_OFFER_W;
    const all = isExam ? ANSWER_POOL : BEHAVIOR_POOL;
    const isNeg = (b) => isExam ? b.kind === 'negative' : !b.positive;
    const negHabits = state.negativeHabits || [];
    const posMod = (state.stats.mood < 30 ? 0.5 : 1)
      * (state.weekEvent && state.weekEvent.id === 'rebel' ? 0.5 : 1)
      * (negHabits.includes('distract') ? 0.9 : 1);
    const weighted = all.map(b => ({ b, w: (weights[b.id] || 10) * (isNeg(b) ? 1 : posMod) }));
    const total = weighted.reduce((s, x) => s + x.w, 0);
    let x = rng() * total, pick = weighted[weighted.length - 1];
    for (const wv of weighted) { x -= wv.w; if (x <= 0) { pick = wv; break; } }
    const id = pick.b.id;
    pool.push(isExam ? { uid: 'a' + (state.nextUid++), id } : { uid: 'h' + (state.nextUid++), id, tier: 1 });
    return { ok: true, id, event: { type: 'pick', kind: state.phase, id } };
  }

  // 池满替换：先 pendingPick，再点池中一张完成
  function completeDrawReplace(state, uid, rng) {
    rng = rng || Math.random;
    if (!state.pendingPick) return { ok: false, error: '没有待完成的抽取' };
    const pool = state.phase === 'exam' ? state.exam.pool : state.habitPool;
    const idx = pool.findIndex(c => c.uid === uid);
    if (idx < 0) return { ok: false, error: '找不到要替换的行为' };
    pool.splice(idx, 1);
    state.pendingPick = null;
    const r = drawBehaviorPick(state, rng);
    if (!r.ok) { state.pendingPick = { kind: 'draw' }; return r; }
    return r;
  }


  function poolOf(state) {
    return state.phase === 'exam' ? (state.exam && state.exam.pool) || [] : state.habitPool || [];
  }
  function poolDef(state, id) {
    return state.phase === 'exam' ? ANSWER_BEHAVIORS[id] : BEHAVIORS[id];
  }
  function isNegativeCopy(state, copy) {
    const def = poolDef(state, copy.id);
    return state.phase === 'exam' ? def.kind === 'negative' : !def.positive;
  }

  // 从池里永久移除一张负向行为副本（若本周落在盘面上也一并清掉）；根治对应负面习惯并转化为思考
  // V11 R11-2 手牌制：抽走的副本可能还在手牌或已放上盘面（不在池里）——三处查找，删除即永删（不再回池）
  function removeNegativeCopy(state, uid) {
    const pool = poolOf(state);
    const idx = pool.findIndex(c => c.uid === uid);
    let handRef = null;
    if (idx < 0) handRef = (state.hand || []).find(c => c.uid === uid);
    let boardRef = null;
    for (const ci of HABIT_IDX) {
      const b = state.board[ci] && state.board[ci].behavior;
      if (b && b.uid === uid) { boardRef = b; break; }
    }
    if (idx < 0 && !handRef && !boardRef) return { ok: false, error: '池子里找不到这张行为' };
    const copy = idx >= 0 ? pool[idx] : (handRef || boardRef);
    if (!isNegativeCopy(state, copy)) return { ok: false, error: '只能移除负向行为' };
    // V11 R11-2：错题本永删——池中同 uid 副本一并移除（不再回池）
    if (idx >= 0) pool.splice(idx, 1);
    if (handRef) state.hand = (state.hand || []).filter(c => c.uid !== uid);
    for (const ci of HABIT_IDX) {
      const b = state.board[ci] && state.board[ci].behavior;
      if (b && b.uid === uid) state.board[ci].behavior = null;
    }
    state.counters.weekClears = (state.counters.weekClears || 0) + 1;
    state.counters.clears = (state.counters.clears || 0) + 1;
    let cured = null;
    const src2 = Object.values(NEG_HABITS).find(h => h.source === copy.id);
    const stillHas = pool.some(c => c.id === copy.id)
      || (state.hand || []).some(c => c.id === copy.id)
      || HABIT_IDX.some(ci => { const b = state.board[ci] && state.board[ci].behavior; return b && b.id === copy.id; });
    if (src2 && state.negativeHabits.includes(src2.id) && !stillHas) {
      state.negativeHabits = state.negativeHabits.filter(x => x !== src2.id);
      state.negativeTrack[copy.id] = 0;
      cured = src2.id;
      state.thinking = clamp(r1(state.thinking + 2), 0, 100); // 转化：负面清除 → 思考 +2
    }
    return { ok: true, copy, cured };
  }

  function useSticker(state, uid) {
    if (state.settled) return { ok: false, error: '本回合已经结算' };
    if (state.phase !== 'daily' && state.phase !== 'exam') return { ok: false, error: '当前阶段不能使用' };
    if (state.consumables.sticker <= 0) return { ok: false, error: '没有错题订正贴了（小卖部 25 学习点/张）' };
    const r = removeNegativeCopy(state, uid);
    if (!r.ok) return r;
    state.consumables.sticker -= 1;
    const events = [{ type: 'sticker', id: r.copy.id, kind: state.phase }];
    if (r.cured) events.push({ type: 'negCured', id: r.cured });
    return { ok: true, events };
  }

  // ============ V9 新消耗品 ============
  // 心魔吞噬卡：清负面并转思考+2
  function useMindcard(state, uid) {
    if (state.settled) return { ok: false, error: '本回合已经结算' };
    if (state.consumables.mindcard <= 0) return { ok: false, error: '没有心魔吞噬卡了（商城 60 积分）' };
    const r = removeNegativeCopy(state, uid);
    if (!r.ok) return r;
    state.consumables.mindcard -= 1;
    state.thinking = clamp(r1(state.thinking + 2), 0, 100);
    const events = [{ type: 'sticker', id: r.copy.id, kind: state.phase, mindcard: true }];
    if (r.cured) events.push({ type: 'negCured', id: r.cured });
    events.push({ type: 'mindcard', think: 2 });
    return { ok: true, events };
  }
  // 体检卡：清阈值 debuff（体力/脑力 +15，压力 -15）
  function useCheckup(state) {
    if (state.consumables.checkup <= 0) return { ok: false, error: '没有体检卡了（商城 40 积分）' };
    state.consumables.checkup -= 1;
    state.stats.stamina = clamp(r1(state.stats.stamina + 15), 0, 100);
    state.stats.brain = clamp(r1(state.stats.brain + 15), 0, 100);
    state.stats.stress = clamp(r1(state.stats.stress - 15), 0, 100);
    return { ok: true, events: [{ type: 'checkup' }] };
  }
  // 考前冲刺卡：考试中本周指定单科基础分 ×1.2（与 prep 冲刺互斥单科共用 sprintSubject 通道，倍率取高）
  function useSprintCard(state, subject) {
    if (state.phase !== 'exam') return { ok: false, error: '只能在考试中使用' };
    if (state.settled) return { ok: false, error: '本周已结算，请下周再用' };
    if (state.consumables.sprint <= 0) return { ok: false, error: '没有考前冲刺卡了（商城 30 积分）' };
    if (!SUBJECT_IDS.includes(subject)) return { ok: false, error: '未知科目' };
    state.consumables.sprint -= 1;
    state.exam.sprintSubject = subject;
    state.exam.sprintMult = 1.2;
    return { ok: true, events: [{ type: 'prepSprint', subject, mult: 1.2 }] };
  }
  // 任务刷新券：重抽本周任务
  function useQuestRefresh(state, rng) {
    rng = rng || Math.random;
    if (state.consumables.questRefresh <= 0) return { ok: false, error: '没有任务刷新券了（商城 20 积分）' };
    if (!state.questOffer && !state.quest) return { ok: false, error: '本周没有任务可刷新' };
    state.consumables.questRefresh -= 1;
    state.questOffer = null;
    state.quest = null;
    const events = drawQuestOffer(state, rng);
    events.push({ type: 'questRefresh' });
    return { ok: true, events };
  }
  // 家长会谈心：压力-5 心情+5
  function useTalk(state) {
    if (state.consumables.talk <= 0) return { ok: false, error: '没有谈心次数了（商城 25 积分）' };
    state.consumables.talk -= 1;
    state.stats.stress = clamp(r1(state.stats.stress - 5), 0, 100);
    state.stats.mood = clamp(r1(state.stats.mood + 5), 0, 100);
    return { ok: true, events: [{ type: 'talk' }] };
  }

  function useMethodClear(state, uid, rng) {
    rng = rng || Math.random;
    if (state.settled) return { ok: false, error: '本回合已经结算' };
    if (state.phase !== 'daily' && state.phase !== 'exam') return { ok: false, error: '当前阶段不能使用错题本' };
    if (!(state.equippedMethods || []).includes('cuotiben')) return { ok: false, error: '错题本未佩戴（主菜单「学习方法」里佩戴）' };
    if (state.usedClearing) return { ok: false, error: state.phase === 'exam' ? '错题本本场已经用过了' : '错题本本局已经用过了' };
    const r = removeNegativeCopy(state, uid);
    if (!r.ok) return r;
    state.usedClearing = true;
    const events = [{ type: 'clear', from: r.copy.id, kind: state.phase }];
    if (r.cured) events.push({ type: 'negCured', id: r.cured });
    return { ok: true, events };
  }

  function buyItem(state, itemId) {
    // 0.6：背包装备 / 扩容
    if (BAG_EQUIPS[itemId]) {
      const d = BAG_EQUIPS[itemId];
      if (!state.shop || !state.shop.open) return { ok: false, error: '只能在商城营业时购买' };
      if (state.sp < d.price) return { ok: false, error: `积分不足（需要 ${d.price}，当前 ${state.sp}）` };
      const count = state.bag.placed.filter(p => p.id === itemId).length + (state.bagStash || []).filter(x => x === itemId).length;
      if (count >= 2) return { ok: false, error: '同类装备最多 2 件' };
      if (d.fx && d.fx.expand) {
        const { w } = bagSize(state);
        if (w >= 6) return { ok: false, error: '背包列数已达上限 6' };
        state.sp = r1(state.sp - d.price);
        state.bag.placed.push({ id: itemId, x: w, y: 0, rot: 0, prof: 0 }); // 书包占新列
        return { ok: true, events: [{ type: 'buyEquip', item: itemId, autoPlaced: true }] };
      }
      state.sp = r1(state.sp - d.price);
      state.bagStash = state.bagStash || [];
      state.bagStash.push(itemId);
      return { ok: true, events: [{ type: 'buyEquip', item: itemId }] };
    }
    const def = ITEMS[itemId];
    if (!def) return { ok: false, error: '未知物品' };
    if (!state.shop || !state.shop.open) return { ok: false, error: '只能在商城营业时购买' };
    if (state.sp < def.price) return { ok: false, error: `积分不足（需要 ${def.price}，当前 ${state.sp}）` };
    if (def.kind === 'bagup') {
      const target = Number(itemId.slice(3));
      if (state.bag.level >= target) return { ok: false, error: '背包已经是更高级了' };
      if (state.bag.level !== target - 1) return { ok: false, error: '请先购买更低级的扩容' };
      state.sp = r1(state.sp - def.price);
      state.bag.level = target;
      return { ok: true, events: [{ type: 'bagUp', lv: target }] };
    }
    if (def.kind === 'replace') {
      if (state.items.some(i => i.id === itemId)) return { ok: false, error: '已经拥有这件物品了' };
      state.sp = r1(state.sp - def.price);
      state.items.push({ id: itemId, prof: 0 });
      return { ok: true, events: [{ type: 'buy', item: itemId }] };
    }
    if (itemId === 'spring') {
      if (state.springTripUsed) return { ok: false, error: '春游每局只能去一次' };
      state.sp = r1(state.sp - def.price);
      state.springTripUsed = true;
      state.springTripActive = true;
      state.stats.mood = clamp(r1(state.stats.mood + 20), 0, 100);
      state.stats.stress = clamp(r1(state.stats.stress - 10), 0, 100);
      return { ok: true, events: [{ type: 'buy', item: itemId }, { type: 'spring' }] };
    }
    if (itemId === 'sticker') {
      state.sp = r1(state.sp - def.price);
      state.consumables.sticker += 1;
      return { ok: true, events: [{ type: 'buy', item: itemId }] };
    }
    if (itemId === 'reroll') {
      state.sp = r1(state.sp - def.price);
      state.consumables.reroll += 1;
      return { ok: true, events: [{ type: 'buy', item: itemId }] };
    }
    if (itemId === 'energy') {
      state.sp = r1(state.sp - def.price);
      state.energyRounds += 2;
      return { ok: true, events: [{ type: 'buy', item: itemId }] };
    }
    if (itemId === 'lockticket') {
      state.sp = r1(state.sp - def.price);
      state.consumables.lockticket += 1;
      return { ok: true, events: [{ type: 'buy', item: itemId }] };
    }
    // V9 新消耗品
    if (itemId === 'mindcard') {
      state.sp = r1(state.sp - def.price);
      state.consumables.mindcard += 1;
      return { ok: true, events: [{ type: 'buy', item: itemId }] };
    }
    if (itemId === 'checkup') {
      state.sp = r1(state.sp - def.price);
      const r = useCheckup(state);
      if (!r.ok) { state.sp = r1(state.sp + def.price); return r; }
      r.events.unshift({ type: 'buy', item: itemId });
      return { ok: true, events: r.events };
    }
    if (itemId === 'sprint') {
      state.sp = r1(state.sp - def.price);
      state.consumables.sprint += 1;
      return { ok: true, events: [{ type: 'buy', item: itemId }] };
    }
    if (itemId === 'questRefresh') {
      state.sp = r1(state.sp - def.price);
      const r = useQuestRefresh(state);
      if (!r.ok) { state.sp = r1(state.sp + def.price); return r; }
      r.events.unshift({ type: 'buy', item: itemId });
      return { ok: true, events: r.events };
    }
    if (itemId === 'talk') {
      state.sp = r1(state.sp - def.price);
      const r = useTalk(state);
      if (!r.ok) { state.sp = r1(state.sp + def.price); return r; }
      r.events.unshift({ type: 'buy', item: itemId });
      return { ok: true, events: r.events };
    }
    if (itemId === 'intel') {
      state.sp = r1(state.sp - def.price);
      state.consumables.intel += 1;
      return { ok: true, events: [{ type: 'buy', item: itemId }] };
    }
    if (itemId === 'xueba') {
      // 0.6：让等级最低、尚未满级的方法顿悟进度 +1
      const owned = state.methods || (state.methods = []);
      let best = null;
      for (const m of owned) {
        if (m.lv >= METHODS[m.id].maxLv) continue;
        if (!best || m.lv < best.lv || (m.lv === best.lv && (m.progress || 0) < (best.progress || 0))) best = m;
      }
      if (!best) return { ok: false, error: '所有已解锁方法都已满级，不需要再买了' };
      state.sp = r1(state.sp - def.price);
      best.progress = (best.progress || 0) + 1;
      if (best.progress >= METHOD_UP_NEED(best.lv)) {
        best.lv += 1; best.progress = 0;
        return { ok: true, events: [{ type: 'buy', item: itemId }, { type: 'methodUp', id: best.id, lv: best.lv, fromShop: true }] };
      }
      return { ok: true, events: [{ type: 'buy', item: itemId }, { type: 'methodProgress', id: best.id, progress: best.progress, fromShop: true }] };
    }
    if (itemId === 'tutor' || itemId === 'cram' || itemId === 'phone') {
      if ((state.familyItems || []).includes(itemId)) return { ok: false, error: '本世已经拥有这件家庭物品了' };
      state.sp = r1(state.sp - def.price);
      const granted = grantFamilyItem(state, itemId, null);
      if (!granted) { state.sp = r1(state.sp + def.price); return { ok: false, error: '获得失败' }; }
      return { ok: true, events: [{ type: 'buy', item: itemId }] };
    }
    return { ok: false, error: '该物品尚未实装' };
  }

  function sellItem(state, itemId) {
    const idx = state.items.findIndex(i => i.id === itemId);
    if (idx < 0) return { ok: false, error: '没有这件物品' };
    if (!state.shop || !state.shop.open) return { ok: false, error: '只能在商店营业时卖出' };
    const def = ITEMS[itemId];
    const refund = Math.floor(def.price * 0.5);
    state.items.splice(idx, 1);
    state.sp = r1(state.sp + refund);
    return { ok: true, refund, events: [{ type: 'sell', item: itemId, refund }] };
  }

  function moveItem(state, itemId, dir) {
    const idx = state.items.findIndex(i => i.id === itemId);
    if (idx < 0) return { ok: false, error: '没有这件物品' };
    const j = idx + dir;
    if (j < 0 || j >= state.items.length) return { ok: false, error: '已经到顶了' };
    const t = state.items[idx]; state.items[idx] = state.items[j]; state.items[j] = t;
    return { ok: true };
  }

  // 按“新回合 3 个玩耍格”的分布估算每件物品每回合的期望命中格数
  function expectedItemHits(state, extraItemId) {
    const chain = state.items.slice();
    if (extraItemId && !chain.some(i => i.id === extraItemId)) chain.push({ id: extraItemId, prof: 0 });
    const perItem = {};
    let total = 0;
    const totalW = BASE_PLAY_IDS.reduce((s, id) => s + PLAY_SYMBOLS[id].weight, 0);
    for (const pid of BASE_PLAY_IDS) {
      const w = PLAY_SYMBOLS[pid].weight / totalW;
      let pNone = 1;
      for (const item of chain) {
        const def = ITEMS[item.id];
        if (!def || def.kind !== 'replace') continue;
        if (!def.replaceable.includes(pid)) continue;
        const win = pNone * def.rate;
        perItem[item.id] = (perItem[item.id] || 0) + 3 * w * win;
        total += 3 * w * win;
        pNone *= (1 - def.rate);
      }
    }
    for (const k of Object.keys(perItem)) perItem[k] = r2(perItem[k]);
    return { perItem, total: r2(total) };
  }

  // ============ 结算 / 录取 ============
  // 门槛判定（V9 选校/高考通用）：tier.req 声明式条件
  function tierReqMet(state, tier, knowIdx) {
    const req = tier.req || {};
    if (req.subjects) {
      for (const r of req.subjects) {
        if ((knowIdx[r.subject] || 0) < (r.levelIdx || 0)) return false;
      }
    }
    if (req.subjectsOne) {
      const ok = req.subjectsOne.some(r => r.subject === 'any' ? SUBJECT_IDS.some(s => (knowIdx[s] || 0) >= (r.levelIdx || 0)) : (knowIdx[r.subject] || 0) >= (r.levelIdx || 0));
      if (!ok) return false;
    }
    if (req.subjectsCount) {
      const n = SUBJECT_IDS.filter(s => (knowIdx[s] || 0) >= (req.subjectsCount.levelIdx || 0)).length;
      if (n < (req.subjectsCount.count || 1)) return false;
    }
    if (req.thinking != null && state.thinking < req.thinking) return false;
    if (req.stats) {
      for (const k of Object.keys(req.stats)) if ((state.stats[k] || 0) < req.stats[k]) return false;
    }
    if (req.statsAny) {
      const ok = req.statsAny.some(cond => Object.keys(cond).every(k => (state.stats[k] || 0) >= cond[k]));
      if (!ok) return false;
    }
    if (req.hobby && !(state.hobbies || []).length) return false;
    return true;
  }

  // 通用分档：按 ratio + req 判（评价表/选校表/高考表共用），返回 {tier, nextTier, gaps}
  function rankByRatio(state, table, total, full) {
    const know = getKnowledge(state);
    const knowIdx = {};
    for (const k of know) knowIdx[k.subject] = k.idx;
    const sorted = table.slice().sort((a, b) => b.rank - a.rank);
    let tier = sorted[sorted.length - 1];
    for (const t of sorted) {
      if (total >= r1((t.minRatio || 0) * full) && tierReqMet(state, t, knowIdx)) { tier = t; break; }
    }
    let nextTier = null;
    const higher = sorted.filter(t => t.rank > tier.rank).sort((a, b) => a.rank - b.rank)[0] || null;
    if (higher) {
      const gaps = [];
      const need = r1((higher.minRatio || 0) * full);
      if (total < need) gaps.push(`总分还差 ${r1(need - total)} 分`);
      for (const r of (higher.req && higher.req.subjects) || []) {
        if ((knowIdx[r.subject] || 0) < (r.levelIdx || 0)) gaps.push(`${SUBJECTS[r.subject].name}需 ${LEVELS[r.levelIdx].key} 级（当前 ${LEVELS[knowIdx[r.subject] || 0].key} 级）`);
      }
      if (higher.req && higher.req.thinking != null && state.thinking < higher.req.thinking) gaps.push(`思考需 ≥${higher.req.thinking}（当前 ${r1(state.thinking)}）`);
      if (higher.req && higher.req.stats) {
        for (const k of Object.keys(higher.req.stats)) if ((state.stats[k] || 0) < higher.req.stats[k]) gaps.push(`${STAT_KEYS.includes(k) ? { stamina: '体力', brain: '脑力', mood: '心情', stress: '压力', efficiency: '效率' }[k] : k}需 ≥${higher.req.stats[k]}`);
      }
      if (higher.req && higher.req.hobby && !(state.hobbies || []).length) gaps.push('需要一项爱好凭证');
      nextTier = { tier: higher, gaps };
    }
    return { tier, nextTier };
  }

  function computeResult(state) {
    const scores = { ...state.exam.scores };
    const subs = state.examSubjects || ['chinese', 'math', 'english'];
    const total = r1(subs.reduce((t, s) => t + scores[s], 0));
    const full = Number(state.examFull) || subs.length * FULL_SCORE; // V11 R11-3：用 startExam 缩放后的满分口径
    const know = getKnowledge(state);
    const knowMap = {};
    for (const k of know) knowMap[k.subject] = k;
    const examType = state.examType || 'final';
    // 分档表：高考 → 大学 6 档；其余评价表 grades（期末/期中/模考/中考预览）
    let table = examType === 'gaokao' ? GAOKAO_TIERS : TIERS.grades;
    if (examType === 'makeup') {
      // V12 B20：补考只有过/不过两档。高考补考线 = 本科线 ×0.8（原 grades ×0.9 过松——1 回合增益即过，专科线结构性不可达），其余学段维持 grades pass ×0.9
      const isGaokaoMakeup = state.makeupFrom === 'gaokao';
      const gaokaoLine = (((GAOKAO_TIERS.find(t => t.rank === 1) || {}).minRatio) || 0.16) * 0.95; // 本科线 95 折 = 0.152
      const gradeLine = r1((((TIERS.grades.find(t => t.rank === 1) || {}).minRatio) || 0.1) * 0.9); // 历史口径 0.1（保留 r1——学段补考从宽）
      const passLine = isGaokaoMakeup ? gaokaoLine : gradeLine; // V12 B20 修复：比率不做 r1 舍入（原 r1(0.12)→0.1 把乘数微调全部抹掉）
      table = TIERS.grades.map(t => t.rank === 1
        ? (isGaokaoMakeup
          ? { ...t, id: 'u_putong', name: '普通本科', icon: '🎓', minRatio: passLine, stamp: '压线', desc: '高考补考压线：普通本科报道' }
          : { ...t, minRatio: passLine, stamp: '压线', desc: '补考压线通过：升学成功，但只差一点点' })
        : (t.rank > 1 ? { ...t, minRatio: 1.01 } : t));
    }
    const { tier, nextTier } = rankByRatio(state, table, total, full);
    // V12 R12-4 判官期中盖章：每次考试出分 1 行批语（数据槽：最弱科 + 压力）
    let judgeStamp = '';
    {
      const weakest = subs.slice().sort((x, y) => (scores[x] || 0) - (scores[y] || 0))[0];
      const wName = SUBJECTS[weakest] ? SUBJECTS[weakest].name : weakest;
      const stamps = [
        ['「' + total + ' 分。' + wName + '拖了后腿。拿命换分，不划算。」', '「勉强及格。地府的及格线是活着。」'],
        ['「' + total + ' 分，稳步向上。压力 ' + Math.round(state.stats.stress) + '——别把自己绷成一根弦。」', '「过关。' + wName + '的账，判官记下了。」'],
        ['「' + total + ' 分，标兵。天资与命都硬。继续保持，别飘。」']
      ];
      judgeStamp = stamps[tier.rank - 1] ? (stamps[tier.rank - 1][Math.min(1, state.round - 1)] || stamps[tier.rank - 1][0]) : '';
    }
    return {
      examType, examSubjects: subs.slice(), total, full, judgeStamp,
      scores, fullScore: FULL_SCORE, knowledge: knowMap, thinking: r1(state.thinking), logic: r1(state.logic || 0),
      stats: { ...state.stats }, hobbies: state.hobbies.slice(), items: ((state.bag && state.bag.placed) || []).map(i => ({ ...i })),
      methods: (state.methods || []).map(m => ({ ...m })), personalities: getPersonalities(state).map(p => p.id),
      habits: (state.habits || []).slice(), habitTrack: { ...(state.habitTrack || {}) },
      tier, nextTier, spLeft: state.sp, answered: state.exam.answered, examRounds: state.round,
      rawTotal: state.exam.rawTotal || 0, rawBySubject: { ...(state.exam.rawBySubject || {}) }
    };
  }

  // V9：学段推进辅助
  const STORY = D.story;
  const SYS_LINES = D.systemLines;
  // 毒舌系统台词：按触发点随机取一条（rng 可注入以便 sim 复现）
  function sysLine(trigger, rng) {
    const arr = SYS_LINES[trigger] || [];
    if (!arr.length) return '';
    const i = arr.length === 1 ? 0 : Math.floor((rng ? rng() : Math.random()) * arr.length);
    return arr[i];
  }

  function nextStageId(stageId) {
    const i = STAGE_ORDER.indexOf(stageId);
    return i >= 0 && i < STAGE_ORDER.length - 1 ? STAGE_ORDER[i + 1] : null;
  }

  // ============ 创建一局（V9：meta = 盘外资产 + stageId/track/life） ============
  function createRun(meta, rng) {
    rng = rng || Math.random;
    meta = meta || {};
    const carry = meta.statsCarry || {};
    const mExp = meta.exp || {};
    const stageId = STAGE_CONFIG[meta.stageId] ? meta.stageId : STAGE_ORDER[0];
    const exp = {};
    for (const s of SUBJECT_IDS) exp[s] = Math.max(0, r1(Number(mExp[s]) || 0));
    const state = {
      version: VERSION,
      stageId,
      unitIndex: clamp(Math.round(Number(meta.stageResumeUnit) || 0), 0, STAGE_CONFIG[stageId].units.length - 1), // V11 R11-3：高考复读从指定 unit 起跑
      track: Array.isArray(meta.track) ? meta.track.filter(s => SUBJECT_IDS.includes(s)).slice(0, 3) : null,
      trackChanged: false,
      retainedThisLife: clamp(Number(meta.retainedThisLife) || 0, 0, 9),
      dailyIndex: 0,
      phase: (Math.round(Number(meta.stageResumeUnit) || 0) > 0 || stageId !== STAGE_ORDER[0]) ? 'daily' : 'story', // B34：序章每世一次（仅初一起局）；V11 R11-3 复读跳过
      round: 0,
      maxRound: (STAGE_CONFIG[stageId].units[clamp(Math.round(Number(meta.stageResumeUnit) || 0), 0, STAGE_CONFIG[stageId].units.length - 1)].weeks) || 8,
      equipSlots: clamp(Number(meta.equipSlots) || 2, 2, 4),
      stats: {
        stamina: clamp(r1(INIT_STATS.stamina + (Number(carry.stamina) || 0)), 0, 100),
        brain: clamp(r1(INIT_STATS.brain + (Number(carry.brain) || 0)), 0, 100),
        mood: clamp(r1(INIT_STATS.mood + (Number(carry.mood) || 0)), 0, 100),
        stress: clamp(r1(INIT_STATS.stress + (Number(carry.stress) || 0)), 0, 100),
        efficiency: clamp(r1(INIT_STATS.efficiency + (Number(carry.efficiency) || 0)), 0, 100)
      },
      thinking: clamp(r1(Number(meta.thinking) || 0), 0, 100),
      logic: clamp(r1(Number(meta.logic) || 0), 0, 100),
      logics: Array.isArray(meta.logics) ? meta.logics.filter(id => LOGICS[id]) : [],
      sp: 0,
      exp,
      items: [],
      hobbies: Array.isArray(meta.hobbies) ? meta.hobbies.filter(h => HOBBIES[h]) : [],
      methods: [],
      equippedMethods: [],
      equipSlotsView: 0,
      bag: { level: 0, placed: [] },
      bagStash: [],
      counters: {},
      prep: 0,
      consumables: { sticker: 0, reroll: 0, lockticket: 0, mindcard: 0, checkup: 0, sprint: 0, questRefresh: 0, talk: 0, intel: 0 },
      energyRounds: 0,
      springTripUsed: false,
      springTripActive: false,
      board: [],
      habitPool: [],
      offer: null,
      awaitingOffer: false,
      habits: [],
      habitTrack: {},
      genericTrack: {},
      negativeHabits: [],
      negativeTrack: {},
      weeklyDraws: 0,
      rerollsThisWeek: 0,
      quest: null,
      questOffer: null,
      lockTicketActive: false,
      usedLockOrReroll: false,
      examPrepUsed: false,
      sprintSubject: null,
      pendingPick: null,
      weekEvent: null,
      weekCourses: [],
      pendingSpMult: 1,
      habitOffer: null,
      awaitingHabitOffer: false,
      spin: 0,
      settled: false,
      lastSummary: null,
      roundNotes: [],
      sessionLog: [],
      usedClearing: false,
      posDryStreak: 0,
      shop: null,
      exam: null,
      result: null,
      nextUid: 1
    };
    applyMetaToState(state, meta);
    state.habitPool = HABIT_START_POOL.map(id => ({ uid: 'h' + (state.nextUid++), id, tier: 1 }));
    const events = [];
    if (state.phase !== 'story') events.push(...startDaily(state, rng));
    return { state, events };
  }

  // V11 R11-3：留级补考局（spec：当场 1 回合 9 题，及格线 = grades pass 档 ×0.9；过 → 压线升学不计留级）
  function startMakeupExam(state, rng) {
    const prev = state.exam || {};
    const subs = (prev.subjects && prev.subjects.length ? prev.subjects : (state.examSubjects || ['chinese', 'math', 'english'])).slice();
    const events = [];
    state.phase = 'exam';
    state.round = 1;
    state.maxRound = 1;
    state.examType = 'makeup';
    state.examSubjects = subs;
    state.examFull = subs.length * FULL_SCORE * (1 / 6);
    state.makeupFrom = prev.examType || ''; // V12 B20：补考分级线判定（gaokao 用本科线 ×0.8）
    // 中考/高考补考即获保底资格（fail 时生效：中考保底普高 / 高考专科+复读）
    if (prev.examType === 'zhongkao' || prev.examType === 'gaokao') state.makeupBail = true;
    state.stats.brain = clamp(r1(state.stats.brain + 10), 0, 100);
    state.stats.stamina = clamp(r1(state.stats.stamina + 5), 0, 100);
    state.stats.stress = clamp(r1(state.stats.stress - 5), 0, 100);
    state.sessionLog = [];
    state.usedClearing = false;
    state.shop = null;
    state.settled = false;
    state.awaitingOffer = false;
    state.offer = null;
    state.awaitingHabitOffer = false;
    state.habitOffer = null;
    state.lastSummary = null;
    state.lastSteps = null;
    state.hand = [];
    state.examPrepUsed = false;
    state.sprintSubject = null;
    state.mockEvent = null;
    const scores = {}, full = {}, rawBy = {};
    for (const s of subs) { scores[s] = 0; full[s] = false; rawBy[s] = 0; }
    state.exam = {
      sprintSubject: null, sprintMult: 1.1, examType: 'makeup',
      subjects: subs.slice(), scores, full, answered: 0, finished: false, total: 0, rawTotal: 0, rawBySubject: rawBy,
      pool: EXAM_START_POOL.map(id => ({ uid: 'a' + (state.nextUid++), id }))
    };
    events.push({ type: 'makeupStart', subjects: subs.slice() });
    events.push(...setupExamRound(state, rng));
    return events;
  }

  // V11 R11-3：一模选择事件卡（spec：一模/二模改选择事件卡，不再是考试局；零 rng 确定性 fx）
  function yimoCardEvent() {
    return {
      type: 'choice', id: 'yimo',
      title: '一模放榜', text: '高三年级第一次模拟考出分。成绩单上的名次，比想象中更诚实。',
      options: [
        { id: 'yimo_fail', label: '就这样吧', desc: '认了。压力 +8', fx: '压力 +8' },
        { id: 'yimo_review', label: '逐题复盘', desc: '把卷子钉起来重做一遍。思考 +3、积分 -15', fx: '思考 +3、积分 -15' }
      ]
    };
  }
  function applyChoice(state, choiceId) {
    // V12 R12-1：选项化周事件（pendingChoiceOptions 由 spin 落定处写入）
    const wco = state.pendingChoiceOptions;
    if (wco && wco.options) {
      const opt = wco.options.find(o => o.id === choiceId);
      if (opt) {
        if (state.weekChoice && (state.weekChoice.evId === wco.id || wco.id === 'flashback')) state.weekChoice.chosen = choiceId;
        state.pendingChoiceOptions = null;
        return { ok: true, applied: opt.desc || opt.label };
      }
    }
    if (choiceId === 'yimo_fail') {
      state.stats.stress = clamp(r1(state.stats.stress + 8), 0, 100);
      return { ok: true, applied: '压力 +8' };
    }
    if (choiceId === 'yimo_review') {
      state.thinking = clamp(r1((state.thinking || 0) + 3), 0, 100);
      state.sp = Math.max(0, r1((Number(state.sp) || 0) - 15));
      return { ok: true, applied: '思考 +3、积分 -15' };
    }
    return { ok: false, error: '未知选项' };
  }

  // V9：结局 → 下一世重置本世字段（保留爱好/习惯/方法/背包/成就）
  function newLifeReset(meta) {
    const m = meta || {};
    m.life = (m.life || 1) + 1;
    m.stageId = STAGE_ORDER[0];
    m.track = null;
    m.schoolId = null; m.currentSchool = null;
    m.schoolHistory = [];
    m.retainedThisLife = 0;
    m.statsCarry = { stamina: 0, brain: 0, mood: 0, stress: 0, efficiency: 0 };
    m.prep = 0;
    // V10.2 本世局内字段清零：成绩单签字依据 / 一次性年代事件标记（申奥·小灵通·教辅按"一世"计）/ 停课剩余周 / 排名波动方向
    m.lastTierRank = null;
    m.eraFlags = [];
    m.sarsWeeks = 0;
    m.weekEventUp = false;
    m.familyItems = [];
    m.houseOwned = false;
    // V11 R10-2 知识跨世（C 方案）：折扣在结局页选择后 applyKnowledgeCarry 执行；
    // expPending=true = 当前 exp 为未打折世末原值（未选科退出 → 加载时 knowledgeNormalize 兜底 3 折）
    m.knowledgeKeep = null;
    m.expPending = true;
    m.burnout = 0; // V12 R12-1 透支值一世字段
    return m;
  }

  // V11 R10-2：跨世知识折扣（结局页「带什么回下一世」确认后调用）：免修科 exp×0.6 / 其余 ×0.3（keepId=null 全 ×0.3）
  function applyKnowledgeCarry(meta, keepId) {
    const m = meta || {};
    const exp = (m.exp && typeof m.exp === 'object') ? m.exp : {};
    for (const s of SUBJECT_IDS) exp[s] = Math.max(0, r1((Number(exp[s]) || 0) * (keepId && s === keepId ? 0.6 : 0.3)));
    m.exp = exp;
    m.knowledgeKeep = (keepId && SUBJECT_IDS.includes(keepId)) ? keepId : null;
    m.expPending = false;
    return m;
  }

  // V12 R12-5：跨世遗产（三选一互斥；与知识免修科并存）——关系记忆/初始方法/年代线索
  function applyLegacy(meta, legacyId) {
    const m = meta || {};
    if (legacyId === 'bond') {
      m.legacyBond = true; // 下一世开局 classBond +2（createRun 应用）
      return { ok: true, applied: '关系记忆：开局与同学的羁绊 +2' };
    }
    if (legacyId === 'method') {
      const owned = (m.methods || []).map(x => x.id);
      if (!owned.includes('cuotiben')) { m.methods = (m.methods || []).concat([{ id: 'cuotiben', lv: 1, progress: 0 }]); return { ok: true, applied: '初始方法：错题本 Lv1' }; }
      m.legacySp = true;
      return { ok: true, applied: '已有错题本 → 转化为开局积分 +30' };
    }
    if (legacyId === 'era') {
      m.legacySp = true; // 年代线索简化为开局积分 +30
      return { ok: true, applied: '年代线索：开局积分 +30' };
    }
    return { ok: false, error: '未知遗产' };
  }
  // V11 R10-2：老存档一次性 3 折归一化（V10.2 跨世全保留 → life>1 的档全 exp×0.3）+ expPending 兜底（finalize 后未选科）。
  // 幂等（knowledgeNorm 标记）；返回是否有修改（调用方据此 saveMeta）
  function knowledgeNormalize(meta) {
    const m = meta || {};
    let changed = false;
    if (!m.knowledgeNorm && (Number(m.life) || 1) > 1) { cutAll(m); changed = true; }
    if (m.expPending) { cutAll(m); m.expPending = false; changed = true; }
    m.knowledgeNorm = true;
    return changed;
  }
  function cutAll(m) {
    const exp = (m.exp && typeof m.exp === 'object') ? m.exp : {};
    for (const s of SUBJECT_IDS) exp[s] = Math.max(0, r1((Number(exp[s]) || 0) * 0.3));
    m.exp = exp;
  }

  // V11 R10-2：「带什么回下一世」候选科 = 本世 exp 最高 3 科（exp 降序，同分按 SUBJECT_IDS 顺序；零 rng 稳定排序）
  function knowledgeKeepCandidates(meta) {
    const m = meta || {};
    const exp = m.exp || {};
    return SUBJECT_IDS.map((s, i) => ({ s, e: Number(exp[s]) || 0, i }))
      .sort((a, b) => (b.e - a.e) || (a.i - b.i)).slice(0, 3);
  }

  // V9：序章结束 → 正式开始本世第一个 unit
  function beginLife(state, rng) {
    if (state.phase !== 'story') return { ok: false, error: '序章已经结束' };
    const events = [];
    events.push(...startDaily(state, rng));
    return { ok: true, events };
  }

  return {
    VERSION, FULL_SCORE, SP_PER_EXP, EXAM_ROUNDS, DAILY_ROUNDS, SHOP_EVERY, BOSS_MATH_WEIGHT,
    OUTER_SLOTS, DAILY_PLAY_CELLS, OFFER_COUNT, HABIT_START_POOL, EXAM_START_POOL, BEHAVIOR_OFFER_W, ANSWER_OFFER_W,
    MAX_METHODS, METHOD_ORDER, METHOD_OFFER_RATE, METHOD_UP_NEED, EPIPHANY_RATE,
    SUBJECT_IDS, STAT_KEYS, LEVELS, LEVEL_EXP, SUBJECTS, COURSES, PLAY_SYMBOLS, BASE_PLAY_IDS,
    STAGE_CONFIG, STAGE_ID, STAGE, STAGE_ORDER, WEEK_SCHEDULE, WEEK_EVENTS, NEG_WEEK_EVENTS, WEEK_EVENT_RATE, NEG_EVENT_RATE,
    EXTRA_WEEK_EVENTS, EXTRA_NEG_EVENTS,
    stageOf, unitOf, scheduleOf, examSubjectsOf, nextStageId, rankByRatio, tierReqMet,
    STORY, SYS_LINES, sysLine, beginLife, LOGICS, LOGIC_ORDER, checkLogicUnlocks, chooseSchool, schoolOptions, schoolFeature, schoolGateOf, setTrack, validateTrack, TRACK_POOL, computeAcademic, computeEnding, computeLifeScore, newLifeReset, applyKnowledgeCarry, knowledgeNormalize, knowledgeKeepCandidates, yimoCardEvent, applyChoice, startMakeupExam, undoPlaceHandCard, bondMemoryLine, applyLegacy, settleSteps,
    PREP_MAX, PREP_SPRINT_COST, DRAW_FREE_PER_WEEK, DRAW_PRICE,
    BEHAVIORS, BEHAVIOR_POOL, METHODS, STARTER_METHODS, ITEMS, SHOP_ORDER, SHOP_SECTIONS, BAG_LEVELS, BAG_EQUIP_ORDER, BAG_EQUIPS, HOBBIES, HOBBY_ORDER,
    PERSONALITIES, HABITS, HABIT_ORDER, GENERIC_HABIT_ORDER, HABIT_NEED, HABIT_ROUND_CAP, HABIT_MAX_OFFER,
    getPersonalities, getActiveHabits, habitTrackOf, computeHabitInteractions, readyHabitBehaviors, drawHabitOffer, examHabit, methodLv, methodPower, habitFxOf,
    QUESTION_TYPES, ANSWER_BEHAVIORS, ANSWER_POOL, ANSWER_POSITIVE, ANSWER_NEGATIVE,
    TIERS, GRADE_TIERS, SENIOR_TIERS, GAOKAO_TIERS, RETAINED_TIER, INIT_STATS, CENTER_IDX, HABIT_IDX, METHOD_IDX, NEIGHBORS,
    zoneOf, clamp, r1, r2, levelOfExp, getKnowledge, getMethods, getShopExpectation: expectedItemHits,
    expectedItemHits, statMods, examStat, examMethod,
    defaultMeta, applyMetaToState, endStage, NEG_HABITS, NEG_HABIT_ORDER,
    METHOD_UNLOCK, checkMethodUnlocks, QUEST_ORDER, QUESTS, drawQuestOffer, acceptQuest, rejectQuest,
    CLASSMATE_NAMES, eraRangeOf, eraProgress, eraNow, eraYear, eraMonth, eraOnce, eraMark, classmateName,
    drawBehaviorPick, completeDrawReplace, usePrepSprint, useLockTicket, swapCourse, computeNegativeInteractions, useMindcard, useCheckup, useSprintCard, useQuestRefresh, useTalk, FAMILY_ITEMS,
    FAMILY_ITEM_IDS, grantFamilyItem, famCourseWeight,
    bagEffects, bagSize: (typeof bagSize === 'function' ? bagSize : null), canPlaceBag: (typeof canPlaceBag === 'function' ? canPlaceBag : null),
    placeBagItem: (typeof placeBagItem === 'function' ? placeBagItem : null), removeBagItem: (typeof removeBagItem === 'function' ? removeBagItem : null), equipCells: (typeof equipCells === 'function' ? equipCells : null),
    createRun, startDaily, startExam, endDaily, setupDailyRound, setupExamRound, spinDailyBoard, spinExamBoard,
    drawHand, placeHandCard, discardHandCard, redrawHand, emptyHabitSlots, hasUnplacedNegative,
    computeDaily, applyDaily, inspectDailyCell, computeExamRound, applyExam, previewExamQuestion, inspectExamCell,
    settleRound, nextRound, pickOffer, pickHabitOffer, drawOffer, closeShop, rerollBoard, useSticker, useMethodClear,
    buyItem, sellItem, moveItem, computeResult
  };
});
