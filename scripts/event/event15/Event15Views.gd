## Event15Views — the parts of Event15Popup and the icon (src/game/event/event15/view/):
## - NodePay / ButtonPay: Event15NodePay.js, Event15ButtonPay.js (the pack carousel, a "break now" button per pack)
## - NodeGift / Reward: Event15NodeGift.js (the gift carousel of the selected pack, wraps round)
## - GrandPrize / SlotMilestone: Event15GrandPrize.js, Event15SlotMilestone.js (the bank milestones bar)
## - Icon: Event15Icon.js (lobby / room icon: the piggy filling up, the gift amount, the voucher bonus)
## Widgets are zero-size nodes, origin = the centre of their root container.
## The pay channels panel is Event15ChannelPanel.gd.
class_name Event15Views
extends RefCounted


static func _build(node: BaseNode, layout: String) -> void:
	node.syncAllChild(layout)
	node.size = Vector2.ZERO
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	LayoutUtils.freezeAnchors(node._rootNode)


## cc.ProgressTimer TYPE_BAR from the bottom (barChangeRate (0, 1), midpoint (0.5, 0)) centred on `parent`
static func createVerticalProgress(parent: Control, frame: String) -> TextureProgressBar:
	var bar := TextureProgressBar.new()
	bar.texture_progress = ResMgr.getTexture(frame)
	bar.fill_mode = TextureProgressBar.FILL_BOTTOM_TO_TOP
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.max_value = 100
	if bar.texture_progress:
		bar.size = bar.texture_progress.get_size()
	parent.add_child(bar)
	parent.move_child(bar, 0)
	bar.position = parent.size * 0.5 - bar.size * 0.5
	return bar


# ──────────────────────── Event15NodePay ────────────────────────

class NodePay extends NodePayBehavior:
	const TIME_ACTION := 0.3

	static func create() -> NodePay:
		var n := NodePay.new()
		Event15Views._build(n, Res.EVENT15_NODE_PAY_CCS)
		n._bindNodePay()
		return n

	func _getButtonWidth() -> float: return ButtonPay.WIDTH
	func _getPageTurnActionTime() -> float: return TIME_ACTION

	## onEnter
	func _ready() -> void:
		_syncData()
		EventBus.addListenerToNode(self, Event15ChannelPanel.ON_CHANGE_CHANNEL, func(d = null): _updateBtn(d))

	## the pay channel changed: the buttons of its piggy packs (the pack shown is kept)
	func _updateBtn(d) -> void:
		if not (d is Dictionary):
			return
		var packs: Array = d.get("packs", [])
		var currentBtn = _btns[_index] if _index >= 0 and _index < _btns.size() else null
		var currentPackId: int = currentBtn.getId() if currentBtn else 0
		for b in _btns:
			if is_instance_valid(b):
				b.queue_free()
		_btns = []
		for i in packs.size():
			var pack: PaymentPackageInfo = packs[i]
			if pack:
				var btn := _addBtn(pack.fishyBankPackId, pack.price, i)
				btn.setLocalPaymentInfo(pack)
		if _node.has_meta(&"_tw") and _node.get_meta(&"_tw") is Tween:  # (get_meta with a null default still errors)
			(_node.get_meta(&"_tw") as Tween).kill()
		EventUiUtils.setX(_node, _layout.size.x * 0.5)
		_doLayout(currentPackId)

	func _syncData() -> void:
		var packs := Event15Data.getInstance().getRewards()
		if packs:
			for i in packs.rewards.size():
				_addBtn(packs.rewards[i].id, packs.rewards[i].price, i)
			_doLayout(0)

	func _addBtn(id: int, price: float, index: int) -> ButtonPay:
		var btn := ButtonPay.create()
		btn.setIndex(index)
		btn.setData(id, price)
		_btns.append(btn)
		_node.add_child(btn)
		return btn

	## the pack to show: the preferred one (a pay channel change), else Event15Manager.getSelectedPackId
	func _adjust(preferredPackId: int) -> void:
		if _btns.is_empty():
			return
		var btnId := preferredPackId if preferredPackId > 0 else Event15Manager.getInstance().getSelectedPackId()
		var btn = getBtn(btnId)
		if not btn:
			btn = _btns[0]
		_node.position.x += -EventUiUtils.getPos(btn).x
		_index = getBtnIndex(btn.getId())
		_updateBtnState()
		Event15Manager.getInstance().setCurrentPayPrice(btn.getPrice())
		Event15Data.getInstance().setSelectedPack(btn.getId())
		var popup = Event15Manager.getInstance().getPopup()
		if popup:
			popup.updatePack()

	func _onSwitchButton() -> void:
		var currBtn = _btns[_index] if _index >= 0 and _index < _btns.size() else null
		if not currBtn:
			return
		Event15Manager.getInstance().setCurrentPayPrice(currBtn.getPrice())
		Event15Data.getInstance().setSelectedPack(currBtn.getId())
		var popup = Event15Manager.getInstance().getPopup()
		if popup:
			popup.updatePack()
		EventBus.dispatchCustomEvent(CustomEvent.EVENT15_ACCUMULATE)

	func getBtn(id: int):
		for b in _btns:
			if b and b.getId() == id:
				return b
		return null

	func getBtnIndex(id: int) -> int:
		for i in _btns.size():
			if _btns[i] and _btns[i].getId() == id:
				return i
		return 0

	func _onAutoSweep() -> void:
		var popup = Event15Manager.getInstance().getPopup()
		if popup:
			popup.setIsIdle(false)


class ButtonPay extends BaseNode:
	const WIDTH := 420.0

	var _id := 0
	var _index := 0
	var _price := 0.0
	var _packPaymentInfo: PaymentPackageInfo = null
	var _btnPay: BaseButton
	var _txt: TextWithIcon

	static func create() -> ButtonPay:
		var b := ButtonPay.new()
		Event15Views._build(b, Res.EVENT15_BUTTON_PAY_CCS)
		b._btnPay = b.ui("_btnPay")
		var txtBreak: Label = b.ui("_txtBreak")
		txtBreak.text = Localization.text("txt_event15_pay_now")
		TextUtils.fitTextWidth(txtBreak, (b.ui("_imgFrameBreak") as Control).size.x * 0.95)
		b._txt = TextWithIcon.create("", Utility.getDefaultFont(), 30, "icon_hammer_2.png")
		b._txt.enableOutline(Color("#008000"), 3)
		b._btnPay.add_child(b._txt)
		b._txt.position = Vector2(b._btnPay.size.x * 0.55, b._btnPay.size.y * 0.4)
		b._btnPay.pressed.connect(b._onClicked)
		return b

	func _onClicked() -> void:
		var evtData := Event15Data.getInstance()
		if evtData.isMaxOpenBank():
			Event15Manager.getInstance().showPopupLimitOpenBank()
			return
		# the pack of the pay channel (none yet: the cheapest pack of the default channel costing the price)
		var payPack := _packPaymentInfo
		if payPack == null:
			payPack = ShopModuleData.getInstance().getMinPackForPrice(_price)
			if payPack:
				payPack = payPack.clone()
				payPack.setFishyBankPackId(_id)
				payPack.shopType = ShopConstant.SHOP_TYPE.SHOP_FISHY_BANK
		if payPack == null:
			PopupManager.showPopupUnavailable()
			return
		var processPay := func():
			var p := evtData.getSelectedRewardPack()
			var g := evtData.getSelectedGift()
			if p and g:
				Event15Manager.getInstance().getNetwork().sendEvent15SelectPackRequest(p.id, g.id)
			var popup = Event15Manager.getInstance().getPopup()
			evtData.markPaymentTracking(popup.getTrackingFromFlow() if popup else null)
			PaymentQuickPayAPI.onPay(popup, payPack, payPack.channel)
		if payPack.channel != ShopConstant.CHANNEL.ZLP:
			processPay.call()
			return
		var message := Localization.text("txt_zlp_confirm_payment").replace("@price@", _txt.getString())
		message = message.replace(" @currency@", "").replace("@shopType@", Localization.text("TXT_EVENT15"))
		ShopModule.getInstance().showPopupConfirmZLP(message, Event15Data.getIconHammerByIndex(_index), processPay, _price)

	func setLocalPaymentInfo(pack: PaymentPackageInfo) -> void:
		_packPaymentInfo = pack

	## (gc.getCurrencySymbol(ShopModuleData.getLocation()): VN market)
	func _updateView() -> void:
		_txt.setString("đ " + MeowUtils.formatNumber(_price, 9, true))
		_txt.setIcon(Event15Data.getIconHammerByIndex(_index))

	func setIndex(i: int) -> void: _index = i
	func getIndex() -> int: return _index
	func getModeId() -> int: return _id
	func getId() -> int: return _id
	func getPrice() -> float: return _price

	func setData(id: int, price: float) -> void:
		_id = id
		_price = price
		_updateView()


# ──────────────────────── Event15NodeGift ────────────────────────

class NodeGift extends BaseNode:
	const DX := 140.0

	var _index := 0
	var _gifts: Array = []  # Reward[]
	var _node: Control
	var _busy := false

	static func create() -> NodeGift:
		var n := NodeGift.new()
		Event15Views._build(n, Res.EVENT15_NODE_GIFT_CCS)
		n._node = n.ui("_node")
		return n

	func _ready() -> void:
		_syncData()

	func _syncData() -> void:
		_addGifts(Event15Data.getInstance().getSelectedRewardPack())

	func _clearGifts() -> void:
		for g in _gifts:
			if is_instance_valid(g):
				g.queue_free()
		_gifts = []
		_node.position = Vector2.ZERO

	## the selected gift is swapped to the middle, the amounts by the fill and the pay channel
	func _addGifts(pack: Event15Data.Pack) -> void:
		_clearGifts()
		if not pack:
			return
		var evtData := Event15Data.getInstance()
		var channelRate := evtData.getChannelRate(Event15Manager.getInstance().getCurrentPayChannel())
		var gifts: Array = pack.gifts
		var selectedGiftId := evtData.getRewards().selectedGiftId
		var selectedIndex := -1
		for i in gifts.size():
			if gifts[i].id == selectedGiftId:
				selectedIndex = i
				break
		if selectedIndex >= 0:
			var middle := gifts.size() / 2
			var tmp = gifts[selectedIndex]
			gifts[selectedIndex] = gifts[middle]
			gifts[middle] = tmp
		for g in gifts:
			if g:
				var amount := ceilf(evtData.getAmountGiftRewardAccumulate(pack.id, g.id) * channelRate)
				var ui := Reward.create()
				ui.id = g.id
				ui.setInfo(ItemGiftData.create(g.id, amount))
				ui.setDelegate(self)
				_gifts.append(ui)
				_node.add_child(ui)
		_layout()
		activeCurrentReward()

	func _layout() -> void:
		EventUiUtils.layoutHorizontal(_gifts, Vector2.ZERO, DX)
		_adjust()

	func _adjust() -> void:
		if _gifts.is_empty():
			return
		var giftId := Event15Data.getInstance().getRewards().selectedGiftId
		var ui = getGift(giftId)
		_node.position.x += -EventUiUtils.getPos(ui).x
		_index = getGiftIndex(giftId)

	func updatePack() -> void:
		_syncData()

	func _deactivateAll() -> void:
		for g in _gifts:
			g.deactive()

	## steps one by one to the gift (0.1 s in all), then activates it
	func _moveToIndex(index: int) -> void:
		var delta := index - _index
		if delta == 0:
			return
		var repeatTime := absi(delta)
		var moveTime := 0.1 / repeatTime
		_deactivateAll()
		var t := create_tween()
		for i in repeatTime:
			t.tween_callback(func(): _moveRightOnce(moveTime) if delta < 0 else _moveLeftOnce(moveTime))
			t.tween_interval(moveTime)
		t.tween_callback(activeCurrentReward)

	func moveToGiftId(id: int) -> void:
		_moveToIndex(getGiftIndex(id))
		var popup = Event15Manager.getInstance().getPopup()
		if popup:
			popup.setIsIdle(false)

	func moveRightOnce(moveTime: float) -> void:
		_deactivateAll()
		_moveRightOnce(moveTime)
		var t := create_tween()
		t.tween_interval(moveTime)
		t.tween_callback(activeCurrentReward)

	## the last gift wraps to the front, the row slides right
	func _moveRightOnce(moveTime: float) -> void:
		if _gifts.size() < 2:
			return
		var first = _gifts[0]
		var last = _gifts.pop_back()
		EventUiUtils.setX(last, EventUiUtils.getPos(first).x - DX)
		_gifts.push_front(last)
		var t := _node.create_tween()
		ActionUtils.tweenMoveBy(t, _node, Vector2(DX, 0), moveTime)  # moveBy: quick taps add up
		t.tween_callback(_onCallbackSwitchGift)

	func moveLeftOnce(moveTime: float) -> void:
		_deactivateAll()
		_moveLeftOnce(moveTime)
		var t := create_tween()
		t.tween_interval(moveTime)
		t.tween_callback(activeCurrentReward)

	func _moveLeftOnce(moveTime: float) -> void:
		if _gifts.size() < 2:
			return
		var first = _gifts.pop_front()
		var last = _gifts[_gifts.size() - 1]
		EventUiUtils.setX(first, EventUiUtils.getPos(last).x + DX)
		_gifts.append(first)
		var t := _node.create_tween()
		ActionUtils.tweenMoveBy(t, _node, Vector2(-DX, 0), moveTime)
		t.tween_callback(_onCallbackSwitchGift)

	## the gift in the middle is the selected one (server + icon + voucher)
	func _onCallbackSwitchGift() -> void:
		var evtData := Event15Data.getInstance()
		evtData.setSelectedGift(getCurrentGift().id)
		var popup = Event15Manager.getInstance().getPopup()
		if popup:
			popup.updateVoucher()
		EventBus.dispatchCustomEvent(CustomEvent.EVENT15_ACCUMULATE)
		Event15Manager.getInstance().getNetwork().sendEvent15SelectPackRequest(evtData.getSelectedRewardPack().id,
			evtData.getSelectedGift().id)

	func getGift(id: int):
		for g in _gifts:
			if g and g.id == id:
				return g
		return _gifts[0] if not _gifts.is_empty() else null

	func getGiftIndex(id: int) -> int:
		for i in _gifts.size():
			if _gifts[i] and _gifts[i].id == id:
				return i
		return 0

	func getCurrentGift():
		return _gifts[_index] if _index >= 0 and _index < _gifts.size() else null

	func activeCurrentReward() -> void:
		var cur = getCurrentGift()
		if cur:
			var gift = getGift(cur.id)
			if gift:
				gift.active()

	func checkSweepGift() -> void:
		var popup = Event15Manager.getInstance().getPopup()
		if popup and popup.isIdle():
			moveLeftOnce(0.1)


## Event15Reward: one gift of the carousel (active: big frame / white amount; inactive: small / blue, tappable)
class Reward extends BaseNode:
	var id := 0
	var _info: ItemGiftData = null
	var _delegate: NodeGift = null
	var _imgContainer: Control
	var _imgIcon: Control
	var _txtAmount: Label

	static func create() -> Reward:
		var r := Reward.new()
		Event15Views._build(r, Res.EVENT15_REWARD_CCS)
		r._imgContainer = r.ui("_imgContainer")
		r._imgIcon = r.ui("_imgIcon")
		r._txtAmount = r.ui("_txtAmount")
		GameUtils.initPressableWidget(r._imgContainer, r._onTouched)
		return r

	func _onTouched() -> void:
		if _delegate:
			_delegate.moveToGiftId(_info.getID())

	func setInfo(info: ItemGiftData) -> void:
		_info = info
		Utility.reloadImageTexture(_imgIcon, ItemUtils.getItemImage(info.getID()))
		_fit(80)
		_placeIcon(_imgContainer.size.y * 0.65)
		_txtAmount.text = MeowUtils.formatNumber(info.getAmount(), 4, true)
		_placeAmount(_imgContainer.size.y * 0.04)

	## the amount (anchor 0.5, 0) at (centre, y): a wider text / font (active: 50) grows the label past its design
	## width and kept its old x (pivot fixed at the design half width), off centre; shrink to the text, keep the
	## anchor in ratio
	func _placeAmount(y: float) -> void:
		_txtAmount.size = Vector2.ZERO
		_txtAmount.pivot_offset = Vector2.ZERO
		_txtAmount.pivot_offset_ratio = Vector2(0.5, 1)
		EventUiUtils.setPos(_txtAmount, Vector2(_imgContainer.size.x * 0.5, y))

	## the icon (anchor 0.5) at (centre, y): a new picture changes its size, so setY's x (read with the old pivot)
	## drifted off centre
	func _placeIcon(y: float) -> void:
		_imgIcon.pivot_offset = _imgIcon.size * 0.5
		EventUiUtils.setPos(_imgIcon, Vector2(_imgContainer.size.x * 0.5, y))

	## UIUtils.fitSize(icon, s, s)
	func _fit(s: float) -> void:
		_imgIcon.pivot_offset = _imgIcon.size * 0.5
		EventUiUtils.fitMin(_imgIcon, s, s)

	func _isBuffGold() -> bool:
		var im = ItemsManager.getInstance()
		return im.has_method("checkFreemodeBuffGoldItem") and im.checkFreemodeBuffGoldItem(_info.getID())

	func active() -> void:
		Utility.reloadImageTexture(_imgContainer, "event15_frame_reward_1.png")
		LabelStyle.setFontSize(_txtAmount, 50)
		LabelStyle.setTextColor(_txtAmount, Color.WHITE)
		LabelStyle.enableOutline(_txtAmount, Color("#6A200F"), 2)
		LabelStyle.enableShadow(_txtAmount, Color.BLACK, Vector2(0, -1), 0)
		_placeAmount(_imgContainer.size.y * 0.14)
		_imgContainer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fit(100 if _isBuffGold() else 80)
		_placeIcon(_imgContainer.size.y * 0.75)

	func deactive() -> void:
		Utility.reloadImageTexture(_imgContainer, "event15_frame_reward_2.png")
		LabelStyle.setFontSize(_txtAmount, 40)
		LabelStyle.setTextColor(_txtAmount, Color("#9ADBFE"))
		LabelStyle.enableOutline(_txtAmount, Color("#121F60"), 2)
		LabelStyle.enableShadow(_txtAmount, Color("#121F60"), Vector2(0, -1), 0)
		_placeAmount(_imgContainer.size.y * 0.04)
		_imgContainer.mouse_filter = Control.MOUSE_FILTER_STOP
		_fit(90 if _isBuffGold() else 60)
		_placeIcon(_imgContainer.size.y * 0.65)

	func setDelegate(d: NodeGift) -> void:
		_delegate = d


# ──────────────────────── Event15GrandPrize ────────────────────────

## the bank milestones: the break count fills the bar (animated after a break), the reached milestones are claimed
class GrandPrize extends BaseNode:
	const MARGIN_LEFT := 60.0
	const MAX_PROGRESS_WIDTH := 510.0

	var _milestones: Array = []  # SlotMilestone[]
	var _firstAccum := 0.0
	var _lastAccum := 0.0
	var _currentAccumulate := 0.0
	var _timeToAnim := 1.0
	var _data: Event15Data.Milestones = null
	var _isAnimating := false
	var _deltaAccumulate := 0.0
	var _cacheAnimAccumulate := 0.0
	var _startTime := 0.0
	var _imgProgressBg: Control
	var _imgProgress: Control
	var _txtAccumulate: Label
	var _imgToken: Control

	static func create() -> GrandPrize:
		var g := GrandPrize.new()
		Event15Views._build(g, Res.EVENT15_GRAND_PRIZE_CCS)
		g._imgProgressBg = g.ui("_imgProgressBg")
		g._imgProgress = g.ui("_imgProgress")
		g._txtAccumulate = g.ui("_txtAccumulate")
		g._imgToken = g.ui("_imgToken")
		return g

	## onEnter
	func _ready() -> void:
		set_process(false)
		_syncData()
		EventBus.addListenerToNode(self, CustomEvent.EVENT15_AFTER_BREAK_PIGGY, func(_d = null): onEarnToken())

	func syncData() -> void:
		_syncData()

	func _syncData() -> void:
		_syncFishyBank()
		_syncMilestones()
		_updateData()
		Utility.reloadImageTexture(_imgToken, Event15Data.getIconBig()["normal"])

	func _syncFishyBank() -> void:
		var ms := Event15Data.getInstance().getMilestones()
		if ms:
			_txtAccumulate.text = str(int(ms.fishyBank))
			_currentAccumulate = ms.fishyBank

	func _syncMilestones() -> void:
		var ms := Event15Data.getInstance().getMilestones()
		_data = ms
		_clearMilestone()
		if not ms:
			return
		for i in ms.milestones.size():
			var m: Event15Data.MilestoneReward = ms.milestones[i]
			if i == 0:
				_firstAccum = m.fishyBankAccum
			if i == ms.milestones.size() - 1:
				_lastAccum = m.fishyBankAccum
			var ui := SlotMilestone.create()
			ui.setData(m)
			_milestones.append(ui)
			_imgProgressBg.add_child(ui)
		var dx: float = (_imgProgressBg.size.x - MARGIN_LEFT) / maxi(1, _milestones.size() - 1)
		EventUiUtils.layoutHorizontal(_milestones, Vector2(_imgProgressBg.size.x * 0.5 + MARGIN_LEFT * 0.5, _imgProgressBg.size.y * 0.5), dx)
		_updateProgress()

	func _clearMilestone() -> void:
		for m in _milestones:
			if is_instance_valid(m):
				m.queue_free()
		_milestones = []

	func _updateProgress(isPlayAnim: bool = false) -> void:
		if not _data:
			return
		var fishBank := _currentAccumulate if isPlayAnim else _data.fishyBank
		var w := 0.0
		if fishBank <= _firstAccum:
			w = (fishBank / _firstAccum) * MARGIN_LEFT if _firstAccum != 0 else 0.0
		else:
			var prev = getPrevMilestone(fishBank)
			var next = getNextMilestone(fishBank)
			if prev:
				if next:
					var px: float = EventUiUtils.getPos(prev).x
					var nx: float = EventUiUtils.getPos(next).x
					w = px + (nx - px) * ((fishBank - prev.getAccum()) / (next.getAccum() - prev.getAccum()))
				else:
					w = MAX_PROGRESS_WIDTH
		var width := w - 5
		updateProgressWidth(width if width >= 0 else w)

	func updateProgressWidth(width: float) -> void:
		UIUtils.setCocosWidth(_imgProgress, width)

	func _updateMilestone() -> void:
		if not _data:
			return
		for m in _data.milestones:
			var ui = getMilestone(m.id)
			if ui:
				ui.setData(m)
		_txtAccumulate.text = str(int(ceilf(_currentAccumulate)))

	## a full bank wraps after a second (the progress restarts), else the queued voucher popup plays
	func _updateData() -> void:
		var evtData := Event15Data.getInstance()
		_data = evtData.getMilestones()
		_updateProgress()
		_updateMilestone()
		_checkAndClaimMilestone()
		var maxAcc := evtData.getMaxMilestoneAccumulate()
		var t := create_tween()
		if ceilf(_currentAccumulate) >= maxAcc and maxAcc > 0:
			evtData.spentFishyBank(maxAcc)
			_currentAccumulate = 0
			t.tween_interval(1)
			t.tween_callback(func():
				_updateProgress(true)
				_updateMilestone()
				onEarnToken())
		else:
			t.tween_interval(0.5)
			t.tween_callback(Event15Manager.getInstance().playFuncQueue)

	func _checkAndClaimMilestone() -> void:
		if not _data:
			return
		var canClaimGift := false
		for m in _data.milestones:
			var ui = getMilestone(m.id)
			if ui and ui.canClaim():
				canClaimGift = true
		if canClaimGift:
			Event15Manager.getInstance().getNetwork().sendEvent15ClaimMilestoneRequest(-1)

	func onClaimMilestones(milestoneIds: Array) -> void:
		var dt := 0.0
		for id in milestoneIds:
			var ui = getMilestone(id)
			if ui:
				ui.claimGift(dt, Callable())
				dt += 0.3

	func getMilestone(id: int):
		for m in _milestones:
			if m and m.getId() == id:
				return m
		return null

	func getPrevMilestone(fishBank: float):
		var maxAcc := 0.0
		var res = null
		for m in _milestones:
			var acc: float = m.getAccum()
			if acc <= fishBank and acc > maxAcc:
				maxAcc = acc
				res = m
		return res

	func getNextMilestone(fishBank: float):
		var minAcc := _lastAccum + 1
		var res = null
		for m in _milestones:
			var acc: float = m.getAccum()
			if acc > fishBank and acc < minAcc:
				minAcc = acc
				res = m
		return res

	func getTokenWidget() -> Control:
		return _imgToken

	## after a break: the count runs up over a second
	func onEarnToken() -> void:
		var maxAcc := Event15Data.getInstance().getMaxMilestoneAccumulate()
		var token := 0.0
		if _data and _data.fishyBank >= maxAcc:
			token = maxAcc - _currentAccumulate
		elif _data:
			token = _data.fishyBank - _currentAccumulate
		_deltaAccumulate = token
		_cacheAnimAccumulate = _currentAccumulate
		if _deltaAccumulate > 0:
			_startTime = TimeUtil.now()
			set_process(true)
			_isAnimating = true
		else:
			Event15Manager.getInstance().playFuncQueue()

	func _process(_dt: float) -> void:
		var now := TimeUtil.now()
		if now - _startTime > _timeToAnim:
			set_process(false)
			_currentAccumulate = _cacheAnimAccumulate + _deltaAccumulate
			_updateData()
			_isAnimating = false
		else:
			_currentAccumulate = _cacheAnimAccumulate + (now - _startTime) * _deltaAccumulate / _timeToAnim
			_txtAccumulate.text = str(int(floorf(_currentAccumulate)))
			_updateProgress(true)

	func isAnimating() -> bool:
		return _isAnimating


class SlotMilestone extends BaseNode:
	var _data: Event15Data.MilestoneReward = null
	var _gifts: Array = []  # ItemCell[]
	var _accum := 0.0
	var _state := 0
	var _txtAccum: Label
	var _imgFrameIcon: Control
	var _imgSlot: Control
	var _imgDone: Control

	static func create() -> SlotMilestone:
		var s := SlotMilestone.new()
		Event15Views._build(s, Res.EVENT15_MILESTONE_SLOT_CCS)
		s._txtAccum = s.ui("_txtAccum")
		s._imgFrameIcon = s.ui("_imgFrameIcon")
		s._imgSlot = s.ui("_imgSlot")
		s._imgDone = s.ui("_imgDone")
		return s

	func setData(data: Event15Data.MilestoneReward) -> void:
		_data = data
		if data:
			setGifts(data.gifts)
			setState(data.state)
			setAccum(data.fishyBankAccum)

	func setAccum(a: float) -> void:
		_accum = a
		_txtAccum.text = str(int(a))

	func setState(state: int) -> void:
		_state = state
		match state:
			Event15Data.MILESTONE_STATE.CLAIMED:
				setStateClaimed()
			_:
				setStateBlock()

	func setStateBlock() -> void:
		_imgSlot.visible = true
		_txtAccum.visible = true
		_imgDone.visible = false
		for g in _gifts:
			g.visible = true

	func setStateClaimed() -> void:
		_imgSlot.visible = false
		_txtAccum.visible = false
		_imgDone.visible = true
		for g in _gifts:
			g.visible = false

	func setGifts(gifts: Array) -> void:
		for g in _gifts:
			if is_instance_valid(g):
				g.queue_free()
		_gifts = []
		for gift in gifts:
			var item := ItemCell.create()
			item.setID(gift.id)
			item.setAmount(gift.amount)
			item.setItemTouched(false)
			item.setItemTouchCallback(true, _onGiftTouched)
			var gem := ItemsManager.getInstance().checkItemCategory(gift.id, ItemConstants.CATEGORY.GEM)
			formatGift(item, Vector2(50, 50) if gem else Vector2(70, 70))
			_gifts.append(item)
			add_child(item)
		if not _gifts.is_empty():
			EventUiUtils.layoutHorizontal(_gifts, Vector2(0, -40), _imgSlot.size.x / _gifts.size())

	func formatGift(gift: ItemCell, s: Vector2) -> void:
		EventRewardUtils.formatItemCell(gift, s)
		gift.setAmountY(15)
		LabelStyle.setFontSize(gift._txtAmount, 20)
		gift._refitAmount()
		LabelStyle.setTextColor(gift._txtAmount, Color("#FFFF00"))
		LabelStyle.enableOutline(gift._txtAmount, Color("#5D0808"), 2)
		LabelStyle.enableShadow(gift._txtAmount, Color("#5D0808"), Vector2.ZERO, 0)

	func getAccum() -> float: return _accum
	func getId() -> int: return _data.id if _data else -1

	func getPosClaimGift() -> Vector2:
		return GameUtils.getWorldPosition(_gifts[0] if not _gifts.is_empty() else _imgSlot)

	func canClaim() -> bool:
		return _data != null and _data.canClaim()

	func _onGiftTouched(sender: Control, _type: int) -> void:
		var popup = Event15Manager.getInstance().getPopup()
		if popup:
			popup.showItemHintAtNode(int(sender.get_meta(&"id", 0)), sender, 20)

	func claimGift(delay: float, callback: Callable) -> void:
		if not _data:
			return
		for g in _data.gifts:
			collectGift(g.id, g.amount, delay, callback)
		var t := create_tween()
		t.tween_interval(delay)
		t.tween_callback(setStateClaimed)

	## the icons fly to the lobby inventory button
	func collectGift(itemId: int, itemAmount: float, delay: float, callback: Callable) -> void:
		var parent := PopupManager.getParentForPopup()
		if parent == null:
			return
		var lobby = ScreenMgr.getCurrScreen()
		var toPos := Vector2.ZERO
		if lobby is BaseNode and lobby.hasUi("_btnInventory"):
			toPos = GameUtils.getWorldPosition(lobby.ui("_btnInventory"))
		var amount := GameUtils._getItemAmountForCollectingAmin(itemId, itemAmount)
		var im = ItemsManager.getInstance()
		if im.has_method("checkItemUseTime") and im.checkItemUseTime(itemId):
			amount = 1
		var onFinish := func():
			GameUtils.animEarnItem(itemId, itemAmount, parent, GameUtils.toNodeSpace(parent, toPos))
			if callback.is_valid():
				callback.call()
		ActionUtils.collectItems(parent, RewardActions.COLLECTING_ANIM_PREFIX + str(itemId), GameUtils.getAnimFrames(itemId),
			amount, GameUtils.toNodeSpace(parent, getPosClaimGift()), GameUtils.toNodeSpace(parent, toPos), Callable(), 1,
			Vector2(100, 100), Vector2(40, 40), onFinish, Callable(), delay)


# ──────────────────────── Event15Icon ────────────────────────

## the piggy icon (RootEventIcon in the JS): the gray piggy fills with the coloured one, the gift amount (or %,
## FULL, "take gift"), the voucher bonus, the time left
class Icon extends EventItem:
	const FROM := {LOBBY = 0, FREE_MODE = 1, SHOP = 2}

	var _from := 0
	var _iconView: BaseNode = null
	var _imgPlay: Control
	var _imgReddot: Control
	var _imgFrame: Control
	var _txtFull: Label
	var _txtTimeLeft: Label
	var _imgBonus: Control
	var _txtBonus: Label
	var _txtAccum: TextWithIcon
	var _progressBar: TextureProgressBar

	func _init(from: int = 0) -> void:
		_from = from
		super()
		_id = EventConstant.EVENT_ID.EVENT_15

	func getDefaultSize() -> Vector2:
		return Vector2(100, 75)

	## the Event15Icon layout; _imgPlay is the button (scale 0.95 while held)
	func _addBtn() -> void:
		_iconView = BaseNode.new()
		Event15Views._build(_iconView, Res.EVENT15_ICON_CCS)
		add_child(_iconView)
		_placeIconView()
		resized.connect(_placeIconView)
		_imgPlay = _iconView.ui("_imgPlay")
		_imgReddot = _iconView.ui("_imgReddot")
		_imgFrame = _iconView.ui("_imgFrame")
		_txtFull = _iconView.ui("_txtFull")
		_txtTimeLeft = _iconView.ui("_txtTimeLeft")
		_imgBonus = _iconView.ui("_imgBonus")
		_txtBonus = _iconView.ui("_txtBonus")
		_btn = TextureButton.new()  # (the base keeps a button; the layout's _imgPlay takes the touch)
		_btn.visible = false
		_btn.size = _imgPlay.size
		add_child(_btn)
		GameUtils.initPressableWidget(_imgPlay, _onClicked)
		_progressBar = Event15Views.createVerticalProgress(_imgPlay, Event15Data.getIconSmall()["normal"])
		_progressBar.value = 66
		for n in [_txtTimeLeft, _imgReddot, _imgFrame, _imgBonus]:
			_imgPlay.move_child(n, -1)
		_imgReddot.visible = false
		_txtAccum = TextWithIcon.create("", Utility.getDefaultFont(), 24, ItemUtils.getItemImage(ItemConstants.ITEM_ID.EVENT15_TOKEN))
		_txtAccum.setIconScale(0.7)
		_txtAccum.setColor(Color("#6A200F"))
		_txtAccum.visible = false
		_imgFrame.add_child(_txtAccum)
		_txtAccum.position = Vector2(_imgFrame.size.x * 0.5, _imgFrame.size.y * 0.4)

	## _adjust: the layout at the default size's centre, Cocos y up: a bigger content size (the room column's
	## setContentSize(120, 140)) keeps it at the bottom-left default rect, not the top (it drew 20 px above the row
	## centre, its FULL label over the offer timer above)
	func _placeIconView() -> void:
		var d := getDefaultSize()
		_iconView.position = Vector2(d.x * 0.5, size.y - d.y * 0.5)

	func adjust() -> void:
		if _timeText:
			_timeText.visible = false
		if _reddot:
			_reddot.visible = false

	func _addRedDot() -> void:
		super()
		_reddot.visible = false

	func _ready() -> void:
		super()
		EventBus.addListenerToNode(self, CustomEvent.EVENT15_ACCUMULATE, func(_d = null): _syncAccum())
		EventBus.addListenerToNode(self, CustomEvent.EVENT15_CLAIM_REWARD, func(_d = null): updateAfterClaimReward())
		_syncData()

	func _onClicked() -> void:
		Event15Manager.getInstance().showPopupWithShopInfo()

	func onBtnClicked(_sender = null) -> void:
		_onClicked()

	func syncData() -> void:
		_syncData()

	func _syncData() -> void:
		_syncTheme()
		_syncAccum()
		_syncEXP()
		updateReddot()
		updateVoucher()

	func _syncTheme() -> void:
		var config := Event15Data.getIconSmall()
		Utility.reloadImageTexture(_imgPlay, config["gray"])
		_progressBar.texture_progress = ResMgr.getTexture(config["normal"])
		if _progressBar.texture_progress:
			_progressBar.size = _progressBar.texture_progress.get_size()
		_progressBar.position = _imgPlay.size * 0.5 - _progressBar.size * 0.5

	## the gift amount of the fill (or "take gift" when a break is ready, % / FULL)
	func _syncAccum() -> void:
		var evtData := Event15Data.getInstance()
		var acc := evtData.getAccumulate()
		if not acc:
			return
		var percent := evtData.getPercentageAccumulate()
		LabelStyle.setFontSize(_txtFull, 25)
		if evtData.hasReward():
			percent = 1
			_txtFull.visible = true
			_txtFull.text = Localization.text("txt_take_gift")
			_txtAccum.visible = false
			TextUtils.fitTextWidth(_txtFull, 90)
		else:
			if acc.current < acc.max:
				var gift := evtData.getSelectedGift()
				_txtAccum.setString(MeowUtils.formatNumber(evtData.getAmountGiftOfCurrentAccumulate(), 5, true))
				if gift:
					_txtAccum.setIcon(ItemUtils.getItemImageSmall(gift.id))
				_txtFull.text = str(int(percent * 100)) + "%"
			else:
				_txtFull.text = Localization.text("txt_full")
			_txtFull.visible = true
			_txtAccum.visible = false
		_progressBar.value = clampf(percent * 100, 0, 100)
		if _from != FROM.SHOP:
			EventBus.dispatchCustomEvent(CustomEvent.EVENT15_UPDATE_ICON)

	func _syncEXP() -> void:
		setTime(Event15Data.getInstance().getEXP() - TimeUtil.now())

	func setTime(remainTime: float) -> void:
		_remainTime = remainTime
		if remainTime > 0:
			_ticking = true
			updateRemainTime(0)
		else:
			visible = false  # TODO: EventCycleHintRefreshManager (wait for the next cycle)

	func updateRemainTime(dt: float) -> void:
		_remainTime -= dt
		if _remainTime <= 0:
			_ticking = false
			visible = false
			return
		_txtTimeLeft.text = TimeUtil.formatCountdownTime(_remainTime)
		TextUtils.fitTextWidth(_txtTimeLeft, 85)

	func setUpForShop() -> void:
		_imgFrame.visible = false

	func updateReddot() -> void:
		_imgReddot.visible = Event15Data.getInstance().hasReddot()

	func setRedDotVisible(v: bool) -> void:
		_imgReddot.visible = v

	func _onEarnToken() -> void:
		updateReddot()

	func updateVoucher() -> void:
		var voucher := GiftVoucherManager.getInstance().findBestVoucher(ProtoEnum.common.ShopType.PiggyBank)
		_imgBonus.visible = voucher != null
		if voucher:
			_txtBonus.text = "+%d%%" % voucher.getBonusPercentage()

	func updateAfterClaimReward() -> void:
		_syncAccum()
		updateReddot()
