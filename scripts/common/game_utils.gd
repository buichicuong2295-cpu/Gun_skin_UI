## GameUtils — ported subset of src/utils/GameUtils.js (+ ITEM_CONFIG.getAnimFrames from ItemConstants.js,
## Utility.getWorldPosition from base/Utility.js)
## Positions are Cocos points (y up) like the JS API: in the parent's space, or world = from the screen's bottom-left.
class_name GameUtils
extends RefCounted


## gc.getFlag(country) (GameConfig.js): flag frame of a LOCATION_CODE (ShopConstant.js); "" for VN / unknown
## (LOCATION_CODE.CN is undefined in the JS client, so China never matches)
const _FLAGS := {6: "Malaysia_Flag.png", 2: "Myanmar_Flag.png", 3: "Thai_Flag.png", 4: "Phi_Flag.png",
	5: "Indo_Flag.png", 16: "Brazil_Flag.png", 41: "Mexico_Flag.png", 42: "US_Flag.png", 7: "Singapore_Flag.png",
	18: "Argentina_Flag.png", 19: "Chile_Flag.png", 20: "Peru_Flag.png", 22: "Colombia_Flag.png", 132: "Spanish_Flag.png",
	17: "Pt_Flag.png", 101: "India_Flag.png", 131: "Russia_Flag.png", 8: "SA_Flag.png", 9: "KW_Flag.png", 10: "AE_Flag.png",
	12: "EG_Flag.png", 11: "TR_Flag.png", 104: "PK_Flag.png", 102: "KH_Flag.png", 103: "LA_Flag.png", 105: "TW_Flag.png"}


static func getFlag(country: int) -> String:
	return _FLAGS.get(country, "")


## ITEM_CONFIG.getAnimFrames(itemID): frames of the flying icon (collectItems)
static func getAnimFrames(itemID: int) -> Array:
	var A: Dictionary = ItemConstants.ITEM_CONFIG_ANIMATION
	match itemID:
		ItemConstants.ITEM_ID.GOLD:
			return A["COIN"]
		ItemConstants.ITEM_ID.GEM:
			return A["GEM"]
		ItemConstants.ITEM_ID.EXP:
			return A["EXP"]
		ItemConstants.ITEM_ID.MEDAL:
			return A["MEDAL"]
		ItemConstants.ITEM_ID.RANKING_POINT:
			return A["RANKING_POINT"]
	return [ItemUtils.getItemImage(itemID)]


## _getItemAmountForCollectingAmin(itemID, amount): number of flying icons
static func _getItemAmountForCollectingAmin(itemID: int, itemAmount: float) -> int:
	if itemID == ItemConstants.ITEM_ID.GOLD:
		itemAmount = ceilf(itemAmount / 1000.0)
	elif checkItemUseTime(itemID):
		return 1
	return int(minf(itemAmount, 15))


## ItemsManager.checkItemUseTime: items counted in time (amount = expire time)
static func checkItemUseTime(itemID: int) -> bool:
	return InventoryUtils.checkItemUseTime(itemID)


## createTextItem(itemID, amount, sign, num): "+1,000" + item icon, default font 30, black outline 2
static func createTextItem(itemID: int, itemAmount: float, sign: String, num: int = 13) -> TextWithIcon:
	var text := sign + StrUtils.formatNumber(itemAmount, num)
	var txt := TextWithIcon.create(text, Utility.getDefaultFont(), 30, ItemUtils.getItemImage(itemID))
	txt.enableOutline(Color.BLACK, 2)
	_fitIconHeight(txt)
	return txt


## TextWithIcon.fitIconHeight: icon scaled to the text height
static func _fitIconHeight(txt: TextWithIcon) -> void:
	var ih := txt._icon.size.y
	if ih > 0:
		txt.setIconScale(txt._text.get_minimum_size().y / ih)


## formatTextAmountItem(itemId, amount, maxCharacter, useCharMulti): "x1.2K"
## TODO(GĐ3): eternal items (txt_eternal) / time items (formatTextExpireTime)
static func formatTextAmountItem(itemId: int, itemAmount: float, maxCharacter: int = 5, useCharMulti: bool = true) -> String:
	return ("x" if useCharMulti else "") + MeowUtils.formatNumber(itemAmount, maxCharacter, true)


## animEarnItem(itemID, amount, parent, pos, delay, zOrder, num, useSound, maxCharacters): "+amount" with the item
## icon at pos (Cocos, parent space), flies up 50 px and back (ActionUtils.earnItem), kept inside the window
static func animEarnItem(itemID: int, itemAmount: float, parent: Node, pos: Vector2, delay: float = 0.0, zOrder: int = 0,
		num: int = 4, useSound: bool = true, maxCharacters: int = 7) -> TextWithIcon:
	if not is_instance_valid(parent):
		return null
	var txt := createTextItem(itemID, itemAmount, "+", 9)
	if itemAmount == 0:
		txt.setString("+")
	elif itemAmount < 0:
		txt.setString("-" + MeowUtils.formatNumber(absf(itemAmount), maxCharacters, true))
	else:
		txt.setString(formatTextAmountItem(itemID, itemAmount, maxCharacters).replace("x", "+"))
	txt.z_index = zOrder
	parent.add_child(txt)
	# keep the text on screen (Cocos world space; earnItem goes 50 px up, so 50 more at the top)
	var win := getWinSize(parent)
	var w := txt.getWidth()
	var h := txt._text.get_minimum_size().y
	var world := toWorld(parent, pos)
	if world.x - w * 0.5 < 5:
		world.x = w * 0.5 + 5
	elif world.x + w * 0.5 > win.x - 5:
		world.x = win.x - w * 0.5 - 5
	if world.y - h * 0.5 < 5:
		world.y = h * 0.5 + 5
	elif world.y + h * 0.5 + 50 > win.y - 5:
		world.y = win.y - h * 0.5 - 50 - 5
	txt.position = toLocal(parent, world)
	ActionUtils.earnItem(txt, delay)
	if useSound:
		parent.get_tree().create_timer(delay).timeout.connect(func(): Sound.playSoundEffect(SoundEffects.penalty_collect_gift))
	return txt


# ──────────────────────── Coordinates (Cocos <-> Godot) ────────────────────────

## cc.winSize: the visible design area (the screen's, also for a node not in the tree yet)
static func getWinSize(node: Node) -> Vector2:
	if node and node.is_inside_tree():
		return node.get_viewport().get_visible_rect().size
	return RoomUtil.WIN_SIZE


## Utility.getWorldPosition(node): the node's anchor point (pivot) in Cocos world space
static func getWorldPosition(node: CanvasItem) -> Vector2:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return Vector2.ZERO
	var local := (node as Control).pivot_offset if node is Control else Vector2.ZERO
	var g := node.get_global_transform() * local
	return Vector2(g.x, getWinSize(node).y - g.y)


## Cocos world point -> Godot local position in parent (what `position` of a zero-size child must be)
static func toLocal(parent: Node, world: Vector2) -> Vector2:
	var g := Vector2(world.x, getWinSize(parent).y - world.y)
	if parent is CanvasItem:
		return (parent as CanvasItem).get_global_transform().affine_inverse() * g
	return g


## Cocos world point -> Cocos point in parent space (parent.convertToNodeSpace)
static func toNodeSpace(parent: Node, world: Vector2) -> Vector2:
	var l := toLocal(parent, world)
	if parent is Control:
		return Vector2(l.x, (parent as Control).size.y - l.y)
	return Vector2(l.x, -l.y)


static var _grayMat: ShaderMaterial = null


## meow.cc.setGrayScaleEnabled(node, enabled): gray shader on the node (children use their parent's material)
static func setGrayScaleEnabled(node: CanvasItem, enabled: bool) -> void:
	if not is_instance_valid(node):
		return
	if _grayMat == null:
		_grayMat = ShaderMaterial.new()
		_grayMat.shader = load("res://shaders/grayscale.gdshader")
	node.material = _grayMat if enabled else null
	for c in node.get_children():
		if c is CanvasItem:
			(c as CanvasItem).use_parent_material = enabled


## UIUtils.initPressableWidget(widget, onPressed): scale 0.9 while held, click sound, callback on release inside
## a touch event to handle: not the first finger's touch while Godot emulates the mouse from it (the default,
## input_devices/pointing/emulate_mouse_from_touch), else every tap reaches a gui_input twice (the emulated
## InputEventMouseButton first, then this InputEventScreenTouch, in another coordinate space): actions ran twice
## (toggles flipped back) or the tap was dropped (press / release positions from the two streams)
static func isRealTouch(e: InputEvent) -> bool:
	return e is InputEventScreenTouch and not ((e as InputEventScreenTouch).index == 0 and Input.is_emulating_mouse_from_touch())


static func initPressableWidget(widget: Control, onPressed: Callable, useSound: bool = true) -> void:
	if not is_instance_valid(widget):
		return
	widget.mouse_filter = Control.MOUSE_FILTER_STOP
	var base := widget.scale
	widget.gui_input.connect(func(e: InputEvent):
		if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
			return
		widget.pivot_offset = widget.size * 0.5
		if e.pressed:
			widget.scale = base * 0.9
			if useSound:
				Sound.playSoundEffect(SoundEffects.button_click)
		else:
			# e.position is in the pressed (0.9) widget's space: back to its own size, else a release near the edge of a
			# wide widget (600 px: 30 px each side) was outside it (ccui fires the tap while the touch stays highlighted)
			var p: Vector2 = widget.pivot_offset + (e.position - widget.pivot_offset) * widget.scale / base \
				if base.x != 0 and base.y != 0 else e.position
			widget.scale = base
			# in a list that was dragged since the press: no tap (ccui.ScrollView cancels its children's touch)
			if Rect2(Vector2.ZERO, widget.size).has_point(p) and not ScrollList.dragCancels(widget):
				onPressed.call())


## UIUtils.initPressableWithScaleAttachedNode(widget, onPressed, attachedNode): attachedNode at 0.97 of its scale while
## the widget is held, the callback on release inside it (no sound)
static func initPressableWithScaleAttachedNode(widget: Control, onPressed: Callable, attachedNode: CanvasItem) -> void:
	if not is_instance_valid(widget) or not is_instance_valid(attachedNode):
		return
	widget.mouse_filter = Control.MOUSE_FILTER_STOP
	var current := [attachedNode.get("scale")]
	widget.gui_input.connect(func(e: InputEvent):
		if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or not is_instance_valid(attachedNode):
			return
		if e.pressed:
			current[0] = attachedNode.get("scale")
			attachedNode.set("scale", current[0] * 0.97)
		else:
			attachedNode.set("scale", current[0])
			if Rect2(Vector2.ZERO, widget.size).has_point(e.position) and not ScrollList.dragCancels(widget):
				onPressed.call())


## Cocos point in parent space -> Cocos world point
static func toWorld(parent: Node, p: Vector2) -> Vector2:
	var local := UIUtils.cocosToLocal(parent, p)
	var g := (parent as CanvasItem).get_global_transform() * local if parent is CanvasItem else local
	return Vector2(g.x, getWinSize(parent).y - g.y)


## GameUtils.collectItem(itemID, amount, fromPos, desNode, parent, delay, callback, maxCharacters): icons burst at
## fromPos (Cocos world; null = screen centre) and fly to desNode, which pulses on each arrival; "+N" earn text at
## the end. parent (default: the current screen) must sit at the world origin (Cocos world = its points).
static func collectItem(itemID: int, itemAmount: float, fromPos, desNode: CanvasItem, parent: Node = null,
		delay: float = 0.0, callback: Callable = Callable(), maxCharacters: int = 7) -> void:
	if parent == null:
		parent = ScreenMgr.getCurrScreen()
	if not is_instance_valid(parent):
		return
	if not is_instance_valid(desNode):
		# nowhere to fly still reports done: the caller may wait for the callback to run its next step
		if callback.is_valid():
			var t := parent.create_tween()
			t.tween_interval(maxf(delay, 0.0))
			t.tween_callback(callback)
		return
	var win := getWinSize(parent)
	var from: Vector2 = fromPos if fromPos != null else win * 0.5
	var frames := getAnimFrames(itemID)
	var amount := _getItemAmountForCollectingAmin(itemID, itemAmount)
	var toPos := getWorldPosition(desNode)
	var itemCallback := func():
		if not is_instance_valid(desNode) or desNode.has_meta(&"_collectPulse"):
			return
		desNode.set_meta(&"_collectPulse", true)
		if desNode is Control:
			(desNode as Control).pivot_offset = (desNode as Control).size * 0.5
		var s: Vector2 = desNode.scale
		var t := desNode.create_tween()
		t.tween_property(desNode, "scale", s + Vector2(0.15, 0.15), 0.05)
		t.tween_property(desNode, "scale", s, 0.05)
		t.tween_callback(func(): desNode.remove_meta(&"_collectPulse"))
	var onFinish := func():
		animEarnItem(itemID, itemAmount, parent, toPos, 0, 0, 4, true, maxCharacters)
		if callback.is_valid():
			callback.call()
	ActionUtils.collectItems(parent, RewardActions.COLLECTING_ANIM_PREFIX + str(itemID), frames, amount, from, toPos,
		itemCallback, 1.0, RewardActions.ICON_DESIGN_SIZE, null, onFinish, Callable(), delay)


## setItemIcon(image, itemId): the item's config icon on image; nothing when the id has no config
static func setItemIcon(image: Control, itemId: int) -> void:
	if not is_instance_valid(image) or not itemId:
		return
	var item := ItemsManager.getInstance().getItemConfig(itemId)
	if not item:
		return
	UIUtils.loadTexture(image, item.getIcon())
