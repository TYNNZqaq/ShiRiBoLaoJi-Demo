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

@onready var camera: Camera2D = $SceneCamera
@onready var player: PlayerZhiyong = $PlayerZhiyong
@onready var seal_label: Label = $SealOverlay/SealLabel


func _ready() -> void:
	TimeSystem.time_slot_changed.connect(_on_time_changed)
	TaskManager.active_tasks_changed.connect(refresh_interactions)
	TaskManager.event_completed.connect(_on_event_completed)
	TaskManager.daily_pool_updated.connect(refresh_interactions)
	seal_label.visible = false
	seal_label.modulate.a = 0.0
	_sync_walkable_bounds()
	_on_time_changed(TimeSystem.current_day, TimeSystem.current_slot, TimeSystem.is_night_slot())
	apply_spawn_point("default")


func _physics_process(_delta: float) -> void:
	if not closeup_active:
		camera.position = Vector2(clampf(player.position.x, 1152.0, 1872.0), 648.0)
	_update_seal_label_proximity()


func _sync_walkable_bounds() -> void:
	var bounds_node: ReferenceRect = get_node_or_null("WalkableBounds") as ReferenceRect
	if bounds_node != null and player != null:
		player.walking_bounds = Rect2(bounds_node.position, bounds_node.size)


func apply_spawn_point(spawn_point: String = "default") -> void:
	_sync_walkable_bounds()
	var key: String = spawn_point
	if key == "default":
		if scene_id == "S2":
			key = "S2"
		elif scene_id in ["S7", "S8", "S9"]:
			key = scene_id
	var point: Vector2 = _resolve_spawn_position(key)
	player.position = point.clamp(player.walking_bounds.position, player.walking_bounds.end)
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
	$BackgroundDay.visible = not night
	$BackgroundNight.visible = night
	$RainOverlay.visible = TimeSystem.is_rain_day()
	$SealOverlay.visible = world_kind == "TramCrossing"
	seal_label.text = "警戒线 · 案发现场" if TimeSystem.current_day == 10 else "施工 / 安全封条 · 暂不通行"
	_update_seal_label_proximity(true)
	refresh_interactions()


func _on_event_completed(_event_id: String) -> void:
	refresh_interactions()


func refresh_interactions() -> void:
	for node: Node in $Hotspots.get_children():
		node.queue_free()
	for node: Node in $NpcAnchors.get_children():
		node.queue_free()
	match world_kind:
		"StreetResidentialA":
			_hotspot("小卖部 / 家", Vector2(540, 960), {"kind": "scene", "scene_id": "S1", "spawn_point": "default"})
			_hotspot("A栋单元门 · 进入楼道", Vector2(1240, 940), {"kind": "scene", "scene_id": "S10", "spawn_point": "default"})
			_hotspot("公告栏 · 本时段事项", Vector2(880, 880), {"kind": "location", "scene_id": "S0"})
			_hotspot("花坛 · 放大检查", Vector2(1680, 1060), {"kind": "flowerbed"})
			_hotspot("商业街 / 医院", Vector2(2160, 960), {"kind": "location", "scene_id": "S7"})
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
	var anchor_index: int = 0
	var actions: Array[Dictionary] = []
	for task_id: String in TaskManager.accepted_task_ids:
		var task: Dictionary = TaskManager.tasks_c_by_id[task_id]
		if _matches_world(String(task["scene_id"])) and TaskManager.can_complete_task(task_id):
			actions.append({"kind": "task", "id": task_id, "npc_id": task["npc_id"], "title": task["title"]})
	for event: Dictionary in TaskManager.get_available_events():
		if _matches_world(String(event["scene_id"])):
			actions.append({"kind": "event", "id": event["id"], "npc_id": event["speaker_id"], "title": event["title"]})
	for action: Dictionary in actions:
		var anchor: NpcAnchor = NPC_SCENE.instantiate() as NpcAnchor
		anchor.npc_id = String(action["npc_id"])
		anchor.title = String(action["title"])
		anchor.payload = action
		anchor.position = Vector2(650 + anchor_index * 400, 1120)
		anchor.interacted.connect(_forward_interaction)
		$NpcAnchors.add_child(anchor)
		anchor_index += 1


func _matches_world(logical_id: String) -> bool:
	return GameConfig.config_data.get("world_scenes", {}).get(logical_id, "") == world_kind


func _hotspot(title_text: String, point: Vector2, context: Dictionary) -> void:
	var hotspot: InteractHotspot = HOTSPOT_SCENE.instantiate() as InteractHotspot
	hotspot.title = title_text
	hotspot.position = point
	hotspot.payload = context
	hotspot.interacted.connect(_forward_interaction)
	$Hotspots.add_child(hotspot)


func _forward_interaction(context: Dictionary) -> void:
	player.play_depth_transition()
	interaction_requested.emit(context)


func set_flowerbed_closeup(active: bool) -> void:
	closeup_active = active
	if camera_tween != null:
		camera_tween.kill()
	camera_tween = create_tween().set_parallel(true)
	camera_tween.tween_property(camera, "zoom", Vector2(2.2, 2.2) if active else Vector2(0.833333, 0.833333), 0.45)
	camera_tween.tween_property(camera, "position", Vector2(1480, 960) if active else Vector2(1512, 648), 0.45)
