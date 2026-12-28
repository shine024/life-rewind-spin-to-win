// V12 R12-2 结局可达性矩阵验收：13 结局逐个构造最小 state，断言 computeEnding 返回对应 id
// 用法：node web/tools/probe_matrix.js（「18 格可达」门的实质验收：矩阵结构 + 判定链全路径覆盖）
const path = require('path');
const PROJ = path.join(__dirname, '..', '..');
const F = require(path.join(PROJ, 'web', 'engine.js'));

let pass = 0, fail = 0;
function endingOf(over) {
  const meta = F.defaultMeta();
  const { state } = F.createRun(meta, () => 0.5);
  state.stageId = 'senior_y3';
  state.stageAfter = 'ending';
  // 基底：健康、无负面、普通本科
  state.stats = { stamina: 80, brain: 70, mood: 70, stress: 30, efficiency: 60 };
  state.hobbies = ['run'];
  state.counters.classBond = 0;
  state.burnout = 0;
  state.negativeHabits = [];
  state.retainedThisLife = 0;
  state.track = ['physics', 'chemistry', 'biology'];
  for (const sid of F.SUBJECT_IDS) state.exp[sid] = 700; // A 档（academic 72+）
  state.makeupBail = false;
  Object.assign(state, over.over || {});
  state.result = Object.assign({ tier: { id: 'u_putong', rank: 1, name: '普通本科' }, examSubjects: ['chinese', 'math', 'english'], scores: {}, full: 3000, knowledge: {}, habits: state.habits, negativeHabits: [], stats: state.stats, hobbies: state.hobbies }, over.result || {}, (over.over || {}).result || {});
  if ((over.over || {}).exp) for (const k of Object.keys(over.over.exp)) state.exp[k] = over.over.exp[k]; // 覆盖科目
  for (const sid of F.SUBJECT_IDS) if (!(sid in state.exp)) state.exp[sid] = 700; // assign 丢掉的基底科目补回
  return F.computeEnding(state, Object.assign({ life: 1 }, over.meta || {}, (over.over || {}).meta || {}));
}
function expect(id, over, note) {
  const e = endingOf(over);
  if (e.id === id) { pass++; console.log(`PASS  ${id} 可达 ✓ ${note || ''}（lifeScore=${e.lifeScore}）`); }
  else { fail++; console.log(`FAIL  ${id} 期望但得 ${e.id}（lifeScore=${e.lifeScore}）${note ? ' ' + note : ''}`); }
}

// 13 结局逐一构造
expect('burnoutTop', { over: { burnout: 4, negativeHabits: ['chatter', 'doubt'], stats: { stamina: 30, brain: 80, mood: 40, stress: 80, efficiency: 60 } }, result: { tier: { id: 'u_top', rank: 4, name: '顶尖名校' } } }, '顶尖+透支（功成身病）');
expect('layoff', { over: { burnout: 4, negativeHabits: ['chatter', 'doubt'], stats: { stamina: 30, brain: 80, mood: 40, stress: 80, efficiency: 60 } }, result: { tier: { id: 'u_985', rank: 3, name: '985/211' } } }, '985+透支（裁员信）');
expect('layoff', { over: { burnout: 4, negativeHabits: ['chatter', 'doubt'], stats: { stamina: 30, brain: 80, mood: 40, stress: 80, efficiency: 60 } }, result: { tier: { id: 'u_zhongdian', rank: 2, name: '重点本科' } } }, '重点+透支（B34 新路径）');
expect('smallJoy', { over: { stats: { stamina: 80, brain: 70, mood: 70, stress: 30, efficiency: 60 }, habits: ['sleep', 'notes', 'morning', 'listen'] } }, '普通+健康+4 习惯');
expect('relapse', { over: { retainedThisLife: 2 } }, '留级 ≥2（肄业档）');
expect('burnoutDead', { over: { burnout: 4, negativeHabits: ['chatter', 'doubt'], stats: { stamina: 30, brain: 70, mood: 45, stress: 70, efficiency: 50 } } }, '透支+普本（普通社畜版）——B15 平衡微调新增');
expect('zhuanke', { over: { makeupBail: true, result: { tier: { id: 'u_fail', rank: 0, name: '未过' } } } }, '高考补考不过保底专科');
expect('judge', { over: { meta: { highUniRuns: 2 }, result: { tier: { id: 'u_top', rank: 4, name: '顶尖名校' } } } }, '多世顶尖（判官好评）');
expect('perfect', { over: { habits: ['sleep', 'notes', 'morning', 'listen', 'homework', 'handup'], result: { tier: { id: 'u_top', rank: 4, name: '顶尖名校' } } } }, '顶尖+高学力+6 习惯+稳定');
expect('intl', { over: { exp: { english: 730 }, result: { tier: { id: 'u_intl', rank: 4, name: '国际名校' } } } }, '国际+英语 S+爱好');
expect('specialty', { over: { result: { tier: { id: 'u_teyi', rank: 2, name: '艺术/体育院校' } }, stats: { stamina: 80, brain: 70, mood: 70, stress: 30, efficiency: 60 } } }, '艺体校+体力 70');
expect('comeback', { over: { result: { tier: { id: 'u_985', rank: 3, name: '985/211' } }, meta: { schoolJump: true }, habits: ['sleep', 'notes', 'morning', 'listen'] } }, '985+逆袭+4 习惯');
expect('balanced', { over: { result: { tier: { id: 'u_zhongdian', rank: 2, name: '重点本科' } }, hobbies: ['reading', 'sports'], habits: ['sleep', 'notes', 'morning', 'listen'] } }, '重点+平衡性格（reading+sports 组合推导）');
expect('ordinary', { over: {} }, '普通本科基线');

console.log(`\n==== R12-2 结局可达性矩阵（13 结局 / ${pass + fail} 用例）: ${pass} PASS / ${fail} FAIL ====`);
process.exit(fail ? 1 : 0);
