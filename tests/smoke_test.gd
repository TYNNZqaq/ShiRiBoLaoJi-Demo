extends SceneTree

var failures: Array[String] = []
var assertion_count: int = 0
var settlement_count: int = 0
var save_mgr: Node
var time_sys: Node
var task_mgr: Node
var clue_mgr: Node
var npc_mgr: Node
var config_mgr: Node
var ui_mgr: Node
var demo_day_guard: Node
var main_scene: Node
var visual: bool = false
var frontend_config_sha: String = ""
var w1_asset_usage: Dictionary = {}
var settings_mgr: Node
var settings_user_exists: bool = false
var settings_user_sha: String = ""


func _test_calendar_cutaway_v3() -> void:
	var before: int = failures.size()
	config_mgr.call("set_demo_mode_override", false)
	if demo_day_guard != null:
		demo_day_guard.call("set_lock_override", false)
	ui_mgr.call("close_all")
	ui_mgr.set("main", null)
	_go(1, 2)
	var original: Dictionary = config_mgr.get("config_data").duplicate(true)
	var hud: Control = (load("res://scenes/ui/MainHUD.tscn") as PackedScene).instantiate()
	root.add_child(hud)
	var tab: InputEventKey = InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	root.push_input(tab)
	await create_timer(0.25).timeout
	_expect(hud.get("item_bar").visible and hud.get_node("ItemTray").visible,"TAB展开文具盒和物品栏")
	root.push_input(tab)
	await process_frame
	_expect(not hud.get("item_bar").visible and not hud.get_node("ItemTray").visible,"TAB收起文具盒和物品栏")
	for day: int in [1, 4]:
		for slot: int in range(1,8):
			_go(day,slot)
			for index: int in range(1,8):
				var stamp: TextureRect = hud.get_node("CalendarCard/SlotPunchStrip/SlotPunch_%d" % index) as TextureRect
				var expected: String = "past" if index<slot else ("current" if index==slot else "future")
				_expect(stamp!=null and stamp.texture!=null and stamp.get_meta("state")==expected,"实体时段纹理与状态同步")
				_expect(stamp.has_node("PlayMark")== (index==5 or (day<=3 and index==7)),"玩耍角标逐日同步")
	hud.queue_free()
	await process_frame
	for mode: String in ["missing", "disabled"]:
		var fallback: Dictionary = original.duplicate(true)
		if mode == "missing":
			fallback["hud_calendar_v3"]["assets"]["cal_tear_board_hd"] = "res://absent-calendar.png"
		else:
			fallback["hud_calendar_v3"]["enabled"] = false
		config_mgr.set("config_data",fallback)
		var old_hud: Control = (load("res://scenes/ui/MainHUD.tscn") as PackedScene).instantiate()
		root.add_child(old_hud)
		_expect(not bool(old_hud.get("calendar_v3")) and old_hud.get_node("CalendarCard").texture.resource_path==String(original["ui_skin_v2"]["assets"]["hud_calendar"]),"V3缺图或关闭安全回退旧版皮肤")
		old_hud.queue_free()
		await process_frame
	config_mgr.set("config_data",original)
	_go(1,2)
	for kind: String in ["StreetResidentialA","StreetResidentialB","TramCrossing","ZhiyongHome","XuyaHome","GulinHome","ZhangRepairShop","StairwellA","StairwellB"]:
		var world: Node2D = _frontend_world(kind)
		var player: Node2D = world.get("player")
		for folder: String in ["Hotspots","NpcAnchors"]:
			for hot: Area2D in world.get_node(folder).get_children():
				_expect(not hot.input_pickable and hot.input_event.get_connections().is_empty() and hot.mouse_entered.get_connections().is_empty() and hot.mouse_exited.get_connections().is_empty(),"热区无鼠标拾取点击悬停 "+kind)
				_expect(not hot.get("prompt").text.contains("点击"),"纯键盘提示")
				var pos: Vector2 = player.position
				var click: InputEventMouseButton = InputEventMouseButton.new()
				click.pressed = true
				click.button_index = MOUSE_BUTTON_LEFT
				hot.emit_signal("input_event",root,click,0)
				_expect(player.position==pos and player.get("auto_target_node")==null,"点击不触发移动或交互")
		var regions: Array = original["cutaway_occlusion"]["scenes"].get(kind,[])
		if not regions.is_empty():
			var layer: Node2D = world.get_node("CutawayOcclusionLayer")
			_expect(layer.z_index==1320 and not layer.z_as_relative and layer.position==Vector2.ZERO and layer.scale==Vector2.ONE,"剖面绝对层级与1:1定位 "+kind)
			for slot: int in [2,4,6,2]:
				_go(1,slot)
				var source: Texture2D = world.get_node("BackgroundNight" if slot>=6 else "BackgroundDay").texture
				for occluder: Sprite2D in layer.get_children():
					var atlas: AtlasTexture = occluder.texture as AtlasTexture
					_expect(atlas.atlas==source and atlas.region.position==occluder.position and occluder.scale==Vector2.ONE,"剖面昼夜源与0px拼接 "+kind)
					_expect(occluder.modulate==(Color.WHITE if slot>=6 else world.get_node("SlotGradeOverlay").color),"剖面日间乘算调色同步")
				if slot==6:
					_expect(world.has_node("CutawayCrossfadeSnapshot"),"昼夜切换保留旧剖面淡出")
			var bounds: Rect2 = player.get("walking_bounds")
			for point: Vector2 in [Vector2(-100,1400),Vector2(3200,1400),Vector2(1512,1400)]:
				player.position = world.call("clamp_character_to_ground",point)
				_expect(player.position.x>=bounds.position.x and player.position.x<=bounds.end.x and float(player.call("get_foot_y"))<=bounds.end.y-24.0,"室内左右和楼板下沿限制 "+kind)
			if kind in ["ZhiyongHome","StairwellA","StairwellB"]:
				var pillar: Sprite2D = layer.get_child(0)
				var rect: Rect2 = pillar.get_meta("source_rect")
				for x: float in [rect.position.x+3,rect.get_center().x,rect.end.x-3]:
					player.position = Vector2(x,bounds.get_center().y)
					player.z_index = roundi(float(player.call("get_foot_y")))
					var pixel: Vector2i = Vector2i(int(x-rect.position.x),800-int(rect.position.y))
					_expect(pillar.texture.get_image().get_pixelv(pixel).a==1.0 and layer.z_index>player.z_index,"立柱左中右像素不透明并遮挡主角 "+kind)
			var rig: Node = world.get("visual_rig")
			world.get("camera").position.x = 1872
			rig.call("update_frame",world.get("camera"))
			_expect(layer.position==Vector2.ZERO,"剖面随相机移动保持零视差")
		world.queue_free()
		await process_frame
		await process_frame
	_frontend_group_result("CALENDAR/CUTAWAY 实体日历、键盘交互与剖面边界",before)
	config_mgr.call("clear_demo_mode_override")
	if demo_day_guard != null:
		demo_day_guard.call("clear_lock_override")


func _init() -> void:
	# SceneTree先于Autoload入树；在_ready/load_game之前隔离，连玩家存档也不读取。
	root.child_entered_tree.connect(_isolate_test_autoload)
	frontend_config_sha = FileAccess.get_sha256("res://data/config.json")
	settings_user_exists = FileAccess.file_exists("user://system_settings.json")
	settings_user_sha = FileAccess.get_sha256("user://system_settings.json") if settings_user_exists else ""
	visual = "--visual" in OS.get_cmdline_user_args()
	call_deferred("_run_all_tests")


func _isolate_test_autoload(node: Node) -> void:
	if node.name == "LoopSaveManager":
		node.set("storage_path", _isolated_loop_path())
	elif node.name == "SystemSettings":
		node.set("storage_path", _isolated_settings_path())
		node.set("apply_display_hw", false)


func _isolated_loop_path() -> String:
	return "res://tests/.runtime/heyigang_capture_loop.json" if "--heyigang-shots" in OS.get_cmdline_user_args() else "res://tests/.runtime/smoke_loop.json"


func _isolated_settings_path() -> String:
	return "res://tests/.runtime/heyigang_capture_settings.json" if "--heyigang-shots" in OS.get_cmdline_user_args() else "res://tests/.runtime/smoke_system_settings.json"


func _expect(condition: bool, message: String) -> void:
	assertion_count += 1
	if not condition:
		failures.append(message)
		push_error("[SMOKE] FAIL: " + message)


func _run_all_tests() -> void:
	print("[SMOKE] 开始《十日伯劳记》Godot 4.7.2 自动化验收")
	for singleton: String in ["GameConfig", "LoopSaveManager", "TimeSystem", "TaskManager", "ClueManager", "NpcManager", "UIManager"]:
		_expect(root.get_node_or_null(singleton) != null, "Autoload " + singleton)
	config_mgr = root.get_node("GameConfig")
	ui_mgr = root.get_node("UIManager")
	settings_mgr = root.get_node("SystemSettings")
	settings_mgr.set("storage_path", _isolated_settings_path())
	save_mgr = root.get_node("LoopSaveManager")
	_expect(save_mgr.get("storage_path") == _isolated_loop_path(), "Autoload加载前已从测试入口隔离，未读玩家存档")
	time_sys = root.get_node("TimeSystem")
	task_mgr = root.get_node("TaskManager")
	clue_mgr = root.get_node("ClueManager")
	npc_mgr = root.get_node("NpcManager")
	demo_day_guard = root.get_node_or_null("DemoDayOneGuard")
	_expect(demo_day_guard != null, "Autoload DemoDayOneGuard (Demo特供)")
	_expect(not bool(config_mgr.get("config_data").get("demo_mode", {}).get("enabled", true)), "默认关闭 Demo 锁（正式 10 天循环）")
	config_mgr.call("set_demo_mode_override", false)
	# 测试只使用项目内独立存档，不覆盖玩家 user:// 存档。
	save_mgr.storage_path = _isolated_loop_path()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/.runtime/"))
	save_mgr.autosave_enabled = false
	save_mgr.restart_loop("smoke_formal_baseline")
	var fixture: Dictionary = {"version": 1, "persistent": {"loop_count": 1, "unlocked_clues": [], "solved_recipes": [], "met_npcs": [], "npc_notes_unlocked": {}}, "run": save_mgr.run_data.duplicate(true)}
	var file: FileAccess = FileAccess.open(save_mgr.storage_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(fixture))
	file.close()
	save_mgr.load_game()
	save_mgr.autosave_enabled = true
	if "--suspicion-chase-shots" in OS.get_cmdline_user_args():
		await _capture_suspicion_chase_shots()
		quit(0 if failures.is_empty() else 1)
		return
	if "--heyigang-shots" in OS.get_cmdline_user_args():
		await _capture_heyigang_shots()
		quit(0 if failures.is_empty() else 1)
		return
	if "--polish-shots" in OS.get_cmdline_user_args():
		await _test_visual_polish()
		quit(0 if failures.is_empty() else 1)
		return
	time_sys.day10_settlement_reached.connect(_on_settlement_counted)
	_test_data_and_timeline()
	_test_d1_d4_events()
	_test_meals_and_play_talks()
	_test_all_c_tasks()
	_test_replacements()
	_test_deduction()
	_test_idle_sheet_inventory()
	_test_monitor_and_npc_gates()
	_test_ending_and_persistence()
	await _test_scenes_and_ui()
	await _test_startup_screen()
	await _test_character_integration()
	await _test_player_npc_anti_clipping()
	config_mgr.call("set_demo_mode_override", true)
	# Cross-day fixtures are independent of the optional one-day Demo cap.
	if demo_day_guard != null:
		demo_day_guard.call("set_lock_override", false)
	await _test_demo_c_task_pipeline()
	await _test_actor_ground_contact()
	await _test_hud_money_progress()
	await _test_demo_npc_dialogues()
	if demo_day_guard != null:
		demo_day_guard.call("clear_lock_override")
	await _test_demo_day_one_boundary()
	await _test_death_ending_animation()
	config_mgr.call("clear_demo_mode_override")
	await _test_world_visual_layers()
	await _test_frontend_ui_upgrade()
	await _test_calendar_cutaway_v3()
	await _test_heyigang_action_sheet()
	await _test_opening_cutscene()
	await _test_system_settings_panel()
	await _test_secondhand_shop_scene()
	await _test_visual_polish()
	await _test_suspicion_chase_cutscene()
	if failures.is_empty():
		print("[SMOKE] %d ASSERTIONS PASSED" % assertion_count)
		print("[SMOKE] ALL TESTS PASSED!")
		quit(0)
	else:
		print("[SMOKE] FAILED COUNT = %d / %d" % [failures.size(), assertion_count])
		quit(1)


func _frontend_group_result(label: String, before: int) -> void:
	print("[SMOKE][FRONTEND] %s %s" % [label,"PASS" if failures.size()==before else "FAIL"])


func _frontend_verify_locks(world_only: bool) -> void:
	for path: String in ["res://前端升级/质检/boundary-before.json","res://前端升级/工作流/basemap_sha256_lock.json"]:
		if not FileAccess.file_exists(path):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		_expect(parsed is Dictionary,"前端 SHA256 锁可解析 "+path)
		if not parsed is Dictionary:
			continue
		var lock: Dictionary = parsed.get("reference_sha256",parsed)
		var basemap_count: int = 0
		for key: String in lock:
			var actual_path: String = key if key.begins_with("res://") else "res://"+key.replace("\\","/")
			var basemap: bool = actual_path.begins_with("res://assets/scenes/") and (actual_path.ends_with("_day.png") or actual_path.ends_with("_night.png")) and actual_path.get_base_dir()=="res://assets/scenes"
			if basemap:
				basemap_count += 1
			if world_only and not basemap:
				continue
			if actual_path=="res://assets/ui/atlas_manifest.json":
				actual_path = _w1_original_manifest(actual_path)
			if lock[key] is String and String(lock[key]).length()==64:
				_expect(FileAccess.get_sha256(actual_path)==String(lock[key]),"只读 SHA256 锁 "+actual_path)
		_expect(basemap_count==16,"锁完整覆盖16张世界底图 "+path)


func _w1_original_manifest(path: String) -> String:
	# The only permitted edit to this locked asset is an appended W1 metadata block.
	# Feed the unchanged assertion below the exact pre-extension bytes, never a new lock.
	var source: String = _frontend_manifest_before_ui(FileAccess.get_file_as_string(path))
	var parsed: Dictionary = JSON.parse_string(source)
	if not parsed.has("world_prompts"):
		return path
	_expect(parsed.keys()==["hud_money_derivatives","ui","ui2","ui4","world_prompts"],"清单只向后追加world_prompts顶层块")
	var newline: String = "\r\n" if source.contains("\r\n") else "\n"
	var start: int = source.rfind(","+newline+"  \"world_prompts\":")
	_expect(start>=0,"W1清单块独立追加，保留旧块原文格式")
	if start<0:
		return path
	var restored: String = source.substr(0,start)+newline+source.substr(source.rfind("}"))
	var original_path: String = "res://tests/.runtime/w1_original_atlas_manifest.json"
	var file: FileAccess = FileAccess.open(original_path,FileAccess.WRITE)
	file.store_string(restored)
	file.close()
	for entry: Dictionary in parsed["world_prompts"].get("slices",[]):
		var output: String = String(entry.get("output",""))
		_expect(output.begins_with("res://assets/ui/world_prompts/") and ResourceLoader.exists(output),"清单新增块仅登记已迁移W1交互PNG")
		_expect(FileAccess.get_sha256(output)==String(entry.get("sha256","")),"交互签清单记录对应成品SHA256")
	return original_path


func _frontend_manifest_before_ui(source: String) -> String:
	# Strip only the appended UI suffix before running the unchanged W1 lock checks.
	var parsed: Dictionary = JSON.parse_string(source)
	var present: Array[String] = []
	for key: String in ["standalone_overlays", "ui5_retro_hud_widgets", "ui6_items_sheet", "ui7_clues_polaroids"]:
		if parsed.has(key):
			present.append(key)
	if present.is_empty():
		return source
	var legacy: Array[String] = ["hud_money_derivatives", "ui", "ui2", "ui4"]
	if parsed.has("world_prompts"):
		legacy.append("world_prompts")
	_expect(parsed.keys()==legacy+present,"UI清单仅追加允许的顶层块，既有顺序不变")
	var newline: String = "\r\n" if source.contains("\r\n") else "\n"
	var start: int = source.find(","+newline+"  \""+present[0]+"\":")
	_expect(start>=0,"UI清单块为独立原文后缀")
	return source.substr(0,start)+newline+source.substr(source.rfind("}")) if start>=0 else source


func _frontend_check_ui_manifest() -> void:
	var path: String = "res://assets/ui/atlas_manifest.json"
	var source: String = FileAccess.get_file_as_string(path)
	var manifest: Dictionary = JSON.parse_string(source)
	var patch_path: String = "res://前端升级/成品/atlas_manifest_patch.json"
	if not FileAccess.file_exists(patch_path):
		return
	var patch: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(patch_path))
	for key: String in ["standalone_overlays", "ui5_retro_hud_widgets", "ui6_items_sheet", "ui7_clues_polaroids"]:
		if not manifest.has(key):
			continue # Version A remains valid before the optional migration.
		_expect(manifest[key]==patch.get(key),"UI清单块无损合入生产补丁 "+key)
		for entry: Dictionary in manifest[key].get("slices",[]):
			var output: String = String(entry.get("output",""))
			if FileAccess.file_exists(output):
				_expect(ResourceLoader.exists(output) and FileAccess.get_sha256(output)==String(entry.get("sha256","")),"清单对应已导入成品及SHA256 "+output)
	var original: Dictionary = JSON.parse_string(_frontend_manifest_before_ui(source))
	for key: String in ["hud_money_derivatives", "ui", "ui2", "ui4", "world_prompts"]:
		if original.has(key):
			_expect(manifest.get(key)==original[key],"UI合入保留既有块 "+key)


func _frontend_world(kind: String) -> Node2D:
	var packed: PackedScene = load("res://scenes/world/"+kind+".tscn") as PackedScene
	var world: Node2D = packed.instantiate() as Node2D
	root.add_child(world)
	return world


func _frontend_parallax(world: Node2D, cfg: Dictionary) -> void:
	var fg: Node2D = world.get_node_or_null("ForegroundParallax") as Node2D
	var kind: String = String(world.get("world_kind"))
	var pattern: String = String(cfg["foreground"]["textures"][kind])
	var formal: bool = ResourceLoader.exists(pattern % ("night" if bool(time_sys.call("is_night_slot")) else "day"))
	if kind!="StreetResidentialA" and not formal:
		_expect(fg==null,"无正式视差图时不创建 "+kind)
		return
	_expect(fg!=null,"室外视差层存在 "+kind)
	if fg==null:
		return
	_expect(fg.z_index==1400 and not fg.z_as_relative,"视差绝对Z=1400 "+kind)
	var sprite: Sprite2D = fg.get_node("ForegroundSprite") as Sprite2D
	var display: Vector2 = sprite.texture.get_size()*sprite.scale
	if not formal:
		_expect(sprite.scale==Vector2.ONE*1.125,"S0只读回退图1.125倍")
	for x: float in [1152.0,1512.0,1872.0]:
		var camera: Camera2D = world.get("camera") as Camera2D
		camera.position.x = x
		world.get("visual_rig").call("update_frame",camera)
		var expected: Vector2 = Vector2(-(x-1512)*(float(cfg["foreground"]["factor"])-1)-(display.x-3024)*0.5,-(display.y-1296)*0.5)
		_expect(fg.position.is_equal_approx(expected),"按实际显示宽高计算视差 "+kind+"/%s" % x)
		_expect(fg.position.x<=x-1152 and fg.position.x+display.x>=x+1152,"视差水平零露边 "+kind+"/%s" % x)
		_expect(fg.position.y<=0 and fg.position.y+display.y>=1296,"视差垂直零露边 "+kind)


func _test_world_visual_layers() -> void:
	print("[SMOKE] 前端世界层专项：13组")
	var start: int = assertion_count
	ui_mgr.call("close_all")
	ui_mgr.set("main",null)
	demo_day_guard.call("set_lock_override",false)
	config_mgr.call("set_demo_mode_override",false)
	save_mgr.call("restart_loop","world_visual")
	var cfg: Dictionary = config_mgr.call("get_section","world_visual")
	var before: int = failures.size()
	_expect(not cfg.is_empty() and int(cfg.get("version",0))==1,"world_visual version=1")
	_frontend_verify_locks(true)
	for scene_key: String in ["street_a","street_b","tram"]:
		for period: String in ["day","night"]:
			_frontend_check_texture("res://assets/scenes/parallax/fg_%s_%s.png" % [scene_key,period],Vector2i(3400,1296))
	for effect: String in ["sunbeam_wedge","dappled_leaf_mask","tungsten_halo","rain_streak","puddle_ripple_ring","dust_mote"]:
		var sizes: Dictionary = {"sunbeam_wedge":Vector2i(512,1024),"dappled_leaf_mask":Vector2i(1024,512),"tungsten_halo":Vector2i(512,512),"rain_streak":Vector2i(16,128),"puddle_ripple_ring":Vector2i(128,64),"dust_mote":Vector2i(32,32)}
		_frontend_check_texture("res://assets/scenes/fx/fx_%s.png" % effect,sizes[effect])
	for period: String in ["day","night"]:
		for state: String in ["intact","damaged","rain_washed"]:
			var path: String = "res://assets/scenes/states/flowerbed_state_%s_%s.png" % [state,period]
			if ResourceLoader.exists(path):
				var texture: Texture2D = load(path) as Texture2D
				var image: Image = texture.get_image() if texture!=null else null
				_expect(image!=null and image.get_size() in [Vector2i(520,420),Vector2i(1040,840)] and image.detect_alpha()!=Image.ALPHA_NONE,"花坛成品允许原尺寸或2倍超采样")
		for state: String in ["construction","police_d10"]:
			_frontend_check_texture("res://assets/scenes/states/tram_seal_%s_%s.png" % [state,period],Vector2i(1280,360))
		for state: String in ["broken","repaired"]:
			_frontend_check_texture("res://assets/scenes/states/monitor_state_%s_%s.png" % [state,period],Vector2i(160,160))
	for prompt: String in ["tag_hotspot_kraft_9slice","badge_key_brass_e","pin_distant_glint","marker_npc_story_seal","marker_npc_task_clip","cursor_walk_chalk_ring"]:
		var sizes: Dictionary = {"tag_hotspot_kraft_9slice":Vector2i(256,84),"badge_key_brass_e":Vector2i(44,44),"pin_distant_glint":Vector2i(32,32),"marker_npc_story_seal":Vector2i(64,64),"marker_npc_task_clip":Vector2i(64,64),"cursor_walk_chalk_ring":Vector2i(96,48)}
		_frontend_check_texture("res://assets/ui/world_prompts/%s.png" % prompt,sizes[prompt])
	for kind: String in ["ZhiyongHome","XuyaHome","GulinHome","ZhangRepairShop","StairwellA","StairwellB"]:
		var ground: Dictionary = config_mgr.get("config_data")["scene_grounding"][kind]
		_expect(ground.keys()==["floor_profile"],"室内只追加后墙脚线 "+kind)
		for point: Array in ground["floor_profile"]:
			_expect(float(point[1])<=1044,"室内脚线不收窄140px走廊 "+kind)
	_frontend_group_result("WORLD 01/13 配置与16底图锁",before)
	_go(1,2)
	before = failures.size()
	var z_values: Dictionary = {"BasemapPatchLayer":-98,"SlotGradeOverlay":-95,"LightingFXBack":-90,"NarrativeStateLayer":-85,"PuddleLayer":-50,"GroundFeedbackLayer":-40,"LightingFXFront":1350}
	for kind: String in ["StreetResidentialA","StreetResidentialB","TramCrossing","ZhiyongHome","XuyaHome","GulinHome","ZhangRepairShop","StairwellA","StairwellB"]:
		var world: Node2D = _frontend_world(kind)
		for node_name: String in z_values:
			var layer: CanvasItem = world.get_node_or_null(node_name) as CanvasItem
			_expect(layer!=null and layer.z_index==int(z_values[node_name]) and not layer.z_as_relative,"世界独立图层 "+kind+"/"+node_name)
		if kind == "TramCrossing":
			var patch_sp: Sprite2D = world.get_node_or_null("BasemapPatchLayer/TramRightSignalFix") as Sprite2D
			_expect(patch_sp != null and patch_sp.visible and patch_sp.texture != null and patch_sp.texture.resource_path.ends_with("tram_right_signal_fix_day.png"), "道口右侧信号灯日间无损贴片加载")
			var sig_halo: Sprite2D = world.get_node_or_null("LightingFXFront/LampHalo_signal_right") as Sprite2D
			_expect(sig_halo != null and (sig_halo.position + sig_halo.texture.get_size() * sig_halo.scale * 0.5).is_equal_approx(Vector2(2533, 631)), "道口右侧信号灯光晕精准对齐灯芯")
		elif kind == "GulinHome":
			var gulin_halo: Sprite2D = world.get_node_or_null("LightingFXFront/LampHalo_living_lamp") as Sprite2D
			_expect(gulin_halo != null and (gulin_halo.position + gulin_halo.texture.get_size() * gulin_halo.scale * 0.5).is_equal_approx(Vector2(1532, 382)), "顾琳家客厅吊灯光晕精准对齐灯芯")
		_expect(world.get_node("RainOverlay").z_index<0 and world.get_node("SealOverlay").z_index>1500,"雨根与封条文字Z契约 "+kind)
		var scene: PackedScene = load("res://scenes/world/"+kind+".tscn") as PackedScene
		var pristine: Node = scene.instantiate()
		for name: String in ["BackgroundDay","BackgroundNight"]:
			var bg: Sprite2D = world.get_node(name) as Sprite2D
			_expect(bg.modulate==Color.WHITE and bg.texture.resource_path==pristine.get_node(name).texture.resource_path,"底图颜色和引用不变 "+kind+"/"+name)
		pristine.free()
		if kind in ["StreetResidentialA","StreetResidentialB","TramCrossing"]:
			_frontend_parallax(world,cfg)
		else:
			_expect(not world.has_node("ForegroundParallax"),"室内无近景视差 "+kind)
		world.queue_free()
		await process_frame
		await process_frame
	_frontend_group_result("WORLD 02/13 九场景绝对Z与只读底图",before)
	before = failures.size()
	save_mgr.call("restart_loop","world_grade")
	var street: Node2D = _frontend_world("StreetResidentialA")
	var grade: ColorRect = street.get_node("SlotGradeOverlay") as ColorRect
	_expect(grade.visible and grade.color.is_equal_approx(Color(0.95,0.96,1)),"D1_1晨间调色")
	_go(1,2)
	_expect(not grade.visible,"D1_2白色调色层隐藏")
	await _capture("20_world_day_parallax")
	_go(1,5)
	_expect(grade.visible and grade.color.is_equal_approx(Color(1,0.94,0.85)),"D1_5傍晚调色")
	task_mgr.call("complete_event","A_2")
	_go(1,6)
	var snapshot: Sprite2D = street.get_node_or_null("TimeCrossfadeSnapshot") as Sprite2D
	_expect(street.get_node("BackgroundNight").visible and not grade.visible,"D1_6首帧同步夜底图")
	_expect(snapshot!=null and snapshot.z_index==-94 and snapshot.texture==street.get_node("BackgroundDay").texture,"独立日夜交叉快照")
	await create_timer(0.55).timeout
	_expect(not street.has_node("TimeCrossfadeSnapshot"),"0.45s快照释放")
	_expect(street.get_node("BackgroundDay").modulate==Color.WHITE and street.get_node("BackgroundNight").modulate==Color.WHITE,"调色与交叉淡化不修改底图")
	_frontend_group_result("WORLD 03/13 分时调色与交叉淡化",before)
	before = failures.size()
	_frontend_parallax(street,cfg)
	_frontend_group_result("WORLD 04/13 三机位视差覆盖",before)
	before = failures.size()
	var flowerbed: Node2D
	for hot: Node2D in street.get_node("Hotspots").get_children():
		if String(hot.get("title")).contains("花坛"):
			flowerbed = hot
			_expect(hot.position==Vector2(2160,1040),"花坛热区对准真实花坛")
		elif String(hot.get("title")).contains("商业街"):
			_expect(hot.position==Vector2(2560,900),"商业街热区移入楼梯通道")
	_expect(flowerbed!=null,"花坛热点存在")
	street.call("set_flowerbed_closeup",true)
	await create_timer(0.5).timeout
	_expect(bool(street.get("closeup_active")) and street.get("camera").zoom.is_equal_approx(Vector2.ONE*1.60) and street.get("camera").position.is_equal_approx(Vector2(2130,1020)),"花坛特写新构图")
	_expect(street.get_node("ForegroundParallax").modulate.a<=0.01,"花坛特写0.25s近景退让")
	street.call("set_flowerbed_closeup",false)
	await create_timer(0.5).timeout
	_expect(street.get_node("ForegroundParallax").modulate.a>=0.99 and street.get("camera").zoom.is_equal_approx(Vector2.ONE*0.833333),"退出特写恢复视差与相机")
	_frontend_group_result("WORLD 05/13 花坛坐标与退让",before)
	before = failures.size()
	street.queue_free()
	await process_frame
	await process_frame
	for sample: Array in [[1,"intact"],[4,"damaged"],[7,"rain_washed"]]:
		_go(int(sample[0]),2)
		street = _frontend_world("StreetResidentialA")
		var state: String = String(sample[1])
		var path: String = String(cfg["narrative_states"]["flowerbed"]["texture"]) % [state,"day"]
		var node: Node = street.get_node_or_null("NarrativeStateLayer/FlowerbedState")
		_expect(node!=null and node.get_meta("state")==state if ResourceLoader.exists(path) else node==null,"花坛正式/回退状态 "+state)
		if state=="damaged":
			await _capture("23_world_flowerbed_damaged")
		street.queue_free()
		await process_frame
		await process_frame
	for day: int in [9,10]:
		_go(day,2)
		var tram: Node2D = _frontend_world("TramCrossing")
		var state_node: Node = tram.get_node_or_null("NarrativeStateLayer/TramSealState")
		if state_node==null:
			state_node = tram.get_node_or_null("NarrativeStateLayer/TramSealTape")
		_expect(state_node!=null and state_node.get_meta("state")==("construction" if day==9 else "police_d10"),"道口双态 D%d" % day)
		_expect(state_node!=null and not tram.get_node("SealOverlay").is_ancestor_of(state_node),"封条贴片在角色身后")
		tram.queue_free()
		await process_frame
		await process_frame
	save_mgr.call("restart_loop","world_monitor")
	var home: Node2D = _frontend_world("ZhiyongHome")
	for pair: Array in [["monitor_broken","broken"],["zhang_repaired_monitor","repaired"]]:
		save_mgr.call("set_flag","monitor_broken",false)
		save_mgr.call("set_flag",String(pair[0]),true)
		home.call("refresh_interactions")
		var path: String = String(cfg["narrative_states"]["monitor"]["texture"]) % [String(pair[1]),"day"]
		var node: Node = home.get_node_or_null("NarrativeStateLayer/MonitorState")
		_expect(node!=null and node.get_meta("state")==pair[1] if ResourceLoader.exists(path) else node==null,"监控正式/回退状态 "+String(pair[1]))
	_frontend_group_result("WORLD 06/13 叙事三态与双态",before)
	before = failures.size()
	_go(1,6)
	var father: Node2D = null
	for actor: Node2D in home.get_node("NpcAnchors").get_children():
		if actor.get("npc_id")=="heyigang":
			father = actor
	_expect(father!=null,"S1夜间父亲驻场")
	if father!=null:
		var avatar: Sprite2D = father.get_node("AvatarSprite") as Sprite2D
		_expect(avatar.modulate.is_equal_approx(Color("9eadc9")) and father.modulate==Color.WHITE,"NPC夜间契约色不变")
		_expect(avatar.material is ShaderMaterial and float(avatar.material.get_shader_parameter("rim_strength"))>0,"ready完成当帧挂载并同步最强受光")
		var scale_before: Vector2 = avatar.scale
		await create_timer(1.0).timeout
		_expect(avatar.scale==scale_before and avatar.scale.is_equal_approx(Vector2.ONE*float(father.get("world_height_px"))/716),"呼吸只改变顶点，节点scale恒定")
	_expect(home.get_node("PlayerZhiyong/AnimatedSprite2D").modulate.is_equal_approx(Color("9eadc9")),"主角夜间受光契约色")
	await _capture("22_world_night_light_zone")
	home.queue_free()
	await process_frame
	await process_frame
	_frontend_group_result("WORLD 07/13 角色受光与呼吸契约",before)
	before = failures.size()
	_go(7,1)
	street = _frontend_world("StreetResidentialA")
	var rain: ColorRect = street.get_node("RainOverlay") as ColorRect
	_expect(rain.visible and is_zero_approx(rain.color.a),"D7雨根可见且透明")
	var tint: ColorRect = rain.get_node("OutdoorRainTint") as ColorRect
	_expect(tint.visible and tint.color.is_equal_approx(Color(0.12,0.2,0.3,0.28)),"室外冷雨遮罩")
	_expect(rain.get_node("RainFar").emitting and rain.get_node("RainNear").emitting and rain.get_node("RainNear").z_index==1420 and not rain.get_node("RainNear").z_as_relative,"远近双层雨绝对Z")
	_expect(street.get_node("PuddleLayer").get_child_count()==cfg["rain"]["puddles"]["StreetResidentialA"].size(),"D7水洼数量按表生成")
	var puddle: Array = cfg["rain"]["puddles"]["StreetResidentialA"][0]
	var player: Node2D = street.get("player") as Node2D
	player.position = Vector2(float(puddle[0])+40,float(puddle[1])+34)
	street.get("visual_rig").call("update_frame",street.get("camera"))
	_expect(player.get_node("WetReflection").visible,"脚底位于水洼时显示倒影")
	await _capture("21_world_d7_rain_puddle")
	save_mgr.call("restart_loop","world_outdoor_clear")
	_expect(not rain.visible and not tint.visible and not player.get_node("WetReflection").visible,"室外D1关闭雨根遮罩倒影")
	for particle: CPUParticles2D in rain.find_children("*","CPUParticles2D",true,false):
		_expect(not particle.emitting and not particle.visible,"晴天室外远近雨与屋檐滴水停止")
	street.queue_free()
	await process_frame
	await process_frame
	_go(7,1)
	home = _frontend_world("ZhiyongHome")
	_expect(home.get_node("RainOverlay").visible and not home.get_node("RainOverlay/OutdoorRainTint").visible,"室内禁用全屏雨蓝遮罩")
	var visible_windows: int = 0
	for clip: Node in home.get_node("RainOverlay").get_children():
		if clip.name.begins_with("WindowRainClip_") and clip.visible:
			visible_windows += 1
			_expect(clip.clip_contents,"窗洞落雨裁剪")
	_expect(visible_windows==cfg["rain"]["windows"]["ZhiyongHome"].size(),"全部窗洞按表落雨")
	save_mgr.call("restart_loop","world_clear_rain")
	_expect(not home.get_node("RainOverlay").visible and not home.get_node("RainOverlay/OutdoorRainTint").visible and not home.get_node("PlayerZhiyong/WetReflection").visible,"D1关闭雨与倒影")
	for particle: Node in home.find_children("*","CPUParticles2D",true,false):
		if particle.get_parent().name.begins_with("WindowRainClip_"):
			_expect(not particle.emitting and not particle.visible,"晴天窗雨停止")
	home.queue_free()
	await process_frame
	await process_frame
	_frontend_group_result("WORLD 08/13 分层暴雨窗雨水洼倒影",before)
	before = failures.size()
	street = _frontend_world("StreetResidentialA")
	player = street.get("player") as Node2D
	var hotspot: Node2D
	for hot: Node2D in street.get_node("Hotspots").get_children():
		if String(hot.get("title")).contains("轻轨方向"):
			hotspot = hot
	for distance: float in [100,600,1200]:
		player.position = Vector2(hotspot.position.x-distance,1224)
		hotspot.call("refresh_proximity_prompt",true)
		var caption: Label = hotspot.get("caption") as Label
		_expect(hotspot.get_node("CaptionTag").visible==caption.visible,"吊牌同步标题显隐 %s" % distance)
		_expect(caption.z_index==1500 and not caption.z_as_relative,"世界交互签绝对Z1500")
		_expect(hotspot.get_node("DistantGlint").visible==(distance==600),"远距微光钉范围 %s" % distance)
	# Also inspect the end of a real fade, when Tween callbacks run after _process.
	player.set_physics_process(false)
	player.position = player.call("get_interaction_position", hotspot)
	hotspot.call("refresh_proximity_prompt", true)
	player.position.x -= 600
	hotspot.call("refresh_proximity_prompt")
	await create_timer(0.16).timeout
	_expect(not hotspot.get("caption").visible and not hotspot.get_node("CaptionTag").visible,"淡出结束同帧标题与吊牌同时隐藏")
	_expect(is_equal_approx(hotspot.get("caption").modulate.a,hotspot.get_node("CaptionTag").modulate.a),"标题与吊牌淡出透明度完全同步")
	player.set_physics_process(true)
	_frontend_group_result("WORLD 09/13 交互签微光与模态",before)
	before = failures.size()
	var sprite: AnimatedSprite2D = player.get_node("AnimatedSprite2D") as AnimatedSprite2D
	sprite.play("run_side")
	sprite.frame = 0
	sprite.frame = 1
	var emitted: bool = false
	for particle: CPUParticles2D in street.get_node("GroundFeedbackLayer/FootstepPool").get_children():
		emitted = emitted or particle.emitting
	_expect(emitted,"室外侧跑关键帧触发脚步粒子池")
	_expect(is_equal_approx(player.get_node("GroundContactShadow").global_position.y,float(player.call("get_foot_y"))),"阴影脉冲不改脚底位置")
	player.call("move_to_and_interact",hotspot,Callable(self,"_frontend_noop"))
	_expect(street.get_node("GroundFeedbackLayer").has_node("ChalkRing"),"自动接近同步生成粉笔落点圈")
	street.queue_free()
	await process_frame
	await process_frame
	home = _frontend_world("ZhiyongHome")
	sprite = home.get_node("PlayerZhiyong/AnimatedSprite2D") as AnimatedSprite2D
	sprite.play("run_side")
	sprite.frame = 1
	for particle: CPUParticles2D in home.get_node("GroundFeedbackLayer/FootstepPool").get_children():
		_expect(not particle.emitting,"室内不发射脚步尘")
	home.queue_free()
	await process_frame
	await process_frame
	_frontend_group_result("WORLD 10/13 脚步阴影与落点反馈",before)
	before = failures.size()
	var main: Node = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var fade: ColorRect = main.get_node("TransitionLayer/FadeRect") as ColorRect
	_expect(Vector3(fade.color.r,fade.color.g,fade.color.b).is_equal_approx(Vector3(0.055,0.045,0.035)),"暖黑转场RGB")
	main.call("change_world_scene","S10")
	_expect(not main.get_node("TransitionLayer/LocationStamp").visible,"直接切场不触发铭牌")
	fade.color.a = 1
	main.call("change_world_scene","S11")
	_expect(main.get_node("TransitionLayer/LocationStamp").visible and main.get_node("TransitionLayer/LocationStamp/LocationStampLabel").text.begins_with("B栋单元楼道"),"暖黑幕内主动切场显示地点签")
	fade.color.a = 0
	main.queue_free()
	await process_frame
	await process_frame
	_frontend_group_result("WORLD 11/13 暖黑转场与地点签",before)
	before = failures.size()
	var original_config: Dictionary = config_mgr.get("config_data").duplicate(true)
	var modified: Dictionary = original_config.duplicate(true)
	modified["world_visual"]["foreground"]["textures"]["StreetResidentialB"] = "res://assets/scenes/parallax/missing_%s.png"
	config_mgr.set("config_data",modified)
	var missing: Node2D = _frontend_world("StreetResidentialB")
	_expect(not missing.has_node("ForegroundParallax") and missing.has_node("SlotGradeOverlay") and missing.has_node("LightingFXFront"),"缺失正式视差图时其余图层可用")
	missing.queue_free()
	await process_frame
	await process_frame
	config_mgr.set("config_data",original_config)
	await _w1_test_missing_assets(original_config)
	_frontend_group_result("WORLD 12/13 缺图内存回退",before)
	before = failures.size()
	await _w1_test_asset_matrix(cfg)
	_expect(save_mgr.get("storage_path")=="res://tests/.runtime/smoke_loop.json","世界层全程隔离存档")
	_expect(FileAccess.get_sha256("res://data/config.json")==frontend_config_sha,"世界层未写回磁盘配置")
	_frontend_group_result("WORLD 13/13 隔离与可选视觉截图",before)
	await _test_w21_proportion_alignment()
	demo_day_guard.call("clear_lock_override")
	config_mgr.call("clear_demo_mode_override")
	print("[SMOKE] 世界层新增 %d ASSERTIONS（13组）" % (assertion_count-start))


func _w1_collect_assets(node: Node) -> void:
	if node.has_meta("asset_mode") and node.get_meta("asset_mode")=="base_map_preserved":
		# Plan 21 deliberately references the base map instead of drawing intact PNGs.
		var pattern: String = config_mgr.get("config_data")["world_visual"]["narrative_states"]["flowerbed"]["texture"]
		w1_asset_usage[pattern % ["intact","night" if bool(time_sys.call("is_night_slot")) else "day"]] = "base_map_preserved (no overlay)"
	var texture: Texture2D
	if node is Sprite2D or node is TextureRect or node is NinePatchRect or node is CPUParticles2D:
		texture = node.get("texture") as Texture2D
	_w1_record_texture(texture, String(node.name))
	if node is CanvasItem and node.material is ShaderMaterial:
		var material: ShaderMaterial = node.material as ShaderMaterial
		if material.shader.resource_path == "res://shaders/world_puddle_ripple.gdshader":
			_w1_record_texture(material.get_shader_parameter("ripple_texture") as Texture2D, "Puddle/ripple_texture")
	for child: Node in node.get_children():
		_w1_collect_assets(child)


func _w1_record_texture(texture: Texture2D, consumer: String) -> void:
	if texture == null:
		return
	if texture is AtlasTexture:
		_w1_record_texture(texture.atlas,consumer+"/atlas")
	var path: String = texture.resource_path
	if path.begins_with("res://assets/scenes/parallax/") or path.begins_with("res://assets/scenes/states/") or path.begins_with("res://assets/scenes/fx/") or path.begins_with("res://assets/ui/world_prompts/"):
		w1_asset_usage[path] = consumer


func _w1_test_asset_matrix(cfg: Dictionary) -> void:
	# Exercise all day/night states and inspect actual node/uniform references.
	w1_asset_usage.clear()
	var samples: Array = []
	for slot: int in [2,6]:
		for day: int in [1,4,7]:
			samples.append(["StreetResidentialA",day,slot])
		for day: int in [9,10]:
			samples.append(["TramCrossing",day,slot])
		samples.append(["StreetResidentialB",7,slot])
		samples.append(["ZhiyongHome",1,slot])
	for sample: Array in samples:
		_go(int(sample[1]),int(sample[2]))
		_expect(save_mgr.get("storage_path")=="res://tests/.runtime/smoke_loop.json","W1矩阵每次切时段保持隔离存档")
		var world: Node2D = _frontend_world(String(sample[0]))
		var rig: Node = world.get("visual_rig") as Node
		if sample[0]=="ZhiyongHome":
			for state: String in ["broken","repaired"]:
				save_mgr.call("set_flag","monitor_broken",state=="broken")
				save_mgr.call("set_flag","zhang_repaired_monitor",state=="repaired")
				world.call("refresh_interactions")
				_w1_collect_assets(world)
		else:
			_w1_collect_assets(world)
		if String(sample[0]) in ["StreetResidentialA","StreetResidentialB","TramCrossing"]:
			_frontend_parallax(world,cfg)
			var state_node: Node = world.get_node("NarrativeStateLayer").get_child(0) if world.get_node("NarrativeStateLayer").get_child_count()>0 else null
			if state_node is Sprite2D:
				_expect(state_node.modulate.is_equal_approx(Color(0.68,0.74,0.80) if sample[1]==7 and sample[2]==2 else Color.WHITE),"叙事贴片与暴雨日间调色一致")
		var player: Node2D = world.get("player") as Node2D
		player.set_physics_process(false)
		var target: Node2D = world.get_node("Hotspots").get_child(0) as Node2D
		player.position = player.call("get_interaction_position",target)-Vector2(600,0)
		player.call("move_to_and_interact",target,Callable(self,"_frontend_noop"))
		for kind: String in ["event","task"]:
			var actor: Node2D = (load("res://scenes/entities/NpcAnchor.tscn") as PackedScene).instantiate() as Node2D
			actor.set("npc_id","heyigang")
			actor.set("title","世界标记验收")
			actor.set("payload",{"kind":kind})
			actor.position = Vector2(1020,1100)
			world.get_node("NpcAnchors").add_child(actor)
			var avatar: Sprite2D = actor.get_node("AvatarSprite") as Sprite2D
			var material: Material = avatar.material
			rig.call("sync_all_actors")
			rig.call("sync_all_actors")
			_expect(material is ShaderMaterial and avatar.material==material and actor.has_node("WetReflection"),"ready后幂等绑定角色材质与唯一倒影")
			var marker: Node2D = actor.get_node("StoryMarker" if kind=="event" else "TaskMarker") as Node2D
			_expect(marker.z_index==1500 and not marker.z_as_relative and is_equal_approx(marker.position.y,float(actor.get("caption_base_y"))-30),"NPC头顶标记位置与绝对Z "+kind)
			player.position.x = actor.position.x
			actor.call("refresh_proximity_prompt",true)
			_expect(not marker.visible,"NPC标记进入交互半径时隐藏 "+kind)
			player.position.x = actor.position.x+600
			actor.call("refresh_proximity_prompt",true)
			_expect(marker.visible,"NPC标记远距可见 "+kind)
			_w1_collect_assets(actor)
			world.get_node("NpcAnchors").remove_child(actor)
			actor.queue_free()
		_w1_collect_assets(world)
		if int(sample[1])==7 and String(sample[0]) in cfg["rain"]["outdoor"]:
			var puddle: Sprite2D = world.get_node("PuddleLayer").get_child(0) as Sprite2D
			var mat: ShaderMaterial = puddle.material as ShaderMaterial
			_expect(bool(mat.get_shader_parameter("use_ripple_texture"))==ResourceLoader.exists("res://assets/scenes/fx/fx_puddle_ripple_ring.png"),"正式涟漪贴图实际接入水洼uniform")
		world.queue_free()
		await process_frame
		await process_frame
	var paths: Array[String] = []
	for key: String in ["street_a","street_b","tram"]:
		for period: String in ["day","night"]:
			paths.append("res://assets/scenes/parallax/fg_%s_%s.png" % [key,period])
	for definition: Dictionary in cfg["narrative_states"].values():
		for rule: Dictionary in definition["rules"]:
			for period: String in ["day","night"]:
				var pattern: String = String(definition.get("derived_texture",definition["texture"])) if String(rule["state"])!="intact" else String(definition["texture"])
				paths.append(pattern % [String(rule["state"]),period])
	for kind: String in ["sunbeam_wedge","dappled_leaf_mask","tungsten_halo","rain_streak","puddle_ripple_ring","dust_mote"]:
		paths.append("res://assets/scenes/fx/fx_%s.png" % kind)
	for key: String in ["tag_texture","badge_texture","glint_texture","story_marker","task_marker","chalk_ring"]:
		paths.append(String(cfg["prompts"][key]))
	_expect(paths.size()==32,"Batch W1状态清单完整32项")
	var report: Array[Dictionary] = []
	var formal_count: int = 0
	for path: String in paths:
		var formal: bool = ResourceLoader.exists(path)
		if formal:
			formal_count += 1
			_expect(w1_asset_usage.has(path),"W1正式PNG被运行时实际引用 "+path)
			var source: String = path.replace("res://assets/","res://前端升级/成品/")
			if FileAccess.file_exists(source):
				_expect(FileAccess.get_sha256(path)==FileAccess.get_sha256(source),"W1成品迁移SHA256一致 "+path)
		report.append({"path":path,"mode":"base_map_preserved" if path.contains("flowerbed_state_intact_") else ("formal" if formal else "fallback"),"consumer":w1_asset_usage.get(path,"graceful fallback"),"sha256":FileAccess.get_sha256(path) if formal else ""})
	var file: FileAccess = FileAccess.open("res://tests/.runtime/w1_runtime_assets.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"formal_count":formal_count,"fallback_count":32-formal_count,"assets":report},"\t"))
	file.close()
	print("[SMOKE][W1] 32项矩阵：正式绘制 %d，完好态原底图保留 2，优雅回退 %d" % [formal_count-2,32-formal_count])


func _w1_test_missing_assets(original: Dictionary) -> void:
	var modified: Dictionary = original.duplicate(true)
	for kind: String in ["StreetResidentialA","StreetResidentialB","TramCrossing"]:
		modified["world_visual"]["foreground"]["textures"][kind] = "res://assets/scenes/parallax/absent_%s.png"
	for key: String in modified["world_visual"]["narrative_states"]:
		modified["world_visual"]["narrative_states"][key]["texture"] = "res://assets/scenes/states/absent_%s_%s.png"
	modified["world_visual"]["narrative_states"]["flowerbed"]["derived_texture"] = "res://assets/scenes/states/derived/absent_%s_%s.png"
	for key: String in ["tag_texture","badge_texture","glint_texture","story_marker","task_marker","chalk_ring"]:
		modified["world_visual"]["prompts"][key] = "res://assets/ui/world_prompts/absent.png"
	if modified["world_visual"].has("basemap_patches") and modified["world_visual"]["basemap_patches"].has("TramCrossing"):
		for patch_entry: Dictionary in modified["world_visual"]["basemap_patches"]["TramCrossing"]:
			patch_entry["day"] = "res://assets/scenes/states/derived/absent_patch_day.png"
			patch_entry["night"] = "res://assets/scenes/states/derived/absent_patch_night.png"
	config_mgr.set("config_data",modified)
	_go(10,6)
	var street: Node2D = _frontend_world("StreetResidentialA")
	_frontend_parallax(street,modified["world_visual"])
	_expect(not street.has_node("NarrativeStateLayer/FlowerbedState"),"花坛贴图缺失时隐藏贴片")
	var player: Node2D = street.get("player") as Node2D
	player.set_physics_process(false)
	var hot: Node2D = street.get_node("Hotspots").get_child(0) as Node2D
	_expect(hot.get_node("CaptionTag") is Panel and hot.get_node("BadgeE") is Panel,"缺交互PNG时牛皮纸与黄铜E程序化回退")
	_expect(hot.get_node("DistantGlint").get_script().resource_path=="res://scripts/world/WorldPromptArt.gd","远距微光钉自绘回退")
	player.call("move_to_and_interact",hot,Callable(self,"_frontend_noop"))
	_expect(street.get_node("GroundFeedbackLayer/ChalkRing").get_script().resource_path=="res://scripts/world/WorldPromptArt.gd","粉笔圈缺图自绘回退")
	street.queue_free()
	await process_frame
	await process_frame
	for day: int in [9,10]:
		_go(day,6)
		var tram: Node2D = _frontend_world("TramCrossing")
		var tape: Node2D = tram.get_node_or_null("NarrativeStateLayer/TramSealTape") as Node2D
		_expect(tape!=null and tape.get_meta("state")==("construction" if day==9 else "police_d10") and tape.get_child_count()==2,"道口双态全缺图时生成两条斑马警戒线")
		if tape!=null:
			for line: Line2D in tape.get_children():
				_expect(line.width==14 and line.texture is GradientTexture1D,"警戒线纹理与宽度符合回退规格")
		var narrative: Node = tram.get("visual_rig").get("narrative") as Node
		var state: String = "construction" if day==9 else "police_d10"
		var day_path: String = "res://assets/scenes/states/tram_seal_%s_day.png" % state
		var asset: Dictionary = narrative.call("load_state_texture","res://assets/scenes/states/absent_night.png",day_path)
		if ResourceLoader.exists(day_path):
			_expect(asset["asset_mode"]=="day_fallback" and asset["texture"].resource_path==day_path,"缺夜版优先同状态日版 "+state)
		_expect(not tram.has_node("ForegroundParallax"),"道口视差缺图不建层")
		var missing_patch: Sprite2D = tram.get_node_or_null("BasemapPatchLayer/TramRightSignalFix") as Sprite2D
		_expect(missing_patch != null and not missing_patch.visible,"道口底图修补贴图缺失时优雅隐藏")
		tram.queue_free()
		await process_frame
		await process_frame
	save_mgr.call("set_flag","monitor_broken",true)
	var home: Node2D = _frontend_world("ZhiyongHome")
	_expect(not home.has_node("NarrativeStateLayer/MonitorState"),"监控缺图隐藏且其余图层正常")
	var weather: Node = home.get("visual_rig").get("weather") as Node
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://shaders/world_puddle_ripple.gdshader") as Shader
	weather.call("configure_ripple",mat,"res://assets/scenes/fx/absent_ring.png")
	_expect(not bool(mat.get_shader_parameter("use_ripple_texture")),"涟漪缺图使用纯局部UV程序化波纹")
	home.queue_free()
	await process_frame
	await process_frame
	var factory: RefCounted = (load("res://scripts/world/WorldFallbackTextures.gd") as Script).new()
	for kind: String in ["sunbeam_wedge","dappled_leaf_mask","tungsten_halo","rain_streak","puddle_ripple_ring","dust_mote"]:
		var texture: Texture2D = factory.call("texture",kind) as Texture2D
		_expect(texture!=null and texture.get_width()>0 and texture.get_height()>0,"FX缺图回退可用 "+kind)
	config_mgr.set("config_data",original)
	_go(1,2)
	# All six interiors retain window-only rain, including both stairwell scenes.
	_go(7,1)
	for kind: String in ["ZhiyongHome","XuyaHome","GulinHome","ZhangRepairShop","StairwellA","StairwellB"]:
		var interior: Node2D = _frontend_world(kind)
		_expect(not interior.get_node("RainOverlay/OutdoorRainTint").visible,"全部剖面室内禁全屏雨色 "+kind)
		var count: int = 0
		for clip: Node in interior.get_node("RainOverlay").get_children():
			if String(clip.name).begins_with("WindowRainClip_"):
				count += 1
				_expect(clip.visible and clip.clip_contents,"全部室内窗洞裁切雨 "+kind)
		_expect(count==original["world_visual"]["rain"]["windows"][kind].size(),"全部室内窗雨数量 "+kind)
		interior.queue_free()
		await process_frame
		await process_frame


func _w21_entity_rects(node: Node) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if node is AnimatedSprite2D and node.visible and node.sprite_frames!=null:
		var texture: Texture2D = node.sprite_frames.get_frame_texture(node.animation,node.frame)
		var image: Image = texture.get_image()
		var used: Rect2i = image.get_used_rect()
		var origin: Vector2 = node.offset + Vector2(used.position) - (texture.get_size()*0.5 if node.centered else Vector2.ZERO)
		var point: Vector2 = node.global_transform * origin
		rects.append(Rect2(point,Vector2(used.size)*node.global_scale))
	if node is Sprite2D and node.visible and node.texture!=null and not node.has_meta("contact_shadow"):
		var image: Image = node.texture.get_image()
		var used: Rect2i = image.get_used_rect()
		if used.has_area():
			var origin: Vector2 = node.get_rect().position + Vector2(used.position)
			var points: Array[Vector2] = [origin,origin+Vector2(used.size.x,0),origin+Vector2(0,used.size.y),origin+Vector2(used.size)]
			var minimum: Vector2 = Vector2(INF,INF)
			var maximum: Vector2 = Vector2(-INF,-INF)
			for point: Vector2 in points:
				var global_point: Vector2 = node.global_transform * point
				minimum = minimum.min(global_point)
				maximum = maximum.max(global_point)
			rects.append(Rect2(minimum,maximum-minimum))
	for child: Node in node.get_children():
		rects.append_array(_w21_entity_rects(child))
	return rects


func _w21_entity_bounds(node: Node) -> Rect2:
	var rects: Array[Rect2] = _w21_entity_rects(node)
	if rects.is_empty():
		return Rect2()
	var result: Rect2 = rects[0]
	for rect: Rect2 in rects:
		result = result.merge(rect)
	return result


func _test_w21_proportion_alignment() -> void:
	var start: int = assertion_count
	var rows: Array[Dictionary] = []
	ui_mgr.call("close_all")
	ui_mgr.set("main",null)
	for day: int in [9,10]:
		for slot: int in [2,6]:
			_go(day,slot)
			var tram: Node2D = _frontend_world("TramCrossing")
			var state: Node2D = tram.get_node("NarrativeStateLayer/TramSealState") as Node2D
			var bounds: Rect2 = _w21_entity_bounds(state)
			_expect(bounds.size.y<=168 and bounds.size.x>=980 and bounds.end.y>=1125 and bounds.end.y<=1155,"21/D1道口等比拼接高度、跨度与实体底缘")
			_expect(state.z_index==-85 and not state.z_as_relative and state.get_meta("state")==("construction" if day==9 else "police_d10"),"21/D1封条保留节点、状态与绝对Z")
			for piece: Node in state.get_children():
				if not piece.has_meta("contact_shadow"):
					_expect(piece is Sprite2D and piece.texture is AtlasTexture and piece.scale.is_equal_approx(Vector2.ONE*0.42),"21/D1每段Atlas等比0.42且末段裁剪不拉伸")
			_expect(state.get_child(0).has_meta("contact_shadow") and state.get_child(1).has_meta("contact_shadow"),"21/D1两端底座接触阴影在底层")
			rows.append({"kind":"tram","day":day,"slot":slot,"bounds":var_to_str(bounds),"bottom_y":bounds.end.y,"height":bounds.size.y})
			tram.queue_free()
			await process_frame
			await process_frame
	for day: int in [1,4,7]:
		for slot: int in [2,6]:
			_go(day,slot)
			var street: Node2D = _frontend_world("StreetResidentialA")
			var state: Node2D = street.get_node("NarrativeStateLayer/FlowerbedState") as Node2D
			if day==1:
				_expect(state.get_meta("state")=="intact" and state.get_meta("asset_mode")=="base_map_preserved" and _w21_entity_rects(state).is_empty(),"21/D2完好态只保留原弧形花坛，无假图遮盖")
			else:
				var bounds: Rect2 = _w21_entity_bounds(state)
				_expect(state.get_meta("asset_mode")=="derived_corner" and bounds.end.y>=1200 and bounds.end.y<=1228,"21/D2损毁与冲刷派生贴片实体落地")
				var image: Image = state.get("texture").get_image()
				var wall_right: float = 0.0
				for y: int in range(305):
					for x: int in range(image.get_width()):
						if image.get_pixel(x,y).a>0.02:
							wall_right = maxf(wall_right,state.global_position.x+float(x+1)*state.scale.x)
				_expect(wall_right<=2330 and state.get_child(0).has_meta("contact_shadow"),"21/D2上部墙体不侵入台阶，碎石有接触阴影")
				rows.append({"kind":"flowerbed","day":day,"slot":slot,"bottom_y":bounds.end.y,"wall_right_x":wall_right})
			var player: Node2D = street.get("player") as Node2D
			player.set_physics_process(false)
			var hotspot: Node2D
			for hot: Node2D in street.get_node("Hotspots").get_children():
				if hot.get("payload").get("kind")=="flowerbed":
					hotspot = hot
			player.position = player.call("get_interaction_position",hotspot)
			hotspot.call("refresh_proximity_prompt",true)
			var tag: Control = hotspot.get_node("CaptionTag") as Control
			_expect(hotspot.get_node("BadgeE").visible and not hotspot.get_node("InteractionIcon").visible and tag.get_global_rect().end.y<=float(player.call("get_foot_y"))-190,"21/D4黄铜E与旧图标互斥，花坛签不挡主角头部")
			_expect(tag.size.y==48 and tag.size.x<=344 and tag.visible==hotspot.get("caption").visible,"21/D4紧凑标题签与caption显隐同步")
			var head_y: float = _w21_entity_bounds(player).position.y
			_expect(tag.get_global_rect().end.y<=head_y-4 and hotspot.get("prompt").get_global_rect().end.y<=head_y-4 and hotspot.get_node("BadgeE").get_global_rect().end.y<=head_y-4,"21/D4标签、提示行和铜章均避开主角实际像素头顶")
			var glint: Sprite2D = hotspot.get_node("DistantGlint") as Sprite2D
			_expect((glint.texture.get_size()*glint.scale).is_equal_approx(Vector2(20,20)) and glint.modulate.a>=0.18 and glint.modulate.a<=0.38,"21/D4远距微光钉20px与0.18..0.38透明度")
			rows.append({"kind":"prompt","day":day,"slot":slot,"tag_rect":var_to_str(tag.get_global_rect()),"tag_bottom_y":tag.get_global_rect().end.y,"player_foot_y":player.call("get_foot_y"),"size":var_to_str(tag.size)})
			street.queue_free()
			await process_frame
			await process_frame
	_go(1,2)
	save_mgr.call("set_flag","monitor_broken",true)
	var home: Node2D = _frontend_world("ZhiyongHome")
	var monitor: Node2D = home.get_node("NarrativeStateLayer/MonitorState") as Node2D
	var monitor_bounds: Rect2 = _w21_entity_bounds(monitor)
	_expect(monitor_bounds.end.y>=792 and monitor_bounds.end.y<=810 and monitor_bounds.size.x<=120,"21/D3监控实体落座木台面且宽度不超过120px")
	_expect(monitor.get_child(0).has_meta("contact_shadow"),"21/D3监控柜台接触投影")
	rows.append({"kind":"monitor","bounds":var_to_str(monitor_bounds),"bottom_y":monitor_bounds.end.y,"width":monitor_bounds.size.x})
	home.queue_free()
	await process_frame
	await process_frame
	_expect(save_mgr.get("storage_path")=="res://tests/.runtime/smoke_loop.json","21/D5几何回归始终使用隔离存档")
	DirAccess.make_dir_recursive_absolute("res://tests/.runtime/w1_acceptance")
	var report: FileAccess = FileAccess.open("res://tests/.runtime/w1_acceptance/w21_geometry.json",FileAccess.WRITE)
	report.store_string(JSON.stringify(rows,"\t"))
	report.close()
	print("[SMOKE][W21] %d ASSERTIONS PASSED (4 geometry/occlusion groups)" % (assertion_count-start))


func _frontend_check_texture(path: String, size: Vector2i, alpha: bool = true) -> void:
	if not ResourceLoader.exists(path):
		return
	var texture: Texture2D = load(path) as Texture2D
	var image: Image = texture.get_image() if texture!=null else null
	_expect(image!=null and image.get_size()==size,"正式新增贴图尺寸 "+path)
	if image!=null and alpha:
		_expect(image.detect_alpha()!=Image.ALPHA_NONE,"正式新增贴图有透明通道内容 "+path)
	elif image!=null:
		_expect(image.detect_alpha()==Image.ALPHA_NONE,"物证插画满幅不透明 "+path)


func _test_frontend_ui_upgrade() -> void:
	print("[SMOKE] 前端UI层专项：13组")
	var start: int = assertion_count
	var before: int = failures.size()
	var cfg: Dictionary = config_mgr.call("get_section","ui_skin_v2")
	for key: String in ["enabled","motion_enabled","assets","nine_patch","item_icons","clue_illustrations","hud","motion","portrait_tint"]:
		_expect(cfg.has(key),"UI皮肤配置完整 "+key)
	_expect(cfg.get("item_icons",{}).size()==14,"正式道具14项映射")
	for key: String in cfg.get("nine_patch",{}):
		var margins: Array = cfg["nine_patch"][key]
		_expect(margins.size()==4,"九宫格4项 "+key)
		for margin: Variant in margins:
			_expect(float(margin)==float(int(margin)),"九宫格整数像素 "+key)
	_frontend_verify_locks(false)
	_frontend_check_ui_manifest()
	_expect(FileAccess.get_file_as_bytes("res://前端升级/.gdignore").is_empty(),"生产目录空gdignore保护")
	var sizes: Dictionary = {"task_liner":Vector2i(1420,780),"clue_liner":Vector2i(1420,780),"deduction_pad":Vector2i(1020,620),"deduction_index_liner":Vector2i(380,740),"npc_map_foldout":Vector2i(960,640),"inspect_tray":Vector2i(540,540),"victory_overlay":Vector2i(850,810),"hud_calendar":Vector2i(360,116),"hud_todo":Vector2i(356,216),"hud_item_tray":Vector2i(540,148),"popup_panel":Vector2i(512,512),"choice_strip":Vector2i(680,74),"metal_button":Vector2i(340,92),"bookmark_active":Vector2i(180,96),"bookmark_idle":Vector2i(180,96),"pin":Vector2i(48,48),"cotton_tile":Vector2i(64,16),"stamp_done":Vector2i(128,64),"stamp_solved":Vector2i(240,240),"avatar_unknown":Vector2i(256,256),"polaroid_frame":Vector2i(300,400),"polaroid_locked":Vector2i(300,400)}
	var status: Dictionary = {}
	for key: String in cfg["assets"]:
		var path: String = String(cfg["assets"][key])
		_frontend_check_texture(path,sizes[key])
		status[key] = "formal" if bool(ui_mgr.call("has_skin_asset",key)) else "fallback"
		print("[SMOKE][SKIN] %s = %s" % [key,status[key]])
	for item_id: String in cfg["item_icons"]:
		var path: String = String(cfg["item_icons"][item_id])
		_frontend_check_texture(path,Vector2i(512,512))
		var legacy: String = String(config_mgr.call("get_item_def",item_id)["icon_path"])
		_expect(ui_mgr.call("resolve_item_icon",item_id)==(path if ResourceLoader.exists(path) else legacy),"14件道具统一解析正式图标 "+item_id)
	for key: String in ["demolition_notice","flowerbed_broken","hairpin_half","store_night_window","worker_old_photo","cctv_static","flower_feud","stray_cat_night","ded_guarded_flowerbed","ded_relic_hairpin"]:
		# 16号规定插画本身是满幅不透明，透明仅由拍立得框承载。
		_frontend_check_texture(String(cfg["clue_illustrations"]["path_format"]) % key,Vector2i(248,248),false)
	for clue_id: String in clue_mgr.get("clues_by_id"):
		var category: String = String(clue_mgr.get("clues_by_id")[clue_id]["category"])
		var key: String = String(cfg["clue_illustrations"]["by_id"].get(clue_id,cfg["clue_illustrations"]["by_category"].get(category,"")))
		var path: String = String(cfg["clue_illustrations"]["path_format"]) % key if not key.is_empty() else ""
		_expect(ui_mgr.call("resolve_clue_illustration",clue_id)==(path if ResourceLoader.exists(path) else ""),"物证插画按ID及类别解析 "+clue_id)
	var status_file: FileAccess = FileAccess.open("res://tests/.runtime/frontend_skin_status.json",FileAccess.WRITE)
	status_file.store_string(JSON.stringify(status,"  "))
	status_file.close()
	_frontend_group_result("UI 01/13 配置正式贴图与全资产锁",before)
	before = failures.size()
	var blood: String = FileAccess.get_file_as_string("res://shaders/clue_blood_stage.gdshader")
	_expect(blood.contains("uniform float blood_intensity : hint_range(0.0, 1.0) = 1.0;") and blood.contains("fbm("),"血渍签名与FBM有界毛细渗流")
	var blur: String = FileAccess.get_file_as_string("res://shaders/gaussian_blur_darken.gdshader")
	_expect(blur.contains("uniform float blur_amount : hint_range(0.0, 5.0)") and blur.contains("uniform float dim_amount : hint_range(0.0, 0.9)"),"虚化保留死亡时间轴uniform")
	_expect(blur.count("textureLod(")==9,"9tap Kawase偏移采样")
	_expect(FileAccess.get_file_as_string("res://shaders/ice_blue_glow.gdshader").contains("pulse_speed : hint_range(0.0, 6.0) = 0.0"),"冰蓝双圈默认无脉动")
	for path: String in ["res://shaders/avatar_circle_feather.gdshader","res://shaders/portrait_edge_blend.gdshader","res://shaders/character_env_light.gdshader","res://shaders/world_sunbeam_sway.gdshader","res://shaders/world_leaf_shadow.gdshader","res://shaders/world_puddle_ripple.gdshader","res://shaders/world_lamp_flicker.gdshader"]:
		_expect(load(path) is Shader,"新增2DShader可加载 "+path)
		_expect(not FileAccess.get_file_as_string(path).contains("hint_screen_texture"),"新增Shader无屏幕纹理依赖 "+path)
	_frontend_group_result("UI 02/13 GLCompatibility Shader契约",before)
	ui_mgr.call("close_all")
	ui_mgr.set("main",null)
	demo_day_guard.call("set_lock_override",false)
	config_mgr.call("set_demo_mode_override",false)
	save_mgr.call("restart_loop","frontend_ui")
	# Build a fresh fixture through the isolated file, leaving business singleton reset ownership intact.
	save_mgr.call("save_game")
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(String(save_mgr.get("storage_path"))))
	fixture["persistent"]["unlocked_clues"] = []
	fixture["persistent"]["solved_recipes"] = []
	fixture["persistent"]["met_npcs"] = []
	_write_startup_fixture(JSON.stringify(fixture))
	save_mgr.call("load_game")
	var main: Node = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	before = failures.size()
	ui_mgr.call("open_diary","task")
	var hub: Control = ui_mgr.get("overlay_stack").back() as Control
	var targets: Dictionary = {"clue":"ClueGalleryPanel","deduction":"ClueDeductionPanel","npc":"NpcSandboxPanel","task":"TaskBookPanel"}
	for tab: String in targets:
		hub.call("select_tab",tab)
		var container: Control = hub.get_node("SubPageContainer") as Control
		_expect(container.get_child_count()==1 and container.get_child(0).scene_file_path=="res://scenes/ui/"+String(targets[tab])+".tscn","手账换页同帧新子页 "+tab)
	_expect(hub.has_node("PageTurnGhostLayer"),"手账独立ghost层")
	await create_timer(0.25).timeout
	_expect(hub.get_node("PageTurnGhostLayer").get_child_count()==0,"旧页折出后释放ghost")
	_frontend_group_result("UI 03/13 手账同帧换页与ghost",before)
	before = failures.size()
	ui_mgr.call("close_all")
	_go(1,2)
	if not "C-01" in task_mgr.get("accepted_task_ids"):
		task_mgr.call("accept_task","C-01")
	_expect(not task_mgr.call("complete_task","C-01").is_empty(),"UI专项真实完成一项零工")
	ui_mgr.call("open_diary","task")
	hub = ui_mgr.get("overlay_stack").back() as Control
	var page: Control = hub.get_node("SubPageContainer").get_child(0) as Control
	var cards: Node = page.get("cards") as Node
	_expect(cards.get_child_count()==task_mgr.get("accepted_task_ids").size()+task_mgr.get("completed_today_ids").size(),"印章不改变任务卡直接子节点计数")
	var done: int = 0
	for card: Node in cards.get_children():
		if card.has_node("DoneStamp"):
			done += 1
			_expect(card.has_node("DoneStrike") and card.get_child(0) is TextureRect,"完成卡内部印章划线与首子纸张契约")
			var stamp: Control = card.get_node("DoneStamp") as Control
			_expect(Rect2(Vector2.ZERO,card.size).encloses(stamp.get_rect()) and stamp.pivot_offset==stamp.size*0.5,"完成章居中旋转且留在卡片内")
	_expect(done==task_mgr.get("completed_today_ids").size(),"全部完成卡加盖已办妥章")
	_frontend_group_result("UI 04/13 任务本内部完成章",before)
	before = failures.size()
	clue_mgr.call("unlock_clue","CLUE_A8")
	hub.call("select_tab","clue")
	page = hub.get_node("SubPageContainer").get_child(0) as Control
	var ids: Array = clue_mgr.get("clues_by_id").keys()
	page.call("_turn_page",int(ids.find("CLUE_A8")/4))
	var found_a8: bool = false
	var found_locked: bool = false
	for card: Node in page.get("gallery").get_children():
		if card is Button:
			var clue_id: String = String(card.get_meta("clue_id",""))
			_expect(absf(card.rotation_degrees)<=2.5,"拍立得倾角在2.5度内")
			if clue_id=="CLUE_A8":
				found_a8 = true
				_expect(card.get_node("ClueCodeLabel").text=="A-08","线索动态编号A-08")
			if not bool(clue_mgr.call("is_clue_unlocked",clue_id)):
				found_locked = true
				_expect(card.get_child(0).texture.resource_path==ui_mgr.call("skin_path","polaroid_locked","res://assets/ui/atlas_slices/ui/polaroid_warning.png"),"未解锁背板正式/回退路径")
	_expect(found_a8 and found_locked,"线索页同时覆盖解锁与未解锁状态")
	_expect(page.call("_clue_code","CLUE_A2_1")=="A-02·1" and page.call("_clue_code","CLUE_C04")=="C-04" and page.call("_clue_code","CLUE_DED_01")=="DED-01","三种线索编号格式")
	_expect(page.has_node("GalleryCord"),"线索页麻绳挂线")
	_frontend_group_result("UI 05/13 拍立得编号与锁定背板",before)
	before = failures.size()
	hub.call("select_tab","deduction")
	page = hub.get_node("SubPageContainer").get_child(0) as Control
	var recipe: Dictionary = clue_mgr.call("get_all_recipes")[0]
	for id: String in recipe["inputs"]:
		clue_mgr.call("unlock_clue",id)
		page.call("_toggle",id)
	var thread: Node = page.get_node_or_null("DeductionSlots/CottonThread_0")
	_expect(thread!=null,"推理台独立棉线结构")
	if thread!=null:
		var line: Line2D = thread.get_node("ThreadMain") as Line2D
		_expect(line.points.size()==9 and line.points[4].y-(line.points[0].y+line.points[8].y)*0.5>=10,"9点二次贝塞尔下垂14px")
		_expect(thread.has_node("ThreadShadow") and line.default_color==Color("762c29"),"棉线投影与暗红主线")
		if bool(ui_mgr.call("has_skin_asset","cotton_tile")):
			_expect(line.texture.resource_path==ui_mgr.call("skin_path","cotton_tile") and line.texture_mode==Line2D.LINE_TEXTURE_TILE and line.texture_repeat==CanvasItem.TEXTURE_REPEAT_ENABLED,"红棉线正式纹理平铺")
		_expect(not page.has_node("DeductionSlots/Pin_0") and line.points[0].is_equal_approx(Vector2(595,288)),"胶带中心与棉线端点对齐且无重复图钉")
	if page.has_node("DeductionPad"):
		var pad: Control = page.get_node("DeductionPad") as Control
		_expect(page.get_node("DeductionTitle").get_rect().end.y<pad.position.y and page.get("result_label").position.y>pad.get_rect().end.y and page.get("result_label").get_rect().end.y<865,"推理台标题与结果提示避开软木包边及按钮")
	page.call("_deduce")
	_expect(page.get("selected_ids")==[String(recipe["output_clue_id"])],"推理成功同帧更新selected_ids")
	_expect(page.has_node("DeductionFxLayer") and page.get_node("DeductionFxLayer").get_child_count()>0,"成功演出reparent至独立FX层")
	page.call("_deduce")
	_expect(page.get("result_label").text=="这些线索尚未构成完整推理","失败提示原文保留")
	await create_timer(0.45).timeout
	_expect(is_zero_approx(page.get_node("DeductionSlots/CottonThread_0").position.x),"失败正弦衰减抖动归位")
	_frontend_group_result("UI 06/13 棉线悬垂与合成反馈",before)
	before = failures.size()
	for id: String in ["item_candy","item_flower_bookmark","item_comic_book","item_fresh_flower","item_toolbox_oil"]:
		save_mgr.call("grant_item",id)
	npc_mgr.call("mark_npc_met","heyigang")
	hub.call("select_tab","npc")
	page = hub.get_node("SubPageContainer").get_child(0) as Control
	page.call("_display_npc","heyigang")
	await create_timer(0.20).timeout
	var scroll: ScrollContainer = page.get_node("RightPolaroidDetail/GiftScroll") as ScrollContainer
	var gifts: VBoxContainer = scroll.get_node("GiftList") as VBoxContainer
	_expect(scroll.get_rect()==Rect2(1360,776,380,152) and scroll.get_global_rect().end.y<=1080,"赠礼区固定Rect且不越过1080")
	_expect(gifts.get_child_count()==5,"五件礼物均在滚动容器中")
	for button: Control in gifts.get_children():
		_expect(button.get_parent()==gifts and button.custom_minimum_size==Vector2(360,50),"赠礼按钮属于GiftList并保持可滚动尺寸")
	var last_gift: Control = gifts.get_child(gifts.get_child_count()-1) as Control
	scroll.scroll_vertical = 10000
	await process_frame
	_expect(last_gift.get_global_rect().end.y<=scroll.get_global_rect().end.y+1,"最后一件礼物可滚入可视区")
	_frontend_group_result("UI 07/13 五礼物滚动越界修复",before)
	before = failures.size()
	ui_mgr.call("close_all")
	var hud: Control = main.get_node("UILayer/MainHUD") as Control
	var strip: Control = hud.get_node("CalendarCard/SlotPunchStrip") as Control
	_expect(strip.get_child_count()==7 and strip.get_node("SlotPunch_%d" % int(time_sys.get("current_slot"))).get_meta("state")=="current","HUD七时段打孔与当前格")
	_expect(not hud.has_node("ControlsHintBackdrop") and not hud.has_node("ControlsHintLabel"),"HUD顶部操作窄签与文字提示已移除")
	_expect(bool(hud.get("calendar_v3")) and hud.get_node("CalendarCard").texture.get_size()==Vector2(368,138),"新版日历原尺寸免拉伸")
	_expect(hud.get_node("CalendarCard/DateHeaderLabel").get_theme_font_size("font_size")==22 and hud.get_node("CalendarCard/CalendarSubLabel").get_theme_font_size("font_size")==17,"日期和进度分层排版")
	_expect(strip.get_rect()==Rect2(37,99,294,26),"实体印记不压正文与纸边")
	_expect(not hud.get("inventory_toggle").visible and hud.get("inventory_toggle").disabled and hud.get("inventory_toggle").mouse_filter==Control.MOUSE_FILTER_IGNORE and hud.get("inventory_toggle").pressed.get_connections().is_empty(),"物品栏入口无显示、无热区、无回调")
	if bool(ui_mgr.call("has_skin_asset","hud_item_tray")):
		hud.call("toggle_inventory")
		await create_timer(0.25).timeout
		var bar: Control = hud.get("item_bar") as Control
		var tray: Control = hud.get_node("ItemTray") as Control
		var left: Control = bar.get_node("PreviousItemPage") as Control
		var right: Control = bar.get_node("NextItemPage") as Control
		_expect(is_equal_approx((left.get_global_rect().position.x+right.get_global_rect().end.x)*0.5,960) and is_equal_approx(tray.position.x+tray.size.x*0.5,960),"文具盒与含翻页箭头的道具栏居中960")
		var inner: Rect2 = Rect2(676,788,568,136)
		for control: Control in bar.get_children():
			_expect(inner.encloses(control.get_global_rect()),"道具槽、正式图标和翻页按钮落在文具盒内衬区")
		hud.call("toggle_inventory")
	var money: float = float(save_mgr.call("get_money"))
	save_mgr.call("add_money",2.5)
	_expect(hud.get("progress_label").text.contains("%.2f" % (money+2.5)) and hud.has_node("MoneyGainFloatLabel"),"金钱标签同帧刷新且面板外生成飘字")
	_expect(hud.get_node("MoneyGainFloatLabel").get_parent()==hud,"飘字不进入TopLeftMoneyPanel")
	clue_mgr.call("unlock_clue","CLUE_A1")
	_expect(hud.get_node("DiaryBadge").visible,"解锁新线索显示日记角标")
	_go(1,5)
	await process_frame
	_expect(bool(task_mgr.call("has_pending_forced_event")) and hud.get("advance_button").text=="待处理事件 →","正式D1_5强制事件挂起提示")
	ui_mgr.call("close_all")
	task_mgr.call("complete_event","A_2")
	_frontend_group_result("UI 08/13 HUD打孔飘字角标待办",before)
	before = failures.size()
	ui_mgr.call("show_dialogue_overlay","heyigang","何义刚",{})
	page = ui_mgr.get("overlay_stack").back() as Control
	_expect_formal_dialogue(page)
	_expect(page.has_node("ConfirmArrow") and page.get_node("PortraitLayer").material.shader.resource_path=="res://shaders/portrait_edge_blend.gdshader","独立确认箭头与立绘受光材质")
	ui_mgr.call("close_all")
	_frontend_group_result("UI 09/13 正式对白布局逐字契约",before)
	before = failures.size()
	var titles: Array[String] = ["甲"]
	var actions: Array[Callable] = [Callable(self,"_frontend_noop")]
	ui_mgr.call("show_choices","测试",titles,actions)
	page = ui_mgr.get("overlay_stack").back() as Control
	var panels: Array[Node] = page.find_children("*","NinePatchRect",true,false)
	_expect(page.name=="ActionMenu" and not panels.is_empty() and panels[0].texture.resource_path==ui_mgr.call("skin_path","popup_panel","res://assets/ui/retro_pack/panel_confirm_popup.png"),"通用夹板弹窗正式/回退")
	ui_mgr.call("close_all")
	ui_mgr.call("open_item_inspect","item_milk_cup")
	page = ui_mgr.get("overlay_stack").back() as Control
	_expect(page.name=="ItemInspectOverlay" and page.get_node("ItemBigIcon").texture.resource_path==ui_mgr.call("resolve_item_icon","item_milk_cup"),"物证大图统一解析正式/回退")
	_expect(page.has_node("InspectZoomButton") and page.has_node("ItemCategoryLabel"),"物证缩放入口与分类")
	page.call("_toggle_zoom")
	var zoom_animation: Tween = page.get("zoom_tween") as Tween
	if zoom_animation!=null and zoom_animation.is_running():
		await zoom_animation.finished
	_expect(page.get_node("ItemBigIcon").scale.is_equal_approx(Vector2.ONE*1.45),"物证1.45倍缩放，实际%s" % page.get_node("ItemBigIcon").scale)
	ui_mgr.call("close_all")
	_frontend_group_result("UI 10/13 弹窗与物证检视",before)
	before = failures.size()
	var original: Dictionary = config_mgr.get("config_data").duplicate(true)
	var disabled: Dictionary = original.duplicate(true)
	disabled["ui_skin_v2"]["enabled"] = false
	config_mgr.set("config_data",disabled)
	ui_mgr.call("open_diary","clue")
	hub = ui_mgr.get("overlay_stack").back() as Control
	page = hub.get_node("SubPageContainer").get_child(0) as Control
	_expect(page.get_node("GalleryLiner").texture.resource_path=="res://assets/ui/boards/bg_clue_board.png","皮肤关闭恢复原线索底板")
	var fallback_hud: Control = (load("res://scenes/ui/MainHUD.tscn") as PackedScene).instantiate() as Control
	root.add_child(fallback_hud)
	_expect(fallback_hud.get_node("CalendarCard").texture.resource_path=="res://assets/ui/atlas_slices/ui4/bar_dark_capsule.png","皮肤关闭恢复原HUD胶囊")
	_expect(not bool(ui_mgr.call("ui_motion_enabled")),"enabled=false同时关闭动效")
	_expect(ui_mgr.call("resolve_item_icon","item_milk_cup")==config_mgr.call("get_item_def","item_milk_cup")["icon_path"] and ui_mgr.call("resolve_clue_illustration","CLUE_A8")=="","皮肤关闭恢复旧道具且不加载新插画")
	fallback_hud.queue_free()
	ui_mgr.call("close_all")
	config_mgr.set("config_data",original)
	var absent: Dictionary = original.duplicate(true)
	absent["ui_skin_v2"]["item_icons"]["item_milk_cup"] = "res://assets/ui/items_formal/absent_milk.png"
	absent["ui_skin_v2"]["clue_illustrations"]["by_id"]["CLUE_DED_02"] = "absent_relic_hairpin"
	config_mgr.set("config_data",absent)
	_expect(ui_mgr.call("resolve_item_icon","item_milk_cup")==config_mgr.call("get_item_def","item_milk_cup")["icon_path"],"单件道具缺失零报错回退占位图")
	_expect(ui_mgr.call("resolve_clue_illustration","CLUE_DED_02")=="","单件发簪插画缺失零报错空路径回退")
	clue_mgr.call("unlock_clue","CLUE_DED_02")
	ui_mgr.call("open_diary","clue")
	hub = ui_mgr.get("overlay_stack").back() as Control
	page = hub.get_node("SubPageContainer").get_child(0) as Control
	page.call("_turn_page",int(ids.find("CLUE_DED_02")/3))
	for card_node: Node in page.get("gallery").get_children():
		if card_node is Button and String(card_node.get_meta("clue_id",""))=="CLUE_DED_02":
			_expect(not card_node.has_node("ClueIllustration") and card_node.get_node("ClueTitleLabel").get_rect()==Rect2(35,80,230,190),"暂缺插画仅在取景窗居中显示标题")
	ui_mgr.call("close_all")
	config_mgr.set("config_data",original)
	var relic: String = String(original["ui_skin_v2"]["clue_illustrations"]["path_format"]) % "ded_relic_hairpin"
	_expect(ui_mgr.call("resolve_clue_illustration","CLUE_DED_02")== (relic if ResourceLoader.exists(relic) else ""),"补齐发簪PNG后无需改代码自动激活")
	var motion_off: Dictionary = original.duplicate(true)
	motion_off["ui_skin_v2"]["motion_enabled"] = false
	config_mgr.set("config_data",motion_off)
	_expect(bool(ui_mgr.call("ui_skin_enabled")) and not bool(ui_mgr.call("ui_motion_enabled")),"motion_enabled可独立关闭动效")
	config_mgr.set("config_data",original)
	_frontend_group_result("UI 11/13 内存一键回退与动效开关",before)
	before = failures.size()
	save_mgr.call("restart_loop","frontend_victory")
	for id: String in config_mgr.call("get_section","ending_rules")["core_clues"]:
		save_mgr.call("remember","unlocked_clues",id)
	save_mgr.call("add_money",float(config_mgr.call("get_tape_target_price"))+5)
	_expect(bool(save_mgr.call("buy_tape")),"胜利专项实际购买播放器")
	var culprits: Array[String] = ["heyigang","zhengxiuxiu"]
	save_mgr.call("accuse",culprits)
	var signals: Array[String] = []
	var on_stamp: Callable = func(id: String) -> void: signals.append(id)
	ui_mgr.connect("death_seal_stamped",on_stamp)
	ui_mgr.call("show_settlement")
	page = ui_mgr.get("overlay_stack").back() as Control
	var card: Control = page.get_node("ResultCard") as Control
	_expect(int(page.get("death_phase"))==-1 and page.get_node("VictoryTitle").text=="周目成功" and card.get_rect()==Rect2(535,125,850,810),"胜利原分支与固定布局")
	_expect(card.has_node("VictoryFxRoot/CaseSolvedStamp"),"胜利卡内部结案演出骨架")
	if bool(ui_mgr.call("has_skin_asset","victory_overlay")):
		var safe: Rect2 = Rect2(135,145,580,480)
		var title: Control = page.get_node("VictoryTitle") as Control
		var body: Control = card.get_node("VictoryBody") as Control
		_expect(safe.encloses(Rect2(title.position-card.position,title.size)) and safe.encloses(body.get_rect()),"胜利标题与统计均处于中心纸面安全区")
		_expect(title.position.y>=567 and body.position.y>=510 and body.size.y<=112,"结案文字下移避开右上磁带机且不挤占底部按钮")
	page.call("_finish_victory_fx")
	_expect(signals.is_empty() and card.get_node("VictoryFxRoot").position==Vector2.ZERO and card.get_node("VictoryFxRoot/CaseSolvedStamp").scale==Vector2.ONE,"胜利演出跳过终态且不发死亡盖章")
	ui_mgr.disconnect("death_seal_stamped",on_stamp)
	ui_mgr.call("close_all")
	_frontend_group_result("UI 12/13 胜利归档与结案印章",before)
	before = failures.size()
	main.queue_free()
	await process_frame
	await process_frame
	_expect(save_mgr.get("storage_path")=="res://tests/.runtime/smoke_loop.json","前端专项始终使用隔离存档")
	_expect(FileAccess.get_sha256("res://data/config.json")==frontend_config_sha,"全程未写回config.json")
	_expect(save_mgr.get("storage_path") == "res://tests/.runtime/smoke_loop.json", "全程使用隔离存档且不读取玩家存档")
	demo_day_guard.call("clear_lock_override")
	config_mgr.call("clear_demo_mode_override")
	_frontend_group_result("UI 13/13 配置与玩家存档零污染",before)
	print("[SMOKE] UI层新增 %d ASSERTIONS（13组）" % (assertion_count-start))


func _frontend_noop() -> void:
	pass


func _on_settlement_counted() -> void:
	settlement_count += 1


func _restart() -> void:
	save_mgr.restart_loop("test_case")


func _go(day: int, slot: int) -> void:
	var target: int = (day - 1) * 7 + slot
	if (time_sys.current_day - 1) * 7 + time_sys.current_slot > target:
		_restart()
	var guard: int = 0
	while (time_sys.current_day - 1) * 7 + time_sys.current_slot < target and guard < 100:
		guard += 1
		if task_mgr.has_pending_forced_event():
			for event: Dictionary in task_mgr.get_available_events():
				if event.get("trigger_mode", "") == "forced":
					task_mgr.complete_event(String(event["id"]))
		else:
			time_sys.advance_slot()
	_expect(time_sys.current_day == day and time_sys.current_slot == slot, "到达 D%d_%d" % [day, slot])


func _test_data_and_timeline() -> void:
	print("[SMOKE] 1/9 数据与 10×7 时间表")
	_expect(task_mgr.tasks_c_by_id.size() == 14, "14 个 C 类任务")
	_expect(task_mgr.events_by_id.size() == 9, "9 个主线事件")
	_expect(clue_mgr.get_all_recipes().size() >= 2, "至少两条推理配方")
	for npc_id: String in ["doudou", "xuya_parents", "gulin_parents", "gu_yiwei", "li_jingguan", "tram_driver", "gulin_mother", "gulin_father", "xuya_mother", "xuya_father", "chen_mother", "chen_father", "zhou_mother", "zhou_father", "tang_hui"]:
		_expect(npc_mgr.npcs_by_id.has(npc_id), "人物档案完整：" + npc_id)
	for npc_id: String in npc_mgr.npcs_by_id:
		var npc_def: Dictionary = npc_mgr.npcs_by_id[npc_id]
		var p_path: String = String(npc_def.get("portrait_path", ""))
		var a_path: String = String(npc_def.get("avatar_path", ""))
		_expect(p_path.begins_with("res://assets/characters/portraits/") and ResourceLoader.exists(p_path), "人物立绘已替换：" + npc_id)
		_expect(a_path.begins_with("res://assets/characters/avatars/") and ResourceLoader.exists(a_path), "人物头像已替换：" + npc_id)
	var gu_members: Array[Dictionary] = npc_mgr.get_npcs_by_household("home_gu")
	var gu_ids: Array[String] = []
	for m: Dictionary in gu_members:
		gu_ids.append(String(m["id"]))
	_expect("gulin_mother" in gu_ids and "gulin_father" in gu_ids and "gulin_parents" not in gu_ids, "家庭成员展示独立父母且不重复合并项")
	_restart()
	_expect(time_sys.get_remaining_free_slots() == 49, "初始 49 个自由格")
	var free_count: int = 0
	var before: int = settlement_count
	for day: int in range(1, 11):
		for slot: int in range(1, 8):
			_expect(time_sys.get_time_key() == "D%d_%d" % [day, slot], "70 格顺序 " + time_sys.get_time_key())
			_expect(time_sys.is_night_slot() == (slot >= 6), "昼夜切换")
			_expect(time_sys.is_rain_day() == (day == 7), "D7 暴雨")
			if time_sys.is_free_slot():
				free_count += 1
			time_sys.advance_slot()
	_expect(free_count == 49, "全表自由格合计 49")
	_expect(settlement_count == before + 1, "D10_7 只发送一次结算信号")
	_expect(time_sys.get_time_key() == "D10_7", "结束后不越界到 D11")


func _test_d1_d4_events() -> void:
	print("[SMOKE] 2/9 A_1–A_9、多周目三选一与窗口")
	var seen: Dictionary = {}
	_restart()
	_go(1, 3)
	_expect(task_mgr.complete_event("A_1"), "A_1 公告栏")
	seen["A_1"] = true
	_expect("item_demolition_notice" in save_mgr.get_inventory(), "通知抄件进入物品栏")
	_go(1, 5)
	_expect(task_mgr.has_pending_forced_event(), "A_2 强制格锁定")
	_expect(not task_mgr.can_complete_task("C-01"), "强制事件未确认时拦截任务")
	_expect(task_mgr.complete_event("A_2"), "A_2 玩耍主线")
	seen["A_2"] = true
	_expect(time_sys.current_slot == 5, "玩耍主线确认后保留额外交谈窗口")
	task_mgr.pass_time()
	_go(1, 7)
	_expect(task_mgr.complete_event("A_3"), "A_3 争吵")
	seen["A_3"] = true
	_expect(not task_mgr.complete_event("A_4") and not task_mgr.complete_event("A_5"), "D1_7 三选一互斥")
	_go(2, 7)
	_expect(task_mgr.complete_event("A_6"), "A_6 补齐讨论线索")
	seen["A_6"] = true
	_expect(time_sys.current_slot == 7, "零耗时玩耍事件不扣格")
	_expect(not task_mgr.complete_event("A_6"), "事件不可重复领取")
	_go(3, 7)
	_expect(task_mgr.complete_event("A_7"), "A_7 唐姓大学生")
	seen["A_7"] = true
	_go(4, 2)
	_expect(task_mgr.complete_event("A_8"), "A_8 在 D4_1–3 可触发")
	seen["A_8"] = true
	_go(4, 4)
	_expect(task_mgr.has_pending_forced_event(), "A_9 强制触发")
	_expect(task_mgr.complete_event("A_9"), "A_9 花坛撞毁")
	seen["A_9"] = true
	_expect(time_sys.current_slot == 5, "A_9 正确消耗一格")
	for choice: String in ["A_4", "A_5"]:
		_restart()
		_go(1, 7)
		_expect(task_mgr.complete_event(choice), "后续周目补齐 " + choice)
		seen[choice] = true
	_expect(seen.size() == 9, "A_1–A_9 均实际结算过")


func _test_meals_and_play_talks() -> void:
	print("[SMOKE] 3/9 午晚饭互斥、玩耍三人上限")
	_restart()
	_expect(not time_sys.try_take_meal("lunch"), "非饭点不能吃午饭")
	_go(2, 3)
	_expect(time_sys.try_take_meal("lunch"), "午饭允许")
	_go(2, 6)
	_expect(not time_sys.try_take_meal("dinner"), "同日晚饭互斥")
	_go(3, 6)
	_expect(time_sys.try_take_meal("dinner"), "次日饭点标记重置")
	_expect(not time_sys.try_take_meal("unknown"), "拒绝非法餐别")
	_restart()
	_go(2, 5)
	for npc_id: String in ["gulin", "xuya", "chen_xiaowen"]:
		_expect(bool(task_mgr.resolve_action({"kind": "play_talk", "npc_id": npc_id}).get("success", false)), "允许玩耍交谈 " + npc_id)
	_expect(not bool(task_mgr.resolve_action({"kind": "play_talk", "npc_id": "zhao_dazhuang"}).get("success", false)), "第4人被拒绝")
	_expect(not bool(task_mgr.resolve_action({"kind": "play_talk", "npc_id": "gulin"}).get("success", false)), "同一人不可刷交谈")
	_expect(time_sys.current_slot == 5 and time_sys.play_talks_used_in_slot == 3, "额外交谈不额外扣行动格")
	time_sys.advance_slot()
	_expect(time_sys.play_talks_used_in_slot == 0, "离开玩耍格计数重置")
	_expect(not time_sys.try_play_talk(), "普通时段不可玩耍交谈")


func _test_all_c_tasks() -> void:
	print("[SMOKE] 4/9 全部 C-01–C-14 首做、复刷与开放窗口")
	for task_id: String in task_mgr.tasks_c_by_id:
		_restart()
		var task: Dictionary = task_mgr.tasks_c_by_id[task_id]
		var window: Dictionary = task["open_windows"][0]
		var first_day: int = int(window["days"][0])
		var first_slot: int = int(window["slots"][0])
		_go(first_day, first_slot)
		if task_id not in task_mgr.accepted_task_ids:
			_expect(task_mgr.accept_task(task_id), "接取 " + task_id)
		var before: float = save_mgr.get_money()
		var result: Dictionary = task_mgr.complete_task(task_id)
		_expect(not result.is_empty() and bool(result.get("is_first_time", false)), task_id + " 首做")
		_expect(is_equal_approx(save_mgr.get_money() - before, float(task["reward_money"])), task_id + " 金钱准确")
		_expect(clue_mgr.is_clue_unlocked(String(task["first_clue_id"])), task_id + " 首做线索")
		_expect(task_mgr.complete_task(task_id).is_empty(), task_id + " 每日限做一次")
		var repeat_day: int = -1
		var repeat_slot: int = -1
		for candidate: Dictionary in task["open_windows"]:
			for day: int in candidate["days"]:
				if day > first_day and repeat_day < 0:
					repeat_day = day
					repeat_slot = int(candidate["slots"][0])
		_expect(repeat_day > 0, task_id + " 存在复刷窗口")
		if repeat_day > 0:
			_go(repeat_day, repeat_slot)
			if task_id not in task_mgr.accepted_task_ids:
				task_mgr.accept_task(task_id)
			before = save_mgr.get_money()
			result = task_mgr.complete_task(task_id)
			_expect(not result.is_empty() and not bool(result.get("is_first_time", true)), task_id + " 次日复刷")
			_expect(result.get("clues", []).is_empty(), task_id + " 复刷不再发线索")
			_expect(is_equal_approx(save_mgr.get_money() - before, float(task["reward_money"])), task_id + " 复刷金钱准确")


func _test_replacements() -> void:
	print("[SMOKE] 5/9 任务替换限制")
	_restart()
	time_sys.reset_to_d1()
	task_mgr.refresh_daily_tasks(1)
	_expect(task_mgr.try_replace_task_at(0), "第一次替换允许")
	_expect(task_mgr.try_replace_task_at(1), "第二次替换允许")
	_expect(not task_mgr.try_replace_task_at(2), "第三次替换拒绝")
	_expect(not task_mgr.try_replace_task_at(0), "有效索引的第三次替换同样拒绝")
	_expect(not task_mgr.accept_task("C-04"), "尚未开放的晚间任务不能提前接取")
	_expect(task_mgr.swaps_used_today == 2 and task_mgr.replaced_unfinished_count == 2, "两项上限同时生效")
	task_mgr.refresh_daily_tasks(1)
	_expect(task_mgr.swaps_used_today == 2, "同日刷新不能绕过替换上限")
	_go(2, 1)
	_expect(task_mgr.swaps_used_today == 0 and task_mgr.replaced_unfinished_count == 0, "次日替换状态重置")
	_expect(not task_mgr.try_replace_task_at(-1), "非法索引拒绝")


func _test_deduction() -> void:
	print("[SMOKE] 6/9 无序推理配方、去重与变红阶段")
	for recipe: Dictionary in clue_mgr.get_all_recipes():
		var inputs: Array = recipe["inputs"].duplicate()
		_expect(inputs.size() >= 2 and inputs.size() <= 4, "配方输入数量 2–4")
		for clue_id: String in inputs:
			clue_mgr.unlock_clue(clue_id)
		var low_stage: int = clue_mgr.get_clue_blood_stage(String(inputs[0]))
		inputs.reverse()
		var output: String = clue_mgr.try_deduce(inputs)
		_expect(output == String(recipe["output_clue_id"]), "无序集合匹配 " + String(recipe["id"]))
		_expect(clue_mgr.get_clue_blood_stage(output) > low_stage, "产物接近度递增至血浸阶段")
		var count_before: int = clue_mgr.get_unlocked_clues().size()
		clue_mgr.try_deduce(inputs)
		_expect(clue_mgr.get_unlocked_clues().size() == count_before, "重复推理不重复存档")
	_expect(clue_mgr.try_deduce(["CLUE_A1"]).is_empty(), "不足两条拒绝")
	_expect(clue_mgr.try_deduce(["CLUE_A1", "CLUE_A1"]).is_empty(), "重复输入拒绝")
	_expect(clue_mgr.try_deduce(["missing", "CLUE_A1"]).is_empty(), "未知线索拒绝")
	_expect(clue_mgr.try_deduce(["CLUE_A1", "CLUE_A2_1"]).is_empty(), "两条不匹配配方不会误合成")
	_expect(clue_mgr.try_deduce(["CLUE_A1", "CLUE_A2_1", "CLUE_A2_2", "CLUE_A3"]).is_empty(), "四条不匹配配方不会误合成")
	_expect(clue_mgr.try_deduce(["CLUE_A1", "CLUE_A2_1", "CLUE_A2_2", "CLUE_A3", "CLUE_A4"]).is_empty(), "超过四条拒绝")


func _test_idle_sheet_inventory() -> void:
	var sheets: Dictionary = config_mgr.get_section("scene_npcs").action_sheets
	var paths := {}
	for id in sheets:
		var spec: Dictionary = sheets[id]
		var path: String = spec.sheet_path
		paths[path] = true
		var tex := load(path) as Texture2D if ResourceLoader.exists(path,"Texture2D") else null
		_expect(tex != null,"Idle texture " + path)
		if not tex: continue
		var cell := Vector2i(spec.cell_size[0],spec.cell_size[1])
		var size := Vector2i(tex.get_size())
		var valid := cell.x>0 and cell.y>0 and size.x%cell.x==0 and size.y%cell.y==0
		_expect(valid,"Idle grid " + path)
		if not valid: continue
		for anim in spec.animations.values():
			var cols := int(anim.get("columns",size.x/cell.x))
			var rows := int(anim.get("rows",size.y/cell.y))
			_expect(cols==size.x/cell.x and rows==size.y/cell.y and int(anim.row)*cols+int(anim.start_col)+int(anim.frame_count)<=cols*rows,"Idle frames " + path)
	var folder := "res://assets/characters/idle_sheets/"
	var files := DirAccess.get_files_at(folder)
	_expect(not files.is_empty(),"Idle sheet directory")
	for file in files:
		if file.get_extension().to_lower()=="png":
			_expect(paths.has(folder+file),"Orphan idle sheet " + file)
	print("[SMOKE] NPC Idle inventory ",sheets.size()," configured")


func _test_monitor_and_npc_gates() -> void:
	print("[SMOKE] 7/9 监控扣费、医院连续探望及家门门槛")
	_restart()
	_expect(not bool(task_mgr.resolve_action({"kind": "monitor"}).get("success", false)), "监控余额不足拒绝")
	save_mgr.add_money(5.0)
	var before: float = save_mgr.get_money()
	_expect(bool(task_mgr.resolve_action({"kind": "monitor"}).get("success", false)), "监控回放成功")
	_expect(is_equal_approx(before - save_mgr.get_money(), config_mgr.get_monitor_replay_cost()), "回放扣费准确")
	_expect(clue_mgr.is_clue_unlocked("CLUE_A8"), "回放解锁对应线索")
	_go(7, 1)
	before = save_mgr.get_money()
	_expect(not bool(task_mgr.resolve_action({"kind": "monitor"}).get("success", false)), "D7 暴雨损坏拒绝回放")
	_expect(is_equal_approx(before, save_mgr.get_money()), "损坏时不扣费")
	_restart()
	for day: int in [3, 4, 5]:
		_go(day, 1)
		_expect(npc_mgr.visit_zhang_hospital(), "探望张师傅 D%d" % day)
		_expect(not npc_mgr.visit_zhang_hospital(), "同日不能刷连续探望")
	_go(8, 1)
	_expect(bool(save_mgr.get_flag("zhang_repaired_monitor", false)), "连续三天探望后 D8 修好监控")
	_expect(not bool(save_mgr.get_flag("monitor_broken", true)), "监控损坏标记清除")
	_go(9, 1)
	_expect(not bool(npc_mgr.can_enter_home("xuya")["allowed"]), "D9 小雅家好感门槛")
	npc_mgr.change_affection("xuya", 20)
	_expect(bool(npc_mgr.can_enter_home("xuya")["allowed"]), "好感达标允许进门")
	_go(10, 1)
	_expect(not bool(npc_mgr.can_enter_home("gulin")["allowed"]), "顾琳家 D10 需前置帮助")
	npc_mgr.record_help("gulin")
	_expect(bool(npc_mgr.can_enter_home("gulin")["allowed"]), "前置帮助后可进入")


func _test_ending_and_persistence() -> void:
	print("[SMOKE] 8/9 结局判定、真实磁盘读写与跨周目继承")
	_restart()
	_expect(save_mgr.get_ending_result()["reason"] == "未购买磁带播放器", "未买播放器结局")
	save_mgr.add_money(config_mgr.get_tape_target_price() + 5.0)
	_expect(save_mgr.buy_tape(), "购买播放器")
	_expect(is_equal_approx(save_mgr.get_money(), 5.0), "扣除目标价 25 元")
	_expect(not save_mgr.buy_tape(), "不能重复购买")
	_expect(save_mgr.get_ending_result()["reason"] == "未能找出真凶", "未指认正确真凶结局")
	var suspects: Array[String] = ["heyigang", "zhengxiuxiu"]
	save_mgr.accuse(suspects)
	_expect(bool(save_mgr.get_ending_result()["success"]), "真相、指认与播放器全部满足")
	save_mgr.set_flag("murdered", true)
	_expect(save_mgr.get_ending_result()["reason"] == "遭遇不测", "被害分支预留接口")
	save_mgr.set_flag("murdered", false)
	npc_mgr.mark_npc_met("heyigang")
	npc_mgr.change_affection("heyigang", 25)
	save_mgr.remember_note("heyigang", "自动测试笔记")
	_go(10, 7)
	var before_clues: Array = save_mgr.get_persistent_list("unlocked_clues")
	var before_recipes: Array = save_mgr.get_persistent_list("solved_recipes")
	save_mgr.save_game()
	save_mgr.add_money(1.0)
	save_mgr.load_game()
	_expect(is_equal_approx(save_mgr.get_money(), 5.0), "磁盘重载还原金钱")
	_expect(time_sys.current_day == 10 and time_sys.current_slot == 7, "磁盘重载还原时间")
	_expect(npc_mgr.get_affection("heyigang") == 25, "磁盘重载还原本轮好感")
	save_mgr.restart_loop("smoke_test")
	_expect(time_sys.current_day == 1 and time_sys.current_slot == 1, "重启回 D1_1")
	_expect(is_zero_approx(save_mgr.get_money()), "金钱归零")
	_expect(save_mgr.get_persistent_list("unlocked_clues") == before_clues, "线索完整保留")
	_expect(save_mgr.get_persistent_list("solved_recipes") == before_recipes, "推理结果完整保留")
	_expect(npc_mgr.is_npc_met("heyigang") and "自动测试笔记" in save_mgr.get_notes("heyigang"), "人物结识与笔记保留")
	_expect(npc_mgr.get_affection("heyigang") == 0, "好感度重置")
	_expect(task_mgr.completed_today_ids.is_empty() and task_mgr.first_done_in_loop_ids.is_empty() and task_mgr.swaps_used_today == 0, "任务、首做和替换状态重置")
	_expect(not bool(save_mgr.run_data.get("has_bought_tape", true)) and save_mgr.run_data.get("accused_culprit_ids", []).is_empty(), "道具达成和指认重置")
	_expect(not bool(save_mgr.get_flag("zhang_repaired_monitor", false)), "短期标记清除")


func _test_scenes_and_ui() -> void:
	print("[SMOKE] 9/9 场景实例化与完整 UI 交互链路")
	var scene: PackedScene = load("res://scenes/main/Main.tscn") as PackedScene
	main_scene = scene.instantiate()
	root.add_child(main_scene)
	await process_frame
	for scene_id: String in ["S0", "S1", "S2", "S3", "S4", "S5", "S6", "S7", "S8", "S9", "S10", "S11", "S12"]:
		main_scene.call("change_world_scene", scene_id)
		await process_frame
		var world: Node = main_scene.get("current_world")
		_expect(world.get_node("PlayerZhiyong/AnimatedSprite2D").sprite_frames.get_frame_count("idle") == 6, scene_id + " idle 六帧")
		_expect(world.get_node("PlayerZhiyong/AnimatedSprite2D").sprite_frames.get_frame_count("run_side") == 8, scene_id + " 侧跑八帧")
		_expect(world.get_node("PlayerZhiyong/AnimatedSprite2D").sprite_frames.get_frame_count("run_back") == 8, scene_id + " 背跑八帧")
		_expect(world.get_node("BackgroundDay").visible and not world.get_node("BackgroundNight").visible, scene_id + " 白天背景")
	# 验证多出生点精准落位与靠近浮现文字
	main_scene.call("change_world_scene", "S0", "from_tram")
	await process_frame
	var world_a: Node = main_scene.get("current_world")
	var player_a: Node2D = world_a.get_node("PlayerZhiyong") as Node2D
	_expect(is_equal_approx(player_a.position.x, 2760.0), "S0 from_tram 出生点落位")
	var far_hotspot: Area2D = null
	var near_hotspot: Area2D = null
	for hs: Node in world_a.get_node("Hotspots").get_children():
		if hs is Area2D and hs.is_in_group("interact_hotspot"):
			var title_text: String = String(hs.get("title"))
			if title_text.contains("小卖部"):
				far_hotspot = hs as Area2D
			elif title_text.contains("轻轨"):
				near_hotspot = hs as Area2D
	_expect(far_hotspot != null and not (far_hotspot.get("caption") as Label).visible, "远离热区时文字描述隐藏")
	_expect(near_hotspot != null and (near_hotspot.get("caption") as Label).visible, "靠近热区时文字描述浮现")
	# 验证轻轨警戒文字远离隐藏、靠近浮现
	main_scene.call("change_world_scene", "S9", "from_building_a")
	await process_frame
	var world_tram: Node = main_scene.get("current_world")
	var seal_label: Label = world_tram.get_node("SealOverlay/SealLabel") as Label
	_expect(not seal_label.visible, "远离电车道口时封条文字隐藏")
	(world_tram.get_node("PlayerZhiyong") as Node2D).position = Vector2(1690.0, 1080.0)
	world_tram.call("_update_seal_label_proximity", true)
	_expect(seal_label.visible, "靠近电车道口时封条文字浮现")
	# 验证楼梯间楼层选择面板（无场景禁选，有场景可选）
	main_scene.call("change_world_scene", "S10", "from_gulin")
	await process_frame
	_expect(is_equal_approx((main_scene.get("current_world").get_node("PlayerZhiyong") as Node2D).position.x, 1800.0), "S10 from_gulin 出生点落位")
	ui_mgr.call("show_stairwell_floor_menu", "A")
	await process_frame
	var floor_menu_a: Control = ui_mgr.overlay_stack.back()
	_expect(floor_menu_a.name == "StairwellFloorMenu", "A栋楼梯间楼层面板打开")
	_expect((floor_menu_a.find_child("FloorBtn_A_2楼", true, false) as Button).disabled, "A栋2楼无场景不可跳转")
	_expect(not (floor_menu_a.find_child("FloorBtn_A_3楼", true, false) as Button).disabled, "A栋3楼顾琳家可跳转")
	ui_mgr.close_all()
	ui_mgr.call("show_stairwell_floor_menu", "B")
	await process_frame
	var floor_menu_b: Control = ui_mgr.overlay_stack.back()
	_expect(not (floor_menu_b.find_child("FloorBtn_B_1楼", true, false) as Button).disabled, "B栋1楼小雅家可跳转")
	_expect((floor_menu_b.find_child("FloorBtn_B_3楼", true, false) as Button).disabled, "B栋3楼无场景不可跳转")
	_expect(not (floor_menu_b.find_child("FloorBtn_B_6楼", true, false) as Button).disabled, "B栋6楼张师傅修理铺可跳转")
	ui_mgr.close_all()
	main_scene.call("change_world_scene", "S0")
	await process_frame
	await _capture("01_world")
	ui_mgr.open_item_inspect("item_cassette_flyer")
	await process_frame
	_expect(ui_mgr.overlay_stack.back().name == "ItemInspectOverlay", "道具检视覆层打开")
	await _capture("02_item")
	ui_mgr.close_all()
	ui_mgr.open_diary("task")
	await process_frame
	var hub: Control = ui_mgr.overlay_stack.back()
	_expect(hub.get("current_tab") == "task", "任务本打开")
	await _capture("03_task_book")
	hub.call("select_tab", "clue")
	await process_frame
	await _capture("04_clue_gallery")
	hub.call("select_tab", "deduction")
	await process_frame
	var deduction: Control = hub.get_node("SubPageContainer").get_child(0) as Control
	var recipe: Dictionary = clue_mgr.get_all_recipes()[0]
	for clue_id: String in recipe["inputs"]:
		deduction.call("_toggle", clue_id)
	await _capture("05_deduction_inputs")
	deduction.call("_deduce")
	await process_frame
	_expect(deduction.get("selected_ids") == [String(recipe["output_clue_id"])], "真实推理页合成新线索")
	await _capture("06_deduction_blood")
	hub.call("select_tab", "npc")
	await process_frame
	var npc_page: Node = hub.get_node("SubPageContainer").get_child(0)
	npc_page.call("_select_house", "home_zhiyong")
	npc_page.call("_display_npc", "heyigang")
	await _capture("07_npc_sandbox")
	ui_mgr.close_all()
	ui_mgr.show_flowerbed_closeup(true)
	await process_frame
	_expect(main_scene.get("current_world").closeup_active, "花坛放大")
	ui_mgr.close_top()
	_expect(not main_scene.get("current_world").closeup_active, "退出特写还原相机")
	if "C-01" not in task_mgr.accepted_task_ids:
		task_mgr.accept_task("C-01")
	var before: float = save_mgr.get_money()
	ui_mgr.show_dialogue_overlay("heyigang", "何一刚", {"kind": "task", "id": "C-01"})
	await process_frame
	var dialogue: Control = ui_mgr.overlay_stack.back()
	_expect(dialogue.get_node("BodyLabel").text == "无", "所有对话正文严格为单字无")
	_expect(dialogue.get_node("SpeakerNameLabel").text == "何一刚", "保留真实说话人姓名")
	await _capture("08_dialogue")
	dialogue.call("confirm")
	dialogue.call("confirm")
	_expect(is_equal_approx(save_mgr.get_money() - before, float(task_mgr.tasks_c_by_id["C-01"]["reward_money"])), "点击一次结算，重复确认不重复奖励")
	await process_frame
	_go(1, 5)
	await process_frame
	_expect(ui_mgr.has_modal() and ui_mgr.overlay_stack.back().name == "DialogueOverlay", "进入强制格自动打开对话")
	if ui_mgr.has_modal():
		ui_mgr.overlay_stack.back().call("confirm")
	_go(1, 6)
	await process_frame
	_expect(main_scene.get("current_world").get_node("BackgroundNight").visible, "运行中切换夜晚")
	_go(7, 1)
	await process_frame
	_expect(main_scene.get("current_world").get_node("RainOverlay").visible, "运行中 D7 雨层")
	await _capture("09_rain")
	_go(10, 7)
	await process_frame
	_expect(ui_mgr.has_modal() and ui_mgr.overlay_stack.back().name == "LoopEndOverlay", "D10 自动结算覆层")
	await _capture("10_loop_end")
	save_mgr.restart_loop("ui_restart")
	await process_frame
	_expect(not ui_mgr.has_modal() and time_sys.get_time_key() == "D1_1", "重启后 UI 返回街景")
	main_scene.queue_free()
	await process_frame
	await process_frame


func _test_startup_screen() -> void:
	print("[SMOKE] 10/10 动态伯劳六阶段过场、开始菜单与彻底清档")
	var isolated_path: String = "res://tests/.runtime/smoke_loop.json"
	_expect(save_mgr.storage_path == isolated_path, "启动测试严格使用 smoke_loop.json 隔离存档")
	if save_mgr.storage_path != isolated_path:
		return
	var previous_file: String = FileAccess.get_file_as_string(isolated_path)
	var previous_autosave: bool = save_mgr.autosave_enabled
	# 第9组已释放 Main；显式清除其公开的 UI 绑定，模拟真实首次启动。
	ui_mgr.main = null
	_expect(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/main/StartupScreen.tscn", "主入口为 StartupScreen")
	var settings: Dictionary = config_mgr.get_section("startup")
	_expect(settings.get("author_credit", "") == "哇星大帅 大彤大 睦子米 制作", "新版作者署名精确匹配")
	_expect(settings.get("game_title", "") == "十日伯劳记", "游戏名无附加副标题")
	var asset_sizes: Dictionary = {"title_shiri_logo.png": Vector2(1280, 360), "author_emblem.png": Vector2(512, 512), "title_foreground_poles.png": Vector2(3024, 1296), "shrike_anim_sheet.png": Vector2(2048, 768), "shrike_corpse.png": Vector2(256, 192)}
	for filename: String in asset_sizes:
		var path: String = "res://assets/ui/startup/" + filename
		_expect(ResourceLoader.exists(path), "启动资产已导入 " + filename)
		var texture: Texture2D = load(path) as Texture2D
		_expect(texture != null and texture.get_size() == asset_sizes[filename], "启动资产尺寸准确 " + filename)
		_expect(texture != null and texture.get_image().detect_alpha() != Image.ALPHA_NONE, "启动资产保留透明通道 " + filename)
	for invalid: String in ["null", "[]", "{}", '{"version":2,"persistent":{},"run":{}}', '{"version":1,"persistent":[],"run":{}}', '{"version":1,"persistent":{},"run":[]}']:
		_write_startup_fixture(invalid)
		_expect(not save_mgr.has_save_file(), "拒绝无效存档 " + invalid)
	save_mgr.delete_save_file()
	_expect(not save_mgr.has_save_file() and not FileAccess.file_exists(isolated_path), "delete_save_file 删除文件且不重新落盘")
	var packed: PackedScene = load("res://scenes/main/StartupScreen.tscn") as PackedScene
	var no_save: Control = packed.instantiate() as Control
	root.add_child(no_save)
	await process_frame
	_expect(ui_mgr.main == null and not ui_mgr.has_modal(), "启动场景无 Main 绑定且不占用局内弹窗栈")
	_expect((no_save.get_node("MenuLayer/MenuContainer/ContinueButton") as Button).disabled, "无存档时禁用继续调查")
	_expect(not (no_save.get_node("MenuLayer/SaveSummaryLabel") as Label).visible, "无存档时隐藏摘要")
	var logo: TextureRect = no_save.get_node("TitleLayer/TitleLogo") as TextureRect
	_expect(logo.position == Vector2(8, 56) and logo.size == Vector2(896, 252), "标题微调为 Rect2(8, 56, 896, 252)")
	var shrike_probe: AnimatedSprite2D = no_save.get_node("WorldBackdrop/ShrikeSprite") as AnimatedSprite2D
	var sprite_scale: float = 5.0 / 6.0
	_expect(not shrike_probe.centered and shrike_probe.scale == Vector2.ONE * sprite_scale, "伯劳使用左上原点及 5/6 等比缩放")
	var frames: SpriteFrames = shrike_probe.sprite_frames
	var animations: Array[String] = ["fly_loop", "land_perch", "death_fall"]
	for row: int in range(animations.size()):
		var animation: String = animations[row]
		_expect(frames.has_animation(animation) and frames.get_frame_count(animation) == 6, "伯劳动画六帧 " + animation)
		for column: int in range(6):
			var atlas: AtlasTexture = frames.get_frame_texture(animation, column) as AtlasTexture
			_expect(atlas != null and atlas.region == Rect2(column * 256, row * 256, 256, 256), "8×3 合图正确切片 %s/%d" % [animation, column])
	_expect(frames.get_animation_loop("fly_loop") and not frames.get_animation_loop("land_perch") and not frames.get_animation_loop("death_fall"), "仅飞行动画循环")
	_expect(is_equal_approx(frames.get_animation_speed("fly_loop"), 10.0) and is_equal_approx(frames.get_animation_speed("land_perch"), 8.0), "飞行 10 fps、落线 8 fps")
	_expect(is_equal_approx(frames.get_frame_duration("death_fall", 0), float(settings["stiffen_sec"])) and is_equal_approx(frames.get_frame_duration("death_fall", 1), float(settings["release_sec"])) and is_equal_approx(frames.get_frame_duration("death_fall", 2), float(settings["fall_duration_sec"]) / 4.0), "死亡帧按僵直、松爪和自由坠落时长配置")
	# 在独立的无存档实例上核对枢轴与轨迹，不改变自然播放实例或业务状态。
	(no_save.get("_intro_tween") as Tween).pause()
	var perch_values: Array = settings["perch_anchor_canvas"]
	var perch_anchor: Vector2 = Vector2(float(perch_values[0]), float(perch_values[1]))
	var expected_contact: Vector2 = perch_anchor * sprite_scale - Vector2(float(settings["fg_pan_end"]), 0.0)
	no_save.set("_shrike_point_canvas", perch_anchor)
	no_save.call("_set_pan", float(settings["bg_pan_end"]))
	shrike_probe.animation = "land_perch"
	var max_contact_error: float = 0.0
	for index: int in range(6):
		shrike_probe.frame = index
		no_save.call("_update_shrike_position")
		var pivot_values: Array = settings["perch_cell_pivots"][index]
		var pivot: Vector2 = Vector2(float(pivot_values[0]), float(pivot_values[1]))
		var actual_contact: Vector2 = shrike_probe.position + pivot * sprite_scale
		max_contact_error = maxf(max_contact_error, actual_contact.distance_to(expected_contact))
		_expect(actual_contact.is_equal_approx(expected_contact), "落线帧 %d 枢轴与主电线 0 px 接缝" % index)
	shrike_probe.animation = "death_fall"
	shrike_probe.frame = 1
	no_save.call("_set_release_progress", 1.0)
	var release_origin: Vector2 = shrike_probe.position
	no_save.call("_begin_fall")
	_expect(shrike_probe.position.is_equal_approx(release_origin), "松爪切换质心枢轴时补偿原点，避免坠落瞬移")
	var fall_y_samples: Array[float] = []
	for progress: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		no_save.call("_set_fall_progress", progress)
		var point_canvas: Vector2 = no_save.get("_shrike_point_canvas")
		fall_y_samples.append(point_canvas.y)
		var point_screen_x: float = point_canvas.x * sprite_scale - float(no_save.get("fg_pan"))
		_expect(point_screen_x >= 1160.0 and point_screen_x <= 1380.0, "重力坠落保持在安全走廊 u=%.2f" % progress)
	_expect(fall_y_samples[2] - 2.0 * fall_y_samples[1] + fall_y_samples[0] > 0.0 and is_equal_approx(fall_y_samples.back(), float(settings["fall_end_canvas_y"])), "伯劳按重力加速坠落至画布 y=1220")
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click)
	await create_timer(float(settings["skip_fade_sec"]) + float(settings["menu_fade_in_sec"]) + 0.05).timeout
	_expect(int(no_save.get("phase")) == 5 and no_save.get_node("MenuLayer").visible, "阶段0左键平滑跳过到最终菜单")
	_expect(not shrike_probe.visible and no_save.get_node("WorldBackdrop/DayStreet/ShrikeCorpse").visible, "点击跳过完成地面尸体定格")
	no_save.queue_free()
	await process_frame
	# 使用公开业务接口建立包含跨周目及本轮进度的真实磁盘存档。
	save_mgr.reset_all_save()
	save_mgr.restart_loop("startup_fixture")
	_go(6, 2)
	save_mgr.add_money(config_mgr.get_tape_target_price() + 5.0)
	_expect(save_mgr.buy_tape(), "启动测试存档包含已购买播放器状态")
	save_mgr.add_money(2.25)
	save_mgr.grant_item("item_fresh_flower")
	save_mgr.consume_item("item_milk_cup")
	save_mgr.set_flag("startup_test", true)
	var suspects: Array[String] = ["heyigang", "zhengxiuxiu"]
	save_mgr.accuse(suspects)
	var recipe: Dictionary = clue_mgr.get_all_recipes()[0]
	for clue_id: String in recipe["inputs"]:
		clue_mgr.unlock_clue(clue_id)
	clue_mgr.try_deduce(recipe["inputs"])
	npc_mgr.change_affection("heyigang", 25)
	save_mgr.remember_note("heyigang", "启动清档测试笔记")
	save_mgr.save_game()
	_expect(save_mgr.has_save_file(), "识别 version=1 的有效存档")
	var summary: Dictionary = save_mgr.get_save_summary()
	_expect(summary["loop_count"] is int and summary["loop_count"] == 2, "存档摘要周目与类型准确")
	_expect(summary["day"] is int and summary["day"] == 6 and summary["slot"] is int and summary["slot"] == 2, "存档摘要 D6_2 与类型准确")
	_expect(summary["slot_label"] == config_mgr.get_slot_label(2), "存档摘要使用配置时段名")
	_expect(summary["money"] is float and is_equal_approx(float(summary["money"]), 7.25), "存档摘要金额与类型准确")
	for key: String in ["unlocked_clues", "solved_recipes", "met_npcs"]:
		_expect(not save_mgr.get_persistent_list(key).is_empty(), "清档前存在跨周目数据 " + key)
	_expect(not save_mgr.persistent_data["npc_notes_unlocked"].is_empty(), "清档前存在人物笔记")
	var startup: Control = packed.instantiate() as Control
	var phases: Array[int] = []
	startup.connect("intro_phase_changed", func(index: int) -> void: phases.append(index))
	root.add_child(startup)
	var night: TextureRect = startup.get_node("WorldBackdrop/NightStreet") as TextureRect
	var day: TextureRect = startup.get_node("WorldBackdrop/DayStreet") as TextureRect
	var shrike: AnimatedSprite2D = startup.get_node("WorldBackdrop/ShrikeSprite") as AnimatedSprite2D
	var corpse: TextureRect = day.get_node("ShrikeCorpse") as TextureRect
	_expect((startup.get_node("AuthorCardLayer/AuthorCreditLabel") as Label).text == settings["author_credit"], "署名卡显示精确作者署名")
	await create_timer(float(settings["intro_fade_in_sec"]) + float(settings["author_fade_in_sec"]) + 0.05).timeout
	_expect(int(startup.get("phase")) == 1, "暖黑入场后进入作者卡阶段")
	await _capture("00_startup_author")
	await create_timer(float(settings["author_hold_sec"]) + float(settings["author_fade_out_sec"]) + 0.05).timeout
	_expect(int(startup.get("phase")) == 2 and shrike.visible and shrike.animation == "fly_loop", "作者卡后进入昼景右飞入阶段")
	_expect(not startup.get_node("TitleLayer").visible and not corpse.visible and night.modulate.a <= 0.01, "首次昼景无标题、无尸体、无夜幕")
	await create_timer(float(settings["flight_duration_sec"]) + float(settings["landing_duration_sec"]) + 0.1).timeout
	_expect(shrike.animation == "land_perch" and shrike.frame == 5 and not shrike.is_playing(), "自然飞入后在电线上以落线末帧停驻")
	var final_perch_pivot: Array = settings["perch_cell_pivots"][5]
	var perch_contact: Vector2 = shrike.position + Vector2(float(final_perch_pivot[0]), float(final_perch_pivot[1])) * sprite_scale
	_expect(perch_contact.is_equal_approx(expected_contact), "自然停驻落爪与电线精确重合")
	_expect(is_equal_approx(float(startup.get("bg_pan")), 534.0) and is_equal_approx(float(startup.get("fg_pan")), 600.0), "落线后视差固定为 bg=534、fg=600")
	await _capture("00_startup_perch")
	await create_timer(float(settings["perch_hold_day_sec"]) + float(settings["night_fade_sec"])).timeout
	_expect(int(startup.get("phase")) == 3 and shrike.animation == "death_fall" and night.modulate.a >= 0.99, "昼景停驻及夜幕过渡后进入黑夜死亡坠落")
	_expect(not corpse.visible and not startup.get_node("TitleLayer").visible, "夜间坠落不提前显示标题或地面尸体")
	await create_timer(float(settings["stiffen_sec"]) + float(settings["release_sec"]) + float(settings["fall_duration_sec"]) + float(settings["blackout_hold_sec"]) + 0.05).timeout
	_expect(int(startup.get("phase")) == 4 and not shrike.visible and corpse.visible, "黑场后进入破晓标题阶段并切换静止尸体")
	_expect(startup.get_node("TitleLayer").visible and not startup.get_node("MenuLayer").visible, "破晓先浮现标题，菜单随后进入")
	_expect(corpse.position == Vector2(1730, 990) and corpse.size == Vector2(141, 106), "尸体挂载 DayStreet 本地坐标与显示尺寸精确匹配")
	_expect(corpse.global_position == Vector2(1196, 990), "破晓尸体屏幕原点为 (1196, 990)")
	var dawn_corpse_position: Vector2 = corpse.global_position
	var dawn_corpse_transform: Transform2D = corpse.get_global_transform()
	await create_timer(float(settings["dawn_fade_sec"]) + float(settings["menu_fade_in_sec"]) + 0.05).timeout
	_expect(phases == [0, 1, 2, 3, 4, 5], "六阶段按 WARM_BLACK→AUTHOR→FLY_PERCH→NIGHT_FALL→DAWN_TITLE→MENU 自然完成")
	_expect(int(startup.get("phase")) == 5 and day.visible and night.modulate.a <= 0.01, "最终菜单定格日景，夜景完全淡出")
	_expect(not shrike.visible and corpse.visible and corpse.get_global_transform() == dawn_corpse_transform, "破晓至菜单尸体完全静止，无缩放或位移")
	_expect((startup.get_node("TitleLayer/TitleLogo") as TextureRect).visible and startup.get_node("TitleLayer").modulate.a >= 0.99 and startup.get_node("MenuLayer").visible and startup.get_node("MenuLayer").modulate.a >= 0.99, "缩小标题与菜单完整显现")
	var thread: Line2D = startup.get_node("TitleLayer/RedThreadLine") as Line2D
	_expect(thread.get_point_position(0) == Vector2(0, 298) and thread.get_point_position(1) == Vector2(840, 298), "标题红线完整展开为 (0,298)→(840,298)")
	var corpse_stationary: bool = true
	for _frame_index: int in range(12):
		await process_frame
		corpse_stationary = corpse_stationary and corpse.global_position == dawn_corpse_position and corpse.get_global_transform() == dawn_corpse_transform and corpse.size == Vector2(141, 106)
	_expect(corpse_stationary, "MENU 后连续 12 帧尸体保持 0 px 位移且无呼吸缩放")
	print("[SMOKE] 动态伯劳阶段 = %s" % str(phases))
	print("[SMOKE] 落爪最大枢轴误差 = %.6f px；MENU 尸体位移 = %.6f px" % [max_contact_error, corpse.global_position.distance_to(dawn_corpse_position)])
	_expect(not startup.get_node("SkipHintLabel").visible and not startup.get_node("AuthorCardLayer").visible, "菜单阶段关闭过场卡与跳过提示")
	_expect((startup.get_node("TitleLayer/BottomAuthorLabel") as Label).text == settings["author_credit"], "菜单左下常驻精确作者署名")
	_expect(startup.get_node("TitleLayer/BottomAuthorLabel").visible and startup.get_node("TitleLayer/BottomAuthorLabel").modulate.a >= 0.99, "菜单左下常驻作者署名完整淡入")
	_expect(not (startup.get_node("MenuLayer/MenuContainer/ContinueButton") as Button).disabled, "有效存档启用继续调查")
	_expect(startup.get_node("MenuLayer/SaveSummaryLabel").visible, "有效存档显示摘要")
	_expect((startup.get_node("MenuLayer/SaveSummaryLabel") as Label).text.contains("7.25"), "开始菜单摘要反映真实存档")
	for node_path: String in ["WorldBackdrop/DayStreet", "WorldBackdrop/NightStreet", "WorldBackdrop/ForegroundPoles"]:
		_expect((startup.get_node(node_path) as TextureRect).size == Vector2(2520, 1080), "视差层按高度等比缩放 " + node_path)
	var foreground: TextureRect = startup.get_node("WorldBackdrop/ForegroundPoles") as TextureRect
	_expect(foreground.position == Vector2(-600, 0) and day.position == Vector2(-534, 0) and night.position == day.position, "前景及昼夜背景定格于校准视差，无夜景抖动")
	await _capture("00_startup_menu")
	var before_cancel: String = FileAccess.get_file_as_string(isolated_path)
	(startup.get_node("MenuLayer/MenuContainer/NewGameButton") as Button).pressed.emit()
	_expect(startup.has_node("ModalLayer/ConfirmResetModal"), "有存档时开始新游戏打开本地二次确认")
	_expect(FileAccess.get_file_as_string(isolated_path) == before_cancel, "确认前不修改任何存档")
	(startup.get_node("ModalLayer/ConfirmResetModal/CancelButton") as Button).pressed.emit()
	_expect(not startup.get_node("ModalLayer").visible and save_mgr.get_save_summary() == summary, "取消确认保留全部进度")
	(startup.get_node("MenuLayer/MenuContainer/ControlsInfoButton") as Button).pressed.emit()
	_expect(startup.has_node("ModalLayer/ControlsInfoModal"), "操作说明挂载至本地 ModalLayer")
	_expect((startup.get_node("ModalLayer/ControlsInfoModal/AuthorCreditLabel") as Label).text == settings["author_credit"], "操作说明署名精确匹配")
	var escape: InputEventKey = InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	_expect(not startup.get_node("ModalLayer").visible and not ui_mgr.has_modal(), "Esc 关闭本地说明且局内弹窗栈为空")
	(startup.get_node("MenuLayer/MenuContainer/NewGameButton") as Button).pressed.emit()
	(startup.get_node("ModalLayer/ConfirmResetModal/ConfirmButton") as Button).pressed.emit()
	# 验证确认实际清档并请求跳转；终止测试实例的跳转，保持第9组 Main 测试独立。
	_expect(bool(startup.get("_transitioning")), "确认清档后请求淡出进入 Main")
	(startup.get("_exit_tween") as Tween).kill()
	_expect(save_mgr.persistent_data["loop_count"] == 1 and time_sys.get_time_key() == "D1_1", "新游戏回到第1周目 D1_1")
	for key: String in ["unlocked_clues", "solved_recipes", "met_npcs"]:
		_expect(save_mgr.get_persistent_list(key).is_empty(), "彻底清除 " + key)
	_expect(save_mgr.persistent_data["npc_notes_unlocked"].is_empty(), "彻底清除全部人物笔记")
	_expect(clue_mgr.get_unlocked_clues().is_empty() and not npc_mgr.is_npc_met("heyigang"), "业务查询同步清除跨周目状态")
	_expect(npc_mgr.get_affection("heyigang") == 0 and task_mgr.completed_event_ids.is_empty() and task_mgr.first_done_in_loop_ids.is_empty() and task_mgr.swaps_used_today == 0, "信号重置人物好感及任务事件")
	var new_game_flags: Dictionary = save_mgr.run_data["flags"]
	_expect(is_zero_approx(save_mgr.get_money()) and new_game_flags.size() == 2 and bool(new_game_flags.get("pending_opening_cutscene", false)) and String(new_game_flags.get("current_scene", "")) == "S2", "重置金额与临时标记，仅保留开场触发标记 pending_opening_cutscene/current_scene=S2")
	_expect(save_mgr.get_inventory() == config_mgr.config_data["initial_inventory"], "背包恢复初始物品")
	_expect(not save_mgr.run_data["has_bought_tape"] and save_mgr.run_data["accused_culprit_ids"].is_empty(), "清除购买达成与指认")
	save_mgr.add_money(99.0)
	save_mgr.load_game()
	_expect(is_zero_approx(save_mgr.get_money()) and save_mgr.get_persistent_list("unlocked_clues").is_empty(), "清档后的干净状态已原子落盘")
	startup.queue_free()
	await process_frame
	# 验证各过场阶段的键盘跳过，使用 Tween 步进避免重复等待完整片头。
	var skip_keys: Array[int] = [KEY_SPACE, KEY_ENTER, KEY_ESCAPE, KEY_SPACE, KEY_ENTER]
	var author_end: float = float(settings["intro_fade_in_sec"]) + float(settings["author_fade_in_sec"]) + float(settings["author_hold_sec"]) + float(settings["author_fade_out_sec"])
	var fly_perch_duration: float = float(settings["flight_duration_sec"]) + float(settings["landing_duration_sec"]) + float(settings["perch_hold_day_sec"]) + float(settings["night_fade_sec"])
	var night_fall_duration: float = float(settings["stiffen_sec"]) + float(settings["release_sec"]) + float(settings["fall_duration_sec"]) + float(settings["blackout_hold_sec"])
	var seek_times: Array[float] = [0.0, float(settings["intro_fade_in_sec"]) + 0.01, author_end + 0.01, author_end + fly_perch_duration + 0.01, author_end + fly_perch_duration + night_fall_duration + 0.01]
	for index: int in range(skip_keys.size()):
		var skipped: Control = packed.instantiate() as Control
		root.add_child(skipped)
		if seek_times[index] > 0.0:
			var intro: Tween = skipped.get("_intro_tween") as Tween
			intro.pause()
			intro.custom_step(seek_times[index])
		_expect(int(skipped.get("phase")) == index, "键盘跳过前处于阶段 %d" % index)
		var key: InputEventKey = InputEventKey.new()
		key.keycode = skip_keys[index]
		key.pressed = true
		root.push_input(key)
		await create_timer(float(settings["skip_fade_sec"]) + float(settings["menu_fade_in_sec"]) + 0.05).timeout
		_expect(int(skipped.get("phase")) == 5 and not (skipped.get_node("MenuLayer/MenuContainer/ContinueButton") as Button).disabled, "阶段%d键盘跳过并保留继续调查" % index)
		_expect((skipped.get_node("WorldBackdrop/NightStreet") as TextureRect).modulate.a <= 0.01 and not skipped.get_node("WorldBackdrop/ShrikeSprite").visible, "阶段%d跳过后恢复日景并隐藏动画鸟" % index)
		var skipped_corpse: TextureRect = skipped.get_node("WorldBackdrop/DayStreet/ShrikeCorpse") as TextureRect
		_expect(skipped_corpse.visible and skipped_corpse.global_position == Vector2(1196, 990) and skipped_corpse.size == Vector2(141, 106), "阶段%d跳过后地面尸体精确定格" % index)
		var skipped_corpse_transform: Transform2D = skipped_corpse.get_global_transform()
		await process_frame
		await process_frame
		_expect(skipped_corpse.get_global_transform() == skipped_corpse_transform, "阶段%d跳过后尸体无残留动画位移" % index)
		skipped.queue_free()
		await process_frame
	save_mgr.autosave_enabled = false
	var disk_before_reset: String = FileAccess.get_file_as_string(isolated_path)
	save_mgr.add_money(1.0)
	save_mgr.reset_all_save()
	_expect(FileAccess.get_file_as_string(isolated_path) == disk_before_reset and is_zero_approx(save_mgr.get_money()), "关闭自动存档时 reset_all_save 只重置内存")
	save_mgr.autosave_enabled = true
	save_mgr.delete_save_file()
	_expect(not FileAccess.file_exists(isolated_path) and time_sys.get_time_key() == "D1_1", "删除存档同步重置业务且不写回文件")
	_write_startup_fixture(previous_file)
	save_mgr.load_game()
	save_mgr.autosave_enabled = previous_autosave
	_expect(save_mgr.storage_path == isolated_path and FileAccess.get_file_as_string(isolated_path) == previous_file, "启动测试完成后还原测试环境且始终使用隔离路径")
	_expect(save_mgr.get("storage_path") == "res://tests/.runtime/smoke_loop.json", "启动、跳过与彻底清档均未改变玩家 user:// 存档")


func _write_startup_fixture(contents: String) -> void:
	var file: FileAccess = FileAccess.open("res://tests/.runtime/smoke_loop.json", FileAccess.WRITE)
	file.store_string(contents)
	file.close()


func _capture(filename: String) -> void:
	if not visual:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var folder: String = "res://tests/screenshots/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var image: Image = root.get_texture().get_image()
	_expect(image != null and image.save_png(folder + filename + ".png") == OK, "保存界面截图 " + filename)


func _test_character_integration() -> void:
	print("[SMOKE] 11/11 角色 idle、修复头像与数据驱动驻场")
	_expect(save_mgr.storage_path == "res://tests/.runtime/smoke_loop.json", "角色验收使用 smoke_loop.json 隔离存档")
	if save_mgr.storage_path != "res://tests/.runtime/smoke_loop.json":
		return
	var protected_ids: Array[String] = ["heyigang", "zhengxiuxiu", "gulin", "xuya", "wanqing", "wangxiufang", "zhaojianguo", "tang_hui"]
	var child_ids: Array[String] = ["he_zhiyong", "gulin", "xuya", "doudou", "zhao_dazhuang", "chen_xiaowen", "zhou_qingqing"]
	var female_ids: Array[String] = ["zhengxiuxiu", "wanqing", "wangxiufang", "gulin_mother", "xuya_mother", "chen_mother", "zhou_mother", "cai_ayi", "tang_hui", "gu_yiwei"]
	var parent_pairs: Dictionary = {
		"chen_parents": ["chen_father", "chen_mother"],
		"zhou_parents": ["zhou_father", "zhou_mother"],
		"xuya_parents": ["xuya_father", "xuya_mother"],
		"gulin_parents": ["gulin_father", "gulin_mother"]
	}
	var idle_images: Dictionary = {}
	var max_child_height: float = 0.0
	var min_adult_height: float = INF
	var repaired_count: int = 0
	_expect(npc_mgr.npcs_by_id.size() == 31, "31 个 NPC 均参与角色验收")
	for npc_id: String in npc_mgr.npcs_by_id:
		var definition: Dictionary = npc_mgr.npcs_by_id[npc_id]
		var idle_path: String = String(definition.get("idle_path", ""))
		var expected_size: Vector2i = Vector2i(768, 768) if parent_pairs.has(npc_id) else Vector2i(512, 768)
		_expect(idle_path == "res://assets/characters/idle/" + npc_id + "_idle.png", "idle 正式路径 " + npc_id)
		_expect(ResourceLoader.exists(idle_path), "idle 已导入 " + npc_id)
		var texture: Texture2D = load(idle_path) as Texture2D
		_expect(texture != null and texture.get_size() == Vector2(expected_size), "idle 纹理尺寸 " + npc_id)
		var image: Image = _character_png(idle_path)
		_expect(image != null and not image.is_empty() and image.get_size() == expected_size, "idle PNG 原始尺寸 " + npc_id)
		if image == null or image.is_empty():
			continue
		idle_images[npc_id] = image
		_expect(image.get_format() == Image.FORMAT_RGBA8 and image.detect_alpha() != Image.ALPHA_NONE, "idle RGBA 与透明通道 " + npc_id)
		var used: Rect2i = _character_alpha_bounds(image)
		_expect(used.size.y == 716 and used.end.y == 748, "idle 内容高716且脚底748 " + npc_id)
		_expect(_character_transparent_corners(image, 16), "idle 四角无背景残片 " + npc_id)
		_expect(String(definition.get("idle_facing", "")) in ["left", "right"], "idle 朝向字段 " + npc_id)
		var height: float = float(definition.get("world_height_px", 0.0))
		if npc_id in child_ids:
			max_child_height = maxf(max_child_height, height)
			_expect(height >= 240.0 and height <= 286.0 and absf(height - 282.0) <= 42.0, "儿童身高对齐主角282 " + npc_id)
		else:
			min_adult_height = minf(min_adult_height, height)
			_expect(height >= 336.0 and height <= 374.0, "成人身高范围 " + npc_id)
			if npc_id in female_ids:
				_expect(height >= 336.0 and height <= 352.0, "成年女性身高分层 " + npc_id)
			else:
				_expect(height >= 356.0 and height <= 374.0, "成年男性及父母合图身高分层 " + npc_id)
		if npc_id in protected_ids:
			continue
		repaired_count += 1
		var portrait_path: String = String(definition.get("portrait_path", ""))
		var avatar_path: String = String(definition.get("avatar_path", ""))
		var portrait: Image = _character_png(portrait_path)
		var avatar_image: Image = _character_png(avatar_path)
		_expect(ResourceLoader.exists(portrait_path) and ResourceLoader.exists(avatar_path), "修复半身图与头像已导入 " + npc_id)
		_expect(portrait != null and portrait.get_size() == Vector2i(1024, 1024), "修复半身图1024方图 " + npc_id)
		_expect(avatar_image != null and avatar_image.get_size() == Vector2i(256, 256), "修复头像256方图 " + npc_id)
		if portrait == null or avatar_image == null:
			continue
		_expect(portrait.get_format() == Image.FORMAT_RGBA8 and portrait.detect_alpha() != Image.ALPHA_NONE, "修复半身图保留透明通道 " + npc_id)
		_expect(_character_transparent_corners(portrait, 16) and portrait.get_used_rect().position.y >= 64, "修复半身图顶部与四角无纸底横线 " + npc_id)
		_expect(avatar_image.get_format() == Image.FORMAT_RGBA8 and avatar_image.detect_alpha() != Image.ALPHA_NONE, "修复头像保留透明通道 " + npc_id)
		var avatar_bounds: Rect2i = avatar_image.get_used_rect()
		_expect(avatar_bounds.position.x >= 6 and avatar_bounds.position.y >= 6 and avatar_bounds.end.x <= 250 and avatar_bounds.end.y <= 250, "修复头像四边保留透明留白 " + npc_id)
		var mask: Dictionary = _character_avatar_mask(avatar_image)
		var expected_people: int = 2 if parent_pairs.has(npc_id) else 1
		_expect(int(mask["people"]) == expected_people, "修复头像仅保留人物主体且无背景碎片 " + npc_id)
		_expect(_character_avatar_matches_idle(avatar_image, image, parent_pairs.has(npc_id)), "修复头像与干净idle轮廓一致，无新增纸底或抠穿 " + npc_id)
	_expect(repaired_count == 23, "只验收23组重建半身图与头像，跳过8组保护资产")
	_expect(min_adult_height - max_child_height >= 40.0, "成人与儿童身高明确分层")
	if DirAccess.dir_exists_absolute("res://角色驻场/角色idle"):
		var special_sources: Dictionary = {"he_zhiyong": ["01", Vector2i(1664, 2496)], "zhengxiuxiu": ["03", Vector2i(348, 1017)]}
		for special_id: String in special_sources:
			var original_path: String = ""
			for filename: String in DirAccess.get_files_at("res://角色驻场/角色idle/"):
				if filename.begins_with(String(special_sources[special_id][0])) and filename.ends_with(".png"):
					original_path = "res://角色驻场/角色idle/" + filename
			var original: Image = _character_png(original_path)
			_expect(original != null and original.get_size() == special_sources[special_id][1], "特殊原图尺寸 " + special_id)
			if original != null and idle_images.has(special_id):
				var source_bounds: Rect2i = _character_alpha_bounds(original)
				var result_bounds: Rect2i = _character_alpha_bounds(idle_images[special_id])
				var source_ratio: float = float(source_bounds.size.x) / float(source_bounds.size.y)
				var result_ratio: float = float(result_bounds.size.x) / float(result_bounds.size.y)
				_expect(absf(source_ratio - result_ratio) <= 0.005, "特殊原图严格等比无拉伸 " + special_id)
	for pair_id: String in parent_pairs:
		if not idle_images.has(pair_id):
			continue
		var pair_image: Image = idle_images[pair_id]
		var left_person: Rect2i = _character_alpha_bounds(pair_image.get_region(Rect2i(0, 0, 384, 768)))
		var right_person: Rect2i = _character_alpha_bounds(pair_image.get_region(Rect2i(384, 0, 384, 768)))
		var father: Dictionary = npc_mgr.npcs_by_id[String(parent_pairs[pair_id][0])]
		var mother: Dictionary = npc_mgr.npcs_by_id[String(parent_pairs[pair_id][1])]
		var expected_mother_height: float = 716.0 * float(mother["world_height_px"]) / float(father["world_height_px"])
		_expect(left_person.end.y == 748 and right_person.end.y == 748, "父母双方脚底共同对齐748 " + pair_id)
		_expect(left_person.size.y == 716 and absf(float(right_person.size.y) - expected_mother_height) <= 2.0, "父母合图保留男女身高比例 " + pair_id)
	var scene_rules: Dictionary = config_mgr.get_section("scene_npcs")
	for world_kind: String in ["StreetResidentialA", "StreetResidentialB", "ZhiyongHome", "XuyaHome", "GulinHome", "TramCrossing", "StairwellA", "StairwellB", "ZhangRepairShop"]:
		_expect(scene_rules.get("positions", {}).has(world_kind), "场景精确站位配置 " + world_kind)
		_expect(scene_rules.get("fallback_slots", {}).get(world_kind, []).size() >= 6, "场景至少6个安全兜底槽位 " + world_kind)
	ui_mgr.close_all()
	ui_mgr.main = null
	_restart()
	var cases: Array[Dictionary] = [
		{"scene_id": "S0", "day": 1, "slot": 5, "ids": ["lao_wu", "cai_ayi", "gulin", "xuya", "doudou", "zhao_dazhuang", "chen_xiaowen", "zhou_qingqing"]},
		{"scene_id": "S1", "day": 1, "slot": 2, "ids": ["heyigang", "zhengxiuxiu"]},
		{"scene_id": "S12", "day": 1, "slot": 2, "ids": ["zhang_shifu"]},
		{"scene_id": "S9", "day": 10, "slot": 4, "ids": ["li_jingguan", "tram_driver"]}
	]
	for test_case: Dictionary in cases:
		var world: Node2D = await _character_world(String(test_case["scene_id"]), int(test_case["day"]), int(test_case["slot"]))
		if world == null:
			continue
		var anchors: Array[Node2D] = _character_world_anchors(world)
		for expected_id: String in test_case["ids"]:
			_expect(_character_find_anchor(world, expected_id) != null, "场景驻场加载 " + world.scene_id + " / " + expected_id)
		_expect(world.get_node("BackgroundDay").z_index < 0 and world.get_node("BackgroundNight").z_index < 0 and world.get_node("RainOverlay").z_index < 0, "背景与雨层在角色之后 " + world.scene_id)
		_expect(world.get_node("SealOverlay").z_index > 1500, "封条层高于角色与头顶提示 " + world.scene_id)
		_expect(not world.player.z_as_relative and world.player.z_index == roundi(world.player.call("get_foot_y")) and is_equal_approx(float(world.player.call("get_foot_y")), world.player.global_position.y - 24.0), "玩家按视觉脚底Y排序 " + world.scene_id)
		for anchor: Node2D in anchors:
			var definition: Dictionary = npc_mgr.npcs_by_id[anchor.npc_id]
			var sprite: Sprite2D = anchor.get_node("AvatarSprite") as Sprite2D
			var scale_factor: float = float(definition["world_height_px"]) / 716.0
			_expect(anchor.uses_idle_texture and sprite.texture != null and sprite.texture.resource_path == definition["idle_path"], "AvatarSprite优先加载idle " + world.scene_id + " / " + anchor.npc_id)
			_expect(sprite.scale.is_equal_approx(Vector2.ONE * scale_factor), "世界角色等比缩放 " + anchor.npc_id)
			_expect(is_equal_approx(sprite.position.y + 364.0 * sprite.scale.y, -24.0), "世界角色脚底与主角视觉地面一致 " + anchor.npc_id)
			var collision: CollisionShape2D = anchor.get_node("CollisionShape2D") as CollisionShape2D
			var hit: RectangleShape2D = collision.shape as RectangleShape2D
			_expect(hit != null and hit.size.x >= 160.0 and hit.size.y >= float(definition["world_height_px"]), "角色全身碰撞盒 " + anchor.npc_id)
			if bool(definition.get("is_group_alias", false)):
				_expect(hit != null and hit.size.x >= float(sprite.texture.get_width()) * scale_factor, "双人碰撞盒覆盖两个人物 " + anchor.npc_id)
			world.player.position = anchor.position + Vector2(-80.0, 0.0)
			anchor.refresh_proximity_prompt(true)
			var head_y: float = -24.0 - float(definition["world_height_px"])
			_expect(anchor.caption.visible and anchor.caption.position.y + anchor.caption.size.y <= head_y, "caption完整浮于头顶上方 " + world.scene_id + " / " + anchor.npc_id)
			_expect(anchor.caption.z_index == 1500 and not anchor.caption.z_as_relative and anchor.prompt.modulate == Color.WHITE, "头顶文字与提示独立于角色色调 " + anchor.npc_id)
			_expect(not anchor.z_as_relative and anchor.z_index == roundi(anchor.call("get_foot_y")) and is_equal_approx(float(anchor.call("get_foot_y")), anchor.global_position.y - 24.0), "NPC按视觉脚底Y排序 " + anchor.npc_id)
			anchor.call("_update_appearance")
			_expect(sprite.flip_h == (String(definition["idle_facing"]) != "left"), "靠近时面向左侧玩家 " + anchor.npc_id)
			world.player.position = anchor.position + Vector2(80.0, 0.0)
			anchor.call("_update_appearance")
			_expect(sprite.flip_h == (String(definition["idle_facing"]) != "right"), "靠近时面向右侧玩家 " + anchor.npc_id)
		for first_index: int in range(anchors.size()):
			for second_index: int in range(first_index + 1, anchors.size()):
				var difference: Vector2 = anchors[first_index].position - anchors[second_index].position
				_expect(absf(difference.x) >= 150.0 or absf(difference.y) >= 64.0, "驻场人物防重叠 " + world.scene_id)
		var occupied: Array = []
		for fallback_index: int in range(8):
			var fallback: Vector2 = world.call("_resolve_npc_position", "__smoke_unknown_npc", fallback_index, occupied)
			_expect(not fallback.is_zero_approx() and world.player.walking_bounds.has_point(fallback), "未命名NPC安全兜底 " + world.scene_id)
			for entry: Variant in occupied:
				var previous: Vector2 = entry["pos"]
				_expect(absf(fallback.x - previous.x) >= 150.0 or absf(fallback.y - previous.y) >= 64.0, "密集兜底槽位不重叠 " + world.scene_id)
			occupied.append({"pos": fallback, "half_width": 75.0})
		var group_test_occ: Array = [{"pos": world.player.walking_bounds.get_center(), "half_width": 75.0}]
		var group_fallback: Vector2 = world.call("_resolve_npc_position", "chen_parents", 0, group_test_occ)
		_expect(absf(group_fallback.x - group_test_occ[0]["pos"].x) >= 215.0 or absf(group_fallback.y - group_test_occ[0]["pos"].y) >= 64.0, "双人宽立绘动态间距防重叠 " + world.scene_id)
		if world.scene_id == "S1":
			var hey_task: Node2D = null
			var duplicate_visit: bool = false
			for anchor: Node2D in anchors:
				if anchor.npc_id == "heyigang":
					if anchor.payload.get("kind", "") == "task":
						hey_task = anchor
					duplicate_visit = duplicate_visit or anchor.payload.get("kind", "") == "visit"
			_expect(hey_task != null and not duplicate_visit, "任务优先绑定何一刚且常驻不重复生成")
			if hey_task != null:
				var point: Array = scene_rules["positions"]["ZhiyongHome"]["heyigang"]
				_expect(hey_task.position == Vector2(float(point[0]), float(point[1])), "任务先占用人物精确站位")
			_character_door_priority(world)
			_go(1, 6)
			await process_frame
			var night_anchor: Node2D = _character_find_anchor(world, "heyigang")
			_expect(night_anchor != null and night_anchor.avatar.modulate.is_equal_approx(Color("9eadc9")) and night_anchor.modulate == Color.WHITE, "夜晚只调制角色立绘")
			_go(7, 1)
			await process_frame
			var rain_anchor: Node2D = _character_find_anchor(world, "heyigang")
			_expect(rain_anchor != null and rain_anchor.avatar.modulate.is_equal_approx(Color(0.84, 0.9, 0.96, 1.0)), "D7暴雨角色冷灰调制")
		if world.scene_id == "S0":
			_go(1, 6)
			await process_frame
			var play_anchor_remains: bool = false
			for anchor: Node2D in _character_world_anchors(world):
				play_anchor_remains = play_anchor_remains or anchor.payload.get("kind", "") == "play_talk"
			_expect(not play_anchor_remains, "离开玩耍时段移除玩伴常驻交谈入口")
		if world.scene_id == "S12":
			_go(3, 2)
			await process_frame
			_expect(_character_find_anchor(world, "zhang_shifu") == null, "张师傅D3住院期间隐藏驻场")
			save_mgr.set_flag("zhang_discharged", true)
			world.refresh_interactions()
			await process_frame
			_expect(_character_find_anchor(world, "zhang_shifu") != null, "张师傅出院标记恢复驻场")
		if world.scene_id == "S9":
			_go(9, 4)
			await process_frame
			_expect(_character_find_anchor(world, "li_jingguan") == null and _character_find_anchor(world, "tram_driver") == null, "D10之前不生成道口警官司机常驻")
		world.queue_free()
		await process_frame
		await process_frame
	var fallback_scene: PackedScene = load("res://scenes/entities/NpcAnchor.tscn") as PackedScene
	var missing: Node2D = fallback_scene.instantiate() as Node2D
	missing.npc_id = "__smoke_missing_npc"
	missing.title = "缺失资源回退"
	root.add_child(missing)
	await process_frame
	_expect(not missing.uses_idle_texture and missing.avatar.texture != null, "缺失idle时回退透明头像剪影")
	missing.queue_free()
	await process_frame
	_expect(save_mgr.storage_path == "res://tests/.runtime/smoke_loop.json", "角色驻场全部测试始终使用隔离存档")
	print("[SMOKE] 角色验收：31 idle、23 bust/avatar、4父母合图、S0/S1/S12/S9")


func _character_png(path: String) -> Image:
	# 检查PNG原始透明通道，不依赖运行时纹理压缩，也不触发导出警告。
	var image: Image = Image.new()
	return image if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK else null


func _character_alpha_bounds(image: Image) -> Rect2i:
	if image.get_format() != Image.FORMAT_RGBA8:
		image = image.duplicate() as Image
		image.convert(Image.FORMAT_RGBA8)
	var data: PackedByteArray = image.get_data()
	var width: int = image.get_width()
	var height: int = image.get_height()
	var left: int = width
	var right: int = -1
	var top: int = height
	var bottom: int = -1
	for y: int in range(height):
		var row_offset: int = y * width * 4
		for x: int in range(width):
			if data[row_offset + x * 4 + 3] <= 10:
				continue
			left = mini(left, x)
			right = maxi(right, x)
			top = mini(top, y)
			bottom = maxi(bottom, y)
	return Rect2i(left, top, right - left + 1, bottom - top + 1) if right >= left else Rect2i()


func _character_transparent_corners(image: Image, padding: int) -> bool:
	for y: int in range(padding):
		for x: int in range(padding):
			for point: Vector2i in [Vector2i(x, y), Vector2i(image.get_width() - 1 - x, y), Vector2i(x, image.get_height() - 1 - y), Vector2i(image.get_width() - 1 - x, image.get_height() - 1 - y)]:
				if image.get_pixelv(point).a > 0.01:
					return false
	return true


func _character_avatar_mask(image: Image) -> Dictionary:
	var data: PackedByteArray = image.get_data()
	var width: int = image.get_width()
	var height: int = image.get_height()
	var visited: PackedByteArray = PackedByteArray()
	visited.resize(width * height)
	_character_mask_component(data, visited, 0, width, height, false)
	var people: int = 0
	for index: int in range(width * height):
		if visited[index] != 0:
			continue
		var opaque: bool = data[index * 4 + 3] > 10
		var area: int = _character_mask_component(data, visited, index, width, height, opaque)
		# 发丝、耳饰等小分离区域不是背景残片，只计入主要人物轮廓。
		if opaque and area >= width * height / 100:
			people += 1
	return {"people": people}


func _character_avatar_matches_idle(avatar_image: Image, idle: Image, paired: bool) -> bool:
	# 用同源idle的头肩Alpha作参考，允许发辫间隙和耳饰等自然透明结构。
	# 只比较轮廓内部/背景内部，避开两次缩放造成的抗锯齿边缘差异。
	var people: int = 2 if paired else 1
	for person: int in range(people):
		var reference: Image = idle.get_region(Rect2i(person * idle.get_width() / people, 0, idle.get_width() / people, idle.get_height()))
		var actual: Image = avatar_image.get_region(Rect2i(person * 256 / people, 0, 256 / people, 256))
		var source_bounds: Rect2i = _character_alpha_bounds(reference)
		var crop_height: int = roundi(float(source_bounds.size.y) * (0.22 if paired else 0.24))
		reference = reference.get_region(Rect2i(source_bounds.position, Vector2i(source_bounds.size.x, crop_height)))
		var head_bounds: Rect2i = _character_alpha_bounds(reference)
		var actual_bounds: Rect2i = _character_alpha_bounds(actual)
		var checked: int = 0
		var mismatches: int = 0
		for y: int in range(0, actual_bounds.size.y, 2):
			for x: int in range(0, actual_bounds.size.x, 2):
				var source_point: Vector2i = head_bounds.position + Vector2i(int((float(x) + 0.5) * head_bounds.size.x / actual_bounds.size.x), int((float(y) + 0.5) * head_bounds.size.y / actual_bounds.size.y))
				if source_point.x < 2 or source_point.y < 2 or source_point.x >= reference.get_width() - 2 or source_point.y >= reference.get_height() - 2:
					continue
				var minimum_alpha: float = 1.0
				var maximum_alpha: float = 0.0
				for offset_y: int in range(-2, 3):
					for offset_x: int in range(-2, 3):
						var alpha: float = reference.get_pixelv(source_point + Vector2i(offset_x, offset_y)).a
						minimum_alpha = minf(minimum_alpha, alpha)
						maximum_alpha = maxf(maximum_alpha, alpha)
				var actual_alpha: float = actual.get_pixelv(actual_bounds.position + Vector2i(x, y)).a
				checked += 1
				if (minimum_alpha >= 0.97 and actual_alpha < 0.85) or (maximum_alpha <= 0.01 and actual_alpha > 0.2):
					mismatches += 1
		if checked < 200 or mismatches > maxi(2, checked / 500):
			return false
	return true


func _character_mask_component(data: PackedByteArray, visited: PackedByteArray, start: int, width: int, height: int, opaque: bool) -> int:
	var queue: PackedInt32Array = PackedInt32Array([start])
	var offsets: Array[int] = [-1, 1, -width, width]
	visited[start] = 1
	var cursor: int = 0
	while cursor < queue.size():
		var current: int = queue[cursor]
		cursor += 1
		var x: int = current % width
		for direction: int in range(4):
			if (direction == 0 and x == 0) or (direction == 1 and x == width - 1):
				continue
			var neighbour: int = current + offsets[direction]
			if neighbour < 0 or neighbour >= width * height or visited[neighbour] != 0:
				continue
			if (data[neighbour * 4 + 3] > 10) == opaque:
				visited[neighbour] = 1
				queue.append(neighbour)
	return queue.size()


func _character_world(logical_id: String, day: int, slot: int) -> Node2D:
	_go(day, slot)
	if logical_id == "S1":
		task_mgr.accept_task("C-01")
	var world_name: String = String(config_mgr.config_data["world_scenes"][logical_id])
	var packed: PackedScene = load("res://scenes/world/" + world_name + ".tscn") as PackedScene
	_expect(packed != null, "角色验收场景资源 " + logical_id)
	if packed == null:
		return null
	# -s脚本先于Autoload编译；实体类型延迟到场景加载时解析。
	var world: Node2D = packed.instantiate() as Node2D
	world.scene_id = logical_id
	root.add_child(world)
	await process_frame
	await physics_frame
	await process_frame
	return world


func _character_world_anchors(world: Node2D) -> Array[Node2D]:
	var result: Array[Node2D] = []
	for node: Node in world.get_node("NpcAnchors").get_children():
		if node is Node2D and node.has_method("_update_appearance"):
			result.append(node as Node2D)
	return result


func _character_find_anchor(world: Node2D, npc_id: String) -> Node2D:
	for anchor: Node2D in _character_world_anchors(world):
		if anchor.npc_id == npc_id:
			return anchor
	return null


func _character_door_priority(world: Node2D) -> void:
	var door: Area2D = null
	for node: Node in world.get_node("Hotspots").get_children():
		if node is Area2D and node.is_in_group("interact_hotspot") and node.payload.get("kind", "") == "scene":
			door = node as Area2D
			break
	_expect(door != null, "门口E键验收找到场景出口")
	if door == null:
		return
	var anchor: Node2D = _character_world_anchors(world)[0]
	var original_position: Vector2 = anchor.position
	world.player.position = Vector2(door.position.x, world.player.walking_bounds.position.y + 10.0)
	anchor.position = world.player.position + Vector2(6.0, 0.0)
	var interactions: Array[Dictionary] = []
	world.interaction_requested.connect(func(context: Dictionary) -> void: interactions.append(context))
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_E
	key.physical_keycode = KEY_E
	key.pressed = true
	anchor.call("_unhandled_input", key)
	_expect(interactions.is_empty(), "NPC距离更近时仍不抢占门口E键")
	door.call("_unhandled_input", key)
	_expect(interactions.size() == 1 and interactions[0].get("kind", "") == "scene" and interactions[0].get("scene_id", "") == door.payload.get("scene_id", ""), "门口E键实际触发正确场景出口")
	anchor.position = original_position


func _test_player_npc_anti_clipping() -> void:
	ui_mgr.close_all()
	ui_mgr.main = null
	_restart()
	# 1. 物理阻挡防穿模 + 点击自动寻路身侧站定 + 动态刷新防卡死 + 脚底Z-Index前后切换
	var home_world: Node2D = await _character_world("S1", 1, 2)
	_expect(home_world != null, "防穿模测试加载 ZhiyongHome")
	if home_world != null:
		var player: CharacterBody2D = home_world.player as CharacterBody2D
		var hey_anchor: Node2D = _character_find_anchor(home_world, "heyigang")
		_expect(hey_anchor != null, "防穿模测试找到何一刚驻场")
		if hey_anchor != null:
			var foot_blocker: StaticBody2D = hey_anchor.get_node_or_null("FootBlocker") as StaticBody2D
			_expect(foot_blocker != null and foot_blocker.collision_layer == 1 and not foot_blocker.input_pickable and (hey_anchor as Area2D).collision_layer == 2, "FootBlocker物理层与鼠标拾取层分离")
			# (a) 手动移动冲向NPC躯干中心时被脚底物理盒阻挡
			player.cancel_auto_interaction()
			player.position = Vector2(hey_anchor.position.x - 120.0, hey_anchor.position.y)
			await physics_frame
			for _step: int in range(24):
				player.velocity = Vector2(540.0, 0.0)
				player.move_and_slide()
			_expect(absf(player.position.x - hey_anchor.position.x) >= 60.0, "手动行走无法穿入NPC躯干中心")
			# (b) 点击NPC自动寻路停在身侧站定锚点并自动朝向NPC
			var callback_hits: Array[int] = []
			player.position = Vector2(hey_anchor.position.x - 280.0, hey_anchor.position.y)
			await physics_frame
			player.call("move_to_and_interact", hey_anchor, func() -> void: callback_hits.append(1))
			var guard_frames: int = 0
			while callback_hits.is_empty() and guard_frames < 90:
				guard_frames += 1
				await physics_frame
			var stop_dx: float = absf(player.position.x - hey_anchor.position.x)
			_expect(callback_hits.size() == 1, "点击NPC自动接近成功触发交互回调")
			_expect(stop_dx >= 88.0 and stop_dx <= 150.0, "点击NPC停在身侧安全站定距离而非贴脸重合")
			var player_sprite: AnimatedSprite2D = player.get_node("AnimatedSprite2D") as AnimatedSprite2D
			_expect(player_sprite.flip_h == (hey_anchor.global_position.x < player.global_position.x), "站定后主角自动面向目标NPC")
			# (c) 刷新/出生重叠时安全推离防卡死
			player.position = hey_anchor.position
			home_world.call("_ensure_player_clear_of_npcs")
			var clear_dx: float = absf(player.position.x - hey_anchor.position.x)
			var clear_dy: float = absf(player.position.y - hey_anchor.position.y)
			_expect((clear_dx >= 64.0 or clear_dy >= 18.0) and home_world.player.walking_bounds.has_point(player.position), "主角与NPC脚底重合时自动推离且不越界")
			# (d) 脚底Z-Index前后遮挡切换准确
			player.position = Vector2(hey_anchor.position.x - 120.0, hey_anchor.position.y - 28.0)
			await physics_frame
			_expect(player.z_index < hey_anchor.z_index, "主角在NPC脚底后方时Z-Index更小")
			player.position = Vector2(hey_anchor.position.x - 120.0, hey_anchor.position.y + 28.0)
			await physics_frame
			_expect(player.z_index > hey_anchor.z_index, "主角在NPC脚底前方时Z-Index更大")
		home_world.queue_free()
		await process_frame
		await process_frame
	# 2. 真实40px室内地板带：隔离单个NPC的前后绕行；全体布局另由九场景几何覆盖。
	var gulin_world: Node2D = await _character_world("S5", 2, 2)
	_expect(gulin_world != null, "防穿模窄走廊测试加载 GulinHome")
	if gulin_world != null:
		var g_player: CharacterBody2D = gulin_world.player as CharacterBody2D
		var g_anchor: Node2D = _character_find_anchor(gulin_world, "wanqing")
		if g_anchor == null and not _character_world_anchors(gulin_world).is_empty():
			g_anchor = _character_world_anchors(gulin_world)[0]
		_expect(g_anchor != null, "GulinHome 存在驻场NPC用于窄走廊绕行测试")
		if g_anchor != null:
			for other: Node2D in _character_world_anchors(gulin_world):
				if other != g_anchor:
					other.get_node("FootBlocker/FootCollision").set_deferred("disabled",true)
			g_anchor.position = Vector2(1500.0, g_player.walking_bounds.get_center().y)
			for pass_y: float in [gulin_world.player.walking_bounds.position.y + 0.5, gulin_world.player.walking_bounds.end.y - 0.5]:
				g_player.position = Vector2(1340.0, pass_y)
				await physics_frame
				await process_frame
				g_player.position = Vector2(1340.0, pass_y)
				for _step: int in range(38):
					# Fixed 9px physical sweeps avoid frame-duration-dependent travel distance.
					g_player.move_and_collide(Vector2(9.0, 0.0))
				_expect(g_player.position.x > 1620.0, "真实40px地板带可从NPC前后顺畅绕行 y=" + str(pass_y) + " end=" + str(g_player.position))
		gulin_world.queue_free()
		await process_frame
		await process_frame
	_expect(save_mgr.storage_path == "res://tests/.runtime/smoke_loop.json", "防穿模测试全程使用隔离存档")
	print("[SMOKE] 防穿模验收：脚底StaticBody2D阻挡、身侧站定交互、防卡死推离、真实地板带绕行、三线合一Z-Sort")


func _test_demo_c_task_pipeline() -> void:
	print("[SMOKE] 13/13 Demo 六任务闭环、九场景几何、死亡盖章与一键取缔")
	var isolated_path: String = "res://tests/.runtime/smoke_loop.json"
	_expect(save_mgr.get("storage_path") == isolated_path, "Demo 专项严格使用隔离存档")
	if save_mgr.get("storage_path") != isolated_path:
		return
	var config_hash: String = FileAccess.get_sha256("res://data/config.json")
	config_mgr.call("clear_demo_mode_override")
	_expect(not bool(config_mgr.call("is_demo_mode")), "clear_demo_mode_override 恢复磁盘默认无 Demo 锁")
	config_mgr.call("set_demo_mode_override", true)
	_expect(bool(config_mgr.call("is_demo_mode")), "set_demo_mode_override(true) 开启 Demo 回归专项")
	_expect(is_equal_approx(float(config_mgr.call("get_tape_target_price")), 50.0), "磁带机目标 50.00 元")
	_expect(int(config_mgr.call("get_demo_target_c_tasks")) == 6, "Demo 目标 6 项")
	var tasks: Dictionary = task_mgr.get("tasks_c_by_id")
	for task_id: String in tasks:
		var task: Dictionary = tasks[task_id]
		_expect(float(task["reward_money"]) >= 1.3 and float(task["reward_money"]) <= 3.5, "C 类高薪区间 " + task_id)
		for day: int in range(1, 11):
			for slot: int in range(1, 8):
				_expect(bool(task_mgr.call("_window_matches", task, day, slot)), "Demo 全天开放 %s / D%d_%d" % [task_id, day, slot])
	_expect(tasks["C-04"]["scene_id"] == "S12" and tasks["C-08"]["scene_id"] == "S11", "C-04 修理铺与 C-08 B 栋楼道映射")
	for item_id: String in ["item_cassette_flyer", "item_cassette_player"]:
		_expect(String(config_mgr.call("get_item_def", item_id).get("description", "")).contains("50.00 元"), "物品售价描述同步 " + item_id)
	ui_mgr.call("close_all")
	ui_mgr.set("main", null)
	save_mgr.call("reset_all_save")
	demo_day_guard.call("set_lock_override", false)
	await _test_demo_npc_geometry()
	demo_day_guard.call("clear_lock_override")
	# 真正进入 Main，在真实驻场实体上点击并确认任务。
	save_mgr.call("reset_all_save")
	var main_packed: PackedScene = load("res://scenes/main/Main.tscn") as PackedScene
	main_scene = main_packed.instantiate()
	root.add_child(main_scene)
	current_scene = main_scene
	save_mgr.call("restart_loop", "demo_run")
	await process_frame
	_expect(task_mgr.get("accepted_task_ids") == ["C-01", "C-11", "C-04"], "D1_1 三项优选首推任务")
	_expect(task_mgr.get("backup_task_ids").size() == 11, "D1_1 十一项备选，合计14项")
	var hud: Control = main_scene.get_node("UILayer/MainHUD") as Control
	_expect((hud.get("time_label") as Label).text.contains("0 / 6"), "HUD 零工体验 0 / 6")
	# 同一张当前任务卡可取消选中，并在备选页直接接取。
	ui_mgr.call("open_diary", "task")
	await process_frame
	var hub: Control = ui_mgr.get("overlay_stack").back() as Control
	var book: Control = hub.get_node("SubPageContainer").get_child(0) as Control
	book.call("_select", "C-01")
	_expect(book.get("selected_old") == "C-01", "任务本选中当前任务进入替换模式")
	book.call("_select", "C-01")
	_expect(String(book.get("selected_old")).is_empty(), "再次点击当前任务取消替换模式")
	book.call("_set_mode", "replace")
	_expect((book.get("primary") as Button).text == "接取备选", "取消选中后可直接接取备选")
	_expect((book.get("status") as Label).text.contains("/ 6"), "任务本动态显示6次替换上限")
	_expect(book.get_node("TaskScroll") is ScrollContainer and book.get("cards").get_child_count() == 11, "十一项备选均在可滚动任务区")
	ui_mgr.call("close_all")
	# 验证六次额度与九项任务容量，不消耗时间；随后重置回首推队列。
	for index: int in range(6):
		var old_ids: Array = task_mgr.get("accepted_task_ids")
		var backups: Array = task_mgr.get("backup_task_ids")
		_expect(bool(task_mgr.call("replace_task", old_ids[index % old_ids.size()], backups[0])), "Demo 第%d次替换允许" % (index + 1))
	_expect(not bool(task_mgr.call("replace_task", task_mgr.get("accepted_task_ids")[0], task_mgr.get("backup_task_ids")[0])), "Demo 第七次替换拒绝")
	_expect(int(task_mgr.get("swaps_used_today")) == 6, "Demo 每日替换计数为6")
	for task_id: String in task_mgr.get("backup_task_ids").duplicate():
		task_mgr.call("accept_task", task_id)
	_expect(task_mgr.get("accepted_task_ids").size() == 9 and not bool(task_mgr.call("accept_task", task_mgr.get("backup_task_ids")[0])), "任务本最多接取9项")
	save_mgr.call("restart_loop", "demo_run")
	var deaths: Array[String] = []
	var stamps: Array[String] = []
	var forced: Array[String] = []
	var death_callback: Callable = func(ending_id: String, _count: int) -> void: deaths.append(ending_id)
	var stamp_callback: Callable = func(ending_id: String) -> void: stamps.append(ending_id)
	var forced_callback: Callable = func(event_id: String) -> void: forced.append(event_id)
	task_mgr.connect("demo_death_triggered", death_callback)
	ui_mgr.connect("demo_death_seal_stamped", stamp_callback)
	time_sys.connect("forced_event_triggered", forced_callback)
	var route: Array[String] = ["C-01", "C-11", "C-04", "C-08", "C-06", "C-05"]
	for index: int in range(5):
		await _demo_complete_via_dialogue(route[index])
		_expect(int(task_mgr.get("demo_completed_c_tasks_count")) == index + 1, "Demo 任务计数准确 " + route[index])
		_expect(not bool(task_mgr.call("has_pending_forced_event")), "跨过 D1_5 无强制事件锁 " + route[index])
	_expect(time_sys.call("get_time_key") == "D1_6" and forced.is_empty() and deaths.is_empty(), "连续5任务经过 D1_5 且没有强制弹窗或提前死亡")
	_expect((hud.get("time_label") as Label).text.contains("5 / 6"), "HUD 已完成 5 / 6")
	_expect((hud.get("todo_label") as Label).text.contains("接取街坊日常零工"), "当前任务完成后显示备选接单引导")
	save_mgr.call("save_game")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(isolated_path))
	_expect(int(saved["run"]["components"]["tasks"]["demo_c_count"]) == 5, "Demo 计数5真实写入隔离磁盘")
	task_mgr.call("reset_for_new_loop")
	_expect(int(task_mgr.get("demo_completed_c_tasks_count")) == 0, "重载前建立不同的内存任务计数")
	save_mgr.call("load_game")
	_expect(int(task_mgr.get("demo_completed_c_tasks_count")) == 5 and time_sys.call("get_time_key") == "D1_6", "磁盘重载恢复计数5与D1_6")
	var formal_settlements: int = settlement_count
	await _demo_complete_via_dialogue(route[5])
	_expect(deaths == ["DEMO_DEATH_6_TASKS"] and int(task_mgr.get("demo_completed_c_tasks_count")) == 6, "第六任务精确触发一次 Demo 死亡")
	_expect(bool(time_sys.get("settlement_reached")) and settlement_count == formal_settlements, "Demo 锁定时钟且不触发正式结算信号")
	_expect(time_sys.call("get_time_key") == "D1_7", "六次零工各消耗一格，到达 D1_7")
	var ending: Dictionary = save_mgr.call("get_ending_result")
	_expect(bool(ending.get("is_demo_death", false)) and not bool(ending["success"]) and int(ending["demo_completed_c_tasks"]) == 6, "Demo 强制死亡结算结果")
	_expect(bool(save_mgr.call("get_flag", "murdered", false)), "Demo 宿命死亡标记已落盘")
	var money: float = float(save_mgr.call("get_money"))
	task_mgr.call("accept_task", "C-14")
	_expect(task_mgr.call("complete_task", "C-14").is_empty() and is_equal_approx(float(save_mgr.call("get_money")), money), "死亡后不能继续发放任务奖励")
	_expect(deaths.size() == 1 and time_sys.call("get_time_key") == "D1_7", "拒绝额外任务后死亡信号及时间保持一次")
	await process_frame
	var stack: Array = ui_mgr.get("overlay_stack")
	_expect(stack.size() == 1 and stack.back().name == "LoopEndOverlay", "确认对话完全退出，统一三镜头宿命过场单独入栈")
	if stack.is_empty() or stack.back().name != "LoopEndOverlay":
		return
	var transition: Control = stack.back() as Control
	_expect(bool(transition.call("is_mandatory")) and bool(ui_mgr.call("has_modal")), "甜牛奶过场为不可取消模态")
	_expect(transition.get_node("DeathSequenceRoot/Shot1MilkContainer/WhisperSubtitle").get("text") == config_mgr.call("get_demo_config")["death_transition"]["milk_caption"], "宿命文案取自配置")
	var player: Node2D = main_scene.get("current_world").get_node("PlayerZhiyong") as Node2D
	var initial_position: Vector2 = player.position
	var target: Node2D = _character_world_anchors(main_scene.get("current_world"))[0]
	player.call("move_to_and_interact", target, func() -> void: _expect(false, "模态期间不应触发世界回调"))
	await physics_frame
	_expect(player.get("auto_target_node") == null and player.position == initial_position, "过场阻断世界自动行走与交互")
	var escape: InputEventKey = InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	_expect(ui_mgr.get("overlay_stack").back() == transition, "Esc 无法取消死亡过场")
	transition.call("set_timeline_time", 0.65)
	await _capture("11_demo_milk")
	# 自然播放与点击加速都经过同一个结算入口。
	var transition_settings: Dictionary = config_mgr.call("get_section", "death_ending")["timeline"]
	await create_timer(float(transition_settings["total_duration_sec"]) - float(transition.call("get_timeline_time")) + 0.1).timeout
	_expect(ui_mgr.get("overlay_stack").size() == 1 and ui_mgr.get("overlay_stack").back() == transition and is_equal_approx(float(transition.call("get_timeline_time")), float(transition_settings["total_duration_sec"])), "三镜头自然完成后在同一覆层进入结算")
	await _demo_check_sealed_result(stamps, 1)
	ui_mgr.call("close_all")
	ui_mgr.call("show_demo_death_sequence")
	transition = ui_mgr.get("overlay_stack").back() as Control
	transition.call("set_timeline_time", 0.50)
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click)
	await process_frame
	await process_frame
	_expect(ui_mgr.get("overlay_stack").size() == 1 and ui_mgr.get("overlay_stack").back() == transition and is_equal_approx(float(transition.call("get_timeline_time")), float(transition_settings["total_duration_sec"])), "左键立即加速宿命过场且不叠加弹窗")
	await _demo_check_sealed_result(stamps, 2)
	var retained: Array = save_mgr.call("get_persistent_list", "unlocked_clues")
	for task_id: String in route:
		_expect(String(tasks[task_id]["first_clue_id"]) in retained, "六任务线索已记录 " + task_id)
	_expect(retained.size() == 6, "Demo 全程获得6条 C 类线索")
	# 真实返回标题并点击继续调查，验证死亡存档直接恢复结算。
	var result_page: Control = ui_mgr.get("overlay_stack").back() as Control
	(result_page.get_node("DeathSequenceRoot/SettlementButtonBar/ReturnTitleButton") as Button).pressed.emit()
	await process_frame
	await process_frame
	_expect(current_scene != null and current_scene.scene_file_path == "res://scenes/main/StartupScreen.tscn", "返回标题按钮实际切到 StartupScreen")
	_expect(ui_mgr.get("main") == null and not bool(ui_mgr.call("has_modal")), "返回标题后清理 Main 绑定与模态栈")
	var startup: Control = current_scene as Control
	startup.call("skip_to_menu")
	var startup_settings: Dictionary = config_mgr.call("get_section", "startup")
	await create_timer(float(startup_settings["skip_fade_sec"]) + float(startup_settings["menu_fade_in_sec"]) + 0.1).timeout
	(startup.get_node("MenuLayer/MenuContainer/ContinueButton") as Button).pressed.emit()
	await create_timer(float(startup_settings["scene_fade_sec"]) + 0.1).timeout
	await process_frame
	main_scene = current_scene
	_expect(main_scene != null and main_scene.scene_file_path == "res://scenes/main/Main.tscn", "标题继续调查实际重新进入 Main")
	_expect(ui_mgr.get("overlay_stack").size() == 1 and ui_mgr.get("overlay_stack").back().name == "LoopEndOverlay", "死亡存档直接恢复结算，不停留在世界或重播牛奶")
	await _demo_check_sealed_result(stamps, 3)
	_expect(deaths.size() == 1, "返回标题及读档不会重复触发任务死亡信号")
	result_page = ui_mgr.get("overlay_stack").back() as Control
	(result_page.get_node("DeathSequenceRoot/SettlementButtonBar/RestartDemoButton") as Button).pressed.emit()
	await process_frame
	_expect(time_sys.call("get_time_key") == "D1_1" and int(task_mgr.get("demo_completed_c_tasks_count")) == 0, "翻回七月一日重置时钟与零工计数")
	_expect(not bool(save_mgr.call("get_flag", "demo_death_settled", false)) and not bool(time_sys.get("settlement_reached")), "新周目清理死亡标记及结算锁")
	_expect(save_mgr.call("get_persistent_list", "unlocked_clues") == retained, "六条 C 类线索跨周目完整保留")
	_expect(not bool(ui_mgr.call("has_modal")) and (main_scene.get_node("UILayer/MainHUD").get("time_label") as Label).text.contains("0 / 6"), "翻页后关闭结算并恢复HUD 0 / 6")
	main_scene.queue_free()
	await process_frame
	await process_frame
	# 一键取缔：正式窗口、替换额度、门禁、强制事件和六任务不死亡均恢复。
	config_mgr.call("set_demo_mode_override", false)
	save_mgr.call("restart_loop", "teardown_verify")
	_expect(not bool(config_mgr.call("is_demo_mode")) and not bool(task_mgr.call("accept_task", "C-04")), "关闭 Demo 恢复 C-04 正式晚间窗口")
	_expect(int(task_mgr.call("get_max_daily_swaps")) == 2 and int(task_mgr.call("get_max_unfinished_swaps")) == 2, "关闭 Demo 恢复两个2次替换上限")
	for day: int in [1, 2]:
		_go(day, 1)
		for task_id: String in ["C-01", "C-10", "C-11"]:
			if task_id not in task_mgr.get("accepted_task_ids"):
				task_mgr.call("accept_task", task_id)
			_expect(not task_mgr.call("complete_task", task_id).is_empty(), "正式模式完成任务 D%d / %s" % [day, task_id])
	_expect(not bool(time_sys.get("settlement_reached")) and int(task_mgr.get("demo_completed_c_tasks_count")) == 0 and deaths.size() == 1, "取缔后完成六项任务不计Demo进度也不死亡")
	_go(3, 2)
	_expect(not bool(npc_mgr.call("can_enter_home", "zhang_shifu")["allowed"]), "取缔后恢复张师傅住院门禁")
	_go(9, 2)
	_expect(not bool(npc_mgr.call("can_enter_home", "xuya")["allowed"]), "取缔后恢复许雅好感门禁")
	_go(10, 2)
	_expect(not bool(npc_mgr.call("can_enter_home", "gulin")["allowed"]), "取缔后恢复顾琳帮助门禁")
	save_mgr.call("restart_loop", "teardown_forced_verify")
	main_scene = main_packed.instantiate()
	root.add_child(main_scene)
	current_scene = main_scene
	await process_frame
	_expect((main_scene.get_node("UILayer/MainHUD").get("time_label") as Label).text.contains("自由行动剩余"), "取缔后HUD恢复正式自由行动计数")
	_go(1, 5)
	await process_frame
	_expect(bool(task_mgr.call("has_pending_forced_event")), "取缔后 D1_5 A_2 强制拦截恢复")
	_expect(ui_mgr.get("overlay_stack").size() == 1 and ui_mgr.get("overlay_stack").back().name == "DialogueOverlay", "取缔后 Main 恢复强制事件对话")
	_expect(not bool(task_mgr.call("can_complete_task", "C-01")), "正式强制事件拦截 C 类任务")
	main_scene.queue_free()
	await process_frame
	await process_frame
	task_mgr.disconnect("demo_death_triggered", death_callback)
	ui_mgr.disconnect("demo_death_seal_stamped", stamp_callback)
	time_sys.disconnect("forced_event_triggered", forced_callback)
	config_mgr.call("clear_demo_mode_override")
	_expect(not bool(config_mgr.call("is_demo_mode")) and FileAccess.get_sha256("res://data/config.json") == config_hash, "运行时覆盖不修改磁盘配置，结束恢复默认正式无锁模式")
	config_mgr.call("set_demo_mode_override", true)
	save_mgr.call("restart_loop", "smoke_demo_ready")
	_expect(save_mgr.get("storage_path") == "res://tests/.runtime/smoke_loop.json", "Demo 完成、返回标题、读档和取缔全程未触碰玩家存档")
	print("[SMOKE] Demo 路线 = C-01 → C-11 → C-04 → C-08 → C-06 → C-05；D1_1 → D1_7；死亡信号1次")
	print("[SMOKE] Demo 验收：自然/点击过场、盖章、标题继续、六条线索继承、一键取缔全部通过")


func _test_demo_npc_geometry() -> void:
	var rules: Dictionary = config_mgr.call("get_section", "scene_npcs")
	_expect(int(rules["placement"]["group_half_width_px"]) == 140, "保留双人合图140px半宽契约")
	var cases: Array[Dictionary] = [
		{"id": "S0", "day": 1, "slot": 5, "tasks": ["C-02", "C-03", "C-09", "C-13"]},
		{"id": "S6", "day": 4, "slot": 6, "tasks": ["C-06", "C-07", "C-10", "C-12"]},
		{"id": "S1", "day": 4, "slot": 2, "tasks": []},
		{"id": "S4", "day": 9, "slot": 3, "tasks": ["C-14"]},
		{"id": "S5", "day": 10, "slot": 2, "tasks": ["C-05"]},
		{"id": "S9", "day": 10, "slot": 4, "tasks": []},
		{"id": "S10", "day": 2, "slot": 2, "tasks": []},
		{"id": "S11", "day": 6, "slot": 1, "tasks": ["C-08"]},
		{"id": "S12", "day": 3, "slot": 2, "tasks": ["C-04"]}
	]
	for sample: Dictionary in cases:
		save_mgr.call("restart_loop", "demo_geometry")
		_go(int(sample["day"]), int(sample["slot"]))
		for task_id: String in sample["tasks"]:
			if task_id not in task_mgr.get("accepted_task_ids"):
				_expect(bool(task_mgr.call("accept_task", task_id)), "几何场景接取 " + task_id)
		var kind: String = String(config_mgr.get("config_data")["world_scenes"][sample["id"]])
		_expect(rules["positions"].has(kind) and rules["facings"].has(kind) and rules["fallback_slots"].get(kind, []).size() >= 6, "九场景完整坐标/朝向/兜底配置 " + kind)
		var packed: PackedScene = load("res://scenes/world/" + kind + ".tscn") as PackedScene
		var world: Node2D = packed.instantiate() as Node2D
		world.set("scene_id", String(sample["id"]))
		root.add_child(world)
		await process_frame
		var bounds: Rect2 = world.get_node("PlayerZhiyong").get("walking_bounds")
		var anchors: Array[Node2D] = _character_world_anchors(world)
		_expect(not anchors.is_empty(), "九场景均生成可见NPC " + kind)
		var closest_hotspot: float = INF
		var single_gap: float = INF
		var group_gap: float = INF
		var seen: Array[String] = []
		for anchor: Node2D in anchors:
			var npc_id: String = String(anchor.get("npc_id"))
			_expect(npc_id not in seen, "同一人物多个事项不重复生成 " + kind + "/" + npc_id)
			seen.append(npc_id)
			var named: Array = rules["positions"][kind].get(npc_id, [])
			_expect(named.size() == 2 and anchor.position == Vector2(float(named[0]), float(named[1])), "NPC采用精确命名坐标 " + kind + "/" + npc_id)
			_expect(anchor.get("default_facing") == rules["facings"][kind].get(npc_id, ""), "NPC采用配置朝向 " + kind + "/" + npc_id)
			_expect(is_equal_approx(float(anchor.call("get_foot_y")), anchor.global_position.y - 24.0) and anchor.z_index == roundi(anchor.call("get_foot_y")), "保留NPC脚底-24与Z-Sort " + npc_id)
			var standoff: float = 148.0 if bool(anchor.get("is_group_alias")) else 116.0
			for side: float in [-1.0, 1.0]:
				var point: Vector2 = anchor.position + Vector2(side * standoff, 0)
				_expect(bounds.has_point(point), "NPC左右站定点在行走带 " + kind + "/" + npc_id)
				if kind in ["StairwellA", "StairwellB"]:
					_expect(point.x < 1310.0 or point.x > 2410.0, "楼道站定点避开中柱/楼梯/水管 " + npc_id)
				elif kind == "GulinHome":
					_expect(point.x < 2030.0 or point.x > 2110.0, "顾琳家站定点避开剖面墙柱 " + npc_id)
				elif kind == "XuyaHome":
					_expect(point.x < 1990.0 or point.x > 2090.0, "许雅家站定点避开剖面墙柱 " + npc_id)
			for hotspot: Node2D in world.get_node("Hotspots").get_children():
				var reachable: Vector2 = world.to_local(world.get_node("PlayerZhiyong").call("get_interaction_position", hotspot))
				var distance: float = anchor.position.distance_to(reachable)
				closest_hotspot = minf(closest_hotspot, distance)
				_expect(distance >= 130.0, "NPC距全部可达门洞/热区≥130px %s/%s/%.2f" % [kind, npc_id, distance])
			if kind in ["StairwellA", "StairwellB"]:
				_expect(anchor.position.x < 1495.0 or anchor.position.x > 2410.0, "楼道NPC避开楼梯水管带 " + npc_id)
			if kind == "GulinHome" and npc_id == "gulin":
				_expect(anchor.position.x > 2110.0, "顾琳移出混凝土墙柱")
			if kind == "XuyaHome" and npc_id == "xuya":
				_expect(anchor.position.x > 2090.0, "许雅移出混凝土墙柱")
			if kind == "StreetResidentialB" and npc_id == "wangxiufang":
				_expect(anchor.position.x > 1130.0, "王秀芳移出自行车架")
			if kind == "StreetResidentialB" and npc_id == "zhaojianguo":
				_expect(anchor.position.y >= 1180.0, "赵建国站在乒乓球台前")
			if kind == "StreetResidentialA" and anchor.position.x >= 1925.0 and anchor.position.x <= 2320.0:
				_expect(float(anchor.call("get_foot_y")) > 1120.0, "街院人物脚底位于石砌花坛前方 " + npc_id)
		for first: int in range(anchors.size()):
			for second: int in range(first + 1, anchors.size()):
				var paired: bool = bool(anchors[first].get("is_group_alias")) or bool(anchors[second].get("is_group_alias"))
				var gap: Vector2 = (anchors[first].position - anchors[second].position).abs()
				var minimum: float = 215.0 if paired else 150.0
				_expect(gap.x >= minimum or gap.y >= 64.0, "同屏NPC间距单人≥150/双人≥215或纵向≥64 " + kind)
				if gap.y < 64.0:
					if paired:
						group_gap = minf(group_gap, gap.x)
					else:
						single_gap = minf(single_gap, gap.x)
		if kind == "ZhangRepairShop":
			_expect(_character_find_anchor(world, "zhang_shifu") != null and bool(npc_mgr.call("can_enter_home", "zhang_shifu")["allowed"]), "Demo D3住院不隐藏张师傅且修理铺可进")
		if kind in ["XuyaHome", "GulinHome"]:
			_expect(bool(npc_mgr.call("can_enter_home", "xuya" if kind == "XuyaHome" else "gulin")["allowed"]), "Demo D9/D10室内门禁畅通 " + kind)
		print("[SMOKE][NPC] %s | NPC=%d | hotspot_min=%.2f px | single_dx=%s | group_dx=%s | geometry=PASS" % [kind, anchors.size(), closest_hotspot, "—" if is_inf(single_gap) else "%.0f px" % single_gap, "—" if is_inf(group_gap) else "%.0f px" % group_gap])
		world.queue_free()
		await process_frame
		await process_frame


func _demo_complete_via_dialogue(task_id: String) -> void:
	if task_id not in task_mgr.get("accepted_task_ids"):
		_expect(bool(task_mgr.call("accept_task", task_id)), "Demo 接取 " + task_id)
	var task: Dictionary = task_mgr.get("tasks_c_by_id")[task_id]
	main_scene.call("change_world_scene", String(task["scene_id"]))
	await process_frame
	var world: Node2D = main_scene.get("current_world") as Node2D
	var anchor: Node2D = _character_find_anchor(world, String(task["npc_id"]))
	_expect(anchor != null and anchor.get("payload").get("id", "") == task_id, "跨场景找到任务NPC " + task_id)
	if anchor == null:
		return
	ui_mgr.call("handle_world_action", anchor.get("payload"))
	await process_frame
	_expect(ui_mgr.get("overlay_stack").size() == 1 and ui_mgr.get("overlay_stack").back().name == "DialogueOverlay", "任务确认对话打开 " + task_id)
	var dialogue: Control = ui_mgr.get("overlay_stack").back() as Control
	var body: String = (dialogue.get_node("BodyLabel") as Label).text
	_expect(not body.is_empty() and body != "无", "Demo 任务显示暂替对白 " + task_id)
	dialogue.call("confirm")
	dialogue.call("confirm")


func _demo_check_sealed_result(stamps: Array[String], expected_count: int) -> void:
	var page: Control = ui_mgr.get("overlay_stack").back() as Control
	_expect(page.name == "LoopEndOverlay" and bool(page.call("is_mandatory")), "死亡结算为不可取消覆层")
	var archive: Control = page.get_node("DeathSequenceRoot/Shot2DeskRoot/ArchiveDeskContainer") as Control
	var card: TextureRect = archive.get_node("ArchiveSheet") as TextureRect
	var blood: ShaderMaterial = card.material as ShaderMaterial
	_expect(blood != null and int(blood.get_shader_parameter("blood_stage")) == 1, "死亡档案挂载钉孔与干血 stage=1")
	var slot: Control = archive.get_node("StudioSealSlot") as Control
	_expect(slot.has_node("StudioSealStamp") and is_equal_approx(slot.rotation_degrees, -7.2) and slot.pivot_offset == slot.size * 0.5, "制作组印章槽位居中枢轴与-7.2度手工倾角")
	_expect(slot.position + slot.pivot_offset == Vector2(1215, 650), "制作组印章中心对齐(1215,650)")
	var settings: Dictionary = config_mgr.call("get_demo_config")["death_overlay"]
	var asset: String = String(settings["studio_seal_asset"])
	if ResourceLoader.exists(asset):
		_expect((slot.get_node("StudioSealStamp") as TextureRect).texture.resource_path == asset, "优先使用死亡结局正式朱砂印章")
	else:
		_expect(slot.has_node("StudioSealStamp/StudioEmblem") and slot.has_node("StudioSealStamp/StudioSealCredit"), "未导入正式章时自动回退既有徽章及印文")
		_expect(slot.get_node("StudioSealStamp/StudioSealCredit").get_meta("studio_credit") == "哇星大帅 大彤大 睦子米 制作", "回退印章署名精确无误")
	var body: Label = archive.get_node("ArchiveTextGroup/ArchiveBodyLabel") as Label
	_expect(body.text.contains("6 / 6") and body.text.contains("50.00"), "死亡结算显示六任务与50元目标")
	_expect(stamps.size() == expected_count and stamps.back() == "DEMO_DEATH_6_TASKS", "盖章触纸信号每次结算精确一次")
	_expect(slot.scale.is_equal_approx(Vector2.ONE) and is_equal_approx(slot.modulate.a, 1.0) and card.position == Vector2(400, 130) and archive.position == Vector2.ZERO, "下压结束后印章定格且五帧微震恢复原位")
	_expect(page.has_node("DeathSequenceRoot/SettlementButtonBar/RestartDemoButton") and page.has_node("DeathSequenceRoot/SettlementButtonBar/ReturnTitleButton"), "结算提供翻回七月一日/返回标题双按钮")
	_expect(not (page.get_node("DeathSequenceRoot/SettlementButtonBar/RestartDemoButton") as Button).disabled and not (page.get_node("DeathSequenceRoot/SettlementButtonBar/ReturnTitleButton") as Button).disabled, "盖章后双按钮可交互")
	await _capture("12_demo_sealed")


func _test_actor_ground_contact() -> void:
	print("[SMOKE] 落地专项：真实路面、人物鞋底/碰撞/阴影对齐与行走投影")
	ui_mgr.call("close_all")
	ui_mgr.set("main", null)
	save_mgr.call("restart_loop", "ground_hud")
	var main_packed: PackedScene = load("res://scenes/main/Main.tscn") as PackedScene
	var ground_main: Node = main_packed.instantiate()
	root.add_child(ground_main)
	await process_frame
	_expect(not ground_main.has_node("UILayer/MainHUD/ControlsHintBackdrop") and not ground_main.has_node("UILayer/MainHUD/ControlsHintLabel"), "操作提示条已移除，保持真实路面与脚部无遮挡")
	ground_main.queue_free()
	await process_frame
	await process_frame
	var cases: Array[Dictionary] = [
		{"id": "S0", "tasks": ["C-02", "C-03", "C-13"], "min_foot": 1200.0},
		{"id": "S6", "tasks": ["C-06", "C-07", "C-10", "C-12"], "min_foot": 1200.0},
		{"id": "S9", "tasks": [], "min_foot": 1200.0}
	]
	for sample: Dictionary in cases:
		demo_day_guard.call("set_lock_override", false)
		save_mgr.call("restart_loop", "ground_contact")
		_go(10 if sample["id"] == "S9" else 1, 4 if sample["id"] == "S9" else 5)
		demo_day_guard.call("clear_lock_override")
		for task_id: String in sample["tasks"]:
			task_mgr.call("accept_task", task_id)
		var kind: String = String(config_mgr.get("config_data")["world_scenes"][sample["id"]])
		var packed: PackedScene = load("res://scenes/world/" + kind + ".tscn") as PackedScene
		var world: Node2D = packed.instantiate() as Node2D
		root.add_child(world)
		await process_frame
		var player: Node2D = world.get_node("PlayerZhiyong") as Node2D
		_expect(float(player.call("get_foot_y")) >= float(sample["min_foot"]) and float(player.call("get_foot_y")) <= 1280.0, "主角出生脚底落在底图实际道路 " + kind)
		var player_contact: Node2D = player.get_node("GroundContactShadow") as Node2D
		_expect(is_equal_approx(player_contact.global_position.y, float(player.call("get_foot_y"))), "主角接触阴影与脚底同位 " + kind)
		var player_shape: CollisionShape2D = player.get_node("CollisionShape2D") as CollisionShape2D
		_expect((player_shape.shape as CapsuleShape2D).height == 56.0 and player_shape.position.y == -24.0, "校准地面保留主角脚底胶囊与-24基线 " + kind)
		for anchor: Node2D in _character_world_anchors(world):
			var id: String = String(anchor.get("npc_id"))
			var sprite: Sprite2D = anchor.get_node("AvatarSprite") as Sprite2D
			var image: Image = _character_png(String(npc_mgr.get("npcs_by_id")[id]["idle_path"]))
			var shoe_bottom: int = _ground_last_opaque_row(image)
			var drawn_foot: float = sprite.global_position.y + (float(shoe_bottom + 1) - float(image.get_height()) * 0.5) * sprite.global_scale.y
			var foot_y: float = float(anchor.call("get_foot_y"))
			_expect(absf(drawn_foot - foot_y) <= 1.0, "实测透明像素鞋底与物理脚底误差≤1px " + id)
			_expect(foot_y >= float(sample["min_foot"]) and foot_y <= 1280.0, "NPC脚底落在真实路面可见范围 " + id)
			_expect(is_equal_approx((anchor.get_node("FootBlocker/FootCollision") as Node2D).global_position.y, foot_y), "修复后NPC鞋底与碰撞体同步落地 " + id)
			_expect(is_equal_approx((anchor.get_node("GroundContactShadow") as Node2D).global_position.y, foot_y), "修复后NPC鞋底与接触阴影对齐 " + id)
			_expect((anchor.get("prompt") as Label).position.y + (anchor.get("prompt") as Label).size.y <= float(anchor.get("caption_base_y")) + 2.0, "操作提示移至头顶，不遮挡鞋底且不出屏 " + id)
			if sample["id"] == "S0":
				_expect(anchor.position.x < 2330.0, "A栋人物移出右侧楼梯 " + id)
				if anchor.position.x >= 1925.0:
					_expect(foot_y >= 1260.0, "A栋人物站在花坛墙体前真实柏油路 " + id)
			if sample["id"] == "S6" and anchor.position.x >= 1960.0 and anchor.position.x <= 2520.0:
				_expect(foot_y >= 1268.0, "B栋人物站在球台底座前真实路面 " + id)
		# 在旧的悬空坐标输入下走动，物理帧后必须约束整个人物节点到地面。
		for x: float in [220.0, 720.0, 1520.0, 2020.0, 2205.0, 2580.0]:
			player.position = Vector2(x, 1100.0)
			await physics_frame
			await process_frame
			var measured: float = float(player.call("get_foot_y"))
			_expect(measured >= (1198.0 if sample["id"] == "S6" else 1200.0) and measured <= 1280.0, "旧悬空坐标经过行走约束回到路面 %s/x%.0f" % [kind, x])
			if sample["id"] == "S0" and x >= 2380.0:
				_expect(measured >= 1276.0, "主角在楼梯前只走底部路面")
			if sample["id"] == "S0" and x >= 1925.0 and x <= 2320.0:
				_expect(measured >= 1248.0, "主角不能走进花坛墙体投影")
			if sample["id"] == "S6" and ((x >= 100.0 and x <= 1130.0) or (x >= 1960.0 and x <= 2520.0)):
				var prop: Sprite2D = world.get_node("SplitDepthLayer/b_bicycles" if x <= 1130 else "SplitDepthLayer/b_pingpong")
				_expect(measured == world.call("get_ground_floor_y",x) and measured < prop.z_index, "后排落地且被车架或球台遮挡")
				player.position.y = player.walking_bounds.end.y
				await physics_frame
				await process_frame
				_expect(player.z_index > prop.z_index, "前排经过车架或球台时完整可见")
		world.queue_free()
		await process_frame
		await process_frame
	_expect(save_mgr.get("storage_path") == "res://tests/.runtime/smoke_loop.json", "落地整改验收始终使用隔离存档")
	print("[SMOKE] 落地整改：真实路面约束、透明像素鞋底、物理脚底与接触阴影一致；旧悬空坐标回归通过")


func _ground_last_opaque_row(image: Image) -> int:
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	var bytes: PackedByteArray = image.get_data()
	var width: int = image.get_width()
	for y: int in range(image.get_height() - 1, -1, -1):
		for x: int in range(width):
			if bytes[(y * width + x) * 4 + 3] > 127:
				return y
	return -1


func _test_demo_npc_dialogues() -> void:
	print("[SMOKE] 14/14 Demo 暂替对白全覆盖、逐拍翻页、复刷与一键取缔")
	var assertion_start: int = assertion_count
	var failure_start: int = failures.size()
	var isolated_path: String = "res://tests/.runtime/smoke_loop.json"
	_expect(save_mgr.get("storage_path") == isolated_path, "对白专项严格使用 smoke_loop.json 隔离存档")
	if save_mgr.get("storage_path") != isolated_path:
		return
	var protected_hashes: Dictionary = {}
	for path: String in ["res://data/config.json", "res://data/tasks_c.json", "res://data/events_d1_d4.json"]:
		protected_hashes[path] = FileAccess.get_sha256(path)
	config_mgr.call("set_demo_mode_override", true)
	demo_day_guard.call("set_lock_override", false)
	_expect(bool(config_mgr.call("is_demo_dialogue_enabled")), "Demo 覆盖下启用独立暂替对白")
	var original_config: Dictionary = config_mgr.get("config_data").duplicate(true)
	var table: Dictionary = config_mgr.get("demo_dialogues").duplicate(true)
	var tasks: Dictionary = task_mgr.get("tasks_c_by_id")
	_expect(original_config.get("dialogue_hard_constraint", {}) == {"fixed_body_text": "无"}, "正式正文硬约束原封不动")
	_expect(original_config["demo_mode"].get("use_temp_dialogues", false) and original_config["demo_mode"].get("temp_dialogues_table", "") == "demo_dialogues", "暂替对白使用独立表与子开关")
	_expect(table.get("schema_version", "") == "1.0-demo-temp" and table.get("tasks", {}).size() == 14, "暂替表版本与14项 C 类任务齐全")
	var page_sets: Array[Dictionary] = []
	for index: int in range(1, 15):
		var task_id: String = "C-%02d" % index
		var entry: Dictionary = table.get("tasks", {}).get(task_id, {})
		var first: Array = entry.get("first", [])
		var repeat: Array = entry.get("repeat", [])
		_expect(first.size() == 2 and repeat.size() == 1, task_id + " 首做2拍、复刷1拍")
		_expect(entry.get("speaker_id", "") == tasks[task_id]["npc_id"], task_id + " 说话人与正式任务一致")
		_expect(tasks[task_id].get("dialogue_text", "") == "无", task_id + " 正式数据仍为无")
		page_sets.append({"label": task_id + "/first", "pages": first})
		page_sets.append({"label": task_id + "/repeat", "pages": repeat})
		for is_repeat: bool in [false, true]:
			var resolved: Array = config_mgr.call("resolve_demo_dialogue_pages", String(entry.get("speaker_id", "")), {"kind": "task", "id": task_id}, is_repeat)
			_expect(resolved == (repeat if is_repeat else first), task_id + " 首做/复刷解析准确且不落入兜底")
	for section: String in ["visits", "play_talks", "actions", "events"]:
		var entries: Dictionary = table.get(section, {})
		for entry_id: String in entries:
			page_sets.append({"label": section + "/" + entry_id, "pages": entries[entry_id]})
			var payload: Dictionary
			if section == "visits":
				payload = {"kind": "visit", "npc_id": entry_id}
				_expect(config_mgr.call("resolve_demo_dialogue_pages", entry_id, {"kind": "inquiry", "npc_id": entry_id}) == entries[entry_id], "询问台词准确 " + entry_id)
			elif section == "play_talks":
				payload = {"kind": "play_talk", "npc_id": entry_id}
			elif section == "events":
				payload = {"kind": "event", "id": entry_id}
			elif entry_id.begins_with("meal_"):
				payload = {"kind": "meal", "meal": entry_id.trim_prefix("meal_")}
			elif section == "actions" and entry_id.begins_with("shop_inspect_"):
				payload = {"kind": "shop_inspect", "target": entry_id.trim_prefix("shop_inspect_")}
			else:
				payload = {"kind": entry_id}
			_expect(config_mgr.call("resolve_demo_dialogue_pages", entry_id if section in ["visits", "play_talks"] else "", payload) == entries[entry_id], "对应专用台词解析准确 " + section + "/" + entry_id)
	page_sets.append({"label": "fallback", "pages": table.get("fallback", [])})
	var page_count: int = 0
	var max_length: int = 0
	for page_set: Dictionary in page_sets:
		var lines: Array = page_set["pages"]
		_expect_demo_dialogue_pages(lines, String(page_set["label"]))
		page_count += lines.size()
		for line: String in lines:
			max_length = maxi(max_length, line.length())
	# CodexPlan/27 adds three inspections and a second purchase page to the original 89.
	_expect(page_count == 93 and table.get("visits", {}).size() == 25 and table.get("play_talks", {}).size() == 6 and table.get("actions", {}).size() == 9 and table.get("events", {}).size() == 9, "原89拍加商店4拍：25拜访、6玩伴、9生活调查动作、9事件及兜底，共93拍")
	for action_id: String in ["meal_lunch", "meal_dinner", "sleep", "monitor", "buy_tape", "hospital"]:
		_expect(table.get("actions", {}).has(action_id), "原六类生活动作保留 " + action_id)
	var ambient: Dictionary = config_mgr.call("get_section", "scene_npcs").get("ambient_residents", {})
	var ambient_count: int = 0
	var ambient_ids: Array[String] = []
	_expect(ambient.size() == 10, "原9物理场景和独立S8均配置常驻安全槽位")
	for legacy_world: String in ["StreetResidentialA", "StreetResidentialB", "TramCrossing", "ZhiyongHome", "XuyaHome", "GulinHome", "ZhangRepairShop", "StairwellA", "StairwellB"]:
		_expect(ambient.has(legacy_world), "原九场景常驻配置保留 " + legacy_world)
	for world_kind: String in ambient:
		for resident: Dictionary in ambient[world_kind]:
			var npc_id: String = String(resident.get("npc_id", ""))
			var action_kind: String = String(resident.get("action_kind", "visit"))
			var section: String = "play_talks" if action_kind == "play_talk" else "visits"
			_expect(table.get(section, {}).has(npc_id), "常驻有专用台词 " + world_kind + "/" + npc_id)
			var resolved: Array = config_mgr.call("resolve_demo_dialogue_pages", npc_id, {"kind": action_kind, "npc_id": npc_id})
			_expect(resolved == table.get(section, {}).get(npc_id, []), "常驻/玩伴/询问准确覆盖 " + world_kind + "/" + npc_id)
			_expect_demo_dialogue_pages(resolved, world_kind + "/" + npc_id)
			ambient_count += 1
			if npc_id not in ambient_ids:
				ambient_ids.append(npc_id)
	_expect(config_mgr.call("resolve_demo_dialogue_pages", "heyigang", {"kind": "play_talk"}) == table["visits"]["heyigang"], "无玩伴专用台词时回退该NPC拜访台词")
	_expect(config_mgr.call("resolve_demo_dialogue_pages", "heyigang", {"kind": "visit", "npc_id": "xuya"}) == table["visits"]["xuya"], "payload npc_id 优先于说话人")
	_expect(config_mgr.call("resolve_demo_dialogue_pages", "heyigang", {"kind": "__missing"}) == table["visits"]["heyigang"], "未知交互回退说话人拜访台词")
	_expect(config_mgr.call("resolve_demo_dialogue_pages", "__missing", {"kind": "__missing"}) == table["fallback"], "未知人物与入口回退独立表兜底")
	for event: Dictionary in task_mgr.get("events_by_id").values():
		_expect(event.get("dialogue_text", "") == "无", "正式事件原文仍为无 " + String(event["id"]))
	# -s 先于 Autoload 编译：专项仅使用内置节点类型与 call/get 接口。
	ui_mgr.call("close_all")
	ui_mgr.set("main", null)
	save_mgr.call("reset_all_save")
	var packed: PackedScene = load("res://scenes/main/Main.tscn") as PackedScene
	main_scene = packed.instantiate()
	root.add_child(main_scene)
	current_scene = main_scene
	await process_frame
	var settlements: Array[Dictionary] = []
	var on_finished: Callable = func(payload: Dictionary) -> void: settlements.append(payload.duplicate(true))
	ui_mgr.connect("dialogue_finished", on_finished)
	# 所有14项均实际打开首做、翻至第2拍结算，再推进次日实际复刷。
	for index: int in range(1, 15):
		var task_id: String = "C-%02d" % index
		var entry: Dictionary = table["tasks"][task_id]
		save_mgr.call("reset_all_save")
		settlements.clear()
		if task_id not in task_mgr.get("accepted_task_ids"):
			_expect(bool(task_mgr.call("accept_task", task_id)), "对白首做接取 " + task_id)
		ui_mgr.call("handle_world_action", {"kind": "task", "id": task_id})
		await process_frame
		var dialogue: Control = ui_mgr.get("overlay_stack").back() as Control
		var body: Label = dialogue.get_node("BodyLabel") as Label
		var hint: Label = dialogue.get_node("ConfirmHint") as Label
		var portrait_node: Control = dialogue.get_node("PortraitLayer") as Control
		var panel_node: Control = dialogue.get_node("TalkPanel") as Control
		_expect(portrait_node.size == Vector2(340, 340) and panel_node.get_rect() == Rect2(196, 662, 1552, 386), "对话立绘缩小与对话框放大 " + task_id)
		_expect(body.position == Vector2(452, 806) and body.size == Vector2(1056, 106) and body.clip_text and not body.get_rect().intersects(hint.get_rect()), "Demo 羊皮纸安全区固定裁切不重叠 " + task_id)
		_expect(body.get_theme_font_size("font_size") == 24 and body.get_theme_color("font_color") == Color("322820") and body.get_theme_font("font") == ui_mgr.call("get_dialogue_font"), "Demo 24px文楷深褐墨水 " + task_id)
		_expect(body.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT and body.vertical_alignment == (VERTICAL_ALIGNMENT_CENTER if body.get_line_count() <= 2 else VERTICAL_ALIGNMENT_TOP) and body.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART, "Demo 短台词居中、长台词顶对齐自动换行 " + task_id)
		_expect(body.text == entry["first"][0] and hint.text == "点击 / Enter 继续 (1/2)", "首做第1拍与翻页提示 " + task_id)
		_expect(not bool(dialogue.get("confirmed")) and settlements.is_empty() and is_zero_approx(float(save_mgr.call("get_money"))) and time_sys.call("get_time_key") == "D1_1", "第1拍未结算奖励或时间 " + task_id)
		if task_id == "C-01":
			_expect(body.text.contains("两块五"), "C-01 首拍明确两块五")
		dialogue.call("advance_or_confirm")
		_expect(body.text == entry["first"][1] and hint.text == "点击 / Enter 确认" and int(dialogue.get("page_index")) == 1, "翻至第2拍并显示末拍确认 " + task_id)
		_expect(ui_mgr.get("overlay_stack").back() == dialogue and bool(ui_mgr.call("has_modal")) and not bool(dialogue.get("confirmed")) and settlements.is_empty(), "翻页保持模态且不提前关闭 " + task_id)
		_expect(is_zero_approx(float(save_mgr.call("get_money"))) and time_sys.call("get_time_key") == "D1_1" and not bool(clue_mgr.call("is_clue_unlocked", String(tasks[task_id]["first_clue_id"]))), "第2拍确认前不发钱线索、不推进时间 " + task_id)
		if task_id == "C-01":
			_expect(body.text.contains("八年") and body.text.contains("花坛"), "C-01 第二拍包含八年与花坛线索")
		dialogue.call("advance_or_confirm")
		dialogue.call("advance_or_confirm")
		dialogue.call("confirm")
		var reward: float = float(tasks[task_id]["reward_money"])
		_expect(settlements.size() == 1 and bool(dialogue.get("confirmed")) and not bool(ui_mgr.call("has_modal")), "末拍确认只结算一次并退出 " + task_id)
		_expect(is_equal_approx(float(save_mgr.call("get_money")), reward) and bool(clue_mgr.call("is_clue_unlocked", String(tasks[task_id]["first_clue_id"]))) and time_sys.call("get_time_key") == "D1_2", "首做奖励/线索/一格时间准确 " + task_id)
		await process_frame
		_go(2, 1)
		if task_id not in task_mgr.get("accepted_task_ids"):
			_expect(bool(task_mgr.call("accept_task", task_id)), "次日对白复刷接取 " + task_id)
		var retained: Array = save_mgr.call("get_persistent_list", "unlocked_clues")
		ui_mgr.call("handle_world_action", {"kind": "task", "id": task_id})
		await process_frame
		dialogue = ui_mgr.get("overlay_stack").back() as Control
		_expect(dialogue.get("pages") == entry["repeat"] and (dialogue.get_node("BodyLabel") as Label).text == entry["repeat"][0] and (dialogue.get_node("ConfirmHint") as Label).text == "点击 / Enter 确认", "次日自动切换复刷单拍 " + task_id)
		dialogue.call("confirm")
		dialogue.call("confirm")
		_expect(settlements.size() == 2 and is_equal_approx(float(save_mgr.call("get_money")), 2.0 * reward) and time_sys.call("get_time_key") == "D2_2", "复刷直通confirm只给一次钱并耗一格 " + task_id)
		_expect(save_mgr.call("get_persistent_list", "unlocked_clues") == retained and int(task_mgr.get("demo_completed_c_tasks_count")) == 2, "复刷不重复发线索且不改变Demo计数规则 " + task_id)
		await process_frame
	# 首拍直接 confirm 仍一步结算，不要求自动化脚本遍历全部拍数。
	save_mgr.call("reset_all_save")
	settlements.clear()
	ui_mgr.call("handle_world_action", {"kind": "task", "id": "C-01"})
	var direct: Control = ui_mgr.get("overlay_stack").back() as Control
	_expect(int(direct.get("page_index")) == 0 and direct.get("pages").size() == 2, "直通兼容用例从两拍中的首拍开始")
	direct.call("confirm")
	direct.call("confirm")
	_expect(settlements.size() == 1 and is_equal_approx(float(save_mgr.call("get_money")), 2.5) and not bool(ui_mgr.call("has_modal")), "公开confirm首拍立即结算2.50元且防重入")
	await process_frame
	for keycode: int in [KEY_ENTER, KEY_SPACE]:
		save_mgr.call("reset_all_save")
		settlements.clear()
		ui_mgr.call("handle_world_action", {"kind": "task", "id": "C-01"})
		await process_frame
		var dialogue: Control = ui_mgr.get("overlay_stack").back() as Control
		var key: InputEventKey = InputEventKey.new()
		key.keycode = keycode
		key.pressed = true
		key.echo = true
		root.push_input(key)
		_expect(int(dialogue.get("page_index")) == 0, "键盘长按回声不跳拍 " + str(keycode))
		key.echo = false
		root.push_input(key)
		key.pressed = false
		root.push_input(key)
		_expect(int(dialogue.get("page_index")) == 1 and settlements.is_empty(), "Enter/Space 实际输入只翻一拍 " + str(keycode))
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.pressed = true
		click.button_index = MOUSE_BUTTON_RIGHT
		dialogue.emit_signal("gui_input", click)
		_expect(settlements.is_empty(), "右键不确认对白 " + str(keycode))
		click.button_index = MOUSE_BUTTON_LEFT
		dialogue.emit_signal("gui_input", click)
		_expect(settlements.size() == 1 and not bool(ui_mgr.call("has_modal")), "左键末拍确认并关闭 " + str(keycode))
		await process_frame
	# 实际饭桌未附餐别，展示应跟随时段，同时不改动确认的原始 payload。
	save_mgr.call("reset_all_save")
	for sample: Dictionary in [{"day": 1, "slot": 3, "meal": "lunch"}, {"day": 2, "slot": 6, "meal": "dinner"}]:
		_go(int(sample["day"]), int(sample["slot"]))
		ui_mgr.call("handle_world_action", {"kind": "meal"})
		var meal_page: Control = ui_mgr.get("overlay_stack").back() as Control
		_expect((meal_page.get_node("BodyLabel") as Label).text == table["actions"]["meal_" + String(sample["meal"])][0], "真实饭桌按时段显示午/晚饭 " + String(sample["meal"]))
		_expect(meal_page.get("context") == {"kind": "meal"}, "餐别补齐只影响展示 " + String(sample["meal"]))
		ui_mgr.call("close_all")
		await process_frame
	# 子开关、整项Demo关闭、缺失缓存均回退；同一覆层重显也必须恢复布局。
	save_mgr.call("reset_all_save")
	ui_mgr.call("handle_world_action", {"kind": "task", "id": "C-01"})
	var teardown: Control = ui_mgr.get("overlay_stack").back() as Control
	var feature_off: Dictionary = original_config.duplicate(true)
	feature_off["demo_mode"]["use_temp_dialogues"] = false
	config_mgr.set("config_data", feature_off)
	_expect(bool(config_mgr.call("is_demo_mode")) and not bool(config_mgr.call("is_demo_dialogue_enabled")), "只关暂替子开关不影响08号Demo管线")
	teardown.call("display_dialogue", "heyigang", "何一刚", {"kind": "task", "id": "C-01", "tier": "important", "dialogue_text": "禁止作为正文"})
	_expect_formal_dialogue(teardown)
	_expect((teardown.get_node("BodyLabel") as Label).get_theme_font("font") == ui_mgr.call("get_dialogue_font", "important"), "正式模式保留原有重要对话字体")
	config_mgr.set("config_data", original_config)
	teardown.call("display_dialogue", "heyigang", "何一刚", {"kind": "task", "id": "C-01"})
	_expect((teardown.get_node("BodyLabel") as Label).position == Vector2(452, 806) and teardown.get("pages") == table["tasks"]["C-01"]["first"] and int(teardown.get("page_index")) == 0, "重新开启恢复Demo首拍与安全区")
	ui_mgr.call("close_all")
	config_mgr.call("set_demo_mode_override", false)
	_expect(not bool(config_mgr.call("is_demo_dialogue_enabled")) and config_mgr.call("resolve_demo_dialogue_pages", "heyigang", {"kind": "task", "id": "C-01"}, true) == ["无"], "set_demo_mode_override(false)一键回退单字无")
	ui_mgr.call("show_dialogue_overlay", "heyigang", "何一刚", {"kind": "task", "id": "C-01"})
	teardown = ui_mgr.get("overlay_stack").back() as Control
	_expect_formal_dialogue(teardown)
	config_mgr.call("set_demo_mode_override", true)
	config_mgr.set("demo_dialogues", {})
	_expect(not bool(config_mgr.call("is_demo_dialogue_enabled")), "移除暂替表后空缓存自动停用")
	teardown.call("display_dialogue", "heyigang", "何一刚", {"kind": "task", "id": "C-01"})
	_expect_formal_dialogue(teardown)
	config_mgr.set("demo_dialogues", table)
	_expect(bool(config_mgr.call("is_demo_dialogue_enabled")), "验收结束恢复默认暂替对白")
	ui_mgr.disconnect("dialogue_finished", on_finished)
	demo_day_guard.call("clear_lock_override")
	ui_mgr.call("close_all")
	main_scene.queue_free()
	await process_frame
	await process_frame
	save_mgr.call("restart_loop", "smoke_temp_dialogues_ready")
	for path: String in protected_hashes:
		_expect(FileAccess.get_sha256(path) == protected_hashes[path], "双模测试未改写正式表/磁盘配置 " + path)
	_expect(save_mgr.get("storage_path") == "res://tests/.runtime/smoke_loop.json", "对白全部流程保持隔离且玩家存档未变")
	print("[SMOKE] 暂替对白覆盖：14/14首做与复刷；%d/10场景，%d常驻入口，%d人物；%d拍，最长%d/56字" % [ambient.size(), ambient_count, ambient_ids.size(), page_count, max_length])
	if failures.size() == failure_start:
		print("[SMOKE] 暂替对白专项：%d ASSERTIONS PASSED（全部任务翻页/次日复刷/confirm直通/Enter/Space/左键/午晚饭/一键取缔）" % (assertion_count - assertion_start))
	else:
		print("[SMOKE] 暂替对白专项：FAILED COUNT = %d / %d" % [failures.size() - failure_start, assertion_count - assertion_start])


func _expect_demo_dialogue_pages(lines: Array, label: String) -> void:
	_expect(not lines.is_empty(), "对白非空 " + label)
	for index: int in range(lines.size()):
		var line: String = String(lines[index]).strip_edges()
		_expect(not line.is_empty() and line != "无", "对白正文有效 %s/%d" % [label, index])
		_expect(line.length() <= 56, "每拍≤56字 %s/%d（%d字）" % [label, index, line.length()])


func _expect_formal_dialogue(dialogue: Control) -> void:
	var body: Label = dialogue.get_node("BodyLabel") as Label
	var speaker: Label = dialogue.get_node("SpeakerNameLabel") as Label
	var hint: Label = dialogue.get_node("ConfirmHint") as Label
	var portrait_node: Control = dialogue.get_node("PortraitLayer") as Control
	var panel_node: Control = dialogue.get_node("TalkPanel") as Control
	var parchment_safe: Rect2 = Rect2(438, 802, 1084, 145)
	_expect(portrait_node.size == Vector2(340, 340) and panel_node.get_rect() == Rect2(196, 662, 1552, 386), "正式模式立绘缩小与对话框放大")
	_expect(body.text == "无" and dialogue.get("pages") == ["无"] and int(dialogue.get("page_index")) == 0, "正式模式仅一拍无占位")
	_expect(body.position == Vector2(452, 806) and body.size == Vector2(1056, 106) and body.get_theme_font_size("font_size") == 36 and body.clip_text and speaker.clip_text, "正式模式固定框内Rect2(452,806,1056,106)与36px")
	_expect(parchment_safe.encloses(body.get_rect()) and parchment_safe.encloses(hint.get_rect()) and not body.get_rect().intersects(hint.get_rect()), "正文与确认提示均严格固定在羊皮纸框内且互不重叠")
	_expect(body.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and body.vertical_alignment == VERTICAL_ALIGNMENT_CENTER and body.get_theme_color("font_color") == Color("322820"), "正式模式原有居中与墨色")
	_expect(hint.text == "点击 / Enter 确认", "正式模式确认提示不带翻页")


func _test_hud_money_progress() -> void:
	print("[SMOKE] HUD 金钱专项：同源空槽、50格标尺、裁剪涨条、读档与重启即时归位")
	var assertion_start: int = assertion_count
	var failure_start: int = failures.size()
	var isolated_path: String = "res://tests/.runtime/smoke_loop.json"
	_expect(save_mgr.get("storage_path") == isolated_path, "HUD 专项严格使用 smoke_loop.json 隔离存档")
	if save_mgr.get("storage_path") != isolated_path:
		return
	var config_hash: String = FileAccess.get_sha256("res://data/config.json")
	var settings: Dictionary = config_mgr.call("get_section", "hud_money")
	var assets: Dictionary = settings["assets"]
	var source: Image = Image.new()
	var empty: Image = Image.new()
	var fill: Image = Image.new()
	_expect(source.load_png_from_buffer(FileAccess.get_file_as_bytes(String(assets["source"]))) == OK, "可读取原版 HUD 同源 PNG")
	for key: String in ["empty_panel", "fill"]:
		_expect(ResourceLoader.exists(String(assets[key])), "派生 HUD 正式资源已导入 " + key)
	_expect(empty.load_png_from_buffer(FileAccess.get_file_as_bytes(String(assets["empty_panel"]))) == OK and empty.get_size() == Vector2i(946, 141) and empty.get_format() == Image.FORMAT_RGBA8, "空槽底板 946x141 RGBA8")
	_expect(fill.load_png_from_buffer(FileAccess.get_file_as_bytes(String(assets["fill"]))) == OK and fill.get_size() == Vector2i(814, 60) and fill.get_format() == Image.FORMAT_RGBA8, "原版朱砂填充 814x60 RGBA8")
	var source_rect: Rect2i = Rect2i(74, 34, 814, 60)
	_expect(fill.get_data() == source.get_region(source_rect).get_data(), "填充逐字节等于原图 (74,34,814,60) 原样裁切")
	var exterior_matches: bool = true
	for y: int in range(source.get_height()):
		for x: int in range(source.get_width()):
			if not source_rect.has_point(Vector2i(x, y)) and empty.get_pixel(x, y) != source.get_pixel(x, y):
				exterior_matches = false
	_expect(exterior_matches, "凹槽之外所有像素及Alpha与原图一致，边框/铰链/原黄铜标尺保留")
	var center: Color = empty.get_pixelv(source_rect.get_center())
	_expect(center.a > 0.95 and center.r < 0.20 and center.g > 0.05 and center.r - center.g < 0.07, "0元槽中心为深褐肌理，不再预烘焙满红或纯黑")
	var rebuilt: Image = empty.duplicate() as Image
	rebuilt.blit_rect(fill, Rect2i(Vector2i.ZERO, fill.get_size()), source_rect.position)
	_expect(rebuilt.get_data() == source.get_data(), "满格回填可逐字节还原整张原版美术")
	config_mgr.call("set_demo_mode_override", true)
	ui_mgr.call("close_all")
	save_mgr.call("restart_loop", "hud_money_initial")
	main_scene = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate()
	root.add_child(main_scene)
	current_scene = main_scene
	var hud: Control = main_scene.get_node("UILayer/MainHUD") as Control
	var panel: Control = hud.get_node("TopLeftMoneyPanel") as Control
	var track: Control = panel.get_node("MoneyTrack") as Control
	var current: Control = hud.get("current_money_fill") as Control
	var expected: Control = hud.get("expected_income_fill") as Control
	var marker: ColorRect = hud.get("money_marker") as ColorRect
	var progress: Label = hud.get("progress_label") as Label
	var delta: Label = hud.get("delta_label") as Label
	var texture: TextureRect = current.get_node("MoneyFillTexture") as TextureRect
	var ruler: Control = panel.get_node("BrassMoneyRuler") as Control
	var target: float = float(config_mgr.call("get_tape_target_price"))
	var duration: float = float(settings["tween_duration_sec"])
	var width: float = track.size.x
	_expect(is_equal_approx(target, 50.0) and is_equal_approx(width, 533.0), "当前配置目标50元，主槽可用宽533px")
	_expect(track.get_rect() == Rect2(49, 22, width, 40), "MoneyTrack 精确映射源主凹槽，移除旧底部12px细条")
	_expect(current.clip_contents and expected.clip_contents and texture.size == track.size, "实得与预计使用裁剪容器，红纹理固定全轨道尺寸")
	_expect(is_zero_approx(current.size.x) and progress.text.contains("0.00 / 50.00"), "初始化第1帧即为0px空槽与0.00/50.00元")
	_expect(expected.size.x > 0.0 and expected.visible and not marker.visible and hud.get("money_tween") == null, "初始化预计收入立即可见，实得游标隐藏且无延迟补间")
	_expect(is_equal_approx(expected.size.x, width * clampf(float(task_mgr.call("get_expected_income_summary")["pending_gain"]) / target, 0.0, 1.0)), "初始预计收入取自已接零工")
	_expect(panel.position.y + panel.size.y <= 120.0, "金钱面板与标尺保持在y<=120顶部安全区")
	_expect(ruler.get_child_count() == 51, "50个等分间隔由51条同源黄铜刻线完整呈现")
	for index: int in range(51):
		var tick: TextureRect = ruler.get_child(index) as TextureRect
		_expect(absf(tick.position.x + tick.size.x * 0.5 - width * float(index) / 50.0) <= 0.01 and tick.texture is AtlasTexture, "黄铜刻线%02d精确对准主槽且取样自原图" % index)
	_expect(marker.size == Vector2(3,26) and marker.position.y == track.size.y - 6, "黄铜游标在刻度带避开进度文字")
	for label: Label in [progress, delta]:
		_expect(label.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT and label.get_theme_constant("outline_size") == 2 and label.get_theme_color("font_outline_color") == Color("1a120e"), "主槽内文字左对齐、深暖黑2px描边 " + String(label.name))
	var old_frame_found: bool = false
	for node: Node in panel.find_children("*", "NinePatchRect", true, false):
		if (node as NinePatchRect).texture.resource_path.ends_with("bar_progress_frame.png"):
			old_frame_found = true
	_expect(not old_frame_found, "50格标尺上无异风格九宫格或第二条进度框")
	await _capture("14_money_hud_empty")
	var previous_width: float = current.size.x
	for amount: float in [5.0, 25.0, 49.5]:
		_expect(bool(save_mgr.call("add_money", amount - float(save_mgr.call("get_money")))), "金钱信号实际入账至%.2f元" % amount)
		_expect(is_equal_approx(current.size.x, previous_width), "%.2f元从当前可见宽度开始补间，不瞬间跳满" % amount)
		await create_timer(duration * 0.4).timeout
		_expect(current.size.x > previous_width and current.size.x < width * amount / target, "%.2f元补间途中平滑上涨" % amount)
		_expect(is_equal_approx(marker.position.x + marker.size.x * 0.5, current.size.x), "补间中游标始终跟随实得条前沿")
		await create_timer(duration + 0.03).timeout
		_expect(absf(current.size.x - width * amount / target) <= 0.5 and current.size.x > previous_width, "%.2f元实得宽度按比例单调递增" % amount)
		_expect(texture.size == track.size and texture.scale == Vector2.ONE, "低金额只裁剪、不挤压朱砂纹理 %.2f" % amount)
		if is_equal_approx(amount, 25.0):
			_expect(absf(current.size.x - width * 0.5) <= 0.5, "25元精确半槽")
			await _capture("15_money_hud_half")
		previous_width = current.size.x
	var monitor_cost: float = float(config_mgr.call("get_monitor_replay_cost"))
	_expect(bool(save_mgr.call("add_money", -monitor_cost)), "监控等消费的负金钱信号")
	await create_timer(duration + 0.03).timeout
	_expect(current.size.x < previous_width and absf(current.size.x - width * float(save_mgr.call("get_money")) / target) <= 0.5, "扣费后朱砂实得条按比例平滑回退")
	save_mgr.call("add_money", target - float(save_mgr.call("get_money")))
	await create_timer(duration + 0.03).timeout
	_expect(current.size.x == width and expected.size.x <= width and not expected.visible, "达到目标精确100%满槽且收起待入账预览")
	_expect(progress.get_theme_color("font_color") == Color("ffd47a") and delta.text == settings["achieved_hint"], "达标字体切暖金并明确显示已攒够目标")
	_expect(marker.color == Color(settings["achieved_marker_color"]) and current.modulate == Color.WHITE, "达标游标提亮，朱砂填充保持原美术色彩")
	await _capture("16_money_hud_full")
	save_mgr.call("add_money", 5.0)
	_expect(current.size.x == width and expected.size.x <= width and progress.text.contains("55.00 / 50.00"), "55元溢出仍严格封顶533px，不穿过右边框")
	save_mgr.call("add_money", -20.0)
	_expect(hud.get("money_tween") != null, "重启前构造未结束的金钱补间")
	save_mgr.call("restart_loop", "hud_money_immediate_reset")
	_expect(is_zero_approx(current.size.x) and hud.get("money_tween") == null and hud.get("money_pulse_tween") == null and not marker.visible, "周目重启同一帧归零并杀掉旧涨条/脉冲补间")
	await create_timer(duration + 0.03).timeout
	_expect(is_zero_approx(current.size.x) and expected.size.x > 0.0, "旧补间不会在后续帧把重启后的空槽重新填回")
	save_mgr.call("add_money", 25.0)
	hud.call("_refresh", false)
	save_mgr.call("save_game")
	save_mgr.call("add_money", 10.0)
	save_mgr.call("load_game")
	_expect(absf(current.size.x - width * 0.5) <= 0.5 and progress.text.contains("25.00 / 50.00") and hud.get("money_tween") == null, "实际读档信号立即恢复25元半槽，未等待Tween")
	var pending_before: float = float(task_mgr.call("get_expected_income_summary")["pending_gain"])
	var candidate: String = String(task_mgr.get("backup_task_ids")[0])
	_expect(bool(task_mgr.call("accept_task", candidate)), "接取备用零工用于收入预览联动")
	await create_timer(duration + 0.03).timeout
	var pending_after: float = float(task_mgr.call("get_expected_income_summary")["pending_gain"])
	_expect(pending_after > pending_before and absf(expected.size.x - width * clampf((25.0 + pending_after) / target, 0.0, 1.0)) <= 0.5 and absf(current.size.x - width * 0.5) <= 0.5, "接单仅平滑扩展琥珀预计区间，实得条不虚涨")
	var accepted: Array = task_mgr.get("accepted_task_ids")
	var replace_candidate: String = ""
	for task_id: String in task_mgr.get("backup_task_ids"):
		if not is_equal_approx(float(task_mgr.get("tasks_c_by_id")[task_id]["reward_money"]), float(task_mgr.get("tasks_c_by_id")[accepted[0]]["reward_money"])):
			replace_candidate = task_id
			break
	_expect(not replace_candidate.is_empty() and bool(task_mgr.call("replace_task", String(accepted[0]), replace_candidate)), "替换不同奖励的零工")
	await create_timer(duration + 0.03).timeout
	var pending_replaced: float = float(task_mgr.call("get_expected_income_summary")["pending_gain"])
	_expect(not is_equal_approx(pending_replaced, pending_after) and absf(expected.size.x - width * clampf((25.0 + pending_replaced) / target, 0.0, 1.0)) <= 0.5, "替换任务后预计条准确同步奖励差值")
	var task_result: Dictionary = task_mgr.call("complete_task", candidate)
	await create_timer(duration + 0.03).timeout
	_expect(not task_result.is_empty() and absf(current.size.x - width * float(save_mgr.call("get_money")) / target) <= 0.5, "实际零工结算经过多信号刷新后仍正确完成涨条")
	var original_config: Dictionary = config_mgr.get("config_data").duplicate(true)
	var altered_config: Dictionary = original_config.duplicate(true)
	altered_config["economy"]["tape_target_price"] = target * 2.0
	config_mgr.set("config_data", altered_config)
	hud.call("_refresh", false)
	_expect(absf(current.size.x - width * float(save_mgr.call("get_money")) / (target * 2.0)) <= 0.5 and progress.text.contains("100.00"), "目标配置改为100元时分母同步变化，无硬编码50元")
	altered_config["economy"]["tape_target_price"] = 0.0
	hud.call("_refresh", false)
	_expect(is_finite(current.size.x) and current.size.x >= 0.0 and current.size.x <= width, "零目标异常配置由0.01分母保护，宽度有限且钳制")
	config_mgr.set("config_data", original_config)
	hud.call("_refresh", false)
	ui_mgr.call("close_all")
	main_scene.queue_free()
	await process_frame
	await process_frame
	save_mgr.call("restart_loop", "hud_money_ready")
	_expect(save_mgr.get("storage_path") == isolated_path and FileAccess.get_sha256("res://data/config.json") == config_hash, "HUD 专项保持隔离且不修改磁盘配置")
	_expect(save_mgr.get("storage_path") == "res://tests/.runtime/smoke_loop.json", "HUD 全部收支/重启/读档测试未改玩家存档")
	if failures.size() == failure_start:
		print("[SMOKE] HUD 金钱专项：%d ASSERTIONS PASSED（0/5/25/49.5/50/55元、扣费、50格、裁剪、接单/替换、重启/读档、配置分母）" % (assertion_count - assertion_start))


func _test_death_ending_animation() -> void:
	print("[SMOKE] 死亡结局专项：7.05s / 60fps 九阶段、低语渐隐、眩晕倾角、确定性倒拖与快进")
	var assertion_start: int = assertion_count
	var failure_start: int = failures.size()
	var isolated_path: String = "res://tests/.runtime/smoke_loop.json"
	_expect(save_mgr.get("storage_path") == isolated_path, "死亡动画严格使用隔离存档")
	if save_mgr.get("storage_path") != isolated_path:
		return
	var config_hash: String = FileAccess.get_sha256("res://data/config.json")
	var settings: Dictionary = config_mgr.call("get_section", "death_ending")
	_expect(not settings.is_empty(), "death_ending 顶层配置存在")
	if settings.is_empty():
		return
	var timeline: Dictionary = settings["timeline"]
	var motion: Dictionary = settings["motion"]
	var total_duration: float = float(timeline["total_duration_sec"])
	var fps: int = int(settings["fps"])
	var frame_count: int = roundi(total_duration * float(fps))
	var layout: Dictionary = settings["layout"]
	var variants: Dictionary = settings["variants"]
	var assets: Dictionary = settings["assets"]
	var asset_keys: Array[String] = ["shot1_milk_bedside", "shot2_wood_desk_bg", "archive_sheet", "studio_seal_stamp", "stamp_press_body"]
	var formal_flags: Array[String] = ["uses_formal_milk_art", "uses_formal_desk_art", "uses_formal_archive_art", "uses_formal_seal_art", "uses_formal_stamp_body_art"]
	var sizes: Array[Vector2] = [Vector2(1920, 1080), Vector2(1920, 1080), Vector2(1120, 760), Vector2(640, 640), Vector2(640, 640)]
	var seal_size: Vector2 = Vector2(float(layout["seal_size"][0]), float(layout["seal_size"][1]))
	var seal_center: Vector2 = Vector2(float(layout["seal_center"][0]), float(layout["seal_center"][1]))
	var press_size: Vector2 = Vector2(float(layout["stamp_body_size"][0]), float(layout["stamp_body_size"][1]))
	var impact_scale: Vector2 = Vector2.ONE * float(layout["stamp_impact_scale"])
	var stain_max: float = float(motion["archive_blood_intensity"])
	var footprints: Dictionary = {}
	_expect(settings["studio_credit"] == "哇星大帅 大彤大 睦子米 制作", "制作组署名逐字精确")
	_expect(is_equal_approx(total_duration, 7.05) and fps == 60, "全片 7.05s / 60fps 共423帧")
	_expect(is_equal_approx(float(timeline["preroll_end_sec"]), 0.25) and is_equal_approx(float(timeline["shot1_end_sec"]) - float(timeline["preroll_end_sec"]), 3.95), "保留0.25s预备拍，牛奶与晕死延长至3.95s")
	_expect(frame_count + 1 >= 289, "完整60fps倒拖采样至少保留289个时刻")
	var backup_transition: Dictionary = config_mgr.call("get_demo_config")["death_transition"]
	_expect(is_equal_approx(float(backup_transition["night_milk_fade_sec"]), 1.20) and is_equal_approx(float(backup_transition["milk_hold_sec"]), 2.40), "备用牛奶过渡层同步1.20s淡入与2.40s停留")
	_expect(is_equal_approx(float(settings["skip_guard_sec"]), 0.22), "快进防误触窗口0.22s")
	_expect(Vector2(float(layout["seal_center"][0]), float(layout["seal_center"][1])) == Vector2(1215, 650) and is_equal_approx(float(layout["seal_rotation_deg"]), -7.2), "配置固定盖章中心及倾角")
	_expect(is_equal_approx(float(timeline["shot2_silence_end_sec"]) - float(timeline["shot2_silence_start_sec"]), 0.20), "档案到下压前保留0.20s蓄力拍")
	_expect(seal_size.x == seal_size.y and seal_size.x <= float(layout["archive_rect"][2]) * 0.23, "圆印与档案纸比例接近真实公章，避免巨型徽章感")
	_expect(stain_max > 0.0 and stain_max <= 0.25, "死亡档案仅保留克制旧褐污渍，不将整圈纸边染红")
	var lift_exit: Vector2 = Vector2(float(layout["stamp_lift_center"][0]), float(layout["stamp_lift_center"][1]))
	var lift_half_size: Vector2 = press_size * float(layout["stamp_lift_scale"]) * 0.5
	var lift_angle: float = deg_to_rad(float(layout["seal_rotation_deg"]))
	var lift_half_width: float = absf(cos(lift_angle)) * lift_half_size.x + absf(sin(lift_angle)) * lift_half_size.y
	_expect(lift_exit.x - lift_half_width > float(config_mgr.call("get_section", "viewport")["width"]), "拔章轨迹真正离开画面，不在纸面上原地淡成半透明")
	if DirAccess.dir_exists_absolute("res://死亡结局"):
		_expect(FileAccess.file_exists("res://死亡结局/.gdignore") and FileAccess.get_file_as_string("res://死亡结局/.gdignore").is_empty(), "原始死亡美术目录已由空.gdignore隔离")
	for index: int in range(asset_keys.size()):
		var path: String = String(assets[asset_keys[index]])
		var source_path: String = "res://死亡结局/成品/" + path.get_file()
		if FileAccess.file_exists(source_path):
			_expect(FileAccess.file_exists(path) and FileAccess.get_sha256(path) == FileAccess.get_sha256(source_path), "正式PNG原样复制、源文件保留 " + asset_keys[index])
		if ResourceLoader.exists(path):
			var texture: Texture2D = load(path) as Texture2D
			_expect(texture != null and texture.get_size() == sizes[index], "正式资源已导入且尺寸正确 " + asset_keys[index])
			if index >= 2 and texture != null:
				var image: Image = texture.get_image()
				if image != null and image.is_compressed():
					image.decompress()
				_expect(image != null and image.detect_alpha() != Image.ALPHA_NONE, "纸张/印记/章具保留透明通道 " + asset_keys[index])
				if image != null and index >= 3:
					var footprint: Rect2i = image.get_used_rect()
					footprints[asset_keys[index]] = footprint
					_expect(absf(float(footprint.size.x - footprint.size.y)) <= float(maxi(footprint.size.x, footprint.size.y)) * 0.06, "正俯视章底与墨迹均保持圆形接触轮廓 " + asset_keys[index])
					_expect(Vector2(footprint.get_center()).distance_to(sizes[index] * 0.5) <= 2.0, "接触轮廓中心与透明画布枢轴重合 " + asset_keys[index])
	if footprints.has("studio_seal_stamp") and footprints.has("stamp_press_body"):
		var ink_footprint: Vector2 = Vector2((footprints["studio_seal_stamp"] as Rect2i).size) / sizes[3] * seal_size
		var body_footprint: Vector2 = Vector2((footprints["stamp_press_body"] as Rect2i).size) / sizes[4] * press_size * impact_scale
		_expect(body_footprint.x >= ink_footprint.x and body_footprint.y >= ink_footprint.y, "触纸章底能完整覆盖实际印迹，避免未接触区域凭空出墨")
	var shader_source: String = FileAccess.get_file_as_string("res://shaders/clue_blood_stage.gdshader")
	_expect(shader_source.contains("uniform float blood_intensity : hint_range(0.0, 1.0) = 1.0;"), "blood_intensity默认1.0保持旧线索卡效果")
	_expect(not FileAccess.get_file_as_string("res://shaders/eyelid_vignette.gdshader").contains("hint_screen_texture"), "眼睑Shader纯UV且不依赖屏幕采样")
	ui_mgr.call("close_all")
	save_mgr.call("restart_loop", "death_animation_smoke")
	var packed: PackedScene = load("res://scenes/main/Main.tscn") as PackedScene
	main_scene = packed.instantiate()
	root.add_child(main_scene)
	current_scene = main_scene
	await process_frame
	var death_signals: Array[String] = []
	var demo_signals: Array[String] = []
	var local_signals: Array[String] = []
	var on_death: Callable = func(id: String) -> void: death_signals.append(id)
	var on_demo: Callable = func(id: String) -> void: demo_signals.append(id)
	var on_local: Callable = func(id: String) -> void: local_signals.append(id)
	ui_mgr.connect("death_seal_stamped", on_death)
	ui_mgr.connect("demo_death_seal_stamped", on_demo)
	var overlay: Control = ui_mgr.call("show_death_ending", {"variant": "DEMO_DEATH_6_TASKS", "completed_c_tasks": 6}) as Control
	_expect(overlay != null and overlay.name == "LoopEndOverlay" and bool(overlay.call("is_mandatory")), "死亡入口保留LoopEndOverlay根节点及强制模态契约")
	if overlay == null:
		return
	overlay.set_process(false)
	overlay.connect("seal_stamped", on_local)
	var phase_names: Array[String] = [String(overlay.get("phase_name"))]
	var on_phase: Callable = func(_index: int, name: String) -> void: phase_names.append(name)
	overlay.connect("death_phase_changed", on_phase)
	for index: int in range(asset_keys.size()):
		_expect(bool(overlay.get(formal_flags[index])) == ResourceLoader.exists(String(assets[asset_keys[index]])), "每张资源分别检测与双态分流 " + asset_keys[index])
	var milk: Control = _death_node(overlay, "Shot1MilkContainer")
	var base: Control = _death_node(overlay, "MilkBedsideBase")
	var ghost: Control = _death_node(overlay, "MilkGhostLayer")
	var whisper: Label = _death_node(overlay, "WhisperSubtitle") as Label
	var eyelids: ShaderMaterial = _death_node(overlay, "EyelidVignette").material as ShaderMaterial
	var desk: Control = _death_node(overlay, "Shot2DeskRoot")
	var archive: Control = _death_node(overlay, "ArchiveDeskContainer")
	var sheet: TextureRect = _death_node(overlay, "ArchiveSheet") as TextureRect
	var blood: ShaderMaterial = sheet.material as ShaderMaterial
	var header: Control = _death_node(overlay, "ArchiveHeaderLabel")
	var title: Label = _death_node(overlay, "ArchiveTitleLabel") as Label
	var body: Label = _death_node(overlay, "ArchiveBodyLabel") as Label
	var seal: Control = _death_node(overlay, "StudioSealSlot")
	var press: Control = _death_node(overlay, "StampPressBody")
	var fade: ColorRect = _death_node(overlay, "WarmBlackFade") as ColorRect
	var buttons: Control = _death_node(overlay, "SettlementButtonBar")
	var restart: Button = _death_node(overlay, "RestartDemoButton") as Button
	var back: Button = _death_node(overlay, "ReturnTitleButton") as Button
	if bool(overlay.get("uses_formal_seal_art")):
		var ink_material: ShaderMaterial = _death_node(overlay, "StudioSealStamp").material as ShaderMaterial
		_expect(ink_material != null and ink_material.shader.resource_path == "res://shaders/archive_seal_ink.gdshader", "印迹使用独立颜料提取Shader，纸纤维飞白不变成白描杂边")
		if ink_material != null:
			_expect((ink_material.get_shader_parameter("pigment_color") as Color).is_equal_approx(Color(settings["colors"]["cinnabar"])), "墨迹采用配置中的朱砂色，留白处透出真实纸面")
	_expect(base.pivot_offset == base.size * 0.5 and ghost.pivot_offset == ghost.size * 0.5, "牛奶主图和重影均绕视口中心缩放与倾斜")
	# Pre-Roll / 1A / 1B: sample the three distinct eyelid endpoints, not a monotonic fade.
	overlay.call("set_timeline_time", 0.20)
	var blur: ShaderMaterial = _death_node(overlay, "BlurDimBackdrop").material as ShaderMaterial
	_expect(int(overlay.get("death_phase")) == 0 and not milk.visible and not desk.visible and not buttons.visible, "PREROLL只显示模糊压暗世界")
	_expect(fade.color.a > 0.5 and float(blur.get_shader_parameter("blur_amount")) > 1.7 and float(blur.get_shader_parameter("dim_amount")) > 0.5, "0.20s二次缓入模糊与暖黑沉降")
	var milk_in_midpoint: float = lerpf(float(timeline["preroll_end_sec"]), float(timeline["shot1_fade_in_end_sec"]), 0.5)
	overlay.call("set_timeline_time", milk_in_midpoint)
	_expect(int(overlay.get("death_phase")) == 1 and milk.visible and not desk.visible and base.scale.x > 1.0 and base.scale.x < float(motion["milk_zoom_in"]), "1A牛奶切入与Cubic-Out微推")
	_expect(whisper.modulate.a > 0.5 and whisper.text == variants["DEMO_DEATH_6_TASKS"]["whisper_subtitle"] and whisper.get_theme_font("font").resource_path == "res://assets/fonts/SourceHanSerifSC-Medium.otf", "低语使用配置原文及思源宋体")
	_expect(is_zero_approx(ghost.modulate.a) and is_equal_approx(float(eyelids.get_shader_parameter("openness")), 1.0), "1A尚无重影、眼睑全开")
	await _capture("11_death_shot1_milk")
	overlay.call("set_timeline_time", float(timeline["blink1_close_sec"]))
	var first_blink: float = float(eyelids.get_shader_parameter("openness"))
	_expect(int(overlay.get("death_phase")) == 2 and ghost.modulate.a > 0.1 and ghost.position.length() > 1.0 and is_equal_approx(first_blink, float(motion["blink_half_openness"])), "1B正弦重影与第一次沉重半阖")
	_expect(absf(base.rotation_degrees) > 0.1 and absf(base.rotation_degrees) <= float(motion["drowsy_tilt_deg"]) and is_equal_approx(base.rotation_degrees, ghost.rotation_degrees), "主图和重影同步轻微眩晕摆动，倾角受配置上限约束")
	overlay.call("set_timeline_time", float(timeline["blink1_reopen_sec"]))
	var reopened: float = float(eyelids.get_shader_parameter("openness"))
	_expect(reopened > first_blink and is_equal_approx(reopened, float(motion["blink_reopen_openness"])), "挣扎微睁回弹，眨眼曲线非单调")
	var reopened_alpha: float = whisper.modulate.a
	_expect(is_equal_approx(reopened_alpha, float(motion["whisper_alpha"])), "第二次合眼前低语保持完整透明度")
	var previous_alpha: float = reopened_alpha
	for fraction: float in [0.25, 0.5, 0.75]:
		overlay.call("set_timeline_time", lerpf(float(timeline["blink1_reopen_sec"]), float(timeline["blink2_shut_sec"]), fraction))
		_expect(whisper.modulate.a > 0.0 and whisper.modulate.a < previous_alpha and is_equal_approx(whisper.modulate.a, reopened_alpha * (1.0 - fraction)), "合眼进度%.2f低语连续线性淡出" % fraction)
		_expect(absf(base.rotation_degrees) <= float(motion["drowsy_tilt_deg"]) * (1.0 - fraction) + 0.00001 and is_equal_approx(base.rotation_degrees, ghost.rotation_degrees), "合眼进度%.2f主图与重影倾角包络逐渐衰减" % fraction)
		previous_alpha = whisper.modulate.a
	overlay.call("set_timeline_time", float(timeline["blink2_shut_sec"]) - 1.0 / float(fps))
	_expect(whisper.modulate.a > 0.0 and whisper.modulate.a < reopened_alpha * 0.05, "闭死前一帧低语已接近透明，避免终点硬切")
	overlay.call("set_timeline_time", float(timeline["blink2_shut_sec"]))
	_expect(is_zero_approx(float(eyelids.get_shader_parameter("openness"))) and is_zero_approx(whisper.modulate.a), "第二次失力闭死时低语平滑归零")
	_expect(is_zero_approx(base.rotation_degrees) and is_zero_approx(ghost.rotation_degrees), "闭死时主图与重影倾角完全归零")
	overlay.call("set_timeline_time", lerpf(float(timeline["blink2_shut_sec"]), float(timeline["shot1_end_sec"]), 0.5))
	_expect(is_zero_approx(float(eyelids.get_shader_parameter("openness"))) and is_equal_approx(fade.color.a, 1.0) and is_zero_approx(whisper.modulate.a) and is_zero_approx(base.rotation_degrees) and is_zero_approx(ghost.rotation_degrees), "闭死后保持0.65s纯暖黑，低语及双层倾角持续归零")
	# 2A / 2B: paper must really fade in with its blood material and leave the seal area clear.
	overlay.call("set_timeline_time", float(timeline["shot1_end_sec"]))
	_expect(int(overlay.get("death_phase")) == 3 and desk.visible and not milk.visible and sheet.position == Vector2(400, 148) and is_zero_approx(sheet.modulate.a), "2A暖黑极点切木桌，纸张从y148开始落桌")
	overlay.call("set_timeline_time", float(timeline["shot1_end_sec"]) + float(motion["sheet_drop_sec"]) * 0.4)
	_expect(sheet.position.y > 130.0 and sheet.position.y < 148.0 and sheet.scale.x > 1.0 and sheet.modulate.a > 0.0 and sheet.modulate.a < 1.0, "毛边纸擦桌落定过程中位置、缩放、透明度联动")
	_expect(is_equal_approx(float(blood.get_shader_parameter("paper_opacity")), sheet.modulate.a), "纸张自定义Shader同步实际淡入透明度")
	overlay.call("set_timeline_time", float(timeline["shot1_end_sec"]) + float(motion["sheet_drop_sec"]))
	_expect(sheet.position == Vector2(400, 130) and sheet.scale == Vector2.ONE and is_equal_approx(sheet.modulate.a, 1.0) and is_zero_approx(body.modulate.a), "0.26s内纸张落定，文字尚未显影")
	_expect(int(blood.get_shader_parameter("blood_stage")) == 1 and is_zero_approx(float(blood.get_shader_parameter("blood_intensity"))), "落桌时干血stage1、强度0")
	overlay.call("set_timeline_time", lerpf(float(timeline["shot2_drop_end_sec"]), float(timeline["shot2_header_end_sec"]), 0.5))
	_expect(int(overlay.get("death_phase")) == 4 and header.modulate.a > 0.4 and is_zero_approx(body.modulate.a), "2B第一拍眉题及标题显影，正文等待第二拍")
	overlay.call("set_timeline_time", lerpf(float(timeline["shot2_body_start_sec"]), float(timeline["shot2_text_end_sec"]), 0.5))
	_expect(is_equal_approx(header.modulate.a, 1.0) and body.modulate.a > 0.4 and body.modulate.a < 1.0 and is_equal_approx(float(blood.get_shader_parameter("blood_intensity")), stain_max * 0.5), "第二拍正文显影、0.70s褐色污渍达到配置上限一半")
	overlay.call("set_timeline_time", float(timeline["shot2_blood_end_sec"]))
	_expect(is_equal_approx(float(blood.get_shader_parameter("blood_intensity")), stain_max) and is_equal_approx(body.modulate.a, 1.0), "旧褐污渍渐渗达到克制配置上限，笔录完整定格")
	_expect((blood.get_shader_parameter("stain_color") as Color).is_equal_approx(Color(settings["colors"]["archive_stain"])), "死亡档案独立采用旧褐色，不影响线索卡原有干血Shader")
	_expect(body.size.x <= 540.0 and body.position.x + body.size.x + sheet.position.x < 1035.0 and body.position.y + body.size.y + sheet.position.y < 890.0, "正文严格避开右下盖章区及档案边缘")
	_expect(body.get_line_count() <= body.get_visible_line_count() and body.text.contains("6 / 6") and body.text.contains("50.00"), "Demo档案六任务/50元统计及结语完整可读")
	var still_position: Vector2 = sheet.position
	var still_text: Color = body.modulate
	overlay.call("set_timeline_time", lerpf(float(timeline["shot2_blood_end_sec"]), float(timeline["shot2_silence_end_sec"]), 0.9))
	_expect(sheet.position == still_position and body.modulate == still_text and not press.visible and not seal.visible, "蓄力拍保持纸张与笔录静止，章具尚未出现")
	# 3A / 3B: a physical body approaches first; the ink appears at the exact impact instant.
	overlay.call("set_timeline_time", lerpf(float(timeline["shot2_silence_end_sec"]), float(timeline["stamp_impact_sec"]), 0.5))
	_expect(int(overlay.get("death_phase")) == 5 and press.visible and press.scale.x > 1.0 and press.scale.x < float(layout["stamp_start_scale"]) and not seal.visible and death_signals.is_empty() and demo_signals.is_empty(), "3A Quint-In悬压迫近，尺度变化克制且尚未咬墨或发信号")
	var approach_center: Vector2 = press.position + press.size * 0.5
	var approach_scale: float = press.scale.x
	overlay.call("set_timeline_time", lerpf(float(timeline["shot2_silence_end_sec"]), float(timeline["stamp_impact_sec"]), 0.9))
	_expect((press.position + press.size * 0.5).distance_to(seal_center) < approach_center.distance_to(seal_center) and press.scale.x < approach_scale, "章具末段迅速加速逼近目标")
	overlay.call("set_timeline_time", float(timeline["stamp_impact_sec"]))
	_expect(int(overlay.get("death_phase")) == 6 and seal.visible and seal.position == seal_center - seal_size * 0.5 and seal.size == seal_size and seal.position + seal.size * 0.5 == seal_center, "触纸瞬间咬墨，真实比例圆印精确对准纸面落点")
	_expect(seal.pivot_offset == seal_size * 0.5 and is_equal_approx(seal.rotation_degrees, -7.2) and press.scale.is_equal_approx(impact_scale) and press.position + press.pivot_offset == seal_center, "章底接触枢轴与墨迹中心重合，保持-7.2度手工倾角")
	_expect(local_signals == ["DEMO_DEATH_6_TASKS"] and death_signals == local_signals and demo_signals == local_signals, "触纸本地信号及两个UIManager信号各精确一次")
	var expected_shake: Array[Vector2] = [Vector2(7, -6), Vector2(-8, 5), Vector2(5, -4), Vector2(-3, 2), Vector2.ZERO]
	for frame: int in range(5):
		overlay.call("set_timeline_time", float(timeline["stamp_impact_sec"]) + float(frame) / float(fps) + 0.001)
		_expect(archive.position == expected_shake[frame], "硬切衰减震屏第%d帧%s" % [frame + 1, expected_shake[frame]])
	overlay.call("set_timeline_time", float(timeline["stamp_impact_sec"]) + 0.01)
	_expect(is_zero_approx((_death_node(overlay, "ImpactCrimsonFlash") as ColorRect).color.a) and not _death_node(overlay, "StampDustPulse").visible, "真实纸面盖章不产生全屏红闪或飞溅扬尘")
	await _capture("12_death_shot3_impact")
	# 3C / 3D: three sticky frames, a lift to the upper right, then unobscured controls.
	for frame: int in range(3):
		overlay.call("set_timeline_time", float(timeline["stamp_hold_end_sec"]) + float(frame) / float(fps))
		_expect(int(overlay.get("death_phase")) == 7 and archive.position == Vector2.ZERO and press.position + press.size * 0.5 == seal_center and press.scale.is_equal_approx(impact_scale), "拔章前粘滞第%d帧固定压实，震屏已归零" % (frame + 1))
	overlay.call("set_timeline_time", lerpf(float(timeline["stamp_stick_end_sec"]), float(timeline["stamp_lift_end_sec"]), 0.5))
	_expect(press.visible and press.position.x + press.size.x * 0.5 > seal_center.x and press.position.y + press.size.y * 0.5 < seal_center.y and is_equal_approx(press.modulate.a, 1.0) and seal.visible, "3C实体章具保持不透明向右上抬离画面，纸面墨迹常驻")
	overlay.call("set_timeline_time", lerpf(float(timeline["stamp_lift_end_sec"]), float(timeline["buttons_fade_start_sec"]), 0.5))
	_expect(not press.visible and not _death_node(overlay, "StampDropShadow").visible and seal.visible and seal.modulate.is_equal_approx(Color.WHITE) and not buttons.visible, "拔章完成后0.43s朱砂留白")
	overlay.call("set_timeline_time", float(timeline["buttons_fade_start_sec"]))
	_expect(int(overlay.get("death_phase")) == 8 and buttons.visible and is_zero_approx(buttons.modulate.a) and restart.disabled and back.disabled, "3D双铭牌开始浮现，初始不接收点击")
	overlay.call("set_timeline_time", float(timeline["buttons_fade_start_sec"]) + float(motion["button_fade_sec"]) * 0.3)
	_expect(buttons.modulate.a > 0.0 and buttons.modulate.a < 1.0 and buttons.position.y > 922.0 and not restart.disabled and not back.disabled, "Sine-Out浮现及四分之一进度交互门槛")
	overlay.call("set_timeline_time", total_duration)
	_expect(is_equal_approx(buttons.modulate.a, 1.0) and buttons.position + restart.position == Vector2(620, 922) and restart.size == Vector2(320, 86) and buttons.position + back.position == Vector2(980, 922) and back.size == Vector2(320, 86), "7.05s按钮精确Rect2(620/980,922,320,86)")
	_expect(buttons.position.y > sheet.position.y + sheet.size.y and not restart.disabled and not back.disabled and restart.text == "翻回七月一日" and back.text == "返回标题", "双按钮位于纸张下方零遮挡且文案精确")
	_expect(restart.focus_mode == Control.FOCUS_ALL and restart.has_focus() and restart.focus_neighbor_right == restart.get_path_to(back) and back.focus_neighbor_left == back.get_path_to(restart), "按钮淡入结束后键盘焦点与左右邻居就绪")
	_expect(not _death_node(overlay, "SkipHintLabel").visible and bool(ui_mgr.call("has_modal")), "最终隐藏跳过提示，结算仍为强制模态")
	var expected_phases: Array[String] = ["PREROLL", "SHOT1_MILK_IN", "SHOT1_DROWSY", "SHOT2_SHEET_DROP", "SHOT2_ARCHIVE", "SHOT3_STAMP_DOWN", "SHOT3_IMPACT", "SHOT3_LIFT_HOLD", "SHOT3_SETTLEMENT"]
	_expect(phase_names == expected_phases, "九阶段顺序与death_phase_changed信号完整一致")
	await _capture("13_death_sealed_final")
	var closing_midpoint: float = lerpf(float(timeline["blink1_reopen_sec"]), float(timeline["blink2_shut_sec"]), 0.5)
	overlay.call("set_timeline_time", closing_midpoint)
	var closing_sample: Dictionary = _death_snapshot(overlay)
	overlay.call("set_timeline_time", total_duration)
	_expect(is_zero_approx(base.rotation_degrees) and is_zero_approx(ghost.rotation_degrees) and is_zero_approx(whisper.modulate.a), "盖章态隐藏牛奶图层的倾角与低语也完全复位")
	overlay.call("set_timeline_time", closing_midpoint)
	_expect(_death_snapshot(overlay) == closing_sample, "从盖章态倒拖至合眼中点，倾角与低语等全部状态完全还原")
	overlay.call("set_timeline_time", milk_in_midpoint)
	_expect(is_zero_approx(base.rotation_degrees) and is_zero_approx(ghost.rotation_degrees), "从眩晕倒拖至牛奶入场时双层倾角统一复位")
	overlay.call("set_timeline_time", closing_midpoint)
	_expect(_death_snapshot(overlay) == closing_sample, "从入场再正放至合眼中点与倒拖结果完全一致")
	# Scrub every 60fps sample both ways. Hidden layers are included, so prior times cannot leak state.
	var forward_samples: Array[Dictionary] = []
	for frame: int in range(frame_count + 1):
		overlay.call("set_timeline_time", float(frame) / float(fps))
		forward_samples.append(_death_snapshot(overlay))
	for frame: int in range(frame_count, -1, -1):
		overlay.call("set_timeline_time", float(frame) / float(fps))
		_expect(_death_snapshot(overlay) == forward_samples[frame], "正放/倒拖确定性F%03d" % frame)
	_expect(death_signals.size() == 1 and demo_signals.size() == 1 and local_signals.size() == 1, "重复跨过触纸和倒拖不会重复发出盖章信号")
	for unused: int in range(2):
		overlay.call("skip_to_stamped")
	_expect(is_equal_approx(float(overlay.call("get_timeline_time")), total_duration) and seal.visible and death_signals.size() == 1 and demo_signals.size() == 1, "反复快进幂等定格且绝不漏章/重发信号")
	# Each missing formal PNG independently falls back; remaining imported PNGs keep their formal path.
	for missing: int in range(asset_keys.size()):
		var overrides: Dictionary = {asset_keys[missing]: "res://tests/.runtime/missing_death_" + asset_keys[missing] + ".png"}
		overlay = ui_mgr.call("show_death_ending", {"variant": "DEMO_DEATH_6_TASKS", "completed_c_tasks": 6, "asset_overrides": overrides}) as Control
		overlay.set_process(false)
		for index: int in range(asset_keys.size()):
			_expect(bool(overlay.get(formal_flags[index])) == (index != missing and ResourceLoader.exists(String(assets[asset_keys[index]]))), "逐张缺图独立回退 %s / %s" % [asset_keys[missing], asset_keys[index]])
		overlay.call("skip_to_stamped")
		_expect(_death_node(overlay, "StudioSealSlot").visible and _death_node(overlay, "StudioSealSlot").position + _death_node(overlay, "StudioSealSlot").pivot_offset == seal_center, "缺图仍完成同一盖章落位 " + asset_keys[missing])
	var all_missing: Dictionary = {}
	for key: String in assets:
		all_missing[key] = "res://tests/.runtime/missing_all_" + key + ".png"
	overlay = ui_mgr.call("show_death_ending", {"variant": "DEMO_DEATH_6_TASKS", "completed_c_tasks": 6, "asset_overrides": all_missing}) as Control
	overlay.set_process(false)
	for flag: String in formal_flags:
		_expect(not bool(overlay.get(flag)), "全缺图启用程序化资产 " + flag)
	for frame: int in range(frame_count + 1):
		overlay.call("set_timeline_time", float(frame) / float(fps))
		_expect(_death_snapshot(overlay) == forward_samples[frame], "全程序化回退保留同一时间轴几何F%03d" % frame)
	var credit: Label = _death_node(overlay, "StudioSealCredit") as Label
	var production: Label = _death_node(overlay, "StudioSealProduction") as Label
	_expect(credit.text.replace(" · ", " ") + " " + production.text.replace(" ", "") == "哇星大帅 大彤大 睦子米 制作", "回退朱砂双圈印文逐字无增减")
	# The guard applies to actual input dispatch, including a mouse click swallowed by GUI STOP.
	var shortcuts: Array[InputEvent] = []
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	shortcuts.append(click)
	for code: int in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		var key: InputEventKey = InputEventKey.new()
		key.keycode = code
		key.pressed = true
		shortcuts.append(key)
	for index: int in range(shortcuts.size()):
		var signals_before: int = death_signals.size()
		overlay = ui_mgr.call("show_death_ending", {"variant": "LOOP_SLEEP_UNSOLVED"}) as Control
		overlay.set_process(false)
		overlay.call("set_timeline_time", 0.20)
		root.push_input(shortcuts[index])
		_expect(is_equal_approx(float(overlay.call("get_timeline_time")), 0.20) and death_signals.size() == signals_before, "0.22s前输入防误触 " + str(index))
		overlay.call("set_timeline_time", 0.22)
		root.push_input(shortcuts[index])
		_expect(is_equal_approx(float(overlay.call("get_timeline_time")), total_duration) and _death_node(overlay, "StudioSealSlot").visible and not (_death_node(overlay, "RestartDemoButton") as Button).disabled, "左键/Space/Enter/Esc越过守卫后瞬时完整定格 " + str(index))
		_expect(death_signals.size() == signals_before + 1 and demo_signals.size() == death_signals.size() and death_signals.back() == "LOOP_SLEEP_UNSOLVED", "输入快进单次补发两种盖章信号 " + str(index))
		var release: InputEvent = shortcuts[index].duplicate() as InputEvent
		release.set("pressed", false)
		root.push_input(release)
	var escape: InputEventKey = InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	_expect(ui_mgr.get("overlay_stack").size() == 1 and ui_mgr.get("overlay_stack").back() == overlay, "Esc在已盖章结算态不会关闭强制模态")
	var before_variant: int = death_signals.size()
	overlay = ui_mgr.call("show_death_ending", {"variant": "LOOP_MURDERED_EXPOSED"}) as Control
	overlay.set_process(false)
	overlay.call("set_timeline_time", 0.50)
	overlay.call("skip_to_stamped")
	_expect(is_equal_approx(float(overlay.call("get_timeline_time")), total_duration) and (_death_node(overlay, "ArchiveTitleLabel") as Label).text == "暗 夜 封 存 · 破绽与灭口" and (_death_node(overlay, "WhisperSubtitle") as Label).text == variants["LOOP_MURDERED_EXPOSED"]["whisper_subtitle"], "灭口变体字幕及标题切换，0.50s快进至7.05s")
	_expect(death_signals.size() == before_variant + 1 and death_signals.back() == "LOOP_MURDERED_EXPOSED" and demo_signals.back() == "LOOP_MURDERED_EXPOSED", "灭口变体快进单次盖章及兼容信号")
	save_mgr.call("remember", "unlocked_clues", "CLUE_DED_01")
	var retained_clues: Array = save_mgr.call("get_persistent_list", "unlocked_clues")
	(_death_node(overlay, "RestartDemoButton") as Button).pressed.emit()
	_expect(not bool(ui_mgr.call("has_modal")) and time_sys.call("get_time_key") == "D1_1" and save_mgr.call("get_persistent_list", "unlocked_clues") == retained_clues, "翻回七月一日实际清空模态、重启D1_1并保留线索")
	await process_frame
	ui_mgr.call("show_settlement")
	overlay = ui_mgr.get("overlay_stack").back() as Control
	overlay.set_process(false)
	_expect(overlay.get("_variant_id") == "LOOP_SLEEP_UNSOLVED" and (_death_node(overlay, "ArchiveTitleLabel") as Label).text == "第 十 夜 · 沉睡于破晓之前" and (_death_node(overlay, "ArchiveBodyLabel") as Label).text.contains("未购买磁带播放器"), "普通失败自动推导第十夜变体并插入实际事由")
	save_mgr.call("set_flag", "murdered", true)
	ui_mgr.call("show_settlement")
	overlay = ui_mgr.get("overlay_stack").back() as Control
	overlay.set_process(false)
	_expect(overlay.get("_variant_id") == "LOOP_MURDERED_EXPOSED", "正式灭口标记自动推导灭口变体")
	overlay = ui_mgr.call("show_demo_death_sequence", true) as Control
	_expect(overlay.name == "LoopEndOverlay" and is_equal_approx(float(overlay.call("get_timeline_time")), total_duration) and (_death_node(overlay, "ArchiveTitleLabel") as Label).text == variants["DEMO_DEATH_6_TASKS"]["archive_title"], "08兼容入口skip_transition直接定格同一Demo标题")
	# A real successful loop must keep the original result card, never route through the death timeline.
	config_mgr.call("set_demo_mode_override", false)
	save_mgr.call("restart_loop", "death_victory_regression")
	for id: String in config_mgr.call("get_section", "ending_rules")["core_clues"]:
		save_mgr.call("remember", "unlocked_clues", id)
	save_mgr.call("add_money", float(config_mgr.call("get_tape_target_price")) + 5.0)
	_expect(bool(save_mgr.call("buy_tape")), "胜利回归实际购入50元播放器")
	var culprits: Array[String] = ["heyigang", "zhengxiuxiu"]
	save_mgr.call("accuse", culprits)
	_expect(bool(save_mgr.call("get_ending_result")["success"]), "胜利回归实际双凶指认与核心推论齐备")
	var signals_before_victory: int = death_signals.size()
	ui_mgr.call("show_settlement")
	overlay = ui_mgr.get("overlay_stack").back() as Control
	_expect(overlay.name == "LoopEndOverlay" and bool(overlay.call("is_mandatory")) and int(overlay.get("death_phase")) == -1 and not overlay.has_node("DeathSequenceRoot"), "胜利分支保持静态LoopEndOverlay，未误入死亡时间轴")
	_expect((overlay.get_node("VictoryTitle") as Label).text == "周目成功" and (overlay.get_node("ResultCard") as Control).get_rect() == Rect2(535, 125, 850, 810), "周目成功原有卡片与布局完全保留")
	overlay.call("set_timeline_time", total_duration)
	overlay.call("skip_to_stamped")
	_expect(death_signals.size() == signals_before_victory and demo_signals.size() == signals_before_victory, "成功结算不发死亡盖章信号")
	var victory_button: Button = null
	for node: Node in overlay.find_children("*", "Button", true, false):
		if (node as Button).text == "开启新周目":
			victory_button = node as Button
	_expect(victory_button != null, "胜利分支保留开启新周目按钮")
	if victory_button != null:
		victory_button.pressed.emit()
	_expect(not bool(ui_mgr.call("has_modal")) and time_sys.call("get_time_key") == "D1_1" and is_zero_approx(float(save_mgr.call("get_money"))), "成功结算原有重启动作回归")
	ui_mgr.disconnect("death_seal_stamped", on_death)
	ui_mgr.disconnect("demo_death_seal_stamped", on_demo)
	ui_mgr.call("close_all")
	main_scene.queue_free()
	await process_frame
	await process_frame
	config_mgr.call("clear_demo_mode_override")
	save_mgr.call("restart_loop", "smoke_death_ending_ready")
	_expect(FileAccess.get_sha256("res://data/config.json") == config_hash and save_mgr.get("storage_path") == isolated_path, "死亡专项未改磁盘配置且始终保持隔离")
	_expect(save_mgr.get("storage_path") == "res://tests/.runtime/smoke_loop.json", "全部死亡/快进/返回/胜利流程均未改写玩家存档")
	if failures.size() == failure_start:
		print("[SMOKE] 死亡九阶段 PASS: " + " -> ".join(expected_phases))
		print("[SMOKE] 死亡结局专项：%d ASSERTIONS PASSED（%d时刻倒拖/全回退、低语渐隐/眩晕倾角可逆、5帧震屏、3帧粘滞、单次信号、4种输入、3种变体、胜利回归）" % [assertion_count - assertion_start, frame_count + 1])
	else:
		print("[SMOKE] 死亡结局专项：FAILED COUNT = %d / %d" % [failures.size() - failure_start, assertion_count - assertion_start])


func _death_node(overlay: Control, node_name: String) -> Control:
	return overlay.find_child(node_name, true, false) as Control


func _death_snapshot(overlay: Control) -> Dictionary:
	var sample: Dictionary = {"phase": overlay.get("death_phase")}
	for name: String in ["BlurDimBackdrop", "Shot1MilkContainer", "MilkBedsideBase", "MilkGhostLayer", "WhisperSubtitle", "EyelidVignette", "Shot2DeskRoot", "WoodDeskBg", "ArchiveDeskContainer", "ArchiveSheet", "ArchiveTextGroup", "ArchiveHeaderLabel", "ArchiveTitleLabel", "ArchiveDivider", "ArchiveBodyLabel", "StampDropShadow", "StudioSealSlot", "StampDustPulse", "StampPressBody", "WarmBlackFade", "ImpactCrimsonFlash", "SkipHintLabel", "SettlementButtonBar", "RestartDemoButton", "ReturnTitleButton"]:
		var node: Control = _death_node(overlay, name)
		var state: Dictionary = {"position": node.position, "size": node.size, "pivot_offset": node.pivot_offset, "scale": node.scale, "rotation": node.rotation, "modulate": node.modulate, "visible": node.visible}
		if node is ColorRect:
			state["color"] = (node as ColorRect).color
		if node is Label:
			state["text"] = (node as Label).text
		if node is Button:
			state["disabled"] = (node as Button).disabled
			state["focus_mode"] = (node as Button).focus_mode
		var material: ShaderMaterial = node.material as ShaderMaterial
		if material != null:
			for parameter: String in (["openness"] if name == "EyelidVignette" else (["blood_stage", "blood_intensity", "paper_opacity", "stain_color"] if name == "ArchiveSheet" else ["blur_amount", "dim_amount"])):
				state[parameter] = material.get_shader_parameter(parameter)
		sample[name] = state
	return sample


func _test_demo_day_one_boundary() -> void:
	print("[SMOKE] Demo 特供专项：首日全部时段结束阻断进入第 2 天并直接进入死亡结局")
	var isolated_path: String = "res://tests/.runtime/smoke_loop.json"
	_expect(save_mgr.get("storage_path") == isolated_path, "首日封顶测试严格使用隔离存档")
	if save_mgr.get("storage_path") != isolated_path:
		return
	config_mgr.call("set_demo_mode_override", true)
	demo_day_guard.call("clear_lock_override")
	_expect(bool(demo_day_guard.call("is_day_one_lock_active")) and int(demo_day_guard.call("get_max_playable_day")) == 1, "Demo 模式下启用首日封顶特供规则")
	ui_mgr.call("close_all")
	ui_mgr.set("main", null)
	save_mgr.call("reset_all_save")
	var main_packed: PackedScene = load("res://scenes/main/Main.tscn") as PackedScene
	main_scene = main_packed.instantiate()
	root.add_child(main_scene)
	current_scene = main_scene
	await process_frame

	var day_changes: Array[int] = []
	var day1_deaths: Array[String] = []
	var task6_deaths: Array[String] = []
	var stamps: Array[String] = []
	var on_day: Callable = func(d: int) -> void: day_changes.append(d)
	var on_day1_death: Callable = func(id: String, _c: int) -> void: day1_deaths.append(id)
	var on_task6_death: Callable = func(id: String, _c: int) -> void: task6_deaths.append(id)
	var on_stamp: Callable = func(id: String) -> void: stamps.append(id)
	time_sys.connect("day_changed", on_day)
	demo_day_guard.connect("day_one_death_triggered", on_day1_death)
	task_mgr.connect("demo_death_triggered", on_task6_death)
	ui_mgr.connect("demo_death_seal_stamped", on_stamp)

	# 路径 A：0 个任务连续推进完 D1_1..D1_7 全部时段，D1_7 结束时拦住 D2_1 并直接进入死亡结局
	save_mgr.call("restart_loop", "demo_d1_pass_all")
	day_changes.clear()
	day1_deaths.clear()
	stamps.clear()
	await process_frame
	for expected_slot: int in range(2, 8):
		_expect(bool(task_mgr.call("pass_time")), "首日推进至 D1_%d 允许" % expected_slot)
		_expect(time_sys.call("get_time_key") == "D1_%d" % expected_slot and not bool(time_sys.get("settlement_reached")), "到达 D1_%d 未提前死亡" % expected_slot)
	_expect(day_changes.is_empty() and day1_deaths.is_empty() and not bool(ui_mgr.call("has_modal")), "抵达 D1_7 时仍可游玩最后时段")
	_expect(bool(task_mgr.call("pass_time")), "结束 D1_7 最后时段触发首日收束")
	await process_frame
	_expect(time_sys.call("get_time_key") == "D1_7" and int(time_sys.get("current_day")) == 1 and day_changes.is_empty(), "D1_7 结束严禁跨入 D2_1 且不发 day_changed(2)")
	_expect(bool(time_sys.get("settlement_reached")) and bool(save_mgr.call("get_flag", "demo_death_settled", false)), "首日结束锁定结算与死亡标记")
	_expect(day1_deaths == ["DEMO_DEATH_DAY1_END"] and task6_deaths.is_empty(), "首日耗尽触发一次 DEMO_DEATH_DAY1_END")
	_expect(not bool(task_mgr.call("pass_time")) and time_sys.call("get_time_key") == "D1_7", "死亡锁定后无法继续推进时段")
	var overlay: Control = ui_mgr.get("overlay_stack").back() as Control
	_expect(overlay != null and overlay.name == "LoopEndOverlay", "首日结束直接打开三镜头死亡结局覆层")
	overlay.call("skip_to_stamped")
	_expect((_death_node(overlay, "ArchiveBodyLabel") as Label).text.contains("0 / 6") and _death_node(overlay, "StudioSealSlot").visible, "0 任务首日死亡档案准确显示 0 / 6 并盖上制作组印章")
	_expect(stamps == ["DEMO_DEATH_DAY1_END"], "盖章信号携带首日死亡 ID 且仅触发一次")

	# 路径 B：完成 3 个 C 类任务后推进到 D1_7，通过床铺「睡觉」结束第一天，不弹「新的一天开始了」并直接进死亡结局
	save_mgr.call("restart_loop", "demo_d1_sleep_end")
	day_changes.clear()
	day1_deaths.clear()
	stamps.clear()
	await process_frame
	for task_id: String in ["C-01", "C-11", "C-04"]:
		await _demo_complete_via_dialogue(task_id)
	_expect(time_sys.call("get_time_key") == "D1_4" and int(task_mgr.get("demo_completed_c_tasks_count")) == 3, "完成3项零工到达 D1_4")
	for _step: int in range(3):
		task_mgr.call("pass_time")
	_expect(time_sys.call("get_time_key") == "D1_7" and not bool(time_sys.get("settlement_reached")), "推进至 D1_7 准备睡觉")
	ui_mgr.call("handle_world_action", {"kind": "sleep"})
	await process_frame
	_expect(ui_mgr.get("overlay_stack").back().name == "DialogueOverlay", "D1_7 打开睡前甜牛奶对白")
	(ui_mgr.get("overlay_stack").back() as Control).call("confirm")
	await process_frame
	_expect(time_sys.call("get_time_key") == "D1_7" and day_changes.is_empty() and day1_deaths == ["DEMO_DEATH_DAY1_END"], "D1_7 睡觉不进入第 2 天，直接进入死亡结局")
	_expect(ui_mgr.get("notice_banner") == null, "首日睡觉进死亡结局时不残留『新的一天开始了』横幅")
	overlay = ui_mgr.get("overlay_stack").back() as Control
	overlay.call("skip_to_stamped")
	_expect((_death_node(overlay, "ArchiveBodyLabel") as Label).text.contains("3 / 6") and _death_node(overlay, "StudioSealSlot").visible, "睡觉死亡档案准确显示 3 / 6 零工进度与印章")
	var clues_after_3: Array = save_mgr.call("get_persistent_list", "unlocked_clues")
	_expect(clues_after_3.size() == 3, "本轮 3 条线索已记录")
	(_death_node(overlay, "RestartDemoButton") as Button).pressed.emit()
	await process_frame
	_expect(time_sys.call("get_time_key") == "D1_1" and not bool(time_sys.get("settlement_reached")) and save_mgr.call("get_persistent_list", "unlocked_clues") == clues_after_3, "翻回七月一日重置回 D1_1 且保留已得线索")

	# 路径 C1 & C2：在 D1_7 完成第 3 个任务（<6）与恰好在 D1_7 完成第 6 个任务（==6，防双信号与防跳 D2_1）
	save_mgr.call("restart_loop", "demo_d1_slot7_task_under6")
	day_changes.clear()
	day1_deaths.clear()
	task6_deaths.clear()
	await process_frame
	for _step: int in range(6):
		task_mgr.call("pass_time")
	_expect(time_sys.call("get_time_key") == "D1_7", "先跳过前6格到达 D1_7")
	await _demo_complete_via_dialogue("C-01")
	await process_frame
	_expect(time_sys.call("get_time_key") == "D1_7" and day_changes.is_empty() and day1_deaths == ["DEMO_DEATH_DAY1_END"] and task6_deaths.is_empty(), "D1_7 完成未满6个任务同样阻断跨天并单次进入死亡结局")
	overlay = ui_mgr.get("overlay_stack").back() as Control
	overlay.call("skip_to_stamped")
	_expect((_death_node(overlay, "ArchiveBodyLabel") as Label).text.contains("1 / 6") and is_equal_approx(float(save_mgr.call("get_money")), 2.5), "D1_7 任务先发完 2.50 元奖励再进 1 / 6 死亡结算")

	save_mgr.call("restart_loop", "demo_d1_slot7_task6")
	day_changes.clear()
	day1_deaths.clear()
	task6_deaths.clear()
	await process_frame
	task_mgr.call("pass_time") # D1_1 -> D1_2
	for task_id: String in ["C-01", "C-11", "C-04", "C-08", "C-06"]:
		await _demo_complete_via_dialogue(task_id)
	_expect(time_sys.call("get_time_key") == "D1_7" and int(task_mgr.get("demo_completed_c_tasks_count")) == 5, "跳过1格+5任务恰好在 D1_7 处于 5 / 6")
	await _demo_complete_via_dialogue("C-05")
	await process_frame
	_expect(time_sys.call("get_time_key") == "D1_7" and day_changes.is_empty(), "D1_7 完成第 6 个任务也不会跳到 D2_1")
	_expect(task6_deaths == ["DEMO_DEATH_6_TASKS"] and day1_deaths.is_empty(), "D1_7 满 6 任务与首日耗尽重合时严格去重，仅触发一次死亡")

	# 路径 D：关闭 Demo 特供开关后，D1_7 立即恢复正常跨入 D2_1
	ui_mgr.call("close_all")
	config_mgr.call("set_demo_mode_override", false)
	save_mgr.call("restart_loop", "demo_d1_teardown")
	_expect(not bool(demo_day_guard.call("is_day_one_lock_active")), "关闭 Demo 模式自动停用首日封顶特供")
	_go(2, 1)
	_expect(time_sys.call("get_time_key") == "D2_1" and not bool(time_sys.get("settlement_reached")), "取缔特供后正常进入第 2 天 D2_1")

	time_sys.disconnect("day_changed", on_day)
	demo_day_guard.disconnect("day_one_death_triggered", on_day1_death)
	task_mgr.disconnect("demo_death_triggered", on_task6_death)
	ui_mgr.disconnect("demo_death_seal_stamped", on_stamp)
	ui_mgr.call("close_all")
	main_scene.queue_free()
	await process_frame
	await process_frame
	config_mgr.call("clear_demo_mode_override")
	demo_day_guard.call("clear_lock_override")
	save_mgr.call("restart_loop", "smoke_day_one_guard_ready")
	_expect(save_mgr.get("storage_path") == "res://tests/.runtime/smoke_loop.json", "首日封顶测试全程未触碰玩家存档")
	print("[SMOKE] Demo 首日封顶专项 PASS：D1_7 跳过/睡觉/未满6任务/满6任务重合去重/取缔跨入 D2_1 全部通过")



# ---------------------------------------------------------------------------
# 开场动画专项（CodexPlan/23 · 五幕15镜 · 6正式图 + 11热插拔回退）
# ---------------------------------------------------------------------------


func _opening_overlay() -> Control:
	for page: Variant in ui_mgr.get("overlay_stack"):
		if page is Control and is_instance_valid(page) and (page as Control).name == "OpeningCutsceneOverlay":
			return page as Control
	return null


func _opening_node(overlay: Control, node_name: String) -> Node:
	return overlay.find_child(node_name, true, false)


func _opening_start_run(demo_dialogues_on: bool) -> Control:
	ui_mgr.call("close_all")
	ui_mgr.set("main", null)
	config_mgr.call("set_demo_mode_override", demo_dialogues_on)
	save_mgr.call("reset_all_save")
	save_mgr.call("set_flag", "pending_opening_cutscene", true)
	save_mgr.call("set_flag", "current_scene", "S2")
	var packed: PackedScene = load("res://scenes/main/Main.tscn") as PackedScene
	main_scene = packed.instantiate()
	root.add_child(main_scene)
	current_scene = main_scene
	var overlay: Control = _opening_overlay()
	if overlay != null:
		# 由测试独占驱动确定性时间轴，避免实时 _process 推进。
		overlay.set_process(false)
	return overlay


func _opening_end_run() -> void:
	ui_mgr.call("close_all")
	if main_scene != null and is_instance_valid(main_scene):
		main_scene.queue_free()
	await process_frame
	await process_frame
	ui_mgr.set("main", null)


func _opening_camera_in_bounds(camera: Camera2D) -> bool:
	var half: Vector2 = Vector2(960.0, 540.0) / camera.zoom
	return camera.position.x - half.x >= -0.5 and camera.position.x + half.x <= 3024.5 and camera.position.y - half.y >= -0.5 and camera.position.y + half.y <= 1296.5


func _opening_visual_state(overlay: Control) -> Dictionary:
	var state: Dictionary = {"shot": String(overlay.call("get_current_shot_id")), "phase": String(overlay.call("get_phase_name"))}
	for node_name: String in ["WarmBlackBase", "PovWindowGroup", "PovWindowBg", "PovWindowIronbarsFg", "WindowShrikeSprite", "HumNotesLayer", "WarmSepiaWash", "FlashbackGroup", "FbShopWindowAttract", "FbCassettePricetag", "FbEmptyPocketSigh", "MemoryVignetteFrame", "PovDeskGroup", "PovUnwashedMilkCupProp", "PovHandReachSprite", "WakeEyelidOverlay", "WakeBlurOverlay", "OpeningSubtitleLabel", "MainQuestBannerRoot"]:
		var node: CanvasItem = _opening_node(overlay, node_name) as CanvasItem
		if node == null:
			state[node_name] = null
			continue
		var entry: Dictionary = {"visible": node.visible, "modulate": node.modulate}
		if node is Control:
			entry["position"] = (node as Control).position
			entry["scale"] = (node as Control).scale
		if node is Node2D:
			entry["position"] = (node as Node2D).position
		if node is AnimatedSprite2D:
			entry["animation"] = String((node as AnimatedSprite2D).animation)
			entry["frame"] = (node as AnimatedSprite2D).frame
			entry["flip_h"] = (node as AnimatedSprite2D).flip_h
		if node is Label:
			entry["text"] = (node as Label).text
		if node is ColorRect:
			entry["color"] = (node as ColorRect).color
		if node is TextureRect and (node as TextureRect).texture is AtlasTexture:
			entry["region"] = ((node as TextureRect).texture as AtlasTexture).region
		state[node_name] = entry
	var world: Node2D = main_scene.get("current_world") as Node2D
	var player: Node2D = world.get("player") as Node2D
	var camera: Camera2D = world.get("camera") as Camera2D
	state["player_position"] = player.position
	state["player_carrying"] = bool(player.get("is_carrying_opening_cup"))
	state["camera_position"] = camera.position
	state["camera_zoom"] = camera.zoom
	var father: Node2D = _character_find_anchor(world, "heyigang")
	if father != null and bool(father.get("uses_action_sheet")):
		state["father_action"] = _heyigang_act5_state(father)
	return state


func _opening_final_snapshot() -> Dictionary:
	var world: Node2D = main_scene.get("current_world") as Node2D
	var player: Node2D = world.get("player") as Node2D
	var camera: Camera2D = world.get("camera") as Camera2D
	var father: Node2D = _character_find_anchor(world, "heyigang")
	var mother: Node2D = _character_find_anchor(world, "zhengxiuxiu")
	var hud: Control = main_scene.get_node("UILayer/MainHUD") as Control
	var cup_prop: Sprite2D = player.get_node_or_null("CarriedMilkCupProp") as Sprite2D
	return {
		"scene_id": String(world.get("scene_id")),
		"player": player.position.round(),
		"carrying": bool(player.get("is_carrying_opening_cup")),
		"cup_prop_visible": cup_prop != null and cup_prop.visible,
		"father": father.position.round() if father != null else Vector2(-1.0, -1.0),
		"mother": mother.position.round() if mother != null else Vector2(-1.0, -1.0),
		"camera_position": camera.position.round(),
		"camera_zoom": snappedf(camera.zoom.x, 0.0001),
		"closeup": bool(world.get("closeup_active")),
		"played": bool(save_mgr.call("get_flag", "opening_cutscene_played", false)),
		"pending": bool(save_mgr.call("get_flag", "pending_opening_cutscene", true)),
		"current_scene": String(save_mgr.call("get_flag", "current_scene", "")),
		"met_father": bool(npc_mgr.call("is_npc_met", "heyigang")),
		"met_mother": bool(npc_mgr.call("is_npc_met", "zhengxiuxiu")),
		"time_key": String(time_sys.call("get_time_key")),
		"free_slots": int(time_sys.call("get_remaining_free_slots")),
		"money": snappedf(float(save_mgr.call("get_money")), 0.01),
		"modal": bool(ui_mgr.call("has_modal")),
		"overlay_alive": _opening_overlay() != null,
		"hud_alpha": snappedf(hud.modulate.a, 0.001),
		"hud_visible": hud.visible,
	}


func _opening_textures_resolved(node: Node) -> bool:
	for child: Node in node.find_children("*", "TextureRect", true, false):
		if (child as TextureRect).texture == null:
			return false
	return true


func _opening_has_label(node: Node, text: String) -> bool:
	for child: Node in node.find_children("*", "Label", true, false):
		if (child as Label).text == text:
			return true
	return false


func _opening_has_texture(node: Node, fragment: String) -> bool:
	for child: Node in node.find_children("*", "TextureRect", true, false):
		var texture: Texture2D = (child as TextureRect).texture
		if texture != null and texture.resource_path.contains(fragment):
			return true
	return false


func _opening_play_dialogue(overlay: Control, turns: Array, expect_full_text: bool) -> Array[String]:
	# Click through every opening dialogue page, checking speaker/portrait/camera per turn.
	var shown: Array[String] = []
	var fixed_text: String = String(config_mgr.get("config_data").get("dialogue_hard_constraint", {}).get("fixed_body_text", "无"))
	var world: Node2D = main_scene.get("current_world") as Node2D
	var player: Node2D = world.get("player") as Node2D
	var camera: Camera2D = world.get("camera") as Camera2D
	var last_turn: int = -1
	var guard: int = 0
	while guard < 32 and _opening_overlay() == overlay and int(overlay.call("get_dialogue_turn_index")) >= 0:
		guard += 1
		var top: Control = ui_mgr.get("overlay_stack").back() as Control
		if top == null or top.name != "DialogueOverlay":
			_expect(false, "开场对白轮次 %d 未推入 DialogueOverlay" % int(overlay.call("get_dialogue_turn_index")))
			break
		var turn: int = int(overlay.call("get_dialogue_turn_index"))
		var body: String = (top.get("body_label") as Label).text
		if turn != last_turn:
			last_turn = turn
			var turn_data: Dictionary = turns[turn] if turn < turns.size() else {}
			var speaker_id: String = String(turn_data.get("speaker_id", ""))
			_expect((top.get("speaker_label") as Label).text == String(turn_data.get("speaker_name", "")), "开场第%d轮发言人名牌 %s" % [turn, String(turn_data.get("speaker_name", ""))])
			var preferred: String = String(turn_data.get("portrait", ""))
			var portrait_rect: TextureRect = top.get("portrait") as TextureRect
			_expect(ResourceLoader.exists(preferred) and portrait_rect.texture != null and portrait_rect.texture.resource_path == preferred, "开场第%d轮正式绑定情绪差分立绘 %s" % [turn, preferred])
			_expect(is_equal_approx(camera.position.x, float(turn_data.get("camera_x", 1800.0))) and _opening_camera_in_bounds(camera), "开场第%d轮相机X=%.0f且零黑边" % [turn, float(turn_data.get("camera_x", 1800.0))])
			var sprite: AnimatedSprite2D = player.get("sprite") as AnimatedSprite2D
			_expect(sprite.flip_h == (speaker_id == "heyigang"), "开场第%d轮智勇朝向发言人（何一刚在左）" % turn)
			_expect(overlay.visible and ui_mgr.call("has_modal"), "开场对白期间底层开场覆层保持可见与强制模态")
		if not expect_full_text:
			_expect(body == fixed_text, "关闭临时对白时开场第%d轮正文严格回退原型约束「%s」" % [turn, fixed_text])
		shown.append(body)
		overlay.call("advance_opening_dialogue")
	return shown


func _capture_heyigang_frame(filename: String, records: Array[Dictionary]) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var folder: String = "res://tests/.runtime/heyigang_shots/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var image: Image = root.get_texture().get_image()
	_expect(image != null and image.save_png(folder + filename + ".png") == OK, "保存何一刚有头关键帧 " + filename)
	var world: Node2D = main_scene.get("current_world") as Node2D
	var father: Node2D = _character_find_anchor(world, "heyigang")
	var state: Dictionary = _heyigang_act5_state(father)
	state["shot"] = filename
	state["time_key"] = time_sys.call("get_time_key")
	state["cutscene_locked"] = father.get("_cutscene_anim_active")
	state["dimensions"] = image.get_size()
	records.append(state)
	print("[HEYIGANG SHOT] ", filename, " ", state)


const SUSPICION_CHASE_SHOT_DIR := "res://tests/.runtime/suspicion_chase_shots/"


func _capture_suspicion_chase_shots() -> void:
	_expect(DisplayServer.get_name() != "headless", "追击过场关键帧截图必须使用真实有头渲染")
	if DisplayServer.get_name() == "headless":
		return
	_expect(save_mgr.storage_path == "res://tests/.runtime/smoke_loop.json", "追击过场截图严格使用测试隔离存档")
	settings_mgr.set("apply_display_hw", false)
	if demo_day_guard != null:
		demo_day_guard.call("set_lock_override", false)
	_expect(FileAccess.file_exists("res://怀疑追击过场/.gdignore") and FileAccess.get_file_as_bytes("res://怀疑追击过场/.gdignore").is_empty(), "追击素材源包0字节gdignore隔离")
	var global_dir: String = ProjectSettings.globalize_path(SUSPICION_CHASE_SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(global_dir)
	var clean_dir: DirAccess = DirAccess.open(SUSPICION_CHASE_SHOT_DIR)
	if clean_dir != null:
		clean_dir.list_dir_begin()
		var existing_file: String = clean_dir.get_next()
		while not existing_file.is_empty():
			if existing_file.ends_with(".png"):
				clean_dir.remove(existing_file)
			existing_file = clean_dir.get_next()
		clean_dir.list_dir_end()

	_opening_start_run(false)
	# 阶段 0：经 GM 怀疑值满路径跳至 S2 夜间（智勇家·里屋），验证 1.85s 满值手账警告层 + MainHUD + 相机压迫推镜
	ui_mgr.call("gm_jump_to_scene", "S2", "S2", 1, 6, "suspicion_chase")
	await process_frame
	await process_frame
	var warning_overlay: Control = ui_mgr.overlay_stack.back() as Control
	_expect(warning_overlay != null and warning_overlay.name == "SuspicionAlertOverlay", "GM追击入口先展示满怀疑警告层")
	if warning_overlay == null:
		return
	warning_overlay.set_process(false)
	var world: Node = main_scene.get("current_world") if main_scene != null else null
	if world != null and world.get("player") != null and world.get("player").has_method("set_physics_process"):
		world.get("player").set_physics_process(false)
	var hud: Control = main_scene.get_node_or_null("UILayer/MainHUD") as Control
	var loc_stamp: Control = main_scene.get_node_or_null("TransitionLayer/LocationStamp") as Control
	var fade_rect: ColorRect = main_scene.get_node_or_null("TransitionLayer/FadeRect") as ColorRect
	var world_cam: Camera2D = world.get_node_or_null("SceneCamera") as Camera2D if world != null else null
	_expect(world != null and String(world.get("scene_id")) == "S2", "警告阶段位于真实S2夜间场景")
	_expect(hud != null and hud.visible and ui_mgr.call("has_modal"), "警告阶段保持MainHUD可见且模态锁死世界输入")
	_expect((loc_stamp == null or not loc_stamp.visible) and (fade_rect == null or fade_rect.color.a <= 0.01), "警告阶段隐藏地点印记与黑幕避免遮挡顶部横幅")

	var warning_samples: Array[Array] = [
		[0.35, "00a_gm_warning_surge_t0_35"],
		[1.05, "00b_gm_warning_max_stamp_t1_05"],
	]
	for w_sample: Array in warning_samples:
		warning_overlay.call("set_warning_time", float(w_sample[0]))
		await process_frame
		await process_frame
		RenderingServer.force_draw(false)
		await process_frame
		if world_cam != null:
			_expect(world_cam.zoom.x > 0.834, "警告心跳阶段相机微推生效 " + String(w_sample[1]))
		var w_img: Image = root.get_texture().get_image()
		var w_name: String = String(w_sample[1])
		_expect(w_img != null and w_img.save_png(SUSPICION_CHASE_SHOT_DIR + w_name + ".png") == OK, "警告阶段实机关键帧 " + w_name)

	# 无缝移交至 SuspicionChaseOverlay（自动还原相机缩放与偏移，并直接从 0.40s 镜 1 起播）
	warning_overlay.call("finish_and_handoff", false)
	var overlay: Control = ui_mgr.overlay_stack.back() as Control
	_expect(overlay != null and overlay.name == "SuspicionChaseOverlay", "警告层无缝移交至追击过场模态")
	if overlay == null:
		return
	overlay.set_process(false)
	await process_frame
	if world_cam != null:
		_expect(absf(world_cam.zoom.x - 0.833333) < 0.002 and world_cam.offset.is_equal_approx(Vector2.ZERO), "警告层移交后安全还原SceneCamera缩放与偏移")
	_expect(is_equal_approx(float(overlay.call("get_timeline_time")), 0.40), "警告层移交后直入0.40s镜1零重复黑屏")
	_expect(bool(overlay.get("uses_formal_door_frame_fg")) and bool(overlay.get("uses_formal_father_arm_reach_bolt")), "新增门框前景与塞臂够门闩正式资产已加载")

	var samples: Array[Array] = [
		[1.20, "01_ambush_t1_20"],
		[3.35, "02_flee_t3_35"],
		[4.75, "03a_door_open_push_t4_75"],
		[5.24, "03b_door_swing_mid_t5_24"],
		[5.40, "03c_door_swing_near_t5_40"],
		[5.55, "03d_door_slam_shut_t5_55"],
		[5.82, "03e_bolt_slide_push_t5_82"],
		[6.09, "03f_bolt_drop_locked_t6_09"],
		[6.52, "04a_chop1_split_t6_52"],
		[7.28, "04b_chop2_break_t7_28"],
		[10.30, "05a_wrench_stuck_t10_30"],
		[11.59, "05b_axe_pull_out_t11_59"],
		[11.92, "05b2_empty_t11_92"],
		[12.52, "05c_arm_thrust_bolt_t12_52"],
		[13.26, "05d_arm_ram_windup_hold_t13_26"],
		[13.52, "05e_arm_ram_final_peak_t13_52"],
		[13.54, "05f_arm_ram_rebound_t13_54"],
		[14.40, "05g_hand_handoff_start_t14_40"],
		[14.55, "06_0_hand_handoff_cut_t14_55"],
		[14.75, "06_1_peep_dark_entry_t14_75"],
		[15.15, "06a_father_scan_t15_15"],
		[16.40, "06b_father_peep_t16_40"],
		[17.20, "06c_lock_t17_20"],
	]
	var snap_524: Array = []
	var frames := {}
	for sample: Array in samples:
		var t_val: float = float(sample[0])
		var shot_name: String = String(sample[1])
		overlay.call("set_timeline_time", t_val)
		await process_frame
		await process_frame
		RenderingServer.force_draw(false)
		await process_frame
		if shot_name == "03b_door_swing_mid_t5_24":
			snap_524 = _chase_sample(overlay, t_val)
			var frame_fg: Control = overlay.get("_door_frame_fg") as Control
			var alcove_fg: Control = overlay.get("_wall_lamp_alcove_fg") as Control
			var door_sw: Control = overlay.get("_intact_door_swing") as Control
			_expect(frame_fg != null and frame_fg.visible and alcove_fg != null and alcove_fg.visible and door_sw != null and door_sw.visible and frame_fg.get_index() < door_sw.get_index() and door_sw.get_index() < alcove_fg.get_index(), "镜3内门框<3D门扇<壁灯墙套正确前后遮挡")
		elif shot_name == "03e_bolt_slide_push_t5_82":
			var bolt_rig: Control = overlay.get("_door_bolt_rig") as Control
			var bolt_rod: Control = overlay.get("_bolt_rod") as Control
			_expect(bolt_rig != null and bolt_rig.visible and bolt_rod != null and bolt_rod.position.x > 1344.5 and bolt_rod.position.x < 1399.5, "镜3拍门后铁插销杆正在向右横推入锁鼻")
			var grips: Array = overlay.get("_grips")
			var handle: Control = overlay.get("_bolt_handle")
			_expect(grips[0].visible and grips[1].visible and grips[0].get_index() < handle.get_index() and handle.get_index() < grips[1].get_index() and not overlay.get("_swing_hand_right").visible, "夹心握姿独占拨柄")
		elif shot_name == "05f_arm_ram_rebound_t13_54":
			var arm: TextureRect = overlay.get("_father_reach_arm")
			var pixels := arm.texture.get_image()
			var nearest := INF
			var target := Vector2(1486, 646)
			var xf := arm.get_transform()
			var factor := arm.size / Vector2(pixels.get_size())
			for y in range(pixels.get_height()):
				for x in range(pixels.get_width()):
					if pixels.get_pixel(x, y).a >= 0.5:
						nearest = minf(nearest, target.distance_to(xf * (Vector2(x, y) * factor)))
			print("[CHASE] gap px ", nearest)
			_expect(nearest >= 10.0 and nearest <= 14.0, "最后撞击指尖仍差10至14像素")
		elif shot_name == "05d_arm_ram_windup_hold_t13_26":
			_expect(overlay.get("_father_reach_arm").visible and overlay.get("_door_climax_stage").position.distance_to(Vector2(0, 22)) < 0.5, "蓄力期前臂可见且门板静止")
		elif shot_name == "05e_arm_ram_final_peak_t13_52":
			var reach_arm: Control = overlay.get("_father_reach_arm") as Control
			var climax_stage: Control = overlay.get("_door_climax_stage") as Control
			_expect(reach_arm != null and reach_arm.visible and climax_stage != null and climax_stage.position.length() > 8.0 and absf(climax_stage.position.x) > 8.0, "镜5.5撞门峰值塞臂可见且门板剧烈震动")
		elif shot_name == "06b_father_peep_t16_40":
			var pull_hand: Control = overlay.get("_father_pull_hand") as Control
			var eye_rig: Control = overlay.get("_mother_eye_rig") as Control
			var sub_lbl: Label = overlay.get("_whisper_subtitle") as Label
			_expect(pull_hand != null and pull_hand.visible and eye_rig != null and eye_rig.visible and sub_lbl != null and sub_lbl.visible and sub_lbl.text == "智勇，把门打开。", "镜6双眸逼视+扒缝大手+唯一字幕完整同步")
		var image: Image = root.get_texture().get_image()
		frames[t_val] = image.get_data()
		var output_path: String = SUSPICION_CHASE_SHOT_DIR + shot_name + ".png"
		_expect(image != null and image.save_png(output_path) == OK, "追击实机关键帧 " + shot_name)
	samples.reverse()
	for sample: Array in samples + [samples[5], samples[12], samples[2]]:
		overlay.call("set_timeline_time", sample[0])
		await process_frame
		await process_frame
		RenderingServer.force_draw(false)
		await process_frame
		_expect(root.get_texture().get_image().get_data() == frames[sample[0]], "倒拖及跳采逐像素复现 " + str(sample[0]))
	_expect(not snap_524.is_empty() and _chase_sample(overlay, 5.24) == snap_524, "时间轴倒拖5.24s确定性一致")

	overlay.call("finish_and_handoff", true)
	var loop_overlay: Control = ui_mgr.overlay_stack.back() as Control
	_expect(loop_overlay != null and loop_overlay.name == "LoopEndOverlay", "追击跳过交接至暗夜封存")
	if loop_overlay != null:
		loop_overlay.set_process(false)
		loop_overlay.call("set_timeline_time", 6.90)
		await process_frame
		await process_frame
		RenderingServer.force_draw(false)
		await process_frame
		_expect(loop_overlay.get("_blood_stage") == 1, "追击交接统一采用牛奶之夜阶段1卷宗模板")
		var archive_image: Image = root.get_texture().get_image()
		_expect(archive_image != null and archive_image.save_png(SUSPICION_CHASE_SHOT_DIR + "07_milk_archive_t6_90.png") == OK, "追击统一牛奶模板木桌结算关键帧")
	await _opening_end_run()
	print("[SUSPICION CHASE SHOTS] ", samples.size() + 3, " frames captured; failures=", failures.size())


func _capture_heyigang_shots() -> void:
	_expect(DisplayServer.get_name() != "headless", "关键帧截图必须使用真实有头渲染")
	if DisplayServer.get_name() == "headless":
		return
	settings_mgr.set("apply_display_hw", false)
	if demo_day_guard != null:
		demo_day_guard.call("set_lock_override", false)
	var records: Array[Dictionary] = []
	var overlay: Control = _opening_start_run(true)
	_expect(overlay != null, "有头抓拍开场模态已创建")
	if overlay == null:
		return
	var world: Node2D = main_scene.get("current_world") as Node2D
	world.get("player").set_physics_process(false)
	overlay.call("set_timeline_time", 40.0)
	await _capture_heyigang_frame("01_act4_idle_40_0", records)
	for sample: Array in [[55.8, "02_act5_start_55_8"], [56.6, "03_act5_pillar_56_6"], [57.8, "04_act5_shop_57_8"], [59.2, "05_act5_idle_59_2"]]:
		overlay.call("set_timeline_time", float(sample[0]))
		overlay.set_process(false)
		await _capture_heyigang_frame(String(sample[1]), records)
	overlay.call("finish_and_handoff")
	await _capture_heyigang_frame("06_gameplay_D1_1", records)
	_go(1, 6)
	# 时间切换后等待已有的昼夜淡入淡出结束，再验收夜间正式受光。
	await create_timer(0.6).timeout
	await _capture_heyigang_frame("07_gameplay_D1_6", records)
	var file: FileAccess = FileAccess.open("res://tests/.runtime/heyigang_shots/frames.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(records, "\t"))
	file.close()
	await _opening_end_run()
	print("[HEYIGANG SHOTS] 7 frames captured; failures=", failures.size())


func _heyigang_image_metrics(image: Image) -> Dictionary:
	image.convert(Image.FORMAT_RGBA8)
	var bytes: PackedByteArray = image.get_data()
	var dirty: int = 0
	var edges: int = 0
	var bright: int = 0
	for p: int in range(0, bytes.size(), 4):
		var alpha: int = bytes[p + 3]
		if alpha == 0 and (bytes[p] != 0 or bytes[p + 1] != 0 or bytes[p + 2] != 0):
			dirty += 1
		if alpha >= 11 and alpha <= 229:
			edges += 1
			if (float(bytes[p]) + float(bytes[p + 1]) + float(bytes[p + 2])) / 3.0 > 200.0:
				bright += 1
	return {"transparent_nonzero_rgb": dirty, "edges": edges, "bright": bright, "ratio": float(bright) / maxf(1.0, float(edges))}


func _test_heyigang_action_sheet() -> void:
	var before: int = failures.size()
	print("[SMOKE][HEYIGANG] 正式动作表、去白边、脚底、环境光、倒影、缺图回退与自主步行")
	var path: String = "res://assets/visual_polish/sprites/he_yigang_idle_walk_clean.png"
	var idle_source: String = "res://何一刚Sprite_Sheet/何一刚Sprite_Sheet/he_yigang_idle_walk_spritesheet.png"
	var walk_source: String = "res://何一刚Sprite_Sheet/何一刚Sprite_Sheet/he_yigang_walk_spritesheet.png"
	var has_heyigang_sources: bool = DirAccess.dir_exists_absolute("res://何一刚Sprite_Sheet")
	var idle_source_sha: String = FileAccess.get_sha256(idle_source) if has_heyigang_sources else ""
	var idle_source_mtime: int = FileAccess.get_modified_time(idle_source) if has_heyigang_sources else 0
	var walk_source_sha: String = FileAccess.get_sha256(walk_source) if has_heyigang_sources else ""
	var walk_source_mtime: int = FileAccess.get_modified_time(walk_source) if has_heyigang_sources else 0
	if has_heyigang_sources:
		_expect(FileAccess.file_exists("res://何一刚Sprite_Sheet/.gdignore") and FileAccess.get_file_as_bytes("res://何一刚Sprite_Sheet/.gdignore").is_empty(), "何一刚原包0字节gdignore隔离")
	_expect(ResourceLoader.exists(path), "何一刚clean动作表可导入")
	var texture: Texture2D = load(path) as Texture2D
	var raw: Image = Image.new()
	_expect(raw.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK, "以原PNG字节读取去白边验收图")
	_expect(texture != null and raw != null and raw.get_size() == Vector2i(2880, 900) and raw.get_format() == Image.FORMAT_RGBA8 and raw.detect_alpha() != Image.ALPHA_NONE, "clean表2880×900 RGBA8透明通道")
	if texture == null or raw == null:
		return
	var clean_metrics: Dictionary = _heyigang_image_metrics(raw)
	var imported_metrics: Dictionary = _heyigang_image_metrics(texture.get_image())
	_expect(int(clean_metrics["transparent_nonzero_rgb"]) == 0 and int(imported_metrics["transparent_nonzero_rgb"]) == 0, "源PNG与导入贴图透明区RGB严格归零")
	if has_heyigang_sources:
		var idle_source_image: Image = Image.new()
		var walk_source_image: Image = Image.new()
		_expect(idle_source_image.load_png_from_buffer(FileAccess.get_file_as_bytes(idle_source)) == OK and walk_source_image.load_png_from_buffer(FileAccess.get_file_as_bytes(walk_source)) == OK, "只读原始idle与walk PNG字节")
		var original_metrics: Dictionary = _heyigang_image_metrics(walk_source_image)
		_expect(float(clean_metrics["ratio"]) < 0.08 and float(clean_metrics["ratio"]) < float(original_metrics["ratio"]), "半透明亮边由%.3f%%降至%.3f%%，低于8%%" % [100.0 * float(original_metrics["ratio"]), 100.0 * float(clean_metrics["ratio"])])
	else:
		_expect(float(clean_metrics["ratio"]) < 0.08, "半透明亮边低于8%%")
	_expect(raw.get_region(Rect2i(1920, 0, 960, 450)).is_invisible(), "Row0 Col8..11全透明")
	_expect(raw.get_region(Rect2i(0, 0, 240, 450)).get_data() == raw.get_region(Rect2i(7 * 240, 0, 240, 450)).get_data(), "预处理保留Row0重复闭合尾帧，运行时去重")
	var config_hash: String = FileAccess.get_sha256("res://data/config.json")
	var original: Dictionary = config_mgr.get("config_data").duplicate(true)
	config_mgr.call("set_demo_mode_override", false)
	if demo_day_guard != null:
		demo_day_guard.call("set_lock_override", false)
	_go(1, 1)
	var world: Node2D = _frontend_world("ZhiyongHome")
	var father: Node2D = _character_find_anchor(world, "heyigang")
	_expect(father != null and bool(father.get("uses_action_sheet")), "智勇家何一刚启用动作表")
	if father != null:
		father.set_process(false)
		var sprite: AnimatedSprite2D = father.get_node_or_null("AnimatedAvatar") as AnimatedSprite2D
		var avatar: Sprite2D = father.get_node("AvatarSprite") as Sprite2D
		_expect(sprite != null and not father.has_node("AnimatedSprite2D") and not avatar.visible and bool(father.get("uses_idle_texture")), "AnimatedAvatar命名独立且隐藏原静态节点")
		if sprite != null:
			var frames: SpriteFrames = sprite.sprite_frames
			for spec: Array in [["idle", 7, 6.0, 0], ["walk", 12, 9.0, 1]]:
				var anim: String = String(spec[0])
				_expect(frames.get_frame_count(anim) == int(spec[1]) and is_equal_approx(frames.get_animation_speed(anim), float(spec[2])) and frames.get_animation_loop(anim), "动作去重帧数、帧率与循环 " + anim)
				for frame: int in range(int(spec[1])):
					var atlas: AtlasTexture = frames.get_frame_texture(anim, frame) as AtlasTexture
					_expect(atlas != null and atlas.filter_clip and atlas.region == Rect2(frame * 240, int(spec[3]) * 450, 240, 450), "帧裁切与filter_clip " + anim + str(frame))
					var used: Rect2i = raw.get_region(Rect2i(frame * 240, int(spec[3]) * 450, 240, 450)).get_used_rect()
					var visual_bottom: float = father.global_position.y + sprite.position.y + (float(used.end.y) - 225.0) * sprite.scale.y
					var height_ok: bool = (used.size.y == 390) if anim == "idle" else (used.size.y >= 380 and used.size.y <= 405)
					_expect(absf(visual_bottom - float(father.call("get_foot_y"))) <= 1.0 and height_ok and used.position.x > 0 and used.end.x < 240, "每帧身高、无裁切且脚底齐平 " + anim + str(frame))
			_expect(sprite.scale.is_equal_approx(Vector2.ONE * (368.0 / 390.0)) and is_equal_approx(sprite.position.y + 199.0 * sprite.scale.y, -24.0), "正式动作表等高缩放与-24鞋底锚点")
			_expect(avatar.scale.is_equal_approx(Vector2.ONE * (368.0 / 716.0)) and is_equal_approx(avatar.position.y + 364.0 * avatar.scale.y, -24.0) and avatar.texture.resource_path == "res://assets/characters/idle/heyigang_idle.png", "隐藏AvatarSprite的原贴图、缩放与位置契约保持")
			var mat: ShaderMaterial = sprite.material as ShaderMaterial
			_expect(mat != null and is_equal_approx(float(mat.get_shader_parameter("foot_local_y")), 199.0) and is_zero_approx(float(mat.get_shader_parameter("breath_amp"))), "环境光脚底199、禁用二次顶点呼吸")
			_expect(father.call("get_visual_sprite") == sprite and is_equal_approx(float(father.call("get_shader_foot_local_y")), 199.0), "公共渲染查询返回AnimatedAvatar")
			father.call("set_cutscene_action", "walk", "left", 0.7)
			world.get("visual_rig").call("sync_all_actors")
			var reflection: AnimatedSprite2D = father.get_node("WetReflection") as AnimatedSprite2D
			_expect(reflection != null and reflection.sprite_frames == frames and reflection.animation == sprite.animation and reflection.frame == sprite.frame and reflection.flip_h == sprite.flip_h and is_equal_approx(reflection.frame_progress, sprite.frame_progress), "NPC湿地倒影同步动画帧与相位")
			father.call("clear_cutscene_action")
			var player: Node2D = world.get("player") as Node2D
			player.set_physics_process(false)
			player.position = father.position + Vector2(120, 0)
			var start: Vector2 = father.position
			var arrived: Array[int] = []
			father.call("walk_to", start - Vector2(180, 0), 180.0, "left", func() -> void: arrived.append(1))
			for step: int in range(5):
				father.call("_process", 0.1)
				_expect(sprite.animation == "walk" and sprite.flip_h and avatar.flip_h and bool(father.get("_walking_active")), "自主步行无视右侧玩家，持续面朝左")
			_expect(father.position.is_equal_approx(start - Vector2(90, 0)), "自主步行半秒匀速推进90px")
			father.call("_process", 0.5)
			father.call("_process", 0.1)
			_expect(father.position == start - Vector2(180, 0) and not bool(father.get("_walking_active")) and arrived.size() == 1 and sprite.animation == "idle" and sprite.is_playing(), "自主步行抵达精确落点、单次回调并回待机")
	world.queue_free()
	await process_frame
	var fallback_config: Dictionary = original.duplicate(true)
	fallback_config["scene_npcs"]["action_sheets"]["heyigang"]["sheet_path"] = "res://absent_heyigang_sheet.png"
	config_mgr.set("config_data", fallback_config)
	world = _frontend_world("ZhiyongHome")
	father = _character_find_anchor(world, "heyigang")
	_expect(father != null and not bool(father.get("uses_action_sheet")) and (father.get_node("AvatarSprite") as Sprite2D).visible and not father.has_node("AnimatedAvatar"), "缺图零错误回退可见AvatarSprite")
	if father != null:
		_expect(father.call("get_visual_sprite") == father.get_node("AvatarSprite") and is_equal_approx(float(father.call("get_shader_foot_local_y")), 364.0), "缺图渲染查询回退静态脚底364")
	config_mgr.set("config_data", original)
	world.queue_free()
	await process_frame
	if has_heyigang_sources:
		_expect(FileAccess.get_sha256(idle_source) == idle_source_sha and FileAccess.get_modified_time(idle_source) == idle_source_mtime and FileAccess.get_sha256(walk_source) == walk_source_sha and FileAccess.get_modified_time(walk_source) == walk_source_mtime and FileAccess.get_sha256("res://data/config.json") == config_hash, "专项测试源图与磁盘配置零写入")
	else:
		_expect(FileAccess.get_sha256("res://data/config.json") == config_hash, "专项测试磁盘配置零写入")
	config_mgr.call("clear_demo_mode_override")
	if demo_day_guard != null:
		demo_day_guard.call("clear_lock_override")
	_frontend_group_result("HEYIGANG 动作表、去白边、回退与自主步行", before)


func _heyigang_act5_state(father: Node2D) -> Dictionary:
	var sprite: AnimatedSprite2D = father.get_node("AnimatedAvatar") as AnimatedSprite2D
	return {"position": father.position, "animation": sprite.animation, "frame": sprite.frame, "progress": sprite.frame_progress, "flip_h": sprite.flip_h, "legacy_flip_h": father.get_node("AvatarSprite").flip_h, "z": father.z_index, "squash": sprite.material.get_shader_parameter("turn_squash")}


func _heyigang_check_act5(overlay: Control, father: Node2D, world: Node2D) -> void:
	var samples: Array[float] = [55.5, 55.8, 56.2, 56.6, 57.0, 57.5, 57.8, 58.49, 58.5, 58.6, 59.2]
	var states: Array[Dictionary] = []
	var sprite: AnimatedSprite2D = father.get_node("AnimatedAvatar") as AnimatedSprite2D
	for t: float in samples:
		overlay.call("set_timeline_time", t)
		father.call("_update_appearance")
		var elapsed: float = t - 55.5
		var walking: bool = t < 58.5
		_expect(father.position.is_equal_approx(Vector2(1560.0 - 180.0 * clampf(elapsed, 0.0, 3.0), 1096.0)), "第五幕匀速180px/s位置 %.2fs" % t)
		_expect(sprite.animation == ("walk" if walking else "idle") and sprite.flip_h and father.get_node("AvatarSprite").flip_h, "第五幕步行/站定向左、右侧玩家不触发倒走 %.2fs" % t)
		var anim_time: float = elapsed if walking else elapsed - 3.0
		var expected_frame: int = posmod(int(floor(anim_time * (9.0 if walking else 6.0))), 12 if walking else 7)
		_expect(sprite.frame == expected_frame and not sprite.is_playing(), "时间轴确定性帧序 %.2fs frame%d" % [t, expected_frame])
		_expect(father.z_index == 1072 and world.get_node("CutawayOcclusionLayer").z_index == 1320 and not bool(world.call("is_foot_blocked", Vector2(father.position.x, 1072.0), father.call("get_foot_half_extents"))), "穿柱遮挡层级1072<1320、脚底通道净空 %.2fs" % t)
		states.append(_heyigang_act5_state(father))
	for index: int in range(samples.size() - 1, -1, -1):
		overlay.call("set_timeline_time", samples[index])
		father.call("_update_appearance")
		_expect(_heyigang_act5_state(father) == states[index], "第五幕正放/倒拖位置、帧相位、朝向与材质完全一致 %.2fs" % samples[index])
	for t: float in [56.2, 57.5, 56.2]:
		overlay.call("set_timeline_time", t)
		father.call("_update_appearance")
	_expect(_heyigang_act5_state(father) == states[2], "57.5s倒拖56.2s完整状态确定一致")


func _heyigang_check_handoff(world: Node2D) -> void:
	var father: Node2D = _character_find_anchor(world, "heyigang")
	var sprite: AnimatedSprite2D = father.get_node("AnimatedAvatar") as AnimatedSprite2D
	var player: Node2D = world.get("player") as Node2D
	_expect(not bool(father.get("_cutscene_anim_active")) and not bool(father.get("_walking_active")) and sprite.animation == "idle" and sprite.is_playing(), "完整播放/跳过均释放过场锁定并实机循环待机")
	var previous: Vector2 = player.position
	player.position = Vector2(1120, 1098)
	father.call("_update_appearance")
	_expect(not sprite.flip_h and not father.get_node("AvatarSprite").flip_h, "移交后靠近x1120正常转向右侧玩家")
	player.position = Vector2(1880, 1098)
	father.call("_update_appearance")
	_expect(sprite.flip_h and father.get_node("AvatarSprite").flip_h and father.get("default_facing") == "left", "移交后玩家走远恢复默认向左")
	player.position = previous


func _test_opening_cutscene() -> void:
	print("[SMOKE] 开场动画专项：五幕15镜 / 17/17全正式图接入+回退单测 / 离床端杯走位 / 父母4轮7页对白 / 主线横幅移交 / 长按跳过一致性")
	var assertion_start: int = assertion_count
	var failure_start: int = failures.size()
	var isolated_path: String = "res://tests/.runtime/smoke_loop.json"
	_expect(save_mgr.get("storage_path") == isolated_path, "开场专项严格使用隔离存档")
	if save_mgr.get("storage_path") != isolated_path:
		return
	var config_hash: String = FileAccess.get_sha256("res://data/config.json")
	var previous_autosave: bool = bool(save_mgr.get("autosave_enabled"))
	save_mgr.set("autosave_enabled", true)
	if demo_day_guard != null:
		demo_day_guard.call("set_lock_override", false)
	var cfg: Dictionary = config_mgr.call("get_section", "opening_cutscene")
	var assets: Dictionary = cfg.get("assets", {})

	# --- 01/08 配置契约、17/17 正式图全量迁移导入与 OpeningFallbackArt 单测 ---
	var before: int = failures.size()
	for key: String in ["enabled", "loop2_brief_enabled", "initial_scene_id", "skip_hold_sec", "skip_hint", "bed_start_pos", "talk_stop_pos", "walk_speed_px_sec", "father_cutscene_pos", "father_home_pos", "mother_cutscene_pos", "mother_home_pos", "camera_start", "camera_talk", "camera_father_shift_x", "camera_gameplay", "cup_handoff_toast", "quest_banner_title", "quest_banner_desc", "assets"]:
		_expect(cfg.has(key), "开场配置字段 " + key)
	_expect(bool(cfg.get("enabled", false)) and not bool(cfg.get("loop2_brief_enabled", true)) and String(cfg.get("initial_scene_id", "")) == "S2", "开场启用、二周目简版关闭（决策3）、初始场景S2")
	_expect(assets.size() == 17, "开场资产登记17项标准res路径")
	var formal_specs: Dictionary = {
		"pov_window_bg": [Vector2i(2048, 1152), false],
		"pov_window_fg": [Vector2i(2048, 1152), true],
		"pov_desk_bg": [Vector2i(2048, 1152), false],
		"pov_milk_cup": [Vector2i(512, 512), true],
		"pov_hand_sheet": [Vector2i(3840, 720), true],
		"fb_shop_window": [Vector2i(1600, 900), false],
		"fb_pricetag": [Vector2i(1600, 900), false],
		"fb_empty_pocket": [Vector2i(1600, 900), false],
		"fb_vignette_frame": [Vector2i(1920, 1080), true],
		"chr_bed_wakeup": [Vector2i(1920, 448), true],
		"chr_hold_cup_walk": [Vector2i(2560, 896), true],
		"bust_zhiyong_plead": [Vector2i(1024, 1024), true],
		"bust_heyigang_stern": [Vector2i(1024, 1024), true],
		"bust_zhengxiuxiu_weary": [Vector2i(1024, 1024), true],
		"ui_milk_cup_unwashed": [Vector2i(512, 512), true],
		"ui_hum_notes": [Vector2i(512, 256), true],
		"ui_quest_banner": [Vector2i(1200, 160), true],
	}
	_expect(formal_specs.size() == 17, "17/17 正式规格表全覆盖")
	for key: String in formal_specs:
		var path: String = String(assets.get(key, ""))
		var spec: Array = formal_specs[key]
		_expect(path.begins_with("res://assets/") and not path.contains("patch"), "正式资产使用标准res路径 " + key)
		_expect(ResourceLoader.exists(path), "17/17 正式图已导入 " + key)
		var texture: Texture2D = (load(path) as Texture2D) if ResourceLoader.exists(path) else null
		var image: Image = texture.get_image() if texture != null else null
		_expect(image != null and image.get_size() == spec[0], "正式图像素尺寸 %s = %s" % [key, str(spec[0])])
		if image != null:
			_expect((image.detect_alpha() != Image.ALPHA_NONE) == bool(spec[1]), "正式图透明通道契约 " + key)
		var source: String = "res://画面优化产出/" + path.get_file() if path.begins_with("res://assets/visual_polish/") else "res://开场动画/成品/" + path.trim_prefix("res://assets/")
		if FileAccess.file_exists(source):
			_expect(FileAccess.get_sha256(path) == FileAccess.get_sha256(source), "迁移PNG与对应成品逐字节一致 " + key)
		print("[SMOKE][OPENING] %s = formal (%s)" % [key, str(spec[0])])
	var fallback_script: Script = load("res://scripts/ui/OpeningFallbackArt.gd") as Script
	_expect(fallback_script != null, "OpeningFallbackArt 回退合成脚本可加载")
	var fallback_sizes: Dictionary = {"fb_pricetag_closeup": Vector2(1600, 900), "fb_empty_pocket": Vector2(1600, 900), "memory_vignette_frame": Vector2(1920, 1080), "hum_notes": Vector2(512, 256), "quest_banner": Vector2(1200, 160), "milk_cup_unwashed": Vector2(512, 512)}
	for kind: String in fallback_sizes:
		var art: Variant = fallback_script.call("create", kind, Rect2(Vector2.ZERO, fallback_sizes[kind])) if fallback_script != null else null
		_expect(art is Control and (art as Control).size == fallback_sizes[kind], "回退合成组件尺寸 " + kind)
		if art is Control:
			root.add_child(art as Control)
			_expect(_opening_textures_resolved(art as Control), "回退合成组件内全部贴图已解析（0空贴图） " + kind)
			if kind == "fb_pricetag_closeup":
				_expect(_opening_has_label(art as Control, "一口价：50.00 元") and _opening_has_texture(art as Control, "item_cassette_player"), "价签回退复合画：正式磁带机 + 零错字「一口价：50.00 元」")
			if kind == "fb_empty_pocket":
				_expect(_opening_has_texture(art as Control, "item_cassette_flyer") and _opening_has_texture(art as Control, "item_candy"), "空裤兜回退复合画：粉红宣传单 + 水果硬糖")
			(art as Control).queue_free()
	await process_frame
	if DirAccess.dir_exists_absolute("res://开场动画"):
		var lock_data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://开场动画/工作流/basemap_sha256_lock.json"))
		_expect(lock_data is Dictionary and (lock_data as Dictionary).get("basemaps", {}).size() == 16, "开场美术工作流底图锁覆盖16张世界底图")
		if lock_data is Dictionary:
			for rel: String in (lock_data as Dictionary).get("basemaps", {}):
				_expect(FileAccess.get_sha256("res://" + rel) == String(lock_data["basemaps"][rel]), "世界底图零篡改 " + rel)
		var boundary: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://开场动画/质检/boundary-before.json"))
		var locked: Dictionary = (boundary as Dictionary).get("hash_locked_files", {}) if boundary is Dictionary else {}
		var tampered: Array[String] = []
		for rel: String in locked:
			var locked_path: String = "res://" + rel
			if not FileAccess.file_exists(locked_path) or FileAccess.get_sha256(locked_path) != String(locked[rel].get("sha256", "")):
				tampered.append(rel)
		_expect(locked.size() >= 600 and tampered.is_empty(), "开场美术阶段锁定的 %d 个受保护资产SHA256零篡改 %s" % [locked.size(), str(tampered.slice(0, 5))])
		_expect(FileAccess.file_exists("res://开场动画/.gdignore") and FileAccess.get_file_as_bytes("res://开场动画/.gdignore").is_empty(), "开场动画生产目录空gdignore隔离保持原样")
	_frontend_group_result("OPENING 01/08 配置、正式图迁移、回退合成与资产锁", before)

	# --- 02/08 无标记无头新档维持原 S0 开局（既有回归零干扰） ---
	before = failures.size()
	ui_mgr.call("close_all")
	ui_mgr.set("main", null)
	config_mgr.call("set_demo_mode_override", false)
	save_mgr.call("reset_all_save")
	main_scene = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate()
	root.add_child(main_scene)
	current_scene = main_scene
	_expect(_opening_overlay() == null and not bool(ui_mgr.call("has_modal")) and String((main_scene.get("current_world") as Node2D).get("scene_id")) == "S0", "未置位开场标记的无头新档保持原S0开局且无模态")
	await _opening_end_run()
	_frontend_group_result("OPENING 02/08 默认路由回归", before)

	# --- 03/08 第一、二幕：惺忪苏醒、窗外伯劳、轻哼、二手店三连闪回 ---
	before = failures.size()
	var overlay: Control = _opening_start_run(true)
	_expect(overlay != null, "置位 pending_opening_cutscene 后 Main 自动推入开场覆层")
	if overlay == null:
		await _opening_end_run()
		return
	var world: Node2D = main_scene.get("current_world") as Node2D
	var player: Node2D = world.get("player") as Node2D
	var camera: Camera2D = world.get("camera") as Camera2D
	var hud: Control = main_scene.get_node("UILayer/MainHUD") as Control
	var bed_pos: Vector2 = world.call("clamp_character_to_ground", Vector2(2380.0, 1098.0))
	var talk_pos: Vector2 = world.call("clamp_character_to_ground", Vector2(1880.0, 1098.0))
	_expect(String(world.get("scene_id")) == "S2" and String(world.get("world_kind")) == "ZhiyongHome", "开场自动路由至智勇家里屋S2")
	_expect(bool(ui_mgr.call("has_modal")) and bool(overlay.call("is_mandatory")) and overlay.is_in_group("modal_overlay") and overlay.size == Vector2(1920, 1080), "开场为满视口强制模态，阻断移动与热区")
	_expect(player.position.is_equal_approx(bed_pos) and is_equal_approx(player.position.x, 2380.0), "主角初始站在卧室床边(2380,1098)")
	_expect(bool(player.get("is_carrying_opening_cup")) and bool(player.get("uses_formal_hold_cup_sheet")) and bool(player.get("uses_formal_bed_wakeup_sheet")), "主角启用正式离床起身与端未洗牛奶杯精灵表")
	var cup_prop: Sprite2D = player.get_node_or_null("CarriedMilkCupProp") as Sprite2D
	_expect(cup_prop == null or not cup_prop.visible, "正式端杯精灵表启用时不叠加临时牛奶杯挂件（零双杯重叠）")
	var father: Node2D = _character_find_anchor(world, "heyigang")
	var mother: Node2D = _character_find_anchor(world, "zhengxiuxiu")
	_expect(is_equal_approx(float(cfg.get("father_walk_start_sec", 0)), 55.5) and is_equal_approx(float(cfg.get("father_walk_duration_sec", 0)), 3.0), "父亲第五幕行走时序数据55.5s+3.0s")
	_expect(father != null and father.position.is_equal_approx(Vector2(1560.0, 1096.0)), "何一刚开场站位(1560,1096)")
	_expect(father.get_node("AnimatedAvatar").animation == "idle" and father.get_node("AnimatedAvatar").frame == 0 and not father.get_node("AnimatedAvatar").flip_h and not father.get_node("AnimatedAvatar").is_playing(), "第1至3幕父亲面向右侧确定性idle第0帧")
	_expect(mother != null and mother.position.is_equal_approx(Vector2(2080.0, 1096.0)), "郑秀秀开场站位(2080,1096)")
	_expect(is_zero_approx(hud.modulate.a), "开场期间MainHUD完全隐去")
	var formal_flags: Dictionary = {"uses_formal_pov_window_bg": "pov_window_bg", "uses_formal_pov_window_fg": "pov_window_fg", "uses_formal_pov_desk_bg": "pov_desk_bg", "uses_formal_pov_milk_cup": "pov_milk_cup", "uses_formal_pov_hand_sheet": "pov_hand_sheet", "uses_formal_fb_shop_window": "fb_shop_window", "uses_formal_fb_pricetag": "fb_pricetag", "uses_formal_fb_empty_pocket": "fb_empty_pocket", "uses_formal_fb_vignette": "fb_vignette_frame", "uses_formal_hum_notes": "ui_hum_notes", "uses_formal_quest_banner": "ui_quest_banner", "uses_formal_cup_icon": "ui_milk_cup_unwashed"}
	for flag: String in formal_flags:
		_expect(bool(overlay.get(flag)), "全正式资产绑定 %s == true" % flag)
	overlay.call("set_timeline_time", 1.2)
	var eyelid: ColorRect = _opening_node(overlay, "WakeEyelidOverlay") as ColorRect
	var eyelid_material: ShaderMaterial = eyelid.material as ShaderMaterial
	var openness: float = float(eyelid_material.get_shader_parameter("openness")) if eyelid_material != null else 1.0 - eyelid.color.a
	_expect(String(overlay.call("get_current_shot_id")) == "SHOT_01" and eyelid.visible and openness > 0.0 and openness < 0.36, "1.2s 第一次惺忪眨眼半睁 openness=%.3f" % openness)
	var window_bg: TextureRect = _opening_node(overlay, "PovWindowBg") as TextureRect
	var window_fg: TextureRect = _opening_node(overlay, "PovWindowIronbarsFg") as TextureRect
	_expect(window_bg != null and window_bg.visible and window_bg.texture.resource_path == String(assets["pov_window_bg"]), "第一人称窗外晨景使用正式底图")
	_expect(window_fg != null and window_fg.visible and window_fg.texture.resource_path == String(assets["pov_window_fg"]), "生锈防盗铁窗前景使用正式透明图")
	var edge_safe: bool = true
	for step: int in range(24):
		overlay.call("set_timeline_time", float(step) * 0.5)
		for layer: Control in [window_bg, window_fg]:
			edge_safe = edge_safe and layer.position.x <= 0.0 and layer.position.y <= 0.0 and layer.position.x + 2048.0 >= 1920.0 and layer.position.y + 1152.0 >= 1080.0
	_expect(edge_safe, "第一幕双层呼吸视差全程不露2048×1152画布边缘")
	overlay.call("set_timeline_time", 9.0)
	var shrike: AnimatedSprite2D = _opening_node(overlay, "WindowShrikeSprite") as AnimatedSprite2D
	var window_group: Control = _opening_node(overlay, "PovWindowGroup") as Control
	_expect(String(overlay.call("get_current_shot_id")) == "SHOT_03" and shrike != null and shrike.visible and shrike.animation == "land_perch", "9.0s 红尾伯劳停驻铁窗横杆")
	_expect(window_group.scale.x > 1.0 and window_group.scale.x <= 1.08, "SHOT_03 窗框微推 1.00→1.08")
	var bar_contact_arr: Array = cfg.get("window_shrike_bar_contact_img", [1416.0, 462.0])
	var bar_contact_img: Vector2 = Vector2(float(bar_contact_arr[0]), float(bar_contact_arr[1]))
	var startup_pivots: Array = config_mgr.call("get_section", "startup").get("perch_cell_pivots", [])
	var perch_pivot_arr: Array = startup_pivots[5] if startup_pivots.size() > 5 else [128.0, 188.0]
	var perch_claw_offset: Vector2 = (Vector2(float(perch_pivot_arr[0]), float(perch_pivot_arr[1])) - Vector2(128.0, 128.0)) * float(cfg.get("window_shrike_scale", 0.46))
	var perch_grounded: bool = shrike != null
	for perch_step: int in range(21):
		overlay.call("set_timeline_time", float(perch_step) * 0.5)
		var actual_claw: Vector2 = shrike.position + perch_claw_offset
		var expected_bar: Vector2 = window_fg.position + bar_contact_img
		perch_grounded = perch_grounded and actual_claw.is_equal_approx(expected_bar) and not shrike.flip_h
	_expect(perch_grounded, "0.0s–10.0s 伯劳落爪全程与前景铁窗横杆0px贴合同步（无悬空/无视差滑移）")
	overlay.call("set_timeline_time", 10.099)
	var pre_takeoff_pos: Vector2 = shrike.position
	overlay.call("set_timeline_time", 10.1)
	_expect(shrike.position.distance_to(pre_takeoff_pos) <= 0.1 and shrike.flip_h, "10.1s 起飞瞬间与停驻位连续衔接且转身朝飞行方向")
	overlay.call("set_timeline_time", 10.8)
	_expect(shrike.visible and shrike.animation == "fly_loop" and shrike.flip_h, "10.1s 后伯劳振翅飞向铁道口")
	overlay.call("set_timeline_time", 13.0)
	var subtitle: Label = _opening_node(overlay, "OpeningSubtitleLabel") as Label
	var subs: Dictionary = cfg.get("subtitles", {})
	var hum_notes: TextureRect = _opening_node(overlay, "HumNotesLayer") as TextureRect
	_expect(String(overlay.call("get_current_shot_id")) == "SHOT_04" and hum_notes != null and hum_notes.visible and hum_notes.texture.resource_path == String(assets["ui_hum_notes"]), "13.0s 轻哼旋律绑定正式手账音符贴图")
	_expect(subtitle.visible and subtitle.text == String(subs.get("shot_04_line1", "")), "13.0s 底部显示轻哼歌词字幕")
	overlay.call("set_timeline_time", 17.0)
	var shop: TextureRect = _opening_node(overlay, "FbShopWindowAttract") as TextureRect
	var vignette: TextureRect = _opening_node(overlay, "MemoryVignetteFrame") as TextureRect
	_expect(String(overlay.call("get_current_shot_id")) == "SHOT_05" and (_opening_node(overlay, "FlashbackGroup") as Control).visible and shop != null and shop.visible and shop.texture.resource_path == String(assets["fb_shop_window"]), "17.0s 闪回【前因】使用正式二手店橱窗图")
	_expect(vignette != null and vignette.visible and vignette.texture.resource_path == String(assets["fb_vignette_frame"]) and subtitle.text == String(subs.get("shot_05", "")), "闪回外罩正式记忆相纸框并显示前因字幕")
	overlay.call("set_timeline_time", 21.5)
	var pricetag: TextureRect = _opening_node(overlay, "FbCassettePricetag") as TextureRect
	_expect(String(overlay.call("get_current_shot_id")) == "SHOT_06" and pricetag != null and pricetag.visible and not shop.visible and pricetag.texture.resource_path == String(assets["fb_pricetag"]), "21.5s 闪回【经过】绑定正式50.00元磁带机价签特写图")
	overlay.call("set_timeline_time", 25.5)
	var pocket: TextureRect = _opening_node(overlay, "FbEmptyPocketSigh") as TextureRect
	_expect(String(overlay.call("get_current_shot_id")) == "SHOT_07" and pocket != null and pocket.visible and not pricetag.visible and pocket.texture.resource_path == String(assets["fb_empty_pocket"]) and subtitle.text == String(subs.get("shot_07", "")), "25.5s 闪回【后果】绑定正式翻空裤兜攥宣传单图")
	overlay.call("set_timeline_time", 28.2)
	var desk_group: Control = _opening_node(overlay, "PovDeskGroup") as Control
	var flashback_group: Control = _opening_node(overlay, "FlashbackGroup") as Control
	_expect(String(overlay.call("get_current_shot_id")) == "SHOT_08" and desk_group.visible and desk_group.modulate.a > 0.0 and desk_group.modulate.a < 1.0 and flashback_group.modulate.a < 1.0, "28.2s 宣传单图形匹配叠化回今晨桌面")
	_frontend_group_result("OPENING 03/08 第一二幕：苏醒、伯劳、轻哼与三连闪回", before)

	# --- 04/08 第三幕：未洗牛奶杯、4帧伸手、Match Cut 端杯走位与零黑边 ---
	before = failures.size()
	overlay.call("set_timeline_time", 30.5)
	var desk_bg: TextureRect = _opening_node(overlay, "PovDeskBg") as TextureRect
	var static_cup: TextureRect = _opening_node(overlay, "PovUnwashedMilkCupProp") as TextureRect
	var hand: TextureRect = _opening_node(overlay, "PovHandReachSprite") as TextureRect
	_expect(String(overlay.call("get_current_shot_id")) == "SHOT_09" and desk_bg != null and desk_bg.texture.resource_path == String(assets["pov_desk_bg"]), "30.5s 正式晨光床头桌底图")
	_expect(static_cup != null and static_cup.visible and static_cup.texture.resource_path == String(assets["pov_milk_cup"]) and not hand.visible, "桌面静态层为正式隔夜未洗牛奶杯")
	_expect(subtitle.visible and subtitle.text == String(subs.get("shot_09", "")), "SHOT_09 想起要端杯找爸妈商量字幕")
	var hand_frames: Dictionary = {32.2: 0.0, 32.7: 960.0, 33.2: 1920.0, 34.0: 2880.0}
	for t: float in hand_frames:
		overlay.call("set_timeline_time", t)
		var region: Rect2 = (hand.texture as AtlasTexture).region if hand.texture is AtlasTexture else Rect2()
		_expect(hand.visible and is_equal_approx(region.position.x, float(hand_frames[t])) and region.size == Vector2(960, 720), "%.1fs 伸手4帧序列帧切片x=%.0f" % [t, float(hand_frames[t])])
		_expect(static_cup.visible == (float(hand_frames[t]) < 1920.0), "%.1fs Frame2起隐藏底层静态杯实现零跳帧接力" % t)
	var player_sprite: AnimatedSprite2D = player.get("sprite") as AnimatedSprite2D
	overlay.call("set_timeline_time", 34.9)
	_expect(String(overlay.call("get_current_shot_id")) == "SHOT_11" and player_sprite != null and player_sprite.animation == "bed_wakeup" and (player.get_node_or_null("CarriedMilkCupProp") == null or not (player.get_node("CarriedMilkCupProp") as Sprite2D).visible), "34.9s SHOT_11前段播放正式 bed_wakeup 6帧离床起身序列")
	overlay.call("set_timeline_time", 37.5)
	_expect(String(overlay.call("get_current_shot_id")) == "SHOT_11" and not (_opening_node(overlay, "WarmBlackBase") as Control).visible and not desk_group.visible, "37.5s Match Cut揭开真实2D横切面")
	_expect(player.position.x < bed_pos.x and player.position.x > talk_pos.x and bool(player.get("is_carrying_opening_cup")) and player_sprite.animation == "walk_side_cup" and (player.get_node_or_null("CarriedMilkCupProp") == null or not (player.get_node("CarriedMilkCupProp") as Sprite2D).visible), "37.5s 智勇播放正式 walk_side_cup 端杯慢走且无双杯重叠")
	overlay.call("set_timeline_time", 39.4)
	_expect(player_sprite.animation == "idle_cup", "39.4s 抵达饭桌前切入正式 idle_cup 端杯站立呼吸")
	var walk_ok: bool = true
	var bounds_ok: bool = true
	var previous_x: float = INF
	for step: int in range(21):
		overlay.call("set_timeline_time", 34.5 + float(step) * 0.24)
		bounds_ok = bounds_ok and _opening_camera_in_bounds(camera)
		walk_ok = walk_ok and player.position.x <= previous_x + 0.001 and is_equal_approx(player.position.y, bed_pos.y)
		previous_x = player.position.x
	_expect(bounds_ok, "SHOT_11 全程相机左右上下边界零黑边（0≤left, right≤3024）")
	_expect(walk_ok, "SHOT_11 端杯自右向左单调稳步行走且脚底不离地")
	overlay.call("set_timeline_time", 36.3)
	var x_a: float = player.position.x
	overlay.call("set_timeline_time", 37.3)
	_expect(absf((x_a - player.position.x) - float(cfg.get("walk_speed_px_sec", 125.0))) <= 0.5, "端杯步速 125 px/s")
	var samples: Array[float] = [0.0, 1.2, 3.0, 5.0, 9.0, 10.8, 13.0, 14.9, 17.0, 21.5, 25.5, 28.2, 30.5, 32.7, 33.5, 34.2, 36.0, 37.5, 39.2]
	var forward: Array[Dictionary] = []
	for t: float in samples:
		overlay.call("set_timeline_time", t)
		forward.append(_opening_visual_state(overlay))
	var deterministic: bool = true
	for index: int in range(samples.size() - 1, -1, -1):
		overlay.call("set_timeline_time", samples[index])
		var state: Dictionary = _opening_visual_state(overlay)
		if state != forward[index]:
			deterministic = false
			var diff_keys: Array[String] = []
			for diff_key: String in state:
				if state[diff_key] != forward[index].get(diff_key):
					diff_keys.append("%s: fwd=%s rev=%s" % [diff_key, str(forward[index].get(diff_key)), str(state[diff_key])])
			_expect(false, "开场时间轴倒拖确定性 %.1fs %s" % [samples[index], " | ".join(diff_keys)])
	_expect(deterministic, "开场第一至三幕19个时间点正放/倒拖状态完全一致")
	_frontend_group_result("OPENING 04/08 第三幕：牛奶杯、伸手、Match Cut与零黑边", before)

	# --- 05/08 第四幕：递杯与父母 4 轮 7 页自动对白 ---
	before = failures.size()
	overlay.call("set_timeline_time", 39.5)
	_expect(String(overlay.call("get_phase_name")) == "ACT4_PARENTS_DIALOGUE" and int(overlay.call("get_dialogue_turn_index")) == 0, "39.5s 自动进入父母对话第一轮")
	_expect(player.position.is_equal_approx(talk_pos) and not bool(player.get("is_carrying_opening_cup")), "走到饭桌前(1880,1098)递杯并解除端杯模式")
	if cup_prop != null:
		_expect(not cup_prop.visible, "递杯后胸前牛奶杯挂件隐藏")
	var toast: Control = _opening_node(overlay, "CupHandoffToast") as Control
	var toast_icon: TextureRect = _opening_node(toast, "CupToastIcon") as TextureRect
	_expect(toast.visible and _opening_has_label(toast, String(cfg.get("cup_handoff_toast", ""))) and toast_icon != null and toast_icon.texture.resource_path == String(assets["ui_milk_cup_unwashed"]), "递杯手账提示条绑定正式 item_milk_cup_unwashed 图标")
	var turns: Array = config_mgr.get("demo_dialogues").get("opening_cutscene", [])
	var expected_pages: Array[String] = []
	for turn_data: Variant in turns:
		for line: Variant in (turn_data as Dictionary).get("pages", []):
			expected_pages.append(String(line))
	_expect(turns.size() == 4 and expected_pages.size() == 7, "开场对白 4 个发言轮次共 7 页")
	_expect(String((turns[2] as Dictionary).get("speaker_id", "")) == "heyigang" and String((turns[2] as Dictionary).get("speaker_name", "")) == "何一刚", "第3轮为父亲何一刚 heyigang")
	_expect(String((turns[0] as Dictionary).get("speaker_name", "")) == "郑秀秀" and String((turns[1] as Dictionary).get("speaker_name", "")) == "何智勇", "第1/2轮为母亲郑秀秀与何智勇")
	var all_text: String = "".join(expected_pages)
	_expect(all_text.contains("五十") and all_text.contains("赚钱有多不容易") and all_text.contains("自己动手去挣"), "对白涵盖想买磁带、拒绝白给与讲述赚钱不易")
	overlay.call("set_timeline_time", 55.4)
	_expect(father.position == Vector2(1560, 1096) and father.get_node("AnimatedAvatar").animation == "idle" and not father.get_node("AnimatedAvatar").flip_h and father.get_node("AnimatedAvatar").is_playing(), "第四幕对白等待期间面朝右实时idle微动")
	var shown_pages: Array[String] = _opening_play_dialogue(overlay, turns, true)
	_expect(shown_pages == expected_pages, "临时对白开启时逐页显示全部 7 页且一字不差（实际 %d 页）" % shown_pages.size())
	_expect(String(overlay.call("get_phase_name")) == "ACT5_QUEST_HANDOFF" and is_equal_approx(float(overlay.call("get_timeline_time")), 55.5), "对白结束平滑回调进入第五幕 55.5s")
	_heyigang_check_act5(overlay, father, world)
	_frontend_group_result("OPENING 05/08 第四幕：递杯与父母自动对话", before)

	# --- 06/08 第五幕：主线横幅、HUD 激活与无缝移交 D1_1 ---
	before = failures.size()
	overlay.call("set_timeline_time", 57.0)
	var banner: Control = _opening_node(overlay, "MainQuestBannerRoot") as Control
	_expect(banner.visible and banner.modulate.a >= 0.99 and banner.position == Vector2(360, 168) and banner.size == Vector2(1200, 160), "57.0s 主线横幅落位 Rect2(360,168,1200,160)")
	_expect(_opening_has_label(banner, String(cfg.get("quest_banner_title", ""))) and _opening_has_label(banner, String(cfg.get("quest_banner_desc", ""))), "主线横幅标题与 50.00 元目标描述由引擎文字渲染")
	var banner_art: NinePatchRect = _opening_node(banner, "MainQuestBannerArt") as NinePatchRect
	_expect(banner_art != null and banner_art.texture != null and banner_art.texture.resource_path == String(assets["ui_quest_banner"]), "主线横幅绑定正式 ui_main_quest_banner 九宫格底板")
	_expect(hud.modulate.a >= 0.99, "第五幕MainHUD淡入完成")
	_expect(father.position.x < 1560.0 and father.position.x > 1020.0 and mother.position.is_equal_approx(Vector2(2100.0, 1096.0)), "父亲归位途中、母亲已回到(2100,1096)")
	_expect(_opening_camera_in_bounds(camera), "第五幕相机拉回途中零黑边")
	overlay.call("set_timeline_time", 59.5)
	var stamp: Control = main_scene.get_node("TransitionLayer/LocationStamp") as Control
	_expect(String(overlay.call("get_current_shot_id")) == "SHOT_15" and not banner.visible and stamp.visible, "59.5s 横幅收起并浮现地点印记")
	var stamp_label: Label = stamp.get_node_or_null("LocationStampLabel") as Label
	_expect(stamp_label != null and stamp_label.text.contains(String(config_mgr.call("get_slot_label", 1))), "地点印记含 D1 第1时段标签")
	overlay.call("set_timeline_time", 60.5)
	var full_snapshot: Dictionary = _opening_final_snapshot()
	_heyigang_check_handoff(world)
	_expect(not bool(full_snapshot["overlay_alive"]) and not bool(full_snapshot["modal"]), "60.5s 开场覆层移除且无模态")
	_expect(full_snapshot["player"] == talk_pos.round() and not bool(full_snapshot["carrying"]) and not bool(full_snapshot["cup_prop_visible"]), "主角落位(1880,1098)并解除端杯")
	_expect(full_snapshot["father"] == Vector2(1020, 1096) and full_snapshot["mother"] == Vector2(2100, 1096), "父母归位常驻坐标(1020,1096)/(2100,1096)")
	_expect(full_snapshot["camera_position"] == Vector2(1872, 648) and is_equal_approx(float(full_snapshot["camera_zoom"]), 0.8333) and not bool(full_snapshot["closeup"]), "相机精确复原 pos=(1872,648) zoom=0.833333 并恢复跟随")
	_expect(bool(full_snapshot["played"]) and not bool(full_snapshot["pending"]) and full_snapshot["current_scene"] == "S2", "存档标记 opening_cutscene_played/pending=false/current_scene=S2")
	_expect(bool(full_snapshot["met_father"]) and bool(full_snapshot["met_mother"]), "何一刚与郑秀秀记入已结识人物")
	_expect(full_snapshot["time_key"] == "D1_1" and int(full_snapshot["free_slots"]) == 49 and is_zero_approx(float(full_snapshot["money"])), "开场不耗格：仍为 D1_1、49 自由格、0.00 元")
	_expect(is_equal_approx(float(full_snapshot["hud_alpha"]), 1.0) and bool(full_snapshot["hud_visible"]), "MainHUD 完全可见")
	var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(isolated_path))
	var disk_flags: Dictionary = (disk as Dictionary).get("run", {}).get("flags", {}) if disk is Dictionary else {}
	_expect(bool(disk_flags.get("opening_cutscene_played", false)) and not bool(disk_flags.get("pending_opening_cutscene", true)), "开场完成标记已原子落盘到隔离存档")
	await process_frame
	await process_frame
	_expect(camera.position.distance_to(Vector2(1872.0, 648.0)) <= 1.0 and player.position.is_equal_approx(talk_pos), "移交后连续2帧相机跟随0像素跳动")
	_expect(not bool(ui_mgr.call("has_modal")) and (main_scene.get_node("TransitionLayer/LocationStamp") as Control) != null, "移交后可自由移动（无模态）")
	await _opening_end_run()
	_frontend_group_result("OPENING 06/08 第五幕：主线横幅与无缝移交", before)

	# --- 07/08 关闭临时对白：字幕隐藏、4 轮正文严格回退「无」 ---
	before = failures.size()
	overlay = _opening_start_run(false)
	_expect(overlay != null, "关闭临时对白时同样触发开场")
	if overlay != null:
		overlay.call("set_timeline_time", 13.0)
		_expect(not (_opening_node(overlay, "OpeningSubtitleLabel") as Label).visible, "关闭临时对白时不显示旁白/歌词字幕")
		overlay.call("set_timeline_time", 39.5)
		var fixed_pages: Array[String] = _opening_play_dialogue(overlay, turns, false)
		_expect(fixed_pages.size() == 4, "原型约束下每轮仅一页「无」，共 4 次确认（实际 %d）" % fixed_pages.size())
		_expect(String(overlay.call("get_phase_name")) == "ACT5_QUEST_HANDOFF", "原型约束对白结束后同样进入第五幕")
		overlay.call("skip_to_handoff")
		var fixed_snapshot: Dictionary = _opening_final_snapshot()
		_expect(fixed_snapshot == full_snapshot, "原型约束分支移交终态与完整播放一致")
	await _opening_end_run()
	_frontend_group_result("OPENING 07/08 对白原型硬约束回退", before)

	# --- 08/08 第一幕 t=4.0s 长按跳过与完整播放终态一致 ---
	before = failures.size()
	overlay = _opening_start_run(true)
	_expect(overlay != null, "跳过测试重新触发开场")
	if overlay != null:
		overlay.call("set_timeline_time", 4.0)
		_expect(String(overlay.call("get_current_shot_id")) == "SHOT_02", "跳过前处于第一幕 SHOT_02 (4.0s)")
		var press: InputEventKey = InputEventKey.new()
		press.keycode = KEY_SPACE
		press.physical_keycode = KEY_SPACE
		press.pressed = true
		Input.parse_input_event(press)
		await process_frame
		overlay.call("_update_skip_hold", 0.3)
		_expect(_opening_overlay() == overlay and is_equal_approx(float(overlay.call("get_timeline_time")), 4.0), "短按 0.3s 不足 0.6s 不触发跳过")
		overlay.call("_update_skip_hold", 0.35)
		_expect(_opening_overlay() == null, "长按 Space 累计 ≥0.6s 触发跳过")
		var release: InputEventKey = press.duplicate() as InputEventKey
		release.pressed = false
		Input.parse_input_event(release)
		await process_frame
		if _opening_overlay() != null:
			_opening_overlay().call("skip_to_handoff")
		var skip_snapshot: Dictionary = _opening_final_snapshot()
		_heyigang_check_handoff(main_scene.get("current_world") as Node2D)
		_expect(skip_snapshot == full_snapshot, "4.0s 跳过后世界坐标、NPC归位、相机、存档标记与完整播放100%%一致 %s" % str(skip_snapshot))
	await _opening_end_run()
	_frontend_group_result("OPENING 08/08 长按跳过一致性", before)

	config_mgr.call("clear_demo_mode_override")
	if demo_day_guard != null:
		demo_day_guard.call("clear_lock_override")
	save_mgr.call("restart_loop", "smoke_opening_ready")
	save_mgr.set("autosave_enabled", previous_autosave)
	_expect(FileAccess.get_sha256("res://data/config.json") == config_hash and save_mgr.get("storage_path") == isolated_path, "开场专项未写回config.json且始终隔离存档")
	_expect(save_mgr.get("storage_path") == "res://tests/.runtime/smoke_loop.json", "开场专项全程未改写玩家 user:// 存档")
	if failures.size() == failure_start:
		print("[SMOKE] 开场动画专项：%d ASSERTIONS PASSED（8组）" % (assertion_count - assertion_start))
	else:
		print("[SMOKE] 开场动画专项：FAILED COUNT = %d / %d" % [failures.size() - failure_start, assertion_count - assertion_start])


# CodexPlan/25: independent settings storage, real viewport input and asset fallback.
func _settings_escape(echo: bool = false) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	event.echo = echo
	root.push_input(event)
	event = event.duplicate() as InputEventKey
	event.pressed = false
	event.echo = false
	root.push_input(event)
	await process_frame
	await process_frame


func _settings_start_main() -> void:
	ui_mgr.call("close_all")
	ui_mgr.set("main", null)
	config_mgr.call("set_demo_mode_override", false)
	save_mgr.call("reset_all_save")
	main_scene = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate()
	root.add_child(main_scene)
	current_scene = main_scene
	await process_frame
	await process_frame


func _settings_button(page: Node, node_name: String) -> Button:
	return page.find_child(node_name, true, false) as Button


func _test_system_settings_panel() -> void:
	print("[SMOKE] 局内 Esc 系统设置专项（8组）")
	var first_assertion: int = assertion_count
	var first_failure: int = failures.size()
	var path: String = "res://tests/.runtime/smoke_system_settings.json"
	var cfg: Dictionary = config_mgr.call("get_section", "system_settings")
	var assets: Dictionary = cfg.get("assets", {})
	var previous: Dictionary = settings_mgr.call("get_snapshot")
	var previous_autosave: bool = bool(settings_mgr.get("autosave_enabled"))
	settings_mgr.set("storage_path", path)
	settings_mgr.set("autosave_enabled", true)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var before: int = failures.size()
	_expect(settings_mgr != null and not cfg.is_empty(), "SystemSettings单例与配置已挂载")
	_expect(AudioServer.get_bus_index("Master") == 0, "Master是第0总线")
	var sfx_index: int = AudioServer.get_bus_index("SFX")
	_expect(sfx_index >= 1 and AudioServer.get_bus_send(sfx_index) == &"Master", "SFX自动建线并发送至Master")
	_expect(settings_mgr.call("get_sfx_bus_name") == &"SFX", "音效播放器可获取SFX总线")
	settings_mgr.call("set_master_volume", -1.0)
	settings_mgr.call("set_sfx_volume", 2.0)
	_expect(is_zero_approx(float(settings_mgr.call("get_master_volume"))) and is_equal_approx(float(settings_mgr.call("get_sfx_volume")), 1.0), "音量钳制到0..1")
	_frontend_group_result("SETTINGS 01/08 配置与音频总线", before)

	before = failures.size()
	await _settings_start_main()
	_expect(bool(ui_mgr.call("can_open_system_settings")) and not bool(ui_mgr.call("has_modal")), "Main自由态可打开设置")
	await _settings_escape(true)
	_expect(not bool(ui_mgr.call("has_modal")), "长按echo不打开设置")
	await _settings_escape()
	var page: Control = ui_mgr.get("overlay_stack").back() as Control
	_expect(page != null and page.name == "SystemSettingsOverlay", "Viewport Esc真实输入打开设置")
	_expect(not bool(ui_mgr.call("can_open_system_settings")) and ui_mgr.call("open_system_settings") == null, "已有设置不重复入栈")
	await _settings_escape()
	_expect(not bool(ui_mgr.call("has_modal")), "再次Esc关闭设置且不重开")
	var fade: ColorRect = main_scene.get_node("TransitionLayer/FadeRect") as ColorRect
	fade.color.a = 0.6
	await _settings_escape()
	_expect(not bool(ui_mgr.call("has_modal")), "转场遮挡期间Esc不开设置")
	fade.color.a = 0.0
	time_sys.set("settlement_reached", true)
	_expect(not bool(ui_mgr.call("can_open_system_settings")), "结算态禁止打开设置")
	time_sys.set("settlement_reached", false)
	_frontend_group_result("SETTINGS 02/08 Esc呼出关闭与门禁", before)

	before = failures.size()
	ui_mgr.call("open_diary")
	await _settings_escape()
	_expect(not bool(ui_mgr.call("has_modal")), "Esc只关闭NotebookHub，不误打开设置")
	ui_mgr.call("show_dialogue_overlay", "he_zhiyong", "何智勇")
	var dialogue: Control = ui_mgr.get("overlay_stack").back() as Control
	await _settings_escape()
	_expect(bool(ui_mgr.call("has_modal")) and ui_mgr.get("overlay_stack").back() == dialogue and dialogue.name == "DialogueOverlay", "对话confirm拦截Esc")
	ui_mgr.call("close_all")
	# Use the actual mandatory scenes; no replacement test-only overlay scripts.
	var opening: Control = ui_mgr.call("show_opening_cutscene") as Control
	opening.set_process(false)
	await _settings_escape()
	_expect(ui_mgr.get("overlay_stack").back() == opening, "OpeningCutsceneOverlay强制模态拦截Esc")
	ui_mgr.call("close_all")
	ui_mgr.call("show_settlement")
	var ending: Control = ui_mgr.get("overlay_stack").back() as Control
	await _settings_escape()
	_expect(ui_mgr.get("overlay_stack").back() == ending and ending.name == "LoopEndOverlay", "LoopEndOverlay强制模态拦截Esc")
	await _opening_end_run()
	var startup: Control = (load("res://scenes/main/StartupScreen.tscn") as PackedScene).instantiate() as Control
	root.add_child(startup)
	(startup.get("_intro_tween") as Tween).kill()
	startup.call("_enter_menu")
	await _settings_escape()
	_expect(ui_mgr.get("main") == null and not bool(ui_mgr.call("has_modal")), "标题界面Esc不打开局内设置")
	var startup_settings_btn: Button = startup.get_node_or_null("MenuLayer/MenuContainer/SettingsButton") as Button
	_expect(startup_settings_btn != null and startup_settings_btn.text == String(config_mgr.call("get_section", "startup")["menu"]["settings"]), "开始界面主菜单挂载系统设置按钮")
	startup_settings_btn.pressed.emit()
	await process_frame
	var startup_settings_page: Control = startup.get_node_or_null("ModalLayer/SystemSettingsOverlay") as Control
	_expect(startup.get_node("ModalLayer").visible and startup_settings_page != null and not bool(ui_mgr.call("has_modal")), "开始界面设置沿用SystemSettingsOverlay并挂载至本地ModalLayer")
	_expect(_settings_button(startup_settings_page, "NavResumeButton").text == String(cfg["texts"]["nav_resume_startup"]), "开始界面设置返回按钮显示返回标题")
	_expect(not _settings_button(startup_settings_page, "NavReturnTitleButton").visible and not _settings_button(startup_settings_page, "NavQuitGameButton").visible, "开始界面设置隐藏回到开始与退出游戏按钮")
	var startup_load_btn: Button = _settings_button(startup_settings_page, "NavLoadButton")
	_expect(startup_load_btn.get_node(startup_load_btn.focus_neighbor_bottom).name == "NavResumeButton", "开始界面设置键盘焦点跳过隐藏项直连返回标题")
	(startup_settings_page.find_child("MasterSlider", true, false) as HSlider).value = 60.0
	_expect(absf(AudioServer.get_bus_volume_db(0) - linear_to_db(0.6)) < 0.001, "开始界面设置滑条实时调节主音量")
	_settings_button(startup_settings_page, "TabDisplayButton").pressed.emit()
	_settings_button(startup_settings_page, "FullscreenModeButton").pressed.emit()
	_expect(settings_mgr.call("get_window_mode") == "fullscreen", "开始界面设置实时切换全屏状态")
	_settings_button(startup_settings_page, "WindowedModeButton").pressed.emit()
	var startup_loop_hash: String = FileAccess.get_sha256(String(save_mgr.get("storage_path")))
	_settings_button(startup_settings_page, "NavSaveButton").pressed.emit()
	await process_frame
	_expect(startup_settings_page.has_node("CluePromptBanner") and (ui_mgr.get("notice") as Label).text.contains("暂未开放") and FileAccess.get_sha256(String(save_mgr.get("storage_path"))) == startup_loop_hash, "开始界面设置点击存档弹本地暂未开放提示且零改动存档")
	_settings_button(startup_settings_page, "NavResumeButton").pressed.emit()
	await process_frame
	_expect(not startup.get_node("ModalLayer").visible and not startup_settings_btn.disabled, "返回标题按钮关闭开始界面设置并恢复菜单")
	startup_settings_btn.pressed.emit()
	await process_frame
	startup_settings_page = startup.get_node("ModalLayer/SystemSettingsOverlay") as Control
	_settings_button(startup_settings_page, "CloseButton").pressed.emit()
	await process_frame
	_expect(not startup.get_node("ModalLayer").visible, "右上关闭按钮关闭开始界面设置")
	startup_settings_btn.pressed.emit()
	await process_frame
	await _settings_escape()
	_expect(not startup.get_node("ModalLayer").visible and not bool(ui_mgr.call("has_modal")), "开始界面设置支持Esc关闭且不污染局内弹窗栈")
	startup.queue_free()
	await process_frame
	await _settings_start_main()
	_frontend_group_result("SETTINGS 03/08 模态优先级与Startup设置复用", before)

	before = failures.size()
	page = ui_mgr.call("open_system_settings") as Control
	for node_name: String in ["NavSettingsButton", "NavSaveButton", "NavLoadButton", "NavReturnTitleButton", "NavQuitGameButton", "NavResumeButton", "CloseButton", "PrimaryNavColumn", "SecondaryTabBar"]:
		_expect(page.find_child(node_name, true, false) != null, "设置节点契约 " + node_name)
	_expect(page.find_child("PanelTitleLabel", true, false) == null, "设置面板左上角不显示系统设置标题字样")
	var return_title_btn: Button = _settings_button(page, "NavReturnTitleButton")
	var quit_game_btn: Button = _settings_button(page, "NavQuitGameButton")
	_expect(return_title_btn.visible and return_title_btn.text == String(cfg["texts"]["nav_return_title"]), "局内设置显示回到开始按钮")
	_expect(quit_game_btn.visible and quit_game_btn.text == String(cfg["texts"]["nav_quit"]), "局内设置显示退出游戏按钮")
	var loop_hash: String = FileAccess.get_sha256(String(save_mgr.get("storage_path")))
	var run_before: Dictionary = (save_mgr.get("run_data") as Dictionary).duplicate(true)
	var persistent_before: Dictionary = (save_mgr.get("persistent_data") as Dictionary).duplicate(true)
	for button_name: String in ["NavSaveButton", "NavLoadButton"]:
		_settings_button(page, button_name).pressed.emit()
		await process_frame
		var banner: Control = ui_mgr.get("notice_banner") as Control
		_expect(banner != null and banner.name == "CluePromptBanner" and (ui_mgr.get("notice") as Label).text.contains("暂未开放"), button_name + "仅显示暂未开放Toast")
		_expect(FileAccess.get_sha256(String(save_mgr.get("storage_path"))) == loop_hash and save_mgr.get("run_data") == run_before and save_mgr.get("persistent_data") == persistent_before, button_name + "不读写存档、不改变内存状态")
	var nav_style: StyleBoxTexture = _settings_button(page, "NavSettingsButton").get_theme_stylebox("normal") as StyleBoxTexture
	_expect(nav_style != null and nav_style.texture.resource_path.ends_with("btn_metal_plate_hd.png"), "一级功能键复用高清铜铭牌")
	var nav: Button = _settings_button(page, "NavSettingsButton")
	var load_btn: Button = _settings_button(page, "NavLoadButton")
	_expect(nav.get_node(nav.focus_neighbor_top).name == "NavResumeButton" and nav.get_node(nav.focus_neighbor_bottom).name == "NavSaveButton", "一级键盘焦点上下循环")
	_expect(load_btn.get_node(load_btn.focus_neighbor_bottom).name == "NavReturnTitleButton" and return_title_btn.get_node(return_title_btn.focus_neighbor_bottom).name == "NavQuitGameButton" and quit_game_btn.get_node(quit_game_btn.focus_neighbor_bottom).name == "NavResumeButton", "局内新增回到开始与退出游戏键盘焦点串联")
	var quit_hits: Array = [0, 0]
	var on_quit_requested: Callable = func() -> void: quit_hits[1] = int(quit_hits[1]) + 1
	ui_mgr.connect("quit_requested", on_quit_requested)
	ui_mgr.set("quit_interceptor", func() -> void: quit_hits[0] = int(quit_hits[0]) + 1)
	quit_game_btn.pressed.emit()
	ui_mgr.set("quit_interceptor", Callable())
	ui_mgr.disconnect("quit_requested", on_quit_requested)
	_expect(int(quit_hits[0]) == 1 and int(quit_hits[1]) == 1, "局内退出游戏按钮触发退出请求")
	_expect(FileAccess.get_sha256(String(save_mgr.get("storage_path"))) == loop_hash, "退出游戏按钮不读写循环存档")
	return_title_btn.pressed.emit()
	await process_frame
	await process_frame
	_expect(current_scene != null and current_scene.scene_file_path == "res://scenes/main/StartupScreen.tscn", "局内回到开始按钮实际切到 StartupScreen")
	_expect(ui_mgr.get("main") == null and not bool(ui_mgr.call("has_modal")), "回到开始后清理 Main 绑定与模态栈")
	if current_scene != null and is_instance_valid(current_scene):
		current_scene.queue_free()
		current_scene = null
	await process_frame
	await _settings_start_main()
	page = ui_mgr.call("open_system_settings") as Control
	_frontend_group_result("SETTINGS 04/08 一级功能与存读档零接入", before)

	before = failures.size()
	var audio: Control = page.find_child("AudioSubPanel", true, false) as Control
	var display: Control = page.find_child("DisplaySubPanel", true, false) as Control
	_expect(page.get("current_subtab") == "audio" and audio.visible and not display.visible, "默认音量次级页")
	var master_slider: HSlider = page.find_child("MasterSlider", true, false) as HSlider
	var sfx_slider: HSlider = page.find_child("SfxSlider", true, false) as HSlider
	master_slider.value = 50.0
	sfx_slider.value = 25.0
	_expect(absf(AudioServer.get_bus_volume_db(0) - linear_to_db(0.5)) < 0.001 and absf(AudioServer.get_bus_volume_db(sfx_index) - linear_to_db(0.25)) < 0.001, "双音量滑条实时换算总线dB")
	_expect((page.find_child("MasterValueLabel", true, false) as Label).text == "50%" and (page.find_child("SfxValueLabel", true, false) as Label).text == "25%", "双音量百分比同步")
	_expect(is_equal_approx((page.find_child("MasterFillClip", true, false) as Control).size.x, 162.0), "裁剪填充随音量变化")
	master_slider.value = 0.0
	sfx_slider.value = 0.0
	_expect(AudioServer.is_bus_mute(0) and AudioServer.is_bus_mute(sfx_index), "0%分别静音Master与SFX")
	_settings_button(page, "MasterPlusButton").pressed.emit()
	_expect(is_equal_approx(float(settings_mgr.call("get_master_volume")), 0.05) and not AudioServer.is_bus_mute(0), "+键恢复5%并解除静音")
	_expect((page.find_child("MasterValueLabel", true, false) as Label).text == "5%", "步进百分比更新")
	_settings_button(page, "MasterMinusButton").pressed.emit()
	_expect(AudioServer.is_bus_mute(0), "减号步进回零静音")
	_settings_button(page, "MasterPlusButton").pressed.emit()
	_frontend_group_result("SETTINGS 05/08 音量滑条、步进与静音", before)

	before = failures.size()
	_settings_button(page, "TabDisplayButton").pressed.emit()
	_expect(display.visible and not audio.visible and page.get("current_subtab") == "display", "画面页签切换与内容互斥")
	_settings_button(page, "FullscreenModeButton").pressed.emit()
	var full_indicator: TextureRect = _settings_button(page, "FullscreenModeButton").get_node("ModeIndicator") as TextureRect
	_expect(settings_mgr.call("get_window_mode") == "fullscreen" and bool(full_indicator.get_meta("active")) and full_indicator.texture.resource_path == String(assets["toggle_on"]), "全屏模式状态与铜拨片开启态同步")
	_settings_button(page, "WindowedModeButton").pressed.emit()
	_expect(settings_mgr.call("get_window_mode") == "windowed" and not bool(full_indicator.get_meta("active")) and full_indicator.texture.resource_path == String(assets["toggle_off"]), "窗口模式切回，无头不调用硬件API")
	_frontend_group_result("SETTINGS 06/08 画面模式切换", before)

	before = failures.size()
	_settings_button(page,"HighButton").pressed.emit()
	_settings_button(page,"ReducedButton").pressed.emit()
	_expect(settings_mgr.get_lighting_quality()=="high" and settings_mgr.get_reduce_flicker(),"SETTINGS 光影与减闪独立切换")
	settings_mgr.set_lighting_quality("low",false)
	settings_mgr.set_reduce_flicker(false,false)
	settings_mgr.load_settings()
	_expect(settings_mgr.get_lighting_quality()=="high" and settings_mgr.get_reduce_flicker(),"SETTINGS 光影与减闪持久化")
	_settings_button(page,"MediumButton").pressed.emit()
	_settings_button(page,"StandardButton").pressed.emit()
	var expected: Dictionary = settings_mgr.call("get_snapshot")
	_expect(FileAccess.file_exists(path), "独立设置文件已生成")
	var stored: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_expect(stored is Dictionary and int(stored.get("version", 0)) == 1 and is_equal_approx(float(stored.get("master_volume", -1)), float(expected["master_volume"])) and is_equal_approx(float(stored.get("sfx_volume", -1)), float(expected["sfx_volume"])) and stored.get("window_mode", "") == expected["window_mode"] and not FileAccess.file_exists(path + ".tmp"), "原子落盘字段正确且无残留tmp")
	settings_mgr.call("set_master_volume", 0.9, false)
	settings_mgr.call("set_sfx_volume", 0.8, false)
	settings_mgr.call("set_window_mode", "fullscreen", false)
	settings_mgr.call("load_settings")
	_expect(settings_mgr.call("get_snapshot") == expected, "重新读取恢复设置且不写回文件")
	var settings_hash: String = FileAccess.get_sha256(path)
	await _opening_end_run()
	save_mgr.call("restart_loop", "settings_persistence_check")
	_expect(settings_mgr.call("get_snapshot") == expected and FileAccess.get_sha256(path) == settings_hash, "周目重启保留独立设置")
	save_mgr.call("reset_all_save")
	_expect(settings_mgr.call("get_snapshot") == expected and FileAccess.get_sha256(path) == settings_hash, "清档不重置独立设置")
	_expect(save_mgr.get("storage_path") == "res://tests/.runtime/smoke_loop.json", "玩家真实循环存档零污染")
	_expect(FileAccess.file_exists("user://system_settings.json") == settings_user_exists and (not settings_user_exists or FileAccess.get_sha256("user://system_settings.json") == settings_user_sha), "玩家真实设置文件零污染")
	_frontend_group_result("SETTINGS 07/08 独立持久化与跨周目保留", before)

	before = failures.size()
	for key: String in ["board_bg", "confirm_modal_bg"]:
		var resource_path: String = String(assets[key])
		if ResourceLoader.exists(resource_path):
			var texture: Texture2D = load(resource_path) as Texture2D
			var expected_size: Vector2 = Vector2(1360, 820) if key == "board_bg" else Vector2(1040, 610)
			_expect(texture != null and texture.get_size() == expected_size and texture.get_image().get_format() == Image.FORMAT_RGBA8, "新底板尺寸与RGBA8通道 " + key)
			var source_png: String = "res://设置界面/成品/ui/system_settings/" + resource_path.get_file()
			if FileAccess.file_exists(source_png):
				_expect(FileAccess.get_sha256(resource_path) == FileAccess.get_sha256(source_png), "仅复制PNG本体且SHA256一致 " + key)
	await _settings_start_main()
	page = ui_mgr.call("open_system_settings", "display") as Control
	_expect(bool(page.get("uses_formal_background")) == ResourceLoader.exists(String(assets["board_bg"])) and page.get("current_subtab") == "display", "新背景优先加载，支持指定次级页")
	_settings_button(page, "NavResumeButton").pressed.emit()
	_expect(not bool(ui_mgr.call("has_modal")), "返回游戏按钮关闭设置")
	await process_frame
	config_mgr.get("config_data")["system_settings"]["assets"]["board_bg"] = "res://assets/ui/system_settings/not_installed.png"
	page = ui_mgr.call("open_system_settings") as Control
	_expect(not bool(page.get("uses_formal_background")) and _opening_has_texture(page, "liner_diary_ruled_spread"), "背景缺失无错误回退高清夹板与内衬")
	var fallback_art: NinePatchRect = page.find_child("BoardArt", true, false) as NinePatchRect
	_expect(fallback_art != null and fallback_art.texture.resource_path == String(assets["fallback_board_bg"]), "回退仍使用正式高清panel_clipboard_popup")
	_settings_button(page, "CloseButton").pressed.emit()
	_expect(not bool(ui_mgr.call("has_modal")), "右上关闭按钮关闭设置")
	config_mgr.get("config_data")["system_settings"] = cfg.duplicate(true)
	await _opening_end_run()
	startup = (load("res://scenes/main/StartupScreen.tscn") as PackedScene).instantiate() as Control
	root.add_child(startup)
	(startup.get("_intro_tween") as Tween).kill()
	startup.call("_enter_menu")
	startup.call("_request_new_game")
	var confirm: Control = startup.get_node("ModalLayer/ConfirmResetModal") as Control
	_expect(confirm.has_node("WarningLabel") and confirm.has_node("ConfirmButton") and confirm.has_node("CancelButton"), "启动确认框节点契约保持不变")
	if ResourceLoader.exists(String(assets["confirm_modal_bg"])):
		_expect((confirm.get_node("ConfirmPopupArt") as TextureRect).texture.resource_path == String(assets["confirm_modal_bg"]), "启动确认框优先加载1:1新底板")
	startup.call("_close_modal")
	await process_frame
	config_mgr.get("config_data")["system_settings"]["assets"]["confirm_modal_bg"] = "res://assets/ui/system_settings/not_installed.png"
	startup.call("_request_new_game")
	confirm = startup.get_node("ModalLayer/ConfirmResetModal") as Control
	_expect((confirm.get_node("ConfirmPopupArt") as NinePatchRect).texture.resource_path.ends_with("panel_clipboard_popup.png"), "启动确认框缺新图时回退高清popup_panel")
	startup.queue_free()
	await process_frame
	config_mgr.get("config_data")["system_settings"] = cfg
	_expect(FileAccess.get_file_as_bytes("res://设置界面/.gdignore").is_empty(), "设置生产目录gdignore保持0字节")
	_frontend_group_result("SETTINGS 08/08 正式背景与双态回退", before)

	settings_mgr.set("autosave_enabled", false)
	settings_mgr.call("set_master_volume", float(previous["master_volume"]), false)
	settings_mgr.call("set_sfx_volume", float(previous["sfx_volume"]), false)
	settings_mgr.call("set_window_mode", String(previous["window_mode"]), false)
	settings_mgr.set("autosave_enabled", previous_autosave)
	settings_mgr.set("storage_path", "user://system_settings.json")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	config_mgr.call("clear_demo_mode_override")
	print("[SMOKE] 系统设置专项：%d ASSERTIONS %s（8组）" % [assertion_count - first_assertion, "PASSED" if failures.size() == first_failure else "FAILED"])


func _secondhand_verify_boundary(path: String, integration: bool) -> void:
	_expect(FileAccess.file_exists(path), "二手店只读基线存在 " + path)
	if not FileAccess.file_exists(path):
		return
	var baseline: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var locked: Dictionary = baseline.get("hash_locked_files", {})
	_expect(not locked.is_empty(), "二手店只读基线非空 " + path)
	if not integration:
		_expect(locked.size() == 625, "开场历史锁仍为625个文件，未重建基线")
	var authorized: PackedStringArray = [
		"data/config.json", "data/demo_dialogues.json", "scripts/autoload/GameConfig.gd",
		"scripts/autoload/TaskManager.gd", "scripts/autoload/UIManager.gd",
		"scripts/ui/DialogueOverlay.gd", "scripts/world/WorldSceneBase.gd", "tests/smoke_test.gd",
	]
	# Plan 29 explicitly revises these engineering files only. Both art manifests stay locked.
	authorized.append_array([
		"scripts/entities/GroundContactShadow.gd",
		"scripts/entities/InteractHotspot.gd",
		"scripts/entities/NpcAnchor.gd",
		"scripts/entities/PlayerZhiyong.gd",
		"scripts/main/StartupScreen.gd",
		"scripts/ui/ClueDeductionPanel.gd",
		"scripts/ui/ClueGalleryPanel.gd",
		"scripts/ui/ItemInspectOverlay.gd",
		"scripts/ui/MainHUD.gd",
		"scripts/ui/NotebookHub.gd",
		"scripts/ui/NpcSandboxPanel.gd",
		"scripts/ui/OpeningCutsceneOverlay.gd",
		"scripts/ui/TaskBookPanel.gd",
		"scripts/world/WorldVisualRig.gd",
		"scripts/world/WorldWeatherRig.gd",
		"shaders/avatar_circle_feather.gdshader",
		"shaders/clue_blood_stage.gdshader",
		"shaders/portrait_edge_blend.gdshader",
		"shaders/world_puddle_ripple.gdshader",
	])
	# Plan 40 Step 5: settings integration only, no asset exemptions.
	var lighting_scripts := {
		"scripts/autoload/SystemSettings.gd": "a125288215e6b21fc399b9c2bcd54d07d40bedd68c7d3402d04d8c97d9a44e28",
		"scripts/ui/SystemSettingsOverlay.gd": "986463b0a698074de35cba4e5a7aee0310b0961a2eb8844374ccf481e55b317d"
	}
	# Plan 35 requires changes to these older locked scripts. Pin their integrated bytes.
	var chase_scripts := {
		"scripts/main/Main.gd": "ac3db4589dd86701aa4f3f37844930bed244036a56bc62417012e98df79f3b16",
		"scripts/ui/LoopEndOverlay.gd": "63281d1d7325fbc91d5e21335b38f64576b74c018aca740cf17184aba303f5e9",
		"scripts/ui/DemoDeathTransitionOverlay.gd": "e9352d7fa3cabc415e5e429c3f59c6c8d94bd92ab5c0e489070c874d9d1fa724",
	}
	for relative: String in locked:
		if integration and lighting_scripts.has(relative):
			_expect(FileAccess.get_sha256("res://" + relative) == lighting_scripts[relative], "Plan 40 画面设置集成脚本 " + relative)
			continue
		if integration and chase_scripts.has(relative):
			_expect(FileAccess.get_sha256("res://" + relative) == chase_scripts[relative], "Plan 35 集成脚本 " + relative)
			continue
		# The art-stage baseline also froze engine sources and disposable smoke outputs.
		# Only the explicitly authorized integration files are exempt; npcs.json is locked.
		if integration and (relative in authorized or relative.begins_with("tests/.runtime/")):
			continue
		var target: String = "res://" + relative
		_expect(FileAccess.file_exists(target) and FileAccess.get_sha256(target) == String(locked[relative]["sha256"]), "二手店历史SHA256零改动 " + relative)


func _secondhand_button(page: Node, text: String) -> Button:
	for node: Node in page.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if button.text == text:
			return button
	return null


func _secondhand_press(page: Node, text: String) -> void:
	var button: Button = _secondhand_button(page, text)
	_expect(button != null, "商店真实菜单按钮存在 " + text)
	if button != null:
		button.pressed.emit()


func _secondhand_hotspot(world: Node, kind: String, key: String = "", value: String = "") -> Node2D:
	for node: Node in world.get_node("Hotspots").get_children():
		var payload: Dictionary = node.get("payload")
		if String(payload.get("kind", "")) == kind and (key.is_empty() or String(payload.get(key, "")) == value):
			return node as Node2D
	return null


func _secondhand_trigger(world: Node, hotspot: Node2D, keyboard: bool = false) -> void:
	_expect(hotspot != null, "可达的二手店动线或调查热区存在")
	if hotspot == null:
		return
	var actor: Node2D = world.get_node("PlayerZhiyong") as Node2D
	actor.position = actor.call("get_interaction_position", hotspot)
	if keyboard:
		var key: InputEventKey = InputEventKey.new()
		key.pressed = true
		key.keycode = KEY_E
		key.physical_keycode = KEY_E
		hotspot.call("_unhandled_input", key)
	else:
		hotspot.call("_trigger_interaction")


func _secondhand_confirm(page: Control) -> void:
	for index: int in range(8):
		if bool(page.get("confirmed")):
			break
		page.call("advance_or_confirm")
	_expect(bool(page.get("confirmed")), "店主对白翻页后仅确认结算一次")


func _check_showcase_placement(stage: Node2D, prop: Sprite2D, keeper: AnimatedSprite2D) -> void:
	var state := String(prop.get_meta("state"))
	var used := Rect2(prop.texture.get_image().get_used_rect())
	var prop_bottom := prop.position.y + (used.end.y - prop.texture.get_height() * 0.5) * prop.scale.y
	_expect(absf(prop_bottom - 768.0) <= 1.0, state + " 陈列有效底缘贴合柜面")
	var keeper_frame := keeper.sprite_frames.get_frame_texture("idle", keeper.frame)
	var keeper_right := keeper.position.x + (keeper.offset.x + keeper_frame.get_width() * 0.5) * keeper.scale.x
	var prop_left := prop.position.x + prop.get_rect().position.x * prop.scale.x
	_expect(prop.position.x >= 1650.0 and prop_left > keeper_right, state + " 陈列位于店主右侧且不重叠")
	var shadow := stage.get_node_or_null("ShowcaseContactShadow") as Sprite2D
	_expect(shadow != null and shadow.is_visible_in_tree() and shadow.texture != null and shadow.z_index == 0 and prop.z_index == 1, state + " 台面接触投影可见且位于陈列下层")
	if shadow != null and shadow.texture != null:
		var size := shadow.texture.get_size() * shadow.scale
		_expect(is_equal_approx(shadow.position.y, 768.0) and absf(shadow.position.x - prop.position.x) <= 2.0 and size.is_equal_approx(Vector2(used.size.x * prop.scale.x * 0.86, 12.0)), state + " 投影贴合台面并随有效宽度缩放")


func _test_secondhand_shop_scene() -> void:
	print("[SMOKE] 日升二手商店专项：独立S8、店主驻场、双态陈列与8组完整回归")
	var first_assertion: int = assertion_count
	var first_failure: int = failures.size()
	var before: int = failures.size()
	var cfg: Dictionary = config_mgr.get("config_data")
	var shop: Dictionary = cfg.get("secondhand_shop", {}).duplicate(true)
	var assets: Dictionary = shop.get("assets", {})
	var original_temp: bool = bool(cfg.get("demo_mode", {}).get("use_temp_dialogues", true))
	var foreground_pattern: String = String(cfg["world_visual"]["foreground"]["textures"]["SecondhandShop"])
	_expect(save_mgr.get("storage_path") == "res://tests/.runtime/smoke_loop.json", "商店专项只使用既有隔离存档")
	_expect(npc_mgr.get("npcs_by_id").size() == 31 and not npc_mgr.get("npcs_by_id").has("shopkeeper_risheng"), "31名案件NPC锁，店主未混入嫌疑人名册")
	_expect(shop.get("shopkeeper_id") == "shopkeeper_risheng" and shop.get("shopkeeper_name") == "日升老板", "店主ID和显示名称独立登记")
	var has_shop_source_dir: bool = DirAccess.dir_exists_absolute("res://二手商店")
	if has_shop_source_dir:
		_expect(FileAccess.file_exists("res://二手商店/.gdignore") and FileAccess.get_file_as_bytes("res://二手商店/.gdignore").is_empty(), "二手商店gdignore存在且0字节")
	if DirAccess.dir_exists_absolute("res://开场动画"):
		_secondhand_verify_boundary("res://开场动画/质检/boundary-before.json", false)
	if has_shop_source_dir:
		_secondhand_verify_boundary("res://二手商店/质检/boundary-before.json", true)
	_frontend_group_result("SHOP 01/08 历史625文件及美术阶段全量只读锁", before)

	before = failures.size()
	var dimensions: Dictionary = {
		"day_bg": Vector2i(3024, 1296), "night_bg": Vector2i(3024, 1296),
		"fg_day": Vector2i(3400, 1296), "fg_night": Vector2i(3400, 1296),
		"showcase_available": Vector2i(640, 320), "showcase_sold": Vector2i(640, 320),
		"shopkeeper_counter_idle": Vector2i(1024, 512), "shopkeeper_bust": Vector2i(1024, 1024),
		"shopkeeper_avatar": Vector2i(256, 256),
	}
	var qa: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://二手商店/质检/secondhand-shop-pixel-checks-ALL.json")) if has_shop_source_dir else {}
	if has_shop_source_dir:
		_expect(bool(qa.get("passed", false)) and int(qa.get("checked_count", 0)) == 9, "9件成品逐像素质检全部通过")
	for key: String in dimensions:
		var path: String = String(assets.get(key, ""))
		_expect(ResourceLoader.exists(path, "Texture2D"), "正式PNG已导入 " + key)
		if not ResourceLoader.exists(path, "Texture2D"):
			continue
		var texture: Texture2D = load(path) as Texture2D
		_expect(texture != null and Vector2i(texture.get_size()) == dimensions[key], "正式PNG精确尺寸 " + key)
		if has_shop_source_dir:
			var source: String = "res://二手商店/成品/" + path.trim_prefix("res://assets/")
			var source_entry: Dictionary = qa.get("assets", {}).get(path.get_file().get_basename(), {})
			_expect(FileAccess.get_sha256(path) == FileAccess.get_sha256(source) and FileAccess.get_sha256(path) == String(source_entry.get("sha256", "")), "成品与迁移PNG、质检SHA256三方一致 " + key)
		_expect(texture.get_image().get_format() == Image.FORMAT_RGBA8, "正式PNG保持RGBA8 " + key)
	_expect(not FileAccess.file_exists("res://assets/scenes/secondhand_shop/atlas_manifest_patch.json"), "未将增量清单合入运行时目录")
	_frontend_group_result("SHOP 02/08 九件正式PNG导入、尺寸与原字节复制", before)

	before = failures.size()
	await _opening_end_run()
	demo_day_guard.call("set_lock_override", false)
	cfg["demo_mode"]["use_temp_dialogues"] = true
	await _settings_start_main()
	_go(1, 2)
	main_scene.call("change_world_scene", "S8")
	await process_frame
	var world: Node2D = main_scene.get("current_world") as Node2D
	_expect(world.get("world_kind") == "SecondhandShop" and cfg["world_scenes"]["S9"] == "TramCrossing", "S8独立加载，第10个物理场景，S9映射保留")
	main_scene.call("show_location_stamp_now", "S8")
	_expect((main_scene.get_node("TransitionLayer/LocationStamp/LocationStampLabel") as Label).text.begins_with("日升二手商店"), "真实地点印记为日升二手商店")
	for node_path: String in ["BackgroundDay", "BackgroundNight", "RainOverlay", "CounterStage/ShopkeeperSprite", "CounterStage/ShowcasePropSprite", "SealOverlay/SealLabel", "WalkableBounds", "Hotspots", "NpcAnchors", "PlayerZhiyong", "SceneCamera"]:
		_expect(world.has_node(node_path), "S8标准节点契约 " + node_path)
	_expect(bool(world.get("uses_formal_day_bg")) and bool(world.get("uses_formal_night_bg")) and bool(world.get("uses_formal_shopkeeper")) and bool(world.get("uses_formal_showcase")), "场景四个正式资产状态均为真")
	_expect((world.get_node("BackgroundDay") as Sprite2D).visible and not (world.get_node("BackgroundNight") as Sprite2D).visible, "D1_2正式日景启用")
	_expect(world.has_node("LightingFXFront/Sunbeam_0") and world.get_node("LightingFXFront/Sunbeam_0").visible and world.get_node("LightingFXFront/SunlitDust").emitting, "日间斜阳光束与浮尘启用")
	_expect(world.get_node("LightingFXFront/LampHalo_lintel_bulb_left").visible, "日间门楣钨丝灯启用")
	_expect(world.has_node("ForegroundParallax/ForegroundSprite") and world.get_node("ForegroundParallax/ForegroundSprite").texture.resource_path == assets["fg_day"], "日间正式视差层装配")
	var actor: Node2D = world.get_node("PlayerZhiyong") as Node2D
	_expect(float(actor.call("get_foot_y")) >= 1078.0 and actor.get("walking_bounds") == Rect2(160, 1102, 2704, 202), "商店可从柜台走到人行道前缘")
	_expect(actor.position == Vector2(640, 1200), "S8默认出生点")
	_expect(not world.get_node("SealOverlay").visible and world.get_node("NpcAnchors").get_child_count() == 0, "商店无道口封条，店主独立于NPC锚点")
	_go(1, 6)
	await process_frame
	_expect(world.get_node("BackgroundNight").visible and not world.get_node("BackgroundDay").visible, "D1_6切换正式夜景")
	for lamp: String in ["lintel_bulb_left", "lintel_bulb_right", "hanging_edison_bulb", "gramophone_lamp"]:
		var halo: Sprite2D = world.get_node("LightingFXFront/LampHalo_" + lamp) as Sprite2D
		_expect(halo.visible and is_equal_approx(float((halo.material as ShaderMaterial).get_shader_parameter("flicker_amount")), 0.05), "夜间钨丝灯与轻微闪烁 " + lamp)
	_expect(not world.get_node("LightingFXFront/Sunbeam_0").visible and world.get_node("ForegroundParallax/ForegroundSprite").texture.resource_path == assets["fg_night"], "夜间关闭阳光并切换夜景视差")
	_expect(world.get_node("CounterStage").modulate.is_equal_approx(Color(1.0, 0.90, 0.76)), "店主与陈列采用夜间暖钨丝调色")
	await _opening_end_run()
	_go(7, 3)
	var packed: PackedScene = load("res://scenes/world/SecondhandShop.tscn") as PackedScene
	var rain_world: Node2D = packed.instantiate() as Node2D
	root.add_child(rain_world)
	await process_frame
	_expect(time_sys.call("get_time_key") == "D7_3" and rain_world.get_node("RainOverlay").visible, "D7_3商店暴雨模式")
	for particle_name: String in ["RainFar", "RainNear", "EaveDrips_0"]:
		var rain: CPUParticles2D = rain_world.get_node("RainOverlay/" + particle_name) as CPUParticles2D
		_expect(rain.visible and rain.emitting, "暴雨雨丝与门楣滴水 " + particle_name)
	_expect(rain_world.get_node("PuddleLayer").visible and rain_world.has_node("PuddleLayer/Puddle_0"), "暴雨积水倒影启用")
	_expect(not rain_world.get_node("LightingFXFront/Sunbeam_0").visible and rain_world.get_node("CounterStage").modulate.b < 1.0, "暴雨关闭日光并联动柜台微冷色")
	rain_world.queue_free()
	await process_frame
	_frontend_group_result("SHOP 03/08 独立场景昼夜、灯光、视差与D7暴雨", before)

	before = failures.size()
	await _settings_start_main()
	config_mgr.call("set_demo_mode_override", true)
	main_scene.call("change_world_scene", "S9")
	await process_frame
	world = main_scene.get("current_world") as Node2D
	var enter: Node2D = _secondhand_hotspot(world, "scene", "scene_id", "S8")
	_expect(enter != null and enter.position == Vector2(2400, 940) and enter.get("payload").get("spawn_point") == "from_tram", "道口原商店热区已成为S8入口")
	_secondhand_trigger(world, enter, true)
	await create_timer(0.5).timeout
	world = main_scene.get("current_world") as Node2D
	_expect(world.get("scene_id") == "S8" and absf(world.get_node("PlayerZhiyong").position.x - 380.0) <= 40.0, "E键从S9进入S8并落在左入口")
	_expect(world.get_node("Hotspots").get_child_count() == 4, "商店生成四个配置化热区")
	_secondhand_trigger(world, _secondhand_hotspot(world, "scene", "scene_id", "S9"))
	await create_timer(0.5).timeout
	world = main_scene.get("current_world") as Node2D
	_expect(world.get("scene_id") == "S9" and absf(world.get_node("PlayerZhiyong").position.x - 2400.0) <= 40.0, "S8左出口返回S9店门口")
	_secondhand_trigger(world, _secondhand_hotspot(world, "scene", "scene_id", "S0"))
	await create_timer(0.5).timeout
	world = main_scene.get("current_world") as Node2D
	_expect(world.get("world_kind") == "StreetResidentialA" and is_equal_approx(world.get_node("PlayerZhiyong").position.x, 2760.0), "S9返回S7所在的A栋商业街口")
	_secondhand_trigger(world, _secondhand_hotspot(world, "location", "scene_id", "S7"))
	var menu: Control = ui_mgr.get("overlay_stack").back() as Control
	_expect(_secondhand_button(menu, "前往轻轨道口") != null, "S7菜单保留独立的S9入口")
	_secondhand_press(menu, "前往日升二手商店")
	await create_timer(0.5).timeout
	world = main_scene.get("current_world") as Node2D
	_expect(world.get("scene_id") == "S8" and is_equal_approx(world.get_node("PlayerZhiyong").position.x, 380.0), "S7服务菜单直达S8 from_street_a")
	main_scene.call("change_world_scene", "S7")
	ui_mgr.call("show_location_menu", "S7")
	_secondhand_press(ui_mgr.get("overlay_stack").back(), "前往轻轨道口")
	await create_timer(0.5).timeout
	_expect(main_scene.get("current_world").get("scene_id") == "S9" and is_equal_approx(main_scene.get("current_world").get_node("PlayerZhiyong").position.x, 280.0), "S7服务菜单直达S9 from_building_a")
	main_scene.call("change_world_scene", "S8")
	await process_frame
	_frontend_group_result("SHOP 04/08 S7、S8、S9真实热区及服务菜单双向动线", before)

	before = failures.size()
	world = main_scene.get("current_world") as Node2D
	var keeper: AnimatedSprite2D = world.get_node("CounterStage/ShopkeeperSprite") as AnimatedSprite2D
	var stage: Node2D = world.get_node("CounterStage") as Node2D
	_expect(not stage.z_as_relative and stage.z_index == -86, "柜台独立绝对绘制层-86")
	_expect(keeper.sprite_frames.get_frame_count("idle") == 4 and keeper.sprite_frames.get_animation_loop("idle") and keeper.is_playing(), "店主4帧idle循环正在播放")
	_expect(is_equal_approx(keeper.scale.x, 0.66), "店主缩放为0.66")
	var forearm_y: float = keeper.position.y + (491.0 - 256.0 + keeper.offset.y) * keeper.scale.y
	_expect(absf(forearm_y - 768.0) <= 2.0, "店主前臂底缘贴合柜台")
	var fps: float = keeper.sprite_frames.get_animation_speed("idle")
	_expect(is_equal_approx(fps, float(shop["layout"]["shopkeeper_fps"])), "店主待机帧率与配置一致")
	var frame0_sec: float = keeper.sprite_frames.get_frame_duration("idle", 0) / fps
	var cycle_sec: float = 0.0
	for column: int in range(4):
		cycle_sec += keeper.sprite_frames.get_frame_duration("idle", column) / fps
		var cell: AtlasTexture = keeper.sprite_frames.get_frame_texture("idle", column) as AtlasTexture
		_expect(cell != null and cell.region == Rect2(column * 256, 0, 256, 512) and cell.atlas.resource_path == assets["shopkeeper_counter_idle"], "店主序列精确4×1切片 " + str(column))
	_expect(cycle_sec >= 4.5, "店主待机循环至少4.5秒")
	_expect(frame0_sec > keeper.sprite_frames.get_frame_duration("idle", 1) / fps, "正面微笑比左望停留更久")
	var changed: Array[int] = [0]
	var on_frame: Callable = func() -> void: changed[0] += 1
	keeper.frame_changed.connect(on_frame)
	await create_timer(frame0_sec + 0.2).timeout
	keeper.frame_changed.disconnect(on_frame)
	_expect(changed[0] >= 1, "驻场动画经过真实时间推进了帧")
	actor = world.get_node("PlayerZhiyong") as Node2D
	var shop_sprite := actor.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var shop_camera := world.get_node("SceneCamera") as Camera2D
	var dof := world.get_node("ForegroundParallax/ForegroundSprite").material as ShaderMaterial
	var street_blur := float(dof.get_shader_parameter("blur_px"))
	_expect(is_equal_approx(shop_camera.zoom.x, 0.833333) and is_equal_approx(street_blur, 0.6), "外街保持基础镜头与轻微柔焦")
	_expect((actor.get_node("GroundContactShadow") as Node2D).scale.x > 1.2, "脚底阴影随智勇放大")
	var spawn_scale := shop_sprite.scale.x
	actor.position = Vector2(2360, 1000)
	await physics_frame
	await physics_frame
	_expect(is_equal_approx(float(actor.call("get_foot_y")), 1126.0), "留声机桌腿阻挡智勇继续向内")
	actor.position = Vector2(1540, 1000)
	var in_bounds := true
	for tick: int in range(60):
		await physics_frame
		var half_view := Vector2(960, 540) / shop_camera.zoom
		var view := Rect2(shop_camera.position - half_view, half_view * 2.0)
		in_bounds = in_bounds and Rect2(0, 0, 3024, 1296).encloses(view)
	_expect(is_equal_approx(float(actor.call("get_foot_y")), 1078.0) and actor.z_index > stage.z_index, "可贴近柜台并保持正确遮挡")
	_expect(is_equal_approx(shop_sprite.scale.x, 1.02) and shop_sprite.scale.x < spawn_scale, "柜台前人物缩小至1.02")
	_expect(in_bounds and shop_camera.zoom.x >= 0.93, "推焦全程不越界并放大柜台")
	_expect(float(dof.get_shader_parameter("blur_px")) > street_blur + 1.6, "前景柔焦随推焦增强")
	_expect(world.get_node("FocusVignette").modulate.a > 0.13 and shop_sprite.modulate.r < 0.9, "柜台暗角与日间屋檐阴影生效")
	actor.position = Vector2(1540, 1340)
	await create_timer(1.0).timeout
	_expect(is_equal_approx(float(actor.call("get_foot_y")), 1280.0) and is_equal_approx(shop_sprite.scale.x, 1.15) and shop_sprite.scale.x > spawn_scale, "人行道前缘人物放大至1.15")
	_expect(absf(shop_camera.zoom.x - 0.833333) < 0.002 and absf(float(dof.get_shader_parameter("blur_px")) - street_blur) < 0.03, "离开柜台后镜头与柔焦恢复")
	actor.position = Vector2(1200, 1256)
	var target: Node2D = Node2D.new()
	target.position = Vector2(1900, 1256)
	world.add_child(target)
	var arrived: Array[bool] = [false]
	var original_radius: float = float(actor.get("auto_interact_radius"))
	actor.set("auto_interact_radius", 6.0)
	actor.call("move_to_and_interact", target, func() -> void: arrived[0] = true)
	for frame: int in range(130):
		await physics_frame
		await process_frame
		if frame % 15 == 0:
			_expect(actor.z_index > stage.z_index and float(actor.call("get_foot_y")) >= 1200.0, "真实物理帧横穿柜台前人行道，人物始终在前")
		if arrived[0]:
			break
	_expect(arrived[0] and actor.position.x >= 1890.0, "主角由1200实际行走到1900，无碰撞卡死")
	actor.set("auto_interact_radius", original_radius)
	target.queue_free()
	var prop: Sprite2D = world.get_node("CounterStage/ShowcasePropSprite") as Sprite2D
	_check_showcase_placement(stage, prop, keeper)
	_frontend_group_result("SHOP 05/08 店主真实4帧微动及主角物理行走零穿模", before)

	before = failures.size()
	var price: float = float(config_mgr.call("get_tape_target_price"))
	_expect(is_equal_approx(price, 50.0) and prop.get_meta("state") == "available", "50元播放器初始待售")
	save_mgr.call("add_money", price - 0.01)
	var insufficient: Dictionary = task_mgr.call("resolve_action", ui_mgr.call("_shopkeeper_dialogue_context", {"kind": "buy_tape"}))
	_expect(not bool(insufficient.get("success", true)) and prop.get_meta("state") == "available" and is_equal_approx(float(save_mgr.call("get_money")), 49.99), "49.99元不可购机，余额和陈列不变")
	save_mgr.call("add_money", 0.01)
	var purchase_time: String = String(time_sys.call("get_time_key"))
	var purchase_met: Array = save_mgr.call("get_persistent_list", "met_npcs")
	_secondhand_trigger(world, _secondhand_hotspot(world, "shop"))
	menu = ui_mgr.get("overlay_stack").back() as Control
	_expect(_opening_has_label(menu, "日升二手商店 · 磁带播放器 50.00 元"), "商店标题从配置显示50.00元")
	_expect(_secondhand_button(menu, "与日升老板闲聊旧货（不耗格）") != null, "商店提供零耗格老板闲聊")
	_secondhand_press(menu, "购买磁带播放器 · 50.00 元")
	var dialogue: Control = ui_mgr.get("overlay_stack").back() as Control
	_expect((dialogue.get_node("SpeakerNameLabel") as Label).text == "日升老板", "购买由日升老板接待")
	_expect((dialogue.get_node("PortraitLayer") as TextureRect).texture.resource_path == assets["shopkeeper_bust"], "购买对话使用店主正式半身立绘")
	_expect(dialogue.get("pages").size() == 2 and String(dialogue.get("pages")[0]).begins_with("小智勇来啦？"), "购买为两页老人对白")
	dialogue.call("advance_or_confirm")
	_expect("item_cassette_player" not in save_mgr.call("get_inventory") and prop.get_meta("state") == "available", "翻到第二页前不提前扣钱或交付")
	_secondhand_confirm(dialogue)
	_expect("item_cassette_player" in save_mgr.call("get_inventory") and is_zero_approx(float(save_mgr.call("get_money"))), "确认支付50元并获得播放器")
	_expect(prop.get_meta("state") == "sold" and prop.texture.resource_path == assets["showcase_sold"], "购买确认同一调用立即切换正式已售陈列")
	_check_showcase_placement(stage, prop, keeper)
	_expect(time_sys.call("get_time_key") == purchase_time and save_mgr.call("get_persistent_list", "met_npcs") == purchase_met, "购机保留既有零耗格行为且不登记店主NPC")
	ui_mgr.call("close_all")
	ui_mgr.call("show_secondhand_shop_modal")
	menu = ui_mgr.get("overlay_stack").back() as Control
	_expect(_secondhand_button(menu, "已购得磁带播放器") != null and _secondhand_button(menu, "指认真凶") != null and _secondhand_button(menu, "结局判定") != null, "已购机提示及指认、结局入口保留")
	_secondhand_press(menu, "已购得磁带播放器")
	_expect(is_zero_approx(float(save_mgr.call("get_money"))) and save_mgr.call("get_inventory").count("item_cassette_player") == 1, "已购提示不重复扣款或发物品")
	save_mgr.call("restart_loop", "shop_reset_check")
	_expect(prop.get_meta("state") == "available", "重启信号使已有柜台实例自动恢复待售")
	# 重启会切回 S0，投影的实际可见性要在重新进入 S8 后核验。
	main_scene.call("change_world_scene", "S8")
	await process_frame
	world = main_scene.get("current_world") as Node2D
	stage = world.get_node("CounterStage") as Node2D
	prop = stage.get_node("ShowcasePropSprite") as Sprite2D
	keeper = stage.get_node("ShopkeeperSprite") as AnimatedSprite2D
	_expect(prop.get_meta("state") == "available" and "item_cassette_player" not in save_mgr.call("get_inventory"), "新周目S8与背包共同恢复初始状态")
	_check_showcase_placement(stage, prop, keeper)
	_frontend_group_result("SHOP 06/08 50元购机对话及available→sold→新周目available", before)

	before = failures.size()
	for formal: bool in [false, true]:
		cfg["demo_mode"]["use_temp_dialogues"] = not formal
		for inspection: String in ["appliances", "gramophone", "chat"]:
			var time_before: String = String(time_sys.call("get_time_key"))
			var slots_before: int = int(time_sys.call("get_remaining_free_slots"))
			var money_before: float = float(save_mgr.call("get_money"))
			var met_before: Array = save_mgr.call("get_persistent_list", "met_npcs")
			if inspection == "chat":
				ui_mgr.call("show_secondhand_shop_modal")
				_secondhand_press(ui_mgr.get("overlay_stack").back(), "与日升老板闲聊旧货（不耗格）")
			else:
				_secondhand_trigger(world, _secondhand_hotspot(world, "shop_inspect", "target", inspection))
			dialogue = ui_mgr.get("overlay_stack").back() as Control
			var expected_pages: Array = ["无"] if formal else config_mgr.get("demo_dialogues")["actions"]["shop_inspect_" + inspection]
			_expect(dialogue.get("pages") == expected_pages and (dialogue.get_node("SpeakerNameLabel") as Label).text == "日升老板", "调查目标台词与正式模式无回退 " + inspection + str(formal))
			if formal:
				_expect((dialogue.get_node("BodyLabel") as Label).text == "无" and config_mgr.call("resolve_demo_dialogue_pages", "shopkeeper_risheng", {"kind": "shop_inspect", "target": inspection}) == ["无"], "关闭临时对白后解析器与正文都严格为无")
			_secondhand_confirm(dialogue)
			_expect(time_sys.call("get_time_key") == time_before and int(time_sys.call("get_remaining_free_slots")) == slots_before, "调查不耗时间格 " + inspection)
			_expect(is_equal_approx(float(save_mgr.call("get_money")), money_before) and save_mgr.call("get_persistent_list", "met_npcs") == met_before, "调查不扣钱、不改NPC名册 " + inspection)
			await process_frame
	cfg["demo_mode"]["use_temp_dialogues"] = true
	ui_mgr.call("show_dialogue_overlay", "zhaojianguo", "赵建国", {"kind": "shop_inspect", "portrait_override": "res://__shop_missing__/invalid_portrait.png"})
	dialogue = ui_mgr.get("overlay_stack").back() as Control
	_expect((dialogue.get_node("PortraitLayer") as TextureRect).texture.resource_path == npc_mgr.get("npcs_by_id")["zhaojianguo"]["portrait_path"], "无效立绘覆盖继续走原31NPC立绘链")
	ui_mgr.call("close_all")
	await _opening_end_run()
	config_mgr.call("set_demo_mode_override", false)
	save_mgr.call("reset_all_save")
	_go(1, 5)
	var forced_time: String = String(time_sys.call("get_time_key"))
	_expect(bool(task_mgr.call("has_pending_forced_event")), "商店阻断测试位于未结算强制事件")
	_expect(not bool(task_mgr.call("resolve_action", {"kind": "shop_inspect", "target": "chat"}).get("success", true)) and not bool(task_mgr.call("resolve_action", {"kind": "buy_tape"}).get("success", true)), "商店调查和购买不绕过强制事件阻断")
	_expect(not bool(task_mgr.call("pass_time")) and time_sys.call("get_time_key") == forced_time, "未结算强制事件继续阻断时间推进")
	_go(10, 2)
	main_scene = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate()
	root.add_child(main_scene)
	current_scene = main_scene
	await process_frame
	ui_mgr.call("show_secondhand_shop_modal")
	menu = ui_mgr.get("overlay_stack").back() as Control
	_expect(_secondhand_button(menu, "指认真凶") != null and _secondhand_button(menu, "结局判定") != null and _secondhand_button(menu, "购买磁带播放器 · 50.00 元") != null, "D10未购机仍保留指认和结局入口")
	ui_mgr.call("close_all")
	_frontend_group_result("SHOP 07/08 三类调查零耗格、正式模式无及原事件阻断", before)

	before = failures.size()
	await _opening_end_run()
	await _settings_start_main()
	config_mgr.call("set_demo_mode_override", true)
	var missing_assets: Dictionary = assets.duplicate(true)
	for key: String in dimensions:
		missing_assets[key] = "res://__secondhand_missing__/" + key + ".png"
	cfg["secondhand_shop"]["assets"] = missing_assets
	main_scene.call("change_world_scene", "S8")
	await process_frame
	world = main_scene.get("current_world") as Node2D
	_expect(not bool(world.get("uses_formal_day_bg")) and not bool(world.get("uses_formal_night_bg")) and not bool(world.get("uses_formal_shopkeeper")) and not bool(world.get("uses_formal_showcase")), "九路径虚拟缺图时四个正式标志均为假")
	for backdrop: String in ["BackgroundDay", "BackgroundNight"]:
		var fallback: Texture2D = world.get_node(backdrop).texture
		_expect(fallback != null and fallback is ImageTexture and fallback.get_size() == Vector2(3024, 1296) and world.get_node(backdrop).has_node("FallbackShopSign"), "程序化底图与米黄店招完整回退 " + backdrop)
	keeper = world.get_node("CounterStage/ShopkeeperSprite") as AnimatedSprite2D
	_expect(keeper.is_playing() and keeper.sprite_frames.get_frame_count("idle") == 4 and keeper.sprite_frames.get_frame_texture("idle", 0).atlas.get_image().get_used_rect().has_area(), "赵建国只读立绘适配为4帧驻场回退")
	_expect(not world.has_node("ForegroundParallax"), "前景虚拟缺图沿公共逻辑无报错跳过")
	prop = world.get_node("CounterStage/ShowcasePropSprite") as Sprite2D
	_expect(prop.texture is ImageTexture and prop.get_meta("state") == "available" and prop.get_node("FallbackPriceTag").visible, "待售陈列使用只读物品图标及牛皮价签回退")
	var available_hash: int = hash(prop.texture.get_image().get_data())
	save_mgr.call("add_money", price)
	ui_mgr.call("show_secondhand_shop_modal")
	_secondhand_press(ui_mgr.get("overlay_stack").back(), "购买磁带播放器 · 50.00 元")
	dialogue = ui_mgr.get("overlay_stack").back() as Control
	_expect((dialogue.get_node("PortraitLayer") as TextureRect).texture.resource_path == assets["fallback_bust"] and (dialogue.get_node("SpeakerNameLabel") as Label).text == "日升老板", "店主缺图回退旧立绘而保持专属姓名")
	_secondhand_confirm(dialogue)
	_expect(prop.get_meta("state") == "sold" and not bool(world.get("uses_formal_showcase")) and hash(prop.texture.get_image().get_data()) != available_hash and prop.get_node("FallbackPriceTag").get("kind") == "sold", "缺图已售态使用独立空木托和已售出牌")
	ui_mgr.call("close_all")
	save_mgr.call("restart_loop", "shop_fallback_reset")
	main_scene.call("change_world_scene", "S8")
	await process_frame
	_expect(main_scene.get("current_world").get_node("CounterStage/ShowcasePropSprite").get_meta("state") == "available", "缺图双态也随新周目恢复待售")
	cfg["secondhand_shop"] = shop.duplicate(true)
	main_scene.call("change_world_scene", "S8")
	await process_frame
	_expect(bool(main_scene.get("current_world").get("uses_formal_day_bg")) and bool(main_scene.get("current_world").get("uses_formal_showcase")), "恢复配置后正式底图及柜台重新启用")
	_expect(String(cfg["world_visual"]["foreground"]["textures"]["SecondhandShop"]) == foreground_pattern and FileAccess.get_sha256("res://data/config.json") == frontend_config_sha, "虚拟缺图只改内存副本，不污染共享前景或磁盘配置")
	_frontend_group_result("SHOP 08/08 九件缺图零报错及双态完整回退", before)
	await _opening_end_run()
	cfg["demo_mode"]["use_temp_dialogues"] = original_temp
	config_mgr.call("clear_demo_mode_override")
	demo_day_guard.call("clear_lock_override")
	print("[SMOKE] 日升二手商店专项：%d ASSERTIONS %s（8组）" % [assertion_count - first_assertion, "PASSED" if failures.size() == first_failure else "FAILED"])

const POLISH_DIR := "res://tests/.runtime/visual_polish_shots/"


func _polish_shot(label: String) -> void:
	if not "--polish-shots" in OS.get_cmdline_user_args():
		return
	await create_timer(0.75).timeout
	RenderingServer.force_draw(false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(POLISH_DIR))
	_expect(root.get_texture().get_image().save_png(POLISH_DIR+label+".png") == OK, "截图 "+label)


func _test_visual_polish() -> void:
	config_mgr.call("set_demo_mode_override", false)
	ui_mgr.call("close_all")
	_expect(save_mgr.storage_path == "res://tests/.runtime/smoke_loop.json","画面专项隔离存档")
	_restart()
	_go(1,2)
	for asset: String in [
	  "res://assets/visual_polish/fx/fx_puddle_wet_mask.png",
	  "res://assets/visual_polish/opening/op_pov_hand_reach_grab_sheet_clean.png",
	  "res://assets/visual_polish/opening/op_pov_window_ironbars_fg_clean.png",
	  "res://assets/visual_polish/scenes/zhiyong_home_fridge_door_fix_day.png",
	  "res://assets/visual_polish/scenes/zhiyong_home_fridge_door_fix_night.png",
	  "res://assets/visual_polish/sprites/zhiyong_hold_cup_walk_clean.png",
	  "res://assets/visual_polish/ui/bg_diary_hub_clean.png",
	  "res://assets/visual_polish/ui/btn_close_brass.png"
	]:
		_expect(ResourceLoader.exists(asset),asset)
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/visual_polish/split_layers/split_manifest.json"))
	var count := 0
	for scene: String in manifest:
		for entry: Dictionary in manifest[scene]:
			for key: String in ["day","night","day_clean","night_clean"]:
				if entry.has(key):
					_expect(ResourceLoader.exists(entry[key]), entry[key])
					count += 1
	_expect(count == 84,"拆分部件和洁净补丁共84张")
	var main := (load("res://scenes/main/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var hud := main.get_node("UILayer/MainHUD") as Control
	for id: String in ["S6","S9","S1"]:
		main.call("change_world_scene",id)
		var world: Node = main.get("current_world")
		var layers := world.get_node("SplitDepthLayer")
		_expect(layers.get_child_count() == manifest[world.get("world_kind")].size(),"拆分层数量 "+id)
		for sprite: Sprite2D in layers.get_children():
			if sprite.get_meta("entry").mode == "sway":
				_expect(world.has_node("BasemapPatchLayer/"+String(sprite.name)+"_clean_bg"),"风摆洁净补丁")
		if id == "S6":
			world.get("player").position = Vector2(760,1160)
			await _polish_shot("01_bikes")
			world.get("player").position = Vector2(2220,1150)
			await _polish_shot("02_pingpong")
	for slot: int in [2,6]:
		_go(1,slot)
		ui_mgr.call("close_all")
		var patch: Sprite2D = main.get("current_world").get_node("BasemapPatchLayer/ZhiyongFridgeDoorFix")
		_expect(patch.texture.get_size()==Vector2(320,668) and patch.texture.resource_path.ends_with("day.png" if slot==2 else "night.png"),"冰柜日夜补丁")
		await _polish_shot("03_home_"+str(slot))
	main.call("change_world_scene","S0")
	var street: Node = main.get("current_world")
	street.get("player").position = Vector2(1000,1220)
	await process_frame
	await process_frame
	var badges := 0
	for node: Node in street.get_node("Hotspots").get_children()+street.get_node("NpcAnchors").get_children():
		if node.has_node("BadgeE") and node.get_node("BadgeE").visible:
			badges += 1
	_expect(badges==1,"单一交互徽章")
	await _polish_shot("04_focus")
	ui_mgr.call("show_flowerbed_closeup",true)
	_expect(not hud.visible and not street.get("camera").position_smoothing_enabled,"花坛隐藏HUD并暂停平滑")
	await _polish_shot("05_flower")
	ui_mgr.call("close_all")
	_expect(hud.visible,"退出花坛恢复HUD")
	ui_mgr.call("show_dialogue_overlay","heyigang","何一刚",{})
	_expect(not hud.visible and ui_mgr.overlay_stack.back().body_label.text=="无","正式对话隐藏HUD并保留无")
	await _polish_shot("06_dialogue")
	ui_mgr.call("close_all")
	_expect(hud.visible,"关闭对话恢复HUD")
	for id: String in npc_mgr.npcs_by_id:
		npc_mgr.call("mark_npc_met",id)
	for id: String in clue_mgr.clues_by_id:
		clue_mgr.call("unlock_clue",id)
	ui_mgr.call("open_diary","task")
	var hub: Control = ui_mgr.overlay_stack.back()
	_expect(not hud.visible,"手账隐藏HUD")
	await _polish_shot("07_tasks")
	hub.call("select_tab","clue")
	await _polish_shot("08_gallery")
	hub.call("select_tab","deduction")
	var page := hub.get_node("SubPageContainer").get_child(0)
	for id: String in clue_mgr.clues_by_id:
		if clue_mgr.call("get_clue_blood_stage",id)==2:
			page.call("_toggle",id)
	await _polish_shot("09_deduction")
	hub.call("select_tab","npc")
	page = hub.get_node("SubPageContainer").get_child(0)
	page.call("_display_npc","heyigang")
	await _polish_shot("10_map")
	page.call("_show_known_npcs")
	await process_frame
	await process_frame
	var scroll := page.find_child("NpcRelationsScroll",true,false) as ScrollContainer
	var grid := scroll.get_child(0) as GridContainer
	_expect(grid.columns==6 and grid.get_child_count()==31 and scroll.get_global_rect().end.x<=1280 and grid.get_global_rect().end.x<=1280,"六列人物关系不侵入详情区")
	await _polish_shot("11_relations")
	ui_mgr.call("close_all")
	ui_mgr.call("show_accusation_menu")
	await _polish_shot("12_accusation")
	ui_mgr.call("close_all")
	main.free()
	for slot: int in [3,6]:
		_go(7,slot)
		var rain := _frontend_world("StreetResidentialA")
		var puddle := rain.get_node("PuddleLayer/Puddle_0") as Sprite2D
		var strength: float = puddle.material.get_shader_parameter("lamp_reflect_strength")
		_expect(strength==0.0 if slot==3 else strength>0.0,"雨天水洼仅夜间有灯光倒影")
		await _polish_shot("13_rain_"+str(slot))
		rain.free()
	print("[SMOKE] visual polish finished")

func _chase_sample(page: Control, t: float) -> Array:
	page.call("set_timeline_time", t)
	var state := [page.get("chase_phase")]
	for item: Control in page.find_children("*", "Control", true, false):
		state.append([item.visible, item.position, item.scale, item.rotation, item.modulate, item.size])
	return state


func _chase_press(code: int) -> void:
	var event: InputEvent
	if code == 0:
		event = InputEventMouseButton.new()
		event.set("button_index", MOUSE_BUTTON_LEFT)
	else:
		event = InputEventKey.new()
		event.set("keycode", code)
	event.set("pressed", true)
	root.push_input(event)
	event.set("pressed", false)
	root.push_input(event)


func _test_suspicion_chase_cutscene() -> void:
	var first := assertion_count
	var before := failures.size()
	var cfg: Dictionary = config_mgr.get("config_data")
	var assets: Dictionary = cfg.suspicion_chase_cutscene.assets
	var has_chase_source_dir: bool = DirAccess.dir_exists_absolute("res://怀疑追击过场")
	if has_chase_source_dir:
		var locked: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://怀疑追击过场/质检/boundary-before.json"))
		_expect(locked.size() == 4237 and locked.has("assets/ui/atlas_manifest.json"), "追击基线完整")
		var chase_integrated := {
			"assets/visual_polish/sprites/he_yigang_idle_walk_clean.png": "73656908b154986361ee4bbc703d7fd9964ede8eeeb9ad2351d3a7f9a89f6aa7",
		}
		for path: String in locked:
			if FileAccess.file_exists("res://" + path):
				var expected_sha: String = String(chase_integrated.get(path, locked[path]))
				_expect(FileAccess.get_sha256("res://" + path) == expected_sha, "追击历史锁 " + path)
		# SHOP 01/08 has already checked the individual opening and shop files.
		for key: String in ["开场动画", "二手商店"]:
			var file := key + "/质检/boundary-before.json"
			if FileAccess.file_exists("res://" + file):
				var baseline: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://" + file))
				_expect(locked.has(file) and baseline.hash_locked_files.size() == (625 if key == "开场动画" else 3504), file)
		var ignore := "res://怀疑追击过场/.gdignore"
		_expect(FileAccess.file_exists(ignore) and FileAccess.get_file_as_bytes(ignore).is_empty(), "素材源包隔离")
	_expect(npc_mgr.npcs_by_id.size() == 31 and cfg.opening_cutscene.assets.size() == 17 and cfg.dialogue_hard_constraint.fixed_body_text == "无", "冻结配置")
	_expect(save_mgr.storage_path == "res://tests/.runtime/smoke_loop.json", "隔离存档")
	var dirs := ["res://assets"]
	while not dirs.is_empty():
		var folder: String = dirs.pop_back()
		_expect(not FileAccess.file_exists(folder.path_join("atlas_manifest_patch.json")), folder)
		for sub: String in DirAccess.get_directories_at(folder):
			dirs.append(folder.path_join(sub))
	_frontend_group_result("CHASE 01/08 历史锁", before)
	before = failures.size()
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://怀疑追击过场/质检/suspicion-chase-pixel-checks-ALL.json")) if has_chase_source_dir else []
	var keys := ["parents_ambush","corridor_flee","father_throw","door_intact","door_cracked_fg","flying_axe_sharp","flying_axe_spin_blur","embedded_axe_blade","wood_splinters_sheet","child_hands_fg","father_pull_hand","mother_eye_socket","mother_eye_pupil","father_charge","door_split_first","door_frame_fg","father_arm_reach_bolt"]
	var extra_keys := ["father_room_bg","father_charge_body_fg","father_charge_axe_arm_fg","wall_lamp_alcove_fg","door_unlocked_base","door_swing_unlocked","iron_bolt_rod","iron_bolt_handle","iron_bolt_keeper_cap","child_hand_right_grip_front", "child_hand_right_grip_back", "door_crack_inner_wall_bg", "door_crack_right_splinter_mask_fg", "father_peep_lower_face_bridge"]
	var flags := []
	var missing := {}
	_expect((not has_chase_source_dir or rows.size() == 17) and assets.size() == 32, "17件原始锁资源、9件v6分层、5件增量及夜景")
	for i: int in range(keys.size()):
		var key: String = keys[i]
		var path: String = assets[key]
		var is_opaque: bool = i < 4 or i == 13 or i == 14
		_expect(ResourceLoader.exists(path, "Texture2D"), "正式PNG已导入 " + key)
		var tex := load(path) as Texture2D
		var raw := Image.new()
		_expect(raw.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK and tex != null and Vector2(raw.get_size()) == tex.get_size(), "尺寸 " + key)
		if has_chase_source_dir:
			var src := path.replace("res://assets/", "res://怀疑追击过场/成品/")
			var row: Dictionary = rows[i]
			_expect(FileAccess.get_sha256(path) == row.sha256 and FileAccess.get_sha256(src) == row.sha256, "三方SHA256 " + key)
			_expect(tex.get_size() == Vector2(row.width, row.height), "质检尺寸一致 " + key)
		_expect(raw.get_format() == (Image.FORMAT_RGB8 if is_opaque else Image.FORMAT_RGBA8), "原字节通道 " + key)
		if is_opaque:
			raw.convert(Image.FORMAT_RGBA8)
		_expect(raw.get_format() == Image.FORMAT_RGBA8, "RGBA8解码 " + key)
		flags.append("uses_formal_" + key.trim_suffix("_sheet").trim_suffix("_fg") if i in [8,9] else "uses_formal_" + key)
		missing[key] = "res://tests/.runtime/absent_" + key + ".png"
	for ext_key: String in extra_keys:
		var ext_path: String = assets[ext_key]
		_expect(ResourceLoader.exists(ext_path, "Texture2D") and (load(ext_path) as Texture2D) != null, "扩展正式图层已导入 " + ext_key)
		missing[ext_key] = "res://tests/.runtime/absent_" + ext_key + ".png"
	_frontend_group_result("CHASE 02/08 资产", before)
	before = failures.size()
	_opening_start_run(false)
	var warn_page: Control = main_scene.call("trigger_suspicion_maxed_cutscene", "追击测试")
	_expect(warn_page != null and warn_page.name == "SuspicionAlertOverlay" and ui_mgr.call("has_modal"), "触发入口先打开满怀疑警告层")
	warn_page.set_process(false)
	warn_page.call("finish_and_handoff", false)
	var page: Control = ui_mgr.overlay_stack.back() as Control
	page.set_process(false)
	_expect(page != null and page.name == "SuspicionChaseOverlay" and page.call("is_mandatory") and ui_mgr.call("has_modal"), "强制模态")
	_expect(is_equal_approx(float(cfg.suspicion_chase_cutscene.timeline.total_duration_sec), 17.7), "17.70s含门闩上锁新版时间轴总时长")
	for flag: String in flags:
		_expect(page.get(flag) == true, flag)
	var samples := {}
	var times := [0.20,1.20,3.35,4.85,5.36,5.84,6.52,7.28,10.30,11.40,12.80,15.15,16.15,17.40]
	var phases := [0,1,2,3,3,3,4,4,5,5,6,7,7,8]
	var subtitle := page.get("_whisper_subtitle") as Label
	var expected_sub: String = String(cfg.suspicion_chase_cutscene.subtitle_text)
	for i: int in range(times.size()):
		var t: float = times[i]
		samples[t] = _chase_sample(page, t)
		_expect(page.get("chase_phase") == phases[i], "镜头 " + str(t))
		match i:
			0: _expect(page.get("_crimson_rim").visible, "预警")
			1:
				var axe_glint := page.get("_shot1_axe_glint") as Control
				_expect(page.get("_shot1_ambush").visible and axe_glint.visible and axe_glint.modulate.a <= 0.16 and not subtitle.visible, "堵门与克制冷铁反光")
			2: _expect(page.get("_shot2_flee").visible and page.get("_shot2_flee").rotation != 0, "惊逃")
			3: _expect(page.get("_father_charge_bg").visible and page.get("_father_room_bg").visible and page.get("_intact_door_swing").visible and page.get("_child_hands_fg").visible, "2.5D双平面举斧扑门大敞口")
			4: _expect(page.get("_intact_door_swing").visible and not page.get("_intact_door_slide").visible, "3D透视猛甩关门")
			5: _expect(not page.get("_intact_door_swing").visible and page.get("_intact_door_slide").visible and page.get("_door_bolt_rig").visible, "拍门后两段式铁门闩上锁")
			6: _expect(page.get("_first_split_door").visible and not page.get("_cracked_door_fg").visible and not page.get("_embedded_axe_blade").visible and page.get("_child_hands_fg").visible, "第一斧裂门")
			7: _expect(not page.get("_first_split_door").visible and page.get("_cracked_door_fg").visible and page.get("_embedded_axe_blade").visible and page.get("_embedded_axe_blade").rotation != 0 and page.get("_splinter_nodes").size() == 14 and page.get("_splinter_nodes")[0].is_visible_in_tree(), "第二斧劈穿")
			8: _expect(page.get("_embedded_axe_blade").visible and absf(float(page.get("_embedded_axe_blade").rotation_degrees)) > 3.0 and not page.get("_father_pull_hand").visible, "首别卡滞手未入画")
			9: _expect(page.get("_embedded_axe_blade").visible and page.get("_embedded_axe_blade").size.x < 452.0, "-Z拔脱抽离")
			10: _expect(page.get("_father_reach_arm").visible and page.get("_door_climax_stage").position.length() > 4.0, "镜5.5塞臂盲抓门闩撞门")
			11: _expect(page.get("_mother_eye_rig").visible and page.get("_father_pull_hand").visible, "双眸贴缝扫视")
			12:
				var mask_l := page.get("_eyelid_aperture_mask") as Polygon2D
				var mask_r := page.get("_eyelid_aperture_mask_right") as Polygon2D
				_expect(mask_l != null and mask_r != null and mask_l.name == "EyelidApertureMaskLeft" and mask_r.name == "EyelidApertureMaskRight" and mask_l.polygon.size() == 18 and mask_r.polygon.size() == 18 and mask_l.clip_children == CanvasItem.CLIP_CHILDREN_ONLY and mask_r.clip_children == CanvasItem.CLIP_CHILDREN_ONLY and subtitle.visible and subtitle.text == expected_sub, "双眸精准锁瞳")
			13: _expect(page.get("_warm_black_cut").color == Color("0e0b09") and not subtitle.visible, "硬切")

	# 防回归组 1：镜 3 零穿模遮挡层级 + 零非等比拉伸 + 2.5D 父亲挥斧下劈 + 两段式铁门闩上锁动画
	_expect(page.find_children("FlyingAxe*", "", true, false).is_empty(), "场景树无空中飞斧节点")
	var father_room_bg := page.get("_father_room_bg") as Control
	var father_charge_bg := page.get("_father_charge_bg") as Control
	var father_axe_mat := page.get("_father_axe_arm_material") as ShaderMaterial
	var door_frame_fg := page.get("_door_frame_fg") as Control
	var door_swing := page.get("_intact_door_swing") as Control
	var alcove_fg := page.get("_wall_lamp_alcove_fg") as Control
	var door_slide := page.get("_intact_door_slide") as Control
	var door_swing_mat := page.get("_door_swing_material") as ShaderMaterial
	var bolt_rig := page.get("_door_bolt_rig") as Control
	var bolt_rod := page.get("_bolt_rod") as Control
	var bolt_handle := page.get("_bolt_handle") as Control
	var swing_hand_l := page.get("_swing_hand_left") as Control
	var swing_hand_r := page.get("_swing_hand_right") as Control
	var hands_fg := page.get("_child_hands_fg") as Control
	_expect(bool(page.get("_uses_25d_father_rig")) and bool(page.get("_uses_bolt_lock_rig")) and father_room_bg != null and father_axe_mat != null and bolt_rig != null, "2.5D双平面父亲与两段式铸铁门闩机构均已激活")
	_expect(door_frame_fg.get_index() < door_swing.get_index() and door_swing.get_index() < alcove_fg.get_index() and door_swing.size == Vector2(2048, 1152) and door_swing.position == Vector2(-64, -36), "内门框后置<3D门扇<前景壁灯墙套且统一bleed坐标零穿模")

	page.call("set_timeline_time", 4.85)
	var cp_485: float = float(door_swing_mat.get_shader_parameter("close_progress"))
	var chop_485: float = float(father_axe_mat.get_shader_parameter("chop_amount"))
	_expect(is_equal_approx(father_room_bg.scale.x, father_room_bg.scale.y) and is_equal_approx(father_charge_bg.scale.x, father_charge_bg.scale.y) and is_equal_approx(swing_hand_l.scale.x, swing_hand_l.scale.y) and is_equal_approx(swing_hand_r.scale.x, swing_hand_r.scale.y), "4.85s房间背景、父亲前景与孩童双手100%等比缩放零拉伸")
	_expect(chop_485 < -0.05 and float(door_swing_mat.get_shader_parameter("persp_depth")) <= 0.24 and float(door_swing_mat.get_shader_parameter("edge_thickness_uv")) <= 0.02, "4.85s举斧后仰蓄势且门扇低畸变写实侧厚")

	page.call("set_timeline_time", 5.38)
	var cp_538: float = float(door_swing_mat.get_shader_parameter("close_progress"))
	var mb_538: float = float(door_swing_mat.get_shader_parameter("motion_blur"))
	var chop_538: float = float(father_axe_mat.get_shader_parameter("chop_amount"))
	_expect(door_swing.visible and not door_slide.visible and mb_538 > 0.35 and chop_538 > 0.55 and father_charge_bg.scale.x > 1.20 and father_room_bg.scale.x < 1.04, "5.38s希区柯克视差猛扑与临合门迎面挥斧猛劈压落")

	page.call("set_timeline_time", 5.62)
	var rod_x_562: float = bolt_rod.position.x
	var h_rot_562: float = bolt_handle.rotation_degrees
	page.call("set_timeline_time", 5.84)
	var rod_x_584: float = bolt_rod.position.x
	var h_rot_584: float = bolt_handle.rotation_degrees
	page.call("set_timeline_time", 6.20)
	var rod_x_620: float = bolt_rod.position.x
	var h_rot_620: float = bolt_handle.rotation_degrees
	var cp_620: float = float(door_swing_mat.get_shader_parameter("close_progress"))
	_expect(cp_485 < cp_538 and cp_538 < cp_620 and is_equal_approx(cp_620, 1.0), "3D合门close_progress单调推进收敛至1.0")
	_expect(bolt_rig.visible and is_equal_approx(rod_x_562, 1344.0) and rod_x_562 < rod_x_584 and rod_x_584 < rod_x_620 and is_equal_approx(rod_x_620, 1400.0) and h_rot_562 < -65.0 and h_rot_584 < -55.0 and is_zero_approx(h_rot_620), "两段式门闩动画：圆铁插销杆先横推+56px入锁鼻，再下翻76°拨柄垂直落槽卡死")

	# 防回归组 2：镜 4 两斧递进破门（t=6.52s FirstSplitDoorLayer 可见且手门同步受震；t=7.28s CrackedDoorFg + EmbeddedAxeBlade 震颤）
	var first_split := page.get("_first_split_door") as Control
	var cracked_door := page.get("_cracked_door_fg") as Control
	var climax_stage := page.get("_door_climax_stage") as Control
	var embedded_axe := page.get("_embedded_axe_blade") as Control
	page.call("set_timeline_time", 6.52)
	var rest_y: float = float(cfg.suspicion_chase_cutscene.layout.get("child_hands_rest_y", 498.0))
	_expect(first_split.visible and not cracked_door.visible and not embedded_axe.visible, "6.52s第一斧裂门可见且破洞门尚未显现")
	_expect(hands_fg.visible and climax_stage.position != Vector2.ZERO and is_equal_approx(hands_fg.position.x, climax_stage.position.x) and is_equal_approx(hands_fg.position.y, rest_y + climax_stage.position.y) and is_equal_approx(hands_fg.rotation_degrees, climax_stage.rotation_degrees), "6.52s双手与裂门1:1同步受震")
	page.call("set_timeline_time", 7.28)
	var expected_blade_w: float = float(cfg.suspicion_chase_cutscene.layout.get("embedded_blade_impact_size", 452.0))
	_expect(not first_split.visible and cracked_door.visible and embedded_axe.visible and is_equal_approx(embedded_axe.size.x, expected_blade_w) and embedded_axe.rotation != 0.0, "7.28s第二斧劈穿与嵌门斧刃高频震颤")
	_expect(page.find_children("FgSplinter*", "", true, false).is_empty() and page.get("_splinter_nodes").size() == 14 and page.get("_dust_puff_nodes").size() == 8, "无四角巨型前景木块，保留14枚飞屑与8团暖尘")

	# 防回归组 3：镜 5 死寂静止 + 双段别斧拔脱（9.60/9.80/10.00s 斧刃绝对静止；10.30s 首别卡滞；11.60s 沿-Z拔脱退缩入暗）
	page.call("set_timeline_time", 9.60)
	var axe_pos_960: Vector2 = embedded_axe.position
	var axe_rot_960: float = embedded_axe.rotation_degrees
	var axe_size_960: Vector2 = embedded_axe.size
	page.call("set_timeline_time", 9.80)
	var axe_pos_980: Vector2 = embedded_axe.position
	var axe_rot_980: float = embedded_axe.rotation_degrees
	var axe_size_980: Vector2 = embedded_axe.size
	page.call("set_timeline_time", 10.00)
	var axe_pos_1000: Vector2 = embedded_axe.position
	var axe_rot_1000: float = embedded_axe.rotation_degrees
	var axe_size_1000: Vector2 = embedded_axe.size
	_expect(axe_pos_980 == axe_pos_960 and axe_pos_1000 == axe_pos_960 and axe_rot_960 == 0.0 and axe_rot_980 == 0.0 and axe_rot_1000 == 0.0 and axe_size_980 == axe_size_960 and axe_size_1000 == axe_size_960, "死寂期9.60/9.80/10.00s嵌门斧刃位移与旋转绝对为0")
	var father_hand := page.get("_father_pull_hand") as Control
	var wall_lamp_glow := page.get("_wall_lamp_glow") as Control
	page.call("set_timeline_time", 10.30)
	_expect(embedded_axe.visible and absf(embedded_axe.rotation_degrees) > 3.0 and not father_hand.visible, "10.30s斧刃向左猛别卡滞发抖")
	page.call("set_timeline_time", 11.60)
	_expect(embedded_axe.visible and embedded_axe.size.x < expected_blade_w * 0.78, "11.60s拔脱期斧刃向门外深处退缩入暗")

	# 防回归组 4：镜 6 双眸生物眼动与精确锁瞳 + 扒门大手（14.75s 实体暗入；15.03->15.26s 双瞳同步快跳扫视；16.15s 锁瞳呼吸归零+唯一字幕；17.40s 硬切暖黑；倒拖零误差）
	var eye_rig := page.get("_mother_eye_rig") as Control
	var mask_left := page.get("_eyelid_aperture_mask_left") as Polygon2D
	var mask_right := page.get("_eyelid_aperture_mask_right") as Polygon2D
	var pupil_left := page.get("_mother_pupil_sprite") as Control
	var pupil_right := page.get("_mother_pupil_right") as Control
	var cfg_rig_width: float = float(cfg.suspicion_chase_cutscene.eye_rig.rig_width)
	_expect(cfg_rig_width <= 430.0 and mask_left != null and mask_right != null and mask_left.name == "EyelidApertureMaskLeft" and mask_right.name == "EyelidApertureMaskRight" and mask_left.clip_children == CanvasItem.CLIP_CHILDREN_ONLY and mask_right.clip_children == CanvasItem.CLIP_CHILDREN_ONLY, "MotherEyeRig 1:1 真实双眸比例与双独立眼裂蒙版")
	page.call("set_timeline_time", 14.75)
	_expect(eye_rig.visible and is_equal_approx(eye_rig.modulate.a, 1.0) and eye_rig.modulate.r < 0.9 and father_hand.visible and father_hand.get_index() > cracked_door.get_index() and father_hand.get_index() < wall_lamp_glow.get_index(), "镜6 14.75s双眸实体暗入且扒门大手绕扣断木之上")
	page.call("set_timeline_time", 15.03)
	var px_l_a: float = pupil_left.position.x
	var px_r_a: float = pupil_right.position.x
	page.call("set_timeline_time", 15.10)
	var px_l_b: float = pupil_left.position.x
	var px_r_b: float = pupil_right.position.x
	page.call("set_timeline_time", 15.26)
	var px_l_c: float = pupil_left.position.x
	var px_r_c: float = pupil_right.position.x
	_expect(px_l_a > px_l_b and px_l_b > px_l_c and is_equal_approx(px_l_a - px_l_b, px_r_a - px_r_b) and is_equal_approx(px_l_b - px_l_c, px_r_b - px_r_c), "镜6 15.03->15.26s双瞳同步快跳扫视")
	page.call("set_timeline_time", 16.15)
	_expect(eye_rig.size.x * eye_rig.scale.x <= 430.01 and page.get("_breath_offset") == Vector2.ZERO and subtitle.visible and subtitle.text == expected_sub, "镜6 16.15s双眸精确锁瞳呼吸归零且字幕可见")
	var locked_pose := [pupil_left.get_transform(), pupil_right.get_transform(), eye_rig.get_transform(), father_hand.get_transform(), father_hand.size]
	for locked_time: float in [16.40, 17.20]:
		page.call("set_timeline_time", locked_time)
		_expect(locked_pose == [pupil_left.get_transform(), pupil_right.get_transform(), eye_rig.get_transform(), father_hand.get_transform(), father_hand.size], "锁瞳与扒门手局部变换静止")
	page.call("set_timeline_time", 17.40)
	_expect(page.get("_warm_black_cut").color == Color("0e0b09") and not subtitle.visible, "17.40s硬切暖黑")
	for t: float in [5.84, 7.28, 16.15]:
		_expect(samples[t] == _chase_sample(page, t), "倒拖 " + str(t))
	_frontend_group_result("CHASE 03/08 时间轴", before)
	before = failures.size()
	var stamps := []
	var record: Callable = func(id: String) -> void: stamps.append(id)
	ui_mgr.connect("death_seal_stamped", record)
	var variant := "LOOP_MURDERED_EXPOSED"
	page.call("set_timeline_time", 17.45)
	page.call("_process", 0.30)
	page.call("finish_and_handoff", true)
	var desk: Control = ui_mgr.overlay_stack.back()
	_expect(page.is_queued_for_deletion() and save_mgr.call("get_flag","murdered") and desk.name == "LoopEndOverlay" and desk.is_processing(), "自然交接")
	desk.set_process(false)
	_expect(int(cfg.suspicion_chase_cutscene.handoff_blood_stage) == 1 and desk.get("_blood_stage") == 1 and desk.get("_variant_id") == variant and desk.get("_started_at_shot2") and is_equal_approx(float(desk.call("get_timeline_time")), 4.2) and desk.get("_desk").visible and not desk.get("_milk_container").visible and desk.get("_result").reason == "追击测试", "落纸起点与统一牛奶模板阶段1")
	var blood := desk.get("_sheet").material as ShaderMaterial
	desk.call("set_timeline_time", 5.3)
	_expect(int(blood.get_shader_parameter("blood_stage")) == 1 and is_equal_approx(float(blood.get_shader_parameter("blood_intensity")), 0.16) and (blood.get_shader_parameter("stain_color") as Color).is_equal_approx(Color("#5c4431")), "统一牛奶之夜卷宗模板：stage1/0.16/#5c4431")
	desk.call("set_timeline_time", 5.52)
	_expect(is_zero_approx((desk.get("_flash") as ColorRect).color.a) and is_equal_approx(float(blood.get_shader_parameter("blood_intensity")), 0.16), "盖章瞬间零stage2红闪与零血浸脉冲")
	desk.call("set_timeline_time", 7.05)
	desk.call("skip_to_stamped")
	_expect(stamps == [variant], "单次盖章")
	save_mgr.call("remember","unlocked_clues","CLUE_DED_01")
	desk.get("_restart_button").pressed.emit()
	_expect(not ui_mgr.call("has_modal") and time_sys.call("get_time_key") == "D1_1" and "CLUE_DED_01" in save_mgr.call("get_persistent_list","unlocked_clues"), "重启保留线索")
	await process_frame
	_frontend_group_result("CHASE 04/08 自然交接", before)
	before = failures.size()
	for code: int in [KEY_SPACE,KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,0]:
		stamps.clear()
		page = ui_mgr.call("show_suspicion_chase_cutscene")
		page.set_process(false)
		page.call("set_timeline_time",0.15)
		_chase_press(code)
		_expect(ui_mgr.overlay_stack.back() == page, "首段守卫")
		page.call("set_timeline_time",6.5)
		_chase_press(code)
		desk = ui_mgr.overlay_stack.back()
		desk.set_process(false)
		_expect(desk.call("get_timeline_time") == 4.2 and desk.get("_restart_button").disabled and not desk.get("_seal").visible, "只跳追击")
		desk.call("_process",0.05)
		_chase_press(code)
		_expect(is_equal_approx(desk.call("get_timeline_time"),4.25) and stamps.is_empty(), "二段守卫")
		desk.call("_process",0.30)
		_chase_press(code)
		_expect(desk.call("get_timeline_time") == 7.05 and stamps == [variant] and desk.get("_seal").visible and not desk.get("_restart_button").disabled, "二段盖章")
		await process_frame
	ui_mgr.disconnect("death_seal_stamped",record)
	_frontend_group_result("CHASE 05/08 双守卫", before)
	before = failures.size()
	var old: bool = cfg.demo_mode.use_temp_dialogues
	cfg.demo_mode.use_temp_dialogues = false
	page = ui_mgr.call("show_suspicion_chase_cutscene")
	for t: float in [1.2,3.35,4.85,5.84,6.52,7.28,10.30,11.40,13.00,16.15,17.40]:
		page.call("set_timeline_time",t)
		for label: Label in page.find_children("*","Label",true,false):
			_expect(label.visible == (t == 16.15 and label.name == "WhisperSubtitle") and (not label.visible or (label.text == expected_sub and label.modulate.a > 0.9)), "正式字幕 " + str(t))
	cfg.demo_mode.use_temp_dialogues = old
	_frontend_group_result("CHASE 06/08 字幕",before)
	before = failures.size()
	for direct: bool in [true,false]:
		if direct:
			ui_mgr.call("show_death_ending",{"variant":variant})
		else:
			ui_mgr.call("show_settlement")
		desk = ui_mgr.overlay_stack.back()
		_expect(desk.get("_blood_stage") == 1 and not desk.get("_started_at_shot2") and desk.call("get_timeline_time") == 0.0 and desk.get("_whisper").text == cfg.death_ending.variants[variant].whisper_subtitle, "旧入口")
		desk.call("skip_to_stamped")
		_expect(desk.call("get_timeline_time") == 7.05, "旧时长")
	_frontend_group_result("CHASE 07/08 旧入口",before)
	before = failures.size()
	page = ui_mgr.call("show_suspicion_chase_cutscene",{"asset_overrides":missing})
	page.set_process(false)
	for flag: String in flags:
		_expect(page.get(flag) == false, "回退 " + flag)
	for i: int in range(times.size()):
		page.call("set_timeline_time",times[i])
		_expect(page.get("chase_phase") == phases[i], "缺图镜头")
		await process_frame
	page.call("_process",0.3)
	var fallback_desk: Control = ui_mgr.overlay_stack.back() as Control
	var fallback_blood := fallback_desk.get("_sheet").material as ShaderMaterial
	fallback_desk.set_process(false)
	_expect(fallback_desk.name == "LoopEndOverlay" and fallback_desk.get("_started_at_shot2") and is_equal_approx(float(fallback_desk.call("get_timeline_time")), 4.2) and fallback_desk.get("_blood_stage") == 1, "缺图交接统一牛奶模板阶段1与4.20s起点")
	fallback_desk.call("set_timeline_time", 5.3)
	_expect(int(fallback_blood.get_shader_parameter("blood_stage")) == 1 and is_equal_approx(float(fallback_blood.get_shader_parameter("blood_intensity")), 0.16) and (fallback_blood.get_shader_parameter("stain_color") as Color).is_equal_approx(Color("#5c4431")), "缺图交接统一牛奶模板纸渍")
	fallback_desk.call("set_timeline_time", 5.52)
	_expect(is_zero_approx((fallback_desk.get("_flash") as ColorRect).color.a), "缺图交接零stage2红闪")
	await _opening_end_run()
	_frontend_group_result("CHASE 08/08 回退",before)
	print("[CHASE] assertions=",assertion_count-first)
