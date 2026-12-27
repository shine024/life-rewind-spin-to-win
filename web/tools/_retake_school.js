// 14 号重拍：真实 board + 覆写补考失败态（保底徽章验证）
const path = require('path');
const F = require('../engine.js');
const sim9 = require('./sim_v9.js');
const sim = require('./sim.js');
const { chromium } = require('playwright-core');
const { mulberry32 } = sim;
const URL = 'file:///' + path.resolve(__dirname, '..', 'index.html').replace(/\\/g, '/');
(async () => {
  const rng = mulberry32(4242);
  const meta = F.defaultMeta();
  meta.stageId = 'junior_y23';
  const { state } = F.createRun(meta, rng);
  F.beginLife(state, rng);
  let g = 0;
  while (g++ < 500 && state.phase !== 'result') {
    if (state.phase === 'story') { F.beginLife(state, rng); continue; }
    if (state.phase === 'daily' && F.STAGE_CONFIG[state.stageId].trackChoose && !(state.track || []).length) F.setTrack(state, ['physics', 'chemistry', 'biology']);
    try { sim9.settleStep(state, rng, true); } catch (e) { break; }
  }
  console.log('board cells:', Array.isArray(state.board) ? state.board.length : 'none', '| phase:', state.phase, '| stageAfter:', state.stageAfter);
  state.result = { examType: 'makeup', total: 73.5, full: 833.33, examSubjects: ['chinese', 'math', 'english', 'physics', 'chemistry'], tier: { id: 'fail', rank: 0, name: '留级' } };
  state.makeupBail = true;
  state.makeupFrom = 'zhongkao';
  const browser = await chromium.launch({ executablePath: 'C:/Program Files/Google/Chrome/Application/chrome.exe', headless: true });
  const page = await (await browser.newContext({ viewport: { width: 1440, height: 1000 } })).newPage();
  await page.goto(URL);
  await page.evaluate(([s, m, rk, mk]) => { localStorage.clear(); localStorage.setItem(rk, s); localStorage.setItem(mk, m); }, [JSON.stringify(state), JSON.stringify(meta), 'fmr_run_v' + F.VERSION, 'fmr_meta_v' + F.VERSION]);
  await page.reload();
  await page.waitForTimeout(300);
  const cont = await page.locator('[data-act="continue"]').count();
  if (cont) { await page.click('[data-act="continue"]'); await page.waitForTimeout(400); }
  const btn = await page.locator('[data-act="enter-school"]').count();
  if (btn) { await page.click('[data-act="enter-school"]'); await page.waitForTimeout(500); }
  await page.screenshot({ path: path.join(__dirname, 'ui_review', '14_school_bail.png') });
  await browser.close();
  console.log('14 re-taken');
})();
