// B23 修复点截图复检：考试左栏 NaN→—、选校保底徽章+对象文案、商城固定关闭钮
const { chromium } = require('playwright-core');
const path = require('path');
const F = require('../engine.js');
const sim9 = require('./sim_v9.js');
const sim = require('./sim.js');
const { mulberry32 } = sim;
const URL = 'file:///' + path.resolve(__dirname, '..', 'index.html').replace(/\\/g, '/');
const OUT = path.join(__dirname, 'ui_review');

async function shoot(browser, name, stateObj, wait, actions, mobile) {
  const page = await (await browser.newContext({ viewport: mobile ? { width: 390, height: 844 } : { width: 1440, height: 1000 } })).newPage();
  await page.goto(URL);
  await page.evaluate(([s, m, rk, mk]) => { localStorage.clear(); localStorage.setItem(rk, s); localStorage.setItem(mk, m); }, [JSON.stringify(stateObj.state), JSON.stringify(stateObj.meta), 'fmr_run_v' + F.VERSION, 'fmr_meta_v' + F.VERSION]);
  await page.reload();
  await page.waitForTimeout(300);
  const cont = await page.locator('[data-act="continue"]').count();
  if (cont) { await page.click('[data-act="continue"]'); }
  await page.waitForTimeout(wait || 3000);
  if (actions) await actions(page);
  await page.screenshot({ path: path.join(OUT, name) });
  await page.close();
  console.log('shot:', name);
}

(async () => {
  const browser = await chromium.launch({ executablePath: 'C:/Program Files/Google/Chrome/Application/chrome.exe', headless: true });

  // 1) 考试局（高考 r3 未结算）——左栏应显示「— / 1000」而非 NaN
  let rng = mulberry32(5819);
  let meta = F.defaultMeta();
  meta.stageId = 'senior_y3';
  let st = F.createRun(meta, rng).state;
  F.beginLife(st, rng);
  let g = 0;
  while (g++ < 500) {
    if (st.phase === 'story') { F.beginLife(st, rng); continue; }
    if (st.phase === 'daily' && F.STAGE_CONFIG[st.stageId].trackChoose && !(st.track || []).length) F.setTrack(st, ['physics', 'chemistry', 'biology']);
    if (st.phase === 'exam' && st.round === 3 && !st.settled) break;
    try { sim9.settleStep(st, rng, true); } catch (e) { break; }
  }
  await shoot(browser, '13_exam_fixed.png', { state: st, meta }, 3500);

  // 2) 选校页：中考补考失败态（makeupBail）→ 普高应带 🛟 保底徽章 + bonus 格式化
  st = { phase: 'result', stageId: 'junior_y23', round: 5, maxRound: 5, examType: 'makeup', result: { examType: 'makeup', total: 73.5, full: 833.33, examSubjects: ['chinese', 'math', 'english', 'physics', 'chemistry'], tier: { id: 'fail', rank: 0, name: '留级' } }, makeupBail: true, makeupFrom: 'zhongkao', habits: [], negativeHabits: [], methods: [], equippedMethods: [], bag: { level: 1, placed: [] }, stats: { stamina: 50, brain: 50, mood: 50, stress: 50, efficiency: 50 }, exp: {}, counters: {}, hobbies: [], track: [], schoolId: null, board: [], hand: [], sessionLog: [], sp: 100, prep: 0, thinking: 5, unitIndex: 1 };
  await shoot(browser, '14_school_bail.png', { state: st, meta: F.defaultMeta() }, 1200);

  // 3) 商城弹层（桌面）：右上 ✕ 关闭钮 + 86vh 独立滚动
  rng = mulberry32(777);
  meta = F.defaultMeta();
  meta.stageId = 'senior_y1';
  st = F.createRun(meta, rng).state;
  F.beginLife(st, rng);
  g = 0;
  while (g++ < 400) {
    if (st.phase === 'story') { F.beginLife(st, rng); continue; }
    if (st.phase === 'daily' && st.round >= 4 && st.settled) break;
    try { sim9.settleStep(st, rng, true); } catch (e) { break; }
  }
  st.shop = { open: true, afterRound: st.round };
  st.sp = Math.max(st.sp, 260);
  await shoot(browser, '15_shop_fixed.png', { state: st, meta }, 1200);

  // 4) 390px 日常局：主按钮 sticky 可达 + toast 底部
  rng = mulberry32(5819);
  meta = F.defaultMeta();
  meta.stageId = 'junior_y23';
  st = F.createRun(meta, rng).state;
  F.beginLife(st, rng);
  g = 0;
  while (g++ < 400) {
    if (st.phase === 'story') { F.beginLife(st, rng); continue; }
    if (st.phase === 'daily' && st.round === 2 && !st.settled) break;
    try { sim9.settleStep(st, rng, false); } catch (e) { break; }
  }
  await shoot(browser, '16_mobile_actionbar.png', { state: st, meta }, 1500, null, true);

  await browser.close();
  console.log('ALL DONE');
})();
