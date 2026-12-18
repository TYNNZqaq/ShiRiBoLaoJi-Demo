# 31 — 何一刚动作帧美术包解析与「开场后走向小卖部」接入方案（Codex 实施规范）

> **文档角色**：供 Codex 直接按步骤读取并落地的工程级详细实施方案。  
> **新美术包路径**：`何一刚Sprite_Sheet\何一刚Sprite_Sheet\he_yigang_idle_walk_spritesheet.png`  
> **核心接入点**：开场动画第四幕父母对白结束后（第五幕 `ACT5_QUEST_HANDOFF` 移交段）何一刚从里屋饭桌旁 `(1560, 1096)` 使用正式行走动作帧步行穿过隔墙进入小卖部 `(1020, 1096)`，并无缝衔接到实机常驻待机循环。  
> **配套启动提示词**：`CodexPlan/32_heyigang_action_codex_prompt.md`

---

## 1. 新美术包实测勘测结果（`he_yigang_idle_walk_spritesheet.png`）

经逐像素读取与网格解析 `何一刚Sprite_Sheet\何一刚Sprite_Sheet\he_yigang_idle_walk_spritesheet.png`，真实规格如下：

| 检查项 | 实测值 | 工程意义与处理决策 |
|---|---|---|
| **整图尺寸与格式** | `1920 × 900` px，`Format32bppArgb`（RGBA） | 标准透明通道 PNG；角落 `(0,0)` 为 `RGBA(0,0,0,0)` |
| **网格与单帧尺寸** | `10 列 × 2 行`，单格 **`192 × 450`** px | 全部内网格线无任何像素跨越或裁切（`alpha > 8` 越界数 = **`0`**） |
| **第 0 行（Idle 待机）** | 第 `0..7` 列共 8 格有内容；第 `8..9` 列完全透明（`maxAlpha = 0`） | **`Col 7 == Col 0`（0 像素差异）**，Col 7 为无缝循环闭合尾帧；运行时应取 **`0..6` 共 7 个独立帧** 循环播放（避免第 0 帧双倍停留卡顿） |
| **第 1 行（Walk 行走）** | 第 `0..9` 列共 10 格有内容 | **`Col 9 == Col 0`（0 像素差异）**，Col 9 为完整步态循环闭合尾帧；运行时应取 **`0..8` 共 9 个独立帧** 循环播放 |
| **人物内容高度与脚底锚点** | 全部 18 帧统一：`minY = 34`, `maxY = 423`（`used.end.y = 424`），内容高 **`390 px`**，横向质心 `centerX = 95.0..95.5 px`（相对格心 `96.0` 偏移 `≤1px`） | 相对 `450px` 格心（`y = 225.0`），脚底偏移 **`foot_from_center = 424.0 - 225.0 = 199.0 px`**；配合 `npcs.json` 中 `heyigang.world_height_px = 368.0`，精确等比缩放系数 **`368.0 / 390.0 = 0.943590`**，贴图 `position.y = -24.0 - 199.0 * scale = -211.774`，与原静态 `heyigang_idle.png`（`512×768`，内容高 `716`，脚底 `748`，缩放 `0.513966`）**0.0px 身高对齐且鞋底严格落于 `-24.0` 地面线** |
| **默认朝向** | 第 0 行（微斜侧站立）与第 1 行（侧向步行）均面向 **右（`"right"`）** | 与 `data/npcs.json` 中 `"idle_facing": "right"` 完全一致；向右走 `flip_h = false`，**向左走向小卖部时 `flip_h = true`** |
| **白边抠图污染检测（关键瑕疵）** | 半透明边缘像素（`alpha 11..229`）共 `35,422` 处，其中 **`12,735`（36%）亮度 > 200**（例如黑发边缘 `(91,34)` 为 `ARGB=(26,245,244,244)`）；另有 `6,876` 处 `A==0` 像素存在非零 RGB | 若直接导入，在智勇家偏暗室内与夜间灯晕下，黑发与深炭灰西裤外围会出现一圈灰白毛边；**必须在导入前做非破坏性的“不透明邻域色彩溢色去白边 + 透明区 RGB 归零”预处理** |
| **工程忽略文件缺失** | `何一刚Sprite_Sheet\` 目录当前缺少 `.gdignore` | 与 `智勇Sprite_Sheet\.gdignore`、`角色驻场\.gdignore` 一致，须补建 0 字节 `何一刚Sprite_Sheet\.gdignore` 防止 Godot 导入原始大包 |

---

## 2. 硬性约束与防回归红线（严禁触碰）

在执行任何脚本、配置或资源操作前，必须严格遵守以下既有工程契约：

1. **SHA256 冻结资产零漂移**：
   - 严禁修改、覆盖或删除 `开场动画/质检/boundary-before.json`（625 项 `hash_locked_files`）与 `前端升级/质检/boundary-before.json` 中的任何文件，包括 **`assets/characters/idle/heyigang_idle.png`**、**`assets/characters/portraits/heyigang_bust.png`**、**`assets/characters/avatars/heyigang_avatar.png`**、`CodexPlan/01..22` 与 `CodexPlan/README.md`。
   - 原始图包 `何一刚Sprite_Sheet\何一刚Sprite_Sheet\he_yigang_idle_walk_spritesheet.png` 保持只读原样不动；预处理后的正式运行时精灵表**必须输出到新路径** `res://assets/visual_polish/sprites/he_yigang_idle_walk_clean.png`（与主角端杯清洁表 `zhiyong_hold_cup_walk_clean.png` 同目录规范）。
2. **`data/npcs.json` 零修改**：
   - `tests/smoke_test.gd`（L1968–1976、L2070–2091）硬性校验 `npcs_by_id.size() == 31`、`repaired_count == 23`、每个 NPC 的 `idle_path == "res://assets/characters/idle/" + npc_id + "_idle.png"`，以及 `NpcAnchor` 下 `$AvatarSprite`（`Sprite2D`）的 `uses_idle_texture == true`、`texture.resource_path`、`scale == world_height_px / 716.0`、`position.y` 与 `flip_h`。
   - 因此**严禁修改 `data/npcs.json`**，且 `NpcAnchor` **必须保留 `$AvatarSprite` 节点及其完整几何/朝向同步**（仅在启用动画精灵表时将其 `visible = false` 并由新增同级节点 `$AnimatedAvatar` 承担实际渲染）。
3. **`opening_cutscene.assets` 17 项数量锁定**：
   - `tests/smoke_test.gd`（L4000、L4020）硬性校验 `opening_cutscene.assets.size() == 17`。新增何一刚动作精灵表配置**不得**塞入 `opening_cutscene.assets`，而应放在 `data/config.json -> scene_npcs.action_sheets.heyigang`（复用至所有场景的 `NpcAnchor`）。
4. **正式对话硬约束与存档隔离**：
   - 严禁破坏 `dialogue_hard_constraint.fixed_body_text = "无"`；严禁写入或污染玩家 `user://save_loop.json`；所有测试继续严格使用隔离存档。

---

## 3. 核心接入点与动线/镜头/遮挡分析

### 3.1 现行逻辑现状与痛点
当前在 `scripts/ui/OpeningCutsceneOverlay.gd` 中：
- **第四幕（`ACT4_PARENTS_DIALOGUE`，`t = 39.5s` 暂停推进）**：父母与智勇在 `ZhiyongHome`（`S2` 里屋）饭桌旁进行 4 轮 7 页自动对话。此时何一刚位于 `_father_cutscene_pos = (1560.0, 1096.0)` 面向右（`"right"`），郑秀秀位于 `(2080.0, 1096.0)` 面向左（`"left"`），智勇位于 `(1880.0, 1098.0)`。
- **第五幕（`ACT5_QUEST_HANDOFF`，`t = 55.5s .. 60.5s`）**：第四幕最后一句对话确认后调用 `_start_act5_quest_handoff()` 进入 `55.5s`。现有 `_apply_act5(t)`（L1091–1106）通过 `dad_u = smoothstep(0.0, 1.0, _frac(t, 55.5, 57.5))` 将何一刚从 `(1560, 1096)` 移至小卖部 `(1020, 1096)`，但由于此前何一刚只有静态站姿图 `heyigang_idle.png`，**实际上是整张静态贴纸在地上水平“滑行”进小卖部，没有任何迈腿动作**；并且 `smoothstep` 在 `2.0s` 内平移 `540 px`（峰值速度约 `405 px/s`）与真实成人步行节奏不匹配；且若在玩家靠近距离内，`NpcAnchor._update_appearance()` 还会强行把父亲翻转回面朝玩家，导致倒着走。

### 3.2 升级后的精准时空设计（`ZhiyongHome` 实测坐标对齐）
1. **步态与位移零滑步匹配**：
   - 走动总位移：`1560.0 -> 1020.0`，共 `540.0 px`（沿 `y = 1096.0` 水平向左，`foot_y = 1096 - 24 = 1072.0`）。
   - 行走帧周期：Row 1 共 `9` 个独立帧（`cols 0..8`）构成 1 个完整双步周期（实测全跨步跨度约 `138 px`、双步推进约 `180 px`）。
   - 若播放帧率设为 **`9.0 fps`**（`1.0s` 完成 1 个双步周期），步行时长设为 **`3.0s`**（`t = 55.5s .. 58.5s`），采用**匀速线性插值** `clampf((t - walk_start) / walk_duration, 0.0, 1.0)`：
     - 实际地速 = `540.0 / 3.0 = 180.0 px/s`（恰好是 9 岁智勇 `125 px/s` 慢走的 `1.44×`，符合 38 岁成年男性沉稳走回柜台的速度）；
     - `3.0s` 刚好播放 **`3.0` 个完整步态周期（6 步）**，鞋底与地面接触无加速滑步；
     - 在 `t = 57.0s`（`smoke_test.gd:4256` 采样点）位于 `x = 1290.0`，严格满足 `1020.0 < x < 1560.0`；
     - 在 `t = 58.5s` 精确抵达小卖部常驻位 `_father_home_pos = (1020.0, 1096.0)`，立刻切换为 Row 0 **`"idle"`**（7 帧循环）并保持 `"left"` 朝向；
     - 在 `t = 60.5s`（`finish_and_handoff()`）或长按跳过（`skip_to_handoff()`）后，解除过场时间轴锁定，交给 `AnimatedAvatar` 在实机中自然持续循环播放 `"idle"`，同时恢复靠近玩家时的正常转头交互。
2. **镜头、前景遮挡与障碍物净空验证**：
   - **相机可见性**：`55.5s .. 56.35s` 镜头由 `(1740, 680) zoom=0.96` 退至 `(1872, 648) zoom=0.833333`（可视 X 范围 `[720, 3024]`），起点 `1560` 与终点 `1020` 全程完全落于画幅内部，且不与左上金钱面板、左下日记本按钮或上方主线横幅 `Rect2(360, 168, 1200, 160)` 重叠。
   - **建筑剖面穿柱遮挡（2.5D 纵深）**：`cutaway_occlusion.scenes.ZhiyongHome` 在里屋与小卖部之间有承重隔墙柱 `[1354, 212, 132, 882]`（`z_index = 1320`），而何一刚 `z_index = roundi(1096 - 24) = 1072 < 1320`；小卖部分层柜台 `zy_grocery_counter`（`z_index = 1061`）在 `1072` 之后；底部楼板 `[0, 1094, 3024, 202]` 在鞋底 `1072` 下方 `22px`。何一刚步行从 `1560 -> 1020` 时，会**自然从混凝土隔墙柱后方穿过（约 `56.1s .. 56.9s`），走入小卖部并在柜台前通道站定**。
   - **碰撞与障碍净空**：`zy_dining_table`（`y=1040..1048`）与 `zy_grocery_counter_{left,right}`（`y=1040..1056`）均位于 `foot_y = 1072` 后方至少 `16px`，全程零障碍冲突。
   - **防止“回头倒着走”Bug**：在 `55.5s` 起步时，智勇站在 `(1880, 1098)`，距何一刚 `(1560, 1096)` 为 `320px < INTERACTION_RADIUS * 1.35 (445.5px)`。必须在 `NpcAnchor._update_appearance()` 中加入行走/过场朝向锁定，避免 `NpcAnchor` 在前 `125px` 自动转向右侧玩家导致何一刚背身倒退滑步。

---

## 4. 分阶段实施规范

### 阶段 1：目录隔离与非破坏性精灵表去白边预处理

1. **添加 `.gdignore`**：
   - 创建 0 字节文件 `何一刚Sprite_Sheet\.gdignore`。
2. **编写预处理脚本 `tools/prepare_heyigang_spritesheet.ps1`**（`tools/` 已存在 `.gdignore`，使用 Windows 原生 `.NET System.Drawing` + `LockBits`，零外部依赖）：
   - 只读加载源图：`何一刚Sprite_Sheet\何一刚Sprite_Sheet\he_yigang_idle_walk_spritesheet.png`。
   - 逐像素执行两项无损画质净化（**不修改任何像素的格网位置、尺寸与边界**）：
     1. **透明区 RGB 严格归零**：对 `A == 0` 的全部像素（含原有 `6,876` 处残余非零 RGB），强制写入 `RGBA(0, 0, 0, 0)`；
     2. **半透明边缘去白边溢色（Opaque-Neighbor Color Bleed）**：对 `0 < A < 220` 的抗锯齿边缘像素，在 `3×3` / `5×5` 邻域内查找最近且 `A >= 220` 的不透明像素平均 `(R, G, B)` 替换当前像素的 `(R, G, B)`（保持原 `A` 不变；若 `3×3` 与 `5×5` 均无不透明像素且亮度 `> 210`、`A <= 16`，则直接清除为 `RGBA(0,0,0,0)`）。
   - 输出至：`res://assets/visual_polish/sprites/he_yigang_idle_walk_clean.png`（`1920 × 900`，32-bit ARGB PNG）。
   - 运行脚本并即时断言：
     - 源文件 `he_yigang_idle_walk_spritesheet.png` SHA256 与修改时间未改变；
     - 输出文件尺寸严格为 `1920 × 900`；
     - Row 0 第 `8..9` 列最大 Alpha 仍为 `0`；
     - `A == 0` 处非零 RGB 数为 `0`；
     - 半透明亮白边（`alpha 11..229` 且 `luma > 200`）比例由原 `36%` 大幅降至与黑发/卡其衬衫自然边一致（`< 8%`）。

### 阶段 2：数据配置（`data/config.json`）

保持 `data/npcs.json` 与 `opening_cutscene.assets`（17 项）零变动，仅在 `data/config.json` 追加以下两处纯数据配置：

1. 在 **`scene_npcs`** 下新增 **`"action_sheets"`**：
```json
"action_sheets": {
  "heyigang": {
    "sheet_path": "res://assets/visual_polish/sprites/he_yigang_idle_walk_clean.png",
    "cell_size": [192, 450],
    "content_height_px": 390.0,
    "foot_from_center_px": 199.0,
    "base_facing": "right",
    "animations": {
      "idle": {
        "row": 0,
        "start_col": 0,
        "frame_count": 7,
        "fps": 6.0,
        "loop": true
      },
      "walk": {
        "row": 1,
        "start_col": 0,
        "frame_count": 9,
        "fps": 9.0,
        "loop": true
      }
    }
  }
}
```
2. 在 **`opening_cutscene`** 下追加父亲步行时间参数（保留原有 `father_cutscene_pos`、`father_home_pos` 等全部键）：
```json
"father_walk_start_sec": 55.5,
"father_walk_duration_sec": 3.0
```

### 阶段 3：`NpcAnchor.gd` 与 `WorldVisualRig.gd` 通用动作帧与防倒走支持

#### 3.1 修改 `scripts/entities/NpcAnchor.gd`
1. **新增动作状态字段**：
   - `var uses_action_sheet: bool = false`
   - `var animated_avatar: AnimatedSprite2D = null`
   - `var action_base_facing: String = "right"`
   - `var _sheet_foot_from_center: float = IDLE_FOOT_FROM_CENTER`
   - `var _cutscene_anim_active: bool = false`
   - `var _cutscene_facing: String = ""`
   - `var _walking_active: bool = false`
   - `var _walk_target: Vector2 = Vector2.ZERO`
   - `var _walk_speed: float = 180.0`
   - `var _walk_end_facing: String = ""`
   - `var _walk_arrived_callback: Callable = Callable()`
2. **`_ready()` 保持 `$AvatarSprite` 契约并挂载 `$AnimatedAvatar`**：
   - 保留原有 `$AvatarSprite`（`Sprite2D`）全部加载、缩放 `world_height_px / IDLE_CONTENT_HEIGHT`、`position.y`、碰撞盒、地面阴影、头顶提示布局逻辑不变。
   - 新增辅助 `_setup_action_sheet()`：读取 `GameConfig.config_data.get("scene_npcs", {}).get("action_sheets", {}).get(npc_id, {})`。若配置非空且 `ResourceLoader.exists(sheet_path)`：
     - 读取 `cell_size`、`content_height_px`、`foot_from_center_px`、`base_facing` 与 `animations`；
     - 构建 `SpriteFrames`（移除 `"default"`，为 `"idle"`、`"walk"` 等生成 `AtlasTexture`，**务必设置 `atlas.filter_clip = true`**，按 `Rect2((start_col + col) * cell_w, row * cell_h, cell_w, cell_h)` 切片）；
     - 实例化 `AnimatedSprite2D`，**命名为 `"AnimatedAvatar"`（严禁命名为 `"AnimatedSprite2D"`，避免与主角节点名冲突）**；
     - 设 `centered = true`、`scale = Vector2.ONE * (world_height_px / content_height_px)`、`position = Vector2(0.0, GROUND_OFFSET_Y - _sheet_foot_from_center * scale_val)`；
     - 在 `$AvatarSprite` 同层级插入节点（`add_child(animated_avatar)` 后将其置于 `avatar.get_index()` 同位置），设 `avatar.visible = false`、`uses_action_sheet = true`，并默认 `animated_avatar.play("idle")`；
     - 若资源缺失或不可读，安全回退为 `uses_action_sheet = false` 与 `avatar.visible = true`，零报错。
3. **公共渲染查询与动作控制 API**：
   - `get_visual_sprite() -> Node2D`：返回 `animated_avatar`（当 `uses_action_sheet` 为真且有效）或 `avatar`。
   - `get_shader_foot_local_y() -> float`：返回 `_sheet_foot_from_center`（当 `uses_action_sheet` 为真，何一刚为 `199.0`）或 `IDLE_FOOT_FROM_CENTER`（`364.0`）。
   - `set_cutscene_action(anim_name: String, facing: String, anim_time: float = -1.0, lock_facing: bool = true) -> void`：
     - 设定 `_cutscene_anim_active = true`、`_cutscene_facing = facing if lock_facing else ""`、`default_facing = facing`、`z_index = roundi(get_foot_y())`；
     - 立即同步 `avatar.flip_h = (facing != base_facing)` 与 `animated_avatar.flip_h = (facing != action_base_facing)`，且若 `animated_avatar.material is ShaderMaterial` 重置 `turn_squash = 1.0`；
     - 若 `uses_action_sheet` 且存在 `anim_name`：切换 `animated_avatar.animation = anim_name`；当 `anim_time >= 0.0` 时 `animated_avatar.pause()` 并确定性计算 `frame = posmod(int(floor(maxf(0.0, anim_time) * maxf(0.01, fps))), frame_count)`；当 `anim_time < 0.0` 时 `animated_avatar.play(anim_name)`。
   - `clear_cutscene_action() -> void`：
     - 清除 `_cutscene_anim_active = false`、`_cutscene_facing = ""`、`_walking_active = false`；
     - 若 `uses_action_sheet`：`animated_avatar.speed_scale = 1.0` 并调用 `animated_avatar.play("idle")`；
     - 重置活跃精灵材质 `turn_squash = 1.0` 并立即执行一次 `_update_appearance()`。
   - `walk_to(target_pos: Vector2, speed: float = 180.0, end_facing: String = "", on_arrived: Callable = Callable()) -> void`（实机可用自主步行接口，供日后跳过后延迟步行或日常调度复用）：
     - 取消 `_cutscene_anim_active`，启用 `_walking_active = true`，记录 `_walk_target`、`_walk_speed`、`_walk_end_facing`、`_walk_arrived_callback`；
     - 在 `_process(delta)` 中推动 `position = position.move_toward(_walk_target, _walk_speed * delta)`，更新 `z_index = roundi(get_foot_y())`，播放 `"walk"`；抵达（距离 `<= 1.0px`）后落点、`default_facing = _walk_end_facing`、切回 `"idle"`、清 `_walking_active = false` 并触发回调。
4. **修复 `_update_appearance()` 与 `_set_turn_squash()`**：
   - 决定 `facing` 的优先级必须为：
     1. 若 `_walking_active` 且横向余量 `> 1.0`：按移动方向 `"left" / "right"`（**无视玩家靠近**）；
     2. 否则若 `_cutscene_anim_active` 且 `_cutscene_facing` 非空：使用 `_cutscene_facing`（**无视玩家靠近，根治过场走向小卖部前 0.7s 倒着走问题**）；
     3. 否则保留现有靠近转向玩家 / `default_facing` / `base_facing` 逻辑。
   - `avatar.flip_h = (facing != base_facing)`；若 `uses_action_sheet` 同步设 `animated_avatar.flip_h = (facing != action_base_facing)`。
   - `turn_tween` 与 `_set_turn_squash` 作用于 `get_visual_sprite()`，且 `_cutscene_anim_active` 为 `true` 时**不启动 `turn_tween`**（保持时间轴正倒拖 100% 确定性）。
   - `tint`（夜间着色与 D7 暴雨灰蓝）同步施加到 `avatar` 与 `animated_avatar`（注意：仅着色 `modulate`，不得覆盖头顶 `caption`/`prompt`）。

#### 3.2 修改 `scripts/world/WorldVisualRig.gd`
1. 新增小辅助 `_actor_visual_sprite(actor: Node) -> Node2D`：优先调用 `actor.call("get_visual_sprite")`，否则回退 `AnimatedSprite2D`（`actor is PlayerZhiyong`）或 `AvatarSprite`。
2. 在 `_bind_actor(node)` 中：
   - 用 `var is_player: bool = node is PlayerZhiyong` 替代原本的 `node.has_node("AnimatedSprite2D")`；
   - 读取 `foot_local_y` 时：若 `not is_player and node.has_method("get_shader_foot_local_y")`，使用其返回值（何一刚为 `199.0`，静态 NPC 仍为 `364.0`）；
   - 当 `not is_player and bool(node.get("uses_action_sheet"))` 时，将材质 `breath_amp` 设为 `0.0`（避免顶点正弦拉伸与手绘待机/走动序列帧叠加产生二次抖动）；
   - 构建 `WetReflection` 时判断 `if sprite is AnimatedSprite2D:`（替代 `if is_player:`），使拥有 `AnimatedAvatar` 的 NPC 也能自动获得同步帧率的倒影精灵。
3. 在 `_sync_actor(actor)` 中统一使用 `_actor_visual_sprite(actor)` 获取活跃精灵，并在 `sprite is AnimatedSprite2D` 时同步 `reflection` 的 `animation` 与 `frame`。

### 阶段 4：核心接入点 —— `OpeningCutsceneOverlay.gd`

在 `scripts/ui/OpeningCutsceneOverlay.gd` 中精确改造以下 5 处：

1. **`_prepare_world_for_opening()` / `_ensure_world_pre_walk_state()` / `_apply_act3(t)`（`t >= ACT3_MATCH_CUT_SEC`）**：
   - 在调用 `_place_parent_npc(world, "heyigang", _father_cutscene_pos, "right")` 后，额外通过 `_set_npc_cutscene_action(world, "heyigang", "idle", "right", 0.0, true)` 锁定为第 0 帧向右待机（保证第 1–3 幕正放/倒拖状态表确定性）。
2. **`_enter_act4_dialogue()`**：
   - 调用 `_set_npc_cutscene_action(world, "heyigang", "idle", "right", -1.0, true)`：在等待玩家翻页父母 4 轮对话期间，何一刚站在饭桌旁以 `"idle"` 序列自然呼吸微动并面朝右侧饭桌与智勇。
3. **`_apply_act5(t)`（核心接入点：第四幕对白结束进入第五幕后，何一刚走向小卖部）**：
   - 从 `_settings` 读取 `walk_start = float(_settings.get("father_walk_start_sec", ACT5_START_SEC))`（默认 `55.5`）与 `walk_duration = maxf(0.1, float(_settings.get("father_walk_duration_sec", 3.0)))`（默认 `3.0`）。
   - 计算匀速线性行进比例：
     ```gdscript
     var dad_u: float = clampf((t - walk_start) / walk_duration, 0.0, 1.0)
     var dad_walking: bool = t >= walk_start and dad_u < 1.0
     var dad_pos: Vector2 = _father_cutscene_pos.lerp(_father_home_pos, dad_u)
     var dad_anim: String = "walk" if dad_walking else "idle"
     var dad_anim_time: float = maxf(0.0, t - walk_start) if dad_walking else maxf(0.0, t - (walk_start + walk_duration))
     _place_parent_npc(world, "heyigang", dad_pos, "left")
     _set_npc_cutscene_action(world, "heyigang", dad_anim, "left", dad_anim_time, true)
     ```
   - 效果说明：
     - `55.5s .. 58.5s`：对话结束瞬间镜头从 `(1740, 680) zoom=0.96` 平滑拉出至实机 `(1872, 648) zoom=0.833333`，同时何一刚转身向左以 `180 px/s` + `9 fps` `"walk"` 动作稳步走出里屋、从混凝土隔墙柱（`z=1320`）后方穿过并步入小卖部；
     - `58.5s .. 60.5s`：抵达 `(1020, 1096)` 后立刻无缝切回 `"idle"`，配合主线横幅收起与地点印记浮现，完成交接。
4. **`finish_and_handoff()`（含 `skip_to_handoff()`）**：
   - 调用 `_place_parent_npc(world, "heyigang", _father_home_pos, "left")` 后，调用 `_clear_npc_cutscene_action(world, "heyigang")` 与 `_clear_npc_cutscene_action(world, "zhengxiuxiu")`，释放过场锁定，使何一刚在交接后于小卖部常驻位保持实机 `"idle"` 循环与靠近交互转向。
   - **架构可拓展注记**：若后续策划希望在**跳过开场后**或**弹窗彻底关闭后的自由探索期**才触发实时步行，只需在 `finish_and_handoff()` 根据配置开关将何一刚置于 `_father_cutscene_pos` 并调用 `NpcAnchor.walk_to(_father_home_pos, 180.0, "left")` 即可；但本方案默认采用与 `smoke_test.gd`（L4256、L4267、L4324）完全一致的第五幕归位时序，确保开场跳过终态一致性与无头回归 100% 通过。
5. **小型辅助封装**：
   - 在 `OpeningCutsceneOverlay.gd` 内抽一个小辅助 `_find_npc_anchor(world: WorldSceneBase, target_npc_id: String) -> NpcAnchor` 供 `_place_parent_npc`、`_set_npc_cutscene_action`、`_clear_npc_cutscene_action` 共用，避免重复遍历 `$NpcAnchors`。

---

## 5. 自动化校验、视觉截图验收与边界核对规范

Codex 完成以上修改后，必须按顺序执行以下 5 项验收并全部通过：

1. **资源无头导入零报错**：
   ```powershell
   & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --headless --import --quit
   ```
   确认退出码 `0`，日志无 `SCRIPT ERROR` / `Shader` / `ResourceLoader` 错误，且 `何一刚Sprite_Sheet/` 未产生 `.import` 污染。

2. **扩充 `tests/smoke_test.gd` 专项断言（严格使用 `res://tests/.runtime/smoke_loop.json`）**：
   在 `_test_opening_cutscene()`（及/或新增 `_test_heyigang_action_sheet()`）中追加非破坏性断言：
   - 资产契约：`res://assets/visual_polish/sprites/he_yigang_idle_walk_clean.png` 可导入，尺寸 `1920×900`、RGBA8 含透明通道、`A==0` 处 RGB 归零、Row 0 第 `8..9` 列全透明、`何一刚Sprite_Sheet/.gdignore` 存在且为 0 字节；
   - `NpcAnchor` 动作帧绑定：在 `ZhiyongHome`（`S1`/`S2`）中，`heyigang` 的 `uses_action_sheet == true`，存在子节点 `AnimatedAvatar`（`AnimatedSprite2D`），`"idle"` 帧数 `== 7`（`6.0 fps`）、`"walk"` 帧数 `== 9`（`9.0 fps`），`scale ≈ 368/390`，鞋底视觉底边与 `get_foot_y()` 齐平（误差 `≤ 1.0px`），`ShaderMaterial` 的 `foot_local_y == 199.0`、`breath_amp == 0.0`；同时原 `$AvatarSprite` 的已有断言（L2070–2091）保持全绿；
   - 缺图回退：内存临时将 `scene_npcs.action_sheets.heyigang.sheet_path` 设为无效路径并重建 `ZhiyongHome`，断言零报错回退为 `uses_action_sheet == false` 与 `avatar.visible == true`（测试后恢复内存副本，不写盘）；
   - 开场第五幕走向小卖部核心断言：
     - `t = 55.4s`（或第四幕对白中）：`father.position == (1560, 1096)`、`AnimatedAvatar.animation == "idle"`、`AnimatedAvatar.flip_h == false`（朝右）；
     - `t = 56.2s` 与 `t = 57.0s`：`1020.0 < father.position.x < 1560.0`（`57.0s` 约 `1290.0`），`AnimatedAvatar.animation == "walk"`、**`AnimatedAvatar.flip_h == true`（朝左走向小卖部，即使距智勇 `< 445.5px` 也绝不转身倒走）**、`father.z_index == 1072 < 1320`（穿柱遮挡正确），且跨时刻帧号单调推进、倒拖 `57.5s -> 56.2s` 状态完全确定一致；
     - `t = 58.6s..60.5s`：抵达 `(1020, 1096)`，`AnimatedAvatar.animation == "idle"`、`AnimatedAvatar.flip_h == true`；
     - `finish_and_handoff()` 及 `skip_to_handoff()` 后：`_cutscene_anim_active == false`、`AnimatedAvatar.is_playing() == true`、玩家靠近 `x = 1120` 时正常转向右侧玩家（`flip_h == false`）、走远后恢复 `default_facing = "left"`（`flip_h == true`）。

3. **运行双轨无头测试套件**：
   ```powershell
   & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --headless --script "res://tests/smoke_test.gd"
   & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --headless --script "res://tests/verify_collision_and_layers.gd"
   ```
   确认两条测试均 **0 FAIL** 退出码 `0`。

4. **有头关键帧视觉抓拍复核**（保存至 `res://tests/.runtime/heyigang_shots/` 后人工/多模态读图核验）：
   - 第四幕对话中（`t = 40.0s` 左右，立于 `(1560, 1096)` 朝右待机）；
   - 第五幕起步（`t = 55.8s`，刚转身朝左迈步）；
   - 第五幕穿过隔墙柱（`t = 56.6s`，半身遮挡于混凝土隔墙 `z=1320` 后）；
   - 第五幕步入小卖部（`t = 57.8s`，小卖部内向左行走）；
   - 第五幕抵达站定（`t = 59.2s`，站于 `(1020, 1096)` 切回 `idle`）；
   - 实机 `D1_1` 日间与 `D1_6` 夜间（验证头发/西裤无白边、夜间灯光冷暖融合正常、靠近平滑转身正常）。

5. **625 项 SHA256 边界锁核对**：
   校验 `开场动画/质检/boundary-before.json` 中的 `hash_locked_files`（含 `heyigang_idle.png`、`CodexPlan/README.md` 等全部 625 项）以及 `data/npcs.json` 与 `user://save_loop.json` 保持 **0 字节漂移**。
