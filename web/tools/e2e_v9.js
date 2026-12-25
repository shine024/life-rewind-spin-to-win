/* V9 全流程 e2e：序章→日常→选校→选科→高考→结局（浏览器点击流 + 截图 + 390px + bundle 一致性）
 * node tools/e2e_v9.js
 */
const { chromium } = require('playwright-core');
const fs = require('fs');
const path = require('path');
const F = require('../engine.js');
const sim9 = require('./sim_v9.js');
const sim = require('./sim.js');

const URL = 'file:///' + path.resolve(__dirname, '..', 'index.html').replace(/\\/g, '/');
const SHOT = (name) => path.join(__dirname, name);
const RUN_KEY = 'fmr_run_v' + F.VERSION;
const META_KEY = 'fmr_meta_v' + F.VERSION;

// ---------- 引擎侧推进到关键 state ----------
function pushState(state, meta) {
  fs.writeFileSync(path.join(__dirname, 'state_v9_tmp.json'), JSON.stringify({ state, meta }));
}

function advanceUntil(state, rng, stop) {
  let g = 0;
  while (g++ < 600) {
    if (stop(state)) return true;
    if (state.phase === 'story') { F.beginLife(state, rng); continue; }
    if (state.phase === 'daily' && F.STAGE_CONFIG[state.stageId].trackChoose && !(state.track || []).length) {
      F.setTrack(state, ['physics', 'chemistry', 'biology']);
    }
    sim9.settleStep(state, rng, true);
  }
  return false;
}

async function loadAndProbe(browser, errors, stateObj, wait, actions, mobile) {
  const page = await (await browser.newContext({ viewport: mobile ? { width: 390, height: 844 } : { width: 1440, height: 1000 } })).newPage();
  page.on('console', m => { if (m.type() === 'error') errors.push('console: ' + m.text()); });
  page.on('pageerror', e => errors.push('pageerror: ' + e.message));
  await page.goto(URL);
  const sStr = JSON.stringify(stateObj.state);
  const mStr = JSON.stringify(stateObj.meta);
  await page.evaluate(({ s, m, rk, mk }) => {
    localStorage.clear();
    localStorage.setItem(rk, s);
    localStorage.setItem(mk, m);
  }, { s: sStr, m: mStr, rk: RUN_KEY, mk: META_KEY });
  await page.reload();
  await page.waitForTimeout(300);
  const cont = await page.locator('[data-act="continue"]').count();
  if (cont) { await page.click('[data-act="continue"]'); await page.waitForTimeout(wait); }
  else await page.waitForTimeout(wait);
  if (actions) await actions(page);
  return page;
}

(async () => {
  const browser = await chromium.launch({ executablePath: 'C:/Program Files/Google/Chrome/Application/chrome.exe', headless: true });
  const errors = [];
  const report = [];

  // 0) bundle 一致性校验
  const bundle = fs.readFileSync(path.join(__dirname, '..', 'data', 'bundle.js'), 'utf8');
  const dataDir = path.join(__dirname, '..', 'data');
  const camelize = (s) => s.replace(/_([a-z])/g, (_, c) => c.toUpperCase());
  const files = fs.readdirSync(dataDir).filter(f => f.endsWith('.json') && f !== 'bundle.js');
  let bundleOk = true;
  for (const f of files) {
    const key = camelize(f.replace(/\.json$/, ''));
    const raw = JSON.parse(fs.readFileSync(path.join(dataDir, f), 'utf8'));
        if (!bundle.includes(`  ${key}: `)) { bundleOk = false; errors.push(`bundle 缺少键 ${key}`); }
  }
  report.push(`bundle 一致性: ${bundleOk ? 'OK' : 'FAIL'} (${files.length} json)`);

  // 1) 序章全流程（含点击推进两幕）
  {
    const page = await (await browser.newContext({ viewport: { width: 1440, height: 1000 } })).newPage();
    page.on('console', m => { if (m.type() === 'error') errors.push('console: ' + m.text()); });
    page.on('pageerror', e => errors.push('pageerror: ' + e.message));
    await page.goto(URL);
    await page.evaluate(() => localStorage.clear());
    await page.reload();
    await page.click('[data-act="start-new"]');
    await page.waitForTimeout(150);
    const acts = await page.locator('.prologue-dots .dot').count();
    await page.click('[data-act="story-advance"]'); // 第一幕推进 beat
    await page.click('[data-act="story-advance"]');
    await page.click('[data-act="story-advance"]'); // 到第二幕
    await page.waitForTimeout(120);
    const title2 = await page.textContent('.prologue-title');
    await page.click('[data-act="story-skip"]');
    await page.waitForTimeout(1200);
    const primary = await page.locator('[data-act="primary"]').count();
    report.push(`序章: 幕数=${acts} 第二幕标题=${title2.trim()} 跳过后主按钮=${primary}`);
    await page.screenshot({ path: SHOT('shot_v9_daily1.png') });
    await page.close();
  }

  // 2) 选校页（推到 junior_y23 学段末：中考后升高中 gate=senior）
  {
    const rng = sim.mulberry32(4242);
    const meta = F.defaultMeta();
    const { state } = F.createRun(meta, rng);
    F.beginLife(state, rng);
    // 快进：直接建初中后段学段，推完初二三到 result
    meta.stageId = 'junior_y23';
    const s2 = F.createRun(meta, rng).state;
    F.beginLife(s2, rng);
    advanceUntil(s2, rng, st => st.phase === 'result');
    pushState(s2, meta);
    const page = await loadAndProbe(browser, errors, { state: s2, meta }, 400);
    const isResult = await page.locator('.result-card').count();
    const btn = await page.locator('[data-act="enter-school"]').count();
    if (btn) {
      await page.click('[data-act="enter-school"]');
      await page.waitForTimeout(300);
      const cards = await page.locator('.school-card').count();
      const pickable = await page.locator('[data-act="school-pick"]:not([disabled])').first();
      await page.screenshot({ path: SHOT('shot_v9_school.png') });
      if (await pickable.count()) {
        await pickable.click();
        await page.waitForTimeout(1200);
        const newPhase = await page.textContent('.phase-pill');
        report.push(`选校页: result=${isResult > 0} 学校卡片=${cards} 选择后阶段=${newPhase.trim()}`);
      } else report.push(`选校页: 无可报学校（异常）`);
    } else report.push(`选校页: enter-school 按钮=${btn}（异常，stageAfter=${s2.stageAfter}）`);
    await page.close();
  }

  // 3) 选科页（senior_y2 第一周）
  {
    const rng = sim.mulberry32(555);
    const meta = F.defaultMeta();
    meta.stageId = 'senior_y2';
    const { state } = F.createRun(meta, rng);
    F.beginLife(state, rng);
    pushState(state, meta);
    const page = await loadAndProbe(browser, errors, { state, meta }, 400);
    const btns = await page.locator('.track-btn').count();
    await page.click('[data-act="track-toggle"][data-id="physics"]');
    await page.waitForTimeout(80);
    await page.click('[data-act="track-toggle"][data-id="chemistry"]');
    await page.waitForTimeout(80);
    await page.click('[data-act="track-toggle"][data-id="biology"]');
    await page.waitForTimeout(80);
    await page.screenshot({ path: SHOT('shot_v9_track.png') });
    const confirmOk = await page.locator('[data-act="track-confirm"]:not([disabled])').count();
    if (confirmOk) {
      await page.click('[data-act="track-confirm"]');
      await page.waitForTimeout(400);
      const pill = await page.textContent('.phase-pill');
      report.push(`选科页: 按钮=${btns} 确认后=${pill.trim()}`);
    } else report.push(`选科页: 确认不可用（异常）`);
    await page.close();
  }

  // 4) 结局页（快速到高考结局）
  {
    const { playLife } = sim9;
    const { ending, meta } = playLife(777, 'smart');
    if (ending) {
      // 用引擎生成一个 result 态
      const rng = sim.mulberry32(888);
      const m2 = JSON.parse(JSON.stringify(meta));
      m2.stageId = 'senior_y3';
      const { state } = F.createRun(m2, rng);
      F.beginLife(state, rng);
      advanceUntil(state, rng, st => st.phase === 'result');
      const metaWithEnding = JSON.parse(JSON.stringify(meta));
      metaWithEnding.lastEnding = ending;
      metaWithEnding.endings = [{ life: 1, id: ending.id, name: ending.name, score: ending.lifeScore }];
      metaWithEnding.stageId = 'junior_y1'; // finalizeRun 后的状态（newLifeReset 已跑）
      pushState(state, metaWithEnding);
      const page = await loadAndProbe(browser, errors, { state, meta: metaWithEnding }, 400, async (p) => {
        const show = await p.locator('[data-act="show-ending"]').count();
        if (show) { await p.click('[data-act="show-ending"]'); await p.waitForTimeout(400); }
      });
      const endingCard = await page.locator('.ending-card').count();
      const artN = await page.locator('.end-art').count();
      await page.screenshot({ path: SHOT('shot_v9_ending.png') });
      const next = await page.locator('[data-act="next-life"]').count();
      if (next) {
        // R7：首次点击不立即开新世——先播 epilogue 尾声幕，断言层与首拍，再跳过
        await page.click('[data-act="next-life"]');
        await page.waitForTimeout(300);
        const epLayer = await page.locator('.epilogue-layer.on').count();
        const epBeat = epLayer ? (await page.locator('.epilogue-beat').textContent()).trim() : '';
        const epHl = epLayer ? (await page.locator('.epilogue-hl').textContent()).trim() : '';
        if (epLayer) {
          await page.click('.epilogue-skip');
          await page.waitForTimeout(800);
        }
        const prologueAgain = await page.locator('.prologue-card').count();
        report.push(`结局页: 卡片=${endingCard} 简图元素=${artN} 结局=${ending.name}(${ending.lifeScore}分) 尾声幕=${epLayer > 0} 首拍="${epBeat}" 高光="${epHl}" 下一世回序章=${prologueAgain > 0}`);
      } else report.push(`结局页: 卡片=${endingCard} 但无 next-life 按钮`);
    } else report.push('结局页: playLife 未到结局（异常）');
    try { if (page) await page.close(); } catch (e) {}
  }

  // 5) 390px 溢出检查（序章/选科/选校/结局/日常）
  {
    const ctx = await browser.newContext({ viewport: { width: 390, height: 844 } });
    const page = await ctx.newPage();
    page.on('console', m => { if (m.type() === 'error') errors.push('console: ' + m.text()); });
    page.on('pageerror', e => errors.push('pageerror: ' + e.message));
    await page.goto(URL);
    await page.evaluate(() => localStorage.clear());
    await page.reload();
    const overflowMenu = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
    await page.click('[data-act="start-new"]');
    await page.waitForTimeout(200);
    const overflowStory = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
    await page.screenshot({ path: SHOT('shot_v9_mobile_story.png') });
    await page.click('[data-act="story-skip"]');
    await page.waitForTimeout(1200);
    const overflowDaily = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
    await page.screenshot({ path: SHOT('shot_v9_mobile_daily.png') });
    report.push(`390px 溢出: 菜单=${overflowMenu} 序章=${overflowStory} 日常=${overflowDaily}`);
    await ctx.close();
  }

  // 6) 390px 选校/选科/结局页溢出
  {
    const rows = [];
    const mkState = (stageId, seed, mutate) => {
      const rng = sim.mulberry32(seed);
      const meta = F.defaultMeta();
      meta.stageId = stageId;
      const { state } = F.createRun(meta, rng);
      F.beginLife(state, rng);
      if (mutate) mutate(state, meta, rng);
      return { state, meta };
    };
    const school = mkState('junior_y23', 4242, (st, mt, rng) => advanceUntil(st, rng, s2 => s2.phase === 'result'));
    const track = mkState('senior_y2', 555, null);
    const sc = await loadAndProbe(browser, errors, school, 400, async (p) => {
      const b = await p.locator('[data-act="enter-school"]').count();
      if (b) await p.click('[data-act="enter-school"]');
      await p.waitForTimeout(300);
    }, true);
    rows.push(['选校', await sc.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth)]);
    await sc.close();
    const tk = await loadAndProbe(browser, errors, track, 400, null, true);
    rows.push(['选科', await tk.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth)]);
    await tk.close();
    console.log('390px 新页面溢出: ' + rows.map(([k, v]) => `${k}=${v}`).join(' '));
  }

  console.log(report.join('\n'));
  console.log(errors.length ? 'ERRORS:\n' + errors.join('\n') : 'no console/page errors');
  await browser.close();
  if (errors.length) process.exitCode = 1;
})();
