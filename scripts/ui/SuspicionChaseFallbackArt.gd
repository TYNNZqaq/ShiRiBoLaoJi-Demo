extends Control

var kind: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _draw() -> void:
	var w: float = maxf(size.x, 1.0)
	var h: float = maxf(size.y, 1.0)
	match kind:
		"crimson_alert_rim":
			var edge: float = maxf(minf(w, h) * 0.09, 28.0)
			draw_rect(Rect2(0, 0, w, edge), Color(0.43, 0.10, 0.10, 1.0))
			draw_rect(Rect2(0, h - edge, w, edge), Color(0.43, 0.10, 0.10, 1.0))
			draw_rect(Rect2(0, edge, edge, h - edge * 2.0), Color(0.43, 0.10, 0.10, 0.78))
			draw_rect(Rect2(w - edge, edge, edge, h - edge * 2.0), Color(0.43, 0.10, 0.10, 0.78))
		"parents_ambush":
			draw_rect(Rect2(0, 0, w, h), Color("17110f"))
			draw_rect(Rect2(0, h * 0.70, w, h * 0.30), Color("261713"))
			draw_colored_polygon(PackedVector2Array([Vector2(w * 0.18, h * 0.70), Vector2(w * 0.28, h * 0.30), Vector2(w * 0.40, h * 0.70)]), Color("6e1b19"))
			draw_colored_polygon(PackedVector2Array([Vector2(w * 0.62, h * 0.70), Vector2(w * 0.72, h * 0.27), Vector2(w * 0.84, h * 0.70)]), Color("54211c"))
			draw_rect(Rect2(w * 0.43, h * 0.24, w * 0.14, h * 0.46), Color("0e0b09"))
			draw_rect(Rect2(w * 0.34, h * 0.12, w * 0.32, h * 0.13), Color("b88057"))
		"corridor_flee":
			draw_rect(Rect2(0, 0, w, h), Color("10181d"))
			draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w * 0.34, h * 0.24), Vector2(w * 0.34, h * 0.76), Vector2(0, h)]), Color("263b42"))
			draw_colored_polygon(PackedVector2Array([Vector2(w, 0), Vector2(w * 0.66, h * 0.24), Vector2(w * 0.66, h * 0.76), Vector2(w, h)]), Color("342a25"))
			draw_rect(Rect2(w * 0.34, h * 0.24, w * 0.32, h * 0.52), Color("7b2b25"))
			draw_line(Vector2(w * 0.5, h * 0.28), Vector2(w * 0.5, h * 0.72), Color("f4e4c1"), 4.0)
		"father_throw":
			draw_rect(Rect2(0, 0, w, h), Color("1d1513"))
			draw_rect(Rect2(w * 0.08, h * 0.12, w * 0.32, h * 0.76), Color("4e211c"))
			draw_colored_polygon(PackedVector2Array([Vector2(w * 0.50, h * 0.17), Vector2(w * 0.87, h * 0.50), Vector2(w * 0.50, h * 0.83)]), Color("b57a42"))
			draw_line(Vector2(w * 0.25, h * 0.25), Vector2(w * 0.72, h * 0.50), Color("e6c28b"), 9.0)
		"door_intact":
			draw_rect(Rect2(0, 0, w, h), Color("211713"))
			draw_rect(Rect2(w * 0.16, h * 0.10, w * 0.68, h * 0.82), Color("5d3c2a"))
			draw_rect(Rect2(w * 0.23, h * 0.17, w * 0.24, h * 0.29), Color("3e271d"))
			draw_rect(Rect2(w * 0.53, h * 0.17, w * 0.24, h * 0.29), Color("3e271d"))
			draw_rect(Rect2(w * 0.23, h * 0.55, w * 0.24, h * 0.28), Color("3e271d"))
			draw_rect(Rect2(w * 0.53, h * 0.55, w * 0.24, h * 0.28), Color("3e271d"))
			draw_circle(Vector2(w * 0.76, h * 0.53), 12.0, Color("c99a54"))
		"door_cracked_fg":
			var hole: Rect2 = Rect2(w * 0.35, h * 0.30, w * 0.30, h * 0.30)
			var wood: Color = Color("5d3c2a")
			draw_rect(Rect2(w * 0.14, h * 0.07, w * 0.72, hole.position.y - h * 0.07), wood)
			draw_rect(Rect2(w * 0.14, hole.end.y, w * 0.72, h * 0.85 - hole.end.y), wood)
			draw_rect(Rect2(w * 0.14, hole.position.y, hole.position.x - w * 0.14, hole.size.y), wood)
			draw_rect(Rect2(hole.end.x, hole.position.y, w * 0.86 - hole.end.x, hole.size.y), wood)
			draw_polyline(PackedVector2Array([Vector2(hole.position.x, hole.position.y), Vector2(w * 0.29, h * 0.24), Vector2(w * 0.32, h * 0.28)]), Color("d3aa6b"), 5.0)
			draw_polyline(PackedVector2Array([Vector2(hole.end.x, hole.position.y), Vector2(w * 0.71, h * 0.22), Vector2(w * 0.75, h * 0.27)]), Color("d3aa6b"), 5.0)
			draw_polyline(PackedVector2Array([Vector2(hole.position.x, hole.end.y), Vector2(w * 0.28, h * 0.69), Vector2(w * 0.31, h * 0.65)]), Color("d3aa6b"), 5.0)
			draw_polyline(PackedVector2Array([Vector2(hole.end.x, hole.end.y), Vector2(w * 0.72, h * 0.69), Vector2(w * 0.75, h * 0.64)]), Color("d3aa6b"), 5.0)
		"flying_axe_sharp":
			draw_line(Vector2(w * 0.24, h * 0.76), Vector2(w * 0.76, h * 0.24), Color("b88952"), 18.0)
			draw_colored_polygon(PackedVector2Array([Vector2(w * 0.60, h * 0.08), Vector2(w * 0.92, h * 0.34), Vector2(w * 0.64, h * 0.56), Vector2(w * 0.48, h * 0.31)]), Color("d8d2c8"))
			draw_colored_polygon(PackedVector2Array([Vector2(w * 0.61, h * 0.14), Vector2(w * 0.84, h * 0.35), Vector2(w * 0.64, h * 0.49), Vector2(w * 0.54, h * 0.31)]), Color("a9b3b6"))
		"flying_axe_spin_blur":
			draw_arc(Vector2(w * 0.5, h * 0.5), w * 0.30, -1.2, 2.4, 24, Color(0.86, 0.62, 0.34, 0.72), 24.0)
			draw_arc(Vector2(w * 0.5, h * 0.5), w * 0.24, 0.1, 3.5, 20, Color(0.78, 0.82, 0.83, 0.55), 16.0)
			draw_line(Vector2(w * 0.22, h * 0.78), Vector2(w * 0.78, h * 0.22), Color(0.86, 0.66, 0.40, 0.58), 14.0)
		"embedded_axe_blade":
			draw_rect(Rect2(w * 0.44, h * 0.20, w * 0.12, h * 0.62), Color("a87d4c"))
			draw_colored_polygon(PackedVector2Array([Vector2(w * 0.18, h * 0.24), Vector2(w * 0.65, h * 0.14), Vector2(w * 0.78, h * 0.50), Vector2(w * 0.60, h * 0.72), Vector2(w * 0.18, h * 0.58)]), Color("c9c5ba"))
			draw_colored_polygon(PackedVector2Array([Vector2(w * 0.20, h * 0.30), Vector2(w * 0.60, h * 0.22), Vector2(w * 0.68, h * 0.49), Vector2(w * 0.55, h * 0.63), Vector2(w * 0.20, h * 0.52)]), Color("6c7778"))
			draw_line(Vector2(w * 0.20, h * 0.43), Vector2(w * 0.45, h * 0.43), Color("d94a3f"), 5.0)
		"wood_splinters":
			draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0))
			for i: int in range(6):
				var x: float = float(i % 3) * w / 3.0
				var y: float = float(i / 3) * h / 2.0
				draw_colored_polygon(PackedVector2Array([Vector2(x + w * 0.05, y + h * 0.13), Vector2(x + w * 0.27, y + h * 0.04), Vector2(x + w * 0.30, y + h * 0.12), Vector2(x + w * 0.08, y + h * 0.20)]), Color("b17b43"))
		"child_hands":
			draw_rect(Rect2(0, 0, w, h * 0.35), Color(0, 0, 0, 0))
			draw_rect(Rect2(w * 0.23, h * 0.48, w * 0.14, h * 0.52), Color("263a4a"))
			draw_rect(Rect2(w * 0.64, h * 0.48, w * 0.14, h * 0.52), Color("263a4a"))
			draw_circle(Vector2(w * 0.30, h * 0.48), w * 0.055, Color("c9946d"))
			draw_circle(Vector2(w * 0.71, h * 0.48), w * 0.055, Color("c9946d"))
			for i: int in range(5):
				draw_line(Vector2(w * (0.24 + i * 0.028), h * 0.48), Vector2(w * (0.22 + i * 0.03), h * 0.35), Color("c9946d"), 13.0)
				draw_line(Vector2(w * (0.65 + i * 0.028), h * 0.48), Vector2(w * (0.63 + i * 0.03), h * 0.35), Color("c9946d"), 13.0)
		"father_pull_hand":
			draw_colored_polygon(PackedVector2Array([Vector2(w * 0.08, h * 0.78), Vector2(w * 0.62, h * 0.28), Vector2(w * 0.88, h * 0.40), Vector2(w * 0.47, h * 0.82), Vector2(w * 0.25, h * 0.95)]), Color("b77d59"))
			draw_colored_polygon(PackedVector2Array([Vector2(w * 0.54, h * 0.28), Vector2(w * 0.90, h * 0.34), Vector2(w * 0.80, h * 0.52), Vector2(w * 0.50, h * 0.44)]), Color("d3a07b"))
			for i: int in range(4):
				draw_line(Vector2(w * (0.60 + i * 0.07), h * 0.33), Vector2(w * (0.52 + i * 0.07), h * 0.48), Color("63402f"), 5.0)
		"mother_eye_socket":
			draw_rect(Rect2(0, 0, w, h), Color("16100f"))
			draw_colored_polygon(PackedVector2Array([Vector2(w * 0.34, h * 0.55), Vector2(w * 0.40, h * 0.50), Vector2(w * 0.46, h * 0.48), Vector2(w * 0.52, h * 0.47), Vector2(w * 0.58, h * 0.50), Vector2(w * 0.64, h * 0.54), Vector2(w * 0.56, h * 0.57), Vector2(w * 0.46, h * 0.58)]), Color("6b201d"))
			draw_polyline(PackedVector2Array([Vector2(w * 0.32, h * 0.56), Vector2(w * 0.38, h * 0.49), Vector2(w * 0.46, h * 0.46), Vector2(w * 0.54, h * 0.46), Vector2(w * 0.62, h * 0.50), Vector2(w * 0.67, h * 0.55)]), Color("c28a6d"), 8.0)
		"mother_eye_pupil":
			draw_circle(Vector2(w * 0.5, h * 0.5), w * 0.43, Color("9b5c3c"))
			draw_circle(Vector2(w * 0.5, h * 0.5), w * 0.29, Color("0e0b09"))
			draw_circle(Vector2(w * 0.42, h * 0.40), w * 0.075, Color(0.95, 0.90, 0.80, 0.72))
		_:
			draw_rect(Rect2(0, 0, w, h), Color("211713"))
			draw_rect(Rect2(w * 0.08, h * 0.08, w * 0.84, h * 0.84), Color("6e1b19"))
