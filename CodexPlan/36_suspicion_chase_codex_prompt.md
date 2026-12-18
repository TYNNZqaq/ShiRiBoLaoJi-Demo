# 36 — 父母怀疑值满「追击与斧头破门」过场动画接入 — Codex 启动提示词

> **配套执行方案**：[35_suspicion_chase_cutscene_codex_plan.md](./35_suspicion_chase_cutscene_codex_plan.md)  
> 复制下方完整代码块直接发送给 **Codex** 执行工程落地与全量回归验收。

---

```text
请作为《十日伯劳记》（TenDayShrike，Godot 4.7.2 GL Compatibility）的高级客户端与渲染工程师，严格阅读项目根目录 `AGENTS.md`、`CodexPlan/33_suspicion_chase_cutscene_art_workflow.md` 与工程实施方案 `CodexPlan/35_suspicion_chase_cutscene_codex_plan.md`，将 `怀疑追击过场/成品/ui/suspicion_chase/` 下已通过全部质检的 13 件正式 PNG 资产原字节迁移并接入游戏，完整落地「父母怀疑值满 · 追击与斧头破门」3 幕 6 镜（14.45s）全确定性过场播放器 `SuspicionChaseOverlay`、二段式跳过无缝衔接既有《暗夜封存》木桌卷宗（`blood_stage = 2`）与制作组朱砂盖章、统一触发入口 API 以及全量无头/视觉验收。

【一、前置阅读与严禁触碰的冻结边界（违反任一条必致 smoke_test.gd 失败）】
1. 必须先完整阅读 `AGENTS.md` 与 `CodexPlan/35_suspicion_chase_cutscene_codex_plan.md`。
2. 历史只读 SHA256 锁 0 字节漂移：
   - 严禁修改、覆盖或删除 `开场动画/质检/boundary-before.json`（625 项，含 16 张既有世界底图、`assets/ui/atlas_manifest.json`、`assets/ui/death_ending/**`、`assets/characters/**`、`CodexPlan/01..22`、`CodexPlan/README.md`）、`二手商店/质检/boundary-before.json` 以及 `怀疑追击过场/质检/boundary-before.json` 中记录的全部 4,237 项既有文件；本次仅允许在全新独立子目录 `assets/ui/suspicion_chase/**` 新增 13 张正式 PNG 及其 Godot `.import` 文件。
   - 保持 `怀疑追击过场/.gdignore` 严格为 0 字节空文件；严禁修改 `怀疑追击过场/成品/**`；严禁将 `atlas_manifest_patch.json` 复制进 `assets/` 或修改受锁的 `assets/ui/atlas_manifest.json`。
3. 既有系统与回归铁律：
   - 严禁修改 `data/npcs.json`（保持 31 NPC 锁）与 `data/config.json -> opening_cutscene.assets`（保持 17 项锁）；
   - 严禁破坏 `dialogue_hard_constraint.fixed_body_text = "无"` 与 `DialogueOverlay.gd` 正式模式约束；
   - **严禁破坏直接调用 `LoopEndOverlay` 的默认行为**：`show_death_ending({"variant": "LOOP_MURDERED_EXPOSED"})` 与 `show_settlement()` 必须保持默认 `blood_stage == 1`、`start_at_shot2 == false`、`total_duration == 7.05s` 与原有 `whisper_subtitle` 不变，确保 `smoke_test.gd` L2765/L3454/L3582–3601 零回归！
   - 严禁读写或污染玩家 `user://save_loop.json`，全部测试严格运行在 `res://tests/.runtime/smoke_loop.json`。
   - 本次不开发父母怀疑值数值/HUD 玩法系统，也不制作音频文件。

【二、分阶段实施任务（严格按 CodexPlan/35 第 3–4 节落地）】
1. 阶段 1 — 13 件 PNG 原字节迁移与导入：
   - 核验 `怀疑追击过场/质检/suspicion-chase-pixel-checks-ALL.json` 与 `怀疑追击过场/.gdignore`（0 字节）；
   - 仅将 `怀疑追击过场/成品/ui/suspicion_chase/{scene,door,climax}/*.png` 的 13 张 `.png` 原字节复制到 `assets/ui/suspicion_chase/{scene,door,climax}/*.png`（不复制 `.import` 与 `atlas_manifest_patch.json`），校验 13 份 SHA256 与 `CodexPlan/35` §1 完全一致；
   - 运行 Godot 4.7.2 CLI `--headless --import --quit` 确认零错误且 `怀疑追击过场/` 未产生 `.import`。
2. 阶段 2 — 数据驱动配置（`data/config.json`）：
   - 在 `death_ending.motion` 追加 `archive_blood_intensity_stage2 = 0.58`，在 `death_ending.colors` 追加 `stage2_stain = "#73080a"`、`stage2_fresh_blood = "#b8050d"`（不动任何既有键）；
   - 在顶层新增完整 `"suspicion_chase_cutscene"` 配置块（严格写入 `CodexPlan/35` §3 阶段 2 中的 13 件资产路径、60FPS 精确时间码、经预览验真的 `layout` 坐标，以及来自 `selected_candidates.json` 的郑秀秀 `eye_rig` 参数含 `center=[519,383]`、`pupil_width=191`、`rig_width=563`、`rig_screen_center=[956.15,434.55]` 与完整 18 顶点 `aperture` 多边形）。
3. 阶段 3 — `scripts/ui/LoopEndOverlay.gd` 向后兼容扩展：
   - 在 `configure_death_ending(payload)` 中支持可选 `blood_stage`（默认 `1`，传入 `2` 时对 `ArchiveSheet` 启用 `clue_blood_stage.gdshader` 的 `blood_stage = 2` + `stage2_stain` + `stage2_fresh_blood` + `archive_blood_intensity_stage2`）与可选 `start_at_shot2`（默认 `false`，为 `true` 时直接从 `shot1_end_sec = 4.20s` 暖黑起播 `2.85s` 木桌落纸与制作组朱砂盖章并保持 `_process(true)`）；
   - 新增独立真实开屏计时 `_open_elapsed_sec`，当 `_started_at_shot2` 为 `true` 时，`_try_skip()` 使用 `_open_elapsed_sec < skip_guard_sec`（`0.22s`）防止阶段一跳过连带误跳阶段二；`_started_at_shot2` 为 `false` 时完全沿用原 `_elapsed_sec` 守卫逻辑。
4. 阶段 4 — 新建 `SuspicionChaseOverlay` 及 `UIManager` / `Main` 入口挂载：
   - 新建 `scenes/ui/SuspicionChaseOverlay.tscn`、`scripts/ui/SuspicionChaseOverlay.gd` 与 `scripts/ui/SuspicionChaseFallbackArt.gd`：
     * 全确定性 60FPS `set_timeline_time(t)` 状态机（`PREROLL` → `SHOT1_AMBUSH` → `SHOT2_FLEE` → `SHOT3_THROW_SLAM` → `SHOT4_DOOR_SPLIT` → `SHOT5_PULL_AXE` → `SHOT6_MOTHER_EYE` → `END_BLACKOUT` → `HANDED_OFF`，总长 `14.45s`，去除第四幕，支持任意正倒拖确定复原）；
     * 镜 4–5 碎木采用 14 枚基于 `SC_DR_06` `3×2` `AtlasTexture`（`stride_x=171, w=170, h=256`）的确定性抛物线运动学节点（零随机抖动）；
     * 镜 6 母亲郑秀秀眼部使用 `MotherEyeRig`（`1024×768` 缩至 `563px` 居中 `(956.15, 434.55)`）：`MotherSocketBase` + `EyelidApertureMask`（`Polygon2D` 载入 18 顶点 `aperture`，启用 `CLIP_CHILDREN_ONLY`）裁剪 `MotherPupilSprite`（`191×191` 由 `(+8,-3) → (0,-2) → (-6,+10)` 缓慢下移锁死），叠加柔和上睑阴影；
     * 仅镜 6 底部显示全片唯一低语字幕 **`智勇，别躲了……`**（`SourceHanSerifSC-Medium.otf` `30px` `#f4e4c1`，**任何模式下均正常显示，不受 `"无"` 拦截**），镜 1–5 全程无字；定格 `1.20s` 缓推至 `1.12x` 后于 `14.00–14.45s` 硬切纯暖黑 `#0e0b09` 静默留白；
     * `is_mandatory() -> bool: return true`；**二段式跳过**：`t >= 0.40s` 后左键 / `Space` / `Enter` / `Esc` 触发 `skip_to_archive_drop()`，与自然播完一样通过防重入 `finish_and_handoff(skipped)` 置位 `murdered = true`（可配 `mark_murdered`）并交接 `UIManager.show_death_ending({"variant": "LOOP_MURDERED_EXPOSED", "start_at_shot2": true, "blood_stage": 2, ...})`，完整播一遍 `2.85s` 落纸盖章后才允许再次跳过直达按钮；
     * 暴露 13 个 `uses_formal_*` 诊断字段，缺图时由 `SuspicionChaseFallbackArt` 零报错优雅回退。
   - 在 `scripts/autoload/UIManager.gd` 新增 `suspicion_chase_started` / `suspicion_chase_phase_changed` / `suspicion_chase_finished` 信号与 `show_suspicion_chase_cutscene(payload = {})` 公共入口；在 `scripts/main/Main.gd` 新增 `trigger_suspicion_maxed_cutscene(reason = "", payload = {})` 公共触发钩子。
5. 阶段 5 — 扩充 `tests/smoke_test.gd` 8 组硬断言并执行全量验收与视觉复核：
   - 在 `tests/smoke_test.gd` 追加 `_test_suspicion_chase_cutscene()`（完整覆盖 `CodexPlan/35` §4.1 的 `CHASE 01/08 .. 08/08`：历史锁核验、13 件三方 SHA256 与 RGBA8、6 镜时间轴与倒拖确定性、自然播完交接 `LOOP_MURDERED_EXPOSED` + `blood_stage = 2`、二段式跳过双守卫全链路、正式模式字幕不受 `"无"` 拦截、直调 `LoopEndOverlay` 零回归、13 件缺图优雅回退），并新增 `--suspicion-chase-shots` 参数抓取 7 张关键帧截图至 `res://tests/.runtime/suspicion_chase_shots/`。

【三、必须完整执行的验收命令（全部退出码 0，0 错误 0 警告）】
1) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --headless --import --quit
2) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --headless --script "res://tests/smoke_test.gd"
3) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --headless --script "res://tests/verify_collision_and_layers.gd"
4) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --script "res://tests/smoke_test.gd" -- --suspicion-chase-shots

跑完后请亲自读取复核 `tests/.runtime/suspicion_chase_shots/` 下全部 7 张实机截图，最终汇报：新增/修改工程文件清单、13 件迁移 PNG 的 SHA256 核对、历史只读边界锁校验结果、`smoke_test.gd` 与 `verify_collision_and_layers.gd` 全量断言总数，以及 7 张实机关键帧截图的视觉复核结论。
```
