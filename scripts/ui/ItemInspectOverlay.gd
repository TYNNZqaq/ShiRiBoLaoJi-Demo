extends Control

var item_icon: TextureRect
var item_title: Label
var item_description: Label


func _ready() -> void:
	UIManager.make_backdrop(self)
	UIManager.make_button(self, "", Rect2(36, 32, 120, 114), UIManager.close_top, "res://assets/ui/widgets/btn_back.png")
	item_icon = UIManager.make_texture(self, "res://assets/placeholders/items/item_cassette_flyer.png", Rect2(330, 310, 460, 460), "ItemBigIcon")
	item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	UIManager.make_texture(self, "res://assets/ui/boards/card_note_detail.png", Rect2(900, 225, 680, 650), "ItemDescCard")
	item_title = UIManager.make_label(self, "", Rect2(990, 355, 500, 100), 36)
	item_description = UIManager.make_label(self, "", Rect2(995, 480, 490, 230), 28)


func display_item(item_id: String) -> void:
	var item: Dictionary = GameConfig.get_item_def(item_id)
	item_icon.texture = load(String(item.get("icon_path", "res://assets/placeholders/items/item_cassette_flyer.png"))) as Texture2D
	item_title.text = String(item.get("name", ""))
	item_description.text = String(item.get("description", ""))
