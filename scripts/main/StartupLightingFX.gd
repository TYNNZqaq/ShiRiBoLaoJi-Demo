extends Node2D
var assets = preload("res://scripts/world/WorldLightingAssets.gd").new()
var opts: Dictionary
var night := 0.
var clock := 0.
var total := 0
var calm := 0.
var reduced := false
var backdrop: ColorRect
var motes: Array[CPUParticles2D] = []

func build(cfg: Dictionary) -> void:
	name = "StartupLightingFX"
	scale = Vector2.ONE * (1080./1296.)
	opts = cfg.lighting_v2
	var source: Dictionary = cfg.light_zones.StreetResidentialA[0]
	var lamp := Vector2(source.lamp[0],source.lamp[1])
	var ray: Array = opts.samples.StreetResidentialA.beam
	var shaft := Vector4(ray[0],ray[1],ray[2],ray[3])
	assets.reload(opts.texture_overrides)
	backdrop = ColorRect.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.size = Vector2(3024,1296)
	backdrop.material = ShaderMaterial.new()
	backdrop.material.shader = preload("res://shaders/startup_lighting.gdshader")
	backdrop.material.set_shader_parameter("lamp",lamp)
	backdrop.material.set_shader_parameter("ray",shaft)
	backdrop.material.set_shader_parameter("warm",Color(source.color))
	backdrop.material.set_shader_parameter("inheritance",opts.fixture_defaults[opts.samples.StreetResidentialA.fixtures[source.id]].inherit.actor)
	add_child(backdrop)
	for i in 4:
		var p := CPUParticles2D.new()
		p.texture = assets.textures[["dust_particle","fluff_particle","dust_particle","moth_sprite"][i]]
		p.local_coords=true
		p.lifetime=1000.
		p.explosiveness=1.
		p.speed_scale=.0001
		p.gravity=Vector2.ZERO
		p.position=lamp if i>=2 else Vector2(2180,511)
		p.material=ShaderMaterial.new()
		p.material.shader=preload("res://shaders/light_motes.gdshader")
		p.material.set_shader_parameter("mode",[0,1,0,2][i])
		p.material.set_shader_parameter("salt",float(i*137+21))
		p.material.set_shader_parameter("radius",298.)
		p.material.set_shader_parameter("bounds",Vector4(0,0,3024,1296))
		p.material.set_shader_parameter("tint",Vector3(1,.81,.48))
		if i<2: p.material.set_shader_parameter("beam",shaft)
		add_child(p)
		motes.append(p)
	SystemSettings.lighting_quality_changed.connect(_quality)
	SystemSettings.reduce_flicker_changed.connect(_reduce)
	_quality(SystemSettings.get_lighting_quality())
	_reduce(SystemSettings.get_reduce_flicker())

func _quality(q: String) -> void:
	var budget: Dictionary = opts.particle_budgets[q]
	var amounts: Array = [int(budget.sun*.38),int(budget.sun*.13),int(budget.lamp*.7),int(budget.moths)]
	total=0
	for i in motes.size():
		var p := motes[i]
		var amount := mini(amounts[i],int(budget.cap)-total)
		p.visible=amount>0
		p.amount=maxi(1,amount)
		p.emitting=p.visible
		total+=amount
	backdrop.material.set_shader_parameter("power",{"high":1.,"medium":.84,"low":.60}[q])
	set_night(night)

func _reduce(value: bool) -> void:
	reduced=value

func set_night(value: float) -> void:
	night=value
	backdrop.material.set_shader_parameter("night",night)
	for i in motes.size():
		motes[i].material.set_shader_parameter("gain",.68*(night if i>=2 else 1.-night))

func _process(delta: float) -> void:
	clock+=delta
	calm=move_toward(calm,float(reduced),delta/.25)
	backdrop.material.set_shader_parameter("clock",clock)
	backdrop.material.set_shader_parameter("calm",calm)
	for p in motes:
		p.material.set_shader_parameter("clock",clock)
		p.material.set_shader_parameter("calm",calm)

func _exit_tree() -> void:
	if SystemSettings.lighting_quality_changed.is_connected(_quality):
		SystemSettings.lighting_quality_changed.disconnect(_quality)
		SystemSettings.reduce_flicker_changed.disconnect(_reduce)
