extends Node
const Assets = preload("res://scripts/world/WorldLightingAssets.gd")
const CAPS = {"high":160,"medium":100,"low":45}
var assets = Assets.new()
var rig
var groups := {}
var layers := {}
var counts := {}
var total := 0
var sun
var wrap: ColorRect
var next_flash := 0.0
var start := -100.0
var flash := 0.0
var rng := RandomNumberGenerator.new()
var tail := -1.0
var tail_alpha := 0.0
var storm := false
var profile := ""
var indoor := false

func build(host) -> void:
	name = "WorldLightParticlesRig"
	rig = host
	indoor = not rig.visual.weather.outdoor
	assets.reload(rig.opts.texture_overrides)
	rng.seed = int(rig.opts.thunder_seed)
	sun = rig.world.get_node_or_null("LightingFXFront/SunlitDust")
	for key in {"LightParticlesFront":1362,"LightParticlesBack":-82,"RainCones":1364,"RoadGlints":-38}:
		var layer := Node2D.new()
		layer.name = key
		layer.z_as_relative = false
		layer.z_index = {"LightParticlesFront":1362,"LightParticlesBack":-82,"RainCones":1364,"RoadGlints":-38}[key]
		rig.world.add_child(layer)
		layers[key] = layer
	wrap = ColorRect.new()
	wrap.name = "AtmosphereLightWrap"
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.size = Vector2(3024,1296)
	wrap.z_as_relative = false
	wrap.z_index = -87 if indoor else 1385
	# The stair entrance is painted on the cutaway itself (z=1320).
	# Limit its reflection to the outer lip, far outside the walkable area.
	if indoor and rig.kind.begins_with("Stairwell"):
		wrap.z_index = 1321
	wrap.material = ShaderMaterial.new()
	wrap.material.shader = preload("res://shaders/atmosphere_wrap.gdshader")
	wrap.material.set_shader_parameter("indoor",indoor)
	# Replace only the old rectangular sky wash. Keep the rain emitters and clips.
	for clip in rig.visual.weather.windows:
		for child in clip.get_children():
			if child is TextureRect: child.hide()
	var windows: Array = rig.opts.indoor_thunder_windows.get(rig.kind,[])
	# Clockwise glass panes in canvas coordinates, behind actors and props.
	var edges := PackedVector4Array()
	edges.resize(16)
	for i in mini(8,windows.size()):
		var r: Array = windows[i]
		if r.size()==4:
			r=[r[0],r[1],r[0]+r[2],r[1],r[0]+r[2],r[1]+r[3],r[0],r[1]+r[3]]
		edges[i*2]=Vector4(r[0],r[1],r[2],r[3])
		edges[i*2+1]=Vector4(r[4],r[5],r[6],r[7])
	wrap.material.set_shader_parameter("panes",edges)
	wrap.material.set_shader_parameter("pane_count",mini(8,windows.size()))
	wrap.material.set_shader_parameter("entry_edge",rig.kind.begins_with("Stairwell"))
	rig.world.add_child(wrap)

func reload_textures(overrides: Dictionary) -> void:
	assets.reload(overrides)
	for g in groups.values():
		g.node.texture = assets.textures[g.slot]

func _allocate(key: String, requested: int, mode: int, point: Vector2, width: float, power: float, light := "", day := false) -> void:
	var n := mini(requested,mini(CAPS[rig.quality],rig.opts.particle_budgets[rig.quality].cap)-total)
	if n<=0: return
	if not groups.has(key):
		var p: CPUParticles2D = sun if key=="SunlitDust" else CPUParticles2D.new()
		if p!=sun:
			p.name = key
			var layer := "LightParticlesFront"
			if key.begins_with("Far"): layer="LightParticlesBack"
			if mode==4: layer="RainCones"
			if mode==5: layer="RoadGlints"
			layers[layer].add_child(p)
		# Static, fully populated quads. Only light_clock advances the vertex trajectories.
		p.local_coords = true
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_POINT
		p.initial_velocity_min = 0
		p.initial_velocity_max = 0
		p.gravity = Vector2.ZERO
		p.scale_amount_min = 1
		p.scale_amount_max = 1
		p.color = Color.WHITE
		p.explosiveness = 1
		p.lifetime = 1000
		p.speed_scale = 0.0001
		p.position = point
		var slot: String = ["dust_particle","fluff_particle","moth_sprite","dust_particle","dust_particle","dust_particle"][mode]
		p.texture = assets.textures[slot]
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/light_motes.gdshader")
		p.material = mat
		mat.set_shader_parameter("mode",mode)
		mat.set_shader_parameter("salt",float(posmod(key.hash(),973)))
		mat.set_shader_parameter("radius",width)
		var bounds := Vector4(0,0,3024,1296)
		if indoor:
			var walls: Vector2 = rig._bounds(rig.sample.beam2[0] if day and rig.sample.has("beam2") and key.begins_with("Far") else point.x)
			var y: Array = rig.opts.particle_room_y
			bounds = Vector4(walls.x+28,y[0],walls.y-28,y[1])
			if day and rig.sample.has("clip"):
				var clip: Array = rig.sample.clip
				bounds = Vector4(maxf(bounds.x,clip[0]),clip[1],minf(bounds.z,clip[2]),clip[3])
		mat.set_shader_parameter("bounds",bounds)
		if day:
			var b: Array = rig.sample.get("beam2",rig.sample.beam) if key.begins_with("Far") else rig.sample.beam
			mat.set_shader_parameter("beam",Vector4(b[0],b[1],b[2],b[3]))
		groups[key] = {"node":p,"slot":slot,"light":light,"mode":mode}
	var g: Dictionary = groups[key]
	g.power = power
	var emitter: CPUParticles2D = g.node
	if emitter.amount!=n: emitter.amount=n
	emitter.visible=true
	if not emitter.emitting: emitter.emitting=true
	counts[key]=n
	total+=n

func _budget() -> void:
	# Remove all non-retained populations before growing any other emitter.
	for key in groups:
		var p: CPUParticles2D = groups[key].node
		if p!=sun:
			p.hide()
			p.emitting=false
			p.amount=1
			p.restart()
			p.emitting=false
	counts.clear()
	total=0
	if not rig.active:
		if sun and sun.visible and sun.emitting:
			counts.SunlitDust=sun.amount
			total=sun.amount
		return
	var b: Dictionary = rig.opts.particle_budgets[rig.quality]
	var ratio: float = rig.opts.fluff_ratio
	if rig.sample.has("beam") and sun and sun.visible and not TimeSystem.is_night_slot() and not TimeSystem.is_rain_day():
		var front := int(b.sun)
		var fluff := roundi(front*ratio)
		var back_fluff := roundi(b.back*ratio)
		var pivot := Vector2(rig.sample.beam[0],rig.sample.beam[1]).lerp(Vector2(rig.sample.beam[2],rig.sample.beam[3]),.5)
		_allocate("SunlitDust",mini(24,front-fluff),0,pivot,325,.76,"",true)
		_allocate("Gold",front-fluff-total,0,pivot,315,.88,"",true)
		_allocate("FarDust",int(b.back)-back_fluff,0,pivot,375,.48,"",true)
		_allocate("Silk",fluff,1,pivot,325,.63,"",true)
		_allocate("FarSilk",back_fluff,1,pivot,375,.37,"",true)
		return
	if not TimeSystem.is_night_slot(): return
	if not indoor and TimeSystem.is_rain_day():
		for z in rig.zones:
			if b.enable_rain_cones:
				_allocate("Rain_"+z.id,int(b.rain)/rig.zones.size(),4,z.lamp_pos,160,.66,z.id)
		for z in rig.zones:
			_allocate("Glimmer_"+z.id,int(b.glints)/rig.zones.size(),5,Vector2(z.floor_x,1218),505,.86,z.id)
		return

	var n := maxi(1,rig.zones.size())
	var amount := mini(int(b.home if indoor else b.lamp),int(b.cap)/n-(0 if indoor else int(b.moths+b.bugs)))
	var fluff := roundi(amount*ratio)
	for z in rig.zones:
		if z.fixture=="crt_bounce": continue
		if not indoor and z.fixture!="rail_signal":
			_allocate("Moths_"+z.id,b.moths,2,z.lamp_pos,156,.73,z.id)
		_allocate("Lit_"+z.id,amount-fluff,0,z.lamp_pos,z.radius*.84,.62,z.id)
	for z in rig.zones:
		if z.fixture=="crt_bounce": continue
		_allocate("Far_"+z.id,fluff,1,z.lamp_pos,z.radius*.86,.43,z.id)
		if not indoor and z.fixture!="rail_signal": _allocate("Gnats_"+z.id,b.bugs,3,z.lamp_pos,155,.43,z.id)

func _interval() -> float:
	var limits: Array = rig.opts.thunder_interval_sec
	return rng.randf_range(limits[0],limits[1])

func trigger_thunder(age := 0.0) -> bool:
	if not storm or rig.reduce_flicker or not rig.opts.particle_budgets[rig.quality].enable_thunder: return false
	start = rig.light_clock-age
	next_flash=start+_interval()
	return true

func _sky(t: float) -> void:
	var rain: bool = rig.active and TimeSystem.is_rain_day() and (not indoor or not rig.opts.indoor_thunder_windows.get(rig.kind,[]).is_empty())
	if rain!=storm:
		storm=rain
		next_flash=t+_interval()
		start=-100
		tail=-1
	wrap.visible=storm and rig.opts.particle_budgets[rig.quality].enable_thunder
	if not wrap.visible:
		start=-100
		flash=0
		tail=-1
	elif rig.reduce_flicker:
		if tail<0:
			tail=t
			tail_alpha=flash
			start=-100
		flash=tail_alpha*(1.-smoothstep(0.,.24,t-tail))
		if t>=next_flash: next_flash=t+_interval()
	else:
		tail=-1
		if t>=next_flash: trigger_thunder()
		var age := t-start
		var first := smoothstep(0.,.12,age)*(1.-smoothstep(.12,.39,age))
		var second := smoothstep(.35,.5,age)*(1.-smoothstep(.5,1.08,age))
		flash=minf(.20,rig.opts.thunder_window_alpha if indoor else rig.opts.thunder_max_alpha)*maxf(first,.57*second)
	wrap.material.set_shader_parameter("flash",flash)

func sync() -> void:
	var state := str([rig.active,rig.quality,TimeSystem.is_night_slot(),TimeSystem.is_rain_day(),sun!=null and sun.visible])
	if state!=profile:
		profile=state
		_budget()
	_sky(rig.light_clock)
	for key in counts:
		if not groups.has(key): continue
		var g: Dictionary=groups[key]
		var mat: ShaderMaterial=g.node.material
		var z: Dictionary=rig._live_lights.get(g.light,{})
		var c:=Vector3(1,.825,.49)
		var gain: float=g.power*({"high":1.10,"medium":.91,"low":.62}[rig.quality])
		if g.light!="":
			if z.is_empty(): gain=0
			else:
				c=Vector3(z.rgb.r,z.rgb.g,z.rgb.b)
				if g.mode>=4:
					c=c.lerp(Vector3(.73,.85,1),.33)
					gain*=lerpf(1,z.wave,z.inherit.rain)
				else:
					c=c.lerp(Vector3(1,.94,.72),.35)
					gain*=z.wave
		mat.set_shader_parameter("tint",c)
		mat.set_shader_parameter("gain",gain)
		mat.set_shader_parameter("calm",rig._reduction)
		mat.set_shader_parameter("clock",rig.light_clock)

func splash(pos: Vector2, base: Color) -> Color:
	if not storm or indoor: return base
	var result := base
	var pools: Array = rig.opts.puddle_reflections.get(rig.kind,[])
	for z in rig._live_lights.values():
		var dist := absf(pos.x-z.floor_x)
		for pool in pools:
			for ref in pool.reflections:
				if ref.light_id==z.id: dist=minf(dist,absf(pos.x-ref.reflection_x))
		var k := (1.-smoothstep(35.,240.,dist))*.39*float(z.wave)
		result=result.lerp(Color(z.color,result.a),k)
	return result

func _exit_tree() -> void:
	for layer in layers.values():
		if is_instance_valid(layer): layer.queue_free()
	if is_instance_valid(wrap): wrap.queue_free()
	layers.clear()
	groups.clear()
	counts.clear()
	sun=null
	rig=null
