class_name WorldSceneBase
extends Node2D

signal interaction_requested(payload: Dictionary)

const HOTSPOT_SCENE: PackedScene = preload("res://scenes/entities/InteractHotspot.tscn")
const NPC_SCENE: PackedScene = preload("res://scenes/entities/NpcAnchor.tscn")

@export var scene_id: String = "S0"
@export var world_kind: String = "StreetResidentialA"

var closeup_active: bool = false
var camera_tween: Tween

@onready var camera: Camera2D = $SceneCamera
@onready var player: PlayerZhiyong = $PlayerZhiyong


func _ready() -> void:
	TimeSystem.time_slot_changed.connect(_on_time_changed)
	TaskManager.active_tasks_changed.connect(refresh_interactions)
	TaskManager.event_completed.connect(_on_event_completed)
	TaskManager.daily_pool_updated.connect(refresh_interactions)
	_on_time_changed(TimeSystem.current_day, TimeSystem.current_slot, TimeSystem.is_night_slot())
	if scene_id == "S2":
		player.position.x = 2200.0
	elif scene_id in ["S7", "S8", "S9"]:
		player.position.x = 2200.0


func _physics_process(_delta: float) -> void:
	if not closeup_active:
		camera.position = Vector2(clampf(player.position.x, 1152.0, 1872.0), 648.0)


func _on_time_changed(_day: int, _slot: int, night: bool) -> void:
	$BackgroundDay.visible = not night
	$BackgroundNight.visible = night
	$RainOverlay.visible = TimeSystem.is_rain_day()
	$SealOverlay.visible = world_kind == "TramCrossing"
	$SealOverlay/SealLabel.text = "警戒线 · 案发现场" if TimeSystem.current_day == 10 else "施工 / 安全封条 · 暂不通行"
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
			_hotspot("小卖部 / 家", Vector2(380, 960), {"kind": "scene", "scene_id": "S1"})
			_hotspot("公告栏", Vector2(850, 860), {"kind": "location", "scene_id": "S0"})
			_hotspot("花坛 · 放大检查", Vector2(1480, 1060), {"kind": "flowerbed"})
			_hotspot("商业街 / 医院", Vector2(2180, 960), {"kind": "location", "scene_id": "S7"})
			_hotspot("居民楼 B →", Vector2(2680, 1040), {"kind": "scene", "scene_id": "S6"})
		"StreetResidentialB":
			_hotspot("← 家属院主街", Vector2(280, 1030), {"kind": "scene", "scene_id": "S0"})
			var residents: Array[String] = ["xuya", "gulin", "wangxiufang", "zhaojianguo", "chen_xiaowen", "zhou_qingqing", "zhang_shifu", "cai_ayi"]
			for index: int in range(residents.size()):
				var npc_id: String = residents[index]
				_hotspot(String(NpcManager.npcs_by_id[npc_id]["name"]) + "家", Vector2(650 + (index % 4) * 560, 770 + (index / 4) * 250), {"kind": "visit", "npc_id": npc_id})
			_hotspot("电车道口 →", Vector2(2800, 1130), {"kind": "scene", "scene_id": "S9"})
		"ZhiyongHome":
			_hotspot("← 家属院主街", Vector2(380, 1100), {"kind": "scene", "scene_id": "S0"})
			_hotspot("柜台 / 看店", Vector2(850, 850), {"kind": "location", "scene_id": "S1"})
			_hotspot("监控回放", Vector2(1250, 650), {"kind": "monitor"})
			_hotspot("饭桌", Vector2(1830, 900), {"kind": "meal"})
			_hotspot("睡觉至次日", Vector2(2470, 900), {"kind": "sleep"})
		"TramCrossing":
			_hotspot("← 家属院", Vector2(300, 1030), {"kind": "scene", "scene_id": "S6"})
			_hotspot("二手商店", Vector2(950, 940), {"kind": "shop"})
			_hotspot("电车道口", Vector2(2200, 1030), {"kind": "tram"})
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
