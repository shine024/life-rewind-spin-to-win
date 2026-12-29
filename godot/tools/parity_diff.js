// V10.2 Task 8 parity 归一化 diff（清 CRLF + 数字 .0 尾归一化 + 逐行全等）
// [V10 起冻结] web V9 语义冻结：V10 全随机盘面为 Godot 独占语义，两侧输出不再要求相等；
// 本文件保留仅供 V9 历史对照，不作验收门（见 docs/v10_parity_baseline.md）。
// 用法：node parity_diff.js node.txt godot.txt
const fs = require('fs');
const [,, nodePath, godotPath] = process.argv;
if (!nodePath || !godotPath) { console.error('usage: node parity_diff.js node.txt godot.txt'); process.exit(2); }
const norm = (p) => fs.readFileSync(p, 'utf8')
  .replace(/\r\n?/g, '\n')                    // godot 控制台 CRLF
  .split('\n')
  .filter(l => /^[0-9]/.test(l))              // 只留数据行（seed|policy|...）
  .map(l => l.replace(/([0-9])\.0(?![0-9])/g, '$1')); // 5.0 → 5（不动 5.05）
const a = norm(nodePath), b = norm(godotPath);
console.log(`node 行数=${a.length}  godot 行数=${b.length}  (期望各 = runs×2)`);
let bad = 0;
const n = Math.max(a.length, b.length);
for (let i = 0; i < n; i++) {
  if (a[i] !== b[i]) {
    bad++;
    if (bad <= 10) { console.log(`DIFF line ${i + 1}:\n  node : ${a[i]}\n  godot: ${b[i]}`); }
  }
}
console.log(bad === 0 ? `PARITY ${n}/${n} 全等 ✓` : `PARITY 失败 ${bad}/${n} 行不等 ✗`);
process.exit(bad === 0 ? 0 : 1);
