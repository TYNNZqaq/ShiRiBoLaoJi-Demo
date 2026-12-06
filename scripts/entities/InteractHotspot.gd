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


func _ready() -> void:
	add_to_group("interact_hotspot")
	input_pickable = true
	caption = Label.new()
	caption.position = Vector2(-150, -42)
	caption.size = Vector2(300, 74)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 26)
	caption.add_theme_color_override("font_color", Color("f3dfb6"))
	caption.add_theme_color_override("font_shadow_color", Color("1b1714"))
	caption.add_theme_constant_override("shadow_offset_x", 2)
	caption.add_theme_constant_override("shadow_offset_y", 2)
	caption.text = title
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
	mouse_entered.connect(func() -> void: modulate = Color(1.2, 1.15, 1.0))
	mouse_exited.connect(func() -> void: modulate = Color.WHITE)


func _process(_delta: float) -> void:
	var player: PlayerZhiyong = get_tree().get_first_node_in_group("player") as PlayerZhiyong
	nearby = player != null and player.get_interaction_distance_to(self) < INTERACTION_RADIUS
	prompt.visible = nearby and not UIManager.has_modal()
	interaction_icon.visible = prompt.visible


func _unhandled_input(event: InputEvent) -> void:
	if UIManager.has_modal():
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_E or event.keycode == KEY_E):
		# 同一按键仅交给距离最近的交互点。
		var player: PlayerZhiyong = get_tree().get_first_node_in_group("player") as PlayerZhiyong
		if player == null or player.get_interaction_distance_to(self) >= INTERACTION_RADIUS or is_queued_for_deletion():
			return
		for other: Node in get_tree().get_nodes_in_group("interact_hotspot"):
			if other != self and other is Node2D and not other.is_queued_for_deletion() and player.get_interaction_distance_to(other) < player.get_interaction_distance_to(self):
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
