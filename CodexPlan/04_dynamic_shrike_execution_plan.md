# 《十日伯劳记》动态伯劳启动过场 — Codex 工程开发方案

> 本文档基于已通过视觉与像素验收的 `开场/成品/` 新美术资产（`title_foreground_poles.png`、`shrike_anim_sheet.png`、`shrike_corpse.png`）及校准数据 `开场/工作流/动态伯劳/scene-calibration.json`，规划由 **Codex** 执行的 Godot 4.7 工程改造方案。同时纳入用户对「标题略微缩小（`1024×288`）」的修改要求。

---

## 1. 现有工程改动评估与保留边界

- **保留不改**：
  - `Main.tscn`、`Main.gd` 及全部局内世界/UI 场景保持不变；
  - `LoopSaveManager.gd` 已实现的 `has_save_file()`、`get_save_summary()`、`reset_all_save()`、`delete_save_file()` 保持不变；
  - `开场/` 目录内任何源文件、质检图与校准 JSON **严禁修改或删除**；
  - `tests/smoke_test.gd` 原第 1–9 组测试完全保留，仅同步更新第 10 组 `_test_startup_screen()` 以适配动态伯劳过场与新资产校验。
- **需修改/新增**：
  1. 复制 3 个新 PNG 资产至 `assets/ui/startup/` 并执行 `--headless --import`；
  2. 更新 `data/config.json` 的 `startup` 配置段；
  3. 更新 `scenes/main/StartupScreen.tscn` 与 `scripts/main/StartupScreen.gd`；
  4. 更新 `tests/smoke_test.gd` 的 `_test_startup_screen()`。

---

## 2. 新美术资产迁移与导入

将 `开场/成品/` 下已验收的 3 个新版 PNG **复制**（不要复制 `.import`）到 `assets/ui/startup/`（保留已有的 `title_shiri_logo.png`、`author_emblem.png` 不动）：

| 源文件 | 目标路径 | 尺寸与格式 | SHA256 |
| :--- | :--- | :---: | :--- |
| `开场/成品/title_foreground_poles.png` | `assets/ui/startup/title_foreground_poles.png` | `3024×1296` RGBA | `4eedbf4143cd4141bc93d27ea002adb3218d2f33eb4f24b77af6142d13305942` |
| `开场/成品/shrike_anim_sheet.png` | `assets/ui/startup/shrike_anim_sheet.png` | `2048×768` RGBA (`8×3`, 单格 `256×256`) | `b65098e307f7bfd1c5a66dda3f3138bc96d3839079985efcfb0a765c57e7805c` |
| `开场/成品/shrike_corpse.png` | `assets/ui/startup/shrike_corpse.png` | `256×192` RGBA | `e4d558a541bd978a9a829baa7ea55de503d70d48dc2ff5d8f6fe68bb881209a2` |

---

## 3. 数据驱动配置更新（`data/config.json`）

在 `data/config.json` 的 `startup` 段中更新与补充动态伯劳过场及缩小标题参数（保留既有 `menu`、`reset_confirm_*`、`controls_*` 文案不变）：

```json
  "startup": {
    "game_title": "十日伯劳记",
    "author_credit": "哇星大帅 大彤大 睦子米 制作",
    "intro_fade_in_sec": 0.4,
    "author_fade_in_sec": 0.5,
    "author_hold_sec": 1.1,
    "author_fade_out_sec": 0.5,
    "world_fade_in_sec": 0.45,
    "flight_duration_sec": 2.4,
    "landing_duration_sec": 0.75,
    "perch_hold_day_sec": 1.85,
    "night_fade_sec": 1.5,
    "stiffen_sec": 0.16,
    "release_sec": 0.18,
    "fall_duration_sec": 1.06,
    "blackout_fade_sec": 0.25,
    "blackout_hold_sec": 0.6,
    "dawn_fade_sec": 1.5,
    "title_fade_sec": 0.7,
    "skip_fade_sec": 0.18,
    "menu_fade_in_sec": 0.45,
    "scene_fade_sec": 0.28,
    "bg_pan_start": 108.0,
    "bg_pan_end": 534.0,
    "fg_pan_start": 120.0,
    "fg_pan_end": 600.0,
    "perch_anchor_canvas": [2240.0, 328.0],
    "flight_start_canvas": [2800.0, 220.0],
    "corpse_screen_origin": [1196.0, 990.0],
    "corpse_display_size": [141.0, 106.0]
  }
```

> **视差定格说明**：从 `bg_pan_start = 108.0, fg_pan_start = 120.0` 平推至 `bg_pan_end = 534.0, fg_pan_end = 600.0` 后，在停驻、黑夜坠落、再次天亮与进入菜单后保持定格，使地面伯劳尸体严格静止不动（`corpse_screen_origin = (1196, 990)` 稳稳落在花坛前安全走廊，绝不漂移进右侧按钮区）。

---

## 4. `StartupScreen.tscn` 与 `StartupScreen.gd` 改造设计

### 4.1 场景节点树调整（`scenes/main/StartupScreen.tscn`）
1. **背景与前景层（`WorldBackdrop`）**：
   - `DayStreet (TextureRect)` & `NightStreet (TextureRect)`：保持 `2520×1080`；`NightStreet` 通过 `modulate.a`（`0.0 → 1.0 → 0.0`）实现黑夜渐入与破晓淡出。
   - **新增 `ShrikeCorpse (TextureRect)` 作为 `DayStreet` 子节点**（随破晓时 `DayStreet` 一同显露并锚定在地面）：
     - `texture = res://assets/ui/startup/shrike_corpse.png`
     - `expand_mode = 1`, `stretch_mode = 5`
     - `offset` 对应 `DayStreet` 本地坐标：`bg_pan_end = 534.0` 时屏幕 `(1196, 990)` 对应 `DayStreet` 本地坐标 `Vector2(1196 + 534, 990) = Vector2(1730, 990)`，尺寸 `Vector2(141, 106)`（即 `256×192` 的 `0.55` 倍）；破晓前 `visible = false`，黑幕转破晓时设为 `visible = true` 并同步跟随后半程夜间残余色调回暖。
   - `ForegroundShrike` 改名或保持节点名并加载 `res://assets/ui/startup/title_foreground_poles.png`（`2520×1080`，`offset_left = -120.0`）。建议保留节点名 `ForegroundPoles`（同步修改 `StartupScreen.gd` 与 `smoke_test.gd` 引用）。
   - **新增 `ShrikeSprite (AnimatedSprite2D)` 挂载在 `WorldBackdrop` 内（位于 `ForegroundPoles` 之后、`ReadabilityDim` 之前或之后，确保白天与夜景时清晰可见并可随夜色变暗）**：
     - `centered = false`
     - `scale = Vector2(0.8333333, 0.8333333)`（即 `5.0 / 6.0`，与 `3024×1296 → 2520×1080` 同比例）。
2. **标题与红线缩小（落实用户上一轮缩小反馈）**：
   - `TitleLogo`：`Rect2(72, 108, 1024, 288)`（由 `1230×346` 按 `1280:360` 比例缩至 `1024×288`）；
   - `RedThreadLine`：`points = PackedVector2Array(96, 414, 96, 414)`，完全展开端点 `96.0 → 940.0`（`y = 414.0`）；
   - `StartupScreen.gd` 中的 `TitleFallback` 同步改为 `Rect2(72, 108, 1024, 288)`、字号 `76`。

### 4.2 伯劳序列帧与精确枢轴配置（`StartupScreen.gd`）
使用 `SpriteFrames` + `AtlasTexture` 从 `res://assets/ui/startup/shrike_anim_sheet.png` 切片（参考 `PlayerZhiyong.gd` 做法，单格 `256×256`）：
- `fly_loop`：第 `0` 行 `0..5` 共 6 帧，`10.0 fps`，`loop = true`；每帧躯干枢轴 `[128, 132]`。
- `land_perch`：第 `1` 行 `0..5` 共 6 帧，`8.0 fps`，`loop = false`；逐帧爪部/落点枢轴表（来自 `scene-calibration.json`）：
  `[(140, 172), (133, 180), (128, 188), (128, 188), (128, 188), (128, 188)]`。
- `death_fall`：第 `2` 行 `0..5` 共 6 帧；其中：
  - 第 `0` 帧（僵直，`0.16s`）：抓线枢轴 `(126, 179)`；
  - 第 `1` 帧（松爪，`0.18s`）：抓线枢轴 `(127, 166)`，垂落 `+9` canvas px；
  - 第 `2..5` 帧（自由坠落，`1.06s`）：躯干质心枢轴 `(128, 128)`。
- **坐标换算函数（保证 `0.0 px` 接缝）**：
  ```gdscript
  const SPRITE_SCALE: float = 5.0 / 6.0
  # 给定画布坐标 point_canvas 与当前帧单元格内枢轴 pivot_cell：
  # _shrike.position = point_canvas * SPRITE_SCALE - Vector2(fg_pan, 0.0) - pivot_cell * SPRITE_SCALE
  ```
  - 当停驻在 `perch_anchor_canvas = Vector2(2240.0, 328.0)`、`fg_pan = 600.0`、`pivot_cell = Vector2(128.0, 188.0)` 时，伯劳双爪以 `0.0 px` 精准踩在 `title_foreground_poles.png` 的主电线上（屏幕点 `(1266.67, 273.33)`）。

### 4.3 六阶段启动状态机与动效逻辑
将 `Phase` 扩展为清晰可读的状态机（保留 `intro_phase_changed(phase_index: int)` 信号）：
`enum Phase { WARM_BLACK, AUTHOR, FLY_PERCH, NIGHT_FALL, DAWN_TITLE, MENU }`

1. **`WARM_BLACK` → `AUTHOR`（`0.0s – 2.5s`）**：
   - `FadeOverlay` 暖黑淡出 `0.4s` → `author_emblem.png` + `哇星大帅 大彤大 睦子米 制作` 淡入 `0.5s`、停留 `1.1s`、淡出 `0.5s`。
2. **`FLY_PERCH`（昼景飞入停驻，`~5.0s`，此阶段无标题、无尸体）**：
   - `WorldBackdrop` 显现（`DayStreet` 可见、`NightStreet` `alpha = 0`、`ShrikeCorpse` 隐藏、`TitleLayer` 隐藏）；
   - **0.0s–2.4s 飞入与视差平推**：`bg_pan` 与 `fg_pan` 使用 `smoothstep` 从 `(108, 120)` 平推至 `(534, 600)`；同时 `ShrikeSprite` 播放 `fly_loop`，从 `flight_start_canvas (2800, 220)` 沿微拱弧线（`-14 * sin(PI * u)`）飞至落点前导躯干坐标 `perch_anchor + (120, -58) + (157, 135) - (140, 172)`；
   - **2.4s–3.15s 刹停抓线**：`ShrikeSprite` 播放 `land_perch`（列 `0..5`），点位平滑收敛到 `perch_anchor (2240, 328)` 抓稳电线；
   - **3.15s–5.0s 昼景停驻**：保持 `land_perch` 末帧静立在电线上（约 `1.85s`），随后在 `5.0s–6.5s`（`1.5s`）平缓过渡夜幕（`NightStreet.modulate.a` 从 `0.0 → 1.0`，`ForegroundPoles` 与 `ShrikeSprite` 同步从白色调淡压暗偏冷蓝 `Color(0.46, 0.58, 0.76, 1.0)`）。
3. **`NIGHT_FALL`（黑夜死亡坠落，`1.4s + 0.6s 黑场`）**：
   - **0.00s–0.16s 僵直**：切 `death_fall` 第 `0` 帧（枢轴 `(126, 179)`）；
   - **0.16s–0.34s 松爪**：切 `death_fall` 第 `1` 帧（枢轴 `(127, 166)`），下移 `9` canvas px；
   - **0.34s–1.40s 重力坠落**：切 `death_fall` 第 `2..5` 帧（枢轴 `(128, 128)`），按初速度 `110.0` 与重力加速度从电线下方落至地面外 `end_y = 1220.0`（始终在安全走廊 `x ∈ [1160, 1380]` 内）；最后 `0.25s` `FadeOverlay` 淡黑至全黑并保持 `0.6s`。
4. **`DAWN_TITLE`（再次天亮 + 出现标题 + 鸟尸体不动，`1.5s`）**：
   - `ShrikeSprite.hide()`，将 `ShrikeCorpse.visible = true`（锚定于 `DayStreet` 本地坐标 `(1730, 990)`，尺寸 `141×106`）；
   - `FadeOverlay` 淡出（`0.3s`），同时 `NightStreet.modulate.a` 从 `1.0 → 0.0` 破晓回暖、`DayStreet` 显现、`ShrikeCorpse` 与 `ForegroundPoles` 由冷蓝回暖至白；
   - 同步显现缩小后的 `TitleLayer`（`TitleLogo` `1024×288` 淡入 + `RedThreadLine` 从 `96` 拉出至 `940`）。
   - **强制不动原则**：鸟尸体在整个天亮与后续菜单阶段**绝对保持完全静止**（无缩放、无位移、无呼吸抖动）。
5. **`MENU`（定格开始界面）**：
   - 隐藏 `SkipHintLabel`，淡入 `MenuLayer` 与左下常驻 `哇星大帅 大彤大 睦子米 制作`，焦点落在可用主按钮；
   - 仍支持在 `AUTHOR / FLY_PERCH / NIGHT_FALL / DAWN_TITLE` 任意时刻通过点击或 `Space / Enter / Esc` 调用 `skip_to_menu()` 直接淡出切换并定格至最终状态（昼景 + 标题与红线完整 + 静止地面尸体 + 菜单）。

---

## 5. `tests/smoke_test.gd` 验收测试更新

保留原 1–9 组测试完全不动，仅更新第 10 组 `_test_startup_screen()`：
1. 校验 5 个资产导入与尺寸：`title_shiri_logo.png (1280×360)`、`author_emblem.png (512×512)`、`title_foreground_poles.png (3024×1296)`、`shrike_anim_sheet.png (2048×768)`、`shrike_corpse.png (256×192)` 且均保留透明通道；
2. 校验 `TitleLogo.size == Vector2(1024, 288)`；
3. 校验 `ShrikeSprite` 的 `SpriteFrames` 拥有 `fly_loop (6)`、`land_perch (6)`、`death_fall (6)` 三组动画；
4. 校验自然播放完整过场时依次经过 `AUTHOR` → `FLY_PERCH` → `NIGHT_FALL` → `DAWN_TITLE` → `MENU`，进入 `MENU` 后：
   - `DayStreet.visible` 且 `NightStreet.modulate.a <= 0.01`；
   - `ShrikeSprite` 隐藏、`ShrikeCorpse.visible` 且其位置在等待若干帧后完全不变（`0 px` 位移）；
   - `TitleLogo`、`MenuLayer` 与 `BottomAuthorLabel` 可见。
5. 校验点击跳过、二次确认弹窗、彻底清档与 `smoke_loop.json` 隔离均通过。

### 必跑验收命令
```powershell
# 1. 导入新复制的 PNG 资产
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import

# 2. 运行无头全量冒烟测试
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
```
