# 30 — 画面全局优化、智勇家场景修正与场景拆分图层接入 Codex 启动提示词

> 复制下方正文直接投喂给 Codex 启动执行。

---

```text
请作为《十日伯劳记》（TenDayShrike，Godot 4.7.2 GL Compatibility）的高级客户端与渲染工程师，严格按照项目根目录 `AGENTS.md` 以及执行方案 `CodexPlan/29_visual_polish_and_layer_integration_plan.md` 完成本轮画面优化、智勇家“冰柜嵌门”修复补丁接入、场景拆分图层精选接入，以及高/中优先级（H1–H6、M1–M4）全部视觉升级。

【一、前置阅读与硬性边界（严禁违背）】
1. 先完整阅读：
   - `AGENTS.md`
   - `CodexPlan/29_visual_polish_and_layer_integration_plan.md`
2. 绝对不可触碰的冻结资产边界：
   - 严禁修改、覆盖或删除 `开场动画/质检/boundary-before.json` 与 `前端升级/质检/boundary-before.json` 中记录的任何历史文件（含全部 16 张 `assets/scenes/*_{day,night}.png`、`assets/ui/` 已有文件、`assets/characters/` 已有文件、`CodexPlan/01..28` 等）。
   - 严禁修改 `data/npcs.json`（保留 31 NPC / 23 repaired 校验契约）。
   - 严禁破坏正式模式对话硬约束 `dialogue_hard_constraint.fixed_body_text = "无"`。
   - 严禁污染玩家 `user://save_loop.json`；所有测试继续使用 `res://tests/.runtime/smoke_loop.json`。
3. 唯一新资产目录：本次全部搬运资产与 PSD 提取图层统一落盘到 `res://assets/visual_polish/`（保留根目录 `画面优化产出\` 与 `场景拆分图层\` 原样不动）。

【二、分阶段执行任务】
请严格按以下 5 个阶段推进，不要跳过或擅自删减项：

阶段 1：搬运预产出美术资产 & 从 16 个 PSD 精选提取拆分图层
- 按 `29_visual_polish_and_layer_integration_plan.md` §2，将 `画面优化产出\` 下全部 8 张已验证 PNG 复制到 `res://assets/visual_polish/` 对应子目录（`scenes/`、`ui/`、`fx/`、`sprites/`、`opening/`）。
- 按 §3.4 编写零第三方依赖 Python 3 提取脚本 `tools/extract_split_layers.py`（`tools/` 下放 0 字节 `.gdignore`），严格按 §3.3 表中锁定的 **PSD 图层索引** 从 `场景拆分图层\场景拆分图层\场景拆分psd\` 提取 Tier 1 / Tier 2 / Tier 3 精选层到 `res://assets/visual_polish/split_layers/` 并输出 `split_manifest.json`：
  - 严禁按散图文件夹编号猜测（`单元楼白天` 与 `轻轨夜晚` 散图序号与 PSD 错位）；
  - `居民楼A白天.psd`（3072×1312）必须归一化缩放到 3024×1296；
  - `顾琳家夜晚.psd` 与白天分别保存各自独立的 `day_rect` / `night_rect`；
  - `智勇家夜晚.psd [08]` 仅截取 `y >= 800` 下半柜台；
  - 所有 `mode = "sway"` 图层必须同步从对应 PSD 的 `Layer [00]`（干净底图）裁出外扩羽化的洁净背景补丁（实现零重影摇曳）；
  - 严格排除花坛、智勇家旧冰柜、轻轨右侧信号灯柱（防覆盖 `TramRightSignalFix`）及高墙静态杂物。

阶段 2：接入智勇家“冰柜嵌门”修复补丁 & 拆分图层渲染系统
- 按 §4 在 `data/config.json -> world_visual.basemap_patches.ZhiyongHome` 配置 `ZhiyongFridgeDoorFix`（`rect: [368, 404, 320, 668]`，日/夜两版），并追加克制的夜间冷饮柜玻璃微光 `fridge_cooler_glow`。
- 按 §3.5 新增 3 个 GL Compatibility 着色器：`res://shaders/world_wind_sway.gdshader`、`res://shaders/world_prop_highlight.gdshader`、`res://shaders/world_crt_flicker.gdshader`。
- 在 `scripts/world/WorldVisualRig.gd` 中接入 `SplitDepthLayer`（2.5D Y-Sort 纵深遮挡、零重影环境风摆且 D7 暴雨日风力自动增强、夜间 CRT 电视微闪、交互热点聚焦物件轮廓微高光），配置全部数据驱动写入 `data/config.json -> world_visual.split_depth_layers`。

阶段 3：完成全部高优先级画面问题修复（H1–H6）
- H1：花坛特写弹出时隐藏 `MainHUD`、临时关闭相机 smoothing 避免镜头抖动、为标题与状态说明加复古暗托衬。
- H2：D7 暴雨重构——水洼改用 `res://assets/visual_polish/fx/fx_puddle_wet_mask.png`，`world_puddle_ripple.gdshader` 改 `blend_mix` 湿润暗化 + 涟漪反光，严格仅在夜间亮灯时段启用暖灯倒影；日间室外暴雨压冷降饱和并增强雨丝可见度。
- H3：统一修复 6 处低对比度文字（楼梯间禁用楼层、推理台血渍阶段 2 副标题 + 胶带防血污遮罩、任务簿未激活页签、人物档案“人物关系”按钮、启动页禁用“继续调查”、开场跳过提示底托及 Act 5 自动隐藏）。
- H4：重构 `NpcSandboxPanel.gd` 的“人物关系”视图为左侧羊皮纸卡片 + `ScrollContainer` + 6 列 `GridContainer`，支持“人物关系 / 返回院落地图”切换，彻底杜绝溢出右侧详情卡。
- H5：在 `WorldSceneBase.gd` 实现单一主焦点交互仲裁器（仅最近交互体显示完整 `[E] 调 查` 统一胶囊并触发 Tier 3 物件高光，其余邻近热区仅显精简标题并做垂直防重叠微调）；微调 `data/config.json -> scene_npcs.positions`（如 `cai_ayi` 移至 `x=350`）与边缘站位避开四角 HUD。
- H6：`DialogueOverlay` 开启期间隐藏 `MainHUD`；下沉半身立绘使其无缝压入对话框皮革上沿后方并调优 `portrait_edge_blend.gdshader` 的 `fade_start` 消除悬空断层；短正文垂直居中。

阶段 4：完成全部中优先级画面精修（M1–M4）
- M1：区分室外/室内加深角色夜间着色并保持灯区轮廓光提亮；强化 `GroundContactShadow.gd` 接触影；为 `SecondhandShop.gd` 店主绑定环境光照与台面投影；端杯走动切换至 `zhiyong_hold_cup_walk_clean.png`；升级 `avatar_circle_feather.gdshader` 增设复古暖纸底衬消除铜孔穿帮。
- M2：`MainHUD` 金钱尺游标下移缩短避开进度文字并加暗底带；`hud_calendar_v3` 增高/微移防止 7 格时段条底部裁切；“下一时段”图标内缩避铆钉；优化左下角日记本按钮字色描边。
- M3：在 `UIManager.gd` 新增 `apply_retro_scrollbar_theme()` 统一全游戏复古滚动条；`NotebookHub.gd` 换装全幅 `bg_diary_hub_clean.png` + `btn_close_brass.png`（去重文字）、开启时隐藏 `MainHUD`、左书签图标内移；`TaskBookPanel.gd` 改左右双页避中缝并去冗余 `✓`；`ClueGalleryPanel.gd` 改 2+2 双页拍立得避折痕并调页码与放大镜；`ClueDeductionPanel.gd` 列表下移避顶夹、去重红图钉、线索线锚至胶带中心；`NpcSandboxPanel.gd` 接入 §6 M3 指定的 9 户精准院落地图坐标、紧凑详情文字并增高赠礼栏。
- M4：`ItemInspectOverlay.gd` 换清晰 `"← 返回"` 铭牌并将标题下移避胶带；`show_accusation_menu` 换洁净日记本底图 + 2+2 分栏避中缝；`OpeningCutsceneOverlay.gd` 接入清洁版窗框/伸手/端杯资产并将硬切黑底字幕条升级为左右柔滑渐隐渐变条。

阶段 5：自动化验收、截图复核与 SHA256 边界检查
1. 运行 Godot 4.7.2 CLI 无头导入：
   `Godot_v4.7.2-stable_win64.exe --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --headless --import --quit`
   确认 0 脚本/Shader/资源错误。
2. 按 `29_visual_polish_and_layer_integration_plan.md` §7 扩充并运行 `tests/smoke_test.gd` 无头验收，确保全部新增与既有断言 100% 通过。
3. 抓拍 §7 所列关键画面（智勇家日/夜、居民楼B 2.5D 遮挡、花坛特写、D7 暴雨日/夜、日记本 4 子页、对话框、指认凶手页）逐一复核确认无接缝、无遮挡、无低对比度、无穿帮。
4. 校验 `开场动画/质检/boundary-before.json` 与 `前端升级/质检/boundary-before.json` 全部记录文件 SHA256 保持 **0 漂移**。

交付时请输出：变更文件清单、PSD 提取层统计、`--import` 与 `smoke_test.gd` 实跑结果、以及 SHA256 边界核对结论。
```
