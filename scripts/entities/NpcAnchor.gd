class_name NpcAnchor
extends InteractHotspot

var npc_id: String = ""


func _ready() -> void:
	super._ready()
	var npc: Dictionary = NpcManager.npcs_by_id.get(npc_id, {})
	var avatar: Sprite2D = $AvatarSprite
	avatar.texture = load(String(npc.get("avatar_path", "res://assets/placeholders/avatars/unknown_silhouette_256.png"))) as Texture2D
	avatar.scale = Vector2(0.5, 0.5)
	avatar.position.y = -100
	caption.position.y = -12
