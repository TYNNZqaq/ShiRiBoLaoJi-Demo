extends WorldSceneBase

const SHOP_ART: Script = preload("res://scripts/world/SecondhandShopFallbackArt.gd")

var uses_formal_day_bg: bool = false
var uses_formal_night_bg: bool = false
var uses_formal_shopkeeper: bool = false
var uses_formal_showcase: bool = false
var _shop_config: Dictionary = {}
var _showcase_textures: Dictionary = {}
var _showcase_formal: Dictionary = {}
var _stock_state: String = ""
var _fallback_tag: Node2D
var _showcase_shadow: Sprite2D
var _layout: Dictionary
var _focus_rect: Rect2
var _focus_center: Vector2
var _focus_weight := 0.0
var _shade_weight := 0.0
var _env_tint := Color.WHITE
var _mirror_scale := -0.45
var _base_player_scale := 0.78
var _base_sprite_above_foot := 148.0
var _dof := ShaderMaterial.new()
@onready var _vignette: Sprite2D = $FocusVignette
@onready var _shadow: Node2D = $PlayerZhiyong/GroundContactShadow


func _ready() -> void:
	_shop_config = GameConfig.get_section("secondhand_shop")
	_layout = _shop_config["layout"]
	var rect: Array = _layout["counter_focus_rect"]
	_focus_rect = Rect2(rect[0], rect[1], rect[2], rect[3])
	var center: Array = _layout["camera_focus_center"]
	_focus_center = Vector2(center[0], center[1])
	_dof.shader = preload("res://shaders/secondhand_fg_dof.gdshader")
	_vignette.z_as_relative = false
	if player != null and player.sprite != null:
		_base_player_scale = maxf(0.01, player.sprite.scale.y)
		_base_sprite_above_foot = PlayerZhiyong.FOOT_OFFSET_Y - player.sprite.position.y
	# 在智勇移动和地面夹紧后读取本帧脚底坐标。
	process_physics_priority = player.process_physics_priority + 1
	_bind_backgrounds()
	_build_counter_stage()
	LoopSaveManager.loop_restarted.connect(_on_shop_loop_restarted)
	LoopSaveManager.save_loaded.connect(refresh_showcase_state)
	UIManager.dialogue_finished.connect(_on_shop_dialogue_finished)
	_apply_player_scale()
	super._ready()
	_mirror_scale = float(visual_rig.get("config")["rain"].get("reflection_scale_y", -0.45))
	_apply_player_scale()
	_update_depth_effects(0.0)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_apply_player_scale()
	_update_counter_depth_focus(delta)
	_update_depth_effects(delta)


func _apply_player_scale() -> void:
	var depth: Array = _layout["player_depth_y_range"]
	var scales: Array = _layout["player_depth_scale_range"]
	var t := clampf(inverse_lerp(depth[0], depth[1], player.get_foot_y()), 0.0, 1.0)
	var target_scale := lerpf(scales[0], scales[1], t)
	var ratio: float = target_scale / _base_player_scale
	player.sprite.scale = Vector2.ONE * target_scale
	player.sprite.position.y = PlayerZhiyong.FOOT_OFFSET_Y - _base_sprite_above_foot * ratio
	_shadow.scale = Vector2.ONE * ratio
	var reflection := player.get_node_or_null("WetReflection") as Node2D
	if reflection != null:
		reflection.scale = player.sprite.scale * Vector2(1.0, _mirror_scale)
		reflection.position.y = PlayerZhiyong.FOOT_OFFSET_Y + _base_sprite_above_foot * ratio * absf(_mirror_scale)


func _update_counter_depth_focus(delta: float) -> void:
	if closeup_active:
		return
	if not UIManager.has_modal():
		var foot := Vector2(player.position.x, player.get_foot_y())
		var inside := foot == foot.clamp(_focus_rect.position, _focus_rect.end)
		var target := 1.0 if inside else 0.0
		_focus_weight = lerpf(_focus_weight, target, 1.0 - exp(-5.0 * delta))
		if absf(target - _focus_weight) < 0.0001:
			_focus_weight = target
	# 入场微推结束后由柜台镜头接管，避免两个动画同时写入 zoom。
	if entry_push_tween == null or not entry_push_tween.is_running():
		var zoom := lerpf(_layout["camera_base_zoom"], _layout["camera_focus_zoom"], _focus_weight)
		camera.zoom = Vector2.ONE * maxf(zoom, 540.0 / 648.0)
	var half_view := Vector2(960, 540) / camera.zoom
	var center := camera.position.lerp(_focus_center, _focus_weight)
	camera.position = center.clamp(half_view, Vector2(3024, 1296) - half_view)
	visual_rig.update_frame(camera)


func _update_depth_effects(delta: float) -> void:
	var blur: Array = _layout["fg_dof_blur_range"]
	_dof.set_shader_parameter("blur_px", lerpf(blur[0], blur[1], _focus_weight))
	_vignette.position = camera.get_screen_center_position()
	_vignette.scale = Vector2.ONE * 4.0 / camera.zoom
	_vignette.modulate.a = 0.14 * _focus_weight
	var shaded := not TimeSystem.is_night_slot() and not TimeSystem.is_rain_day()
	shaded = shaded and player.get_foot_y() < 1125.0 and player.position.x < 1980.0
	_shade_weight = lerpf(_shade_weight, 1.0 if shaded else 0.0, 1.0 - exp(-7.0 * delta))
	player.sprite.modulate = _env_tint * Color.WHITE.lerp(Color(0.83, 0.88, 0.94), _shade_weight)


func _bind_backgrounds() -> void:
	var assets: Dictionary = _shop_config.get("assets", {})
	for key: String in ["day_bg", "night_bg"]:
		var is_night: bool = key == "night_bg"
		var texture: Texture2D = SHOP_ART.load_texture(String(assets.get(key, "")))
		var formal: bool = texture != null
		if is_night:
			uses_formal_night_bg = formal
		else:
			uses_formal_day_bg = formal
		var backdrop: Sprite2D = get_node("BackgroundNight" if is_night else "BackgroundDay") as Sprite2D
		backdrop.texture = texture if formal else SHOP_ART.background(is_night)
		if not formal:
			var sign: Node2D = SHOP_ART.new()
			sign.name = "FallbackShopSign"
			sign.set("night", is_night)
			backdrop.add_child(sign)


func _build_counter_stage() -> void:
	var assets: Dictionary = _shop_config.get("assets", {})
	var layout: Dictionary = _shop_config.get("layout", {})
	var sheet: Texture2D = SHOP_ART.load_texture(String(assets.get("shopkeeper_counter_idle", "")))
	uses_formal_shopkeeper = sheet != null
	if sheet == null:
		sheet = SHOP_ART.shopkeeper_sheet(String(assets.get("fallback_bust", "")))
	var frames: SpriteFrames = SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("idle")
	frames.set_animation_speed("idle", float(layout.get("shopkeeper_fps", 2.5)))
	frames.set_animation_loop("idle", true)
	var durations: Array = layout.get("shopkeeper_frame_durations", [7.0, 1.2, 1.0, 4.5])
	for column: int in range(4):
		var cell: AtlasTexture = AtlasTexture.new()
		cell.atlas = sheet
		cell.region = Rect2(column * 256, 0, 256, 512)
		frames.add_frame("idle", cell, float(durations[column]))
	var keeper: AnimatedSprite2D = $CounterStage/ShopkeeperSprite
	keeper.sprite_frames = frames
	var point: Array = layout.get("shopkeeper_pos", [1510, 768])
	keeper.position = Vector2(float(point[0]), float(point[1]))
	keeper.scale = Vector2.ONE * float(layout.get("shopkeeper_scale", 0.66))
	# The delivered sheet has transparent headroom; align its forearms to the actual counter.
	var offset: Array = layout.get("shopkeeper_offset", [0, -235])
	keeper.offset = Vector2(float(offset[0]), float(offset[1]))
	var light := ShaderMaterial.new()
	light.shader = preload("res://shaders/character_env_light.gdshader")
	light.set_shader_parameter("grade_tint",Color(0.95,0.88,0.78))
	light.set_shader_parameter("rim_strength",0.28)
	keeper.material = light
	var contact := preload("res://scripts/entities/GroundContactShadow.gd").new()
	contact.shadow_width = 248.0
	contact.position = keeper.position
	keeper.get_parent().add_child(contact)
	contact.z_as_relative = false
	contact.z_index = $CounterStage.z_index - 1
	keeper.play("idle")
	var shade := Color(0.04, 0.025, 0.015, 0.42)
	var ellipse := GradientTexture2D.new()
	ellipse.gradient = Gradient.new()
	ellipse.gradient.colors = PackedColorArray([shade, Color(shade, 0.0)])
	ellipse.fill = GradientTexture2D.FILL_RADIAL
	ellipse.fill_from = Vector2(0.5, 0.5)
	ellipse.fill_to = Vector2(1.0, 0.5)
	ellipse.width = 128
	ellipse.height = 32
	_showcase_shadow = Sprite2D.new()
	_showcase_shadow.name = "ShowcaseContactShadow"
	_showcase_shadow.z_index = 0
	_showcase_shadow.texture = ellipse
	_showcase_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	$CounterStage.add_child(_showcase_shadow)
	for state: String in ["available", "sold"]:
		var texture: Texture2D = SHOP_ART.load_texture(String(assets.get("showcase_" + state, "")))
		_showcase_formal[state] = texture != null
		_showcase_textures[state] = texture if texture != null else SHOP_ART.showcase(state == "sold")
	_fallback_tag = SHOP_ART.new()
	_fallback_tag.name = "FallbackPriceTag"
	$CounterStage/ShowcasePropSprite.add_child(_fallback_tag)
	refresh_showcase_state()


func refresh_showcase_state() -> void:
	if _showcase_textures.is_empty():
		return
	_stock_state = "sold" if _has_player() else "available"
	var prop: Sprite2D = $CounterStage/ShowcasePropSprite
	prop.texture = _showcase_textures[_stock_state]
	prop.set_meta("state", _stock_state)
	uses_formal_showcase = bool(_showcase_formal[_stock_state])
	var bounds: Array = _layout["showcase_rect"]
	var render_size: Array = _layout["showcase_render_size"]
	prop.scale = Vector2(float(render_size[0]), float(render_size[1])) / prop.texture.get_size()
	# 用非透明区域定位底边和投影，避免留白差异导致切换陈列时悬空。
	var used := Rect2(prop.texture.get_image().get_used_rect())
	var center := prop.texture.get_size() * 0.5
	var surface_y := float(_layout["counter_surface_y"])
	prop.position.x = float(bounds[0]) + float(bounds[2]) * 0.5
	prop.position.y = surface_y - (used.end.y - center.y) * prop.scale.y
	_showcase_shadow.position = Vector2(prop.position.x + (used.get_center().x - center.x) * prop.scale.x, surface_y)
	_showcase_shadow.scale = Vector2(used.size.x * prop.scale.x * 0.86, 12.0) / _showcase_shadow.texture.get_size()
	_fallback_tag.visible = not uses_formal_showcase
	_fallback_tag.set("kind", "sold" if _stock_state == "sold" else "price")
	_fallback_tag.queue_redraw()


func _has_player() -> bool:
	return "item_cassette_player" in LoopSaveManager.get_inventory() or bool(LoopSaveManager.run_data.get("has_bought_tape", false))


func _process(_delta: float) -> void:
	super._process(_delta)
	# LoopSaveManager has no inventory signal. Compare only the stock bit between frames;
	# dialogue_finished handles an actual purchase synchronously, before the next frame.
	if not _stock_state.is_empty() and (_stock_state == "sold") != _has_player():
		refresh_showcase_state()


func _on_shop_dialogue_finished(_context: Dictionary) -> void:
	refresh_showcase_state()


func _on_shop_loop_restarted(_count: int, _reason: String) -> void:
	refresh_showcase_state()


func _on_time_changed(day: int, slot: int, night: bool) -> void:
	if visual_rig != null:
		# The rig owns a deep copy. Resolve each foreground path from the same asset registry,
		# so a missing day/night PNG also follows the rig's existing zero-error fallback.
		var visual_config: Dictionary = visual_rig.get("config")
		visual_config.get("foreground", {}).get("textures", {})[world_kind] = String(_shop_config.get("assets", {}).get("fg_night" if night else "fg_day", ""))
	super._on_time_changed(day, slot, night)
	_env_tint = player.sprite.modulate
	var foreground: Node2D = get_node_or_null("ForegroundParallax") as Node2D
	if foreground != null:
		foreground.get_node("ForegroundSprite").material = _dof
		foreground.z_as_relative = false
		foreground.z_index = mini(int(_shop_config.get("layout", {}).get("foreground_z", 1420)), 1480)
	var tint: Color = Color(1.0, 0.90, 0.76) if night else (visual_rig.call("grade_color") if visual_rig != null else Color.WHITE)
	if TimeSystem.is_rain_day():
		tint *= Color(0.84, 0.90, 0.96)
	$CounterStage.modulate = tint
	refresh_showcase_state()
