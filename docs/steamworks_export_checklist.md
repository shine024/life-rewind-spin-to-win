# Steam 导出预设清单 · 拿到 Steam app id 后要补的事（Steamworks 准备批）

> 本批**不改 `export_presets.cfg`**。现状：仅 1 个 preset（`Windows Desktop`，product_name=重开人生：转盘逆袭，company_name 空）。拿到 app id 后按下表逐项补，清单完成即可出可上传 Steam 的构建。

## A. 依赖（一次）

- [ ] 下载 **GodotSteam**（GDExtension 版，引擎版本对齐 4.5.1）→ `godot/` 下落 `extensions/`、`godotsteam/` 项目内插件目录（本批未加任何依赖，届时按 GodotSteam 官方安装文档）
- [ ] Steamworks 合作商后台确认 app id；`steam_appid.txt`（内容=app id）放导出 exe 同目录（调试期用，正式包带 DRM 后可去）
- [ ] Steamworks 后台开通：成就（13 条，对照 `docs/steamworks_achievements.md` 逐条录入 API Name，`judges_favor` 勾 Hidden）、Steam Cloud（**API 模式**，关 Auto-Cloud、关原生冲突对话框，见 `docs/steamworks_cloud_save.md` 第五节）

## B. export_presets.cfg（打开编辑器改，勿手编冲突）

- [ ] `application/company_name` 填发行主体（现为空）
- [ ] `application/product_name` 核对（现「重开人生：转盘逆袭」）
- [ ] `application/version` 与 Steam build 版本号对齐策略
- [ ] 图标：`application/icon` 换正式 ico（现为默认），Steam 库素材另走 Steamworks 后台「图形资源」
- [ ] 若 GodotSteam 安装后：preset 的 `res://` 打包过滤确认不会漏 `extensions/`（GDExtension `.gdextension` 文件必须随包）

## C. 构建与上传

- [ ] 导出 Windows x86_64 包（含 `*_steam.exe` 命名习惯可选）
- [ ] `steamcmd` 两个脚本：`app_build_<appid>.txt`（depot 划分：主包 depot / 云存档走 API 无 depot）/ `depot_build_<depotid>.txt`（content root=导出目录）
- [ ] Steamworks 后台填 depots、启动页 exe 路径、DRM（勾 Steam DRM，免 EXE 加壳）
- [ ] 首包传 `steamcmd +login ... +app_build ...` 到 default 分支 → 设为 **beta 分支先内测**，成就全解锁回归（跑一遍 `tools/verify_achievements.gd` 同款 13 条）后再推公开
- [ ] 体检：Steam 客户端里成就弹窗 / 云图标同步状态 / 卸载重装后云档回灌

## D. 本批红线回顾

- `engine.gd` / `save_manager.gd` 一行未动；`web/` 未碰；UI 表现层文件未碰；无新依赖、无 SDK。
- 成就与云档骨架的 headless 验收：`tools/verify_achievements.gd`（成就表 13 对应 + stub 打点 + 云 blob 冒烟）。
