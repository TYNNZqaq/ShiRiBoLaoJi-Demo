extends Node

signal daily_pool_updated()
signal task_accepted(task_id: String)
signal task_replaced(old_id: String, new_id: String, remaining_swaps: int)
signal task_completed(task_id: String, reward_money: float, granted_clues: Array[String])
signal active_tasks_changed()
signal demo_c_task_progress_changed(completed_count: int, target_count: int)
signal demo_death_triggered(ending_id: String, completed_count: int)

signal event_completed(event_id: String)
signal action_rejected(reason: String)

var tasks_c_by_id: Dictionary = {}
var events_by_id: Dictionary = {}
var accepted_task_ids: Array[String] = []
var backup_task_ids: Array[String] = []
var completed_today_ids: Array[String] = []
var first_done_in_loop_ids: Array[String] = []
var completed_event_ids: Array[String] = []
var replaced_task_ids: Array[String] = []
var swaps_used_today: int = 0
var replaced_unfinished_count: int = 0
var pool_day: int = 0
var demo_completed_c_tasks_count: int = 0
var _completing_task: bool = false


func _ready() -> void:
	for entry: Dictionary in GameConfig.load_table("tasks_c").get("tasks", []):
		tasks_c_by_id[String(entry.get("id", ""))] = entry
	for table: String in ["events_d1_d4", "events_d5_d10"]:
		for entry: Dictionary in GameConfig.load_table(table).get("events", []):
			events_by_id[String(entry.get("id", ""))] = entry
	TimeSystem.day_changed.connect(refresh_daily_tasks)
	TimeSystem.time_slot_changed.connect(_on_slot_changed)
	LoopSaveManager.loop_restarted.connect(_on_loop_restarted)
	LoopSaveManager.save_loaded.connect(_restore)
	_restore()


func _restore() -> void:
	var state: Dictionary = LoopSaveManager.get_component_state("tasks")
	accepted_task_ids.assign(state.get("accepted", []))
	backup_task_ids.assign(state.get("backup", []))
	completed_today_ids.assign(state.get("completed", []))
	first_done_in_loop_ids.assign(state.get("first", []))
	completed_event_ids.assign(state.get("events", []))
	replaced_task_ids.assign(state.get("replaced", []))
	swaps_used_today = int(state.get("swaps", 0))
	replaced_unfinished_count = replaced_task_ids.size()
	pool_day = int(state.get("day", 0))
	demo_completed_c_tasks_count = maxi(0, int(state.get("demo_c_count", 0)))
	refresh_daily_tasks(TimeSystem.current_day)
	demo_c_task_progress_changed.emit(demo_completed_c_tasks_count, GameConfig.get_demo_target_c_tasks())


func _store() -> void:
	replaced_unfinished_count = replaced_task_ids.size()
	LoopSaveManager.set_component_state("tasks", {"accepted": accepted_task_ids, "backup": backup_task_ids, "completed": completed_today_ids, "first": first_done_in_loop_ids, "events": completed_event_ids, "swaps": swaps_used_today, "replaced": replaced_task_ids, "day": pool_day, "demo_c_count": demo_completed_c_tasks_count})


func _window_matches(task: Dictionary, day: int, slot: int = -1) -> bool:
	var windows: Array = task.get("open_windows", [])
	if GameConfig.is_demo_mode() and bool(GameConfig.get_demo_config().get("unlock_broad_c_pool", true)):
		if not task.has("demo_open_windows"):
			return not task.is_empty() and day >= 1 and day <= 10 and (slot < 0 or (slot >= 1 and slot <= 7))
		windows = task["demo_open_windows"]
	for window: Dictionary in windows:
		if _numbers_include(window.get("days", []), day) and (slot < 0 or _numbers_include(window.get("slots", []), slot)):
			return true
	return false


func _ordered_task_ids() -> Array[String]:
	var result: Array[String] = []
	if GameConfig.is_demo_mode():
		for task_id: String in GameConfig.get_demo_config().get("preferred_initial_tasks", []):
			if tasks_c_by_id.has(task_id) and task_id not in first_done_in_loop_ids and task_id not in result:
				result.append(task_id)
		for task_id: String in tasks_c_by_id:
			if task_id not in first_done_in_loop_ids and task_id not in result:
				result.append(task_id)
	for task_id: String in tasks_c_by_id:
		if task_id not in result:
			result.append(task_id)
	return result


func get_max_daily_swaps() -> int:
	var rules: Dictionary = GameConfig.get_demo_config() if GameConfig.is_demo_mode() else GameConfig.get_section("task_rules")
	return maxi(0, int(rules.get("max_daily_swaps", 2)))


func get_max_unfinished_swaps() -> int:
	var rules: Dictionary = GameConfig.get_demo_config() if GameConfig.is_demo_mode() else GameConfig.get_section("task_rules")
	return maxi(0, int(rules.get("max_unfinished_swaps", 2)))


func _numbers_include(values: Array, expected: int) -> bool:
	# JSON 数字读入为 float；Array.has 对整数和浮点数采用严格类型匹配。
	for value: Variant in values:
		if int(value) == expected:
			return true
	return false


func refresh_daily_tasks(day: int) -> void:
	if pool_day == day:
		daily_pool_updated.emit()
		return
	pool_day = day
	accepted_task_ids.clear()
	backup_task_ids.clear()
	completed_today_ids.clear()
	replaced_task_ids.clear()
	swaps_used_today = 0
	var initial_cap: int = int(GameConfig.get_demo_config().get("initial_accepted_count", 3)) if GameConfig.is_demo_mode() else 2
	for task_id: String in _ordered_task_ids():
		if _window_matches(tasks_c_by_id[task_id], day, TimeSystem.current_slot):
			if accepted_task_ids.size() < initial_cap:
				accepted_task_ids.append(task_id)
			else:
				backup_task_ids.append(task_id)
	_store()
	daily_pool_updated.emit()
	active_tasks_changed.emit()


func accept_task(task_id: String) -> bool:
	if not tasks_c_by_id.has(task_id) or task_id in accepted_task_ids or task_id in completed_today_ids or not _window_matches(tasks_c_by_id[task_id], TimeSystem.current_day, TimeSystem.current_slot) or accepted_task_ids.size() >= int(GameConfig.get_section("task_rules").get("max_active_tasks_grid", 9)):
		return false
	accepted_task_ids.append(task_id)
	backup_task_ids.erase(task_id)
	_store()
	task_accepted.emit(task_id)
	active_tasks_changed.emit()
	LoopSaveManager.save_game()
	return true


func replace_task(old_task_id: String, new_task_id: String) -> bool:
	if old_task_id not in accepted_task_ids or new_task_id not in backup_task_ids or swaps_used_today >= get_max_daily_swaps() or replaced_unfinished_count >= get_max_unfinished_swaps() or old_task_id in completed_today_ids:
		return false
	var index: int = accepted_task_ids.find(old_task_id)
	accepted_task_ids[index] = new_task_id
	backup_task_ids.erase(new_task_id)
	backup_task_ids.append(old_task_id)
	replaced_task_ids.erase(old_task_id)
	replaced_task_ids.append(new_task_id)
	swaps_used_today += 1
	_store()
	task_replaced.emit(old_task_id, new_task_id, get_max_daily_swaps() - swaps_used_today)
	active_tasks_changed.emit()
	LoopSaveManager.save_game()
	return true


func try_replace_task_at(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= accepted_task_ids.size() or backup_task_ids.is_empty():
		return false
	return replace_task(accepted_task_ids[slot_index], backup_task_ids[0])


func has_pending_forced_event() -> bool:
	if UIManager.gm_suppress_forced_events:
		return false
	if GameConfig.is_demo_mode() and bool(GameConfig.get_demo_config().get("suppress_forced_events", true)):
		return false
	for event: Dictionary in get_available_events():
		if event.get("trigger_mode", "") == "forced":
			return true
	return false


func can_complete_task(task_id: String) -> bool:
	return not _completing_task and task_id in accepted_task_ids and task_id not in completed_today_ids and _window_matches(tasks_c_by_id.get(task_id, {}), TimeSystem.current_day, TimeSystem.current_slot) and not TimeSystem.settlement_reached and not has_pending_forced_event()


func complete_task(task_id: String) -> Dictionary:
	if not can_complete_task(task_id):
		return {}
	_completing_task = true
	var task: Dictionary = tasks_c_by_id[task_id]
	var first: bool = task_id not in first_done_in_loop_ids
	var reward: float = float(task.get("reward_money", 0.0))
	var clues: Array[String] = []
	# 先提交任务状态，防止确认连击或信号重入导致重复结算。
	completed_today_ids.append(task_id)
	accepted_task_ids.erase(task_id)
	replaced_task_ids.erase(task_id)
	if first:
		first_done_in_loop_ids.append(task_id)
		if ClueManager.unlock_clue(String(task.get("first_clue_id", ""))):
			clues.append(String(task["first_clue_id"]))
	LoopSaveManager.add_money(reward)
	NpcManager.record_help(String(task["npc_id"]))
	NpcManager.change_affection(String(task["npc_id"]), int(GameConfig.get_section("npc_rules").get("task_affection", 5)))
	if GameConfig.is_demo_mode():
		demo_completed_c_tasks_count += 1
	var demo_death: bool = GameConfig.is_demo_mode() and demo_completed_c_tasks_count >= GameConfig.get_demo_target_c_tasks()
	var ending_id: String = String(GameConfig.get_demo_config().get("demo_death_ending_id", "DEMO_DEATH_6_TASKS"))
	if demo_death:
		LoopSaveManager.set_flag("demo_death_settled", true)
		LoopSaveManager.set_flag("demo_ending_id", ending_id)
		LoopSaveManager.set_flag("murdered", true)
	_store()
	if GameConfig.is_demo_mode():
		demo_c_task_progress_changed.emit(demo_completed_c_tasks_count, GameConfig.get_demo_target_c_tasks())
	task_completed.emit(task_id, reward, clues)
	active_tasks_changed.emit()
	TimeSystem.advance_slot()
	if demo_death:
		TimeSystem.mark_demo_settlement_reached()
		_store()
		LoopSaveManager.save_game()
	_completing_task = false
	# 同步信号处理期间刷新过的任务锚点须在事务完成后恢复可交互状态。
	active_tasks_changed.emit()
	if demo_death:
		demo_death_triggered.emit(ending_id, demo_completed_c_tasks_count)
		return {"money": reward, "clues": clues, "is_first_time": first, "demo_death_triggered": true}
	return {"money": reward, "clues": clues, "is_first_time": first}


func get_available_events(scene_id: String = "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for event: Dictionary in events_by_id.values():
		var slots: Array = event.get("slots", [int(event.get("slot", 1))])
		if int(event.get("day", 0)) == TimeSystem.current_day and _numbers_include(slots, TimeSystem.current_slot) and String(event["id"]) not in completed_event_ids and (scene_id.is_empty() or event.get("scene_id", "") == scene_id):
			result.append(event.duplicate(true))
	return result


func complete_event(event_id: String) -> bool:
	var event: Dictionary = {}
	for available: Dictionary in get_available_events():
		if available.get("id", "") == event_id:
			event = available
	if event.is_empty() or TimeSystem.settlement_reached:
		return false
	if event.get("trigger_mode", "") == "play_talk" and not TimeSystem.try_play_talk():
		return false
	if event.get("scene_id", "") == "S2" and TimeSystem.can_take_meal():
		TimeSystem.try_take_meal("lunch" if TimeSystem.current_slot in [3, 4] else "dinner")
	completed_event_ids.append(event_id)
	for clue_id: String in event.get("reward_clues", []):
		ClueManager.unlock_clue(clue_id)
	for item_id: String in event.get("reward_items", []):
		LoopSaveManager.grant_item(item_id)
	NpcManager.mark_npc_met(String(event.get("speaker_id", "")))
	_store()
	event_completed.emit(event_id)
	# 玩耍主事件先结算线索，再允许本格内三次额外交谈，离开时统一消耗本格。
	if event.get("trigger_mode", "") == "forced" and TimeSystem.current_slot == 5:
		LoopSaveManager.set_flag("play_event_waiting", true)
	else:
		TimeSystem.advance_slot(int(event.get("cost_slots", 1)))
	LoopSaveManager.save_game()
	return true


func get_expected_income_summary() -> Dictionary:
	var gain: float = 0.0
	for task_id: String in accepted_task_ids:
		gain += float(tasks_c_by_id[task_id].get("reward_money", 0.0))
	return {"pending_gain": gain, "pending_loss": 0.0}


func reset_for_new_loop() -> void:
	first_done_in_loop_ids.clear()
	completed_event_ids.clear()
	demo_completed_c_tasks_count = 0
	pool_day = 0
	refresh_daily_tasks(1)
	demo_c_task_progress_changed.emit(0, GameConfig.get_demo_target_c_tasks())


func _on_loop_restarted(_count: int, _reason: String) -> void:
	reset_for_new_loop()


func _on_slot_changed(day: int, _slot: int, _night: bool) -> void:
	# 已接任务保留到当天结束；备选池仅显示当前窗口可接任务。
	backup_task_ids.clear()
	for task_id: String in _ordered_task_ids():
		if task_id not in accepted_task_ids and task_id not in completed_today_ids and _window_matches(tasks_c_by_id[task_id], day, TimeSystem.current_slot):
			backup_task_ids.append(task_id)
	_store()
	var hooks: Dictionary = GameConfig.load_table("events_d5_d10").get("system_hooks", {})
	var current_hook: Dictionary = hooks.get("day_" + str(day), {})
	for key: String in current_hook:
		if key not in ["free_slots", "settlement_slot"]:
			LoopSaveManager.set_flag(key, current_hook[key])
	if day >= int(GameConfig.get_section("monitor_rules").get("repair_day", 8)) and bool(LoopSaveManager.get_flag("zhang_visits_qualified", false)):
		LoopSaveManager.set_flag("zhang_discharged", true)
		LoopSaveManager.set_flag("zhang_repaired_monitor", true)
		LoopSaveManager.set_flag("monitor_broken", false)
	daily_pool_updated.emit()


func pass_time() -> bool:
	if has_pending_forced_event() or TimeSystem.settlement_reached:
		TimeSystem.check_forced_events()
		return false
	LoopSaveManager.set_flag("play_event_waiting", false)
	TimeSystem.advance_slot()
	return true


func resolve_action(context: Dictionary) -> Dictionary:
	if has_pending_forced_event() or TimeSystem.settlement_reached:
		return {"success": false, "message": "请先完成当前关键事件"}
	var kind: String = String(context.get("kind", ""))
	var npc_id: String = String(context.get("npc_id", ""))
	var spend_slot: bool = true
	var message: String = "事项已记录"
	match kind:
		"meal":
			var meal_type: String = "lunch" if TimeSystem.current_slot in [3, 4] else "dinner"
			if not TimeSystem.try_take_meal(meal_type):
				return {"success": false, "message": "午晚饭每天仅选一餐，且须在饭点参与"}
			npc_id = "zhengxiuxiu"
			message = "今天已参与一餐"
		"visit":
			var entry: Dictionary = NpcManager.can_enter_home(npc_id)
			if not bool(entry.get("allowed", false)):
				return {"success": false, "message": entry.get("reject_reason", "")}
			NpcManager.change_affection(npc_id, int(GameConfig.get_section("npc_rules").get("talk_affection", 2)))
		"play_talk":
			var spoken_key: String = "play_spoken_" + TimeSystem.get_time_key()
			var spoken: Array = LoopSaveManager.get_flag(spoken_key, [])
			if npc_id in spoken:
				return {"success": false, "message": "本时段已与此人交谈"}
			if not TimeSystem.try_play_talk():
				return {"success": false, "message": "玩耍时间结束，本时段最多与三人交谈"}
			spoken.append(npc_id)
			LoopSaveManager.set_flag(spoken_key, spoken)
			NpcManager.change_affection(npc_id, int(GameConfig.get_section("npc_rules").get("talk_affection", 2)))
			spend_slot = false
			message = "交谈已记录 · 剩余 %d 次" % (3 - TimeSystem.play_talks_used_in_slot)
		"monitor":
			if bool(LoopSaveManager.get_flag("monitor_broken", false)):
				return {"success": false, "message": "监控在暴雨后损坏，需张师傅修理"}
			if not LoopSaveManager.add_money(-GameConfig.get_monitor_replay_cost()):
				return {"success": false, "message": "余额不足，无法查看监控"}
			for clue_id: String in GameConfig.get_section("monitor_rules").get("reward_clues", []):
				ClueManager.unlock_clue(clue_id)
			message = "回放线索已记入线索本"
		"hospital":
			if not NpcManager.visit_zhang_hospital():
				return {"success": false, "message": "张师傅尚未住院，或今日已探望"}
			message = "探望已记录 · 连续 %d 天" % int(LoopSaveManager.get_flag("zhang_visit_streak", 0))
		"buy_tape":
			if not LoopSaveManager.buy_tape():
				return {"success": false, "message": "余额不足，或本轮已购买"}
			return {"success": true, "message": "已购买磁带播放器", "settlement": true}
		"shop_inspect":
			spend_slot = false
			# Shop-only speaker IDs must never enter the 31-person case roster.
			npc_id = ""
			message = "打量了一番店里的九十年代旧物件"
		"sleep":
			if TimeSystem.current_slot != 7:
				return {"success": false, "message": "19:00 后才能睡觉；可先完成其他事项"}
			npc_id = "he_zhiyong"
			message = "新的一天开始了"
		"tram":
			return {"success": TimeSystem.current_day == 10, "message": "警戒线内请谨慎调查" if TimeSystem.current_day == 10 else "施工 / 安全封条，过不去"}
		"inquiry":
			if TimeSystem.current_day != 10:
				return {"success": false, "message": "当前没有可询问的现场人员"}
		_:
			return {"success": false, "message": "当前事项尚未开放"}
	if not npc_id.is_empty():
		NpcManager.mark_npc_met(npc_id)
	if spend_slot:
		TimeSystem.advance_slot()
	LoopSaveManager.save_game()
	return {"success": true, "message": message}
