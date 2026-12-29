/* T2 parity 对照 oracle（Node 侧，读冻结的 web/ 引擎，不改动 web/ 任何文件）
 * [V10 起冻结] web V9 语义冻结：V10 全随机盘面为 Godot 独占语义（owner 已解除 parity 约束），
 * Godot 侧不再与本工具输出断言相等；本文件保留仅供 V9 历史对照，不作验收门。
 * 用法：node godot/tools/parity_dump.js [runs]
 * 输出格式：seed|policy|stageId:tier,...|endingId|lifeScore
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
