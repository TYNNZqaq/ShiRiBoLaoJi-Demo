extends Control

var current_subtab: String = "audio"
var uses_formal_background: bool = false
var host_context: String = "ingame"
var close_handler: Callable = Callable()
var _config: Dictionary
var _assets: Dictionary
var _texts: Dictionary
var _board: Control
var _audio: Control
var _display: Control
var _close_button: Button
var _return_title_button: Button
var _quit_button: Button
var _resume_button: Button
var _nav_buttons: Array[Button] = []
var _tabs: Dictionary = {}
var _rows: Dictionary = {}
var _light_buttons := {}
var _hint: Label
var _mode_buttons: Dictionary = {}


func _ready() -> void:
	_config = GameConfig.get_section("system_settings")
	_assets = _config.get("assets", {})
	_texts = _config.get("texts", {})
	UIManager.make_backdrop(self)
	_board = _container(self, "SettingsBoard", _rect("board"))
	var background: String = String(_assets.get("board_bg", ""))
	uses_formal_background = not background.is_empty() and ResourceLoader.exists(background)
	if uses_formal_background:
		UIManager.make_texture(_board, background, Rect2(Vector2.ZERO, _board.size), "BoardArt")
	else:
		var art: NinePatchRect = UIManager.make_nine_patch(_board, String(_assets["fallback_board_bg"]), Rect2(Vector2.ZERO, _board.size), Vector4(48, 64, 48, 52))
		art.name = "BoardArt"
		UIManager.make_texture(_board, String(_assets["fallback_page_liner"]), _rect("fallback_liner"), "FallbackPageLiner")
		_line(_board, "BindingDivider", _rect("binding_divider"), Color("5c4431"))
	_close_button = UIManager.make_button(self, "", _rect("close"), _request_close, String(_assets["close_button"]))
	_close_button.name = "CloseButton"
	_build_navigation()
	_sync_host_texts()
	_build_tabs()
	_build_audio()
	_build_display()
	SystemSettings.settings_changed.connect(_refresh)
	select_subtab(current_subtab)
	_refresh(SystemSettings.get_snapshot())
	(_board.find_child("NavSettingsButton", true, false) as Button).grab_focus()


func _exit_tree() -> void:
	if SystemSettings.settings_changed.is_connected(_refresh):
		SystemSettings.settings_changed.disconnect(_refresh)


func configure_host(context: String, on_close: Callable = Callable()) -> void:
	host_context = context
	close_handler = on_close
	_sync_host_texts()


func _resume_text() -> String:
	if host_context == "startup":
		return String(_texts.get("nav_resume_startup", _texts.get("nav_resume", "返回标题")))
	return String(_texts.get("nav_resume", "返回游戏"))


func _sync_host_texts() -> void:
	if _texts.is_empty():
		return
	var resume_label: String = _resume_text()
	var show_ingame_actions: bool = host_context != "startup"
	if _close_button != null:
		_close_button.tooltip_text = resume_label
	if _resume_button != null:
		_resume_button.text = resume_label
	if _return_title_button != null:
		_return_title_button.visible = show_ingame_actions
		_return_title_button.disabled = not show_ingame_actions
	if _quit_button != null:
		_quit_button.visible = show_ingame_actions
		_quit_button.disabled = not show_ingame_actions
	_rebuild_nav_focus()


func _request_close() -> void:
	if close_handler.is_valid():
		close_handler.call()
	else:
		UIManager.close_top()


func _return_to_start() -> void:
	if host_context == "startup":
		return
	UIManager.return_to_start_screen()


func _quit_game() -> void:
	if host_context == "startup":
		return
	UIManager.quit_game()


func _rect(key: String) -> Rect2:
	var values: Array = _config.get("layout", {})[key]
	return Rect2(float(values[0]), float(values[1]), float(values[2]), float(values[3]))


func _container(parent: Node, node_name: String, bounds: Rect2) -> Control:
	var node: Control = Control.new()
	node.name = node_name
	node.position = bounds.position
	node.size = bounds.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


func _line(parent: Node, node_name: String, bounds: Rect2, color: Color) -> void:
	var line: ColorRect = ColorRect.new()
	line.name = node_name
	line.position = bounds.position
	line.size = bounds.size
	line.color = color
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


func _button(parent: Node, node_name: String, text: String, bounds: Rect2, action: Callable) -> Button:
	var button: Button = UIManager.make_button(parent, text, bounds, action)
	button.name = node_name
	return button


func _build_navigation() -> void:
	var column: Control = _container(_board, "PrimaryNavColumn", Rect2(Vector2.ZERO, _board.size))
	_nav_buttons.clear()
	_nav_buttons.append(_button(column, "NavSettingsButton", String(_texts["nav_settings"]), _rect("nav_settings"), func() -> void: select_subtab(current_subtab)))
	_nav_buttons.append(_button(column, "NavSaveButton", String(_texts["nav_save"]), _rect("nav_save"), func() -> void: UIManager.toast(String(_texts["save_unimplemented_toast"]), self)))
	_nav_buttons.append(_button(column, "NavLoadButton", String(_texts["nav_load"]), _rect("nav_load"), func() -> void: UIManager.toast(String(_texts["load_unimplemented_toast"]), self)))
	_return_title_button = _button(column, "NavReturnTitleButton", String(_texts.get("nav_return_title", "回到开始")), _rect("nav_return_title"), _return_to_start)
	_nav_buttons.append(_return_title_button)
	_quit_button = _button(column, "NavQuitGameButton", String(_texts.get("nav_quit", "退出游戏")), _rect("nav_quit"), _quit_game)
	_nav_buttons.append(_quit_button)
	_resume_button = _button(column, "NavResumeButton", _resume_text(), _rect("nav_resume"), _request_close)
	_nav_buttons.append(_resume_button)
	UIManager.make_texture(_nav_buttons[0], String(_assets["slider_knob"]), Rect2(6, 25, 28, 28), "ActivePin")
	_rebuild_nav_focus()


func _rebuild_nav_focus() -> void:
	var active_buttons: Array[Button] = []
	for button: Button in _nav_buttons:
		if is_instance_valid(button) and button.visible:
			active_buttons.append(button)
	for i: int in range(active_buttons.size()):
		var prev_button: Button = active_buttons[posmod(i - 1, active_buttons.size())]
		var next_button: Button = active_buttons[(i + 1) % active_buttons.size()]
		active_buttons[i].focus_neighbor_top = active_buttons[i].get_path_to(prev_button)
		active_buttons[i].focus_previous = active_buttons[i].focus_neighbor_top
		active_buttons[i].focus_neighbor_bottom = active_buttons[i].get_path_to(next_button)
		active_buttons[i].focus_next = active_buttons[i].focus_neighbor_bottom


func _build_tabs() -> void:
	var bar: Control = _container(_board, "SecondaryTabBar", Rect2(Vector2.ZERO, _board.size))
	for key: String in ["audio", "display"]:
		var button: Button = UIManager.make_button(bar, String(_texts["tab_" + key]), _rect("tab_" + key), select_subtab.bind(key), UIManager.skin_path("bookmark_idle", "res://assets/ui/retro_pack/tab_dual_right.png"))
		button.name = "TabAudioButton" if key == "audio" else "TabDisplayButton"
		_tabs[key] = button
	_line(bar, "SubtabDivider", _rect("subtab_divider"), Color("762c29"))


func select_subtab(subtab: String) -> void:
	current_subtab = "display" if subtab == "display" else "audio"
	if _audio == null or _display == null:
		return
	_audio.visible = current_subtab == "audio"
	_display.visible = current_subtab == "display"
	for key: String in _tabs:
		var button: Button = _tabs[key]
		var active: bool = key == current_subtab
		var texture: Texture2D = load(UIManager.skin_path("bookmark_active" if active else "bookmark_idle", "res://assets/ui/retro_pack/tab_dual_left.png" if active else "res://assets/ui/retro_pack/tab_dual_right.png")) as Texture2D
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			var style: StyleBoxTexture = button.get_theme_stylebox(state).duplicate() as StyleBoxTexture
			if style != null:
				style.texture = texture
				button.add_theme_stylebox_override(state, style)
		button.position.y = _rect("tab_" + key).position.y - (4.0 if active else 0.0)
		button.modulate = Color.WHITE if active else Color(0.76, 0.70, 0.62)


func _build_audio() -> void:
	_audio = _container(_board, "AudioSubPanel", Rect2(Vector2.ZERO, _board.size))
	_volume_row("master", "Master", _rect("master_row"))
	_volume_row("sfx", "Sfx", _rect("sfx_row"))


func _volume_row(key: String, prefix: String, bounds: Rect2) -> void:
	var row: Control = _container(_audio, prefix + "VolumeRow", bounds)
	UIManager.make_skin_layer(row, "choice_strip", "res://assets/ui/retro_pack/bar_clue_strip.png", _rect("row_strip"), "RowPaper")
	UIManager.make_label(row, String(_texts[key + "_volume"]), _rect("volume_label"), 26, Color("30291f"))
	var minus: Button = _button(row, prefix + "MinusButton", String(_texts["volume_minus"]), _rect("volume_minus"), _step_volume.bind(key, -1.0))
	var plus: Button = _button(row, prefix + "PlusButton", String(_texts["volume_plus"]), _rect("volume_plus"), _step_volume.bind(key, 1.0))
	for button: Button in [minus, plus]:
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			var style: StyleBox = button.get_theme_stylebox(state).duplicate() as StyleBox
			style.content_margin_left = 4
			style.content_margin_right = 4
			button.add_theme_stylebox_override(state, style)
	var track: Control = _container(row, prefix + "Track", _rect("volume_track"))
	UIManager.make_texture(track, String(_assets["slider_track"]), Rect2(Vector2.ZERO, track.size), prefix + "TrackArt")
	var clip: Control = _container(track, prefix + "FillClip", Rect2(8, 14, 324, 10))
	clip.clip_contents = true
	UIManager.make_texture(clip, String(_assets["slider_fill"]), Rect2(0, 0, 324, 10), prefix + "FillArt")
	var knob: TextureRect = UIManager.make_texture(track, String(_assets["slider_knob"]), Rect2(0, 7, 28, 28), prefix + "Knob")
	var slider: HSlider = HSlider.new()
	slider.name = prefix + "Slider"
	slider.size = track.size
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for style: String in ["slider", "grabber_area", "grabber_area_highlight"]:
		slider.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	var gradient: Gradient = Gradient.new()
	gradient.colors = PackedColorArray([Color.TRANSPARENT, Color.TRANSPARENT])
	var invisible: GradientTexture2D = GradientTexture2D.new()
	invisible.gradient = gradient
	invisible.width = 28
	invisible.height = 28
	for icon: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		slider.add_theme_icon_override(icon, invisible)
	track.add_child(slider)
	slider.value_changed.connect(func(value: float) -> void:
		if key == "master":
			SystemSettings.set_master_volume(value / 100.0)
		else:
			SystemSettings.set_sfx_volume(value / 100.0)
	)
	var label: Label = UIManager.make_label(row, "", _rect("volume_value"), 24, Color("30291f"))
	label.name = prefix + "ValueLabel"
	_rows[key] = {"slider": slider, "clip": clip, "knob": knob, "label": label}


func _step_volume(key: String, direction: float) -> void:
	var step: float = float(_config.get("volume_step", 0.05)) * direction
	if key == "master":
		SystemSettings.set_master_volume(SystemSettings.get_master_volume() + step)
	else:
		SystemSettings.set_sfx_volume(SystemSettings.get_sfx_volume() + step)


func _build_display() -> void:
	_display = _container(_board, "DisplaySubPanel", Rect2(Vector2.ZERO, _board.size))
	var row: Control = _container(_display, "DisplayModeRow", _rect("display_row"))
	UIManager.make_skin_layer(row, "choice_strip", "res://assets/ui/retro_pack/bar_clue_strip.png", _rect("row_strip"), "RowPaper")
	UIManager.make_label(row, String(_texts["display_mode"]), _rect("volume_label"), 26, Color("30291f"))
	for key: String in ["windowed", "fullscreen"]:
		var button: Button = _button(row, "WindowedModeButton" if key == "windowed" else "FullscreenModeButton", "      " + String(_texts["mode_" + key]), _rect("mode_" + key), SystemSettings.set_window_mode.bind(key))
		var indicator: TextureRect = UIManager.make_texture(button, String(_assets["toggle_off"]), Rect2(12, 24, 60, 30), "ModeIndicator")
		_mode_buttons[key] = {"button": button, "indicator": indicator}
	var grid := [[_mode_buttons.windowed.button,_mode_buttons.fullscreen.button]]
	for field in ["lighting","flicker"]:
		var strip := _container(_display,field.capitalize()+"Row",_rect(field+"_row"))
		UIManager.make_skin_layer(strip,"choice_strip","res://assets/ui/retro_pack/bar_clue_strip.png",_rect("row_strip"),"RowPaper")
		UIManager.make_label(strip,_texts[field],_rect("volume_label"),26,Color("30291f"))
		var keys := ["high","medium","low"] if field=="lighting" else ["standard","reduced"]
		var buttons := []
		for key in keys:
			var action := SystemSettings.set_lighting_quality.bind(key) if field=="lighting" else SystemSettings.set_reduce_flicker.bind(key=="reduced")
			var box := Rect2(178+buttons.size()*194,2,180,82) if field=="lighting" else _rect("mode_windowed" if key=="standard" else "mode_fullscreen")
			var button := _button(strip,key.capitalize()+"Button","      "+_texts[key],box,action)
			var icon := UIManager.make_texture(button,_assets.toggle_off,Rect2(12,24,60,30),"ModeIndicator")
			_light_buttons[key] = icon
			buttons.append(button)
		grid.append(buttons)
	for y in grid.size():
		var line: Array = grid[y]
		for x in line.size():
			var b: Button = line[x]
			b.focus_neighbor_left = b.get_path_to(line[x-1])
			b.focus_neighbor_right = b.get_path_to(line[(x+1)%line.size()])
			b.focus_neighbor_top = b.get_path_to(_tabs.display if y==0 else grid[y-1][mini(x,grid[y-1].size()-1)])
			b.focus_neighbor_bottom = b.get_path_to(_tabs.display if y==2 else grid[y+1][mini(x,grid[y+1].size()-1)])
	_tabs.display.focus_neighbor_bottom = _tabs.display.get_path_to(grid[0][0])
	_hint = UIManager.make_label(_display,"",_rect("display_hint"),21,Color("5c4431"))
	_hint.name = "DisplayHintLabel"


func _refresh(_snapshot: Dictionary) -> void:
	var quality := SystemSettings.get_lighting_quality()
	var reduced := SystemSettings.get_reduce_flicker()
	_hint.text = _texts.display_hint % [_texts[quality],_texts.calm_hint if reduced else _texts.normal_hint]
	for key in _light_buttons:
		var selected: bool = key==quality or key==("reduced" if reduced else "standard")
		var icon: TextureRect = _light_buttons[key]
		icon.texture = load(_assets.toggle_on if selected else _assets.toggle_off)
		icon.set_meta("active",selected)
		icon.get_parent().modulate = Color.WHITE if selected else Color(.76,.70,.62)
	for key: String in _rows:
		var row: Dictionary = _rows[key]
		var value: float = SystemSettings.get_master_volume() if key == "master" else SystemSettings.get_sfx_volume()
		(row["slider"] as HSlider).set_value_no_signal(value * 100.0)
		(row["clip"] as Control).size.x = 324.0 * value
		(row["knob"] as Control).position.x = 312.0 * value
		(row["label"] as Label).text = String(_texts["volume_value_format"]) % roundi(value * 100.0)
	for key: String in _mode_buttons:
		var active: bool = key == SystemSettings.get_window_mode()
		var data: Dictionary = _mode_buttons[key]
		(data["indicator"] as TextureRect).texture = load(String(_assets["toggle_on" if active else "toggle_off"])) as Texture2D
		(data["indicator"] as TextureRect).set_meta("active", active)
		(data["button"] as Button).modulate = Color.WHITE if active else Color(0.76, 0.70, 0.62)
