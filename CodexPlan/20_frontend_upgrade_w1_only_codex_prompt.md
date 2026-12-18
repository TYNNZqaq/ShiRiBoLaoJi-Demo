# Codex 启动提示词 — 《十日伯劳记》前端升级 Batch W1（仅世界场景层）独立接入

> **适用背景**：由于美术工作流生产速度限制，当前**仅接入 Batch W1（世界场景层：近景视差、叙事多状态贴片、动态光影/雨雾水洼 FX、角色环境受光与世界交互签）**，**暂不接入 Batch U1 / Batch I1（18 号 UI / HUD / 物证手账层）**。  
> 本提示词严格绑定 [17_frontend_upgrade_world_codex_plan.md](./17_frontend_upgrade_world_codex_plan.md) 与 [16_frontend_upgrade_art_workflow.md](./16_frontend_upgrade_art_workflow.md) 第 2.1 节（Batch W1 共 32 件世界层资产），与 18 号 UI 方案文件所有权完全正交（零修改 `UIManager.gd` 与 `scripts/ui/*.gd`），后续可随时无冲突追加 U1 / I1。

---

## 版本 A（推荐：Batch W1 工作区精简启动提示词 · 直接复制发送给 Codex）

```text
请先完整阅读项目根目录 AGENTS.md 与 CodexPlan/17_frontend_upgrade_world_codex_plan.md（同时参考 CodexPlan/16_frontend_upgrade_art_workflow.md 第 2.1 节 Batch W1 交付物规格表，并严格保护已实装的 08 Demo 管线、10 防穿模几何、12 死亡结局时间轴与 14 Demo 暂替对白基线）。

【重要范围限定】：由于美术生产进度安排，本次 **仅执行 17 号方案（Batch W1 世界场景层独立接入）**，**严禁执行 18 号 UI / HUD / 手账层方案**（严禁修改 scripts/autoload/UIManager.gd、scripts/ui/*.gd、scenes/ui/*.tscn、shaders/{gaussian_blur_darken,clue_blood_stage,ice_blue_glow}.gdshader，也不要在 data/config.json 中添加 "ui_skin_v2"）。

核心硬约束与实施步骤（务必逐条核对）：

1. Stage 0 原底图 SHA256 只读锁死与 Batch W1 成品迁移（含单件未到位双态回退）：
   - 严禁修改、覆写、删除或重新导出全部 16 张世界场景底图 assets/scenes/*_{day,night}.png（3024×1296）及全部既有 assets/ui/**、assets/characters/**、assets/placeholders/**、9 个 scenes/world/*.tscn、data/{items,clues,npcs}.json 与原始生产目录（前端升级/、美术/、场景/、开场/、死亡结局/）；严禁添加任何覆盖底图建筑/招牌/铁轨的修补贴片；
   - 确认 前端升级/.gdignore 为空文件；若存在 前端升级/工作流/capture_boundary.py，可先用本机嵌入式 Python（"C:\Program Files\Blender Foundation\Blender 5.3\5.3\python\bin\python.exe"）运行 capture_boundary.py --verify 确认既有受保护资产 0 字节改动；
   - 仅迁移 前端升级/成品/ 下已产出的 **Batch W1** `.png` 本体（不复制任何 .import，不触碰源文件）到全新运行时目录：
     * 前端升级/成品/scenes/parallax/*.png -> assets/scenes/parallax/（6 张 3400×1296 近景视差）
     * 前端升级/成品/scenes/states/*.png -> assets/scenes/states/（花坛三态、道口封条双态、监控双态）
     * 前端升级/成品/scenes/fx/*.png -> assets/scenes/fx/（6 张光束/树影/钨丝光晕/雨丝/涟漪/浮尘贴图）
     * 前端升级/成品/ui/world_prompts/*.png -> assets/ui/world_prompts/（6 件毛边牛皮纸热区签/黄铜 E 章/远距微光钉/NPC 标记/粉笔落点圈）
   - 若 assets/ui/world_prompts/*.png 已复制，仅在 assets/ui/atlas_manifest.json 顶层向后兼容增量登记 "world_prompts" 元数据块（既有 hud_money_derivatives / ui / ui2 / ui4 四个顶层键逐字保持不变）；
   - **双态回退必保**：运行时对每一张 W1 贴图（包括可能尚未产出的个别夜版贴图，如 tram_seal_police_d10_night.png 等）均须通过 ResourceLoader.exists(path) 检测——存在时加载正式 PNG；若某张夜版或状态贴图暂缺，道口封条自动回退至同状态日版贴图（乘夜间冷蓝环境色）或 17 号第 2/5.4 节的 WorldFallbackTextures.make_tape_line() 斑马警戒线 Line2D，其余缺失项按 17 号第 2 节回退表零报错降级。

2. 数据配置与 5 枚 GL Compatibility 纯 2D 世界着色器：
   - 在 data/config.json 顶层新增 "world_visual"（17 号 3.1 完整配置块），并在既有 "scene_grounding" 内**仅追加** 6 个室内场景后墙脚线 floor_profile（脚线 Y 严格 <= 1044，严禁修改 walking_bounds / anchor_bounds，保护 140px 窄走廊绕行契约）；
   - 新建 shaders/{character_env_light,world_sunbeam_sway,world_leaf_shadow,world_puddle_ripple,world_lamp_flicker}.gdshader（17 号第 4 节：100% 兼容 gl_compatibility 纯 canvas_item，水洼严禁使用 hint_screen_texture / BackBufferCopy；NPC 呼吸与转身挤压在 vertex() 以脚底为枢轴变换，保持节点 scale/position 与 avatar.modulate 契约色不变）。

3. 世界场景层运行时动态装配（17 号第 5 节，9 个 scenes/world/*.tscn 零修改）：
   - 新建 scripts/world/{WorldVisualRig,WorldNarrativeStates,WorldWeatherRig,WorldFallbackTextures}.gd 并接入 scripts/world/WorldSceneBase.gd：
     * BackgroundDay / BackgroundNight 的 modulate 恒为 Color.WHITE；切场与换时段第 0 帧立即设好 BackgroundDay/Night.visible 与 RainOverlay.visible，同场景昼夜切换用独立瞬态 TimeCrossfadeSnapshot(-94) 做 0.45s 淡出；
     * 按绝对 Z 阶梯（z_as_relative = false）动态挂载：SlotGradeOverlay(-95)、LightingFXBack(-90)、NarrativeStateLayer(-85：承载花坛完好/撞毁/雨刷三态、平交道口施工/D10公安警戒双态、智勇家监控故障/修复双态；注意道口封条贴片必须在 NarrativeStateLayer 而非 SealOverlay 下)、PuddleLayer(-50)、GroundFeedbackLayer(-40：ChalkRing 与 4 节点轮换 FootstepPool)、LightingFXFront(1350：斜阳光束/暖金浮尘/钨丝灯晕)、室外 ForegroundParallax(1400，视差系数 1.18)；
     * **视差防露边公式**：必须使用缩放后实际显示宽高 display_w = fg_sprite.texture.get_width() * fg_sprite.scale.x、display_h = fg_sprite.texture.get_height() * fg_sprite.scale.y 计算 ForegroundParallax.position = Vector2(-(camera.position.x - 1512.0) * (factor - 1.0) - (display_w - 3024.0) * 0.5, -(display_h - 1296.0) * 0.5)，并在花坛特写 set_flowerbed_closeup(active) 时 0.25s 自动淡出至 0.0；
     * **Godot 4 生命周期保护**：on_actor_added(node) 在 not node.is_node_ready() 时必须通过 node.ready.connect(_bind_actor.bind(node), CONNECT_ONE_SHOT) 延后至 NpcAnchor._ready() 完成后再幂等挂载 character_env_light 与 WetReflection(-45)，并在绑定末尾立即同步一次 light_zones 受光 uniform（refresh_interactions() 末尾同步调用 sync_all_actors()）；
     * **D7 分层暴雨**：RainOverlay 根节点保持 z=-100 与 visible == is_rain_day() 并设 color.a = 0 作容器；室外挂 OutdoorRainTint + RainFar(-60) + RainNear(1420) + EaveDrips(1420) + PuddleLayer 水洼波纹；室内 6 个剖面场景隐藏全屏蓝遮罩，改为仅在 WindowRainClip_* 窗洞裁切区内落雨透冷光；
   - 校准 StreetResidentialA 花坛热区至 Vector2(2160, 1040)（特写相机 (2140, 960), zoom=1.45），商业街/医院热区移至 Vector2(2560, 900)（确保全部 S0 NPC 距可达热区 >= 130px）；
   - 按 17 号 5.5–5.8 升级 PlayerZhiyong.gd（apply_env_tint() 修复夜晚纯白发亮、footstep / auto_approach_started 信号、可选 run_front）、NpcAnchor.gd（turn_squash uniform 与 StoryMarker/TaskMarker 头顶标记，保持 flip_h 同步切换与 avatar.modulate 原公式）、GroundContactShadow.gd（pulse 宽度微动，position 不变）、InteractHotspot.gd（z=1499/1500 牛皮纸吊牌 CaptionTag、黄铜 BadgeE、330..900px 远距微光钉 DistantGlint，严格同步 caption.visible）；
   - 修改 scenes/main/Main.tscn 与 scripts/main/Main.gd：TransitionLayer/FadeRect 改为暖黑 Color(0.055, 0.045, 0.035, 0)，新增 LocationStamp 入场地点印章签，监听 UIManager.scene_changed 且仅当 FadeRect.color.a >= 0.5（玩家主动过门黑幕中）时显示印章签并调用 play_entry_push()（零修改 UIManager.gd，零触碰 DialogueOverlay.gd 单字 "无" 硬约束）。

4. 自动化无头验收扩展（tests/smoke_test.gd）：
   - 全程严格使用 res://tests/.runtime/smoke_loop.json 隔离存档（严禁触碰 user://save_loop.json），既有全部测试断言一字不删改；
   - 在 _run_all_tests() 末尾新增并 await 调用 _test_world_visual_layers()，完整覆盖 17 号第 6.2 节全部 13 组断言（含 16 张原底图 SHA256 只读锁校验、九场景图层 Z 阶梯、分时段调色与交叉淡化、S0/S6/S9 视差全行程无露边、花坛特写退让与新坐标、三组叙事多状态切换及缺失贴图回退、角色受光与 scale 恒定、D7 室外雨洼与室内窗洞雨、牛皮纸交互签与远距微光钉、脚步粒子与粉笔落点圈、暖黑转场印章铭牌、贴图缺失零报错回退；注意 -s 脚本中使用内置类型与 .call/.get）。

实施完成后，依次执行以下两条命令并确认退出码均为 0：
1) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
2) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"

最终回复请列出：
1. 新增/修改文件清单（确认 UIManager.gd、scripts/ui/*.gd、9 个 scenes/world/*.tscn 与 16 张原世界底图 0 改动，附 git status --short 与底图 SHA256 锁核验结果）；
2. Batch W1 全部 32 项贴图的实际激活状态表（已加载正式 PNG 数量 vs 启用优雅回退项）；
3. 17 号第 6.1 节既有契约与第 6.2 节 13 组新增世界层断言通过摘要，以及 [SMOKE] ALL TESTS PASSED! 与断言总数。
```

---

## 附：后续单件补图或追加 U1 / I1 时的衔接说明

1. **若 Batch W1 个别夜版状态贴图（如 `tram_seal_police_d10_night.png`）稍后补齐到 `前端升级/成品/`**：只需将该 `.png` 复制到 `assets/scenes/states/` 并重跑上方 `--import` 与 `smoke_test.gd` 两条命令，无需改任何代码即可自动由回退态切换为正式贴图。
2. **待后续 Batch U1 / I1 美术生产完毕需要接入 UI 层时**：直接按 [18_frontend_upgrade_ui_codex_plan.md](./18_frontend_upgrade_ui_codex_plan.md) 或 [19_frontend_upgrade_codex_prompt.md](./19_frontend_upgrade_codex_prompt.md) 执行即可，与本次 W1 改动完全正交、零返工。
