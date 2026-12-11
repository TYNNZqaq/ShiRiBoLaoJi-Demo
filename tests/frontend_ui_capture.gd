extends Node
## Deterministic rendered UI review; all state stays in the smoke-test save.

var main: Node
var geometry: Dictionary = {}
var player_save_sha: String
var player_save_exists: bool


func _ready() -> void:
	player_save_exists = FileAccess.file_exists("user://save_loop.json")
	player_save_sha = FileAccess.get_sha256("user://save_loop.json") if player_save_exists else ""
	LoopSaveManager.storage_path = "res://tests/.runtime/smoke_loop.json"
	LoopSaveManager.autosave_enabled = false
	GameConfig.set_demo_mode_override(false)
	get_node("/root/DemoDayOneGuard").call("set_lock_override",false)
	LoopSaveManager.restart_loop("frontend_visual_review")
	main = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate()
	add_child(main)
	call_deferred("_capture_views")


func _capture_views() -> void:
	# Populate through the business APIs, retaining each singleton's reset ownership.
	for item_id: String in UIManager.skin_settings("item_icons"):
		LoopSaveManager.grant_item(item_id)
	for clue_id: String in ["CLUE_A1","CLUE_A3","CLUE_A4","CLUE_A8","CLUE_C01","CLUE_C07","CLUE_DED_02"]:
		ClueManager.unlock_clue(clue_id)
	NpcManager.mark_npc_met("heyigang")
	var hud: Control = main.get_node("UILayer/MainHUD") as Control
	hud.call("toggle_inventory")
	await _capture("u1_i1_01_hud_inventory")
	geometry["calendar_time"] = var_to_str(hud.get_node("CalendarCard/DateHeaderLabel").get_rect()) if bool(hud.get("calendar_v3")) else var_to_str(hud.get("time_label").get_rect())
	if bool(hud.get("calendar_v3")):
		geometry["calendar_slot"] = var_to_str(hud.get_node("CalendarCard/SlotRangeLabel").get_rect())
		geometry["calendar_progress"] = var_to_str(hud.get_node("CalendarCard/CalendarSubLabel").get_rect())
	geometry["slot_strip"] = var_to_str(hud.get_node("CalendarCard/SlotPunchStrip").get_rect())
	geometry["item_tray"] = var_to_str(hud.get_node("ItemTray").get_rect())
	geometry["item_bar"] = var_to_str(hud.get("item_bar").get_rect())
	if hud.has_node("ControlsHintBackdrop/ControlsHintSlip"):
		geometry["controls_slip"] = var_to_str(hud.get_node("ControlsHintBackdrop/ControlsHintSlip").get_rect())
	TimeSystem.advance_slot()
	if not "C-01" in TaskManager.accepted_task_ids:
		TaskManager.accept_task("C-01")
	TaskManager.complete_task("C-01")
	UIManager.open_diary("task")
	var hub: Control = UIManager.overlay_stack.back()
	await _capture("u1_i1_02_task_book")
	hub.call("select_tab","clue")
	await _capture("u1_i1_03_clue_polaroids")
	hub.call("select_tab","deduction")
	var page: Control = hub.get_node("SubPageContainer").get_child(0) as Control
	for clue_id: String in ["CLUE_A8","CLUE_C01","CLUE_A1","CLUE_C07"]:
		page.call("_toggle",clue_id)
	await _capture("u1_i1_04_deduction_cotton")
	geometry["deduction_title"] = var_to_str(page.get_node("DeductionTitle").get_rect())
	geometry["deduction_result"] = var_to_str(page.get("result_label").get_rect())
	hub.call("select_tab","npc")
	page = hub.get_node("SubPageContainer").get_child(0) as Control
	page.call("_select_house","home_zhiyong")
	page.call("_display_npc","heyigang")
	await _capture("u1_i1_05_npc_gifts")
	UIManager.close_all()
	UIManager.open_item_inspect("item_hairpin_half")
	await _capture("u1_i1_06_evidence_tray")
	UIManager.close_all()
	for clue_id: String in GameConfig.get_section("ending_rules")["core_clues"]:
		LoopSaveManager.remember("unlocked_clues",clue_id)
	LoopSaveManager.add_money(GameConfig.get_tape_target_price()+5)
	LoopSaveManager.buy_tape()
	LoopSaveManager.accuse(["heyigang","zhengxiuxiu"])
	UIManager.show_settlement()
	page = UIManager.overlay_stack.back()
	page.call("_finish_victory_fx")
	await _capture("u1_i1_07_victory_case")
	geometry["victory_title"] = var_to_str(page.get_node("VictoryTitle").get_rect())
	geometry["victory_body_local"] = var_to_str(page.get_node("ResultCard/VictoryBody").get_rect())
	geometry["result_card"] = var_to_str(page.get_node("ResultCard").get_rect())
	geometry["player_save_unchanged"] = FileAccess.file_exists("user://save_loop.json")==player_save_exists and (not player_save_exists or FileAccess.get_sha256("user://save_loop.json")==player_save_sha)
	geometry["storage_path"] = LoopSaveManager.storage_path
	geometry["autosave_enabled"] = LoopSaveManager.autosave_enabled
	geometry["player_save_path"] = ProjectSettings.globalize_path("user://save_loop.json")
	geometry["player_save_before_exists"] = player_save_exists
	geometry["player_save_after_exists"] = FileAccess.file_exists("user://save_loop.json")
	geometry["player_save_before_sha256"] = player_save_sha
	geometry["player_save_after_sha256"] = FileAccess.get_sha256("user://save_loop.json") if FileAccess.file_exists("user://save_loop.json") else ""
	var report: FileAccess = FileAccess.open("res://tests/.runtime/u1_i1_visual_geometry.json",FileAccess.WRITE)
	report.store_string(JSON.stringify(geometry,"  "))
	report.close()
	print("[FRONTEND VISUAL] 7 screenshots saved; player save unchanged: ",geometry["player_save_unchanged"])
	# Leave the final view available for the managed capture; it owns process teardown.


func _capture(filename: String) -> void:
	await get_tree().create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	var folder: String = "res://tests/screenshots/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var error: Error = get_viewport().get_texture().get_image().save_png(folder+filename+".png")
	if error!=OK:
		push_error("UI screenshot failed: "+filename)
