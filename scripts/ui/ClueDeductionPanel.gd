extends Control

var selected_ids: Array[String] = []
var note_area: Control
var clue_list: VBoxContainer
var preview: Label
var result_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIManager.make_texture(self, "res://assets/ui/boards/bg_task_blurred.png", Rect2(270, 145, 1110, 760))
	UIManager.make_texture(self, "res://assets/ui/boards/overlay_clue_pins.png", Rect2(330, 245, 950, 550))
	UIManager.make_label(self, "推理台 · 选择 2–4 条线索", Rect2(400, 155, 800, 64), 32, Color("f3e4c6"))
	note_area = Control.new()
	note_area.name = "DeductionSlots"
	add_child(note_area)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "CollectedClueList"
	scroll.position = Vector2(1385, 165)
	scroll.size = Vector2(310, 310)
	add_child(scroll)
	clue_list = VBoxContainer.new()
	clue_list.add_theme_constant_override("separation", 8)
	scroll.add_child(clue_list)
	UIManager.make_texture(self, "res://assets/ui/boards/card_note_detail.png", Rect2(1370, 490, 345, 330))
	preview = UIManager.make_label(self, "点击右侧线索投入推理台；点击便签移除。", Rect2(1420, 545, 245, 220), 20)
	result_label = UIManager.make_label(self, "", Rect2(420, 780, 840, 65), 24, Color("f3e4c6"))
	UIManager.make_button(self, "推 理", Rect2(1380, 845, 320, 92), _deduce)
	UIManager.make_button(self, "清空", Rect2(900, 865, 270, 78), func() -> void: selected_ids.clear(); _refresh())
	UIManager.make_button(self, "返回线索本", Rect2(470, 865, 330, 78), func() -> void:
		var hub: Node = get_parent().get_parent()
		hub.call("select_tab", "clue")
	)
	_refresh()


func _refresh() -> void:
	for parent: Node in [note_area, clue_list]:
		for child: Node in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	for clue: Dictionary in ClueManager.get_unlocked_clues():
		var clue_id: String = String(clue["id"])
		var button: Button = UIManager.make_button(clue_list, ("✓ " if clue_id in selected_ids else "") + String(clue["title"]), Rect2(0, 0, 280, 64), _toggle.bind(clue_id))
		button.custom_minimum_size = Vector2(280, 64)
		button.add_theme_font_size_override("font_size", 18)
	for index: int in range(selected_ids.size()):
		var clue_id: String = selected_ids[index]
		var origin: Vector2 = Vector2(440 + (index % 2) * 435, 270 + (index / 2) * 235)
		var line: Line2D = Line2D.new()
		line.width = 3.0
		line.default_color = Color("762c29")
		line.add_point(origin + Vector2(150, 70))
		line.add_point(Vector2(810, 500))
		note_area.add_child(line)
		var button: Button = UIManager.make_button(note_area, "", Rect2(origin, Vector2(310, 210)), _toggle.bind(clue_id), "res://assets/ui/boards/card_note_detail.png")
		var paper: TextureRect = button.get_child(0) as TextureRect
		var blood: ShaderMaterial = ShaderMaterial.new()
		blood.shader = load("res://shaders/clue_blood_stage.gdshader") as Shader
		blood.set_shader_parameter("blood_stage", ClueManager.get_clue_blood_stage(clue_id))
		paper.material = blood
		var outline: TextureRect = UIManager.make_texture(button, "res://assets/ui/boards/card_note_detail.png", Rect2(-4, -4, 318, 218))
		outline.show_behind_parent = true
		outline.z_index = -1
		var glow: ShaderMaterial = ShaderMaterial.new()
		glow.shader = load("res://shaders/ice_blue_glow.gdshader") as Shader
		glow.set_shader_parameter("glow_intensity", 1.35)
		outline.material = glow
		UIManager.make_label(button, String(ClueManager.clues_by_id[clue_id]["title"]), Rect2(45, 45, 220, 105), 24, Color("fff0cb") if ClueManager.get_clue_blood_stage(clue_id) == 2 else Color("322820"))
		UIManager.make_label(button, "接近度 %d / 2 · 点击移除" % ClueManager.get_clue_blood_stage(clue_id), Rect2(38, 152, 234, 40), 17)
	result_label.text = "当前 %d / 4 条线索" % selected_ids.size()


func _toggle(clue_id: String) -> void:
	var clue: Dictionary = ClueManager.clues_by_id[clue_id]
	preview.text = String(clue["title"]) + "\n\n" + String(clue["description"])
	if clue_id in selected_ids:
		selected_ids.erase(clue_id)
	elif selected_ids.size() < 4:
		selected_ids.append(clue_id)
	else:
		UIManager.toast("推理台最多容纳四条线索")
	_refresh()


func _deduce() -> void:
	var result: Dictionary = ClueManager.attempt_deduction(selected_ids)
	if bool(result.get("success", false)):
		var output: String = String(result["output_clue_id"])
		selected_ids = [output]
		_refresh()
		preview.text = String(ClueManager.clues_by_id[output]["description"])
		result_label.text = "推理完成 · " + String(ClueManager.clues_by_id[output]["title"])
	else:
		result_label.text = "这些线索尚未构成完整推理"
