# 35 — 父母怀疑值满「追击与斧头破门」过场动画接入 — Codex 工程执行方案

> **文档定位**：供 **Codex** 在项目根目录直接落地的 Godot `4.7.2`（`GL Compatibility`）工程级实施规范。  
> **上游美术交付**：`怀疑追击过场/成品/ui/suspicion_chase/{scene,door,climax}/*.png` 共 **13 件** 正式 PNG 已通过全量逐像素质检（`怀疑追击过场/质检/suspicion-chase-pixel-checks-ALL.json`，`4,237` 项历史只读基线零变化）。  
> **配套美术规格**：[33_suspicion_chase_cutscene_art_workflow.md](./33_suspicion_chase_cutscene_art_workflow.md)  
> **配套 Codex 启动提示词**：[36_suspicion_chase_codex_prompt.md](./36_suspicion_chase_codex_prompt.md)  
> **本阶段范围边界**：本方案落地 **13 件美术迁移、全数据驱动 3 幕 6 镜（`14.45s`）确定性过场播放器 `SuspicionChaseOverlay`、二段式跳过无缝衔接既有 `LoopEndOverlay`（`LOOP_MURDERED_EXPOSED` + `start_at_shot2` + `blood_stage = 2`）、统一触发入口 API 与全量无头/截图验收**；父母怀疑值数值玩法/HUD 系统与音频文件不在本阶段范围。

---

## 1. 实测美术交付基线与精确几何参数（已核实）

经直接读取 `怀疑追击过场/成品/atlas_manifest_patch.json`、`怀疑追击过场/质检/suspicion-chase-pixel-checks-ALL.json`、`怀疑追击过场/工作流/selected_candidates.json` 与 `怀疑追击过场/工作流/composite_previews.py`，全部 13 件已过检 PNG 的真实规格如下：

| 资产 ID | 批次 | 源路径（`怀疑追击过场/成品/…`） | 目标运行时路径（`res://assets/…`） | 实测尺寸 | 透明占比 | 权威 SHA256 |
| :-: | :-: | :--- | :--- | :-: | :-: | :--- |
| `SC_BG_01` | SCENE | `ui/suspicion_chase/scene/sc_parents_ambush_doorway.png` | `res://assets/ui/suspicion_chase/scene/sc_parents_ambush_doorway.png` | `1920×1080` | `0.000%` | `31ba2d9f6b6a72084302650b0784c0ec1e38cd2d8d839bd19e1ba03961d8cb5b` |
| `SC_BG_02` | SCENE | `ui/suspicion_chase/scene/sc_pov_corridor_flee.png` | `res://assets/ui/suspicion_chase/scene/sc_pov_corridor_flee.png` | `2048×1152` | `0.000%` | `e53dfed4f7584df24bc22491891170aca1ebb8bc69dff7ed7d8f98d57d6e3177` |
| `SC_BG_03` | SCENE | `ui/suspicion_chase/scene/sc_father_axe_throw_gap.png` | `res://assets/ui/suspicion_chase/scene/sc_father_axe_throw_gap.png` | `1920×1080` | `0.000%` | `584ff774606472eeba1d6ab53480ece51778742268428fe2b897ea0639f0cf75` |
| `SC_DR_01` | DOOR | `ui/suspicion_chase/door/sc_bedroom_door_intact.png` | `res://assets/ui/suspicion_chase/door/sc_bedroom_door_intact.png` | `2048×1152` | `0.000%` | `0f23f16dfaabe3ab26c9e8cef76103bafd2aec146a4ca22c79ed5f5d2cb7d385` |
| `SC_DR_02` | DOOR | `ui/suspicion_chase/door/sc_bedroom_door_cracked_fg.png` | `res://assets/ui/suspicion_chase/door/sc_bedroom_door_cracked_fg.png` | `2048×1152` | `3.813%` | `e4cae85f448752d5719994728c5bbd64b896ee52513ad74e30c4dbe353351c9c` |
| `SC_DR_03` | DOOR | `ui/suspicion_chase/door/sc_flying_axe_sharp.png` | `res://assets/ui/suspicion_chase/door/sc_flying_axe_sharp.png` | `1024×1024` | `77.442%` | `2a27b5a4a29b33c4685f41fad2b9b740f84e5792b9dc2ccef8fdb22b1421c5f8` |
| `SC_DR_04` | DOOR | `ui/suspicion_chase/door/sc_flying_axe_spin_blur.png` | `res://assets/ui/suspicion_chase/door/sc_flying_axe_spin_blur.png` | `1024×1024` | `50.919%` | `60a72df573a5e8ee4e041a443e0ca8c3b84e3c0b1e424c95cc8f5fc970bb70b5` |
| `SC_DR_05` | DOOR | `ui/suspicion_chase/door/sc_embedded_axe_blade.png` | `res://assets/ui/suspicion_chase/door/sc_embedded_axe_blade.png` | `1024×1024` | `65.141%` | `dd5d72665f4d12ded4c54f87c7f8619fd4e441b5397e532c4c838c9f2c16524e` |
| `SC_DR_06` | DOOR | `ui/suspicion_chase/door/sc_wood_splinters_sheet.png` | `res://assets/ui/suspicion_chase/door/sc_wood_splinters_sheet.png` | `512×512` | `78.588%` | `91c8a0a0b7535a894afd084903f52512627212bdbec48a35df97f1d7af8c344f` |
| `SC_DR_07` | DOOR | `ui/suspicion_chase/door/sc_child_hands_door_fg.png` | `res://assets/ui/suspicion_chase/door/sc_child_hands_door_fg.png` | `1920×600` | `85.609%` | `ba6f5e93b346d024bb6c014db715f578e7a607a7bcc2bf48fabb96d1c51252d6` |
| `SC_CL_01` | CLIMAX | `ui/suspicion_chase/climax/sc_father_hand_pull_axe.png` | `res://assets/ui/suspicion_chase/climax/sc_father_hand_pull_axe.png` | `1024×1024` | `58.340%` | `11607f77775a7c7783769ccff2402e970002e9990ccb1dbfca0c583bba39685e` |
| `SC_CL_02` | CLIMAX | `ui/suspicion_chase/climax/sc_mother_eye_socket_peep.png` | `res://assets/ui/suspicion_chase/climax/sc_mother_eye_socket_peep.png` | `1024×768` | `21.564%` | `62723604cca5b37a8ae0d8cbf02df9cc3ed0239d15fa1c59d165adb8f8bb09e3` |
| `SC_CL_03` | CLIMAX | `ui/suspicion_chase/climax/sc_mother_eye_pupil.png` | `res://assets/ui/suspicion_chase/climax/sc_mother_eye_pupil.png` | `256×256` | `69.444%` | `13685e477945b7e0b114ce925b700fe84e72a175d9dea8b2b609c4d70da4cd17` |

### 经 `preview_chase_01..05.jpg` 与 `mother_eye_pupil_rig_check.jpg` 肉眼验证的黄金构图坐标（`1920×1080` 基准）
- **完整门 / 破门出血挂载原位**：`(-64, -36)`，尺寸 `2048×1152`；镜 3 门板横扫关合由左外侧 `x = -1920`（半开回眸 `x = -1480`）扫至 `-64` 严丝合缝。
- **门裂口屏幕视觉中心**：`(960, 434)`。
- **镜 3 旋转飞斧**：以 `(980, 460)` 起飞经 `(980, 518)`（预览实测宽 `670px`）扑向 `(980, 520)`，缩放 `0.16 → 1.48`，自转 `720°`；`SC_DR_04` 旋转残影叠于 `SC_DR_03` 清晰本体下方。
- **镜 3–4 孩童双手**：`SC_DR_07` 满推到位坐标 `(0, 480)`（底边紧贴 `1080`），冲击后缩回 `(0, 680)` 淡出。
- **镜 4–5 嵌门斧刃**：`SC_DR_05` 劈中嵌死中心 **`(963, 425)`**、渲染尺寸 **`360×360`**（位于 `SC_DR_02` 破门后方）；镜 5 拔斧抽离经 **`(922, 479)`** 缩至 **`275×275`** 再退至 `(896, 500)` / `165×165` 淡出。
- **镜 4–5 木屑切片**：`SC_DR_06`（`512×512`）按 `3×2` 切片：`x = (i % 3) * 171, w = 170`，`y = (i / 3) * 256, h = 256`（与 `composite_previews.py:26` 一致）。
- **镜 5 爸爸扣缝大手**：`SC_CL_01` 紧扣发力中心 **`(1012, 393)`**、渲染尺寸 **`318×318`**（位于 `SC_DR_05` 与 `SC_DR_02` 之间，被破门锯齿木刺自然框住），自右上方 `(1095, 336)` 滑入，拔出时同向退离消失。
- **镜 6 母亲郑秀秀眼部傀儡骨架**：
  - `MotherEyeRig` 本地坐标空间为 `1024×768`，整体缩至宽 `563px`（`scale = 563.0 / 1024.0 ≈ 0.549805`），使眼眶实测中心 `(519, 383)` 精准落于裂口中心 `(960, 434)` → 屏幕居中定位 **`(956.15, 434.55)`**；
  - 独立黑瞳 `SC_CL_03` 在 `1024×768` 本地空间渲染尺寸 **`191×191`**，原点 `(519, 383)`，并严格裁剪在 **`18` 顶点眼裂多边形 `aperture`** 内（见第 3.2 节 `config.json`），杜绝黑瞳越界盖住睫毛；
  - 瞳孔运动轨迹：`(+8, -3)` 进场 → `(0, -2)` 扫视 → **`(-6, +10)`** 极其缓慢斜下移锁死跌坐玩家（与 `mother_eye_pupil_rig_check.jpg` & `preview_chase_05_mother_eye_climax.jpg` 1:1 一致！）；定格 `1.20s` 期间整台 `DoorClimaxStage` 缓推至 `scale = 1.12`（对齐预览 `2150 / 1920 ≈ 1.12`）。

---

## 2. 硬性边界与防回归红线（违反任一条必导致 `smoke_test.gd` 失败）

1. **历史只读锁与 0 字节漂移**：
   - 严禁修改、重导或覆盖：
     - `开场动画/质检/boundary-before.json` 中的全部 625 项文件（含 16 张既有世界底图、`assets/ui/atlas_manifest.json`、`assets/characters/**`、`assets/ui/death_ending/**`、`CodexPlan/01..22`、`CodexPlan/README.md`）；
     - `二手商店/质检/boundary-before.json` 中的历史锁文件；
     - `怀疑追击过场/质检/boundary-before.json` 中的全部 **4,237** 项既有文件（本次仅允许在全新独立命名空间 **`assets/ui/suspicion_chase/**`** 新增 13 张 PNG 及其 Godot `.import` 文件，4,237 项已有文件的 SHA256 必须 100% 不变！）；
     - 保持 `怀疑追击过场/.gdignore` 为 **0 字节空文件**，严禁修改 `怀疑追击过场/成品/**`，严禁将 `atlas_manifest_patch.json` 复制进 `assets/`。
2. **既有数据契约零破坏**：
   - 严禁修改 `data/npcs.json`（保持 31 NPC 锁）；
   - 严禁修改 `data/config.json -> opening_cutscene.assets`（保持 17 项锁）；
   - 严禁修改 `data/config.json -> dialogue_hard_constraint.fixed_body_text = "无"` 或 `DialogueOverlay.gd` 的正式模式单字 `"无"` 硬约束。
3. **既有 `LoopEndOverlay` 死亡回归零破坏（关键！）**：
   - 经核查 `tests/smoke_test.gd` L2765、L3454、L3582–3601：直接调用 `UIManager.show_death_ending({"variant": "LOOP_MURDERED_EXPOSED"})` 或在 `murdered == true` 时调用 `UIManager.show_settlement()` 存在硬断言——要求仍打开 `LoopEndOverlay`、保持 `blood_stage == 1`、`total_duration == 7.05s`、`WhisperSubtitle.text == variants["LOOP_MURDERED_EXPOSED"]["whisper_subtitle"]`，且越过守卫按 `Space/Enter/Esc` 瞬时跳至 `7.05s`。
   - 因此：**追击与破门过场必须作为独立强制模态层 `SuspicionChaseOverlay` 实现**，绝不篡改直调 `LoopEndOverlay` 的默认行为；`LoopEndOverlay.configure_death_ending()` 新增的 `start_at_shot2`（默认 `false`）与 `blood_stage`（默认 `1`）仅在由 `SuspicionChaseOverlay` 交接或显式传参时生效！
4. **存档隔离**：
   - 严禁读取、写入或覆盖玩家 `user://save_loop.json`；所有新增自动化测试与截图抓取脚本必须完全运行在 `res://tests/.runtime/smoke_loop.json` 隔离存档下。

---

## 3. 分阶段实施规范

### 阶段 1：13 件正式 PNG 原字节迁移与无头导入

1. 先核验 `怀疑追击过场/.gdignore` 存在且为 0 字节、`怀疑追击过场/质检/suspicion-chase-pixel-checks-ALL.json` 全部 13 条记录完整。
2. 将 `怀疑追击过场/成品/ui/suspicion_chase/` 下 3 个子目录（`scene/` 3 件、`door/` 7 件、`climax/` 3 件）的 **13 张 `.png` 本体原字节复制**至：
   - `assets/ui/suspicion_chase/scene/*.png`
   - `assets/ui/suspicion_chase/door/*.png`
   - `assets/ui/suspicion_chase/climax/*.png`
   *(严禁复制 `atlas_manifest_patch.json` 或任何 `.import` 文件。)*
3. 复制后立即执行 Godot 4.7.2 无头导入：
   ```powershell
   & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --headless --import --quit
   ```
   确认退出码为 `0` 且 `怀疑追击过场/` 内未生成任何 `.import` 文件。

---

### 阶段 2：数据驱动配置（`data/config.json`）

保持 `data/config.json` 既有全部块结构与值完整不动，仅做以下 2 处纯增量追加：

1. **在 `death_ending.motion` 与 `death_ending.colors` 中追加 2 阶段渗血配色与强度（向后兼容，不影响既有 `stage=1`）**：
   - `death_ending.motion` 追加：`"archive_blood_intensity_stage2": 0.58`
   - `death_ending.colors` 追加：`"stage2_stain": "#73080a"`、`"stage2_fresh_blood": "#b8050d"`
   *(保留 `death_ending.variants.LOOP_MURDERED_EXPOSED` 原有 5 个键文字不动，确保 `smoke_test.gd` L3586 断言 100% 绿灯。)*

2. **在 `data/config.json` 顶层末尾新增 `"suspicion_chase_cutscene"` 配置块**：

```json
  "suspicion_chase_cutscene": {
    "enabled": true,
    "fps": 60,
    "skip_guard_sec": 0.4,
    "skip_hint": "点击或按 Space / Enter 跳至结案封存",
    "subtitle_text": "智勇，别躲了……",
    "archive_reason": "父母怀疑值满溢，秘密暴露惨遭灭口",
    "handoff_variant": "LOOP_MURDERED_EXPOSED",
    "handoff_blood_stage": 2,
    "handoff_start_at_shot2": true,
    "assets": {
      "parents_ambush": "res://assets/ui/suspicion_chase/scene/sc_parents_ambush_doorway.png",
      "corridor_flee": "res://assets/ui/suspicion_chase/scene/sc_pov_corridor_flee.png",
      "father_throw": "res://assets/ui/suspicion_chase/scene/sc_father_axe_throw_gap.png",
      "door_intact": "res://assets/ui/suspicion_chase/door/sc_bedroom_door_intact.png",
      "door_cracked_fg": "res://assets/ui/suspicion_chase/door/sc_bedroom_door_cracked_fg.png",
      "flying_axe_sharp": "res://assets/ui/suspicion_chase/door/sc_flying_axe_sharp.png",
      "flying_axe_spin_blur": "res://assets/ui/suspicion_chase/door/sc_flying_axe_spin_blur.png",
      "embedded_axe_blade": "res://assets/ui/suspicion_chase/door/sc_embedded_axe_blade.png",
      "wood_splinters_sheet": "res://assets/ui/suspicion_chase/door/sc_wood_splinters_sheet.png",
      "child_hands_fg": "res://assets/ui/suspicion_chase/door/sc_child_hands_door_fg.png",
      "father_pull_hand": "res://assets/ui/suspicion_chase/climax/sc_father_hand_pull_axe.png",
      "mother_eye_socket": "res://assets/ui/suspicion_chase/climax/sc_mother_eye_socket_peep.png",
      "mother_eye_pupil": "res://assets/ui/suspicion_chase/climax/sc_mother_eye_pupil.png",
      "exterior_night_room": "res://assets/scenes/zhiyong_home_night.png"
    },
    "timeline": {
      "preroll_end_sec": 0.4,
      "shot1_end_sec": 2.4,
      "shot2_end_sec": 4.6,
      "shot3_throw_start_sec": 5.3,
      "shot3_slam_start_sec": 5.65,
      "shot3_end_sec": 5.8,
      "shot4_impact_sec": 5.9,
      "shot4_recoil_start_sec": 6.15,
      "shot4_end_sec": 8.0,
      "shot5_silence_end_sec": 8.6,
      "shot5_wrench_end_sec": 9.4,
      "shot5_end_sec": 10.7,
      "shot6_empty_end_sec": 11.3,
      "shot6_slide_end_sec": 11.7,
      "shot6_scan_end_sec": 12.05,
      "shot6_lock_end_sec": 12.8,
      "shot6_end_sec": 14.0,
      "total_duration_sec": 14.45
    },
    "layout": {
      "bleed_origin": [-64, -36],
      "bleed_size": [2048, 1152],
      "crack_screen_center": [960, 434],
      "door_slide_start_x": -1920,
      "door_slide_peek_x": -1480,
      "flying_axe_start_center": [980, 460],
      "flying_axe_end_center": [980, 520],
      "flying_axe_start_scale": 0.16,
      "flying_axe_end_scale": 1.48,
      "flying_axe_spin_deg": 720.0,
      "child_hands_size": [1920, 600],
      "child_hands_rest_y": 480,
      "child_hands_hidden_y": 680,
      "embedded_blade_impact_center": [963, 425],
      "embedded_blade_impact_size": 360,
      "embedded_blade_pull_center": [922, 479],
      "embedded_blade_pull_size": 275,
      "embedded_blade_exit_center": [896, 500],
      "embedded_blade_exit_size": 165,
      "father_hand_entry_center": [1095, 336],
      "father_hand_entry_size": 250,
      "father_hand_grip_center": [1012, 393],
      "father_hand_grip_size": 318,
      "father_hand_exit_center": [1105, 326],
      "father_hand_exit_size": 220,
      "splinter_cell_width": 170,
      "splinter_cell_stride_x": 171,
      "splinter_cell_height": 256,
      "subtitle_rect": [320, 910, 1280, 68],
      "subtitle_font_size": 30,
      "skip_hint_rect": [1340, 1018, 530, 38],
      "skip_hint_font_size": 20,
      "impact_shake_offsets": [
        [18, -14],
        [-16, 12],
        [13, -10],
        [-10, 8],
        [7, -5],
        [-4, 3],
        [2, -1],
        [0, 0]
      ]
    },
    "eye_rig": {
      "socket_size": [1024, 768],
      "pupil_center": [519, 383],
      "pupil_width": 191,
      "rig_width": 563,
      "rig_screen_center": [956.15, 434.55],
      "slide_offset": [72, 10],
      "pupil_offset_entry": [8, -3],
      "pupil_offset_scan": [0, -2],
      "pupil_offset_lock": [-6, 10],
      "climax_zoom_end": 1.12,
      "aperture": [
        [394, 420], [410, 401], [432, 383], [455, 370], [478, 358], [499, 352],
        [524, 350], [549, 354], [575, 365], [600, 381], [625, 402], [604, 416],
        [575, 428], [544, 435], [511, 437], [482, 435], [450, 431], [420, 428]
      ]
    },
    "colors": {
      "warm_black": "#0e0b09",
      "crimson_alert": "#6e1b19",
      "subtitle": "#f4e4c1",
      "skip_hint": "#9e9081"
    }
  }
```

---

### 阶段 3：`scripts/ui/LoopEndOverlay.gd` 向后兼容扩展

仅做克制的增量扩展，确保直调 `LoopEndOverlay` 的全部既有行为 100% 不变：

1. **新增内部字段**：
   - `var _blood_stage: int = 1`
   - `var _started_at_shot2: bool = false`
   - `var _open_elapsed_sec: float = 0.0`
2. **扩展 `configure_death_ending(payload: Dictionary = {})`**：
   - 读取 `_blood_stage = clampi(int(payload.get("blood_stage", 1)), 1, 2)`；
   - 读取 `_started_at_shot2 = bool(payload.get("start_at_shot2", false))`；
   - 初始化 `_open_elapsed_sec = 0.0`；
   - `_build_death_sequence()` 完成后：
     - 若 `bool(payload.get("skip_to_stamped", false))` 为真：保持原逻辑直接 `skip_to_stamped()`；
     - 否则若 `_started_at_shot2` 为真：调用 `set_timeline_time(_time("shot1_end_sec"))`（`4.20s`）并保持 `set_process(true)`，使界面从暖黑 `#0e0b09` 零闪烁直接进入 `SHOT2_SHEET_DROP` 并完整播完 `2.85s`（`4.20s .. 7.05s`）的档案落桌、渗血与制作组朱砂盖章！
     - 否则保持原 `set_timeline_time(0.0)`。
3. **扩展 `_build_death_sequence()` 与 `set_timeline_time()` 的 2 阶段渗血**：
   - 在 `_build_death_sequence()` 挂载 `_blood_material` 时：
     - `_blood_material.set_shader_parameter("blood_stage", _blood_stage)`
     - 当 `_blood_stage >= 2`：设置 `stain_color = _color("stage2_stain")`（默认 `#73080a`）、`fresh_blood_color = _color("stage2_fresh_blood")`（默认 `#b8050d`）；
     - 当 `_blood_stage == 1`：保持原 `stain_color = _color("archive_stain")` 不变。
   - 在 `set_timeline_time(t)` 中：
     - 目标强度 `var target_blood: float = float(_motion.get("archive_blood_intensity_stage2", 0.58)) if _blood_stage >= 2 else float(_motion["archive_blood_intensity"])`
     - `_blood_material.set_shader_parameter("blood_intensity", target_blood * _fraction(time, _time("shot2_drop_end_sec"), _time("shot2_blood_end_sec")))`
4. **修复二段式跳过防误触守卫（`_process` 与 `_try_skip`）**：
   - 在 `_process(delta)` 中先执行 `_open_elapsed_sec += delta` 再调用 `set_timeline_time(_elapsed_sec + delta)`；
   - 在 `_try_skip(event)` 中：
     - 计算 `var guard_elapsed: float = _open_elapsed_sec if _started_at_shot2 else _elapsed_sec`
     - 将守卫判断改为 `if guard_elapsed < float(_settings.get("skip_guard_sec", 0.22)) or _elapsed_sec >= _time("buttons_fade_end_sec"): return`
     - 效果：从 `SuspicionChaseOverlay` 跳过刚进入 `LoopEndOverlay`（`t = 4.20s`）时，`_open_elapsed_sec` 从 `0.0` 重新计时 `0.22s`，彻底防止一次按键误跳过 `2.85s` 落纸盖章动画；越过 `0.22s` 后玩家再次点击左键或按 `Space / Enter / Esc` 即刻跳至 `7.05s` 盖章定格与按钮可点击态！而传统未设 `start_at_shot2` 的路径与 `smoke_test.gd` 旧测试保持 100% 兼容。
   - 同步为 `LoopEndOverlay.gd` 补充 1 个测试辅助方法 `advance_open_guard(delta_sec: float) -> void`（或在测试中调 `_process(delta)`），便于无头自动化确定性测试二段防误触边界。

---

### 阶段 4：新建 `SuspicionChaseOverlay` 与 `UIManager` / `Main` 挂载

#### 4.1 新建 `scenes/ui/SuspicionChaseOverlay.tscn`
与 `scenes/ui/OpeningCutsceneOverlay.tscn` / `LoopEndOverlay.tscn` 完全同构：根 `Control`（`anchors_preset = 15`，`1920×1080`），挂载 `res://scripts/ui/SuspicionChaseOverlay.gd`。

#### 4.2 新建 `scripts/ui/SuspicionChaseOverlay.gd`（全确定性 60 FPS 状态机）
1. **公开信号、枚举与诊断属性**：
   - 信号：
     - `signal chase_phase_changed(phase_index: int, phase_name: String)`
     - `signal chase_shot_changed(shot_id: String)`
     - `signal chase_handoff_requested(skipped: bool)`
   - 枚举 `ChasePhase`：
     `PREROLL = 0`, `SHOT1_AMBUSH = 1`, `SHOT2_FLEE = 2`, `SHOT3_THROW_SLAM = 3`, `SHOT4_DOOR_SPLIT = 4`, `SHOT5_PULL_AXE = 5`, `SHOT6_MOTHER_EYE = 6`, `END_BLACKOUT = 7`, `HANDED_OFF = 8`
   - 强制模态：`func is_mandatory() -> bool: return true`
   - 13 个 `uses_formal_*` 布尔诊断字段（`uses_formal_parents_ambush`、`uses_formal_corridor_flee`、`uses_formal_father_throw`、`uses_formal_door_intact`、`uses_formal_door_cracked_fg`、`uses_formal_flying_axe_sharp`、`uses_formal_flying_axe_spin_blur`、`uses_formal_embedded_axe_blade`、`uses_formal_wood_splinters`、`uses_formal_child_hands`、`uses_formal_father_pull_hand`、`uses_formal_mother_eye_socket`、`uses_formal_mother_eye_pupil`），供 `smoke_test.gd` 核验正式资产与缺图回退。
2. **标准节点树（严格 Z-Order，全部自底向上）**：
   ```text
   SuspicionChaseOverlay (Control, 1920×1080, mouse_filter=STOP, is_mandatory() -> true)
   ├─ BlurDimBackdrop (ColorRect, gaussian_blur_darken.gdshader: Pre-Roll 模糊压暗世界)
   ├─ CrimsonAlertRim (ColorRect / FallbackArt, Pre-Roll 暗红边缘警报脉动)
   ├─ ChaseStageRoot (Control, 1920×1080, clip_contents=true)
   │  ├─ Shot1AmbushLayer (Control/TextureRect, 1920×1080, pivot=(960,540): SC_BG_01)
   │  ├─ Shot2FleeLayer (Control/TextureRect, 2048×1152 @ (-64,-36), pivot=(1024,576): SC_BG_02)
   │  ├─ Shot3ThrowGroup (Control, 1920×1080)
   │  │  ├─ FatherThrowBg (SC_BG_03, 1920×1080)
   │  │  ├─ FlyingAxeBlur (SC_DR_04, 1024×1024, pivot=(512,512))
   │  │  ├─ FlyingAxeSharp (SC_DR_03, 1024×1024, pivot=(512,512))
   │  │  └─ IntactDoorSlide (SC_DR_01, 2048×1152, 横扫关门层)
   │  ├─ DoorClimaxStage (Control, 1920×1080, pivot=(960,434), 承接震屏与镜6推近)
   │  │  ├─ ExteriorNightBlurred (复用 zhiyong_home_night.png + gaussian_blur_darken)
   │  │  ├─ EmbeddedAxeBlade (SC_DR_05, 镜4震颤 / 镜5撬动抽离)
   │  │  ├─ FatherPullHand (SC_CL_01, 镜5扣缝拔斧右手)
   │  │  ├─ MotherEyeRig (Control, 1024×768, pivot=(512,384), scale≈0.5498 置于裂口背后)
   │  │  │  ├─ MotherSocketBase (SC_CL_02, 1024×768)
   │  │  │  ├─ EyelidApertureMask (Polygon2D, 18顶点 aperture, clip_children=CLIP_CHILDREN_ONLY)
   │  │  │  │  └─ MotherPupilSprite (SC_CL_03, 191×191, 中心 (519+dx, 383+dy))
   │  │  │  └─ UpperLidShadow (Polygonal/Line2D 极细柔和上睑睫毛投影，防瞳孔上缘发硬)
   │  │  ├─ CrackedDoorFg (SC_DR_02, 2048×1152 @ (-64,-36), 中央裂口镂空压顶层)
   │  │  └─ SplinterBurstLayer (Control, 1920×1080: 14枚确定性 AtlasTexture 木屑/漆皮运动学节点)
   │  └─ ChildHandsFg (SC_DR_07, 1920×600, 镜3推门与镜4惊缩退场)
   ├─ ImpactCrimsonFlash (ColorRect, 镜4撞击 2 帧暗红瞬闪)
   ├─ EyelidVignette (ColorRect, eyelid_vignette.gdshader: 镜2奔跑压角 / 镜6定格收紧)
   ├─ WhisperSubtitle (Label, Rect2(320,910,1280,68), SourceHanSerifSC-Medium 30px #f4e4c1, 仅镜6显示「智勇，别躲了……」)
   ├─ WarmBlackCut (ColorRect, #0e0b09: Pre-Roll 收口与 14.00–14.45s 硬切静默)
   └─ SkipHintLabel (Label, Rect2(1340,1018,530,38), 20px #9e9081, 右对齐)
   ```
3. **关键逐镜确定性动效规则（支持 `set_timeline_time(t)` 任意正倒拖）**：
   - **Pre-Roll (`0.00–0.40s`)**：`BlurDimBackdrop` `blur: 0→3.2`、`dim: 0→0.88`；`CrimsonAlertRim` `a: 0→0.45→0.0`；`WarmBlackCut` `a: 0→1.0`（Quad In）。
   - **SHOT_01 (`0.40–2.40s`)**：`Shot1AmbushLayer` 可见，`WarmBlackCut` 快速揭幕（`0.12s`），`scale: 1.000 → 1.055`，轻微压迫抖动 `Vector2(sin(dt*11.0)*2.2, cos(dt*9.3)*1.8)`；`WhisperSubtitle` 不可见（全程无字）。
   - **SHOT_02 (`2.40–4.60s`)**：`Shot2FleeLayer` 可见，`scale: 1.00 → 1.24`，9 岁急促奔跑颠簸 `pos = (-64, -36) + Vector2(sin(dt*18.0)*14.0, abs(sin(dt*18.8))*(-26.0))`、`rotation_degrees = sin(dt*18.0)*1.6`，`EyelidVignette` `openness = 0.82`。
   - **SHOT_03 (`4.60–5.80s`)**：
     - `4.60–5.30s`：`FatherThrowBg` 缓推 `1.00 → 1.06`，`IntactDoorSlide` 停在半开回眸位 `x = -1480` 并微抖，`ChildHandsFg` 自 `y = 680` 急推至 `y = 480`；
     - `5.30–5.65s`（`0.35s`）：`FlyingAxeSharp` & `FlyingAxeBlur` 显现，自 `(980, 460)` `scale 0.16` 按 `u^2.2` 极速扑向 `(980, 520)` `scale 1.48`，自转 `720°`（`FlyingAxeBlur` 超前 `14°`、透明度 `0.78` 强化高速残影）；
     - `5.65–5.80s`（`0.15s`）：`IntactDoorSlide` 按 `Cubic Out` 由 `x = -1480` 猛扫至 `-64` 彻底关死挡住飞斧与门外。
   - **SHOT_04 (`5.80–8.00s`)**：
     - `5.80–5.90s`：完整门 `IntactDoorSlide` 静止喘息 `0.10s`，`ChildHandsFg` 死死抵在 `y = 480`；
     - `5.90s` 劈门瞬帧：隐藏 `Shot3ThrowGroup`，显示 `DoorClimaxStage`（`CrackedDoorFg` + `EmbeddedAxeBlade`）；`ImpactCrimsonFlash` 在 `5.90–5.96s` 闪过 `a: 0.24 → 0.0`；`DoorClimaxStage` 按 8 帧 `impact_shake_offsets` 硬切强震屏；
     - `5.90–6.45s`：`EmbeddedAxeBlade` 在 `(963, 425)` 宽 `360px` 处按 `28Hz` 阻尼衰减高频震颤（`rot: sin(dt*176.0)*5.5*exp(-dt*5.5)`、`pos.x += sin(dt*190.0)*6.0*exp(-dt*6.0)`）；
     - `5.90–7.30s`：`SplinterBurstLayer` 14 枚确定性木屑/漆皮（取 `SC_DR_06` 6 格 `AtlasTexture`）按固定初速度与重力 `g = 1150 px/s²` 自裂口四周炸飞飘落；
     - `6.15–6.70s`：`ChildHandsFg` 惊恐下缩由 `y = 480` 退回 `y = 680` 并淡出；`6.15–8.00s` `DoorClimaxStage` 轻微下沉后撤（`pos.y: 0→+14`, `scale: 1.00→0.97`）模拟跌坐低机位。
   - **SHOT_05 (`8.00–10.70s`)**：
     - `8.00–8.60s`：`0.60s` 真空死寂，仅余 2 粒木灰慢落；
     - `8.60–9.40s`：`EmbeddedAxeBlade` 受外力左右撬动扭转（`rot: sin(dt*16.0)*6.8°`，中心微移，伴随 4 枚额外小木屑自裂口下缘簌落）；
     - `9.40–10.70s`：`FatherPullHand` 自 `(1095, 336)` 宽 `250px` 滑入至 `(1012, 393)` 宽 `318px` 紧扣斧背与木缘（`9.40–9.75s`），随后在 `9.75–10.70s` 与 `EmbeddedAxeBlade` 同步发力震颤并向裂口后方缩退抽离（斧刃 `(963,425)/360 → (922,479)/275 → (896,500)/165, a→0`；大手 `(1012,393)/318 → (1105,326)/220, a→0`），`10.70s` 裂缝彻底敞空露出虚化门外夜景。
   - **SHOT_06 (`10.70–14.00s`)**：
     - `10.70–11.30s`：`0.60s` 空缝微光蓄势，仅可见裂口后虚化暗夜里屋；
     - `11.30–11.70s`：`MotherEyeRig` 自右侧阴影无声滑入（偏移 `(+72,+10) → (0,0)`，`modulate` 由暗黑压影渐显），初始瞳孔在 `(+8, -3)`；
     - `11.70–12.05s`：黑瞳微扫 `(+8, -3) → (0, -2)`；
     - `12.05–12.80s`：黑瞳极其缓慢而精准地斜下移 `(0, -2) → (-6, +10)` 死死锁死镜头；同时 `WhisperSubtitle`（`智勇，别躲了……`）于 `12.15–12.75s` 柔和淡入至 `alpha = 0.96`（**严禁读取 `dialogue_hard_constraint` 或 `is_demo_dialogue_enabled()`，任何模式始终显示！**）；
     - `12.80–14.00s`：**`1.20s` 压迫定格**，黑瞳锁死 `(-6, +10)`，`DoorClimaxStage` 沿裂口中心 `(960, 434)` 缓慢推近 `scale: 0.97 → 1.12`，`EyelidVignette` 聚焦裂口中心 `focus_uv = (0.50, 0.40)` 并由 `openness 0.88 → 0.56` 收紧四周暗角。
   - **END_BLACKOUT (`14.00–14.45s`)**：`14.00s` 零淡出直接硬切 `WarmBlackCut.color.a = 1.0`，`WhisperSubtitle` 瞬灭，保持 **`0.45s`** 绝对静默（无第四幕破门黑影）。
   - **自动交接 (`t >= 14.45s`)**：在 `_process(delta)` 抵达 `total_duration_sec` 时自动调用 `finish_and_handoff(false)`。
4. **二段式跳过与交接防重入（`skip_to_archive_drop` / `finish_and_handoff`）**：
   - `_try_skip(event)`：须同时满足 `not _handed_off`、`is_visible_in_tree()`、`UIManager.overlay_stack.back() == self`、`_elapsed_sec >= skip_guard_sec`（`0.40s`）；检测到左键按下或 `Space / Enter / KP_Enter / Escape / ui_accept / ui_cancel` 时调用 `get_viewport().set_input_as_handled()` 与 `skip_to_archive_drop()`。
   - `skip_to_archive_drop()` 等价于调用 `finish_and_handoff(true)`。
   - `finish_and_handoff(skipped: bool = false)`：
     1. 若 `_handed_off` 为真直接 `return`；置 `_handed_off = true`、`set_process(false)`、切换 `chase_phase = ChasePhase.HANDED_OFF`；
     2. 若 `bool(_payload.get("mark_murdered", true))` 为真：调用 `LoopSaveManager.set_flag("murdered", true)`；
     3. 发出 `chase_handoff_requested.emit(skipped)` 与 `UIManager.suspicion_chase_finished.emit(skipped)`；
     4. 直接调用 `UIManager.show_death_ending(handoff_payload)`，传入：
        ```gdscript
        {
            "variant": String(_settings.get("handoff_variant", "LOOP_MURDERED_EXPOSED")),
            "start_at_shot2": bool(_settings.get("handoff_start_at_shot2", true)),
            "blood_stage": int(_settings.get("handoff_blood_stage", 2)),
            "result": merged_result,
        }
        ```
        由此实现：`show_death_ending` 先 `close_all()` 销毁 `SuspicionChaseOverlay`，随后打开 `LoopEndOverlay` 并从 `t = 4.20s` 暖黑无缝进入 `2.85s` 木桌落纸、`blood_stage = 2` 渗血与制作组朱砂印章动画！

#### 4.3 新建 `scripts/ui/SuspicionChaseFallbackArt.gd`
仿照 `OpeningFallbackArt.gd` / `DeathEndingFallbackArt.gd` 的极简 `_draw()` 自绘回退，为全部 13 种 `kind` 提供高对比几何占位图（特别确保 `door_cracked_fg` 回退件中央裂口区域不绘制实心矩形，保持视觉镂空可透过看到底层斧刃与眼睛），实现缺图零报错运行。

#### 4.4 更新 `scripts/autoload/UIManager.gd` 与 `scripts/main/Main.gd`
1. `scripts/autoload/UIManager.gd`：
   - 新增 3 个公共信号：
     ```gdscript
     signal suspicion_chase_started()
     signal suspicion_chase_phase_changed(phase_index: int, phase_name: String)
     signal suspicion_chase_finished(skipped: bool)
     ```
   - 新增统一启动接口（放在 `show_demo_death_sequence()` 附近）：
     ```gdscript
     func show_suspicion_chase_cutscene(payload: Dictionary = {}) -> Control:
         close_all()
         var page: Control = _open_scene("SuspicionChaseOverlay")
         if page != null and page.has_method("configure_suspicion_chase"):
             page.call("configure_suspicion_chase", payload)
         suspicion_chase_started.emit()
         if page != null and bool(payload.get("skip_to_handoff", false)) and page.has_method("skip_to_archive_drop"):
             page.call("skip_to_archive_drop")
             return overlay_stack.back() if not overlay_stack.is_empty() else null
         return page
     ```
2. `scripts/main/Main.gd`：
   - 新增公共触发入口（供未来怀疑值系统或剧情钩子一行触发）：
     ```gdscript
     func trigger_suspicion_maxed_cutscene(reason: String = "", payload: Dictionary = {}) -> Control:
         var merged: Dictionary = payload.duplicate(true)
         if not reason.is_empty():
             var res: Dictionary = merged.get("result", {}).duplicate(true)
             res["reason"] = reason
             merged["result"] = res
         return UIManager.show_suspicion_chase_cutscene(merged)
     ```

---

## 4. 自动化验收（`tests/smoke_test.gd` 8 组硬断言）与有头视觉截图复核

### 4.1 扩充 `tests/smoke_test.gd`
1. 在 `_run_all_tests()` 的用户参数分支中仿照 `--heyigang-shots` 新增 `--suspicion-chase-shots`，执行 `_capture_suspicion_chase_shots()` 抓拍 7 张关键帧到 `res://tests/.runtime/suspicion_chase_shots/` 后退出。
2. 在 `_run_all_tests()` 末尾（`await _test_visual_polish()` 之后）追加 `await _test_suspicion_chase_cutscene()`，完整覆盖以下 **8 组硬断言**：
   - **`CHASE 01/08` 历史边界与只读锁**：验证 `开场动画/质检/boundary-before.json`（625 项）、`二手商店/质检/boundary-before.json`、`怀疑追击过场/质检/boundary-before.json`（全部 4,237 项既有文件 SHA256 零漂移）；验证 `怀疑追击过场/.gdignore` 为 0 字节、`data/npcs.json` 为 31 名 NPC、`opening_cutscene.assets` 为 17 项、`assets/ui/atlas_manifest.json` 零改动且未将 `atlas_manifest_patch.json` 拷入 `assets/`。
   - **`CHASE 02/08` 13 件正式 PNG 导入与三方 SHA256**：逐件断言 `ResourceLoader.exists(path, "Texture2D")`、精确分辨率、RGBA8 格式，且 `assets/ui/suspicion_chase/...` == `怀疑追击过场/成品/...` == `suspicion-chase-pixel-checks-ALL.json` 三方 SHA256 完全一致。
   - **`CHASE 03/08` 3 幕 6 镜确定性时间轴与倒拖复原**：逐点采样 `0.20s`（Pre-Roll）、`1.20s`（镜 1 堵门无字）、`3.40s`（镜 2 惊逃颠簸）、`5.48s`（镜 3 飞斧缩放旋转 + 门半开 + 小孩双手）、`5.72s`（镜 3 门板横扫关合）、`5.95s`（镜 4 镂空破门 + 斧刃震颤 + 木屑粒子显影）、`9.85s`（镜 5 爸爸扣缝右手与斧刃抽离）、`11.80s`（镜 6 母亲眼扫描态）、`13.10s`（镜 6 瞳孔锁死 `(-6, +10)`、18 顶点 `EyelidApertureMask` 启用 `CLIP_CHILDREN_ONLY`、唯一字幕 `智勇，别躲了……` 可见）、`14.20s`（硬切暖黑静默）；倒拖 `14.20s -> 5.95s -> 13.10s` 断言节点显隐、瞳孔坐标与木屑位置 100% 一致。
   - **`CHASE 04/08` 自然播完无缝交接《暗夜封存》与 `blood_stage = 2`**：推进至 `14.45s` 后断言自动关闭 `SuspicionChaseOverlay`、`murdered == true`、栈顶为 `LoopEndOverlay`、`_variant_id == "LOOP_MURDERED_EXPOSED"`、`_started_at_shot2 == true`、起始 `t == 4.20s`（跳过甜牛奶，`_milk_container.visible == false`，`_desk.visible == true`）、`ArchiveSheet` 材质 `blood_stage == 2` 且 `5.30s` `blood_intensity ≈ 0.58`；推进至 `7.05s` 后发出单次 `death_seal_stamped("LOOP_MURDERED_EXPOSED")`，点击「翻回七月一日」清空模态、回到 `D1_1` 并保留跨周目线索。
   - **`CHASE 05/08` 二段式跳过与双守卫期断言**：
     - 过场 `0.15s`（`< 0.40s` 守卫）推入左键与 Space → 拦截不跳；
     - 过场 `6.50s`（`>= 0.40s`）推入 Space → 一步交接至 `LoopEndOverlay` 木桌落纸开始处 `t == 4.20s`（`StudioSealSlot.visible == false`、`RestartDemoButton.disabled == true`，绝不直接跳完盖章！）；
     - 交接后 `_open_elapsed_sec = 0.05s`（`< 0.22s` 二段守卫）再次推入 Space → 拦截不跳；
     - 推进 `_process(0.30)` 越过二段守卫后再推入 Space → 立即 `skip_to_stamped()` 定格 `7.05s`、`StudioSealSlot.visible == true`、`RestartDemoButton.disabled == false`、补发单次盖章信号；
     - 验证在过场内按 `Esc` 同样走二段式跳过而非关闭强制模态。
   - **`CHASE 06/08` 正式模式字幕隔离回归**：将 `demo_mode.use_temp_dialogues = false` 后验证镜 1–5 仍无字、镜 6 仍显示 `智勇，别躲了……`（绝不变成 `"无"`），随后恢复配置。
   - **`CHASE 07/08` 直调 `LoopEndOverlay` 零回归**：验证直调 `show_death_ending({"variant": "LOOP_MURDERED_EXPOSED"})` 仍默认 `blood_stage == 1`、`_started_at_shot2 == false`、起始 `t == 0.0s`。
   - **`CHASE 08/08` 全量缺图优雅回退**：通过 `asset_overrides` 传入 13 个虚拟不存在路径启动 `SuspicionChaseOverlay`，断言 13 个 `uses_formal_*` 均为 `false`，遍历全部 8 个阶段零报错且交接正常。

### 4.2 官方命令行验收与有头视觉抓拍复核
Codex 实施完成后，依次执行以下命令，确认退出码全部为 `0`、0 错误 0 警告：
```powershell
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --headless --import --quit
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --headless --script "res://tests/smoke_test.gd"
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --headless --script "res://tests/verify_collision_and_layers.gd"
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --script "res://tests/smoke_test.gd" -- --suspicion-chase-shots
```
随后使用视觉读图逐张核验 `tests/.runtime/suspicion_chase_shots/` 下的 7 张实机截图（`01_ambush_t1_20.png`、`02_flee_t3_40.png`、`03_throw_axe_t5_52.png`、`04_door_split_t6_02.png`、`05_father_pull_t9_85.png`、`06_mother_eye_t13_20.png`、`07_archive_stage2_t6_90.png`），确认：
1. 镜 3 飞斧与门板、孩童双手层级自然无白边；
2. 镜 4 破门裂口与斧刃对齐、木屑炸飞位置自然；
3. 镜 5 爸爸右手自然框在锯齿裂口内拔斧；
4. 镜 6 郑秀秀黑瞳精准裁剪在 18 顶点眼裂内、无双瞳重影与越界盖睫毛，底部思源宋体 `智勇，别躲了……` 居中清晰；
5. 镜 7 交接后的《暗夜封存》档案呈现 2 阶段浓重暗红渗血与清晰可读文字、制作组朱砂印章与双按钮无遮挡。
