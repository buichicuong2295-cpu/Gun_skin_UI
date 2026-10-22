## Event24Popups — the Event24 small popups (src/game/event/event24/view/): RewardPopup (milestone gifts, with the
## pass gifts to buy when the pass is locked), BuyPassPopup, UnlockPassPopup, ActionRewardPopup (claim-all layer).
## A purchase (ShopModule ON_PAY_SUCCESS) closes the reward / buy popups.
class_name Event24Popups
extends RefCounted


static func _remindText(node: Node) -> void:
	var text := Localization.text("TXT_EVENT24_BUY_PASS_GET_MORE").replace("<a>", "<font color=#FFFF00>").replace("</a>", "</font>")
	node.setString("<font outline=#000000,2>" + text + "</font>")


static func _giftWidgets(gifts: Array, parent: Control, state: int = -100, isPay: bool = false) -> Array:
	var widgets := []
	for g in gifts:
		var w := Event24Widgets.MilestoneGiftWidget.create()
		w.setGift(g)
		if state != -100:
			w.setState(state)
		if isPay:
			w.setIsPayGift(true)
		parent.add_child(w)
		widgets.append(w)
	EventUiUtils.layoutHorizontal(widgets, Vector2.ZERO, 90, 0, -1, 5)
	return widgets


# ──────────────────────── Event24RewardPopup ────────────────────────

class RewardPopup extends PopupBehavior:
	var _receivedGiftWidgets: Array = []
	var _payGiftWidgets: Array = []
	var _claiming := false

	static func create() -> RewardPopup:
		return RewardPopup.new()

	func _init() -> void:
		super()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		syncAllChild(Ccs.Event24RewardPopup)
		EventBus.addListenerToNode(self, ShopModule.EVENT_PAY_SUCCESS, func(_d = null): hide_popup())  # ON_PAY_SUCCESS
		_initBgr()
		Event24Popups._remindText(ui("_txtRemindBuyTicket"))

	func _onBtnCloseClicked() -> void:
		_claim()

	func onTouchEndEvent(sender: Control) -> void:
		if sender == ui("_btnClaim") or sender == ui("_btnClose"):
			_claim()

	## payRewards empty: the pass is unlocked, only the received gifts
	func setData(milestoneId: int, rewards: Array, payRewards: Array, price: float) -> void:
		(ui("_txtLevel") as Label).text = str(milestoneId)
		_receivedGiftWidgets = Event24Popups._giftWidgets(rewards, ui("_nodeFreeGifts"))
		if not payRewards.is_empty():
			_payGiftWidgets = Event24Popups._giftWidgets(payRewards, ui("_nodePayGifts"), Event24Data.STATUS.LockBright)
			EventUiUtils.playTimeline(self, "2Rewards")
			var pay := Event24Widgets.PayWidget.create()
			pay.playCCSAnimBig()
			ui("_nodePay").add_child(pay)
			pay.setPrice(price)
		else:
			EventUiUtils.playTimeline(self, "1Reward")

	func _claim() -> void:
		if _claiming:
			return
		_claiming = true
		var nodePay: Control = ui("_nodePay")
		nodePay.create_tween().tween_property(nodePay, "modulate:a", 0.0, 0.3)
		for i in _receivedGiftWidgets.size():
			_collectFromWidget(_receivedGiftWidgets[i], i * 0.05)
		get_tree().create_timer(1 + 0.05 * _receivedGiftWidgets.size()).timeout.connect(func():
			if is_instance_valid(self):
				hide_popup())

	func _collectFromWidget(widget, delay: float) -> void:
		var item = widget.getData()
		var t: Tween = widget.create_tween()
		t.tween_interval(delay)
		t.tween_property(widget, "scale", Vector2.ZERO, 0.1)
		RewardActions.collectItem(item.getID(), item.getAmount(), GameUtils.getWorldPosition(widget), ui("_imgInventory"), self, delay)


# ──────────────────────── Event24BuyPassPopup ────────────────────────

class BuyPassPopup extends PopupBehavior:
	static func create() -> BuyPassPopup:
		return BuyPassPopup.new()

	func _init() -> void:
		super()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		syncAllChild(Ccs.Event24BuyPassPopup)
		EventBus.addListenerToNode(self, ShopModule.EVENT_PAY_SUCCESS, func(_d = null): hide_popup())  # ON_PAY_SUCCESS
		_btnClose = ui("_btnClose")
		_initBgr()
		Event24Popups._remindText(ui("_txtRemindBuyTicket"))
		var data := Event24Manager.getInstance().getData()
		var pay := Event24Widgets.PayWidget.adoptFrom(ui("_payWidget"))
		pay.setPrice(data.getUnlockPrice())
		pay.playCCSAnimSmall()
		Event24Popups._giftWidgets(data.getPayGifts(), ui("_nodeRewards"), Event24Data.STATUS.Progress, true)
		(ui("_txtLevel") as Label).text = str(data.getMaxLevel())

	func onTouchEndEvent(sender: Control) -> void:
		if sender == _btnClose:
			_onBtnCloseClicked()


# ──────────────────────── Event24UnlockPassPopup ────────────────────────

class UnlockPassPopup extends PopupBehavior:
	func _init() -> void:
		super()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		syncAllChild(Ccs.Event24UnlockPassPopup)
		_initBgr()
		var text := Localization.text("TXT_EVENT24_CONGRAS_UNLOCK_TICKET").replace("<a>", "<font color=#FFFF00>").replace("</a>", "</font>")
		ui("_txtCongrats").setString("<font outline=#000000,2>" + text + "</font>")

	func onTouchEndEvent(sender: Control) -> void:
		if sender == ui("_btnOK"):
			_onBtnCloseClicked()

	func getImgPass() -> Control:
		return ui("_imgTicket")


# ──────────────────────── Event24ActionRewardPopup ────────────────────────

## InboxRewardLayer whose action points fly to the popup's action point icon
class ActionRewardPopup extends InboxRewardLayer:
	const LAYER_NAME := "Event24ActionRewardPopup"
	var _imgTokenIcon: TextureRect = null

	static func showLayer(items: Array, parent: Node = null) -> ActionRewardPopup:
		if items.is_empty():
			return null
		if not is_instance_valid(parent):
			parent = PopupManager.getParentForPopup()
		if not is_instance_valid(parent) or parent.get_node_or_null(LAYER_NAME):
			return null
		var popup := ActionRewardPopup.new()
		popup.name = LAYER_NAME
		parent.add_child(popup)
		popup.setItems(items)
		popup.show_layer()
		return popup

	func _ready() -> void:
		super()
		_imgTokenIcon = TextureRect.new()
		_imgTokenIcon.texture = ResMgr.getTexture("event13_token.png")
		_imgTokenIcon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _imgTokenIcon.texture:
			_imgTokenIcon.size = _imgTokenIcon.texture.get_size()
			_imgTokenIcon.pivot_offset = _imgTokenIcon.size * 0.5
		add_child(_imgTokenIcon)

	func getDelegate() -> Object:
		return Event24Manager.getInstance().getLayer()

	func getDesNodeForItemId(itemID: int) -> CanvasItem:
		if itemID == ItemConstants.ITEM_ID.EVENT24_ACTION_POINT and _imgTokenIcon:
			return _imgTokenIcon
		return _btnInventory

	## worldPos: Cocos world point
	func setImgTokenPos(worldPos: Vector2) -> void:
		if not _imgTokenIcon:
			await ready
		_imgTokenIcon.position = GameUtils.toLocal(self, worldPos) - _imgTokenIcon.pivot_offset
