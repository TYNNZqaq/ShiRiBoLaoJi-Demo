extends Control
## Static, deterministic paint layers; timeline transforms are owned by LoopEndOverlay.

var kind: String = "desk"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.5
	var ink: Color = Color("762c29")
	match kind:
		"desk":
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.095, 0.075, 0.058))
			for index: int in range(38):
				var y: float = size.y * float(index) / 38.0
				draw_line(Vector2(0, y), Vector2(size.x, y + sin(index * 2.1) * 7.0), Color(0.13, 0.10, 0.075, 0.35), 1.0)
			for index: int in range(22):
				var inset: float = float(index) * 5.0
				var shade: Color = Color(0.055, 0.043, 0.035, 0.045)
				draw_rect(Rect2(inset, inset, size.x - inset * 2.0, size.y - inset * 2.0), shade, false, 16.0)
		"glow", "shadow":
			for index: int in range(32, 0, -1):
				var fraction: float = float(index) / 32.0
				var color: Color = Color(0.85, 0.61, 0.32, 0.012) if kind == "glow" else Color(0.09, 0.045, 0.025, 0.035)
				_ellipse(center, size * 0.5 * fraction, color)
		"dust":
			for index: int in range(28):
				var angle: float = TAU * float(index) / 28.0
				var point: Vector2 = center + Vector2(cos(angle), sin(angle)) * radius * (0.71 + sin(index * 3.7) * 0.05)
				draw_circle(point, 1.2 + float(index % 3), Color(0.46, 0.17, 0.15, 0.65))
		"seal_frame":
			for ring: int in range(2):
				var ring_radius: float = radius * (0.82 if ring == 0 else 0.74)
				for quarter: int in range(4):
					var start: float = float(quarter) * PI * 0.5 + 0.025
					draw_arc(center, ring_radius, start, start + PI * 0.5 - 0.055, 48, ink, 10.0 if ring == 0 else 3.0, true)
		"seal_core":
			draw_rect(Rect2(size * Vector2(0.08, 0.35), size * Vector2(0.84, 0.48)), ink, false, 3.0)
			for x: float in [0.28, 0.72]:
				draw_arc(size * Vector2(x, 0.59), radius * 0.24, 0.0, TAU, 40, ink, 3.0, true)
			var bird: PackedVector2Array = PackedVector2Array([size * Vector2(0.30, 0.28), size * Vector2(0.17, 0.31), size * Vector2(0.33, 0.20), size * Vector2(0.44, 0.21), size * Vector2(0.63, 0.47), size * Vector2(0.87, 0.79), size * Vector2(0.59, 0.63), size * Vector2(0.39, 0.51)])
			draw_colored_polygon(bird, ink)
			draw_line(size * Vector2(0.24, 0.56), size * Vector2(0.13, 0.93), ink, 2.0)
		"body":
			# Orthographic top view: the circular contact footprint shares the paper seal's center.
			draw_circle(center, radius * 0.825, Color("301b15"))
			draw_circle(center, radius * 0.79, Color("593126"))
			for index: int in range(-8, 9):
				var offset: float = float(index) * radius * 0.085
				var half_chord: float = sqrt(maxf(0.0, pow(radius * 0.76, 2.0) - offset * offset))
				draw_line(center + Vector2(-half_chord, offset), center + Vector2(half_chord, offset), Color(0.19, 0.095, 0.055, 0.24), 1.2, true)
			draw_circle(center, radius * 0.40, Color("473124"))
			draw_circle(center, radius * 0.36, Color("9b7a42"))
			draw_circle(center, radius * 0.29, Color("3d1e16"))
			draw_arc(center, radius * 0.255, 3.4, 5.6, 48, Color("734636"), 3.0, true)
		"milk":
			draw_rect(Rect2(size * 0.22, size * Vector2(0.56, 0.64)), Color(0.85, 0.86, 0.82, 0.35), false, 3.0)
			draw_rect(Rect2(size * Vector2(0.24, 0.66), size * Vector2(0.52, 0.18)), Color("efe6d5"))


func _ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(64):
		var angle: float = TAU * float(index) / 64.0
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(points, color)
