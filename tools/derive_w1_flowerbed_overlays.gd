extends SceneTree
## Deterministic offline derivation. Only the four new derived PNGs are written.

const OUTPUT_DIR: String = "res://assets/scenes/states/derived"


func _init() -> void:
	call_deferred("_derive")


static func derive_corner(source: Image, night: bool) -> Image:
	var image: Image = source.duplicate() as Image
	image.convert(Image.FORMAT_RGBA8)
	if image.get_size() != Vector2i(520, 420):
		image.resize(520, 420, Image.INTERPOLATE_LANCZOS)
	for y: int in range(420):
		for x: int in range(520):
			var c: Color = image.get_pixel(x, y)
			# Follow the diagonal mortar seam instead of making a vertical cut.
			var seam_x: float = lerpf(318.0, 305.0, smoothstep(215.0, 370.0, float(y)))
			var corner: float = smoothstep(seam_x, seam_x + 45.0, float(x)) * smoothstep(205.0, 225.0, float(y))
			var stake: float = smoothstep(378.0, 387.0, float(x)) * (1.0 - smoothstep(433.0, 442.0, float(x)))
			stake *= smoothstep(45.0, 60.0, float(y)) * (1.0 - smoothstep(208.0, 225.0, float(y)))
			var mask: float = maxf(corner, stake)
			if y < 305:
				var stair_edge: float = clampf(425.0 + (float(y) - 260.0) * 0.08, 420.0, 430.0)
				mask *= 1.0 - smoothstep(stair_edge, 456.0, float(x))
			c.a *= mask
			if c.a < 0.02:
				c = Color.TRANSPARENT
			elif night:
				var luminance: float = c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
				var attenuation: float = 1.0 - smoothstep(0.32, 0.7, luminance) * 0.16
				c = Color(c.r * attenuation, c.g * attenuation, c.b * attenuation, c.a)
			elif y >= 215:
				c = Color(minf(c.r * 1.06, 1.0), c.g * 0.99, c.b * 0.82, c.a)
			image.set_pixel(x, y, c)
	return image


func _derive() -> void:
	if DirAccess.make_dir_recursive_absolute(OUTPUT_DIR) != OK:
		push_error("Cannot create W1 derived directory")
		quit(1)
		return
	for state: String in ["damaged", "rain_washed"]:
		for period: String in ["day", "night"]:
			var path: String = "res://assets/scenes/states/flowerbed_state_%s_%s.png" % [state, period]
			var source_sha: String = FileAccess.get_sha256(path)
			var source: Image = Image.new()
			if source.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK or source.get_size() != Vector2i(520,420):
				push_error("W1 source must be the read-only 520x420 PNG: " + path)
				quit(1)
				return
			var result: Image = derive_corner(source, period == "night")
			var output: String = OUTPUT_DIR + "/flowerbed_corner_%s_%s.png" % [state, period]
			if result.save_png(output) != OK or FileAccess.get_sha256(path) != source_sha:
				push_error("W1 derivation failed or source changed: " + path)
				quit(1)
				return
			print("[W1 DERIVE] %s used_rect=%s sha256=%s" % [output, result.get_used_rect(), FileAccess.get_sha256(output)])
	quit(0)
