# Codex 启动提示词 — 《十日伯劳记》前端整体视觉升级（世界场景层 + UI / HUD / 物证手账层）

下方提示词已与 [17_frontend_upgrade_world_codex_plan.md](./17_frontend_upgrade_world_codex_plan.md)（世界场景层）、[18_frontend_upgrade_ui_codex_plan.md](./18_frontend_upgrade_ui_codex_plan.md)（UI / HUD / 物证手账层）及 [16_frontend_upgrade_art_workflow.md](./16_frontend_upgrade_art_workflow.md)（三批次 81 件新增独立图层美术工作流与 `前端升级/` 工作区）100% 对齐，同时无缝兼容已实装的 `08` Demo 管线、`10` 防穿模几何基线、`12` 死亡盖章时间轴与 `14` Demo 暂替对白，可直接复制发送给 **Codex** 执行工程落地与无头验收。

> **双版本与分步执行说明**：
> - **版本 A（推荐 · 工作区精简启动提示词）**：无需等待 `前端升级/成品/` 美术跑完即可立即执行。所有新图层与 UI 皮肤均遵循 `ResourceLoader.exists()` 正式成品优先 + 缺失零报错程序化/旧资产优雅回退，先行落地全套分时段光影、粒子雨洼、视差遮挡、7 时段打孔日历、翻页阻尼、9 点悬垂棉线、赠礼越界修复与无头回归测试；
> - **版本 B（美术成品就绪后一键收口合流提示词）**：适合在 [16_frontend_upgrade_art_workflow.md](./16_frontend_upgrade_art_workflow.md)（Batch W1 / U1 / I1 全部或任一分批）产出至 `前端升级/成品/` 后，一键执行 Stage 0 底图 SHA256 只读校验、新路径 PNG 迁移、`atlas_manifest_patch.json` 向后兼容增量合入与全量无头验收；
> - **单轨独立执行**：由于 `17` 号与 `18` 号文件所有权完全正交（零函数重叠），若需单独先跑世界层或 UI 层，仅需将提示词首句限定为“仅执行 17 号世界层方案”或“仅执行 18 号 UI 层方案”即可。

---

## 版本 A（推荐：工作区精简启动提示词）

```text
请先完整阅读项目根目录 AGENTS.md、CodexPlan/17_frontend_upgrade_world_codex_plan.md 与 CodexPlan/18_frontend_upgrade_ui_codex_plan.md（同时参考 CodexPlan/16_frontend_upgrade_art_workflow.md 第 2 节交付物路径表，并严格保护已实装的 08 Demo 管线、10 防穿模几何、12 死亡结局时间轴与 14 Demo 暂替对白基线），严格按照 17 号与 18 号方案在 Godot 4.7.2（gl_compatibility）项目中完成《十日伯劳记》前端整体视觉升级（世界场景层 + UI / HUD / 物证手账层）。

核心硬约束（务必逐条核对）：
1. 原底图与既有资产 100% SHA256 只读锁死（严禁涂改/覆写）：
   - 严禁修改、覆写、删除或重新导出全部 16 张世界场景底图 assets/scenes/*_{day,night}.png（3024×1296）及全部既有 assets/ui/**、assets/characters/**、assets/placeholders/**、scenes/world/*.tscn、data/{items,clues,npcs}.json 与原始生产目录（美术/、场景/、开场/、死亡结局/、前端升级/）；严禁添加任何覆盖底图建筑/招牌/铁轨的修补贴片；
   - 若项目根目录存在 前端升级/，确保存在空文件 前端升级/.gdignore；若 前端升级/成品/ 下已产出部分或全部正式 PNG，仅将 .png 本体按 17 号第 2 节与 18 号第 2 节镜像路径复制到全新目录（assets/scenes/{parallax,states,fx}/、assets/ui/{world_prompts,overlays,atlas_slices/ui5,items_formal,clues_formal}/），不复制外部 .import；若 前端升级/成品/atlas_manifest_patch.json 存在，仅向 assets/ui/atlas_manifest.json 增量追加新顶层键（既有 hud_money_derivatives / ui / ui2 / ui4 四键逐字不变）；
   - 运行时对每张新贴图均通过 ResourceLoader.exists() 检测：正式成品已导入时加载高精成品，尚未导入时自动启用 17 号第 2/5 节与 18 号第 3.2/5 节的程序化/既有资产优雅回退，确保美术产出前后均 100% 零报错运行。

2. 数据配置与纯 2D GL Compatibility 着色器（无 BackBufferCopy / 无 3D / 无 HDR 依赖）：
   - 在 data/config.json 顶层新增 "world_visual"（17 号 3.1）、在既有 "scene_grounding" 内仅追加 6 个室内后墙脚线 floor_profile（Y <= 1044，不改 walking_bounds，17 号 3.2），并在顶层新增 "ui_skin_v2"（含 enabled / motion_enabled 一键回退开关、assets、nine_patch、14 项 item_icons、clue_illustrations、hud、motion、portrait_tint，18 号 3.1）；
   - 世界层新建 shaders/{character_env_light,world_sunbeam_sway,world_leaf_shadow,world_puddle_ripple,world_lamp_flicker}.gdshader（17 号第 4 节：纯 canvas_item，水洼禁用 hint_screen_texture；NPC 呼吸与转身挤压在 vertex() 以脚底为枢轴变换，保持节点 scale 与 avatar.modulate 契约色不变）；
   - UI 层按 18 号第 3.3-3.7 节升级 shaders/gaussian_blur_darken.gdshader（9-tap Kawase 偏移采样+径向暖黑暗角+微噪点，保留 blur_amount / dim_amount 同名 uniform）、shaders/clue_blood_stage.gdshader（逐字保留 uniform float blood_intensity : hint_range(0.0, 1.0) = 1.0; 与 stage 0/1，仅将 stage>=2 升级为双层 FBM 有界毛细下渗）、shaders/ice_blue_glow.gdshader（双圈羽化+可选 pulse_speed 默认 0.0），并新建 shaders/{avatar_circle_feather,portrait_edge_blend}.gdshader。

3. 世界场景层落地（17 号第 5 节，零修改 9 个 scenes/world/*.tscn）：
   - 新建 scripts/world/{WorldVisualRig,WorldNarrativeStates,WorldWeatherRig,WorldFallbackTextures}.gd 并接入 WorldSceneBase.gd：按绝对 Z 阶梯挂载 SlotGradeOverlay(-95)、TimeCrossfadeSnapshot(-94，首帧仍同步设好 BackgroundDay/Night.visible)、LightingFXBack(-90)、NarrativeStateLayer(-85：花坛完好/撞毁/雨刷三态、道口施工/D10警戒双态、监控故障/修复双态)、PuddleLayer(-50)、GroundFeedbackLayer(-40：粉笔落点圈与脚步尘/水花池)、LightingFXFront(1350：斜阳光束/浮尘/灯晕)、室外 ForegroundParallax(1400，视差 1.18，用缩放后实际显示宽高 display_w / display_h 计算位置确保 S0 1.125x 回退图零露边，花坛特写时 0.25s 淡出)；
   - 注意生命周期：on_actor_added(node) 在 not node.is_node_ready() 时必须通过 node.ready.connect(_bind_actor.bind(node), CONNECT_ONE_SHOT) 延后至 NpcAnchor._ready() 完成后幂等挂载 character_env_light 与 WetReflection(-45) 并立即同步受光 uniform；
   - RainOverlay 保持根节点显隐契约并透明化作容器，室外挂 OutdoorRainTint + 远近双层斜雨 + 屋檐滴水，室内 6 场景隐藏全屏蓝遮罩改为 WindowRainClip_* 窗洞落雨；校准 StreetResidentialA 花坛热区至 (2160, 1040)、特写相机 (2140, 960) zoom=1.45，商业街热区移至 (2560, 900)；PlayerZhiyong 补齐 apply_env_tint() 与可选 run_front；InteractHotspot / NpcAnchor 升级 z=1500 牛皮纸吊牌 CaptionTag、铜章 BadgeE、远距微光钉 DistantGlint 与剧情/任务头顶标记；Main.tscn + Main.gd 接入 #0e0b09 暖黑转场、入场微推镜与 LocationStamp 地点印章签（仅在 FadeRect.color.a >= 0.5 主动切场时触发，零修改 UIManager.change_world_scene）。

4. UI / HUD / 物证手账层落地（18 号第 3.2 & 第 4 节）：
   - UIManager.gd：封装 ui_skin_enabled / skin_path / skin_margins / resolve_item_icon / resolve_clue_illustration / make_skin_layer；非强制弹窗 0.14s 淡入；通用选择框与楼道选层接入夹板/信纸条、思源宋体标题与 #762c29 分隔线（保留 StairwellFloorMenu 与 FloorBtn_* 命名/禁用契约）；AccusationMenu 叠牛皮衬页与圆形头像朱砂圈选卡；toast 顶部弹性滑入并保 notice_banner 自释放契约；
   - MainHUD.gd：TopLeftMoneyPanel 内部逻辑零改动（progress_label.text 同帧更新，面板外独立 MoneyGainFloatLabel 飘字）；右上升级日历卡 + SlotPunchStrip 当日 7 时段打孔格（保留 time_label 与 "自由行动剩余" 子串）+ 作业本待办签；ControlsHintBackdrop 保名与 Rect2(400,120,1120,40) 透明化承载 6s 渐隐窄签；强制事件挂起时右下时段按钮切 "待处理事件 →" 朱砂脉动；左下日记本解锁新线索/人物时显 DiaryBadge；
   - NotebookHub 及四子页：保留原 bg_diary_hub.png 底图，新增 PageTurnGhostLayer 当帧 reparent 旧页折页淡出（确保 SubPageContainer.get_child(0) 同帧即为新子页）+ 牛皮折角书签抽出态；TaskBookPanel 叠横线衬页并在已完成任务按钮内部挂 DoneStrike + DoneStamp（保持 cards.get_child_count() 契约）；ClueGalleryPanel 叠牛皮衬页、麻绳挂线、±2.5° 拍立得、动态编号胶带（A-08/C-04/DED-01）与取景窗插画；ClueDeductionPanel 叠软木垫板与索引衬纸、图钉及 9 点二次贝塞尔双层悬垂红线（底层投影+上层 #762c29 棉线，推理成功 reparent 至 DeductionFxLayer 绷紧收拢且同帧更新 selected_ids，失败正弦衰减抖动）；NpcSandboxPanel 叠折页导览图、预加载共享头像圆遮罩，并将详情卡上提 + 赠礼按钮迁入 GiftScroll（Rect2(1360,790,380,120)，彻底修复 >=4 件礼物越界）；
   - DialogueOverlay / ItemInspectOverlay / LoopEndOverlay：严格保留正式模式 BodyLabel Rect2(510,854,880,100)/36px/单字 "无"、Demo 模式 Rect2(556,876,780,78) 及 ConfirmHint.text 原文（独立挂载 ConfirmArrow），立绘滑入并挂 portrait_edge_blend 日夜/暴雨受光（修正正式立绘兜底路径）；物证检视加托盘、悬停微倾视差与 1.45x 缩放切换；胜利分支保持 death_phase==-1、ResultCard Rect2(535,125,850,810)、VictoryTitle=="周目成功" 与 "开启新周目" 契约且不发死亡盖章信号，仅在 ResultCard 内挂 VictoryFxRoot 播放磁带归档与结案印章微震。

5. 自动化验收扩展（tests/smoke_test.gd）：
   - 全程严格使用 res://tests/.runtime/smoke_loop.json 隔离存档（严禁触碰 user://save_loop.json），保留既有全部测试断言零删改；
   - 在 _run_all_tests() 末尾新增 _test_world_visual_layers()（17 号 6.2 全部 13 组断言，注意 S0 必有 ForegroundParallax，S6/S9 按正式贴图存在性分流断言）与 _test_frontend_ui_upgrade()（18 号第 6 节全部 13 组断言，含 basemap_sha256_lock.json 只读锁核验与 ui_skin_v2.enabled=false 内存回退断言；-s 脚本统一使用内置类型与 .call/.get）。

实施完成后，依次执行以下两条命令并确认退出码均为 0：
1) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
2) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"

最终回复请列出：修改/新增文件清单、原底图与既有 UI 资产 0 改动核验（git status --short 与 SHA256 锁结果）、各新图层/皮肤 key 实际加载状态（正式成品或回退）、新增世界层与 UI 层断言核验摘要，以及 [SMOKE] ALL TESTS PASSED! 输出。
```

---

## 版本 B（独立完整提示词：适合在 16 号美术工作流产出成品后一键迁移合流）

```text
请先完整阅读 AGENTS.md、CodexPlan/16_frontend_upgrade_art_workflow.md（第 2 节交付物规格表）、CodexPlan/17_frontend_upgrade_world_codex_plan.md 与 CodexPlan/18_frontend_upgrade_ui_codex_plan.md，严格按照 17 号与 18 号工程方案完成《十日伯劳记》前端升级正式美术成品迁移、世界场景层 + UI 手账层工程合流与全量无头验收：

1. Stage 0 底图只读门禁与正式成品新路径迁移：
   - 确认 前端升级/.gdignore 为空文件；若存在 前端升级/工作流/capture_boundary.py，可先用本机嵌入式 Python（"C:\Program Files\Blender Foundation\Blender 5.3\5.3\python\bin\python.exe"）运行 capture_boundary.py --verify 确认 16 张原世界底图与既有 assets/** 零改动（exit 0）；
   - 将 前端升级/成品/ 下已通过质检的正式 .png（仅复制 .png 本体，不复制 .import，不修改 前端升级/ 与 死亡结局/ / 开场/ 内源文件，严禁覆盖任何既有同名文件）按镜像目录复制到全新运行时路径：
     * 前端升级/成品/scenes/{parallax,states,fx}/*.png -> assets/scenes/{parallax,states,fx}/
     * 前端升级/成品/ui/{world_prompts,overlays,atlas_slices/ui5,items_formal,clues_formal}/*.png -> assets/ui/{world_prompts,overlays,atlas_slices/ui5,items_formal,clues_formal}/
     * 前端升级/成品/美术源/ui*.png -> 美术/美术/（.gdignore 保护归档）
   - 若存在 前端升级/成品/atlas_manifest_patch.json，将其新增顶层键（standalone_overlays、ui5_retro_hud_widgets、ui6_items_sheet、ui7_clues_polaroids、world_prompts、narrative_states、world_parallax、world_fx）无损增量合入 assets/ui/atlas_manifest.json，确保既有 hud_money_derivatives / ui / ui2 / ui4 四个顶层键 100% 原样保留；同时完整保留全部 ResourceLoader.exists() 缺失回退分支，支持 Batch W1 / U1 / I1 分批导入合流。

2. 配置与 GL Compatibility 着色器合流：
   - 按 17 号第 3-4 节确保 data/config.json 含 "world_visual" 与 6 个室内 "scene_grounding" 后墙脚线（Y <= 1044），且 shaders/{character_env_light,world_sunbeam_sway,world_leaf_shadow,world_puddle_ripple,world_lamp_flicker}.gdshader 就绪；
   - 按 18 号第 3 节确保 data/config.json 含 "ui_skin_v2"（data/{items,clues,npcs}.json 零改动），shaders/{gaussian_blur_darken,clue_blood_stage,ice_blue_glow}.gdshader 已向后兼容升级且 shaders/{avatar_circle_feather,portrait_edge_blend}.gdshader 就绪。

3. 世界层与 UI 层代码合流：
   - 按 17 号第 5 节落地或核对 WorldSceneBase、WorldVisualRig（含 NpcAnchor.ready 延后幂等绑定与 display_w/display_h 视差定位）、WorldNarrativeStates、WorldWeatherRig、WorldFallbackTextures、PlayerZhiyong、NpcAnchor、InteractHotspot、GroundContactShadow、Main.gd/Main.tscn（9 个 scenes/world/*.tscn 零改动）；
   - 按 18 号第 4 节落地或核对 UIManager、MainHUD、NotebookHub（PageTurnGhostLayer 单帧切页）、TaskBookPanel、ClueGalleryPanel、ClueDeductionPanel（双层 9 点悬垂红线）、NpcSandboxPanel（GiftScroll 越界修复）、DialogueOverlay（严守正式模式单字 "无" 与几何/文案契约）、ItemInspectOverlay、LoopEndOverlay（胜利分支 VictoryFxRoot）。

4. 全量无头导入与自动化回归验收：
   - 在 tests/smoke_test.gd（严格隔离于 res://tests/.runtime/smoke_loop.json）确保 _test_world_visual_layers() 与 _test_frontend_ui_upgrade() 完整检验已导入正式 PNG 的尺寸与透明通道、前端升级/工作流/basemap_sha256_lock.json 只读锁、ui_skin_v2.enabled=false 一键回退以及全部既有测试组一次性全绿通过。

依次运行：
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"

确认退出码 0 并输出正式资产激活清单、底图 SHA256 锁核验结果、断言总数与 [SMOKE] ALL TESTS PASSED!。
```
