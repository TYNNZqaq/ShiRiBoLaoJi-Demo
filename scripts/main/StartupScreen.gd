extends Control

signal intro_phase_changed(phase_index: int)

enum Phase { WARM_BLACK, AUTHOR, FLY_PERCH, NIGHT_FALL, DAWN_TITLE, MENU }

const MAIN_SCENE: String = "res://scenes/main/Main.tscn"
const STARTUP_ASSETS: String = "res://assets/ui/startup/"
const METAL_BUTTON: String = "res://assets/ui/retro_pack/btn_metal_plate.png"
const READABILITY_ALPHA: float = 0.255
const SPRITE_SCALE: float = 5.0 / 6.0
const SPRITE_CELL_SIZE: int = 256
const SHRIKE_FRAME_COUNT: int = 6

var phase: Phase = Phase.WARM_BLACK
var lighting_fx
var bg_pan: float = 0.0
var fg_pan: float = 120.0
var _settings: Dictionary = {}
var _shrike_point_canvas: Vector2 = Vector2.ZERO
var _intro_tween: Tween
var _skip_tween: Tween
var _exit_tween: Tween
var _menu_tween: Tween
var _skipping: bool = false
var _transitioning: bool = false
var _author_credit: Label
var _bottom_author: Label
var _save_summary: Label
var _skip_hint: Label
var _continue_button: Button
var _new_game_button: Button
var _menu_buttons: Array[Button] = []
var _last_menu_focus: Control

@onready var _world: Control = $WorldBackdrop
@onready var _day: TextureRect = $WorldBackdrop/DayStreet
@onready var _night: TextureRect = $WorldBackdrop/NightStreet
@onready var _dim: ColorRect = $WorldBackdrop/ReadabilityDim
@onready var _foreground: TextureRect = $WorldBackdrop/ForegroundPoles
@onready var _shrike: AnimatedSprite2D = $WorldBackdrop/ShrikeSprite
@onready var _corpse: TextureRect = $WorldBackdrop/DayStreet/ShrikeCorpse
@onready var _title: Control = $TitleLayer
@onready var _logo: TextureRect = $TitleLayer/TitleLogo
@onready var _thread: Line2D = $TitleLayer/RedThreadLine
@onready var _menu: Control = $MenuLayer
@onready var _author_card: Control = $AuthorCardLayer
@onready var _emblem: TextureRect = $AuthorCardLayer/AuthorEmblem
@onready var _modal_layer: Control = $ModalLayer
@onready var _fade: ColorRect = $FadeOverlay


func _ready() -> void:
	theme = UIManager.ui_theme
	_settings = GameConfig.get_section("startup")
	_build_ui()
	var visuals := GameConfig.get_section("world_visual")
	if visuals.lighting_v2.enabled and OS.get_environment("SHRIKE_LIGHTING")!="off":
		lighting_fx = preload("res://scripts/main/StartupLightingFX.gd").new()
		_world.add_child(lighting_fx)
		_world.move_child(lighting_fx,_dim.get_index()+1)
		lighting_fx.build(visuals)
	LoopSaveManager.save_loaded.connect(_refresh_save_menu)
	LoopSaveManager.loop_restarted.connect(_on_loop_restarted)
	_refresh_save_menu()
	_set_pan(float(_settings["bg_pan_start"]))
	_play_intro()


func _build_ui() -> void:
	_day.texture = load("res://assets/scenes/building_a_day.png") as Texture2D
	_night.texture = load("res://assets/scenes/building_a_night.png") as Texture2D
	_foreground.texture = load(STARTUP_ASSETS + "title_foreground_poles.png") as Texture2D
	_corpse.texture = load(STARTUP_ASSETS + "shrike_corpse.png") as Texture2D
	_corpse.position = _config_vector("corpse_screen_origin") + Vector2(float(_settings["bg_pan_end"]), 0.0)
	_corpse.size = _config_vector("corpse_display_size")
	_build_shrike_frames()
	_emblem.texture = load(STARTUP_ASSETS + "author_emblem.png") as Texture2D
	var logo_path: String = STARTUP_ASSETS + "title_shiri_logo.png"
	if ResourceLoader.exists(logo_path):
		_logo.texture = load(logo_path) as Texture2D
	else:
		_logo.hide()
		var fallback: Label = UIManager.make_label(_title, String(_settings["game_title"]), Rect2(24, 56, 896, 252), 66, Color("f5e6c7"))
		fallback.name = "TitleFallback"
		fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		fallback.add_theme_font_override("font", UIManager.get_dialogue_font("important"))
	_author_credit = UIManager.make_label(_author_card, String(_settings["author_credit"]), Rect2(360, 725, 1200, 68), 44, Color("f5e6c7"))
	_author_credit.name = "AuthorCreditLabel"
	_author_credit.modulate.a = 0.0
	_bottom_author = UIManager.make_label(_title, String(_settings["author_credit"]), Rect2(75, 990, 760, 48), 28, Color("d8c5a3"))
	_bottom_author.name = "BottomAuthorLabel"
	_bottom_author.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_bottom_author.hide()
	_save_summary = UIManager.make_label(_menu, "", Rect2(1395, 412, 495, 40), 21, Color("f4e4c1"))
	_save_summary.name = "SaveSummaryLabel"
	_save_summary.autowrap_mode = TextServer.AUTOWRAP_OFF
	_skip_hint = UIManager.make_label(self, String(_settings["skip_hint"]), Rect2(1420, 1004, 430, 42), 22, Color("d8c5a3"))
	_skip_hint.name = "SkipHintLabel"
	_skip_hint.hide()
	move_child(_skip_hint, _modal_layer.get_index())
	var labels: Dictionary = _settings["menu"]
	var container: Control = $MenuLayer/MenuContainer
	_continue_button = UIManager.make_button(container, String(labels["continue"]), Rect2(1455, 458, 375, 84), _continue_game, METAL_BUTTON)
	_continue_button.name = "ContinueButton"
	_new_game_button = UIManager.make_button(container, String(labels["new_game"]), Rect2(1455, 562, 375, 84), _request_new_game, METAL_BUTTON)
	_new_game_button.name = "NewGameButton"
	var settings_button: Button = UIManager.make_button(container, String(labels.get("settings", "系统设置")), Rect2(1455, 666, 375, 84), _show_settings, METAL_BUTTON)
	settings_button.name = "SettingsButton"
	var controls: Button = UIManager.make_button(container, String(labels["controls"]), Rect2(1455, 770, 375, 84), _show_controls, METAL_BUTTON)
	controls.name = "ControlsInfoButton"
	var quit_button: Button = UIManager.make_button(container, String(labels["quit"]), Rect2(1455, 874, 375, 84), _quit_game, METAL_BUTTON)
	quit_button.name = "QuitButton"
	if GameConfig.is_gm_enabled() and bool(GameConfig.get_gm_config().get("show_startup_button", true)):
		var gm_button: Button = UIManager.make_button(_menu, "GM 跳转", Rect2(1748, 24, 146, 48), UIManager.open_gm_panel, METAL_BUTTON)
		gm_button.name = "GmJumpButton"
		gm_button.add_theme_font_size_override("font_size", 20)
		gm_button.tooltip_text = "打开 GM 场景调试台 (F1 / ~)"
	_menu_buttons = [_continue_button, _new_game_button, settings_button, controls, quit_button]
	for index: int in range(_menu_buttons.size()):
		var button: Button = _menu_buttons[index]
		var previous: Button = _menu_buttons[posmod(index - 1, _menu_buttons.size())]
		var next: Button = _menu_buttons[(index + 1) % _menu_buttons.size()]
		button.focus_neighbor_top = button.get_path_to(previous)
		button.focus_previous = button.focus_neighbor_top
		button.focus_neighbor_bottom = button.get_path_to(next)
		button.focus_next = button.focus_neighbor_bottom


func _play_intro() -> void:
	_set_phase(Phase.WARM_BLACK)
	_intro_tween = create_tween()
	_intro_tween.tween_property(_fade, "color:a", 0.0, float(_settings["intro_fade_in_sec"]))
	_intro_tween.tween_callback(_begin_author_card)
	_intro_tween.tween_property(_emblem, "modulate:a", 1.0, float(_settings["author_fade_in_sec"]))
	_intro_tween.parallel().tween_property(_author_credit, "modulate:a", 1.0, float(_settings["author_fade_in_sec"]))
	_intro_tween.tween_interval(float(_settings["author_hold_sec"]))
	_intro_tween.tween_property(_emblem, "modulate:a", 0.0, float(_settings["author_fade_out_sec"]))
	_intro_tween.parallel().tween_property(_author_credit, "modulate:a", 0.0, float(_settings["author_fade_out_sec"]))
	_intro_tween.tween_callback(_begin_fly_perch)
	_intro_tween.tween_method(_set_flight_progress, 0.0, 1.0, float(_settings["flight_duration_sec"]))
	_intro_tween.parallel().tween_property(_world, "modulate:a", 1.0, float(_settings["world_fade_in_sec"]))
	_intro_tween.tween_callback(_begin_landing)
	_intro_tween.tween_method(_set_landing_progress, 0.0, 1.0, float(_settings["landing_duration_sec"]))
	_intro_tween.tween_callback(_hold_perch)
	_intro_tween.tween_interval(float(_settings["perch_hold_day_sec"]))
	_intro_tween.tween_method(_set_night_progress, 0.0, 1.0, float(_settings["night_fade_sec"]))
	_intro_tween.tween_callback(_begin_night_fall)
	_intro_tween.tween_interval(float(_settings["stiffen_sec"]))
	_intro_tween.tween_callback(_begin_release)
	_intro_tween.tween_method(_set_release_progress, 0.0, 1.0, float(_settings["release_sec"]))
	_intro_tween.tween_callback(_begin_fall)
	var fall_sec: float = float(_settings["fall_duration_sec"])
	var blackout_sec: float = minf(float(_settings["blackout_fade_sec"]), fall_sec)
	_intro_tween.tween_method(_set_fall_progress, 0.0, 1.0, fall_sec)
	_intro_tween.parallel().tween_property(_fade, "color:a", 1.0, blackout_sec).set_delay(fall_sec - blackout_sec)
	_intro_tween.tween_interval(float(_settings["blackout_hold_sec"]))
	_intro_tween.tween_callback(_begin_dawn_title)
	_intro_tween.tween_method(_set_night_progress, 1.0, 0.0, float(_settings["dawn_fade_sec"]))
	_intro_tween.parallel().tween_property(_fade, "color:a", 0.0, float(_settings["dawn_blackout_fade_sec"]))
	_intro_tween.parallel().tween_property(_title, "modulate:a", 1.0, float(_settings["title_fade_sec"]))
	_intro_tween.parallel().tween_method(_set_thread_progress, 0.0, 1.0, float(_settings["title_fade_sec"]))
	_intro_tween.tween_callback(_enter_menu)


func _begin_author_card() -> void:
	_skip_hint.show()
	_set_phase(Phase.AUTHOR)


func _build_shrike_frames() -> void:
	var frames: SpriteFrames = SpriteFrames.new()
	frames.remove_animation("default")
	var sheet: Texture2D = load(STARTUP_ASSETS + "shrike_anim_sheet.png") as Texture2D
	_add_shrike_animation(frames, sheet, "fly_loop", 0, float(_settings["fly_fps"]), true)
	_add_shrike_animation(frames, sheet, "land_perch", 1, float(_settings["landing_fps"]), false)
	_add_shrike_animation(frames, sheet, "death_fall", 2, 1.0, false)
	_shrike.sprite_frames = frames
	_shrike.scale = Vector2.ONE * SPRITE_SCALE
	_shrike.frame_changed.connect(_update_shrike_position)
	_shrike.animation_changed.connect(_update_shrike_position)


func _add_shrike_animation(frames: SpriteFrames, sheet: Texture2D, animation: String, row: int, fps: float, looping: bool) -> void:
	frames.add_animation(animation)
	frames.set_animation_speed(animation, fps)
	frames.set_animation_loop(animation, looping)
	for column: int in range(SHRIKE_FRAME_COUNT):
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(column * SPRITE_CELL_SIZE, row * SPRITE_CELL_SIZE, SPRITE_CELL_SIZE, SPRITE_CELL_SIZE)
		var duration: float = 1.0
		if animation == "death_fall":
			duration = float(_settings["stiffen_sec"]) if column == 0 else (float(_settings["release_sec"]) if column == 1 else float(_settings["fall_duration_sec"]) / 4.0)
		frames.add_frame(animation, atlas, duration)


func _set_phase(next_phase: Phase) -> void:
	phase = next_phase
	intro_phase_changed.emit(phase)


func _config_vector(key: String) -> Vector2:
	return _array_vector(_settings[key])


func _array_vector(values: Array) -> Vector2:
	return Vector2(float(values[0]), float(values[1]))


func _smooth_progress(value: float) -> float:
	return smoothstep(0.0, 1.0, clampf(value, 0.0, 1.0))


func _begin_fly_perch() -> void:
	_author_card.hide()
	_world.show()
	_day.show()
	_corpse.hide()
	_title.hide()
	_set_night_progress(0.0)
	_shrike.show()
	_shrike_point_canvas = _config_vector("flight_start_canvas")
	_shrike.play("fly_loop")
	_update_shrike_position()
	_set_phase(Phase.FLY_PERCH)


func _set_flight_progress(value: float) -> void:
	var u: float = clampf(value, 0.0, 1.0)
	_set_pan(lerpf(float(_settings["bg_pan_start"]), float(_settings["bg_pan_end"]), _smooth_progress(u)))
	var first_pivot: Vector2 = _array_vector(_settings["perch_cell_pivots"][0])
	var landing_torso: Vector2 = _config_vector("perch_anchor_canvas") + _config_vector("landing_approach_canvas") + _config_vector("landing_first_torso_landmark") - first_pivot
	_shrike_point_canvas = _config_vector("flight_start_canvas").lerp(landing_torso, u)
	_shrike_point_canvas.y += float(_settings["flight_arc_canvas_px"]) * sin(PI * u)
	_update_shrike_position()


func _begin_landing() -> void:
	_set_pan(float(_settings["bg_pan_end"]))
	_shrike_point_canvas = _config_vector("perch_anchor_canvas") + _config_vector("landing_approach_canvas")
	_shrike.play("land_perch")
	_update_shrike_position()


func _set_landing_progress(value: float) -> void:
	# 首 0.25 秒刹停；第 2 帧起双爪固定踩线，后续帧只改变姿态。
	var approach: float = clampf(value * float(_settings["landing_duration_sec"]) / float(_settings["landing_approach_sec"]), 0.0, 1.0)
	_shrike_point_canvas = _config_vector("perch_anchor_canvas") + _config_vector("landing_approach_canvas") * pow(1.0 - approach, 3.0)
	_update_shrike_position()


func _hold_perch() -> void:
	_shrike.pause()
	_shrike.frame = SHRIKE_FRAME_COUNT - 1
	_shrike_point_canvas = _config_vector("perch_anchor_canvas")
	_update_shrike_position()


func _set_night_progress(value: float) -> void:
	var u: float = _smooth_progress(value)
	var tint_values: Array = _settings["night_tint"]
	var night_tint: Color = Color(float(tint_values[0]), float(tint_values[1]), float(tint_values[2]), float(tint_values[3]))
	_night.show()
	_night.modulate.a = u
	if lighting_fx: lighting_fx.set_night(u)
	_foreground.modulate = Color.WHITE.lerp(night_tint, u)
	_shrike.modulate = _foreground.modulate
	_corpse.modulate = _foreground.modulate
	_dim.color.a = READABILITY_ALPHA


func _begin_night_fall() -> void:
	_set_night_progress(1.0)
	_shrike.stop()
	_shrike.animation = "death_fall"
	_shrike.frame = 0
	_shrike_point_canvas = _config_vector("perch_anchor_canvas")
	_update_shrike_position()
	_set_phase(Phase.NIGHT_FALL)


func _begin_release() -> void:
	_shrike.frame = 1
	_set_release_progress(0.0)


func _set_release_progress(value: float) -> void:
	_shrike_point_canvas = _config_vector("perch_anchor_canvas") + Vector2(0.0, float(_settings["release_drop_canvas_px"]) * _smooth_progress(value))
	_update_shrike_position()


func _begin_fall() -> void:
	_shrike.frame = 2
	_set_fall_progress(0.0)


func _set_fall_progress(value: float) -> void:
	var u: float = clampf(value, 0.0, 1.0)
	var anchor: Vector2 = _config_vector("perch_anchor_canvas")
	# 更换为质心枢轴时补偿松爪帧的枢轴差，保持切帧原点连续。
	var start: Vector2 = anchor + _config_vector("fall_torso_pivot") - _array_vector(_settings["fall_first_grip_pivots"][1]) + Vector2(0.0, float(_settings["release_drop_canvas_px"]))
	var duration: float = float(_settings["fall_duration_sec"])
	var elapsed: float = u * duration
	var initial_velocity: float = float(_settings["fall_initial_velocity_canvas"])
	var gravity: float = 2.0 * (float(_settings["fall_end_canvas_y"]) - start.y - initial_velocity * duration) / (duration * duration)
	_shrike_point_canvas = Vector2(lerpf(start.x, anchor.x, u) + float(_settings["fall_sway_canvas_px"]) * sin(PI * u), start.y + initial_velocity * elapsed + 0.5 * gravity * elapsed * elapsed)
	var corridor: Vector2 = _config_vector("fall_corridor_screen")
	var screen_x: float = clampf(_shrike_point_canvas.x * SPRITE_SCALE - fg_pan, corridor.x, corridor.y)
	_shrike_point_canvas.x = (screen_x + fg_pan) / SPRITE_SCALE
	_shrike.frame = mini(5, 2 + int(u * 4.0))
	_update_shrike_position()


func _update_shrike_position() -> void:
	var pivot: Vector2 = _config_vector("fly_torso_pivot")
	if _shrike.animation == "land_perch":
		pivot = _array_vector(_settings["perch_cell_pivots"][_shrike.frame])
	elif _shrike.animation == "death_fall":
		pivot = _array_vector(_settings["fall_first_grip_pivots"][_shrike.frame]) if _shrike.frame < 2 else _config_vector("fall_torso_pivot")
	# 使用同一画布比例与 fg_pan；不做取整，避免爪部与电线之间出现接缝。
	_shrike.position = _shrike_point_canvas * SPRITE_SCALE - Vector2(fg_pan, 0.0) - pivot * SPRITE_SCALE


func _begin_dawn_title() -> void:
	_shrike.stop()
	_shrike.hide()
	_corpse.show()
	_title.show()
	_title.modulate.a = 0.0
	_set_thread_progress(0.0)
	_set_phase(Phase.DAWN_TITLE)


func _set_pan(value: float) -> void:
	var start: float = float(_settings["bg_pan_start"])
	var end: float = float(_settings["bg_pan_end"])
	bg_pan = clampf(value, start, end)
	fg_pan = lerpf(float(_settings["fg_pan_start"]), float(_settings["fg_pan_end"]), inverse_lerp(start, end, bg_pan))
	_day.position = Vector2(-bg_pan, 0.0)
	_night.position = _day.position
	if lighting_fx: lighting_fx.position = _day.position
	_foreground.position = Vector2(-fg_pan, 0.0)
	_update_shrike_position()


func _set_thread_progress(value: float) -> void:
	_thread.set_point_position(1, Vector2(lerpf(0.0, 840.0, clampf(value, 0.0, 1.0)), 298.0))


func skip_to_menu() -> void:
	if phase == Phase.MENU or _skipping or _transitioning:
		return
	_skipping = true
	_stop_tween(_intro_tween)
	_shrike.pause()
	var half_fade: float = float(_settings["skip_fade_sec"]) * 0.5
	_skip_tween = create_tween()
	_skip_tween.tween_property(_fade, "color:a", 1.0, half_fade)
	_skip_tween.tween_callback(_enter_menu)
	_skip_tween.tween_property(_fade, "color:a", 0.0, half_fade)
	_skip_tween.tween_callback(func() -> void: _skipping = false)


func _enter_menu() -> void:
	_set_night_progress(0.0)
	_set_pan(float(_settings["bg_pan_end"]))
	_shrike.stop()
	_shrike.hide()
	_corpse.show()
	_author_card.hide()
	_skip_hint.hide()
	_world.show()
	_world.modulate.a = 1.0
	_title.show()
	_title.modulate.a = 1.0
	_bottom_author.show()
	_bottom_author.modulate.a = 0.0
	_set_thread_progress(1.0)
	_menu.show()
	_menu.modulate.a = 0.0
	_menu_tween = create_tween()
	_menu_tween.tween_property(_menu, "modulate:a", 1.0, float(_settings["menu_fade_in_sec"]))
	_menu_tween.parallel().tween_property(_bottom_author, "modulate:a", 1.0, float(_settings["menu_fade_in_sec"]))
	_refresh_save_menu()
	(_new_game_button if _continue_button.disabled else _continue_button).grab_focus()
	_set_phase(Phase.MENU)


func _refresh_save_menu() -> void:
	var has_save: bool = LoopSaveManager.has_save_file()
	_continue_button.add_theme_color_override("font_disabled_color", Color("a99a84"))
	_continue_button.add_theme_color_override("font_outline_color", Color("1a1410"))
	_continue_button.add_theme_constant_override("outline_size", 1)
	_continue_button.disabled = not has_save or _modal_layer.visible
	_save_summary.visible = has_save
	if has_save:
		var summary: Dictionary = LoopSaveManager.get_save_summary()
		_save_summary.text = String(_settings["save_summary_format"]) % [summary["loop_count"], summary["day"], summary["slot_label"], summary["money"]]


func _on_loop_restarted(_count: int, _reason: String) -> void:
	_refresh_save_menu()


func _input(event: InputEvent) -> void:
	if UIManager.is_gm_open():
		return
	var key_pressed: bool = event is InputEventKey and event.pressed and not event.echo
	if _transitioning:
		return
	if phase != Phase.MENU:
		var skip_key: bool = key_pressed and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]
		var skip_click: bool = event is InputEventMouseButton and event.pressed
		if skip_key or skip_click:
			skip_to_menu()
			get_viewport().set_input_as_handled()
	elif _modal_layer.visible and key_pressed and event.keycode == KEY_ESCAPE:
		_close_modal()
		get_viewport().set_input_as_handled()


func _can_use_menu() -> bool:
	return phase == Phase.MENU and not _skipping and not _transitioning and not _modal_layer.visible


func _continue_game() -> void:
	if not _can_use_menu():
		return
	if not LoopSaveManager.has_save_file():
		_refresh_save_menu()
		return
	LoopSaveManager.load_game()
	_transition_out(false)


func _request_new_game() -> void:
	if not _can_use_menu():
		return
	if not LoopSaveManager.has_save_file():
		_start_new_game()
		return
	var page: Control = _make_modal("ConfirmResetModal")
	var settings_assets: Dictionary = GameConfig.get_section("system_settings").get("assets", {})
	var confirm_bg: String = String(settings_assets.get("confirm_modal_bg", ""))
	if not confirm_bg.is_empty() and ResourceLoader.exists(confirm_bg):
		UIManager.make_texture(page, confirm_bg, Rect2(440, 235, 1040, 610), "ConfirmPopupArt")
	else:
		var art: NinePatchRect = UIManager.make_nine_patch(page, UIManager.skin_path("popup_panel", "res://assets/ui/retro_pack/panel_confirm_popup.png"), Rect2(440, 235, 1040, 610), UIManager.skin_margins("popup_panel", Vector4(12, 20, 12, 18)), 1.0 if UIManager.has_skin_asset("popup_panel") else 2.5)
		art.name = "ConfirmPopupArt"
	UIManager.make_label(page, String(_settings["reset_confirm_title"]), Rect2(550, 295, 820, 65), 38)
	var body: Label = UIManager.make_label(page, String(_settings["reset_confirm_body"]), Rect2(575, 395, 770, 215), 29)
	body.name = "WarningLabel"
	var accept: Button = UIManager.make_button(page, String(_settings["reset_confirm_accept"]), Rect2(555, 670, 410, 88), _start_new_game, METAL_BUTTON)
	accept.name = "ConfirmButton"
	var cancel: Button = UIManager.make_button(page, String(_settings["reset_confirm_cancel"]), Rect2(1020, 670, 320, 88), _close_modal, METAL_BUTTON)
	cancel.name = "CancelButton"
	accept.focus_next = accept.get_path_to(cancel)
	accept.focus_previous = accept.focus_next
	cancel.focus_next = cancel.get_path_to(accept)
	cancel.focus_previous = cancel.focus_next
	cancel.grab_focus()


func _start_new_game() -> void:
	if _transitioning:
		return
	_close_modal()
	LoopSaveManager.reset_all_save()
	var opening_cfg: Dictionary = GameConfig.get_section("opening_cutscene")
	var opening_enabled: bool = bool(opening_cfg.get("enabled", true))
	var start_scene: String = String(opening_cfg.get("initial_scene_id", "S2")) if opening_enabled else "S0"
	LoopSaveManager.set_flag("pending_opening_cutscene", opening_enabled)
	LoopSaveManager.set_flag("current_scene", start_scene)
	LoopSaveManager.save_game()
	_transition_out(false)


func _show_settings() -> void:
	if not _can_use_menu():
		return
	_last_menu_focus = get_viewport().gui_get_focus_owner()
	for button: Button in _menu_buttons:
		button.disabled = true
	var scene: PackedScene = load("res://scenes/ui/SystemSettingsOverlay.tscn") as PackedScene
	var page: Control = scene.instantiate() as Control
	page.theme = UIManager.ui_theme
	if page.has_method("configure_host"):
		page.call("configure_host", "startup", _close_modal)
	_modal_layer.add_child(page)
	_modal_layer.show()
	if UIManager.ui_motion_enabled():
		page.modulate.a = 0.0
		var fade_in: Tween = create_tween().bind_node(page)
		fade_in.tween_property(page, "modulate:a", 1.0, float(UIManager.skin_settings("motion").get("overlay_fade_sec", 0.14)))


func _show_controls() -> void:
	if not _can_use_menu():
		return
	var page: Control = _make_modal("ControlsInfoModal")
	UIManager.make_texture(page, "res://assets/ui/boards/card_note_detail.png", Rect2(460, 140, 1000, 800))
	UIManager.make_label(page, String(_settings["menu"]["controls"]), Rect2(600, 225, 720, 65), 38)
	var lines: PackedStringArray = PackedStringArray(_settings["controls_lines"])
	UIManager.make_label(page, "\n\n".join(lines), Rect2(595, 330, 730, 350), 30)
	var credit: Label = UIManager.make_label(page, String(_settings["author_credit"]), Rect2(590, 705, 740, 55), 28)
	credit.name = "AuthorCreditLabel"
	var back: Button = UIManager.make_button(page, String(_settings["controls_return"]), Rect2(800, 805, 320, 88), _close_modal, METAL_BUTTON)
	back.name = "ReturnButton"
	back.focus_next = NodePath(".")
	back.focus_previous = NodePath(".")
	back.grab_focus()


func _make_modal(node_name: String) -> Control:
	_last_menu_focus = get_viewport().gui_get_focus_owner()
	for button: Button in _menu_buttons:
		button.disabled = true
	var page: Control = Control.new()
	page.name = node_name
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_layer.add_child(page)
	UIManager.make_backdrop(page)
	_modal_layer.show()
	return page


func _close_modal() -> void:
	for page: Node in _modal_layer.get_children():
		_modal_layer.remove_child(page)
		page.queue_free()
	_modal_layer.hide()
	for button: Button in _menu_buttons:
		button.disabled = false
	_refresh_save_menu()
	if is_instance_valid(_last_menu_focus):
		_last_menu_focus.grab_focus()


func _quit_game() -> void:
	if _can_use_menu():
		_transition_out(true)


func _transition_out(quit_requested: bool) -> void:
	_transitioning = true
	_stop_tween(_menu_tween)
	_exit_tween = create_tween()
	_exit_tween.tween_property(_fade, "color:a", 1.0, float(_settings["scene_fade_sec"]))
	_exit_tween.tween_callback(func() -> void:
		if quit_requested:
			get_tree().quit()
		else:
			var error: Error = get_tree().change_scene_to_file(MAIN_SCENE)
			if error != OK:
				push_error("无法进入游戏：%s" % error_string(error))
				_transitioning = false
				_fade.color.a = 0.0
	)


func _stop_tween(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()


func _exit_tree() -> void:
	for tween: Tween in [_intro_tween, _skip_tween, _exit_tween, _menu_tween]:
		_stop_tween(tween)
