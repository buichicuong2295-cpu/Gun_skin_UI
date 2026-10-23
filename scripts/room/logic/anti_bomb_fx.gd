## AntiBombFx — the visuals of src/game/room/logic/fish/FishAntiBombBehavior.js shared by the fish and the jackpot:
## the shield (three additive glows, about 3 s) and the mocking emoticon bubble (4 s).
class_name AntiBombFx
extends RefCounted


## shieldUp: on `parent` at `center` (its local point)
static func shieldUp(parent: Node, center: Vector2 = Vector2.ZERO) -> Node2D:
	if parent == null:
		return null
	var old := parent.get_node_or_null("nodeShield")
	if old:  # detach + queue_free: never free() a node that may be processing now (see FrameAnim.play)
		parent.remove_child(old)
		old.queue_free()
	var node := Node2D.new()
	node.name = "nodeShield"
	node.position = center
	CCZOrder.addChild(parent, node, 0)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var glow := func(frame: String, s: float) -> Sprite2D:
		var sp := Sprite2D.new()
		sp.name = "sprite"
		sp.texture = ResMgr.getFrame(frame)
		sp.material = mat
		sp.modulate.a = 0
		sp.scale = Vector2.ONE * s
		node.add_child(sp)
		return sp
	var g1: Sprite2D = glow.call("animation_glow_01.png", 0.1)
	var t1 := g1.create_tween()
	t1.tween_interval(0.5)
	t1.tween_property(g1, "modulate:a", 1.0, 2 / 3.0)
	t1.tween_property(g1, "modulate:a", 0.0, 7 / 6.0)
	t1.tween_callback(g1.queue_free)
	var s1 := g1.create_tween()
	s1.tween_property(g1, "scale", Vector2.ONE, 4 / 3.0)
	s1.tween_property(g1, "scale", Vector2.ONE * 1.8, 5 / 3.0)
	var g3: Sprite2D = glow.call("animation_glow_03.png", 0.1)
	var t3 := g3.create_tween()
	t3.tween_interval(1 / 3.0)
	t3.tween_property(g3, "modulate:a", 1.0, 1.0)
	t3.tween_property(g3, "modulate:a", 100 / 255.0, 7 / 6.0)
	t3.tween_property(g3, "modulate:a", 0.0, 0.5)
	t3.tween_callback(g3.queue_free)
	var s3 := g3.create_tween()
	s3.tween_interval(1 / 6.0)
	s3.tween_property(g3, "scale", Vector2.ONE, 5 / 6.0)
	s3.tween_property(g3, "scale", Vector2.ONE * 1.5, 2 / 3.0)
	var g2: Sprite2D = glow.call("animation_glow_02.png", 1.0)
	var t2 := g2.create_tween()
	t2.tween_interval(1.0)
	t2.tween_property(g2, "modulate:a", 1.0, 1 / 3.0)
	t2.tween_property(g2, "modulate:a", 0.0, 2 / 3.0)
	t2.tween_callback(g2.queue_free)
	var s2 := g2.create_tween()
	s2.tween_interval(4 / 3.0)
	s2.tween_property(g2, "scale", Vector2.ONE * 1.8, 5 / 3.0)
	return node


## emoTroll: the bubble (common_chat_speed 9-slice 230 x 180, anchor (0.21, 0), x0.85, alpha 160) with the emoticon,
## on `host` at `center`; `rotation` keeps it upright; `left` = the bubble on the left (the fish is on the right half)
static func emoTroll(host: Node, png: String, center: Vector2, rotation: float, left: bool) -> Node2D:
	if host == null or png == "":
		return null
	var node := host.get_node_or_null("nodeEmo") as Node2D
	if node == null:
		node = Node2D.new()
		node.name = "nodeEmo"
		CCZOrder.addChild(host, node, 1)
		var bg := NinePatchRect.new()
		bg.name = "imgBg"
		bg.texture = ResMgr.getFrame("common_chat_speed.png")
		bg.patch_margin_left = 57
		bg.patch_margin_top = 57
		bg.patch_margin_right = 57
		bg.patch_margin_bottom = 57
		bg.size = Vector2(230, 180)
		bg.pivot_offset = Vector2(230 * 0.21, 180)
		bg.scale = Vector2.ONE * 0.85
		bg.modulate.a = 160 / 255.0
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.add_child(bg)
		var emo := Sprite2D.new()
		emo.name = "imgEmo"
		emo.texture = ResMgr.getFrame(png)
		node.add_child(emo)
	node.position = center
	layout(node, rotation, left)
	node.scale = Vector2.ONE * 0.3
	if node.has_meta(&"tween"):
		(node.get_meta(&"tween") as Tween).kill()
	var t := node.create_tween()
	node.set_meta(&"tween", t)
	t.tween_property(node, "scale", Vector2.ONE * 1.1, 0.25)
	t.tween_property(node, "scale", Vector2.ONE, 0.25)
	t.tween_interval(3.5)
	t.tween_callback(node.queue_free)
	return node


## _updateLayoutType: bubble at (+-130, 100), emoticon 55 / 95 further (Cocos, y up)
static func layout(node: Node2D, rotation: float, left: bool) -> void:
	node.rotation_degrees = rotation
	var pos := Vector2(-130, 100) if left else Vector2(130, 100)
	var emoOff := Vector2(55, 95)
	var bg := node.get_node("imgBg") as NinePatchRect
	bg.position = Vector2(pos.x, -pos.y) - bg.pivot_offset
	bg.scale.x = -absf(bg.scale.x) if left else absf(bg.scale.x)  # setFlippedX
	var emo := node.get_node("imgEmo") as Sprite2D
	emo.position = Vector2(pos.x - emoOff.x if left else pos.x + emoOff.x, -(pos.y + emoOff.y))
