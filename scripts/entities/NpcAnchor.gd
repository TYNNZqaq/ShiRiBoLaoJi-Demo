class_name NpcAnchor
extends InteractHotspot

const IDLE_CONTENT_HEIGHT: float = 716.0
const IDLE_FOOT_FROM_CENTER: float = 364.0
const GROUND_OFFSET_Y: float = -24.0
const SINGLE_FOOT_WIDTH: float = 72.0
const SINGLE_FOOT_THICKNESS: float = 18.0
const GROUP_FOOT_WIDTH: float = 148.0
const GROUP_FOOT_THICKNESS: float = 20.0
const SINGLE_STANDOFF_X: float = 116.0
const GROUP_STANDOFF_X: float = 148.0

# 保留公共热区的自动接近、模态阻断与 E 键入口。
var npc_id: String = ""
var base_facing: String = "right"
var default_facing: String = ""
var world_height_px: float = 340.0
var uses_idle_texture: bool = false
var is_group_alias: bool = false
var _hovered: bool = false
var turn_tween: Tween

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
		caption_base_y = GROUND_OFFSET_Y - world_height_px - 76.0
	else:
		avatar.scale = Vector2.ONE * 0.5
		avatar.position = Vector2(0.0, GROUND_OFFSET_Y - 64.0)
		caption_base_y = -240.0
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
		hint.z_index = 1500
	_update_appearance()
	refresh_proximity_prompt(true)


func get_foot_y() -> float:
	var base_y: float = global_position.y if is_inside_tree() else position.y
	return base_y + GROUND_OFFSET_Y


func get_foot_half_extents() -> Vector2:
	var width: float = GROUP_FOOT_WIDTH if is_group_alias else SINGLE_FOOT_WIDTH
	var thickness: float = GROUP_FOOT_THICKNESS if is_group_alias else SINGLE_FOOT_THICKNESS
	return Vector2(width * 0.5, thickness * 0.5)


func get_standoff_position(from_global_pos: Vector2, walking_bounds: Rect2, world_parent: Node2D = null) -> Vector2:
	var anchor_local: Vector2 = world_parent.to_local(global_position) if world_parent != null else global_position
	var standoff_x: float = GROUP_STANDOFF_X if is_group_alias else SINGLE_STANDOFF_X
	var preferred_side: float = -1.0 if from_global_pos.x <= global_position.x else 1.0
	var min_clearance_x: float = get_foot_half_extents().x + 32.0
	var primary: Vector2 = (anchor_local + Vector2(preferred_side * standoff_x, 0.0)).clamp(walking_bounds.position, walking_bounds.end)
	if world_parent != null and world_parent.has_method("clamp_character_to_ground"):
		primary = world_parent.call("clamp_character_to_ground", primary)
	var chosen: Vector2 = primary
	if absf(primary.x - anchor_local.x) < min_clearance_x:
		var alternate: Vector2 = (anchor_local + Vector2(-preferred_side * standoff_x, 0.0)).clamp(walking_bounds.position, walking_bounds.end)
		if world_parent != null and world_parent.has_method("clamp_character_to_ground"):
			alternate = world_parent.call("clamp_character_to_ground", alternate)
		if absf(alternate.x - anchor_local.x) > absf(primary.x - anchor_local.x):
			chosen = alternate
	return world_parent.to_global(chosen) if world_parent != null else chosen


func _process(delta: float) -> void:
	super._process(delta)
	_update_appearance()


func _set_hovered(value: bool) -> void:
	_hovered = value
	modulate = Color.WHITE
	_update_appearance()


func _update_appearance() -> void:
	var facing: String = default_facing if not default_facing.is_empty() else base_facing
	var player: PlayerZhiyong = get_tree().get_first_node_in_group("player") as PlayerZhiyong
	if player != null and player.global_position.distance_to(global_position) < INTERACTION_RADIUS * 1.35:
		var difference: float = player.global_position.x - global_position.x
		if absf(difference) > 4.0:
			facing = "right" if difference > 0.0 else "left"
		else:
			facing = ("left" if base_facing == "right" else "right") if avatar.flip_h else base_facing
	var was_flipped: bool = avatar.flip_h
	avatar.flip_h = facing != base_facing
	if was_flipped != avatar.flip_h and avatar.material is ShaderMaterial:
		if turn_tween != null:
			turn_tween.kill()
		var duration: float = float(GameConfig.get_section("world_visual").get("character_shader",{}).get("turn_squash_sec",0.11))*0.5
		turn_tween = create_tween().bind_node(self)
		turn_tween.tween_method(_set_turn_squash,1.0,0.86,duration)
		turn_tween.tween_method(_set_turn_squash,0.86,1.0,duration)
	var tint: Color = Color(0.76, 0.83, 0.96, 1.0) if TimeSystem.is_night_slot() else Color.WHITE
	if TimeSystem.is_rain_day():
		tint *= Color(0.84, 0.9, 0.96, 1.0)
	avatar.modulate = tint.lightened(0.06) if _hovered and not UIManager.has_modal() else tint


func _set_turn_squash(value: float) -> void:
	if avatar.material is ShaderMaterial:
		avatar.material.set_shader_parameter("turn_squash",value)
