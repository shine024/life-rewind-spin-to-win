# V15 P0 弹层体系修·收口报告(2027-01-02)

> 批次:`外部执行计划 §3.1`(P0 弹层四件);落地提交 `6b242d5`(V15 P0 弹层批),本报告为收口件(验收门补全+WIP 处置落档)。
> 前置评审:`docs/v15_playability_review_20270102.md` 1.5-a/1.5-b/1.5-j + `docs/v13_ui_visual_audit_report_20261231.md` 审计 V5 残留。

## §0 断跑 WIP 处置(外部执行计划 §1 二选一——**选 B:弃用 WIP,以已落地批为准**)

- **背景**:原外部 worker 因 API 限额中断,未提交改动滞留在 `shine024/p0-modal` 工作树(`F:/deer-flow/Life Rewind Spin to Win/p0-modal`):`main_ui.gd`(+121/-16)、`verify_ui_flow.gd`(+49)、探针 `_v15_p0_shots.gd` 与 `v15p0_base_*` 帧一批(均未提交)。
- **处置依据**:main 在 WIP 断点之后已独立落地完整 P0 批(`6b242d5`,02:48):四件全修+`_v15_p0_probe.gd` headless/真窗口双模式 14/0+十套电池绿+帧证入库。对 WIP diff 全量审阅确认:其改动为同一四件的**早期迭代**(冲动横排卡/`_fit_overlay_card` clamp(320,640)/learn_card 挂起/BossPreview 单一来源),与落地版(`_fit_modal_height` clamp(330,604)+`_modal_choice_open` 判据+boss_phase 强制关层)同构但更粗糙,无落地版缺失的增量;其 `verify_ui_flow.gd` +49 行的 impulse 断言意图已由本收口批按落地 DOM 重新补进(见 §2 门②)。
- **动作**:WIP 代码**不合入**;其 `v15p0_base_*` 修前帧(在 base=3bc2f9b 时点实拍,真实崩坏态)作为本报告「前」侧证据**仅图像入库**(`godot/ui_review/v15p0_base_*.png`),代码与探针弃用。工作树本身保留原样不清理(非本仓库目录,留档)。

## §1 逐条根因与修法(落地版 `6b242d5`,此处归档根因)

### ① 冲动卡弹窗选项区布局崩坏(评审 1.5-a,P0)

- **现象**:选项 1 字宽竖排/逐字换行,新一世首次弹窗必现(五阶段无条件复现)=核心交互不可用。
- **根因**:`_impulse_show` 的 `meta("menu")` 自 T18 起是**横排卡容器 HBox**,旧代码仍按竖排直塞「按钮+长 desc 标签」进 HBox——全部子项横向挤进一行、无 expand 标志只拿 min size,按钮 clip_text ≈28px、autowrap 中文标签被压成 1 字宽竖条。
- **修法**:与 `_choice_show` 卡片布局对齐重建——`menu → content VBox(占满) → cards HBox → 每选项一张卡(按钮+desc 卡内竖排)`;desc `AUTOWRAP_WORD_SMART` 在卡内换行不再逐字竖排。`remove_child` 先行防旧子节点滞留致 `_fit_modal_height` 虚高(实测同步量 1611)。
- **帧证**:前 `v15p0_base_a_impulse_{libNews,gameTempt,comicTempt}.png`(三条目逐一崩坏态);后 `v15p0_impulse_{libNews,gameTempt,comicTempt}.png`(收口批按验收门①补拍三帧)+ 探针宽度断言 `选项卡宽 328 > 200`(旧崩坏态≈1 字宽)。视觉复核:标题「⚡ 冲动卡:图书馆新书到」/按钮「去」「错过」/desc「语文课今日 ×1.1」全可读,横排正常。

### ② learn_card 首获卡盖周事件选项区(评审 1.5-b)

- **现象**:learn_card(批2 队列,2.2s 淡出)与 choice/impulse 弹层同拍互踩,首获卡压住周事件选项(评审帧 `v15_walk_choice_phone.png`:「沉迷手机」左选项被「习惯点亮」卡盖住半截)。
- **根因**:两套系统各自挂层无协调——learn_card 直挂 root,choice/impulse 走 MODAL_LAYERS,同拍时无仲裁。
- **修法**(选「挂起」,报告写明):`_process` 弹层仲裁处加 `_modal_choice_open()` 判据——choice_pending 或 impulseChoice 待应对时 learn_card 队列**挂起**,弹层收口后 `_refresh` 续弹。纯 UI 层,learn 数据不丢(队列保序)。
- **帧证**:前 `v15p0_base_b_learn_choice.png`(盖选项区);后 `v15p0_learn_choice.png`(choice 在场 learn 卡不在屏——视觉复核「互斥测试」弹窗完整可见、零遮挡)+ `v15p0_learn_resume.png`(choice 关闭后 learn 卡续弹可读)。

### ③ V5 弹层下半空白(审计 V5 残留;604 固定高短弹层留 ~40% 空白)

- **现象**:短内容弹层(冲动卡/日计划等)固定 604 高,下半大面积空白。
- **根因**:fixexamui 批把自适应高度整体回退为固定 604(教训:首版 360 保底曾把 KeepLayer「不选免修」挤出可视区,training 链坐标点击断言挂)——回退把「防挤出」和「收空白」一起牺牲。
- **修法**:新增 `_fit_modal_height(layer)`——按「滚动区外常驻项+内容 min 高」clamp(**330, 604**);`_overlay_stack` 挂 card meta;`_fit_pending` 走 `_process` 次帧兜底(headless --script 下 deferred 不落、同步量被未布局 label 虚估顶满,两坑均有实测注释);**KeepLayer/ExamReview 长菜单维持固定 604 不接入**(防挤出回归——全部按钮在滚动区外恒可点,golden rule:验收脚本坐标点击=金标准)。
- **帧证**:前 `v15p0_base_a_impulse_*.png`(604 恒高+下半空白,与①同帧双证);后 `v15p0_impulse_*.png`(实高 330)/`v15p0_dayplan.png`(383)+ 探针断言「冲动卡高度自适应 330∈[330,604]」「冲动卡实高 < 480(旧恒 604+40% 空白)」。

### ④ BossPreviewLayer 跨学段残留(评审 1.5-j)

- **现象**:中考预告页遮挡高一全程(v15w2_08/10)、一生一次高考结局层被压(v15w2_19)、考试局内点「开考」后层挂 6 天——三处失效同源。
- **根因**:`_refresh` 里 `if boss_exam: show else: 只复位标记不关层`——else 分支不收层,残留到跨 `start_next_run` 相位。
- **修法**:显隐**单一来源化**——非「phase=exam 且 Boss 大考」相位一律 `$BossPreviewLayer.visible = false` 并按相位复位「已看」标记(同考试局内点开考后不重弹,防关→复位→重弹死循环);`start_next_run`/`start_next_life` 换 state 后 state_changed→本段重跑=升段/跨世强制复位自然覆盖,无需额外钩子。
- **帧证**:前 `v15p0_base_c_boss_preview.png` / `v15p0_base_c_next_run_residue.png` / `v15p0_base_c_after_go_residue.png`;后 `v15p0_boss_closed.png`(日常相位预告层已收)+ 探针断言「离开考试相位 BossPreview 强制关层/标记随相位复位」+ 入口链实证 `8131e3b`(`_v15_exam_probe.gd` 13/0:中考 Boss 局构造→预告页正确弹出→点「开考」关闭→考试局内 state_changed 不重弹)+ 收口批 walk2 全程重跑帧(修后 `v15w2_08/10/15/19`,见 §3)。

## §2 验收门对账(外部执行计划 §3.1 五项)

| 门 | 要求 | 状态 |
|---|---|---|
| ① | 三冲动条目(libNews/gameTempt/comicTempt)探针截图选项可读 | ✅ 收口批扩展 `_v15_p0_probe.gd` 三条目逐一走(每条目 9 断言:可见/高度/卡数/逐卡宽>200/实高<480/关层),`v15p0_impulse_{libNews,gameTempt,comicTempt}.png` 三帧入库+视觉复核可读 |
| ② | verify_ui_flow 补 impulse 弹层按钮可见断言 | ✅ 收口批在 `verify_ui_flow.gd` §3b 注入断言(卡数>0 且逐卡宽>200/应对后关层)——落地批时该断言误落在 main_v14,现按门归位;ui_flow 全绿 |
| ③ | learn_card+choice 同拍帧目检不遮挡 | ✅ `v15p0_learn_choice.png`(在场帧 learn 不在屏)/`v15p0_learn_resume.png`(续弹帧)+ 探针双向断言(挂起/续弹);期间修掉一处探针自身缺陷(拍帧前未关 settle 掷出的冲动分量,同拍帧主体被 ImpulseLayer 抢镜) |
| ④ | 高考结局层无遮挡帧 | ✅ 探针「非考试相位强制关层」断言+`v15p0_boss_closed.png`;walk2 全程重跑修后帧 `v15w2_19_ending.png`(见 §3)+ `8131e3b` 考试入口链实证 13/0 |
| ⑤ | ui_flow/main_v14/secondary_ui/v13_fix_examui/batch4 全绿 | ✅ 收口批实测:ui_flow「T4+T5+R3 UI 全流程验收:全部通过」(含新断言);main_v14「V14 主界面验收:全部通过 ✓」EXIT=0;secondary_ui EXIT=0;FIXEXAMUI 184/0 ALL PASS;BATCH4 315/0 ALL PASS |

探针终态:**28 checks, 0 failures**(headless 与真窗口双模式各一遍;14→28=三条目扩展+帧产出)。

## §3 walk2 全程重跑(修后帧刷新)

`_v15_walk2.gd`(seed 999,seed 前缀 walk1 读档链→期末→分班考→中考 Boss→高考→结局→跨世)在收口批 main 上全程重跑:`v15w2_*.png` 全套刷新为**修后态**——中考 Boss 预告页仅考试相位在场(`v15w2_12`),升入高一后无残留(`v15w2_08/10/15`),高考结局层无遮挡(`v15w2_19_ending.png`),跨世流转正常。评审 1.5-j 引用的旧 bug 帧(遮高一全程/压结局层)在 git 历史(`3bc2f9b` 时点)仍可查。

## §4 结论

P0 四件全部闭合并按外部执行计划验收门补全证据;断跑 WIP 按选 B 弃用(代码不合入、修前帧入库归档)。弹层体系回归防线:`_v15_p0_probe.gd`(28 断言)+ verify_ui_flow §3b + main_v14 冲动 DOM 断言三层。
