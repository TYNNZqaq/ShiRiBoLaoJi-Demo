# 《十日伯劳记》Batch W1 视觉比例、接地与透视穿帮修复方案（Codex 执行规范）

> **文档定位**：针对 Batch W1 世界场景层实机运行后暴露出的**贴片巨物化、悬空漂浮、异形透视冲突、桌面未接地与热区遮挡主角面部** 5 项视觉穿帮问题，给出 **100% 由 Codex 在项目工作区内直接落地的确定性工程修复方案与一键执行提示词**。
> **硬性前提**：严禁涂改或覆写 16 张原世界底图（`res://assets/scenes/*_{day,night}.png`）及全部既有 `assets/ui/`、`assets/characters/`、`开场/`、`死亡结局/`、`前端升级/` 原文件；全部修复通过代码、配置与派生局部遮罩/着色实现，并保持 `tests/smoke_test.gd` 现有全量断言与 `basemap_sha256_lock.json` 100% 通过。

---

## 一、 实机截图与逐像素审计诊断（5 大根因）

| 编号 | 所在场景 / 模块 | 实机穿帮现象 | 像素级根因定位 |
| :-: | :--- | :--- | :--- |
| **D-1** | `TramCrossing` 平交道口<br>`tram_seal_{construction,police_d10}` | 锥桶比 9 岁主角还高 50%、木马与双层警戒带高度达 `335px` 直接顶到一楼空调外机（`y=698`），悬空糊在红砖墙前，且与底图既有黄黑栏杆重叠打架 | `config.json -> tram_seal.display_rect = [1050, 680, 1280, 360]` 按 `1.0x` 原图整张缩放；底图既有栏杆在 `y=890..970`，铁轨在 `y=1000..1115`，主角站在 `y_foot=1200`（身高 `~210px`，头顶 `y≈990`）。`1280×360` 贴片整体过大且 `y_bottom=1023` 压在后轨墙前无接触投影 |
| **D-2** | `StreetResidentialA` 花坛<br>`flowerbed_state_{intact,damaged,rain_washed}` | 花坛像一块**斜向 3/4 矩形砖盒模型悬空粘在原花坛半腰上**，底边悬空 `64px`，左侧尖角挑到绿墙外，右侧斜墙突入石阶；且 D1–D3 完好态本身就有原花坛却硬盖假盒子 | ① 底图 `building_a_{day,night}.png` 在 `x∈[1900, 2325], y∈[860, 1210]` 已自带**贴墙靠阶的弧形青石花坛**；② `flowerbed_state_*.png` (`520×420`) 底部留白 `51px`（实体止于 `y=369`），挂在 `[1850, 775, 520, 420]` 使底边落在 `y=1144`（比人行道真实地面 `y=1208..1215` 悬空 `64px`）；③ 贴片为斜向独立长方体，左壁与右后壁在透视和冷灰石色上均与原弧形暖石坛冲突 |
| **D-3** | `ZhiyongHome` 监控<br>`monitor_state_{broken,repaired}` | 小黑白监视器摆在 `[1160, 640, 160, 160]` 显得偏大，在货架瓶罐前有轻微浮空感 | 实体幅面占 `143px` 宽偏大，且缺少贴合木柜台面（`y≈798..804`）的接触投影；下移并缩至 `[1186, 698, 112, 112]` 后底缘恰好落在 `y≈801` 柜台表面 |
| **D-4** | `InteractHotspot.gd`<br>世界热区交互签（实机见 `w1_day_parallax.png`） | ① `[E]` 铜章与旧放大镜/手图标重叠；② `花坛 · 放大检查` 巨大木牌直接**糊在站立调查的主角脸上**；③ 门板上 `DistantGlint` 像黄色圆靶 | ① `InteractionIcon` (`Rect2(-138, 42, 32, 32)`) 与 `BadgeE` (`prompt.position + (-38, 2) = (-138, 40)`) 坐标完全重叠且未隐藏旧图标；② `caption.size` 写死 `(300, 74)` 撑出 `328×88` 大签，低位热区 `y=1040` 正好与主角头肩 `y=1000..1120` 重合；③ `DistantGlint` `32×32` 峰值 α `0.60` 过高 |
| **D-5** | `tests/smoke_test.gd` | 当前仅测节点是否存在与 `meta("state")`，未约束渲染高度比例、地面贴合 Y 范围与图标防遮挡 | 需补齐比例、底缘 Y 落地区间、图标互斥与热区不压主角头部的硬断言 |

---

## 二、 分项确定性修复设计

### 2.1 修复 D-1：`TramCrossing` 道口封条 3 段等比缩放拼接与路面接地

不修改原 `assets/scenes/states/tram_seal_{construction,police_d10}_{day,night}.png`（保持已有 PNG 质感），在 [scripts/world/WorldNarrativeStates.gd](file:///c:/Users/muzimizhang/Desktop/ShiRiBoLaoJi-Demo/scripts/world/WorldNarrativeStates.gd) 中将 `tram_seal` 从「整张 `1.0x` 巨图强铺」改为 **3 段式等比组件装配（`3-part proportional assembly`）**：

1. **真实透视比例系数与路面锚点**（写入 `data/config.json -> world_visual.narrative_states.tram_seal`）：
   - `scale_factor`: **`0.42`**（`360 * 0.42 = 151.2px`；施工锥桶实际高约 `102px`、木马高约 `132px`、红砖约 `16px`、D10 警戒立柱高约 `141px`，与 9 岁主角 `210px` 身高和 1 楼空调 `70px` 完全匹配真实人车比例，且**不压扁任何圆形锥桶或斜纹角度**）；
   - `ground_y`: **`1142.0`**（铁轨前缘石砾与柏油路交界处，位于主角行走脚底 `y_foot = 1200` 后方 `58px`；顶端 `y ≈ 991..1000` 与主角头顶齐平，彻底让出一楼红砖墙、宣传牌、空调外机与底图原有黄黑栏杆）；
   - `span_x`: **`[1130.0, 2250.0]`**（总跨度 `1120px`，衔接两侧道口栏杆机柱）。

2. **3 段式 `AtlasTexture` 精确切分与平铺**：
   - 创建容器节点 `TramSealState`（`Node2D`，置于 `NarrativeStateLayer` `z=-85`，保留原节点名与 `meta("state")` 契约）；
   - 根据 `state` 读取 `AtlasTexture` 源区域（`tex` 为 `1280×360`）：
     - **`construction`（施工封条）**：
       - 左端件（锥桶+左木马）：`Rect2(0, 0, 430, 360)`，等比 `scale = 0.42`（宽 `180.6px`），放在 `x = 1130`；
       - 右端件（右木马+锥桶）：`Rect2(830, 0, 450, 360)`，等比 `scale = 0.42`（宽 `189.0px`），右对齐放在 `x = 2250 - 189 = 2061`；
       - 中间横拉黄黑警示带：`Rect2(422, 0, 416, 360)`（原段宽 `416 * 0.42 = 174.7px`），在两端件木马内侧衔接点 `x = 1130 + 174 = 1304` 至 `x = 2068`（跨度 `764px`）间**水平等比重复拼接 `4`~`5` 段（末段 `region_rect` 裁至剩余宽度）**，保持黄黑斜条纹 45° 自然倾角不拉扁！
     - **`police_d10`（D10 公安双层警戒线）**：
       - 左端立柱：`Rect2(0, 0, 140, 360)`，等比 `0.42`（宽 `58.8px`），放 `x = 1130`；
       - 右端立柱：`Rect2(1140, 0, 140, 360)`，等比 `0.42`（宽 `58.8px`），放 `x = 2250 - 58.8 = 2191.2`；
       - 中间双层蓝白警戒带：`Rect2(140, 0, 1000, 360)`（每段 `420px`），在 `1185..2195`（跨度 `1010px`）间等比重复 `2.4` 段（保持蓝白斜纹角度不拉扁）。
   - **Y 轴精确落地**：计算源图实体底像素行 `entity_bottom_px`（`construction = 343.0`, `police_d10 = 347.0`），统一令各段顶边 `y_top = ground_y - entity_bottom_px * 0.42`（`≈ 997.9`）。
   - **路面接触投影**：在 `TramSealState` 内部最底层（子序 0）绘制 2 枚（两端木马/锥桶底座或两端立柱底座）径向渐变暖黑接触阴影椭圆（`Color(0.035, 0.025, 0.02, 0.45)`，中心落在 `y = 1138`, 高度 `20px`），彻底消除悬浮感。

---

### 2.2 修复 D-2：`StreetResidentialA` 花坛三态去悬空、去异形外框与局部派生落地

1. **D1–D3 `intact` 完好态：禁止使用假矩形花坛覆盖原底图**：
   - 原底图 `building_a_{day,night}.png` 的弧形青石花坛在 D1–D3 本身就是完好盛开态；
   - `WorldNarrativeStates.gd` 当 `key == "flowerbed" and state == "intact"` 时：创建轻量透明 `Node2D` 节点 `FlowerbedState`（不挂任何遮盖整座花坛的 `Sprite2D` 纹理），设置 `meta("state", "intact")` 与 `meta("asset_mode", "base_map_preserved")`，100% 透出原生底图花坛。

2. **D4–D6 `damaged` 与 D7+ `rain_washed`：离线派生「贴合原花坛右角的局部损毁/冲刷贴片」**：
   - 新增独立离线派生脚本 `tools/derive_w1_flowerbed_overlays.gd`（参照 `tools/derive_hud_money_art.gd`，用 `Godot --headless -s` 运行，**只读**输入 `res://assets/scenes/states/flowerbed_state_{damaged,rain_washed}_{day,night}.png`，**仅输出**至新子目录 `res://assets/scenes/states/derived/flowerbed_corner_{damaged,rain_washed}_{day,night}.png`，不触碰 16 张原底图与 `前端升级/` 锁文件）：
   - **局部几何掩膜与色温对齐算法**（针对原 `520×420` 图，运行时将按 `scale = 0.87` 锚定到 `Vector2(1905, 895)`，使石底 `y_src=360` 精确落在世界地面 `y = 895 + 360 * 0.87 = 1208.2`，散落石块下缘 `y_src=369` 落在 `1216.0`）：
     1. **剔除左半假矩形墙与上方冗余花丛**：沿原砖缝折线斜向羽化（`x < 305` 归零，`305..350` 平滑过渡；`y < 215` 区域仅保留木桩麻绳 `x ∈ [382, 438]` 及其局部投影，彻底裁掉左上绿叶与亮色后沿石条避免出现竖直硬切线）；
     2. **裁除右侧突入楼梯的斜向侧墙**：`y < 305` 时对 `x > 425` 到 `x = 456` 做平滑归零裁切，确保贴片右缘严格停在原底图弧形花坛转角线 `x_world ≈ 2302..2322` 内，绝不飘到右侧石阶上；仅保留 `y >= 305`（世界 `y >= 1160`）滚落至人行道地面前的碎石块与泥水；
     3. **石材色温与明暗对齐原底图**：
        - **日间（`*_day`）**：将偏冷青灰石色乘以暖砂岩色温校正系数 `Vector3(1.06, 0.99, 0.82)` 使其与 `building_a_day.png` 暖灰褐石壁融合；
        - **夜间（`*_night`）**：保持冷靛蓝暗度并与 `building_a_night.png` 暗部亮度对齐（衰减过亮高光）；
   - **落地投影与运行时接入**：
     - 在 `data/config.json -> world_visual.narrative_states.flowerbed` 新增 `"derived_texture": "res://assets/scenes/states/derived/flowerbed_corner_%s_%s.png"` 与 `"display_rect": [1905, 895, 452, 365]`；
     - `WorldNarrativeStates.gd` 优先加载 `derived_texture`（若缺失再兜底旧纹理并应用运行时裁剪兜底），并在 `FlowerbedState` 子级最底层于碎石/泥水落点 `Vector2(368, 314)`（对应世界 `(2225, 1168)..(2320, 1218)`）叠加一层柔和暖黑地面接触阴影椭圆，彻底消除悬空感与突兀边线！

---

### 2.3 修复 D-3：`ZhiyongHome` 监控显示器落座柜台与接触投影

1. 在 `data/config.json -> world_visual.narrative_states.monitor` 将 `display_rect` 从 `[1160, 640, 160, 160]` 调整为 **`[1186, 698, 112, 112]`**：
   - `monitor_state_*.png` (`160×160`) 实体底边在 `y_src = 147`，缩放至 `112×112` 后底边精确落在 `y = 698 + 112 * (147 / 160) = 800.9`（稳稳坐在小卖部木柜台顶面 `y ≈ 798..804` 上，水平居中于热区 `x=1240` 与货架空隙处）；
2. `WorldNarrativeStates.gd` 生成 `MonitorState` 时，在显示器底部追加一层柔和暖暗接触投影椭圆（局部 `y ≈ 101`, 宽 `96px`、高 `12px`、`Color(0.03, 0.02, 0.015, 0.50)`），让显示器真实压在木台面上。

---

### 2.4 修复 D-4：`InteractHotspot.gd` 交互签防遮挡主角头部与图标重叠清理

1. **消除 `BadgeE` 与旧 `InteractionIcon` 重叠**：
   - 在 [scripts/entities/InteractHotspot.gd](file:///c:/Users/muzimizhang/Desktop/ShiRiBoLaoJi-Demo/scripts/entities/InteractHotspot.gd) 中，当 `_build_visual_prompts()` 成功创建 `BadgeE` 后，设置 `interaction_icon_suppressed = true`（并在 `_refresh_caption()` 保持 `interaction_icon.visible = false`），彻底根除 `(-138, 40)` 处的图标重叠打架。
2. **紧凑自适应 `CaptionTag` + 低位热区防挡脸抬升**：
   - 保持 `caption` 节点文本与 `visible` / `modulate.a` 契约不变，改为按 `caption.get_theme_font("font").get_string_size(caption.text, ...)` 测量真实文案宽高，更新 `caption.size = Vector2(clampf(text_w + 36.0, 140.0, 320.0), 44.0)` 与 `caption.position.x = -caption.size.x * 0.5`；`CaptionTag` 跟随紧凑包围盒 `Vector2(caption.size.x + 24.0, 48.0)`（告别 `328×88` 巨牌）；
   - 新增热区防挡脸偏移 `_get_effective_prompt_y_offset()`：
     - 对 `global_position.y >= 970` 的低位热区（如 `StreetResidentialA` 的 `花坛 · 放大检查 (2160, 1040)`、`商业街` 等）或当 `player != null and absf(player.position.x - global_position.x) < 160.0 and (global_position.y + caption_base_y) > (player.get_foot_y() - 255.0)` 时，**平滑/自动将 `caption`、`CaptionTag`、`prompt`、`BadgeE` 整体上抬至主角头顶/花坛上方安全区**（目标 `caption_y` 上移约 `105px`，即花坛标签落在 `y ≈ 890..940` 玫瑰花上方空白处），**永远不遮挡主角面部**！
3. **柔化 `DistantGlint`**：
   - 将 `DistantGlint` 显示尺寸由 `32` 缩为 `20`，呼吸透明度范围收窄至 `0.18 + 0.16 * sin(...)` 并移至热区目标中心上方合理点位，避免门板出现突兀黄靶心。

---

### 2.5 修复 D-5：`tests/smoke_test.gd` 新增几何比例与防遮挡硬断言

在不改动任何既有断言的前提下，在 `_test_world_visual_layers()` 末尾追加以下 **4 条实机几何验证**（确保后续永不回归）：
1. **道口封条比例与落地断言**（`TramCrossing` D9 & D10）：`TramSealState` 全局包围盒高度 `<= 168.0`（低于主角 `~210px` 身高），总跨度 `>= 980.0`，且实体底缘落在 `[1125.0, 1155.0]` 区间（绝不上浮到红砖墙/一楼空调区域）。
2. **花坛三态防悬空与防覆盖断言**（`StreetResidentialA` D1 / D4 / D7）：
   - D1 `intact`：`FlowerbedState` 存在且 `meta("state") == "intact"`，且不含可见覆盖整座花坛的 `Sprite2D` 纹理；
   - D4 `damaged` & D7 `rain_washed`：`FlowerbedState` 使用派生局部贴片（`meta("asset_mode") == "derived_corner"`），贴片底缘落在 `[1200.0, 1228.0]` 地面区间（不再悬空在 `1144`），且右缘墙体裁剪不突入右侧台阶（`<= 2330.0`）。
3. **监控落地断言**（`ZhiyongHome`）：`MonitorState` 实体底缘落在 `[792.0, 810.0]` 柜台面高度，宽度 `<= 120.0`。
4. **热区防重叠与防挡脸断言**（`StreetResidentialA`）：当玩家站立于 `花坛 · 放大检查` 热区交互点触发提示时，`BadgeE.visible == true` 且 `InteractionIcon.visible == false`（不重叠），且 `CaptionTag.get_global_rect().end.y <= player.get_foot_y() - 190.0`（绝不压住主角头部）。

---

## 三、 Codex 一键执行修复提示词（直接复制发送给 Codex）

```text
请先阅读项目根目录 AGENTS.md、CodexPlan/21_w1_visual_proportion_alignment_fix_plan.md（并参考 CodexPlan/17_frontend_upgrade_world_codex_plan.md 的结构与文件约束），针对 Batch W1 世界场景层实机运行出现的 5 项视觉比例与接地穿帮问题执行确定性修复，然后跑通全量无头导入与回归验收。

核心硬约束（务必逐条核对）：
1. 严格保护只读资产与范围：
   - 严禁修改、涂改或覆写 16 张原世界场景底图 `assets/scenes/*_{day,night}.png`、9 个 `scenes/world/*.tscn`、`UIManager.gd`、`scripts/ui/*.gd`、`scenes/ui/*.tscn`，以及 `前端升级/` 下的所有原始文件（核验 `前端升级/工作流/basemap_sha256_lock.json` 全部 16 张世界底图与 319 项既有锁文件 SHA256 必须 0 字节变动；`capture_boundary.py --verify` 应显示 `world_basemaps_verified: 16`、`locked_sha256_verified: 319` 与 `patch_violations: 0`）；
   - 不要回退工作区已有的其他功能或删除 tests/smoke_test.gd 既有断言。

2. 修复 D-1（TramCrossing 道口封条 3 段等比拼接与接地）：
   - 在 data/config.json -> world_visual.narrative_states.tram_seal 配置 scale_factor = 0.42、ground_y = 1142.0、span_x = [1130.0, 2250.0]；
   - 修改 scripts/world/WorldNarrativeStates.gd：对 tram_seal 的 construction（左 cap 0..430、中段 422..838 水平重复平铺、右 cap 830..1280）与 police_d10（左柱 0..140、中段 140..1140 水平重复平铺、右柱 1140..1280）使用 AtlasTexture 3 段式等比 0.42x 装配，使顶底高度约 145~151px（低于 9 岁男孩身高、不顶到一楼空调外机）、斜纹不拉扁、底缘对齐 ground_y=1142，并在底层添加柔和地面接触阴影椭圆。保留 TramSealState 节点名、z=-85、meta("state") 及夜间缺图回退日版冷蓝逻辑。

3. 修复 D-2（StreetResidentialA 花坛三态去悬空、去假盒与局部派生落地）：
   - 新建 tools/derive_w1_flowerbed_overlays.gd（沿用 tools/derive_hud_money_art.gd 的 Godot --headless -s 离线派生规范），只读读取 res://assets/scenes/states/flowerbed_state_{damaged,rain_washed}_{day,night}.png，通过沿砖缝走势的斜向羽化掩膜剔除左侧假矩形砖墙、左上冗余花枝及右侧突入石阶的斜墙（y<305 时裁除 x>425..456 区域，仅保留右角崩裂口、木桩麻绳、泥浆水流与地面落石），日间对石块做暖砂岩色温对齐（R*1.06, G*0.99, B*0.82）以融合 building_a_day.png 原弧形石坛，输出至全新目录 res://assets/scenes/states/derived/flowerbed_corner_{damaged,rain_washed}_{day,night}.png；
   - 运行该工具脚本生成上述 4 张派生 PNG 并执行 --import；
   - 在 data/config.json -> world_visual.narrative_states.flowerbed 写入 derived_texture 与 display_rect = [1905, 895, 452, 365]（散落石块底缘精准落在地面 y=1212..1218）；
   - 修改 WorldNarrativeStates.gd：当 flowerbed 为 "intact"（D1-D3）时不再绘制假花坛图片（仅挂载轻量 Node2D 节点 FlowerbedState 并设 meta("state", "intact") 与 meta("asset_mode", "base_map_preserved")），100% 展示原底图花坛；当为 "damaged" / "rain_washed" 时加载 derived_texture，并在碎石落点处挂载地面接触阴影椭圆。

4. 修复 D-3（ZhiyongHome 监控显示器落座木柜台）：
   - 在 data/config.json 将 world_visual.narrative_states.monitor.display_rect 改为 [1186, 698, 112, 112]（底缘落于木柜台顶面 y≈801），在 WorldNarrativeStates.gd 为 MonitorState 底部增加木柜台面接触阴影。

5. 修复 D-4（InteractHotspot.gd 防遮挡主角头部与重叠图标清理）：
   - 在 scripts/entities/InteractHotspot.gd 中：启用 BadgeE 后强制隐藏旧 InteractionIcon（避免 (-138, 40) 处重叠）；
   - CaptionTag 按实际标题文字宽度紧凑自适应（不再固定 328×88 巨牌），保留 CaptionTag 与 caption 显隐/透明度逐帧同步；
   - 为低位地面热区（如花坛 y>=970 或主角靠近时处于脸部高度）增加自动防挡脸纵向偏移（使花坛标签上移至花坛上方空白处，不遮挡站立主角头部）；
   - 缩小 DistantGlint 至 20px 并降低呼吸透明度至 0.18..0.38。

6. 扩展验收（tests/smoke_test.gd）与可视化截图核验：
   - 在 tests/smoke_test.gd 的 _test_world_visual_layers() 中保留既有断言，并新增 21 号方案第 2.5 节 4 项几何落地与防遮挡硬断言（TramSealState 高度<=168 且底缘 1125..1155、FlowerbedState intact 无假图遮盖 & damaged 底缘落地 1200..1228、MonitorState 底缘 792..810、BadgeE/InteractionIcon 互斥与花坛 CaptionTag 不压主角头部），随后在 tests/.runtime/w1_acceptance/ 生成修复后实机对比截图（至少包含 TramCrossing 日间、StreetResidentialA D1 完好 & D4 撞毁花坛+主角交互站位、ZhiyongHome 监控柜台），并用视图核验确认无悬浮、无比例失调、无挡脸。

完成后依次运行以下三条命令并确认全部退出码为 0：
1) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tools/derive_w1_flowerbed_overlays.gd"
2) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
3) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
（最后用 `basemap_sha256_lock.json` 核验 16 张世界底图与 319 项锁文件 SHA256 0 变动，禁止触碰 `前端升级/`。）

最终回复请列出：修改/新增文件清单、5 项穿帮修复前后的精确坐标/像素对比、16 张底图与 319 项只读锁 SHA256 核验结果，以及 [SMOKE] ALL TESTS PASSED! 与断言总数。
```
