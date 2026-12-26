/* V9 全流程平衡模拟：node tools/sim_v9.js [runs] [policy]
 * 跨全学段（小学低→…→高考→结局），含选校/选科/留级/继承，输出各学段档位与结局分布。
 */
const F = require('../engine.js');
const sim = require('./sim.js');

const { mulberry32, pick } = sim;

function settleStep(state, rng, smart, grind, workaholic, mid) { // V12 B13：mid=中阶（系统 smart + 放置 random） // V12 B12：grind=透支打法（负向贴课不清，stress 拉满）
  if (state.questOffer) {
    const q = F.QUESTS[state.questOffer];
    const r = (smart || rng() < 0.8 || q.kind === 'warn') ? F.acceptQuest(state, state.questOffer) : F.rejectQuest(state);
    if (!r.ok && !/没有这个任务|已经/.test(r.error || '')) throw new Error('quest: ' + r.error);
    return;
  }
  if (!state.settled) {
    // V11 R11-2：手牌放置（smart=贪心：正向放课时邻接最多格/负向放最少格；random=随机空格；每张牌放完为止）
    if (state.hand && state.hand.length) {
      const neg = [], pos = [];
      for (const c of state.hand) {
        const def = state.phase === 'exam' ? F.ANSWER_BEHAVIORS[c.id] : F.BEHAVIORS[c.id];
        const isNeg = state.phase === 'exam' ? (def && def.kind === 'negative') : (def && !def.positive);
        (isNeg ? neg : pos).push(c);
      }
      const courseSet = new Set(Object.keys(state.phase === 'exam' ? {} : (F.scheduleOf(state) || {})));
      const slotScore = (i) => F.NEIGHBORS[i].filter(n => state.board[n] && state.board[n].content && courseSet.has(state.board[n].content)).length;
      for (const c of neg.concat(pos)) {
        const empties = F.emptyHabitSlots(state);
        if (!empties.length) break;
        let pick;
        if (smart || workaholic || grind) { // V12 B20：workaholic/grind 智能放置（原接线丢失= random 克隆）；workaholic 留 sleep（B13 定案）
          const isNeg2 = neg.includes(c);
          let best = empties[0], bestV = isNeg2 ? Infinity : -Infinity;
          for (const e of empties) {
            const v = slotScore(e);
            if (isNeg2 ? v < bestV : v > bestV) { bestV = v; best = e; }
          }
          pick = best;
        } else {
          pick = empties[Math.floor(rng() * empties.length)];
        }
        const pr = F.placeHandCard(state, c.uid, pick);
        if (!pr.ok) throw new Error('place: ' + pr.error);
      }
      state.hand = [];
    }
    if (state.phase === 'exam' && smart && !state.examPrepUsed && state.prep >= F.PREP_SPRINT_COST) F.usePrepSprint(state, 'math');
    if (smart && !mid) sim.useRemovalsSmart(state, rng); // V12 B20：workaholic 透支型不清负向；grind 刷题型随机清
    else if (!mid && !workaholic) sim.useRemovalsRandom(state, rng);
    const drawTimes = (smart || grind || workaholic) ? 1 : (rng() < 0.5 ? 1 : 0); // V12 B20：透支/刷题型全量抽卡（smart/random 消费不变——parity 安全）
    for (let d = 0; d < drawTimes; d++) {
      const free = (state.weeklyDraws || 0) > 0;
      if (!free && state.sp < F.DRAW_PRICE) break;
      if (!free) state.sp -= F.DRAW_PRICE;
      let r = F.drawBehaviorPick(state, rng);
      if (!r.ok && r.needReplace) {
        const pool = state.phase === 'exam' ? state.exam.pool : state.habitPool;
        const table = state.phase === 'exam' ? sim.EXAM_PICK_SCORE : sim.DAILY_PICK_SCORE;
        let worst = pool[0], worstScore = Infinity;
        for (const c of pool) { const sc = table[c.id] || 0; if (sc < worstScore) { worstScore = sc; worst = c; } }
        r = F.completeDrawReplace(state, worst.uid, rng);
      }
      if (!r.ok) break;
      if (free) state.weeklyDraws -= 1;
    }
    // V12 R12-1：选项化事件——恒选选项 0（双侧零 rng，parity 稳定；applyChoice 记录 chosen）
    if (state.weekChoice && !state.weekChoice.chosen && state.pendingChoiceOptions) {
      const opts = state.pendingChoiceOptions.options || [];
      if (opts.length) {
        const cr = F.applyChoice(state, opts[0].id);
        if (!cr.ok) throw new Error('weekChoice: ' + cr.error);
      }
    }
    const r = F.settleRound(state, rng);
    if (!r.ok) throw new Error('settle: ' + r.error);
    if (state.phase === 'daily' && state.round % F.SHOP_EVERY === 0) {
      state.shop = { open: true, afterRound: state.round };
      (smart ? sim.shopSmart : sim.shopRandom)(state, rng);
      F.closeShop(state);
    }
  } else {
    const r = F.nextRound(state, rng);
    if (!r.ok) throw new Error('next: ' + r.error);
    // V12 B20 修复：rank0 结果产生于 nextRound→finishStage（原 settleRound 后补考块自 R11 起为死代码）——补考 1 回合在此建模
    if (state.result && state.result.tier && (state.result.tier.rank || 0) === 0 && state.result.examType && state.result.examType !== 'makeup') {
      F.startMakeupExam(state, rng);
      settleStep(state, rng, smart, grind, workaholic, mid);
      settleStep(state, rng, smart, grind, workaholic, mid);
    }
    for (const ev of (r.events || [])) {
      if (ev && ev.type === 'choice' && ev.id === 'yimo') {
        const pickId = smart ? 'yimo_review' : (rng() < 0.5 ? 'yimo_fail' : 'yimo_review');
        const cr = F.applyChoice(state, pickId);
        if (!cr.ok) throw new Error('choice: ' + cr.error);
      }
    }
  }
}

const TRACK_SMART = ['physics', 'chemistry', 'biology'];
const TRACK_POOL3 = [
  ['physics', 'chemistry', 'biology'], ['physics', 'chemistry', 'geography'], ['history', 'politics', 'geography'],
  ['physics', 'biology', 'politics'], ['history', 'geography', 'chemistry']
];

function playLife(seed, policy) {
  const rng = mulberry32(seed);
  const smart = policy === 'smart';
  let meta = F.defaultMeta();
  const stages = [];
  let retainedTotal = 0;
  let guard = 0;
  while (guard++ < 30) {
    const { state } = F.createRun(meta, rng);
    if (state.phase === 'story') F.beginLife(state, rng);
    let g2 = 0;
    while (g2++ < 500) {
      if (state.phase === 'result') break;
      if (state.phase === 'story') { F.beginLife(state, rng); continue; }
      if (state.phase === 'daily' && F.STAGE_CONFIG[state.stageId].trackChoose && !(state.track || []).length) {
        const t = smart ? TRACK_SMART : pick(TRACK_POOL3, rng);
        const r = F.setTrack(state, t);
        if (!r.ok && !/不能选科/.test(r.error || '')) throw new Error('track: ' + r.error);
      }
      settleStep(state, rng, smart, policy === 'grind', policy === 'workaholic', policy === 'mid');
    }
    const stageId = state.stageId;
    const tier = state.result && state.result.tier ? state.result.tier.name : '?';
    stages.push({ stageId, tier: tier, total: state.result ? state.result.total : null, school: state.schoolName || null });
    const after = state.stageAfter;
    if (after === 'ending') {
      const ending = F.computeEnding(state, meta);
      return { ending, meta, stages, retainedTotal };
    }
    // 选校节点
    if (after === 'school') {
      const opts = F.schoolOptions(state, 0).filter(o => o.eligible);
      if (opts.length) {
        const pickO = smart ? opts[0] : pick(opts, rng);
        const prevSchool = meta.currentSchool;
        const r = F.chooseSchool(state, pickO.id, 0);
        if (r.ok) {
          meta.currentSchool = { id: pickO.id, name: r.school.name, bonus: r.school.bonus || {} };
          // V11 R10-1：schoolJump 与 app.js 同构（普通校 → 更高档）
          if (prevSchool) {
            const rankOf = (id) => ({ s_putong: 1, s_teyi: 2, s_zhongdian: 2, s_guoji: 3, s_wenke: 3, s_lique: 4 }[id] || 0);
            if (rankOf(pickO.id) > rankOf(prevSchool.id) && /putong/.test(prevSchool.id)) meta.schoolJump = true;
          }
          meta.schoolHistory = meta.schoolHistory || [];
          meta.schoolHistory.push({ stage: stageId, school: pickO.id });
        }
      }
    }
    // 学段继承（对齐 app finalizeRun）
    const carry = F.endStage(state);
    Object.assign(meta, {
      statsCarry: carry.statsCarry, thinking: carry.thinking, logic: carry.logic, logics: carry.logics,
      prep: carry.prep, exp: carry.exp,
      habits: (state.habits || []).slice(), habitTrack: Object.assign({}, state.habitTrack || {}),
      genericTrack: Object.assign({}, state.genericTrack || {}),
      negativeHabits: (state.negativeHabits || []).slice(), negativeTrack: Object.assign({}, state.negativeTrack || {}),
      counters: Object.assign({}, state.counters || {}),
      eraFlags: (state.eraFlags || []).slice(),
      methods: (state.methods || []).map(m => ({ id: m.id, lv: m.lv, progress: m.progress || 0 })),
      equippedMethods: (state.equippedMethods || []).slice(),
      bag: { level: state.bag.level, placed: state.bag.placed.map(p => ({ id: p.id, x: p.x, y: p.y, rot: p.rot, prof: p.prof || 0 })) },
      track: (state.track || []).length ? state.track.slice() : null
    });
    if ((state.result.tier.rank || 0) === 0) {
      meta.retainedThisLife = (meta.retainedThisLife || 0) + 1;
      retainedTotal += 1;
    } else {
      const nid = F.nextStageId(meta.stageId);
      if (!nid) return { ending: null, meta, stages, retainedTotal };
      meta.stageId = nid;
    }
  }
  return { ending: null, meta, stages, retainedTotal };
}

function summarize(policy, runs) {
  const endings = {}, uni = {}, stageStats = {}, retained = [], scores = [], academics = [], lifeScores = [], habitsN = [], schools = {};
  for (let i = 0; i < runs; i++) {
    const { ending, stages, retainedTotal } = playLife(5000 + i * 91, policy);
    if (ending) {
      endings[ending.name] = (endings[ending.name] || 0) + 1;
      uni[ending.uniName] = (uni[ending.uniName] || 0) + 1;
      academics.push(ending.academic); lifeScores.push(ending.lifeScore); habitsN.push(ending.habitN);
    } else endings['(未到结局)'] = (endings['(未到结局)'] || 0) + 1;
    retained.push(retainedTotal);
    for (const s of stages) {
      const key = `${s.stageId}`;
      stageStats[key] = stageStats[key] || { tiers: {}, n: 0 };
      stageStats[key].tiers[s.tier] = (stageStats[key].tiers[s.tier] || 0) + 1;
      stageStats[key].n += 1;
      if (s.school) schools[s.school] = (schools[s.school] || 0) + 1;
    }
    if (ending) scores.push(ending.lifeScore);
  }
  const avg = a => a.length ? (a.reduce((x, y) => x + y, 0) / a.length).toFixed(1) : '-';
  const retainedRate = (retained.reduce((x, y) => x + y, 0) / Math.max(1, retained.length)).toFixed(2);
  console.log(`\n======== policy=${policy} | runs=${runs} ========`);
  console.log(`结局分布: ${JSON.stringify(endings)}`);
  console.log(`大学档: ${JSON.stringify(uni)}`);
  console.log(`人均留级次数: ${retainedRate} | 学力 avg=${avg(academics)} | lifeScore avg=${avg(lifeScores)} | 习惯 avg=${avg(habitsN)}`);
  console.log(`学校选择: ${JSON.stringify(schools)}`);
  for (const k of Object.keys(stageStats).sort()) {
    const s = stageStats[k];
    console.log(`  ${k} (n=${s.n}): ${JSON.stringify(s.tiers)}`);
  }
}

if (require.main === module) {
  const runs = Number(process.argv[2] || 100);
  const policy = process.argv[3] || null;
  if (policy) summarize(policy, runs);
  else { summarize('smart', runs); summarize('random', runs); }
}

module.exports = { playLife, summarize, settleStep };
