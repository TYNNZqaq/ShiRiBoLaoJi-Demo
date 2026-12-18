# 《十日伯劳记》日升二手商店（`S8` 独立物理场景化 · 白发店主驻场 · 50 元随身听陈列双态）— Codex 工程接入实施方案

> **文档定位**：供 **Codex** 在 `c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo` 根目录直接落地的 Godot `4.7.2`（`GL Compatibility`）工程实施规范。
> **核心目标**：
> 1. 将原本与轻轨道口（`S9` → `TramCrossing`）共用物理场景的策划场景 **`S8`（二手商店）** 升级为第 10 个独立 2D 横版物理场景 **`SecondhandShop`**（`scenes/world/SecondhandShop.tscn` + `scripts/world/SecondhandShop.gd`），1:1 还原「日升二手商店」概念图的门头、四列旧货架、三盏钨丝吊灯、古董留声机与中央玻璃陈列柜台；
> 2. 打通 **`A 栋商业街口（S7） ↔ 日升二手商店（S8） ↔ 轻轨道口（S9）`** 的真实街区空间动线：在 `TramCrossing`（`S9`）点击/按 `E` 交互 `"日升二手商店"` 热区进入 `S8` 铺前，在 `SecondhandShop`（`S8`）左侧出口返回 `S9`；
> 3. 在 `SecondhandShop` 中央玻璃柜台后挂载 **白发店主（日升老板 / 孙爷爷）4 帧呼吸打量驻场动画**，并在柜台台面挂载 **50.00 元银灰磁带播放器「待售 / 已售出」双态陈列层**（购入 `item_cassette_player` 前展示随身听与 `50.00 元` 价签，购入后实时切换为空木托与 `已售出` 小牌，新周目自动复位）；
> 4. 升级二手商店交互与对话体验：与柜台交互由白发店主以正式 `1024×1024` 半身立绘出面接待（选购 `50.00` 元磁带播放器 / 不耗格闲聊旧货 / D10 或购机后保留「指认真凶」与「结局判定」），并在左右增设 **「旧家电博古架 · 查看」** 与 **「古董留声机 · 试听查看」** 两个**不消耗时间格（`spend_slot = false`）**的沉浸调查热区；
> 5. **全链路双态优雅回退（`ResourceLoader.exists()`）+ 历史 SHA256 边界锁 100% 兼容**：完美兼容既有 `smoke_test.gd` 全部 ~2000+ 条断言（`npcs_by_id.size() == 31`、`atlas_manifest.json` 哈希锁、16 张旧世界底图哈希锁、9 旧场景几何测试全部零回归）。

---

## 1. 历史测试锁与只读边界铁律（Codex 必读，违反必挂 `smoke_test.gd`）

`tests/smoke_test.gd` 中存在三组严苛的既有硬断言，实施时**必须 100% 遵守以下隔离策略**：

1. **禁止触碰 625 个历史受锁文件（0 字节改动）**：
   - `tests/smoke_test.gd` 的 `_frontend_verify_locks` 与 `_test_opening_cutscene`（第 `4032–4045` 行）会逐文件校验 `前端升级/质检/boundary-before.json` 与 `开场动画/质检/boundary-before.json`；
   - **严禁修改**：16 张既有 `assets/scenes/*_{day,night}.png`、**`assets/ui/atlas_manifest.json`**、全部既有 `assets/ui/**`、`assets/characters/{idle,portraits,avatars,player}/**`、`CodexPlan/01..22`、`CodexPlan/README.md`、`前端升级/**`、`开场/**`、`开场动画/**`、`死亡结局/**`、`设置界面/**`、`美术/**`；
   - 新增的 9 张二手商店正式 PNG **只允许复制到全新独立子目录**：
     - `res://assets/scenes/secondhand_shop/`（含 `states/`）
     - `res://assets/characters/secondhand_shop/`
   - 切勿合入 `assets/ui/atlas_manifest.json`！所有二手商店资产路径统一在 `data/config.json` 新增顶层 `"secondhand_shop"` 块中数据驱动登记（与 `"opening_cutscene"`、`"system_settings"` 完全一致）。
2. **禁止向 `data/npcs.json` 追加第 32 名 NPC**：
   - `tests/smoke_test.gd` 第 `1963` 行硬断言 `_expect(npc_mgr.npcs_by_id.size() == 31, "31 个 NPC 均参与角色验收")`、第 `2014` 行断言 `repaired_count == 23`，且 `AccusationMenu`（指认真凶菜单）直接遍历 `NpcManager.npcs_by_id`；
   - 因此 **`data/npcs.json` 保持 0 字节改动**！日升二手店白发老板（`speaker_id = "shopkeeper_risheng"`，`speaker_name = "日升老板"`）作为**商店专属店主配置在 `data/config.json -> "secondhand_shop"`** 中，通过 `DialogueOverlay.gd` 新增的 `payload.get("portrait_override", "")` 支持正式半身立绘对话，既不污染 31 名案件嫌疑人名册，又完整呈现店主立绘与对白！
3. **既有 9 场景循环与 `S9` 轻轨道口测试零回归**：
   - `smoke_test.gd` 中针对既有 9 个物理场景的硬编码数组（如 `["StreetResidentialA","StreetResidentialB","TramCrossing","ZhiyongHome","XuyaHome","GulinHome","ZhangRepairShop","StairwellA","StairwellB"]`）及针对 `"S9"`（电车道口封条、D10 李警官/电车司机驻场）的测试全部保留不变；
   - `"S8"` 在 `smoke_test.gd` 第 `1545` 行（`for scene_id in ["S0".."S12"]`）中仅要求具备 `PlayerZhiyong/AnimatedSprite2D`（`idle=6, run_side=8, run_back=8`）以及 `BackgroundDay.visible == true` / `BackgroundNight.visible == false`——`SecondhandShop.tscn` 继承 `WorldSceneBase` 天然 100% 满足！

---

## 2. 美术资产迁移对照表（`二手商店/成品/` → `res://assets/`）

当 `二手商店/成品/` 已完成生产并通过 `verify_secondhand_shop_assets.py --batch ALL` 时，Codex 执行原字节复制（**仅复制 `.png` 本体，不复制 `atlas_manifest_patch.json`**，并确认 `二手商店/.gdignore` 仍为 0 字节空文件）：

| 资产编号 | 源文件（`二手商店/成品/…`） | 目标工程路径（`res://assets/…`） | 规格 | 运行时挂载节点 |
| :-: | :--- | :--- | :-: | :--- |
| `SH_SC_01` | `scenes/secondhand_shop/secondhand_shop_day.png` | `res://assets/scenes/secondhand_shop/secondhand_shop_day.png` | `3024×1296` | `SecondhandShop/BackgroundDay` (`z=-100`) |
| `SH_SC_02` | `scenes/secondhand_shop/secondhand_shop_night.png` | `res://assets/scenes/secondhand_shop/secondhand_shop_night.png` | `3024×1296` | `SecondhandShop/BackgroundNight` (`z=-100`) |
| `SH_SC_03` | `scenes/secondhand_shop/fg_secondhand_shop_day.png` | `res://assets/scenes/secondhand_shop/fg_secondhand_shop_day.png` | `3400×1296` | `WorldVisualRig -> ForegroundParallax` (`z=1600`, 日间) |
| `SH_SC_04` | `scenes/secondhand_shop/fg_secondhand_shop_night.png` | `res://assets/scenes/secondhand_shop/fg_secondhand_shop_night.png` | `3400×1296` | `WorldVisualRig -> ForegroundParallax` (`z=1600`, 夜间) |
| `SH_ST_01` | `scenes/secondhand_shop/states/shop_counter_showcase_available.png` | `res://assets/scenes/secondhand_shop/states/shop_counter_showcase_available.png` | `640×320` | `SecondhandShop/CounterStage/ShowcasePropSprite` (`has_bought_tape == false`) |
| `SH_ST_02` | `scenes/secondhand_shop/states/shop_counter_showcase_sold.png` | `res://assets/scenes/secondhand_shop/states/shop_counter_showcase_sold.png` | `640×320` | `SecondhandShop/CounterStage/ShowcasePropSprite` (`has_bought_tape == true`) |
| `SH_CH_01` | `characters/secondhand_shop/shopkeeper_risheng_counter_idle.png` | `res://assets/characters/secondhand_shop/shopkeeper_risheng_counter_idle.png` | `1024×512`<br>(`4×1` `256×512`) | `SecondhandShop/CounterStage/ShopkeeperSprite` (`AnimatedSprite2D`, `4.0 fps`) |
| `SH_CH_02` | `characters/secondhand_shop/shopkeeper_risheng_bust.png` | `res://assets/characters/secondhand_shop/shopkeeper_risheng_bust.png` | `1024×1024` | `DialogueOverlay/PortraitLayer` (`portrait_override`) |
| `SH_CH_03` | `characters/secondhand_shop/shopkeeper_risheng_avatar.png` | `res://assets/characters/secondhand_shop/shopkeeper_risheng_avatar.png` | `256×256` | 商店面板与店主头像备用索引 |

> **缺图双态回退保障**：新建轻量回退生成器 `scripts/world/SecondhandShopFallbackArt.gd`（参照 `OpeningFallbackArt.gd` / `DeathEndingFallbackArt.gd`）。若上述任一正式 PNG 尚未导入：
> - 昼夜底图动态生成 `3024×1296` 复古木色博古架 + 米黄门头「日升二手商店」+ 玻璃柜台 + 青灰人行道程序化 `ImageTexture`（确保 `BackgroundDay.texture` / `BackgroundNight.texture` 永不为 `null` 且尺寸严格 `3024×1296`）；
> - 柜台待售态回退组合只读正式图标 `res://assets/ui/items_formal/item_cassette_player.png` + 牛皮价签，已售态回退空木托贴片；
> - 店主柜台驻场与对话立绘回退至只读 `res://assets/characters/portraits/zhaojianguo_bust.png`（裁切/缩放适配），并在 `SecondhandShop` 暴露布尔属性 `uses_formal_day_bg`、`uses_formal_night_bg`、`uses_formal_shopkeeper`、`uses_formal_showcase` 供 `smoke_test.gd` 精确断言！

---

## 3. 数据表与脚本改动详单

### 3.1 `data/config.json` — 升级 `S8` 映射、环境光影与新增顶层 `"secondhand_shop"` 块

1. **`world_scenes`**（将 `"S8"` 从 `"TramCrossing"` 独立为 `"SecondhandShop"`，`"S9"` 保持 `"TramCrossing"`）：
   ```json
   "S8": "SecondhandShop",
   "S9": "TramCrossing",
   ```
2. **`world_visual.transition.location_stamps`**：
   - 将 `"S8": "轻轨道口"` 更新为 **`"S8": "日升二手商店"`**（`"S9"` 保持 `"轻轨道口"`）。
3. **`scene_grounding`** 追加 `"SecondhandShop"`（门前青灰水泥人行道行走带，确保主角脚底始终在玻璃柜台前方街道上，零穿模）：
   ```json
   "SecondhandShop": {
     "anchor_bounds": [160, 1216, 2704, 72],
     "spawn_anchor_y": 1256,
     "spawn_overrides": {
       "default": [640, 1256],
       "S8": [640, 1256],
       "from_tram": [380, 1256],
       "from_street_a": [380, 1256]
     },
     "floor_profile": [
       [160, 1204],
       [2864, 1204]
     ]
   }
   ```
4. **`scene_npcs`**（`positions`、`facings`、`fallback_slots`、`ambient_residents`）补充 `"SecondhandShop"` 空安全槽位（至少 6 个兜底坐标如 `[520,1252],[780,1256],[1040,1252],[1980,1256],[2240,1252],[2540,1256]`），保证任何通用遍历 `world_scenes` 的逻辑零缺键。
5. **`world_visual` 光影、视差与 D7 暴雨接入**（还原概念图金色斜阳、3 盏门楣钨丝吊灯 + 留声机台灯、门前积水倒影）：
   - `light_zones["SecondhandShop"]`：配置 4 处暖橘钨丝光源（`lintel_bulb_left` `[1295, 368]`、`lintel_bulb_right` `[1812, 368]`、`hanging_edison_bulb` `[2032, 552]`、`gramophone_lamp` `[2326, 796]`，颜色 `#ffc278`，`slots: [1,2,3,4,5,6,7]`，轻微呼吸闪烁 `flicker: 0.05`）；
   - `sunlight["SecondhandShop"]`：`beams: [[1980, -60, 920, 1180, -18.0]]`，`dust_rect: [860, 260, 1400, 760]`，`slots: [1,2,3,4,5]`；
   - `foreground.outdoor_only` 追加 `"SecondhandShop"`，`foreground.textures["SecondhandShop"] = "res://assets/scenes/secondhand_shop/fg_secondhand_shop_%s.png"`；
   - `rain.outdoor` 追加 `"SecondhandShop"`，`rain.eaves["SecondhandShop"] = [[430, 286, 2585, 286]]`（门楣滴水线），`rain.puddles["SecondhandShop"] = [[1120, 1236, 860, 52, "lintel_bulb_left"]]`（暴雨日人行道水洼倒映店内暖黄钨丝灯）。
6. **顶层末尾新增 `"secondhand_shop"` 数据驱动配置块**：
   ```json
   "secondhand_shop": {
     "shop_name": "日升二手商店",
     "shopkeeper_id": "shopkeeper_risheng",
     "shopkeeper_name": "日升老板",
     "assets": {
       "day_bg": "res://assets/scenes/secondhand_shop/secondhand_shop_day.png",
       "night_bg": "res://assets/scenes/secondhand_shop/secondhand_shop_night.png",
       "fg_day": "res://assets/scenes/secondhand_shop/fg_secondhand_shop_day.png",
       "fg_night": "res://assets/scenes/secondhand_shop/fg_secondhand_shop_night.png",
       "showcase_available": "res://assets/scenes/secondhand_shop/states/shop_counter_showcase_available.png",
       "showcase_sold": "res://assets/scenes/secondhand_shop/states/shop_counter_showcase_sold.png",
       "shopkeeper_counter_idle": "res://assets/characters/secondhand_shop/shopkeeper_risheng_counter_idle.png",
       "shopkeeper_bust": "res://assets/characters/secondhand_shop/shopkeeper_risheng_bust.png",
       "shopkeeper_avatar": "res://assets/characters/secondhand_shop/shopkeeper_risheng_avatar.png",
       "fallback_bust": "res://assets/characters/portraits/zhaojianguo_bust.png"
     },
     "layout": {
       "shopkeeper_pos": [1510, 718],
       "shopkeeper_scale": 0.84,
       "shopkeeper_fps": 4.0,
       "showcase_rect": [1176, 736, 336, 168]
     },
     "hotspots": {
       "exit_to_tram": [240, 1040],
       "appliances_rack": [930, 940],
       "counter_shop": [1540, 930],
       "gramophone": [2360, 940]
     }
   }
   ```

### 3.2 新建场景与脚本：`scenes/world/SecondhandShop.tscn` + `scripts/world/SecondhandShop.gd` + `scripts/world/SecondhandShopFallbackArt.gd`

- `SecondhandShop.tscn` 节点结构与 `ZhangRepairShop.tscn` / `TramCrossing.tscn` 100% 同构：
  - 根节点 `SecondhandShop`（`Node2D`，挂载 `res://scripts/world/SecondhandShop.gd`，`class_name` 可选或直接 `extends WorldSceneBase`，默认 `scene_id = "S8"`、`world_kind = "SecondhandShop"`）；
  - 子节点包含：`BackgroundDay`、`BackgroundNight`、`RainOverlay`、`CounterStage`（`Node2D`，`z_as_relative = false, z_index = -86`，内含 `ShopkeeperSprite: AnimatedSprite2D` 与 `ShowcasePropSprite: Sprite2D`）、`SealOverlay/SealLabel`（默认隐藏，保持 `WorldSceneBase` 节点契约兼容）、`WalkableBounds`（`Rect2(160, 1216, 2704, 72)`）、`Hotspots`、`NpcAnchors`、`PlayerZhiyong`、`SceneCamera`。
- `SecondhandShop.gd`（继承 `WorldSceneBase`）核心职责：
  1. `_ready()` 前/初绑定 `BackgroundDay` 与 `BackgroundNight` 贴图：优先加载 `secondhand_shop.assets.day_bg / night_bg`，若不存在则由 `SecondhandShopFallbackArt` 生成 `3024×1296` 兜底贴图，记录 `uses_formal_day_bg` / `uses_formal_night_bg`，随后调用 `super._ready()`；
  2. 构建 `CounterStage`：
     - 从 `shopkeeper_risheng_counter_idle.png`（`1024×512`）按 `4×1`（单格 `256×512`）切出 `SpriteFrames` `"idle"` 动画（`4.0 fps` 循环播放），夜间时段自动联动轻微暖钨丝环境色调 `Color(1.0, 0.90, 0.76)`，暴雨日联动微冷环境色；
     - `refresh_showcase_state()`：检查 `"item_cassette_player" in LoopSaveManager.get_inventory()`（或 `bool(LoopSaveManager.run_data.get("has_bought_tape", false))`），未购入时显示 `shop_counter_showcase_available.png`（`meta: state = "available"`），已购入时立即切换为 `shop_counter_showcase_sold.png`（`meta: state = "sold"`）！监听 `LoopSaveManager.inventory_changed`（或 `state_changed` / `loop_restarted`）与 `_on_time_changed` 实时刷新；
  3. 覆写或扩展交互热区生成（也可在 `WorldSceneBase.gd` 同步支持 `"SecondhandShop"` 分支）：
     - `_hotspot("← 返回轻轨道口", Vector2(240, 1040), {"kind": "scene", "scene_id": "S9", "spawn_point": "from_shop"})`
     - `_hotspot("旧家电博古架 · 查看", Vector2(930, 940), {"kind": "shop_inspect", "target": "appliances"})`
     - `_hotspot("日升老板 · 选购磁带机", Vector2(1540, 930), {"kind": "shop"})`
     - `_hotspot("古董留声机 · 试听查看", Vector2(2360, 940), {"kind": "shop_inspect", "target": "gramophone"})`

### 3.3 `scripts/world/WorldSceneBase.gd` — 街区双向衔接出生点与热区升级

1. `_resolve_spawn_position(spawn_key: String)`：
   - `"TramCrossing"` 新增 `"from_shop"`: `return Vector2(950.0, 1120.0)`（从二手商店退回轻轨道口时正好站在店门口对应位置！）；
   - 新增 `"SecondhandShop"` 分支：`from_tram` / `from_street_a` 返回 `Vector2(380.0, 1256.0)`，默认 / `S8` 返回 `Vector2(640.0, 1256.0)`。
2. `refresh_interactions()`：
   - `"TramCrossing"` 中原 `Vector2(950, 940)` 的热区改为进入独立物理场景 **`S8`**：
     ```gdscript
     _hotspot("日升二手商店 · 进入铺前", Vector2(950, 940), {"kind": "scene", "scene_id": "S8", "spawn_point": "from_tram"})
     ```
   - 新增 `"SecondhandShop"` 热区分支（与 3.2 对齐）。

### 3.4 `scripts/ui/DialogueOverlay.gd`、`scripts/autoload/UIManager.gd`、`scripts/autoload/TaskManager.gd`、`scripts/autoload/GameConfig.gd` 与 `data/demo_dialogues.json`

1. **`scripts/ui/DialogueOverlay.gd`**：
   - 在 `display_dialogue(speaker_id, speaker_name, payload)` 解析立绘路径时优先读取 `String(payload.get("portrait_override", ""))`（若非空且 `ResourceLoader.exists()` 为真则直接采用，否则按原逻辑读取 `NpcManager.npcs_by_id` 并回退 `fallback_portrait` / `he_zhiyong_bust.png`）。既有 31 名 NPC 对话 100% 零变化！
2. **`scripts/autoload/UIManager.gd`**：
   - 新增辅助方法 `_shopkeeper_dialogue_context(extra: Dictionary) -> Dictionary`：从 `GameConfig.get_section("secondhand_shop")` 读取 `shopkeeper_id`（`"shopkeeper_risheng"`）、`shopkeeper_name`（`"日升老板"`）及 `shopkeeper_bust`（若未导入则回退 `fallback_bust`），合并 `portrait_override` 与 `speaker_name`；
   - `_show_action_dialogue(context)`：优先支持 `String(context.get("speaker_name", ""))` 作为显式说话人名称（非空时优先于 `NpcManager.npcs_by_id` 查找）；
   - 升级 `show_secondhand_shop_modal()`：
     - 弹窗标题：`"日升二手商店 · 磁带播放器 %.2f 元" % GameConfig.get_tape_target_price()`；
     - 选项 1：未购机时 `"购买磁带播放器 · %.2f 元" % price` → 触发店主对话 `_show_action_dialogue(_shopkeeper_dialogue_context({"kind": "buy_tape"}))`；已购机时 `"已购得磁带播放器"` → `toast("本轮已购得磁带播放器")`；
     - 选项 2：`"与日升老板闲聊旧货（不耗格）"` → `_show_action_dialogue(_shopkeeper_dialogue_context({"kind": "shop_inspect", "target": "chat"}))`；
     - 当 `TimeSystem.current_day >= 10 or has_player` 时，原样保留 `"指认真凶"` 与 `"结局判定"` 两个入口；
   - `handle_world_action(context)` 新增 `"shop_inspect"` 分支：调用 `_show_action_dialogue(_shopkeeper_dialogue_context(context))`；
   - `_show_location_menu_for_scenes` 中 `"S7"` 服务菜单微调：`"前往日升二手商店"` → `change_world_scene.bind("S8", "from_street_a")`，并补充 `"前往轻轨道口"` → `change_world_scene.bind("S9", "from_building_a")`。
3. **`scripts/autoload/TaskManager.gd` & `scripts/autoload/GameConfig.gd`**：
   - 在调查动作结算中新增 `"shop_inspect"`（**`spend_slot = false`，不消耗 49 自由格，不扣钱，不改写 `met_npcs`**）：返回 `{"success": true, "message": "打量了一番店里的九十年代旧物件"}`；
   - `GameConfig.resolve_demo_dialogue_pages` 支持 `"shop_inspect"` 按 `target`（`"chat"` / `"appliances"` / `"gramophone"`）读取 `data/demo_dialogues.json -> "actions"` 下的对应词条；当 `demo_mode.use_temp_dialogues == false` 时严格遵循 `AGENTS.md` 3.4 硬约束原样显示 `"无"`！
4. **`data/demo_dialogues.json`**：
   - 更新 `"actions.buy_tape"` 为白发店主口吻（2 拍翻页，羊皮纸安全区内不截断）：
     - `"小智勇来啦？五十块正好一分不少！这台九成新的银壳随身听爷爷给你留了好几天，按键磁头都擦得锃亮。"`
     - `"答应送你的那盘老歌磁带也装进仓里了，拿回去插上耳机就能听，好好爱惜着使！"`
   - 新增 `"shop_inspect_chat"`、`"shop_inspect_appliances"`、`"shop_inspect_gramophone"` 三条 1999 年怀旧旧货铺风味台词（呼应概念图中的 1987 年开店招牌、双卡收录机与黄铜大喇叭留声机）。

---

## 4. 自动化无头验收测试规范（`tests/smoke_test.gd`）

在 `tests/smoke_test.gd` 的 `_run_all_tests()` 末尾追加 `await _test_secondhand_shop_scene()`，使用隔离测试存档，完整覆盖以下 **8 组硬断言**：

1. **只读边界与 31 名 NPC 契约复核**：
   - 断言 `NpcManager.npcs_by_id.size() == 31`；
   - 断言 `开场动画/质检/boundary-before.json`（625 个历史受锁文件，含 `assets/ui/atlas_manifest.json` 与 16 张原世界底图）及 `二手商店/质检/boundary-before.json`（若存在）中全部受锁资产 SHA256 **0 字节变动**，且 `二手商店/.gdignore` 为 0 字节空文件。
2. **正式美术资产规格校验（当 `二手商店/成品/` 已迁移导入时）**：
   - 校验 `res://assets/scenes/secondhand_shop/` 与 `res://assets/characters/secondhand_shop/` 下全部 9 张 PNG 已由 `ResourceLoader.exists()` 成功识别，像素尺寸精确等于 `3024×1296`（昼夜底图）、`3400×1296`（昼夜视差）、`640×320`（待售/已售陈列）、`1024×512`（4 帧驻场）、`1024×1024`（半身立绘）、`256×256`（头像）。
3. **`S8` 独立场景加载与昼夜/暴雨/视差装配**：
   - `main_scene.change_world_scene("S8")` → 断言 `current_world.world_kind == "SecondhandShop"`，地点印记文案为 `"日升二手商店"`；
   - 日间（`D1_2`）：`BackgroundDay.visible == true`、`Sunbeam_0` 与 `LampHalo_lintel_bulb_left` 正常挂载，主角脚底 `get_foot_y() >= 1200.0` 落在门前人行道上；
   - 夜间（`D1_6`）：`BackgroundNight.visible == true`，4 处钨丝灯晕激活；
   - 暴雨日（`D7_3`）：户外雨丝、`PuddleLayer` 积水倒影与门楣滴水线正常激活。
4. **`S7 ↔ S8 ↔ S9` 街区双向动线验证**：
   - 在 `TramCrossing`（`S9`）触发 `"日升二手商店 · 进入铺前"` 热区 → 切换至 `S8` 且出生点 `x` 位于左侧入口 `380±40`；
   - 在 `SecondhandShop`（`S8`）触发 `"← 返回轻轨道口"` 热区 → 切换回 `S9` 且出生点 `x` 位于 `950±40`。
5. **白发老板柜台驻场动画与不穿模隔离**：
   - 断言 `CounterStage/ShopkeeperSprite` 具有 `"idle"` 4 帧循环动画且正在播放（`is_playing() == true`）；主角在门前人行道从左至右走过 `x = 1200..1900` 时 `player.z_index > CounterStage.z_index`，始终位于玻璃柜台前方街道，无物理卡死。
6. **柜台 50 元随身听「待售 → 已售 → 新周目复位」双态联动**：
   - 初始未购机：断言 `ShowcasePropSprite.get_meta("state") == "available"`；
   - 赋予 `50.00` 元并通过店主对话执行 `"buy_tape"`：断言 `DialogueOverlay` 显示说话人 `"日升老板"` 且 `PortraitLayer.texture` 指向 `shopkeeper_risheng_bust.png`（或回退立绘），确认后背包获得 `item_cassette_player`，且回到/刷新 `S8` 时 `ShowcasePropSprite.get_meta("state") == "sold"`；
   - 调用 `LoopSaveManager.restart_loop("shop_reset_check")` 进入新周目 `S8`：断言 `ShowcasePropSprite.get_meta("state") == "available"` 自动恢复待售态！
7. **零耗格店内陈列调查（博古架 / 古董留声机 / 老板闲聊）**：
   - 记录当前 `TimeSystem.get_time_key()` 与剩余自由格数，依次触发 `"appliances"`、`"gramophone"`、`"chat"` 调查对话并确认 → 断言剩余自由格数 **0 消耗**、金钱 **0 变化**，且关闭 `demo_mode.use_temp_dialogues` 时正文严格回退为 `"无"`。
8. **缺图双态回退零报错验证**：
   - 临时在内存 `GameConfig.config_data["secondhand_shop"]["assets"]` 中将 9 个路径改为不存在的虚拟路径并重新实例化 `SecondhandShop.tscn` → 断言 0 报错、底图自动切换 `3024×1296` 程序化兜底贴图、柜台与店主回退正常，测试完毕恢复原配置。
