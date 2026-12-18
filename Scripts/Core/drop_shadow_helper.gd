class_name DropShadowHelper

static func attach(sprite : Sprite2D, offset : Vector2 = Vector2(4.0, 6.0), alpha : float = 0.15) -> Sprite2D:
	if sprite == null or sprite.texture == null:
		return null
	var tree : SceneTree = sprite.get_tree()
	if tree != null:
		var sm : SaveManagerApi = tree.root.get_node_or_null("SaveManager") as SaveManagerApi
		if sm != null and sm.amoled_mode:
			return null
		var g : Globals = tree.root.get_node_or_null("Global") as Globals
		if g != null and not g.shadows_enabled:
			return null
	var shadow : Sprite2D = Sprite2D.new()
	shadow.name = "DropShadow"
	shadow.texture = sprite.texture
	shadow.show_behind_parent = true
	var sx : float = sprite.scale.x if absf(sprite.scale.x) > 0.001 else 1.0
	var sy : float = sprite.scale.y if absf(sprite.scale.y) > 0.001 else 1.0
	shadow.position = Vector2(offset.x / sx, offset.y / sy).rotated(-sprite.rotation)
	shadow.modulate = Color(0.0, 0.0, 0.0, alpha)
	sprite.add_child(shadow)
	return shadow
