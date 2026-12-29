# Steamworks 云存档适配层 · 接线说明（Steamworks 准备批）

> 本批只有适配层骨架 `godot/scripts/cloud_save_adapter.gd`（stub 后端）+ 本文档，**不改 `save_manager.gd`**（V10 刚定稿）、不装 SDK。
> 本地档事实源不变：`user://fmr_run_v9.json`（局内）/ `user://fmr_meta_v9.json`（跨世），由 `save_manager.gd` 独管。

## 一、可上传 blob 规范

`make_blob(meta, run, engine_version)` 产出的 Dictionary，经 `serialize_blob` 变成单行 JSON 文本上传：

| 字段 | 类型 | 说明 |
|---|---|---|
| `fmt` | String | 恒 `"fmr_cloud"`，识别戳（非本游戏 blob 直接拒） |
| `blobVersion` | int | 恒 `1`，**blob 规范自身版本**（与引擎版本解耦；将来字段增删加版本走迁移） |
| `engineVersion` | int | 上传时引擎 `F.VERSION`（V10 引擎为单一版本来源，与 `save_manager`「旧档拒载开新世」同一口径） |
| `savedAt` | float | Unix 秒（`Time.get_unix_time_from_system()`），冲突合并的主排序键 |
| `deviceId` | String | `OS.get_unique_id()` 的 md5 前 8 位十六进制；仅供日志/调试展示，**不作合并依据**（实装批换 SteamID） |
| `payload` | Dictionary | `{"meta": <跨世档>, "run": <局内档或 {}>}`；run 为 `{}` 表示局中无档、只同步 meta |
| `payloadMd5` | String | payload 的 **JSON 归一化文本**（`stringify∘parse∘stringify`）md5。直接对 `JSON.stringify(payload)` 取 md5 会在下载端失配（Godot JSON parse 把数字一律归一成 float，`"10"` 变 `10.0`），归一化让两端基于同一表示 |

`parse_blob(text)` 下行校验链：JSON 可解析 → `fmt` → `blobVersion` → payload 结构 → `payloadMd5` → meta 结构；失败返回 `{"ok": false, "error": bad_json | bad_fmt | bad_blob_version | bad_payload | checksum_mismatch | bad_meta}`。

**`engineVersion` 不在 parse 链里校验**：版本差是策略问题不是格式问题，归冲突合并层（见下）。

## 二、代码 API（stub 语义，headless 可测）

```gdscript
var cloud := preload("res://scripts/cloud_save_adapter.gd").new()
var blob := cloud.make_blob(SV.load_meta(), SV.load_run() if SV.has_run() else {}, F.VERSION)
cloud.upload_blob(blob)                       # stub：内存镜像 + print("[CLOUD][stub] …") + stub_log
var dl := cloud.download_blob()               # stub：最近一次上传的镜像；无历史 → ok=false "empty"
```

`backend` 字段：`"stub"`（缺省）/ `"steam"`（实装批替换；届时 `upload_blob`→Steam Remote Storage `fileWrite`，`download_blob`→`fileRead`，云端无档返回 `ok=false, error="empty"`（≠错误））。

headless 冒烟已并入 `tools/verify_achievements.gd` 第 3 段：blob 往返逐层一致、空 run 合法、五个校验分支（坏 JSON / 错 fmt / 篡改 payload → checksum_mismatch / 错 blobVersion / 空库 empty）。

## 三、接线点（实装批落地，本批不动任何现有文件）

| 时机 | 动作 |
|---|---|
| 结算 finalize（图鉴入档后） | 上传 `make_blob(meta, {}, F.VERSION)`——结算时 run 已废弃（`phase=="result"` 本就不存），只同步 meta |
| 退出/切标题前 | 若 `has_run()`：上传 `make_blob(meta, run_state, F.VERSION)` 完整快照 |
| 启动（标题页进主界面判定处） | `download_blob()` → 冲突合并（TODO）→ 过 `sanitize_meta` 清洗 → 写回 `user://` |

原则：**云端是快照不是事实源**。本地 `user://` 读写永远走 `save_manager` 原路径；云端内容合并落盘前必须过 `save_manager.sanitize_meta()` 清洗（防云端脏数据），不得绕过。

## 四、冲突合并策略（TODO，本批不实现）

候选（实装批评审拍板，选定后落实现 + 补验收）：

- **A. `savedAt` 新者胜**：简单可靠。代价：同步延迟窗口内新进度可能被旧档覆盖，endings 图鉴可能回退（单机重开游戏伤害有限）。
- **B. 字段级合并（推荐起点）**：meta 数值取 max（life/runs/exp/prep…）、`endings` 取并集、`methods` 取高等级、bag/counters 逐键取舍；run 整体取 `savedAt` 新者（局内态不可拆）。成本高，需引擎只读校验配合。
- **C. 双档保留 + 玩家弹窗选择**：最稳，但要 UI（表现层，另批）。

硬规则（无论选哪个）：

1. `engineVersion` 低于本机 `F.VERSION` 的 blob 走「旧档拒载开新世」同款策略，**禁止直接覆盖本地**；
2. 合并结果落盘前必过 `sanitize_meta`；
3. run 版本 ≠ 本机 `F.VERSION` 时丢弃 run 只保 meta。

## 五、Steamworks 侧配置（实装批）

- Steam Cloud 开启 + **不**用 Auto-Cloud（本项目走 API/Remote Storage，需按事件触发上传）；
- 单文件配额：blob 单行 JSON，V14 量级估 <1 MB，远小于默认 100 MB/文件、1 GB/用户配额，无需拆分；
- 冲突界面：Steam 客户端原生冲突框对本游戏无意义（同步全由 API 控制），后台把「启用 Steam Cloud 冲突对话框」关掉。
