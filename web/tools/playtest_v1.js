/* B33 版自动深度试玩（工单变更 1）：浏览器真点 3 seed 各完整一世到结局页 —— 只找问题，不修问题
 * node tools/playtest_v1.js [seed1 seed2 ...]   （不传参 = 3 seed 全跑；单 seed 可分次跑）
 * 模式：e2e_play.js 真点驱动 + e2e_v9.js 错误收集；seed = context.addInitScript 覆写 Math.random（mulberry32）
 * 差异化玩法：seed1(20261228) 尽量正向抽取+用光消耗品+结算周开商城采购；seed2(777) 少抽多存积分（不抽不买）；
 *           seed3(31337) 弹层都选第二项（选择卡第二项/任务拒绝/confirm-extra 复读）
 * 全程收集：console error / pageerror（含堆栈）/ requestfailed（>0 即 P0 级记录）
 * 每世结束：全页 innerText 命中扫描 —— [object / NaN / undefined / {" / 裸英文 key guess|review|check|nervous|fx（B33 回归项重点盯）
 *          + 结局页断言（结局名非空、人生得分数字存在；失败记 P1）+ 终局截图 shot_playtest_{seed}.png
 * 工程注：选择卡弹层出现时顺带扫弹层文本（fx 暴露高危区）；每轮页内单次 SCAN + DOM el.click()
 *       （document 级 click 委托，与真人点击同链路）；每轮 120s hang-guard 熔断（挂死可产出 JSON）。
 * stdout：JSON 摘要（每世 errors 数 / 异常文本命中 / 结局名 / 命中截图）
 */
const { chromium } = require('playwright-core');
const path = require('path');
const F = require('../engine.js');

const URL = 'file:///' + path.resolve(__dirname, '..', 'index.html').replace(/\\/g, '/');
const SHOT = (name) => path.join(__dirname, name);
const RUN_KEY = 'fmr_run_v' + F.VERSION;
const META_KEY = 'fmr_meta_v' + F.VERSION;
const ALL_SEEDS = [20261228, 777, 31337];
const SEEDS = process.argv.length > 2 ? process.argv.slice(2).map(Number) : ALL_SEEDS;

// 工单命中模式：内部结构暴露 + B33 回归裸 key
const TEXT_HITS = [
  { re: /\[object/, tag: 'object-dump' },
  { re: /\bNaN\b/, tag: 'NaN' },
  { re: /\bundefined\b/, tag: 'undefined' },
  { re: /\{"/, tag: 'json-dump' },
  { re: /\b(guess|review|check|nervous|fx)\b/, tag: 'bare-key' },
];

function scanText(txt, where, hits, cap) {
  for (const line of (txt || '').split('\n')) {
    const t = line.trim();
    if (!t) continue;
    for (const p of TEXT_HITS) {
      if (p.re.test(t)) {
        hits.push({ where, pattern: p.tag, line: t.slice(0, 160) });
        if (hits.length >= (cap || 40)) return;
      }
    }
  }
}

// 页内一次扫描：决策所需全部状态（1 个 CDP 往返）
const SCAN_SRC = `(() => {
  const q = s => document.querySelectorAll(s);
  const one = s => document.querySelector(s);
  let run = null; try { run = JSON.parse(localStorage.getItem(${JSON.stringify(RUN_KEY)}) || 'null'); } catch (e) {}
  const pri = one('[data-act="primary"]');
  const enb = b => !!(b && !b.disabled);
  return {
    run: run ? { phase: run.phase, round: run.round, settled: !!run.settled, stageId: run.stageId } : null,
    choiceN: q('[data-act="choice-pick"]').length,
    choiceTxt: one('#modal-root') ? (one('#modal-root').innerText || '').slice(0, 600) : '',
    confirm: !!one('[data-act="confirm-ok"]'),
    confirmExtra: !!one('[data-act="confirm-extra"]'),
    confirmTxt: one('.confirm-modal') ? (one('.confirm-modal').innerText || '').slice(0, 160) : '',
    story: !!one('[data-act="story-skip"]'),
    ending: !!one('.ending-card'),
    resultCard: !!one('.result-card'),
    afterAct: ['show-ending', 'enter-school', 'play-again', 'makeup-offer', 'gaokao-fail'].map(a => one('.result-card [data-act="' + a + '"]') ? a : null).filter(Boolean)[0] || null,
    schoolEnabled: q('[data-act="school-pick"]:not([disabled])').length,
    schoolAny: q('[data-act="school-pick"]').length,
    trackConfirm: !!one('[data-act="track-confirm"]:not([disabled])'),
    trackToggle: !!one('[data-act="track-toggle"]'),
    trackOn: [...q('.track-btn.on')].map(b => b.dataset.id),
    quest: !!one('[data-act="quest-accept"]'),
    questReject: !!one('[data-act="quest-reject"]'),
    drawOn: enb(one('[data-act="draw"]')),
    replace: !!one('.pool-copy[data-act="draw-replace"]'),
    lockticket: enb(one('[data-act="use-lockticket"]')),
    stickerOn: enb(one('[data-act="toggle-remove"][data-source="sticker"]')),
    removable: !!one('.sidebar.right .pool-copy.removable'),
    rerollOn: enb(one('[data-act="reroll"]')),
    sprint: !!one('[data-act="prep-sprint"]:not([disabled])'),
    openShop: !!one('[data-act="open-shop"]'),
    shopOpen: !!one('[data-act="close-shop"]'),
    priOn: !!(pri && !pri.disabled && !one('#board .cell.rolling')),
    priLabel: pri ? pri.textContent.trim() : '',
    startNew: !!one('[data-act="start-new"]'),
    rolling: !!one('#board .cell.rolling'),
    modalN: q('#modal-root button').length,
  };
})()`;

// 页内 DOM 点击（document 级委托 handler，同真人链路）
// 注：本仓库 playwright-core 的 evaluate 对「函数字面量字符串」不执行只求值——必须用 IIFE 拼串
const clickSrc = (sel, nth) => `(() => {
  const els = document.querySelectorAll(${JSON.stringify(sel)});
  const el = els[${nth || 0}];
  if (!el) return false;
  el.click();
  return true;
})()`;

// seed1：结算周商城采购 + 背包放置（e2e_play.js doShop 模式，页内批量点击）
const SHOP_BUY_IDS = ['sticker', 'reroll', 'energy', 'lockticket', 'xueba', 'spring', 'book', 'sports', 'hobbyact', 'tablet', 'bagpack', 'lockclip', 'rerollcore', 'bag1', 'bag2'];
const SHOP_SRC = `(() => {
  const ids = ${JSON.stringify(SHOP_BUY_IDS)};
  let buys = 0;
  for (const id of ids) {
    const b = document.querySelector('.shop-card [data-act="buy"][data-item="' + id + '"]');
    if (b && !b.disabled) { b.click(); buys++; }
  }
  return buys;
})()`;
const SHOP_PLACE_SRC = `(() => {
  let places = 0;
  for (let i = 0; i < 6; i++) {
    const st = document.querySelector('.bag-stash-item');
    if (!st) break;
    st.click();
    const cell = document.querySelector('.bag-cell.outlet[data-act="bag-place"]') || document.querySelector('.bag-cell[data-act="bag-place"]');
    if (!cell) break;
    cell.click();
    places++;
  }
  return places;
})()`;

async function playOneLife(browser, seed) {
  const profile = {
    draws: seed !== 777,             // seed2 少抽多存：不抽
    shop: seed === 20261228,         // seed1 开商城采购
    consumables: seed === 20261228,   // seed1 用光消耗品
    second: seed === 31337,           // seed3 弹层都选第二项
  };
  const ctx = await browser.newContext({ viewport: { width: 1440, height: 1000 } });
  // seed 注入：页内覆写 Math.random（mulberry32，同 sim.js 实现）
  await ctx.addInitScript((s) => {
    function mulberry32(a0) {
      let a = a0 >>> 0;
      return function () {
        a |= 0; a = (a + 0x6D2B79F5) | 0;
        let t = Math.imul(a ^ (a >>> 15), 1 | a);
        t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
        return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
      };
    }
    Math.random = mulberry32(s);
  }, seed);

  const page = await ctx.newPage();
  const errors = [];
  const reqFailed = [];
  page.on('console', (m) => { if (m.type() === 'error') errors.push('console: ' + m.text()); });
  page.on('pageerror', (e) => errors.push('pageerror: ' + (e.stack || e.message)));
  page.on('requestfailed', (r) => reqFailed.push(r.url() + ' :: ' + (r.failure() ? r.failure().errorText : '?')));

  const hits = [];
  const t0 = Date.now();
  const stats = { rounds: 0, draws: 0, buys: 0, bagPlaces: 0, choices: 0, shops: 0, results: 0, stalls: 0 };
  let ended = false, endingName = '', lifeScore = '', stuckSig = '', stuckN = 0, guard = 0;
  let hitShots = 0, hangFired = false;
  let tried = {};   // 消耗品每局一次防振荡
  let triedShopRound = -1;   // 开店每结算周一次去重
  const P0 = [];
  const P1 = [];
  const click = (sel, nth) => page.evaluate(clickSrc(sel, nth)).catch(e => { P1.push('点击失败 ' + sel + ': ' + e.message); return false; });

  try {
    await page.goto(URL);
    await page.evaluate(() => localStorage.clear());
    const meta = F.defaultMeta();
    meta.cineFast = true;
    await page.evaluate(({ mk, ms }) => localStorage.setItem(mk, ms), { mk: META_KEY, ms: JSON.stringify(meta) });
    await page.reload();
    await page.waitForTimeout(600);
    await page.waitForSelector('[data-act="start-new"]', { timeout: 10000 });
    await click('[data-act="start-new"]');
    await page.waitForTimeout(300);
    await click('[data-act="story-skip"]');
    await page.waitForTimeout(900);

    // 每轮 hang-guard：单轮 120s 未完成 → 判定挂死（页面主线程死循环或 CDP 通道断）→ 强制关页保产出
    let hangTimer = null;
    let armT0 = Date.now();
    const armHang = () => {
      if (hangTimer) clearTimeout(hangTimer);
      hangTimer = setTimeout(() => {
        hangFired = true;
        P0.push(`熔断：单轮 ${Math.round((Date.now() - armT0) / 1000)}s 未完成（页面挂死/CDP 断），guard=${guard}`);
        console.log(`[hang-guard] fired at guard=${guard}, closing page`);
        page.close().catch(() => {});
      }, 120000);
    };

    let S = null;
    while (guard++ < 12000 && !ended && !hangFired) {
      armT0 = Date.now();
      armHang();
      S = await page.evaluate(SCAN_SRC);
      if (guard % 25 === 0) console.log(`[progress] seed=${seed} guard=${guard} phase=${S.run ? S.run.phase : '?'} round=${S.run ? S.run.round : '?'} pri=${S.priLabel.slice(0, 10)} rounds=${stats.rounds} results=${stats.results} stalls=${stats.stalls} t=${Math.round((Date.now() - t0) / 1000)}s`);

      // ---- 空转守卫（循环头：任何分支连续 400 轮不改状态签名 → 破产保产出：截图+错误栈+break）----
      const sigHead = [S.run ? S.run.phase + S.run.round + S.run.settled : 'n', S.priLabel, S.modalN, S.story ? 1 : 0, S.choiceN, S.resultCard ? 1 : 0, S.schoolAny, S.trackToggle ? 1 : 0, S.quest ? 1 : 0, S.rolling ? 1 : 0, S.startNew ? 1 : 0].join('|');
      stuckN = (sigHead === stuckSig) ? stuckN + 1 : 0;
      stuckSig = sigHead;
      if (stuckN > 400) {
        P0.push(`页面空转卡死：守卫触发（sig=${stuckSig.slice(0, 120)}）——页面疑似渲染中断（renderGame 抛错半截），见截图与 pageerror 栈`);
        await page.screenshot({ path: SHOT(`shot_playtest_${seed}_stuck.png`) });
        const dumpTxt = await page.evaluate(() => document.body.innerText).catch(() => '');
        scanText(dumpTxt, 'stuck-page', hits, 40);
        break;
      }

      // ---- 主菜单（启动期兜底：evaluate 即时点击早于渲染会静默失败，循环内重试）----
      if (S.startNew) {
        await click('[data-act="start-new"]');
        await page.waitForTimeout(300);
        continue;
      }
      // ---- 选择事件卡（最高优先：backdrop 遮挡全页；seed3 选第二项；扫 fx 回归主区）----
      if (S.choiceN) {
        scanText(S.choiceTxt, 'choice-modal', hits, 40);
        if (hits.length > hitShots) { hitShots = hits.length; await page.screenshot({ path: SHOT(`shot_playtest_${seed}_h${hitShots}.png`) }); }
        await click('[data-act="choice-pick"]', profile.second && S.choiceN >= 2 ? 1 : 0);
        stats.choices++;
        await page.waitForTimeout(150);
        continue;
      }
      // ---- confirm modal（makeup / gaokao-fail / 覆盖确认；seed3 优先第二项=复读）----
      if (S.confirm) {
        const acted = profile.second && S.confirmExtra ? await click('[data-act="confirm-extra"]') : await click('[data-act="confirm-ok"]');
        if (!acted) P1.push('confirm 弹层存在但按钮点击失败：' + S.confirmTxt);
        await page.waitForTimeout(250);
        continue;
      }
      // ---- 序章页（createRun 每学段置 phase=story，见报告疑点）→ 跳过 ----
      if (S.story) {
        await click('[data-act="story-skip"]');
        await page.waitForTimeout(500);
        continue;
      }
      // ---- 结局页：本世完成 ----
      if (S.ending) { ended = true; break; }
      // ---- 学段结算卡：afterAct 分流（对齐 renderResult L1449-1461）----
      if (S.resultCard) {
        if (!S.afterAct) {
          P1.push('result-card 出现但没有任何 afterAct 按钮');
          await page.screenshot({ path: SHOT(`shot_playtest_${seed}_noafteract.png`) });
          break;
        }
        await click(`.result-card [data-act="${S.afterAct}"]`);
        stats.results++;
        tried = {};   // 新学段：消耗品尝试资格重置
        await page.waitForTimeout(300);
        continue;
      }
      // ---- 选校页 ----
      if (S.schoolEnabled) {
        await click('[data-act="school-pick"]:not([disabled])', 0);
        const alive = await page.evaluate('1 + 1').catch(() => 'DEAD');
        if (alive === 'DEAD') P0.push('选校点击后页面失去响应（guard=' + guard + '）');
        await page.waitForTimeout(400);
        continue;
      }
      if (S.schoolAny) { P1.push('选校页存在但 0 所可报（全 disabled）'); await page.screenshot({ path: SHOT(`shot_playtest_${seed}_school_locked.png`) }); }
      // ---- 高二选科页（DOM 已选防抖，避免 toggle 取消死循环）----
      if (S.trackConfirm) { await click('[data-act="track-confirm"]'); await page.waitForTimeout(300); continue; }
      if (S.trackToggle) {
        const target = ['physics', 'chemistry', 'biology'].find(s => !S.trackOn.includes(s));
        if (target) { await click(`[data-act="track-toggle"][data-id="${target}"]`); await page.waitForTimeout(100); }
        else { P1.push('选科页：3 科已选但 track-confirm 不可用'); await page.screenshot({ path: SHOT(`shot_playtest_${seed}_track_stuck.png`) }); await page.waitForTimeout(300); }
        continue;
      }
      // ---- 任务卡（seed3 选第二项 = 拒绝）----
      if (S.quest) {
        if (profile.second && S.questReject) await click('[data-act="quest-reject"]');
        else await click('[data-act="quest-accept"]');
        await page.waitForTimeout(150);
        continue;
      }
      // ---- 滚动动画等待（等盘面落定，200ms 步进）----
      if (S.rolling) { stats.stalls++; await page.waitForTimeout(200); continue; }
      // ---- 定向抽取（seed2 不抽）----
      if (profile.draws && S.drawOn) {
        await click('[data-act="draw"]');
        stats.draws++;
        await page.waitForTimeout(90);
        if (S.replace) await click('.pool-copy[data-act="draw-replace"]');
        await page.waitForTimeout(90);
        continue;
      }
      // ---- 消耗品使用（seed1 用光；每类每局只试一次——库存尽时按钮仍 enabled 但点击仅 toast，重试会无限振荡）----
      if (profile.consumables) {
        if (S.lockticket) { await click('[data-act="use-lockticket"]'); await page.waitForTimeout(90); continue; }
        if (S.stickerOn && !tried.sticker) {
          tried.sticker = true;
          await click('[data-act="toggle-remove"][data-source="sticker"]');
          await page.waitForTimeout(90);
          const S2 = await page.evaluate(SCAN_SRC);
          if (S2.removable) { await click('.sidebar.right .pool-copy.removable'); await page.waitForTimeout(100); }
          continue;
        }
        if (S.rerollOn && !tried.reroll) { tried.reroll = true; await click('[data-act="reroll"]'); await page.waitForTimeout(150); continue; }
        if (S.sprint) { await click('[data-act="prep-sprint"]:not([disabled])'); await page.waitForTimeout(100); continue; }
      }
      // ---- 商城（seed1：每结算周一次去重；e2e_play doShop 页内批量；注：买背包装备会触发 buy handler 的
      //      F.ITEMS[id].name P0 崩（装备在 BAG_EQUIPS 不在 ITEMS），崩后 handler 断链不关店，下轮 close-shop 兜底）----
      if (profile.shop && S.openShop && !S.shopOpen && S.run && S.run.phase === 'daily' && S.run.settled && Number(S.run.round) % 4 === 0 && triedShopRound !== S.run.round) {
        triedShopRound = S.run.round;
        await click('[data-act="open-shop"]');
        stats.shops++;
        await page.waitForTimeout(200);
        stats.buys += await page.evaluate(SHOP_SRC);
        await page.waitForTimeout(150);
        await click('[data-act="close-shop"]');
        await page.waitForTimeout(200);
        stats.bagPlaces += await page.evaluate(SHOP_PLACE_SRC);
        await page.waitForTimeout(150);
        continue;
      }
      if (S.shopOpen && profile.shop) {   // 买装备 handler 崩后店还开着：兜底关店
        await click('[data-act="close-shop"]');
        await page.waitForTimeout(200);
        continue;
      }
      // ---- 结算/推进 ----
      if (S.priOn) {
        if (S.priLabel.includes('结算本周')) stats.rounds++;
        await click('[data-act="primary"]');
        await page.waitForTimeout(140);
        continue;
      }
      // ---- 无可点：走循环头空转守卫 ----
      await page.waitForTimeout(100);
    }
    if (hangTimer) clearTimeout(hangTimer);

    if (!ended && !P0.length && !hangFired) P0.push('循环耗尽未到结局页（guard=' + guard + '）');

    // ---- 结局页断言 + 全页 innerText 扫描 + 终局截图 ----
    if (ended) {
      await page.waitForTimeout(500);
      endingName = await page.evaluate(() => { const el = document.querySelector('.ending-title'); return el ? el.textContent.trim() : ''; });
      lifeScore = await page.evaluate(() => { const el = document.querySelector('.ending-stats .es-row b'); return el ? el.textContent.trim() : ''; });
      if (!endingName) P1.push('结局页：结局名为空');
      if (!/\d/.test(lifeScore || '')) P1.push('结局页：人生得分数字不存在（实际=' + JSON.stringify(lifeScore) + '）');
      const bodyTxt = await page.evaluate(() => document.body.innerText);
      scanText(bodyTxt, 'ending-page', hits, 40);
      await page.screenshot({ path: SHOT(`shot_playtest_${seed}.png`) });
    }
  } catch (e) {
    P0.push('驱动异常：' + e.message);
    try { await page.screenshot({ path: SHOT(`shot_playtest_${seed}_crash.png`) }); } catch (e2) {}
  }

  if (errors.length) P0.push(`P0（工单标准）：console/pageerror 共 ${errors.length} 条，见 errorSamples`);
  const result = {
    seed, ended, endingName, lifeScore, rounds: stats.rounds, results: stats.results,
    draws: stats.draws, choices: stats.choices, shops: stats.shops, buys: stats.buys,
    errors: errors.length, errorSamples: errors.slice(0, 6), requestFailed: reqFailed.length,
    textHits: hits, p0: P0, p1: P1, hangFired, stats,
  };
  await ctx.close();
  return result;
}

(async () => {
  const browser = await chromium.launch({ executablePath: 'C:/Program Files/Google/Chrome/Application/chrome.exe', headless: true });
  const results = [];
  for (const seed of SEEDS) {
    console.log(`=== seed ${seed} start ${new Date().toISOString().slice(11, 19)} ===`);
    const r = await playOneLife(browser, seed);
    results.push(r);
    console.log(`=== seed ${seed} done: ended=${r.ended} ending="${r.endingName}" score=${r.lifeScore} errors=${r.errors} p0=${r.p0.length} p1=${r.p1.length} ===`);
  }
  await browser.close();
  console.log('PLAYTEST_JSON ' + JSON.stringify(results, null, 2));
  console.log(`web 端跑完 seed 数：${results.filter(r => r.ended).length}/${SEEDS.length}`);
  process.exitCode = results.some(r => r.p0.length || r.errors || r.requestFailed) ? 1 : 0;
})();
