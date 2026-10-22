## EndlessBossPaymentResultPopup — ported from src/game/endless-boss/view/payment/EndlessBossPaymentResultPopup.js
## "You received" after a forge (endless_boss.ResponsePurchaseUse): the forged gears (gear icon in an ItemCell,
## rarest first) + the gifts, grid x1.4 (2 columns for 4 rewards, 4 past 9, else 3), the rewards pop in one by one
## once shown, tap = item hint (the layer's delegate); claim hides it (kept on hide: the layer's own instance), the
## layer's hide callback flies the rewards.
## TODO(GĐ6): share (ShareImageModule.shareBoard, client log "EndlessBossPaymentShare") — the button hides only
class_name EndlessBossPaymentResultPopup
extends PopupBehavior

var _rewardWidgets: Array = []
var _hintDelegate: ItemHintDelegate = null
var _claimCallback: Callable = Callable()


static func create() -> EndlessBossPaymentResultPopup:
	var p := EndlessBossPaymentResultPopup.new()
	p.syncAllChild(Ccs.EndlessBossPaymentResultPopup)
	p._initResultPopup()
	return p


## the popup instanced by the payment layer
static func adoptFrom(placeholder: Control) -> EndlessBossPaymentResultPopup:
	var p := EndlessBossPaymentResultPopup.new()
	EventUiUtils.adopt(p, placeholder)
	p._initResultPopup()
	return p


func _initResultPopup() -> void:
	setKeepOnHide(true)
	_initPopup()
	GameUtils.initPressableWidget(ui("_layoutClaim"), _onClaimPressed)
	GameUtils.initPressableWidget(ui("_layoutShare"), _onSharePressed)
	_localize()
	_rewardWidgets = []
	_hintDelegate = ItemHintDelegate.new(self)


func _ready() -> void:
	super()
	_initTitleGlow.call_deferred()


func _localize() -> void:
	(ui("_txtClaim") as Label).text = Localization.text("TXT_CLAIM")
	TextUtils.fitTextWidth(ui("_txtYouReceived"), (ui("_layoutTop") as Control).size.x)


## the title glow covers the screen width and twice the space above it
func _initTitleGlow() -> void:
	if not is_inside_tree():
		return
	var glow: Control = ui("_imgTitleGlow")
	var win := GameUtils.getWinSize(self)
	var anchor := glow.position + glow.pivot_offset
	var ratio := glow.pivot_offset / glow.size if glow.size.x > 0 and glow.size.y > 0 else Vector2(0.5, 0.5)
	var h := (win.y - GameUtils.getWorldPosition(glow).y) * 2
	glow.size = Vector2(win.x, maxf(h, 0))
	glow.pivot_offset = glow.size * ratio
	glow.position = anchor - glow.pivot_offset


## endless_boss.ResponsePurchaseUse: the gears of inventoryIDs (the inventory was parsed again), the gifts
func setData(rollResult: Dictionary) -> void:
	var inventory := EndlessBossManager.getInstance().getData().getInventory()
	var gears := []
	for id in rollResult.get("inventoryIDs", []):
		var gear := inventory.getGear(int(id))
		if gear:
			gears.append(gear)
	setRewards(gears, rollResult.get("gifts", []))
	relayoutByRewards()


## gears: EndlessBossGearData[]; items: ica.proto.common.DataGift[] {itemId, amount}
func setRewards(gears: Array, items: Array) -> void:
	var grid: Control = ui("_gridRewards")
	grid.visible = false
	for w in _rewardWidgets:
		if is_instance_valid(w):
			w.queue_free()
	_rewardWidgets = []
	var gearWidgets := []
	for gearData in gears:
		var widget := ItemCell.create()
		var icon := EndlessBossGearItem.create(gearData)
		var bg: Control = widget._pnlBackground
		CCZOrder.addChild(bg, icon, -1)
		icon.scale = Vector2.ONE * 0.65
		# Cocos (w / 2, h / 2 - 10) in the background panel
		icon.position = Vector2(bg.size.x * 0.5, bg.size.y * 0.5 + 10) - icon.pivot_offset
		widget.set_meta(&"gearData", gearData)
		widget.setAmount(1)
		widget.getTxtAmount().visible = false
		widget.getImgItem().visible = false
		widget._id = gearData.getItemID()
		gearWidgets.append(widget)
	gearWidgets.sort_custom(func(a, b):
		return a.get_meta(&"gearData").getRarityType() > b.get_meta(&"gearData").getRarityType())
	var itemWidgets := []
	for item in items:
		var widget := ItemCell.create()
		widget.setID(int(item.get("itemId", 0)))
		widget.setAmount(float(item.get("amount", 0)))
		itemWidgets.append(widget)
	_rewardWidgets = gearWidgets + itemWidgets
	for widget in _rewardWidgets:
		widget.setAlignVerticalCenter()
		var w: ItemCell = widget
		GameUtils.initPressableWidget(w._pnlBackground, func(): _onPressedRewardWidget(w, w.getID()))
		grid.add_child(widget)
	relayoutByRewards()
	playAnimShowReward()


func relayoutByRewards() -> void:
	var rewardCnt := _rewardWidgets.size()
	var maxCol := 2 if rewardCnt == 4 else 3
	if rewardCnt > 9:
		maxCol = 4
	var grid: Control = ui("_gridRewards")
	grid.pivot_offset = grid.size * 0.5
	grid.scale = Vector2.ONE * 1.4
	EventUiUtils.layoutGrid(_rewardWidgets, grid.size * 0.5, 90, 90, maxCol)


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
	if _hintDelegate:
		_hintDelegate.showItemHintAtNode(itemId, 0, widget, 20)


func _onClaimPressed() -> void:
	hide_popup()


func _onSharePressed() -> void:
	(ui("_layoutShare") as Control).visible = false
	EventUiUtils.setX(ui("_layoutClaim"), 0)
	ProphecyManager.clientLog("EndlessBossPaymentShare")


## ItemCell[] (a gear one has the meta "gearData")
func getRewardWidgets() -> Array: return _rewardWidgets


func _onHide() -> void:
	if _hintDelegate:
		_hintDelegate.hideItemHint()
	super()


func setClaimCallback(callback: Callable) -> void: _claimCallback = callback


## the layer's hint delegate (its hint is added last to the layer: above this popup); its own one by default
func setItemHintDelegate(delegate: ItemHintDelegate) -> void:
	if delegate:
		_hintDelegate = delegate


func setPriceId(_priceId: int) -> void:
	pass


func showStars() -> void:
	(ui("_gridRewards") as Control).visible = true


func _onShowDone() -> void:
	super()
	showStars()
