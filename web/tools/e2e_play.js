/* 完整点击流程测试（0.6 版）：从开始新一世点到完整结算
   覆盖：滚动动画 → 任务接受 → 定向抽取 → 重摇 → 订正贴移除 → 结算 → 商城（扩容/装备/学霸笔记/消耗品）→ 背包放置 → 考试（冲刺）→ 结果 → 小剧场 */
const { chromium } = require('playwright-core');
const path = require('path');

const URL = 'file:///' + path.resolve(__dirname, '..', 'index.html').replace(/\\/g, '/');
const SHOT = (n) => path.join(__dirname, n);

async function waitLanded(page) {
  await page.waitForFunction(() => {
    if (document.querySelector('.result-card')) return true;
    const btn = document.querySelector('[data-act="primary"]');
    return !document.querySelector('#board .cell.rolling') && btn && !btn.disabled;
  }, null, { timeout: 6000 });
  await page.waitForTimeout(60);
}

async function doShop(page, stats) {
  // 扩容 → 装备 → 学霸笔记 → 消耗品（买得起就买）
  for (const id of ['bag1', 'bag2', 'book', 'sports', 'hobbyact', 'tablet', 'bagpack', 'lockclip', 'rerollcore', 'xueba', 'spring', 'sticker', 'reroll', 'energy', 'lockticket']) {
    const btn = page.locator(`.shop-card [data-act="buy"][data-item="${id}"]`);
    if (await btn.count() && !(await btn.first().isDisabled())) {
      await btn.first().click();
      await page.waitForTimeout(40);
      if (stats && stats[id] !== undefined) stats[id]++;
    }
  }
  await page.waitForSelector('[data-act="close-shop"]', { timeout: 3000 }).catch(() => {});
  await page.click('[data-act="close-shop"]');
  await page.waitForTimeout(120);
  // 关店后在背包面板放置待放装备
  for (let i = 0; i < 4; i++) {
    const stash = page.locator('.bag-stash-item');
    if (!(await stash.count())) break;
    await stash.first().click();
    await page.waitForTimeout(80);
    const cell = page.locator('.bag-cell.outlet[data-act="bag-place"]').first();
    const anyCell = page.locator('.bag-cell[data-act="bag-place"]').first();
    const target = (await cell.count()) ? cell : anyCell;
    if (await target.count()) {
      await target.click();
      stats.bagPlaces++;
      await page.waitForTimeout(80);
    } else break;
  }
}

(async () => {
  const browser = await chromium.launch({ executablePath: 'C:/Program Files/Google/Chrome/Application/chrome.exe', headless: true });
  const page = await browser.newPage({ viewport: { width: 1440, height: 1000 } });
  const errors = [];
  page.on('pageerror', e => errors.push('pageerror: ' + e.message));
  page.on('console', m => { if (m.type() === 'error') errors.push('console: ' + m.text()); });
  await page.goto(URL);
  await page.evaluate(() => localStorage.clear());
  await page.reload();
  await page.waitForTimeout(150);
  await page.click('[data-act="start-new"]');

  const stats = { draws: 0, quests: 0, rerolls: 0, stickerUse: 0, clearUse: 0, shops: 0, hovers: 0, examRounds: 0, dailyRounds: 0, rollingSeen: 0, stageSeen: false, shopShot: false, examShot: false, sprints: 0, bagPlaces: 0, bag1: 0, book: 0, xueba: 0 };
  let guard = 0;
  let triedReroll = false, triedSticker = false, hoveredOnce = false, sprintTried = false;

  while (!(await page.locator('.result-card').count()) && guard++ < 300) {
    await waitLanded(page);
    if (await page.locator('.result-card').count()) break;

    const phaseTxt = (await page.locator('.phase-pill').count()) ? (await page.locator('.phase-pill').textContent()).trim() : '';
    if (phaseTxt.includes('期末')) stats.examRounds++;
    else stats.dailyRounds++;

    // 任务：接受
    if (await page.locator('[data-act="quest-accept"]').count()) {
      await page.click('[data-act="quest-accept"]');
      stats.quests++;
      await page.waitForTimeout(60);
      continue;
    }

    // 悬停一次
    if (!hoveredOnce && (await page.locator('#board .cell.zone-habit.has-tile').count())) {
      await page.locator('#board .cell.zone-habit.has-tile').first().hover();
      await page.waitForTimeout(80);
      stats.hovers++;
      hoveredOnce = true;
    }

    // 滚动动画出现过
    if ((await page.locator('#board .cell.rolling').count()) && !stats.rollingSeen) stats.rollingSeen = 1;

    // 定向抽取：日常/考试每周免费抽 1（偶尔用积分再抽）
    const drawBtn = page.locator('[data-act="draw"]');
    if ((await drawBtn.count()) && !(await drawBtn.isDisabled())) {
      await drawBtn.click();
      stats.draws++;
      await page.waitForTimeout(80);
      if ((await page.locator('.pool-copy[data-act="draw-replace"]').count())) {
        await page.locator('.pool-copy[data-act="draw-replace"]').first().click();
        await page.waitForTimeout(80);
      }
      continue;
    }

    // 订正贴一次
    if (!triedSticker && stats.shops >= 1) {
      const sb = page.locator('[data-act="toggle-remove"][data-source="sticker"]');
      if ((await sb.count()) && !(await sb.isDisabled())) {
        await sb.click();
        await page.waitForTimeout(60);
        const chip = page.locator('.sidebar.right .pool-copy.removable').first();
        if (await chip.count()) {
          await chip.click();
          stats.stickerUse++;
          await page.waitForTimeout(80);
          continue;
        }
      }
      triedSticker = true;
    }

    // 重摇一次
    if (!triedReroll) {
      const rb = page.locator('[data-act="reroll"]');
      if ((await rb.count()) && !(await rb.isDisabled())) {
        await rb.click();
        stats.rerolls++;
        await page.waitForTimeout(80);
        await waitLanded(page);
        triedReroll = true;
        continue;
      }
      triedReroll = true;
    }

    // 考试冲刺一次
    if (!sprintTried && phaseTxt.includes('期末')) {
      const sp = page.locator('[data-act="prep-sprint"]:not([disabled])').first();
      if (await sp.count()) {
        await sp.click();
        stats.sprints++;
        sprintTried = true;
        await page.waitForTimeout(80);
      }
    }

    // 商城：第 4 / 8 周结算后（已结算状态）主动开
    const shopWeek = await page.evaluate(() => {
      const btn = document.querySelector('[data-act="primary"]');
      return btn && btn.textContent.includes('下一周') && document.querySelector('.round-dot.current') && Number(document.querySelector('.round-dot.current').textContent) % 4 === 0;
    });
    if (!stats.shopShot && phaseTxt.includes('日常') && shopWeek) {
      await page.click('[data-act="open-shop"]');
      await page.waitForTimeout(120);
      if (!stats.shopShot) { await page.screenshot({ path: SHOT('shot_e2e_shop.png') }); stats.shopShot = true; }
      stats.shops++;
      await doShop(page, stats);
      await page.waitForTimeout(80);
      continue;
    }
    if (phaseTxt.includes('日常') && shopWeek && stats.shops < 2) {
      await page.click('[data-act="open-shop"]');
      await page.waitForTimeout(120);
      stats.shops++;
      await doShop(page, stats);
      await page.waitForTimeout(80);
      continue;
    }

    // 结算/推进
    await page.click('[data-act="primary"]');
    await page.waitForTimeout(100);

    // 小剧场出现
    if (!stats.stageSeen && (await page.locator('#stage .actor').count())) {
      stats.stageSeen = true;
      await page.screenshot({ path: SHOT('shot_e2e_stage.png') });
    }
  }

  await page.screenshot({ path: SHOT('shot_e2e_result.png') });
  console.log('done in', guard, 'loops; result?', await page.locator('.result-card').count());
  console.log('stats:', JSON.stringify(stats));
  const title = (await page.locator('.result-title').count()) ? (await page.locator('.result-title').textContent()).trim() : '';
  const total = (await page.locator('.result-total b').count()) ? (await page.locator('.result-total b').textContent()).trim() : '';
  const stamp = (await page.locator('.stamp').count()) ? (await page.locator('.stamp').textContent()).replace(/\s+/g, ' ').trim() : '';
  console.log('title:', title, 'total:', total, 'stamp:', stamp);
  const notes = await page.evaluate(() => [...document.querySelectorAll('.result-card .side-note')].map(n => n.textContent.trim()));
  console.log('notes:', JSON.stringify(notes.slice(0, 4)));
  console.log('meta chips:', await page.evaluate(() => document.querySelectorAll('.result-card .hobby-chip.on').length),
    '| habit chips:', await page.evaluate(() => document.querySelectorAll('.result-card .habit-chip').length));
  console.log('errors:', errors.length ? errors : 'none');
  await browser.close();
})();
