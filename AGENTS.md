# AGENTS.md — 《十日伯劳记》（TenDayShrike）项目协作规范

本文件为《十日伯劳记》Godot 项目的根目录工作区规则，供 Agent 在阅读代码、编写功能、调整数据表或制作/集成美术与 UI 资产时遵循。

---

## 1. 项目概览

- **项目名称**：十日伯劳记（`TenDayShrike`）
- **引擎与渲染**：Godot `4.7`（`GL Compatibility`），`config_version=5`
- **主场景**：`res://scenes/main/Main.tscn`
- **基础分辨率**：`1920×1080`（窗口调试覆盖 `1280×720`，`stretch/mode = "canvas_items"`，`stretch/aspect = "keep"`，`default_texture_filter = 1`）
- **核心玩法**：10 天 × 7 时段（共 70 格，其中 49 个自由格）的时间循环悬疑叙事游戏。玩家扮演 9 岁男孩**何智勇**，在老厂家属院中完成零工攒钱（目标在 D10 结束前攒够 `50.00` 元购买二手店磁带播放器）、收集线索并在推理台以 2–4 条无序线索合成核心结论（`CLUE_DED_01`、`CLUE_DED_02`），最终指认双凶（`heyigang`、`zhengxiuxiu`）。
- **周目持久机制**：重启时间循环时重置单轮金钱、背包与时间线，保留跨周目的已解锁线索（`unlocked_clues`）、已解配方（`solved_recipes`）、已结识人物（`met_npcs`）、人物笔记（`npc_notes_unlocked`）与周目计数（`loop_count`）。

---

## 2. 目录结构

- `scripts/autoload/`：7 个全局单例（按 `project.godot` 注册顺序：`GameConfig` → `LoopSaveManager` → `TimeSystem` → `TaskManager` → `ClueManager` → `NpcManager` → `UIManager`）
- `scripts/main/Main.gd`：主控场景，挂载 `WorldContainer`、`TransitionLayer`、`UILayer`（`MainHUD` + `OverlayStack`）、`AudioManager`
- `scripts/world/WorldSceneBase.gd`：9 个 2D 横版场景的公共基类（相机限位、走动范围、昼夜/暴雨/封条状态切换、热点与 NPC 锚点生成、花坛放大特写）
- `scripts/entities/`：`PlayerZhiyong.gd`（主角移动与自动接近交互）、`InteractHotspot.gd`（公共交互热区与近距离标题渐显）、`NpcAnchor.gd`（NPC 锚点）
- `scripts/ui/`：`MainHUD.gd`、`NotebookHub.gd`、`TaskBookPanel.gd`、`ClueGalleryPanel.gd`、`ClueDeductionPanel.gd`、`NpcSandboxPanel.gd`、`DialogueOverlay.gd`、`ItemInspectOverlay.gd`、`LoopEndOverlay.gd`
- `scenes/`：对应 `main/`、`world/`、`entities/`、`ui/` 的 `.tscn` 场景文件
- `data/`：全数据驱动 JSON 表（`config.json`、`items.json`、`npcs.json`、`clues.json`、`recipes.json`、`tasks_c.json`、`events_d1_d4.json`、`events_d5_d10.json`）
- `shaders/`：`clue_blood_stage.gdshader`、`ice_blue_glow.gdshader`、`gaussian_blur_darken.gdshader`
- `assets/`：运行时正式资产（`scenes/`、`characters/`、`ui/`、`fonts/`、`placeholders/`）
- `美术/`、`场景/`、`角色基础形象/`、`智勇Sprite_Sheet/`：原始美术与合图源文件目录（UI 切图映射见 `res://assets/ui/atlas_manifest.json`）
- `tests/smoke_test.gd`：无头/可视化自动化验收脚本

---

## 3. 代码与系统约束

1. **严格的数据驱动与单例职责分离**
   - 数值、时间表、门禁阈值、奖励与场景映射优先配置在 `res://data/*.json`，通过 `GameConfig` 读取，避免在脚本中硬编码业务数值。
   - **禁止跨单例直接改写私有状态**：周目重启须通过 `LoopSaveManager.loop_restarted` 信号由各业务单例自行重置；状态落盘须走 `LoopSaveManager.set_component_state()` + `save_game()` 原子写入（`user://save_loop.json`）。
2. **时间与事件规则**
   - 每天 7 个时段（`1`–`7`），`slot >= 6` 为夜间，`day == 7` 为暴雨日，`slot == 5` 及 D1–D3 的 `slot == 7` 为玩耍时段（每格最多交谈 `3` 名玩伴）。
   - `TaskManager.has_pending_forced_event()` 为 `true` 时拦截任务提交与时间推进，必须先结算当前强制事件。
   - JSON 数组数字在 GDScript 中会解析为 `float`，匹配整数时须注意类型（参考 `TaskManager._numbers_include`）。
3. **逻辑场景与物理世界映射**
   - `config.json` 的 `world_scenes` 将策划场景 `S0`–`S12` 映射到 9 个物理场景文件：
     - `StreetResidentialA`（`S0`、`S3`、`S7`）、`StreetResidentialB`（`S6`）、`ZhiyongHome`（`S1`、`S2`）、`XuyaHome`（`S4`）、`GulinHome`（`S5`）、`TramCrossing`（`S8`、`S9`）、`StairwellA`（`S10`）、`StairwellB`（`S11`）、`ZhangRepairShop`（`S12`）。
4. **当前对话正文硬约束**
   - `config.json` 中定义了 `dialogue_hard_constraint.fixed_body_text = "无"`，`DialogueOverlay.gd` 目前强制只显示 `"无"` 作为占位正文；除非明确接到实装正式对话文本的需求，否则不要擅自破坏该原型约束。
5. **UI 模态与输入规范**
   - 所有弹窗统一通过 `UIManager.push_overlay()` 入栈管理；`UIManager.has_modal()` 为 `true` 时，玩家移动与世界热区交互必须被阻断。
   - 尽量复用 `UIManager` 的控件工厂方法（`make_texture`、`make_label`、`make_nine_patch`、`make_button`、`make_backdrop`）以保持主题、字体和按钮状态样式一致。
6. **测试隔离**
   - `tests/smoke_test.gd` 使用 `res://tests/.runtime/smoke_loop.json` 隔离存档，不得覆盖玩家 `user://` 存档。修改核心逻辑、数据表或 UI 后应运行 `smoke_test.gd` 验证。

---

## 4. 美术风格规范（Art Style Guide）

在生成、修改或集成任何场景、角色、道具、UI 与着色器效果时，必须严格保持以下统一美学：

### 4.1 整体美术基调
- **题材与时代质感**：20 世纪 90 年代末至 2000 年代初中国老旧工业家属院（“老厂家属院”）写实怀旧风 × 悬疑物证手账风。
- **视觉关键词**：斑驳风化水泥墙面、生锈防盗铁窗、老式空调外机、架空杂乱电线、红砖与白瓷砖外墙、褪色“烟酒副食”小卖部招牌、黄黑铁路平交道口栏杆、做旧木家具与格子布艺。
- **禁忌风格**：严禁出现日系二次元赛璐珞画风、Q 版三头身、霓虹赛博朋克、扁平现代极简 Material/科技风 UI。

### 4.2 场景与光影规范
- **画幅与分辨率**：所有世界场景底图（`res://assets/scenes/*_{day,night}.png`）统一为 **`3024×1296`（21:9 宽幅横向全景）**，配合 `SceneCamera`（`zoom = 0.833333`）在 `1920×1080` 视口内横向平移探索。
- **室内构图**：室内场景（如智勇家、顾琳家、许雅家、张师傅修理铺）采用**微缩横切面/建筑剖面构图**，边缘保留混凝土楼板断面与门框结构，单屏完整展现多房间生活细节。
- **昼夜与天气光影**：
  - **日间（`*_day.png`）**：低饱和暖赭、米灰、褪色墨绿与砖红基调，强调午后/傍晚斜射金色阳光与斑驳树影光束（柔暖光晕），在日常烟火气中营造静谧怀旧感。
  - **夜间（`*_night.png`）**：冷靛蓝/深青灰阴影笼罩环境，仅保留小卖部柜台或室内局部暖黄钨丝灯光，形成高反差的冷暖聚光与暗处窥视感。
  - **D7 暴雨**：通过半透明冷灰蓝遮罩（`Color(0.12, 0.2, 0.3, 0.28)`）压低整体亮度。

### 4.3 角色与动画规范
- **写实半厚涂手绘风**：采用真实儿童/成人头身比与自然写实五官，带有柔和油画/水粉笔触与轻微颗粒质感，低饱和暖灰肤色与朴素日常服饰（条纹T恤、短裤、棉布衬衫等）。
- **正式资产规格**：
  - 半身立绘：`assets/characters/portraits/<npc_id>_bust.png`，**`1024×1024`** 透明背景 PNG（构图干净，无杂边或残留背景线）。
  - 圆形头像用图：`assets/characters/avatars/<npc_id>_avatar.png`，**`256×256`** PNG（在 `NpcSandboxPanel.gd` 中通过圆形羽化 Shader 裁剪并与铜框/锁框 `frame_avatar_*.png` 叠加）。
  - 主角序列帧（`assets/characters/player/`）：单帧尺寸 **`320×448`**。`zhiyong_side_run.png`（`2560×896`）第 0 行为 6 帧待机（8 fps），第 1 行为 8 帧侧向奔跑（12 fps）；`zhiyong_run_back.png`（`2560×448`）为 8 帧背向走动（12 fps）。

### 4.4 UI、字体与 Shader 视觉规范
- **UI 材质语言（复古物证手账风）**：
  - 界面背景基于深色做旧木桌（`Color(0.055, 0.045, 0.035, 1)`）与摊开的毛边泛黄日记本（`bg_diary_hub.png`）、纸板档案（`bg_clue_board.png`、`bg_npc_sandbox.png`）。
  - 交互部件采用做旧牛皮纸签、撕裂便条、暗红皮革雕花名牌（`dialogue_panel_full.png`）、复古铜/铁铭牌按钮（`btn_metal_plate.png`）、拍立得相纸（`polaroid_*.png`）以及暗红线索连线（`Line2D`，颜色 `#762c29`）。
- **规范色板**：
  - 浅羊皮纸/高亮标题文字：`#f5e6c7` / `#f4e4c1` / `#fff1d3` / `#f3dfb6`
  - 纸面深褐墨水正文：`#322820` / `#30291f`
  - 禁用/暗化文本：`#82776b` 或 `Color(0.55, 0.55, 0.55)`
  - 聚焦外发光（冰蓝）：`#a9dcdf` 与 `ice_blue_glow.gdshader`（`vec4(0.42, 0.84, 1.0, 1.0)`）
  - 恐怖血渍渐进：`clue_blood_stage.gdshader`（`blood_stage = 0` 原样；`1` 钉孔与四角暗褐干血 `vec4(0.45, 0.03, 0.04, 1.0)`；`2` 整纸暗红血浸与流动鲜红渗血 `vec4(0.72, 0.02, 0.05, 1.0)`）
  - 模态背景虚化：`gaussian_blur_darken.gdshader`（高斯模糊 + 暖黑压暗 `vec3(0.08, 0.06, 0.05)`）
- **字体层级**：
  - 主 UI 字体：`res://assets/fonts/LXGWWenKai-Regular.ttf`（霞鹜文楷，基础字号 `24`）
  - 关键剧情/重要对话字体：`res://assets/fonts/SourceHanSerifSC-Medium.otf`（思源宋体 Medium）
  - 系统回退：`Microsoft YaHei UI` / `Microsoft YaHei` / `Noto Sans CJK SC`
- **资产归档流程**：原始图/PSD/AI 散图留在 `美术/`、`场景/`、`角色基础形象/`、`智勇Sprite_Sheet/`，合乎上述尺寸与透明通道规范的成品导入 `assets/` 并在 `data/*.json` 中引用；切图坐标需同步维护 `assets/ui/atlas_manifest.json`。
