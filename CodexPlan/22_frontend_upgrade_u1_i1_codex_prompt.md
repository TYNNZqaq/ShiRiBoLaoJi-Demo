# Codex 启动提示词 — 《十日伯劳记》前端升级 Batch U1 + I1（UI / HUD / 物证手账层）接入与实机精修

> **适用背景**：目前 `前端升级/成品/` 下 **Batch U1（21 / 21 全部过检）** 与 **Batch I1（25 / 28 已就位：全部 14 件正式道具 + 2 张拍立得框 + 9 张物证水粉插画，仅缺 1 张 `clue_illust_ded_relic_hairpin.png` 及两张合图源 `ui6/ui7`）** 已交付至美术成品区；且工作区先前已预装了 18 号 UI 方案的大部分 GDScript / Shader 骨架，但 **U1 / I1 正式 PNG 与 `atlas_manifest_patch.json` 尚未迁移合入 `res://assets/ui/`**，部分控件坐标仍需对照正式图实拍微调。
> 本提示词严格对齐 [18_frontend_upgrade_ui_codex_plan.md](./18_frontend_upgrade_ui_codex_plan.md) 与 [16_frontend_upgrade_art_workflow.md](./16_frontend_upgrade_art_workflow.md)，与 W1 世界层完全正交，可直接复制发送给 **Codex** 执行迁移合流、布局防穿帮精修与全量无头验收。

---

## 一键启动提示词（直接复制发送给 Codex）

```text
请先完整阅读项目根目录 AGENTS.md 与 CodexPlan/18_frontend_upgrade_ui_codex_plan.md（同时参考 CodexPlan/16_frontend_upgrade_art_workflow.md 第 2.2 / 2.3 节 U1 与 I1 交付物规格表），完成《十日伯劳记》前端升级 **Batch U1（手账叠层 + ui5 HUD 部件）与 Batch I1（14 件正式道具 + 拍立得与物证插画）** 的正式美术资产迁移合流、实机 UI 布局防压字精修与全量无头回归验收。

【重要边界与并发协同约束】：
1. **严格保护只读资产与已落地的世界层代码（严禁交叉踩踏）**：
   - 严禁修改、涂改或覆写 16 张原世界场景底图 assets/scenes/*_{day,night}.png、全部既有 UI 旧底图/部件（assets/ui/boards/*.png、assets/ui/widgets/*.png、assets/ui/retro_pack/*.png、assets/ui/atlas_slices/{ui,ui2,ui4}/*.png、assets/ui/startup/*.png、assets/ui/death_ending/*.png）、assets/placeholders/**、assets/characters/**、data/{items,clues,npcs}.json，以及原始生产目录（前端升级/、美术/、场景/、开场/、死亡结局/）；
   - 严禁修改、删除或回退世界层脚本与配置（scripts/world/*.gd、scripts/entities/*.gd、scripts/main/Main.gd、scenes/main/Main.tscn、scenes/world/*.tscn、shaders/world_*.gdshader、shaders/character_env_light.gdshader，以及 data/config.json 中的 "world_visual" 与 "scene_grounding"）；
   - 核验 前端升级/工作流/basemap_sha256_lock.json 内 16 张世界底图与 319 项既有只读文件 SHA256 保持 0 字节变动；确认 前端升级/.gdignore 为空文件。

2. **Batch U1 + I1 正式成品新路径迁移与增量清单合入（含单件暂缺优雅回退）**：
   - 仅复制 前端升级/成品/ 下已产出的 U1 / I1 `.png` 本体（不复制任何 .import，不修改源文件，严禁覆盖既有文件名）到全新运行时目录：
     * 前端升级/成品/ui/overlays/*.png（7 张） -> assets/ui/overlays/
     * 前端升级/成品/ui/atlas_slices/ui5/*.png（13 张） -> assets/ui/atlas_slices/ui5/
     * 前端升级/成品/ui/items_formal/*.png（14 张） -> assets/ui/items_formal/
     * 前端升级/成品/ui/clues_formal/*.png（当前已就位 11 张：2 张拍立得框 + 9 张物证插画；若后续补齐 clue_illust_ded_relic_hairpin.png 则一并复制） -> assets/ui/clues_formal/
     * 若 前端升级/成品/美术源/ui*.png 存在，仅归档复制到 美术/美术/（确保 美术/.gdignore 保护）；
   - **增量合入 `assets/ui/atlas_manifest.json`**：
     * 读取 前端升级/成品/atlas_manifest_patch.json，将其中属于 UI 的顶层块（如 "standalone_overlays"、"ui5_retro_hud_widgets"，以及若已补齐的 "ui6_items_sheet"、"ui7_clues_polaroids"）无损增量追加到 assets/ui/atlas_manifest.json；
     * **严禁改动或重排** assets/ui/atlas_manifest.json 中既有的 "hud_money_derivatives"、"ui"、"ui2"、"ui4"、"world_prompts" 顶层键（保持移除新增 UI 键后原文件内容逐字不变）；
   - **暂缺资源优雅回退**：当前 I1 若尚缺 clue_illust_ded_relic_hairpin.png，必须保持 UIManager.resolve_clue_illustration() 的 ResourceLoader.exists() 零报错回退（暂缺时仅居中显示标题，日后补齐 PNG 重导即自动激活）。

3. **核对并补全 18 号方案组件 + 实机 UI 布局防压字/对齐精修（必查必改）**：
   - 逐项核对 data/config.json -> "ui_skin_v2"（enabled = true）、5 枚纯 2D GL Compatibility UI Shader（gaussian_blur_darken、clue_blood_stage 保留精确 blood_intensity 签名、ice_blue_glow、avatar_circle_feather、portrait_edge_blend）与 UIManager / 9 个 UI 脚本均符合 18 号方案第 3–4 节；
   - **结合 U1 正式贴图纹理特征执行以下 5 处关键排版精修（务必对照无头/可视化渲染截图核验）**：
     ① `MainHUD.gd` 日历夹条防遮字：hud_tear_calendar_card.png 顶部约 26px 为深红棕色铁夹横条，将 CalendarCard 内 time_label 从 Rect2(16, 2, 316, 64) 下调至白纸安全区（如 Rect2(18, 28, 314, 44)，字号 18–19），SlotPunchStrip 调整至 y = 76（高 22px），确保两行时间文本与 7 格圆点不压铁夹也不溢出底边（保留 time_label 引用与 "自由行动剩余" / "0 / 6" 文案契约）；
     ② `MainHUD.gd` 铁皮文具盒与底部居中对齐：ItemTray (hud_pencilbox_tray.png) 与 ItemBar（含左右 ‹/› 翻页按钮 x=-65..495）及 InventoryToggle（x=760, w=400, 中心 960）统一向屏幕水平中心 x=960 对齐，确保打开物品栏时 3 个道具槽位与翻页按钮稳稳落入铁皮盒内衬区、正式 14 件道具图标清晰不压盒框；
     ③ `MainHUD.gd` 顶部操作提示条：保留 ControlsHintBackdrop 节点名与 Rect2(400, 120, 1120, 40) 透明包围盒契约，将 ControlsHintSlip 横向约束在提示文字周边安全宽度（如 Rect2(200, 0, 720, 40)），防止 1120px 过宽拉伸造成视觉突兀；
     ④ `ClueDeductionPanel.gd` 软木垫板标题与提示防压框：确认顶部标题 "推理台 · 选择 2–4 条线索" 清晰落在 DeductionPad 上方外侧深色书页或安全区内（不压在软木边框上），底部 result_label 清晰落在垫板下方不与四槽卡片或底部按钮交叉；验证 9 点二次贝塞尔双层棉线 texture 正确加载 line_red_cotton_tile.png 且图钉居中；
     ⑤ `LoopEndOverlay.gd` 胜利分支防压磁带机：`victory_cassette_overlay.png` 右上角绘有磁带机插画、左下角绘有干花便签、右下角留白给结案圆章；确认 VictoryTitle（"周目成功"）与统计正文文案排布在中心低对比纸面安全区（18 号第 2 节 Rect2(135,145,580,480) 对应区域）内，**绝对不压到右上角磁带机**，同时 100% 保留 ResultCard Rect2(535,125,850,810)、death_phase == -1、"开启新周目" 按钮与不发死亡盖章信号契约；
     ⑥ 保留 DialogueOverlay 正式模式 BodyLabel Rect2(510,854,880,100) / 36px / 单字 "无" 硬约束、Demo 模式 Rect2(556,876,780,78) 与 ConfirmHint.text 原文契约；保留 NotebookHub PageTurnGhostLayer 单帧切页契约；保留 NpcSandboxPanel GiftScroll 防越界；确保 TaskBookPanel 完成后卡片内 DoneStamp (stamp_task_done.png) 与 DoneStrike 居中清晰。

4. **全量导入、无头测试与视觉截图验证（tests/smoke_test.gd）**：
   - 保持 res://tests/.runtime/smoke_loop.json 隔离存档与既有全部测试（含世界层 _test_world_visual_layers）零破坏；
   - 核验 _test_frontend_ui_upgrade() 全部 13 组断言通过（包含校验已导入正式 PNG 的尺寸与 Alpha、atlas_manifest.json 增量结构、ui_skin_v2.enabled=false 内存一键回退、14 件道具正式图标解析、9+ 张物证插画加载与缺失项优雅回退）；
   - 如条件允许（--visual 或渲染脚本），截取并亲眼检查至少 4 张合流后的 UI 实机图（HUD 主界面 + 展开物品栏、手账任务本 & 线索本拍立得、软木推理台红线、人物本 & 胜利结案卡），确认无白边噪点、无铁夹遮字、无文字压磁带机。

实施完成后，依次执行以下两条命令并确认退出码均为 0：
1) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
2) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"

最终回复请列出：
1. 新增/修改文件清单（确认 16 张原世界底图、既有旧 UI 图像、数据表与 W1 世界层脚本 0 误改，附 basemap_sha256_lock.json 核验结果）；
2. Batch U1（21 项）与 Batch I1（14 件正式道具 + 拍立得 + 物证插画）实际激活清单与暂缺优雅回退项；
3. 5 处实机布局防压字精修的最终坐标核验结果；
4. _test_frontend_ui_upgrade() 与全部既有/世界层测试结果、[SMOKE] ALL TESTS PASSED! 与断言总数。
```

---

## 附：后续 I1 末件补齐说明

当 `前端升级/成品/ui/clues_formal/clue_illust_ded_relic_hairpin.png`（以及 `ui6_items_sheet.png` / `ui7_clues_polaroids.png` 与 `atlas_manifest_patch.json` 对应块）最终产出后，仅需将新 PNG 复制到 `assets/ui/clues_formal/`（合图母版归档至 `美术/美术/`）、把补丁新增键追加到 `assets/ui/atlas_manifest.json` 并重跑上述 `--import` 与 `smoke_test.gd` 两条命令，**无需修改任何游戏代码**即可实现全量 81/81 正式资产激活。
