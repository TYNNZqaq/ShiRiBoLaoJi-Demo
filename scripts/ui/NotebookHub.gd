extends Control

var page_container: Control
var current_tab: String = ""
var bookmarks: Dictionary = {}
var ghost_layer: Control


func _ready() -> void:
	UIManager.make_backdrop(self)
	UIManager.make_texture(self, "res://assets/visual_polish/ui/bg_diary_hub_clean.png", Rect2(0, 0, 1920, 1080), "BookBackground")
	ghost_layer = Control.new()
	ghost_layer.name = "PageTurnGhostLayer"
	ghost_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ghost_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ghost_layer)
	page_container = Control.new()
	page_container.name = "SubPageContainer"
	page_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page_container)
	var tabs: Array[String] = ["task", "clue", "deduction", "npc"]
	var names: Array[String] = ["任务本", "线索本", "推理台", "人物本"]
	for index: int in range(tabs.size()):
		var tab: String = tabs[index]
		var button: Button = UIManager.make_button(self, "  "+names[index], Rect2(108, 318 + index * 122, 168, 96), select_tab.bind(tab), UIManager.skin_path("bookmark_idle","res://assets/ui/retro_pack/btn_metal_plate.png"))
		button.name = "Bookmark_"+tab
		bookmarks[tab] = button
		var icon: String = "res://assets/ui/retro_pack/icon_book_%s.png" % ("clue" if tab == "deduction" else tab)
		if ResourceLoader.exists(icon):
			UIManager.make_texture(button,icon,Rect2(18,34,28,28))
	UIManager.make_button(self, "", Rect2(1748, 42, 112, 48), UIManager.close_top, "res://assets/visual_polish/ui/btn_close_brass.png")


func select_tab(tab: String) -> void:
	if tab == current_tab:
		return
	current_tab = tab
	for child: Node in page_container.get_children():
		if UIManager.ui_motion_enabled() and child is Control:
			_fold_out_ghost(child as Control)
		else:
			page_container.remove_child(child)
			child.queue_free()
	var names: Dictionary = {"task": "TaskBookPanel", "clue": "ClueGalleryPanel", "deduction": "ClueDeductionPanel", "npc": "NpcSandboxPanel"}
	var scene: PackedScene = load("res://scenes/ui/" + String(names.get(tab, "TaskBookPanel")) + ".tscn") as PackedScene
	var page: Control = scene.instantiate() as Control
	page_container.add_child(page)
	if UIManager.ui_motion_enabled():
		page.pivot_offset = Vector2(960,540)
		page.scale = Vector2(0.96,1)
		page.modulate.a = 0
		var t: Tween = create_tween().bind_node(page).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var duration: float = float(UIManager.skin_settings("motion").get("page_unfold_sec",0.16))
		t.tween_property(page,"scale",Vector2.ONE,duration)
		t.tween_property(page,"modulate:a",1.0,duration)
	_refresh_bookmarks(tab)


func _refresh_bookmarks(tab: String) -> void:
	for key: String in bookmarks:
		var active: bool = key == tab
		var button: Button = bookmarks[key]
		var skin_key: String = "bookmark_active" if active else "bookmark_idle"
		if UIManager.has_skin_asset(skin_key):
			for state: String in ["normal","hover","pressed","disabled","focus"]:
				var style: StyleBoxTexture = button.get_theme_stylebox(state).duplicate() as StyleBoxTexture
				if style != null:
					style.texture = load(UIManager.skin_path(skin_key)) as Texture2D
					button.add_theme_stylebox_override(state,style)
			button.position.x = 94 if active else 108
			button.modulate = Color.WHITE if active else Color(0.92,0.88,0.8)
		else:
			button.modulate = Color.WHITE if active else Color(0.55,0.55,0.55)


func _fold_out_ghost(child: Control) -> void:
	child.reparent(ghost_layer)
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for control: Node in child.find_children("*","Control",true,false):
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t: Tween = create_tween().bind_node(child).set_parallel(true)
	var duration: float = float(UIManager.skin_settings("motion").get("page_fold_out_sec",0.11))
	t.tween_property(child,"scale:x",0.96,duration)
	t.tween_property(child,"modulate:a",0.0,duration)
	t.chain().tween_callback(child.queue_free)
