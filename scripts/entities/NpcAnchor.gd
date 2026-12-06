class_name NpcAnchor
extends InteractHotspot

# NPC 的鼠标与 E 键处理继承公共热区入口，统一走近后触发交互。
var npc_id: String = ""


func _ready() -> void:
	super._ready()
	var npc: Dictionary = NpcManager.npcs_by_id.get(npc_id, {})
	var avatar: Sprite2D = $AvatarSprite
	avatar.texture = load(String(npc.get("avatar_path", "res://assets/placeholders/avatars/unknown_silhouette_256.png"))) as Texture2D
	avatar.scale = Vector2(0.5, 0.5)
	avatar.position.y = -100
	caption_base_y = -12.0
	caption.position.y = caption_base_y
