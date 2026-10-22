## ItemHint — ported from src/base/ui/ItemHint.js (layout Ccs.ItemHint)
## Name + description bubble with an arrow. This node is the Cocos node: zero size, origin = arrow tip.
## Any tap anywhere closes it (touch listener that does not swallow).
## TODO: gun skin preview (BaseGunSkin), endless boss gear text, blind box piece info (InventoryItemInfo),
## item attribute descriptions (ItemConfigData.getAttributesDescription not ported: falls back to the description).
class_name ItemHint
extends BaseNode

const ARROW_HEIGHT := 19.41
const IID := ItemConstants.ITEM_ID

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
func _input(event: InputEvent) -> void:
	if _isShown and visible and event is InputEventMouseButton and event.pressed:
		hide_hint()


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
	return config.getDescription()


func setItemNameKey(nameKey: String) -> void:
	setItemName(Localization.text(nameKey))


func setItemName(n: String) -> void:
	_txtItemName.text = n
	TextUtils.fitTextWidth(_txtItemName, 185)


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
	if leftEdgeX < 0:
		right()
	elif rightEdgeX > vp.x:
		left()
	else:
		center()


func setPiggyVoucherInfo(info) -> void:
	_piggyVoucherInfo = info


func show_hint(itemID: int, autoHideTime: float = -1) -> void:
	_layoutInnerContent.visible = true
	_imgArrow.visible = true
	_layoutContent.size = _layoutContent.get_meta(&"_originSize")
	if itemID:
		setInfo(itemID)
	playAnimShow(autoHideTime)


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
		_isHiding = false).set_delay(0.3)
	return 0.3


func quickHide() -> void:
	if _hideCallback.is_valid():
		_hideCallback.call()
	visible = false
	resetItemID()


func getCurrentItemID() -> int:
	return _itemID


func getContentSize() -> Vector2:
	return Vector2(_layoutContent.size.x, _layoutContent.size.y + _imgArrow.size.y)


func resetItemID() -> void:
	_itemID = 0
