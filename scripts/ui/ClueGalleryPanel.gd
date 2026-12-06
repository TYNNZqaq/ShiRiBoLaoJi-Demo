extends Control

var page_index: int = 0
var gallery: Control
var detail: Control
var pagination: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIManager.make_texture(self, "res://assets/ui/boards/bg_clue_board.png", Rect2(250, 115, 1500, 845))
	gallery = Control.new()
	add_child(gallery)
	UIManager.make_button(self, "‹", Rect2(290, 750, 90, 70), _turn_page.bind(-1))
	UIManager.make_button(self, "›", Rect2(1610, 750, 90, 70), _turn_page.bind(1))
	pagination = UIManager.make_label(self, "", Rect2(750, 775, 500, 50), 24)
	UIManager.make_button(self, "推 理", Rect2(830, 875, 350, 100), UIManager.open_deduction_board)
	UIManager.make_texture(self, "res://assets/ui/atlas_slices/ui/magnifier_cracked.png", Rect2(755, 863, 100, 108))
	_refresh()


func _turn_page(delta: int) -> void:
	var pages: int = maxi(1, ceili(ClueManager.clues_by_id.size() / 3.0))
	page_index = (page_index + delta + pages) % pages
	_refresh()


func _refresh() -> void:
	for child: Node in gallery.get_children():
		gallery.remove_child(child)
		child.queue_free()
	var ids: Array = ClueManager.clues_by_id.keys()
	for index: int in range(3):
		var data_index: int = page_index * 3 + index
		if data_index >= ids.size():
			continue
		var clue_id: String = String(ids[data_index])
		var unlocked: bool = ClueManager.is_clue_unlocked(clue_id)
		var button: Button = UIManager.make_button(gallery, "", Rect2(405 + index * 430, 285, 300, 400), _show_detail.bind(clue_id), "res://assets/ui/atlas_slices/ui/polaroid_13367.png" if unlocked else "res://assets/ui/atlas_slices/ui/polaroid_warning.png")
		if unlocked:
			UIManager.make_label(button, String(ClueManager.clues_by_id[clue_id]["title"]), Rect2(35, 80, 230, 190), 28, Color("f4e6c6"))
		UIManager.make_label(gallery, "已收集" if unlocked else "尚未查明", Rect2(405 + index * 430, 690, 300, 48), 24)
	pagination.text = "%d / %d   ·   已收集 %d 条线索" % [page_index + 1, ceili(ids.size() / 3.0), ClueManager.get_unlocked_clues().size()]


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
