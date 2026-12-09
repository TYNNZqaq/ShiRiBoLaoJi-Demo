extends RefCounted
## Shared, in-memory textures. Never exports or changes source art.

static var _cache: Dictionary = {}


static func texture(kind: String) -> Texture2D:
	if _cache.has(kind):
		return _cache[kind]
	var result: Texture2D
	if kind == "dappled_leaf_mask":
		var noise: FastNoiseLite = FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.seed = 1701
		noise.frequency = 0.025
		var leaf: NoiseTexture2D = NoiseTexture2D.new()
		leaf.width = 512
		leaf.height = 256
		leaf.noise = noise
		leaf.seamless = true
		result = leaf
	else:
		var tex: GradientTexture2D = GradientTexture2D.new()
		var grad: Gradient = Gradient.new()
		grad.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		tex.gradient = grad
		tex.width = 128
		tex.height = 128
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.98)
		if kind == "sunbeam_wedge":
			# Alpha wedge, soft across its width and tapered downwards.
			var image: Image = Image.create(128, 256, false, Image.FORMAT_RGBA8)
			for y: int in range(256):
				var v: float = float(y) / 255.0
				for x: int in range(128):
					var u: float = absf(float(x) / 127.0 - 0.5)
					var edge: float = 1.0 - smoothstep(0.0, lerpf(0.48, 0.16, v), u)
					image.set_pixel(x, y, Color(1, 1, 1, edge * sin(v * PI)))
			result = ImageTexture.create_from_image(image)
		else:
			if kind == "rain_streak":
				tex.width = 8
				tex.height = 64
			elif kind == "dust_mote":
				tex.width = 16
				tex.height = 16
			elif kind == "vignette":
				grad.colors = PackedColorArray([Color(0.055, 0.045, 0.035, 0), Color(0.055, 0.045, 0.035, 0.35)])
			result = tex
	_cache[kind] = result
	return result


static func make_tape_line(police: bool, a: Vector2, b: Vector2) -> Line2D:
	var line: Line2D = Line2D.new()
	line.width = 14.0
	line.points = PackedVector2Array([a, b])
	var stripes: GradientTexture1D = GradientTexture1D.new()
	stripes.width = 32
	var gradient: Gradient = Gradient.new()
	gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var light: Color = Color("2f5d9e") if police else Color("e8b923")
	var dark: Color = Color("f4f4f4") if police else Color("1b1714")
	gradient.colors = PackedColorArray([light, dark, light])
	stripes.gradient = gradient
	line.texture = stripes
	line.texture_mode = Line2D.LINE_TEXTURE_TILE
	line.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	return line
