extends Node

signal scene_changed(scene_id: String)
signal dialogue_finished(context: Dictionary)
signal overlay_closed(overlay_name: String)

var main: Node
var overlay_stack: Array[Control] = []
var ui_theme: Theme
var notice: Label


func _ready() -> void:
	ui_theme = Theme.new()
	var font: SystemFont = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"])
	ui_theme.default_font = font
	ui_theme.default_font_size = 24
	ui_theme.set_color("font_color", "Label", Color("322820"))
	ui_theme.set_color("font_color", "Button", Color("f5e6c7"))
	ui_theme.set_color("font_hover_color", "Button", Color("ffffff"))
	ui_theme.set_color("font_focus_color", "Button", Color("ffffff"))
	ui_theme.set_color("font_disabled_color", "Button", Color("82776b"))
	ui_theme.set_color("font_color", "RichTextLabel", Color("322820"))


func bind_main(controller: Node) -> void:
	main = controller
	var overlay_root: Control = main.get_node("UILayer/OverlayStack") as Control
	overlay_root.theme = ui_theme


func has_modal() -> bool:
	return not overlay_stack.is_empty()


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


func confirm_dialogue(context: Dictionary) -> void:
	close_top()
	match String(context.get("kind", "")):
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
	if not overlay_stack.is_empty():
		overlay_stack.back().hide()
	page.theme = ui_theme
	page.add_to_group("modal_overlay")
	overlay_stack.append(page)
	main.get_node("UILayer/OverlayStack").add_child(page)


func close_top() -> void:
	if overlay_stack.is_empty():
		return
	var page: Control = overlay_stack.pop_back()
	if page.name == "FlowerbedCloseup" and main != null:
		main.get("current_world").call("set_flowerbed_closeup", false)
	page.hide()
	page.queue_free()
	overlay_closed.emit(String(page.name))
	if not overlay_stack.is_empty():
		overlay_stack.back().show()


func close_all() -> void:
	while not overlay_stack.is_empty():
		close_top()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and has_modal():
		if overlay_stack.back().has_method("confirm"):
			return
		if overlay_stack.back().has_method("is_mandatory"):
			return
		close_top()
		get_viewport().set_input_as_handled()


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
		make_label(page, "花坛 · 放大检查", Rect2(670, 60, 580, 60), 34, Color("f5e6c7"))
		var status: String = "花坛完好" if TimeSystem.current_day < 4 else ("暴雨冲刷后的泥土" if TimeSystem.current_day >= 7 else "花坛一角已损坏")
		make_label(page, status, Rect2(720, 820, 500, 60), 30, Color("f5e6c7"))
	else:
		close_top()


func show_monitor_replay_modal() -> void:
	show_choices("监控回放", ["查看回放 · %.2f 元" % GameConfig.get_monitor_replay_cost()], [func() -> void: _show_action_dialogue({"kind": "monitor", "npc_id": "heyigang"})])


func show_secondhand_shop_modal() -> void:
	show_choices("二手商店 · 磁带播放器 %.2f 元" % GameConfig.get_tape_target_price(), ["购买磁带播放器", "指认真凶", "结局判定"], [func() -> void: _show_action_dialogue({"kind": "buy_tape", "npc_id": "he_zhiyong"}), show_accusation_menu, func() -> void: show_settlement()])


func show_settlement() -> void:
	close_all()
	_open_scene("LoopEndOverlay")


func handle_world_action(context: Dictionary) -> void:
	if has_modal():
		return
	match String(context.get("kind", "")):
		"task", "event":
			_show_action_dialogue(context)
		"flowerbed":
			show_flowerbed_closeup(true)
		"monitor":
			show_monitor_replay_modal()
		"shop":
			show_secondhand_shop_modal()
		"location":
			show_location_menu(String(context.get("scene_id", "S0")))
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


func show_accusation_menu() -> void:
	var page: Control = Control.new()
	page.name = "AccusationMenu"
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	push_overlay(page)
	make_backdrop(page)
	make_texture(page, "res://assets/ui/boards/bg_diary_plain.png", Rect2(200, 80, 1520, 900))
	make_label(page, "指认真凶 · 可选择多人", Rect2(600, 160, 720, 70), 34)
	var selected: Array[String] = []
	selected.assign(LoopSaveManager.run_data.get("accused_culprit_ids", []))
	var index: int = 0
	for npc_id: String in NpcManager.npcs_by_id:
		if not NpcManager.is_npc_met(npc_id):
			continue
		var button: Button = make_button(page, String(NpcManager.npcs_by_id[npc_id]["name"]), Rect2(330 + (index % 4) * 330, 280 + (index / 4) * 90, 300, 72), func() -> void: pass)
		button.toggle_mode = true
		button.button_pressed = npc_id in selected
		button.toggled.connect(func(pressed: bool) -> void:
			if pressed and npc_id not in selected:
				selected.append(npc_id)
			elif not pressed:
				selected.erase(npc_id)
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
	show_dialogue_overlay(npc_id, String(npc.get("name", "")), context)


func show_location_menu(scene_id: String) -> void:
	var titles: Array[String] = []
	var actions: Array[Callable] = []
	for task_id: String in TaskManager.accepted_task_ids:
		var task: Dictionary = TaskManager.tasks_c_by_id[task_id]
		if task.get("scene_id", "") == scene_id and TaskManager.can_complete_task(task_id):
			titles.append(String(task["title"]) + " · +%.2f 元" % float(task["reward_money"]))
			actions.append(_show_action_dialogue.bind({"kind": "task", "id": task_id}))
	for event: Dictionary in TaskManager.get_available_events(scene_id):
		titles.append(String(event["title"]))
		actions.append(_show_action_dialogue.bind({"kind": "event", "id": event["id"]}))
	if scene_id == "S7":
		titles.append("前往医院探望张师傅")
		actions.append(_show_action_dialogue.bind({"kind": "hospital", "npc_id": "zhang_shifu"}))
		titles.append("前往二手商店 / 电车道口")
		actions.append(change_world_scene.bind("S8"))
	if TimeSystem.is_play_slot() and scene_id == "S0":
		for npc_id: String in GameConfig.config_data.get("play_npcs", []):
			titles.append("交谈 · " + String(NpcManager.npcs_by_id[npc_id]["name"]))
			actions.append(_show_action_dialogue.bind({"kind": "play_talk", "npc_id": npc_id}))
	if titles.is_empty():
		toast("当前时段没有可执行事项，可查阅任务本或进入下一时段")
		return
	show_choices("当前可执行事项", titles, actions)


func show_choices(title_text: String, titles: Array[String], actions: Array[Callable]) -> void:
	var page: Control = Control.new()
	page.name = "ActionMenu"
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	push_overlay(page)
	make_backdrop(page)
	make_texture(page, "res://assets/ui/boards/card_note_detail.png", Rect2(460, 90, 1000, 900))
	make_label(page, title_text, Rect2(600, 180, 720, 80), 32)
	var scroll: ScrollContainer = ScrollContainer.new()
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
		)
		button.custom_minimum_size = Vector2(680, 70)
	make_button(page, "返回", Rect2(800, 840, 320, 84), close_top)


func toast(message: String) -> void:
	if message.is_empty() or main == null:
		return
	if is_instance_valid(notice):
		notice.queue_free()
	notice = make_label(main.get_node("UILayer/OverlayStack"), message, Rect2(360, 180, 1200, 80), 26, Color("fff1cf"))
	notice.add_theme_color_override("font_shadow_color", Color.BLACK)
	notice.add_theme_constant_override("shadow_offset_x", 3)
	notice.add_theme_constant_override("shadow_offset_y", 3)
	var fading_notice: Label = notice
	var tween: Tween = create_tween()
	tween.tween_interval(2.8)
	tween.tween_property(fading_notice, "modulate:a", 0.0, 0.4)
	tween.tween_callback(fading_notice.queue_free)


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


func make_button(parent: Node, value: String, bounds: Rect2, action: Callable, path: String = "res://assets/ui/widgets/btn_banner.png") -> Button:
	var node: Button = Button.new()
	node.text = value
	node.position = bounds.position
	node.size = bounds.size
	node.flat = true
	node.add_theme_font_size_override("font_size", 24)
	parent.add_child(node)
	var background: TextureRect = make_texture(node, path, Rect2(Vector2.ZERO, bounds.size))
	background.show_behind_parent = true
	node.pressed.connect(action)
	node.mouse_entered.connect(func() -> void: background.modulate = Color(1.18, 1.13, 1.05))
	node.mouse_exited.connect(func() -> void: background.modulate = Color.WHITE)
	return node


func make_backdrop(parent: Node) -> ColorRect:
	var node: ColorRect = ColorRect.new()
	node.name = "BlurDimBackdrop"
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load("res://shaders/gaussian_blur_darken.gdshader") as Shader
	node.material = material
	parent.add_child(node)
	return node
