# Steamworks 成就表（13 结局 = 13 成就）· Steamworks 准备批

> 本批为纯准备：只有表 + 骨架（`godot/scripts/achievements.gd`，stub 后端），不装 Steamworks SDK、不加编译依赖。
> 数据源：`godot/data/endings.json`（13 结局）· `docs/v10_parity_baseline.md`（V10 基线）· `tools/probe_matrix_v10.gd`（13/13 可达）。

## 成就总表

| # | Steam API Name（定稿） | 显示名 | 隐藏 | 解锁条件（映射结局） | 结局引擎判据（engine.gd `compute_ending`） |
|---|---|---|---|---|---|
| 1 | `perfect_life` | 满分人生 | 否 | 结局 `perfect` | 顶尖/国际名校 + 学力 ≥66 + 习惯 ≥5 + 心态稳 |
| 2 | `comeback_story` | 逆风翻盘 | 否 | 结局 `comeback` | 985/重点本科 + 习惯 ≥4 + 转学或留级 1 次（单世逆袭） |
| 3 | `balanced_life` | 均衡一生 | 否 | 结局 `balanced` | 重点本科 + balanced 性格 |
| 4 | `specialty_path` | 特长生路 | 否 | 结局 `specialty` | 艺体院校 + 爱好或体能 ≥70 |
| 5 | `going_global` | 国际视野 | 否 | 结局 `intl` | 国际名校 + 英语 C 档（等级 ≥3）+ 爱好 |
| 6 | `ordinary_life` | 普通本科 | 否 | 结局 `ordinary` | 兜底：普通本科稳定毕业 |
| 7 | `junior_college` | 专科报道 | 否 | 结局 `zhuanke` | 高考补考未过（makeupBail）保底专科 |
| 8 | `relapse` | 肄业人生 | 否 | 结局 `relapse` | 留级 ≥2 / 学力 <16 / 负面习惯 ≥3 |
| 9 | `judges_favor` | 隐藏·判官好评 | **是** | 结局 `judge` | highUniRuns ≥2 或 lifeScore ≥95（多世累计） |
| 10 | `burnout_at_top` | 功成身病 | 否 | 结局 `burnoutTop` | 顶尖/国际名校 + 透支（burnout ≥3 或负面 ≥3） |
| 11 | `layoff_letter` | 优等生的裁员信 | 否 | 结局 `layoff` | 985 或重点本科 + 透支 |
| 12 | `small_joy` | 小确幸 | 否 | 结局 `smallJoy` | 普通本科 + 健康（压 ≤50 / 心 ≥55 / 有爱好）+ 习惯 ≥4 |
| 13 | `desk_at_2347` | 又倒在工位 | 否 | 结局 `burnoutDead` | 透支 + 非顶尖/重点院校 |

描述文案（成就页展示用）与引擎判据逐条同源：短句取自 `endings.json` 各结局 `text`/`sysLine` 语感，判据取自 `engine.gd:compute_ending` 的分流条件（只读引用，不改引擎）。

## Steam 后台配置对照

- 成就 API Name = 上表第二列，**定稿后不可再改**（改则已解锁记录失配）。命名纪律：小写蛇形，与项目其余 id（`u_top`、`cuotiben`）风格一致。
- 每条在 Steamworks 后台需填：API Name / 显示名（中文）/ 描述（中文）/ 显示进度=关 / Hidden=仅 `judges_favor` 勾选。
- `judge` 为隐藏成就，对应结局本身也是图鉴隐藏项（B35 图鉴 13 格同源 `endings.json`），两处行为一致。

## 运行时接线（本批未接线，实装批落地）

引擎结算回调唯一入口：`game.gd` finalize 分流（`compute_ending` 返回、`meta.endings.append` 之后）。届时：

```gdscript
var ACH := preload("res://scripts/achievements.gd").new()
ACH.notify_ending(str(ending.id), int(meta.get("life", 1)))
```

- `notify_ending` 内部：查表 → 重复去重 → 后端解锁（stub：print + `stub_log`）→ `achievement_unlocked` 信号（UI 成就弹窗可听）。
- 未知结局 id 返回 `ok=false`，不炸引擎（打点处传错 id 的哨兵）。
- 跨世持久化决策（本进程内存 vs 随 meta 落盘 vs Steam 后端远端为唯一事实源）留待实装批拍板；挂载方式（autoload vs 结算处临时实例）同批定。
- headless 验收：`Godot --headless --path godot --script res://tools/verify_achievements.gd`，断言 13 结局↔13 成就一一对应 + stub 打点全触发。

## V10 基线可达性

`probe_matrix_v10.gd` 13/13 结局可达，故 13 成就全部可解锁，无死成就；`docs/v10_parity_baseline.md` 40 行模拟分布中 `judge` 稀释（sim 策略不练 thinking/logic），实机多世累计可触发。
