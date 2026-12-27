// B24 P1 修复点截图验证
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
  if (cont) { await page.click('[data-act="continue"]'); await page.waitForTimeout(400); }
  await page.waitForTimeout(wait || 1500);
  if (actions) await actions(page);
  await page.screenshot({ path: path.join(OUT, name) });
  await page.close();
  console.log('shot:', name);
}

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

(async () => {
  const browser = await chromium.launch({ executablePath: 'C:/Program Files/Google/Chrome/Application/chrome.exe', headless: true });

  // 17 菜单（三步循环短句）——清存档
  {
    const page = await (await browser.newContext({ viewport: { width: 1440, height: 1000 } })).newPage();
    await page.goto(URL);
    await page.evaluate(() => localStorage.clear());
    await page.reload();
    await page.waitForTimeout(500);
    await page.screenshot({ path: path.join(OUT, '17_menu_b24.png') });
    await page.close();
    console.log('shot: 17_menu_b24.png');
  }

  // 18 日常侧栏（知识等级折叠）+ 商城（下一档+已拥有 chips）
  const daily = craft('senior_y1', 777, (s) => s.phase === 'daily' && s.round >= 4 && s.settled, true);
  daily.state.shop = { open: true, afterRound: daily.state.round };
  daily.state.sp = Math.max(daily.state.sp, 260);
  await shoot(browser, '18_shop_b24.png', daily, 1500);

  // 19 日常侧栏折叠（无商城态）
  const daily2 = craft('junior_y23', 5819, (s) => s.phase === 'daily' && s.round === 2 && !s.settled, false);
  await shoot(browser, '19_daily_fold_b24.png', daily2, 3000);

  // 20 选科预览（高二带 track）
  const track = craft('senior_y2', 555, (s) => s.phase === 'daily' && (s.track || []).length > 0, true);
  await shoot(browser, '20_track_b24.png', track, 3000);

  // 21 结局复盘折叠（高考结束）
  const ending = craft('senior_y3', 5819, (s) => s.stageAfter === 'ending', true);
  await shoot(browser, '21_ending_b24.png', ending, 3500, async (p) => {
    const b = await p.locator('[data-act="show-ending"]').count();
    if (b) { await p.click('[data-act="show-ending"]'); await p.waitForTimeout(600); }
  });

  await browser.close();
  console.log('ALL DONE');
})();
