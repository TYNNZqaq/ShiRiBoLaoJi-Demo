extends SceneTree
# Run with --script res://tests/lighting_stage3.gd -- baseline|off|low|medium|high
const OUT = "res://tests/.runtime/light3/"
var world
var rig
var save
var ui
var tier: String
var prefix: String
var case_id: String
var actor
var failures := 0
var rows := []
var video := false
var measures := false
const Runtime = preload("res://scripts/world/WorldLightingRuntime.gd")
var expect_bridge := false

func _init():
	root.child_entered_tree.connect(func(node):
		if node.name=="LoopSaveManager":
			node.storage_path=OUT+"loop.json"
			node.autosave_enabled=false
		if node.name=="SystemSettings":
			node.storage_path=OUT+"settings.json"
			node.apply_display_hw=false)
	call_deferred("run")

func check(ok: bool, label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failures += 1

func run():
	var args := OS.get_cmdline_user_args()
	tier = args[0] if args.size() else "medium"
	if tier in ["ref","off","probe","four"]:
		RenderingServer.frame_pre_draw.connect(_lock_glints)
	video = tier in ["clip","original"]
	measures = tier not in ["off","verify","clip","original","ref","probe","preview","four"]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"frames"))
	save = root.get_node("LoopSaveManager")
	save.storage_path = OUT+"loop.json"
	save.autosave_enabled = false
	root.get_node("SystemSettings").storage_path = OUT+"settings.json"
	root.get_node("GameConfig").set_demo_mode_override(false)
	root.get_node("DemoDayOneGuard").set_lock_override(false)
	ui = root.get_node("UIManager")
	var main := Node.new()
	root.add_child(main)
	var layer := CanvasLayer.new()
	layer.name = "UILayer"
	layer.layer = 50
	main.add_child(layer)
	var stack := Control.new()
	stack.name = "OverlayStack"
	layer.add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.bind_main(main)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print(RenderingServer.get_video_adapter_name()," vsync=",DisplayServer.window_get_vsync_mode())
	for width in ([1280,1920,2560] if tier=="probe" else [1280,1920]):
		if args.size()>1 and width!=int(args[1]): continue
		root.size = Vector2i(width,1200 if tier=="probe" and width==1920 else (1080 if width==2560 else width*9/16))
		await wait_frames(5)
		print("window ",root.size)
		var specs := [["day","StreetResidentialA",1,5],["night","StreetResidentialA",1,7],["home","ZhiyongHome",1,7],["rail","TramCrossing",7,7]]
		if tier=="four": specs.append(["window","ZhiyongHome",7,7])
		for spec in specs:
			case_id = spec[0]
			if tier=="probe" and case_id not in ["day","rail"]: continue
			if args.size()>2 and case_id!=args[2]: continue
			prefix = "%s_%d_%s" % [tier,width,case_id]
			save.restart_loop("lighting_lab")
			save.set_component_state("time",{"day":spec[2],"slot":spec[3]})
			save.save_loaded.emit()
			seed(458)
			var t := Time.get_ticks_usec()
			world = load("res://scenes/world/"+spec[1]+".tscn").instantiate()
			root.add_child(world)
			rig = world.get_node_or_null("WorldVisualRig/WorldLightingRig")
			if tier=="verify" and case_id=="day": print("front animation available=",world.player.get_node("AnimatedSprite2D").sprite_frames.has_animation("run_front"))
			if rig:
				if tier=="four" and expect_bridge:
					check(rig.quality=="low" and rig.reduce_flicker,"cross scene runtime")
					rig.set_reduce_flicker(false)
				rig.set_quality("medium" if tier in ["verify","probe","preview","four"] else tier)
			world.player.set_physics_process(false)
			world.camera.position_smoothing_enabled = false
			actor = load("res://scenes/entities/NpcAnchor.tscn").instantiate()
			actor.npc_id = "heyigang"
			actor.position = Vector2(1620 if case_id=="rail" else 1180,1276 if case_id=="rail" else world.player.position.y)
			world.get_node("NpcAnchors").add_child(actor)
			pose(0)
			var cold := []
			for j in 12:
				await RenderingServer.frame_post_draw
				cold.append((Time.get_ticks_usec()-t)/1000.0)
				t = Time.get_ticks_usec()
			if measures:
				var samples := []
				var gpu := []
				var copy_stats := []
				var peaks := Vector3i.ZERO
				var foot_nodes = world.get_node("GroundFeedbackLayer/FootstepPool").get_children()
				RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
				t = Time.get_ticks_usec()
				for j in 180:
					pose(j/3)
					if j%24==0: rig.visual._on_footstep(world.player.global_position)
					await RenderingServer.frame_post_draw
					samples.append((Time.get_ticks_usec()-t)/1000.0)
					t = Time.get_ticks_usec()
					var ms := RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
					if ms>0: gpu.append(ms)
					if rig:
						copy_stats.append(rig.copies.duplicate())
						peaks=peaks.max(Vector3i(rig.particles.total,active_count(rig.visual.weather.particles),active_count(foot_nodes)))
				samples.sort()
				gpu.sort()
				var row = [prefix,cold.max(),samples[90],samples[170],gpu[gpu.size()/2] if gpu else null,rig.copies.duplicate() if rig else {}]
				rows.append(row)
				FileAccess.open(OUT+prefix+"_copies.json",FileAccess.WRITE).store_string(JSON.stringify(copy_stats))
				print("METRIC ",JSON.stringify(row))
				print("PEAK ",prefix," ",peaks," ",rig.particles.counts)
			pose(22 if case_id=="night" else 30)
			await wait_frames(4)
			shot(prefix)
			if rig: print("PASS_LAYOUT ",prefix," ",rig.passes.last_region," ",rig.copies," max_foot=",world._get_max_foot_y())
			if tier=="four": await four()
			if tier=="probe": await probe()
			if video:
				for j in 60:
					pose(j)
					await wait_frames(2)
					root.get_texture().get_image().save_jpg(OUT+"frames/"+prefix+"_%03d.jpg"%j,0.94)
			if tier=="verify":
				await verify()
			world.queue_free()
			await wait_frames(3)
			if tier=="four": check(Runtime.listeners.is_empty(),"bridge detached")
	FileAccess.open(OUT+tier+".json",FileAccess.WRITE).store_string(JSON.stringify(rows))
	print("DONE ",tier," failures=",failures)
	quit(1 if failures else 0)

func _lock_glints():
	# Legacy hotspots use wall time even under --fixed-fps. Use phase zero on both sides.
	if is_instance_valid(world):
		for glint in world.find_children("DistantGlint", "Node2D", true, false):
			glint.modulate.a = 0.28

func wait_frames(n: int):
	for i in n:
		await RenderingServer.frame_post_draw

func pose(i: int):
	var points = [455,845,845,960,1600,2480,1600,960,455]
	if case_id=="day": points = [1300,1600,1900,2160,2420,2560,2200,1800,1300]
	if case_id=="home": points = [750,1060,1345,1410,1475,1952,2564,1952,750]
	if case_id=="rail": points = [600,950,1060,1320,1512,1940,2100,2540,660]
	var u := i*8.0/60
	var k := int(u)
	var x := lerpf(points[k],points[k+1],u-k)
	var p = world.player
	p.position.x = x
	if case_id=="rail": p.position.y = 1278
	world.camera.position = Vector2(clampf(x,1152,1872),648)
	world.camera.force_update_scroll()
	var s = p.get_node("AnimatedSprite2D")
	s.flip_h = i>=45 or i in [10,11,12]
	var anim = "run_side"
	if i in [9,10,11,12,30]: anim = "idle"
	if case_id in ["day","night"]:
		if i in range(19,24): anim = "run_back"
		if i in range(24,29): anim = "run_front" if s.sprite_frames.has_animation("run_front") else "run_side"
		if i==48: p.set_opening_carry_cup_mode(true)
		if i>=48: anim = "walk_side_cup" if i>50 else "idle_cup"
		if i==0: p.set_opening_carry_cup_mode(false)
	if s.sprite_frames.has_animation(anim):
		s.animation = anim
	s.pause()
	s.frame = i%s.sprite_frames.get_frame_count(s.animation)
	p.z_index = roundi(p.get_foot_y())

func shot(label: String):
	var img := root.get_texture().get_image()
	img.save_png(OUT+label+".png")
	return img

func verify():
	check(rig!=null and rig.active,prefix+" managed")
	var p = world.player
	var s = p.get_node("AnimatedSprite2D")
	var grade = s.modulate
	for n in [1,10,11,22,26,50,0]:
		pose(n)
		await wait_frames(2)
		var tex = s.sprite_frames.get_frame_texture(s.animation,s.frame)
		check(s.modulate==grade and s.material.get_shader_parameter("frame_origin").is_equal_approx(tex.region.position/tex.atlas.get_size()),prefix+" UV "+s.animation)
	if case_id=="day":
		var cast = world.player.get_node("GroundContactShadow").cast
		check(cast.x<0 and cast.x*(rig.sample.beam[2]-rig.sample.beam[0])>0,"sun cast follows beam "+str(cast))
		check(not rig.led.z_as_relative,"LED absolute Z")
		await compare_beams()
	if case_id=="rail":
		await rail_tests()
	if case_id=="home":
		check(rig.room_weight(1300,"living_bed")==0 and rig.room_weight(1500,"shop")==0 and rig.room_weight(1410,"shop")==0.5,"solid wall and portal")
	if case_id in ["home","rail"]:
		for n in 3:
			var clock_before = rig.light_clock
			rig.set_quality(["high","low","medium"][n])
			rig.set_reduce_flicker(n==1)
			check(rig.light_clock==clock_before,"phase retained")
			ui.push_overlay(load("res://scenes/ui/NotebookHub.tscn").instantiate())
			await create_timer(0.25).timeout
			if n==2: shot(prefix+"_book")
			ui.push_overlay(load("res://scenes/ui/ItemInspectOverlay.tscn").instantiate())
			await create_timer(0.26).timeout
			if n==2: shot(prefix+"_inspect")
			print("MODAL ",prefix," ",rig.quality," ",rig.copies)
			check(rig.copies.has("modal")== (case_id=="rail" and n!=1),"modal copy budget")
			check(ui.overlay_stack.size()==2 and ui.overlay_stack.back().is_visible_in_tree(),"nested overlay")
			ui.close_top()
			await wait_frames(2)
			ui.close_all()
			await wait_frames(5)
			print("LIFETIME ",prefix," ",n," nodes=",get_node_count()," static=",OS.get_static_memory_usage()," vram=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
	if case_id!="rail":
		pose(37)
		for q in ["high","medium","low"]:
			rig.set_quality(q)
			for bits in 4:
				save.set_flag("monitor_broken",bool(bits&1))
				save.set_flag("zhang_repaired_monitor",bool(bits&2))
				await wait_frames(2)
				var expected = ["","broken","repaired","broken"][bits]
				check(monitor_ok(expected),prefix+" "+q+" flags "+str(bits))
				if rig.led:
					var a = rig.led.modulate
					await wait_frames(3)
					check(a==rig.led.modulate and rig._live_lights.size()<=1,"steady isolated LED")
				if q=="medium" and case_id!="day": shot(prefix+"_flags"+str(bits))
		save.autosave_enabled = true
		save.save_game()
		save.autosave_enabled = false
		save.restart_loop("lab")
		await wait_frames(3)
		check(monitor_ok(""),"reset")
		save.load_game()
		await wait_frames(3)
		check(monitor_ok("broken"),"reload")

func compare_beams():
	pose(30)
	await wait_frames(4)
	var fx = rig.passes
	rig.locked = true
	# Isolate the background pass from independently animated foreground pixels.
	var hidden := []
	for child in world.get_children():
		if child is CanvasItem and child.visible and child.z_index>-89 and child!=world.camera:
			hidden.append(child)
			child.hide()
	fx.bypass = true
	await wait_frames(3)
	var a = shot(prefix+"_input")
	fx.bypass = false
	fx.gain = 0.0
	await wait_frames(3)
	var b = shot(prefix+"_zero")
	check(a.get_data()==b.get_data(),"single pass zero exact")
	fx.gain = 1.0
	fx.rays.append(Vector4(2360,64,1730,965))
	await wait_frames(3)
	a = shot(prefix+"_AB")
	fx.rays.reverse()
	await wait_frames(3)
	b = shot(prefix+"_BA")
	check(a.get_data()==b.get_data(),"order exact")
	fx.rays.reverse()
	fx.rays.pop_back()
	for child in hidden: child.show()
	paused = true
	for q in ["high","medium"]:
		rig.set_quality(q)
		fx.render_frame()
		for layer in rig.particles.layers.values(): layer.hide()
		await wait_frames(3)
		shot(prefix+"_"+q)
	for layer in rig.particles.layers.values(): layer.show()
	paused = false
	rig.locked = false

func rail_tests():
	rig.locked=true
	rig.light_clock=0.26
	for n in [0,15,30,45,52]:
		pose(n)
		await wait_frames(4)
		var wet = world.player.get_node("WetReflection")
		check(wet.visible==(world.player.position.x>=900 and world.player.position.x<2100),"reflection bounds "+str(n))
		if n in [0,52]: shot(prefix+"_edge"+str(n))
	pose(30)
	for q in ["high","medium","low"]:
		rig.set_quality(q)
		for side in ["left","right","both"]:
			rig.disabled_lights.clear()
			if side!="both": rig.disabled_lights.append("signal_right" if side=="left" else "signal_left")
			rig.light_clock=0.76 if side=="right" else 0.26
			await wait_frames(3)
			var m=rig.passes.water.material
			check((m.get_shader_parameter("lamp0").length()>0)==(side!="right") and (m.get_shader_parameter("lamp1").length()>0)==(side!="left"),q+" "+side+" isolated")
			if q!="low":
				check(rig.copies.PuddleBackBufferCopy<root.size.x*root.size.y*0.11,"mirror below 11 percent")
			check(rig.copies.has("RainGradeCopy")==(q!="low"),q+" copy")
			if q=="medium": shot(prefix+"_"+side)
	rig.locked=false

func monitor_ok(expected):
	if rig.led:
		return rig.led.visible == (expected!="broken")
	var node = world.get_node_or_null("NarrativeStateLayer/MonitorState")
	return node==null if expected=="" else node!=null and node.get_meta("state")==expected

func probe():
	var actual := root.get_texture().get_image().get_size()
	check(Vector2(actual)==rig.passes._content_size(),"content pixels "+str(actual))
	print("CONTENT ",root.size," visible=",root.get_visible_rect()," framebuffer=",actual," stretch=",root.get_stretch_transform()," canvas=",world.get_global_transform_with_canvas())
	if case_id=="day":
		var cast = world.player.get_node("GroundContactShadow").cast
		check(cast.x<0 and cast.x*(rig.sample.beam[2]-rig.sample.beam[0])>0,"sun cast follows beam "+str(cast))
		check(not rig.led.z_as_relative,"LED absolute Z")
		await compare_beams()
		return
	rig.set_quality("low")
	await wait_frames(5)
	var tint = world.get_node("RainOverlay/OutdoorRainTint")
	paused=true
	await wait_frames(2)
	shot(prefix+"_grade")
	var old = tint.material
	tint.material=null
	tint.color.a *= 0.55
	await wait_frames(2)
	shot(prefix+"_blend")
	tint.color.a /= 0.55
	tint.material=old
	paused=false
	for page in ["NotebookHub","ItemInspectOverlay"]:
		ui.push_overlay(load("res://scenes/ui/"+page+".tscn").instantiate())
		await create_timer(0.5).timeout
		paused=true
		await wait_frames(3)
		var top = ui.overlay_stack.back()
		check(not top.has_node("LightingModalCopy") and not rig.copies.has("modal"),"low automatic only")
		var copy=BackBufferCopy.new()
		copy.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
		top.add_child(copy)
		top.move_child(copy,0)
		await wait_frames(2)
		shot(prefix+page+"_refresh")
		if is_instance_valid(copy): copy.hide()
		await wait_frames(2)
		shot(prefix+page+"_auto")
		copy.queue_free()
		paused=false
	ui.close_all()
	await wait_frames(3)

func active_count(nodes) -> int:
	var n:=0
	for p in nodes:
		if p.emitting and p.is_visible_in_tree(): n+=p.amount
	return n

func audit_pool():
	var fx=rig.particles
	var n:=0
	for layer in fx.layers.values(): n+=active_count(layer.get_children())
	if fx.sun and fx.sun.emitting and fx.sun.is_visible_in_tree(): n+=fx.sun.amount
	check(n==fx.total and n<={"high":160,"medium":100,"low":45}[rig.quality],prefix+" "+rig.quality+" bounded "+str(n))
	if rig.quality=="low":
		check(not fx.counts.has("Moths_store_bulb") and not fx.counts.has("Gnats_store_bulb") and not fx.counts.has("Rain_signal_left") and not fx.wrap.visible,"low cuts")
	if case_id=="day" and rig.active and fx.sun.visible:
		check(fx.sun.emitting and fx.counts.has("SunlitDust"),"sun retained")

func four():
	var fx=rig.particles
	rig.locked=true
	rig.light_clock=2.26
	pose(22 if case_id=="night" else 30)
	if case_id=="window":
		world.player.position.x=2450
		world.camera.position=Vector2(1872,648)
		world.camera.force_update_scroll()
	await wait_frames(4)
	for q in ["high","low","high","medium"]:
		var phase=rig.light_clock
		rig.set_quality(q)
		audit_pool()
		await wait_frames(4)
		audit_pool()
		check(rig.light_clock==phase,"phase unchanged")
		print("QUOTA ",prefix," ",q," ",fx.counts)
		shot(prefix+"_"+q)
		if case_id=="night":
			check(fx.counts.get("Moths_store_bulb",0)=={"high":4,"medium":3,"low":0}[q],"moth count")
		else: check(not fx.counts.has("Moths_store_bulb"),"no moth")
		if case_id=="rail" and q!="low":
			for side in ["left","right"]:
				rig.disabled_lights=["signal_"+side]
				await wait_frames(3)
				for lamp in ["left","right"]:
					var g=fx.groups["Rain_signal_"+lamp]
					check((g.node.material.get_shader_parameter("gain")==0)==(lamp==side),"rain isolation "+lamp)
				shot(prefix+"_"+q+"_off_"+side)
			rig.disabled_lights.clear()
			await wait_frames(3)
	if case_id=="day":
		var paths: Dictionary={}
		for key in fx.assets.SIZES:
			check(not fx.assets.external[key] and fx.assets.textures[key].get_size()==Vector2(fx.assets.SIZES[key]),"fallback "+key)
			paths[key]=OUT+"missing"+key+".png"
		fx.reload_textures(paths)
		for key in paths:
			check(not fx.assets.external[key],"missing "+key)
			var img=fx.assets.textures[key].get_image()
			img.fill(Color(.5,.2,.1,.9))
			paths[key]=OUT+"temporary_"+key+".png"
			img.save_png(paths[key])
		fx.reload_textures(paths)
		for key in paths:
			check(fx.assets.external[key] and fx.assets.textures[key].get_image().get_pixel(0,0).r>.48,"override "+key)
		check(fx.sun.texture==fx.assets.textures.dust_particle,"live binding")
		fx.reload_textures({})
	if case_id in ["rail","window"]:
		rig.set_quality("low")
		check(not fx.trigger_thunder(),"low thunder blocked")
		rig.set_quality("medium")
		await wait_frames(4)
		check(fx.next_flash>=14 and fx.next_flash<=30.27,"schedule "+str(fx.next_flash))
		paused=true
		await wait_frames(3)
		shot(prefix+"_quiet")
		check(fx.trigger_thunder(.12),"trigger")
		fx.sync()
		await wait_frames(3)
		shot(prefix+"_peak")
		var peak=fx.flash
		check(peak>0 and peak<=.20,"peak "+str(peak))
		rig.light_clock+=.38
		fx.sync()
		check(fx.flash>0 and fx.flash<peak,"second "+str(fx.flash))
		rig.set_reduce_flicker(true)
		check(not fx.trigger_thunder(),"reduced blocks new")
		var last=fx.flash
		for j in 5:
			rig.light_clock+=.05
			fx.sync()
			check(fx.flash<=last,"decay "+str(j+1)+" "+str(fx.flash))
			last=fx.flash
		check(fx.flash==0,"zero by 250 ms")
		await wait_frames(2)
		shot(prefix+"_reduced")
		check(not fx.trigger_thunder(.12),"blocked peak")
		fx.sync()
		await wait_frames(2)
		shot(prefix+"_blocked")
		paused=false
		rig.set_reduce_flicker(false)
		if case_id=="rail":
			var base=Color(.5,.5,.5)
			check(fx.splash(Vector2(1060,1278),base)!=base,"splash tint")
	if root.size.x==1280 and case_id in ["day","home","rail"]:
		for day in [1,7]:
			for slot in range(1,8):
				save.set_component_state("time",{"day":day,"slot":slot})
				save.save_loaded.emit()
				rig.visual.on_time_changed(day,slot,slot>=6,true)
				await wait_frames(2)
				print("MATRIX ",case_id," day=",day," slot=",slot)
				for q in ["high","low","high","medium"]:
					rig.set_quality(q)
					audit_pool()
	rig.set_quality("low")
	rig.set_reduce_flicker(true)
	expect_bridge=true

