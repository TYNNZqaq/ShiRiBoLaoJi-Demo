# 《十日伯劳记》主角与 NPC 穿模问题深度诊断与工程修复方案

> **文档性质**：工程修复执行方案（供 `@coordinator` / Codex 直接落地执行）  
> **适用引擎**：Godot `4.7.2`（`GL Compatibility`）  
> **严格边界**：所有改造遵循根目录 `AGENTS.md` 数据驱动、单例隔离与 `tests/smoke_test.gd` 隔离测试规范；不破坏 `DialogueOverlay.gd` 占位正文 `"无"` 约束，不修改任何原始美术资产。

---

## 1. 实测几何基准与走廊空间盘点

在制定修复方案前，已对工程内全部角色资源、实体场景与 9 个世界场景的 `WalkableBounds` 进行了像素级实测：

### 1.1 主角 `PlayerZhiyong` 实测几何
- **节点结构**（`scenes/entities/PlayerZhiyong.tscn`）：`CharacterBody2D`，`AnimatedSprite2D` 位于 `position = Vector2(0, -172)`、`scale = Vector2(0.78, 0.78)`，单帧 `320×448`（帧中心 `(160, 224)`）。
- **视觉脚底实测偏移**（相对 `player.position.y`）：
  - `idle`（`zhiyong_side_run.png` row 0）：`maxY = 414 / 448` → `foot_offset_y = -172 + (414 - 224) × 0.78 = -23.80 px`（≈ **`-24.0 px`**）
  - `run_side`（`zhiyong_side_run.png` row 1）：`maxY = 436 / 448` → `foot_offset_y = -172 + (436 - 224) × 0.78 = -6.64 px`
  - `run_back`（`zhiyong_run_back.png` row 0）：`maxY = 407 / 448` → `foot_offset_y = -172 + (407 - 224) × 0.78 = -29.26 px`
- **当前碰撞体缺陷**：`CollisionShape2D` 为竖直 `CapsuleShape2D(radius=32, height=80)` 置于 `position = Vector2(0, -32)`，纵向覆盖 `y ∈ [-72, +8]`（**厚度高达 `80 px`**），在窄走廊中会严重挤压绕行空间。

### 1.2 NPC `NpcAnchor` 实测几何
- **节点结构**（`scenes/entities/NpcAnchor.tscn` & `NpcAnchor.gd`）：纯 `Area2D`（`collision_layer = 2`, `collision_mask = 0`），无任何物理阻挡节点。
- **立绘规范**：全部 31 个 NPC 均已配置规范化 `idle` 贴图（单人 `512×768`，4 组 `is_group_alias` 父母合图 `768×768`），内容高固定 `716 px`，脚底固定对齐画布 `y = 748`（`IDLE_FOOT_FROM_CENTER = 364.0`），`GROUND_OFFSET_Y = -24.0`。
- **视觉脚底实测偏移**（相对 `anchor.position.y`）：
  - `uses_idle_texture == true`：恒定为 `GROUND_OFFSET_Y` = **`-24.0 px`**。
  - `uses_idle_texture == false`（缺失回退剪影）：`avatar.position.y = -100.0`，`scale = 0.5`（256×256），底边在 `-36.0 px`。
- **渲染视觉宽度**：
  - 单人 NPC：`scale_factor = world_height_px / 716.0`（`0.335 ~ 0.522`），内容宽度 `138 ~ 212 px` → 渲染宽度 **`70 ~ 100 px`**。
  - 双人合图 NPC（`is_group_alias = true`：`chen_parents`、`zhou_parents`、`xuya_parents`、`gulin_parents`）：内容宽度 `446 ~ 486 px`，`scale_factor ≈ 0.514` → 渲染宽度 **`229 ~ 250 px`**。

### 1.3 世界场景 `WalkableBounds` 实测
| 场景类型 | 场景文件 | `WalkableBounds` (`Rect2`) | 纵向总高度 |
| :--- | :--- | :--- | :---: |
| 室内住户/修理铺 | `GulinHome.tscn` / `XuyaHome.tscn` | `(280, 1020, 2460, 140)` | **`140 px`** |
| 室内修理铺 | `ZhangRepairShop.tscn` | `(260, 1020, 2500, 140)` | **`140 px`** |
| 室内楼道 | `StairwellA.tscn` / `StairwellB.tscn` | `(200, 1020, 2620, 140)` | **`140 px`** |
| 室外/智勇家 | `StreetResidentialA/B` / `TramCrossing` / `ZhiyongHome` | `(100, 1040, 2824, 180)` | **`180 px`** |

---

## 2. 四大穿模根因诊断

1. **根因 A（无物理阻挡体：键盘手动走动直接穿过 NPC 躯干）**
   - `PlayerZhiyong` 是 `CharacterBody2D`（调用 `move_and_slide()`），而 `NpcAnchor` 仅是 `Area2D`（Layer 2，仅用于鼠标点击拾取），脚底没有任何 `StaticBody2D` 物理阻挡体。玩家使用 `WASD`/方向键移动时，主角可以直接站进 NPC 躯干中心完全重合。
2. **根因 B（点击自动寻路直冲 NPC 中心点重合）**
   - `PlayerZhiyong.get_interaction_position(target)` 直接将 `target.global_position` 作为寻路终点；即使加上脚底阻挡体，点击 NPC 时主角仍会朝着 NPC 重心硬挤并顶在碰撞体边缘或贴脸重叠，且 `auto_interact_radius = 240.0` 对 NPC 与普通热点一刀切，缺少“停在 NPC 左/右身侧安全距离并自动面向对方”的站定交互锚点逻辑。
3. **根因 C（Y-Sort / Z-Index 基准不统一导致的层级穿插风险）**
   - `WorldSceneBase._physics_process` 与 `refresh_interactions` 直接用 `int(player.position.y)` 和 `int(anchor.position.y)` 设置 `z_index`，未显式通过统一的视觉脚底世界 Y 接口（`get_foot_y()`）排序；且 `PlayerZhiyong` 的碰撞盒中心在 `y = -32`（而非脚底 `y = -24`），`run_side` 步幅脚底下探至 `-6.64`，缺乏“物理脚底中心 == 视觉脚底基线 == Z-Index 排序点”的三线合一约束。
4. **根因 D（碰撞体厚重卡路风险 + 动态刷新卡死 + 双人立绘 NPC 间距不足）**
   - `PlayerZhiyong` 原碰撞盒高 `80 px`，若直接给 `NpcAnchor` 加碰撞体，在 `140 px` 高的室内 `WalkableBounds` 中将导致主角无法从 NPC 前后绕行。
   - 若在出生点或任务推进触发 `WorldSceneBase.refresh_interactions()` 时，新刷出的 `NpcAnchor` 恰好落在主角当前坐标，主角会被锁死在 `StaticBody2D` 内部。
   - `WorldSceneBase._resolve_npc_position` 当前使用固定 `minimum_spacing_px = 150.0`，对渲染宽度达 `229 ~ 250 px` 的双人合图（`is_group_alias == true`）不足以隔开，导致双人 NPC 与相邻单人 NPC 肩部重叠穿模。

---

## 3. 物理层分配与核心接口契约（跨模块对齐）

> 本节契约已同步给 `@demo-architect` 与 `@coordinator`，确保 Demo 管线站位编排与防穿模改造 100% 兼容。

1. **2D 物理层分工**：
   - **Layer 1（bit 1，值 `1`）**：地面移动物理阻挡层。
     - `PlayerZhiyong`（`CharacterBody2D`）：`collision_layer = 1`，`collision_mask = 1`。
     - `NpcAnchor/FootBlocker`（`StaticBody2D`）：`collision_layer = 1`，`collision_mask = 0`，`input_pickable = false`（绝不干扰鼠标点击 `Area2D`）。
   - **Layer 2（bit 2，值 `2`）**：鼠标拾取与交互热区层。
     - `InteractHotspot` / `NpcAnchor`（`Area2D`）：保持 `collision_layer = 2`，`collision_mask = 0`，`input_pickable = true`。
2. **统一视觉脚底与物理基线（三线合一）**：
   - 主角与 NPC 的**地面接触基准线**统一为 `foot_offset_y = -24.0`（即视觉脚底世界 Y = `global_position.y - 24.0`）。
   - `PlayerZhiyong` 与 `NpcAnchor` 均提供公共方法 `get_foot_y() -> float`（返回 `global_position.y + foot_offset_y`），`WorldSceneBase` 统一以 `roundi(node.get_foot_y())` 驱动 `z_index`。
3. **扁平脚底碰撞体与走廊绕行余量验证**：
   - **主角脚底**：水平胶囊 `CapsuleShape2D(radius=9.0, height=56.0)`，旋转 `90°`（`rotation = PI * 0.5`），置于 `position = Vector2(0, -24)` → **宽 `56 px` × 厚 `18 px`**（覆盖 `y ∈ [-33, -15]`）。
   - **NPC 脚底 `FootBlocker`**：水平胶囊 `CapsuleShape2D`，置于 `position = Vector2(0, GROUND_OFFSET_Y)`（`(0, -24)`）：
     - 单人 NPC：**宽 `72 px` × 厚 `18 px`**（`radius = 9.0, height = 72.0, rotation = PI * 0.5`）。
     - 双人合图 NPC（`is_group_alias == true`）：**宽 `148 px` × 厚 `20 px`**（`radius = 10.0, height = 148.0, rotation = PI * 0.5`）。
   - **窄走廊绕行验证**：在最窄 `140 px` 室内 `WalkableBounds`（`Y ∈ [1020, 1160]`）中，即使 NPC 站在正中 `Y = 1090`（碰撞占 `1056..1076`），主角在上方 `Y = 1020`（碰撞占 `987..1005`）或下方 `Y = 1160`（碰撞占 `1127..1145`）均有 **`51 px` 以上纵向净空**，前后绕行完全畅通无阻。
4. **NPC 之间动态最小水平间距**：
   - 单人 NPC 占半宽 `75.0 px`（单人-单人中心距 `>= 150.0 px`）。
   - 双人合图 NPC（`is_group_alias == true`）占半宽 `140.0 px`（双人-单人中心距 `>= 215.0 px`，双人-双人中心距 `>= 280.0 px`）。

---

## 4. 逐文件精确代码级改造方案

### 4.1 `project.godot`（可选：明确物理层命名）
在 `[layer_names]` 下增加 2D 物理层可读名称，便于编辑器排查：
```ini
[layer_names]

2d_physics/layer_1="WorldGroundBlocker"
2d_physics/layer_2="InteractHotspotPick"
```

---

### 4.2 `scenes/entities/PlayerZhiyong.tscn`
将原竖直胶囊（`radius=32, height=80, position=(0,-32)`）替换为与地面视觉脚底对齐的扁平水平胶囊：
```gdscene
[gd_scene load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/entities/PlayerZhiyong.gd" id="1"]
[sub_resource type="CapsuleShape2D" id="Body"]
radius = 9.0
height = 56.0

[node name="PlayerZhiyong" type="CharacterBody2D"]
position = Vector2(900, 1160)
collision_layer = 1
collision_mask = 1
script = ExtResource("1")

[node name="CollisionShape2D" type="CollisionShape2D" parent="."]
position = Vector2(0, -24)
rotation = 1.5707964
shape = SubResource("Body")

[node name="AnimatedSprite2D" type="AnimatedSprite2D" parent="."]
position = Vector2(0, -172)
scale = Vector2(0.78, 0.78)
```

---

### 4.3 `scripts/entities/PlayerZhiyong.gd`
核心改造点：
1. 新增常量 `FOOT_OFFSET_Y: float = -24.0`、`FOOT_HALF_WIDTH: float = 28.0`、`FOOT_HALF_HEIGHT: float = 9.0` 及 `NPC_ARRIVAL_RADIUS: float = 28.0`、`AUTO_STALL_TIMEOUT: float = 0.45`。
2. 新增 `get_foot_y() -> float` 方法：`return global_position.y + FOOT_OFFSET_Y`。
3. 新增 `get_foot_half_extents() -> Vector2`：`return Vector2(FOOT_HALF_WIDTH, FOOT_HALF_HEIGHT)`。
4. 改造 `get_interaction_position(target: Node2D) -> Vector2`：
   - 若 `target.has_method("get_standoff_position")`，调用 `target.call("get_standoff_position", global_position, walking_bounds, world_parent)`，返回 NPC 左/右侧安全站定交互点。
   - 否则保持原有热点 clamp 逻辑。
5. 改造 `_try_finish_auto_interaction()` 与 `_physics_process()`：
   - 当 `auto_target_node != null and auto_target_node.has_method("get_standoff_position")` 时，到达判定改为：`global_position.distance_to(get_interaction_position(auto_target_node)) <= NPC_ARRIVAL_RADIUS`（且同时校验 `global_position.distance_to(auto_target_node.global_position) < InteractHotspot.INTERACTION_RADIUS`）。
   - 触发回调前自动朝向目标 NPC：`if auto_target_node.has_method("get_standoff_position"): sprite.flip_h = auto_target_node.global_position.x < global_position.x`。
   - 增加自动寻路防卡死保护：记录 `_auto_stall_timer` 与 `_last_auto_pos`；若连续 `0.45s` 位移 `< 4.0 px` 且处于 `InteractHotspot.INTERACTION_RADIUS` 内，直接完成交互（若仍在范围外则取消自动寻路，防止原地踏步）。

**关键参考实现片段（`PlayerZhiyong.gd`）**：
```gdscript
const FOOT_OFFSET_Y: float = -24.0
const FOOT_HALF_WIDTH: float = 28.0
const FOOT_HALF_HEIGHT: float = 9.0
const NPC_ARRIVAL_RADIUS: float = 28.0
const AUTO_STALL_TIMEOUT: float = 0.45

var _auto_stall_timer: float = 0.0
var _last_auto_pos: Vector2 = Vector2.ZERO


func get_foot_y() -> float:
	return global_position.y + FOOT_OFFSET_Y


func get_foot_half_extents() -> Vector2:
	return Vector2(FOOT_HALF_WIDTH, FOOT_HALF_HEIGHT)


func get_interaction_position(target: Node2D) -> Vector2:
	var world_parent: Node2D = get_parent() as Node2D
	if target != null and target.has_method("get_standoff_position"):
		return target.call("get_standoff_position", global_position, walking_bounds, world_parent)
	var target_position: Vector2 = world_parent.to_local(target.global_position) if world_parent != null else target.global_position
	var bounded_position: Vector2 = target_position.clamp(walking_bounds.position, walking_bounds.end)
	return world_parent.to_global(bounded_position) if world_parent != null else bounded_position


func move_to_and_interact(target: Node2D, callback: Callable) -> void:
	cancel_auto_interaction()
	if UIManager.has_modal() or _has_directional_input() or not is_instance_valid(target) or not callback.is_valid():
		return
	if not target.is_inside_tree() or target.is_queued_for_deletion():
		return
	auto_target_node = target
	auto_interact_callback = callback
	_auto_stall_timer = 0.0
	_last_auto_pos = global_position
	_try_finish_auto_interaction()


func cancel_auto_interaction() -> void:
	auto_target_node = null
	auto_interact_callback = Callable()
	_auto_stall_timer = 0.0
	velocity = Vector2.ZERO


func _try_finish_auto_interaction() -> bool:
	if not _auto_target_available():
		return false
	var is_npc_target: bool = auto_target_node.has_method("get_standoff_position")
	var arrival_threshold: float = NPC_ARRIVAL_RADIUS if is_npc_target else auto_interact_radius
	if get_interaction_distance_to(auto_target_node) > arrival_threshold:
		return false
	if is_npc_target and global_position.distance_to(auto_target_node.global_position) >= InteractHotspot.INTERACTION_RADIUS:
		return false
	var target_node: Node2D = auto_target_node
	var callback: Callable = auto_interact_callback
	cancel_auto_interaction()
	if is_npc_target and absf(target_node.global_position.x - global_position.x) > 2.0:
		sprite.flip_h = target_node.global_position.x < global_position.x
	sprite.play("idle")
	if callback.is_valid():
		callback.call()
	return true
```
在 `_physics_process(delta)` 中调用 `move_and_slide()` 与 `clamp` 之后加入防卡死检测：
```gdscript
	if _auto_target_available():
		if global_position.distance_to(_last_auto_pos) < 4.0:
			_auto_stall_timer += delta
		else:
			_auto_stall_timer = 0.0
			_last_auto_pos = global_position
		if _auto_stall_timer >= AUTO_STALL_TIMEOUT:
			if global_position.distance_to(auto_target_node.global_position) < InteractHotspot.INTERACTION_RADIUS:
				var target_node: Node2D = auto_target_node
				var callback: Callable = auto_interact_callback
				cancel_auto_interaction()
				if target_node.has_method("get_standoff_position") and absf(target_node.global_position.x - global_position.x) > 2.0:
					sprite.flip_h = target_node.global_position.x < global_position.x
				sprite.play("idle")
				if callback.is_valid():
					callback.call()
				return
			cancel_auto_interaction()
```

---

### 4.4 `scenes/entities/NpcAnchor.tscn`
新增 `FootBlocker`（`StaticBody2D`，Layer 1，不拦截鼠标拾取）及其 `CollisionShape2D`（`resource_local_to_scene = true`）：
```gdscene
[gd_scene load_steps=4 format=3]

[ext_resource type="Script" path="res://scripts/entities/NpcAnchor.gd" id="1"]
[sub_resource type="RectangleShape2D" id="Hit"]
resource_local_to_scene = true
size = Vector2(180, 364)

[sub_resource type="CapsuleShape2D" id="Foot"]
resource_local_to_scene = true
radius = 9.0
height = 72.0

[node name="NpcAnchor" type="Area2D"]
script = ExtResource("1")
collision_layer = 2
collision_mask = 0

[node name="CollisionShape2D" type="CollisionShape2D" parent="."]
position = Vector2(0, -194)
shape = SubResource("Hit")

[node name="AvatarSprite" type="Sprite2D" parent="."]
position = Vector2(0, -196.849)
scale = Vector2(0.47486, 0.47486)

[node name="FootBlocker" type="StaticBody2D" parent="."]
collision_layer = 1
collision_mask = 0
input_pickable = false

[node name="FootCollision" type="CollisionShape2D" parent="FootBlocker"]
position = Vector2(0, -24)
rotation = 1.5707964
shape = SubResource("Foot")
```

---

### 4.5 `scripts/entities/NpcAnchor.gd`
核心改造点：
1. 新增常量与属性：
   - `SINGLE_FOOT_WIDTH: float = 72.0`、`SINGLE_FOOT_THICKNESS: float = 18.0`
   - `GROUP_FOOT_WIDTH: float = 148.0`、`GROUP_FOOT_THICKNESS: float = 20.0`
   - `SINGLE_STANDOFF_X: float = 116.0`、`GROUP_STANDOFF_X: float = 148.0`
   - `var is_group_alias: bool = false`
   - `@onready var foot_blocker: StaticBody2D = $FootBlocker`
   - `@onready var foot_collision: CollisionShape2D = $FootBlocker/FootCollision`
2. 在 `_ready()` 中根据 `is_group_alias` 配置 `FootBlocker/FootCollision` 尺寸与位置：
   ```gdscript
   is_group_alias = bool(npc.get("is_group_alias", false))
   var foot_shape: CapsuleShape2D = foot_collision.shape.duplicate() as CapsuleShape2D
   if is_group_alias:
       foot_shape.radius = GROUP_FOOT_THICKNESS * 0.5
       foot_shape.height = GROUP_FOOT_WIDTH
   else:
       foot_shape.radius = SINGLE_FOOT_THICKNESS * 0.5
       foot_shape.height = SINGLE_FOOT_WIDTH
   foot_collision.shape = foot_shape
   foot_collision.position = Vector2(0.0, GROUND_OFFSET_Y)
   foot_collision.rotation = PI * 0.5
   ```
3. 新增公共几何接口：
   - `get_foot_y() -> float`：返回 `global_position.y + GROUND_OFFSET_Y`（无论 `uses_idle_texture` 为何值，均统一锁定在 `-24.0` 地面线；或当 `uses_idle_texture == false` 时亦对齐 `-24.0`）。
   - `get_foot_half_extents() -> Vector2`：返回 `Vector2((GROUP_FOOT_WIDTH if is_group_alias else SINGLE_FOOT_WIDTH) * 0.5, (GROUP_FOOT_THICKNESS if is_group_alias else SINGLE_FOOT_THICKNESS) * 0.5)`。
   - `get_standoff_position(from_global_pos: Vector2, walking_bounds: Rect2, world_parent: Node2D = null) -> Vector2`：
     - 根据 `is_group_alias` 取 `standoff_x`（`148.0` 或 `116.0`）。
     - 计算来向 `preferred_side = -1.0 if from_global_pos.x <= global_position.x else 1.0`。
     - 在 `world_parent` 局部空间计算左右两个候选点 `anchor_local + Vector2(side * standoff_x, 0.0)`，分别 `clamp` 到 `walking_bounds`。
     - 若首选侧被边界 `clamp` 后与 NPC 中心的水平距离 `< get_foot_half_extents().x + 32.0`（说明 NPC 贴边，该侧挤不进去），自动改选另一侧！
     - 返回转换回全局坐标的站定锚点。

**`get_standoff_position` 参考实现**：
```gdscript
func get_foot_y() -> float:
	return global_position.y + GROUND_OFFSET_Y


func get_foot_half_extents() -> Vector2:
	var width: float = GROUP_FOOT_WIDTH if is_group_alias else SINGLE_FOOT_WIDTH
	var thickness: float = GROUP_FOOT_THICKNESS if is_group_alias else SINGLE_FOOT_THICKNESS
	return Vector2(width * 0.5, thickness * 0.5)


func get_standoff_position(from_global_pos: Vector2, walking_bounds: Rect2, world_parent: Node2D = null) -> Vector2:
	var anchor_local: Vector2 = world_parent.to_local(global_position) if world_parent != null else global_position
	var standoff_x: float = GROUP_STANDOFF_X if is_group_alias else SINGLE_STANDOFF_X
	var preferred_side: float = -1.0 if from_global_pos.x <= global_position.x else 1.0
	var min_clearance_x: float = get_foot_half_extents().x + 32.0
	var primary: Vector2 = (anchor_local + Vector2(preferred_side * standoff_x, 0.0)).clamp(walking_bounds.position, walking_bounds.end)
	var chosen: Vector2 = primary
	if absf(primary.x - anchor_local.x) < min_clearance_x:
		var alternate: Vector2 = (anchor_local + Vector2(-preferred_side * standoff_x, 0.0)).clamp(walking_bounds.position, walking_bounds.end)
		if absf(alternate.x - anchor_local.x) > absf(primary.x - anchor_local.x):
			chosen = alternate
	return world_parent.to_global(chosen) if world_parent != null else chosen
```

---

### 4.6 `scripts/entities/InteractHotspot.gd` 兼容性核对
- `InteractHotspot.gd` 中所有距离判断均调用 `player.get_interaction_distance_to(self)`。
- 对于 `NpcAnchor`（继承 `InteractHotspot`），当主角站在 `NpcAnchor` 身侧 `116 px`（或 `148 px`）的站定锚点时：
  - `player.get_interaction_position(anchor)` 返回的就是主角脚边该站定锚点，因此 `get_interaction_distance_to(anchor)` 约为 `0 ~ 30 px`，远小于 `INTERACTION_RADIUS (330.0)`。
  - 当主角从另一侧走近（距离 `anchor` 约 `120 px`）按 `E` 键时，`get_interaction_distance_to(anchor)` 约为 `0 ~ 30 px`（同侧）或 `~240 px`（若站在对面），均 `< 330.0`，`E` 键提示和触发完全正常！
  - **门洞优先权保护**：门洞热点 `keyboard_priority = 10`（`keyboard_priority_radius = 120.0`），不受影响。

---

### 4.7 `scripts/world/WorldSceneBase.gd`
核心改造点：
1. **统一以 `get_foot_y()` 驱动 `z_index`**：
   - `_physics_process(_delta)`：
     ```gdscript
     player.z_index = roundi(player.get_foot_y())
     ```
   - `apply_spawn_point()`：
     ```gdscript
     player.z_index = roundi(player.get_foot_y())
     ```
   - `refresh_interactions()` 中生成 `NpcAnchor` 后：
     - 注意：`anchor` 在 `add_child(anchor)` 后 `global_position` 已确定，设置 `anchor.z_as_relative = false` 与 `anchor.z_index = roundi(anchor.get_foot_y())`（`position.y + NpcAnchor.GROUND_OFFSET_Y`）。
2. **`_resolve_npc_position` 支持 `is_group_alias` 动态水平最小间距**：
   - 新增辅助函数 `_get_npc_spacing_half_width(npc_id: String) -> float`：
     - 读取 `NpcManager.npcs_by_id.get(npc_id, {})`，若 `bool(npc.get("is_group_alias", false))` 返回 `140.0`（可从 `config.json` `scene_npcs.placement.group_half_width_px` 读取，默认 `140.0`）；否则返回 `minimum_spacing_px * 0.5`（`75.0`）。
   - `occupied` 数组改为 `Array[Dictionary]`，每项记录 `{"pos": anchor.position, "half_width": _get_npc_spacing_half_width(anchor.npc_id)}`。
   - 在 `_resolve_npc_position` 冲突判定中：
     ```gdscript
     var my_half_w: float = _get_npc_spacing_half_width(npc_id)
     var required_x: float = my_half_w + float(previous["half_width"])
     var prev_pos: Vector2 = previous["pos"]
     if absf(candidate.x - prev_pos.x) < required_x and absf(candidate.y - prev_pos.y) < depth_spacing:
         free = false
         break
     ```
   - 同时横向步长 `step_x = maxf(spacing, my_half_w * 2.0)`（或用 `required_x` 步进），`safe_min / safe_max` 的水平边距取 `maxf(margin, my_half_w)`，确保双人立绘不会贴边越界或与邻居重叠。
3. **新增 `_ensure_player_clear_of_npcs()` 防卡死安全推离**：
   - 在 `apply_spawn_point()` 末尾和 `refresh_interactions()` 末尾调用。
   - 遍历 `$NpcAnchors.get_children()` 中所有 `NpcAnchor`，检查主角脚底矩形与 NPC 脚底矩形是否重叠：
     ```gdscript
     func _ensure_player_clear_of_npcs() -> void:
         if player == null:
             return
         var p_half: Vector2 = player.get_foot_half_extents()
         var p_foot: Vector2 = Vector2(player.position.x, player.position.y + PlayerZhiyong.FOOT_OFFSET_Y)
         for node: Node in $NpcAnchors.get_children():
             var anchor: NpcAnchor = node as NpcAnchor
             if anchor == null:
                 continue
             var n_half: Vector2 = anchor.get_foot_half_extents()
             var n_foot: Vector2 = Vector2(anchor.position.x, anchor.position.y + NpcAnchor.GROUND_OFFSET_Y)
             var req_x: float = p_half.x + n_half.x + 4.0
             var req_y: float = p_half.y + n_half.y + 2.0
             var dx: float = p_foot.x - n_foot.x
             var dy: float = p_foot.y - n_foot.y
             if absf(dx) < req_x and absf(dy) < req_y:
                 # 优先沿前后走廊余量更大或左右侧向推开
                 var push_dir_x: float = -1.0 if dx < 0.0 else 1.0
                 var candidate_x: float = n_foot.x + push_dir_x * req_x
                 if candidate_x < player.walking_bounds.position.x or candidate_x > player.walking_bounds.end.x:
                     candidate_x = n_foot.x - push_dir_x * req_x
                 var candidate_pos: Vector2 = Vector2(candidate_x, player.position.y).clamp(player.walking_bounds.position, player.walking_bounds.end)
                 if absf(candidate_pos.x - n_foot.x) >= req_x:
                     player.position = candidate_pos
                 else:
                     var push_dir_y: float = -1.0 if dy < 0.0 else 1.0
                     var candidate_y: float = anchor.position.y + push_dir_y * req_y
                     if candidate_y < player.walking_bounds.position.y or candidate_y > player.walking_bounds.end.y:
                         candidate_y = anchor.position.y - push_dir_y * req_y
                     player.position = Vector2(player.position.x, candidate_y).clamp(player.walking_bounds.position, player.walking_bounds.end)
                 p_foot = Vector2(player.position.x, player.position.y + PlayerZhiyong.FOOT_OFFSET_Y)
         player.z_index = roundi(player.get_foot_y())
     ```

---

## 5. `tests/smoke_test.gd` 同步调整与新增回归断言

### 5.1 既有断言兼容性调整（`tests/smoke_test.gd` 第 11 组）
在 `_test_character_integration()` 中，以下两条旧断言原本直接对比 `position.y`，改造后必须同步对齐 `get_foot_y()`：
1. **第 867 行**：
   - 旧：`world.player.z_index == int(world.player.position.y)`
   - 新：`world.player.z_index == roundi(world.player.get_foot_y())`（同时断言 `is_equal_approx(world.player.get_foot_y(), world.player.global_position.y - 24.0)`）。
2. **第 885 行**：
   - 旧：`anchor.z_index == int(anchor.position.y)`
   - 新：`anchor.z_index == roundi(anchor.get_foot_y())`（同时断言 `is_equal_approx(anchor.get_foot_y(), anchor.global_position.y - 24.0)`）。
3. **第 900 行兜底槽位测试**：
   - `occupied` 参数由 `Array[Vector2]` 改为 `Array[Dictionary]`（如 `occupied.append({"pos": fallback, "half_width": 75.0})`），同步测试传入 `is_group_alias`（如 `"chen_parents"`）时与前一个 NPC 的中心距 `>= 215.0 px`。

### 5.2 新增防穿模专项回归断言（建议作为 `_test_player_npc_anti_clipping()`）
1. **物理阻挡防重合断言**：
   - 加载 `ZhiyongHome`（`S1`），找到 `heyigang` 的 `NpcAnchor`：
   - 验证 `anchor.get_node_or_null("FootBlocker") is StaticBody2D`，`collision_layer == 1`，`input_pickable == false`，`Area2D` 保持 `collision_layer == 2`。
   - 将主角放在 `heyigang` 左侧 `110 px` 处，持续模拟向右速度推动 `move_and_slide()` 20 帧，断言主角最终 `abs(player.position.x - anchor.position.x) >= 60.0`（被脚底物理盒挡住，绝对无法穿进躯干中心）。
2. **窄走廊前后绕行畅通断言**：
   - 加载 `GulinHome`（`S5`，最窄 `140 px` 走廊），找到一个处于走廊中段的 `NpcAnchor`（或放置在 `y = 1090`），将主角置于 `y = 1020`（后方）和 `y = 1160`（前方），分别模拟横向走过 `anchor.position.x` 区间，断言主角可以顺畅通过不被堵死。
3. **点击自动寻路站定锚点断言**：
   - 远离 `heyigang` `300 px`，调用 `player.move_to_and_interact(anchor, callback)`，推进物理帧直至回调触发，断言触发瞬间：
     - 回调成功触发；
     - `abs(player.position.x - anchor.position.x)` 落在 `[90.0, 150.0]`（停在身侧站定锚点，不贴脸重合）；
     - 主角自动面向 `heyigang`（`player.sprite.flip_h == (anchor.global_position.x < player.global_position.x)`）。
4. **动态刷新防卡死推离断言**：
   - 将主角故意放在 `heyigang` 精确坐标上，调用 `world.refresh_interactions()`（或 `world._ensure_player_clear_of_npcs()`），断言主角被安全推离至碰撞盒外部且仍在 `player.walking_bounds` 内。
5. **Z-Index 脚底前后切换断言**：
   - 主角在 `anchor.position.y - 30` 时 `player.z_index < anchor.z_index`；在 `anchor.position.y + 30` 时 `player.z_index > anchor.z_index`。

---

## 6. 执行与无头验收命令

`@coordinator` 按本方案修改完毕后，在项目根目录执行 Godot 4.7.2 无头验收：

```powershell
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
```

验收通过标准：`[SMOKE] ALL TESTS PASSED!` 且退出码 `0`。
