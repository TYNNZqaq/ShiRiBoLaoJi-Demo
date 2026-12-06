extends Node

signal configuration_loaded()

var config_data: Dictionary = {}
var items_by_id: Dictionary = {}


func _ready() -> void:
	config_data = load_table("config")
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
	return float(config_data.get("economy", {}).get("tape_target_price", 25.0))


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
