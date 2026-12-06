class_name InteractHotspot
extends Area2D

signal interacted(payload: Dictionary)

var payload: Dictionary = {}
var title: String = ""
var nearby: bool = false
var caption: Label
var prompt: Label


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
	input_event.connect(_on_input_event)
	mouse_entered.connect(func() -> void: modulate = Color(1.2, 1.15, 1.0))
	mouse_exited.connect(func() -> void: modulate = Color.WHITE)


func _process(_delta: float) -> void:
	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	nearby = player != null and player.global_position.distance_to(global_position) < 330.0
	prompt.visible = nearby


func _unhandled_input(event: InputEvent) -> void:
	if nearby and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		# 同一按键仅交给距离最近的交互点。
		var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
		for other: Node in get_tree().get_nodes_in_group("interact_hotspot"):
			if other != self and other is Node2D and other.global_position.distance_to(player.global_position) < global_position.distance_to(player.global_position):
				return
		get_viewport().set_input_as_handled()
		interacted.emit(payload)


func _on_input_event(_viewport: Node, event: InputEvent, _shape_index: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		get_viewport().set_input_as_handled()
		interacted.emit(payload)
