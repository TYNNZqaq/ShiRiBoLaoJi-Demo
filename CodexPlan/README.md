# CodexPlan — 《十日伯劳记》Codex 工程执行与美术工作流资料包

本目录存放用于交给 **Codex** 或 **AI 美术生产工作流** 直接落地的工程执行方案、一键启动提示词与技术规范。

---

## 目录文件说明

| 文件 | 用途 | 适用方式 |
| :--- | :--- | :--- |
| [01_startup_execution_plan.md](./01_startup_execution_plan.md) | 完整工程实施规范（资产迁移、配置表、存档接口、节点结构、视差坐标、时序动效、测试断言与避坑清单） | Codex 在工作区内直接按步骤读取并执行 |
| [02_codex_prompt.md](./02_codex_prompt.md) | 可直接复制发送给 Codex 的提示词（含**工作区短版**与**独立完整版**两个版本） | 复制任一版本粘贴至 Codex 对话框即可启动落地 |
| [03_shrike_dynamic_art_workflow.md](./03_shrike_dynamic_art_workflow.md) | 动态伯劳启动过场（飞入→停杆→夜坠→昼题鸟尸）的 **GPT-6.1 + Seedream 5.0 Pro** 美术生产工作流与一键启动指令 | 复制文首启动指令或随文档提交至美术工作流执行生产与验收 |
| [04_dynamic_shrike_execution_plan.md](./04_dynamic_shrike_execution_plan.md) | 动态伯劳启动过场 + 标题缩小微调的完整 **Codex 工程开发方案**（精确枢轴、五阶段状态机、坐标与测试更新） | 供 Codex 读取并落地实现 |
| [05_dynamic_shrike_codex_prompt.md](./05_dynamic_shrike_codex_prompt.md) | 对应 `04` 方案的 **Codex 一键启动提示词** | 直接复制粘贴发送给 Codex 执行落地 |
| [06_death_ending_optimization_prompt.md](./06_death_ending_optimization_prompt.md) | 结局牛奶与晕死过场优化（`4.80s → 7.05s` 拉长晕眩与闭眼表现）的 **Codex 启动提示词** | 直接复制粘贴发送给 Codex 执行修改与测试 |
| [06_character_integration_plan.md](./06_character_integration_plan.md) | 角色立绘包（`角色驻场/角色idle/`）接入、世界身高比例校准、常驻/任务站位调度与受损半身立绘/头像修复的 **Codex 工程执行方案** | 供 Codex 读取并落地实现 |
| [07_character_integration_codex_prompt.md](./07_character_integration_codex_prompt.md) | 对应 `06` 方案的 **Codex 一键启动提示词**（含 PowerShell/.NET 预处理要求与验收命令） | 直接复制粘贴发送给 Codex 执行落地 |
| [08_demo_c_task_pipeline_plan.md](./08_demo_c_task_pipeline_plan.md) | **Demo 体验管线（6 个 C 类任务闭环 + 强制死亡盖章结局 + 全 9 场景 NPC 像素级站位）**完整 **Codex 工程执行方案**（含 50 元高薪基准与后期一键取缔开关） | 供 Codex 读取并落地实现 |
| [09_demo_c_task_codex_prompt.md](./09_demo_c_task_codex_prompt.md) | 对应 `08` 方案的 **Codex 一键启动提示词**（含工作区精简版与独立完整版 + 无头双轨验收命令） | 直接复制粘贴发送给 Codex 执行落地 |
| [10_player_npc_clipping_fix_plan.md](./10_player_npc_clipping_fix_plan.md) | **主角与 NPC 穿模问题根因诊断与完整修复方案**（脚底 `StaticBody2D` 物理阻挡与拾取分离、身侧站定交互、三线合一 Z-Sort、防卡死推离；**已实装并通过 1714 条无头断言验收**） | 已由主控 Agent 直接实装落地，供后续开发作为防穿模几何基线参考 |
| [11_death_ending_storyboard_and_art_workflow.md](./11_death_ending_storyboard_and_art_workflow.md) | **死亡结局过场动画（甜牛奶入夜 → 物证死亡档案 → 制作组朱砂大印重砸震屏）**完整导演分镜表与 **GPT-6.1 + Seedream 5.0 Pro + 纸纹吃墨 Alpha 后处理** 美术资产生产工作流 | 先审阅第一部分导演分镜，再复制第二部分启动指令执行 `死亡结局/` 美术资产生产与像素质检 |
| [12_death_ending_animation_integration_plan.md](./12_death_ending_animation_integration_plan.md) | **死亡结局与制作组朱砂印章动画接入 — Codex 工程执行方案**（`4.80s` 九阶段可拖拽时间轴 `set_timeline_time`、二次眨眼暗角 Shader、干血渐渗、`(1215, 650)` `-7.2°` 重砸 5 帧震屏、双态优雅回退与无头测试） | 供 Codex 读取并落地实现（支持在 `11` 美术产出前后任意顺序独立或合流执行） |
| [13_death_ending_animation_codex_prompt.md](./13_death_ending_animation_codex_prompt.md) | 对应 `12` 方案的 **Codex 一键启动提示词**（含工作区通用精简版与 `08 + 11` 跑完后的一键收口合流版） | 直接复制粘贴发送给 Codex 执行落地 |
| [14_demo_npc_dialogue_plan.md](./14_demo_npc_dialogue_plan.md) | **Demo 暂替 NPC 对话表（`data/demo_dialogues.json`）与可一键取缔接入方案**（全 14 项 C 类零工首做/复刷线索对白 + 全 9 场景常驻/玩伴/生活交互对白 + 羊皮纸安全区多拍翻页 + 1 秒取缔回退 `"无"`） | 供 Codex 读取并落地实现（独立 JSON 表，不污染正式数据表） |
| [15_demo_npc_dialogue_codex_prompt.md](./15_demo_npc_dialogue_codex_prompt.md) | 对应 `14` 方案的 **Codex 一键启动提示词** | 直接复制粘贴发送给 Codex 执行落地 |
| [16_frontend_upgrade_art_workflow.md](./16_frontend_upgrade_art_workflow.md) | **前端整体视觉升级（Batch W1 世界层 32 件 + Batch U1 手账叠层与 HUD 21 件 + Batch I1 正式道具与拍立得物证插画 28 件，共 81 件新增独立图层）**的 **GPT-6.1 + Seedream 5.0 Pro** 美术生产工作流与 `前端升级/` 边界/像素质检规范（严守原底图 SHA256 只读锁死） | 复制文首全量或单批启动指令驱动 `前端升级/` 美术资产生产、去背规范化与像素硬断言验收 |
| [17_frontend_upgrade_world_codex_plan.md](./17_frontend_upgrade_world_codex_plan.md) | **前端升级 · 世界场景层 Codex 工程执行方案**（16 张原底图零涂改；运行时动态装配分时段调色、近景视差、花坛/道口/监控叙事多状态层、斜阳灯晕/D7 分层雨与水洼倒影、角色环境受光与顶点呼吸、牛皮纸交互签、花坛坐标校准及暖黑转场铭牌，含缺失零报错回退） | 供 Codex 读取并落地实现（支持在 `16` 美术产出前后独立或与 `18` 合流执行） |
| [18_frontend_upgrade_ui_codex_plan.md](./18_frontend_upgrade_ui_codex_plan.md) | **前端升级 · UI / HUD / 物证手账层 Codex 工程执行方案**（既有 UI PNG 零改动；`ui_skin_v2` 皮肤开关、手账上层活页衬纸/软木垫板/折页地图、`PageTurnGhostLayer` 单帧切页、HUD 手撕日历 7 时段打孔格与飘字、9 点悬垂红线、人物本赠礼 `GiftScroll` 越界修复、5 枚 `gl_compatibility` 纯 2D Shader 与胜利分支归档盖章） | 供 Codex 读取并落地实现（与 `17` 文件所有权完全正交，支持独立或合流执行） |
| [19_frontend_upgrade_codex_prompt.md](./19_frontend_upgrade_codex_prompt.md) | 对应 `17 + 18`（衔接 `16`）的 **前端整体升级 Codex 一键启动提示词**（含美术未就绪先行落地的**版本 A 精简版**与 `前端升级/成品/` 就绪后一键迁移收口的**版本 B 合流版**） | 直接复制任一版本粘贴发送给 Codex 执行工程落地与无头验收 |
| [20_frontend_upgrade_w1_only_codex_prompt.md](./20_frontend_upgrade_w1_only_codex_prompt.md) | **仅接入 Batch W1（世界场景层）的 Codex 独立启动提示词**（适配当前 W1 优先产出进度：迁移 `前端升级/成品/` 下 W1 世界层 PNG、落地 `17` 号全部光影/视差/叙事多状态/水洼雨幕/牛皮纸热区签并零触碰 `18` 号 UI 层） | 当前仅接入 W1 时直接复制发送给 Codex 执行 |
| [21_w1_visual_proportion_alignment_fix_plan.md](./21_w1_visual_proportion_alignment_fix_plan.md) | **Batch W1 视觉比例、接地与透视穿帮修复方案**（解决道口封条巨物化悬浮、花坛三态悬空与假砖盒透视冲突、监控柜台落地、热区防挡主角头部与图标重叠，附一键 Codex 修复提示词） | 复制文末提示词发送给 Codex 执行修复与无头几何回归验收 |
| [22_frontend_upgrade_u1_i1_codex_prompt.md](./22_frontend_upgrade_u1_i1_codex_prompt.md) | **接入 Batch U1 + I1（UI / HUD / 物证手账层）的 Codex 独立启动提示词**（迁移 `前端升级/成品/` 已产出的 21 项 U1 与 25 项 I1 正式资产、增量合入 `atlas_manifest_patch.json`、精修日历铁夹/文具盒/软木标题/胜利磁带防压字排版，并保留缺件回退） | 接入 U1 + I1 时直接复制发送给 Codex 执行 |

---

## 已对齐的核心基线

- **游戏名称**：`十日伯劳记`（仅展示主标题，不附加英文或副标题）
- **新版作者署名**：`哇星大帅 大彤大 睦子米 制作`（不附加呈献语或副标题）
- **开场风格**：老厂家属院街景缓推 + 瞬间冷夜闪回 + 伯劳前景视差层
- **「开始新游戏」规则**：已有存档时二次确认，确认后彻底清除全部跨周目线索、推理配方、人物笔记与轮回计数，从第 1 周目 `D1_1` 全新开始
- **成品美术来源**（已由 `开场/质检/pixel-checks.json` 校验通过）：
  - `开场/成品/title_shiri_logo.png`（`1280×360`，RGBA 透明 PNG）
  - `开场/成品/author_emblem.png`（`512×512`，RGBA 透明 PNG）
  - `开场/成品/title_foreground_shrike.png`（`3024×1296`，RGBA 透明 PNG）
- **前端整体升级铁律**（`16`–`19` 共同遵循）：
  - **原底图与既有资产 100% SHA256 只读锁死**：16 张 `assets/scenes/*_{day,night}.png`（`3024×1296`）及既有 `assets/ui/**`、`assets/characters/**` 严禁修复涂改或同名覆盖（由 `前端升级/工作流/capture_boundary.py` 与 `basemap_sha256_lock.json` 双重校验），仅通过新增独立叠加图层与全新路径资产接入，并保留 `ResourceLoader.exists()` 双态优雅回退与 `ui_skin_v2.enabled` 一键回退开关。

---

## 推荐启动方式

1. **落地 C 类任务 Demo 体验管线（Codex 执行）**：
   - 在项目根目录 `c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo` 下启动 Codex；
   - 打开 [09_demo_c_task_codex_prompt.md](./09_demo_c_task_codex_prompt.md)，复制 **版本 A（工作区精简启动提示词）** 发送给 Codex，自动按 [08_demo_c_task_pipeline_plan.md](./08_demo_c_task_pipeline_plan.md) 完成配置、全场景 NPC 精细站位、6 任务强制死亡盖章结算与 `tests/smoke_test.gd` 双轨无头验收。
2. **生产死亡结局与制作组朱砂印章美术资产**：
   - 审阅 [11_death_ending_storyboard_and_art_workflow.md](./11_death_ending_storyboard_and_art_workflow.md) 第一部分三镜头分镜；
   - 复制该文档第二部分「工作流一键启动指令」驱动美术生产工作流，在 `死亡结局/成品/` 产出 5 张正式 PNG 并通过像素质检。
3. **接入 `4.80s` 三镜头死亡结局与盖章震屏动画（Codex 执行）**：
   - 打开 [13_death_ending_animation_codex_prompt.md](./13_death_ending_animation_codex_prompt.md)，复制 **版本 A**（或当 `08` 与 `11` 均已完成时复制 **版本 B 一键收口合流版**）发送给 Codex，自动按 [12_death_ending_animation_integration_plan.md](./12_death_ending_animation_integration_plan.md) 完成资产迁移导入、九阶段时间轴演出接入与 `tests/smoke_test.gd` 无头验收。
4. **接入 Demo 版暂替 NPC 对话（Codex 执行，后期一键取缔）**：
   - 打开 [15_demo_npc_dialogue_codex_prompt.md](./15_demo_npc_dialogue_codex_prompt.md)，复制启动提示词发送给 Codex，按 [14_demo_npc_dialogue_plan.md](./14_demo_npc_dialogue_plan.md) 落地独立 `data/demo_dialogues.json` 与羊皮纸安全区多拍翻页（后期关闭 `demo_mode.use_temp_dialogues` 或删除该 JSON 即可无损取缔）。
5. **生产前端整体升级新增独立图层美术资产（Batch W1 / U1 / I1 分批或全量生产）**：
   - 打开 [16_frontend_upgrade_art_workflow.md](./16_frontend_upgrade_art_workflow.md)，复制第 1 节「工作流一键启动指令」（全量三批串行或指定单批 `Batch W1 / U1 / I1`）驱动美术工作流在 `前端升级/` 产出 81 件新增独立图层 PNG，并通过 `capture_boundary.py --verify`（底图 SHA256 零变动）与 `verify_frontend_assets.py` 像素质检。
6. **落地前端整体视觉升级 · 支持仅先接入 Batch W1 世界层或全量合流（Codex 执行）**：
   - **仅先接入 Batch W1（已完成基础接入时看修复方案）**：打开 [20_frontend_upgrade_w1_only_codex_prompt.md](./20_frontend_upgrade_w1_only_codex_prompt.md) 或 [21_w1_visual_proportion_alignment_fix_plan.md](./21_w1_visual_proportion_alignment_fix_plan.md) 复制提示词发送给 Codex；
   - **接入后续 Batch U1 + I1（UI / HUD / 物证手账层）**：打开 [22_frontend_upgrade_u1_i1_codex_prompt.md](./22_frontend_upgrade_u1_i1_codex_prompt.md)，直接复制启动提示词发送给 Codex，完成 `ui/overlays`、`ui5`、14 件正式道具与拍立得/物证插画迁移合流、实机防压字精修及全量回归验收；
   - **全量接入（世界层 + UI 手账层）**：打开 [19_frontend_upgrade_codex_prompt.md](./19_frontend_upgrade_codex_prompt.md)，按需复制 **版本 A（不等美术先行落地）** 或 **版本 B（全量成品合流版）** 发送给 Codex。
