extends Node
## Presentation-only rig; world rules and the original scene resources stay independent.
const FALLBACK: Script = preload("res://scripts/world/WorldFallbackTextures.gd")
const MARK: Script = preload("res://scripts/world/WorldPromptArt.gd")
const ACTOR_SHADER: Shader = preload("res://shaders/character_env_light.gdshader")
var world: Node2D
var config: Dictionary = {}
var narrative: Node
var weather: Node
var actors: Array[Node2D] = []
var night_applied: bool = false
var foreground_tween: Tween
var pool_index: int = 0


func build(target: Node2D) -> void:
	world = target
	config = GameConfig.get_section("world_visual")
	name = "WorldVisualRig"
	if config.is_empty():
		return
	var grade: ColorRect = ColorRect.new()
	grade.name = "SlotGradeOverlay"
	grade.size = Vector2(3024, 1296)
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade.z_as_relative = false
	grade.z_index = -95
	var mul: CanvasItemMaterial = CanvasItemMaterial.new()
	mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	grade.material = mul
	world.add_child(grade)
	for pair: Array in [["BasemapPatchLayer", -98], ["LightingFXBack", -90], ["NarrativeStateLayer", -85], ["PuddleLayer", -50], ["GroundFeedbackLayer", -40], ["LightingFXFront", 1350]]:
		_layer(String(pair[0]), int(pair[1]))
	_build_basemap_patches()
	_build_cutaway()
	narrative = preload("res://scripts/world/WorldNarrativeStates.gd").new()
	add_child(narrative)
	narrative.build(world, world.get_node("NarrativeStateLayer"), config)
	weather = preload("res://scripts/world/WorldWeatherRig.gd").new()
	add_child(weather)
	weather.build(world, config)
	_build_lighting()
	_build_feedback()
	on_actor_added(world.get("player"))
	world.get("player").footstep.connect(_on_footstep)
	world.get("player").auto_approach_started.connect(_on_approach)


func _layer(node_name: String, z: int) -> Node2D:
	var node: Node2D = Node2D.new()
	node.name = node_name
	node.z_as_relative = false
	node.z_index = z
	world.add_child(node)
	return node


func _tex(kind: String) -> Texture2D:
	var path: String = "res://assets/scenes/fx/fx_%s.png" % kind
	return load(path) as Texture2D if ResourceLoader.exists(path) else FALLBACK.texture(kind)


func _sprite(parent: Node, node_name: String, texture: Texture2D, rect: Rect2, shader: Shader = null) -> Sprite2D:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = node_name
	sprite.texture = texture
	sprite.centered = false
	sprite.position = rect.position
	sprite.scale = rect.size / texture.get_size()
	if shader != null:
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = shader
		sprite.material = mat
	parent.add_child(sprite)
	return sprite


func _resolve_ref(section: String) -> Array:
	var table: Dictionary = config.get(section, {})
	var value: Variant = table.get(String(world.get("world_kind")), [])
	if value is String and String(value).begins_with("@"):
		value = table.get(String(value).trim_prefix("@"), [])
	return value if value is Array else []


func _build_cutaway() -> void:
	var rules: Dictionary = GameConfig.get_section("cutaway_occlusion")
	var regions: Array = rules.get("scenes", {}).get(String(world.get("world_kind")), [])
	if not bool(rules.get("enabled", false)) or regions.is_empty():
		return
	var layer: Node2D = _layer("CutawayOcclusionLayer", int(rules.get("z_index", 1320)))
	for entry: Array in regions:
		var rect: Rect2 = Rect2(float(entry[0]),float(entry[1]),float(entry[2]),float(entry[3]))
		var sprite: Sprite2D = Sprite2D.new()
		sprite.name = "Occluder_%d" % layer.get_child_count()
		sprite.centered = false
		sprite.position = rect.position
		sprite.set_meta("source_rect", rect)
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = preload("res://shaders/cutaway_occluder.gdshader")
		mat.set_shader_parameter("feather_px", float(rules.get("feather_px", 2)))
		mat.set_shader_parameter("uv_rect", Vector4(rect.position.x/3024.0, rect.position.y/1296.0, rect.end.x/3024.0, rect.end.y/1296.0))
		sprite.material = mat
		layer.add_child(sprite)


func _update_cutaway(night: bool, transition: bool) -> void:
	var layer: Node2D = world.get_node_or_null("CutawayOcclusionLayer") as Node2D
	if layer == null:
		return
	var old_grade: Color = layer.get_child(0).modulate if layer.get_child_count() > 0 else Color.WHITE
	if transition:
		var old: Node = world.get_node_or_null("CutawayCrossfadeSnapshot")
		if old != null:
			world.remove_child(old)
			old.queue_free()
		var snapshot: Node2D = layer.duplicate() as Node2D
		snapshot.name = "CutawayCrossfadeSnapshot"
		snapshot.z_index = layer.z_index + 1
		world.add_child(snapshot)
		var fade: Tween = create_tween().bind_node(snapshot)
		fade.tween_property(snapshot,"modulate:a",0.0,float(config.get("time_crossfade_sec",0.45)))
		fade.tween_callback(snapshot.queue_free)
	var source: Sprite2D = world.get_node("BackgroundNight" if night else "BackgroundDay") as Sprite2D
	for sprite: Sprite2D in layer.get_children():
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = source.texture
		atlas.region = sprite.get_meta("source_rect")
		atlas.filter_clip = true
		sprite.texture = atlas
		sprite.modulate = Color.WHITE if night else grade_color()
		# Match the basemap snapshot's incoming/outgoing grading during crossfade.
	if transition:
		var bg_snapshot: Sprite2D = world.get_node_or_null("TimeCrossfadeSnapshot") as Sprite2D
		if bg_snapshot != null:
			bg_snapshot.self_modulate = old_grade


func _build_lighting() -> void:
	var kind: String = String(world.get("world_kind"))
	var sunlight: Dictionary = config.get("sunlight", {}).get(kind, {})
	var front: Node = world.get_node("LightingFXFront")
	var back: Node = world.get_node("LightingFXBack")
	for beam: Array in sunlight.get("beams", []):
		var sprite: Sprite2D = _sprite(front, "Sunbeam_%d" % front.get_child_count(), _tex("sunbeam_wedge"), Rect2(float(beam[0]), float(beam[1]), float(beam[2]), float(beam[3])), preload("res://shaders/world_sunbeam_sway.gdshader"))
		sprite.rotation_degrees = float(beam[4])
		sprite.set_meta("sunlit", true)
	var leaf: Array = sunlight.get("leaf_rect", [])
	if leaf.size() == 4:
		var sprite: Sprite2D = _sprite(back, "LeafShadow", _tex("dappled_leaf_mask"), Rect2(float(leaf[0]),float(leaf[1]),float(leaf[2]),float(leaf[3])), preload("res://shaders/world_leaf_shadow.gdshader"))
		sprite.set_meta("sunlit", true)
	var dust_rect: Array = sunlight.get("dust_rect", [])
	if dust_rect.size() == 4:
		var dust: CPUParticles2D = CPUParticles2D.new()
		dust.name = "SunlitDust"
		dust.amount = 24
		dust.lifetime = 6.0
		dust.position = Vector2(float(dust_rect[0])+float(dust_rect[2])*0.5, float(dust_rect[1])+float(dust_rect[3])*0.5)
		dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		dust.emission_rect_extents = Vector2(float(dust_rect[2]),float(dust_rect[3]))*0.5
		dust.gravity = Vector2(0,-4)
		dust.initial_velocity_min = 6
		dust.initial_velocity_max = 14
		dust.color = Color(1,0.886,0.659,0.45)
		dust.texture = _tex("dust_mote")
		dust.scale_amount_min = 1.5/float(dust.texture.get_width())
		dust.scale_amount_max = 3.5/float(dust.texture.get_width())
		dust.set_meta("sunlit", true)
		front.add_child(dust)
	for zone: Dictionary in _resolve_ref("light_zones"):
		var lamp: Array = zone["lamp"]
		var halo_scale: float = float(zone.get("halo_scale", 1))
		var halo_rect: Rect2 = Rect2(Vector2(float(lamp[0]), float(lamp[1])) - Vector2.ONE * 256.0 * halo_scale, Vector2.ONE * 512.0 * halo_scale)
		var halo: Sprite2D = _sprite(front, "LampHalo_" + String(zone["id"]), _tex("tungsten_halo"), halo_rect, preload("res://shaders/world_lamp_flicker.gdshader"))
		halo.set_meta("slots", zone.get("slots", []))
		var mat: ShaderMaterial = halo.material as ShaderMaterial
		mat.set_shader_parameter("glow_color", Color(String(zone["color"])))
		mat.set_shader_parameter("base_intensity", float(zone.get("intensity", 0.5)))
		mat.set_shader_parameter("flicker_amount", float(zone.get("flicker", 0.06)))
		mat.set_shader_parameter("dropout", float(zone.get("dropout", 0)))
		mat.set_shader_parameter("blink_hz", float(zone.get("blink_hz", 0)))
		mat.set_shader_parameter("blink_floor", float(zone.get("blink_floor", 0.22)))
		mat.set_shader_parameter("downward_bias", float(zone.get("downward_bias", 0.0)))
		var clip_arr: Array = zone.get("clip_rect", [])
		if clip_arr.size() == 4:
			var uv_bounds: Vector4 = Vector4(
				(float(clip_arr[0]) - halo_rect.position.x) / halo_rect.size.x,
				(float(clip_arr[1]) - halo_rect.position.y) / halo_rect.size.y,
				(float(clip_arr[2]) - halo_rect.position.x) / halo_rect.size.x,
				(float(clip_arr[3]) - halo_rect.position.y) / halo_rect.size.y
			)
			mat.set_shader_parameter("clip_uv_bounds", uv_bounds)
		var phase: float = float(zone.get("phase", float(posmod(String(zone["id"]).hash(), 1000)) / 1000.0))
		mat.set_shader_parameter("seed", phase)
	if not kind in config.get("rain",{}).get("outdoor",[]):
		_sprite(back, "IndoorVignette", FALLBACK.texture("vignette"), Rect2(0,0,3024,1296))


func _build_basemap_patches() -> void:
	var patch_layer: Node2D = world.get_node_or_null("BasemapPatchLayer") as Node2D
	if patch_layer == null:
		return
	for entry: Dictionary in _resolve_ref("basemap_patches"):
		var rect_arr: Array = entry.get("rect", [])
		if rect_arr.size() != 4:
			continue
		var sprite: Sprite2D = Sprite2D.new()
		sprite.name = String(entry.get("id", "Patch_%d" % patch_layer.get_child_count()))
		sprite.centered = false
		sprite.position = Vector2(float(rect_arr[0]), float(rect_arr[1]))
		sprite.set_meta("day_path", String(entry.get("day", "")))
		sprite.set_meta("night_path", String(entry.get("night", "")))
		sprite.set_meta("target_size", Vector2(float(rect_arr[2]), float(rect_arr[3])))
		patch_layer.add_child(sprite)


func _update_basemap_patches(night: bool, parent_snapshot: Sprite2D = null) -> void:
	var patch_layer: Node2D = world.get_node_or_null("BasemapPatchLayer") as Node2D
	if patch_layer == null:
		return
	for node: Node in patch_layer.get_children():
		var sprite: Sprite2D = node as Sprite2D
		if sprite == null:
			continue
		if parent_snapshot != null and sprite.visible and sprite.texture != null:
			var snap_patch: Sprite2D = Sprite2D.new()
			snap_patch.name = sprite.name + "_Snapshot"
			snap_patch.centered = false
			snap_patch.texture = sprite.texture
			snap_patch.position = sprite.position
			snap_patch.scale = sprite.scale
			parent_snapshot.add_child(snap_patch)
		var path: String = String(sprite.get_meta("night_path" if night else "day_path", ""))
		if not path.is_empty() and ResourceLoader.exists(path):
			var tex: Texture2D = load(path) as Texture2D
			sprite.texture = tex
			var target_size: Vector2 = sprite.get_meta("target_size", tex.get_size()) as Vector2
			sprite.scale = target_size / tex.get_size()
			sprite.visible = true
		else:
			sprite.visible = false


func _update_foreground() -> void:
	var fg: Dictionary = config.get("foreground", {})
	var kind: String = String(world.get("world_kind"))
	if not kind in fg.get("outdoor_only", []):
		return
	var pattern: String = String(fg.get("textures",{}).get(kind,""))
	var path: String = pattern % ("night" if TimeSystem.is_night_slot() else "day") if pattern.contains("%s") else pattern
	var formal: bool = not path.is_empty() and ResourceLoader.exists(path)
	if not formal:
		if kind != "StreetResidentialA":
			var old: Node = world.get_node_or_null("ForegroundParallax")
			if old != null:
				world.remove_child(old)
				old.queue_free()
			return
		path = String(fg.get("fallback_street_a", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var layer: Node2D = world.get_node_or_null("ForegroundParallax") as Node2D
	if layer == null:
		layer = _layer("ForegroundParallax", 1400)
		var sprite: Sprite2D = Sprite2D.new()
		sprite.name = "ForegroundSprite"
		sprite.centered = false
		layer.add_child(sprite)
	var sprite: Sprite2D = layer.get_node("ForegroundSprite") as Sprite2D
	sprite.texture = load(path) as Texture2D
	sprite.scale = Vector2.ONE if formal else Vector2.ONE*1.125
	sprite.modulate = Color.WHITE
	if not formal and TimeSystem.is_night_slot():
		var tint: Array = GameConfig.get_section("startup").get("night_tint", [0.48,0.57,0.72,1])
		sprite.modulate = Color(float(tint[0]),float(tint[1]),float(tint[2]),float(tint[3]) if tint.size()>3 else 1.0)
	layer.set_meta("asset_mode", "formal" if formal else "legacy_1.125x")


func on_time_changed(_day: int, slot: int, night: bool, first: bool) -> void:
	if config.is_empty():
		return
	var crossfade_snapshot: Sprite2D = null
	if not first and night != night_applied:
		var old: Node = world.get_node_or_null("TimeCrossfadeSnapshot")
		if old != null:
			world.remove_child(old)
			old.queue_free()
		var source: Sprite2D = world.get_node("BackgroundNight" if night_applied else "BackgroundDay") as Sprite2D
		var snapshot: Sprite2D = Sprite2D.new()
		snapshot.name = "TimeCrossfadeSnapshot"
		snapshot.texture = source.texture
		snapshot.centered = source.centered
		snapshot.position = source.position
		snapshot.scale = source.scale
		snapshot.z_as_relative = false
		snapshot.z_index = -94
		world.add_child(snapshot)
		crossfade_snapshot = snapshot
		var fade: Tween = create_tween().bind_node(snapshot)
		fade.tween_property(snapshot,"modulate:a",0.0,float(config.get("time_crossfade_sec",0.45)))
		fade.tween_callback(snapshot.queue_free)
	_update_cutaway(night, not first and night != night_applied)
	night_applied = night
	var grade: Color = grade_color()
	var overlay: ColorRect = world.get_node("SlotGradeOverlay") as ColorRect
	overlay.color = grade
	overlay.visible = not night and not grade.is_equal_approx(Color.WHITE)
	_update_basemap_patches(night, crossfade_snapshot)
	_update_foreground()
	narrative.refresh(grade)
	weather.apply(world, TimeSystem.is_rain_day(), not weather.outdoor)
	var sunlight: Dictionary = config.get("sunlight",{}).get(String(world.get("world_kind")),{})
	for layer_name: String in ["LightingFXBack", "LightingFXFront"]:
		for node: CanvasItem in world.get_node(layer_name).get_children():
			if node.has_meta("sunlit"):
				node.visible = _includes(sunlight.get("slots",[]), slot) and not TimeSystem.is_rain_day()
				if node is CPUParticles2D:
					node.emitting = node.visible
			elif node.has_meta("slots"):
				node.visible = _includes(node.get_meta("slots"),slot)
			elif node.name == "IndoorVignette":
				node.visible = night
	sync_all_actors()
	world.get("player").apply_env_tint()
	update_frame(world.get("camera"))


func _includes(values: Array, value: int) -> bool:
	for entry: Variant in values:
		if int(entry) == value:
			return true
	return false


func grade_color() -> Color:
	var rgb: Array = config.get("slot_grade",{}).get(str(TimeSystem.current_slot),[1,1,1])
	return Color(float(rgb[0]),float(rgb[1]),float(rgb[2]))


func on_actor_added(node: Node) -> void:
	if not node.has_method("get_foot_y") or config.is_empty():
		return
	if not node.is_node_ready():
		if not node.ready.is_connected(_bind_actor.bind(node)):
			node.ready.connect(_bind_actor.bind(node), CONNECT_ONE_SHOT)
	else:
		_bind_actor(node)


func _bind_actor(node: Node) -> void:
	if not is_instance_valid(node) or node.has_meta("_visual_rig_bound"):
		return
	node.set_meta("_visual_rig_bound",true)
	var is_player: bool = node.has_node("AnimatedSprite2D")
	var sprite: Node2D = node.get_node("AnimatedSprite2D" if is_player else "AvatarSprite") as Node2D
	if is_player or bool(node.get("uses_idle_texture")):
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = ACTOR_SHADER
		var settings: Dictionary = config.get("character_shader",{})
		mat.set_shader_parameter("foot_local_y",float(settings.get("player_foot_local_y" if is_player else "npc_foot_local_y",190 if is_player else 364)))
		mat.set_shader_parameter("rim_width_px",float(settings.get("rim_width_px",6)))
		if not is_player:
			var random: RandomNumberGenerator = RandomNumberGenerator.new()
			random.seed = String(node.get("npc_id")).hash()
			var periods: Array = settings.get("breath_period_range",[2.8,3.6])
			mat.set_shader_parameter("breath_amp",float(settings.get("breath_amp",0.008)))
			mat.set_shader_parameter("breath_speed",TAU/random.randf_range(float(periods[0]),float(periods[1])))
			mat.set_shader_parameter("breath_phase",random.randf()*TAU)
		sprite.material = mat
	var reflection: Node2D
	if is_player:
		var animated: AnimatedSprite2D = AnimatedSprite2D.new()
		animated.sprite_frames = sprite.get("sprite_frames")
		reflection = animated
	else:
		var still: Sprite2D = Sprite2D.new()
		still.texture = sprite.get("texture")
		reflection = still
	reflection.name = "WetReflection"
	reflection.z_as_relative = false
	reflection.z_index = -45
	reflection.modulate = Color(0.65,0.75,0.85,float(config.get("rain",{}).get("reflection_alpha",0.18)))
	var mirror: float = float(config.get("rain",{}).get("reflection_scale_y",-0.45))
	reflection.scale = sprite.scale * Vector2(1,mirror)
	reflection.position = Vector2(sprite.position.x,-24.0 + (-24.0-sprite.position.y)*absf(mirror))
	reflection.hide()
	node.add_child(reflection)
	actors.append(node as Node2D)
	_sync_actor(node as Node2D)


func sync_all_actors() -> void:
	if config.is_empty():
		return
	on_actor_added(world.get("player"))
	for actor: Node in world.get_node("NpcAnchors").get_children():
		on_actor_added(actor)
	actors = actors.filter(func(actor: Node2D) -> bool: return is_instance_valid(actor) and actor.is_inside_tree() and not actor.is_queued_for_deletion())
	for actor: Node2D in actors:
		_sync_actor(actor)


func _sync_actor(actor: Node2D) -> void:
	var sprite: Node2D = actor.get_node("AnimatedSprite2D" if actor.has_node("AnimatedSprite2D") else "AvatarSprite") as Node2D
	var mat: ShaderMaterial = sprite.material as ShaderMaterial
	if mat != null:
		var strongest: float = 0.0
		var fill: float = 0.0
		var color: Color = Color.WHITE
		var direction: float = 1.0
		for zone: Dictionary in _resolve_ref("light_zones"):
			if not _includes(zone.get("slots",[]),TimeSystem.current_slot):
				continue
			var r: float = float(zone.get("radius",1))
			var weight: float = 1.0-smoothstep(r*0.35,r,absf(actor.position.x-float(zone.get("floor_x",0))))
			var strength: float = float(zone.get("rim",0))*weight
			if strength > strongest:
				strongest = strength
				fill = float(zone.get("fill",0))*weight
				color = Color(String(zone.get("color","#ffffff")))
				direction = signf(float(zone["lamp"][0])-actor.position.x)*(-1 if bool(sprite.get("flip_h")) else 1)
		mat.set_shader_parameter("grade_tint",Color.WHITE if TimeSystem.is_night_slot() else grade_color())
		mat.set_shader_parameter("rim_strength",strongest)
		mat.set_shader_parameter("fill_strength",fill)
		mat.set_shader_parameter("rim_color",color)
		mat.set_shader_parameter("rim_dir",direction)
	var reflection: Node2D = actor.get_node("WetReflection") as Node2D
	reflection.visible = false
	if TimeSystem.is_rain_day() and weather.outdoor:
		for puddle: Rect2 in weather.puddle_rects:
			if puddle.has_point(Vector2(actor.position.x,float(actor.call("get_foot_y"))-world.global_position.y)):
				reflection.visible = true
	reflection.set("flip_h",sprite.get("flip_h"))
	if sprite is AnimatedSprite2D:
		reflection.set("animation",sprite.animation)
		reflection.set("frame",sprite.frame)


func update_frame(camera: Camera2D) -> void:
	if config.is_empty():
		return
	var fg: Node2D = world.get_node_or_null("ForegroundParallax") as Node2D
	if fg != null:
		var sprite: Sprite2D = fg.get_node("ForegroundSprite") as Sprite2D
		var display: Vector2 = sprite.texture.get_size()*sprite.scale
		var def: Dictionary = config.get("foreground",{})
		fg.position = Vector2(-(camera.position.x-float(def.get("camera_center_x",1512)))*(float(def.get("factor",1.18))-1)-(display.x-3024)*0.5, -(display.y-1296)*0.5)
	actors = actors.filter(func(actor: Node2D) -> bool: return is_instance_valid(actor) and actor.is_inside_tree() and not actor.is_queued_for_deletion())
	for actor: Node2D in actors:
		_sync_actor(actor)


func set_closeup(active: bool) -> void:
	var fg: Node2D = world.get_node_or_null("ForegroundParallax") as Node2D
	if fg == null:
		return
	if foreground_tween != null:
		foreground_tween.kill()
	foreground_tween = create_tween().bind_node(fg)
	foreground_tween.tween_property(fg,"modulate:a",0.0 if active else 1.0,float(config.get("foreground",{}).get("closeup_fade_sec",0.25)))


func refresh_narrative() -> void:
	if narrative != null:
		narrative.refresh(grade_color())


func _build_feedback() -> void:
	var pool: Node2D = Node2D.new()
	pool.name = "FootstepPool"
	world.get_node("GroundFeedbackLayer").add_child(pool)
	for index: int in range(4):
		var dust: CPUParticles2D = CPUParticles2D.new()
		dust.name = "Footstep_%d" % index
		dust.emitting = false
		dust.one_shot = true
		dust.explosiveness = 1.0
		dust.amount = 7
		dust.lifetime = 0.35
		dust.direction = Vector2(0,-1)
		dust.spread = 70
		dust.initial_velocity_min = 15
		dust.initial_velocity_max = 55
		dust.gravity = Vector2(0,85)
		dust.scale_amount_min = 0.12
		dust.scale_amount_max = 0.3
		dust.texture = _tex("dust_mote")
		var fade: Gradient = Gradient.new()
		fade.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
		dust.color_ramp = fade
		pool.add_child(dust)


func _on_footstep(foot: Vector2) -> void:
	var shadow: Node = world.get("player").get_node_or_null("GroundContactShadow")
	if shadow != null:
		var widths: Array = config.get("footsteps",{}).get("shadow_width_pulse",[76,66])
		shadow.call("pulse",float(widths[0]),float(widths[1]),0.12)
	if not weather.outdoor:
		return
	var pool: Node = world.get_node("GroundFeedbackLayer/FootstepPool")
	var particle: CPUParticles2D = pool.get_child(pool_index%4) as CPUParticles2D
	pool_index += 1
	particle.position = world.to_local(foot)
	var rain: bool = TimeSystem.is_rain_day()
	var settings: Dictionary = config.get("footsteps",{})
	particle.color = Color(String(settings.get("splash_color" if rain else "dust_color","#cbb89a")))
	particle.color.a = float(settings.get("splash_alpha" if rain else "dust_alpha",0.35))
	particle.restart()
	particle.emitting = true


func _on_approach(target: Vector2) -> void:
	var ring: Node2D
	var path: String = String(config.get("prompts",{}).get("chalk_ring",""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var sprite: Sprite2D = Sprite2D.new()
		sprite.texture = load(path) as Texture2D
		sprite.scale = Vector2(96,48)/sprite.texture.get_size()
		ring = sprite
	else:
		ring = MARK.new()
		ring.set("kind","ring")
	ring.name = "ChalkRing"
	ring.position = world.to_local(target)+Vector2(0,-24)
	ring.modulate.a = 0.9
	ring.scale *= 1.25
	world.get_node("GroundFeedbackLayer").add_child(ring)
	var tween: Tween = create_tween().bind_node(ring).set_parallel(true)
	var duration: float = float(config.get("prompts",{}).get("chalk_ring_sec",0.35))
	tween.tween_property(ring,"scale",ring.scale*(0.85/1.25),duration)
	tween.tween_property(ring,"modulate:a",0.0,duration)
	tween.chain().tween_callback(ring.queue_free)
