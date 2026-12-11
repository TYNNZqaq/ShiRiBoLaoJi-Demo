class_name OpeningFallbackArt
extends Control
## High-craft engine-native composite fallback layers for opening cutscene slots
## whose Seedream PNGs are pending production. Strictly preserves the 1990s
## semi-impasto & mystery evidence notebook aesthetic with zero placeholder blocks.

const TEX_CASSETTE_PLAYER: String = "res://assets/ui/items_formal/item_cassette_player.png"
const TEX_CASSETTE_FLYER: String = "res://assets/ui/items_formal/item_cassette_flyer.png"
const TEX_CANDY: String = "res://assets/ui/items_formal/item_candy.png"
const TEX_LIGHTRAIL_DAY: String = "res://assets/scenes/lightrail_day.png"
const TEX_BANNER_KRAFT: String = "res://assets/ui/retro_pack/banner_clue_prompt.png"
const TEX_PAPER_STRIP: String = "res://assets/ui/atlas_slices/ui5/btn_paper_choice_strip.png"
const TEX_BRASS_PIN: String = "res://assets/ui/atlas_slices/ui5/pin_brass_red_tack.png"
const TEX_MILK_CUP_POV: String = "res://assets/ui/opening_cutscene/pov/op_pov_unwashed_milk_cup_prop.png"
const FONT_MAIN_PATH: String = "res://assets/fonts/LXGWWenKai-Regular.ttf"
const FONT_SERIF_PATH: String = "res://assets/fonts/SourceHanSerifSC-Medium.otf"

var kind: String = "hum_notes"
var _built_kind: String = ""


static func create(p_kind: String, rect: Rect2 = Rect2()) -> Control:
	var node: OpeningFallbackArt = OpeningFallbackArt.new()
	var canonical: String = _normalize_kind(p_kind)
	node.kind = canonical
	node.name = "OpeningFallback_" + canonical
	var resolved_size: Vector2 = rect.size
	if resolved_size.x <= 0.0 or resolved_size.y <= 0.0:
		resolved_size = _default_size_for_kind(canonical)
	node.position = rect.position
	node.size = resolved_size
	node.custom_minimum_size = resolved_size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.clip_contents = canonical in ["fb_pricetag_closeup", "fb_empty_pocket"]
	node._rebuild_layers()
	return node


static func _normalize_kind(raw_kind: String) -> String:
	match raw_kind.strip_edges():
		"fb_pricetag", "fb_pricetag_closeup", "pricetag_closeup":
			return "fb_pricetag_closeup"
		"fb_empty_pocket", "empty_pocket":
			return "fb_empty_pocket"
		"fb_vignette_frame", "memory_vignette_frame", "vignette_frame":
			return "memory_vignette_frame"
		"ui_hum_notes", "hum_notes", "music_hum_notes":
			return "hum_notes"
		"ui_quest_banner", "quest_banner", "main_quest_banner":
			return "quest_banner"
		"ui_milk_cup_unwashed", "milk_cup_unwashed":
			return "milk_cup_unwashed"
		_:
			return raw_kind.strip_edges()


static func _default_size_for_kind(canonical_kind: String) -> Vector2:
	match canonical_kind:
		"fb_pricetag_closeup", "fb_empty_pocket":
			return Vector2(1600.0, 900.0)
		"memory_vignette_frame":
			return Vector2(1920.0, 1080.0)
		"hum_notes":
			return Vector2(512.0, 256.0)
		"quest_banner":
			return Vector2(1200.0, 160.0)
		"milk_cup_unwashed":
			return Vector2(512.0, 512.0)
		_:
			return Vector2(512.0, 256.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	kind = _normalize_kind(kind)
	if size.x <= 0.0 or size.y <= 0.0:
		size = _default_size_for_kind(kind)
	clip_contents = kind in ["fb_pricetag_closeup", "fb_empty_pocket"]
	if _built_kind != kind:
		_rebuild_layers()
	if not resized.is_connected(_on_resized):
		resized.connect(_on_resized)
	queue_redraw()


func _on_resized() -> void:
	_rebuild_layers()
	queue_redraw()


func _rebuild_layers() -> void:
	_built_kind = kind
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	if size.x <= 1.0 or size.y <= 1.0:
		return
	match kind:
		"fb_pricetag_closeup":
			_build_pricetag_closeup_children()
		"fb_empty_pocket":
			_build_empty_pocket_children()
		"quest_banner":
			_build_quest_banner_children()
		"milk_cup_unwashed":
			_build_milk_cup_icon_children()


func _build_pricetag_closeup_children() -> void:
	var w: float = size.x
	var h: float = size.y
	# Mimeographed pink cassette flyer tucked beneath the Walkman on the velvet shelf
	var flyer_tex: Texture2D = _load_tex(TEX_CASSETTE_FLYER)
	if flyer_tex != null:
		var flyer: TextureRect = _make_tex_rect(flyer_tex, Rect2(w * 0.055, h * 0.30, w * 0.27, h * 0.48), "FlyerProp")
		flyer.rotation_degrees = -10.5
		flyer.pivot_offset = flyer.size * 0.5
		flyer.modulate = Color(0.95, 0.89, 0.82, 0.94)
		add_child(flyer)
	# Hero formal silver-gray cassette player on left-center display riser
	var player_tex: Texture2D = _load_tex(TEX_CASSETTE_PLAYER)
	if player_tex != null:
		var shadow: TextureRect = _make_tex_rect(player_tex, Rect2(w * 0.135, h * 0.145, w * 0.40, h * 0.70), "PlayerShadow")
		shadow.modulate = Color(0.05, 0.03, 0.02, 0.46)
		add_child(shadow)
		var player_rect: TextureRect = _make_tex_rect(player_tex, Rect2(w * 0.12, h * 0.125, w * 0.40, h * 0.70), "CassettePlayerHero")
		player_rect.modulate = Color(1.0, 0.97, 0.91, 1.0)
		add_child(player_rect)
	# Right-side folded cardboard price card text + storefront glass reflection overlay
	var card_overlay: _OverlayPainter = _OverlayPainter.new()
	card_overlay.name = "PricetagCardAndGlare"
	card_overlay.mode = "pricetag_fg"
	card_overlay.position = Vector2.ZERO
	card_overlay.size = size
	card_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card_overlay)

	var main_font: Font = _resolve_font(false)
	var serif_font: Font = _resolve_font(true)
	var scale_ratio: float = minf(w / 1600.0, h / 900.0)

	var shop_header: Label = _make_styled_label(
		"轻轨道口旧货音像 · 特惠价签",
		Rect2(w * 0.565, h * 0.275, w * 0.32, h * 0.055),
		main_font,
		maxi(14, int(round(22.0 * scale_ratio))),
		Color("5a4938")
	)
	shop_header.rotation_degrees = -2.2
	add_child(shop_header)

	var item_title: Label = _make_styled_label(
		"九成新随身听（赠磁带）",
		Rect2(w * 0.562, h * 0.355, w * 0.335, h * 0.075),
		main_font,
		maxi(18, int(round(32.0 * scale_ratio))),
		Color("233b5e")
	)
	item_title.rotation_degrees = -2.2
	add_child(item_title)

	var spec_line: Label = _make_styled_label(
		"立体声磁带机 · 附原声带壹盘 · 仅此壹台",
		Rect2(w * 0.565, h * 0.435, w * 0.33, h * 0.05),
		main_font,
		maxi(13, int(round(20.0 * scale_ratio))),
		Color("4b3c2e")
	)
	spec_line.rotation_degrees = -2.2
	add_child(spec_line)

	var price_label: Label = _make_styled_label(
		"一口价：50.00 元",
		Rect2(w * 0.558, h * 0.535, w * 0.345, h * 0.12),
		serif_font,
		maxi(24, int(round(48.0 * scale_ratio))),
		Color("a62621")
	)
	price_label.rotation_degrees = -2.2
	add_child(price_label)

	var note_line: Label = _make_styled_label(
		"（十日内特价保留 · 售完即止）",
		Rect2(w * 0.575, h * 0.665, w * 0.31, h * 0.05),
		main_font,
		maxi(13, int(round(20.0 * scale_ratio))),
		Color("6e322b")
	)
	note_line.rotation_degrees = -2.2
	add_child(note_line)


func _build_empty_pocket_children() -> void:
	var w: float = size.x
	var h: float = size.y
	# Cropped late-afternoon tram crossing street background
	var street_tex: Texture2D = _load_tex(TEX_LIGHTRAIL_DAY)
	if street_tex != null:
		var bg_holder: Control = Control.new()
		bg_holder.name = "StreetCropHolder"
		bg_holder.position = Vector2.ZERO
		bg_holder.size = size
		bg_holder.clip_contents = true
		bg_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg_holder)
		var bg_tex: TextureRect = TextureRect.new()
		bg_tex.name = "LightrailEveningCrop"
		bg_tex.texture = street_tex
		bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_tex.position = Vector2(-w * 0.22, -h * 0.18)
		bg_tex.size = Vector2(w * 1.42, h * 1.32)
		bg_tex.modulate = Color(0.86, 0.68, 0.52, 0.88)
		bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg_holder.add_child(bg_tex)

	# Painterly vector layer: sunset dusk vignette, Zhiyong's shorts, turned-out empty white pocket & aluminum coins
	var pocket_painter: _OverlayPainter = _OverlayPainter.new()
	pocket_painter.name = "EmptyPocketVectorLayer"
	pocket_painter.mode = "empty_pocket_mid"
	pocket_painter.position = Vector2.ZERO
	pocket_painter.size = size
	pocket_painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pocket_painter)

	# Fruit hard candy near the empty pocket lining
	var candy_tex: Texture2D = _load_tex(TEX_CANDY)
	if candy_tex != null:
		var candy: TextureRect = _make_tex_rect(candy_tex, Rect2(w * 0.585, h * 0.575, w * 0.115, h * 0.205), "PocketCandy")
		candy.rotation_degrees = 14.0
		candy.pivot_offset = candy.size * 0.5
		candy.modulate = Color(0.96, 0.88, 0.78, 0.96)
		add_child(candy)

	# Left-center clutched pink flyer — positioned to align cleanly with SHOT_08 bedside desk flyer dissolve
	var flyer_tex: Texture2D = _load_tex(TEX_CASSETTE_FLYER)
	if flyer_tex != null:
		var flyer_shadow: TextureRect = _make_tex_rect(flyer_tex, Rect2(w * 0.125, h * 0.245, w * 0.31, h * 0.55), "ClutchedFlyerShadow")
		flyer_shadow.rotation_degrees = -7.0
		flyer_shadow.pivot_offset = flyer_shadow.size * 0.5
		flyer_shadow.modulate = Color(0.06, 0.04, 0.03, 0.45)
		add_child(flyer_shadow)

		var flyer: TextureRect = _make_tex_rect(flyer_tex, Rect2(w * 0.115, h * 0.23, w * 0.31, h * 0.55), "ClutchedCassetteFlyer")
		flyer.rotation_degrees = -7.0
		flyer.pivot_offset = flyer.size * 0.5
		flyer.modulate = Color(0.98, 0.90, 0.82, 1.0)
		add_child(flyer)

	# Subtle thumb grip & evening warm vignette top layer
	var grip_overlay: _OverlayPainter = _OverlayPainter.new()
	grip_overlay.name = "EveningGripOverlay"
	grip_overlay.mode = "empty_pocket_fg"
	grip_overlay.position = Vector2.ZERO
	grip_overlay.size = size
	grip_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grip_overlay)


func _build_quest_banner_children() -> void:
	var w: float = size.x
	var h: float = size.y
	var kraft_tex: Texture2D = _load_tex(TEX_BANNER_KRAFT)
	if kraft_tex != null:
		var kraft_back: NinePatchRect = NinePatchRect.new()
		kraft_back.name = "KraftBaseStrip"
		kraft_back.texture = kraft_tex
		kraft_back.position = Vector2(4.0, 4.0)
		kraft_back.size = Vector2(maxf(32.0, w - 8.0), maxf(24.0, h - 8.0))
		kraft_back.patch_margin_left = 24
		kraft_back.patch_margin_top = 14
		kraft_back.patch_margin_right = 24
		kraft_back.patch_margin_bottom = 14
		kraft_back.modulate = Color(0.88, 0.76, 0.58, 0.96)
		kraft_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(kraft_back)

	var paper_tex: Texture2D = _load_tex(TEX_PAPER_STRIP)
	if paper_tex != null:
		var diary_slip: NinePatchRect = NinePatchRect.new()
		diary_slip.name = "DiaryPaperSlip"
		diary_slip.texture = paper_tex
		diary_slip.position = Vector2(18.0, 12.0)
		diary_slip.size = Vector2(maxf(32.0, w - 36.0), maxf(20.0, h - 24.0))
		diary_slip.patch_margin_left = 36
		diary_slip.patch_margin_top = 16
		diary_slip.patch_margin_right = 36
		diary_slip.patch_margin_bottom = 16
		diary_slip.modulate = Color(0.98, 0.95, 0.88, 0.98)
		diary_slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(diary_slip)

	# Ruled cinnabar border lines, red cotton thread & right watermark ring (central text zone stays 100% blank)
	var rules_overlay: _OverlayPainter = _OverlayPainter.new()
	rules_overlay.name = "NotebookRulesAndSealWatermark"
	rules_overlay.mode = "quest_banner_fg"
	rules_overlay.position = Vector2.ZERO
	rules_overlay.size = size
	rules_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rules_overlay)

	var pin_tex: Texture2D = _load_tex(TEX_BRASS_PIN)
	if pin_tex != null:
		var pin_size: float = clampf(h * 0.34, 28.0, 54.0)
		var pin_rect: TextureRect = _make_tex_rect(pin_tex, Rect2(26.0, h * 0.20, pin_size, pin_size), "BrassTackAccent")
		pin_rect.rotation_degrees = -12.0
		pin_rect.pivot_offset = Vector2(pin_size * 0.5, pin_size * 0.5)
		add_child(pin_rect)


func _build_milk_cup_icon_children() -> void:
	var cup_tex: Texture2D = _load_tex(TEX_MILK_CUP_POV)
	if cup_tex != null:
		var pad: float = minf(size.x, size.y) * 0.06
		var cup: TextureRect = _make_tex_rect(cup_tex, Rect2(pad, pad, size.x - pad * 2.0, size.y - pad * 2.0), "UnwashedMilkCupTexture")
		add_child(cup)


func _draw() -> void:
	if size.x <= 1.0 or size.y <= 1.0:
		return
	match kind:
		"fb_pricetag_closeup":
			_draw_pricetag_closeup_bg()
		"fb_empty_pocket":
			_draw_empty_pocket_bg()
		"memory_vignette_frame":
			_draw_memory_vignette_frame()
		"hum_notes":
			_draw_hum_notes()
		"quest_banner":
			_draw_quest_banner_base()
		"milk_cup_unwashed":
			if get_child_count() == 0:
				_draw_vector_milk_cup()


func _draw_pricetag_closeup_bg() -> void:
	var w: float = size.x
	var h: float = size.y
	# Dark burgundy-brown vintage shop display case interior
	draw_rect(Rect2(Vector2.ZERO, size), Color("221412"))
	# Warm tungsten spotlight pool across display velvet
	var spot_center: Vector2 = Vector2(w * 0.48, h * 0.48)
	for step: int in range(28, 0, -1):
		var frac: float = float(step) / 28.0
		_draw_ellipse(spot_center, Vector2(w * 0.52 * frac, h * 0.48 * frac), Color(0.76, 0.47, 0.24, 0.016))
	# Lower aged velvet & wooden display shelf riser
	draw_rect(Rect2(0.0, h * 0.68, w, h * 0.32), Color("331b17"))
	draw_rect(Rect2(0.0, h * 0.675, w, 4.0), Color("5c3728"))
	for grain: int in range(14):
		var gy: float = h * (0.70 + float(grain) * 0.021)
		draw_line(Vector2(0.0, gy), Vector2(w, gy + sin(float(grain) * 1.7) * 3.0), Color(0.14, 0.08, 0.06, 0.32), 1.2)
	# Wooden pedestal block beneath Walkman
	var riser_pts: PackedVector2Array = PackedVector2Array([
		Vector2(w * 0.11, h * 0.77),
		Vector2(w * 0.51, h * 0.75),
		Vector2(w * 0.54, h * 0.84),
		Vector2(w * 0.09, h * 0.86),
	])
	draw_colored_polygon(riser_pts, Color("472d21"))
	draw_polyline(PackedVector2Array([riser_pts[0], riser_pts[1], riser_pts[2], riser_pts[3], riser_pts[0]]), Color("6e4934"), 2.0)


func _draw_empty_pocket_bg() -> void:
	# Warm dusk amber base beneath cropped lightrail street texture
	draw_rect(Rect2(Vector2.ZERO, size), Color("261b15"))


func _draw_memory_vignette_frame() -> void:
	var w: float = size.x
	var h: float = size.y
	# Central transparent cutout window: 1560x860 at 1920x1080 (leaves bottom margin for flashback caption)
	var win_left: float = w * (180.0 / 1920.0)
	var win_top: float = h * (96.0 / 1080.0)
	var win_w: float = w * (1560.0 / 1920.0)
	var win_h: float = h * (860.0 / 1080.0)
	var win_right: float = win_left + win_w
	var win_bottom: float = win_top + win_h

	var outer_dark: Color = Color("0e0b09")
	# 1. Outer warm-black vignette bands strictly outside the photo paper outer border
	var paper_pad_x: float = w * 0.026
	var paper_pad_top: float = h * 0.032
	var paper_pad_bot: float = h * 0.052
	var p_left: float = maxf(0.0, win_left - paper_pad_x)
	var p_top: float = maxf(0.0, win_top - paper_pad_top)
	var p_right: float = minf(w, win_right + paper_pad_x)
	var p_bottom: float = minf(h, win_bottom + paper_pad_bot)

	draw_rect(Rect2(0.0, 0.0, w, p_top), outer_dark)
	draw_rect(Rect2(0.0, p_bottom, w, h - p_bottom), outer_dark)
	draw_rect(Rect2(0.0, p_top, p_left, p_bottom - p_top), outer_dark)
	draw_rect(Rect2(p_right, p_top, w - p_right, p_bottom - p_top), outer_dark)

	# 2. Aged yellowed photo paper border bands (keeping win_rect 100% hollow)
	var paper_col: Color = Color("e3cfa9")
	var paper_shade: Color = Color("cbb289")
	draw_rect(Rect2(p_left, p_top, p_right - p_left, win_top - p_top), paper_col)
	draw_rect(Rect2(p_left, win_bottom, p_right - p_left, p_bottom - win_bottom), paper_col)
	draw_rect(Rect2(p_left, win_top, win_left - p_left, win_h), paper_col)
	draw_rect(Rect2(win_right, win_top, p_right - win_right, win_h), paper_col)

	# Serrated deckle-edge photo teeth along outer border
	var tooth_step_x: float = maxf(14.0, w * 0.012)
	var nx: int = int((p_right - p_left) / tooth_step_x)
	for i: int in range(nx):
		var tx: float = p_left + float(i) * tooth_step_x
		var jitter: float = 4.0 + fmod(float(i * 7 + 3), 5.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(tx, p_top),
			Vector2(tx + tooth_step_x * 0.5, p_top - jitter),
			Vector2(tx + tooth_step_x, p_top),
		]), paper_shade)
		draw_colored_polygon(PackedVector2Array([
			Vector2(tx, p_bottom),
			Vector2(tx + tooth_step_x * 0.5, p_bottom + jitter),
			Vector2(tx + tooth_step_x, p_bottom),
		]), paper_shade)

	# Inner sepia border rule & soft 40px feathered edge around the open central window
	draw_rect(Rect2(win_left - 3.0, win_top - 3.0, win_w + 6.0, win_h + 6.0), Color("8f7353"), false, 2.5)
	var feather_px: float = minf(40.0, minf(win_w, win_h) * 0.045)
	var rings: int = 10
	for r: int in range(rings):
		var t0: float = float(r) / float(rings)
		var inset: float = t0 * feather_px
		var band: float = feather_px / float(rings) + 0.8
		var alpha: float = pow(1.0 - t0, 2.0) * 0.26
		draw_rect(
			Rect2(win_left + inset, win_top + inset, win_w - inset * 2.0, win_h - inset * 2.0),
			Color(0.20, 0.14, 0.09, alpha),
			false,
			band
		)

	# Vintage album triangular corner photo mounts
	var mount_len: float = minf(w, h) * 0.042
	var mount_col: Color = Color("3a291f")
	draw_colored_polygon(PackedVector2Array([
		Vector2(win_left - 4.0, win_top - 4.0),
		Vector2(win_left + mount_len, win_top - 4.0),
		Vector2(win_left - 4.0, win_top + mount_len),
	]), mount_col)
	draw_colored_polygon(PackedVector2Array([
		Vector2(win_right + 4.0, win_top - 4.0),
		Vector2(win_right - mount_len, win_top - 4.0),
		Vector2(win_right + 4.0, win_top + mount_len),
	]), mount_col)
	draw_colored_polygon(PackedVector2Array([
		Vector2(win_left - 4.0, win_bottom + 4.0),
		Vector2(win_left + mount_len, win_bottom + 4.0),
		Vector2(win_left - 4.0, win_bottom - mount_len),
	]), mount_col)
	draw_colored_polygon(PackedVector2Array([
		Vector2(win_right + 4.0, win_bottom + 4.0),
		Vector2(win_right - mount_len, win_bottom + 4.0),
		Vector2(win_right + 4.0, win_bottom - mount_len),
	]), mount_col)


func _draw_hum_notes() -> void:
	var w: float = size.x
	var h: float = size.y
	var ink: Color = Color("3b2e23")
	var gold: Color = Color("e8c07d")
	var margin_x: float = maxf(22.0, w * 0.065)

	# Warm golden morning sun-shimmer aura behind ink melody
	for step: int in range(10, 0, -1):
		var frac: float = float(step) / 10.0
		_draw_ellipse(Vector2(w * 0.5, h * 0.52), Vector2(w * 0.40 * frac, h * 0.28 * frac), Color(gold.r, gold.g, gold.b, 0.022))

	# 3 gently undulating fountain-pen staff threads fading at both ends
	var segs: int = 36
	for line_idx: int in range(3):
		var base_y: float = h * (0.43 + float(line_idx) * 0.085)
		for s: int in range(segs):
			var t0: float = float(s) / float(segs)
			var t1: float = float(s + 1) / float(segs)
			var x0: float = lerpf(margin_x, w - margin_x, t0)
			var x1: float = lerpf(margin_x, w - margin_x, t1)
			var y0: float = base_y + sin(t0 * TAU * 1.15 + float(line_idx) * 0.45) * (h * 0.048)
			var y1: float = base_y + sin(t1 * TAU * 1.15 + float(line_idx) * 0.45) * (h * 0.048)
			var edge_fade: float = sin(clampf((t0 + t1) * 0.5, 0.0, 1.0) * PI)
			var line_col: Color = Color(ink.r, ink.g, ink.b, 0.72 * edge_fade)
			draw_line(Vector2(x0, y0), Vector2(x1, y1), line_col, 1.8, true)

	# 4 hand-sketched fountain-pen eighth & beamed notes with golden rim highlights
	var scale_u: float = minf(w / 512.0, h / 256.0)
	_draw_single_eighth_note(Vector2(w * 0.23, h * 0.56), scale_u, ink, gold)
	_draw_beamed_pair_notes(Vector2(w * 0.43, h * 0.50), Vector2(w * 0.56, h * 0.44), scale_u, ink, gold)
	_draw_single_eighth_note(Vector2(w * 0.76, h * 0.47), scale_u, ink, gold)


func _draw_single_eighth_note(head_pos: Vector2, scale_u: float, ink: Color, gold: Color) -> void:
	var rx: float = 8.5 * scale_u
	var ry: float = 6.2 * scale_u
	_draw_ellipse(head_pos + Vector2(1.5 * scale_u, 1.0 * scale_u), Vector2(rx * 1.35, ry * 1.35), Color(gold.r, gold.g, gold.b, 0.28))
	_draw_tilted_ellipse(head_pos, Vector2(rx, ry), -0.35, ink)
	var stem_top: Vector2 = head_pos + Vector2(rx * 0.82, -34.0 * scale_u)
	var stem_base: Vector2 = head_pos + Vector2(rx * 0.82, -1.0 * scale_u)
	draw_line(stem_base, stem_top, ink, maxf(1.8, 2.2 * scale_u), true)
	# Flowing pen flag
	var flag_pts: PackedVector2Array = PackedVector2Array([
		stem_top,
		stem_top + Vector2(11.0 * scale_u, 7.0 * scale_u),
		stem_top + Vector2(14.0 * scale_u, 17.0 * scale_u),
		stem_top + Vector2(8.0 * scale_u, 24.0 * scale_u),
	])
	draw_polyline(flag_pts, ink, maxf(1.6, 2.0 * scale_u), true)


func _draw_beamed_pair_notes(p1: Vector2, p2: Vector2, scale_u: float, ink: Color, gold: Color) -> void:
	var rx: float = 8.5 * scale_u
	var ry: float = 6.2 * scale_u
	for pt: Vector2 in [p1, p2]:
		_draw_ellipse(pt + Vector2(1.5 * scale_u, 1.0 * scale_u), Vector2(rx * 1.35, ry * 1.35), Color(gold.r, gold.g, gold.b, 0.26))
		_draw_tilted_ellipse(pt, Vector2(rx, ry), -0.35, ink)
	var top1: Vector2 = p1 + Vector2(rx * 0.82, -34.0 * scale_u)
	var top2: Vector2 = p2 + Vector2(rx * 0.82, -34.0 * scale_u)
	draw_line(p1 + Vector2(rx * 0.82, -1.0 * scale_u), top1, ink, maxf(1.8, 2.2 * scale_u), true)
	draw_line(p2 + Vector2(rx * 0.82, -1.0 * scale_u), top2, ink, maxf(1.8, 2.2 * scale_u), true)
	draw_line(top1, top2, ink, maxf(3.2, 4.2 * scale_u), true)


func _draw_quest_banner_base() -> void:
	var w: float = size.x
	var h: float = size.y
	# Subtle warm drop shadow & fallback kraft/parchment backplate if textures are absent
	draw_rect(Rect2(8.0, 10.0, maxf(16.0, w - 12.0), maxf(16.0, h - 14.0)), Color(0.06, 0.04, 0.03, 0.34))
	if _load_tex(TEX_BANNER_KRAFT) == null:
		draw_rect(Rect2(4.0, 4.0, maxf(16.0, w - 8.0), maxf(16.0, h - 8.0)), Color("b59363"))
	if _load_tex(TEX_PAPER_STRIP) == null:
		draw_rect(Rect2(18.0, 12.0, maxf(16.0, w - 36.0), maxf(16.0, h - 24.0)), Color("efe2c6"))


func _draw_vector_milk_cup() -> void:
	var w: float = size.x
	var h: float = size.y
	_draw_ellipse(Vector2(w * 0.5, h * 0.78), Vector2(w * 0.34, h * 0.11), Color("e9e2d2"))
	_draw_ellipse(Vector2(w * 0.5, h * 0.78), Vector2(w * 0.24, h * 0.07), Color("d5ccb8"))
	var glass: PackedVector2Array = PackedVector2Array([
		Vector2(w * 0.34, h * 0.24),
		Vector2(w * 0.66, h * 0.24),
		Vector2(w * 0.61, h * 0.76),
		Vector2(w * 0.39, h * 0.76),
	])
	draw_colored_polygon(glass, Color(0.88, 0.90, 0.88, 0.36))
	draw_polyline(PackedVector2Array([glass[0], glass[1], glass[2], glass[3], glass[0]]), Color(0.95, 0.94, 0.90, 0.72), 2.5)
	# Dried overnight milk ring
	draw_arc(Vector2(w * 0.5, h * 0.38), w * 0.145, 0.0, TAU, 36, Color(0.91, 0.86, 0.76, 0.78), 3.0)


func _draw_ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(40):
		var a: float = TAU * float(i) / 40.0
		pts.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	draw_colored_polygon(pts, color)


func _draw_tilted_ellipse(center: Vector2, radius: Vector2, angle_rad: float, color: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	var ca: float = cos(angle_rad)
	var sa: float = sin(angle_rad)
	for i: int in range(28):
		var a: float = TAU * float(i) / 28.0
		var lx: float = cos(a) * radius.x
		var ly: float = sin(a) * radius.y
		pts.append(center + Vector2(lx * ca - ly * sa, lx * sa + ly * ca))
	draw_colored_polygon(pts, color)


func _load_tex(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _resolve_font(serif: bool) -> Font:
	var target_path: String = FONT_SERIF_PATH if serif else FONT_MAIN_PATH
	if ResourceLoader.exists(target_path):
		var loaded: Font = load(target_path) as Font
		if loaded != null:
			return loaded
	return ThemeDB.fallback_font


func _make_tex_rect(tex: Texture2D, bounds: Rect2, node_name: String) -> TextureRect:
	var rect_node: TextureRect = TextureRect.new()
	rect_node.name = node_name
	rect_node.texture = tex
	rect_node.position = bounds.position
	rect_node.size = bounds.size
	rect_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect_node


func _make_styled_label(text_val: String, bounds: Rect2, font_res: Font, font_px: int, col: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text_val
	lbl.position = bounds.position
	lbl.size = bounds.size
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font_res != null:
		lbl.add_theme_font_override("font", font_res)
	lbl.add_theme_font_size_override("font_size", font_px)
	lbl.add_theme_color_override("font_color", col)
	return lbl


class _OverlayPainter extends Control:
	var mode: String = ""

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 1.0 or h <= 1.0:
			return
		match mode:
			"pricetag_fg":
				_draw_pricetag_card_and_glare(w, h)
			"empty_pocket_mid":
				_draw_empty_pocket_mid(w, h)
			"empty_pocket_fg":
				_draw_empty_pocket_fg(w, h)
			"quest_banner_fg":
				_draw_quest_banner_fg(w, h)

	func _draw_pricetag_card_and_glare(w: float, h: float) -> void:
		# Dog-eared yellowed cardboard price tag standing beside the cassette player
		var c_tl: Vector2 = Vector2(w * 0.535, h * 0.235)
		var c_tr_cut: Vector2 = Vector2(w * 0.875, h * 0.218)
		var c_tr_low: Vector2 = Vector2(w * 0.915, h * 0.285)
		var c_br: Vector2 = Vector2(w * 0.925, h * 0.745)
		var c_bl: Vector2 = Vector2(w * 0.548, h * 0.762)

		var shadow_offset: Vector2 = Vector2(10.0, 14.0)
		draw_colored_polygon(PackedVector2Array([
			c_tl + shadow_offset, c_tr_cut + shadow_offset, c_tr_low + shadow_offset,
			c_br + shadow_offset, c_bl + shadow_offset,
		]), Color(0.05, 0.03, 0.02, 0.46))

		var card_poly: PackedVector2Array = PackedVector2Array([c_tl, c_tr_cut, c_tr_low, c_br, c_bl])
		draw_colored_polygon(card_poly, Color("efe0be"))
		draw_polyline(PackedVector2Array([c_tl, c_tr_cut, c_tr_low, c_br, c_bl, c_tl]), Color("9c825d"), 2.2)

		# Dog-ear folded corner triangle
		var fold_corner: Vector2 = Vector2(w * 0.878, h * 0.288)
		draw_colored_polygon(PackedVector2Array([c_tr_cut, c_tr_low, fold_corner]), Color("d1b990"))
		draw_polyline(PackedVector2Array([c_tr_cut, fold_corner, c_tr_low]), Color("8f7551"), 1.6)

		# 1990s shop price-card red & blue inner rules
		var inset_tl: Vector2 = c_tl + Vector2(w * 0.018, h * 0.028)
		var inset_tr: Vector2 = Vector2(w * 0.892, h * 0.262)
		var inset_br: Vector2 = c_br - Vector2(w * 0.018, h * 0.028)
		var inset_bl: Vector2 = c_bl + Vector2(w * 0.018, -h * 0.028)
		draw_polyline(PackedVector2Array([inset_tl, inset_tr, inset_br, inset_bl, inset_tl]), Color("a62621"), 2.4)
		draw_line(
			Vector2(w * 0.568, h * 0.505),
			Vector2(w * 0.895, h * 0.490),
			Color(0.16, 0.24, 0.38, 0.55),
			1.6
		)
		draw_line(
			Vector2(w * 0.578, h * 0.648),
			Vector2(w * 0.888, h * 0.634),
			Color(0.65, 0.15, 0.13, 0.82),
			3.0
		)

		# Diagonal shop-window glass reflection streaks
		var glare1: PackedVector2Array = PackedVector2Array([
			Vector2(w * 0.06, 0.0),
			Vector2(w * 0.17, 0.0),
			Vector2(0.0, h * 0.52),
			Vector2(0.0, h * 0.24),
		])
		draw_colored_polygon(glare1, Color(1.0, 0.96, 0.88, 0.065))
		var glare2: PackedVector2Array = PackedVector2Array([
			Vector2(w * 0.72, 0.0),
			Vector2(w * 0.80, 0.0),
			Vector2(w * 0.46, h),
			Vector2(w * 0.38, h),
		])
		draw_colored_polygon(glare2, Color(1.0, 0.95, 0.86, 0.048))

	func _draw_empty_pocket_mid(w: float, h: float) -> void:
		# Warm evening shadow step & pavement foreground
		var step_poly: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, h * 0.56),
			Vector2(w, h * 0.46),
			Vector2(w, h),
			Vector2(0.0, h),
		])
		draw_colored_polygon(step_poly, Color(0.18, 0.13, 0.10, 0.82))
		draw_line(Vector2(0.0, h * 0.56), Vector2(w, h * 0.46), Color(0.85, 0.54, 0.31, 0.45), 3.0)

		# Zhiyong's lower torso: striped T-shirt hem + dark charcoal-navy twin-stripe athletic shorts
		var shirt_hem: PackedVector2Array = PackedVector2Array([
			Vector2(w * 0.45, h * 0.12),
			Vector2(w * 0.84, h * 0.12),
			Vector2(w * 0.82, h * 0.34),
			Vector2(w * 0.46, h * 0.35),
		])
		draw_colored_polygon(shirt_hem, Color("dfd3be"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.455, h * 0.19),
			Vector2(w * 0.832, h * 0.185),
			Vector2(w * 0.826, h * 0.265),
			Vector2(w * 0.458, h * 0.27),
		]), Color("5d6975"))

		var shorts_poly: PackedVector2Array = PackedVector2Array([
			Vector2(w * 0.46, h * 0.34),
			Vector2(w * 0.83, h * 0.33),
			Vector2(w * 0.86, h * 0.86),
			Vector2(w * 0.67, h * 0.87),
			Vector2(w * 0.64, h * 0.63),
			Vector2(w * 0.61, h * 0.87),
			Vector2(w * 0.44, h * 0.86),
		])
		draw_colored_polygon(shorts_poly, Color("1c222b"))
		# Twin cream-white side stripes on athletic shorts
		draw_line(Vector2(w * 0.805, h * 0.34), Vector2(w * 0.832, h * 0.85), Color("dfd3be"), 5.0)
		draw_line(Vector2(w * 0.788, h * 0.34), Vector2(w * 0.815, h * 0.85), Color("dfd3be"), 5.0)

		# Turned-out empty off-white cotton pocket lining drooping from shorts pocket slit
		draw_line(Vector2(w * 0.50, h * 0.42), Vector2(w * 0.60, h * 0.49), Color("10141a"), 4.0)
		var pocket_bag: PackedVector2Array = PackedVector2Array([
			Vector2(w * 0.505, h * 0.425),
			Vector2(w * 0.602, h * 0.488),
			Vector2(w * 0.595, h * 0.695),
			Vector2(w * 0.535, h * 0.742),
			Vector2(w * 0.468, h * 0.675),
			Vector2(w * 0.472, h * 0.525),
		])
		draw_colored_polygon(pocket_bag, Color("e6dac3"))
		draw_polyline(PackedVector2Array([
			pocket_bag[0], pocket_bag[1], pocket_bag[2], pocket_bag[3], pocket_bag[4], pocket_bag[5], pocket_bag[0],
		]), Color("94836d"), 2.0)
		# Stitch seam & empty fabric crease lines inside pocket bag
		draw_line(Vector2(w * 0.515, h * 0.51), Vector2(w * 0.558, h * 0.68), Color(0.55, 0.48, 0.39, 0.55), 1.6)
		draw_line(Vector2(w * 0.555, h * 0.52), Vector2(w * 0.525, h * 0.65), Color(0.55, 0.48, 0.39, 0.42), 1.4)

		# Two sparse 1990s 1-jiao aluminum coins (0.10 yuan each — far short of 50.00 yuan)
		for coin_center: Vector2 in [Vector2(w * 0.545, h * 0.785), Vector2(w * 0.585, h * 0.812)]:
			var r_coin: float = minf(w, h) * 0.022
			draw_circle(coin_center + Vector2(2.0, 3.0), r_coin, Color(0.06, 0.04, 0.03, 0.45))
			draw_circle(coin_center, r_coin, Color("c4c8cc"))
			draw_arc(coin_center, r_coin * 0.78, 0.0, TAU, 24, Color("8c9298"), 1.6)

	func _draw_empty_pocket_fg(w: float, h: float) -> void:
		# Child hand fingers clutching the left-center pink cassette flyer + warm sunset rim vignette
		var thumb: PackedVector2Array = PackedVector2Array([
			Vector2(w * 0.35, h * 0.63),
			Vector2(w * 0.41, h * 0.59),
			Vector2(w * 0.43, h * 0.64),
			Vector2(w * 0.38, h * 0.71),
		])
		draw_colored_polygon(thumb, Color("c89d7c"))
		draw_polyline(PackedVector2Array([thumb[0], thumb[1], thumb[2], thumb[3]]), Color("7d5940"), 1.8)
		for step: int in range(14):
			var inset: float = float(step) * 6.0
			draw_rect(
				Rect2(inset, inset, maxf(2.0, w - inset * 2.0), maxf(2.0, h - inset * 2.0)),
				Color(0.08, 0.05, 0.035, 0.045),
				false,
				12.0
			)

	func _draw_quest_banner_fg(w: float, h: float) -> void:
		# Ultra-faint top & bottom muted-cinnabar diary rules; central 960x104 text zone stays completely blank!
		var rule_col: Color = Color(0.463, 0.173, 0.161, 0.22)
		draw_line(Vector2(76.0, 24.0), Vector2(w - 76.0, 24.0), rule_col, 1.5)
		draw_line(Vector2(76.0, 28.0), Vector2(w - 76.0, 28.0), Color(rule_col.r, rule_col.g, rule_col.b, 0.12), 1.0)
		draw_line(Vector2(76.0, h - 24.0), Vector2(w - 76.0, h - 24.0), rule_col, 1.5)

		# Left dark-red cotton thread tail dangling from brass pin
		var thread_pts: PackedVector2Array = PackedVector2Array([
			Vector2(44.0, h * 0.44),
			Vector2(36.0, h * 0.62),
			Vector2(42.0, h * 0.79),
		])
		draw_polyline(thread_pts, Color("762c29"), 2.2, true)

		# Far-right subtle empty double-ring red stamp watermark (strictly outside central text zone)
		var ring_center: Vector2 = Vector2(w - 62.0, h * 0.52)
		var r_outer: float = minf(34.0, h * 0.25)
		draw_arc(ring_center, r_outer, 0.2, TAU - 0.15, 36, Color(0.463, 0.173, 0.161, 0.16), 2.2, true)
		draw_arc(ring_center, r_outer * 0.78, 0.4, TAU - 0.25, 32, Color(0.463, 0.173, 0.161, 0.12), 1.2, true)
