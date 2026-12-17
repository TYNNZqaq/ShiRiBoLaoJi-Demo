extends Node

signal configuration_loaded()

var config_data: Dictionary = {}
var items_by_id: Dictionary = {}
var demo_dialogues: Dictionary = {}
var _demo_mode_override: Variant = null


func _ready() -> void:
	config_data = load_table("config")
	# 独立暂替表允许物理删除；缺失时直接恢复正式占位，不报缺表错误。
	var temp_table: String = String(config_data.get("demo_mode", {}).get("temp_dialogues_table", "demo_dialogues"))
	if FileAccess.file_exists("res://data/" + temp_table + ".json"):
		demo_dialogues = load_table(temp_table)
	for entry: Dictionary in load_table("items").get("items", []):
		items_by_id[String(entry.get("id", ""))] = entry
	configuration_loaded.emit()


func load_table(table_name: String) -> Dictionary:
	var path: String = "res://data/" + table_name + ".json"
	if not FileAccess.file_exists(path):
		push_error("缺少数据表：" + path)
		return {}
	var parser: JSON = JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Dictionary:
		push_error("数据表格式错误：" + path)
		return {}
	var result: Dictionary = parser.data
	if result.is_empty():
		push_error("数据表为空：" + path)
	return result


func get_section(section: String) -> Dictionary:
	return config_data.get(section, {}).duplicate(true)


func get_tape_target_price() -> float:
	return float(config_data.get("economy", {}).get("tape_target_price", 50.0))


func set_demo_mode_override(enabled: bool) -> void:
	_demo_mode_override = enabled


func clear_demo_mode_override() -> void:
	_demo_mode_override = null


func is_demo_mode() -> bool:
	if _demo_mode_override != null:
		return bool(_demo_mode_override)
	return bool(config_data.get("demo_mode", {}).get("enabled", false))


func get_demo_config() -> Dictionary:
	return get_section("demo_mode")


func get_gm_config() -> Dictionary:
	return get_section("gm_tools")


func is_gm_enabled() -> bool:
	return bool(config_data.get("gm_tools", {}).get("enabled", false))


func is_demo_dialogue_enabled() -> bool:
	return is_demo_mode() and bool(config_data.get("demo_mode", {}).get("use_temp_dialogues", true)) and not demo_dialogues.is_empty()


func resolve_demo_dialogue_pages(speaker_id: String, payload: Dictionary, is_repeat_task: bool = false) -> Array[String]:
	if not is_demo_dialogue_enabled():
		var fixed: String = String(config_data.get("dialogue_hard_constraint", {}).get("fixed_body_text", "无"))
		return [fixed]
	var kind: String = String(payload.get("kind", ""))
	var raw_pages: Array = []
	match kind:
		"task":
			var task_id: String = String(payload.get("id", ""))
			var entry: Dictionary = demo_dialogues.get("tasks", {}).get(task_id, {})
			var key: String = "repeat" if (is_repeat_task and entry.has("repeat")) else "first"
			raw_pages = entry.get(key, [])
		"event":
			var event_id: String = String(payload.get("id", ""))
			raw_pages = demo_dialogues.get("events", {}).get(event_id, [])
		"play_talk":
			var target_npc: String = String(payload.get("npc_id", speaker_id))
			raw_pages = demo_dialogues.get("play_talks", {}).get(target_npc, [])
			if raw_pages.is_empty():
				raw_pages = demo_dialogues.get("visits", {}).get(target_npc, [])
		"visit", "inquiry":
			var visit_npc: String = String(payload.get("npc_id", speaker_id))
			raw_pages = demo_dialogues.get("visits", {}).get(visit_npc, [])
		"meal":
			var meal_key: String = "meal_" + String(payload.get("meal", "lunch"))
			raw_pages = demo_dialogues.get("actions", {}).get(meal_key, [])
		"sleep", "monitor", "buy_tape", "hospital":
			raw_pages = demo_dialogues.get("actions", {}).get(kind, [])
		"shop_inspect":
			var target: String = String(payload.get("target", "chat"))
			raw_pages = demo_dialogues.get("actions", {}).get("shop_inspect_" + target, [])
	if raw_pages.is_empty() and not speaker_id.is_empty():
		raw_pages = demo_dialogues.get("visits", {}).get(speaker_id, [])
	if raw_pages.is_empty():
		raw_pages = demo_dialogues.get("fallback", ["今天院里挺忙的，去别处转转吧。"])
	var pages: Array[String] = []
	for line: Variant in raw_pages:
		var text: String = String(line).strip_edges()
		if not text.is_empty():
			pages.append(text)
	if pages.is_empty():
		pages.append("今天院里挺忙的，去别处转转吧。")
	return pages


func get_demo_target_c_tasks() -> int:
	return maxi(1, int(config_data.get("demo_mode", {}).get("c_task_target_count", 6)))


func get_monitor_replay_cost() -> float:
	return float(config_data.get("economy", {}).get("monitor_replay_cost", 0.5))


func get_slot_label(slot_index: int) -> String:
	return String(config_data.get("time_rules", {}).get("slot_labels", {}).get(str(slot_index), ""))


func get_item_def(item_id: String) -> Dictionary:
	return items_by_id.get(item_id, {}).duplicate(true)


func get_all_items() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Dictionary in items_by_id.values():
		result.append(entry.duplicate(true))
	return result
