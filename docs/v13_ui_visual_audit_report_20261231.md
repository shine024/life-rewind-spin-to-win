# V13 全界面 UI 视觉审计报告(2026-12-31)

> 范围:V13 基座(main 21ebd7e,含批 3 平衡终态+全库天口径文案+批 4 卡片化)全界面逐屏截图+目检。**只读 QA 批:零码改动、零合并**——探针脚本 `godot/tools/_vis_audit_shots.gd`(登记自用),缺陷修复留给下一修复批。
> 方法:真实窗口渲染(1280×720,project.godot canvas_items 拉伸)→ 引擎真实推进+UI 夹具混合驱动 → 逐帧读图 → 对照代码定位 → 缺陷分级。
> 产物:`godot/ui_review/va_*.png` 全套 60 帧(新文件名,不覆盖历史帧);本文。

---

## 一、结论速览

| 严重度 | 数量 | 编号 |
| --- | --- | --- |
| P1(明显缺陷,建议修复批优先) | 4 | V1 考试日题格空白 / V2 剧场带待机墨底未渲染 / V3 旧档拒载无提示 / V4 考试局右栏答题池+能量条被挤出面板 |
| P2(打磨) | 8 | V5-V12 |
| 观察(登记不动) | 6 | V13-V17+W1 分班考空判(引擎域) |
| 已核未复发(20261229 审计修复项) | 18 项 | §五 |

四个 P1 里 V1 是玩家可见功能性缺陷(月考/期末/分班考题格全空白+每帧 SCRIPT ERROR 刷日志),V2 是界面观感断裂(主界面近 1/3 高度常驻空白灰带),V3 是存档升级体验缺口(静默丢档),V4 在中考/高考 Boss 局把答题池与 📊 三能量条整区挤到面板外(考试核心信息不可见)。均预存在,非 V13 批 3/4 引入。

---

## 二、环境事实(影响读图与复现)

1. **窗口 1280×720 的取得方式**:本机物理屏 1024×768,Godot 初始窗口被 clamp 到 1028×720;`_initialize` 早期调 `window_set_size(1280,720)` **不生效**,在场景就绪后的截图时机调**生效**(探针已内置自愈:每帧校验,非 1280×720 即重设再截)。历史审计帧 1280×720 由此同因获得。今后新探针建议直接在 `_shot` 内自愈,不要依赖启动期设置。
2. **导入缓存纪律(worktree)**:`.godot/imported` 无 art_prod 产物时 `ResourceLoader.exists` 全 false → 剧场带 16 张产线图整组渲染失败(fallback 也缺时=灰板)。本轮先跑 `Godot --headless --path . --import` 重建缓存后才出有效帧。worktree 验收/截图跑前必须 `--import`(既有纪律,再次踩实)。
3. **存档隔离**:全部运行走 `APPDATA=$(mktemp -d godot-visaudit.*)` 隔离;真实 `user://` 未动。
4. 探针自用临时件 `tools/_vis_dbg*.gd` 已自删;`tools/_vis_audit_shots.gd` 登记保留(下次复拍直接用)。

---

## 三、缺陷清单

> 每条:界面/位置/严重度/现象/建议修法/是否本批新引入。截图证据见 §四索引。

### V1【P1】考试日题格内容空白 + SCRIPT ERROR 每帧刷
- **界面**:月考 / 期末 / 分班考日主盘面(半考半课考题格)
- **位置**:`engine.gd:2765-2770`(examDay 落题格只设 `kind="question"+content=科目`,**不写 `question` 字典**)→ `board_cell.gd:122` `if bool(q.get("solved")):` 对 `q={}` 取出 null 传 `bool()` → GDScript 报 `Invalid call. Nonexistent 'bool' constructor`,**_redraw 从图标/文字段中断**。
- **现象**:题格=米底色(#f7efd9)但无 icon 无文字,与空格混淆,玩家在月考/期末盘上看不到任何考题格;控制台每帧 SCRIPT ERROR 刷屏。Boss 考试(中考/高考)走 exam pool 路径(4534)带完整 question 字典,不受影响。
- **证据**:`va_exam_monthly.png` 第 1 行 col4/col5、第 5 行 col4 三格像素=(247,239,217)=题格底色,内容空;对照空格底=(239,231,214)。
- **建议修法**(二选一,后者更防御):① `engine.gd` 2765 落格时补 `cell.question = {"icon": SUBJECTS[科目].icon, "name": 科目名+"题", "base": <当日基准>, "solved": false}`;② `board_cell.gd:122` 改 `if q.get("solved", false) == true:`(null 安全,渲染回退 📝+「题」)。
- **引入**:预存在,V12 批 2 B 档(考试日天循环)引入,批 3/4 未触。验收脚本全绿因为 headless 断言不渲染格子。

### V2【P1】剧场带待机态墨底从未渲染(透纸灰)
- **界面**:主界面剧场带(TheaterBox,1248×204,占屏 28%)无演出时
- **位置**:`main_ui.gd:_build_theater` 给 `box.add_theme_stylebox_override("panel", th_sb)`(深墨 #1a140e+圆角+阴影),但 TheaterBox 经 `UiKit.panel(variant="bare")` 创建返回的是**裸 Control**(`ui_kit.gd:130-136`),Control 没有 "panel" stylebox 槽 → **override 永不渲染**(与 board_cell.gd 头注释记载的同类历史坑完全同款)。
- **现象**:新周开局/续档进入时剧场带=浅灰纸色渐变(像素实测 (209,203,191)),无深墨底、无场景图、无任何内容提示,与整体羊皮纸风断裂;有演出(settle 流水)后场景图盖住才正常。
- **证据**:`va_daily_day1.png` / `va_rest_day.png` 剧场带区;对照 `pc_02_daily.png`(批 4 前基线,序章链后残留演出场景图)。
- **建议修法**:TheaterBox 改 PanelContainer 承 stylebox,或 box `_draw` 自绘墨底,或在 `_build_theater` 开头加一个全矩形 ColorRect(#1a140e)垫底(最省,一行)。
- **引入**:预存在(风格底从未生效过);V13 未见加重。

### V3【P1】V13 拒载旧档无任何提示(静默丢档感)
- **界面**:标题「继续人生」
- **位置**:`save_manager.gd:185-204` `load_run()` version≠13 → return null;`title_ui.gd` `_on_continue` → `continue_run()` false → `refresh_all()` 静默转无档态。旧档 JSON **留在磁盘**(每次进标题都重复拒载)。
- **现象**:V12 档(version=12)点「继续人生」→ 按钮无响应、无弹窗、无文案,档案卡直接消失变「暂无进行中的训练」。玩家视角=升级后存档凭空蒸发。
- **证据**:`va_title_reject.png`(点击后=无档态,与 `va_title_nosave.png` 同貌)。
- **建议修法**:load_run 拒载分支 emit 一次 sys 提示(如「检测到旧版本存档(V12),本版本不兼容,已保留备份并开新训练」),或 title 档案卡显示「旧版本存档已归档」+引导到结局图鉴。顺手可把旧档改名备份(`fmr_run_v9.old.json`)。
- **引入**:预存在(V10 拒载链),V13 沿用未加提示。

### V4【P1】右栏盘外驱动 chips 满载时溢出面板底缘(考试局挤出答题池+三能量条)
- **界面**:主界面右栏(Supervision,694×378);考试 Boss 局同区
- **现象**:方法(最多 9)+已点亮习惯(最多 12)chips 行数到 3-4 行时,底部池区被挤到面板底缘以下。日常局=「行为池」行被裁半;**考试 Boss 局(中考/高考)更严重:「答题池+📊 体力·逻辑·知识三能量条」整区在面板外完全不可见**——考试核心信息丢失。
- **证据**:`va_exam_zhongkao.png` 右栏底缘(池区标题刚露头即被面板边框切断,像素放大确认);`va_theater_lesson_math.png` / `va_theater_exam_gaokao.png` 日常局半行裁切。
- **建议修法**:chips 区限高+滚动(或「+N」折叠),保证池区/能量条行恒定可见;考试局可优先压缩方法行高度。
- **引入**:预存在结构,13 世进度下暴露更频繁(供给积累);考试局被挤没是本轮实测发现。

### V5【P2】冲动卡/联动选择弹层下半大片空白
- **界面**:ImpulseLayer / ChoiceLayer(全屏 bare 层,卡 ~720×560)
- **现象**:标题+tip+2-3 个选项只占卡上 1/3,下方 ~60% 恒定空白;选项多时(3 项)也不满。
- **证据**:`va_impulse.png` / `va_linkpick.png`;TrackLayer 同族(`va_senior2_daily.png` 上 1/2 内容+下半空白)。
- **建议修法**:卡高度随内容收紧(separation/content margins 按子项计算),或菜单区改 SHRINK。
- **引入**:预存在。

### V6【P2】剧场结算流水 sub 文本相邻重叠
- **界面**:剧场带结算演出(behavior 线多条时)
- **位置**:`main_ui.gd:_spawn_stage_actor` 无 cellIdx 线落位 `x = (i%14)*6.6%`,相邻间距≈82px;sub 文本取 `text.substr(0,16)`(10px 字≈160px)→ 相邻两条的灰字互相压叠不可读。
- **证据**:`va_play_final.png` 剧场带右半(3-4 串灰字叠写)。
- **建议修法**:sub 文本截 8 字,或落位错开 y(隔行),或密集时隐藏 sub 只留 icon。
- **引入**:预存在,web 同源落位公式,Godot 字宽下更显。

### V7【P2】规则页标题泄漏内部版本号
- **界面**:规则指南 §二标题
- **位置**:`rules_builder.gd:16`「二、天回合与转盘(V11 幸运房东式)」——「V11」内部迭代号玩家不可解。
- **证据**:`va_rules_top.png`。
- **建议修法**:去「(V11 …)」括注,机制名留「天回合与转盘」即可。
- **引入**:预存在(V11 文案批带入)。

### V8【P2】版本口径不一:title v1.0.0 vs 引擎 VERSION 13
- **界面**:标题左上 chip「地府 · 满分系统 v1.0.0」
- **现象**:玩家可见版本=project 设置 1.0.0,存档 schema 版本=引擎 VERSION=13(V13 拒载口径)。测试沟通/玩家报障时两个版本号易混。
- **证据**:`va_title_have.png` 左上。
- **建议修法**:chip 改显示 `v1.0.0 (存档 v13)` 或统一版本源。
- **引入**:预存在。

### V9【P2】结局图鉴未达成条件文案断行孤字
- **界面**:标题→结局图鉴,未达成卡条件行
- **现象**:「国际名校+英语 C 级+特长证书」折行后孤字「证」挂第二行;右侧第 5 格同款。
- **证据**:`va_title_gallery.png` 第 1 行第 3 格。
- **建议修法**:条件行字号 -1 或卡宽 +4,或改手断行。
- **引入**:预存在。

### V10【P2】周日喘息日「本周课表」空黑条无标识
- **界面**:喘息日盘头课表行
- **现象**:高中每周第 6 天全空白盘 ✓,但课表行=纯黑空条,玩家不知道今天是喘息日(规则里叫「周日喘息」)。
- **证据**:`va_rest_day.png`。
- **建议修法**:课表行文本「🌙 周日喘息日 · 无课(惯性卡主场,冲动 ×2)」之类。
- **引入**:预存在(V12 喘息日)。

### V11【P2】换课错误文案套「督导仪」口吻+喘息日可点必错
- **界面**:旁白条换课按钮 → 督导仪气泡
- **位置**:`main_ui.gd:1344-1346` 错误串直接 emit `sys_line_shown` → `_show_sys_bubble` 统一加「督导仪:」前缀。
- **现象**:喘息日(课表空)点「🗓 换课」必报「督导仪:🗓 未知科目」——错误消息被包装成毒舌台词,且 rest 日按钮 enabled 与「每周 1 次免费」语义打架。
- **证据**:`va_sick.png`(第七轮,错误气泡滞留帧)。
- **建议修法**:rest/考试日禁用换课按钮;错误串走旁白条红字(不走督导气泡)。
- **引入**:预存在(V11 R11-1 换课)。

### V12【P2】方法升级旁白小数「Lv3.0」
- **界面**:旁白条(settle 流水)
- **位置**:引擎 roundNotes 文本「方法:错题本(三刷法)Lv%s」以 float 填充 → 「Lv3.0」。
- **证据**:`va_theater_exam_gaokao.png` 旁白条。
- **建议修法**:文本生成处取整(`int(lv)`),或 UI 渲染时正则去 `.0`。
- **引入**:预存在。

### V13【观察】未注册习惯族在 UI 露原始 key
- **界面**:MethodsLayer 习惯栏 chips + 右栏驱动槽 chips
- **现象**:习惯 id 无映射时显示裸英文 key(夹具「notafam」);缺图回退 emoji 💡 **已正常触发**(任务点名验证项 ✓)。
- **证据**:`va_methods_badges.png` / `va_drivers_badges.png`。
- **说明**:真实游玩不会出现(13 族全映射,批 4 verify §A/§E 断言过);仅数据增补漏映射时暴露。登记不改。

### V14【观察】月考/期末日盘面无「今日考试」盘头标识
- **现象**:dayKind=monthly/final/placement 时盘头仍是课表,考试日本身无 UI 标识(题格=标识本体,但 V1 修复前玩家完全无感)。修 V1 后建议盘头加「📝 月考日」徽标一次到位。
- **证据**:`va_exam_monthly.png`。

### V15【观察】升段按钮文案「系统重启:开启下一学段 →」
- **界面**:考试报告页主按钮。地府系统设定内自洽,但「重启」一词每学段出现略重;与 web 母版核对后决定是否改「继续:开启下一学段」。
- **证据**:`va_result.png`。

### V16【观察】弹层/面板空间利用率打磨项
- 设置卡下半空白(`va_title_settings.png`)、报告卡下半空白(`va_result.png`)、规则页正文行距紧(13px 行高 ~18px)。均为低危观感项,随修复批顺手处理。

### V17【观察】标题无档档案卡样式与有档不一致
- 无档=白底圆角卡+📁 icon;有档=纸黄便签+进度文案。同位异款,轻微。
- **证据**:`va_title_have.png` vs `va_title_nosave.png`。

### W1【观察·引擎域,交主控定夺】高一开局分班考(W1D1)空判
- **现象**:`_setup_exam_day`(考题格落盘)只在 `setup_day`(dayIndex≥2 的推进日)跑;高一开局 W1D1 走 `begin_life→start_daily→setup_week`(周一课表驻留路径),**盘上永远没有考题格**;`settle_day(kind=placement)→_exam_day_judge` 对空盘判卷 → `finalSubjects=[]/finalScores={}` → 分班考收口恒最低档。
- **实证**(headless,seed 4242):`W1D1 dayKind=placement q_cells=0; settle ok=true; finalSubjects=[] finalScores={}`。UI 面(`va_exam_placement.png`)=分班考日盘面与普通教学日无差别、无任何考试标识,玩家无从知晓「今天分班考」。
- **归因**:V12 批 1 日循环重构引入(`setup_week` 与 `setup_day` 双路径),批 2/批 3 未触;sim 与 Godot 同构,平衡批不察觉(非回归而是「从来如此」)。
- **建议**:交引擎/平衡批——开局分班考日应走 `_setup_exam_day`(或在 `setup_week` 内按 `day_kind_of` 分支),同时 UI 侧修 V14(盘头考试日徽标)可一并兜住可读性。

---

## 四、截图索引(godot/ui_review/va_*.png,60 帧,全部 1280×720;主探针 56+结局补截新增)

### 标题/开始/存读档(§1/§9)
| 帧 | 内容 | 备注 |
| --- | --- | --- |
| va_title_have | 有档主界面(档案卡/图鉴 7/13/版本 chip) | V8 |
| va_title_confirm | 新开覆盖确认(单存档警告) | 契约完整 |
| va_title_gallery | 结局图鉴 13 格+详情卡 | V9;批 4 遗留「图鉴格挂图」候选未变 |
| va_title_settings | 设置(音量/全屏/功能显示/清除存档) | V16 |
| va_title_reject | V12 旧档点「继续」后 | **V3 铁证:静默回无档态** |
| va_title_nosave | 无档态(教室+转盘完整版) | V17 |

### 主界面日常(§2)
| 帧 | 内容 |
| --- | --- |
| va_daily_day1 | 周一开局全貌:盘面/旁白/拉杆「重摇×1」/右栏/督学仪气泡;剧场带空白(V2) |
| va_daily_drawn | 3 次定向抽取后(行为池 7/12+盘面落位) |
| va_daily_board_fix | 夹具盘:状态格 5 档(元气/疲惫/焦虑/平静/暖 各淡色底 ✓)/冲动格淡橙 ✓/已解「✔ 已解 6.0」 ✓/吸收格 ✓ |
| va_drivers_badges | 盘外驱动槽徽章 chips(展示位②,徽章图/档位点/回退 💡) |
| va_impulse | 冲动卡弹层(游戏机在抽屉里响,选项金框焦点) |
| va_linkpick | 转盘联动选择窗(3 选项) |
| va_shop | 商城(6 tab/扩容卡/评价分不足灰钮) |
| va_bag | 背包空态(2×2 居中/待放置区) |
| va_rules_top / va_rules_bottom | 规则指南全文首屏/滚动到底 |
| va_methods_badges | 方法·习惯面板(佩戴卡详情/五级阶梯/习惯栏徽章 chips 展示位①) |
| va_senior2_daily | 高二选科弹层(3+1+2/左对齐/确认条 disabled)——意外收获帧 |

### 结算播放(§4)
| 帧 | 内容 |
| --- | --- |
| va_play_a / va_play_b / va_play_final | 天结轻动画 3 拍(逐格连锁+剧场流水+「今日收益」盘头) |
| va_weekplay_a / va_weekplay_b / va_weekplay_final | 周结全量 3 拍(期末 D5 全量 steps/收尾旁白「点『下一天』并入周结」单行不溢出 ✓) |

### 小剧场 TheaterBand(§5,16 产线图游戏内实际裁切)
| 帧 | 结论 |
| --- | --- |
| va_theater_lesson_math / lesson_english / lab_science | 课型 3 张:数学/英语/实验,cover 裁切无变形 |
| va_theater_classroom_spring / summer / autumn / winter | 四季教室 4 张(春樱/夏绿/秋橙/冬雪) |
| va_theater_evening_selfstudy / library_study | 晚自习月光/图书馆自习 |
| va_theater_sports_day / award_stage / gate_dusk | 运动会冲线/颁奖/放学黄昏 |
| va_theater_exam_monthly / exam_final / exam_zhongkao / exam_gaokao | 考试族 4 张(月考巡考/期末黑板/中考/高考横幅),文字与语义相符 |
| va_theater_banner | 演出叠层横幅(金底墨字「月考进步表彰」) |
| 结论 | **16 张产线图裁切/映射/素材质量全过**;待机墨底问题见 V2(与图无关) |

### 考试界面(§6)
| 帧 | 内容 |
| --- | --- |
| va_exam_monthly | 月考半考半课盘;**V1 铁证(3 题格空白)** |
| va_exam_final | 期末考试日(W6D4) |
| va_exam_placement | 高一 W1D1 分班考(半考半课;**W1 观察项:盘面无考题格无标识**) |
| va_exam_zhongkao / va_exam_zhongkao_drawn | 中考 Boss 盘(考题格渲染正常,对照 V1 的半考半课路径);**V4 铁证:右栏答题池+📊 三能量条整区被挤出面板** |
| va_exam_gaokao | 高三 Boss 盘 |
| va_result | 中考·留级+补考 offer 页(「总分 116/基准 1500」公式行/「距[普通]:总分还差 34.5 分」/「申请补考(1 回合)」契约,44px 旁白条单行 ✓) |

### 周日喘息/异常天(§7)
| 帧 | 内容 |
| --- | --- |
| va_rest_day | 喘息日全空白盘+活动抽取卡+换课按钮;V10 |
| va_sick | sick 周(weekEvent 夹具,「🤒 周事件:生病请假」) |
| va_sars | sars 周(weekDays=2 夹具,「😷 周事件:非典停课」) |
| va_swap_idle / va_swap_done | 高一换课按钮待机/点击后(错误气泡「督导仪:🗓 未知科目」滞留,V11) |

### 结局流+批 4 新 UI(§8)
| 帧 | 内容 |
| --- | --- |
| va_school_cards | 选校 6 档卡(fixture 850 分):门槛可读行「总分需 270 分(当前 850);数学课需 C 级(当前 F 级)」/校风倍率/可得物品直列;4/6 未达标灰钮+右上「✗ 分数已过线,门槛未达」状态行 |
| va_school_sel | 报考选中态:底部确认钮变红带校名「确认报考:普通高中 →」(选中卡红框在滚动区外,批 4 verify §C 断言边框色差) |
| va_school_low | 400 分夹具:未达标 disabled+保底报考(🛟) |
| va_ending_card | 结局报告页**三段卡全要素**(seed 真实落榜结局「没有寄出的报名表」):①16:9 卡面(art_prod relapse 图)+情绪色金框 ②methodBeat 文字拍(%s=「错题本(三刷法)」引擎替换 ✓) ③前世对照行「[第 2 世·现世回响]」+原结局档案行;判官尾声文案+「开始下一轮训练」 |
| va_ending_beat1..3 | 尾声幕逐拍(黑幕胶片风:人生评分/录取线/逐拍文字+「点击快进·Esc 跳过」) |
| va_ending_permitted | 尾声推进后「带什么回下一轮训练」KeepLayer(跨世遗产 3 遗产+免修 3+1 契约)——**证书视图未截到**(切视图后仍渲染报告页,登记;批 4 verify §D 有 certificate 断言) |

---

## 五、已核未复发清单(对照 docs/评审/UI审计修复报告-20261229.md)

20261229 审计修复 24 项,本轮逐屏复核,**18 项确认未复发**:

| # | 项 | 本轮证据 |
| --- | --- | --- |
| 1 | 盘面下标对齐(转置修) | 各盘帧格位与课表/读数一致 |
| 2 | 顶栏商城入口 | va_daily 顶栏「🏪 商城」在 |
| 5 | ModalDim 暗化+拦截 | va_shop/va_bag 采样暗化均匀(243→126≈0.52) |
| 6 | 督学仪气泡常驻 | va_daily「督学仪:宿主终于想通了?别半途而废。」 |
| 7 | 存档时间本地时区 | va_title_have「12-31 12:58」 |
| 9 | 规则 §2 读引擎常量 | 「定向抽取每周 3 次免费、30 积分可再抽」「评价分 8/次(每周限 2 次)」 |
| 10 | 装备「触出口」前缀剥离 | va_shop 扩容卡无前缀 |
| 12 | 考试报告中文名/总分口径 | va_result「期中考 · 学段标兵」「总分 240 / 基准 500」 |
| 13 | 读数窗结算后保留收益 | va_play_final「今日收益·经验 +3.4·积分 +4.7」 |
| 14 | 章目标标题拆行 | va_daily「章目标:邻接布局」+条件句独立行 |
| 16 | 旁白条单行省略+tone 着色 | 全帧旁白 44px 单行;负面红 ❗/道具金/习惯绿分色在帧 |
| 17 | 新周提示刷新 | va_daily 开局「阳光洒进教室……」 |
| 18 | 结算收尾指引 | 「本周最后一天已结算·经验 +4.2·积分 +5.9——点『下一天』并入周结、进入下周」(44px 单行 ✓) |
| 19 | 背包居中+网格自适应 | va_bag |
| 21 | 报告/结局卡 28px 内边距 | va_result |
| 23 | 设置页「功能显示」标签 | va_title_settings |
| 24 | 高二选科按钮左对齐 | va_senior2_daily |
| 11 | 选校门槛可读化 | va_school_cards(门槛行「需 %d 分」+单科缺口+校风可读) |

**本轮未重验**(原生 tooltip 离屏不可截/序章逐幕逐拍未截图,引 20261229 结论):#1 悬停镜像格、#3 拉杆失败反馈、#4/#22 序章层序与排版、#8 玩法指南卡、#15 抽取卡 tooltip、#20 考前冲刺选科(SubjectPickLayer,本轮截到的是高二 TrackLayer)。A 系未决项(像素/emoji 混用、原生 tooltip 风格、1024×768 实机小字)维持原登记。

### 周口径目检专项(批 3 文案批后续)
规则页+盘头+旁白+商城全帧目检:**无「本周结算/下一周」类旧口径残留**;出现的「每周」均为真周机制(定向抽取每周 3 次/付费加转每周 2/课表一周一定/周事件/周日喘息/章目标周条件),与 docs/v13_ui_copy_report.md §3 保留清单一致。

---

## 六、探针脚本说明(登记)

- `godot/tools/_vis_audit_shots.gd`:主探针,7 节产出 56 帧(标题/日常弹层/结算/剧场 16 图/考试线/高三线/结局线)。内含:窗口 1280×720 自愈、决策弹层自动清理(可 `keep_popups` 保留)、result 全路由分流(复刻 UI handler:makeup/gaokao-fail/school 保底链/ending/stage)、exam unit cond 用 `day_kind_of` 纯函数(`state.dayKind` 在 Boss 考试 `start_exam` 路径残留旧值,探针曾因此穿过中考直接升段)。
- `godot/tools/_vis_audit_ending.gd`:结局组补截(选校卡/选中态/三段卡/尾声拍/KeepLayer),结局用 fixture(落榜 result→finalize)免真实推进。
- 复拍:`APPDATA=$(mktemp -d godot-visaudit.XXXXXX)` 隔离 + `--import` 后窗口模式直跑。
- 运行前提:`Godot --headless --path . --import` 一次(worktree 缓存纪律,见 §二-2)。

## 七、停止点确认

零码改动(唯一新文件=探针脚本+本文,均已登记)、未合并、未导 exe。缺陷清单交主控,修复批在批 4 合并后统一做。
