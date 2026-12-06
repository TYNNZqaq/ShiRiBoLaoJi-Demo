extends Control

var page_container: Control
var current_tab: String = ""
var bookmarks: Dictionary = {}


func _ready() -> void:
	UIManager.make_backdrop(self)
	UIManager.make_texture(self, "res://assets/ui/boards/bg_diary_hub.png", Rect2(120, 68, 1680, 945), "BookBackground")
	page_container = Control.new()
	page_container.name = "SubPageContainer"
	page_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page_container)
	var tabs: Array[String] = ["task", "clue", "npc"]
	var names: Array[String] = ["任务本", "线索本", "人物本"]
	for index: int in range(tabs.size()):
		var tab: String = tabs[index]
		bookmarks[tab] = UIManager.make_button(self, names[index], Rect2(112, 320 + index * 122, 155, 92), select_tab.bind(tab))
	UIManager.make_button(self, "", Rect2(1700, 55, 150, 49), UIManager.close_top, "res://assets/ui/widgets/btn_close.png")


func select_tab(tab: String) -> void:
	if tab == current_tab:
		return
	current_tab = tab
	for child: Node in page_container.get_children():
		page_container.remove_child(child)
		child.queue_free()
	var names: Dictionary = {"task": "TaskBookPanel", "clue": "ClueGalleryPanel", "deduction": "ClueDeductionPanel", "npc": "NpcSandboxPanel"}
	var scene: PackedScene = load("res://scenes/ui/" + String(names.get(tab, "TaskBookPanel")) + ".tscn") as PackedScene
	page_container.add_child(scene.instantiate())
	for key: String in bookmarks:
		bookmarks[key].modulate = Color.WHITE if key == tab or (key == "clue" and tab == "deduction") else Color(0.55, 0.55, 0.55)
