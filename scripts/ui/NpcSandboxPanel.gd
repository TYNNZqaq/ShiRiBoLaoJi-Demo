extends Control

const AVATAR_SHADER: Shader = preload("res://shaders/avatar_circle_feather.gdshader")

var avatars: Control
var detail: Control
var selected_npc: String = ""
var avatar_material: ShaderMaterial


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar_material = ShaderMaterial.new()
	avatar_material.shader = AVATAR_SHADER
	if UIManager.has_skin_asset("npc_map_foldout"):
		UIManager.make_skin_layer(self,"npc_map_foldout","",Rect2(280,215,960,640),"NpcMapFoldout")
	else:
		UIManager.make_texture(self, "res://assets/scenes/building_a_day.png", Rect2(495, 365, 740, 470))
		UIManager.make_texture(self, "res://assets/ui/boards/bg_npc_sandbox.png", Rect2(245, 145, 1190, 830), "SandboxBg")
	UIManager.make_label(self, "家属院 · 人物档案", Rect2(560, 125, 650, 70), 34, Color("f3e4c6"))
	var households: Array[String] = []
	for npc: Dictionary in NpcManager.npcs_by_id.values():
		var house: String = String(npc["household_id"])
		if house != "none" and house not in households:
			households.append(house)
	for index: int in range(households.size()):
		var house: String = households[index]
		var residents: Array[Dictionary] = NpcManager.get_npcs_by_household(house)
		UIManager.make_button(self, String(residents[0]["name"]) + "家", Rect2(470 + (index % 3) * 240, (420 if UIManager.has_skin_asset("npc_map_foldout") else 400) + (index / 3) * 135, 200 if UIManager.has_skin_asset("npc_map_foldout") else 220, 64 if UIManager.has_skin_asset("npc_map_foldout") else 90), _select_house.bind(house), UIManager.skin_path("choice_strip","res://assets/ui/retro_pack/btn_metal_plate.png"))
	avatars = Control.new()
	avatars.name = "TopAvatarCluster"
	add_child(avatars)
	detail = Control.new()
	detail.name = "RightPolaroidDetail"
	add_child(detail)
	UIManager.make_button(self, "人物关系", Rect2(300, 845, 230, 135), _show_known_npcs, "res://assets/ui/widgets/tab_flipover.png")


func _select_house(house: String) -> void:
	_show_avatars(NpcManager.get_npcs_by_household(house))


func _show_known_npcs() -> void:
	var known: Array[Dictionary] = []
	for npc: Dictionary in NpcManager.npcs_by_id.values():
		if NpcManager.is_npc_met(String(npc["id"])):
			known.append(npc)
	_show_avatars(known)


func _show_avatars(npcs: Array[Dictionary]) -> void:
	for child: Node in avatars.get_children():
		avatars.remove_child(child)
		child.queue_free()
	var cols: int = 11 if npcs.size() > 9 else 9
	var step_x: int = 96 if npcs.size() > 9 else 125
	var step_y: int = 112 if npcs.size() > 9 else 130
	var start_y: int = 175 if npcs.size() > 11 else 220
	for index: int in range(npcs.size()):
		var npc: Dictionary = npcs[index]
		var npc_id: String = String(npc["id"])
		var met: bool = NpcManager.is_npc_met(npc_id)
		var icon_path: String = String(npc["avatar_path"]) if met else UIManager.skin_path("avatar_unknown","res://assets/placeholders/avatars/unknown_silhouette_256.png")
		var px: int = 415 + (index % cols) * step_x
		var py: int = start_y + (index / cols) * step_y
		var size_px: int = 82 if npcs.size() > 9 else 96
		var button: Button = UIManager.make_button(avatars, "", Rect2(px, py, size_px, size_px), _display_npc.bind(npc_id), icon_path)
		var avatar_texture: TextureRect = button.get_child(0) as TextureRect
		avatar_texture.position = Vector2(18, 12) if npcs.size() > 9 else Vector2(22, 15)
		avatar_texture.size = Vector2(46, 56) if npcs.size() > 9 else Vector2(53, 66)
		avatar_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		avatar_texture.material = avatar_material
		var frame_path: String = "res://assets/ui/retro_pack/frame_avatar_known.png" if met else "res://assets/ui/retro_pack/frame_avatar_locked.png"
		UIManager.make_nine_patch(button, frame_path, Rect2(0, -10, size_px, size_px + 20), Vector4(17, 19, 17, 17), 1.0 if npcs.size() > 9 else 1.2)
		UIManager.make_label(avatars, String(npc["name"]) if met else "未结识", Rect2(px - 10, py + size_px - 2, size_px + 20, 32), 15 if npcs.size() > 9 else 18)


func _display_npc(npc_id: String) -> void:
	selected_npc = npc_id
	for child: Node in detail.get_children():
		detail.remove_child(child)
		child.queue_free()
	UIManager.make_texture(detail, "res://assets/ui/boards/card_note_detail.png", Rect2(1355, 220, 390, 560))
	if not NpcManager.is_npc_met(npc_id):
		UIManager.make_label(detail, "尚未结识\n在街景中与此人交互以解锁档案", Rect2(1410, 455, 280, 245), 24)
		return
	var npc: Dictionary = NpcManager.npcs_by_id[npc_id]
	var avatar: TextureRect = UIManager.make_texture(detail, String(npc["avatar_path"]), Rect2(1460, 270, 175, 175))
	avatar.material = avatar_material
	var notes: PackedStringArray = []
	for note: String in LoopSaveManager.get_notes(npc_id):
		notes.append(note)
	var age: String = str(int(npc["age"])) if npc["age"] is float or npc["age"] is int else String(npc["age"])
	UIManager.make_label(detail, "%s · %s岁\n%s\n好感 %d / 100\n%s" % [npc["name"], age, npc["relation"], NpcManager.get_affection(npc_id), "\n".join(notes)], Rect2(1410, 455, 280, 245), 21)
	var gift_scroll: ScrollContainer = ScrollContainer.new()
	gift_scroll.name = "GiftScroll"
	gift_scroll.position = Vector2(1360,790)
	gift_scroll.size = Vector2(380,120)
	gift_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail.add_child(gift_scroll)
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
