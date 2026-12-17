extends Control

signal warning_finished(skipped: bool)

const SHADER_ALERT_VIGNETTE: String = "res://shaders/suspicion_alert_vignette.gdshader"
const FONT_IMPORTANT_PATH: String = "res://assets/fonts/SourceHanSerifSC-Medium.otf"
const KRAFT_SPREAD_PATH: String = "res://assets/ui/overlays/liner_clue_kraft_spread.png"
const FALLBACK_PANEL_PATH: String = "res://assets/ui/retro_pack/panel_confirm_popup.png"
const VIEWPORT_SIZE: Vector2 = Vector2(1920, 1080)
const BANNER_BASE_RECT: Rect2 = Rect2(500, 112, 920, 158)
const TRACK_RECT: Rect2 = Rect2(56, 66, 808, 28)

var warning_duration_sec: float = 1.85
var skip_guard_sec: float = 0.35

var _settings: Dictionary = {}
var _timeline: Dictionary = {}
var _payload: Dictionary = {}
var _elapsed_sec: float = 0.0
var _configured: bool = false
var _handed_off: bool = false

var _saved_camera: Camera2D
var _saved_cam_zoom: Vector2 = Vector2(0.833333, 0.833333)
var _saved_cam_offset: Vector2 = Vector2.ZERO
var _camera_captured: bool = false

var _vignette_rect: ColorRect
var _vignette_material: ShaderMaterial
var _banner_root: Control
var _title_label: Label
var _percent_label: Label
var _stamp_box: Panel
var _stamp_label: Label
var _fill_bar: ColorRect
var _fill_sheen: ColorRect
var _fill_edge_glow: ColorRect
var _warning_desc_label: Label


func _ready() -> void:
	name = "SuspicionAlertOverlay"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)


func _exit_tree() -> void:
	_restore_camera()


func configure_suspicion_warning(payload: Dictionary = {}) -> void:
	_settings = GameConfig.get_section("suspicion_chase_cutscene")
	_timeline = _settings.get("timeline", {})
	warning_duration_sec = float(_timeline.get("warning_duration_sec", 1.85))
	skip_guard_sec = float(_timeline.get("warning_skip_guard_sec", 0.35))
	_payload = payload.duplicate(true)
	_elapsed_sec = 0.0
	_configured = true
	_handed_off = false

	_prepare_world_and_hud()
	_capture_camera()

	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_build_scene()
	set_process(true)
	set_warning_time(0.0)


func _prepare_world_and_hud() -> void:
	if not is_instance_valid(UIManager.main):
		return
	if UIManager.main.has_method("hide_location_stamp_now"):
		UIManager.main.call("hide_location_stamp_now")
	else:
		var stamp: Control = UIManager.main.get_node_or_null("TransitionLayer/LocationStamp") as Control
		if stamp != null:
			stamp.hide()
		var fade: ColorRect = UIManager.main.get_node_or_null("TransitionLayer/FadeRect") as ColorRect
		if fade != null:
			fade.color.a = 0.0
	var hud: Control = UIManager.main.get_node_or_null("UILayer/MainHUD") as Control
	if hud != null:
		hud.modulate.a = 1.0
		hud.show()


func _capture_camera() -> void:
	_restore_camera()
	if not is_instance_valid(UIManager.main):
		return
	var world: Node = UIManager.main.get("current_world") as Node
	if not is_instance_valid(world):
		return
	var entry_tween: Tween = world.get("entry_push_tween") as Tween
	if entry_tween != null and entry_tween.is_valid():
		entry_tween.kill()
	var cam: Camera2D = world.get_node_or_null("SceneCamera") as Camera2D
	if cam == null:
		cam = world.get("camera") as Camera2D
	if cam != null:
		_saved_camera = cam
		_saved_cam_zoom = cam.zoom
		_saved_cam_offset = cam.offset
		_camera_captured = true


func _restore_camera() -> void:
	if _camera_captured and is_instance_valid(_saved_camera):
		_saved_camera.zoom = _saved_cam_zoom
		_saved_camera.offset = _saved_cam_offset
	_saved_camera = null
	_camera_captured = false


func _build_scene() -> void:
	# 视觉第 1 层：径向血翳心跳暗角 + 窒息收拢（shaders/suspicion_alert_vignette.gdshader）
	_vignette_rect = ColorRect.new()
	_vignette_rect.name = "AlertBloodVignette"
	_vignette_rect.position = Vector2.ZERO
	_vignette_rect.size = VIEWPORT_SIZE
	_vignette_rect.color = Color.WHITE
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(SHADER_ALERT_VIGNETTE):
		_vignette_material = ShaderMaterial.new()
		_vignette_material.shader = load(SHADER_ALERT_VIGNETTE) as Shader
		_vignette_material.set_shader_parameter("alert_intensity", 0.15)
		_vignette_material.set_shader_parameter("pulse_beat", 0.0)
		_vignette_material.set_shader_parameter("suffocate_close", 0.0)
		_vignette_material.set_shader_parameter("time_sec", 0.0)
		_vignette_material.set_shader_parameter("crimson_color", Color(0.46, 0.07, 0.07, 1.0))
		_vignette_material.set_shader_parameter("dark_void_color", Color(0.055, 0.043, 0.035, 1.0))
		_vignette_material.set_shader_parameter("focus_uv", Vector2(0.50, 0.50))
		_vignette_material.set_shader_parameter("vein_detail", 0.58)
		_vignette_material.set_shader_parameter("aspect_ratio", 1.777778)
		_vignette_rect.material = _vignette_material
	else:
		_vignette_rect.color = Color(0.28, 0.05, 0.05, 0.35)
	add_child(_vignette_rect)

	# 视觉第 2 层：1999 复古物证手账风「怀疑值满溢」顶部警报横幅
	_banner_root = Control.new()
	_banner_root.name = "SuspicionWarningBanner"
	_banner_root.position = BANNER_BASE_RECT.position
	_banner_root.size = BANNER_BASE_RECT.size
	_banner_root.pivot_offset = BANNER_BASE_RECT.size * 0.5
	_banner_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner_root)

	# 底层暖黑投影 + 深胡桃木装裱底框
	var shadow_frame: Panel = Panel.new()
	shadow_frame.name = "BannerShadowFrame"
	shadow_frame.position = Vector2.ZERO
	shadow_frame.size = BANNER_BASE_RECT.size
	shadow_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_style: StyleBoxFlat = StyleBoxFlat.new()
	frame_style.bg_color = Color(0.15, 0.10, 0.07, 0.96)
	frame_style.border_color = Color("3a2618")
	frame_style.set_border_width_all(3)
	frame_style.set_corner_radius_all(4)
	frame_style.shadow_color = Color(0.04, 0.025, 0.018, 0.84)
	frame_style.shadow_size = 20
	frame_style.shadow_offset = Vector2(0, 9)
	shadow_frame.add_theme_stylebox_override("panel", frame_style)
	_banner_root.add_child(shadow_frame)

	# 做旧牛皮纸底板（优先复用手账牛皮纸纹理，缺图优雅回退九宫格/暖纸色）
	var paper_rect: Rect2 = Rect2(5, 5, BANNER_BASE_RECT.size.x - 10.0, BANNER_BASE_RECT.size.y - 10.0)
	if ResourceLoader.exists(KRAFT_SPREAD_PATH, "Texture2D"):
		var kraft_tex: Texture2D = load(KRAFT_SPREAD_PATH) as Texture2D
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = kraft_tex
		atlas.region = Rect2(760, 82, 580, 240)
		var paper_node: TextureRect = TextureRect.new()
		paper_node.name = "BannerKraftPaper"
		paper_node.texture = atlas
		paper_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		paper_node.stretch_mode = TextureRect.STRETCH_SCALE
		paper_node.position = paper_rect.position
		paper_node.size = paper_rect.size
		paper_node.modulate = Color(1.06, 1.01, 0.94, 1.0)
		paper_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_banner_root.add_child(paper_node)
	else:
		var fallback_path: String = UIManager.skin_path("popup_panel", FALLBACK_PANEL_PATH)
		if not fallback_path.is_empty() and ResourceLoader.exists(fallback_path, "Texture2D"):
			var np: NinePatchRect = UIManager.make_nine_patch(
				_banner_root, fallback_path, paper_rect,
				UIManager.skin_margins("popup_panel", Vector4(12, 20, 12, 18)), 1.0
			)
			np.name = "BannerKraftPaper"
		else:
			var flat_paper: ColorRect = ColorRect.new()
			flat_paper.name = "BannerKraftPaper"
			flat_paper.position = paper_rect.position
			flat_paper.size = paper_rect.size
			flat_paper.color = Color("d8bf94")
			flat_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_banner_root.add_child(flat_paper)

	# 浅羊皮纸微亮柔层 + 深褐双线手账内框 (#4a3423)
	var inner_border: Panel = Panel.new()
	inner_border.name = "BannerInnerBorder"
	inner_border.position = Vector2(12, 12)
	inner_border.size = BANNER_BASE_RECT.size - Vector2(24, 24)
	inner_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inner_style: StyleBoxFlat = StyleBoxFlat.new()
	inner_style.bg_color = Color(0.96, 0.90, 0.78, 0.22)
	inner_style.border_color = Color("4a3423")
	inner_style.set_border_width_all(2)
	inner_style.set_corner_radius_all(2)
	inner_border.add_theme_stylebox_override("panel", inner_style)
	_banner_root.add_child(inner_border)

	var hairline_border: Panel = Panel.new()
	hairline_border.name = "BannerHairlineBorder"
	hairline_border.position = Vector2(17, 17)
	hairline_border.size = BANNER_BASE_RECT.size - Vector2(34, 34)
	hairline_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hair_style: StyleBoxFlat = StyleBoxFlat.new()
	hair_style.bg_color = Color.TRANSPARENT
	hair_style.border_color = Color(0.463, 0.173, 0.161, 0.36)
	hair_style.set_border_width_all(1)
	hairline_border.add_theme_stylebox_override("panel", hair_style)
	_banner_root.add_child(hairline_border)

	# 四角复古红铜图钉
	UIManager.make_pin(_banner_root, Vector2(24, 24), "PinTopLeft")
	UIManager.make_pin(_banner_root, Vector2(BANNER_BASE_RECT.size.x - 24.0, 24), "PinTopRight")
	UIManager.make_pin(_banner_root, Vector2(24, BANNER_BASE_RECT.size.y - 24.0), "PinBottomLeft")
	UIManager.make_pin(_banner_root, Vector2(BANNER_BASE_RECT.size.x - 24.0, BANNER_BASE_RECT.size.y - 24.0), "PinBottomRight")

	var important_font: Font = _resolve_important_font()

	# 顶行左：思源宋体 26px 暗红标题「父母警觉度」
	_title_label = UIManager.make_label(_banner_root, "父母警觉度", Rect2(56, 20, 220, 38), 26, Color("5c1916"))
	_title_label.name = "AlertTitleLabel"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	if important_font != null:
		_title_label.add_theme_font_override("font", important_font)

	# 顶行右端数值（74% -> 100% 猩红闪烁，对齐进度条右端 x=864）
	_percent_label = UIManager.make_label(_banner_root, "74%", Rect2(760, 20, 104, 38), 26, Color("5c1916"))
	_percent_label.name = "AlertPercentLabel"
	_percent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_percent_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	if important_font != null:
		_percent_label.add_theme_font_override("font", important_font)

	# 顶行右侧朱砂双线方印章「【 满 溢 · 暴 露 】」（t = 0.42s 砸下，微倾 -5°）
	_stamp_box = Panel.new()
	_stamp_box.name = "OverflowSealStamp"
	_stamp_box.position = Vector2(532, 13)
	_stamp_box.size = Vector2(214, 38)
	_stamp_box.pivot_offset = _stamp_box.size * 0.5
	_stamp_box.rotation_degrees = -5.0
	_stamp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stamp_outer_style: StyleBoxFlat = StyleBoxFlat.new()
	stamp_outer_style.bg_color = Color(0.54, 0.14, 0.12, 0.14)
	stamp_outer_style.border_color = Color("762c29")
	stamp_outer_style.set_border_width_all(3)
	stamp_outer_style.set_corner_radius_all(2)
	_stamp_box.add_theme_stylebox_override("panel", stamp_outer_style)
	_banner_root.add_child(_stamp_box)

	var stamp_inner: Panel = Panel.new()
	stamp_inner.name = "StampInnerFrame"
	stamp_inner.position = Vector2(4, 4)
	stamp_inner.size = _stamp_box.size - Vector2(8, 8)
	stamp_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stamp_inner_style: StyleBoxFlat = StyleBoxFlat.new()
	stamp_inner_style.bg_color = Color.TRANSPARENT
	stamp_inner_style.border_color = Color("762c29")
	stamp_inner_style.set_border_width_all(1)
	stamp_inner.add_theme_stylebox_override("panel", stamp_inner_style)
	_stamp_box.add_child(stamp_inner)

	_stamp_label = UIManager.make_label(_stamp_box, "【 满 溢 · 暴 露 】", Rect2(4, 1, _stamp_box.size.x - 8.0, _stamp_box.size.y - 2.0), 18, Color("762c29"))
	_stamp_label.name = "StampTextLabel"
	_stamp_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	if important_font != null:
		_stamp_label.add_theme_font_override("font", important_font)
	_stamp_box.visible = false

	# 中行：复古深褐凹槽刻度轨道 Rect2(56, 66, 808, 28)
	var track_bg: Panel = Panel.new()
	track_bg.name = "SuspicionGaugeTrack"
	track_bg.position = TRACK_RECT.position
	track_bg.size = TRACK_RECT.size
	track_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track_style: StyleBoxFlat = StyleBoxFlat.new()
	track_style.bg_color = Color("211611")
	track_style.border_color = Color("7c5d3b")
	track_style.set_border_width_all(2)
	track_style.set_corner_radius_all(2)
	track_bg.add_theme_stylebox_override("panel", track_style)
	_banner_root.add_child(track_bg)

	# 内部血墨填充条
	_fill_bar = ColorRect.new()
	_fill_bar.name = "SuspicionFillBar"
	_fill_bar.position = Vector2(3, 3)
	_fill_bar.size = Vector2(0, TRACK_RECT.size.y - 6.0)
	_fill_bar.color = Color("7c1d1a")
	_fill_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track_bg.add_child(_fill_bar)

	_fill_sheen = ColorRect.new()
	_fill_sheen.name = "SuspicionFillSheen"
	_fill_sheen.position = Vector2(3, 3)
	_fill_sheen.size = Vector2(0, 5)
	_fill_sheen.color = Color(0.92, 0.36, 0.30, 0.36)
	_fill_sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track_bg.add_child(_fill_sheen)

	_fill_edge_glow = ColorRect.new()
	_fill_edge_glow.name = "SuspicionFillEdge"
	_fill_edge_glow.position = Vector2(3, 3)
	_fill_edge_glow.size = Vector2(6, TRACK_RECT.size.y - 6.0)
	_fill_edge_glow.color = Color(0.96, 0.42, 0.34, 0.72)
	_fill_edge_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track_bg.add_child(_fill_edge_glow)

	# 10 等分复古黄铜细刻度线
	for tick_idx: int in range(1, 10):
		var tick: ColorRect = ColorRect.new()
		tick.name = "GaugeTick_%d" % tick_idx
		var tick_x: float = 3.0 + (TRACK_RECT.size.x - 6.0) * (float(tick_idx) / 10.0)
		var is_major: bool = (tick_idx == 5)
		var tick_h: float = TRACK_RECT.size.y - 6.0 if is_major else (TRACK_RECT.size.y - 12.0)
		tick.position = Vector2(roundf(tick_x), 3.0 if is_major else 6.0)
		tick.size = Vector2(2.0 if is_major else 1.0, tick_h)
		tick.color = Color(0.84, 0.68, 0.45, 0.62 if is_major else 0.42)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track_bg.add_child(tick)

	# 底行：22px 深褐偏红警示语
	_warning_desc_label = UIManager.make_label(
		_banner_root,
		"父母已察觉你的调查异样——快逃回房间！",
		Rect2(56, 104, 808, 36),
		22,
		Color("30291f")
	)
	_warning_desc_label.name = "AlertDescLabel"
	_warning_desc_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	if UIManager.ui_main_font != null:
		_warning_desc_label.add_theme_font_override("font", UIManager.ui_main_font)


func _resolve_important_font() -> Font:
	if ResourceLoader.exists(FONT_IMPORTANT_PATH, "FontFile"):
		return load(FONT_IMPORTANT_PATH) as Font
	if UIManager.has_method("get_dialogue_font"):
		return UIManager.get_dialogue_font("important")
	return null


func _process(delta: float) -> void:
	if _handed_off or not _configured:
		return
	_elapsed_sec += maxf(delta, 0.0)
	if _elapsed_sec >= warning_duration_sec:
		set_warning_time(warning_duration_sec)
		finish_and_handoff(false)
		return
	set_warning_time(_elapsed_sec)


func get_warning_time() -> float:
	return _elapsed_sec


func set_warning_time(t: float) -> void:
	if not _configured:
		return
	var clamped: float = clampf(t if is_finite(t) else 0.0, 0.0, warning_duration_sec)
	_elapsed_sec = clamped

	# 1. 径向血翳心跳暗角 + 窒息收拢（0.00–1.52s 双拍重击心跳；1.52–1.85s 窒息收黑）
	var beat1: float = 0.0
	if clamped >= 0.14 and clamped <= 0.46:
		var w1: float = sin(_fraction(clamped, 0.14, 0.46) * PI)
		var pk1: float = exp(-pow((clamped - 0.27) / 0.065, 2.0)) * 0.72 + exp(-pow((clamped - 0.37) / 0.055, 2.0)) * 0.56
		beat1 = clampf(pk1 * (0.35 + 0.65 * w1), 0.0, 0.74)

	var beat2: float = 0.0
	if clamped >= 0.82 and clamped <= 1.22:
		var w2: float = sin(_fraction(clamped, 0.82, 1.22) * PI)
		var pk2: float = exp(-pow((clamped - 0.96) / 0.070, 2.0)) * 0.88 + exp(-pow((clamped - 1.07) / 0.065, 2.0)) * 0.82
		beat2 = clampf(pk2 * (0.35 + 0.65 * w2), 0.0, 0.88)

	var pulse_beat: float = clampf(maxf(beat1, beat2), 0.0, 0.88)
	var alert_intensity: float = 0.15
	if clamped < 0.42:
		alert_intensity = lerpf(0.15, 0.76, _cubic_out(_fraction(clamped, 0.0, 0.42)))
	elif clamped < 1.52:
		alert_intensity = lerpf(0.76, 0.86, _fraction(clamped, 0.42, 1.52))
	else:
		alert_intensity = 0.86

	var suffocate_close: float = 0.0
	if clamped >= 1.52:
		var s_u: float = _fraction(clamped, 1.52, warning_duration_sec)
		suffocate_close = clampf(pow(s_u, 1.28), 0.0, 1.0)

	if _vignette_material != null:
		_vignette_material.set_shader_parameter("alert_intensity", alert_intensity)
		_vignette_material.set_shader_parameter("pulse_beat", pulse_beat)
		_vignette_material.set_shader_parameter("suffocate_close", suffocate_close)
		_vignette_material.set_shader_parameter("time_sec", clamped)

	# 2. 联动 S2 SceneCamera 压迫微推 (0.833333 -> 0.90) + 衰减震屏 (±7px)
	if _camera_captured and is_instance_valid(_saved_camera):
		var push_u: float = smoothstep(0.0, 1.0, _fraction(clamped, 0.0, 1.52))
		var target_base_zoom: float = maxf(_saved_cam_zoom.x, 0.833333)
		var zoom_val: float = lerpf(target_base_zoom, 0.90, push_u) + pulse_beat * 0.014 + suffocate_close * 0.015
		_saved_camera.zoom = Vector2(zoom_val, zoom_val)
		var shake_env: float = clampf(pulse_beat * 0.95 + (0.28 if clamped >= 0.42 and clamped < 1.52 else 0.0), 0.0, 1.0) * (1.0 - suffocate_close * 0.85)
		var stamp_kick: float = exp(-maxf(0.0, clamped - 0.42) * 22.0) * (1.0 if clamped >= 0.42 and clamped < 0.62 else 0.0)
		var cam_shake: Vector2 = Vector2(
			sin(clamped * 68.0) * 6.8 * shake_env + sin(clamped * 112.0) * 2.4 * stamp_kick,
			cos(clamped * 54.0) * 5.2 * shake_env + 4.8 * stamp_kick
		)
		_saved_camera.offset = _saved_cam_offset + cam_shake

	# 3. 顶部 1999 手账风警报横幅：0.06–0.42s 由 74% 急冲至 100%，0.42s 印章砸下，0.42–1.58s 过载抖动
	var fill_ratio: float = 0.74
	if clamped >= 0.06 and clamped < 0.42:
		var surge_u: float = _fraction(clamped, 0.06, 0.42)
		fill_ratio = lerpf(0.74, 1.00, pow(surge_u, 0.84))
	elif clamped >= 0.42:
		fill_ratio = 1.00

	var max_fill_w: float = TRACK_RECT.size.x - 6.0
	var cur_fill_w: float = max_fill_w * fill_ratio
	_fill_bar.size = Vector2(cur_fill_w, TRACK_RECT.size.y - 6.0)
	_fill_sheen.size = Vector2(cur_fill_w, 5.0)
	_fill_edge_glow.position = Vector2(maxf(3.0, 3.0 + cur_fill_w - 6.0), 3.0)
	_fill_edge_glow.visible = fill_ratio > 0.02

	var max_pulse: float = 0.0
	if clamped >= 0.42:
		max_pulse = 0.5 + 0.5 * sin((clamped - 0.42) * 18.0)
		var bar_col: Color = Color("7c1d1a").lerp(Color("a82420"), clampf(max_pulse * 0.72 + pulse_beat * 0.45, 0.0, 1.0))
		_fill_bar.color = bar_col
		_fill_edge_glow.color = Color(1.0, 0.54, 0.42, 0.55 + 0.35 * max_pulse)
	else:
		var rise_t: float = _fraction(clamped, 0.06, 0.42)
		_fill_bar.color = Color("7c1d1a").lerp(Color("94201c"), rise_t * 0.65)
		_fill_edge_glow.color = Color(0.95, 0.44, 0.34, 0.65)

	var pct_int: int = clampi(int(round(fill_ratio * 100.0)), 0, 100)
	_percent_label.text = "%d%%" % pct_int
	if clamped >= 0.42:
		var flash_col: Color = Color("7c1d1a").lerp(Color("c92622"), 0.35 + 0.65 * max_pulse)
		_percent_label.add_theme_color_override("font_color", flash_col)
		_warning_desc_label.add_theme_color_override("font_color", Color("30291f").lerp(Color("5c1916"), 0.35 + 0.25 * max_pulse))
	else:
		_percent_label.add_theme_color_override("font_color", Color("5c1916"))
		_warning_desc_label.add_theme_color_override("font_color", Color("30291f"))

	# 朱砂双线方印章「【 满 溢 · 暴 露 】」于 0.42s 砸下
	if clamped >= 0.42:
		_stamp_box.visible = true
		var stamp_u: float = _fraction(clamped, 0.42, 0.53)
		var stamp_scale: float = 1.0
		if stamp_u < 0.72:
			stamp_scale = lerpf(2.05, 0.94, _cubic_out(stamp_u / 0.72))
		else:
			stamp_scale = lerpf(0.94, 1.00, smoothstep(0.0, 1.0, (stamp_u - 0.72) / 0.28))
		_stamp_box.scale = Vector2.ONE * stamp_scale
		_stamp_box.rotation_degrees = -5.0 + sin((clamped - 0.42) * 42.0) * 0.9 * exp(-(clamped - 0.42) * 16.0)
		_stamp_box.modulate = Color(1.0, 1.0, 1.0, lerpf(0.32, 0.96, _cubic_out(stamp_u)))
	else:
		_stamp_box.visible = false

	# 横幅入场、满值撞击震颤与窒息淡出
	var entry_u: float = _cubic_out(_fraction(clamped, 0.0, 0.16))
	var entry_y: float = lerpf(-16.0, 0.0, entry_u)
	var banner_jitter: Vector2 = Vector2.ZERO
	if clamped >= 0.42 and clamped < 1.58:
		var slam_bump: float = sin(_fraction(clamped, 0.42, 0.54) * PI) * 5.2 if clamped < 0.54 else 0.0
		var fade_out_j: float = 1.0 - smoothstep(1.42, 1.58, clamped)
		banner_jitter = Vector2(
			sin(clamped * 94.0) * 2.4 + cos(clamped * 138.0) * 0.8,
			cos(clamped * 82.0) * 1.9 + slam_bump
		) * fade_out_j
	var banner_alpha: float = entry_u * (1.0 - smoothstep(1.52, 1.76, clamped))
	_banner_root.position = BANNER_BASE_RECT.position + Vector2(0.0, entry_y) + banner_jitter
	_banner_root.modulate = Color(1.0, 1.0, 1.0, clampf(banner_alpha, 0.0, 1.0))
	_banner_root.visible = banner_alpha > 0.005


func is_mandatory() -> bool:
	return true


func finish_and_handoff(skipped: bool = false) -> void:
	if _handed_off:
		return
	_handed_off = true
	set_process(false)
	_restore_camera()
	warning_finished.emit(skipped)
	UIManager.suspicion_warning_finished.emit(skipped)
	var chase_payload: Dictionary = _payload.duplicate(true)
	chase_payload["skip_preroll"] = true
	UIManager.show_suspicion_chase_cutscene(chase_payload)


func _input(event: InputEvent) -> void:
	_try_skip(event)


func _unhandled_input(event: InputEvent) -> void:
	_try_skip(event)


func _try_skip(event: InputEvent) -> void:
	if UIManager.is_gm_open() or _handed_off or not is_visible_in_tree() or UIManager.overlay_stack.is_empty() or UIManager.overlay_stack.back() != self:
		return
	if _elapsed_sec < skip_guard_sec:
		return
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var pressed: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]
	if clicked or pressed or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		finish_and_handoff(true)


func _fraction(value: float, start: float, end: float) -> float:
	if end <= start:
		return 1.0 if value >= end else 0.0
	return clampf((value - start) / (end - start), 0.0, 1.0)


func _cubic_out(value: float) -> float:
	var clamped: float = clampf(value, 0.0, 1.0)
	return 1.0 - pow(1.0 - clamped, 3.0)
