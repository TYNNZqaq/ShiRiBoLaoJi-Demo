extends Control

signal opening_phase_changed(phase_index: int, phase_name: String)
signal opening_shot_changed(shot_id: String)
signal opening_dialogue_started(turn_index: int, speaker_id: String)
signal opening_finished()

enum OpeningPhase {
	ACT1_WAKE_WINDOW = 0,
	ACT2_HUM_FLASHBACK = 1,
	ACT3_CUP_MATCH_CUT = 2,
	ACT4_PARENTS_DIALOGUE = 3,
	ACT5_QUEST_HANDOFF = 4,
	FINISHED = 5,
}

const PHASE_NAMES: Array[String] = [
	"ACT1_WAKE_WINDOW",
	"ACT2_HUM_FLASHBACK",
	"ACT3_CUP_MATCH_CUT",
	"ACT4_PARENTS_DIALOGUE",
	"ACT5_QUEST_HANDOFF",
	"FINISHED",
]

const FALLBACK_ART_PATH: String = "res://scripts/ui/OpeningFallbackArt.gd"
const SHRIKE_SHEET_PATH: String = "res://assets/ui/startup/shrike_anim_sheet.png"
const SUNBEAM_PATH: String = "res://assets/scenes/fx/fx_sunbeam_wedge.png"
const EYELID_SHADER_PATH: String = "res://shaders/eyelid_vignette.gdshader"
const BLUR_SHADER_PATH: String = "res://shaders/gaussian_blur_darken.gdshader"

const DEFAULT_ASSETS: Dictionary = {
	"pov_window_bg": "res://assets/ui/opening_cutscene/pov/op_pov_window_courtyard_bg.png",
	"pov_window_fg": "res://assets/visual_polish/opening/op_pov_window_ironbars_fg_clean.png",
	"pov_desk_bg": "res://assets/ui/opening_cutscene/pov/op_pov_desk_unwashed_cup_bg.png",
	"pov_milk_cup": "res://assets/ui/opening_cutscene/pov/op_pov_unwashed_milk_cup_prop.png",
	"pov_hand_sheet": "res://assets/visual_polish/opening/op_pov_hand_reach_grab_sheet_clean.png",
	"fb_shop_window": "res://assets/ui/opening_cutscene/flashback/op_fb_shop_window_attract.png",
	"fb_pricetag": "res://assets/ui/opening_cutscene/flashback/op_fb_cassette_pricetag_closeup.png",
	"fb_empty_pocket": "res://assets/ui/opening_cutscene/flashback/op_fb_empty_pocket_sigh.png",
	"fb_vignette_frame": "res://assets/ui/opening_cutscene/flashback/op_fb_memory_vignette_frame.png",
	"chr_bed_wakeup": "res://assets/characters/player/zhiyong_bed_wakeup.png",
	"chr_hold_cup_walk": "res://assets/visual_polish/sprites/zhiyong_hold_cup_walk_clean.png",
	"bust_zhiyong_plead": "res://assets/characters/portraits/he_zhiyong_bust_plead.png",
	"bust_heyigang_stern": "res://assets/characters/portraits/heyigang_bust_stern.png",
	"bust_zhengxiuxiu_weary": "res://assets/characters/portraits/zhengxiuxiu_bust_weary.png",
	"ui_milk_cup_unwashed": "res://assets/ui/items_formal/item_milk_cup_unwashed.png",
	"ui_hum_notes": "res://assets/ui/opening_cutscene/ui_music_hum_notes.png",
	"ui_quest_banner": "res://assets/ui/opening_cutscene/ui_main_quest_banner.png",
}

const DEFAULT_DIALOGUE_TURNS: Array[Dictionary] = [
	{
		"speaker_id": "zhengxiuxiu",
		"speaker_name": "郑秀秀",
		"camera_x": 1800.0,
		"portrait": "res://assets/characters/portraits/zhengxiuxiu_bust_weary.png",
		"fallback_portrait": "res://assets/characters/portraits/zhengxiuxiu_bust.png",
		"pages": [
			"智勇，怎么现在才端出来？昨晚给你热的甜牛奶，喝完又不顺手冲一下——闷了一宿，杯壁这圈干奶渍最难刷了。"
		],
	},
	{
		"speaker_id": "he_zhiyong",
		"speaker_name": "何智勇",
		"camera_x": 1800.0,
		"portrait": "res://assets/characters/portraits/he_zhiyong_bust_plead.png",
		"fallback_portrait": "res://assets/characters/portraits/he_zhiyong_bust.png",
		"pages": [
			"妈，我下次一定记得洗……那个，昨天放学我路过铁道口那家二手商店，看到橱窗里有一盘特别好听的磁带，还有那台银灰色的磁带播放器！",
			"老板说连机子带磁带一共五十块钱……爸，妈，你们能不能先借我五十块？我保证以后每天帮家里干活！"
		],
	},
	{
		"speaker_id": "heyigang",
		"speaker_name": "何一刚",
		"camera_x": 1740.0,
		"portrait": "res://assets/characters/portraits/heyigang_bust_stern.png",
		"fallback_portrait": "res://assets/characters/portraits/heyigang_bust.png",
		"pages": [
			"五十块？你当五十块钱是大风刮来的？现在老厂效益一年不如一年，院里多少人家连买菜都要掰着指头算！",
			"我和你妈从早到晚守着前面这间小卖部，卖一瓶汽水、一袋盐巴才挣一两毛钱毛利——大人在外面赚钱有多不容易，你九岁了也该懂点事！"
		],
	},
	{
		"speaker_id": "zhengxiuxiu",
		"speaker_name": "郑秀秀",
		"camera_x": 1740.0,
		"portrait": "res://assets/characters/portraits/zhengxiuxiu_bust_weary.png",
		"fallback_portrait": "res://assets/characters/portraits/zhengxiuxiu_bust.png",
		"pages": [
			"行了老何，大清早别冲孩子发火。智勇，想要的东西不能伸手跟家里白要——这十天放假，前面小卖部看店、还有院里街坊邻居的跑腿零工，到处都要人搭把手。",
			"只要你在第十天结束前，靠自己的双手攒够这五十块钱，妈就陪你去二手商店把磁带机买回来。去，把你那本黑皮日记本拿出来记上吧！"
		],
	},
]

const ACT1_END_SEC: float = 11.5
const ACT2_END_SEC: float = 29.0
const ACT3_MATCH_CUT_SEC: float = 34.5
const ACT3_END_SEC: float = 39.5
const ACT5_START_SEC: float = 55.5
const TOTAL_DURATION_SEC: float = 60.5
const POV_WINDOW_ORIGIN: Vector2 = Vector2(-64.0, -36.0)
const SHRIKE_CELL_CENTER: Vector2 = Vector2(128.0, 128.0)
const DEFAULT_WINDOW_SHRIKE_BAR_CONTACT_IMG: Vector2 = Vector2(1416.0, 462.0)
const DEFAULT_WINDOW_SHRIKE_CLAW_PIVOT: Vector2 = Vector2(128.0, 188.0)
const DEFAULT_WINDOW_SHRIKE_SCALE: float = 0.46
const DEFAULT_WINDOW_SHRIKE_FLY_TARGET: Vector2 = Vector2(1780.0, 152.0)

var opening_phase: int = OpeningPhase.ACT1_WAKE_WINDOW
var phase_name: String = "ACT1_WAKE_WINDOW"
var current_shot_id: String = "SHOT_01"
var dialogue_turn_index: int = -1

var uses_formal_pov_window_bg: bool = false
var uses_formal_pov_window_fg: bool = false
var uses_formal_pov_desk_bg: bool = false
var uses_formal_pov_milk_cup: bool = false
var uses_formal_pov_hand_sheet: bool = false
var uses_formal_fb_shop_window: bool = false
var uses_formal_fb_pricetag: bool = false
var uses_formal_fb_empty_pocket: bool = false
var uses_formal_fb_vignette: bool = false
var uses_formal_hum_notes: bool = false
var uses_formal_quest_banner: bool = false
var uses_formal_cup_icon: bool = false
var uses_formal_chr_bed_wakeup: bool = false
var uses_formal_chr_hold_cup_walk: bool = false
var uses_formal_bust_zhiyong_plead: bool = false
var uses_formal_bust_heyigang_stern: bool = false
var uses_formal_bust_zhengxiuxiu_weary: bool = false

var _settings: Dictionary = {}
var _assets: Dictionary = {}
var _dialogue_turns: Array[Dictionary] = []
var _elapsed_sec: float = 0.0
var _skip_hold_elapsed: float = 0.0
var _skip_hold_target: float = 0.6
var _waiting_for_dialogue: bool = false
var _act4_completed: bool = false
var _hud_pulsed_in_act5: bool = false
var _stamp_shown_in_act5: bool = false
var _finished: bool = false

var _bed_start_pos: Vector2 = Vector2(2380.0, 1098.0)
var _talk_stop_pos: Vector2 = Vector2(1880.0, 1098.0)
var _father_cutscene_pos: Vector2 = Vector2(1560.0, 1096.0)
var _father_home_pos: Vector2 = Vector2(1020.0, 1096.0)
var _mother_cutscene_pos: Vector2 = Vector2(2080.0, 1096.0)
var _mother_home_pos: Vector2 = Vector2(2100.0, 1096.0)
var _cam_start_pos: Vector2 = Vector2(2240.0, 760.0)
var _cam_start_zoom: float = 1.28
var _cam_talk_pos: Vector2 = Vector2(1800.0, 680.0)
var _cam_talk_zoom: float = 0.96
var _cam_father_x: float = 1740.0
var _cam_gameplay_pos: Vector2 = Vector2(1872.0, 648.0)
var _cam_gameplay_zoom: float = 0.833333
var _window_shrike_bar_contact_img: Vector2 = DEFAULT_WINDOW_SHRIKE_BAR_CONTACT_IMG
var _window_shrike_claw_pivot: Vector2 = DEFAULT_WINDOW_SHRIKE_CLAW_PIVOT
var _window_shrike_scale: float = DEFAULT_WINDOW_SHRIKE_SCALE
var _window_shrike_fly_target: Vector2 = DEFAULT_WINDOW_SHRIKE_FLY_TARGET

var _warm_black_base: ColorRect
var _pov_window_group: Control
var _pov_window_bg: Control
var _window_shrike: AnimatedSprite2D
var _window_sunbeam: TextureRect
var _pov_window_fg: Control
var _hum_notes_layer: Control
var _warm_sepia_wash: ColorRect

var _flashback_group: Control
var _fb_shop_layer: Control
var _fb_pricetag_layer: Control
var _fb_pocket_layer: Control
var _fb_vignette_layer: Control

var _pov_desk_group: Control
var _pov_desk_bg: Control
var _pov_static_milk_cup: Control
var _pov_hand_rect: TextureRect
var _pov_hand_atlas: AtlasTexture

var _blur_overlay: ColorRect
var _blur_material: ShaderMaterial
var _eyelid_overlay: ColorRect
var _eyelid_material: ShaderMaterial

var _subtitle_backdrop: TextureRect
var _subtitle_label: Label
var _cup_handoff_card: Control
var _cup_handoff_tween: Tween
var _quest_banner_root: Control
var _quest_banner_art: Control
var _quest_title_label: Label
var _quest_desc_label: Label
var _skip_hint_label: Label
var _skip_bar_bg: ColorRect
var _skip_bar_fill: ColorRect


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("modal_overlay")
	configure_opening_cutscene()


func is_mandatory() -> bool:
	return true


func configure_opening_cutscene(payload: Dictionary = {}) -> void:
	_settings = GameConfig.get_section("opening_cutscene")
	_assets = DEFAULT_ASSETS.duplicate(true)
	_assets.merge(_settings.get("assets", {}), true)
	_assets.merge(payload.get("asset_overrides", {}), true)

	_skip_hold_target = maxf(0.15, float(_settings.get("skip_hold_sec", 0.6)))
	_bed_start_pos = _cfg_vec("bed_start_pos", Vector2(2380.0, 1098.0))
	_talk_stop_pos = _cfg_vec("talk_stop_pos", Vector2(1880.0, 1098.0))
	_father_cutscene_pos = _cfg_vec("father_cutscene_pos", Vector2(1560.0, 1096.0))
	_father_home_pos = _cfg_vec("father_home_pos", Vector2(1020.0, 1096.0))
	_mother_cutscene_pos = _cfg_vec("mother_cutscene_pos", Vector2(2080.0, 1096.0))
	_mother_home_pos = _cfg_vec("mother_home_pos", Vector2(2100.0, 1096.0))

	var cs: Dictionary = _settings.get("camera_start", {})
	_cam_start_pos = _arr_vec(cs.get("pos", []), Vector2(2240.0, 760.0))
	_cam_start_zoom = float(cs.get("zoom", 1.28))

	var ct: Dictionary = _settings.get("camera_talk", {})
	_cam_talk_pos = _arr_vec(ct.get("pos", []), Vector2(1800.0, 680.0))
	_cam_talk_zoom = float(ct.get("zoom", 0.96))
	_cam_father_x = float(_settings.get("camera_father_shift_x", 1740.0))

	var cg: Dictionary = _settings.get("camera_gameplay", {})
	_cam_gameplay_pos = _arr_vec(cg.get("pos", []), Vector2(1872.0, 648.0))
	_cam_gameplay_zoom = float(cg.get("zoom", 0.833333))
	_window_shrike_bar_contact_img = _cfg_vec("window_shrike_bar_contact_img", DEFAULT_WINDOW_SHRIKE_BAR_CONTACT_IMG)
	_window_shrike_scale = maxf(0.05, float(_settings.get("window_shrike_scale", DEFAULT_WINDOW_SHRIKE_SCALE)))
	_window_shrike_fly_target = _cfg_vec("window_shrike_fly_target", DEFAULT_WINDOW_SHRIKE_FLY_TARGET)
	_window_shrike_claw_pivot = _resolve_shrike_perch_claw_pivot()

	_finished = false
	_waiting_for_dialogue = false
	_act4_completed = false
	_hud_pulsed_in_act5 = false
	_stamp_shown_in_act5 = false
	dialogue_turn_index = -1
	_skip_hold_elapsed = 0.0

	for child: Node in get_children():
		remove_child(child)
		child.queue_free()

	_build_layers()
	uses_formal_chr_bed_wakeup = _exists(String(_assets.get("chr_bed_wakeup", "")))
	uses_formal_chr_hold_cup_walk = _exists(String(_assets.get("chr_hold_cup_walk", "")))
	uses_formal_bust_zhiyong_plead = _exists(String(_assets.get("bust_zhiyong_plead", "")))
	uses_formal_bust_heyigang_stern = _exists(String(_assets.get("bust_heyigang_stern", "")))
	uses_formal_bust_zhengxiuxiu_weary = _exists(String(_assets.get("bust_zhengxiuxiu_weary", "")))
	_prepare_world_for_opening()
	set_process(true)
	set_timeline_time(0.0)


func _build_layers() -> void:
	var full: Rect2 = Rect2(0.0, 0.0, 1920.0, 1080.0)
	_warm_black_base = _make_color_rect(self, "WarmBlackBase", full, Color("0e0b09"))

	# Act I & Act II start: First-person bedroom window layers (2048x1152 over 1920x1080)
	_pov_window_group = _make_control(self, "PovWindowGroup", full)
	_pov_window_group.pivot_offset = Vector2(1340.0, 360.0)
	var pov_canvas_rect: Rect2 = Rect2(-64.0, -36.0, 2048.0, 1152.0)

	var win_bg_path: String = String(_assets.get("pov_window_bg", ""))
	uses_formal_pov_window_bg = _exists(win_bg_path)
	_pov_window_bg = UIManager.make_texture(_pov_window_group, win_bg_path, pov_canvas_rect, "PovWindowBg") if uses_formal_pov_window_bg else _make_color_rect(_pov_window_group, "PovWindowBgFallback", pov_canvas_rect, Color("8a7c66"))

	_window_shrike = _build_window_shrike(_pov_window_group)

	if _exists(SUNBEAM_PATH):
		_window_sunbeam = UIManager.make_texture(_pov_window_group, SUNBEAM_PATH, Rect2(860.0, -40.0, 620.0, 980.0), "WindowSunbeam")
		_window_sunbeam.rotation_degrees = 18.0
		_window_sunbeam.modulate = Color(1.0, 0.92, 0.72, 0.34)
		var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_window_sunbeam.material = add_mat

	var win_fg_path: String = String(_assets.get("pov_window_fg", ""))
	uses_formal_pov_window_fg = _exists(win_fg_path)
	_pov_window_fg = UIManager.make_texture(_pov_window_group, win_fg_path, pov_canvas_rect, "PovWindowIronbarsFg") if uses_formal_pov_window_fg else _make_control(_pov_window_group, "PovWindowIronbarsFgFallback", pov_canvas_rect)

	var notes_rect: Rect2 = Rect2(680.0, 520.0, 512.0, 256.0)
	var notes_path: String = String(_assets.get("ui_hum_notes", ""))
	uses_formal_hum_notes = _exists(notes_path)
	_hum_notes_layer = UIManager.make_texture(_pov_window_group, notes_path, notes_rect, "HumNotesLayer") if uses_formal_hum_notes else _create_fallback_art(_pov_window_group, "HumNotesLayer", "hum_notes", notes_rect)
	_hum_notes_layer.hide()

	_warm_sepia_wash = _make_color_rect(_pov_window_group, "WarmSepiaWash", full, Color(0.84, 0.68, 0.46, 0.0))

	# Act II: Yesterday's secondhand shop 3-panel flashback + deckle memory vignette frame
	_flashback_group = _make_control(self, "FlashbackGroup", full)
	_flashback_group.hide()
	var fb_inner_rect: Rect2 = Rect2(160.0, 90.0, 1600.0, 900.0)

	var fb1_path: String = String(_assets.get("fb_shop_window", ""))
	uses_formal_fb_shop_window = _exists(fb1_path)
	_fb_shop_layer = UIManager.make_texture(_flashback_group, fb1_path, fb_inner_rect, "FbShopWindowAttract") if uses_formal_fb_shop_window else _create_fallback_art(_flashback_group, "FbShopWindowAttract", "fb_pricetag_closeup", fb_inner_rect)
	_fb_shop_layer.pivot_offset = Vector2(800.0, 450.0)

	var fb2_path: String = String(_assets.get("fb_pricetag", ""))
	uses_formal_fb_pricetag = _exists(fb2_path)
	_fb_pricetag_layer = UIManager.make_texture(_flashback_group, fb2_path, fb_inner_rect, "FbCassettePricetag") if uses_formal_fb_pricetag else _create_fallback_art(_flashback_group, "FbCassettePricetag", "fb_pricetag_closeup", fb_inner_rect)
	_fb_pricetag_layer.pivot_offset = Vector2(800.0, 450.0)

	var fb3_path: String = String(_assets.get("fb_empty_pocket", ""))
	uses_formal_fb_empty_pocket = _exists(fb3_path)
	_fb_pocket_layer = UIManager.make_texture(_flashback_group, fb3_path, fb_inner_rect, "FbEmptyPocketSigh") if uses_formal_fb_empty_pocket else _create_fallback_art(_flashback_group, "FbEmptyPocketSigh", "fb_empty_pocket", fb_inner_rect)
	_fb_pocket_layer.pivot_offset = Vector2(800.0, 450.0)

	var vig_path: String = String(_assets.get("fb_vignette_frame", ""))
	uses_formal_fb_vignette = _exists(vig_path)
	_fb_vignette_layer = UIManager.make_texture(_flashback_group, vig_path, full, "MemoryVignetteFrame") if uses_formal_fb_vignette else _create_fallback_art(_flashback_group, "MemoryVignetteFrame", "memory_vignette_frame", full)

	# Act IIIa: Morning bedside desk POV + unwashed milk cup + 4-frame hand reach sheet
	_pov_desk_group = _make_control(self, "PovDeskGroup", full)
	_pov_desk_group.hide()

	var desk_bg_path: String = String(_assets.get("pov_desk_bg", ""))
	uses_formal_pov_desk_bg = _exists(desk_bg_path)
	_pov_desk_bg = UIManager.make_texture(_pov_desk_group, desk_bg_path, pov_canvas_rect, "PovDeskBg") if uses_formal_pov_desk_bg else _make_color_rect(_pov_desk_group, "PovDeskBgFallback", pov_canvas_rect, Color("5a4838"))

	var cup_prop_rect: Rect2 = Rect2(870.0, 370.0, 380.0, 380.0)
	var cup_prop_path: String = String(_assets.get("pov_milk_cup", ""))
	uses_formal_pov_milk_cup = _exists(cup_prop_path)
	_pov_static_milk_cup = UIManager.make_texture(_pov_desk_group, cup_prop_path, cup_prop_rect, "PovUnwashedMilkCupProp") if uses_formal_pov_milk_cup else _make_color_rect(_pov_desk_group, "PovMilkCupFallback", cup_prop_rect, Color(0.92, 0.89, 0.82, 0.9))

	_pov_hand_rect = TextureRect.new()
	_pov_hand_rect.name = "PovHandReachSprite"
	_pov_hand_rect.position = Vector2(760.0, 360.0)
	_pov_hand_rect.size = Vector2(960.0, 720.0)
	_pov_hand_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pov_hand_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_pov_hand_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hand_path: String = String(_assets.get("pov_hand_sheet", ""))
	uses_formal_pov_hand_sheet = _exists(hand_path)
	if uses_formal_pov_hand_sheet:
		_pov_hand_atlas = AtlasTexture.new()
		_pov_hand_atlas.atlas = load(hand_path) as Texture2D
		_pov_hand_atlas.region = Rect2(0.0, 0.0, 960.0, 720.0)
		_pov_hand_rect.texture = _pov_hand_atlas
	_pov_hand_rect.hide()
	_pov_desk_group.add_child(_pov_hand_rect)

	# Wakeup optical blur + eyelid blink shaders (SHOT_01)
	_blur_overlay = _make_color_rect(self, "WakeBlurOverlay", full, Color.WHITE)
	if _exists(BLUR_SHADER_PATH):
		_blur_material = ShaderMaterial.new()
		_blur_material.shader = load(BLUR_SHADER_PATH) as Shader
		_blur_overlay.material = _blur_material

	_eyelid_overlay = _make_color_rect(self, "WakeEyelidOverlay", full, Color("0e0b09"))
	if _exists(EYELID_SHADER_PATH):
		_eyelid_material = ShaderMaterial.new()
		_eyelid_material.shader = load(EYELID_SHADER_PATH) as Shader
		_eyelid_material.set_shader_parameter("dark_color", Color("0e0b09"))
		_eyelid_material.set_shader_parameter("focus_uv", Vector2(0.52, 0.48))
		_eyelid_material.set_shader_parameter("openness", 0.0)
		_eyelid_overlay.material = _eyelid_material

	# Narrative subtitles (Acts I–III)
	_subtitle_backdrop = TextureRect.new()
	_subtitle_backdrop.name = "SubtitleBackdrop"
	_subtitle_backdrop.position = Vector2(260,936)
	_subtitle_backdrop.size = Vector2(1400,68)
	_subtitle_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ramp := GradientTexture1D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.offsets = PackedFloat32Array([0.0,0.22,0.78,1.0])
	ramp.gradient.colors = PackedColorArray([Color("100c0900"),Color("100c09ad"),Color("100c09ad"),Color("100c0900")])
	ramp.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	_subtitle_backdrop.texture = ramp
	add_child(_subtitle_backdrop)
	_subtitle_backdrop.hide()
	_subtitle_label = UIManager.make_label(self, "", Rect2(280.0, 938.0, 1360.0, 64.0), 27, Color("f4e4c1"))
	_subtitle_label.name = "OpeningSubtitleLabel"
	_subtitle_label.add_theme_font_override("font", UIManager.get_dialogue_font("important"))
	_subtitle_label.add_theme_color_override("font_outline_color", Color("140f0c"))
	_subtitle_label.add_theme_constant_override("outline_size", 3)
	_subtitle_label.hide()

	# Act IV: Milk cup handoff mini-toast card
	_build_cup_handoff_card()

	# Act V: Main Quest Banner (`Rect2(360, 168, 1200, 160)`)
	_build_quest_banner()

	# Long-press skip hint & progress bar (bottom-right)
	var hint_text: String = String(_settings.get("skip_hint", "长按 Space / Esc 跳过开场"))
	_skip_hint_label = UIManager.make_label(self, hint_text, Rect2(1430.0, 1018.0, 446.0, 34.0), 19, Color("f2e3c4"))
	_skip_hint_label.name = "SkipHintLabel"
	UIManager.dark_label(_skip_hint_label, 0.66)
	_skip_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_bar_bg = _make_color_rect(self, "SkipHoldBarBg", Rect2(1656.0, 1054.0, 220.0, 6.0), Color(0.18, 0.14, 0.11, 0.75))
	_skip_bar_bg.hide()
	_skip_bar_fill = _make_color_rect(_skip_bar_bg, "SkipHoldBarFill", Rect2(0.0, 0.0, 0.0, 6.0), Color("e6c27a"))


func _build_window_shrike(parent: Node) -> AnimatedSprite2D:
	var bird: AnimatedSprite2D = AnimatedSprite2D.new()
	bird.name = "WindowShrikeSprite"
	if _exists(SHRIKE_SHEET_PATH):
		var sheet: Texture2D = load(SHRIKE_SHEET_PATH) as Texture2D
		var frames: SpriteFrames = SpriteFrames.new()
		frames.remove_animation("default")
		for anim_spec: Array in [["fly_loop", 0, 11.0, true], ["land_perch", 1, 8.0, false]]:
			var anim_name: String = String(anim_spec[0])
			var row: int = int(anim_spec[1])
			frames.add_animation(anim_name)
			frames.set_animation_speed(anim_name, float(anim_spec[2]))
			frames.set_animation_loop(anim_name, bool(anim_spec[3]))
			for col: int in range(6):
				var atlas: AtlasTexture = AtlasTexture.new()
				atlas.atlas = sheet
				atlas.region = Rect2(col * 256, row * 256, 256, 256)
				frames.add_frame(anim_name, atlas)
		bird.sprite_frames = frames
		bird.animation = "land_perch"
		bird.frame = 5
	bird.flip_h = false
	bird.scale = Vector2.ONE * _window_shrike_scale
	bird.position = _window_shrike_perch_position_at_fg(POV_WINDOW_ORIGIN)
	parent.add_child(bird)
	return bird


func _resolve_shrike_perch_claw_pivot() -> Vector2:
	var startup_cfg: Dictionary = GameConfig.get_section("startup")
	var pivots: Variant = startup_cfg.get("perch_cell_pivots", [])
	if pivots is Array and (pivots as Array).size() > 5:
		return _arr_vec((pivots as Array)[5], DEFAULT_WINDOW_SHRIKE_CLAW_PIVOT)
	return DEFAULT_WINDOW_SHRIKE_CLAW_PIVOT


func _window_fg_position_at(t: float) -> Vector2:
	var sway_x: float = sin(t * 0.55) * 14.0
	var sway_y: float = cos(t * 0.42) * 8.0
	return Vector2(
		clampf(POV_WINDOW_ORIGIN.x + sway_x * 1.35, -128.0, 0.0),
		clampf(POV_WINDOW_ORIGIN.y + sway_y * 1.35, -72.0, 0.0)
	)


func _window_shrike_perch_position_at_fg(fg_pos: Vector2) -> Vector2:
	var claw_offset: Vector2 = (_window_shrike_claw_pivot - SHRIKE_CELL_CENTER) * _window_shrike_scale
	return fg_pos + _window_shrike_bar_contact_img - claw_offset


func _build_cup_handoff_card() -> void:
	_cup_handoff_card = _make_control(self, "CupHandoffToast", Rect2(640.0, 712.0, 640.0, 74.0))
	if _exists("res://assets/ui/retro_pack/banner_clue_prompt.png"):
		UIManager.make_nine_patch(_cup_handoff_card, "res://assets/ui/retro_pack/banner_clue_prompt.png", Rect2(0.0, 0.0, 640.0, 74.0), Vector4(31, 12, 10, 12), 1.5)
	else:
		_make_color_rect(_cup_handoff_card, "CardBg", Rect2(0.0, 0.0, 640.0, 74.0), Color("dfd1b4"))
	var icon_path: String = String(_assets.get("ui_milk_cup_unwashed", ""))
	uses_formal_cup_icon = _exists(icon_path)
	if uses_formal_cup_icon:
		UIManager.make_texture(_cup_handoff_card, icon_path, Rect2(26.0, 7.0, 60.0, 60.0), "CupToastIcon")
	elif _exists(String(_assets.get("pov_milk_cup", ""))):
		UIManager.make_texture(_cup_handoff_card, String(_assets.get("pov_milk_cup", "")), Rect2(26.0, 7.0, 60.0, 60.0), "CupToastIcon")
	else:
		_create_fallback_art(_cup_handoff_card, "CupToastIcon", "milk_cup_unwashed", Rect2(26.0, 7.0, 60.0, 60.0))
	var toast_msg: String = String(_settings.get("cup_handoff_toast", "把隔夜没洗的牛奶杯递给了妈妈"))
	var lbl: Label = UIManager.make_label(_cup_handoff_card, toast_msg, Rect2(96.0, 10.0, 516.0, 54.0), 23, Color("322820"))
	lbl.name = "CupToastLabel"
	_cup_handoff_card.hide()


func _build_quest_banner() -> void:
	var banner_rect: Rect2 = Rect2(360.0, 168.0, 1200.0, 160.0)
	_quest_banner_root = _make_control(self, "MainQuestBannerRoot", banner_rect)
	var banner_path: String = String(_assets.get("ui_quest_banner", ""))
	uses_formal_quest_banner = _exists(banner_path)
	if uses_formal_quest_banner:
		_quest_banner_art = UIManager.make_nine_patch(_quest_banner_root, banner_path, Rect2(0.0, 0.0, 1200.0, 160.0), Vector4(64, 24, 64, 24), 1.0)
		_quest_banner_art.name = "MainQuestBannerArt"
	else:
		_quest_banner_art = _create_fallback_art(_quest_banner_root, "MainQuestBannerArt", "quest_banner", Rect2(0.0, 0.0, 1200.0, 160.0))
	var q_title: String = String(_settings.get("quest_banner_title", "【主线目标开启】夏日磁带 · 十日攒钱计划"))
	var q_desc: String = String(_settings.get("quest_banner_desc", "在第 10 天结束前靠日常零工攒够 50.00 元，前往轻轨道口二手商店买下磁带播放器"))
	_quest_title_label = UIManager.make_label(_quest_banner_root, q_title, Rect2(110.0, 24.0, 980.0, 52.0), 30, Color("762c29"))
	_quest_title_label.name = "QuestBannerTitleLabel"
	_quest_title_label.add_theme_font_override("font", UIManager.get_dialogue_font("important"))
	_quest_desc_label = UIManager.make_label(_quest_banner_root, q_desc, Rect2(110.0, 82.0, 980.0, 48.0), 21, Color("322820"))
	_quest_desc_label.name = "QuestBannerDescLabel"
	_quest_banner_root.hide()


func _create_fallback_art(parent: Node, node_name: String, kind: String, bounds: Rect2) -> Control:
	var node: Control = null
	if _exists(FALLBACK_ART_PATH):
		var script_res: Script = load(FALLBACK_ART_PATH) as Script
		if script_res != null:
			var built: Variant = script_res.call("create", kind, Rect2(Vector2.ZERO, bounds.size))
			if built is Control:
				node = built as Control
	if node == null:
		node = ColorRect.new()
		(node as ColorRect).color = Color(0.86, 0.79, 0.66, 0.94) if kind == "quest_banner" else Color(0.14, 0.11, 0.09, 0.85)
	node.name = node_name
	node.position = bounds.position
	node.size = bounds.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


func _prepare_world_for_opening() -> void:
	var world: WorldSceneBase = _get_world()
	var hud: Control = _get_main_hud()
	if hud != null:
		hud.modulate.a = 0.0
	if world == null:
		return
	if world.entry_push_tween != null:
		world.entry_push_tween.kill()
	if world.camera_tween != null:
		world.camera_tween.kill()
	world.closeup_active = true
	if world.player != null:
		world.player.cancel_auto_interaction()
		world.player.position = world.clamp_character_to_ground(_bed_start_pos)
		world.player.z_index = roundi(world.player.get_foot_y())
		world.player.set_opening_carry_cup_mode(true)
		world.player.set_opening_walk_state(false, true, 0.0)
	_place_parent_npc(world, "heyigang", _father_cutscene_pos, "right")
	_set_npc_cutscene_action(world, "heyigang", "idle", "right", 0.0)
	_place_parent_npc(world, "zhengxiuxiu", _mother_cutscene_pos, "left")
	_apply_world_camera(world, _cam_start_pos, _cam_start_zoom)


func _process(delta: float) -> void:
	if _finished:
		return
	_update_skip_hold(delta)
	if _finished or _waiting_for_dialogue:
		return
	var next_t: float = _elapsed_sec + delta
	if _elapsed_sec < ACT3_END_SEC and next_t >= ACT3_END_SEC and not _act4_completed:
		set_timeline_time(ACT3_END_SEC)
		return
	set_timeline_time(next_t)


func _update_skip_hold(delta: float) -> void:
	var holding: bool = not UIManager.is_gm_open() and (Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_ESCAPE) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ESCAPE))
	if holding:
		_skip_hold_elapsed = minf(_skip_hold_target, _skip_hold_elapsed + delta)
		_skip_bar_bg.show()
		_skip_bar_fill.size.x = 220.0 * clampf(_skip_hold_elapsed / _skip_hold_target, 0.0, 1.0)
		if _skip_hold_elapsed >= _skip_hold_target:
			skip_to_handoff()
	elif _skip_hold_elapsed > 0.0:
		_skip_hold_elapsed = maxf(0.0, _skip_hold_elapsed - delta * 2.5)
		_skip_bar_fill.size.x = 220.0 * clampf(_skip_hold_elapsed / _skip_hold_target, 0.0, 1.0)
		if is_zero_approx(_skip_hold_elapsed):
			_skip_bar_bg.hide()


func get_timeline_time() -> float:
	return _elapsed_sec


func get_current_shot_id() -> String:
	return current_shot_id


func get_phase_name() -> String:
	return phase_name


func get_dialogue_turn_index() -> int:
	return dialogue_turn_index


func set_timeline_time(t: float) -> void:
	if _finished:
		return
	_elapsed_sec = clampf(t, 0.0, TOTAL_DURATION_SEC)
	_skip_hint_label.visible = _elapsed_sec < ACT5_START_SEC
	_skip_hint_label.modulate.a = 1.0 - smoothstep(ACT5_START_SEC - 0.25, ACT5_START_SEC, _elapsed_sec)
	if _elapsed_sec < ACT3_END_SEC:
		_act4_completed = false
		dialogue_turn_index = -1
	var shot_next: String = _resolve_shot_id(_elapsed_sec)
	if shot_next != current_shot_id:
		current_shot_id = shot_next
		opening_shot_changed.emit(current_shot_id)

	var phase_next: int = _resolve_phase(_elapsed_sec)
	if phase_next != opening_phase:
		opening_phase = phase_next
		phase_name = PHASE_NAMES[clampi(opening_phase, 0, PHASE_NAMES.size() - 1)]
		opening_phase_changed.emit(opening_phase, phase_name)

	if _elapsed_sec < ACT1_END_SEC:
		_waiting_for_dialogue = false
		mouse_filter = Control.MOUSE_FILTER_STOP
		_close_child_dialogue_if_open()
		_reset_timeline_visual_defaults()
		_apply_act1(_elapsed_sec)
	elif _elapsed_sec < ACT2_END_SEC:
		_waiting_for_dialogue = false
		mouse_filter = Control.MOUSE_FILTER_STOP
		_close_child_dialogue_if_open()
		_reset_timeline_visual_defaults()
		_apply_act2(_elapsed_sec)
	elif _elapsed_sec < ACT3_END_SEC:
		_waiting_for_dialogue = false
		mouse_filter = Control.MOUSE_FILTER_STOP
		_close_child_dialogue_if_open()
		_reset_timeline_visual_defaults()
		_apply_act3(_elapsed_sec)
	elif _elapsed_sec < ACT5_START_SEC and not _act4_completed:
		_enter_act4_dialogue()
	else:
		_waiting_for_dialogue = false
		mouse_filter = Control.MOUSE_FILTER_STOP
		_close_child_dialogue_if_open()
		_reset_timeline_visual_defaults()
		_apply_act5(_elapsed_sec)
		if _elapsed_sec >= TOTAL_DURATION_SEC:
			finish_and_handoff()


func _reset_timeline_visual_defaults() -> void:
	_warm_black_base.hide()
	_warm_black_base.modulate = Color.WHITE
	_warm_black_base.color = Color("0e0b09")

	_pov_window_group.hide()
	_pov_window_group.position = Vector2.ZERO
	_pov_window_group.scale = Vector2.ONE
	_pov_window_group.modulate = Color.WHITE
	_pov_window_bg.position = POV_WINDOW_ORIGIN
	_pov_window_bg.modulate = Color.WHITE
	_pov_window_fg.position = POV_WINDOW_ORIGIN
	_pov_window_fg.modulate = Color.WHITE
	if _window_shrike != null:
		_window_shrike.hide()
		_window_shrike.flip_h = false
		_window_shrike.position = _window_shrike_perch_position_at_fg(POV_WINDOW_ORIGIN)
		_window_shrike.scale = Vector2.ONE * _window_shrike_scale
		_window_shrike.modulate = Color.WHITE
		if _window_shrike.sprite_frames != null:
			_window_shrike.animation = "land_perch"
			_window_shrike.frame = 5
	_hum_notes_layer.hide()
	_hum_notes_layer.position = Vector2(680.0, 520.0)
	_hum_notes_layer.scale = Vector2.ONE
	_hum_notes_layer.modulate = Color.WHITE
	_warm_sepia_wash.color = Color(0.84, 0.68, 0.46, 0.0)

	_flashback_group.hide()
	_flashback_group.position = Vector2.ZERO
	_flashback_group.scale = Vector2.ONE
	_flashback_group.modulate = Color.WHITE
	for fb_layer: Control in [_fb_shop_layer, _fb_pricetag_layer, _fb_pocket_layer]:
		fb_layer.hide()
		fb_layer.position = Vector2(160.0, 90.0)
		fb_layer.scale = Vector2.ONE
		fb_layer.modulate = Color.WHITE
	_fb_vignette_layer.hide()
	_fb_vignette_layer.position = Vector2.ZERO
	_fb_vignette_layer.scale = Vector2.ONE
	_fb_vignette_layer.modulate = Color.WHITE

	_pov_desk_group.hide()
	_pov_desk_group.position = Vector2.ZERO
	_pov_desk_group.scale = Vector2.ONE
	_pov_desk_group.modulate = Color.WHITE
	_pov_desk_bg.position = Vector2(-64.0, -36.0)
	_pov_desk_bg.modulate = Color.WHITE
	_pov_static_milk_cup.show()
	_pov_static_milk_cup.position = Vector2(870.0, 370.0)
	_pov_static_milk_cup.scale = Vector2.ONE
	_pov_static_milk_cup.modulate = Color.WHITE
	_pov_hand_rect.hide()
	_pov_hand_rect.position = Vector2(760.0, 360.0)
	_pov_hand_rect.scale = Vector2.ONE
	_pov_hand_rect.modulate = Color.WHITE
	if _pov_hand_atlas != null:
		_pov_hand_atlas.region = Rect2(0.0, 0.0, 960.0, 720.0)

	_blur_overlay.hide()
	_blur_overlay.modulate = Color.WHITE
	if _blur_material != null:
		_blur_material.set_shader_parameter("blur_amount", 0.0)
		_blur_material.set_shader_parameter("dim_amount", 0.0)
	_eyelid_overlay.hide()
	_eyelid_overlay.modulate = Color.WHITE
	_eyelid_overlay.color = Color("0e0b09")
	if _eyelid_material != null:
		_eyelid_material.set_shader_parameter("openness", 1.0)

	if _cup_handoff_tween != null:
		_cup_handoff_tween.kill()
		_cup_handoff_tween = null
	_cup_handoff_card.hide()
	_cup_handoff_card.position = Vector2(640.0, 712.0)
	_cup_handoff_card.modulate = Color.WHITE

	_quest_banner_root.hide()
	_quest_banner_root.position = Vector2(360.0, 168.0)
	_quest_banner_root.scale = Vector2.ONE
	_quest_banner_root.modulate = Color.WHITE

	_set_subtitle("", 0.0)


func _apply_act1(t: float) -> void:
	_ensure_world_pre_walk_state()
	_warm_black_base.show()
	_warm_black_base.modulate.a = 1.0
	_pov_window_group.show()
	_pov_window_group.modulate.a = 1.0
	_hum_notes_layer.hide()
	_warm_sepia_wash.color.a = 0.0
	_flashback_group.hide()
	_pov_desk_group.hide()
	_quest_banner_root.hide()
	_cup_handoff_card.hide()

	# 1.35x seated breathing parallax without ever exposing outer borders of 2048x1152
	var sway_x: float = sin(t * 0.55) * 14.0
	var sway_y: float = cos(t * 0.42) * 8.0
	_pov_window_bg.position = Vector2(POV_WINDOW_ORIGIN.x + sway_x, POV_WINDOW_ORIGIN.y + sway_y)
	_pov_window_fg.position = _window_fg_position_at(t)

	# SHOT_03 subtle push 1.00 -> 1.08 & red-tailed shrike takeoff at 10.1s
	if t < 8.0:
		_pov_window_group.scale = Vector2.ONE
	else:
		var push_u: float = smoothstep(0.0, 1.0, _frac(t, 8.0, ACT1_END_SEC))
		_pov_window_group.scale = Vector2.ONE * lerpf(1.0, 1.08, push_u)

	if _window_shrike != null and _window_shrike.sprite_frames != null:
		if t < 10.1:
			_window_shrike.show()
			_window_shrike.flip_h = false
			_window_shrike.animation = "land_perch"
			_window_shrike.frame = 5
			_window_shrike.position = _window_shrike_perch_position_at_fg(_pov_window_fg.position)
		else:
			var fly_u: float = _frac(t, 10.1, ACT1_END_SEC)
			var takeoff_origin: Vector2 = _window_shrike_perch_position_at_fg(_window_fg_position_at(10.1))
			_window_shrike.show()
			_window_shrike.flip_h = _window_shrike_fly_target.x > takeoff_origin.x
			_window_shrike.animation = "fly_loop"
			_window_shrike.frame = posmod(int((t - 10.1) * 11.0), 6)
			_window_shrike.position = takeoff_origin.lerp(_window_shrike_fly_target, fly_u) + Vector2(0.0, -28.0 * sin(PI * fly_u))

	# SHOT_01 double drowsy blink + blur dissipation
	if t < 3.5:
		var openness: float = 0.0
		if t >= 0.8 and t < 1.6:
			openness = lerpf(0.0, 0.36, smoothstep(0.0, 1.0, _frac(t, 0.8, 1.6)))
		elif t >= 1.6 and t < 2.1:
			openness = lerpf(0.36, 0.14, smoothstep(0.0, 1.0, _frac(t, 1.6, 2.1)))
		elif t >= 2.1:
			openness = lerpf(0.14, 1.0, smoothstep(0.0, 1.0, _frac(t, 2.1, 3.5)))
		_eyelid_overlay.show()
		if _eyelid_material != null:
			_eyelid_material.set_shader_parameter("openness", openness)
		else:
			_eyelid_overlay.color.a = 1.0 - openness
		_blur_overlay.show()
		if _blur_material != null:
			var clear_u: float = smoothstep(0.0, 1.0, _frac(t, 0.8, 3.5))
			_blur_material.set_shader_parameter("blur_amount", lerpf(3.2, 0.0, clear_u))
			_blur_material.set_shader_parameter("dim_amount", lerpf(0.45, 0.0, clear_u))
		else:
			_blur_overlay.hide()
	else:
		_eyelid_overlay.hide()
		_blur_overlay.hide()

	if t >= 3.7 and t < 7.9:
		_set_subtitle(_sub("shot_02", "……天亮了。头还有点沉……外头太阳已经晒到窗台上了。"), _caption_alpha(t, 3.7, 7.9))
	else:
		_set_subtitle("", 0.0)


func _apply_act2(t: float) -> void:
	_ensure_world_pre_walk_state()
	_eyelid_overlay.hide()
	_blur_overlay.hide()
	_quest_banner_root.hide()
	_cup_handoff_card.hide()
	_warm_black_base.show()
	_warm_black_base.modulate.a = 1.0

	if t < 15.5:
		# SHOT_04: Humming melody by the window + floating ink music notes
		_pov_window_group.show()
		_pov_window_group.modulate.a = 1.0
		_pov_window_group.scale = Vector2.ONE * 1.08
		if _window_shrike != null:
			_window_shrike.hide()
		_hum_notes_layer.show()
		var note_u: float = _frac(t, 11.5, 15.5)
		_hum_notes_layer.position = Vector2(680.0 + note_u * 26.0, 536.0 - note_u * 32.0)
		_hum_notes_layer.modulate.a = _caption_alpha(t, 11.6, 15.3)
		_warm_sepia_wash.color.a = smoothstep(0.0, 1.0, _frac(t, 14.5, 15.5)) * 0.72
		_flashback_group.hide()
		_pov_desk_group.hide()
		if t < 13.5:
			_set_subtitle(_sub("shot_04_line1", "嗯～嗯嗯～♪  风吹过铁道口的老槐树梢——"), _caption_alpha(t, 11.6, 13.45))
		else:
			_set_subtitle(_sub("shot_04_line2", "把整个夏天的歌，都装进小匣子里摇啊摇……♪"), _caption_alpha(t, 13.5, 15.35))
	elif t < 19.5:
		# SHOT_05: Yesterday outside secondhand shop display window (formal art)
		_pov_window_group.hide()
		_pov_desk_group.hide()
		_flashback_group.show()
		_flashback_group.modulate.a = 1.0
		_fb_shop_layer.show()
		_fb_pricetag_layer.hide()
		_fb_pocket_layer.hide()
		_fb_vignette_layer.show()
		var u5: float = smoothstep(0.0, 1.0, _frac(t, 15.5, 19.5))
		_fb_shop_layer.position = Vector2(160.0, 90.0)
		_fb_shop_layer.scale = Vector2.ONE * lerpf(1.0, 1.045, u5)
		_set_subtitle(_sub("shot_05", "就是昨天放学路过铁道口那家二手商店时，橱窗里放的这首歌……"), _caption_alpha(t, 15.7, 19.3))
	elif t < 24.0:
		# SHOT_06: Cassette player & 50.00 Yuan price tag close-up pan
		_pov_window_group.hide()
		_pov_desk_group.hide()
		_flashback_group.show()
		_flashback_group.modulate.a = 1.0
		_fb_shop_layer.hide()
		_fb_pricetag_layer.show()
		_fb_pocket_layer.hide()
		_fb_vignette_layer.show()
		var u6: float = smoothstep(0.0, 1.0, _frac(t, 19.5, 24.0))
		_fb_pricetag_layer.scale = Vector2.ONE * 1.04
		_fb_pricetag_layer.position = Vector2(160.0 + lerpf(35.0, -35.0, u6), 90.0)
		if t < 21.8:
			_set_subtitle(_sub("shot_06_a", "九成新的银色磁带机，买机器还送里面那盘好听的磁带！"), _caption_alpha(t, 19.65, 21.75))
		else:
			_set_subtitle(_sub("shot_06_b", "可是牌子上写着……要整整五十块钱。"), _caption_alpha(t, 21.8, 23.85))
	elif t < 27.5:
		# SHOT_07: Empty shorts pockets & clutched pink mimeographed flyer
		_pov_window_group.hide()
		_pov_desk_group.hide()
		_flashback_group.show()
		_flashback_group.modulate.a = 1.0
		_fb_shop_layer.hide()
		_fb_pricetag_layer.hide()
		_fb_pocket_layer.show()
		_fb_vignette_layer.show()
		var u7: float = smoothstep(0.0, 1.0, _frac(t, 24.0, 27.5))
		_fb_pocket_layer.position = Vector2(160.0, 90.0)
		_fb_pocket_layer.scale = Vector2.ONE * lerpf(1.03, 1.0, u7)
		_set_subtitle(_sub("shot_07", "我把两边裤兜都翻遍了，连一块钱都凑不齐……老板说就这一台，卖完就没了。"), _caption_alpha(t, 24.2, 27.3))
	else:
		# SHOT_08: Graphic match cross-dissolve from clutched flyer to morning desk flyer
		var u8: float = smoothstep(0.0, 1.0, _frac(t, 27.5, ACT2_END_SEC))
		_pov_window_group.hide()
		_flashback_group.show()
		_fb_shop_layer.hide()
		_fb_pricetag_layer.hide()
		_fb_pocket_layer.show()
		_fb_pocket_layer.scale = Vector2.ONE
		_fb_vignette_layer.show()
		_flashback_group.modulate.a = 1.0 - u8

		_pov_desk_group.show()
		_pov_desk_group.modulate.a = u8
		_pov_static_milk_cup.show()
		_pov_hand_rect.hide()
		_set_subtitle("", 0.0)


func _apply_act3(t: float) -> void:
	_eyelid_overlay.hide()
	_blur_overlay.hide()
	_pov_window_group.hide()
	_flashback_group.hide()
	_quest_banner_root.hide()
	_cup_handoff_card.hide()

	var world: WorldSceneBase = _get_world()
	var hud: Control = _get_main_hud()
	if hud != null:
		hud.modulate.a = 0.0

	if t < ACT3_MATCH_CUT_SEC:
		_ensure_world_pre_walk_state()
		_pov_desk_group.show()
		if t < 32.0:
			# SHOT_09: Morning desk & overnight unwashed milk cup
			_warm_black_base.show()
			_warm_black_base.modulate.a = 1.0
			_pov_desk_group.modulate.a = 1.0
			_pov_static_milk_cup.show()
			_pov_hand_rect.hide()
			_set_subtitle(_sub("shot_09", "糟了，昨晚喝完的牛奶杯又忘端出去洗了……正好，端杯子出去找爸妈商量买磁带的事！"), _caption_alpha(t, 29.15, 31.85))
		else:
			# SHOT_10: 4-frame child right hand reaches in, grips cup at t>=33.0s (Frame 2), lifts & match-cuts
			_set_subtitle("", 0.0)
			_pov_hand_rect.show()
			var frame_idx: int = 0
			if t >= 33.6:
				frame_idx = 3
			elif t >= 33.0:
				frame_idx = 2
			elif t >= 32.5:
				frame_idx = 1
			if _pov_hand_atlas != null:
				_pov_hand_atlas.region = Rect2(float(frame_idx * 960), 0.0, 960.0, 720.0)
			# Hide underlying static milk cup prop once hand grasps it on Frame 2 (t >= 33.0s)
			_pov_static_milk_cup.visible = frame_idx < 2
			var lift_u: float = smoothstep(0.0, 1.0, _frac(t, 33.5, 34.45)) if frame_idx >= 2 else 0.0
			_pov_hand_rect.position = Vector2(760.0 - lift_u * 24.0, 360.0 - lift_u * 56.0)
			var cut_fade: float = 1.0 - smoothstep(0.0, 1.0, _frac(t, 34.3, ACT3_MATCH_CUT_SEC))
			_pov_desk_group.modulate.a = cut_fade
			_warm_black_base.show()
			_warm_black_base.modulate.a = cut_fade
	else:
		# SHOT_11: 2D ZhiyongHome cross-section Match Cut — carry unwashed cup from bed (2380,1098) to table (1880,1098)
		_warm_black_base.hide()
		_pov_desk_group.hide()
		_set_subtitle("", 0.0)
		if world == null:
			return
		world.closeup_active = true
		_place_parent_npc(world, "heyigang", _father_cutscene_pos, "right")
		_set_npc_cutscene_action(world, "heyigang", "idle", "right", 0.0)
		_place_parent_npc(world, "zhengxiuxiu", _mother_cutscene_pos, "left")
		if world.player != null:
			world.player.set_opening_carry_cup_mode(true)
			if t < 35.3:
				world.player.position = world.clamp_character_to_ground(_bed_start_pos)
				world.player.set_opening_bed_wakeup_progress((t - ACT3_MATCH_CUT_SEC) / 0.8, true)
			elif t < 39.3:
				var walk_u: float = clampf((t - 35.3) / 4.0, 0.0, 1.0)
				world.player.position = world.clamp_character_to_ground(_bed_start_pos.lerp(_talk_stop_pos, walk_u))
				world.player.set_opening_walk_state(true, true, t - 35.3)
			else:
				world.player.position = world.clamp_character_to_ground(_talk_stop_pos)
				world.player.set_opening_walk_state(false, false, 0.0)
			world.player.z_index = roundi(world.player.get_foot_y())

		var cam_u: float = smoothstep(0.0, 1.0, _frac(t, ACT3_MATCH_CUT_SEC, ACT3_END_SEC))
		var zoom_val: float = lerpf(_cam_start_zoom, _cam_talk_zoom, cam_u)
		var cam_pos: Vector2 = _cam_start_pos.lerp(_cam_talk_pos, cam_u)
		_apply_world_camera(world, cam_pos, zoom_val)


func _enter_act4_dialogue() -> void:
	_warm_black_base.hide()
	_pov_window_group.hide()
	_flashback_group.hide()
	_pov_desk_group.hide()
	_eyelid_overlay.hide()
	_blur_overlay.hide()
	_quest_banner_root.hide()
	_set_subtitle("", 0.0)

	var world: WorldSceneBase = _get_world()
	var hud: Control = _get_main_hud()
	if hud != null:
		hud.modulate.a = 0.0
	if world != null:
		world.closeup_active = true
		_place_parent_npc(world, "heyigang", _father_cutscene_pos, "right")
		_set_npc_cutscene_action(world, "heyigang", "idle", "right", -1.0)
		_place_parent_npc(world, "zhengxiuxiu", _mother_cutscene_pos, "left")
		if world.player != null:
			world.player.position = world.clamp_character_to_ground(_talk_stop_pos)
			world.player.z_index = roundi(world.player.get_foot_y())
			world.player.set_opening_carry_cup_mode(false)
			if world.player.sprite != null:
				world.player.sprite.flip_h = false
		_apply_world_camera(world, _cam_talk_pos, _cam_talk_zoom)

	if _waiting_for_dialogue and dialogue_turn_index >= 0:
		return

	_waiting_for_dialogue = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_show_cup_handoff_toast()
	_dialogue_turns = _load_opening_dialogue_turns()
	_present_dialogue_turn(0)


func _show_cup_handoff_toast() -> void:
	if _cup_handoff_tween != null:
		_cup_handoff_tween.kill()
	_cup_handoff_card.show()
	_cup_handoff_card.modulate.a = 1.0
	_cup_handoff_tween = create_tween().bind_node(_cup_handoff_card)
	_cup_handoff_tween.tween_interval(1.25)
	_cup_handoff_tween.tween_property(_cup_handoff_card, "modulate:a", 0.0, 0.35)
	_cup_handoff_tween.tween_callback(_cup_handoff_card.hide)


func _load_opening_dialogue_turns() -> Array[Dictionary]:
	var raw_turns: Variant = GameConfig.demo_dialogues.get("opening_cutscene", [])
	var parsed: Array[Dictionary] = []
	if raw_turns is Array and not (raw_turns as Array).is_empty():
		for entry: Variant in (raw_turns as Array):
			if entry is Dictionary:
				parsed.append((entry as Dictionary).duplicate(true))
	if parsed.is_empty():
		for fallback_turn: Dictionary in DEFAULT_DIALOGUE_TURNS:
			parsed.append(fallback_turn.duplicate(true))
	return parsed


func _present_dialogue_turn(turn_idx: int) -> void:
	if _finished:
		return
	if turn_idx >= _dialogue_turns.size():
		_start_act5_quest_handoff()
		return
	dialogue_turn_index = turn_idx
	current_shot_id = "SHOT_12" if turn_idx < 2 else "SHOT_13"
	opening_shot_changed.emit(current_shot_id)

	var turn_data: Dictionary = _dialogue_turns[turn_idx]
	var speaker_id: String = String(turn_data.get("speaker_id", turn_data.get("npc_id", "zhengxiuxiu")))
	var world: WorldSceneBase = _get_world()
	if world != null:
		var target_cam_x: float = float(turn_data.get("camera_x", _cam_father_x if turn_idx >= 2 else _cam_talk_pos.x))
		if world.player != null and world.player.sprite != null:
			world.player.sprite.flip_h = (speaker_id == "heyigang")
		var target_pos: Vector2 = Vector2(target_cam_x, _cam_talk_pos.y)
		_apply_world_camera(world, target_pos, _cam_talk_zoom, turn_idx < 2 or DisplayServer.get_name() == "headless")

	opening_dialogue_started.emit(turn_idx, speaker_id)
	UIManager.show_opening_dialogue_turn(turn_data, turn_idx)


func on_opening_dialogue_turn_confirmed(turn_idx: int) -> void:
	if _finished or not _waiting_for_dialogue:
		return
	if turn_idx + 1 < _dialogue_turns.size():
		_present_dialogue_turn(turn_idx + 1)
	else:
		_start_act5_quest_handoff()


func advance_opening_dialogue() -> void:
	if not UIManager.overlay_stack.is_empty():
		var top: Control = UIManager.overlay_stack.back()
		if top != self and top.has_method("advance_or_confirm"):
			top.call("advance_or_confirm")


func restart_opening_dialogue_for_test() -> void:
	_close_child_dialogue_if_open()
	_act4_completed = false
	_waiting_for_dialogue = false
	dialogue_turn_index = -1
	set_timeline_time(ACT3_END_SEC)


func _start_act5_quest_handoff() -> void:
	_act4_completed = true
	_waiting_for_dialogue = false
	dialogue_turn_index = -1
	mouse_filter = Control.MOUSE_FILTER_STOP
	_cup_handoff_card.hide()
	set_process(true)
	set_timeline_time(ACT5_START_SEC)


func _apply_act5(t: float) -> void:
	_warm_black_base.hide()
	_pov_window_group.hide()
	_flashback_group.hide()
	_pov_desk_group.hide()
	_eyelid_overlay.hide()
	_blur_overlay.hide()
	_cup_handoff_card.hide()
	_set_subtitle("", 0.0)

	var world: WorldSceneBase = _get_world()
	var hud: Control = _get_main_hud()

	var cam_u: float = smoothstep(0.0, 1.0, _frac(t, ACT5_START_SEC, ACT5_START_SEC + 0.85))
	var walk_start: float = float(_settings.get("father_walk_start_sec", ACT5_START_SEC))
	var walk_duration: float = maxf(0.1, float(_settings.get("father_walk_duration_sec", 3.0)))
	var dad_u: float = clampf((t - walk_start) / walk_duration, 0.0, 1.0)
	var dad_walking: bool = t >= walk_start and dad_u < 1.0
	var dad_anim: String = "walk" if dad_walking else "idle"
	var dad_anim_time: float = maxf(0.0, t - walk_start) if dad_walking else maxf(0.0, t - (walk_start + walk_duration))
	var mom_u: float = smoothstep(0.0, 1.0, _frac(t, ACT5_START_SEC, ACT5_START_SEC + 1.1))

	if world != null:
		world.closeup_active = true
		if world.player != null:
			world.player.position = world.clamp_character_to_ground(_talk_stop_pos)
			world.player.z_index = roundi(world.player.get_foot_y())
			world.player.set_opening_carry_cup_mode(false)
		_place_parent_npc(world, "heyigang", _father_cutscene_pos.lerp(_father_home_pos, dad_u), "left")
		_set_npc_cutscene_action(world, "heyigang", dad_anim, "left", dad_anim_time)
		_place_parent_npc(world, "zhengxiuxiu", _mother_cutscene_pos.lerp(_mother_home_pos, mom_u), "left")
		var start_cam: Vector2 = Vector2(_cam_father_x, _cam_talk_pos.y)
		var cur_zoom: float = lerpf(_cam_talk_zoom, _cam_gameplay_zoom, cam_u)
		var cur_pos: Vector2 = start_cam.lerp(_cam_gameplay_pos, cam_u)
		_apply_world_camera(world, cur_pos, cur_zoom)

	if hud != null:
		hud.modulate.a = smoothstep(0.0, 1.0, _frac(t, ACT5_START_SEC, ACT5_START_SEC + 0.9))
		if not _hud_pulsed_in_act5 and t >= ACT5_START_SEC + 0.25:
			_hud_pulsed_in_act5 = true
			if hud.has_method("_pulse_money_marker"):
				hud.call("_pulse_money_marker")
			var badge: Control = hud.get_node_or_null("DiaryBadge") as Control
			if badge != null:
				badge.show()

	if t < 59.0:
		# SHOT_14: Main Quest Banner presentation
		_quest_banner_root.show()
		var in_u: float = smoothstep(0.0, 1.0, _frac(t, ACT5_START_SEC + 0.1, ACT5_START_SEC + 0.45))
		var out_u: float = 1.0 - smoothstep(0.0, 1.0, _frac(t, 58.45, 59.0))
		_quest_banner_root.modulate.a = minf(in_u, out_u)
		_quest_banner_root.position = Vector2(360.0, lerpf(146.0, 168.0, in_u))
	else:
		# SHOT_15: Location stamp reveal before seamless gameplay control handoff
		_quest_banner_root.hide()
		if not _stamp_shown_in_act5 and UIManager.main != null and UIManager.main.has_method("show_location_stamp_now"):
			_stamp_shown_in_act5 = true
			UIManager.main.call("show_location_stamp_now", "S2")


func skip_to_handoff() -> void:
	finish_and_handoff()


func finish_and_handoff() -> void:
	if _finished:
		return
	_finished = true
	_waiting_for_dialogue = false
	set_process(false)
	_close_child_dialogue_if_open()

	var world: WorldSceneBase = _get_world()
	if world != null:
		if world.player != null:
			world.player.set_opening_carry_cup_mode(false)
			world.player.position = world.clamp_character_to_ground(_talk_stop_pos)
			world.player.z_index = roundi(world.player.get_foot_y())
			if world.player.sprite != null:
				world.player.sprite.flip_h = false
		_place_parent_npc(world, "heyigang", _father_home_pos, "left")
		_place_parent_npc(world, "zhengxiuxiu", _mother_home_pos, "left")
		_clear_npc_cutscene_action(world, "heyigang")
		_clear_npc_cutscene_action(world, "zhengxiuxiu")
		world.closeup_active = false
		if world.visual_rig != null and world.visual_rig.has_method("set_closeup"):
			world.visual_rig.call("set_closeup", false)
		if world.camera != null:
			world.camera.zoom = Vector2(_cam_gameplay_zoom, _cam_gameplay_zoom)
			world.camera.position = _cam_gameplay_pos
			world.camera.reset_smoothing()
			if world.visual_rig != null and world.visual_rig.has_method("update_frame"):
				world.visual_rig.call("update_frame", world.camera)

	var hud: Control = _get_main_hud()
	if hud != null:
		hud.modulate.a = 1.0
		var badge: Control = hud.get_node_or_null("DiaryBadge") as Control
		if badge != null:
			badge.show()

	NpcManager.mark_npc_met("heyigang")
	NpcManager.mark_npc_met("zhengxiuxiu")

	var target_scene: String = String(_settings.get("initial_scene_id", "S2"))
	LoopSaveManager.set_flag("opening_cutscene_played", true)
	LoopSaveManager.set_flag("pending_opening_cutscene", false)
	LoopSaveManager.set_flag("current_scene", target_scene)
	LoopSaveManager.save_game()

	if not _stamp_shown_in_act5 and UIManager.main != null and UIManager.main.has_method("show_location_stamp_now"):
		_stamp_shown_in_act5 = true
		UIManager.main.call("show_location_stamp_now", target_scene)

	opening_phase = OpeningPhase.FINISHED
	phase_name = "FINISHED"
	opening_phase_changed.emit(opening_phase, phase_name)
	opening_finished.emit()

	if self in UIManager.overlay_stack:
		while not UIManager.overlay_stack.is_empty():
			var top: Control = UIManager.overlay_stack.back()
			UIManager.close_top()
			if top == self:
				break
	elif is_inside_tree():
		queue_free()


func _close_child_dialogue_if_open() -> void:
	while not UIManager.overlay_stack.is_empty() and UIManager.overlay_stack.back() != self:
		UIManager.close_top()


func _ensure_world_pre_walk_state() -> void:
	var world: WorldSceneBase = _get_world()
	var hud: Control = _get_main_hud()
	if hud != null:
		hud.modulate.a = 0.0
	if world == null:
		return
	world.closeup_active = true
	if world.player != null:
		world.player.position = world.clamp_character_to_ground(_bed_start_pos)
		world.player.z_index = roundi(world.player.get_foot_y())
		if not world.player.is_carrying_opening_cup:
			world.player.set_opening_carry_cup_mode(true)
		world.player.set_opening_walk_state(false, true, 0.0)
	_place_parent_npc(world, "heyigang", _father_cutscene_pos, "right")
	_set_npc_cutscene_action(world, "heyigang", "idle", "right", 0.0)
	_place_parent_npc(world, "zhengxiuxiu", _mother_cutscene_pos, "left")
	_apply_world_camera(world, _cam_start_pos, _cam_start_zoom)


func _find_npc_anchor(world: WorldSceneBase, target_npc_id: String) -> NpcAnchor:
	if world == null or not world.has_node("NpcAnchors"):
		return null
	for child: Node in world.get_node("NpcAnchors").get_children():
		var anc: NpcAnchor = child as NpcAnchor
		if anc != null and anc.npc_id == target_npc_id:
			return anc
	return null


func _set_npc_cutscene_action(world: WorldSceneBase, target_npc_id: String, anim_name: String, facing: String, anim_time: float = -1.0, lock_facing: bool = true) -> void:
	var found: NpcAnchor = _find_npc_anchor(world, target_npc_id)
	if found != null:
		found.set_cutscene_action(anim_name, facing, anim_time, lock_facing)


func _clear_npc_cutscene_action(world: WorldSceneBase, target_npc_id: String) -> void:
	var found: NpcAnchor = _find_npc_anchor(world, target_npc_id)
	if found != null:
		found.clear_cutscene_action()


func _place_parent_npc(world: WorldSceneBase, target_npc_id: String, pos: Vector2, facing: String) -> void:
	if world == null or not world.has_node("NpcAnchors"):
		return
	var anchors_root: Node = world.get_node("NpcAnchors")
	var found: NpcAnchor = _find_npc_anchor(world, target_npc_id)
	if found == null:
		found = WorldSceneBase.NPC_SCENE.instantiate() as NpcAnchor
		found.npc_id = target_npc_id
		found.title = String(NpcManager.npcs_by_id.get(target_npc_id, {}).get("name", target_npc_id))
		found.payload = {"kind": "visit", "npc_id": target_npc_id, "title": found.title}
		found.z_as_relative = false
		anchors_root.add_child(found)
	found.position = pos
	found.default_facing = facing
	found.z_index = roundi(found.get_foot_y())
	if found.avatar != null:
		found.avatar.flip_h = (facing != found.base_facing)
	if found.uses_action_sheet:
		found.animated_avatar.flip_h = (facing != found.action_base_facing)


func _apply_world_camera(world: WorldSceneBase, desired_pos: Vector2, zoom_scalar: float, snap_immediately: bool = true) -> void:
	if world == null or world.camera == null:
		return
	var z: float = maxf(0.5, zoom_scalar)
	var half_w: float = minf(1512.0, 960.0 / z)
	var half_h: float = minf(648.0, 540.0 / z)
	var clamped_pos: Vector2 = Vector2(
		clampf(desired_pos.x, half_w, 3024.0 - half_w),
		clampf(desired_pos.y, half_h, 1296.0 - half_h)
	)
	world.camera.zoom = Vector2(z, z)
	world.camera.position = clamped_pos
	if snap_immediately:
		world.camera.reset_smoothing()
	if world.visual_rig != null and world.visual_rig.has_method("update_frame"):
		world.visual_rig.call("update_frame", world.camera)


func _resolve_phase(t: float) -> int:
	if t < ACT1_END_SEC:
		return OpeningPhase.ACT1_WAKE_WINDOW
	if t < ACT2_END_SEC:
		return OpeningPhase.ACT2_HUM_FLASHBACK
	if t < ACT3_END_SEC:
		return OpeningPhase.ACT3_CUP_MATCH_CUT
	if t < ACT5_START_SEC and not _act4_completed:
		return OpeningPhase.ACT4_PARENTS_DIALOGUE
	return OpeningPhase.ACT5_QUEST_HANDOFF


func _resolve_shot_id(t: float) -> String:
	if t < 3.5:
		return "SHOT_01"
	if t < 8.0:
		return "SHOT_02"
	if t < 11.5:
		return "SHOT_03"
	if t < 15.5:
		return "SHOT_04"
	if t < 19.5:
		return "SHOT_05"
	if t < 24.0:
		return "SHOT_06"
	if t < 27.5:
		return "SHOT_07"
	if t < 29.0:
		return "SHOT_08"
	if t < 32.0:
		return "SHOT_09"
	if t < 34.5:
		return "SHOT_10"
	if t < 39.5:
		return "SHOT_11"
	if t < 55.5 and not _act4_completed:
		return "SHOT_13" if dialogue_turn_index >= 2 else "SHOT_12"
	if t < 59.0:
		return "SHOT_14"
	return "SHOT_15"


func _sub(key: String, fallback: String) -> String:
	var subs: Dictionary = _settings.get("subtitles", {})
	var val: String = String(subs.get(key, "")).strip_edges()
	return val if not val.is_empty() else fallback


func _set_subtitle(text: String, alpha: float) -> void:
	if text.is_empty() or alpha <= 0.01 or not GameConfig.is_demo_dialogue_enabled():
		_subtitle_label.text = ""
		_subtitle_label.modulate.a = 0.0
		_subtitle_backdrop.modulate.a = 0.0
		_subtitle_label.hide()
		_subtitle_backdrop.hide()
		return
	_subtitle_label.text = text
	_subtitle_label.modulate.a = alpha
	_subtitle_backdrop.modulate.a = alpha
	_subtitle_label.show()
	_subtitle_backdrop.show()


func _caption_alpha(t: float, t_start: float, t_end: float) -> float:
	var fade_in: float = smoothstep(0.0, 1.0, _frac(t, t_start, t_start + 0.35))
	var fade_out: float = 1.0 - smoothstep(0.0, 1.0, _frac(t, t_end - 0.35, t_end))
	return clampf(minf(fade_in, fade_out), 0.0, 1.0)


func _get_world() -> WorldSceneBase:
	if UIManager.main == null:
		return null
	return UIManager.main.get("current_world") as WorldSceneBase


func _get_main_hud() -> Control:
	if UIManager.main == null:
		return null
	return UIManager.main.get_node_or_null("UILayer/MainHUD") as Control


func _exists(path: String) -> bool:
	return not path.is_empty() and ResourceLoader.exists(path)


func _frac(t: float, start: float, finish: float) -> float:
	return clampf((t - start) / maxf(0.0001, finish - start), 0.0, 1.0)


func _cfg_vec(key: String, fallback: Vector2) -> Vector2:
	return _arr_vec(_settings.get(key, []), fallback)


func _arr_vec(values: Variant, fallback: Vector2) -> Vector2:
	if values is Array and (values as Array).size() >= 2:
		var arr: Array = values as Array
		return Vector2(float(arr[0]), float(arr[1]))
	return fallback


func _make_control(parent: Node, node_name: String, bounds: Rect2) -> Control:
	var node: Control = Control.new()
	node.name = node_name
	node.position = bounds.position
	node.size = bounds.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


func _make_color_rect(parent: Node, node_name: String, bounds: Rect2, color: Color) -> ColorRect:
	var node: ColorRect = ColorRect.new()
	node.name = node_name
	node.position = bounds.position
	node.size = bounds.size
	node.color = color
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node
