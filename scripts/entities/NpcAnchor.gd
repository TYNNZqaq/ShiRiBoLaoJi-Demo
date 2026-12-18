class_name NpcAnchor
extends InteractHotspot

const IDLE_CONTENT_HEIGHT: float = 716.0
const IDLE_FOOT_FROM_CENTER: float = 364.0
const GROUND_OFFSET_Y: float = -24.0
const SINGLE_FOOT_WIDTH: float = 66.0
const SINGLE_FOOT_THICKNESS: float = 14.0
const GROUP_FOOT_WIDTH: float = 136.0
const GROUP_FOOT_THICKNESS: float = 16.0
const SINGLE_STANDOFF_X: float = 108.0
const GROUP_STANDOFF_X: float = 138.0

# 保留公共热区的自动接近、模态阻断与 E 键入口。
var npc_id: String = ""
var base_facing: String = "right"
var default_facing: String = ""
var world_height_px: float = 340.0
var uses_idle_texture: bool = false
var is_group_alias: bool = false
var turn_tween: Tween
var uses_action_sheet: bool = false
var animated_avatar: AnimatedSprite2D = null
var action_base_facing: String = "right"
var _sheet_foot_from_center: float = IDLE_FOOT_FROM_CENTER
var _idle_speed_scale: float = 1.0
var _cutscene_anim_active: bool = false
var _cutscene_facing: String = ""
var _walking_active: bool = false
var _walk_target: Vector2 = Vector2.ZERO
var _walk_speed: float = 180.0
var _walk_end_facing: String = ""
var _walk_arrived_callback: Callable = Callable()

@onready var avatar: Sprite2D = $AvatarSprite
@onready var foot_blocker: StaticBody2D = $FootBlocker
@onready var foot_collision: CollisionShape2D = $FootBlocker/FootCollision


func _ready() -> void:
	super._ready()
	var npc: Dictionary = NpcManager.npcs_by_id.get(npc_id, {})
	base_facing = String(npc.get("idle_facing", "right"))
	world_height_px = float(npc.get("world_height_px", 340.0))
	is_group_alias = bool(npc.get("is_group_alias", false))
	var idle_path: String = String(npc.get("idle_path", ""))
	if not idle_path.is_empty() and ResourceLoader.exists(idle_path):
		avatar.texture = load(idle_path) as Texture2D
		uses_idle_texture = avatar.texture != null and avatar.texture.get_height() == 768
	if not uses_idle_texture:
		var fallback: String = String(npc.get("avatar_path", ""))
		if fallback.is_empty() or not ResourceLoader.exists(fallback):
			fallback = "res://assets/placeholders/avatars/unknown_silhouette_256.png"
		avatar.texture = load(fallback) as Texture2D
	avatar.centered = true
	if uses_idle_texture:
		var scale_factor: float = world_height_px / IDLE_CONTENT_HEIGHT
		avatar.scale = Vector2.ONE * scale_factor
		avatar.position = Vector2(0.0, GROUND_OFFSET_Y - IDLE_FOOT_FROM_CENTER * scale_factor)
		var collision: CollisionShape2D = $CollisionShape2D
		var hit: RectangleShape2D = collision.shape.duplicate() as RectangleShape2D
		var hit_width: float = clampf(180.0 * scale_factor + 80.0, 160.0, 260.0)
		if is_group_alias:
			hit_width = float(avatar.texture.get_width()) * scale_factor
		hit.size = Vector2(hit_width, world_height_px + 24.0)
		collision.shape = hit
		collision.position = Vector2(0.0, GROUND_OFFSET_Y - world_height_px * 0.5)
		caption_base_y = GROUND_OFFSET_Y - world_height_px - 18.0
	else:
		avatar.scale = Vector2.ONE * 0.5
		avatar.position = Vector2(0.0, GROUND_OFFSET_Y - 64.0)
		caption_base_y = -170.0
	if foot_collision != null and foot_collision.shape is CapsuleShape2D:
		var foot_shape: CapsuleShape2D = foot_collision.shape.duplicate() as CapsuleShape2D
		foot_shape.radius = (GROUP_FOOT_THICKNESS if is_group_alias else SINGLE_FOOT_THICKNESS) * 0.5
		foot_shape.height = GROUP_FOOT_WIDTH if is_group_alias else SINGLE_FOOT_WIDTH
		foot_collision.shape = foot_shape
		foot_collision.position = Vector2(0.0, GROUND_OFFSET_Y)
		foot_collision.rotation = PI * 0.5
	var contact: Node2D = preload("res://scripts/entities/GroundContactShadow.gd").new()
	contact.position = Vector2(0, GROUND_OFFSET_Y)
	contact.set("shadow_width", 196.0 if is_group_alias else 88.0)
	add_child(contact)
	caption.name = "Caption"
	caption.position.y = caption_base_y
	caption.theme = UIManager.ui_theme
	# 路面靠近画幅下缘，操作提示随头顶标题排列，避免出屏或遮住鞋底。
	prompt.position.y = caption_base_y - 38.0
	interaction_icon.position.y = caption_base_y - 34.0
	for hint: CanvasItem in [caption, prompt, interaction_icon]:
		hint.z_as_relative = false
		hint.z_index = 1501 if hint == prompt else 1500
	_setup_action_sheet()
	_update_appearance()
	refresh_proximity_prompt(true)


func _setup_action_sheet() -> void:
	var sheet: Dictionary = GameConfig.get_section("scene_npcs").get("action_sheets", {}).get(npc_id, {})
	var path: String = String(sheet.get("sheet_path", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var texture: Texture2D = load(path) as Texture2D
	var cell: Array = sheet.get("cell_size", [])
	var content_height: float = float(sheet.get("content_height_px", 0.0))
	if texture == null or cell.size() != 2 or content_height <= 0.0:
		return
	var cell_size: Vector2 = Vector2(float(cell[0]), float(cell[1]))
	if cell_size.x <= 0.0 or cell_size.y <= 0.0:
		return
	var frames: SpriteFrames = SpriteFrames.new()
	frames.remove_animation("default")
	var animations: Dictionary = sheet.get("animations", {})
	for anim_name: String in animations:
		var anim: Dictionary = animations[anim_name]
		var row: int = int(anim.get("row", 0))
		var start_col: int = int(anim.get("start_col", 0))
		var count: int = int(anim.get("frame_count", 0))
		var columns: int = int(anim.get("columns", 0))
		if row < 0 or start_col < 0 or count <= 0:
			return
		var atlas_frames: Array[AtlasTexture] = []
		for idx: int in range(count):
			var col_idx: int = (start_col + idx) % columns if columns > 0 else (start_col + idx)
			var row_idx: int = row + int((start_col + idx) / columns) if columns > 0 else row
			if (col_idx + 1) * cell_size.x > texture.get_width() or (row_idx + 1) * cell_size.y > texture.get_height():
				return
			var atlas: AtlasTexture = AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2(Vector2(col_idx * cell_size.x, row_idx * cell_size.y), cell_size)
			atlas.filter_clip = true
			atlas_frames.append(atlas)
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, maxf(0.01, float(anim.get("fps", 6.0))))
		frames.set_animation_loop(anim_name, bool(anim.get("loop", true)))
		var sequence: Array = anim.get("frame_sequence", [])
		var durations: Dictionary = anim.get("frame_durations", {})
		if sequence.is_empty():
			for idx: int in range(atlas_frames.size()):
				var dur: float = maxf(0.05, float(durations.get(str(idx), 1.0)))
				frames.add_frame(anim_name, atlas_frames[idx], dur)
		else:
			for raw_idx: Variant in sequence:
				var idx: int = int(raw_idx)
				if idx < 0 or idx >= atlas_frames.size():
					return
				var dur: float = maxf(0.05, float(durations.get(str(idx), 1.0)))
				frames.add_frame(anim_name, atlas_frames[idx], dur)
	if not frames.has_animation("idle"):
		return
	_sheet_foot_from_center = float(sheet.get("foot_from_center_px", IDLE_FOOT_FROM_CENTER))
	action_base_facing = String(sheet.get("base_facing", base_facing))
	animated_avatar = AnimatedSprite2D.new()
	animated_avatar.name = "AnimatedAvatar"
	animated_avatar.sprite_frames = frames
	animated_avatar.centered = true
	var scale_factor: float = world_height_px / content_height
	animated_avatar.scale = Vector2.ONE * scale_factor
	animated_avatar.position = Vector2(0.0, GROUND_OFFSET_Y - _sheet_foot_from_center * scale_factor)
	add_child(animated_avatar)
	move_child(animated_avatar, avatar.get_index())
	avatar.hide()
	uses_action_sheet = true
	_idle_speed_scale = 1.0
	animated_avatar.play("idle")
	if bool(sheet.get("phase_desync", false)):
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = npc_id.hash()
		var idle_count: int = frames.get_frame_count("idle")
		if idle_count > 1:
			animated_avatar.set_frame_and_progress(rng.randi() % idle_count, rng.randf())
		_idle_speed_scale = rng.randf_range(0.90, 1.12)
		animated_avatar.speed_scale = _idle_speed_scale


func get_visual_sprite() -> Node2D:
	return animated_avatar if uses_action_sheet and is_instance_valid(animated_avatar) else avatar


func get_shader_foot_local_y() -> float:
	return _sheet_foot_from_center if uses_action_sheet else IDLE_FOOT_FROM_CENTER


func _reset_turn_squash() -> void:
	if turn_tween != null:
		turn_tween.kill()
		turn_tween = null
	_set_turn_squash(1.0)


func set_cutscene_action(anim_name: String, facing: String, anim_time: float = -1.0, lock_facing: bool = true) -> void:
	_cutscene_anim_active = true
	_cutscene_facing = facing if lock_facing else ""
	_walking_active = false
	_walk_arrived_callback = Callable()
	default_facing = facing
	z_index = roundi(get_foot_y())
	_reset_turn_squash()
	avatar.flip_h = facing != base_facing
	if uses_action_sheet:
		animated_avatar.flip_h = facing != action_base_facing
		var frames: SpriteFrames = animated_avatar.sprite_frames
		if frames.has_animation(anim_name):
			animated_avatar.animation = anim_name
			animated_avatar.speed_scale = 1.0
			if anim_time >= 0.0:
				animated_avatar.pause()
				var count: int = frames.get_frame_count(anim_name)
				var sample: float = maxf(0.0, anim_time) * frames.get_animation_speed(anim_name)
				var frame: int = posmod(int(floor(sample)), count) if frames.get_animation_loop(anim_name) else mini(int(floor(sample)), count - 1)
				animated_avatar.set_frame_and_progress(frame, sample - floor(sample))
			else:
				animated_avatar.play(anim_name)


func clear_cutscene_action() -> void:
	_cutscene_anim_active = false
	_cutscene_facing = ""
	_walking_active = false
	_walk_arrived_callback = Callable()
	if uses_action_sheet:
		animated_avatar.speed_scale = _idle_speed_scale
		animated_avatar.play("idle")
	_reset_turn_squash()
	_update_appearance()


func walk_to(target_pos: Vector2, speed: float = 180.0, end_facing: String = "", on_arrived: Callable = Callable()) -> void:
	_cutscene_anim_active = false
	_cutscene_facing = ""
	_walking_active = true
	_walk_target = target_pos
	_walk_speed = maxf(0.01, speed)
	_walk_end_facing = end_facing
	_walk_arrived_callback = on_arrived
	if absf(target_pos.x - position.x) > 1.0:
		default_facing = "right" if target_pos.x > position.x else "left"
	_reset_turn_squash()
	if uses_action_sheet and animated_avatar.sprite_frames.has_animation("walk"):
		animated_avatar.speed_scale = 1.0
		animated_avatar.play("walk")
	_update_appearance()


func _advance_walk(delta: float) -> void:
	if not _walking_active:
		return
	position = position.move_toward(_walk_target, _walk_speed * delta)
	z_index = roundi(get_foot_y())
	if position.distance_to(_walk_target) <= 1.0:
		position = _walk_target
		z_index = roundi(get_foot_y())
		_walking_active = false
		if not _walk_end_facing.is_empty():
			default_facing = _walk_end_facing
		if uses_action_sheet:
			animated_avatar.speed_scale = _idle_speed_scale
			animated_avatar.play("idle")
		var callback: Callable = _walk_arrived_callback
		_walk_arrived_callback = Callable()
		if callback.is_valid():
			callback.call()


func get_foot_y() -> float:
	var base_y: float = global_position.y if is_inside_tree() else position.y
	return base_y + GROUND_OFFSET_Y


func get_foot_half_extents() -> Vector2:
	var width: float = GROUP_FOOT_WIDTH if is_group_alias else SINGLE_FOOT_WIDTH
	var thickness: float = GROUP_FOOT_THICKNESS if is_group_alias else SINGLE_FOOT_THICKNESS
	return Vector2(width * 0.5, thickness * 0.5)


func get_standoff_position(from_global_pos: Vector2, walking_bounds: Rect2, world_parent: Node2D = null) -> Vector2:
	var anchor_local: Vector2 = world_parent.to_local(global_position) if world_parent != null else global_position
	var from_local: Vector2 = world_parent.to_local(from_global_pos) if world_parent != null else from_global_pos
	var standoff_x: float = GROUP_STANDOFF_X if is_group_alias else SINGLE_STANDOFF_X
	var preferred_side: float = -1.0 if from_global_pos.x <= global_position.x else 1.0
	var player_half: Vector2 = Vector2(PlayerZhiyong.FOOT_HALF_WIDTH, PlayerZhiyong.FOOT_HALF_HEIGHT)
	if is_inside_tree():
		var player_node: PlayerZhiyong = get_tree().get_first_node_in_group("player") as PlayerZhiyong
		if player_node != null:
			player_half = player_node.get_foot_half_extents()
	var my_half: Vector2 = get_foot_half_extents()
	var min_clearance_x: float = my_half.x + player_half.x + 6.0
	var depth_clearance_y: float = my_half.y + player_half.y + 12.0
	var offsets: Array[Vector2] = [
		Vector2(preferred_side * standoff_x, 0.0),
		Vector2(-preferred_side * standoff_x, 0.0),
		Vector2(preferred_side * (min_clearance_x + 10.0), 0.0),
		Vector2(-preferred_side * (min_clearance_x + 10.0), 0.0),
		Vector2(preferred_side * (min_clearance_x + 10.0), 18.0),
		Vector2(-preferred_side * (min_clearance_x + 10.0), 18.0),
		Vector2(0.0, depth_clearance_y),
		Vector2(0.0, -depth_clearance_y),
		Vector2(preferred_side * (min_clearance_x + 10.0), -18.0),
		Vector2(-preferred_side * (min_clearance_x + 10.0), -18.0),
	]
	var first_clear: Vector2 = Vector2.INF
	var fallback_best: Vector2 = anchor_local
	var fallback_best_score: float = -INF
	for offset: Vector2 in offsets:
		var candidate: Vector2 = _project_standoff_point(anchor_local + offset, walking_bounds, world_parent, player_half)
		if _is_standoff_clear(candidate, world_parent, player_half):
			if first_clear == Vector2.INF:
				first_clear = candidate
			if _is_approach_corridor_open(from_local, candidate, world_parent, player_half):
				return world_parent.to_global(candidate) if world_parent != null else candidate
		var score: float = absf(candidate.x - anchor_local.x) + absf(candidate.y - anchor_local.y) * 1.5
		if score > fallback_best_score:
			fallback_best_score = score
			fallback_best = candidate
	if first_clear != Vector2.INF:
		return world_parent.to_global(first_clear) if world_parent != null else first_clear
	return world_parent.to_global(fallback_best) if world_parent != null else fallback_best


func _project_standoff_point(raw_local: Vector2, walking_bounds: Rect2, world_parent: Node2D, player_half: Vector2) -> Vector2:
	var clamped: Vector2 = raw_local.clamp(walking_bounds.position, walking_bounds.end)
	if world_parent != null and world_parent.has_method("resolve_walkable_position"):
		return world_parent.call("resolve_walkable_position", clamped, player_half)
	if world_parent != null and world_parent.has_method("clamp_character_to_ground"):
		return world_parent.call("clamp_character_to_ground", clamped)
	return clamped


func _is_standoff_clear(candidate_local: Vector2, world_parent: Node2D, player_half: Vector2) -> bool:
	var cand_foot: Vector2 = Vector2(candidate_local.x, candidate_local.y + GROUND_OFFSET_Y)
	if world_parent != null and world_parent.has_method("is_foot_blocked"):
		if bool(world_parent.call("is_foot_blocked", cand_foot, player_half)):
			return false
	var anchors_root: Node = world_parent.get_node_or_null("NpcAnchors") if world_parent != null else get_parent()
	if anchors_root != null:
		for node: Node in anchors_root.get_children():
			var other: NpcAnchor = node as NpcAnchor
			if other == null or other.is_queued_for_deletion():
				continue
			var other_local: Vector2 = world_parent.to_local(other.global_position) if (world_parent != null and other.is_inside_tree()) else other.position
			var other_foot: Vector2 = Vector2(other_local.x, other_local.y + GROUND_OFFSET_Y)
			var other_half: Vector2 = other.get_foot_half_extents()
			var pad_x: float = 4.0 if other == self else 8.0
			var pad_y: float = 4.0 if other == self else 8.0
			if absf(cand_foot.x - other_foot.x) < (other_half.x + player_half.x + pad_x) and absf(cand_foot.y - other_foot.y) < (other_half.y + player_half.y + pad_y):
				return false
	else:
		var self_foot: Vector2 = Vector2(position.x, position.y + GROUND_OFFSET_Y)
		var self_half: Vector2 = get_foot_half_extents()
		if absf(cand_foot.x - self_foot.x) < (self_half.x + player_half.x + 4.0) and absf(cand_foot.y - self_foot.y) < (self_half.y + player_half.y + 4.0):
			return false
	return true


func _is_approach_corridor_open(from_local: Vector2, candidate_local: Vector2, world_parent: Node2D, player_half: Vector2) -> bool:
	# 检查距站定点最后 72px 的入位区间是否被相邻 NPC 遮挡，避免目标点卡在邻近 NPC 肩后死角。
	var anchors_root: Node = world_parent.get_node_or_null("NpcAnchors") if world_parent != null else get_parent()
	if anchors_root == null:
		return true
	var seg: Vector2 = from_local - candidate_local
	var seg_len: float = seg.length()
	if seg_len < 4.0:
		return true
	var check_dir: Vector2 = seg / seg_len
	for dist: float in [18.0, 36.0, 56.0]:
		if dist >= seg_len:
			break
		var sample_foot: Vector2 = candidate_local + check_dir * dist + Vector2(0.0, GROUND_OFFSET_Y)
		for node: Node in anchors_root.get_children():
			var other: NpcAnchor = node as NpcAnchor
			if other == null or other == self or other.is_queued_for_deletion():
				continue
			var other_local: Vector2 = world_parent.to_local(other.global_position) if (world_parent != null and other.is_inside_tree()) else other.position
			var other_foot: Vector2 = Vector2(other_local.x, other_local.y + GROUND_OFFSET_Y)
			var other_half: Vector2 = other.get_foot_half_extents()
			if absf(sample_foot.x - other_foot.x) < (other_half.x + player_half.x + 2.0) and absf(sample_foot.y - other_foot.y) < (other_half.y + player_half.y + 2.0):
				return false
	return true


func _process(delta: float) -> void:
	super._process(delta)
	_advance_walk(delta)
	_update_appearance()


func _update_appearance() -> void:
	var facing: String = default_facing if not default_facing.is_empty() else base_facing
	var player: PlayerZhiyong = get_tree().get_first_node_in_group("player") as PlayerZhiyong
	if _walking_active:
		if absf(_walk_target.x - position.x) > 1.0:
			facing = "right" if _walk_target.x > position.x else "left"
	elif _cutscene_anim_active and not _cutscene_facing.is_empty():
		facing = _cutscene_facing
	elif player != null and player.global_position.distance_to(global_position) < INTERACTION_RADIUS * 1.35:
		var difference: float = player.global_position.x - global_position.x
		if absf(difference) > 4.0:
			facing = "right" if difference > 0.0 else "left"
		else:
			facing = ("left" if base_facing == "right" else "right") if avatar.flip_h else base_facing
	var was_flipped: bool = avatar.flip_h
	avatar.flip_h = facing != base_facing
	if uses_action_sheet:
		animated_avatar.flip_h = facing != action_base_facing
	var visual: Node2D = get_visual_sprite()
	if _cutscene_anim_active or _walking_active:
		_reset_turn_squash()
	elif was_flipped != avatar.flip_h and visual.material is ShaderMaterial:
		_reset_turn_squash()
		var duration: float = float(GameConfig.get_section("world_visual").get("character_shader",{}).get("turn_squash_sec",0.11))*0.5
		turn_tween = create_tween().bind_node(self)
		turn_tween.tween_method(_set_turn_squash,1.0,0.86,duration)
		turn_tween.tween_method(_set_turn_squash,0.86,1.0,duration)
	var tint := Color.WHITE
	if TimeSystem.is_night_slot():
		var settings := GameConfig.get_section("world_visual")
		var outdoor: bool = get_meta("outdoor", false)
		tint = Color(settings.character_shader["night_tint_outdoor" if outdoor else "night_tint_indoor"])
	if TimeSystem.is_rain_day():
		tint *= Color(0.84, 0.9, 0.96, 1.0)
	avatar.modulate = tint
	if uses_action_sheet:
		animated_avatar.modulate = tint


func _set_turn_squash(value: float) -> void:
	var visual: Node2D = get_visual_sprite()
	if visual != null and visual.material is ShaderMaterial:
		visual.material.set_shader_parameter("turn_squash",value)
