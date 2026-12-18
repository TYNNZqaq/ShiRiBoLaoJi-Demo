# 《十日伯劳记》启动过场至开始界面 — Codex 工程执行方案

> 本文档为交给 **Codex** 落地实施的技术规格说明书。实施过程中必须严格遵守项目根目录 [AGENTS.md](../AGENTS.md) 的代码规范、数据驱动原则、单例隔离与测试隔离要求。

---

## 1. 目标、约束与确认基线

### 1.1 实施目标
实现游戏从启动黑屏/暖黑入场、作者署名卡、老厂家属院街景缓推 + 冷夜闪回过场，到无缝定格进入开始界面的完整启动流程，并接入完整自动化验收测试。

### 1.2 核心文案与规则基线（严禁擅自更改）
- **游戏主标题**：`十日伯劳记`（不附英文 `TenDayShrike`、不附副标题、不附版本号）。
- **作者署名（新版）**：`哇星大帅 大彤大 睦子米 制作`（过场署名卡与开始界面左下角均只显示此精确字符串，不附加 `呈献：` 或其它副标题）。
- **开场视觉**：老厂家属院街景横向缓推（`building_a_day.png`）+ 瞬间冷夜闪回（`building_a_night.png`）+ 前景电线伯劳视差层（`title_foreground_shrike.png`）。
- **「开始新游戏」语义**：当存在有效本地存档时，弹出二次确认框；玩家确认后**彻底清除全部存档**（含 `persistent_data` 下的跨周目解锁线索、已解配方、已结识人物、人物笔记与周目计数，以及 `run_data`），回到第 1 周目 `D1_1`。
- **绝对禁改范围**：不得修改或删除 `开场/` 目录内的任何原始或交付文件；不得破坏 `Main.tscn` 作为纯局内主控场景的职责；不得覆盖玩家 `user://` 存档或破坏 `tests/smoke_test.gd` 现有 9 组核心测试。

---

## 2. 美术资产迁移与 Godot 导入

将 `开场/成品/` 下已通过质检的三张透明 PNG **复制**到 `assets/ui/startup/`（仅复制 `.png`，**不要**复制 `开场/成品/*.import`）：

| 源文件 | 目标路径 | 尺寸与通道 | SHA256 校验值 |
| :--- | :--- | :---: | :--- |
| `开场/成品/title_shiri_logo.png` | `assets/ui/startup/title_shiri_logo.png` | `1280×360` RGBA | `533a8fd9599b67b99e366fd9911a1e3c76925e1c7f66f451cd9efd688505ef90` |
| `开场/成品/author_emblem.png` | `assets/ui/startup/author_emblem.png` | `512×512` RGBA | `3a05df6382c43c7a469a82a89a7e9a2f48c0e762c0bb712be39818e4b74dbdf5` |
| `开场/成品/title_foreground_shrike.png` | `assets/ui/startup/title_foreground_shrike.png` | `3024×1296` RGBA | `6464b2a9ca270c9b9ee40101a17ac7b9e50322e7c0df52738b20b1dae278028f` |

复制完成后，必须先执行一次 Godot 无头资源导入命令，生成 `res://assets/ui/startup/*.png.import` 与 `.godot/imported/` 缓存，确保运行时 `ResourceLoader.exists()` 返回 `true`：
```powershell
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
```

---

## 3. 数据驱动配置（`res://data/config.json`）

在 `data/config.json` 根节点追加 `startup` 配置段，避免在脚本中硬编码业务文案与过场时长参数：

```json
  "startup": {
    "game_title": "十日伯劳记",
    "author_credit": "哇星大帅 大彤大 睦子米 制作",
    "enable_night_flash": true,
    "intro_fade_in_sec": 0.4,
    "author_fade_in_sec": 0.5,
    "author_hold_sec": 1.1,
    "author_fade_out_sec": 0.5,
    "title_reveal_sec": 2.7,
    "night_flash_delay_sec": 0.9,
    "night_flash_sec": 0.2,
    "bg_pan_start": 0.0,
    "bg_pan_end": 356.0,
    "fg_pan_start": 120.0,
    "fg_pan_end": 600.0,
    "foreground_parallax_ratio": 1.3483
  }
```

---

## 4. `LoopSaveManager.gd` 新增存档接口

在 `res://scripts/autoload/LoopSaveManager.gd` 中新增以下公共方法（禁止跨单例直接改写 `TimeSystem`、`TaskManager`、`NpcManager` 的私有变量，须严格复用信号机制）：

1. `has_save_file() -> bool`
   - 先判断 `FileAccess.file_exists(storage_path)`；
   - 再读取并解析 `JSON.parse_string(FileAccess.get_file_as_string(storage_path))`，校验其为 `Dictionary`、且 `int(parsed.get("version", 0)) == 1`、`parsed.get("persistent") is Dictionary`、`parsed.get("run") is Dictionary`。仅全部满足时返回 `true`。
2. `get_save_summary() -> Dictionary`
   - 从当前已加载的 `persistent_data` 与 `run_data`（或磁盘存档结构）提取并返回：
     - `loop_count`: `int`（当前周目）
     - `day`: `int`（读取 `components.time.day`，默认 `1`）
     - `slot`: `int`（读取 `components.time.slot`，默认 `1`）
     - `slot_label`: `String`（通过 `GameConfig.get_slot_label(slot)` 获取）
     - `money`: `float`（`get_money()`）
3. `reset_all_save() -> void`
   - 调用 `_reset_persistent()`（恢复 `loop_count = 1`，清空 `unlocked_clues`、`solved_recipes`、`met_npcs`、`npc_notes_unlocked`）；
   - 调用 `_reset_run()`（重置金钱、背包、`flags`、`components`）；
   - 发出 `loop_restarted.emit(int(persistent_data["loop_count"]), "new_game")`（自动触发 `TimeSystem._on_loop_restarted`、`TaskManager._on_loop_restarted`、`NpcManager._on_loop_restarted` 完成各自重置；`ClueManager` 直接读取 `LoopSaveManager.persistent_data`）；
   - 发出 `money_changed.emit(get_money(), 0.0)`；
   - 调用 `save_game()`（当 `autosave_enabled` 为 `true` 时写入初始干净存档）。
4. `delete_save_file() -> void`（用于测试隔离或显式删除存档）
   - 若 `FileAccess.file_exists(storage_path)`，删除该文件（`DirAccess.remove_absolute(ProjectSettings.globalize_path(storage_path))`），并重置内存态 `_reset_persistent()`、`_reset_run()` 与发出重置信号（不自动写盘）。

---

## 5. `StartupScreen.tscn` 与 `StartupScreen.gd` 设计规范

### 5.1 场景路径与节点树
- 场景：`res://scenes/main/StartupScreen.tscn`
- 脚本：`res://scripts/main/StartupScreen.gd`
- 根节点：`StartupScreen (Control)`，满屏锚点（`PRESET_FULL_RECT`，`1920×1080`）：
  - `WorldBackdrop (Control)`（背景与视差承载层，默认隐藏/淡入）：
    - `DayStreet (TextureRect)`：`res://assets/scenes/building_a_day.png`
    - `NightStreet (TextureRect)`：`res://assets/scenes/building_a_night.png`（平时 `visible = false`，冷夜闪回瞬间显现）
    - `ReadabilityDim (ColorRect)`：满屏 `Color(0.055, 0.043, 0.035, 0.255)`
    - `ForegroundShrike (TextureRect)`：`res://assets/ui/startup/title_foreground_shrike.png`
  - `TitleLayer (Control)`（片名、红线与左下作者常驻落款）：
    - `TitleLogo (TextureRect)`：`res://assets/ui/startup/title_shiri_logo.png`（若资源缺失则回退生成 `Label` `"十日伯劳记"`，`SourceHanSerifSC-Medium.otf` 字号 `92`）
    - `RedThreadLine (Line2D)`：颜色 `#762c29`，宽度 `4.0`
    - `BottomAuthorLabel (Label)`：`"哇星大帅 大彤大 睦子米 制作"`
  - `MenuLayer (Control)`（开始界面右侧菜单与存档摘要）：
    - `SaveSummaryLabel (Label)`
    - `MenuContainer (VBoxContainer / 绝对定位按钮组)`：`ContinueButton`（继续调查）、`NewGameButton`（开始新游戏）、`ControlsInfoButton`（操作说明）、`QuitButton`（退出游戏）
  - `AuthorCardLayer (Control)`（阶段 0–1 暖黑入场与作者署名卡）：
    - `CardBackdrop (ColorRect)`：满屏 `Color(0.055, 0.045, 0.035, 1.0)`
    - `AuthorEmblem (TextureRect)`：`res://assets/ui/startup/author_emblem.png`（`Rect2(735, 218, 450, 450)`）
    - `AuthorCreditLabel (Label)`：`"哇星大帅 大彤大 睦子米 制作"`（`Rect2(360, 725, 1200, 68)`，字号 `44`，颜色 `#f5e6c7`）
  - `SkipHintLabel (Label)`：`"点击或按任意键跳过"`（`Rect2(1420, 1004, 430, 42)`，字号 `22`，仅阶段 1–2 显示）
  - `ModalLayer (Control)`（本地模态层，满屏，`visible = false`，用于二次确认与操作说明弹窗）
  - `FadeOverlay (ColorRect)`（最顶层转场遮罩，满屏 `Color(0.055, 0.045, 0.035, 1.0)`，`mouse_filter = MOUSE_FILTER_IGNORE`）

### 5.2 视差与 1920×1080 精确几何坐标（不可裁切伯劳）
由 `开场/README.md` 与 `开场/工作流/preview_delivery.py` 等比放大 `1.5×` 校验得出：
- `building_a_day.png`、`building_a_night.png` 与 `title_foreground_shrike.png` 原图尺寸均为 `3024×1296`（21:9）。
- 按高度 `1080` 等比缩放显示，三层尺寸统一设为 **`Vector2(2520, 1080)`**（水平可安全偏移区间 `position.x ∈ [-600.0, 0.0]`）。
- **验证过的无裁切视差公式**：
  - 背景偏移 `bg_pan ∈ [0.0, 356.0]` → `DayStreet.position.x = -bg_pan`
  - 前景偏移 `fg_pan = clampf(120.0 + bg_pan * 1.3483, 120.0, 600.0)` → `ForegroundShrike.position.x = -fg_pan`
  - 当 `bg_pan = 0` 时 `fg_pan = 120`；当 `bg_pan = 356` 时 `fg_pan = 600`（相对速度 `1.35×`，确保右上停驻伯劳在过场与待机全过程中不被右边缘裁切，且底图绝不露白边）。
- **主界面固定元素坐标（1920×1080）**：
  - `TitleLogo`：`Rect2(68, 98, 1230, 346)`（保持 `1280:360` 比例）
  - `RedThreadLine`：起点 `Vector2(98, 462)`，终点 `Vector2(1095, 462)`（动态由起点拉出至终点）
  - `BottomAuthorLabel`：`Rect2(75, 990, 760, 48)`，左对齐，字号 `28`，颜色 `#d8c5a3`
  - `SaveSummaryLabel`：`Rect2(1395, 456, 495, 40)`，居中对齐，字号 `21`，颜色 `#f4e4c1`（无存档时隐藏）
  - 右侧 4 枚复古铁牌按钮（`UIManager.make_button(..., "res://assets/ui/retro_pack/btn_metal_plate.png")`，宽 `375` 高 `88`，横坐标 `1455`，起始纵坐标 `502`，纵向步距 `116`）：
    1. `继续调查`：`Rect2(1455, 502, 375, 88)`
    2. `开始新游戏`：`Rect2(1455, 618, 375, 88)`
    3. `操作说明`：`Rect2(1455, 734, 375, 88)`
    4. `退出游戏`：`Rect2(1455, 850, 375, 88)`

### 5.3 四阶段时序与状态机
- **阶段 0（`0.0s – 0.4s`）**：`FadeOverlay` 从 `alpha = 1.0` 淡出至 `0.0`，`AuthorCardLayer` 准备呈现；预留 `AudioManager` 可选音效钩子。
- **阶段 1（`0.4s – 2.5s`）**：`AuthorEmblem` 与 `AuthorCreditLabel` 渐入 `0.5s` → 停留 `1.1s` → 淡出 `0.5s`（`AuthorCardLayer` 随后退场）。
- **阶段 2（`2.5s – 5.2s`）**：
  - `WorldBackdrop` 显现，`bg_pan` 在 `2.7s` 内从 `0.0` 缓动推进至 `356.0`（`fg_pan` 同步从 `120.0` 推进至 `600.0`）。
  - 在进入阶段 2 后约 `0.9s` 处触发 `0.2s` **冷夜闪回**：`NightStreet` 显示并对齐同一 `bg_pan`（附加 `-6.0` px 横向微震与 `ReadabilityDim` 短暂加深至 `alpha = 0.42`），`0.2s` 后切回 `DayStreet`。
  - 同时 `TitleLogo` 渐显、`RedThreadLine` 从左向右展开。
- **阶段 3（`5.2s+`，或跳过直达）**：
  - 隐藏 `SkipHintLabel`，停掉过场 Tween 并确保 `TitleLogo`、`RedThreadLine`、`BottomAuthorLabel`、`MenuLayer` 处于完全可见状态。
  - 启动柔和的循环视差微动（`TRANS_SINE`，在 `bg_pan = 356.0` 与 `bg_pan = 0.0` 间往返，每半程约 `16.0s`）。

### 5.4 跳过逻辑与按钮交互（重要隔离约束）
- **不可调用 `UIManager.push_overlay()` 或 `UIManager.toast()`**：因为此时处于 `StartupScreen` 场景，`UIManager.main` 为 `null`。所有按钮与弹窗必须使用 `UIManager.ui_theme` 及 `UIManager` 无状态控件工厂（`make_texture`、`make_label`、`make_nine_patch`、`make_button`、`make_backdrop`）直接挂载至本地 `ModalLayer`。
- **跳过输入**：在阶段 0–2 期间，捕获左键点击或 `Space` / `Enter` / `Esc` 按键，立即调用 `skip_to_menu()` 直接落位阶段 3；进入阶段 3 后关闭跳过监听。
- **「继续调查」**：`disabled = not LoopSaveManager.has_save_file()`；点击后执行 `LoopSaveManager.load_game()` → `FadeOverlay` 淡入暖黑（`0.28s`）→ `get_tree().change_scene_to_file("res://scenes/main/Main.tscn")`。
- **「开始新游戏」**：
  - 无存档：直接调用 `LoopSaveManager.reset_all_save()` → 淡出跳转 `Main.tscn`。
  - 有存档：打开本地 `ConfirmResetModal`（`panel_confirm_popup.png`），文案明确警告将**彻底清除当前轮回进度及所有跨周目线索、推理记录与人物笔记**；提供「确认清除并开始」与「取消」。
- **「操作说明」**：打开本地 `ControlsInfoModal`（`card_note_detail.png`），展示操作说明（`WASD / 方向键移动`、`E / 点击调查`、`TAB 物品栏`、`日记本管理任务/线索/推理/人物`、`Esc 返回`）及署名 `哇星大帅 大彤大 睦子米 制作`；支持点击「返回」或按 `Esc` 关闭。
- **「退出游戏」**：短淡出后调用 `get_tree().quit()`。

---

## 6. `project.godot` 主入口切换

修改 `c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\project.godot`：
```ini
run/main_scene="res://scenes/main/StartupScreen.tscn"
```
保持 `Main.tscn` 作为局内场景不变。

---

## 7. 自动化测试接入（`tests/smoke_test.gd`）

在 `res://tests/smoke_test.gd` 中**保留原有 9 组核心流程测试不动**，新增 `_test_startup_screen()` 测试函数并在 `_run_all_tests()` 末尾调用：
1. 断言 `ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/main/StartupScreen.tscn"`。
2. 断言 3 个新增资产路径存在且实际尺寸分别为 `1280×360`、`512×512`、`3024×1296`。
3. 断言 `GameConfig.get_section("startup").get("author_credit", "") == "哇星大帅 大彤大 睦子米 制作"` 与 `game_title == "十日伯劳记"`。
4. 断言有存档时（仍严格使用隔离路径 `res://tests/.runtime/smoke_loop.json`）：
   - 实例化 `StartupScreen.tscn`，验证作者署名文本、跳过过场 `skip_to_menu()` 后 `ContinueButton` 可用、`SaveSummaryLabel` 可见；
   - 若 `--visual` 开启，额外截屏 `00_startup_author.png` 与 `00_startup_menu.png`；
   - 调用 `LoopSaveManager.reset_all_save()`，断言 `loop_count == 1`、`unlocked_clues` / `solved_recipes` / `met_npcs` / `npc_notes_unlocked` 全部清空、`TimeSystem.get_time_key() == "D1_1"`；
   - 测试完成后清理测试实例并还原测试隔离环境，确保不污染 `user://save_loop.json`。

### 必跑验收命令
```powershell
# 1. 导入新复制的 PNG 资产
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import

# 2. 运行无头全量冒烟测试（须看到 [SMOKE] ALL TESTS PASSED! 且退出码为 0）
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
```

---

## 8. 常见坑点与完成定义（DoD）

- **坑点 1**：`StartupScreen` 期间 `UIManager.main` 为 `null`，绝不能调用 `UIManager.push_overlay()` 或 `UIManager.toast()`。
- **坑点 2**：`building_a_day.png` 与 `title_foreground_shrike.png` 若未锁死 `[0, 356]` / `[120, 600]` 范围，待机循环时会露出白边或裁切右上伯劳。
- **坑点 3**：忘记先跑 `--headless --import` 直接跑 `smoke_test.gd`，会导致新 PNG 的 `ResourceLoader.exists()` 失败。
- **完成定义（DoD）**：
  - [ ] 3 个透明 PNG 已从 `开场/成品/` 复制至 `assets/ui/startup/` 并完成 `--import`。
  - [ ] `data/config.json` 已添加 `startup` 配置段，`author_credit` 为 `哇星大帅 大彤大 睦子米 制作`。
  - [ ] `LoopSaveManager.gd` 已实现 `has_save_file()`、`get_save_summary()`、`reset_all_save()`、`delete_save_file()`。
  - [ ] `StartupScreen.tscn` / `StartupScreen.gd` 已完成 4 阶段过场、跳过、视差、确认弹窗与操作说明弹窗。
  - [ ] `project.godot` 已将 `run/main_scene` 指向 `StartupScreen.tscn`。
  - [ ] `tests/smoke_test.gd` 全部断言（含新增 `_test_startup_screen`）一次通过并输出 `[SMOKE] ALL TESTS PASSED!`。
