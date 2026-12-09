extends Node2D
## Tiny procedural marks used only when the corresponding delivered PNG is absent.
var kind: String = "glint"


func _draw() -> void:
	match kind:
		"ring":
			draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.5))
			draw_arc(Vector2.ZERO, 42, 0, TAU, 48, Color("f3dfb6"), 2.5, true)
		"story":
			draw_circle(Vector2.ZERO, 18, Color("762c29"))
			draw_arc(Vector2.ZERO, 14, 0, TAU, 32, Color("f3dfb6"), 1.5, true)
			draw_line(Vector2(0, -9), Vector2(0, 3), Color("f3dfb6"), 3)
			draw_circle(Vector2(0, 9), 2, Color("f3dfb6"))
		"task":
			draw_style_box(_paper(), Rect2(-14, -18, 28, 36))
			draw_line(Vector2(-5, -20), Vector2(7, -20), Color("9b7a42"), 4)
		_:
			for i: int in range(4, 0, -1):
				draw_circle(Vector2.ZERO, float(i) * 2, Color(0.91, 0.76, 0.48, 0.14))
			draw_circle(Vector2.ZERO, 2, Color("e8c27a"))


func _paper() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color("c9ab7c")
	style.border_color = Color("5c4431")
	style.set_border_width_all(2)
	return style
