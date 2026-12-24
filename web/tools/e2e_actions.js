/* 0.6 专项交互测试：抽取 / 订正贴 / 错题本 / 重摇 / 锁定券 / 任务 / 背包放置旋转 / 方法配置 / 存档继续 */
const { chromium } = require('playwright-core');
const fs = require('fs');
const path = require('path');

const URL = 'file:///' + path.resolve(__dirname, '..', 'index.html').replace(/\\/g, '/');
const SHOT = (n) => path.join(__dirname, n);

async function loadState(page, file, errors) {
  const st = fs.readFileSync(path.join(__dirname, file), 'utf8');
  await page.goto(URL);
  await page.waitForTimeout(150);
  await page.evaluate((s) => { localStorage.clear(); localStorage.setItem('fmr_run_v' + window.FMR.VERSION, s); localStorage.removeItem('fmr_meta_v' + window.FMR.VERSION); }, st);
  await page.reload();
  await page.waitForTimeout(150);
  const cont = page.locator('[data-act="continue"]');
  if (await cont.count()) {
    await cont.click();
    await page.waitForTimeout(150);
  }
  await page.waitForFunction(() => !document.querySelector('#board .cell.rolling'), null, { timeout: 6000 }).catch(() => {});
  await page.waitForTimeout(100);
}

(async () => {
  const browser = await chromium.launch({ executablePath: 'C:/Program Files/Google/Chrome/Application/chrome.exe', headless: true });
  const page = await browser.newPage({ viewport: { width: 1440, height: 1000 } });
  const errors = [];
  page.on('pageerror', e => errors.push('pageerror: ' + e.message));
  page.on('console', m => { if (m.type() === 'error') errors.push('console: ' + m.text()); });

  // ===== 场景 A：负向池 + 订正贴/错题本/重摇 =====
  await loadState(page, 'state_dailyNeg.json', errors);
  const snap = async () => page.evaluate(() => ({
    pool: document.querySelectorAll('.sidebar.right .panel .pool-copy').length,
    poolNeg: document.querySelectorAll('.sidebar.right .panel .pool-copy.neg').length,
    landed: document.querySelectorAll('#board .tile-behavior').length,
    removableCells: document.querySelectorAll('#board .cell.removable').length,
    stickerTxt: (document.querySelector('[data-act="toggle-remove"][data-source="sticker"]') || {}).textContent || '',
    rerollTxt: (document.querySelector('[data-act="reroll"]') || {}).textContent || '',
    drawTxt: (document.querySelector('[data-act="draw"]') || {}).textContent || '',
    questCard: document.querySelectorAll('.quest-card').length,
    prep: (document.querySelector('.extra-chip.prep') || {}).textContent || ''
  }));
  let s = await snap();
  console.log('A initial:', JSON.stringify(s));
  await page.screenshot({ path: SHOT('shot_a_neg.png') });

  // A1 任务接受
  if (s.questCard) {
    await page.click('[data-act="quest-accept"]');
    await page.waitForTimeout(120);
    console.log('A1 quest accepted, questCard left=', await page.locator('.quest-card').count());
  }

  // A2 定向抽取（免费）
  const drawBtn = page.locator('[data-act="draw"]');
  if (!(await drawBtn.isDisabled())) {
    const before = (await snap()).pool;
    await drawBtn.click();
    await page.waitForTimeout(150);
    const after = await snap();
    console.log('A2 draw: pool', before, '→', after.pool, 'drawTxt=', after.drawTxt.trim());
    if ((await page.locator('.pool-copy[data-act="draw-replace"]').count()) > 0) {
      await page.locator('.pool-copy[data-act="draw-replace"]').first().click();
      await page.waitForTimeout(150);
      console.log('A2b pool-full replace done: pool=', (await snap()).pool);
    }
  } else console.log('A2 draw disabled (used)');

  // A3 订正贴
  await page.click('[data-act="toggle-remove"][data-source="sticker"]').catch(() => {});
  await page.waitForTimeout(80);
  const removableChips = await page.locator('.sidebar.right .pool-copy.removable').count();
  if (removableChips > 0) {
    await page.locator('.sidebar.right .pool-copy.removable').first().click();
    await page.waitForTimeout(150);
    console.log('A3 sticker used: poolNeg=', (await snap()).poolNeg, 'toast=', await page.locator('.toast').last().textContent().catch(() => ''));
  } else console.log('A3 no neg chips (mode off)');

  // A4 重摇
  const rerollBtn = page.locator('[data-act="reroll"]');
  if (!(await rerollBtn.isDisabled())) {
    await rerollBtn.click();
    await page.waitForTimeout(80);
    await page.waitForFunction(() => !document.querySelector('#board .cell.rolling'), null, { timeout: 6000 }).catch(() => {});
    await page.waitForTimeout(80);
    console.log('A4 reroll ok:', (await snap()).rerollTxt.trim());
  }

  // A5 结算 → 小剧场 actor
  await page.click('[data-act="primary"]');
  await page.waitForTimeout(400);
  const actors = await page.locator('#stage .actor').count();
  console.log('A5 settle: stage actors=', actors, '(>0 expected)');
  await page.screenshot({ path: SHOT('shot_a_stage.png') });
  await page.click('#stage');
  console.log('A5b stage skip clicked');

  // ===== 场景 B：背包放置 / 旋转 / 取回 =====
  await loadState(page, 'state_bag.json', errors);
  const bagSnap = () => page.evaluate(() => ({
    equips: document.querySelectorAll('.bag-equip').length,
    cells: document.querySelectorAll('.bag-cell').length,
    stash: document.querySelectorAll('.bag-stash-item').length,
    placingCells: document.querySelectorAll('.bag-cell[data-act="bag-place"]').length,
    live: document.querySelectorAll('.bag-equip.live').length,
    dead: document.querySelectorAll('.bag-equip.dead').length
  }));
  let b = await bagSnap();
  console.log('B initial bag:', JSON.stringify(b));
  // B1 点待放置装备 → 空格高亮 → 放置
  await page.click('.bag-stash-item');
  await page.waitForTimeout(100);
  b = await bagSnap();
  console.log('B1 stash picked: placing cells=', b.placingCells);
  if (b.placingCells > 0) {
    const outletCell = page.locator('.bag-cell.outlet[data-act="bag-place"]').first();
    if (await outletCell.count()) {
      await outletCell.click();
      await page.waitForTimeout(150);
      b = await bagSnap();
      console.log('B1b placed on outlet row: live=', b.live, 'dead=', b.dead, 'stash=', b.stash);
    } else {
      await page.locator('.bag-cell[data-act="bag-place"]').first().click();
      await page.waitForTimeout(150);
      b = await bagSnap();
      console.log('B1b placed: live=', b.live, 'dead=', b.dead, 'stash=', b.stash);
    }
  }
  // B2 旋转
  const rotBtn = page.locator('[data-act="bag-rotate"]').first();
  if (await rotBtn.count()) {
    await rotBtn.click();
    await page.waitForTimeout(150);
    b = await bagSnap();
    console.log('B2 rotated: equips=', b.equips, 'live=', b.live);
    await page.screenshot({ path: SHOT('shot_b_bag.png') });
  }
  // B3 取回
  const rmBtn = page.locator('[data-act="bag-remove"]').first();
  if (await rmBtn.count()) {
    await rmBtn.click();
    await page.waitForTimeout(150);
    b = await bagSnap();
    console.log('B3 removed: stash=', b.stash);
  }

  // ===== 场景 C：方法配置 + 佩戴 =====
  await page.click('[data-act="open-methods"]');
  await page.waitForTimeout(150);
  const mRows = await page.locator('#modal-root .method-chip').count();
  const locked = await page.locator('#modal-root .method-chip.locked').count();
  console.log('C methods config: rows=', mRows, 'locked=', locked);
  await page.screenshot({ path: SHOT('shot_c_methods.png') });
  const wearBtn = page.locator('#modal-root [data-act="toggle-equip"]').first();
  if (await wearBtn.count()) {
    await wearBtn.click();
    await page.waitForTimeout(120);
    console.log('C1 toggled equip, modal still=', await page.locator('#modal-root .rules-modal').count());
  }
  await page.click('[data-act="close-methods"]');
  await page.waitForTimeout(100);

  // ===== 场景 D：商城购买 + 扩容 =====
  await page.click('[data-act="open-shop"]');
  await page.waitForTimeout(150);
  const shopCards = await page.locator('.shop-card').count();
  console.log('D shop cards=', shopCards);
  await page.screenshot({ path: SHOT('shot_d_shop.png') });
  // 买锁定券（20）→ 关店 → 使用
  const lockBuy = page.locator('[data-act="buy"][data-item="lockticket"]');
  if (await lockBuy.count()) {
    const disabled = await lockBuy.isDisabled();
    if (!disabled) {
      await lockBuy.click();
      await page.waitForTimeout(120);
      console.log('D1 lockticket bought');
    } else console.log('D1 lockticket not affordable, skip');
  }
  await page.click('[data-act="close-shop"]');
  await page.waitForTimeout(120);
  console.log('D2 shop closed, modal left=', await page.locator('#modal-root .shop-modal').count());

  // ===== 场景 E：存档继续 =====
  await page.click('[data-act="save-exit"]');
  await page.waitForTimeout(120);
  const contBtn = page.locator('[data-act="continue"]');
  console.log('E save-exit: continue btn=', await contBtn.count());
  if (await contBtn.count()) {
    await contBtn.click();
    await page.waitForTimeout(200);
    await page.waitForFunction(() => !document.querySelector('#board .cell.rolling'), null, { timeout: 6000 }).catch(() => {});
    console.log('E1 continue ok, prep chip=', (await snap()).prep.trim());
  }

  console.log('errors:', errors.length ? errors : 'none');
  await browser.close();
})();
