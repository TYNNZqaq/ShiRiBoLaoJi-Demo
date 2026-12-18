extends Node
# All rects stay in world units until projected through the active camera.
var rig
var world
var leaf: Sprite2D
var wedges: Array[Sprite2D] = []
var beam: Sprite2D
var pass_rect: ColorRect
var beam_copy: BackBufferCopy
var mirror_copy: BackBufferCopy
var grade_copy: BackBufferCopy
var overlay_copy: BackBufferCopy
var modal_copies: Array[WeakRef] = []
var depth: float
var lift: float
var water: Sprite2D
var old_water: ShaderMaterial
var mirrors := []
var rays := []
var gain := 1.0
var leaf_rect := Vector4.ZERO
var use_leaf := false
var bypass := false
var last_region := {}

func _copy(label: String, depth: int) -> BackBufferCopy:
	var node := BackBufferCopy.new()
	node.name = label
	node.z_as_relative = false
	node.z_index = depth
	node.hide()
	world.add_child(node)
	return node

func build(host: Node) -> void:
	rig = host
	world = host.world
	grade_copy = _copy("RainGradeCopy",1405)
	if rig.sample.has("beam"):
		leaf = world.get_node_or_null("LightingFXBack/LeafShadow")
		if leaf:
			var l: Array = rig.sample.leaf
			leaf_rect = Vector4(l[0],l[1],l[2],l[3])
			leaf.position = Vector2(l[0],l[1])
			leaf.scale = Vector2(l[2],l[3])/leaf.texture.get_size()
		for key in ["beam","beam2"]:
			if not rig.sample.has(key): continue
			var b: Array = rig.sample[key]
			var wedge: Sprite2D = world.get_node("LightingFXFront/Sunbeam_"+str(rays.size()))
			wedges.append(wedge)
			rays.append(Vector4(b[0],b[1],b[2],b[3]))
			var path := Vector2(b[2]-b[0],b[3]-b[1])
			wedge.rotation = Vector2.DOWN.angle_to(path)
			wedge.scale = Vector2(600,path.length())/wedge.texture.get_size()
			wedge.position = Vector2(b[0],b[1])-Vector2(300,0).rotated(wedge.rotation)
			var clip: Array = rig.sample.get("clip",[0,0,3024,1296]).duplicate()
			if rig.sample.has("beam2"): clip[2 if key=="beam" else 0]=2060
			wedge.material.set_shader_parameter("clip_box",Vector4(clip[0],clip[1],clip[2],clip[3]))
		beam = wedges[0]
		beam_copy = _copy("RelightSourceCopy",-90)
		pass_rect = ColorRect.new()
		pass_rect.name = "ScopedRelightLayer"
		pass_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pass_rect.z_index = -89
		pass_rect.z_as_relative = false
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/scoped_relight.gdshader")
		mat.set_shader_parameter("guard",Vector2(rig.opts.highlight_guard_range_srgb[0],rig.opts.highlight_guard_range_srgb[1]))
		pass_rect.material = mat
		world.add_child(pass_rect)
		pass_rect.hide()
	if rig.opts.puddle_reflections.has(rig.kind):
		mirror_copy = _copy("PuddleBackBufferCopy",-52)
		water = world.get_node("PuddleLayer/Puddle_0")
		old_water = water.material
		for shader in [preload("res://shaders/sample_water_low.gdshader"),preload("res://shaders/sample_water_mirror.gdshader")]:
			var m := ShaderMaterial.new()
			m.shader = shader
			rig.visual.weather.configure_ripple(m)
			m.set_shader_parameter("water_size",water.texture.get_size()*water.scale)
			if not mirrors.is_empty():
				var pool: Dictionary = rig.opts.puddle_reflections[rig.kind][0]
				depth = pool.mirror_depth
				lift = pool.mirror_lift
				m.set_shader_parameter("mirror_lift",lift)
				m.set_shader_parameter("mirror_depth",depth)
				m.set_shader_parameter("window_band",Vector2(pool.window_band_y[0],pool.window_band_y[1]))
				m.set_shader_parameter("facade",world.get_node("BackgroundNight").texture)
			mirrors.append(m)

func _content_size() -> Vector2:
	var view := get_viewport()
	return (view.get_stretch_transform()*view.get_visible_rect()).size.round()

func _region(node: BackBufferCopy, draw: Rect2, source: Rect2, margin: Vector2, mat: ShaderMaterial) -> void:
	# The Compatibility canvas backend passes the raw rect to the GL copy.
	var xf: Transform2D = get_viewport().get_stretch_transform()*world.get_global_transform_with_canvas()
	var size := _content_size()
	var viewport := Rect2(Vector2.ZERO,size)
	var padded := Rect2(source.position-margin,source.size+margin*2.)
	var screen := (xf*padded).intersection(viewport)
	var a := screen.position.floor()
	var b := screen.end.ceil()
	var pixels := Rect2(a,b-a)
	node.visible = pixels.has_area() and (xf*draw).intersects(viewport)
	if not node.visible: return
	node.rect = pixels
	node.copy_mode = BackBufferCopy.COPY_MODE_RECT
	var lo := (a+Vector2.ONE*2.)/size
	var hi := (b-Vector2.ONE*2.)/size
	mat.set_shader_parameter("safe_rect",Vector4(lo.x,lo.y,hi.x,hi.y))
	rig.copies[node.name] = int(pixels.get_area())
	last_region = {"draw":str(draw),"source":str(source),"copy_px":str(pixels)}

func canopy(mat: ShaderMaterial) -> void:
	if not mat.has_meta("canopy_active") or mat.get_meta("canopy_active") != use_leaf:
		mat.set_meta("canopy_active",use_leaf)
		mat.set_shader_parameter("leaf_bounds",leaf_rect if use_leaf else Vector4.ZERO)
		if use_leaf:
			mat.set_shader_parameter("leaf_mask",leaf.texture)
			mat.set_shader_parameter("face_floor",rig.opts.face_shadow_min_mul)
	if use_leaf: mat.set_shader_parameter("leaf_time",rig.light_clock)

func _sun() -> void:
	var lit: bool = beam.visible
	use_leaf = lit and leaf!=null
	if leaf: canopy(leaf.material)
	use_leaf = use_leaf and rig.quality!="low"
	for wedge in wedges:
		wedge.material.set_shader_parameter("light_clock",rig.light_clock)
		wedge.material.set_shader_parameter("intensity",0.175 if rig.quality=="low" else 0.0)
	beam_copy.hide()
	pass_rect.hide()
	if not lit or rig.quality=="low" or bypass: return
	var bounds := Rect2()
	for ray in rays:
		var box := Rect2(Vector2(ray.x,ray.y),Vector2(ray.z-ray.x,ray.w-ray.y)).abs().grow_individual(370,0,370,0)
		bounds = box if not bounds.has_area() else bounds.merge(box)
	if rig.sample.has("clip"):
		var clip: Array = rig.sample.clip
		bounds = bounds.intersection(Rect2(clip[0],clip[1],clip[2]-clip[0],clip[3]-clip[1]))
		pass_rect.material.set_shader_parameter("wall",rig.sample.limits[1] if wedges.size()>1 else -1.)
	pass_rect.position = bounds.position
	pass_rect.size = bounds.size
	var mat: ShaderMaterial = pass_rect.material
	mat.set_shader_parameter("gain",gain)
	mat.set_shader_parameter("clock",rig.light_clock)
	mat.set_shader_parameter("ray_a",rays[0])
	mat.set_shader_parameter("ray_b",rays[1] if rays.size()>1 else Vector4.ZERO)
	mat.set_shader_parameter("taps",12 if rig.quality=="high" else 8)
	# Every upstream sample is inside the swept shaft plus its filter margin.
	_region(beam_copy,bounds,bounds,Vector2(6,4),mat)
	pass_rect.visible = beam_copy.visible

func _water() -> void:
	mirror_copy.hide()
	if not rig.active or not TimeSystem.is_rain_day() or not TimeSystem.is_night_slot():
		water.material = old_water
		return
	var mirrored: bool = rig.quality!="low"
	var mat: ShaderMaterial = mirrors[int(mirrored)]
	water.material = mat
	if mirrored:
		var draw := Rect2(water.position,water.texture.get_size()*water.scale)
		var source := Rect2(draw.position-Vector2(0,depth+lift),Vector2(draw.size.x,depth))
		_region(mirror_copy,draw,source,Vector2(32,18),mat)
		mat.set_shader_parameter("taps",5 if rig.quality=="high" else 3)
		if not mirror_copy.visible:
			mat = mirrors[0]
			water.material = mat
	mat.set_shader_parameter("clock",rig.light_clock)
	var i := 0
	for ref in rig.opts.puddle_reflections[rig.kind][0].reflections:
		var z: Dictionary = rig._live_lights.get(ref.light_id,{})
		var rgb := Vector3.ZERO
		if not z.is_empty():
			rgb = Vector3(z.rgb.r,z.rgb.g,z.rgb.b)*z.intensity*lerpf(1,z.wave,z.inherit.puddle)
		mat.set_shader_parameter("band"+str(i),Vector4(ref.reflection_x,ref.reflection_width,ref.reflection_length,ref.reflection_strength))
		mat.set_shader_parameter("lamp"+str(i),rgb)
		i += 1

func render_frame() -> void:
	rig.copies.clear()
	if beam: _sun()
	if water: _water()
	var earlier: bool = not rig.copies.is_empty()
	var rain: bool = world.get_node("RainOverlay/OutdoorRainTint").is_visible_in_tree()
	grade_copy.visible = rain and earlier
	grade_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	var area := int(_content_size().x*_content_size().y)
	if rain: rig.copies["RainGradeCopy" if earlier else "existing_rain"] = area
	if is_instance_valid(overlay_copy): overlay_copy.hide()
	if earlier and UIManager.has_modal() and not UIManager.overlay_stack.is_empty():
		var page: Control = UIManager.overlay_stack.back()
		if page.has_node("BlurDimBackdrop"):
			overlay_copy = page.get_node_or_null("LightingModalCopy")
			if not overlay_copy:
				overlay_copy = BackBufferCopy.new()
				overlay_copy.name = "LightingModalCopy"
				overlay_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
				for entry in modal_copies.duplicate():
					if not entry.get_ref(): modal_copies.erase(entry)
				modal_copies.append(weakref(overlay_copy))
				page.add_child(overlay_copy)
				page.move_child(overlay_copy,0)
			overlay_copy.show()
			rig.copies["modal"] = area

func _exit_tree() -> void:
	for entry in modal_copies:
		var node = entry.get_ref()
		if is_instance_valid(node): node.queue_free()
	modal_copies.clear()
	rig = null
	world = null
