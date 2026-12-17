extends Control

var mode: String = "current"
var selected_old: String = ""
var selected_new: String = ""
var cards: Control
var status: Label
var primary: Button
var tabs: Array[Button] = []
var swap_compare: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIManager.make_skin_layer(self,"task_liner","res://assets/ui/boards/bg_task_blurred.png",Rect2(250,150,1420,780) if UIManager.has_skin_asset("task_liner") else Rect2(270,145,1420,760),"BgTask")
	tabs.append(UIManager.make_button(self, "当前任务", Rect2(380, 185, 250, 75), _set_mode.bind("current"), "res://assets/ui/retro_pack/tab_dual_left.png"))
	tabs.append(UIManager.make_button(self, "替换任务", Rect2(650, 185, 250, 75), _set_mode.bind("replace"), "res://assets/ui/retro_pack/tab_dual_right.png"))
	status = UIManager.make_label(self, "", Rect2(990, 190, 620, 80), 24, Color("322820") if UIManager.has_skin_asset("task_liner") else Color("f3e4c6"))
	swap_compare = UIManager.make_label(self,"",Rect2(990,270,620,30),18,Color("762c29"))
	swap_compare.name = "SwapCompareLabel"
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "TaskScroll"
	scroll.position = Vector2(340, 300)
	scroll.size = Vector2(1270, 555)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	UIManager.apply_retro_scrollbar_theme(scroll)
	cards = Control.new()
	cards.name = "TaskTagGrid"
	scroll.add_child(cards)
	primary = UIManager.make_button(self, "确认", Rect2(810, 870, 350, 105), _primary_action)
	TaskManager.active_tasks_changed.connect(_refresh)
	_refresh()


func _set_mode(value: String) -> void:
	mode = value
	_refresh()


func _refresh() -> void:
	for child: Node in cards.get_children():
		cards.remove_child(child)
		child.queue_free()
	for idx: int in range(2):
		var active := (idx == 0) == (mode == "current")
		for state: String in ["normal","hover","pressed","focus"]:
			var box := tabs[idx].get_theme_stylebox(state).duplicate() as StyleBoxTexture
			if box != null:
				box.texture = load("res://assets/ui/retro_pack/tab_dual_right.png" if active else "res://assets/ui/retro_pack/tab_dual_left.png")
				box.modulate_color = Color.WHITE if active else Color(0.72,0.58,0.46,0.96)
				tabs[idx].add_theme_stylebox_override(state,box)
		for state: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
			tabs[idx].add_theme_color_override(state,Color("2d241b") if active else Color("efe0c2"))
	var ids: Array[String] = []
	ids.assign(TaskManager.accepted_task_ids if mode == "current" else TaskManager.backup_task_ids)
	if mode == "current":
		ids.append_array(TaskManager.completed_today_ids)
	cards.custom_minimum_size = Vector2(1240, ceili(ids.size() / 2.0) * 130)
	for index: int in range(ids.size()):
		var task_id: String = ids[index]
		var task: Dictionary = TaskManager.tasks_c_by_id[task_id]
		var done: bool = task_id in TaskManager.completed_today_ids
		var chosen: bool = task_id == selected_old or task_id == selected_new
		var button: Button = UIManager.make_button(cards, "", Rect2((index % 2) * 680, 10 + (index / 2) * 130, 560, 112), _select.bind(task_id), "res://assets/ui/widgets/task_tag_card.png")
		var paper: TextureRect = button.get_child(0) as TextureRect
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = load("res://shaders/ice_blue_glow.gdshader") as Shader
		material.set_shader_parameter("glow_intensity", 1.35 if chosen else 0.0)
		paper.material = material
		UIManager.make_label(button, String(task["title"]), Rect2(52, 12, 430, 44), 25)
		UIManager.make_label(button, "+%.2f 元 / 1 格" % float(task["reward_money"]), Rect2(45, 62, 170, 32) if done else Rect2(45, 62, 285, 32), 18 if done else 21)
		button.modulate = Color(0.86, 0.82, 0.75) if done else Color.WHITE
		if done:
			var strike: Line2D = Line2D.new()
			strike.name = "DoneStrike"
			strike.points = PackedVector2Array([Vector2(95,34),Vector2(435,34)])
			strike.width = 3
			strike.default_color = Color(0.188,0.161,0.122,0.8)
			button.add_child(strike)
			var stamp: Control = UIManager.make_skin_layer(button,"stamp_done","",Rect2(405,46,112,56),"DoneStamp")
			if stamp == null:
				stamp = UIManager.make_label(button,"已办妥",Rect2(405,46,112,56),26,Color("762c29"))
				stamp.name = "DoneStamp"
				stamp.add_theme_font_override("font",UIManager.get_dialogue_font("important"))
			stamp.pivot_offset = stamp.size*0.5
			stamp.rotation_degrees = -8
	status.text = "今日已替换 %d / %d" % [TaskManager.swaps_used_today, TaskManager.get_max_daily_swaps()]
	if GameConfig.is_demo_mode():
		status.text += "  |  本轮已完成 %d / %d 项" % [TaskManager.demo_completed_c_tasks_count, GameConfig.get_demo_target_c_tasks()]
	else:
		status.text += "\n先选当前任务，再选替换备选"
	primary.text = "确认" if mode == "current" else ("接取备选" if selected_old.is_empty() else "替换任务")
	swap_compare.visible = mode == "replace" and not selected_old.is_empty()
	if swap_compare.visible:
		swap_compare.text = "[%s] ⇄ [%s]" % [String(TaskManager.tasks_c_by_id.get(selected_old,{}).get("title","")),String(TaskManager.tasks_c_by_id.get(selected_new,{}).get("title","请选择备选"))]


func _select(task_id: String) -> void:
	if task_id in TaskManager.completed_today_ids:
		return
	if mode == "current":
		selected_old = "" if selected_old == task_id else task_id
	else:
		selected_new = task_id
	_refresh()


func _primary_action() -> void:
	if mode == "current":
		UIManager.close_top()
		return
	var success: bool = TaskManager.accept_task(selected_new) if selected_old.is_empty() else TaskManager.replace_task(selected_old, selected_new)
	UIManager.toast("任务已更新" if success else "请选择有效任务；每日最多替换 %d 次，已完成任务不能替换" % TaskManager.get_max_daily_swaps())
	if success:
		selected_old = ""
		selected_new = ""
		_set_mode("current")
