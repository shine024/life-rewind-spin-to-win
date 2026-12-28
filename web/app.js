/* 《满分转盘 / Full Marks Reel》网页验证版 · 界面与交互 */
(function () {
  'use strict';

  const F = window.FMR;
  if (!F) { document.body.innerHTML = '<p style="padding:24px">规则引擎加载失败，请确认 engine.js 与 index.html 在同一目录。</p>'; return; }

  const META_KEY = 'fmr_meta_v' + F.VERSION;
  const RUN_KEY = 'fmr_run_v' + F.VERSION;

  let G = null;
  let meta = loadMeta();
  let rollTimer = null;
  let rollTicker = null;
  let ui = { rulesOpen: false, methodsOpen: false, confirm: null, resultFinalized: false, rolling: false, shownSpin: null, removeMode: null, offerPick: null, hoverIdx: null, bagPlacing: null, bagRot: 0, stagePlayed: null, storyAct: 0, storyBeat: 0, trackSel: [], trackOpen: false, trackDone: false, epilogue: { shown: false, beatIdx: 0 }, choiceCard: null, storyAuto: false, handSel: null, swapFrom: null, selIdx: null, heatmap: false };

  // ============ 存储 ============
  function defaultMeta() { return F.defaultMeta(); }
  function loadMeta() {
    try {
      const raw = localStorage.getItem(META_KEY);
      if (raw) {
        const m = JSON.parse(raw);
        if (m && typeof m === 'object') {
          const d = defaultMeta();
          const merged = Object.assign(d, m);
          // 字段级清洗（防脏数据）
          merged.hobbies = Array.isArray(m.hobbies) ? m.hobbies.filter(h => F.HOBBIES[h]) : [];
          merged.habits = Array.isArray(m.habits) ? m.habits.filter(h => F.HABITS[h]) : [];
          merged.negativeHabits = Array.isArray(m.negativeHabits) ? m.negativeHabits.filter(h => F.NEG_HABITS && F.NEG_HABITS[h]) : [];
          merged.methods = Array.isArray(m.methods) && m.methods.length
            ? m.methods.filter(x => x && F.METHODS[x.id]).map(x => ({ id: x.id, lv: F.clamp(x.lv || 1, 1, F.METHODS[x.id].maxLv), progress: Number(x.progress) || 0 }))
            : d.methods;
          merged.equippedMethods = Array.isArray(m.equippedMethods) ? m.equippedMethods.filter(id => merged.methods.some(x => x.id === id)) : d.equippedMethods;
          merged.equipSlots = F.clamp(Number(m.equipSlots) || 2, 2, 4);
          const bag = (m.bag && typeof m.bag === 'object') ? m.bag : {};
          merged.bag = {
            level: F.clamp(Number(bag.level) || 0, 0, 4),
            placed: (Array.isArray(bag.placed) ? bag.placed : []).filter(p => p && F.BAG_EQUIPS[p.id])
              .map(p => ({ id: p.id, x: Number(p.x) || 0, y: Number(p.y) || 0, rot: p.rot ? 1 : 0, prof: Number(p.prof) || 0 }))
          };
          merged.counters = Object.assign({}, d.counters, m.counters || {});
          merged.statsCarry = Object.assign({}, d.statsCarry, m.statsCarry || {});
          merged.exp = Object.assign({}, d.exp, m.exp || {});
          // V11 R10-2：知识跨世字段清洗 + 老档一次性归一化（V10.2 跨世全保留 → 3 折；expPending 兜底）
          merged.knowledgeNorm = !!m.knowledgeNorm;
          merged.expPending = !!m.expPending;
          merged.knowledgeKeep = (typeof m.knowledgeKeep === 'string' && F.SUBJECT_IDS.includes(m.knowledgeKeep)) ? m.knowledgeKeep : null;
          if (F.knowledgeNormalize(merged)) saveMeta();
          merged.cineFast = !!m.cineFast;
          merged.uiPro = !!m.uiPro;
          merged.prep = F.clamp(Number(m.prep) || 0, 0, F.PREP_MAX);
          merged.thinking = F.clamp(Number(m.thinking) || 0, 0, 100);
          merged.habitTrack = (m.habitTrack && typeof m.habitTrack === 'object') ? m.habitTrack : {};
          merged.genericTrack = (m.genericTrack && typeof m.genericTrack === 'object') ? m.genericTrack : {};
          merged.negativeTrack = (m.negativeTrack && typeof m.negativeTrack === 'object') ? m.negativeTrack : {};
          merged.bestTierRank = Number(m.bestTierRank) || 0;
          merged.bestTierName = typeof m.bestTierName === 'string' ? m.bestTierName : '';
          merged.runs = Number(m.runs) || 0;
          return merged;
        }
      }
    } catch (e) { /* ignore */ }
    return defaultMeta();
  }
  function saveMeta() { try { localStorage.setItem(META_KEY, JSON.stringify(meta)); } catch (e) { /* ignore */ } }
  function saveRun() {
    if (!G || G.phase === 'result') return;
    try { localStorage.setItem(RUN_KEY, JSON.stringify(G)); } catch (e) { /* ignore */ }
  }
  function clearRun() { try { localStorage.removeItem(RUN_KEY); } catch (e) { /* ignore */ } }
  function loadRun() {
    try {
      const raw = localStorage.getItem(RUN_KEY);
      if (!raw) return null;
      const s = JSON.parse(raw);
      if (s && s.version === F.VERSION && Array.isArray(s.board) && s.board.length === 25 && s.phase) return s;
    } catch (e) { /* ignore */ }
    return null;
  }
  function resetUi() {
    ui = { rulesOpen: false, methodsOpen: false, confirm: null, resultFinalized: false, rolling: false, shownSpin: null, removeMode: null, offerPick: null, hoverIdx: null, bagPlacing: null, bagRot: 0, stagePlayed: null, storyAct: 0, storyBeat: 0, trackSel: [], trackOpen: false, trackDone: false, epilogue: { shown: false, beatIdx: 0 }, choiceCard: null, storyAuto: false, handSel: null, swapFrom: null, selIdx: null, heatmap: false };  // B34.1：对齐 L15 全字段（曾漏 trackSel/trackOpen/trackDone/selIdx/heatmap → 下世 undefined）
    const keepLayer = document.getElementById('keep-layer');
    if (keepLayer) keepLayer.remove();
    clearTimeout(rollTimer); rollTimer = null;
    stopRollTicker();
    stopStage();
  }

  // ============ 工具 ============
  function esc(s) {
    return String(s == null ? '' : s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;').replace(/'/g, '&#39;');
  }
  function fmt1(n) { return (Math.round(n * 10) / 10).toFixed(1); }
  function fmtHit(n) { return (Math.round(n * 10) / 10).toFixed(1); }
  function toast(msg, type, ms) {
    const root = document.getElementById('toast-root');
    if (!root) return;
    const el = document.createElement('div');
    el.className = 'toast ' + (type || '');
    el.textContent = msg;
    root.appendChild(el);
    while (root.children.length > 4) root.removeChild(root.firstChild);
    setTimeout(() => { el.classList.add('out'); setTimeout(() => { if (el.parentNode) el.parentNode.removeChild(el); }, 280); }, ms || 2600);
  }

  // ============ V9 毒舌系统台词 toast ============
  function sysToast(trigger, extra) {
    const line = F.sysLine(trigger, Math.random);
    if (line) toast(`🤖 ${line}${extra || ''}`, 'sys', 3800);
  }

  // 结算后的系统督导触发（压力/心情阈值 + 局面反馈）
  function sysWeeklyCheck() {
    if (!G) return;
    if (G.stats.stress > 70) sysToast('stressHigh');
    else if (G.stats.mood < 30) sysToast('moodLow');
  }

  // ============ 事件处理 ============
  function handleEvents(events) {
    if (!Array.isArray(events)) return;
    for (const ev of events) {
      if (!ev) continue;
      if (ev.type === 'hobby') {
        const h = F.HOBBIES[ev.hobby];
        if (h) {
          if (!meta.hobbies.includes(ev.hobby)) { meta.hobbies.push(ev.hobby); saveMeta(); }
          toast(`✨ 爱好觉醒：${h.name}！${h.desc}`, 'hobby', 4800);
        }
      } else if (ev.type === 'newDaily') {
        toast('☀️ 进入第 2 个日常局（共 2 个），周课表重新开始', 'info', 3200);
      } else if (ev.type === 'examStart') {
        toast('📝 期末考试开始（6 周）！Boss：数学题刷新权重 ×2', 'info', 3600);
      } else if (ev.type === 'examNervous') {
        toast('😰 考场紧张：压力 >70，首回合答题池全部变「紧张」！', 'error', 4200);
      } else if (ev.type === 'weekEvent') {
        const e = F.WEEK_EVENTS.find(x => x.id === ev.id) || F.NEG_WEEK_EVENTS.find(x => x.id === ev.id);
        if (e) toast(`${e.icon} 周事件「${e.name}」：${e.desc}`, ev.neg ? 'error' : 'info', 3600);
      } else if (ev.type === 'pick') {
        const isExam = ev.kind === 'exam';
        const def = isExam ? F.ANSWER_BEHAVIORS[ev.id] : F.BEHAVIORS[ev.id];
        if (def) toast(`${def.icon} ${def.name} 加入${isExam ? '答题池' : '习惯池'}`, 'success', 2000);
      } else if (ev.type === 'methodUnlock') {
        const m = F.METHODS[ev.id];
        if (m) toast(`🔓 方法解锁：${m.icon} ${m.name} Lv1${ev.epiphany ? '（顿悟！）' : '（条件达成）'}`, 'success', 3600);
      } else if (ev.type === 'methodUp') {
        const m = F.METHODS[ev.id];
        if (m) toast(`🔼 ${m.icon} ${m.name} 升到 Lv${ev.lv}！${ev.fromShop ? '（学霸笔记）' : ev.byDraw ? '（定向抽取）' : ev.epiphany ? '（顿悟！）' : '（条件达成）'}`, 'success', 2800);
      } else if (ev.type === 'methodProgress') {
        const m = F.METHODS[ev.id];
        if (m) toast(`💡 ${m.icon} ${m.name} 顿悟进度 +1`, 'info', 2000);
      } else if (ev.type === 'habitAwaken') {
        const h = F.HABITS[ev.id];
        if (h) { toast(`💡 习惯点亮「${h.name}」！${h.desc}（跨学段永久）`, 'hobby', 4200); if (!meta.habits.includes(ev.id)) { meta.habits.push(ev.id); saveMeta(); } }
      } else if (ev.type === 'negHabit') {
        const n = F.NEG_HABITS[ev.id];
        if (n) toast(`💢 负面固化「${n.name}」！${n.desc}`, 'error', 4200);
        if (G && (G.negativeHabits || []).length >= 2) sysToast('negativeMany');
      } else if (ev.type === 'negCured') {
        const n = F.NEG_HABITS[ev.id];
        if (n) toast(`✅ 根治负面习惯「${n.name}」，转化为思考 +2`, 'success', 3200);
      } else if (ev.type === 'questOffer') {
        sysToast('questOffer');
      } else if (ev.type === 'questAccept') {
        const q = F.QUESTS[ev.id];
        if (q) toast(`📋 接受任务「${q.name}」：${q.desc}`, 'info', 2800);
      } else if (ev.type === 'questReject') {
        toast('已跳过任务', 'info', 1600);
        sysToast('questReject');
      } else if (ev.type === 'questDone') {
        const q = F.QUESTS[ev.id];
        if (q) toast(`✅ 任务完成「${q.name}」：${q.rewardText}`, 'success', 3200);
        sysToast('questDone');
      } else if (ev.type === 'questPenalty') {
        toast('⚠️ 拒绝警告任务：效率 -10', 'error', 2800);
      } else if (ev.type === 'shopHint') {
        toast('🏪 本周结算完成，系统商城可采购（结算周推荐）', 'info', 3000);
      } else if (ev.type === 'buyEquip') {
        const d = F.BAG_EQUIPS[ev.item];
        if (d) toast(`${d.icon} ${d.name} 已购入${ev.autoPlaced ? '并放入背包新列' : '，进入待放置区'}`, 'success', 2600);
        sysToast('buyItem');
      } else if (ev.type === 'bagUp') {
        toast(`🧰 背包扩容到 Lv${ev.lv}！`, 'success', 2400);
      } else if (ev.type === 'prepSprint') {
        const sub = F.SUBJECTS[ev.subject];
        toast(`🎒 考前冲刺：本周${sub.name}基础分 ×1.1！`, 'success', 2800);
      } else if (ev.type === 'lockTicket') {
        toast('🔒 锁定券生效：本周 1 个玩耍格不被替换', 'info', 2400);
      } else if (ev.type === 'examFinished') {
        finalizeRun(ev.result || G.result);
      } else if (ev.type === 'choice') {
        const tr = document.getElementById('toast-root');
        if (tr) tr.innerHTML = '';
        ui.choiceCard = ev;
        renderModal();
      }
    }
  }
  function finalizeRun(result) {
    if (ui.resultFinalized || !result) return;
    ui.resultFinalized = true;
    for (const h of (result.hobbies || [])) if (!meta.hobbies.includes(h)) meta.hobbies.push(h);
    meta.runs = (meta.runs || 0) + 1;
    if ((result.tier.rank || 0) > (meta.bestTierRank || 0)) {
      meta.bestTierRank = result.tier.rank;
      meta.bestTierName = result.tier.name;
    }
    // 0.6 学段结束：自然恢复 + 继承 + 槽位成长（V9：按 stageAfter 推进学段/选校/结局）
    if (G) {
      const carry = F.endStage(G);
      meta.statsCarry = carry.statsCarry;
      meta.thinking = carry.thinking;
      meta.logic = carry.logic || meta.logic || 0;
      meta.logics = carry.logics || meta.logics || [];
      meta.exp = carry.exp;
      meta.prep = carry.prep;
      // V10.2 局内字段回写（endStage 已写 G.lastTierRank；eraFlags 为一次性年代事件标记，须跨学段保留）。
      // 必须放在 ending 分支之前：该分支 newLifeReset 会把 lastTierRank/eraFlags 清零
      meta.lastTierRank = G.lastTierRank;
      meta.eraFlags = (G.eraFlags || []).slice();
      meta.sarsWeeks = G.sarsWeeks || 0;
      meta.weekEventUp = !!G.weekEventUp;
      meta.houseOwned = !!G.houseOwned;
      meta.familyItems = (G.familyItems || []).slice();
      const after = G.stageAfter || 'stage';
      const failed = (result.tier && (result.tier.rank || 0) === 0) && !G.makeupBail; // V11 R11-3：补考保底（中考普高/高考专科）不算失败，正常推进
      if (failed) sysToast('retained');
      else if (result.tier && (result.tier.rank || 0) >= 2) sysToast('highScore');
      if (after === 'ending') {
        // 高考结束 → 结算结局（§11）
        const ending = F.computeEnding(G, meta);
        meta.lastEnding = ending;
        meta.endings = meta.endings || [];
        meta.endings.push({ life: meta.life || 1, id: ending.id, name: ending.name, score: ending.lifeScore });
        if ((result.tier.rank || 0) >= 3) meta.highUniRuns = (meta.highUniRuns || 0) + 1;
        F.newLifeReset(meta);
        meta.storySeen = false; // 每世重播序章（可跳过）
      } else if (!failed) {
        const nid = F.nextStageId(G.stageId);
        if (nid) meta.stageId = nid;
        // 留级：stageId 不变（系统重启保留 meta，重开本学段）
      }
      meta.habits = (G.habits || []).slice();
      meta.habitTrack = Object.assign({}, G.habitTrack || {});
      meta.genericTrack = Object.assign({}, G.genericTrack || {});
      meta.negativeHabits = (G.negativeHabits || []).slice();
      meta.negativeTrack = Object.assign({}, G.negativeTrack || {});
      meta.counters = Object.assign({}, G.counters || {});
      meta.methods = (G.methods || []).map(m => ({ id: m.id, lv: m.lv, progress: m.progress || 0 }));
      meta.bag = { level: G.bag.level, placed: G.bag.placed.map(p => ({ id: p.id, x: p.x, y: p.y, rot: p.rot, prof: p.prof || 0 })) };
      if ((result.tier.rank || 0) >= 1 && meta.equipSlots < 3) meta.equipSlots = 3;
      if ((result.tier.rank || 0) >= 3) { meta.equipSlots = 4; if (meta.bag.level < 4) meta.bag.level = 4; }
    }
    saveMeta();
    clearRun();
  }

  function startNewRun() {
    const { state, events } = F.createRun(meta, Math.random);
    G = state;
    resetUi();
    handleEvents(events);
    saveRun();
    render();
  }
  function continueRun() {
    const s = loadRun();
    if (!s) { toast('没有可继续的存档', 'error'); render(); return; }
    G = s;
    resetUi();
    resumePendingChoice();   // B34.1 续档补弹：弹卡未答时退出，choiceCard（易失）丢失但 pendingChoiceOptions 在档里
    render();
  }
  // B34.1：从档内 pendingChoiceOptions 重建弹卡（title/text 从事件表查，flashback 固定文案）
  function resumePendingChoice() {
    ui.choiceCard = null;
    const wco = (G && G.pendingChoiceOptions) || null;
    if (!wco || !Array.isArray(wco.options)) return;
    const evId = String(wco.id || '');
    let title = '', text = '';
    if (evId === 'flashback') {
      title = '23:47 的工位';
      text = '你伏在工位上，忽而回到前世的深夜。屏幕的光照着体检报告。';
    } else {
      const ev = F.WEEK_EVENTS.concat(F.EXTRA_WEEK_EVENTS).find(e => e.id === evId);
      if (ev) { title = ev.name || evId; text = (ev.desc || '') + '（本周内选择；未选默认第一项）'; }
    }
    if (!title) title = evId;   // 兜底：表里查不到也照样弹（选项数据在档内）
    ui.choiceCard = { type: 'choice', id: evId, title, text, options: wco.options };
  }
  // ============ 0.6：盘外资产快照回 meta ============
  function syncMetaFromState() {
    if (!G) return;
    meta.habits = (G.habits || []).slice();
    meta.habitTrack = Object.assign({}, G.habitTrack || {});
    meta.genericTrack = Object.assign({}, G.genericTrack || {});
    meta.negativeHabits = (G.negativeHabits || []).slice();
    meta.negativeTrack = Object.assign({}, G.negativeTrack || {});
    meta.counters = Object.assign({}, G.counters || {});
    meta.prep = F.clamp(G.prep || 0, 0, F.PREP_MAX);
    meta.methods = (G.methods || []).map(m => ({ id: m.id, lv: m.lv, progress: m.progress || 0 }));
    meta.equippedMethods = (G.equippedMethods || []).slice();
    meta.thinking = Number(G.thinking) || 0;
    meta.logic = Number(G.logic) || 0;
    meta.logics = (G.logics || []).slice();
    const expAll = {};
    for (const s of F.SUBJECT_IDS) expAll[s] = Number(G.exp[s]) || 0;
    meta.exp = expAll;
    meta.bag = { level: G.bag.level, placed: G.bag.placed.map(p => ({ id: p.id, x: p.x, y: p.y, rot: p.rot, prof: p.prof || 0 })) };
    meta.equipSlots = G.equipSlots;
    // V10.2 局内字段（与 engine.applyMetaToState 读的四个键一一对应）
    meta.lastTierRank = G.lastTierRank;
    meta.eraFlags = (G.eraFlags || []).slice();
    meta.sarsWeeks = G.sarsWeeks || 0;
    meta.weekEventUp = !!G.weekEventUp;
    meta.houseOwned = !!G.houseOwned;
    meta.familyItems = (G.familyItems || []).slice();
    saveMeta();
  }

  function afterAction() {
    ui.removeMode = null;
    ui.offerPick = null;
    ui.hoverIdx = null;
    syncMetaFromState();
    saveRun();
    render();
  }
  function poolOfState(s) { return s.phase === 'exam' ? ((s.exam && s.exam.pool) || []) : (s.habitPool || []); }
  function poolDefOf(s, id) { return s.phase === 'exam' ? F.ANSWER_BEHAVIORS[id] : F.BEHAVIORS[id]; }
  function isNegDef(s, id) { const d = poolDefOf(s, id); return s.phase === 'exam' ? d.kind === 'negative' : !d.positive; }
  function isMethodOffer(id) { return typeof id === 'string' && id.indexOf('m:') === 0; }
  function methodOf(s, id) { return (s.methods || []).find(m => m.id === id) || null; }
  function methodDesc(mid, lv, isExam) { const m = F.METHODS[mid]; return isExam ? m.examDesc(lv) : m.dailyDesc(lv); }

  // ============ 菜单（0.6） ============
  function renderMenu() {
    const saved = loadRun();
    let savedTxt = '';
    if (saved) {
      const stg = F.STAGE_CONFIG[saved.stageId];
      const unit = stg ? stg.units[saved.unitIndex || 0] : null;
      if (saved.phase === 'daily') savedTxt = `${stg ? stg.name : ''} ${unit ? unit.label : '日常'} · 第 ${saved.round}/${saved.maxRound} 周`;
      else if (saved.phase === 'exam') savedTxt = `${unit ? unit.label : '考试'} · 第 ${saved.round}/${saved.maxRound} 周`;
      else savedTxt = '进行中';
    }
    const habitChips = meta.habits.map(h => F.HABITS[h] ? `<span class="meta-chip">${F.HABITS[h].icon} ${F.HABITS[h].name}</span>` : '').join('');
    const hobbyChips = meta.hobbies.map(h => `<span class="meta-chip">${F.HOBBIES[h].icon} ${F.HOBBIES[h].name}</span>`).join('');
    const methodChips = meta.methods.map(m => `<span class="meta-chip">${F.METHODS[m.id].icon} ${F.METHODS[m.id].name} Lv${m.lv}</span>`).join('');
    const equipChips = meta.bag.placed.map(p => { const d = F.BAG_EQUIPS[p.id]; return d ? `<span class="meta-chip">${d.icon} ${d.name}</span>` : ''; }).join('');
    const bestChip = meta.bestTierRank > 0 ? `<span class="meta-chip best">🏅 最佳录取：${esc(meta.bestTierName)}</span>` : '';
    const runsTxt = meta.runs > 0 ? `<span>已重开 ${meta.runs} 世</span>` : '';
    const prepChip = meta.prep > 0 || meta.thinking > 0 ? `<span class="meta-chip">🎒 准备度 ${meta.prep || 0}/20 · 💡 思考 ${Math.round(meta.thinking)}</span>` : '';
    const hasMeta = meta.hobbies.length > 0 || meta.bestTierRank > 0 || meta.runs > 0;
    const mini = [
      ['m', '📕'], ['b', '👂'], ['c', '📖'], ['b', '✍️'], ['m', '📗'],
      ['b', '🙋'], ['c', '🔢'], ['p', '🎈'], ['c', '🔢'], ['neg', '💥'],
      ['b', '🌙'], ['c', '📖'], ['c', '🔢'], ['c', '📖'], ['b', '🎯'],
      ['b', '💬'], ['p', '💭'], ['c', '📖'], ['r', '📚'], ['b', '🙋'],
      ['m', '◇'], ['b', '🎯'], ['c', '🔢'], ['b', '🌙'], ['m', '◇']
    ].map(([cls, icon]) => `<div class="mini-cell ${cls}">${icon}</div>`).join('');

    return `<div class="menu-wrap">
      <section class="menu-hero">
        <div>
          <span class="menu-kicker">🎡 满分系统绑定 · 网页验证版 0.6 · 初一到高三</span>
          <h1 class="menu-title">重开人生：转盘逆袭<small>Life Rewind: Spin to Win</small></h1>
          <p class="menu-tagline">「满分系统」绑定成功。三步循环：<b>① 每周摇 5×5 转盘</b>——中央按课表落课时、外圈落行为牌；<b>② 邻接点亮习惯</b>——任务拿奖励、负向行为有代价、装备改写命运；<b>③ 期末兑现成录取档</b>——不达标就重开一世，学段资产全部继承。</p>
          <div class="menu-actions">
            <button class="btn primary big" data-act="start-new">系统绑定 · 开始新一世</button>
            ${saved ? `<button class="btn secondary" data-act="continue">继续本世进度<small style="font-weight:600;color:var(--muted);margin-left:6px">${esc(savedTxt)}</small></button>` : ''}
            <button class="btn ghost" data-act="open-methods">🧭 学习方法配置</button>
            <button class="btn ghost" data-act="open-rules">📖 规则与系统说明</button>
          </div>
          <div class="menu-note">2 个日常局（各 8 周）+ 1 次期末（6 周）· 约 15–20 分钟 · 进度自动存档<br>${hasMeta ? `学段资产已继承：习惯 ${meta.habits.length} · 方法 ${meta.methods.length} · 背包装备 ${meta.bag.placed.length} · 准备度 ${meta.prep || 0} · 爱好 ${meta.hobbies.length}` : '第一世没有局外资产；点亮习惯、解锁方法、背包装备、爱好性格都会永久保留到后续世与重开。'}</div>
          <div class="menu-meta"><b>盘外资产</b>${habitChips}${methodChips}${equipChips}${hobbyChips}${prepChip}${bestChip}${runsTxt}${hasMeta ? '<button class="link-btn" data-act="clear-meta">清除全部资产</button>' : ''}</div>
        </div>
        <div class="menu-art">
          <div class="mini-board"><div class="mini-grid">${mini}</div><div class="mini-caption">盘面示意：中央课时/题目 · 外圈行为落位 · 四角佩戴方法</div></div>
        </div>
      </section>
      <section class="menu-features">
        <div class="feature-card"><div class="f-icon">🎰</div><h3>周回合 + 定向抽取</h3><p>1 回合 = 1 周：每周按周课表（语×3 数×3 英×2 体×1 自×1）随机落 6 格课时 + 3 格玩耍。砍掉强制弹窗：<b>每周免费定向抽取 1 张行为</b>入池，不够可花 20 积分再抽；35% 概率触发周事件（突击小测 / 换座位 / 叛逆期…）。</p></div>
        <div class="feature-card"><div class="f-icon">🎒</div><h3>可变背包 + 出口邻接</h3><p>背包装备（课外书/运动器材/学习机/爱好课/书包/锁定夹/重摇核心），按形状占格、可旋转；<b>触底边出口行才生效</b>：改写玩耍替换率与课时刷新权重。商城可扩容背包（2×2 → 4×4），装备跨学段保留。</p></div>
        <div class="feature-card"><div class="f-icon">💡</div><h3>技能面板：习惯 / 方法 / 负面</h3><p>正向行为邻接课时累计满 4 点<b>自动点亮习惯</b>（跨周跨学段）；学习方法满足<b>组合条件</b>解锁、佩戴进四角（初始 2 槽，升学扩到 4）；负面行为纠缠固化<b>负面习惯</b>（浮躁/注意力分散/话痨），订正贴可根治并转化思考。</p></div>
        <div class="feature-card"><div class="f-icon">📋</div><h3>系统任务 + 学段继承</h3><p>每周可选 1 个<b>系统任务</b>（周常/挑战/警告），完成拿奖励、拒绝警告有惩罚；期末消耗<b>准备度</b>做单科冲刺。学段结束按比例继承属性、100% 继承思考 / 知识经验 / 习惯 / 方法 / 背包，重开一世再来。</p></div>
      </section>
      <div class="menu-foot"><span>验证版范围：初一到高三全学段（V10）；6×6 盘面、拖拽放置与美术音效尚未实装。</span><span>建议桌面浏览器体验（Chrome / Edge）。</span></div>
    </div>`;
  }

  function stageOf0() { return (window.FMR.STAGE_CONFIG[G && G.stageId] || window.FMR.STAGE) || {}; }

  // ============ 顶栏 ============
  function renderHeader() {
    const el = document.getElementById('hdr');
    const brand = `<div class="brand"><div class="brand-mark">逆</div><div class="brand-text"><span class="brand-cn">重开人生</span><span class="brand-en">Life Rewind · 网页母版 V9 · 第 ${meta.life || 1} 世</span></div></div>`;
    if (!G) {
      el.innerHTML = `<div class="hdr-inner">${brand}<div class="hdr-right"><button class="btn ghost" data-act="open-rules">📖 规则</button></div></div>`;
      return;
    }
    const stg = F.STAGE_CONFIG[G.stageId] || F.STAGE;
    const unit = stg.units[G.unitIndex || 0] || {};
    let pillCls = '', pillTxt = '', subTxt = '';
    const stateTxt = G.pendingPick ? ' · 待替换' : (G.settled ? ' · 已结算' : ' · 待结算');
    if (G.phase === 'daily') {
      pillTxt = `${stg.short || stg.name} · ${unit.label || '日常'}`; subTxt = `第 ${G.round} / ${G.maxRound} 周` + stateTxt;
    } else if (G.phase === 'exam') {
      pillCls = 'exam'; pillTxt = unit.label || '考试'; subTxt = `第 ${G.round} / ${G.maxRound} 周` + stateTxt;
    } else {
      pillCls = 'result'; pillTxt = '学段结算'; subTxt = stg.name;
    }
    el.innerHTML = `<div class="hdr-inner">${brand}
      <div class="hdr-mid"><span class="phase-pill ${pillCls}">${pillTxt}</span><span class="phase-sub">${subTxt}</span></div>
      <div class="hdr-right"><button class="btn ghost" data-act="open-rules">📖 规则</button>${hasKey('methods') ? '<button class="btn ghost" data-act="open-methods">🧭 方法</button>' : ''}${G.phase !== 'result' ? '<button class="btn ghost" data-act="save-exit">💾 存档并退出</button>' : ''}</div>
    </div>`;
  }


  // ============ 属性条 ============
  function renderStatsBar() {
    const st = G.stats;
    const defs = [
      { key: 'stamina', icon: '💪', label: '体力', tip: '考试中 <30 时得分 ×0.8；日常体力<30 行为产出 ×0.7（疲惫）。审题/检查耗体力，体育课/运动/早睡恢复。' },
      { key: 'brain', icon: '🧠', label: '脑力', tip: '知识经验 ×(脑力/50)；脑力<30 触发「脑雾」经验 ×0.7。' },
      { key: 'mood', icon: '😊', label: '心情', tip: '考试时 ≥70 得分 ×1.2；<30 得分 ×0.8（厌学：正向抽取减半）。' },
      { key: 'stress', icon: '😰', label: '压力', tip: '考试 >70 焦虑 ×0.8；>85 崩溃边缘思考减半。' },
      { key: 'efficiency', icon: '⚡', label: '效率', tip: '知识经验 ×(效率/50)。能量饮料可临时 +10。' }
    ];
    const chips = defs.map(d => {
      const v = st[d.key];
      let cls = '';
      if (d.key === 'mood' && v >= 70) cls = ' good';
      if (d.key === 'stress' && v > 70) cls = ' danger';
      if (d.key === 'stamina' && v < 30) cls = ' danger';
      if (d.key === 'mood' && v < 30) cls = ' danger';
      const buff = d.key === 'efficiency' && G.energyRounds > 0 ? `<span class="buff">+10</span>` : '';
      const valTxt = d.key === 'efficiency' && G.energyRounds > 0 ? fmt1(v) : (Number.isInteger(v) ? v : fmt1(v));
      return `<div class="stat-chip s-${d.key}${cls}" title="${esc(d.tip)}"><div class="stat-top"><span class="stat-label">${d.icon} ${d.label}</span><span class="stat-val">${valTxt}${buff}</span></div><div class="stat-bar"><i style="width:${F.clamp(v, 0, 100)}%"></i></div></div>`;
    }).join('');
    const ev = G.phase === 'daily' ? G.weekEvent : null;
    return `<div class="stats-bar">${chips}
      <div class="stat-extra">
        <div class="extra-chip sp" title="积分：系统商城货币，不跨学段保留"><span>⭐ 积分</span><b>${fmt1(G.sp)}</b></div>
        <div class="extra-chip think" title="思考能力：考试得分乘数 = 1 + 思考/100（跨学段 100% 继承）"><span>💡 思考</span><b>${fmt1(G.thinking)}</b></div>
        <div class="extra-chip prep" title="学习准备度：每周无负向行为且压力≤50、心情≥50 时 +1；期末消耗 3 点做单科冲刺 ×1.1（跨学段继承）"><span>🎒 准备度</span><b>${G.prep || 0}/${F.PREP_MAX}</b></div>
        ${ev ? `<div class="extra-chip event${ev.neg ? ' neg' : ''}" title="${esc(ev.desc)}">${ev.icon} ${esc(ev.name)}</div>` : ''}
      </div>
    </div>`;
  }


  // ============ 日常左侧（0.6 周视图 + 系统任务卡） ============
  function renderQuestCard() {
    if (!G.questOffer) return '';
    const q = F.QUESTS[G.questOffer];
    if (!q) return '';
    const kindTxt = q.kind === 'warn' ? '⚠️ 警告' : q.kind === 'challenge' ? '🎯 挑战' : '📋 周常';
    return `<div class="panel quest-card">
      <div class="panel-title">系统任务 <span class="sub">${kindTxt} · 本周可选</span></div>
      <div class="quest-main"><span class="quest-icon">${q.icon}</span><div style="min-width:0"><b>${q.name}</b><div class="quest-desc">${esc(q.desc)}</div><div class="quest-reward">奖励：${esc(q.rewardText)}</div></div></div>
      <div class="quest-actions"><button class="btn primary tiny" data-act="quest-accept" data-id="${q.id}" draggable="false">接受</button><button class="btn ghost tiny" data-act="quest-reject" draggable="false">${q.kind === 'warn' ? '拒绝（效率 -10）' : '跳过'}</button></div>
    </div>`;
  }
  function renderDailyLeft() {
    const wk = F.WEEK_SCHEDULE;
    const schedTxt = Object.keys(wk).map(k => `${F.COURSES[k] ? F.COURSES[k].name : k}×${wk[k]}`).join(' ');
    const actual = (G.weekCourses || []);
    const actCounts = {};
    for (const c of actual) actCounts[c] = (actCounts[c] || 0) + 1;
    const actTxt = actual.length ? Object.keys(actCounts).map(k => `${F.COURSES[k].name}×${actCounts[k]}`).join('、') : '—';
    const dots = Array.from({ length: G.maxRound }, (_, i) => {
      const r = i + 1;
      let cls = 'round-dot';
      if (r < G.round) cls += ' done';
      if (r === G.round) cls += ' current';
      if (r % F.SHOP_EVERY === 0) cls += ' shop';
      return `<div class="${cls}" title="第 ${r} 周${r % F.SHOP_EVERY === 0 ? '（结算后推荐进商城）' : ''}">${r}</div>`;
    }).join('');
    const stg = F.STAGE_CONFIG[G.stageId] || F.STAGE;
    const nextShopWeek = Math.min(G.maxRound, Math.ceil(G.round / F.SHOP_EVERY) * F.SHOP_EVERY);
    const shopHint = G.round === nextShopWeek ? '🏪 本周结算后推荐进系统商城' : `🏪 第 ${nextShopWeek} 周结算后推荐进商城`;
    const ev = G.weekEvent;
    return `${renderQuestCard()}<div class="panel">
      <div class="panel-title">本周课表 <span class="sub">${(F.STAGE_CONFIG[G.stageId] || {}).short || ''} ${(stg.units[G.unitIndex || 0] || {}).label || '日常'} · 第 ${G.round}/${G.maxRound} 周</span></div>
      <div class="current-course">
        <div class="cc-kicker">每周课表数量（固定）</div>
        <div class="cc-main"><div class="cc-icon">🗓️</div><div><div class="cc-name">${schedTxt}</div><div class="cc-desc">每周从课时池随机抽 ${actual.length || 6} 格落中央，其余为玩耍格</div></div></div>
        <div class="cc-note">本周实际落位：${actTxt}${ev ? `<br>${ev.icon} 周事件「${ev.name}」：${esc(ev.desc)}` : ''}</div>
      </div>
      <div class="round-dots">${dots}</div>
      <div class="shop-hint">${shopHint}</div>
      <div class="recovery-note">自然恢复改到学段结束：体力 +10，压力 -8，心情 +8。知识经验 / 思考 / 习惯 / 方法 / 背包 / 准备度跨学段继承。</div>
    </div>`;
  }

  // ============ 考试左侧（0.6） ============
  function renderExamLeft() {
    const ex = G.exam;
    const rows = F.SUBJECT_IDS.map(s => {
      const sub = F.SUBJECTS[s];
      const has = ex.scores[s] != null;
      const sc = has ? ex.scores[s] : 0;
      const full = ex.full[s];
      return `<div class="subject-prog"><div class="sp-head"><span>${sub.icon} ${sub.name}${full ? '<span class="sp-full">满分</span>' : ''}</span><span class="sp-score">${has ? fmt1(sc) : '—'} / ${F.FULL_SCORE}</span></div><div class="bar"><i style="width:${has ? (sc / F.FULL_SCORE * 100).toFixed(1) : 0}%;background:${sub.color}"></i></div></div>`;
    }).join('');
    const dots = Array.from({ length: G.maxRound }, (_, i) => {
      const r = i + 1;
      let cls = 'round-dot exam';
      if (r < G.round) cls += ' done';
      if (r === G.round) cls += ' current';
      return `<div class="${cls}" title="第 ${r} 周">${r}</div>`;
    }).join('');
    const sprintAvail = !G.examPrepUsed && !G.settled && (G.prep || 0) >= F.PREP_SPRINT_COST;
    const sprintBtns = F.SUBJECT_IDS.map(s => {
      const sub = F.SUBJECTS[s];
      return `<button class="mini-btn" data-act="prep-sprint" data-subject="${s}" draggable="false" ${sprintAvail ? '' : 'disabled'} title="消耗 3 点准备度：本周${sub.name}基础分 ×1.1（每场 1 次）">${sub.icon} 冲刺</button>`;
    }).join('');
    return `<div class="panel exam-info-card">
      <div class="panel-title">${G.examLabel || '期末考试'} <span class="sub">${(F.STAGE_CONFIG[G.stageId] || F.STAGE).name} · 第 ${G.round}/${G.maxRound} 周</span></div>
      <div class="exam-total"><b>${fmt1(ex.total)}</b><span>/ ${F.FULL_SCORE * 3} 分</span></div>
      ${rows}
      <div class="round-dots" style="margin-top:12px">${dots}</div>
      <div class="boss-card"><b>👹 期末 Boss 限制</b>数学题刷新权重 ×2（数学题出现概率翻倍）。某科满 ${F.FULL_SCORE} 分后不再刷新该科题目，轮次自动转向其他科。</div>
      <div class="panel-title" style="margin-top:10px">🎒 学习准备度 <span class="sub">${G.prep || 0}/${F.PREP_MAX}${G.examPrepUsed ? ' · 本场冲刺已用' : ''}</span></div>
      <div class="prep-row">${sprintBtns}</div>
      ${(G.equippedMethods || []).map(id => {
        const mm = (G.methods || []).find(x => x.id === id);
        if (!mm) return '';
        const m = F.METHODS[id];
        const used = id === 'cuotiben' && G.usedClearing;
        const stTxt = id === 'cuotiben' ? (used ? '本场已用' : '本场可用') : '生效中';
        return `<div class="method-chip${used ? ' used' : ''}" style="margin-top:6px"><span>${m.icon}</span><div style="min-width:0"><span class="mc-name">${m.name} Lv${mm.lv}</span><div>${esc(m.examDesc(mm.lv))}</div></div><span class="mc-state">${stTxt}</span></div>`;
      }).join('')}
    </div>`;
  }

  // ============ 盘面 ============
  function hasMethodNeighbor(cell, methodId) {
    return F.NEIGHBORS[cell.idx].some(n => G.board[n].zone === 'method' && G.board[n].method === methodId);
  }
  function courseTileHTML(cell) {
    const c = F.COURSES[cell.content];
    const badge = cell.content === 'self' && hasMethodNeighbor(cell, 'cuotiben') ? '<span class="tile-badge" title="邻接错题本：自习经验提升">📕</span>' : (hasMethodNeighbor(cell, 'pomodoro') ? '<span class="tile-badge" title="邻接番茄钟：本格经验提升">⏱️</span>' : '');
    return `<div class="tile tile-course c-${c.id}" title="${esc(c.desc + (badge ? '；邻接方法加成' : ''))}">${badge}<span class="tile-icon">${c.icon}</span><span class="tile-name">${c.name}</span><span class="tile-sub">${c.sub}</span></div>`;
  }
  function playTileHTML(cell) {
    const p = F.PLAY_SYMBOLS[cell.content];
    let badge = '', sourceTxt = '';
    if (cell.replacedBy && cell.replacedBy.indexOf('item:') === 0) {
      const it = F.ITEMS[cell.replacedBy.slice(5)];
      if (it) { badge = `<span class="tile-badge" title="由「${esc(it.name)}」替换而来">${it.icon}</span>`; sourceTxt = `（${it.name}替换）`; }
    } else if (cell.replacedBy && cell.replacedBy.indexOf('hobby:') === 0) {
      const h = F.HOBBIES[cell.replacedBy.slice(6)];
      if (h) { badge = `<span class="tile-badge hobby" title="由爱好「${esc(h.name)}」自动转化">${h.icon}</span>`; sourceTxt = `（${h.name}转化）`; }
    }
    return `<div class="tile tile-play p-${p.id}${cell.replacedBy ? ' replaced' : ''}" title="${esc(p.name + '：' + p.desc + sourceTxt)}">${badge}<span class="tile-icon">${p.icon}</span><span class="tile-name">${p.name}</span><span class="tile-sub">${p.sub}</span></div>`;
  }

  const ROLL_ICONS = ['📖', '🔢', '🔤', '⚽', '📝', '🎈', '💭', '💬', '👂', '✍️', '🙋', '🌙', '💥', '🌫️', '🗣️', '📕', '📗', '🔍', '✅', '🎯', '🎲', '😰', '⏭️', '📚', '🏃', '💻'];

  function renderRollingBoard() {
    const cells = [];
    for (let i = 0; i < 25; i++) {
      const r = Math.floor(i / 5), c = i % 5;
      const zone = F.zoneOf(r, c);
      cells.push(`<div class="cell rolling zone-${zone}" data-cell="${i}"><span class="roll-icon">${ROLL_ICONS[(i * 7 + 3) % ROLL_ICONS.length]}</span></div>`);
    }
    return `<div class="board-panel"><div class="board-head"><div class="zone-legend"><span><i class="z-course"></i>${G.phase === 'exam' ? '题目区' : '课时区'}</span><span><i class="z-habit"></i>${G.phase === 'exam' ? '答题位' : '习惯区'}</span><span><i class="z-method"></i>方法区</span></div><div class="board-tip">🎰 转盘滚动中…</div></div><div class="board rolling-board" id="board">${cells.join('')}</div></div>`;
  }

  // V11 R11-2 手牌放置制：点手牌 → 点外圈空格放置；负向必须放
  function renderHandRow() {
    if (!G || G.settled || (G.phase !== 'daily' && G.phase !== 'exam') || !(G.hand || []).length) return '';
    const cards = (G.hand || []).map(c => {
      const def = G.phase === 'exam' ? F.ANSWER_BEHAVIORS[c.id] : F.BEHAVIORS[c.id];
      const isNeg = G.phase === 'exam' ? (def && def.kind === 'negative') : (def && !def.positive);
      return `<button class="hand-card ${isNeg ? 'neg' : 'pos'} ${ui.handSel === c.uid ? 'sel' : ''}" data-act="hand-pick" data-uid="${c.uid}" title="${esc(def.desc || '')}">${def.icon || ''} ${esc(def.name || c.id)}${isNeg ? ' ⚠' : ''}</button>`;
    }).join('');
    const discardBtn = `<button class="mini-btn" data-act="hand-discard" ${ui.handSel ? '' : 'disabled'}>弃正向牌</button>`;
    const undoBtn = `<button class="mini-btn" data-act="hand-undo" ${(G.behaviorLanding || []).length ? '' : 'disabled'}>↩ 撤销放置</button>`;
    const redrawBtn = `<button class="mini-btn" data-act="hand-redraw">🔁 重抽手牌（${(G.rerollsThisWeek || 0) > 0 ? `免费×${G.rerollsThisWeek}` : `券×${G.consumables.reroll}`}）</button>`;
    return `<div class="hand-row"><span class="hand-label">🖐 手牌（点牌→点外圈空格放置；负向必须放）</span>${cards}${discardBtn}${undoBtn}${redrawBtn}</div>`;
  }

  // V11 R11-1 高一章换课行（点课表科目选 from → 点候选科目选 to）
  function renderSwapRow() {
    if (!G || G.settled || G.phase !== 'daily' || G.stageId !== 'senior_y1') return '';
    if (G.weekSwapUsed) return `<div class="hand-row"><span class="hand-label">🗓 本周换课已用（1 次/周）</span></div>`;
    const sch = F.scheduleOf(G) || {};
    const subjects = Object.keys(sch).filter(k => sch[k] > 0);
    const other = F.SUBJECT_IDS.filter(s => !subjects.includes(s));
    const fromChips = subjects.map(s => `<button class="hand-card ${ui.swapFrom === s ? 'sel' : ''}" data-act="swap-from" data-id="${s}">${SUBJ_NAMES[s] || s}×${sch[s]}</button>`).join('');
    const toChips = ui.swapFrom ? other.map(s => `<button class="hand-card pos" data-act="swap-to" data-id="${s}">→ ${SUBJ_NAMES[s] || s}</button>`).join('') : '<span class="muted" style="font-size:11.5px">先点要换掉的课</span>';
    return `<div class="hand-row"><span class="hand-label">🗓 换课（每周 1 次免费）</span>${fromChips}${toChips}</div>`;
  }

  function renderBoard() {
    if (ui.rolling) return renderRollingBoard();
    const isExam = G.phase === 'exam';
    const removeMode = !!ui.removeMode && !G.settled && !G.awaitingOffer;

    const cells = G.board.map(cell => {
      let inner = '', cls = 'cell zone-' + cell.zone, title = '';
      const attrs = `data-cell="${cell.idx}" data-zone="${cell.zone}"${cell.zone === 'habit' ? ' data-act="cell-sel"' : ''}`;
      if (cell.zone === 'habit') {
        const b = cell.behavior;
        if (b) {
          const def = poolDefOf(G, b.id);
          const neg = isExam ? def.kind === 'negative' : !def.positive;
          const removable = removeMode && neg;
          cls += ' has-tile' + (removable ? ' removable' : '') + (ui.selIdx === cell.idx ? ' sel-persist' : '') + (ui.heatmap ? (neg ? ' heatmap-neg' : ' heatmap-pos') : ''); // V11 R11-4
          const tip = isExam ? `${def.name}：${def.desc}` : `${def.name}·F：${def.desc}`;
          if (isExam) {
            inner = `<div class="tile-answer-ring${neg ? ' negative' : ''}${removable ? ' removable' : ''}" ${removable ? `data-act="remove-pick" data-uid="${b.uid}"` : ''} title="${esc(tip)}"><span class="tile-icon">${def.icon}</span><span class="ar-name">${def.name}</span><span class="ar-sub">${removable ? '点击移除' : '邻接生效'}</span></div>`;
          } else {
            inner = `<div class="tile tile-behavior ${neg ? 'neg' : 'pos'}${removable ? ' removable' : ''}" ${removable ? `data-act="remove-pick" data-uid="${b.uid}"` : ''} title="${esc(tip)}"><span class="tile-icon">${def.icon}</span><span class="tile-name">${def.name}<span class="tier-badge">F</span></span>${removable ? '<span class="tile-sub">点击移除</span>' : ''}</div>`;
          }
        } else {
          cls += ' empty-slot' + (ui.selIdx === cell.idx ? ' sel-persist' : '') + (ui.heatmap ? ' heatmap-none' : ''); // V11 R11-4
          const placeable = !!ui.handSel && !G.settled && (G.phase === 'daily' || G.phase === 'exam') && !ui.rolling;
          inner = `<div class="cell-empty${placeable ? ' placeable' : ''}"${placeable ? ` data-act="cell-place" data-cell="${cell.idx}" title="点击放置选中手牌"` : ''}><span class="slot-mark">${placeable ? '🖐' : '·'}</span></div>`;
          title = isExam ? '答题行为落位空位' : '行为落位空位';
        }
      } else if (cell.zone === 'method') {
        if (cell.method) {
          const m = F.METHODS[cell.method];
          const mm = methodOf(G, cell.method);
          const lv = mm ? mm.lv : 1;
          const used = G.usedClearing && cell.method === 'cuotiben';
          cls += ' has-tile';
          inner = `<div class="tile tile-method${used ? ' used' : ''}" title="${esc(m.name + ' Lv' + lv + '：' + methodDesc(cell.method, lv, isExam))}"><span class="tile-icon">${m.icon}</span><span class="tile-name">${m.name}</span><span class="tile-sub">${used ? '已使用' : 'Lv' + lv + ' 方法'}</span></div>`;
        } else {
          inner = `<div class="cell-empty"><span class="slot-mark">◇</span><span class="empty-label">未佩戴</span></div>`;
        }
      } else {
        if (!isExam) {
          if (cell.kind === 'course') inner = courseTileHTML(cell);
          else if (cell.kind === 'play') inner = playTileHTML(cell);
        } else if (cell.kind === 'question') {
          const q = cell.question, sub = F.SUBJECTS[q.subject];
          const adjBeh = F.NEIGHBORS[cell.idx].filter(n => G.board[n].zone === 'habit' && G.board[n].behavior).map(n => G.board[n].behavior);
          const pv = F.previewExamQuestion(G, cell.idx);
          let ribbon = '';
          if (pv && adjBeh.length) {
            const icons = adjBeh.slice(0, 4).map(b => { const ad = F.ANSWER_BEHAVIORS[b.id]; return `<span class="q-beh ${ad.kind}">${ad.icon}</span>`; }).join('');
            const more = adjBeh.length > 4 ? `<span class="q-beh more">+${adjBeh.length - 4}</span>` : '';
            ribbon = `<div class="answer-ribbon ${pv.skip ? 'negative' : 'positive'}">${icons}${more}<b>${pv.skip ? '0' : pv.expected.toFixed(0)}分</b></div>`;
            cls += ' has-answer';
          }
          const tags = [];
          if (q.calc) tags.push('<span class="q-tag calc">计算</span>');
          if (q.hard) tags.push('<span class="q-tag hard">难题</span>');
          if (q.simple) tags.push('<span class="q-tag simple">简单</span>');
          const qtip = `${sub.name}·${q.name}｜基础 ${q.base} 分` + (q.calc ? '｜计算题：检查重算率 50%' : '') + (q.hard ? '｜难题：专注只 +0.5 压力' : '') + (q.simple ? '｜简单题：紧张只 +0.5 压力' : '') + (adjBeh.length ? `｜邻接 ${adjBeh.length} 个答题行为` : '｜未邻接答题行为');
          cls += ' q-cell';
          inner = `<div class="tile tile-question s-${q.subject}" title="${esc(qtip)}"><span class="q-subject">${sub.icon} ${sub.name}</span><span class="q-name">${q.name}</span><span class="q-base">基础 ${q.base}</span><div class="q-tags">${tags.join('')}</div>${ribbon}</div>`;
        } else {
          inner = `<div class="cell-empty"><span class="slot-mark">·</span></div>`;
        }
      }
      return `<div class="${cls}" ${attrs}${title ? ` title="${esc(title)}"` : ''}>${inner}</div>`;
    }).join('');

    const legend = `<div class="zone-legend"><span><i class="z-course"></i>${isExam ? '题目区' : '课时区'}</span><span><i class="z-habit"></i>${isExam ? '答题位' : '习惯区'}</span><span><i class="z-method"></i>方法区</span></div>`;
    const tip = isExam ? '题目与答题行为随机落位 · 邻接的答题行为影响题目 · 点选查看' : '行为从习惯池随机落进外圈 · 邻接课时生效 · 点选查看';
    return `<div class="board-panel"><div class="board-head">${legend}<div class="board-tip">${tip}</div></div><div class="board" id="board">${cells}</div></div>`;
  }

  // ============ 池子 / 右侧 ============
  function dynamicBehaviorDesc(inst) {
    const def = F.BEHAVIORS[inst.id];
    const t = inst.tier;
    if (inst.id === 'listen') return `每邻接一格课时，该格经验等效 +${(0.3 * t).toFixed(1)}（多格叠加）；心情 -0.5/回合`;
    if (inst.id === 'homework') return `邻接语/数/英课时经验 +${t}/格；无副作用`;
    if (inst.id === 'handup') return `邻接数学课思考 +${t}/格；压力 +0.5/回合`;
    if (inst.id === 'notes') return `每邻接一格课时，该格经验等效 +${(0.25 * t).toFixed(2)}（多格叠加）；脑力 +0.5/回合`;
    if (inst.id === 'morning') return `每邻接一格语文/英语课，该格经验等效 +${(0.2 * t).toFixed(1)}（多格叠加）；心情 -0.3/回合`;
    return def.desc;
  }

  function groupPool(pool) {
    const map = {};
    const order = [];
    for (const c of pool) {
      if (!map[c.id]) { map[c.id] = { id: c.id, count: 0, uids: [] }; order.push(map[c.id]); }
      map[c.id].count += 1;
      map[c.id].uids.push(c.uid);
    }
    return order;
  }

  function renderPoolSection() {
    const isExam = G.phase === 'exam';
    const pool = poolOfState(G);
    const groups = groupPool(pool);
    const landed = (G.behaviorLanding || []).length;
    const removeMode = ui.removeMode;
    const canReroll = !G.settled && !ui.rolling;
    let rerollTitle = '重摇本周落位：课时/玩耍位置、装备替换、行为落位全部重摇（优先消耗本周免费次数）';
    if (G.settled) rerollTitle = '本周已结算';
    const freeTxt = (G.rerollsThisWeek || 0) > 0 ? `本周免费 ×${G.rerollsThisWeek}` : `券 ×${G.consumables.reroll}`;
    const chips = groups.map(gr => {
      const def = poolDefOf(G, gr.id);
      const neg = isNegDef(G, gr.id);
      const pendingReplace = G.pendingPick;
      const canRemove = (removeMode && neg && !G.settled) || (pendingReplace && !G.settled);
      const act = pendingReplace ? 'draw-replace' : 'remove-pick';
      return `<span class="pool-copy ${neg ? 'neg' : 'pos'}${canRemove ? ' removable' : ''}" title="${esc(def.name + '：' + def.desc)}"${canRemove ? ` data-act="${act}" data-uid="${gr.uids[0]}"` : ''}>${def.icon} ${def.name}${gr.count > 1 ? ` ×${gr.count}` : ''}${pendingReplace ? ' <b>换掉</b>' : (removeMode && neg && canRemove ? ' <b>✕</b>' : '')}</span>`;
    }).join('');
    const negCount = pool.filter(c => isNegDef(G, c.id)).length;
    const used = G.usedClearing;
    const hasCuo = (G.equippedMethods || []).includes('cuotiben');
    const stickerBtn = `<button class="mini-btn${removeMode === 'sticker' ? ' active' : ''}" data-act="toggle-remove" data-source="sticker" draggable="false" ${(G.settled || ui.rolling || (G.consumables.sticker || 0) <= 0 || !negCount) ? 'disabled' : ''} title="把池里的一张负向行为永久移除；根治对应负面习惯并转化思考">🩹 订正贴 ×${G.consumables.sticker || 0}</button>`;
    const clearBtn = `<button class="mini-btn${removeMode === 'method' ? ' active' : ''}" data-act="toggle-remove" data-source="method" draggable="false" ${(G.settled || ui.rolling || used || !hasCuo || !negCount) ? 'disabled' : ''} title="错题本：每局/每场 1 次永久移除 1 张负向行为">📕 错题本（${isExam ? '本场' : '本局'} 1 次）</button>`;
    const lockBtn = (!isExam && (G.consumables.lockticket || 0) > 0 && !G.settled && !G.lockTicketActive)
      ? `<button class="mini-btn wide" data-act="use-lockticket" draggable="false">🔒 使用锁定券（本周 1 个玩耍格不被替换）</button>` : '';
    const canDraw = !G.settled && !ui.rolling && !G.pendingPick;
    const drawRow = `<div class="pool-actions-row">
      <button class="mini-btn" data-act="draw" draggable="false" ${canDraw && (G.weeklyDraws || 0) > 0 ? '' : 'disabled'}>🎰 定向抽取（免费剩 ${G.weeklyDraws || 0}）</button>
    </div>`;
    let hint = '';
    if (ui.rolling) hint = '🎰 转盘滚动中…';
    else if (G.pendingPick) hint = '池子已满 12 张：点击池子里任意一张把它替换掉，完成本次抽取。';
    else if (G.settled) hint = '本周已结算。';
    else if (removeMode === 'sticker') hint = '点击池子里带 ✕ 的负向行为，用订正贴永久移除（再点按钮取消）。';
    else if (removeMode === 'method') hint = '点击池子里带 ✕ 的负向行为，用错题本永久移除（再点按钮取消）。';
    else if (!negCount) hint = '池子里已经没有负向行为了。';
    else hint = isExam ? `答题行为每周全部随机落进外圈（最多 ${F.OUTER_SLOTS} 张）；负向可用订正贴 / 错题本永久移除。` : `每周免费定向抽取 1 张行为入池；正向行为邻接课时自动累计点亮习惯；负向行为纠缠会固化负面习惯。`;
    return `<div class="panel">
      <div class="panel-title">${isExam ? '答题池' : '习惯池'} <span class="sub">共 ${pool.length}/${F.OUTER_SLOTS} 张 · 本周落位 ${landed} 张</span></div>
      <div class="pool-copies">${chips}</div>
      ${hasKey('draw') || hasKey('clearing') || hasKey('reroll') ? `<div class="pool-actions">
        ${hasKey('draw') ? drawRow : ''}
        ${hasKey('reroll') ? `<button class="mini-btn wide" data-act="reroll" draggable="false" ${canReroll ? '' : 'disabled'} title="${esc(rerollTitle)}">🎟️ 重摇本周落位（${freeTxt}）</button>` : ''}
        ${hasKey('clearing') ? lockBtn : ''}
        ${hasKey('clearing') ? `<div class="pool-actions-row">${stickerBtn}${clearBtn}</div>` : ''}
      </div>` : ''}
      <div class="side-note">${esc(hasKey('draw') ? hint : '🎰 转盘随机落位：行为由转盘旋转随机落进外圈；定向抽取往池子塞牌、清除负向净化池子。')}</div>
    </div>`;
  }


  function renderKnowledgePanel() {
    const know = F.getKnowledge(G);
    const rows = know.map(k => {
      const s = F.SUBJECTS[k.subject];
      const lvl = F.LEVELS[k.idx];
      const nextTxt = k.nextExp != null ? `${fmt1(k.exp)}/${k.nextExp}` : `${fmt1(k.exp)} 满级`;
      return `<div class="know-row" title="${s.name}：当前 ${k.key} 级（系数 ×${k.coeff.toFixed(2)}），累计经验 ${fmt1(k.exp)}"><span class="know-sub">${s.icon} ${s.name}</span><span class="lvl-badge" style="--lc:${lvl.color}">${k.key}</span><div class="know-bar"><i style="width:${(k.progress * 100).toFixed(0)}%;background:${s.color}"></i></div><span class="know-exp">${nextTxt}</span></div>`;
    }).join('');
    // B24-A1：9 科长列表默认折叠，summary 带紧凑摘要（每科 等级 key）
    const brief = know.map(k => `${F.SUBJECTS[k.subject].name} ${F.LEVELS[k.idx].key}`).join(' / ');
    return `<div class="panel"><details class="panel-fold"><summary>知识等级 <span class="sub">点击展开 9 科</span><br><span style="font-weight:400;color:var(--muted);font-size:11.5px">${brief}</span></summary>${rows}<div class="know-foot">等级系数：F 0.5 / E 0.8 / D 1.0 / C 1.3 / B 1.6 / A 2.0 / S 2.5</div></details></div>`;
  }

  function renderOwnedPanel() {
    const placed = (G.bag && G.bag.placed) || [];
    if (!placed.length && !(G.bagStash || []).length) {
      return `<div class="panel"><div class="panel-title">背包装备 <span class="sub">触出口生效</span></div><div class="empty-note">背包还是空的。打开系统商城买装备（课外书 / 运动器材 / 学习机 / 爱好课…），放进背包触底边出口行生效；每次替换命中 +1 熟练度，攒满觉醒永久爱好。</div></div>`;
    }
    const rows = placed.map(p => {
      const d = F.BAG_EQUIPS[p.id];
      if (!d) return '';
      const ec = F.equipCells(p);
      const live = ec.cells.some(([, cy]) => cy === F.bagSize(G).h - 1);
      const need = d.profNeed || 10;
      const pct = Math.min(100, (p.prof || 0) / need * 100);
      const awakened = d.hobby && G.hobbies.includes(d.hobby);
      return `<div class="owned-row">
        <span class="owned-icon">${d.icon}</span>
        <div class="owned-main">
          <div class="owned-name">${d.name} <span class="prof">${p.prof || 0}/${need}</span>${live ? '<span class="hobby-tag">出口生效</span>' : '<span class="muted" style="font-size:11px">未触出口</span>'}${awakened ? `<span class="hobby-tag">${F.HOBBIES[d.hobby].icon}${F.HOBBIES[d.hobby].name}</span>` : ''}</div>
          <div class="prof-bar"><i style="width:${pct}%"></i></div>
          <div class="owned-sub">${esc(d.desc)}</div>
        </div>
      </div>`;
    }).join('');
    const stashTxt = (G.bagStash || []).length ? `<div class="side-note" style="margin-top:6px">待放置：${(G.bagStash || []).map(id => F.BAG_EQUIPS[id].icon + F.BAG_EQUIPS[id].name).join('、')}（在上方背包面板点空格放置）</div>` : '';
    return `<div class="panel"><div class="panel-title">背包装备 <span class="sub">${placed.length} 件 · 触出口生效</span></div>${rows}${stashTxt}</div>`;
  }

  function renderMethodsPanel() {
    const isExam = G.phase === 'exam';
    const owned = G.methods || [];
    const equipped = G.equippedMethods || [];
    const wornRows = equipped.map(id => {
      const mm = owned.find(x => x.id === id);
      if (!mm) return '';
      const m = F.METHODS[id];
      const used = id === 'cuotiben' && G.usedClearing;
      const stTxt = id === 'cuotiben' ? (used ? (isExam ? '本场已用' : '本局已用') : (isExam ? '本场可用' : '本局可用')) : '生效中';
      return `<div class="method-chip${used ? ' used' : ''}"><span>${m.icon}</span><div style="min-width:0"><span class="mc-name">${m.name} <span class="lv-tag">Lv${mm.lv}</span></span><div>${esc(methodDesc(id, mm.lv, isExam))}</div></div><span class="mc-state">${stTxt}</span></div>`;
    }).join('');
    const offRows = owned.filter(mm => !equipped.includes(mm.id)).map(mm => {
      const m = F.METHODS[mm.id];
      const progTxt = mm.lv < m.maxLv ? `顿悟进度 ${mm.progress || 0}/${F.METHOD_UP_NEED(mm.lv)}` : '满级';
      return `<div class="method-chip off"><span>${m.icon}</span><div style="min-width:0"><span class="mc-name">${m.name} Lv${mm.lv}</span><div>已解锁·未佩戴（盘外小加成生效中）· ${progTxt} · 主菜单/顶栏可佩戴</div></div></div>`;
    }).join('');
    const power = F.methodPower(G);
    return `<div class="panel"><div class="panel-title">学习方法 <span class="sub">佩戴 ${equipped.length}/${G.equipSlots} · 已解锁 ${owned.length}/${F.METHOD_ORDER.length}</span></div>${wornRows || '<div class="empty-note">没有佩戴任何方法（顶栏「🧭 方法」可配置）。</div>'}${offRows}<div class="side-note">四角固定显示佩戴方法；错题本/番茄钟/思维导图按邻接角格生效，其余全局。${power !== 1 ? '🎯 特长生：方法效果 +10% 已计入。' : ''}</div></div>`;
  }


  function renderHabitsPanel() {
    const isExam = G.phase === 'exam';
    const owned = G.habits || [];
    const inc = isExam ? {} : F.computeHabitInteractions(G);
    const gTrack = G.genericTrack || {};
    const rows = F.HABIT_ORDER.map(hid => {
      const h = F.HABITS[hid];
      const on = owned.includes(hid);
      let tag, sub, pct = 0;
      if (on) {
        tag = '<span class="habit-tag on">已点亮</span>';
        sub = isExam ? `期末：${h.examDesc}` : `${h.desc} · 期末 ${h.examDesc}`;
        pct = 100;
      } else if (h.kind === 'behavior') {
        const have = F.habitTrackOf(G, hid);
        pct = Math.round(have / F.HABIT_NEED * 100);
        tag = `<span class="habit-prog">${have}/${F.HABIT_NEED}${inc[hid] ? ` <b>+${inc[hid]}</b>` : ''}</span>`;
        sub = `自动点亮：${h.how}（跨周累计）`;
      } else {
        const t = Math.min(F.HABIT_NEED, gTrack[hid] || 0);
        pct = Math.round(t / F.HABIT_NEED * 100);
        tag = `<span class="habit-prog">${t}/${F.HABIT_NEED}</span>`;
        sub = `通用习惯·自动点亮：${h.desc}；${hid === 'timemanage' ? '每周使用锁定/重摇类操作 +1' : hid === 'review' ? '每周课表含自习课 +1' : '每周体育运动格 +1'}`;
      }
      return `<div class="habit-row${on ? ' on' : ''}" title="${esc(h.name + '：' + (isExam ? h.examDesc : h.desc))}">
        <span class="habit-icon">${h.icon}</span>
        <div class="habit-main"><div class="habit-name">${h.name}${tag}</div><div class="habit-desc">${esc(sub)}</div><div class="habit-bar"><i style="width:${pct}%"></i></div></div>
      </div>`;
    }).join('');
    const negRows = F.NEG_HABIT_ORDER.map(nid => {
      const n = F.NEG_HABITS[nid];
      const on = (G.negativeHabits || []).includes(nid);
      const t = on ? F.HABIT_NEED : Math.min(F.HABIT_NEED, (G.negativeTrack || {})[n.source] || 0);
      const srcDef = F.BEHAVIORS[n.source] || F.PLAY_SYMBOLS[n.source];
      const srcTxt = srcDef ? srcDef.name : (n.source === 'grind' ? '刷题机' : n.source);
      return `<div class="habit-row neg${on ? ' on' : ''}" title="${esc(n.desc)}">
        <span class="habit-icon">${n.icon}</span>
        <div class="habit-main"><div class="habit-name">${n.name}${on ? '<span class="habit-tag neg">已固化</span>' : `<span class="habit-prog">${t}/${F.HABIT_NEED}</span>`}</div><div class="habit-desc">${esc(n.desc)}；来源：${esc(srcTxt)}${n.source === 'grind' ? ' 连续 3 周过半' : ' 邻接课时纠缠'}</div><div class="habit-bar neg"><i style="width:${t / F.HABIT_NEED * 100}%"></i></div></div>
      </div>`;
    }).join('');
    return `<div class="panel"><div class="panel-title">习惯技能 <span class="sub">已点亮 ${owned.filter(x=>F.HABITS[x]).length} · 跨周跨学段永久</span></div>
      <div class="side-note" style="margin-bottom:7px">正向行为邻接有效课时自动累计（单周每行为最多 +${F.HABIT_ROUND_CAP}），满 ${F.HABIT_NEED} 点<b>自动点亮</b>，不再弹窗。负向行为纠缠课时会固化负面习惯（订正贴 / 错题本可根治并转化思考）。</div>
      ${rows}${negRows}</div>`;
  }


  function renderHobbiesPanel() {
    const hobbyHtml = F.HOBBY_ORDER.map(h => {
      const hb = F.HOBBIES[h];
      const on = G.hobbies.includes(h);
      return `<span class="hobby-chip${on ? ' on' : ''}" title="${esc(hb.name + '：' + hb.desc)}">${hb.icon} ${hb.name}${on ? '' : ' ·未觉醒'}</span>`;
    }).join('');
    const pers = F.getPersonalities(G);
    const persHtml = F.PERSONALITIES.map(p => {
      const on = pers.some(x => x.id === p.id);
      const [a, b] = p.combo;
      return `<div class="persona-row${on ? ' on' : ''}" title="${esc(p.desc)}"><span class="per-icon">${p.icon}</span><div class="per-main"><div class="per-name">${p.name}${on ? '<span class="per-on">已觉醒</span>' : ''}<span class="per-combo">${F.HOBBIES[a].icon}${F.HOBBIES[a].name} + ${F.HOBBIES[b].icon}${F.HOBBIES[b].name}</span></div><div class="per-desc">${esc(p.desc)}</div></div></div>`;
    }).join('');
    return `<div class="panel"><div class="panel-title">爱好 & 性格 <span class="sub">永久保留 · 跨局继承</span></div><div class="chip-wrap">${hobbyHtml}</div><div class="side-note">觉醒途径：背包装备（课外书→阅读 / 运动器材→运动 / 学习机→刷题 / 爱好课→有爱好）触出口替换玩耍格，熟练度攒满即觉醒，跨学段永久。</div><div class="persona-title">性格组合 <span>${pers.length}/${F.PERSONALITIES.length} 觉醒 · 任意两个爱好</span></div><div class="persona-list">${persHtml}</div></div>`;
  }

  function renderPoolPanel() {
    const isExam = G.phase === 'exam';
    const list = isExam ? F.ANSWER_POOL : F.BEHAVIOR_POOL;
    const chips = list.map(b => {
      const neg = isExam ? b.kind === 'negative' : !b.positive;
      return `<span class="pool-chip ${neg ? 'neg' : 'pos'}" title="${esc(b.name + '：' + b.desc)}">${b.icon} ${b.name}</span>`;
    }).join('');
    const note = isExam
      ? '每周免费定向抽取 1 张答题行为入池（审题/检查/专注权重更高），花 20 积分可再抽；池子最多 12 张，满了要点一张替换。'
      : `每周免费定向抽取 1 张行为入池（正向权重更高，心情<30 或叛逆期时正向权重减半），花 ${F.DRAW_PRICE} 积分可再抽；池子最多 12 张，满了要点一张替换。`;
    const mChips = F.METHOD_ORDER.map(id => {
      const m = F.METHODS[id];
      const cond = F.METHOD_UNLOCK[id];
      const how = cond ? esc(cond.desc) : '初始解锁';
      return `<div class="codex-method"><span class="cm-icon">${m.icon}</span><div><b>${m.name}</b><span class="cm-lv">解锁：${how}</span><div>佩戴日常：${esc(m.dailyDesc(1))}（升级递增）</div><div>佩戴考试：${esc(m.examDesc(1))}（升级递增）</div></div></div>`;
    }).join('');
    const hCodex = F.HABIT_ORDER.map(hid => {
      const h = F.HABITS[hid];
      return `<div class="codex-method"><span class="cm-icon">${h.icon}</span><div><b>${h.name}</b><span class="cm-lv">${h.kind === 'behavior' ? '交互满 4 自动点亮' : '通用条件自动点亮'}</span><div>日常：${esc(h.desc)}</div><div>考试：${esc(h.examDesc)}</div></div></div>`;
    }).join('');
    const negCodex = F.NEG_HABIT_ORDER.map(nid => {
      const n = F.NEG_HABITS[nid];
      const srcDef = F.BEHAVIORS[n.source] || F.PLAY_SYMBOLS[n.source];
      const srcName = srcDef ? srcDef.name : (n.source === 'grind' ? '刷题机' : n.source);
      return `<div class="codex-method"><span class="cm-icon">${n.icon}</span><div><b>${n.name}</b><span class="cm-lv">${esc(srcName)}${n.source === 'grind' ? ' 连续 3 周过半固化' : ' 纠缠课时 ×4 固化'}</span><div>${esc(n.desc)}</div><div>根治：${n.source === 'grind' ? '连续 3 周早睡自愈 → 思考 +2' : '订正贴 / 错题本移除来源行为 → 转化思考 +2'}</div></div></div>`;
    }).join('');
    return `<details class="panel pool-details"><summary class="panel-title" style="margin-bottom:0;cursor:pointer">${isExam ? '答题行为图鉴' : '行为图鉴'} <span class="sub">${list.length} 种 · 点击展开</span></summary><div class="chip-wrap" style="margin-top:9px">${chips}</div><div class="side-note">${note}</div><div class="codex-sub">学习方法图鉴 · 组合解锁 + 佩戴（最多佩戴 ${4} 个）</div>${mChips}<div class="codex-sub">习惯图鉴 · 自动点亮（跨学段永久）</div>${hCodex}<div class="codex-sub">负面习惯图鉴 · 固化 debuff（可根治）</div>${negCodex}</details>`;
  }

  function renderExamModPanel() {
    const st = G.stats;
    const es = F.examStat(G);
    const sm = es.sm;
    const statMod = es.statMod;
    const thinkMult = 1 + G.thinking / 100;
    const pers = F.getPersonalities(G);
    const methodRows = F.SUBJECT_IDS.map(s => {
      const em = F.examMethod(G, s);
      if (em.mult === 1) return '';
      return `<div class="exam-mod-row"><span>${F.SUBJECTS[s].icon} ${F.SUBJECTS[s].name}题方法</span><b>${esc(em.notes.map(n => n.replace(/^\S+?(?=[\u4e00-\u9fa5])/, '')).join(' '))} ×${em.mult.toFixed(2)}</b></div>`;
    }).join('');
    return `<div class="panel"><div class="panel-title">本回合得分修正 <span class="sub">属性 × 思考 × 方法</span></div>
      <div class="exam-mod-row"><span>脑力 ${fmt1(st.brain)} / 50</span><b>×${sm.brain.toFixed(2)}</b></div>
      <div class="exam-mod-row"><span>心情 ${fmt1(st.mood)}（≥70 ×1.2 / &lt;30 ×0.8）</span><b>×${sm.mood.toFixed(2)}</b></div>
      <div class="exam-mod-row"><span>压力 ${fmt1(st.stress)}（&gt;70 ×0.7）</span><b>×${sm.stress.toFixed(2)}</b></div>
      <div class="exam-mod-row"><span>体力 ${fmt1(st.stamina)}（&lt;30 ×0.8）</span><b>×${sm.stamina.toFixed(2)}</b></div>
      <div class="exam-mod-total"><span>属性修正${es.bal !== 1 ? '（含均衡发展 +5%）' : ''}</span><b>×${statMod.toFixed(2)}</b></div>
      <div class="exam-mod-row" style="margin-top:5px"><span>思考能力 ${fmt1(G.thinking)}</span><b>思考 ×${thinkMult.toFixed(2)}</b></div>
      ${methodRows || '<div class="side-note">当前方法对题目没有乘数加成（错题本只提供移除次数）。</div>'}
      ${(G.habits || []).length ? `<div class="side-note">🌱 习惯加成：语文 ×${F.examHabit(G, 'chinese').mult.toFixed(3)} · 数学 ×${F.examHabit(G, 'math').mult.toFixed(3)} · 英语 ×${F.examHabit(G, 'english').mult.toFixed(3)}</div>` : ''}
      ${pers.length ? `<div class="side-note">🎭 性格：${esc(pers.map(p => p.icon + p.name).join('、'))}</div>` : ''}
      <div class="side-note">属性取本回合开始时的快照；专注/紧张的压力与审题/检查的体力消耗在本回合结算后生效。</div>
    </div>`;
  }

  // ============ 操作栏 / 日志 ============
  // V11 R11-5 渐进解锁：底栏系统入口按学段显隐（老玩家 runs>=1 || uiPro 全量）
  function hasKey(k) {
    if ((meta.runs || 0) >= 1 || meta.uiPro) return true;
    const sid = G ? G.stageId : 'junior_y1';
    if (sid === 'junior_y1') return false;
    if (sid === 'junior_y23') return ['draw', 'clearing', 'reroll'].includes(k);
    if (sid === 'senior_y1' || sid === 'senior_y2') return ['draw', 'clearing', 'reroll', 'shop', 'bag', 'methods'].includes(k);
    return true; // senior_y3 全量
  }
  function renderActionBar() {
    let label, disabled = false, hint = '';
    const negLock = !!(G && !G.settled && !ui.rolling && F.hasUnplacedNegative(G));
    if (ui.rolling) {
      label = '转盘滚动中…'; disabled = true; hint = '格子正在滚动落位，稍等一下…';
    } else if (!G.settled) {
      label = '结算本周';
      disabled = negLock;
      hint = negLock
        ? '⚠ 负向行为必须全部落位后才能结算（B27 后由转盘自动落位）。'
        : G.phase === 'daily'
          ? '落位已定：可先抽取行为 / 重摇 / 订正贴 / 错题本 / 背包调整，或直接结算。'
          : '落位已定：邻接题目的答题行为会在结算时生效；可先重摇 / 订正贴调整。';
    } else {
      if (G.phase === 'daily') {
        label = '下一周 →';
        // V11 R11-6：结算周提示（积分学段末清零前花掉）+ 周薪预告
        hint = G.round % F.SHOP_EVERY === 0 ? '本周已结算。推荐打开系统商城采购，然后继续。' : (G.round % 4 === 3 ? '结算周提示：下一周结算后发放阶段周薪 +20 积分；学段末积分将清零，先花掉！' : '本周已结算，小剧场与日志在下方。');
      } else {
        const finished = G.round >= G.maxRound || (G.exam && G.exam.finished);
        label = finished ? '查看录取结果 →' : '下一周 →';
        hint = finished ? '考试结束，点击查看总分与录取档。' : '本周得分已结算，可查看下方得分明细。';
      }
    }
    const shopBtn = (G.phase !== 'result' && hasKey('shop')) ? `<button class="btn secondary" data-act="open-shop">🏪 系统商城</button>` : ''; // V11 R11-5
    const heatBtn = `<button class="btn ghost" data-act="toggle-heatmap">🗺 热图：${ui.heatmap ? '开' : '关'}</button>`;
    const negNote = negLock ? '<div class="side-note">⚠ 负向行为必须全部落位后才能结算</div>' : '';
    return `<div class="action-bar"><div class="action-hint">${hint}</div><div class="action-btns">${shopBtn}${heatBtn}<button class="btn primary big" data-act="primary" ${disabled ? 'disabled' : ''}>${label}</button></div>${negNote}</div>`;
  }


  function renderLogPanel() {
    const stg = F.STAGE_CONFIG[G.stageId] || F.STAGE;
    const entries = G.sessionLog || [];
    let body;
    if (!entries.length) body = '<div class="log-empty">本局日志会出现在这里：课表产出、装备替换、行为邻接、考试得分明细都会逐条列出。</div>';
    else {
      // B24-A2：事件/任务/习惯/得失类行前置，课程明细（info/course/stat 等）靠后；同权重保持原顺序（稳定排序）
      body = entries.map(en => {
        const toneW = { event: 0, boss: 0, gain: 1, bad: 1, hobby: 2, quest: 2, warn: 2 };
        const lines = (en.lines || []).slice().sort((a, b) => (toneW[a.tone] ?? 9) - (toneW[b.tone] ?? 9));
        return `<div class="log-entry"><div class="log-title">${esc(en.title)}</div>${lines.map(l => `<div class="log-line ${l.tone || 'info'}">${esc(l.text)}</div>`).join('')}</div>`;
      }).join('');
    }
    return `<section class="log-panel"><div class="log-head"><span>每周结算日志</span><span class="log-sub">${G.phase === 'daily' ? `${(F.STAGE_CONFIG[G.stageId] || {}).short || ''} · ${(stg.units[G.unitIndex || 0] || {}).label || '日常'}` : (stg.units[G.unitIndex || 0] || {}).label || '考试'} · 共 ${entries.length} 条</span></div><div class="log-list" id="log-list">${body}</div></section>`;
  }

  // ============ 背包面板（0.6） ============
  function renderBagPanel() {
    const size = F.bagSize(G);
    const placedMap = {};
    for (const p of G.bag.placed) for (const [cx, cy] of F.equipCells(p).cells) placedMap[cx + ',' + cy] = p;
    const cellEls = [];
    const h = size.h, w = size.w;
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
      const p = placedMap[x + ',' + y];
      const outlet = y === h - 1;
      if (p && p.x === x && p.y === y) {
        const d = F.BAG_EQUIPS[p.id];
        const ec = F.equipCells(p);
        const live = ec.cells.some(([, cy]) => cy === h - 1);
        cellEls.push(`<div class="bag-equip${live ? ' live' : ' dead'}" style="grid-column:${x + 1}/span ${ec.w};grid-row:${y + 1}/span ${ec.h}" title="${esc(d.name)}：${esc(d.desc)}${live ? '' : '（未触出口·未生效）'}"><span class="bag-icon">${d.icon}</span><b>${d.name}</b><span class="bag-prof">${p.prof || 0}</span><span class="bag-rot" data-act="bag-rotate" data-pid="${p.id}" title="旋转">⟳</span><span class="bag-rm" data-act="bag-remove" data-pid="${p.id}" title="取回到待放置区">✕</span></div>`);
      } else if (!p) {
        const placing = ui.bagPlacing;
        cellEls.push(`<div class="bag-cell${outlet ? ' outlet' : ''}${placing ? ' placing' : ''}" ${placing ? `data-act="bag-place" data-x="${x}" data-y="${y}" title="点击放置 ${F.BAG_EQUIPS[placing].name}"` : ''}></div>`);
      }
    }
    const stash = (G.bagStash || []).length ? `<div class="bag-stash">${(G.bagStash || []).map(id => `<span class="bag-stash-item${ui.bagPlacing === id ? ' active' : ''}" data-act="bag-stash-pick" data-id="${id}">${F.BAG_EQUIPS[id].icon} ${F.BAG_EQUIPS[id].name}（${ui.bagPlacing === id ? '点击空格放置' : '待放置·点我'}）</span>`).join('')}</div>` : '';
    const outletHint = `<div class="side-note" style="margin-top:6px">底边（绿色）= 出口行：装备任意格触底才生效。⟳ 旋转，✕ 取回。</div>`;
    if (!hasKey('bag')) return `<div class="panel bag-panel"><div class="panel-title">🎒 背包</div><div class="side-note">🔒 背包系统高一章解锁（完成初一/初二三后开放）。</div></div>`; // V11 R11-5
    return `<div class="panel bag-panel"><div class="panel-title">🎒 背包 <span class="sub">Lv${G.bag.level} · ${w}×${h}${(G.bagStash || []).length ? ` · 待放置 ${G.bagStash.length}` : ''}</span></div>
      <div class="bag-grid" style="grid-template-columns:repeat(${w},1fr);grid-template-rows:repeat(${h},1fr)">${cellEls.join('')}</div>
      ${stash}${outletHint}</div>`;
  }

  // ============ 课堂小剧场（0.6） ============
  let stageTimers = [];
  function stopStage() { stageTimers.forEach(t => clearTimeout(t)); stageTimers = []; }
  function stageMark(v, neg) { if (neg) return '💢'; if (v >= 3) return '💥'; if (v >= 2) return '‼️'; if (v >= 1) return '❗'; return ''; }
  function playStage(lines) {
    const stage = document.getElementById('stage');
    if (!stage) return;
    stopStage();
    const body = stage.querySelector('.stage-body');
    if (!body) return;
    body.innerHTML = '';
    const list = (lines || []).filter(l => l && l.type && l.type !== 'info');
    const capped = list.slice(0, 14);
    capped.forEach((l, i) => {
      stageTimers.push(setTimeout(() => {
        if (!document.getElementById('stage')) return;
        const neg = l.tone === 'bad';
        const v = Math.abs(Number(l.value) || 0);
        const x = l.cellIdx != null ? (l.cellIdx % 5) * 18 + 4 + Math.random() * 4 : (i % 14) * 6.6 + 3;
        const a = document.createElement('div');
        a.className = 'actor';
        a.style.left = x + '%';
        let icon = '🧑‍🎓', sub = '';
        if (l.type === 'course') { icon = ({ chinese: '📖', math: '🔢', english: '🔤', pe: '⚽', self: '📝' })[l.subject] || '🏫'; if (v) sub = `+${v.toFixed(1)}`; }
        else if (l.type === 'behavior') { icon = neg ? '😿' : '🧑‍🏫'; sub = (l.text || '').replace(/^\S+?\s/, '').slice(0, 16); }
        else if (l.type === 'method') { icon = '🧭'; }
        else if (l.type === 'replace') { icon = '🔄'; }
        else if (l.type === 'negative') { icon = '💢'; }
        else if (l.type === 'habit') { icon = '🌱'; }
        else if (l.type === 'stat') { icon = '📊'; }
        else if (l.type === 'event') { icon = '🎪'; }
        else if (l.type === 'prep') { icon = '🎒'; }
        a.innerHTML = `<span class="actor-sub">${esc(sub)}</span>${icon}`;
        body.appendChild(a);
        const mk = stageMark(v, neg);
        if (mk) {
          const m = document.createElement('span');
          m.className = 'stage-mark'; m.textContent = mk;
          m.style.left = `calc(${x}% + 14px)`; m.style.bottom = '26px';
          body.appendChild(m);
          stageTimers.push(setTimeout(() => m.remove(), 1400));
        }
        const fl = document.createElement('span');
        fl.className = 'stage-float';
        fl.textContent = (neg ? '-' : '+') + (v ? v.toFixed(1) : (l.type === 'prep' ? '1🎒' : '…'));
        fl.style.left = x + '%'; fl.style.bottom = '44px';
        if (neg) fl.style.color = '#b3403a';
        body.appendChild(fl);
        stageTimers.push(setTimeout(() => fl.remove(), 1100));
      }, i * 220));
    });
    const ev = (lines || []).find(l => l.type === 'event');
    const hb = (lines || []).find(l => l.type === 'habit');
    const headTxt = ev ? ev.text : (hb ? hb.text : '');
    if (headTxt) {
      const b = document.createElement('div');
      b.className = 'stage-banner' + (ev && ev.tone === 'bad' ? ' bad' : '');
      b.textContent = headTxt.slice(0, 44);
      body.appendChild(b);
      stageTimers.push(setTimeout(() => b.remove(), 2800));
    }
  }
  function renderStageShell() {
    const counts = {};
    for (const c of (G.weekCourses || [])) counts[c] = (counts[c] || 0) + 1;
    const sched = Object.keys(counts).map(k => `${F.COURSES[k].name}×${counts[k]}`).join(' ');
    return `<div class="stage" id="stage" data-act="stage-skip"><div class="stage-head"><span>${G.phase === 'daily' ? `🗓️ ${sched || '本周课表'}` : '📝 期末作答'}</span><span>${G.weekEvent ? `${G.weekEvent.icon} ${esc(G.weekEvent.name)}` : ''}</span></div><div class="stage-body"></div><div class="stage-tip">点击跳过</div></div>`;
  }

  // ============ 游戏主界面 ============
  function renderGame() {
    const isExam = G.phase === 'exam';
    return `${renderStatsBar()}
      <div class="game-grid">
        <aside class="sidebar left">${isExam ? renderExamLeft() : renderDailyLeft()}${renderKnowledgePanel()}</aside>
        <section class="board-col">${renderBoard()}${renderSwapRow()}${renderStageShell()}${renderActionBar()}${renderLogPanel()}</section>
        <aside class="sidebar right">
          ${isExam ? '' : renderBagPanel()}
          ${renderPoolSection()}
          <div class="panel"><div class="panel-title">格子详情 <span class="sub">点选查看效果与邻接</span></div><div class="preview-box" id="preview-box"></div></div>
          ${renderMethodsPanel()}
          ${renderHabitsPanel()}
          ${isExam ? `${renderExamModPanel()}${renderPoolPanel()}` : `${renderOwnedPanel()}${renderHobbiesPanel()}${renderPoolPanel()}`}
        </aside>
      </div>`;
  }

  // ============ 悬停查看 ============
  function clearPreviewHighlights() {
    document.querySelectorAll('#board .cell.adj, #board .cell.hover-src').forEach(el => el.classList.remove('adj', 'hover-src'));
  }
  function updatePreviewDefault() {
    const box = document.getElementById('preview-box');
    if (!box || !G) return;
    clearPreviewHighlights();
    if (ui.rolling) {
      box.innerHTML = `<div class="preview-title">🎰 转盘滚动中…</div><div class="preview-hint">课只出现固定的次数（6 格当前课时 + 3 格玩耍），行为从${G.phase === 'exam' ? '答题池' : '习惯池'}随机落进外圈。</div>`;
      return;
    }
    if (G.settled) {
      box.innerHTML = `<div class="preview-title">本回合已结算</div><div class="preview-hint">${G.awaitingHabitOffer ? '习惯养成三选一待选择：可养成 1 个整局长效的习惯，或跳过。' : '点击下方主按钮继续。'}${G.phase === 'daily' ? (G.awaitingHabitOffer ? '' : '结算后进入三选一；回合末盘面会重新滚动。') : '下一回合会重新滚动题目和答题行为。'}</div>`;
      return;
    }
    if (G.phase === 'daily') {
      box.innerHTML = `<div class="preview-title">点选格子查看邻接</div><div class="preview-hint">课时格显示邻接的行为和本格产出；行为格显示它影响了哪些课时。外圈 12 格落的是你的习惯池（最多 12 张），位置每回合随机滚动。</div>`;
    } else {
      box.innerHTML = `<div class="preview-title">点选题目查看预计得分</div><div class="preview-hint">题目格显示邻接的答题行为与预计得分（检查按期望折算）；外圈答题行为显示它影响了哪几道题。</div>`;
    }
  }
  function updatePreviewForCell(cellIdx) {
    const box = document.getElementById('preview-box');
    if (!box || !G) return;
    clearPreviewHighlights();
    if (ui.rolling || G.settled) { updatePreviewDefault(); return; }
    const info = G.phase === 'exam' ? F.inspectExamCell(G, cellIdx) : F.inspectDailyCell(G, cellIdx);
    if (!info) { updatePreviewDefault(); return; }
    const src = document.querySelector(`#board .cell[data-cell="${cellIdx}"]`);
    if (src) src.classList.add('hover-src');
    for (const n of (info.adj || [])) { const el = document.querySelector(`#board .cell[data-cell="${n}"]`); if (el) el.classList.add('adj'); }
    let html = `<div class="preview-title">${esc(info.title)}</div>`;
    if (info.kind === 'question' && info.preview) {
      const pv = info.preview, sub = F.SUBJECTS[info.subject];
      html += `<div class="preview-adj">预计得分 <b style="font-size:15px;color:${sub.color}">${pv.expected.toFixed(1)}</b> 分${pv.notes.length ? ` · 邻接 ${pv.notes.join(' ')} → ×${pv.behMult.toFixed(2)}` : ' · 未邻接答题行为'}</div>`;
      html += `<div class="preview-hint">${esc(info.text)}</div>`;
      html += `<div class="preview-hint">等级 ×${pv.kCoeff.toFixed(2)} · 思考 ×${pv.thinkingMult.toFixed(2)} · 属性 ×${pv.statMod.toFixed(2)}${pv.methodMult !== 1 ? ` · 方法 ${pv.methodNotes.join(' ')} ×${pv.methodMult.toFixed(2)}` : ''}${pv.habitMult !== 1 ? ` · 习惯 ${pv.habitNotes.join(' ')} ×${pv.habitMult.toFixed(3)}` : ''}${pv.raw > pv.remaining + 0.05 ? ` · 本科剩余 ${fmt1(pv.remaining)}，超出封顶` : ''}</div>`;
    } else {
      html += `<div class="preview-adj ${info.tone || 'info'}">${esc(info.text)}</div>`;
      if (info.kind === 'behavior' || info.kind === 'method') html += `<div class="preview-hint">高亮的是它影响的${G.phase === 'exam' ? '题目' : '中央格'}（${(info.adj || []).length} 格）。</div>`;
      else if (info.kind === 'course' || info.kind === 'play') html += `<div class="preview-hint">高亮的是邻接的行为（${(info.adj || []).length} 张）。</div>`;
    }
    box.innerHTML = html;
  }

  // ============ 结算页 ============
  // ============ V9 序章（story.json 三幕，可跳过） ============
  function renderPrologue() {
    const acts = F.STORY.prologue;
    const act = acts[Math.min(ui.storyAct || 0, acts.length - 1)];
    const isLast = (ui.storyAct || 0) >= acts.length - 1;
    const beat = act.beats[Math.min(ui.storyBeat || 0, act.beats.length - 1)];
    const isLastBeat = (ui.storyBeat || 0) >= act.beats.length - 1;
    const artMap = {
      office: '🏢', msg: '💬', dark: '🌑', judge: '⚖️', book: '📜', brush: '🖌️',
      bind: '🔗', sys: '🤖', grade: '📉', room: '🛏️', clock: '⏰', calendar: '📅'
    };
    const beatsHtml = act.beats.map((b, i) => {
      const shown = i <= (ui.storyBeat || 0);
      const clockLed = b.art === 'clock' ? '<div class="led-clock">2001-09-03 06:58</div>' : '';
      return `<div class="story-beat ${shown ? 'shown' : ''}"><span class="story-art">${artMap[b.art] || '✨'}</span><p>${esc(b.text)}</p>${clockLed}</div>`;
    }).join('');
    return `<div class="prologue-wrap">
      <div class="prologue-card">
        <div class="prologue-head"><span class="prologue-icon">${act.icon}</span>
          <div><div class="prologue-title">${esc(act.title)}</div><div class="prologue-scene">${esc(act.scene)}</div></div>
        </div>
        <div class="prologue-beats">${beatsHtml}</div>
        <div class="prologue-actions">
          ${isLast && isLastBeat
            ? '<button class="btn primary big" data-act="story-advance">醒来 · 开启新人生 →</button>'
            : '<button class="btn primary big" data-act="story-advance">继续 ▸</button>'}
          <button class="btn ghost" data-act="story-skip">跳过序章 ≫</button>
        </div>
        <div class="prologue-dots">${acts.map((a, i) => `<span class="dot ${i === (ui.storyAct || 0) ? 'on' : (i < (ui.storyAct || 0) ? 'done' : '')}"></span>`).join('')}</div>
      </div>
    </div>`;
  }
  function storyAdvance() {
    const acts = F.STORY.prologue;
    const actIdx = ui.storyAct || 0;
    const act = acts[actIdx];
    if ((ui.storyBeat || 0) < act.beats.length - 1) {
      ui.storyBeat = (ui.storyBeat || 0) + 1;
    } else if (actIdx < acts.length - 1) {
      ui.storyAct = actIdx + 1;
      ui.storyBeat = 0;
    } else {
      finishStory();
      return;
    }
    render();
  }
  function finishStory() {
    meta.storySeen = true;
    saveMeta();
    const r = F.beginLife(G, Math.random);
    if (!r.ok) { toast(r.error, 'error'); return; }
    G.phase = 'daily';
    handleEvents(r.events);
    saveRun();
    render();
  }

  // ============ V9 高中选科（§8.3） ============
  const SUBJ_NAMES = { physics: '物理', history: '历史', chemistry: '化学', politics: '政治', biology: '生物', geography: '地理' };
  const SUBJ_ICONS = { physics: '🧲', history: '🏛️', chemistry: '⚗️', politics: '⚖️', biology: '🧬', geography: '🗺️' };
  function renderTrackPicker() {
    const stg = F.STAGE_CONFIG[G.stageId] || F.STAGE;
    const isAdjust = (G.track || []).length > 0;
    const cur = ui.trackSel || [];
    const first = cur.filter(s => s === 'physics' || s === 'history');
    const grp1 = ['physics', 'history'].map(s => {
      const on = cur.includes(s);
      return `<button class="track-btn grp1 ${on ? 'on' : ''}" data-act="track-toggle" data-id="${s}">${SUBJ_ICONS[s]} ${SUBJ_NAMES[s]}${on ? ' ✓' : ''}</button>`;
    }).join('');
    const grp2 = ['chemistry', 'politics', 'biology', 'geography'].map(s => {
      const on = cur.includes(s);
      const dis = !on && cur.length >= 3;
      return `<button class="track-btn ${on ? 'on' : ''}" data-act="track-toggle" data-id="${s}" ${dis ? 'disabled' : ''}>${SUBJ_ICONS[s]} ${SUBJ_NAMES[s]}${on ? ' ✓' : ''}</button>`;
    }).join('');
    const valid = cur.length === 3 && !(cur.includes('physics') && cur.includes('history'));
    return `<div class="track-wrap"><div class="track-card">
      <h1>${isAdjust ? '调整选科（本学段 1 次机会 · 20 积分）' : '高二选科'}</h1>
      <p class="track-sub">3+1+2：物理/历史选 1 门，再从其余 4 门中选 2 门。选科科目课时刷新与考题权重 +30%，未选科 -30%，高考考语数英 + 选科 3 门。</p>
      <div class="track-grp"><div class="track-grp-title">首选（1 门）</div><div class="track-btns">${grp1}</div></div>
      <div class="track-grp"><div class="track-grp-title">再选（2 门）</div><div class="track-btns">${grp2}</div></div>
      <div class="track-preview">当前组合（${cur.length}/3）：<b>${cur.map(s => SUBJ_NAMES[s]).join(' + ') || '未选'}</b>${valid ? ' ✓ 可确认' : ''}</div>
      ${valid ? `<div class="track-preview">高考科目：语文 + 数学 + 英语 + ${cur.map(s => SUBJ_NAMES[s]).join(' + ')}</div>` : ''}
      <div class="track-actions">
        <button class="btn primary big" data-act="track-confirm" ${valid ? '' : 'disabled'}>确认选科 →</button>
        ${isAdjust ? '<button class="btn ghost" data-act="track-cancel">返回</button>' : ''}
      </div>
      <div class="prologue-dots" style="margin-top:12px"><span class="dot on"></span><span class="dot"></span><span class="dot"></span></div>
    </div></div>`;
  }

  // ============ R7 epilogue 尾声幕（结局确认 → 判官合卷 → 下一世预告；纯表现层，零 rng） ============
  let epilogueTimers = [];
  function epilogueBeats() {
    const e = meta.lastEnding;
    const eps = e && e.epilogue;
    const beats = (eps && Array.isArray(eps.beats)) ? eps.beats : [];
    if (!beats.length) return [];
    const hist = meta.endings || [];
    // 下一世代号：finalize 时 newLifeReset 已把 meta.life 推进到下一世，endings 末条 life = 当前世序
    const curLife = hist.length ? hist[hist.length - 1].life : (meta.life || 1);
    const n = curLife + 1;
    const out = beats.map(b => String(b).replace(/%d/g, String(n)));
    // V12 R12-4 双声部：第 5 拍「现世回响」——前世世界因你而变的一句（结局 id 定制，零 rng）
    const ECHO = {
      ordinary: '前世的工位改成了绿植位。你的猫继承了你的加班日程。',
      relapse: '前世的课桌上多了一本没写完的日记。 nobody 再翻开它，包括你。',
      judge: '判官的 KPI 报表上，你的名字被单独钉了一行——「最难缠的魂魄」。',
      perfect: '前世的母校把你做成了光荣榜。没人知道你重开过一次。',
      intl: '前世的航班延误广播换成了你听不懂的语言。世界很大，你终于不赶时间。',
      specialty: '前世的画室招新海报上写着你放弃的专业。有人在替你热爱它。',
      comeback: '前世的班主任退休了。最后一节课她讲了你的故事，删掉了成绩那一页。',
      balanced: '前世的台灯还亮着，照着空椅子。新主人准时下班。',
      zhuanke: '前世的专科院校多了一行招生语：「在这里，活着不是 exception。」',
      burnoutTop: '前世的工位空了出来，新来的年轻人坐了上去。屏幕的光，一模一样。',
      layoff: '前世那家大厂换了一批工牌。裁员邮件的模板，一字未改。',
      smallJoy: '前世的公园长椅上，有人替你喂了流浪猫。你终于活成了能喂猫的人。'
    };
    out.push((ECHO[e.id] || '前世的世界悄悄变了一点。') + ' 【第 ' + n + ' 世 · 现世回响】');
    return out;
  }
  // 本世三件高光回放（渲染层从 ending 已有字段拼，零 rng、零新增数据依赖）
  function epilogueHighlights() {
    const e = meta.lastEnding;
    if (!e) return '';
    const hl = [];
    if (e.uniName && e.uniName !== '—') hl.push('录取 ' + e.uniName);
    if (Array.isArray(e.track) && e.track.length) hl.push('选科 ' + e.track.map(s => SUBJ_NAMES[s]).join('+'));
    const top = (e.knowledge || []).filter(k => k.exp > 0).sort((a, b) => b.idx - a.idx)[0];
    if (top && F.SUBJECTS[top.subject]) hl.push(F.SUBJECTS[top.subject].name + ' ' + F.LEVELS[top.idx].key);
    return hl.length ? '本世 · ' + hl.join(' · ') : '';
  }
  function epilogueLayerEl() {
    let el = document.getElementById('epilogue-layer');
    if (!el) {
      el = document.createElement('div');
      el.id = 'epilogue-layer';
      el.className = 'epilogue-layer';
      el.dataset.act = 'epilogue-tap';
      el.innerHTML = '<div class="epilogue-hl"></div><div class="epilogue-beat"></div><div class="epilogue-tip">点击快进 · Esc 跳过</div><button class="epilogue-skip" data-act="epilogue-skip">跳过 »</button>';
      document.body.appendChild(el);
    }
    return el;
  }
  function clearEpTimers() { for (const t of epilogueTimers) clearTimeout(t); epilogueTimers = []; }
  function showEpBeat(i, fast) {
    const beats = epilogueBeats();
    ui.epilogue.beatIdx = i;
    const lbl = epilogueLayerEl().querySelector('.epilogue-beat');
    lbl.classList.remove('in');
    lbl.textContent = beats[i] || '';
    epilogueTimers.push(setTimeout(() => lbl.classList.add('in'), 30)); // 淡入 600ms（CSS transition）
    const wait = (fast ? 200 : 600) + (fast ? 450 : 1400);
    epilogueTimers.push(setTimeout(() => {
      if (i + 1 < beats.length) showEpBeat(i + 1, fast);
      else epilogueTimers.push(setTimeout(finishEpilogue, 800)); // 末拍后 800ms 淡出
    }, wait));
  }
  function startEpilogue() {
    const beats = epilogueBeats();
    if (!beats.length) { showKeepPicker(); return; } // 老档无 epilogue 数据：直通选择
    ui.epilogue = { shown: true, beatIdx: 0 };
    clearEpTimers();
    const el = epilogueLayerEl();
    el.querySelector('.epilogue-hl').textContent = epilogueHighlights();
    el.classList.add('on');
    showEpBeat(0, false);
  }
  function epilogueTap() {
    if (!ui.epilogue.shown) return;
    const beats = epilogueBeats();
    clearEpTimers();
    if (ui.epilogue.beatIdx >= beats.length - 1) finishEpilogue();
    else showEpBeat(beats.length - 1, true); // 快速过：直接跳到末拍
  }
  function finishEpilogue() {
    if (!ui.epilogue.shown) return;
    clearEpTimers();
    epilogueLayerEl().classList.remove('on');
    ui.epilogue = { shown: false, beatIdx: 0 };
    epilogueTimers.push(setTimeout(showKeepPicker, 420)); // 层 0.4s 淡出后弹「带什么回下一世」
  }

  // ============ V11 R10-2 「带什么回下一世」（epilogue 后；3 科选 1 免修 ×0.6，其余 ×0.3；零 rng） ============
  function showKeepPicker() {
    const cands = F.knowledgeKeepCandidates(meta);
    let el = document.getElementById('keep-layer');
    if (!el) {
      el = document.createElement('div');
      el.id = 'keep-layer';
      el.className = 'epilogue-layer on keep-layer';
      document.body.appendChild(el);
    }
    const btns = cands.map(c =>
      `<button class="epilogue-skip keep-btn" data-act="keep-pick" data-id="${c.s}">${SUBJ_NAMES[c.s]} · 当前 ${F.LEVELS[F.levelOfExp(c.e)].key} 级 · ${Math.round(c.e)} exp（免修保留 60%）</button>`
    ).join('');
    el.innerHTML =
      '<div class="epilogue-beat in" style="position:absolute;top:190px;left:0;right:0;text-align:center;">带什么回下一世？</div>' +
      '<div style="position:absolute;top:250px;left:0;right:0;text-align:center;color:#8a7d63;font-size:13px;">选 1 科「免修」：经验保留 60%；其余科目经验 3 折跨世</div>' +
      `<div class="keep-menu">${btns}<button class="epilogue-skip keep-btn" data-act="keep-skip">不选（全部 3 折）</button></div>`
      + `<div style="margin-top:14px;color:#8a7d63;font-size:12.5px;">⚖️ 再选 1 件跨世遗产（互斥，下一世生效）：</div>`
      + `<div class="keep-menu">
        <button class="epilogue-skip keep-btn" data-act="legacy-pick" data-id="bond" title="开局与同学的羁绊 +2">💌 关系记忆 <span style="color:#8a7d63;font-size:11px;">羁绊 +2</span></button>
        <button class="epilogue-skip keep-btn" data-act="legacy-pick" data-id="method" title="错题本 Lv1（已有则转化积分 +30）">📕 初始方法 <span style="color:#8a7d63;font-size:11px;">错题本 Lv1</span></button>
        <button class="epilogue-skip keep-btn" data-act="legacy-pick" data-id="era" title="开局积分 +30">🕰 年代线索 <span style="color:#8a7d63;font-size:11px;">积分 +30</span></button>
      </div>`;
  }
  function closeKeepPicker() {
    const kl = document.getElementById('keep-layer');
    if (kl) kl.remove();
  }
  function finishNextLife() {
    ui.endingOpen = false;
    startNewRun();
  }

  // ============ V9 简化结局页（§11：文字+简图+前世对照） ============
  const ART_MAP = {
    school_gate: '🏫', sunshine: '☀️', figure: '🧑‍🎓', sys_bubble: '🤖',
    arrow_up: '📈', classroom: '🪟', sunset: '🌇', easel: '🎨', field: '⚽',
    plane: '✈️', globe: '🌏', office: '🏢', trees: '🌳', desk: '🖥️',
    hell_gate: '👺', dark: '🌑', judge: '⚖️', book: '📜', gold_light: '✨'
  };
  function renderEndingPage() {
    const e = meta.lastEnding;
    if (!e) return '<div class="empty-note">没有结局数据。</div>';
    const artHtml = (e.art || []).map(a => `<span class="end-art">${ART_MAP[a] || '✨'}</span>`).join('');
    const knowChips = (e.knowledge || []).filter(k => k.exp > 0).map(k => {
      const sub = F.SUBJECTS[k.subject];
      return `<span class="meta-chip">${sub.icon} ${sub.name} ${F.LEVELS[k.idx].key}</span>`;
    }).join('');
    return `<div class="ending-wrap"><div class="ending-card">
      <div class="ending-head"><span class="ending-icon">${e.icon}</span>
        <div><div class="ending-kicker">人生结局 · 第 ${(meta.endings && meta.endings.length) || 1} 世</div>
        <h1 class="ending-title">${esc(e.name)}</h1>
        <div class="ending-cond">${esc(e.cond)} · 录取：${esc(e.uniName)}</div></div></div>
      <div class="ending-art">${artHtml}</div>
      <p class="ending-text">${esc(e.text)}</p>
      <div class="ending-sys">🤖 ${esc(F.sysLine(e.sysLine, Math.random))}</div>
      <div class="ending-past"><div class="ep-title">与前世的对照</div><p>${esc(e.past)}</p></div>
      <div class="ending-stats">
        <div class="es-row"><span>人生评分</span><b>${e.lifeScore}/100</b></div>
        <div class="es-row"><span>学力</span><b>${e.academic}</b></div>
        <div class="es-row"><span>习惯</span><b>${e.habitN} 项</b></div>
        <div class="es-row"><span>选科</span><b>${(e.track || []).map(s => SUBJ_NAMES[s]).join('+') || '—'}</b></div>
        <div class="es-row"><span>负面残留</span><b>${e.negN} 项</b></div>
        <div class="es-row"><span>距满分结局</span><b>${e.nextGap} 分</b></div>
      </div>
      ${knowChips ? `<div class="ending-know">${knowChips}</div>` : ''}
      <div class="ending-actions">
        <button class="btn primary big" data-act="next-life">判官合上卷宗 · 开启下一世 →</button>
        <button class="btn secondary" data-act="to-menu">返回主菜单</button>
      </div>
      <div class="ending-history">${(meta.endings || []).map(x => `<span class="meta-chip">第 ${x.life} 世 · ${esc(x.name)} · ${x.score}分</span>`).join('')}</div>
    </div></div>`;
  }

  // ============ V9 选校界面（§8.1/§8.2） ============
  function renderSchoolChoice() {
    const discount = meta.houseOwned ? 0.10 : 0;
    const opts = F.schoolOptions(G, discount);
    const gate = F.schoolGateOf(G);
    const stageName = gate === 'junior' ? '小升初 · 初中 5 档' : '中考 · 高中 6 档';
    const rows = opts.map(o => {
      const bonusTxt = Object.keys(o.bonus || {}).map(k => {
        const map = { stress: '压力', brain: '脑力', mood: '心情', stamina: '体力', efficiency: '效率', expMult: '经验', thinkMult: '思考', spMult: '积分', moodRecover: '心情恢复', subjectExp: '科目经验', statMult: '属性', special: '特长' };
        const v = o.bonus[k];
        if (v != null && typeof v === 'object') return `${map[k] || k} ${Object.keys(v).map(kk => (F.SUBJECTS[kk] ? F.SUBJECTS[kk].name : kk) + ' ×' + v[kk]).join('、')}`;
        return `${map[k] || k} ${v > 0 && k !== 'stress' ? '+' : ''}${v}${typeof v === 'number' && v < 1 && v > 0 ? '' : ''}`.replace(/1\.0\d?$/, '×' + v);
      }).join('，') || '无';
      const subjTxt = (o.feature ? o.feature : '');
      return `<div class="school-card ${o.eligible ? 'ok' : 'no'}">
        <div class="sc-head"><span class="sc-icon">${o.icon}</span><b>${esc(o.name)}</b>${o.bailed ? '<span class="sc-bail">🛟 保底录取</span>' : ''}<span class="sc-rank">T${o.rank}</span></div>
        <div class="sc-req">总分门槛 ${o.need}（你：${fmt1(o.total)}）${discount ? ' · 学区房 -10%' : ''} → ${o.meetScore ? '<b class="ok">达标</b>' : '<b class="no">未达标</b>'}${o.meetReq ? '' : ' · 单科/属性未达'}${o.bailed ? ' · <b class="ok">🛟 补考未达线，满分系统保底录取</b>' : ''}</div>
        <div class="sc-bonus">校风：${esc(bonusTxt)}${subjTxt ? ' · ' + esc(subjTxt) : ''}</div>
        <div class="sc-gives">可获得：${esc((o.gives || []).join('、') || '—')}</div>
        <button class="btn ${o.eligible ? 'primary' : 'ghost'}" data-act="school-pick" data-id="${o.id}" ${o.eligible ? '' : 'disabled'}>${o.eligible ? '报考此校' : '门槛未达'}</button>
      </div>`;
    }).join('');
    return `<div class="school-wrap"><div class="school-card-head">
      <h1>${esc(stageName)}</h1>
      <p class="school-sub">凭中考成绩报考高中。普通校永远开放；更好的学校有总分与单科门槛。选校后校风加成贯穿下一学段。</p>
      ${meta.houseOwned ? '<div class="side-note ok">🏠 名校学区房生效：所有门槛 -10%</div>' : ''}
    </div><div class="school-grid">${rows}</div>
    <div class="school-actions"><button class="btn ghost" data-act="school-back">← 返回结算</button></div></div>`;
  }

  function renderResult() {
    const r = G.result;
    if (!r) return '<div class="empty-note">没有结算数据。</div>';
    const stg = F.STAGE_CONFIG[G.stageId] || F.STAGE;
    const tier = r.tier;
    const isPass = tier.rank > 0;
    const isExamResult = !r.stageReport;
    const resSubs = isExamResult ? (r.examSubjects || Object.keys(r.scores || {})) : Object.keys(r.knowledge || {}).filter(s => r.knowledge[s].exp > 0);
    const scoreFull = isExamResult ? r.full : r.fullScore;
    const subCards = resSubs.map(s => {
      const sub = F.SUBJECTS[s], k = r.knowledge[s];
      if (!k) return '';
      const lvl = F.LEVELS[k.idx];
      const sc = isExamResult ? r.scores[s] : null;
      const scoreHtml = isExamResult
        ? `<div class="res-score">${fmt1(sc)}<small> / ${F.FULL_SCORE}</small></div><div class="bar"><i style="width:${(sc / F.FULL_SCORE * 100).toFixed(1)}%;background:${sub.color}"></i></div>`
        : `<div class="res-score">—<small> 无考试</small></div>`;
      return `<div class="res-subject"><div class="res-sub-head"><span>${sub.icon} ${sub.name}</span><span class="lvl-badge" style="--lc:${lvl.color}" title="知识等级 ${k.key}（系数 ×${k.coeff.toFixed(2)}）">${k.key}</span></div>${scoreHtml}<div class="know-foot" style="margin-top:6px">知识经验 ${fmt1(k.exp)} · 等级系数 ×${k.coeff.toFixed(2)}</div></div>`;
    }).join('');
    const ladder = F.GRADE_TIERS.slice().reverse().map(t => {
      const done = tier.rank >= t.rank;
      const current = tier.id === t.id;
      return `<div class="tier-row ${done ? 'done' : ''} ${current ? 'current' : ''}"><span class="tr-mark">${done ? '✓' : '·'}</span><div><span class="tr-name">${t.name}</span><span class="tr-desc">${esc(t.desc)}</span>${current ? ' <b style="color:var(--red-dark)">← 本局录取</b>' : ''}</div></div>`;
    }).join('');
    let hint;
    if (r.nextTier) hint = `<div class="next-hint">距离「${r.nextTier.tier.name}」：${esc(r.nextTier.gaps.join('；'))}</div>`;
    else hint = `<div class="next-hint done">🎉 已达到本学段最高评价「${tier.name}」！</div>`;
    if (!isPass && r.examType !== 'makeup' && isExamResult) {
      const weakest = (r.examSubjects || []).slice().sort((a, b) => (r.scores[a] || 0) - (r.scores[b] || 0))[0];
      const tips = [];
      if (weakest) tips.push(`最弱科：${(F.SUBJECTS[weakest] || {}).name || weakest}（${fmt1(r.scores[weakest] || 0)} 分）`);
      if (r.stats.stamina < 40) tips.push('体力不足——补考周多用运动/早睡行为');
      if (r.stats.stress > 70) tips.push('压力过高——先放一张解压行为');
      hint += `<div class="next-hint" style="border-color:#b9831f">📌 补考归因：${tips.join('；') || '正常发挥即可通过（及格线为普通档的 90%）'}</div>`;
    }
    const isMakeup = r.examType === 'makeup';
    const afterTxt = G.stageAfter === 'ending' ? '迎来人生结局'
      : G.stageAfter === 'school' ? '进入选校'
        : (isPass ? `升入「${(F.STAGE_CONFIG[F.nextStageId(G.stageId)] || {}).name || '下一学段'}」` : '系统重启 · 重修本学段');
    let afterAct = G.stageAfter === 'school' ? 'enter-school' : (G.stageAfter === 'ending' ? 'show-ending' : 'play-again');
    let afterBtn = G.stageAfter === 'ending' ? '查看人生结局 →' : (G.stageAfter === 'school' ? '🏫 进入选校 →' : `系统重启：${afterTxt}（继承学段资产）`);
    // V11 R11-3 补考制：rank 0 先补考；补考不过按考试类型分流（中考保底选校 / 高考复读或专科 / 期中留级）
    if (!isPass && !isMakeup && isExamResult) {
      afterAct = 'makeup-offer';
      afterBtn = '📝 申请补考（1 回合，及格线 -10%）→';
    } else if (!isPass && isMakeup && G.stageAfter === 'school') {
      afterAct = 'enter-school';
      afterBtn = '🏫 保底录取 · 进入选校 →（仅普通高中开放）';
    } else if (!isPass && isMakeup && G.stageAfter === 'ending') {
      afterAct = 'gaokao-fail';
      afterBtn = '高考补考未过：复读高三后段 / 接受专科 →';
    }
    const hobbyChips = r.hobbies.length ? r.hobbies.map(h => `<span class="hobby-chip on" title="${esc(F.HOBBIES[h].desc)}">${F.HOBBIES[h].icon} ${F.HOBBIES[h].name}</span>`).join('') : '<span class="muted" style="font-size:11.5px">本局没有觉醒爱好</span>';
    const persList = (r.personalities || []).map(id => F.PERSONALITIES.find(p => p.id === id)).filter(Boolean);
    const persChips = persList.length ? persList.map(p => `<span class="hobby-chip on persona-chip" title="${esc(p.desc)}">${p.icon} ${p.name}</span>`).join('') : '<span class="muted" style="font-size:11.5px">本局没有觉醒性格（任意两个爱好组合）</span>';
    const methodTxt = (r.methods || []).map(m => { const d = F.METHODS[m.id]; return `${d.icon}${d.name} Lv${m.lv}`; }).join('、') || '无';
    const habitChips2 = (r.habits || []).map(id => F.HABITS[id]).filter(Boolean);
    const habitTxt = habitChips2.length ? habitChips2.map(h => `${h.icon}${h.name}`).join('、') : '本局未养成习惯';
    const itemTxt = r.items.length ? r.items.map(i => { const d = F.BAG_EQUIPS[i.id]; return d ? `${d.icon}${d.name} 熟练${i.prof || 0}` : ''; }).filter(Boolean).join('、') : '背包暂无装备';
    const confetti = tier.rank >= 2 ? Array.from({ length: 16 }, (_, i) => {
      const colors = ['#d24a43', '#e3a23c', '#2b9367', '#3f78d8', '#8563d6'];
      const left = (i * 37 + 11) % 100, delay = (i % 8) * 0.35, dur = 2.8 + (i % 5) * 0.3;
      return `<span class="confetti" style="left:${left}%;background:${colors[i % colors.length]};animation-delay:${delay}s;animation-duration:${dur}s"></span>`;
    }).join('') : '';
    return `<div class="result-wrap"><div class="result-card">${confetti}
      <div class="result-top">
        <div>
          <div class="result-kicker">${esc(stg.name)} · 学段结算</div>
          <h1 class="result-title">${isPass ? (G.stageAfter === 'ending' ? '旅程到达终点' : '恭喜通关！') : '这次差一点……'}</h1>
          <div class="result-total"><b>${isExamResult ? fmt1(r.total) : '—'}</b><span>${isExamResult ? ` / ${scoreFull} 分` : ' · 无考试局'}</span></div>
          <div class="result-desc">${esc(tier.desc)}${isPass ? '。已觉醒的爱好与性格会永久保留，下一学段自动继承；如果留级重开，也会保留。' : '。别灰心：本局觉醒的爱好与性格会永久保留，留级重开可以直接继承。'}</div>
        </div>
        <div class="stamp ${tier.id}"><div class="stamp-big">${esc(tier.stamp)}</div><div class="stamp-small">重开人生 · 满分系统</div></div>
      </div>
      <details class="res-fold"><summary>📊 展开本世复盘（各科成绩与知识等级）</summary><div class="result-subjects">${subCards}</div></details>
      <div class="result-mid">
        <div class="result-block"><h3>录取档阶梯</h3>${ladder}${hint}</div>
        <div class="result-block"><h3>本局快照</h3>
          <div class="res-summary-grid">
            <div class="rs-item"><span>💡 思考能力</span><b>${fmt1(r.thinking)}</b></div>
            <div class="rs-item"><span>📝 作答题数</span><b>${r.answered} 题</b></div>
            <div class="rs-item"><span>💪 体力</span><b>${fmt1(r.stats.stamina)}</b></div>
            <div class="rs-item"><span>🧠 脑力</span><b>${fmt1(r.stats.brain)}</b></div>
            <div class="rs-item"><span>😊 心情</span><b>${fmt1(r.stats.mood)}</b></div>
            <div class="rs-item"><span>😰 压力</span><b>${fmt1(r.stats.stress)}</b></div>
            <div class="rs-item"><span>⚡ 效率</span><b>${fmt1(r.stats.efficiency)}</b></div>
            <div class="rs-item"><span>⭐ 剩余学习点</span><b>${fmt1(r.spLeft)}</b></div>
          </div>
          <div class="result-hobbies"><div class="rh-title">已觉醒爱好（永久保留）</div><div class="chip-wrap">${hobbyChips}</div></div>
          <div class="result-hobbies"><div class="rh-title">觉醒性格（两个爱好组合 · 永久保留）</div><div class="chip-wrap">${persChips}</div></div>
          <div class="result-hobbies"><div class="rh-title">本局养成的习惯（整局长效）</div><div class="chip-wrap">${habitChips2.length ? habitChips2.map(h => `<span class="hobby-chip on habit-chip" title="${esc(h.desc + '；期末：' + h.examDesc)}">${h.icon} ${h.name}</span>`).join('') : '<span class="muted" style="font-size:11.5px">本局未养成习惯</span>'}</div></div>
          <div class="side-note" style="margin-top:8px">本局佩戴方法：${esc(methodTxt)}</div>
          <div class="side-note" style="margin-top:4px">背包装备：${esc(itemTxt)}</div>
          <div class="result-hobbies"><div class="rh-title">下学段继承预览（学段资产）</div><div class="res-summary-grid">
            <div class="rs-item"><span>🎒 准备度</span><b>${F.clamp(G.prep || 0, 0, F.PREP_MAX)}/20</b></div>
            <div class="rs-item"><span>💡 思考</span><b>${fmt1(G.thinking)}</b></div>
            <div class="rs-item"><span>🌱 习惯</span><b>${(G.habits || []).length} 项</b></div>
            <div class="rs-item"><span>🧭 方法</span><b>${(G.methods || []).length} 项</b></div>
            <div class="rs-item"><span>📦 背包装备</span><b>${(G.bag ? G.bag.placed.length : 0)} 件</b></div>
            <div class="rs-item"><span>💢 负面习惯</span><b>${(G.negativeHabits || []).length} 项</b></div>
          </div><div class="side-note" style="margin-top:6px">学段结束恢复：体力 +10 / 压力 -8 / 心情 +8；体力·心情·压力保留 50% 偏移、脑力·效率 70%，思考与知识经验 100% 继承。</div></div>
        </div>
      </div>
      <div class="result-actions">
        <button class="btn primary big" data-act="${afterAct}">${esc(afterBtn)}</button>
        <button class="btn secondary" data-act="to-menu">返回主菜单</button>
      </div>
      <div class="result-foot">${meta.bestTierRank > 0 ? `局外最佳录取：${esc(meta.bestTierName)} · 第 ${meta.life || 1} 世 · 已游玩 ${meta.runs} 局` : `第 ${meta.life || 1} 世 · 已游玩 ${meta.runs} 局`}${r.rawTotal ? ` · 卷面原始总分 ${fmt1(r.rawTotal)}（封顶前）` : ''}</div>
    </div></div>`;
  }

  // ============ 商店 / 弹窗 ============
  function shopDefOf(id) { return F.BAG_EQUIPS[id] || F.ITEMS[id]; }
  function shopPrice(id) { const d = shopDefOf(id); return d.price; }
  function renderShopCard(id) {
    const eq = F.BAG_EQUIPS[id];
    const def = eq || F.ITEMS[id];
    const affordable = G.sp >= def.price;
    let tagTxt = def.tag || '装备', tagCls = '';
    let body = '', actions = '';
    if (eq) {
      tagTxt = '背包装备'; tagCls = 'equip';
      const count = G.bag.placed.filter(p => p.id === id).length + (G.bagStash || []).filter(x => x === id).length;
      body += `<div class="shop-desc">${esc(eq.desc)}</div>`;
      body += `<div class="shop-meta-row"><span class="pool-chip">形状 ${eq.w}×${eq.h}${eq.hobby ? ` · 熟练满 ${eq.profNeed || 10} 觉醒 ${F.HOBBIES[eq.hobby].icon}${F.HOBBIES[eq.hobby].name}` : ''}</span><span class="pool-chip">已拥有 ${count}/2</span></div>`;
      actions = `<button class="btn primary" data-act="buy" data-item="${id}" draggable="false" ${affordable && count < 2 ? '' : 'disabled'}>${count >= 2 ? '已达上限 2 件' : (affordable ? `购买 · ${def.price} 积分` : `积分不足（需 ${def.price}）`)}</button>`;
    } else if (def.kind === 'bagup') {
      tagTxt = '背包扩容'; tagCls = 'equip';
      const target = Number(id.slice(3));
      const bl = F.BAG_LEVELS[target];
      const cur = G.bag.level;
      body = `<div class="shop-desc">${esc(def.desc)}</div>`;
      if (cur >= target) actions = '<button class="btn secondary" disabled>已拥有更高级</button>';
      else if (cur !== target - 1) actions = `<button class="btn secondary" disabled>需先扩容到 Lv${target - 1}</button>`;
      else actions = `<button class="btn primary" data-act="buy" data-item="${id}" draggable="false" ${affordable ? '' : 'disabled'}>${affordable ? `购买 · ${def.price} 积分` : `积分不足（需 ${def.price}）`}</button>`;
    } else if (def.kind === 'onetime') {
      body = `<div class="shop-desc">${esc(def.desc)}</div>`;
      if (G.springTripUsed) actions = '<button class="btn secondary" disabled>本局已参加</button>';
      else actions = `<button class="btn primary" data-act="buy" data-item="${id}" draggable="false" ${affordable ? '' : 'disabled'}>${affordable ? `购买 · ${def.price} 积分` : `积分不足（需 ${def.price}）`}</button>`;
    } else if (def.kind === 'method') {
      const ownedM = G.methods || [];
      let best = null;
      for (const m of ownedM) { if (m.lv >= F.METHODS[m.id].maxLv) continue; if (!best || m.lv < best.lv || (m.lv === best.lv && (m.progress || 0) < (best.progress || 0))) best = m; }
      body = `<div class="shop-desc">${esc(def.desc)}</div>`;
      body += `<div class="shop-meta-row"><span class="pool-chip">已解锁方法 ${ownedM.length}/${F.METHOD_ORDER.length}</span></div>`;
      if (!best) actions = '<button class="btn secondary" disabled>所有已解锁方法已满级</button>';
      else { const m = F.METHODS[best.id]; body += `<div class="shop-effect">下一本将给：${m.icon} ${m.name} Lv${best.lv}（进度 ${best.progress || 0}/${F.METHOD_UP_NEED(best.lv)}）+1</div>`;
        actions = `<button class="btn primary" data-act="buy" data-item="${id}" draggable="false" ${affordable ? '' : 'disabled'}>${affordable ? `购买 · ${def.price} 积分` : `积分不足（需 ${def.price}）`}</button>`; }
    } else {
      body = `<div class="shop-desc">${esc(def.desc)}</div>`;
      let countTxt = '';
      if (id === 'sticker') countTxt = `已拥有 ×${G.consumables.sticker || 0}`;
      else if (id === 'reroll') countTxt = `已拥有 ×${G.consumables.reroll || 0}`;
      else if (id === 'lockticket') countTxt = `已拥有 ×${G.consumables.lockticket || 0}${G.lockTicketActive ? '（本周已生效）' : ''}`;
      else if (id === 'energy') countTxt = G.energyRounds > 0 ? `生效中：剩余 ${G.energyRounds} 周` : '当前未生效';
      body += `<div class="shop-meta-row"><span class="pool-chip">${countTxt}</span></div>`;
      actions = `<button class="btn primary" data-act="buy" data-item="${id}" draggable="false" ${affordable ? '' : 'disabled'}>${affordable ? `购买 · ${def.price} 积分` : `积分不足（需 ${def.price}）`}</button>`;
    }
    return `<div class="shop-card${tagCls ? ' owned' : ''}">
      <div class="shop-card-top"><div class="shop-icon">${def.icon}</div><div class="shop-name-wrap"><div class="shop-name">${def.name}<span class="shop-tag ${tagCls}">${tagTxt}</span></div><div class="shop-price">${def.price} 积分</div></div></div>
      ${body}<div class="shop-actions">${actions}</div>
    </div>`;
  }
  function renderShopModal() {
    // B24-B1：背包扩容只显示下一档；B24-B2：装备区已拥有的收成一行 chips（只动「背包装备」区）
    const nextBag = 'bag' + Math.min(3, (G.bag.level || 0) + 1);
    const ownedNames = [];
    const sectionsFiltered = F.SHOP_SECTIONS.map(sec => {
      if (sec.name === '背包扩容') return { ...sec, ids: sec.ids.filter(id => id === nextBag) };
      if (sec.name === '背包装备') {
        const ids = sec.ids.filter(id => {
          if ((G.bag.placed || []).some(p => p.id === id) || (G.bagStash || []).includes(id)) { ownedNames.push(F.BAG_EQUIPS[id].name); return false; }
          return true;
        });
        return { ...sec, ids };
      }
      return sec;
    }).filter(sec => sec.ids.length);
    const bagOwnedChips = ownedNames.length ? `<div class="shop-owned-chips">🎒 已拥有：${ownedNames.join('、')}</div>` : '';
    const sections = sectionsFiltered.map(sec => `<div class="shop-section"><div class="shop-section-title">${sec.name}</div><div class="shop-grid">${sec.ids.map(id => renderShopCard(id)).join('')}</div>${sec.name === '背包装备' ? bagOwnedChips : ''}</div>`).join('');
    const bagSize = F.bagSize(G);
    const ownedRows = (G.items || []).map(it => {
      const d = F.ITEMS[it.id];
      if (!d) return '';
      const refund = Math.floor(d.price * 0.5);
      return `<div class="shop-card owned"><div class="shop-card-top"><div class="shop-icon">${d.icon}</div><div class="shop-name-wrap"><div class="shop-name">${d.name}<span class="shop-tag owned">已拥有</span></div><div class="shop-price">${d.price} 积分</div></div></div><div class="shop-desc">${esc(d.desc)}</div><div class="shop-actions"><button class="btn secondary" data-act="sell" data-item="${it.id}" draggable="false">卖出 · 返还 ${refund} 积分</button></div></div>`;
    }).join('');
    const ownedSection = ownedRows ? `<div class="shop-section"><div class="shop-section-title">已拥有物品（卖出返还 50% 积分）</div><div class="shop-grid">${ownedRows}</div></div>` : '';
    return `<div class="modal-backdrop"><div class="modal shop-modal" role="dialog" aria-label="系统商城">
      <div class="shop-head"><button class="btn ghost shop-close" data-act="close-shop" aria-label="关闭商城">✕</button><div><div class="shop-kicker">满分系统商城 · 第 ${G.round} 周后可随时采购</div><h2>用积分强化你的系统</h2></div><div class="shop-wallet"><span>积分</span><b>${fmt1(G.sp)}</b></div></div>
      <div class="shop-sub">背包 Lv${G.bag.level}（${bagSize.w}×${bagSize.h}）· 装备触底边出口才生效 · 第 4/8 周结算后推荐来采购。购买装备后到左侧「背包」面板放置——触底边出口行才生效。</div>
      ${sections}
      ${ownedSection}
      <div class="shop-foot"><div class="shop-foot-note">装备跨学段保留；消耗品不跨局；卖出返还 50% 积分。</div><button class="btn primary" data-act="close-shop">关闭商城 →</button></div>
    </div></div>`;
  }

  function renderMethodsConfigModal() {
    const owned = meta.methods || [];
    const equipped = meta.equippedMethods || [];
    const rows = F.METHOD_ORDER.map(id => {
      const m = F.METHODS[id];
      const cur = owned.find(x => x.id === id);
      const worn = equipped.includes(id);
      if (!cur) {
        const cond = F.METHOD_UNLOCK[id];
        const c = meta.counters || {};
        const progTxt = id === 'mindmap' ? `数学思考 ${Math.round(c.mathThink || 0)}/30 · 数学等级看右侧`
          : id === 'pomodoro' ? `连续平静周 ${c.calmStreak || 0}/3`
          : id === 'contest' ? `佩戴竞赛结算周 ${c.contestEvents || 0}/2`
          : `晨读落位 ${c.morningPlaced || 0}/6`;
        return `<div class="method-chip locked"><span>${m.icon}</span><div style="min-width:0"><span class="mc-name">${m.name} 🔒</span><div>${esc(cond ? cond.desc : '')}</div><div class="muted" style="font-size:11.5px">${esc(progTxt)}</div></div></div>`;
      }
      const canToggle = worn ? true : equipped.length < meta.equipSlots;
      const progTxt = cur.lv < m.maxLv ? `顿悟进度 ${cur.progress || 0}/${F.METHOD_UP_NEED(cur.lv)}` : '满级';
      return `<div class="method-chip${worn ? '' : ' off'}"><span>${m.icon}</span><div style="min-width:0"><span class="mc-name">${m.name} Lv${cur.lv}${cur.lv < m.maxLv ? ` <span class="muted" style="font-size:11px">${progTxt}</span>` : '（满级）'}</span><div>${esc(m.dailyDesc(cur.lv))}</div><div class="muted" style="font-size:11.5px">佩戴考试：${esc(m.examDesc(cur.lv))}</div></div><button class="mini-btn" data-act="toggle-equip" data-id="${id}" ${canToggle ? '' : 'disabled'}>${worn ? '卸下' : '佩戴'}</button></div>`;
    }).join('');
    return `<div class="modal-backdrop"><div class="modal rules-modal" role="dialog" aria-label="学习方法配置">
      <div class="rules-head"><div><h2>🧭 学习方法配置</h2><p>已解锁 ${owned.length}/${F.METHOD_ORDER.length} · 佩戴槽 ${equipped.length}/${meta.equipSlots}（普通档升学 → 3，实验档升学 → 4）</p></div><button class="btn ghost" data-act="close-methods">✕ 关闭</button></div>
      <div class="rules-body">
        <div class="rules-callout">方法现在位于<b>盘外技能树</b>：满足组合条件自动解锁；<b>佩戴</b>后才进入四角获得盘内倍率，未佩戴只保留盘外小加成。三选一方法牌与学霸笔记改为「顿悟进度」，攒够自动升级。错题本需佩戴才能清除负面。</div>
        ${rows}
        <div class="side-note" style="margin-top:8px">盘外小加成（已解锁即生效）：课外阅读 语/英经验 ×1.05 · 思维导图 数学思考 ×1.10 · 番茄钟 每周压力 -1 · 竞赛训练 数学经验 ×1.08 · 晨读计划 语文经验 ×1.05。</div>
      </div></div></div>`;
  }

  function renderRulesModal() {
    const total = F.FULL_SCORE * 3;
    const tierRows = F.TIERS.slice().reverse().map(t => `<tr><td><b>${t.name}</b></td><td>≥ ${t.minTotal}</td><td>${t.mathLevel ? `数学知识 ≥ ${F.LEVELS[t.mathLevel].key} 级` : '无'}${t.thinking ? `，思考能力 ≥ ${t.thinking}` : ''}</td></tr>`).join('');
    const behRows = F.BEHAVIOR_POOL.map(b => {
      const neg = b.positive ? '' : ' ⚠️负向';
      return `<tr><td>${b.icon} ${b.name}${neg}</td><td>${esc(b.desc)}</td></tr>`;
    }).join('');
    const evRows = F.WEEK_EVENTS.map(e => `<tr><td>${e.icon} ${e.name}</td><td>${esc(e.desc)}</td></tr>`).join('');
    const negEvRows = F.NEG_WEEK_EVENTS.map(e => `<tr><td>${e.icon} ${e.name}</td><td>${esc(e.desc)}</td></tr>`).join('');
    const methodRows = F.METHOD_ORDER.map(id => {
      const m = F.METHODS[id];
      const cond = F.METHOD_UNLOCK[id];
      return `<tr><td>${m.icon} ${m.name}</td><td>${cond ? esc(cond.desc) : '初始解锁'}</td><td>${esc(m.dailyDesc(1))}<br><span class="muted">→ Lv3：${esc(m.dailyDesc(3))}</span></td><td>${esc(m.examDesc(1))}</td></tr>`;
    }).join('');
    const habitRows = F.HABIT_ORDER.map(hid => {
      const h = F.HABITS[hid];
      return `<tr><td>${h.icon} ${h.name}</td><td>${esc(h.how)}</td><td>${esc(h.desc)}</td><td>${esc(h.examDesc)}</td></tr>`;
    }).join('');
    const negHabitRows = F.NEG_HABIT_ORDER.map(nid => {
      const n = F.NEG_HABITS[nid];
      return `<tr><td>${n.icon} ${n.name}</td><td>${F.BEHAVIORS[n.source].name} 邻接课时 ×4</td><td>${esc(n.desc)}</td></tr>`;
    }).join('');
    const bagRows = F.BAG_EQUIP_ORDER.map(id => {
      const d = F.BAG_EQUIPS[id];
      return `<tr><td>${d.icon} ${d.name}</td><td>${d.w}×${d.h}</td><td>${d.price}</td><td>${esc(d.desc)}</td></tr>`;
    }).join('');
    const questRows = F.QUEST_ORDER.map(id => {
      const q = F.QUESTS[id];
      return `<tr><td>${q.icon} ${q.name}</td><td>${esc(q.desc)}</td><td>${esc(q.rewardText)}</td></tr>`;
    }).join('');
    const shopRows = F.SHOP_SECTIONS.map(sec => `<tr><td><b>${sec.name}</b></td><td colspan="3">${sec.ids.map(id => { const d = shopDefOf(id); return `${d.icon}${d.name}(${d.price})`; }).join('、')}</td></tr>`).join('');
    return `<div class="modal-backdrop"><div class="modal rules-modal" role="dialog" aria-label="规则与系统说明">
      <div class="rules-head"><div><h2>规则 & 满分系统说明</h2><p>网页验证版 0.6《重开人生：转盘逆袭》· 初一到高三 5 学段（V11）：日常局 + 期中/分班考/中考/一模卡/高考，共 34 回合，约 12–15 分钟</p></div><button class="btn ghost" data-act="toggle-uipro">新手引导：${meta.uiPro || (meta.runs || 0) >= 1 ? '关（全量 UI）' : '开（渐进解锁）'}</button><button class="btn ghost" data-act="toggle-cine">演出加速：${meta.cineFast ? '开 ⚡' : '关'}</button><button class="btn ghost" data-act="close-rules">✕ 关闭</button></div>
      <div class="rules-body">
        <div class="rules-callout">0.6 核心变化：回合改为<b>周</b>；砍掉强制三选一弹窗改为<b>每周定向抽取</b>；新增<b>可变背包</b>（装备占格/旋转/出口邻接）、<b>技能面板</b>（习惯自动点亮、方法组合解锁+佩戴、负面习惯固化）、<b>系统任务</b>与<b>系统商城</b>；学段资产（属性偏移/思考/知识/习惯/方法/背包/准备度）跨世继承。</div>

        <h3>一、周回合（1 回合 = 1 周）</h3>
        <ul>
          <li><b>摇盘：</b>进入周时盘面滚动约 1 秒落定；之后可调整（抽取 / 重摇 / 订正贴 / 错题本 / 背包），再点「结算本周」。</li>
          <li><b>中央 3×3：</b>每周从周课表池（语文×3 数学×3 英语×2 体育×1 自习×1）随机抽 6 格落课时 + 3 格玩耍（玩耍 45% / 发呆 30% / 闲聊 25%）。</li>
          <li><b>外圈 12 格：</b>习惯池行为全部随机落位；<b>四角</b>固定显示佩戴的学习方法。</li>
          <li><b>定向抽取：</b>每周免费抽 1 张行为入池（20 积分可再抽）；方法顿悟牌 30% 概率出现，给已解锁方法进度 +1；池满 12 张要点一张替换。</li>
          <li><b>周事件：</b>35% 触发正面事件；满足条件的负面事件（叛逆期 / 心魔反问 / 感冒 / 沉迷手机）各 15% 概率先判。</li>
          <li><b>系统任务：</b>每周发 1 个可选任务，接受后当周结算评估完成；警告任务拒绝 → 效率 -10。</li>
          <li><b>商城：</b>随时可开（第 4/8 周结算后推荐）：背包扩容 / 装备 / 学霸笔记 / 消耗品。</li>
        </ul>

        <h3>二、周结算公式</h3>
        <p><b>课时经验</b> = max(0, 基础 × 行为等效×疲惫 + 固定加减 + 方法固定) × (脑力/50)×(效率/50)×性格修正×脑雾×负面折扣 × 盘外小加成 × 佩戴方法倍率 × 习惯倍率 × 春游 × 事件修正（突击小测数学 ×1.3）。体力 &lt;30 疲惫：行为产出 ×0.7；脑力 &lt;30 脑雾：经验 ×0.7；压力 &gt;85 心魔：思考获取减半。学习点改称<b>积分</b>（话痨 -5%，家长会下周 +20%）。</p>
        <table><tr><th>行为</th><th>邻接 / 全局效果</th></tr>${behRows}</table>

        <h3>三、周事件</h3>
        <table><tr><th>正面（35%）</th><th>效果</th></tr>${evRows}</table>
        <table><tr><th>负面（条件命中 15%）</th><th>效果</th></tr>${negEvRows}</table>

        <h3>四、背包（2×2 → 4×4）</h3>
        <p>背包装备按形状占格（可旋转 ⟳），<b>任意格触底边出口行才生效</b>；扩容在商城购买（Lv1 80 / Lv2 120 / Lv3 180 / Lv4 实验档升学解锁）；书包每件扩 1 列（上限 6 列）。同类装备最多 2 件。装备跨学段保留、熟练度跨学段累计。</p>
        <table><tr><th>装备</th><th>形状</th><th>价格</th><th>触出口效果</th></tr>${bagRows}</table>

        <h3>五、习惯技能（自动点亮，跨周跨学段）</h3>
        <p>正向行为落位后每邻接 1 格有效课时 +1 点（单周每行为最多 +3），满 ${F.HABIT_NEED} 点<b>自动点亮</b>，不弹窗。通用习惯：时间管理（每周使用锁定/重摇类操作）、错题复盘（每周课表含自习）、运动习惯（体育运动格）。</p>
        <table><tr><th>习惯</th><th>点亮途径</th><th>日常</th><th>期末</th></tr>${habitRows}</table>

        <h3>六、负面系统（三层）</h3>
        <p><b>① 行为累计固化：</b>负向行为邻接课时纠缠累计满 4 点直接固化（不弹窗）；<b>② 阈值实时 debuff：</b>压力&gt;70 焦虑（考试 ×0.8）、&gt;85 崩溃边缘（思考减半）、体力&lt;30 疲惫（行为 ×0.7）、脑力&lt;30 脑雾（经验 ×0.7）、心情&lt;30 厌学（正向抽取减半）；<b>③ 条件事件：</b>感冒 / 叛逆期 / 心魔反问 / 沉迷手机 / 考场紧张（压力&gt;70 进考试首回合答题池全变紧张）。</p>
        <table><tr><th>负面习惯</th><th>固化条件</th><th>debuff</th></tr>${negHabitRows}</table>
        <p><b>根治与转化：</b>订正贴 / 错题本（需佩戴）移除来源行为、且池中该行为清空时解除固化，并<b>转化为思考 +2</b>。</p>

        <h3>七、学习方法（盘外组合解锁 + 佩戴）</h3>
        <p>初始解锁错题本、课外阅读（各佩戴槽 2 个，普通档升学 → 3、实验档 → 4）；每周结算检查解锁条件，满足自动解锁；已解锁未满级且条件再达成 → 顿悟进度 +1，攒够升级；本周 ≥2 个方法同时满足条件时 5% <b>顿悟</b>直获进展；定向抽取 30% 出方法顿悟牌；学霸笔记 = 最低级未满级方法进度 +1。</p>
        <table><tr><th>方法</th><th>解锁条件</th><th>佩戴日常（Lv1→Lv3）</th><th>佩戴考试</th></tr>${methodRows}</table>

        <h3>八、系统任务</h3>
        <table><tr><th>任务</th><th>目标</th><th>奖励</th></tr>${questRows}</table>

        <h3>九、系统商城（积分）</h3>
        <table><tr><th>分类</th><th colspan="3">商品（价格）</th></tr>${shopRows}</table>

        <h3>十、期末考试（6 周）与录取</h3>
        <ul>
          <li><b>分数：</b>语数英各 ${F.FULL_SCORE}，总分 ${total}；某科满 ${F.FULL_SCORE} 后不再刷该科题；数学题权重 ×2。</li>
          <li><b>单题得分</b> = 基础 × 🎒冲刺(可选 ×1.1) × 等级系数 × 思考乘数 × 属性修正 × 佩戴方法 × 习惯 × ∏邻接答题行为。</li>
          <li><b>准备度冲刺：</b>消耗 3 点 → 本周指定单科基础 ×1.1（每场 1 次）。准备度每周「无负向落位 + 压力≤50 + 心情≥50」+1，上限 20，跨学段继承。</li>
          <li><b>属性修正：</b>脑力/50（注意力分散 ×0.95）× 心情（≥70 ×1.2 / &lt;30 ×0.8）× 压力（&gt;70 ×0.8）× 体力（&lt;30 ×0.8）× 均衡发展 1.05。</li>
        </ul>
        <table><tr><th>档位</th><th>总分要求</th><th>单科/属性门槛</th></tr>
        ${tierRows}
        <tr><td>留级（系统重启）</td><td>&lt; ${F.TIERS[F.TIERS.length - 1].minTotal}</td><td>重开本学段；全部学段资产保留</td></tr></table>

        <h3>十一、学段继承</h3>
        <p>学段结束（升学或留级）：体力 +10 / 压力 -8 / 心情 +8 恢复后，体力·心情·压力保留 50% 偏移、脑力·效率保留 70% 偏移，思考 / 知识经验 / 准备度 100% 继承；习惯 / 方法 / 背包 / 爱好 / 性格永久保留。普通档升学佩戴槽 → 3，实验档升学 → 4 且背包升 Lv4。</p>

        <h3>十二、未实装</h3>
        <ul>
          <li>其他学段（低/高年级、初中）、6×6 盘面、拖拽放置（现为点击流）、熬夜成瘾负面（无来源行为）、美术音效与像素小剧场。</li>
        </ul>
      </div>
      <div class="rules-foot"><button class="btn primary" data-act="close-rules">知道了，开始逆袭</button></div>
    </div></div>`;
  }

  function renderConfirmModal() {
    const c = ui.confirm;
    return `<div class="modal-backdrop"><div class="modal confirm-modal"><h3>${esc(c.title)}</h3><p>${esc(c.text)}</p><div class="confirm-actions"><button class="btn secondary" data-act="confirm-cancel">取消</button>${c.extra ? `<button class="btn secondary" data-act="confirm-extra">${esc(c.extra.label)}</button>` : ''}<button class="btn primary" data-act="confirm-ok">${esc(c.okLabel || '确定')}</button></div></div></div>`;
  }

  function renderModal() {
    const root = document.getElementById('modal-root');
    let html = '';
    if (ui.confirm) html = renderConfirmModal();
    else if (ui.rulesOpen) html = renderRulesModal();
    else if (ui.methodsOpen) html = renderMethodsConfigModal();
    else if (G && G.shop && G.shop.open) html = renderShopModal();
    root.innerHTML = html;
    document.body.classList.toggle('modal-open', !!html);
    // V11 R11-3：一模选择事件卡弹层（choiceCard 存在时覆盖其余弹层，优先渲染）
    if (ui.choiceCard) {
      const c = ui.choiceCard;
      const btns = (c.options || []).map(o =>
        `<button class="btn primary" data-act="choice-pick" data-id="${o.id}" style="width:100%;margin-top:10px;">${o.label}<span style="display:block;font-size:12px;color:#8a7d63;font-weight:normal;margin-top:2px;">${o.desc}</span></button>`
      ).join('');
      root.innerHTML = `<div class="modal-backdrop"><div class="modal" style="max-width:420px;"><div class="rules-head"><div><h2>${c.title}</h2></div></div><p style="margin:10px 2px;color:#5f5544;">${c.text}</p>${btns}</div></div>`;
      document.body.classList.add('modal-open');
      return;
    }
  }

  // ============ 转盘滚动动画 ============
  function stopRollTicker() { if (rollTicker) { clearInterval(rollTicker); rollTicker = null; } }
  function startRollTicker() {
    stopRollTicker();
    rollTicker = setInterval(() => {
      document.querySelectorAll('#board .roll-icon').forEach(el => {
        el.textContent = ROLL_ICONS[Math.floor(Math.random() * ROLL_ICONS.length)];
      });
    }, 70);
  }

  // ============ 总渲染 ============
  function render() {
    renderHeader();
    const screen = document.getElementById('screen');
    if (!G) {
      ui.shownSpin = null; ui.rolling = false; stopRollTicker();
      screen.innerHTML = renderMenu();
    } else if (G.phase === 'story') {
      ui.rolling = false; stopRollTicker();
      screen.innerHTML = renderPrologue();
      // V11 R11-3：2 世起序章快剪（每 0.7s 自动推进一拍；storyAdvance 即 case 'story-advance' 的具名推进函数）
      if (G && G.phase === 'story' && (meta.life || 1) >= 2 && !ui.storyAuto) {
        ui.storyAuto = true;
        clearTimeout(rollTimer);
        rollTimer = setTimeout(function storyAuto() {
          if (!G || G.phase !== 'story') { ui.storyAuto = false; return; }
          storyAdvance();
          if (G && G.phase === 'story') rollTimer = setTimeout(storyAuto, 700);
          else ui.storyAuto = false;
        }, 700);
      }
    } else if (G.phase === 'result' && ui.schoolOpen) {
      ui.rolling = false; stopRollTicker();
      screen.innerHTML = renderSchoolChoice();
    } else if (G.phase === 'result' && ui.endingOpen) {
      ui.rolling = false; stopRollTicker();
      screen.innerHTML = renderEndingPage();
    } else if (G.phase === 'daily' && (ui.trackOpen || (stageOf0().trackChoose && !(G.track || []).length && !ui.trackDone))) {
      ui.rolling = false; stopRollTicker();
      screen.innerHTML = renderTrackPicker();
    } else if (G.phase === 'daily' && ui.trackOpen) {
      ui.rolling = false; stopRollTicker();
      screen.innerHTML = renderTrackPicker();
    } else if (G.phase === 'daily' || G.phase === 'exam') {
      if (!ui.rolling && !G.settled && !G.awaitingOffer && G.spin !== ui.shownSpin && !(G.shop && G.shop.open)) {
        ui.rolling = true;
        ui.shownSpin = G.spin;
        ui.removeMode = null;
        ui.hoverIdx = null;
        clearTimeout(rollTimer);
        rollTimer = setTimeout(() => { ui.rolling = false; render(); }, meta.cineFast ? 250 : 900);
      }
      screen.innerHTML = renderGame();
      if (ui.rolling) startRollTicker(); else stopRollTicker();
      if (!ui.rolling && G.settled && G.lastSummary && G.lastSummary.lines && ui.stagePlayed !== G.round + ':' + G.spin) {
        ui.stagePlayed = G.round + ':' + G.spin;
        playStage(G.lastSummary.lines);
      }
    } else {
      ui.rolling = false; stopRollTicker();
      screen.innerHTML = renderResult();
    }
    renderModal();
    if (G && G.phase !== 'result') {
      const log = document.getElementById('log-list');
      if (log) log.scrollTop = log.scrollHeight;
      // V11 R11-4：选中格常驻（selIdx 优先于默认空态）
      if (ui.selIdx != null && !G.settled && (G.phase === 'daily' || G.phase === 'exam')) updatePreviewForCell(ui.selIdx);
      else updatePreviewDefault();
    }
  }

  // ============ 交互事件 ============
  function onClick(e) {
    const actEl = e.target.closest ? e.target.closest('[data-act]') : null;
    if (!actEl) return;
    const act = actEl.dataset.act;
    switch (act) {
      case 'start-new': {
        const saved = loadRun();
        if (saved) {
          ui.confirm = { title: '开始新一局？', text: '当前有一个未完成的进度，开始新一局会覆盖它。局外已觉醒的爱好和最佳录取记录会保留。', okLabel: '开始新一局', onOk: () => { clearRun(); startNewRun(); } };
          renderModal();
        } else startNewRun();
        break;
      }
      case 'story-advance': storyAdvance(); break;
      case 'story-skip': finishStory(); break;
      case 'enter-school': ui.schoolOpen = true; render(); break;
      case 'show-ending': ui.endingOpen = true; {
        const e = meta.lastEnding;
        if (e && e.sysLine) sysToast(e.sysLine);
      } render(); break;
      case 'next-life': {
        // R7：首次点击不立即开新世 —— 先播 epilogue 尾声幕（beats 空则直通）
        if (!ui.epilogue.shown && epilogueBeats().length) { startEpilogue(); break; }
        finishNextLife();
        break;
      }
      case 'epilogue-tap': epilogueTap(); break;
      case 'epilogue-skip': finishEpilogue(); break;
      case 'keep-pick': {
        const kid = actEl.dataset.id;
        F.applyKnowledgeCarry(meta, kid);
        saveMeta();
        closeKeepPicker();
        finishNextLife();
        break;
      }
      case 'legacy-pick': {
        const lid = actEl.dataset.id;
        const lr = F.applyLegacy(meta, lid);
        if (!lr.ok) { toast(lr.error, 'error'); break; }
        toast('🎁 遗产已封存：' + lr.applied, 'success', 2800);
        saveMeta();
        render();
        break;
      }
      case 'keep-skip': {
        F.applyKnowledgeCarry(meta, null);
        saveMeta();
        closeKeepPicker();
        finishNextLife();
        break;
      }
      case 'choice-pick': {
        const cid = actEl.dataset.id;
        const r = F.applyChoice(G, cid);
        if (!r.ok) { toast(r.error, 'error'); break; }
        toast(`✅ ${r.applied}`, 'success', 2600);
        ui.choiceCard = null;
        renderModal();
        break;
      }
      case 'makeup-offer': {
        if (!G || G.phase !== 'result') break;
        ui.confirm = {
          title: '申请补考？',
          text: '补考为 1 回合考试局（9 题），及格线为普通档的 90%。通过则以「压线」升学（不计留级）；未通过按考试类型处理（中考保底普高 / 高考可复读或专科 / 期中留级重修）。',
          okLabel: '进入补考',
          onOk: () => { const evs = F.startMakeupExam(G, Math.random); handleEvents(evs); saveRun(); render(); }
        };
        renderModal();
        break;
      }
      case 'gaokao-fail': {
        if (!G || G.phase !== 'result') break;
        ui.confirm = {
          title: '高考补考未过',
          text: '「复读」重开高三后段（日常 3 周 + 高考，知识与习惯全保留）；「接受专科」进入保底专科结局。两者都不计入留级。',
          okLabel: '接受专科结局',
          onOk: () => { finalizeRun(G.result); render(); },
          extra: { label: '复读高三后段', act: () => { meta.stageResumeUnit = 1; meta.stageId = 'senior_y3'; saveMeta(); clearRun(); startNewRun(); toast('🔁 复读开始：高三后段（日常 3 周 + 高考）', 'info', 3600); } }
        };
        renderModal();
        break;
      }
      case 'confirm-extra': {
        const ex = ui.confirm && ui.confirm.extra;
        ui.confirm = null; renderModal();
        if (ex && ex.act) ex.act();
        break;
      }
      case 'track-toggle': {
        const sid = actEl.dataset.id;
        const cur = ui.trackSel || [];
        const i = cur.indexOf(sid);
        if (i >= 0) cur.splice(i, 1);
        else if (cur.length < 3) cur.push(sid);
        else toast('最多选 3 门（先取消一门）', 'info');
        ui.trackSel = cur;
        render();
        break;
      }
      case 'track-confirm': {
        const r = F.setTrack(G, ui.trackSel || []);
        if (!r.ok) { toast(r.error, 'error'); break; }
        ui.trackDone = true;
        ui.trackOpen = false;
        toast(`🧭 选科确定：${(r.track || []).map(s => SUBJ_NAMES[s]).join(' + ')}`, 'success', 3600);
        if (!r.events) r.events = [];
        saveRun();
        render();
        break;
      }
      case 'track-cancel': ui.trackOpen = false; render(); break;
      case 'school-back': ui.schoolOpen = false; render(); break;
      case 'school-pick': {
        const sid = actEl.dataset.id;
        const discount = meta.houseOwned ? 0.10 : 0;
        const r = F.chooseSchool(G, sid, discount);
        if (!r.ok) { toast(r.error, 'error'); break; }
        // 逆袭标记：从普通校跃升到更高档（V11 R10-1：必须在覆盖 currentSchool 前取 prev，否则比较恒假）
        const prev = meta.currentSchool;
        meta.currentSchool = { id: sid, name: r.school.name, bonus: r.school.bonus || {} };
        meta.schoolHistory = meta.schoolHistory || [];
        if (prev) {
          const rankOf = (id) => ({ s_putong: 1, s_teyi: 2, s_zhongdian: 2, s_guoji: 3, s_wenke: 3, s_lique: 4 }[id] || 0);
          if (rankOf(sid) > rankOf(prev.id) && /putong/.test(prev.id)) meta.schoolJump = true;
        }
        meta.schoolHistory.push({ stage: G.stageId, school: sid, life: meta.life || 1 });
        ui.schoolOpen = false;
        toast(`🏫 录取：${r.school.name}！校风加成已生效`, 'success', 3600);
        saveMeta();
        startNewRun();
        break;
      }
      case 'continue': continueRun(); break;
      case 'open-rules': ui.rulesOpen = true; renderModal(); break;
      case 'close-rules': ui.rulesOpen = false; renderModal(); break;
      case 'toggle-cine': meta.cineFast = !meta.cineFast; saveMeta(); renderModal(); break;
      case 'confirm-cancel': ui.confirm = null; renderModal(); break;
      case 'confirm-ok': {
        const fn = ui.confirm && ui.confirm.onOk;
        ui.confirm = null; renderModal();
        if (fn) fn();
        break;
      }
      case 'save-exit': saveRun(); G = null; resetUi(); render(); toast('💾 已存档，可在主菜单继续', 'info'); break;
      case 'clear-meta': {
        ui.confirm = { title: '清除局外解锁？', text: '会清空已觉醒的爱好、最佳录取和游玩局数（当前未完成的存档不受影响）。', okLabel: '清除', onOk: () => { meta = defaultMeta(); saveMeta(); render(); toast('已清除局外解锁', 'info'); } };
        renderModal();
        break;
      }
      case 'play-again': startNewRun(); break;
      case 'to-menu': G = null; resetUi(); render(); break;
      case 'primary': {
        if (!G || ui.rolling) break;
        if (!G.settled) {
          const r = F.settleRound(G, Math.random);
          if (r.ok) { handleEvents(r.events || []); ui.hoverIdx = null; if (G.phase !== 'result') { sysWeeklyCheck(); saveRun(); } render(); }
          else toast(r.error, 'error');
        } else {
          const r = F.nextRound(G, Math.random);
          if (r.ok) { handleEvents(r.events); ui.removeMode = null; ui.hoverIdx = null; if (G.phase !== 'result') saveRun(); render(); }
          else toast(r.error, 'error');
        }
        break;
      }
      case 'reroll': {
        if (!G) break;
        const r = F.rerollBoard(G, Math.random);
        if (r.ok) { handleEvents(r.events); ui.removeMode = null; ui.hoverIdx = null; ui.handSel = null; toast('🎟️ 重摇！盘面重新滚动落位', 'info', 1800); saveRun(); render(); }
        else toast(r.error, 'error');
        break;
      }
      case 'hand-pick': {
        if (!G || G.settled) break;
        ui.handSel = (ui.handSel === actEl.dataset.uid) ? null : actEl.dataset.uid;
        render();
        break;
      }
      case 'hand-discard': {
        if (!G || !ui.handSel) break;
        const dr = F.discardHandCard(G, ui.handSel);
        if (!dr.ok) { toast(dr.error, 'error'); break; }
        ui.handSel = null;
        toast('♻️ 正向牌已弃回牌库', 'info', 1800);
        afterAction();
        break;
      }
      case 'hand-redraw': {
        if (!G || G.settled) break;
        const rr = F.redrawHand(G, Math.random);
        if (!rr.ok) { toast(rr.error, 'error'); break; }
        ui.handSel = null;
        toast('🔁 手牌已重抽', 'info', 1800);
        afterAction();
        break;
      }
      case 'swap-from': {
        // V11 R11-1 高一换课两步：先选要换掉的课
        if (!G || G.stageId !== 'senior_y1' || G.settled) break;
        ui.swapFrom = actEl.dataset.id;
        render();
        break;
      }
      case 'swap-to': {
        // V11 R11-1 高一换课第二步：选换成的课
        if (!G || !ui.swapFrom || G.settled) break;
        const sr = F.swapCourse(G, ui.swapFrom, actEl.dataset.id);
        if (!sr.ok) { toast(sr.error, 'error'); break; }
        toast(`🗓 换课成功：${ui.swapFrom} → ${actEl.dataset.id}`, 'success', 2400);
        ui.swapFrom = null;
        afterAction();
        break;
      }
      case 'cell-sel': {
        // V11 R11-4：触屏常驻——点击外圈格 = 持久选中（再点取消）；handSel 模式走 cell-place
        if (!G || G.settled || (G.phase !== 'daily' && G.phase !== 'exam')) break;
        if (ui.handSel) break;
        const sidx = Number(actEl.dataset.cell);
        ui.selIdx = (ui.selIdx === sidx) ? null : sidx;
        render();
        break;
      }
      case 'cell-place': {
        // V11 R11-2：手牌放置模式——已选手牌 + 点击外圈空格 = 放置
        if (!ui.handSel || !G || G.settled || (G.phase !== 'daily' && G.phase !== 'exam')) break;
        const idx = Number(actEl.dataset.cell);
        const pr = F.placeHandCard(G, ui.handSel, idx);
        if (!pr.ok) { toast(pr.error, 'error'); break; }
        ui.handSel = null;
        afterAction();
        break;
      }
      case 'hand-undo': {
        // V11 R11-4：撤销最近一次放置（结算前零成本）
        if (!G || G.settled) break;
        const ur = F.undoPlaceHandCard(G);
        if (!ur.ok) { toast(ur.error, 'error'); break; }
        toast('↩ 已撤销最近一次放置', 'info', 1500);
        afterAction();
        break;
      }
      case 'toggle-heatmap': {
        ui.heatmap = !ui.heatmap;
        render();
        break;
      }
      case 'toggle-uipro': {
        meta.uiPro = !meta.uiPro;
        saveMeta();
        renderModal();
        break;
      }
      case 'toggle-remove': {
        if (!G || G.settled || G.awaitingOffer || ui.rolling) break;
        const src = actEl.dataset.source;
        if (ui.removeMode === src) { ui.removeMode = null; render(); break; }
        if (src === 'sticker' && G.consumables.sticker <= 0) { toast('没有错题订正贴了（小卖部 25 学习点/张）', 'error'); break; }
        if (src === 'method' && G.usedClearing) { toast(G.phase === 'exam' ? '错题本本场已经用过了' : '错题本本局已经用过了', 'error'); break; }
        ui.removeMode = src;
        render();
        break;
      }
      case 'remove-pick': {
        if (!G || !ui.removeMode) break;
        const uid = actEl.dataset.uid;
        if (ui.removeMode === 'sticker') {
          const r = F.useSticker(G, uid);
          if (r.ok) {
            handleEvents(r.events);
            const def = poolDefOf(G, r.events[0].id);
            toast(`🩹 错题订正贴：已把「${def.icon} ${def.name}」从池里永久移除`, 'success', 2400);
            afterAction();
          } else toast(r.error, 'error');
        } else if (ui.removeMode === 'method') {
          const r = F.useMethodClear(G, uid, Math.random);
          if (r.ok) {
            handleEvents(r.events);
            const def = poolDefOf(G, r.events[0].from);
            toast(`📕 错题本：已把「${def.icon} ${def.name}」从池里永久移除`, 'success', 2400);
            afterAction();
          } else toast(r.error, 'error');
        }
        break;
      }
      case 'draw': {
        if (!G || ui.rolling || G.settled) break;
        if ((G.weeklyDraws || 0) <= 0) { toast('本周免费抽取已用完，可花积分再抽', 'error'); break; }
        const r = F.drawBehaviorPick(G, Math.random);
        if (r.ok) { G.weeklyDraws -= 1; handleEvents([r.event]); afterAction(); }
        else if (r.needReplace) { G.pendingPick = { kind: 'draw' }; render(); toast(r.error, 'error'); }
        else toast(r.error, 'error');
        break;
      }
      // V11 R11-6：付费再抽已砍（免费 3 抽/周，输入端不征税）；draw-replace 池满替换保留
      case 'draw-replace': {
        if (!G || !G.pendingPick) break;
        const r3 = F.completeDrawReplace(G, actEl.dataset.uid, Math.random);
        if (r3.ok) { handleEvents([r3.event]); afterAction(); }
        else toast(r3.error, 'error');
        break;
      }
      case 'quest-accept': {
        if (!G || !G.questOffer) break;
        const r4 = F.acceptQuest(G, actEl.dataset.id);
        if (r4.ok) { handleEvents(r4.events); afterAction(); }
        else toast(r4.error, 'error');
        break;
      }
      case 'quest-reject': {
        if (!G || !G.questOffer) break;
        const r5 = F.rejectQuest(G);
        if (r5.ok) { handleEvents(r5.events); afterAction(); }
        break;
      }
      case 'prep-sprint': {
        if (!G || G.phase !== 'exam') break;
        const r6 = F.usePrepSprint(G, actEl.dataset.subject);
        if (r6.ok) { handleEvents(r6.events); afterAction(); }
        else toast(r6.error, 'error');
        break;
      }
      case 'use-lockticket': {
        if (!G) break;
        const r7 = F.useLockTicket(G);
        if (r7.ok) { handleEvents(r7.events); afterAction(); }
        else toast(r7.error, 'error');
        break;
      }
      case 'open-methods': ui.methodsOpen = true; renderModal(); break;
      case 'close-methods': ui.methodsOpen = false; renderModal(); break;
      case 'toggle-equip': {
        const id = actEl.dataset.id;
        const worn = meta.equippedMethods.includes(id);
        if (worn) meta.equippedMethods = meta.equippedMethods.filter(x => x !== id);
        else {
          if (meta.equippedMethods.length >= meta.equipSlots) { toast(`佩戴槽已满（${meta.equipSlots}），先卸下一个`, 'error'); break; }
          meta.equippedMethods.push(id);
        }
        saveMeta();
        renderModal();
        break;
      }
      case 'open-shop': {
        if (!G) break;
        G.shop = { open: true, afterRound: G.round };
        render();
        break;
      }
      case 'bag-stash-pick': {
        if (!G) break;
        ui.bagPlacing = actEl.dataset.id;
        ui.bagRot = 0;
        render();
        break;
      }
      case 'bag-place': {
        if (!G || !ui.bagPlacing) break;
        const r8 = F.placeBagItem(G, ui.bagPlacing, Number(actEl.dataset.x), Number(actEl.dataset.y), ui.bagRot);
        if (r8.ok) {
          G.bagStash = (G.bagStash || []).filter(z => z !== ui.bagPlacing);
          ui.bagPlacing = null;
          syncMetaFromState();
          saveRun();
          render();
        } else toast(r8.error, 'error');
        break;
      }
      case 'bag-rotate': {
        if (!G) break;
        const p = G.bag.placed.find(pp => pp.id === actEl.dataset.pid);
        if (!p) break;
        const oldRot = p.rot;
        p.rot = p.rot ? 0 : 1;
        const d = F.BAG_EQUIPS[p.id];
        const ew = p.rot ? d.h : d.w, eh = p.rot ? d.w : d.h;
        const size = F.bagSize(G);
        let bad = p.x + ew > size.w || p.y + eh > size.h;
        if (!bad) {
          const occ = new Set();
          for (const q of G.bag.placed) { if (q === p) continue; for (const [cx, cy] of F.equipCells(q).cells) occ.add(cx + ',' + cy); }
          for (let dy = 0; dy < eh && !bad; dy++) for (let dx = 0; dx < ew; dx++) if (occ.has((p.x + dx) + ',' + (p.y + dy))) { bad = true; break; }
        }
        if (bad) { p.rot = oldRot; toast('旋转后放不下，已保持原方向', 'error', 1800); }
        syncMetaFromState(); saveRun(); render();
        break;
      }
      case 'bag-remove': {
        if (!G) break;
        const r9 = F.removeBagItem(G, actEl.dataset.pid);
        if (r9.ok) {
          G.bagStash = G.bagStash || [];
          G.bagStash.push(r9.item.id);
          syncMetaFromState(); saveRun(); render();
        } else toast(r9.error, 'error');
        break;
      }
      case 'stage-skip': stopStage(); break;
      case 'close-shop': {
        if (!G) break;
        const r = F.closeShop(G, Math.random);
        if (r.ok) { handleEvents(r.events); afterAction(); }
        else toast(r.error, 'error');
        break;
      }
      case 'buy': {
        if (!G) break;
        const id = actEl.dataset.item;
        const r = F.buyItem(G, id);
        if (r.ok) {
          handleEvents(r.events);
          const def = F.ITEMS[id] || F.BAG_EQUIPS[id];   // P0-2 修：装备类在 BAG_EQUIPS（商店两表混卖，此前买装备 def.name 必抛断链）
          if (id === 'spring') toast('🚌 春游：心情 +20，压力 -10；本日常局课时产出 -10%', 'success', 3000);
          else if (id === 'energy') toast('🥤 能量饮料：效率 +10，持续 2 回合', 'success', 2200);
          else if (id === 'sticker') toast('🩹 错题订正贴 +1', 'success', 1800);
          else if (id === 'reroll') toast('🎟️ 重摇券 +1', 'success', 1800);
          else if (id === 'xueba') { /* 学会/升级方法由 methodLearn / methodUp 事件提示 */ }
          else if (id === 'lockticket') toast('🔒 锁定券 +1（右栏可使用）', 'success', 2200);
          else toast(`🛒 已购买「${def.name}」`, 'success', 2000);
          saveRun(); render();
        } else toast(r.error, 'error');
        break;
      }
      case 'sell': {
        if (!G) break;
        const id = actEl.dataset.item;
        const r = F.sellItem(G, id);
        if (r.ok) { toast(`已卖出「${F.ITEMS[id].name}」，返还 ${r.refund} 积分`, 'info', 2200); saveRun(); render(); }
        else toast(r.error, 'error');
        break;
      }
      case 'move-item': {
        if (!G) break;
        const id = actEl.dataset.item, dir = Number(actEl.dataset.dir);
        const r = F.moveItem(G, id, dir);
        if (r.ok) { saveRun(); render(); }
        break;
      }
      default: break;
    }
  }

  function onMouseOver(e) {
    if (!G || ui.rolling || G.settled || (G.shop && G.shop.open) || ui.rulesOpen || ui.confirm || G.awaitingOffer || G.awaitingHabitOffer) return;
    if (G.phase !== 'daily' && G.phase !== 'exam') return;
    const cellEl = e.target.closest ? e.target.closest('[data-cell]') : null;
    if (!cellEl) return;
    const from = e.relatedTarget && e.relatedTarget.closest ? e.relatedTarget.closest('[data-cell]') : null;
    if (cellEl === from) return;
    const idx = Number(cellEl.dataset.cell);
    if (ui.hoverIdx === idx) return;
    ui.hoverIdx = idx;
    updatePreviewForCell(idx);
  }
  function onMouseOut(e) {
    if (!G) return;
    const cellEl = e.target.closest ? e.target.closest('[data-cell]') : null;
    if (!cellEl) return;
    const to = e.relatedTarget && e.relatedTarget.closest ? e.relatedTarget.closest('[data-cell]') : null;
    if (to) return;
    ui.hoverIdx = null;
    updatePreviewDefault();
  }

  // ============ 启动 ============
  document.addEventListener('click', onClick);
  document.addEventListener('keydown', e => { if (e.key === 'Escape' && ui.epilogue && ui.epilogue.shown) finishEpilogue(); });
  document.addEventListener('mouseover', onMouseOver);
  document.addEventListener('mouseout', onMouseOut);
  render();
})();
