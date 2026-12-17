extends Control

signal death_phase_changed(phase_index: int, phase_name: String)
signal seal_stamped(variant_id: String)

enum DeathPhase {
	VICTORY_STATIC = -1,
	PREROLL = 0,
	SHOT1_MILK_IN = 1,
	SHOT1_DROWSY = 2,
	SHOT2_SHEET_DROP = 3,
	SHOT2_ARCHIVE = 4,
	SHOT3_STAMP_DOWN = 5,
	SHOT3_IMPACT = 6,
	SHOT3_LIFT_HOLD = 7,
	SHOT3_SETTLEMENT = 8,
}

const FALLBACK_ART: Script = preload("res://scripts/ui/DeathEndingFallbackArt.gd")
const PHASE_NAMES: Array[String] = [
	"PREROLL", "SHOT1_MILK_IN", "SHOT1_DROWSY", "SHOT2_SHEET_DROP",
	"SHOT2_ARCHIVE", "SHOT3_STAMP_DOWN", "SHOT3_IMPACT", "SHOT3_LIFT_HOLD", "SHOT3_SETTLEMENT",
]

var death_phase: int = DeathPhase.VICTORY_STATIC
var phase_name: String = "VICTORY_STATIC"
var uses_formal_milk_art: bool = false
var uses_formal_desk_art: bool = false
var uses_formal_archive_art: bool = false
var uses_formal_seal_art: bool = false
var uses_formal_stamp_body_art: bool = false

var _settings: Dictionary = {}
var _timeline: Dictionary = {}
var _layout: Dictionary = {}
var _motion: Dictionary = {}
var _assets: Dictionary = {}
var _variant_data: Dictionary = {}
var _result: Dictionary = {}
var _variant_id: String = ""
var _ending_id: String = ""
var _is_death_mode: bool = false
var _elapsed_sec: float = 0.0
var _open_elapsed_sec: float = 0.0
var _seal_signal_emitted: bool = false
var _buttons_focus_set: bool = false
var _blood_stage: int = 1
var _started_at_shot2: bool = false
var _viewport_size: Vector2 = Vector2(1920, 1080)

var _backdrop: ColorRect
var _sequence_root: Control
var _milk_container: Control
var _milk_base: Control
var _ghost: Control
var _whisper: Label
var _eyelids: ColorRect
var _eyelid_material: ShaderMaterial
var _desk: Control
var _desk_background: Control
var _archive: Control
var _sheet: TextureRect
var _blood_material: ShaderMaterial
var _text_group: Control
var _header: Label
var _title: Label
var _divider: ColorRect
var _body: Label
var _shadow: Control
var _seal: Control
var _seal_ink_material: ShaderMaterial
var _dust: Control
var _press: Control
var _fade: ColorRect
var _flash: ColorRect
var _skip_hint: Label
var _button_bar: Control
var _restart_button: Button
var _title_button: Button
var _victory_fx: Control
var _victory_stamp: Control
var _victory_overlay: Control
var _victory_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_result = LoopSaveManager.get_ending_result()
	if bool(_result.get("success", false)):
		_build_victory_result()
	else:
		configure_death_ending()


func _build_victory_result() -> void:
	_is_death_mode = false
	set_process(false)
	UIManager.make_backdrop(self)
	var result_card: Control = UIManager.make_texture(self, "res://assets/ui/boards/card_note_detail.png", Rect2(535, 125, 850, 810), "ResultCard")
	_build_victory_fx(result_card)
	var formal_overlay: bool = UIManager.has_skin_asset("victory_overlay")
	# The cassette reaches well into the upper half of the supplied illustration.
	# Keep the ink on the lower central paper, inside its documented safe area.
	var title: Label = UIManager.make_label(self, "周目成功", Rect2(835,567,410,52) if formal_overlay else Rect2(675,270,570,95), 34 if formal_overlay else 44, Color("322820"))
	title.name = "VictoryTitle"
	var body_text: String = "%s\n本轮金钱：%.2f 元 · 线索：%d 条\n磁带播放器：%s\n线索、推理与人物档案跨周目保留。\n天数、金钱、好感度与任务重新开始。" % [_result["reason"], _result["money"], _result["clues"], "已购买" if _result["has_bought_tape"] else "未购买"]
	if not formal_overlay:
		body_text = "%s\n\n本轮金钱：%.2f 元\n磁带播放器：%s\n已收集线索：%d 条\n\n线索、推理与人物档案跨周目保留。\n天数、金钱、好感度与任务重新开始。" % [_result["reason"], _result["money"], "已购买" if _result["has_bought_tape"] else "未购买", _result["clues"]]
	var body: Label = UIManager.make_label(result_card, "", Rect2(300,510,410,112) if formal_overlay else Rect2(135,265,580,350), 18 if formal_overlay else 27, Color("322820"))
	body.name = "VictoryBody"
	if formal_overlay:
		body.add_theme_constant_override("line_spacing", -4)
	body.text = body_text
	UIManager.make_button(self, "开启新周目", Rect2(780, 775, 360, 110), func() -> void: LoopSaveManager.restart_loop(String(_result["reason"])))
	gui_input.connect(_on_victory_input)


func _build_victory_fx(card: Control) -> void:
	_victory_fx = Control.new()
	_victory_fx.name = "VictoryFxRoot"
	_victory_fx.size = Vector2(850,810)
	_victory_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(_victory_fx)
	_victory_overlay = UIManager.make_skin_layer(_victory_fx,"victory_overlay","",Rect2(0,0,850,810),"VictoryCassetteOverlay")
	_victory_stamp = UIManager.make_skin_layer(_victory_fx,"stamp_solved","",Rect2(659,599,192,192),"CaseSolvedStamp")
	if _victory_stamp == null:
		_victory_stamp = Control.new()
		_victory_stamp.name = "CaseSolvedStamp"
		_victory_stamp.position = Vector2(659,599)
		_victory_stamp.size = Vector2(192,192)
		_victory_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_victory_fx.add_child(_victory_stamp)
		UIManager.make_round_ring(_victory_stamp,Rect2(6,6,180,180),"CaseSealRing")
		var text: Label = UIManager.make_label(_victory_stamp,"真相\n查明",Rect2(20,20,152,152),36,Color("762c29"))
		text.add_theme_font_override("font",UIManager.get_dialogue_font("important"))
	_victory_stamp.pivot_offset = Vector2(96,96)
	_victory_stamp.rotation_degrees = -7.2
	if not UIManager.ui_motion_enabled():
		return
	_victory_tween = create_tween().bind_node(_victory_fx)
	var settings: Dictionary = UIManager.skin_settings("motion")
	if _victory_overlay != null:
		_victory_overlay.modulate.a = 0
		_victory_tween.tween_property(_victory_overlay,"modulate:a",1.0,float(settings.get("victory_overlay_fade_sec",0.4)))
	_victory_stamp.scale = Vector2.ONE*1.6
	_victory_stamp.modulate.a = 0
	_victory_tween.tween_interval(maxf(0,float(settings.get("victory_stamp_delay_sec",0.9))-(float(settings.get("victory_overlay_fade_sec",0.4)) if _victory_overlay!=null else 0.0)))
	var duration: float = float(settings.get("victory_stamp_sec",0.16))
	_victory_tween.tween_property(_victory_stamp,"scale",Vector2.ONE,duration).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN)
	_victory_tween.parallel().tween_property(_victory_stamp,"modulate:a",1.0,duration)
	for offset: Vector2 in [Vector2(4,-3),Vector2(-4,2),Vector2(2,-1),Vector2.ZERO]:
		_victory_tween.tween_property(_victory_fx,"position",offset,1.0/60.0)


func _on_victory_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_finish_victory_fx()


func _shortcut_input(event: InputEvent) -> void:
	if not _is_death_mode and is_visible_in_tree() and event.is_action_pressed("ui_accept"):
		_finish_victory_fx()


func _finish_victory_fx() -> void:
	if _is_death_mode or not is_instance_valid(_victory_fx):
		return
	if _victory_tween != null:
		_victory_tween.kill()
	_victory_fx.position = Vector2.ZERO
	_victory_stamp.scale = Vector2.ONE
	_victory_stamp.modulate.a = 1
	if _victory_overlay != null:
		_victory_overlay.modulate.a = 1


func configure_death_ending(payload: Dictionary = {}) -> void:
	var previous_variant: String = _variant_id
	_settings = GameConfig.get_section("death_ending")
	_timeline = _settings.get("timeline", {})
	_layout = _settings.get("layout", {})
	_motion = _settings.get("motion", {})
	_assets = _settings.get("assets", {}).duplicate(true)
	# Also permits deterministic authoring/tests of missing assets without renaming imported files.
	_assets.merge(payload.get("asset_overrides", {}), true)
	_result = LoopSaveManager.get_ending_result().duplicate(true)
	_result.merge(payload.get("result", {}), true)
	_blood_stage = 1
	_started_at_shot2 = bool(payload.get("start_at_shot2", false))
	_open_elapsed_sec = 0.0
	var inferred: String = "LOOP_SLEEP_UNSOLVED"
	if bool(_result.get("is_demo_death", false)):
		inferred = "DEMO_DEATH_6_TASKS"
	elif bool(LoopSaveManager.get_flag("murdered", false)):
		inferred = "LOOP_MURDERED_EXPOSED"
	_variant_id = String(payload.get("variant", inferred))
	var variants: Dictionary = _settings.get("variants", {})
	if not variants.has(_variant_id):
		_variant_id = inferred
	_variant_data = variants.get(_variant_id, {})
	_ending_id = String(payload.get("ending_id", _result.get("ending_id", _variant_id) if _variant_id == "DEMO_DEATH_6_TASKS" else _variant_id))
	if payload.has("completed_c_tasks"):
		_result["demo_completed_c_tasks"] = int(payload["completed_c_tasks"])
	var viewport_config: Dictionary = GameConfig.get_section("viewport")
	_viewport_size = Vector2(float(viewport_config.get("width", 1920)), float(viewport_config.get("height", 1080)))
	_is_death_mode = true
	if previous_variant != _variant_id:
		_seal_signal_emitted = false
	_buttons_focus_set = false
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_build_death_sequence()
	set_process(true)
	set_timeline_time(_time("shot1_end_sec") if _started_at_shot2 else 0.0)
	if bool(payload.get("skip_to_stamped", false)):
		skip_to_stamped()


func _build_death_sequence() -> void:
	var full: Rect2 = Rect2(Vector2.ZERO, _viewport_size)
	_backdrop = UIManager.make_backdrop(self)
	_sequence_root = _control(self, "DeathSequenceRoot", full)
	_milk_container = _control(_sequence_root, "Shot1MilkContainer", full)
	_milk_base = _build_milk_layer(_milk_container, "MilkBedsideBase")
	_ghost = _build_milk_layer(_milk_container, "MilkGhostLayer")
	_whisper = _label(_milk_container, "WhisperSubtitle", String(_variant_data.get("whisper_subtitle", "")), _layout_rect("whisper_rect"), int(_motion["subtitle_font_size"]), _color("subtitle"), true)
	_eyelids = _color_rect(_milk_container, "EyelidVignette", full, Color.WHITE)
	_eyelid_material = ShaderMaterial.new()
	_eyelid_material.shader = load("res://shaders/eyelid_vignette.gdshader") as Shader
	_eyelids.material = _eyelid_material

	_desk = _control(_sequence_root, "Shot2DeskRoot", full)
	_desk_background = _formal_or_paint(_desk, "WoodDeskBg", "shot2_wood_desk_bg", full, "desk")
	uses_formal_desk_art = _desk_background is TextureRect
	_archive = _control(_desk, "ArchiveDeskContainer", full)
	var paper_path: String = String(_assets.get("archive_sheet", ""))
	uses_formal_archive_art = _resource_exists(paper_path)
	if not uses_formal_archive_art:
		paper_path = String(_assets.get("fallback_archive_sheet", ""))
	_sheet = _texture(_archive, paper_path, _layout_rect("archive_rect"), "ArchiveSheet")
	if _sheet == null:
		_sheet = TextureRect.new()
		_sheet.name = "ArchiveSheet"
		_sheet.position = _layout_rect("archive_rect").position
		_sheet.size = _layout_rect("archive_rect").size
		_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var paper: GradientTexture2D = GradientTexture2D.new()
		var gradient: Gradient = Gradient.new()
		gradient.colors = PackedColorArray([Color("d6c29f"), Color("c4ad86")])
		paper.gradient = gradient
		_sheet.texture = paper
		_sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_archive.add_child(_sheet)
	_sheet.pivot_offset = _sheet.size * 0.5
	_blood_material = ShaderMaterial.new()
	_blood_material.shader = load("res://shaders/clue_blood_stage.gdshader") as Shader
	_blood_material.set_shader_parameter("blood_stage", _blood_stage)
	_blood_material.set_shader_parameter("stain_color", _color("archive_stain"))
	_sheet.material = _blood_material
	_text_group = _control(_archive, "ArchiveTextGroup", _layout_rect("archive_rect"))
	_header = _label(_text_group, "ArchiveHeaderLabel", String(_variant_data.get("archive_header", "")), _layout_rect("header_rect"), int(_motion["header_font_size"]), _color("muted"))
	_title = _label(_text_group, "ArchiveTitleLabel", String(_variant_data.get("archive_title", "")), _layout_rect("title_rect"), int(_motion["title_font_size"]), _color("title_ink"), true)
	_divider = _color_rect(_text_group, "ArchiveDivider", _layout_rect("divider_rect"), _color("cinnabar"))
	_body = _label(_text_group, "ArchiveBodyLabel", _format_archive_body(), _layout_rect("body_rect"), int(_motion["body_font_size"]), _color("paper_ink"))
	_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_body.add_theme_constant_override("line_spacing", -2)
	_body.clip_text = true
	_body.size = _layout_rect("body_rect").size

	var seal_center: Vector2 = _layout_vec("seal_center")
	var shadow_size: Vector2 = _layout_vec("stamp_shadow_size")
	_shadow = _paint(_archive, "StampDropShadow", Rect2(seal_center + _layout_vec("stamp_shadow_offset") - shadow_size * 0.5, shadow_size), "shadow")
	_shadow.pivot_offset = shadow_size * 0.5
	var seal_size: Vector2 = _layout_vec("seal_size")
	_seal = _control(_archive, "StudioSealSlot", Rect2(seal_center - seal_size * 0.5, seal_size))
	_seal.pivot_offset = seal_size * 0.5
	_seal.rotation_degrees = float(_layout["seal_rotation_deg"])
	uses_formal_seal_art = _resource_exists(String(_assets.get("studio_seal_stamp", "")))
	_seal_ink_material = null
	if uses_formal_seal_art:
		var stamp: TextureRect = _texture(_seal, String(_assets["studio_seal_stamp"]), Rect2(Vector2.ZERO, seal_size), "StudioSealStamp")
		stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_seal_ink_material = ShaderMaterial.new()
		_seal_ink_material.shader = load("res://shaders/archive_seal_ink.gdshader") as Shader
		_seal_ink_material.set_shader_parameter("pigment_color", _color("cinnabar"))
		_seal_ink_material.set_shader_parameter("pigment_range", _vec(_motion["ink_pigment_range"]))
		stamp.material = _seal_ink_material
	else:
		_build_seal_fallback()
	var dust_size: Vector2 = _layout_vec("stamp_dust_size")
	_dust = _paint(_archive, "StampDustPulse", Rect2(seal_center - dust_size * 0.5, dust_size), "dust")
	_dust.pivot_offset = dust_size * 0.5
	var body_size: Vector2 = _layout_vec("stamp_body_size")
	_press = _formal_or_paint(_archive, "StampPressBody", "stamp_press_body", Rect2(seal_center - body_size * 0.5, body_size), "body")
	uses_formal_stamp_body_art = _press is TextureRect
	_press.pivot_offset = body_size * 0.5

	_fade = _color_rect(_sequence_root, "WarmBlackFade", full, _color("warm_black"))
	_flash = _color_rect(_sequence_root, "ImpactCrimsonFlash", full, Color(0.46, 0.08, 0.08, 0.0))
	_skip_hint = _label(_sequence_root, "SkipHintLabel", String(_settings.get("skip_hint", "")), _layout_rect("skip_hint_rect"), int(_motion["skip_hint_font_size"]), _color("muted"))
	_skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var restart_rect: Rect2 = _layout_rect("restart_button_rect")
	var title_rect: Rect2 = _layout_rect("title_button_rect")
	_button_bar = _control(_sequence_root, "SettlementButtonBar", Rect2(0, restart_rect.position.y, _viewport_size.x, restart_rect.size.y))
	var buttons: Dictionary = _settings.get("buttons", {})
	_restart_button = _make_ending_button(String(buttons.get("restart_loop", "")), Rect2(restart_rect.position - _button_bar.position, restart_rect.size), _restart_loop)
	_restart_button.name = "RestartDemoButton"
	_title_button = _make_ending_button(String(buttons.get("back_to_title", "")), Rect2(title_rect.position - _button_bar.position, title_rect.size), _return_title)
	_title_button.name = "ReturnTitleButton"
	_restart_button.focus_neighbor_left = _restart_button.get_path_to(_title_button)
	_restart_button.focus_neighbor_right = _restart_button.get_path_to(_title_button)
	_title_button.focus_neighbor_left = _title_button.get_path_to(_restart_button)
	_title_button.focus_neighbor_right = _title_button.get_path_to(_restart_button)


func _build_milk_layer(parent: Control, node_name: String) -> Control:
	var full: Rect2 = Rect2(Vector2.ZERO, _viewport_size)
	var formal: TextureRect = _texture(parent, String(_assets.get("shot1_milk_bedside", "")), full, node_name)
	if formal != null:
		uses_formal_milk_art = true
		formal.pivot_offset = _viewport_size * 0.5
		return formal
	uses_formal_milk_art = false
	var layer: Control = _control(parent, node_name, full)
	layer.clip_contents = true
	layer.pivot_offset = _viewport_size * 0.5
	_color_rect(layer, "NightBase", full, Color("101822"))
	_texture(layer, String(_assets.get("fallback_night_room", "")), _layout_rect("fallback_room_rect"), "NightRoom")
	_color_rect(layer, "NightTint", full, Color(0.07, 0.10, 0.15, 0.43))
	var milk_rect: Rect2 = _layout_rect("fallback_milk_rect")
	_paint(layer, "TungstenGlow", Rect2(milk_rect.get_center() - Vector2(280, 240), Vector2(560, 480)), "glow")
	if _texture(layer, String(_assets.get("fallback_milk_icon", "")), milk_rect, "MilkCup") == null:
		_paint(layer, "MilkCup", milk_rect, "milk")
	return layer


func _build_seal_fallback() -> void:
	# The fallback's engraved layout is authored on a 352px canvas; scale it as one rigid stamp.
	var design_size: Vector2 = Vector2(352, 352)
	var stamp: Control = _control(_seal, "StudioSealStamp", Rect2(Vector2.ZERO, design_size))
	stamp.scale = _seal.size / design_size
	_paint(stamp, "DoubleCinnabarRings", Rect2(Vector2.ZERO, stamp.size), "seal_frame")
	var emblem: TextureRect = _texture(stamp, String(_assets.get("fallback_emblem", "")), Rect2(92, 88, 168, 168), "StudioEmblem")
	if emblem != null:
		emblem.modulate = Color(0.72, 0.16, 0.14, 0.92)
	else:
		_paint(stamp, "StudioEmblem", Rect2(92, 88, 168, 168), "seal_core")
	var credit: String = String(_settings.get("studio_credit", ""))
	var names: PackedStringArray = credit.split(" ", false)
	var upper: String = " · ".join(names.slice(0, maxi(0, names.size() - 1)))
	var label: Label = _label(stamp, "StudioSealCredit", upper, Rect2(28, 55, 296, 42), 19, _color("cinnabar"), true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_meta("studio_credit", credit)
	var lower: String = String(names[-1]) if not names.is_empty() else ""
	var production: Label = _label(stamp, "StudioSealProduction", " ".join(lower.split("")), Rect2(106, 259, 140, 44), 26, _color("cinnabar"), true)
	production.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _format_archive_body() -> String:
	var reason: String = String(_variant_data.get("reason_line", "")).replace("%s", String(_result.get("reason", "")))
	var formats: Dictionary = _settings.get("body_formats", {})
	var money: float = float(_result.get("money", LoopSaveManager.get_money()))
	var clues: int = int(_result.get("clues", LoopSaveManager.get_persistent_list("unlocked_clues").size()))
	var stats: String
	if _variant_id == "DEMO_DEATH_6_TASKS":
		stats = String(formats.get("demo_stats", "")) % [int(_result.get("demo_completed_c_tasks", TaskManager.demo_completed_c_tasks_count)), int(_result.get("demo_target_c_tasks", GameConfig.get_demo_target_c_tasks())), money, GameConfig.get_tape_target_price(), clues]
	else:
		var tape: String = String(formats.get("has_tape" if bool(_result.get("has_bought_tape", false)) else "no_tape", ""))
		stats = String(formats.get("loop_stats", "")) % [money, GameConfig.get_tape_target_price(), tape, clues]
	return reason + "\n\n" + stats + "\n\n" + String(_variant_data.get("closing_note", ""))


func _process(delta: float) -> void:
	if not _is_death_mode:
		return
	_open_elapsed_sec += delta
	set_timeline_time(_elapsed_sec + delta)
	if _elapsed_sec >= _time("total_duration_sec"):
		set_process(false)


func set_timeline_time(t: float) -> void:
	if not _is_death_mode:
		return
	_elapsed_sec = clampf(t if is_finite(t) else 0.0, 0.0, _time("total_duration_sec"))
	var time: float = _elapsed_sec
	var next_phase: int = _phase_at(time)
	if death_phase != next_phase:
		death_phase = next_phase
		phase_name = PHASE_NAMES[death_phase]
		death_phase_changed.emit(death_phase, phase_name)
	# Reset every animated property before sampling, including reverse seeks from a stamped frame.
	_milk_container.visible = time >= _time("preroll_end_sec") and time < _time("shot1_end_sec")
	_desk.visible = time >= _time("shot1_end_sec")
	_milk_base.scale = Vector2.ONE
	_milk_base.rotation_degrees = 0.0
	_ghost.scale = Vector2.ONE
	_ghost.rotation_degrees = 0.0
	_ghost.position = Vector2.ZERO
	var ghost_tint: Array = _motion["ghost_tint"]
	_ghost.modulate = Color(float(ghost_tint[0]), float(ghost_tint[1]), float(ghost_tint[2]), 0.0)
	_whisper.modulate.a = 0.0
	_eyelid_material.set_shader_parameter("openness", 1.0)
	_archive.position = Vector2.ZERO
	_sheet.position = _layout_rect("archive_rect").position
	_sheet.scale = Vector2.ONE
	_sheet.modulate.a = 1.0
	_text_group.position = _layout_rect("archive_rect").position
	_text_group.scale = Vector2.ONE
	_set_text_alpha(1.0, 1.0)
	var blood_val: float = float(_motion["archive_blood_intensity"]) * _fraction(time, _time("shot2_drop_end_sec"), _time("shot2_blood_end_sec"))
	_blood_material.set_shader_parameter("blood_intensity", blood_val)
	_seal.visible = time >= _time("stamp_impact_sec")
	_seal.scale = Vector2.ONE
	_seal.rotation_degrees = float(_layout["seal_rotation_deg"])
	_seal.modulate = Color.WHITE
	_press.visible = false
	_press.position = _layout_vec("seal_center") - _press.size * 0.5
	_press.scale = Vector2.ONE * float(_layout["stamp_impact_scale"])
	_press.rotation_degrees = float(_layout["seal_rotation_deg"])
	_press.modulate = Color.WHITE
	_shadow.visible = false
	_shadow.scale = Vector2.ONE * float(_motion["shadow_end_scale"])
	_shadow.modulate.a = float(_motion["shadow_end_alpha"])
	_dust.visible = false
	_dust.scale = Vector2.ONE * float(_motion["dust_scale_start"])
	_dust.modulate.a = 0.0
	_flash.color = Color(0.46, 0.08, 0.08, 0.0)
	_fade.color.a = 0.0
	_desk_background.modulate.a = 1.0
	_button_bar.visible = time >= _time("buttons_fade_start_sec")
	_button_bar.position.y = _layout_rect("restart_button_rect").position.y + float(_motion["button_slide_px"])
	_button_bar.modulate.a = 0.0
	_restart_button.disabled = true
	_title_button.disabled = true
	_skip_hint.visible = time < _time("stamp_impact_sec")
	var can_focus: bool = time >= _time("buttons_fade_end_sec")
	_restart_button.focus_mode = Control.FOCUS_ALL if can_focus else Control.FOCUS_NONE
	_title_button.focus_mode = _restart_button.focus_mode
	if not can_focus:
		_buttons_focus_set = false
		_restart_button.release_focus()
		_title_button.release_focus()

	var pre_u: float = _fraction(time, 0.0, _time("preroll_end_sec"))
	var backdrop_material: ShaderMaterial = _backdrop.material as ShaderMaterial
	backdrop_material.set_shader_parameter("blur_amount", float(_motion["preroll_blur_amount"]) * pre_u * pre_u)
	backdrop_material.set_shader_parameter("dim_amount", float(_motion["preroll_dim_amount"]) * pre_u * pre_u)
	if death_phase == DeathPhase.PREROLL:
		_fade.color.a = pre_u * pre_u
	elif death_phase == DeathPhase.SHOT1_MILK_IN:
		var u: float = _fraction(time, _time("preroll_end_sec"), _time("shot1_fade_in_end_sec"))
		_milk_base.scale = Vector2.ONE * lerpf(1.0, float(_motion["milk_zoom_in"]), _cubic_out(u))
		_fade.color.a = 1.0 - _fraction(time, _time("preroll_end_sec"), _time("preroll_end_sec") + float(_motion["milk_fade_sec"]))
		_whisper.modulate.a = _fraction(time, float(_motion["whisper_start_sec"]), float(_motion["whisper_start_sec"]) + float(_motion["whisper_fade_sec"])) * float(_motion["whisper_alpha"])
	elif death_phase == DeathPhase.SHOT1_DROWSY:
		var start: float = _time("shot1_fade_in_end_sec")
		_milk_base.scale = Vector2.ONE * lerpf(float(_motion["milk_zoom_in"]), float(_motion["milk_zoom_final"]), _fraction(time, start, _time("shot1_end_sec")))
		_ghost.scale = _milk_base.scale
		var tint: Array = _motion["ghost_tint"]
		var envelope: float = sin(_fraction(time, start, start + float(_motion["ghost_duration_sec"])) * PI)
		_ghost.modulate = Color(float(tint[0]), float(tint[1]), float(tint[2]), float(_motion["ghost_alpha"]) * envelope)
		var amplitude: Vector2 = _vec(_motion["ghost_offset"])
		var frequency: Vector2 = _vec(_motion["ghost_frequency"])
		_ghost.position = Vector2(sin((time - start) * frequency.x) * amplitude.x, cos((time - start) * frequency.y) * amplitude.y)
		var closing_fade: float = 1.0 - _fraction(time, _time("blink1_reopen_sec"), _time("blink2_shut_sec"))
		var tilt: float = sin((time - start) * float(_motion["drowsy_tilt_freq"])) * float(_motion["drowsy_tilt_deg"]) * closing_fade
		_milk_base.rotation_degrees = tilt
		_ghost.rotation_degrees = tilt
		_eyelid_material.set_shader_parameter("openness", _blink_openness(time))
		_whisper.modulate.a = float(_motion["whisper_alpha"]) * closing_fade
		if time >= _time("blink2_shut_sec"):
			_fade.color.a = 1.0
	elif death_phase == DeathPhase.SHOT2_SHEET_DROP:
		var start: float = _time("shot1_end_sec")
		var u: float = _cubic_out(_fraction(time, start, start + float(_motion["sheet_drop_sec"])))
		_desk_background.modulate.a = _fraction(time, start, start + float(_motion["desk_fade_sec"]))
		_fade.color.a = 1.0 - _desk_background.modulate.a
		_sheet.position.y += float(_layout["archive_drop_offset_y"]) * (1.0 - u)
		_sheet.scale = Vector2.ONE * lerpf(float(_motion["sheet_drop_scale"]), 1.0, u)
		_sheet.modulate.a = u
		_text_group.position = _sheet.position
		_text_group.scale = _sheet.scale
		_set_text_alpha(0.0, 0.0)
		_blood_material.set_shader_parameter("blood_intensity", 0.0)
	elif death_phase == DeathPhase.SHOT2_ARCHIVE:
		_set_text_alpha(_fraction(time, _time("shot2_drop_end_sec"), _time("shot2_header_end_sec")), _fraction(time, _time("shot2_body_start_sec"), _time("shot2_text_end_sec")))
	elif death_phase == DeathPhase.SHOT3_STAMP_DOWN:
		var u: float = _fraction(time, _time("shot2_silence_end_sec"), _time("stamp_impact_sec"))
		var quint: float = pow(u, 5.0)
		_press.visible = true
		_press.position = _layout_vec("stamp_start_center").lerp(_layout_vec("seal_center"), quint) - _press.size * 0.5
		_press.scale = Vector2.ONE * lerpf(float(_layout["stamp_start_scale"]), 1.0, quint)
		_press.rotation_degrees = lerpf(float(_layout["stamp_start_rot_deg"]), float(_layout["seal_rotation_deg"]), quint)
		_press.modulate.a = clampf(u * float(_motion["stamp_appear_speed"]), 0.0, 1.0)
		_shadow.visible = true
		_shadow.scale = Vector2.ONE * lerpf(float(_motion["shadow_start_scale"]), float(_motion["shadow_end_scale"]), quint)
		_shadow.modulate.a = lerpf(float(_motion["shadow_start_alpha"]), float(_motion["shadow_end_alpha"]), quint)
	elif death_phase == DeathPhase.SHOT3_IMPACT:
		var offsets: Array = _layout["shake_offsets"]
		var frame_index: int = clampi(int(floor((time - _time("stamp_impact_sec")) * float(_settings.get("fps", 60)) + 0.00001)), 0, offsets.size() - 1)
		_archive.position = _vec(offsets[frame_index])
		_press.visible = true
		_shadow.visible = true
		_flash.color.a = float(_motion["impact_flash_alpha"]) * (1.0 - _fraction(time, _time("stamp_impact_sec"), _time("stamp_impact_sec") + float(_motion["impact_flash_sec"])))
	elif death_phase == DeathPhase.SHOT3_LIFT_HOLD:
		_press.visible = time < _time("stamp_lift_end_sec")
		_shadow.visible = _press.visible
		var lift: float = _cubic_out(_fraction(time, _time("stamp_stick_end_sec"), _time("stamp_lift_end_sec")))
		_press.position = _layout_vec("seal_center").lerp(_layout_vec("stamp_lift_center"), lift) - _press.size * 0.5
		_press.scale = Vector2.ONE * lerpf(float(_layout["stamp_impact_scale"]), float(_layout["stamp_lift_scale"]), lift)
		# A solid wooden tool leaves the camera frame instead of dissolving over the paper.
		_press.modulate.a = 1.0
		_shadow.modulate.a = float(_motion["shadow_end_alpha"]) * (1.0 - lift)
	elif death_phase == DeathPhase.SHOT3_SETTLEMENT:
		var u: float = _fraction(time, _time("buttons_fade_start_sec"), _time("buttons_fade_start_sec") + float(_motion["button_fade_sec"]))
		var eased: float = sin(u * PI * 0.5)
		_button_bar.position.y = _layout_rect("restart_button_rect").position.y + float(_motion["button_slide_px"]) * (1.0 - eased)
		_button_bar.modulate.a = eased
		_restart_button.disabled = u < float(_motion["button_enable_fraction"])
		_title_button.disabled = _restart_button.disabled
		if time >= _time("buttons_fade_end_sec") and not _buttons_focus_set:
			_buttons_focus_set = true
			_restart_button.grab_focus()

	# The legacy blood shader writes its own alpha; a default-one uniform preserves existing cards.
	_blood_material.set_shader_parameter("paper_opacity", _sheet.modulate.a)
	if _seal_ink_material != null:
		_seal_ink_material.set_shader_parameter("ink_opacity", float(_motion["ink_opacity"]))
	if time >= _time("stamp_impact_sec"):
		var ink_u: float = _fraction(time, _time("stamp_impact_sec"), _time("stamp_impact_sec") + float(_motion["ink_settle_sec"]))
		var ink: Array = _motion["ink_start_tint"]
		_seal.modulate = Color(lerpf(float(ink[0]), 1.0, ink_u), lerpf(float(ink[1]), 1.0, ink_u), lerpf(float(ink[2]), 1.0, ink_u), lerpf(float(ink[3]), 1.0, ink_u))
		if _seal_ink_material != null:
			_seal_ink_material.set_shader_parameter("ink_opacity", float(_motion["ink_opacity"]) * _seal.modulate.a)
		var dust_u: float = _fraction(time, _time("stamp_impact_sec"), _time("stamp_impact_sec") + float(_motion["dust_duration_sec"]))
		_dust.visible = dust_u < 1.0 and float(_motion["dust_alpha"]) > 0.0
		_dust.scale = Vector2.ONE * lerpf(float(_motion["dust_scale_start"]), float(_motion["dust_scale_end"]), dust_u)
		_dust.modulate.a = float(_motion["dust_alpha"]) * (1.0 - dust_u)
		_emit_seal_once()


func _emit_seal_once() -> void:
	if _seal_signal_emitted:
		return
	_seal_signal_emitted = true
	seal_stamped.emit(_variant_id)
	UIManager.death_seal_stamped.emit(_variant_id)
	UIManager.demo_death_seal_stamped.emit(_ending_id)


func _blink_openness(time: float) -> float:
	if time < _time("blink1_close_sec"):
		return lerpf(1.0, float(_motion["blink_half_openness"]), smoothstep(0.0, 1.0, _fraction(time, _time("shot1_fade_in_end_sec"), _time("blink1_close_sec"))))
	if time < _time("blink1_reopen_sec"):
		return lerpf(float(_motion["blink_half_openness"]), float(_motion["blink_reopen_openness"]), smoothstep(0.0, 1.0, _fraction(time, _time("blink1_close_sec"), _time("blink1_reopen_sec"))))
	return lerpf(float(_motion["blink_reopen_openness"]), 0.0, pow(_fraction(time, _time("blink1_reopen_sec"), _time("blink2_shut_sec")), 3.0))


func _phase_at(time: float) -> int:
	var boundaries: Array[String] = ["preroll_end_sec", "shot1_fade_in_end_sec", "shot1_end_sec", "shot2_drop_end_sec", "shot2_silence_end_sec", "stamp_impact_sec", "stamp_hold_end_sec", "buttons_fade_start_sec"]
	for index: int in range(boundaries.size()):
		if time < _time(boundaries[index]):
			return index
	return DeathPhase.SHOT3_SETTLEMENT


func skip_to_stamped() -> void:
	if not _is_death_mode:
		return
	set_timeline_time(_time("total_duration_sec"))
	set_process(false)


func get_timeline_time() -> float:
	return _elapsed_sec


func advance_open_guard(delta_sec: float) -> void:
	_open_elapsed_sec += maxf(0.0, delta_sec)


func _input(event: InputEvent) -> void:
	# GUI STOP consumes left clicks before _unhandled_input; handle the same guarded shortcut here.
	_try_skip(event)


func _unhandled_input(event: InputEvent) -> void:
	_try_skip(event)


func _try_skip(event: InputEvent) -> void:
	if UIManager.is_gm_open() or not _is_death_mode or not is_visible_in_tree() or UIManager.overlay_stack.is_empty() or UIManager.overlay_stack.back() != self:
		return
	var guard_elapsed: float = _open_elapsed_sec if _started_at_shot2 else _elapsed_sec
	if guard_elapsed < float(_settings.get("skip_guard_sec", 0.22)) or _elapsed_sec >= _time("buttons_fade_end_sec"):
		return
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var pressed: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]
	if clicked or pressed or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		skip_to_stamped()


func _restart_loop() -> void:
	LoopSaveManager.restart_loop("death_ending_" + _variant_id.to_lower())


func _return_title() -> void:
	var tree: SceneTree = get_tree()
	UIManager.close_all()
	if tree != null:
		tree.change_scene_to_file("res://scenes/main/StartupScreen.tscn")


func is_mandatory() -> bool:
	return true


func _resource_exists(path: String) -> bool:
	return not path.is_empty() and ResourceLoader.exists(path)


func _texture(parent: Node, path: String, bounds: Rect2, node_name: String) -> TextureRect:
	if not _resource_exists(path):
		return null
	return UIManager.make_texture(parent, path, bounds, node_name)


func _formal_or_paint(parent: Node, node_name: String, key: String, bounds: Rect2, kind: String) -> Control:
	var texture: TextureRect = _texture(parent, String(_assets.get(key, "")), bounds, node_name)
	return texture if texture != null else _paint(parent, node_name, bounds, kind)


func _control(parent: Node, node_name: String, bounds: Rect2) -> Control:
	var node: Control = Control.new()
	node.name = node_name
	node.position = bounds.position
	node.size = bounds.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


func _paint(parent: Node, node_name: String, bounds: Rect2, kind: String) -> Control:
	var node: Control = FALLBACK_ART.new() as Control
	node.name = node_name
	node.position = bounds.position
	node.size = bounds.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.set("kind", kind)
	parent.add_child(node)
	return node


func _color_rect(parent: Node, node_name: String, bounds: Rect2, color: Color) -> ColorRect:
	var node: ColorRect = ColorRect.new()
	node.name = node_name
	node.position = bounds.position
	node.size = bounds.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.color = color
	parent.add_child(node)
	return node


func _label(parent: Node, node_name: String, value: String, bounds: Rect2, font_size: int, color: Color, important: bool = false) -> Label:
	var label: Label = UIManager.make_label(parent, value, bounds, font_size, color)
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if important:
		label.add_theme_font_override("font", UIManager.get_dialogue_font("important"))
	return label


func _make_ending_button(value: String, bounds: Rect2, action: Callable) -> Button:
	var path: String = String(_assets.get("metal_button", ""))
	if _resource_exists(path):
		return UIManager.make_button(_button_bar, value, bounds, action, path)
	var button: Button = Button.new()
	button.text = value
	button.position = bounds.position
	button.size = bounds.size
	button.add_theme_font_size_override("font_size", 24)
	var metal: StyleBoxFlat = StyleBoxFlat.new()
	metal.bg_color = Color("493e31")
	metal.border_color = Color("9b7a42")
	metal.set_border_width_all(3)
	metal.set_corner_radius_all(5)
	button.add_theme_stylebox_override("normal", metal)
	_button_bar.add_child(button)
	button.pressed.connect(action)
	return button


func _set_text_alpha(heading: float, body: float) -> void:
	_header.modulate.a = heading
	_title.modulate.a = heading
	_divider.modulate.a = heading
	_body.modulate.a = body


func _time(key: String) -> float:
	return float(_timeline.get(key, 0.0))


func _fraction(time: float, start: float, finish: float) -> float:
	return clampf((time - start) / maxf(0.000001, finish - start), 0.0, 1.0)


func _cubic_out(u: float) -> float:
	return 1.0 - pow(1.0 - u, 3.0)


func _layout_rect(key: String) -> Rect2:
	var data: Array = _layout[key]
	return Rect2(float(data[0]), float(data[1]), float(data[2]), float(data[3]))


func _layout_vec(key: String) -> Vector2:
	return _vec(_layout[key])


func _vec(data: Array) -> Vector2:
	return Vector2(float(data[0]), float(data[1]))


func _color(key: String) -> Color:
	return Color(String(_settings.get("colors", {}).get(key, "#ffffff")))
