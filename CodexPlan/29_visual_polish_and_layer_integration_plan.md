# 29 — 画面全局优化、智勇家场景修正与场景拆分图层接入执行方案（Codex 实施规范）

> **文档角色**：供 Codex 直接按步骤实施的工程级详细方案。  
> **配套产出目录**：`res://../画面优化产出/`（工作区根目录 `画面优化产出\`，含 `.gdignore`，共 8 张已完成生成/精修并通过视觉验收的 PNG 资产）。  
> **配套拆分图包**：`场景拆分图层\场景拆分图层\场景拆分psd\`（16 个含干净 Layer `[00]` 底图与像素对齐图层的 `.psd` 源文件）。  
> **配套启动提示词**：`CodexPlan/30_visual_polish_codex_prompt.md`。

---

## 1. 硬性边界与安全红线（执行前必读，严禁违背）

在执行任何文件写入、资源导入或代码修改前，必须严格遵守以下仓库锁定约束：

1. **625 项历史资产 SHA256 冻结线**
   - 严禁修改、覆盖或删除 `开场动画/质检/boundary-before.json` 与 `前端升级/质检/boundary-before.json` 中记录的**任何**文件，包括但不限于：
     - 全部 16 张原始世界底图（`assets/scenes/*_{day,night}.png`）及 `assets/scenes/` 下已有 46 个文件；
     - `assets/characters/` 下已有 95 个文件（含 `zhiyong_hold_cup_walk.png` 原文件）；
     - `assets/ui/` 下已有 193 个文件（含 `bg_diary_hub.png`、`btn_close.png`、`atlas_manifest.json`、开场 POV 原图）；
     - `assets/fonts/`、`assets/placeholders/` 及全部原始美术目录（`美术/`、`场景/`、`角色基础形象/`、`智勇Sprite_Sheet/`、`前端升级/`、`开场/`、`死亡结局/`）；
     - `CodexPlan/01..28` 与 `CodexPlan/README.md`。
2. **新资产唯一落盘命名空间**
   - 本次所有新增/替换用美术与从 PSD 提取的拆分图层，**必须统一写入全新目录 `res://assets/visual_polish/`**：
     - `res://assets/visual_polish/scenes/`（智勇家修复补丁）
     - `res://assets/visual_polish/ui/`（洁净日记本底图、黄铜关闭按钮）
     - `res://assets/visual_polish/fx/`（湿润沥青水洼遮罩）
     - `res://assets/visual_polish/sprites/`（去白边端杯走动序列帧）
     - `res://assets/visual_polish/opening/`（开场窗框与伸手清洁版）
     - `res://assets/visual_polish/split_layers/`（由 16 个 PSD 精选提取的分层 PNG 与 `split_manifest.json`）
   - 根目录 `画面优化产出\` 保留为源素材交付仓（含 0 字节 `.gdignore`），通过**复制**而非移动导入 `res://assets/visual_polish/`。
3. **既有业务契约与测试隔离**
   - **严禁修改 `data/npcs.json`**（`tests/smoke_test.gd` 硬校验 `npcs_by_id.size() == 31` 且 `repaired_count == 23`）。
   - **严禁破坏 `dialogue_hard_constraint.fixed_body_text = "无"` 正式模式硬约束**（见 `AGENTS.md` §3.4）。
   - **严禁覆盖或污染玩家 `user://save_loop.json`**；自动化测试继续严格使用 `res://tests/.runtime/smoke_loop.json`。
   - 保持 `data/config.json` 与所有 GDScript 严格数据驱动，不把新坐标/路径硬编码散落到脚本深处。

---

## 2. 预产出美术资产搬运清单（`画面优化产出\` → `res://assets/visual_polish/`）

以下 8 个 PNG 已由上游完成生图/精修、尺寸校验与肉眼质检，请 Codex 按下表直接复制到目标路径并运行 Godot `--import`：

| 源文件（`画面优化产出\`） | 目标路径（`res://assets/visual_polish/`） | 分辨率 | 用途与接入点 |
|---|---|---|---|
| `zhiyong_home_fridge_door_fix_day.png` | `scenes/zhiyong_home_fridge_door_fix_day.png` | `320×668` | 智勇家日间修复补丁（独立木门 + 独立单门复古绿冷饮冰柜，已做柜台避让羽化） |
| `zhiyong_home_fridge_door_fix_night.png` | `scenes/zhiyong_home_fridge_door_fix_night.png` | `320×668` | 智勇家夜间修复补丁（与日间 1:1 同构 + 冰柜内灯冷暖微光） |
| `bg_diary_hub_clean.png` | `ui/bg_diary_hub_clean.png` | `1920×1080` | 全幅洁净手账日记本背景（去假书签/去底图照片红线残影，供 `NotebookHub` 与 `AccusationMenu` 共用） |
| `btn_close_brass.png` | `ui/btn_close_brass.png` | `224×96` | 复古氧化铜框暗红皮底 `×` 关闭按钮（2× 高清，替换锯齿灰胶带 `btn_close.png`） |
| `fx_puddle_wet_mask.png` | `fx/fx_puddle_wet_mask.png` | `512×128` | 有机羽化深灰湿润沥青水洼遮罩（替换误用暖光晕 `fx_tungsten_halo`） |
| `zhiyong_hold_cup_walk_clean.png` | `sprites/zhiyong_hold_cup_walk_clean.png` | `2560×896` | 去除 1–2px 亮白外圈毛边的主角端杯序列帧（单帧 `320×448` 对齐无偏移） |
| `op_pov_window_ironbars_fg_clean.png` | `opening/op_pov_window_ironbars_fg_clean.png` | `2048×1152` | 修复底部左右镜像窗帘残影并柔化左窗帘白边的开场窗框前景 |
| `op_pov_hand_reach_grab_sheet_clean.png` | `opening/op_pov_hand_reach_grab_sheet_clean.png` | `3840×720` | 补全第 2 帧条纹袖口透明破洞的开场伸手序列帧 |

---

## 3. 新美术《场景拆分图层》评测结论与精选接入方案

### 3.1 图包全面勘测结论与高危避坑项

经逐一解析 `场景拆分图层\场景拆分图层\场景拆分psd\` 下全部 16 个 `.psd` 文件及 `场景拆分图层包\` 散图并与现行 16 张底图做像素叠加验证，核心结论如下：

1. **高价值正资产（强烈建议精选接入）**：
   - 全部 16 个 `.psd` 均包含 **`Layer [00]`（`background` / `layer_00_z0`）**——AI 干净去除了前景家具/物件的 `3024×1296` 洁净底图；以及 **`Layer [01..N]`**——边缘干净抗锯齿、与游戏正式底图 **0.0px 严格对齐** 的 RGBA 抠图层。
   - 因此无需改动任何锁定底图，即可直接以零侵入方式实现三大高性价比画面升级：
     - **T1 真实 2.5D 纵深遮挡（Y-Sort 穿梭）**：玩家在街景/室内行走时，自然从前景柱子、自行车、乒乓球台、健身器材、餐桌、柜台、塑料凳、电风扇前后穿梭，彻底打破“贴纸滑过平面底图”的扁平感。
     - **T2 零重影环境微动态**：对树木、晾晒衣物、窗帘，同时在 `BasemapPatchLayer`（`z=-98`）贴一块从 `PSD Layer [00]` 裁出的局部干净墙/天背景补丁，再把对应物体抠图层叠在上方施加柔和风摆 Shader——**彻底消除物体摆动时露出底图静态残影（重影）的通病**；对夜间老式 CRT 电视叠一层柔和冷蓝屏幕闪烁微光。
     - **T3 交互热点物件轮廓微高光**：当玩家靠近或选中可交互热点（门、柜台、床、饭桌、公告栏、护栏）时，对该物件精确抠图层淡入一层克制的暖黄铜/冰蓝边缘高光（`alpha <= 0.22`），大幅提升“哪件家具能交互”的直觉性。
2. **三个必须规避的高危陷阱（已实测确认）**：
   - **陷阱 A（PNG 序号与 PSD 图层顺序错位）**：`单元楼白天`（16 张 PNG vs 14 个 PSD 图层）与 `轻轨夜晚`（12 张 PNG vs 11 个 PSD 图层）的 PNG 文件夹编号顺序与 PSD 内部图层顺序**完全不一致**！例如 `单元楼白天\01_Left wooden backrest chair.png` 实际对应 PSD 图层 `[08]` `rect=(218,806,160,257)`。**强制约束：所有导出脚本必须直接按 PSD 图层索引从 `.psd` 文件解析裁切，严禁盲目按散图文件夹编号映射。**
   - **陷阱 B（`居民楼A白天.psd` 画布尺寸为 `3072×1312`）**：其余 15 个 PSD 均为 `3024×1296`，唯独 `居民楼A白天.psd` 为 `3072×1312`。导出时必须按 `(3024.0 / 3072.0, 1296.0 / 1312.0)` 等比缩放到 `3024×1296` 坐标系（实测缩放后误差 `0.0px`）。
   - **陷阱 C（`顾琳家夜晚.psd` 家具 Y 轴整体比白天高约 45px）**：因原始 `gulin_home_night.png` 构图本就比白天略高约 45px，日/夜层必须各自记录独立的 `day_rect` 与 `night_rect`，严禁共用同一矩形。

### 3.2 明确排除不接入的图层（防冲突、防显存浪费）

以下图层**禁止接入**：
- **`StreetResidentialA` 花坛图层**（`居民楼A白天.psd [11]`、`居民楼A夜晚.psd [12]`）：会遮挡 `WorldNarrativeStates` 在 D4–D10 的 `flowerbed_corner_damaged` / `rain_washed` 叙事破坏状态补丁。
- **`ZhiyongHome` 绿色冰柜图层**（`智勇家白天.psd [11]`、`智勇家夜晚.psd [07]`）：该区域已由本次全新修复补丁 `ZhiyongFridgeDoorFix` 取代。
- **`TramCrossing` 右侧道口信号灯柱**（`轻轨白天.psd [10]`、`轻轨夜晚.psd [08]`）：会遮盖现有 `basemap_patches.TramCrossing.TramRightSignalFix`（`[2448, 592, 128, 84]`）。
- **高墙纯静态杂物**（空调外机、墙面小广告、电表箱、挂钟、日历、招牌、监控摄像头）：无走动遮挡关系、无风摆意义、无交互价值，接入纯属浪费显存与 DrawCall。

### 3.3 精选接入清单（按精确 PSD 索引锁定）

> **坐标说明**：`rect = [x, y, w, h]` 均为归一化到 `3024×1296` 后的目标矩形；`z_index` 为该层在 2D 世界中的排序高度（主角及 NPC 均按 `roundi(get_foot_y())` 动态排序，位于约 `1036..1270` 区间）。

#### Tier 1：2.5D 纵深遮挡层（`mode = "depth"`，日夜双版切换）

| 场景 (`world_kind`) | 部件 ID | 日间 PSD & 索引 | 日间 `rect` / `z` | 夜间 PSD & 索引 | 夜间 `rect` / `z` | 遮挡效果说明 |
|---|---|---|---|---|---|---|
| `StreetResidentialB` | `b_left_lamp` | `居民楼B白天.psd [13]` | `[70,0,438,1245]` / `1245` | `居民楼B夜晚.psd [14]` | `[67,0,438,1236]` / `1236` | 左侧路灯杆前景纵深 |
| `StreetResidentialB` | `b_bicycles` | `居民楼B白天.psd [12]` | `[160,934,1053,337]` / `1271` | `居民楼B夜晚.psd [13]` | `[163,923,1035,332]` / `1255` | 自行车棚前景遮挡（人物在后方人行道走动） |
| `StreetResidentialB` | `b_pingpong` | `居民楼B白天.psd [11]` | `[1954,956,574,260]` / `1216` | `居民楼B夜晚.psd [12]` | `[1935,945,566,254]` / `1199` | 石头乒乓球台前后穿梭 |
| `StreetResidentialB` | `b_fitness_right` | `居民楼B白天.psd [10]` | `[2525,712,499,458]` / `1170` | `居民楼B夜晚.psd [10]` | `[2543,702,469,451]` / `1153` | 右侧红色健身器材立体层次 |
| `StreetResidentialA` | `a_wooden_table` | `居民楼A白天.psd [08]`* | `[1241,1018,300,152]` / `1170` | `居民楼A夜晚.psd [08]` | `[1261,1021,308,164]` / `1185` | 小卖部门口旧木桌前后遮挡 |
| `ZhiyongHome` | `zy_grocery_counter` | `智勇家白天.psd [03]` | `[671,800,681,261]` / `1061` | `智勇家夜晚.psd [08]`(仅裁 `y>=800` 下半柜台) | `[665,800,666,261]` / `1061` | 小卖部玻璃柜台前/后立体遮挡 |
| `ZhiyongHome` | `zy_dining_table` | `智勇家白天.psd [04]` | `[1648,728,445,319]` / `1047` | `智勇家夜晚.psd [05]` | `[1633,728,438,319]` / `1047` | 饭桌椅前后穿行 |
| `ZhiyongHome` | `zy_bed` | `智勇家白天.psd [02]` | `[2316,771,545,299]` / `1070` | `智勇家夜晚.psd [02]` | `[2295,772,538,298]` / `1070` | 单人床床尾纵深 |
| `ZhiyongHome` | `zy_potted_plants` | `智勇家白天.psd [05]` | `[2761,908,172,177]` / `1085` | `智勇家夜晚.psd [01]` | `[2740,908,184,178]` / `1086` | 窗下盆栽前景点缀 |
| `XuyaHome` | `xy_left_shelf` | `许雅家白天.psd [04]` | `[287,657,194,385]` / `1042` | `许雅家夜晚.psd [06]` | `[290,654,188,385]` / `1039` | 门口多层木架 |
| `XuyaHome` | `xy_box_table` | `许雅家白天.psd [16]` | `[1346,857,341,195]` / `1052` | `许雅家夜晚.psd [16]` | `[1346,853,338,195]` / `1048` | 纸箱茶几前后穿梭 |
| `XuyaHome` | `xy_bedside_lamp` | `许雅家白天.psd [11]` | `[2676,826,197,229]` / `1055` | `许雅家夜晚.psd [14]` | `[2706,824,164,227]` / `1051` | 床头柜与台灯 |
| `XuyaHome` | `xy_chairs` | `许雅家白天.psd [14]` | `[466,775,895,286]` / `1061` | `许雅家夜晚.psd [10]`+`[11]` 合并导出 | `[469,772,586,283]` / `1055` | 折叠椅前景遮挡 |
| `GulinHome` | `gl_dining_table` | `顾琳家白天.psd [01]` | `[463,715,559,324]` / `1039` | `顾琳家夜晚.psd [05]` | `[429,665,569,329]` / `1039` | 餐桌椅（注意日夜独立 `rect`） |
| `GulinHome` | `gl_sofa` | `顾琳家白天.psd [02]` | `[1152,737,284,283]` / `1020` | `顾琳家夜晚.psd [09]` | `[1131,687,290,301]` / `1020` | 客厅木扶手沙发 |
| `GulinHome` | `gl_coffee_table` | `顾琳家白天.psd [09]` | `[1515,816,184,190]` / `1036` | `顾琳家夜晚.psd [11]` | `[1503,769,184,190]` / `1036` | 客厅茶几 |
| `ZhangRepairShop` | `zr_left_appliances` | `张师傅家白天.psd [06]`+`[10]` 合并 | `[411,806,357,249]` / `1055` | `张师傅家夜晚.psd [08]` | `[239,721,723,355]` / `1076` | 左侧洗衣机与落地扇前景 |
| `ZhangRepairShop` | `zr_right_table_stool` | `张师傅家白天.psd [08]`+`[14]` 合并 | `[1769,805,457,269]` / `1074` | `张师傅家夜晚.psd [12]` | `[1748,737,469,331]` / `1068` | 红塑料凳与右侧木工作台 |
| `ZhangRepairShop` | `zr_right_tv_pile` | `张师傅家白天.psd [09]` | `[2589,876,263,194]` / `1070` | `张师傅家夜晚.psd [09]` | `[2292,814,545,247]` / `1061` | 右侧老式电视与旧家电堆 |
| `StairwellA` / `StairwellB` | `st_chair` | `单元楼白天.psd [08]` | `[218,806,160,257]` / `1063` | `单元楼夜晚.psd [08]` | `[218,806,160,257]` / `1063` | 左侧旧木椅前景 |
| `StairwellA` / `StairwellB` | `st_bicycles` | `单元楼白天.psd [07]` | `[357,673,647,366]` / `1039` | `单元楼夜晚.psd [07]` | `[357,673,647,366]` / `1039` | 走廊停放旧自行车群 |
| `TramCrossing` | `tr_left_pole` | `轻轨白天.psd [06]` | `[227,0,205,1077]` / `1077` | `轻轨夜晚.psd [06]` | `[230,0,202,1089]` / `1089` | 左侧水泥电线杆前景 |
| `TramCrossing` | `tr_left_signal` | `轻轨白天.psd [09]` | `[544,365,224,744]` / `1109` | `轻轨夜晚.psd [07]` | `[550,382,215,698]` / `1080` | 左侧道口信号灯柱前景 |
| `TramCrossing` | `tr_barrier` | `轻轨白天.psd [08]` | `[783,874,1627,95]` / `969` | `轻轨夜晚.psd [04]` | `[780,876,1615,96]` / `972` | 铁路道口黄黑升降栏杆 |

> `*` `居民楼A白天.psd` 原始为 `3072×1312`，表中 `rect` 已按 `(3024/3072, 1296/1312)` 缩放归一化；导出脚本须同步缩放图像像素尺寸。

#### Tier 2：零重影环境微动态 + 夜间 CRT 微光（`mode = "sway"` / `"crt_glow"`）

> **零重影实现要点**：凡 `mode = "sway"` 的部件，导出脚本**必须同步从对应 `.psd` 的 `Layer [00]`（干净底图）裁出该 `rect` 外扩 `8px`（外沿 `6px` 羽化）的洁净底图补丁**（`*_clean_bg_{day,night}.png`），挂载至 `BasemapPatchLayer`（`z=-98`）；再将物体抠图层挂载于 `SplitDepthLayer` 并绑定 `res://shaders/world_wind_sway.gdshader`（顶锚点或底锚点柔和正弦摇曳，D7 暴雨日 `wind_amp` 自动放大 `2.2×`、频率 `1.6×`）。

| 场景 (`world_kind`) | 部件 ID | 模式 & 锚点 | 日间 PSD & 索引 | 夜间 PSD & 索引 | 动效参数建议 |
|---|---|---|---|---|---|
| `StreetResidentialB` | `b_right_tree` | `sway`（底锚，高 `z=1310` 悬垂） | `居民楼B白天.psd [14]` `[2099,0,925,868]` | `居民楼B夜晚.psd [11]` `[1911,0,1113,855]` | `amp=5.5px, freq=0.9Hz`（微风树冠轻摇） |
| `StreetResidentialB` | `b_left_tree` | `sway`（底锚，`z=-82`） | `居民楼B白天.psd [08]` `[269,495,366,213]` | `居民楼B夜晚.psd [09]` `[266,491,360,221]` | `amp=3.5px, freq=1.1Hz` |
| `StreetResidentialB` | `b_laundry_mid` | `sway`（顶锚，`z=-82`） | `居民楼B白天.psd [07]` `[1560,341,245,153]` | `居民楼B夜晚.psd [06]` `[1542,338,245,151]` | `amp=4.0px, freq=1.3Hz`（阳台晾衣摆动） |
| `StreetResidentialB` | `b_laundry_top` | `sway`（顶锚，`z=-82`） | `居民楼B白天.psd [06]` `[1908,109,191,158]` | `居民楼B夜晚.psd [07]` `[1887,102,190,162]` | `amp=4.2px, freq=1.2Hz` |
| `StreetResidentialA` | `a_clothes_rack` | `sway`（顶锚，`z=1160`） | `居民楼A白天.psd [10]`* `[125,833,184,327]` | `居民楼A夜晚.psd [07]` `[127,849,191,332]` | `amp=3.2px, freq=1.15Hz`（仅下半悬挂衣物随风摆动） |
| `ZhiyongHome` | `zy_curtains` | `sway`（顶锚，`z=-82`） | `智勇家白天.psd [09]` `[2613,391,296,486]` | `智勇家夜晚.psd [03]` `[2589,400,305,477]` | `amp=2.6px, freq=0.85Hz`（窗帘轻拂） |
| `GulinHome` | `gl_crt_tv` | `crt_glow`（夜间微闪，`z=-80`） | `顾琳家白天.psd [12]` `[1485,677,172,121]` | `顾琳家夜晚.psd [14]` `[1467,626,178,128]` | 仅 `slot >= 6` 激活柔和冷蓝 CRT 屏幕微闪与扫描线 |
| `XuyaHome` | `xy_crt_tv` | `crt_glow`（夜间微闪，`z=-80`） | `许雅家白天.psd [12]` `[1461,686,178,121]` | `许雅家夜晚.psd [15]` `[1461,683,175,118]` | 仅 `slot >= 6` 激活柔和冷蓝 CRT 微光 |

#### Tier 3：可交互物件轮廓微高光（`mode = "highlight"`，可复用于 Tier 1 已有层）

当玩家走近某 `InteractHotspot` 并成为当前唯一聚焦交互目标（详见 H5 仲裁器）时，`WorldVisualRig` 查找绑定了匹配 `hotspot_match`（关键词或热点 ID）的拆分图层，平滑将 `highlight_strength` 从 `0.0` 补间到 `0.22`（`0.18s`），给对应门/柜台/床/公告栏打出一圈克制的暖黄铜边光（`#f0d49b`）：
- `StreetResidentialA`：`a_entry_door`（`白天[05]`/`夜晚[01]`，匹配单元门）、`a_notice_poster`（`白天[04]`/`夜晚[02]`，匹配公告栏）
- `StairwellA/B`：`st_green_door`（`白天[04]`/`夜晚[04]`，匹配防盗门）、`st_stairs`（`白天[03]`/`夜晚[03]`，匹配楼梯）
- `ZhiyongHome`：直接复用 Tier 1 的 `zy_grocery_counter`（小卖部）、`zy_dining_table`（饭桌）、`zy_bed`（睡觉至次日）

### 3.4 PSD 自动化提取脚本规范（Codex 执行步骤 1）

请 Codex 在项目内新建临时构建/工具脚本 `tools/extract_split_layers.py`（并在 `tools/` 放 0 字节 `.gdignore`，**严禁**提交临时大文件到游戏导出包）：
- **零第三方依赖实现**：使用 Python 3 标准库 `struct` + `zlib`（兼容压缩模式 `0`=Raw、`1`=PackBits、`2`=ZIP、`3`=ZIP+Predictor）直接读取 16 个 `.psd` 的 Layer Records（通道 `-1`=Alpha, `0`=R, `1`=G, `2`=B），用 `zlib` 写出标准 RGBA PNG（可复用 `居民楼A白天.psd` 缩放或调用系统 PowerShell `.NET System.Drawing` 做双三次高质量缩放）。
- 输出全部精选 PNG 到 `res://assets/visual_polish/split_layers/<scene_slug>/<part_id>_{day,night}.png`（及 `sway` 层对应的 `*_clean_bg_{day,night}.png`），同时生成校验清单 `res://assets/visual_polish/split_layers/split_manifest.json`（含尺寸、rect、来源 PSD 及图层索引）。
- 对 `ZhiyongHome` 夜间 `zy_grocery_counter`：从 `智勇家夜晚.psd [08]` 仅截取 `scene_y >= 800` 的下半柜台区域，防止上方酒水货架错误盖住人物头顶。
- 导出完毕后，脚本自动断言全部目标 PNG 存在、尺寸 > `16×16`、非全透明。

### 3.5 `WorldVisualRig.gd` 与新 Shader 接入规范

1. **新建 3 个轻量 CanvasItem 着色器**（`res://shaders/`，严格兼容 Godot `GL Compatibility` / GLES3）：
   - `res://shaders/world_wind_sway.gdshader`：
     - `uniform float sway_amp_px = 4.0;` `uniform float sway_freq = 1.0;` `uniform float sway_phase = 0.0;` `uniform float anchor_mode = 0.0;`（`0.0` = 顶锚点如窗帘/晾衣，`1.0` = 底锚点如树木）；
     - 顶点着色器按 `weight = (anchor_mode < 0.5) ? smoothstep(0.08, 1.0, UV.y) : smoothstep(0.08, 1.0, 1.0 - UV.y)` 计算水平柔和正弦摆动 `VERTEX.x += sin(TIME * sway_freq * 6.28318 + sway_phase + UV.y * 2.2) * sway_amp_px * weight;`；
     - 片段着色器支持 `uniform float highlight_strength : hint_range(0.0, 1.0) = 0.0;` 与 `uniform vec4 highlight_color : source_color = vec4(0.95, 0.84, 0.60, 1.0);`（可复用同一高光逻辑）。
   - `res://shaders/world_prop_highlight.gdshader`：
     - 供 `depth` 与 `highlight` 层使用：读取原纹理 + 4 邻域 `TEXTURE_PIXEL_SIZE * 2.5` Alpha 梯度计算柔和外描边，按 `highlight_strength` 叠加极克制的暖铜边缘提亮与微弱整体提亮（`+0.06 * highlight_strength`）；`highlight_strength == 0.0` 时零损耗直出原色。
   - `res://shaders/world_crt_flicker.gdshader`：
     - 仅在 `active > 0.5`（夜间时段）对 CRT 屏幕内部明亮/中灰区域叠加柔和冷蓝电视荧光闪烁（`vec3(0.48, 0.72, 0.96)`，幅度 `0.08 + 0.04 * sin(TIME * 7.3) * cos(TIME * 19.1)` + 细扫描线）。
2. **在 `data/config.json -> world_visual` 新增 `split_depth_layers` 配置块**，按 `world_kind` 存放上述精选清单；`StairwellB` 支持 `"@StairwellA"` 引用（复用 `WorldVisualRig._resolve_ref()`）。
3. **在 `WorldVisualRig.gd` 中新增 `_build_split_layers()` 与 `_update_split_layers(night, transition)`**：
   - 挂载节点 `SplitDepthLayer`（`z_as_relative = false`，每个子 `Sprite2D` 各自设定独立 `z_as_relative = false` 与 `z_index` 以便直接与主角/NPC 交错 Y-Sort！注意：切勿把父容器设置成阻止子项全局排序，应使每个 `depth` 子精灵 `z_as_relative = false`、`z_index = entry.z`）；
   - `sway` 层对应的 `clean_bg` 补丁挂进现有 `BasemapPatchLayer`（`z=-98`），自动享受 `SlotGradeOverlay` 与日夜渐变；
   - `SplitDepthLayer` 的日间子精灵同步乘以 `grade_color()`（夜间为 `Color.WHITE`），并在 D7 暴雨日自动为所有 `sway` 材质调高风摆幅度 `2.2×`、频率 `1.6×`；
   - 暴露 `set_focused_hotspot_title(title: String)`，由 `WorldSceneBase` 在聚焦交互对象变化时调用，平滑驱动对应 `hotspot_match` 拆分图层的 `highlight_strength`（`0.0 <-> 0.22`）。

---

## 4. 智勇家“冰柜嵌门”不合理架构修复方案

### 4.1 现状问题与修复视觉设计
- **原缺陷**：`assets/scenes/zhiyong_home_day.png` 与 `zhiyong_home_night.png` 左侧小卖部区域（`x≈393..668, y≈492..1042`）将离开家的大门（深棕六格木门）错误地嵌入绿色双门冷饮冰柜左半机身内，门框正上方直接顶着冰柜金属外壳与杂物箱。
- **已验证修复资产**：
  - `res://assets/visual_polish/scenes/zhiyong_home_fridge_door_fix_day.png`（`320×668`）
  - `res://assets/visual_polish/scenes/zhiyong_home_fridge_door_fix_night.png`（`320×668`）
  - 左侧保留自然写实的深棕六格木质入户门（带木门框，斜嵌入左侧内墙，上方彻底清空为斑驳水泥灰墙，零冰柜壳体与杂物）；中间留出清晰墙面与地面阴影分隔缝；右侧改为一台完全独立、贴靠后墙的 90 年代单门暗绿立式玻璃冷饮冰柜（夜间自带柔和冰柜冷暖荧光）；右侧木质零食玻璃柜台（`x>=671, y>=796`）与上方“烟酒副食”招牌（`y<=397`）已通过柜台避让透明通道与四周柔边羽化实现 0 像素接缝。

### 4.2 精确配置接入（`data/config.json`）
1. 在 `data/config.json -> world_visual.basemap_patches` 新增 `ZhiyongHome` 项（现有 `WorldVisualRig._build_basemap_patches()` 与 `_update_basemap_patches()` 已原生支持日/夜切换与 crossfade 快照！）：
```json
"ZhiyongHome": [
  {
    "id": "ZhiyongFridgeDoorFix",
    "rect": [368, 404, 320, 668],
    "day": "res://assets/visual_polish/scenes/zhiyong_home_fridge_door_fix_day.png",
    "night": "res://assets/visual_polish/scenes/zhiyong_home_fridge_door_fix_night.png"
  }
]
```
2. 在 `data/config.json -> world_visual.light_zones.ZhiyongHome` 追加一条极克制的夜间冷饮柜玻璃微光区（让主角夜间路过冰柜时脸侧吃到真实微弱冷白反光）：
```json
{
  "id": "fridge_cooler_glow",
  "lamp": [602, 740],
  "floor_x": 602,
  "radius": 240,
  "color": "#cde8de",
  "intensity": 0.22,
  "rim": 0.24,
  "fill": 0.08,
  "flicker": 0.015,
  "halo_scale": 0.55,
  "slots": [6, 7]
}
```
3. **验证核对**：
   - `cutaway_occlusion.scenes.ZhiyongHome` 左墙 `[0, 0, 368, 1296]` 与底板 `[0, 1088, 3024, 208]` 位于 `z=1320`，与补丁 `[368, 404, 320, 668]`（`BasemapPatchLayer`, `z=-98`）严丝合缝无冲突；
   - 出口热区 `"← 离开家（居民楼 A）"`（`Vector2(465, 960)`）恰好正对新木门中心（`x≈395..505`），无需改热区坐标。

---

## 5. 高优先级画面问题（H1–H6）逐项工程规范

### H1 — 花坛放大特写 HUD 遮挡、镜头平滑抖动与无底托文字
- **涉及文件**：`scripts/autoload/UIManager.gd`（约 L375–389）、`scripts/world/WorldSceneBase.gd`（约 L450–463）、`scripts/ui/MainHUD.gd`。
- **精确修改**：
  1. 在 `MainHUD.gd`（响应 `UIManager.modal_state_changed`）增加逻辑：当 `UIManager.overlay_stack` 顶层为 `FlowerbedCloseup`、`DialogueOverlay`、`NotebookHub`、`ItemInspectOverlay` 或 `AccusationMenu` 时，平滑隐藏 `MainHUD`（`visible = false` 或淡出并禁用点击），避免左上角金钱面板与 `FlowerbedCloseup` 的 `返回街景`（`Rect2(36, 36, 240, 78)`）重叠，同时避免对话框/日记本开启时四周 HUD 干扰。
  2. 在 `WorldSceneBase.gd` 进入花坛放大特写时：记录并暂时关闭 `camera.position_smoothing_enabled = false`（防止相机补间与内置平滑器互相拉扯导致定位偏斜），将特写目标设为 `center = Vector2(2130, 1020)`、`zoom = Vector2(1.60, 1.60)`；退出特写恢复原始 `position_smoothing_enabled` 并调用 `camera.reset_smoothing()`。
  3. 在 `UIManager.gd` 构建 `FlowerbedCloseup` 时：为顶部标题 `"花坛 · 放大检查"` 与底部状态说明各自添加半透明深木/暗羊皮纸底托（如 `Color(0.08, 0.06, 0.05, 0.78)` 配合 1px 暗铜描边 `StyleBoxFlat` 或复古 `banner_clue_prompt.png` 九宫格），字体配 `outline_size = 2` 深褐描边，确保在明暗花丛上均清晰可读。

### H2 — D7 暴雨日间水洼变暖黄光斑 & 晴天底图欠缺阴雨氛围
- **涉及文件**：`scripts/world/WorldWeatherRig.gd`（约 L76–115）、`shaders/world_puddle_ripple.gdshader`、`scripts/world/WorldVisualRig.gd`、`data/config.json -> world_visual.rain`。
- **精确修改**：
  1. **替换水洼纹理**：`WorldWeatherRig.gd` 不再使用 `_tex("tungsten_halo")` 绘制水洼，改为优先加载 `res://assets/visual_polish/fx/fx_puddle_wet_mask.png`（缺失时回退原逻辑）。
  2. **重写 `shaders/world_puddle_ripple.gdshader` 混合模式**：
     - **移除 `render_mode blend_add;`**，改用标准 Alpha 混合（`render_mode blend_mix;`）；
     - 新增 `uniform float wet_darken : hint_range(0.0, 1.0) = 0.52;`、`uniform float sky_reflect : hint_range(0.0, 1.0) = 0.24;`、`uniform vec4 sky_color : source_color = vec4(0.46, 0.54, 0.62, 1.0);`、`uniform float lamp_reflect_strength : hint_range(0.0, 1.0) = 0.0;`；
     - 白天暴雨时：`lamp_reflect_strength = 0.0`，水洼表现为深冷湿润沥青倒影（深灰蓝水体 + 柔和天空冷灰反光 + 清晰扩圆雨滴涟漪高光），**彻底根治“大白天地面冒暖黄聚光灯”的穿帮**；
     - 夜间暴雨（`TimeSystem.is_night_slot()` 且对应 `light_zone` 在当前 `slot` 亮起）时：将 `lamp_reflect_strength` 设为 `0.38..0.55` 并在水洼局部叠加暖黄路灯/小卖部灯柱倒影涟漪。
  3. **阴雨天气整体压暗降饱和**：
     - 在 `WorldVisualRig.gd`（或 `WorldWeatherRig.gd`）中，当 `TimeSystem.is_rain_day()` 且为室外日间（`not TimeSystem.is_night_slot()`）时，将 `SlotGradeOverlay` 的压暗与阴冷色温联动（例如与 `Color(0.68, 0.74, 0.80, 1.0)` 相乘，并压低过暖的午后阳光感，同时确保 `Sunbeam` / `LeafShadow` / `SunlitDust` 全部隐藏）。
  4. **雨丝可见度适度增强**：
     - 调优 `data/config.json -> world_visual.rain`（`far` alpha `0.26 -> 0.42`、`near` alpha `0.38 -> 0.58`，`near` 数量提升约 `35%`、颗粒尺寸微增 `1.25×`），确保 D7 暴雨一眼具有压迫感与潮湿感，同时不糊脸。

### H3 — 全游戏 6 处低对比度文字统一治理
| 序号 | 精确文件与位置 | 原根因 | 修复方案 |
|---|---|---|---|
| **H3.1** | `scripts/autoload/UIManager.gd`（约 L550–575 `show_stairwell_floor_menu` 及 `make_button` 禁用态） | 禁用态 `choice_strip` 既设 `style.modulate_color = Color(0.55,...)` 又叠加 `button.modulate = Color(0.75,0.72,0.68,0.85)`，再叠加默认淡字色，导致 `"4 楼（已封锁）"` 几乎隐身 | `make_button` 为禁用态 `StyleBoxTexture` 保持浅灰纸底 `Color(0.84, 0.80, 0.74, 0.92)`，取消按钮节点上的二次变暗 `button.modulate`，显式设置 `font_disabled_color = Color("5c4f43")`（或暗铜底上的 `Color("b9aa94")`），对比度 ≥ 4.5:1 |
| **H3.2** | `scripts/ui/ClueDeductionPanel.gd`（约 L76–84） & `shaders/clue_blood_stage.gdshader` | 血渍阶段 2 时仅把标题切到 `#fff0cb`，漏掉了第 80 行副标题 `"接近度 %d / 2 · 点击移除"`（仍为深褐字压在暗红血纸上）；且血渍直接涂红了顶部的黄色美纹胶带 | ① `blood_stage == 2` 时副标题同步切为 `Color("f7e4be")` 并加 `outline_size = 2`（`#280909`）；`blood_stage == 1` 时保持深墨色 `#2a1d17`；② 在 `clue_blood_stage.gdshader` 中对顶部胶带区域（`UV.x ∈ [0.34, 0.68], UV.y ∈ [0.02, 0.28]` 或按胶带高黄低蓝特征 `step(0.18, base.r - base.b) * step(0.55, base.g)` 做平滑遮罩）豁免血渍着色，保留胶带真实质感 |
| **H3.3** | `scripts/ui/TaskBookPanel.gd`（约 L42–49） & `UIManager.gd`（L834） | `tab_dual_right.png` 在未激活态呈深灰暗底却用深墨字 `#30291f` + `modulate 0.55`，难以辨认 | 活跃页签采用浅纸底配深墨字 `#2d241b`（`modulate = Color.WHITE`）；非活跃页签不再用 `0.55` 整节点发灰，改用清晰暗棕底配浅羊皮纸字 `#efe0c2`（`alpha 0.92`） |
| **H3.4** | `scripts/ui/NpcSandboxPanel.gd`（L36） | `"人物关系"` 按钮使用浅牛皮纸 `tab_flipover.png`，落入 `UIManager.make_button` 默认浅字色分支，浅字压浅纸 | 显式为该按钮设置深墨字体色 `font_color = Color("30291f")`、`font_hover_color = Color("1e1610")`、`font_pressed_color = Color("1e1610")`、`font_focus_color = Color("1e1610")` |
| **H3.5** | `scripts/main/StartupScreen.gd`（约 L97, L376–383） | 无存档时 `"继续调查"` 按钮禁用态深字压暗铜牌，轮廓模糊 | 无存档禁用时显式设 `font_disabled_color = Color("a99a84")`（柔和氧化银灰羊皮纸字）配合轻微 `outline_size = 1`（`#1a1410`）并避免对金属牌叠加过重暗化 |
| **H3.6** | `scripts/ui/OpeningCutsceneOverlay.gd`（约 L389–396, L1064–1117） | 右下角 `"长按 Space / Esc 跳过开场"` 无背景托衬，在亮色床桌画面难以看清；且 Act 5 HUD 淡入后仍悬在右下角冲突 | 为 `_skip_hint_label` 增设圆角深半透暗褐底托 `Color(0.07, 0.055, 0.045, 0.66)`，字体提亮至 `Color("f2e3c4")`；并在进入 Act 5（`t >= ACT5_START_SEC`）时淡出隐藏 `_skip_hint_label` 及底托 |

### H4 — 人物档案“人物关系”总览 11 列溢出重构
- **涉及文件**：`scripts/ui/NpcSandboxPanel.gd`（约 L36–80）。
- **精确修改**：
  1. 增加明确视图状态变量 `_showing_relations: bool = false`；底部按钮文案动态切换为 `"人物关系"` ↔ `"返回院落地图"`。
  2. 当 `_showing_relations == true` 时：
     - 隐藏院落地图与 9 户地标按钮，在左侧日记本区域（`Rect2(290, 195, 980, 635)`）显示一块整洁的做旧羊皮纸档案底板（复用 `card_note_detail.png` 九宫格或柔和半透纸板 + 标题条 `"已结识人物总览（%d / %d）"`）；
     - 内部放置 `ScrollContainer`（应用 M3 统一复古滚动条）+ **6 列 `GridContainer`**（列间距 `18px`、行间距 `24px`，单格 `142×136px`，头像 `96×96` + 铜框 + 居中姓名标签），**彻底消灭原来 11 列 `x=1375` 溢出撞上右侧详情卡的 Bug**；
     - 支持点击任一头像立即在右侧 `RightPolaroidDetail` 展示详情并高亮选中态；
     - 切换回地图视图时恢复地图与 9 户按钮。

### H5 — 世界交互标签重叠仲裁 + 统一提示胶囊 + NPC 站位避让 HUD
- **涉及文件**：`scripts/entities/InteractHotspot.gd`、`scripts/entities/NpcAnchor.gd`、`scripts/world/WorldSceneBase.gd`、`data/config.json -> scene_npcs.positions` 与 `world_scenes`。
- **精确修改**：
  1. **单一主焦点仲裁器（`WorldSceneBase.gd`）**：
     - 在 `WorldSceneBase._process()` 中，每帧收集所有在提示半径内（默认 `320px`）的 `InteractHotspot` 与 `NpcAnchor`，仅将**距离玩家最近且未被模态阻断的那 1 个交互体**标记为 `is_primary_focus = true`，其余范围内交互体标记为 `is_primary_focus = false`（次级提示）。
     - `is_primary_focus == true`：显示完整标题标签 + 统一紧凑胶囊 `[E] 调 查`（`z=1501`，置于标题标签正下方 `6px`，带深褐半透圆角底托，不再散落漂浮）；同时通知 `WorldVisualRig.set_focused_hotspot_title(title)` 点亮对应 Tier 3 物件微高光。
     - `is_primary_focus == false`：仅显示精简、略微半透（`alpha = 0.72`）的标题标签，**隐藏 `[E] 调 查` 徽章**；并对当前所有可见标题标签执行一次轻量垂直防碰撞微调（若两标签屏幕外接矩形重叠，将距离更远者上移 `38px`）。
     - 统一 `InteractHotspot.gd` 与 `NpcAnchor.gd` 的标签字号、底托配色、圆角与 `[E]` 徽章布局。
  2. **NPC 站位与默认出生点避让四角 HUD（`data/config.json`）**：
     - `StreetResidentialA`：`cai_ayi` 从 `x=220` 移至 **`x=350`**（彻底移出左下角“日记本”按钮遮挡区）。
     - `StreetResidentialB`：默认入口出生 X 若 `< 340` 调至 **`360`**；检查所有 B 栋 NPC（尤其是 `zhaojianguo`、`wanqing` 等）站位保证落在 `x ∈ [380, 2660]` 范围内，不躲在左侧路灯杆/左下角日记本或右下角“下一时段”按钮后方。
     - `GulinHome` / `XuyaHome` / `ZhiyongHome`：核查边缘 NPC（如 `gulin` `x=2235`）在默认相机下不与右上角日历或右下角按钮重叠（必要时微调 `±80px` 落在安全可交互地板上）。

### H6 — 对话框 HUD 清场、立绘无悬空断层与短文本居中
- **涉及文件**：`scripts/ui/DialogueOverlay.gd`、`shaders/portrait_edge_blend.gdshader`、`scripts/ui/MainHUD.gd`。
- **精确修改**：
  1. `DialogueOverlay` 开启期间由 H1 统一机制隐藏 `MainHUD`，还给叙事对话纯净的电影感画面。
  2. **修复立绘底部提前虚化悬空感**：
     - 将 `DialogueOverlay.gd` 中半身立绘位置向下微沉（如 `PORTRAIT_RECT` 从原位置下移至底部可靠压入对话框皮革上沿后方，例如 `y = 532`, `size = Vector2(348, 348)` → 底边 `y = 880`，位于 `TalkPanel` 顶边 `y = 662` 与羊皮纸上缘 `y ≈ 725` 之后，且 `PortraitRect` 节点层级严格排在 `TalkPanel` 之前！）；
     - 调整 `shaders/portrait_edge_blend.gdshader` 默认 `fade_start` 从 `0.86` 提高到 `0.95`（或仅做极窄 `0.95..1.0` 收口），彻底消除立绘腰腹在对话框上方提前半透明消失的“悬浮断层感”。
  3. 对话正文区（`BODY_RECT`）设为 `vertical_alignment = VERTICAL_ALIGNMENT_CENTER`（当内容 ≤ 2 行时居中，长文本自动顶对齐），让简短台词（含正式模式占位 `"无"`）视觉重心稳重不空洞。

---

## 6. 中优先级画面精修（M1–M4）逐项工程规范

### M1 — 角色夜间光影融合、脚底接地影、店主光照、端杯去白边与头像底衬
- **涉及文件**：`scripts/entities/PlayerZhiyong.gd`、`scripts/entities/NpcAnchor.gd`、`scripts/entities/GroundContactShadow.gd`、`scripts/world/WorldVisualRig.gd`、`scripts/world/SecondhandShop.gd`、`shaders/character_env_light.gdshader`、`shaders/avatar_circle_feather.gdshader`、`data/config.json`。
- **精确修改**：
  1. **角色夜间色调压暗（数据驱动）**：在 `data/config.json -> world_visual.character_shader` 增加 `night_tint_outdoor = "#8295bd"`（约 `Color(0.51, 0.58, 0.74)`）与 `night_tint_indoor = "#9eadc9"`（约 `Color(0.62, 0.68, 0.79)`）；`PlayerZhiyong.gd` 与 `NpcAnchor.gd` 夜间不再写死偏亮的 `Color(0.76, 0.83, 0.96)`，而是根据当前场景是否室外读取对应深夜景着色，同时保留 `character_env_light.gdshader` 在路灯/台灯/冷饮柜光区内的暖/冷轮廓光提亮，使人物夜间真正“融进夜色、遇灯才亮”。
  2. **脚底接触影强化**：在 `GroundContactShadow.gd` 中将静态双层软椭圆接触影核心透明度从偏淡提升至 `0.26..0.34`（夜间柔和 `0.22`），增强人物与水泥/木地板的真实重量接地感。
  3. **二手商店店主光照接地**：在 `SecondhandShop.gd` 中为 `ShopkeeperSprite` 绑定 `character_env_light.gdshader`（给与店内暖钨丝顶灯匹配的 `grade_tint = Color(0.95, 0.88, 0.78)` 与柔和顶侧暖边光 `rim_strength = 0.28`），并在柜台边缘下方补一条柔和前臂接触投影，消除生硬贴纸感。
  4. **主角端杯序列帧切换清洁版**：在 `PlayerZhiyong.gd` 与 `OpeningCutsceneOverlay.gd`（及 `data/config.json -> opening_cutscene.assets.chr_hold_cup_walk`）中，将 `zhiyong_hold_cup_walk` 路径优先指向 `res://assets/visual_polish/sprites/zhiyong_hold_cup_walk_clean.png`（原文件零改动）。
  5. **圆形头像统一暖纸底衬（兼治指认凶手页铜孔穿帮）**：升级 `shaders/avatar_circle_feather.gdshader`，将透明像素与柔和复古羊皮纸底色混合：
     ```glsl
     vec3 paper_bg = vec3(0.84, 0.77, 0.65);
     // 轻微中心暖亮、边缘柔暗的老照片渐变
     float vig = mix(1.0, 0.86, smoothstep(0.15, 0.50, dist));
     vec3 col = mix(paper_bg * vig, tex.rgb, tex.a);
     COLOR = vec4(col, edge);
     ```
     由此全游戏 31 名 NPC 头像在人物档案与指认真凶页均拥有统一复古证件照底色，彻底杜绝按钮铜铆钉/纸条纹理穿透人物头肩背景。

### M2 — `MainHUD` 四角精密对齐与细节精修
- **涉及文件**：`scripts/ui/MainHUD.gd`、`data/config.json -> hud_calendar_v3`。
- **精确修改**：
  1. **金钱黄铜尺游标避字**：将 `MoneyMarker` 下移并缩短至标尺底缘刻度带内（`y = track_rect.size.y - 6`, 高度 `26px`），使其像真正游标指针一样指在刻度线下沿，**绝不再竖穿 `"当前进度：xx.xx / 50.00 元"` 文字**；同时在 `BrassMoneyRuler` 后方垫一层轻薄圆角深木半透底带（`Color(0.07, 0.055, 0.04, 0.58)`）提高亮背景下的清晰度。
  2. **撕页日历底部防裁切**：在 `data/config.json -> hud_calendar_v3` 中将日历底板高度由 `138` 增至 `148`（或将 `date_rect`/`slot_rect`/`sub_rect`/`strip_rect` 整体上移 `6px`，同步将待办区 `todo_y` 调至 `172`），确保 7 格 `SlotPunchStrip` 完整落在 `cal_tear_board_hd.png` 红线内框上方，不被底边裁切。
  3. **“下一时段 →” 图标避铆钉**：在 `MainHUD.gd` 中将 `ico_time_cycle.png` 右移至 `Rect2(26, 26, 30, 30)`（避开金属牌左上/左下铜铆钉），按钮文字前缀适度留白 `"   下一时段 →"`。
  4. **左下角日记本按钮文字精修**：将按钮文字微移至封面中下黄金区，采用暖羊皮纸色 `#f4e4c1` 配合 `outline_size = 2`（`#21160e`）与轻字距，贴合深棕皮革烫金质感。

### M3 — `NotebookHub` 及其 4 个子页全面去脏与避中缝排版
- **涉及文件**：`scripts/autoload/UIManager.gd`（新增全局复古滚动条主题辅助）、`scripts/ui/NotebookHub.gd`、`TaskBookPanel.gd`、`ClueGalleryPanel.gd`、`ClueDeductionPanel.gd`、`NpcSandboxPanel.gd`、`data/config.json`。
- **精确修改**：
  1. **全局复古滚动条样式（`UIManager.gd`）**：新增 `apply_retro_scrollbar_theme(scroll: ScrollContainer)`，配置窄型做旧牛皮纸槽（`Color(0.24, 0.19, 0.14, 0.35)`）与氧化黄铜圆角滑块（`Color(0.62, 0.49, 0.32, 0.85)`，悬停 `#c8a56a`），统一应用至 `TaskScroll`、`CollectedClueList`、`GiftScroll`、`NpcRelationsScroll` 与 `StairwellFloorMenu`，彻底告别 Godot 默认亮灰现代滚动条。
  2. **`NotebookHub.gd`**：
     - 全幅铺设洁净底图 `res://assets/visual_polish/ui/bg_diary_hub_clean.png`（`Rect2(0, 0, 1920, 1080)`），彻底告别左侧假书签和底图脏残影；
     - 关闭按钮换装 `res://assets/visual_polish/ui/btn_close_brass.png`（`Rect2(1748, 42, 112, 48)`，清空按钮文字以避免叠加 `"×"` 导致重影！）；
     - 左侧 4 个动态书签按钮图标向右内移（`x = 18`），不再压到牛皮纸左缺口。
  3. **`TaskBookPanel.gd`（左右双页避中缝）**：
     - 将任务列表由“跨中缝 3 列”改为**严格左右双页 2 列布局**：左页列 `x = 340, w = 560`、右页列 `x = 1020, w = 560`（中间留足 `100px` 给日记本中缝阴影 `x = 910..1010`），单卡片高 `112px`，文字舒展零截断；
     - 已完成任务出现 `DoneStamp`（`已办妥` 红印章）时，移除标题末尾冗余的 `" ✓"`；将删除线 `DoneStrike` 垂直居中对齐标题中线（`y = 34`）。
  4. **`ClueGalleryPanel.gd`（2+2 双页拍立得排布）**：
     - 每页由“3 张横跨中缝”改为 **4 张（左页 2 张 + 右页 2 张）**：左页 `x = 340, 632`，右页 `x = 1018, 1310`，单张尺寸 `264×368`，`y = 215`（彻底避开中缝折痕 `x = 900..1015`！）；
     - 略微上移 `ClueCodeLabel`（距拍立得底白边留 `14px` 余量），避免撞上底部纸胶带；
     - 将页码文字移至左下/右下纸页角或套浅牛皮纸小底托（避开正中深暗折缝）；
     - 调整 `magnifier_cracked.png` 位置与偏移，避免裂纹镜片斜压在 `"推 理"` 按钮核心文字上。
  5. **`ClueDeductionPanel.gd`**：
     - 将左侧 `CollectedClueList` 起始 `y` 从 `165` 下移至 **`204`**（彻底避开顶部大黄铜燕尾夹）；
     - 右侧推理槽位使用 `card_note_detail.png` 时**移除额外叠加的红图钉节点**（`card_note_detail.png` 顶部已有逼真黄色美纹胶带，不再图钉压胶带），暗红线索棉线（`#762c29`）直接精准锚定至胶带正上方中心 `origin + Vector2(155, 18)`。
  6. **`NpcSandboxPanel.gd`（9 户精准院落地图定位 + 详情卡精修）**：
     - 在 `data/config.json -> ui_visual.npc_sandbox.household_map_rects` 配置 9 户精确屏幕坐标（全部落在 `overlay_map_compound_foldout.png` `Rect2(280, 215, 960, 640)` 对应楼栋/院落建筑上，单按钮 `148×46`，互不重叠）：
       - `home_zhiyong`: `[360, 520, 148, 46]`（A 栋左下小卖部平房）
       - `home_cai`: `[530, 540, 148, 46]`（A 栋 1 楼西侧花坛旁）
       - `home_xu`: `[485, 415, 148, 46]`（A 栋左单元 2 楼）
       - `home_gu`: `[605, 345, 148, 46]`（A 栋右单元 3 楼）
       - `home_zhou`: `[805, 335, 148, 46]`（B 栋左单元）
       - `home_chen`: `[930, 400, 148, 46]`（B 栋中单元）
       - `home_doudou`: `[960, 480, 148, 46]`（B 栋 1 楼东侧）
       - `home_zhao`: `[745, 480, 148, 46]`（院内中庭大槐树旁）
       - `home_zhang`: `[895, 620, 148, 46]`（轻轨道口东侧修理铺小屋）
     - 右侧 `RightPolaroidDetail`：正文标签上移至 `y = 432`（消除头像与信息间空洞留白）；`GiftScroll` 上移至 `y = 776`、高度增至 `152px` 并应用复古滚动条。

### M4 — 物品放大检视、指认真凶页与开场动画精修
- **涉及文件**：`scripts/ui/ItemInspectOverlay.gd`、`scripts/autoload/UIManager.gd`（`show_accusation_menu`）、`scripts/ui/OpeningCutsceneOverlay.gd`、`data/config.json -> opening_cutscene.assets`。
- **精确修改**：
  1. **`ItemInspectOverlay.gd`**：
     - 将左上角仅有提灯图标的 `btn_back.png` 替换为清晰的 `"← 返回"` 金属铭牌按钮（复用 `btn_metal_plate_hd.png` 或 `btn_metal_plate.png`，`Rect2(36, 34, 184, 68)`，文字 `#f4e4c1`）；
     - 将道具标题 `item_title` 起始 `y` 由 `355` 下移至 **`384`**（彻底避开卡片顶部黄色胶带）。
  2. **`UIManager.gd -> show_accusation_menu`**：
     - 背景切换为全幅 `res://assets/visual_polish/ui/bg_diary_hub_clean.png`；
     - 标题 `"指认真凶 · 可选择多人"` 放置于顶部复古羊皮纸横幅条上（居中偏上 `y = 112`，避免字穿黑暗中缝）；
     - 嫌疑人名单按 **2+2 左右双页分栏** 排布（左页 `x = 335, 625`，右页 `x = 1015, 1305`，单宽 `272px`，彻底避开中缝 `900..1015`；若已结识超 16 人则自动包裹在复古 `ScrollContainer` 内）；配合 M1 头像暖纸底衬，铜孔穿帮彻底消失。
  3. **`OpeningCutsceneOverlay.gd` & `data/config.json`**：
     - 在 `data/config.json -> opening_cutscene.assets` 将 `pov_window_fg` 指向 `res://assets/visual_polish/opening/op_pov_window_ironbars_fg_clean.png`，`pov_hand_sheet` 指向 `res://assets/visual_polish/opening/op_pov_hand_reach_grab_sheet_clean.png`，`chr_hold_cup_walk` 指向 `res://assets/visual_polish/sprites/zhiyong_hold_cup_walk_clean.png`；
     - 将 `_subtitle_backdrop` 由硬切矩形纯黑 `ColorRect` 升级为水平两端柔滑渐隐的 `TextureRect`（使用程序生成的 `GradientTexture1D`，黑褐 `0.0 -> 0.68 -> 0.68 -> 0.0`），电影字幕质感明显提升。

---

## 7. 自动化验证、边界锁校验与视觉验收流程（Codex 收尾必跑）

完成全部实施后，请 Codex 按顺序执行以下 4 项验收，全部通过方可交付：

1. **Godot 资源导入与脚本编译零报错检查**（Godot 4.7.2 CLI）：
   ```powershell
   & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --headless --import --quit
   ```
   确认退出码为 `0` 且无任何 `SCRIPT ERROR` / `Shader compilation failed` / `ResourceLoader` 报错。
2. **扩充并运行 `tests/smoke_test.gd`**：
   - 在 `tests/smoke_test.gd` 中追加非破坏性断言（仍使用 `res://tests/.runtime/smoke_loop.json`）：
     - 验证 `res://assets/visual_polish/` 下 8 项主资产 + `split_manifest.json` 对应拆分层文件全部可被 `ResourceLoader.exists()` 加载；
     - 验证 `ZhiyongHome` 加载后存在 `BasemapPatchLayer/ZhiyongFridgeDoorFix`（日/夜切换纹理均非空且尺寸 `320×668`）；
     - 验证 `SplitDepthLayer` 在至少 `StreetResidentialB`、`ZhiyongHome`、`TramCrossing` 中正确生成并包含 `sway` 补丁；
     - 验证 `D7` 暴雨日间时水洼材质 `lamp_reflect_strength == 0.0`、夜间点亮灯区时 `> 0.0`；
     - 验证 `FlowerbedCloseup` 与 `DialogueOverlay` 弹出时 `MainHUD.visible == false` 且关闭后恢复 `true`；
     - 验证 `NpcSandboxPanel` 切换 `"人物关系"` 视图时 `ScrollContainer` 与 6 列 `GridContainer` 存在且不超出 `x <= 1280`；
     - 验证 `npcs_by_id.size() == 31`、`repaired_count == 23` 与正式对话 `"无"` 硬约束依然完好。
   - 运行无头验收：
     ```powershell
     & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --headless --script "res://tests/smoke_test.gd"
     ```
3. **关键场景可视化截图验收（有头快速抓图验证，保存至 `res://tests/.runtime/visual_polish_shots/`，验收后可清理临时脚本）**：
   抓拍并肉眼核对至少以下 10 张对比画面：
   - `ZhiyongHome` 日间 & 夜间（重点检查独立木门 + 独立绿冰柜无接缝 + 柜台/饭桌 2.5D 遮挡）
   - `StreetResidentialB` 人物走过自行车棚/乒乓球台后方的 2.5D 遮挡 + 树冠/晾衣零重影微摆
   - `StreetResidentialA` 花坛特写（无 HUD 冲突、文字清晰）+ 街景多热区单一主焦点不重叠
   - `StreetResidentialA` D7 暴雨日间（水洼湿润冷灰无暖光斑）& D7 夜间（水洼含路灯暖倒影）
   - `NotebookHub` 任务簿（双页避中缝 + 洁净底图 + 黄铜 `×`）、线索墙（2+2 避折痕）、推理台（血渍阶段 2 副标题清晰 + 胶带无血污）、人物档案（9 户地图对齐 + “人物关系” 6 列滚动不溢出）
   - `DialogueOverlay`（无 HUD 杂乱、立绘无缝接对话框）与 `AccusationMenu`（2+2 双页 + 头像暖纸底衬无铜孔穿帮）
4. **625 项历史资产 SHA256 边界锁核对**：
   编写/运行 PowerShell 脚本逐一比对 `开场动画/质检/boundary-before.json` 与 `前端升级/质检/boundary-before.json` 中的全部文件路径与 SHA256，确认 **0 项漂移、0 项误改**。
