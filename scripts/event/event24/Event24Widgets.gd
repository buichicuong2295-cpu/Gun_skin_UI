## Event24Widgets — the Event24 widgets (src/game/event/event24/view/): ActionWidget (one action quest row),
## MilestoneWidget (one level: free gift above, pass gift below), MilestoneGiftWidget, PayWidget (price only) and
## Icon (Event24Item, lobby/ui/EventItem.js). Widgets are zero-size nodes, origin = the centre of their root.
## PayWidget: the pass pay channels / bonus tokens / PaymentQuickPayAPI.
class_name Event24Widgets
extends RefCounted


static func _build(node: BaseNode, layout: String) -> void:
	node.syncAllChild(layout)
	node.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(node._rootNode)


# ──────────────────────── Event24ActionWidget ────────────────────────

class ActionWidget extends BaseNode:
	var _actionData: Event24Data.Action = null
	var _pressCallback: Callable
	var _root: Control

	static func create() -> ActionWidget:
		var w := ActionWidget.new()
		Event24Widgets._build(w, Ccs.Event24ActionWidget)
		w._root = w.ui("_layoutRoot")
		Utility.reloadImageTexture(w.ui("_imgReceived"), "DaNhan.png")
		GameUtils.initPressableWidget(w._root, w._onBtnActionClicked)
		return w

	func getSize() -> Vector2:
		return _root.size

	func setData(actionData: Event24Data.Action) -> void:
		if not actionData:
			return
		_actionData = actionData
		var actionID := actionData.getActionId()
		var quest := actionData.getQuestToShow()
		var nextAccumulate := actionData.getMilestoneToFinish()
		var currentAccumulate := actionData.getCurrentAmount()
		var desc: Label = ui("_txtDescription")
		LabelStyle.setFontSize(desc, 20)
		desc.text = EventActionUtils.getDescriptionByID(actionID).replace("@num@", MeowUtils.formatNumber(nextAccumulate, 13, true))
		(ui("_txtAmountGold") as Label).text = MeowUtils.formatNumber(quest.getGoldReward() if quest else 0.0, 5, true)
		(ui("_txtAmountToken") as Label).text = MeowUtils.formatNumber(quest.getActionPointReward() if quest else 0.0, 5, true)
		(ui("_txtProgress") as Label).text = MeowUtils.formatNumber(currentAccumulate, 13, true) + " / " \
			+ MeowUtils.formatNumber(nextAccumulate, 13, true)
		Utility.reloadImageTexture(ui("_imgIcon"), EventActionUtils.getIconByID(actionID))
		var bar: Range = ui("_progressBar")
		bar.value = currentAccumulate * 100 / nextAccumulate if nextAccumulate != 0 else 0.0
		setStatus(actionData.getState())

	func getActionId() -> int:
		return _actionData.getActionId() if _actionData else -1

	func setStatus(state: int) -> void:
		ui("_imgCover").visible = false
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui("_txtAmountToken").visible = false
		ui("_txtAmountGold").visible = false
		ui("_imgReceived").visible = false
		var imageBg := "event13_milestone_inprogress.png"
		match state:
			Event24Data.STATUS.Progress, Event24Data.STATUS.Pass:
				_root.mouse_filter = Control.MOUSE_FILTER_STOP
				ui("_txtAmountToken").visible = true
				ui("_txtAmountGold").visible = true
				imageBg = "e24_quest_bar_grey.png" if state == Event24Data.STATUS.Progress else "e24_quest_bar_green.png"
			Event24Data.STATUS.Done:
				ui("_imgCover").visible = true
				ui("_imgReceived").visible = true
				imageBg = "e24_quest_bar_grey.png"
		(ui("_imgBg") as NinePatchRect).texture = ResMgr.getTexture(imageBg)  # reloadImageTextureWithOldSize

	func setPressCallback(cb: Callable) -> void: _pressCallback = cb

	func _onBtnActionClicked() -> void:
		if _actionData and _pressCallback.is_valid():
			_pressCallback.call(_actionData)

	func getMilestoneID() -> int: return getActionId()
	func getPosGiftCoin() -> Vector2: return GameUtils.getWorldPosition(ui("_imgGiftGold"))
	func getPosGiftToken() -> Vector2: return GameUtils.getWorldPosition(ui("_imgGiftToken"))
	func resetUI() -> void: _root.scale = Vector2.ONE
	func getActionData() -> Event24Data.Action: return _actionData


# ──────────────────────── Event24MilestoneGiftWidget ────────────────────────

class MilestoneGiftWidget extends BaseNode:
	var _giftData = null  # RewardItemData / Event24Data.MilestoneGift
	var _status := 0
	var _layoutClaim: Control
	var _layoutClaimPos := Vector2.ZERO
	var _remindTweens: Array = []

	static func create() -> MilestoneGiftWidget:
		var w := MilestoneGiftWidget.new()
		Event24Widgets._build(w, Ccs.Event24MilestoneGiftWidget)
		w._bind()
		return w

	static func adoptFrom(placeholder: Control) -> MilestoneGiftWidget:
		var w := MilestoneGiftWidget.new()
		EventUiUtils.adopt(w, placeholder)
		w._bind()
		return w

	func _bind() -> void:
		_layoutClaim = ui("_layoutClaim")
		_layoutClaimPos = _layoutClaim.position

	## LobbyAction.getActionButtonMove(-20, ..) + getActionButtonScale(0.16, 0.08, ..): the "claim" bubble bounces
	func playEffectRemindClaimGift() -> void:
		_layoutClaim.position.y -= 22  # y + 22 (Cocos, up)
		_layoutClaim.scale = Vector2(1, 0.9)
		var k := 1.7
		var mv := _layoutClaim.create_tween().set_loops()
		mv.tween_property(_layoutClaim, "position:y", 20.0, 12.0 / 30 * k).as_relative()  # moveBy(0, -20)
		mv.tween_property(_layoutClaim, "position:y", -20.0, 13.0 / 30 * k).as_relative()
		var sc := _layoutClaim.create_tween().set_loops()
		sc.tween_interval(2.0 / 30 * k)
		sc.tween_property(_layoutClaim, "scale", Vector2(1.16, 0.84), 4.0 / 30 * k)
		sc.tween_property(_layoutClaim, "scale", Vector2(0.92, 1.08), 6.0 / 30 * k)
		sc.tween_property(_layoutClaim, "scale", Vector2.ONE, 12.0 / 30 * k)
		_remindTweens = [mv, sc]

	func resetLayoutClaim() -> void:
		for t in _remindTweens:
			if t:
				t.kill()
		_remindTweens = []
		_layoutClaim.scale = Vector2.ONE
		_layoutClaim.position = _layoutClaimPos

	func getData(): return _giftData

	func setIsPayGift(isPayGift: bool) -> void:
		if isPayGift:
			(ui("_imgBox") as NinePatchRect).texture = ResMgr.getTexture("e24_gift_bg_2.png")

	func setGift(gift) -> void:
		_giftData = gift
		var icon: Control = ui("_imgIconItem")
		Utility.reloadImageTexture(icon, ItemUtils.getItemImage(gift.getID()))
		EventUiUtils.fitMin(icon, 60, 60)
		(ui("_txtAmount") as Label).text = GameUtils.formatTextAmountItem(gift.getID(), gift.getAmount())
		setState(gift.getStatus() if gift.has_method("getStatus") else Event24Data.STATUS.Progress)

	## gifts: MilestoneGift[] (the first one is shown)
	func setData(gifts: Array) -> void:
		if not gifts.is_empty():
			setGift(gifts[0])

	func canClaim() -> bool: return _status == Event24Data.STATUS.Pass
	func getStatus() -> int: return _status

	func setState(status: int) -> void:
		_status = status
		resetLayoutClaim()
		var color := Color.WHITE
		match status:
			Event24Data.STATUS.Lock:
				color = Color("#747474")
				EventUiUtils.playTimeline(self, "Lock")
				Utility.reloadImageTexture(ui("_imgIconStatus"), "icon_lock_yellow_2.png")
			Event24Data.STATUS.Progress:
				EventUiUtils.playTimeline(self, "Progress")
			Event24Data.STATUS.Pass:
				EventUiUtils.playTimeline(self, "Pass")
				playEffectRemindClaimGift()
			Event24Data.STATUS.LockBright:
				EventUiUtils.playTimeline(self, "LockBright")
			Event24Data.STATUS.Done:
				color = Color("#747474")
				EventUiUtils.playTimeline(self, "Done")
				Utility.reloadImageTexture(ui("_imgIconStatus"), "check_in_checkbox.png")
		LabelStyle.setTextColor(ui("_txtAmount"), color)


# ──────────────────────── Event24MilestoneWidget ────────────────────────

class MilestoneWidget extends BaseNode:
	const SIZE := Vector2(120, 279)
	var _data: Event24Data.Milestone = null
	var _pressedCallback: Callable
	var _freeGift: MilestoneGiftWidget
	var _payGift: MilestoneGiftWidget

	static func create() -> MilestoneWidget:
		var w := MilestoneWidget.new()
		Event24Widgets._build(w, Ccs.Event24MilestoneWidget)
		w._freeGift = MilestoneGiftWidget.adoptFrom(w.ui("_freeGift"))
		w._payGift = MilestoneGiftWidget.adoptFrom(w.ui("_payGift"))
		GameUtils.initPressableWidget(w.ui("_layoutFreeGift"), func():
			w.onPressed(Event24Data.MILESTONE_TYPE.Free, w._freeGift.getStatus()))
		GameUtils.initPressableWidget(w.ui("_layoutPayGift"), func():
			w.onPressed(Event24Data.MILESTONE_TYPE.Pass, w._payGift.getStatus()))
		return w

	func onPressed(rewardType: int, status: int) -> void:
		if _pressedCallback.is_valid():
			_pressedCallback.call(_data, rewardType, status)

	func setPressCallback(cb: Callable) -> void: _pressedCallback = cb

	func setData(milestoneData: Event24Data.Milestone) -> void:
		_data = milestoneData
		(ui("_txtLevel") as Label).text = str(milestoneData.getMilestoneId())
		_freeGift.setData(milestoneData.getGifts(Event24Data.MILESTONE_TYPE.Free))
		_payGift.setData(milestoneData.getGifts(Event24Data.MILESTONE_TYPE.Pass))
		_payGift.setIsPayGift(true)
		_setIsCanClaim(_freeGift.canClaim() or _payGift.canClaim())

	func _setIsCanClaim(canClaim: bool) -> void:
		Utility.reloadImageTexture(ui("_imgLevelBox"), "e24_milestone_bg_highlighted.png" if canClaim else "e24_milestone_bg.png")

	func setFinishState(isFinished: bool) -> void:
		GameUtils.setGrayScaleEnabled(ui("_imgLevelBox"), not isFinished)


# ──────────────────────── Event24PayWidget ────────────────────────

## the pass pack: the pay channels having the price (shown with 2+), the channel's cheapest pack costing the price,
## the event tokens (and gold) that payment gives, "buy" pays it
class PayWidget extends BaseNode:
	var _price: float = 0
	var _pack: PaymentPackageInfo = null
	var _channelsData: Array = []  # PaymentChannelInfo[]
	var _channelButtons: Array = []  # Event15ChannelPanel.Channel[]
	var _tokens: Array = []  # ItemCell[]

	static func create() -> PayWidget:
		var w := PayWidget.new()
		Event24Widgets._build(w, Ccs.Event24PayWidget)
		w._bindPay()
		return w

	static func adoptFrom(placeholder: Control) -> PayWidget:
		var w := PayWidget.new()
		EventUiUtils.adopt(w, placeholder)
		w._bindPay()
		return w

	func _bindPay() -> void:
		var btn: BaseButton = _nodes.get("_btnBuy")
		if btn:
			btn.pressed.connect(_onPressBtnBuy)
		var panel: Control = _nodes.get("_imgPanel")
		if panel:
			panel.visible = false

	func _onPressBtnBuy() -> void:
		if _pack:
			PaymentQuickPayAPI.onPay(Event24Manager.getInstance().getLayer(), _pack)

	func setPrice(price: float) -> void:
		_price = price
		var txt: Label = _nodes.get("_txtBuyPrice")
		if txt:
			txt.text = MeowUtils.formatNumber(price)
		_syncData()

	func _syncData() -> void:
		if not _price:
			return
		_initChannels()

	## the channel logos fit the channel layout (5 px apart), the default channel selected
	func _initChannels() -> void:
		var shopData := ShopModuleData.getInstance()
		var channels := shopData.getChannelsHasPrice(_price)
		shopData.sortChannels(channels)
		_channelsData = channels
		for c in _channelButtons:
			if is_instance_valid(c):
				c.queue_free()
		_channelButtons = []
		var layoutChannel: Control = ui("_layoutChannel")
		var imgPanel: Control = ui("_imgPanel")
		var channelSize := Vector2.ZERO
		for info in channels:
			var channel := Event15ChannelPanel.Channel.create()
			channel.setChannel(info.channel)
			channelSize = channel.getIconSize() * channel._imgChannel.scale
			channel.setCallback(onSelectChannel)
			_channelButtons.append(channel)
			layoutChannel.add_child(channel)
		if channels.size() > 0:
			var margin := 5.0
			var iconMaxWidth := (layoutChannel.size.x - 10 - margin * (channels.size() - 1)) / channels.size()
			if channelSize.x > iconMaxWidth:
				for c in _channelButtons:
					c.scale = Vector2.ONE * (iconMaxWidth / channelSize.x)
			EventUiUtils.layoutHorizontal(_channelButtons, GameUtils.toNodeSpace(layoutChannel,
				GameUtils.getWorldPosition(imgPanel)), minf(iconMaxWidth, channelSize.x) + margin)
		onSelectChannel(shopData.getDefaultChannel())
		imgPanel.visible = channels.size() > 1

	func onSelectChannel(channel: int) -> void:
		var info = null
		for d in _channelsData:
			if d.channel == channel:
				info = d
		if not info:
			return
		_pack = info.getMinPackForPrice(_price)
		if not _pack:
			return
		(ui("_txtBuyPrice") as Label).text = _pack.getPriceText()
		for b in _channelButtons:
			b.setIsSelected(b.getChannel() == channel)
		_refreshBonusToken()

	## the event tokens of the pack's price (x the channel's token rate) and the gold of the pack
	func _refreshBonusToken() -> void:
		for t in _tokens:
			if is_instance_valid(t):
				t.queue_free()
		_tokens = []
		var rate := ShopModuleData.getInstance().getTokenRate(_pack.getChannel()) if _pack else 1.0
		var tokens := Event15Utils.getListTokenEvent(_pack.getPrice(), _pack.getChannel())
		var value := _pack.getValue()
		tokens.append({"id": value["itemId"], "amount": value["amount"]})
		var ignoreIds := [ItemConstants.ITEM_ID.MEMBER_SHIP_TOKEN, Event15Utils.GIFT_BUNDLE_MARKER_ID.OFFER_1ST,
			Event15Utils.GIFT_BUNDLE_MARKER_ID.EVENT25_MILESTONE]
		var layoutBonus: Control = ui("_layoutBonusToken")
		for token in tokens:
			if int(token["id"]) == ItemConstants.ITEM_ID.EVENT_24_TICKET:
				continue
			var item := ItemCell.create()
			item.scale = Vector2(0.8, 0.8)
			var amount: float = token["amount"] if ignoreIds.has(token["id"]) else token["amount"] * rate
			# the setIcon scale is the INNER scale (times the cell's 0.8): a real item is 1 inside, a bundle too
			var iconScale := Event15Utils.GIFT_BUNDLE_ICON_INNER_SCALE if Event15Utils.isGiftBundleMarker(int(token["id"])) else 0.6
			if token.has("icon"):
				item.setIcon(token["icon"], iconScale, int(token.get("extraId", 0)))
			else:
				item.setID(int(token["id"]))
			Event15Utils.attachBundleOverlayIcon(item, token)
			item.setAmount(floorf(amount))
			item.setAlignVerticalCenter()
			var txt: Control = item.getTxtAmount() if item.has_method("getTxtAmount") else null
			if txt:
				txt.position.y -= 12
			_tokens.append(item)
			layoutBonus.add_child(item)
		layoutBonus.visible = _tokens.size() > 0
		if _tokens.size() > 0:
			var dx := minf(layoutBonus.size.x / tokens.size(), 70)
			EventUiUtils.layoutHorizontal(_tokens, Vector2(layoutBonus.size.x * 0.5, layoutBonus.size.y * 0.65), dx)

	func playCCSAnimBig() -> void: EventUiUtils.playTimeline(self, "Big")
	func playCCSAnimSmall() -> void: EventUiUtils.playTimeline(self, "Small")


# ──────────────────────── Event24Item (lobby) ────────────────────────

class Icon extends EventItem:
	func _init() -> void:
		super()
		_id = EID.EVENT_24

	func getBtnFileName() -> String:
		return "event24_icon.png"

	func onBtnClicked(_sender = null) -> void:
		Event24Manager.getInstance().showPopup()
		Event24Manager.getInstance().sendUpdateInfo(true)

	func _updateReddot() -> void:
		_reddot.visible = Event24Manager.getInstance().getData().hasReddot()

	func getDefaultSize() -> Vector2:
		return Vector2(99, 99)

	func adjust() -> void:
		_setBtnScale(0.85)
