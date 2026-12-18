extends "res://tests/lighting_stage3.gd"
const LAB = "res://tests/.runtime/five/"
const KINDS = ["StreetResidentialA","StreetResidentialB","ZhiyongHome","GulinHome","XuyaHome","StairwellA","StairwellB","TramCrossing","ZhangRepairShop","SecondhandShop"]
const CAPS = {"high":160,"medium":100,"low":45}
var settings
var width_px: int
class LabHost extends Node:
	var current_world
var host := LabHost.new()
var layer: CanvasLayer

func _init():
	root.child_entered_tree.connect(func(node):
		if node.name=="LoopSaveManager":
			node.storage_path=LAB+"lab_loop.json"
			node.autosave_enabled=false
		if node.name=="SystemSettings":
			node.storage_path=LAB+"lab_settings.json"
			node.apply_display_hw=false)
	call_deferred("run")

func run():
	tier=OS.get_cmdline_user_args()[0]
	measures=CAPS.has(tier)
	save=root.get_node("LoopSaveManager")
	settings=root.get_node("SystemSettings")
	ui=root.get_node("UIManager")
	root.get_node("GameConfig").set_demo_mode_override(false)
	root.get_node("DemoDayOneGuard").set_lock_override(false)
	var transition:=CanvasLayer.new()
	transition.name="TransitionLayer"
	host.add_child(transition)
	var fade:=ColorRect.new()
	fade.name="FadeRect"
	fade.color=Color.TRANSPARENT
	transition.add_child(fade)
	root.add_child(host)
	layer=CanvasLayer.new()
	layer.name="UILayer"
	layer.layer=50
	host.add_child(layer)
	var stack:=Control.new()
	stack.name="OverlayStack"
	layer.add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.bind_main(host)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print(RenderingServer.get_video_adapter_name()," vsync=",DisplayServer.window_get_vsync_mode())
	RenderingServer.frame_pre_draw.connect(_lock_glints)
	if tier=="audit":
		var legacy:=FileAccess.open(settings.storage_path,FileAccess.WRITE)
		legacy.store_string('{"version":1,"master_volume":0.53}')
		legacy.close()
		settings.load_settings()
		check(settings.lighting_quality=="medium" and not settings.reduce_flicker and is_equal_approx(settings.master_volume,.53),"legacy v1 defaults")
		pack_test()
	settings.set_lighting_quality(tier if measures else "medium",false)
	settings.set_reduce_flicker(false,false)
	for w in ([1280] if tier=="audit" else [1280,1920]):
		width_px=w
		root.size=Vector2i(w,w*9/16)
		await wait_frames(5)
		for kind in KINDS:
			case_id=kind
			if tier=="isolate":
				if kind in ["GulinHome","XuyaHome","ZhiyongHome","ZhangRepairShop","StreetResidentialA"]:
					await scene_test(kind,7 if kind=="StreetResidentialA" else 1,7 if kind in ["ZhangRepairShop","StreetResidentialA"] else 5)
				continue
			if measures:
				await scene_test(kind,7 if kind in ["StreetResidentialB","SecondhandShop","TramCrossing"] else 1,5 if kind=="StreetResidentialA" else 7)
			elif tier=="audit":
				await scene_test(kind,1,7)
			else:
				for state in [[1,5],[1,7],[7,7]]:
					await scene_test(kind,state[0],state[1])
		if tier not in ["old","disabled","isolate"]: await startup()
	FileAccess.open(LAB+tier+".json",FileAccess.WRITE).store_string(JSON.stringify(rows))
	print("DONE ",tier," failures=",failures)
	quit(1 if failures else 0)

func pack_test():
	var img:=Image.create(32,32,false,Image.FORMAT_RGBA8)
	img.fill(Color(.6,.4,.2,.75))
	var dest:=LAB+"pack_texture.res"
	var path:="res://lighting_pack_probe.res"
	var pack:=PCKPacker.new()
	var file:=ProjectSettings.globalize_path(LAB+"test.pck")
	check(ResourceSaver.save(ImageTexture.create_from_image(img),dest)==OK and pack.pck_start(file)==OK and pack.add_file(path,ProjectSettings.globalize_path(dest))==OK and pack.flush()==OK,"pack texture")
	check(ProjectSettings.load_resource_pack(file) and ResourceLoader.exists(path,"Texture2D"),"mount PCK Texture2D")
	var assets=load("res://scripts/world/WorldLightingAssets.gd").new()
	assets.reload({"dust_particle":path})
	check(assets.external.dust_particle and assets.textures.dust_particle.get_image().get_pixel(0,0).a>.7,"ResourceLoader PCK override")

func time_set(day,slot):
	save.set_component_state("time",{"day":day,"slot":slot})
	save.save_loaded.emit()

func capture(suffix: String):
	var img:=root.get_texture().get_image()
	img.save_png(LAB+prefix+suffix+".png")

func scene_test(kind,day,slot):
	save.restart_loop("lighting5")
	time_set(day,slot)
	seed(458)
	prefix="%s_%d_%s_%d_%d"%[tier,width_px,kind,day,slot]
	var t:=Time.get_ticks_usec()
	world=load("res://scenes/world/"+kind+".tscn").instantiate()
	if tier=="disabled": root.get_node("GameConfig").config_data.world_visual.lighting_v2.enabled=false
	host.current_world=world
	root.add_child(world)
	rig=world.get_node_or_null("WorldVisualRig/WorldLightingRig")
	world.player.set_physics_process(false)
	world.camera.position_smoothing_enabled=false
	var right: bool = kind in ["GulinHome","XuyaHome","ZhiyongHome","ZhangRepairShop"]
	var x:=2220 if right else (1530 if kind in ["SecondhandShop","TramCrossing"] else 950)
	if kind=="StreetResidentialA" and slot==5: x=2070
	world.player.position.x=x
	world.camera.position=Vector2(clampf(x,1152,1872),648)
	world.camera.force_update_scroll()
	if rig and not measures:
		rig.locked=true
		rig.light_clock=2.26
	if measures:
		await measure(t,null)
	elif tier=="isolate":
		await wait_frames(12)
		await isolate(kind)
	elif tier=="audit":
		await wait_frames(4)
		await audit(kind)
	else:
		await wait_frames(16)
		check((rig==null)==(tier in ["old","disabled"]),prefix+" toggle")
		capture("")
		if rig and day==7:
			paused=true
			await wait_frames(3)
			capture("_quiet")
			check(rig.particles.trigger_thunder(.12),prefix+" flash")
			rig.particles.sync()
			await wait_frames(3)
			capture("_peak")
			paused=false
		if rig and kind=="StairwellA":
			for i in 4:
				flags(i)
				await wait_frames(3)
				capture("_flags"+str(i))
		if rig and kind=="StreetResidentialA" and day==1 and slot==7:
			var page=open_esc()
			await panel(page,"_game")
			ui.close_all()
			await wait_frames(5)
	world.queue_free()
	await wait_frames(3)
	check(Runtime.listeners.is_empty(),prefix+" detached")

func flags(i):
	save.set_flag("monitor_broken",bool(i&1))
	save.set_flag("zhang_repaired_monitor",bool(i&2))

func audit(kind):
	if kind=="StairwellA":
		check(rig.body.texture.get_size()==Vector2(128,96) and rig.body.texture.resource_path.ends_with("stairwell_a_cctv_body.png") and rig.camera_texture("res://missing_body.png")!=null,"camera import and fallback")
		for q in CAPS:
			rig.set_quality(q)
			for i in 4:
				flags(i)
				await wait_frames(3)
				check(rig.led.visible==(i%2==0) and rig.body.visible and rig._live_lights.size()==2,"A camera "+q+" flags "+str(i))
		save.autosave_enabled=true
		save.save_game()
		save.autosave_enabled=false
		save.restart_loop("audit")
		await wait_frames(3)
		check(rig.led.visible,"A reset")
		save.load_game()
		await wait_frames(3)
		check(not rig.led.visible,"A reload")
	if kind=="StairwellB":
		check(not world.find_child("MonitorLED",true,false) and not world.find_child("*CameraBody*",true,false) and not rig.led and not rig.body,"B zero camera and LED")
	if kind in ["GulinHome","XuyaHome"]:
		check(rig.room_weight(1950,"bedroom")==0. and rig.room_weight(2170,"main")==0. and rig.room_weight(2060,"main")==.5 and rig.passes.rays.size()==2,"wall portal dual beams "+kind)
	if kind.begins_with("Stairwell"):
		check(rig.room_at(Vector2(400,430))=="entry_corridor" and rig.room_at(Vector2(1870,570))=="stair_bay" and rig.room_at(Vector2(400,120))=="","2D rooms "+kind)
	if kind=="ZhangRepairShop":
		for z in rig.zones:
			if z.fixture=="fluorescent_tube": check(z.wave==1. and z.halo.material.get_shader_parameter("tube"),"steady tube "+z.id)
	for d in range(1,11):
		for slot in range(1,8):
			time_set(d,slot)
			rig.visual.on_time_changed(d,slot,slot>=6,true)
			await wait_frames(1)
			for q in ["high","low","high","medium"]:
				var phase=rig.light_clock
				rig.set_quality(q)
				var fx=rig.particles
				var count:=0
				for group in fx.layers.values(): count+=active_count(group.get_children())
				if fx.sun and fx.sun.visible and fx.sun.emitting: count+=fx.sun.amount
				check(count==fx.total and count<=CAPS[q] and rig.light_clock==phase,"%s D%d S%d %s pool=%d"%[kind,d,slot,q,count])
				if kind in ["SecondhandShop","StreetResidentialB"] and d==1 and slot==7:
					for z in rig.zones:
						check(fx.counts.has("Moths_"+z.id)==(q!="low") and fx.counts.has("Gnats_"+z.id)==(q!="low"),"distinct "+z.id+" "+q)
	if kind=="StreetResidentialA":
		await panel(open_esc(),"_game")
		ui.close_all()
		await wait_frames(4)

func open_esc():
	var key:=InputEventKey.new()
	key.keycode=KEY_ESCAPE
	key.pressed=true
	root.push_input(key,true)
	check(not ui.overlay_stack.is_empty(),"Esc opens game settings")
	return ui.overlay_stack.back() if not ui.overlay_stack.is_empty() else null

func panel(page,suffix):
	page.find_child("TabDisplayButton",true,false).pressed.emit()
	page.find_child("HighButton",true,false).pressed.emit()
	page.find_child("ReducedButton",true,false).pressed.emit()
	await wait_frames(12)
	check(settings.lighting_quality=="high" and settings.reduce_flicker and page.find_child("ReducedButton",true,false).get_node("ModeIndicator").get_meta("active"),suffix+" panel")
	capture(suffix)
	settings.set_lighting_quality("low",false)
	settings.set_reduce_flicker(false,false)
	settings.load_settings()
	check(settings.lighting_quality=="high" and settings.reduce_flicker and not FileAccess.file_exists(settings.storage_path+".tmp"),suffix+" persist")
	if suffix=="_game":
		check(rig.quality=="high" and rig.reduce_flicker,"world settings live")
	page.find_child("MediumButton",true,false).pressed.emit()
	page.find_child("StandardButton",true,false).pressed.emit()

func startup():
	prefix="%s_%d_StartupScreen"%[tier,width_px]
	var t:=Time.get_ticks_usec()
	var screen=load("res://scenes/main/StartupScreen.tscn").instantiate()
	root.add_child(screen)
	var fx=screen.lighting_fx
	check(fx.get_index()==screen._dim.get_index()+1 and fx.get_index()+1==screen._foreground.get_index(),"startup order")
	screen._stop_tween(screen._intro_tween)
	screen._enter_menu()
	screen._fade.color.a=0.
	if measures:
		await measure(t,fx)
	else:
		await wait_frames(35)
		for state in ["day","night","dawn"]:
			screen._set_pan(0. if state=="day" else screen._settings.bg_pan_end)
			screen._set_night_progress(1. if state=="night" else (.24 if state=="dawn" else 0.))
			await wait_frames(5)
			capture("_"+state)
		for q in CAPS:
			var phase=fx.clock
			settings.set_lighting_quality(q,false)
			check(fx.total<=CAPS[q] and phase==fx.clock and fx.motes[3].visible==(q!="low"),"startup live "+q)
		screen._show_settings()
		await panel(screen.get_node("ModalLayer/SystemSettingsOverlay"),"_title")
		settings.set_lighting_quality("low")
		settings.set_reduce_flicker(true)
		save.restart_loop("lighting5")
		save.reset_all_save()
		settings.load_settings()
		check(fx.reduced and not fx.motes[3].visible,"settings survive reset and clear")
		settings.set_lighting_quality("medium")
		settings.set_reduce_flicker(false)
	screen.queue_free()
	await wait_frames(4)
	check(settings.lighting_quality_changed.get_connections().is_empty() and settings.reduce_flicker_changed.get_connections().is_empty(),"startup disconnect")

func measure(t,fx):
	var cold:=[]
	var samples:=[]
	var gpu:=[]
	var copies:=[]
	var peaks:=Vector3i.ZERO
	for j in 12:
		await RenderingServer.frame_post_draw
		cold.append((Time.get_ticks_usec()-t)/1000.)
		t=Time.get_ticks_usec()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	t=Time.get_ticks_usec()
	for j in 180:
		if not fx:
			pose(j/3)
			if j%24==0: rig.visual._on_footstep(world.player.global_position)
		await RenderingServer.frame_post_draw
		samples.append((Time.get_ticks_usec()-t)/1000.)
		t=Time.get_ticks_usec()
		var ms:=RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		if ms>0: gpu.append(ms)
		copies.append({} if fx else rig.copies.duplicate())
		peaks=peaks.max(Vector3i(fx.total,0,0) if fx else Vector3i(rig.particles.total,active_count(rig.visual.weather.particles),active_count(world.get_node("GroundFeedbackLayer/FootstepPool").get_children())))
	samples.sort()
	gpu.sort()
	var row=[prefix,cold.max(),samples[90],samples[170],gpu[gpu.size()/2] if gpu else null,peaks.x,peaks.y,peaks.z]
	print("METRIC ",JSON.stringify(row))
	rows.append(row)
	FileAccess.open(LAB+prefix+"_copies.json",FileAccess.WRITE).store_string(JSON.stringify(copies))


func isolate(kind):
	# Hold all independent animations so only the measured layer contributes.
	paused=true
	for item in world.get_children():
		if item is CanvasItem and item.z_index>-89 and item!=world.camera:
			item.visible=false
	if kind=="StreetResidentialA":
		rig.particles.wrap.show()
		await wait_frames(3)
		capture("_sky_base")
		rig.particles.trigger_thunder(.12)
		rig.particles.sync()
		await wait_frames(3)
		capture("_sky_peak")
	elif kind=="ZhangRepairShop":
		world.get_node("LightingFXFront").show()
		for child in world.get_node("LightingFXFront").get_children(): child.hide()
		await wait_frames(3)
		capture("_base")
		for z in rig.zones:
			if z.fixture!="fluorescent_tube": continue
			z.halo.show()
			await wait_frames(3)
			capture("_"+z.id)
			var original=root.get_texture().get_image()
			await wait_frames(8)
			check(original.get_data()==root.get_texture().get_image().get_data(),"static tube "+z.id)
			z.halo.hide()
	else:
		var fx=rig.passes
		fx.gain=0.
		fx.render_frame()
		await wait_frames(3)
		capture("_base")
		fx.gain=1.
		fx.render_frame()
		await wait_frames(3)
		capture("_lit")
		if fx.rays.size()==2:
			var before=root.get_texture().get_image()
			fx.rays.reverse()
			fx.render_frame()
			await wait_frames(3)
			check(before.get_data()==root.get_texture().get_image().get_data(),"dual order "+prefix)
			capture("_reverse")
	paused=false
