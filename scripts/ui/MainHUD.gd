extends Control

var progress_label: Label
var delta_label: Label
var time_label: Label
var todo_label: Label
var item_bar: Control
var item_page: int = 0


func _ready() -> void:
	theme = UIManager.ui_theme
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIManager.make_texture(self, "res://assets/ui/widgets/hud_progress_bar.png", Rect2(24, 20, 620, 94), "TopLeftMoneyPanel")
	progress_label = UIManager.make_label(self, "", Rect2(45, 26, 350, 58), 27, Color("fff1d3"))
	delta_label = UIManager.make_label(self, "", Rect2(410, 28, 210, 56), 22)
	UIManager.make_texture(self, "res://assets/ui/atlas_slices/ui4/bar_dark_capsule.png", Rect2(1538, 20, 350, 90))
	time_label = UIManager.make_label(self, "", Rect2(1554, 22, 316, 82), 22, Color("f4e4c1"))
	UIManager.make_texture(self, "res://assets/ui/atlas_slices/ui4/panel_dark_note.png", Rect2(1538, 108, 350, 210))
	todo_label = UIManager.make_label(self, "", Rect2(1562, 136, 304, 155), 21, Color("f4e4c1"))
	UIManager.make_button(self, "日记本", Rect2(28, 834, 168, 218), func() -> void: UIManager.open_diary(), "res://assets/ui/atlas_slices/ui/diary_book_black.png")
	UIManager.make_button(self, "下一时段 →", Rect2(1560, 944, 300, 88), _advance)
	UIManager.make_button(self, "本时段事项", Rect2(1560, 840, 300, 88), func() -> void: UIManager.show_location_menu("S0"))
	UIManager.make_label(self, "WASD / 方向键移动    E / 点击调查    Esc 返回", Rect2(460, 1020, 1000, 40), 20, Color("f1dfb8"))
	item_bar = Control.new()
	item_bar.position = Vector2(690, 875)
	add_child(item_bar)
	LoopSaveManager.money_changed.connect(_on_money_changed)
	TimeSystem.time_slot_changed.connect(_on_time_changed)
	TaskManager.active_tasks_changed.connect(_refresh)
	UIManager.dialogue_finished.connect(_on_dialogue_finished)
	_refresh()


func _advance() -> void:
	if TaskManager.has_pending_forced_event():
		TimeSystem.check_forced_events()
	else:
		# 行动时间的改变由业务单例处理。
		if TaskManager.has_method("pass_time"):
			TaskManager.call("pass_time")


func _on_money_changed(_amount: float, _delta: float) -> void:
	_refresh()


func _on_time_changed(_day: int, _slot: int, _night: bool) -> void:
	_refresh()


func _on_dialogue_finished(_context: Dictionary) -> void:
	_refresh()


func _refresh() -> void:
	if progress_label == null:
		return
	progress_label.text = "当前进度：%.2f 元" % LoopSaveManager.get_money()
	var income: Dictionary = TaskManager.get_expected_income_summary()
	delta_label.text = "预计 +%.2f" % float(income.get("pending_gain", 0.0))
	delta_label.add_theme_color_override("font_color", Color("80c96e"))
	delta_label.add_theme_color_override("font_shadow_color", Color("211814"))
	delta_label.add_theme_constant_override("shadow_offset_x", 1)
	delta_label.add_theme_constant_override("shadow_offset_y", 1)
	time_label.text = "第 %d 天 · %s\n自由行动剩余 %d / 49" % [TimeSystem.current_day, GameConfig.get_slot_label(TimeSystem.current_slot), TimeSystem.get_remaining_free_slots()]
	var titles: PackedStringArray = []
	for task_id: String in TaskManager.accepted_task_ids.slice(0, 3):
		titles.append("· " + String(TaskManager.tasks_c_by_id[task_id]["title"]))
	todo_label.text = "待做事项\n" + "\n".join(titles)
	_refresh_items()


func _refresh_items() -> void:
	for child: Node in item_bar.get_children():
		item_bar.remove_child(child)
		child.queue_free()
	var items: Array = LoopSaveManager.get_inventory()
	var pages: int = maxi(1, ceili(items.size() / 3.0))
	item_page = clampi(item_page, 0, pages - 1)
	UIManager.make_button(item_bar, "‹", Rect2(-65, 8, 55, 88), func() -> void: item_page = (item_page + pages - 1) % pages; _refresh_items())
	for index: int in range(3):
		var position_index: int = item_page * 3 + index
		UIManager.make_texture(item_bar, "res://assets/ui/atlas_slices/ui4/slot_velvet_square.png", Rect2(index * 148, 0, 125, 125))
		if position_index < items.size():
			var item_id: String = String(items[position_index])
			var item: Dictionary = GameConfig.get_item_def(item_id)
			UIManager.make_button(item_bar, "", Rect2(index * 148 + 12, 12, 101, 101), UIManager.open_item_inspect.bind(item_id), String(item["icon_path"]))
		UIManager.make_texture(item_bar, "res://assets/ui/atlas_slices/ui4/frame_bronze_square.png", Rect2(index * 148, 0, 125, 125))
	UIManager.make_button(item_bar, "›", Rect2(440, 8, 55, 88), func() -> void: item_page = (item_page + 1) % pages; _refresh_items())
