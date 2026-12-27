// 分布矩阵：5 策略 × N seeds，结局分布 + ≥5% 统计
const path = require('path');
const { playLife } = require('./sim_v9.js');
const seeds = Number(process.argv[2] || 25);
const total = {};
const byPolicy = {};
let n = 0;
for (const policy of ['smart', 'random', 'grind', 'workaholic', 'mid']) {
  const dist = {};
  for (let i = 0; i < seeds; i++) {
    const r = playLife(5000 + i * 91, policy);
    const id = r.ending ? r.ending.id : '(none)';
    dist[id] = (dist[id] || 0) + 1;
    total[id] = (total[id] || 0) + 1;
    n++;
  }
  byPolicy[policy] = dist;
  console.log(policy.padEnd(11), JSON.stringify(dist));
}
console.log('--- TOTAL n=' + n + ' ---');
const sorted = Object.entries(total).sort((a, b) => b[1] - a[1]);
for (const [id, c] of sorted) console.log(String(c).padStart(4), ((c / n) * 100).toFixed(1).padStart(5) + '%', id);
console.log('>=5% endings:', sorted.filter(([, c]) => c / n >= 0.05).length);
