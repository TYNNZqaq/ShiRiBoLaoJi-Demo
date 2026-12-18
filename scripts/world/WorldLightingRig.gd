extends Node
## One writer for the sample worlds. No gameplay or save ownership.
const Runtime = preload("res://scripts/world/WorldLightingRuntime.gd")
var particles = preload("res://scripts/world/WorldLightParticlesRig.gd").new()
var visual
var world
var opts: Dictionary
var sample: Dictionary
var rooms: Dictionary
var zones: Array
var kind: String
var active := false
var light_clock := 0.0
var quality := "medium"
var reduce_flicker := false
var locked := false
var _reduction := 0.0
var _live_lights := {}
var windows: Array[ColorRect] = []
var _last_monitor := "uninitialized"
var body: Sprite2D
var led: Sprite2D
var indicator: Dictionary
var copies := {}
var disabled_lights: Array = []
var passes := preload("res://scripts/world/SampleLightPasses.gd").new()

func build(parent: Node, settings: Dictionary) -> void:
	name = "WorldLightingRig"
	process_priority = 100
	visual = parent
	world = parent.world
	opts = settings
	kind = world.world_kind
	sample = settings.samples[kind]
	zones = parent._light_zones().duplicate(true)
	var layout = opts.room_zones.get(kind,{})
	if layout is String: layout = opts.room_zones.get(layout.trim_prefix("@"),{})
	rooms = layout
	quality = settings.quality
	reduce_flicker = settings.reduce_flicker
	for z in zones:
		z.fixture = sample.fixtures.get(z.id, opts.global_fallback.fixture_type)
		var overrides: Dictionary = z.get("inherit", {})
		z.inherit = opts.fixture_defaults.get(z.fixture, opts.global_fallback).inherit.duplicate()
		z.inherit.merge(overrides, true)
		z.halo = world.get_node("LightingFXFront/LampHalo_"+z.id)
		z.phase = float(z.get("phase",posmod(String(z.id).hash(),1000)/1000.0))
		z.lamp_pos = Vector2(z.lamp[0], z.lamp[1])
		z.rgb = Color(z.color)
		z.room = room_at(z.lamp_pos)
		_build_pool(z)
		z.halo.material.set_shader_parameter("streak_max",minf(0.22, opts.rail_streak_max))
		z.halo.material.set_shader_parameter("wall_bounds",_bounds(z.lamp_pos.x) if not visual.weather.outdoor else Vector2(0,3024))
		z.halo.material.set_shader_parameter("tube",z.fixture=="fluorescent_tube")
		z.halo.material.set_shader_parameter("mercury",z.fixture=="mercury_streetlamp")
		z.halo.material.set_shader_parameter("span",z.halo.texture.get_width()*z.halo.scale.x)
		z.halo.material.set_shader_parameter("cooler",z.fixture=="crt_bounce")
	for r in sample.get("windows",[]):
		var pane := ColorRect.new()
		pane.name = "ResidentWindow_"+str(windows.size())
		pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pane.position = Vector2(r[0],r[1])
		pane.size = Vector2(r[2],r[3])
		pane.material = ShaderMaterial.new()
		pane.material.shader = preload("res://shaders/resident_window.gdshader")
		world.get_node("LightingFXBack").add_child(pane)
		windows.append(pane)
	for info in opts.narrative_indicators.values():
		if info.world_kind != kind or kind in info.get("forbid_world_kinds",[]): continue
		if info.kind != "monitor_camera_led" : continue
		indicator = info
		led = Sprite2D.new()
		led.name = "MonitorLED"
		var tex := GradientTexture2D.new()
		tex.width = 32
		tex.height = 32
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5,0.5)
		tex.fill_to = Vector2(1,0.5)
		tex.gradient = Gradient.new()
		tex.gradient.offsets = PackedFloat32Array([0.0,0.48,1.0])
		tex.gradient.colors = PackedColorArray([Color.WHITE,Color.WHITE,Color(1,1,1,0)])
		led.texture = tex
		led.scale = Vector2.ONE * info.led_radius_px / 16.0
		led.position = Vector2(info.led_pos[0],info.led_pos[1])
		if info.requires_body_asset and kind=="StairwellA":
			body = Sprite2D.new()
			body.name = "MonitorCameraBody"
			body.position = Vector2(info.body_pos[0],info.body_pos[1])
			body.z_as_relative = false
			body.z_index = -85
			body.texture = camera_texture(info.body_asset)
			var layer := Node2D.new()
			layer.name = "MonitorNarrativeLayer"
			layer.z_as_relative = false
			layer.z_index = -85
			world.add_child(layer)
			layer.add_child(body)
			layer.add_child(led)
		else: world.add_child(led)
		led.z_as_relative = false
		led.z_index = -84
		break
	add_child(passes)
	passes.build(self)
	add_child(particles)
	particles.build(self)
	Runtime.attach(_settings_changed,opts)
	refresh()

func camera_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path,"Texture2D"): return load(path)
	var img := Image.create(128,96,false,Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(13,17,9,58),Color("50463b"))
	img.fill_rect(Rect2i(16,68,55,7),Color("494032"))
	img.fill_rect(Rect2i(62,48,8,25),Color("494032"))
	img.fill_rect(Rect2i(29,24,78,35),Color("978e7b"))
	img.fill_rect(Rect2i(89,25,24,34),Color("292724"))
	img.fill_rect(Rect2i(96,32,15,17),Color("121417"))
	return ImageTexture.create_from_image(img)

func set_quality(value: String) -> void:
	Runtime.set_quality(value)

func set_reduce_flicker(value: bool) -> void:
	Runtime.set_reduce_flicker(value)

func _settings_changed(q: String, reduced: bool) -> void:
	quality=q
	reduce_flicker=reduced
	particles.sync()

func room_at(point: Vector2) -> String:
	for room in rooms.get("rooms",[]):
		if room.has("rect"):
			var r: Array = room.rect
			if Rect2(r[0],r[1],r[2],r[3]).has_point(point): return room.id
		elif point.x >= room.x[0] and point.x < room.x[1]:
			return room.id
	return ""

func room_weight(x: float, room: String) -> float:
	if room.is_empty():
		return 1.0
	for door in rooms.get("doorways",[]):
		var dx: float = x - door.x
		if absf(dx) <= door.half_width and room in door.between:
			var f := smoothstep(-door.half_width,door.half_width,dx)
			return f if door.between[1] == room else 1.0-f
	return float(room == room_at(Vector2(x,sample.ground)))

func refresh() -> void:
	if not is_inside_tree() or not visual: return
	active = true
	var base: Texture2D = world.get_node("BackgroundNight" if TimeSystem.is_night_slot() else "BackgroundDay").texture
	for z in zones:
		z.halo.material.set_shader_parameter("night_map",base)
	for pane in windows: pane.visible=TimeSystem.is_night_slot()
	_sync_monitor()
	_update_lights()
	particles.sync()
	passes.render_frame()
	if not active:
		_set_split_clock(-1.0)
		for z in zones:
			z.pool.hide()
			z.halo.material.set_shader_parameter("live_factor",-1.0)
		for actor in visual.actors:
			if is_instance_valid(actor):
				var foot = actor.get_node_or_null("GroundContactShadow")
				if foot: foot.set_cast(0,0)

func _sync_monitor() -> void:
	# Poll the shared resolver once per frame, including load/reset/GM writes.
	var state: String = visual.narrative.resolve_state(visual.narrative.definitions.monitor)
	if body: body.modulate = Color(.55,.53,.49) if TimeSystem.is_night_slot() else visual.grade_color()
	if led:
		var info := indicator
		led.visible = state != "broken"
		led.modulate = Color(info.led_color, info.steady_alpha_night if TimeSystem.is_night_slot() else info.steady_alpha_day)
	if state != _last_monitor and kind == "ZhiyongHome":
		visual.refresh_narrative()
	_last_monitor = state

func _process(delta: float) -> void:
	if not locked and not (opts.freeze_on_modal and UIManager.has_modal()):
		light_clock += delta
	_reduction = move_toward(_reduction,float(reduce_flicker),delta/0.25)
	_sync_monitor()
	if not active:
		return
	_update_lights()
	_set_split_clock(light_clock)
	particles.sync()
	passes.render_frame()
	for actor in visual.actors:
		if is_instance_valid(actor) and actor.is_inside_tree() and not actor.is_queued_for_deletion():
			visual._sync_actor(actor,true)
	_dispatch()

func _set_split_clock(t: float) -> void:
	for sprite in world.get_node("SplitDepthLayer").get_children():
		if sprite.has_meta("entry") and sprite.get_meta("entry").mode in ["sway","crt_glow"]:
			sprite.material.set_shader_parameter("light_clock",t)
			if sprite.get_meta("entry").mode=="crt_glow":
				sprite.material.set_shader_parameter("pulse_weight",1.0-_reduction if t>=0 else 1.0)

func _update_lights() -> void:
	_live_lights.clear()
	for z in zones:
		if not active or not visual._includes(z.slots,TimeSystem.current_slot) or z.id in disabled_lights:
			continue
		var wave := 1.0
		if z.fixture=="unstable_corridor":
			var dip := absf(fposmod(light_clock+z.phase,8.4)-4.2)
			wave -= .36*(1.-smoothstep(.025,.17,dip))*(1.-_reduction)
		elif z.fixture in ["fluorescent_tube","mercury_streetlamp"]:
			wave = 1.
		elif z.fixture == "rail_signal":
			var t := fposmod(light_clock+z.phase,1.0)
			var pulse := smoothstep(0.0,0.06,t)*(1.0-smoothstep(0.4,0.62,t))
			wave = lerpf(lerpf(z.blink_floor,1.18,pulse),0.76-0.12*cos(TAU*(t-0.25)),_reduction)
		else:
			wave -= z.get("flicker",0.0)*(0.5+0.32*sin(light_clock*1.3+z.phase)+0.18*sin(light_clock*5.4+z.phase))*(1.0-_reduction)
		z.wave = wave
		_live_lights[z.id] = z

func bind_light(actor: Node2D, sprite, mat: ShaderMaterial) -> void:
	var tex: Texture2D
	if sprite is AnimatedSprite2D and sprite.sprite_frames and sprite.sprite_frames.has_animation(sprite.animation):
		tex = sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame)
	elif sprite is Sprite2D:
		tex = sprite.texture
	if not mat.has_meta("bound_frame") or mat.get_meta("bound_frame") != tex:
		var frame := Rect2(0,0,1,1)
		if tex is AtlasTexture and tex.atlas and tex.region.has_area():
			frame = Rect2(tex.region.position/tex.atlas.get_size(),tex.region.size/tex.atlas.get_size())
		mat.set_shader_parameter("frame_origin",frame.position)
		mat.set_shader_parameter("frame_size",frame.size)
		if tex: mat.set_meta("bound_frame",tex)
	if not mat.get_shader_parameter("managed"):
		mat.set_shader_parameter("managed",true)
		mat.set_shader_parameter("rim_width_px",4.5)
	if passes.leaf: passes.canopy(mat)
	mat.set_shader_parameter("light_clock",light_clock)
	mat.set_shader_parameter("grade_tint", Color.WHITE if TimeSystem.is_night_slot() else visual.grade_color())
	var x := actor.position.x
	var first: Dictionary
	var second: Dictionary
	var w1 := 0.0
	var w2 := 0.0
	for z in _live_lights.values():
		var w := (1.0-smoothstep(z.radius*0.35,z.radius,absf(x-z.floor_x)))*room_weight(x,z.room)
		if w<=0: continue
		if first.is_empty() or w*z.rim>w1*first.rim:
			second = first
			w2 = w1
			first = z
			w1 = w
		elif second.is_empty() or w*z.rim>w2*second.rim:
			second = z
			w2 = w
	var left := Vector3.ZERO
	var right := Vector3.ZERO
	var top := Vector3.ZERO
	var fill := Vector3.ZERO
	var bounce := Vector3.ZERO
	var shadow := Vector2.ZERO
	for i in 2:
		var z := first if i==0 else second
		if z.is_empty(): break
		var weight := w1 if i==0 else w2
		var rim: float = z.rim*weight
		var dx: float = z.lamp_pos.x-x
		var u := clampf(dx/(0.28*z.radius),-1,1)
		var tint := Vector3(z.rgb.r,z.rgb.g,z.rgb.b)*lerpf(1.0,z.wave,z.inherit.actor)
		var edge: Vector3 = tint*rim
		left += edge*maxf(-u,0)
		right += edge*maxf(u,0)
		top += edge*(1.0-absf(u))
		fill += tint*z.fill*weight
		if visual.weather.outdoor and z.fixture!="rail_signal":
			bounce += tint*0.105*(1.0-smoothstep(0,220,absf(x-z.floor_x)))
		shadow += Vector2(-clampf(dx/z.radius,-1,1),1)*rim
	mat.set_shader_parameter("rim_strength",0.0 if first.is_empty() else first.rim*w1)
	mat.set_shader_parameter("left_light",right if sprite.flip_h else left)
	mat.set_shader_parameter("right_light",left if sprite.flip_h else right)
	mat.set_shader_parameter("top_light",top)
	mat.set_shader_parameter("soft_fill",fill)
	mat.set_shader_parameter("ground_light",bounce)
	var foot := actor.get_node_or_null("GroundContactShadow")
	if foot:
		var indoor: bool = not visual.weather.outdoor
		var length_px := 0.0
		var opacity := 0.0
		if shadow.y>0.001:
			var a := shadow.x/shadow.y
			length_px = signf(a)*lerpf(15 if indoor else 35,45 if indoor else 100,absf(a))*smoothstep(0,0.18,absf(a))
			opacity = minf(0.22,shadow.y*0.65)
		elif sample.has("sun_lengths") and not TimeSystem.is_night_slot() and not TimeSystem.is_rain_day():
			var lengths: Array = sample.sun_lengths
			var slot := clampi(TimeSystem.current_slot,1,lengths.size())
			length_px = signf(sample.beam[2]-sample.beam[0])*lengths[slot-1]
			opacity = 0.15
		var limits := _bounds(x)
		foot.set_cast(clampf(length_px,limits.x-x,limits.y-x),opacity,not TimeSystem.is_night_slot())

func _bounds(x: float) -> Vector2:
	var pair := Vector2(0,3024)
	for boundary in sample.limits:
		if boundary<=x:
			pair.x = boundary
		else:
			pair.y = boundary
			break
	return pair

func _build_pool(z: Dictionary) -> void:
	var pool := ColorRect.new()
	pool.name = "GroundPool_"+z.id
	pool.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pool.size = Vector2(z.radius*1.85,154 if not visual.weather.outdoor else 208)
	if z.fixture=="crt_bounce": pool.size = Vector2(255,92)
	if z.fixture=="rail_signal": pool.size = Vector2(820,235)
	pool.position = Vector2(z.floor_x,sample.ground)-pool.size*0.5
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/sample_ground.gdshader")
	mat.set_shader_parameter("base_map",world.get_node("BackgroundNight").texture)
	mat.set_shader_parameter("tint",Vector3(z.rgb.r,z.rgb.g,z.rgb.b))
	mat.set_shader_parameter("guard",Vector2(opts.highlight_guard_range_srgb[0],opts.highlight_guard_range_srgb[1]))
	mat.set_shader_parameter("bounds",_bounds(z.floor_x))
	mat.set_shader_parameter("wet",z.fixture=="rail_signal")
	mat.set_shader_parameter("slant",(z.floor_x-z.lamp_pos.x)/pool.size.x)
	pool.material = mat
	pool.hide()
	world.get_node("LightingFXBack").add_child(pool)
	z.pool = pool

func _dispatch() -> void:
	for z in zones:
		var enabled := _live_lights.has(z.id)
		z.pool.visible = enabled and TimeSystem.is_night_slot()
		z.halo.material.set_shader_parameter("live_factor",z.wave if enabled else 0.0)
		if z.pool.visible:
			z.pool.material.set_shader_parameter("power",(0.12 if z.fixture=="rail_signal" else 0.29)*z.intensity*lerpf(1,z.wave,z.inherit.ground))

func _exit_tree() -> void:
	Runtime.detach(_settings_changed)
	active = false
	_live_lights.clear()
	zones.clear()
	visual = null
	world = null
	led = null
