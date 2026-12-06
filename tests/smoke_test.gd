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
	# 测试只使用项目内独立存档，不覆盖玩家 user:// 存档。
	save_mgr.storage_path = "res://tests/" + ".runtime/smoke_loop.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/.runtime/"))
	save_mgr.autosave_enabled = false
	save_mgr.restart_loop("smoke_isolation")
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
	save_mgr.add_money(30.0)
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
	_expect(is_equal_approx(save_mgr.get_money() - before, 1.5), "点击一次结算，重复确认不重复奖励")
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


func _capture(filename: String) -> void:
	if not visual:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var folder: String = "res://tests/screenshots/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var image: Image = root.get_texture().get_image()
	_expect(image != null and image.save_png(folder + filename + ".png") == OK, "保存界面截图 " + filename)
