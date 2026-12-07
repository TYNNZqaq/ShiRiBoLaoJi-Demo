extends Control

const INVENTORY_POSITION: Vector2 = Vector2(690, 825)
const MONEY_TRACK_WIDTH: float = 520.0

var progress_label: Label
var delta_label: Label
var time_label: Label
var todo_label: Label
var item_bar: Control
var item_page: int = 0
var is_inventory_open: bool = false
var inventory_toggle: Button
var current_money_fill: TextureRect
var expected_income_fill: TextureRect
var money_marker: ColorRect
var inventory_tween: Tween
var money_tween: Tween
var inventory_snapshot: Array = []


func _ready() -> void:
	theme = UIManager.ui_theme
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var money_panel: TextureRect = UIManager.make_texture(self, "res://assets/ui/widgets/hud_progress_bar.png", Rect2(24, 20, 620, 94), "TopLeftMoneyPanel")
	UIManager.make_texture(money_panel, "res://assets/ui/retro_pack/ico_currency_coins.png", Rect2(8, 6, 40, 38), "CurrencyIcon")
	progress_label = UIManager.make_label(money_panel, "", Rect2(52, 4, 380, 50), 23, Color("fff1d3"))
	delta_label = UIManager.make_label(money_panel, "", Rect2(440, 4, 160, 50), 20)
	var money_track: ColorRect = ColorRect.new()
	money_track.name = "MoneyTrack"
	money_track.position = Vector2(52, 70)
	money_track.size = Vector2(MONEY_TRACK_WIDTH, 12)
	money_track.color = Color(0.12, 0.08, 0.05, 0.8)
	money_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	money_panel.add_child(money_track)
	expected_income_fill = _make_money_fill(money_track, "ExpectedIncomeFill", Color(1.0, 1.0, 1.0, 0.55))
	current_money_fill = _make_money_fill(money_track, "CurrentMoneyFill", Color(2.15, 1.0, 0.55))
	money_marker = ColorRect.new()
	money_marker.name = "MoneyMarker"
	money_marker.color = Color("ffe7ad")
	money_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	money_track.add_child(money_marker)
	money_marker.position.y = -3.0
	money_marker.size = Vector2(3, 20)
	UIManager.make_nine_patch(money_panel, "res://assets/ui/retro_pack/bar_progress_frame.png", Rect2(26, 60, 572, 34), Vector4(28, 10, 18, 10))
	UIManager.make_texture(self, "res://assets/ui/atlas_slices/ui4/bar_dark_capsule.png", Rect2(1538, 20, 350, 90))
	time_label = UIManager.make_label(self, "", Rect2(1554, 22, 316, 82), 22, Color("f4e4c1"))
	UIManager.make_texture(self, "res://assets/ui/atlas_slices/ui4/panel_dark_note.png", Rect2(1538, 108, 350, 210))
	todo_label = UIManager.make_label(self, "", Rect2(1562, 136, 304, 155), 21, Color("f4e4c1"))
	UIManager.make_button(self, "日记本", Rect2(28, 834, 168, 218), func() -> void: UIManager.open_diary(), "res://assets/ui/atlas_slices/ui/diary_book_black.png")
	var advance_button: Button = UIManager.make_button(self, "下一时段 →", Rect2(1560, 944, 300, 88), _advance)
	UIManager.make_texture(advance_button, "res://assets/ui/retro_pack/ico_time_cycle.png", Rect2(12, 22, 40, 40))
	UIManager.make_button(self, "本时段事项", Rect2(1560, 840, 300, 88), UIManager.show_current_location_menu)
	var controls_backdrop: ColorRect = ColorRect.new()
	controls_backdrop.name = "ControlsHintBackdrop"
	controls_backdrop.position = Vector2(400, 120)
	controls_backdrop.size = Vector2(1120, 40)
	controls_backdrop.color = Color(0.05, 0.04, 0.03, 0.68)
	controls_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(controls_backdrop)
	UIManager.make_label(self, "WASD / 方向键移动    E / 点击调查    TAB 物品栏    Esc 返回", Rect2(410, 120, 1100, 40), 20, Color("f1dfb8"))
	item_bar = Control.new()
	item_bar.name = "ItemBar"
	item_bar.position = INVENTORY_POSITION
	item_bar.size = Vector2(500, 125)
	item_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item_bar.hide()
	add_child(item_bar)
	inventory_toggle = UIManager.make_button(self, "", Rect2(760, 970, 400, 58), toggle_inventory, "res://assets/ui/retro_pack/bar_clue_strip.png")
	inventory_toggle.name = "InventoryToggle"
	LoopSaveManager.money_changed.connect(_on_money_changed)
	TimeSystem.time_slot_changed.connect(_on_time_changed)
	TaskManager.active_tasks_changed.connect(_refresh)
	TaskManager.demo_c_task_progress_changed.connect(func(_count: int, _target: int) -> void: _refresh())
	LoopSaveManager.loop_restarted.connect(func(_count: int, _reason: String) -> void: _refresh())
	UIManager.dialogue_finished.connect(_on_dialogue_finished)
	UIManager.modal_state_changed.connect(_on_modal_state_changed)
	_refresh()
	_sync_inventory_visibility()


func _make_money_fill(parent: Control, node_name: String, color: Color) -> TextureRect:
	var fill: TextureRect = UIManager.make_texture(parent, "res://assets/ui/retro_pack/bar_progress_fill.png", Rect2(0, 0, 0, 12), node_name)
	fill.modulate = color
	return fill


func _process(_delta: float) -> void:
	# 背包暂未提供变更信号，检测快照以覆盖赠礼等不消耗时段的更新。
	if LoopSaveManager.get_inventory() != inventory_snapshot:
		_refresh_items()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and (event.physical_keycode == KEY_TAB or event.keycode == KEY_TAB):
		# 在 GUI 默认焦点处理前消费 TAB；模态期间只消费，不展开道具栏。
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo and not UIManager.has_modal():
			toggle_inventory()


func toggle_inventory() -> void:
	if UIManager.has_modal():
		return
	is_inventory_open = not is_inventory_open
	_sync_inventory_visibility(true)


func _on_modal_state_changed(active: bool) -> void:
	if not active:
		_refresh_items()
	_sync_inventory_visibility()


func _sync_inventory_visibility(animate: bool = false) -> void:
	var blocked: bool = UIManager.has_modal()
	inventory_toggle.visible = not blocked
	if blocked or not is_inventory_open:
		if inventory_tween != null:
			inventory_tween.kill()
		item_bar.hide()
		return
	if item_bar.visible and not animate:
		return
	if inventory_tween != null:
		inventory_tween.kill()
	item_bar.position = INVENTORY_POSITION + Vector2(0, 16)
	item_bar.modulate.a = 0.0
	item_bar.show()
	inventory_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	inventory_tween.tween_property(item_bar, "position", INVENTORY_POSITION, 0.2)
	inventory_tween.tween_property(item_bar, "modulate:a", 1.0, 0.2)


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
	var current_money: float = LoopSaveManager.get_money()
	var target: float = GameConfig.get_tape_target_price()
	progress_label.text = "当前进度：%.2f / %.2f 元" % [current_money, target]
	progress_label.add_theme_color_override("font_color", Color("ffd47a") if current_money >= target else Color("fff1d3"))
	var income: Dictionary = TaskManager.get_expected_income_summary()
	var pending_gain: float = float(income.get("pending_gain", 0.0))
	delta_label.text = "预计 +%.2f" % pending_gain
	_refresh_money_fills(current_money, pending_gain, target)
	delta_label.add_theme_color_override("font_color", Color("80c96e"))
	delta_label.add_theme_color_override("font_shadow_color", Color("211814"))
	delta_label.add_theme_constant_override("shadow_offset_x", 1)
	delta_label.add_theme_constant_override("shadow_offset_y", 1)
	if GameConfig.is_demo_mode():
		var format: String = String(GameConfig.get_demo_config().get("hud_progress_format", "零工体验：%d / %d"))
		time_label.text = "第 %d 天 · %s\n" % [TimeSystem.current_day, GameConfig.get_slot_label(TimeSystem.current_slot)] + (format % [TaskManager.demo_completed_c_tasks_count, GameConfig.get_demo_target_c_tasks()])
	else:
		time_label.text = "第 %d 天 · %s\n自由行动剩余 %d / 49" % [TimeSystem.current_day, GameConfig.get_slot_label(TimeSystem.current_slot), TimeSystem.get_remaining_free_slots()]
	var titles: PackedStringArray = []
	for task_id: String in TaskManager.accepted_task_ids.slice(0, 3):
		titles.append("· " + String(TaskManager.tasks_c_by_id[task_id]["title"]))
	todo_label.text = "待做事项\n" + "\n".join(titles)
	if titles.is_empty() and GameConfig.is_demo_mode():
		todo_label.text = "待做事项\n" + String(GameConfig.get_demo_config().get("empty_todo_hint", "· 打开左下[日记本]\n  接取街坊日常零工"))
	_refresh_items()


func _refresh_money_fills(current_money: float, pending_gain: float, target: float) -> void:
	var denominator: float = maxf(target, 0.01)
	var current_width: float = MONEY_TRACK_WIDTH * clampf(current_money / denominator, 0.0, 1.0)
	var expected_width: float = MONEY_TRACK_WIDTH * clampf((current_money + pending_gain) / denominator, 0.0, 1.0)
	if money_tween != null:
		money_tween.kill()
	money_marker.visible = current_width > 0.0
	money_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	money_tween.tween_property(current_money_fill, "size:x", current_width, 0.25)
	money_tween.tween_property(expected_income_fill, "size:x", expected_width, 0.25)
	money_tween.tween_property(money_marker, "position:x", maxf(0.0, current_width - money_marker.size.x), 0.25)


func _refresh_items() -> void:
	for child: Node in item_bar.get_children():
		item_bar.remove_child(child)
		child.queue_free()
	var items: Array = LoopSaveManager.get_inventory()
	inventory_snapshot = items
	inventory_toggle.text = "[TAB] 物品栏 (%d)" % items.size()
	var pages: int = maxi(1, ceili(items.size() / 3.0))
	item_page = clampi(item_page, 0, pages - 1)
	UIManager.make_button(item_bar, "‹", Rect2(-65, 8, 55, 88), func() -> void: item_page = (item_page + pages - 1) % pages; _refresh_items())
	for index: int in range(3):
		var position_index: int = item_page * 3 + index
		UIManager.make_nine_patch(item_bar, "res://assets/ui/retro_pack/slot_item_metal.png", Rect2(index * 148, 0, 125, 125), Vector4(12, 12, 12, 12), 1.5)
		if position_index < items.size():
			var item_id: String = String(items[position_index])
			var item: Dictionary = GameConfig.get_item_def(item_id)
			UIManager.make_button(item_bar, "", Rect2(index * 148 + 12, 12, 101, 101), UIManager.open_item_inspect.bind(item_id), String(item["icon_path"]))
			if item.get("category", "") == "quest":
				UIManager.make_nine_patch(item_bar, "res://assets/ui/retro_pack/frame_item_rare.png", Rect2(index * 148, 0, 125, 125), Vector4(16, 18, 16, 14), 1.4)
	UIManager.make_button(item_bar, "›", Rect2(440, 8, 55, 88), func() -> void: item_page = (item_page + 1) % pages; _refresh_items())
