# B35 开始界面（标题画面）— 设计文档

日期：2026-12-29。来源：用户需求「设计游戏开始界面 UI，要有存档、设置、收集」。
设计稿：`docs/开始界面设计/01~05*.png`（brainstorm 定稿，1280×720）。

## 背景

- Godot 端**无标题画面**：`main.tscn` 启动即「有档续玩 / 无档新开」直入游戏（`main_ui.gd:42-46`）。
- **无设置入口**：音效 5 件常开且无音量控制；F11 全屏是唯一偏好项，不记忆。
- **无图鉴**：13 结局已逐世记入 `meta.endings[]`（`game.gd:475-477`，元素 `{life, id, name, score}`），但只在结局页以「历世 chips」露出一次，无处回看。
- **无退出 / 返回入口**：局内到不了主菜单，想改设置只能重启程序。
- 存档 = 1 份局内档 + 1 份跨世 meta 档（`save_manager.gd`）。

## 已定决策（brainstorm 2026-12-29）

1. 布局选 **C「舞台转盘」**：教室背景 + 转盘徽记 + 绶带标题 + 底部按钮坞（与局内底栏同构）。落选方案：A 案头菜单（左徽记右竖排菜单，偏静）、B 档案桌（档案卡 + 磁贴，信息全但实现重）。
2. **单档案自动存档**，不做多存档位。
3. 图鉴 v1 **只收 13 结局**；物品 / 方法 / 习惯页签不做。
4. 「结算演出速度」设置**不做**（见非目标）。

## 架构

### 场景流

```
启动 → title.tscn ──继续 / 开始──▶ main.tscn ──⚙系统「返回标题」──▶ title.tscn
```

- `project.godot` 的 `run/main_scene` 改指 `res://scenes/title.tscn`。
- 标题**只经 `Game` 现有入口改状态**：`continue_run()` / `start_new_life()`；新增 `wipe_saves()`。标题自身不碰引擎。
- `main_ui._ready` 的启动逻辑**原样保留**：直接跑 `main.tscn` 仍自动续 / 新开（现有验收与截图工具全靠这条，`verify_ui_flow.gd:20-30` 等）；从标题进入时 `Game.state` 已非空 → 自动跳过。
- 进 / 出游戏场景都用 `get_tree().change_scene_to_file()`，旧场景由引擎释放。

### 模块职责

| 文件 | 职责 | 依赖 |
| --- | --- | --- |
| `scenes/title.tscn` **新** | 根 Control + `title_ui.gd` | — |
| `scripts/ui/title_ui.gd` **新** | 标题主画面 + 4 个浮层（图鉴 / 设置 / 玩法指南 / 确认） | `Game`（只读 `SV`/`F`）、UiKit、RulesBuilder |
| `scripts/ui/ui_kit.gd` **新** | 色板常量 + `label` / `button` / `panel` 构件 + 点击音 + 确认弹层（静态函数） | 无 |
| `scripts/ui/rules_builder.gd` **新** | 「规则与系统说明」11 节正文（数据驱动，从 `main_ui._build_rules` 2077-2186 原样抽出） | 引擎表 |
| `scripts/settings_store.gd` **新** | 设置的默认值 / 读 / 清洗 / 写 / 应用 | AudioServer、Window |
| `scripts/game.gd` 改 | `+SET`（设置实例，`_ready` 里建并应用）、`+wipe_saves()`、`+reset_ui_flags()` | — |
| `scripts/save_manager.gd` 改 | `+clear_meta()` | — |
| `scripts/ui/main_ui.gd` 改 | ① `_label/_button/_panel/_sfx` 改为委托 UiKit（调用点零改动，样式单一来源）；② `_build_rules` 正文委托 RulesBuilder；③ RulesLayer 头部加「← 返回标题」；④ `_exit_tree` 清 `Game.main_ui` + 复位 `ui_flags`；⑤ F11 改走设置（见下） | — |
| `tools/verify_title.gd` **新** | 验收（先于实现编写） | — |
| `tools/_title_shot.gd` **新** | 真窗口截图审计 5 帧 → `ui_review/title_*.png` | — |

**UiKit / RulesBuilder 抽取的理由**：标题与局内必须同一套色值、按钮三态、规则文案。抽成静态函数后 `main_ui` 的同名私有助手保留为一行委托，2900 行调用点不动；`RulesLayer` 节点名不变（`_pc_shot_methods.gd:61` 依赖）。

## 画面规格（坐标为 1280×720 画布 px）

### 1. 标题主画面

| 元素 | 位置 / 尺寸 | 内容 |
| --- | --- | --- |
| 背景 | 全屏 | `assets/classroom_bg.png` cover 裁切 + 上下压暗渐变（顶 墨 66% → 中段透 → 底 墨 88%），保证文字可读 |
| 左上 chip | (16,16) | 「地府 · 满分系统　v{版本}」，版本读 `application/config/version` |
| 右上 chips | 右 (16,16) | 「已历 N 世」（N = `meta.endings.size()`，为 0 时隐藏）、「📖 玩法指南」 |
| 绶带标题 | (320,78) 640×80 | 纸卡 `#fffdf8` + 墨边 2 + 金尾 `#9e711c`；「重开人生：转盘逆袭」50 号粗体；下方副标「LIFE REWIND: SPIN TO WIN」17 号、字距 6 |
| 手写批注 | (110,300) 宽 310 | 「社畜猝死后 / 被地府「满分系统」绑定—— / 重开人生，从初一卷到高考。」楷体 23，旋转 −2° |
| 转盘徽记 | (490,250) 300×300 | `icon.png` 圆形裁切 + 投影；28 秒 / 圈匀速自转 |
| 在世档案便签 | (850,346) 250×196 | 纸色 `#fbf0d4` + 红图钉，旋转 3°，内容见下 |
| 底部按钮坞 | (0,624) 1280×96 | 按钮组居中，内容见下 |

便签内容：

- **有档**：「在世档案 · 第 {meta.life} 世」/ 学段名（`F.stage_of(run).name`）/「第 {round} 周 / {maxRound}」（`phase == "story"` 时显示「序章」）/「积分 {sp} · 习惯 {habits 数} · 方法 {methods 数}」/「自动存档 {run 文件修改时间 MM-DD HH:MM}」（取不到时间则不出这行）。
- **无档**：换虚线空档案卡「暂无在世档案 / 绑定系统，开始第一世」。

按钮坞：

| 状态 | 从左到右 |
| --- | --- |
| 有档 | ▶ 继续上一世（绿，主按钮）/ 系统绑定 · 开始新一世（红）/ 结局图鉴 · k/13（墨蓝）/ ⚙ 设置（纸）/ 退出（幽灵） |
| 无档 | 系统绑定 · 开始新一世（绿，主按钮）/ 继续上一世（置灰禁用）/ 结局图鉴 · k/13 / ⚙ 设置 / 退出 |

k = 去重后的已收录结局数。进入场景、关闭浮层、清除存档后都重新读盘刷新。

行为：

- **继续**：`Game.continue_run()` 成功 → 切 `main.tscn`；失败（档缺失 / 损坏）→ 留在标题并刷新为无档态。
- **开始新一世**：无档 → 直接 `Game.start_new_life()` → 切场景；有档 → 先弹确认（见 2）。
- **退出**：`get_tree().quit()`（存档在每个操作后已落盘，无需确认）。

### 2. 新开确认弹层

- 触发：有档时点「开始新一世」。
- 墨色遮罩 58% + 居中纸卡 600×292：标题「新开一世？」；正文「第 N 世（{学段} · 第 R 周）还没走完。新开一世会**覆盖当前自动存档**；跨世进度与结局图鉴保留。」（`phase == "story"` 时括号内只写「序章」）；红底警示条「⚠ 单存档：覆盖后无法找回」；按钮 [取消] [确认新开（红）]。
- **默认焦点在「取消」**（破坏性操作）。确认 → `start_new_life()` → 切场景；取消 / Esc → 关弹层。

### 3. 结局图鉴

- 顶栏：[← 返回]「结局图鉴」，右侧「已收集 k / 13」+ 金色进度条。
- 网格：5 列，格 156×168，共 13 格。**固定显示序**：`perfect, comeback, intl, balanced, specialty, burnoutTop, ordinary, layoff, smallJoy, burnoutDead, relapse, zhuanke, judge`（评级降序，隐藏结局恒末位；将来新增结局按评级插在 `judge` 之前）。

| 状态 | 判定 | 显示 |
| --- | --- | --- |
| 已收录 | id 出现在 `meta.endings[]` | 纸卡金边；图标 / 名字 / 评级星（`rank` 颗）/「首次 第 N 世 · 达成 ×c」 |
| 未达成 | 其余 | 虚线卡；红「？」/「未达成」/ 条件提示 = `cond` |
| 隐藏 | `judge` 未收录 | 虚线卡；「？？」/「隐藏结局」/ 固定文案「多世重开，让判官记住你的名字」（不露 `cond`） |

- 详情面板（右 396×532，正文区可滚动不溢出）：选中条目的图标 / 名字 / 评级 /「已收录 ×c」；「首次达成 第 N 世 · 最高 S 分 · 最近 第 M 世」；四节「达成条件」`cond`、「这一世」`text`、「前世对照」`past`、「判官尾声」`epilogue.beats[0]`；底部 [◀ 上一条] [下一条 ▶]。选中未达成条目时只显示达成条件 +「尚未达成——再去走一世」。
- 统计口径：`meta.endings[]` 按 `id` 聚合，c = 次数、首次 = `min(life)`、最近 = `max(life)`、最高 = `max(score)`。重复达成只占 1 格。
- 键盘：←→ 切换选中；Esc / 返回 → 回标题。进入时默认选中第一条已收录（没有则第一格）。

### 4. 设置

| 项 | 控件 | 默认 | 存储 | 生效 |
| --- | --- | --- | --- | --- |
| 音量 | 滑条 0–100 | 70 | `settings.volume` | Master 总线：`v > 0` → 取消静音 + `linear_to_db(v/100)`；`v == 0` → 静音。现有音效全走 Master（`main_ui.gd:15-26` 不指定总线），一个滑条管全部 |
| 全屏 | 开关 | 关 | `settings.fullscreen` | `window.mode`；与 F11 共用同一函数，两边状态同步 |
| 系统入口 | 二段：渐进解锁 / 全部显示 | 渐进解锁 | `meta.uiPro`（已有字段，双端 schema 一致） | 底栏入口显隐走现有逻辑（`main_ui.gd:2862`），零改动。副标「底栏功能第一世先藏一部分」 |
| 清除存档… | 红描边按钮 | — | — | 见下 |

- 顶栏右侧 chip「改动即时生效 · 自动保存」；底栏「Esc 返回标题」+ [恢复默认]（只重置音量与全屏，不动 `meta.uiPro`）。
- 清除存档先弹确认：「清除存档？」/「将删除在世档案和全部跨世进度（含结局图鉴），不可恢复。」[取消] [确认清除]。确认 → `Game.wipe_saves()` → 关浮层 → 标题回无档态。**设置文件保留。**

### 5. 玩法指南

- 外框同图鉴 / 设置页（顶栏 + 底栏），标题「玩法指南」，正文复用 RulesBuilder——与局内 ⚙系统 弹层**逐字同源**。

### 6. 局内返回标题

- RulesLayer（⚙系统）头部、关闭按钮左侧加「← 返回标题」（纸底按钮）→ 切 `title.tscn`。
- 存档随每个操作落盘（`game.gd` 各入口的 `save_run`），meta 在 `finalize_stage` 末尾落盘（`game.gd:506`），无需额外保存。
- 已知边界：学段报告 / 选校 / 结局页处于 `phase == "result"`，`save_run` 本就拒存；此时返回标题再续玩，回到上一存档点——与现有「中途关程序」行为一致。

## 数据流与存储

```
磁盘                         内存                         画面
fmr_run_v9.json      ──SV.load_run──▶   只读        → 便签
fmr_meta_v9.json     ──SV.load_meta──▶  只读（设置页写 uiPro） → 已历 N 世 / 图鉴
fmr_settings_v1.json ──SET.load─────▶   Game.SET    → 音量 / 全屏
```

- 标题不改 run；改 meta 只有 `uiPro` 一项，经 `SV.save_meta()`。
- 设置 schema：`{"version": 1, "volume": 70, "fullscreen": false}`，存 `user://fmr_settings_v1.json`。设备级，不属于 meta，不进 run，不影响 parity。
- `wipe_saves()`：`SV.clear_run()` + `SV.clear_meta()`，并清空内存里的 `Game.state` / `Game.meta`。
- 全屏函数放 SettingsStore：`set_fullscreen(on)` 设 `window.mode` 并落盘。标题设置页、标题 F11、局内 F11（`main_ui.gd:1729-1737`）三处都调它。

## 错误处理

| 情况 | 处理 |
| --- | --- |
| run 档缺失 / 损坏 / version 不符 | 无档态，「继续」置灰（`load_run` 现有校验） |
| meta 缺失 / 脏 | 走 `load_meta` 现有清洗 → `default_meta` |
| 设置文件损坏 / 字段非法 | 回默认值 |
| `meta.endings` 含未知 id 或非字典元素 | 忽略（只认 `ENDINGS` 内的 id） |
| `continue_run()` 失败 | 留在标题并刷新 |
| 写盘失败 | 静默保留内存值（与 `_write_json` 现状一致） |

## 键盘与焦点

- 标题按钮启用焦点（`FOCUS_ALL`）+ 可见焦点框（金 3px）。**只给标题按钮**——局内按钮的焦点样式保持 `StyleBoxEmpty`，避免现有画面变化。
- 主画面：进入时主按钮获焦；方向键移焦；Enter / 空格触发；F11 全屏。
- 浮层：Esc 关当前浮层（确认弹层里 Esc = 取消）。

## 视觉约束（实现以引擎实况为准）

- **emoji 是单色线框占位**（现有全局状态，见 `ui_review/pc_01_menu.png`），图鉴图标、按钮图标会与设计稿的彩色 emoji 不同——属允许差异。
- 标题字用默认字体 + 2px 同色描边加粗（不依赖系统字体）；手写批注用 `SystemFont` 楷体族，缺失时回退默认字体。
- 色值沿用 `main_ui` 实际色值：墨 `25211a` / 墨底 `2a2620` / 徽章底 `3d372d` / 暗钮 `4b4437` / 纸底 `f3eee2` / 卡 `fffdf8` / 浅字 `f5efdd` / 砖红 `b83730` / 墨蓝 `223b5e` / 绿 `2b9367` / 金字 `9e711c` / 金边 `b9831f` / 亮金 `d4b95e` / 灰字 `857c6d` / 暗底浅字 `d2cdc0` / 便签 `fbf0d4` / 便签边 `e5b54b`。
- 除 emoji 与字体形状外，布局、色值、文案照设计稿。

## 非目标

- 多存档位。
- 图鉴的物品 / 方法 / 习惯页签。
- 结算演出速度（标准 / 快速）：Godot 结算演出（`settle_playback.gd`）无调速口，要做须改演出时序并重验 `verify_ui_flow`，另单。
- 全局彩色 emoji 字体（包体与全局布局影响，另单）。
- 语言切换 / i18n 全量（文案硬编码中文，集中在 `title_ui.gd` 顶部常量，便于日后抽 key）。
- BGM（不存在）。
- web 端同步（暂停维护）。
- **引擎与数据零改动**：`engine.gd`、`data/*.json` 不碰，parity 基线不变。

## 验收

铁律：验收脚本即规格——**先写 `verify_title.gd`（红），再实现（绿）**。该脚本开头备份 `user://` 现有 run / meta / settings，跑完恢复（比存量脚本安全，存量脚本不改）。

### 自动（headless）

1. **无档态**：无 run 时「继续」禁用、主按钮为「开始新一世」、显示空档案卡。
2. **有档态**：写入夹具 run + meta 后，便签显示学段 / 周数 / 第 N 世，「继续」可用。
3. **继续**：点「继续」→ `Game.state` 非空，`current_scene` 变为 `Main`，标题节点已释放。
4. **新开确认**：有档时点「开始新一世」只弹确认、不立即开局；取消 → run 不变；确认 → run 被新局覆盖。无档时点「开始新一世」直接开局。
5. **图鉴**：夹具 `endings = [a, b, b]` → 13 格中 2 格已收录，进度 2/13，b 的详情显示「×2」；未达成格显示 `cond`；`judge` 未收录时名字与条件都不露出。
6. **设置**：默认值 70 / 关；音量 50 → Master 总线 dB ≈ `linear_to_db(0.5)`，0 → 静音；落盘后重读一致；恢复默认生效；系统入口写 `meta.uiPro` 并落盘。
7. **清除存档**：点「清除…」只弹确认；确认后 run / meta 文件消失、设置文件仍在、标题回无档态。
8. **玩法指南**：浮层可开可关，正文节数与局内 RulesLayer 相同。
9. **返回标题**：局内 RulesLayer 点「返回标题」→ `current_scene` 变为 `Title`，`Game.main_ui == null`，`ui_flags` 复位。
10. **存量全绿**：`verify_config` / `verify_save` / `verify_ui_flow` / `verify_full_life` / `playtest_life` 3 seed / parity 40 行 / probe_matrix，结果与 B34 基线逐项一致（本批零引擎零数据改动）。
11. **全程输出 0 条 ERROR**（含 P1-1 那类重复 `add_child`）。

### 人工（截图审计）

12. `_title_shot.gd` 出 5 帧（有档 / 无档 / 图鉴 / 设置 / 新开确认），逐帧对照 `docs/开始界面设计/`：无重叠、无溢出、无截断。同时复看 `pc_01~04` 确认局内画面无回归。

### 导出

13. 重新导出 Windows 单文件 exe（预设 `Windows` → `release/LifeRewindSpinToWin.exe`）+ 启动冒烟：进标题 → 开始 → 进游戏 → 返回标题。

## 验收清单（落地后回写）

- [x] 1 无档态
- [x] 2 有档态
- [x] 3 继续
- [x] 4 新开确认
- [x] 5 图鉴
- [x] 6 设置
- [x] 7 清除存档
- [x] 8 玩法指南
- [x] 9 返回标题（B35 落地复位语义；B35b 于 V14 合并后补齐局内 RulesLayer「← 返回标题」按钮 + UiKit/RulesBuilder 委托 + F11 走 SettingsStore，verify_title/ui_flow/main_v14 全绿）
- [x] 10 存量全绿，对齐 B34 基线（verify_config/save/ui_flow/full_life + playtest 3 seed 0 异常 + parity 40/40 + probe_matrix 14/14）
- [x] 11 0 ERROR（0 SCRIPT/运行 ERROR；退出时「1 resources still in use」为 --script 模式存量现象，存量 verify_save 同样出现，非本批引入）
- [x] 12 截图审计 5 帧 + 局内无回归（godot/ui_review/title_01~05*.png 对照 docs/开始界面设计/01~05*.png；pc_02_daily 局内画面正常，pc_01 的暗层为玩家档未答弹卡（B34.1 续档重建）的正常遮罩，非回归）
- [ ] 13 导出冒烟（按停止点指令，等主控合并后统一重导出）

## 实施顺序建议（给实施计划）

1. `verify_title.gd` 骨架（红）。
2. 抽 UiKit + RulesBuilder，`main_ui` 改委托 → 跑存量验收确认零回归。
3. SettingsStore + `game.gd` / `save_manager.gd` 接线 + F11 统一。
4. 标题主画面（有档 / 无档）+ 场景流 + 局内返回标题。
5. 确认弹层。
6. 图鉴。
7. 设置 + 清除存档。
8. 玩法指南。
9. 截图审计 + 全量回归。
10. 导出冒烟 + 文档回写（本文件勾选、`项目文件.md` B35 批记录、`godot/GODOT交接文档.md` 结构与复现命令、`_pc_shot.gd` 首帧注释更正）。
