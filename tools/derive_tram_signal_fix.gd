extends SceneTree
## Deterministic derivation of non-destructive TramCrossing right-signal fix overlays.
## Reads locked basemaps (lightrail_day/night.png) without modifying them and writes:
##   res://assets/scenes/states/derived/tram_right_signal_fix_day.png
##   res://assets/scenes/states/derived/tram_right_signal_fix_night.png

const DAY_SRC: String = "res://assets/scenes/lightrail_day.png"
const NIGHT_SRC: String = "res://assets/scenes/lightrail_night.png"
const OUT_DIR: String = "res://assets/scenes/states/derived"
const PATCH_RECT: Rect2i = Rect2i(2448, 592, 128, 84)


func _init() -> void:
	call_deferred("_run")


func _hash01(x: int, y: int) -> float:
	var n: float = sin(float(x) * 12.9898 + float(y) * 78.233) * 43758.5453
	return n - floorf(n)


func _sample_avg_col(img: Image, x0: int, x1: int, y: int) -> Color:
	var r: float = 0.0
	var g: float = 0.0
	var b: float = 0.0
	var count: float = 0.0
	var yc: int = clampi(y, 0, img.get_height() - 1)
	for x: int in range(clampi(x0, 0, img.get_width() - 1), clampi(x1, 0, img.get_width() - 1) + 1):
		var c: Color = img.get_pixel(x, yc)
		r += c.r
		g += c.g
		b += c.b
		count += 1.0
	return Color(r / count, g / count, b / count, 1.0) if count > 0.0 else Color.BLACK


func _in_front_housing(x: float, y: float) -> float:
	# Clean front upper signal housing ellipse (left edge at x=2508 on equator, matching lower housing).
	var dx: float = (x - 2536.0) / 27.5
	var dy: float = (y - 629.5) / 32.5
	return sqrt(dx * dx + dy * dy)


func _in_artifact_mask(x: float, y: float, is_night: bool) -> float:
	var front_d: float = _in_front_housing(x, y)
	if front_d <= 0.985:
		return 0.0
	var left_dx: float = maxf(0.0, 2492.0 - x) / (34.0 if is_night else 29.0)
	var dy: float = (y - 631.0) / 33.5
	var art_d: float = sqrt(left_dx * left_dx + dy * dy)
	var y_guard: float = smoothstep(596.0, 598.5, y) * (1.0 - smoothstep(661.5, 665.5, y))
	var front_fade: float = smoothstep(0.99, 1.015, front_d)
	var outer_fade: float = 1.0 - smoothstep(0.86, 1.02, art_d)
	return clampf(front_fade * outer_fade * y_guard, 0.0, 1.0)


func _reconstruct_bg_pixel(src: Image, x: int, y: int, is_night: bool) -> Color:
	var grain: float = (_hash01(x, y) - 0.5) * (0.009 if is_night else 0.018)
	var out_col: Color
	var ac_right_x: int = 2492 if is_night else 2501
	var fan_right_x: int = 2483 if is_night else 2494
	var fan_cx: float = 2468.5 if is_night else 2476.0
	var fan_left_min: int = 2459 if is_night else 2461
	var fan_left_max: int = 2467 if is_night else 2475
	if y <= 633:
		if x <= fan_right_x:
			# Mirror intact upper-left fan quadrant around actual fan center.
			var mx: int = clampi(roundi(fan_cx - absf(float(x) - fan_cx)), fan_left_min, fan_left_max)
			var my: int = clampi(roundi(613.0 - absf(float(y) - 613.0)), 598, 613)
			var fan_col: Color = src.get_pixel(mx, my)
			if is_night:
				# Suppress any red bleed picked up near the artifact edge.
				var lum: float = fan_col.r * 0.299 + fan_col.g * 0.587 + fan_col.b * 0.114
				fan_col = fan_col.lerp(Color(lum * 0.82, lum * 0.96, lum * 1.15, 1.0), 0.70)
			var v_shade: float = lerpf(1.0, 0.84 if is_night else 0.80, smoothstep(608.0, 633.0, float(y)))
			out_col = Color(fan_col.r * v_shade, fan_col.g * v_shade, fan_col.b * v_shade, 1.0)
		elif x <= ac_right_x:
			var c_x0: int = 2485 if is_night else 2496
			var c_x1: int = 2490 if is_night else 2500
			var base_plate: Color = _sample_avg_col(src, c_x0, c_x1, 599)
			var v_shade: float = lerpf(1.0, 0.72 if is_night else 0.68, smoothstep(599.0, 633.0, float(y)))
			var right_edge: float = lerpf(1.0, 0.78, smoothstep(float(ac_right_x - 3), float(ac_right_x), float(x)))
			out_col = Color(base_plate.r * v_shade * right_edge, base_plate.g * v_shade * right_edge, base_plate.b * v_shade * right_edge, 1.0)
		else:
			var right_wall: Color = _sample_avg_col(src, 2567, 2574, y)
			var top_wall: Color = _sample_avg_col(src, ac_right_x + 2, 2509, 598)
			out_col = top_wall.lerp(right_wall, smoothstep(598.0, 612.0, float(y)))
	elif y <= 646:
		var left_beam: Color = _sample_avg_col(src, 2448, 2456, y)
		var right_beam: Color = _sample_avg_col(src, 2566, 2574, y)
		out_col = left_beam.lerp(right_beam, smoothstep(2454.0, 2478.0, float(x)))
		if y == 634 and x <= ac_right_x:
			out_col = Color(out_col.r * 0.55, out_col.g * 0.55, out_col.b * 0.55, 1.0)
	else:
		var left_dark: Color = _sample_avg_col(src, 2448, 2458, y)
		var right_dark: Color = _sample_avg_col(src, 2566, 2574, y)
		out_col = left_dark.lerp(right_dark, 0.5)
	return Color(
		clampf(out_col.r + grain, 0.0, 1.0),
		clampf(out_col.g + grain, 0.0, 1.0),
		clampf(out_col.b + grain, 0.0, 1.0),
		1.0
	)


func _build_patch(src: Image, is_night: bool) -> Image:
	var patch: Image = Image.create(PATCH_RECT.size.x, PATCH_RECT.size.y, false, Image.FORMAT_RGBA8)
	patch.fill(Color.TRANSPARENT)

	# 1. Reconstruct occluded AC + wall behind the protruding duplicate red lamp.
	for ly: int in range(PATCH_RECT.size.y):
		var wy: int = PATCH_RECT.position.y + ly
		for lx: int in range(PATCH_RECT.size.x):
			var wx: int = PATCH_RECT.position.x + lx
			var mask: float = _in_artifact_mask(float(wx), float(wy), is_night)
			if mask <= 0.005:
				continue
			var bg: Color = _reconstruct_bg_pixel(src, wx, wy, is_night)
			var orig: Color = src.get_pixel(wx, wy)
			var out_c: Color = orig.lerp(bg, mask)
			out_c.a = mask
			patch.set_pixel(lx, ly, out_c)

	# 2. Clean the left flange crescent of the front signal housing where the duplicate red circle overlapped.
	var rim_col: Color = _sample_avg_col(src, 2553, 2558, 629) if is_night else _sample_avg_col(src, 2514, 2517, 629)
	for ly: int in range(PATCH_RECT.size.y):
		var wy: int = PATCH_RECT.position.y + ly
		for lx: int in range(PATCH_RECT.size.x):
			var wx: int = PATCH_RECT.position.x + lx
			if float(wx) >= 2520.0:
				continue
			var lens_dist: float = Vector2(float(wx) - 2533.5, float(wy) - 630.5).length()
			if lens_dist <= 19.5:
				continue
			var fd: float = _in_front_housing(float(wx), float(wy))
			if fd > 1.02:
				continue
			var orig: Color = src.get_pixel(wx, wy)
			var redness: float = orig.r - maxf(orig.g, orig.b)
			var rim_w: float = 1.0 - smoothstep(0.99, 1.02, fd) if fd >= 0.93 else 0.0
			var cover_w: float = maxf(rim_w, smoothstep(0.015, 0.06, redness) * (1.0 - smoothstep(0.99, 1.02, fd)))
			if cover_w > 0.01:
				var grain: float = (_hash01(wx, wy) - 0.5) * 0.008
				var housing_c: Color = Color(
					clampf(rim_col.r + grain, 0.0, 1.0),
					clampf(rim_col.g + grain, 0.0, 1.0),
					clampf(rim_col.b + grain, 0.0, 1.0),
					1.0
				)
				var prev: Color = patch.get_pixel(lx, ly)
				var base_c: Color = prev if prev.a > 0.1 else orig
				var blended: Color = base_c.lerp(housing_c, cover_w)
				blended.a = maxf(prev.a, cover_w)
				patch.set_pixel(lx, ly, blended)

	# 3. On night basemap, illuminate the front upper signal lens (center 2533.5, 630.5, r=18.2).
	if is_night:
		var dst_cx: float = 2533.5
		var dst_cy: float = 630.5
		var dst_r: float = 18.2
		var src_cx: float = 658.0
		var src_cy: float = 701.0
		var src_r: float = 20.5
		for ly: int in range(PATCH_RECT.size.y):
			var wy: int = PATCH_RECT.position.y + ly
			for lx: int in range(PATCH_RECT.size.x):
				var wx: int = PATCH_RECT.position.x + lx
				var dx: float = float(wx) - dst_cx
				var dy: float = float(wy) - dst_cy
				var d: float = sqrt(dx * dx + dy * dy) / dst_r
				if d > 1.03:
					continue
				var visor_line: float = 625.0 - 0.14 * dx + 0.020 * dx * dx
				var visor_open: float = smoothstep(-5.0, 9.5, float(wy) - visor_line)
				var sx: int = clampi(roundi(src_cx + (dx / dst_r) * src_r), 0, src.get_width() - 1)
				var sy: int = clampi(roundi(src_cy + (dy / dst_r) * src_r), 0, src.get_height() - 1)
				var lit_sample: Color = src.get_pixel(sx, sy)
				lit_sample = Color(
					clampf(lit_sample.r * 0.95, 0.0, 1.0),
					clampf(lit_sample.g * 0.68, 0.0, 1.0),
					clampf(lit_sample.b * 0.56, 0.0, 1.0),
					1.0
				)
				var orig_dark: Color = src.get_pixel(wx, wy)
				var shaded_red: Color = orig_dark.lerp(lit_sample, clampf(0.06 + 0.94 * visor_open, 0.0, 1.0))
				var lens_mask: float = (1.0 - smoothstep(0.84, 1.02, d)) * clampf(0.10 + 0.90 * visor_open, 0.0, 1.0)
				var final_col: Color = orig_dark.lerp(shaded_red, lens_mask)
				final_col.a = clampf(lens_mask, 0.0, 1.0)
				if final_col.a > 0.01:
					patch.set_pixel(lx, ly, final_col)

	return patch


func _run() -> void:
	if DirAccess.make_dir_recursive_absolute(OUT_DIR) != OK:
		push_error("Cannot create derived directory: " + OUT_DIR)
		quit(1)
		return
	var day_src: Image = Image.new()
	var night_src: Image = Image.new()
	if day_src.load_png_from_buffer(FileAccess.get_file_as_bytes(DAY_SRC)) != OK:
		push_error("Failed to load " + DAY_SRC)
		quit(1)
		return
	if night_src.load_png_from_buffer(FileAccess.get_file_as_bytes(NIGHT_SRC)) != OK:
		push_error("Failed to load " + NIGHT_SRC)
		quit(1)
		return

	var day_patch: Image = _build_patch(day_src, false)
	var night_patch: Image = _build_patch(night_src, true)
	var day_out: String = OUT_DIR + "/tram_right_signal_fix_day.png"
	var night_out: String = OUT_DIR + "/tram_right_signal_fix_night.png"
	if day_patch.save_png(day_out) != OK or night_patch.save_png(night_out) != OK:
		push_error("Failed to write derived signal fix PNGs")
		quit(1)
		return
	print("[DERIVE] Saved ", day_out, " sha256=", FileAccess.get_sha256(day_out))
	print("[DERIVE] Saved ", night_out, " sha256=", FileAccess.get_sha256(night_out))
	quit(0)
