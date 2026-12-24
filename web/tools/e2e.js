/* 浏览器端测试：node tools/e2e.js [mode]
   mode: all（默认）| menu | states */
const { chromium } = require('playwright-core');
const fs = require('fs');
const path = require('path');

const URL = 'file:///' + path.resolve(__dirname, '..', 'index.html').replace(/\\/g, '/');
const SHOT = (name) => path.join(__dirname, name);

async function openPage(browser, errors) {
  const context = await browser.newContext({ viewport: { width: 1440, height: 1000 }, deviceScaleFactor: 1 });
  const page = await context.newPage();
  page.on('console', msg => { if (msg.type() === 'error') errors.push('console: ' + msg.text()); });
  page.on('pageerror', err => errors.push('pageerror: ' + err.message));
  await page.goto(URL);
  await page.waitForTimeout(200);
  return page;
}

const F = require('../engine.js');
const RUN_KEY = 'fmr_run_v' + F.VERSION;
const META_KEY = 'fmr_meta_v' + F.VERSION;

async function loadState(page, file, meta) {
  const st = fs.readFileSync(path.join(__dirname, file), 'utf8');
  await page.evaluate(({ st, meta, runKey, metaKey }) => {
    localStorage.clear();
    localStorage.setItem(runKey, st);
    if (meta) localStorage.setItem(metaKey, JSON.stringify(meta));
  }, { st, meta: meta || null, runKey: RUN_KEY, metaKey: META_KEY });
  await page.reload();
  await page.waitForTimeout(150);
}

(async () => {
  const mode = process.argv[2] || 'all';
  const browser = await chromium.launch({ executablePath: 'C:/Program Files/Google/Chrome/Application/chrome.exe', headless: true });
  const errors = [];

  if (mode === 'all' || mode === 'menu') {
    const page = await openPage(browser, errors);
    await page.evaluate(() => localStorage.clear());
    await page.reload();
    await page.waitForTimeout(250);
    await page.screenshot({ path: SHOT('shot_menu.png') });
    console.log('menu: start btn=', await page.locator('[data-act="start-new"]').count(), 'feature cards=', await page.locator('.feature-card').count());

    // 开始新一局：序章（V9）→ 跳过 → 滚动动画 → 落定
    await page.click('[data-act="start-new"]');
    await page.waitForTimeout(150);
    const storyBeats = await page.locator('.story-beat').count();
    console.log('prologue beats=', storyBeats, 'skip btn=', await page.locator('[data-act="story-skip"]').count());
    await page.screenshot({ path: SHOT('shot_prologue.png') });
    await page.click('[data-act="story-skip"]');
    await page.waitForTimeout(120);
    const rollingCells = await page.locator('#board .cell.rolling').count();
    await page.screenshot({ path: SHOT('shot_rolling.png') });
    console.log('rolling cells=', rollingCells, 'primary disabled=', await page.locator('[data-act="primary"]').isDisabled());
    await page.waitForTimeout(1100);
    const landed = await page.evaluate(() => ({
      cells: document.querySelectorAll('#board .cell').length,
      habitTiles: document.querySelectorAll('#board .tile-behavior').length,
      emptyHabits: document.querySelectorAll('#board .cell.empty-slot').length,
      courseTiles: document.querySelectorAll('#board .tile-course').length,
      playTiles: document.querySelectorAll('#board .tile-play').length,
      poolChips: document.querySelectorAll('.pool-copy').length,
      primaryLabel: document.querySelector('[data-act="primary"]').textContent.trim()
    }));
    console.log('landed:', JSON.stringify(landed));
    await page.screenshot({ path: SHOT('shot_daily.png') });

    // 悬停一个行为格查看详情
    const behCell = page.locator('#board .cell.zone-habit.has-tile').first();
    if (await behCell.count()) {
      await behCell.hover();
      await page.waitForTimeout(120);
      console.log('hover preview:', (await page.textContent('#preview-box')).replace(/\s+/g, ' ').slice(0, 120));
      console.log('hover highlights: adj=', await page.locator('#board .cell.adj').count(), 'src=', await page.locator('#board .cell.hover-src').count());
    }
    await page.screenshot({ path: SHOT('shot_preview.png') });
    await page.close();
  }

  if (mode === 'all' || mode === 'states') {
    const page = await openPage(browser, errors);
    const cases = [
      { file: 'state_dailyMid.json', shot: 'shot_daily_mid.png', wait: 1100 },
      { file: 'state_shop.json', shot: 'shot_shop.png', wait: 300 },
      { file: 'state_quest.json', shot: 'shot_quest.png', wait: 1100 },
      { file: 'state_bag.json', shot: 'shot_bag.png', wait: 1100 },
      { file: 'state_dailyNeg.json', shot: 'shot_daily_neg.png', wait: 1100 },
      { file: 'state_exam1.json', shot: 'shot_exam1.png', wait: 1100 },
      { file: 'state_exam5.json', shot: 'shot_exam5.png', wait: 1100 },
      { file: 'state_result.json', shot: 'shot_result.png', wait: 250 }
    ];
    for (const c of cases) {
      await loadState(page, c.file);
      const hasContinue = await page.locator('[data-act="continue"]').count();
      if (hasContinue) await page.click('[data-act="continue"]');
      await page.waitForTimeout(c.wait);
      await page.screenshot({ path: SHOT(c.shot) });
      const info = await page.evaluate(() => ({
        phase: (document.querySelector('.phase-pill') || {}).textContent || '',
        sub: (document.querySelector('.phase-sub') || {}).textContent || '',
        modal: document.querySelector('#modal-root .modal') ? document.querySelector('#modal-root .modal').className : '',
        cells: document.querySelectorAll('#board .cell').length,
        ribbons: document.querySelectorAll('#board .answer-ribbon').length,
        prepChip: (document.querySelector('.extra-chip.prep') || {}).textContent || '',
        eventChip: (document.querySelector('.extra-chip.event') || {}).textContent || '',
        questCard: document.querySelectorAll('.quest-card').length,
        bagCells: document.querySelectorAll('.bag-cell,.bag-equip').length,
        bagEquips: document.querySelectorAll('.bag-equip').length,
        bagStashItems: document.querySelectorAll('.bag-stash-item').length,
        drawBtns: document.querySelectorAll('[data-act="draw"],[data-act="draw-paid"]').length,
        poolChips: document.querySelectorAll('.pool-copy').length,
        methodChips: document.querySelectorAll('.method-chip').length,
        habitRows: document.querySelectorAll('.habit-row').length,
        habitRowsOn: document.querySelectorAll('.habit-row.on').length,
        stageActors: document.querySelectorAll('#stage .actor').length,
        shopCards: document.querySelectorAll('.shop-card').length,
        resultTotal: (document.querySelector('.result-total b') || {}).textContent || '',
        overflowX: document.documentElement.scrollWidth - document.documentElement.clientWidth
      }));
      console.log(c.file, '→', JSON.stringify(info));
    }
    await page.close();
  }

  console.log(errors.length ? 'ERRORS:\n' + errors.join('\n') : 'no console/page errors');
  await browser.close();
})();
