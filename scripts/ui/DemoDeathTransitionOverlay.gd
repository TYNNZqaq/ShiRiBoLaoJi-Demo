extends Control

var _sequence: Tween
var _finished: bool = false


func _ready() -> void:
	var settings: Dictionary = GameConfig.get_demo_config().get("death_transition", {})
	var dim: ColorRect = ColorRect.new()
	dim.name = "NightMilkFade"
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.035, 0.045, 0.0)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var content: Control = Control.new()
	content.name = "MilkContent"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.modulate.a = 0.0
	add_child(content)
	var asset: String = String(settings.get("milk_still_asset", ""))
	var has_still: bool = not asset.is_empty() and ResourceLoader.exists(asset)
	if not has_still:
		asset = String(settings.get("milk_icon_fallback", "res://assets/placeholders/items/item_milk_cup.png"))
	if ResourceLoader.exists(asset):
		var milk: TextureRect = UIManager.make_texture(content, asset, Rect2(0, 0, 1920, 1080) if has_still else Rect2(810, 330, 300, 300), "MilkStill")
		milk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if has_still else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var caption: Label = UIManager.make_label(content, String(settings.get("milk_caption", "")), Rect2(300, 770, 1320, 90), 32, Color("f5e6c7"))
	caption.name = "MilkCaption"
	caption.add_theme_font_override("font", UIManager.get_dialogue_font("important"))
	var subcaption: Label = UIManager.make_label(content, String(settings.get("milk_subcaption", "")), Rect2(390, 865, 1140, 70), 26, Color("f4e4c1"))
	subcaption.add_theme_font_override("font", UIManager.get_dialogue_font("important"))
	UIManager.make_label(content, "点击 / Space / Enter 加速", Rect2(720, 995, 480, 45), 20, Color("82776b"))
	_sequence = create_tween()
	_sequence.tween_interval(maxf(0.0, float(settings.get("pre_delay_sec", 0.2))))
	var fade_sec: float = maxf(0.01, float(settings.get("night_milk_fade_sec", 0.75)))
	_sequence.tween_property(dim, "color:a", 0.96, fade_sec)
	_sequence.parallel().tween_property(content, "modulate:a", 1.0, fade_sec)
	_sequence.tween_interval(maxf(0.0, float(settings.get("milk_hold_sec", 1.25))))
	_sequence.tween_callback(finish_transition)


func is_mandatory() -> bool:
	return true


func _input(event: InputEvent) -> void:
	if UIManager.is_gm_open() or UIManager.overlay_stack.is_empty() or UIManager.overlay_stack.back() != self:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var skipped: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	if clicked or skipped:
		get_viewport().set_input_as_handled()
		finish_transition()


func finish_transition() -> void:
	if _finished:
		return
	_finished = true
	if _sequence != null:
		_sequence.kill()
	call_deferred("_show_result")


func _show_result() -> void:
	if not UIManager.overlay_stack.is_empty() and UIManager.overlay_stack.back() == self:
		UIManager.show_settlement()
