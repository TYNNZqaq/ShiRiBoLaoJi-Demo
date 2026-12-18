# 《十日伯劳记》前端升级 · 世界场景层（环境光影 / 近景视差 / 叙事多状态 / 交互签）— Codex 工程执行方案

> **文档定位**：供 **Codex** 在项目根目录直接落地的 Godot `4.7.2`（`gl_compatibility`）工程实施规范，属于「前端整体升级」三件套中的 **Track B1 世界层**（UI 层见 [18_frontend_upgrade_ui_codex_plan.md](./18_frontend_upgrade_ui_codex_plan.md)，美术生产见 [16_frontend_upgrade_art_workflow.md](./16_frontend_upgrade_art_workflow.md)，一键提示词见 [19_frontend_upgrade_codex_prompt.md](./19_frontend_upgrade_codex_prompt.md)）。
> **核心目标**：在 **16 张世界底图 SHA256 只读、零涂改** 的前提下，为 9 个 2D 横版物理场景叠加 **分时段调色层、日夜交叉淡化、近景视差遮挡层、叙事多状态贴片层、动态光束/树影/钨丝灯晕、D7 分层暴雨与水洼倒影、角色环境受光与呼吸微动、复古世界交互签、点击落点与脚步反馈、暖黑转场与入场地点铭牌**，并修正 A 栋花坛热区与特写坐标；全部效果 **正式美术成品优先 + 缺失零报错程序化回退**，`tests/smoke_test.gd` 既有契约 100% 保持。

---

## 1. 架构定位与跨模块兼容契约（执行前必读）

### 1.1 为何全部图层在 `WorldSceneBase` 运行时动态构建（零改 9 个 `.tscn`）
经核查 [scripts/world/WorldSceneBase.gd](../scripts/world/WorldSceneBase.gd) 与 9 个 [scenes/world/*.tscn](../scenes/world/)：
- 9 个场景结构完全同构（`BackgroundDay` / `BackgroundNight` / `RainOverlay(ColorRect)` / `SealOverlay/SealLabel` / `WalkableBounds` / `Hotspots` / `NpcAnchors` / `PlayerZhiyong` / `SceneCamera`），差异只在底图与 `world_kind`；
- 因此本方案 **不修改任何 `scenes/world/*.tscn`**，统一在 `WorldSceneBase._ready()` 中调用新建的 `WorldVisualRig.build(self)` 按 `world_kind` 从 `data/config.json -> "world_visual"` 读取配置并动态挂载新图层；唯一需要改动的场景文件是 [scenes/main/Main.tscn](../scenes/main/Main.tscn) 中 `TransitionLayer/FadeRect` 的颜色（暖黑）。
- 任一配置缺失 / 任一贴图缺失，对应图层自动降级为程序化回退或直接不创建，**世界逻辑、交互、存档与时间推进零依赖新图层**。

### 1.2 保护边界与双态资产回退红线
1. **底图与既有资产只读锁死（Base-Map Immutability Lock）**：
   - 严禁修改、覆盖、重新导出 `res://assets/scenes/*_{day,night}.png`（16 张 `3024×1296`）及 `assets/characters/**`、`assets/ui/**`、`assets/placeholders/**` 任何既有文件；严禁新增任何“底图考据修补/覆盖贴片”（招牌、售货机、监控头、铁轨、二手店门头、楼道墙面等一律不做）。
   - 运行时 **`BackgroundDay.modulate` 与 `BackgroundNight.modulate` 恒为 `Color.WHITE`**（分时段调色通过独立叠加层 `SlotGradeOverlay` 实现，不改底图节点自身颜色）。
   - 若 `前端升级/质检/boundary-before.json`（`reference_sha256` 字段，沿用 `capture_boundary.py` 规范）或 `前端升级/工作流/basemap_sha256_lock.json` 存在，新增测试会逐张比对 16 张世界底图的 SHA256。
2. **原始生产目录保护**：严禁修改 `前端升级/`、`场景/`、`美术/`、`开场/`、`死亡结局/`、`角色驻场/`、`角色基础形象/`、`智勇Sprite_Sheet/` 下源文件；严禁复制外部 `.import`。
3. **正式成品优先 + 缺失优雅回退（Dual-Mode）**：所有新贴图经 `ResourceLoader.exists(path)` 检测；缺失时按第 2 节回退表处理，确保 **无论 16 号美术工作流是否跑完，本方案均可独立编译并通过全部无头测试**。
4. **原型硬约束**：不触碰 `DialogueOverlay.gd` 单字 `"无"`；不改动 `UIManager.has_modal()` 阻断逻辑；不回退 [10_player_npc_clipping_fix_plan.md](./10_player_npc_clipping_fix_plan.md) 防穿模几何（脚底 `-24`、`FootBlocker`、身侧站定、Z-Sort）；`tests/smoke_test.gd` 全程使用 `res://tests/.runtime/smoke_loop.json` 隔离存档。

### 1.3 与 18 号 UI 方案的文件所有权划分（并行执行零冲突）
| 本方案（17 世界层）独占修改 | 18 号 UI 层独占修改 | 双方均 **不得** 修改 |
| :--- | :--- | :--- |
| `scripts/world/WorldSceneBase.gd`、`scripts/entities/{PlayerZhiyong,NpcAnchor,InteractHotspot,GroundContactShadow}.gd`、`scripts/main/Main.gd`、`scenes/main/Main.tscn`（仅 `TransitionLayer`） | `scripts/autoload/UIManager.gd`、`scripts/ui/*.gd`、`scenes/ui/*.tscn`、`assets/ui/atlas_manifest.json` | `scripts/autoload/` 其余单例、`scenes/world/*.tscn`、`assets/scenes/*_{day,night}.png` |
| 新建 `scripts/world/{WorldVisualRig,WorldNarrativeStates,WorldWeatherRig,WorldFallbackTextures}.gd`、`shaders/{character_env_light,world_sunbeam_sway,world_leaf_shadow,world_puddle_ripple,world_lamp_flicker}.gdshader` | 新建 UI Shader / UI 叠层脚本 | — |
| `data/config.json` 顶层新增 `"world_visual"`；在既有 `"scene_grounding"` 内**仅追加** 6 个室内键 | `data/config.json` 顶层新增 `"ui_skin_v2"` 等 UI 键 | 删除或改名任何既有 JSON 键 |
| `tests/smoke_test.gd`：新增 `_test_world_visual_layers()` 并在 `_run_all_tests()` 末尾调用 | `tests/smoke_test.gd`：新增 UI 专项函数 | 删改任何既有断言 |

> 世界交互签贴图（`assets/ui/world_prompts/*.png`）在 `atlas_manifest.json` 中的登记由 16/18 号负责；本方案只按路径读取。**本方案对 `UIManager.gd` 零修改**（转场铭牌通过监听既有信号 `UIManager.scene_changed` 实现，见 5.7）。

### 1.4 对阶段 1 定稿（看板 #25 / #29）的工程化修正（已对照 `smoke_test.gd` 实测核对）
| 阶段 1 表述 | 工程实测冲突 | 本方案修正 |
| :--- | :--- | :--- |
| 夜间 / 雨天 `env_tint` 室内用暖钨丝 `Color(0.96,0.89,0.79)` 写入角色颜色 | `smoke_test.gd:940` 断言 S1（室内）夜间 `heyigang.avatar.modulate == Color(0.76,0.83,0.96)`；`:944` 断言 D7 `== Color(0.84,0.9,0.96)` | **`avatar.modulate` 公式原样保留**（契约色）；分时段调色、暖光源轮廓光 / 补光、呼吸微动全部走 `character_env_light.gdshader` 的 uniform，不触碰 `modulate` |
| NPC 呼吸 `scale.y ±0.8%` Tween | `:891` 断言 `AvatarSprite.scale == ONE * world_height_px/716`；`:1625` 以 `global_scale` 实测鞋底误差 ≤1px | 呼吸改为 **Shader `vertex()` 以脚底为枢轴的顶点缩放**，节点 `scale/position` 恒定；转身挤压同样用 uniform `turn_squash`，`flip_h` 仍在 `_update_appearance()` 内**同步**切换（`:905/:908`） |
| `ForegroundParallax z=1600`、近景雨 `z=1800` | NPC `caption` 契约 `z_index == 1500`（`:902`），近景层若高于 1500 会遮挡头顶文字；`RainOverlay` 根节点必须 `z_index < 0`（`:883`） | 统一 Z 阶梯（见 5.1）：近景视差 `1400`、近景雨 `1420`、交互签 `1500`、封条文字 `2000`；雨粒子作为 `RainOverlay` 子节点并设 `z_as_relative = false` 取绝对 Z，`RainOverlay` 自身保持 `-100` |
| 道口封条贴片挂在 `SealOverlay` 下 `z=1100` | `SealOverlay.z_index` 契约 `> 1500`（`:884`，现为 `2000`），子节点相对 Z 会盖住站在道口前的角色 | 封条贴片移入 `NarrativeStateLayer`（`z=-85`，位于角色身后的轨道区）；`SealOverlay` 只保留 `SealLabel` 文字 |
| 花坛热区移至 `(2080,1080)` | `:1502` 断言 S0 NPC 与全部可达热区距离 ≥130px；`(2080,·)` 可达点距命名站位 `wanqing (2020,1302)` 仅 67px | 花坛热区复用原「商业街 / 医院」的 **x=2160**（该可达点已通过 `:1502`），「商业街 / 医院」移至楼梯通道 `x=2560`（距最近命名站位 `zhou_qingqing` 270px） |
| 室内 `scene_grounding` 收窄至 `y≈1036–1068` | 会使 `:1216-1222`「140px 最窄走廊前后绕行」与 `:1485` 命名坐标精确断言失败 | 室内**不改 `walking_bounds` / `anchor_bounds`**，只追加后墙脚线 `floor_profile`，且脚线 Y **严格 ≤ 1044**（见 3.2）；底部踩入楼板断面问题受 140px 契约约束，列为待策划确认事项，本轮不处理 |

---

## 2. 美术资产接入与回退表

1. **`.gdignore`**：若根目录存在 `前端升级/`，确认其下有空文件 `前端升级/.gdignore`（由 16 号工作流建立；缺失时 Codex 补建空文件）。
2. **复制正式成品**（仅 `.png` 本体；源目录以 16 号文档 `前端升级/成品/` 约定为准，下表按 `前端升级/成品/<运行时相对子目录>/` 镜像映射）。所有成品**写入全新目录**，与既有文件零重名：

| 资产 | 运行时路径 | 规格（以 16 号为准） | 缺失时的回退 |
| :--- | :--- | :--- | :--- |
| 近景视差层 ×6 | `res://assets/scenes/parallax/fg_{street_a,street_b,tram}_{day,night}.png` | `3400×1296` RGBA | `street_a`：复用只读既有 `res://assets/ui/startup/title_foreground_poles.png`（`3024×1296`）等比放大 `1.125` 覆盖；夜间乘 `startup.night_tint`；`street_b` / `tram`：不创建图层 |
| 花坛三态 ×6 | `res://assets/scenes/states/flowerbed_state_{intact,damaged,rain_washed}_{day,night}.png` | 显示尺寸 `520×420`（建议成品 2× 超采样 `1040×840`，运行时按 `display_rect` 缩放） | 不显示贴片，保留 `UIManager` 现有文字状态 |
| 道口封条双态 ×4 | `res://assets/scenes/states/tram_seal_{construction,police_d10}_{day,night}.png` | 显示尺寸 `1280×360` | `WorldFallbackTextures.make_tape_line()`：两条 `Line2D`（宽 `14px`，`GradientTexture1D` 斑马纹：施工 `#e8b923/#1b1714`，D10 `#2f5d9e/#f4f4f4`） |
| 监控双态 ×4 | `res://assets/scenes/states/monitor_state_{broken,repaired}_{day,night}.png` | `160×160` | 不显示 |
| FX 贴图 ×6 | `res://assets/scenes/fx/fx_{sunbeam_wedge,dappled_leaf_mask,tungsten_halo,rain_streak,puddle_ripple_ring,dust_mote}.png` | `512×1024` / `1024×512` / `512×512` / `16×128` / `128×64` / `32×32` | 全部由 `WorldFallbackTextures` 程序化生成：`GradientTexture2D`（线性光束楔、径向灯晕、径向微尘、竖向雨丝）、`NoiseTexture2D + FastNoiseLite(TYPE_CELLULAR)`（树影遮罩）；涟漪由 Shader 程序化绘制无需贴图 |
| 世界交互签 ×6 | `res://assets/ui/world_prompts/{tag_hotspot_kraft_9slice,badge_key_brass_e,pin_distant_glint,marker_npc_story_seal,marker_npc_task_clip,cursor_walk_chalk_ring}.png` | `256×84`（九宫格 `24,16,24,16`）/ `44×44` / `32×32` / `64×64` / `64×64` / `96×48` | 签底：`StyleBoxFlat`（底 `#c9ab7c` α0.94、边 `#5c4431` 2px、圆角 3）；铜章：`StyleBoxFlat` `#9b7a42` 圆角 22 + 文字 `E`；远距钉 / 标记 / 粉笔圈：自绘 `draw_circle` / `draw_arc` |
| 主角正向跑帧（可选） | `res://assets/characters/player/zhiyong_run_front.png` | `2560×448`（8 帧 × `320×448`） | 不注册 `run_front`，沿用现行为 |

3. 复制任何新 PNG 后先执行一次无头导入：
   ```powershell
   & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
   ```

---

## 3. 数据驱动配置

### 3.1 `data/config.json` 顶层新增 `"world_visual"`（坐标均为 `3024×1296` 世界像素，标注 *calibrate* 的由 Codex 对照底图目测微调，但须满足第 6 节断言）

```json
  "world_visual": {
    "version": 1,
    "z": {
      "slot_grade": -95, "lighting_back": -90, "narrative": -85, "rain_far": -60,
      "puddle": -50, "reflection": -45, "ground_feedback": -40,
      "lighting_front": 1350, "foreground": 1400, "rain_near": 1420, "prompt": 1500
    },
    "slot_grade": {
      "1": [0.95, 0.96, 1.0], "2": [1.0, 1.0, 1.0], "3": [1.0, 1.0, 1.0],
      "4": [1.0, 0.96, 0.9], "5": [1.0, 0.94, 0.85]
    },
    "time_crossfade_sec": 0.45,
    "character_shader": {
      "player_foot_local_y": 190.0,
      "npc_foot_local_y": 364.0,
      "breath_amp": 0.008,
      "breath_period_range": [2.8, 3.6],
      "turn_squash_sec": 0.11,
      "rim_width_px": 6.0
    },
    "light_zones": {
      "StreetResidentialA": [
        {"id": "store_bulb", "lamp": [844, 857], "floor_x": 990, "radius": 380, "color": "#ffb969", "rim": 0.55, "fill": 0.10, "slots": [6, 7], "halo_scale": 1.4, "flicker": 0.06}
      ],
      "StreetResidentialB": [
        {"id": "unit_door", "lamp": [1058, 660], "floor_x": 1060, "radius": 340, "color": "#ffd9a0", "rim": 0.40, "fill": 0.06, "slots": [6, 7], "halo_scale": 1.1, "flicker": 0.03},
        {"id": "street_lamp", "lamp": [453, 30], "floor_x": 300, "radius": 420, "color": "#cfe0ff", "rim": 0.30, "fill": 0.04, "slots": [6, 7], "halo_scale": 1.6, "flicker": 0.02}
      ],
      "TramCrossing": [
        {"id": "signal_left", "lamp": [659, 700], "floor_x": 660, "radius": 300, "color": "#ff5a3c", "rim": 0.25, "fill": 0.0, "slots": [6, 7], "halo_scale": 0.6, "flicker": 0.0, "blink_hz": 1.0},
        {"id": "signal_right", "lamp": [2520, 624], "floor_x": 2520, "radius": 300, "color": "#ff5a3c", "rim": 0.25, "fill": 0.0, "slots": [6, 7], "halo_scale": 0.6, "flicker": 0.0, "blink_hz": 1.0}
      ],
      "ZhiyongHome": [
        {"id": "store_bulb", "lamp": [950, 396], "floor_x": 950, "radius": 360, "color": "#ffb969", "rim": 0.45, "fill": 0.08, "slots": [1, 2, 3, 4, 5, 6, 7], "halo_scale": 1.0, "flicker": 0.05},
        {"id": "dining_lamp", "lamp": [1950, 431], "floor_x": 1950, "radius": 380, "color": "#ffc98a", "rim": 0.40, "fill": 0.08, "slots": [6, 7], "halo_scale": 1.1, "flicker": 0.03},
        {"id": "bedside", "lamp": [2560, 635], "floor_x": 2560, "radius": 300, "color": "#ffb36b", "rim": 0.35, "fill": 0.06, "slots": [6, 7], "halo_scale": 0.8, "flicker": 0.02}
      ],
      "GulinHome": [
        {"id": "dining_lamp", "lamp": [726, 455], "floor_x": 726, "radius": 360, "color": "#ffc98a", "rim": 0.40, "fill": 0.08, "slots": [6, 7], "halo_scale": 1.0, "flicker": 0.03},
        {"id": "living_lamp", "lamp": [1535, 455], "floor_x": 1535, "radius": 360, "color": "#ffc98a", "rim": 0.40, "fill": 0.08, "slots": [6, 7], "halo_scale": 1.0, "flicker": 0.03},
        {"id": "crt_tv", "lamp": [1550, 690], "floor_x": 1550, "radius": 260, "color": "#9fc6ff", "rim": 0.20, "fill": 0.0, "slots": [6, 7], "halo_scale": 0.5, "flicker": 0.18}
      ],
      "XuyaHome": [
        {"id": "dining_lamp", "lamp": [741, 490], "floor_x": 741, "radius": 340, "color": "#ffd29a", "rim": 0.35, "fill": 0.06, "slots": [6, 7], "halo_scale": 0.9, "flicker": 0.04},
        {"id": "living_lamp", "lamp": [1539, 455], "floor_x": 1539, "radius": 340, "color": "#ffc98a", "rim": 0.35, "fill": 0.06, "slots": [6, 7], "halo_scale": 0.9, "flicker": 0.04},
        {"id": "bedside", "lamp": [2843, 756], "floor_x": 2800, "radius": 280, "color": "#ffb36b", "rim": 0.30, "fill": 0.05, "slots": [6, 7], "halo_scale": 0.7, "flicker": 0.02}
      ],
      "StairwellA": [
        {"id": "wall_bulb", "lamp": [378, 435], "floor_x": 380, "radius": 420, "color": "#ffbf73", "rim": 0.45, "fill": 0.08, "slots": [1, 2, 3, 4, 5, 6, 7], "halo_scale": 0.9, "flicker": 0.10, "dropout": 0.04},
        {"id": "meter_box", "lamp": [2570, 635], "floor_x": 2570, "radius": 320, "color": "#ffcf8f", "rim": 0.25, "fill": 0.04, "slots": [6, 7], "halo_scale": 0.6, "flicker": 0.05}
      ],
      "StairwellB": "@StairwellA",
      "ZhangRepairShop": [
        {"id": "work_tube", "lamp": [1073, 348], "floor_x": 1073, "radius": 380, "color": "#dfe9ff", "rim": 0.30, "fill": 0.05, "slots": [1, 2, 3, 4, 5, 6, 7], "halo_scale": 1.2, "flicker": 0.08},
        {"id": "desk_bulb", "lamp": [2003, 396], "floor_x": 2003, "radius": 360, "color": "#ffc27a", "rim": 0.40, "fill": 0.06, "slots": [6, 7], "halo_scale": 0.9, "flicker": 0.04}
      ]
    },
    "foreground": {
      "factor": 1.18,
      "camera_center_x": 1512.0,
      "outdoor_only": ["StreetResidentialA", "StreetResidentialB", "TramCrossing"],
      "textures": {
        "StreetResidentialA": "res://assets/scenes/parallax/fg_street_a_%s.png",
        "StreetResidentialB": "res://assets/scenes/parallax/fg_street_b_%s.png",
        "TramCrossing": "res://assets/scenes/parallax/fg_tram_%s.png"
      },
      "fallback_street_a": "res://assets/ui/startup/title_foreground_poles.png",
      "closeup_fade_sec": 0.25
    },
    "sunlight": {
      "StreetResidentialA": {"beams": [[2050, -60, 900, 1180, -18.0]], "leaf_rect": [1500, 0, 1300, 900], "dust_rect": [1900, 200, 900, 900], "slots": [1, 2, 3, 4, 5]},
      "StreetResidentialB": {"beams": [[2300, -60, 800, 1100, -14.0]], "leaf_rect": [1900, 0, 1124, 1100], "dust_rect": [2000, 200, 900, 900], "slots": [1, 2, 3, 4, 5]},
      "TramCrossing": {"beams": [[80, -60, 700, 1000, 16.0]], "leaf_rect": [0, 0, 900, 800], "dust_rect": [100, 200, 800, 800], "slots": [1, 2, 3, 4, 5]},
      "ZhiyongHome": {"beams": [[2640, 380, 360, 520, 12.0]], "dust_rect": [2300, 400, 600, 600], "slots": [2, 3, 4, 5]},
      "GulinHome": {"beams": [[1440, 450, 260, 520, 10.0], [2600, 400, 300, 560, 12.0]], "dust_rect": [1400, 450, 1500, 550], "slots": [2, 3, 4, 5]},
      "XuyaHome": {"beams": [[1440, 450, 260, 520, 10.0], [2590, 420, 260, 560, 12.0]], "dust_rect": [1400, 450, 1450, 550], "slots": [2, 3, 4, 5]}
    },
    "narrative_states": {
      "flowerbed": {
        "world_kind": "StreetResidentialA",
        "display_rect": [1850, 775, 520, 420],
        "texture": "res://assets/scenes/states/flowerbed_state_%s_%s.png",
        "rules": [
          {"state": "intact", "day_max": 3},
          {"state": "damaged", "day_min": 4, "day_max": 6},
          {"state": "rain_washed", "day_min": 7}
        ]
      },
      "tram_seal": {
        "world_kind": "TramCrossing",
        "display_rect": [1050, 680, 1280, 360],
        "texture": "res://assets/scenes/states/tram_seal_%s_%s.png",
        "rules": [
          {"state": "construction", "day_max": 9},
          {"state": "police_d10", "day_min": 10}
        ],
        "fallback_tape_y": [930, 975],
        "fallback_tape_x": [1050, 2330]
      },
      "monitor": {
        "world_kind": "ZhiyongHome",
        "display_rect": [1160, 640, 160, 160],
        "texture": "res://assets/scenes/states/monitor_state_%s_%s.png",
        "rules": [
          {"state": "broken", "flag_true": "monitor_broken"},
          {"state": "repaired", "flag_true": "zhang_repaired_monitor"}
        ]
      }
    },
    "rain": {
      "outdoor_tint": [0.12, 0.2, 0.3, 0.28],
      "outdoor": ["StreetResidentialA", "StreetResidentialB", "TramCrossing"],
      "far": {"amount": 140, "lifetime": 0.9, "angle_deg": -14.0, "speed": [1500, 1900], "alpha": 0.32},
      "near": {"amount": 36, "lifetime": 0.55, "angle_deg": -14.0, "speed": [2300, 2800], "alpha": 0.22, "scale": 2.2},
      "eaves": {
        "StreetResidentialA": [[330, 700, 1590, 700]],
        "StreetResidentialB": [[650, 582, 1262, 582]]
      },
      "windows": {
        "ZhiyongHome": [[2669, 423, 174, 363]],
        "GulinHome": [[1444, 461, 196, 227], [2608, 408, 272, 371], [1784, 514, 113, 363]],
        "XuyaHome": [[1444, 454, 196, 234], [2593, 423, 144, 378], [1784, 499, 113, 393]],
        "ZhangRepairShop": [[2623, 506, 129, 167]],
        "StairwellA": [[96, 300, 100, 760]],
        "StairwellB": [[96, 300, 100, 760]]
      },
      "puddles": {
        "StreetResidentialA": [[800, 1214, 460, 74, "store_bulb"], [1660, 1222, 260, 60, ""]],
        "StreetResidentialB": [[900, 1226, 600, 70, "unit_door"]],
        "TramCrossing": [[900, 1236, 1200, 58, ""]]
      },
      "reflection_alpha": 0.18,
      "reflection_scale_y": -0.45
    },
    "footsteps": {
      "frames_run_side": [1, 5],
      "dust_color": "#cbb89a", "dust_alpha": 0.35,
      "splash_color": "#a9c3d6", "splash_alpha": 0.5,
      "shadow_width_pulse": [76.0, 66.0],
      "indoor_dust": false
    },
    "prompts": {
      "tag_texture": "res://assets/ui/world_prompts/tag_hotspot_kraft_9slice.png",
      "tag_margins": [24, 16, 24, 16],
      "badge_texture": "res://assets/ui/world_prompts/badge_key_brass_e.png",
      "glint_texture": "res://assets/ui/world_prompts/pin_distant_glint.png",
      "story_marker": "res://assets/ui/world_prompts/marker_npc_story_seal.png",
      "task_marker": "res://assets/ui/world_prompts/marker_npc_task_clip.png",
      "chalk_ring": "res://assets/ui/world_prompts/cursor_walk_chalk_ring.png",
      "caption_ink": "#30291f",
      "glint_range": [330.0, 900.0],
      "chalk_ring_sec": 0.35
    },
    "flowerbed_closeup": {"center": [2140, 960], "zoom": 1.45, "sec": 0.45},
    "transition": {
      "fade_color": [0.055, 0.045, 0.035],
      "entry_push_zoom_mul": 1.03,
      "entry_push_sec": 0.5,
      "stamp_rect": [660, 176, 600, 70],
      "stamp_hold_sec": 0.9,
      "stamp_fade_sec": 0.5,
      "location_stamps": {
        "S0": "A栋前街", "S1": "智勇家 · 小卖部", "S2": "智勇家 · 里屋", "S3": "A栋前街 · 花坛",
        "S4": "许雅家", "S5": "顾琳家", "S6": "B栋前院", "S7": "A栋前街 · 商业街口",
        "S8": "轻轨道口", "S9": "轻轨道口", "S10": "A栋单元楼道", "S11": "B栋单元楼道", "S12": "张师傅家电维修"
      }
    }
  },
```
> `"StairwellB": "@StairwellA"` 表示引用 A 栋配置（`WorldVisualRig._resolve_ref()` 解析）。JSON 数组数字解析为 `float`，读取整数（时段、天数）时一律 `int()`。

### 3.2 `"scene_grounding"` 仅追加 6 个室内键（只加后墙脚线，不改行走带）
```json
    "ZhiyongHome":     {"floor_profile": [[200, 1040], [2820, 1040]]},
    "GulinHome":       {"floor_profile": [[280, 1040], [2740, 1040]]},
    "XuyaHome":        {"floor_profile": [[280, 1040], [2740, 1040]]},
    "ZhangRepairShop": {"floor_profile": [[260, 1040], [2760, 1040]]},
    "StairwellA":      {"floor_profile": [[200, 1036], [2820, 1036]]},
    "StairwellB":      {"floor_profile": [[200, 1036], [2820, 1036]]}
```
- **不写 `anchor_bounds` / `spawn_anchor_y` / `spawn_overrides`**：`_sync_walkable_bounds()` 继续使用各 `.tscn` 的 `WalkableBounds`，`apply_spawn_point()` 的 `spawn_anchor_y` 读取在缺键时回落原值；
- 脚线值 Codex 可按底图后墙踢脚线目测下调，但 **必须 ≤ 1044**：`clamp_character_to_ground()` 会把 `position.y` 抬到 `floor_y + 24`，GulinHome 走廊测试的后侧绕行需要 `pos.y ≤ 1070`（NPC `y=1090`，两枚脚底胶囊半径 9），且所有室内命名站位 `y ≥ 1092`（`:1485` 要求精确不被夹改）。

### 3.3 `WorldSceneBase.refresh_interactions()` 两处热区坐标修正（仅 `StreetResidentialA`）
```gdscript
_hotspot("花坛 · 放大检查", Vector2(2160, 1040), {"kind": "flowerbed"})          # 原 (1680, 1060)，对准真实石砌花坛
_hotspot("商业街 / 医院", Vector2(2560, 900), {"kind": "location", "scene_id": "S7"})  # 原 (2160, 960)，移至楼梯通道
```
`set_flowerbed_closeup(active)` 改读 `world_visual.flowerbed_closeup`：激活时相机 `position → (2140, 960)`、`zoom → 1.45`（替代 `(1480, 960)` / `2.2`），退出时回 `(clampf(player.x,1152,1872), 648)` / `0.833333`；`closeup_active` 语义不变。

---

## 4. 着色器（全部 `canvas_item`，不使用 `hint_screen_texture` / `BackBufferCopy` / `instance uniform`）

### 4.1 `shaders/character_env_light.gdshader`（主角与 NPC 共用；默认 uniform = 恒等，不挂也零差异）
```glsl
shader_type canvas_item;

uniform vec4 grade_tint : source_color = vec4(1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.725, 0.41, 1.0);
uniform float rim_strength : hint_range(0.0, 1.5) = 0.0;
uniform float rim_dir = 1.0;            // UV 空间方向：+1 取右侧邻点，-1 取左侧（已考虑 flip_h）
uniform float rim_width_px : hint_range(0.0, 16.0) = 6.0;
uniform float fill_strength : hint_range(0.0, 1.0) = 0.0;
uniform float breath_amp : hint_range(0.0, 0.03) = 0.0;
uniform float breath_speed = 2.0;
uniform float breath_phase = 0.0;
uniform float foot_local_y = 364.0;     // 精灵局部坐标中的脚底 Y（NPC 364 / 主角 190）
uniform float turn_squash : hint_range(0.2, 1.0) = 1.0;

void vertex() {
	float k = 1.0 + breath_amp * sin(TIME * breath_speed + breath_phase);
	VERTEX.y = foot_local_y + (VERTEX.y - foot_local_y) * k;
	VERTEX.x *= turn_squash;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec4 c = tex * COLOR;               // COLOR 已含节点 modulate（契约色原样生效）
	c.rgb *= grade_tint.rgb;
	if (rim_strength > 0.001 || fill_strength > 0.001) {
		float neighbor = texture(TEXTURE, UV + vec2(rim_dir * rim_width_px, 0.0) * TEXTURE_PIXEL_SIZE).a;
		float edge = clamp(tex.a - neighbor, 0.0, 1.0);
		c.rgb += rim_color.rgb * edge * rim_strength * tex.a;
		c.rgb = mix(c.rgb, c.rgb * rim_color.rgb * 1.15, fill_strength * tex.a);
	}
	COLOR = c;
}
```
- `preload` 一次 `Shader`，每个角色 `ShaderMaterial.new()` 并赋同一 `shader`（单场景 ≤10 个角色，避免运行期重复编译）；
- `rim_dir = signf(lamp.x - actor.x) * (-1.0 if sprite.flip_h else 1.0)`。

### 4.2 `shaders/world_sunbeam_sway.gdshader`（光束 · 加色）
```glsl
shader_type canvas_item;
render_mode blend_add;
uniform vec4 beam_color : source_color = vec4(1.0, 0.86, 0.6, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.32;
uniform float sway_amp = 0.012;
uniform float sway_speed = 0.35;
uniform float breath_hz = 0.22;
void fragment() {
	vec2 uv = UV;
	uv.x += sin(TIME * sway_speed + uv.y * 6.2831) * sway_amp;
	float a = texture(TEXTURE, uv).a;
	float breath = 0.82 + 0.18 * sin(TIME * breath_hz * 6.2831);
	COLOR = vec4(beam_color.rgb, a * intensity * breath);
}
```

### 4.3 `shaders/world_leaf_shadow.gdshader`（树影 · 乘色压暗）
```glsl
shader_type canvas_item;
render_mode blend_mul;
uniform vec4 shadow_color : source_color = vec4(0.62, 0.56, 0.5, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.35;
uniform float sway_amp = 0.006;
uniform float sway_speed = 0.6;
void fragment() {
	vec2 uv = UV + vec2(sin(TIME * sway_speed + UV.y * 9.0), cos(TIME * sway_speed * 0.8 + UV.x * 7.0)) * sway_amp;
	float m = texture(TEXTURE, uv).r * texture(TEXTURE, uv).a;
	COLOR = mix(vec4(1.0), vec4(shadow_color.rgb, 1.0), clamp(m * strength, 0.0, 1.0));
}
```

### 4.4 `shaders/world_puddle_ripple.gdshader`（水洼暖光倒影 + 程序化雨滴涟漪 · 加色，纯局部 UV）
```glsl
shader_type canvas_item;
render_mode blend_add;
uniform vec4 glow_color : source_color = vec4(1.0, 0.72, 0.41, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.45;
uniform float ripple_density = 9.0;
uniform float ripple_speed = 1.6;
uniform float ripple_strength = 0.018;
uniform float edge_feather : hint_range(0.01, 0.5) = 0.22;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 cell = floor(UV * ripple_density);
	vec2 local = fract(UV * ripple_density) - 0.5;
	float t = fract(TIME * ripple_speed * 0.25 + hash(cell));
	float ring = smoothstep(0.06, 0.0, abs(length(local * vec2(1.0, 2.2)) - t * 0.5)) * (1.0 - t);
	vec2 uv = UV + normalize(local + vec2(0.0001)) * ring * ripple_strength;
	float a = texture(TEXTURE, uv).a;
	float f = smoothstep(0.0, edge_feather, UV.x) * smoothstep(0.0, edge_feather, 1.0 - UV.x)
		* smoothstep(0.0, edge_feather, UV.y) * smoothstep(0.0, edge_feather, 1.0 - UV.y);
	COLOR = vec4(glow_color.rgb, clamp((a * intensity + ring * 0.12) * f, 0.0, 1.0));
}
```

### 4.5 `shaders/world_lamp_flicker.gdshader`（钨丝灯 / 灯管 / CRT 光晕呼吸 · 加色）
```glsl
shader_type canvas_item;
render_mode blend_add;
uniform vec4 glow_color : source_color = vec4(1.0, 0.78, 0.48, 1.0);
uniform float base_intensity = 0.5;
uniform float flicker_amount = 0.06;
uniform float flicker_hz = 9.0;
uniform float dropout = 0.0;
uniform float blink_hz = 0.0;           // >0 时为道口信号灯交替闪烁
uniform float seed = 0.0;
float h(float n) { return fract(sin(n) * 43758.5453); }
void fragment() {
	float a = texture(TEXTURE, UV).a;
	float slow = 0.5 + 0.5 * sin(TIME * 1.3 + seed);
	float fast = h(floor(TIME * flicker_hz) + seed);
	float drop = step(1.0 - dropout, h(floor(TIME * 3.0) + seed * 7.0));
	float blink = blink_hz > 0.0 ? step(0.5, fract(TIME * blink_hz + seed)) : 1.0;
	float k = base_intensity * (1.0 - flicker_amount * (slow * 0.5 + fast * 0.5)) * (1.0 - drop * 0.6) * blink;
	COLOR = vec4(glow_color.rgb, a * k);
}
```
> 室内剖面外框暖黑柔暗不需 Shader：`GradientTexture2D`（径向，中心透明→四周 `#0e0b09` α0.35）+ `CanvasItemMaterial.blend_mode = BLEND_MODE_MIX` 的 `Sprite2D` 置于 `lighting_back` 层，仅室内 6 场景、仅夜间。

---

## 5. 节点结构与实现规范

### 5.1 统一 Z 阶梯（运行时由 `WorldVisualRig` 创建；所有新图层 `z_as_relative = false`）
```text
<WorldKind> (Node2D, WorldSceneBase)
├─ BackgroundDay / BackgroundNight      z=-100   modulate 恒为 WHITE（只读底图）
├─ RainOverlay (ColorRect)              z=-100   根节点 color.a=0，作容器；visible 仍 = is_rain_day()
│  ├─ OutdoorRainTint (ColorRect)       相对 0   Color(0.12,0.2,0.3,0.28)，仅室外可见
│  ├─ RainFar (CPUParticles2D)          绝对 -60 仅室外
│  ├─ RainNear (CPUParticles2D)         绝对 1420 仅室外
│  ├─ EaveDrips_<i> (CPUParticles2D)    绝对 1420 仅配置了 eaves 的室外场景
│  └─ WindowRainClip_<i> (Control, clip_contents) 绝对 -88  仅室内：冷天光渐变 + 窗内落雨粒子
├─ SlotGradeOverlay (ColorRect 3024×1296, CanvasItemMaterial BLEND_MODE_MUL)  z=-95  仅日间
├─ TimeCrossfadeSnapshot (Sprite2D, 瞬态)                                       z=-94  同场景换时段时淡出
├─ LightingFXBack (Node2D)              z=-90    树影乘色层、室内外框柔暗
├─ NarrativeStateLayer (Node2D)         z=-85    FlowerbedState / TramSealState / MonitorState
├─ PuddleLayer (Node2D)                 z=-50    仅 D7 室外
├─ GroundFeedbackLayer (Node2D)         z=-40    ChalkRing、FootstepPool
├─ Hotspots (z=500) / NpcAnchors / PlayerZhiyong  角色 z = roundi(foot_y)（约 996–1304，契约不变）
│    └─ 角色子节点 WetReflection        绝对 -45
├─ LightingFXFront (Node2D)             z=1350   光束（加色）、浮尘粒子、灯晕
├─ ForegroundParallax (Node2D)          z=1400   仅室外 3 场景
├─ [交互签 caption / prompt / tag / glint / marker]  绝对 1500（NpcAnchor caption 契约值）
└─ SealOverlay / SealLabel              z=2000   契约 > 1500，仅保留文字
```

### 5.2 `WorldSceneBase.gd` 改动
1. `_ready()`：在 `_sync_walkable_bounds()` 之后、`_on_time_changed(...)` 之前，执行
   `visual_rig = preload("res://scripts/world/WorldVisualRig.gd").new(); add_child(visual_rig); visual_rig.build(self)`；
   并将 `$Hotspots`、`$NpcAnchors` 的 `child_entered_tree` 连接到 `visual_rig.on_actor_added`（注意 `child_entered_tree` 早于子节点 `_ready()`，须在 `on_actor_added` 内延后至 `ready` 完成后再绑定材质与倒影，见 5.3），同时在 `refresh_interactions()` 生成完所有 `NpcAnchor` 的末尾调用一次 `visual_rig.sync_all_actors()` 确保首帧立即就绪。
2. `_on_time_changed(day, slot, night)`：**第 0 帧立即**设置 `BackgroundDay.visible = not night`、`BackgroundNight.visible = night`、`RainOverlay.visible = TimeSystem.is_rain_day()`（契约 `:375/:479/:482`），随后 `visual_rig.on_time_changed(day, slot, night, _first_time_apply)`：
   - 非首次且昼夜发生切换时，创建 `TimeCrossfadeSnapshot`（旧可见底图纹理，`modulate.a=1`），`0.45s` 淡出后 `queue_free()`；
   - 刷新 `SlotGradeOverlay`（日间按 `slot_grade[slot]`，全 1.0 时 `visible=false`；夜间 `visible=false`）；
   - 刷新叙事状态、雨层、水洼、光束 / 灯晕可见性。
3. `_physics_process()`：保留原有相机跟随与封条逻辑，追加 `visual_rig.update_frame(camera)`：
   - **视差（必须按缩放后实际显示宽高计算）**：设 `ForegroundParallax` 下的 `ForegroundSprite`（`Sprite2D, centered = false`）实际显示尺寸为 `display_w = fg_sprite.texture.get_width() * fg_sprite.scale.x`、`display_h = fg_sprite.texture.get_height() * fg_sprite.scale.y`（正式图 `3400×1296`、`scale=1.0`；`S0` 回退图 `3024×1296`、`scale=1.125` → `display_w=3402.0, display_h=1458.0`），则：
     `ForegroundParallax.position = Vector2(-(camera.position.x - 1512.0) * (factor - 1.0) - (display_w - 3024.0) * 0.5, -(display_h - 1296.0) * 0.5)`；
   - **角色受光**：对 `player` 与每个 `NpcAnchor` 计算当前时段生效的 `light_zones` 中最强一项：`s = zone.rim * (1.0 - smoothstep(r*0.35, r, absf(actor.x - zone.floor_x)))`，写入 `rim_strength / fill_strength / rim_color / rim_dir`；日间同时写入 `grade_tint = slot_grade[slot]`（夜间 `grade_tint = WHITE`）；
   - **倒影**：D7 且角色脚底位于某水洼矩形内时 `WetReflection.visible = true`。
4. `set_flowerbed_closeup(active)`：按 3.3 新坐标；同时 `visual_rig.set_closeup(active)` → `ForegroundParallax` 在 `0.25s` 内 Tween `modulate:a` 至 `0.0` / `1.0`，并 `kill` 进行中的入场推镜 Tween。
5. 新增 `play_entry_push()`：`camera.zoom = 0.833333 * 1.03` → `0.5s` Sine-Out 回到 `0.833333`（`closeup_active` 时跳过）。

### 5.3 `scripts/world/WorldVisualRig.gd`（新建，`extends Node`）
- `build(world)`：读 `GameConfig.config_data.get("world_visual", {})`，空字典时直接 `return`（全部退回现状）；按 5.1 依次创建图层；所有贴图走 `_tex(path, fallback_callable)`：`ResourceLoader.exists(path)` 为真则 `load`，否则调用 `WorldFallbackTextures` 对应工厂或返回 `null`（返回 `null` 时不创建该节点）。同时对 `world.player` 调用 `on_actor_added(world.player)`。
- 光束：每条 `beams` 项 `[x, y, w, h, rot_deg]` 生成 `Sprite2D`（`fx_sunbeam_wedge`，`world_sunbeam_sway`），挂 `LightingFXFront`；`leaf_rect` 生成 `Sprite2D`（`fx_dappled_leaf_mask`，`world_leaf_shadow`）挂 `LightingFXBack`；`dust_rect` 生成 `CPUParticles2D`（`amount 24`、`lifetime 6.0`、`gravity (0,-4)`、`initial_velocity 6–14`、`scale 1.5–3.5`、颜色 `#ffe2a8` α0.45、`texture = fx_dust_mote`），只在 `sunlight.slots` 内可见。
- 灯晕：每个 `light_zones` 项在 `lamp` 处生成 `LampHalo_<id>`（`Sprite2D`，`fx_tungsten_halo`，`scale = halo_scale`，`world_lamp_flicker`：`glow_color=color`、`flicker_amount=flicker`、`dropout`、`blink_hz`、`seed=hash(id)`），挂 `LightingFXFront`，只在 `slots` 内可见。
- 视差：仅 `foreground.outdoor_only` 场景；若正式图 `texture % ("day"|"night")` 存在则 `scale = Vector2.ONE`；缺失时仅 `StreetResidentialA` 加载 `fallback_street_a`（`title_foreground_poles.png`）并设 `scale = Vector2(1.125, 1.125)`（夜间乘 `startup.night_tint`），`StreetResidentialB` 与 `TramCrossing` 不创建 `ForegroundParallax` 节点。
- **`on_actor_added(node)` 与 `_bind_actor(node)`（严格规避 `child_entered_tree` 早于 `_ready()` 的生命周期陷阱）**：
  - Godot 4 中 `add_child(anchor)` 触发 `child_entered_tree` 时，`anchor._ready()` **尚未执行**（此时 `anchor.uses_idle_texture` 仍为 `false`、`@onready avatar` 为 `null`、`AvatarSprite.scale` 未计算）。
  - 因此 `on_actor_added(node)` 必须判断：若 `not node.is_node_ready()`，则 `node.ready.connect(_bind_actor.bind(node), CONNECT_ONE_SHOT)`；否则直接调用 `_bind_actor(node)`。
  - `_bind_actor(node)` 以 `if not is_instance_valid(node) or node.has_meta("_visual_rig_bound"): return` 保证幂等，标记 `node.set_meta("_visual_rig_bound", true)` 后：对 `PlayerZhiyong` 的 `AnimatedSprite2D` 及 `NpcAnchor` 的 `AvatarSprite`（此时 `uses_idle_texture` 已在 `_ready()` 中完成赋值，仅 `uses_idle_texture == true` 时挂载）赋 `character_env_light` `ShaderMaterial`；NPC 写入 `breath_amp`、`breath_speed = TAU / randf_range(2.8, 3.6)`（`seed(hash(npc_id))` 保证确定性）、`breath_phase`；创建 `WetReflection`（主角为共享 `sprite_frames` 的 `AnimatedSprite2D` 并同步 `animation/frame/flip_h`，NPC 为共享纹理的 `Sprite2D`），`modulate.a = 0.18`、`scale.y` 取原 `scale.y * -0.45`、脚底对齐、默认隐藏；最后立即对该角色执行一次受光 uniform 计算，确保实例化当帧材质与 `rim_strength` 已生效。

### 5.4 `scripts/world/WorldNarrativeStates.gd` 与 `WorldWeatherRig.gd`（新建）
- **叙事状态**：`resolve_state(def) -> String`：
  - `day_min` / `day_max` 规则与 `TimeSystem.current_day` 匹配，首个命中即返回；
  - `flag_true` 规则用 `LoopSaveManager.get_flag(key, false)`；无命中返回 `""`（隐藏）；
  - 节点 `FlowerbedState` / `TramSealState` / `MonitorState`（`Sprite2D`，`centered=false`，按 `display_rect` 设置 `position` 与 `scale = rect_size / texture_size`），并在节点上保存 `set_meta("state", state)` 供测试读取；日间节点 `modulate = slot_grade`，夜间 `WHITE`；
  - 道口贴片缺失时改建 `TramSealTape`（两条 `Line2D`，见第 2 节），同样保存 `state`。
  - 刷新时机：`_on_time_changed`、`TaskManager.event_completed`、`refresh_interactions()` 末尾。
- **天气**：`apply(world, rain: bool, indoor: bool)`：
  - `RainOverlay.color.a = 0.0`（只在 `build` 时设一次）；
  - 室外：`OutdoorRainTint.visible = rain`，`RainFar` / `RainNear` / `EaveDrips_*` 的 `emitting = rain`；
  - 室内：`OutdoorRainTint.visible = false`，`WindowRainClip_<i>.visible = rain`（每个窗洞一个 `Control`，`clip_contents = true`，内含冷天光 `GradientTexture2D` 竖向渐变 `#7f9bb5` α0.35→0 与 `CPUParticles2D` 落雨 `amount 18`）；
  - 水洼：D7 室外按 `puddles` 生成 `Puddle_<i>`（`Sprite2D`，纹理拉伸为 `fx_tungsten_halo`，`world_puddle_ripple`；若该水洼绑定了 light zone id，`glow_color` 取该灯色，否则取冷色 `#9fb7cc`、`intensity 0.2`）。

### 5.5 `PlayerZhiyong.gd` 改动
1. `_ready()`：若 `zhiyong_run_front.png` 存在，`_add_animation(frames, "run_front", path, 0, 8, 12.0)`；`idle(6)` / `run_side(8)` / `run_back(8)` 不变（契约 `:372-374`）。
2. `_physics_process()` 动画选择：在原表达式基础上，当 `direction.y > 0.35 and absf(direction.x) < 0.5 and sprite_frames.has_animation("run_front")` 时播放 `run_front`；其余分支一字不改。
3. 新增 `signal footstep(foot_global: Vector2)`、`signal auto_approach_started(target_global: Vector2)`：
   - `sprite.frame_changed` → 若当前为 `run_side` 且 `frame in footsteps.frames_run_side` 发 `footstep(Vector2(global_position.x, get_foot_y()))`；
   - `move_to_and_interact()` 成功设置目标后发 `auto_approach_started(get_approach_position(target))`。
4. 新增 `apply_env_tint()`（由 `WorldVisualRig` 每次时段变化调用）：`sprite.modulate` 采用与 `NpcAnchor._update_appearance()` **完全相同**的公式（夜间 `Color(0.76,0.83,0.96)`，D7 再乘 `Color(0.84,0.9,0.96)`），修复主角夜间纯白发亮；`GroundContactShadow` 不受影响。
5. `CollisionShape2D`（胶囊 `height 56`、`position.y -24`）与 `FOOT_OFFSET_Y` 不改（契约 `:1619`）。

### 5.6 `NpcAnchor.gd` / `GroundContactShadow.gd` 改动
- `NpcAnchor._update_appearance()`：`avatar.modulate` 计算**原样保留**；朝向变化时 `flip_h` **立即**赋值，同时若材质存在则 Tween `turn_squash`：`1.0 → 0.86 → 1.0`（共 `0.11s`）；
- 头顶标记：`payload.kind == "event"` → `StoryMarker`，`== "task"` → `TaskMarker`（`Sprite2D` 或回退自绘，`position.y = caption_base_y - 84`，`z_index 1500` 绝对），玩家进入 `INTERACTION_RADIUS` 时隐藏（避免与 caption 重叠）；
- `GroundContactShadow.gd`：新增 `pulse(width_from, width_to, sec)`：Tween `shadow_width` 并 `queue_redraw()`；**节点 `position` 不变**（契约 `:1617/:1630`）。`WorldVisualRig` 收到 `footstep` 时调用 `player.get_node("GroundContactShadow").pulse(76, 66, 0.12)` 后回弹，并在 `GroundFeedbackLayer/FootstepPool`（4 个 `one_shot` `CPUParticles2D` 轮换）于脚底发射尘雾（室外晴天）或水花（D7 室外），室内不发射。

### 5.7 `InteractHotspot.gd` 改动（世界交互签）
1. `caption` / `prompt` / `interaction_icon` 统一 `z_as_relative = false`、`z_index = world_visual.z.prompt (1500)`（与 `NpcAnchor` 契约一致，避免被近景层遮挡）。
2. 新建 `CaptionTag`（`NinePatchRect`，`patch_margin` 取 `tag_margins`；纹理缺失时用 `Panel` + `StyleBoxFlat` 回退），尺寸 = `caption` 文字最小尺寸 + `(28, 14)` 内边距，居中于 `caption` 后方，`z_index 1499` 绝对；**每帧与 `caption.visible`、`caption.modulate.a` 同步**（契约 `:391/:392` 只读 `caption.visible`，语义不变）。有签底时 `caption` 字色改为 `caption_ink #30291f`，阴影改 `#f4e4c1` 1px。
3. `prompt`：保留节点与文本 `"[ E ] / 点击"`，补 `font_color #fff1d3` + `font_outline_color #1a120e`（`outline_size 4`）修复暗处不可读；左侧增 `BadgeE`（铜章纹理或回退）；`NpcAnchor` 中 `prompt.position.y + size.y <= caption_base_y + 2` 的契约（`:1631`）保持——`BadgeE` 与 `prompt` 同行不改其 `position/size`。
4. 远距微光钉 `DistantGlint`（`Sprite2D` / 回退自绘 `r=7` 暖金圆 `#e8c27a`）：玩家距离位于 `glint_range [330, 900]` 且无模态时显示，`modulate.a = 0.35 + 0.25 * sin(t*2.4)`；进入 330 内隐藏。
5. 鼠标点击：`move_to_and_interact` 触发后 `WorldVisualRig` 在 `auto_approach_started` 的落点生成 `ChalkRing`（`0.35s` 由 `scale 1.25→0.85`、`alpha 0.9→0` 收缩后释放）。

### 5.8 `Main.gd` / `Main.tscn` 改动（暖黑转场与入场铭牌，`UIManager.gd` 零修改）
1. `Main.tscn`：`TransitionLayer/FadeRect.color = Color(0.055, 0.045, 0.035, 0)`（`UIManager.change_world_scene()` 只 Tween `color:a`，RGB 自然保持暖黑）。
2. `Main.tscn`：在 `TransitionLayer` 下新增 `LocationStamp`（`Control`，`mouse_filter = 2`，`visible = false`）→ `StampTag`（签底，复用 `tag_hotspot_kraft_9slice` 或 `StyleBoxFlat` 回退）+ `LocationStampLabel`（`Label`，思源宋体 `UIManager.get_dialogue_font("important")` 30px，`#30291f`）。
3. `Main.gd._ready()`：连接 `UIManager.scene_changed`；回调中 **仅当 `$TransitionLayer/FadeRect.color.a >= 0.5`**（即玩家主动走门、处于暖黑幕中）时：
   - `LocationStampLabel.text = "%s  ·  %s" % [location_stamps[scene_id], time_rules.slot_labels[str(slot)]]`；
   - `LocationStamp` 立即可见，`hold 0.9s` 后 `0.5s` 淡出并隐藏；
   - 调用 `current_world.play_entry_push()`。
   > 测试与强制事件直接调用 `main.change_world_scene()` 时幕布 α=0，不会出现铭牌或推镜，零干扰既有断言。

---

## 6. `tests/smoke_test.gd` 自动化验收方案

### 6.1 既有契约保护清单（本方案逐条满足，Codex 不得修改这些断言）
| 行号 | 契约 | 本方案保障方式 |
| :--- | :--- | :--- |
| `:372-374` | 主角 `idle 6 / run_side 8 / run_back 8` 帧 | `run_front` 为可选新增动画 |
| `:375 / :479` | 切场 / 换时段首帧 `BackgroundDay/Night.visible` | 第 0 帧立即设置，交叉淡化由独立快照节点完成 |
| `:391-392` | 热区 `caption.visible` 远隐近显 | `CaptionTag` 只跟随，不改 `caption` 显隐逻辑 |
| `:397-401` | `SealOverlay/SealLabel` 远隐近显（`TRAM_SEAL_POS (2050,1030)`） | `SealOverlay` 只保留文字，封条贴片移入 `NarrativeStateLayer` |
| `:454-458` | 花坛特写 `closeup_active` 开 / 关 | 仅改相机目标值 |
| `:482` | D7 `RainOverlay.visible` | 根节点保留并作为容器 |
| `:883-885` | 背景 / 雨层 `z<0`、`SealOverlay.z>1500`、主角脚底 Z-Sort | 见 5.1 Z 阶梯 |
| `:890-892 / :1625` | `AvatarSprite` 纹理、`scale`、`position`、实测鞋底 ≤1px | 呼吸 / 挤压只在 Shader 顶点阶段 |
| `:901-902 / :1631` | NPC caption 位于头顶、`z_index 1500` 绝对、`prompt.modulate == WHITE`、提示不压鞋底 | 不改 `caption/prompt` 几何与 `modulate` |
| `:905 / :908` | 靠近时 `flip_h` 同步朝向 | `flip_h` 同步赋值，挤压另走 uniform |
| `:940 / :944` | 夜间 / 雨天 `avatar.modulate` 契约色，`anchor.modulate == WHITE` | 公式原样，受光走 Shader |
| `:1216-1222 / :1485 / :1491` | 140px 走廊绕行、命名坐标精确、站定点在行走带 | 室内只加 ≤1044 的后墙脚线，`walking_bounds` 不变 |
| `:1502` | S0 NPC 距全部可达热区 ≥130px | 花坛取 `x=2160`（原已通过的可达点），商业街移至 `x=2560` |
| `:1615-1650` | 室外脚底 `[1200,1280]`、接触阴影同位、胶囊 `56 / -24`、花坛 / 楼梯 / 球台投影约束 | 室外 `scene_grounding` 零改动，阴影只改宽度 |

### 6.2 新增 `_test_world_visual_layers()`（在 `_run_all_tests()` 的 `_test_death_ending_animation()` 之后、`failures.is_empty()` 判断之前 `await` 调用）
前置：`ui_mgr.close_all()`、`ui_mgr.main = null`、`demo_day_guard.set_lock_override(false)`（结束时 `clear_lock_override()`）、`save_mgr.restart_loop("world_visual")`；场景实例化方式同 `_test_actor_ground_contact()`（`load("res://scenes/world/<kind>.tscn").instantiate()` 加入 `root`，测试后 `queue_free()` 并等待 2 帧）。
1. **配置与底图锁**：`config_mgr.get_section("world_visual")` 非空且 `version == 1`；若 `前端升级/质检/boundary-before.json`（读取 `reference_sha256`）或 `前端升级/工作流/basemap_sha256_lock.json` 存在，16 张 `res://assets/scenes/*_{day,night}.png` 的 `FileAccess.get_sha256()` 与锁文件记录逐一相等。
2. **九场景图层结构**（D1_2）：每个场景存在 `SlotGradeOverlay(-95)`、`LightingFXBack(-90)`、`NarrativeStateLayer(-85)`、`PuddleLayer(-50)`、`GroundFeedbackLayer(-40)`、`LightingFXFront(1350)`，且均 `z_as_relative == false`；`S0`（`StreetResidentialA`）始终存在 `ForegroundParallax(1400)`（正式图或 `1.125x` 回退图），`S6 / S9` 当对应正式视差 PNG `ResourceLoader.exists()` 为真时存在 `ForegroundParallax(1400)`、缺失时 `get_node_or_null("ForegroundParallax") == null` 且零报错，室内 6 场景始终不存在 `ForegroundParallax`；`RainOverlay.z_index < 0` 且 `SealOverlay.z_index > 1500`；`BackgroundDay.modulate == WHITE and BackgroundNight.modulate == WHITE`，纹理 `resource_path` 等于原 `.tscn` 引用路径。
3. **分时段调色与交叉淡化**（S0）：D1_1 `SlotGradeOverlay.visible` 且颜色 ≈ `(0.95,0.96,1.0)`；D1_2 `visible == false`；D1_5 ≈ `(1.0,0.94,0.85)`；推进至 D1_6 当帧 `BackgroundNight.visible == true`、`SlotGradeOverlay.visible == false`、存在 `TimeCrossfadeSnapshot` 且 `texture == BackgroundDay.texture`；`await create_timer(0.55).timeout` 后快照已释放；全程两张底图 `modulate == WHITE`。
4. **视差覆盖**（`S0` 必测；`S6`、`S9` 在正式视差 PNG 存在时同测，缺失时断言 `get_node_or_null("ForegroundParallax") == null`）：对存在 `ForegroundParallax` 的场景，取缩放后显示宽度 `display_w = fg_sprite.texture.get_width() * fg_sprite.scale.x`，分别令 `camera.position.x = 1152 / 1512 / 1872` 并调用 `visual_rig.update_frame(camera)`：`ForegroundParallax.position.x` 精确等于 5.2 公式；视差层左缘 `pos.x <= camera.x - 1152` 且右缘 `pos.x + display_w >= camera.x + 1152`，全程无露边。
5. **花坛特写退让与新坐标**：S0 中标题含 `"花坛"` 的热区 `position == Vector2(2160, 1040)`、`"商业街"` 热区 `position == Vector2(2560, 900)`；`set_flowerbed_closeup(true)` 后 `await create_timer(0.5).timeout`：`closeup_active`、`camera.zoom ≈ (1.45,1.45)`、`ForegroundParallax.modulate.a <= 0.01`；关闭后 `>= 0.99`、`zoom ≈ 0.833333`。
6. **叙事多状态**：S0 在 D1 / D4 / D7 时 `FlowerbedState.get_meta("state")` 依次为 `intact / damaged / rain_washed`（贴图缺失时节点可不存在，则断言 `NarrativeStateLayer` 下无 `FlowerbedState` 且不报错）；S9 在 D9 / D10 时 `TramSealState` 或 `TramSealTape` 的 `state` 为 `construction / police_d10`，且该节点祖先不含 `SealOverlay`；S1 设 `monitor_broken = true` → `broken`，清除后设 `zhang_repaired_monitor = true` → `repaired`（贴图缺失则不存在）。
7. **角色受光契约**（S1，heyigang）：D1_6 时 `avatar.modulate ≈ Color(0.76,0.83,0.96)` 与 `anchor.modulate == WHITE` 仍成立，且 `avatar.material is ShaderMaterial`、`rim_strength > 0`（站位 `x=1020` 位于 `store_bulb` 半径内）；主角 `AnimatedSprite2D.modulate` 与上述夜间色一致；`await create_timer(1.0).timeout` 后 `AvatarSprite.scale` 仍 `== ONE * world_height_px / 716`。
8. **D7 分层雨**：S0（室外）D7_1 `RainOverlay.visible`、`RainOverlay.color.a == 0`、`OutdoorRainTint.visible` 且颜色 ≈ `(0.12,0.2,0.3,0.28)`、`RainFar.emitting`、`RainNear.emitting`、`RainNear.z_index == 1420 and not RainNear.z_as_relative`、`PuddleLayer` 子节点数 == 配置条目数；把主角置于首个水洼内并 `update_frame` 后 `WetReflection.visible`；S1（室内）D7_1 `RainOverlay.visible`、`OutdoorRainTint.visible == false`、可见 `WindowRainClip_*` 数 == `windows.ZhiyongHome.size()`；D1 时所有雨子节点不可见 / 不发射、`WetReflection.visible == false`。
9. **交互签**：S0 中主角靠近 / 远离「轻轨方向 →」热区：`CaptionTag.visible == caption.visible`；`caption.z_index == 1500 and not caption.z_as_relative`；距离 600px 时 `DistantGlint.visible`，距离 1200px 时隐藏。
10. **脚步与落点反馈**：主角 `sprite.play("run_side")` 并设 `frame = 1` 后，`FootstepPool` 中至少一个粒子 `emitting`（D1 室外）；S1 室内不发射；`GroundContactShadow.global_position.y` 仍等于 `get_foot_y()`。调用 `player.move_to_and_interact(<任一热区>, Callable(self, "_noop"))` 后 `GroundFeedbackLayer` 下出现 `ChalkRing`。
11. **暖黑转场与铭牌**：实例化 `Main.tscn`：`FadeRect.color` 的 RGB ≈ `(0.055,0.045,0.035)`；直接 `change_world_scene("S10")` 后 `LocationStamp.visible == false`；将 `FadeRect.color.a = 1.0` 后 `change_world_scene("S11")`，`LocationStamp.visible == true` 且文本以 `"B栋单元楼道"` 开头；复位 α 并释放 `Main`。
12. **回退可用性**：临时把 `world_visual.foreground.textures.StreetResidentialB` 改为不存在路径后实例化 S6：无 `push_error`、`ForegroundParallax` 不存在、其余图层正常；测试结束恢复配置。
13. 断言全程 `save_mgr.storage_path == "res://tests/.runtime/smoke_loop.json"`；`--visual` 模式额外截图 `20_world_day_parallax`、`21_world_d7_rain_puddle`、`22_world_night_light_zone`、`23_world_flowerbed_damaged`。

---

## 7. 验收命令与交付标准

Codex 实施完毕后依次执行（新增 PNG 时先跑第 1 条），两条均须退出码 **`0`**：

```powershell
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
```

交付报告须包含：
1. 新增 / 修改文件清单（须与 1.3 所有权表一致；`scenes/world/*.tscn` 与 16 张底图零改动，附 `git status --short` 与底图 SHA256 比对结果）；
2. 各新贴图「已加载正式成品 / 启用程序化回退 / 未创建」状态表；
3. 第 6.2 节 13 组新增断言与第 6.1 节既有契约的通过情况，以及 `[SMOKE] N ASSERTIONS PASSED` / `[SMOKE] ALL TESTS PASSED!` 终端摘要；
4. 1.4 节「室内底部踩入楼板断面」的遗留说明（受 140px 走廊契约约束，待策划确认后另行处理）。
