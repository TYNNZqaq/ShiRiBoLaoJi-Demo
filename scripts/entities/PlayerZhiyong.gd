class_name PlayerZhiyong
extends CharacterBody2D

const SPEED: float = 540.0

var walking_bounds: Rect2 = Rect2(100, 1040, 2824, 180)
var depth_timer: float = 0.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("player")
	var frames: SpriteFrames = SpriteFrames.new()
	frames.remove_animation("default")
	_add_animation(frames, "idle", "res://assets/characters/player/zhiyong_side_run.png", 0, 6, 8.0)
	_add_animation(frames, "run_side", "res://assets/characters/player/zhiyong_side_run.png", 1, 8, 12.0)
	_add_animation(frames, "run_back", "res://assets/characters/player/zhiyong_run_back.png", 0, 8, 12.0)
	sprite.sprite_frames = frames
	sprite.play("idle")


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


func _physics_process(delta: float) -> void:
	depth_timer = maxf(0.0, depth_timer - delta)
	if get_tree().get_nodes_in_group("modal_overlay").any(func(node: Node) -> bool: return node is Control and node.visible):
		velocity = Vector2.ZERO
		sprite.play("idle")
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
	velocity = direction.normalized() * Vector2(SPEED, SPEED * 0.4)
	move_and_slide()
	position = position.clamp(walking_bounds.position, walking_bounds.end)
	if direction.x != 0.0:
		sprite.flip_h = direction.x < 0.0
	sprite.play("run_back" if direction.y < 0.0 or depth_timer > 0.0 else ("run_side" if direction.length_squared() > 0.0 else "idle"))


func play_depth_transition() -> void:
	depth_timer = 0.4
	sprite.play("run_back")
