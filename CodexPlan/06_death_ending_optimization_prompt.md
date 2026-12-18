# Codex 启动提示词 — 结局牛奶与晕死过场优化

本文件为已确认的「结局牛奶与晕死过场拉长（`4.80s → 7.05s`）」改造方案的 **Codex 执行提示词**。

---

## 直接复制发送给 Codex 的启动提示词

```text
请先阅读项目根目录 AGENTS.md、data/config.json（demo.death_transition 与 death_ending 段）、scripts/ui/LoopEndOverlay.gd、scripts/ui/DemoDeathTransitionOverlay.gd 以及 tests/smoke_test.gd（死亡结局专项部分），然后对结局牛奶与晕死过场进行节奏拉长与眩晕表现力优化。

核心修改要求（务必逐条执行，不要新增美术资产）：

1. 修改 data/config.json：
   - 调整 death_ending.timeline，保留 PREROLL (0.25s) 及 SHOT2/SHOT3 全部相对拍点不变，将牛奶入场与晕死阶段从 1.70s 拉长至 3.95s（总时长 4.80s → 7.05s，后半段统一顺延 +2.25s）：
     * preroll_end_sec: 0.25
     * shot1_fade_in_end_sec: 1.35
     * blink1_close_sec: 1.85
     * blink1_reopen_sec: 2.25
     * blink2_shut_sec: 3.55
     * shot1_end_sec: 4.20
     * shot2_drop_end_sec: 4.60
     * shot2_body_start_sec: 4.80
     * shot2_header_end_sec: 4.83
     * shot2_text_end_sec: 5.10
     * shot2_silence_start_sec: 5.20
     * shot2_blood_end_sec: 5.30
     * shot2_silence_end_sec: 5.40
     * stamp_impact_sec: 5.52
     * stamp_hold_end_sec: 5.60
     * stamp_stick_end_sec: 5.65
     * stamp_lift_end_sec: 5.87
     * buttons_fade_start_sec: 6.30
     * buttons_fade_end_sec: 6.90
     * total_duration_sec: 7.05
   - 调整 death_ending.motion 参数，强化沉重晕眩感（不新增硬编码）：
     * milk_zoom_in: 1.020
     * milk_zoom_final: 1.055
     * blink_half_openness: 0.42
     * blink_reopen_openness: 0.64
     * ghost_duration_sec: 2.20
     * ghost_alpha: 0.46
     * ghost_offset: [28, 12]
     * ghost_frequency: [2.8, 1.9]
     * 新增 drowsy_tilt_deg: 1.2（及 drowsy_tilt_freq: 2.2）
   - 同步调整 demo.death_transition（备用过渡层）：
     * night_milk_fade_sec: 1.20
     * milk_hold_sec: 2.40

2. 修改 scripts/ui/LoopEndOverlay.gd：
   - 在 _build_milk_layer()（或 _build_death_sequence()）确保 _milk_base.pivot_offset = _viewport_size * 0.5、_ghost.pivot_offset = _viewport_size * 0.5；
   - 在 set_timeline_time(t) 顶部统一复位 _milk_base.rotation_degrees = 0.0 与 _ghost.rotation_degrees = 0.0（保证任意时刻倒拖/回退完全确定性）；
   - 在 SHOT1_DROWSY 阶段：
     * 为 _milk_base 与 _ghost 施加随时间缓慢正弦摆动、并在 blink1_reopen_sec → blink2_shut_sec 期间逐渐衰减归零的轻微眩晕倾角（基于 _motion["drowsy_tilt_deg"] 与 _motion["drowsy_tilt_freq"]）；
     * 将 _whisper.modulate.a 改为从 blink1_reopen_sec 到 blink2_shut_sec 随合眼平滑线性淡出至 0.0（不再在 blink2_shut_sec 瞬间硬切为 0）；
     * 保持 skip_guard_sec = 0.22s 与点击/Space/Enter 快进至盖章定格态逻辑不变。

3. 同步更新 tests/smoke_test.gd 的死亡结局专项（保持 289+ 时刻倒拖采样、5 帧震屏、3 帧粘滞、4 种输入与隔离存档机制不变）：
   - 将死亡结局专项中校验旧时刻（1.10、1.72、1.95、3.27、4.80）的断言更新为新配置时刻（1.85、3.55、4.20、5.52、7.05，推荐直接读取 timeline 字典键并对 total_duration_sec 断言 7.05）；
   - 补充断言验证 SHOT1_DROWSY 期间 _whisper 随合眼平滑淡出及 _milk_base.rotation_degrees 在 blink2_shut_sec 后归零且倒拖完全可逆。

完成后运行无头冒烟测试验证全部通过：
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"

最终回复请列出修改文件清单、命令实际输出与 [SMOKE] 断言结果。
```
