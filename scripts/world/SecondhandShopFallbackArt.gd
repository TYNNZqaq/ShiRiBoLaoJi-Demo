extends Node2D
## In-memory fallbacks; never writes or reimports any legacy artwork.

static var _backgrounds: Dictionary = {}

var kind: String = "sign"
var night: bool = false


static func load_texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path, "Texture2D"):
		return null
	return load(path) as Texture2D


static func background(is_night: bool) -> Texture2D:
	if _backgrounds.has(is_night):
		return _backgrounds[is_night]
	var image: Image = Image.create(3024, 1296, false, Image.FORMAT_RGBA8)
	var shade: Color = Color(0.38, 0.46, 0.62) if is_night else Color.WHITE
	image.fill(Color("9a927f") * shade)
	image.fill_rect(Rect2i(180, 28, 2664, 246), Color("dac797") * shade)
	image.fill_rect(Rect2i(200, 52, 2624, 8), Color("415041") * shade)
	image.fill_rect(Rect2i(200, 246, 2624, 8), Color("415041") * shade)
	image.fill_rect(Rect2i(420, 300, 2180, 904), Color("302a24") * shade)
	for column: int in range(5):
		var x: int = 450 + column * 424
		image.fill_rect(Rect2i(x, 320, 16, 850), Color("72523a") * shade)
		for row: int in range(4):
			var y: int = 350 + row * 202
			image.fill_rect(Rect2i(x, y + 150, 424, 20), Color("896342") * shade)
			for item: int in range(3):
				var item_color: Color = Color("726f5c") if item % 2 == 0 else Color("a38d65")
				image.fill_rect(Rect2i(x + 36 + item * 122, y + 42, 92, 108), item_color * shade)
				image.fill_rect(Rect2i(x + 44 + item * 122, y + 54, 76, 66), Color("333d3a") * shade)
	image.fill_rect(Rect2i(1180, 762, 820, 318), Color("78563a") * shade)
	image.fill_rect(Rect2i(1200, 790, 780, 252), Color("526264") * shade)
	image.fill_rect(Rect2i(1578, 790, 16, 252), Color("947751") * shade)
	image.fill_rect(Rect2i(1180, 762, 820, 14), Color("af8d5b") * shade)
	image.fill_rect(Rect2i(0, 1204, 3024, 92), Color("747b7b") * shade)
	for x: int in range(0, 3024, 210):
		image.fill_rect(Rect2i(x, 1204, 2, 92), Color("525d60") * shade)
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_backgrounds[is_night] = texture
	return texture


static func shopkeeper_sheet(bust_path: String) -> Texture2D:
	var sheet: Image = Image.create(1024, 512, false, Image.FORMAT_RGBA8)
	sheet.fill(Color.TRANSPARENT)
	var texture: Texture2D = load_texture(bust_path)
	if texture != null:
		var source: Image = texture.get_image()
		var bounds: Rect2i = source.get_used_rect()
		if bounds.has_area():
			source = source.get_region(bounds)
			for frame: int in range(4):
				var pose: Image = source.duplicate() as Image
				var height: int = 270 + (1 if frame == 1 else (-1 if frame == 3 else 0))
				var width: int = mini(232, roundi(float(source.get_width()) * height / source.get_height()))
				pose.resize(width, height, Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(pose, Rect2i(Vector2i.ZERO, pose.get_size()), Vector2i(frame * 256 + roundi((256 - width) * 0.5), 493 - height))
	return ImageTexture.create_from_image(sheet)


static func showcase(sold: bool) -> Texture2D:
	var image: Image = Image.create(640, 320, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	image.fill_rect(Rect2i(26, 266, 588, 34), Color("73523a"))
	image.fill_rect(Rect2i(40, 250, 560, 18), Color("ad8758"))
	image.fill_rect(Rect2i(374, 82, 234, 164), Color("c6ab78"))
	if not sold:
		var icon: Texture2D = load_texture("res://assets/ui/items_formal/item_cassette_player.png")
		if icon != null:
			var prop: Image = icon.get_image()
			prop.resize(320, 232, Image.INTERPOLATE_LANCZOS)
			image.blend_rect(prop, Rect2i(Vector2i.ZERO, prop.get_size()), Vector2i(30, 20))
	return ImageTexture.create_from_image(image)


func _draw() -> void:
	var font: Font = UIManager.get_dialogue_font()
	if font == null:
		return
	if kind == "sign":
		var color: Color = Color("d4c6a5") if night else Color("354336")
		var title: String = String(GameConfig.get_section("secondhand_shop").get("shop_name", "日升二手商店"))
		draw_string(font, Vector2(980, 192), title, HORIZONTAL_ALIGNMENT_CENTER, 1060, 108, color)
	else:
		var title: String = "已售出" if kind == "sold" else "%.2f 元" % GameConfig.get_tape_target_price()
		draw_string(font, Vector2(64, 18), title, HORIZONTAL_ALIGNMENT_CENTER, 218, 36, Color("873b2e"))
