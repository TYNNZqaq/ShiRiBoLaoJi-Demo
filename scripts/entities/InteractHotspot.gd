class_name InteractHotspot
extends Area2D

signal interacted(payload: Dictionary)

const INTERACTION_RADIUS: float = 330.0

var payload: Dictionary = {}
var title: String = ""
var nearby: bool = false
var caption: Label
var prompt: Label
var interaction_icon: TextureRect
var caption_base_y: float = -42.0
var _proximity_shown: bool = false
var _caption_tween: Tween
var keyboard_priority: int = 0
var keyboard_priority_radius: float = 120.0
var caption_tag: Control
var badge_e: Control
var distant_glint: Node2D
var story_marker: Node2D
var interaction_icon_suppressed: bool = false
var _caption_slide: float = 0.0


func _ready() -> void:
	add_to_group("interact_hotspot")
	input_pickable = true
	caption = Label.new()
	caption.position = Vector2(-150, caption_base_y)
	caption.size = Vector2(300, 74)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 26)
	caption.add_theme_color_override("font_color", Color("f3dfb6"))
	caption.add_theme_color_override("font_shadow_color", Color("1b1714"))
	caption.add_theme_constant_override("shadow_offset_x", 2)
	caption.add_theme_constant_override("shadow_offset_y", 2)
	caption.text = title
	caption.modulate.a = 0.0
	caption.hide()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)
	prompt = Label.new()
	prompt.text = "[ E ] / 点击"
	prompt.position = Vector2(-100, 38)
	prompt.size = Vector2(200, 40)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 20)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prompt)
	var icon_path: String = "res://assets/ui/retro_pack/ico_magnifier.png" if payload.get("kind", "") == "flowerbed" else "res://assets/ui/retro_pack/ico_hand.png"
	interaction_icon = UIManager.make_texture(self, icon_path, Rect2(-138, 42, 32, 32), "InteractionIcon")
	interaction_icon.hide()
	prompt.hide()
	_build_visual_prompts()
	input_event.connect(_on_input_event)
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))


func _set_hovered(value: bool) -> void:
	modulate = Color(1.2, 1.15, 1.0) if value else Color.WHITE


func _keyboard_priority_for(player: PlayerZhiyong) -> int:
	return keyboard_priority if player.get_interaction_distance_to(self) <= keyboard_priority_radius else 0


func _process(_delta: float) -> void:
	refresh_proximity_prompt()


func refresh_proximity_prompt(immediate: bool = false) -> void:
	_layout_caption()
	_refresh_caption(immediate)
	_sync_visual_prompts()


func _refresh_caption(immediate: bool = false) -> void:
	var player: PlayerZhiyong = get_tree().get_first_node_in_group("player") as PlayerZhiyong
	nearby = player != null and player.get_interaction_distance_to(self) < INTERACTION_RADIUS
	var should_show: bool = nearby and not UIManager.has_modal()
	prompt.visible = should_show
	interaction_icon.visible = should_show and not interaction_icon_suppressed
	if should_show == _proximity_shown and not immediate:
		return
	_proximity_shown = should_show
	if _caption_tween != null:
		_caption_tween.kill()
	if immediate:
		_set_caption_slide(0.0)
		caption.modulate.a = 1.0 if should_show else 0.0
		caption.visible = should_show
		return
	if should_show:
		caption.visible = true
		_set_caption_slide(10.0)
		_caption_tween = create_tween().bind_node(self).set_parallel(true)
		_caption_tween.tween_method(_set_caption_alpha, caption.modulate.a, 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_caption_tween.tween_method(_set_caption_slide, 10.0, 0.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_caption_tween = create_tween().bind_node(self)
		_caption_tween.tween_method(_set_caption_alpha, caption.modulate.a, 0.0, 0.12)
		_caption_tween.tween_callback(caption.hide)


func _set_caption_alpha(value: float) -> void:
	caption.modulate.a = value
	if caption_tag != null:
		caption_tag.modulate.a = value


func _set_caption_slide(value: float) -> void:
	_caption_slide = value
	_layout_caption()


func _get_effective_prompt_y_offset() -> float:
	# NPCs keep their existing head-top caption and prompt geometry.
	if has_node("AvatarSprite"):
		return 0.0
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var close_to_head: bool = player != null and absf(player.global_position.x - global_position.x) < 160.0
	var foot_y: float = float(player.call("get_foot_y")) if player != null else INF
	var offset: float = -105.0 if global_position.y >= 970.0 or (close_to_head and global_position.y + caption_base_y > foot_y - 255.0) else 0.0
	if close_to_head:
		# Keep both the tag and the E row above the face, including the slide-in.
		offset = minf(offset,foot_y - 190.0 - (global_position.y + caption_base_y + 46.0 + 10.0))
		offset = minf(offset,_player_head_y(player) - 8.0 - (global_position.y + caption_base_y + 46.0 + 10.0))
	return offset


func _player_head_y(player: Node2D) -> float:
	var sprite: AnimatedSprite2D = player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite == null or sprite.sprite_frames == null:
		return float(player.call("get_foot_y")) - 255.0
	var texture: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame)
	if not texture.has_meta("_world_prompt_alpha_top"):
		texture.set_meta("_world_prompt_alpha_top",texture.get_image().get_used_rect().position.y)
	var top: float = float(texture.get_meta("_world_prompt_alpha_top")) + sprite.offset.y
	if sprite.centered:
		top -= texture.get_height() * 0.5
	return sprite.to_global(Vector2(0,top)).y


func _layout_caption() -> void:
	if caption == null or prompt == null:
		return
	var font: Font = caption.get_theme_font("font")
	var text_width: float = font.get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption.get_theme_font_size("font_size")).x
	caption.size = Vector2(clampf(ceilf(text_width) + 36.0,140.0,320.0),44.0)
	var offset: float = _get_effective_prompt_y_offset()
	caption.position = Vector2(-caption.size.x * 0.5,caption_base_y + offset + _caption_slide)
	prompt.position.y = caption_base_y - 38.0 if has_node("AvatarSprite") else 38.0 + offset
	if not has_node("AvatarSprite"):
		var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
		if player != null and absf(player.global_position.x-global_position.x)<160.0 and global_position.y+prompt.position.y+prompt.size.y>_player_head_y(player)-8.0:
			prompt.position.y = caption.position.y - 40.0


func _build_visual_prompts() -> void:
	var config: Dictionary = GameConfig.get_section("world_visual").get("prompts", {})
	for hint: CanvasItem in [caption, prompt, interaction_icon]:
		hint.z_as_relative = false
		hint.z_index = 1500
	var path: String = String(config.get("tag_texture", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var margins: Array = config.get("tag_margins", [24,16,24,16])
		caption_tag = UIManager.make_nine_patch(self, path, Rect2(), Vector4(float(margins[0]),float(margins[1]),float(margins[2]),float(margins[3])))
	else:
		var panel: Panel = Panel.new()
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color(0.788,0.671,0.486,0.94)
		style.border_color = Color("5c4431")
		style.set_border_width_all(2)
		style.set_corner_radius_all(3)
		panel.add_theme_stylebox_override("panel",style)
		add_child(panel)
		caption_tag = panel
	caption_tag.name = "CaptionTag"
	caption_tag.z_as_relative = false
	caption_tag.z_index = 1499
	caption_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_color_override("font_color",Color(String(config.get("caption_ink","#30291f"))))
	caption.add_theme_color_override("font_shadow_color",Color("f4e4c1"))
	caption.add_theme_constant_override("shadow_offset_x",1)
	caption.add_theme_constant_override("shadow_offset_y",1)
	prompt.add_theme_color_override("font_color",Color("fff1d3"))
	prompt.add_theme_color_override("font_outline_color",Color("1a120e"))
	prompt.add_theme_constant_override("outline_size",4)
	path = String(config.get("badge_texture",""))
	if not path.is_empty() and ResourceLoader.exists(path):
		badge_e = UIManager.make_texture(self,path,Rect2(0,0,32,32))
	else:
		var panel: Panel = Panel.new()
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color("9b7a42")
		style.border_color = Color("5c4431")
		style.set_border_width_all(2)
		style.set_corner_radius_all(22)
		panel.add_theme_stylebox_override("panel",style)
		panel.size = Vector2(32,32)
		add_child(panel)
		UIManager.make_label(panel,"E",Rect2(0,0,32,32),20,Color("fff1d3"))
		badge_e = panel
	badge_e.name = "BadgeE"
	badge_e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_e.z_as_relative = false
	badge_e.z_index = 1500
	interaction_icon_suppressed = true
	interaction_icon.hide()
	distant_glint = _mark(String(config.get("glint_texture","")),"glint","DistantGlint",20)
	var kind: String = String(payload.get("kind",""))
	if kind in ["event","task"]:
		story_marker = _mark(String(config.get("story_marker" if kind == "event" else "task_marker","")),"story" if kind=="event" else "task","StoryMarker" if kind=="event" else "TaskMarker",48)
	caption.visibility_changed.connect(_sync_visual_prompts)
	caption.item_rect_changed.connect(_sync_visual_prompts)
	_sync_visual_prompts()


func _mark(path: String, kind: String, node_name: String, display_size: float) -> Node2D:
	var mark: Node2D
	if not path.is_empty() and ResourceLoader.exists(path):
		var sprite: Sprite2D = Sprite2D.new()
		sprite.texture = load(path) as Texture2D
		sprite.scale = Vector2.ONE * display_size / sprite.texture.get_size()
		mark = sprite
	else:
		mark = preload("res://scripts/world/WorldPromptArt.gd").new()
		mark.set("kind",kind)
		if kind == "glint":
			mark.scale = Vector2.ONE * display_size / 16.0
	mark.name = node_name
	mark.z_as_relative = false
	mark.z_index = 1500
	add_child(mark)
	return mark


func _sync_visual_prompts() -> void:
	if caption_tag == null:
		return
	caption_tag.position = caption.position-Vector2(12,2)
	caption_tag.size = Vector2(caption.size.x+24.0,48.0)
	caption_tag.visible = caption.visible
	caption_tag.modulate.a = caption.modulate.a
	badge_e.position = prompt.position+Vector2(-38,2)
	badge_e.visible = prompt.visible
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var distance: float = float(player.call("get_interaction_distance_to",self)) if player != null else INF
	var limits: Array = GameConfig.get_section("world_visual").get("prompts",{}).get("glint_range",[330,900])
	distant_glint.visible = distance >= float(limits[0]) and distance <= float(limits[1]) and not UIManager.has_modal()
	distant_glint.position = Vector2(0,caption_base_y+35)
	distant_glint.modulate.a = 0.28+0.10*sin(Time.get_ticks_msec()*0.0024)
	if story_marker != null:
		story_marker.position.y = caption_base_y-84
		story_marker.visible = distance >= INTERACTION_RADIUS and not UIManager.has_modal()


func _unhandled_input(event: InputEvent) -> void:
	if UIManager.has_modal():
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_E or event.keycode == KEY_E):
		# 门口近处优先通行；其余区域只交给距离最近的交互点。
		var player: PlayerZhiyong = get_tree().get_first_node_in_group("player") as PlayerZhiyong
		if player == null or player.get_interaction_distance_to(self) >= INTERACTION_RADIUS or is_queued_for_deletion():
			return
		var distance: float = player.get_interaction_distance_to(self)
		var priority: int = _keyboard_priority_for(player)
		for other: Node in get_tree().get_nodes_in_group("interact_hotspot"):
			if other == self or not other is InteractHotspot or other.is_queued_for_deletion():
				continue
			var candidate: InteractHotspot = other as InteractHotspot
			var other_distance: float = player.get_interaction_distance_to(candidate)
			if other_distance >= INTERACTION_RADIUS:
				continue
			var other_priority: int = candidate._keyboard_priority_for(player)
			if other_priority > priority or (other_priority == priority and (other_distance < distance or (is_equal_approx(other_distance, distance) and candidate.get_instance_id() < get_instance_id()))):
				return
		get_viewport().set_input_as_handled()
		player.cancel_auto_interaction()
		_trigger_interaction()


func _on_input_event(_viewport: Node, event: InputEvent, _shape_index: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		get_viewport().set_input_as_handled()
		if UIManager.has_modal() or is_queued_for_deletion():
			return
		var player: PlayerZhiyong = get_tree().get_first_node_in_group("player") as PlayerZhiyong
		if player != null:
			player.move_to_and_interact(self, _trigger_interaction)


func _trigger_interaction() -> void:
	if UIManager.has_modal() or is_queued_for_deletion():
		return
	var player: PlayerZhiyong = get_tree().get_first_node_in_group("player") as PlayerZhiyong
	if player != null and player.get_interaction_distance_to(self) < INTERACTION_RADIUS:
		interacted.emit(payload)
