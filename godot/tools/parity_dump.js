/* T2 parity 对照 oracle（Node 侧，读冻结的 web/ 引擎，不改动 web/ 任何文件）
 * 用法：node godot/tools/parity_dump.js [runs]
 * 输出格式：seed|policy|stageId:tier,...|endingId|lifeScore
 * 与 Godot `--script res://tools/parity_dump.gd` 输出逐行 diff 必须为空。
 */
const path = require('path');
const root = path.resolve(__dirname, '..', '..');
const { playLife } = require(path.join(root, 'web', 'tools', 'sim_v9.js'));

const runs = Number(process.argv[2] || 20);
for (let i = 0; i < runs; i++) {
  const seed = 5000 + i * 91;
  for (const policy of ['smart', 'random']) {
    const r = playLife(seed, policy);
    const stages = r.stages.map(s => `${s.stageId}:${s.tier}`).join(',');
    const ending = r.ending ? r.ending.id : '-';
    const life = r.ending ? r.ending.lifeScore : '-';
    console.log(`${seed}|${policy}|${stages}|${ending}|${life}`);
  }
}
