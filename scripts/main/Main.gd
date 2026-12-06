extends Node

var current_world: WorldSceneBase
var pending_forced_id: String = ""


func _ready() -> void:
	add_to_group("main_controller")
	UIManager.bind_main(self)
	TimeSystem.forced_event_triggered.connect(_on_forced_event)
	TimeSystem.day10_settlement_reached.connect(_on_settlement)
	LoopSaveManager.loop_restarted.connect(_on_loop_restarted)
	change_world_scene(String(LoopSaveManager.get_flag("current_scene", "S0")))
	TimeSystem.check_forced_events()
	if TimeSystem.settlement_reached:
		call_deferred("_on_settlement")


func change_world_scene(scene_id: String, spawn_point: String = "default") -> void:
	var world_name: String = String(GameConfig.config_data.get("world_scenes", {}).get(scene_id, "StreetResidentialA"))
	if current_world != null:
		$WorldContainer.remove_child(current_world)
		current_world.queue_free()
	var scene: PackedScene = load("res://scenes/world/" + world_name + ".tscn") as PackedScene
	current_world = scene.instantiate() as WorldSceneBase
	current_world.scene_id = scene_id
	current_world.interaction_requested.connect(_on_interaction)
	$WorldContainer.add_child(current_world)
	current_world.apply_spawn_point(spawn_point)
	LoopSaveManager.set_flag("current_scene", scene_id)
	UIManager.scene_changed.emit(scene_id)


func _on_interaction(context: Dictionary) -> void:
	if UIManager.has_modal():
		return
	if context.get("kind", "") == "scene":
		UIManager.change_world_scene(String(context["scene_id"]), String(context.get("spawn_point", "default")))
	elif context.get("kind", "") == "flowerbed":
		UIManager.show_flowerbed_closeup(not current_world.closeup_active)
	elif UIManager.has_method("handle_world_action"):
		UIManager.call("handle_world_action", context)


func _on_forced_event(event_id: String) -> void:
	if pending_forced_id == event_id:
		return
	pending_forced_id = event_id
	call_deferred("_present_forced_event")


func _present_forced_event() -> void:
	if pending_forced_id.is_empty():
		return
	var event: Dictionary = TaskManager.events_by_id.get(pending_forced_id, {})
	pending_forced_id = ""
	if event.is_empty() or not TaskManager.has_pending_forced_event():
		return
	UIManager.close_all()
	change_world_scene(String(event["scene_id"]))
	UIManager.call("_show_action_dialogue", {"kind": "event", "id": event["id"]})


func _on_settlement() -> void:
	UIManager.show_settlement()


func _on_loop_restarted(_count: int, _reason: String) -> void:
	pending_forced_id = ""
	UIManager.close_all()
	change_world_scene("S0")
