# Codex 执行提示词（直接复制使用）

下方提供两个版本的提示词：
- **版本 A（推荐）**：适用于已在工作区根目录打开的 Codex 会话，直接指向 `AGENTS.md` 与 `CodexPlan/01_startup_execution_plan.md`。
- **版本 B（独立完整版）**：自带全部关键参数与约束，可直接粘贴到全新 Codex 会话中独立执行。

---

## 版本 A：工作区精简提示词（推荐）

```text
请先阅读项目根目录的 AGENTS.md 以及 CodexPlan/01_startup_execution_plan.md，然后严格按照该执行方案在 Godot 4.7 项目中完成《十日伯劳记》启动过场至开始界面的全部开发与测试接入。

核心硬约束（务必核对）：
1. 作者署名严格使用新版字符串："哇星大帅 大彤大 睦子米 制作"（无呈献语、无副标题）；主标题仅展示 "十日伯劳记"。
2. 从 开场/成品/ 仅复制 3 个成品 PNG（title_shiri_logo.png、author_emblem.png、title_foreground_shrike.png）到 assets/ui/startup/，严禁修改或删除 开场/ 文件夹，也不要复制旧 .import 文件。
3. 在 data/config.json 添加 startup 配置段；在 LoopSaveManager.gd 新增 has_save_file()、get_save_summary()、reset_all_save()、delete_save_file()，其中「开始新游戏」确认后必须彻底清除跨周目线索、配方、人物与笔记。
4. 新建 StartupScreen.tscn 与 StartupScreen.gd，严格使用 1920×1080 布局与已校验的视差参数（bg_pan 0→356，fg_pan 120→600，显示尺寸 2520×1080）；弹窗挂载在本地 ModalLayer，禁止在 StartupScreen 中调用依赖 UIManager.main 的 UIManager.push_overlay() 或 toast()。
5. 将 project.godot 的 run/main_scene 切换为 res://scenes/main/StartupScreen.tscn，保持 Main.tscn 纯净。
6. 在 tests/smoke_test.gd 中保留原 9 组测试不动，新增 _test_startup_screen() 断言；使用 res://tests/.runtime/smoke_loop.json 隔离测试存档。

完成后必须依次执行以下两条命令验证通过（使用项目旁边的 Godot_v4.7.2-stable_win64_console.exe）：
1) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
2) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"

最终回复请列出修改与新增文件清单、实际命令输出摘要以及 [SMOKE] 断言结果。
```

---

## 版本 B：独立完整提示词（自包含全量规格）

```text
你正在协作开发 Godot 4.7（GL Compatibility）悬疑叙事游戏《十日伯劳记》（TenDayShrike），工作区位于 c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo。请先阅读 AGENTS.md 与 CodexPlan/01_startup_execution_plan.md，然后端到端完成启动过场与开始界面的工程落地与自动化验收。

### 1. 美术资源迁移与导入
- 从 开场/成品/ 仅复制以下 3 个 .png 文件到 assets/ui/startup/（严禁改动开场/原目录，不复制 .import）：
  - title_shiri_logo.png（1280×360 RGBA）
  - author_emblem.png（512×512 RGBA）
  - title_foreground_shrike.png（3024×1296 RGBA）

### 2. 数据驱动配置（data/config.json）
新增 "startup" 配置段：
- game_title: "十日伯劳记"
- author_credit: "哇星大帅 大彤大 睦子米 制作"（无呈献语、无副标题、无英文副标题）
- enable_night_flash: true
- 阶段时长与视差参数：intro_fade_in_sec=0.4, author_fade_in_sec=0.5, author_hold_sec=1.1, author_fade_out_sec=0.5, title_reveal_sec=2.7, night_flash_delay_sec=0.9, night_flash_sec=0.2, bg_pan_start=0.0, bg_pan_end=356.0, fg_pan_start=120.0, fg_pan_end=600.0, foreground_parallax_ratio=1.3483

### 3. 存档管理器扩展（scripts/autoload/LoopSaveManager.gd）
新增以下方法，且严格遵守 AGENTS.md 单例隔离规范（通过信号重置业务单例，不直接改写其他单例私有字段）：
- has_save_file() -> bool：检查文件存在并校验 JSON 为 version==1 且包含 persistent 与 run 字典。
- get_save_summary() -> Dictionary：返回 loop_count、day、slot、slot_label、money。
- reset_all_save() -> void：调用 _reset_persistent() 与 _reset_run()，发出 loop_restarted.emit(1, "new_game") 与 money_changed.emit(get_money(), 0.0)，并调用 save_game()，彻底清除跨周目线索、配方、已结识人物与笔记。
- delete_save_file() -> void：删除当前 storage_path 文件并重置内存状态与发出重置信号（不写盘）。

### 4. 启动场景与交互（scenes/main/StartupScreen.tscn + scripts/main/StartupScreen.gd）
- 视口 1920×1080，整体四阶段流程（约 5.2s，阶段 0–2 任意点击或 Space/Enter/Esc 平滑跳过直达阶段 3）：
  - 阶段 0（0.4s）：暖黑 Color(0.055, 0.045, 0.035, 1.0) 淡入，预留可选音效钩子（无音频不报错）。
  - 阶段 1（2.1s）：居中显示 author_emblem.png（Rect2(735, 218, 450, 450)）与 "哇星大帅 大彤大 睦子米 制作"（Rect2(360, 725, 1200, 68)，LXGWWenKai-Regular.ttf 44px，#f5e6c7）。
  - 阶段 2（2.7s）：building_a_day.png（2520×1080）与 title_foreground_shrike.png（2520×1080）按 bg_pan 0→356、fg_pan 120→600 视差横移；在 0.9s 处插入 0.2s building_a_night.png 冷夜闪回（带轻微横向错位）；同时显现 title_shiri_logo.png（Rect2(68, 98, 1230, 346)）与 #762c29 暗红 Line2D（Vector2(98, 462) → Vector2(1095, 462)）。
  - 阶段 3（定格开始界面）：隐藏跳过提示；视差层在 bg_pan [0, 356] 间柔和往返微动；左下常驻 "哇星大帅 大彤大 睦子米 制作"（Rect2(75, 990, 760, 48)，28px，#d8c5a3）；右侧复古金属按钮（btn_metal_plate.png，375×88，x=1455，y=502 起步距 116）：
    1) 继续调查：无有效存档时 disabled=true，有存档时上方显示存档摘要（Rect2(1395, 456, 495, 40)），点击后 load_game() 淡出切入 Main.tscn。
    2) 开始新游戏：无存档直接 reset_all_save() 进入 Main.tscn；有存档弹出本地确认框（panel_confirm_popup.png），明确提示将彻底清除跨周目线索、推理与人物笔记，确认后 reset_all_save() 进入 Main.tscn。
    3) 操作说明：弹出本地说明卡（card_note_detail.png），展示键位与 "哇星大帅 大彤大 睦子米 制作"，支持点击返回或 Esc 关闭。
    4) 退出游戏：调用 get_tree().quit()。
- 关键防错：StartupScreen 期间 UIManager.main 为 null，禁止调用 UIManager.push_overlay() 或 UIManager.toast()；复用 UIManager.ui_theme 与无状态控件工厂挂载到本地 ModalLayer。

### 5. 入口与自动化验收
- 修改 project.godot：run/main_scene="res://scenes/main/StartupScreen.tscn"（保持 Main.tscn 纯净）。
- 在 tests/smoke_test.gd 保留原 9 组测试不动，新增 _test_startup_screen() 验证入口配置、3 张新图规格、新版作者署名、跳过至菜单、存档摘要与 reset_all_save() 彻底清档（必须使用 res://tests/.runtime/smoke_loop.json 隔离存档）。
- 依次运行导入与冒烟测试命令并确认输出 [SMOKE] ALL TESTS PASSED!（退出码 0）：
  1) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
  2) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
```
