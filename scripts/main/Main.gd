extends Node

var current_world: WorldSceneBase
var pending_forced_id: String = ""
var stamp_tween: Tween


func _ready() -> void:
	add_to_group("main_controller")
	UIManager.bind_main(self)
	_build_location_stamp()
	UIManager.scene_changed.connect(_on_scene_stamp)
	TimeSystem.forced_event_triggered.connect(_on_forced_event)
	TimeSystem.day10_settlement_reached.connect(_on_settlement)
	TaskManager.demo_death_triggered.connect(_on_demo_death_triggered)
	LoopSaveManager.loop_restarted.connect(_on_loop_restarted)
	var play_opening: bool = _should_play_opening_cutscene()
	var initial_scene: String = String(GameConfig.get_section("opening_cutscene").get("initial_scene_id", "S2")) if play_opening else String(LoopSaveManager.get_flag("current_scene", "S0"))
	change_world_scene(initial_scene)
	if play_opening:
		UIManager.show_opening_cutscene()
		return
	TimeSystem.check_forced_events()
	if TimeSystem.settlement_reached or (GameConfig.is_demo_mode() and bool(LoopSaveManager.get_flag("demo_death_settled", false))):
		call_deferred("_on_settlement", true)


func _should_play_opening_cutscene() -> bool:
	var opening_cfg: Dictionary = GameConfig.get_section("opening_cutscene")
	if not bool(opening_cfg.get("enabled", true)):
		return false
	if bool(LoopSaveManager.get_flag("pending_opening_cutscene", false)):
		return true
	var is_interactive_user_run: bool = DisplayServer.get_name() != "headless" and LoopSaveManager.storage_path == "user://save_loop.json"
	if is_interactive_user_run:
		var loop_count: int = int(LoopSaveManager.persistent_data.get("loop_count", 1))
		var fresh_d1_s1: bool = loop_count <= 1 and TimeSystem.current_day == 1 and TimeSystem.current_slot == 1
		var no_progress: bool = TaskManager.first_done_in_loop_ids.is_empty() and TaskManager.completed_today_ids.is_empty() and TaskManager.completed_event_ids.is_empty()
		var not_played: bool = not bool(LoopSaveManager.get_flag("opening_cutscene_played", false))
		if fresh_d1_s1 and no_progress and not_played and not TimeSystem.settlement_reached:
			return true
	return false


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


func _on_settlement(restore_stamped: bool = false) -> void:
	UIManager.show_settlement(restore_stamped)


func _on_demo_death_triggered(_ending_id: String, _count: int) -> void:
	call_deferred("_present_demo_death_sequence")


func _present_demo_death_sequence() -> void:
	# 延迟期间可能已翻回新周目；旧请求不得再次打开结算。
	if not GameConfig.is_demo_mode() or not bool(LoopSaveManager.get_flag("demo_death_settled", false)):
		return
	UIManager.show_demo_death_sequence()


func _exit_tree() -> void:
	if UIManager.main == self:
		UIManager.close_all()
		UIManager.main = null


func _on_loop_restarted(_count: int, _reason: String) -> void:
	pending_forced_id = ""
	UIManager.close_all()
	change_world_scene("S0")


func _build_location_stamp() -> void:
	var stamp: Control = $TransitionLayer/LocationStamp
	var transition: Dictionary = GameConfig.get_section("world_visual").get("transition", {})
	var rect: Array = transition.get("stamp_rect", [660,176,600,70])
	stamp.position = Vector2(float(rect[0]), float(rect[1]))
	stamp.size = Vector2(float(rect[2]), float(rect[3]))
	var settings: Dictionary = GameConfig.get_section("world_visual").get("prompts",{})
	var path: String = String(settings.get("tag_texture",""))
	var panel: Control
	if not path.is_empty() and ResourceLoader.exists(path):
		panel = UIManager.make_nine_patch(stamp,path,Rect2(Vector2.ZERO,stamp.size),Vector4(24,16,24,16))
	else:
		var fallback: Panel = Panel.new()
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color("c9ab7c")
		style.border_color = Color("5c4431")
		style.set_border_width_all(2)
		style.set_corner_radius_all(3)
		fallback.add_theme_stylebox_override("panel",style)
		fallback.size = stamp.size
		stamp.add_child(fallback)
		panel = fallback
	panel.name = "StampTag"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label: Label = UIManager.make_label(stamp,"",Rect2(Vector2(16,8),stamp.size-Vector2(32,16)),30,Color("30291f"))
	label.name = "LocationStampLabel"
	label.add_theme_font_override("font",UIManager.get_dialogue_font("important"))


func _on_scene_stamp(id: String) -> void:
	if $TransitionLayer/FadeRect.color.a < 0.5:
		if stamp_tween != null:
			stamp_tween.kill()
		$TransitionLayer/LocationStamp.hide()
		return
	var settings: Dictionary = GameConfig.get_section("world_visual").get("transition",{})
	var stamp: Control = $TransitionLayer/LocationStamp
	stamp.get_node("LocationStampLabel").text = "%s  ·  %s" % [String(settings.get("location_stamps",{}).get(id,id)),GameConfig.get_slot_label(TimeSystem.current_slot)]
	if stamp_tween != null:
		stamp_tween.kill()
	stamp.show()
	stamp.modulate.a = 1
	stamp_tween = create_tween().bind_node(stamp)
	stamp_tween.tween_interval(float(settings.get("stamp_hold_sec",0.9)))
	stamp_tween.tween_property(stamp,"modulate:a",0.0,float(settings.get("stamp_fade_sec",0.5)))
	stamp_tween.tween_callback(stamp.hide)
	current_world.play_entry_push()


func show_location_stamp_now(id: String = "") -> void:
	var resolved_id: String = id if not id.is_empty() else (current_world.scene_id if current_world != null else "S2")
	var settings: Dictionary = GameConfig.get_section("world_visual").get("transition", {})
	var stamp: Control = $TransitionLayer/LocationStamp
	var label: Label = stamp.get_node_or_null("LocationStampLabel") as Label
	if label != null:
		label.text = "%s  ·  %s" % [String(settings.get("location_stamps", {}).get(resolved_id, resolved_id)), GameConfig.get_slot_label(TimeSystem.current_slot)]
	if stamp_tween != null:
		stamp_tween.kill()
	stamp.show()
	stamp.modulate.a = 1.0
	stamp_tween = create_tween().bind_node(stamp)
	stamp_tween.tween_interval(float(settings.get("stamp_hold_sec", 0.9)))
	stamp_tween.tween_property(stamp, "modulate:a", 0.0, float(settings.get("stamp_fade_sec", 0.5)))
	stamp_tween.tween_callback(stamp.hide)


func hide_location_stamp_now() -> void:
	if stamp_tween != null:
		stamp_tween.kill()
	var stamp: Control = get_node_or_null("TransitionLayer/LocationStamp") as Control
	if stamp != null:
		stamp.hide()
	var fade: ColorRect = get_node_or_null("TransitionLayer/FadeRect") as ColorRect
	if fade != null:
		fade.color.a = 0.0


func trigger_suspicion_maxed_cutscene(reason: String = "", payload: Dictionary = {}) -> Control:
	var merged: Dictionary = payload.duplicate(true)
	if not reason.is_empty():
		var res: Dictionary = merged.get("result", {}).duplicate(true)
		res["reason"] = reason
		merged["result"] = res
	if bool(merged.get("skip_warning", false)) or bool(merged.get("skip_to_handoff", false)):
		return UIManager.show_suspicion_chase_cutscene(merged)
	return UIManager.show_suspicion_maxed_warning(merged)
