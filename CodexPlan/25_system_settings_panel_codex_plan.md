# 《十日伯劳记》局内 Esc 系统设置面板（设置［音量/画面］· 存档/读档 UI 占位）— Codex 工程落地方案与启动提示词

> **文档定位**：供 **Codex** 在 `c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo` 根目录直接落地的 Godot `4.7.2`（`GL Compatibility`）工程实施规范与一键执行提示词。
> **核心需求边界**：
> 1. 玩家在**游戏场景内**按 `Esc` 键打开系统设置面板（已打开其他普通弹窗时按 `Esc` 仍优先关闭栈顶弹窗；标题界面 `StartupScreen`、对话弹窗、开场过场、死亡/周目结算强制模态期间按 `Esc` **绝不误弹**设置面板）；
> 2. 一级功能键包含：**`设置`**、**`存档`**、**`读档`**（及底部 **`返回游戏`** / 右上 **`×`** 关闭键）；
> 3. **`存档`、`读档` 暂不接入业务功能**：仅渲染正式 UI 按键与点击轻提示（`UIManager.toast("存档功能暂未开放")` / `"读档功能暂未开放"`），**严禁**调用 `LoopSaveManager.save_game()` / `load_game()` 或读写 `user://save_loop.json`；
> 4. **`设置` 包含 `音量` 和 `画面` 两个次级选项，且仅实装这两项功能**：
>    - **`音量`**：实时调节 **主音量**（`Master` 总线，`0%–100%`）与 **音效音量**（`SFX` 总线，`0%–100%`，发送至 `Master`）；
>    - **`画面`**：实时切换 **全屏**（`WINDOW_MODE_FULLSCREEN`）或 **窗口**（`WINDOW_MODE_WINDOWED`，恢复 `1280×720` 并屏幕居中）；
>    - 设置项独立持久化至 `user://system_settings.json`（测试环境隔离至 `res://tests/.runtime/smoke_system_settings.json`），跨重启与新开周目保留，**零污染 `user://save_loop.json`**；
> 5. **UI 按键 100% 复用已有正式美术资源**；面板背景优先加载 [24_system_settings_panel_art_workflow.md](./24_system_settings_panel_art_workflow.md) 产出的重做高清底板，底板尚未导入时自动无缝回退至既有 `panel_clipboard_popup.png` + `liner_diary_ruled_spread.png` 高清组合层，零报错可独立先行落地。

---

## 1. 只读保护与既有测试锁兼容铁律（Codex 必读）

`tests/smoke_test.gd` 中包含两套严格的 SHA256 资产边界锁（`_frontend_verify_locks` 读取 `前端升级/质检/boundary-before.json`；`_test_opening_cutscene` 第 `3931-3938` 行读取 `开场动画/质检/boundary-before.json`）。因此实施时**必须严守以下边界**：

1. **禁止触碰任何受锁文件（0 字节改动）**：
   - 严禁修改、重导或覆盖任何既有 `assets/**` 文件（包含 `assets/ui/retro_pack/panel_confirm_popup.png`、`assets/ui/atlas_slices/**`、`assets/ui/boards/**`、`assets/ui/widgets/**`、`assets/scenes/**`）；
   - **严禁修改 `assets/ui/atlas_manifest.json`**（该文件已被 `开场动画/质检/boundary-before.json` 锁定原始 SHA256；新背景图路径统一与 `"opening_cutscene"` 一致，在 `data/config.json` 顶层新增 `"system_settings"` 块登记！）；
   - 严禁修改 `CodexPlan/01..22`、`CodexPlan/README.md`、`前端升级/**`、`开场/**`、`开场动画/**`、`死亡结局/**`、`美术/**`。
2. **新增美术资产仅走全新子目录**：
   - 若 `设置界面/成品/ui/system_settings/*.png` 已就位，仅复制 `.png` 本体至新目录 **`res://assets/ui/system_settings/`**（`bg_system_settings_board.png`、`panel_modal_confirm_hd.png`），确认 `设置界面/.gdignore` 为 0 字节空文件；
   - 若 `设置界面/成品/` 尚未产出（代码先行落地），`ResourceLoader.exists()` 自动走既有正式高清资产组合回退，代码无需二次改动，日后放入 PNG 执行 `--import` 即自动激活新底板。
3. **既有 `ui_skin_v2` 与业务表契约零破坏**：
   - 不增删 `data/config.json -> "ui_skin_v2"` 下的既有键结构，保持 `data/{items,clues,npcs,recipes,tasks_c,events_*}.json` 零修改。

---

## 2. 已有 UI 美术资源复用精确映射表（零新增按键贴图）

所有交互控件一律复用 `res://assets/ui/` 已导入的正式高清美术切片与 `UIManager` 工厂函数：

| UI 部件 | 复用既有正式资源路径（`ui_skin_v2` 启用） | 皮肤关闭回退路径 | 尺寸 / 九宫格边距 | 状态反馈实现 |
| :--- | :--- | :--- | :---: | :--- |
| **模态背景虚化** | `UIManager.make_backdrop(self)` (`shaders/gaussian_blur_darken.gdshader`) | 同左 | `1920×1080` 全屏 | 高斯模糊 + 暖黑压暗 `#140f0d` |
| **设置面板主背景** | `res://assets/ui/system_settings/bg_system_settings_board.png` *(新重做 1:1)* | 既有高清回退：`panel_clipboard_popup.png` (`NinePatch` `48,64,48,52`) + 右栏 `liner_diary_ruled_spread.png` | `Rect2(280, 130, 1360, 820)` | 双态检测 `ResourceLoader.exists()` |
| **示意图确认框重做背景** | `res://assets/ui/system_settings/panel_modal_confirm_hd.png` *(新重做 1:1)* | `panel_clipboard_popup.png`（再回退 `panel_confirm_popup.png`） | `Rect2(440, 235, 1040, 610)` | 同步升级 `StartupScreen.gd` 的 `ConfirmResetModal` 底板（节点名不变） |
| **右上角关闭键 (`×`)** | `res://assets/ui/widgets/btn_close.png` | 同左 | `Rect2(1482, 118, 150, 49)` | 与 `NotebookHub` 关闭键完全一致 |
| **一级功能键**<br>（`设置` / `存档` / `读档` / `返回游戏`） | `UIManager.skin_path("metal_button", "res://assets/ui/retro_pack/btn_metal_plate.png")` → 实际解析为 **`btn_metal_plate_hd.png`** | `btn_metal_plate.png` | `268×84`<br>九宫格 `(24,20,24,20)` | 当前激活项（`设置`）左侧钉入 **`pin_brass_red_tack.png`** (`28×28`) 并提亮 `modulate`；`存档`/`读档` 保持可点击铜铭牌样式并点击弹 Toast |
| **次级选项页签**<br>（`音量` / `画面`） | 激活：**`tab_bookmark_kraft_active.png`**<br>闲置：**`tab_bookmark_kraft_idle.png`** | `tab_dual_left.png` / `tab_dual_right.png` | `188×82`<br>九宫格 `(18,14,24,14)` | 激活页签上移 `4px`、原色显示，闲置页签 `modulate = Color(0.76, 0.70, 0.62)` |
| **参数行衬底纸条** | **`btn_paper_choice_strip.png`** | `bar_clue_strip.png` | `780×86`<br>九宫格 `(36,12,20,12)` | 承载“主音量”、“音效音量”、“显示模式”单行布局 |
| **音量滑条刻度轨 + 填充 + 微调键** | 底轨：**`atlas_slices/ui4/ruler_dark.png`**<br>填充：**`widgets/hud_progress_bar_fill.png`**（裁剪容器）<br>滑块游标：**`atlas_slices/ui5/pin_brass_red_tack.png`** + 透明可交互 `HSlider`<br>步进微调 **`-` / `+`**：**`btn_metal_plate_hd.png`** (`56×56`) | `bar_progress_frame.png` + `bar_progress_fill.png` | 轨道 `340×38`<br>步进 `5%`（`0..100`） | 支持鼠标拖动 `HSlider`、点击 `-`/`+` 铜键、键盘左右方向键微调，右侧实时显示 `"%d%%"` |
| **画面模式选择键**<br>（`全屏` / `窗口`） | 按钮底座：**`btn_metal_plate_hd.png`** (`240×78`)<br>状态指示：**`atlas_slices/ui/toggle_copper_on.png`** / **`toggle_copper_off.png`** (`76×34` 内嵌于按钮左侧) | `btn_metal_plate.png` + 朱砂圆环 `UIManager.make_round_ring` | 双按钮并排 `240×78` | 当前生效模式显示铜拨片开启态 `toggle_copper_on` + 冰蓝聚焦/高亮，另一项显示 `toggle_copper_off` |

---

## 3. 核心架构与文件改动清单

### 3.1 `data/config.json` — 新增顶层 `"system_settings"` 配置块
在 `data/config.json` 顶层末尾追加 `"system_settings"`（**所有业务默认值、文案、坐标与新背景路径全数据驱动**）：

```json
"system_settings": {
  "defaults": {
    "master_volume": 0.8,
    "sfx_volume": 1.0,
    "window_mode": "windowed",
    "windowed_size": [1280, 720]
  },
  "volume_step": 0.05,
  "buses": {
    "master": "Master",
    "sfx": "SFX"
  },
  "assets": {
    "board_bg": "res://assets/ui/system_settings/bg_system_settings_board.png",
    "confirm_modal_bg": "res://assets/ui/system_settings/panel_modal_confirm_hd.png",
    "fallback_board_bg": "res://assets/ui/atlas_slices/ui5/panel_clipboard_popup.png",
    "fallback_page_liner": "res://assets/ui/overlays/liner_diary_ruled_spread.png",
    "close_button": "res://assets/ui/widgets/btn_close.png",
    "slider_track": "res://assets/ui/atlas_slices/ui4/ruler_dark.png",
    "slider_fill": "res://assets/ui/widgets/hud_progress_bar_fill.png",
    "slider_knob": "res://assets/ui/atlas_slices/ui5/pin_brass_red_tack.png",
    "toggle_on": "res://assets/ui/atlas_slices/ui/toggle_copper_on.png",
    "toggle_off": "res://assets/ui/atlas_slices/ui/toggle_copper_off.png"
  },
  "texts": {
    "panel_title": "系 统 设 置",
    "nav_settings": "设 置",
    "nav_save": "存 档",
    "nav_load": "读 档",
    "nav_resume": "返回游戏",
    "tab_audio": "音 量",
    "tab_display": "画 面",
    "master_volume": "主音量",
    "sfx_volume": "音效音量",
    "display_mode": "画面显示",
    "mode_windowed": "窗口模式",
    "mode_fullscreen": "全屏模式",
    "display_hint": "基准画幅 1920×1080（等比保持黑边，切换立即生效）",
    "save_unimplemented_toast": "存档功能暂未开放",
    "load_unimplemented_toast": "读档功能暂未开放"
  }
}
```

### 3.2 新增全局单例 `scripts/autoload/SystemSettings.gd`（并在 `project.godot` 注册）
- **注册位置**：在 `project.godot` 的 `[autoload]` 中追加 `SystemSettings="*res://scripts/autoload/SystemSettings.gd"`（位于 `GameConfig` 之后，以便读取 `GameConfig.get_section("system_settings")`）。
- **核心职责与信号**：
  - `signal settings_changed(snapshot: Dictionary)`
  - `signal volume_changed(bus_key: String, linear_value: float)`
  - `signal window_mode_changed(mode: String)`
  - **独立存储路径**：`var storage_path: String = "user://system_settings.json"`、`var autosave_enabled: bool = true`。采用与 `LoopSaveManager` 相同的 `.tmp` + `DirAccess.rename_absolute`（若目标已存在先安全替换或覆盖写入）原子落盘，结构为 `{"version": 1, "master_volume": 0.8, "sfx_volume": 1.0, "window_mode": "windowed"}`。
  - **音频总线自动建线与音量换算（`_ensure_audio_buses()`）**：
    1. 启动时检查 `AudioServer.get_bus_index("Master")`（必为 `0`）与 `AudioServer.get_bus_index("SFX")`；
    2. 若 `"SFX"` 总线不存在，动态调用 `AudioServer.add_bus(AudioServer.bus_count)`、`AudioServer.set_bus_name(idx, "SFX")`、`AudioServer.set_bus_send(idx, "Master")`，确保主音量对全局生效、音效音量对 `SFX` 总线独立生效；
    3. `set_master_volume(value: float, persist: bool = true)` / `set_sfx_volume(value: float, persist: bool = true)`：将 `value` 钳制在 `[0.0, 1.0]`；当 `value <= 0.0001` 时调用 `AudioServer.set_bus_mute(idx, true)` 并设 `-80.0 dB`；否则 `AudioServer.set_bus_mute(idx, false)` 并设 `AudioServer.set_bus_volume_db(idx, linear_to_db(value))`。
  - **画面全屏/窗口切换与无头安全守卫（`set_window_mode(mode: String, persist: bool = true)`）**：
    1. 合法值规范化：仅接受 `"fullscreen"` 或 `"windowed"`（其余回退 `"windowed"`）；
    2. **无头零警告守卫**：更新内存字段 `window_mode = normalized` 后，仅当 `DisplayServer.get_name() != "headless" and apply_display_hw` 时才调用底层窗口 API，保证 `--headless` 跑 `smoke_test.gd` 时 **0 错误、0 警告**；
    3. 非无头实机环境下：
       - `"fullscreen"`：若当前不是全屏，记录切换前的窗口尺寸，调用 `DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)`；
       - `"windowed"`：调用 `DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)`，清除无边框标志（若被系统置位 `WINDOW_FLAG_BORDERLESS` 则设为 `false`），并将窗口尺寸恢复至配置 `windowed_size`（默认 `1280×720`）且在当前屏幕可用区 `DisplayServer.screen_get_usable_rect()` 内居中定位。
  - **绑定 `Main/AudioManager`**：若场景中存在 `AudioStreamPlayer` / `AudioStreamPlayer2D` 且归属音效职责（或 `Main.tscn` 的 `AudioManager`），可提供辅助方法 `SystemSettings.get_sfx_bus_name() -> StringName` 返回 `&"SFX"`。

### 3.3 新增局内设置面板场景与脚本：`scenes/ui/SystemSettingsOverlay.tscn` + `scripts/ui/SystemSettingsOverlay.gd`
- 根节点：`Control`，名称固定为 **`SystemSettingsOverlay`**，`anchors_preset = PRESET_FULL_RECT`。
- **布局与节点命名契约**（便于 UI 自动化测试精确检索）：
  1. 背景遮罩：`UIManager.make_backdrop(self)`（`BlurDimBackdrop`）。
  2. 主底板容器 `SettingsBoard`（`Rect2(280, 130, 1360, 820)`）：
     - 若 `ResourceLoader.exists(board_bg)` 为真：`UIManager.make_texture(board, board_bg, Rect2(0, 0, 1360, 820), "BoardArt")`；
     - 否则（无新图回退）：左+全框使用 `UIManager.make_nine_patch(board, fallback_board_bg, Rect2(0, 0, 1360, 820), Vector4(48, 64, 48, 52))`，并在右栏 `Rect2(368, 72, 932, 684)` 叠加 `UIManager.make_texture(..., fallback_page_liner, ..., "FallbackPageLiner")` 与一条深褐装订竖线 `ColorRect`（`Rect2(356, 76, 3, 676)`，`Color("5c4431")`），确保未导入新美术图前也具备清晰的双栏手账质感！
  3. 右上角关闭键 `CloseButton`：`Rect2(1482, 118, 150, 49)`，纹理 `btn_close.png`，点击调用 `UIManager.close_top`。
  4. **左侧一级功能栏 `PrimaryNavColumn`**（全局 x 对应 `board` 内 `x = 56, width = 268`）：
     - 面板主标题 `PanelTitleLabel`（`board` 内 `Rect2(44, 74, 292, 54)`，字号 `32`，思源宋体 `UIManager.get_dialogue_font("important")`，颜色：正式深木栏用浅羊皮纸 `#f5e6c7`，回退牛皮纸底板用深褐 `#30291f`）；
     - `NavSettingsButton`（`board` 内 `Rect2(56, 176, 268, 84)`，文本 `"设 置"`）：点击保持/切回设置主视图（默认激活，按钮左侧带 `ActivePin` `pin_brass_red_tack.png`）；
     - `NavSaveButton`（`board` 内 `Rect2(56, 286, 268, 84)`，文本 `"存 档"`）：**不接入存档逻辑**！点击仅调用 `UIManager.toast(texts["save_unimplemented_toast"])`；
     - `NavLoadButton`（`board` 内 `Rect2(56, 396, 268, 84)`，文本 `"读 档"`）：**不接入读档逻辑**！点击仅调用 `UIManager.toast(texts["load_unimplemented_toast"])`；
     - `NavResumeButton`（`board` 内 `Rect2(56, 656, 268, 84)`，文本 `"返回游戏"`）：点击调用 `UIManager.close_top`。
     - 键盘焦点链：4 个左侧按钮上下 `focus_neighbor_top` / `focus_neighbor_bottom` 闭合循环。
  5. **右侧次级页签栏 `SecondaryTabBar`**（`board` 内 `y = 88`）：
     - `TabAudioButton`（`board` 内 `Rect2(410, 88, 188, 78)`，文本 `"音 量"`）→ `select_subtab("audio")`（打开面板时默认选中 `"audio"`）；
     - `TabDisplayButton`（`board` 内 `Rect2(616, 88, 188, 78)`，文本 `"画 面"`）→ `select_subtab("display")`；
     - 页签下沿朱砂分隔线 `SubtabDivider`（`board` 内 `Rect2(410, 172, 840, 2)`，颜色 `#762c29`）。
  6. **次级内容页 1：`AudioSubPanel`**（`current_subtab == "audio"` 时 `visible = true`）：
     - **主音量行 `MasterVolumeRow`**（`board` 内 `Rect2(410, 224, 840, 118)`）：
       - 纸条底衬 `btn_paper_choice_strip.png`；
       - 左侧标题 `Label` `"主音量"`（字号 `26`，`#30291f`）；
       - 减号微调按钮 `MasterMinusButton`（`56×56`，文本 `"-"`，步进 `-0.05`）；
       - 刻度滑轨容器（`340×42`）：底图 `ruler_dark.png` + 裁剪填充条 `MasterFillClip`（`hud_progress_bar_fill.png`）+ 图钉游标 `MasterKnob`（`pin_brass_red_tack.png`）+ 顶层全尺寸交互 `MasterSlider`（`HSlider`，`min_value = 0.0, max_value = 100.0, step = 1.0`，样式设为透明，拖动实时驱动 `SystemSettings.set_master_volume(val / 100.0)` 并同步填充条与图钉位置）；
       - 加号微调按钮 `MasterPlusButton`（`56×56`，文本 `"+"`，步进 `+0.05`）；
       - 右侧百分比数值 `MasterValueLabel`（如 `"80%"`，字号 `24`，`#30291f`）。
     - **音效音量行 `SfxVolumeRow`**（`board` 内 `Rect2(410, 382, 840, 118)`）：
       - 同构包含 `SfxMinusButton`、`SfxFillClip`、`SfxKnob`、`SfxSlider`、`SfxPlusButton`、`SfxValueLabel`，实时驱动 `SystemSettings.set_sfx_volume(val / 100.0)`。
  7. **次级内容页 2：`DisplaySubPanel`**（`current_subtab == "display"` 时 `visible = true`）：
     - **画面显示行 `DisplayModeRow`**（`board` 内 `Rect2(410, 236, 840, 140)`）：
       - 纸条底衬 + 左侧标题 `"画面显示"`；
       - **`WindowedModeButton`**（`248×82`，文本 `"    窗口模式"`，左侧内嵌 `toggle_copper_on/off.png` 状态图）→ 点击调用 `SystemSettings.set_window_mode("windowed")`；
       - **`FullscreenModeButton`**（`248×82`，文本 `"    全屏模式"`，左侧内嵌 `toggle_copper_on/off.png` 状态图）→ 点击调用 `SystemSettings.set_window_mode("fullscreen")`；
     - 底部说明文案 `DisplayHintLabel`（`board` 内 `Rect2(420, 412, 820, 64)`，字号 `21`，`#5c4431`）。

### 3.4 `scripts/autoload/UIManager.gd` — 接入 `Esc` 打开/关闭路由与 `open_system_settings()`
1. 新增公共方法：
   ```gdscript
   func open_system_settings(subtab: String = "audio") -> Control:
   	if not can_open_system_settings():
   		return null
   	var page: Control = _open_scene("SystemSettingsOverlay")
   	if page != null and page.has_method("select_subtab"):
   		page.call("select_subtab", subtab)
   	return page
   ```
2. 新增门禁判定 `can_open_system_settings() -> bool`：
   - 必须满足：`main != null and is_instance_valid(main) and main.is_inside_tree()`；
   - `not has_modal()`；
   - `main.get("current_world") != null and is_instance_valid(main.get("current_world"))`；
   - `not TaskManager.has_pending_forced_event()` 且 `not TimeSystem.settlement_reached`；
   - 转场黑幕未处于遮挡态（`FadeRect.color.a <= 0.05`）。
3. 升级 `_unhandled_input(event: InputEvent)`：
   - 识别非长按连发（`not echo`）的 `ui_cancel` 或 `KEY_ESCAPE`；
   - 若 `has_modal()` 为 `true`：维持原逻辑（栈顶含 `confirm` 或 `is_mandatory` 时直接 `return`；否则 `close_top()` 并 `set_input_as_handled()`，**包括关闭已打开的 `SystemSettingsOverlay`**）；
   - 若 `has_modal()` 为 `false` 且 `can_open_system_settings()` 为 `true`：调用 `open_system_settings()` 并 `set_input_as_handled()`！

### 3.5 `scripts/ui/MainHUD.gd` 与 `scripts/main/StartupScreen.gd` 细节同步
1. `scripts/ui/MainHUD.gd`：
   - 顶部 `ControlsHintLabel` 文案从 `"WASD / 方向键移动    E / 点击调查    TAB 物品栏    Esc 返回"` 微调为 `"WASD / 方向键移动    E / 点击调查    TAB 物品栏    Esc 设置"`（严守 `ControlsHintBackdrop` `Rect2(400, 120, 1120, 40)` 与 `ControlsHintSlip` `Rect2(200, 0, 720, 40)` 几何契约一像素不改）。
2. `scripts/main/StartupScreen.gd`（同步解决用户上传示意图的低清背景）：
   - 在 `_request_new_game()` 构建 `ConfirmResetModal` 时，优先检查 `GameConfig.get_section("system_settings").get("assets", {}).get("confirm_modal_bg", "")` 是否已导入：
     - 若存在 `panel_modal_confirm_hd.png`：调用 `UIManager.make_texture(page, confirm_bg, Rect2(440, 235, 1040, 610), "ConfirmPopupArt")`（1:1 高清无拉伸）；
     - 若尚未导入但 `UIManager.has_skin_asset("popup_panel")` 为真：使用 `panel_clipboard_popup.png` 九宫格替代旧版 `2.5×` 低清 `panel_confirm_popup.png`；
     - 保留 `ConfirmResetModal`、`WarningLabel`、`ConfirmButton`、`CancelButton` 全部节点名称、层级与按钮回调 100% 不变。

---

## 4. 自动化验收测试规范（`tests/smoke_test.gd`）

在 `tests/smoke_test.gd` 的 `_run_all_tests()` 末尾（`_test_opening_cutscene()` 之后、最终汇总之前）追加 `await _test_system_settings_panel()`，全程将 `SystemSettings.storage_path` 指向隔离路径 `"res://tests/.runtime/smoke_system_settings.json"`，覆盖以下 8 组硬断言：

1. **配置与音频总线初始化**：`SystemSettings` 单例已挂载；`AudioServer.get_bus_index("Master") == 0`；`AudioServer.get_bus_index("SFX") >= 1` 且 `AudioServer.get_bus_send(sfx_idx) == "Master"`。
2. **局内 `Esc` 呼出与再次按 `Esc` 关闭**：实例化 `Main.tscn` 进入自由场景（无弹窗），向 `root.push_input` 发送 `KEY_ESCAPE` → 断言 `UIManager.has_modal() == true` 且栈顶为 `SystemSettingsOverlay`；再次发送 `KEY_ESCAPE` → 断言 `SystemSettingsOverlay` 关闭且 `UIManager.has_modal() == false`。
3. **模态栈优先级与防误触隔离**：
   - 打开 `NotebookHub` 后发送 `KEY_ESCAPE` → 仅关闭 `NotebookHub`，栈变为空，**未误打开** `SystemSettingsOverlay`；
   - 打开 `DialogueOverlay`（含 `confirm`）时发送 `KEY_ESCAPE` → 栈顶仍为 `DialogueOverlay`，未弹出 `SystemSettingsOverlay`；
   - 在 `StartupScreen` 场景（`UIManager.main == null`）发送 `KEY_ESCAPE` → `UIManager.has_modal() == false`。
4. **一级功能键与存读档零接入验证**：
   - 断言存在 `NavSettingsButton`、`NavSaveButton`、`NavLoadButton`、`NavResumeButton`；
   - 记录当前隔离存档 `smoke_loop.json` 的 SHA256 与内存 `run_data` 快照，依次触发 `NavSaveButton.pressed` 与 `NavLoadButton.pressed` → 断言弹出提示横幅 `CluePromptBanner`（文本含 `"暂未开放"`），且 `smoke_loop.json` SHA256 与内存存档状态 **0 变化**。
5. **次级选项「音量」实装验证**：
   - 默认处于 `"audio"` 次级页（`AudioSubPanel.visible == true`、`DisplaySubPanel.visible == false`）；
   - 操作 `MasterSlider` 设为 `50.0`、`SfxSlider` 设为 `25.0` → 断言 `AudioServer.get_bus_volume_db(0)` 约等于 `linear_to_db(0.5)`、`AudioServer.get_bus_volume_db(sfx_idx)` 约等于 `linear_to_db(0.25)`，`MasterValueLabel.text == "50%"`、`SfxValueLabel.text == "25%"`；
   - 设为 `0.0` → 断言 `AudioServer.is_bus_mute(...) == true`；点击 `MasterPlusButton` → 恢复 `5%` 且解除 `mute`。
6. **次级选项「画面」实装验证**：
   - 点击 `TabDisplayButton` → `DisplaySubPanel.visible == true`、`AudioSubPanel.visible == false`；
   - 点击 `FullscreenModeButton` → 断言 `SystemSettings.get_window_mode() == "fullscreen"` 且全屏按钮指示器处于激活态；点击 `WindowedModeButton` → 断言 `SystemSettings.get_window_mode() == "windowed"`，无头模式下零报错零警告。
7. **独立持久化与跨周目保留验证**：
   - 断言 `"res://tests/.runtime/smoke_system_settings.json"` 已生成且 JSON 字段准确；模拟 `SystemSettings.load_settings()` 重新读取仍保持刚才设置的音量与窗口模式；
   - 调用 `LoopSaveManager.restart_loop("settings_persistence_check")` 与 `reset_all_save()` → 断言 `SystemSettings` 的音量与窗口模式**不被清档重置**，同时玩家真实 `user://save_loop.json` 与 `user://system_settings.json` 零污染。
8. **新美术底板双态回退验证**：
   - 若 `res://assets/ui/system_settings/` 下正式 PNG 已导入，校验像素尺寸（`1360×820` / `1040×610`）与 RGBA 通道；并在内存中临时将 `board_bg` 指向不存在路径重开面板，验证零报错回退至既有 `panel_clipboard_popup.png` + `liner_diary_ruled_spread.png`。

---

## 5. 一键发送给 Codex 的执行提示词（直接复制使用）

```text
请先完整阅读项目根目录 AGENTS.md、CodexPlan/24_system_settings_panel_art_workflow.md 与 CodexPlan/25_system_settings_panel_codex_plan.md，在 c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo 中完整落地《十日伯劳记》局内 Esc 系统设置面板（一级功能键：设置 / 存档 / 读档；设置含次级选项：音量［主音量、音效音量］与画面［全屏、窗口］；存读档仅做 UI 按键暂不接入；复用已有 UI 美术资源并支持新重做背景底板双态加载）。

【必须严守的边界与锁约束】：
1. 严禁修改、重导或覆写任何既有 assets/** PNG（含 panel_confirm_popup.png、ui5 切片、16 张世界底图）、assets/ui/atlas_manifest.json（该文件被 开场动画/质检/boundary-before.json 锁定 SHA256，切勿改动）、CodexPlan/01..23、CodexPlan/README.md、前端升级/**、开场/**、开场动画/**、死亡结局/**、美术/** 及 data/{items,clues,npcs,recipes,tasks_c,events_*}.json。
2. 若 设置界面/成品/ui/system_settings/*.png 已产出，仅将其 .png 本体复制到新目录 assets/ui/system_settings/（确认 设置界面/.gdignore 为 0 字节空文件）；若尚未产出，必须通过 ResourceLoader.exists() 无缝回退至既有正式高清资产（panel_clipboard_popup.png + liner_diary_ruled_spread.png），确保当前零报错运行、日后放入新图 --import 即自动切换。
3. 存读档功能严格不接入：点击“存档”、“读档”按键仅调用 UIManager.toast("存档功能暂未开放") / UIManager.toast("读档功能暂未开放")，严禁调用 LoopSaveManager 读写或触碰 user://save_loop.json。

【实施步骤】：
1. 在 data/config.json 顶层末尾追加 "system_settings" 配置块（含默认音量/窗口模式、总线名 Master/SFX、新背景路径与回退路径、全部 UI 文案；不要破坏 "ui_skin_v2"、"opening_cutscene"、"world_visual" 等既有配置块）。
2. 新建 scripts/autoload/SystemSettings.gd 并在 project.godot 的 [autoload] 注册 SystemSettings（位于 GameConfig 之后）：
   - 启动时动态确保 "Master" 与 "SFX"（send -> "Master"）音频总线存在；
   - 实现主音量与音效音量 [0.0, 1.0] 调节（0% 自动 mute，>0% 解除 mute 并按 linear_to_db 写入 AudioServer）；
   - 实现画面模式 "windowed" / "fullscreen" 切换（当 DisplayServer.get_name() != "headless" 时调用 DisplayServer.window_set_mode，窗口模式恢复 1280×720 并屏幕居中；headless 模式下仅更新状态与落盘，确保无头测试 0 警告）；
   - 独立原子持久化至 user://system_settings.json（暴露 storage_path 供测试重定向隔离，绝不写入 user://save_loop.json，且不受周目重启或清档影响）。
3. 新建 scenes/ui/SystemSettingsOverlay.tscn 与 scripts/ui/SystemSettingsOverlay.gd（根节点名 SystemSettingsOverlay）：
   - 按 25 号方案第 2–3 节 100% 复用已有 UI 美术资源：BlurDimBackdrop 背景虚化、左栏一级功能键（NavSettingsButton "设 置" / NavSaveButton "存 档" / NavLoadButton "读 档" / NavResumeButton "返回游戏"，复用 btn_metal_plate_hd.png 与 pin_brass_red_tack.png 激活钉）、右上关闭键 CloseButton（btn_close.png）、右栏次级页签（TabAudioButton "音 量" / TabDisplayButton "画 面"，复用 tab_bookmark_kraft_active/idle.png）；
   - 音量次级页实装主音量与音效音量的 - / + 步进铜铭牌键、ruler_dark.png + hud_progress_bar_fill.png + pin_brass_red_tack.png + HSlider 拖动滑条及百分比显示；
   - 画面次级页实装 WindowedModeButton 与 FullscreenModeButton（复用 btn_metal_plate_hd.png + toggle_copper_on/off.png 状态指示）。
4. 更新 scripts/autoload/UIManager.gd：
   - 新增 can_open_system_settings() 与 open_system_settings(subtab = "audio")；
   - 升级 _unhandled_input(event)：当处于 Main 自由场景（main 有效、current_world 有效、无模态弹窗、无待处理强制事件、未达结算、非黑幕转场中）按下非 echo 的 Esc / ui_cancel 时打开 SystemSettingsOverlay；当已有模态弹窗时维持原栈顶关闭逻辑（含按 Esc 关闭 SystemSettingsOverlay，且不破坏 DialogueOverlay / OpeningCutsceneOverlay / LoopEndOverlay 的强制模态拦截，标题界面 StartupScreen 按 Esc 绝不弹出局内设置面板）。
5. 微调 scripts/ui/MainHUD.gd 顶部提示文本末尾 "Esc 返回" 为 "Esc 设置"（保留 ControlsHintBackdrop 与 ControlsHintSlip 精确 Rect 契约不变）；升级 scripts/main/StartupScreen.gd 的 ConfirmResetModal 背景支持优先加载 panel_modal_confirm_hd.png（缺失时优先使用高清 popup_panel 回退，保持 ConfirmResetModal / WarningLabel / ConfirmButton / CancelButton 节点名与行为 100% 不变）。
6. 在 tests/smoke_test.gd 追加 _test_system_settings_panel()（使用隔离路径 res://tests/.runtime/smoke_system_settings.json，并在测试收尾清理该临时文件或确保玩家 user:// 零污染），完整覆盖 25 号方案第 4 节全部 8 组断言。

实施完成后，依次执行以下官方 Godot 4.7.2 无头验收命令并确认退出码均为 0、错误与警告均为 0：
1) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
2) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"

最终回复请汇总：新增/修改文件清单、只读 SHA256 边界锁核验结果、已有 UI 资源复用与背景双态回退核验结果，以及 smoke_test.gd 通过断言总数。
```
