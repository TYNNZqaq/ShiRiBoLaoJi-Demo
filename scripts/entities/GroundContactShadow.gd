extends Node2D

var shadow_width: float = 88.0


func _ready() -> void:
	name = "GroundContactShadow"
	z_index = -1


func _draw() -> void:
	# 柔和接触阴影只提供鞋底着地的视觉线索，不参与碰撞与拾取。
	draw_set_transform(Vector2(0, -1), 0.0, Vector2(shadow_width * 0.5, 7.0))
	for layer: int in range(8, 0, -1):
		var radius: float = float(layer) / 8.0
		draw_circle(Vector2.ZERO, radius, Color(0.08, 0.065, 0.045, 0.025 + (1.0 - radius) * 0.04))
