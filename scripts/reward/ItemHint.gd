## ItemHint — ported from src/base/ui/ItemHint.js (layout Ccs.ItemHint)
## Name + description bubble with an arrow. This node is the Cocos node: zero size, origin = arrow tip.
## Any tap anywhere closes it (touch listener that does not swallow), except a tap on an icon of the gift bundle grid.
## Gift bundle markers (Event15Utils.getGiftBundleHint) / showGifts: a title + a grid of item cells; a tap on a cell
## opens its own nested hint (BundleNestedHintDelegate: an ItemHintDelegate whose hint parent is this bubble).
## Wings items: a wings preview (Wings.create, super mode skins cycling) above the description.
## Gun skins: the spine preview (GunSkin.createForShop, 110 px wide, showOff) cycling its super modes every 2 s.
## TODO: endless boss gear text, blind box piece info (InventoryItemInfo),
## item attribute descriptions (ItemConfigData.getAttributesDescription not ported: falls back to the description).
## Not needed here: the wing.png sheet load / unload (_loadWingSheet: Cocos sprite frame cache; ResMgr loads frames).
class_name ItemHint
extends BaseNode

const ARROW_HEIGHT := 19.41
const IID := ItemConstants.ITEM_ID
const PREVIEW_HEIGHT := 180.0
const WINGS_PREVIEW_SCALE := 0.45
## after the -90 rotation the wings' centre is this far above the node origin (measured on royal / hulken wings)
const WINGS_CENTER_OFFSET := 155.0
const WINGS_SUPER_MODES := [0, 1, 2]
## BundleNestedHintDelegate._getHintZOrder (9999 in JS): over everything else in the bundle bubble; the nested hint
## is the bubble's last child, z 1 over it is enough (Godot z_index stops at 4096 and adds up along the parents)
const NESTED_HINT_Z := 1
## OFFER_CONSTANT.OFFER_COUPON.TEXT_COLOR / TEXT_OUTLINE_COLOR (the amount with the magic wand bonus)
const COUPON_TEXT_COLOR := "#12ff00"
const COUPON_TEXT_OUTLINE_COLOR := "#11340e"

var _isShown := false
var _isHiding := false
var _alignX := 0  # -1, 0, 1: left, center, right
var _alignY := 1  # 1, -1: top, bottom
var _offsetY := 0.0
var _itemID: int = 0
var _hintType := "item"
var _hideCallback: Callable
var _piggyVoucherInfo = null
var _tween: Tween = null

var _layoutContent: Control
var _layoutInnerContent: Control
var _imgBg: Control
var _imgArrow: Control
var _txtItemName: Label
var _txtDescription: Control  # HtmlText
var _preview: Node = null
var _previewContainer: Control = null
var _giftBundleGrid: Control = null
var _giftBundleCells: Array = []
var _nestedHintDelegate: ItemHintDelegate = null
static var _event15Utils: Script = null


static func create() -> ItemHint:
	var h := ItemHint.new()
	h._initCCS()
	return h


func _initCCS() -> void:
	name = "ItemHint"
	syncAllChild(Ccs.ItemHint)
	size = Vector2.ZERO
	_layoutContent = ui("_layoutContent")
	_layoutInnerContent = ui("_layoutInnerContent")
	_imgBg = ui("_imgBg")
	_imgArrow = ui("_imgArrow")
	_txtItemName = ui("_txtItemName")
	_txtDescription = ui("_txtDescription")
	# top anchors, same place: out of the tree the texts' parent (_layoutInnerContent, = _layoutContent) has no size
	# yet, so their bottom-anchored offsets move down by the content height (fixed by _layoutContent's offsets)
	var contentH := _layoutContent.size.y
	for n in [_txtItemName, _txtDescription]:
		var top: float = n.offset_top + n.anchor_top * contentH
		var h: float = n.offset_bottom - n.offset_top
		n.anchor_top = 0
		n.anchor_bottom = 0
		n.offset_top = top
		n.offset_bottom = top + h
	_layoutContent.anchor_top = 0
	_layoutContent.anchor_bottom = 0
	_layoutContent.set_meta(&"_originSize", _layoutContent.size)
	top()
	center()


## the touch-outside listener (swallowTouches false): any press closes a shown hint
## (an icon of the bundle grid swallows its touch in Cocos: no hide when the press is on one)
func _input(event: InputEvent) -> void:
	if _isShown and visible and event is InputEventMouseButton and event.pressed:
		if _isPressOnBundleIcon(event.position):
			return
		hide_hint()


func _isPressOnBundleIcon(p: Vector2) -> bool:
	for cell in _giftBundleCells:
		if not is_instance_valid(cell):
			continue
		var img: Control = cell.getImgItem()
		if img and img.is_visible_in_tree():
			var local: Vector2 = img.get_global_transform_with_canvas().affine_inverse() * p
			if Rect2(Vector2.ZERO, img.size).has_point(local):
				return true
	return false


func top() -> ItemHint:
	_alignY = 1
	_layoutContent.position.y = -ARROW_HEIGHT - _layoutContent.size.y
	_imgArrow.scale.y = 1
	return self


func bottom() -> ItemHint:
	_alignY = -1
	_layoutContent.position.y = ARROW_HEIGHT
	_imgArrow.scale.y = -1
	return self


func left() -> ItemHint:
	_layoutContent.position.x = -(_layoutContent.size.x * 0.5 - 40) - _layoutContent.size.x * 0.5
	_alignX = -1
	return self


func center() -> ItemHint:
	_layoutContent.position.x = -_layoutContent.size.x * 0.5
	_alignX = 0
	return self


func right() -> ItemHint:
	_layoutContent.position.x = (_layoutContent.size.x * 0.5 - 40) - _layoutContent.size.x * 0.5
	_alignX = 1
	return self


func setInfo(itemID: int) -> void:
	var config := ItemsManager.getInstance().getItemConfig(itemID)
	if not config:
		return
	setItemName(config.getName())
	setItemDescription(_getHtmlDescription(config))
	_itemID = config.getId()


## EventManager.getEventNameByToken(tokenId), set by EventManager (keeps this class free of the event code)
static var eventNameByToken: Callable


## ItemConfigData.getHtmlDescription("ItemHint") -> getCommonDescription
static func _getHtmlDescription(config: ItemConfigData) -> String:
	var id := config.getId()
	var im := ItemsManager.getInstance()
	if im.checkItemCategory(id, ItemConstants.CATEGORY.EVENT_TOKEN):
		var eventName = eventNameByToken.call(id) if eventNameByToken.is_valid() else null
		return Localization.text("txt_event_token_des").replace("@eventName@", str(eventName) if eventName != null else "null")
	if id == IID.MEMBER_SHIP_TOKEN:
		return Localization.text("txt_member_ship_token_des")
	if config.getCategory() == ItemConstants.CATEGORY.OFFER_COUPON:  # ItemOfferCouponConfigData
		return OfferCouponUtils.getHtmlDescription(id, "ItemHint")
	return config.getDescription()


func setItemNameKey(nameKey: String) -> void:
	setItemName(Localization.text(nameKey))


## maxWidth: 185 by default (the default CSD bubble 220 - 2 * 17.5); _showGiftBundle's wider bubble passes its width
func setItemName(n: String, maxWidth: float = 0) -> void:
	_txtItemName.text = n
	TextUtils.fitTextWidth(_txtItemName, maxWidth if maxWidth > 0 else 185.0)


func setItemDescription(itemDescription: String) -> void:
	_txtDescription.setString(itemDescription)
	_updateSize()


func _updateSize() -> void:
	var descHeight: float = max(_txtDescription.getRealContentSize().y, 90.0)
	var contentHeight := descHeight + 40
	_layoutContent.size.y = contentHeight
	_txtItemName.position.y = 22 - _txtItemName.size.y * 0.5
	_txtDescription.position.y = contentHeight - (descHeight * 0.5 + 3) - _txtDescription.size.y * 0.5
	refreshPosition()


func refreshPosition() -> void:
	match _alignY:
		-1: bottom()
		1: top()
	match _alignX:
		-1: left()
		1: right()
		0: center()


## flip below when the bubble would leave the top of the window, shift left / right at the edges
func autoLayout(offsetY: float = 0) -> void:
	var s := getContentSize()
	_offsetY = offsetY
	var vp := get_viewport_rect().size
	var g := get_global_transform_with_canvas().origin
	var leftEdgeX := g.x - s.x * 0.5
	var rightEdgeX := g.x + s.x * 0.5
	var topEdge := g.y - s.y - offsetY
	if topEdge < 0:
		offsetY *= -1
		bottom()
	else:
		top()
	position.y -= offsetY
	_alignXInScreen(leftEdgeX, rightEdgeX, vp.x)


func _alignXInScreen(leftEdgeX: float, rightEdgeX: float, screenWidth: float = -1) -> void:
	if screenWidth < 0:
		screenWidth = get_viewport_rect().size.x
	if leftEdgeX < 0:
		right()
	elif rightEdgeX > screenWidth:
		left()
	else:
		center()


## setWidth: the bubble, its background and the description wrap width (the texts are centred by their anchors)
func setWidth(width: float) -> void:
	_layoutContent.size.x = width
	var half := (width - 15) * 0.5
	_txtDescription.offset_left = -half
	_txtDescription.offset_right = half
	refreshPosition()


func setPiggyVoucherInfo(info) -> void:
	_piggyVoucherInfo = info


func show_hint(itemID: int, autoHideTime: float = -1) -> void:
	# bundle marker (Event15Utils): one icon stands for the gift, a tap shows the breakdown grid (icon + amount, as
	# GiftVoucherToolTip) instead of a text description; the marker id is not an item, so before everything else
	var bundleHint = _getGiftBundleHint(itemID)
	if bundleHint is Dictionary:
		_showGiftBundle(bundleHint, itemID)
		playAnimShow(autoHideTime)
		return
	_layoutInnerContent.visible = true
	_imgArrow.visible = true
	var originSize: Vector2 = _layoutContent.get_meta(&"_originSize")
	_layoutContent.size = originSize
	setWidth(originSize.x)  # a gift bundle's setWidth() widened it
	_clearSkinPreview()
	_clearGiftBundleGrid()
	if itemID:
		setInfo(itemID)
		if _isGunSkin(itemID):
			_setupGunSkinPreview(itemID)
			refreshPosition()
			if autoHideTime > 0:
				autoHideTime += 3
		elif _isWings(itemID):
			_setupWingsPreview(itemID)
			refreshPosition()
			if autoHideTime > 0:
				autoHideTime += 3
	playAnimShow(autoHideTime)


## Event15Utils.getGiftBundleHint, looked up by name (`typeof Event15Utils !== "undefined"` in JS)
static func _getGiftBundleHint(itemID: int):
	if itemID == 0:
		return null
	if _event15Utils == null:
		_event15Utils = NotifyUtil.globalClass("Event15Utils")
	if _event15Utils == null:
		return null
	return _event15Utils.call(&"getGiftBundleHint", itemID)


# ──────────────────────── Gift bundle grid ────────────────────────

## bundleHint {title, items: [{id, amount, isCouponBoosted?}]}: the title + the grid of the real items (no text
## description); not _updateSize() (it keeps 90 px for the empty description), the grid sizes the bubble itself
func _showGiftBundle(bundleHint: Dictionary, itemID: int) -> void:
	_layoutInnerContent.visible = true
	_imgArrow.visible = true
	_layoutContent.size = _layoutContent.get_meta(&"_originSize")
	_clearSkinPreview()
	_txtDescription.setString("")
	_itemID = itemID
	# the grid first: it gives the bubble's real width (2 icon columns are wider than the CSD 220), then the title
	_setupGiftBundleGrid(bundleHint.get("items", []))
	setItemName(str(bundleHint.get("title", "")), _layoutContent.size.x - 20)


## showGifts(title, gifts (getID / getAmount or {id, amount}), autoHideTime): the gift bundle bubble for any gift
## list, opening below the anchor point, shifted left / right to stay on screen
func showGifts(title: String, gifts: Array, autoHideTime: float = -1) -> void:
	var items := []
	for gift in gifts:
		if gift is Dictionary:
			items.append({"id": int(gift.get("id", 0)), "amount": float(gift.get("amount", 0))})
		elif gift != null:
			items.append({"id": int(gift.getID()), "amount": float(gift.getAmount())})
	_showGiftBundle({"title": title, "items": items}, 0)  # ItemConstants.ITEM_ID.NONE (undefined in JS)
	bottom()
	var worldX := get_global_transform_with_canvas().origin.x
	var halfWidth := _layoutContent.size.x * 0.5
	_alignXInScreen(worldX - halfWidth, worldX + halfWidth)
	playAnimShow(autoHideTime)


## maxCol 2, row-major (1 item: centred; 2: one row; 3: 2 + 1; 4: 2 x 2), at most 4 items. The cell keeps scale 1:
## the icon is fitted by EventRewardUtils.formatItemCell, the amount font size set (GiftVoucherToolTip)
func _setupGiftBundleGrid(items: Array) -> void:
	_clearGiftBundleGrid()
	if items.is_empty():
		return
	items = items.slice(0, 4)
	var maxCol := 2
	var iconBoxSize := Vector2(60, 60)
	var dx := 110.0
	var dy := 78.0
	var rows := ceili(items.size() / float(maxCol))
	var titleAreaHeight := 44.0  # the title above the grid
	var bottomPadding := 16.0
	var gridHeight := rows * dy
	var contentHeight := titleAreaHeight + gridHeight + bottomPadding
	var originSize: Vector2 = _layoutContent.get_meta(&"_originSize")
	var contentWidth: float = max(originSize.x, dx + iconBoxSize.x + 80)
	setWidth(contentWidth)
	_layoutContent.size.y = contentHeight
	_txtItemName.position.y = 22 - _txtItemName.size.y * 0.5  # Cocos y = contentHeight - 22

	var container := Control.new()
	container.name = "giftBundleGrid"
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.size = Vector2(contentWidth, gridHeight)
	container.position = Vector2(0, contentHeight - bottomPadding - gridHeight)
	_layoutInnerContent.add_child(container)

	var cells := []
	for it in items:
		var id := int(it.get("id", 0))
		var cell := ItemCell.create()
		container.add_child(cell)
		cell.setID(id)
		cell.setAmount(it.get("amount", 0))
		EventRewardUtils.formatItemCell(cell, iconBoxSize)
		var txt: Label = cell.getTxtAmount()
		LabelStyle.setFontSize(txt, 28)
		LabelStyle.setTextColor(txt, Color("#ffff00"))
		# formatItemCell leaves the purple outline (#5A0667): brown #562F1F like the real GiftVoucherToolTip
		LabelStyle.enableOutline(txt, Color("#562F1F"), 2)
		if it.get("isCouponBoosted", false):  # the amount with the magic wand bonus: green, as the offer popup
			LabelStyle.setTextColor(txt, Color(_offerCouponColor("TEXT_COLOR", COUPON_TEXT_COLOR)))
			LabelStyle.enableOutline(txt, Color(_offerCouponColor("TEXT_OUTLINE_COLOR", COUPON_TEXT_OUTLINE_COLOR)), 2)
		txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		txt.remove_meta(&"_centered")
		LabelStyle.setAnchorPoint(txt, 1, 0.5)
		UIUtils.setPositionByPercent(txt, 0.85, 0.3)
		# a tap on a cell opens its own hint over this bubble (never hide / show this one again); on press, as
		# TOUCH_BEGAN; at the cell's centre (not _imgItem's: formatItemCell anchors it at its bottom)
		var img: Control = cell.getImgItem()
		img.mouse_filter = Control.MOUSE_FILTER_STOP
		img.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
				_showNestedItemDesc(id, cell.get_global_transform().origin))
		cells.append(cell)
	EventUiUtils.layoutGrid(cells, Vector2(container.size.x * 0.5, container.size.y * 0.5), dx, dy, maxCol)
	_giftBundleGrid = container
	_giftBundleCells = cells
	refreshPosition()


## OFFER_CONSTANT.OFFER_COUPON colours (OfferConstant when the offer port has them, else the JS values)
static func _offerCouponColor(key: String, fallback: String) -> String:
	var coupon: Dictionary = OfferConstant.OFFER_COUPON
	return str(coupon.get(key, fallback))


func _clearGiftBundleGrid() -> void:
	if is_instance_valid(_giftBundleGrid):
		_giftBundleGrid.get_parent().remove_child(_giftBundleGrid)
		_giftBundleGrid.queue_free()
	_giftBundleGrid = null
	_giftBundleCells = []
	_clearNestedItemDesc()  # the nested hint only means something with its grid


## the nested hint of one grid item (BundleNestedHintDelegate: its own ItemHint, child of this bubble, z 9999), so
## this bubble stays as it is. globalPos: the cell's centre
func _showNestedItemDesc(itemID: int, globalPos: Vector2) -> void:
	if _nestedHintDelegate == null:
		_nestedHintDelegate = ItemHintDelegate.new(self, NESTED_HINT_Z)
	_nestedHintDelegate.showItemHint(itemID, 3, get_global_transform().affine_inverse() * globalPos)


func _clearNestedItemDesc() -> void:
	if _nestedHintDelegate:
		var h := _nestedHintDelegate.getHint()
		if h:
			h.queue_free()
		_nestedHintDelegate = null


func getNestedHint() -> ItemHint:
	return _nestedHintDelegate.getHint() if _nestedHintDelegate else null


func getGiftBundleCells() -> Array:
	return _giftBundleCells


# ──────────────────────── Gun skin preview ────────────────────────

func _isGunSkin(itemID: int) -> bool:
	return ItemsManager.getInstance().checkItemCategory(itemID, ItemConstants.CATEGORY.GUN_SKIN)


## BaseGunSkin.create + setUpForShop, scaled to 110 px wide, 20 px under the preview's centre, showOff
func _setupGunSkinPreview(itemID: int) -> void:
	_clearSkinPreview()
	var gunSkin := GunSkin.createForShop(itemID)
	if gunSkin == null:
		return
	var container := _createPreviewContainer(PREVIEW_HEIGHT, "gunPreview")
	var w := gunSkin.getWidth()
	var s := 110.0 / (w if w > 0 else 120.0)
	gunSkin.scale = Vector2(s, s)
	gunSkin.position = Vector2(container.size.x * 0.5, container.size.y * 0.5 + 20)
	container.add_child(gunSkin)
	gunSkin.showOff()
	_scheduleGunSkinSuperModeCycle(gunSkin, itemID, container)
	_previewContainer = container
	_preview = gunSkin


## every 2 s the previous mode of previewModes (from the last); a reloadAtlas skin fades out 0.2 s, is rebuilt and
## fades in 0.3 s, the others swap their skin
func _scheduleGunSkinSuperModeCycle(gunSkin: GunSkin, itemID: int, container: Control) -> void:
	var modes: Array = gunSkin._cfg.get("previewModes", [])
	if modes.size() <= 1:
		return
	var isReloadAtlas: bool = gunSkin._cfg.get("reloadAtlas", false)
	var idx := [modes.size()]
	var t := container.create_tween().set_loops()
	t.tween_interval(2.0)
	t.tween_callback(func():
		idx[0] = (idx[0] - 1 + modes.size()) % modes.size()
		var mode := int(modes[idx[0]])
		if not is_instance_valid(gunSkin):
			return
		if isReloadAtlas:
			var f := gunSkin.create_tween()
			f.tween_property(gunSkin, "modulate:a", 0.0, 0.2)
			f.tween_callback(func():
				gunSkin.setSuperModeId(mode, 0)
				gunSkin.showOff())
			f.tween_property(gunSkin, "modulate:a", 1.0, 0.3)
		else:
			gunSkin.setSuperModeId(mode, 0))


# ──────────────────────── Wings preview ────────────────────────

func _isWings(itemID: int) -> bool:
	return ItemsManager.getInstance().checkItemCategory(itemID, ItemConstants.CATEGORY.WING)


## _layoutContent grows by previewHeight; the preview area sits over the description (Godot: 42 from the top)
func _createPreviewContainer(previewHeight: float, containerName: String) -> Control:
	var oldHeight := _layoutContent.size.y
	_layoutContent.size.y = oldHeight + previewHeight
	_txtDescription.position.y += previewHeight  # keeps its Cocos y (from the bottom)
	var container := Control.new()
	container.name = containerName
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.size = Vector2(_layoutContent.size.x, previewHeight)
	container.position = Vector2(0, 42)
	_layoutInnerContent.add_child(container)
	_layoutInnerContent.move_child(_txtItemName, -1)  # the texts over the preview (local z 10)
	_layoutInnerContent.move_child(_txtDescription, -1)
	return container


## Wings.create; no preview for ids without art (e.g. the dragon wings 30801-30805): the hint would only grow
func _setupWingsPreview(itemID: int) -> void:
	_clearSkinPreview()
	if not Wings.has(itemID):
		return
	var wings := Wings.create(itemID)
	if wings == null:
		return
	var container := _createPreviewContainer(PREVIEW_HEIGHT, "wingsPreview")
	var s := WINGS_PREVIEW_SCALE
	wings.rotation_degrees = -90
	wings.scale = Vector2(s, s)
	# built along the gun axis: after the -90 rotation the wings' centre is WINGS_CENTER_OFFSET above the origin
	wings.position = Vector2(container.size.x * 0.5, container.size.y * 0.5 + WINGS_CENTER_OFFSET * s)
	container.add_child(wings)
	_scheduleWingsSuperModeCycle(wings, itemID, container)
	_previewContainer = container
	_preview = wings


## only the wings with super mode skins (SpineWingsDetail overrides setSuperModeId): mode 0 -> 1 -> 2, every 2 s
func _scheduleWingsSuperModeCycle(wings: Node, itemID: int, container: Control) -> void:
	Wings._load()
	var e: Dictionary = Wings._layouts.get(str(itemID), {})
	var skins = e.get("superModeSkins", {})
	if not (skins is Dictionary) or skins.is_empty():
		return
	var idx := [0]
	Wings.setSuperModeId(wings, itemID, WINGS_SUPER_MODES[0])
	var t := container.create_tween().set_loops()
	t.tween_interval(2.0)
	t.tween_callback(func():
		idx[0] = (idx[0] + 1) % WINGS_SUPER_MODES.size()
		Wings.setSuperModeId(wings, itemID, WINGS_SUPER_MODES[idx[0]]))


func _clearSkinPreview() -> void:
	_preview = null
	if is_instance_valid(_previewContainer):
		_previewContainer.get_parent().remove_child(_previewContainer)
		_previewContainer.queue_free()
	_previewContainer = null


func getPreview() -> Node:
	return _preview if is_instance_valid(_preview) else null


func playAnimShow(autoHideTime: float) -> void:
	_isHiding = false
	modulate.a = 0
	scale = Vector2(0.7, 0.7)
	visible = true
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 1.0, 0.22)
	_tween.tween_property(self, "scale", Vector2(1.15, 1.15), 0.15)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.15).set_delay(0.15)
	_tween.tween_callback(func(): _isShown = true).set_delay(0.3)
	if autoHideTime > 0:
		_tween.tween_callback(hide_hint).set_delay(0.3 + autoHideTime)


func hide_hint() -> float:
	if _isHiding:
		return 0.3
	_isHiding = true
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 0.0, 0.3)
	_tween.tween_property(self, "scale", Vector2(1.1, 1.1), 0.15)
	_tween.tween_property(self, "scale", Vector2(0.7, 0.7), 0.15).set_delay(0.15)
	_tween.tween_callback(func():
		_isShown = false
		if _hideCallback.is_valid():
			_hideCallback.call()
		visible = false
		resetItemID()
		_clearSkinPreview()
		_clearGiftBundleGrid()
		_isHiding = false).set_delay(0.3)
	return 0.3


func quickHide() -> void:
	if _hideCallback.is_valid():
		_hideCallback.call()
	visible = false
	resetItemID()
	_clearSkinPreview()
	_clearGiftBundleGrid()


func getCurrentItemID() -> int:
	return _itemID


func getContentSize() -> Vector2:
	return Vector2(_layoutContent.size.x, _layoutContent.size.y + _imgArrow.size.y)


func resetItemID() -> void:
	_itemID = 0
