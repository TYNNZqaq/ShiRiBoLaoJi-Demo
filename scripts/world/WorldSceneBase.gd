class_name WorldSceneBase
extends Node2D

signal interaction_requested(payload: Dictionary)

const HOTSPOT_SCENE: PackedScene = preload("res://scenes/entities/InteractHotspot.tscn")
const NPC_SCENE: PackedScene = preload("res://scenes/entities/NpcAnchor.tscn")
const SEAL_PROXIMITY_RADIUS: float = 380.0
const TRAM_SEAL_POS: Vector2 = Vector2(1690.0, 1030.0)

@export var scene_id: String = "S0"
@export var world_kind: String = "StreetResidentialA"

var _saved_smoothing := false
var closeup_active: bool = false
var camera_tween: Tween
var _seal_shown: bool = false
var _seal_tween: Tween
var visual_rig: Node
var scene_obstacles: Node2D
var _obstacles_disabled_for_opening: bool = false
var _first_time_apply: bool = true
var entry_push_tween: Tween
var _stair_base_player_scale: float = 0.78
var _stair_base_sprite_above_foot: float = 148.0

@onready var camera: Camera2D = $SceneCamera
@onready var player: PlayerZhiyong = $PlayerZhiyong
@onready var seal_label: Label = $SealOverlay/SealLabel


func _ready() -> void:
	$BackgroundDay.z_index = -100
	$BackgroundNight.z_index = -100
	$RainOverlay.z_index = -100
	$Hotspots.z_index = 500
	$NpcAnchors.z_index = 0
	$SealOverlay.z_index = 2000
	scene_obstacles = get_node_or_null("SceneObstacles") as Node2D
	if scene_obstacles == null:
		scene_obstacles = Node2D.new()
		scene_obstacles.name = "SceneObstacles"
		add_child(scene_obstacles)
	player.z_as_relative = false
	TimeSystem.time_slot_changed.connect(_on_time_changed)
	TaskManager.active_tasks_changed.connect(refresh_interactions)
	TaskManager.event_completed.connect(_on_event_completed)
	TaskManager.daily_pool_updated.connect(refresh_interactions)
	seal_label.visible = false
	seal_label.modulate.a = 0.0
	if world_kind == "TramCrossing":
		seal_label.position = Vector2(1190.0, 708.0)
		seal_label.size = Vector2(1000.0, 60.0)
		seal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		seal_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		seal_label.add_theme_font_size_override("font_size", 42)
		seal_label.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.06, 0.92))
		seal_label.add_theme_constant_override("outline_size", 6)
	_sync_walkable_bounds()
	if player != null and player.sprite != null:
		_stair_base_player_scale = maxf(0.01, player.sprite.scale.y)
		_stair_base_sprite_above_foot = PlayerZhiyong.FOOT_OFFSET_Y - player.sprite.position.y
	visual_rig = preload("res://scripts/world/WorldVisualRig.gd").new()
	add_child(visual_rig)
	visual_rig.build(self)
	$Hotspots.child_entered_tree.connect(visual_rig.on_actor_added)
	$NpcAnchors.child_entered_tree.connect(visual_rig.on_actor_added)
	_on_time_changed(TimeSystem.current_day, TimeSystem.current_slot, TimeSystem.is_night_slot())
	apply_spawn_point("default")


func _physics_process(_delta: float) -> void:
	_sync_obstacle_opening_state()
	_apply_stair_perspective_scale()
	player.z_index = roundi(player.get_foot_y())
	if not closeup_active and (camera_tween == null or not camera_tween.is_running()):
		camera.position = Vector2(clampf(player.position.x, 1152.0, 1872.0), 648.0)
	_update_seal_label_proximity()
	if visual_rig != null:
		visual_rig.update_frame(camera)


func _sync_walkable_bounds() -> void:
	if player == null:
		return
	var base_bounds: Rect2 = player.walking_bounds
	var bounds_node: ReferenceRect = get_node_or_null("WalkableBounds") as ReferenceRect
	if bounds_node != null:
		base_bounds = Rect2(bounds_node.position, bounds_node.size)
	var grounded_bounds: Array = _grounding_rules().get("anchor_bounds", [])
	if grounded_bounds.size() != 4:
		var obs_bounds: Variant = _night_grounding_rules().get("anchor_bounds", [])
		if obs_bounds is Array:
			grounded_bounds = obs_bounds as Array
	if grounded_bounds.size() == 4:
		base_bounds = Rect2(float(grounded_bounds[0]), float(grounded_bounds[1]), float(grounded_bounds[2]), float(grounded_bounds[3]))
	if TimeSystem.is_night_slot():
		var night_rules: Dictionary = _night_grounding_rules()
		var night_anchor: Variant = night_rules.get("night_anchor_bounds", [])
		if night_anchor is Array and (night_anchor as Array).size() == 4:
			var na: Array = night_anchor as Array
			base_bounds = Rect2(float(na[0]), float(na[1]), float(na[2]), float(na[3]))
		else:
			if night_rules.has("night_y_offset"):
				base_bounds.position.y += float(night_rules["night_y_offset"])
			var night_prof: Variant = night_rules.get("night_floor_profile", [])
			if night_prof is Array and not (night_prof as Array).is_empty():
				var min_prof_foot_y: float = INF
				for pt: Variant in night_prof as Array:
					if pt is Array and (pt as Array).size() >= 2:
						min_prof_foot_y = minf(min_prof_foot_y, float((pt as Array)[1]))
				if not is_inf(min_prof_foot_y):
					var min_char_y: float = min_prof_foot_y - PlayerZhiyong.FOOT_OFFSET_Y
					if min_char_y < base_bounds.position.y:
						var old_end_y: float = base_bounds.end.y
						base_bounds.position.y = min_char_y
						base_bounds.size.y = maxf(8.0, old_end_y - base_bounds.position.y)
			if night_rules.has("night_max_foot_y"):
				var max_char_y: float = float(night_rules["night_max_foot_y"]) - PlayerZhiyong.FOOT_OFFSET_Y
				base_bounds.position.y = minf(base_bounds.position.y, max_char_y - 8.0)
				base_bounds.size.y = maxf(8.0, max_char_y - base_bounds.position.y)
	player.walking_bounds = base_bounds


func _grounding_rules() -> Dictionary:
	return GameConfig.config_data.get("scene_grounding", {}).get(world_kind, {})


func _night_grounding_rules() -> Dictionary:
	var raw_obs: Variant = GameConfig.config_data.get("scene_obstacles", {}).get(world_kind, null)
	if raw_obs is Dictionary:
		return raw_obs as Dictionary
	var obs_night: Variant = GameConfig.config_data.get("scene_obstacles", {}).get("night_grounding", {}).get(world_kind, null)
	if obs_night is Dictionary:
		return obs_night as Dictionary
	var vis_night: Variant = GameConfig.config_data.get("world_visual", {}).get("night_grounding", {}).get(world_kind, null)
	if vis_night is Dictionary:
		return vis_night as Dictionary
	return {}


func _obstacle_entries() -> Array:
	var raw: Variant = GameConfig.config_data.get("scene_obstacles", {}).get(world_kind, null)
	if raw is Array:
		return raw as Array
	if raw is Dictionary:
		var inner: Variant = (raw as Dictionary).get("obstacles", [])
		if inner is Array:
			return inner as Array
	var fallback: Variant = _grounding_rules().get("obstacles", [])
	return fallback as Array if fallback is Array else []


func _resolve_obstacle_rect(entry: Dictionary, night: bool) -> Rect2:
	var raw: Variant = entry.get("night_rect") if (night and entry.has("night_rect")) else entry.get("rect", [])
	if not raw is Array or (raw as Array).size() != 4:
		return Rect2()
	var arr: Array = raw as Array
	var w: float = float(arr[2])
	var h: float = float(arr[3])
	if w <= 0.0 or h <= 0.0:
		return Rect2()
	return Rect2(float(arr[0]), float(arr[1]), w, h)


func _rebuild_scene_obstacles(night: bool) -> void:
	if scene_obstacles == null:
		scene_obstacles = get_node_or_null("SceneObstacles") as Node2D
		if scene_obstacles == null:
			scene_obstacles = Node2D.new()
			scene_obstacles.name = "SceneObstacles"
			add_child(scene_obstacles)
	for child: Node in scene_obstacles.get_children():
		scene_obstacles.remove_child(child)
		child.queue_free()
	var entries: Array = _obstacle_entries()
	var disable_now: bool = player != null and player.is_carrying_opening_cup
	_obstacles_disabled_for_opening = disable_now
	for index: int in range(entries.size()):
		if not entries[index] is Dictionary:
			continue
		var entry: Dictionary = entries[index] as Dictionary
		var rect: Rect2 = _resolve_obstacle_rect(entry, night)
		if not rect.has_area():
			continue
		var body := StaticBody2D.new()
		body.name = String(entry.get("id", "Obstacle_%d" % index))
		body.collision_layer = 1
		body.collision_mask = 0
		body.input_pickable = false
		body.set_meta("obstacle_id", body.name)
		body.set_meta("obstacle_rect", rect)
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		col.position = rect.position + rect.size * 0.5
		if String(entry.get("shape", "rect")) == "capsule":
			var cap := CapsuleShape2D.new()
			if rect.size.x >= rect.size.y:
				cap.radius = rect.size.y * 0.5
				cap.height = maxf(rect.size.x, rect.size.y)
				col.rotation = PI * 0.5
			else:
				cap.radius = rect.size.x * 0.5
				cap.height = rect.size.y
				col.rotation = 0.0
			col.shape = cap
		else:
			var box := RectangleShape2D.new()
			box.size = rect.size
			col.shape = box
		col.disabled = disable_now
		body.add_child(col)
		scene_obstacles.add_child(body)


func _sync_obstacle_opening_state() -> void:
	if scene_obstacles == null:
		return
	var disable_now: bool = player != null and player.is_carrying_opening_cup
	if disable_now == _obstacles_disabled_for_opening:
		return
	_obstacles_disabled_for_opening = disable_now
	for body: Node in scene_obstacles.get_children():
		var col := body.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if col != null:
			col.disabled = disable_now


func get_active_obstacle_rects() -> Array[Rect2]:
	var night: bool = TimeSystem.is_night_slot()
	var result: Array[Rect2] = []
	for raw: Variant in _obstacle_entries():
		if not raw is Dictionary:
			continue
		var rect: Rect2 = _resolve_obstacle_rect(raw as Dictionary, night)
		if rect.has_area():
			result.append(rect)
	return result


func is_foot_blocked(foot_point: Vector2, foot_half_extents: Vector2 = Vector2.ZERO) -> bool:
	var ext := Vector2(maxf(0.0, foot_half_extents.x), maxf(0.0, foot_half_extents.y))
	for obs: Rect2 in get_active_obstacle_rects():
		if (
			foot_point.x > obs.position.x - ext.x + 0.01
			and foot_point.x < obs.end.x + ext.x - 0.01
			and foot_point.y > obs.position.y - ext.y + 0.01
			and foot_point.y < obs.end.y + ext.y - 0.01
		):
			return true
	return false


func get_ground_floor_y(x: float) -> float:
	# 配置记录底图路面边界的真实像素 Y，统一转换到 -24px 脚底契约。
	var profile: Array = []
	if TimeSystem.is_night_slot():
		var night_prof: Variant = _night_grounding_rules().get("night_floor_profile", [])
		if night_prof is Array and not (night_prof as Array).is_empty():
			profile = night_prof as Array
	if profile.is_empty():
		profile = _grounding_rules().get("floor_profile", [])
	if profile.is_empty():
		return player.walking_bounds.position.y + PlayerZhiyong.FOOT_OFFSET_Y
	for index: int in range(1, profile.size()):
		var previous: Array = profile[index - 1]
		var next: Array = profile[index]
		if x <= float(next[0]):
			var weight: float = clampf((x - float(previous[0])) / maxf(1.0, float(next[0]) - float(previous[0])), 0.0, 1.0)
			return lerpf(float(previous[1]), float(next[1]), weight)
	return float(profile.back()[1])


func _get_max_character_y() -> float:
	var max_y: float = player.walking_bounds.end.y
	if TimeSystem.is_night_slot():
		var night_rules: Dictionary = _night_grounding_rules()
		if night_rules.has("night_max_foot_y"):
			max_y = minf(max_y, float(night_rules["night_max_foot_y"]) - PlayerZhiyong.FOOT_OFFSET_Y)
	return maxf(player.walking_bounds.position.y, max_y)


func _stair_zones() -> Array:
	var raw: Variant = _grounding_rules().get("stair_zones", [])
	return raw as Array if raw is Array else []


func _get_stair_x_bounds(zone: Dictionary, foot_y: float) -> Vector2:
	var base_y: float = float(zone.get("base_foot_y", 1248.0))
	var top_y: float = float(zone.get("top_foot_y", 678.0))
	var bot_range: Array = zone.get("bottom_x_range", [2348.0, 2780.0])
	var top_range: Array = zone.get("top_x_range", [2348.0, 2615.0])
	var denom: float = maxf(1.0, base_y - top_y)
	var t: float = clampf((base_y - foot_y) / denom, 0.0, 1.0)
	return Vector2(
		lerpf(float(bot_range[0]), float(top_range[0]), t),
		lerpf(float(bot_range[1]), float(top_range[1]), t)
	)


func _get_stair_min_foot_y(x: float) -> float:
	var best: float = INF
	for raw: Variant in _stair_zones():
		if not raw is Dictionary:
			continue
		var zone: Dictionary = raw as Dictionary
		var base_y: float = float(zone.get("base_foot_y", 1248.0))
		var top_y: float = float(zone.get("top_foot_y", 678.0))
		var bot_range: Array = zone.get("bottom_x_range", [2348.0, 2780.0])
		var top_range: Array = zone.get("top_x_range", [2348.0, 2615.0])
		var bot_l: float = float(bot_range[0])
		var bot_r: float = float(bot_range[1])
		var top_l: float = float(top_range[0])
		var top_r: float = float(top_range[1])
		if x < minf(bot_l, top_l) - 0.01 or x > maxf(bot_r, top_r) + 0.01:
			continue
		var t_max: float = 1.0
		if x < top_l and top_l > bot_l:
			t_max = minf(t_max, clampf((x - bot_l) / (top_l - bot_l), 0.0, 1.0))
		elif x < bot_l and bot_l > top_l:
			continue
		if x > top_r and bot_r > top_r:
			t_max = minf(t_max, clampf((bot_r - x) / (bot_r - top_r), 0.0, 1.0))
		elif x > bot_r and top_r > bot_r:
			continue
		best = minf(best, lerpf(base_y, top_y, t_max))
	return best


func _apply_stair_perspective_scale() -> void:
	var zones: Array = _stair_zones()
	if zones.is_empty() or player == null or player.sprite == null:
		return
	var foot_y: float = player.get_foot_y()
	var scale_mul: float = 1.0
	for raw: Variant in zones:
		if not raw is Dictionary:
			continue
		var zone: Dictionary = raw as Dictionary
		var base_y: float = float(zone.get("base_foot_y", 1248.0))
		var top_y: float = float(zone.get("top_foot_y", 678.0))
		var bot_range: Array = zone.get("bottom_x_range", [2348.0, 2780.0])
		if foot_y < base_y and player.position.x >= float(bot_range[0]) - 40.0 and player.position.x <= float(bot_range[1]) + 40.0:
			var t: float = clampf((base_y - foot_y) / maxf(1.0, base_y - top_y), 0.0, 1.0)
			scale_mul = minf(scale_mul, lerpf(1.0, float(zone.get("top_scale_mul", 0.72)), t))
	player.sprite.scale = Vector2.ONE * (_stair_base_player_scale * scale_mul)
	player.sprite.position.y = PlayerZhiyong.FOOT_OFFSET_Y - _stair_base_sprite_above_foot * scale_mul
	var shadow := player.get_node_or_null("GroundContactShadow") as Node2D
	if shadow != null:
		shadow.scale = Vector2.ONE * scale_mul
	var reflection := player.get_node_or_null("WetReflection") as Node2D
	if reflection != null:
		var mirror: float = float(GameConfig.get_section("world_visual").get("rain", {}).get("reflection_scale_y", -0.45))
		reflection.scale = player.sprite.scale * Vector2(1.0, mirror)
		reflection.position.y = PlayerZhiyong.FOOT_OFFSET_Y + _stair_base_sprite_above_foot * scale_mul * absf(mirror)


func _get_min_foot_y(x: float) -> float:
	var min_fy: float = player.walking_bounds.position.y + PlayerZhiyong.FOOT_OFFSET_Y
	if not _grounding_rules().is_empty() or (TimeSystem.is_night_slot() and _night_grounding_rules().has("night_floor_profile")):
		min_fy = maxf(min_fy, get_ground_floor_y(x))
	var stair_min_fy: float = _get_stair_min_foot_y(x)
	if not is_inf(stair_min_fy):
		min_fy = minf(min_fy, stair_min_fy)
	return minf(min_fy, _get_max_foot_y())


func _get_max_foot_y() -> float:
	return _get_max_character_y() + PlayerZhiyong.FOOT_OFFSET_Y


func _clamp_foot_y_at_x(foot_y: float, x: float) -> float:
	var cx: float = clampf(x, player.walking_bounds.position.x, player.walking_bounds.end.x)
	return clampf(foot_y, _get_min_foot_y(cx), _get_max_foot_y())


func _is_valid_walkable_foot(cand: Vector2, foot_half_extents: Vector2) -> bool:
	if cand.x < player.walking_bounds.position.x - 0.01 or cand.x > player.walking_bounds.end.x + 0.01:
		return false
	var cx: float = clampf(cand.x, player.walking_bounds.position.x, player.walking_bounds.end.x)
	var min_fy: float = _get_min_foot_y(cx)
	var max_fy: float = _get_max_foot_y()
	if cand.y < min_fy - 0.01 or cand.y > max_fy + 0.01:
		return false
	var cy: float = clampf(cand.y, min_fy, max_fy)
	return not is_foot_blocked(Vector2(cx, cy), foot_half_extents)


func clamp_character_to_ground(point: Vector2) -> Vector2:
	var min_pos: Vector2 = player.walking_bounds.position
	var max_pos := Vector2(player.walking_bounds.end.x, _get_max_character_y())
	var foot_y: float = point.y + PlayerZhiyong.FOOT_OFFSET_Y
	var cur_foot_y: float = player.get_foot_y() if player != null else foot_y
	for raw: Variant in _stair_zones():
		if not raw is Dictionary:
			continue
		var zone: Dictionary = raw as Dictionary
		var base_y: float = float(zone.get("base_foot_y", 1248.0))
		var top_y: float = float(zone.get("top_foot_y", 678.0))
		var bot_range: Array = zone.get("bottom_x_range", [2348.0, 2780.0])
		var bot_l: float = float(bot_range[0])
		var bot_r: float = float(bot_range[1])
		var on_stairs_now: bool = player != null and cur_foot_y < base_y - 1.0 and player.position.x >= bot_l - 32.0 and player.position.x <= bot_r + 32.0 and point.x >= bot_l - 120.0 and point.x <= bot_r + 120.0
		var entering_stairs: bool = foot_y < base_y and point.x >= bot_l and point.x <= bot_r
		if foot_y < base_y and (on_stairs_now or entering_stairs):
			var clamped_fy: float = clampf(foot_y, top_y, _get_max_foot_y())
			var x_bounds: Vector2 = _get_stair_x_bounds(zone, clamped_fy)
			return Vector2(clampf(point.x, x_bounds.x, x_bounds.y), clamped_fy - PlayerZhiyong.FOOT_OFFSET_Y)
	var bounded: Vector2 = point.clamp(min_pos, max_pos)
	if not _grounding_rules().is_empty() or (TimeSystem.is_night_slot() and _night_grounding_rules().has("night_floor_profile")):
		bounded.y = minf(max_pos.y, maxf(bounded.y, get_ground_floor_y(bounded.x) - PlayerZhiyong.FOOT_OFFSET_Y))
	return bounded


func resolve_walkable_position(point: Vector2, foot_half_extents: Vector2 = Vector2.ZERO) -> Vector2:
	if player == null:
		return point
	var bounded: Vector2 = clamp_character_to_ground(point)
	var active_rects: Array[Rect2] = get_active_obstacle_rects()
	if active_rects.is_empty():
		return bounded
	var foot := Vector2(bounded.x, bounded.y + PlayerZhiyong.FOOT_OFFSET_Y)
	var ext := Vector2(maxf(0.0, foot_half_extents.x), maxf(0.0, foot_half_extents.y))
	var pad := ext + Vector2(2.0, 2.0)
	var from_overhead: bool = point.y < bounded.y - 0.5
	var was_clamped: bool = point.distance_squared_to(bounded) > 0.25
	var expanded_all: Array[Rect2] = []
	var overlapping_expanded: Array[Rect2] = []
	for obs: Rect2 in active_rects:
		var exp_r: Rect2 = obs.grow_individual(pad.x, pad.y, pad.x, pad.y)
		expanded_all.append(exp_r)
		if (
			foot.x > exp_r.position.x + 0.01
			and foot.x < exp_r.end.x - 0.01
			and foot.y > exp_r.position.y + 0.01
			and foot.y < exp_r.end.y - 0.01
		):
			overlapping_expanded.append(exp_r)
	if was_clamped:
		if overlapping_expanded.is_empty():
			return bounded
	else:
		if not is_foot_blocked(foot, ext):
			return bounded
	if from_overhead and not overlapping_expanded.is_empty():
		var best_front_y: float = INF
		var found_front: bool = false
		for exp_r: Rect2 in overlapping_expanded:
			var front_cand := Vector2(foot.x, exp_r.end.y)
			if _is_valid_walkable_foot(front_cand, ext) and front_cand.y < best_front_y:
				best_front_y = front_cand.y
				found_front = true
		if found_front:
			return clamp_character_to_ground(Vector2(foot.x, best_front_y - PlayerZhiyong.FOOT_OFFSET_Y))
	var candidates: Array[Vector2] = []
	var primary_set: Array[Rect2] = overlapping_expanded if not overlapping_expanded.is_empty() else expanded_all
	for exp_r: Rect2 in primary_set:
		var cx: float = clampf(foot.x, exp_r.position.x, exp_r.end.x)
		candidates.append(Vector2(cx, exp_r.end.y))
		candidates.append(Vector2(exp_r.position.x, _clamp_foot_y_at_x(foot.y, exp_r.position.x)))
		candidates.append(Vector2(exp_r.end.x, _clamp_foot_y_at_x(foot.y, exp_r.end.x)))
		candidates.append(Vector2(cx, exp_r.position.y))
	var max_fy: float = _get_max_foot_y()
	for exp_r: Rect2 in expanded_all:
		var cx: float = clampf(foot.x, exp_r.position.x, exp_r.end.x)
		candidates.append(Vector2(cx, exp_r.end.y))
		candidates.append(Vector2(exp_r.position.x, _clamp_foot_y_at_x(foot.y, exp_r.position.x)))
		candidates.append(Vector2(exp_r.end.x, _clamp_foot_y_at_x(foot.y, exp_r.end.x)))
		candidates.append(Vector2(cx, exp_r.position.y))
		candidates.append(Vector2(exp_r.position.x, exp_r.end.y))
		candidates.append(Vector2(exp_r.end.x, exp_r.end.y))
		candidates.append(Vector2(exp_r.position.x, exp_r.position.y))
		candidates.append(Vector2(exp_r.end.x, exp_r.position.y))
		candidates.append(Vector2(exp_r.position.x, _clamp_foot_y_at_x(max_fy, exp_r.position.x)))
		candidates.append(Vector2(exp_r.end.x, _clamp_foot_y_at_x(max_fy, exp_r.end.x)))
		var min_left_y: float = _get_min_foot_y(clampf(exp_r.position.x, player.walking_bounds.position.x, player.walking_bounds.end.x))
		var min_right_y: float = _get_min_foot_y(clampf(exp_r.end.x, player.walking_bounds.position.x, player.walking_bounds.end.x))
		candidates.append(Vector2(exp_r.position.x, min_left_y))
		candidates.append(Vector2(exp_r.end.x, min_right_y))
	for exp_a: Rect2 in expanded_all:
		for exp_b: Rect2 in expanded_all:
			if exp_a == exp_b:
				continue
			for bx: float in [exp_b.position.x, exp_b.end.x]:
				for ay: float in [exp_a.end.y, exp_a.position.y]:
					candidates.append(Vector2(bx, ay))
	var best_foot: Vector2 = foot
	var best_dist_sq: float = INF
	var found: bool = false
	for cand: Vector2 in candidates:
		if not _is_valid_walkable_foot(cand, ext):
			continue
		var clamped_cand := Vector2(
			clampf(cand.x, player.walking_bounds.position.x, player.walking_bounds.end.x),
			_clamp_foot_y_at_x(cand.y, cand.x)
		)
		var d2: float = foot.distance_squared_to(clamped_cand)
		if d2 + 0.001 < best_dist_sq:
			best_dist_sq = d2
			best_foot = clamped_cand
			found = true
	if not found:
		for dx: float in [0.0, -24.0, 24.0, -48.0, 48.0, -72.0, 72.0, -104.0, 104.0, -144.0, 144.0, -192.0, 192.0]:
			for dy: float in [0.0, 12.0, -12.0, 24.0, -24.0, 36.0, -36.0]:
				var probe := Vector2(foot.x + dx, _clamp_foot_y_at_x(foot.y + dy, foot.x + dx))
				if _is_valid_walkable_foot(probe, ext):
					var d2: float = foot.distance_squared_to(probe)
					if d2 < best_dist_sq:
						best_dist_sq = d2
						best_foot = probe
						found = true
	return clamp_character_to_ground(Vector2(best_foot.x, best_foot.y - PlayerZhiyong.FOOT_OFFSET_Y))


func apply_spawn_point(spawn_point: String = "default") -> void:
	_sync_walkable_bounds()
	var key: String = spawn_point
	if key == "default":
		if scene_id == "S2":
			key = "S2"
		elif scene_id in ["S3", "S7", "S8", "S9"]:
			key = scene_id
	var point: Vector2 = _resolve_spawn_position(key)
	var grounding: Dictionary = _grounding_rules()
	if not grounding.is_empty():
		point.y = float(grounding.get("spawn_anchor_y", point.y))
		var override_point: Array = grounding.get("spawn_overrides", {}).get(key, [])
		if override_point.size() == 2:
			point = Vector2(float(override_point[0]), float(override_point[1]))
	if TimeSystem.is_night_slot():
		var night_rules: Dictionary = _night_grounding_rules()
		var night_spawns: Variant = night_rules.get("night_spawn_overrides", {})
		if night_spawns is Dictionary and (night_spawns as Dictionary).has(key):
			var n_pt: Variant = (night_spawns as Dictionary)[key]
			if n_pt is Array and (n_pt as Array).size() == 2:
				point = Vector2(float((n_pt as Array)[0]), float((n_pt as Array)[1]))
		elif night_rules.has("night_y_offset"):
			point.y += float(night_rules["night_y_offset"])
	player.position = resolve_walkable_position(point, player.get_foot_half_extents())
	_ensure_player_clear_of_npcs()
	_apply_stair_perspective_scale()
	player.z_index = roundi(player.get_foot_y())
	camera.position = Vector2(clampf(player.position.x, 1152.0, 1872.0), 648.0)
	camera.reset_smoothing()
	_update_seal_label_proximity(true)
	for hotspot: Node in $Hotspots.get_children():
		if hotspot.has_method("refresh_proximity_prompt"):
			hotspot.call("refresh_proximity_prompt", true)
	for anchor: Node in $NpcAnchors.get_children():
		if anchor.has_method("refresh_proximity_prompt"):
			anchor.call("refresh_proximity_prompt", true)


func _resolve_spawn_position(spawn_key: String) -> Vector2:
	match world_kind:
		"StreetResidentialA":
			match spawn_key:
				"S3":
					return Vector2(2160.0, 1280.0)
				"from_zhiyong":
					return Vector2(950.0, 1120.0)
				"from_stairwell_a":
					return Vector2(1740.0, 1120.0)
				"from_tram":
					return Vector2(2760.0, 1120.0)
				"S7":
					return Vector2(2460.0, 702.0)
				_:
					return Vector2(220.0, 1120.0)
		"TramCrossing":
			match spawn_key:
				"from_shop":
					return Vector2(2400.0, 1120.0)
				"from_building_b", "S9":
					return Vector2(2700.0, 1120.0)
				_:
					return Vector2(280.0, 1120.0)
		"StreetResidentialB":
			match spawn_key:
				"from_stairwell_b":
					return Vector2(1090.0, 1120.0)
				_:
					return Vector2(220.0, 1120.0)
		"ZhiyongHome":
			if spawn_key == "S2":
				return Vector2(1520.0, 1100.0)
			return Vector2(480.0, 1096.0)
		"StairwellA":
			if spawn_key == "from_gulin":
				return Vector2(1800.0, 1090.0)
			return Vector2(360.0, 1090.0)
		"StairwellB":
			match spawn_key:
				"from_xuya":
					return Vector2(1010.0, 1090.0)
				"from_zhang":
					return Vector2(1800.0, 1090.0)
				_:
					return Vector2(360.0, 1090.0)
		"GulinHome":
			return Vector2(500.0, 1090.0)
		"XuyaHome":
			return Vector2(495.0, 1090.0)
		"ZhangRepairShop":
			return Vector2(440.0, 1094.0)
		"SecondhandShop":
			if spawn_key in ["from_tram", "from_street_a"]:
				return Vector2(380.0, 1256.0)
			return Vector2(640.0, 1256.0)
	return Vector2(440.0, 1120.0)


func _update_seal_label_proximity(immediate: bool = false) -> void:
	var should_show: bool = $SealOverlay.visible and not UIManager.has_modal() and player.position.distance_to(TRAM_SEAL_POS) < SEAL_PROXIMITY_RADIUS
	if should_show == _seal_shown and not immediate:
		return
	_seal_shown = should_show
	if _seal_tween != null:
		_seal_tween.kill()
	if immediate:
		seal_label.modulate.a = 1.0 if should_show else 0.0
		seal_label.visible = should_show
		return
	if should_show:
		seal_label.visible = true
		_seal_tween = create_tween().bind_node(self)
		_seal_tween.tween_property(seal_label, "modulate:a", 1.0, 0.16)
	else:
		_seal_tween = create_tween().bind_node(self)
		_seal_tween.tween_property(seal_label, "modulate:a", 0.0, 0.12)
		_seal_tween.tween_callback(seal_label.hide)


func _on_time_changed(_day: int, _slot: int, night: bool) -> void:
	var was_first: bool = _first_time_apply
	var prev_bounds_y: float = player.walking_bounds.position.y if player != null else 0.0
	$BackgroundDay.modulate = Color.WHITE
	$BackgroundNight.modulate = Color.WHITE
	$BackgroundDay.visible = not night
	$BackgroundNight.visible = night
	$RainOverlay.visible = TimeSystem.is_rain_day()
	_sync_walkable_bounds()
	_rebuild_scene_obstacles(night)
	if visual_rig != null:
		visual_rig.on_time_changed(_day, _slot, night, _first_time_apply)
	_first_time_apply = false
	$SealOverlay.visible = world_kind == "TramCrossing"
	seal_label.text = "警戒线 · 案发现场" if TimeSystem.current_day == 10 else "施工 / 安全封条 · 暂不通行"
	if not was_first and player != null and not player.is_carrying_opening_cup:
		var bounds_dy: float = player.walking_bounds.position.y - prev_bounds_y
		if not is_zero_approx(bounds_dy):
			player.position.y += bounds_dy
		player.position = resolve_walkable_position(player.position, player.get_foot_half_extents())
		player.z_index = roundi(player.get_foot_y())
	_update_seal_label_proximity(true)
	refresh_interactions()


func _on_event_completed(_event_id: String) -> void:
	refresh_interactions()


func refresh_interactions() -> void:
	for node: Node in $Hotspots.get_children():
		$Hotspots.remove_child(node)
		node.queue_free()
	for node: Node in $NpcAnchors.get_children():
		$NpcAnchors.remove_child(node)
		node.queue_free()
	match world_kind:
		"StreetResidentialA":
			_hotspot("小卖部 / 家", Vector2(950, 940), {"kind": "scene", "scene_id": "S1", "spawn_point": "default"})
			_hotspot("A栋单元门 · 进入楼道", Vector2(1740, 940), {"kind": "scene", "scene_id": "S10", "spawn_point": "default"})
			_hotspot("公告栏 · 本时段事项", Vector2(1292, 920), {"kind": "location", "scene_id": "S0"})
			_hotspot("花坛 · 放大检查", Vector2(2160, 1040), {"kind": "flowerbed"})
			_hotspot("商业街 / 医院", Vector2(2460, 655), {"kind": "location", "scene_id": "S7"})
			_hotspot("轻轨方向 →", Vector2(2860, 1040), {"kind": "scene", "scene_id": "S9", "spawn_point": "from_building_a"})
		"StreetResidentialB":
			_hotspot("← 轻轨", Vector2(200, 1040), {"kind": "scene", "scene_id": "S9", "spawn_point": "from_building_b"})
			_hotspot("B栋单元门 · 进入楼道", Vector2(1090, 920), {"kind": "scene", "scene_id": "S11", "spawn_point": "default"})
		"ZhiyongHome":
			_hotspot("← 离开家（居民楼 A）", Vector2(470, 940), {"kind": "scene", "scene_id": "S0", "spawn_point": "from_zhiyong"})
			_hotspot("小卖部柜台 / 看店", Vector2(840, 880), {"kind": "location", "scene_id": "S1"})
			_hotspot("监控回放", Vector2(1240, 740), {"kind": "monitor"})
			_hotspot("饭桌", Vector2(1870, 920), {"kind": "meal"})
			_hotspot("睡觉至次日", Vector2(2580, 920), {"kind": "sleep"})
		"TramCrossing":
			_hotspot("← 居民楼 A", Vector2(220, 1040), {"kind": "scene", "scene_id": "S0", "spawn_point": "from_tram"})
			_hotspot("日升二手商店 · 进入铺前", Vector2(2400, 940), {"kind": "scene", "scene_id": "S8", "spawn_point": "from_tram"})
			_hotspot("电车道口", Vector2(1690, 1030), {"kind": "tram"})
			_hotspot("居民楼 B →", Vector2(2800, 1020), {"kind": "scene", "scene_id": "S6", "spawn_point": "default"})
		"StairwellA":
			_hotspot("← 返回居民楼 A", Vector2(290, 940), {"kind": "scene", "scene_id": "S0", "spawn_point": "from_stairwell_a"})
			_hotspot("楼梯 · 选择楼层住户", Vector2(1800, 900), {"kind": "stairwell_menu", "building": "A"})
		"StairwellB":
			_hotspot("← 返回居民楼 B", Vector2(290, 940), {"kind": "scene", "scene_id": "S6", "spawn_point": "from_stairwell_b"})
			_hotspot("1楼防盗门 · 小雅家", Vector2(1010, 880), {"kind": "enter_household", "npc_id": "xuya", "scene_id": "S4", "spawn_point": "default"})
			_hotspot("楼梯 · 选择楼层住户", Vector2(1800, 900), {"kind": "stairwell_menu", "building": "B"})
		"GulinHome":
			_hotspot("← 返回 A栋楼道", Vector2(500, 920), {"kind": "scene", "scene_id": "S10", "spawn_point": "from_gulin"})
			_hotspot("餐桌 / 客厅", Vector2(745, 920), {"kind": "household_room", "npc_id": "gulin"})
			_hotspot("书房 / 练琴角", Vector2(2000, 900), {"kind": "location", "scene_id": "S5"})
		"XuyaHome":
			_hotspot("← 返回 B栋楼道", Vector2(495, 920), {"kind": "scene", "scene_id": "S11", "spawn_point": "from_xuya"})
			_hotspot("客厅茶几", Vector2(1515, 920), {"kind": "household_room", "npc_id": "xuya"})
			_hotspot("卧室窗台", Vector2(2670, 880), {"kind": "location", "scene_id": "S4"})
		"ZhangRepairShop":
			_hotspot("← 返回 B栋楼道", Vector2(380, 940), {"kind": "scene", "scene_id": "S11", "spawn_point": "from_zhang"})
			_hotspot("家电维修台", Vector2(1330, 880), {"kind": "location", "scene_id": "S12"})
			_hotspot("旧电器工作桌", Vector2(2030, 900), {"kind": "household_room", "npc_id": "zhang_shifu"})
		"SecondhandShop":
			var shop: Dictionary = GameConfig.get_section("secondhand_shop")
			var points: Dictionary = shop.get("hotspots", {})
			var entries: Array = [
				["exit_to_tram", "← 返回轻轨道口", {"kind": "scene", "scene_id": "S9", "spawn_point": "from_shop"}],
				["appliances_rack", "旧家电博古架 · 查看", {"kind": "shop_inspect", "target": "appliances"}],
				["counter_shop", String(shop.get("shopkeeper_name", "日升老板")) + " · 选购磁带机", {"kind": "shop"}],
				["gramophone", "古董留声机 · 试听查看", {"kind": "shop_inspect", "target": "gramophone"}],
			]
			for entry: Array in entries:
				var point: Array = points.get(String(entry[0]), [640, 940])
				_hotspot(String(entry[1]), Vector2(float(point[0]), float(point[1])), entry[2])
	# 同一物理街景承载多个策划场景，任务与事件从表中读取。
	var actions: Array[Dictionary] = []
	var seen_npcs: Dictionary = {}
	for task_id: String in TaskManager.accepted_task_ids:
		var task: Dictionary = TaskManager.tasks_c_by_id[task_id]
		if _matches_world(String(task["scene_id"])) and TaskManager.can_complete_task(task_id):
			actions.append({"kind": "task", "id": task_id, "npc_id": task["npc_id"], "title": task["title"]})
	for event: Dictionary in TaskManager.get_available_events():
		if _matches_world(String(event["scene_id"])):
			actions.append({"kind": "event", "id": event["id"], "npc_id": event["speaker_id"], "title": event["title"]})
	for action: Dictionary in actions:
		seen_npcs[String(action["npc_id"])] = true
	var scene_rules: Dictionary = GameConfig.config_data.get("scene_npcs", {})
	for resident: Dictionary in scene_rules.get("ambient_residents", {}).get(world_kind, []):
		var resident_id: String = String(resident.get("npc_id", ""))
		if seen_npcs.has(resident_id) or not NpcManager.npcs_by_id.has(resident_id) or not _resident_is_available(resident):
			continue
		actions.append({"kind": resident.get("action_kind", "visit"), "npc_id": resident_id, "title": NpcManager.npcs_by_id[resident_id].get("name", "")})
		seen_npcs[resident_id] = true
	var occupied: Array = []
	var fallback_index: int = 0
	var named_positions: Dictionary = scene_rules.get("positions", {}).get(world_kind, {})
	var named_facings: Dictionary = scene_rules.get("facings", {}).get(world_kind, {})
	var placed_npcs: Dictionary = {}
	for action: Dictionary in actions:
		# 同一人可能绑定多个零工或事件；按任务优先只生成一名实体。
		if placed_npcs.has(String(action["npc_id"])):
			continue
		placed_npcs[String(action["npc_id"])] = true
		var anchor: NpcAnchor = NPC_SCENE.instantiate() as NpcAnchor
		anchor.npc_id = String(action["npc_id"])
		anchor.title = String(action["title"])
		anchor.payload = action
		anchor.position = _resolve_npc_position(anchor.npc_id, fallback_index, occupied)
		if not named_positions.has(anchor.npc_id):
			fallback_index += 1
		occupied.append({"pos": anchor.position, "half_width": _get_npc_spacing_half_width(anchor.npc_id)})
		anchor.z_as_relative = false
		anchor.default_facing = String(named_facings.get(anchor.npc_id, "right" if anchor.position.x < player.walking_bounds.get_center().x else "left"))
		anchor.interacted.connect(_forward_interaction)
		$NpcAnchors.add_child(anchor)
		anchor.z_index = roundi(anchor.get_foot_y())
	_ensure_player_clear_of_npcs()
	if visual_rig != null:
		visual_rig.sync_all_actors()
		visual_rig.refresh_narrative()


func _resident_is_available(resident: Dictionary) -> bool:
	if bool(resident.get("requires_play_slot", false)) and not TimeSystem.is_play_slot():
		return false
	if resident.has("day_min") and TimeSystem.current_day < int(resident["day_min"]):
		return false
	if resident.has("day_max") and TimeSystem.current_day > int(resident["day_max"]):
		return false
	if resident.has("slots"):
		var matches_slot: bool = false
		for slot: Variant in resident["slots"]:
			if int(slot) == TimeSystem.current_slot:
				matches_slot = true
		if not matches_slot:
			return false
	var demo_access: bool = GameConfig.is_demo_mode() and bool(GameConfig.get_demo_config().get("bypass_hospital_and_home_gates", true))
	if bool(resident.get("hide_when_hospitalized", false)) and not demo_access:
		var hospitalization: Dictionary = GameConfig.config_data.get("scene_npcs", {}).get("hospitalization", {})
		if TimeSystem.current_day >= int(hospitalization.get("day_min", 3)) and not bool(LoopSaveManager.get_flag(String(hospitalization.get("discharged_flag", "zhang_discharged")), false)):
			return false
	return true


func _get_npc_spacing_half_width(npc_id: String) -> float:
	var placement: Dictionary = GameConfig.config_data.get("scene_npcs", {}).get("placement", {})
	var base_half: float = float(placement.get("minimum_spacing_px", 150.0)) * 0.5
	var npc: Dictionary = NpcManager.npcs_by_id.get(npc_id, {})
	if bool(npc.get("is_group_alias", false)):
		return float(placement.get("group_half_width_px", 140.0))
	return base_half


func _get_npc_foot_half_extents(npc_id: String) -> Vector2:
	var npc: Dictionary = NpcManager.npcs_by_id.get(npc_id, {})
	var is_group: bool = bool(npc.get("is_group_alias", false))
	var width: float = NpcAnchor.GROUP_FOOT_WIDTH if is_group else NpcAnchor.SINGLE_FOOT_WIDTH
	var thickness: float = NpcAnchor.GROUP_FOOT_THICKNESS if is_group else NpcAnchor.SINGLE_FOOT_THICKNESS
	return Vector2(width * 0.5, thickness * 0.5)


func _get_active_cutaway_pillar_x_ranges() -> Array[Vector2]:
	var result: Array[Vector2] = []
	var rules: Dictionary = GameConfig.get_section("cutaway_occlusion")
	if not bool(rules.get("enabled", false)):
		return result
	var night: bool = TimeSystem.is_night_slot()
	var period_key: String = "night" if night else "day"
	var min_walk_foot_y: float = player.walking_bounds.position.y + PlayerZhiyong.FOOT_OFFSET_Y
	for entry: Variant in rules.get("scenes", {}).get(world_kind, []):
		var arr: Variant = []
		if entry is Array:
			arr = entry
		elif entry is Dictionary:
			var d: Dictionary = entry as Dictionary
			arr = d.get(period_key) if d.has(period_key) else d.get("rect", [])
		if not arr is Array or (arr as Array).size() != 4:
			continue
		var a: Array = arr as Array
		var rect := Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
		if not rect.has_area():
			continue
		# Vertical interior/edge cutaway walls overlapping standing torso range occlude NPCs.
		if (rect.size.y >= 400.0 and rect.size.x < 900.0) or (rect.size.x < 600.0 and rect.position.y < min_walk_foot_y - 80.0 and rect.end.y > min_walk_foot_y - 240.0):
			result.append(Vector2(rect.position.x, rect.end.x))
	return result


func _is_npc_in_cutaway_pillar(x: float, half_w: float) -> bool:
	for span: Vector2 in _get_active_cutaway_pillar_x_ranges():
		if x + half_w > span.x - 1.0 and x - half_w < span.y + 1.0:
			return true
	return false


func _is_npc_candidate_clear(candidate: Vector2, my_half_w: float, my_foot_half: Vector2, spacing: float, depth_spacing: float, occupied: Array) -> bool:
	var cand_foot := Vector2(candidate.x, candidate.y + NpcAnchor.GROUND_OFFSET_Y)
	if is_foot_blocked(cand_foot, my_foot_half):
		return false
	var cand_box := Rect2(cand_foot - my_foot_half, my_foot_half * 2.0)
	for obs: Rect2 in get_active_obstacle_rects():
		if cand_box.intersects(obs):
			return false
	if _is_npc_in_cutaway_pillar(candidate.x, my_foot_half.x):
		return false
	for entry: Variant in occupied:
		var previous: Vector2 = Vector2.ZERO
		var prev_half_w: float = spacing * 0.5
		if entry is Dictionary:
			previous = entry.get("pos", Vector2.ZERO)
			prev_half_w = float(entry.get("half_width", spacing * 0.5))
		elif entry is Vector2:
			previous = entry
		if absf(candidate.x - previous.x) < (my_half_w + prev_half_w) and absf(candidate.y - previous.y) < depth_spacing:
			return false
	return true


func _resolve_npc_position(npc_id: String, fallback_index: int, occupied: Array) -> Vector2:
	var scene_rules: Dictionary = GameConfig.config_data.get("scene_npcs", {})
	var named: Dictionary = scene_rules.get("positions", {}).get(world_kind, {})
	var slots: Array = scene_rules.get("fallback_slots", {}).get(world_kind, [])
	var coordinates: Array = named.get(npc_id, slots[fallback_index % slots.size()] if not slots.is_empty() else [])
	var point: Vector2 = Vector2(float(coordinates[0]), float(coordinates[1])) if coordinates.size() >= 2 else player.walking_bounds.get_center()
	if TimeSystem.is_night_slot() and coordinates.size() >= 2:
		var night_rules: Dictionary = _night_grounding_rules()
		if night_rules.has("night_y_offset"):
			point.y += float(night_rules["night_y_offset"])
	var placement: Dictionary = scene_rules.get("placement", {})
	var spacing: float = float(placement.get("minimum_spacing_px", 150.0))
	var depth_spacing: float = float(placement.get("depth_spacing_px", 64.0))
	var stagger: float = float(placement.get("stagger_y_px", 14.0))
	var my_half_w: float = _get_npc_spacing_half_width(npc_id)
	var my_foot_half: Vector2 = _get_npc_foot_half_extents(npc_id)
	var margin: float = maxf(float(placement.get("safe_margin_px", 100.0)), my_half_w)
	var safe_min: Vector2 = player.walking_bounds.position + Vector2(margin, 0.0)
	var safe_max: Vector2 = Vector2(player.walking_bounds.end.x - margin, maxf(safe_min.y, _get_max_character_y() - 2.0))
	var step_x: float = maxf(spacing, my_half_w * 2.0)
	var max_steps: int = maxi(occupied.size() + 3, int(ceilf((safe_max.x - safe_min.x) / maxf(1.0, step_x))) + 2)
	# 原定点优先，冲突时左右微错开；密集情况下使用行走带的另一深度层。
	for row: int in [0, 1, -1, 2, -2]:
		for index: int in range(max_steps * 2 + 1):
			var direction: float = 1.0 if index % 2 == 1 else -1.0
			var step: float = ceilf(float(index) / 2.0)
			var offset_y: float = depth_spacing * row + (stagger * direction if index > 0 and row == 0 else 0.0)
			var candidate: Vector2 = (point + Vector2(step_x * step * direction, offset_y)).clamp(safe_min, safe_max)
			candidate = clamp_character_to_ground(candidate)
			if _is_npc_candidate_clear(candidate, my_half_w, my_foot_half, spacing, depth_spacing, occupied):
				return candidate
			var nudged: Vector2 = resolve_walkable_position(candidate, my_foot_half)
			nudged.x = clampf(nudged.x, safe_min.x, safe_max.x)
			nudged = clamp_character_to_ground(nudged)
			if _is_npc_candidate_clear(nudged, my_half_w, my_foot_half, spacing, depth_spacing, occupied):
				return nudged
	# 细粒度全幅扫描：避开狭窄剖面柱或家居障碍之间的非整步空隙。
	var best_sweep: Vector2 = Vector2.ZERO
	var best_sweep_dist_sq: float = INF
	var found_sweep: bool = false
	var sample_ys: Array[float] = [point.y, safe_max.y, (safe_min.y + safe_max.y) * 0.5, safe_min.y]
	var sweep_x: float = safe_min.x
	while sweep_x <= safe_max.x + 0.1:
		var cx: float = minf(sweep_x, safe_max.x)
		sweep_x += 16.0
		for sy: float in sample_ys:
			var raw_cand: Vector2 = clamp_character_to_ground(Vector2(cx, sy).clamp(safe_min, safe_max))
			for probe_pos: Vector2 in [raw_cand, resolve_walkable_position(raw_cand, my_foot_half)]:
				var bounded_probe: Vector2 = clamp_character_to_ground(Vector2(clampf(probe_pos.x, safe_min.x, safe_max.x), probe_pos.y))
				if _is_npc_candidate_clear(bounded_probe, my_half_w, my_foot_half, spacing, depth_spacing, occupied):
					var d2: float = point.distance_squared_to(bounded_probe)
					if d2 < best_sweep_dist_sq:
						best_sweep_dist_sq = d2
						best_sweep = bounded_probe
						found_sweep = true
	if found_sweep:
		return best_sweep
	push_warning("驻场槽位已满：" + world_kind + " / " + npc_id)
	var fallback_pos: Vector2 = resolve_walkable_position(point.clamp(safe_min, safe_max), my_foot_half)
	fallback_pos.x = clampf(fallback_pos.x, safe_min.x, safe_max.x)
	return clamp_character_to_ground(fallback_pos)


func _is_player_clear_of_all_npcs(candidate_pos: Vector2, p_half: Vector2, min_dx_override: float = 0.0, min_dy_override: float = 0.0) -> bool:
	var c_foot := Vector2(candidate_pos.x, candidate_pos.y + PlayerZhiyong.FOOT_OFFSET_Y)
	for node: Node in $NpcAnchors.get_children():
		var anchor := node as NpcAnchor
		if anchor == null or anchor.is_queued_for_deletion():
			continue
		var n_half: Vector2 = anchor.get_foot_half_extents()
		var n_foot := Vector2(anchor.position.x, anchor.position.y + NpcAnchor.GROUND_OFFSET_Y)
		var req_x: float = maxf(min_dx_override, p_half.x + n_half.x + 4.0)
		var req_y: float = maxf(min_dy_override, p_half.y + n_half.y + 2.0)
		if absf(c_foot.x - n_foot.x) < req_x and absf(c_foot.y - n_foot.y) < req_y:
			return false
	return true


func _ensure_player_clear_of_npcs() -> void:
	if player == null or player.is_carrying_opening_cup or not has_node("NpcAnchors"):
		return
	var p_half: Vector2 = player.get_foot_half_extents()
	player.position = resolve_walkable_position(player.position, p_half)
	var p_foot := Vector2(player.position.x, player.position.y + PlayerZhiyong.FOOT_OFFSET_Y)
	for node: Node in $NpcAnchors.get_children():
		var anchor := node as NpcAnchor
		if anchor == null or anchor.is_queued_for_deletion():
			continue
		var n_half: Vector2 = anchor.get_foot_half_extents()
		var n_foot := Vector2(anchor.position.x, anchor.position.y + NpcAnchor.GROUND_OFFSET_Y)
		var req_x: float = p_half.x + n_half.x + 4.0
		var req_y: float = p_half.y + n_half.y + 2.0
		var dx: float = p_foot.x - n_foot.x
		var dy: float = p_foot.y - n_foot.y
		if absf(dx) < req_x and absf(dy) < req_y:
			var push_dir_x: float = -1.0 if dx < 0.0 else 1.0
			var push_dir_y: float = -1.0 if dy < 0.0 else 1.0
			var push_x_wide: float = maxf(66.0, req_x)
			var push_y_wide: float = maxf(19.0, req_y)
			var raw_candidates: Array[Vector2] = [
				Vector2(n_foot.x + push_dir_x * push_x_wide, player.position.y),
				Vector2(n_foot.x - push_dir_x * push_x_wide, player.position.y),
				Vector2(player.position.x, anchor.position.y + push_dir_y * push_y_wide),
				Vector2(player.position.x, anchor.position.y - push_dir_y * push_y_wide),
				Vector2(n_foot.x + push_dir_x * req_x, player.position.y),
				Vector2(n_foot.x - push_dir_x * req_x, player.position.y),
				Vector2(player.position.x, anchor.position.y + push_dir_y * req_y),
				Vector2(player.position.x, anchor.position.y - push_dir_y * req_y),
				Vector2(n_foot.x + push_dir_x * (push_x_wide + 48.0), anchor.position.y + push_dir_y * push_y_wide),
				Vector2(n_foot.x - push_dir_x * (push_x_wide + 48.0), anchor.position.y + push_dir_y * push_y_wide),
			]
			var chosen: Vector2 = player.position
			var settled: bool = false
			for idx: int in range(raw_candidates.size()):
				var resolved: Vector2 = resolve_walkable_position(raw_candidates[idx], p_half)
				var r_foot := Vector2(resolved.x, resolved.y + PlayerZhiyong.FOOT_OFFSET_Y)
				if is_foot_blocked(r_foot, p_half):
					continue
				var want_wide: bool = idx < 4
				if _is_player_clear_of_all_npcs(resolved, p_half, 64.0 if want_wide and idx < 2 else 0.0, 18.0 if want_wide and idx >= 2 else 0.0):
					chosen = resolved
					settled = true
					break
			if not settled:
				for raw: Vector2 in raw_candidates:
					var resolved: Vector2 = resolve_walkable_position(raw, p_half)
					var r_foot := Vector2(resolved.x, resolved.y + PlayerZhiyong.FOOT_OFFSET_Y)
					if not is_foot_blocked(r_foot, p_half) and (absf(r_foot.x - n_foot.x) >= req_x or absf(r_foot.y - n_foot.y) >= req_y):
						chosen = resolved
						break
			player.position = chosen
			p_foot = Vector2(player.position.x, player.position.y + PlayerZhiyong.FOOT_OFFSET_Y)
	player.z_index = roundi(player.get_foot_y())


func _matches_world(logical_id: String) -> bool:
	return GameConfig.config_data.get("world_scenes", {}).get(logical_id, "") == world_kind


func _hotspot(title_text: String, point: Vector2, context: Dictionary) -> void:
	var hotspot: InteractHotspot = HOTSPOT_SCENE.instantiate() as InteractHotspot
	hotspot.title = title_text
	hotspot.position = point
	hotspot.payload = context
	if String(context.get("kind", "")) in ["scene", "enter_household", "stairwell_menu"]:
		hotspot.keyboard_priority = 10
		hotspot.keyboard_priority_radius = float(GameConfig.config_data.get("scene_npcs", {}).get("placement", {}).get("door_priority_radius_px", 120.0))
	hotspot.interacted.connect(_forward_interaction)
	$Hotspots.add_child(hotspot)


func _forward_interaction(context: Dictionary) -> void:
	player.play_depth_transition()
	interaction_requested.emit(context)


func set_flowerbed_closeup(active: bool) -> void:
	if active and not closeup_active and (camera_tween == null or not camera_tween.is_running()):
		_saved_smoothing = camera.position_smoothing_enabled
		camera.position_smoothing_enabled = false
	closeup_active = active
	if entry_push_tween != null:
		entry_push_tween.kill()
	if visual_rig != null:
		visual_rig.set_closeup(active)
	if camera_tween != null:
		camera_tween.kill()
	camera_tween = create_tween().set_parallel(true)
	var config: Dictionary = GameConfig.get_section("world_visual").get("flowerbed_closeup", {})
	var center: Array = config.get("center", [2130, 1020])
	var duration: float = float(config.get("sec", 0.45))
	camera_tween.tween_property(camera, "zoom", Vector2.ONE * float(config.get("zoom", 1.60)) if active else Vector2.ONE * 0.833333, duration)
	camera_tween.tween_property(camera, "position", Vector2(float(center[0]), float(center[1])) if active else Vector2(clampf(player.position.x, 1152, 1872), 648), duration)
	if not active:
		camera_tween.finished.connect(func() -> void:
			camera.position_smoothing_enabled = _saved_smoothing
			camera.reset_smoothing()
		)


func play_entry_push() -> void:
	if closeup_active:
		return
	if entry_push_tween != null:
		entry_push_tween.kill()
	var settings: Dictionary = GameConfig.get_section("world_visual").get("transition", {})
	camera.zoom = Vector2.ONE * 0.833333 * float(settings.get("entry_push_zoom_mul", 1.03))
	entry_push_tween = create_tween().bind_node(self).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	entry_push_tween.tween_property(camera, "zoom", Vector2.ONE * 0.833333, float(settings.get("entry_push_sec", 0.5)))


func move_player_to_x(target_x: float) -> void:
	if player == null:
		return
	_sync_walkable_bounds()
	player.cancel_auto_interaction()
	var bounds: Rect2 = player.walking_bounds
	var clamped_x: float = clampf(target_x, bounds.position.x, bounds.end.x)
	var candidate := Vector2(clamped_x, bounds.get_center().y)
	player.position = resolve_walkable_position(candidate, player.get_foot_half_extents())
	_ensure_player_clear_of_npcs()
	player.z_index = roundi(player.get_foot_y())
	camera.position = Vector2(clampf(player.position.x, 1152.0, 1872.0), 648.0)
	camera.reset_smoothing()
	_update_seal_label_proximity(true)
	for hotspot: Node in $Hotspots.get_children():
		if hotspot.has_method("refresh_proximity_prompt"):
			hotspot.call("refresh_proximity_prompt", true)
	for anchor: Node in $NpcAnchors.get_children():
		if anchor.has_method("refresh_proximity_prompt"):
			anchor.call("refresh_proximity_prompt", true)
	if visual_rig != null:
		visual_rig.update_frame(camera)
	_arbitrate_focus()

func _process(_delta: float) -> void:
	_arbitrate_focus()


func _arbitrate_focus() -> void:
	var candidates: Array[InteractHotspot] = []
	var distances := {}
	var blocked := UIManager.has_modal()
	for container: Node in [$Hotspots, $NpcAnchors]:
		for node: Node in container.get_children():
			var target := node as InteractHotspot
			if target == null or target.is_queued_for_deletion():
				continue
			var distance := player.get_interaction_distance_to(target)
			if not blocked and distance < target.INTERACTION_RADIUS:
				# Doorways span the walking lane. Inside the threshold measure to the doorway axis.
				distances[target] = absf(player.global_position.x - target.global_position.x) if target._keyboard_priority_for(player) > 0 else distance
				candidates.append(target)
			else:
				if target.is_primary_focus:
					target.set_prompt_focus(false, [])
	candidates.sort_custom(func(a: InteractHotspot, b: InteractHotspot) -> bool:
		return distances[a] < distances[b] if distances[a] != distances[b] else a.get_instance_id() < b.get_instance_id())
	var occupied: Array = []
	for target: InteractHotspot in candidates:
		target.set_prompt_focus(target == candidates[0], occupied)
	if visual_rig != null:
		visual_rig.set_focused_hotspot_title(candidates[0].title if not candidates.is_empty() else "")
