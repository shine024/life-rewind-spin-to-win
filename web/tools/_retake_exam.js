// 考试局截图重拍（等滚动动画结束）
const { chromium } = require('playwright-core');
const path = require('path');
const F = require('../engine.js');
const sim9 = require('./sim_v9.js');
const sim = require('./sim.js');
const { mulberry32 } = sim;
const URL = 'file:///' + path.resolve(__dirname, '..', 'index.html').replace(/\\/g, '/');

(async () => {
  const rng = mulberry32(5819);
  const meta = F.defaultMeta();
  meta.stageId = 'senior_y3';
  const { state } = F.createRun(meta, rng);
  F.beginLife(state, rng);
  let g = 0;
  while (g++ < 500) {
    if (state.phase === 'story') { F.beginLife(state, rng); continue; }
    if (state.phase === 'daily' && F.STAGE_CONFIG[state.stageId].trackChoose && !(state.track || []).length) F.setTrack(state, ['physics', 'chemistry', 'biology']);
    if (state.phase === 'exam' && state.round === 3 && !state.settled) break;
    try { sim9.settleStep(state, rng, true); } catch (e) { break; }
  }
  console.log('craft: phase=' + state.phase, 'r' + state.round, 'settled=' + state.settled);
  const browser = await chromium.launch({ executablePath: 'C:/Program Files/Google/Chrome/Application/chrome.exe', headless: true });
  const page = await (await browser.newContext({ viewport: { width: 1440, height: 1000 } })).newPage();
  await page.goto(URL);
  await page.evaluate(([s, m, rk, mk]) => { localStorage.clear(); localStorage.setItem(rk, s); localStorage.setItem(mk, m); }, [JSON.stringify(state), JSON.stringify(meta), 'fmr_run_v' + F.VERSION, 'fmr_meta_v' + F.VERSION]);
  await page.reload();
  await page.waitForTimeout(300);
  const cont = await page.locator('[data-act="continue"]').count();
  if (cont) { await page.click('[data-act="continue"]'); }
  await page.waitForTimeout(3500);
  await page.screenshot({ path: path.join(__dirname, 'ui_review', '04_exam_board.png') });
  await browser.close();
  console.log('04 re-taken');
})();
