# 交接文档 — V12 PC 版实施期

> 交接人：上一会话（2026-12-27）。工作树净，HEAD 见 §1。
> 历史文档：`docs/交接文档-V11实施期.md`（V10.2→V11 全程 §一~§十三，查旧账再翻）、`docs/UI评审报告-GPT6.md`（GPT-6 astra UI 评审全文）。

## 一、当前状态速览

- **仓库**：`F:\godot fair duet\create\Life Rewind Spin to Win`，分支 main，工作树净
- **HEAD**：`9710f8c`（R12-B27 核心机制变更：手牌制→转盘随机落位制）
- **主产品定位（制作人定调）**：**PC 版 = 主产品**，载体 = Godot 客户端（未来 Steam 发行）；web 版降级为「平衡验证母版 + 网页试玩」，两引擎 parity 纪律保持
- **线上试玩**：https://phasewar-spacebox-y8rj.zai.site （ZCode Sites，站点 id `2121224808290402304`，链接配置在 `.zcode-site.json`——**勿删勿入 stage**；重部署流程见 §6）
- **核心机制（B27 定调，制作人明确）**：**行为不是玩家摆放的，是转盘随机生成的**。手牌制已移除；玩家影响力 = 经营池子（定向抽取塞牌 / 订正贴·错题本清除负向 / 装备改写格子）

## 二、双引擎架构（改动必须双侧同步）

| 端 | 文件 | 角色 |
|---|---|---|
| web（oracle） | `web/engine.js`（引擎）/ `web/app.js`（UI）/ `web/style.css` / `web/data/*.json` | 数值与逻辑母版，parity 基准 |
| Godot（主产品） | `godot/scripts/engine.gd`（引擎镜像）/ `scripts/ui/main_ui.gd`（UI，代码构建 2300+ 行）/ `scripts/ui/board_cell.gd`（转盘格）/ `scripts/game.gd`（autoload 适配层）/ `scripts/parity.gd`（sim 镜像） | PC 客户端 |
| 数据三份 | `web/data/*.json` = `godot/data/*.json`（字节级一致）+ `web/data/bundle.js`（sync_data.js 生成） | 改数据必须三份同步 |

- **parity 纪律**：`node godot/tools/parity_dump.js N > w.txt` + `Godot --headless --path godot --script res://tools/parity_dump.gd -- N > g.txt` + `node godot/tools/parity_diff.js w.txt g.txt` → 必须全等。引擎双侧改动后必跑
- **sim 镜像**：`web/tools/sim_v9.js`（JS）与 `godot/scripts/parity.gd`（GD）逐字同步 rng 消耗

## 三、B18-B27 批次史（本会话全部成果）

| 批 | commit | 内容 |
|---|---|---|
| B19 | 34e91be | 装备 22→12 瘦身（R12-6 终版；hobby 觉醒字段继承） |
| B20 | 8227bcf | 档位经济重构（u_fall rank0/补考线/makeup r1 舍入 bug）+ sim 工具三修 |
| B22 | 4816e87 | 中考补考保底普高落地（e2e 曝光的软锁修复；schoolOptions bailed 字段） |
| B23 | bc9cb32 | UI P0（GPT-6 评审）：考试 NaN→—、选校卡 [object Object]→格式化、🛟徽章、去灰化、商城 ✕+滚动、390px sticky、点选文案、toast 清理 |
| B24 | 609bf50 | UI P1：知识等级折叠、日志 tone 前置、商城只显下一档+已拥有 chips、选科 n/3 预览、菜单三步循环、结局复盘折叠 |
| B25 | 46f906e | UI P2 务实版：emoji 回退字体链 + prefers-reduced-motion |
| B26/26b | 45f3174 + e544dfc | **PC 版首批**：轮盘三段式演出、F11/空格/Esc 键盘、选校镜像、hover、**单屏重排**（1280×720 网格：TopBar 56/Board 560×552/右栏 680×552/Dock 96；aspect=keep；格子 label 定尺寸墨字） |
| B27 | 9710f8c | **随机落位制**（见 §四） |
| B32 | 本批 | **宽幅教室小剧场**：CogView-4 生成满员教室全景资产（godot/assets/classroom_bg.png，黑板满员同学暖窗光无文字）+ 演出带重构宽幅舞台（背景 COVERED+暖压暗+演出叠层；小人/飘字/横幅/跳过全保留，verify 依赖 meta 不变）+ 结算流水卡退役（摘要并入舞台底行旁白、考试进度并入剧场头行「期末作答·已答 x 题·总分」）；右栏 4 卡一屏零滚动 |
| B33 | 本批 | **上线收口批**：①启动流硬伤修复——main_ui._ready 有档续玩/无档开新世（此前无 boot 流程，F5 直进空壳层，首启序章空标题同根因；序章层默认隐藏）②考试答题牌中文化（answers_cache 走 ANSWER_POOL，此前裸显 guess/review 英文 key）③进考试停结算演出残留 ④顶栏徽章化（B31 拍板：属性圆徽章数值角标+状态环越阈砖红发光/思考逻辑准备积分小金环/习惯金边·负面红边·佩戴蓝环方牌章，refresh 重建+悬停详情）⑤背包合并托盘（一件物品一整块 w×h 按 rot 互换、触出口绿描边、出口行发光凹槽、大 icon+名+尺寸）⑥习惯栏并入「方法·习惯」弹层+未解锁行老 bug 修复（cur.get Nil 整行中断）⑦游戏图标（CogView 转盘徽记 256px 去水印）+ config/version=1.0.0 + 启动屏纸色 ⑧最简音效 5 件（程序生成 wav：点击/结算钟/点亮琶音/负向闷响/轮盘棘轮，_button 统一点击音+结算钟+轮盘棘轮+横幅音）⑨截图工具修结算推进（此前 next_round 被「请先结算」挡死，pc_03/04 首次全真容）+ 考试/报告/选校中途帧 ⑩选项卡文案修（对齐 web：label+desc，此前误拼原始 fx 字典暴露内部结构）⑪规则与系统说明弹层（RulesLayer：⚙系统入口；此前 Godot 零玩法说明——十一节：核心循环/周回合/结算阈值/行为表/背包出口/习惯/负面/方法/考试/跨世/键盘，全部引擎表数据驱动零硬编码）⑫商城弹层审计帧 ⑬**Windows 导出链路打通**：export_presets.cfg 规范化（[preset.0.options] 节），release/LifeRewindSpinToWin.exe 97.9MB 嵌 PCK 单文件双轮导出+冒烟（236MB 常驻=引擎+资产+启动流全活）；web 试玩重部署（部署验证 200）；项目文件.md 增「R12 上线状态」节；最终验收：T1/T3/T6-T8/ui_flow 复跑全绿 + parity 40/40 全等 + 13 结局 13/13 可达 |
| B28 | 本批 | **结算逐格连锁演出**（幸运房东式）：引擎 `settleSteps`/`settle_steps` 双侧镜像纯读函数（`settle_round` 在 reclaim 前捕获 `state.lastSteps`）+ Godot 演出层 `settle_playback.gd`（点亮/弧线/飘字/进度角标/横幅，点击·空格跳过）+ 幽灵符号章（reclaim 清格后演出仍可见行为符号）；web UI 未接（后续镜像批次） |
| B29 | 本批 | **PC UI 质感批**（主会话截图迭代）：样式工厂 `_panel`（card/ink/bare 三变体，默认灰板退场）+ `_button` 三态（hover/按下/置灰）+ TopBar 墨框 chip 化（5 属性药丸/💰/🤔🧩🎒，越阈红显：体≤35·脑<30·情<30·压≥65）+ 右栏分区卡（事件/工单/池子/流水 + 金头演出带，高度预算收敛 28 PASS）+ 底栏墨框重排（去 B27 残留标签，主按钮红/绿语义）+ 序章居中叙事卡（眉题/金分隔/右下主按钮）+ 空格分区底色（外圈淡蓝/方法角淡金）；**bare 变体顺带修复覆盖层被 PanelContainer 铺排拉伸的历史 bug**；B29b 单屏纪律：右栏禁滚动条——任务卡无单折叠按钮行、池子 chips 封顶 8+「+N」尾标（点选态只列负向保可点）、流水摘要 3→2 行，worst-case（池 10/12+工单）截图确认零滚动；已知旧局限：`_pc_shot.gd` 的 pc_03/04 实为日常屏（工具导航未达考试/结局，B26 起如此，真实验收靠 verify_full_life） |

## 四、随机落位制（B27 新核心机制）

- **落位**：转盘旋转后，`landBehaviors`/`land_behaviors` 从池子取牌落外圈空格——**系统落位辅助**：负向落「邻接课时最少」格、正向/答题牌落「邻接最多」格（同类格内随机键排序保随机感；考试局答题牌优先贴题目）
- **平衡旋钮**（双侧镜像，实测有效）：负向每周落位上限 **2 张**（多出留池可清除）；burnout 心态判定 negN **≥3**（原 2）
- **分布终态**（5 策略×125）：ordinary 34.4 / smallJoy 21.6 / intl 9.6 / balanced 8.8 / zhuanke 8.8 / specialty 7.2 —— 6 结局 ≥5% + comeback/burnoutDead 4.8% 双近线
- **已删**：drawHand 调用链（函数定义保留防引用错）、web 手牌行、Godot 手牌 UI、sim/parity 放置块
- **涌现系统未动**：邻接点亮习惯 / 负向固化 / 方法领悟（解锁+顿悟）/ 装备替换格子

## 五、Godot 端 PC 特性（B26 系列）

- 轮盘三段式演出（`_board_spin_anim`）：乱序快闪 0.64s → 波浪 TRANS_BACK 弹回 1.49s 收
- **结算连锁演出**（B28，`settle_playback.gd`）：结算后逐格点亮 0.42s/步——金/红描边+格子脉冲 → 行为→课时贝塞尔弧线（`_draw`+tween_method）→ 飘字（tone 配色）→ 习惯●x/4·负面💢角标 → 💡点亮/💢固化横幅；行为步带幽灵符号章（结算 reclaim 清格，steps 自带 icon/name 还原观感）；跳过=点击盘面/Space/Enter（子节点先收键，不误触主按钮）；数据链：引擎 `state.lastSteps` → main_ui `_refresh` pkey 去重 → 演出完接 `_play_stage` 流水。截图复检：`_pc_shot_play.gd`（密采样 16 帧）
- 键盘（`_unhandled_input`）：F11 全屏 / 尾声 Esc 直通+Space·Enter 快进 / Esc 依层关弹层（**KeepLayer 特意剔除防跨世软锁**）/ Space·Enter 触发主按钮
- 单屏 1280×720：TopBar 56（属性分段+spacer+系统/背包）/ Board 560×552 / 右栏 680×552（ScrollContainer 兜底）/ Dock 96
- 截图工具：`godot/tools/_pc_shot.gd`（真实窗口渲染，产出 `godot/ui_review/pc_*.png`）——**布局迭代必用**

## 六、验收工具链（每批必跑）

```bash
G=D:/Downloads/Godot/Godot_v4.5.1-stable_win64_console.exe
node --check web/engine.js && node -e "require('./web/engine.js')"
node godot/tools/parity_dump.js 20 > w.txt && $G --headless --path godot --script res://tools/parity_dump.gd -- 20 > g.txt && node godot/tools/parity_diff.js w.txt g.txt   # 全等
$G --headless --path godot --script res://tools/verify_config.gd        # T1（13 份数据字节比对）
$G --headless --path godot --script res://tools/verify_ui_flow.gd       # 28 PASS
$G --headless --path godot --script res://tools/verify_save.gd          # T3
$G --headless --path godot --script res://tools/verify_full_life.gd     # T6-T8
node web/tools/probe_matrix.js                                          # 13 结局可达
cd web && node tools/e2e_v9.js                                          # 浏览器全流程（playwright+Chrome）
node web/tools/sim_v9.js 20 smart                                       # 平衡 sim
```
- **生图（概念图/示意图重修饰）**：管道与 key 见 `项目文件.md` 附节「生图流程」——i2i 首选（灵耀 gpt-image-2.6，结构锁死上材质），t2i 走智谱 cogview-4；脚本在 `tools/_tmp_gen_*`，产物入 `原型/生图/`
- **分布矩阵脚本在 Temp**（`C:/Users/jianchang.tan/AppData/Local/Temp/dist_matrix.js`，5 策略×N 结局分布）——已随会话丢失风险，必要时按 §四口径重写
- Godot 截图：`_pc_shot.gd` 模式（--script 模式手动挂 Game autoload 节点，见 verify_ui_flow 头注释）

## 七、部署（ZCode Sites）

```bash
node "C:/Users/jianchang.tan/.zcode/cli/plugins/cache/zcode-plugins-official/zcode-site/0.5.1/skills/site-deploy/scripts/zcode-site.mjs" deploy .zcode-site/stage
```
- stage 重建：`web/` 拷入 `.zcode-site/stage/`（**剔除 tools/**），+ static.sh（SITE_DIR=. / SPA_FALLBACK=0）+ static-server.mjs
- 站点配额 5/5 已满（lite 计划）——新站点需先删旧；本游戏占用 y8rj（原「空间箱设计稿②」被覆盖，制作人知情）

## 八、待办（按优先级）

1. **真人短测（制作人，远程链接已就绪）**：首玩 10 周 / 熟手 30 周跨两世；记录卡点/看不懂文案/想跳过系统；重点测 B27 随机落位手感（池子经营是否可感知）
2. **B27 平衡细调**：comeback/burnoutDead 4.8% 双近线——等短测反馈定向调（旋钮：负向落位上限/burnoutEver 阈值/档位线）
3. ~~**Godot 显示层补镜像**~~：**已完成（2026-12-29）**——web B23/B24 十四项逐项审计：已覆盖 6 / 不适用 6 / 需补已实施（商城扩容只显下一档+已拥有 chips+放置指引修正+选科预览）；矩阵与验收见 `docs/评审/B23-B24-显示层镜像审计与P2收尾报告.md`
4. **Steamworks 准备**（短测后）：成就表（13 结局=13 成就）/ 云存档（save_manager 序列化已就绪）/ export_presets.cfg
5. ~~**P2 遗留**~~：**已完成（2026-12-29）**——token 收敛（main_ui/settle_playback/board_cell 与 UiKit 色板同值硬编码全量接线，像素级无差异证明入报告）；右栏任务卡行距（核实丢失批 v4 改4' 已落地，三级层级清晰，记录判定不再动）

## 九、工作流规则（制作人与会话共同确认的定案）

- **实施 = claude CLI（headless，`--model sonnet`→GLM-5.3），主会话只做复核**；琐碎一行改动/视觉布局迭代主会话直接做（CLI 看不了图）
- **CLI 注意**：工单放项目根（Temp 读不到）；node 自测常被 CLI 侧权限拦（allowlist 未含 node）——主会话补跑；同工单前 kill 残留 claude 进程
- **制作人已定调**：核心=转盘在转（旋转演出是主体验）；行为随机落位不摆放；主产品是 PC；Steam PC 版采用 Godot 载体；UI 走「操作与信息减负」不推倒重做（GPT-6 结论）
- **不要问「是否继续」**——连续做完，破坏性动作（删站/覆盖他站/改核心数值方向）除外
