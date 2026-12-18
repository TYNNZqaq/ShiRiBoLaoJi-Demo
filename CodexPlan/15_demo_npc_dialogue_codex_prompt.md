# Codex 启动提示词 — Demo 暂替 NPC 对话表与可一键取缔接入

下方提示词已与 [14_demo_npc_dialogue_plan.md](./14_demo_npc_dialogue_plan.md)、[08_demo_c_task_pipeline_plan.md](./08_demo_c_task_pipeline_plan.md) 及 [12_death_ending_animation_integration_plan.md](./12_death_ending_animation_integration_plan.md) 完全对齐，可直接复制发送给 **Codex** 执行落地与无头验收。

---

## 直接复制发送给 Codex 的启动提示词

```text
请先阅读项目根目录 AGENTS.md 以及 CodexPlan/14_demo_npc_dialogue_plan.md，严格按照 14 号方案在 Godot 4.7.2 项目中完成《十日伯劳记》Demo 版暂替 NPC 对话表（data/demo_dialogues.json）与 DialogueOverlay 可一键取缔接入。

核心硬约束（务必逐条核对）：
1. 物理隔离不污染正式数据表：
   - 严禁改写 data/tasks_c.json、data/events_d1_d4.json 中原有的 "dialogue_text": "无" 字段，保持 data/config.json 中 "dialogue_hard_constraint": {"fixed_body_text": "无"} 原封不动；
   - 按 14 号方案第 2 节完整新建 data/demo_dialogues.json（覆盖全部 C-01~C-14 首做 2 拍线索台词与次日复刷台词、全 9 场景常驻/玩伴/询问 NPC 台词、吃饭/睡觉/监控/买磁带机/医院探望及可选热点事件台词，每拍严格 <= 56 字以防溢出撕边羊皮纸对话框）；
   - 在 data/config.json 的 "demo_mode" 块下新增 "use_temp_dialogues": true 与 "temp_dialogues_table": "demo_dialogues"。
2. 双模排版、多拍翻页与自动化测试 confirm() 直通兼容：
   - 在 scripts/autoload/GameConfig.gd 中加载 demo_dialogues，新增 is_demo_dialogue_enabled() 与 resolve_demo_dialogue_pages(speaker_id, payload, is_repeat_task)；
   - 在 scripts/ui/DialogueOverlay.gd 中按 GameConfig.is_demo_dialogue_enabled() 双模分流：
     * 为 false（正式模式 / 取缔后）时：100% 保持原有 Rect2(510, 854, 880, 100)、36px 居中单字 "无"；
     * 为 true（Demo 模式）时：将 BodyLabel 定位于 dialogue_panel_full.png 撕边羊皮纸安全区 Rect2(556, 876, 780, 78)、24px 深褐墨水色 Color("322820") 左上对齐自动换行，玩家左键或 Enter/Space 调用 advance_or_confirm() 逐拍翻页（ConfirmHint 显示 "点击 / Enter 继续 (1/2)" -> 末拍显示 "点击 / Enter 确认"），同时保持公开方法 confirm() 一步直接结算兼容既有自动化测试脚本。
3. 保护既有基线与存档隔离：
   - 严禁回退已实装的防穿模代码、08 号 Demo 管线及 12 号死亡结局动画逻辑；
   - tests/smoke_test.gd 严格使用 res://tests/.runtime/smoke_loop.json 隔离存档，严禁触碰 user://save_loop.json；
   - 在 set_demo_mode_override(false) 下保持原有正式测试（含第 9 组 BodyLabel.text == "无"）100% 通过；若已有 _test_demo_c_task_pipeline() 中对 Demo 态 BodyLabel.text == "无" 的旧断言则同步更新为非 "无" 校验，并新增 _test_demo_npc_dialogues() 全量验证 14 项 C 类任务首做/复刷、全场景常驻 NPC 覆盖、单拍字数 <= 56、advance_or_confirm() 多拍翻页结算及 set_demo_mode_override(false) 一键取缔回退（注意 -s 脚本中使用内置节点类型与 .call/.get）。

实施完成后，必须执行以下无头验收命令并确认退出码为 0：
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"

最终回复请列出新增/修改文件清单、台词覆盖与字数防溢出校验结果，以及无头测试的实际断言通过数与 [SMOKE] ALL TESTS PASSED! 输出。
```
