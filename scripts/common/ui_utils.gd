## UIUtils — ported subset of src/utils/UIUtils.js + Cocos-position helpers for converted layouts.
## Cocos code sets positions in parent space, y up, at the node's anchor point. In converted scenes the anchor
## point is pivot_offset (csd2tscn), and percent-positioned widgets are anchored at that fraction of the parent.
## These helpers write a Cocos position so the layout stays consistent with how the node was converted.
class_name UIUtils
extends RefCounted


## loadingBar.setScale9Enabled(true) + setCapInsets(cocos rect x, y, w, h of the frame): the filled part is a 9-slice
## (UIUtils.setCapInsets(bar, n) = Rect2(n, n, w - 2n, h - 2n))
static func setLoadingBarCapInsets(bar: TextureProgressBar, caps: Rect2) -> void:
	var ts := bar.texture_progress.get_size() if bar.texture_progress else Vector2.ZERO
	bar.nine_patch_stretch = true
	bar.stretch_margin_left = int(caps.position.x)
	bar.stretch_margin_top = int(caps.position.y)
	bar.stretch_margin_right = int(maxf(ts.x - caps.end.x, 0))
	bar.stretch_margin_bottom = int(maxf(ts.y - caps.end.y, 0))


## the node's anchor point (Cocos) in its rect: pivot_offset + pivot_offset_ratio * size (csd2tscn writes the ratio for
## a turned / scaled node: GuiUserInRoom label_Level, 0.5 x 0.5 with a zero pivot_offset, sat 75 px right)
static func pivotOf(node: Control) -> Vector2:
	return node.pivot_offset + node.pivot_offset_ratio * node.size


## node.x = x (Cocos, anchor point)
static func setCocosX(node: Control, x: float) -> void:
	var parent := node.get_parent() as Control
	var pw := parent.size.x if parent else 0.0
	if node.anchor_left == node.anchor_right and node.anchor_left != 0.0 and pw > 0:
		# percent-positioned: move the anchor, keep the offsets around it
		var w := node.offset_right - node.offset_left
		node.anchor_left = x / pw
		node.anchor_right = x / pw
		node.offset_left = -pivotOf(node).x
		node.offset_right = node.offset_left + w
	else:
		node.position.x = x - pivotOf(node).x


## node.y = y (Cocos, y up, anchor point)
static func setCocosY(node: Control, y: float) -> void:
	var parent := node.get_parent() as Control
	var ph := parent.size.y if parent else 0.0
	var gy := ph - y  # Godot y of the anchor point
	if node.anchor_top == node.anchor_bottom and node.anchor_top != 0.0 and ph > 0:
		var h := node.offset_bottom - node.offset_top
		node.anchor_top = gy / ph
		node.anchor_bottom = gy / ph
		node.offset_top = -pivotOf(node).y
		node.offset_bottom = node.offset_top + h
	else:
		node.position.y = gy - pivotOf(node).y


static func setCocosPosition(node: Control, p: Vector2) -> void:
	setCocosX(node, p.x)
	setCocosY(node, p.y)


## UIUtils.setPositionByPercent(node, px, py): position at a fraction of the parent size (Cocos y up)
static func setPositionByPercent(node: Control, px: float, py: float) -> void:
	if not is_instance_valid(node):
		return
	var parent := node.get_parent() as Control
	if parent:
		setCocosPosition(node, Vector2(parent.size.x * px, parent.size.y * py))


## ck.ImageView.loadImage(image) (src/ui/CKImageView.js): UIUtils.loadTexture (the frame's size, anchor point kept),
## then a ck.ImageView with UserData "LimitSize" (csd2tscn metadata/limit_size: setLimitSize(layout size)) shrinks to
## fit inside it: UIUtils.fitMin(img, w, h, false) (from scale 1)
static func loadImage(img: Control, frame: String) -> void:
	if not is_instance_valid(img):
		return
	Utility.reloadImageTexture(img, frame)
	if img.has_meta(&"limit_size"):
		var lim: Vector2 = img.get_meta(&"limit_size")
		img.scale = Vector2.ONE
		EventUiUtils.fitMin(img, lim.x, lim.y, false)


## UIUtils.loadTexture(img, name, PLIST_TEXTURE | LOCAL_TEXTURE)
static func loadTexture(node: Control, file_name: String, _tex_type: int = 0) -> void:
	var tex := ResMgr.getTexture(file_name)
	if tex == null:
		return
	if node is TextureRect:
		(node as TextureRect).texture = tex
	elif node is NinePatchRect:
		(node as NinePatchRect).texture = tex
	elif node is TextureButton:
		(node as TextureButton).texture_normal = tex
	# a Cocos "Empty" image (no file in the layout: the converter hides it with self_modulate.a = 0) draws once it
	# has a texture (the streak quest icon stayed invisible)
	if node.self_modulate.a == 0.0 and str(node.get_meta(&"user_data", "")).contains("Empty"):
		node.self_modulate.a = 1.0


## node.y (Cocos, y up, anchor point) for nodes converted with equal top/bottom anchors
static func getCocosY(node: Control) -> float:
	var parent := node.get_parent() as Control
	var ph := parent.size.y if parent else 0.0
	return ph - (node.position.y + pivotOf(node).y)


## node.height = h: the anchor point (pivot) stays where it is, like Cocos setContentSize
static func setCocosHeight(node: Control, h: float) -> void:
	var old_h := node.size.y
	# the anchor ratio is kept in a meta: from a zero height (an unroll animation starting at 0) pivot / size gives
	# nothing and the node grew from its top instead of its anchor (map saga paper)
	var py: float = node.pivot_offset.y / old_h if old_h > 0 else float(node.get_meta(&"_anchorRatioY", 0.0))
	node.set_meta(&"_anchorRatioY", py)
	var anchor_y := node.position.y + node.pivot_offset.y
	if node is NinePatchRect and node.has_meta(&"scale9_insets"):
		BaseNode.fitScale9Insets(node as NinePatchRect, Vector2(node.size.x, h))
	node.size.y = h
	node.pivot_offset.y = py * h
	node.position.y = anchor_y - py * h


## node.width = w (anchor point kept)
static func setCocosWidth(node: Control, w: float) -> void:
	var old_w := node.size.x
	var px: float = node.pivot_offset.x / old_w if old_w > 0 else float(node.get_meta(&"_anchorRatioX", 0.0))
	node.set_meta(&"_anchorRatioX", px)
	var anchor_x := node.position.x + node.pivot_offset.x
	if node is NinePatchRect and node.has_meta(&"scale9_insets"):
		BaseNode.fitScale9Insets(node as NinePatchRect, Vector2(w, node.size.y))
	node.size.x = w
	node.pivot_offset.x = px * w
	node.position.x = anchor_x - px * w


## node.x (Cocos, anchor point) for nodes converted with equal left/right anchors
static func getCocosX(node: Control) -> float:
	return node.position.x + pivotOf(node).x


## UIUtils.addParticleEffect(parent, file, position, removeOnFinish): position is a Cocos point in the parent
static func addParticleEffect(parent: Node, file: String, p: Vector2 = Vector2.ZERO, removeOnFinish: bool = false) -> CCParticleSystem:
	if parent == null:
		return null
	var particle := CCParticleSystem.create(file)
	particle.setAutoRemoveOnFinish(removeOnFinish)
	parent.add_child(particle)
	particle.position = cocosToLocal(parent, p)
	return particle


## a Cocos point (y up from the parent's bottom-left) -> Godot local position in that parent
static func cocosToLocal(parent: Node, p: Vector2) -> Vector2:
	if parent is Control:
		return Vector2(p.x, (parent as Control).size.y - p.y)
	return Vector2(p.x, -p.y)


## UIUtils.loadButtonTextures(button, normal, pressed, disabled): Button layouts carry StyleBoxTexture overrides
## (csd2tscn), TextureButton the texture_* slots; the button keeps its size
static func loadButtonTextures(btn: Control, normal: String, pressed: String = "", disabled: String = "", _tex_type: int = 0) -> void:
	if not is_instance_valid(btn):
		return
	var files := {"normal": normal, "hover": normal, "pressed": pressed if pressed != "" else normal,
		"disabled": disabled if disabled != "" else normal}
	if btn is TextureButton:
		var tb := btn as TextureButton
		tb.texture_normal = ResMgr.getTexture(files["normal"])
		tb.texture_hover = ResMgr.getTexture(files["hover"])
		tb.texture_pressed = ResMgr.getTexture(files["pressed"])
		tb.texture_disabled = ResMgr.getTexture(files["disabled"])
		return
	for state in files:
		var tex := ResMgr.getTexture(files[state])
		if tex == null:
			continue
		var sb := btn.get_theme_stylebox(state) as StyleBoxTexture
		sb = sb.duplicate() if sb else StyleBoxTexture.new()
		sb.texture = tex
		btn.add_theme_stylebox_override(state, sb)
