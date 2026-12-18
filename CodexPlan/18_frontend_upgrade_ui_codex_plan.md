# 《十日伯劳记》前端升级 · UI / HUD / 物证手账层 — Codex 工程执行方案

> **文档定位**：供 **Codex** 在项目根目录直接落地的 Godot `4.7.2`（`GL Compatibility`）工程实施规范，结构沿用 [12_death_ending_animation_integration_plan.md](./12_death_ending_animation_integration_plan.md)。
> **核心目标**：在**不涂改、不覆写任何既有 UI / 世界 / 角色 PNG** 的前提下，以「**新增独立叠层 + 新路径资产并存 + `ui_skin_v2` 配置开关 + 缺失优雅回退**」方式，完成手账四子页去穿帮、HUD 年代实物化、通用弹窗高清化、推理台棉线物理感、人物本赠礼越界修复、物证检视微交互、胜利结算仪式感与 UI Shader 升级。
> **配套文档**：美术生产工作流见 [16_frontend_upgrade_art_workflow.md](./16_frontend_upgrade_art_workflow.md)（产出目录 `前端升级/成品/`）；世界层工程方案见 [17_frontend_upgrade_world_codex_plan.md](./17_frontend_upgrade_world_codex_plan.md)。本方案与 17 号**互不改同一文件的同一函数**，可按任意顺序执行（见 1.3）。

---

## 1. 架构定位与跨模块兼容契约（执行前必读）

### 1.1 「原底图零改动 + 上层叠层」铁律
1. **只读锁死（PNG 字节级）**：以下既有文件**严禁**修改、覆写、删除、重新导出或复制覆盖同名文件（`.import` 亦不得手改）：
   - `assets/ui/boards/*.png`（含 `bg_diary_hub.png`、`bg_diary_plain.png`、`bg_clue_board.png`、`bg_npc_sandbox.png`、`bg_task_blurred.png`、`card_note_detail.png`、`overlay_clue_pins.png`、`widget_npc_folder.png`）
   - `assets/ui/widgets/*.png`、`assets/ui/retro_pack/*.png`、`assets/ui/atlas_slices/{ui,ui2,ui4}/*.png`、`assets/ui/startup/*.png`、`assets/ui/death_ending/*.png`
   - `assets/placeholders/**`、`assets/characters/**`、`assets/scenes/*_{day,night}.png`（16 张世界底图）
   - 原始生产目录 `美术/`、`场景/`、`角色基础形象/`、`智勇Sprite_Sheet/`、`开场/`、`死亡结局/`、`前端升级/`（只读取 `前端升级/成品/`）
2. **新增资产只落新路径**：`assets/ui/overlays/`、`assets/ui/atlas_slices/ui5/`、`assets/ui/items_formal/`、`assets/ui/clues_formal/`（全部为新目录，不存在同名冲突）。
3. **新图层承载**：`NotebookHub` 继续加载原 `bg_diary_hub.png`（`AccusationMenu` 继续加载 `bg_diary_plain.png`），子页在其**上方**叠加独立衬页/垫板/折页贴纸节点；被替代的子页旧底板（`bg_task_blurred.png` / `bg_clue_board.png` / `overlay_clue_pins.png` / `bg_npc_sandbox.png` / NpcSandbox 内拉伸的 `building_a_day.png`）仅在「`ui_skin_v2.enabled == true` **且**对应新叠层 PNG 已导入」时**不再加载显示**，原文件保持不动。
4. **数据表不改**：`data/items.json`、`data/clues.json`、`data/npcs.json` **零改动**；正式道具图标与线索插画通过 `config.json -> ui_skin_v2` 的映射表在运行时解析（见 3.1），缺失即回退原 `icon_path` / 原拍立得。
5. **`assets/ui/atlas_manifest.json` 向后兼容增量扩展（与 16/17 号无缝衔接）**：既有四个顶层键 `"hud_money_derivatives"`、`"ui"`、`"ui2"`、`"ui4"` **100% 只读保留、零字段改动**。当 `前端升级/成品/atlas_manifest_patch.json` 已由 16 号工作流产出时（版本 B 合流），Codex 读取该补丁并将新增顶层键（`"standalone_overlays"`、`"ui5_retro_hud_widgets"`、`"ui6_items_sheet"`、`"ui7_clues_polaroids"` 及世界层 `"world_prompts"`、`"narrative_states"`、`"world_parallax"`、`"world_fx"`）无损增量合入 `assets/ui/atlas_manifest.json`；若补丁尚未生成（版本 A 独立执行），保持 `assets/ui/atlas_manifest.json` 原样不改。运行时九宫格边距一律读 `config.json -> ui_skin_v2.nine_patch`，确保合入前后零报错。

### 1.2 双态资产加载（Dual-Mode）
```text
最终路径 = UIManager.skin_path(key, legacy_path)
  ├─ ui_skin_v2.enabled == false            → legacy_path（100% 现状外观）
  ├─ ResourceLoader.exists(ui_skin_v2.assets[key]) → 新正式资产
  └─ 否则                                    → legacy_path（或 4.x 节描述的程序化回退）
```
- **版本 A（美术未产出）**：全部 key 回退，外观与现状一致，但所有**代码级改进**（翻页阻尼、棉线悬垂与反馈、越界修复、HUD 打孔格、对话箭头、Shader 升级、胜利演出骨架）立即生效。
- **版本 B（`前端升级/成品/` 就绪）**：复制成品 → `--import` → 自动切换为新叠层，无需改代码。

### 1.3 与 17 号世界层方案的执行顺序无关性
| 文件 | 18 号（本方案）改动范围 | 17 号改动范围 |
| :--- | :--- | :--- |
| `scripts/autoload/UIManager.gd` | **18 号独占修改**：新增皮肤/弹窗/入场动效辅助函数，改 `show_choices`/`show_stairwell_floor_menu`/`show_accusation_menu`/`toast`/`make_button` 边距表/`push_overlay`，保留 `change_world_scene`/`show_flowerbed_closeup` 与 `scene_changed` 信号契约不变 | **零修改**（17 号通过监听 `UIManager.scene_changed` 实现转场铭牌） |
| `assets/ui/atlas_manifest.json` | **18 号独占合入**：仅当 `前端升级/成品/atlas_manifest_patch.json` 存在时增量追加新顶层键，既有 4 键逐字不变 | **零修改** |
| `data/config.json` | 顶层新增 `"ui_skin_v2"` | 顶层新增 `"world_visual"` 及 `"scene_grounding"` 追加室内键 |
| `shaders/` | 改 `gaussian_blur_darken` / `clue_blood_stage` / `ice_blue_glow`，新增 `avatar_circle_feather` / `portrait_edge_blend` | 仅新增 `world_*` 前缀 Shader |
| `tests/smoke_test.gd` | 新增 `_test_frontend_ui_upgrade()` | 新增 17 号自有函数 |
| `scripts/entities/InteractHotspot.gd`、`NpcAnchor.gd`、`WorldSceneBase.gd`、`Main.gd` | **不改** | 17 号负责 |

### 1.4 必须 100% 保留的 `tests/smoke_test.gd` 契约（逐条核对）
| 位置 | 契约 | 本方案处理 |
| :--- | :--- | :--- |
| `:409-418` | `StairwellFloorMenu` 名称；`FloorBtn_A_2楼` 等按钮名与 `disabled` 语义 | 仅换底板/按钮纹理，命名与禁用逻辑不动 |
| `:425` | `ItemInspectOverlay` 覆层名 | 保留 |
| `:431,433-451` | `hub.current_tab`；`select_tab` 后 **1 帧** `SubPageContainer.get_child(0)` 即为新页；`_toggle`/`_deduce`/`selected_ids`/`_select_house`/`_display_npc` | `PageTurnGhostLayer` 当帧 reparent 旧页（4.3） |
| `:465-466,1784-1789,1808,1912-1918` | 正式模式 `BodyLabel` `Rect2(510,854,880,100)`/36px/居中/`#322820`/`"无"`；Demo 模式 `Rect2(556,876,780,78)`/24px/左上；`ConfirmHint.text` 精确等于 `"点击 / Enter 确认"` 或 `"点击 / Enter 继续 (%d/%d)"`；`SpeakerNameLabel` 文本 | 几何与文本零改动；箭头独立为 `ConfirmArrow` |
| `:1270,1311,1426` | `MainHUD.time_label` 文本含 `"0 / 6"`/`"5 / 6"`/`"自由行动剩余"` | 保留 `time_label` 节点与文本格式，打孔格为独立 `SlotPunchStrip` |
| `:1281-1283` | `book.primary.text == "接取备选"`、`book.status` 含 `"/ 6"`、`TaskScroll` 为 `ScrollContainer`、`cards.get_child_count() == 11` | 印章/划线**必须作为卡片按钮的子节点**，严禁直接加进 `cards` |
| `:1312` | `todo_label` 文本含 `"接取街坊日常零工"` | 文本格式不变 |
| `:1592-1593,1979` | `UILayer/MainHUD/ControlsHintBackdrop` 存在，`position.y + size.y <= 200`，且 `TopLeftMoneyPanel.end.y <= ControlsHintBackdrop.position.y` | 节点名与 `Rect2(400,120,1120,40)` 保留，仅颜色置透明 |
| `:1974-2058` | `MoneyTrack` `Rect2(49,22,533,40)`；`add_money` 同帧 `current.size.x` 不跳变；`progress_label.text` 同帧更新；`money_tween`/`money_pulse_tween` 重启后为 `null`；面板内**不得出现** `bar_progress_frame.png` 九宫格；标签 2px 描边 `#1a120e` | 金钱面板逻辑零改动；飘字为面板外独立节点 |
| `:2145-2146` | `clue_blood_stage.gdshader` 源码含精确行 `uniform float blood_intensity : hint_range(0.0, 1.0) = 1.0;` | 该行逐字保留 |
| `:2200-2202,2450` | `BlurDimBackdrop` 材质参数名 `blur_amount`/`dim_amount` 可读写（死亡时间轴写入 `2.8`/`0.85`） | Shader 重写保持同名 uniform 与 `hint_range(0.0,5.0)`/`(0.0,0.9)` |
| `:2401-2414` | 胜利分支：`death_phase == -1`、无 `DeathSequenceRoot`、`VictoryTitle.text == "周目成功"`、`ResultCard.get_rect() == Rect2(535,125,850,810)`、存在文本 `"开启新周目"` 的按钮、不发死亡盖章信号 | 演出只动 `ResultCard` 内部子节点 `VictoryFxRoot` |
| `:2530` | Demo 首日死亡后 `ui_mgr.notice_banner == null` | `toast` 保持 `notice_banner` 变量语义与自释放 |

---

## 2. 美术资产迁移与 `.gdignore` 保护

1. 若根目录存在 `前端升级/`，确认 `前端升级/.gdignore` 为空文件（16 号骨架已创建；缺失则补建）。
2. 仅当 `前端升级/成品/` 下对应 PNG 已存在且通过 `前端升级/质检/` 像素断言时，**复制 `.png` 本体**（不复制 `.import`）到下表运行时路径；随后执行一次 `--import`。
3. **文件名契约**（16 号工作流必须按此命名交付；若成品缺失则走回退列）：

| 成品源（`前端升级/成品/…`，与 16 号镜像一致） | 运行时路径 | 规格 | 九宫格 `(L,T,R,B)` | `ui_skin_v2.assets` key | 缺失回退 |
| :--- | :--- | :---: | :---: | :--- | :--- |
| `ui/overlays/liner_diary_ruled_spread.png` | `res://assets/ui/overlays/liner_diary_ruled_spread.png` | `1420×780` RGBA | 1:1 | `task_liner` | `boards/bg_task_blurred.png` |
| `ui/overlays/liner_clue_kraft_spread.png` | `res://assets/ui/overlays/liner_clue_kraft_spread.png` | `1420×780` RGBA | 1:1 | `clue_liner` | Gallery：`boards/bg_clue_board.png`；Accusation：不叠加 |
| `ui/overlays/pad_cork_deduction_overlay.png` | `res://assets/ui/overlays/pad_cork_deduction_overlay.png` | `1020×620` RGBA | `28,28,28,28` | `deduction_pad` | `boards/bg_task_blurred.png` + `boards/overlay_clue_pins.png` |
| `ui/overlays/liner_right_page_index.png` | `res://assets/ui/overlays/liner_right_page_index.png` | `380×740` RGBA | 1:1 | `deduction_index_liner` | 不叠加 |
| `ui/overlays/overlay_map_compound_foldout.png` | `res://assets/ui/overlays/overlay_map_compound_foldout.png` | `960×640` RGBA | 1:1 | `npc_map_foldout` | `scenes/building_a_day.png` + `boards/bg_npc_sandbox.png`（现状） |
| `ui/overlays/inspect_evidence_tray.png` | `res://assets/ui/overlays/inspect_evidence_tray.png` | `540×540` RGBA | `36,36,36,36` | `inspect_tray` | 不叠加 |
| `ui/overlays/victory_cassette_overlay.png` | `res://assets/ui/overlays/victory_cassette_overlay.png` | `850×810` RGBA（中心 `Rect2(135,145,580,480)` 低对比纸面安全区） | 1:1 | `victory_overlay` | 不叠加 |
| `ui/atlas_slices/ui5/hud_tear_calendar_card.png` | `res://assets/ui/atlas_slices/ui5/hud_tear_calendar_card.png` | `360×116` | `16,26,16,14` | `hud_calendar` | `atlas_slices/ui4/bar_dark_capsule.png` |
| `ui/atlas_slices/ui5/hud_todo_ruled_slip.png` | `…/ui5/hud_todo_ruled_slip.png` | `356×216` | `20,28,20,22` | `hud_todo` | `atlas_slices/ui4/panel_dark_note.png` |
| `ui/atlas_slices/ui5/hud_pencilbox_tray.png` | `…/ui5/hud_pencilbox_tray.png` | `540×148` | `24,18,24,18` | `hud_item_tray` | 不叠加 |
| `ui/atlas_slices/ui5/panel_clipboard_popup.png` | `…/ui5/panel_clipboard_popup.png` | `512×512` | `48,64,48,52` | `popup_panel` | `retro_pack/panel_confirm_popup.png`（`12,20,12,18` ×2.5） |
| `ui/atlas_slices/ui5/btn_paper_choice_strip.png` | `…/ui5/btn_paper_choice_strip.png` | `680×74` | `36,12,20,12` | `choice_strip` | `retro_pack/btn_metal_plate.png` |
| `ui/atlas_slices/ui5/btn_metal_plate_hd.png` | `…/ui5/btn_metal_plate_hd.png` | `340×92` | `24,20,24,20` | `metal_button` | `retro_pack/btn_metal_plate.png` |
| `ui/atlas_slices/ui5/tab_bookmark_kraft_active.png` / `_idle.png` | `…/ui5/tab_bookmark_kraft_{active,idle}.png` | `180×96` | `18,14,24,14` | `bookmark_active` / `bookmark_idle` | `retro_pack/btn_metal_plate.png` + 现有 modulate 压暗 |
| `ui/atlas_slices/ui5/pin_brass_red_tack.png` | `…/ui5/pin_brass_red_tack.png` | `48×48` | 1:1 | `pin` | 程序化圆钉（`Panel`+`StyleBoxFlat` 圆角 `12`，`#8e2a25`/边 `#3a1210`） |
| `ui/atlas_slices/ui5/line_red_cotton_tile.png` | `…/ui5/line_red_cotton_tile.png` | `64×16`（水平无缝） | 平铺 | `cotton_tile` | `Line2D` 纯色 `#762c29` |
| `ui/atlas_slices/ui5/stamp_task_done.png` | `…/ui5/stamp_task_done.png` | `128×64` | 1:1 | `stamp_done` | 思源宋体 `"已办妥"` 朱砂 `#762c29` `Label`（`rotation -8°`） |
| `ui/atlas_slices/ui5/stamp_case_solved.png` | `…/ui5/stamp_case_solved.png` | `240×240` | 1:1 | `stamp_solved` | 思源宋体 `"真相查明"` 双行朱砂 `Label` + `#762c29` 3px 圆框（`DeathEndingFallbackArt` 的 `seal_frame` 绘制同法） |
| `ui/atlas_slices/ui5/avatar_unknown_charcoal_256.png` | `…/ui5/avatar_unknown_charcoal_256.png` | `256×256` | 1:1 | `avatar_unknown` | `placeholders/avatars/unknown_silhouette_256.png` |
| `ui/items_formal/item_<id>.png` ×14 | `res://assets/ui/items_formal/item_<id>.png` | `512×512`（四周 `32px` 透明边） | 1:1 | `ui_skin_v2.item_icons[<id>]` | `items.json` 原 `icon_path` |
| `ui/clues_formal/polaroid_frame_clean.png` | `res://assets/ui/clues_formal/polaroid_frame_clean.png` | `300×400`（取景窗 `Rect2(26,28,248,248)`） | 1:1 | `polaroid_frame` | `atlas_slices/ui/polaroid_13367.png` |
| `ui/clues_formal/polaroid_locked_back.png` | `…/clues_formal/polaroid_locked_back.png` | `300×400` | 1:1 | `polaroid_locked` | `atlas_slices/ui/polaroid_warning.png` |
| `ui/clues_formal/clue_illust_<key>.png` ×10 | `…/clues_formal/clue_illust_<key>.png` | `248×248` | 1:1 | `ui_skin_v2.clue_illustrations` | 无插画，仅标题文字（现状） |
| `美术源/ui{5_retro_hud_widgets,6_items_sheet,7_clues_polaroids}.png` | `美术/美术/ui{5_retro_hud_widgets,6_items_sheet,7_clues_polaroids}.png`（`.gdignore` 保护，不参与运行时加载） | `2048²` / `2304²` / `2048²` | — | 合图源归档 | 不复制亦不影响运行时 |
| `atlas_manifest_patch.json` | 增量合入 `res://assets/ui/atlas_manifest.json` 新顶层键 | JSON | — | 图集索引增量 | 保持原 4 键不变 |

> `<key>` 取值：`demolition_notice`、`flowerbed_broken`、`hairpin_half`、`store_night_window`、`worker_old_photo`、`cctv_static`、`flower_feud`、`stray_cat_night`、`ded_guarded_flowerbed`、`ded_relic_hairpin`。

---

## 3. 数据驱动配置与着色器

### 3.1 `data/config.json` 新增顶层 `"ui_skin_v2"`
```json
  "ui_skin_v2": {
    "enabled": true,
    "motion_enabled": true,
    "assets": {
      "task_liner": "res://assets/ui/overlays/liner_diary_ruled_spread.png",
      "clue_liner": "res://assets/ui/overlays/liner_clue_kraft_spread.png",
      "deduction_pad": "res://assets/ui/overlays/pad_cork_deduction_overlay.png",
      "deduction_index_liner": "res://assets/ui/overlays/liner_right_page_index.png",
      "npc_map_foldout": "res://assets/ui/overlays/overlay_map_compound_foldout.png",
      "inspect_tray": "res://assets/ui/overlays/inspect_evidence_tray.png",
      "victory_overlay": "res://assets/ui/overlays/victory_cassette_overlay.png",
      "hud_calendar": "res://assets/ui/atlas_slices/ui5/hud_tear_calendar_card.png",
      "hud_todo": "res://assets/ui/atlas_slices/ui5/hud_todo_ruled_slip.png",
      "hud_item_tray": "res://assets/ui/atlas_slices/ui5/hud_pencilbox_tray.png",
      "popup_panel": "res://assets/ui/atlas_slices/ui5/panel_clipboard_popup.png",
      "choice_strip": "res://assets/ui/atlas_slices/ui5/btn_paper_choice_strip.png",
      "metal_button": "res://assets/ui/atlas_slices/ui5/btn_metal_plate_hd.png",
      "bookmark_active": "res://assets/ui/atlas_slices/ui5/tab_bookmark_kraft_active.png",
      "bookmark_idle": "res://assets/ui/atlas_slices/ui5/tab_bookmark_kraft_idle.png",
      "pin": "res://assets/ui/atlas_slices/ui5/pin_brass_red_tack.png",
      "cotton_tile": "res://assets/ui/atlas_slices/ui5/line_red_cotton_tile.png",
      "stamp_done": "res://assets/ui/atlas_slices/ui5/stamp_task_done.png",
      "stamp_solved": "res://assets/ui/atlas_slices/ui5/stamp_case_solved.png",
      "avatar_unknown": "res://assets/ui/atlas_slices/ui5/avatar_unknown_charcoal_256.png",
      "polaroid_frame": "res://assets/ui/clues_formal/polaroid_frame_clean.png",
      "polaroid_locked": "res://assets/ui/clues_formal/polaroid_locked_back.png"
    },
    "nine_patch": {
      "deduction_pad": [28, 28, 28, 28],
      "inspect_tray": [36, 36, 36, 36],
      "hud_calendar": [16, 26, 16, 14],
      "hud_todo": [20, 28, 20, 22],
      "hud_item_tray": [24, 18, 24, 18],
      "popup_panel": [48, 64, 48, 52],
      "choice_strip": [36, 12, 20, 12],
      "metal_button": [24, 20, 24, 20],
      "bookmark_active": [18, 14, 24, 14],
      "bookmark_idle": [18, 14, 24, 14]
    },
    "item_icons": {
      "item_demolition_notice": "res://assets/ui/items_formal/item_demolition_notice.png",
      "item_cassette_flyer": "res://assets/ui/items_formal/item_cassette_flyer.png",
      "item_milk_cup": "res://assets/ui/items_formal/item_milk_cup.png",
      "item_candy": "res://assets/ui/items_formal/item_candy.png",
      "item_flower_bookmark": "res://assets/ui/items_formal/item_flower_bookmark.png",
      "item_cassette_player": "res://assets/ui/items_formal/item_cassette_player.png",
      "item_comic_book": "res://assets/ui/items_formal/item_comic_book.png",
      "item_fresh_flower": "res://assets/ui/items_formal/item_fresh_flower.png",
      "item_garden_trowel": "res://assets/ui/items_formal/item_garden_trowel.png",
      "item_gold_earring": "res://assets/ui/items_formal/item_gold_earring.png",
      "item_hairpin_half": "res://assets/ui/items_formal/item_hairpin_half.png",
      "item_monitor_tape": "res://assets/ui/items_formal/item_monitor_tape.png",
      "item_toolbox_oil": "res://assets/ui/items_formal/item_toolbox_oil.png",
      "item_withered_flower": "res://assets/ui/items_formal/item_withered_flower.png"
    },
    "clue_illustrations": {
      "by_id": {
        "CLUE_A1": "demolition_notice", "CLUE_A3": "demolition_notice", "CLUE_A4": "demolition_notice",
        "CLUE_A8": "cctv_static", "CLUE_A9": "flowerbed_broken", "CLUE_C11": "flowerbed_broken",
        "CLUE_C04": "hairpin_half", "CLUE_C01": "store_night_window", "CLUE_C07": "store_night_window",
        "CLUE_A7": "worker_old_photo", "CLUE_C06": "worker_old_photo",
        "CLUE_C08": "stray_cat_night", "CLUE_C13": "stray_cat_night",
        "CLUE_DED_01": "ded_guarded_flowerbed", "CLUE_DED_02": "ded_relic_hairpin"
      },
      "by_category": { "main": "store_night_window", "fuzzy": "worker_old_photo", "smoke": "flower_feud", "deduced": "ded_guarded_flowerbed" },
      "path_format": "res://assets/ui/clues_formal/clue_illust_%s.png"
    },
    "hud": {
      "controls_hint_fade_delay_sec": 6.0,
      "controls_hint_idle_alpha": 0.32,
      "slot_colors": { "past": "#82776b", "current": "#a9dcdf", "future": "#f3dfb6", "play": "#c9a14a", "night": "#3d4f6b" },
      "gain_float_rise_px": 26.0,
      "gain_float_sec": 0.7
    },
    "motion": {
      "overlay_fade_sec": 0.14,
      "page_fold_out_sec": 0.11,
      "page_unfold_sec": 0.16,
      "card_fly_in_sec": 0.18,
      "portrait_slide_sec": 0.2,
      "thread_sag_px": 14.0,
      "thread_points": 9,
      "thread_snap_sec": 0.22,
      "thread_fail_shake_px": 6.0,
      "thread_fail_sec": 0.36,
      "polaroid_tilt_max_deg": 2.5,
      "victory_overlay_fade_sec": 0.4,
      "victory_stamp_delay_sec": 0.9,
      "victory_stamp_sec": 0.16
    },
    "portrait_tint": {
      "night": { "env": "#9fb4d6", "strength": 0.28, "rim": "#ffc77a", "rim_strength": 0.35 },
      "rain":  { "env": "#8fa6c4", "strength": 0.32, "rim": "#ffc77a", "rim_strength": 0.30 }
    }
  },
```

### 3.2 `UIManager.gd` 新增皮肤辅助（全部 UI 脚本统一调用，禁止各自读 config）
```gdscript
func ui_skin_enabled() -> bool:
	return bool(GameConfig.get_section("ui_skin_v2").get("enabled", false))

func ui_motion_enabled() -> bool:
	return ui_skin_enabled() and bool(GameConfig.get_section("ui_skin_v2").get("motion_enabled", true))

func skin_path(key: String, legacy_path: String = "") -> String:
	if not ui_skin_enabled():
		return legacy_path
	var path: String = String(GameConfig.get_section("ui_skin_v2").get("assets", {}).get(key, ""))
	return path if not path.is_empty() and ResourceLoader.exists(path) else legacy_path

func has_skin_asset(key: String) -> bool:
	return ui_skin_enabled() and skin_path(key, "") != ""

func skin_margins(key: String, legacy: Vector4) -> Vector4:
	var data: Array = GameConfig.get_section("ui_skin_v2").get("nine_patch", {}).get(key, [])
	return Vector4(float(data[0]), float(data[1]), float(data[2]), float(data[3])) if has_skin_asset(key) and data.size() == 4 else legacy

func resolve_item_icon(item_id: String) -> String:
	var legacy: String = String(GameConfig.get_item_def(item_id).get("icon_path", "res://assets/placeholders/items/item_cassette_flyer.png"))
	if not ui_skin_enabled():
		return legacy
	var formal: String = String(GameConfig.get_section("ui_skin_v2").get("item_icons", {}).get(item_id, ""))
	return formal if not formal.is_empty() and ResourceLoader.exists(formal) else legacy

func resolve_clue_illustration(clue_id: String) -> String:  # 返回 "" 表示无插画
	if not ui_skin_enabled():
		return ""
	var cfg: Dictionary = GameConfig.get_section("ui_skin_v2").get("clue_illustrations", {})
	var key: String = String(cfg.get("by_id", {}).get(clue_id, cfg.get("by_category", {}).get(String(ClueManager.clues_by_id.get(clue_id, {}).get("category", "")), "")))
	var path: String = String(cfg.get("path_format", "")) % key if not key.is_empty() else ""
	return path if not path.is_empty() and ResourceLoader.exists(path) else ""

func make_skin_layer(parent: Node, key: String, legacy_path: String, bounds: Rect2, node_name: String) -> Control:
	# 有九宫格配置且使用新资产 → NinePatchRect(pixel_scale=1.0)；否则 make_texture；legacy 为空且无新资产 → 返回 null
	...
```
- `make_button()` 的 `borders` 字典追加 `choice_strip`、`metal_button`(hd)、`bookmark_active`、`bookmark_idle` 四个新路径 → 边距取 3.1 `nine_patch`；文字色：`choice_strip`/`bookmark_*` 用 `#30291f`，`metal_button` 沿用现逻辑。
- `make_button()` 默认 `path` 参数保持 `res://assets/ui/retro_pack/btn_metal_plate.png` 不变；在函数体首行做 `if path == DEFAULT_METAL: path = skin_path("metal_button", DEFAULT_METAL)`。**`LoopEndOverlay._make_ending_button` 与 `StartupScreen` 显式传入的旧路径不受影响**（它们传的就是旧路径 → 同样会被替换为 hd 版，属于预期视觉升级；按钮 `Rect2` 与文案不变，测试 `:2284-2285` 只校验几何与文本）。

### 3.3 `shaders/gaussian_blur_darken.gdshader`（GL Compatibility 安全重写，uniform 同名）
```glsl
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float blur_amount : hint_range(0.0, 5.0) = 2.6;
uniform float dim_amount : hint_range(0.0, 0.9) = 0.52;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.35;
uniform float grain_amount : hint_range(0.0, 0.05) = 0.015;

float hash12(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
    // 9-tap 十字+对角像素偏移：即使驱动未生成屏幕 mipmap，也能得到柔焦而非块状伪影。
    float lod = blur_amount * 0.6;
    vec2 px = SCREEN_PIXEL_SIZE * (1.0 + blur_amount * 1.6);
    vec3 acc = textureLod(screen_texture, SCREEN_UV, lod).rgb * 0.20;
    acc += textureLod(screen_texture, SCREEN_UV + vec2(px.x, 0.0), lod).rgb * 0.12;
    acc += textureLod(screen_texture, SCREEN_UV - vec2(px.x, 0.0), lod).rgb * 0.12;
    acc += textureLod(screen_texture, SCREEN_UV + vec2(0.0, px.y), lod).rgb * 0.12;
    acc += textureLod(screen_texture, SCREEN_UV - vec2(0.0, px.y), lod).rgb * 0.12;
    acc += textureLod(screen_texture, SCREEN_UV + px * vec2(0.7, 0.7), lod).rgb * 0.08;
    acc += textureLod(screen_texture, SCREEN_UV + px * vec2(-0.7, 0.7), lod).rgb * 0.08;
    acc += textureLod(screen_texture, SCREEN_UV + px * vec2(0.7, -0.7), lod).rgb * 0.08;
    acc += textureLod(screen_texture, SCREEN_UV + px * vec2(-0.7, -0.7), lod).rgb * 0.08;
    float vig = smoothstep(0.30, 0.95, length((SCREEN_UV - vec2(0.5)) * vec2(1.15, 1.0)));
    float dim = clamp(dim_amount * (1.0 + (vig - 0.5) * vignette_strength * 1.2), 0.0, 0.95);
    vec3 col = mix(acc, vec3(0.08, 0.06, 0.05), dim);
    col += (hash12(floor(SCREEN_UV / SCREEN_PIXEL_SIZE)) - 0.5) * grain_amount * dim_amount;
    COLOR = vec4(col, 1.0);
}
```

### 3.4 `shaders/clue_blood_stage.gdshader`（阶段 2 有界毛细下渗，签名不变）
- 文件头全部 6 个 uniform **逐字保留**（尤其 `uniform float blood_intensity : hint_range(0.0, 1.0) = 1.0;`）；`blood_stage == 0`、`== 1` 分支与 `COLOR.a *= paper_opacity;` **逐字保留**（死亡档案 `stage=1` 时间轴快照依赖）。
- 新增 `fbm()`（3 层 `noise` 叠加），仅替换 `blood_stage >= 2` 中 `drip_front`/`streak` 两行：
```glsl
float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 3; i++) {
        v += a * noise(p);
        p *= 2.03;
        a *= 0.5;
    }
    return v;
}
// …blood_stage >= 2 分支内：
float drip_x = noise(vec2(UV.x * 18.0, 1.0));
float fiber = fbm(vec2(UV.x * 22.0, UV.y * 3.0));
// 有界呼吸前缘 0.18..0.68：缓慢渗出/回吸，不再循环扫描
float front = 0.18 + 0.50 * (0.5 + 0.5 * sin(TIME * blood_flow_speed * 0.6 + drip_x * 6.2832));
float streak = step(0.45, drip_x)
    * smoothstep(front + 0.04, front - 0.10, UV.y + (fiber - 0.5) * 0.08)
    * smoothstep(0.06, 0.12, UV.y)
    * (0.55 + 0.45 * fiber);
```

### 3.5 `shaders/ice_blue_glow.gdshader`（双圈羽化 + 可选呼吸，默认行为不变）
- 新增 `uniform float pulse_speed : hint_range(0.0, 6.0) = 0.0;`（默认 `0.0` → 与旧版亮度一致）。
- 采样改为内圈 `0.5 * outline_width` 与外圈 `1.0 * outline_width` 各 8 向：`edge = clamp(max(a_inner, a_outer * 0.6) - base.a, 0.0, 1.0)`；`float pulse = pulse_speed > 0.0 ? 0.98 + 0.10 * sin(TIME * pulse_speed) : 1.0;` 乘入 `glow_intensity`。主色仍为 `vec4(0.42, 0.84, 1.0, 1.0)`。

### 3.6 新增 `shaders/avatar_circle_feather.gdshader`（替代 `NpcSandboxPanel` 运行期 `Shader.new()`）
```glsl
shader_type canvas_item;
uniform float feather : hint_range(0.0, 0.2) = 0.03;
uniform float sepia_vignette : hint_range(0.0, 1.0) = 0.0;

void fragment() {
    vec4 base = texture(TEXTURE, UV);
    float d = distance(UV, vec2(0.5));
    float edge = 1.0 - smoothstep(0.5 - feather, 0.5, d);
    vec3 sepia = vec3(dot(base.rgb, vec3(0.393, 0.769, 0.189)), dot(base.rgb, vec3(0.349, 0.686, 0.168)), dot(base.rgb, vec3(0.272, 0.534, 0.131)));
    vec3 col = mix(base.rgb, mix(base.rgb, sepia, 0.35), sepia_vignette);
    col *= 1.0 - sepia_vignette * 0.25 * smoothstep(0.25, 0.5, d);
    COLOR = vec4(col, base.a * edge);
}
```
> `feather = 0.03` 时与旧内联 `smoothstep(0.47, 0.5, d)` 完全等价；在 `NpcSandboxPanel` 顶部 `const AVATAR_SHADER: Shader = preload("res://shaders/avatar_circle_feather.gdshader")` 并在循环外共享一份 `ShaderMaterial`。

### 3.7 新增 `shaders/portrait_edge_blend.gdshader`（对话立绘底边羽化 + 日夜受光）
```glsl
shader_type canvas_item;
uniform float fade_start : hint_range(0.5, 1.0) = 0.86;
uniform vec4 env_tint : source_color = vec4(1.0);
uniform float tint_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.78, 0.48, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.0;
uniform float rim_side = 1.0;

void fragment() {
    vec4 base = texture(TEXTURE, UV);
    float fade = 1.0 - smoothstep(fade_start, 1.0, UV.y);
    vec3 col = mix(base.rgb, base.rgb * env_tint.rgb, tint_strength);
    float outside = texture(TEXTURE, UV + vec2(rim_side * TEXTURE_PIXEL_SIZE.x * 6.0, 0.0)).a;
    col += rim_color.rgb * clamp(base.a - outside, 0.0, 1.0) * rim_strength;
    COLOR = vec4(col, base.a * fade);
}
```
> 全部 Shader 均为 `canvas_item`，无 `BackBufferCopy`、无 3D/HDR/Compute 依赖；仅 `gaussian_blur_darken` 保留原有 `hint_screen_texture`（现状即如此）。

---

## 4. 分模块实现规范

### 4.1 `UIManager.gd`
1. **入场淡入**：`push_overlay(page)` 末尾，若 `ui_motion_enabled()` 且 `not page.has_method("is_mandatory")` 且 `not page.has_method("set_timeline_time")`：`page.modulate.a = 0.0` → `create_tween().bind_node(page)` 在 `overlay_fade_sec` 内到 `1.0`。**不缩放根节点**（避免 `BlurDimBackdrop` 露边）；`LoopEndOverlay`/`DemoDeathTransitionOverlay` 豁免。
2. **通用弹窗**（`show_choices` / `show_stairwell_floor_menu`）：底板改为 `make_nine_patch(page, skin_path("popup_panel", 旧路径), Rect2(460,90,1000,900), skin_margins("popup_panel", Vector4(12,20,12,18)), 1.0 if has_skin_asset("popup_panel") else 2.5)`；标题改用 `get_dialogue_font("important")` `34px` `#30291f`，下方 `ColorRect` 分隔线 `Rect2(600, 262, 720, 2)` `#762c29`；列表按钮 `path = skin_path("choice_strip", 默认金属)`；`FloorBtn_*` 命名、`custom_minimum_size`、`disabled` 与 `modulate` 逻辑**原样保留**。悬停右移 `+6px`：`mouse_entered/exited` 中 Tween `position:x`（`ui_motion_enabled()` 才启用）。
3. **`show_accusation_menu`**：保留 `bg_diary_plain.png`；若 `has_skin_asset("clue_liner")` 在 `Rect2(250,150,1420,780)` 叠加衬页层 `AccusationLiner`；嫌疑人按钮改为 `300×88` 档案签：左侧 `56×56` 圆形头像（`avatar_path` + `avatar_circle_feather`），`toggled` 为 `true` 时在按钮内叠 `SelectedCircle`（`#762c29` 3px 圆框 `Panel`）并启用 `ice_blue_glow`；标题右侧新增 `AccuseCountLabel`（`"已指认 %d 人"`）。`LoopSaveManager.accuse(selected)` 调用与 `close_top()`/`toast` 不变。
4. **`toast`**：保留 `notice_banner`/`notice` 变量与 `CluePromptBanner` 名、`2.8s + 0.4s` 自释放；`ui_motion_enabled()` 时入场 `position.y 152 → 180`（`0.18s` `TRANS_BACK`/`EASE_OUT`）+ `modulate.a 0 → 1`；Tween 继续 `bind_node(fading_banner)`。

### 4.2 `MainHUD.gd`
```text
MainHUD
├─ TopLeftMoneyPanel（零改动）
├─ MoneyGainFloatLabel（瞬态 Label，面板外 Rect2(420, 70, 200, 30)，仅 delta>0 时生成）
├─ CalendarCard（make_skin_layer: hud_calendar ← ui4/bar_dark_capsule，Rect2(1538, 20, 350, 112)）
│  ├─ time_label（原 Label 对象，Rect2(1554, 22, 316, 64)，文本格式不变）
│  └─ SlotPunchStrip（Control，Rect2(1566, 88, 294, 26)，7 个 SlotPunch_1..7 子节点）
├─ TodoSlip（make_skin_layer: hud_todo ← ui4/panel_dark_note，Rect2(1538, 136, 350, 196)）
│  └─ todo_label（原 Label，颜色：新资产时 #322820，回退时 #f4e4c1）
├─ ControlsHintBackdrop（ColorRect，Rect2(400,120,1120,40) 不变；skin 开启时 color.a = 0）
│  └─ ControlsHintSlip（make_skin_layer: choice_strip ← 无，铺满父节点；无新资产时不创建）
├─ ControlsHintLabel（原提示 Label，命名补齐）
├─ ItemTray（make_skin_layer: hud_item_tray，Rect2(620, 810, 640, 155)，visible 与 ItemBar 同步）
├─ ItemBar / InventoryToggle / 日记本 / 本时段事项 / 下一时段（名称与 Rect 不变）
└─ DiaryBadge（TextureRect，retro_pack/badge_alert_bookmark.png，Rect2(150, 840, 36, 60)，默认隐藏）
```
1. **金钱面板**：`_build_money_panel`、`_refresh_money_fills`、`_set_money_widths`、`_pulse_money_marker` **零改动**。`_on_money_changed` 中 `delta > 0` 且 `ui_motion_enabled()` 时额外调用 `_spawn_gain_float(delta)`：新建 `MoneyGainFloatLabel`（`"+%.2f 元"`，`#ffd47a`，2px `#1a120e` 描边），Tween `position.y -= gain_float_rise_px` + `modulate.a → 0`，完成后 `queue_free`；Tween 存于 `money_float_tween`，`_on_loop_restarted` 与 `_on_save_loaded` 中 kill 并释放残留节点。
2. **打孔格**：`_refresh()` 末尾调用 `_refresh_slot_strip()`：对 `slot ∈ 1..7`，`SlotPunch_<slot>` 为 `34×22` `Panel`（`StyleBoxFlat` 圆角 `11`），按 `slot < current → past`、`== current → current`、`> current → future` 取色；`TimeSystem.is_play_slot()` 规则下的玩耍格叠加 `play` 色描边，`slot >= 6` 的 future 格用 `night` 色；每格 `set_meta("state", "past"|"current"|"future")`。当前格 `ui_motion_enabled()` 时 `modulate` 呼吸（`1.0 ↔ 1.25`，`1.2s` 循环 Tween，存于 `slot_pulse_tween`，刷新前 kill）。
3. **操作提示**：`ui_skin_enabled()` 时 `ControlsHintBackdrop.color = Color(0,0,0,0)`；`_ready` 后 `controls_hint_fade_delay_sec` 秒将 `ControlsHintSlip` 与 `ControlsHintLabel` 的 `modulate.a` Tween 至 `controls_hint_idle_alpha`。
4. **强制事件提示**：在既有 `_process` 中（已每帧轮询背包）加入 `var pending := TaskManager.has_pending_forced_event()`，状态变化时将 `advance_button.text` 在 `"下一时段 →"` / `"待处理事件 →"` 间切换，`pending` 时按钮 `modulate` 朱砂脉动（`Color(1.15,0.82,0.78) ↔ WHITE`）。
5. **日记本角标**：连接 `ClueManager.clue_unlocked` 与 `NpcManager.npc_met` → `DiaryBadge.show()`；`UIManager.overlay_closed` 名为 `NotebookHub` 时隐藏。仅内存状态，**不写存档**。
6. **道具图标**：`_refresh_items` 中 `String(item["icon_path"])` 替换为 `UIManager.resolve_item_icon(item_id)`。

### 4.3 `NotebookHub.gd`（翻页阻尼 + 单帧子页契约）
```text
NotebookHub
├─ BlurDimBackdrop
├─ BookBackground（bg_diary_hub.png，Rect2(120,68,1680,945)，零改动）
├─ PageTurnGhostLayer（Control，FULL_RECT，MOUSE_FILTER_IGNORE）  ← 新增，位于 SubPageContainer 之前
├─ SubPageContainer（任何时刻只有 1 个子节点 = 当前页）
├─ Bookmark_task / Bookmark_clue / Bookmark_npc（bookmarks 字典值，Rect2(108, 318 + i*122, 168, 96)）
└─ 关闭按钮
```
```gdscript
func select_tab(tab: String) -> void:
	if tab == current_tab:
		return
	current_tab = tab
	for child: Node in page_container.get_children():
		if UIManager.ui_motion_enabled() and child is Control:
			_fold_out_ghost(child as Control)   # reparent → ghost 层，禁鼠标，0.11s scale.x 1→0.96 + alpha 1→0，结束 queue_free
		else:
			page_container.remove_child(child)
			child.queue_free()
	var page: Control = (load("res://scenes/ui/" + String(names.get(tab, "TaskBookPanel")) + ".tscn") as PackedScene).instantiate()
	page_container.add_child(page)              # 同帧挂入：get_child(0) 即新页
	if UIManager.ui_motion_enabled():
		page.pivot_offset = Vector2(960, 540)
		page.scale = Vector2(0.96, 1.0)
		page.modulate.a = 0.0
		var t := create_tween().bind_node(page).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(page, "scale", Vector2.ONE, page_unfold_sec)
		t.tween_property(page, "modulate:a", 1.0, page_unfold_sec)
	_refresh_bookmarks(tab)
```
- `_fold_out_ghost`：`child.reparent(ghost_layer)`；对 `child.find_children("*", "Control", true, false)` 全部置 `MOUSE_FILTER_IGNORE`；Tween `bind_node(child)`，结束回调 `child.queue_free()`。**不得**禁用其 `process_mode`（否则绑定 Tween 暂停）。
- `_refresh_bookmarks(tab)`：激活签（`tab` 或 `deduction` 时的 `clue`）使用 `bookmark_active` 纹理、`position.x = 94`；其余用 `bookmark_idle`、`position.x = 108`、`modulate = Color(0.72,0.66,0.58)`；无新资产时保持现状金属按钮 + `Color(0.55,0.55,0.55)` 压暗。按钮左侧叠 `28×28` `retro_pack/icon_book_{task,clue,npc}.png`。

### 4.4 `TaskBookPanel.gd`
1. `BgTask` 节点名保留：`texture` 路径改为 `skin_path("task_liner", "res://assets/ui/boards/bg_task_blurred.png")`，`Rect2(250,150,1420,780)`（新资产）或原 `Rect2(270,145,1420,760)`（回退）。
2. 卡片仍由 `make_button(cards, "", …, task_tag_card.png)` 创建，`button.get_child(0)` 仍为纸张 `TextureRect`（`ice_blue_glow` 挂载不变）。**已完成卡**额外在**按钮内部**追加：`DoneStrike`（`Line2D`，`(30,58)→(335,50)`，`width 3`，`#30291f` α0.8）与 `DoneStamp`（`make_skin_layer("stamp_done", …)` 或回退朱砂 `Label`，本地 `Rect2(230, 46, 112, 56)`，`rotation_degrees = -8`）；`button.modulate` 压暗逻辑保留。
3. 替换模式且 `selected_old` 非空时，`status` 下方新增 `SwapCompareLabel`（`"[%s] ⇄ [%s]"`，新备选未选时显示 `"请选择备选"`）——**不是** `cards` 的子节点。

### 4.5 `ClueGalleryPanel.gd`
1. 底板：`has_skin_asset("clue_liner")` 时加载衬页 `GalleryLiner`（`Rect2(250,150,1420,780)`）并**不再**加载 `bg_clue_board.png`；否则维持现状。
2. 挂绳：`GalleryCord`（`Line2D`，3 段折线 `(330,262)→(840,288)→(1270,280)→(1640,262)`，`width 2.5`，`#8a7458`）+ 每张相纸顶端一枚图钉（`pin` 或程序化圆钉）。
3. 相纸：已解锁用 `skin_path("polaroid_frame", polaroid_13367)`，未解锁用 `skin_path("polaroid_locked", polaroid_warning)`；`pivot_offset = size/2`，`rotation_degrees = float(posmod(clue_id.hash(), 51) - 25) / 10.0`（确定性 `±2.5°`）。若 `resolve_clue_illustration(id)` 非空，在取景窗本地 `Rect2(26,28,248,248)` 叠插画；底部胶带区新增 `ClueCodeLabel`：`_clue_code("CLUE_A8") → "A-08"`、`"CLUE_A2_1" → "A-02·1"`、`"CLUE_C04" → "C-04"`、`"CLUE_DED_01" → "DED-01"`（`#30291f`，`22px`）；标题仍按现状渲染（有插画时移至取景窗下方 `Rect2(35, 290, 230, 40)`）。
4. `DetailPopup`：保留节点名；`ui_motion_enabled()` 时以被点卡片中心为起点 `scale 0.6→1.0` + `alpha 0→1`（`card_fly_in_sec`）。

### 4.6 `ClueDeductionPanel.gd`（棉线物理与合成反馈）
```text
ClueDeductionPanel
├─ DeductionPad（skin: deduction_pad，NinePatch Rect2(300,190,1020,620)）│ 回退：bg_task_blurred + overlay_clue_pins（现状）
├─ DeductionIndexLiner（skin: deduction_index_liner，Rect2(1355,150,380,740)）│ 回退：不创建
├─ DeductionSlots（note_area）
│  ├─ CottonThread_<i>（Node2D）
│  │  ├─ ThreadShadow（Line2D，width 5.0，Color(0.08,0.04,0.03,0.42)，整体偏移 (3,5)）
│  │  └─ ThreadMain（Line2D，width 3.2，#762c29；cotton_tile 存在时 texture + LINE_TEXTURE_TILE + texture_repeat ENABLED）
│  ├─ 便签卡按钮（make_button，card_note_detail.png，现状 + 血渍 Shader + 冰蓝描边）
│  └─ Pin_<i>（图钉，卡片顶边中点 origin + (155, 6)）
├─ ThreadHub（中心汇聚铆钉，(810,500)）
├─ DeductionFxLayer（Control，IGNORE；合成动画的瞬态副本层）
├─ CollectedClueList / preview / result_label / 推理 / 清空 / 返回线索本（名称与位置不变；右侧列表按钮 path = skin_path("choice_strip", 默认)）
```
1. **悬垂曲线**：`_thread_points(a, b, sag) -> PackedVector2Array`，`thread_points = 9`，二次贝塞尔控制点 `(a+b)/2 + Vector2(0, 2*sag)`（中点下垂 `sag`）；`_refresh()` 中以 `sag = thread_sag_px` 生成。
2. **成功**：`_deduce()` 中 `attempt_deduction` 返回 `success` 后、在**原同步逻辑之前**调用 `_play_success_fx()`：将当前 `note_area` 子节点 `reparent` 到 `DeductionFxLayer`，Tween `sag 14→0`（`thread_snap_sec`，`tween_method` 重建点）→ 线条 `modulate` 闪 `Color(1.6,0.7,0.6)` → 卡片向 `(810,500)` 收拢淡出 → `queue_free`；随后**同帧**执行原有 `selected_ids = [output]; _refresh(); preview/result_label` 赋值（`:445` 同帧断言）。
3. **失败**：对现存 `CottonThread_*` 执行 `tween_method`：`offset_x = thread_fail_shake_px * sin(t*40) * (1-t)`（`thread_fail_sec`），结束复位；`result_label.text` 原文不变。
4. `ui_motion_enabled() == false` 时仅保留静态悬垂曲线，不播放 2/3。

### 4.7 `NpcSandboxPanel.gd`（去挖洞穿帮 + 赠礼越界修复）
1. `has_skin_asset("npc_map_foldout")`：在 `Rect2(280,215,960,640)` 加载 `NpcMapFoldout`，**不再**加载 `building_a_day.png` 与 `bg_npc_sandbox.png`；住户按钮改为牛皮纸门牌（`choice_strip`，`200×64`），位置按 `config.json -> ui_skin_v2` 未来可扩展，首版沿用现网格公式但 `y` 起点改为 `420`。回退：现状两层原样加载（`SandboxBg` 名保留）。
2. 头像：`unknown` 路径改为 `skin_path("avatar_unknown", "res://assets/placeholders/avatars/unknown_silhouette_256.png")`；遮罩改用 3.6 预加载共享材质。
3. **`RightPolaroidDetail` 重排（无论皮肤开关均生效，属 Bug 修复）**：
   - 详情卡 `Rect2(1355, 220, 390, 560)`；头像 `Rect2(1460, 270, 175, 175)`；资料文本 `Rect2(1410, 455, 280, 245)`；
   - 赠礼区 `GiftScroll`（`ScrollContainer`，`Rect2(1360, 790, 380, 120)`，横向禁用）内 `GiftList`（`VBoxContainer`，`separation 6`），按钮 `custom_minimum_size = Vector2(360, 50)`；
   - **断言目标**：任意礼物数量下，所有赠礼按钮的 `get_global_rect()` 完全落在 `GiftScroll` 可视区或可滚动区内，且 `GiftScroll.get_global_rect().end.y <= 1080`。

### 4.8 `DialogueOverlay.gd`（硬约束优先）
1. **严禁**改动 `display_dialogue()` 中两种模式下 `body_label` 的 `position/size/font_size/alignment/color/text` 赋值及 `pages` 逻辑；`confirm_hint.text` 赋值逐字保留。
2. `speaker_label` 可微调为 `Rect2(582, 827, 336, 36)`（无测试约束，仅对齐皮革名牌）。`confirm_hint` 位置移至 `Rect2(1145, 932, 245, 34)`、颜色 `#322820`、去除深色投影；新增同级 `ConfirmArrow`（`Label` `"▾"`，`Rect2(1392, 932, 24, 34)`，`#762c29`），`ui_motion_enabled()` 时 `position.y` 循环 `±3px`。
3. 立绘：兜底路径改为 `res://assets/characters/portraits/he_zhiyong_bust.png`；挂载 `portrait_edge_blend.gdshader` 材质：`TimeSystem.current_day == GameConfig rain_day` 用 `portrait_tint.rain`，`TimeSystem.is_night_slot()` 用 `night`，否则 `tint_strength = rim_strength = 0`。`ui_motion_enabled()` 时每次 `display_dialogue` kill 旧 Tween 后 `position.x 96 → 120` + `modulate.a 0 → 1`（`portrait_slide_sec`）。

### 4.9 `ItemInspectOverlay.gd`
1. 节点名 `ItemBigIcon`、`ItemDescCard` 保留；`display_item` 中纹理路径改为 `UIManager.resolve_item_icon(item_id)`。
2. `has_skin_asset("inspect_tray")` 时在图标下方叠 `EvidenceTray`（NinePatch `Rect2(290, 270, 540, 540)`，`rotation_degrees = -2.5`）。
3. 微交互（`ui_motion_enabled()`）：`_process` 读取 `get_local_mouse_position()`，在 `ItemBigIcon` 区域内计算归一化偏移 `n ∈ [-1,1]²`，`ItemBigIcon.rotation_degrees = -2.5 + n.x*4`、`position = 基准 + n*8`（`lerp` 平滑 `0.18`）；新增 `InspectZoomButton`（`"放大检视"`，`Rect2(900, 890, 260, 72)`）切换 `scale 1.0 ↔ 1.45`（`pivot` 居中，`0.16s`）。
4. 说明卡：标题改用思源宋体；新增 `ItemCategoryLabel`（`quest → "关键物证"`、`gift → "街坊赠礼 · 好感 +%d"`，取 `affection_bonus`）。

### 4.10 `LoopEndOverlay.gd`（仅胜利分支）
- **死亡分支、`configure_death_ending`、`set_timeline_time`、`skip_to_stamped` 全部零改动**。
- `_build_victory_result()`：在原 `ResultCard` 创建后：
```text
ResultCard（card_note_detail.png，Rect2(535,125,850,810)，节点与 Rect 不变）
└─ VictoryFxRoot（Control，本地 Rect2(0,0,850,810)，IGNORE）
   ├─ VictoryCassetteOverlay（skin: victory_overlay，本地 Rect2(0,0,850,810)，缺失则不创建）
   └─ CaseSolvedStamp（skin: stamp_solved 或程序化回退，本地中心 (755, 695)，192×192，rotation -7.2°）
```
- 演出（`ui_motion_enabled()`）：`VictoryCassetteOverlay.modulate.a 0→1`（`victory_overlay_fade_sec`）；`victory_stamp_delay_sec` 后 `CaseSolvedStamp` `scale 1.6→1.0` + `alpha 0→1`（`victory_stamp_sec`，`TRANS_QUINT`/`EASE_IN`），随后 `VictoryFxRoot.position` 走 4 帧微震 `[(4,-3),(-4,2),(2,-1),(0,0)]`（**只动 `VictoryFxRoot`，`ResultCard` 位置不变**）。点击/Enter 任意时刻调用 `_finish_victory_fx()`（kill Tween 并直接写终态）。**不发任何死亡盖章信号**，`death_phase` 保持 `-1`，`"开启新周目"` 按钮原样。

---

## 5. 双态回退总表

| 模块 | 新资产就绪（版本 B） | 新资产缺失 / `enabled=false`（版本 A） |
| :--- | :--- | :--- |
| NotebookHub 书签 | 牛皮纸折角签 + 抽出位移 | 原金属按钮 + 压暗（**翻页阻尼与 ghost 层仍生效**） |
| TaskBook | 横线活页衬纸 + 朱砂“已办妥”章 | `bg_task_blurred.png` + 回退朱砂 Label 章 |
| ClueGallery | 牛皮衬页 + 净框拍立得 + 物证插画 + 反扣背板 | `bg_clue_board.png` + 原拍立得（编号胶带、倾角、挂绳仍生效） |
| ClueDeduction | 软木垫板 + 索引衬纸 + 铜钉 + 棉线纹理 | 原两层底图 + 程序化圆钉 + 纯色悬垂线（动画仍生效） |
| NpcSandbox | 折页导览图 + 炭笔剪影 | 原挖洞底图 + 原占位剪影（**赠礼越界修复仍生效**） |
| HUD | 手撕日历 + 作业本签 + 文具盒托盘 | 原胶囊/黑板（打孔格、飘字、强制事件提示、角标仍生效） |
| 弹窗/按钮 | 木夹板 + 信纸选项条 + 高清铭牌 | 原像素绿框 ×2.5 + 原金属按钮（标题字体/分隔线/悬停位移仍生效） |
| 对话 | 立绘羽化与日夜受光 + 箭头 | 同左（不依赖新资产） |
| 物证检视 | 正式道具图 + 证物托盘 | 原占位图（倾斜视差/放大仍生效） |
| 胜利结算 | 磁带归档插画 + 结案章 | 仅程序化结案章 |

---

## 6. `tests/smoke_test.gd` 自动化验收

保持隔离存档 `res://tests/.runtime/smoke_loop.json` 与既有全部测试零删减（尤其 1.4 表），在 `_run_all_tests()` 末尾新增 **`_test_frontend_ui_upgrade()`**（`-s` 脚本内一律使用内置类型与 `.call/.get`）：

1. **配置与只读锁**：
   - `config_mgr.get_section("ui_skin_v2")` 存在且含 `assets`/`nine_patch`/`item_icons`(14 项)/`clue_illustrations`/`motion`；每个 `nine_patch` 值为 4 元整数数组。
   - 若 16 号工作流定义的 `basemap_sha256_lock.json` 存在（路径以 16 号为准，默认 `res://前端升级/工作流/basemap_sha256_lock.json`，`FileAccess` 可直接读取 `.gdignore` 目录内文件）：逐项 `FileAccess.get_sha256(path) == 记录值`（世界底图与既有 UI PNG 未被改动）。
   - 若新资产已导入：逐张校验 2 节尺寸与 `detect_alpha() != ALPHA_NONE`。
2. **Shader 源码契约**：`clue_blood_stage` 仍含精确 `blood_intensity` 行且含 `fbm(`；`gaussian_blur_darken` 含 `uniform float blur_amount : hint_range(0.0, 5.0)` 与 `uniform float dim_amount : hint_range(0.0, 0.9)`；`ice_blue_glow` 含 `pulse_speed : hint_range(0.0, 6.0) = 0.0`；`avatar_circle_feather`、`portrait_edge_blend` 可 `load()` 为 `Shader` 且非 `null`。
3. **NotebookHub 单帧契约**：`open_diary("task")` 后依次 `select_tab("clue"/"deduction"/"npc"/"task")`，每次**同帧**断言 `SubPageContainer.get_child_count() == 1` 且 `get_child(0)` 的 `scene_file_path` 与目标页一致；`PageTurnGhostLayer` 存在；`await create_timer(0.25).timeout` 后 ghost 层子节点数为 `0`。
4. **TaskBook**：完成 1 项任务后打开任务本，`cards.get_child_count() == accepted + completed_today` 数量，已完成卡按钮含 `DoneStamp` 与 `DoneStrike` 子节点。
5. **ClueGallery**：`clue_mgr.unlock_clue("CLUE_A8")` 后按 `clues_by_id.keys().find("CLUE_A8") / 3` 调用 `_turn_page` 翻至含该线索的页，对应相纸 `ClueCodeLabel.text == "A-08"`、`absf(rotation_degrees) <= 2.5`；未解锁相纸纹理为 `skin_path("polaroid_locked", polaroid_warning)`。
6. **ClueDeduction**：投入配方 `inputs` 后存在 `CottonThread_0`，其 `ThreadMain.points.size() == 9` 且中点 `y` 比两端连线中点大 `>= 10`；`_deduce()` 同帧 `selected_ids == [output]`，`DeductionFxLayer` 存在。
7. **NpcSandbox 越界修复**：`save_mgr.grant_item()` 发放 `item_candy`、`item_flower_bookmark`、`item_comic_book`、`item_fresh_flower`、`item_toolbox_oil` 并 `npc_mgr.mark_npc_met("heyigang")` 后 `_display_npc("heyigang")`：`GiftList` 子按钮数 `== 5`，`GiftScroll.get_global_rect().end.y <= 1080.0`，每个按钮均为 `GiftList` 子节点。
8. **MainHUD**：`SlotPunchStrip.get_child_count() == 7`，当前时段格 `get_meta("state") == "current"`；`ControlsHintBackdrop` `Rect2(400,120,1120,40)` 不变且 `ui_skin_enabled()` 时 `color.a == 0.0`；`add_money(2.5)` **同帧** `progress_label.text` 已更新且出现 `MoneyGainFloatLabel`；关闭 Demo 后进入 `D1_5` 强制事件挂起时 `"待处理事件 →"` 文案出现（复用 `:1427-1429` 的构造方式，结束后恢复）。
9. **对话**：正式模式调用 `_expect_formal_dialogue()` 全部通过，同时 `ConfirmArrow` 存在、`PortraitLayer.material.shader.resource_path == "res://shaders/portrait_edge_blend.gdshader"`。
10. **弹窗与检视**：`show_choices("测试", ["甲"], [func(): pass])` 后 `ActionMenu` 中首个 `NinePatchRect.texture.resource_path == skin_path("popup_panel", 旧路径)`；`open_item_inspect("item_milk_cup")` 后 `ItemBigIcon.texture.resource_path == resolve_item_icon("item_milk_cup")`。
11. **皮肤关闭回退**：复制 `config_data`，将 `ui_skin_v2.enabled = false` 写回内存（不落盘），重开 `NotebookHub` 线索页断言加载 `bg_clue_board.png`、HUD 重建后 `CalendarCard` 纹理为 `bar_dark_capsule.png`；随后恢复原配置。
12. **胜利分支**：复用 `:2390-2398` 构造，断言 `ResultCard` 下存在 `VictoryFxRoot`/`CaseSolvedStamp`、`ResultCard.get_rect()` 不变、死亡盖章信号计数不变。
13. **隔离与无污染**：`res://data/config.json` 运行前后 SHA256 一致；`user://save_loop.json` 存在性与 SHA256 不变。

---

## 7. 验收命令与交付标准

若复制了任何新 PNG 先执行第 1 条，再执行第 2 条，二者退出码均须为 **`0`**：
```powershell
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
```

交付报告须包含：
1. 新增/修改文件清单，并声明 1.1 只读清单内文件 **0 字节变动**（附 `git status --short` 摘要）；
2. 每个 `ui_skin_v2.assets` key 的实际加载状态（正式资产 / 回退）；
3. 1.4 契约表与第 6 节新增断言逐项结果，以及 `[SMOKE] ALL TESTS PASSED!` 与断言总数。
