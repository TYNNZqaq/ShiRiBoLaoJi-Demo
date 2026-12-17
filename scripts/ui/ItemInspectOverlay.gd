extends Control

var item_icon: TextureRect
var item_title: Label
var item_description: Label
var category_label: Label
var zoomed: bool = false
var zoom_tween: Tween


func _ready() -> void:
	UIManager.make_backdrop(self)
	UIManager.make_button(self, "← 返回", Rect2(36, 34, 184, 68), UIManager.close_top).add_theme_color_override("font_color",Color("f4e4c1"))
	var tray: Control = UIManager.make_skin_layer(self,"inspect_tray","",Rect2(290,270,540,540),"EvidenceTray")
	if tray != null:
		tray.rotation_degrees = -2.5
	item_icon = UIManager.make_texture(self, "res://assets/placeholders/items/item_cassette_flyer.png", Rect2(330, 310, 460, 460), "ItemBigIcon")
	item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item_icon.pivot_offset = item_icon.size*0.5
	UIManager.make_texture(self, "res://assets/ui/boards/card_note_detail.png", Rect2(900, 225, 680, 650), "ItemDescCard")
	item_title = UIManager.make_label(self, "", Rect2(990, 384, 500, 100), 36)
	item_title.add_theme_font_override("font",UIManager.get_dialogue_font("important"))
	item_description = UIManager.make_label(self, "", Rect2(995, 480, 490, 230), 28)
	category_label = UIManager.make_label(self,"",Rect2(995,720,490,70),22,Color("762c29"))
	category_label.name = "ItemCategoryLabel"
	var zoom: Button = UIManager.make_button(self,"放大检视",Rect2(900,890,260,72),_toggle_zoom)
	zoom.name = "InspectZoomButton"


func display_item(item_id: String) -> void:
	var item: Dictionary = GameConfig.get_item_def(item_id)
	item_icon.texture = load(UIManager.resolve_item_icon(item_id)) as Texture2D
	item_title.text = String(item.get("name", ""))
	item_description.text = String(item.get("description", ""))
	category_label.text = "关键物证" if item.get("category","")=="quest" else ("街坊赠礼 · 好感 +%d" % int(item.get("affection_bonus",0)) if item.get("category","")=="gift" else "随身物件")


func _process(_delta: float) -> void:
	if not UIManager.ui_motion_enabled() or item_icon == null:
		return
	var mouse: Vector2 = get_local_mouse_position()
	var base: Vector2 = Vector2(330,310)
	var n: Vector2 = Vector2.ZERO
	if Rect2(base,item_icon.size).has_point(mouse):
		n = ((mouse-base)/item_icon.size*2.0-Vector2.ONE).clamp(-Vector2.ONE,Vector2.ONE)
	item_icon.rotation_degrees = lerpf(item_icon.rotation_degrees,-2.5+n.x*4,0.18)
	item_icon.position = item_icon.position.lerp(base+n*8,0.18)


func _toggle_zoom() -> void:
	zoomed = not zoomed
	if zoom_tween != null:
		zoom_tween.kill()
	if UIManager.ui_motion_enabled():
		zoom_tween = create_tween().bind_node(item_icon)
		zoom_tween.tween_property(item_icon,"scale",Vector2.ONE*(1.45 if zoomed else 1.0),0.16)
	else:
		item_icon.scale = Vector2.ONE*(1.45 if zoomed else 1.0)
