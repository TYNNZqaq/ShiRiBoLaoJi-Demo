extends SceneTree
## Rendered evidence; isolates settings and saves before creating world nodes.
var world: Node2D

func _init() -> void:
	call_deferred("_capture")

func _capture() -> void:
	root.get_node("LoopSaveManager").set("storage_path", "res://tests/.runtime/calendar_capture_loop.json")
	root.get_node("LoopSaveManager").set("autosave_enabled", false)
	root.get_node("SystemSettings").set("storage_path", "res://tests/.runtime/calendar_capture_settings.json")
	root.get_node("GameConfig").call("set_demo_mode_override",false)
	root.get_node("DemoDayOneGuard").call("set_lock_override",false)
	root.get_node("LoopSaveManager").call("restart_loop","calendar_capture")
	_go(2)
	root.size = Vector2i(1920,1080)
	world = (load("res://scenes/world/ZhiyongHome.tscn") as PackedScene).instantiate()
	root.add_child(world)
	world.get_node("PlayerZhiyong").position = Vector2(1420,1096)
	var canvas: CanvasLayer = CanvasLayer.new()
	root.add_child(canvas)
	canvas.add_child((load("res://scenes/ui/MainHUD.tscn") as PackedScene).instantiate())
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://日历与图层修复/质检/calendar-pillar-day.png")
	_go(6)
	await create_timer(0.6).timeout
	world.get_node("PlayerZhiyong").position = Vector2(1420,1096)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://日历与图层修复/质检/calendar-pillar-night.png")
	quit()

func _go(slot: int) -> void:
	var time: Node = root.get_node("TimeSystem")
	var tasks: Node = root.get_node("TaskManager")
	while int(time.get("current_slot")) < slot:
		if bool(tasks.call("has_pending_forced_event")):
			for event: Dictionary in tasks.call("get_available_events"):
				if event.get("trigger_mode", "") == "forced":
					tasks.call("complete_event", String(event["id"]))
		else:
			time.call("advance_slot")
