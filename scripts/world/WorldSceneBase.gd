class_name WorldSceneBase
extends Node2D

signal interaction_requested(payload: Dictionary)

const HOTSPOT_SCENE: PackedScene = preload("res://scenes/entities/InteractHotspot.tscn")
const NPC_SCENE: PackedScene = preload("res://scenes/entities/NpcAnchor.tscn")
const SEAL_PROXIMITY_RADIUS: float = 380.0
const TRAM_SEAL_POS: Vector2 = Vector2(2050.0, 1030.0)

@export var scene_id: String = "S0"
@export var world_kind: String = "StreetResidentialA"

var closeup_active: bool = false
var camera_tween: Tween
var _seal_shown: bool = false
var _seal_tween: Tween
var visual_rig: Node
var _first_time_apply: bool = true
var entry_push_tween: Tween

@onready var camera: Camera2D = $SceneCamera
@onready var player: PlayerZhiyong = $PlayerZhiyong
@onready var seal_label: Label = $SealOverlay/SealLabel


func _ready() -> void:
	$BackgroundDay.z_index = -100
	$BackgroundNight.z_index = -100
	$RainOverlay.z_index = -100
	$Hotspots.z_index = 500
	$NpcAnchors.z_index = 0
	$SealOverlay.z_index = 2000
	player.z_as_relative = false
	TimeSystem.time_slot_changed.connect(_on_time_changed)
	TaskManager.active_tasks_changed.connect(refresh_interactions)
	TaskManager.event_completed.connect(_on_event_completed)
	TaskManager.daily_pool_updated.connect(refresh_interactions)
	seal_label.visible = false
	seal_label.modulate.a = 0.0
	_sync_walkable_bounds()
	visual_rig = preload("res://scripts/world/WorldVisualRig.gd").new()
	add_child(visual_rig)
	visual_rig.build(self)
	$Hotspots.child_entered_tree.connect(visual_rig.on_actor_added)
	$NpcAnchors.child_entered_tree.connect(visual_rig.on_actor_added)
	_on_time_changed(TimeSystem.current_day, TimeSystem.current_slot, TimeSystem.is_night_slot())
	apply_spawn_point("default")


func _physics_process(_delta: float) -> void:
	player.z_index = roundi(player.get_foot_y())
	if not closeup_active:
		camera.position = Vector2(clampf(player.position.x, 1152.0, 1872.0), 648.0)
	_update_seal_label_proximity()
	if visual_rig != null:
		visual_rig.update_frame(camera)


func _sync_walkable_bounds() -> void:
	var bounds_node: ReferenceRect = get_node_or_null("WalkableBounds") as ReferenceRect
	if bounds_node != null and player != null:
		player.walking_bounds = Rect2(bounds_node.position, bounds_node.size)
	var grounded_bounds: Array = _grounding_rules().get("anchor_bounds", [])
	if grounded_bounds.size() == 4:
		player.walking_bounds = Rect2(float(grounded_bounds[0]), float(grounded_bounds[1]), float(grounded_bounds[2]), float(grounded_bounds[3]))


func _grounding_rules() -> Dictionary:
	return GameConfig.config_data.get("scene_grounding", {}).get(world_kind, {})


func get_ground_floor_y(x: float) -> float:
	# 配置记录底图路面边界的真实像素 Y，统一转换到 -24px 脚底契约。
	var profile: Array = _grounding_rules().get("floor_profile", [])
	if profile.is_empty():
		return player.walking_bounds.position.y + PlayerZhiyong.FOOT_OFFSET_Y
	for index: int in range(1, profile.size()):
		var previous: Array = profile[index - 1]
		var next: Array = profile[index]
		if x <= float(next[0]):
			var weight: float = clampf((x - float(previous[0])) / maxf(1.0, float(next[0]) - float(previous[0])), 0.0, 1.0)
			return lerpf(float(previous[1]), float(next[1]), weight)
	return float(profile.back()[1])


func clamp_character_to_ground(point: Vector2) -> Vector2:
	var bounded: Vector2 = point.clamp(player.walking_bounds.position, player.walking_bounds.end)
	if not _grounding_rules().is_empty():
		bounded.y = maxf(bounded.y, get_ground_floor_y(bounded.x) - PlayerZhiyong.FOOT_OFFSET_Y)
	return bounded


func apply_spawn_point(spawn_point: String = "default") -> void:
	_sync_walkable_bounds()
	var key: String = spawn_point
	if key == "default":
		if scene_id == "S2":
			key = "S2"
		elif scene_id in ["S7", "S8", "S9"]:
			key = scene_id
	var point: Vector2 = _resolve_spawn_position(key)
	var grounding: Dictionary = _grounding_rules()
	if not grounding.is_empty():
		point.y = float(grounding.get("spawn_anchor_y", point.y))
		var override_point: Array = grounding.get("spawn_overrides", {}).get(key, [])
		if override_point.size() == 2:
			point = Vector2(float(override_point[0]), float(override_point[1]))
	player.position = clamp_character_to_ground(point)
	_ensure_player_clear_of_npcs()
	player.z_index = roundi(player.get_foot_y())
	camera.position = Vector2(clampf(player.position.x, 1152.0, 1872.0), 648.0)
	camera.reset_smoothing()
	_update_seal_label_proximity(true)
	for hotspot: Node in $Hotspots.get_children():
		if hotspot.has_method("refresh_proximity_prompt"):
			hotspot.call("refresh_proximity_prompt", true)
	for anchor: Node in $NpcAnchors.get_children():
		if anchor.has_method("refresh_proximity_prompt"):
			anchor.call("refresh_proximity_prompt", true)


func _resolve_spawn_position(spawn_key: String) -> Vector2:
	match world_kind:
		"StreetResidentialA":
			match spawn_key:
				"from_zhiyong":
					return Vector2(540.0, 1120.0)
				"from_stairwell_a":
					return Vector2(1240.0, 1120.0)
				"from_tram", "S7":
					return Vector2(2580.0, 1120.0)
				_:
					return Vector2(220.0, 1120.0)
		"TramCrossing":
			match spawn_key:
				"from_building_b", "S9":
					return Vector2(2380.0, 1120.0)
				_:
					return Vector2(280.0, 1120.0)
		"StreetResidentialB":
			match spawn_key:
				"from_stairwell_b":
					return Vector2(1340.0, 1120.0)
				_:
					return Vector2(220.0, 1120.0)
		"ZhiyongHome":
			if spawn_key == "S2":
				return Vector2(1520.0, 1100.0)
			return Vector2(440.0, 1100.0)
		"StairwellA":
			if spawn_key == "from_gulin":
				return Vector2(1660.0, 1090.0)
			return Vector2(360.0, 1090.0)
		"StairwellB":
			match spawn_key:
				"from_xuya":
					return Vector2(1010.0, 1090.0)
				"from_zhang":
					return Vector2(1760.0, 1090.0)
				_:
					return Vector2(360.0, 1090.0)
		"GulinHome", "XuyaHome":
			return Vector2(440.0, 1090.0)
		"ZhangRepairShop":
			return Vector2(420.0, 1090.0)
	return Vector2(440.0, 1120.0)


func _update_seal_label_proximity(immediate: bool = false) -> void:
	var should_show: bool = $SealOverlay.visible and not UIManager.has_modal() and player.position.distance_to(TRAM_SEAL_POS) < SEAL_PROXIMITY_RADIUS
	if should_show == _seal_shown and not immediate:
		return
	_seal_shown = should_show
	if _seal_tween != null:
		_seal_tween.kill()
	if immediate:
		seal_label.modulate.a = 1.0 if should_show else 0.0
		seal_label.visible = should_show
		return
	if should_show:
		seal_label.visible = true
		_seal_tween = create_tween().bind_node(self)
		_seal_tween.tween_property(seal_label, "modulate:a", 1.0, 0.16)
	else:
		_seal_tween = create_tween().bind_node(self)
		_seal_tween.tween_property(seal_label, "modulate:a", 0.0, 0.12)
		_seal_tween.tween_callback(seal_label.hide)


func _on_time_changed(_day: int, _slot: int, night: bool) -> void:
	$BackgroundDay.modulate = Color.WHITE
	$BackgroundNight.modulate = Color.WHITE
	$BackgroundDay.visible = not night
	$BackgroundNight.visible = night
	$RainOverlay.visible = TimeSystem.is_rain_day()
	if visual_rig != null:
		visual_rig.on_time_changed(_day, _slot, night, _first_time_apply)
	_first_time_apply = false
	$SealOverlay.visible = world_kind == "TramCrossing"
	seal_label.text = "警戒线 · 案发现场" if TimeSystem.current_day == 10 else "施工 / 安全封条 · 暂不通行"
	_update_seal_label_proximity(true)
	refresh_interactions()


func _on_event_completed(_event_id: String) -> void:
	refresh_interactions()


func refresh_interactions() -> void:
	for node: Node in $Hotspots.get_children():
		$Hotspots.remove_child(node)
		node.queue_free()
	for node: Node in $NpcAnchors.get_children():
		$NpcAnchors.remove_child(node)
		node.queue_free()
	match world_kind:
		"StreetResidentialA":
			_hotspot("小卖部 / 家", Vector2(540, 960), {"kind": "scene", "scene_id": "S1", "spawn_point": "default"})
			_hotspot("A栋单元门 · 进入楼道", Vector2(1240, 940), {"kind": "scene", "scene_id": "S10", "spawn_point": "default"})
			_hotspot("公告栏 · 本时段事项", Vector2(880, 880), {"kind": "location", "scene_id": "S0"})
			_hotspot("花坛 · 放大检查", Vector2(2160, 1040), {"kind": "flowerbed"})
			_hotspot("商业街 / 医院", Vector2(2560, 900), {"kind": "location", "scene_id": "S7"})
			_hotspot("轻轨方向 →", Vector2(2760, 1040), {"kind": "scene", "scene_id": "S9", "spawn_point": "from_building_a"})
		"StreetResidentialB":
			_hotspot("← 轻轨", Vector2(200, 1040), {"kind": "scene", "scene_id": "S9", "spawn_point": "from_building_b"})
			_hotspot("B栋单元门 · 进入楼道", Vector2(1340, 940), {"kind": "scene", "scene_id": "S11", "spawn_point": "default"})
		"ZhiyongHome":
			_hotspot("← 离开家（居民楼 A）", Vector2(320, 1060), {"kind": "scene", "scene_id": "S0", "spawn_point": "from_zhiyong"})
			_hotspot("小卖部柜台 / 看店", Vector2(780, 880), {"kind": "location", "scene_id": "S1"})
			_hotspot("监控回放", Vector2(1240, 740), {"kind": "monitor"})
			_hotspot("饭桌", Vector2(1720, 920), {"kind": "meal"})
			_hotspot("睡觉至次日", Vector2(2480, 920), {"kind": "sleep"})
		"TramCrossing":
			_hotspot("← 居民楼 A", Vector2(220, 1040), {"kind": "scene", "scene_id": "S0", "spawn_point": "from_tram"})
			_hotspot("二手商店", Vector2(950, 940), {"kind": "shop"})
			_hotspot("电车道口", Vector2(2050, 1030), {"kind": "tram"})
			_hotspot("居民楼 B →", Vector2(2520, 1020), {"kind": "scene", "scene_id": "S6", "spawn_point": "default"})
		"StairwellA":
			_hotspot("← 返回居民楼 A", Vector2(260, 1040), {"kind": "scene", "scene_id": "S0", "spawn_point": "from_stairwell_a"})
			_hotspot("楼梯 · 选择楼层住户", Vector2(1660, 920), {"kind": "stairwell_menu", "building": "A"})
		"StairwellB":
			_hotspot("← 返回居民楼 B", Vector2(260, 1040), {"kind": "scene", "scene_id": "S6", "spawn_point": "from_stairwell_b"})
			_hotspot("1楼防盗门 · 小雅家", Vector2(1010, 880), {"kind": "enter_household", "npc_id": "xuya", "scene_id": "S4", "spawn_point": "default"})
			_hotspot("楼梯 · 选择楼层住户", Vector2(1760, 920), {"kind": "stairwell_menu", "building": "B"})
		"GulinHome":
			_hotspot("← 返回 A栋楼道", Vector2(360, 1020), {"kind": "scene", "scene_id": "S10", "spawn_point": "from_gulin"})
			_hotspot("餐桌 / 客厅", Vector2(920, 920), {"kind": "household_room", "npc_id": "gulin"})
			_hotspot("书房 / 练琴角", Vector2(2360, 920), {"kind": "location", "scene_id": "S5"})
		"XuyaHome":
			_hotspot("← 返回 B栋楼道", Vector2(360, 1020), {"kind": "scene", "scene_id": "S11", "spawn_point": "from_xuya"})
			_hotspot("客厅茶几", Vector2(1480, 920), {"kind": "household_room", "npc_id": "xuya"})
			_hotspot("卧室窗台", Vector2(2360, 920), {"kind": "location", "scene_id": "S4"})
		"ZhangRepairShop":
			_hotspot("← 返回 B栋楼道", Vector2(320, 1020), {"kind": "scene", "scene_id": "S11", "spawn_point": "from_zhang"})
			_hotspot("家电维修台", Vector2(1340, 900), {"kind": "location", "scene_id": "S12"})
			_hotspot("旧电器工作桌", Vector2(2060, 920), {"kind": "household_room", "npc_id": "zhang_shifu"})
	# 同一物理街景承载多个策划场景，任务与事件从表中读取。
	var actions: Array[Dictionary] = []
	var seen_npcs: Dictionary = {}
	for task_id: String in TaskManager.accepted_task_ids:
		var task: Dictionary = TaskManager.tasks_c_by_id[task_id]
		if _matches_world(String(task["scene_id"])) and TaskManager.can_complete_task(task_id):
			actions.append({"kind": "task", "id": task_id, "npc_id": task["npc_id"], "title": task["title"]})
	for event: Dictionary in TaskManager.get_available_events():
		if _matches_world(String(event["scene_id"])):
			actions.append({"kind": "event", "id": event["id"], "npc_id": event["speaker_id"], "title": event["title"]})
	for action: Dictionary in actions:
		seen_npcs[String(action["npc_id"])] = true
	var scene_rules: Dictionary = GameConfig.config_data.get("scene_npcs", {})
	for resident: Dictionary in scene_rules.get("ambient_residents", {}).get(world_kind, []):
		var resident_id: String = String(resident.get("npc_id", ""))
		if seen_npcs.has(resident_id) or not NpcManager.npcs_by_id.has(resident_id) or not _resident_is_available(resident):
			continue
		actions.append({"kind": resident.get("action_kind", "visit"), "npc_id": resident_id, "title": NpcManager.npcs_by_id[resident_id].get("name", "")})
		seen_npcs[resident_id] = true
	var occupied: Array = []
	var fallback_index: int = 0
	var named_positions: Dictionary = scene_rules.get("positions", {}).get(world_kind, {})
	var named_facings: Dictionary = scene_rules.get("facings", {}).get(world_kind, {})
	var placed_npcs: Dictionary = {}
	for action: Dictionary in actions:
		# 同一人可能绑定多个零工或事件；按任务优先只生成一名实体。
		if placed_npcs.has(String(action["npc_id"])):
			continue
		placed_npcs[String(action["npc_id"])] = true
		var anchor: NpcAnchor = NPC_SCENE.instantiate() as NpcAnchor
		anchor.npc_id = String(action["npc_id"])
		anchor.title = String(action["title"])
		anchor.payload = action
		anchor.position = _resolve_npc_position(anchor.npc_id, fallback_index, occupied)
		if not named_positions.has(anchor.npc_id):
			fallback_index += 1
		occupied.append({"pos": anchor.position, "half_width": _get_npc_spacing_half_width(anchor.npc_id)})
		anchor.z_as_relative = false
		anchor.default_facing = String(named_facings.get(anchor.npc_id, "right" if anchor.position.x < player.walking_bounds.get_center().x else "left"))
		anchor.interacted.connect(_forward_interaction)
		$NpcAnchors.add_child(anchor)
		anchor.z_index = roundi(anchor.get_foot_y())
	_ensure_player_clear_of_npcs()
	if visual_rig != null:
		visual_rig.sync_all_actors()
		visual_rig.refresh_narrative()


func _resident_is_available(resident: Dictionary) -> bool:
	if bool(resident.get("requires_play_slot", false)) and not TimeSystem.is_play_slot():
		return false
	if resident.has("day_min") and TimeSystem.current_day < int(resident["day_min"]):
		return false
	if resident.has("day_max") and TimeSystem.current_day > int(resident["day_max"]):
		return false
	if resident.has("slots"):
		var matches_slot: bool = false
		for slot: Variant in resident["slots"]:
			if int(slot) == TimeSystem.current_slot:
				matches_slot = true
		if not matches_slot:
			return false
	var demo_access: bool = GameConfig.is_demo_mode() and bool(GameConfig.get_demo_config().get("bypass_hospital_and_home_gates", true))
	if bool(resident.get("hide_when_hospitalized", false)) and not demo_access:
		var hospitalization: Dictionary = GameConfig.config_data.get("scene_npcs", {}).get("hospitalization", {})
		if TimeSystem.current_day >= int(hospitalization.get("day_min", 3)) and not bool(LoopSaveManager.get_flag(String(hospitalization.get("discharged_flag", "zhang_discharged")), false)):
			return false
	return true


func _get_npc_spacing_half_width(npc_id: String) -> float:
	var placement: Dictionary = GameConfig.config_data.get("scene_npcs", {}).get("placement", {})
	var base_half: float = float(placement.get("minimum_spacing_px", 150.0)) * 0.5
	var npc: Dictionary = NpcManager.npcs_by_id.get(npc_id, {})
	if bool(npc.get("is_group_alias", false)):
		return float(placement.get("group_half_width_px", 140.0))
	return base_half


func _resolve_npc_position(npc_id: String, fallback_index: int, occupied: Array) -> Vector2:
	var scene_rules: Dictionary = GameConfig.config_data.get("scene_npcs", {})
	var named: Dictionary = scene_rules.get("positions", {}).get(world_kind, {})
	var slots: Array = scene_rules.get("fallback_slots", {}).get(world_kind, [])
	var coordinates: Array = named.get(npc_id, slots[fallback_index % slots.size()] if not slots.is_empty() else [])
	var point: Vector2 = Vector2(float(coordinates[0]), float(coordinates[1])) if coordinates.size() >= 2 else player.walking_bounds.get_center()
	var placement: Dictionary = scene_rules.get("placement", {})
	var spacing: float = float(placement.get("minimum_spacing_px", 150.0))
	var depth_spacing: float = float(placement.get("depth_spacing_px", 64.0))
	var stagger: float = float(placement.get("stagger_y_px", 14.0))
	var my_half_w: float = _get_npc_spacing_half_width(npc_id)
	var margin: float = maxf(float(placement.get("safe_margin_px", 100.0)), my_half_w)
	var safe_min: Vector2 = player.walking_bounds.position + Vector2(margin, 0.0)
	var safe_max: Vector2 = player.walking_bounds.end - Vector2(margin, 0.0)
	var step_x: float = maxf(spacing, my_half_w * 2.0)
	# 原定点优先，冲突时左右微错开；密集情况下使用行走带的另一深度层。
	for row: int in [0, 1, -1, 2, -2]:
		for index: int in range(occupied.size() * 2 + 3):
			var direction: float = 1.0 if index % 2 == 1 else -1.0
			var step: float = ceilf(float(index) / 2.0)
			var offset_y: float = depth_spacing * row + (stagger * direction if index > 0 and row == 0 else 0.0)
			var candidate: Vector2 = (point + Vector2(step_x * step * direction, offset_y)).clamp(safe_min, safe_max)
			candidate = clamp_character_to_ground(candidate)
			var free: bool = true
			for entry: Variant in occupied:
				var previous: Vector2 = Vector2.ZERO
				var prev_half_w: float = spacing * 0.5
				if entry is Dictionary:
					previous = entry.get("pos", Vector2.ZERO)
					prev_half_w = float(entry.get("half_width", spacing * 0.5))
				elif entry is Vector2:
					previous = entry
				if absf(candidate.x - previous.x) < (my_half_w + prev_half_w) and absf(candidate.y - previous.y) < depth_spacing:
					free = false
					break
			if free:
				return candidate
	push_warning("驻场槽位已满：" + world_kind + " / " + npc_id)
	return point.clamp(safe_min, safe_max)


func _ensure_player_clear_of_npcs() -> void:
	if player == null or not has_node("NpcAnchors"):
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


func _matches_world(logical_id: String) -> bool:
	return GameConfig.config_data.get("world_scenes", {}).get(logical_id, "") == world_kind


func _hotspot(title_text: String, point: Vector2, context: Dictionary) -> void:
	var hotspot: InteractHotspot = HOTSPOT_SCENE.instantiate() as InteractHotspot
	hotspot.title = title_text
	hotspot.position = point
	hotspot.payload = context
	if String(context.get("kind", "")) in ["scene", "enter_household", "stairwell_menu"]:
		hotspot.keyboard_priority = 10
		hotspot.keyboard_priority_radius = float(GameConfig.config_data.get("scene_npcs", {}).get("placement", {}).get("door_priority_radius_px", 120.0))
	hotspot.interacted.connect(_forward_interaction)
	$Hotspots.add_child(hotspot)


func _forward_interaction(context: Dictionary) -> void:
	player.play_depth_transition()
	interaction_requested.emit(context)


func set_flowerbed_closeup(active: bool) -> void:
	closeup_active = active
	if entry_push_tween != null:
		entry_push_tween.kill()
	if visual_rig != null:
		visual_rig.set_closeup(active)
	if camera_tween != null:
		camera_tween.kill()
	camera_tween = create_tween().set_parallel(true)
	var config: Dictionary = GameConfig.get_section("world_visual").get("flowerbed_closeup", {})
	var center: Array = config.get("center", [2140, 960])
	var duration: float = float(config.get("sec", 0.45))
	camera_tween.tween_property(camera, "zoom", Vector2.ONE * float(config.get("zoom", 1.45)) if active else Vector2.ONE * 0.833333, duration)
	camera_tween.tween_property(camera, "position", Vector2(float(center[0]), float(center[1])) if active else Vector2(clampf(player.position.x, 1152, 1872), 648), duration)


func play_entry_push() -> void:
	if closeup_active:
		return
	if entry_push_tween != null:
		entry_push_tween.kill()
	var settings: Dictionary = GameConfig.get_section("world_visual").get("transition", {})
	camera.zoom = Vector2.ONE * 0.833333 * float(settings.get("entry_push_zoom_mul", 1.03))
	entry_push_tween = create_tween().bind_node(self).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	entry_push_tween.tween_property(camera, "zoom", Vector2.ONE * 0.833333, float(settings.get("entry_push_sec", 0.5)))
