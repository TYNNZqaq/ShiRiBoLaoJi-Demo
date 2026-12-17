extends Control

const INVENTORY_POSITION: Vector2 = Vector2(745, 790)
const MONEY_TRACK_WIDTH: float = 533.0

var progress_label: Label
var delta_label: Label
var time_label: Label
var todo_label: Label
var item_bar: Control
var item_page: int = 0
var is_inventory_open: bool = false
var inventory_toggle: Button
var current_money_fill: Control
var expected_income_fill: Control
var money_marker: ColorRect
var inventory_tween: Tween
var money_tween: Tween
var money_pulse_tween: Tween
var inventory_snapshot: Array = []
var _money_settings: Dictionary = {}
var _money_track: Control
var _money_target_widths: Vector2 = Vector2(-1, -1)
var _show_expected_income: bool = false
var slot_strip: Control
var diary_badge: Control
var item_tray: Control
var actions_button: Button
var advance_button: Button
var money_float_tween: Tween
var slot_pulse_tween: Tween
var pending_pulse_tween: Tween
var pending_event: bool = false
var calendar_v3: bool = false
var calendar_settings: Dictionary = {}
var date_header: Label
var slot_range: Label
var calendar_sub: Label


func _ready() -> void:
	theme = UIManager.ui_theme
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_money_settings = GameConfig.get_section("hud_money")
	_build_money_panel()
	calendar_settings = GameConfig.get_section("hud_calendar_v3")
	calendar_v3 = UIManager.ui_skin_enabled() and bool(calendar_settings.get("enabled", false))
	for path: String in calendar_settings.get("assets", {}).values():
		calendar_v3 = calendar_v3 and ResourceLoader.exists(path)
	var calendar: Control
	if calendar_v3:
		calendar = UIManager.make_texture(self, String(calendar_settings["assets"]["cal_tear_board_hd"]), _money_rect(calendar_settings["panel_rect"]), "CalendarCard")
	else:
		calendar = UIManager.make_skin_layer(self,"hud_calendar","res://assets/ui/atlas_slices/ui4/bar_dark_capsule.png",Rect2(1538,20,350,112),"CalendarCard")
	var formal_calendar: bool = UIManager.has_skin_asset("hud_calendar")
	time_label = UIManager.make_label(calendar, "", Rect2(18, 28, 314, 44) if formal_calendar else Rect2(16, 2, 316, 64), 18 if formal_calendar else 22, Color("322820") if formal_calendar else Color("f4e4c1"))
	time_label.name = "TimeLabel"
	if calendar_v3:
		time_label.hide()
		date_header = UIManager.make_label(calendar, "", _money_rect(calendar_settings["date_rect"]), int(calendar_settings["date_size"]), Color(calendar_settings["date_color"]))
		date_header.name = "DateHeaderLabel"
		date_header.add_theme_font_override("font", preload("res://assets/fonts/SourceHanSerifSC-Medium.otf"))
		slot_range = UIManager.make_label(calendar, "", _money_rect(calendar_settings["slot_rect"]), int(calendar_settings["slot_size"]), Color(calendar_settings["slot_color"]))
		slot_range.name = "SlotRangeLabel"
		calendar_sub = UIManager.make_label(calendar, "", _money_rect(calendar_settings["sub_rect"]), int(calendar_settings["sub_size"]), Color(calendar_settings["sub_color"]))
		calendar_sub.name = "CalendarSubLabel"
	if formal_calendar:
		# WenKai's default line gap makes two 18px lines 53px tall.
		time_label.add_theme_constant_override("line_spacing", -6)
	slot_strip = Control.new()
	slot_strip.name = "SlotPunchStrip"
	slot_strip.position = Vector2(28,76) if formal_calendar else Vector2(28,68)
	slot_strip.size = Vector2(294,22)
	if calendar_v3:
		var strip_rect: Rect2 = _money_rect(calendar_settings["strip_rect"])
		slot_strip.position = strip_rect.position
		slot_strip.size = strip_rect.size
	slot_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calendar.add_child(slot_strip)
	var todo: Control = UIManager.make_skin_layer(self,"hud_todo","res://assets/ui/atlas_slices/ui4/panel_dark_note.png",Rect2(1538,136,350,196),"TodoSlip")
	if calendar_v3:
		todo.position.y = float(calendar_settings["todo_y"])
	todo_label = UIManager.make_label(todo, "", Rect2(24,22,304,155), 21, Color("322820") if UIManager.has_skin_asset("hud_todo") else Color("f4e4c1"))
	var diary := UIManager.make_button(self, "日 记 本", Rect2(28, 834, 168, 218), func() -> void: UIManager.open_diary(), "res://assets/ui/atlas_slices/ui/diary_book_black.png")
	diary.add_theme_color_override("font_color", Color("f4e4c1"))
	diary.add_theme_color_override("font_outline_color",Color("21160e"))
	diary.add_theme_constant_override("outline_size",2)
	var inset := StyleBoxEmpty.new()
	inset.content_margin_top = 34
	inset.content_margin_right = 30
	for state: String in ["normal","hover","pressed","focus"]:
		diary.add_theme_stylebox_override(state,inset)
	advance_button = UIManager.make_button(self, "   下一时段 →", Rect2(1560, 944, 300, 88), _advance)
	UIManager.make_texture(advance_button, "res://assets/ui/retro_pack/ico_time_cycle.png", Rect2(26, 26, 30, 30))
	actions_button = UIManager.make_button(self, "本时段事项", Rect2(1560, 840, 300, 88), UIManager.show_current_location_menu)
	if GameConfig.is_gm_enabled() and bool(GameConfig.get_gm_config().get("show_hud_button", true)):
		var gm_button: Button = UIManager.make_button(self, "GM 跳转", Rect2(1368, 22, 138, 48), UIManager.open_gm_panel)
		gm_button.name = "GmJumpButton"
		gm_button.add_theme_font_size_override("font_size", 20)
		gm_button.tooltip_text = "打开 GM 场景调试台 (F1 / ~)"
	# The visible bar spans local x=-65..495, whose midpoint is 215.
	# Its origin at 745 aligns both page buttons and the tray with screen x=960.
	item_tray = UIManager.make_skin_layer(self,"hud_item_tray","",Rect2(640,760,640,200),"ItemTray")
	if item_tray != null:
		item_tray.hide()
	item_bar = Control.new()
	item_bar.name = "ItemBar"
	item_bar.position = INVENTORY_POSITION
	item_bar.size = Vector2(500, 125)
	item_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item_bar.hide()
	add_child(item_bar)
	inventory_toggle = Button.new()
	inventory_toggle.name = "InventoryToggle"
	inventory_toggle.disabled = true
	inventory_toggle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inventory_toggle.focus_mode = Control.FOCUS_NONE
	inventory_toggle.hide()
	add_child(inventory_toggle)
	diary_badge = UIManager.make_texture(self,"res://assets/ui/retro_pack/badge_alert_bookmark.png",Rect2(150,840,36,60),"DiaryBadge")
	diary_badge.hide()
	ClueManager.clue_unlocked.connect(func(_id: String) -> void: diary_badge.show())
	NpcManager.npc_met.connect(func(_id: String) -> void: diary_badge.show())
	UIManager.overlay_closed.connect(func(overlay_name: String) -> void:
		if overlay_name == "NotebookHub":
			diary_badge.hide()
	)
	LoopSaveManager.money_changed.connect(_on_money_changed)
	TimeSystem.time_slot_changed.connect(_on_time_changed)
	TaskManager.active_tasks_changed.connect(_on_active_tasks_changed)
	TaskManager.demo_c_task_progress_changed.connect(func(_count: int, _target: int) -> void: _refresh())
	LoopSaveManager.loop_restarted.connect(_on_loop_restarted)
	LoopSaveManager.save_loaded.connect(_on_save_loaded)
	UIManager.dialogue_finished.connect(_on_dialogue_finished)
	UIManager.modal_state_changed.connect(_on_modal_state_changed)
	_refresh(false)
	_sync_inventory_visibility()


func _build_money_panel() -> void:
	var assets: Dictionary = _money_settings["assets"]
	var panel: Control = Control.new()
	panel.name = "TopLeftMoneyPanel"
	var panel_rect: Rect2 = _money_rect(_money_settings["panel_rect"])
	panel.position = panel_rect.position
	panel.size = panel_rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var art_size: Vector2 = _money_vec(_money_settings["art_size"])
	var art: TextureRect = UIManager.make_texture(panel, String(assets["empty_panel"]), Rect2(Vector2.ZERO, art_size), "MoneyPanelArt")
	var ruler: Dictionary = _money_settings["ruler"]
	var mask_rect: Rect2 = _money_rect(ruler["source_mask_rect"])
	var source_size: Vector2 = _money_vec(_money_settings["source_size"])
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load("res://shaders/hud_money_panel.gdshader") as Shader
	material.set_shader_parameter("original_ruler_uv", Vector4(mask_rect.position.x / source_size.x, mask_rect.position.y / source_size.y, mask_rect.end.x / source_size.x, mask_rect.end.y / source_size.y))
	art.material = material
	_money_track = Control.new()
	_money_track.name = "MoneyTrack"
	var track_rect: Rect2 = _money_rect(_money_settings["track_rect"])
	_money_track.position = track_rect.position
	_money_track.size = track_rect.size
	_money_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_money_track)
	expected_income_fill = _make_money_fill("ExpectedIncomeFill", true)
	current_money_fill = _make_money_fill("CurrentMoneyFill", false)
	_build_money_ruler(panel, ruler, String(assets["source"]))
	money_marker = ColorRect.new()
	money_marker.name = "MoneyMarker"
	money_marker.color = Color(String(_money_settings["marker_color"]))
	money_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	money_marker.size = Vector2(3, 26)
	money_marker.position.y = track_rect.size.y - 6
	_money_track.add_child(money_marker)
	var marker_shadow: ColorRect = ColorRect.new()
	marker_shadow.name = "MarkerShadow"
	marker_shadow.color = Color(String(_money_settings["outline_color"]))
	marker_shadow.position = Vector2(-1, -1)
	marker_shadow.size = money_marker.size + Vector2(2, 2)
	marker_shadow.show_behind_parent = true
	marker_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	money_marker.add_child(marker_shadow)
	UIManager.make_texture(panel, String(assets["currency_icon"]), Rect2(track_rect.position + Vector2(6, 5), Vector2(28, 30)), "CurrencyIcon")
	progress_label = UIManager.make_label(panel, "", Rect2(track_rect.position + Vector2(42, 0), Vector2(308, track_rect.size.y)), 22, Color(String(_money_settings["text_color"])))
	progress_label.name = "ProgressLabel"
	delta_label = UIManager.make_label(panel, "", Rect2(track_rect.position + Vector2(365, 0), Vector2(162, track_rect.size.y)), 18, Color("f3dfb6"))
	delta_label.name = "DeltaLabel"
	for label: Label in [progress_label, delta_label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.clip_text = true
		label.add_theme_constant_override("outline_size", 2)
		label.add_theme_color_override("font_outline_color", Color(String(_money_settings["outline_color"])))
		label.add_theme_color_override("font_shadow_color", Color(String(_money_settings["outline_color"])))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)


func _make_money_fill(node_name: String, preview: bool) -> Control:
	var clip: Control = Control.new()
	clip.name = node_name
	clip.size = Vector2(0, _money_track.size.y)
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_money_track.add_child(clip)
	if preview:
		var tint: ColorRect = ColorRect.new()
		tint.name = "PreviewTint"
		tint.size = _money_track.size
		tint.color = Color(String(_money_settings["preview_color"]))
		tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.add_child(tint)
	else:
		# The image always stays full-width; only the parent's clip rectangle changes.
		UIManager.make_texture(clip, String(_money_settings["assets"]["fill"]), Rect2(Vector2.ZERO, _money_track.size), "MoneyFillTexture")
	return clip


func _build_money_ruler(panel: Control, settings: Dictionary, source: String) -> void:
	var ruler: Control = Control.new()
	ruler.name = "BrassMoneyRuler"
	ruler.position = Vector2(_money_track.position.x, float(settings["top_y"]))
	ruler.size = Vector2(_money_track.size.x, float(settings["height"]))
	ruler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var band := Panel.new()
	band.position = ruler.position - Vector2(6,3)
	band.size = ruler.size + Vector2(12,6)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wood := StyleBoxFlat.new()
	wood.bg_color = Color(0.07,0.055,0.04,0.58)
	wood.set_corner_radius_all(6)
	band.add_theme_stylebox_override("panel",wood)
	panel.add_child(band)
	panel.add_child(ruler)
	var divisions: int = maxi(1, int(settings["divisions"]))
	var major_every: int = maxi(1, int(settings["major_every"]))
	for index: int in range(divisions + 1):
		var major: bool = index % major_every == 0
		var sample: AtlasTexture = AtlasTexture.new()
		sample.atlas = load(source) as Texture2D
		sample.region = _money_rect(settings["major_sample_rect"] if major else settings["minor_sample_rect"])
		var tick: TextureRect = TextureRect.new()
		tick.name = "Tick%02d" % index
		tick.texture = sample
		tick.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tick.size = Vector2(4, ruler.size.y) if major else Vector2(2, ruler.size.y - 6)
		tick.position = Vector2(ruler.size.x * float(index) / float(divisions) - tick.size.x * 0.5, 0 if major else 6)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ruler.add_child(tick)


func _money_rect(data: Array) -> Rect2:
	return Rect2(float(data[0]), float(data[1]), float(data[2]), float(data[3]))


func _money_vec(data: Array) -> Vector2:
	return Vector2(float(data[0]), float(data[1]))


func _process(_delta: float) -> void:
	if visible and is_instance_valid(UIManager.main) and not UIManager.has_modal():
		var world := UIManager.main.get("current_world") as Node2D
		if is_instance_valid(world):
			var occupied := false
			for actor: Node2D in world.get_node("NpcAnchors").get_children():
				var screen := actor.get_global_transform_with_canvas().origin
				if screen.x > 1500 and screen.x < 1940 and screen.y > 830:
					occupied = true
					break
			actions_button.position.y = 386 if occupied else 840
			advance_button.position.y = 490 if occupied else 944
	# 背包暂未提供变更信号，检测快照以覆盖赠礼等不消耗时段的更新。
	if LoopSaveManager.get_inventory() != inventory_snapshot:
		_refresh_items()
	_refresh_pending_event()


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
	if UIManager.is_gm_open():
		visible = false
		_sync_inventory_visibility()
		return
	visible = not active or (not UIManager.overlay_stack.is_empty() and UIManager.overlay_stack.back().name not in ["FlowerbedCloseup","DialogueOverlay","NotebookHub","ItemInspectOverlay","AccusationMenu"])
	if not active:
		_refresh_items()
	_sync_inventory_visibility()


func _sync_inventory_visibility(animate: bool = false) -> void:
	var blocked: bool = UIManager.has_modal()
	if item_tray != null:
		item_tray.visible = not blocked and is_inventory_open
	inventory_toggle.hide()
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


func _on_money_changed(_amount: float, delta: float) -> void:
	_refresh(not is_zero_approx(delta))
	if delta > 0.0:
		_pulse_money_marker()
		if UIManager.ui_motion_enabled():
			_spawn_gain_float(delta)


func _on_active_tasks_changed() -> void:
	_refresh(true)


func _on_loop_restarted(_count: int, _reason: String) -> void:
	_clear_gain_float()
	_refresh(false)


func _on_save_loaded() -> void:
	_clear_gain_float()
	_refresh(false)


func _on_time_changed(_day: int, _slot: int, _night: bool) -> void:
	_refresh()


func _on_dialogue_finished(_context: Dictionary) -> void:
	_refresh()


func _refresh(animate: bool = true) -> void:
	if progress_label == null:
		return
	var current_money: float = LoopSaveManager.get_money()
	var target: float = GameConfig.get_tape_target_price()
	var achieved: bool = current_money >= target
	progress_label.text = String(_money_settings["progress_format"]) % [current_money, target]
	progress_label.add_theme_color_override("font_color", Color(String(_money_settings["achieved_color"] if achieved else _money_settings["text_color"])))
	var income: Dictionary = TaskManager.get_expected_income_summary()
	var pending_gain: float = float(income.get("pending_gain", 0.0))
	delta_label.text = String(_money_settings["achieved_hint"]) if achieved else String(_money_settings["pending_format"]) % pending_gain
	delta_label.add_theme_color_override("font_color", Color(String(_money_settings["achieved_color"])) if achieved else (Color("f3dfb6") if pending_gain > 0.0 else Color("b7a486")))
	money_marker.color = Color(String(_money_settings["achieved_marker_color"] if achieved else _money_settings["marker_color"]))
	_refresh_money_fills(current_money, pending_gain, target, animate)
	if GameConfig.is_demo_mode():
		var format: String = String(GameConfig.get_demo_config().get("hud_progress_format", "零工体验：%d / %d"))
		time_label.text = "第 %d 天 · %s\n" % [TimeSystem.current_day, GameConfig.get_slot_label(TimeSystem.current_slot)] + (format % [TaskManager.demo_completed_c_tasks_count, GameConfig.get_demo_target_c_tasks()])
	else:
		time_label.text = "第 %d 天 · %s\n自由行动剩余 %d / 49" % [TimeSystem.current_day, GameConfig.get_slot_label(TimeSystem.current_slot), TimeSystem.get_remaining_free_slots()]
	var titles: PackedStringArray = []
	if calendar_v3:
		date_header.text = String(calendar_settings["date_format"]) % TimeSystem.current_day
		slot_range.text = GameConfig.get_slot_label(TimeSystem.current_slot)
		calendar_sub.text = String(calendar_settings["demo_format"]) % [TaskManager.demo_completed_c_tasks_count, GameConfig.get_demo_target_c_tasks()] if GameConfig.is_demo_mode() else String(calendar_settings["free_format"]) % TimeSystem.get_remaining_free_slots()
		time_label.text = date_header.text + " · " + slot_range.text + "\n" + calendar_sub.text
	for task_id: String in TaskManager.accepted_task_ids.slice(0, 3):
		titles.append("· " + String(TaskManager.tasks_c_by_id[task_id]["title"]))
	todo_label.text = "待做事项\n" + "\n".join(titles)
	if titles.is_empty() and GameConfig.is_demo_mode():
		todo_label.text = "待做事项\n" + String(GameConfig.get_demo_config().get("empty_todo_hint", "· 打开左下[日记本]\n  接取街坊日常零工"))
	_refresh_items()
	_refresh_slot_strip()
	_refresh_pending_event()


func _refresh_money_fills(current_money: float, pending_gain: float, target: float, animate: bool = true) -> void:
	var denominator: float = maxf(target, 0.01)
	var current_width: float = _money_track.size.x * clampf(current_money / denominator, 0.0, 1.0)
	var expected_width: float = _money_track.size.x * clampf((current_money + maxf(0.0, pending_gain)) / denominator, 0.0, 1.0)
	_show_expected_income = pending_gain > 0.0 and current_money < target
	var widths: Vector2 = Vector2(current_width, expected_width)
	if animate and widths.is_equal_approx(_money_target_widths):
		return
	_money_target_widths = widths
	if money_tween != null:
		money_tween.kill()
		money_tween = null
	if not animate:
		if money_pulse_tween != null:
			money_pulse_tween.kill()
			money_pulse_tween = null
		money_marker.modulate = Color.WHITE
		_set_money_widths(widths)
		return
	money_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	money_tween.tween_method(_set_money_widths, Vector2(current_money_fill.size.x, expected_income_fill.size.x), widths, float(_money_settings["tween_duration_sec"]))


func _set_money_widths(widths: Vector2) -> void:
	current_money_fill.size.x = clampf(widths.x, 0.0, _money_track.size.x)
	expected_income_fill.size.x = clampf(widths.y, current_money_fill.size.x, _money_track.size.x)
	expected_income_fill.visible = _show_expected_income and expected_income_fill.size.x > current_money_fill.size.x
	money_marker.position.x = current_money_fill.size.x - money_marker.size.x * 0.5
	money_marker.visible = current_money_fill.size.x > 0.0


func _pulse_money_marker() -> void:
	if money_pulse_tween != null:
		money_pulse_tween.kill()
	money_marker.modulate = Color(1.25, 1.10, 0.85)
	money_pulse_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	money_pulse_tween.tween_property(money_marker, "modulate", Color.WHITE, float(_money_settings["pulse_duration_sec"]))


func _refresh_items() -> void:
	for child: Node in item_bar.get_children():
		item_bar.remove_child(child)
		child.queue_free()
	var items: Array = LoopSaveManager.get_inventory()
	inventory_snapshot = items
	var pages: int = maxi(1, ceili(items.size() / 3.0))
	item_page = clampi(item_page, 0, pages - 1)
	var previous: Button = UIManager.make_button(item_bar, "‹", Rect2(-65, 8, 55, 88), func() -> void: item_page = (item_page + pages - 1) % pages; _refresh_items())
	previous.name = "PreviousItemPage"
	_fit_item_page_button(previous)
	for index: int in range(3):
		var position_index: int = item_page * 3 + index
		UIManager.make_nine_patch(item_bar, "res://assets/ui/retro_pack/slot_item_metal.png", Rect2(index * 148, 0, 125, 125), Vector4(12, 12, 12, 12), 1.5)
		if position_index < items.size():
			var item_id: String = String(items[position_index])
			var item: Dictionary = GameConfig.get_item_def(item_id)
			UIManager.make_button(item_bar, "", Rect2(index * 148 + 12, 12, 101, 101), UIManager.open_item_inspect.bind(item_id), UIManager.resolve_item_icon(item_id))
			if item.get("category", "") == "quest":
				UIManager.make_nine_patch(item_bar, "res://assets/ui/retro_pack/frame_item_rare.png", Rect2(index * 148, 0, 125, 125), Vector4(16, 18, 16, 14), 1.4)
	var next: Button = UIManager.make_button(item_bar, "›", Rect2(440, 8, 55, 88), func() -> void: item_page = (item_page + 1) % pages; _refresh_items())
	next.name = "NextItemPage"
	_fit_item_page_button(next)


func _fit_item_page_button(button: Button) -> void:
	# Preserve the HD plate corners while allowing a 55px arrow hitbox.
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style: StyleBoxTexture = button.get_theme_stylebox(state).duplicate() as StyleBoxTexture
		if style != null:
			style.content_margin_left = 8
			style.content_margin_right = 8
			button.add_theme_stylebox_override(state, style)
	button.size = Vector2(55,88)


func _spawn_gain_float(delta: float) -> void:
	_clear_gain_float()
	var label: Label = UIManager.make_label(self,"+%.2f 元" % delta,Rect2(420,70,200,30),22,Color("ffd47a"))
	label.name = "MoneyGainFloatLabel"
	label.add_theme_color_override("font_outline_color",Color("1a120e"))
	label.add_theme_constant_override("outline_size",2)
	var cfg: Dictionary = UIManager.skin_settings("hud")
	money_float_tween = create_tween().bind_node(label).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	money_float_tween.tween_property(label,"position:y",label.position.y-float(cfg.get("gain_float_rise_px",26)),float(cfg.get("gain_float_sec",0.7)))
	money_float_tween.tween_property(label,"modulate:a",0.0,float(cfg.get("gain_float_sec",0.7)))
	money_float_tween.chain().tween_callback(label.queue_free)


func _clear_gain_float() -> void:
	if money_float_tween != null:
		money_float_tween.kill()
		money_float_tween = null
	var label: Node = get_node_or_null("MoneyGainFloatLabel")
	if label != null:
		remove_child(label)
		label.queue_free()


func _refresh_slot_strip() -> void:
	if slot_pulse_tween != null:
		slot_pulse_tween.kill()
		slot_pulse_tween = null
	for child: Node in slot_strip.get_children():
		slot_strip.remove_child(child)
		child.queue_free()
	var colors: Dictionary = UIManager.skin_settings("hud").get("slot_colors",{})
	for slot: int in range(1,8):
		var state: String = "past" if slot<TimeSystem.current_slot else ("current" if slot==TimeSystem.current_slot else "future")
		if calendar_v3:
			var key: String = "slot_stamp_" + (state if state != "future" else ("future_night" if slot >= 6 else "future_day"))
			var stamp: TextureRect = UIManager.make_texture(slot_strip, String(calendar_settings["assets"][key]), Rect2((slot-1)*42,0,38,26), "SlotPunch_%d" % slot)
			stamp.set_meta("state", state)
			if slot == 5 or (TimeSystem.current_day <= 3 and slot == 7):
				UIManager.make_texture(stamp, String(calendar_settings["assets"]["slot_stamp_play_mark"]), Rect2(0,0,38,26), "PlayMark")
			if state == "current" and UIManager.ui_motion_enabled():
				slot_pulse_tween = create_tween().bind_node(stamp).set_loops().set_trans(Tween.TRANS_SINE)
				slot_pulse_tween.tween_property(stamp,"modulate",Color(calendar_settings["pulse_tint"]),float(calendar_settings["pulse_sec"]))
				slot_pulse_tween.tween_property(stamp,"modulate",Color.WHITE,float(calendar_settings["pulse_sec"]))
			continue
		var punch: Panel = Panel.new()
		punch.name = "SlotPunch_%d" % slot
		punch.position = Vector2((slot-1)*42,0)
		punch.size = Vector2(34,22)
		punch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		punch.set_meta("state",state)
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color(String(colors.get("night" if state=="future" and slot>=6 else state,"#f3dfb6")))
		style.set_corner_radius_all(11)
		if slot==5 or (TimeSystem.current_day<=3 and slot==7):
			style.border_color = Color(String(colors.get("play","#c9a14a")))
			style.set_border_width_all(2)
		punch.add_theme_stylebox_override("panel",style)
		slot_strip.add_child(punch)
		if state == "current" and UIManager.ui_motion_enabled():
			slot_pulse_tween = create_tween().bind_node(punch).set_loops().set_trans(Tween.TRANS_SINE)
			slot_pulse_tween.tween_property(punch,"modulate",Color(1.25,1.25,1.25),0.6)
			slot_pulse_tween.tween_property(punch,"modulate",Color.WHITE,0.6)


func _refresh_pending_event() -> void:
	var pending: bool = TaskManager.has_pending_forced_event()
	advance_button.text = "待处理事件 →" if pending else "   下一时段 →"
	if pending == pending_event:
		return
	pending_event = pending
	if pending_pulse_tween != null:
		pending_pulse_tween.kill()
		pending_pulse_tween = null
	advance_button.modulate = Color.WHITE
	if pending and UIManager.ui_motion_enabled():
		pending_pulse_tween = create_tween().bind_node(advance_button).set_loops().set_trans(Tween.TRANS_SINE)
		pending_pulse_tween.tween_property(advance_button,"modulate",Color(1.15,0.82,0.78),0.6)
		pending_pulse_tween.tween_property(advance_button,"modulate",Color.WHITE,0.6)
