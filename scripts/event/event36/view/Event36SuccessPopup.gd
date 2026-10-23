## Event36SuccessPopup — ported from src/game/event/event36/view/Event36SuccessPopup.js (layout
## Ccs.Event36SuccessPopup, InboxRewardLayer behaviour): the dive / surface rewards, 3 per row (gold / diamond /
## shell drawn as the big "super" images), claim flies them to the event popup's HUD.
class_name Event36SuccessPopup
extends InboxRewardLayer

const SPECIAL_ITEM_SCALE := 3.0

var _nodeGifts: Control


func _getCCSFile() -> String:
	return Ccs.Event36SuccessPopup


func _initCCS() -> void:
	super()
	_nodeGifts = _nodes.get("_nodeGifts")


## the JS ctor runs InboxRewardLayer._init only (no title texture): the claim text is fitted to its button
func _localize() -> void:
	if _txtClaim and _btnClaim:
		TextUtils.fitTextWidth(_txtClaim, _btnClaim.size.x * 0.9)


func show_layer() -> void:
	super()
	Sound.playSoundEffect(SoundEffects.victory_1)


func getDelegate() -> Object:
	return Event36Manager.getInstance().getPopup()


func formatItemCell(cell: ItemCell) -> void:
	EventRewardUtils.formatItemCell(cell, Vector2(100, 100))
	if getSpecialItemTexture(cell.getID()) != "":
		cell._imgItem.scale = cell._imgItem.scale * SPECIAL_ITEM_SCALE
	LabelStyle.setFontSize(cell._txtAmount, 40)
	cell._refitAmount()
	LabelStyle.setTextColor(cell._txtAmount, Color("#FFFF00"))
	LabelStyle.enableOutline(cell._txtAmount, Color("#562F1F"), 2)
	LabelStyle.enableShadow(cell._txtAmount, Color("#562F1F"), Vector2(1, -1), 0)


func applySpecialItemTexture(cell: ItemCell, itemId: int) -> void:
	var texture := getSpecialItemTexture(itemId)
	if texture == "":
		return
	UIUtils.loadTexture(cell._imgItem, texture)


func _getItemsParent() -> Control:
	return _nodeGifts if _nodeGifts else self


## setItems: the cells on _nodeGifts, layoutGrid((0, 20), dx 250, dy 0, 3 columns)
func _addItems(items: Array) -> void:
	for item in items:
		if not item:
			continue
		var cell := ItemCell.create()
		cell.setID(item.getID())
		applySpecialItemTexture(cell, item.getID())
		cell.setAmount(item.getAmount())
		cell.setItemClickedCallback(func(c: ItemCell):
			_hintDelegate.showItemHintAtNode(c.getID(), 5, c.getImgItem(), 50))
		formatItemCell(cell)
		_getItemsParent().add_child(cell)
		_items.append(cell)
	_layoutItems()


func _layoutItems() -> void:
	EventUiUtils.layoutGrid(_items, Vector2(0, 20), 250, 0, getNCol(), getNRow())


func _onBtnClaimClicked() -> bool:
	if not _isShownDone or _isClaiming:
		return false
	_isClaiming = true
	_collectItems()
	_bgr.modulate.a = 0.5
	for n in [_nodes.get("_txtGot"), _nodes.get("_imgGlow"), _imgTitle]:
		if n:
			RewardActions.fadeTo(n, 0.1, 0)
	RewardActions.scaleOut(_btnClaim, 0.1)
	return true


func getCenterPoint() -> Vector2:
	var s := _layerSize()
	return Vector2(s.x * 0.5, s.y * 0.4)


func getNCol() -> int:
	return 3


## Event36SuccessPopup.show(items, layerDelegate, callback): on the event popup (above its UI blocker), else the
## running scene; null when there is nothing to show or one is already shown
static func showPopup(items: Array, layerDelegate: Node = null, callback: Callable = Callable()) -> Event36SuccessPopup:
	if items.is_empty():
		return null
	var parent: Node = layerDelegate if is_instance_valid(layerDelegate) else PopupManager.getParentForPopup()
	var popupName := "Event36SuccessPopup"
	if not is_instance_valid(parent) or parent.has_node(popupName):
		return null
	var popup := Event36SuccessPopup.new()
	popup.setItems(items)
	popup.setCallback(callback)
	popup.setDelegate(layerDelegate)
	popup.name = popupName
	parent.add_child(popup)
	if parent is Control and parent.has_method("addTopChild"):
		parent.addTopChild(popup, Event36Popup.UI_BLOCKER_Z_ORDER + 2)
	popup.show_layer()
	return popup


static func getSpecialItemTexture(itemId: int) -> String:
	match itemId:
		ItemConstants.ITEM_ID.GOLD:
			return "SupperGold.png"
		ItemConstants.ITEM_ID.GEM:
			return "SuperDiamond.png"
		ItemConstants.ITEM_ID.MEDAL:
			return "SuperShell.png"
	return ""
