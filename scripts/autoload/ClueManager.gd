extends Node

signal clue_unlocked(clue_id: String)
signal deduction_succeeded(recipe_id: String, output_clue_id: String)
signal deduction_failed(selected_ids: Array[String])

var clues_by_id: Dictionary = {}
var recipes_list: Array[Dictionary] = []


func _ready() -> void:
	for entry: Dictionary in GameConfig.load_table("clues").get("clues", []):
		clues_by_id[String(entry.get("id", ""))] = entry
	for entry: Dictionary in GameConfig.load_table("recipes").get("recipes", []):
		recipes_list.append(entry)


func unlock_clue(clue_id: String) -> bool:
	if not clues_by_id.has(clue_id) or not LoopSaveManager.remember("unlocked_clues", clue_id):
		return false
	clue_unlocked.emit(clue_id)
	LoopSaveManager.save_game()
	return true


func is_clue_unlocked(clue_id: String) -> bool:
	return clue_id in LoopSaveManager.get_persistent_list("unlocked_clues")


func get_unlocked_clues() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for clue_id: String in LoopSaveManager.get_persistent_list("unlocked_clues"):
		if clues_by_id.has(clue_id):
			result.append(clues_by_id[clue_id].duplicate(true))
	return result


func get_clue_blood_stage(clue_id: String) -> int:
	return clampi(int(clues_by_id.get(clue_id, {}).get("blood_stage", 0)), 0, 2)


func get_all_recipes() -> Array[Dictionary]:
	return recipes_list.duplicate(true)


func attempt_deduction(input_clue_ids: Array[String]) -> Dictionary:
	var rules: Dictionary = GameConfig.get_section("deduction_rules")
	if input_clue_ids.size() < int(rules.get("min_clues", 2)) or input_clue_ids.size() > int(rules.get("max_clues", 4)):
		return _fail(input_clue_ids)
	var selected: Array[String] = []
	for clue_id: String in input_clue_ids:
		if clue_id in selected or not is_clue_unlocked(clue_id):
			return _fail(input_clue_ids)
		selected.append(clue_id)
	selected.sort()
	for recipe: Dictionary in recipes_list:
		var expected: Array[String] = []
		expected.assign(recipe.get("inputs", []))
		expected.sort()
		if expected != selected:
			continue
		var output_id: String = String(recipe["output_clue_id"])
		var already_solved: bool = String(recipe["id"]) in LoopSaveManager.get_persistent_list("solved_recipes")
		unlock_clue(output_id)
		LoopSaveManager.remember("solved_recipes", String(recipe["id"]))
		deduction_succeeded.emit(String(recipe["id"]), output_id)
		LoopSaveManager.save_game()
		return {"success": true, "output_clue_id": output_id, "blood_stage": get_clue_blood_stage(output_id), "already_solved": already_solved}
	return _fail(input_clue_ids)


func _fail(selected: Array[String]) -> Dictionary:
	deduction_failed.emit(selected)
	return {"success": false, "output_clue_id": ""}


func try_deduce(input_clue_ids: Array) -> String:
	var typed_ids: Array[String] = []
	for clue_id: Variant in input_clue_ids:
		if not clue_id is String:
			return ""
		typed_ids.append(clue_id)
	return String(attempt_deduction(typed_ids).get("output_clue_id", ""))
