/* 汇总 web/data/*.json → data/bundle.js（window.FMR_DATA），供 file:// 直开时 engine.js/app.js 读取。
 * Node 侧直接 require json，两侧数据一致；改 json 后必须重跑：node tools/sync_data.js
 */
const fs = require('fs');
const path = require('path');

const DATA_DIR = path.join(__dirname, '..', 'data');
const OUT = path.join(DATA_DIR, 'bundle.js');

const files = fs.readdirSync(DATA_DIR).filter(f => f.endsWith('.json')).sort();
// 键名 = camelCase 文件名（system_lines.json → systemLines），与 engine.js Node require 映射一致
const camelize = (s) => s.replace(/_([a-z])/g, (_, c) => c.toUpperCase());
const parts = files.map(f => {
  const key = camelize(f.replace(/\.json$/, ''));
  const raw = fs.readFileSync(path.join(DATA_DIR, f), 'utf8');
  JSON.parse(raw); // 校验合法性
  return `  ${key}: ${raw.trim()}`;
});
const body = `/* 自动生成：node tools/sync_data.js —— 勿手改，源文件在 data/*.json */\nwindow.FMR_DATA = {\n${parts.join(',\n')}\n};\n`;
fs.writeFileSync(OUT, body, 'utf8');
console.log(`bundle.js written: ${files.length} data files -> ${OUT}`);
