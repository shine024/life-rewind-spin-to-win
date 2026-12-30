# B37 · V11 分布再平衡（B36 后）· 交付报告

> 日期：2026-12-30。分支 `shine024/v11-rebalance-reexport`（基线 871c85d 小剧场接线批）。
> 前置：B36 报告（docs/b36_v11_redesign_report.md）§三登记的分布漂移（200 档定性）：smart 满分 7→22%、
> random 普通本科升 55%。本批=2000×2 档基线复测→旋钮迭代（4 轮 300 档探针）→达门→终局 2000×2 验收。
> 全部改动=engine.gd 表值/系数 4 处，0 结构变更，VERSION 保持 11。

## 一、基线复测（2000×2=4000 档，B36 终态常数）

合并双策略口径（下同）：

| 指标 | B27 基线（4000 档） | B36 后实测（4000 档） | 门 | 判定 |
|---|---|---|---|---|
| ordinary（普通本科） | 32.6% | **41.5%** | ≤35% | ✗ 超门 |
| ≥5% 结局个数 | ≥6 | **5 个**（ordinary/perfect/layoff/judge/burnoutDead） | ≥6 | ✗ |
| perfect（满分人生） | ~3.5% | **16.6%**（smart 23.0 / random 10.1） | 稀缺纹理 | ✗ 主漂移 |
| burnoutDead | 5.1% | 5.03% | ~4-6% | ✓ |
| comeback | 5.15% | 3.5% | ~4-6% | ✗ 略低 |
| 顶尖差（rank≥3：985+国际） | +76pp | **+66.8pp**（93.8% vs 27.05%） | ≥+20pp | ✓ |
| smart 学力 avg / lifeScore avg | 48.8 / ~93(中位) | 48.5 / 87.5 | — | 分布下移 |

漂移源定位（探针实测反证）：
1. **保底垫高非主源**：SUBJECT_BASE_GRANT 10→5 探针（300 档）显示 random 重点本科带 55.95%→56.7% 纹丝不动——
   保底=全策略均匀加成，不改相对位次，带级近惰性；真实效应在留级（0.06→0.11）与 comeback（2.85→6.3%）。
2. **评价分装备链是 smart 985 带引擎**：REVIEW_PRICES ×2 探针（i2）smart 985 带 53.7%→18.7% 塌缩、
   judge 16.3→3.3%、合并 ordinary 50.2% 更糟——评价分消费口收紧=压缩到中带，方向反；×2 破坏「≈积分÷6」
   设计比线，全部回退（敏感性数据存证=取舍真实存在的证据）。
3. **ordinary 洪水主源=V11 lifeScore 分布下移使 judge 92 门脱靶**：smart lifeScore avg 87.5（B27 中位 93），
   90-92 分带 985 局失去 judge 出口→积压 ordinary（smart 侧 27%）。
4. **perfect 通胀=国际带膨胀+学力门 40 脱靶**：B36 后国际带 smart 26.5%（评价分加转+保底抬学力），
   perfect 学力门 40 在学力通胀下不再稀缺。

## 二、旋钮前后值（engine.gd，4 处）

| # | 旋钮 | 前（B36） | 后（B37） | 理由 |
|---|---|---|---|---|
| 1 | `SUBJECT_BASE_GRANT` | 10.0 | **5.0** | 保底机制保留、量减半；直接响应「保底不等于躺赢」体感门；带级影响近惰性但回收 135→67.5 经验/学段注入，留级/comeback 链活性↑（0.06→0.11 / 3.5→6.7%） |
| 2 | `OVERFLOW_REVIEW_RATE` | 0.1 | **0.05** | 溢出转化率减半——评价分通胀回收，装备购买反馈减弱（与 #1 同向） |
| 3 | judge 单世高分门（compute_ending） | lifeScore ≥92 | **≥90** | V11 lifeScore 分布下移（avg 87.5）使 92 门脱靶；90-92 分带 985 局回归 judge 出口；B27 旋钮#14 同旋钮数值再校准 |
| 4 | perfect 学力门（compute_ending） | academic ≥40 | **≥45** | V11 学力通胀下 40 门不再稀缺（合并 16.6% vs B27 3.5%）；45 门使满分回归稀缺纹理，失配者落 intl 既有出口（国际带本就 26-37%） |

未动旋钮及理由：
- `REVIEW_PRICES`（×2 试探过冲：smart 985 带塌缩/合并 ordinary 50.2%）——回 ÷6 基准；i2 数据作为
  「评价分购买有真实取舍」体感门证据（价签 ±100% → smart 985 带 ±35pp，取舍敏感度充分）。
- `EXTRA_SPIN_REVIEW_COST` / `EXTRA_SPIN_PAID_CAP`——sim 探针实证付费口对分布惰性（每 settle 恰耗免费周额，
  付费路径 sim/UI 双侧常态不触发）；保留 B36 值 8/2。
- reviewGain 公式系数——与价签同经济口（i2 已证方向反），不动。

## 三、验收门（2000×2=4000 档，终态实测）

分布前后对照（合并双策略读数；前=B36 终态 2000×2 复测，后=B37 终态 2000×2）：

| 结局 | 前（B36 后基线） | 后（B37 终态） | 门 |
|---|---|---|---|
| 普通本科 ordinary | 41.5%（smart 29.45/random 53.5） | **34.88%**（smart 18.35/random 51.4） | ≤35% ✓（余量 0.125pp——薄，登记遗留） |
| 国际视野 intl | 1.1% | **16.1%**（smart 25.85/random 6.4） | ✓（国际带 lives 的自然出口；详见 §纹理） |
| 隐藏·判官好评 judge | 12.0% | **14.65%**（smart 28.35/random 0.95） | ✓（B27 smart 44.8% 对照仍低） |
| 优等生的裁员信 layoff | 14.4% | **10.4%** | ✓ |
| 满分人生 perfect | 16.6%（smart 23.0/random 10.1） | **5.4%**（smart 6.85/random 4.0） | ✓（B27 ~3.5% 近线回归） |
| 逆风翻盘 comeback | 3.5% | **4.95%** | ~4-6% ✓ |
| 又倒在工位 burnoutDead | 5.03% | **5.1%** | ~4-6% ✓ |
| 专科报道 zhuanke | 2.0% | 2.7% | — |
| ≥5% 结局个数 | 5 | **6**（ordinary/intl/judge/layoff/perfect/burnoutDead；comeback 4.95% 第 7 临界） | ≥6 ✓ |
| 13 结局分布实际出现 | 12 种 | **13 种全出现**（4000 档内） | ✓（叠加 probe_matrix_v11 判定链 14/14） |
| 顶尖率（rank≥3 大学档） | smart 93.8% / random 27.05% | **smart 90.15% / random 23.0%** | 深度差 +67.15pp ≥ +20pp ✓；random 顶尖较 B27 23.8% 持平（保底未推高=体感门 ✓） |
| 同 seed 确定性 | 60 档双跑逐字节全等 | **60 档双跑逐字节全等 PASS** | ✓ |

分策略读数（B37 终态）：

| 指标 | smart | random |
|---|---|---|
| 人均留级 | 0.06（前 0.05） | 0.09（前 0.06） |
| 学力 avg | 44.4（前 48.5） | 39.6（前 43.5） |
| lifeScore avg | 87.3（前 87.5） | 70.5（前 71.9） |

纹理注记：perfect 收紧的失配 lives 流向 intl 既有出口（国际名校 uni 带 lives 的判定链=perfect→intl），
intl 结局随之成为合并第 2 大结局——源于 V11 国际 uni 带本身膨胀（评价分加转+保底抬学力，B36 已登记），
属带级纹理而非结局门问题；带级收紧（保底/评价分/经济口三向探针均证实棘手）登记后续批处理。

## 三·附、全量回归（终态常数）

- probe_matrix_v11：**14/14**（balanced 用例 fixture 同步：judge 门 92→90 后 habit 4→2 压修正前
  lifeScore 避 90 分带截胡——链路语义不变，仅测试构造值同步）
- 十三验收脚本全绿：config 8 / save 1 / full_life 6 / legacy_save 3 / content 3 / achievements（全部通过 ✓）/
  title 11 / secondary_ui 115 / training_reincarnation 92 / ui_flow 30 / main_v14 17 / board_v11 43 / theater_stage 17
  （verify_board_v11 溢出转化断言改随 OVERFLOW_REVIEW_RATE 常数推导，不钉死旧值）
- playtest 默认 3 seed（20261228/777/31337）：**3 世全到结局 p0=false**（ANOM=「池满 12 张」既有工具口径 +
  「评价分不足」合理拒绝，B36 已登记）
- 环境：本 worktree 首次跑 UI 类验收前需 `--headless --import` 建资产导入缓存（小剧场批 AI 生图纹理入
  main.tscn 后，缺缓存会导致 verify_title 场景实例化失败——非代码问题）

## 四、V11 体感门记录

1. **保底不等于躺赢**：random 顶尖率 B27 23.8% → B36 后 27.05% → B37 终态（待填）；保底量 10→5，
   random 留级回升（0.06→0.11），comeback/专科/肄业档活性恢复——保底垫高未推高 random 顶尖带。
2. **评价分购买取舍真实**：价签≈原积分价÷6；smart 周收入 3.5-5、装备全套 ≈230 评价分→单世无法全购；
   i2 探针（×2）证明价签敏感度：smart 985 带 53.7→18.7%、judge 16.3→3.3%——评价分分配是真实战略取舍。
3. **联动选择弹层频率**：探针计数（probe_counters 只读）smart **1.5 次/世**、random **≈0 次/世**
   （组合条件=课时邻接正向行为≥2，random 盘面难成组）——远低于打扰阈值；random 侧联动候选实际不可达，
   登记 B36 遗留④同源问题（策略不对称），非本批范围。

## 五、红线与遗留

- 红线遵守：web/ 零改动；achievements.gd / cloud_save_adapter.gd / theater_stage.gd / main_ui.gd 剧场区零触碰；
  save_manager.gd 零改动；godot/data 字节门绿（verify_config）；VERSION 保持 11；schema/机制结构零变更。
- parity.gd：仅追加 probe_counters 只读计数分支（盘面联动/付费加转计数，probe_counters 为空时零影响；
  沿用 P1-2 seat 探针先例）——parity_dump.gd 不传 probe，基线生成行为不变。
- 临时件待删：`tools/_v11_probe.gd`、`tools/_v11_acceptance.sh`、项目根 `_b37_*.txt`（如有）。
- 遗留登记：①endings.json perfect cond 文案「学力 ≥66」持续失配（B27 遗留同源，文案批处理）；
  ②random 策略联动候选不可达（B36 遗留④）；③sim 策略装备购买以 sp 预检、评价分实付（B36 遗留②同源，
  playtest ANOM「评价分不足」合理拒绝）；④ordinary 合并 34.88% 距门仅 0.125pp——seed 组敏感，
  后续批可再压（判官门 90→89 或 smallJoy 放宽为候选）；⑤国际 uni 带膨胀（smart 36.7%/300 档）
  为 V11 机制抬升的真实纹理，结局门已消化（intl 出口），带级收敛=后续批课题。

## 六、exe 重导出

- 路径：`godot/release/LifeRewindSpinToWin.exe`（preset「Windows」，嵌 PCK 单文件）
- 双轮导出：两轮 exit=0，SHA1 一致 `917e9fc4fe24afbd101f6a0534e6675b2516037e`（确定性导出 ✓），
  113,331,456 B ≈ 108.1 MB（B33 版 97.9MB → 增量为小剧场批 AI 生图资产）
- 冒烟两轮：20s+/22s 常驻无崩溃；内存 WorkingSet 238.7→238.6 MB / 237.8 MB（平稳无泄漏增长）；
  本机 Intel iGPU 走 ANGLE(D3D11) 回退正常渲染；测试 user:// 零残留（exe 起动不落盘）
- 导出注意：`release/` 目录须先存在（Godot 不自建父目录，缺失报「准备模板: 给定的导出路径不存在」）
