extends Control

signal chase_phase_changed(phase_index: int, phase_name: String)
signal chase_shot_changed(shot_id: String)
signal chase_handoff_requested(skipped: bool)
signal chase_sfx_cue(cue_id: String, params: Dictionary)

enum ChasePhase {
	PREROLL = 0,
	SHOT1_AMBUSH = 1,
	SHOT2_FLEE = 2,
	SHOT3_THROW_SLAM = 3,
	SHOT4_DOOR_SPLIT = 4,
	SHOT5_PULL_AXE = 5,
	SHOT5B_ARM_REACH_BOLT = 6,
	SHOT6_MOTHER_EYE = 7,
	END_BLACKOUT = 8,
	HANDED_OFF = 9,
}

const FALLBACK_ART: Script = preload("res://scripts/ui/SuspicionChaseFallbackArt.gd")
const PHASE_NAMES: Array[String] = [
	"PREROLL", "SHOT1_AMBUSH", "SHOT2_FLEE", "SHOT3_THROW_SLAM",
	"SHOT4_DOOR_SPLIT", "SHOT5_PULL_AXE", "SHOT5B_ARM_REACH_BOLT",
	"SHOT6_MOTHER_EYE", "END_BLACKOUT", "HANDED_OFF",
]
const SUBTITLE_FONT_PATH: String = "res://assets/fonts/SourceHanSerifSC-Medium.otf"
const SHADER_ALERT_VIGNETTE: String = "res://shaders/suspicion_alert_vignette.gdshader"
const SHADER_DOOR_SWING: String = "res://shaders/chase_door_swing.gdshader"
const SHADER_FATHER_3D_LUNGE: String = "res://shaders/chase_father_3d_lunge.gdshader"
const SHADER_ENV_RELIGHT: String = "res://shaders/chase_env_relight.gdshader"
const SHADER_HAND_RIM_CLIP: String = "res://shaders/chase_hand_rim_clip.gdshader"
const SHADER_HOLE_BACKDROP: String = "res://shaders/chase_hole_backdrop.gdshader"
const SHADER_CRACK_AO: String = "res://shaders/chase_crack_ao.gdshader"
const VIEWPORT_SIZE: Vector2 = Vector2(1920, 1080)
const SPLINTER_COUNT: int = 14
const DUST_PUFF_COUNT: int = 8
const SHOT3_SLAM_DUST_COUNT: int = 4

const SFX_CUES: Array[Dictionary] = [
	{"time": 0.00, "id": "preroll_heartbeat", "params": {"beats": 2}},
	{"time": 0.40, "id": "shot1_ambush_sting", "params": {"shot": "SHOT_01_AMBUSH"}},
	{"time": 0.90, "id": "shot1_axe_glint", "params": {"x": 676, "y": 916}},
	{"time": 2.35, "id": "shot2_flee_footsteps_start", "params": {"hz": 5.2}},
	{"time": 4.45, "id": "shot3_father_charge_lunge", "params": {"shot": "SHOT_03_THROW_SLAM"}},
	{"time": 4.92, "id": "shot3_door_hinge_creak", "params": {"heavy": true}},
	{"time": 5.04, "id": "shot3_father_axe_downswing", "params": {"overhead_chop": true}},
	{"time": 5.10, "id": "shot3_door_swing_slam", "params": {"duration": 0.38}},
	{"time": 5.48, "id": "shot3_door_shut_thud", "params": {"heavy": true, "rebound": true}},
	{"time": 5.73, "id": "shot3_bolt_slide_scrape", "params": {"iron_rod": true}},
	{"time": 6.04, "id": "shot3_bolt_latch_lock", "params": {"locked": true, "clink": true}},
	{"time": 6.45, "id": "axe_chop_door_first", "params": {"split_crack": true, "lamp_flicker": 1}},
	{"time": 6.55, "id": "shot4_child_fall_floor", "params": {"breath_hz": 0.9}},
	{"time": 7.15, "id": "axe_chop_door_break", "params": {"embedded_blade": true, "lamp_flicker": 3}},
	{"time": 9.45, "id": "shot5_corridor_silence", "params": {"shadow_approach": true}},
	{"time": 10.05, "id": "shot5_axe_wrench_stuck", "params": {"jammed": true, "dir": "left"}},
	{"time": 10.52, "id": "shot5_axe_wrench_loosen", "params": {"wood_creak": true, "dir": "right"}},
	{"time": 11.32, "id": "axe_pull_out_pop", "params": {"recoil": true, "depth_pull": true}},
	{"time": 12.12, "id": "shot5b_arm_thrust_crack", "params": {"shot": "SHOT_05B_ARM_REACH_BOLT"}},
	{"time": 12.48, "id": "shot5b_door_ram_impact", "params": {"ram_index": 1, "bolt_rattle": true}},
	{"time": 12.82, "id": "shot5b_door_ram_impact", "params": {"ram_index": 2, "bolt_rattle": true}},
	{"time": 13.52, "id": "shot5b_door_ram_impact", "params": {"ram_index": 3, "bolt_rattle": true}},
	{"time": 14.20, "id": "shot5b_arm_withdraw", "params": {"exhausted": true}},
	{"time": 14.40, "id": "father_brace_door_rim", "params": {"wood_creak": true}},
	{"time": 14.55, "id": "shot6_mother_eye_approach", "params": {"corridor_dark": true, "father_peep": true}},
	{"time": 15.45, "id": "shot6_mother_whisper", "params": {"text": "智勇，把门打开。"}},
]

var chase_phase: int = ChasePhase.PREROLL
var phase_name: String = "PREROLL"
var shot_id: String = "PRE_ROLL"
var uses_formal_parents_ambush: bool = false
var uses_formal_corridor_flee: bool = false
var uses_formal_father_throw: bool = false
var uses_formal_father_charge: bool = false
var uses_formal_door_intact: bool = false
var uses_formal_door_frame_fg: bool = false
var uses_formal_door_split_first: bool = false
var uses_formal_door_cracked_fg: bool = false
var uses_formal_flying_axe_sharp: bool = false
var uses_formal_flying_axe_spin_blur: bool = false
var uses_formal_embedded_axe_blade: bool = false
var uses_formal_wood_splinters: bool = false
var uses_formal_child_hands: bool = false
var uses_formal_father_pull_hand: bool = false
var uses_formal_father_arm_reach_bolt: bool = false
var uses_formal_mother_eye_socket: bool = false
var uses_formal_mother_eye_pupil: bool = false

var _settings: Dictionary = {}
var _timeline: Dictionary = {}
var _layout: Dictionary = {}
var _eye_rig: Dictionary = {}
var _colors: Dictionary = {}
var _assets: Dictionary = {}
var _payload: Dictionary = {}
var _start_time_sec: float = 0.0
var _elapsed_sec: float = 0.0
var _last_cue_time: float = -1.0
var _handed_off: bool = false
var _configured: bool = false
var _reported_phase: int = -1
var _reported_shot: String = ""
var _breath_offset: Vector2 = Vector2.ZERO
var _subtitle_base_pos: Vector2 = Vector2(320, 910)
var _splinter_cell_size: Vector2 = Vector2(170, 256)
var _shot3_current_cp: float = 0.0
var _shot3_slam_offset: Vector2 = Vector2.ZERO
var _shot3_slam_scale: float = 1.0

var _blur_backdrop: ColorRect
var _blur_material: ShaderMaterial
var _crimson_rim: Control
var _crimson_rim_material: ShaderMaterial
var _stage_root: Control
var _shot1_ambush: Control
var _shot1_lamp_glow: TextureRect
var _shot1_axe_glint: TextureRect
var _shot2_flee: Control
var _shot3_group: Control
var _shot3_corridor_void: ColorRect
var _father_room_bg: TextureRect
var _father_charge_bg: Control
var _father_body_fg: TextureRect
var _father_axe_arm_fg: TextureRect
var _father_body_material: ShaderMaterial
var _father_axe_arm_material: ShaderMaterial
var _uses_25d_father_rig: bool = false
var _intact_door_swing: TextureRect
var _door_swing_material: ShaderMaterial
var _door_frame_fg: TextureRect
var _wall_lamp_alcove_fg: TextureRect
var _shot3_lamp_glow: TextureRect
var _shot3_lamp_core: TextureRect
var _shot3_slam_dust: Array[TextureRect] = []
var _intact_door_slide: Control
var _door_bolt_rig: Control
var _bolt_rod_shadow: TextureRect
var _bolt_rod: TextureRect
var _bolt_keeper_cap: TextureRect
var _bolt_handle_shadow: TextureRect
var _grips: Array[Control] = []
var _bolt_handle: TextureRect
var _bolt_lock_glint: TextureRect
var _uses_bolt_lock_rig: bool = false
var _door_climax_stage: Control
var _exterior_night_blurred: Control
var _exterior_material: ShaderMaterial
var _embedded_axe_blade: Control
var _embedded_axe_material: ShaderMaterial
var _mother_eye_rig: Control
var _mother_socket_base: Control
var _eyelid_aperture_mask: Polygon2D
var _eyelid_aperture_mask_left: Polygon2D
var _eyelid_aperture_mask_right: Polygon2D
var _mother_pupil_sprite: Control
var _mother_pupil_left: Control
var _mother_pupil_right: Control
var _upper_lid_shadow: Polygon2D
var _upper_lid_shadow_left: Polygon2D
var _upper_lid_shadow_right: Polygon2D
var _crack_inner_ao: ColorRect
var _crack_ao_material: ShaderMaterial
var _first_split_door: Control
var _cracked_door_fg: Control
var _father_reach_arm: Control
var _father_reach_material: ShaderMaterial
var _inner_wall: Control
var _splinter_mask: Control
var _face_bridge: Control
var _father_pull_hand: Control
var _father_hand_material: ShaderMaterial
var _bolt_rattle_glint: TextureRect
var _wall_lamp_glow: TextureRect
var _wall_lamp_core: TextureRect
var _splinter_layer: Control
var _dust_puff_nodes: Array[TextureRect] = []
var _splinter_nodes: Array[Control] = []
var _child_hands_shadow: TextureRect
var _child_hands_fg: Control
var _child_hands_material: ShaderMaterial
var _swing_hand_left_shadow: TextureRect
var _swing_hand_right_shadow: TextureRect
var _swing_hand_left: TextureRect
var _swing_hand_right: TextureRect
var _impact_flash: ColorRect
var _eyelid_vignette: ColorRect
var _eyelid_material: ShaderMaterial
var _whisper_subtitle: Label
var _warm_black_cut: ColorRect
var _skip_hint: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)


func configure_suspicion_chase(payload: Dictionary = {}) -> void:
	_settings = GameConfig.get_section("suspicion_chase_cutscene")
	_timeline = _settings.get("timeline", {})
	_layout = _settings.get("layout", {})
	_eye_rig = _settings.get("eye_rig", {})
	_colors = _settings.get("colors", {})
	_assets = _settings.get("assets", {}).duplicate(true)
	_assets.merge(payload.get("asset_overrides", {}), true)
	_payload = payload.duplicate(true)
	_start_time_sec = _time("preroll_end_sec") if bool(payload.get("skip_preroll", false)) else 0.0
	_elapsed_sec = _start_time_sec
	_last_cue_time = _start_time_sec - 0.001 if _start_time_sec > 0.0 else -1.0
	_handed_off = false
	_configured = true
	_reported_phase = -1
	_reported_shot = ""
	_breath_offset = Vector2.ZERO
	_shot3_current_cp = 0.0
	_shot3_slam_offset = Vector2.ZERO
	_shot3_slam_scale = 1.0
	chase_phase = _phase_at(_start_time_sec)
	phase_name = PHASE_NAMES[chase_phase]
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_build_scene()
	if not chase_phase_changed.is_connected(_relay_phase_changed):
		chase_phase_changed.connect(_relay_phase_changed)
	set_process(true)
	set_timeline_time(_start_time_sec)


func _build_scene() -> void:
	uses_formal_parents_ambush = false
	uses_formal_corridor_flee = false
	uses_formal_father_throw = false
	uses_formal_father_charge = false
	uses_formal_door_intact = false
	uses_formal_door_frame_fg = false
	uses_formal_door_split_first = false
	uses_formal_door_cracked_fg = false
	uses_formal_flying_axe_sharp = false
	uses_formal_flying_axe_spin_blur = false
	uses_formal_embedded_axe_blade = false
	uses_formal_wood_splinters = false
	uses_formal_child_hands = false
	uses_formal_father_pull_hand = false
	uses_formal_father_arm_reach_bolt = false
	uses_formal_mother_eye_socket = false
	uses_formal_mother_eye_pupil = false
	_splinter_nodes.clear()
	_dust_puff_nodes.clear()
	_shot3_slam_dust.clear()
	_crimson_rim_material = null
	_door_swing_material = null
	_father_body_material = null
	_father_axe_arm_material = null
	_exterior_material = null
	_embedded_axe_material = null
	_father_reach_material = null
	_father_hand_material = null
	_crack_ao_material = null
	_child_hands_material = null
	_father_room_bg = null
	_father_body_fg = null
	_father_axe_arm_fg = null
	_uses_25d_father_rig = false
	_intact_door_swing = null
	_door_frame_fg = null
	_wall_lamp_alcove_fg = null
	_grips.clear()
	_door_bolt_rig = null
	_bolt_rod_shadow = null
	_bolt_rod = null
	_bolt_keeper_cap = null
	_bolt_handle_shadow = null
	_bolt_handle = null
	_bolt_lock_glint = null
	_uses_bolt_lock_rig = false
	_shot3_corridor_void = null
	_shot3_lamp_glow = null
	_shot3_lamp_core = null
	_father_reach_arm = null
	_bolt_rattle_glint = null
	_child_hands_shadow = null
	_swing_hand_left_shadow = null
	_swing_hand_right_shadow = null
	_swing_hand_left = null
	_swing_hand_right = null
	_eyelid_aperture_mask = null
	_eyelid_aperture_mask_left = null
	_eyelid_aperture_mask_right = null
	_mother_pupil_sprite = null
	_mother_pupil_left = null
	_mother_pupil_right = null
	_upper_lid_shadow = null
	_upper_lid_shadow_left = null
	_upper_lid_shadow_right = null

	_blur_backdrop = UIManager.make_backdrop(self)
	_blur_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blur_material = _blur_backdrop.material as ShaderMaterial
	_crimson_rim_material = _make_shader_material(SHADER_ALERT_VIGNETTE)
	if _crimson_rim_material != null:
		var rim_rect: ColorRect = _color_rect(self, "CrimsonAlertRim", Rect2(Vector2.ZERO, VIEWPORT_SIZE), Color.WHITE)
		_crimson_rim_material.set_shader_parameter("alert_intensity", 0.0)
		_crimson_rim_material.set_shader_parameter("pulse_beat", 0.0)
		_crimson_rim_material.set_shader_parameter("suffocate_close", 0.0)
		_crimson_rim_material.set_shader_parameter("time_sec", 0.0)
		_crimson_rim_material.set_shader_parameter("crimson_color", Color(0.46, 0.07, 0.07, 1.0))
		_crimson_rim_material.set_shader_parameter("dark_void_color", Color(0.055, 0.043, 0.035, 1.0))
		_crimson_rim_material.set_shader_parameter("focus_uv", Vector2(0.50, 0.50))
		_crimson_rim_material.set_shader_parameter("vein_detail", 0.55)
		_crimson_rim_material.set_shader_parameter("aspect_ratio", 1.777778)
		rim_rect.material = _crimson_rim_material
		_crimson_rim = rim_rect
	else:
		_crimson_rim = _art_layer(self, "CrimsonAlertRim", "", Rect2(Vector2.ZERO, VIEWPORT_SIZE), "crimson_alert_rim")
	_stage_root = _control(self, "ChaseStageRoot", Rect2(Vector2.ZERO, VIEWPORT_SIZE))
	_stage_root.clip_contents = true

	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_shot1_ambush = _art_layer(_stage_root, "Shot1AmbushLayer", "parents_ambush", Rect2(Vector2.ZERO, VIEWPORT_SIZE), "parents_ambush")
	_shot1_ambush.pivot_offset = VIEWPORT_SIZE * 0.5
	uses_formal_parents_ambush = _shot1_ambush is TextureRect

	var lamp1_pos: Vector2 = _vec(_layout.get("shot1_lamp_pos", [1060, 118]))
	_shot1_lamp_glow = _make_glow_rect(
		_shot1_ambush, "Shot1LampGlow", lamp1_pos, Vector2(440, 440),
		_make_radial_glow_texture(Color(1.0, 0.87, 0.62, 1.0), Color(0.84, 0.50, 0.20, 0.36), Color(0.80, 0.42, 0.14, 0.0)),
		add_mat
	)
	var glint_pos: Vector2 = _vec(_layout.get("shot1_axe_glint_pos", [676, 916]))
	_shot1_axe_glint = _make_glow_rect(
		_shot1_ambush, "Shot1AxeGlint", glint_pos, Vector2(116, 44),
		_make_axe_glint_texture(),
		add_mat
	)

	var bleed: Rect2 = _bleed_rect()
	_shot2_flee = _art_layer(_stage_root, "Shot2FleeLayer", "corridor_flee", bleed, "corridor_flee")
	var door_slit_screen: Vector2 = _vec(_layout.get("shot2_door_slit_screen", [930, 520]))
	_shot2_flee.pivot_offset = door_slit_screen - bleed.position
	uses_formal_corridor_flee = _shot2_flee is TextureRect

	# 镜 3：2.5D 双平面父亲举斧猛扑挥砍 + 内门框后置/壁灯墙套前置零穿模 3D 合门 + 两段式老式铸铁门闩上锁机构
	_shot3_group = _control(_stage_root, "Shot3ThrowGroup", Rect2(Vector2.ZERO, VIEWPORT_SIZE))
	_shot3_group.pivot_offset = VIEWPORT_SIZE * 0.5
	_shot3_corridor_void = _color_rect(_shot3_group, "Shot3CorridorVoid", bleed, Color("0c1118"))

	var charge_path: String = String(_assets.get("father_charge", ""))
	var legacy_throw_path: String = String(_assets.get("father_throw", ""))
	var door_frame_path: String = String(_assets.get("door_frame_fg", ""))
	var alcove_fg_path: String = String(_assets.get("wall_lamp_alcove_fg", ""))
	var room_bg_path: String = String(_assets.get("father_room_bg", ""))
	var body_fg_path: String = String(_assets.get("father_charge_body_fg", ""))
	var axe_arm_fg_path: String = String(_assets.get("father_charge_axe_arm_fg", ""))
	var has_door_frame: bool = _resource_exists(door_frame_path)

	if _resource_exists(charge_path):
		uses_formal_father_charge = true
		if _resource_exists(room_bg_path) and _resource_exists(body_fg_path) and _resource_exists(axe_arm_fg_path):
			_uses_25d_father_rig = true
			var room_rect: TextureRect = TextureRect.new()
			room_rect.name = "FatherRoomBg"
			room_rect.texture = load(room_bg_path) as Texture2D
			room_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			room_rect.stretch_mode = TextureRect.STRETCH_SCALE
			room_rect.position = Vector2.ZERO
			room_rect.size = VIEWPORT_SIZE
			room_rect.pivot_offset = VIEWPORT_SIZE * 0.5
			room_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_shot3_group.add_child(room_rect)
			_father_room_bg = room_rect

			var rig_root: Control = _control(_shot3_group, "FatherChargeBg", Rect2(Vector2.ZERO, VIEWPORT_SIZE))
			rig_root.pivot_offset = VIEWPORT_SIZE * 0.5
			_father_charge_bg = rig_root

			var body_rect: TextureRect = TextureRect.new()
			body_rect.name = "FatherBodyFg"
			body_rect.texture = load(body_fg_path) as Texture2D
			body_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			body_rect.stretch_mode = TextureRect.STRETCH_SCALE
			body_rect.position = Vector2.ZERO
			body_rect.size = VIEWPORT_SIZE
			body_rect.pivot_offset = VIEWPORT_SIZE * 0.5
			body_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_father_body_material = _make_father_lunge_material(false)
			if _father_body_material != null:
				body_rect.material = _father_body_material
			rig_root.add_child(body_rect)
			_father_body_fg = body_rect

			var arm_rect: TextureRect = TextureRect.new()
			arm_rect.name = "FatherAxeArmFg"
			arm_rect.texture = load(axe_arm_fg_path) as Texture2D
			arm_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			arm_rect.stretch_mode = TextureRect.STRETCH_SCALE
			arm_rect.position = Vector2.ZERO
			arm_rect.size = VIEWPORT_SIZE
			arm_rect.pivot_offset = VIEWPORT_SIZE * 0.5
			arm_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_father_axe_arm_material = _make_father_lunge_material(true)
			if _father_axe_arm_material != null:
				arm_rect.material = _father_axe_arm_material
			rig_root.add_child(arm_rect)
			_father_axe_arm_fg = arm_rect
		else:
			# 单层回退亦严格保持 1:1 原始像素宽高比，彻底禁止非等比横向拉伸
			var charge_node: TextureRect = TextureRect.new()
			charge_node.name = "FatherChargeBg"
			charge_node.texture = load(charge_path) as Texture2D
			charge_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			charge_node.stretch_mode = TextureRect.STRETCH_SCALE
			charge_node.position = Vector2.ZERO
			charge_node.size = VIEWPORT_SIZE
			charge_node.pivot_offset = VIEWPORT_SIZE * 0.5
			charge_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_shot3_group.add_child(charge_node)
			_father_charge_bg = charge_node
	elif _resource_exists(legacy_throw_path):
		_father_charge_bg = _art_layer(_shot3_group, "FatherChargeBg", "father_throw", Rect2(Vector2.ZERO, VIEWPORT_SIZE), "father_throw")
		_father_charge_bg.pivot_offset = VIEWPORT_SIZE * 0.5
		uses_formal_father_charge = false
	else:
		_father_charge_bg = _art_layer(_shot3_group, "FatherChargeBg", "", Rect2(Vector2.ZERO, VIEWPORT_SIZE), "father_throw")
		_father_charge_bg.pivot_offset = VIEWPORT_SIZE * 0.5
		uses_formal_father_charge = false

	# 保留磁盘退役资产诊断标志，供历史契约与缺图回退检测
	uses_formal_father_throw = _resource_exists(legacy_throw_path)
	uses_formal_flying_axe_sharp = _resource_exists(String(_assets.get("flying_axe_sharp", "")))
	uses_formal_flying_axe_spin_blur = _resource_exists(String(_assets.get("flying_axe_spin_blur", "")))

	# 内木门框层置于父亲前景之上、向室内开启的旋转木门之下，彻底根治门顶穿入上门框横梁背面的遮挡穿模
	if has_door_frame:
		var frame_rect: TextureRect = TextureRect.new()
		frame_rect.name = "DoorFrameFg"
		frame_rect.texture = load(door_frame_path) as Texture2D
		frame_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame_rect.stretch_mode = TextureRect.STRETCH_SCALE
		frame_rect.position = bleed.position
		frame_rect.size = bleed.size
		frame_rect.pivot_offset = bleed.size * 0.5
		frame_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_shot3_group.add_child(frame_rect)
		_door_frame_fg = frame_rect
		uses_formal_door_frame_fg = true

	var door_intact_path: String = String(_assets.get("door_intact", ""))
	var door_swing_unlocked_path: String = String(_assets.get("door_swing_unlocked", ""))
	var door_unlocked_base_path: String = String(_assets.get("door_unlocked_base", ""))
	var bolt_rod_path: String = String(_assets.get("iron_bolt_rod", ""))
	var bolt_handle_path: String = String(_assets.get("iron_bolt_handle", ""))
	var bolt_keeper_path: String = String(_assets.get("iron_bolt_keeper_cap", ""))
	var can_use_bolt_rig: bool = (
		_resource_exists(door_intact_path)
		and _resource_exists(door_unlocked_base_path)
		and _resource_exists(bolt_rod_path)
		and _resource_exists(bolt_handle_path)
	)

	if _resource_exists(door_intact_path):
		var swing_tex_path: String = door_swing_unlocked_path if (can_use_bolt_rig and _resource_exists(door_swing_unlocked_path)) else door_intact_path
		var swing_rect: TextureRect = TextureRect.new()
		swing_rect.name = "IntactDoorSwing"
		swing_rect.texture = load(swing_tex_path) as Texture2D
		swing_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		swing_rect.stretch_mode = TextureRect.STRETCH_SCALE
		swing_rect.position = bleed.position
		swing_rect.size = bleed.size
		swing_rect.pivot_offset = bleed.size * 0.5
		swing_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_door_swing_material = _make_shader_material(SHADER_DOOR_SWING)
		if _door_swing_material != null:
			_apply_door_swing_base_uniforms(_door_swing_material)
			swing_rect.material = _door_swing_material
		_shot3_group.add_child(swing_rect)
		_intact_door_swing = swing_rect

	# 前景左水泥墙套与悬挑壁灯置于旋转门扇之上，合页藏于止口内且灯泡处于真实前景不穿插
	if has_door_frame and _resource_exists(alcove_fg_path):
		var alcove_rect: TextureRect = TextureRect.new()
		alcove_rect.name = "WallLampAlcoveFg"
		alcove_rect.texture = load(alcove_fg_path) as Texture2D
		alcove_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		alcove_rect.stretch_mode = TextureRect.STRETCH_SCALE
		alcove_rect.position = bleed.position
		alcove_rect.size = bleed.size
		alcove_rect.pivot_offset = bleed.size * 0.5
		alcove_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_shot3_group.add_child(alcove_rect)
		_wall_lamp_alcove_fg = alcove_rect

	if can_use_bolt_rig:
		_uses_bolt_lock_rig = true
		var slide_unlocked: TextureRect = TextureRect.new()
		slide_unlocked.name = "IntactDoorSlide"
		slide_unlocked.texture = load(door_unlocked_base_path) as Texture2D
		slide_unlocked.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		slide_unlocked.stretch_mode = TextureRect.STRETCH_SCALE
		slide_unlocked.position = bleed.position
		slide_unlocked.size = bleed.size
		slide_unlocked.pivot_offset = bleed.size * 0.5
		slide_unlocked.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_shot3_group.add_child(slide_unlocked)
		_intact_door_slide = slide_unlocked
		uses_formal_door_intact = true
		_build_door_bolt_rig(bleed, bolt_rod_path, bolt_handle_path, bolt_keeper_path, add_mat)
	else:
		_intact_door_slide = _art_layer(_shot3_group, "IntactDoorSlide", "door_intact", bleed, "door_intact")
		_intact_door_slide.pivot_offset = bleed.size * 0.5
		uses_formal_door_intact = _intact_door_slide is TextureRect

	var wall_lamp_pos: Vector2 = _vec(_layout.get("wall_lamp_pos", [496, 428]))
	_shot3_lamp_glow = _make_glow_rect(
		_shot3_group, "Shot3LampGlow", wall_lamp_pos, Vector2(560, 560),
		_make_radial_glow_texture(Color(1.0, 0.86, 0.58, 1.0), Color(0.84, 0.48, 0.18, 0.38), Color(0.75, 0.38, 0.12, 0.0)),
		add_mat
	)
	_shot3_lamp_core = _make_glow_rect(
		_shot3_group, "Shot3LampCore", wall_lamp_pos, Vector2(124, 124),
		_make_radial_glow_texture(Color(1.0, 0.97, 0.86, 1.0), Color(1.0, 0.74, 0.36, 0.45), Color(1.0, 0.65, 0.22, 0.0)),
		add_mat
	)

	var slam_dust_tex: Texture2D = _make_dust_puff_texture()
	for sd_idx: int in range(SHOT3_SLAM_DUST_COUNT):
		var sd_puff: TextureRect = TextureRect.new()
		sd_puff.name = "Shot3SlamDust%02d" % sd_idx
		sd_puff.texture = slam_dust_tex
		sd_puff.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sd_puff.stretch_mode = TextureRect.STRETCH_SCALE
		sd_puff.position = Vector2.ZERO
		sd_puff.size = Vector2(180, 180)
		sd_puff.pivot_offset = Vector2(90, 90)
		sd_puff.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_shot3_group.add_child(sd_puff)
		_shot3_slam_dust.append(sd_puff)

	# 镜 4–6：两斧递进破门、拔斧、塞臂够门闩狂撞震门与门缝锁瞳舞台
	_door_climax_stage = _control(_stage_root, "DoorClimaxStage", Rect2(Vector2.ZERO, VIEWPORT_SIZE))
	_door_climax_stage.pivot_offset = _vec(_layout.get("crack_screen_center", [960, 460]))
	_build_exterior_layer()

	_embedded_axe_blade = _art_layer(_door_climax_stage, "EmbeddedAxeBlade", "embedded_axe_blade", Rect2(0, 0, 1024, 1024), "embedded_axe_blade")
	_embedded_axe_blade.pivot_offset = Vector2(512, 512)
	uses_formal_embedded_axe_blade = _embedded_axe_blade is TextureRect
	if uses_formal_embedded_axe_blade:
		_embedded_axe_material = _make_relight_material(0.76, 0.36, 0.85)
		if _embedded_axe_material != null:
			_embedded_axe_blade.material = _embedded_axe_material

	_build_eye_rig()

	_crack_inner_ao = _color_rect(_door_climax_stage, "CrackInnerAO", Rect2(Vector2.ZERO, VIEWPORT_SIZE), Color.WHITE)
	_crack_ao_material = _make_shader_material(SHADER_CRACK_AO)
	if _crack_ao_material != null:
		_crack_ao_material.set_shader_parameter("hole_center_uv", _vec(_layout.get("crack_ao_center_uv", [0.500, 0.426])))
		_crack_ao_material.set_shader_parameter("hole_radii_uv", _vec(_layout.get("crack_ao_radii_uv", [0.046, 0.215])))
		_crack_ao_material.set_shader_parameter("hole_slant", float(_layout.get("crack_ao_slant", 0.206)))
		_crack_ao_material.set_shader_parameter("ao_strength", float(_layout.get("crack_ao_strength", 0.90)))
		_crack_ao_material.set_shader_parameter("lamp_energy", 1.0)
		_crack_inner_ao.material = _crack_ao_material
	else:
		_crack_inner_ao.visible = false

	# 第一斧劈裂过渡门（1:1 像素对齐 2048x1152 @ (-64,-36)；缺图时优雅回退 door_intact 或 FallbackArt）
	var split_first_path: String = String(_assets.get("door_split_first", ""))
	if _resource_exists(split_first_path):
		_first_split_door = _art_layer(_door_climax_stage, "FirstSplitDoorLayer", "door_split_first", bleed, "door_intact")
		uses_formal_door_split_first = _first_split_door is TextureRect
	elif _resource_exists(door_intact_path):
		_first_split_door = _art_layer(_door_climax_stage, "FirstSplitDoorLayer", "door_intact", bleed, "door_intact")
		uses_formal_door_split_first = false
	else:
		_first_split_door = _art_layer(_door_climax_stage, "FirstSplitDoorLayer", "", bleed, "door_intact")
		uses_formal_door_split_first = false
	_first_split_door.pivot_offset = bleed.size * 0.5

	_inner_wall = _art_layer(_door_climax_stage, "CrackInnerWallBg", "door_crack_inner_wall_bg", bleed, "")
	_cracked_door_fg = _art_layer(_door_climax_stage, "CrackedDoorFg", "door_cracked_fg", bleed, "door_cracked_fg")
	_cracked_door_fg.pivot_offset = bleed.size * 0.5
	uses_formal_door_cracked_fg = _cracked_door_fg is TextureRect

	# 镜 5.5 塞入赤裸前臂向铁门闩盲抓（置于 CrackedDoorFg 之上、WallLampGlow 之下）
	_father_reach_arm = _art_layer(_door_climax_stage, "FatherReachArm", "father_arm_reach_bolt", Rect2(0, 0, 1024, 1024), "father_pull_hand")
	_father_reach_arm.pivot_offset = Vector2(512, 512)
	uses_formal_father_arm_reach_bolt = _father_reach_arm is TextureRect
	if uses_formal_father_arm_reach_bolt:
		_father_reach_material = _make_arm_reach_material()
		if _father_reach_material != null:
			_father_reach_arm.material = _father_reach_material

	# 镜 6 撑门大手置于 CrackedDoorFg 之上、WallLampGlow 之下，绕扣右侧锯齿断木正面并带左侧洞口遮罩与手指接触阴影
	_father_pull_hand = _art_layer(_door_climax_stage, "FatherPullHand", "father_pull_hand", Rect2(0, 0, 1024, 1024), "father_pull_hand")
	_father_pull_hand.pivot_offset = Vector2(512, 512)
	uses_formal_father_pull_hand = _father_pull_hand is TextureRect
	if uses_formal_father_pull_hand:
		_father_hand_material = _make_hand_rim_clip_material()
		if _father_hand_material != null:
			_father_pull_hand.material = _father_hand_material
	_splinter_mask = _art_layer(_door_climax_stage, "CrackRightSplinterMaskFg", "door_crack_right_splinter_mask_fg", bleed, "")

	# 镜 5.5 铁门闩受撞震颤微冷金属高光点
	var bolt_pos: Vector2 = _vec(_layout.get("iron_bolt_screen_pos", [1486, 646]))
	_bolt_rattle_glint = _make_glow_rect(
		_door_climax_stage, "BoltRattleGlint", bolt_pos, Vector2(62, 42),
		_make_radial_glow_texture(Color(0.84, 0.90, 0.96, 0.92), Color(0.56, 0.68, 0.80, 0.34), Color(0.32, 0.42, 0.56, 0.0)),
		add_mat
	)

	_wall_lamp_glow = _make_glow_rect(
		_door_climax_stage, "WallLampGlow", wall_lamp_pos, Vector2(560, 560),
		_make_radial_glow_texture(Color(1.0, 0.86, 0.58, 1.0), Color(0.84, 0.48, 0.18, 0.38), Color(0.75, 0.38, 0.12, 0.0)),
		add_mat
	)
	_wall_lamp_core = _make_glow_rect(
		_door_climax_stage, "WallLampCore", wall_lamp_pos, Vector2(124, 124),
		_make_radial_glow_texture(Color(1.0, 0.97, 0.86, 1.0), Color(1.0, 0.74, 0.36, 0.45), Color(1.0, 0.65, 0.22, 0.0)),
		add_mat
	)

	_build_splinter_layer()

	var hands_size: Vector2 = _vec(_layout.get("child_hands_size", [1920, 600]))
	var hands_hidden_y: float = float(_layout.get("child_hands_hidden_y", 720))
	var hands_path: String = String(_assets.get("child_hands_fg", ""))
	var hands_tex: Texture2D = load(hands_path) as Texture2D if _resource_exists(hands_path) else null
	if hands_tex != null:
		var shadow_node: TextureRect = TextureRect.new()
		shadow_node.name = "ChildHandsShadow"
		shadow_node.texture = hands_tex
		shadow_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shadow_node.stretch_mode = TextureRect.STRETCH_SCALE
		shadow_node.position = Vector2(0, hands_hidden_y)
		shadow_node.size = hands_size
		shadow_node.pivot_offset = hands_size * 0.5
		shadow_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage_root.add_child(shadow_node)
		_child_hands_shadow = shadow_node

	_child_hands_fg = _art_layer(_stage_root, "ChildHandsFg", "child_hands_fg", Rect2(Vector2(0, hands_hidden_y), hands_size), "child_hands")
	_child_hands_fg.pivot_offset = hands_size * 0.5
	uses_formal_child_hands = _child_hands_fg is TextureRect
	if uses_formal_child_hands:
		_child_hands_material = _make_relight_material(0.72, 0.36, 0.15)
		if _child_hands_material != null:
			_child_hands_fg.material = _child_hands_material
		if hands_tex != null:
			var left_atlas: AtlasTexture = AtlasTexture.new()
			left_atlas.atlas = hands_tex
			left_atlas.region = Rect2(0, 0, 960, 600)
			var right_atlas: AtlasTexture = AtlasTexture.new()
			right_atlas.atlas = hands_tex
			right_atlas.region = Rect2(960, 0, 960, 600)
			_swing_hand_left_shadow = _make_swing_hand_node(_child_hands_fg, "SwingHandLeftShadow", left_atlas, Vector2(502, 220), null)
			_swing_hand_right_shadow = _make_swing_hand_node(_child_hands_fg, "SwingHandRightShadow", right_atlas, Vector2(456, 220), null)
			_swing_hand_left = _make_swing_hand_node(_child_hands_fg, "SwingHandLeft", left_atlas, Vector2(502, 220), _child_hands_material)
			_swing_hand_right = _make_swing_hand_node(_child_hands_fg, "SwingHandRight", right_atlas, Vector2(456, 220), _child_hands_material)

	_impact_flash = _color_rect(self, "ImpactCrimsonFlash", Rect2(Vector2.ZERO, VIEWPORT_SIZE), Color(0.46, 0.08, 0.08, 0.0))
	_eyelid_vignette = _color_rect(self, "EyelidVignette", Rect2(Vector2.ZERO, VIEWPORT_SIZE), Color.WHITE)
	_eyelid_material = _make_shader_material("res://shaders/eyelid_vignette.gdshader")
	if _eyelid_material != null:
		_eyelid_vignette.material = _eyelid_material

	var subtitle_rect: Rect2 = _rect_from_array(_layout.get("subtitle_rect", [320, 910, 1280, 68]))
	_subtitle_base_pos = subtitle_rect.position
	_whisper_subtitle = Label.new()
	_whisper_subtitle.name = "WhisperSubtitle"
	_whisper_subtitle.position = subtitle_rect.position
	_whisper_subtitle.size = subtitle_rect.size
	_whisper_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_whisper_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_whisper_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_whisper_subtitle.add_theme_font_size_override("font_size", int(_layout.get("subtitle_font_size", 30)))
	_whisper_subtitle.add_theme_color_override("font_color", _color("subtitle"))
	_whisper_subtitle.add_theme_color_override("font_outline_color", Color(0.05, 0.035, 0.03, 0.95))
	_whisper_subtitle.add_theme_constant_override("outline_size", 5)
	var subtitle_font: Font = UIManager.get_dialogue_font("important") if UIManager.has_method("get_dialogue_font") else null
	if ResourceLoader.exists(SUBTITLE_FONT_PATH, "FontFile"):
		subtitle_font = load(SUBTITLE_FONT_PATH) as Font
	if subtitle_font != null:
		_whisper_subtitle.add_theme_font_override("font", subtitle_font)
	_whisper_subtitle.text = String(_settings.get("subtitle_text", "智勇，把门打开。"))
	add_child(_whisper_subtitle)

	_warm_black_cut = _color_rect(self, "WarmBlackCut", Rect2(Vector2.ZERO, VIEWPORT_SIZE), _color("warm_black"))
	_skip_hint = Label.new()
	_skip_hint.name = "SkipHintLabel"
	var hint_rect: Rect2 = _rect_from_array(_layout.get("skip_hint_rect", [1340, 1018, 530, 38]))
	_skip_hint.position = hint_rect.position
	_skip_hint.size = hint_rect.size
	_skip_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_skip_hint.add_theme_font_size_override("font_size", int(_layout.get("skip_hint_font_size", 20)))
	_skip_hint.add_theme_color_override("font_color", _color("skip_hint"))
	_skip_hint.text = String(_settings.get("skip_hint", ""))
	add_child(_skip_hint)


func _build_exterior_layer() -> void:
	var path: String = String(_assets.get("exterior_night_room", ""))
	if _resource_exists(path):
		var full_tex: Texture2D = load(path) as Texture2D
		var crop_rect: Rect2 = _rect_from_array(_layout.get("exterior_crop_rect", [840, 220, 1440, 810]))
		var cropped: AtlasTexture = AtlasTexture.new()
		cropped.atlas = full_tex
		cropped.region = crop_rect
		var texture_node: TextureRect = TextureRect.new()
		texture_node.name = "ExteriorNightBlurred"
		texture_node.texture = cropped
		texture_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture_node.stretch_mode = TextureRect.STRETCH_SCALE
		texture_node.position = Vector2.ZERO
		texture_node.size = VIEWPORT_SIZE
		texture_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_exterior_material = _make_shader_material(SHADER_HOLE_BACKDROP)
		if _exterior_material != null:
			_exterior_material.set_shader_parameter("blur_radius", 3.8)
			_exterior_material.set_shader_parameter("dim_amount", 0.76)
			_exterior_material.set_shader_parameter("corridor_shadow_x", 0.5)
			_exterior_material.set_shader_parameter("corridor_shadow_width", 0.24)
			_exterior_material.set_shader_parameter("corridor_shadow_alpha", 0.0)
			texture_node.material = _exterior_material
		_door_climax_stage.add_child(texture_node)
		_exterior_night_blurred = texture_node
	else:
		_exterior_night_blurred = _color_rect(_door_climax_stage, "ExteriorNightBlurred", Rect2(Vector2.ZERO, VIEWPORT_SIZE), Color("10161c"))


func _build_eye_rig() -> void:
	var socket_size: Vector2 = _vec(_eye_rig.get("socket_size", [1024, 768]))
	_mother_eye_rig = _control(_door_climax_stage, "MotherEyeRig", Rect2(Vector2.ZERO, socket_size))
	_mother_eye_rig.pivot_offset = socket_size * 0.5
	_face_bridge = _art_layer(_mother_eye_rig, "FatherPeepLowerFaceBridge", "father_peep_lower_face_bridge", Rect2(Vector2.ZERO, socket_size), "")
	_mother_socket_base = _art_layer(_mother_eye_rig, "MotherSocketBase", "mother_eye_socket", Rect2(Vector2.ZERO, socket_size), "mother_eye_socket")
	uses_formal_mother_eye_socket = _mother_socket_base is TextureRect

	var left_cfg: Dictionary = _get_eye_unit_config("left_eye")
	var left_unit: Dictionary = _build_single_eye_unit("Left", left_cfg)
	_eyelid_aperture_mask_left = left_unit["mask"] as Polygon2D
	_mother_pupil_left = left_unit["pupil"] as Control
	_upper_lid_shadow_left = left_unit["shadow"] as Polygon2D

	var right_cfg: Dictionary = _get_eye_unit_config("right_eye")
	var right_unit: Dictionary = _build_single_eye_unit("Right", right_cfg)
	_eyelid_aperture_mask_right = right_unit["mask"] as Polygon2D
	_mother_pupil_right = right_unit["pupil"] as Control
	_upper_lid_shadow_right = right_unit["shadow"] as Polygon2D

	# 保留兼容引用指向左眼蒙版/瞳孔/上睑投影，便于测试与外部直接校验
	_eyelid_aperture_mask = _eyelid_aperture_mask_left
	_mother_pupil_sprite = _mother_pupil_left
	_upper_lid_shadow = _upper_lid_shadow_left
	uses_formal_mother_eye_pupil = (_mother_pupil_left is TextureRect) and (_mother_pupil_right is TextureRect)


func _get_eye_unit_config(side: String) -> Dictionary:
	var raw: Variant = _eye_rig.get(side, null)
	if raw is Dictionary and not (raw as Dictionary).is_empty():
		return raw as Dictionary
	if side == "left_eye":
		return {
			"pupil_center": _eye_rig.get("pupil_center", [411.5, 429.5]),
			"pupil_width": _eye_rig.get("pupil_width", 78),
			"aperture": _eye_rig.get("aperture", [
				[352, 439], [359, 431], [370, 424], [384, 418], [398, 415], [412, 414],
				[426, 416], [440, 420], [452, 427], [461, 435], [467, 441], [458, 446],
				[445, 450], [430, 452], [413, 453], [396, 451], [378, 448], [364, 443],
			]),
		}
	return {
		"pupil_center": [658.5, 431.0],
		"pupil_width": _eye_rig.get("pupil_width", 76),
		"aperture": [
			[600, 445], [608, 436], [618, 427], [630, 420], [643, 417], [657, 416],
			[672, 418], [685, 423], [696, 429], [706, 436], [714, 442], [704, 447],
			[690, 450], [675, 452], [659, 453], [642, 452], [626, 451], [611, 448],
		],
	}


func _build_single_eye_unit(suffix: String, cfg: Dictionary) -> Dictionary:
	var mask: Polygon2D = Polygon2D.new()
	mask.name = "EyelidApertureMask" + suffix
	var aperture_points: PackedVector2Array = _points_from_array(cfg.get("aperture", []))
	mask.polygon = aperture_points
	mask.color = Color.WHITE
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_mother_eye_rig.add_child(mask)

	var pupil_width: float = float(cfg.get("pupil_width", 98))
	var pupil: Control = _art_layer(mask, "MotherPupil" + suffix, "mother_eye_pupil", Rect2(0, 0, pupil_width, pupil_width), "mother_eye_pupil")
	pupil.pivot_offset = Vector2(pupil_width, pupil_width) * 0.5

	var shadow: Polygon2D = Polygon2D.new()
	shadow.name = "UpperLidShadow" + suffix
	var custom_shadow: PackedVector2Array = _points_from_array(cfg.get("upper_lid_shadow", []))
	shadow.polygon = custom_shadow if custom_shadow.size() >= 3 else _build_upper_lid_shadow_polygon(aperture_points)
	shadow.color = Color(0.025, 0.018, 0.016, 0.54)
	mask.add_child(shadow)

	return {"mask": mask, "pupil": pupil, "shadow": shadow}


func _points_from_array(raw: Variant) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	if not (raw is Array):
		return points
	for pt: Variant in (raw as Array):
		if pt is Array and (pt as Array).size() >= 2:
			points.append(Vector2(float(pt[0]), float(pt[1])))
	return points


func _build_upper_lid_shadow_polygon(aperture_points: PackedVector2Array) -> PackedVector2Array:
	var n: int = aperture_points.size()
	if n < 4:
		return PackedVector2Array()
	var left_idx: int = 0
	var right_idx: int = 0
	var min_y: float = aperture_points[0].y
	var max_y: float = aperture_points[0].y
	for i: int in range(n):
		var p: Vector2 = aperture_points[i]
		if p.x < aperture_points[left_idx].x:
			left_idx = i
		if p.x > aperture_points[right_idx].x:
			right_idx = i
		min_y = minf(min_y, p.y)
		max_y = maxf(max_y, p.y)
	var eye_h: float = maxf(max_y - min_y, 12.0)

	var path_fwd: Array[Vector2] = []
	var idx: int = left_idx
	for _step: int in range(n):
		path_fwd.append(aperture_points[idx])
		if idx == right_idx:
			break
		idx = (idx + 1) % n

	var path_rev: Array[Vector2] = []
	idx = left_idx
	for _step: int in range(n):
		path_rev.append(aperture_points[idx])
		if idx == right_idx:
			break
		idx = (idx - 1 + n) % n

	var avg_fwd: float = 0.0
	for p: Vector2 in path_fwd:
		avg_fwd += p.y
	avg_fwd /= float(maxi(path_fwd.size(), 1))
	var avg_rev: float = 0.0
	for p: Vector2 in path_rev:
		avg_rev += p.y
	avg_rev /= float(maxi(path_rev.size(), 1))
	var upper_arc: Array[Vector2] = path_fwd if avg_fwd <= avg_rev else path_rev

	var x_left: float = aperture_points[left_idx].x
	var x_span: float = maxf(aperture_points[right_idx].x - x_left, 1.0)
	var top_pad: float = eye_h * 0.35
	var poly: PackedVector2Array = PackedVector2Array()
	for i: int in range(upper_arc.size()):
		var p: Vector2 = upper_arc[i]
		var x_ext: float = -4.0 if i == 0 else (4.0 if i == upper_arc.size() - 1 else 0.0)
		poly.append(Vector2(p.x + x_ext, p.y - top_pad))
	for i: int in range(upper_arc.size() - 1, -1, -1):
		var p: Vector2 = upper_arc[i]
		var u: float = clampf((p.x - x_left) / x_span, 0.0, 1.0)
		var arch: float = pow(sin(u * PI), 0.70)
		var depth_px: float = eye_h * lerpf(0.18, 0.42, arch)
		var x_ext: float = -4.0 if i == 0 else (4.0 if i == upper_arc.size() - 1 else 0.0)
		poly.append(Vector2(p.x + x_ext, p.y + depth_px))
	return poly


func _reset_single_eye_unit(pupil: Control, shadow: Polygon2D, cfg: Dictionary) -> void:
	if pupil != null:
		var pupil_width: float = float(cfg.get("pupil_width", 98))
		var pupil_vec: Vector2 = Vector2(pupil_width, pupil_width)
		var pupil_center: Vector2 = _vec(cfg.get("pupil_center", [512, 384]))
		pupil.position = pupil_center - pupil_vec * 0.5
		pupil.size = pupil_vec
		pupil.pivot_offset = pupil_vec * 0.5
		pupil.scale = Vector2.ONE
		pupil.modulate = Color(String(_colors.get("pupil_tint", "#ebb88f")))
	if shadow != null:
		shadow.position = Vector2.ZERO
		shadow.color = Color(0.025, 0.018, 0.016, 0.54)


func _build_splinter_layer() -> void:
	_splinter_layer = _control(_door_climax_stage, "SplinterBurstLayer", Rect2(Vector2.ZERO, VIEWPORT_SIZE))
	var dust_tex: Texture2D = _make_dust_puff_texture()
	for d_idx: int in range(DUST_PUFF_COUNT):
		var puff: TextureRect = TextureRect.new()
		puff.name = "DustPuff%02d" % d_idx
		puff.texture = dust_tex
		puff.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		puff.stretch_mode = TextureRect.STRETCH_SCALE
		puff.position = Vector2.ZERO
		puff.size = Vector2(236, 236)
		puff.pivot_offset = Vector2(118, 118)
		puff.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_splinter_layer.add_child(puff)
		_dust_puff_nodes.append(puff)

	var sheet_path: String = String(_assets.get("wood_splinters_sheet", ""))
	var sheet: Texture2D = load(sheet_path) as Texture2D if _resource_exists(sheet_path) else null
	uses_formal_wood_splinters = sheet != null
	var cell_width: int = int(_layout.get("splinter_cell_width", 170))
	var cell_height: int = int(_layout.get("splinter_cell_height", 256))
	var stride_x: int = int(_layout.get("splinter_cell_stride_x", 171))
	_splinter_cell_size = Vector2(cell_width, cell_height)

	for i: int in range(SPLINTER_COUNT):
		var node: Control = _make_splinter_node(sheet, i, cell_width, cell_height, stride_x, "Splinter%02d" % i)
		_splinter_layer.add_child(node)
		_splinter_nodes.append(node)


func _make_splinter_node(sheet: Texture2D, variant_idx: int, cell_width: int, cell_height: int, stride_x: int, node_name: String) -> Control:
	var node: Control
	if sheet != null:
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = sheet
		var column: int = variant_idx % 3
		var row: int = (variant_idx / 3) % 2
		atlas.region = Rect2(column * stride_x, row * cell_height, cell_width, cell_height)
		var sprite: TextureRect = TextureRect.new()
		sprite.texture = atlas
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_SCALE
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node = sprite
	else:
		var fallback: Control = FALLBACK_ART.new() as Control
		fallback.set("kind", "wood_splinters")
		node = fallback
	node.name = node_name
	node.position = Vector2.ZERO
	node.size = Vector2(cell_width, cell_height)
	node.pivot_offset = Vector2(cell_width, cell_height) * 0.5
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


func _process(delta: float) -> void:
	if _handed_off:
		return
	var prev_time: float = _elapsed_sec
	var next_time: float = prev_time + maxf(delta, 0.0)
	var total: float = _time("total_duration_sec")
	if next_time >= total:
		set_timeline_time(total)
		_emit_forward_sfx_cues(prev_time, total)
		finish_and_handoff(false)
		return
	set_timeline_time(next_time)
	_emit_forward_sfx_cues(prev_time, next_time)


func _emit_forward_sfx_cues(prev_time: float, next_time: float) -> void:
	if next_time < prev_time:
		return
	var lower: float = maxf(prev_time, _last_cue_time)
	for cue: Dictionary in SFX_CUES:
		var cue_time: float = float(cue["time"])
		var triggered: bool = false
		if cue_time <= 0.0:
			triggered = _last_cue_time < 0.0 and next_time >= 0.0
		else:
			triggered = cue_time > lower and cue_time <= next_time
		if triggered:
			chase_sfx_cue.emit(String(cue["id"]), (cue["params"] as Dictionary).duplicate(true))
	_last_cue_time = maxf(_last_cue_time, next_time)


func set_timeline_time(t: float) -> void:
	if _handed_off or not _configured or _blur_material == null:
		return
	var clamped: float = clampf(t if is_finite(t) else 0.0, 0.0, _time("total_duration_sec"))
	if clamped < _last_cue_time:
		_last_cue_time = clamped
	_elapsed_sec = clamped
	var time: float = _elapsed_sec
	var next_phase: int = _phase_at(time)
	if chase_phase != next_phase:
		chase_phase = next_phase
		phase_name = PHASE_NAMES[chase_phase]
	if _reported_phase != next_phase:
		_reported_phase = next_phase
		chase_phase_changed.emit(chase_phase, phase_name)
	var next_shot: String = _shot_at(time)
	if _reported_shot != next_shot:
		_reported_shot = next_shot
		shot_id = next_shot
		chase_shot_changed.emit(shot_id)
	_reset_sampled_state()
	_sample_backdrop_and_pre_roll(time)
	_sample_shot_layers(time)
	_sample_door_climax(time)
	_sample_child_hands(time)
	_sample_overlays(time)


func _set_cavity_mask(mat: ShaderMaterial, hand: Control) -> void:
	if mat == null or not (_cracked_door_fg is TextureRect):
		return
	# Convert hand UV to door UV locally, independent of camera and stage shake.
	var transform := hand.get_transform()
	mat.set_shader_parameter("door_mask", (_cracked_door_fg as TextureRect).texture)
	mat.set_shader_parameter("door_origin", (transform.origin - _cracked_door_fg.position) / _cracked_door_fg.size)
	mat.set_shader_parameter("door_dx", transform.x * hand.size.x / _cracked_door_fg.size)
	mat.set_shader_parameter("door_dy", transform.y * hand.size.y / _cracked_door_fg.size)


func _reset_sampled_state() -> void:
	_exterior_night_blurred.modulate = Color.WHITE
	for grip in _grips:
		grip.hide()
		grip.position = Vector2.ZERO
		grip.size = Vector2(960, 600)
		grip.pivot_offset = Vector2(424, 222)
		grip.rotation = 0.0
		grip.scale = Vector2.ONE
		grip.material = _child_hands_material
	_breath_offset = Vector2.ZERO
	_shot3_current_cp = 0.0
	_shot3_slam_offset = Vector2.ZERO
	_shot3_slam_scale = 1.0
	_blur_material.set_shader_parameter("blur_amount", 0.0)
	_blur_material.set_shader_parameter("dim_amount", 0.0)
	_crimson_rim.visible = false
	_crimson_rim.position = Vector2.ZERO
	_crimson_rim.size = VIEWPORT_SIZE
	_crimson_rim.pivot_offset = Vector2.ZERO
	_crimson_rim.scale = Vector2.ONE
	_crimson_rim.rotation_degrees = 0.0
	_crimson_rim.modulate = Color.WHITE if _crimson_rim_material != null else Color(1, 1, 1, 0)
	if _crimson_rim_material != null:
		_crimson_rim_material.set_shader_parameter("alert_intensity", 0.0)
		_crimson_rim_material.set_shader_parameter("pulse_beat", 0.0)
		_crimson_rim_material.set_shader_parameter("suffocate_close", 0.0)
		_crimson_rim_material.set_shader_parameter("time_sec", 0.0)
	_stage_root.position = Vector2.ZERO
	_stage_root.size = VIEWPORT_SIZE
	_stage_root.pivot_offset = Vector2.ZERO
	_stage_root.scale = Vector2.ONE
	_stage_root.rotation_degrees = 0.0

	_shot1_ambush.visible = false
	_shot1_ambush.position = Vector2.ZERO
	_shot1_ambush.size = VIEWPORT_SIZE
	_shot1_ambush.pivot_offset = VIEWPORT_SIZE * 0.5
	_shot1_ambush.scale = Vector2.ONE
	_shot1_ambush.rotation_degrees = 0.0
	_shot1_ambush.modulate = Color.WHITE
	var lamp1_pos: Vector2 = _vec(_layout.get("shot1_lamp_pos", [1060, 118]))
	_shot1_lamp_glow.visible = false
	_shot1_lamp_glow.position = lamp1_pos - Vector2(220, 220)
	_shot1_lamp_glow.size = Vector2(440, 440)
	_shot1_lamp_glow.pivot_offset = Vector2(220, 220)
	_shot1_lamp_glow.scale = Vector2.ONE
	_shot1_lamp_glow.rotation_degrees = 0.0
	_shot1_lamp_glow.modulate = Color(1, 1, 1, 0)
	var glint_pos: Vector2 = _vec(_layout.get("shot1_axe_glint_pos", [676, 916]))
	_shot1_axe_glint.visible = false
	_shot1_axe_glint.position = glint_pos - Vector2(58, 22)
	_shot1_axe_glint.size = Vector2(116, 44)
	_shot1_axe_glint.pivot_offset = Vector2(58, 22)
	_shot1_axe_glint.scale = Vector2.ONE
	_shot1_axe_glint.rotation_degrees = 0.0
	_shot1_axe_glint.modulate = Color(1, 1, 1, 0)

	var bleed: Rect2 = _bleed_rect()
	var door_slit_screen: Vector2 = _vec(_layout.get("shot2_door_slit_screen", [930, 520]))
	_shot2_flee.visible = false
	_shot2_flee.position = bleed.position
	_shot2_flee.size = bleed.size
	_shot2_flee.pivot_offset = door_slit_screen - bleed.position
	_shot2_flee.scale = Vector2.ONE
	_shot2_flee.rotation_degrees = 0.0
	_shot2_flee.modulate = Color.WHITE

	_shot3_group.visible = false
	_shot3_group.position = Vector2.ZERO
	_shot3_group.size = VIEWPORT_SIZE
	_shot3_group.pivot_offset = VIEWPORT_SIZE * 0.5
	_shot3_group.scale = Vector2.ONE
	_shot3_group.rotation_degrees = 0.0
	if _shot3_corridor_void != null:
		_shot3_corridor_void.visible = false
	if _father_room_bg != null:
		_father_room_bg.visible = false
		_father_room_bg.position = Vector2.ZERO
		_father_room_bg.size = VIEWPORT_SIZE
		_father_room_bg.pivot_offset = VIEWPORT_SIZE * 0.5
		_father_room_bg.scale = Vector2.ONE
		_father_room_bg.rotation_degrees = 0.0
		_father_room_bg.modulate = Color.WHITE
	_father_charge_bg.visible = false
	_father_charge_bg.position = Vector2.ZERO
	_father_charge_bg.size = VIEWPORT_SIZE
	_father_charge_bg.pivot_offset = VIEWPORT_SIZE * 0.5
	_father_charge_bg.scale = Vector2.ONE
	_father_charge_bg.rotation_degrees = 0.0
	_father_charge_bg.modulate = Color.WHITE
	if _father_body_material != null:
		_reset_father_lunge_uniforms(_father_body_material, false)
	if _father_axe_arm_material != null:
		_reset_father_lunge_uniforms(_father_axe_arm_material, true)
	if _intact_door_swing != null:
		_intact_door_swing.visible = false
		_intact_door_swing.position = bleed.position
		_intact_door_swing.size = bleed.size
		_intact_door_swing.pivot_offset = bleed.size * 0.5
		_intact_door_swing.scale = Vector2.ONE
		_intact_door_swing.rotation_degrees = 0.0
		_intact_door_swing.modulate = Color.WHITE
	if _door_swing_material != null:
		_apply_door_swing_base_uniforms(_door_swing_material)
	if _door_frame_fg != null:
		_door_frame_fg.visible = false
		_door_frame_fg.position = bleed.position
		_door_frame_fg.size = bleed.size
		_door_frame_fg.pivot_offset = bleed.size * 0.5
		_door_frame_fg.scale = Vector2.ONE
		_door_frame_fg.rotation_degrees = 0.0
		_door_frame_fg.modulate = Color.WHITE
	if _wall_lamp_alcove_fg != null:
		_wall_lamp_alcove_fg.visible = false
		_wall_lamp_alcove_fg.position = bleed.position
		_wall_lamp_alcove_fg.size = bleed.size
		_wall_lamp_alcove_fg.pivot_offset = bleed.size * 0.5
		_wall_lamp_alcove_fg.scale = Vector2.ONE
		_wall_lamp_alcove_fg.rotation_degrees = 0.0
		_wall_lamp_alcove_fg.modulate = Color.WHITE
	if _door_bolt_rig != null:
		_door_bolt_rig.visible = false
		_door_bolt_rig.position = bleed.position
		_door_bolt_rig.size = bleed.size
	if _bolt_rod != null:
		_bolt_rod.position = Vector2(1400.0, 614.0)
		_bolt_rod.scale = Vector2.ONE
		_bolt_rod.rotation_degrees = 0.0
		_bolt_rod.modulate = Color.WHITE
	if _bolt_rod_shadow != null:
		_bolt_rod_shadow.position = Vector2(1400.0, 614.0)
		_bolt_rod_shadow.scale = Vector2.ONE
		_bolt_rod_shadow.rotation_degrees = 0.0
		_bolt_rod_shadow.modulate = Color(0.025, 0.020, 0.025, 0.52)
	if _bolt_handle != null:
		_bolt_handle.position = Vector2(1508.0, 622.0)
		_bolt_handle.scale = Vector2.ONE
		_bolt_handle.rotation_degrees = 0.0
		_bolt_handle.modulate = Color.WHITE
	if _bolt_handle_shadow != null:
		_bolt_handle_shadow.position = Vector2(1508.0, 622.0)
		_bolt_handle_shadow.scale = Vector2.ONE
		_bolt_handle_shadow.rotation_degrees = 0.0
		_bolt_handle_shadow.modulate = Color(0.025, 0.020, 0.025, 0.48)
	if _bolt_lock_glint != null:
		_bolt_lock_glint.visible = false
		_bolt_lock_glint.position = Vector2(1566.0, 628.0)
		_bolt_lock_glint.scale = Vector2.ONE
		_bolt_lock_glint.rotation_degrees = 0.0
		_bolt_lock_glint.modulate = Color(1, 1, 1, 0)
	var wall_lamp_pos: Vector2 = _vec(_layout.get("wall_lamp_pos", [496, 428]))
	if _shot3_lamp_glow != null:
		_shot3_lamp_glow.visible = false
		_shot3_lamp_glow.position = wall_lamp_pos - Vector2(280, 280)
		_shot3_lamp_glow.size = Vector2(560, 560)
		_shot3_lamp_glow.pivot_offset = Vector2(280, 280)
		_shot3_lamp_glow.scale = Vector2.ONE
		_shot3_lamp_glow.modulate = Color(1, 1, 1, 0)
	if _shot3_lamp_core != null:
		_shot3_lamp_core.visible = false
		_shot3_lamp_core.position = wall_lamp_pos - Vector2(62, 62)
		_shot3_lamp_core.size = Vector2(124, 124)
		_shot3_lamp_core.pivot_offset = Vector2(62, 62)
		_shot3_lamp_core.scale = Vector2.ONE
		_shot3_lamp_core.modulate = Color(1, 1, 1, 0)
	for sd_puff: TextureRect in _shot3_slam_dust:
		sd_puff.visible = false
		sd_puff.position = Vector2.ZERO
		sd_puff.size = Vector2(180, 180)
		sd_puff.pivot_offset = Vector2(90, 90)
		sd_puff.scale = Vector2.ONE
		sd_puff.rotation_degrees = 0.0
		sd_puff.modulate = Color(1, 1, 1, 0)
	_intact_door_slide.visible = false
	_intact_door_slide.position = Vector2(float(_layout.get("door_slide_start_x", -1920)), bleed.position.y)
	_intact_door_slide.size = bleed.size
	_intact_door_slide.pivot_offset = bleed.size * 0.5
	_intact_door_slide.scale = Vector2.ONE
	_intact_door_slide.rotation_degrees = 0.0
	_intact_door_slide.modulate = Color.WHITE

	var crack_center: Vector2 = _vec(_layout.get("crack_screen_center", [960, 460]))
	_door_climax_stage.visible = false
	_door_climax_stage.position = Vector2.ZERO
	_door_climax_stage.size = VIEWPORT_SIZE
	_door_climax_stage.pivot_offset = crack_center
	_door_climax_stage.scale = Vector2.ONE
	_door_climax_stage.rotation_degrees = 0.0
	_door_climax_stage.modulate = Color.WHITE
	_exterior_night_blurred.visible = false
	if _exterior_material != null:
		_exterior_material.set_shader_parameter("blur_radius", 3.8)
		_exterior_material.set_shader_parameter("dim_amount", 0.76)
		_exterior_material.set_shader_parameter("corridor_shadow_x", 0.5)
		_exterior_material.set_shader_parameter("corridor_shadow_width", 0.24)
		_exterior_material.set_shader_parameter("corridor_shadow_alpha", 0.0)

	_embedded_axe_blade.visible = false
	_embedded_axe_blade.position = Vector2.ZERO
	_embedded_axe_blade.size = Vector2(1024, 1024)
	_embedded_axe_blade.pivot_offset = Vector2(512, 512)
	_embedded_axe_blade.scale = Vector2.ONE
	_embedded_axe_blade.rotation_degrees = 0.0
	_embedded_axe_blade.modulate = Color.WHITE
	if _embedded_axe_material != null:
		_embedded_axe_material.set_shader_parameter("lamp_energy", 1.0)
		_embedded_axe_material.set_shader_parameter("lamp_screen_uv", Vector2(0.258, 0.396))
		_embedded_axe_material.set_shader_parameter("depth_darken", 0.0)
		_embedded_axe_material.set_shader_parameter("despill_magenta", 0.85)
		_embedded_axe_material.set_shader_parameter("overall_alpha", 1.0)

	var socket_size: Vector2 = _vec(_eye_rig.get("socket_size", [1024, 768]))
	_mother_eye_rig.visible = false
	_mother_eye_rig.position = Vector2.ZERO
	_mother_eye_rig.size = socket_size
	_mother_eye_rig.pivot_offset = socket_size * 0.5
	_mother_eye_rig.scale = Vector2.ONE
	_mother_eye_rig.modulate = Color.WHITE
	_reset_single_eye_unit(_mother_pupil_left, _upper_lid_shadow_left, _get_eye_unit_config("left_eye"))
	_reset_single_eye_unit(_mother_pupil_right, _upper_lid_shadow_right, _get_eye_unit_config("right_eye"))

	_crack_inner_ao.visible = false
	if _crack_ao_material != null:
		_crack_ao_material.set_shader_parameter("hole_center_uv", _vec(_layout.get("crack_ao_center_uv", [0.500, 0.426])))
		_crack_ao_material.set_shader_parameter("hole_radii_uv", _vec(_layout.get("crack_ao_radii_uv", [0.046, 0.215])))
		_crack_ao_material.set_shader_parameter("hole_slant", float(_layout.get("crack_ao_slant", 0.206)))
		_crack_ao_material.set_shader_parameter("ao_strength", float(_layout.get("crack_ao_strength", 0.90)))
		_crack_ao_material.set_shader_parameter("lamp_energy", 1.0)

	_first_split_door.visible = false
	_first_split_door.position = bleed.position
	_first_split_door.size = bleed.size
	_first_split_door.pivot_offset = bleed.size * 0.5
	_first_split_door.scale = Vector2.ONE
	_first_split_door.rotation_degrees = 0.0
	_first_split_door.modulate = Color.WHITE

	_cracked_door_fg.visible = false
	_inner_wall.hide()
	_splinter_mask.hide()
	_face_bridge.hide()
	_cracked_door_fg.position = bleed.position
	_cracked_door_fg.size = bleed.size
	_cracked_door_fg.pivot_offset = bleed.size * 0.5
	_cracked_door_fg.scale = Vector2.ONE
	_cracked_door_fg.rotation_degrees = 0.0
	_cracked_door_fg.modulate = Color.WHITE

	if _father_reach_arm != null:
		_father_reach_arm.visible = false
		_father_reach_arm.position = Vector2.ZERO
		_father_reach_arm.size = Vector2(1024, 1024)
		_father_reach_arm.pivot_offset = Vector2(512, 512)
		_father_reach_arm.scale = Vector2.ONE
		_father_reach_arm.rotation_degrees = 0.0
		_father_reach_arm.modulate = Color.WHITE
	if _father_reach_material != null:
		_apply_arm_reach_base_uniforms(_father_reach_material)

	_father_pull_hand.visible = false
	_father_pull_hand.position = Vector2.ZERO
	_father_pull_hand.size = Vector2(1024, 1024)
	_father_pull_hand.pivot_offset = Vector2(512, 512)
	_father_pull_hand.scale = Vector2.ONE
	_father_pull_hand.rotation_degrees = 0.0
	_father_pull_hand.modulate = Color.WHITE
	_set_cavity_mask(_father_hand_material, _father_pull_hand)
	_set_cavity_mask(_father_reach_material, _father_reach_arm)
	if _father_hand_material != null:
		_father_hand_material.set_shader_parameter("lamp_energy", 1.0)
		_father_hand_material.set_shader_parameter("lamp_screen_uv", Vector2(0.258, 0.396))
		_father_hand_material.set_shader_parameter("depth_darken", 0.0)
		_father_hand_material.set_shader_parameter("despill_magenta", 0.35)
		_father_hand_material.set_shader_parameter("overall_alpha", 1.0)
		_father_hand_material.set_shader_parameter("wrist_clip_u", float(_layout.get("father_hand_wrist_clip_u", 0.195)))
		_father_hand_material.set_shader_parameter("wrist_feather_u", float(_layout.get("father_hand_wrist_feather_u", 0.075)))
		_father_hand_material.set_shader_parameter("wrist_clip_slant", float(_layout.get("father_hand_wrist_clip_slant", 0.18)))
		_father_hand_material.set_shader_parameter("wrist_shadow_span", float(_layout.get("father_hand_wrist_shadow_span", 0.26)))
		_father_hand_material.set_shader_parameter("wood_rim_u", float(_layout.get("father_hand_wood_rim_u", 0.42)))
		_father_hand_material.set_shader_parameter("contact_shadow_offset", _vec(_layout.get("father_hand_shadow_offset", [0.018, 0.020])))
		_father_hand_material.set_shader_parameter("contact_shadow_strength", float(_layout.get("father_hand_shadow_strength", 0.66)))

	if _bolt_rattle_glint != null:
		var bolt_pos: Vector2 = _vec(_layout.get("iron_bolt_screen_pos", [1486, 646]))
		_bolt_rattle_glint.visible = false
		_bolt_rattle_glint.position = bolt_pos - Vector2(31, 21)
		_bolt_rattle_glint.size = Vector2(62, 42)
		_bolt_rattle_glint.pivot_offset = Vector2(31, 21)
		_bolt_rattle_glint.scale = Vector2.ONE
		_bolt_rattle_glint.rotation_degrees = 0.0
		_bolt_rattle_glint.modulate = Color(1, 1, 1, 0)

	_wall_lamp_glow.visible = false
	_wall_lamp_glow.position = wall_lamp_pos - Vector2(280, 280)
	_wall_lamp_glow.size = Vector2(560, 560)
	_wall_lamp_glow.pivot_offset = Vector2(280, 280)
	_wall_lamp_glow.scale = Vector2.ONE
	_wall_lamp_glow.rotation_degrees = 0.0
	_wall_lamp_glow.modulate = Color(1, 1, 1, 0)
	_wall_lamp_core.visible = false
	_wall_lamp_core.position = wall_lamp_pos - Vector2(62, 62)
	_wall_lamp_core.size = Vector2(124, 124)
	_wall_lamp_core.pivot_offset = Vector2(62, 62)
	_wall_lamp_core.scale = Vector2.ONE
	_wall_lamp_core.rotation_degrees = 0.0
	_wall_lamp_core.modulate = Color(1, 1, 1, 0)

	_splinter_layer.visible = false
	for puff: TextureRect in _dust_puff_nodes:
		puff.visible = false
		puff.position = Vector2.ZERO
		puff.size = Vector2(236, 236)
		puff.pivot_offset = Vector2(118, 118)
		puff.scale = Vector2.ONE
		puff.rotation_degrees = 0.0
		puff.modulate = Color(1, 1, 1, 0)
	for splinter: Control in _splinter_nodes:
		splinter.visible = false
		splinter.position = Vector2.ZERO
		splinter.size = _splinter_cell_size
		splinter.pivot_offset = _splinter_cell_size * 0.5
		splinter.scale = Vector2.ONE
		splinter.rotation_degrees = 0.0
		splinter.modulate = Color.WHITE

	var hands_size: Vector2 = _vec(_layout.get("child_hands_size", [1920, 600]))
	var hands_hidden_y: float = float(_layout.get("child_hands_hidden_y", 720))
	if _child_hands_shadow != null:
		_child_hands_shadow.visible = false
		_child_hands_shadow.position = Vector2(0, hands_hidden_y)
		_child_hands_shadow.size = hands_size
		_child_hands_shadow.pivot_offset = hands_size * 0.5
		_child_hands_shadow.scale = Vector2.ONE
		_child_hands_shadow.rotation_degrees = 0.0
		_child_hands_shadow.modulate = Color(0.03, 0.02, 0.025, 0.0)
	_child_hands_fg.visible = false
	_child_hands_fg.position = Vector2(0, hands_hidden_y)
	_child_hands_fg.size = hands_size
	_child_hands_fg.pivot_offset = hands_size * 0.5
	_child_hands_fg.scale = Vector2.ONE
	_child_hands_fg.rotation_degrees = 0.0
	_child_hands_fg.modulate = Color.WHITE
	_child_hands_fg.self_modulate = Color.WHITE
	for swing_node: TextureRect in [_swing_hand_left_shadow, _swing_hand_right_shadow, _swing_hand_left, _swing_hand_right]:
		if swing_node != null:
			swing_node.visible = false
			swing_node.position = Vector2.ZERO
			swing_node.scale = Vector2.ONE
			swing_node.rotation_degrees = 0.0
			swing_node.modulate = Color.WHITE
	if _child_hands_material != null:
		_child_hands_material.set_shader_parameter("lamp_energy", 1.0)
		_child_hands_material.set_shader_parameter("lamp_screen_uv", Vector2(0.258, 0.396))
		_child_hands_material.set_shader_parameter("depth_darken", 0.0)
		_child_hands_material.set_shader_parameter("overall_alpha", 1.0)

	_impact_flash.color = Color(0.46, 0.08, 0.08, 0.0)
	_eyelid_vignette.visible = false
	if _eyelid_material != null:
		_eyelid_material.set_shader_parameter("openness", 1.0)
		_eyelid_material.set_shader_parameter("focus_uv", Vector2(0.5, 0.5))
	var subtitle_rect: Rect2 = _rect_from_array(_layout.get("subtitle_rect", [320, 910, 1280, 68]))
	_whisper_subtitle.visible = false
	_whisper_subtitle.position = _subtitle_base_pos
	_whisper_subtitle.size = subtitle_rect.size
	_whisper_subtitle.modulate = Color(1, 1, 1, 0)
	_warm_black_cut.color = Color(_color("warm_black"), 0.0)
	_skip_hint.visible = false
	_skip_hint.modulate = Color.WHITE


func _sample_backdrop_and_pre_roll(time: float) -> void:
	var prere_end: float = _time("preroll_end_sec")
	var pre_u: float = _fraction(time, 0.0, prere_end)
	if time < prere_end:
		_blur_material.set_shader_parameter("blur_amount", 3.2 * pre_u)
		_blur_material.set_shader_parameter("dim_amount", 0.88 * pre_u)
		_crimson_rim.visible = true
		var lub: float = exp(-pow((pre_u - 0.25) / 0.13, 2.0)) * 0.62
		var dub: float = exp(-pow((pre_u - 0.65) / 0.16, 2.0)) * 0.84
		var env: float = sin(pre_u * PI)
		var beat_val: float = clampf((lub + dub) * (0.35 + 0.65 * env), 0.0, 0.86)
		if _crimson_rim_material != null:
			_crimson_rim.modulate = Color.WHITE
			_crimson_rim_material.set_shader_parameter("alert_intensity", lerpf(0.28, 0.84, pre_u))
			_crimson_rim_material.set_shader_parameter("pulse_beat", beat_val)
			_crimson_rim_material.set_shader_parameter("suffocate_close", smoothstep(0.62, 1.0, pre_u))
			_crimson_rim_material.set_shader_parameter("time_sec", time)
		else:
			_crimson_rim.modulate = Color(1, 1, 1, clampf(beat_val * 0.82, 0.0, 0.72))
		var jolt_env: float = sin(pre_u * PI) * (1.0 - 0.4 * pre_u)
		_stage_root.position = Vector2(sin(time * 72.0) * 1.8, cos(time * 59.0) * 1.4) * jolt_env
		_warm_black_cut.color = Color(_color("warm_black"), pre_u * pre_u)
	else:
		_blur_material.set_shader_parameter("blur_amount", 3.2)
		_blur_material.set_shader_parameter("dim_amount", 0.88)


func _sample_shot_layers(time: float) -> void:
	var shot1_start: float = _time("preroll_end_sec")
	var shot1_hold_end: float = _time_or("shot1_hold_end_sec", 0.65)
	var shot1_axe_end: float = _time_or("shot1_axe_look_end_sec", 1.58)
	var shot1_whip_start: float = _time_or("shot1_whip_start_sec", 2.25)
	var shot1_end: float = _time("shot1_end_sec")
	var shot2_dash_start: float = _time_or("shot2_dash_start_sec", 4.31)
	var shot2_end: float = _time("shot2_end_sec")
	var shot3_slam_start: float = _time("shot3_slam_start_sec")
	var shot3_end: float = _time("shot3_end_sec")
	var chop1_sec: float = _time("shot4_chop1_sec")
	var bleed: Rect2 = _bleed_rect()

	# 镜 1 (0.40–2.35s)：父母堵门，收敛斧刃冷铁掠光 (alpha <= 0.16)
	if time >= shot1_start and time < shot1_end:
		_shot1_ambush.visible = true
		var dt1: float = time - shot1_start
		var s1: float = 1.025
		var pan: Vector2 = Vector2.ZERO
		var rot1: float = 0.0
		if time < shot1_hold_end:
			var hold_u: float = _fraction(time, shot1_start, shot1_hold_end)
			s1 = lerpf(1.025, 1.036, _cubic_out(hold_u))
			var recoil_env: float = 1.0 - smoothstep(0.0, 1.0, hold_u)
			pan = Vector2(sin(dt1 * 28.0) * 2.4, cos(dt1 * 22.0) * 1.7) * recoil_env
		elif time < shot1_axe_end:
			var look_u: float = smoothstep(0.0, 1.0, _fraction(time, shot1_hold_end, shot1_axe_end))
			s1 = lerpf(1.036, 1.062, look_u)
			pan = Vector2(lerpf(0.0, 24.0, look_u), lerpf(0.0, -18.0, look_u))
			pan += Vector2(sin(dt1 * 8.5) * 1.4, cos(dt1 * 6.8) * 1.1)
		else:
			var loom_u: float = _fraction(time, shot1_axe_end, shot1_end)
			s1 = lerpf(1.062, 1.090, pow(loom_u, 1.25))
			var back_u: float = smoothstep(0.0, 1.0, _fraction(time, shot1_axe_end, shot1_whip_start))
			pan = Vector2(lerpf(24.0, 6.0, back_u), lerpf(-18.0, 6.0, back_u))
			pan += Vector2(sin(dt1 * 10.2) * 1.8, cos(dt1 * 8.1) * 1.4)
			if time >= shot1_whip_start:
				var whip_u: float = _fraction(time, shot1_whip_start, shot1_end)
				var whip_ease: float = whip_u * whip_u
				pan.x -= 40.0 * whip_ease
				rot1 = -0.95 * whip_ease
				_warm_black_cut.color = Color(_color("warm_black"), 0.84 * whip_ease)

		var max_x: float = maxf(0.0, 960.0 * (s1 - 1.0) - 2.0)
		var max_y: float = maxf(0.0, 540.0 * (s1 - 1.0) - 2.0)
		_shot1_ambush.position = Vector2(clampf(pan.x, -max_x, max_x), clampf(pan.y, -max_y, max_y))
		_shot1_ambush.scale = Vector2.ONE * s1
		_shot1_ambush.rotation_degrees = rot1

		# 吊灯柔和暖光微闪 (1060, 118)
		var lamp_flicker: float = 0.88 + 0.12 * sin(dt1 * 13.5) + 0.08 * sin(dt1 * 27.0)
		if time >= 1.78 and time < 2.12:
			var dip_u: float = _fraction(time, 1.78, 2.12)
			lamp_flicker *= 1.0 - 0.34 * exp(-pow((dip_u - 0.35) / 0.18, 2.0)) + 0.18 * exp(-pow((dip_u - 0.72) / 0.16, 2.0))
		_shot1_lamp_glow.visible = true
		_shot1_lamp_glow.scale = Vector2.ONE * lerpf(0.92, 1.08, clampf(lamp_flicker, 0.4, 1.3))
		_shot1_lamp_glow.modulate = Color(1.0, 0.96, 0.88, clampf(0.28 * lamp_flicker, 0.10, 0.40))

		# 极克制淡斜掠冷铁反光（细斜光晕、偏冷灰蓝、alpha <= 0.16，绝无游戏技能星芒感）
		if time >= 0.85 and time < 1.48:
			var glint_u: float = _fraction(time, 0.85, 1.48)
			var glint_env: float = pow(sin(glint_u * PI), 1.45)
			var glint_base: Vector2 = _vec(_layout.get("shot1_axe_glint_pos", [676, 916]))
			var sheen_size: Vector2 = Vector2(116, 44)
			var sweep_pos: Vector2 = glint_base + Vector2(lerpf(-16.0, 18.0, glint_u), lerpf(-13.0, 15.0, glint_u))
			_shot1_axe_glint.visible = true
			_shot1_axe_glint.position = sweep_pos - sheen_size * 0.5
			_shot1_axe_glint.size = sheen_size
			_shot1_axe_glint.pivot_offset = sheen_size * 0.5
			_shot1_axe_glint.scale = Vector2(lerpf(0.72, 1.05, glint_env), lerpf(0.65, 0.92, glint_env))
			_shot1_axe_glint.rotation_degrees = 40.0 + lerpf(-3.0, 3.0, glint_u)
			_shot1_axe_glint.modulate = Color(0.76, 0.84, 0.92, minf(0.15 * glint_env, 0.16))

		if time < shot1_start + 0.12:
			_warm_black_cut.color = Color(_color("warm_black"), 1.0 - _fraction(time, shot1_start, shot1_start + 0.12))

	# 镜 2 (2.35–4.45s)：惊逃回屋，5.2Hz 脚步冲击波 + 门缝聚焦 + 180° 甩头入室
	if time >= shot1_end and time < shot2_end:
		_shot2_flee.visible = true
		var dt2: float = time - shot1_end
		var u2: float = _fraction(time, shot1_end, shot2_end)
		var base_scale: float = lerpf(1.02, 1.30, pow(u2, 1.35))
		var env2: float = smoothstep(0.0, 0.22, dt2)
		var impact_drop: float = -17.5 * absf(sin(dt2 * 5.2 * PI)) - 5.0 * pow(maxf(0.0, cos(dt2 * 5.2 * TAU)), 3.0) + 6.5
		var sway_x: float = sin(dt2 * 2.6 * TAU) * 14.5
		var roll_deg: float = sin(dt2 * 2.6 * TAU) * 1.55
		var extra_x: float = 0.0
		var extra_rot: float = 0.0
		var extra_scale: float = 0.0
		if time >= shot2_dash_start:
			var dash_u: float = _fraction(time, shot2_dash_start, shot2_end)
			var dash_sq: float = dash_u * dash_u
			extra_scale = 0.075 * dash_sq
			extra_x = 34.0 * dash_sq
			extra_rot = 2.1 * dash_sq
			_warm_black_cut.color = Color(_color("warm_black"), 0.88 * dash_sq)
		elif time < shot1_end + 0.08:
			_warm_black_cut.color = Color(_color("warm_black"), 0.84 * (1.0 - _fraction(time, shot1_end, shot1_end + 0.08)))

		_shot2_flee.position = bleed.position + Vector2(sway_x * env2 + extra_x, impact_drop * env2)
		_shot2_flee.scale = Vector2.ONE * (base_scale + extra_scale)
		_shot2_flee.rotation_degrees = roll_deg * env2 + extra_rot

		_eyelid_vignette.visible = true
		if _eyelid_material != null:
			var pulse_beat: float = pow(maxf(0.0, sin(dt2 * 2.4 * TAU)), 4.0)
			_eyelid_material.set_shader_parameter("openness", 0.81 - 0.065 * pulse_beat)
			var slit_screen: Vector2 = _vec(_layout.get("shot2_door_slit_screen", [930, 520]))
			_eyelid_material.set_shader_parameter("focus_uv", Vector2(slit_screen.x / VIEWPORT_SIZE.x, slit_screen.y / VIEWPORT_SIZE.y))

	# 镜 3 (4.45–6.15s：2.5D 父亲举斧猛扑挥劈 · 零穿模 3D 合门 · 两段式铁门闩上锁) + 锁后喘息 (6.15–6.45s)
	if time >= shot2_end and time < chop1_sec:
		_shot3_group.visible = true
		var dt3: float = time - shot2_end
		var push_start: float = _time_or("shot3_push_start_sec", 4.92)
		var swing_start: float = _time_or("shot3_swing_start_sec", 5.1)
		var slam_impact: float = _time_or("shot3_slam_impact_sec", 5.48)
		var bounce_end: float = _time_or("shot3_slam_bounce_end_sec", 5.57)

		# 先计算当前关门进度 cp 与门外缘屏幕 UV，以便同步驱动门扇、父亲合门夹光阴影与孩童双手
		var cp: float = 1.0
		var blur_val: float = 0.0
		var edge_sh: float = 0.55
		if time < push_start:
			var u_p: float = _fraction(time, shot2_end, push_start)
			var door_tremble: float = sin(dt3 * 15.0) * 0.0020 * (1.0 - u_p * 0.6)
			cp = clampf(lerpf(0.004, 0.255, smoothstep(0.60, 1.0, u_p)) + door_tremble, 0.002, 0.26)
			blur_val = 0.03
			edge_sh = 0.55
		elif time < swing_start:
			var u_f: float = _fraction(time, push_start, swing_start)
			cp = lerpf(0.255, 0.265, u_f * u_f)
			blur_val = lerpf(0.04, 0.26, u_f)
			edge_sh = lerpf(0.55, 0.62, u_f)
		elif time < slam_impact:
			var u_sw: float = _fraction(time, swing_start, slam_impact)
			cp = lerpf(0.265, 1.00, pow(u_sw, 1.74))
			blur_val = clampf(0.26 + 0.54 * sin(u_sw * PI) - 0.12 * u_sw, 0.14, 0.82)
			edge_sh = lerpf(0.62, 0.74, u_sw)
		elif time < bounce_end:
			var bounce_u: float = _fraction(time, slam_impact, bounce_end)
			cp = 1.0 - 0.005 * sin(bounce_u * PI)
			blur_val = 0.10 * (1.0 - bounce_u)
			edge_sh = 0.55
		else:
			cp = 1.0
			blur_val = 0.0
			edge_sh = 0.55
		_shot3_current_cp = cp

		var door_edge_scr_u: float = _compute_door_outer_screen_u(cp, 0.50)

		# 4.45–5.57s 门合死前渲染走廊房间背景层与 2.5D 父亲前景猛扑挥斧层（全程严格 1:1 原始宽高比，零横向拉伸！）
		if time < bounce_end:
			if _shot3_corridor_void != null:
				_shot3_corridor_void.visible = true
			var lunge_u: float = _fraction(time, shot2_end, slam_impact)
			var lunge_eased: float = pow(lunge_u, 1.22)

			if _uses_25d_father_rig and _father_room_bg != null:
				_father_room_bg.visible = true
				# 希区柯克 Dolly-Zoom 反向景深视差：背景房间微幅后退并压暗，反衬父亲前景凶猛突进
				var room_base_off: Vector2 = _vec(_layout.get("father_room_bg_offset", [42, 0]))
				var room_scale: float = lerpf(1.075, 1.015, smoothstep(0.0, 1.0, lunge_u))
				var room_dim: float = lerpf(1.00, 0.76, smoothstep(0.15, 1.0, lunge_u))
				_father_room_bg.position = room_base_off + Vector2(lerpf(0.0, -14.0, lunge_u), lerpf(-4.0, 6.0, lunge_u))
				_father_room_bg.scale = Vector2.ONE * room_scale
				_father_room_bg.modulate = Color(room_dim, room_dim * 0.99, room_dim * 1.02, 1.0)

			_father_charge_bg.visible = true
			if _uses_25d_father_rig:
				# 父亲前景跨步大倍率立体猛扑 (1.01 -> 1.29 等比放大) + 奔跑跨步沉浮颠簸 + 临合门迎面挥斧下劈！
				var fg_start_off: Vector2 = _vec(_layout.get("father_charge_fg_start_offset", [96, 8]))
				var fg_end_off: Vector2 = _vec(_layout.get("father_charge_fg_end_offset", [60, 22]))
				var charge_scale: float = lerpf(1.01, 1.29, lunge_eased)
				var stride_bob_y: float = -absf(sin(dt3 * 5.6 * PI)) * lerpf(15.0, 9.0, lunge_u) + 6.0
				var stride_sway_x: float = sin(dt3 * 2.8 * PI) * 5.5
				var fg_pos: Vector2 = fg_start_off.lerp(fg_end_off, smoothstep(0.0, 1.0, lunge_u)) + Vector2(stride_sway_x, stride_bob_y)
				_father_charge_bg.position = fg_pos
				_father_charge_bg.scale = Vector2.ONE * charge_scale
				_father_charge_bg.rotation_degrees = sin(dt3 * 2.8 * PI) * 0.85 - maxf(0.0, _fraction(time, 5.02, slam_impact)) * 1.35

				# 二段式斧头动态：4.45–4.90s 举斧后仰蓄势 (-0.16) + 冷铁寒光扫掠；4.90–5.48s 迎面加速猛劈压落 (+0.96)
				var chop_amt: float = 0.0
				var chop_blur: float = 0.0
				var glint_val: float = 0.0
				var arm_time := maxf(shot2_end, time - 0.06)
				var chop_start_sec: float = 4.90
				if arm_time < chop_start_sec:
					var cock_u: float = _fraction(arm_time, shot2_end, chop_start_sec)
					chop_amt = lerpf(-0.04, -0.16, smoothstep(0.0, 1.0, cock_u))
					glint_val = _fraction(time, 4.50, 4.88)
				else:
					var down_u: float = _fraction(arm_time, chop_start_sec, slam_impact - 0.06)
					chop_amt = lerpf(-0.16, 0.96, pow(down_u, 1.32))
					chop_blur = clampf(sin(down_u * PI) * 0.90 + down_u * 0.25, 0.0, 0.96)
					glint_val = 1.0 - down_u * 0.45

				for f_mat: ShaderMaterial in [_father_body_material, _father_axe_arm_material]:
					if f_mat != null:
						f_mat.set_shader_parameter("lunge_progress", pow(_fraction(arm_time, shot2_end, slam_impact - 0.06), 1.35) if f_mat == _father_axe_arm_material else lunge_eased)
						f_mat.set_shader_parameter("chop_amount", chop_amt)
						f_mat.set_shader_parameter("chop_motion_blur", chop_blur)
						f_mat.set_shader_parameter("blade_glint", glint_val)
						f_mat.set_shader_parameter("door_edge_screen_u", door_edge_scr_u)
						f_mat.set_shader_parameter("close_progress", cp)
			else:
				# 单层等比回退分支（同样严格 Vector2.ONE * charge_scale 零非等比拉伸）
				var fb_scale: float = lerpf(1.02, 1.18, lunge_eased)
				var max_cx: float = maxf(0.0, VIEWPORT_SIZE.x * 0.5 * (fb_scale - 1.0) - 2.0)
				var max_cy: float = maxf(0.0, VIEWPORT_SIZE.y * 0.5 * (fb_scale - 1.0) - 2.0)
				var tremor: Vector2 = Vector2(sin(dt3 * 17.0) * 2.4, cos(dt3 * 13.5) * 1.9)
				_father_charge_bg.position = Vector2(clampf(tremor.x, -max_cx, max_cx), clampf(tremor.y, -max_cy, max_cy))
				_father_charge_bg.scale = Vector2.ONE * fb_scale

		if time < shot2_end + 0.09:
			_warm_black_cut.color = Color(_color("warm_black"), 0.88 * (1.0 - _fraction(time, shot2_end, shot2_end + 0.09)))

		# 同步 _intact_door_slide 位置（供缺图回退与 5.57–6.45s 门闩上锁+喘息段零跳变衔接）
		var peek_x: float = float(_layout.get("door_slide_peek_x", -1480))
		var slide_x: float = bleed.position.x
		if time < swing_start:
			slide_x = peek_x + sin(dt3 * 15.0) * 2.5
		elif time < slam_impact:
			var slide_u: float = _fraction(time, swing_start, slam_impact)
			slide_x = lerpf(peek_x, bleed.position.x, _cubic_out(slide_u))
		_intact_door_slide.position = Vector2(slide_x, bleed.position.y)

		var use_swing_shader: bool = _intact_door_swing != null and _door_swing_material != null and uses_formal_door_intact
		var shot3_lamp_energy: float = 1.0
		var shot3_lamp_sway: Vector2 = Vector2.ZERO

		# 5.48s 拍门撞框闷震 + 门闩横推撞止口 / 拨柄落扣微震反馈
		if time >= slam_impact:
			var dt_slam: float = time - slam_impact
			var slam_env: float = exp(-dt_slam * 14.5) * (1.0 - smoothstep(0.11, 0.18, dt_slam))
			_shot3_slam_offset = Vector2(
				sin(dt_slam * 44.0 * TAU) * 5.5,
				cos(dt_slam * 37.0 * TAU) * 4.4
			) * slam_env
			_shot3_slam_scale = 1.0 + 0.014 * slam_env

			# 叠加铁门闩撞入右锁鼻与拨柄卡死时的清脆金属微震
			var slide_end_t: float = _time_or("shot3_bolt_slide_end_sec", 5.91)
			var drop_end_t: float = _time_or("shot3_bolt_drop_end_sec", 6.08)
			if time >= slide_end_t - 0.02 and time < slide_end_t + 0.11:
				var dt_b1: float = maxf(0.0, time - (slide_end_t - 0.02))
				_shot3_slam_offset += Vector2(2.8 * exp(-dt_b1 * 28.0) * cos(dt_b1 * 55.0 * TAU), -0.9 * exp(-dt_b1 * 28.0))
			if time >= drop_end_t - 0.01 and time < drop_end_t + 0.10:
				var dt_b2: float = maxf(0.0, time - (drop_end_t - 0.01))
				_shot3_slam_offset += Vector2(0.6, 2.1) * exp(-dt_b2 * 30.0) * cos(dt_b2 * 48.0 * TAU)

			_shot3_group.position = _shot3_slam_offset
			_shot3_group.scale = Vector2.ONE * _shot3_slam_scale
			shot3_lamp_energy = clampf(
				1.0 - 0.24 * exp(-pow((dt_slam - 0.03) / 0.020, 2.0)) + 0.14 * exp(-pow((dt_slam - 0.08) / 0.025, 2.0)),
				0.66, 1.20
			)
			shot3_lamp_sway = Vector2(sin(dt_slam * 26.0 * TAU) * 2.6, cos(dt_slam * 21.0 * TAU) * 1.4) * slam_env

		if use_swing_shader:
			if time < bounce_end:
				_intact_door_swing.visible = true
				_intact_door_slide.visible = false
				if _door_frame_fg != null:
					_door_frame_fg.visible = true
				if _wall_lamp_alcove_fg != null:
					_wall_lamp_alcove_fg.visible = true
				_door_swing_material.set_shader_parameter("close_progress", cp)
				_door_swing_material.set_shader_parameter("motion_blur", blur_val)
				_door_swing_material.set_shader_parameter("edge_shadow", edge_sh)
			else:
				_door_swing_material.set_shader_parameter("close_progress", 1.0)
				_door_swing_material.set_shader_parameter("motion_blur", 0.0)
				_door_swing_material.set_shader_parameter("edge_shadow", 0.55)
				_intact_door_swing.visible = false
				if _door_frame_fg != null:
					_door_frame_fg.visible = false
				if _wall_lamp_alcove_fg != null:
					_wall_lamp_alcove_fg.visible = false
				_intact_door_slide.visible = true
				if _uses_bolt_lock_rig and _door_bolt_rig != null:
					_sample_door_bolt_rig(time)
		else:
			_shot3_current_cp = _fraction(time, swing_start, slam_impact)
			_intact_door_slide.visible = true

		# 镜 3 左壁灯暖光全程常亮，拍门时轻微晃动闪烁，6.45s 衔接 0 亮度跳变
		var wall_lamp_pos: Vector2 = _vec(_layout.get("wall_lamp_pos", [496, 428]))
		if _shot3_lamp_glow != null and _shot3_lamp_core != null and (uses_formal_door_frame_fg or time >= bounce_end):
			var le: float = clampf(shot3_lamp_energy, 0.50, 1.30)
			_shot3_lamp_glow.visible = true
			_shot3_lamp_glow.position = wall_lamp_pos - Vector2(280, 280) + shot3_lamp_sway
			_shot3_lamp_glow.scale = Vector2.ONE * lerpf(0.72, 1.14, clampf(le / 1.4, 0.0, 1.0))
			_shot3_lamp_glow.modulate = Color(1.0, 0.94, 0.82, clampf(0.32 * le, 0.04, 0.48))
			_shot3_lamp_core.visible = true
			_shot3_lamp_core.position = wall_lamp_pos - Vector2(62, 62) + shot3_lamp_sway
			_shot3_lamp_core.scale = Vector2.ONE * lerpf(0.68, 1.12, clampf(le / 1.4, 0.0, 1.0))
			_shot3_lamp_core.modulate = Color(1.0, 0.98, 0.90, clampf(0.52 * le, 0.06, 0.72))

		# 5.48–5.78s 右侧门缝挤出 4 团细微灰尘
		if time >= slam_impact and time < slam_impact + 0.30:
			var dust_u: float = _fraction(time, slam_impact, slam_impact + 0.30)
			var dust_origins: Array[Vector2] = [
				Vector2(1572.0, 278.0), Vector2(1588.0, 472.0),
				Vector2(1568.0, 695.0), Vector2(1586.0, 882.0),
			]
			var dust_scales: Array[float] = [0.76, 1.12, 0.88, 0.64]
			var dust_alphas: Array[float] = [0.16, 0.21, 0.18, 0.15]
			for sd_idx: int in range(_shot3_slam_dust.size()):
				var puff: TextureRect = _shot3_slam_dust[sd_idx]
				var drift_p: Vector2 = Vector2(-52.0 - float(sd_idx % 3) * 18.0, -18.0 + float(sd_idx) * 14.0)
				var pos_p: Vector2 = dust_origins[sd_idx] + drift_p * _cubic_out(dust_u)
				var p_alpha: float = dust_alphas[sd_idx] * sin(minf(dust_u * 2.6, 0.5) * PI) * (1.0 - smoothstep(0.18, 1.0, dust_u))
				puff.visible = p_alpha > 0.004
				puff.position = pos_p - Vector2(90.0, 90.0)
				puff.size = Vector2(180.0, 180.0)
				puff.pivot_offset = Vector2(90.0, 90.0)
				puff.scale = Vector2.ONE * lerpf(0.36, 1.24, _cubic_out(dust_u)) * dust_scales[sd_idx]
				puff.rotation_degrees = float(sd_idx * 79 + 19) - dust_u * 32.0
				puff.modulate = Color(0.88, 0.78, 0.64, p_alpha)


func _sample_door_climax(time: float) -> void:
	var chop1_sec: float = _time("shot4_chop1_sec")
	var chop2_sec: float = _time("shot4_chop2_sec")
	var shot6_end: float = _time("shot6_end_sec")
	if time < chop1_sec or time >= shot6_end:
		return

	_door_climax_stage.visible = true
	var is_broken_through: bool = time >= chop2_sec
	if is_broken_through:
		_first_split_door.visible = false
		_exterior_night_blurred.visible = true
		_cracked_door_fg.visible = true
		if _crack_ao_material != null:
			_crack_inner_ao.visible = true
	else:
		_first_split_door.visible = true
		_exterior_night_blurred.visible = false
		_cracked_door_fg.visible = false
		_crack_inner_ao.visible = false

	var fps: float = float(_settings.get("fps", 60))
	var shake: Vector2 = Vector2.ZERO
	var shake_rot: float = 0.0
	var punch_scale: float = 0.0
	var ram_sink_lift: float = 0.0
	var bolt_rattle_intensity: float = 0.0

	# 第一斧重劈 8 帧强震屏 (5.95s)
	var chop1_offsets: Array = _layout.get("chop1_shake_offsets", [])
	var chop1_rots: Array = _layout.get("chop1_shake_rotations_deg", [])
	if not chop1_offsets.is_empty() and time < chop1_sec + float(chop1_offsets.size()) / fps:
		var idx1: int = clampi(int(floor((time - chop1_sec) * fps + 0.00001)), 0, chop1_offsets.size() - 1)
		shake = _vec(chop1_offsets[idx1])
		if idx1 < chop1_rots.size():
			shake_rot = float(chop1_rots[idx1])
	elif time >= chop1_sec + float(chop1_offsets.size()) / fps and time < chop2_sec:
		var after_dt: float = time - chop1_sec
		var residual_env: float = exp(-maxf(0.0, after_dt - 0.13) * 7.5)
		shake = Vector2(sin(after_dt * 38.0) * 1.4, cos(after_dt * 31.0) * 1.0) * residual_env

	# 第二斧劈穿 10 帧带旋转 (±1.4°) 强震屏 + 短促冲击推镜防露边 (6.65s)
	var chop2_offsets: Array = _layout.get("impact_shake_offsets", [])
	var chop2_rots: Array = _layout.get("impact_shake_rotations_deg", [])
	if is_broken_through and not chop2_offsets.is_empty() and time < chop2_sec + float(chop2_offsets.size()) / fps:
		var idx2: int = clampi(int(floor((time - chop2_sec) * fps + 0.00001)), 0, chop2_offsets.size() - 1)
		shake = _vec(chop2_offsets[idx2])
		if idx2 < chop2_rots.size():
			shake_rot = float(chop2_rots[idx2])
	if is_broken_through and time < chop2_sec + 0.18:
		var punch_u: float = _fraction(time, chop2_sec, chop2_sec + 0.18)
		punch_scale = float(_layout.get("door_climax_chop2_punch_scale", 0.054)) * (1.0 - smoothstep(0.0, 1.0, punch_u))

	if is_broken_through:
		shake += _door_wrench_and_release_shake(time)
		var ram_state: Dictionary = _sample_shot5b_ram_shake(time)
		shake += ram_state["offset"] as Vector2
		shake_rot += float(ram_state["rot_deg"])
		punch_scale = maxf(punch_scale, float(ram_state["punch_scale"]))
		ram_sink_lift = float(ram_state["sink_lift"])
		bolt_rattle_intensity = float(ram_state["bolt_intensity"])

	var impact_scale: float = float(_layout.get("door_climax_impact_scale", 1.068))
	var seated_scale: float = float(_layout.get("door_climax_seated_scale", 1.034))
	var seated_y: float = float(_layout.get("door_climax_seated_y", 22.0))
	var fall_start: float = _time_or("shot4_fall_start_sec", 6.55)
	var fall_end: float = _time_or("shot4_fall_end_sec", 7.02)
	var axe_settle: float = _time_or("shot4_axe_settle_sec", 7.7)
	var lock_end: float = _time("shot6_lock_end_sec")

	var sink_y: float = 0.0
	var stage_scale: float = impact_scale
	var tilt_deg: float = 0.0
	if time >= fall_start and time < lock_end:
		var fall_u: float = _fraction(time, fall_start, fall_end)
		var fall_eased: float = smoothstep(0.0, 1.0, fall_u)
		var thud_bump: float = sin(smoothstep(0.65, 1.0, fall_u) * PI) * 3.2 if fall_u < 1.0 else 0.0
		sink_y = seated_y * fall_eased + thud_bump + ram_sink_lift
		stage_scale = lerpf(impact_scale, seated_scale, fall_eased)
		if fall_u < 0.48:
			tilt_deg = lerpf(0.0, -1.2, smoothstep(0.0, 1.0, fall_u / 0.48))
		else:
			tilt_deg = lerpf(-1.2, -0.6, smoothstep(0.0, 1.0, (fall_u - 0.48) / 0.52))

		if time >= axe_settle:
			var breath_in: float = smoothstep(0.0, 1.0, _fraction(time, axe_settle, axe_settle + 0.30))
			var breath_out: float = 1.0 - smoothstep(0.0, 1.0, _fraction(time, lock_end - 0.12, lock_end))
			var breath_env: float = breath_in * breath_out
			if time >= _time("shot4_end_sec"):
				breath_env *= smoothstep(_time("shot5_silence_end_sec"), _time("shot5_silence_end_sec") + 0.15, time)
				breath_env *= 1.0 - smoothstep(12.82, 13.10, time) + smoothstep(13.52, 13.80, time)
			var breath_dt: float = time - axe_settle
			var b_wave: float = sin(breath_dt * 0.9 * TAU)
			_breath_offset = Vector2(sin(breath_dt * 0.45 * TAU) * 1.1, b_wave * 2.4) * breath_env
			tilt_deg += sin(breath_dt * 0.9 * TAU + 0.5) * 0.18 * breath_env
	elif time >= lock_end:
		_breath_offset = Vector2.ZERO
		var zoom_u: float = smoothstep(0.0, 1.0, _fraction(time, lock_end, shot6_end))
		stage_scale = lerpf(seated_scale, float(_eye_rig.get("climax_zoom_end", 1.18)), zoom_u)
		sink_y = lerpf(seated_y, 0.0, zoom_u)
		tilt_deg = lerpf(-0.6, 0.0, zoom_u)

	_door_climax_stage.position = shake + Vector2(0.0, sink_y) + _breath_offset
	_door_climax_stage.scale = Vector2.ONE * (stage_scale + punch_scale)
	_door_climax_stage.rotation_degrees = shake_rot + tilt_deg

	# 壁灯能量与实测屏幕 UV 联动所有重打光与裂口 AO 材质
	var lamp_energy: float = _lamp_energy_at(time)
	var lamp_uv: Vector2 = _current_lamp_screen_uv()
	_sample_wall_lamp(lamp_energy)
	if _crack_ao_material != null:
		_crack_ao_material.set_shader_parameter("lamp_energy", lamp_energy)
		_crack_ao_material.set_shader_parameter("ao_strength", float(_layout.get("crack_ao_strength", 0.90)))
	if _embedded_axe_material != null:
		_embedded_axe_material.set_shader_parameter("lamp_energy", lamp_energy)
		_embedded_axe_material.set_shader_parameter("lamp_screen_uv", lamp_uv)
	if _father_reach_material != null:
		_father_reach_material.set_shader_parameter("lamp_energy", lamp_energy)
		_father_reach_material.set_shader_parameter("lamp_screen_uv", lamp_uv)
	if _father_hand_material != null:
		_father_hand_material.set_shader_parameter("lamp_energy", lamp_energy)
		_father_hand_material.set_shader_parameter("lamp_screen_uv", lamp_uv)

	if is_broken_through:
		_inner_wall.visible = time >= _time("shot4_end_sec") and _inner_wall is TextureRect
		_splinter_mask.visible = time >= _time("shot5b_start_sec") and _splinter_mask is TextureRect
		_sample_corridor_backdrop(time)
		var axe_exit_end: float = _time_or("shot5_axe_exit_end_sec", 11.85)
		if time < axe_exit_end:
			_sample_embedded_axe(time)
		else:
			_embedded_axe_blade.visible = false

		var shot5b_start: float = _time_or("shot5b_start_sec", 12.12)

		if time >= shot5b_start and time < _time("shot5b_pull_hand_start_sec"):
			_sample_father_reach_arm(time)
		elif _father_reach_arm != null:
			_father_reach_arm.visible = false

		_sample_bolt_rattle_glint(time, bolt_rattle_intensity)

		# 13.90s 起扒门大手无缝接替扣紧右下半段断木边缘，14.05s 起何一刚 1:1 双眸贴缝逼视
		var pull_hand_start: float = _time_or("shot5b_pull_hand_start_sec", 14.4)
		if time >= pull_hand_start and time < shot6_end:
			_sample_father_pull_hand(time)
		else:
			_father_pull_hand.visible = false

		var peep_start: float = _time_or("shot6_empty_end_sec", 14.55)
		if time >= peep_start and time < shot6_end:
			_sample_mother_eye(time)
		else:
			_mother_eye_rig.visible = false
	_sample_splinters(time, lamp_energy)


func _sample_wall_lamp(lamp_energy: float) -> void:
	_wall_lamp_glow.visible = true
	_wall_lamp_core.visible = true
	var e: float = clampf(lamp_energy, 0.08, 1.48)
	_wall_lamp_glow.scale = Vector2.ONE * lerpf(0.72, 1.14, clampf(e / 1.4, 0.0, 1.0))
	_wall_lamp_glow.modulate = Color(1.0, 0.94, 0.82, clampf(0.32 * e, 0.04, 0.48))
	_wall_lamp_core.scale = Vector2.ONE * lerpf(0.68, 1.12, clampf(e / 1.4, 0.0, 1.0))
	_wall_lamp_core.modulate = Color(1.0, 0.98, 0.90, clampf(0.52 * e, 0.06, 0.72))


func _sample_corridor_backdrop(time: float) -> void:
	if _exterior_material == null:
		return
	var shadow_start: float = _time_or("shot5_shadow_start_sec", 9.45)
	var silence_end: float = _time("shot5_silence_end_sec")
	var axe_exit_end: float = _time_or("shot5_axe_exit_end_sec", 11.85)
	var shot5b_start: float = _time_or("shot5b_start_sec", 12.12)
	var cut_start := _time("shot6_corridor_cut_start_sec")
	var cut_end: float = _time_or("shot6_corridor_cut_end_sec", 14.65)

	var blur_r: float = 3.8
	var dim_amt: float = 0.76
	var shadow_x: float = 0.24
	var shadow_w: float = 0.20
	var shadow_a: float = 0.0

	if time >= shadow_start and time < silence_end:
		var u: float = smoothstep(0.0, 1.0, _fraction(time, shadow_start, silence_end))
		shadow_x = lerpf(0.24, 0.50, u)
		shadow_w = lerpf(0.18, 0.30, u)
		shadow_a = lerpf(0.0, 0.80, u)
	elif time >= silence_end and time < axe_exit_end:
		shadow_x = 0.50
		shadow_w = 0.32
		var reveal := smoothstep(_time("shot5_yank_start_sec"), axe_exit_end, time)
		shadow_a = lerpf(0.82, 0.16, reveal)
		dim_amt = lerpf(0.76, 0.38, reveal)
	elif time >= axe_exit_end and time < shot5b_start:

		var crouch_u: float = smoothstep(0.0, 1.0, _fraction(time, axe_exit_end, shot5b_start))
		shadow_x = 0.50
		shadow_w = lerpf(0.32, 0.38, crouch_u)
		shadow_a = lerpf(0.16, 0.94, pow(crouch_u, 4.0))
		dim_amt = lerpf(0.38, 0.90, pow(crouch_u, 4.0))
	elif time >= shot5b_start and time < cut_start:

		shadow_x = 0.50
		shadow_w = 0.42
		shadow_a = 0.94
		dim_amt = 0.90
	elif time >= cut_start:
		var cut_u := smoothstep(cut_start, cut_end, time)
		shadow_x = 0.50
		shadow_w = lerpf(0.42, 0.46, cut_u)
		shadow_a = lerpf(0.94, 0.96, cut_u)
		dim_amt = lerpf(0.90, 0.93, cut_u)

	var cool := smoothstep(_time("shot5_yank_start_sec"), axe_exit_end, time) * (1.0 - smoothstep(axe_exit_end, shot5b_start, time))
	_exterior_night_blurred.modulate = Color.WHITE.lerp(Color(0.44, 0.91, 1.65), cool)
	_exterior_material.set_shader_parameter("blur_radius", blur_r)
	_exterior_material.set_shader_parameter("dim_amount", dim_amt)
	_exterior_material.set_shader_parameter("corridor_shadow_x", shadow_x)
	_exterior_material.set_shader_parameter("corridor_shadow_width", shadow_w)
	_exterior_material.set_shader_parameter("corridor_shadow_alpha", shadow_a)


func _project_door_local_to_screen(cp: float, s_door: float, v_door: float) -> Vector2:
	# Invert s = u / (1 - k + k*u) before evaluating the slanted jambs.
	var angle := deg_to_rad(float(_layout["door_swing_open_angle_max_deg"])) * (1.0 - cp)
	var k := clampf(sin(angle) * float(_layout["door_swing_persp_depth"]), 0.0, 0.45)
	var horizon := float(_layout["door_swing_horizon_v"])
	var denom := 1.0 - k * s_door
	var v := horizon + (v_door - horizon) / denom
	var hinge := float(_layout["door_swing_hinge_screen_x"]) + (v - 0.5) * float(_layout["door_swing_hinge_slant"])
	var jamb := float(_layout["door_swing_closed_right_screen_x"]) + (v - 0.5) * float(_layout["door_swing_right_jamb_slant"])
	var u := hinge + (jamb - hinge) * cos(angle) * (1.0 - k) * s_door / denom
	var rect := _bleed_rect()
	return _shot3_group.get_transform() * (rect.position + rect.size * Vector2(u, v))


func _sample_child_hands(time: float) -> void:
	var shot2_end: float = _time("shot2_end_sec")
	var push_start: float = _time_or("shot3_push_start_sec", 4.92)
	var swing_start: float = _time_or("shot3_swing_start_sec", 5.1)
	var slam_impact: float = _time_or("shot3_slam_impact_sec", 5.48)
	var shot3_end: float = _time("shot3_end_sec")
	var chop1_sec: float = _time("shot4_chop1_sec")
	var hands_recoil_start: float = _time("shot4_recoil_start_sec")
	var hands_recoil_end: float = _time_or("shot4_hands_recoil_end_sec", 6.95)
	if time < shot2_end or time >= hands_recoil_end:
		return

	var hidden_y: float = float(_layout.get("child_hands_hidden_y", 720))
	var push_peak_y: float = float(_layout.get("child_hands_push_peak_y", 492))
	var rest_y: float = float(_layout.get("child_hands_rest_y", 498))

	var lamp_energy: float = _lamp_energy_at(time) if time >= chop1_sec else 1.0
	var lamp_uv: Vector2 = _current_lamp_screen_uv() if time >= chop1_sec else Vector2(0.258, 0.396)

	# 4.45–6.45s 关门推进与两段式右手拨门闩上锁：全程等比缩放零压扁，左右手分工自然联动
	if time < chop1_sec and uses_formal_child_hands and _swing_hand_left != null and _swing_hand_right != null:
		var closed_peak_scale := 1.08
		var closed_rest_scale := 1.06
		var lp := _vec(_layout["door_left_palm"])
		var rp := _vec(_layout["door_right_palm"])
		var peak_left_pos := _project_door_local_to_screen(_shot3_current_cp, lp.x, lp.y)
		var peak_right_pos := _project_door_local_to_screen(_shot3_current_cp, rp.x, rp.y)
		var rest_left_pos: Vector2 = Vector2(960.0 + (502.0 - 960.0) * closed_rest_scale, rest_y + 300.0 + (220.0 - 300.0) * closed_rest_scale)
		var rest_right_pos: Vector2 = Vector2(960.0 + (1416.0 - 960.0) * closed_rest_scale, rest_y + 300.0 + (220.0 - 300.0) * closed_rest_scale)

		var left_pos: Vector2 = rest_left_pos
		var right_pos: Vector2 = rest_right_pos
		var left_scale_u: float = closed_rest_scale
		var right_scale_u: float = closed_rest_scale
		var left_rot: float = 0.0
		var right_rot: float = 0.0
		var left_sh_off: Vector2 = Vector2(13.0, 11.0)
		var right_sh_off: Vector2 = Vector2(13.0, 11.0)
		var left_sh_a: float = 0.54
		var right_sh_a: float = 0.54
		var depth_dark: float = 0.04

		if time < slam_impact:
			var cp: float = clampf(_shot3_current_cp, 0.0, 1.0)
			var right_touch := push_start + 0.06
			var lift := 1.0 - smoothstep(shot2_end, push_start, time)
			var lag := 1.0 - smoothstep(shot2_end, right_touch, time)
			left_pos = peak_left_pos + Vector2(-36, 87) * lift
			right_pos = peak_right_pos + Vector2(105, 150) * lag
			if time < right_touch:
				right_pos.x = maxf(right_pos.x, left_pos.x + 395.0 - 40.0 * smoothstep(push_start - 0.12, right_touch, time))
			left_rot = 2.6 * (1.0 - smoothstep(push_start, push_start + 0.08, time))
			right_rot = -2.6 * (1.0 - smoothstep(right_touch, right_touch + 0.08, time))
			left_scale_u = lerpf(0.95, closed_peak_scale, cp)
			right_scale_u = left_scale_u
			depth_dark = lerpf(0.09, 0.04, cp)
			left_sh_a = lerpf(0.42, 0.54, cp)
			right_sh_a = left_sh_a
		else:
			# 5.48–6.45s：重拍合门闷震 -> 左手死抵门板 + 右手急扑右侧完成两段式「横推圆杆入鼻 + 80°下翻拨柄锁死」-> 缩回抵门迎接第一斧！
			var reach_start: float = _time_or("shot3_bolt_reach_start_sec", 5.56)
			var slide_start: float = _time_or("shot3_bolt_slide_start_sec", 5.72)
			var slide_end: float = _time_or("shot3_bolt_slide_end_sec", 5.91)
			var drop_end: float = _time_or("shot3_bolt_drop_end_sec", 6.08)
			var return_end: float = chop1_sec - 0.02

			var brace_tremor: Vector2 = Vector2(sin((time - slam_impact) * 28.0) * 1.2, cos((time - slam_impact) * 23.0) * 0.9)
			var settle_l := smoothstep(_time("shot3_bolt_drop_end_sec"), return_end, time)
			left_pos = peak_left_pos.lerp(rest_left_pos, settle_l) + brace_tremor * settle_l
			left_scale_u = lerpf(closed_peak_scale, closed_rest_scale, settle_l) * _shot3_slam_scale
			left_rot = 1.2 * sin(PI * _fraction(time, slam_impact, reach_start + 0.03))

			# 右手关键姿态锚点（指尖自下缘搭扣未锁上翘拨柄 (1436, 610) -> 横推 +56px 至 (1492, 610) 不遮挡滑杆 -> 下压翻柄落槽 -> 缩回门面）
			var bolt_grip_start: Vector2 = Vector2(1483.0, 636.0)
			var bolt_slide_pushed: Vector2 = Vector2(1539.0, 636.0)
			var bolt_drop_locked: Vector2 = Vector2(1492.0, 677.0)

			if time < reach_start:
				var u_st: float = smoothstep(0.0, 1.0, _fraction(time, slam_impact, reach_start))
				right_pos = peak_right_pos
				right_rot = -1.5 * sin(PI * u_st)
				right_scale_u = lerpf(closed_peak_scale, closed_rest_scale, u_st) * _shot3_slam_scale
			elif time < slide_start:
				# 慌忙抬起右手扑向右侧上翘门闩拨柄（手掌微离门面，壁灯接触阴影拉远变柔）
				var u_rc: float = _cubic_out(_fraction(time, reach_start, slide_start))
				var arc_lift: float = -12.0 * sin(u_rc * PI)
				right_pos = peak_right_pos.lerp(bolt_grip_start, u_rc) + Vector2(0.0, arc_lift)
				right_scale_u = lerpf(closed_rest_scale, 1.03, u_rc)
				right_rot = lerpf(0.0, 6.0, u_rc)
				right_sh_off = Vector2(lerpf(13.0, 24.0, sin(u_rc * PI)), lerpf(11.0, 20.0, sin(u_rc * PI)))
				right_sh_a = lerpf(0.54, 0.36, sin(u_rc * PI))
			elif time < slide_end:
				# 第一段机械联动：右手发力将圆铁插销杆向右猛推 +56px 穿入右门框铁锁鼻
				var raw_sl: float = _fraction(time, slide_start, slide_end)
				var u_sl: float = _cubic_in_out(pow(raw_sl, 0.80))
				right_pos = bolt_grip_start.lerp(bolt_slide_pushed, u_sl)
				right_scale_u = 1.03
				right_rot = lerpf(6.0, 9.5, u_sl)
				right_sh_off = Vector2(16.0, 14.0)
				right_sh_a = 0.46
			elif time < drop_end:
				# 第二段机械联动：右手将扁铁拨柄向下按翻 76° 垂直卡入底板锁槽
				var raw_dr: float = _fraction(time, slide_end, drop_end)
				var u_dr: float = clampf(pow(raw_dr, 1.42), 0.0, 1.0)
				right_pos = bolt_slide_pushed.lerp(bolt_drop_locked, u_dr)
				right_scale_u = lerpf(1.03, 1.04, u_dr)
				right_rot = lerpf(9.5, 3.5, u_dr)
				right_sh_off = Vector2(15.0, 13.0)
				right_sh_a = 0.48
			else:
				# 6.08–6.45s 锁死后惊魂喘息缩回扶门，于 chop1_sec 前严丝合缝回到 rest_right_pos 零跳变衔接第一斧强震！
				var u_ret: float = smoothstep(0.0, 1.0, _fraction(time, drop_end, return_end))
				right_pos = bolt_drop_locked.lerp(rest_right_pos, u_ret) + brace_tremor * u_ret * (1.0 - u_ret)
				right_scale_u = lerpf(1.04, closed_rest_scale, u_ret)
				right_rot = lerpf(3.5, 0.0, u_ret)
				right_sh_off = Vector2(lerpf(15.0, 13.0, u_ret), lerpf(13.0, 11.0, u_ret))
				right_sh_a = lerpf(0.48, 0.54, u_ret)

		_child_hands_fg.visible = true
		_child_hands_fg.position = Vector2.ZERO
		_child_hands_fg.scale = Vector2.ONE
		_child_hands_fg.rotation_degrees = 0.0
		_child_hands_fg.modulate = Color.WHITE
		_child_hands_fg.self_modulate = Color(1.0, 1.0, 1.0, 0.0)
		if _child_hands_shadow != null:
			_child_hands_shadow.visible = false

		if _child_hands_material != null:
			_child_hands_material.set_shader_parameter("lamp_energy", lamp_energy)
			_child_hands_material.set_shader_parameter("lamp_screen_uv", lamp_uv)
			_child_hands_material.set_shader_parameter("depth_darken", depth_dark)
			_child_hands_material.set_shader_parameter("overall_alpha", 1.0)

		_place_swing_hand(_swing_hand_left_shadow, left_pos + left_sh_off, Vector2(502.0, 220.0), Vector2.ONE * (left_scale_u * 1.02), left_rot, Color(0.03, 0.02, 0.025, left_sh_a))
		_place_swing_hand(_swing_hand_right_shadow, right_pos + right_sh_off, Vector2(456.0, 220.0), Vector2.ONE * (right_scale_u * 1.02), right_rot, Color(0.03, 0.02, 0.025, right_sh_a))
		_place_swing_hand(_swing_hand_left, left_pos, Vector2(502.0, 220.0), Vector2.ONE * left_scale_u, left_rot, Color.WHITE)
		_place_swing_hand(_swing_hand_right, right_pos, Vector2(456.0, 220.0), Vector2.ONE * right_scale_u, right_rot, Color.WHITE)
		if _grips.size() == 2 and _grips[0] is TextureRect and _grips[1] is TextureRect and time >= _time("shot3_bolt_slide_start_sec") - 0.01 and time < _time("shot3_bolt_drop_end_sec") + 0.03:
			_swing_hand_right.hide()
			_swing_hand_right_shadow.hide()
			for grip in _grips:
				grip.show()
				grip.position = _bolt_handle.get_transform() * Vector2(48, 83) - grip.pivot_offset
				grip.rotation = _bolt_handle.rotation * 0.14
				grip.scale = Vector2.ONE * 1.22
		return

	# 5.48–6.45s（重拍门框 -> 关门喘息 -> 第一斧同步强震 -> 惊恐弹离缩退）
	var pos_offset: Vector2 = Vector2.ZERO
	var hands_x: float = 0.0
	var hands_y: float = rest_y
	var hands_scale: float = 1.06
	var hands_rot: float = 0.0
	var alpha: float = 1.0
	var depth_dark: float = 0.04
	var shadow_alpha: float = 0.54

	if time < slam_impact:
		# 缺图回退分支
		var u_fb: float = _fraction(time, shot2_end, slam_impact)
		hands_x = lerpf(-235.0, 0.0, u_fb)
		hands_y = lerpf(542.0, push_peak_y, u_fb)
		hands_scale = lerpf(1.02, 1.08, u_fb)
		depth_dark = lerpf(0.14, 0.04, u_fb)
		shadow_alpha = lerpf(0.30, 0.54, u_fb)
	elif time < shot3_end:
		# 5.48–5.65s 拍门撞框闷震，双手与门板 1:1 同步受震
		var settle_u: float = _fraction(time, slam_impact, shot3_end)
		hands_y = lerpf(push_peak_y, rest_y, smoothstep(0.0, 1.0, settle_u))
		hands_scale = lerpf(1.08, 1.06, settle_u) * _shot3_slam_scale
		pos_offset = _shot3_slam_offset
		depth_dark = 0.04
		shadow_alpha = 0.54
	elif time < chop1_sec:
		# 5.65–5.95s 关门喘息：紧抵门板紧张颤抖
		var brace_dt: float = time - shot3_end
		hands_y = rest_y
		hands_scale = 1.06
		pos_offset = Vector2(sin(brace_dt * 26.0) * 1.2, cos(brace_dt * 22.0) * 0.9)
		depth_dark = 0.04
		shadow_alpha = 0.54
	elif time < hands_recoil_start:
		# 5.95–6.03s 第一斧重劈瞬间：双手与门板 1:1 同步承受强震，底部保留 >=11px 出血余量
		hands_y = rest_y
		hands_scale = 1.06
		pos_offset = _door_climax_stage.position
		hands_rot = _door_climax_stage.rotation_degrees
		depth_dark = 0.04
		shadow_alpha = 0.54
	else:
		# 6.03–6.45s 惊恐弹离缩退 (y: rest -> 720, scale: 1.06 -> 0.92)
		var recoil_u: float = _fraction(time, hands_recoil_start, hands_recoil_end)
		var eased_r: float = _cubic_out(recoil_u)
		hands_y = lerpf(rest_y, hidden_y, eased_r)
		hands_scale = lerpf(1.06, 0.92, eased_r)
		pos_offset = _door_climax_stage.position * (1.0 - recoil_u)
		hands_rot = _door_climax_stage.rotation_degrees * (1.0 - recoil_u)
		shadow_alpha = 0.54 * (1.0 - smoothstep(0.0, 0.32, recoil_u))
		depth_dark = lerpf(0.04, 0.30, recoil_u)
		alpha = 1.0 - smoothstep(0.48, 1.0, recoil_u)

	if _child_hands_shadow != null and shadow_alpha > 0.002:
		_child_hands_shadow.visible = true
		_child_hands_shadow.position = Vector2(hands_x + 14.0, hands_y + 12.0) + pos_offset
		_child_hands_shadow.scale = Vector2.ONE * (hands_scale * 1.02)
		_child_hands_shadow.rotation_degrees = hands_rot
		_child_hands_shadow.modulate = Color(0.03, 0.02, 0.025, shadow_alpha)

	_child_hands_fg.visible = true
	_child_hands_fg.self_modulate = Color.WHITE
	_child_hands_fg.position = Vector2(hands_x, hands_y) + pos_offset
	_child_hands_fg.scale = Vector2.ONE * hands_scale
	_child_hands_fg.rotation_degrees = hands_rot
	if _child_hands_material != null:
		_child_hands_material.set_shader_parameter("lamp_energy", lamp_energy)
		_child_hands_material.set_shader_parameter("lamp_screen_uv", lamp_uv)
		_child_hands_material.set_shader_parameter("depth_darken", depth_dark)
		_child_hands_material.set_shader_parameter("overall_alpha", alpha)
		_child_hands_fg.modulate = Color.WHITE
	else:
		_child_hands_fg.modulate = Color(1, 1, 1, alpha)


func _sample_embedded_axe(time: float) -> void:
	_embedded_axe_blade.visible = true
	var impact_center: Vector2 = _vec(_layout.get("embedded_blade_impact_center", [948, 456]))
	var impact_size: float = float(_layout.get("embedded_blade_impact_size", 452))
	var exit_offset: Vector2 = _vec(_layout.get("embedded_blade_exit_offset", [-8, -20]))
	var pull_start_scale: float = float(_layout.get("embedded_blade_pull_start_scale", 0.95))
	var exit_scale: float = float(_layout.get("embedded_blade_exit_scale", 0.46))

	var chop2_sec: float = _time("shot4_chop2_sec")
	var axe_settle: float = _time_or("shot4_axe_settle_sec", 7.7)
	var silence_end: float = _time("shot5_silence_end_sec")
	var wrench_left_end: float = _time_or("shot5_wrench_left_end_sec", 10.52)
	var wrench_right_end: float = _time_or("shot5_wrench_right_end_sec", 10.95)
	var yank_start: float = _time("shot5_yank_start_sec")
	var axe_exit_end: float = _time_or("shot5_axe_exit_end_sec", 11.85)

	var center: Vector2 = impact_center
	var scale_mul: float = 1.0
	var rotation_deg: float = 0.0
	var depth_dark: float = 0.05
	var alpha: float = 1.0

	if time < axe_settle:
		# 6.65s +Z 纵深迎面突刺定格（前 0.07s 由 0.86x -> 1.00x 卡死）+ 6.65–7.20s 窄幅紧卡木缝高频衰减震颤（±3.5px / ±2.8°）
		var dt: float = maxf(0.0, time - chop2_sec)
		var thrust_u: float = clampf(dt / 0.07, 0.0, 1.0)
		var thrust_ease: float = _cubic_out(thrust_u)
		scale_mul = lerpf(0.86, 1.00, thrust_ease)
		depth_dark = lerpf(0.22, 0.05, thrust_ease)
		var vib_fade: float = exp(-dt * 5.8) * (1.0 - smoothstep(0.45, 0.55, dt))
		rotation_deg = sin(dt * 29.0 * TAU) * 2.8 * vib_fade
		center.x += sin(dt * 33.0 * TAU) * 3.5 * vib_fade
		center.y += cos(dt * 27.0 * TAU) * 1.2 * vib_fade
	elif time < silence_end:
		# 7.20–9.55s（含 8.95–9.55s 真空死寂期）彻底归零 100% 绝对静止
		center = impact_center
		scale_mul = 1.00
		rotation_deg = 0.0
		depth_dark = 0.05
	elif time < wrench_left_end:

		var u := _fraction(time, silence_end, wrench_left_end)
		rotation_deg = -6.5 * _cubic_out(minf(u * 4.0, 1.0)) + 5.0 * smoothstep(0.58, 1.0, u)
	elif time < wrench_right_end:
		var u := _fraction(time, wrench_left_end, wrench_right_end)
		rotation_deg = -1.5 + 8.7 * _cubic_out(minf(u * 3.0, 1.0)) - 2.6 * smoothstep(0.4, 1.0, u)
		scale_mul = lerpf(1.0, pull_start_scale, u)
	elif time < yank_start:
		var u := smoothstep(wrench_right_end, yank_start, time)
		scale_mul = pull_start_scale
		rotation_deg = lerpf(4.6, -1.2, u)
		depth_dark = lerpf(0.05, 0.08, u)
	else:
		var u := _fraction(time, yank_start, axe_exit_end)
		var pull := _cubic_out(u)
		center = impact_center + exit_offset * pull
		scale_mul = lerpf(pull_start_scale, exit_scale, pull)
		rotation_deg = lerpf(-1.2, -5.2, pull)
		depth_dark = lerpf(0.08, 0.98, smoothstep(0.0, 0.86, u))
		alpha = 1.0 - smoothstep(0.80, 1.0, u)

	var blade_size: float = impact_size * scale_mul
	var blade_vec: Vector2 = Vector2(blade_size, blade_size)
	_embedded_axe_blade.position = center - blade_vec * 0.5
	_embedded_axe_blade.size = blade_vec
	_embedded_axe_blade.pivot_offset = blade_vec * 0.5
	if time >= silence_end:
		var pivot := _vec(_layout["embedded_blade_pivot"])
		_embedded_axe_blade.pivot_offset = blade_vec * pivot
		_embedded_axe_blade.position = center + (pivot - Vector2.ONE * 0.5) * impact_size - blade_vec * pivot
	_embedded_axe_blade.rotation_degrees = rotation_deg
	if _embedded_axe_material != null:
		_embedded_axe_material.set_shader_parameter("depth_darken", depth_dark)
		_embedded_axe_material.set_shader_parameter("overall_alpha", alpha)
		_embedded_axe_blade.modulate = Color.WHITE
	else:
		_embedded_axe_blade.modulate = Color(1, 1, 1, alpha)


func _sample_father_reach_arm(time: float) -> void:
	if _father_reach_arm == null:
		return
	_father_reach_arm.visible = true
	var base_center: Vector2 = _vec(_layout.get("father_reach_base_center", [1195, 628]))
	var base_size: float = float(_layout.get("father_reach_base_size", 476.0))
	var base_rot: float = float(_layout.get("father_reach_base_rot_deg", 22.0))
	var entry_size: float = float(_layout.get("father_reach_entry_size", 392.0))
	var entry_rot: float = float(_layout.get("father_reach_entry_rot_deg", 15.5))
	var pullback_px: float = float(_layout.get("father_reach_entry_pullback_px", 135.0))
	var base_shadow_str: float = float(_layout.get("father_reach_shadow_strength", 0.74))

	var arm_rad: float = deg_to_rad(base_rot)
	var arm_dir: Vector2 = Vector2(cos(arm_rad), sin(arm_rad))


	var shot5b_start: float = _time_or("shot5b_start_sec", 12.12)
	var thrust_end: float = _time_or("shot5b_thrust_end_sec", 12.44)
	var ram_end: float = _time_or("shot5b_ram_end_sec", 14.02)
	var withdraw_start: float = _time_or("shot5b_withdraw_start_sec", 14.2)


	var center: Vector2 = base_center
	var arm_size: float = base_size
	var rot_deg: float = base_rot
	var depth_dark: float = 0.04
	var alpha: float = 1.0
	var shadow_str: float = base_shadow_str

	if time < thrust_end:

		var raw_u: float = _fraction(time, shot5b_start, thrust_end)
		var u_in: float = _cubic_out(raw_u)
		center = (base_center - arm_dir * pullback_px).lerp(base_center, u_in)
		arm_size = lerpf(entry_size, base_size, u_in)
		rot_deg = lerpf(entry_rot, base_rot, u_in)
		depth_dark = lerpf(0.85, 0.04, u_in)
		alpha = smoothstep(0.0, 0.18, raw_u)
		shadow_str = base_shadow_str * smoothstep(0.18, 0.85, u_in)
	elif time < ram_end:

		var ram_times: Array = _layout.get("shot5b_ram_times", [12.48, 12.82, 13.52])
		var pressure := 0.0
		var twist := 0.0
		for i in range(ram_times.size()):
			var dt := time - float(ram_times[i])
			if dt >= 0.0 and dt < 0.28:
				pressure = _ram_strength(i) * smoothstep(0.0, 0.02, dt) * (1.0 - smoothstep(0.02, 0.28, dt))
				twist = -1.9 * pressure if i != 1 else 1.5 * pressure
		# Extend about the wrist, keeping the sleeve buried in the cavity.
		center += Vector2(40, -6) * pressure
		arm_size += 101.0 * pressure
		rot_deg += twist
	elif time < withdraw_start:
		rot_deg += 0.2 * smoothstep(ram_end, withdraw_start, time)
	else:
		var out_u: float = _fraction(time, withdraw_start, _time("shot5b_pull_hand_start_sec"))
		var out_ease: float = _cubic_in_out(out_u)
		var from_c: Vector2 = base_center
		var to_c: Vector2 = base_center - arm_dir * (pullback_px + 14.0)
		center = from_c.lerp(to_c, out_ease)
		arm_size = lerpf(base_size, entry_size - 8.0, out_ease)
		rot_deg = lerpf(base_rot + 0.2, entry_rot - 1.0, out_ease)
		depth_dark = lerpf(0.05, 0.92, out_ease)
		alpha = 1.0 - smoothstep(0.62, 1.0, out_u)
		shadow_str = base_shadow_str * (1.0 - smoothstep(0.15, 0.78, out_u))

	var arm_vec: Vector2 = Vector2(arm_size, arm_size)
	_father_reach_arm.position = center - arm_vec * 0.5
	_father_reach_arm.size = arm_vec
	_father_reach_arm.pivot_offset = arm_vec * 0.5
	_father_reach_arm.rotation_degrees = rot_deg
	_set_cavity_mask(_father_reach_material, _father_reach_arm)
	if _father_reach_material != null:
		_father_reach_material.set_shader_parameter("depth_darken", depth_dark)
		_father_reach_material.set_shader_parameter("overall_alpha", alpha)
		_father_reach_material.set_shader_parameter("contact_shadow_strength", shadow_str)
		_father_reach_arm.modulate = Color.WHITE
	else:
		var dark_tint: float = lerpf(1.0, 0.16, depth_dark)
		_father_reach_arm.modulate = Color(dark_tint, dark_tint, dark_tint * 1.08, alpha)


func _sample_bolt_rattle_glint(time: float, bolt_intensity: float) -> void:
	if _bolt_rattle_glint == null:
		return
	if bolt_intensity <= 0.01:
		_bolt_rattle_glint.visible = false
		return
	var bolt_pos: Vector2 = _vec(_layout.get("iron_bolt_screen_pos", [1486, 646]))
	var jitter: Vector2 = Vector2(sin(time * 58.0 * TAU) * 2.8, cos(time * 52.0 * TAU) * 2.4) * bolt_intensity
	_bolt_rattle_glint.visible = true
	_bolt_rattle_glint.position = bolt_pos - Vector2(31.0, 21.0) + jitter
	_bolt_rattle_glint.scale = Vector2(lerpf(0.86, 1.24, bolt_intensity), lerpf(0.82, 1.18, bolt_intensity))
	_bolt_rattle_glint.rotation_degrees = sin(time * 47.0 * TAU) * 6.0 * bolt_intensity
	_bolt_rattle_glint.modulate = Color(0.82, 0.88, 0.96, clampf(0.36 * bolt_intensity, 0.0, 0.40))


func _sample_father_pull_hand(time: float) -> void:
	_father_pull_hand.visible = true
	var entry_center: Vector2 = _vec(_layout.get("father_hand_entry_center", [1050, 555]))
	var brace_center: Vector2 = _vec(_layout.get("father_hand_brace_center", [1072, 550]))
	var entry_size: float = float(_layout.get("father_hand_entry_size", 314))
	var brace_size: float = float(_layout.get("father_hand_brace_size", 338))
	var brace_rot: float = float(_layout.get("father_hand_brace_rot_deg", 2.5))
	var base_clip_u: float = float(_layout.get("father_hand_wrist_clip_u", 0.195))
	var base_shadow_str: float = float(_layout.get("father_hand_shadow_strength", 0.66))

	var pull_hand_start: float = _time_or("shot5b_pull_hand_start_sec", 14.4)
	var clamp_done: float = pull_hand_start + 0.45
	var lock_end: float = _time("shot6_scan_hold_end_sec")

	var center: Vector2 = brace_center
	var hand_size: float = brace_size
	var rot_deg: float = brace_rot
	var depth_dark: float = 0.08
	var clip_u: float = base_clip_u
	var shadow_str: float = base_shadow_str
	var alpha := 1.0

	if time < clamp_done:
		# 13.90–14.35s 扒缝手指自洞内暗影无缝接替探出，扣紧窄竖裂口右下半段断木边缘
		var entry_u: float = _fraction(time, pull_hand_start, clamp_done)
		var reach_u: float = _cubic_out(minf(entry_u / 0.72, 1.0))
		var clamp_u: float = smoothstep(0.60, 1.0, entry_u)
		center = entry_center.lerp(brace_center, reach_u) + Vector2(sin(clamp_u * PI) * 2.2, sin(clamp_u * PI) * 1.4)
		hand_size = lerpf(entry_size, brace_size, reach_u) * (1.0 + sin(clamp_u * PI) * 0.012)
		rot_deg = lerpf(brace_rot + 4.5, brace_rot, reach_u) - sin(clamp_u * PI) * 1.2
		depth_dark = lerpf(0.86, 0.08, reach_u)
		# Keep the first visible fingertips at the rim as the palm rolls out.
		center.x -= 100.0 * (1.0 - reach_u)
		clip_u = lerpf(0.73, base_clip_u, reach_u)
		shadow_str = base_shadow_str * smoothstep(0.28, 0.88, entry_u)
	elif time < lock_end:

		var grip_u: float = smoothstep(0.0, 1.0, _fraction(time, clamp_done, lock_end))
		center = brace_center + Vector2(lerpf(0.0, 1.5, grip_u), lerpf(0.0, 1.0, grip_u))
		hand_size = brace_size * lerpf(1.0, 1.008, grip_u)
		rot_deg = brace_rot - 0.6 * grip_u
		depth_dark = 0.08
		clip_u = base_clip_u
		shadow_str = base_shadow_str * lerpf(1.0, 1.10, grip_u)
	else:
		# 15.55–16.75s 窒息定格：扒缝手指死死扣住断木边缘静止冻结
		center = brace_center + Vector2(1.5, 1.0)
		hand_size = brace_size * 1.008
		rot_deg = brace_rot - 0.6
		depth_dark = 0.08
		clip_u = base_clip_u
		shadow_str = base_shadow_str * 1.10

	var hand_vec: Vector2 = Vector2(hand_size, hand_size)
	_father_pull_hand.position = center - hand_vec * 0.5
	_father_pull_hand.size = hand_vec
	_father_pull_hand.pivot_offset = hand_vec * 0.5
	_father_pull_hand.rotation_degrees = rot_deg
	_set_cavity_mask(_father_hand_material, _father_pull_hand)
	if _father_hand_material != null:
		_father_hand_material.set_shader_parameter("depth_darken", depth_dark)
		_father_hand_material.set_shader_parameter("overall_alpha", alpha)
		_father_hand_material.set_shader_parameter("wrist_clip_u", clip_u)
		_father_hand_material.set_shader_parameter("contact_shadow_strength", shadow_str)
		_father_hand_material.set_shader_parameter("contact_shadow_offset", _vec(_layout["father_hand_shadow_offset"]) * (1.0 - 0.18 * smoothstep(pull_hand_start, lock_end, time)))
		_father_pull_hand.modulate = Color.WHITE
	else:
		var dark_tint: float = lerpf(1.0, 0.16, depth_dark)
		_father_pull_hand.modulate = Color(dark_tint, dark_tint, dark_tint * 1.08, alpha)


func _sample_mother_eye(time: float) -> void:
	_mother_eye_rig.visible = true
	_face_bridge.visible = _face_bridge is TextureRect
	var socket_size: Vector2 = _vec(_eye_rig.get("socket_size", [1024, 768]))
	var rig_width: float = float(_eye_rig.get("rig_width", 426))
	var rig_scale: float = rig_width / socket_size.x
	var rig_center: Vector2 = _vec(_eye_rig.get("rig_screen_center", [955.0, 362.0]))
	var empty_end: float = _time_or("shot6_empty_end_sec", 14.55)
	var slide_end: float = _time("shot6_slide_end_sec")
	var saccade_start: float = _time_or("shot6_saccade_start_sec", 15.02)
	var scan_end: float = _time("shot6_scan_end_sec")
	var scan_hold_end: float = _time_or("shot6_scan_hold_end_sec", 15.38)
	var lock_end: float = _time("shot6_lock_end_sec")

	var slide_u: float = smoothstep(0.0, 1.0, _fraction(time, empty_end, slide_end))
	var slide_offset: Vector2 = _vec(_eye_rig.get("slide_offset", [34, 5])) * (1.0 - slide_u)
	var approach_scale: float = lerpf(float(_eye_rig.get("slide_start_scale", 0.93)), 1.0, slide_u)
	_mother_eye_rig.position = rig_center - socket_size * 0.5 + slide_offset
	_mother_eye_rig.size = socket_size
	_mother_eye_rig.pivot_offset = socket_size * 0.5
	_mother_eye_rig.scale = Vector2.ONE * (rig_scale * approach_scale)

	# 实体暗入 (alpha 恒为 1.0)，自走廊暗色 #1a1c22 贴近窄缝上半段
	var shadow_entry: Color = Color(String(_colors.get("mother_shadow_entry", "#1a1c22")))
	shadow_entry.a = 1.0
	var lit_col: Color = shadow_entry.lerp(Color.WHITE, slide_u)
	lit_col.a = 1.0
	_mother_eye_rig.modulate = lit_col

	# 1:1 父亲何一刚双眸同步生物眼动：Expo-Out 冰冷快跳横扫搜寻 -> 极其缓慢地斜下沉死死钉在门脚跌坐的智勇身上
	var entry_offset: Vector2 = _vec(_eye_rig.get("pupil_offset_entry", [12, -2]))
	var scan_offset: Vector2 = _vec(_eye_rig.get("pupil_offset_scan", [-10, -1]))
	var lock_offset: Vector2 = _vec(_eye_rig.get("pupil_offset_lock", [-2.0, 1.5]))
	var pupil_offset: Vector2 = entry_offset
	if time >= lock_end:
		pupil_offset = lock_offset
	elif time >= scan_hold_end:
		var lock_u: float = smoothstep(0.0, 1.0, _fraction(time, scan_hold_end, lock_end))
		pupil_offset = scan_offset.lerp(lock_offset, lock_u)
	elif time >= scan_end:
		pupil_offset = scan_offset
	elif time >= saccade_start:
		var scan_u: float = _fraction(time, saccade_start, scan_end)
		var expo_out: float = (1.0 - pow(2.0, -5.0 * scan_u)) / (1.0 - pow(2.0, -5.0))
		pupil_offset = entry_offset.lerp(scan_offset, expo_out)

	var focus_scale: float = 1.0
	var lid_drop: float = 0.0
	var lid_color: Color = Color(0.025, 0.018, 0.016, 0.54)
	if time >= scan_hold_end:
		var focus_u: float = smoothstep(scan_hold_end, lock_end, time)
		focus_scale = lerpf(1.0, float(_eye_rig.get("pupil_focus_scale_end", 0.93)), focus_u)
		lid_drop = lerpf(0.0, float(_eye_rig.get("upper_lid_lock_drop_px", 2.0)), focus_u)
		lid_color = Color(0.025, 0.018, 0.016, lerpf(0.54, 0.68, focus_u))

	var pupil_tint: Color = Color(String(_colors.get("pupil_tint", "#ebb88f")))
	_apply_single_eye_sample(_mother_pupil_left, _upper_lid_shadow_left, _get_eye_unit_config("left_eye"), pupil_offset, focus_scale, lid_drop, lid_color, pupil_tint)
	_apply_single_eye_sample(_mother_pupil_right, _upper_lid_shadow_right, _get_eye_unit_config("right_eye"), pupil_offset, focus_scale, lid_drop, lid_color, pupil_tint)


func _apply_single_eye_sample(pupil: Control, shadow: Polygon2D, cfg: Dictionary, pupil_offset: Vector2, focus_scale: float, lid_drop: float, lid_color: Color, pupil_tint: Color) -> void:
	if pupil != null:
		var pupil_center: Vector2 = _vec(cfg.get("pupil_center", [512, 384])) + pupil_offset
		var pupil_width: float = float(cfg.get("pupil_width", 98))
		var pupil_vec: Vector2 = Vector2(pupil_width, pupil_width)
		pupil.position = pupil_center - pupil_vec * 0.5
		pupil.size = pupil_vec
		pupil.pivot_offset = pupil_vec * 0.5
		pupil.scale = Vector2.ONE * focus_scale
		pupil.modulate = pupil_tint
	if shadow != null:
		shadow.position = Vector2(0.0, lid_drop)
		shadow.color = lid_color


func _sample_splinters(time: float, lamp_energy: float) -> void:
	var chop1_sec: float = _time("shot4_chop1_sec")
	var chop2_sec: float = _time("shot4_chop2_sec")
	var crack_center: Vector2 = _vec(_layout.get("crack_screen_center", [960, 434]))
	var half_cell: Vector2 = _splinter_cell_size * 0.5

	# 第一斧重劈 (5.95–6.65s)：裂痕处震落 6 枚中小型木屑 + 2 团暖光轻尘 + 停顿期 2 枚零星落灰
	if time >= chop1_sec and time < chop2_sec:
		_splinter_layer.visible = true
		var dt1: float = time - chop1_sec
		if dt1 <= 0.56:
			var dust1_u: float = _fraction(dt1, 0.0, 0.56)
			var dust1_offsets: Array[Vector2] = [Vector2(-24.0, -34.0), Vector2(22.0, 48.0)]
			for d1: int in range(2):
				var puff: TextureRect = _dust_puff_nodes[d1]
				var drift1: Vector2 = Vector2((-48.0 if d1 == 0 else 56.0), -26.0 + float(d1) * 32.0)
				var ppos: Vector2 = crack_center + dust1_offsets[d1] + drift1 * _cubic_out(dust1_u)
				var p_alpha: float = 0.34 * sin(minf(dust1_u * 2.5, 0.5) * PI) * (1.0 - smoothstep(0.22, 1.0, dust1_u))
				puff.visible = p_alpha > 0.004
				puff.position = ppos - Vector2(118.0, 118.0)
				puff.size = Vector2(236.0, 236.0)
				puff.pivot_offset = Vector2(118.0, 118.0)
				puff.scale = Vector2.ONE * lerpf(0.32, 1.32, _cubic_out(dust1_u))
				puff.rotation_degrees = float(d1 * 71) + dt1 * 22.0 * (1.0 if d1 == 0 else -1.0)
				puff.modulate = Color(1.0, 0.84, 0.62, p_alpha)

		var c1_starts: Array[Vector2] = [
			crack_center + Vector2(-36, -82), crack_center + Vector2(30, -56),
			crack_center + Vector2(-44, 18), crack_center + Vector2(42, 34),
			crack_center + Vector2(-22, 92), crack_center + Vector2(28, 118),
		]
		var c1_vels: Array[Vector2] = [
			Vector2(-115, -72), Vector2(128, -54),
			Vector2(-132, 22), Vector2(140, 16),
			Vector2(-74, 68), Vector2(88, 56),
		]
		for i: int in range(6):
			var node: Control = _splinter_nodes[i]
			var pos1: Vector2 = c1_starts[i] + c1_vels[i] * dt1 + Vector2(0.0, 0.5 * 980.0 * dt1 * dt1)
			var lit1: float = clampf(1.0 - (pos1.x - 560.0) / 760.0, 0.0, 1.0)
			var tint1: Color = Color(0.52, 0.60, 0.72, 1.0).lerp(Color(1.04, 0.86, 0.64, 1.0), lit1 * clampf(lamp_energy, 0.35, 1.3))
			var alpha1: float = 1.0 - smoothstep(0.46, 0.66, dt1)
			node.visible = alpha1 > 0.005
			node.position = pos1 - half_cell
			node.size = _splinter_cell_size
			node.pivot_offset = half_cell
			node.scale = Vector2.ONE * (0.15 + float(i % 3) * 0.032)
			node.rotation_degrees = float(i * 59 + 18) + dt1 * (195.0 + float(i * 28)) * (1.0 if i % 2 == 0 else -1.0)
			node.modulate = Color(tint1.r, tint1.g, tint1.b, alpha1)

		if dt1 >= 0.22:
			var ash1_dt: float = dt1 - 0.22
			for a_idx: int in range(2):
				var ash_node: Control = _splinter_nodes[6 + a_idx]
				var ash_pos: Vector2 = crack_center + Vector2(-24.0 + float(a_idx) * 64.0, 48.0 + float(a_idx) * 34.0 + ash1_dt * 42.0)
				ash_node.visible = true
				ash_node.position = ash_pos - half_cell
				ash_node.size = _splinter_cell_size
				ash_node.pivot_offset = half_cell
				ash_node.scale = Vector2.ONE * 0.12
				ash_node.rotation_degrees = 18.0 + float(a_idx) * 86.0 + ash1_dt * 24.0
				ash_node.modulate = Color(0.78, 0.72, 0.66, 0.56)
		return

	# 第二斧劈穿 (6.65–8.05s)：8 团体积感暖光木尘爆雾 + 14 枚高初速中小型木刺（彻底移除四角生硬巨块）
	if time >= chop2_sec and time <= chop2_sec + 1.40:
		_splinter_layer.visible = true
		var dt: float = time - chop2_sec

		if dt <= 0.96:
			var dust_u: float = _fraction(dt, 0.0, 0.96)
			for d_idx: int in range(_dust_puff_nodes.size()):
				var puff: TextureRect = _dust_puff_nodes[d_idx]
				var p_ang: float = float(d_idx) * TAU / float(DUST_PUFF_COUNT) + 0.34
				var ring_scale: float = 0.85 if d_idx % 2 == 0 else 1.15
				var rim_origin: Vector2 = crack_center + Vector2(cos(p_ang) * 68.0 * ring_scale, sin(p_ang) * 145.0 * ring_scale)
				var drift: Vector2 = Vector2(cos(p_ang) * (135.0 + float(d_idx % 3) * 42.0), sin(p_ang) * 105.0 - 28.0)
				var puff_pos: Vector2 = rim_origin + drift * _cubic_out(dust_u)
				var warm_t: float = clampf(1.0 - (puff_pos.x - 580.0) / 720.0, 0.0, 1.0)
				var dust_col: Color = Color(0.54, 0.61, 0.72, 1.0).lerp(Color(1.08, 0.86, 0.58, 1.0), warm_t * clampf(lamp_energy, 0.38, 1.35))
				var puff_alpha: float = 0.46 * sin(minf(dust_u * 2.5, 0.5) * PI) * (1.0 - smoothstep(0.16, 1.0, dust_u))
				puff.visible = puff_alpha > 0.004
				puff.position = puff_pos - Vector2(118.0, 118.0)
				puff.size = Vector2(236.0, 236.0)
				puff.pivot_offset = Vector2(118.0, 118.0)
				puff.scale = Vector2.ONE * lerpf(0.42, 2.08, _cubic_out(dust_u))
				puff.rotation_degrees = float(d_idx * 47) + dt * 26.0 * (1.0 if d_idx % 2 == 0 else -1.0)
				puff.modulate = Color(dust_col.r, dust_col.g, dust_col.b, puff_alpha)

		for i: int in range(_splinter_nodes.size()):
			var node: Control = _splinter_nodes[i]
			var angle: float = float(i) * TAU / float(SPLINTER_COUNT) + 0.24
			var dir: Vector2 = Vector2(cos(angle), sin(angle))
			var origin: Vector2 = crack_center + Vector2(dir.x * (74.0 + float(i % 3) * 12.0), dir.y * (168.0 + float(i % 4) * 14.0))
			var speed: float = 385.0 + float(i % 5) * 92.0
			var velocity: Vector2 = Vector2(dir.x * speed * 1.18, dir.y * speed * 0.74 - (185.0 + float(i % 3) * 62.0))
			var pos: Vector2 = origin + velocity * dt + Vector2(0.0, 0.5 * 1420.0 * dt * dt)
			var lit_t: float = clampf(1.0 - (pos.x - 560.0) / 760.0, 0.0, 1.0)
			var tint: Color = Color(0.50, 0.58, 0.72, 1.0).lerp(Color(1.06, 0.88, 0.66, 1.0), lit_t * clampf(lamp_energy, 0.35, 1.3))
			var alpha2: float = 1.0 - smoothstep(0.92, 1.36, dt)
			node.visible = alpha2 > 0.005
			node.position = pos - half_cell
			node.size = _splinter_cell_size
			node.pivot_offset = half_cell
			node.scale = Vector2.ONE * (0.18 + float(i % 4) * 0.036)
			node.rotation_degrees = float((i * 47) % 360) + dt * (285.0 + float(i * 29)) * (1.0 if i % 2 == 0 else -1.0)
			node.modulate = Color(tint.r, tint.g, tint.b, alpha2)
		return

	# 8.95–9.55s 死寂期两片细微落灰
	var shot4_end: float = _time("shot4_end_sec")
	var silence_end: float = _time("shot5_silence_end_sec")
	if time >= shot4_end and time < silence_end:
		_splinter_layer.visible = true
		var dt_ash: float = time - shot4_end
		for index_offset: int in range(2):
			var i: int = 4 + index_offset
			var node: Control = _splinter_nodes[i]
			var ash_pos: Vector2 = crack_center + Vector2(-34.0 + float(index_offset) * 72.0, 62.0 + float(index_offset) * 52.0 + dt_ash * 34.0)
			node.visible = true
			node.position = ash_pos - half_cell
			node.size = _splinter_cell_size
			node.pivot_offset = half_cell
			node.scale = Vector2.ONE * 0.12
			node.rotation_degrees = 24.0 + float(index_offset) * 73.0 + dt_ash * 16.0
			node.modulate = Color(0.76, 0.72, 0.68, 0.48)
		return

	var wrench_left_end: float = _time_or("shot5_wrench_left_end_sec", 10.52)
	if time >= silence_end + 0.04 and time < wrench_left_end:
		_splinter_layer.visible = true
		var dt_drop: float = time - silence_end - 0.04
		var starts: Array[Vector2] = [
			crack_center + Vector2(-46, 54),
			crack_center + Vector2(-12, 108),
			crack_center + Vector2(32, 78),
		]
		var velocities: Array[Vector2] = [Vector2(-24, 48), Vector2(-6, 64), Vector2(18, 46)]
		for i: int in range(3):
			var node: Control = _splinter_nodes[i]
			var pos_w: Vector2 = starts[i] + velocities[i] * dt_drop + Vector2(0.0, 0.5 * 420.0 * dt_drop * dt_drop)
			var alpha_w: float = 0.86 * (1.0 - smoothstep(0.32, 0.46, dt_drop))
			node.visible = alpha_w > 0.005
			node.position = pos_w - half_cell
			node.size = _splinter_cell_size
			node.pivot_offset = half_cell
			node.scale = Vector2.ONE * 0.135
			node.rotation_degrees = 40.0 + float(i) * 91.0 + dt_drop * (145.0 + float(i) * 29.0)
			node.modulate = Color(0.84, 0.74, 0.62, alpha_w)
		return

	var wrench_right_end: float = _time_or("shot5_wrench_right_end_sec", 10.95)
	if time >= wrench_left_end + 0.04 and time < wrench_right_end:
		_splinter_layer.visible = true
		var dt_r: float = time - wrench_left_end - 0.04
		var dust_r_u: float = _fraction(dt_r, 0.0, 0.40)
		for dr: int in range(2):
			var puff_r: TextureRect = _dust_puff_nodes[dr]
			var p_start: Vector2 = crack_center + Vector2(36.0 - float(dr) * 64.0, -28.0 + float(dr) * 86.0)
			var p_drift: Vector2 = Vector2(32.0 if dr == 0 else -26.0, 38.0)
			var p_pos: Vector2 = p_start + p_drift * _cubic_out(dust_r_u)
			var pr_alpha: float = 0.24 * sin(minf(dust_r_u * 2.4, 0.5) * PI) * (1.0 - smoothstep(0.24, 1.0, dust_r_u))
			puff_r.visible = pr_alpha > 0.004
			puff_r.position = p_pos - Vector2(118.0, 118.0)
			puff_r.size = Vector2(236.0, 236.0)
			puff_r.pivot_offset = Vector2(118.0, 118.0)
			puff_r.scale = Vector2.ONE * lerpf(0.28, 0.96, _cubic_out(dust_r_u))
			puff_r.rotation_degrees = float(dr * 83) + dt_r * 24.0
			puff_r.modulate = Color(0.96, 0.82, 0.62, pr_alpha)

		var r_starts: Array[Vector2] = [
			crack_center + Vector2(44, -22),
			crack_center + Vector2(52, 46),
			crack_center + Vector2(-36, 92),
			crack_center + Vector2(16, 134),
		]
		var r_vels: Array[Vector2] = [Vector2(34, 38), Vector2(26, 62), Vector2(-22, 54), Vector2(12, 72)]
		for r_idx: int in range(4):
			var node: Control = _splinter_nodes[6 + r_idx]
			var pos_r: Vector2 = r_starts[r_idx] + r_vels[r_idx] * dt_r + Vector2(0.0, 0.5 * 460.0 * dt_r * dt_r)
			var alpha_r: float = 0.86 * (1.0 - smoothstep(0.28, 0.42, dt_r))
			node.visible = alpha_r > 0.005
			node.position = pos_r - half_cell
			node.size = _splinter_cell_size
			node.pivot_offset = half_cell
			node.scale = Vector2.ONE * (0.125 + float(r_idx % 2) * 0.025)
			node.rotation_degrees = 22.0 + float(r_idx) * 78.0 + dt_r * 172.0
			node.modulate = Color(0.84, 0.74, 0.60, alpha_r)
		return

	# 10.82–11.42s 沿 -Z 猛然向门外后抽拔脱：带落一簇木屑与细木灰
	var yank_start: float = _time("shot5_yank_start_sec")
	var yank_dust_end: float = _time_or("shot5_axe_exit_end_sec", 11.85) + 0.07
	if time >= yank_start and time < yank_dust_end:
		_splinter_layer.visible = true
		var dt_out: float = time - yank_start
		var out_dust_u: float = _fraction(dt_out, 0.0, 0.52)
		for dy: int in range(2):
			var puff_y: TextureRect = _dust_puff_nodes[2 + dy]
			var py_pos: Vector2 = crack_center + Vector2(-24.0 + float(dy) * 52.0, -18.0 + float(dy) * 74.0) + Vector2(-14.0 + float(dy) * 28.0, 44.0) * _cubic_out(out_dust_u)
			var py_alpha: float = 0.28 * sin(minf(out_dust_u * 2.5, 0.5) * PI) * (1.0 - smoothstep(0.20, 1.0, out_dust_u))
			puff_y.visible = py_alpha > 0.004
			puff_y.position = py_pos - Vector2(118.0, 118.0)
			puff_y.size = Vector2(236.0, 236.0)
			puff_y.pivot_offset = Vector2(118.0, 118.0)
			puff_y.scale = Vector2.ONE * lerpf(0.30, 1.08, _cubic_out(out_dust_u))
			puff_y.rotation_degrees = float(dy * 67) - dt_out * 22.0
			puff_y.modulate = Color(0.92, 0.78, 0.60, py_alpha)

		var starts_out: Array[Vector2] = [
			crack_center + Vector2(-48, 36), crack_center + Vector2(-18, 96), crack_center + Vector2(36, 68),
			crack_center + Vector2(48, 12), crack_center + Vector2(-28, 132), crack_center + Vector2(20, 118),
		]
		var vels_out: Array[Vector2] = [
			Vector2(-38, 42), Vector2(-12, 68), Vector2(26, 54),
			Vector2(36, 28), Vector2(-22, 74), Vector2(14, 52),
		]
		for k: int in range(6):
			var node: Control = _splinter_nodes[k]
			var pos_o: Vector2 = starts_out[k] + vels_out[k] * dt_out + Vector2(0.0, 0.5 * 520.0 * dt_out * dt_out)
			var alpha_o: float = 0.86 * (1.0 - smoothstep(0.38, 0.56, dt_out))
			node.visible = alpha_o > 0.005
			node.position = pos_o - half_cell
			node.size = _splinter_cell_size
			node.pivot_offset = half_cell
			node.scale = Vector2.ONE * (0.13 + float(k % 3) * 0.025)
			node.rotation_degrees = float(k * 61) + dt_out * (180.0 + float(k * 31))
			node.modulate = Color(0.82, 0.72, 0.62, alpha_o)
		return

	var shot5b_start: float = _time_or("shot5b_start_sec", 12.12)
	var thrust_end: float = _time_or("shot5b_thrust_end_sec", 12.44)
	if time >= shot5b_start and time < thrust_end + 0.04:
		_splinter_layer.visible = true
		var dt_th: float = time - shot5b_start
		var th_starts: Array[Vector2] = [
			crack_center + Vector2(54, 86),
			crack_center + Vector2(72, 134),
			crack_center + Vector2(28, 168),
		]
		var th_vels: Array[Vector2] = [Vector2(88, 24), Vector2(112, 48), Vector2(46, 74)]
		for t_i: int in range(3):
			var node: Control = _splinter_nodes[t_i]
			var pos_th: Vector2 = th_starts[t_i] + th_vels[t_i] * dt_th + Vector2(0.0, 0.5 * 620.0 * dt_th * dt_th)
			var alpha_th: float = 0.88 * (1.0 - smoothstep(0.22, 0.36, dt_th))
			node.visible = alpha_th > 0.005
			node.position = pos_th - half_cell
			node.size = _splinter_cell_size
			node.pivot_offset = half_cell
			node.scale = Vector2.ONE * (0.13 + float(t_i) * 0.02)
			node.rotation_degrees = 32.0 + float(t_i * 77) + dt_th * 240.0
			node.modulate = Color(0.86, 0.75, 0.62, alpha_th)
		return

	var ram_times: Array = _layout.get("shot5b_ram_times", [12.48, 12.82, 13.52])
	for r_i: int in range(ram_times.size()):
		var rt: float = float(ram_times[r_i])
		var dt_ram: float = time - rt
		if dt_ram >= 0.0 and dt_ram < 0.35:
			_splinter_layer.visible = true
			var r_dust_u: float = _fraction(dt_ram, 0.0, 0.34)
			var r_dust_fast: float = pow(r_dust_u, 0.58)
			var ram_dust_origins: Array[Vector2] = [
				crack_center + Vector2(-152.0, -48.0 + float(r_i % 2) * 18.0),
				crack_center + Vector2(-118.0, 174.0 + float(r_i % 2) * 14.0),
				crack_center + Vector2(162.0, -118.0 - float(r_i % 2) * 14.0),
			]
			var ram_dust_drifts: Array[Vector2] = [
				Vector2(-74.0, 32.0),
				Vector2(-56.0, 64.0),
				Vector2(62.0, 36.0),
			]
			for dp: int in range(3):
				var puff_ram: TextureRect = _dust_puff_nodes[dp]
				var p_pos: Vector2 = ram_dust_origins[dp] + ram_dust_drifts[dp] * r_dust_fast
				var p_warm: float = clampf(1.0 - (p_pos.x - 560.0) / 720.0, 0.0, 1.0)
				var p_col: Color = Color(0.40, 0.46, 0.56, 1.0).lerp(Color(0.84, 0.68, 0.48, 1.0), p_warm * clampf(lamp_energy, 0.38, 1.35))
				var p_alpha: float = 0.15 * _ram_strength(r_i) * sin(minf(r_dust_fast * 1.9, 0.5) * PI) * (1.0 - smoothstep(0.24, 1.0, r_dust_u))
				puff_ram.visible = p_alpha > 0.004
				puff_ram.position = p_pos - Vector2(118.0, 118.0)
				puff_ram.size = Vector2(236.0, 236.0)
				puff_ram.pivot_offset = Vector2(118.0, 118.0)
				puff_ram.scale = Vector2.ONE * lerpf(0.32, 0.94, r_dust_fast)
				puff_ram.rotation_degrees = float(r_i * 53 + dp * 67) + dt_ram * 28.0
				puff_ram.modulate = Color(p_col.r, p_col.g, p_col.b, p_alpha)

			var ram_starts: Array[Vector2] = [
				crack_center + Vector2(-92, -108), crack_center + Vector2(68, -118),
				crack_center + Vector2(-104, 52), crack_center + Vector2(-58, 186),
				crack_center + Vector2(54, 242),
			]
			var ram_vels: Array[Vector2] = [
				Vector2(-150, -32), Vector2(165, -24),
				Vector2(-132, 86), Vector2(-68, 134),
				Vector2(84, 148),
			]
			for sp_i: int in range(5):
				var node: Control = _splinter_nodes[(r_i * 3 + sp_i) % SPLINTER_COUNT]
				var s_pos: Vector2 = ram_starts[sp_i] + ram_vels[sp_i] * (dt_ram + 0.045) + Vector2(0.0, 0.5 * 820.0 * dt_ram * dt_ram)
				var s_lit: float = clampf(1.0 - (s_pos.x - 560.0) / 760.0, 0.0, 1.0)
				var s_tint: Color = Color(0.54, 0.62, 0.72, 1.0).lerp(Color(1.02, 0.84, 0.62, 1.0), s_lit * clampf(lamp_energy, 0.35, 1.35))
				var s_alpha: float = 0.90 * _ram_strength(r_i) * (1.0 - smoothstep(0.22, 0.34, dt_ram))
				node.visible = s_alpha > 0.005
				node.position = s_pos - half_cell
				node.size = _splinter_cell_size
				node.pivot_offset = half_cell
				node.scale = Vector2.ONE * (0.145 + float(sp_i % 3) * 0.028)
				node.rotation_degrees = float((r_i * 41 + sp_i * 73) % 360) + dt_ram * (255.0 + float(sp_i * 34)) * (1.0 if sp_i % 2 == 0 else -1.0)
				node.modulate = Color(s_tint.r, s_tint.g, s_tint.b, s_alpha)
			return


func _sample_overlays(time: float) -> void:
	var chop1_sec: float = _time("shot4_chop1_sec")
	var chop2_sec: float = _time("shot4_chop2_sec")
	var fps: float = float(_settings.get("fps", 60))

	# 第一斧重劈：1 帧极短冷暖爆裂闪 + 2 帧微暗红余闪
	var c1_f1: float = chop1_sec + 1.0 / fps
	var c1_end: float = chop1_sec + 3.0 / fps
	if time >= chop1_sec and time < c1_f1:
		_impact_flash.color = Color(0.94, 0.88, 0.78, 0.34)
	elif time >= c1_f1 and time < c1_end:
		var u1: float = _fraction(time, c1_f1, c1_end)
		_impact_flash.color = Color(0.46, 0.07, 0.06, 0.22 * (1.0 - u1))

	# 第二斧劈穿：1 帧冷暖爆裂闪 + 3 帧暗红冲击闪 + 极短门板暗角冲击波
	var c2_f1: float = chop2_sec + 1.0 / fps
	var c2_end: float = chop2_sec + 4.0 / fps
	if time >= chop2_sec and time < c2_f1:
		_impact_flash.color = Color(0.96, 0.90, 0.80, 0.40)
	elif time >= c2_f1 and time < c2_end:
		var u2: float = _fraction(time, c2_f1, c2_end)
		_impact_flash.color = Color(0.50, 0.07, 0.06, 0.30 * (1.0 - u2))

	var crack_focus_uv: Vector2 = _vec(_layout.get("crack_ao_center_uv", [0.50, 0.40]))
	if time >= chop2_sec and time < chop2_sec + 0.16:
		var wave_u: float = _fraction(time, chop2_sec, chop2_sec + 0.16)
		var pulse: float = sin(wave_u * PI)
		_eyelid_vignette.visible = true
		if _eyelid_material != null:
			_eyelid_material.set_shader_parameter("openness", lerpf(0.96, 0.74, pulse))
			_eyelid_material.set_shader_parameter("focus_uv", crack_focus_uv)

	var shot6_start: float = _time_or("shot6_empty_end_sec", 14.55)
	var lock_end: float = _time("shot6_lock_end_sec")
	var shot6_end: float = _time("shot6_end_sec")
	if time >= shot6_start and time < shot6_end:
		_eyelid_vignette.visible = true
		var openness: float = 0.88
		if time >= lock_end:
			var end_open: float = float(_eye_rig.get("eyelid_lock_openness_end", 0.54))
			openness = lerpf(0.88, end_open, smoothstep(0.0, 1.0, _fraction(time, lock_end, shot6_end)))
		if _eyelid_material != null:
			_eyelid_material.set_shader_parameter("openness", openness)
			_eyelid_material.set_shader_parameter("focus_uv", crack_focus_uv)

	# 正式模式字幕隔离：仅镜 6 锁瞳段 14.95–16.75s 显示唯一低语「智勇，把门打开。」
	var subtitle_start: float = _time_or("shot6_subtitle_start_sec", 15.45)
	var subtitle_fade_end: float = _time_or("shot6_subtitle_fade_end_sec", 16.0)
	if time >= subtitle_start and time < shot6_end:
		var sub_u: float = smoothstep(0.0, 1.0, _fraction(time, subtitle_start, subtitle_fade_end))
		_whisper_subtitle.visible = true
		_whisper_subtitle.position = _subtitle_base_pos + Vector2(0.0, lerpf(6.0, 0.0, sub_u))
		_whisper_subtitle.modulate = Color(1, 1, 1, 0.96 * sub_u)

	if bool(_payload.get("show_skip_hint", false)) and time >= _time("preroll_end_sec") and time < shot6_end:
		_skip_hint.visible = true
		_skip_hint.modulate = Color(1, 1, 1, 0.86)

	if time >= shot6_end:
		_warm_black_cut.color = Color(_color("warm_black"), 1.0)
		_whisper_subtitle.visible = false
		_skip_hint.visible = false


func _lamp_energy_at(time: float) -> float:
	var chop1_sec: float = _time("shot4_chop1_sec")
	var chop2_sec: float = _time("shot4_chop2_sec")
	if time < chop1_sec:
		return 1.0
	# 第一斧重劈 (5.95s)：壁灯第 1 次电压闪灭抖动
	if time < chop2_sec:
		var dt1: float = time - chop1_sec
		if dt1 < 0.38:
			var dip1: float = 0.62 * exp(-pow((dt1 - 0.055) / 0.028, 2.0))
			var surge1: float = 0.28 * exp(-pow((dt1 - 0.135) / 0.036, 2.0))
			return clampf(1.0 - dip1 + surge1, 0.20, 1.34)
		return clampf(0.96 + 0.03 * sin(time * 9.1), 0.20, 1.34)
	# 第二斧劈穿 (6.65s)：壁灯剧烈 3 拍电压闪灭
	var dt2: float = time - chop2_sec
	if dt2 < 0.72:
		var d1: float = 0.76 * exp(-pow((dt2 - 0.055) / 0.026, 2.0))
		var s1: float = 0.38 * exp(-pow((dt2 - 0.130) / 0.032, 2.0))
		var d2: float = 0.84 * exp(-pow((dt2 - 0.300) / 0.038, 2.0))
		var s2: float = 0.24 * exp(-pow((dt2 - 0.390) / 0.036, 2.0))
		var d3: float = 0.56 * exp(-pow((dt2 - 0.545) / 0.045, 2.0))
		return clampf(1.0 - d1 + s1 - d2 + s2 - d3, 0.14, 1.42)
	var base_hum: float = 0.97 + 0.03 * sin(time * 7.3)
	var yank_start: float = _time("shot5_yank_start_sec")
	if time >= yank_start and time < yank_start + 0.14:
		base_hum -= 0.22 * sin(_fraction(time, yank_start, yank_start + 0.14) * PI)

	var ram_times: Array = _layout.get("shot5b_ram_times", [12.48, 12.82, 13.52])
	for i in range(ram_times.size()):
		var rt: float = float(ram_times[i])
		var dtr: float = time - rt
		if dtr >= 0.0 and dtr < 0.30:
			var r_dip1: float = 0.54 * exp(-pow((dtr - 0.025) / 0.024, 2.0))
			var r_surge: float = 0.38 * exp(-pow((dtr - 0.085) / 0.030, 2.0))
			var r_dip2: float = 0.32 * exp(-pow((dtr - 0.165) / 0.032, 2.0))
			return clampf(base_hum + _ram_strength(i) * (-r_dip1 + r_surge - r_dip2), 0.44, 1.34)
	return clampf(base_hum, 0.14, 1.42)


func _ram_strength(i: int) -> float:
	var strengths: Array = _layout.get("shot5b_ram_magnitudes", [0.65, 0.80, 1.0])
	return float(strengths[i])


func _sample_shot5b_ram_shake(time: float) -> Dictionary:
	var thrust_end: float = _time_or("shot5b_thrust_end_sec", 12.44)
	var ram_end: float = _time_or("shot5b_ram_end_sec", 14.02)
	if time < thrust_end or time > ram_end + 0.14:
		return {"offset": Vector2.ZERO, "rot_deg": 0.0, "punch_scale": 0.0, "sink_lift": 0.0, "bolt_intensity": 0.0}

	var out_offset := Vector2.ZERO
	var out_rot := 0.0
	var out_punch := 0.0
	var out_lift := 0.0
	var out_bolt := 0.0
	var ram_times: Array = _layout.get("shot5b_ram_times", [12.48, 12.82, 13.52])
	for i: int in range(ram_times.size()):
		var rt: float = float(ram_times[i])
		var dt: float = time - rt
		if dt >= 0.0 and dt < 0.28:
			var sgn: float = 1.0 if i % 2 == 0 else -1.0
			var mag: float = 19.0 * _ram_strength(i)
			var r_amp: float = sgn * 1.18 * _ram_strength(i)
			var env: float = exp(-dt * 12.8) * (1.0 - smoothstep(0.20, 0.28, dt))
			var wave_x: float = cos(dt * 22.0 * TAU)
			var wave_y: float = cos(dt * 19.0 * TAU + 0.35)
			out_offset += Vector2(sgn * mag * wave_x, -mag * 0.60 * wave_y) * env
			out_rot += r_amp * cos(dt * 21.0 * TAU) * env
			out_punch = maxf(out_punch, 0.038 * _ram_strength(i) * env)
			out_lift = minf(out_lift, -4.5 * _ram_strength(i) * env)
			if dt >= 0.035:
				out_bolt = _ram_strength(i) * exp(-(dt - 0.035) * 12.0)

	out_offset.y = clampf(out_offset.y, -15.0, 11.5)
	return {
		"offset": out_offset,
		"rot_deg": out_rot,
		"punch_scale": out_punch,
		"sink_lift": out_lift,
		"bolt_intensity": out_bolt,
	}


func _current_lamp_screen_uv() -> Vector2:
	var lamp_local: Vector2 = _vec(_layout.get("wall_lamp_pos", [496, 428]))
	var pivot: Vector2 = _door_climax_stage.pivot_offset
	var rel: Vector2 = (lamp_local - pivot) * _door_climax_stage.scale
	var rad: float = deg_to_rad(_door_climax_stage.rotation_degrees)
	var rotated: Vector2 = Vector2(
		rel.x * cos(rad) - rel.y * sin(rad),
		rel.x * sin(rad) + rel.y * cos(rad)
	)
	var screen_pos: Vector2 = pivot + _door_climax_stage.position + rotated
	return Vector2(clampf(screen_pos.x / VIEWPORT_SIZE.x, 0.0, 1.0), clampf(screen_pos.y / VIEWPORT_SIZE.y, 0.0, 1.0))


func _door_shut_thud_offset(time: float) -> Vector2:
	var shut_start: float = _time("shot3_end_sec")
	var fps: float = float(_settings.get("fps", 60))
	if time < shut_start or time >= shut_start + 3.0 / fps:
		return Vector2.ZERO
	var idx: int = clampi(int(floor((time - shut_start) * fps + 0.00001)), 0, 2)
	var thuds: Array[Vector2] = [Vector2(0.0, 11.0), Vector2(0.0, -6.0), Vector2(0.0, 3.0)]
	return thuds[idx]


func _door_wrench_and_release_shake(time: float) -> Vector2:
	var out: Vector2 = Vector2.ZERO
	# 9.55s 第一段向左掰柄卡死门板共振
	var silence_end: float = _time("shot5_silence_end_sec")
	if time >= silence_end and time < silence_end + 0.18:
		var dt1: float = time - silence_end
		out += Vector2(sin(dt1 * 34.0 * TAU) * -5.4, cos(dt1 * 29.0 * TAU) * 3.4) * exp(-dt1 * 16.0)
	# 10.02s 第二段向右掰柄松动门板共振
	var wrench_left_end: float = _time_or("shot5_wrench_left_end_sec", 10.52)
	if time >= wrench_left_end and time < wrench_left_end + 0.18:
		var dt2: float = time - wrench_left_end
		out += Vector2(sin(dt2 * 33.0 * TAU) * 5.8, cos(dt2 * 28.0 * TAU) * 3.6) * exp(-dt2 * 15.5)
	# 10.45–10.82s 发力蓄势共振 + 10.82s 沿 -Z 猛然拔脱释放回弹震动
	var wrench_right_end: float = _time_or("shot5_wrench_right_end_sec", 10.95)
	var yank_start: float = _time("shot5_yank_start_sec")
	if time >= wrench_right_end and time < yank_start:
		out += Vector2(sin(time * 36.0 * TAU) * 1.6, cos(time * 31.0 * TAU) * 1.2)
	elif time >= yank_start and time < yank_start + 0.18:
		var dt3: float = time - yank_start
		out += Vector2(sin(dt3 * 30.0 * TAU) * 8.8, cos(dt3 * 25.0 * TAU) * 5.8) * exp(-dt3 * 17.5)
	# 14.12s 镜 6 扒缝手指扣紧右下半段断木边缘时的轻微门板受压微颤
	var grip_hit: float = _time_or("shot5b_pull_hand_start_sec", 14.4) + 0.22
	if time >= grip_hit and time < grip_hit + 0.15:
		var dt_g: float = time - grip_hit
		out += Vector2(sin(dt_g * 31.0 * TAU) * 2.2, cos(dt_g * 26.0 * TAU) * 1.5) * exp(-dt_g * 19.0)
	return out


func _phase_at(time: float) -> int:
	if time < _time("preroll_end_sec"):
		return ChasePhase.PREROLL
	if time < _time("shot1_end_sec"):
		return ChasePhase.SHOT1_AMBUSH
	if time < _time("shot2_end_sec"):
		return ChasePhase.SHOT2_FLEE
	if time < _time("shot3_end_sec"):
		return ChasePhase.SHOT3_THROW_SLAM
	if time < _time("shot4_end_sec"):
		return ChasePhase.SHOT4_DOOR_SPLIT
	if time < _time_or("shot5b_start_sec", _time("shot5_end_sec")):
		return ChasePhase.SHOT5_PULL_AXE
	if time < _time_or("shot5b_end_sec", 14.55):
		return ChasePhase.SHOT5B_ARM_REACH_BOLT
	if time < _time("shot6_end_sec"):
		return ChasePhase.SHOT6_MOTHER_EYE
	return ChasePhase.END_BLACKOUT


func _shot_at(time: float) -> String:
	if time < _time("preroll_end_sec"):
		return "PRE_ROLL"
	if time < _time("shot1_end_sec"):
		return "SHOT_01_AMBUSH"
	if time < _time("shot2_end_sec"):
		return "SHOT_02_FLEE"
	if time < _time("shot3_end_sec"):
		return "SHOT_03_THROW_SLAM"
	if time < _time("shot4_end_sec"):
		return "SHOT_04_DOOR_SPLIT"
	if time < _time_or("shot5b_start_sec", _time("shot5_end_sec")):
		return "SHOT_05_PULL_AXE"
	if time < _time_or("shot5b_end_sec", 14.55):
		return "SHOT_05B_ARM_REACH_BOLT"
	if time < _time("shot6_end_sec"):
		return "SHOT_06_MOTHER_EYE"
	return "END_BLACKOUT"


func _relay_phase_changed(phase_index: int, next_phase_name: String) -> void:
	UIManager.suspicion_chase_phase_changed.emit(phase_index, next_phase_name)


func get_timeline_time() -> float:
	return _elapsed_sec


func is_mandatory() -> bool:
	return true


func skip_to_archive_drop() -> void:
	finish_and_handoff(true)


func finish_and_handoff(skipped: bool = false) -> void:
	if _handed_off:
		return
	_handed_off = true
	set_process(false)
	if skipped:
		chase_sfx_cue.emit("chase_sfx_stop_all", {"reason": "skipped"})
	chase_phase = ChasePhase.HANDED_OFF
	phase_name = PHASE_NAMES[chase_phase]
	if _reported_phase != chase_phase:
		_reported_phase = chase_phase
		chase_phase_changed.emit(chase_phase, phase_name)
	if bool(_payload.get("mark_murdered", true)):
		LoopSaveManager.set_flag("murdered", true)
	chase_handoff_requested.emit(skipped)
	UIManager.suspicion_chase_finished.emit(skipped)
	var merged_result: Dictionary = LoopSaveManager.get_ending_result().duplicate(true)
	var payload_result: Variant = _payload.get("result", {})
	if payload_result is Dictionary:
		merged_result.merge((payload_result as Dictionary).duplicate(true), true)
	if not (payload_result is Dictionary and not String(payload_result.get("reason", "")).is_empty()):
		merged_result["reason"] = String(_settings.get("archive_reason", "遭遇不测"))
	merged_result["success"] = false
	merged_result["is_murdered_exposed"] = true
	var handoff_payload: Dictionary = {
		"variant": String(_settings.get("handoff_variant", "LOOP_MURDERED_EXPOSED")),
		"start_at_shot2": bool(_settings.get("handoff_start_at_shot2", true)),
		"blood_stage": int(_settings.get("handoff_blood_stage", 1)),
		"result": merged_result,
	}
	UIManager.show_death_ending(handoff_payload)


func advance_time(delta_sec: float) -> void:
	_process(delta_sec)


func _input(event: InputEvent) -> void:
	_try_skip(event)


func _unhandled_input(event: InputEvent) -> void:
	_try_skip(event)


func _try_skip(event: InputEvent) -> void:
	if UIManager.is_gm_open() or _handed_off or not is_visible_in_tree() or UIManager.overlay_stack.is_empty() or UIManager.overlay_stack.back() != self:
		return
	if (_elapsed_sec - _start_time_sec) < float(_settings.get("skip_guard_sec", 0.4)):
		return
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var pressed: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]
	if clicked or pressed or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		skip_to_archive_drop()


func _apply_door_swing_base_uniforms(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("close_progress", 0.0)
	mat.set_shader_parameter("leaf_u_min", float(_layout.get("door_swing_leaf_u_min", 0.2413)))
	mat.set_shader_parameter("leaf_u_max", float(_layout.get("door_swing_leaf_u_max", 0.8048)))
	mat.set_shader_parameter("hinge_screen_x", float(_layout.get("door_swing_hinge_screen_x", 0.2413)))
	mat.set_shader_parameter("closed_right_screen_x", float(_layout.get("door_swing_closed_right_screen_x", 0.8048)))
	mat.set_shader_parameter("motion_blur", 0.0)
	mat.set_shader_parameter("edge_shadow", 0.55)
	mat.set_shader_parameter("open_angle_max_deg", float(_layout.get("door_swing_open_angle_max_deg", 80.0)))
	mat.set_shader_parameter("persp_depth", float(_layout.get("door_swing_persp_depth", 0.18)))
	mat.set_shader_parameter("horizon_v", float(_layout.get("door_swing_horizon_v", 0.53)))
	mat.set_shader_parameter("door_top_v", float(_layout.get("door_swing_door_top_v", 0.105)))
	mat.set_shader_parameter("door_top_v_right", float(_layout.get("door_swing_door_top_v_right", 0.053)))
	mat.set_shader_parameter("edge_thickness_uv", float(_layout.get("door_swing_edge_thickness_uv", 0.0155)))
	mat.set_shader_parameter("hardware_protrusion_uv", float(_layout.get("door_swing_hardware_protrusion_uv", 0.0035)))
	mat.set_shader_parameter("hinge_slant", float(_layout.get("door_swing_hinge_slant", -0.0579)))
	mat.set_shader_parameter("right_jamb_slant", float(_layout.get("door_swing_right_jamb_slant", 0.0536)))
	mat.set_shader_parameter("full_frame_snap", float(_layout.get("door_swing_full_frame_snap", 1.0)))
	mat.set_shader_parameter("uv_is_bleed", float(_layout.get("door_swing_uv_is_bleed", 1.0)))


func _make_father_lunge_material(is_axe_arm: bool) -> ShaderMaterial:
	var mat: ShaderMaterial = _make_shader_material(SHADER_FATHER_3D_LUNGE)
	if mat == null:
		return null
	_reset_father_lunge_uniforms(mat, is_axe_arm)
	return mat


func _reset_father_lunge_uniforms(mat: ShaderMaterial, is_axe_arm: bool) -> void:
	mat.set_shader_parameter("is_axe_arm", 1.0 if is_axe_arm else 0.0)
	mat.set_shader_parameter("lunge_progress", 0.0)
	mat.set_shader_parameter("chop_amount", -0.03)
	mat.set_shader_parameter("chop_motion_blur", 0.0)
	mat.set_shader_parameter("blade_glint", 0.0)
	mat.set_shader_parameter("door_edge_screen_u", 0.34)
	mat.set_shader_parameter("close_progress", 0.0)
	mat.set_shader_parameter("shoulder_pivot_uv", Vector2(0.388, 0.455))


func _compute_door_outer_screen_u(cp: float, v_ref: float) -> float:
	var open_max: float = float(_layout.get("door_swing_open_angle_max_deg", 80.0))
	var persp_d: float = float(_layout.get("door_swing_persp_depth", 0.18))
	var h_uv: float = float(_layout.get("door_swing_hinge_screen_x", 0.2413))
	var r_uv: float = float(_layout.get("door_swing_closed_right_screen_x", 0.8048))
	var h_slant: float = float(_layout.get("door_swing_hinge_slant", -0.0579))
	var r_slant: float = float(_layout.get("door_swing_right_jamb_slant", 0.0536))
	var edge_th_uv: float = float(_layout.get("door_swing_edge_thickness_uv", 0.0155))
	var is_bleed_uv: bool = float(_layout.get("door_swing_uv_is_bleed", 1.0)) > 0.5

	var theta: float = (1.0 - clampf(cp, 0.0, 1.0)) * deg_to_rad(open_max)
	var cos_t: float = cos(theta)
	var sin_t: float = sin(theta)
	var k_val: float = clampf(sin_t * persp_d, 0.0, 0.45)
	var hinge_x: float = h_uv + (v_ref - 0.5) * h_slant
	var right_x: float = r_uv + (v_ref - 0.5) * r_slant
	var x_outer_uv: float = hinge_x + maxf(right_x - hinge_x, 0.001) * cos_t + edge_th_uv * sin_t / maxf(1.0 - k_val, 0.55)
	if is_bleed_uv:
		var bleed_rect: Rect2 = _bleed_rect()
		var x_scr: float = bleed_rect.position.x + x_outer_uv * bleed_rect.size.x
		return clampf(x_scr / VIEWPORT_SIZE.x, 0.0, 1.0)
	return clampf(x_outer_uv, 0.0, 1.0)


func _build_door_bolt_rig(bleed: Rect2, rod_path: String, handle_path: String, keeper_path: String, add_mat: Material) -> void:
	_door_bolt_rig = _control(_shot3_group, "DoorBoltRig", bleed)
	_door_bolt_rig.visible = false
	var rod_tex: Texture2D = load(rod_path) as Texture2D
	var handle_tex: Texture2D = load(handle_path) as Texture2D

	_bolt_rod_shadow = TextureRect.new()
	_bolt_rod_shadow.name = "BoltRodShadow"
	_bolt_rod_shadow.texture = rod_tex
	_bolt_rod_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bolt_rod_shadow.stretch_mode = TextureRect.STRETCH_SCALE
	_bolt_rod_shadow.position = Vector2(1400.0, 614.0)
	_bolt_rod_shadow.size = Vector2(320.0, 64.0)
	_bolt_rod_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bolt_rod_shadow.modulate = Color(0.025, 0.020, 0.025, 0.52)
	_door_bolt_rig.add_child(_bolt_rod_shadow)

	_bolt_rod = TextureRect.new()
	_bolt_rod.name = "BoltRod"
	_bolt_rod.texture = rod_tex
	_bolt_rod.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bolt_rod.stretch_mode = TextureRect.STRETCH_SCALE
	_bolt_rod.position = Vector2(1400.0, 614.0)
	_bolt_rod.size = Vector2(320.0, 64.0)
	_bolt_rod.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_door_bolt_rig.add_child(_bolt_rod)

	if _resource_exists(keeper_path):
		_bolt_keeper_cap = TextureRect.new()
		_bolt_keeper_cap.name = "BoltKeeperCap"
		_bolt_keeper_cap.texture = load(keeper_path) as Texture2D
		_bolt_keeper_cap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_bolt_keeper_cap.stretch_mode = TextureRect.STRETCH_SCALE
		_bolt_keeper_cap.position = Vector2(1652.0, 614.0)
		_bolt_keeper_cap.size = Vector2(64.0, 64.0)
		_bolt_keeper_cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_door_bolt_rig.add_child(_bolt_keeper_cap)

	_bolt_handle_shadow = TextureRect.new()
	_bolt_handle_shadow.name = "BoltHandleShadow"
	_bolt_handle_shadow.texture = handle_tex
	_bolt_handle_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bolt_handle_shadow.stretch_mode = TextureRect.STRETCH_SCALE
	_bolt_handle_shadow.position = Vector2(1508.0, 622.0)
	_bolt_handle_shadow.size = Vector2(96.0, 128.0)
	_bolt_handle_shadow.pivot_offset = Vector2(48.0, 24.0)
	_bolt_handle_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bolt_handle_shadow.modulate = Color(0.025, 0.020, 0.025, 0.48)
	_door_bolt_rig.add_child(_bolt_handle_shadow)

	_grips.append(_art_layer(_door_bolt_rig, "BoltGripHandBack", "child_hand_right_grip_back", Rect2(0, 0, 960, 600), ""))
	_bolt_handle = TextureRect.new()
	_bolt_handle.name = "BoltHandle"
	_bolt_handle.texture = handle_tex
	_bolt_handle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bolt_handle.stretch_mode = TextureRect.STRETCH_SCALE
	_bolt_handle.position = Vector2(1508.0, 622.0)
	_bolt_handle.size = Vector2(96.0, 128.0)
	_bolt_handle.pivot_offset = Vector2(48.0, 24.0)
	_bolt_handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_door_bolt_rig.add_child(_bolt_handle)
	_grips.append(_art_layer(_door_bolt_rig, "BoltGripHandFront", "child_hand_right_grip_front", Rect2(0, 0, 960, 600), ""))

	_bolt_lock_glint = _make_glow_rect(
		_door_bolt_rig, "BoltLockGlint", Vector2(1610.0, 646.0), Vector2(88.0, 36.0),
		_make_axe_glint_texture(), add_mat
	)
	_bolt_lock_glint.visible = false


func _sample_door_bolt_rig(time: float) -> void:
	if _door_bolt_rig == null or _bolt_rod == null or _bolt_handle == null:
		return
	_door_bolt_rig.visible = true
	var slide_start: float = _time_or("shot3_bolt_slide_start_sec", 5.72)
	var slide_end: float = _time_or("shot3_bolt_slide_end_sec", 5.91)
	var drop_end: float = _time_or("shot3_bolt_drop_end_sec", 6.08)
	var unlocked_shift: float = float(_layout.get("bolt_unlocked_shift_px", -56.0))
	var unlocked_rot: float = float(_layout.get("bolt_unlocked_rot_deg", -76.0))

	var shift_x: float = 0.0
	var handle_rot: float = 0.0
	var handle_sy: float = 1.0
	var glint_alpha: float = 0.0
	var glint_center: Vector2 = Vector2(1618.0, 646.0)
	var glint_rot: float = 8.0

	if time < slide_start:
		shift_x = unlocked_shift
		handle_rot = unlocked_rot
		handle_sy = 0.83
	elif time < slide_end:
		var raw_sl: float = _fraction(time, slide_start, slide_end)
		var u_sl: float = _cubic_in_out(pow(raw_sl, 0.80))
		shift_x = lerpf(unlocked_shift, 0.0, u_sl)
		handle_rot = unlocked_rot
		handle_sy = 0.83
		glint_alpha = 0.28 * sin(raw_sl * PI)
		glint_center = Vector2(lerpf(1560.0, 1666.0, u_sl), 642.0)
		glint_rot = 4.0
	elif time < drop_end:
		var raw_dr: float = _fraction(time, slide_end, drop_end)
		var u_dr: float = clampf(pow(raw_dr, 1.42), 0.0, 1.0)
		shift_x = 0.0
		handle_rot = lerpf(unlocked_rot, 0.0, u_dr)
		handle_sy = lerpf(0.83, 1.0, u_dr)
		glint_alpha = 0.22 * (1.0 - raw_dr)
		glint_center = Vector2(1672.0, 646.0)
	elif time < drop_end + 0.09:
		# 扁铁拨柄撞入底板锁槽后的清脆金属微回弹 (-3.4° -> 0°)
		var reb_u: float = _fraction(time, drop_end, drop_end + 0.09)
		shift_x = 0.0
		handle_rot = -3.4 * sin(reb_u * PI) * (1.0 - reb_u)
		handle_sy = 1.0
		glint_alpha = 0.30 * sin(reb_u * PI)
		glint_center = Vector2(1558.0, 692.0)
		glint_rot = 78.0
	else:
		shift_x = 0.0
		handle_rot = 0.0
		handle_sy = 1.0

	_bolt_rod.position = Vector2(1400.0 + shift_x, 614.0)
	if _bolt_rod_shadow != null:
		_bolt_rod_shadow.position = Vector2(1400.0 + shift_x + 4.0, 614.0 + 6.0)

	_bolt_handle.position = Vector2(1508.0 + shift_x, 622.0)
	_bolt_handle.rotation_degrees = handle_rot
	_bolt_handle.scale = Vector2(1.0, handle_sy)
	if _bolt_handle_shadow != null:
		var lift_f: float = clampf(absf(handle_rot) / 76.0, 0.0, 1.0)
		_bolt_handle_shadow.position = Vector2(1508.0 + shift_x + lerpf(7.0, 12.0, lift_f), 622.0 + lerpf(8.0, 13.0, lift_f))
		_bolt_handle_shadow.rotation_degrees = handle_rot
		_bolt_handle_shadow.scale = Vector2(1.0, handle_sy)
		_bolt_handle_shadow.modulate = Color(0.025, 0.020, 0.025, lerpf(0.50, 0.36, lift_f))

	if _bolt_lock_glint != null:
		_bolt_lock_glint.visible = glint_alpha > 0.005
		_bolt_lock_glint.position = glint_center - Vector2(44.0, 18.0)
		_bolt_lock_glint.rotation_degrees = glint_rot
		_bolt_lock_glint.modulate = Color(0.80, 0.88, 0.98, glint_alpha)


func _make_swing_hand_node(parent: Node, node_name: String, tex: Texture2D, pivot: Vector2, mat: Material) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.name = node_name
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.position = Vector2.ZERO
	rect.size = Vector2(960, 600)
	rect.pivot_offset = pivot
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = mat
	rect.visible = false
	parent.add_child(rect)
	return rect


func _place_swing_hand(node: TextureRect, palm_screen: Vector2, pivot: Vector2, scale_vec: Vector2, rot_deg: float, tint: Color) -> void:
	if node == null:
		return
	node.visible = true
	node.position = palm_screen - pivot
	node.size = Vector2(960, 600)
	node.pivot_offset = pivot
	node.scale = scale_vec
	node.rotation_degrees = rot_deg
	node.modulate = tint


func _make_arm_reach_material() -> ShaderMaterial:
	var mat: ShaderMaterial = _make_shader_material(SHADER_HAND_RIM_CLIP)
	if mat == null:
		return _make_relight_material(0.44, 0.58, 0.28)
	_apply_arm_reach_base_uniforms(mat)
	return mat


func _apply_arm_reach_base_uniforms(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("lamp_energy", 1.0)
	mat.set_shader_parameter("lamp_screen_uv", Vector2(0.258, 0.396))
	mat.set_shader_parameter("relight_strength", 0.36)
	mat.set_shader_parameter("shadow_floor", 0.66)
	mat.set_shader_parameter("depth_darken", 0.0)
	mat.set_shader_parameter("despill_magenta", 0.28)
	mat.set_shader_parameter("overall_alpha", 1.0)
	mat.set_shader_parameter("wrist_clip_u", float(_layout.get("father_reach_wrist_clip_u", 0.02)))
	mat.set_shader_parameter("wrist_feather_u", float(_layout.get("father_reach_wrist_feather_u", 0.04)))
	mat.set_shader_parameter("wrist_clip_slant", float(_layout.get("father_reach_wrist_clip_slant", 0.04)))
	mat.set_shader_parameter("wrist_shadow_span", float(_layout.get("father_reach_wrist_shadow_span", 0.07)))
	mat.set_shader_parameter("wood_rim_u", float(_layout.get("father_reach_wood_rim_u", 0.24)))
	mat.set_shader_parameter("arm_cavity_vignette", float(_layout.get("father_reach_arm_cavity_vignette", 0.56)))
	mat.set_shader_parameter("cavity_center_y", float(_layout.get("father_reach_cavity_center_y", 0.50)))
	mat.set_shader_parameter("cavity_pinch_y", float(_layout.get("father_reach_cavity_pinch_y", 0.45)))
	mat.set_shader_parameter("rim_wood_ao", float(_layout.get("father_reach_rim_wood_ao", 0.40)))
	mat.set_shader_parameter("contact_shadow_offset", _vec(_layout.get("father_reach_shadow_offset", [0.030, 0.040])))
	mat.set_shader_parameter("contact_shadow_softness", float(_layout.get("father_reach_shadow_softness", 1.35)))
	mat.set_shader_parameter("contact_shadow_strength", float(_layout.get("father_reach_shadow_strength", 0.74)))


func _make_shader_material(shader_path: String) -> ShaderMaterial:
	if shader_path.is_empty() or not ResourceLoader.exists(shader_path):
		return null
	var shader: Shader = load(shader_path) as Shader
	if shader == null:
		return null
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	return mat


func _make_relight_material(relight_strength: float, shadow_floor: float, despill_magenta: float) -> ShaderMaterial:
	var mat: ShaderMaterial = _make_shader_material(SHADER_ENV_RELIGHT)
	if mat == null:
		return null
	mat.set_shader_parameter("lamp_energy", 1.0)
	mat.set_shader_parameter("lamp_screen_uv", Vector2(0.258, 0.396))
	mat.set_shader_parameter("relight_strength", relight_strength)
	mat.set_shader_parameter("shadow_floor", shadow_floor)
	mat.set_shader_parameter("depth_darken", 0.0)
	mat.set_shader_parameter("despill_magenta", despill_magenta)
	mat.set_shader_parameter("overall_alpha", 1.0)
	return mat


func _make_hand_rim_clip_material() -> ShaderMaterial:
	var mat: ShaderMaterial = _make_shader_material(SHADER_HAND_RIM_CLIP)
	if mat == null:
		return _make_relight_material(0.82, 0.30, 0.35)
	mat.set_shader_parameter("lamp_energy", 1.0)
	mat.set_shader_parameter("lamp_screen_uv", Vector2(0.258, 0.396))
	mat.set_shader_parameter("relight_strength", 0.86)
	mat.set_shader_parameter("shadow_floor", 0.28)
	mat.set_shader_parameter("depth_darken", 0.0)
	mat.set_shader_parameter("despill_magenta", 0.35)
	mat.set_shader_parameter("overall_alpha", 1.0)
	mat.set_shader_parameter("wrist_clip_u", float(_layout.get("father_hand_wrist_clip_u", 0.195)))
	mat.set_shader_parameter("wrist_feather_u", float(_layout.get("father_hand_wrist_feather_u", 0.075)))
	mat.set_shader_parameter("wrist_clip_slant", float(_layout.get("father_hand_wrist_clip_slant", 0.18)))
	mat.set_shader_parameter("wrist_shadow_span", float(_layout.get("father_hand_wrist_shadow_span", 0.26)))
	mat.set_shader_parameter("wood_rim_u", float(_layout.get("father_hand_wood_rim_u", 0.42)))
	mat.set_shader_parameter("contact_shadow_offset", _vec(_layout.get("father_hand_shadow_offset", [0.018, 0.020])))
	mat.set_shader_parameter("contact_shadow_strength", float(_layout.get("father_hand_shadow_strength", 0.66)))
	return mat


func _make_glow_rect(parent: Node, node_name: String, center: Vector2, rect_size: Vector2, tex: Texture2D, mat: Material) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.name = node_name
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.position = center - rect_size * 0.5
	rect.size = rect_size
	rect.pivot_offset = rect_size * 0.5
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = mat
	parent.add_child(rect)
	return rect


func _make_radial_glow_texture(inner_col: Color, mid_col: Color, outer_col: Color) -> GradientTexture2D:
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.32, 1.0])
	grad.colors = PackedColorArray([inner_col, mid_col, outer_col])
	tex.gradient = grad
	return tex


func _make_axe_glint_texture() -> ImageTexture:
	# 克制细斜冷铁反光带（无十字星芒、无游戏特效亮核）
	var img: Image = Image.create(96, 40, false, Image.FORMAT_RGBA8)
	for y: int in range(40):
		var dy: float = (float(y) - 19.5) / 19.5
		for x: int in range(96):
			var dx: float = (float(x) - 47.5) / 47.5
			var band: float = exp(-dx * dx * 3.4) * exp(-dy * dy * 14.0)
			var edge_soft: float = 1.0 - smoothstep(0.55, 1.0, absf(dx))
			var v: float = clampf(band * edge_soft, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.76, 0.84, 0.92, v))
	return ImageTexture.create_from_image(img)


func _make_dust_puff_texture() -> ImageTexture:
	# 体积感多层絮状木尘纹理，用于壁灯斜射下的爆雾散射
	var img: Image = Image.create(112, 112, false, Image.FORMAT_RGBA8)
	for y: int in range(112):
		var dy: float = (float(y) - 55.5) / 55.5
		for x: int in range(112):
			var dx: float = (float(x) - 55.5) / 55.5
			var r0: float = sqrt(dx * dx + dy * dy)
			var ang: float = atan2(dy, dx)
			var wobble: float = 0.11 * sin(ang * 3.0 + 0.5) + 0.07 * cos(ang * 5.0 - 0.8) + 0.04 * sin(ang * 7.0 + 1.4)
			var main_lobe: float = clampf(1.0 - smoothstep(0.14, 0.94, r0 + wobble), 0.0, 1.0)
			var sub_a: float = clampf(1.0 - smoothstep(0.10, 0.62, sqrt(pow(dx - 0.22, 2.0) + pow(dy + 0.14, 2.0))), 0.0, 1.0)
			var sub_b: float = clampf(1.0 - smoothstep(0.10, 0.58, sqrt(pow(dx + 0.24, 2.0) + pow(dy - 0.16, 2.0))), 0.0, 1.0)
			var density: float = clampf(main_lobe * main_lobe * 0.72 + (sub_a * sub_a + sub_b * sub_b) * 0.26, 0.0, 1.0)
			var core_warm: float = clampf(1.0 - r0 * 0.85, 0.0, 1.0)
			img.set_pixel(x, y, Color(lerpf(0.84, 0.95, core_warm), lerpf(0.70, 0.82, core_warm), lerpf(0.54, 0.62, core_warm), density * 0.86))
	return ImageTexture.create_from_image(img)


func _art_layer(parent: Node, node_name: String, asset_key: String, bounds: Rect2, fallback_kind: String) -> Control:
	var path: String = String(_assets.get(asset_key, "")) if not asset_key.is_empty() else ""
	if not path.is_empty() and _resource_exists(path):
		var texture_node: TextureRect = TextureRect.new()
		texture_node.name = node_name
		texture_node.texture = load(path) as Texture2D
		texture_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture_node.stretch_mode = TextureRect.STRETCH_SCALE
		texture_node.position = bounds.position
		texture_node.size = bounds.size
		texture_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(texture_node)
		return texture_node
	var fallback: Control = FALLBACK_ART.new() as Control
	fallback.name = node_name
	fallback.position = bounds.position
	fallback.size = bounds.size
	fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fallback.set("kind", fallback_kind)
	parent.add_child(fallback)
	return fallback


func _control(parent: Node, node_name: String, bounds: Rect2) -> Control:
	var node: Control = Control.new()
	node.name = node_name
	node.position = bounds.position
	node.size = bounds.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


func _color_rect(parent: Node, node_name: String, bounds: Rect2, color: Color) -> ColorRect:
	var node: ColorRect = ColorRect.new()
	node.name = node_name
	node.position = bounds.position
	node.size = bounds.size
	node.color = color
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


func _resource_exists(path: String) -> bool:
	return not path.is_empty() and ResourceLoader.exists(path, "Texture2D")


func _time(key: String) -> float:
	return float(_timeline.get(key, 0.0))


func _time_or(key: String, default_val: float) -> float:
	return float(_timeline.get(key, default_val))


func _color(key: String) -> Color:
	return Color(String(_colors.get(key, "#ffffff")))


func _vec(value: Variant) -> Vector2:
	if value is Array and (value as Array).size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	return Vector2.ZERO


func _rect_from_array(value: Variant) -> Rect2:
	if value is Array and (value as Array).size() >= 4:
		return Rect2(float(value[0]), float(value[1]), float(value[2]), float(value[3]))
	return Rect2()


func _bleed_rect() -> Rect2:
	var origin: Vector2 = _vec(_layout.get("bleed_origin", [-64, -36]))
	var bleed_size: Vector2 = _vec(_layout.get("bleed_size", [2048, 1152]))
	return Rect2(origin, bleed_size)


func _fraction(value: float, start: float, end: float) -> float:
	if end <= start:
		return 1.0 if value >= end else 0.0
	return clampf((value - start) / (end - start), 0.0, 1.0)


func _cubic_out(value: float) -> float:
	var clamped: float = clampf(value, 0.0, 1.0)
	return 1.0 - pow(1.0 - clamped, 3.0)


func _cubic_in_out(value: float) -> float:
	var clamped: float = clampf(value, 0.0, 1.0)
	if clamped < 0.5:
		return 4.0 * clamped * clamped * clamped
	return 1.0 - pow(-2.0 * clamped + 2.0, 3.0) * 0.5
