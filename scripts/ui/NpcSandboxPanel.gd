extends Control

const AVATAR_SHADER: Shader = preload("res://shaders/avatar_circle_feather.gdshader")

var _showing_relations := false
var _map := Control.new()
var _toggle: Button
var _buttons := {}
var avatars: Control
var detail: Control
var selected_npc: String = ""
var avatar_material: ShaderMaterial


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar_material = ShaderMaterial.new()
	avatar_material.shader = AVATAR_SHADER
	_map.name = "Courtyard"
	add_child(_map)
	if UIManager.has_skin_asset("npc_map_foldout"):
		UIManager.make_skin_layer(_map,"npc_map_foldout","",Rect2(280,215,960,640),"NpcMapFoldout")
	else:
		UIManager.make_texture(_map, "res://assets/scenes/building_a_day.png", Rect2(495, 365, 740, 470))
		UIManager.make_texture(_map, "res://assets/ui/boards/bg_npc_sandbox.png", Rect2(245, 145, 1190, 830), "SandboxBg")
	UIManager.dark_label(UIManager.make_label(self, "家属院 · 人物档案", Rect2(510, 125, 500, 60), 34, Color("f3e4c6")))
	var households: Array[String] = []
	for npc: Dictionary in NpcManager.npcs_by_id.values():
		var house: String = String(npc["household_id"])
		if house != "none" and house not in households:
			households.append(house)
	for index: int in range(households.size()):
		var house: String = households[index]
		var residents: Array[Dictionary] = NpcManager.get_npcs_by_household(house)
		var coords: Array = GameConfig.get_section("ui_visual").npc_sandbox.household_map_rects[house]
		var marker := UIManager.make_button(_map, String(residents[0]["name"]) + "家", Rect2(coords[0],coords[1],coords[2],coords[3]), _select_house.bind(house), UIManager.skin_path("choice_strip","res://assets/ui/retro_pack/btn_metal_plate.png"))
		marker.add_theme_font_size_override("font_size", 18)
		marker.clip_text = true
	avatars = Control.new()
	avatars.name = "TopAvatarCluster"
	add_child(avatars)
	detail = Control.new()
	detail.name = "RightPolaroidDetail"
	add_child(detail)
	_toggle = UIManager.make_button(self, "人物关系", Rect2(300, 845, 230, 135), _show_known_npcs, "res://assets/ui/widgets/tab_flipover.png")


	for state: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		_toggle.add_theme_color_override(state,Color("30291f") if state == "font_color" else Color("1e1610"))


func _select_house(house: String) -> void:
	_show_avatars(NpcManager.get_npcs_by_household(house))


func _show_known_npcs() -> void:
	_showing_relations = not _showing_relations
	_map.visible = not _showing_relations
	_toggle.text = "返回院落地图" if _showing_relations else "人物关系"
	var known: Array[Dictionary] = []
	if not _showing_relations:
		_show_avatars(known)
		return
	for npc: Dictionary in NpcManager.npcs_by_id.values():
		if NpcManager.is_npc_met(String(npc["id"])):
			known.append(npc)
	_show_avatars(known)


func _show_avatars(npcs: Array[Dictionary]) -> void:
	for child: Node in avatars.get_children():
		avatars.remove_child(child)
		child.queue_free()
	_buttons.clear()
	var grid := GridContainer.new()
	if _showing_relations:
		var paper := Panel.new()
		paper.position = Vector2(290,195)
		paper.size = Vector2(980,635)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("d8c398f5")
		style.border_color = Color("735130")
		style.set_border_width_all(3)
		style.set_corner_radius_all(8)
		paper.add_theme_stylebox_override("panel", style)
		avatars.add_child(paper)
		UIManager.make_label(paper,"已结识人物总览（%d / %d）" % [npcs.size(),NpcManager.npcs_by_id.size()],Rect2(0,8,980,52),26)
		var scroll := ScrollContainer.new()
		scroll.name = "NpcRelationsScroll"
		scroll.position = Vector2(12,68)
		scroll.size = Vector2(960,550)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		paper.add_child(scroll)
		UIManager.apply_retro_scrollbar_theme(scroll)
		grid.columns = 6
		grid.add_theme_constant_override("h_separation",18)
		grid.add_theme_constant_override("v_separation",24)
		scroll.add_child(grid)
	else:
		grid.free()
	for index: int in range(npcs.size()):
		var npc: Dictionary = npcs[index]
		var npc_id: String = String(npc["id"])
		var met: bool = NpcManager.is_npc_met(npc_id)
		var icon_path: String = String(npc["avatar_path"]) if met else UIManager.skin_path("avatar_unknown","res://assets/placeholders/avatars/unknown_silhouette_256.png")
		var cell := Control.new()
		cell.custom_minimum_size = Vector2(142,136)
		if _showing_relations:
			grid.add_child(cell)
		else:
			avatars.add_child(cell)
			cell.position = Vector2(330 + (index % 6)*150,660 + (index / 6)*138)
		var button := UIManager.make_button(cell, "", Rect2(23,8,96,96), _display_npc.bind(npc_id), icon_path)
		_buttons[npc_id] = button
		var avatar_texture := button.get_child(0) as TextureRect
		avatar_texture.position = Vector2(16,13)
		avatar_texture.size = Vector2(64,70)
		avatar_texture.material = avatar_material
		var frame_path := "res://assets/ui/retro_pack/frame_avatar_known.png" if met else "res://assets/ui/retro_pack/frame_avatar_locked.png"
		UIManager.make_nine_patch(button,frame_path,Rect2(0,-10,96,116),Vector4(17,19,17,17),1.2)
		UIManager.make_label(cell,String(npc["name"]) if met else "未结识",Rect2(0,104,142,32),18)


func _display_npc(npc_id: String) -> void:
	selected_npc = npc_id
	for id: String in _buttons:
		_buttons[id].modulate = Color("a9dcdf") if id == npc_id else Color.WHITE
	for child: Node in detail.get_children():
		detail.remove_child(child)
		child.queue_free()
	UIManager.make_texture(detail, "res://assets/ui/boards/card_note_detail.png", Rect2(1355, 220, 390, 560))
	if not NpcManager.is_npc_met(npc_id):
		UIManager.make_label(detail, "尚未结识\n在街景中与此人交互以解锁档案", Rect2(1400, 432, 300, 245), 24)
		return
	var npc: Dictionary = NpcManager.npcs_by_id[npc_id]
	var avatar: TextureRect = UIManager.make_texture(detail, String(npc["avatar_path"]), Rect2(1460, 270, 175, 175))
	avatar.material = avatar_material
	var notes: PackedStringArray = []
	for note: String in LoopSaveManager.get_notes(npc_id):
		notes.append(note)
	var age: String = str(int(npc["age"])) if npc["age"] is float or npc["age"] is int else String(npc["age"])
	UIManager.make_label(detail, "%s · %s岁\n%s\n好感 %d / 100\n%s" % [npc["name"], age, npc["relation"], NpcManager.get_affection(npc_id), "\n".join(notes)], Rect2(1400, 432, 300, 245), 21)
	var gift_scroll: ScrollContainer = ScrollContainer.new()
	gift_scroll.name = "GiftScroll"
	gift_scroll.position = Vector2(1360,776)
	gift_scroll.size = Vector2(380,152)
	gift_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail.add_child(gift_scroll)
	UIManager.apply_retro_scrollbar_theme(gift_scroll)
	var gift_list: VBoxContainer = VBoxContainer.new()
	gift_list.name = "GiftList"
	gift_list.add_theme_constant_override("separation",6)
	gift_scroll.add_child(gift_list)
	for item_id: String in LoopSaveManager.get_inventory():
		var item: Dictionary = GameConfig.get_item_def(item_id)
		if item.get("category", "") == "gift":
			var gift: Button = UIManager.make_button(gift_list, "赠送" + String(item["name"]), Rect2(0,0,360,50), _give_gift.bind(npc_id, item_id))
			gift.custom_minimum_size = Vector2(360,50)


func _give_gift(npc_id: String, item_id: String) -> void:
	if NpcManager.give_gift(npc_id, item_id):
		_display_npc(npc_id)
