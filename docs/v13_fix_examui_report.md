# V13 修复批交付报告(视觉审计缺陷修复:考试 UI+剧场垫层+拒载提示)

> 批次:V13 修复批(worker 停工迁移→本机收尾,2026-12-31)。
> 范围:视觉审计(`docs/v13_ui_visual_audit_report_20261231.md` §三)P1×4 全修+P2×8 中 7 修 1 登记回退+观察项 V14/V16/V17 顺手修;零引擎平衡改动、零 rng 触碰(engine.gd 仅 P1① 落格补 question 字典一处守卫性修复,属审计指名缺陷本体)。
> 收尾批(本报告新增):真实窗口截图前后对比 14 帧(`godot/ui_review/fixexamui_*.png`,全 1280×720)+本报告;**零码改动**(仅验收脚本截图卫生两处+补帧探针登记,见 §七)。
> 合并态:修复批代码已由主控合并 main(5874b9f,顶端 6312640);本分支 `shine024/fix-examui` 已 `git merge origin/main` 快进对齐,合并后全链回归重跑全绿(§六)。**未反向合并 main——主控复核后处理。**

---

## 一、P1×4 逐项(审计 §三 → 修法/状态/对照截图)

### V1【P1】考试日题格空白+SCRIPT ERROR 每帧刷 —— 已修
- **修法(审计建议双管齐下)**:①引擎落格补字典:`engine.gd:2741 _setup_exam_day` 落考题格时写全 `question` 字典(icon/name/base/solved)——V1 根因(只写 kind/content → `bool(null)` 炸);②渲染守卫:`board_cell.gd:148` 改 `q.get("solved", false) == true`(null 安全),空/缺键题面回退渲染「📝题」不炸不空。
- **对照截图**:`va_exam_monthly.png`(铁证:盘面无可辨识考题格,审计记 3 格=(247,239,217) 空白题格底)→ `fixexamui_monthly_head.png`(月考日 W3D5 真实引擎落盘:英语题/数学题/语文题 4 格 icon+文字齐全)。
- **验收**:§B 双向断言(引擎落格 `question` 字典 100% 覆盖+渲染层空题面/缺键/已解✔/基础分数字)。

### V2【P1】剧场带待机墨底从未渲染 —— 已修
- **修法**:`main_ui.gd:1782` TheaterBox 内加 `TheaterUnderlay`(PanelContainer 承 stylebox,深墨 #1a140e)垫层——不走 bare Control 的 stylebox override(裸 Control 无 panel 槽,override 永不渲染,`board_cell.gd` 头注释同款历史坑)。
- **对照截图**:`va_daily_day1.png`(剧场带=浅灰透纸 (209,203,191))→ `fixexamui_p2_misc.png`(同 seed 同盘面,待机剧场带=深墨);`fixexamui_monthly_head.png` / `fixexamui_rest_day.png` / `fixexamui_play_final.png` 剧场带区同证。

### V3【P1】V13 拒载旧档无提示 —— 弹层本体已修;**真实路径缺口新登记(见 §八-①)**
- **修法**:①数据侧 `save_manager.gd:187/192/197` 新增 `last_reject`(`{"reason": "version"|"corrupt", "version": <档内版本>}`,成功读档清空);②UI 侧 `title_ui.gd:372-402` `_on_continue` 失败分支取 last_reject 快照→`_reject_note_open`:`UiKit.confirm_overlay` 复用(标题「旧版本存档不支持」/正文带 v12→v13 版本口径/「已保留在原位——结局图鉴与跨世进度不受影响」/确认钮「开始新训练」直接开新世+进主场景/取消钮「知道了」)。
- **对照截图**:`va_title_reject.png`(铁证:点继续后静默回无档态,与 va_title_nosave 同貌)→ `fixexamui_title_reject.png`(弹层全要素:标题/版本口径/保留说明/双钮;弹层本体由 §C 同口径直调呈现)。
- **验收**:§C SV 层(version=12 拒载记录/corrupt 记录/合法档清空)+弹层文案+「开始新训练」路由(按下后 state 就绪)。**真实用户路径(按钮→弹层)不可达,新缺陷登记 §八-①,本批不擅自修。**

### V4【P1】考试 Boss 局右栏答题池+三能量条被挤出面板 —— 已修(考试统计面板独占)
- **修法**:`main_ui.gd:846-911`(build:ExamPanel VBox 挂 Supervision 滚动区,默认隐藏)+`main_ui.gd:1378-1475`(`_exam_panel_refresh`)+`main_ui.gd:4390-4396`(相位切换:phase=exam 时日常面板 vb 整块隐藏、exam_panel 独占)——Boss 局考试核心信息(条形/知识格/增益按钮)不再与日常 chips 抢空间,结构性根治挤出。设计说明见 §三。
- **对照截图**:`va_exam_zhongkao.png`(铁证:池区标题刚露头即被面板底缘切断)→ `fixexamui_dashboard_senior.png` / `fixexamui_dashboard_junior.png`(右栏=考试统计独占,双学段)。

---

## 二、P2×8+观察 5+引擎域 1 逐项状态

| # | 项 | 状态 | 落点/原因 | 对照截图 |
| --- | --- | --- | --- | --- |
| V5 | 冲动/联动弹层下半空白 | **回退登记**(待重做) | 见 §五 | fixexamui_impulse vs va_impulse |
| V6 | 剧场流水 sub 相邻叠写 | 已修 | `main_ui.gd` sub 取 `btxt.substr(0, 8)`(源码口径 §F) | fixexamui_play_final vs va_play_final(放大对照:旧帧相邻串叠写糊成一片,新帧每串 ≤8 字串间可辨) |
| V7 | 规则页标题泄漏内部版本号 | 已修 | `rules_builder.gd` 去「(V11 …)」括注 | fixexamui_rules_top vs va_rules_top(「二、天回合与转盘」干净) |
| V8 | 版本口径不一(v1.0.0 vs 13) | 已修 | title chip 加存档口径 | fixexamui_title_have.png 左上「地府·满分系统 v1.0.0(存档 v13)」vs va_title_have(只有 v1.0.0) |
| V9 | 图鉴未达成条件行孤字 | 已修 | 条件行字号 10→9 | fixexamui_title_gallery.png(「国际名校+英语 C 档+爱好证书」整行不断)vs va_title_gallery(「证」孤字) |
| V10 | 喘息日课表行空黑条 | 已修 | 盘头文案「🌙 周日喘息日·无课(惯性卡主场,冲动 ×2)」 | fixexamui_rest_day.png vs va_rest_day(空黑条) |
| V11 | 换课错误套督导仪口吻+喘息日可点必错 | 已修 | rest/exam 日换课钮 disabled;错误串走 stage_event 旁白条红字,不进督导气泡 | fixexamui_rest_day.png 底行红字「本周换课已用(1 次/周)」(旁白条路径实证;§F 行为级断言 sys_line 恒空) |
| V12 | 方法升级旁白「Lv3.0」 | 已修 | engine 三处 `%s`→`%d` 整数口径 | 无专帧(截帧轮次未触发升级旁白);§F 源码+行为级双断言(method_gain_epiphany 升级 roundNotes 无小数) |
| V13【观察】 | 未注册习惯族露裸 key | **登记不改** | 真实游玩不出现(13 族全映射,批 4 verify §A/§E 断言过);仅数据增补漏映射时暴露,防回归价值大于改造成本 | va_methods_badges / va_drivers_badges(维持审计帧) |
| V14【观察】 | 考试日盘头无标识 | 已修(顺手) | 盘头「📝 月考日·半考半课(天结出成绩)」徽标+顶栏日历格主题强调字色 | fixexamui_monthly_head.png vs va_exam_monthly(盘头=普通课表) |
| V15【观察】 | 升段按钮「系统重启」措辞 | **登记不改** | 地府系统设定内自洽;审计已注「与 web 母版核对后决定」——文案批事项,非缺陷修复批范围 | va_result(维持) |
| V16【观察】 | 弹层/面板空间利用率 | 已修(规则页行距 3→5);其余登记 | 设置卡下半空白/报告卡下半空白属 V5 同族弹层高度问题,随 §五 V5 重做一并处理,本批不重复动 | fixexamui_rules_top.png(行距明显放松)vs va_rules_top |
| V17【观察】 | 无档卡与有档卡样式不一 | 已修(顺手) | 空档案卡统一纸黄便签(UiKit.C_NOTE/C_NOTE_EDGE,§F 断言) | fixexamui_title_nosave.png(黄便签+📁)vs va_title_nosave(白底圆角) |
| W1【观察·引擎域】 | 高一开局分班考 W1D1 空判 | **登记不改,交主控** | 引擎域双路径问题(setup_week 周一课表驻留 vs setup_day 考试日落格),修法涉平衡口径(开局分班考判定链),超出本批「零引擎改动」边界;UI 侧可读性已由 V14 盘头徽标兜底 | va_exam_placement(维持) |

---

## 三、考试统计面板(B 项)设计说明

**定位**:V4 的结构性根治。考试 Boss 局(中考/高考,phase=exam)右栏督导台整体切换为「考试统计面板」独占;日常面板(方法 chips/物品档/行为池/抽取卡)整块隐藏——不是「塞回去」,是换台。

**数据全在 `state.exam`,零引擎**:面板刷新 `_exam_panel_refresh(s)` 只读 `s.exam` 与盘面,无引擎调用、无 rng 触碰:

| 区 | 数据源 | 渲染 |
| --- | --- | --- |
| 体力/逻辑真条形 ×2 | `exam.bars.s` / `exam.bars.l + exam.bars.lUse`(clamp 0-100) | 轨道 Panel+填充 ColorRect,`anchor_right=进度百分比`(刷新只改 anchor,不算像素);数值 Label 右置 |
| 九科知识快照格 3×3 | `exam.bars.k[科目]`,缺科按引擎同式 `exp/EXAM_SNAP_K_SCALE` 纯函数补齐(UI 侧复算,与引擎快照口径一致);`kUse` 增益并入 | icon+数值 PanelContainer;主科(语数英,`ExamTheme.CORE_SUBJECTS`)主题 accent 描边突出,副科普通描边;tooltip 注明快照口径 |
| 进度行 | `exam.solvedQids` 数 / `exam.answered` → 已解 N/M·答对率;确定性基准=盘上题面逐题 `clamp(0.55+0.35×K−0.10×难度档, 0.30, 0.95)` 均值(纯估算,不含紧张/检查递进,tooltip 注明) | 单行 autowrap |
| 检查/思考提示 | 静态文案(规则口径) | 「✅检查:确认度 +0.15/次(至多 2 次,第 2 次起体力 -2)/🤔思考:难度档 -1(逻辑 -3)·📌已解不可逆跨轮保持」 |
| 增益按钮行 | `consumables.sprint` / `prep ≥ PREP_SPRINT_COST` / `examPrepUsed` / settled | 冲刺卡/准备冲刺两键(原 `_consume_refresh` 考试态按钮,日常面板隐藏后在此保持可达);无可用显「(无可用考试增益)」 |

**相位切换**(`main_ui.gd:4390`):`phase=exam` → vb(日常整块).visible=false + exam_panel.visible=true + `_exam_panel_refresh`;否则还原。日常态/天结考试日(monthly/final/placement 属 daily 相位)右栏照旧。

## 四、初高中考试主题(C 项)说明

**落点**:`godot/scripts/ui/exam_theme.gd`(新文件,RefCounted+class_name,参照 `habit_badge_map.gd` 独立常量文件模式)——配色集中一张常量表,不散落 magic color;只读常量+纯函数,零引擎、零平衡、零美术资产触碰。

- **两套主题**:`junior`=「明快蓝白·校服」(cell #e3edf8/描边校服蓝 #4a7ab5/墨蓝字);`senior`=「深色夜自习·冲刺」(cell #232a3d/月夜蓝灰描边 #8a97c4/夜灯浅字 #eef1fb)。各 11 键(cell_bg/question_bg/empty_bg/border/ink/panel_bg/panel_border/narrbar/accent/bar_fill/bar_track)。
- **纯函数**:`stage_key(stageId)`(senior 前缀→senior,其余回退 junior 安全色)/`theme_of(state)`(缺键逐键回退 junior,接线侧零判空)/`color_of(key, field)`(双级回退)/`exam_phase(state)`(仅 phase=exam 套主题——天结考试日是 daily 相位,盘面有考题格但保持羊皮纸日常色,主题只服务 Boss 局沉浸态)。
- **应用面 5 处接线**(均 UI 层):①考试板格底/描边/字色(`board_cell.gd` 静态 `exam_stage` 接线,加载主场景时设置);②仪表盘底/描边(§三面板);③旁白条考试局公式行底色;④顶栏日历格考试日强调字色;⑤读数窗考试局描边。日常态全部还原(§E 断言:面板底回米色 #f4eedd/旁白条回深褐)。
- **帧证**:`fixexamui_examboard_junior.png`+`fixexamui_dashboard_junior.png`(蓝白校服感全貌)vs `fixexamui_examboard_senior.png`+`fixexamui_dashboard_senior.png`(夜自习深色感全貌);`fixexamui_monthly_head.png`(月考日=daily 相位不套主题,羊皮纸保持+盘头徽标+日历格强调色)。

## 五、V5 回退说明

- **首版方案**(修复批 349851e):弹层卡 CenterContainer 居中+高度随内容收紧(720 固定宽,高保底 360)。
- **回退原因**:自适应高度把 KeepLayer(尾声「带什么回下一轮」长菜单)的「不选免修」选项挤出可视区——真人要点滚动、验收脚本坐标点击直接落空(training 链 retrain 断言挂)。居中化保留,高度回退固定。
- **终态**(main 侧定稿,本分支已对齐):卡 `custom_minimum_size = Vector2(720, 604)` 固定高+CenterContainer 居中(原固定锚位→居中,弹层不再顶格)。
- **待重做登记**:自适应高度收空白应于**各弹层 show() 填充后**拟合 `clamp(内容 min 高, 360, 604)`——KeepLayer 教训:必须在内容填充完成后再量高,不能 build 期定死;重做时逐弹层( impulse/choice/track/keep/result )过一遍坐标可达断言。
- **帧证**:`fixexamui_impulse.png`(卡 720×604 垂直居中,不再顶格;下半空白=已知登记项)vs `va_impulse.png`(卡顶格锚位)。

## 六、验证证据(合并 main 后全链重跑,本机 2026-12-31)

| 链 | 结果 | 关键行(原样) |
| --- | --- | --- |
| verify_v13_fix_examui(headless) | **129 checks 全 PASS** | `FIXEXAMUI: 129 checks, 0 failures — ALL PASS` |
| verify_v13_fix_examui --capture(真实窗口) | **129 checks 全 PASS+7 帧** | `FIXEXAMUI: 129 checks, 0 failures — ALL PASS`(截图模式断言零变化) |
| verify_ui_flow(fresh APPDATA) | **30 PASS** | `T4+T5+R3 UI 全流程验收：全部通过` |
| verify_main_v14(fresh APPDATA) | **17 PASS** | `V14 主界面验收：全部通过 ✓` |
| verify_day_v13(fresh APPDATA) | **63 PASS / 0 FAIL** | `==== V12 日循环批 1 验收: 63 PASS / 0 FAIL ====` |
| verify_exam_b_v13(fresh APPDATA) | **50 PASS / 0 FAIL** | `==== V12 批 2 考试 B 档验收: 50 PASS / 0 FAIL ====` |
| verify_v13_batch4(fresh godot-batch4.*) | **314 checks 全 PASS** | `BATCH4: 314 checks, 0 failures — ALL PASS` |

- APPDATA 纪律:每链独立 mktemp scratch;verify_v13_fix_examui 自守卫强制 `godot-fixexamui.*` 前缀,verify_v13_batch4 自守卫强制 `godot-batch4.*`;ui_flow/main_v14/day_v13/exam_b_v13 无自守卫仍按纪律逐链换新 scratch,真实 `user://` 未动。
- 合并前提:`git merge origin/main`(65d9d90→6312640 快进,零冲突)+`Godot --headless --path godot --import` 重建 worktree 导入缓存(审计批 §二-2 纪律)后跑全链。

## 七、收尾批(本报告)产物与工具层改动登记

**零引擎/UI 码改动。** 工具层两处+探针一文件(均 tools/,验收断言零变化):

1. `tools/verify_v13_fix_examui.gd` `_shot` 两处截图卫生:①窗口自愈(本机屏 1024×768 把窗口 clamp 到 1028×578,场景就绪后 `window_set_size(1280,720)` 再截——审计批 §二-1 既定建议);②截图前清冲动/选择弹层(`_load_main` 的 begin_life 真实开局链会非确定性掷出 W1D1 冲动事件,senior 学段实测命中,不清会盖住目标帧)。129 断言原样。
2. `tools/_fixexamui_extra_shots.gd`(新,登记自用):标题族/规则页/冲动弹层/结算剧场补帧探针(7 帧),审计批 `_vis_audit_shots.gd` 同口径夹具。

## 八、新缺陷登记(真实窗口截图暴露;本批不擅自修,交主控)

### ① P1③ 真实路径缺口:拒载弹层经按钮不可达(功能级,建议下批优先)
- **现象**:盘上有旧版本档(version=12)时进标题,`refresh_all()`(`title_ui.gd:56-58`)以 `load_run() != null` 判 has_save → 拒载档 load 返回 null → has_save=false → **「继续人生」钮 disabled**;`_on_continue`(`title_ui.gd:372-374`)首行 `if not has_save: return` 早退。`continue_run()==false` 分支(弹层触发点)要求 has_save=true 且读档失败——该组合按现逻辑不存在,**弹层在真实用户路径永不可达**。玩家视角仍=V3 原症状(档案卡消失变无档态,无提示)。
- **探针现场**:补帧探针按真实路径按下继续钮,输出 `REJECT_PATH continue_disabled=true has_save=false`,RejectNote 未弹;`fixexamui_title_reject.png` 背景左下灰态「继续人生」钮即现场。
- **SV 层/弹层本体均正常**:last_reject 记录正确(§C),直调 `_reject_note_open` 弹层渲染/文案/路由全对(§C+本批帧证)。缺口仅在 has_save 判定语义。
- **建议修法(二选一)**:①`refresh_all` has_save 判定改「盘上有 run 文件」(`FileAccess.file_exists(SV.RUN_PATH)`),拒载档保持可点→按下走 `continue_run()` 失败→弹层(最小改);②`_ready`/`refresh_all` 末尾检 `SV.last_reject` 非空直接 `_reject_note_open`(不依赖按钮)。①顺带修「旧档在盘时按钮 disabled」的语义倒挂。验收补:按钮路径端到端断言(§C 现只直调)。

### ② senior 主题仪表盘 C_INK 标签对比度不足(观感级,senior 独有)
- **现象**:考试统计面板 build 期标签用日常 `C_INK`(深墨)硬编码:`main_ui.gd:857`(面板标题)/`:869`(体力/逻辑行标签)/`:889`(条形端数值)/`:901`(已解·答对率·确定性行)——`_exam_panel_refresh` 只换面板底/描边/条形/九科格配色,未重挂这四处 Label 字色。junior 浅底上正常可读;**senior 深底(#1a1f30)上深墨字近不可读**:`fixexamui_dashboard_senior.png` 条形行只见 icon,数值 66/52 与「已解 N/M」行消失(对照 `fixexamui_dashboard_junior.png` 同位全清晰;检查/思考行用 C_GRAY 反而可读)。
- **漏网原因**:§D 只断言 Label 文本内容,未断字色/对比度。
- **建议修法**: `_exam_panel_refresh` 内对 ex_title/exam_bars 行标签与数值/exam_prog 按 `t.ink` 重挂 `font_color`(与九科格 ink_col 同法);或 build 期即存 meta 引用统一刷。验收补:senior 主题下四处 Label font_color==THEMES.senior.ink 断言。

### ③(旁证,不单列)V12 升级旁白整数帧证缺
截帧轮次未触发方法升级旁白,V12 无专帧;§F 源码+行为级双断言已覆盖文本口径,不另补(升级事件注入帧属探针增强,随下批顺手)。

## 九、收尾批截图清单(godot/ui_review/fixexamui_*.png,14 帧,全 1280×720)

| 帧 | 内容 | 对照 va_* | 覆盖项 |
| --- | --- | --- | --- |
| fixexamui_monthly_head | 月考日 W3D5 真实引擎落盘:考题格+盘头徽标 | va_exam_monthly | V1/V14(+V2 旁证) |
| fixexamui_dashboard_senior | senior 考试仪表盘独占(深色夜自习) | va_exam_zhongkao | V4/C 主题/新缺陷②现场 |
| fixexamui_examboard_senior | senior 考试板(深底格+题面+✔) | va_exam_gaokao | C 主题(考试板) |
| fixexamui_dashboard_junior | junior 考试仪表盘独占(蓝白校服) | va_exam_zhongkao | V4/C 主题 |
| fixexamui_examboard_junior | junior 考试板(蓝白格+题面+✔) | va_exam_zhongkao | C 主题(考试板) |
| fixexamui_rest_day | senior 喘息日:盘头文案+换课禁用+旁白条红字 | va_rest_day | V10/V11(+V2 旁证) |
| fixexamui_p2_misc | junior 日常 W1D1:待机剧场带深墨垫层 | va_daily_day1 | V2 |
| fixexamui_title_have | 有档标题:chip 存档口径+纸黄便签档卡 | va_title_have | V8 |
| fixexamui_title_gallery | 结局图鉴:条件行整行不断 | va_title_gallery | V9 |
| fixexamui_title_nosave | 无档标题:纸黄便签统一 | va_title_nosave | V17 |
| fixexamui_title_reject | 拒载弹层全要素(直调呈现)+背景灰钮=缺口现场 | va_title_reject | P1③/新缺陷① |
| fixexamui_rules_top | 规则页首屏:标题干净+行距放松 | va_rules_top | V7/V16 |
| fixexamui_impulse | 冲动卡:固定 604 居中终态 | va_impulse | V5 回退 |
| fixexamui_play_final | 天结收尾:剧场流水 sub 8 字+今日收益盘头 | va_play_final | V6/V13(旁证) |

截图方法:真实窗口渲染(非 headless),`Godot_v4.5.1-stable_win64_console.exe --path godot --script … -- --capture`(verify 主脚本)+补帧探针直跑;每跑独立 `godot-fixexamui.*` APPDATA;`.png.import` 沿仓库 png+.import 惯例入库。

## 十、停止点确认

- 零引擎/UI 码改动(工具层 §七 两处+探针除外);审计 P1×4 状态=3 修+1 弹层本体修(真实路径缺口登记 §八-①);P2 已修 7 项+V5 回退登记;观察 V14/V16/V17 顺手修,V13/V15/W1 登记不改(原因见 §二)。
- 本分支=main 快进对齐+收尾批产物(截图/报告/工具层),**未合并 main**——主控复核 §八两条新缺陷后统一处置。
- 全链回归(§六)合并后重跑全绿;真实 `user://` 未动;未导 exe。
