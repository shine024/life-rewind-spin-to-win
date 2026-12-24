/* 生成用于浏览器 UI 测试/截图的中间状态（0.6）：node tools/gen_states.js */
const fs = require('fs');
const path = require('path');
const F = require('../engine.js');
const sim = require('./sim.js');

function step(state, rng, opts) {
  const keepNeg = !!(opts && opts.keepNeg);
  if (state.questOffer) { F.acceptQuest(state, state.questOffer); return; }
  if (!state.settled) {
    if (!keepNeg) sim.useRemovalsSmart(state, rng);
    if ((state.weeklyDraws || 0) > 0) F.drawBehaviorPick(state, rng);
    const r = F.settleRound(state, rng);
    if (!r.ok) throw new Error('settle failed: ' + r.error);
    if (state.phase === 'daily' && state.round % F.SHOP_EVERY === 0) {
      state.shop = { open: true, afterRound: state.round };
      sim.shopSmart(state, rng);
      F.closeShop(state);
    }
  } else {
    const r = F.nextRound(state, rng);
    if (!r.ok) throw new Error('next failed: ' + r.error);
  }
}

function make(seed, stop, opts) {
  const rng = sim.mulberry32(seed);
  const { state } = F.createRun(sim.makeSimMeta ? sim.makeSimMeta([]) : F.defaultMeta(), rng);
  let guard = 0;
  while (!stop(state) && guard++ < 400) step(state, rng, opts);
  if (guard >= 400) throw new Error('gen_states: stop condition never met');
  return state;
}

const outDir = __dirname;
const states = {};

// 1) 日常局 2 第 5 周，待结算（背包已有装备）
states.dailyMid = make(1000, s => s.phase === 'daily' && s.dailyIndex === 1 && s.round === 5 && !s.settled);
// 2) 商城打开（第 4 周结算后）
states.shop = make(1000, s => s.phase === 'daily' && s.round === 4 && s.settled);
states.shop.shop = { open: true, afterRound: 4 };
// 3) 系统任务待选
states.quest = make(1000, s => !!s.questOffer);
// 4) 考试第 1 周 / 第 5 周
states.exam1 = make(1444, s => s.phase === 'exam' && s.round === 1 && !s.settled);
states.exam5 = make(1444, s => s.phase === 'exam' && s.round === 5 && !s.settled);
// 5) 完整结算
states.result = make(1444, s => s.phase === 'result');
// 6) 日常局 1 第 3 周：池里带负向 + 订正贴/重摇券 + 锁定券
states.dailyNeg = make(1000, s => s.phase === 'daily' && s.dailyIndex === 0 && s.round === 3 && !s.settled, { keepNeg: true });
states.dailyNeg.consumables.sticker = 2;
states.dailyNeg.consumables.reroll = 2;
states.dailyNeg.consumables.lockticket = 1;
states.dailyNeg.weeklyDraws = 1;
// 7) 背包场景：3×2 背包 + 一件触出口装备 + 一件待放置
states.bag = make(2000, s => s.phase === 'daily' && s.dailyIndex === 1 && s.round === 2 && !s.settled);
states.bag.bag.level = 1;
states.bag.bag.placed = [{ id: 'book', x: 2, y: 0, rot: 0, prof: 3 }];
states.bag.bagStash = ['sports'];
states.bag.sp = 200;

for (const [name, st] of Object.entries(states)) {
  fs.writeFileSync(path.join(outDir, 'state_' + name + '.json'), JSON.stringify(st));
  console.log(name, 'phase=', st.phase, 'dailyIndex=', st.dailyIndex, 'round=', st.round, 'sp=', F.r1(st.sp),
    'bag=', JSON.stringify(st.bag), 'stash=', (st.bagStash || []).join(','),
    'pool=', st.phase === 'exam' ? (st.exam.pool || []).length : st.habitPool.length,
    'questOffer=', st.questOffer || null, 'weekEvent=', st.weekEvent ? st.weekEvent.id : null,
    'habits=', (st.habits || []).join(','), 'settled=', st.settled,
    'result=', st.result ? st.result.tier.name + ' ' + st.result.total : null);
}
