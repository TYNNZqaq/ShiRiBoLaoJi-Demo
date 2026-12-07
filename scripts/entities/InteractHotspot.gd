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
	var player: PlayerZhiyong = get_tree().get_first_node_in_group("player") as PlayerZhiyong
	nearby = player != null and player.get_interaction_distance_to(self) < INTERACTION_RADIUS
	var should_show: bool = nearby and not UIManager.has_modal()
	prompt.visible = should_show
	interaction_icon.visible = should_show
	if should_show == _proximity_shown and not immediate:
		return
	_proximity_shown = should_show
	if _caption_tween != null:
		_caption_tween.kill()
	if immediate:
		caption.position.y = caption_base_y
		caption.modulate.a = 1.0 if should_show else 0.0
		caption.visible = should_show
		return
	if should_show:
		caption.visible = true
		caption.position.y = caption_base_y + 10.0
		_caption_tween = create_tween().bind_node(self).set_parallel(true)
		_caption_tween.tween_property(caption, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_caption_tween.tween_property(caption, "position:y", caption_base_y, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_caption_tween = create_tween().bind_node(self)
		_caption_tween.tween_property(caption, "modulate:a", 0.0, 0.12)
		_caption_tween.tween_callback(caption.hide)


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
