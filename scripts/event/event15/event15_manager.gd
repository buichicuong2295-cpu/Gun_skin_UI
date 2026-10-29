## Event15Manager — ported from src/game/event/event15/Event15Manager.js (+ network/Event15NetworkHandler.js and
## Event15NetworkProtocol.js as the inner Network and packets: the old binary protocol, + ResponseClaimVoucherReward
## protobuf). The piggy bank popup, the break (reward layer with the hammer), the bank milestones.
## The shop: showPopupWithShopInfo (SHOP_FISHY_BANK info first), filterShopPackPayment (ShopModule.checkAndFilterPacks).
## TODO: EventCycleHintRefreshManager (next cycle hint), LogUtils payment tracking. Event15PopupMilestone is not ported:
## its layout (Event15MilestonePopup.json) does not exist and nothing opens it (no _btnGift).
class_name Event15Manager
extends RefCounted

const POPUP_NAME := "Event15Popup"  # CONSTANTS.NODE_NAME.EVENT15_POPUP

static var _instance: Event15Manager = null

var _popup: Node = null
var _currentPayPrice := 0.0
var _currentPayChannel := 0
var _showPopupCnt := 0
## the pack forced open (showPopup with forcePack, Event35 when torches are missing); -1 = none
var _requestedPackId := -1
var _funcQueue: Array = []
var _popupFromFeature := ""
var _brokePiggyCallback: Callable = Callable()
var _network := Network.new()


static func getInstance() -> Event15Manager:
	if _instance == null:
		_instance = Event15Manager.new()
	return _instance


func getNetwork() -> Network: return _network


func clearOnLogin() -> void:
	_showPopupCnt = 0
	_requestedPackId = -1
	_funcQueue = []


func setPopupFromFeature(f: String) -> void: _popupFromFeature = f
func getPopupFromFeature() -> String: return _popupFromFeature
func clearPopupFromFeature() -> void: _popupFromFeature = ""
func setBrokePiggyCallback(cb: Callable) -> void: _brokePiggyCallback = cb
func getBrokePiggyCallback() -> Callable: return _brokePiggyCallback
func setCurrentPayPrice(p: float) -> void: _currentPayPrice = p
func getCurrentPayPrice() -> float: return _currentPayPrice
func setCurrentPayChannel(c: int) -> void: _currentPayChannel = c
func getCurrentPayChannel() -> int: return _currentPayChannel
func getPopup() -> Node: return _popup if is_instance_valid(_popup) else null
func getShowPopupCnt() -> int: return _showPopupCnt


func setPopup(popup: Node) -> void:
	_popup = popup
	_showPopupCnt += 1


## resourceId: the gift to preselect; packId: the pack to open (-1 = the popup's choice); forcePack: packId wins
## over the voucher pack
func showPopup(closeCallback: Callable = Callable(), resourceId: int = 0, packId: int = -1,
		fromFlow = null, forcePack: bool = false) -> void:
	var completed := [false]
	var complete := func():
		if completed[0]:
			return
		completed[0] = true
		if closeCallback.is_valid():
			closeCallback.call()
	var evtData := Event15Data.getInstance()
	if not evtData.isAvailable():
		PopupManager.showPopupSomethingWentWrong(0)
		complete.call()
		return
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.has_node(POPUP_NAME):
		complete.call()
		return
	if resourceId != 0:  # (ItemConstants.ITEM_ID.NONE is undefined in the JS)
		evtData.setSelectedGift(resourceId)
	_requestedPackId = packId if forcePack and packId >= 0 else -1
	if packId >= 0:
		evtData.setSelectedPack(packId)
	var popup := Event15Popup.new()
	popup.name = POPUP_NAME
	popup.setTrackingFromFlow(fromFlow)
	popup.setCloseCallback(complete)
	popup.setHideCallback(complete)
	parent.add_child(popup)
	popup.show_popup()


## the piggy bank after its shop info (the pay channels / packs): ShopModule.cmdSendShopInfo(SHOP_FISHY_BANK)
func showPopupWithShopInfo() -> void:
	ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_FISHY_BANK, func(): showPopup())


## ShopModule.checkAndFilterPacks(SHOP_FISHY_BANK): per piggy pack the cheapest shop pack costing its price (a
## clone carrying the piggy pack id), no two of the same price
func filterShopPackPayment(shopPacks: Array) -> Array:
	var evtData := Event15Data.getInstance()
	if not evtData.isAvailable() or evtData.getRewards() == null:
		return []
	var arr := []
	var packs: Array = evtData.getRewards().rewards
	for i in range(packs.size() - 1, -1, -1):
		var pack = packs[i]
		var found := _getPaymentPack(shopPacks, pack.price, pack.id)
		if found and not arr.any(func(p): return p.price == found.price):
			found.shopType = ShopConstant.SHOP_TYPE.SHOP_FISHY_BANK
			arr.append(found)
	arr.reverse()
	return arr


## Event15Utils.getPaymentPack: the cheapest pack costing at least price, cloned with the piggy pack id
static func _getPaymentPack(packs: Array, price: float, fishyBankPackId: int) -> PaymentPackageInfo:
	var best: PaymentPackageInfo = null
	var maxPrice := 99999999999.0
	for p in packs:
		if p and p.price < maxPrice and p.price >= price:
			best = p
			maxPrice = p.price
	if best == null:
		return null
	var result := best.clone()
	result.setFishyBankPackId(fishyBankPackId)
	return result


func checkAndReqClaimReward() -> void:
	if Event15Data.getInstance().hasReward():
		_network.sendEvent15ClaimRewardRequest()


func showPopupLimitOpenBank() -> void:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.has_node("PopupLimitOpenBankEvent15"):
		return
	var message := Localization.text("txt_event15_noti_limit").replace("@num@", str(Event15Data.getInstance().getOpenBankData().max))
	var popup := PopupInformWithEmo.new()
	popup.name = "PopupLimitOpenBankEvent15"
	parent.add_child(popup)
	popup.setEmo("event15_icon_big.png")
	popup.setMessage(message)
	popup.runActionAppear()


func showEffectLayer(itemId: int) -> void:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.has_node("Event15EffectLayer"):
		return
	var effect := Event15Popups.EffectLayer.new()
	effect.name = "Event15EffectLayer"
	effect.z_index = 10
	parent.add_child(effect)
	effect.showEffect(itemId)


## gifts: Gift[] (id, amount); the break: the hammer, the gifts jump out of the piggy
func showRewardLayer(gifts: Array, id: int) -> void:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.has_node("Event15RewardLayer"):
		return
	var popup := Event15Popups.RewardLayer.new()
	popup.name = "Event15RewardLayer"
	popup.z_index = 10
	parent.add_child(popup)
	popup.setItems(gifts, id)
	popup.play()
	LobbyModule.getInstance().sendUpdateInventory()
	if LobbyModule.getInstance().has_method("sendUpdateProfileUserInfo"):
		LobbyModule.getInstance().call("sendUpdateProfileUserInfo")
	var room = RoomScene.instance
	if room and room.has_method("playEffectUserEarnGold"):
		for g in gifts:
			if g and g.id == ItemConstants.ITEM_ID.GOLD:
				room.playEffectUserEarnGold(g.amount)


## the forced pack (Event35), else the voucher's pack, else the server's choice
func getSelectedPackId() -> int:
	var evtData := Event15Data.getInstance()
	var requested := _requestedPackId
	if requested >= 0 and evtData.getPacks().any(func(p): return p and p.id == requested):
		return requested
	if _showPopupCnt <= 1000:
		var voucher := GiftVoucherManager.getInstance().findBestVoucher(ProtoEnum.common.ShopType.PiggyBank)
		for pack in evtData.getPacks():
			if voucher and pack.id == voucher.getFeaturePackID():
				return pack.id
	return evtData.getRewards().selectedPackId


## a voucher reward waits for the break / the grand prize animation
func showPopupVoucherReward(voucher: GiftVoucherManager.Info, items: Array) -> void:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return
	var popup = getPopup()
	var isAnimating: bool = popup != null and popup.isAnimating()
	var func_ := func():
		var layer := load("res://scripts/gift_voucher/view/GiftVoucherClaimLayer.gd")
		if layer and layer.has_method("claim"):
			layer.claim(voucher, items, Callable())
		else:
			# GiftVoucherClaimLayer._onHideDone: the boxes held during the voucher reward open now
			RewardManager.showClaimItemLayer(items, func():
				var bb := BlindBoxManager.getInstance()
				bb.setPendingOpenBlindBox(false)
				bb.checkAndQuickOpenBlindBox())
	if parent.has_node("Event15RewardLayer") or isAnimating:
		addFuncToQueue(func_)
	else:
		func_.call()


func addFuncToQueue(f: Callable) -> void:
	if f.is_valid():
		_funcQueue.append(f)


func playFuncQueue() -> void:
	if not _funcQueue.is_empty():
		var f: Callable = _funcQueue.pop_front()
		if f.is_valid():
			f.call()


func refreshReddot() -> void:
	var icon = EventManager.getInstance().getEventIcon(EventConstant.EVENT_ID.EVENT_15)
	if icon and icon.has_method("updateReddot"):
		icon.updateReddot()


# ──────────────────────── Event15NetworkHandler ────────────────────────

class Network extends RootNetworkHandler:
	const LOG_TAG := "[Event15NetworkHandler]"

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		match id:
			PacketId.EVENT15_INFO:
				onEvent15InfoResponse(InfoResponse.new(data))
			PacketId.EVENT15_ACCUM:
				onEvent15AccumulateResponse(AccumulateResponse.new(data))
			PacketId.EVENT15_REWARD_INFO:
				onEvent15RewardInfoResponse(RewardInfoResponse.new(data))
			PacketId.EVENT15_REWARD_CLAIM:
				onEvent15RewardClaimResponse(ClaimRewardResponse.new(data))
			PacketId.EVENT15_CLAIM_MILESTONE:
				onEvent15ClaimMilestoneResponse(ClaimMilestoneResponse.new(data))
			PacketId.EVENT15_RESET_MILESTONE:
				onEvent15ResetMilestoneResponse(ResetMilestoneResponse.new(data))
			ProtoCmd.EVENT_15_USE_VOUCHER:
				onEvent15UseVoucherResponse(Proto.decode("event15.ResponseClaimVoucherReward", InPacket.new(data).getFlatBuffer()))
			_:
				return false
		return true

	# ── requests ──

	## an empty info request (the next cycle refresh)
	func sendInfoRequest() -> void:
		sendPacketId(PacketId.EVENT15_INFO)

	func sendEvent15ClaimRewardRequest() -> void:
		sendPacketId(PacketId.EVENT15_REWARD_CLAIM)

	## id -1: every claimable milestone
	func sendEvent15ClaimMilestoneRequest(id: int) -> void:
		var data := Event15Data.getInstance()
		if not data.canClaimMilestone():
			return
		if id != -1 and not data.canClaimMilestoneId(id):
			return
		var req := ClaimMilestoneRequest.new()
		req.id = id
		sendPacket(req)

	func sendEvent15SelectPackRequest(packId: int, giftId: int) -> void:
		var req := SelectPackRequest.new()
		req.packId = packId
		req.giftId = giftId
		sendPacket(req)

	# ── responses ──

	func onEvent15InfoResponse(r: InfoResponse) -> void:
		var evtData := Event15Data.getInstance()
		evtData.setEnabled(true)
		evtData.setEXP(r.endTime)
		evtData.setTheme(r.theme)
		evtData.setRewards(r.packs)
		evtData.setAccumulate(r.accumulate)
		evtData.setMilestones(r.milestones)
		evtData.setItemsValue(r.itemsValue)
		evtData.setOpenBankData(r.openBankData)
		evtData.setChannelRateMap(r.channelRateMap)
		evtData.setMinPrice(r.minPrice)
		evtData.setNextCycleReadyAt(r.nextCycleReadyAt)
		# TODO: EventCycleHintRefreshManager.onInfoUpdated; MenuLayer.refreshFishyBankIcon (lobby)
		var layer = ScreenMgr.getCurrScreen()
		if layer and layer.has_method("refreshFishyBankIcon"):
			layer.refreshFishyBankIcon()
		EventManager.getInstance().refreshEvent(EventConstant.EVENT_ID.EVENT_15)

	func onEvent15AccumulateResponse(r: AccumulateResponse) -> void:
		Event15Data.getInstance().setCurrentAccumulate(r.accumulate)
		var popup = Event15Manager.getInstance().getPopup()
		if popup:
			popup.updatePack()
			EventBus.dispatchCustomEvent(CustomEvent.EVENT15_ACCUMULATE)
		elif ScreenMgr.getCurScreenId() == ScreenMgr.SCREEN_ID.LOBBY:
			EventBus.dispatchCustomEvent(CustomEvent.EVENT15_ACCUMULATE)

	func onEvent15ClaimMilestoneResponse(r: ClaimMilestoneResponse) -> void:
		if r.resultCode != 1:
			PopupManager.showPopupSomethingWentWrong(r.resultCode)
			return
		var evtData := Event15Data.getInstance()
		var popup = Event15Manager.getInstance().getPopup()
		var grandPrize = popup.getGrandPrizeWidget() if popup else null
		for milestoneId in r.milestones:
			var m := evtData.getMilestone(milestoneId)
			if m:
				m.state = Event15Data.MILESTONE_STATE.CLAIMED
		if grandPrize:
			grandPrize.onClaimMilestones(r.milestones)
		if popup:
			popup.updateReddot()
		if LobbyModule.getInstance().has_method("sendUpdateProfileUserInfo"):
			LobbyModule.getInstance().call("sendUpdateProfileUserInfo")
		LobbyModule.getInstance().sendUpdateInventory()
		EventBus.dispatchCustomEvent(CustomEvent.EVENT15_CLAIM_REWARD)

	func onEvent15RewardClaimResponse(r: ClaimRewardResponse) -> void:
		var evtManager := Event15Manager.getInstance()
		var evtData := Event15Data.getInstance()
		var popup = evtManager.getPopup()
		evtData.setHasReward(false)
		evtData.setFishyBank(r.accumulate)
		evtData.updateMilestoneState()
		evtManager.showRewardLayer(r.gifts, r.packId)
		EventBus.dispatchCustomEvent(CustomEvent.EVENT15_CLAIM_REWARD)
		if popup:
			popup.updateReddot()

	## a paid break is ready: claimed at once when the popup is open (TODO(GĐ3): after the shop layer)
	func onEvent15RewardInfoResponse(r: RewardInfoResponse) -> void:
		var evtData := Event15Data.getInstance()
		evtData.setHasReward(r.hasReward)
		if r.hasReward:
			evtData.increaseOpenBankData()
			if Event15Manager.getInstance().getPopup():
				sendEvent15ClaimRewardRequest()
			else:
				EventBus.dispatchCustomEvent(CustomEvent.EVENT15_CLAIM_REWARD)

	func onEvent15ResetMilestoneResponse(r: ResetMilestoneResponse) -> void:
		var evtData := Event15Data.getInstance()
		evtData.setFishyBank(r.accumulate)
		if evtData.getMilestones():
			for m in evtData.getMilestones().milestones:
				m.state = Event15Data.MILESTONE_STATE.BLOCK
		evtData.updateMilestoneState()
		var sm = SystemModule.getInstance()
		if sm.has_method("notifyBot"):
			sm.call("notifyBot", Localization.text("txt_event15_reset_notify"))

	## proto event15.ResponseClaimVoucherReward {gifts, voucher}
	func onEvent15UseVoucherResponse(r: Dictionary) -> void:
		var gifts := RewardItemData.createFromProtoObjectArr(r.get("gifts", []))
		var voucher := GiftVoucherManager.Info.createFromProtobuf(r.get("voucher", {}))
		(Engine.get_main_loop() as SceneTree).create_timer(0.5).timeout.connect(func():
			Event15Manager.getInstance().showPopupVoucherReward(voucher, gifts))
		GiftVoucherManager.getInstance().getNetwork().sendInfoRequest()
		BlindBoxManager.getInstance().setPendingOpenBlindBox(true)


# ──────────────────────── Event15NetworkProtocol (binary) ────────────────────────

class SelectPackRequest extends OutPacket:
	var packId := 0
	var giftId := 0

	func getId() -> int:
		return PacketId.EVENT15_SELECT_PACK

	func writeData() -> void:
		putByte(packId)
		putInt(giftId)


class ClaimMilestoneRequest extends OutPacket:
	var id := -1

	func getId() -> int:
		return PacketId.EVENT15_CLAIM_MILESTONE

	func writeData() -> void:
		putInt(id)


class InfoResponse extends InPacket:
	var endTime := 0.0
	var accumulate: Event15Data.Accumulate = null
	var openBankData: Event15Data.OpenBankData = null
	var packs: Event15Data.Rewards = null
	var milestones: Event15Data.Milestones = null
	var itemsValue: Array = []
	var theme := 0
	var channelRateMap := {}
	var minPrice := 0.0
	## the tail field of the refresh-events contract (0 = no hint)
	var nextCycleReadyAt := 0.0

	func readData() -> void:
		endTime = getInt()
		accumulate = Event15Data.Accumulate.new()
		accumulate.current = getInt()
		accumulate.max = getInt()
		openBankData = Event15Data.OpenBankData.new()
		openBankData.current = getInt()
		openBankData.max = getInt()
		packs = Event15Data.Rewards.new()
		var nPack := getByte()
		for i in nPack:
			var pack := Event15Data.Pack.new()
			pack.id = getByte()
			pack.price = getDouble()
			pack.goldMinValue = getInt()
			pack.goldMaxValue = getInt()
			pack.bonus = getInt()
			pack.gifts = readGifts(false)
			packs.rewards.append(pack)
		packs.selectedPackId = getByte()
		packs.selectedGiftId = getInt()
		milestones = Event15Data.Milestones.new()
		var nMilestone := getByte()
		for i in nMilestone:
			var m := Event15Data.MilestoneReward.new()
			m.id = getByte()
			m.state = getByte()
			m.fishyBankAccum = getByte()
			m.gifts = readGifts(true)
			milestones.milestones.append(m)
		milestones.fishyBank = getByte()
		itemsValue = []
		var nItem := getByte()
		for i in nItem:
			var item := Event15Data.ItemValue.new()
			item.id = getInt()
			item.value = getInt()
			itemsValue.append(item)
		theme = getByte()
		channelRateMap = {}
		var nChannel := getByte()
		for i in nChannel:
			var ch := getByte()
			channelRateMap[ch] = getInt() * 0.01
		minPrice = getDouble()
		nextCycleReadyAt = getIntOptional(0)

	func readGifts(hasAmount: bool) -> Array:
		var gifts := []
		var nGift := getByte()
		for i in nGift:
			var g := Event15Data.Gift.new()
			g.id = getInt()
			if hasAmount:
				g.amount = getInt()
			gifts.append(g)
		return gifts


class ClaimMilestoneResponse extends InPacket:
	var resultCode := 0
	var milestones: Array = []

	func readData() -> void:
		milestones = []
		resultCode = getByte()
		if resultCode == 1:
			var n := getByte()
			for i in n:
				milestones.append(getByte())


class ClaimRewardResponse extends InPacket:
	var gifts: Array = []
	var packId := 1
	var accumulate := 0.0

	func readData() -> void:
		gifts = []
		var n := getByte()
		for i in n:
			var g := Event15Data.Gift.new()
			g.id = getInt()
			g.amount = getInt()
			gifts.append(g)
		packId = getInt()
		accumulate = getInt()


class AccumulateResponse extends InPacket:
	var accumulate := 0.0

	func readData() -> void:
		accumulate = getInt()


class RewardInfoResponse extends InPacket:
	var hasReward := false

	func readData() -> void:
		hasReward = getBool()


class ResetMilestoneResponse extends InPacket:
	var accumulate := 0.0

	func readData() -> void:
		accumulate = getInt()
