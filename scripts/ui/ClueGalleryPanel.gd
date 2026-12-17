extends Control

var page_index: int = 0
var gallery: Control
var detail: Control
var pagination: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIManager.make_skin_layer(self,"clue_liner","res://assets/ui/boards/bg_clue_board.png",Rect2(250,150,1420,780) if UIManager.has_skin_asset("clue_liner") else Rect2(250,115,1500,845),"GalleryLiner")
	var cord: Line2D = Line2D.new()
	cord.name = "GalleryCord"
	cord.points = PackedVector2Array([Vector2(330,213),Vector2(840,225),Vector2(1270,222),Vector2(1640,213)])
	cord.width = 2.5
	cord.default_color = Color("8a7458")
	add_child(cord)
	gallery = Control.new()
	add_child(gallery)
	UIManager.make_button(self, "‹", Rect2(290, 750, 90, 70), _turn_page.bind(-1))
	UIManager.make_button(self, "›", Rect2(1610, 750, 90, 70), _turn_page.bind(1))
	pagination = UIManager.make_label(self, "", Rect2(400, 755, 470, 50), 24)
	UIManager.make_button(self, "推 理", Rect2(830, 875, 350, 100), UIManager.open_deduction_board)
	UIManager.make_texture(self, "res://assets/ui/atlas_slices/ui/magnifier_cracked.png", Rect2(720, 870, 90, 98))
	_refresh()


func _turn_page(delta: int) -> void:
	var pages: int = maxi(1, ceili(ClueManager.clues_by_id.size() / 4.0))
	page_index = (page_index + delta + pages) % pages
	_refresh()


func _refresh() -> void:
	for child: Node in gallery.get_children():
		gallery.remove_child(child)
		child.queue_free()
	var ids: Array = ClueManager.clues_by_id.keys()
	for index: int in range(4):
		var data_index: int = page_index * 4 + index
		if data_index >= ids.size():
			continue
		var clue_id: String = String(ids[data_index])
		var unlocked: bool = ClueManager.is_clue_unlocked(clue_id)
		var button: Button = UIManager.make_button(gallery, "", Rect2([340,632,1018,1310][index], 215, 264, 368), _show_detail.bind(clue_id), UIManager.skin_path("polaroid_frame","res://assets/ui/atlas_slices/ui/polaroid_13367.png") if unlocked else UIManager.skin_path("polaroid_locked","res://assets/ui/atlas_slices/ui/polaroid_warning.png"))
		button.set_meta("clue_id",clue_id)
		button.pivot_offset = button.size*0.5
		button.rotation_degrees = float(posmod(clue_id.hash(),51)-25)/10.0
		UIManager.make_pin(button,Vector2(132,6),"GalleryPin")
		if unlocked:
			var illustration: String = UIManager.resolve_clue_illustration(clue_id)
			if not illustration.is_empty():
				UIManager.make_texture(button,illustration,Rect2(23,26,218,218),"ClueIllustration")
			var title: Label = UIManager.make_label(button, String(ClueManager.clues_by_id[clue_id]["title"]), Rect2(17,255,230,44) if not illustration.is_empty() else Rect2(17,80,230,190), 22 if not illustration.is_empty() else 28, Color("30291f") if UIManager.has_skin_asset("polaroid_frame") or not illustration.is_empty() else Color("f4e6c6"))
			title.name = "ClueTitleLabel"
		var code: Label = UIManager.make_label(button,_clue_code(clue_id),Rect2(17,298,230,36),22,Color("30291f") if unlocked else Color("f4e4c1"))
		code.name = "ClueCodeLabel"
		UIManager.make_label(gallery, "已收集" if unlocked else "尚未查明", Rect2([340,632,1018,1310][index], 600, 264, 48), 24)
	pagination.text = "%d / %d   ·   已收集 %d 条线索" % [page_index + 1, ceili(ids.size() / 4.0), ClueManager.get_unlocked_clues().size()]


func _show_detail(clue_id: String) -> void:
	if not ClueManager.is_clue_unlocked(clue_id):
		UIManager.toast("尚未查明这条线索")
		return
	if is_instance_valid(detail):
		detail.queue_free()
	detail = Control.new()
	detail.name = "DetailPopup"
	detail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(detail)
	UIManager.make_texture(detail, "res://assets/ui/boards/card_note_detail.png", Rect2(590, 180, 780, 710))
	var clue: Dictionary = ClueManager.clues_by_id[clue_id]
	UIManager.make_label(detail, String(clue["title"]), Rect2(710, 300, 540, 110), 36)
	UIManager.make_label(detail, String(clue["description"]), Rect2(715, 420, 530, 240), 27)
	UIManager.make_label(detail, String(clue["source_tag"]), Rect2(715, 670, 530, 50), 21)
	UIManager.make_button(detail, "收起", Rect2(830, 765, 300, 80), func() -> void: detail.queue_free())
	if UIManager.ui_motion_enabled():
		var source: Vector2 = Vector2(960,540)
		for card: Node in gallery.get_children():
			if card is Button and String(card.get_meta("clue_id","")) == clue_id:
				source = card.position+card.size*0.5
		detail.pivot_offset = Vector2(960,540)
		detail.position = source-Vector2(960,540)
		detail.scale = Vector2.ONE*0.6
		detail.modulate.a = 0
		var t: Tween = create_tween().bind_node(detail).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var duration: float = float(UIManager.skin_settings("motion").get("card_fly_in_sec",0.18))
		t.tween_property(detail,"position",Vector2.ZERO,duration)
		t.tween_property(detail,"scale",Vector2.ONE,duration)
		t.tween_property(detail,"modulate:a",1.0,duration)


func _clue_code(clue_id: String) -> String:
	var parts: PackedStringArray = clue_id.trim_prefix("CLUE_").split("_")
	if parts[0] == "DED":
		return "DED-%02d" % int(parts[1])
	var result: String = "%s-%02d" % [parts[0].left(1),int(parts[0].substr(1))]
	if parts.size()>1:
		result += "·"+parts[1]
	return result
