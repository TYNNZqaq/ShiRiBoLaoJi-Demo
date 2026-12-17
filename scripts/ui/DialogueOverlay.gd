extends Control

const PORTRAIT_RECT: Rect2 = Rect2(352, 532, 340, 340)
const PORTRAIT_SLIDE_OFFSET_X: float = 24.0
const TALK_PANEL_RECT: Rect2 = Rect2(196, 662, 1552, 386)
# 以下矩形严格锁定在 dialogue_panel_full.png 放大后的不透明有效区内（名牌红皮区与羊皮纸安全区，互不重叠）
const SPEAKER_RECT: Rect2 = Rect2(450, 738, 438, 50)
const BODY_RECT: Rect2 = Rect2(452, 806, 1056, 106)
const CONFIRM_HINT_RECT: Rect2 = Rect2(1192, 915, 286, 30)
const CONFIRM_ARROW_RECT: Rect2 = Rect2(1484, 915, 24, 30)
const DEMO_BODY_FONT_SIZE: int = 24
const DEMO_BODY_MIN_FONT_SIZE: int = 16
const FORMAL_BODY_FONT_SIZE: int = 36
const SPEAKER_FONT_SIZE: int = 24
const SPEAKER_MIN_FONT_SIZE: int = 16

var context: Dictionary = {}
var confirmed: bool = false
var portrait: TextureRect
var talk_panel: TextureRect
var speaker_label: Label
var body_label: Label
var pages: Array[String] = ["无"]
var page_index: int = 0
var confirm_hint: Label
var portrait_tween: Tween


func _ready() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.025, 0.02, 0.48)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	portrait = UIManager.make_texture(self, "res://assets/characters/portraits/he_zhiyong_bust.png", PORTRAIT_RECT, "PortraitLayer")
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var portrait_material: ShaderMaterial = ShaderMaterial.new()
	portrait_material.shader = preload("res://shaders/portrait_edge_blend.gdshader")
	portrait.material = portrait_material
	talk_panel = UIManager.make_texture(self, "res://assets/ui/widgets/dialogue_panel_full.png", TALK_PANEL_RECT, "TalkPanel")
	# 完整底图已自带名牌，只在框内绘制姓名，不再叠加第二块名牌。
	speaker_label = UIManager.make_label(self, "", SPEAKER_RECT, SPEAKER_FONT_SIZE, Color("f6e2bd"))
	speaker_label.name = "SpeakerNameLabel"
	speaker_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	speaker_label.clip_text = true
	speaker_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body_label = UIManager.make_label(self, "无", BODY_RECT, FORMAL_BODY_FONT_SIZE)
	body_label.name = "BodyLabel"
	body_label.clip_text = true
	body_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	confirm_hint = UIManager.make_label(self, "点击 / Enter 确认", CONFIRM_HINT_RECT, 20, Color("322820"))
	confirm_hint.name = "ConfirmHint"
	confirm_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	confirm_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	confirm_hint.clip_text = true
	var arrow: Label = UIManager.make_label(self, "▾", CONFIRM_ARROW_RECT, 22, Color("762c29"))
	arrow.name = "ConfirmArrow"
	if UIManager.ui_motion_enabled():
		var bounce: Tween = create_tween().bind_node(arrow).set_loops().set_trans(Tween.TRANS_SINE)
		bounce.tween_property(arrow, "position:y", CONFIRM_ARROW_RECT.position.y + 3.0, 0.5)
		bounce.tween_property(arrow, "position:y", CONFIRM_ARROW_RECT.position.y - 3.0, 0.5)
	gui_input.connect(_on_gui_input)


func display_dialogue(speaker_id: String, speaker_name: String, payload: Dictionary) -> void:
	context = payload.duplicate(true)
	confirmed = false
	page_index = 0
	var npc: Dictionary = NpcManager.npcs_by_id.get(speaker_id, {})
	var portrait_path: String = String(npc.get("portrait_path", "res://assets/characters/portraits/he_zhiyong_bust.png"))
	var override_path: String = String(payload.get("portrait_override", ""))
	if not override_path.is_empty() and ResourceLoader.exists(override_path, "Texture2D"):
		portrait_path = override_path
	elif not ResourceLoader.exists(portrait_path, "Texture2D"):
		portrait_path = String(payload.get("fallback_portrait", npc.get("fallback_portrait", "")))
	if portrait_path.is_empty() or not ResourceLoader.exists(portrait_path, "Texture2D"):
		portrait_path = "res://assets/characters/portraits/he_zhiyong_bust.png"
	portrait.texture = load(portrait_path) as Texture2D
	_apply_portrait_light()
	_apply_speaker_name(speaker_name)
	var tier: String = String(payload.get("tier", "normal"))
	body_label.add_theme_font_override("font", UIManager.get_dialogue_font(tier))
	body_label.position = BODY_RECT.position
	body_label.size = BODY_RECT.size
	body_label.clip_text = true
	body_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if GameConfig.is_demo_dialogue_enabled():
		body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		body_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_label.add_theme_font_override("font", UIManager.get_dialogue_font())
		body_label.add_theme_font_size_override("font_size", DEMO_BODY_FONT_SIZE)
		body_label.add_theme_color_override("font_color", Color("322820"))
		var is_repeat: bool = String(payload.get("kind", "")) == "task" and String(payload.get("id", "")) in TaskManager.first_done_in_loop_ids
		var dialogue_payload: Dictionary = context.duplicate(true)
		# 饭桌热点只传 kind，按结算所用时段补齐餐别，仅影响展示。
		if String(dialogue_payload.get("kind", "")) == "meal" and not dialogue_payload.has("meal"):
			dialogue_payload["meal"] = "lunch" if TimeSystem.current_slot in [3, 4] else "dinner"
		pages = GameConfig.resolve_demo_dialogue_pages(speaker_id, dialogue_payload, is_repeat)
	else:
		# 正式原型布局与正文原样保留，不接受 payload 中的替代文本。
		# 先清掉长对白再设字号与尺寸，避免 Label 的最小高度撑大旧布局。
		body_label.text = "无"
		body_label.add_theme_font_size_override("font_size", FORMAL_BODY_FONT_SIZE)
		body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_label.add_theme_color_override("font_color", Color("322820"))
		pages = ["无"]
	_render_current_page()


func _apply_speaker_name(speaker_name: String) -> void:
	speaker_label.position = SPEAKER_RECT.position
	speaker_label.size = SPEAKER_RECT.size
	speaker_label.text = speaker_name
	var font: Font = speaker_label.get_theme_font("font")
	var target_size: int = SPEAKER_FONT_SIZE
	if font != null and not speaker_name.is_empty():
		while target_size > SPEAKER_MIN_FONT_SIZE:
			var text_width: float = font.get_string_size(speaker_name, HORIZONTAL_ALIGNMENT_CENTER, -1, target_size).x
			if text_width <= SPEAKER_RECT.size.x - 16.0:
				break
			target_size -= 1
	speaker_label.add_theme_font_size_override("font_size", target_size)


func _fit_body_text_in_box(page_text: String) -> void:
	body_label.position = BODY_RECT.position
	body_label.size = BODY_RECT.size
	body_label.clip_text = true
	if not GameConfig.is_demo_dialogue_enabled():
		body_label.add_theme_font_size_override("font_size", FORMAL_BODY_FONT_SIZE)
		return
	var target_size: int = DEMO_BODY_FONT_SIZE
	var line_spacing: int = body_label.get_theme_constant("line_spacing")
	while target_size >= DEMO_BODY_MIN_FONT_SIZE:
		body_label.add_theme_font_size_override("font_size", target_size)
		var line_count: int = maxi(1, body_label.get_line_count())
		var line_height: int = body_label.get_line_height()
		var total_height: int = line_count * line_height + maxi(0, line_count - 1) * line_spacing
		if total_height <= int(BODY_RECT.size.y) or target_size == DEMO_BODY_MIN_FONT_SIZE:
			break
		target_size -= 1


func _render_current_page() -> void:
	var current_text: String = pages[clampi(page_index, 0, pages.size() - 1)]
	body_label.text = current_text
	_fit_body_text_in_box(current_text)
	body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER if body_label.get_line_count() <= 2 else VERTICAL_ALIGNMENT_TOP
	if is_instance_valid(confirm_hint):
		confirm_hint.position = CONFIRM_HINT_RECT.position
		confirm_hint.size = CONFIRM_HINT_RECT.size
		if pages.size() > 1 and page_index < pages.size() - 1:
			confirm_hint.text = "点击 / Enter 继续 (%d/%d)" % [page_index + 1, pages.size()]
		else:
			confirm_hint.text = "点击 / Enter 确认"


func advance_or_confirm() -> void:
	if confirmed:
		return
	if page_index < pages.size() - 1:
		page_index += 1
		_render_current_page()
	else:
		confirm()


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		advance_or_confirm()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_accept") and not event.is_echo():
		get_viewport().set_input_as_handled()
		advance_or_confirm()


func confirm() -> void:
	if confirmed:
		return
	confirmed = true
	UIManager.confirm_dialogue(context)


func _apply_portrait_light() -> void:
	var mat: ShaderMaterial = portrait.material as ShaderMaterial
	var key: String = "rain" if TimeSystem.is_rain_day() else ("night" if TimeSystem.is_night_slot() else "")
	var settings: Dictionary = UIManager.skin_settings("portrait_tint").get(key, {}) if UIManager.ui_skin_enabled() else {}
	mat.set_shader_parameter("env_tint", Color(String(settings.get("env", "#ffffff"))))
	mat.set_shader_parameter("tint_strength", float(settings.get("strength", 0)))
	mat.set_shader_parameter("rim_color", Color(String(settings.get("rim", "#ffc77a"))))
	mat.set_shader_parameter("rim_strength", float(settings.get("rim_strength", 0)))
	if portrait_tween != null:
		portrait_tween.kill()
	portrait.size = PORTRAIT_RECT.size
	portrait.position = PORTRAIT_RECT.position
	portrait.modulate.a = 1
	if UIManager.ui_motion_enabled():
		portrait.position.x = PORTRAIT_RECT.position.x - PORTRAIT_SLIDE_OFFSET_X
		portrait.modulate.a = 0
		portrait_tween = create_tween().bind_node(portrait).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var sec: float = float(UIManager.skin_settings("motion").get("portrait_slide_sec", 0.2))
		portrait_tween.tween_method(func(x: float) -> void: portrait.position.x = roundf(x), portrait.position.x, PORTRAIT_RECT.position.x, sec)
		portrait_tween.tween_property(portrait, "modulate:a", 1.0, sec)
