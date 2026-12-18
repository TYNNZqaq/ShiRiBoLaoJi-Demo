# 《十日伯劳记》死亡结局与制作组朱砂印章动画接入 — Codex 工程执行方案

> **文档定位**：供 **Codex** 在项目根目录直接落地的 Godot `4.7.2` 工程实施规范。  
> **核心目标**：将 [11_death_ending_storyboard_and_art_workflow.md](./11_death_ending_storyboard_and_art_workflow.md) 定义的 **`4.80s / 60 FPS` 三镜头死亡结局过场与制作组朱砂大印重砸震屏动画**完整接入游戏运行时，统一承载 **Demo 6 任务强制死亡（`DEMO_DEATH_6_TASKS`）**、**正式版第十夜沉睡未破局（`LOOP_SLEEP_UNSOLVED`）** 与 **夜探露馅灭口（`LOOP_MURDERED_EXPOSED`）** 三种失败终局变体，并与 [08_demo_c_task_pipeline_plan.md](./08_demo_c_task_pipeline_plan.md) 及已落地的防穿模基线 [10_player_npc_clipping_fix_plan.md](./10_player_npc_clipping_fix_plan.md) 100% 无缝兼容。

---

## 1. 架构定位与跨模块兼容契约（执行前必读）

### 1.1 单根覆层兼容架构（为何直接升级 `LoopEndOverlay`）
经核查现有代码与自动化验收脚本 [tests/smoke_test.gd](../tests/smoke_test.gd)：
- 既有第 9 组 UI 验收（`_test_scenes_and_ui()`）在推进至 `D10_7` 失败结算时存在硬断言：
  `ui_mgr.has_modal() and ui_mgr.overlay_stack.back().name == "LoopEndOverlay"`；
- 同时 [08_demo_c_task_pipeline_plan.md](./08_demo_c_task_pipeline_plan.md) 亦以 `LoopEndOverlay`（含 `StudioSealSlot`、`RestartDemoButton`、`ReturnTitleButton` 与 `UIManager.demo_death_seal_stamped` 信号）作为 Demo 死亡结算承载层。

因此，本方案采用 **「保留 `LoopEndOverlay` 根节点名、内部按 `result["success"]` 双模分流 + 可拖拽确定性时间轴 `set_timeline_time(t)`」** 架构：
1. **周目成功分支（`bool(result.get("success", false)) == true`）**：保持原有胜利结算卡片（`"周目成功"` + 磁带机/金钱/线索统计 + `"开启新周目"` 按钮）零破坏；
2. **死亡 / 轮回失败分支（`not bool(result.get("success", false))`）**：直接在 `LoopEndOverlay` 内启动完整 `4.80s` 三镜头演出状态机（Pre-Roll 世界模糊压暗 → 镜头 1 冷夜床头甜牛奶药效重影与双次眨眼闭黑 → 镜头 2 做旧木桌毛边档案残页落桌与 `clue_blood_stage = 1` 干血渐渗 → 镜头 3 红木柄公章 `0.12s` 极速重砸 `(1215, 650)` + `5` 帧硬切衰减震屏 + `-7.2°` 制作组朱砂印章定格 + 粘滞拔章 → 底部 `翻回七月一日` / `返回标题` 双金属铭牌按钮浮现）；
3. **与 `08` 方案的执行顺序无关性（Order-Independent）**：
   - 若 Codex **已先执行 `08` 方案**：本方案自动将 `08` 中临时的两段式 `DemoDeathTransitionOverlay + 简版 LoopEndOverlay` 升级合流为本方案统一的三镜头 `LoopEndOverlay` 完整电影级演出（消除重复牛奶过场），同时完整保留 `StudioSealSlot`、`RestartDemoButton`、`ReturnTitleButton` 节点名与 `UIManager.demo_death_seal_stamped` 信号；
   - 若 Codex **尚未执行 `08` 方案**：本方案同样可独立编译并通过全部无头测试，待后续执行 `08` 时直接调用 `UIManager.show_death_ending({"variant": "DEMO_DEATH_6_TASKS"})` 即可开箱即用。

### 1.2 保护边界与双态资产回退红线
1. **原始美术只读保护**：严禁修改或删除 `死亡结局/`、`开场/`、`角色驻场/`、`角色基础形象/`、`美术/`、`智勇Sprite_Sheet/` 下的任何源文件；严禁复制外部 `.import` 文件。
2. **正式成品优先 + 缺失优雅回退（Dual-Mode Asset Loading）**：
   - 若 `死亡结局/成品/` 下已产出 5 张正式 PNG，执行复制导入至 `res://assets/ui/death_ending/`；
   - 运行时对每张资产均通过 `ResourceLoader.exists(path)` 检测：正式 PNG 已存在时加载高精成品；若某张正式 PNG 尚未生成导入，自动启用内置高精度程序化/既有资产回退层（见 4.3 节），确保**无论美术工作流是否已跑完，整套 4.80s 九阶段分镜动效与无头验收测试均 100% 零报错运行**。
3. **原型与防穿模保护**：
   - 严禁触碰 `DialogueOverlay.gd` 的单字 `"无"` 硬约束；
   - 严禁覆盖或回退已实装的 `PlayerZhiyong` / `NpcAnchor` / `WorldSceneBase` 防穿模代码及 `tests/smoke_test.gd` 第 1~12 组既有测试；
   - `tests/smoke_test.gd` 全程严格使用 `res://tests/.runtime/smoke_loop.json` 隔离存档，严禁污染 `user://save_loop.json`。

---

## 2. 美术资产迁移与 `.gdignore` 保护

1. **为原始生产目录添加 `.gdignore`**：
   - 若项目根目录存在 `死亡结局/` 目录，先在 `死亡结局/.gdignore` 写入空文件（防止 Godot 扫描导入 `死亡结局/原图/` 下的 20 张 2K 候选图与质检 JPG）。
2. **复制 5 项正式成品至 `assets/ui/death_ending/`**（仅复制 `.png` 本体，不复制 `.import`）：

| 源路径（若已生成） | 运行时正式路径 (`res://assets/ui/death_ending/`) | 规格与格式 | 运行时缺失时的优雅回退方案 |
| :--- | :--- | :---: | :--- |
| `死亡结局/成品/death_shot1_milk_bedside.png` | `res://assets/ui/death_ending/death_shot1_milk_bedside.png` | `1920×1080` RGBA | 裁切 `res://assets/scenes/zhiyong_home_night.png` 右室床头区域铺满视口 + 暖黄壁灯径向柔光 + `item_milk_cup.png` |
| `死亡结局/成品/death_shot2_wood_desk_bg.png` | `res://assets/ui/death_ending/death_shot2_wood_desk_bg.png` | `1920×1080` RGBA | 深炭褐木桌底色 `Color(0.095, 0.075, 0.058, 1.0)` + 四周 `#0e0b09` 暗角遮罩 |
| `死亡结局/成品/death_archive_sheet.png` | `res://assets/ui/death_ending/death_archive_sheet.png` | `1120×760` RGBA | `res://assets/ui/boards/card_note_detail.png` 缩放至 `1120×760` |
| `死亡结局/成品/studio_death_seal_stamp.png` | `res://assets/ui/death_ending/studio_death_seal_stamp.png` | `640×640` RGBA | 程序化双同心暗红朱砂圆印框 `#762c29` + 朱砂化 `author_emblem.png` + `"哇星大帅 大彤大 睦子米 制作"` 印文 |
| `死亡结局/成品/stamp_press_body.png` | `res://assets/ui/death_ending/stamp_press_body.png` | `640×640` RGBA | 程序化深红褐圆木柄 + 黄铜箍圈 + 暗红橡胶底座组合 `Control` |

3. 若复制了任何新 PNG 至 `assets/ui/death_ending/`，先执行一次无头导入以生成 `.import`：
   ```powershell
   & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
   ```

---

## 3. 数据驱动配置与着色器扩展

### 3.1 `data/config.json` 新增顶层 `"death_ending"` 配置段

在 [data/config.json](../data/config.json) 顶层新增 `"death_ending"` 配置块（集中管理全部时间轴节点、坐标、震屏帧表与三种失败结局变体文案，零硬编码）：

```json
  "death_ending": {
    "studio_credit": "哇星大帅 大彤大 睦子米 制作",
    "skip_hint": "点击或按 Space / Enter 跳至盖章结算",
    "skip_guard_sec": 0.22,
    "assets": {
      "shot1_milk_bedside": "res://assets/ui/death_ending/death_shot1_milk_bedside.png",
      "shot2_wood_desk_bg": "res://assets/ui/death_ending/death_shot2_wood_desk_bg.png",
      "archive_sheet": "res://assets/ui/death_ending/death_archive_sheet.png",
      "studio_seal_stamp": "res://assets/ui/death_ending/studio_death_seal_stamp.png",
      "stamp_press_body": "res://assets/ui/death_ending/stamp_press_body.png",
      "fallback_night_room": "res://assets/scenes/zhiyong_home_night.png",
      "fallback_milk_icon": "res://assets/placeholders/items/item_milk_cup.png",
      "fallback_archive_sheet": "res://assets/ui/boards/card_note_detail.png",
      "fallback_emblem": "res://assets/ui/startup/author_emblem.png",
      "metal_button": "res://assets/ui/retro_pack/btn_metal_plate.png"
    },
    "timeline": {
      "preroll_end_sec": 0.25,
      "shot1_fade_in_end_sec": 0.85,
      "blink1_close_sec": 1.10,
      "blink1_reopen_sec": 1.28,
      "blink2_shut_sec": 1.72,
      "shot1_end_sec": 1.95,
      "shot2_drop_end_sec": 2.35,
      "shot2_text_end_sec": 2.85,
      "shot2_blood_end_sec": 3.05,
      "shot2_silence_end_sec": 3.15,
      "stamp_impact_sec": 3.27,
      "stamp_hold_end_sec": 3.35,
      "stamp_stick_end_sec": 3.40,
      "stamp_lift_end_sec": 3.62,
      "buttons_fade_start_sec": 4.05,
      "buttons_fade_end_sec": 4.65,
      "total_duration_sec": 4.80
    },
    "layout": {
      "archive_rect": [400.0, 130.0, 1120.0, 760.0],
      "archive_drop_offset_y": 18.0,
      "seal_center": [1215.0, 650.0],
      "seal_size": [352.0, 352.0],
      "seal_rotation_deg": -7.2,
      "stamp_body_size": [380.0, 380.0],
      "stamp_start_center": [1310.0, 410.0],
      "stamp_lift_center": [1285.0, 470.0],
      "stamp_start_scale": 2.35,
      "stamp_impact_scale": 0.96,
      "stamp_lift_scale": 1.68,
      "stamp_start_rot_deg": -3.0,
      "restart_button_rect": [620.0, 922.0, 320.0, 86.0],
      "title_button_rect": [980.0, 922.0, 320.0, 86.0],
      "shake_offsets": [
        [7.0, -6.0],
        [-8.0, 5.0],
        [5.0, -4.0],
        [-3.0, 2.0],
        [0.0, 0.0]
      ]
    },
    "buttons": {
      "restart_loop": "翻回七月一日",
      "back_to_title": "返回标题"
    },
    "variants": {
      "DEMO_DEATH_6_TASKS": {
        "whisper_subtitle": "夜深了……把妈热好的甜牛奶喝完，就该睡了。",
        "archive_header": "老厂家属院 · 物证封存卷宗  [编号：1999-07-DEMO]",
        "archive_title": "第 壹 轮 · 甜牛奶与未醒之夜",
        "reason_line": "定格事由：完成街坊日常零工后饮下睡前甜牛奶，沉入无梦长夜（Demo 体验收束）",
        "closing_note": "那些看似寻常的跑腿零工与街坊闲言背后，\n花坛与小卖部的秘密才刚刚浮出水面……"
      },
      "LOOP_SLEEP_UNSOLVED": {
        "whisper_subtitle": "第十夜的钟摆停在零点，杯底的甜味和前九晚一模一样。",
        "archive_header": "老厂家属院 · 物证封存卷宗  [编号：1999-07-D10]",
        "archive_title": "第 十 夜 · 沉睡于破晓之前",
        "reason_line": "定格事由：%s，在第十夜饮下甜牛奶后再度失忆轮回",
        "closing_note": "已解锁的线索、推理配方与人物档案将跨周目保留。\n翻回七月一日，从日常裂隙中揪出真正的幕后黑手。"
      },
      "LOOP_MURDERED_EXPOSED": {
        "whisper_subtitle": "门缝外的脚步声停住了。桌上的甜牛奶，今晚格外冷。",
        "archive_header": "老厂家属院 · 物证封存卷宗  [编号：1999-07-EXP]",
        "archive_title": "暗 夜 封 存 · 破绽与灭口",
        "reason_line": "定格事由：调查行踪暴露遭遇不测，线索在暗夜中被强行掐断",
        "closing_note": "已解锁的线索、推理配方与人物档案将跨周目保留。\n下一次，在打草惊蛇之前先握紧铁证。"
      }
    }
  },
```

> 若仓库已存在 `08` 方案写入的 `"demo_mode"` 块，同步确保 `demo_mode.death_transition.milk_still_asset` 与 `demo_mode.death_overlay.*` 指向 `res://assets/ui/death_ending/` 同名路径。

### 3.2 向后兼容扩展 `shaders/clue_blood_stage.gdshader`（支持干血渐渗插值）

在 [shaders/clue_blood_stage.gdshader](../shaders/clue_blood_stage.gdshader) 中新增默认值为 `1.0` 的 `uniform float blood_intensity : hint_range(0.0, 1.0) = 1.0;`（默认值 `1.0` 确保线索库与推理台既有卡片效果 100% 不变）：
- `blood_stage == 1` 时：`float mask = clamp(pin_stain + corner_stain, 0.0, 0.85) * blood_intensity;`
- `blood_stage >= 2` 时：`full_soak *= blood_intensity; fresh_mask *= blood_intensity;`
- 在镜头 2B（`2.35s – 3.05s`）中，`ArchiveSheet` 设为 `blood_stage = 1` 并将 `blood_intensity` 由 `0.0` 平滑插值至 `1.0`，呈现顶部钉孔 `UV(0.5, 0.08)` 与四角干涸暗血悄然渗出的悬疑质感。

### 3.3 新增眼睑闭合暗角着色器 `shaders/eyelid_vignette.gdshader`（GL Compatibility 兼容）

新建 [shaders/eyelid_vignette.gdshader](../shaders/eyelid_vignette.gdshader)，使用纯 UV 椭圆软边场模拟安眠药发作时的二次沉重眨眼收拢（不依赖 `hint_screen_texture`，在 `GL Compatibility` 与 `--headless` 下 100% 确定性工作）：

```glsl
shader_type canvas_item;

uniform float openness : hint_range(0.0, 1.0) = 1.0;
uniform vec2 focus_uv = vec2(0.55, 0.52);
uniform vec4 dark_color : source_color = vec4(0.055, 0.043, 0.035, 1.0);

void fragment() {
    if (openness <= 0.001) {
        COLOR = vec4(dark_color.rgb, 1.0);
    } else {
        vec2 delta = UV - focus_uv;
        // 横向视野宽、纵向随眼皮闭合急速压扁
        float vertical_aperture = max(0.02, openness * 0.58);
        float horizontal_aperture = max(0.08, 0.30 + openness * 0.55);
        vec2 norm = vec2(delta.x / horizontal_aperture, delta.y / vertical_aperture);
        float dist = length(norm);
        float softness = mix(0.18, 0.48, openness);
        float rim = smoothstep(1.0 - softness, 1.0 + 0.08, dist);
        // 即使 openness=1.0 也保留轻微暗夜边缘窥视感 (0.28)
        float base_vignette = smoothstep(0.45, 1.25, length((UV - focus_uv) * vec2(1.05, 1.35))) * 0.28;
        float alpha = clamp(max(rim, base_vignette), 0.0, 1.0);
        COLOR = vec4(dark_color.rgb, alpha);
    }
}
```

---

## 4. `LoopEndOverlay` 九阶段三镜头状态机详细实现规范

### 4.1 阶段枚举与信号定义（`scripts/ui/LoopEndOverlay.gd`）

```gdscript
extends Control

signal death_phase_changed(phase_index: int, phase_name: String)
signal seal_stamped(variant_id: String)

enum DeathPhase {
	VICTORY_STATIC = -1,
	PREROLL = 0,          # 0.00s - 0.25s: 世界模糊压暗沉入暖黑
	SHOT1_MILK_IN = 1,    # 0.25s - 0.85s: 床头甜牛奶淡入微推 + 底部思源宋体低语
	SHOT1_DROWSY = 2,     # 0.85s - 1.95s: 药效正弦重影剥离 + 二次沉重眨眼闭死全黑
	SHOT2_SHEET_DROP = 3, # 1.95s - 2.35s: 做旧木桌切入 + 毛边物证档案纸擦桌落定
	SHOT2_ARCHIVE = 4,    # 2.35s - 3.15s: 干血渐渗 + 笔录两拍显影 + 0.20s 绝对静默蓄力
	SHOT3_STAMP_DOWN = 5, # 3.15s - 3.27s: 35°红木柄公章 Quint-In 极速悬压迫近
	SHOT3_IMPACT = 6,     # 3.27s - 3.35s: 触纸 0.96 压实 + 5帧硬切微震屏 + -7.2°朱砂印瞬时咬墨
	SHOT3_LIFT_HOLD = 7,  # 3.35s - 4.05s: 3帧粘滞停顿 + 右上抬章淡出 + 朱砂大印余韵留白
	SHOT3_SETTLEMENT = 8  # 4.05s - 4.80s+: 底部「翻回七月一日 / 返回标题」双铭牌浮现并开放点击
}
```

### 4.2 场景节点层级（`LoopEndOverlay.gd` 动态构建，保持 `LoopEndOverlay.tscn` 简洁根 `Control`）

当 `not bool(result.get("success", false))` 时，在 `LoopEndOverlay`（全屏 `1920×1080`，`mouse_filter = MOUSE_FILTER_STOP`）下按精确 Z-Order 构建 `DeathSequenceRoot`：

```text
LoopEndOverlay (Control, 1920×1080, is_mandatory() -> true)
├─ BlurDimBackdrop (ColorRect, gaussian_blur_darken.gdshader: blur_amount, dim_amount)
└─ DeathSequenceRoot (Control, 1920×1080)
   ├─ Shot1MilkContainer (Control, 1920×1080)
   │  ├─ MilkBedsideBase (Control/TextureRect, 1920×1080, pivot_offset=(960, 540))
   │  ├─ MilkGhostLayer (Control/TextureRect, 1920×1080, pivot_offset=(960, 540), 半透明药效重影层)
   │  ├─ WhisperSubtitle (Label, Rect2(320, 910, 1280, 68), 思源宋体 28px, #f4e4c1)
   │  └─ EyelidVignette (ColorRect, 1920×1080, eyelid_vignette.gdshader)
   ├─ Shot2DeskRoot (Control, 1920×1080, visible=false 直到 t >= 1.95s)
   │  ├─ WoodDeskBg (Control/TextureRect, 1920×1080)
   │  └─ ArchiveDeskContainer (Control, 1920×1080, 5帧微震屏偏移作用根 position)
   │     ├─ ArchiveSheet (TextureRect, Rect2(400, 130, 1120, 760), pivot_offset=(560, 380), clue_blood_stage.gdshader)
   │     ├─ ArchiveTextGroup (Control, Rect2(400, 130, 1120, 760))
   │     │  ├─ ArchiveHeaderLabel (Label, 本地 Rect2(85, 65, 680, 34) -> 屏幕(485,195), 22px, #82776b, 左对齐)
   │     │  ├─ ArchiveTitleLabel (Label, 本地 Rect2(85, 114, 720, 68) -> 屏幕(485,244), 思源宋体 44px, #30291f, 左对齐)
   │     │  ├─ ArchiveDivider (ColorRect, 本地 Rect2(85, 194, 940, 2) -> 屏幕(485,324), #762c29)
   │     │  └─ ArchiveBodyLabel (Label, 本地 Rect2(85, 218, 535, 420) -> 屏幕(485,348), 霞鹜文楷 25px, #322820, 左上对齐; 严格避开右下 360×360 盖章空白区!)
   │     ├─ StampDropShadow (Control/ColorRect, 中心锚定 (1215, 650), 柔和暗褐圆影)
   │     ├─ StudioSealSlot (Control, Rect2(1039, 474, 352, 352), pivot_offset=(176, 176), rotation_degrees=-7.2)
   │     │  └─ StudioSealStamp (TextureRect / 回退印章组件, 352×352)
   │     ├─ StampDustPulse (Control, Rect2(1015, 450, 400, 400), pivot_offset=(200, 200), 触纸暗红微尘脉冲环)
   │     └─ StampPressBody (Control/TextureRect, 尺寸 380×380, pivot_offset=(190, 190), 下压红木柄章具)
   ├─ WarmBlackFade (ColorRect, 1920×1080, #0e0b09, 镜头 0/1/2 转场暖黑幕布, mouse_filter=IGNORE)
   ├─ ImpactCrimsonFlash (ColorRect, 1920×1080, Color(0.46, 0.08, 0.08, 0.0), 触纸瞬帧暗红脉动, mouse_filter=IGNORE)
   ├─ SkipHintLabel (Label, Rect2(1380, 1018, 490, 38), 20px, #82776b, 右对齐, 盖章完成后隐藏)
   └─ SettlementButtonBar (Control, Rect2(0, 922, 1920, 86), 档案下缘 y=890 下方零遮挡)
      ├─ RestartDemoButton (Button, 本地 Rect2(620, 0, 320, 86) -> 屏幕(620, 922), "翻回七月一日")
      └─ ReturnTitleButton (Button, 本地 Rect2(980, 0, 320, 86) -> 屏幕(980, 922), "返回标题")
```

### 4.3 五项视觉资产的「正式资源优先 + 缺失零报错回退」构造方法

1. **`MilkBedsideBase` & `MilkGhostLayer`**：
   - 若 `ResourceLoader.exists(assets["shot1_milk_bedside"])` 为 `true`：直接创建 `1920×1080` `TextureRect` 加载 `death_shot1_milk_bedside.png`（标记 `uses_formal_milk_art = true`）；
   - 回退方案：使用 `Control`（`clip_contents = true`，`1920×1080`）加载 `zhiyong_home_night.png`（定位右室床头区域 `Rect2(-980, -140, 3024, 1296)`）+ 暗靛蓝压暗层 + `(1060, 560)` 暖黄钨丝柔光层 + `item_milk_cup.png`（`180×180`）。
2. **`WoodDeskBg`**：
   - 若 `ResourceLoader.exists(assets["shot2_wood_desk_bg"])` 为 `true`：加载 `death_shot2_wood_desk_bg.png`；
   - 回退方案：深炭褐底板 `ColorRect(Color(0.095, 0.075, 0.058, 1.0))` + 四边暖黑暗角框。
3. **`ArchiveSheet`**：
   - 若 `ResourceLoader.exists(assets["archive_sheet"])` 为 `true`：加载 `death_archive_sheet.png`（`1120×760`）；
   - 回退方案：加载 `res://assets/ui/boards/card_note_detail.png` 适配至 `Rect2(400, 130, 1120, 760)`；
   - 两者均挂载独立 `ShaderMaterial`（`res://shaders/clue_blood_stage.gdshader`）。
4. **`StudioSealSlot` / `StudioSealStamp`（核心制作组印章，严格居中锚定 `(1215, 650)`、倾角 `-7.2°`）**：
   - 若 `ResourceLoader.exists(assets["studio_seal_stamp"])` 为 `true`：`StudioSealStamp` 直接加载 `studio_death_seal_stamp.png`（`640×640` 等比缩放到 `352×352`，`STRETCH_KEEP_ASPECT_CENTERED`），标记 `uses_formal_seal_art = true`；
   - 回退方案：在 `StudioSealSlot` 内自定义绘制（或子控件组合）外粗（`10px`）内细（`3px`）暗红朱砂双同心圆环（`Color("762c29")`）+ 居中朱砂调制 `author_emblem.png`（`168×168`，`modulate = Color(0.72, 0.16, 0.14, 0.92)`）+ 思源宋体 `"哇星大帅 · 大彤大 · 睦子米"` 与 `"制 作"` 朱砂铭文（确保印文合起来同样精确等于 `"哇星大帅 大彤大 睦子米 制作"`）。
5. **`StampPressBody`（下压红木柄黄铜箍章具）**：
   - 若 `ResourceLoader.exists(assets["stamp_press_body"])` 为 `true`：加载 `stamp_press_body.png`（缩放至 `380×380`，`pivot_offset = Vector2(190, 190)`）；
   - 回退方案：构建 `380×380` 自定义绘制圆形章具控件（外层暗红橡胶底座圆 + 氧化黄铜箍环 `#9b7a42` + 深红褐老木球形握柄 `#3d1e16`），确保下压与拔章运动体积感完整呈现。

### 4.4 确定性时间轴函数 `set_timeline_time(t: float)` 精确数学曲线

`LoopEndOverlay` 在 `_process(delta: float)` 中推进 `_elapsed_sec = minf(_elapsed_sec + delta, total_duration)` 并调用 `set_timeline_time(_elapsed_sec)`。任何时刻传入任意 `t ∈ [0.0, 4.80]` 均可**幂等、确定性**计算出全部图层状态（便于无头测试逐帧采样核验）：

1. **`t ∈ [0.00, 0.25)` — `PREROLL`（冻结沉降）**：
   - `u = clampf(t / 0.25, 0.0, 1.0)`，二次缓入 `e = u * u`；
   - `BlurDimBackdrop`：`blur_amount = lerpf(0.0, 2.8, e)`，`dim_amount = lerpf(0.0, 0.85, e)`；
   - `WarmBlackFade.color.a = e`；`Shot1MilkContainer.visible = false`；`Shot2DeskRoot.visible = false`；`SettlementButtonBar.visible = false`。
2. **`t ∈ [0.25, 0.85)` — `SHOT1_MILK_IN`（甜牛奶切入与微推）**：
   - `Shot1MilkContainer.visible = true`；`Shot2DeskRoot.visible = false`；
   - `WarmBlackFade.color.a = 1.0 - clampf((t - 0.25) / 0.35, 0.0, 1.0)`；
   - `u = clampf((t - 0.25) / 0.60, 0.0, 1.0)`，`cubic_out = 1.0 - pow(1.0 - u, 3.0)`；
   - `MilkBedsideBase.scale = Vector2.ONE * lerpf(1.000, 1.012, cubic_out)`；
   - `MilkGhostLayer.modulate.a = 0.0`；`EyelidVignette` `openness = 1.0`；
   - `WhisperSubtitle.modulate.a = clampf((t - 0.35) / 0.40, 0.0, 1.0) * 0.92`。
3. **`t ∈ [0.85, 1.95)` — `SHOT1_DROWSY`（药效正弦重影与二次沉重眨眼）**：
   - `Shot1MilkContainer.visible = true`；`Shot2DeskRoot.visible = false`；
   - `MilkBedsideBase.scale = Vector2.ONE * lerpf(1.012, 1.022, clampf((t - 0.85) / 1.10, 0.0, 1.0))`；
   - **药效重影剥离（`MilkGhostLayer`）**：
     - 强度包络 `ghost_env = sin(clampf((t - 0.85) / 0.95, 0.0, 1.0) * PI)`；
     - `MilkGhostLayer.modulate = Color(1.05, 0.96, 0.86, 0.42 * ghost_env)`；
     - `MilkGhostLayer.position = Vector2(sin((t - 0.85) * 7.5) * 22.0, cos((t - 0.85) * 5.0) * 9.0)`；
   - **二次眨眼收拢曲线（`EyelidVignette.openness`）**：
     - `0.85s → 1.10s`：第一次沉重半阖 `1.00 → 0.52`（`smoothstep`）；
     - `1.10s → 1.28s`：挣扎微睁回弹 `0.52 → 0.70`（`smoothstep`）；
     - `1.28s → 1.72s`：彻底失力闭死 `0.70 → 0.00`（`Cubic In`）；
     - `1.72s → 1.95s`：`openness = 0.0` 且 `WarmBlackFade.color.a = 1.0`（纯暖黑屏息保持 `0.23s`），`WhisperSubtitle.modulate.a` 同步归零。
4. **`t ∈ [1.95, 2.35)` — `SHOT2_SHEET_DROP`（木桌切入与毛边档案落桌）**：
   - `Shot1MilkContainer.visible = false`；`Shot2DeskRoot.visible = true`；
   - `WarmBlackFade.color.a = 1.0 - clampf((t - 1.95) / 0.18, 0.0, 1.0)`；
   - `u = clampf((t - 1.95) / 0.26, 0.0, 1.0)`，`cubic_out = 1.0 - pow(1.0 - u, 3.0)`；
   - `ArchiveSheet.position = Vector2(400.0, lerpf(148.0, 130.0, cubic_out))`；
   - `ArchiveSheet.scale = Vector2.ONE * lerpf(1.015, 1.000, cubic_out)`；
   - `ArchiveSheet.modulate.a = cubic_out`；`blood_stage = 1`，`blood_intensity = 0.0`；
   - `ArchiveTextGroup` 各文本节点 `modulate.a = 0.0`；`StudioSealSlot.visible = false`；`StampPressBody.visible = false`。
5. **`t ∈ [2.35, 3.15)` — `SHOT2_ARCHIVE`（干血渐渗 + 笔录显影 + `0.20s` 真空静默）**：
   - `ArchiveSheet.position = Vector2(400.0, 130.0)`，`ArchiveSheet.scale = Vector2.ONE`，`ArchiveSheet.modulate.a = 1.0`；
   - **干血渐渗**：`blood_stage = 1`，`blood_intensity = clampf((t - 2.35) / 0.70, 0.0, 1.0)`（`3.05s` 达 `1.0`）；
   - **两拍克制笔录显影**：
     - 第一拍（`2.35s – 2.58s`）：`ArchiveHeaderLabel`、`ArchiveTitleLabel`、`ArchiveDivider` `modulate.a = clampf((t - 2.35) / 0.23, 0.0, 1.0)`；
     - 第二拍（`2.55s – 2.85s`）：`ArchiveBodyLabel` `modulate.a = clampf((t - 2.55) / 0.30, 0.0, 1.0)`；
   - **`2.95s – 3.15s`**：全部元素静止不动的 **`0.20s` 真空蓄力拍**。
6. **`t ∈ [3.15, 3.27)` — `SHOT3_STAMP_DOWN`（红木柄公章极速重砸迫近）**：
   - `u = clampf((t - 3.15) / 0.12, 0.0, 1.0)`，**五次方极速缓入 `quint_in = pow(u, 5.0)`**；
   - `StampPressBody.visible = true`，`StampPressBody.modulate.a = clampf(u * 3.5, 0.0, 1.0)`；
   - 中心点 `center = Vector2(1310.0, 410.0).lerp(Vector2(1215.0, 650.0), quint_in)`，`StampPressBody.position = center - Vector2(190.0, 190.0)`；
   - `StampPressBody.scale = Vector2.ONE * lerpf(2.35, 1.00, quint_in)`；
   - `StampPressBody.rotation_degrees = lerpf(-3.0, -7.2, quint_in)`；
   - `StampDropShadow.visible = true`，`StampDropShadow.scale = Vector2.ONE * lerpf(1.85, 1.02, quint_in)`，`StampDropShadow.modulate.a = lerpf(0.10, 0.56, quint_in)`；
   - `StudioSealSlot.visible = false`。
7. **`t ∈ [3.27, 3.35)` — `SHOT3_IMPACT`（触纸咬墨 + 硬切 5 帧衰减震屏）**：
   - **首次跨过 `t >= 3.27s` 时单次触发信号**（布尔锁 `_seal_signal_emitted` 保证只发 1 次）：
     - `seal_stamped.emit(_variant_id)`
     - `UIManager.death_seal_stamped.emit(_variant_id)`
     - `UIManager.demo_death_seal_stamped.emit(_ending_id)`（100% 兼容 `08` 方案监听！）
   - **5 帧硬切微震屏**（按 `60 FPS` 帧序号 `frame_idx = clampi(int(floor((t - 3.27) * 60.0)), 0, 4)` 查表 `[[7,-6], [-8,5], [5,-4], [-3,2], [0,0]]`）：
     - `ArchiveDeskContainer.position = shake_offset`；
   - **章具压实与朱砂大印零延迟点亮**：
     - `StampPressBody.visible = true`，`StampPressBody.position = Vector2(1215.0, 650.0) - Vector2(190.0, 190.0)`，`StampPressBody.scale = Vector2.ONE * 0.96`，`StampPressBody.rotation_degrees = -7.2`；
     - `StudioSealSlot.visible = true`，`StudioSealSlot.position = Vector2(1039.0, 474.0)`（中心 `(1215, 650)`），`StudioSealSlot.rotation_degrees = -7.2`，`StudioSealSlot.scale = Vector2.ONE`；
     - 印泥吃墨微沉实：`ink_u = clampf((t - 3.27) / 0.15, 0.0, 1.0)`，`StudioSealSlot.modulate = Color(lerpf(1.08, 1.0, ink_u), lerpf(0.96, 1.0, ink_u), lerpf(0.95, 1.0, ink_u), lerpf(0.94, 1.0, ink_u))`；
   - **暗红微脉动与尘环**：
     - `ImpactCrimsonFlash.color.a = lerpf(0.16, 0.0, clampf((t - 3.27) / 0.08, 0.0, 1.0))`；
     - `StampDustPulse` `scale: 0.88 → 1.26`，`alpha: 0.45 → 0.0`。
8. **`t ∈ [3.35, 4.05)` — `SHOT3_LIFT_HOLD`（3 帧粘滞停顿 + 拔章离画 + 余韵留白）**：
   - `ArchiveDeskContainer.position = Vector2.ZERO`（震屏彻底归零）；
   - `StudioSealSlot.visible = true`，保持 `(1215, 650)` 与 `-7.2°` 永久烙印纸面；
   - `3.35s – 3.40s`（粘滞 `3` 帧）：`StampPressBody` 保持 `(1215, 650)`、`scale = 0.96`；
   - `3.40s – 3.62s`（抬离淡出）：`u = clampf((t - 3.40) / 0.22, 0.0, 1.0)`，`cubic_out = 1.0 - pow(1.0 - u, 3.0)`；
     - `StampPressBody` 中心移至 `Vector2(1215.0, 650.0).lerp(Vector2(1285.0, 470.0), cubic_out)`，`scale = Vector2.ONE * lerpf(0.96, 1.68, cubic_out)`，`modulate.a = 1.0 - cubic_out`；`StampDropShadow.modulate.a = lerpf(0.56, 0.0, cubic_out)`；
   - `t >= 3.62s`：`StampPressBody.visible = false`、`StampDropShadow.visible = false`。
9. **`t ∈ [4.05, 4.80]` — `SHOT3_SETTLEMENT`（双结算按钮柔和浮现与常驻交互）**：
   - `SkipHintLabel.visible = false`；
   - `SettlementButtonBar.visible = true`；
   - `u = clampf((t - 4.05) / 0.55, 0.0, 1.0)`，`sine_out = sin(u * PI * 0.5)`；
   - `SettlementButtonBar.position = Vector2(0.0, lerpf(934.0, 922.0, sine_out))`；
   - `SettlementButtonBar.modulate.a = sine_out`；
   - `RestartDemoButton.disabled = (u < 0.25)`，`ReturnTitleButton.disabled = (u < 0.25)`；当 `t >= 4.65s` 时设置键盘左右焦点邻居并让主按钮可聚焦。

### 4.5 玩家快进跳过（`skip_to_stamped()`）与防误触保护

- 在 `_unhandled_input(event: InputEvent)` 中：
  - 当 `_is_death_mode` 且 `_elapsed_sec >= skip_guard_sec`（`0.22s`，防止确认上一句对话的同帧残余按键误跳过镜头 1）且 `_elapsed_sec < 4.65s` 时：
  - 按下鼠标左键、`Space`（`ui_accept`）、`Enter` 或 `Esc`（`ui_cancel`）：立即调用 `skip_to_stamped()` 并 `get_viewport().set_input_as_handled()`；
  - **`skip_to_stamped()` 行为**：直接将 `_elapsed_sec = 4.80` 并调用 `set_timeline_time(4.80)`（若 `_seal_signal_emitted` 尚未触发，在落位瞬间补发一次 `seal_stamped` / `UIManager.death_seal_stamped` / `UIManager.demo_death_seal_stamped`），确保玩家无论何时快进，**最终画面必定停在盖好 `-7.2°` 制作组朱砂印章 + 双按钮就绪的完整档案定格态，绝不跳过印章本身**！
- `is_mandatory() -> bool: return true` 始终保留，防止 `UIManager._unhandled_input` 用 `Esc` 把结算页本身关掉回到已锁死的 `settlement_reached` 世界。

---

## 5. `UIManager.gd` 与 `LoopSaveManager.gd` 接口对齐

### 5.1 `scripts/autoload/UIManager.gd`
1. **新增信号**：
   ```gdscript
   signal death_seal_stamped(variant_id: String)
   signal demo_death_seal_stamped(ending_id: String)
   ```
   > 若 `08` 方案已添加 `demo_death_seal_stamped`，保持单个声明不重复即可。
2. **新增统一入口 `show_death_ending(payload: Dictionary = {}) -> Control`**：
   ```gdscript
   func show_death_ending(payload: Dictionary = {}) -> Control:
   	close_all()
   	var page: Control = _open_scene("LoopEndOverlay")
   	if page != null and page.has_method("configure_death_ending"):
   		page.call("configure_death_ending", payload)
   	return page
   ```
3. **兼容 `show_settlement()` 与 `show_demo_death_sequence(skip_transition: bool = false)`**：
   - `show_settlement()`：
     - 打开 `LoopEndOverlay`（`LoopEndOverlay._ready()` 自动读取 `LoopSaveManager.get_ending_result()`：若 `result["success"] == true` 走胜利卡片；若 `result["success"] == false` 自动推导 `variant`——`is_demo_death` 为 `"DEMO_DEATH_6_TASKS"`，`get_flag("murdered", false)` 且非 Demo 为 `"LOOP_MURDERED_EXPOSED"`，其余为 `"LOOP_SLEEP_UNSOLVED"`——并在 `call_deferred` 或立即启动三镜头时间轴；若外部随后紧接着调用 `configure_death_ending(payload)` 则覆盖变体参数并支持 `skip_to_stamped == true` 瞬时跳至 `t = 4.80s`）。
   - `show_demo_death_sequence(skip_transition: bool = false) -> Control`（无缝接管 `08` 方案接口）：
     ```gdscript
     func show_demo_death_sequence(skip_transition: bool = false) -> Control:
     	return show_death_ending({
     		"variant": "DEMO_DEATH_6_TASKS",
     		"skip_to_stamped": skip_transition
     	})
     ```

### 5.2 档案正文对三种失败变体的动态排版（`LoopEndOverlay._format_archive_body()`）
- **`DEMO_DEATH_6_TASKS`**：
  - 展示定格事由 + `已完成街坊零工：%d / %d 项`、`本轮攒下零花钱：%.2f / %.2f 元`、`已记录生活线索：%d 条` + Demo 悬念结语；
- **`LOOP_SLEEP_UNSOLVED` / `LOOP_MURDERED_EXPOSED`**：
  - 展示定格事由（嵌入 `result["reason"]`，如 `未购买磁带播放器` / `未能找出真凶`）+ `本轮攒下零花钱：%.2f / %.2f 元`、`磁带播放器：%s`、`跨周目累计线索：%d 条` + 周目继承提示语；
- **双按钮动作**：
  - 主按钮 `RestartDemoButton`（文案 `"翻回七月一日"`）：点击调用 `LoopSaveManager.restart_loop("death_ending_" + _variant_id.to_lower())`；
  - 次按钮 `ReturnTitleButton`（文案 `"返回标题"`）：点击先 `UIManager.close_all()`，再调用 `get_tree().change_scene_to_file("res://scenes/main/StartupScreen.tscn")`。

---

## 6. `tests/smoke_test.gd` 自动化验收方案

在严格保持 `save_mgr.storage_path = "res://tests/.runtime/smoke_loop.json"` 隔离存档及既有全部测试零删减的前提下，新增死亡结局动画专项测试函数 **`_test_death_ending_animation()`**（排在 `_run_all_tests()` 末尾执行）：

1. **配置与资产双态校验**：
   - 校验 `config_mgr.get_section("death_ending")` 存在，`studio_credit == "哇星大帅 大彤大 睦子米 制作"`，`seal_rotation_deg == -7.2`，`seal_center == [1215.0, 650.0]`；
   - 若 `res://assets/ui/death_ending/` 下正式 PNG 已导入，逐张校验尺寸（`1920×1080` / `1120×760` / `640×640`）与透明通道（`ArchiveSheet`、`StudioSealStamp`、`StampPressBody` 具备 `ALPHA`）。
2. **九阶段时间轴逐帧确定性几何与着色器采样断言**：
   - 在绑定 `Main.tscn` 的环境下调用 `ui_mgr.call("show_death_ending", {"variant": "DEMO_DEATH_6_TASKS", "completed_c_tasks": 6})` 获取 `overlay: Control`（断言 `overlay.name == "LoopEndOverlay"` 且 `overlay.call("is_mandatory") == true`）；
   - 暂停自动帧推进 `overlay.set_process(false)`，依次调用 `overlay.call("set_timeline_time", t)` 精确检验：
     - `t = 0.20s`（`PREROLL`）：`BlurDimBackdrop` 模糊压暗生效、`WarmBlackFade.color.a > 0.5`；
     - `t = 0.65s`（`SHOT1_MILK_IN`）：`Shot1MilkContainer.visible == true`、`WhisperSubtitle` 可见且文本匹配甜牛奶独白；
     - `t = 1.10s` vs `1.28s` vs `1.80s`（`SHOT1_DROWSY`）：`MilkGhostLayer.modulate.a > 0.1` 且偏移非零，`EyelidVignette` 的 `openness` 满足 **二次眨眼非单调曲线（`openness(1.10) < openness(1.28)` 且 `openness(1.80) == 0.0`）**；
     - `t = 2.20s` → `3.05s`（`SHOT2_SHEET_DROP` → `SHOT2_ARCHIVE`）：`Shot2DeskRoot.visible == true`、`Shot1MilkContainer.visible == false`，`ArchiveSheet` 落定于 `Vector2(400, 130)` 且 `clue_blood_stage == 1`、`blood_intensity` 在 `3.05s` 达 `1.0`，`ArchiveBodyLabel.size.x <= 540`（严格不侵入右下 `x >= 1035` 的 `360×360` 盖章区）；
     - `t = 3.21s`（`SHOT3_STAMP_DOWN`）：`StampPressBody.visible == true` 且 `scale.x > 1.0`、`StudioSealSlot.visible == false`、盖章信号尚未发出；
     - `t = 3.28s`（`SHOT3_IMPACT`）：`StudioSealSlot.visible == true`，中心点 `(StudioSealSlot.position + StudioSealSlot.size * 0.5)` 精确等于 **`Vector2(1215, 650)`**，`is_equal_approx(StudioSealSlot.rotation_degrees, -7.2)`，`StampPressBody.scale.is_equal_approx(Vector2(0.96, 0.96))`，`ArchiveDeskContainer.position != Vector2.ZERO`（震屏生效），且 `death_seal_stamped` 与 `demo_death_seal_stamped` 均**精确触发 1 次**；
     - `t = 3.50s` → `3.80s`（`SHOT3_LIFT_HOLD`）：`ArchiveDeskContainer.position == Vector2.ZERO`，`3.80s` 时 `StampPressBody.visible == false` 而 `StudioSealSlot.visible == true` 常驻纸面；
     - `t = 4.80s`（`SHOT3_SETTLEMENT`）：`SettlementButtonBar.visible == true`、`modulate.a == 1.0`，`RestartDemoButton`（`Rect2(620, 922, 320, 86)`）与 `ReturnTitleButton`（`Rect2(980, 922, 320, 86)`）位于档案纸底边 `y = 890` 下方零遮挡且可点击！
3. **快进跳过、三种失败变体与周目胜利回归断言**：
   - 重新打开 `show_death_ending({"variant": "LOOP_MURDERED_EXPOSED"})`，在 `t = 0.50s` 调用 `skip_to_stamped()`（或注入左键点击），验证瞬时定格 `t == 4.80s`、`StudioSealSlot.visible == true`、盖章信号仍补发 1 次、标题切换为 `"暗 夜 封 存 · 破绽与灭口"`；
   - 点击 `RestartDemoButton`，验证关闭模态栈并重启回到 `D1_1`；
   - 构造 `buy_tape() + accuse(["heyigang", "zhengxiuxiu"])` 胜利状态并调用 `ui_mgr.show_settlement()`，验证 `LoopEndOverlay` 仍精确渲染 `"周目成功"` 胜利卡片（不误入死亡动画）；
   - 若 `--visual` 模式开启，额外抓取 `11_death_shot1_milk`、`12_death_shot3_impact`、`13_death_sealed_final` 三张截图供肉眼核验。

---

## 7. 验收命令与交付标准

Codex 实施完毕后，必须依次执行以下命令（若 `assets/ui/death_ending/` 新增了 PNG 则先跑第 1 条 `--import`，再跑第 2 条测试）并确认退出码为 **`0`**：

```powershell
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
```

交付报告须包含：
1. 新增/修改文件清单与 `死亡结局/成品/ -> assets/ui/death_ending/` 资产导入状态（已加载正式资产或启用优雅回退）；
2. 九阶段时间轴（含二次眨眼曲线、`clue_blood_stage` 渐渗、`(1215, 650)` `-7.2°` 朱砂大印重砸 5 帧震屏、快进定格与胜利分支回归）的逐项断言结果；
3. 无头验收实际断言通过总数与 `[SMOKE] ALL TESTS PASSED!` 终端输出摘要。
