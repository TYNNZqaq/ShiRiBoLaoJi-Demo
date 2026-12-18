# 《十日伯劳记》Demo 体验管线（6 个 C 类任务闭环 + 强制死亡结局 + 全场景 NPC 精细站位）— Codex 工程执行方案

> **文档定位**：供 **Codex** 在项目根目录直接落地的 Godot `4.7.2` 工程执行规范。  
> **核心目标**：铺设一套**高内聚、数据驱动、可一键取缔（Feature-Flagged）、零破坏**的 **Demo 体验管线**——让玩家从 `D1_1` 进入老厂家属院即可自由顺畅地体验高薪 C 类日常零工（对齐新版 **`50.00` 元**磁带机目标与 **`1.30 ~ 3.50` 元**高薪 C 类体系），精细校准全部 **9 个物理场景（`3024×1296`）的 NPC 像素级站位与朝向**，并在累计完成 **`6` 个**（配置可调）C 类任务后自动衔接入夜温牛奶宿命转场与**强制死亡结局结算界面（含制作组印章落款动画槽位）**。  
> **合规红线**：严格遵守 [AGENTS.md](../AGENTS.md) 数据驱动、单例隔离、`DialogueOverlay.gd` 占位正文 `"无"` 硬约束及 `tests/smoke_test.gd` 隔离存档规范，并与 [10_player_npc_clipping_fix_plan.md](./10_player_npc_clipping_fix_plan.md)（防穿模契约）及 [11_death_ending_storyboard_and_art_workflow.md](./11_death_ending_storyboard_and_art_workflow.md)（死亡结局盖章动画资产契约）无缝兼容。

---

## 1. 现状盘点与痛点诊断

### 1.1 C 类任务体验链路的四处阻断点
1. **首日可玩池过窄且时段锁死**：现有 `data/tasks_c.json`（共 14 项 C 类零工 `C-01`~`C-14`）在 `D1_1` 仅开放 `C-01`、`C-10`、`C-11`（2 项当前 + 1 项备选）；`C-06`、`C-07`、`C-08`、`C-13`、`C-14` 被锁在 `D4+`，`C-09` 被锁在 `D8+`，且多数任务在 `slot 5`（玩耍格）与 `slot 6~7`（夜间）关闭，导致玩家连续做第 4~6 个 C 类任务时极易遭遇“当前时段无任务可接/可交”。
2. **强制事件打断自由打工节奏**：`D1_5`（`A_2`）与 `D4_4`（`A_9`）的 `trigger_mode = "forced"` 会由 `Main._present_forced_event()` 强制切场景弹窗，并通过 `TaskManager.has_pending_forced_event()` 锁死一切 C 类任务提交。
3. **经济数值尚未对齐最新 50 元高薪基准**：代码 `data/config.json` 仍为 `tape_target_price: 25.0`、`data/tasks_c.json` 仍为旧低薪 `0.50 ~ 2.00` 元，需同步升级至已审定的 **`50.00` 元目标基准 + `1.30 ~ 3.50` 元高薪 C 类梯度**。
4. **部分 C 类任务场景映射与室内门禁脱节**：
   - `C-04`（整理维修工具，`zhang_shifu`）原映射在室外 `S6`（`StreetResidentialB`），未利用已建成的 B 栋 6 楼室内场景 **`S12`（`ZhangRepairShop` 张师傅修理铺）**，且 `D3` 起张师傅住院会导致室内无人；
   - `C-08`（搬快递上楼，`zhou_parents`）原映射在 A 栋院子 `S0`，而周青青一家实际住在 **B 栋 3 楼**（见 `UIManager.get_stairwell_floors("B")`），调整至 **`S11`（`StairwellB` B 栋一楼楼梯口）** 既符合“搬快递上楼”的真实空间动线，又能显著分流 `StreetResidentialA` 的人流密度。

### 1.2 现有 `scene_npcs` 在 `3024×1296` 实景底图上的穿模/挡门隐患
经逐张比对 8 张 `3024×1296` 世界底图与实体几何（`NpcAnchor` 真实脚底位于 `anchor.position.y - 24.0`，双人合图 `768×768` 渲染宽达 `229 ~ 250 px`）：
- **`GulinHome`（`S5`）**：原 `gulin [2060, 1090]` 直接嵌在客厅与卧室之间的**混凝土分隔墙柱（`x = 2030..2110`）**内；
- **`XuyaHome`（`S4`）**：原 `xuya [2080, 1090]` 直接嵌在**内部分隔墙柱（`x = 1990..2090`）**内；
- **`StreetResidentialA`（`S0/S7`）**：原 `doudou [1700]`、`zhao_dazhuang [1840]` 堵在艺术底图单元门与门柱（`1650..1925`）及花坛热区 `(1680, 1060)` 旁；`zhou_qingqing [2020]`、`xuya [2280]`、`cai_ayi [2320]` 陷入石砌花坛墙体（`1925..2320`，底边前探至 `y ≈ 1120`）；
- **`StreetResidentialB`（`S6`）**：原 `wangxiufang [860]`、`zhang_shifu [1140]` 站在**铁栏自行车架（`150..1130`）**内部；`zhaojianguo [2150]`、`wanqing [2480]` 穿入**水泥乒乓球台（`1960..2520`）**；
- **`StairwellA / StairwellB`（`S10/S11`）**：原 `chen_parents [1760]`、`zhou_parents [1880]`、`wangxiufang [2200]`、`wanqing [2260]` 全部踩在**楼梯斜踏步与楼梯下生锈供水管道（`1495..2410`）**上，且陈家误放入了 A 栋楼道。

---

## 2. 保护边界与跨模块兼容契约（硬约束）

1. **严禁破坏原型硬约束**：
   - `DialogueOverlay.gd` 正文 `BodyLabel.text` 必须严格保持单字 **`"无"`**（`config.json` `dialogue_hard_constraint.fixed_body_text = "无"`），所有 Demo 氛围文案仅允许出现在 HUD、转场幕布与 `LoopEndOverlay` 结算层。
   - 严禁修改 `角色驻场/`、`角色基础形象/`、`美术/`、`开场/`、`智勇Sprite_Sheet/` 下的任何原始美术资产，严禁修改 `PlayerZhiyong` 6/8/8 帧序列帧结构。
2. **兼容已实装的防穿模基线（`10_player_npc_clipping_fix_plan.md`，已在当前仓库生效并跑通 1714 条断言）**：
   - **严禁覆盖或回退已落地的防穿模代码**：保留 `PlayerZhiyong.tscn/.gd`（脚底胶囊碰撞、`get_foot_y()`、`get_approach_position()`、0.45s 防卡死兜底）、`NpcAnchor.tscn/.gd`（`FootBlocker` `StaticBody2D` 层 1 物理阻挡与 `Area2D` 层 2 拾取分离、`get_standoff_position()`）、`WorldSceneBase.gd`（`get_foot_y()` Z-Sort、`group_half_width_px = 140`、`_ensure_player_clear_of_npcs()`）以及 `project.godot` 物理层命名；
   - `NpcAnchor` 视觉与物理脚底基准恒为 `anchor.position.y - 24.0`（`GROUND_OFFSET_Y = -24.0`）；
   - 单人 NPC 两侧预留 `>= 116 px` 可站定交互净空，双人合图（`is_group_alias: true`：`chen_parents`、`zhou_parents`、`xuya_parents`、`gulin_parents`）两侧预留 `>= 148 px` 净空；
   - 同场景同时在场的任意两名 NPC：单人之间 `|dx| >= 150 px`（或 `|dy| >= 64 px`），含双人合图时 `|dx| >= 215 px`（或 `|dy| >= 64 px`）；
   - 所有 NPC 距任何门洞/切场景/交互热区（可达交互点）的距离严格 **`>= 130 px`**，杜绝挡门或抢占 `E` 键焦点。
3. **测试双轨无损兼容**：
   - `tests/smoke_test.gd` 必须严格使用 `res://tests/.runtime/smoke_loop.json` 隔离存档，绝不污染 `user://save_loop.json`；
   - 既有第 **1 ~ 12 组**（含第 12 组 `_test_player_npc_anti_clipping()`）正式管线测试通过 `GameConfig.set_demo_mode_override(false)` 在正式规则下全量跑通（**0 删减**），随后在新增的第 **13 组** `_test_demo_c_task_pipeline()` 中切回 `GameConfig.clear_demo_mode_override()`（验证 `config.json` 默认 `demo_mode.enabled == true`）完整验收 6 任务强制死亡闭环与一键取缔开关。

---

## 3. 可一键取缔的 `demo_mode` 配置与 C 类任务经济对齐

### 3.1 `data/config.json` 修改规范

1. **`economy.tape_target_price` 对齐 50 元基准**：
   ```json
   "economy": {
     "tape_target_price": 50.0,
     "monitor_replay_cost": 0.5,
     "initial_money": 0.0
   },
   ```
   > 同步更新 `data/items.json` 中 `item_cassette_flyer` 与 `item_cassette_player` 描述文本里的 `25.00 元` 为 `50.00 元`。

2. **新增顶层 `"demo_mode"` 特性开关配置块**（集中管理全部 Demo 规则，正式版仅需改 `"enabled": false`）：
   ```json
   "demo_mode": {
     "enabled": true,
     "c_task_target_count": 6,
     "initial_accepted_count": 3,
     "max_daily_swaps": 6,
     "max_unfinished_swaps": 6,
     "unlock_broad_c_pool": true,
     "suppress_forced_events": true,
     "bypass_hospital_and_home_gates": true,
     "demo_death_ending_id": "DEMO_DEATH_6_TASKS",
     "hud_progress_format": "零工体验：%d / %d",
     "empty_todo_hint": "· 打开左下[日记本]\n  接取街坊日常零工",
     "death_transition": {
       "pre_delay_sec": 0.2,
       "night_milk_fade_sec": 0.75,
       "milk_hold_sec": 1.25,
       "milk_still_asset": "res://assets/ui/death_ending/death_shot1_milk_bedside.png",
       "milk_icon_fallback": "res://assets/placeholders/items/item_milk_cup.png",
       "milk_caption": "夜深了……把妈热好的甜牛奶喝完，就该睡了。",
       "milk_subcaption": "甜腻的困意很快漫过眼皮，日记本停在了这一页。"
     },
     "death_overlay": {
       "title": "第 壹 轮 · 甜牛奶与未醒之夜",
       "reason_label": "饮下睡前甜牛奶，在沉睡中迎来终局（Demo 体验收束）",
       "wood_desk_bg_asset": "res://assets/ui/death_ending/death_shot2_wood_desk_bg.png",
       "evidence_page_asset": "res://assets/ui/death_ending/death_archive_sheet.png",
       "summary_template": "已完成街坊零工：%d / %d 项\n本轮攒下零花钱：%.2f / %.2f 元\n已记录生活线索：%d 条\n\n那些看似寻常的跑腿零工与街坊闲言背后，\n花坛与小卖部的秘密才刚刚浮出水面……",
       "restart_button": "翻回七月一日",
       "title_button": "返回标题",
       "studio_seal_text": "哇星大帅 大彤大 睦子米 制作",
       "studio_seal_asset": "res://assets/ui/death_ending/studio_death_seal_stamp.png",
       "stamp_press_body_asset": "res://assets/ui/death_ending/stamp_press_body.png",
       "studio_seal_fallback": "res://assets/ui/startup/author_emblem.png",
       "seal_slam_delay_sec": 0.28,
       "seal_slam_duration_sec": 0.18,
       "seal_rotation_deg": -7.2,
       "seal_shake_px": 7.0
     }
   }
   ```

### 3.2 `data/tasks_c.json` 全部 14 项 C 类任务盘点、高薪升级与 Demo 窗口设计

- **保留正式版 `open_windows` 原封不动**（确保 `demo_mode.enabled = false` 时 10 天正式时间表及 `smoke_test.gd` 第 4、5 组测试零变化）；
- **对齐已审定的 V2 高薪 C 类报酬体系（`1.30 ~ 3.50` 元）**；
- **优化 2 处逻辑场景映射**：
  - `C-04`（整理维修工具，`zhang_shifu`）：`scene_id` 由 `"S6"` 改为 **`"S12"`**（B 栋 6 楼 `ZhangRepairShop` 张师傅修理铺室内）；
  - `C-08`（搬快递上楼，`zhou_parents`）：`scene_id` 由 `"S0"` 改为 **`"S11"`**（B 栋 1 楼 `StairwellB` 楼梯间电梯/楼梯口）；
- **新增可选字段 `"demo_open_windows"`**（当 `demo_mode.unlock_broad_c_pool == true` 时启用：`D1 ~ D10` 全天 `1 ~ 7` 时段开放，确保玩家在 `D1_1` → `D1_6` 连续做完任意 6 个 C 类任务绝不会在 `slot 5` 或晚间断档）：

| 任务 ID | 标题 | 绑定 NPC (`npc_id`) | 逻辑场景 → 物理场景 | 原报酬 | **新版高薪 (`reward_money`)** | 正式版 `open_windows`（保留不变） | Demo 模式可用性 (`unlock_broad_c_pool`) |
| :--- | :--- | :--- | :--- | :---: | :---: | :--- | :--- |
| `C-01` | 在家看店 | `heyigang` | `S1` → `ZhiyongHome` | `1.50` | **`2.50`** | D1–D6 / S1–S4 | D1–D10 / S1–S7（开局首推） |
| `C-02` | 替蔡姨取物 | `cai_ayi` | `S7` → `StreetResidentialA` | `2.00` | **`3.50`** | D2–D6 / S1, S6, S7 | D1–D10 / S1–S7 |
| `C-03` | 陪万青买花 | `wanqing` | `S7` → `StreetResidentialA` | `1.50` | **`2.50`** | D2–D6, D8 / S2–S4 | D1–D10 / S1–S7 |
| `C-04` | 整理维修工具 | `zhang_shifu` | **`S12` → `ZhangRepairShop`** | `1.80` | **`3.00`** | D1 / S6–S7；D2 / S1–S7 | D1–D10 / S1–S7（开局首推） |
| `C-05` | 陪顾琳练琴 | `gulin` | `S5` → `GulinHome` | `1.50` | **`2.50`** | D2–D6 / S2, S7 | D1–D10 / S1–S7 |
| `C-06` | 卖旧报废品 | `chen_parents` | `S6` → `StreetResidentialB` | `2.00` | **`3.20`** | D4–D5 / S6–S7；D6 / S1–S4, S6–S7 | D1–D10 / S1–S7 |
| `C-07` | 替赵爷跑腿 | `zhaojianguo` | `S6` → `StreetResidentialB` | `1.20` | **`2.20`** | D4–D8 / S1, S2, S5 | D1–D10 / S1–S7 |
| `C-08` | 搬快递上楼 | `zhou_parents` | **`S11` → `StairwellB`** | `1.50` | **`2.50`** | D4–D5 / S6–S7；D6 / S1–S7 | D1–D10 / S1–S7 |
| `C-09` | 商业街看摊 | `cai_ayi` | `S7` → `StreetResidentialA` | `2.00` | **`3.30`** | D8 / S3–S7；D9 / S1–S7；D10 / S1–S4 | D1–D10 / S1–S7 |
| `C-10` | 帮奶奶择菜 | `wangxiufang` | `S6` → `StreetResidentialB` | `0.80` | **`1.50`** | D1–D4 / S1–S4 | D1–D10 / S1–S7 |
| `C-11` | 帮大壮找卡 | `zhao_dazhuang` | `S0` → `StreetResidentialA` | `0.50` | **`1.30`** | D1–D6, D8 / S1–S4, S6–S7 | D1–D10 / S1–S7（开局首推） |
| `C-12` | 帮小雯查字 | `chen_xiaowen` | `S6` → `StreetResidentialB` | `0.60` | **`1.30`** | D2–D6 / S1–S4 | D1–D10 / S1–S7 |
| `C-13` | 陪青青喂猫 | `zhou_qingqing` | `S0` → `StreetResidentialA` | `0.50` | **`1.30`** | D4–D6, D8 / S1–S4 | D1–D10 / S1–S7 |
| `C-14` | 帮许雅浇花 | `xuya` | `S4` → `XuyaHome` | `1.00` | **`1.80`** | D4–D6 / S2–S4 | D1–D10 / S1–S7 |

> **Demo 开局推荐队列**：建议在 `demo_mode` 下配置 `"preferred_initial_tasks": ["C-01", "C-11", "C-04"]`（分别位于小卖部室内 `S1`、A 栋院子 `S0`、B 栋 6 楼修理铺 `S12`），使玩家一进 `D1_1` 右上角待做事项即覆盖室内、街院与跨楼宇探索，其余 11 项全部就绪于任务本「替换任务 / 接取备选」页签！

---

## 4. 全场景 NPC 站位精细编排（`3024×1296` 像素级核对）

### 4.1 全场景 NPC 站位坐标、朝向与安全避让核对总表

> **几何校验基准**：
> - 画面尺寸 `3024×1296`；`NpcAnchor` 锚点 `(x, y)` 的真实视觉脚底与 `FootBlocker` 位于 **`(x, y - 24)`**；
> - 最近热区距离均按主角可达交互点 `hotspot.position.clamp(WalkableBounds)` 计算，**全表最小热区距离 `>= 147 px`（严格满足 `>= 130 px`）**；
> - 同场景相邻单人中心距 **`>= 160 px`**（严格 `>= 150 px`），双人合图（`chen_parents`、`zhou_parents`）与相邻角色中心距 **`>= 245 px`**（严格 `>= 215 px`），且左右站定交互点（`±116 px` / `±148 px`）100% 落在安全地面内，绝不穿入混凝土剖面墙柱！

| 物理场景 (`world_kind`) | `WalkableBounds` (`X` / `Y`) | `npc_id`（姓名 / 类型） | 精确坐标 `[x, y]`（视觉脚底 `y-24`） | `default_facing` | 实景视觉落点描述与建筑避让验证 | 距最近门洞/热区距离 | 同屏相邻 NPC 间距 |
| :--- | :--- | :--- | :---: | :---: | :--- | :---: | :---: |
| **`StreetResidentialA`**<br>(`S0, S3, S7`) | `X: 100..2924`<br>`Y: 1040..1220` | `doudou`（豆豆 · 玩伴） | **`[370, 1156]`** (`1132`) | `"right"` | 左侧晾衣架前开阔柏油路，避开自动贩卖机 (`450..625`) | 距小卖部门 `(540,1040)` **`206 px`** | 右距 `lao_wu` **`350 px`** |
| 〃 | 〃 | `lao_wu`（居委会老吴 · 常驻/`A_1`） | **`[720, 1104]`** (`1080`) | `"right"` | 小卖部右侧卷闸前人行道，自然侧望公告栏，不挡店门 | 距公告栏 `(880,1040)` **`172 px`**<br>距店门 `(540,1040)` **`191 px`** | 左 `350 px` / 右 `320 px` |
| 〃 | 〃 | `zhao_dazhuang`（赵大壮 · `C-11`/玩伴） | **`[1040, 1158]`** (`1134`) | `"right"` | 小卖部与 A 栋之间前排路面，避开后方外摆木桌 (`1260..1535`) | 距公告栏 `(880,1040)` **`199 px`**<br>距 A 栋门 `(1240,1040)` **`232 px`** | 左 `320 px` / 右 `350 px` |
| 〃 | 〃 | `gulin`（顾琳 · `A_2`/玩伴） | **`[1390, 1148]`** (`1124`) | `"right"` | A 栋绿墙前开阔路面，完全避开单元门入口与出生点 `(1240,1120)` | 距 A 栋门 `(1240,1040)` **`185 px`** | 左 `350 px` / 右 `165 px` |
| 〃 | 〃 | `chen_xiaowen`（陈小雯 · `A_5`/玩伴） | **`[1555, 1184]`** (`1160`) | `"left"` | 街院中段前景柏油路，与顾琳形成前后景深错层 (`Δy=+36`) | 距花坛 `(1680,1060)` **`176 px`** | 左 `165 px` / 右 `310 px` |
| 〃 | 〃 | `xuya`（许雅 · 玩伴） | **`[1865, 1166]`** (`1142`) | `"right"` | 花坛左前角柏油路面（避开 `1650..1820` 铁门），侧望花坛鲜花 | 距花坛 `(1680,1060)` **`213 px`** | 左 `310 px` / 右 `180 px` |
| 〃 | 〃 | `wanqing`（万青 · `C-03` 买花） | **`[2045, 1182]`** (`1158`) | `"left"` | 花坛正前方宽阔柏油路（脚底 `1158 > 1120` 花坛底边，呼应驻足看花） | 距商业街 `(2160,1040)` **`183 px`** | 左 `180 px` / 右 `160 px` |
| 〃 | 〃 | `zhou_qingqing`（周青青 · `C-13`/玩伴） | **`[2205, 1186]`** (`1162`) | `"left"` | 花坛右前角路面（脚底 `1162` 完全位于石砌花坛前方，呼应夜猫炸毛） | 距商业街 `(2160,1040)` **`153 px`** | 左 `160 px` / 右 `205 px` |
| 〃 | 〃 | `cai_ayi`（蔡阿姨 · 常驻/`C-02`/`C-09`） | **`[2410, 1152]`** (`1128`) | `"left"` | 商业街上行石阶坡脚平地，不踩台阶、不挡轻轨切场景点 | 距商业街 `(2160,1040)` **`274 px`**<br>距轻轨口 `(2760,1040)` **`367 px`** | 左 `205 px` / 右 `200 px` |
| 〃 | 〃 | `zhaojianguo`（赵建国 · `A_7` 备用） | **`[2610, 1168]`** (`1144`) | `"left"` | 右侧石阶前缘平地，避开轻轨热区 `(2760,1040)` | 距轻轨口 `(2760,1040)` **`197 px`** | 左距 `cai_ayi` **`200 px`** |
| **`StreetResidentialB`**<br>(`S6`) | `X: 100..2924`<br>`Y: 1040..1220` | `wangxiufang`（王秀芳 · `C-10`/`A_4`） | **`[1175, 1148]`** (`1124`) | `"right"` | 自行车棚 (`150..1130`) 右侧阳光空地，彻底移出自行车铁架 | 距 B 栋门 `(1340,1040)` **`197 px`** | 右距 `chen_parents` **`365 px`** |
| 〃 | 〃 | `chen_parents`（陈小雯父母 · **双人**/`C-06`） | **`[1540, 1116]`** (`1092`) | `"left"` | B 栋水泥墙前中央开阔院坝，左右净空充裕，整理旧报废品 | 距 B 栋门 `(1340,1040)` **`214 px`** | 左 **`365 px`** / 右 **`245 px`**<br>*(均 `>= 215 px`)* |
| 〃 | 〃 | `chen_xiaowen`（陈小雯 · `C-12`） | **`[1785, 1156]`** (`1132`) | `"left"` | 院坝右前侧阳光地面（乒乓球台 `1960` 左侧安全区），在父母旁查字典 | 距 B 栋门 `(1340,1040)` **`460 px`** | 左 `245 px` / 右 `335 px` |
| 〃 | 〃 | `zhaojianguo`（赵建国 · 常驻/`C-07`） | **`[2120, 1188]`** (`1164`) | `"left"` | 水泥乒乓球台正前方开阔地面（脚底 `1164 > 1145` 球台底座，零穿模） | 距 B 栋门 `(1340,1040)` **`794 px`** | 左 `335 px` / 右 `230 px` |
| 〃 | 〃 | `zhang_shifu`（张师傅 · 备用槽位） | **`[2350, 1188]`** (`1164`) | `"left"` | 球台右前侧开阔地面（`C-04` 已迁入 `S12`，此处仅留作安全命名备份） | 距 B 栋门 `> 1000 px` | 左 `230 px` / 右 `220 px` |
| 〃 | 〃 | `wanqing`（万青 · 常驻） | **`[2570, 1154]`** (`1130`) | `"left"` | 大树树荫与健身器材前空地（球台 `2520` 右侧），纳凉驻足 | 距 B 栋门 `> 1200 px` | 左距 `2350` **`220 px`** |
| **`ZhiyongHome`**<br>(`S1, S2`) | `X: 100..2924`<br>`Y: 1040..1220` | `heyigang`（何一刚 · 常驻/`C-01`/`A_8`） | **`[1020, 1096]`** (`1072`) | `"left"` | 左室小卖部玻璃柜台前地砖，远离中剖面承重墙柱 (`1360..1490`) | 距柜台 `(780,1040)` **`246 px`**<br>距监控 `(1240,1040)` **`227 px`** | 右距 `zhengxiuxiu` **`1080 px`** |
| 〃 | 〃 | `zhengxiuxiu`（郑秀秀 · 常驻/`A_3`/`A_9`） | **`[2100, 1096]`** (`1072`) | `"left"` | 右室里屋门框前地砖（餐桌椅 `1680..2030` 与木床 `2340..2860` 之间） | 距饭桌 `(1720,1040)` **`384 px`**<br>距睡觉 `(2480,1040)` **`384 px`** | 左距 `heyigang` **`1080 px`** |
| **`GulinHome`**<br>(`S5`) | `X: 280..2740`<br>`Y: 1020..1160` | `gu_yiwei`（顾一薇 · `D10` 常驻） | **`[680, 1098]`** (`1074`) | `"right"` | 餐桌前缘地砖，避开左侧入户门与出生点 `(440,1090)` | 距出口 `(360,1020)` **`329 px`**<br>距餐桌 `(920,1020)` **`252 px`** | 右距 `gulin_mother` **`420 px`** |
| 〃 | 〃 | `gulin_mother`（顾琳母亲 · 常驻） | **`[1100, 1092]`** (`1068`) | `"right"` | 餐桌与木沙发之间的开阔过道地砖 | 距餐桌 `(920,1020)` **`194 px`** | 左 `420 px` / 右 `420 px` |
| 〃 | 〃 | `gulin_parents`（顾琳父母 · **双人**备用） | **`[1320, 1096]`** (`1072`) | `"left"` | 客厅中央茶几前地砖（不与独立父母同时刷出） | 距餐桌 `(920,1020)` **`407 px`** | — |
| 〃 | 〃 | `gulin_father`（顾琳父亲 · 常驻） | **`[1520, 1096]`** (`1072`) | `"left"` | 电视茶几右侧地砖，面向客厅中心 | 距餐桌 `(920,1020)` **`605 px`** | 左 `420 px` / 右 `320 px` |
| 〃 | 〃 | `wanqing`（万青 · 常驻） | **`[1840, 1094]`** (`1070`) | `"left"` | 阳台门前明亮采光走廊 (`1720..1990`)，距右侧墙柱 `190 px` | 距书房 `(2360,1020)` **`525 px`** | 左 `320 px` / 右 `395 px` |
| 〃 | 〃 | `gulin`（顾琳 · 常驻/`C-05` 练琴） | **`[2235, 1098]`** (`1074`) | `"left"` | **彻底移出 `2030..2110` 分隔墙柱**！立于右室卧室床前地砖（左站定点 `2119 > 2110` 亦不碰墙） | 距书房 `(2360,1020)` **`147 px`** | 左距 `wanqing` **`395 px`** |
| **`XuyaHome`**<br>(`S4`) | `X: 280..2740`<br>`Y: 1020..1160` | `xuya_mother`（许雅母亲 · 常驻） | **`[1120, 1092]`** (`1068`) | `"right"` | 圆餐桌与纸箱茶几之间的开阔地砖 | 距茶几 `(1480,1020)` **`367 px`** | 右距 `xuya_father` **`670 px`** |
| 〃 | 〃 | `xuya_parents`（许雅父母 · **双人**备用） | **`[1460, 1096]`** (`1072`) | `"left"` | 纸箱茶几前缘地砖（仅双人事件时使用） | 距卧室 `(2360,1020)` **`903 px`** | — |
| 〃 | 〃 | `xuya_father`（许雅父亲 · 常驻） | **`[1790, 1092]`** (`1068`) | `"left"` | 阳台门前开阔走廊 (`1680..1960`)，距右侧墙柱 `200 px` | 距茶几 `(1480,1020)` **`318 px`** | 左 `670 px` / 右 `430 px` |
| 〃 | 〃 | `xuya`（许雅 · 常驻/`C-14` 浇花） | **`[2220, 1098]`** (`1074`) | `"right"` | **彻底移出 `1990..2090` 分隔墙柱**！立于卧室床前侧望窗台（左站定点 `2104 > 2090` 亦不碰墙） | 距窗台 `(2360,1020)` **`160 px`** | 左距 `xuya_father` **`430 px`** |
| **`ZhangRepairShop`**<br>(`S12`) | `X: 260..2760`<br>`Y: 1020..1160` | `zhang_shifu`（张师傅 · 常驻/`C-04`） | **`[1695, 1094]`** (`1070`) | `"left"` | 白冰箱前、红塑料凳 (`1775..1895`) 左侧平整水泥地，不挡两侧工作台 | 距维修台 `(1340,1020)` **`363 px`**<br>距工作桌 `(2060,1020)` **`372 px`** | 右距 `cai_ayi` **`635 px`** |
| 〃 | 〃 | `cai_ayi`（蔡阿姨 · 备用槽位） | **`[2330, 1094]`** (`1070`) | `"left"` | 木工作桌 (`1830..2220`) 右侧开阔水泥地，避开右侧旧电视堆 | 距工作桌 `(2060,1020)` **`280 px`** | 左距 `zhang_shifu` **`635 px`** |
| **`StairwellA`**<br>(`S10`) | `X: 200..2820`<br>`Y: 1020..1160` | `wangxiufang`（王秀芳 · 常驻，住 A 栋 4 楼） | **`[1185, 1094]`** (`1070`) | `"left"` | **移出楼梯与水管区**！立于绿门右侧与中柱 (`1310..1390`) 之间的平整地面（右站定点 `1301 < 1310`） | 距楼梯 `(1660,1020)` **`481 px`**<br>距出口 `(260,1040)` **`927 px`** | 右距备用 `lao_wu` **`1375 px`** |
| 〃 | 〃 | `lao_wu`（居委会老吴 · 备用，住 A 栋 6 楼） | **`[2560, 1094]`** (`1070`) | `"left"` | 楼梯右侧电表箱下平整开阔水泥地 (`2430..2760`)，完全避开水管 | 距楼梯 `(1660,1020)` **`903 px`** | 左距 `wangxiufang` **`1375 px`** |
| **`StairwellB`**<br>(`S11`) | `X: 200..2820`<br>`Y: 1020..1160` | `zhou_parents`（周青青父母 · **双人**/常驻/`C-08`，住 B 栋 3 楼） | **`[2560, 1096]`** (`1072`) | `"left"` | **移出楼梯斜段与水管**！立于右侧电表箱前开阔平地 (`2430..2760`) 准备搬快递上楼（左站定点 `2412` 畅通） | 距楼梯 `(1760,1020)` **`804 px`**<br>距小雅门 `(1010,1020)` **`1552 px`** | 左距备用 `cai_ayi` **`1375 px`** |
| 〃 | 〃 | `cai_ayi`（蔡阿姨 · 备用，住 B 栋 4 楼） | **`[1185, 1094]`** (`1070`) | `"left"` | 1 楼小雅家防盗门右侧与中柱 (`1310..1390`) 之间平地 | 距小雅门 `(1010,1020)` **`190 px`**<br>距楼梯 `(1760,1020)` **`580 px`** | 右距 `zhou_parents` **`1375 px`** |
| **`TramCrossing`**<br>(`S8, S9`) | `X: 100..2924`<br>`Y: 1040..1220` | `li_jingguan`（李警官 · `D10` 常驻） | **`[1760, 1146]`** (`1122`) | `"right"` | 铁轨警戒线前景斑马线柏油路，完全避开道口栏杆与二手店 | 距道口 `(2050,1040)` **`309 px`**<br>距二手店 `(950,1040)` **`817 px`** | 右距 `tram_driver` **`450 px`** |
| 〃 | 〃 | `tram_driver`（电车司机 · `D10` 常驻） | **`[2210, 1146]`** (`1122`) | `"left"` | 斑马线右段前景路面，避开右侧信号柱/电箱 (`2360..2560`) | 距道口 `(2050,1040)` **`192 px`**<br>距 B 栋口 `(2520,1040)` **`328 px`** | 左距 `li_jingguan` **`450 px`** |

### 4.2 可直接写入 `data/config.json` 的完整 `scene_npcs` JSON 配置块

请用以下经过像素级校验的 `"scene_npcs"` 完整替换 `data/config.json` 中原有的 `"scene_npcs"` 段落：

```json
  "scene_npcs": {
    "positions": {
      "StreetResidentialA": {
        "doudou": [370, 1156],
        "lao_wu": [720, 1104],
        "zhao_dazhuang": [1040, 1158],
        "gulin": [1390, 1148],
        "chen_xiaowen": [1555, 1184],
        "xuya": [1865, 1166],
        "wanqing": [2045, 1182],
        "zhou_qingqing": [2205, 1186],
        "cai_ayi": [2410, 1152],
        "zhaojianguo": [2610, 1168]
      },
      "StreetResidentialB": {
        "wangxiufang": [1175, 1148],
        "chen_parents": [1540, 1116],
        "chen_xiaowen": [1785, 1156],
        "zhaojianguo": [2120, 1188],
        "zhang_shifu": [2350, 1188],
        "wanqing": [2570, 1154]
      },
      "ZhiyongHome": {
        "heyigang": [1020, 1096],
        "zhengxiuxiu": [2100, 1096]
      },
      "XuyaHome": {
        "xuya_mother": [1120, 1092],
        "xuya_parents": [1460, 1096],
        "xuya_father": [1790, 1092],
        "xuya": [2220, 1098]
      },
      "GulinHome": {
        "gu_yiwei": [680, 1098],
        "gulin_mother": [1100, 1092],
        "gulin_parents": [1320, 1096],
        "gulin_father": [1520, 1096],
        "wanqing": [1840, 1094],
        "gulin": [2235, 1098]
      },
      "TramCrossing": {
        "li_jingguan": [1760, 1146],
        "tram_driver": [2210, 1146]
      },
      "StairwellA": {
        "wangxiufang": [1185, 1094],
        "lao_wu": [2560, 1094]
      },
      "StairwellB": {
        "cai_ayi": [1185, 1094],
        "zhou_parents": [2560, 1096]
      },
      "ZhangRepairShop": {
        "zhang_shifu": [1695, 1094],
        "cai_ayi": [2330, 1094]
      }
    },
    "facings": {
      "StreetResidentialA": {
        "doudou": "right",
        "lao_wu": "right",
        "zhao_dazhuang": "right",
        "gulin": "right",
        "chen_xiaowen": "left",
        "xuya": "right",
        "wanqing": "left",
        "zhou_qingqing": "left",
        "cai_ayi": "left",
        "zhaojianguo": "left"
      },
      "StreetResidentialB": {
        "wangxiufang": "right",
        "chen_parents": "left",
        "chen_xiaowen": "left",
        "zhaojianguo": "left",
        "zhang_shifu": "left",
        "wanqing": "left"
      },
      "ZhiyongHome": {
        "heyigang": "left",
        "zhengxiuxiu": "left"
      },
      "XuyaHome": {
        "xuya_mother": "right",
        "xuya_parents": "left",
        "xuya_father": "left",
        "xuya": "right"
      },
      "GulinHome": {
        "gu_yiwei": "right",
        "gulin_mother": "right",
        "gulin_parents": "left",
        "gulin_father": "left",
        "wanqing": "left",
        "gulin": "left"
      },
      "TramCrossing": {
        "li_jingguan": "right",
        "tram_driver": "left"
      },
      "StairwellA": {
        "wangxiufang": "left",
        "lao_wu": "left"
      },
      "StairwellB": {
        "cai_ayi": "left",
        "zhou_parents": "left"
      },
      "ZhangRepairShop": {
        "zhang_shifu": "left",
        "cai_ayi": "left"
      }
    },
    "fallback_slots": {
      "StreetResidentialA": [[370, 1156], [720, 1104], [1040, 1158], [1420, 1156], [1920, 1172], [2410, 1152]],
      "StreetResidentialB": [[1175, 1148], [1480, 1120], [1785, 1156], [2120, 1188], [2350, 1188], [2620, 1154]],
      "ZhiyongHome": [[620, 1096], [880, 1096], [1160, 1096], [1620, 1096], [2100, 1096], [2640, 1096]],
      "XuyaHome": [[680, 1096], [1120, 1092], [1460, 1096], [1790, 1092], [2220, 1098], [2540, 1098]],
      "GulinHome": [[680, 1096], [1100, 1092], [1460, 1096], [1840, 1094], [2235, 1098], [2540, 1098]],
      "TramCrossing": [[820, 1148], [1140, 1148], [1460, 1148], [1760, 1146], [2020, 1156], [2240, 1146]],
      "StairwellA": [[520, 1116], [820, 1116], [1185, 1094], [1465, 1094], [2460, 1094], [2660, 1094]],
      "StairwellB": [[520, 1116], [820, 1116], [1185, 1094], [1465, 1094], [2460, 1096], [2660, 1096]],
      "ZhangRepairShop": [[640, 1102], [1040, 1094], [1240, 1094], [1695, 1094], [2280, 1094], [2540, 1094]]
    },
    "placement": {
      "minimum_spacing_px": 150,
      "group_half_width_px": 140,
      "depth_spacing_px": 64,
      "stagger_y_px": 14,
      "safe_margin_px": 100,
      "door_priority_radius_px": 130
    },
    "hospitalization": {"day_min": 3, "discharged_flag": "zhang_discharged"},
    "ambient_residents": {
      "StreetResidentialA": [
        {"npc_id": "lao_wu", "action_kind": "inquiry"},
        {"npc_id": "cai_ayi", "action_kind": "visit"},
        {"npc_id": "gulin", "action_kind": "play_talk", "requires_play_slot": true},
        {"npc_id": "xuya", "action_kind": "play_talk", "requires_play_slot": true},
        {"npc_id": "doudou", "action_kind": "play_talk", "requires_play_slot": true},
        {"npc_id": "zhao_dazhuang", "action_kind": "play_talk", "requires_play_slot": true},
        {"npc_id": "chen_xiaowen", "action_kind": "play_talk", "requires_play_slot": true},
        {"npc_id": "zhou_qingqing", "action_kind": "play_talk", "requires_play_slot": true}
      ],
      "StreetResidentialB": [
        {"npc_id": "zhaojianguo", "action_kind": "visit"},
        {"npc_id": "wanqing", "action_kind": "visit"}
      ],
      "ZhiyongHome": [
        {"npc_id": "heyigang", "action_kind": "visit"},
        {"npc_id": "zhengxiuxiu", "action_kind": "visit"}
      ],
      "XuyaHome": [
        {"npc_id": "xuya_mother", "action_kind": "visit"},
        {"npc_id": "xuya_father", "action_kind": "visit"},
        {"npc_id": "xuya", "action_kind": "visit"}
      ],
      "GulinHome": [
        {"npc_id": "gulin_mother", "action_kind": "visit"},
        {"npc_id": "gulin_father", "action_kind": "visit"},
        {"npc_id": "gulin", "action_kind": "visit"},
        {"npc_id": "wanqing", "action_kind": "visit"},
        {"npc_id": "gu_yiwei", "action_kind": "visit", "day_min": 10}
      ],
      "StairwellA": [
        {"npc_id": "wangxiufang", "action_kind": "visit"}
      ],
      "StairwellB": [
        {"npc_id": "zhou_parents", "action_kind": "visit"}
      ],
      "ZhangRepairShop": [
        {"npc_id": "zhang_shifu", "action_kind": "visit", "hide_when_hospitalized": true}
      ],
      "TramCrossing": [
        {"npc_id": "li_jingguan", "action_kind": "inquiry", "day_min": 10},
        {"npc_id": "tram_driver", "action_kind": "inquiry", "day_min": 10}
      ]
    }
  },
```

---

## 5. 核心脚本与状态机改造设计（逐文件规范）

### 5.1 `scripts/autoload/GameConfig.gd`（统一收口 Demo 开关）

新增运行时覆盖变量 `_demo_mode_override: Variant = null`（不修改磁盘 JSON，仅供测试或调试切换）及 4 个查询接口：

```gdscript
var _demo_mode_override: Variant = null


func set_demo_mode_override(enabled: bool) -> void:
	_demo_mode_override = enabled


func clear_demo_mode_override() -> void:
	_demo_mode_override = null


func is_demo_mode() -> bool:
	if _demo_mode_override != null:
		return bool(_demo_mode_override)
	return bool(config_data.get("demo_mode", {}).get("enabled", false))


func get_demo_config() -> Dictionary:
	return config_data.get("demo_mode", {}).duplicate(true)


func get_demo_target_c_tasks() -> int:
	return maxi(1, int(config_data.get("demo_mode", {}).get("c_task_target_count", 6)))
```

### 5.2 `scripts/autoload/TimeSystem.gd`（强制事件静默与 Demo 结算锁定）

1. **`check_forced_events()`**：
   ```gdscript
   func check_forced_events() -> void:
   	if GameConfig.is_demo_mode() and bool(GameConfig.get_demo_config().get("suppress_forced_events", true)):
   		return
   	for event: Dictionary in TaskManager.get_available_events():
   		if event.get("trigger_mode", "") == "forced":
   			forced_event_triggered.emit(String(event["id"]))
   ```
2. **新增公开方法 `mark_demo_settlement_reached()`**（供 `TaskManager` 达成 6 任务时原子锁定时钟，不触发正式版 `day10_settlement_reached` 信号，遵守单例职责边界）：
   ```gdscript
   func mark_demo_settlement_reached() -> void:
   	if settlement_reached:
   		return
   	settlement_reached = true
   	_store()
   ```

### 5.3 `scripts/autoload/NpcManager.gd`（Demo 模式畅通进门）

在 `can_enter_home(npc_id: String) -> Dictionary` 校验完 `npc.is_empty()` 后，若 `GameConfig.is_demo_mode() and bool(GameConfig.get_demo_config().get("bypass_hospital_and_home_gates", true))` 为 `true`，直接返回 `{"allowed": true, "reject_reason": ""}`，确保张师傅修理铺（`S12`）、许雅家（`S4`）、顾琳家（`S5`）在 Demo 任意天数均可进入完成对应 C 类零工。

### 5.4 `scripts/autoload/LoopSaveManager.gd`（识别 Demo 强制死亡结局）

扩展 `get_ending_result() -> Dictionary`，在开头优先识别本轮 `demo_death_settled` 标记（重启周目 `_reset_run()` 时随 `flags` 自动清空）：

```gdscript
	if GameConfig.is_demo_mode() and bool(get_flag("demo_death_settled", false)):
		var demo_overlay: Dictionary = GameConfig.get_demo_config().get("death_overlay", {})
		return {
			"success": false,
			"is_demo_death": true,
			"ending_id": String(get_flag("demo_ending_id", "DEMO_DEATH_6_TASKS")),
			"reason": String(demo_overlay.get("reason_label", "遭遇不测")),
			"money": get_money(),
			"has_bought_tape": bool(run_data.get("has_bought_tape", false)),
			"clues": get_persistent_list("unlocked_clues").size(),
			"demo_completed_c_tasks": int(get_component_state("tasks").get("demo_c_count", 0)),
			"demo_target_c_tasks": GameConfig.get_demo_target_c_tasks()
		}
```

### 5.5 `scripts/autoload/TaskManager.gd`（C 类池扩容、计数持久化与 6 任务死亡触发）

1. **新增信号与状态字段**：
   ```gdscript
   signal demo_c_task_progress_changed(completed_count: int, target_count: int)
   signal demo_death_triggered(ending_id: String, completed_count: int)

   var demo_completed_c_tasks_count: int = 0
   ```
2. **持久化与周目重置**：
   - `_restore()`：`demo_completed_c_tasks_count = maxi(0, int(state.get("demo_c_count", 0)))`
   - `_store()`：在 `set_component_state("tasks", {...})` 字典中增加 `"demo_c_count": demo_completed_c_tasks_count`
   - `reset_for_new_loop()`：`demo_completed_c_tasks_count = 0`，并在刷新完每日任务后发出 `demo_c_task_progress_changed.emit(0, GameConfig.get_demo_target_c_tasks())`
3. **Demo 模式下放宽 C 类开放窗口与每日替换额度**：
   - `_window_matches(task: Dictionary, day: int, slot: int = -1) -> bool`：
     - 若 `GameConfig.is_demo_mode() and bool(GameConfig.get_demo_config().get("unlock_broad_c_pool", true))`：
       - 若任务配置了 `"demo_open_windows"`，按 `"demo_open_windows"` 匹配；否则在 `day in 1..10` 且 `(slot < 0 or slot in 1..7)` 时直接返回 `true`！
   - `refresh_daily_tasks(day: int)`：
     - 初始接取上限 `var initial_cap: int = int(GameConfig.get_demo_config().get("initial_accepted_count", 3)) if GameConfig.is_demo_mode() else 2`；
     - 在 Demo 模式下，优先将 `"preferred_initial_tasks"`（`["C-01", "C-11", "C-04"]`）中本轮尚未首做的可接任务排在前面放入 `accepted_task_ids`（最多 `initial_cap` 个），其余全部进入 `backup_task_ids`（优先排尚未 `first_done_in_loop_ids` 的任务，提升新鲜感）。
   - `replace_task(old_task_id: String, new_task_id: String) -> bool`：
     - 最大替换次数在 Demo 模式下读取 `demo_mode.max_daily_swaps`（`6`）与 `demo_mode.max_unfinished_swaps`（`6`）；正式模式下保持读取 `task_rules`（`2` / `2`）。
   - `has_pending_forced_event() -> bool`：
     - 开头加入：`if GameConfig.is_demo_mode() and bool(GameConfig.get_demo_config().get("suppress_forced_events", true)): return false`。
4. **`complete_task(task_id: String) -> Dictionary` 达成第 6 个任务时触发强制死亡状态机**：
   ```gdscript
   	if GameConfig.is_demo_mode():
   		demo_completed_c_tasks_count += 1
   	_store()
   	if GameConfig.is_demo_mode():
   		demo_c_task_progress_changed.emit(demo_completed_c_tasks_count, GameConfig.get_demo_target_c_tasks())
   	task_completed.emit(task_id, reward, clues)
   	active_tasks_changed.emit()
   	if GameConfig.is_demo_mode() and demo_completed_c_tasks_count >= GameConfig.get_demo_target_c_tasks():
   		var ending_id: String = String(GameConfig.get_demo_config().get("demo_death_ending_id", "DEMO_DEATH_6_TASKS"))
   		LoopSaveManager.set_flag("demo_death_settled", true)
   		LoopSaveManager.set_flag("demo_ending_id", ending_id)
   		LoopSaveManager.set_flag("murdered", true)
   		TimeSystem.advance_slot()
   		TimeSystem.mark_demo_settlement_reached()
   		_store()
   		LoopSaveManager.save_game()
   		demo_death_triggered.emit(ending_id, demo_completed_c_tasks_count)
   		return {"money": reward, "clues": clues, "is_first_time": first, "demo_death_triggered": true}
   	TimeSystem.advance_slot()
   	return {"money": reward, "clues": clues, "is_first_time": first}
   ```

### 5.6 `scripts/world/WorldSceneBase.gd`（配置朝向读取与 Demo 张师傅常驻）

1. 在 `refresh_interactions()` 设置 `anchor.default_facing` 时优先读取 `scene_npcs.facings[world_kind][anchor.npc_id]`：
   ```gdscript
   var named_facings: Dictionary = scene_rules.get("facings", {}).get(world_kind, {})
   anchor.default_facing = String(named_facings.get(anchor.npc_id, "right" if anchor.position.x < player.walking_bounds.get_center().x else "left"))
   ```
2. 在 `_resident_is_available(resident: Dictionary) -> bool` 处理 `hide_when_hospitalized` 时：
   - 若 `GameConfig.is_demo_mode() and bool(GameConfig.get_demo_config().get("bypass_hospital_and_home_gates", true))`，不隐藏张师傅，使其始终在 `ZhangRepairShop`（`S12`）驻场等待玩家交付 `C-04`。
3. 保持与 `10_player_npc_clipping_fix_plan.md` 的 `get_foot_y()`、`group_half_width_px`、`_ensure_player_clear_of_npcs()` 完全兼容。

### 5.7 `scripts/ui/MainHUD.gd` 与 `scripts/ui/TaskBookPanel.gd`（清晰追踪与顺畅接单）

1. **`MainHUD.gd`**：
   - `_ready()` 中连接 `TaskManager.demo_c_task_progress_changed.connect(func(_c: int, _t: int) -> void: _refresh())` 与 `LoopSaveManager.loop_restarted.connect(func(_l: int, _r: String) -> void: _refresh())`；
   - `_refresh()` 中更新 `time_label.text` 与 `todo_label.text`：
     ```gdscript
     if GameConfig.is_demo_mode():
     	var fmt: String = String(GameConfig.get_demo_config().get("hud_progress_format", "零工体验：%d / %d"))
     	time_label.text = "第 %d 天 · %s\n" % [TimeSystem.current_day, GameConfig.get_slot_label(TimeSystem.current_slot)] + (fmt % [TaskManager.demo_completed_c_tasks_count, GameConfig.get_demo_target_c_tasks()])
     else:
     	time_label.text = "第 %d 天 · %s\n自由行动剩余 %d / 49" % [TimeSystem.current_day, GameConfig.get_slot_label(TimeSystem.current_slot), TimeSystem.get_remaining_free_slots()]
     ```
     当 `titles.is_empty()` 且 `GameConfig.is_demo_mode()` 时，`todo_label.text` 显示 `"待做事项\n" + String(GameConfig.get_demo_config().get("empty_todo_hint", "· 打开左下[日记本]\n  接取街坊日常零工"))`。
2. **`TaskBookPanel.gd`**：
   - 修复当前任务卡片无法取消选中的交互细节：在 `_select(task_id: String)` 中，当 `mode == "current"` 且 `selected_old == task_id` 时置回 `selected_old = ""`（允许玩家取消替换模式，切到第二页签直接点击「接取备选」新增任务至最多 9 项）；
   - `status.text` 动态读取当前最大替换上限（Demo 模式显示 `今日已替换 %d / 6  |  本轮已完成 %d / %d 项`，正式模式保持 `今日已替换 %d / 2`）。

### 5.8 `scripts/main/Main.gd`、`scripts/autoload/UIManager.gd` 与 `scripts/ui/LoopEndOverlay.gd`（6 任务强制死亡过场与盖章结算）

```mermaid
stateDiagram-v2
    [*] --> Completing6thTask: 玩家在 DialogueOverlay 确认第 6 个 C 类任务
    Completing6thTask --> ModalCleared: UIManager.confirm_dialogue 先 close_top() 清空模态栈
    ModalCleared --> DemoFlagLocked: TaskManager.complete_task 计数 6/6 -> 锁 settlement_reached & 落盘 -> emit demo_death_triggered
    DemoFlagLocked --> NightMilkTransition: Main 捕获信号并在无模态冲突帧推送 DemoDeathTransitionOverlay (阻断世界移动)
    NightMilkTransition --> LoopEndSealSlam: 温牛奶宿命渐暗完成(或玩家点击加速) -> 打开 LoopEndOverlay 触发制作组朱砂印章下压震屏
    LoopEndSealSlam --> RestartDemo: 点击「重新体验 Demo」-> restart_loop() 清零计数回到 D1_1
    LoopEndSealSlam --> StartupTitle: 点击「返回标题界面」-> 切换至 StartupScreen.tscn
```

1. **`Main.gd`**：
   - `_ready()` 新增 `TaskManager.demo_death_triggered.connect(_on_demo_death_triggered)`；
   - `_ready()` 末尾检查：若 `GameConfig.is_demo_mode() and bool(LoopSaveManager.get_flag("demo_death_settled", false))`，调用 `call_deferred("_on_settlement")`（防止在结局页读档时卡在世界场景）；
   - `_on_demo_death_triggered(_ending_id: String, _count: int) -> void`：通过 `call_deferred("_present_demo_death_sequence")` 确保当前帧 `DialogueOverlay` 完全退出后再启动结局过场。
   - `_present_demo_death_sequence()`：若 `UIManager.has_modal()` 仍为 `true`（例如由外部脚本在菜单打开时直接调用 `complete_task`），先 `UIManager.close_all()`，随后调用 `UIManager.show_demo_death_sequence()`。

2. **`UIManager.gd` 新增 `show_demo_death_sequence(skip_transition: bool = false)`**：
   - 新增信号 `signal demo_death_seal_stamped(ending_id: String)`（预留给音效与后续死亡结局动画工作流挂接）；
   - 若 `skip_transition == true`：直接调用 `show_settlement()`；
   - 否则创建全屏模态过场层 `DemoDeathTransitionOverlay`（通过 `push_overlay(page)` 入栈，自动阻断玩家走动与热区点击，且实现 `is_mandatory() -> bool: return true` 防止 `Esc` 提前关掉）：
     - 底层暖黑靛蓝遮罩 `ColorRect`（`Color(0.04, 0.035, 0.045, 0.0)` → 渐暗至 `0.96`）；
     - 居中展示温牛奶静物/图标（优先加载 `death_transition.milk_still_asset`，若美术资产尚未导入则 `ResourceLoader.exists()` 自动回退 `item_milk_cup.png`）与两行思源宋体（`get_dialogue_font("important")`）浅羊皮纸色 `#f5e6c7` 宿命文案；
     - 支持玩家点击左键 / `Space` / `Enter` 立即快进完成过场，自然播放约 `2.2s` 后自动关闭过场层并调用 `show_settlement()` 打开 `LoopEndOverlay`。

3. **`LoopEndOverlay.gd` 升级（同时兼容正式版结算与 Demo 死亡盖章结算）**：
   - 读取 `var result: Dictionary = LoopSaveManager.get_ending_result()`；
   - **当 `not bool(result.get("is_demo_death", false))`（正式版分支）**：**100% 保持现有节点布局、文案与「开启新周目」按钮逻辑不变**；
   - **当 `bool(result.get("is_demo_death", false))`（Demo 6 任务强制死亡分支，100% 对接 `11_death_ending_storyboard_and_art_workflow.md` `res://assets/ui/death_ending/` 资产槽位）**：
     - 背景层：若 `ResourceLoader.exists(death_overlay.wood_desk_bg_asset)`（`res://assets/ui/death_ending/death_shot2_wood_desk_bg.png`）存在则铺设做旧木桌底图，否则回退 `UIManager.make_backdrop(self)`；
     - 档案底板 `ResultCard`（优先加载 `death_overlay.evidence_page_asset` 即 `res://assets/ui/death_ending/death_archive_sheet.png`，不存在则回退 `res://assets/ui/boards/card_note_detail.png`，`Rect2(400, 130, 1120, 760)`），并挂载 `clue_blood_stage.gdshader`（`blood_stage = 1` 钉孔与四角暗褐干血边缘，强化悬疑物证手账质感）；
     - 标题 Label（`TitleLabel`，思源宋体 `42pt`，暗红墨色 `Color("762c29")`）：读取 `death_overlay.title`（`"第 壹 轮 · 甜牛奶与未醒之夜"`）；
     - 副标题与进度统计 Label（`SummaryLabel`，霞鹜文楷 `25pt`，深褐墨水 `Color("322820")`）：渲染已完成零工 `6 / 6`、本轮金钱 `XX.XX / 50.00 元`、已收集线索数与悬念收束语；
     - **制作组印章落款槽位与盖章打击动画（`StudioSealSlot` / `StudioSealStamp`）**：
       - 在档案卡右下落款空白区（屏幕中心锚点约 `(1215, 650)`，如 `Rect2(1039, 474, 352, 352)`）创建 `Control` 容器 `StudioSealSlot`（设置 `pivot_offset = Vector2(176, 176)`，`rotation_degrees = -7.2`）；
       - 若 `ResourceLoader.exists(studio_seal_asset)`（`res://assets/ui/death_ending/studio_death_seal_stamp.png`，以及可选章具 `stamp_press_body.png`，直接对接 `11_death_ending_storyboard_and_art_workflow.md` 成品印章）为 `true`，直接加载高精暗红朱砂透明印章 PNG（若有 `stamp_press_body.png` 则同步播放红木柄章体下压抬离）；
       - 若正式印章 PNG 尚未导入，自动构建**复古朱砂双圈圆章/方章回退组件**（加载 `author_emblem.png` 调制朱砂暗红 `Color(0.68, 0.14, 0.12, 0.90)` + 双层暗红印框 `#762c29` + `"哇星大帅 大彤大 睦子米 制作"` 篆刻风印文）；
       - **盖章动画**：初始 `scale = Vector2(1.85, 1.85)`、`modulate.a = 0.0`；延迟 `0.28s` 后以 `0.18s` 极速下压至 `scale = Vector2.ONE`、`modulate.a = 0.96`，触纸瞬间对 `ResultCard` 施加 `5` 帧 `6~8 px` 衰减微震屏复位，并发出 `UIManager.demo_death_seal_stamped.emit(String(result["ending_id"]))`；
     - **双操作按钮**：
       - `RestartDemoButton`（`Rect2(595, 905, 340, 92)`，读取 `death_overlay.restart_button` `"翻回七月一日"`）：点击调用 `LoopSaveManager.restart_loop("demo_death_6_tasks")`；
       - `ReturnTitleButton`（`Rect2(985, 905, 340, 92)`，读取 `death_overlay.title_button` `"返回标题"`）：点击调用 `UIManager.close_all()` 并 `get_tree().change_scene_to_file("res://scenes/main/StartupScreen.tscn")`。

---

## 6. 后期正式开发一键取缔指南（Teardown Checklist）

当项目结束 Demo 阶段、进入完整 10 天 × 70 格三周目正式开发时，提供以下两级无损取缔方式：

### 方式 A：零代码热切换（推荐，1 秒恢复正式版）
仅需将 [data/config.json](../data/config.json) 中的：
```json
"demo_mode": {
  "enabled": false,
  ...
}
```
改为 `"enabled": false`！此时：
- `GameConfig.is_demo_mode()` 全局返回 `false`；
- `D1_5`、`D4_4` 等强制主线事件自动恢复拦截与切场景演出；
- `C-01`~`C-14` 自动恢复正式版按天/按时段 `open_windows` 与每日 2 次替换上限；
- 张师傅 `D3` 住院、小雅 `D9` 好感门槛、顾琳家 `D10` 前置帮助门槛自动恢复；
- HUD 右上角自动恢复显示 `自由行动剩余 X / 49`；
- 完成 6 个 C 类任务不再触发强制死亡，完整运行至 `D10_7` 正式结局判定；
- 同时**第 3 节的 50.00 元高薪经济基准**与**第 4 节的全场景精细 NPC 站位**作为正式版资产永久保留！

### 方式 B：彻底物理移除 Demo 钩子（后期代码清理清单）
若后期需要彻底删除 Demo 分支代码，仅需按以下 6 点清理，零残留：
1. `data/config.json`：删除 `"demo_mode"` 块；`data/tasks_c.json`：删除可选的 `"demo_open_windows"` 字段（保留 `50.0` 元高薪与 `S12`/`S11` 场景优化）；
2. `GameConfig.gd`：移除 `_demo_mode_override` 与 `is_demo_mode()` / `get_demo_config()` / `get_demo_target_c_tasks()`；
3. `TaskManager.gd`：移除 `demo_completed_c_tasks_count`、`demo_c_task_progress_changed`、`demo_death_triggered` 及 `complete_task()` 末尾的 6 任务分支；
4. `TimeSystem.gd` / `NpcManager.gd` / `WorldSceneBase.gd`：移除 `if GameConfig.is_demo_mode()` 单行早退判断与 `mark_demo_settlement_reached()`；
5. `Main.gd` / `UIManager.gd` / `MainHUD.gd` / `LoopEndOverlay.gd`：移除 `show_demo_death_sequence()`；**注意保留 `LoopEndOverlay.gd` 中的 `StudioSealSlot` 制作组盖章动画组件**，可直接复用于正式版一周目/二周目“睡着的第十夜 / 破绽抹杀”死亡结局！
6. `tests/smoke_test.gd`：移除 `_test_demo_c_task_pipeline()` 及开头的 `set_demo_mode_override(false)`。

---

## 7. `tests/smoke_test.gd` 双轨自动化验收方案

在严格保持 `save_mgr.storage_path = "res://tests/.runtime/smoke_loop.json"` 的前提下，按以下两步更新 `tests/smoke_test.gd`：

### 7.1 既有第 1 ~ 12 组正式管线兼容适配（零删减）
1. 在 `_run_all_tests()` 执行第 1 ~ 12 组测试（含第 12 组 `_test_player_npc_anti_clipping()`）前：
   - 先断言磁盘默认配置开启了 Demo 模式：`_expect(bool(config_mgr.config_data.get("demo_mode", {}).get("enabled", false)), "默认开启 Demo 模式")`；
   - 随即调用 `config_mgr.set_demo_mode_override(false)` 并 `save_mgr.restart_loop("smoke_formal_baseline")`，使原有第 1 ~ 12 组测试在 **100% 正式版规则**下运行；
2. 将原有 3 处写死旧 `25.0 / 1.5` 数值的语句改为动态读取配置表（其余断言一字不改）：
   - `_test_ending_and_persistence()`：`save_mgr.add_money(30.0)` → `save_mgr.add_money(config_mgr.get_tape_target_price() + 5.0)`（买完 `50.00` 元播放器后余额仍精确为 `5.0` 元！）；
   - `_test_scenes_and_ui()`：`1.5` → `float(task_mgr.tasks_c_by_id["C-01"]["reward_money"])`（校验 `C-01` 单次结算 `2.50` 元且连点不重复发奖）；
   - `_test_startup_screen()`：`save_mgr.add_money(30.0)` → `save_mgr.add_money(config_mgr.get_tape_target_price() + 5.0)`（买完播放器再 `+2.25` 元后存档摘要仍精确为 `7.25` 元！）。

### 7.2 新增第 13 组 `_test_demo_c_task_pipeline()` 专项验收断言
在第 12 组 `_test_player_npc_anti_clipping()` 结束后，调用 `config_mgr.clear_demo_mode_override()` 恢复真实 Demo 模式，逐项验证：
1. **经济与开关断言**：
   - `config_mgr.is_demo_mode() == true`，`config_mgr.get_tape_target_price() == 50.0`，`config_mgr.get_demo_target_c_tasks() == 6`；
   - 全部 14 项 C 类任务的 `reward_money` 均落在 `[1.30, 3.50]` 高薪区间，`C-04` `scene_id == "S12"`，`C-08` `scene_id == "S11"`。
2. **全场景 NPC 精细站位几何不变量断言（遍历全部 9 个物理场景）**：
   - 校验全部 9 个 `world_kind` 均配置了 `positions`、`facings` 与 `>= 6` 个 `fallback_slots`；
   - 实例化各物理场景：校验 `GulinHome` 的 `gulin.position.x > 2110`（不嵌 `2030..2110` 墙柱）、`XuyaHome` 的 `xuya.position.x > 2090`（不嵌 `1990..2090` 墙柱）、`StreetResidentialB` 的 `wangxiufang.position.x > 1130`（不嵌自行车架）且 `zhaojianguo.position.y >= 1180`（不穿乒乓球台）、`StairwellA/B` 驻场角色不落在 `1495..2410` 楼梯水管带；
   - 校验每个场景内所有在场 `NpcAnchor` 与本场景全部 `Hotspots`（可达交互点）的距离 **`>= 130.0 px`**；
   - 校验同屏任意两个 `NpcAnchor` 满足防重叠间距（单人 `>= 150.0 px` 或纵向 `>= 64.0 px`；含 `is_group_alias` 双人立绘时横向 `>= 215.0 px` 或纵向 `>= 64.0 px`）。
3. **Demo 宽池、强制事件静默与 6 任务强制死亡全链路 UI 断言**：
   - 实例化 `Main.tscn` 并 `save_mgr.restart_loop("demo_run")`，验证 `D1_1` 初始已接任务 `== 3`、备选池 `== 11`（合计覆盖全部 14 个 C 类任务），HUD `time_label` 包含 `"0 / 6"`；
   - 连续接取并完成 **5 个**跨场景 C 类任务（例如 `C-01` `[S1]` → `C-11` `[S0]` → `C-04` `[S12]` → `C-08` `[S11]` → `C-06` `[S6]`），期间经过 `D1_5` 验证 **`not task_mgr.has_pending_forced_event()`**（未被 `A_2` 强制事件打断！），验证磁盘 `save_game()` / `load_game()` 后 `demo_completed_c_tasks_count == 5` 准确持久化；
   - 完成第 **6 个** C 类任务（例如通过 `DialogueOverlay` 确认 `C-05` `[S5]` 或 `C-14` `[S4]`）：
     - 验证 `DialogueOverlay` 正文仍为 `"无"`；
     - 验证 `demo_death_triggered` 信号精确触发 1 次、`demo_completed_c_tasks_count == 6`、`time_sys.settlement_reached == true`、`save_mgr.get_ending_result()["is_demo_death"] == true`；
     - 验证过场层 `DemoDeathTransitionOverlay` 入栈阻断世界输入，快进/完成后自动切换为 `LoopEndOverlay`；
     - 验证 `LoopEndOverlay` 存在 `StudioSealSlot` 制作组印章节点、盖章动画触发 `demo_death_seal_stamped` 信号，且包含 `RestartDemoButton` 与 `ReturnTitleButton`；
   - 点击 `RestartDemoButton`：验证回到 `D1_1`、`demo_completed_c_tasks_count == 0`、`not bool(save_mgr.get_flag("demo_death_settled", false))`、HUD 恢复 `"0 / 6"`，且本轮解锁的 6 条 C 类线索跨周目完整保留！
4. **一键取缔回归验证**：
   - 调用 `config_mgr.set_demo_mode_override(false)` 并 `restart_loop("teardown_verify")`，推进至 `D1_5` 验证 `task_mgr.has_pending_forced_event() == true` 立即无损恢复正式版行为；最后 `clear_demo_mode_override()` 并校验未触碰 `user://save_loop.json`。

---

## 8. 验收命令与交付标准

Codex 实施完毕后，必须在项目根目录执行以下无头验收命令并确认 **0 报错、退出码 `0`**：

```powershell
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
```

交付报告须包含：
1. 修改的文件清单及核心改动摘要；
2. 9 个物理场景 NPC 站位与热区 `>= 130 px` 净空、防墙柱穿模校验结果；
3. Demo 模式 6 任务强制死亡闭环 + 一键取缔双轨测试的实际终端输出与 `[SMOKE] ALL TESTS PASSED!` 结果。
