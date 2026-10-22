## EndlessBossShopBuyResultPopup — ported from src/game/endless-boss/view/shop/EndlessBossShopBuyResultPopup.js
## "You received": the gears from the opened chests (gear icon in an ItemCell) + the other rewards, grid x1.4
## (2 columns for 4 rewards, else 3), pop in one by one when shown, tap = item hint; claim hides (kept on hide).
## TODO(GĐ6): share (ShareImageModule.shareBoard, client log "EndlessBossShopBuyShare") — the button hides only
class_name EndlessBossShopBuyResultPopup
extends PopupBehavior

var _rewardWidgets: Array = []
var _hintDelegate: ItemHintDelegate = null
var _gearItems: Array = []
## ica.proto.common.DataGift[] {itemId, amount}
var _normalItems: Array = []
var _claimCallback: Callable = Callable()


static func create() -> EndlessBossShopBuyResultPopup:
	var p := EndlessBossShopBuyResultPopup.new()
	p.syncAllChild(Ccs.EndlessBossShopBuyResultPopup)
	EndlessBossUi.preferOwnNodes(p)
	p._initPopup()
	p.setKeepOnHide(true)
	p._hintDelegate = ItemHintDelegate.new(p)
	GameUtils.initPressableWidget(p.ui("_layoutClaim"), p._onClaimPressed)
	GameUtils.initPressableWidget(p.ui("_layoutShare"), p._onSharePressed)
	(p.ui("_txtClaim") as Label).text = Localization.text("TXT_CLAIM")
	return p


static func showPopup(parent: Node, data) -> EndlessBossShopBuyResultPopup:
	var p := create()
	PopupManager.showLayer(p, "EndlessBossShopBuyResultPopup", parent)
	p.setData(data)
	return p


## endless_boss.ResponseShopBuy
func setData(buyResult) -> void:
	var payment := EndlessBossManager.getInstance().getPaymentData()
	var inventory := EndlessBossManager.getInstance().getData().getInventory()
	_gearItems = []
	for reward in buyResult.get("chestRewards", []):
		var gear := inventory.getGear(int(reward.inventoryID))
		if gear:
			_gearItems.append(gear)
	_normalItems = buyResult.get("rewards", []).filter(func(item): return not payment.isChestItemID(int(item.itemId)))
	setRewards(_gearItems, _normalItems)


func setRewards(gears: Array, items: Array) -> void:
	var grid: Control = ui("_gridRewards")
	grid.visible = false
	for w in _rewardWidgets:
		if is_instance_valid(w):
			w.queue_free()
	_rewardWidgets = []
	for gearData in gears:
		var widget := ItemCell.create()
		var icon := EndlessBossGearItem.create(gearData)
		var bg: Control = widget._pnlBackground
		bg.add_child(icon)
		bg.move_child(icon, 0)
		icon.scale = Vector2.ONE * 0.65
		# Cocos (w / 2, h / 2 - 10) in the background panel
		icon.position = Vector2(bg.size.x * 0.5, bg.size.y * 0.5 + 10) - icon.pivot_offset
		widget.setAmount(1)
		widget.getTxtAmount().visible = false
		widget.getImgItem().visible = false
		widget._id = gearData.getItemID()
		_rewardWidgets.append(widget)
	for item in items:
		var widget := ItemCell.create()
		widget.setID(int(item.itemId))
		widget.setAmount(float(item.amount))
		_rewardWidgets.append(widget)
	for widget in _rewardWidgets:
		widget.setAlignVerticalCenter()
		var w: ItemCell = widget
		GameUtils.initPressableWidget(w._pnlBackground, func(): _onPressedRewardWidget(w, w.getID()))
		grid.add_child(widget)
	relayoutByRewards()


func relayoutByRewards() -> void:
	var rewardCnt := _rewardWidgets.size()
	var maxCol := 2 if rewardCnt == 4 else 3
	var grid: Control = ui("_gridRewards")
	grid.scale = Vector2.ONE * 1.4
	var center := Vector2(grid.size.x * 0.5, grid.size.y * 0.5)
	EventUiUtils.layoutGrid(_rewardWidgets, center, 90, 90, maxCol)


func playAnimShowReward() -> void:
	for index in _rewardWidgets.size():
		var widget = _rewardWidgets[index]
		if not is_instance_valid(widget):
			continue
		widget.scale = Vector2.ZERO
		var t: Tween = widget.create_tween()
		t.tween_interval(0.2 * index)
		t.tween_property(widget, "scale", Vector2.ONE * 1.2, 0.2)
		t.tween_property(widget, "scale", Vector2.ONE, 0.1)


func _onPressedRewardWidget(widget: ItemCell, itemId: int) -> void:
	_hintDelegate.showItemHintAtNode(itemId, 0, widget, 30)


func _onClaimPressed() -> void:
	hide_popup()


## a popup used outside the shop (e.g. the offer) has nothing to share (_layoutClaim is already centred by its percent x)
func hideShareButton() -> void:
	(ui("_layoutShare") as Control).visible = false


func _onSharePressed() -> void:
	(ui("_layoutShare") as Control).visible = false
	EventUiUtils.setX(ui("_layoutClaim"), 0)


func getRewardWidgets() -> Array: return _rewardWidgets


func _onHide() -> void:
	if _hintDelegate:
		_hintDelegate.hideItemHint()
	super()


func setClaimCallback(callback: Callable) -> void: _claimCallback = callback
func getGearItems() -> Array: return _gearItems
func getNormalItems() -> Array: return _normalItems


func showStars() -> void:
	(ui("_gridRewards") as Control).visible = true
	playAnimShowReward()


func _onShowDone() -> void:
	super()
	showStars()
