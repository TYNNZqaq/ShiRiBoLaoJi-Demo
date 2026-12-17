extends SceneTree

## Automated Collision, Obstacle Navigation & Layer-Clipping Verification Suite
## Covers all 10 physical world scenes across Day (slot=2), Play/Dense, Night (slot=6), and Rain (D7).

const ISOLATED_LOOP_SAVE: String = "res://tests/.runtime/smoke_loop.json"
const ISOLATED_SETTINGS_SAVE: String = "res://tests/.runtime/verify_collision_settings.json"

const ALL_WORLD_SCENES: Array[Dictionary] = [
	{"kind": "StreetResidentialA", "scene_id": "S0"},
	{"kind": "StreetResidentialB", "scene_id": "S6"},
	{"kind": "ZhiyongHome", "scene_id": "S1"},
	{"kind": "TramCrossing", "scene_id": "S9"},
	{"kind": "StairwellA", "scene_id": "S10"},
	{"kind": "StairwellB", "scene_id": "S11"},
	{"kind": "GulinHome", "scene_id": "S5"},
	{"kind": "XuyaHome", "scene_id": "S4"},
	{"kind": "ZhangRepairShop", "scene_id": "S12"},
	{"kind": "SecondhandShop", "scene_id": "S8"},
]

const CUTAWAY_SCENES: Array[String] = [
	"ZhiyongHome",
	"GulinHome",
	"XuyaHome",
	"ZhangRepairShop",
	"StairwellA",
	"StairwellB",
]

const ALL_SPAWN_KEYS: Array[String] = [
	"default",
	"S2",
	"S7",
	"S8",
	"S9",
	"from_zhiyong",
	"from_stairwell_a",
	"from_tram",
	"from_shop",
	"from_building_b",
	"from_stairwell_b",
	"from_gulin",
	"from_xuya",
	"from_zhang",
	"from_street_a",
	"from_building_a",
]

var failures: Array[String] = []
var assertion_count: int = 0

var config_mgr: Node
var settings_mgr: Node
var save_mgr: Node
var time_sys: Node
var task_mgr: Node
var clue_mgr: Node
var npc_mgr: Node
var ui_mgr: Node
var demo_day_guard: Node

var initial_config_sha: String = ""
var initial_user_settings_exists: bool = false
var initial_user_settings_sha: String = ""

var capture_dir: String = ""
var capture_only: bool = false


func _init() -> void:
	root.child_entered_tree.connect(_isolate_test_autoload)
	initial_config_sha = FileAccess.get_sha256("res://data/config.json")
	initial_user_settings_exists = FileAccess.file_exists("user://system_settings.json")
	initial_user_settings_sha = FileAccess.get_sha256("user://system_settings.json") if initial_user_settings_exists else ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.trim_prefix("--capture-dir=").strip_edges()
		elif arg == "--capture-only":
			capture_only = true
	call_deferred("_run_verification")


func _isolate_test_autoload(node: Node) -> void:
	if node.name == "LoopSaveManager":
		node.set("storage_path", ISOLATED_LOOP_SAVE)
	elif node.name == "SystemSettings":
		node.set("storage_path", ISOLATED_SETTINGS_SAVE)
		node.set("apply_display_hw", false)


func _expect(condition: bool, message: String) -> void:
	assertion_count += 1
	if not condition:
		failures.append(message)
		push_error("[VERIFY] FAIL: " + message)


func _run_verification() -> void:
	print("[VERIFY] Starting collision, reachability & layer-clipping verification across 10 world scenes...")
	for singleton: String in ["GameConfig", "SystemSettings", "LoopSaveManager", "TimeSystem", "TaskManager", "ClueManager", "NpcManager", "UIManager"]:
		_expect(root.get_node_or_null(singleton) != null, "Autoload present: " + singleton)
	if not failures.is_empty():
		quit(1)
		return

	config_mgr = root.get_node("GameConfig")
	settings_mgr = root.get_node("SystemSettings")
	save_mgr = root.get_node("LoopSaveManager")
	_expect(save_mgr.get("storage_path") == "res://tests/.runtime/smoke_loop.json", "Autoload加载前已从测试入口隔离，未读玩家存档")
	time_sys = root.get_node("TimeSystem")
	task_mgr = root.get_node("TaskManager")
	clue_mgr = root.get_node("ClueManager")
	npc_mgr = root.get_node("NpcManager")
	ui_mgr = root.get_node("UIManager")
	demo_day_guard = root.get_node_or_null("DemoDayOneGuard")

	# Strictly isolate runtime saves under res://tests/.runtime/
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/.runtime/"))
	settings_mgr.set("autosave_enabled", false)
	settings_mgr.set("storage_path", ISOLATED_SETTINGS_SAVE)
	settings_mgr.call("set_window_mode", "windowed", false)

	save_mgr.set("autosave_enabled", false)
	save_mgr.set("storage_path", ISOLATED_LOOP_SAVE)
	save_mgr.call("restart_loop", "verify_collision_baseline")
	var fixture: Dictionary = {
		"version": 1,
		"persistent": {
			"loop_count": 1,
			"unlocked_clues": [],
			"solved_recipes": [],
			"met_npcs": [],
			"npc_notes_unlocked": {},
		},
		"run": (save_mgr.get("run_data") as Dictionary).duplicate(true),
	}
	var file: FileAccess = FileAccess.open(ISOLATED_LOOP_SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify(fixture))
	file.close()
	save_mgr.call("load_game")
	save_mgr.set("autosave_enabled", true)

	if demo_day_guard != null:
		demo_day_guard.call("set_lock_override", false)
	config_mgr.call("set_demo_mode_override", false)
	ui_mgr.call("close_all")
	ui_mgr.set("main", null)

	if not capture_only:
		await _verify_entity_foot_and_layer_contracts()
		await _verify_spawns_and_npcs_all_scenes()
		await _verify_physics_traversal_and_opening_corridor()
		await _verify_hotspot_and_npc_reachability()
		await _verify_cutaway_and_split_depth_clipping()

	if not capture_dir.is_empty():
		await _capture_visual_acceptance_shots(capture_dir)

	# Verify user:// save & settings files and data/config.json were never polluted
	_expect(save_mgr.get("storage_path") == ISOLATED_LOOP_SAVE, "LoopSaveManager remained on isolated path")
	_expect(FileAccess.get_sha256("res://data/config.json") == initial_config_sha, "data/config.json untouched by test")
	_expect(save_mgr.get("storage_path") == ISOLATED_LOOP_SAVE, "不读取玩家存档，仅校验隔离路径")
	_expect(
		FileAccess.file_exists("user://system_settings.json") == initial_user_settings_exists
		and (not initial_user_settings_exists or FileAccess.get_sha256("user://system_settings.json") == initial_user_settings_sha),
		"user://system_settings.json untouched"
	)

	if failures.is_empty():
		print("[VERIFY] %d ASSERTIONS PASSED (0 failures)" % assertion_count)
		print("[VERIFY] ALL COLLISION & LAYER CHECKS PASSED!")
		quit(0)
	else:
		print("[VERIFY] FAILED %d / %d ASSERTIONS:" % [failures.size(), assertion_count])
		for idx: int in range(mini(failures.size(), 60)):
			print("  [%02d] %s" % [idx + 1, failures[idx]])
		quit(1)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _go(day: int, slot: int) -> void:
	var target: int = (day - 1) * 7 + slot
	var cur_day: int = int(time_sys.get("current_day"))
	var cur_slot: int = int(time_sys.get("current_slot"))
	if (cur_day - 1) * 7 + cur_slot > target:
		save_mgr.call("restart_loop", "verify_time_jump")
	var guard: int = 0
	while (int(time_sys.get("current_day")) - 1) * 7 + int(time_sys.get("current_slot")) < target and guard < 120:
		guard += 1
		if bool(task_mgr.call("has_pending_forced_event")):
			for event: Dictionary in task_mgr.call("get_available_events"):
				if String(event.get("trigger_mode", "")) == "forced":
					task_mgr.call("complete_event", String(event["id"]))
		else:
			time_sys.call("advance_slot")
	_expect(
		int(time_sys.get("current_day")) == day and int(time_sys.get("current_slot")) == slot,
		"Reached D%d_%d" % [day, slot]
	)


func _spawn_world(kind: String, scene_id: String = "") -> Node2D:
	var packed: PackedScene = load("res://scenes/world/%s.tscn" % kind) as PackedScene
	var world: Node2D = packed.instantiate() as Node2D
	if not scene_id.is_empty():
		world.set("scene_id", scene_id)
	root.add_child(world)
	return world


func _free_world(world: Node) -> void:
	if world != null and is_instance_valid(world):
		world.queue_free()
	await process_frame
	await process_frame


func _point_in_rect_inclusive(point: Vector2, rect: Rect2, eps: float = 0.5) -> bool:
	return (
		point.x >= rect.position.x - eps
		and point.x <= rect.end.x + eps
		and point.y >= rect.position.y - eps
		and point.y <= rect.end.y + eps
	)


func _foot_box(actor: Node2D) -> Rect2:
	var foot_y: float = float(actor.call("get_foot_y"))
	var half: Vector2 = actor.call("get_foot_half_extents")
	var center: Vector2 = Vector2(actor.position.x, foot_y)
	return Rect2(center - half, half * 2.0)


func _effective_z(item: CanvasItem) -> int:
	var z: int = item.z_index
	var cur: Node = item
	while cur is CanvasItem and (cur as CanvasItem).z_as_relative:
		var parent: Node = cur.get_parent()
		if parent is CanvasItem:
			z += (parent as CanvasItem).z_index
			cur = parent
		else:
			break
	return z


func _player_visual_metrics(player: Node2D) -> Dictionary:
	var sprite: AnimatedSprite2D = player.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var prev_anim: String = String(sprite.animation)
	var frames: SpriteFrames = sprite.sprite_frames
	var max_sole_below_foot: float = -INF
	var min_sole_below_foot: float = INF
	var min_top_above_foot: float = INF
	var max_half_w: float = 0.0
	for anim: String in ["idle", "run_side", "run_back"]:
		if not frames.has_animation(anim):
			continue
		sprite.play(anim)
		if player.has_method("_sync_sprite_foot_offset"):
			player.call("_sync_sprite_foot_offset")
		for idx: int in range(frames.get_frame_count(anim)):
			var tex: Texture2D = frames.get_frame_texture(anim, idx)
			var img: Image = tex.get_image()
			var used: Rect2i = img.get_used_rect()
			if not used.has_area():
				continue
			var half_tex: Vector2 = tex.get_size() * 0.5 if sprite.centered else Vector2.ZERO
			var local_top_y: float = sprite.position.y + (float(used.position.y) - half_tex.y + sprite.offset.y) * sprite.scale.y
			var local_bot_y: float = sprite.position.y + (float(used.end.y) - half_tex.y + sprite.offset.y) * sprite.scale.y
			var left_x: float = absf(sprite.position.x + (float(used.position.x) - half_tex.x + sprite.offset.x) * sprite.scale.x)
			var right_x: float = absf(sprite.position.x + (float(used.end.x) - half_tex.x + sprite.offset.x) * sprite.scale.x)
			max_sole_below_foot = maxf(max_sole_below_foot, local_bot_y - (-24.0))
			min_sole_below_foot = minf(min_sole_below_foot, local_bot_y - (-24.0))
			min_top_above_foot = minf(min_top_above_foot, local_top_y - (-24.0))
			max_half_w = maxf(max_half_w, maxf(left_x, right_x))
	if frames.has_animation(prev_anim):
		sprite.play(prev_anim)
		if player.has_method("_sync_sprite_foot_offset"):
			player.call("_sync_sprite_foot_offset")
	return {
		"max_sole_below_foot": max_sole_below_foot,
		"min_sole_below_foot": min_sole_below_foot,
		"top_offset_from_foot": min_top_above_foot,
		"visual_half_width": max_half_w,
	}


func _check_prompt_z_indices(target: Node2D, context_label: String, min_above_fg_z: int = 1420) -> void:
	for child_name: String in ["CaptionTag", "BadgeE", "DistantGlint", "InteractionIcon", "StoryMarker", "TaskMarker"]:
		var node: CanvasItem = target.get_node_or_null(child_name) as CanvasItem
		if node != null:
			_expect(
				not node.z_as_relative and node.z_index >= 1499 and node.z_index > min_above_fg_z and node.z_index < 2000,
				"%s/%s prompt z_index in [1499, 1999] and > fg_z %d (got z=%d rel=%s)" % [
					context_label, child_name, min_above_fg_z, node.z_index, str(node.z_as_relative)
				]
			)
	var cap: CanvasItem = target.get("caption") as CanvasItem
	var prm: CanvasItem = target.get("prompt") as CanvasItem
	if cap != null:
		_expect(
			not cap.z_as_relative and cap.z_index == 1500 and cap.z_index > min_above_fg_z,
			"%s/caption z_index == 1500 and > fg_z %d (got z=%d)" % [context_label, min_above_fg_z, cap.z_index]
		)
	if prm != null:
		_expect(
			not prm.z_as_relative and prm.z_index >= 1500 and prm.z_index > min_above_fg_z and prm.z_index < 2000,
			"%s/prompt z_index >= 1500 and > fg_z %d (got z=%d)" % [context_label, min_above_fg_z, prm.z_index]
		)


# ---------------------------------------------------------------------------
# 1. Entity Visual Foot, Shadow & Prompt Z-Order Contract Verification
# ---------------------------------------------------------------------------

func _verify_entity_foot_and_layer_contracts() -> void:
	print("[VERIFY] 1/5 Entity visual foot, shadow Z-order & prompt Z-order contracts")
	_go(1, 5)
	var world: Node2D = _spawn_world("StreetResidentialA", "S0")
	await process_frame
	await physics_frame

	var player: CharacterBody2D = world.get("player") as CharacterBody2D
	_expect(is_equal_approx(float(player.call("get_foot_y")), player.global_position.y - 24.0), "Player get_foot_y() == position.y - 24.0")
	var p_col: CollisionShape2D = player.get_node("CollisionShape2D") as CollisionShape2D
	_expect(
		p_col != null and (p_col.shape as CapsuleShape2D).height == 56.0 and is_equal_approx(p_col.position.y, -24.0),
		"Player CollisionShape2D preserves smoke_test 56px height & -24 baseline"
	)
	var p_half: Vector2 = player.call("get_foot_half_extents")
	_expect(p_half.x >= 14.0 and p_half.x <= 30.0 and p_half.y >= 4.0 and p_half.y <= 10.0, "Player foot half extents valid: " + str(p_half))

	var metrics: Dictionary = _player_visual_metrics(player)
	_expect(
		absf(float(metrics["max_sole_below_foot"])) <= 4.0,
		"Player visual shoe sole lands flush with get_foot_y() (max delta=%.2f px)" % float(metrics["max_sole_below_foot"])
	)

	var p_shadow: CanvasItem = player.get_node_or_null("GroundContactShadow") as CanvasItem
	_expect(
		p_shadow != null and not p_shadow.z_as_relative and p_shadow.z_index < 0 and p_shadow.z_index > -100,
		"Player GroundContactShadow has z_as_relative=false and -100 < z_index < 0 (got %s)" % (str(p_shadow.z_index) if p_shadow != null else "null")
	)

	for hot: Node in world.get_node("Hotspots").get_children():
		if hot is Node2D:
			_check_prompt_z_indices(hot as Node2D, "StreetResidentialA/Hotspot:" + String(hot.get("title")))

	for anc: Node in world.get_node("NpcAnchors").get_children():
		if anc is Node2D:
			var anchor: Node2D = anc as Node2D
			_check_prompt_z_indices(anchor, "StreetResidentialA/NPC:" + String(anchor.get("npc_id")))
			var n_shadow: CanvasItem = anchor.get_node_or_null("GroundContactShadow") as CanvasItem
			_expect(
				n_shadow != null and not n_shadow.z_as_relative and n_shadow.z_index < 0 and n_shadow.z_index > -100,
				"NPC %s GroundContactShadow z_as_relative=false and -100 < z_index < 0" % String(anchor.get("npc_id"))
			)
	await _free_world(world)

	# Also check SecondhandShop foreground z (e.g. 1420) < prompt z (1499..1502) and CounterStage shadow z-order
	_go(1, 2)
	var shop: Node2D = _spawn_world("SecondhandShop", "S8")
	await process_frame
	await physics_frame
	var fg: Node2D = shop.get_node_or_null("ForegroundParallax") as Node2D
	var shop_fg_z: int = fg.z_index if fg != null else 1420
	_expect(
		fg != null and not fg.z_as_relative and fg.z_index > 1350 and fg.z_index < 1499,
		"SecondhandShop ForegroundParallax z_index strictly above LightingFXFront(1350)/actors(<=1280) and below prompts(1499) (got %s)" % (str(fg.z_index) if fg != null else "null")
	)
	for hot: Node in shop.get_node("Hotspots").get_children():
		if hot is Node2D:
			_check_prompt_z_indices(hot as Node2D, "SecondhandShop/Hotspot:" + String(hot.get("title")), shop_fg_z)
	var keeper: CanvasItem = shop.get_node_or_null("CounterStage/ShopkeeperSprite") as CanvasItem
	var keeper_shadow: CanvasItem = shop.get_node_or_null("CounterStage/GroundContactShadow") as CanvasItem
	if keeper != null and keeper_shadow != null:
		_expect(
			_effective_z(keeper_shadow) <= _effective_z(keeper),
			"SecondhandShop CounterStage GroundContactShadow (eff_z=%d) does not draw over ShopkeeperSprite (eff_z=%d)" % [_effective_z(keeper_shadow), _effective_z(keeper)]
		)
	await _free_world(shop)


# ---------------------------------------------------------------------------
# 2. Spawn & NPC Placement Check Across All 10 Scenes (Day, Night, Rain, Dense)
# ---------------------------------------------------------------------------

func _verify_spawns_and_npcs_all_scenes() -> void:
	print("[VERIFY] 2/5 Spawn keys & NPC obstacle/overlap check across all 10 scenes (Day, Night, Rain, Dense)")
	var time_samples: Array[Dictionary] = [
		{"day": 1, "slot": 2, "demo": false, "label": "D1_2_Day"},
		{"day": 1, "slot": 5, "demo": true, "label": "D1_5_PlayDemo"},
		{"day": 1, "slot": 6, "demo": false, "label": "D1_6_Night"},
		{"day": 7, "slot": 2, "demo": false, "label": "D7_2_RainDay"},
		{"day": 7, "slot": 6, "demo": false, "label": "D7_6_RainNight"},
		{"day": 10, "slot": 2, "demo": true, "label": "D10_2_LateDense"},
	]

	for sample: Dictionary in time_samples:
		var use_demo: bool = bool(sample["demo"])
		config_mgr.call("set_demo_mode_override", use_demo)
		save_mgr.call("restart_loop", "verify_spawns_" + String(sample["label"]))
		_go(int(sample["day"]), int(sample["slot"]))
		if use_demo:
			for tid: String in ["C-01", "C-02", "C-04", "C-05", "C-06", "C-08", "C-11", "C-13", "C-14"]:
				task_mgr.call("accept_task", tid)

		for entry: Dictionary in ALL_WORLD_SCENES:
			var kind: String = String(entry["kind"])
			var default_sid: String = String(entry["scene_id"])
			var world: Node2D = _spawn_world(kind, default_sid)
			await process_frame
			await physics_frame

			var tag: String = "%s@%s" % [kind, String(sample["label"])]
			_expect(world.has_node("SceneObstacles"), tag + " has $SceneObstacles container")
			_expect(
				world.has_method("get_active_obstacle_rects")
				and world.has_method("is_foot_blocked")
				and world.has_method("resolve_walkable_position"),
				tag + " exposes WorldSceneBase obstacle helper API"
			)
			if not world.has_method("is_foot_blocked"):
				await _free_world(world)
				continue

			var obs_rects: Array = world.call("get_active_obstacle_rects")
			if int(sample["day"]) == 1 and int(sample["slot"]) == 2:
				_expect(not obs_rects.is_empty(), tag + " configures at least 1 active obstacle rect")

			var player: CharacterBody2D = world.get("player") as CharacterBody2D
			var bounds: Rect2 = player.get("walking_bounds")
			var p_half: Vector2 = player.call("get_foot_half_extents")

			# Verify NPC placements against bounds, floor_profile, obstacles, and other NPCs
			var anchors: Array = world.get_node("NpcAnchors").get_children()
			for i: int in range(anchors.size()):
				var a: Node2D = anchors[i] as Node2D
				if a == null:
					continue
				var npc_id: String = String(a.get("npc_id"))
				var n_foot_y: float = float(a.call("get_foot_y"))
				var n_half: Vector2 = a.call("get_foot_half_extents")
				var n_foot: Vector2 = Vector2(a.position.x, n_foot_y)
				var n_box: Rect2 = _foot_box(a)
				var floor_y: float = float(world.call("get_ground_floor_y", a.position.x))
				_expect(_point_in_rect_inclusive(a.position, bounds, 1.0), "%s NPC %s inside walking_bounds (%s vs %s)" % [tag, npc_id, str(a.position), str(bounds)])
				_expect(n_foot_y >= floor_y - 0.75, "%s NPC %s above floor_profile (foot_y=%.1f floor=%.1f)" % [tag, npc_id, n_foot_y, floor_y])
				_expect(not bool(world.call("is_foot_blocked", n_foot, n_half)), "%s NPC %s foot clear of $SceneObstacles at %s" % [tag, npc_id, str(n_foot)])
				for obs: Rect2 in obs_rects:
					_expect(not n_box.intersects(obs), "%s NPC %s foot box %s does not overlap obstacle %s" % [tag, npc_id, str(n_box), str(obs)])
				for j: int in range(i + 1, anchors.size()):
					var b: Node2D = anchors[j] as Node2D
					if b == null:
						continue
					var b_box: Rect2 = _foot_box(b)
					_expect(
						not n_box.intersects(b_box),
						"%s NPC %s (%s) does not overlap NPC %s (%s)" % [tag, npc_id, str(n_box), String(b.get("npc_id")), str(b_box)]
					)

			# Verify ALL 16 spawn keys on every scene on Day & Night (and scene-relevant keys on Rain/Dense)
			var subset_keys: Array[String] = ["default", default_sid]
			var keys_to_test: Array[String] = ALL_SPAWN_KEYS if int(sample["day"]) == 1 and int(sample["slot"]) in [2, 6] else subset_keys
			for skey: String in keys_to_test:
				if kind == "ZhiyongHome" and skey == "S2":
					world.set("scene_id", "S2")
				elif kind == "StreetResidentialA" and skey == "S7":
					world.set("scene_id", "S7")
				else:
					world.set("scene_id", default_sid)
				world.call("apply_spawn_point", skey)
				bounds = player.get("walking_bounds")
				var p_foot_y: float = float(player.call("get_foot_y"))
				var p_foot: Vector2 = Vector2(player.position.x, p_foot_y)
				var p_box: Rect2 = _foot_box(player)
				var floor_y: float = float(world.call("get_ground_floor_y", player.position.x))

				_expect(
					_point_in_rect_inclusive(player.position, bounds, 0.75),
					"%s spawn '%s' inside walking_bounds (pos=%s bounds=%s)" % [tag, skey, str(player.position), str(bounds)]
				)
				_expect(
					p_foot_y >= floor_y - 0.75,
					"%s spawn '%s' above floor_profile (foot_y=%.1f floor=%.1f)" % [tag, skey, p_foot_y, floor_y]
				)
				_expect(
					p_foot_y + p_half.y <= 1296.5,
					"%s spawn '%s' foot bottom inside 1296px canvas (foot_y=%.1f)" % [tag, skey, p_foot_y]
				)
				_expect(
					not bool(world.call("is_foot_blocked", p_foot, p_half)),
					"%s spawn '%s' clear of $SceneObstacles (foot=%s)" % [tag, skey, str(p_foot)]
				)
				for anc_node: Node in anchors:
					var anc: Node2D = anc_node as Node2D
					if anc != null:
						_expect(
							not p_box.intersects(_foot_box(anc)),
							"%s spawn '%s' clear of NPC %s (player=%s npc=%s)" % [tag, skey, String(anc.get("npc_id")), str(p_box), str(_foot_box(anc))]
						)

			await _free_world(world)

	config_mgr.call("set_demo_mode_override", false)


# ---------------------------------------------------------------------------
# 3. Physics Traversal (move_and_slide) & ZhiyongHome OpeningCutscene Corridor
# ---------------------------------------------------------------------------

func _simulate_lateral_traversal(world: Node2D, start_x: float, goal_x: float, max_steps: int = 420) -> Dictionary:
	var player: CharacterBody2D = world.get("player") as CharacterBody2D
	player.call("cancel_auto_interaction")
	player.set_physics_process(false)
	var bounds: Rect2 = player.get("walking_bounds")
	var p_half: Vector2 = player.call("get_foot_half_extents")
	var start_pos: Vector2 = world.call("resolve_walkable_position", Vector2(start_x, bounds.get_center().y), p_half)
	player.position = start_pos
	world.call("_ensure_player_clear_of_npcs")
	await physics_frame

	var dir_x: float = 1.0 if goal_x >= player.position.x else -1.0
	var detour_y: float = 1.0
	var detour_frames: int = 0
	var stuck_counter: int = 0
	var steps_used: int = 0
	var clipped_obstacle: bool = false

	for step: int in range(max_steps):
		steps_used = step + 1
		if (dir_x > 0.0 and player.position.x >= goal_x) or (dir_x < 0.0 and player.position.x <= goal_x):
			break
		var prev_pos: Vector2 = player.position
		var move_dir: Vector2 = Vector2(dir_x, 0.0)
		if detour_frames > 0:
			detour_frames -= 1
			move_dir = Vector2(dir_x * 0.65, detour_y).normalized()
		player.velocity = move_dir * Vector2(540.0, 540.0 * 0.4)
		player.move_and_slide()
		if world.has_method("resolve_walkable_position"):
			var resolved: Vector2 = world.call("resolve_walkable_position", player.position, p_half)
			if resolved.distance_squared_to(player.position) > 0.01 and not player.test_move(Transform2D(0.0, resolved), Vector2.ZERO):
				player.position = resolved
		else:
			player.position = world.call("clamp_character_to_ground", player.position.clamp(bounds.position, bounds.end))
		await physics_frame

		var p_foot: Vector2 = Vector2(player.position.x, float(player.call("get_foot_y")))
		if world.has_method("is_foot_blocked") and bool(world.call("is_foot_blocked", p_foot, p_half - Vector2(1.5, 1.5))):
			clipped_obstacle = true

		var progress_x: float = (player.position.x - prev_pos.x) * dir_x
		if progress_x < 1.8:
			stuck_counter += 1
			if detour_frames == 0:
				# Pick vertical detour away from collision normal or toward roomier side of walking band
				if player.get_slide_collision_count() > 0:
					var col: KinematicCollision2D = player.get_slide_collision(0)
					if absf(col.get_normal().y) > 0.15:
						detour_y = signf(col.get_normal().y)
					else:
						var mid_y: float = (world.call("get_ground_floor_y", player.position.x) + 24.0 + bounds.end.y) * 0.5
						detour_y = 1.0 if player.position.y <= mid_y else -1.0
				if stuck_counter % 2 == 0:
					detour_y = -detour_y
				detour_frames = 14
		else:
			stuck_counter = 0

	player.velocity = Vector2.ZERO
	player.set_physics_process(true)
	var reached: bool = (dir_x > 0.0 and player.position.x >= goal_x - 8.0) or (dir_x < 0.0 and player.position.x <= goal_x + 8.0)
	return {
		"reached": reached,
		"end_pos": player.position,
		"steps": steps_used,
		"clipped_obstacle": clipped_obstacle,
	}


func _verify_physics_traversal_and_opening_corridor() -> void:
	print("[VERIFY] 3/5 Full-scene CharacterBody2D traversal & ZhiyongHome OpeningCutscene corridor")
	config_mgr.call("set_demo_mode_override", false)
	var prev_tps: int = Engine.physics_ticks_per_second
	var prev_scale: float = Engine.time_scale
	# Keep per-tick physics delta == 1/60s identically while advancing 6x faster in headless wall-clock time.
	Engine.physics_ticks_per_second = 360
	Engine.time_scale = 6.0

	for slot: int in [2, 6]:
		var period_label: String = "Day" if slot == 2 else "Night"
		save_mgr.call("restart_loop", "verify_traversal_" + period_label)
		_go(1, slot)
		for entry: Dictionary in ALL_WORLD_SCENES:
			var kind: String = String(entry["kind"])
			var world: Node2D = _spawn_world(kind, String(entry["scene_id"]))
			await process_frame
			await physics_frame

			var player: CharacterBody2D = world.get("player") as CharacterBody2D
			var bounds: Rect2 = player.get("walking_bounds")
			var left_x: float = bounds.position.x + 70.0
			var right_x: float = bounds.end.x - 70.0

			var lr: Dictionary = await _simulate_lateral_traversal(world, left_x, right_x)
			_expect(
				bool(lr["reached"]) and not bool(lr["clipped_obstacle"]),
				"%s (%s) L->R physics traversal %.0f->%.0f succeeded (end=%s steps=%d clipped=%s)" % [
					kind, period_label, left_x, right_x, str(lr["end_pos"]), int(lr["steps"]), str(lr["clipped_obstacle"])
				]
			)
			var rl: Dictionary = await _simulate_lateral_traversal(world, right_x, left_x)
			_expect(
				bool(rl["reached"]) and not bool(rl["clipped_obstacle"]),
				"%s (%s) R->L physics traversal %.0f->%.0f succeeded (end=%s steps=%d clipped=%s)" % [
					kind, period_label, right_x, left_x, str(rl["end_pos"]), int(rl["steps"]), str(rl["clipped_obstacle"])
				]
			)
			await _free_world(world)

	# ZhiyongHome OpeningCutscene Corridor Check: [2380, 1098] -> [1880, 1098]
	save_mgr.call("restart_loop", "verify_opening_corridor")
	_go(1, 1)
	var home: Node2D = _spawn_world("ZhiyongHome", "S2")
	await process_frame
	await physics_frame

	var h_player: CharacterBody2D = home.get("player") as CharacterBody2D
	var h_half: Vector2 = h_player.call("get_foot_half_extents")

	# (A) Verify every point along [2380, 1098] -> [1880, 1098] AND parent cutscene/home positions are 100% clear of $SceneObstacles
	if home.has_method("is_foot_blocked"):
		for sample_x: int in range(1880, 2384, 8):
			var foot_pt: Vector2 = Vector2(float(sample_x), 1098.0 - 24.0)
			_expect(
				not bool(home.call("is_foot_blocked", foot_pt, h_half)),
				"OpeningCutscene straight corridor x=%d foot_y=1074 completely clear of $SceneObstacles" % sample_x
			)
		for parent_pt: Vector2 in [Vector2(1560.0, 1096.0), Vector2(1020.0, 1096.0), Vector2(2080.0, 1096.0), Vector2(2100.0, 1096.0)]:
			_expect(
				not bool(home.call("is_foot_blocked", parent_pt + Vector2(0.0, -24.0), Vector2(28.0, 7.0))),
				"OpeningCutscene parent anchor %s clear of $SceneObstacles" % str(parent_pt)
			)

	# (B) Straight move_and_slide() against $SceneObstacles alone from (2380, 1098) -> (1880, 1098) moves unimpeded with zero Y deflection
	var parent_anchors: Dictionary = {}
	for node: Node in home.get_node("NpcAnchors").get_children():
		if node is Node2D:
			parent_anchors[String(node.get("npc_id"))] = node as Node2D
			var col: CollisionShape2D = node.get_node_or_null("FootBlocker/FootCollision") as CollisionShape2D
			if col != null:
				col.disabled = true
	await physics_frame

	h_player.set_physics_process(false)
	h_player.position = Vector2(2380.0, 1098.0)
	var max_y_drift: float = 0.0
	for _step: int in range(90):
		if h_player.position.x <= 1880.0:
			break
		h_player.velocity = Vector2(-540.0, 0.0)
		h_player.move_and_slide()
		max_y_drift = maxf(max_y_drift, absf(h_player.position.y - 1098.0))
		await physics_frame
	_expect(
		h_player.position.x <= 1880.5 and max_y_drift <= 1.0,
		"ZhiyongHome straight move_and_slide [2380,1098]->[1880,1098] unimpeded by $SceneObstacles (end=%s drift=%.2f)" % [str(h_player.position), max_y_drift]
	)

	# (C) Re-enable parents at BOTH cutscene positions ([1560,1096] & [2080,1096]) and home positions ([1020,1096] & [2100,1096])
	#     and verify physical move_and_slide traversal passes [2380,1098] -> [1880,1098] smoothly without pinching/snagging!
	for col_node: Node in home.get_node("NpcAnchors").get_children():
		var col: CollisionShape2D = col_node.get_node_or_null("FootBlocker/FootCollision") as CollisionShape2D
		if col != null:
			col.disabled = false

	for layout_case: Array in [
		["cutscene_positions", Vector2(1560.0, 1096.0), Vector2(2080.0, 1096.0)],
		["home_positions", Vector2(1020.0, 1096.0), Vector2(2100.0, 1096.0)],
	]:
		if parent_anchors.has("heyigang"):
			(parent_anchors["heyigang"] as Node2D).position = layout_case[1]
		if parent_anchors.has("zhengxiuxiu"):
			(parent_anchors["zhengxiuxiu"] as Node2D).position = layout_case[2]
		await physics_frame
		var res: Dictionary = await _simulate_lateral_traversal(home, 2380.0, 1880.0, 180)
		_expect(
			bool(res["reached"]) and not bool(res["clipped_obstacle"]),
			"ZhiyongHome [2380,1098]->[1880,1098] traversal with parents at %s passes cleanly (end=%s steps=%d)" % [
				String(layout_case[0]), str(res["end_pos"]), int(res["steps"])
			]
		)

	await _free_world(home)
	Engine.time_scale = prev_scale
	Engine.physics_ticks_per_second = prev_tps


# ---------------------------------------------------------------------------
# 4. Hotspot & NPC Reachability + Simulated Click-to-Walk (move_to_and_interact)
# ---------------------------------------------------------------------------

func _verify_hotspot_and_npc_reachability() -> void:
	print("[VERIFY] 4/5 Hotspot & NPC interaction projection + move_to_and_interact reachability")
	var prev_tps: int = Engine.physics_ticks_per_second
	var prev_scale: float = Engine.time_scale
	Engine.physics_ticks_per_second = 360
	Engine.time_scale = 6.0
	var configs: Array[Dictionary] = [
		{"day": 1, "slot": 2, "demo": false, "label": "Day"},
		{"day": 1, "slot": 5, "demo": true, "label": "PlayDemo"},
		{"day": 1, "slot": 6, "demo": false, "label": "Night"},
	]

	for cfg: Dictionary in configs:
		var is_demo: bool = bool(cfg["demo"])
		config_mgr.call("set_demo_mode_override", is_demo)
		save_mgr.call("restart_loop", "verify_reach_" + String(cfg["label"]))
		_go(int(cfg["day"]), int(cfg["slot"]))
		if is_demo:
			for tid: String in ["C-01", "C-02", "C-04", "C-05", "C-06", "C-08", "C-11", "C-13", "C-14"]:
				task_mgr.call("accept_task", tid)
		ui_mgr.call("close_all")

		for entry: Dictionary in ALL_WORLD_SCENES:
			var kind: String = String(entry["kind"])
			var world: Node2D = _spawn_world(kind, String(entry["scene_id"]))
			await process_frame
			await physics_frame
			if not world.has_method("is_foot_blocked"):
				await _free_world(world)
				continue

			var player: CharacterBody2D = world.get("player") as CharacterBody2D
			var bounds: Rect2 = player.get("walking_bounds")
			var p_half: Vector2 = player.call("get_foot_half_extents")
			var tag: String = "%s(%s)" % [kind, String(cfg["label"])]

			var targets: Array[Node2D] = []
			for h: Node in world.get_node("Hotspots").get_children():
				if h is Node2D:
					targets.append(h as Node2D)
			for n: Node in world.get_node("NpcAnchors").get_children():
				if n is Node2D:
					targets.append(n as Node2D)

			for target: Node2D in targets:
				var is_npc: bool = target.has_method("get_standoff_position")
				var t_name: String = String(target.get("npc_id")) if is_npc else String(target.get("title"))
				var interact_global: Vector2 = player.call("get_interaction_position", target)
				var approach_global: Vector2 = player.call("get_approach_position", target)
				var interact_local: Vector2 = world.to_local(interact_global)
				var approach_local: Vector2 = world.to_local(approach_global)

				_expect(
					_point_in_rect_inclusive(approach_local, bounds, 1.0),
					"%s target '%s' approach_position %s inside walking_bounds %s" % [tag, t_name, str(approach_local), str(bounds)]
				)
				_expect(
					approach_local.y - 24.0 >= float(world.call("get_ground_floor_y", approach_local.x)) - 0.75,
					"%s target '%s' approach_position above floor_profile" % [tag, t_name]
				)
				_expect(
					not bool(world.call("is_foot_blocked", Vector2(approach_local.x, approach_local.y - 24.0), p_half)),
					"%s target '%s' approach_position %s clear of $SceneObstacles" % [tag, t_name, str(approach_local)]
				)
				if not is_npc:
					_expect(
						not bool(world.call("is_foot_blocked", Vector2(interact_local.x, interact_local.y - 24.0), p_half)),
						"%s hotspot '%s' interaction_position %s clear of $SceneObstacles" % [tag, t_name, str(interact_local)]
					)
				_expect(
					approach_global.distance_to(interact_global) < 330.0,
					"%s target '%s' approach_position within INTERACTION_RADIUS (dist=%.1f)" % [tag, t_name, approach_global.distance_to(interact_global)]
				)

				# Simulate click-to-walk move_to_and_interact from a separated walkable start point
				var offset_dir: float = -1.0 if approach_local.x > bounds.get_center().x else 1.0
				var start_candidate: Vector2 = Vector2(
					clampf(approach_local.x + offset_dir * 320.0, bounds.position.x + 48.0, bounds.end.x - 48.0),
					bounds.end.y - 4.0
				)
				player.call("cancel_auto_interaction")
				player.position = world.call("resolve_walkable_position", start_candidate, p_half)
				world.call("_ensure_player_clear_of_npcs")
				await physics_frame

				var fired: Array[bool] = [false]
				player.call("move_to_and_interact", target, func() -> void: fired[0] = true)
				var ticks: int = 0
				while not fired[0] and ticks < 220:
					ticks += 1
					await physics_frame
				_expect(
					fired[0],
					"%s target '%s' move_to_and_interact fired callback without timeout (start=%s approach=%s end=%s ticks=%d)" % [
						tag, t_name, str(start_candidate), str(approach_local), str(player.position), ticks
					]
				)
				_expect(
					float(player.call("get_interaction_distance_to", target)) < 330.0,
					"%s target '%s' final distance within 330px" % [tag, t_name]
				)

			await _free_world(world)

	config_mgr.call("set_demo_mode_override", false)
	Engine.time_scale = prev_scale
	Engine.physics_ticks_per_second = prev_tps


# ---------------------------------------------------------------------------
# 5. Layer Clipping (图层穿模) Pixel-Accurate Assertions
# ---------------------------------------------------------------------------

func _verify_cutaway_and_split_depth_clipping() -> void:
	print("[VERIFY] 5/5 Cutaway floor-slab/doorway pixel checks & SplitDepthLayer Z-sort/obstacle checks")
	config_mgr.call("set_demo_mode_override", false)

	# 5A. Cutaway scenes: bottom floor-slab & interior doorway checks across Day & Night
	for kind: String in CUTAWAY_SCENES:
		for slot: int in [2, 6]:
			var period: String = "Day" if slot == 2 else "Night"
			save_mgr.call("restart_loop", "verify_cutaway_%s_%s" % [kind, period])
			_go(1, slot)
			var world: Node2D = _spawn_world(kind)
			await process_frame
			await physics_frame

			var layer: Node2D = world.get_node_or_null("CutawayOcclusionLayer") as Node2D
			_expect(layer != null, "%s (%s) has CutawayOcclusionLayer" % [kind, period])
			if layer == null:
				await _free_world(world)
				continue

			var player: CharacterBody2D = world.get("player") as CharacterBody2D
			var bounds: Rect2 = player.get("walking_bounds")
			var p_half: Vector2 = player.call("get_foot_half_extents")
			var metrics: Dictionary = _player_visual_metrics(player)
			var sole_margin: float = maxf(float(metrics["max_sole_below_foot"]), 2.0)

			# Collect active high-Z occluders (z >= 1320) and cache their AtlasTexture images
			var occluders: Array[Dictionary] = []
			for child: Node in layer.get_children():
				var sp: Sprite2D = child as Sprite2D
				if sp == null or not sp.visible or sp.texture == null:
					continue
				var eff_z: int = _effective_z(sp)
				if eff_z < 1320:
					continue
				var img: Image = sp.texture.get_image()
				var rect: Rect2 = Rect2(sp.global_position, sp.texture.get_size() * sp.global_scale)
				occluders.append({"name": sp.name, "rect": rect, "image": img, "z": eff_z})

			# (i) Max walkable Y across full X range: player's visual foot bottom does NOT intersect bottom floor-slab occluder
			var slab_clip_detail: String = ""
			var x_cursor: float = bounds.position.x
			while x_cursor <= bounds.end.x + 0.1:
				var sample_x: float = minf(x_cursor, bounds.end.x)
				x_cursor += 16.0
				var pos: Vector2 = world.call("resolve_walkable_position", Vector2(sample_x, bounds.end.y), p_half) if world.has_method("resolve_walkable_position") else world.call("clamp_character_to_ground", Vector2(sample_x, bounds.end.y))
				if world.has_method("is_foot_blocked") and bool(world.call("is_foot_blocked", Vector2(pos.x, pos.y - 24.0), p_half)):
					continue
				var foot_y: float = pos.y - 24.0
				var visual_bottom_y: float = foot_y + sole_margin
				for occ: Dictionary in occluders:
					var orect: Rect2 = occ["rect"]
					# Bottom floor-slab strips span horizontally along the bottom cutaway edge
					if orect.position.y < 900.0 and orect.size.x < 900.0:
						continue
					if pos.x < orect.position.x or pos.x >= orect.end.x:
						continue
					if visual_bottom_y > orect.position.y + 0.5:
						var oimg: Image = occ["image"]
						var ix: int = clampi(int(pos.x - orect.position.x), 0, oimg.get_width() - 1)
						var max_iy: int = clampi(int(ceilf(visual_bottom_y - orect.position.y)), 0, oimg.get_height())
						for iy: int in range(max_iy):
							if oimg.get_pixel(ix, iy).a > 0.10:
								slab_clip_detail = "x=%.0f foot_y=%.1f visual_bottom=%.1f hits %s at y=%d (slab_top=%.1f)" % [
									pos.x, foot_y, visual_bottom_y, String(occ["name"]), int(orect.position.y) + iy, orect.position.y
								]
								break
					if not slab_clip_detail.is_empty():
						break
				if not slab_clip_detail.is_empty():
					break
			_expect(
				slab_clip_detail.is_empty(),
				"%s (%s) max walkable Y never clips CutawayOcclusionLayer bottom floor-slab (%s)" % [kind, period, slab_clip_detail]
			)
			if kind == "GulinHome" and slot == 6:
				# gulin_home_night.png shifted upward ~50px; wooden floor ends around y=1018..1026 (below is black concrete cross-section step).
				var max_night_pos: Vector2 = world.call("resolve_walkable_position", Vector2(1450.0, bounds.end.y), p_half) if world.has_method("resolve_walkable_position") else world.call("clamp_character_to_ground", Vector2(1450.0, bounds.end.y))
				_expect(
					max_night_pos.y - 24.0 <= 1032.0,
					"GulinHome (Night) player max walkable foot_y <= 1032.0 on shifted wooden floor (got %.1f)" % (max_night_pos.y - 24.0)
				)
				for anc_node: Node in world.get_node("NpcAnchors").get_children():
					var anc: Node2D = anc_node as Node2D
					if anc != null:
						_expect(
							float(anc.call("get_foot_y")) <= 1032.0,
							"GulinHome (Night) NPC %s foot_y <= 1032.0 on shifted wooden floor (got %.1f)" % [String(anc.get("npc_id")), float(anc.call("get_foot_y"))]
						)

			# (ii) Interior doorway X ranges & vertical cutaway pillars:
			#      - Player passage across doorway X ranges is NOT blocked by $SceneObstacles
			#      - No NpcAnchor (and no _resolve_npc_position fallback) is placed inside any vertical cutaway pillar/side-wall X range
			#      - Every visible occluder sprite keeps source_rect meta synced with its AtlasTexture.region
			for child: Node in layer.get_children():
				var sp: Sprite2D = child as Sprite2D
				if sp != null and sp.visible and sp.texture is AtlasTexture:
					_expect(
						sp.has_meta("source_rect") and (sp.get_meta("source_rect") as Rect2).is_equal_approx((sp.texture as AtlasTexture).region),
						"%s (%s) %s source_rect meta matches active AtlasTexture.region" % [kind, period, sp.name]
					)

			var doorway_range: Vector2 = Vector2.ZERO
			if kind == "ZhiyongHome":
				doorway_range = Vector2(1320.0, 1520.0)
			elif kind in ["StairwellA", "StairwellB"]:
				doorway_range = Vector2(1260.0, 1410.0)
			if doorway_range != Vector2.ZERO and world.has_method("is_foot_blocked"):
				var doorway_passable: bool = true
				var dx: float = doorway_range.x
				while dx <= doorway_range.y + 0.1:
					var has_clear_y: bool = false
					for y_frac: float in [0.15, 0.5, 0.85]:
						var candidate: Vector2 = world.call("clamp_character_to_ground", Vector2(dx, lerpf(bounds.position.y, bounds.end.y, y_frac)))
						if not bool(world.call("is_foot_blocked", Vector2(candidate.x, candidate.y - 24.0), p_half)):
							has_clear_y = true
							break
					if not has_clear_y:
						doorway_passable = false
						break
					dx += 8.0
				_expect(
					doorway_passable,
					"%s (%s) interior doorway X=[%.0f..%.0f] has clear walkable passage across dividing wall" % [kind, period, doorway_range.x, doorway_range.y]
				)

			for occ: Dictionary in occluders:
				var orect: Rect2 = occ["rect"]
				# Vertical pillar / side-wall occluders (tall, narrow strips) must never swallow stationary NPCs
				if orect.size.y >= 400.0 and orect.size.x < 900.0:
					for anc_node: Node in world.get_node("NpcAnchors").get_children():
						var anc: Node2D = anc_node as Node2D
						if anc == null:
							continue
						var n_half: Vector2 = anc.call("get_foot_half_extents")
						var npc_x_span: Rect2 = Rect2(anc.position.x - n_half.x, anc.call("get_foot_y") - 200.0, n_half.x * 2.0, 200.0)
						_expect(
							not npc_x_span.intersects(orect),
							"%s (%s) NPC %s at x=%.0f does not clip behind vertical cutaway pillar %s (%s)" % [
								kind, period, String(anc.get("npc_id")), anc.position.x, String(occ["name"]), str(orect)
							]
						)

			await _free_world(world)

	# 5B. SplitDepthLayer "depth" props: obstacle footprint protection, clean behind/front Z-sort, and day->night crossfade continuity
	for entry: Dictionary in ALL_WORLD_SCENES:
		var kind: String = String(entry["kind"])
		for slot: int in [2, 6]:
			var period: String = "Day" if slot == 2 else "Night"
			save_mgr.call("restart_loop", "verify_split_%s_%s" % [kind, period])
			_go(1, slot)
			var world: Node2D = _spawn_world(kind, String(entry["scene_id"]))
			await process_frame
			await physics_frame

			var split_layer: Node2D = world.get_node_or_null("SplitDepthLayer") as Node2D
			if split_layer == null or split_layer.get_child_count() == 0:
				await _free_world(world)
				continue

			var player: CharacterBody2D = world.get("player") as CharacterBody2D
			player.set_physics_process(false)
			var bounds: Rect2 = player.get("walking_bounds")
			var p_half: Vector2 = player.call("get_foot_half_extents")
			var obs_rects: Array = world.call("get_active_obstacle_rects") if world.has_method("get_active_obstacle_rects") else []

			for child: Node in split_layer.get_children():
				var prop: Sprite2D = child as Sprite2D
				if prop == null or not prop.visible or prop.texture == null:
					continue
				var meta: Dictionary = prop.get_meta("entry", {})
				if String(meta.get("mode", "")) != "depth":
					continue
				var prop_id: String = String(meta.get("id", prop.name))
				var prop_rect: Rect2 = Rect2(prop.position, prop.texture.get_size() * prop.scale)
				var prop_z: int = prop.z_index
				_expect(not prop.z_as_relative, "%s (%s) SplitDepthLayer/%s uses absolute z_index" % [kind, period, prop_id])

				# Check if the prop's ground baseline (y = prop_z) intrudes into the walkable floor band
				var intrudes_walk_band: bool = false
				var sample_mid_x: float = clampf(prop_rect.get_center().x, bounds.position.x, bounds.end.x)
				if prop_rect.end.x > bounds.position.x + 8.0 and prop_rect.position.x < bounds.end.x - 8.0:
					var min_foot_at_mid: float = float(world.call("get_ground_floor_y", sample_mid_x))
					var max_foot_at_mid: float = bounds.end.y - 24.0
					if float(prop_z) > min_foot_at_mid + 2.0 and float(prop_z) <= max_foot_at_mid + 4.0:
						intrudes_walk_band = true

				if intrudes_walk_band:
					var matching_obs: bool = false
					var probe_band: Rect2 = Rect2(prop_rect.position.x - 16.0, float(prop_z) - 48.0, prop_rect.size.x + 32.0, 64.0)
					for obs: Rect2 in obs_rects:
						if obs.intersects(probe_band):
							matching_obs = true
							break
					_expect(
						matching_obs,
						"%s (%s) SplitDepthLayer/%s (z=%d, rect=%s) intruding into walkable floor is protected by $SceneObstacles" % [
							kind, period, prop_id, prop_z, str(prop_rect)
						]
					)

				# Check Z-sorting behind (foot_y < prop_z) and in front (foot_y > prop_z) wherever walkable space exists
				var min_foot: float = float(world.call("get_ground_floor_y", sample_mid_x))
				var max_foot: float = bounds.end.y - 24.0
				if kind == "ZhiyongHome" and prop_id in ["zy_grocery_counter", "zy_bed"]:
					var scan_x: float = maxf(bounds.position.x, prop_rect.position.x)
					var scan_end_x: float = minf(bounds.end.x, prop_rect.end.x)
					var exposed_pt: Vector2 = Vector2.INF
					while scan_x <= scan_end_x + 0.1 and exposed_pt == Vector2.INF:
						var cx: float = minf(scan_x, scan_end_x)
						scan_x += 8.0
						var fy: float = float(world.call("get_ground_floor_y", cx))
						while fy < float(prop_z) - 0.5:
							if not bool(world.call("is_foot_blocked", Vector2(cx, fy), p_half)):
								exposed_pt = Vector2(cx, fy)
								break
							fy += 2.0
					_expect(
						exposed_pt == Vector2.INF,
						"%s (%s) %s blocks full horizontal footprint behind prop (exposed=%s)" % [kind, period, prop_id, str(exposed_pt)]
					)
				if min_foot <= float(prop_z) - 3.0:
					var behind_pos: Vector2 = Vector2(sample_mid_x, min_foot + 24.0)
					if not (world.has_method("is_foot_blocked") and bool(world.call("is_foot_blocked", Vector2(behind_pos.x, min_foot), p_half))):
						player.position = behind_pos
						player.z_index = roundi(float(player.call("get_foot_y")))
						_expect(player.z_index < prop.z_index, "%s (%s) player behind %s sorts with player.z < prop.z (%d < %d)" % [kind, period, prop_id, player.z_index, prop.z_index])
				if max_foot >= float(prop_z) + 3.0:
					var front_pos: Vector2 = Vector2(sample_mid_x, max_foot + 24.0)
					if not (world.has_method("is_foot_blocked") and bool(world.call("is_foot_blocked", Vector2(front_pos.x, max_foot), p_half))):
						player.position = front_pos
						player.z_index = roundi(float(player.call("get_foot_y")))
						_expect(player.z_index > prop.z_index, "%s (%s) player in front of %s sorts with player.z > prop.z (%d > %d)" % [kind, period, prop_id, player.z_index, prop.z_index])

			if kind == "ZhiyongHome":
				var curtain_sp: Sprite2D = split_layer.get_node_or_null("zy_curtains") as Sprite2D
				_expect(curtain_sp != null and curtain_sp.texture != null, "ZhiyongHome (%s) zy_curtains sprite present" % period)
				if curtain_sp != null and curtain_sp.texture != null:
					var c_img: Image = curtain_sp.texture.get_image()
					var max_center_alpha: float = 0.0
					for cy: int in range(60, mini(390, c_img.get_height()), 4):
						for cx: int in range(80, mini(210, c_img.get_width()), 4):
							max_center_alpha = maxf(max_center_alpha, c_img.get_pixel(cx, cy).a)
					_expect(
						max_center_alpha <= 0.02,
						"ZhiyongHome (%s) zy_curtains window pane center stays transparent/static (max_a=%.3f)" % [period, max_center_alpha]
					)

			if kind == "StreetResidentialA" and slot == 6:
				var rack_sp: Sprite2D = split_layer.get_node_or_null("a_clothes_rack") as Sprite2D
				_expect(rack_sp != null and rack_sp.texture != null, "StreetResidentialA (night) a_clothes_rack sprite present")
				if rack_sp != null and rack_sp.texture != null:
					var fg_img: Image = rack_sp.texture.get_image()
					var max_sliver_a: float = 0.0
					for sy: int in range(200, mini(330, fg_img.get_height()), 2):
						for sx: int in range(106, mini(152, fg_img.get_width()), 2):
							max_sliver_a = maxf(max_sliver_a, fg_img.get_pixel(sx, sy).a)
					_expect(
						max_sliver_a <= 0.02,
						"StreetResidentialA (night) a_clothes_rack has no detached ground-bag slivers (max_a=%.3f)" % max_sliver_a
					)
					var patch_sp: Sprite2D = rack_sp.get_meta("patch", null) as Sprite2D
					_expect(patch_sp != null and patch_sp.texture != null, "StreetResidentialA (night) a_clothes_rack clean_bg patch present")
					if patch_sp != null and patch_sp.texture != null:
						var bg_img: Image = patch_sp.texture.get_image()
						var max_bleed_luma: float = 0.0
						for by: int in range(20, mini(240, bg_img.get_height()), 2):
							for bx: int in range(146, mini(196, bg_img.get_width()), 2):
								var p: Color = bg_img.get_pixel(bx, by)
								max_bleed_luma = maxf(max_bleed_luma, maxf(p.r, maxf(p.g, p.b)))
						_expect(
							max_bleed_luma <= 0.25,
							"StreetResidentialA (night) a_clothes_rack clean_bg has no bright unremoved cloth ghost (max_rgb=%.3f)" % max_bleed_luma
						)

			# On Day instance, trigger live Day -> Night transition and assert foreground occlusion does not pop to 0 alpha without snapshot
			if slot == 2:
				_go(1, 6)
				var has_split_snapshot: bool = (
					world.has_node("SplitDepthCrossfadeSnapshot")
					or world.has_node("SplitLayerCrossfadeSnapshot")
					or split_layer.get_children().any(func(n: Node) -> bool: return String(n.name).contains("Snapshot"))
				)
				for child: Node in split_layer.get_children():
					var prop: Sprite2D = child as Sprite2D
					if prop == null or not prop.visible:
						continue
					var meta: Dictionary = prop.get_meta("entry", {})
					if String(meta.get("mode", "")) == "depth":
						_expect(
							prop.modulate.a >= 0.99 or has_split_snapshot,
							"%s Day->Night crossfade preserves SplitDepthLayer/%s occlusion without 0-alpha pop" % [kind, prop.name]
						)

			await _free_world(world)


# ---------------------------------------------------------------------------
# 6. Full-Window (1280x720) Visual Acceptance Screenshot Capture
# ---------------------------------------------------------------------------

func _save_window_shot(out_dir: String, filename: String) -> void:
	await process_frame
	await physics_frame
	await process_frame
	await create_timer(0.35).timeout
	RenderingServer.force_draw(false)
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	_expect(
		image != null and image.get_size() == Vector2i(1280, 720),
		"Screenshot %s is exact full-window 1280x720 (got %s)" % [filename, str(image.get_size() if image != null else Vector2i.ZERO)]
	)
	if image != null:
		var full_path: String = out_dir.path_join(filename)
		var err: Error = image.save_png(full_path)
		_expect(err == OK, "Saved visual screenshot: " + full_path)
		print("[VERIFY][SHOT] " + full_path)


func _capture_visual_acceptance_shots(out_dir: String) -> void:
	print("[VERIFY] Capturing 4 full-window 1280x720 visual acceptance screenshots to: " + out_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	await process_frame

	config_mgr.call("set_demo_mode_override", true)
	if demo_day_guard != null:
		demo_day_guard.call("set_lock_override", false)
	ui_mgr.call("close_all")
	ui_mgr.set("main", null)
	save_mgr.call("reset_all_save")
	save_mgr.call("restart_loop", "visual_capture_run")

	var main: Node = (load("res://scenes/main/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame
	ui_mgr.call("close_all")

	# Shot 1: ZhiyongHome (Day D1_2) — character standing beside cutaway dividing doorway & dining table furniture footprint
	_go(1, 2)
	ui_mgr.call("close_all")
	main.call("change_world_scene", "S1")
	await process_frame
	await physics_frame
	var world: Node2D = main.get("current_world") as Node2D
	var player: CharacterBody2D = world.get("player") as CharacterBody2D
	var p_half: Vector2 = player.call("get_foot_half_extents")
	player.position = world.call("resolve_walkable_position", Vector2(1660.0, 1098.0), p_half) if world.has_method("resolve_walkable_position") else Vector2(1660.0, 1098.0)
	world.call("_arbitrate_focus")
	await _save_window_shot(out_dir, "verify_01_zhiyong_home_cutaway_doorway.png")

	# Shot 2: GulinHome (Night D1_6) — night cutaway alignment (~50px shift fix), indoor coffee table/sofa depth & NPC standoff
	_go(1, 6)
	ui_mgr.call("close_all")
	main.call("change_world_scene", "S5")
	await process_frame
	await physics_frame
	world = main.get("current_world") as Node2D
	player = world.get("player") as CharacterBody2D
	player.position = world.call("resolve_walkable_position", Vector2(1380.0, 1096.0), p_half) if world.has_method("resolve_walkable_position") else Vector2(1380.0, 1096.0)
	world.call("_arbitrate_focus")
	await _save_window_shot(out_dir, "verify_02_gulin_home_night_cutaway.png")

	# Shot 3: StreetResidentialB (Day D1_2) — outdoor split-depth ping-pong table occlusion (player behind z<1199, NPC in front z>1199)
	_go(1, 2)
	ui_mgr.call("close_all")
	main.call("change_world_scene", "S6")
	await process_frame
	await physics_frame
	world = main.get("current_world") as Node2D
	player = world.get("player") as CharacterBody2D
	player.position = world.call("resolve_walkable_position", Vector2(2240.0, 1222.0), p_half) if world.has_method("resolve_walkable_position") else Vector2(2240.0, 1222.0)
	world.call("_arbitrate_focus")
	await _save_window_shot(out_dir, "verify_03_street_b_split_depth_props.png")

	# Shot 4: SecondhandShop (Day D1_2) — counter depth focus, blurred foreground z=1600, prompt tag z>=1649 above foreground
	_go(1, 2)
	ui_mgr.call("close_all")
	main.call("change_world_scene", "S8")
	await process_frame
	await physics_frame
	world = main.get("current_world") as Node2D
	player = world.get("player") as CharacterBody2D
	for hot: Node in world.get_node("Hotspots").get_children():
		if hot is Node2D and String(hot.get("payload").get("kind", "")) == "shop":
			player.position = world.to_local(player.call("get_interaction_position", hot))
			break
	for _tick: int in range(36):
		await physics_frame
	world.call("_arbitrate_focus")
	await _save_window_shot(out_dir, "verify_04_secondhand_shop_foreground_prompts.png")

	ui_mgr.call("close_all")
	main.queue_free()
	current_scene = null
	await process_frame
	await process_frame
	config_mgr.call("set_demo_mode_override", false)
