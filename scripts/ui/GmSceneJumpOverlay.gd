extends Control

const DAY_TAGS: Dictionary = {
	4: "损",
	7: "雨",
	8: "修",
	10: "案",
}

const SLOT_SHORT_LABELS: Dictionary = {
	1: "1·晨07",
	2: "2·上09",
	3: "3·午11",
	4: "4·午13",
	5: "5·玩15",
	6: "6·夜17",
	7: "7·夜19",
}

var _status_label: Label
var _day_buttons: Dictionary = {}
var _day_rings: Dictionary = {}
var _slot_buttons: Dictionary = {}
var _slot_rings: Dictionary = {}
var _suppress_forced_btn: Button
var _bypass_lock_btn: Button
var _monitor_btn: Button
var _shop_stock_btn: Button
var _scene_cards: Dictionary = {}
var _align_buttons: Array[Button] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIManager.make_backdrop(self)

	var board_rect := Rect2(130, 56, 1660, 968)
	var popup_tex: String = UIManager.skin_path("popup_panel", "res://assets/ui/retro_pack/panel_confirm_popup.png")
	var popup_margins: Vector4 = UIManager.skin_margins("popup_panel", Vector4(12, 20, 12, 18))
	var popup_scale: float = 1.0 if UIManager.has_skin_asset("popup_panel") else 2.5
	var board := UIManager.make_nine_patch(self, popup_tex, board_rect, popup_margins, popup_scale)
	board.name = "GmClipboardBoard"

	_build_header()
	_build_time_and_env_bar()
	_build_world_scenes_grid()
	_build_special_and_tools_column()
	_build_footer()
	_refresh_state()
	var vp: Viewport = get_viewport()
	if vp != null and vp.gui_get_focus_owner() != null and not is_ancestor_of(vp.gui_get_focus_owner()):
		vp.gui_release_focus()


func _build_header() -> void:
	var title := UIManager.make_label(self, "GM 场景调试台 · 快捷跳转", Rect2(196, 110, 680, 46), 32, Color("30291f"))
	title.name = "GmTitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_override("font", UIManager.get_dialogue_font("important"))

	_status_label = UIManager.make_label(self, "", Rect2(196, 158, 1380, 32), 19, Color("5c4431"))
	_status_label.name = "GmStatusSummaryLabel"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_status_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_status_label.clip_text = true

	var close_tex: String = "res://assets/visual_polish/ui/btn_close_brass.png"
	if not ResourceLoader.exists(close_tex):
		close_tex = "res://assets/ui/widgets/btn_close.png"
	var close_btn := UIManager.make_button(self, "", Rect2(1612, 114, 112, 48), UIManager.close_gm_panel, close_tex)
	close_btn.name = "CloseButton"
	close_btn.tooltip_text = "关闭 GM 面板 (Esc)"

	var divider := ColorRect.new()
	divider.name = "HeaderDivider"
	divider.position = Vector2(196, 196)
	divider.size = Vector2(1528, 2)
	divider.color = Color("762c29")
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(divider)


func _build_time_and_env_bar() -> void:
	var bar := Panel.new()
	bar.name = "TimeEnvPanel"
	bar.position = Vector2(196, 206)
	bar.size = Vector2(1528, 134)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.86, 0.78, 0.65, 0.50)
	style.border_color = Color("846441")
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("panel", style)
	add_child(bar)

	var day_lbl := UIManager.make_label(bar, "天数", Rect2(14, 12, 74, 48), 22, Color("30291f"))
	day_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	for day: int in range(1, 11):
		var tag: String = String(DAY_TAGS.get(day, ""))
		var text: String = ("D%d·%s" % [day, tag]) if not tag.is_empty() else ("D%d" % day)
		var btn := UIManager.make_button(bar, text, Rect2(94 + (day - 1) * 124, 12, 116, 48), _on_select_day.bind(day))
		btn.name = "DayBtn_%d" % day
		btn.add_theme_font_size_override("font_size", 19)
		_tighten_button_margins(btn, 6)
		var ring := _make_active_border(btn, "ActiveDayBorder")
		_day_buttons[day] = btn
		_day_rings[day] = ring

	var reload_btn := UIManager.make_button(bar, "重载当前场景", Rect2(1342, 12, 172, 48), _on_reload_current_scene)
	reload_btn.name = "ReloadCurrentSceneButton"
	reload_btn.add_theme_font_size_override("font_size", 19)
	_tighten_button_margins(reload_btn, 8)

	var slot_lbl := UIManager.make_label(bar, "时段", Rect2(14, 72, 74, 48), 22, Color("30291f"))
	slot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	for slot: int in range(1, 8):
		var text: String = String(SLOT_SHORT_LABELS.get(slot, str(slot)))
		var btn := UIManager.make_button(bar, text, Rect2(94 + (slot - 1) * 124, 72, 116, 48), _on_select_slot.bind(slot))
		btn.name = "SlotBtn_%d" % slot
		btn.add_theme_font_size_override("font_size", 18)
		_tighten_button_margins(btn, 6)
		var ring := _make_active_border(btn, "ActiveSlotBorder")
		_slot_buttons[slot] = btn
		_slot_rings[slot] = ring

	_suppress_forced_btn = UIManager.make_button(bar, "", Rect2(970, 72, 266, 48), _on_toggle_suppress_forced)
	_suppress_forced_btn.name = "SuppressForcedButton"
	_suppress_forced_btn.add_theme_font_size_override("font_size", 18)
	_tighten_button_margins(_suppress_forced_btn, 8)

	_bypass_lock_btn = UIManager.make_button(bar, "", Rect2(1248, 72, 266, 48), _on_toggle_demo_lock)
	_bypass_lock_btn.name = "BypassDemoLockButton"
	_bypass_lock_btn.add_theme_font_size_override("font_size", 18)
	_tighten_button_margins(_bypass_lock_btn, 8)


func _build_world_scenes_grid() -> void:
	var header := UIManager.make_label(self, "一、世界场景直达（13 个逻辑场景 / 10 张物理地图 · 无视门禁点击即达）", Rect2(196, 350, 1044, 34), 22, Color("762c29"))
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.add_theme_font_override("font", UIManager.get_dialogue_font("important"))

	var scroll := ScrollContainer.new()
	scroll.name = "WorldSceneScroll"
	scroll.position = Vector2(196, 390)
	scroll.size = Vector2(1044, 488)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	UIManager.apply_retro_scrollbar_theme(scroll)

	var grid := GridContainer.new()
	grid.name = "WorldSceneGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)

	var strip_tex: String = UIManager.skin_path("choice_strip", "res://assets/ui/retro_pack/btn_metal_plate.png")
	for entry: Variant in _get_scene_catalog():
		if not entry is Dictionary:
			continue
		var info: Dictionary = entry as Dictionary
		var scene_id: String = String(info.get("id", "S0"))
		var scene_name: String = String(info.get("name", scene_id))
		var world_name: String = String(info.get("world", ""))
		var spawn_key: String = String(info.get("spawn", "default"))
		var desc: String = String(info.get("desc", ""))

		var card := UIManager.make_button(grid, "", Rect2(0, 0, 334, 86), _on_jump_world_scene.bind(scene_id, spawn_key), strip_tex)
		card.name = "SceneBtn_" + scene_id
		card.custom_minimum_size = Vector2(334, 86)

		var title_lbl := UIManager.make_label(card, "%s · %s" % [scene_id, scene_name], Rect2(34, 8, 272, 36), 21, Color("30291f"))
		title_lbl.name = "CardTitle"
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		title_lbl.clip_text = true
		title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

		var subtitle_text: String = ("%s · %s" % [world_name, desc]) if not desc.is_empty() else world_name
		var sub_lbl := UIManager.make_label(card, subtitle_text, Rect2(34, 46, 272, 28), 14, Color("5c4431"))
		sub_lbl.name = "CardSubtitle"
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		sub_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		sub_lbl.clip_text = true
		sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

		var border := _make_active_border(card, "ActiveSceneBorder")
		_scene_cards[scene_id] = {
			"button": card,
			"title": title_lbl,
			"base_title": "%s · %s" % [scene_id, scene_name],
			"border": border,
		}


func _build_special_and_tools_column() -> void:
	var header := UIManager.make_label(self, "二、视角定位 · 特殊过场 · 状态辅助", Rect2(1264, 350, 460, 34), 22, Color("762c29"))
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.add_theme_font_override("font", UIManager.get_dialogue_font("important"))

	var scroll := ScrollContainer.new()
	scroll.name = "SpecialToolsScroll"
	scroll.position = Vector2(1264, 390)
	scroll.size = Vector2(460, 488)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	UIManager.apply_retro_scrollbar_theme(scroll)

	var vbox := VBoxContainer.new()
	vbox.name = "SpecialToolsList"
	vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(vbox)

	_add_section_caption(vbox, "当前场景快速横移（3024px 宽幅左/中/右定位）")
	var align_row := HBoxContainer.new()
	align_row.add_theme_constant_override("separation", 10)
	vbox.add_child(align_row)
	_align_buttons.clear()
	for pair: Array in [["left", "← 左端"], ["center", "居中"], ["right", "右端 →"]]:
		var btn := UIManager.make_button(align_row, String(pair[1]), Rect2(0, 0, 140, 44), _on_align_player.bind(String(pair[0])))
		btn.name = "AlignBtn_" + String(pair[0])
		btn.custom_minimum_size = Vector2(140, 44)
		btn.add_theme_font_size_override("font_size", 17)
		_tighten_button_margins(btn, 12)
		_align_buttons.append(btn)

	_add_section_caption(vbox, "特殊镜头 · 过场动画 · 结局界面直达")
	var special_grid := GridContainer.new()
	special_grid.name = "SpecialScenesGrid"
	special_grid.columns = 2
	special_grid.add_theme_constant_override("h_separation", 10)
	special_grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(special_grid)

	var special_entries: Array[Array] = [
		["SpecialSuspicionChaseBtn", "怀疑被杀结局(追击)", _on_jump_suspicion_chase],
		["SpecialSuspicionArchiveBtn", "怀疑被杀(渗血卷宗)", _on_jump_suspicion_archive],
		["SpecialDeathDemoBtn", "甜牛奶结局(Demo)", _on_jump_death_demo],
		["SpecialDeathD10Btn", "第十夜未破案结局", _on_jump_death_d10],
		["SpecialVictoryBtn", "真相查明通关结局", _on_jump_victory],
		["SpecialOpeningBtn", "开场五幕过场(S2)", _on_jump_opening_cutscene],
		["SpecialFlowerbedBtn", "花坛放大特写(S3)", _on_jump_flowerbed_closeup],
		["SpecialAccusationBtn", "指认真凶界面", _on_jump_accusation],
		["SpecialNotebookBtn", "手账 · 人物地图", _on_jump_diary_npc],
		["SpecialStartupBtn", "标题主菜单界面", UIManager.return_to_start_screen],
	]
	for item: Array in special_entries:
		var btn := UIManager.make_button(special_grid, String(item[1]), Rect2(0, 0, 216, 45), item[2] as Callable)
		btn.name = String(item[0])
		btn.custom_minimum_size = Vector2(216, 45)
		btn.add_theme_font_size_override("font_size", 17)
		_tighten_button_margins(btn, 14)

	_add_section_caption(vbox, "场景物件状态与调试资源")
	var tools_grid := GridContainer.new()
	tools_grid.name = "StateToolsGrid"
	tools_grid.columns = 2
	tools_grid.add_theme_constant_override("h_separation", 10)
	tools_grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(tools_grid)

	_monitor_btn = UIManager.make_button(tools_grid, "", Rect2(0, 0, 216, 45), _on_cycle_monitor_state)
	_monitor_btn.name = "CycleMonitorStateButton"
	_monitor_btn.custom_minimum_size = Vector2(216, 45)
	_monitor_btn.add_theme_font_size_override("font_size", 17)
	_tighten_button_margins(_monitor_btn, 14)

	_shop_stock_btn = UIManager.make_button(tools_grid, "", Rect2(0, 0, 216, 45), _on_toggle_shop_stock)
	_shop_stock_btn.name = "ToggleShopStockButton"
	_shop_stock_btn.custom_minimum_size = Vector2(216, 45)
	_shop_stock_btn.add_theme_font_size_override("font_size", 17)
	_tighten_button_margins(_shop_stock_btn, 14)

	var money_btn := UIManager.make_button(tools_grid, "零花钱 +50.00元", Rect2(0, 0, 216, 45), _on_grant_money)
	money_btn.name = "GrantMoneyButton"
	money_btn.custom_minimum_size = Vector2(216, 45)
	money_btn.add_theme_font_size_override("font_size", 17)
	_tighten_button_margins(money_btn, 14)

	var intel_btn := UIManager.make_button(tools_grid, "解锁全线索与人物", Rect2(0, 0, 216, 45), _on_unlock_all_intel)
	intel_btn.name = "UnlockAllIntelButton"
	intel_btn.custom_minimum_size = Vector2(216, 45)
	intel_btn.add_theme_font_size_override("font_size", 17)
	_tighten_button_margins(intel_btn, 14)


func _build_footer() -> void:
	var divider := ColorRect.new()
	divider.name = "FooterDivider"
	divider.position = Vector2(196, 886)
	divider.size = Vector2(1528, 2)
	divider.color = Color(0.518, 0.392, 0.255, 0.55)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(divider)

	var hint := UIManager.make_label(
		self,
		"快捷键：按 F1 或 ~ 键随时呼出/收起 GM 面板  ·  Esc 关闭  ·  切换天数/时段可实时预览昼夜、D4花坛损坏、D7暴雨与D10警戒线",
		Rect2(196, 896, 1240, 52),
		18,
		Color("5c4431")
	)
	hint.name = "FooterHintLabel"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var back_btn := UIManager.make_button(self, "返回当前画面", Rect2(1464, 896, 260, 54), UIManager.close_gm_panel)
	back_btn.name = "ReturnButton"


func _add_section_caption(parent: Node, text: String) -> Label:
	var lbl := UIManager.make_label(parent, text, Rect2(0, 0, 442, 26), 17, Color("5c4431"))
	lbl.custom_minimum_size = Vector2(442, 26)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return lbl


func _make_active_border(target: Control, node_name: String) -> Panel:
	var ring := Panel.new()
	ring.name = node_name
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.463, 0.173, 0.161, 0.12)
	style.border_color = Color("762c29")
	style.set_border_width_all(3)
	style.set_corner_radius_all(5)
	ring.add_theme_stylebox_override("panel", style)
	ring.hide()
	target.add_child(ring)
	return ring


func _tighten_button_margins(button: Button, margin_x: int) -> void:
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var existing: StyleBox = button.get_theme_stylebox(state)
		if existing != null:
			var dup: StyleBox = existing.duplicate()
			dup.content_margin_left = margin_x
			dup.content_margin_right = margin_x
			button.add_theme_stylebox_override(state, dup)


func _get_scene_catalog() -> Array:
	var configured: Array = GameConfig.get_gm_config().get("scenes", [])
	if not configured.is_empty():
		return configured
	var fallback: Array = []
	var world_map: Dictionary = GameConfig.config_data.get("world_scenes", {})
	var stamps: Dictionary = GameConfig.get_section("world_visual").get("transition", {}).get("location_stamps", {})
	for idx: int in range(13):
		var sid: String = "S%d" % idx
		if world_map.has(sid):
			fallback.append({
				"id": sid,
				"name": String(stamps.get(sid, sid)),
				"world": String(world_map[sid]),
				"spawn": "default",
				"desc": "",
			})
	return fallback


func _active_world_scene_id() -> String:
	if is_instance_valid(UIManager.main):
		var world: Node = UIManager.main.get("current_world") as Node
		if is_instance_valid(world):
			return String(world.get("scene_id"))
	return ""


func _active_or_saved_scene_id() -> String:
	var active: String = _active_world_scene_id()
	if not active.is_empty():
		return active
	return String(LoopSaveManager.get_flag("current_scene", "S0"))


func _refresh_state() -> void:
	var active_scene: String = _active_world_scene_id()
	var stamps: Dictionary = GameConfig.get_section("world_visual").get("transition", {}).get("location_stamps", {})
	var world_map: Dictionary = GameConfig.config_data.get("world_scenes", {})
	var loc_desc: String = "标题主菜单 (StartupScreen)"
	if not active_scene.is_empty():
		loc_desc = "%s · %s (%s)" % [active_scene, String(stamps.get(active_scene, active_scene)), String(world_map.get(active_scene, ""))]
	var period_str: String = "夜间" if TimeSystem.is_night_slot() else "白天"
	var weather_str: String = "暴雨" if TimeSystem.is_rain_day() else "晴朗"
	_status_label.text = "当前：%s   |   第 %d 天 · %s (时段 %d · %s · %s)   |   零花钱：%.2f 元" % [
		loc_desc,
		TimeSystem.current_day,
		GameConfig.get_slot_label(TimeSystem.current_slot),
		TimeSystem.current_slot,
		period_str,
		weather_str,
		LoopSaveManager.get_money(),
	]

	for day: int in _day_rings:
		(_day_rings[day] as Control).visible = (day == TimeSystem.current_day)
	for slot: int in _slot_rings:
		(_slot_rings[slot] as Control).visible = (slot == TimeSystem.current_slot)

	_suppress_forced_btn.text = "免强制事件：已开启" if UIManager.gm_suppress_forced_events else "免强制事件：已关闭"
	var lock_active: bool = UIManager.is_gm_demo_lock_active()
	_bypass_lock_btn.text = "Demo首日锁：生效中" if lock_active else "全10天解锁：已开启"

	for sid: String in _scene_cards:
		var entry: Dictionary = _scene_cards[sid]
		var is_current: bool = (sid == active_scene)
		(entry["border"] as Control).visible = is_current
		var title_lbl: Label = entry["title"] as Label
		title_lbl.text = ("[当前] " + String(entry["base_title"])) if is_current else String(entry["base_title"])
		title_lbl.add_theme_color_override("font_color", Color("762c29") if is_current else Color("30291f"))

	var in_world: bool = not active_scene.is_empty()
	for btn: Button in _align_buttons:
		btn.disabled = not in_world

	var mon_broken: bool = bool(LoopSaveManager.get_flag("monitor_broken", false))
	var mon_repaired: bool = bool(LoopSaveManager.get_flag("zhang_repaired_monitor", false))
	var mon_text: String = "监控：已修好" if (mon_repaired and not mon_broken) else ("监控：已损坏" if mon_broken else "监控：初始正常")
	_monitor_btn.text = mon_text

	var has_tape: bool = "item_cassette_player" in LoopSaveManager.get_inventory() or bool(LoopSaveManager.run_data.get("has_bought_tape", false))
	_shop_stock_btn.text = "磁带机：已售出" if has_tape else "磁带机：待售中"


func _refresh_live_world_visuals() -> void:
	if not is_instance_valid(UIManager.main):
		return
	var world: Node = UIManager.main.get("current_world") as Node
	if not is_instance_valid(world):
		return
	var rig: Node = world.get("visual_rig") as Node
	if is_instance_valid(rig) and rig.has_method("refresh_narrative"):
		rig.call("refresh_narrative")
	if world.has_method("refresh_showcase_state"):
		world.call("refresh_showcase_state")


func _on_select_day(day: int) -> void:
	UIManager.gm_set_time(day, TimeSystem.current_slot)
	_refresh_state()


func _on_select_slot(slot: int) -> void:
	UIManager.gm_set_time(TimeSystem.current_day, slot)
	_refresh_state()


func _on_reload_current_scene() -> void:
	var target: String = _active_or_saved_scene_id()
	UIManager.gm_jump_to_scene(target)


func _on_toggle_suppress_forced() -> void:
	UIManager.set_gm_suppress_forced_events(not UIManager.gm_suppress_forced_events)
	_refresh_state()


func _on_toggle_demo_lock() -> void:
	var currently_locked: bool = UIManager.is_gm_demo_lock_active()
	UIManager.set_gm_demo_lock_bypassed(currently_locked)
	_refresh_state()


func _on_jump_world_scene(scene_id: String, spawn_key: String) -> void:
	UIManager.gm_jump_to_scene(scene_id, spawn_key)


func _on_align_player(align: String) -> void:
	if UIManager.gm_move_player_in_world(align):
		UIManager.close_gm_panel()


func _on_cycle_monitor_state() -> void:
	var mon_broken: bool = bool(LoopSaveManager.get_flag("monitor_broken", false))
	var mon_repaired: bool = bool(LoopSaveManager.get_flag("zhang_repaired_monitor", false))
	if not mon_broken and not mon_repaired:
		LoopSaveManager.set_flag("monitor_broken", true)
		LoopSaveManager.set_flag("zhang_repaired_monitor", false)
	elif mon_broken:
		LoopSaveManager.set_flag("monitor_broken", false)
		LoopSaveManager.set_flag("zhang_repaired_monitor", true)
	else:
		LoopSaveManager.set_flag("monitor_broken", false)
		LoopSaveManager.set_flag("zhang_repaired_monitor", false)
	_refresh_live_world_visuals()
	_refresh_state()


func _on_toggle_shop_stock() -> void:
	var has_tape: bool = "item_cassette_player" in LoopSaveManager.get_inventory() or bool(LoopSaveManager.run_data.get("has_bought_tape", false))
	if has_tape:
		LoopSaveManager.run_data["has_bought_tape"] = false
		LoopSaveManager.consume_item("item_cassette_player")
	else:
		LoopSaveManager.run_data["has_bought_tape"] = true
		LoopSaveManager.grant_item("item_cassette_player")
	_refresh_live_world_visuals()
	_refresh_state()


func _on_grant_money() -> void:
	LoopSaveManager.add_money(50.0)
	_refresh_state()


func _on_unlock_all_intel() -> void:
	UIManager.gm_unlock_all_intel()
	_refresh_state()


func _on_jump_suspicion_chase() -> void:
	var target_night_slot: int = TimeSystem.current_slot if TimeSystem.is_night_slot() else 6
	UIManager.gm_jump_to_scene("S2", "S2", TimeSystem.current_day, target_night_slot, "suspicion_chase")


func _on_jump_suspicion_archive() -> void:
	var target_night_slot: int = TimeSystem.current_slot if TimeSystem.is_night_slot() else 6
	UIManager.gm_jump_to_scene("S2", "S2", TimeSystem.current_day, target_night_slot, "suspicion_archive")


func _on_jump_death_demo() -> void:
	UIManager.gm_jump_to_scene(_active_or_saved_scene_id(), "", -1, -1, "death_demo")


func _on_jump_death_d10() -> void:
	UIManager.gm_jump_to_scene(_active_or_saved_scene_id(), "", -1, -1, "death_d10")


func _on_jump_victory() -> void:
	UIManager.gm_jump_to_scene(_active_or_saved_scene_id(), "", -1, -1, "victory")


func _on_jump_opening_cutscene() -> void:
	UIManager.gm_jump_to_scene("S2", "S2", 1, 1, "opening_cutscene")


func _on_jump_flowerbed_closeup() -> void:
	UIManager.gm_jump_to_scene("S3", "S3", -1, -1, "flowerbed_closeup")


func _on_jump_accusation() -> void:
	UIManager.gm_jump_to_scene(_active_or_saved_scene_id(), "", -1, -1, "accusation")


func _on_jump_diary_npc() -> void:
	UIManager.gm_jump_to_scene(_active_or_saved_scene_id(), "", -1, -1, "diary_npc")
