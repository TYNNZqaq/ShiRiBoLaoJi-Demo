# 32 — 何一刚动作帧接入（开场后走向小卖部）Codex 启动提示词

> 复制下方正文直接发送给 Codex 执行落地。

---

```text
请作为《十日伯劳记》（TenDayShrike，Godot 4.7.2 GL Compatibility）的高级客户端与渲染工程师，严格阅读项目根目录 `AGENTS.md` 与执行方案 `CodexPlan/31_heyigang_action_integration_plan.md`，完成新美术包何一刚动作帧（`何一刚Sprite_Sheet\何一刚Sprite_Sheet\he_yigang_idle_walk_spritesheet.png`）的预处理与工程接入，核心接入点为：开场动画第四幕对话结束后（第五幕移交段），何一刚使用正式行走动作帧从里屋走向小卖部并衔接常驻待机。

【一、前置阅读与硬性边界（严禁违背）】
1. 先完整阅读 `AGENTS.md` 与 `CodexPlan/31_heyigang_action_integration_plan.md`。
2. 不可触碰的冻结边界：
   - 严禁修改、覆盖或删除 `开场动画/质检/boundary-before.json` 中记录的 625 个历史文件（包含 `assets/characters/idle/heyigang_idle.png`、`CodexPlan/01..22`、`CodexPlan/README.md` 等），以及源图 `何一刚Sprite_Sheet/何一刚Sprite_Sheet/he_yigang_idle_walk_spritesheet.png`。
   - 严禁修改 `data/npcs.json`（保留 31 NPC 与 `idle_path` 契约），严禁破坏 `NpcAnchor` 下 `$AvatarSprite` 的已有检测属性（scale / position.y / texture / flip_h）。
   - 严禁向 `data/config.json -> opening_cutscene.assets` 追加第 18 个键（须保持严格 17 项）。
   - 严禁破坏 `dialogue_hard_constraint.fixed_body_text = "无"`，严禁读写或污染 `user://save_loop.json`。

【二、分阶段执行任务】
1. 阶段 1 — 隔离与非破坏性去白边预处理：
   - 新建 0 字节 `何一刚Sprite_Sheet\.gdignore`。
   - 编写 PowerShell 脚本 `tools/prepare_heyigang_spritesheet.ps1`（使用 `.NET System.Drawing` + `LockBits`，无外部依赖），只读读取 `he_yigang_idle_walk_spritesheet.png`（1920×900，10×2 网格，192×450 单格）：
     - 将所有 `A == 0` 像素严格归零为 `RGBA(0,0,0,0)`；
     - 对 `0 < A < 220` 的抗锯齿边缘执行不透明邻域色彩溢色去白边处理（消除黑发与深炭灰西裤外缘 36% 亮白毛边）；
     - 输出到 `res://assets/visual_polish/sprites/he_yigang_idle_walk_clean.png` 并校验尺寸 1920×900、Row 0 第 8..9 列全透明、透明区非零 RGB 为 0。
2. 阶段 2 — 数据驱动配置（`data/config.json`）：
   - 在 `scene_npcs.action_sheets.heyigang` 登记精灵表路径、`cell_size=[192,450]`、`content_height_px=390.0`、`foot_from_center_px=199.0`、`base_facing="right"`、`"idle"`（row=0, start_col=0, frame_count=7 去掉重复尾帧 Col 7, fps=6.0, loop=true）与 `"walk"`（row=1, start_col=0, frame_count=9 去掉重复尾帧 Col 9, fps=9.0, loop=true）。
   - 在 `opening_cutscene` 新增 `father_walk_start_sec=55.5` 与 `father_walk_duration_sec=3.0`（对应 `540px / 3.0s = 180 px/s` 零滑步匀速步行）。
3. 阶段 3 — `NpcAnchor.gd` 与 `WorldVisualRig.gd` 升级：
   - 在 `NpcAnchor.gd` 保留 `$AvatarSprite` 不变的同时，为配置了 `action_sheets` 的 NPC 构建子节点 `AnimatedAvatar`（`AnimatedSprite2D`，注意不要命名为 `AnimatedSprite2D`；`AtlasTexture.filter_clip = true`；缩放 `world_height_px / 390.0`，鞋底对齐 `-24.0`），并隐藏 `$AvatarSprite`。
   - 实现 `get_visual_sprite()`、`get_shader_foot_local_y()`、`set_cutscene_action()`、`clear_cutscene_action()` 与可复用的 `walk_to()`；**修复 `_update_appearance()`，在过场动作锁向或实时步行期间无视玩家靠近转向，根治起步前段朝向右侧玩家倒着走的 Bug**，并同步维护 `$AvatarSprite.flip_h` 与材质 `turn_squash` 安全重置。
   - 更新 `WorldVisualRig.gd`：用 `node is PlayerZhiyong` 区分主角与 NPC，通过 `get_visual_sprite()` 与 `get_shader_foot_local_y()` 绑定环境光 Shader（使用动作表时关闭顶点 `breath_amp=0.0`，`foot_local_y=199.0`）与同步动画帧的 `WetReflection`。
4. 阶段 4 — 核心接入点 `OpeningCutsceneOverlay.gd`：
   - 第 1–4 幕中确保何一刚在 `(1560, 1096)` 处于 `"idle"`（第 1–3 幕确定性第 0 帧，第 4 幕等待对白期间实机微动 `"idle"`）。
   - 第 5 幕 `_apply_act5(t)`（第四幕对白结束瞬间 `t >= 55.5s`）将原静态 `smoothstep` 滑行替换为匀速线性行进（`55.5s..58.5s`）：面朝左（`flip_h=true`）播放 9fps `"walk"` 步态，穿过 `ZhiyongHome` 隔墙柱（`z=1320` 后方）步入小卖部 `(1020, 1096)`，抵达后（`58.5s..60.5s`）切回 `"idle"`；在 `finish_and_handoff()` / `skip_to_handoff()` 释放过场锁定进入实机常驻 `"idle"`。
5. 阶段 5 — 扩充断言与全量验收：
   - 运行 Godot 4.7.2 CLI `--headless --import --quit` 确认零错误；
   - 按 `CodexPlan/31` §5 在 `tests/smoke_test.gd` 追加资产、去白边、脚底齐平、缺图回退、第五幕走向小卖部帧序与防倒走、倒拖确定性及移交后交互转向断言；
   - 运行 `tests/smoke_test.gd` 与 `tests/verify_collision_and_layers.gd` 确认全部通过；
   - 抓拍第 4 幕、第 5 幕起步/穿柱/入店/站定及 `D1_1`/`D1_6` 实机截图并亲自 read_file 肉眼复核无白边、无滑步、无穿模；
   - 校验 `开场动画/质检/boundary-before.json` 625 项资产 SHA256 零漂移。

交付时请汇报：修改/新增文件清单、去白边前后指标对比、`--import` / `smoke_test.gd` / `verify_collision_and_layers.gd` 实跑结果、截图复核结论与 SHA256 边界检查结果。
```
