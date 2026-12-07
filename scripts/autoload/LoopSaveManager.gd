extends Node

signal loop_restarted(new_loop_count: int, reason: String)
signal money_changed(new_amount: float, delta: float)
signal save_loaded()

var persistent_data: Dictionary = {}
var run_data: Dictionary = {}
var storage_path: String = "user://save_loop.json"
var autosave_enabled: bool = true


func _ready() -> void:
	_reset_persistent()
	_reset_run()
	load_game()


func _reset_persistent() -> void:
	persistent_data = {"loop_count": 1, "unlocked_clues": [], "solved_recipes": [], "met_npcs": [], "npc_notes_unlocked": {}}


func _reset_run() -> void:
	run_data = {"money": float(GameConfig.get_section("economy").get("initial_money", 0.0)), "has_bought_tape": false, "accused_culprit_ids": [], "flags": {}, "inventory_items": GameConfig.config_data.get("initial_inventory", []).duplicate(), "components": {}}


func get_money() -> float:
	return float(run_data.get("money", 0.0))


func add_money(amount: float) -> bool:
	if not is_finite(amount) or get_money() + amount < -0.0001:
		return false
	run_data["money"] = snappedf(get_money() + amount, 0.01)
	money_changed.emit(get_money(), amount)
	return true


func set_flag(key: String, value: Variant) -> void:
	run_data["flags"][key] = value


func get_flag(key: String, default_value: Variant = false) -> Variant:
	return run_data.get("flags", {}).get(key, default_value)


func get_persistent_list(key: String) -> Array:
	return persistent_data.get(key, []).duplicate(true)


func remember(key: String, value: String) -> bool:
	if not persistent_data.get(key) is Array or value in persistent_data[key]:
		return false
	persistent_data[key].append(value)
	return true


func remember_note(npc_id: String, note: String) -> void:
	var notes: Dictionary = persistent_data["npc_notes_unlocked"]
	if not notes.has(npc_id):
		notes[npc_id] = []
	if note not in notes[npc_id]:
		notes[npc_id].append(note)


func get_notes(npc_id: String) -> Array:
	return persistent_data.get("npc_notes_unlocked", {}).get(npc_id, []).duplicate()


func get_component_state(component: String) -> Dictionary:
	return run_data.get("components", {}).get(component, {}).duplicate(true)


func set_component_state(component: String, state: Dictionary) -> void:
	run_data["components"][component] = state.duplicate(true)


func get_inventory() -> Array:
	return run_data.get("inventory_items", []).duplicate()


func grant_item(item_id: String) -> bool:
	if GameConfig.get_item_def(item_id).is_empty() or item_id in get_inventory():
		return false
	run_data["inventory_items"].append(item_id)
	return true


func consume_item(item_id: String) -> bool:
	if item_id not in get_inventory():
		return false
	run_data["inventory_items"].erase(item_id)
	return true


func buy_tape() -> bool:
	if bool(run_data.get("has_bought_tape", false)) or not add_money(-GameConfig.get_tape_target_price()):
		return false
	run_data["has_bought_tape"] = true
	grant_item("item_cassette_player")
	save_game()
	return true


func accuse(npc_ids: Array[String]) -> void:
	run_data["accused_culprit_ids"] = npc_ids.duplicate()
	save_game()


func get_ending_result() -> Dictionary:
	if GameConfig.is_demo_mode() and bool(get_flag("demo_death_settled", false)):
		var demo_overlay: Dictionary = GameConfig.get_demo_config().get("death_overlay", {})
		return {
			"success": false,
			"is_demo_death": true,
			"ending_id": String(get_flag("demo_ending_id", "DEMO_DEATH_6_TASKS")),
			"reason": String(demo_overlay.get("reason_label", "遭遇不测")),
			"money": get_money(),
			"has_bought_tape": bool(run_data.get("has_bought_tape", false)),
			"clues": get_persistent_list("unlocked_clues").size(),
			"demo_completed_c_tasks": int(get_component_state("tasks").get("demo_c_count", 0)),
			"demo_target_c_tasks": GameConfig.get_demo_target_c_tasks()
		}
	var rules: Dictionary = GameConfig.get_section("ending_rules")
	var truth_found: bool = true
	for clue_id: String in rules.get("core_clues", []):
		truth_found = truth_found and clue_id in get_persistent_list("unlocked_clues")
	var accused: Array = run_data.get("accused_culprit_ids", []).duplicate()
	var culprits: Array = rules.get("culprit_ids", []).duplicate()
	accused.sort()
	culprits.sort()
	var reason: String = "真相已被记录"
	if bool(get_flag("murdered", false)):
		reason = "遭遇不测"
	elif not bool(run_data.get("has_bought_tape", false)):
		reason = "未购买磁带播放器"
	elif not truth_found or accused != culprits:
		reason = "未能找出真凶"
	return {"success": reason == "真相已被记录", "reason": reason, "money": get_money(), "has_bought_tape": bool(run_data.get("has_bought_tape", false)), "clues": get_persistent_list("unlocked_clues").size()}


func restart_loop(reason: String = "manual") -> void:
	persistent_data["loop_count"] = int(persistent_data.get("loop_count", 1)) + 1
	_reset_run()
	# 信号订阅者各自重置，禁止跨单例改写私有状态。
	loop_restarted.emit(int(persistent_data["loop_count"]), reason)
	money_changed.emit(get_money(), 0.0)
	save_game()


func has_save_file() -> bool:
	if not FileAccess.file_exists(storage_path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(storage_path))
	return parsed is Dictionary and int(parsed.get("version", 0)) == 1 and parsed.get("persistent") is Dictionary and parsed.get("run") is Dictionary


func get_save_summary() -> Dictionary:
	var time_state: Dictionary = get_component_state("time")
	var slot: int = int(time_state.get("slot", 1))
	return {
		"loop_count": int(persistent_data.get("loop_count", 1)),
		"day": int(time_state.get("day", 1)),
		"slot": slot,
		"slot_label": GameConfig.get_slot_label(slot),
		"money": get_money(),
	}


func reset_all_save() -> void:
	_reset_persistent()
	_reset_run()
	# 与普通周目重启共用通知，各业务单例自行清除本轮状态。
	loop_restarted.emit(int(persistent_data["loop_count"]), "new_game")
	money_changed.emit(get_money(), 0.0)
	save_game()


func delete_save_file() -> void:
	if FileAccess.file_exists(storage_path):
		var error: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(storage_path))
		if error != OK:
			push_error("无法删除存档：%s" % error_string(error))
			return
	# 删除时禁止信号订阅者意外重新落盘，随后恢复原自动存档开关。
	var was_autosave_enabled: bool = autosave_enabled
	autosave_enabled = false
	_reset_persistent()
	_reset_run()
	loop_restarted.emit(int(persistent_data["loop_count"]), "delete_save")
	money_changed.emit(get_money(), 0.0)
	autosave_enabled = was_autosave_enabled


func save_game() -> void:
	if not autosave_enabled:
		return
	var folder: String = ProjectSettings.globalize_path(storage_path).get_base_dir()
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("无法创建存档目录")
		return
	var temp_path: String = storage_path + ".tmp"
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_error("无法写入存档")
		return
	file.store_string(JSON.stringify({"version": 1, "persistent": persistent_data, "run": run_data}))
	file.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp_path), ProjectSettings.globalize_path(storage_path)) != OK:
		push_error("无法原子替换存档")


func load_game() -> void:
	if not FileAccess.file_exists(storage_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(storage_path))
	if not parsed is Dictionary or int(parsed.get("version", 0)) != 1:
		push_warning("存档无效，使用初始状态；原文件保留")
		return
	var state: Dictionary = parsed
	if not state.get("persistent") is Dictionary or not state.get("run") is Dictionary:
		push_warning("存档缺少字段，使用初始状态")
		return
	persistent_data.merge(state["persistent"], true)
	run_data.merge(state["run"], true)
	save_loaded.emit()
