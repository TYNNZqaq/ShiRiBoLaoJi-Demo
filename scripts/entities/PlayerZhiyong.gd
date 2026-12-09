class_name PlayerZhiyong
extends CharacterBody2D

signal footstep(foot_global: Vector2)
signal auto_approach_started(target_global: Vector2)

const SPEED: float = 540.0
const FOOT_OFFSET_Y: float = -24.0
const FOOT_HALF_WIDTH: float = 28.0
const FOOT_HALF_HEIGHT: float = 9.0
const NPC_ARRIVAL_RADIUS: float = 28.0
const AUTO_STALL_TIMEOUT: float = 0.45

var walking_bounds: Rect2 = Rect2(100, 1040, 2824, 180)
var depth_timer: float = 0.0
var auto_target_node: Node2D = null
var auto_interact_radius: float = 240.0
var auto_interact_callback: Callable = Callable()
var _auto_stall_timer: float = 0.0
var _last_auto_pos: Vector2 = Vector2.ZERO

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
	sprite.sprite_frames = frames
	sprite.play("idle")
	sprite.frame_changed.connect(_on_frame_changed)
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
		sprite.play("idle")
		return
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
	if _auto_target_available():
		var delta_vec: Vector2 = get_approach_position(auto_target_node) - global_position
		direction = delta_vec.normalized() if delta_vec.length_squared() > 1.0 else Vector2.ZERO
	velocity = direction.normalized() * Vector2(SPEED, SPEED * 0.4) if direction.length_squared() > 0.0 else Vector2.ZERO
	move_and_slide()
	position = position.clamp(walking_bounds.position, walking_bounds.end)
	var world: Node = get_parent()
	if world != null and world.has_method("clamp_character_to_ground"):
		position = world.call("clamp_character_to_ground", position)
	if direction.x != 0.0:
		sprite.flip_h = direction.x < 0.0
	if direction.y > 0.35 and absf(direction.x) < 0.5 and sprite.sprite_frames.has_animation("run_front"):
		sprite.play("run_front")
	else:
		sprite.play("run_back" if direction.y < 0.0 or depth_timer > 0.0 else ("run_side" if direction.length_squared() > 0.0 else "idle"))
	if _try_finish_auto_interaction():
		return
	if _auto_target_available():
		if global_position.distance_to(_last_auto_pos) < 4.0:
			_auto_stall_timer += delta
		else:
			_auto_stall_timer = 0.0
			_last_auto_pos = global_position
		if _auto_stall_timer >= AUTO_STALL_TIMEOUT:
			if get_interaction_distance_to(auto_target_node) < InteractHotspot.INTERACTION_RADIUS:
				var target_node: Node2D = auto_target_node
				var callback: Callable = auto_interact_callback
				cancel_auto_interaction()
				if target_node.has_method("get_standoff_position") and absf(target_node.global_position.x - global_position.x) > 2.0:
					sprite.flip_h = target_node.global_position.x < global_position.x
				sprite.play("idle")
				if callback.is_valid():
					callback.call()
				return
			cancel_auto_interaction()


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
	auto_approach_started.emit(get_approach_position(target))
	_try_finish_auto_interaction()


func cancel_auto_interaction() -> void:
	auto_target_node = null
	auto_interact_callback = Callable()
	_auto_stall_timer = 0.0
	velocity = Vector2.ZERO


func get_interaction_position(target: Node2D) -> Vector2:
	var world_parent: Node2D = get_parent() as Node2D
	var target_position: Vector2 = world_parent.to_local(target.global_position) if world_parent != null else target.global_position
	var bounded_position: Vector2 = target_position.clamp(walking_bounds.position, walking_bounds.end)
	if world_parent != null and world_parent.has_method("clamp_character_to_ground"):
		bounded_position = world_parent.call("clamp_character_to_ground", bounded_position)
	# 门牌、监控屏等可能位于行走带之外，鼠标与 E 键共用可达交互点。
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
	var target_node: Node2D = auto_target_node
	var callback: Callable = auto_interact_callback
	# 先清空，避免回调切图或打开对话后在下一帧重复触发。
	cancel_auto_interaction()
	if is_npc_target and absf(target_node.global_position.x - global_position.x) > 2.0:
		sprite.flip_h = target_node.global_position.x < global_position.x
	sprite.play("idle")
	if callback.is_valid():
		callback.call()
	return true


func _on_modal_state_changed(active: bool) -> void:
	if active:
		cancel_auto_interaction()


func play_depth_transition() -> void:
	depth_timer = 0.4
	sprite.play("run_back")


func apply_env_tint() -> void:
	var tint: Color = Color(0.76, 0.83, 0.96, 1.0) if TimeSystem.is_night_slot() else Color.WHITE
	if TimeSystem.is_rain_day():
		tint *= Color(0.84, 0.9, 0.96, 1.0)
	sprite.modulate = tint


func _on_frame_changed() -> void:
	if sprite.animation != "run_side":
		return
	for frame_id: Variant in GameConfig.get_section("world_visual").get("footsteps", {}).get("frames_run_side", [1, 5]):
		if sprite.frame == int(frame_id):
			footstep.emit(Vector2(global_position.x, get_foot_y()))
