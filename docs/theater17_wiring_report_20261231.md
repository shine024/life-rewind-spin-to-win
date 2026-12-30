# #17 剧场扩容接线批报告(2026-12-31)

分支 `shine024/theater-expansion-wiring`(基座 = merge 90d345d,fast-forward,含 V13 批 1 日循环地基与 art_prod/theater 12 张量产图;任务行文分支名 `shine024/theater-wiring` 与协调者实建分支名不一致,以实建分支为准,未另行开新支)。停止点遵守:未合并 main、未导 exe。

## 1. 交付物

| 文件 | 改动 |
| --- | --- |
| `godot/scripts/ui/theater_scene_map.gd`(新增) | 产线场景注册表 + 纯函数选路:PROD_SCENES(12 张)/season_scene_of_month(逐月)/SUBJECT_SCENE 课型表/EXAM_DAY_KINDS 考试日族/pick_prod_id 总入口 |
| `godot/scripts/ui/theater_stage.gd` | set_scene 增产线分支(产线优先于同名旧景);set_scene_for_event 增可选参 day_kind/month,先查映射表命中用新图,未命中回退 pick_scene_id 既有链;pick_scene_id 本体一字未动 |
| `godot/scripts/ui/main_ui.gd` | 仅 _play_stage 剧场带段落:调用点读 `Game.F.day_kind_of(state)` / `Game.F.era_month(state)` 传入(V13 日循环状态作映射输入);其余段落零改动 |
| `godot/tools/verify_theater_stage.gd` | 新增 §1b 产线资产完整性、§2b 产线映射逐条断言、§3b 接线桥断言与选路确定性双跑 |
| `godot/tools/_theater_wired_shot.gd` | 两处截图名改为产线命中实况(lesson_math/gate_dusk) |
| `godot/ui_review/theater_wired_*` | 4 帧重摄:①lesson_math 产线 ②festival_stage 回退 ③gate_dusk 产线 ④rain_window 回退(旧 chalk/gate 两帧 git rm) |
| `docs/theater17_wiring_report_20261231.md` | 本报告 |

零 engine.gd 改动、零平衡改动、TheaterBand 以外 UI 零改动、art_prod 图像只引用未修改——均已达。

## 2. 映射设计(纯函数,verify 逐条断言)

pick_prod_id 优先级镜像旧 pick_scene_id 链,日类型作为全天上下文插在考试族之后:

1. **考试日族**(day_kind ∈ exam/final/monthly/placement,含 Boss/期末/月考/分班考)→ `""`(产线 12 张无考试图,显式未命中 → 回退既有 classroom_exam;theater_stage 侧 is_exam_eff = is_exam ∨ is_exam_kind,链不断)
2. **pe** → sports_day(运动会节点;与旧 sheet 同名,产线新图胜出)
3. **habit+good** → award_stage(颁奖节点,旧 prize_award 的产线同位升级)
4. **review / rest**(复习日/周日喘息日,V13 新日类型)→ library_study(图书馆自习)
5. **course**:senior_y2/y3 → evening_selfstudy(晚自习节点,旧 evening_lamp 同位);科目入表(math/english/physics/chemistry/biology)→ lesson_math / lesson_english / lab_science;其余科目(chinese/politics/history/geography 等)→ 四季教室月分变体
6. **event** → `""`(回退 festival_stage / rain_window;产线无情绪图)
7. **prep** → gate_dusk(放学大门黄昏节点)
8. **negative / tone=bad** → `""`(回退 rain_window)
9. **senior_y2/y3 默认**(behavior/stat/method 等其余线)→ evening_selfstudy
10. 其余 → `""`(回退 classroom_listen 等)

**月分→四季**:3-5 spring / 6-8 summer / 9-11 autumn / 12-2 winter(era_month 插值月,12/1/2 含越界防御归 winter)。

**回退链保真**:set_scene 产线分支置顶但带 ResourceLoader.exists 前置,产线图缺失逐级下探 sheet → assets/theater 静态 → classroom_wide;未命中族(event/negative/bad/初中默认)全走旧链,verify §2 断言原样保留全绿。

## 3. 验收终态(全部实测于本 worktree,--import 后)

| 门 | 结果 |
| --- | --- |
| verify_theater_stage | **ALL PASS,33 项**(旧 17 项全保留 + 新 16 项:产线资产 12 张 6:1 尺寸、12 逐月映射、5 课型、6 节点、6 日类型、5 未命中回退、55440 组合完整性越界、接线桥 10 项、同输入双跑场景序列逐字节全等、输入变化序列不同) |
| 同 seed 双跑逐字节 | 组件级:verify §3b 同输入两实例场景 id 序列逐字节全等(6 步);模拟级:verify_day_v13 D12 同 seed 双跑逐字节(45/0 全绿,十四脚本回归一并复证) |
| verify_day_v13 | 45 PASS / 0 FAIL |
| verify_edu_v12 | 46 PASS / 0 FAIL |
| verify_board_v11 | 43 PASS / 0 FAIL |
| verify_full_life / verify_ui_flow / verify_config / verify_save / verify_legacy_save / verify_content / verify_achievements / verify_title | exit 0 全绿 |
| verify_main_v14 | **干净 APPDATA 下 exit 0 全绿**(见 §4 污染注记) |
| verify_secondary_ui / verify_training_reincarnation | 隔离 APPDATA(godot-secondary-ui.* / godot-training-reincarnation.* 新目录)下 exit 0 全绿 |
| 窗口截图冒烟 | 4 帧重摄入库,lesson_math/gate_dusk 产线图确认入带,演出叠层/横幅/飘字共存,festival/rain 回退链实况确认 |

## 4. 边界外发现(预存在,非本批回归)

- **verify_main_v14 对 user:// 存档敏感**:脏 APPDATA(被 verify_full_life 等先跑写档)下结算流 5 项 FAIL;换干净 APPDATA 即全绿。该脚本无 verify_secondary_ui 式隔离守卫也无 fresh meta 注入——预存在测试卫生问题,登记不修(不在本批范围)。
- verify_secondary_ui / verify_training_reincarnation 的隔离 APPDATA 要求为脚本自带守卫(非回归),按其要求以新目录跑通。

## 5. 遗留登记

- 考试日族无产线图(12 张未含考试场景),底图沿用旧 classroom_exam——美术补图后只需在 EXAM_DAY_KINDS 分支填 id,链式结构不动。【已收口 2026-12-31 补图叠提交:exam_monthly/exam_final/exam_zhongkao/exam_gaokao 四张入库,exam_scene_of 映射 monthly→exam_monthly/final→exam_final/placement→exam_zhongkao/exam Boss 按学段分流 junior→zhongkao·senior→gaokao,缺图仍下探旧链 classroom_exam 兜底;PROD_SCENES 12→16 张,verify_theater_stage ALL PASS(产线资产 16 张/8 日类型逐条/桥 4 条考试断言+旧链兜底断言)】
- art_prod/**/*.png.import 不入库(沿 art-prod-batch1 分支惯例):各 worktree 验收前须 `--headless --import`(B37 已登记的 worktree 纪律),新脚本 theater_scene_map.gd 的 .uid 已入库。
- 素材实际命名与任务行文差异(以目录为准):任务 evening_study→实际 evening_selfstudy;award→award_stage;math/english→lesson_math/lesson_english;lab→lab_science;library→library_study;四季=classroom_{spring,summer,autumn,winter}。
- 合并预期:与 bowfin 批 2(engine.gd 为主)冲突面 = main_ui.gd 仅 _play_stage 一段(其余未动)、theater_stage.gd 全文件(对方零触碰)、theater_scene_map.gd 新文件——冲突最小化已按约束执行。
