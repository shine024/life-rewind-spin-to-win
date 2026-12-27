// UI 评审截图采集：覆盖 e2e_v9 未产出的页面（菜单/序章/考试局/商城/结局尾声/移动端商城/背包/方法配置）
// 产出：web/tools/ui_review/*.png（发给高级模型审稿用）
const { chromium } = require('playwright-core');
const fs = require('fs');
const path = require('path');
const F = require('../engine.js');
const sim9 = require('./sim_v9.js');
const sim = require('./sim.js');

const URL = 'file:///' + path.resolve(__dirname, '..', 'index.html').replace(/\\/g, '/');
const OUT = path.join(__dirname, 'ui_review');
if (!fs.existsSync(OUT)) fs.mkdirSync(OUT, { recursive: true });
const RUN_KEY = 'fmr_run_v' + F.VERSION;
const META_KEY = 'fmr_meta_v' + F.VERSION;

const { mulberry32, pick } = sim;

function craft(stageId, seed, stop, smart) {
  const rng = mulberry32(seed);
  const meta = F.defaultMeta();
  meta.stageId = stageId;
  const { state } = F.createRun(meta, rng);
  F.beginLife(state, rng);
  let g = 0;
  while (g++ < 500 && !stop(state)) {
    if (state.phase === 'result') break;
    if (state.phase === 'story') { F.beginLife(state, rng); continue; }
    if (state.phase === 'daily' && F.STAGE_CONFIG[state.stageId].trackChoose && !(state.track || []).length) F.setTrack(state, ['physics', 'chemistry', 'biology']);
    try { sim9.settleStep(state, rng, !!smart); } catch (e) { break; }
  }
  return { state, meta };
}

async function shoot(browser, name, stateObj, actions, mobile, preOpen) {
  const page = await (await browser.newContext({ viewport: mobile ? { width: 390, height: 844 } : { width: 1440, height: 1000 } })).newPage();
  await page.goto(URL);
  await page.evaluate(({ s, m, rk, mk }) => {
    localStorage.clear();
    localStorage.setItem(rk, s);
    localStorage.setItem(mk, m);
  }, { s: JSON.stringify(stateObj.state), m: JSON.stringify(stateObj.meta), rk: RUN_KEY, mk: META_KEY });
  await page.reload();
  await page.waitForTimeout(300);
  const cont = await page.locator('[data-act="continue"]').count();
  if (cont && preOpen !== 'menu') { await page.click('[data-act="continue"]'); await page.waitForTimeout(400); }
  if (actions) await actions(page);
  await page.screenshot({ path: path.join(OUT, name) });
  await page.close();
  console.log('shot:', name);
}

(async () => {
  const browser = await chromium.launch({ executablePath: 'C:/Program Files/Google/Chrome/Application/chrome.exe', headless: true });

  // 1) 主菜单（无存档）
  await shoot(browser, '01_menu.png', craft('junior_y1', 91, () => false), async (p) => {
    await p.evaluate(() => localStorage.removeItem('fmr_run_v' + '9'));
  }, false, 'menu').catch(async () => {
    // menu 需要 start-new 前的初始页——直接清 localStorage reload
    const page = await (await browser.newContext({ viewport: { width: 1440, height: 1000 } })).newPage();
    await page.goto(URL);
    await page.evaluate(() => localStorage.clear());
    await page.reload();
    await page.waitForTimeout(400);
    await page.screenshot({ path: path.join(OUT, '01_menu.png') });
    await page.close();
    console.log('shot: 01_menu.png (fallback)');
  });

  // 2) 序章剧情
  const story = (() => { const rng = mulberry32(7); const meta = F.defaultMeta(); const { state } = F.createRun(meta, rng); return { state, meta }; })();
  await shoot(browser, '02_prologue.png', story, null);

  // 3) 日常局盘面（中期，盘上有行为+手牌）——用 B21 的 phone 场景截图
  fs.copyFileSync(path.join(__dirname, 'shot_b21_choice.png'), path.join(OUT, '03_daily_board.png'));
  console.log('shot: 03_daily_board.png (from shot_b21_choice)');

  // 4) 考试局盘面（高考末轮：题目+答题手牌）
  const exam = craft('senior_y3', 5819, (s) => s.phase === 'exam' && s.round === 3 && !s.settled, true);
  await shoot(browser, '04_exam_board.png', exam, null);

  // 5) 商城（扩到 lv2 背包 + 有积分的日常局）
  const shop = craft('senior_y1', 777, (s) => s.phase === 'daily' && s.round >= 4 && s.settled, true);
  shop.state.shop = { open: true, afterRound: shop.state.round };
  shop.state.sp = Math.max(shop.state.sp, 260);
  await shoot(browser, '05_shop.png', shop, null);

  // 6) 结局页 + 尾声幕（高考完成的 ending 态）
  const ending = craft('senior_y3', 5819, (s) => s.stageAfter === 'ending', true);
  await shoot(browser, '06_ending.png', ending, async (p) => {
    const b = await p.locator('[data-act="show-ending"]').count();
    if (b) { await p.click('[data-act="show-ending"]'); await p.waitForTimeout(600); }
  });

  // 7) 移动端日常局（390px）
  const mob = craft('junior_y23', 5819, (s) => s.phase === 'daily' && s.round === 2 && !s.settled, false);
  await shoot(browser, '07_mobile_daily.png', mob, null, true);

  // 8) 移动端商城（390px）
  const mobShop = craft('senior_y1', 777, (s) => s.phase === 'daily' && s.round >= 4 && s.settled, true);
  mobShop.state.shop = { open: true, afterRound: mobShop.state.round };
  mobShop.state.sp = Math.max(mobShop.state.sp, 260);
  await shoot(browser, '08_mobile_shop.png', mobShop, null, true);

  await browser.close();
  console.log('DONE →', OUT);
})();

async function page_click(p, sel, times) {
  for (let i = 0; i < times; i++) { const c = await p.locator(sel).count(); if (!c) break; await p.click(sel); await p.waitForTimeout(300); }
}
