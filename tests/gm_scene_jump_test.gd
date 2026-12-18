extends SceneTree

const ISOLATED_SAVE: String = "res://tests/.runtime/gm_test_loop.json"
const ISOLATED_SETTINGS: String = "res://tests/.runtime/gm_test_settings.json"
const SHOT_DIR: String = "res://tests/.runtime/gm_shots/"

var failures: Array[String] = []
var assertion_count: int = 0
var config_sha_before: String = ""
var capture_shots: bool = false


func _init() -> void:
	root.child_entered_tree.connect(_isolate_autoloads)
	config_sha_before = FileAccess.get_sha256("res://data/config.json")
	capture_shots = "--capture-shots" in OS.get_cmdline_user_args()
	call_deferred("_run")


func _isolate_autoloads(node: Node) -> void:
	if node.name == "LoopSaveManager":
		node.set("storage_path", ISOLATED_SAVE)
	elif node.name == "SystemSettings":
		node.set("storage_path", ISOLATED_SETTINGS)
		node.set("apply_display_hw", false)


func _expect(cond: bool, msg: String) -> void:
	assertion_count += 1
	if not cond:
		failures.append(msg)
		push_error("[GM_TEST] FAIL: " + msg)


func _send_click(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	root.push_input(motion, true)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.global_position = pos
	ev.pressed = true
	root.push_input(ev, true)
	var rel := ev.duplicate() as InputEventMouseButton
	rel.pressed = false
	root.push_input(rel, true)


func _send_key(keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	root.push_input(ev)
	var rel := ev.duplicate() as InputEventKey
	rel.pressed = false
	root.push_input(rel)


func _shot(name_tag: String) -> void:
	if not capture_shots or DisplayServer.get_name() == "headless":
		return
	await process_frame
	await process_frame
	RenderingServer.force_draw(false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png(SHOT_DIR + name_tag + ".png")


func _run() -> void:
	print("[GM_TEST] 开始 GM 场景跳转专项验收...")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/.runtime/"))
	var config_mgr: Node = root.get_node("GameConfig")
	var save_mgr: Node = root.get_node("LoopSaveManager")
	var time_sys: Node = root.get_node("TimeSystem")
	var task_mgr: Node = root.get_node("TaskManager")
	var ui_mgr: Node = root.get_node("UIManager")

	_expect(save_mgr.get("storage_path") == ISOLATED_SAVE, "存档严格隔离至 gm_test_loop.json")
	save_mgr.set("autosave_enabled", false)
	save_mgr.call("reset_all_save")

	_expect(bool(config_mgr.call("is_gm_enabled")), "gm_tools 默认启用")
	var catalog: Array = config_mgr.call("get_gm_config").get("scenes", [])
	_expect(catalog.size() == 13, "GM 目录完整登记 S0–S12 共 13 个场景")

	# 1. StartupScreen 下呼出/关闭 GM，并直接从标题界面跨场跳入 S8 日升二手商店
	var startup_packed: PackedScene = load("res://scenes/main/StartupScreen.tscn") as PackedScene
	var startup: Control = startup_packed.instantiate() as Control
	root.add_child(startup)
	current_scene = startup
	await process_frame

	# 1a. 开场动画播放期间（phase != MENU）按 F1 呼出 GM 面板，左键点击面板按钮不被 StartupScreen._input 吞掉
	_send_key(KEY_F1)
	await process_frame
	var intro_gm_page: Control = ui_mgr.get("gm_overlay") as Control
	_expect(intro_gm_page != null and intro_gm_page.get_script() != null and intro_gm_page.get_child_count() > 0, "开场动画期间 F1 成功实例化完整 GM 面板")
	var intro_day2_btn: Button = intro_gm_page.find_child("DayBtn_2", true, false) as Button
	_expect(intro_day2_btn != null, "GM 面板内包含天数切换按钮 DayBtn_2")
	_send_click(intro_day2_btn.get_global_rect().get_center())
	await process_frame
	_expect(int(time_sys.get("current_day")) == 2 and int(startup.get("phase")) != 5, "开场动画期间点击 GM 按钮正常生效且不误触发跳过片头")
	ui_mgr.call("gm_set_time", 1, 1)
	_send_key(KEY_ESCAPE)
	await process_frame
	_expect(not bool(ui_mgr.call("is_gm_open")), "开场动画期间 Esc 正常关闭 GM 面板")

	(startup.get("_intro_tween") as Tween).kill()
	startup.call("_enter_menu")
	await process_frame

	var startup_gm_btn: Button = startup.get_node_or_null("MenuLayer/GmJumpButton") as Button
	_expect(startup_gm_btn != null and startup_gm_btn.visible, "标题菜单右上角显示 GM 跳转入口")

	_send_key(KEY_F1)
	await process_frame
	_expect(bool(ui_mgr.call("is_gm_open")) and bool(ui_mgr.call("has_modal")), "F1 在标题界面呼出 GM 面板")

	_send_key(KEY_ESCAPE)
	await process_frame
	_expect(not bool(ui_mgr.call("is_gm_open")), "Esc 在标题界面关闭 GM 面板")

	startup_gm_btn.pressed.emit()
	await process_frame
	var gm_page: Control = ui_mgr.get("gm_overlay") as Control
	_expect(gm_page != null, "点击标题 GM 按钮打开面板")
	var s8_btn: Button = gm_page.find_child("SceneBtn_S8", true, false) as Button
	_expect(s8_btn != null, "面板内存在 SceneBtn_S8")
	s8_btn.pressed.emit()
	await process_frame
	await process_frame
	await process_frame

	var main_node: Node = current_scene
	_expect(main_node != null and main_node.scene_file_path == "res://scenes/main/Main.tscn", "从标题直跳自动切入 Main.tscn")
	var world: Node2D = main_node.get("current_world") as Node2D
	_expect(world != null and String(world.get("scene_id")) == "S8" and String(world.get("world_kind")) == "SecondhandShop", "直达 S8 日升二手商店且未受开场过场拦截")
	_expect(not bool(ui_mgr.call("has_modal")), "跳转落地后无残留弹窗阻断移动")

	var hud: Control = main_node.get_node("UILayer/MainHUD") as Control
	var hud_gm_btn: Button = hud.get_node_or_null("GmJumpButton") as Button
	_expect(hud_gm_btn != null and hud_gm_btn.visible, "局内 MainHUD 显示 GM 跳转按钮")
	await _shot("01_s8_hud_gm_btn")

	# 2. 遍历全部 13 个场景跳转（含 S3 花坛落位及 S4/S5/S12 无视门禁进入）
	config_mgr.call("set_demo_mode_override", false)
	ui_mgr.call("gm_set_time", 9, 2) # D9 许雅禁足、张师傅住院
	var world_map: Dictionary = config_mgr.get("config_data").get("world_scenes", {})
	for idx: int in range(13):
		var sid: String = "S%d" % idx
		ui_mgr.call("gm_jump_to_scene", sid)
		await process_frame
		await physics_frame
		world = main_node.get("current_world") as Node2D
		_expect(world != null and String(world.get("scene_id")) == sid and String(world.get("world_kind")) == String(world_map[sid]), "GM 精确跳转至 %s (%s)" % [sid, String(world_map[sid])])
		var player: Node2D = world.get("player") as Node2D
		var p_half: Vector2 = player.call("get_foot_half_extents")
		var p_foot := Vector2(player.position.x, float(player.call("get_foot_y")))
		_expect(not bool(world.call("is_foot_blocked", p_foot, p_half)), "%s 落点不与障碍物穿模 (%s)" % [sid, str(p_foot)])
		if sid == "S3":
			_expect(absf(player.position.x - 2160.0) <= 140.0, "S3 直达花坛附近 (x=%.1f)" % player.position.x)

	# 3. 验证「时间 / 事件」双页切换及天数 / 时段 / 天气 / 昼夜 / 叙事状态实时切换
	_send_key(KEY_QUOTELEFT)
	await process_frame
	gm_page = ui_mgr.get("gm_overlay") as Control
	_expect(gm_page != null and not hud.visible, "~ 键打开 GM 面板并暂时隐藏底层 HUD")
	var time_page: Control = gm_page.find_child("TimePage", true, false) as Control
	var event_page: Control = gm_page.find_child("EventPage", true, false) as Control
	var tab_time_btn: Button = gm_page.find_child("TabTimeButton", true, false) as Button
	var tab_event_btn: Button = gm_page.find_child("TabEventButton", true, false) as Button
	_expect(time_page != null and event_page != null and tab_time_btn != null and tab_event_btn != null, "GM 面板包含时间与事件双界面页及切换按钮")
	_expect(time_page.visible and not event_page.visible and String(gm_page.get("current_page")) == "time", "GM 面板默认展示时间页")

	(gm_page.find_child("DayBtn_7", true, false) as Button).pressed.emit()
	(gm_page.find_child("SlotBtn_6", true, false) as Button).pressed.emit()
	await process_frame
	await _shot("02_gm_panel_d7_6")
	world = main_node.get("current_world") as Node2D
	_expect(int(time_sys.get("current_day")) == 7 and int(time_sys.get("current_slot")) == 6, "GM 切换时间至 D7_6")
	_expect(world.get_node("RainOverlay").visible and world.get_node("BackgroundNight").visible, "D7_6 实时激活暴雨层与夜景底图")
	_expect(not bool(task_mgr.call("has_pending_forced_event")), "默认开启免强制事件，不被剧情弹窗打断看景")

	# 3b. 点击切换至「事件」页，验证页面切换与事件页内控件交互
	_send_click(tab_event_btn.get_global_rect().get_center())
	await create_timer(0.2).timeout
	_expect(not time_page.visible and event_page.visible and String(gm_page.get("current_page")) == "event", "点击事件页签正常切换至事件调试页")
	await _shot("02b_gm_panel_events")
	var money_before: float = float(save_mgr.call("get_money"))
	var money_btn: Button = gm_page.find_child("GrantMoneyButton", true, false) as Button
	_send_click(money_btn.get_global_rect().get_center())
	await process_frame
	_expect(absf(float(save_mgr.call("get_money")) - (money_before + 50.0)) <= 0.01, "事件页点击零花钱按钮即时生效")

	_send_click(tab_time_btn.get_global_rect().get_center())
	await create_timer(0.2).timeout
	_expect(time_page.visible and not event_page.visible and String(gm_page.get("current_page")) == "time", "点击时间页签正常切回时间与场景页")

	(gm_page.find_child("DayBtn_1", true, false) as Button).pressed.emit()
	(gm_page.find_child("SlotBtn_2", true, false) as Button).pressed.emit()
	await process_frame
	_expect(not world.get_node("RainOverlay").visible and world.get_node("BackgroundDay").visible and not bool(save_mgr.call("get_flag", "monitor_broken", false)), "切回 D1_2 恢复晴天日景并清除 D7 监控损坏标记")

	# 4. 验证左/中/右快速横移
	(gm_page.find_child("AlignBtn_right", true, false) as Button).pressed.emit()
	await process_frame
	var right_x: float = (world.get("player") as Node2D).position.x
	_expect(not bool(ui_mgr.call("is_gm_open")) and right_x >= 2400.0, "移至右端将主角快速定位至全景右侧并关闭面板 (x=%.1f)" % right_x)

	ui_mgr.call("open_gm_panel")
	await process_frame
	gm_page = ui_mgr.get("gm_overlay") as Control
	(gm_page.find_child("AlignBtn_left", true, false) as Button).pressed.emit()
	await process_frame
	var left_x: float = (world.get("player") as Node2D).position.x
	_expect(left_x <= 650.0, "移至左端将主角快速定位至全景左侧 (x=%.1f)" % left_x)

	# 5. 验证特殊过场与花坛特写直达
	ui_mgr.call("open_gm_panel")
	await process_frame
	gm_page = ui_mgr.get("gm_overlay") as Control
	(gm_page.find_child("SpecialFlowerbedBtn", true, false) as Button).pressed.emit()
	await process_frame
	world = main_node.get("current_world") as Node2D
	_expect(String(world.get("scene_id")) == "S3" and bool(world.get("closeup_active")), "特殊入口直达 S3 花坛放大特写")

	ui_mgr.call("open_gm_panel")
	await process_frame
	gm_page = ui_mgr.get("gm_overlay") as Control
	(gm_page.find_child("SpecialSuspicionChaseBtn", true, false) as Button).pressed.emit()
	await process_frame
	world = main_node.get("current_world") as Node2D
	_expect(String(world.get("scene_id")) == "S2" and bool(time_sys.call("is_night_slot")), "怀疑被杀追击自动切入 S2 智勇家里屋夜景")
	_expect(not ui_mgr.get("overlay_stack").is_empty() and ui_mgr.get("overlay_stack").back().name == "SuspicionAlertOverlay", "特殊入口先展示满怀疑警告层 (SuspicionAlertOverlay)")
	var alert_overlay: Control = ui_mgr.get("overlay_stack").back() as Control
	alert_overlay.call("set_warning_time", 1.0)
	_send_key(KEY_ASCIITILDE)
	await process_frame
	gm_page = ui_mgr.get("gm_overlay") as Control
	_expect(gm_page != null and bool(ui_mgr.call("is_gm_open")), "满怀疑警告过场期间按 ~ (KEY_ASCIITILDE) 正常呼出 GM 面板")
	var close_btn: Button = gm_page.find_child("CloseButton", true, false) as Button
	_send_click(close_btn.get_global_rect().get_center())
	await process_frame
	_expect(not bool(ui_mgr.call("is_gm_open")) and not ui_mgr.get("overlay_stack").is_empty() and ui_mgr.get("overlay_stack").back().name == "SuspicionAlertOverlay", "警告过场期间点击 GM 面板按钮不被底层过场吞掉或误跳过")
	alert_overlay.call("finish_and_handoff", true)
	await process_frame
	_expect(not ui_mgr.get("overlay_stack").is_empty() and ui_mgr.get("overlay_stack").back().name == "SuspicionChaseOverlay", "满怀疑警告结束后无缝进入追击过场 (SuspicionChaseOverlay)")
	var chase_overlay: Control = ui_mgr.get("overlay_stack").back() as Control
	chase_overlay.call("set_timeline_time", 1.2)
	_send_key(KEY_F1)
	await process_frame
	gm_page = ui_mgr.get("gm_overlay") as Control
	_expect(gm_page != null and bool(ui_mgr.call("is_gm_open")), "追击过场期间按 F1 正常呼出 GM 面板")
	close_btn = gm_page.find_child("CloseButton", true, false) as Button
	_send_click(close_btn.get_global_rect().get_center())
	await process_frame
	_expect(not bool(ui_mgr.call("is_gm_open")) and not ui_mgr.get("overlay_stack").is_empty() and ui_mgr.get("overlay_stack").back().name == "SuspicionChaseOverlay", "追击过场期间点击 GM 面板按钮不被底层过场吞掉或误跳过")
	await _shot("03_suspicion_chase")

	ui_mgr.call("open_gm_panel")
	await process_frame
	gm_page = ui_mgr.get("gm_overlay") as Control
	(gm_page.find_child("SpecialSuspicionArchiveBtn", true, false) as Button).pressed.emit()
	await process_frame
	var end_page: Control = ui_mgr.get("overlay_stack").back() as Control if not ui_mgr.get("overlay_stack").is_empty() else null
	var expected_blood_stage: int = int(config_mgr.call("get_section", "suspicion_chase_cutscene").get("handoff_blood_stage", 1))
	_expect(
		end_page != null
		and end_page.name == "LoopEndOverlay"
		and String(end_page.get("_variant_id")) == "LOOP_MURDERED_EXPOSED"
		and int(end_page.get("_blood_stage")) == expected_blood_stage
		and bool(end_page.get("_started_at_shot2"))
		and bool(save_mgr.call("get_flag", "murdered", false)),
		"特殊入口直达怀疑被杀二阶段渗血卷宗结局"
	)

	ui_mgr.call("open_gm_panel")
	await process_frame
	gm_page = ui_mgr.get("gm_overlay") as Control
	(gm_page.find_child("SpecialOpeningBtn", true, false) as Button).pressed.emit()
	await process_frame
	_expect(not ui_mgr.get("overlay_stack").is_empty() and ui_mgr.get("overlay_stack").back().name == "OpeningCutsceneOverlay", "特殊入口直达开场五幕过场")

	ui_mgr.call("open_gm_panel")
	await process_frame
	gm_page = ui_mgr.get("gm_overlay") as Control
	(gm_page.find_child("SpecialVictoryBtn", true, false) as Button).pressed.emit()
	await process_frame
	_expect(not ui_mgr.get("overlay_stack").is_empty() and ui_mgr.get("overlay_stack").back().name == "LoopEndOverlay" and not bool(ui_mgr.get("overlay_stack").back().get("_is_death_mode")), "特殊入口直达真相查明胜利结局")

	ui_mgr.call("open_gm_panel")
	await process_frame
	gm_page = ui_mgr.get("gm_overlay") as Control
	(gm_page.find_child("SpecialStartupBtn", true, false) as Button).pressed.emit()
	await process_frame
	await process_frame
	_expect(current_scene != null and current_scene.scene_file_path == "res://scenes/main/StartupScreen.tscn", "特殊入口返回标题主菜单")

	_expect(FileAccess.get_sha256("res://data/config.json") == config_sha_before, "测试全程未改写 config.json")
	if FileAccess.file_exists(ISOLATED_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ISOLATED_SAVE))
	if FileAccess.file_exists(ISOLATED_SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ISOLATED_SETTINGS))

	if failures.is_empty():
		print("[GM_TEST] %d ASSERTIONS PASSED! ALL GM CHECKS PASSED!" % assertion_count)
		quit(0)
	else:
		print("[GM_TEST] FAILED %d / %d" % [failures.size(), assertion_count])
		quit(1)
