extends Node

signal npc_met(npc_id: String)
signal affection_changed(npc_id: String, new_value: int)

var npcs_by_id: Dictionary = {}
var run_affection: Dictionary = {}


func _ready() -> void:
	for entry: Dictionary in GameConfig.load_table("npcs").get("npcs", []):
		npcs_by_id[String(entry.get("id", ""))] = entry
	LoopSaveManager.loop_restarted.connect(_on_loop_restarted)
	LoopSaveManager.save_loaded.connect(_restore)
	_restore()


func _restore() -> void:
	run_affection = LoopSaveManager.get_component_state("npc").get("affection", {})


func mark_npc_met(npc_id: String) -> void:
	if not npcs_by_id.has(npc_id):
		return
	if LoopSaveManager.remember("met_npcs", npc_id):
		npc_met.emit(npc_id)
	for note: String in npcs_by_id[npc_id].get("notes", []):
		LoopSaveManager.remember_note(npc_id, note)


func is_npc_met(npc_id: String) -> bool:
	return npc_id in LoopSaveManager.get_persistent_list("met_npcs")


func change_affection(npc_id: String, delta: int) -> void:
	if not npcs_by_id.has(npc_id):
		return
	mark_npc_met(npc_id)
	run_affection[npc_id] = clampi(get_affection(npc_id) + delta, 0, 100)
	LoopSaveManager.set_component_state("npc", {"affection": run_affection})
	affection_changed.emit(npc_id, get_affection(npc_id))


func get_affection(npc_id: String) -> int:
	return int(run_affection.get(npc_id, 0))


func give_gift(npc_id: String, item_id: String) -> bool:
	var item: Dictionary = GameConfig.get_item_def(item_id)
	if not npcs_by_id.has(npc_id) or item.get("category", "") != "gift" or not LoopSaveManager.consume_item(item_id):
		return false
	change_affection(npc_id, int(item.get("affection_bonus", 0)))
	LoopSaveManager.save_game()
	return true


func record_help(npc_id: String) -> void:
	LoopSaveManager.set_flag("help_" + npc_id, int(LoopSaveManager.get_flag("help_" + npc_id, 0)) + 1)


func can_enter_home(npc_id: String) -> Dictionary:
	var npc: Dictionary = npcs_by_id.get(npc_id, {})
	if npc.is_empty():
		return {"allowed": false, "reject_reason": "住户资料尚未开放"}
	if GameConfig.is_demo_mode() and bool(GameConfig.get_demo_config().get("bypass_hospital_and_home_gates", true)):
		return {"allowed": true, "reject_reason": ""}
	var reason: String = ""
	if npc.get("household_id", "") == "home_gu" and TimeSystem.current_day == 10 and int(LoopSaveManager.get_flag("help_gulin", 0)) < 1:
		reason = "需要此前帮助过顾琳"
	elif npc.get("enter_rule", "") == "d9_affection_20" and TimeSystem.current_day == 9 and get_affection(npc_id) < int(GameConfig.get_section("npc_rules").get("xuya_home_affection", 20)):
		reason = "许雅被禁足，需要更高好感度"
	elif npc.get("enter_rule", "") == "d3_d10_hospital" and TimeSystem.current_day >= 3 and not bool(LoopSaveManager.get_flag("zhang_discharged", false)):
		reason = "张师傅正在住院，请从商业街前往医院"
	return {"allowed": reason.is_empty(), "reject_reason": reason}


func visit_zhang_hospital() -> bool:
	if TimeSystem.current_day < 3 or int(LoopSaveManager.get_flag("zhang_last_visit", 0)) == TimeSystem.current_day:
		return false
	var last_day: int = int(LoopSaveManager.get_flag("zhang_last_visit", 0))
	var streak: int = int(LoopSaveManager.get_flag("zhang_visit_streak", 0)) + 1 if last_day == TimeSystem.current_day - 1 else 1
	LoopSaveManager.set_flag("zhang_visit_streak", streak)
	LoopSaveManager.set_flag("zhang_last_visit", TimeSystem.current_day)
	if streak >= int(GameConfig.get_section("npc_rules").get("zhang_visit_days", 3)):
		LoopSaveManager.set_flag("zhang_visits_qualified", true)
	mark_npc_met("zhang_shifu")
	change_affection("zhang_shifu", int(GameConfig.get_section("npc_rules").get("task_affection", 5)))
	return true


func get_npcs_by_household(household_id: String, include_group_alias: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for npc: Dictionary in npcs_by_id.values():
		if npc.get("household_id", "") == household_id and (include_group_alias or not bool(npc.get("is_group_alias", false))):
			result.append(npc.duplicate(true))
	return result


func _on_loop_restarted(_count: int, _reason: String) -> void:
	run_affection.clear()
	LoopSaveManager.set_component_state("npc", {"affection": {}})
