extends Node

const FALLBACK: Script = preload("res://scripts/world/WorldFallbackTextures.gd")
var world: Node2D
var settings: Dictionary
var outdoor: bool
var puddle_rects: Array[Rect2] = []
var particles: Array[CPUParticles2D] = []
var windows: Array[Control] = []


func _tex(kind: String) -> Texture2D:
	var path: String = "res://assets/scenes/fx/fx_%s.png" % kind
	return load(path) as Texture2D if ResourceLoader.exists(path) else FALLBACK.texture(kind)


func build(target: Node2D, config: Dictionary) -> void:
	world = target
	settings = config.get("rain", {})
	outdoor = String(world.get("world_kind")) in settings.get("outdoor", [])
	var root: ColorRect = world.get_node("RainOverlay") as ColorRect
	root.color.a = 0.0
	var tint: ColorRect = ColorRect.new()
	tint.name = "OutdoorRainTint"
	tint.size = Vector2(3024, 1296)
	var c: Array = settings.get("outdoor_tint", [0.12, 0.2, 0.3, 0.28])
	tint.color = Color(float(c[0]), float(c[1]), float(c[2]), float(c[3]))
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint.z_as_relative = false
	tint.z_index = 1410
	var rain_grade := ShaderMaterial.new()
	rain_grade.shader = preload("res://shaders/world_rain_grade.gdshader")
	tint.material = rain_grade
	root.add_child(tint)
	if outdoor:
		for key: String in ["far", "near"]:
			var def: Dictionary = settings.get(key, {})
			var rain: CPUParticles2D = _rain(def, Vector2(1512, -160), Vector2(1760, 5))
			rain.name = "RainFar" if key == "far" else "RainNear"
			rain.z_as_relative = false
			rain.z_index = int(config.get("z", {}).get("rain_"+key, -60 if key == "far" else 1420))
			root.add_child(rain)
			particles.append(rain)
		var index: int = 0
		for eave: Array in settings.get("eaves", {}).get(String(world.get("world_kind")), []):
			var drip: CPUParticles2D = _rain({"amount": 24, "lifetime": 0.5, "speed": [240, 480], "alpha": 0.4}, Vector2((float(eave[0])+float(eave[2]))*0.5, float(eave[1])), Vector2(absf(float(eave[2])-float(eave[0]))*0.5, 2))
			drip.name = "EaveDrips_%d" % index
			drip.z_as_relative = false
			drip.z_index = 1420
			root.add_child(drip)
			particles.append(drip)
			index += 1
	else:
		for rect: Array in settings.get("windows", {}).get(String(world.get("world_kind")), []):
			var clip: Control = Control.new()
			clip.name = "WindowRainClip_%d" % windows.size()
			clip.position = Vector2(float(rect[0]), float(rect[1]))
			clip.size = Vector2(float(rect[2]), float(rect[3]))
			clip.clip_contents = true
			clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			clip.z_as_relative = false
			clip.z_index = -88
			root.add_child(clip)
			windows.append(clip)
			var sky: TextureRect = TextureRect.new()
			var tex: GradientTexture2D = GradientTexture2D.new()
			var grad: Gradient = Gradient.new()
			grad.colors = PackedColorArray([Color(0.50,0.61,0.71,0.35), Color(0.50,0.61,0.71,0)])
			tex.gradient = grad
			tex.fill_from = Vector2(0,0)
			tex.fill_to = Vector2(0,1)
			sky.texture = tex
			sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sky.size = clip.size
			sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
			clip.add_child(sky)
			var rain: CPUParticles2D = _rain({"amount":18, "lifetime":0.7, "speed":[500,700], "alpha":0.32}, Vector2(clip.size.x*0.5,-60), Vector2(clip.size.x*0.5,2))
			clip.add_child(rain)
			particles.append(rain)
	var puddle_layer: Node2D = world.get_node("PuddleLayer") as Node2D
	for rect: Array in settings.get("puddles", {}).get(String(world.get("world_kind")), []):
		var puddle: Sprite2D = Sprite2D.new()
		puddle.name = "Puddle_%d" % puddle_rects.size()
		puddle.centered = false
		var mask := "res://assets/visual_polish/fx/fx_puddle_wet_mask.png"
		puddle.texture = load(mask) if ResourceLoader.exists(mask) else _tex("tungsten_halo")
		puddle.position = Vector2(float(rect[0]),float(rect[1]))
		var size: Vector2 = Vector2(float(rect[2]),float(rect[3]))
		puddle.scale = size / puddle.texture.get_size()
		puddle_rects.append(Rect2(puddle.position,size))
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = preload("res://shaders/world_puddle_ripple.gdshader")
		var color: Color = Color("9fb7cc")
		var slots: Array = []
		for zone: Dictionary in config.get("light_zones", {}).get(String(world.get("world_kind")), []):
			if String(zone.get("id", "")) == String(rect[4]):
				color = Color(String(zone["color"]))
				slots = zone.get("slots", [])
		mat.set_shader_parameter("glow_color", color)
		puddle.set_meta("slots", slots)
		configure_ripple(mat)
		puddle.material = mat
		puddle_layer.add_child(puddle)


func configure_ripple(mat: ShaderMaterial, path: String = "res://assets/scenes/fx/fx_puddle_ripple_ring.png") -> void:
	var formal: bool = not path.is_empty() and ResourceLoader.exists(path)
	mat.set_shader_parameter("use_ripple_texture", formal)
	if formal:
		mat.set_shader_parameter("ripple_texture", load(path) as Texture2D)


func _rain(def: Dictionary, pos: Vector2, extents: Vector2) -> CPUParticles2D:
	var rain: CPUParticles2D = CPUParticles2D.new()
	rain.position = pos
	rain.emitting = false
	rain.amount = int(def.get("amount", 18))
	rain.lifetime = float(def.get("lifetime", 0.7))
	rain.preprocess = rain.lifetime
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = extents
	rain.direction = Vector2.DOWN.rotated(deg_to_rad(float(def.get("angle_deg",-14.0))))
	rain.spread = 3.0
	rain.gravity = Vector2(0, 260)
	var speed: Array = def.get("speed", [500,700])
	rain.initial_velocity_min = float(speed[0])
	rain.initial_velocity_max = float(speed[1])
	rain.scale_amount_min = float(def.get("scale", 1.0)) * 0.4
	rain.scale_amount_max = float(def.get("scale", 1.0)) * 0.6
	rain.texture = _tex("rain_streak")
	rain.color = Color(0.66,0.76,0.84,float(def.get("alpha",0.32)))
	return rain


func apply(_target: Node2D, rain: bool, indoor: bool) -> void:
	var tint := world.get_node("RainOverlay/OutdoorRainTint") as ColorRect
	tint.visible = rain and not indoor
	tint.material.set_shader_parameter("desaturation", 0.0 if TimeSystem.is_night_slot() else 0.24)
	for particle: CPUParticles2D in particles:
		particle.visible = rain
		particle.emitting = rain
	for clip: Control in windows:
		clip.visible = rain
	world.get_node("PuddleLayer").visible = rain and not indoor
	for puddle: Sprite2D in world.get_node("PuddleLayer").get_children():
		var lit := false
		for slot: Variant in puddle.get_meta("slots", []):
			if int(slot) == TimeSystem.current_slot:
				lit = true
		puddle.material.set_shader_parameter("lamp_reflect_strength", 0.48 if rain and lit and TimeSystem.is_night_slot() else 0.0)
