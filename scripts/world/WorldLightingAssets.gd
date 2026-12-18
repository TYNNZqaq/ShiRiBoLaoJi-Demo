extends RefCounted
const SIZES = {"dust_particle":Vector2i(32,32),"fluff_particle":Vector2i(32,16),"moth_sprite":Vector2i(64,32),"spark_streak":Vector2i(16,64)}
var textures := {}
var external := {}

func reload(paths: Dictionary) -> void:
	for key in SIZES:
		var path: String = paths.get(key,"")
		var img: Image
		if path.begins_with("res://") and ResourceLoader.exists(path,"Texture2D"):
			var tex := load(path) as Texture2D
			if tex: img = tex.get_image()
		elif path.begins_with("res://tests/.runtime/") and FileAccess.file_exists(path):
			img = Image.load_from_file(ProjectSettings.globalize_path(path))
		if img and img.is_compressed() and img.decompress()!=OK:
			img = null
		if img and img.get_format() in [Image.FORMAT_LA8,Image.FORMAT_RGBA4444,Image.FORMAT_RGBAF,Image.FORMAT_RGBAH]:
			img.convert(Image.FORMAT_RGBA8)
		external[key] = img != null and img.get_size()==SIZES[key] and img.get_format()==Image.FORMAT_RGBA8
		textures[key] = ImageTexture.create_from_image(img if external[key] else _fallback(key,SIZES[key]))

func _fallback(key: String, size: Vector2i) -> Image:
	var img := Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var p := (Vector2(x,y)+Vector2.ONE*0.5)/Vector2(size)*2.0-Vector2.ONE
			var a := exp(-5.5*p.length_squared())
			if key=="fluff_particle":
				a = exp(-3*p.x*p.x-17*pow(p.y-0.18*sin(p.x*4),2))
			elif key=="moth_sprite":
				p.x = fposmod(p.x*2.0+1,2)-1
				var v := Vector2(0.68,-0.68 if x<32 else -0.14)
				var q := Vector2(absf(p.x),p.y-0.22)
				var t := clampf(q.dot(v)/v.length_squared(),0,1)
				a = 1-smoothstep(0.055,0.13+0.14*t,(q-v*t).length())
			elif key=="spark_streak":
				a = exp(-9*p.x*p.x)*pow((1-p.y)*0.5,2)
			img.set_pixel(x,y,Color(1,1,1,a))
	return img
