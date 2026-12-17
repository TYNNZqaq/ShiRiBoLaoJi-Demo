class_name PlayerZhiyong
extends CharacterBody2D

signal footstep(foot_global: Vector2)
signal auto_approach_started(target_global: Vector2)

const SPEED: float = 540.0
const FOOT_OFFSET_Y: float = -24.0
const FOOT_HALF_WIDTH: float = 28.0
const FOOT_HALF_HEIGHT: float = 7.0
const NPC_ARRIVAL_RADIUS: float = 20.0
const AUTO_STALL_TIMEOUT: float = 0.65
const ANIM_FOOT_OFFSETS: Dictionary = {
	"idle": 0.0,
	"run_side": -21.0,
	"run_back": 8.0,
	"run_front": 0.0,
	"idle_cup": 0.0,
	"walk_side_cup": 0.0,
	"bed_wakeup": 0.0,
}

var walking_bounds: Rect2 = Rect2(100, 1040, 2824, 180)
var depth_timer: float = 0.0
var auto_target_node: Node2D = null
var auto_interact_radius: float = 240.0
var auto_interact_callback: Callable = Callable()
var _auto_stall_timer: float = 0.0
var _last_auto_pos: Vector2 = Vector2.ZERO
var _best_auto_goal_dist: float = INF
var _auto_detour_sign: float = 1.0
var is_carrying_opening_cup: bool = false
var uses_formal_hold_cup_sheet: bool = false
var uses_formal_bed_wakeup_sheet: bool = false
var _opening_walking: bool = false
var _opening_bed_waking: bool = false
var _opening_bed_progress: float = 0.0
var _opening_anim_time: float = 0.0
var _carried_cup_prop: Sprite2D = null

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("player")
	var frames: SpriteFrames = SpriteFrames.new()
	frames.remove_animation("default")
	_add_animation(frames, "idle", "res://assets/characters/player/zhiyong_side_run.png", 0, 6, 8.0)
	_add_animation(frames, "run_side", "res://assets/characters/player/zhiyong_side_run.png", 1, 8, 12.0)
	_add_animation(frames, "run_back", "res://assets/characters/player/zhiyong_run_back.png", 0, 8, 12.0)
	if ResourceLoader.exists("res://assets/characters/player/zhiyong_run_front.png"):
		_add_animation(frames, "run_front", "res://assets/characters/player/zhiyong_run_front.png", 0, 8, 12.0)
	if ResourceLoader.exists("res://assets/visual_polish/sprites/zhiyong_hold_cup_walk_clean.png"):
		_add_animation(frames, "idle_cup", "res://assets/visual_polish/sprites/zhiyong_hold_cup_walk_clean.png", 0, 6, 8.0)
		_add_animation(frames, "walk_side_cup", "res://assets/visual_polish/sprites/zhiyong_hold_cup_walk_clean.png", 1, 8, 10.0)
		uses_formal_hold_cup_sheet = true
	if ResourceLoader.exists("res://assets/characters/player/zhiyong_bed_wakeup.png"):
		_add_animation(frames, "bed_wakeup", "res://assets/characters/player/zhiyong_bed_wakeup.png", 0, 6, 6.0)
		frames.set_animation_loop("bed_wakeup", false)
		uses_formal_bed_wakeup_sheet = true
	sprite.sprite_frames = frames
	sprite.animation_changed.connect(_sync_sprite_foot_offset)
	sprite.play("idle")
	_sync_sprite_foot_offset()
	sprite.frame_changed.connect(_on_frame_changed)
	var collision_node: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collision_node != null and collision_node.shape is CapsuleShape2D:
		var body_shape: CapsuleShape2D = (collision_node.shape as CapsuleShape2D).duplicate() as CapsuleShape2D
		body_shape.radius = FOOT_HALF_HEIGHT
		body_shape.height = FOOT_HALF_WIDTH * 2.0
		collision_node.shape = body_shape
		collision_node.position = Vector2(0.0, FOOT_OFFSET_Y)
	apply_env_tint()
	UIManager.modal_state_changed.connect(_on_modal_state_changed)
	var contact: Node2D = preload("res://scripts/entities/GroundContactShadow.gd").new()
	contact.position = Vector2(0, FOOT_OFFSET_Y)
	contact.set("shadow_width", 76.0)
	add_child(contact)


func _add_animation(frames: SpriteFrames, animation: String, path: String, row: int, count: int, fps: float) -> void:
	frames.add_animation(animation)
	frames.set_animation_speed(animation, fps)
	frames.set_animation_loop(animation, true)
	var sheet: Texture2D = load(path) as Texture2D
	for column: int in range(count):
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(column * 320, row * 448, 320, 448)
		frames.add_frame(animation, atlas)


func get_foot_y() -> float:
	var base_y: float = global_position.y if is_inside_tree() else position.y
	return base_y + FOOT_OFFSET_Y


func get_foot_half_extents() -> Vector2:
	return Vector2(FOOT_HALF_WIDTH, FOOT_HALF_HEIGHT)


func _physics_process(delta: float) -> void:
	depth_timer = maxf(0.0, depth_timer - delta)
	if UIManager.has_modal() or get_tree().get_nodes_in_group("modal_overlay").any(func(node: Node) -> bool: return node is Control and node.visible):
		cancel_auto_interaction()
		velocity = Vector2.ZERO
		if is_carrying_opening_cup:
			_opening_anim_time += delta
			_apply_opening_carry_visuals(_opening_anim_time)
		else:
			sprite.play("idle")
		_sync_sprite_foot_offset()
		return
	var world: Node = get_parent()
	_recover_walkable_position(world)
	if _has_directional_input():
		cancel_auto_interaction()
	elif auto_target_node != null and not _auto_target_available():
		cancel_auto_interaction()
	if _try_finish_auto_interaction():
		return
	var direction: Vector2 = Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		direction.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		direction.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		direction.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		direction.y += 1.0
	var auto_goal_delta: Vector2 = Vector2.ZERO
	if _auto_target_available():
		auto_goal_delta = get_approach_position(auto_target_node) - global_position
		direction = _compute_auto_steer_direction(auto_goal_delta, world)
	var pre_pos: Vector2 = position
	var raw_vel: Vector2 = direction.normalized() * Vector2(SPEED, SPEED * 0.4) if direction.length_squared() > 0.0 else Vector2.ZERO
	if _auto_target_available() and delta > 0.0 and raw_vel.length_squared() > 0.0:
		var max_step_vel: float = auto_goal_delta.length() / delta
		if raw_vel.length() > max_step_vel and auto_goal_delta.length() < 18.0:
			raw_vel = auto_goal_delta / delta
	if raw_vel.length_squared() > 0.0 and delta > 0.0:
		var bounded_next: Vector2 = _clamp_ground_point(position + raw_vel * delta, world)
		velocity = (bounded_next - position) / delta
	else:
		velocity = Vector2.ZERO
	move_and_slide()
	if raw_vel.length_squared() > 0.0 and delta > 0.0:
		_apply_corner_slide_assist(direction, raw_vel, pre_pos, world, delta)
	_enforce_post_move_bounds(pre_pos, world)
	if direction.x != 0.0:
		sprite.flip_h = direction.x < 0.0
	if direction.y > 0.35 and absf(direction.x) < 0.5 and sprite.sprite_frames.has_animation("run_front"):
		sprite.play("run_front")
	else:
		sprite.play("run_back" if direction.y < 0.0 or depth_timer > 0.0 else ("run_side" if direction.length_squared() > 0.0 else "idle"))
	_sync_sprite_foot_offset()
	if _try_finish_auto_interaction():
		return
	if _auto_target_available():
		var cur_goal_dist: float = global_position.distance_to(get_approach_position(auto_target_node))
		if cur_goal_dist < _best_auto_goal_dist - 3.0:
			_best_auto_goal_dist = cur_goal_dist
			_auto_stall_timer = 0.0
			_last_auto_pos = global_position
		elif global_position.distance_to(_last_auto_pos) < 3.0:
			_auto_stall_timer += delta
		else:
			_auto_stall_timer += delta * 0.5
			_last_auto_pos = global_position
		if _auto_stall_timer >= AUTO_STALL_TIMEOUT:
			var is_world_hotspot: bool = auto_target_node is InteractHotspot or auto_target_node.has_method("get_standoff_position")
			var allowed_stall_dist: float = InteractHotspot.INTERACTION_RADIUS if (is_world_hotspot and auto_interact_radius >= 180.0) else maxf(auto_interact_radius, 24.0)
			if get_interaction_distance_to(auto_target_node) < allowed_stall_dist:
				_complete_auto_interaction(auto_target_node, auto_interact_callback)
				return
			cancel_auto_interaction()


func _sync_sprite_foot_offset() -> void:
	if sprite == null:
		return
	var target_offset_y: float = float(ANIM_FOOT_OFFSETS.get(String(sprite.animation), 0.0))
	if not is_equal_approx(sprite.offset.y, target_offset_y):
		sprite.offset.y = target_offset_y
	var reflection: Node2D = get_node_or_null("WetReflection") as Node2D
	if reflection != null:
		reflection.set("offset", sprite.offset)


func _clamp_ground_point(local_pt: Vector2, world: Node) -> Vector2:
	var bounded: Vector2 = local_pt.clamp(walking_bounds.position, walking_bounds.end)
	if world != null and world.has_method("clamp_character_to_ground"):
		return world.call("clamp_character_to_ground", bounded)
	return bounded


func _resolve_walkable_point(local_pt: Vector2, world: Node) -> Vector2:
	if world != null and world.has_method("resolve_walkable_position"):
		return world.call("resolve_walkable_position", local_pt, get_foot_half_extents())
	return _clamp_ground_point(local_pt, world)


func _local_to_global(local_pt: Vector2, world: Node) -> Vector2:
	var world_2d: Node2D = world as Node2D
	return world_2d.to_global(local_pt) if world_2d != null else local_pt


func _recover_walkable_position(world: Node) -> void:
	var safe_start: Vector2 = _resolve_walkable_point(position, world)
	if position.distance_squared_to(safe_start) <= 0.01:
		return
	if not test_move(Transform2D(0.0, _local_to_global(safe_start, world)), Vector2.ZERO):
		position = safe_start
		return
	for offset: Vector2 in [
		Vector2(-12.0, 0.0), Vector2(12.0, 0.0), Vector2(0.0, 10.0), Vector2(0.0, -10.0),
		Vector2(-28.0, 0.0), Vector2(28.0, 0.0), Vector2(0.0, 20.0),
		Vector2(-56.0, 0.0), Vector2(56.0, 0.0), Vector2(-84.0, 0.0), Vector2(84.0, 0.0),
	]:
		var candidate: Vector2 = _resolve_walkable_point(safe_start + offset, world)
		if not test_move(Transform2D(0.0, _local_to_global(candidate, world)), Vector2.ZERO):
			position = candidate
			return


func _enforce_post_move_bounds(pre_pos: Vector2, world: Node) -> void:
	var post_safe: Vector2 = _resolve_walkable_point(position, world)
	if position.distance_squared_to(post_safe) <= 0.001:
		return
	if not test_move(Transform2D(0.0, _local_to_global(post_safe, world)), Vector2.ZERO):
		position = post_safe
		return
	var keep_x: Vector2 = _resolve_walkable_point(Vector2(position.x, pre_pos.y), world)
	if not test_move(Transform2D(0.0, _local_to_global(keep_x, world)), Vector2.ZERO):
		position = keep_x
		return
	var keep_y: Vector2 = _resolve_walkable_point(Vector2(pre_pos.x, position.y), world)
	if not test_move(Transform2D(0.0, _local_to_global(keep_y, world)), Vector2.ZERO):
		position = keep_y
		return
	var safe_pre: Vector2 = _resolve_walkable_point(pre_pos, world)
	if not test_move(Transform2D(0.0, _local_to_global(safe_pre, world)), Vector2.ZERO):
		position = safe_pre


func _apply_corner_slide_assist(direction: Vector2, raw_vel: Vector2, pre_pos: Vector2, world: Node, delta: float) -> void:
	var expected_step: Vector2 = raw_vel * delta
	var expected_len: float = expected_step.length()
	if expected_len <= 0.05:
		return
	var actual_along: float = (position - pre_pos).dot(expected_step / expected_len)
	if actual_along >= expected_len * 0.45:
		return
	if absf(direction.x) > 0.1 and absf(direction.y) < 0.3:
		var sign_x: float = signf(direction.x)
		var backed_origin: Vector2 = global_position - Vector2(sign_x * 1.5, 0.0)
		var backed_xf: Transform2D = Transform2D(0.0, backed_origin)
		for mag: float in [3.0, 6.0, 9.0, 12.0, 14.0]:
			for sign_y: float in [1.0, -1.0]:
				var cand_local: Vector2 = _clamp_ground_point(position + Vector2(0.0, mag * sign_y), world)
				var probe_y: float = cand_local.y - position.y
				if absf(probe_y) < 1.0 or signf(probe_y) != sign_y:
					continue
				if test_move(backed_xf, Vector2(0.0, probe_y)):
					continue
				var shifted_xf: Transform2D = Transform2D(0.0, backed_origin + Vector2(0.0, probe_y))
				if not test_move(shifted_xf, Vector2(sign_x * 8.0, 0.0)):
					move_and_collide(Vector2(-sign_x * 0.5, 0.0))
					move_and_collide(Vector2(0.0, sign_y * minf(absf(probe_y), SPEED * 0.45 * delta)))
					move_and_collide(Vector2(sign_x * (absf(expected_step.x) * 0.75 + 0.5), 0.0))
					return
	elif absf(direction.y) > 0.1 and absf(direction.x) < 0.3:
		var sign_y: float = signf(direction.y)
		var backed_origin_y: Vector2 = global_position - Vector2(0.0, sign_y * 1.5)
		var backed_xf_y: Transform2D = Transform2D(0.0, backed_origin_y)
		for mag: float in [5.0, 10.0, 16.0, 22.0]:
			for sign_x: float in [1.0, -1.0]:
				var cand_local: Vector2 = _clamp_ground_point(position + Vector2(mag * sign_x, 0.0), world)
				var probe_x: float = cand_local.x - position.x
				if absf(probe_x) < 1.0 or signf(probe_x) != sign_x:
					continue
				if test_move(backed_xf_y, Vector2(probe_x, 0.0)):
					continue
				var shifted_xf: Transform2D = Transform2D(0.0, backed_origin_y + Vector2(probe_x, 0.0))
				if not test_move(shifted_xf, Vector2(0.0, sign_y * 7.0)):
					move_and_collide(Vector2(0.0, -sign_y * 0.5))
					move_and_collide(Vector2(sign_x * minf(absf(probe_x), SPEED * 0.65 * delta), 0.0))
					move_and_collide(Vector2(0.0, sign_y * (absf(expected_step.y) * 0.75 + 0.5)))
					return


func _compute_auto_steer_direction(delta_vec: Vector2, world: Node) -> Vector2:
	if delta_vec.length_squared() <= 1.0:
		return Vector2.ZERO
	var direct_dir: Vector2 = delta_vec.normalized()
	var probe_step: Vector2 = delta_vec.limit_length(14.0)
	if not test_move(global_transform, probe_step):
		return direct_dir
	# 斜向接近受阻时，仅当沿目标某单轴推进后确实能解开另一轴阻挡（如绕过相邻 NPC 肩侧弧面）时，才优先单轴直进。
	if absf(delta_vec.y) >= 5.0 and absf(delta_vec.x) >= 2.0:
		var sy: float = signf(delta_vec.y)
		var sx: float = signf(delta_vec.x)
		var test_dy: float = sy * minf(absf(delta_vec.y), 24.0)
		var cand_y: Vector2 = _clamp_ground_point(position + Vector2(0.0, test_dy), world)
		var actual_test_dy: float = cand_y.y - position.y
		if absf(actual_test_dy) >= 2.0 and signf(actual_test_dy) == sy:
			var axial_y_origin: Vector2 = global_position - Vector2(sx * 1.5, 0.0)
			if not test_move(Transform2D(0.0, axial_y_origin), Vector2(0.0, actual_test_dy)):
				if absf(delta_vec.x) <= 8.0 or not test_move(Transform2D(0.0, axial_y_origin + Vector2(0.0, actual_test_dy)), Vector2(sx * 12.0, 0.0)):
					return Vector2(0.0, sy)
	if absf(delta_vec.x) >= 5.0 and absf(delta_vec.y) >= 2.0:
		var sx2: float = signf(delta_vec.x)
		var sy2: float = signf(delta_vec.y)
		var test_dx: float = sx2 * minf(absf(delta_vec.x), 28.0)
		var cand_x: Vector2 = _clamp_ground_point(position + Vector2(test_dx, 0.0), world)
		var actual_test_dx: float = cand_x.x - position.x
		if absf(actual_test_dx) >= 2.0 and signf(actual_test_dx) == sx2:
			var axial_x_origin: Vector2 = global_position - Vector2(0.0, sy2 * 1.5)
			if not test_move(Transform2D(0.0, axial_x_origin), Vector2(actual_test_dx, 0.0)):
				if absf(delta_vec.y) <= 8.0 or not test_move(Transform2D(0.0, axial_x_origin + Vector2(actual_test_dx, 0.0)), Vector2(0.0, sy2 * 10.0)):
					return Vector2(sx2, 0.0)
	if absf(delta_vec.x) >= absf(delta_vec.y) * 0.45:
		var sign_x: float = signf(delta_vec.x) if not is_zero_approx(delta_vec.x) else 1.0
		var backed_origin: Vector2 = global_position - Vector2(sign_x * 1.5, 0.0)
		var backed_xf: Transform2D = Transform2D(0.0, backed_origin)
		var first_y: float = _auto_detour_sign
		for mag: float in [6.0, 11.0, 15.0, 19.0, 26.0, 36.0, 50.0, 70.0, 96.0]:
			for sign_y: float in [first_y, -first_y]:
				var cand_local: Vector2 = _clamp_ground_point(position + Vector2(0.0, mag * sign_y), world)
				var dy: float = cand_local.y - position.y
				if absf(dy) < 2.0 or signf(dy) != sign_y:
					continue
				if test_move(backed_xf, Vector2(0.0, dy)):
					continue
				var shifted_xf: Transform2D = Transform2D(0.0, backed_origin + Vector2(0.0, dy))
				if not test_move(shifted_xf, Vector2(sign_x * 12.0, 0.0)):
					_auto_detour_sign = sign_y
					return Vector2(sign_x * 0.35, sign_y).normalized()
	var sign_y_main: float = signf(delta_vec.y) if not is_zero_approx(delta_vec.y) else 1.0
	var backed_origin_y: Vector2 = global_position - Vector2(0.0, sign_y_main * 1.5)
	var backed_xf_y: Transform2D = Transform2D(0.0, backed_origin_y)
	var first_x: float = _auto_detour_sign
	for mag_x: float in [10.0, 18.0, 28.0, 44.0, 68.0, 104.0]:
		for sign_x_alt: float in [first_x, -first_x]:
			var cand_local_x: Vector2 = _clamp_ground_point(position + Vector2(mag_x * sign_x_alt, 0.0), world)
			var dx: float = cand_local_x.x - position.x
			if absf(dx) < 2.0 or signf(dx) != sign_x_alt:
				continue
			if test_move(backed_xf_y, Vector2(dx, 0.0)):
				continue
			var shifted_xf_x: Transform2D = Transform2D(0.0, backed_origin_y + Vector2(dx, 0.0))
			if not test_move(shifted_xf_x, Vector2(0.0, sign_y_main * 10.0)):
				_auto_detour_sign = sign_x_alt
				return Vector2(sign_x_alt, sign_y_main * 0.35).normalized()
	return direct_dir


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and (event.physical_keycode in [KEY_A, KEY_D, KEY_W, KEY_S, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN] or event.keycode in [KEY_A, KEY_D, KEY_W, KEY_S, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]):
		cancel_auto_interaction()


func _has_directional_input() -> bool:
	# 即使相反方向同时按下、合成方向为零，也要立即打断自动接近。
	for key: Key in [KEY_A, KEY_D, KEY_W, KEY_S, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		if Input.is_physical_key_pressed(key):
			return true
	return false


func move_to_and_interact(target: Node2D, callback: Callable) -> void:
	cancel_auto_interaction()
	if UIManager.has_modal() or _has_directional_input() or not is_instance_valid(target) or not callback.is_valid():
		return
	if not target.is_inside_tree() or target.is_queued_for_deletion():
		return
	auto_target_node = target
	auto_interact_callback = callback
	_auto_stall_timer = 0.0
	_last_auto_pos = global_position
	var approach_pos: Vector2 = get_approach_position(target)
	_best_auto_goal_dist = global_position.distance_to(approach_pos)
	var init_delta: Vector2 = approach_pos - global_position
	_auto_detour_sign = -1.0 if init_delta.y < -1.0 else 1.0
	auto_approach_started.emit(get_approach_position(target))
	_try_finish_auto_interaction()


func cancel_auto_interaction() -> void:
	auto_target_node = null
	auto_interact_callback = Callable()
	_auto_stall_timer = 0.0
	_best_auto_goal_dist = INF
	velocity = Vector2.ZERO


func get_interaction_position(target: Node2D) -> Vector2:
	if target == null:
		return global_position
	var world_parent: Node2D = get_parent() as Node2D
	var target_position: Vector2 = world_parent.to_local(target.global_position) if world_parent != null else target.global_position
	var bounded_position: Vector2 = target_position.clamp(walking_bounds.position, walking_bounds.end)
	if world_parent != null and world_parent.has_method("resolve_walkable_position"):
		bounded_position = world_parent.call("resolve_walkable_position", target_position, get_foot_half_extents())
	elif world_parent != null and world_parent.has_method("clamp_character_to_ground"):
		bounded_position = world_parent.call("clamp_character_to_ground", bounded_position)
	# 门牌、监控屏及家具台面热区可能位于行走带或障碍物之外，投影到最近可达交互点。
	return world_parent.to_global(bounded_position) if world_parent != null else bounded_position


func get_approach_position(target: Node2D) -> Vector2:
	var world_parent: Node2D = get_parent() as Node2D
	if target != null and target.has_method("get_standoff_position"):
		return target.call("get_standoff_position", global_position, walking_bounds, world_parent)
	return get_interaction_position(target)


func get_interaction_distance_to(target: Node2D) -> float:
	return global_position.distance_to(get_interaction_position(target))


func _auto_target_available() -> bool:
	return is_instance_valid(auto_target_node) and not auto_target_node.is_queued_for_deletion() and auto_target_node.is_inside_tree()


func _try_finish_auto_interaction() -> bool:
	if not _auto_target_available():
		return false
	var is_npc_target: bool = auto_target_node.has_method("get_standoff_position")
	if is_npc_target:
		if global_position.distance_to(get_approach_position(auto_target_node)) > NPC_ARRIVAL_RADIUS:
			return false
		if get_interaction_distance_to(auto_target_node) >= InteractHotspot.INTERACTION_RADIUS:
			return false
	elif get_interaction_distance_to(auto_target_node) > auto_interact_radius:
		return false
	_complete_auto_interaction(auto_target_node, auto_interact_callback)
	return true


func _complete_auto_interaction(target_node: Node2D, callback: Callable) -> void:
	# 先清空，避免回调切图或打开对话后在下一帧重复触发。
	cancel_auto_interaction()
	if is_instance_valid(target_node) and absf(target_node.global_position.x - global_position.x) > 2.0:
		sprite.flip_h = target_node.global_position.x < global_position.x
	sprite.play("idle")
	_sync_sprite_foot_offset()
	if callback.is_valid():
		callback.call()


func _on_modal_state_changed(active: bool) -> void:
	if active:
		cancel_auto_interaction()


func play_depth_transition() -> void:
	depth_timer = 0.4
	sprite.play("run_back")
	_sync_sprite_foot_offset()


func apply_env_tint() -> void:
	var tint := Color.WHITE
	if TimeSystem.is_night_slot():
		var settings := GameConfig.get_section("world_visual")
		var outdoor: bool = get_meta("outdoor", false)
		tint = Color(settings.character_shader["night_tint_outdoor" if outdoor else "night_tint_indoor"])
	if TimeSystem.is_rain_day():
		tint *= Color(0.84, 0.9, 0.96, 1.0)
	sprite.modulate = tint
	if _carried_cup_prop != null and is_instance_valid(_carried_cup_prop):
		_carried_cup_prop.modulate = tint


func set_opening_carry_cup_mode(enabled: bool) -> void:
	if sprite == null:
		sprite = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	is_carrying_opening_cup = enabled
	if not enabled:
		_opening_walking = false
		_opening_bed_waking = false
		_opening_bed_progress = 0.0
		_opening_anim_time = 0.0
		if sprite != null:
			sprite.speed_scale = 1.0
			sprite.play("idle")
			_sync_sprite_foot_offset()
		if _carried_cup_prop != null and is_instance_valid(_carried_cup_prop):
			_carried_cup_prop.hide()
		return
	_ensure_carried_cup_prop()
	_apply_opening_carry_visuals(_opening_anim_time)


func set_opening_walk_state(walking: bool, facing_left: bool, anim_time: float = 0.0) -> void:
	if sprite == null:
		sprite = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	_opening_bed_waking = false
	_opening_walking = walking
	_opening_anim_time = anim_time
	if sprite != null:
		sprite.flip_h = facing_left
	if is_carrying_opening_cup:
		_apply_opening_carry_visuals(anim_time)


func set_opening_bed_wakeup_progress(progress: float, facing_left: bool = true) -> void:
	if sprite == null:
		sprite = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite != null:
		sprite.flip_h = facing_left
	if uses_formal_bed_wakeup_sheet and sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation("bed_wakeup"):
		_opening_bed_waking = true
		_opening_bed_progress = clampf(progress, 0.0, 1.0)
		_opening_walking = false
		sprite.speed_scale = 1.0
		if sprite.animation != "bed_wakeup":
			sprite.animation = "bed_wakeup"
		_sync_sprite_foot_offset()
		sprite.frame = clampi(int(floor(_opening_bed_progress * 6.0)), 0, 5)
		if _carried_cup_prop != null and is_instance_valid(_carried_cup_prop):
			_carried_cup_prop.hide()
		return
	set_opening_walk_state(false, facing_left, progress * 0.8)


func _ensure_carried_cup_prop() -> void:
	if _carried_cup_prop != null and is_instance_valid(_carried_cup_prop):
		return
	_carried_cup_prop = Sprite2D.new()
	_carried_cup_prop.name = "CarriedMilkCupProp"
	var configured_cup: String = String(GameConfig.get_section("opening_cutscene").get("assets", {}).get("pov_milk_cup", ""))
	var cup_candidates: Array[String] = [
		configured_cup,
		"res://assets/ui/opening_cutscene/pov/op_pov_unwashed_milk_cup_prop.png",
		"res://assets/ui/items_formal/item_milk_cup.png",
		"res://assets/placeholders/items/item_milk_cup.png",
	]
	for path: String in cup_candidates:
		if not path.is_empty() and ResourceLoader.exists(path):
			_carried_cup_prop.texture = load(path) as Texture2D
			break
	_carried_cup_prop.centered = true
	_carried_cup_prop.scale = Vector2(0.18, 0.18)
	_carried_cup_prop.z_index = 2
	_carried_cup_prop.hide()
	add_child(_carried_cup_prop)


func _apply_opening_carry_visuals(anim_time: float) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if _opening_bed_waking and uses_formal_bed_wakeup_sheet and sprite.sprite_frames.has_animation("bed_wakeup"):
		sprite.speed_scale = 1.0
		if sprite.animation != "bed_wakeup":
			sprite.animation = "bed_wakeup"
		_sync_sprite_foot_offset()
		sprite.frame = clampi(int(floor(_opening_bed_progress * 6.0)), 0, 5)
		if _carried_cup_prop != null and is_instance_valid(_carried_cup_prop):
			_carried_cup_prop.hide()
		return
	if uses_formal_hold_cup_sheet and sprite.sprite_frames.has_animation("walk_side_cup"):
		sprite.speed_scale = 1.0
		var formal_anim: String = "walk_side_cup" if _opening_walking else "idle_cup"
		if sprite.animation != formal_anim:
			sprite.animation = formal_anim
		_sync_sprite_foot_offset()
		var formal_fps: float = sprite.sprite_frames.get_animation_speed(formal_anim)
		var formal_cnt: int = maxi(1, sprite.sprite_frames.get_frame_count(formal_anim))
		sprite.frame = posmod(int(floor(maxf(0.0, anim_time) * maxf(0.01, formal_fps))), formal_cnt)
		if _carried_cup_prop != null and is_instance_valid(_carried_cup_prop):
			_carried_cup_prop.hide()
		return
	sprite.speed_scale = 0.52 if _opening_walking else 0.78
	var fallback_anim: String = "run_side" if _opening_walking else "idle"
	if sprite.animation != fallback_anim:
		sprite.animation = fallback_anim
	_sync_sprite_foot_offset()
	var eff_fps: float = sprite.sprite_frames.get_animation_speed(fallback_anim) * sprite.speed_scale
	var frame_cnt: int = maxi(1, sprite.sprite_frames.get_frame_count(fallback_anim))
	sprite.frame = posmod(int(floor(maxf(0.0, anim_time) * maxf(0.01, eff_fps))), frame_cnt)
	_ensure_carried_cup_prop()
	if _carried_cup_prop != null and is_instance_valid(_carried_cup_prop):
		_carried_cup_prop.show()
		var dir_sign: float = -1.0 if sprite.flip_h else 1.0
		var bob_y: float = sin(anim_time * 9.0) * (2.2 if _opening_walking else 0.8)
		_carried_cup_prop.position = Vector2(dir_sign * 22.0, -148.0 + bob_y)
		_carried_cup_prop.flip_h = sprite.flip_h
		_carried_cup_prop.modulate = sprite.modulate


func _on_frame_changed() -> void:
	if sprite.animation != "run_side":
		return
	for frame_id: Variant in GameConfig.get_section("world_visual").get("footsteps", {}).get("frames_run_side", [1, 5]):
		if sprite.frame == int(frame_id):
			footstep.emit(Vector2(global_position.x, get_foot_y()))
