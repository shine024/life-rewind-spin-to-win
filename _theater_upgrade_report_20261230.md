# 小剧场 AI 生图动画升级报告(资产+独立组件批)

日期:2026-12-30 · 分支:shine024/narwhal · 任务:task_1fead9a1a0bf
制作人意图(docs/试玩反馈-20261230.md 第 3 条):sprite sheet 管线——一张图竖排 N 行=动画帧,脚本切片,进 AnimatedSprite2D。

## 0. 生图 prompt 清单(生成前登记,成本纪律 ≤40 掷)

风格锁(全 prompt 共享正向措辞,禁词已规避:体积光/长阴影/火光烟;零文字铁律:黑板一律 empty clean,无任何 signage):

```
retro pixel art game illustration, Kairosoft style cute chibi pixel art,
warm heartwarming school life mood, soft warm palette of cream, beige,
warm wood brown, sage green chalkboard and dusty teal, soft pastel shading,
hand-drawn storybook diary texture, clean crisp pixel clusters,
cozy nostalgic atmosphere, no text, no letters, no watermark
```

| # | 场景 id | 形态 | 行数 | 动效主题(帧间微妙差) | 对应演出 |
|---|---|---|---|---|---|
| 1 | classroom_listen | 静态 1024² | - | - | course(初中白天上课,默认) |
| 2 | classroom_exam | 静态 1024² | - | - | 考试周 |
| 3 | gate_dusk | 静态 1024² | - | - | prep(放学前) |
| 4 | evening_study | 静态 1024² | - | - | fallback(senior 晚感学段) |
| 5 | prize_award | 静态 1024² | - | - | habit good/获奖 |
| 6 | chalk_dust | sheet | 5 | 粉笔灰飘+头部轻晃+窗帘摆 | course 主动画 |
| 7 | rain_window | sheet | 5 | 雨滴滑窗+窗帘摆 | tone=bad/negative |
| 8 | sports_day | sheet | 5 | 彩旗飘+奔跑摆臂 | course pe/运动会 |
| 9 | festival_stage | sheet | 5 | 彩带飘+人群起伏 | event |
| 10 | evening_lamp | sheet | 5 | 台灯光晕呼吸+阅读轻点 | senior_y2/y3 course |

sheet 行数取 5 的原因:剧场带 1248×204(6.1:1),1024² 竖排 5 行→每帧 1024×204.8,与带比例几乎一致,STRETCH_KEEP_ASPECT_COVERED / cover 缩放裁切最小。

## 1. 资产(原型/生图/theater_20261230/ → godot/assets/theater/)

### 掷数台账(共 18/40,一次过无 prompt 级重掷)

| 场景 | t2i | i2i 去字 | 结果 |
|---|---|---|---|
| classroom_listen | 2(掷1 401 换 key) | - | r1 定稿 |
| classroom_exam | 1 | 2(掷1 401) | r1_dedub 定稿 |
| gate_dusk | 1 | 1 | r1_dedub 定稿 |
| evening_study | 2(掷1 401) | 1 | r1_dedub 定稿 |
| prize_award | 1 | 2(掷1 401) | r1_dedub 定稿 |
| chalk_dust | 1 | - | r1 定稿(sheet 一掷即中) |
| rain_window | 2(掷1 401) | - | r1 定稿 |
| sports_day | 1 | - | r1 定稿 |
| festival_stage | 1 | - | r1 定稿 |
| evening_lamp | 2(掷1 401) | - | r1 定稿 |

- 401=失效 key,轮换下一把即过(3 把 agnes key 轮换);全程无 403,未触发熔断,未启用灵耀备线。
- 5 张静态有 4 张烤字(墙上公告/黑板贴纸/奖状框伪字)——零文字铁律修复走 agnes i2i 去字(配方 key md §3.2,extra_body.image),构图/人物全保,黑板与墙面转空白。
- 5 张 sheet(t2i 直出「竖排 5 条带同构图微差」)一掷全中,条带间无分隔线,帧间为粉笔灰/雨滴/旗摆/彩带/灯晕微妙变化。
- 产物目录:原型/生图/theater_20261230/(r1/r1_dedub 原稿入库;_qc_row.png 为本地临时件不入库)。

### 入库

- 静态:godot/assets/theater/<id>.png ×5(1024²,组件 COVERED 自动中带裁切——中带构图抽查全部理想:黑板带/主角脸特写/黄昏门窗)
- sheet 帧:godot/assets/theater/<id>/frame_00..04.png ×25(1024×204,tools/_sheet_slice.py 等分竖切+统一帧高)
- .import ×30 由 godot --headless --import 生成,随资产入库

### 切片脚本(tools/_sheet_slice.py)

```
python -I tools/_sheet_slice.py --batch 原型/生图/theater_20261230 --out godot/assets/theater \
  --map "classroom_listen=static,...,chalk_dust=5,rain_window=5,..."
# 单发:--sheet <png> --rows 5 --out godot/assets/theater/<id>
# 静态:--static <png> --out godot/assets/theater/<id>.png
```

## 2. 组件 theater_stage.gd(godot/scripts/ui/theater_stage.gd,自包含新文件)

- `build_into(box: Control) -> Control`:建进 TheaterBox,视觉层序复刻原 _build_theater(SceneLayer 场景层 / WarmDim 暖压暗 / EdgeDim 上下渐变 / StageBody 演出叠层),返回 body 供接线方挂演出件(飘字/横幅/小人逻辑不变)。
- `set_scene(id)`:id ∈ SHEET_SCENES → AnimatedSprite2D(SpriteFrames 5 帧循环 3.2fps,手动 cover 缩放满铺);id ∈ STATIC_SCENES → TextureRect(COVERED);资产缺失 → classroom_wide fallback → 面板底色。
- `pick_scene_id(type, subject, tone, stage_id, is_exam)` / `set_scene_for_event(...)` 映射表:pe→sports_day、course→chalk_dust(senior_y2/3→evening_lamp)、event→festival_stage(坏→rain_window)、prep→gate_dusk、exam→classroom_exam、negative/bad→rain_window、habit good→prize_award、fallback→classroom_listen(senior→evening_study)。1650 组合完整性断言:结果恒属已知 10 场景集。
- `set_playing(on)` 播/停;`current_scene_id`/`fps` 可读可调。
- 红线遵守:main_ui.gd / board_cell.gd / engine.gd 零改动(git status 证)。
- 同帧连切场景用 remove_child+free(queue_free 占名一帧导致同名节点改名,get_node 断空——已修并登记)。

## 3. 接线 diff(留给合并后 follow-up,本批未动 main_ui.gd)

```diff
--- a/godot/scripts/ui/main_ui.gd   (_build_theater, ~L1330-1367)
@@
-	# 宽幅舞台:满员教室背景(v4b:classroom_wide.png …)+ 轻压暗 + 演出叠层
-	var wide_path := "res://assets/classroom_wide.png"
-	if not ResourceLoader.exists(wide_path):
-		wide_path = "res://assets/classroom_bg.png"
-	if ResourceLoader.exists(wide_path):
-		var bg := TextureRect.new()
-		bg.texture = load(wide_path)
-		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
-		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
-		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
-		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
-		box.add_child(bg)
-	var warm := ColorRect.new()               # 轻压暗+暖色调 …
-	warm.color = Color(0.12, 0.08, 0.04, 0.16)
-	…
-	var dim_tex := TextureRect.new()          # V14 theater 上下压暗渐变 …
-	…
-	var body := Control.new()                 # 演出叠层 …
-	body.set_anchors_preset(Control.PRESET_FULL_RECT)
-	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
-	box.add_child(body)
+	# 小剧场 AI 生图舞台组件(20261230 批):场景层/压暗/渐变/演出叠层全由组件复刻
+	var stage_comp := TheaterStage.new()
+	var body: Control = stage_comp.build_into(box)
 	box.set_meta("body", body)
+	box.set_meta("stage_comp", stage_comp)
@@ (_show_stage_event 或 _play_stage 入口,按演出线切场景)
+	if box.has_meta("stage_comp"):
+		var sc: TheaterStage = box.get_meta("stage_comp")
+		sc.set_scene_for_event(str(l.get("type","")), str(l.get("subject","")),
+			str(l.get("tone","")), str(G.state.get("stageId","")), is_exam)
```

其余(飘字 _spawn_stage_actor / 横幅 _spawn_stage_banner / 跳过 gui_input / Timer / meta playing/text)全部照旧,组件不碰。接线后 set_scene_for_event 每场演出换一次背景;跳过演出只清 body,背景保留至下一场。

## 4. 验收(全绿)

- `verify_theater_stage.gd`(新,headless 组件级):18 PASS——资产完整性(静态 5 张 1024² + 25 帧 1024×204)/映射表(12 定向+1650 组合完整性)/build_into 层序/sheet→AnimatedSprite2D(5 帧、循环、3.2fps、cover 满铺、0.7s 内帧推进)/静态→TextureRect COVERED/未知 id→classroom_wide fallback/set_scene_for_event 桥一致。
- `verify_ui_flow.gd`:28 PASS,「T4+T5+R3 UI 全流程验收:全部通过 ✓」
- `verify_main_v14.gd`:「V14 主界面验收:全部通过 ✓」(未动 main_ui,零影响确认)
- `git merge main`:Already up to date(分支与 main 同顶 d234073,无冲突)
- 视觉帧(窗口模式 _theater_shot.gd,组件驱动不碰 main.tscn):godot/ui_review/theater_static_*.png ×5 + theater_anim_*_f0/f2.png ×10 + theater_compare_classroom.png(现役 classroom_wide vs 新 chalk_dust 帧并排,风格同族:暖木教室/绿黑板/白衬衫红领巾,新图 chibi 开罗味更浓、饱和略亮);chalk_dust f0/f2 像素差 bbox=(0,0,999,156) 证帧动画真实变化。

## 5. 样帧与风格对比(全路径)

- 对比图:godot/ui_review/theater_compare_classroom.png
- 动画样帧:godot/ui_review/theater_anim_chalk_dust_f0.png / theater_anim_chalk_dust_f2.png(同场景不同帧)
- 静态样帧:godot/ui_review/theater_static_prize_award.png(中带特写构图)/ theater_static_classroom_listen.png 等 ×5
- 资产:godot/assets/theater/(静态 5 + sheet 帧 25 + .import 30);原稿:原型/生图/theater_20261230/
- 生图脚本:tools/_theater_gen_20261230.py(t2i)/ tools/_theater_i2i_20261230.py(去字)/ tools/_sheet_slice.py(切片);key 运行时从 md 解析,零 key 入库

## 6. 遗留与登记

- 接线 follow-up:§3 diff,合并后由 owner/main_ui 领域批次落地(本批红线未动)。
- subject_pick 同构风险、B31 徽章化等既有登记项不受影响。
- 本机临时件:原型/生图/theater_20261230/_qc_row.png(质检拼图,可删);tools/_theater_gen/_i2i 含 --only/--key-md 参数可复跑续批。
- 场景扩位:SCENES 清单+映射表加行即可支持更多场景(sports_day 竖排 5 行配方已验证可复制)。
