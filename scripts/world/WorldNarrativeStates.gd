extends Node

const FALLBACK: Script = preload("res://scripts/world/WorldFallbackTextures.gd")
const FLOWER_DERIVER: Script = preload("res://tools/derive_w1_flowerbed_overlays.gd")
var world: Node2D
var layer: Node2D
var definitions: Dictionary = {}


func build(target: Node2D, parent: Node2D, config: Dictionary) -> void:
	world = target
	layer = parent
	definitions = config.get("narrative_states", {})


func resolve_state(definition: Dictionary) -> String:
	for rule: Dictionary in definition.get("rules", []):
		if TimeSystem.current_day < int(rule.get("day_min", 1)) or TimeSystem.current_day > int(rule.get("day_max", 10)):
			continue
		if rule.has("flag_true") and not bool(LoopSaveManager.get_flag(String(rule["flag_true"]), false)):
			continue
		return String(rule.get("state", ""))
	return ""


func load_state_texture(path: String, day_fallback: String = "") -> Dictionary:
	if not path.is_empty() and ResourceLoader.exists(path):
		return {"texture": load(path) as Texture2D, "asset_mode": "formal"}
	if not day_fallback.is_empty() and ResourceLoader.exists(day_fallback):
		return {"texture": load(day_fallback) as Texture2D, "asset_mode": "day_fallback"}
	return {"texture": null, "asset_mode": "missing"}


func refresh(grade: Color = Color.WHITE) -> void:
	for child: Node in layer.get_children():
		layer.remove_child(child)
		child.queue_free()
	var names: Dictionary = {"flowerbed": "FlowerbedState", "tram_seal": "TramSealState", "monitor": "MonitorState"}
	for key: String in definitions:
		var def: Dictionary = definitions[key]
		if String(def.get("world_kind", "")) != String(world.get("world_kind")):
			continue
		var state: String = resolve_state(def)
		if state.is_empty():
			continue
		var night: bool = TimeSystem.is_night_slot()
		if key == "flowerbed" and state == "intact":
			var intact: Node2D = Node2D.new()
			intact.name = "FlowerbedState"
			intact.set_meta("state", state)
			intact.set_meta("asset_mode", "base_map_preserved")
			layer.add_child(intact)
			continue
		var pattern: String = String(def.get("texture", ""))
		if pattern.is_empty():
			continue
		var path: String = pattern % [state, "night" if night else "day"]
		var day_path: String = pattern % [state, "day"] if key == "tram_seal" and night else ""
		var asset: Dictionary = load_state_texture(path, day_path)
		if key == "flowerbed":
			var derived: String = String(def.get("derived_texture", ""))
			var corner: Dictionary = load_state_texture(derived % [state, "night" if night else "day"] if not derived.is_empty() else "")
			if corner["texture"] != null:
				asset = corner
				asset["asset_mode"] = "derived_corner"
			elif asset["texture"] != null:
				# Same mask as offline generation; no resource or source PNG is written.
				asset["texture"] = ImageTexture.create_from_image(FLOWER_DERIVER.derive_corner(asset["texture"].get_image(), night))
				asset["asset_mode"] = "runtime_corner"
		if asset["texture"] != null:
			if key == "tram_seal":
				_build_tram(def, state, asset, grade, night)
				continue
			var sprite: Sprite2D = Sprite2D.new()
			sprite.name = names[key]
			sprite.centered = false
			sprite.texture = asset["texture"]
			var rect: Array = def["display_rect"]
			sprite.position = Vector2(float(rect[0]), float(rect[1]))
			sprite.scale = Vector2(float(rect[2]), float(rect[3])) / sprite.texture.get_size()
			sprite.modulate = Color.WHITE if night else grade
			if asset["asset_mode"] == "day_fallback":
				sprite.modulate = Color(0.76, 0.83, 0.96)
			sprite.set_meta("state", state)
			sprite.set_meta("asset_mode", asset["asset_mode"])
			layer.add_child(sprite)
			if key == "flowerbed":
				sprite.set_meta("source_texture", path)
				_contact_shadow(sprite, Vector2(395,361), Vector2(112,16), 0.38)
			elif key == "monitor":
				_contact_shadow(sprite, Vector2(80,101.0 / sprite.scale.y), Vector2(96,12) / sprite.scale, 0.5)
		elif key == "tram_seal":
			var tape: Node2D = Node2D.new()
			tape.name = "TramSealTape"
			tape.set_meta("state", state)
			tape.set_meta("asset_mode", "procedural_tape")
			tape.modulate = Color(0.76, 0.83, 0.96) if night else grade
			layer.add_child(tape)
			var xs: Array = def.get("fallback_tape_x", [1050, 2330])
			for y: Variant in def.get("fallback_tape_y", [930, 975]):
				tape.add_child(FALLBACK.make_tape_line(state == "police_d10", Vector2(float(xs[0]), float(y)), Vector2(float(xs[1]), float(y))))


func _contact_shadow(parent: Node2D, center: Vector2, size: Vector2, alpha: float) -> void:
	var shadow: Sprite2D = Sprite2D.new()
	shadow.name = "ContactShadow_%d" % parent.get_child_count()
	shadow.texture = FALLBACK.texture("tungsten_halo")
	shadow.position = center
	shadow.scale = size / shadow.texture.get_size()
	shadow.modulate = Color(0.035,0.025,0.02,alpha)
	shadow.show_behind_parent = true
	shadow.set_meta("contact_shadow",true)
	parent.add_child(shadow)


func _tram_piece(parent: Node2D, texture: Texture2D, rect: Rect2, x: float, factor: float, node_name: String) -> void:
	var atlas: AtlasTexture = AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = rect
	atlas.filter_clip = true
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = node_name
	sprite.texture = atlas
	sprite.centered = false
	sprite.position.x = x
	sprite.scale = Vector2.ONE * factor
	parent.add_child(sprite)


func _build_tram(def: Dictionary, state: String, asset: Dictionary, grade: Color, night: bool) -> void:
	var factor: float = float(def.get("scale_factor",0.42))
	var ground: float = float(def.get("ground_y",1142.0))
	var span: Array = def.get("span_x",[1130.0,2250.0])
	var width: float = float(span[1]) - float(span[0])
	var police: bool = state == "police_d10"
	var entity_bottom: float = 347.0 if police else 343.0
	var root: Node2D = Node2D.new()
	root.name = "TramSealState"
	root.z_as_relative = false
	root.z_index = -85
	root.position = Vector2(float(span[0]),ground - entity_bottom * factor)
	root.modulate = Color(0.76,0.83,0.96) if asset["asset_mode"] == "day_fallback" else (Color.WHITE if night else grade)
	root.set_meta("state",state)
	root.set_meta("asset_mode",asset["asset_mode"])
	layer.add_child(root)
	var left_width: float = 140.0 if police else 430.0
	var right_x: float = 1140.0 if police else 830.0
	var right_width: float = 1280.0 - right_x
	var shadow_width: float = 68.0 if police else 156.0
	_contact_shadow(root, Vector2(left_width * factor * 0.5,entity_bottom * factor - 4.0),Vector2(shadow_width,20),0.45)
	_contact_shadow(root, Vector2(width - right_width * factor * 0.5,entity_bottom * factor - 4.0),Vector2(shadow_width,20),0.45)
	var texture: Texture2D = asset["texture"]
	var middle_x: float = 140.0 if police else 422.0
	var middle_width: float = 1000.0 if police else 416.0
	var cursor: float = 55.0 if police else 174.0
	var end: float = width - (55.0 if police else 182.0)
	var index: int = 0
	while cursor < end - 0.001:
		var crop_width: float = minf(middle_width,(end - cursor) / factor)
		_tram_piece(root,texture,Rect2(middle_x,0,crop_width,360),cursor,factor,"Middle_%d" % index)
		cursor += crop_width * factor
		index += 1
	# End caps cover the small join overlap; every part has the same X/Y scale.
	_tram_piece(root,texture,Rect2(0,0,left_width,360),0,factor,"LeftCap")
	_tram_piece(root,texture,Rect2(right_x,0,right_width,360),width - right_width * factor,factor,"RightCap")
