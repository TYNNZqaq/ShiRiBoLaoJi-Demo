# Codex 启动提示词 — 动态伯劳启动过场工程接入

下方提示词已与 [04_dynamic_shrike_execution_plan.md](./04_dynamic_shrike_execution_plan.md) 完全对齐，可直接复制发送给 **Codex** 执行工程落地与验收。

---

## 直接复制发送给 Codex 的启动提示词

```text
请先阅读项目根目录 AGENTS.md、CodexPlan/04_dynamic_shrike_execution_plan.md 以及参考校准文件 开场/工作流/动态伯劳/scene-calibration.json，然后严格按方案在 Godot 4.7 项目中完成《十日伯劳记》动态伯劳启动过场的接入与标题大小微调。

核心要求与约束（务必逐条执行）：
1. 资产迁移（严禁改动或删除 开场/ 目录下任何文件，不复制 .import）：
   - 将 开场/成品/title_foreground_poles.png（3024×1296）、shrike_anim_sheet.png（2048×768）、shrike_corpse.png（256×192）复制到 assets/ui/startup/，保留该目录已有的 title_shiri_logo.png 与 author_emblem.png。
2. 更新 data/config.json：
   - 按 CodexPlan/04_dynamic_shrike_execution_plan.md 第 3 节更新 startup 配置段（保留现有 menu、reset_confirm_*、controls_* 文案与新版署名 "哇星大帅 大彤大 睦子米 制作"，所有阶段时长与视差坐标数据化）。
3. 更新 scenes/main/StartupScreen.tscn 与 scripts/main/StartupScreen.gd：
   - 标题略微缩小：TitleLogo 设为 Rect2(72, 108, 1024, 288)，RedThreadLine 为 (96, 414) → (940, 414)，TitleFallback 同步改为 Rect2(72, 108, 1024, 288)、字号 76；
   - 前景层改用 title_foreground_poles.png（2520×1080），新增 ShrikeSprite（AnimatedSprite2D，从 shrike_anim_sheet.png 按 8×3 每格 256×256 切出 fly_loop/land_perch/death_fall 各 6 帧，scale = Vector2(5.0/6.0, 5.0/6.0)，严格按每帧枢轴与 fg_pan 换算坐标确保落爪 0px 踩线）；
   - 新增 ShrikeCorpse（TextureRect，使用 shrike_corpse.png，size 141×106）作为 DayStreet 的子节点，挂载于 DayStreet 本地位置 Vector2(1730, 990)（对应定格 bg_pan=534 下的屏幕 (1196, 990)），确保再次天亮后尸体完全静止贴地不滑移；
   - 状态机改为 WARM_BLACK → AUTHOR → FLY_PERCH（昼景右飞入停电线，无标题）→ NIGHT_FALL（转黑夜僵直松爪重力坠落并黑场转破晓）→ DAWN_TITLE（再次天亮、地面静止尸体显现、标题与红线浮现）→ MENU（菜单淡入、定格待机）；保留任意点击或 Space/Enter/Esc 跳过至最终定格态，禁止在 StartupScreen 中调用 UIManager.push_overlay() 或 UIManager.toast()。
4. 更新 tests/smoke_test.gd 的 _test_startup_screen()（保留原第 1–9 组测试完全不动）：
   - 校验 3 个新资产导入尺寸与透明通道、TitleLogo 尺寸 (1024×288)、ShrikeSprite 3 组动画帧数、完整阶段演进及进入 MENU 后地面尸体静止不动、跳过与清档隔离测试。

完成后必须依次执行以下两条命令验证（使用项目旁边的 Godot 4.7.2 控制台版）：
1) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
2) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"

最终回复请列出修改与新增文件清单、两条命令的实际输出与 [SMOKE] 断言结果。
```
