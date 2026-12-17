extends Node2D

var shadow_width: float = 88.0
var pulse_tween: Tween


func _ready() -> void:
	name = "GroundContactShadow"
	z_as_relative = false
	var parent_item: CanvasItem = get_parent() as CanvasItem
	if parent_item != null and not parent_item.z_as_relative and parent_item.z_index < -38:
		z_index = parent_item.z_index - 1
	else:
		z_index = -38
	TimeSystem.time_slot_changed.connect(func(_d: int, _s: int, _n: bool) -> void: queue_redraw())


func _draw() -> void:
	# 柔和接触阴影只提供鞋底着地的视觉线索，不参与碰撞与拾取。
	draw_set_transform(Vector2(0, -1), 0.0, Vector2(shadow_width * 0.5, 7.0))
	for layer: int in range(8, 0, -1):
		var radius: float = float(layer) / 8.0
		draw_circle(Vector2.ZERO, radius, Color(0.08, 0.065, 0.045, (0.022 if TimeSystem.is_night_slot() else 0.036) + (1.0 - radius) * 0.024))


func pulse(width_from: float, width_to: float, sec: float) -> void:
	if pulse_tween != null:
		pulse_tween.kill()
	pulse_tween = create_tween().bind_node(self)
	pulse_tween.tween_method(_set_width, width_from, width_to, sec * 0.5)
	pulse_tween.tween_method(_set_width, width_to, width_from, sec * 0.5)


func _set_width(value: float) -> void:
	shadow_width = value
	queue_redraw()
