extends Control

const BOARD_ART_PATH: String = "res://assets/ui/system_settings/bg_system_settings_board.png"
const CLOSE_BRASS_PATH: String = "res://assets/visual_polish/ui/btn_close_brass.png"
const CLOSE_FALLBACK_PATH: String = "res://assets/ui/widgets/btn_close.png"
const PIN_TACK_PATH: String = "res://assets/ui/atlas_slices/ui5/pin_brass_red_tack.png"
const ICON_TIME_PATH: String = "res://assets/ui/retro_pack/ico_time_cycle.png"
const ICON_EVENT_PATH: String = "res://assets/ui/retro_pack/icon_book_task.png"
const ICON_COINS_PATH: String = "res://assets/ui/retro_pack/ico_currency_coins.png"
const ICON_CLUE_PATH: String = "res://assets/ui/retro_pack/icon_book_clue.png"
const TOGGLE_ON_PATH: String = "res://assets/ui/atlas_slices/ui/toggle_copper_on.png"
const TOGGLE_OFF_PATH: String = "res://assets/ui/atlas_slices/ui/toggle_copper_off.png"

const BOARD_RECT := Rect2(117, 32, 1686, 1016)
const RIGHT_HOST_RECT := Rect2(544, 198, 1020, 684)

const COL_INK_DARK := Color("30291f")
const COL_INK_BODY := Color("4a3b2c")
const COL_INK_MUTED := Color("6d5742")
const COL_CINNABAR := Color("762c29")
const COL_CINNABAR_DEEP := Color("551d1b")
const COL_PARCHMENT := Color("f5e6c7")
const COL_PARCHMENT_DIM := Color("c6b295")
const COL_CARD_BG := Color("f5ecda")
const COL_CARD_HOVER := Color("fbf5e8")
const COL_CARD_PRESSED := Color("e6d6bc")
const COL_CARD_ACTIVE_BG := Color("f6e4db")
const COL_CARD_BORDER := Color("b79d78")
const COL_SLOT_PLAY_BG := Color("f0e2c3")
const COL_SLOT_NIGHT_BG := Color("e1dacb")
const COL_SLOT_NIGHT_BORDER := Color("8d8373")
const COL_SECTION_BG := Color(0.84, 0.76, 0.63, 0.38)
const COL_SECTION_BORDER := Color(0.65, 0.53, 0.39, 0.68)
const COL_BRASS_ACCENT := Color("9b7a4f")
const COL_VICTORY_ACCENT := Color("55723c")
const COL_FOCUS_RING := Color("a9dcdf")

const DAY_TAGS: Dictionary = {
	4: "花坛损",
	7: "暴雨",
	8: "监控修",
	10: "警戒",
}

const SLOT_TITLES: Dictionary = {
	1: "1 · 晨间",
	2: "2 · 上午",
	3: "3 · 午间",
	4: "4 · 午后",
	5: "5 · 玩耍",
	6: "6 · 夜间",
	7: "7 · 深夜",
}

var current_page: String = "time"

var _board: Control
var _right_host: Control
var _time_page: Control
var _event_page: Control
var _page_tabs: Dictionary = {}

var _status_label: Label
var _loc_value_label: Label
var _world_value_label: Label
var _time_value_label: Label
var _slot_range_label: Label
var _period_badge_panel: Panel
var _period_badge_label: Label
var _weather_badge_panel: Panel
var _weather_badge_label: Label
var _money_value_label: Label
var _resource_stats_label: Label

var _day_chips: Dictionary = {}
var _slot_chips: Dictionary = {}
var _scene_cards: Dictionary = {}
var _align_buttons: Array[Button] = []

var _suppress_forced_row: Dictionary = {}
var _bypass_lock_row: Dictionary = {}
var _monitor_row: Dictionary = {}
var _shop_stock_row: Dictionary = {}

var _toggle_on_tex: Texture2D
var _toggle_off_tex: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIManager.make_backdrop(self)

	_toggle_on_tex = load(TOGGLE_ON_PATH) as Texture2D if ResourceLoader.exists(TOGGLE_ON_PATH) else null
	_toggle_off_tex = load(TOGGLE_OFF_PATH) as Texture2D if ResourceLoader.exists(TOGGLE_OFF_PATH) else null

	_build_board_shell()
	_build_sidebar()
	_build_right_workspace()
	select_page("time", false)
	_refresh_state()

	var vp: Viewport = get_viewport()
	if vp != null and vp.gui_get_focus_owner() != null and not is_ancestor_of(vp.gui_get_focus_owner()):
		vp.gui_release_focus()


func _build_board_shell() -> void:
	_board = Control.new()
	_board.name = "GmClipboardBoard"
	_board.position = BOARD_RECT.position
	_board.size = BOARD_RECT.size
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_board)

	if ResourceLoader.exists(BOARD_ART_PATH):
		UIManager.make_texture(_board, BOARD_ART_PATH, Rect2(Vector2.ZERO, _board.size), "BoardArt")
	else:
		var popup_tex: String = UIManager.skin_path("popup_panel", "res://assets/ui/retro_pack/panel_confirm_popup.png")
		var popup_margins: Vector4 = UIManager.skin_margins("popup_panel", Vector4(12, 20, 12, 18))
		var popup_scale: float = 1.0 if UIManager.has_skin_asset("popup_panel") else 2.5
		UIManager.make_nine_patch(_board, popup_tex, Rect2(Vector2.ZERO, _board.size), popup_margins, popup_scale)

	var close_tex: String = CLOSE_BRASS_PATH if ResourceLoader.exists(CLOSE_BRASS_PATH) else CLOSE_FALLBACK_PATH
	var close_btn := UIManager.make_button(self, "", Rect2(1636, 74, 112, 48), UIManager.close_gm_panel, close_tex)
	close_btn.name = "CloseButton"
	close_btn.tooltip_text = "关闭 GM 面板 (Esc)"


func _build_sidebar() -> void:
	var sidebar := Control.new()
	sidebar.name = "LeftSidebar"
	sidebar.position = Vector2(104, 144)
	sidebar.size = Vector2(270, 728)
	sidebar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(sidebar)

	var title := UIManager.make_label(sidebar, "GM 调试台", Rect2(0, 8, 270, 40), 30, COL_PARCHMENT)
	title.name = "GmTitleLabel"
	title.add_theme_font_override("font", UIManager.get_dialogue_font("important"))

	var subtitle := UIManager.make_label(sidebar, "快捷指令 · 分页控制台", Rect2(0, 48, 270, 24), 15, COL_PARCHMENT_DIM)
	subtitle.name = "GmSubtitleLabel"

	var top_rule := ColorRect.new()
	top_rule.position = Vector2(22, 82)
	top_rule.size = Vector2(226, 2)
	top_rule.color = Color(0.72, 0.56, 0.35, 0.55)
	top_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sidebar.add_child(top_rule)

	var time_tab := _create_nav_tab(sidebar, "TabTimeButton", "time", "时 间", "天数 · 时段 · 场景直达", ICON_TIME_PATH, Rect2(6, 102, 258, 82))
	var event_tab := _create_nav_tab(sidebar, "TabEventButton", "event", "事 件", "过场 · 结局 · 规则状态", ICON_EVENT_PATH, Rect2(6, 196, 258, 82))
	time_tab.focus_neighbor_bottom = time_tab.get_path_to(event_tab)
	time_tab.focus_next = time_tab.focus_neighbor_bottom
	event_tab.focus_neighbor_top = event_tab.get_path_to(time_tab)
	event_tab.focus_previous = event_tab.focus_neighbor_top

	_build_sidebar_status_card(sidebar, Rect2(6, 302, 258, 272))

	var back_btn := UIManager.make_button(sidebar, "返回当前画面", Rect2(8, 594, 254, 68), UIManager.close_gm_panel)
	back_btn.name = "ReturnButton"
	back_btn.add_theme_font_size_override("font_size", 21)

	var hint := UIManager.make_label(sidebar, "F1 / ~ 呼出或收起  ·  Esc 关闭", Rect2(0, 672, 270, 44), 14, Color("b49e81"))
	hint.name = "FooterHintLabel"


func _create_nav_tab(parent: Node, node_name: String, page_key: String, label_text: String, sub_text: String, icon_path: String, bounds: Rect2) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.position = bounds.position
	btn.size = bounds.size
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(select_page.bind(page_key, true))
	parent.add_child(btn)

	var stripe := ColorRect.new()
	stripe.name = "ActiveStripe"
	stripe.position = Vector2(3, 10)
	stripe.size = Vector2(4, bounds.size.y - 20)
	stripe.color = COL_CINNABAR
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(stripe)

	var icon_node: TextureRect = null
	if ResourceLoader.exists(icon_path):
		icon_node = UIManager.make_texture(btn, icon_path, Rect2(18, 23, 36, 36), "TabIcon")
		icon_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	var title_lbl := UIManager.make_label(btn, label_text, Rect2(66, 14, 152, 30), 23, COL_PARCHMENT)
	title_lbl.name = "TabTitle"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_lbl.add_theme_font_override("font", UIManager.get_dialogue_font("important"))

	var sub_lbl := UIManager.make_label(btn, sub_text, Rect2(66, 46, 178, 22), 13, COL_PARCHMENT_DIM)
	sub_lbl.name = "TabSubtitle"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	sub_lbl.clip_text = true

	var pin_node: TextureRect = null
	if ResourceLoader.exists(PIN_TACK_PATH):
		pin_node = UIManager.make_texture(btn, PIN_TACK_PATH, Rect2(bounds.size.x - 32, 10, 24, 24), "ActivePin")

	_page_tabs[page_key] = {
		"button": btn,
		"stripe": stripe,
		"icon": icon_node,
		"title": title_lbl,
		"sub": sub_lbl,
		"pin": pin_node,
	}
	return btn


func _build_sidebar_status_card(parent: Node, bounds: Rect2) -> void:
	var card := Panel.new()
	card.name = "StatusSummaryCard"
	card.position = bounds.position
	card.size = bounds.size
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.08, 0.065, 0.66)
	style.border_color = Color(0.54, 0.42, 0.28, 0.62)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	card.add_theme_stylebox_override("panel", style)
	parent.add_child(card)

	var caption := UIManager.make_label(card, "当前状态", Rect2(16, 12, 226, 22), 15, Color("d4b27c"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.add_theme_font_override("font", UIManager.get_dialogue_font("important"))

	var sep := ColorRect.new()
	sep.position = Vector2(16, 40)
	sep.size = Vector2(226, 1)
	sep.color = Color(0.65, 0.50, 0.32, 0.40)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(sep)

	var loc_cap := UIManager.make_label(card, "所在场景", Rect2(16, 50, 226, 18), 13, Color("a58f74"))
	loc_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	_loc_value_label = UIManager.make_label(card, "", Rect2(16, 68, 226, 26), 17, COL_PARCHMENT)
	_loc_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_loc_value_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_loc_value_label.clip_text = true
	_loc_value_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	_world_value_label = UIManager.make_label(card, "", Rect2(16, 94, 226, 20), 13, Color("baa588"))
	_world_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_world_value_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_world_value_label.clip_text = true
	_world_value_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	var time_cap := UIManager.make_label(card, "当前时间", Rect2(16, 124, 226, 18), 13, Color("a58f74"))
	time_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	_time_value_label = UIManager.make_label(card, "", Rect2(16, 142, 226, 26), 17, COL_PARCHMENT)
	_time_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	_slot_range_label = UIManager.make_label(card, "", Rect2(16, 168, 226, 20), 13, Color("baa588"))
	_slot_range_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var period_pair := _make_status_badge(card, Rect2(16, 198, 108, 26))
	_period_badge_panel = period_pair["panel"] as Panel
	_period_badge_label = period_pair["label"] as Label

	var weather_pair := _make_status_badge(card, Rect2(134, 198, 108, 26))
	_weather_badge_panel = weather_pair["panel"] as Panel
	_weather_badge_label = weather_pair["label"] as Label

	_money_value_label = UIManager.make_label(card, "", Rect2(16, 234, 226, 24), 16, Color("ecd093"))
	_money_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	_status_label = Label.new()
	_status_label.name = "GmStatusSummaryLabel"
	_status_label.visible = false
	card.add_child(_status_label)


func _make_status_badge(parent: Node, bounds: Rect2) -> Dictionary:
	var panel := Panel.new()
	panel.position = bounds.position
	panel.size = bounds.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)

	var lbl := UIManager.make_label(panel, "", Rect2(Vector2.ZERO, bounds.size), 13, COL_PARCHMENT)
	return {"panel": panel, "label": lbl}


func _build_right_workspace() -> void:
	_right_host = Control.new()
	_right_host.name = "RightPageHost"
	_right_host.position = RIGHT_HOST_RECT.position
	_right_host.size = RIGHT_HOST_RECT.size
	_right_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(_right_host)

	_build_time_page()
	_build_event_page()


func _build_page_header(parent: Node, title_text: String, subtitle_text: String) -> void:
	var title := UIManager.make_label(parent, title_text, Rect2(0, 0, 850, 34), 27, COL_INK_DARK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_override("font", UIManager.get_dialogue_font("important"))

	var sub := UIManager.make_label(parent, subtitle_text, Rect2(0, 34, 850, 22), 15, COL_INK_MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var rule := ColorRect.new()
	rule.position = Vector2(0, 60)
	rule.size = Vector2(856, 2)
	rule.color = Color(COL_CINNABAR.r, COL_CINNABAR.g, COL_CINNABAR.b, 0.72)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rule)


func _build_time_page() -> void:
	_time_page = Control.new()
	_time_page.name = "TimePage"
	_time_page.size = _right_host.size
	_time_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_host.add_child(_time_page)

	_build_page_header(_time_page, "时间与场景", "切换天数与时段可实时预览昼夜、D4 花坛损坏、D7 暴雨与 D10 警戒线")

	var time_card := _make_section_panel(_time_page, "TimeControlCard", Rect2(0, 80, 1020, 174))

	var day_lbl := UIManager.make_label(time_card, "天数", Rect2(16, 13, 58, 58), 19, COL_INK_BODY)
	day_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	day_lbl.add_theme_font_override("font", UIManager.get_dialogue_font("important"))

	for day: int in range(1, 11):
		var btn := Button.new()
		btn.name = "DayBtn_%d" % day
		btn.position = Vector2(82 + (day - 1) * 93, 13)
		btn.size = Vector2(85, 58)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(_on_select_day.bind(day))
		time_card.add_child(btn)

		var tag: String = String(DAY_TAGS.get(day, ""))
		var main_lbl: Label
		var tag_lbl: Label = null
		if tag.is_empty():
			main_lbl = UIManager.make_label(btn, "D%d" % day, Rect2(0, 0, 85, 58), 20, COL_INK_DARK)
		else:
			main_lbl = UIManager.make_label(btn, "D%d" % day, Rect2(0, 5, 85, 25), 19, COL_INK_DARK)
			tag_lbl = UIManager.make_label(btn, tag, Rect2(0, 30, 85, 22), 13, COL_CINNABAR)

		btn.tooltip_text = ("第 %d 天 · %s" % [day, tag]) if not tag.is_empty() else ("第 %d 天" % day)
		_day_chips[day] = {
			"button": btn,
			"main": main_lbl,
			"tag": tag_lbl,
		}

	var mid_sep := ColorRect.new()
	mid_sep.position = Vector2(16, 84)
	mid_sep.size = Vector2(988, 1)
	mid_sep.color = Color(0.64, 0.52, 0.38, 0.45)
	mid_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_card.add_child(mid_sep)

	var slot_lbl := UIManager.make_label(time_card, "时段", Rect2(16, 97, 58, 62), 19, COL_INK_BODY)
	slot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	slot_lbl.add_theme_font_override("font", UIManager.get_dialogue_font("important"))

	for slot: int in range(1, 8):
		var btn := Button.new()
		btn.name = "SlotBtn_%d" % slot
		btn.position = Vector2(82 + (slot - 1) * 133, 97)
		btn.size = Vector2(125, 62)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(_on_select_slot.bind(slot))
		time_card.add_child(btn)

		var title_text: String = String(SLOT_TITLES.get(slot, "时段 %d" % slot))
		var range_text: String = GameConfig.get_slot_label(slot)
		var main_lbl := UIManager.make_label(btn, title_text, Rect2(4, 7, 117, 26), 17, COL_INK_DARK)
		var range_lbl := UIManager.make_label(btn, range_text, Rect2(4, 34, 117, 20), 12, COL_INK_MUTED)
		btn.tooltip_text = "%s (%s)" % [title_text, range_text]
		_slot_chips[slot] = {
			"button": btn,
			"main": main_lbl,
			"range": range_lbl,
			"slot": slot,
		}

	# Scene section header & inline camera alignment / reload toolbar
	var scene_hdr := UIManager.make_label(_time_page, "场景直达", Rect2(0, 270, 100, 30), 20, COL_CINNABAR)
	scene_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	scene_hdr.add_theme_font_override("font", UIManager.get_dialogue_font("important"))

	var scene_sub := UIManager.make_label(_time_page, "13 个逻辑场景 · 无视门禁点击即达", Rect2(96, 274, 360, 24), 14, COL_INK_MUTED)
	scene_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var align_cap := UIManager.make_label(_time_page, "视角定位", Rect2(506, 273, 72, 24), 14, COL_INK_MUTED)
	align_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_align_buttons.clear()
	var align_specs: Array[Array] = [
		["left", "← 左端", Rect2(586, 268, 86, 34)],
		["center", "居中", Rect2(678, 268, 72, 34)],
		["right", "右端 →", Rect2(756, 268, 86, 34)],
	]
	for spec: Array in align_specs:
		var abtn := _make_pill_button(_time_page, "AlignBtn_" + String(spec[0]), String(spec[1]), spec[2] as Rect2, _on_align_player.bind(String(spec[0])))
		abtn.tooltip_text = "快速将主角定位至当前宽幅场景" + String(spec[1])
		_align_buttons.append(abtn)

	var tool_sep := ColorRect.new()
	tool_sep.position = Vector2(854, 274)
	tool_sep.size = Vector2(1, 22)
	tool_sep.color = Color(0.64, 0.52, 0.38, 0.65)
	tool_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_time_page.add_child(tool_sep)

	var reload_btn := _make_pill_button(_time_page, "ReloadCurrentSceneButton", "重载当前场景", Rect2(868, 268, 152, 34), _on_reload_current_scene)
	reload_btn.tooltip_text = "重新加载当前所在场景并刷新表现"

	var grid := GridContainer.new()
	grid.name = "WorldSceneGrid"
	grid.position = Vector2(0, 314)
	grid.size = Vector2(1020, 364)
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	_time_page.add_child(grid)

	for entry: Variant in _get_scene_catalog():
		if not entry is Dictionary:
			continue
		var info: Dictionary = entry as Dictionary
		var scene_id: String = String(info.get("id", "S0"))
		var scene_name: String = String(info.get("name", scene_id))
		var world_name: String = String(info.get("world", ""))
		var spawn_key: String = String(info.get("spawn", "default"))
		var desc: String = String(info.get("desc", ""))

		var card := Button.new()
		card.name = "SceneBtn_" + scene_id
		card.custom_minimum_size = Vector2(332, 64)
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.pressed.connect(_on_jump_world_scene.bind(scene_id, spawn_key))
		card.tooltip_text = "%s · %s (%s)\n%s" % [scene_id, scene_name, world_name, desc]
		grid.add_child(card)

		var accent := ColorRect.new()
		accent.name = "CardAccent"
		accent.position = Vector2(2, 8)
		accent.size = Vector2(4, 48)
		accent.color = COL_BRASS_ACCENT
		accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(accent)

		var code_badge := Panel.new()
		code_badge.name = "SceneCodeBadge"
		code_badge.position = Vector2(14, 10)
		code_badge.size = Vector2(44, 24)
		code_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(code_badge)

		var code_lbl := UIManager.make_label(code_badge, scene_id, Rect2(0, 0, 44, 24), 14, COL_INK_BODY)
		code_lbl.name = "SceneCodeLabel"

		var title_lbl := UIManager.make_label(card, scene_name, Rect2(66, 8, 206, 28), 18, COL_INK_DARK)
		title_lbl.name = "CardTitle"
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		title_lbl.clip_text = true
		title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

		var current_badge := Panel.new()
		current_badge.name = "CurrentBadge"
		current_badge.position = Vector2(276, 11)
		current_badge.size = Vector2(46, 22)
		current_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cur_style := StyleBoxFlat.new()
		cur_style.bg_color = COL_CINNABAR
		cur_style.set_corner_radius_all(4)
		current_badge.add_theme_stylebox_override("panel", cur_style)
		current_badge.hide()
		card.add_child(current_badge)
		UIManager.make_label(current_badge, "当前", Rect2(0, 0, 46, 22), 12, COL_PARCHMENT)

		var sub_text: String = desc if not desc.is_empty() else world_name
		var sub_lbl := UIManager.make_label(card, sub_text, Rect2(14, 38, 306, 20), 13, COL_INK_MUTED)
		sub_lbl.name = "CardSubtitle"
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		sub_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		sub_lbl.clip_text = true
		sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

		_scene_cards[scene_id] = {
			"button": card,
			"accent": accent,
			"code_badge": code_badge,
			"code_label": code_lbl,
			"title": title_lbl,
			"current_badge": current_badge,
		}


func _build_event_page() -> void:
	_event_page = Control.new()
	_event_page.name = "EventPage"
	_event_page.size = _right_host.size
	_event_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event_page.hide()
	_right_host.add_child(_event_page)

	_build_page_header(_event_page, "事件与状态", "直达结局演出与特殊镜头 · 切换剧情规则开关与调试资源")

	# Section 1: Ending events
	var end_hdr := UIManager.make_label(_event_page, "结局事件", Rect2(0, 74, 100, 26), 19, COL_CINNABAR)
	end_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	end_hdr.add_theme_font_override("font", UIManager.get_dialogue_font("important"))

	var end_sub := UIManager.make_label(_event_page, "点击直接触发对应结局演出或结算画面", Rect2(96, 77, 420, 22), 14, COL_INK_MUTED)
	end_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var ending_grid := GridContainer.new()
	ending_grid.name = "EndingEventsGrid"
	ending_grid.position = Vector2(0, 106)
	ending_grid.size = Vector2(1020, 128)
	ending_grid.columns = 3
	ending_grid.add_theme_constant_override("h_separation", 12)
	ending_grid.add_theme_constant_override("v_separation", 10)
	_event_page.add_child(ending_grid)

	var ending_entries: Array[Array] = [
		["SpecialSuspicionChaseBtn", "怀疑被杀 · 完整追击", "S2 夜景警告与追击过场", COL_CINNABAR, _on_jump_suspicion_chase],
		["SpecialSuspicionArchiveBtn", "怀疑被杀 · 渗血卷宗", "直达二阶段卷宗盖章结算", COL_CINNABAR, _on_jump_suspicion_archive],
		["SpecialDeathDemoBtn", "甜牛奶结局（Demo）", "Demo 体验收束死亡结局", COL_CINNABAR, _on_jump_death_demo],
		["SpecialDeathD10Btn", "第十夜未破案结局", "D10 轮回未破案结算", COL_CINNABAR, _on_jump_death_d10],
		["SpecialVictoryBtn", "真相查明 · 通关结局", "补齐核心条件并直接结算", COL_VICTORY_ACCENT, _on_jump_victory],
	]
	for item: Array in ending_entries:
		_make_event_action_card(ending_grid, String(item[0]), String(item[1]), String(item[2]), item[3] as Color, item[4] as Callable)

	# Section 2: Special cutscenes & UI views
	var view_hdr := UIManager.make_label(_event_page, "特殊镜头与界面", Rect2(0, 250, 160, 26), 19, COL_CINNABAR)
	view_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	view_hdr.add_theme_font_override("font", UIManager.get_dialogue_font("important"))

	var view_sub := UIManager.make_label(_event_page, "快速预览开场演出、场景特写或功能界面", Rect2(154, 253, 420, 22), 14, COL_INK_MUTED)
	view_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var special_grid := GridContainer.new()
	special_grid.name = "SpecialScenesGrid"
	special_grid.position = Vector2(0, 282)
	special_grid.size = Vector2(1020, 128)
	special_grid.columns = 3
	special_grid.add_theme_constant_override("h_separation", 12)
	special_grid.add_theme_constant_override("v_separation", 10)
	_event_page.add_child(special_grid)

	var special_entries: Array[Array] = [
		["SpecialOpeningBtn", "开场五幕过场", "切入 S2 · D1 晨间开篇", COL_BRASS_ACCENT, _on_jump_opening_cutscene],
		["SpecialFlowerbedBtn", "花坛放大特写", "切入 S3 花坛细节检视", COL_BRASS_ACCENT, _on_jump_flowerbed_closeup],
		["SpecialAccusationBtn", "指认真凶界面", "解锁情报并打开指认页", COL_BRASS_ACCENT, _on_jump_accusation],
		["SpecialNotebookBtn", "手账 · 人物地图", "直接打开日记本人物页", COL_BRASS_ACCENT, _on_jump_diary_npc],
		["SpecialStartupBtn", "标题主菜单", "退出当前局返回开始界面", Color("6f5d4b"), UIManager.return_to_start_screen],
	]
	for item: Array in special_entries:
		_make_event_action_card(special_grid, String(item[0]), String(item[1]), String(item[2]), item[3] as Color, item[4] as Callable)

	# Section 3: Rules/World State switches (left) & Quick Debug Resources (right)
	var rules_panel := _make_section_panel(_event_page, "EventRulesPanel", Rect2(0, 428, 566, 248))
	var rules_hdr := UIManager.make_label(rules_panel, "剧情规则与世界状态", Rect2(16, 12, 320, 24), 18, COL_INK_BODY)
	rules_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	rules_hdr.add_theme_font_override("font", UIManager.get_dialogue_font("important"))

	_suppress_forced_row = _make_toggle_row(rules_panel, "SuppressForcedButton", "免强制事件", "跳过强制剧情弹窗，便于自由看景", Rect2(14, 46, 538, 42), _on_toggle_suppress_forced)
	_bypass_lock_row = _make_toggle_row(rules_panel, "BypassDemoLockButton", "全 10 天解锁", "解除 Demo 首日锁限制", Rect2(14, 96, 538, 42), _on_toggle_demo_lock)
	_monitor_row = _make_state_row(rules_panel, "CycleMonitorStateButton", "小卖部监控状态", "点击循环切换", Rect2(14, 146, 538, 42), _on_cycle_monitor_state)
	_shop_stock_row = _make_state_row(rules_panel, "ToggleShopStockButton", "二手店磁带机", "点击切换库存", Rect2(14, 196, 538, 42), _on_toggle_shop_stock)

	var res_panel := _make_section_panel(_event_page, "DebugResourcesPanel", Rect2(582, 428, 438, 248))
	var res_hdr := UIManager.make_label(res_panel, "快捷调试资源", Rect2(16, 12, 320, 24), 18, COL_INK_BODY)
	res_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	res_hdr.add_theme_font_override("font", UIManager.get_dialogue_font("important"))

	var stats_box := Panel.new()
	stats_box.position = Vector2(16, 46)
	stats_box.size = Vector2(406, 42)
	stats_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stats_style := StyleBoxFlat.new()
	stats_style.bg_color = Color("f2e7d2")
	stats_style.border_color = Color("bfa682")
	stats_style.set_border_width_all(1)
	stats_style.set_corner_radius_all(6)
	stats_box.add_theme_stylebox_override("panel", stats_style)
	res_panel.add_child(stats_box)

	_resource_stats_label = UIManager.make_label(stats_box, "", Rect2(10, 0, 386, 42), 14, COL_INK_BODY)
	_resource_stats_label.name = "DebugResourceStatsLabel"

	_make_resource_action_card(res_panel, "GrantMoneyButton", ICON_COINS_PATH, "零花钱 +50.00 元", "立即增加 50 元，可用于购买磁带机", Rect2(16, 102, 406, 62), _on_grant_money)
	_make_resource_action_card(res_panel, "UnlockAllIntelButton", ICON_CLUE_PATH, "解锁全部线索与人物", "一键解锁全部线索卡片与人物名录", Rect2(16, 174, 406, 62), _on_unlock_all_intel)


func _make_section_panel(parent: Node, node_name: String, bounds: Rect2) -> Panel:
	var panel := Panel.new()
	panel.name = node_name
	panel.position = bounds.position
	panel.size = bounds.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = COL_SECTION_BG
	style.border_color = COL_SECTION_BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel


func _make_pill_button(parent: Node, node_name: String, text: String, bounds: Rect2, action: Callable) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = text
	btn.position = bounds.position
	btn.size = bounds.size
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 15)
	_apply_flat_button_theme(btn, Color("efe3cc"), Color("faf3e3"), Color("dfcfb2"), Color(0.86, 0.80, 0.71, 0.65), Color("a78c68"), COL_CINNABAR, 6)
	btn.add_theme_color_override("font_color", COL_INK_DARK)
	btn.add_theme_color_override("font_hover_color", COL_CINNABAR)
	btn.add_theme_color_override("font_pressed_color", COL_INK_DARK)
	btn.add_theme_color_override("font_focus_color", COL_INK_DARK)
	btn.add_theme_color_override("font_disabled_color", Color("9a8b78"))
	btn.pressed.connect(action)
	parent.add_child(btn)
	return btn


func _make_event_action_card(parent: Node, node_name: String, title_text: String, sub_text: String, accent_color: Color, action: Callable) -> Button:
	var card := Button.new()
	card.name = node_name
	card.custom_minimum_size = Vector2(332, 58)
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_flat_button_theme(card, COL_CARD_BG, COL_CARD_HOVER, COL_CARD_PRESSED, COL_CARD_BG, COL_CARD_BORDER, accent_color, 6)
	card.pressed.connect(action)
	parent.add_child(card)

	var accent := ColorRect.new()
	accent.position = Vector2(2, 8)
	accent.size = Vector2(4, 42)
	accent.color = accent_color
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(accent)

	var title_lbl := UIManager.make_label(card, title_text, Rect2(16, 7, 304, 24), 17, COL_INK_DARK)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	title_lbl.clip_text = true
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	var sub_lbl := UIManager.make_label(card, sub_text, Rect2(16, 33, 304, 18), 13, COL_INK_MUTED)
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	sub_lbl.clip_text = true
	sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return card


func _make_toggle_row(parent: Node, node_name: String, title_text: String, hint_text: String, bounds: Rect2, action: Callable) -> Dictionary:
	var btn := Button.new()
	btn.name = node_name
	btn.position = bounds.position
	btn.size = bounds.size
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_flat_button_theme(btn, COL_CARD_BG, COL_CARD_HOVER, COL_CARD_PRESSED, COL_CARD_BG, COL_CARD_BORDER, COL_CINNABAR, 6)
	btn.pressed.connect(action)
	parent.add_child(btn)

	var title_lbl := UIManager.make_label(btn, title_text, Rect2(14, 0, 122, bounds.size.y), 16, COL_INK_DARK)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var hint_lbl := UIManager.make_label(btn, hint_text, Rect2(138, 0, 260, bounds.size.y), 13, COL_INK_MUTED)
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	hint_lbl.clip_text = true
	hint_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	var toggle_icon: TextureRect = null
	if _toggle_off_tex != null:
		toggle_icon = TextureRect.new()
		toggle_icon.name = "ToggleIcon"
		toggle_icon.texture = _toggle_off_tex
		toggle_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		toggle_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		toggle_icon.position = Vector2(406, 9)
		toggle_icon.size = Vector2(48, 24)
		toggle_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(toggle_icon)

	var state_lbl := UIManager.make_label(btn, "", Rect2(458, 0, 70, bounds.size.y), 14, COL_INK_BODY)
	state_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	return {
		"button": btn,
		"icon": toggle_icon,
		"state": state_lbl,
	}


func _make_state_row(parent: Node, node_name: String, title_text: String, hint_text: String, bounds: Rect2, action: Callable) -> Dictionary:
	var btn := Button.new()
	btn.name = node_name
	btn.position = bounds.position
	btn.size = bounds.size
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_flat_button_theme(btn, COL_CARD_BG, COL_CARD_HOVER, COL_CARD_PRESSED, COL_CARD_BG, COL_CARD_BORDER, COL_CINNABAR, 6)
	btn.pressed.connect(action)
	parent.add_child(btn)

	var title_lbl := UIManager.make_label(btn, title_text, Rect2(14, 0, 144, bounds.size.y), 16, COL_INK_DARK)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var hint_lbl := UIManager.make_label(btn, hint_text, Rect2(158, 0, 232, bounds.size.y), 13, COL_INK_MUTED)
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var badge_panel := Panel.new()
	badge_panel.name = "StateBadge"
	badge_panel.position = Vector2(416, 8)
	badge_panel.size = Vector2(108, 26)
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(badge_panel)

	var state_lbl := UIManager.make_label(badge_panel, "", Rect2(0, 0, 108, 26), 13, COL_INK_DARK)

	return {
		"button": btn,
		"badge": badge_panel,
		"state": state_lbl,
	}


func _make_resource_action_card(parent: Node, node_name: String, icon_path: String, title_text: String, sub_text: String, bounds: Rect2, action: Callable) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.position = bounds.position
	btn.size = bounds.size
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_flat_button_theme(btn, COL_CARD_BG, COL_CARD_HOVER, COL_CARD_PRESSED, COL_CARD_BG, COL_CARD_BORDER, COL_CINNABAR, 6)
	btn.pressed.connect(action)
	parent.add_child(btn)

	if ResourceLoader.exists(icon_path):
		var icon := UIManager.make_texture(btn, icon_path, Rect2(16, 13, 36, 36), "ActionIcon")
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	var title_lbl := UIManager.make_label(btn, title_text, Rect2(64, 9, 328, 24), 17, COL_INK_DARK)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var sub_lbl := UIManager.make_label(btn, sub_text, Rect2(64, 35, 328, 18), 13, COL_INK_MUTED)
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return btn


func _apply_flat_button_theme(btn: Button, normal_bg: Color, hover_bg: Color, pressed_bg: Color, disabled_bg: Color, border_color: Color, hover_border: Color, radius: int, border_width: int = 1, focus_border: Color = COL_FOCUS_RING) -> void:
	var states: Dictionary = {
		"normal": {"bg": normal_bg, "border": border_color, "width": border_width},
		"hover": {"bg": hover_bg, "border": hover_border, "width": border_width},
		"pressed": {"bg": pressed_bg, "border": hover_border, "width": border_width},
		"disabled": {"bg": disabled_bg, "border": Color(border_color.r, border_color.g, border_color.b, 0.45), "width": 1},
		"focus": {"bg": hover_bg, "border": focus_border, "width": 2},
	}
	for state_name: String in states:
		var cfg: Dictionary = states[state_name]
		var box := StyleBoxFlat.new()
		box.bg_color = cfg["bg"] as Color
		box.border_color = cfg["border"] as Color
		box.set_border_width_all(int(cfg["width"]))
		box.set_corner_radius_all(radius)
		btn.add_theme_stylebox_override(state_name, box)


func select_page(page_key: String, animate: bool = true) -> void:
	var target: String = "event" if page_key == "event" else "time"
	var changed: bool = target != current_page
	current_page = target
	if _time_page == null or _event_page == null:
		return

	_time_page.visible = (current_page == "time")
	_event_page.visible = (current_page == "event")
	var active_page: Control = _time_page if current_page == "time" else _event_page
	if animate and changed and UIManager.ui_motion_enabled():
		active_page.modulate.a = 0.0
		var tween := create_tween().bind_node(active_page)
		tween.tween_property(active_page, "modulate:a", 1.0, 0.12)
	else:
		active_page.modulate.a = 1.0

	_refresh_nav_tabs()


func _refresh_nav_tabs() -> void:
	for key: String in _page_tabs:
		var data: Dictionary = _page_tabs[key]
		var active: bool = (key == current_page)
		var btn: Button = data["button"] as Button
		if active:
			_apply_flat_button_theme(btn, Color("ecdec4"), Color("f3e7d1"), Color("e2d1b2"), Color("ecdec4"), Color("c69b5a"), Color("d9b06e"), 8, 2, Color("d9b06e"))
		else:
			_apply_flat_button_theme(btn, Color(0.23, 0.165, 0.13, 0.80), Color(0.32, 0.23, 0.175, 0.90), Color(0.18, 0.13, 0.10, 0.90), Color(0.20, 0.15, 0.12, 0.60), Color(0.49, 0.37, 0.25, 0.65), Color(0.75, 0.59, 0.37, 0.85), 8, 1)

		(data["stripe"] as Control).visible = active
		(data["title"] as Label).add_theme_color_override("font_color", COL_INK_DARK if active else COL_PARCHMENT)
		(data["sub"] as Label).add_theme_color_override("font_color", COL_INK_MUTED if active else Color("b49e81"))
		var pin_node: TextureRect = data["pin"] as TextureRect
		if pin_node != null:
			pin_node.visible = active
		var icon_node: TextureRect = data["icon"] as TextureRect
		if icon_node != null:
			icon_node.modulate = Color.WHITE if active else Color(0.88, 0.82, 0.74, 0.90)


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


func _set_badge_style(panel: Panel, label: Label, text: String, bg: Color, border: Color, text_color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	panel.add_theme_stylebox_override("panel", style)
	label.text = text
	label.add_theme_color_override("font_color", text_color)


func _refresh_state() -> void:
	var active_scene: String = _active_world_scene_id()
	var stamps: Dictionary = GameConfig.get_section("world_visual").get("transition", {}).get("location_stamps", {})
	var world_map: Dictionary = GameConfig.config_data.get("world_scenes", {})

	var is_night: bool = TimeSystem.is_night_slot()
	var is_rain: bool = TimeSystem.is_rain_day()
	var period_str: String = "夜间" if is_night else "白天"
	var weather_str: String = "暴雨" if is_rain else "晴朗"
	var slot_range: String = GameConfig.get_slot_label(TimeSystem.current_slot)
	var money: float = LoopSaveManager.get_money()

	var loc_desc: String = "标题主菜单 (StartupScreen)"
	if not active_scene.is_empty():
		var scene_title: String = String(stamps.get(active_scene, active_scene))
		var world_kind: String = String(world_map.get(active_scene, ""))
		loc_desc = "%s · %s (%s)" % [active_scene, scene_title, world_kind]
		_loc_value_label.text = "%s · %s" % [active_scene, scene_title]
		_world_value_label.text = world_kind
	else:
		_loc_value_label.text = "标题主菜单"
		_world_value_label.text = "StartupScreen"

	_time_value_label.text = "第 %d 天 · 时段 %d" % [TimeSystem.current_day, TimeSystem.current_slot]
	_slot_range_label.text = slot_range
	_money_value_label.text = "零花钱：%.2f 元" % money

	if is_night:
		_set_badge_style(_period_badge_panel, _period_badge_label, "夜间时段", Color(0.18, 0.22, 0.30, 0.85), Color(0.45, 0.54, 0.68, 0.75), Color("d5e2f5"))
	else:
		_set_badge_style(_period_badge_panel, _period_badge_label, "白天时段", Color(0.42, 0.31, 0.16, 0.78), Color(0.76, 0.60, 0.34, 0.75), COL_PARCHMENT)

	if is_rain:
		_set_badge_style(_weather_badge_panel, _weather_badge_label, "D7 暴雨", Color(0.17, 0.26, 0.34, 0.85), Color(0.44, 0.63, 0.76, 0.78), Color("cce7f7"))
	else:
		_set_badge_style(_weather_badge_panel, _weather_badge_label, "晴朗天气", Color(0.32, 0.24, 0.17, 0.75), Color(0.60, 0.48, 0.33, 0.65), Color("e9d7b9"))

	_status_label.text = "当前：%s   |   第 %d 天 · %s (时段 %d · %s · %s)   |   零花钱：%.2f 元" % [
		loc_desc,
		TimeSystem.current_day,
		slot_range,
		TimeSystem.current_slot,
		period_str,
		weather_str,
		money,
	]

	# Refresh Day chips
	for day: int in _day_chips:
		var chip: Dictionary = _day_chips[day]
		var active: bool = (day == TimeSystem.current_day)
		var btn: Button = chip["button"] as Button
		var main_lbl: Label = chip["main"] as Label
		var tag_lbl: Label = chip["tag"] as Label
		if active:
			_apply_flat_button_theme(btn, COL_CINNABAR, Color("8a3430"), COL_CINNABAR_DEEP, COL_CINNABAR, COL_CINNABAR_DEEP, COL_CINNABAR_DEEP, 6, 2)
			main_lbl.add_theme_color_override("font_color", COL_PARCHMENT)
			if tag_lbl != null:
				tag_lbl.add_theme_color_override("font_color", Color("f4d7a8"))
		else:
			_apply_flat_button_theme(btn, COL_CARD_BG, COL_CARD_HOVER, COL_CARD_PRESSED, COL_CARD_BG, COL_CARD_BORDER, COL_CINNABAR, 6, 1)
			main_lbl.add_theme_color_override("font_color", COL_INK_DARK)
			if tag_lbl != null:
				tag_lbl.add_theme_color_override("font_color", COL_CINNABAR)

	# Refresh Slot chips
	for slot: int in _slot_chips:
		var chip: Dictionary = _slot_chips[slot]
		var active: bool = (slot == TimeSystem.current_slot)
		var btn: Button = chip["button"] as Button
		var main_lbl: Label = chip["main"] as Label
		var range_lbl: Label = chip["range"] as Label
		if active:
			_apply_flat_button_theme(btn, COL_CINNABAR, Color("8a3430"), COL_CINNABAR_DEEP, COL_CINNABAR, COL_CINNABAR_DEEP, COL_CINNABAR_DEEP, 6, 2)
			main_lbl.add_theme_color_override("font_color", COL_PARCHMENT)
			range_lbl.add_theme_color_override("font_color", Color("ebd2ac"))
		else:
			var idle_bg: Color = COL_SLOT_NIGHT_BG if slot >= 6 else (COL_SLOT_PLAY_BG if slot == 5 else COL_CARD_BG)
			var idle_border: Color = COL_SLOT_NIGHT_BORDER if slot >= 6 else COL_CARD_BORDER
			_apply_flat_button_theme(btn, idle_bg, COL_CARD_HOVER, COL_CARD_PRESSED, idle_bg, idle_border, COL_CINNABAR, 6, 1)
			main_lbl.add_theme_color_override("font_color", COL_INK_DARK)
			range_lbl.add_theme_color_override("font_color", COL_INK_MUTED)

	# Refresh World Scene cards
	for sid: String in _scene_cards:
		var entry: Dictionary = _scene_cards[sid]
		var is_current: bool = (sid == active_scene)
		var btn: Button = entry["button"] as Button
		var accent: ColorRect = entry["accent"] as ColorRect
		var code_badge: Panel = entry["code_badge"] as Panel
		var code_lbl: Label = entry["code_label"] as Label
		var title_lbl: Label = entry["title"] as Label
		var current_badge: Control = entry["current_badge"] as Control

		if is_current:
			_apply_flat_button_theme(btn, COL_CARD_ACTIVE_BG, Color("faece4"), Color("eed6ca"), COL_CARD_ACTIVE_BG, COL_CINNABAR, COL_CINNABAR, 6, 2)
			accent.position.x = 3
			accent.color = COL_CINNABAR
			_set_badge_style(code_badge, code_lbl, sid, COL_CINNABAR, COL_CINNABAR_DEEP, COL_PARCHMENT)
			title_lbl.add_theme_color_override("font_color", COL_CINNABAR)
		else:
			_apply_flat_button_theme(btn, COL_CARD_BG, COL_CARD_HOVER, COL_CARD_PRESSED, COL_CARD_BG, COL_CARD_BORDER, COL_CINNABAR, 6, 1)
			accent.position.x = 2
			accent.color = COL_BRASS_ACCENT
			_set_badge_style(code_badge, code_lbl, sid, Color("e7d8bc"), Color("c4ab86"), COL_INK_BODY)
			title_lbl.add_theme_color_override("font_color", COL_INK_DARK)
		current_badge.visible = is_current

	var in_world: bool = not active_scene.is_empty()
	for btn: Button in _align_buttons:
		btn.disabled = not in_world

	# Refresh Event page toggles & state badges
	_update_toggle_row(_suppress_forced_row, UIManager.gm_suppress_forced_events, "已开启", "已关闭")
	var lock_active: bool = UIManager.is_gm_demo_lock_active()
	_update_toggle_row(_bypass_lock_row, not lock_active, "已解锁", "首日锁")

	var mon_broken: bool = bool(LoopSaveManager.get_flag("monitor_broken", false))
	var mon_repaired: bool = bool(LoopSaveManager.get_flag("zhang_repaired_monitor", false))
	if mon_repaired and not mon_broken:
		_set_badge_style(_monitor_row["badge"] as Panel, _monitor_row["state"] as Label, "已修好", Color("dce8cf"), Color("78945e"), Color("344d22"))
	elif mon_broken:
		_set_badge_style(_monitor_row["badge"] as Panel, _monitor_row["state"] as Label, "已损坏", Color("f2d6d2"), Color("b05a54"), Color("762c29"))
	else:
		_set_badge_style(_monitor_row["badge"] as Panel, _monitor_row["state"] as Label, "初始正常", Color("e8dac0"), Color("b59b75"), COL_INK_BODY)

	var has_tape: bool = "item_cassette_player" in LoopSaveManager.get_inventory() or bool(LoopSaveManager.run_data.get("has_bought_tape", false))
	if has_tape:
		_set_badge_style(_shop_stock_row["badge"] as Panel, _shop_stock_row["state"] as Label, "已售出", Color("dce8cf"), Color("78945e"), Color("344d22"))
	else:
		_set_badge_style(_shop_stock_row["badge"] as Panel, _shop_stock_row["state"] as Label, "待售中", Color("e8dac0"), Color("b59b75"), COL_INK_BODY)

	var unlocked_clues: int = ClueManager.get_unlocked_clues().size()
	var total_clues: int = ClueManager.clues_by_id.size()
	var met_npcs: int = 0
	for npc_id: String in NpcManager.npcs_by_id:
		if NpcManager.is_npc_met(npc_id):
			met_npcs += 1
	var total_npcs: int = NpcManager.npcs_by_id.size()
	_resource_stats_label.text = "零花钱：%.2f 元   ·   线索：%d/%d   ·   人物：%d/%d" % [
		money,
		unlocked_clues,
		total_clues,
		met_npcs,
		total_npcs,
	]


func _update_toggle_row(row: Dictionary, is_on: bool, on_text: String, off_text: String) -> void:
	var icon: TextureRect = row["icon"] as TextureRect
	if icon != null:
		icon.texture = _toggle_on_tex if is_on else _toggle_off_tex
	var state_lbl: Label = row["state"] as Label
	state_lbl.text = on_text if is_on else off_text
	state_lbl.add_theme_color_override("font_color", COL_CINNABAR if is_on else COL_INK_MUTED)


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
