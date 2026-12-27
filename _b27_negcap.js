// B27 平衡旋钮：负向每周落位上限 1（双侧镜像）
const fs = require('fs');

// web
let s = fs.readFileSync('web/engine.js', 'utf8').replace(/\r\n/g, '\n');
const o = `    for (const card of pool) {
      const idx = isNegCard(card) ? nextEmpty(byNeg, ni) : nextEmpty(byPos, pi);
      if (idx == null) break;`;
const n = `    let negLanded = 0; // B27 平衡旋钮：负向每周最多落 1 张，多出的留在池里（可被订正贴/错题本清除）
    for (const card of pool) {
      if (isNegCard(card)) {
        if (negLanded >= 1) continue;
        negLanded++;
      }
      const idx = isNegCard(card) ? nextEmpty(byNeg, ni) : nextEmpty(byPos, pi);
      if (idx == null) break;`;
if (s.split(o).length - 1 !== 1) { console.error('FAIL web', s.split(o).length - 1); process.exit(1); }
s = s.replace(o, n);
fs.writeFileSync('web/engine.js', s, 'utf8');
console.log('web neg-cap in');

// gd
let g = fs.readFileSync('godot/scripts/engine.gd', 'utf8').replace(/\r\n/g, '\n');
const og = `	for card in pool:
		var def2: Dictionary = ANSWER_BEHAVIORS.get(str(card.id), {}) if state.phase == "exam" else BEHAVIORS.get(str(card.id), {})
		var is_neg2: bool = (str(def2.get("kind")) == "negative") if state.phase == "exam" else (not def2.get("positive", false))
		var idx = null
		if is_neg2:
			while ni < by_neg.size() and taken.has(by_neg[ni]):
				ni += 1`;
const ng = `	var neg_landed := 0 # B27 平衡旋钮：负向每周最多落 1 张，多出的留在池里（可被订正贴/错题本清除）
	for card in pool:
		var def2: Dictionary = ANSWER_BEHAVIORS.get(str(card.id), {}) if state.phase == "exam" else BEHAVIORS.get(str(card.id), {})
		var is_neg2: bool = (str(def2.get("kind")) == "negative") if state.phase == "exam" else (not def2.get("positive", false))
		if is_neg2:
			if neg_landed >= 1:
				continue
			neg_landed += 1
		var idx = null
		if is_neg2:
			while ni < by_neg.size() and taken.has(by_neg[ni]):
				ni += 1`;
if (g.split(og).length - 1 !== 1) { console.error('FAIL gd', g.split(og).length - 1); process.exit(1); }
g = g.replace(og, ng);
fs.writeFileSync('godot/scripts/engine.gd', g, 'utf8');
console.log('gd neg-cap in');
