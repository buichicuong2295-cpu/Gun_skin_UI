## Event30RewardLayer — ported from src/game/event/event30/view/Event30RewardLayer.js (Event30RewardLayer,
## layout Ccs.Event30RewardLayer1) + Event30RewardLayer.show. The special variant (turn rewards with the exchange
## history) is Event30RewardLayerSpecial.
class_name Event30RewardLayer
extends InboxRewardLayer

var _txtGot: Control
var _imgGlow: Control


## Event30RewardLayer.show(items, layerDelegate, callback, isSpecialGift)
static func showLayer(items: Array, layerDelegate: Object = null, callback: Callable = Callable(),
		isSpecialGift: bool = false) -> InboxRewardLayer:
	if items.is_empty():
		return null
	var parent := PopupManager.getParentForPopup()
	var layerName := "Event30RewardLayerSpecial" if isSpecialGift else "Event30RewardLayer"
	if parent == null or parent.get_node_or_null(layerName):
		return null
	var popup: InboxRewardLayer = Event30RewardLayerSpecial.new() if isSpecialGift else Event30RewardLayer.new()
	popup.setItems(items)
	popup.setCallback(callback)
	popup.setDelegate(layerDelegate)
	popup.name = layerName
	popup.z_index = 10
	parent.add_child(popup)  # JS: show() then addChild; tweens need the tree here
	popup.show_layer()
	return popup


func _getCCSFile() -> String:
	return Ccs.Event30RewardLayer1


func _initCCS() -> void:
	super()
	_txtGot = _nodes.get("_txtGot")
	_imgGlow = _nodes.get("_imgGlow")
	TextUtils.fitTextWidth(_txtClaim, _btnClaim.size.x * 0.9)


## the layout's own ribbon (event30_ribbon_congratulation_1) + "txt_congrat" stay: the base ChucMung.png has the
## title drawn in and "TXT_TITLE_REWARD" is already _txtGot under it
func _localize() -> void:
	if _txtClaim:
		_txtClaim.text = Localization.text("TXT_CLAIM")
	if _txtTitle:
		_txtTitle.text = Localization.text("txt_congrat")


func show_layer() -> void:
	super()
	Sound.playSoundEffect(SoundEffects.victory_1)


func formatItemCell(cell: ItemCell) -> void:
	EventRewardUtils.formatItemCell(cell, Vector2(100, 100))
	LabelStyle.setFontSize(cell._txtAmount, 34)
	cell._refitAmount()
	LabelStyle.setTextColor(cell._txtAmount, Color("#FFFFFF"))
	LabelStyle.enableOutline(cell._txtAmount, Color("#000000"), 2)
	LabelStyle.enableShadow(cell._txtAmount, Color("#000000"), Vector2(1, -1), 0)


func _onBtnClaimClicked() -> bool:
	if not _isShownDone or _isClaiming:
		return false
	_isClaiming = true
	_collectItems()
	_bgr.modulate.a = 0.5
	for n in [_txtGot, _imgGlow, _imgTitle]:
		if n:
			RewardActions.fadeTo(n, 0.1, 0)
	RewardActions.scaleOut(_btnClaim, 0.1)
	return true


func getCenterPoint() -> Vector2:
	var s := _layerSize()
	return Vector2(s.x * 0.5, s.y * 0.41)
