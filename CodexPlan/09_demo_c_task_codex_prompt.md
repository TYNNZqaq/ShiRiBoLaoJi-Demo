# Codex 启动提示词 — Demo 体验管线（6 个 C 类任务闭环 + 强制死亡盖章结局 + 全场景 NPC 精细站位）

下方提示词已与 [08_demo_c_task_pipeline_plan.md](./08_demo_c_task_pipeline_plan.md)、已实装生效的防穿模基线 [10_player_npc_clipping_fix_plan.md](./10_player_npc_clipping_fix_plan.md) 以及死亡结局美术工作流 [11_death_ending_storyboard_and_art_workflow.md](./11_death_ending_storyboard_and_art_workflow.md) 完全对齐，可直接复制发送给 **Codex** 执行工程落地与无头验收。

---

## 版本 A（推荐：工作区精简启动提示词）

```text
请先阅读项目根目录 AGENTS.md 以及 CodexPlan/08_demo_c_task_pipeline_plan.md（同时参考 CodexPlan/10_player_npc_clipping_fix_plan.md 已落地的防穿模契约与 CodexPlan/11_death_ending_storyboard_and_art_workflow.md 的死亡结局资产契约），严格按照 08 方案在 Godot 4.7.2 项目中落地《十日伯劳记》可一键取缔的 C 类任务 Demo 体验管线与全场景 NPC 精细站位。

核心硬约束（务必逐条核对）：
1. 保护已落地的防穿模基线与原型红线：
   - 严禁覆盖或回退已实装的防穿模代码（PlayerZhiyong 脚底胶囊与 get_approach_position() / get_foot_y()、NpcAnchor 的 FootBlocker StaticBody2D 层 1 与 Area2D 层 2 分离及 get_standoff_position()、WorldSceneBase 的 get_foot_y() Z-Sort / group_half_width_px=140 / _ensure_player_clear_of_npcs()、project.godot 物理层命名）；
   - DialogueOverlay.gd 的正文 BodyLabel.text 必须严格保持单字 "无"；
   - 严禁修改任何原始美术目录（角色驻场/、角色基础形象/、美术/、开场/、智勇Sprite_Sheet/）及玩家 user:// 存档。
2. 数据表与可一键取缔的 demo_mode 开关：
   - data/config.json：economy.tape_target_price 升至 50.0（同步更新 data/items.json 中磁带传单/播放器描述的 50.00 元）；新增顶层 "demo_mode" 配置块（enabled: true, c_task_target_count: 6, initial_accepted_count: 3, max_daily_swaps: 6, max_unfinished_swaps: 6, unlock_broad_c_pool: true, suppress_forced_events: true, bypass_hospital_and_home_gates: true，以及对接 res://assets/ui/death_ending/ 的 death_transition 与 death_overlay 配置）；
   - data/tasks_c.json：保留正式版 open_windows 不变，升级全部 C-01~C-14 为 1.30~3.50 元高薪梯度，将 C-04 scene_id 改为 "S12"（ZhangRepairShop）、C-08 scene_id 改为 "S11"（StairwellB），并补充 demo_open_windows（D1~D10 全时段 1~7 开放）。
3. 全场景 NPC 像素级站位与朝向校准：
   - 按 08 方案第 4.2 节完整更新 data/config.json 的 scene_npcs（positions、facings、fallback_slots、placement 含 group_half_width_px: 140、ambient_residents），并让 WorldSceneBase.gd 读取 scene_npcs.facings[world_kind][npc_id]；
   - 确保全部 9 个物理场景 NPC 避开混凝土墙柱、门洞、石砌花坛、自行车架、乒乓球台与楼梯水管带，距一切门洞/交互热区 >= 130 px，同屏间距满足单人 >= 150 px、双人合图 >= 215 px。
4. 6 个 C 类任务闭环与强制死亡盖章结算：
   - 改造 GameConfig.gd（含 set_demo_mode_override / clear_demo_mode_override / is_demo_mode）、TimeSystem.gd（静默强制事件与 mark_demo_settlement_reached）、NpcManager.gd（Demo 畅通进门）、LoopSaveManager.gd（识别 demo_death_settled）、TaskManager.gd（demo_completed_c_tasks_count 持久化、宽池与优选首推任务、完成第 6 个 C 类任务触发 demo_death_triggered）、MainHUD.gd（右上角显示「零工体验：X / 6」）、TaskBookPanel.gd（支持点击已选当前任务取消替换模式 + 动态显示替换上限）；
   - 在 Main.gd、UIManager.gd、LoopEndOverlay.gd 实现无模态冲突的入夜甜牛奶宿命过场（DemoDeathTransitionOverlay，不可 Esc 取消，支持点击加速）与死亡档案盖章结算（挂载 clue_blood_stage=1，右下角 StudioSealSlot 优先加载 res://assets/ui/death_ending/studio_death_seal_stamp.png，未导入时优雅回退 author_emblem.png +「哇星大帅 大彤大 睦子米 制作」朱砂印记，带 -7.2° 下压打击与微震屏，提供「翻回七月一日」与「返回标题」双按钮）。
5. 双轨自动化测试（tests/smoke_test.gd）：
   - 严格使用 res://tests/.runtime/smoke_loop.json 隔离存档；
   - 先通过 set_demo_mode_override(false) 完整跑通原有第 1~12 组全部正式测试（含 _test_player_npc_anti_clipping，仅将 3 处旧 25.0/1.5 字面量改为动态读取配置），再调用 clear_demo_mode_override() 新增第 13 组 _test_demo_c_task_pipeline()，全链路验证 9 场景 NPC 几何不变量、连续 6 个 C 类任务跨过 D1_5 不被打断、强制死亡过场与盖章结算、重启周目保留线索以及 set_demo_mode_override(false) 一键取缔回归。
   - 注意：-s 脚本先于 Autoload 编译，tests/smoke_test.gd 内新增节点引用请使用 Node/Node2D/Control/Area2D 等内置类型并通过 .call(...) / .get(...) 访问新增方法与属性。

实施完成后，必须执行以下无头验收命令并确认退出码为 0：
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"

最终回复请列出修改文件清单、9 场景 NPC 站位几何校验结果，以及无头测试的实际断言通过数与 [SMOKE] ALL TESTS PASSED! 输出。
```

---

## 版本 B（独立完整提示词：含一键取缔核查与跨模块挂接清单）

```text
你正在《十日伯劳记》（TenDayShrike，Godot 4.7.2，GL Compatibility，基准视口 1920×1080，场景底图 3024×1296）工作区执行开发任务。请先完整阅读：
1) AGENTS.md
2) CodexPlan/08_demo_c_task_pipeline_plan.md
3) CodexPlan/10_player_npc_clipping_fix_plan.md（注意：该防穿模方案及 tests/smoke_test.gd 第 12 组 _test_player_npc_anti_clipping 已在当前代码中落地生效，请勿回退）
4) CodexPlan/11_death_ending_storyboard_and_art_workflow.md（仅核对 res://assets/ui/death_ending/ 运行时资产路径与 -7.2° 制作组朱砂印章契约，本次不要生成美术图片）

请严格按 CodexPlan/08_demo_c_task_pipeline_plan.md 逐节执行以下工作：
- 第 3 节：升级 data/config.json（tape_target_price = 50.0 + 新增顶层 demo_mode 块）、data/items.json（50.00 元描述同步）、data/tasks_c.json（C-01~C-14 升级为 1.30~3.50 元高薪，C-04 迁至 S12 ZhangRepairShop，C-08 迁至 S11 StairwellB，保留正式 open_windows 并新增 demo_open_windows）。
- 第 4 节：按 3024×1296 实景底图安全走廊更新 data/config.json 的 scene_npcs（positions、facings、fallback_slots、placement、ambient_residents），并在 WorldSceneBase.gd 中接入 scene_npcs.facings 与 Demo 模式下张师傅常驻 S12。
- 第 5 节：完成 GameConfig.gd、TimeSystem.gd、NpcManager.gd、LoopSaveManager.gd、TaskManager.gd、MainHUD.gd、TaskBookPanel.gd、Main.gd、UIManager.gd、LoopEndOverlay.gd 的 Demo 状态机与 6 任务强制死亡盖章结算改造；所有 res://assets/ui/death_ending/*.png 均通过 ResourceLoader.exists() 检测并配备优雅回退（item_milk_cup.png / card_note_detail.png / author_emblem.png +「哇星大帅 大彤大 睦子米 制作」朱砂印章组件），确保在正式死亡结局美术导入前后均能零报错运行。
- 第 6 & 7 节：在 tests/smoke_test.gd（严格隔离于 res://tests/.runtime/smoke_loop.json）中，先以 GameConfig.set_demo_mode_override(false) 无损运行原有第 1~12 组测试，再以 clear_demo_mode_override() 运行新增的第 13 组 _test_demo_c_task_pipeline()，完整覆盖 9 场景 NPC 站位不变量、6 个 C 类任务连续完成触发强制死亡与制作组盖章动画、重新开始保留线索、以及开关取缔回归。

完成后运行：
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"

确保 0 报错、[SMOKE] ALL TESTS PASSED!，并汇报修改文件与断言总数。
```
