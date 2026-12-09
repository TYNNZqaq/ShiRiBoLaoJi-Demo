extends SceneTree
## Offline, lossless same-source HUD derivation. Run with Godot --headless -s this script.

const SOURCE: String = "res://assets/ui/widgets/hud_progress_bar.png"
const SOURCE_TRACK: Rect2i = Rect2i(74, 34, 814, 60)
const EMPTY_PATH: String = "res://assets/ui/widgets/hud_progress_bar_empty.png"
const FILL_PATH: String = "res://assets/ui/widgets/hud_progress_bar_fill.png"


func _init() -> void:
	call_deferred("_derive")


func _derive() -> void:
	var source: Image = Image.new()
	var source_error: Error = source.load_png_from_buffer(FileAccess.get_file_as_bytes(SOURCE))
	if source_error != OK or source.get_size() != Vector2i(946, 141):
		push_error("HUD source must be the original 946x141 PNG")
		quit(1)
		return
	source.convert(Image.FORMAT_RGBA8)
	var empty: Image = source.duplicate() as Image
	var fill: Image = source.get_region(SOURCE_TRACK)
	var dark: Color = Color("1b1410")
	var light: Color = Color("281e18")
	for y: int in range(SOURCE_TRACK.size.y):
		for x: int in range(SOURCE_TRACK.size.x):
			var point: Vector2i = SOURCE_TRACK.position + Vector2i(x, y)
			var original: Color = source.get_pixelv(point)
			var grain: float = clampf((original.r + original.g + original.b) / 1.4, 0.0, 1.0)
			var edge_distance: float = float(mini(mini(x, SOURCE_TRACK.size.x - 1 - x), mini(y, SOURCE_TRACK.size.y - 1 - y)))
			var inset_shadow: float = smoothstep(0.0, 5.0, edge_distance)
			var color: Color = dark.lerp(light, (0.12 + grain * 0.88) * inset_shadow)
			color.a = original.a
			empty.set_pixelv(point, color)
	if empty.save_png(EMPTY_PATH) != OK or fill.save_png(FILL_PATH) != OK:
		push_error("Cannot save derived HUD PNGs")
		quit(1)
		return
	# Record the real source ruler columns for calibration, without altering the baked brass artwork.
	var columns: Array[int] = []
	var previous: bool = false
	for x: int in range(60, 820):
		var brass: bool = false
		for y: int in range(123, 129):
			var color: Color = source.get_pixel(x, y)
			if color.a > 0.3:
				brass = true
				break
		if brass and not previous and (columns.is_empty() or x - columns[-1] > 5):
			columns.append(x)
		previous = brass
	DirAccess.make_dir_recursive_absolute("res://tests/.runtime")
	var ruler: Image = source.get_region(Rect2i(55, 106, 851, 35))
	ruler.resize(1702, 70, Image.INTERPOLATE_NEAREST)
	ruler.save_png("res://tests/.runtime/money_hud_source_ruler.png")
	var report: Dictionary = {
		"source": SOURCE, "source_sha256": FileAccess.get_sha256(SOURCE),
		"track_rect": [74, 34, 814, 60], "ruler_columns": columns,
		"empty": EMPTY_PATH, "empty_sha256": FileAccess.get_sha256(EMPTY_PATH),
		"fill": FILL_PATH, "fill_sha256": FileAccess.get_sha256(FILL_PATH),
	}
	var file: FileAccess = FileAccess.open("res://tests/.runtime/money_hud_art_probe.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  "))
	file.close()
	print("[HUD ART] Original frame, brass ruler and alpha preserved; slot recolored only inside (74,34,814,60)")
	print("[HUD ART] Ruler columns: ", columns)
	print("[HUD ART] Empty 946x141 RGBA8; original fill crop 814x60 RGBA8")
	quit(0)
