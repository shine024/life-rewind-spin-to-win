// B21 定向 UI 验证：新事件选项卡的渲染与点击路由（seed 5819 phone @ junior_y23 w3 确定性触发）
const { chromium } = require('playwright-core');
const fs = require('fs');
const path = require('path');
const F = require('../engine.js');
const sim9 = require('./sim_v9.js');
const sim = require('./sim.js');

const URL = 'file:///' + path.resolve(__dirname, '..', 'index.html').replace(/\\/g, '/');
const RUN_KEY = 'fmr_run_v' + F.VERSION;
const META_KEY = 'fmr_meta_v' + F.VERSION;

(async () => {
  // 构造：junior_y23 w2 结算完成态（next 一步即进 w3 spin → phone 事件）
  const rng = sim.mulberry32(5819);
  const meta = F.defaultMeta();
  meta.stageId = 'junior_y23';
  const { state } = F.createRun(meta, rng);
  F.beginLife(state, rng);
  let g = 0, ok = false;
  while (g++ < 400) {
    if (state.phase === 'story') { F.beginLife(state, rng); continue; }
    if (state.phase === 'daily' && F.STAGE_CONFIG[state.stageId].trackChoose && !(state.track || []).length) F.setTrack(state, ['physics', 'chemistry', 'biology']);
    if (state.phase === 'daily' && state.stageId === 'junior_y23' && state.round === 3) { ok = true; break; } // w3 开局（事件已 spin 出）
    sim9.settleStep(state, rng, true);
  }
  if (!ok) { console.log('未到达 w3 事件位'); process.exit(1); }
  // 回退到 w2 settled 态：直接重放——改为停在 w2 结算后
  console.log('注意：构造位 = w3 spin 后（事件在 nextRound 时弹）。改用 w2 settled 态让页面自己推进。');
  // 重新构造：停 w2 settled
  const rng2 = sim.mulberry32(5819);
  const meta2 = F.defaultMeta();
  meta2.stageId = 'junior_y23';
  const s2 = F.createRun(meta2, rng2).state;
  F.beginLife(s2, rng2);
  g = 0;
  let stopped = false;
  while (g++ < 400) {
    if (s2.phase === 'story') { F.beginLife(s2, rng2); continue; }
    if (s2.phase === 'daily' && F.STAGE_CONFIG[s2.stageId].trackChoose && !(s2.track || []).length) F.setTrack(s2, ['physics', 'chemistry', 'biology']);
    if (s2.phase === 'daily' && s2.stageId === 'junior_y23' && s2.round === 3) { stopped = true; break; }
    if (s2.phase === 'daily' && s2.stageId === 'junior_y23' && s2.round === 2 && s2.settled) { stopped = true; break; }
    sim9.settleStep(s2, rng2, true);
  }
  console.log('构造停止位:', stopped ? 'OK' : 'FAIL', '| phase=' + s2.phase, 'r' + s2.round, 'settled=' + s2.settled);
  s2.counters.playHeavyStreak = 3; // B21 定向测试：补上 phone 触发条件（构造态无历史）

  const browser = await chromium.launch({ executablePath: 'C:/Program Files/Google/Chrome/Application/chrome.exe', headless: true });
  const errors = [];
  const page = await (await browser.newContext({ viewport: { width: 1440, height: 1000 } })).newPage();
  page.on('pageerror', e => errors.push('pageerror: ' + e.message));
  await page.goto(URL);
  await page.evaluate(({ s, m, rk, mk }) => {
    localStorage.clear();
    localStorage.setItem(rk, s);
    localStorage.setItem(mk, m);
  }, { s: JSON.stringify(s2), m: JSON.stringify(meta2), rk: RUN_KEY, mk: META_KEY });
  await page.reload();
  await page.waitForTimeout(300);
  const cont = await page.locator('[data-act="continue"]').count();
  if (cont) { await page.click('[data-act="continue"]'); await page.waitForTimeout(400); }

  // 点主按钮推进 → w3 spin → phone 选项卡应弹出
  const nextBtn = await page.locator('[data-act="primary"]').count();
  if (!nextBtn) { console.log('FAIL: 主按钮不存在'); await browser.close(); process.exit(1); }
  await page.evaluate(() => { Math.random = () => 0.05; }); // 强制 phone 命中（0.05 < NEG_EVENT_RATE，且 ≥ storm 0.04/fight 0.03 让前置 miss）
  await page.click('[data-act="primary"]');
  await page.waitForTimeout(500);
  const cardShown = await page.locator('[data-act="choice-pick"]').count();
  console.log('选项卡按钮数:', cardShown, cardShown >= 2 ? '✅ 选项卡弹出' : '❌ 未弹出');
  if (cardShown >= 2) {
    // 点第二项「躲着继续刷」
    await page.locator('[data-act="choice-pick"]').nth(1).click();
    await page.waitForTimeout(400);
    const after = await page.locator('[data-act="choice-pick"]').count();
    const mood = await page.evaluate(() => window.G ? window.G.stats.mood : null);
    console.log('点击后卡片残留:', after, after === 0 ? '✅ 关闭' : '❌ 未关闭', '| mood=', mood);
    await page.screenshot({ path: path.join(__dirname, 'shot_b21_choice.png') });
  }
  console.log('pageerrors:', errors.length);
  await browser.close();
})();
