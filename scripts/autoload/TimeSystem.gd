extends Node

signal time_slot_changed(day: int, slot: int, is_night: bool)
signal day_changed(new_day: int)
signal forced_event_triggered(event_id: String)
signal play_talk_count_changed(remaining: int)
signal day10_settlement_reached()

var current_day: int = 1
var current_slot: int = 1
var play_talks_used_in_slot: int = 0
var meal_taken_today: bool = false
var settlement_reached: bool = false
var day_rollover_interceptor: Callable


func _ready() -> void:
	LoopSaveManager.loop_restarted.connect(_on_loop_restarted)
	LoopSaveManager.save_loaded.connect(_restore)
	_restore()


func _restore() -> void:
	var state: Dictionary = LoopSaveManager.get_component_state("time")
	current_day = clampi(int(state.get("day", 1)), 1, 10)
	current_slot = clampi(int(state.get("slot", 1)), 1, 7)
	meal_taken_today = bool(state.get("meal", false))
	play_talks_used_in_slot = clampi(int(state.get("talks", 0)), 0, 3)
	settlement_reached = bool(state.get("settled", false))


func _store() -> void:
	LoopSaveManager.set_component_state("time", {"day": current_day, "slot": current_slot, "meal": meal_taken_today, "talks": play_talks_used_in_slot, "settled": settlement_reached})


func get_time_key() -> String:
	return "D%d_%d" % [current_day, current_slot]


func is_night_slot() -> bool:
	return current_slot >= int(GameConfig.get_section("time_rules").get("night_start_slot", 6))


func is_rain_day() -> bool:
	return current_day == int(GameConfig.get_section("time_rules").get("rain_day", 7))


func is_free_slot(day: int = -1, slot: int = -1) -> bool:
	var check_day: int = current_day if day < 0 else day
	var check_slot: int = current_slot if slot < 0 else slot
	return "D%d_%d" % [check_day, check_slot] not in GameConfig.get_section("time_rules").get("critical_slots", [])


func get_remaining_free_slots() -> int:
	var count: int = 0
	for day: int in range(current_day, 11):
		for slot: int in range(1, 8):
			if (day > current_day or slot >= current_slot) and is_free_slot(day, slot):
				count += 1
	return count


func can_take_meal() -> bool:
	return not meal_taken_today and current_slot in [3, 4, 6, 7] and not settlement_reached


func try_take_meal(meal_type: String) -> bool:
	if not can_take_meal() or (meal_type == "lunch" and current_slot not in [3, 4]) or (meal_type == "dinner" and current_slot not in [6, 7]) or meal_type not in ["lunch", "dinner"]:
		return false
	meal_taken_today = true
	_store()
	return true


func is_play_slot() -> bool:
	return current_slot == 5 or (current_day in [1, 2, 3] and current_slot == 7)


func try_play_talk() -> bool:
	var limit: int = int(GameConfig.get_section("time_rules").get("play_max_talks", 3))
	if not is_play_slot() or play_talks_used_in_slot >= limit or settlement_reached:
		return false
	play_talks_used_in_slot += 1
	_store()
	play_talk_count_changed.emit(limit - play_talks_used_in_slot)
	return true


func reset_play_talk_count() -> void:
	play_talks_used_in_slot = 0
	_store()
	play_talk_count_changed.emit(3)


func check_forced_events() -> void:
	if GameConfig.is_demo_mode() and bool(GameConfig.get_demo_config().get("suppress_forced_events", true)):
		return
	for event: Dictionary in TaskManager.get_available_events():
		if event.get("trigger_mode", "") == "forced":
			forced_event_triggered.emit(String(event["id"]))


func mark_demo_settlement_reached() -> void:
	if settlement_reached:
		return
	settlement_reached = true
	_store()


func advance_slot(steps: int = 1) -> void:
	if steps <= 0 or settlement_reached:
		return
	for step: int in range(steps):
		if current_day == 10 and current_slot == 7:
			_settle()
			break
		current_slot += 1
		play_talks_used_in_slot = 0
		if current_slot > 7:
			if day_rollover_interceptor.is_valid():
				current_slot = 7
				if bool(day_rollover_interceptor.call(current_day)):
					_store()
					break
				current_slot = 8
			current_slot = 1
			current_day += 1
			meal_taken_today = false
			day_changed.emit(current_day)
		_store()
		time_slot_changed.emit(current_day, current_slot, is_night_slot())
		check_forced_events()
		if TaskManager.has_pending_forced_event():
			break
		if current_day == 10 and current_slot == 7:
			_settle()
			break
	LoopSaveManager.save_game()


func _settle() -> void:
	if settlement_reached:
		return
	# 第六项若恰在 D10_6 完成，也只走 Demo 结算信号。
	if GameConfig.is_demo_mode() and bool(LoopSaveManager.get_flag("demo_death_settled", false)):
		mark_demo_settlement_reached()
		return
	settlement_reached = true
	_store()
	day10_settlement_reached.emit()


func reset_to_d1() -> void:
	current_day = 1
	current_slot = 1
	meal_taken_today = false
	play_talks_used_in_slot = 0
	settlement_reached = false
	_store()
	day_changed.emit(1)
	time_slot_changed.emit(1, 1, false)


func _on_loop_restarted(_count: int, _reason: String) -> void:
	reset_to_d1()
