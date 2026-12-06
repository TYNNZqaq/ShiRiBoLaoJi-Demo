extends Control

var context: Dictionary = {}
var confirmed: bool = false
var portrait: TextureRect
var speaker_label: Label
var body_label: Label


func _ready() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.025, 0.02, 0.48)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	portrait = UIManager.make_texture(self, "res://assets/characters/portraits/he_zhiyong_bust.png", Rect2(120, 270, 620, 620), "PortraitLayer")
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	UIManager.make_texture(self, "res://assets/ui/widgets/dialogue_panel_full.png", Rect2(448, 800, 1024, 203), "TalkPanel")
	# 完整底图已自带名牌，只在框内绘制姓名，不再叠加第二块名牌。
	speaker_label = UIManager.make_label(self, "", Rect2(608, 838, 310, 34), 24, Color("f6e2bd"))
	speaker_label.name = "SpeakerNameLabel"
	body_label = UIManager.make_label(self, "无", Rect2(510, 854, 880, 100), 36)
	body_label.name = "BodyLabel"
	var confirm_hint: Label = UIManager.make_label(self, "点击 / Enter 确认", Rect2(1170, 950, 260, 44), 20, Color("f6e2bd"))
	confirm_hint.name = "ConfirmHint"
	confirm_hint.add_theme_color_override("font_shadow_color", Color("1b1714"))
	confirm_hint.add_theme_constant_override("shadow_offset_x", 2)
	confirm_hint.add_theme_constant_override("shadow_offset_y", 2)
	gui_input.connect(_on_gui_input)


func display_dialogue(speaker_id: String, speaker_name: String, payload: Dictionary) -> void:
	context = payload.duplicate(true)
	var npc: Dictionary = NpcManager.npcs_by_id.get(speaker_id, {})
	portrait.texture = load(String(npc.get("portrait_path", "res://assets/placeholders/portraits/he_zhiyong_bust.png"))) as Texture2D
	speaker_label.text = speaker_name
	var tier: String = String(payload.get("tier", "normal"))
	body_label.add_theme_font_override("font", UIManager.get_dialogue_font(tier))
	# 正文不接受任何传入文本，始终只有这一个占位字。
	body_label.text = "无"


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		confirm()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_accept") and not event.is_echo():
		get_viewport().set_input_as_handled()
		confirm()


func confirm() -> void:
	if confirmed:
		return
	confirmed = true
	UIManager.confirm_dialogue(context)
