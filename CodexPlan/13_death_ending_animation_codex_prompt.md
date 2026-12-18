# Codex 启动提示词 — 死亡结局与制作组朱砂印章动画接入

下方提示词已与 [12_death_ending_animation_integration_plan.md](./12_death_ending_animation_integration_plan.md)、[11_death_ending_storyboard_and_art_workflow.md](./11_death_ending_storyboard_and_art_workflow.md) 以及 [08_demo_c_task_pipeline_plan.md](./08_demo_c_task_pipeline_plan.md) 完全对齐，可直接复制发送给 **Codex** 执行工程落地与无头验收。

---

## 版本 A（推荐：工作区精简启动提示词）

```text
请先阅读项目根目录 AGENTS.md、CodexPlan/12_death_ending_animation_integration_plan.md 以及 CodexPlan/11_death_ending_storyboard_and_art_workflow.md 第一部分导演分镜表（同时兼容 CodexPlan/08_demo_c_task_pipeline_plan.md 与已落地的 10 号防穿模基线），严格按照 12 号方案在 Godot 4.7.2 项目中完成《十日伯劳记》4.80s / 60fps 三镜头死亡结局过场与制作组朱砂印章重砸动画接入。

核心硬约束（务必逐条核对）：
1. 资产迁移与双态优雅回退：
   - 若项目根目录存在 死亡结局/，先写入空文件 死亡结局/.gdignore（避免引擎扫描原图候选与质检图），并将 死亡结局/成品/ 下已产出的正式 PNG（death_shot1_milk_bedside.png、death_shot2_wood_desk_bg.png、death_archive_sheet.png、studio_death_seal_stamp.png、stamp_press_body.png）复制到 assets/ui/death_ending/（不复制 .import，不修改或删除 死亡结局/ 与 开场/ 内任何源文件）；
   - 运行时对每张资产均使用 ResourceLoader.exists() 检测：已导入时加载高精正式 PNG，未导入时自动启用 12 号方案第 4.3 节的程序化/内置资源优雅回退，确保美术导入前后均 100% 零报错运行。
2. 数据配置与 GL Compatibility 着色器：
   - 在 data/config.json 新增顶层 "death_ending" 配置块（集中配置 4.80s 时间轴节点、坐标、5 帧震屏表、按钮文案与 DEMO_DEATH_6_TASKS / LOOP_SLEEP_UNSOLVED / LOOP_MURDERED_EXPOSED 三种变体文案，署名严格为「哇星大帅 大彤大 睦子米 制作」）；
   - 向后兼容扩展 shaders/clue_blood_stage.gdshader（新增默认值为 1.0 的 uniform float blood_intensity，不改变既有线索卡渲染）；
   - 新建 shaders/eyelid_vignette.gdshader（纯 UV 椭圆软边闭合暗角，兼容 GL Compatibility 与 --headless）。
3. LoopEndOverlay 双模分流与可拖拽确定性时间轴（set_timeline_time）：
   - 保留根节点名 LoopEndOverlay 及 is_mandatory() -> true（确保既有第 9 组 UI 测试断言 100% 兼容）；
   - 当 result["success"] == true 时保留原有「周目成功」结算卡片；
   - 当 not result["success"] 时构建 DeathSequenceRoot 并实现 9 阶段确定性时间轴 set_timeline_time(t: float)：
     * 0.00-0.25s PREROLL（世界模糊压暗入暖黑）
     * 0.25-1.95s 镜头 1（床头甜牛奶微推 + 思源宋体低语 + MilkGhostLayer 正弦重影 + EyelidVignette 二次沉重眨眼闭黑）
     * 1.95-3.15s 镜头 2（做旧木桌 + 毛边档案残页落定 Rect2(400,130,1120,760) + blood_stage=1 干血渐渗 + 左侧两拍笔录显影且避开右下 360×360 盖章空白区 + 0.20s 静默蓄力）
     * 3.15-4.05s 镜头 3（StampPressBody Quint-In 极速重砸 (1215, 650) -> 3.27s 触纸 0.96 压实 + ArchiveDeskContainer 硬切 5 帧衰减震屏 + StudioSealSlot 在中心 (1215, 650) 旋转 -7.2° 零延迟烙印朱砂大印并单次触发 death_seal_stamped / demo_death_seal_stamped 信号 -> 3 帧粘滞停顿后右上拔章淡出）
     * 4.05-4.80s 结算交互（档案下方浮现 RestartDemoButton「翻回七月一日」Rect2(620,922,320,86) 与 ReturnTitleButton「返回标题」Rect2(980,922,320,86)）；
   - 支持 skip_guard_sec (0.22s) 之后点击左键 / Space / Enter / Esc 调用 skip_to_stamped() 瞬时定格至 t=4.80s 已盖章态（绝不漏发印章与信号）。
4. UIManager 接口统一与既有基线保护：
   - 在 UIManager.gd 新增 death_seal_stamped / demo_death_seal_stamped 信号、show_death_ending(payload) 及兼容 08 方案的 show_demo_death_sequence(skip_transition)；
   - 严禁破坏 DialogueOverlay.gd 单字 "无" 硬约束、严禁回退已实装的防穿模代码、严禁触碰玩家 user://save_loop.json。
5. 自动化验收扩展（tests/smoke_test.gd）：
   - 保持 res://tests/.runtime/smoke_loop.json 隔离存档与既有全部测试组通过，在末尾新增 _test_death_ending_animation()，通过 set_timeline_time(t) 逐阶段验证二次眨眼曲线、干血渐渗、(1215, 650) -7.2° 盖章坐标、5 帧震屏、单次信号、快进定格、三种变体切换及胜利分支回归（注意 -s 脚本中使用内置节点类型与 .call/.get）。

实施完成后，依次执行以下两条命令并确认退出码均为 0：
1) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
2) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"

最终回复请列出修改/新增文件清单、正式美术导入状态、九阶段时间轴断言核验结果以及 [SMOKE] ALL TESTS PASSED! 输出。
```

---

## 版本 B（独立完整提示词：适合在 08 Demo 管线与 11 美术工作流均跑完后一键收口合流）

```text
请先完整阅读 AGENTS.md、CodexPlan/08_demo_c_task_pipeline_plan.md、CodexPlan/11_death_ending_storyboard_and_art_workflow.md 与 CodexPlan/12_death_ending_animation_integration_plan.md，严格按照 12 号方案完成《十日伯劳记》死亡结局三镜头动画与制作组朱砂印章（哇星大帅 大彤大 睦子米 制作）的最终工程合流与无头验收：

1. 创建 死亡结局/.gdignore（若 死亡结局/ 存在），将 死亡结局/成品/*.png 全部 5 张正式成品复制至 assets/ui/death_ending/（不复制 .import，不改动源目录），同时保留 ResourceLoader.exists() 缺失回退能力。
2. 更新 data/config.json 新增 "death_ending" 配置块，向后兼容扩展 shaders/clue_blood_stage.gdshader（blood_intensity），新建 shaders/eyelid_vignette.gdshader。
3. 升级 scripts/ui/LoopEndOverlay.gd 与 scripts/autoload/UIManager.gd：
   - 统一由 LoopEndOverlay 承载 4.80s 九阶段确定性时间轴 set_timeline_time(t)（含 Pre-Roll、镜头 1 甜牛奶重影与双次眨眼、镜头 2 木桌毛边档案与干血渐渗、镜头 3 红木章 Quint-In 重砸 (1215, 650) + 5 帧衰减震屏 + -7.2° 朱砂印章定格 + 拔章 + 底部「翻回七月一日 / 返回标题」双按钮）；
   - 将 UIManager.show_demo_death_sequence(skip_transition) 与 show_settlement() 的失败分支统一路由至这套完整三镜头演出，保留周目成功（result["success"] == true）分支不变。
4. 在 tests/smoke_test.gd（严格隔离于 res://tests/.runtime/smoke_loop.json）末尾新增 _test_death_ending_animation()，验证正式资产尺寸与透明通道（若已导入）、九阶段逐点采样几何/着色器状态、快进跳过定格、三种死亡变体与胜利结算回归，确保既有全部测试与新增测试一次性全绿通过。

依次运行：
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"

确认退出码 0 并输出 [SMOKE] ALL TESTS PASSED! 与断言总数。
```
