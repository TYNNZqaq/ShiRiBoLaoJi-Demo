extends Control

var selected_ids: Array[String] = []
var note_area: Control
var clue_list: VBoxContainer
var preview: Label
var result_label: Label
var fx_layer: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if UIManager.has_skin_asset("deduction_pad"):
		UIManager.make_skin_layer(self,"deduction_pad","",Rect2(300,190,1020,620),"DeductionPad")
	else:
		UIManager.make_texture(self, "res://assets/ui/boards/bg_task_blurred.png", Rect2(270, 145, 1110, 760))
		UIManager.make_texture(self, "res://assets/ui/boards/overlay_clue_pins.png", Rect2(330, 245, 950, 550))
	UIManager.make_skin_layer(self,"deduction_index_liner","",Rect2(1355,66,380,770),"DeductionIndexLiner")
	var title: Label = UIManager.make_label(self, "推理台 · 选择 2–4 条线索", Rect2(400, 120, 800, 56), 32, Color("f3e4c6"))
	UIManager.dark_label(title,0.62)
	title.name = "DeductionTitle"
	note_area = Control.new()
	note_area.name = "DeductionSlots"
	add_child(note_area)
	UIManager.make_pin(self,Vector2(810,500),"ThreadHub")
	fx_layer = Control.new()
	fx_layer.name = "DeductionFxLayer"
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx_layer)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "CollectedClueList"
	scroll.position = Vector2(1385, 204)
	scroll.size = Vector2(310, 275)
	add_child(scroll)
	UIManager.apply_retro_scrollbar_theme(scroll)
	clue_list = VBoxContainer.new()
	clue_list.add_theme_constant_override("separation", 8)
	scroll.add_child(clue_list)
	UIManager.make_texture(self, "res://assets/ui/boards/card_note_detail.png", Rect2(1370, 490, 345, 330))
	preview = UIManager.make_label(self, "点击右侧线索投入推理台；点击便签移除。", Rect2(1420, 545, 245, 220), 20)
	preview.clip_text = true
	preview.size = Vector2(245,220)
	result_label = UIManager.make_label(self, "", Rect2(420, 814, 840, 42), 22, Color("f3e4c6"))
	UIManager.dark_label(result_label,0.62)
	result_label.name = "DeductionResult"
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
		var button: Button = UIManager.make_button(clue_list, ("✓ " if clue_id in selected_ids else "") + String(clue["title"]), Rect2(0, 0, 280, 64), _toggle.bind(clue_id), UIManager.skin_path("choice_strip","res://assets/ui/retro_pack/btn_metal_plate.png"))
		button.custom_minimum_size = Vector2(280, 64)
		button.add_theme_font_size_override("font_size", 18)
	for index: int in range(selected_ids.size()):
		var clue_id: String = selected_ids[index]
		var origin: Vector2 = Vector2(440 + (index % 2) * 435, 270 + (index / 2) * 235)
		_make_thread(index,origin+Vector2(155,18),Vector2(810,500))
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
		UIManager.make_label(button, String(ClueManager.clues_by_id[clue_id]["title"]), Rect2(34, 62, 242, 68), 22, Color("fff0cb") if ClueManager.get_clue_blood_stage(clue_id) == 2 else Color("322820"))
		var subtitle := UIManager.make_label(button, "接近度 %d / 2 · 点击移除" % ClueManager.get_clue_blood_stage(clue_id), Rect2(38, 130, 234, 40), 19)
		var soaked: bool = ClueManager.get_clue_blood_stage(clue_id) == 2
		subtitle.add_theme_color_override("font_color", Color("f7e4be") if soaked else Color("2a1d17"))
		if soaked:
			subtitle.add_theme_constant_override("outline_size", 2)
			subtitle.add_theme_color_override("font_outline_color", Color("280909"))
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
		_play_success_fx()
		var output: String = String(result["output_clue_id"])
		selected_ids = [output]
		_refresh()
		preview.text = String(ClueManager.clues_by_id[output]["description"])
		result_label.text = "推理完成 · " + String(ClueManager.clues_by_id[output]["title"])
	else:
		result_label.text = "这些线索尚未构成完整推理"
		_play_failure_fx()


func _thread_points(a: Vector2, b: Vector2, sag: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var count: int = maxi(3,int(UIManager.skin_settings("motion").get("thread_points",9)))
	var control: Vector2 = (a+b)*0.5+Vector2(0,2*sag)
	for i: int in range(count):
		var t: float = float(i)/float(count-1)
		points.append((1-t)*(1-t)*a+2*(1-t)*t*control+t*t*b)
	return points


func _make_thread(index: int, a: Vector2, b: Vector2) -> void:
	var thread: Node2D = Node2D.new()
	thread.name = "CottonThread_%d" % index
	thread.set_meta("a",a)
	thread.set_meta("b",b)
	note_area.add_child(thread)
	for is_shadow: bool in [true,false]:
		var line: Line2D = Line2D.new()
		line.name = "ThreadShadow" if is_shadow else "ThreadMain"
		line.width = 5.0 if is_shadow else 3.2
		line.default_color = Color(0.08,0.04,0.03,0.42) if is_shadow else Color("762c29")
		line.antialiased = true
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		if is_shadow:
			line.position = Vector2(3,5)
		elif UIManager.has_skin_asset("cotton_tile"):
			line.texture = load(UIManager.skin_path("cotton_tile")) as Texture2D
			line.texture_mode = Line2D.LINE_TEXTURE_TILE
			line.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		thread.add_child(line)
	_set_sag(float(UIManager.skin_settings("motion").get("thread_sag_px",14)),thread)


func _set_sag(sag: float, thread: Node2D) -> void:
	var points: PackedVector2Array = _thread_points(thread.get_meta("a"),thread.get_meta("b"),sag)
	thread.get_node("ThreadShadow").points = points
	thread.get_node("ThreadMain").points = points


func _play_success_fx() -> void:
	if not UIManager.ui_motion_enabled():
		return
	var settings: Dictionary = UIManager.skin_settings("motion")
	for child: Node in note_area.get_children():
		child.reparent(fx_layer)
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for control: Node in child.find_children("*","Control",true,false):
				control.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t: Tween = create_tween().bind_node(child)
		if child.name.begins_with("CottonThread_"):
			t.tween_method(_set_sag.bind(child),float(settings.get("thread_sag_px",14)),0.0,float(settings.get("thread_snap_sec",0.22)))
			t.tween_property(child,"modulate",Color(1.6,0.7,0.6),0.06)
		else:
			t.tween_interval(float(settings.get("thread_snap_sec",0.22)))
		var target: Vector2 = Vector2(810,500)
		if child is Control:
			target -= child.size*0.5
		t.tween_property(child,"position",target,0.18)
		t.parallel().tween_property(child,"modulate:a",0.0,0.18)
		t.tween_callback(child.queue_free)


func _play_failure_fx() -> void:
	if not UIManager.ui_motion_enabled():
		return
	for child: Node in note_area.get_children():
		if child.name.begins_with("CottonThread_"):
			var t: Tween = create_tween().bind_node(child)
			t.tween_method(_shake_thread.bind(child),0.0,1.0,float(UIManager.skin_settings("motion").get("thread_fail_sec",0.36)))


func _shake_thread(t: float, thread: Node2D) -> void:
	thread.position.x = float(UIManager.skin_settings("motion").get("thread_fail_shake_px",6))*sin(t*40)*(1-t)
