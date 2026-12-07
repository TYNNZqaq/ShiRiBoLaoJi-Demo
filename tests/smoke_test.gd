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


func _init() -> void:
	visual = "--visual" in OS.get_cmdline_user_args()
	call_deferred("_run_all_tests")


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
	save_mgr = root.get_node("LoopSaveManager")
	time_sys = root.get_node("TimeSystem")
	task_mgr = root.get_node("TaskManager")
	clue_mgr = root.get_node("ClueManager")
	npc_mgr = root.get_node("NpcManager")
	demo_day_guard = root.get_node_or_null("DemoDayOneGuard")
	_expect(demo_day_guard != null, "Autoload DemoDayOneGuard (Demo特供)")
	_expect(bool(config_mgr.get("config_data").get("demo_mode", {}).get("enabled", false)), "默认开启 Demo 模式")
	config_mgr.call("set_demo_mode_override", false)
	# 测试只使用项目内独立存档，不覆盖玩家 user:// 存档。
	save_mgr.storage_path = "res://tests/" + ".runtime/smoke_loop.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/.runtime/"))
	save_mgr.autosave_enabled = false
	save_mgr.restart_loop("smoke_formal_baseline")
	var fixture: Dictionary = {"version": 1, "persistent": {"loop_count": 1, "unlocked_clues": [], "solved_recipes": [], "met_npcs": [], "npc_notes_unlocked": {}}, "run": save_mgr.run_data.duplicate(true)}
	var file: FileAccess = FileAccess.open(save_mgr.storage_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(fixture))
	file.close()
	save_mgr.load_game()
	save_mgr.autosave_enabled = true
	time_sys.day10_settlement_reached.connect(_on_settlement_counted)
	_test_data_and_timeline()
	_test_d1_d4_events()
	_test_meals_and_play_talks()
	_test_all_c_tasks()
	_test_replacements()
	_test_deduction()
	_test_monitor_and_npc_gates()
	_test_ending_and_persistence()
	await _test_scenes_and_ui()
	await _test_startup_screen()
	await _test_character_integration()
	await _test_player_npc_anti_clipping()
	config_mgr.call("clear_demo_mode_override")
	# Cross-day fixtures are independent of the optional one-day Demo cap.
	if demo_day_guard != null:
		demo_day_guard.call("set_lock_override", false)
	await _test_demo_c_task_pipeline()
	await _test_actor_ground_contact()
	await _test_demo_npc_dialogues()
	if demo_day_guard != null:
		demo_day_guard.call("clear_lock_override")
	await _test_demo_day_one_boundary()
	await _test_death_ending_animation()
	if failures.is_empty():
		print("[SMOKE] %d ASSERTIONS PASSED" % assertion_count)
		print("[SMOKE] ALL TESTS PASSED!")
		quit(0)
	else:
		print("[SMOKE] FAILED COUNT = %d / %d" % [failures.size(), assertion_count])
		quit(1)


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
	_expect(is_equal_approx(player_a.position.x, 2580.0), "S0 from_tram 出生点落位")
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
	(world_tram.get_node("PlayerZhiyong") as Node2D).position = Vector2(2050.0, 1080.0)
	world_tram.call("_update_seal_label_proximity", true)
	_expect(seal_label.visible, "靠近电车道口时封条文字浮现")
	# 验证楼梯间楼层选择面板（无场景禁选，有场景可选）
	main_scene.call("change_world_scene", "S10", "from_gulin")
	await process_frame
	_expect(is_equal_approx((main_scene.get("current_world").get_node("PlayerZhiyong") as Node2D).position.x, 1660.0), "S10 from_gulin 出生点落位")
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
	var player_save_path: String = "user://save_loop.json"
	var player_save_exists: bool = FileAccess.file_exists(player_save_path)
	var player_save_hash: String = FileAccess.get_sha256(player_save_path) if player_save_exists else ""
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
	_expect(is_zero_approx(save_mgr.get_money()) and save_mgr.run_data["flags"].is_empty(), "重置金额及全部临时标记")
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
	_expect(FileAccess.file_exists(player_save_path) == player_save_exists and (not player_save_exists or FileAccess.get_sha256(player_save_path) == player_save_hash), "启动、跳过与彻底清档均未改变玩家 user:// 存档")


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
			_expect(night_anchor != null and night_anchor.avatar.modulate.is_equal_approx(Color(0.76, 0.83, 0.96, 1.0)) and night_anchor.modulate == Color.WHITE, "夜晚只调制角色立绘")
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
	# 2. 最窄140px室内走廊（GulinHome）前后绕行畅通验证
	var gulin_world: Node2D = await _character_world("S5", 2, 2)
	_expect(gulin_world != null, "防穿模窄走廊测试加载 GulinHome")
	if gulin_world != null:
		var g_player: CharacterBody2D = gulin_world.player as CharacterBody2D
		var g_anchor: Node2D = _character_find_anchor(gulin_world, "wanqing")
		if g_anchor == null and not _character_world_anchors(gulin_world).is_empty():
			g_anchor = _character_world_anchors(gulin_world)[0]
		_expect(g_anchor != null, "GulinHome 存在驻场NPC用于窄走廊绕行测试")
		if g_anchor != null:
			g_anchor.position = Vector2(1500.0, 1090.0)
			for pass_y: float in [gulin_world.player.walking_bounds.position.y + 4.0, gulin_world.player.walking_bounds.end.y - 4.0]:
				g_player.position = Vector2(1340.0, pass_y)
				await physics_frame
				for _step: int in range(38):
					g_player.velocity = Vector2(540.0, 0.0)
					g_player.move_and_slide()
				_expect(g_player.position.x > 1620.0, "140px最窄走廊可从NPC前后顺畅绕行 y=" + str(pass_y))
		gulin_world.queue_free()
		await process_frame
		await process_frame
	_expect(save_mgr.storage_path == "res://tests/.runtime/smoke_loop.json", "防穿模测试全程使用隔离存档")
	print("[SMOKE] 防穿模验收：脚底StaticBody2D阻挡、身侧站定交互、防卡死推离、140px窄走廊绕行、三线合一Z-Sort")


func _test_demo_c_task_pipeline() -> void:
	print("[SMOKE] 13/13 Demo 六任务闭环、九场景几何、死亡盖章与一键取缔")
	var isolated_path: String = "res://tests/.runtime/smoke_loop.json"
	_expect(save_mgr.get("storage_path") == isolated_path, "Demo 专项严格使用隔离存档")
	if save_mgr.get("storage_path") != isolated_path:
		return
	var user_path: String = "user://save_loop.json"
	var user_exists: bool = FileAccess.file_exists(user_path)
	var user_hash: String = FileAccess.get_sha256(user_path) if user_exists else ""
	var config_hash: String = FileAccess.get_sha256("res://data/config.json")
	_expect(bool(config_mgr.call("is_demo_mode")), "clear_demo_mode_override 恢复磁盘默认 Demo")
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
	_expect(ui_mgr.get("overlay_stack").size() == 1 and ui_mgr.get("overlay_stack").back() == transition and is_equal_approx(float(transition.call("get_timeline_time")), 4.80), "三镜头自然完成后在同一覆层进入结算")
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
	_expect(ui_mgr.get("overlay_stack").size() == 1 and ui_mgr.get("overlay_stack").back() == transition and is_equal_approx(float(transition.call("get_timeline_time")), 4.80), "左键立即加速宿命过场且不叠加弹窗")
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
	save_mgr.call("restart_loop", "smoke_demo_ready")
	_expect(bool(config_mgr.call("is_demo_mode")) and FileAccess.get_sha256("res://data/config.json") == config_hash, "运行时一键取缔不修改磁盘配置，结束恢复默认Demo")
	_expect(FileAccess.file_exists(user_path) == user_exists and (not user_exists or FileAccess.get_sha256(user_path) == user_hash), "Demo 完成、返回标题、读档和取缔全程未触碰玩家存档")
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
	_expect(slot.has_node("StudioSealStamp") and is_equal_approx(slot.rotation_degrees, -7.2) and slot.pivot_offset == Vector2(176, 176), "制作组印章槽位与-7.2度手工倾角")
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
	var hint: Control = ground_main.get_node("UILayer/MainHUD/ControlsHintBackdrop") as Control
	_expect(hint.position.y + hint.size.y <= 200.0, "操作说明移至顶部，保持真实路面与脚部无遮挡")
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
			_expect(measured >= 1200.0 and measured <= 1280.0, "旧悬空坐标经过行走约束回到路面 %s/x%.0f" % [kind, x])
			if sample["id"] == "S0" and x >= 2380.0:
				_expect(measured >= 1276.0, "主角在楼梯前只走底部路面")
			if sample["id"] == "S0" and x >= 1925.0 and x <= 2320.0:
				_expect(measured >= 1248.0, "主角不能走进花坛墙体投影")
			if sample["id"] == "S6" and ((x >= 100.0 and x <= 1130.0) or (x >= 1960.0 and x <= 2520.0)):
				_expect(measured >= 1268.0, "主角避开自行车架/球台底座投影")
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
	var user_path: String = "user://save_loop.json"
	var user_exists: bool = FileAccess.file_exists(user_path)
	var user_hash: String = FileAccess.get_sha256(user_path) if user_exists else ""
	var protected_hashes: Dictionary = {}
	for path: String in ["res://data/config.json", "res://data/tasks_c.json", "res://data/events_d1_d4.json"]:
		protected_hashes[path] = FileAccess.get_sha256(path)
	config_mgr.call("clear_demo_mode_override")
	demo_day_guard.call("set_lock_override", false)
	_expect(bool(config_mgr.call("is_demo_dialogue_enabled")), "默认启用独立 Demo 暂替对白")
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
	_expect(page_count == 89 and table.get("visits", {}).size() == 25 and table.get("play_talks", {}).size() == 6 and table.get("actions", {}).size() == 6 and table.get("events", {}).size() == 9, "方案完整89拍：25拜访、6玩伴、6生活动作、9事件及兜底")
	var ambient: Dictionary = config_mgr.call("get_section", "scene_npcs").get("ambient_residents", {})
	var ambient_count: int = 0
	var ambient_ids: Array[String] = []
	_expect(ambient.size() == 9, "全9物理场景均配置常驻入口")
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
		_expect(body.position == Vector2(556, 876) and body.size == Vector2(780, 78), "Demo 羊皮纸安全区 " + task_id)
		_expect(body.get_theme_font_size("font_size") == 24 and body.get_theme_color("font_color") == Color("322820") and body.get_theme_font("font") == ui_mgr.call("get_dialogue_font"), "Demo 24px文楷深褐墨水 " + task_id)
		_expect(body.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT and body.vertical_alignment == VERTICAL_ALIGNMENT_TOP and body.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART, "Demo 左上对齐自动换行 " + task_id)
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
	_expect((teardown.get_node("BodyLabel") as Label).position == Vector2(556, 876) and teardown.get("pages") == table["tasks"]["C-01"]["first"] and int(teardown.get("page_index")) == 0, "重新开启恢复Demo首拍与安全区")
	ui_mgr.call("close_all")
	config_mgr.call("set_demo_mode_override", false)
	_expect(not bool(config_mgr.call("is_demo_dialogue_enabled")) and config_mgr.call("resolve_demo_dialogue_pages", "heyigang", {"kind": "task", "id": "C-01"}, true) == ["无"], "set_demo_mode_override(false)一键回退单字无")
	ui_mgr.call("show_dialogue_overlay", "heyigang", "何一刚", {"kind": "task", "id": "C-01"})
	teardown = ui_mgr.get("overlay_stack").back() as Control
	_expect_formal_dialogue(teardown)
	config_mgr.call("clear_demo_mode_override")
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
	_expect(save_mgr.get("storage_path") == isolated_path and FileAccess.file_exists(user_path) == user_exists and (not user_exists or FileAccess.get_sha256(user_path) == user_hash), "对白全部流程保持隔离且玩家存档未变")
	print("[SMOKE] 暂替对白覆盖：14/14首做与复刷；%d/9场景，%d常驻入口，%d人物；%d拍，最长%d/56字" % [ambient.size(), ambient_count, ambient_ids.size(), page_count, max_length])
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
	_expect(body.text == "无" and dialogue.get("pages") == ["无"] and int(dialogue.get("page_index")) == 0, "正式模式仅一拍无占位")
	_expect(body.position == Vector2(510, 854) and body.size == Vector2(880, 100) and body.get_theme_font_size("font_size") == 36, "正式模式原始Rect2(510,854,880,100)与36px")
	_expect(body.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and body.vertical_alignment == VERTICAL_ALIGNMENT_CENTER and body.get_theme_color("font_color") == Color("322820"), "正式模式原有居中与墨色")
	_expect((dialogue.get_node("ConfirmHint") as Label).text == "点击 / Enter 确认", "正式模式确认提示不带翻页")


func _test_death_ending_animation() -> void:
	print("[SMOKE] 死亡结局专项：4.80s / 60fps 九阶段、双态资产、确定性倒拖与快进")
	var assertion_start: int = assertion_count
	var failure_start: int = failures.size()
	var isolated_path: String = "res://tests/.runtime/smoke_loop.json"
	_expect(save_mgr.get("storage_path") == isolated_path, "死亡动画严格使用隔离存档")
	if save_mgr.get("storage_path") != isolated_path:
		return
	var user_path: String = "user://save_loop.json"
	var user_exists: bool = FileAccess.file_exists(user_path)
	var user_hash: String = FileAccess.get_sha256(user_path) if user_exists else ""
	var config_hash: String = FileAccess.get_sha256("res://data/config.json")
	var settings: Dictionary = config_mgr.call("get_section", "death_ending")
	_expect(not settings.is_empty(), "death_ending 顶层配置存在")
	if settings.is_empty():
		return
	var timeline: Dictionary = settings["timeline"]
	var layout: Dictionary = settings["layout"]
	var variants: Dictionary = settings["variants"]
	var assets: Dictionary = settings["assets"]
	var asset_keys: Array[String] = ["shot1_milk_bedside", "shot2_wood_desk_bg", "archive_sheet", "studio_seal_stamp", "stamp_press_body"]
	var formal_flags: Array[String] = ["uses_formal_milk_art", "uses_formal_desk_art", "uses_formal_archive_art", "uses_formal_seal_art", "uses_formal_stamp_body_art"]
	var sizes: Array[Vector2] = [Vector2(1920, 1080), Vector2(1920, 1080), Vector2(1120, 760), Vector2(640, 640), Vector2(640, 640)]
	_expect(settings["studio_credit"] == "哇星大帅 大彤大 睦子米 制作", "制作组署名逐字精确")
	_expect(is_equal_approx(float(timeline["total_duration_sec"]), 4.80) and int(settings["fps"]) == 60, "全片 4.80s / 60fps 共288帧")
	_expect(is_equal_approx(float(settings["skip_guard_sec"]), 0.22), "快进防误触窗口0.22s")
	_expect(Vector2(float(layout["seal_center"][0]), float(layout["seal_center"][1])) == Vector2(1215, 650) and is_equal_approx(float(layout["seal_rotation_deg"]), -7.2), "配置固定盖章中心及倾角")
	_expect(is_equal_approx(float(timeline["shot2_silence_end_sec"]) - float(timeline["shot2_silence_start_sec"]), 0.20), "档案到下压前保留0.20s蓄力拍")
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
	# Pre-Roll / 1A / 1B: sample the three distinct eyelid endpoints, not a monotonic fade.
	overlay.call("set_timeline_time", 0.20)
	var blur: ShaderMaterial = _death_node(overlay, "BlurDimBackdrop").material as ShaderMaterial
	_expect(int(overlay.get("death_phase")) == 0 and not milk.visible and not desk.visible and not buttons.visible, "PREROLL只显示模糊压暗世界")
	_expect(fade.color.a > 0.5 and float(blur.get_shader_parameter("blur_amount")) > 1.7 and float(blur.get_shader_parameter("dim_amount")) > 0.5, "0.20s二次缓入模糊与暖黑沉降")
	overlay.call("set_timeline_time", 0.65)
	_expect(int(overlay.get("death_phase")) == 1 and milk.visible and not desk.visible and base.scale.x > 1.0 and base.scale.x < 1.012, "1A牛奶切入与Cubic-Out微推")
	_expect(whisper.modulate.a > 0.5 and whisper.text == variants["DEMO_DEATH_6_TASKS"]["whisper_subtitle"] and whisper.get_theme_font("font").resource_path == "res://assets/fonts/SourceHanSerifSC-Medium.otf", "低语使用配置原文及思源宋体")
	_expect(is_zero_approx(ghost.modulate.a) and is_equal_approx(float(eyelids.get_shader_parameter("openness")), 1.0), "1A尚无重影、眼睑全开")
	await _capture("11_death_shot1_milk")
	overlay.call("set_timeline_time", 1.10)
	var first_blink: float = float(eyelids.get_shader_parameter("openness"))
	_expect(int(overlay.get("death_phase")) == 2 and ghost.modulate.a > 0.1 and ghost.position.length() > 1.0 and is_equal_approx(first_blink, 0.52), "1B正弦重影与第一次沉重半阖0.52")
	overlay.call("set_timeline_time", 1.28)
	var reopened: float = float(eyelids.get_shader_parameter("openness"))
	_expect(reopened > first_blink and is_equal_approx(reopened, 0.70), "1.28s挣扎微睁回弹0.70，眨眼曲线非单调")
	overlay.call("set_timeline_time", 1.72)
	_expect(is_zero_approx(float(eyelids.get_shader_parameter("openness"))), "1.72s第二次失力闭死")
	overlay.call("set_timeline_time", 1.80)
	_expect(is_zero_approx(float(eyelids.get_shader_parameter("openness"))) and is_equal_approx(fade.color.a, 1.0) and is_zero_approx(whisper.modulate.a), "闭死后保持0.23s纯暖黑，低语归零")
	# 2A / 2B: paper must really fade in with its blood material and leave the seal area clear.
	overlay.call("set_timeline_time", 1.95)
	_expect(int(overlay.get("death_phase")) == 3 and desk.visible and not milk.visible and sheet.position == Vector2(400, 148) and is_zero_approx(sheet.modulate.a), "2A暖黑极点切木桌，纸张从y148开始落桌")
	overlay.call("set_timeline_time", 2.05)
	_expect(sheet.position.y > 130.0 and sheet.position.y < 148.0 and sheet.scale.x > 1.0 and sheet.modulate.a > 0.0 and sheet.modulate.a < 1.0, "毛边纸擦桌落定过程中位置、缩放、透明度联动")
	_expect(is_equal_approx(float(blood.get_shader_parameter("paper_opacity")), sheet.modulate.a), "纸张自定义Shader同步实际淡入透明度")
	overlay.call("set_timeline_time", 2.22)
	_expect(sheet.position == Vector2(400, 130) and sheet.scale == Vector2.ONE and is_equal_approx(sheet.modulate.a, 1.0) and is_zero_approx(body.modulate.a), "0.26s内纸张落定，文字尚未显影")
	_expect(int(blood.get_shader_parameter("blood_stage")) == 1 and is_zero_approx(float(blood.get_shader_parameter("blood_intensity"))), "落桌时干血stage1、强度0")
	overlay.call("set_timeline_time", 2.47)
	_expect(int(overlay.get("death_phase")) == 4 and header.modulate.a > 0.4 and is_zero_approx(body.modulate.a), "2B第一拍眉题及标题显影，正文等待第二拍")
	overlay.call("set_timeline_time", 2.70)
	_expect(is_equal_approx(header.modulate.a, 1.0) and body.modulate.a > 0.4 and body.modulate.a < 1.0 and is_equal_approx(float(blood.get_shader_parameter("blood_intensity")), 0.5), "第二拍正文显影、0.70s干血渐渗中点0.5")
	overlay.call("set_timeline_time", 3.05)
	_expect(is_equal_approx(float(blood.get_shader_parameter("blood_intensity")), 1.0) and is_equal_approx(body.modulate.a, 1.0), "3.05s干血渐渗达到1.0，笔录完整定格")
	_expect(body.size.x <= 540.0 and body.position.x + body.size.x + sheet.position.x < 1035.0 and body.position.y + body.size.y + sheet.position.y < 890.0, "正文严格避开右下盖章区及档案边缘")
	_expect(body.get_line_count() <= body.get_visible_line_count() and body.text.contains("6 / 6") and body.text.contains("50.00"), "Demo档案六任务/50元统计及结语完整可读")
	var still_position: Vector2 = sheet.position
	var still_text: Color = body.modulate
	overlay.call("set_timeline_time", 3.14)
	_expect(sheet.position == still_position and body.modulate == still_text and not press.visible and not seal.visible, "蓄力拍保持纸张与笔录静止，章具尚未出现")
	# 3A / 3B: a physical body approaches first; the ink appears at the exact impact instant.
	overlay.call("set_timeline_time", 3.21)
	_expect(int(overlay.get("death_phase")) == 5 and press.visible and press.scale.x > 2.0 and not seal.visible and death_signals.is_empty() and demo_signals.is_empty(), "3A Quint-In悬压迫近，尚未咬墨或发信号")
	var approach_center: Vector2 = press.position + press.size * 0.5
	overlay.call("set_timeline_time", 3.26)
	_expect((press.position + press.size * 0.5).distance_to(Vector2(1215, 650)) < approach_center.distance_to(Vector2(1215, 650)) and press.scale.x < 2.0, "章具末段迅速加速逼近目标")
	overlay.call("set_timeline_time", 3.27)
	_expect(int(overlay.get("death_phase")) == 6 and seal.visible and seal.position == Vector2(1039, 474) and seal.size == Vector2(352, 352) and seal.position + seal.size * 0.5 == Vector2(1215, 650), "3.27s零延迟咬墨，352方印精确中心(1215,650)")
	_expect(seal.pivot_offset == Vector2(176, 176) and is_equal_approx(seal.rotation_degrees, -7.2) and press.scale.is_equal_approx(Vector2(0.96, 0.96)), "居中枢轴/-7.2度手工倾角/章体0.96压实")
	_expect(local_signals == ["DEMO_DEATH_6_TASKS"] and death_signals == local_signals and demo_signals == local_signals, "触纸本地信号及两个UIManager信号各精确一次")
	var expected_shake: Array[Vector2] = [Vector2(7, -6), Vector2(-8, 5), Vector2(5, -4), Vector2(-3, 2), Vector2.ZERO]
	for frame: int in range(5):
		overlay.call("set_timeline_time", 3.27 + float(frame) / 60.0 + 0.001)
		_expect(archive.position == expected_shake[frame], "硬切衰减震屏第%d帧%s" % [frame + 1, expected_shake[frame]])
	overlay.call("set_timeline_time", 3.28)
	_expect((_death_node(overlay, "ImpactCrimsonFlash") as ColorRect).color.a > 0.1 and _death_node(overlay, "StampDustPulse").visible, "重砸瞬帧暗红微脉动与尘环生效")
	await _capture("12_death_shot3_impact")
	# 3C / 3D: three sticky frames, a lift to the upper right, then unobscured controls.
	for frame: int in range(3):
		overlay.call("set_timeline_time", 3.35 + float(frame) / 60.0)
		_expect(int(overlay.get("death_phase")) == 7 and archive.position == Vector2.ZERO and press.position + press.size * 0.5 == Vector2(1215, 650) and press.scale.is_equal_approx(Vector2(0.96, 0.96)), "拔章前粘滞第%d帧固定压实，震屏已归零" % (frame + 1))
	overlay.call("set_timeline_time", 3.50)
	_expect(press.visible and press.position.x + press.size.x * 0.5 > 1215.0 and press.position.y + press.size.y * 0.5 < 650.0 and press.modulate.a < 1.0 and seal.visible, "3C章具向右上抬升放大淡出，朱砂烙印常驻")
	overlay.call("set_timeline_time", 3.80)
	_expect(not press.visible and not _death_node(overlay, "StampDropShadow").visible and seal.visible and seal.modulate.is_equal_approx(Color.WHITE) and not buttons.visible, "拔章完成后0.43s朱砂留白")
	overlay.call("set_timeline_time", 4.05)
	_expect(int(overlay.get("death_phase")) == 8 and buttons.visible and is_zero_approx(buttons.modulate.a) and restart.disabled and back.disabled, "3D双铭牌开始浮现，初始不接收点击")
	overlay.call("set_timeline_time", 4.20)
	_expect(buttons.modulate.a > 0.0 and buttons.modulate.a < 1.0 and buttons.position.y > 922.0 and not restart.disabled and not back.disabled, "Sine-Out浮现及四分之一进度交互门槛")
	overlay.call("set_timeline_time", 4.80)
	_expect(is_equal_approx(buttons.modulate.a, 1.0) and buttons.position + restart.position == Vector2(620, 922) and restart.size == Vector2(320, 86) and buttons.position + back.position == Vector2(980, 922) and back.size == Vector2(320, 86), "4.80s按钮精确Rect2(620/980,922,320,86)")
	_expect(buttons.position.y > sheet.position.y + sheet.size.y and not restart.disabled and not back.disabled and restart.text == "翻回七月一日" and back.text == "返回标题", "双按钮位于纸张下方零遮挡且文案精确")
	_expect(restart.focus_mode == Control.FOCUS_ALL and restart.has_focus() and restart.focus_neighbor_right == restart.get_path_to(back) and back.focus_neighbor_left == back.get_path_to(restart), "4.65s后键盘焦点与左右邻居就绪")
	_expect(not _death_node(overlay, "SkipHintLabel").visible and bool(ui_mgr.call("has_modal")), "最终隐藏跳过提示，结算仍为强制模态")
	var expected_phases: Array[String] = ["PREROLL", "SHOT1_MILK_IN", "SHOT1_DROWSY", "SHOT2_SHEET_DROP", "SHOT2_ARCHIVE", "SHOT3_STAMP_DOWN", "SHOT3_IMPACT", "SHOT3_LIFT_HOLD", "SHOT3_SETTLEMENT"]
	_expect(phase_names == expected_phases, "九阶段顺序与death_phase_changed信号完整一致")
	await _capture("13_death_sealed_final")
	# Scrub every 60fps sample both ways. Hidden layers are included, so prior times cannot leak state.
	var forward_samples: Array[Dictionary] = []
	for frame: int in range(289):
		overlay.call("set_timeline_time", float(frame) / 60.0)
		forward_samples.append(_death_snapshot(overlay))
	for frame: int in range(288, -1, -1):
		overlay.call("set_timeline_time", float(frame) / 60.0)
		_expect(_death_snapshot(overlay) == forward_samples[frame], "正放/倒拖确定性F%03d" % frame)
	_expect(death_signals.size() == 1 and demo_signals.size() == 1 and local_signals.size() == 1, "重复跨过触纸和倒拖不会重复发出盖章信号")
	for unused: int in range(2):
		overlay.call("skip_to_stamped")
	_expect(is_equal_approx(float(overlay.call("get_timeline_time")), 4.80) and seal.visible and death_signals.size() == 1 and demo_signals.size() == 1, "反复快进幂等定格且绝不漏章/重发信号")
	# Each missing formal PNG independently falls back; remaining imported PNGs keep their formal path.
	for missing: int in range(asset_keys.size()):
		var overrides: Dictionary = {asset_keys[missing]: "res://tests/.runtime/missing_death_" + asset_keys[missing] + ".png"}
		overlay = ui_mgr.call("show_death_ending", {"variant": "DEMO_DEATH_6_TASKS", "completed_c_tasks": 6, "asset_overrides": overrides}) as Control
		overlay.set_process(false)
		for index: int in range(asset_keys.size()):
			_expect(bool(overlay.get(formal_flags[index])) == (index != missing and ResourceLoader.exists(String(assets[asset_keys[index]]))), "逐张缺图独立回退 %s / %s" % [asset_keys[missing], asset_keys[index]])
		overlay.call("skip_to_stamped")
		_expect(_death_node(overlay, "StudioSealSlot").visible and _death_node(overlay, "StudioSealSlot").position + Vector2(176, 176) == Vector2(1215, 650), "缺图仍完成同一盖章落位 " + asset_keys[missing])
	var all_missing: Dictionary = {}
	for key: String in assets:
		all_missing[key] = "res://tests/.runtime/missing_all_" + key + ".png"
	overlay = ui_mgr.call("show_death_ending", {"variant": "DEMO_DEATH_6_TASKS", "completed_c_tasks": 6, "asset_overrides": all_missing}) as Control
	overlay.set_process(false)
	for flag: String in formal_flags:
		_expect(not bool(overlay.get(flag)), "全缺图启用程序化资产 " + flag)
	for frame: int in range(289):
		overlay.call("set_timeline_time", float(frame) / 60.0)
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
		_expect(is_equal_approx(float(overlay.call("get_timeline_time")), 4.80) and _death_node(overlay, "StudioSealSlot").visible and not (_death_node(overlay, "RestartDemoButton") as Button).disabled, "左键/Space/Enter/Esc越过守卫后瞬时完整定格 " + str(index))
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
	_expect(is_equal_approx(float(overlay.call("get_timeline_time")), 4.80) and (_death_node(overlay, "ArchiveTitleLabel") as Label).text == "暗 夜 封 存 · 破绽与灭口" and (_death_node(overlay, "WhisperSubtitle") as Label).text == variants["LOOP_MURDERED_EXPOSED"]["whisper_subtitle"], "灭口变体字幕及标题切换，0.50s快进至4.80s")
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
	_expect(overlay.name == "LoopEndOverlay" and is_equal_approx(float(overlay.call("get_timeline_time")), 4.80) and (_death_node(overlay, "ArchiveTitleLabel") as Label).text == variants["DEMO_DEATH_6_TASKS"]["archive_title"], "08兼容入口skip_transition直接定格同一Demo标题")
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
	overlay.call("set_timeline_time", 4.80)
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
	_expect(FileAccess.file_exists(user_path) == user_exists and (not user_exists or FileAccess.get_sha256(user_path) == user_hash), "全部死亡/快进/返回/胜利流程均未改写玩家存档")
	if failures.size() == failure_start:
		print("[SMOKE] 死亡九阶段 PASS: " + " -> ".join(expected_phases))
		print("[SMOKE] 死亡结局专项：%d ASSERTIONS PASSED（289时刻倒拖/全回退、5帧震屏、3帧粘滞、单次信号、4种输入、3种变体、胜利回归）" % (assertion_count - assertion_start))
	else:
		print("[SMOKE] 死亡结局专项：FAILED COUNT = %d / %d" % [failures.size() - failure_start, assertion_count - assertion_start])


func _death_node(overlay: Control, node_name: String) -> Control:
	return overlay.find_child(node_name, true, false) as Control


func _death_snapshot(overlay: Control) -> Dictionary:
	var sample: Dictionary = {"phase": overlay.get("death_phase")}
	for name: String in ["BlurDimBackdrop", "Shot1MilkContainer", "MilkBedsideBase", "MilkGhostLayer", "WhisperSubtitle", "EyelidVignette", "Shot2DeskRoot", "WoodDeskBg", "ArchiveDeskContainer", "ArchiveSheet", "ArchiveTextGroup", "ArchiveHeaderLabel", "ArchiveTitleLabel", "ArchiveDivider", "ArchiveBodyLabel", "StampDropShadow", "StudioSealSlot", "StampDustPulse", "StampPressBody", "WarmBlackFade", "ImpactCrimsonFlash", "SkipHintLabel", "SettlementButtonBar", "RestartDemoButton", "ReturnTitleButton"]:
		var node: Control = _death_node(overlay, name)
		var state: Dictionary = {"position": node.position, "size": node.size, "scale": node.scale, "rotation": node.rotation, "modulate": node.modulate, "visible": node.visible}
		if node is ColorRect:
			state["color"] = (node as ColorRect).color
		if node is Label:
			state["text"] = (node as Label).text
		if node is Button:
			state["disabled"] = (node as Button).disabled
			state["focus_mode"] = (node as Button).focus_mode
		var material: ShaderMaterial = node.material as ShaderMaterial
		if material != null:
			for parameter: String in (["openness"] if name == "EyelidVignette" else (["blood_stage", "blood_intensity", "paper_opacity"] if name == "ArchiveSheet" else ["blur_amount", "dim_amount"])):
				state[parameter] = material.get_shader_parameter(parameter)
		sample[name] = state
	return sample


func _test_demo_day_one_boundary() -> void:
	print("[SMOKE] Demo 特供专项：首日全部时段结束阻断进入第 2 天并直接进入死亡结局")
	var isolated_path: String = "res://tests/.runtime/smoke_loop.json"
	_expect(save_mgr.get("storage_path") == isolated_path, "首日封顶测试严格使用隔离存档")
	if save_mgr.get("storage_path") != isolated_path:
		return
	var user_path: String = "user://save_loop.json"
	var user_exists: bool = FileAccess.file_exists(user_path)
	var user_hash: String = FileAccess.get_sha256(user_path) if user_exists else ""
	config_mgr.call("clear_demo_mode_override")
	demo_day_guard.call("clear_lock_override")
	_expect(bool(demo_day_guard.call("is_day_one_lock_active")) and int(demo_day_guard.call("get_max_playable_day")) == 1, "默认启用 Demo 首日封顶特供规则")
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
	_expect(FileAccess.file_exists(user_path) == user_exists and (not user_exists or FileAccess.get_sha256(user_path) == user_hash), "首日封顶测试全程未触碰玩家存档")
	print("[SMOKE] Demo 首日封顶专项 PASS：D1_7 跳过/睡觉/未满6任务/满6任务重合去重/取缔跨入 D2_1 全部通过")
