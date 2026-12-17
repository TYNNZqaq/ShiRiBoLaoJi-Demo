extends Node

signal scene_changed(scene_id: String)
signal dialogue_finished(context: Dictionary)
signal overlay_closed(overlay_name: String)
signal modal_state_changed(active: bool)
signal death_seal_stamped(variant_id: String)
signal demo_death_seal_stamped(ending_id: String)
signal suspicion_warning_started()
signal suspicion_warning_finished(skipped: bool)
signal suspicion_chase_started()
signal suspicion_chase_phase_changed(phase_index: int, phase_name: String)
signal suspicion_chase_finished(skipped: bool)
signal quit_requested()

const FONT_UI_MAIN_PATH: String = "res://assets/fonts/LXGWWenKai-Regular.ttf"
const FONT_DIALOGUE_IMPORTANT_PATH: String = "res://assets/fonts/SourceHanSerifSC-Medium.otf"

var main: Node
var overlay_stack: Array[Control] = []
var ui_theme: Theme
var notice: Label
var notice_banner: Control
var ui_main_font: Font
var dialogue_important_font: Font
var quit_interceptor: Callable = Callable()
var gm_layer: CanvasLayer
var gm_overlay: Control
var gm_suppress_forced_events: bool = false
var _gm_forced_override_touched: bool = false
var gm_pending_jump: Dictionary = {}


func _ready() -> void:
	ui_theme = Theme.new()
	var font: SystemFont = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"])
	# 启动时预载并缓存；运行时加载允许缺失资源报错后仍回退系统字体。
	ui_main_font = _load_font_or_fallback(FONT_UI_MAIN_PATH, font)
	dialogue_important_font = _load_font_or_fallback(FONT_DIALOGUE_IMPORTANT_PATH, font)
	ui_theme.default_font = ui_main_font
	ui_theme.default_font_size = 24
	ui_theme.set_color("font_color", "Label", Color("322820"))
	ui_theme.set_color("font_color", "Button", Color("f5e6c7"))
	ui_theme.set_color("font_hover_color", "Button", Color("ffffff"))
	ui_theme.set_color("font_focus_color", "Button", Color("ffffff"))
	ui_theme.set_color("font_disabled_color", "Button", Color("82776b"))
	ui_theme.set_color("font_color", "RichTextLabel", Color("322820"))
	# Node2D 会隔断 Control 主题继承，因此也覆盖内置默认主题的字体项。
	var default_theme: Theme = ThemeDB.get_default_theme()
	default_theme.default_font = ui_main_font
	for theme_type: String in default_theme.get_font_type_list():
		for font_name: String in default_theme.get_font_list(theme_type):
			default_theme.set_font(font_name, theme_type, ui_main_font)
	get_tree().root.theme = ui_theme


func _load_font_or_fallback(font_path: String, fallback_font: SystemFont) -> Font:
	if not ResourceLoader.exists(font_path, "FontFile"):
		push_error("字体资源缺失，已回退系统字体：" + font_path)
		return fallback_font
	var loaded_font: Font = load(font_path) as Font
	if loaded_font == null:
		push_error("字体资源加载失败，已回退系统字体：" + font_path)
		return fallback_font
	var fallbacks: Array[Font] = [fallback_font]
	loaded_font.fallbacks = fallbacks
	return loaded_font


func get_dialogue_font(tier: String = "normal") -> Font:
	if tier == "important" and dialogue_important_font != null:
		return dialogue_important_font
	return ui_main_font


func skin_settings(section: String = "") -> Dictionary:
	var settings: Dictionary = GameConfig.get_section("ui_skin_v2")
	return settings if section.is_empty() else settings.get(section, {})


func ui_skin_enabled() -> bool:
	return bool(skin_settings().get("enabled", false))


func ui_motion_enabled() -> bool:
	return ui_skin_enabled() and bool(skin_settings().get("motion_enabled", true))


func skin_path(key: String, legacy_path: String = "") -> String:
	if not ui_skin_enabled():
		return legacy_path
	var path: String = String(skin_settings("assets").get(key, ""))
	return path if not path.is_empty() and ResourceLoader.exists(path) else legacy_path


func has_skin_asset(key: String) -> bool:
	return ui_skin_enabled() and not skin_path(key).is_empty()


func skin_margins(key: String, legacy: Vector4) -> Vector4:
	var data: Array = skin_settings("nine_patch").get(key, [])
	return Vector4(float(data[0]),float(data[1]),float(data[2]),float(data[3])) if has_skin_asset(key) and data.size()==4 else legacy


func resolve_item_icon(item_id: String) -> String:
	var legacy: String = String(GameConfig.get_item_def(item_id).get("icon_path","res://assets/placeholders/items/item_cassette_flyer.png"))
	var formal: String = String(skin_settings("item_icons").get(item_id,""))
	return formal if ui_skin_enabled() and not formal.is_empty() and ResourceLoader.exists(formal) else legacy


func resolve_clue_illustration(clue_id: String) -> String:
	if not ui_skin_enabled():
		return ""
	var cfg: Dictionary = skin_settings("clue_illustrations")
	var category: String = String(ClueManager.clues_by_id.get(clue_id,{}).get("category",""))
	var key: String = String(cfg.get("by_id",{}).get(clue_id,cfg.get("by_category",{}).get(category,"")))
	var format: String = String(cfg.get("path_format",""))
	var path: String = format % key if not key.is_empty() and format.contains("%s") else ""
	return path if not path.is_empty() and ResourceLoader.exists(path) else ""


func make_skin_layer(parent: Node, key: String, legacy_path: String, bounds: Rect2, node_name: String) -> Control:
	var path: String = skin_path(key,legacy_path)
	if path.is_empty():
		return null
	var layer: Control
	if has_skin_asset(key) and skin_settings("nine_patch").has(key):
		layer = make_nine_patch(parent,path,bounds,skin_margins(key,Vector4.ZERO))
	else:
		layer = make_texture(parent,path,bounds)
	layer.name = node_name
	return layer


func make_pin(parent: Node, point: Vector2, node_name: String = "Pin") -> Control:
	var pin: Control = make_skin_layer(parent,"pin","",Rect2(point-Vector2(12,12),Vector2(24,24)),node_name)
	if pin == null:
		var panel: Panel = Panel.new()
		panel.name = node_name
		panel.position = point-Vector2(8,8)
		panel.size = Vector2(16,16)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color("8e2a25")
		style.border_color = Color("3a1210")
		style.set_border_width_all(2)
		style.set_corner_radius_all(12)
		style.shadow_color = Color(0.08,0.04,0.03,0.4)
		style.shadow_size = 3
		style.shadow_offset = Vector2(2,3)
		panel.add_theme_stylebox_override("panel",style)
		parent.add_child(panel)
		pin = panel
	return pin


func make_round_ring(parent: Node, bounds: Rect2, node_name: String) -> Panel:
	var panel: Panel = Panel.new()
	panel.name = node_name
	panel.position = bounds.position
	panel.size = bounds.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color.TRANSPARENT
	style.border_color = Color("762c29")
	style.set_border_width_all(3)
	style.set_corner_radius_all(int(minf(bounds.size.x,bounds.size.y)*0.5))
	panel.add_theme_stylebox_override("panel",style)
	parent.add_child(panel)
	return panel


func bind_main(controller: Node) -> void:
	main = controller
	var overlay_root: Control = main.get_node("UILayer/OverlayStack") as Control
	overlay_root.theme = ui_theme
	if not gm_pending_jump.is_empty():
		call_deferred("_apply_pending_gm_jump")


func is_gm_open() -> bool:
	return is_instance_valid(gm_overlay) and not gm_overlay.is_queued_for_deletion() and gm_overlay.visible


func has_modal() -> bool:
	return not overlay_stack.is_empty() or is_gm_open()


func change_world_scene(scene_id: String, spawn_point: String = "default") -> void:
	if main != null:
		var fade: ColorRect = main.get_node("TransitionLayer/FadeRect") as ColorRect
		var out_tween: Tween = create_tween()
		out_tween.tween_property(fade, "color:a", 1.0, 0.16)
		await out_tween.finished
		main.call("change_world_scene", scene_id, spawn_point)
		var in_tween: Tween = create_tween()
		in_tween.tween_property(fade, "color:a", 0.0, 0.24)


func open_diary(tab: String = "task") -> void:
	var page: Control = _open_scene("NotebookHub")
	if page != null:
		page.call("select_tab", tab)


func open_deduction_board() -> void:
	if not overlay_stack.is_empty() and overlay_stack.back().has_method("select_tab"):
		overlay_stack.back().call("select_tab", "deduction")


func open_item_inspect(item_id: String) -> void:
	var page: Control = _open_scene("ItemInspectOverlay")
	if page != null:
		page.call("display_item", item_id)


func show_dialogue_overlay(speaker_id: String, speaker_name: String, on_confirm_payload: Dictionary = {}) -> void:
	var page: Control = _open_scene("DialogueOverlay")
	if page != null:
		page.call("display_dialogue", speaker_id, speaker_name, on_confirm_payload)


func show_opening_cutscene(payload: Dictionary = {}) -> Control:
	close_all()
	var page: Control = _open_scene("OpeningCutsceneOverlay")
	if page != null and not payload.is_empty() and page.has_method("configure_opening_cutscene"):
		page.call("configure_opening_cutscene", payload)
	if page != null and bool(payload.get("skip_to_handoff", false)) and page.has_method("skip_to_handoff"):
		page.call("skip_to_handoff")
	return page


func show_opening_dialogue_turn(turn_data: Dictionary, turn_index: int) -> Control:
	var speaker_id: String = String(turn_data.get("speaker_id", turn_data.get("npc_id", "zhengxiuxiu")))
	var npc: Dictionary = NpcManager.npcs_by_id.get(speaker_id, {})
	var speaker_name: String = String(turn_data.get("speaker_name", turn_data.get("name", npc.get("name", ""))))
	var page: Control = _open_scene("DialogueOverlay")
	if page == null:
		return null
	page.call("display_dialogue", speaker_id, speaker_name, {"kind": "opening_cutscene", "turn_index": turn_index})
	var portrait_rect: TextureRect = page.get("portrait") as TextureRect
	if portrait_rect != null:
		var preferred_portrait: String = String(turn_data.get("portrait", ""))
		var fallback_portrait: String = String(turn_data.get("fallback_portrait", npc.get("portrait_path", "")))
		var resolved_portrait: String = preferred_portrait if (not preferred_portrait.is_empty() and ResourceLoader.exists(preferred_portrait)) else fallback_portrait
		if not resolved_portrait.is_empty() and ResourceLoader.exists(resolved_portrait):
			portrait_rect.texture = load(resolved_portrait) as Texture2D
	if GameConfig.is_demo_dialogue_enabled():
		var turn_pages: Array[String] = []
		for raw_line: Variant in turn_data.get("pages", []):
			var line_str: String = String(raw_line).strip_edges()
			if not line_str.is_empty():
				turn_pages.append(line_str)
		if not turn_pages.is_empty():
			page.set("pages", turn_pages)
			page.set("page_index", 0)
			page.call("_render_current_page")
	else:
		var fixed: String = String(GameConfig.config_data.get("dialogue_hard_constraint", {}).get("fixed_body_text", "无"))
		var fixed_pages: Array[String] = [fixed]
		page.set("pages", fixed_pages)
		page.set("page_index", 0)
		page.call("_render_current_page")
	return page


func confirm_dialogue(context: Dictionary) -> void:
	close_top()
	match String(context.get("kind", "")):
		"opening_cutscene":
			dialogue_finished.emit(context)
			if not overlay_stack.is_empty() and overlay_stack.back().has_method("on_opening_dialogue_turn_confirmed"):
				overlay_stack.back().call("on_opening_dialogue_turn_confirmed", int(context.get("turn_index", 0)))
			return
		"task":
			if TaskManager.complete_task(String(context.get("id", ""))).is_empty():
				toast("任务窗口已变化，请重新选择")
		"event":
			if not TaskManager.complete_event(String(context.get("id", ""))):
				toast("当前事件已结束或交谈次数已满")
		_:
			if TaskManager.has_method("resolve_action"):
				var result: Dictionary = TaskManager.call("resolve_action", context)
				toast(String(result.get("message", "")))
				if bool(result.get("settlement", false)):
					show_settlement()
	dialogue_finished.emit(context)


func _open_scene(scene_name: String) -> Control:
	var path: String = "res://scenes/ui/" + scene_name + ".tscn"
	if main == null or not ResourceLoader.exists(path):
		return null
	var scene: PackedScene = load(path) as PackedScene
	var page: Control = scene.instantiate() as Control
	push_overlay(page)
	return page


func push_overlay(page: Control) -> void:
	if not overlay_stack.is_empty() and overlay_stack.back().name != "OpeningCutsceneOverlay":
		overlay_stack.back().hide()
	page.theme = ui_theme
	page.add_to_group("modal_overlay")
	overlay_stack.append(page)
	modal_state_changed.emit(true)
	main.get_node("UILayer/OverlayStack").add_child(page)
	if ui_motion_enabled() and not page.has_method("is_mandatory") and not page.has_method("set_timeline_time"):
		page.modulate.a = 0.0
		var fade: Tween = create_tween().bind_node(page)
		fade.tween_property(page,"modulate:a",1.0,float(skin_settings("motion").get("overlay_fade_sec",0.14)))


func close_top() -> void:
	if overlay_stack.is_empty():
		return
	var page: Control = overlay_stack.pop_back()
	var closed_name: String = String(page.name)
	if page.name == "FlowerbedCloseup" and main != null:
		main.get("current_world").call("set_flowerbed_closeup", false)
	page.hide()
	# Release the name before deferred deletion, but retain the public overlay_closed payload.
	page.name = "_closing_" + closed_name
	page.queue_free()
	overlay_closed.emit(closed_name)
	if not overlay_stack.is_empty():
		overlay_stack.back().show()
	modal_state_changed.emit(has_modal())


func close_all() -> void:
	while not overlay_stack.is_empty():
		close_top()


func _is_gm_toggle_key(event: InputEventKey) -> bool:
	if event.keycode in [KEY_F1, KEY_QUOTELEFT, KEY_ASCIITILDE] or event.physical_keycode in [KEY_F1, KEY_QUOTELEFT, KEY_ASCIITILDE]:
		return true
	if event.unicode in [96, 126]:
		var focus_owner: Control = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
		if not (focus_owner is LineEdit or focus_owner is TextEdit):
			return true
	return false


func _input(event: InputEvent) -> void:
	if not GameConfig.is_gm_enabled():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if _is_gm_toggle_key(event as InputEventKey):
			toggle_gm_panel()
			get_viewport().set_input_as_handled()
			return
		if is_gm_open() and (event.is_action_pressed("ui_cancel") or event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE):
			close_gm_panel()
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	var escape: bool = event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE)
	if not escape:
		return
	if is_gm_open():
		close_gm_panel()
		get_viewport().set_input_as_handled()
		return
	if has_modal():
		if overlay_stack.back().has_method("confirm"):
			return
		if overlay_stack.back().has_method("is_mandatory"):
			return
		close_top()
		get_viewport().set_input_as_handled()
	elif can_open_system_settings():
		open_system_settings()
		get_viewport().set_input_as_handled()


func can_open_system_settings() -> bool:
	if not is_instance_valid(main) or not main.is_inside_tree() or has_modal():
		return false
	var world: Node = main.get("current_world") as Node
	if not is_instance_valid(world) or TaskManager.has_pending_forced_event() or TimeSystem.settlement_reached:
		return false
	var fade: ColorRect = main.get_node_or_null("TransitionLayer/FadeRect") as ColorRect
	return fade != null and fade.color.a <= 0.05


func open_system_settings(subtab: String = "audio") -> Control:
	if not can_open_system_settings():
		return null
	var page: Control = _open_scene("SystemSettingsOverlay")
	if page != null:
		page.call("select_subtab", subtab)
	return page


func return_to_start_screen() -> void:
	close_gm_panel()
	close_all()
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.change_scene_to_file("res://scenes/main/StartupScreen.tscn")


func _ensure_gm_layer() -> void:
	if is_instance_valid(gm_layer):
		return
	gm_layer = CanvasLayer.new()
	gm_layer.name = "GmLayer"
	gm_layer.layer = 110
	add_child(gm_layer)


func _ensure_gm_forced_default() -> void:
	if _gm_forced_override_touched:
		return
	_gm_forced_override_touched = true
	gm_suppress_forced_events = bool(GameConfig.get_gm_config().get("default_suppress_forced_events", true))


func set_gm_suppress_forced_events(enabled: bool) -> void:
	_gm_forced_override_touched = true
	gm_suppress_forced_events = enabled


func is_gm_demo_lock_active() -> bool:
	var guard: Node = get_node_or_null("/root/DemoDayOneGuard")
	if guard == null:
		return false
	return bool(guard.call("is_day_one_lock_active"))


func set_gm_demo_lock_bypassed(bypassed: bool) -> void:
	var guard: Node = get_node_or_null("/root/DemoDayOneGuard")
	if guard == null:
		return
	if bypassed:
		guard.call("set_lock_override", false)
	else:
		guard.call("clear_lock_override")


func open_gm_panel() -> Control:
	if not GameConfig.is_gm_enabled():
		return null
	if is_gm_open():
		return gm_overlay
	_ensure_gm_forced_default()
	_ensure_gm_layer()
	var path: String = "res://scenes/ui/GmSceneJumpOverlay.tscn"
	if not ResourceLoader.exists(path):
		push_error("GM 面板场景缺失：" + path)
		return null
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		push_error("GM 面板场景加载失败：" + path)
		return null
	var candidate: Control = scene.instantiate() as Control
	if candidate == null or candidate.get_script() == null:
		if candidate != null:
			candidate.free()
		push_error("GM 面板脚本实例化失败：" + path)
		return null
	gm_overlay = candidate
	gm_overlay.theme = ui_theme
	gm_overlay.add_to_group("modal_overlay")
	gm_layer.add_child(gm_overlay)
	modal_state_changed.emit(has_modal())
	return gm_overlay


func close_gm_panel() -> void:
	if not is_instance_valid(gm_overlay):
		gm_overlay = null
		return
	var page: Control = gm_overlay
	gm_overlay = null
	page.hide()
	if page.get_parent() != null:
		page.get_parent().remove_child(page)
	page.queue_free()
	modal_state_changed.emit(has_modal())


func toggle_gm_panel() -> void:
	if is_gm_open():
		close_gm_panel()
	else:
		open_gm_panel()


func gm_set_time(target_day: int, target_slot: int) -> void:
	_ensure_gm_forced_default()
	var day: int = clampi(target_day, 1, 10)
	var slot: int = clampi(target_slot, 1, 7)
	if day > 1:
		set_gm_demo_lock_bypassed(true)
	TimeSystem.settlement_reached = false
	LoopSaveManager.set_flag("demo_death_settled", false)
	LoopSaveManager.set_flag("murdered", false)
	if day < 5:
		LoopSaveManager.set_flag("doudou_sick", false)
		LoopSaveManager.set_flag("night_xuya_steal_flower_1", false)
	if day < 7:
		LoopSaveManager.set_flag("monitor_broken", false)
	if day < 8:
		LoopSaveManager.set_flag("zhang_discharge_if_visited_3_days", false)
		LoopSaveManager.set_flag("night_earring_found", false)
		LoopSaveManager.set_flag("zhang_repaired_monitor", false)
		LoopSaveManager.set_flag("zhang_discharged", false)
	if day < 9:
		LoopSaveManager.set_flag("xuya_grounded", false)
		LoopSaveManager.set_flag("lin_missing_evening", false)
	if day < 10:
		LoopSaveManager.set_flag("tram_unsealed", false)
		LoopSaveManager.set_flag("gu_home_requires_prior_help", false)
	var prev_day: int = TimeSystem.current_day
	TimeSystem.current_day = day
	TimeSystem.current_slot = slot
	TimeSystem.meal_taken_today = false
	TimeSystem.play_talks_used_in_slot = 0
	TimeSystem.call("_store")
	if day != prev_day:
		TimeSystem.day_changed.emit(day)
	TimeSystem.time_slot_changed.emit(day, slot, TimeSystem.is_night_slot())


func gm_resolve_scene_spawn(scene_id: String) -> String:
	for entry: Variant in GameConfig.get_gm_config().get("scenes", []):
		if entry is Dictionary and String((entry as Dictionary).get("id", "")) == scene_id:
			return String((entry as Dictionary).get("spawn", "default"))
	return "default"


func gm_jump_to_scene(scene_id: String, spawn_point: String = "", day: int = -1, slot: int = -1, post_action: String = "") -> void:
	_ensure_gm_forced_default()
	close_gm_panel()
	var world_map: Dictionary = GameConfig.config_data.get("world_scenes", {})
	var target_scene: String = scene_id if world_map.has(scene_id) else "S0"
	var resolved_spawn: String = spawn_point if not spawn_point.is_empty() else gm_resolve_scene_spawn(target_scene)
	if day >= 1 and slot >= 1:
		gm_set_time(day, slot)
	else:
		TimeSystem.settlement_reached = false
		LoopSaveManager.set_flag("demo_death_settled", false)
		LoopSaveManager.set_flag("murdered", false)
		TimeSystem.call("_store")
	LoopSaveManager.set_flag("opening_cutscene_played", post_action != "opening_cutscene")
	LoopSaveManager.set_flag("pending_opening_cutscene", post_action == "opening_cutscene")
	LoopSaveManager.set_flag("current_scene", target_scene)
	if is_instance_valid(main) and main.is_inside_tree():
		var hud: Control = main.get_node_or_null("UILayer/MainHUD") as Control
		if hud != null:
			hud.modulate.a = 1.0
			hud.show()
		var fade: ColorRect = main.get_node_or_null("TransitionLayer/FadeRect") as ColorRect
		if fade != null:
			fade.color.a = 0.0
		main.set("pending_forced_id", "")
		for existing_page: Control in overlay_stack:
			if is_instance_valid(existing_page):
				if "_finished" in existing_page:
					existing_page.set("_finished", true)
				if "_handed_off" in existing_page:
					existing_page.set("_handed_off", true)
				existing_page.set_process(false)
				existing_page.set_physics_process(false)
				existing_page.set_process_input(false)
				existing_page.set_process_unhandled_input(false)
		close_all()
		if hud != null:
			hud.modulate.a = 1.0
			hud.show()
		main.call("change_world_scene", target_scene, resolved_spawn)
		if post_action.is_empty():
			if main.has_method("show_location_stamp_now"):
				main.call("show_location_stamp_now", target_scene)
			var world: Node = main.get("current_world") as Node
			if is_instance_valid(world) and world.has_method("play_entry_push"):
				world.call("play_entry_push")
		else:
			_run_gm_post_action(post_action)
	else:
		gm_pending_jump = {
			"scene_id": target_scene,
			"spawn_point": resolved_spawn,
			"post_action": post_action,
		}
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.change_scene_to_file("res://scenes/main/Main.tscn")


func _apply_pending_gm_jump() -> void:
	if gm_pending_jump.is_empty() or not is_instance_valid(main):
		return
	var pending: Dictionary = gm_pending_jump.duplicate(true)
	gm_pending_jump.clear()
	var target_scene: String = String(pending.get("scene_id", "S0"))
	var resolved_spawn: String = String(pending.get("spawn_point", "default"))
	var post_action: String = String(pending.get("post_action", ""))
	var world: Node = main.get("current_world") as Node
	if is_instance_valid(world) and world.has_method("apply_spawn_point"):
		world.call("apply_spawn_point", resolved_spawn)
	if post_action.is_empty():
		if main.has_method("show_location_stamp_now"):
			main.call("show_location_stamp_now", target_scene)
		if is_instance_valid(world) and world.has_method("play_entry_push"):
			world.call("play_entry_push")
	else:
		_run_gm_post_action(post_action)


func _run_gm_post_action(post_action: String) -> void:
	match post_action:
		"flowerbed_closeup":
			show_flowerbed_closeup(true)
		"opening_cutscene":
			if overlay_stack.is_empty() or overlay_stack.back().name != "OpeningCutsceneOverlay":
				show_opening_cutscene()
		"death_demo":
			show_death_ending({"variant": "DEMO_DEATH_6_TASKS"})
		"death_d10":
			show_death_ending({"variant": "LOOP_SLEEP_UNSOLVED"})
		"death_murdered", "suspicion_chase":
			if is_instance_valid(main) and main.has_method("trigger_suspicion_maxed_cutscene"):
				main.call("trigger_suspicion_maxed_cutscene")
			else:
				show_suspicion_maxed_warning({"mark_murdered": true})
		"suspicion_archive":
			show_suspicion_chase_cutscene({"mark_murdered": true, "skip_to_handoff": true})
		"accusation":
			gm_unlock_all_intel()
			show_accusation_menu()
		"victory":
			gm_grant_victory_conditions()
			show_settlement()
		"diary_task":
			open_diary("task")
		"diary_clue":
			open_diary("clue")
		"diary_deduction":
			open_diary("deduction")
		"diary_npc":
			open_diary("npc")


func gm_move_player_in_world(align: String) -> bool:
	if not is_instance_valid(main):
		return false
	var world: Node = main.get("current_world") as Node
	if not is_instance_valid(world) or not world.has_method("move_player_to_x"):
		return false
	var player_node: Node = world.get("player") as Node
	if not is_instance_valid(player_node):
		return false
	var bounds: Rect2 = player_node.get("walking_bounds")
	var target_x: float = bounds.get_center().x
	if align == "left":
		target_x = bounds.position.x + 80.0
	elif align == "right":
		target_x = bounds.end.x - 80.0
	world.call("move_player_to_x", target_x)
	return true


func gm_unlock_all_intel() -> void:
	for clue_id: String in ClueManager.clues_by_id:
		ClueManager.unlock_clue(clue_id)
	for npc_id: String in NpcManager.npcs_by_id:
		NpcManager.mark_npc_met(npc_id)


func gm_grant_victory_conditions() -> void:
	for clue_id: String in GameConfig.get_section("ending_rules").get("core_clues", []):
		ClueManager.unlock_clue(clue_id)
	LoopSaveManager.run_data["has_bought_tape"] = true
	LoopSaveManager.grant_item("item_cassette_player")
	var culprits: Array[String] = []
	for culprit_id: Variant in GameConfig.get_section("ending_rules").get("culprit_ids", []):
		culprits.append(String(culprit_id))
	LoopSaveManager.run_data["accused_culprit_ids"] = culprits
	LoopSaveManager.set_flag("demo_death_settled", false)
	LoopSaveManager.set_flag("murdered", false)


func quit_game() -> void:
	quit_requested.emit()
	if quit_interceptor.is_valid():
		quit_interceptor.call()
		return
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.quit()


func show_flowerbed_closeup(active: bool) -> void:
	if main != null:
		main.get("current_world").call("set_flowerbed_closeup", active)
	if active:
		var page: Control = Control.new()
		page.name = "FlowerbedCloseup"
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		push_overlay(page)
		make_button(page, "返回街景", Rect2(36, 36, 240, 78), func() -> void: show_flowerbed_closeup(false))
		dark_label(make_label(page, "花坛 · 放大检查", Rect2(670, 60, 580, 60), 34, Color("f5e6c7")))
		var status: String = "花坛完好" if TimeSystem.current_day < 4 else ("暴雨冲刷后的泥土" if TimeSystem.current_day >= 7 else "花坛一角已损坏")
		dark_label(make_label(page, status, Rect2(720, 820, 500, 60), 30, Color("f5e6c7")))
	else:
		close_top()


func show_monitor_replay_modal() -> void:
	show_choices("监控回放", ["查看回放 · %.2f 元" % GameConfig.get_monitor_replay_cost()], [func() -> void: _show_action_dialogue({"kind": "monitor", "npc_id": "heyigang"})])


func _shopkeeper_dialogue_context(extra: Dictionary) -> Dictionary:
	var shop: Dictionary = GameConfig.get_section("secondhand_shop")
	var assets: Dictionary = shop.get("assets", {})
	var bust: String = String(assets.get("shopkeeper_bust", ""))
	if bust.is_empty() or not ResourceLoader.exists(bust, "Texture2D"):
		bust = String(assets.get("fallback_bust", ""))
	var context: Dictionary = extra.duplicate(true)
	context.merge({
		"npc_id": String(shop.get("shopkeeper_id", "shopkeeper_risheng")),
		"speaker_name": String(shop.get("shopkeeper_name", "日升老板")),
		"portrait_override": bust,
	}, true)
	return context


func show_secondhand_shop_modal() -> void:
	var shop: Dictionary = GameConfig.get_section("secondhand_shop")
	var has_player: bool = "item_cassette_player" in LoopSaveManager.get_inventory() or bool(LoopSaveManager.run_data.get("has_bought_tape", false))
	var titles: Array[String] = ["已购得磁带播放器" if has_player else "购买磁带播放器 · %.2f 元" % GameConfig.get_tape_target_price()]
	var actions: Array[Callable] = []
	if has_player:
		actions.append(toast.bind("本轮已购得磁带播放器"))
	else:
		actions.append(_show_action_dialogue.bind(_shopkeeper_dialogue_context({"kind": "buy_tape"})))
	titles.append("与%s闲聊旧货（不耗格）" % String(shop.get("shopkeeper_name", "日升老板")))
	actions.append(_show_action_dialogue.bind(_shopkeeper_dialogue_context({"kind": "shop_inspect", "target": "chat"})))
	if TimeSystem.current_day >= 10 or has_player:
		titles.append_array(["指认真凶", "结局判定"])
		actions.append_array([show_accusation_menu, show_settlement])
	show_choices("%s · 磁带播放器 %.2f 元" % [String(shop.get("shop_name", "日升二手商店")), GameConfig.get_tape_target_price()], titles, actions)


func show_settlement(restore_stamped: bool = false) -> void:
	close_all()
	var page: Control = _open_scene("LoopEndOverlay")
	if restore_stamped and page != null and page.has_method("skip_to_stamped"):
		page.call("skip_to_stamped")


func show_death_ending(payload: Dictionary = {}) -> Control:
	close_all()
	var page: Control = _open_scene("LoopEndOverlay")
	if page != null and page.has_method("configure_death_ending"):
		page.call("configure_death_ending", payload)
	return page


func show_suspicion_maxed_warning(payload: Dictionary = {}) -> Control:
	if bool(payload.get("skip_warning", false)) or bool(payload.get("skip_to_handoff", false)):
		return show_suspicion_chase_cutscene(payload)
	if is_instance_valid(main):
		if main.has_method("hide_location_stamp_now"):
			main.call("hide_location_stamp_now")
		else:
			var stamp: Control = main.get_node_or_null("TransitionLayer/LocationStamp") as Control
			if stamp != null:
				stamp.hide()
			var fade: ColorRect = main.get_node_or_null("TransitionLayer/FadeRect") as ColorRect
			if fade != null:
				fade.color.a = 0.0
	close_all()
	if is_instance_valid(main):
		var hud: Control = main.get_node_or_null("UILayer/MainHUD") as Control
		if hud != null:
			hud.modulate.a = 1.0
			hud.show()
	var page: Control = _open_scene("SuspicionAlertOverlay")
	if page != null and page.has_method("configure_suspicion_warning"):
		page.call("configure_suspicion_warning", payload)
	suspicion_warning_started.emit()
	return page


func show_suspicion_chase_cutscene(payload: Dictionary = {}) -> Control:
	close_all()
	var page: Control = _open_scene("SuspicionChaseOverlay")
	if page != null and page.has_method("configure_suspicion_chase"):
		page.call("configure_suspicion_chase", payload)
	suspicion_chase_started.emit()
	if page != null and bool(payload.get("skip_to_handoff", false)) and page.has_method("skip_to_archive_drop"):
		page.call("skip_to_archive_drop")
		return overlay_stack.back() if not overlay_stack.is_empty() else null
	return page


func show_demo_death_sequence(skip_transition: bool = false) -> Control:
	return show_death_ending({
		"variant": "DEMO_DEATH_6_TASKS",
		"skip_to_stamped": skip_transition,
	})


func handle_world_action(context: Dictionary) -> void:
	if has_modal():
		return
	match String(context.get("kind", "")):
		"task", "event", "play_talk", "inquiry":
			_show_action_dialogue(context)
		"flowerbed":
			show_flowerbed_closeup(true)
		"monitor":
			show_monitor_replay_modal()
		"shop":
			show_secondhand_shop_modal()
		"shop_inspect":
			_show_action_dialogue(_shopkeeper_dialogue_context(context))
		"location":
			show_location_menu(String(context.get("scene_id", "S0")))
		"stairwell_menu":
			show_stairwell_floor_menu(String(context.get("building", "A")))
		"enter_household":
			var target_npc: String = String(context.get("npc_id", ""))
			var entry: Dictionary = NpcManager.can_enter_home(target_npc)
			if not bool(entry.get("allowed", false)):
				toast(String(entry.get("reject_reason", "")))
			else:
				change_world_scene(String(context.get("scene_id", "")), String(context.get("spawn_point", "default")))
		"household_room":
			show_household_menu(String(context.get("npc_id", "")))
		"visit":
			var entry: Dictionary = NpcManager.can_enter_home(String(context.get("npc_id", "")))
			if not bool(entry.get("allowed", false)):
				toast(String(entry.get("reject_reason", "")))
			else:
				show_household_menu(String(context.get("npc_id", "")))
		"tram":
			if TimeSystem.current_day < 10:
				toast("施工 / 安全封条，过不去")
			else:
				show_choices("电车道口 · 现场询问", ["询问李警官", "询问电车司机", "指认真凶"], [_show_action_dialogue.bind({"kind": "inquiry", "npc_id": "li_jingguan"}), _show_action_dialogue.bind({"kind": "inquiry", "npc_id": "tram_driver"}), show_accusation_menu])
		"meal", "sleep":
			_show_action_dialogue(context)


func show_household_menu(npc_id: String) -> void:
	var npc: Dictionary = NpcManager.npcs_by_id.get(npc_id, {})
	var household: String = String(npc.get("household_id", ""))
	var titles: Array[String] = []
	var actions: Array[Callable] = []
	for task_id: String in TaskManager.accepted_task_ids:
		var task: Dictionary = TaskManager.tasks_c_by_id[task_id]
		if NpcManager.npcs_by_id.get(String(task["npc_id"]), {}).get("household_id", "") == household and TaskManager.can_complete_task(task_id):
			titles.append(String(task["title"]))
			actions.append(_show_action_dialogue.bind({"kind": "task", "id": task_id}))
	for event: Dictionary in TaskManager.get_available_events():
		if NpcManager.npcs_by_id.get(String(event["speaker_id"]), {}).get("household_id", "") == household:
			titles.append(String(event["title"]))
			actions.append(_show_action_dialogue.bind({"kind": "event", "id": event["id"]}))
	for resident: Dictionary in NpcManager.get_npcs_by_household(household):
		titles.append("拜访 · " + String(resident["name"]) + " / 1 格")
		actions.append(_show_action_dialogue.bind({"kind": "visit", "npc_id": resident["id"]}))
	show_choices(String(npc.get("name", "")) + "家", titles, actions)


func get_stairwell_floors(building: String) -> Array[Dictionary]:
	if building == "B":
		return [
			{"floor": "1楼", "label": "小雅家（许雅家）", "enterable": true, "scene_id": "S4", "npc_id": "xuya"},
			{"floor": "3楼", "label": "周青青家（与陈小雯对门）", "enterable": false, "scene_id": "", "npc_id": "zhou_qingqing"},
			{"floor": "3楼", "label": "陈小雯家（与周青青对门）", "enterable": false, "scene_id": "", "npc_id": "chen_xiaowen"},
			{"floor": "4楼", "label": "蔡阿姨家", "enterable": false, "scene_id": "", "npc_id": "cai_ayi"},
			{"floor": "6楼", "label": "张师傅修理铺（住 6 楼）", "enterable": true, "scene_id": "S12", "npc_id": "zhang_shifu"},
		]
	return [
		{"floor": "2楼", "label": "赵大壮家", "enterable": false, "scene_id": "", "npc_id": "zhao_dazhuang"},
		{"floor": "3楼", "label": "小琳家（顾琳家）", "enterable": true, "scene_id": "S5", "npc_id": "gulin"},
		{"floor": "4楼", "label": "豆豆家", "enterable": false, "scene_id": "", "npc_id": "doudou"},
		{"floor": "6楼", "label": "居委会老吴家", "enterable": false, "scene_id": "", "npc_id": "lao_wu"},
	]


func show_stairwell_floor_menu(building: String) -> void:
	var page: Control = Control.new()
	page.name = "StairwellFloorMenu"
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	push_overlay(page)
	make_backdrop(page)
	_make_choice_panel(page, "%s栋单元楼 · 楼层住户选择" % building)
	var scroll: ScrollContainer = ScrollContainer.new()
	apply_retro_scrollbar_theme(scroll)
	scroll.position = Vector2(600, 295)
	scroll.size = Vector2(720, 520)
	page.add_child(scroll)
	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 14)
	scroll.add_child(list)
	for entry: Dictionary in get_stairwell_floors(building):
		var enterable: bool = bool(entry.get("enterable", false))
		var status_tag: String = "可进入室内 →" if enterable else "暂无室内场景 · 不可跳转"
		var button_text: String = "%s · %s  [%s]" % [String(entry["floor"]), String(entry["label"]), status_tag]
		var npc_id: String = String(entry.get("npc_id", ""))
		var target_scene_id: String = String(entry.get("scene_id", ""))
		var button: Button = make_button(list, button_text, Rect2(0, 0, 700, 74), func() -> void:
			if not enterable:
				return
			var access: Dictionary = NpcManager.can_enter_home(npc_id)
			close_top()
			if not bool(access.get("allowed", false)):
				toast(String(access.get("reject_reason", "")))
				return
			change_world_scene(target_scene_id, "default")
		, skin_path("choice_strip", "res://assets/ui/retro_pack/btn_metal_plate.png"))
		button.name = "FloorBtn_%s_%s" % [building, String(entry["floor"])]
		_choice_hover(button)
		button.custom_minimum_size = Vector2(700, 74)
		button.disabled = not enterable
		if not enterable:
			button.add_theme_color_override("font_disabled_color", Color("47382b"))
	make_button(page, "返回", Rect2(800, 840, 320, 84), close_top)


func show_accusation_menu() -> void:
	var page: Control = Control.new()
	page.name = "AccusationMenu"
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	push_overlay(page)
	make_backdrop(page)
	make_texture(page, "res://assets/visual_polish/ui/bg_diary_hub_clean.png", Rect2(0, 0, 1920, 1080))
	var banner := make_label(page, "指认真凶 · 可选择多人", Rect2(600,112,720,70),34)
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("d7bc8d")
	paper.set_corner_radius_all(8)
	banner.add_theme_stylebox_override("normal",paper)
	var roster := ScrollContainer.new()
	roster.name = "AccusationRoster"
	roster.position = Vector2(335,230)
	roster.size = Vector2(1270,540)
	roster.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(roster)
	apply_retro_scrollbar_theme(roster)
	var rows := Control.new()
	roster.add_child(rows)
	var selected: Array[String] = []
	selected.assign(LoopSaveManager.run_data.get("accused_culprit_ids", []))
	var count: Label = make_label(page,"已指认 %d 人" % selected.size(),Rect2(1260,176,300,44),24,Color("30291f"))
	count.name = "AccuseCountLabel"
	var index: int = 0
	for npc_id: String in NpcManager.npcs_by_id:
		if not NpcManager.is_npc_met(npc_id):
			continue
		var button: Button = make_button(rows, "    "+String(NpcManager.npcs_by_id[npc_id]["name"]), Rect2([0,290,680,970][index%4], (index / 4) * 140, 272, 88), func() -> void: pass, skin_path("choice_strip","res://assets/ui/retro_pack/btn_metal_plate.png"))
		rows.custom_minimum_size = Vector2(1242,button.position.y+88)
		var avatar: TextureRect = make_texture(button,String(NpcManager.npcs_by_id[npc_id]["avatar_path"]),Rect2(14,16,56,56),"AccuseAvatar")
		var mask: ShaderMaterial = ShaderMaterial.new()
		mask.shader = preload("res://shaders/avatar_circle_feather.gdshader")
		avatar.material = mask
		var ring: Panel = make_round_ring(button,Rect2(10,12,64,64),"SelectedCircle")
		ring.visible = npc_id in selected
		var glow: TextureRect = make_texture(button,String(NpcManager.npcs_by_id[npc_id]["avatar_path"]),Rect2(12,14,60,60),"SelectedGlow")
		glow.show_behind_parent = true
		var glow_material: ShaderMaterial = ShaderMaterial.new()
		glow_material.shader = preload("res://shaders/ice_blue_glow.gdshader")
		glow_material.set_shader_parameter("glow_intensity",1.0)
		glow.material = glow_material
		glow.visible = ring.visible
		button.toggle_mode = true
		button.button_pressed = npc_id in selected
		button.toggled.connect(func(pressed: bool) -> void:
			if pressed and npc_id not in selected:
				selected.append(npc_id)
			elif not pressed:
				selected.erase(npc_id)
			ring.visible = pressed
			glow.visible = pressed
			count.text = "已指认 %d 人" % selected.size()
		)
		index += 1
	make_button(page, "提交指认", Rect2(800, 840, 340, 90), func() -> void: LoopSaveManager.accuse(selected); close_top(); toast("指认已记录"))
	make_button(page, "返回", Rect2(350, 840, 300, 90), close_top)


func _show_action_dialogue(context: Dictionary) -> void:
	var npc_id: String = String(context.get("npc_id", ""))
	if context.get("kind", "") == "task":
		npc_id = String(TaskManager.tasks_c_by_id.get(String(context.get("id", "")), {}).get("npc_id", ""))
	elif context.get("kind", "") == "event":
		npc_id = String(TaskManager.events_by_id.get(String(context.get("id", "")), {}).get("speaker_id", ""))
	if npc_id.is_empty():
		npc_id = "zhengxiuxiu"
	var npc: Dictionary = NpcManager.npcs_by_id.get(npc_id, {})
	var speaker_name: String = String(context.get("speaker_name", ""))
	show_dialogue_overlay(npc_id, speaker_name if not speaker_name.is_empty() else String(npc.get("name", "")), context)


func show_location_menu(scene_id: String) -> void:
	_show_location_menu_for_scenes([scene_id], true, "当前时段没有可执行事项，可查阅任务本或进入下一时段")


func show_current_location_menu() -> void:
	var scene_map: Dictionary = GameConfig.config_data.get("world_scenes", {})
	var scene_id: String = String(LoopSaveManager.get_flag("current_scene", "S0"))
	var world_kind: String = ""
	if is_instance_valid(main):
		var world: Node = main.get("current_world") as Node
		if is_instance_valid(world):
			scene_id = String(world.get("scene_id"))
			world_kind = String(world.get("world_kind"))
	if world_kind.is_empty():
		world_kind = String(scene_map.get(scene_id, ""))
	var scene_ids: Array[String] = []
	for logical_id: String in scene_map:
		if not world_kind.is_empty() and String(scene_map[logical_id]) == world_kind:
			scene_ids.append(logical_id)
	if scene_ids.is_empty():
		scene_ids.append(scene_id)
	# HUD 汇总同一物理世界的任务和事件；地点热点仍保留原有服务与导航。
	_show_location_menu_for_scenes(scene_ids, false, "当前场景暂无可执行事项，请查看任务本或前往其他区域")


func _show_location_menu_for_scenes(scene_ids: Array[String], include_services: bool, empty_message: String) -> void:
	var titles: Array[String] = []
	var actions: Array[Callable] = []
	var seen_ids: Dictionary = {}
	for task_id: String in TaskManager.accepted_task_ids:
		var task: Dictionary = TaskManager.tasks_c_by_id[task_id]
		if task.get("scene_id", "") in scene_ids and TaskManager.can_complete_task(task_id) and not seen_ids.has("task:" + task_id):
			seen_ids["task:" + task_id] = true
			titles.append(String(task["title"]) + " · +%.2f 元" % float(task["reward_money"]))
			actions.append(_show_action_dialogue.bind({"kind": "task", "id": task_id}))
	for event: Dictionary in TaskManager.get_available_events():
		var event_id: String = String(event["id"])
		if event.get("scene_id", "") in scene_ids and not seen_ids.has("event:" + event_id):
			seen_ids["event:" + event_id] = true
			titles.append(String(event["title"]))
			actions.append(_show_action_dialogue.bind({"kind": "event", "id": event_id}))
	if include_services and "S7" in scene_ids:
		titles.append("前往医院探望张师傅")
		actions.append(_show_action_dialogue.bind({"kind": "hospital", "npc_id": "zhang_shifu"}))
		titles.append("前往日升二手商店")
		actions.append(change_world_scene.bind("S8", "from_street_a"))
		titles.append("前往轻轨道口")
		actions.append(change_world_scene.bind("S9", "from_building_a"))
	if include_services and TimeSystem.is_play_slot() and "S0" in scene_ids:
		for npc_id: String in GameConfig.config_data.get("play_npcs", []):
			titles.append("交谈 · " + String(NpcManager.npcs_by_id[npc_id]["name"]))
			actions.append(_show_action_dialogue.bind({"kind": "play_talk", "npc_id": npc_id}))
	if titles.is_empty():
		toast(empty_message)
		return
	show_choices("当前可执行事项", titles, actions)


func show_choices(title_text: String, titles: Array[String], actions: Array[Callable]) -> void:
	var page: Control = Control.new()
	page.name = "ActionMenu"
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	push_overlay(page)
	make_backdrop(page)
	_make_choice_panel(page, title_text)
	var scroll: ScrollContainer = ScrollContainer.new()
	apply_retro_scrollbar_theme(scroll)
	scroll.position = Vector2(610, 295)
	scroll.size = Vector2(710, 520)
	page.add_child(scroll)
	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 14)
	scroll.add_child(list)
	for index: int in range(titles.size()):
		var action: Callable = actions[index]
		var button: Button = make_button(list, titles[index], Rect2(0, 0, 680, 70), func() -> void:
			close_top()
			action.call()
		, skin_path("choice_strip", "res://assets/ui/retro_pack/btn_metal_plate.png"))
		button.custom_minimum_size = Vector2(680, 70)
		_choice_hover(button)
	make_button(page, "返回", Rect2(800, 840, 320, 84), close_top)


func toast(message: String, fallback_parent: Node = null) -> void:
	var host: Node = main.get_node("UILayer/OverlayStack") if is_instance_valid(main) else fallback_parent
	if message.is_empty() or not is_instance_valid(host):
		return
	if is_instance_valid(notice_banner):
		notice_banner.hide()
		notice_banner.name = "_closing_CluePromptBanner"
		notice_banner.queue_free()
	elif is_instance_valid(notice):
		notice.queue_free()
	notice_banner = Control.new()
	notice_banner.name = "CluePromptBanner"
	notice_banner.position = Vector2(360, 180)
	notice_banner.size = Vector2(1200, 94)
	notice_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(notice_banner)
	make_nine_patch(notice_banner, "res://assets/ui/retro_pack/banner_clue_prompt.png", Rect2(0, 0, 1200, 94), Vector4(31, 12, 10, 12), 2.0)
	notice = make_label(notice_banner, message, Rect2(95, 12, 1060, 70), 26, Color("322820"))
	var fading_banner: Control = notice_banner
	fading_banner.tree_exiting.connect(func() -> void:
		if notice_banner == fading_banner:
			notice_banner = null
			notice = null
	)
	if ui_motion_enabled():
		fading_banner.position.y = 152
		fading_banner.modulate.a = 0
		var entry: Tween = create_tween().bind_node(fading_banner).set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		entry.tween_property(fading_banner,"position:y",180.0,0.18)
		entry.tween_property(fading_banner,"modulate:a",1.0,0.18)
	# 横幅替换或场景退出时自动结束其 Tween，避免引用已释放节点。
	var tween: Tween = create_tween().bind_node(fading_banner)
	tween.tween_interval(2.8)
	tween.tween_property(fading_banner, "modulate:a", 0.0, 0.4)
	tween.tween_callback(fading_banner.queue_free)


func make_texture(parent: Node, path: String, bounds: Rect2, node_name: String = "") -> TextureRect:
	var node: TextureRect = TextureRect.new()
	if not node_name.is_empty():
		node.name = node_name
	node.texture = load(path) as Texture2D
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_SCALE
	node.position = bounds.position
	node.size = bounds.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


func make_label(parent: Node, value: String, bounds: Rect2, font_size: int = 24, color: Color = Color("322820")) -> Label:
	var node: Label = Label.new()
	node.text = value
	node.position = bounds.position
	node.size = bounds.size
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


func make_nine_patch(parent: Node, path: String, bounds: Rect2, margins: Vector4, pixel_scale: float = 1.0) -> NinePatchRect:
	var panel: NinePatchRect = NinePatchRect.new()
	panel.texture = load(path) as Texture2D
	panel.position = bounds.position
	panel.size = bounds.size / pixel_scale
	panel.scale = Vector2.ONE * pixel_scale
	panel.patch_margin_left = int(margins.x)
	panel.patch_margin_top = int(margins.y)
	panel.patch_margin_right = int(margins.z)
	panel.patch_margin_bottom = int(margins.w)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel


func make_button(parent: Node, value: String, bounds: Rect2, action: Callable, path: String = "res://assets/ui/retro_pack/btn_metal_plate.png") -> Button:
	if path == "res://assets/ui/retro_pack/btn_metal_plate.png":
		path = skin_path("metal_button",path)
	var node: Button = Button.new()
	node.text = value
	node.position = bounds.position
	node.size = bounds.size
	node.flat = true
	node.add_theme_font_size_override("font_size", 24)
	parent.add_child(node)
	var borders: Dictionary = {
		"res://assets/ui/retro_pack/btn_metal_plate.png": Vector4(13, 13, 13, 13),
		"res://assets/ui/retro_pack/bar_clue_strip.png": Vector4(29, 9, 10, 9),
		"res://assets/ui/retro_pack/tab_dual_left.png": Vector4(9, 9, 9, 8),
		"res://assets/ui/retro_pack/tab_dual_right.png": Vector4(9, 9, 9, 8),
	}
	for key: String in ["choice_strip","metal_button","bookmark_active","bookmark_idle"]:
		if has_skin_asset(key):
			borders[skin_path(key)] = skin_margins(key,Vector4(13,13,13,13))
	if borders.has(path):
		var margins: Vector4 = borders[path]
		var normal: StyleBoxTexture = StyleBoxTexture.new()
		normal.texture = load(path) as Texture2D
		normal.texture_margin_left = margins.x
		normal.texture_margin_top = margins.y
		normal.texture_margin_right = margins.z
		normal.texture_margin_bottom = margins.w
		normal.content_margin_left = margins.x
		normal.content_margin_right = margins.z
		node.flat = false
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			var style: StyleBoxTexture = normal.duplicate() as StyleBoxTexture
			if state == "hover":
				style.modulate_color = Color(1.12, 1.1, 1.02)
			elif state == "pressed":
				style.modulate_color = Color(0.8, 0.82, 0.74)
			elif state == "disabled":
				style.modulate_color = Color(0.84, 0.80, 0.74, 0.92)
			elif state == "focus":
				style.draw_center = false
				style.modulate_color = Color("a9dcdf")
			node.add_theme_stylebox_override(state, style)
		var text_color: Color = Color("f5e6c7") if path.ends_with("tab_dual_left.png") else Color("30291f")
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			node.add_theme_color_override(state, text_color)
	else:
		# 显式指定的旧纸卡/图标仍保留首个 TextureRect 子节点，兼容原面板 Shader。
		var background: TextureRect = make_texture(node, path, Rect2(Vector2.ZERO, bounds.size))
		background.show_behind_parent = true
		node.mouse_entered.connect(func() -> void: background.modulate = Color(1.18, 1.13, 1.05))
		node.mouse_exited.connect(func() -> void: background.modulate = Color.WHITE)
	node.pressed.connect(action)
	return node


func _make_choice_panel(page: Control, title_text: String) -> void:
	make_nine_patch(page,skin_path("popup_panel","res://assets/ui/retro_pack/panel_confirm_popup.png"),Rect2(460,90,1000,900),skin_margins("popup_panel",Vector4(12,20,12,18)),1.0 if has_skin_asset("popup_panel") else 2.5)
	var title: Label = make_label(page,title_text,Rect2(560,180,800,80),34,Color("30291f"))
	title.add_theme_font_override("font",get_dialogue_font("important"))
	var divider: ColorRect = ColorRect.new()
	divider.name = "ChoiceDivider"
	divider.position = Vector2(600,262)
	divider.size = Vector2(720,2)
	divider.color = Color("762c29")
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(divider)


func _choice_hover(button: Button) -> void:
	var origin: float = button.position.x
	button.mouse_entered.connect(func() -> void:
		if ui_motion_enabled():
			var t: Tween = create_tween().bind_node(button)
			t.tween_property(button,"position:x",origin+6,0.12)
	)
	button.mouse_exited.connect(func() -> void:
		if ui_motion_enabled():
			var t: Tween = create_tween().bind_node(button)
			t.tween_property(button,"position:x",origin,0.12)
	)


func make_backdrop(parent: Node) -> ColorRect:
	var node: ColorRect = ColorRect.new()
	node.name = "BlurDimBackdrop"
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load("res://shaders/gaussian_blur_darken.gdshader") as Shader
	node.material = material
	parent.add_child(node)
	return node

func dark_label(label: Label, opacity: float = 0.78) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.08, 0.06, 0.05, opacity)
	box.set_corner_radius_all(12)
	box.set_border_width_all(1)
	box.border_color = Color("846441")
	label.add_theme_stylebox_override("normal", box)
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_color_override("font_outline_color", Color("21160e"))

func apply_retro_scrollbar_theme(scroll: ScrollContainer) -> void:
	for bar: ScrollBar in [scroll.get_v_scroll_bar(),scroll.get_h_scroll_bar()]:
		for state: String in ["scroll","grabber","grabber_highlight","grabber_pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color(0.24,0.19,0.14,0.35) if state == "scroll" else (Color(0.62,0.49,0.32,0.85) if state == "grabber" else Color("c8a56a"))
			box.set_corner_radius_all(5)
			box.set_content_margin_all(5)
			bar.add_theme_stylebox_override(state,box)
