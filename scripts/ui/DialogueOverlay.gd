extends Control

var context: Dictionary = {}
var confirmed: bool = false
var portrait: TextureRect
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
	portrait = UIManager.make_texture(self, "res://assets/characters/portraits/he_zhiyong_bust.png", Rect2(120, 270, 620, 620), "PortraitLayer")
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var portrait_material: ShaderMaterial = ShaderMaterial.new()
	portrait_material.shader = preload("res://shaders/portrait_edge_blend.gdshader")
	portrait.material = portrait_material
	UIManager.make_texture(self, "res://assets/ui/widgets/dialogue_panel_full.png", Rect2(448, 800, 1024, 203), "TalkPanel")
	# 完整底图已自带名牌，只在框内绘制姓名，不再叠加第二块名牌。
	speaker_label = UIManager.make_label(self, "", Rect2(582, 827, 336, 36), 24, Color("f6e2bd"))
	speaker_label.name = "SpeakerNameLabel"
	body_label = UIManager.make_label(self, "无", Rect2(510, 854, 880, 100), 36)
	body_label.name = "BodyLabel"
	confirm_hint = UIManager.make_label(self, "点击 / Enter 确认", Rect2(1145, 932, 245, 34), 20, Color("322820"))
	confirm_hint.name = "ConfirmHint"
	var arrow: Label = UIManager.make_label(self,"▾",Rect2(1392,932,24,34),22,Color("762c29"))
	arrow.name = "ConfirmArrow"
	if UIManager.ui_motion_enabled():
		var bounce: Tween = create_tween().bind_node(arrow).set_loops().set_trans(Tween.TRANS_SINE)
		bounce.tween_property(arrow,"position:y",935.0,0.5)
		bounce.tween_property(arrow,"position:y",929.0,0.5)
	gui_input.connect(_on_gui_input)


func display_dialogue(speaker_id: String, speaker_name: String, payload: Dictionary) -> void:
	context = payload.duplicate(true)
	confirmed = false
	page_index = 0
	var npc: Dictionary = NpcManager.npcs_by_id.get(speaker_id, {})
	var portrait_path: String = String(npc.get("portrait_path", "res://assets/characters/portraits/he_zhiyong_bust.png"))
	if not ResourceLoader.exists(portrait_path):
		portrait_path = "res://assets/characters/portraits/he_zhiyong_bust.png"
	portrait.texture = load(portrait_path) as Texture2D
	_apply_portrait_light()
	speaker_label.text = speaker_name
	var tier: String = String(payload.get("tier", "normal"))
	body_label.add_theme_font_override("font", UIManager.get_dialogue_font(tier))
	if GameConfig.is_demo_dialogue_enabled():
		body_label.position = Vector2(556, 876)
		body_label.size = Vector2(780, 78)
		body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		body_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_label.add_theme_font_override("font", UIManager.get_dialogue_font())
		body_label.add_theme_font_size_override("font_size", 24)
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
		body_label.add_theme_font_size_override("font_size", 36)
		body_label.position = Vector2(510, 854)
		body_label.size = Vector2(880, 100)
		body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		body_label.add_theme_color_override("font_color", Color("322820"))
		pages = ["无"]
	_render_current_page()


func _render_current_page() -> void:
	body_label.text = pages[clampi(page_index, 0, pages.size() - 1)]
	if is_instance_valid(confirm_hint):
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
	var settings: Dictionary = UIManager.skin_settings("portrait_tint").get(key,{}) if UIManager.ui_skin_enabled() else {}
	mat.set_shader_parameter("env_tint",Color(String(settings.get("env","#ffffff"))))
	mat.set_shader_parameter("tint_strength",float(settings.get("strength",0)))
	mat.set_shader_parameter("rim_color",Color(String(settings.get("rim","#ffc77a"))))
	mat.set_shader_parameter("rim_strength",float(settings.get("rim_strength",0)))
	if portrait_tween != null:
		portrait_tween.kill()
	portrait.position.x = 120
	portrait.modulate.a = 1
	if UIManager.ui_motion_enabled():
		portrait.position.x = 96
		portrait.modulate.a = 0
		portrait_tween = create_tween().bind_node(portrait).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var sec: float = float(UIManager.skin_settings("motion").get("portrait_slide_sec",0.2))
		portrait_tween.tween_property(portrait,"position:x",120.0,sec)
		portrait_tween.tween_property(portrait,"modulate:a",1.0,sec)
