/* 平衡模拟脚本：node tools/sim.js [runs] [policy] [metaHobbies] */
const F = require('../engine.js');

function mulberry32(seed) {
  let a = seed >>> 0;
  return function () {
    a |= 0; a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
const pick = (arr, rng) => arr[Math.floor(rng() * arr.length)];

// 0.6：模拟用 meta 构造
function makeSimMeta(hobbies) {
  const m = F.defaultMeta();
  if (Array.isArray(hobbies)) m.hobbies = hobbies.filter(h => F.HOBBIES[h]);
  return m;
}

// ============ 日常局策略 ============
const DAILY_PICK_SCORE = { listen: 10, homework: 9, notes: 8, morning: 8, handup: 6, sleep: 5, roughhouse: 0, daydream: 0, chatBeh: 0 };
const EXAM_PICK_SCORE = { review: 9, check: 8, focus: 10, guess: 0, nervous: 0, skip: 0 };
const BAD_DAILY = ['daydream', 'roughhouse', 'chatBeh'];
const BAD_EXAM = ['skip', 'guess', 'nervous'];

function poolOf(state) { return state.phase === 'exam' ? state.exam.pool : state.habitPool; }

// 错题本 + 订正贴：把负向行为从池里永久移除（优先危害大的）
function useRemovalsSmart(state, rng) {
  const order = state.phase === 'exam' ? BAD_EXAM : BAD_DAILY;
  let guard = 0;
  while (guard++ < 10) {
    const pool = poolOf(state);
    let target = null;
    for (const id of order) { target = pool.find(c => c.id === id); if (target) break; }
    if (!target) break;
    if (!state.usedClearing && F.getMethods(state).has('cuotiben')) {
      const r = F.useMethodClear(state, target.uid, rng);
      if (r.ok) continue;
    }
    if (state.consumables.sticker > 0) {
      const r = F.useSticker(state, target.uid);
      if (r.ok) continue;
    }
    break;
  }
}
function useRemovalsRandom(state, rng) {
  const order = state.phase === 'exam' ? BAD_EXAM : BAD_DAILY;
  const pool = poolOf(state).filter(c => order.includes(c.id));
  if (!pool.length) return;
  if (rng() > 0.5) return;
  const target = pick(pool, rng);
  if (!state.usedClearing && F.getMethods(state).has('cuotiben')) {
    if (F.useMethodClear(state, target.uid, rng).ok) return;
  }
  if (state.consumables.sticker > 0) F.useSticker(state, target.uid);
}

function offerScore(state, table, id) {
  if (typeof id === 'string' && id.indexOf('m:') === 0) {
    const cur = (state.methods || []).find(m => m.id === id.slice(2));
    return cur ? 7.5 : 9.2;
  }
  return table[id] || 0;
}
function pickOfferSmart(state, rng) {
  const table = state.phase === 'exam' ? EXAM_PICK_SCORE : DAILY_PICK_SCORE;
  const pool = poolOf(state);
  let best = null, bestScore = 0;
  for (const id of state.offer) { const sc = offerScore(state, table, id); if (sc > bestScore) { bestScore = sc; best = id; } }
  if (best == null) return F.pickOffer(state, null, rng);
  if (typeof best === 'string' && best.indexOf('m:') === 0) return F.pickOffer(state, best, rng);
  if (pool.length >= F.OUTER_SLOTS) {
    let worst = pool[0], worstScore = Infinity;
    for (const c of pool) { const sc = table[c.id] || 0; if (sc < worstScore) { worstScore = sc; worst = c; } }
    if (bestScore <= worstScore) return F.pickOffer(state, null, rng);
    return F.pickOffer(state, best, rng, worst.uid);
  }
  return F.pickOffer(state, best, rng);
}
function pickOfferRandom(state, rng) {
  const pool = poolOf(state);
  if (rng() < 0.2) return F.pickOffer(state, null, rng);
  const id = pick(state.offer, rng);
  if (pool.length >= F.OUTER_SLOTS) {
    if (rng() < 0.5) return F.pickOffer(state, null, rng);
    return F.pickOffer(state, id, rng, pick(pool, rng).uid);
  }
  return F.pickOffer(state, id, rng);
}

// ============ 习惯三选一策略 ============
const HABIT_SCORE = { 'h:listen': 10, 'h:homework': 9, 'h:notes': 8.5, 'h:morning': 8, 'h:handup': 7, 'h:sleep': 7, 'g:review': 6, 'g:timemanage': 5.5, 'g:exercise': 4.5 };
function pickHabitSmart(state, rng) {
  let best = null, bestScore = 0;
  for (const id of state.habitOffer) { const sc = HABIT_SCORE[id] || 0; if (sc > bestScore) { bestScore = sc; best = id; } }
  return F.pickHabitOffer(state, best, rng);
}
function pickHabitRandom(state, rng) {
  if (rng() < 0.15) return F.pickHabitOffer(state, null, rng);
  return F.pickHabitOffer(state, pick(state.habitOffer, rng), rng);
}

// ============ 商店策略（0.6：扩容 → 背包装备 → 方法 → 消耗品） ============
function autoPlaceStash(state) {
  for (const id of (state.bagStash || []).slice()) {
    const { w, h } = F.bagSize(state);
    let done = false;
    // V12 B20 修复：y 从 h-1 降序贴底——装备触出口行才激活；原升序在扩包后把装备垫在顶部永久沉睡
    for (let y = h - 1; y >= 0 && !done; y--) for (let x = 0; x < w && !done; x++) for (const rot of [0, 1]) {
      if (F.canPlaceBag(state, id, x, y, rot)) { F.placeBagItem(state, id, x, y, rot); state.bagStash = state.bagStash.filter(z => z !== id); done = true; break; }
    }
  }
}
function shopSmart(state, rng) {
  for (const id of ['bag1', 'bag2']) {
    const lv = Number(id.slice(3));
    if (state.bag.level < lv && state.sp >= F.ITEMS[id].price) F.buyItem(state, id);
  }
  for (const id of ['bookset', 'gym', 'bagpack', 'hobbyact']) { // V12 B20：reading/sports/space/hobby 四线（2×2+2×1+扩列+1×1=3×3 全激活；aiTablet 挤不下——由方法线补数学英语）
    const { w, h } = F.bagSize(state);
    if (state.bag.placed.length + (state.bagStash || []).length >= w * h) break;
    if (!state.bag.placed.some(p => p.id === id) && !(state.bagStash || []).includes(id) && state.sp >= F.BAG_EQUIPS[id].price) F.buyItem(state, id);
  }
  autoPlaceStash(state);
  if (!state.springTripUsed && state.sp >= F.ITEMS.spring.price + 40) F.buyItem(state, 'spring');
  if (state.sp >= F.ITEMS.xueba.price) { F.buyItem(state, 'xueba'); }
  if (state.consumables.sticker < 1 && state.sp >= 25) F.buyItem(state, 'sticker');
  if (state.energyRounds === 0 && state.sp >= 20) F.buyItem(state, 'energy');
}

function shopRandom(state, rng) {
  let guard = 0;
  while (guard++ < 10) {
    const affordable = F.SHOP_ORDER.filter(id => {
      const d = F.ITEMS[id] || F.BAG_EQUIPS[id];
      if (!d || state.sp < d.price) return false;
      if (id.startsWith('bag') && id !== 'bagpack') {
        const lv = Number(id.slice(3));
        if (state.bag.level !== lv - 1) return false;
      }
      if (F.BAG_EQUIPS[id] && (state.bag.placed.some(p => p.id === id) || (state.bagStash || []).includes(id))) return false;
      if (id === 'spring' && state.springTripUsed) return false;
      return true;
    });
    if (!affordable.length) break;
    if (rng() < 0.35) break;
    F.buyItem(state, pick(affordable, rng));
  }
  autoPlaceStash(state);
}

// ============ 跑一局 ============
function playRun(seed, policy, metaHobbies) {
  const rng = mulberry32(seed);
  const { state } = F.createRun(makeSimMeta(metaHobbies), rng);
  const smart = policy === 'smart';
  const spAfter4 = [];
  let safety = 0;
  while (state.phase !== 'result' && safety++ < 400) {
    if (state.shop && state.shop.open) {
      (smart ? shopSmart : shopRandom)(state, rng);
      F.closeShop(state);
      continue;
    }
    if (state.questOffer) {
      const r = (rng() < 0.8 || F.QUESTS[state.questOffer].kind === 'warn') ? F.acceptQuest(state, state.questOffer) : F.rejectQuest(state);
      if (!r.ok) throw new Error('quest failed: ' + r.error);
      continue;
    }
    if (!state.settled) {
      if (state.phase === 'exam' && smart && !state.examPrepUsed && state.prep >= F.PREP_SPRINT_COST) F.usePrepSprint(state, 'math');
      if (smart) useRemovalsSmart(state, rng);
      else useRemovalsRandom(state, rng);
      // 0.6 定向抽取
      const drawTimes = smart ? 1 : (rng() < 0.5 ? 1 : 0);
      for (let d = 0; d < drawTimes; d++) {
        const free = (state.weeklyDraws || 0) > 0;
        if (!free && state.sp < F.DRAW_PRICE) break;
        if (!free) state.sp -= F.DRAW_PRICE;
        let r = F.drawBehaviorPick(state, rng);
        if (!r.ok && r.needReplace) {
          const pool = state.phase === 'exam' ? state.exam.pool : state.habitPool;
          const table = state.phase === 'exam' ? EXAM_PICK_SCORE : DAILY_PICK_SCORE;
          let worst = pool[0], worstScore = Infinity;
          for (const c of pool) { const sc = table[c.id] || 0; if (sc < worstScore) { worstScore = sc; worst = c; } }
          r = F.completeDrawReplace(state, worst.uid, rng);
        }
        if (!r.ok) break;
        if (free) state.weeklyDraws -= 1;
      }
      const r = F.settleRound(state, rng);
      if (!r.ok) throw new Error('settle failed: ' + r.error);
      if (state.phase === 'daily' && state.round % F.SHOP_EVERY === 0) {
        state.shop = { open: true, afterRound: state.round };
        (smart ? shopSmart : shopRandom)(state, rng);
        F.closeShop(state);
        if (state.round === 4) spAfter4.push(state.sp);
      }
    } else {
      const r = F.nextRound(state, rng);
      if (!r.ok) throw new Error('next failed: ' + r.error);
    }
  }
  return { state, spAfter4 };
}

function summarize(name, runs, policy, meta) {
  const totals = [], ch = [], ma = [], en = [], mathLv = {}, think = [], tiers = {}, exp = { chinese: [], math: [], english: [] }, raws = [];
  const sp4 = [], answered = [], hobbies = {}, poolSize = [], examPoolSize = [];
  const habits = {}, habitCount = [];
  for (let i = 0; i < runs; i++) {
    const { state, spAfter4 } = playRun(1000 + i * 37, policy, meta);
    const r = state.result;
    totals.push(r.total); raws.push(r.rawTotal); ch.push(r.scores.chinese); ma.push(r.scores.math); en.push(r.scores.english);
    mathLv[F.LEVELS[r.mathLevelIdx].key] = (mathLv[F.LEVELS[r.mathLevelIdx].key] || 0) + 1;
    think.push(r.thinking); tiers[r.tier.name] = (tiers[r.tier.name] || 0) + 1;
    sp4.push(spAfter4[0] || 0); answered.push(r.answered);
    exp.chinese.push(r.knowledge.chinese.exp); exp.math.push(r.knowledge.math.exp); exp.english.push(r.knowledge.english.exp);
    for (const h of r.hobbies) hobbies[h] = (hobbies[h] || 0) + 1;
    poolSize.push(state.habitPool.length); examPoolSize.push(state.exam.pool.length);
    habitCount.push((r.habits || []).length);
    for (const h of (r.habits || [])) habits[h] = (habits[h] || 0) + 1;
  }
  const avg = a => (a.reduce((x, y) => x + y, 0) / a.length).toFixed(1);
  const q = (a, p) => { const s = a.slice().sort((x, y) => x - y); return s[Math.floor((s.length - 1) * p)]; };
  console.log(`\n=== ${name} | policy=${policy} | meta=[${(meta || []).join(',')}] | runs=${runs} ===`);
  console.log(`总分 avg=${avg(totals)} p10=${q(totals, .1)} p25=${q(totals, .25)} p50=${q(totals, .5)} p75=${q(totals, .75)} p90=${q(totals, .9)} max=${Math.max(...totals)}`);
  console.log(`  卷面原始总分(未封顶) avg=${avg(raws)} p10=${q(raws,.1)} p50=${q(raws,.5)} p90=${q(raws,.9)} max=${Math.max(...raws)}`);
  console.log(`  语文 avg=${avg(ch)} | 数学 avg=${avg(ma)} | 英语 avg=${avg(en)} | 作答题数 avg=${avg(answered)}`);
  console.log(`  知识经验 avg: 语 ${avg(exp.chinese)} 数 ${avg(exp.math)} 英 ${avg(exp.english)}`);
  console.log(`  数学等级分布: ${JSON.stringify(mathLv)} | 思考 avg=${avg(think)} p10=${q(think, .1)} p50=${q(think, .5)} p90=${q(think, .9)}`);
  console.log(`  第4回合学习点 avg=${avg(sp4)} p10=${q(sp4, .1)} p50=${q(sp4, .5)} p90=${q(sp4, .9)}`);
  console.log(`  期末习惯池 avg=${avg(poolSize)} | 答题池 avg=${avg(examPoolSize)}`);
  console.log(`  档位分布: ${JSON.stringify(tiers)}`);
  console.log(`  爱好觉醒率: ${JSON.stringify(hobbies)}`);
  console.log(`  习惯养成 avg=${avg(habitCount)} | 分布: ${JSON.stringify(habits)}`);
}

if (require.main === module) {
  const runs = Number(process.argv[2] || 200);
  const policies = process.argv[3] ? [process.argv[3]] : ['smart', 'random'];
  for (const p of policies) {
    summarize('无局外爱好', runs, p, []);
    summarize('继承全爱好', runs, p, ['reading', 'sports', 'grind']);
  }
}

module.exports = { playRun, mulberry32, makeSimMeta, useRemovalsSmart, shopSmart, shopRandom, autoPlaceStash, DAILY_PICK_SCORE, EXAM_PICK_SCORE, useRemovalsRandom, pick };
