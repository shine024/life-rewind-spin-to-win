# V13 批 4:选校/结局卡片化 + 徽章挂 UI + methodBeat 定位(纯接线批)报告

日期 2026-12-31 ｜ 分支 **shine024/cards-b4**(基座 = main 275f1bc,批 3 平衡终态+文案天口径) ｜ 性质 = UI/展示层接线:**零引擎机制改动、零平衡改动、常量区零触碰**

## 〇、交付清单

| 件 | 内容 |
|---|---|
| `godot/scripts/ui/ending_card_map.gd`(新) | 结局卡面映射表(theater_scene_map 模式):13 id 注册/情绪色表 13 色/`ending_card_texture` 回退加载器 |
| `godot/scripts/ui/habit_badge_map.gd`(新) | 徽章映射表:13 族注册/slug 小写化规则/3 档路径/`badge_texture` 回退加载器 |
| `godot/scripts/ui/main_ui.gd`(改) | 三处接线:选校卡(T4.1)/结局三段卡(T4.2)/习惯徽章两展示位;preload 纪律同既有 |
| `godot/tools/verify_v13_batch4.gd`(新) | 314 断言:§A 映射静态/§B methodBeat 嵌套/§C 选校卡/§D 结局卡/§E 徽章;支持 `-- --capture` 窗口截图 |
| `godot/tools/probe_matrix_v11.gd`(改) | perfect fixture 六科 A→S 档(基座预存在挂适配,见 §五) |
| `godot/ui_review/batch4_{school_cards,ending_card,badges}.png` | 窗口截图三帧(选校卡/结局卡/徽章位) |

## 一、T4.1 选校卡片化

计划 v2(docs/superpowers/plans/2026-12-30-v12-day-loop-implementation.md §T4.1)落地:「6 档高中卡:入学门槛/校风描述/可得物品,数据驱动渲染」。

- **数据零扩充**:engine `school_options()` 现有输出已含全部卡字段(id/name/icon/rank/need/total/eligible/meetScore/bonus/feature/gives/bailed)——tiers.json 每档本带 `gives`(可得物品),计划设想的「school_options 字段扩充」实际不需要,engine 未动。
- **卡面结构**(`_school_card`):头行(icon+校名+档位星 ★×rank+达标 tag)→ 🎓 入学门槛行(总分线+tiers.json req 可读缺口,复用 `_school_req_text`)→ 🌿 校风行(feature+`_bonus_readable`)→ 🎒 可得物品行(gives 直列)→ 报考按钮。
- **tag/门槛行去重**:分数过线但 req 未达的卡,tag 只报状态「✗ 分数已过线(X ≥ Y),门槛未达 ↓」,缺口细节归门槛行单处展开(首版 tag+门槛行双处重复,已收敛)。
- **交互契约逐条保留**(verify_secondary_ui._school_bail / 旧链依赖):报考/`🛟 保底报考` 按钮文字、layer `pick`/`confirm` meta、确认报考流转、未达标按钮 disabled。新增选中态红框(`_school_mark_pick`,卡 meta `idle_border` 回落)。
- 保底链:makeupBail 流仅 s_putong 可报、按钮 `🛟 保底报考`——§C 断言。
- 截图:`godot/ui_review/batch4_school_cards.png`(850 分局 6 卡,达标/未达/缺口三态同屏)。

## 二、T4.2 结局卡片化

13 结局各挂 16:9 卡面(art_prod/endings,1028×578,男主参考脸版)+按结局定情绪色,接入结局流。

- **落点 = EndingLayer 结局报告页顶部「尾声三段卡」区**(每世结局必经页;计划 T4.2 原文「epilogue 三段卡(文字 methodBeat+简图+前世对照行,meta 零新键)」三要素全落地):
  1. **简图**:TextureRect 16:9(KEEP_ASPECT_COVERED),外框 PanelContainer 边框=情绪色;
  2. **methodBeat 文字拍**:读引擎 `Game.epilogue_beats()`(第 4 拍,引擎契约 4 拍+methodBeat 插位+回响末拍=6 拍),零写死;
  3. **前世对照行**:同源末拍「现世回响」。
- **情绪色 13 色**(量产批 2 报告 §二逐结局定调 → `MOOD_COLORS`):perfect 暖金/comeback 逆光暖橙/balanced 夕阳/specialty 追光金/intl 蓝天/ordinary 暖褐/zhuanke 阴天灰蓝/relapse 冷灰/judge 紫金/burnoutTop 金蓝对撞/layoff 冷雨蓝灰/smallJoy 暖黄/burnoutDead 烛光灰褐;未注册 id 走 `MOOD_FALLBACK`。
- **回退链**(theater_scene_map 做法):`ending_card_texture` 先查 id 注册表→`ResourceLoader.exists`→load,任一失败返回 null→UI 卡框整块隐藏,既有 ART_MAP emoji 行(旧链)原样保留,**不因缺图断流程**;文字拍独立跟随 beats 数据(缺图不连带)。
- **轮回许可查看视图(certificate_view)决策**:该视图显示历史合格世,而引擎 epilogue_beats() 只读 lastEnding(可能是其后新一世)——为免错世文案,此视图只挂卡面简图(卡面按 cert.ending.id 取图,自洽),文字拍隐藏。§D 双分支断言。
- **尾声幕(EpilogueLayer film)不动**:其训练叙事文案(判官合卷/培训结业)是独立文案线,非 endings.json 尾声数据;混排会拉长自动流程并碰 verify_main_v14 时序——三段卡落结局报告页即计划要素全量,登记此取舍。
- 截图:`godot/ui_review/batch4_ending_card.png`(relapse 局:冷灰卡面+灰蓝情绪框+methodBeat 错题本(三刷法) 替换+现世回响行+emoji 旧链并存)。

## 三、习惯徽章挂 UI

豪华版全族×3 档(art_prod/badges 39 张,萌芽→成型→本能)接入两处习惯徽章展示位:

1. **MethodsLayer 习惯栏 chips**(`_habit_chip`):已点亮正向习惯 chip 头部挂 20×20 徽章图(TextureRect KEEP_ASPECT_CENTERED);悬停追加档位行「徽章 · 本能(Lv3):<tierDescs[lv-1]>」——档名读映射表,档位文案读 habits.json(引擎数据,零写死)。
2. **Supervision 盘外驱动习惯槽 chips**(`_driver_chips_refresh`):Button.icon 挂徽章(icon_max_width 16),文字去重 emoji;缺图回退 emoji 旧文案。
- **档位数据源**:引擎 `F.habit_lv_of(state,id)`(1-3,只读);未点亮积累中习惯与负面习惯无徽章(负面族不在 39 张内)→emoji 默认框。
- **映射表独立常量文件**(`habit_badge_map.gd`,theater_scene_map 模式):slug 统一 `to_lower()`(量产批 2 文件名纪律:eveningReview→eveningreview/digitalDetox→digitaldetox,报告原话「已修正 slug 小写化」);未注册族/缺文件/加载失败→null→emoji 默认框。
- **登记**:「成就徽章展示位」——godot 无成就面板(achievements.gd=Steamworks 骨架,文件头注明「本批不接线」),徽章展示位=上述两处习惯位;成就面板实装批另接(骨架注释已指路 game.gd finalize 打点位)。
- 截图:`godot/ui_review/batch4_badges.png`(listen Lv3 金边本能徽章/eveningreview Lv2 成型/digitaldetox Lv1 萌芽/ghost_family 未注册回退/熬夜成瘾负面红,同屏)。

## 四、methodBeat 嵌套位置定位(遗留钉子)

**位置线索**(art-prod 量产批 2 报告 §六.1,plaice worktree `art-prod/量产批2报告_20261230.md`):「结局卡 methodBeat 嵌套字段未取到(顶层 None)——若制作人要求卡面含方法论彩蛋语义,需指明字段位置」。

**定位结论**:

| | 位置 | 结果 |
|---|---|---|
| 前(批 2 美术管线误读) | `endings.json → endings.<id>` **顶层** | 取 None → 结局卡语义改用 name+text 定调 |
| 后(实际唯一嵌套位) | `endings.json → endings.<id>.epilogue.methodBeat` | 13/13 在库;引擎读取点 = `game.gd epilogue_beats()` 的 `eps.get("methodBeat")`(B37 E1 起按序双 %s 替换方法名/Lv 名,插第 4 拍) |

- **数据零搬动**:引擎/verify_edu_v12 E11 一直按嵌套位读写,数据本在正确位,错的只是批 2 提取脚本的读取层级——钉子的「落正确嵌套位」=定位结论入库+断言固化,无需改 data。
- **固化**:verify_v13_batch4 §B 逐结局双断言(顶层无 `methodBeat` + `epilogue.methodBeat` 非空 + beats=4 拍)+引擎渲染契约断言(6 拍/方法名替换/无残留占位符/末拍现世回响)。
- **本批消费**:T4.2 三段卡第 2 段即按此嵌套位经引擎渲染——批 2 报告设想的「卡面方法论彩蛋语义」由此落地(卡面下 methodBeat 行)。
- 附:relapse 模板为单 %s(只替换方法名,无 Lv 名位),引擎替换器天然兼容,断言按「无残留占位符」口径。

## 五、验收

### 5.1 新脚本 verify_v13_batch4(314 断言 0 失败)

```
scratch=$(mktemp -d "${TMPDIR:-/tmp}/godot-batch4.XXXXXX")
APPDATA=$(cygpath -am "$scratch") Godot --headless --path godot --script res://tools/verify_v13_batch4.gd          # 314/0
APPDATA=$(cygpath -am "$scratch2") Godot --path godot --script res://tools/verify_v13_batch4.gd -- --capture       # 314/0 + 3 帧
```

§A 映射静态(13 卡面存在+1028×578 逐张+情绪色命中+徽章 39 张逐条+camelCase slug+回退 null) / §B methodBeat 嵌套位(§四) / §C 选校卡(6 卡渲染逐行+按钮契约+确认流转进高中+保底链) / §D 结局卡(三段卡+情绪框+缺图回退+许可视图) / §E 徽章(两展示位档位图+悬停档位行+未注册族回退)。

**Harness 注记**(--script 模式 autoload 实测,修正 verify_ui_flow 旧注释的认知):Godot 4.5 `--script` 模式下 project.godot 的 autoload **实际已实例化**,手动再挂同名节点会被改名而形成双实例——本脚本直接取用 root/Game(与 verify_secondary_ui 实际路径相同);首跑曾因手动双实例分叉状态暴露此坑。

### 5.2 全链回归(17 件全绿,隔离 APPDATA 逐脚本)

| 脚本 | 结果 |
|---|---|
| config / save / content / legacy_save / achievements / title | 全部通过 ✓ |
| day_v13 / edu_v12 / board_v11 / exam_b_v13 | 63/0 · 46/0 · 43/0 · 50/0 |
| theater_stage | ALL PASS |
| probe_matrix_v11 | **14/0**(适配后,见下) |
| full_life | 全部通过 ✓(毒舌 3028 次内含) |
| main_v14 | 全部通过 ✓ exit=0(干净 APPDATA) |
| secondary_ui / training_reincarnation | 115/0 · 92/0(fresh 前缀 APPDATA) |
| **verify_v13_batch4(新)** | 314/0 |

**probe_matrix_v11 perfect fixture 适配登记(基座预存在,非本批引入)**:275f1bc 干净检出复现同一 FAIL(perfect 期望得 ordinary,lifeScore=86.0 确定性复现)——批 3 `PERFECT_ACAD_GATE` 45→75 终态后,该 fixture 基底六科 A 档(exp 700→idx5)academic=72<75 落 ordinary;批 3 适配了 E7/training/main_v14/full_life 四件但 probe_matrix perfect 案未随门值同步。修法=测试面夹具六科升 S 档(730→idx6,academic≈81.6),链路语义不动,同批 3 验收脚本适配先例;引擎常量零触碰。

### 5.3 截图目检(3 帧入库 godot/ui_review/)

- 选校卡:6 档卡同屏,达标绿/未达橙/缺口行、档位星、可得物品、保底态断言在 §C;tag 收敛后无双行重复。
- 结局卡:relapse 冷灰卡面+情绪框+methodBeat+现世回响+emoji 旧链并存,原结局档案行保留。
- 徽章位:3 族 3 档徽章图+未注册回退+负面红 chip 同屏,金边 Lv3 递进可辨。

## 六、红线自检

- engine.gd/game.gd/常量区/data/*.json **零改动** ✓(git status 仅 main_ui.gd+probe_matrix fixture+新文件;verify_config 字节门绿佐证 data 未动)
- web/ 零改动 ✓;art_prod 图像只引用不修改 ✓;`godot/assets/art_prod/**/*.import` 不入库(.gitignore 既有约定,git status 零 art_prod import) ✓
- rng 零触碰 ✓;新 UI 文案无节拍表述写死(methodBeat/档位文案均引擎/数据源直读) ✓
- V13 天口径延续:新增文案(入学门槛/校风/可得物品/徽章行)无周口径 ✓;ui_flow/main_v14 断言文案未回改 ✓
- 停止点:未合并 main ✓;未导 exe ✓(统一导出+双轮冒烟留主控合并后)

## 七、遗留/登记

1. 「可得物品」目前为 tiers.json gives 直列(物品名);物品图标化(items.json→art_prod/icons 44 张已产)未接——接线批候选,非本批范围。
2. 结局图鉴(title 结局图鉴格)仍 emoji;卡面素材已就绪,图鉴格挂图可作后续小批。
3. 成就面板(achievements.gd Steamworks 骨架)未接线,徽章展示位当前=习惯两处;骨架注释已登记打点位。
4. 尾声幕(EpilogueLayer)训练文案与 endings.json 尾声数据仍双线并存(取舍见 §二);如制作人要求尾声幕也播结局卡,需另行排期(涉及 main_v14 时序适配)。
5. verify_ui_flow 头部「--script 模式不加载 autoload」注释与 4.5 实测不符(autoload 已实例化,手动挂载=双实例风险)——本报告 §5.1 注记,旧脚本未动(其取用 root/Game 的写法实际正确)。
