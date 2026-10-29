## ShopModule — ported from src/game/shop/ShopModule.js (+ cmd/ShopSendPacket.js, cmd/ShopReceivePacket.js and the ZLP /
## VietQR requests of LobbySendPacket.js as inner classes; field order = wire format). VN market.
## The real-money shop: shop info per shop type (gold / gems / VIP / piggy bank / prophecy...), the shop screen
## (GuiShopBase), paying (PaymentQuickPayAPI: ZLP, ATM / VISA links, Zing card, SMS, mobile money, VietQR),
## and the purchase result (SHOP_BUY_INFO: new gold / gems, gifts, the hooks of the other features).
## Shop info goes first to the features that own a shop type (Prophecy / EndlessBoss payment data / NocIndex /
## CardCollection .checkShopResponse(cmd), when ported), else to the shop data.
## Google / Apple IAP: IapPayment (the IAP config / validate packets are here).
## TODO(GĐ4): the SEA SMS / OTP flows, the credit-card flows of other markets, the ZLP deep link (native), appsflyer.
class_name ShopModule
extends RootNetworkHandler

const SHOP_TYPE := ShopConstant.SHOP_TYPE
const CHANNEL := ShopConstant.CHANNEL

## CUSTOM_EVENT.ON_PAY_SUCCESS / ON_PAY_SUCCESS_TRACKING / POPUP_PAY_SUCCESS_CLOSE / EARN_TOKEN_EVENT_LAYER
const EVENT_PAY_SUCCESS := &"ON_PAY_SUCCESS"
const EVENT_PAY_SUCCESS_TRACKING := &"ON_PAY_SUCCESS_TRACKING"
const EVENT_POPUP_PAY_SUCCESS_CLOSE := &"POPUP_PAY_SUCCESS_CLOSE"
const EVENT_EARN_TOKEN_EVENT_LAYER := &"EARN_TOKEN_EVENT_LAYER"

static var _instance: ShopModule = null

var view: GuiShopBase = null
var data: ShopModuleData = null
var shopDataGold: ShopModuleData = null
var shopDataDiamond: ShopModuleData = null
var shopVip: ShopModuleData = null
var canSendShopInfo := true
var _callbackShopInfo := Callable()
var _callbackShopAtmInfo := Callable()
var _callbackShopSmsInfo := Callable()
var pannelZing: Node = null
var _isPromoZLP := false
var _isHaveZLP := false
var _listZLPPromoFirstPay: Array = []  # {price, discount}
var _listZLPPromoRePay: Array = []
var _zlpOfferExpiredTime := 0.0
var lastShopInfo: ShopInfoResponse = null  # the last SHOP_INFO received (debug / tests)


static func getInstance() -> ShopModule:
	if _instance == null:
		_instance = ShopModule.new()
	return _instance


func _init() -> void:
	data = ShopModuleData.getInstance()
	_initCacheShopData()


func reset() -> void:
	canSendShopInfo = true
	_initCacheShopData()
	IapPayment.resetValidate()


func onDisconnect() -> void:
	reset()


func _initCacheShopData() -> void:
	shopDataGold = ShopModuleData.new()
	shopDataGold.setShopType(SHOP_TYPE.SHOP_GOLD)
	shopDataDiamond = ShopModuleData.new()
	shopDataDiamond.setShopType(SHOP_TYPE.SHOP_DIAMOND)
	shopVip = ShopModuleData.new()
	shopVip.setShopType(SHOP_TYPE.SHOP_VIP)


func onGameMessage(id: int, bytes: PackedByteArray) -> bool:
	match id:
		PacketId.SHOP_INFO:
			cmdReceiveShopInfo(ShopInfoResponse.new(bytes))
		PacketId.SHOP_BUY_INFO:
			cmdReceiveShopBuyInfo(ShopBuyInfoResponse.new(bytes))
		PacketId.SHOP_SMS_INFO:
			cmdReceiveShopSmsInfo(ShopSmsInfoResponse.new(bytes))
		PacketId.SHOP_ATM_INFO:
			cmdReceiveShopAtmInfo(ShopAtmInfoResponse.new(bytes))
		PacketId.SHOP_MOBILE_MONEY_INFO:
			cmdReceiveShopMobileMoneyInfo(ShopMobileMoneyInfoResponse.new(bytes))
		PacketId.SHOP_ZALO_PAY:
			cmdReceiveShopZLP(ShopZLPResponse.new(bytes))
		PacketId.SHOP_ATM_BANK_CODE:
			cmdReceiveShopAtmBankCode(ShopAtmBankCodeResponse.new(bytes))
		PacketId.SHOP_GOOGLE_IAP_PACKAGES:
			cmdReceiveGoogleIapPackages(GoogleIapPackagesResponse.new(bytes))
		PacketId.SHOP_ZING_CARD:
			onZingCardResponse(ZingCardResponse.new(bytes))
		PacketId.SHOP_CARRIER_INFO:
			onCarrierInfoResponse(CarrierInfoResponse.new(bytes))
		PacketId.GET_TRANS_REQUEST:
			onGetTransResponse(GetTransResponse.new(bytes))
		PacketId.ZLP_PROMOTION:
			onZLPPromotionResponse(ZLPPromoResponse.new(bytes))
		PacketId.SHOP_IAP_VALIDATE:
			IapPayment.getInstance().onValidateResponse(IapValidateResponse.new(bytes).result)
		PacketId.PAYMENT_IAP_INFO:
			IapPayment.getInstance().onIapInfo(IapInfoResponse.new(bytes).json)
		PacketId.PAYMENT_SMS_SEA, PacketId.PAYMENT_SMS_VERIFY_OTP, \
				PacketId.PAYMENT_FLOW_RESPONSE, PacketId.CARD_CHARGE_REQUEST:
			pass  # TODO(GĐ4): SEA SMS / credit-card flows (not the VN client)
		_:
			return false
	return true


# ──────────────────────── Requests ────────────────────────

## cmdSendShopInfo(shopType, callback): the shop's channels and packs (callback when they arrive)
func cmdSendShopInfo(shopType: int, callback := Callable()) -> void:
	if not canSendShopInfo:
		return
	var r := ShopInfoRequest.new()
	r.shopType = shopType
	sendPacket(r)
	_callbackShopInfo = callback


func sendPaymentSMSInfoRequest(shopType: int, amount: float, carrierId: int, callback := Callable()) -> bool:
	var carrier := data.getCarrier(carrierId)
	if carrier == null or not carrier.isAvailable():
		showPopupCarrierNotAvailable()
		return false
	var r := PaymentSMSInfoRequest.new()
	r.shopType = shopType
	r.amount = int(amount)
	r.carrierId = carrierId
	sendPacket(r)
	_callbackShopSmsInfo = callback
	SystemManager.showProcessing("")
	return true


func cmdSendShopZingCard(shopType: int, serial: String, code: String, channel: int, carrier: int) -> void:
	SystemManager.showProcessing("")
	var r := ShopZingCardRequest.new()
	r.shopType = shopType
	r.serial = serial
	r.code = code
	r.channel = channel
	r.carrier = carrier
	sendPacket(r)


## the ATM ("ACB") / VISA ("CC") pay link (SHOP_ATM_INFO)
func cmdSendShopAtmInfo(shopType: int, amount: float, bankCode: String, channel: int, carrier: int, callback := Callable()) -> void:
	SystemManager.showProcessing("")
	var r := ShopAtmInfoRequest.new()
	r.shopType = shopType
	r.amount = int(amount)
	r.bankCode = bankCode
	r.channel = channel
	r.carrier = carrier
	sendPacket(r)
	_callbackShopAtmInfo = callback


func cmdSendShopMobileMoneyInfo(shopType: int, amount: float, channel: int, carrier: int) -> void:
	SystemManager.showProcessing("")
	var r := ShopMobileMoneyInfoRequest.new()
	r.shopType = shopType
	r.amount = int(amount)
	r.channel = channel
	r.carrier = carrier
	sendPacket(r)


func cmdSendShopZaloPay(shopType: int, amount: float) -> void:
	var r := ShopZaloPayRequest.new()
	r.shopType = shopType
	r.amount = int(amount)
	sendPacket(r)


## the ZLP pay request (ZLP_BANNER_BUY; isByBanner from the ZLP event banner)
func cmdSendShopZLPNew(shopType: int, amount: float, isByBanner: bool = false) -> void:
	var r := ZLPBannerBuyRequest.new()
	r.shopType = shopType
	r.amount = int(amount)
	r.isByBanner = isByBanner
	sendPacket(r)
	SystemManager.showProcessing("")


func cmdSendVietQRBuyInfo(shopType: int, amount: float) -> void:
	var r := VietQRBuyInfoRequest.new()
	r.shopType = shopType
	r.amount = int(amount)
	sendPacket(r)


func sendGetTransRequest(flow: int, channel: int, shopType: int, price: float, paymentType: int) -> void:
	var r := GetTransRequest.new()
	r.flow = flow
	r.channel = channel
	r.shopType = shopType
	r.price = price
	r.paymentType = paymentType
	sendPacket(r)


## LobbyModule.sendZLPViewBanner(type): the ZLP banner was seen (0 first pay, 1 repay)
func sendZLPViewBanner(type: int) -> void:
	var r := ZLPBannerViewRequest.new()
	r.type = type
	sendPacket(r)


## sendZLPPromoRequest (GAME_FUNCTION.USE_EVENT_ZLP; the server keys keep the USE_EVENT_ZALOPAY* names)
func sendZLPPromoRequest() -> void:
	if SystemModule.isOn("USE_EVENT_ZALOPAY"):
		sendPacketId(PacketId.ZLP_PROMOTION)


# ──────────────────────── Shop screen ────────────────────────

## openShop(type, channel, price): ask the shop info, then the shop screen
func openShop(type: int = SHOP_TYPE.SHOP_GOLD, channel: int = 0, price: float = 0) -> void:
	SystemManager.showProcessing("")
	cmdSendShopInfo(type, func():
		SystemManager.hideProcessing()
		showShop(channel, price, type))


## showShop(channel, price, shopType): the shop screen on the channel (or the default / one with a pack of price)
func showShop(channel: int = 0, price: float = 0, shopType: int = 0) -> GuiShopBase:
	if data == null:
		return null
	if channel <= 0:
		channel = data.getDefaultChannel()
	if channel <= 0 and price > 0:
		channel = data.getChannelForPrice(price)
	if view and is_instance_valid(view):
		view.hideGui()
	view = GuiShopBase.create(shopType if shopType != 0 else data.getShopType(), data.getListChannelsData())
	loadUserData()
	view.setMinPrice(price)
	view.showGui()
	view.activeChannel(channel)
	view.scrollToPrice(price)
	return view


func getShopLayer() -> GuiShopBase:
	return view if view and is_instance_valid(view) else null


func closeShop() -> void:
	if view and is_instance_valid(view):
		view.hideGui()
	view = null
	canSendShopInfo = true


func activeChannel(channel: int) -> void:
	if getShopLayer():
		view.activeChannel(channel)


func setPannelZing(layer: Node) -> void: pannelZing = layer
func getPannelZing() -> Node: return pannelZing if pannelZing and is_instance_valid(pannelZing) else null


func setUserGold(value: float) -> void:
	if data:
		data.setUserGold(value)
	if getShopLayer():
		view.setUserGold(value)


func setUserDiamond(value: float) -> void:
	if data:
		data.setUserDiamond(value)
	if getShopLayer():
		view.setUserDiamond(value)


func loadUserData() -> void:
	var me := LobbyModule.getInstance().getMyUserInfo()
	setUserGold(float(me.get("gold", 0)))
	setUserDiamond(float(me.get("ticket", 0)))


func showGuiAtm(price: float, channel: int) -> void:
	cmdSendShopAtmInfo(data.getShopType(), price, "ACB", channel, ShopConstant.CARRIER.NONE)


func showGuiCC(price: float, channel: int) -> void:
	cmdSendShopAtmInfo(data.getShopType(), price, "CC", channel, ShopConstant.CARRIER.NONE)


func getShopType() -> int: return data.getShopType() if data else -111
func getSmsNumber() -> int: return data.getSmsNumber() if data else -111
func getSmsMessage() -> String: return data.getSmsMessage() if data else ""


func resetBonus() -> void:
	if data:
		data.resetBonus()
	if getShopLayer():
		view.resetBonus()


func resetFlags() -> void:
	canSendShopInfo = true


func showPopupBuyFailed(returnCode = null) -> void:
	var msg := Localization.text("txt_buy_failed")
	if returnCode != null:
		msg += " (" + str(returnCode) + ")"
	PopupManager.inform(msg, "emo_6.png")


func showPopupCarrierNotAvailable() -> void:
	PopupManager.inform(Localization.text("noti_carrier_not_available"), "emo_16.png")


# ──────────────────────── Responses ────────────────────────

func cmdReceiveShopInfo(cmd: ShopInfoResponse) -> void:
	lastShopInfo = cmd
	var handled := false
	for o in _shopResponseOwners():
		if o and o.has_method(&"checkShopResponse") and o.call(&"checkShopResponse", cmd):
			handled = true
			break
	if not handled:
		onShopInfoResponse(cmd)
	if _callbackShopInfo.is_valid():
		var cb := _callbackShopInfo
		_callbackShopInfo = Callable()
		cb.call()


## the features owning a shop type, in the JS order (each when ported)
func _shopResponseOwners() -> Array:
	var owners := []
	for cls in ["ProphecyManager", "EndlessBossManager", "NocIndexManager", "CardCollectionManager"]:
		var c = NotifyUtil.globalClass(cls)
		if c == null:
			continue
		var inst = c.call(&"getInstance")
		if cls == "EndlessBossManager" and inst and inst.has_method(&"getPaymentData"):
			inst = inst.call(&"getPaymentData")
		owners.append(inst)
	return owners


func onShopInfoResponse(cmd: ShopInfoResponse) -> void:
	data.parseResponse(cmd)
	loadUserData()
	var cache := _getCacheShopData(cmd.paymentType)
	if cache:
		cache.setListChannelsData(data.getListChannelsData())
		cache.setDefaultChannel(data.getDefaultChannel())
		cache.setTokenRateMap(cmd.tokenRateMap)
		if cache != shopVip:
			_callIf("OfferFistPayData", &"refreshChannels", [])


## refreshShopInfoForOffer1st: ask the gold / gem shop info again (as at login) so the Offer 1st uses the gifts the
## server just recomputed: after a membership rank change (gifts + min price follow the tier) and after a payment (a
## payment under the min price keeps the offer, so the client can't drop the channel itself).
func refreshShopInfoForOffer1st() -> void:
	cmdSendShopInfo(SHOP_TYPE.SHOP_GOLD)
	cmdSendShopInfo(SHOP_TYPE.SHOP_DIAMOND)


func _getCacheShopData(shopType: int) -> ShopModuleData:
	match shopType:
		SHOP_TYPE.SHOP_GOLD: return shopDataGold
		SHOP_TYPE.SHOP_DIAMOND: return shopDataDiamond
		SHOP_TYPE.SHOP_VIP: return shopVip
	return null


func getCacheShopData(shopType: int) -> ShopModuleData:
	return _getCacheShopData(shopType)


## the purchase went through: my gold / gems, the features' hooks, the "thank you" + gifts, the shop closes
func cmdReceiveShopBuyInfo(cmd: ShopBuyInfoResponse) -> void:
	PopupManager.hidePopup("PopupProcessingRequest")
	PopupManager.hidePopup("inform_user_to_reply_sms")
	SystemManager.hideProcessing()
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["gold"] = cmd.gold
	me["ticket"] = cmd.ticket
	setUserGold(cmd.gold)
	setUserDiamond(cmd.ticket)
	# PoolFunction.LOBBY_UPDATE_USER_INFO_NEW_GOLD_AND_TICKET: the lobby shows them
	var screen := ScreenMgr.getCurrScreen()
	if screen and screen.has_method(&"refreshProfile"):
		screen.call(&"refreshProfile")
	_callIf("OfferFistPayData", &"onPaySuccess", [cmd.channel])
	_callIf("OfferManager", &"onShopBuySuccess", [])
	if cmd.isOffer:
		_callIf("OfferManager", &"sendOfferPaySuccessTracking", [cmd.channel, cmd.gross])
	_callIf("OfferManager", &"sendOfferFirstPayPaySuccessTracking", [cmd.channel, cmd.gross])
	_callIf("EventManager", &"earnToken", [cmd.gifts])
	if cmd.shopType == SHOP_TYPE.SHOP_FISHY_BANK:
		var e15 := Event15Data.getInstance()
		if e15.has_method(&"sendPendingPaySuccessTracking"):
			e15.call(&"sendPendingPaySuccessTracking", cmd.gross)
	EventBus.dispatchCustomEvent(EVENT_PAY_SUCCESS, cmd.channel)
	EventBus.dispatchCustomEvent(EVENT_PAY_SUCCESS_TRACKING, {"channel": cmd.channel, "price": cmd.gross})
	_callIf("MemberShipNetworkHandler", &"sendMemberShipInfoRequest", [])
	# tuning-auto-popup: the VIP eligibility (7-day ARPT, or a VIP just bought) may change without a membership rank
	# change -> refresh here too
	LobbyModule.getInstance().sendGetPopupInfo()
	_callIf("MapSagaNetworkHandler", &"sendMapSagaInfoRequest", [])
	_callIf("EventManager", &"refreshEvent", [EventConstant.EVENT_ID.EVENT_ALL])
	_updateDataByShopType(cmd.shopType, cmd)
	if ShopConstant.checkShowPopupPaySuccess(cmd.shopType):
		showPopupBuySuccess(cmd.isOffer and _hasMailboxRewards(cmd.gifts))
		var display: Array = cmd.gifts.filter(func(g): return g.getID() != ItemConstants.ITEM_ID.NOC_INDEX_MILESTONE)
		if not display.is_empty():
			showRewardsLayer(display.map(func(g): return RewardItemData.createWithData(g.getID(), g.getAmount())))
	elif cmd.shopType == SHOP_TYPE.SHOP_FISHY_BANK:
		pass  # TODO(GĐ4): Event15Manager.setBrokePiggyCallback (the piggy bank's own result)
	elif cmd.shopType == SHOP_TYPE.SHOP_CARD_COLLECTION:
		_callIf("CardCollectionManager", &"onShopBuyPaymentGifts", [cmd.gifts.filter(func(g):
			return g.getID() != ItemConstants.ITEM_ID.GOLD and g.getID() != ItemConstants.ITEM_ID.GEM)])
	closeShop()
	refreshShopInfoForOffer1st()


## the purchase's mailbox items (ItemUtils.hasMailboxRewards, when ported)
func _hasMailboxRewards(gifts: Array) -> bool:
	var utils: Script = ItemUtils
	if utils.get_script_method_list().any(func(m): return m["name"] == "hasMailboxRewards"):
		return utils.call(&"hasMailboxRewards", gifts)
	return false  # TODO(GĐ4): ItemUtils.hasMailboxRewards


func _updateDataByShopType(shopType: int, cmd: ShopBuyInfoResponse) -> void:
	if shopType == SHOP_TYPE.SHOP_PROPHECY:
		_callIf("ProphecyManager", &"onPaySuccess", [cmd.gross])
	elif shopType == SHOP_TYPE.SHOP_OFFER:
		# the world boss and the prophecy offers share shop type 14: the one waiting for the payment takes it
		if not _callIfBool("EndlessBossManager", &"onOfferPaymentSuccess", [cmd.gross]):
			_callIf("ProphecyManager", &"onOfferPaymentSuccess", [cmd.gross])


## _callIf returning the method's bool (false when the class / method isn't ported)
func _callIfBool(cls: String, method: StringName, args: Array) -> bool:
	var c = NotifyUtil.globalClass(cls)
	if c == null:
		return false
	var inst = c.call(&"getInstance")
	if inst and inst.has_method(method):
		return bool(inst.callv(method, args))
	return false


## <Class>.getInstance().<method>(args) when that class is ported and has it
func _callIf(cls: String, method: StringName, args: Array) -> void:
	var c = NotifyUtil.globalClass(cls)
	if c == null:
		return
	var inst = c.call(&"getInstance")
	if inst and inst.has_method(method):
		inst.callv(method, args)


## PopupManager.showPopupBuySuccess(hasMailbox): "payment successful" (the offer one sends to the mailbox)
func showPopupBuySuccess(hasMailbox: bool) -> void:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("popup_buy_success"):
		return
	var popup := PopupManager.inform(Localization.text("TXT_PAYMENT_SUCCESSFUL_OFFER" if hasMailbox else "TXT_PAYMENT_SUCCESSFUL"), "emo_2.png")
	if popup == null:
		return
	popup.name = "popup_buy_success"
	if hasMailbox:
		popup.setOkFunc(func():
			if ScreenMgr.getCurScreenId() == ScreenMgr.SCREEN_ID.LOBBY:
				MailModule.showPopup())
	popup.setHideCallback(func(): EventBus.dispatchCustomEvent(EVENT_POPUP_PAY_SUCCESS_CLOSE))


## showRewardsLayer(RewardItemData[]): the gifts of the purchase
func showRewardsLayer(items: Array) -> InboxRewardLayer:
	var popup := InboxRewardLayer.showLayer(items)
	if popup:
		popup.setCallback(func(): EventBus.dispatchCustomEvent(EVENT_EARN_TOKEN_EVENT_LAYER))
	return popup


## SMS: the number + message to text (desktop: shown to copy; mobile: the SMS app)
func cmdReceiveShopSmsInfo(cmd: ShopSmsInfoResponse) -> void:
	SystemManager.hideProcessing()
	data.setSmsNumber(cmd.phoneNumber)
	data.setSmsMessage(cmd.message)
	PopupManager.hidePopup("popup_choose_sim")
	var os := OS.get_name()
	if os == "Android" or os == "iOS":
		OS.shell_open("sms:%d?body=%s" % [cmd.phoneNumber, cmd.message.uri_encode()])
	else:
		var str_ := Localization.text("TXT_IPAD_SMS").replace("@message", "\n" + cmd.message + "\n").replace("@num", str(cmd.phoneNumber))
		var popup := PopupManager.inform(str_, "emo_2.png", func(): DisplayServer.clipboard_set(cmd.message))
		if popup:
			popup.setButtonText(Localization.text("TXT_COPY_MESS"))
	if _callbackShopSmsInfo.is_valid():
		var cb := _callbackShopSmsInfo
		_callbackShopSmsInfo = Callable()
		cb.call()


## ATM / VISA / VietQR: the pay page opens in the browser
func cmdReceiveShopAtmInfo(cmd: ShopAtmInfoResponse) -> void:
	SystemManager.hideProcessing()
	data.setRedirectUrl(cmd.redirectURL)
	openURL(cmd.redirectURL)
	if _callbackShopAtmInfo.is_valid():
		var cb := _callbackShopAtmInfo
		_callbackShopAtmInfo = Callable()
		cb.call()


func cmdReceiveShopMobileMoneyInfo(cmd: ShopMobileMoneyInfoResponse) -> void:
	SystemManager.hideProcessing()
	data.setRedirectUrl(cmd.redirectURL)
	openURL(cmd.redirectURL)


func cmdReceiveShopAtmBankCode(cmd: ShopAtmBankCodeResponse) -> void:
	data.clearListBanksData()
	for b in cmd.listBanksInfo:
		data.addBankData(b)


## ZLP: binding (open the ZLP link, or a reason it can't pay) / result
func cmdReceiveShopZLP(cmd: ShopZLPResponse) -> void:
	_isHaveZLP = true
	var B := ShopConstant.ZLP_BINDING
	var R := ShopConstant.ZLP_RESULT
	var openLinkCb := func(): openLink(cmd.link, cmd.deepLink)
	match cmd.type:
		ShopConstant.ZLP_TYPE.BINDING:
			SystemManager.hideProcessing()
			match cmd.resultCode:
				B.DIRECT:
					if cmd.deepLink == "" and cmd.link == "":
						PopupManager.inform("Liêt kết ví ZaloPay thành công", "emo_2.png")
					else:
						openLink(cmd.link, cmd.deepLink)
				B.PROCESSING:
					SystemManager.showProcessing("")
				B.NOT_ACTIVE:
					PopupManager.inform(Localization.text("txt_zlp_not_active"), "emo_10.png")
				B.NOT_AUTHENTIC:
					var p := PopupManager.showPopupConfirm("PopupZLPNotAuthentic",
						"Vui lòng định danh tài khoản Zal" + "oPay và liên kết ngân hàng để tiếp tục thanh toán", "emo_9.png",
						openLinkCb, openLinkCb)
					if p:
						p.setStringYes("OK")
						p.setStringNo("Xác thực")
				B.NOT_ENOUGH_MONEY:
					var p := PopupManager.showPopupConfirm("PopupZLPNotEnoughMoney",
						"Tài khoản Zal" + "oPay không đủ tiền\nVui lòng nạp thêm để thanh toán", "emo_9.png", openLinkCb, openLinkCb)
					if p:
						p.setStringYes("OK")
						p.setStringNo("Nạp thêm")
				R.CHIP_CCCD:
					_popupZLPChipCCCD(openLinkCb)
		ShopConstant.ZLP_TYPE.RESULT:
			SystemManager.hideProcessing()
			match cmd.resultCode:
				R.SUCCESS:
					pass
				R.PROCESSING:
					SystemManager.showProcessing("")
				R.OUT_OF_MONEY:
					PopupManager.showPopupInform("txt_zal" + "opay_not_enough_money", "emo_9.png", true)
				R.CHIP_CCCD:
					_popupZLPChipCCCD(openLinkCb)
				_:
					failed("TXT_SOMETHING_WENT_WRONG", cmd.resultCode)


func _popupZLPChipCCCD(cb: Callable) -> void:
	var p := PopupManager.showPopupInform("Tài khoản Zalopay của bạn chưa xác thực", "emo_9.png", false, "PopupZLPChipCCCD", cb)
	if p:
		p.setButtonText("Xác thực")


## PopupManager.failed(key, errorCode)
func failed(key: String, errorCode) -> void:
	PopupManager.inform(StrUtils.formatStr(Localization.text(key), [errorCode]), "emo_6.png")


## openLink(link, deepLink): the app link on mobile (deep link first), the web link on desktop
func openLink(link: String, deepLink: String) -> void:
	var os := OS.get_name()
	if (os == "Android" or os == "iOS") and deepLink != "":
		if OS.shell_open(deepLink) == OK:
			return
	openURL(link)


func openURL(url: String) -> void:
	if url != "":
		OS.shell_open(url)


func cmdReceiveGoogleIapPackages(cmd: GoogleIapPackagesResponse) -> void:
	data.clearListGoogleIapPackages()
	for p in cmd.listGoogleIapPackages:
		data.addGoogleIapPackage(p)
	if IapPayment.nativeChannel() >= 0:
		IapPayment.getInstance().onIapPackages()


## PAYMENT_IAP_INFO [packageName]: the app's IAP config (store product ids), answered with its JSON
func cmdSendIapInfo(packageName: String) -> void:
	var r := IapInfoRequest.new()
	r.packageName = packageName
	sendPacket(r)


## cmdSendShopIapValidateRequest: a store purchase for the server to check and pay
func cmdSendShopIapValidateRequest(receiptData: String, sign: String, packageName: String, shopType: int) -> void:
	var r := IapValidateRequest.new()
	r.receiptData = receiptData
	r.sign = sign
	r.packageName = packageName
	r.shopType = shopType
	sendPacket(r)


func onZingCardResponse(r: ZingCardResponse) -> void:
	SystemManager.hideProcessing()
	PopupManager.hidePopup("popup_zing_card")
	if r.message != "":
		PopupManager.inform(r.message, "emo_2.png" if r.resultCode == 1 else "emo_6.png")


func onCarrierInfoResponse(r: CarrierInfoResponse) -> void:
	for c in r.listCarrierInfo:
		if c:
			data.removeCarrier(c.getId())
			data.addCarrier(c)


func onGetTransResponse(cmd: GetTransResponse) -> void:
	if cmd.returnCode == 0 and cmd.url != "":
		openURL(cmd.url)
	else:
		failed("txt_failed_please_check_again", cmd.returnCode)


## the ZLP first-pay / repay discounts (packs show them), and when the offer ends
func onZLPPromotionResponse(cmd: ZLPPromoResponse) -> void:
	_isPromoZLP = true
	_listZLPPromoFirstPay = cmd.listFirstPay
	_listZLPPromoRePay = cmd.listRePay
	_zlpOfferExpiredTime = cmd.expiredSeconds
	if getShopLayer():
		view.refreshZLPPromotion()
	var lobby := ScreenMgr.getCurrScreen()
	if lobby and lobby.has_method(&"refreshOfferZLP"):
		lobby.call(&"refreshOfferZLP")


## seconds (unix) when the ZLP offer ends
func getZlpOfferExpiredTime() -> float:
	return _zlpOfferExpiredTime


func getZLPPromoFirstPay() -> Array: return _listZLPPromoFirstPay
func getZLPPromoRePay() -> Array: return _listZLPPromoRePay


## showEventZLPBanner(closeCallback, type): the ZLP sale banner (counts today's shows for the lobby popup)
func showEventZLPBanner(closeCallback: Callable, type: int) -> EventZLPBanner:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var today := getCurrentNumOfDays()
	if int(UserData.getNumberFromKey("ZLP_Popup", 0)) == today:
		UserData.setNumberFromKey("ZLP_Popup_Count", UserData.getNumberFromKey("ZLP_Popup_Count", 0) + 1)
	else:
		UserData.setNumberFromKey("ZLP_Popup", today)
		UserData.setNumberFromKey("ZLP_Popup_Count", 1)
	var banner := parent.get_node_or_null(EventZLPBanner.NAME[type]) as EventZLPBanner
	if banner == null:
		banner = EventZLPBanner.create(type)
		if banner == null:
			return null
		parent.add_child(banner)
	banner.setHideCallback(closeCallback)
	banner.show_popup()
	return banner


## Utility.getCurrentNumOfDays: local days since 1970
static func getCurrentNumOfDays() -> int:
	var bias := float(Time.get_time_zone_from_system().get("bias", 0)) * 60.0
	return int(floor((TimeUtil.now() + bias) / 86400.0))


## the cheapest pack of the shop type's default channel costing at least price
func getMinPackForPrice(shopType: int, price: float = 0) -> PaymentPackageInfo:
	var d := _getCacheShopData(shopType)
	return d.getMinPackForPrice(price) if d else null


## sendCacheIAPShopType(productKey "1A" / "2A"..., shopType): the server caches the IAP pack's shop type
func sendCacheIAPShopType(productKey: String, shopType: int) -> void:
	sendProtobuf(ProtoCmd.IAP_SHOP_TYPE, Proto.encode("payment.RequestIAPShopTypeCache", {"iapPackage": productKey, "shopType": shopType}))


## showPopupConfirmBuy(parent, pack, channel): ZLP asks first (above the min price), the others pay right away
func showPopupConfirmBuy(parent: Node, pack: PaymentPackageInfo, channel: int) -> void:
	var cb := func(): PaymentQuickPayAPI.onPay(parent, pack, channel)
	if channel != CHANNEL.ZLP:
		cb.call()
		return
	var message := Localization.text("txt_zlp_confirm_payment").replace("@price@", pack.getPriceText()) \
		.replace(" @currency@", "").replace("@shopType@", "")
	var shopType := pack.shopType if pack.shopType != 0 else getShopType()
	showPopupConfirmZLP(message, ShopConstant.getPackIconByType(shopType, 5), cb, pack.getPrice())


## PopupManager.showPopupConfirmZLP: only when USE_ZLP_CONFIRM and price >= MIN_PRICE_ZLP_CONFIRM
func showPopupConfirmZLP(message: String, icon: String, yesCallback: Callable, price: float = 0) -> void:
	var minPrice := float(LobbyModule.getInstance().getData().get("MIN_PRICE_ZLP_CONFIRM", 1))
	if not SystemModule.isOn("USE_ZLP_CONFIRM") or price < minPrice:
		if yesCallback.is_valid():
			yesCallback.call()
		return
	var popup := PopupManager.showPopupConfirm("popup_confirm_zalo_pay", message, icon, yesCallback)
	if popup:
		popup.setStringYes("OK")


# ──────────────────────── Packets ────────────────────────

class IapInfoRequest extends OutPacket:
	var packageName := ""
	func getId() -> int: return PacketId.PAYMENT_IAP_INFO
	func writeData() -> void: putString(packageName)


class IapValidateRequest extends OutPacket:
	var receiptData := ""  # google: the purchase JSON; apple: the base64 app receipt
	var sign := ""  # google: the purchase signature; apple: ""
	var packageName := ""
	var shopType := 0
	func getId() -> int: return PacketId.SHOP_IAP_VALIDATE
	func writeData() -> void:
		putString(receiptData)
		putString(sign)
		putString(packageName)
		putInt(shopType)


class ShopInfoRequest extends OutPacket:
	var shopType := 0
	func getId() -> int: return PacketId.SHOP_INFO
	func writeData() -> void: putByte(shopType)


class PaymentSMSInfoRequest extends OutPacket:
	var shopType := 0
	var amount := 0
	var carrierId := 0
	func getId() -> int: return PacketId.SHOP_SMS_INFO
	func writeData() -> void:
		putByte(shopType)
		putInt(amount)
		putShort(carrierId)


class ShopZingCardRequest extends OutPacket:
	var shopType := 0
	var serial := ""
	var code := ""
	var channel := 0
	var carrier := 0
	func getId() -> int: return PacketId.SHOP_ZING_CARD
	func writeData() -> void:
		putByte(shopType)
		putString(serial)
		putString(code)
		putByte(channel)
		putShort(carrier)


class ShopAtmInfoRequest extends OutPacket:
	var shopType := 0
	var amount := 0
	var bankCode := ""
	var channel := 0
	var carrier := 0
	func getId() -> int: return PacketId.SHOP_ATM_INFO
	func writeData() -> void:
		putByte(shopType)
		putInt(amount)
		putString(bankCode)
		putByte(channel)
		putShort(carrier)


class ShopMobileMoneyInfoRequest extends OutPacket:
	var shopType := 0
	var amount := 0
	var channel := 0
	var carrier := 0
	func getId() -> int: return PacketId.SHOP_MOBILE_MONEY_INFO
	func writeData() -> void:
		putByte(shopType)
		putInt(amount)
		putByte(channel)
		putInt(carrier)


class ShopZaloPayRequest extends OutPacket:
	var shopType := 0
	var amount := 0
	func getId() -> int: return PacketId.SHOP_ZALO_PAY
	func writeData() -> void:
		putByte(shopType)
		putInt(amount)


## CmdZLPBannerBuy (LobbySendPacket.js)
class ZLPBannerBuyRequest extends OutPacket:
	var shopType := -1
	var amount := 0
	var isByBanner := false
	func getId() -> int: return PacketId.ZLP_BANNER_BUY
	func writeData() -> void:
		putByte(shopType)
		putInt(amount)
		putBool(isByBanner)


## CmdZLPBannerView (LobbySendPacket.js)
class ZLPBannerViewRequest extends OutPacket:
	var type := -1
	func getId() -> int: return PacketId.ZLP_BANNER_VIEW
	func writeData() -> void: putByte(type)


## CmdVietQRBuyInfo (LobbySendPacket.js)
class VietQRBuyInfoRequest extends OutPacket:
	var shopType := -1
	var amount := 0
	func getId() -> int: return PacketId.VIETQR_BUY_INFO
	func writeData() -> void:
		putByte(shopType)
		putInt(amount)


class GetTransRequest extends OutPacket:
	var flow := 0
	var channel := 0
	var shopType := 0
	var price := 0.0
	var paymentType := 0
	func getId() -> int: return PacketId.GET_TRANS_REQUEST
	func writeData() -> void:
		putShort(flow)
		putShort(channel)
		putByte(shopType)
		putDouble(price)
		putInt(paymentType)


## CmdReceiveShopInfo: per channel its bonus and packs (local pay: id, price, carrier mask, amount, gifts;
## IAP: product id, price, amount, gifts), then location, partner, the event-token rate per channel
class ShopInfoResponse extends InPacket:
	var paymentType := 0
	var defaultChannel := 0
	var listPaymentChannelsInfo: Array = []
	var location := 0
	var partner := 0
	var tokenRateMap: Dictionary = {}

	func readData() -> void:
		paymentType = getByte()
		defaultChannel = getByte()
		var nChannels := getByte()
		for i in nChannels:
			var channel := getByte()
			var isLocal := ShopConstant.isLocalPayment(channel)
			var info := PaymentChannelInfo.new()
			info.channel = channel
			info.bonus = getInt()
			info.setShopType(paymentType)
			var nPacks := getByte()
			for j in nPacks:
				var pack := PaymentPackageInfo.new()
				pack.shopType = paymentType
				pack.channel = channel
				if isLocal:
					pack.idLocalPayment = getInt()
					pack.price = roundf(getDouble() * 100) / 100.0
					pack.mask = getInt()
					pack.amount = getInt()
				else:
					pack.idIAP = getString()
					pack.price = getDouble()
					pack.amount = getInt()
				var nGifts := getByte()
				for k in nGifts:
					var g := ShopModuleData.Gift.new()
					g.itemId = getInt()
					g.type = getShort()
					g.amount = getInt()
					pack.addGift(g)
				info.initChannelGifts()
				info.addPack(pack)
			info.sortPackByPrice()
			listPaymentChannelsInfo.append(info)
		location = getByte()
		partner = getByte()
		location = getInt()
		tokenRateMap = {}
		var n := getByte()
		for i in n:
			var ch := getByte()
			tokenRateMap[ch] = getInt() * 0.01


## CmdReceiveShopBuyInfo
class ShopBuyInfoResponse extends InPacket:
	var channel := 0
	var gross := 0
	var gold := 0.0
	var amount := 0
	var transactionID := ""
	var ticket := 0
	var isOffer := false
	var gifts: Array = []  # EventGiftData
	var shopType := -1111

	func readData() -> void:
		channel = getShort()
		gross = getInt()
		gold = getDouble()
		amount = getInt()
		transactionID = getString()
		ticket = getInt()
		isOffer = getBool()
		gifts = []
		var n := getByte()
		for i in n:
			var id := getInt()
			gifts.append(EventGiftData.createWithData(id, getInt()))
		shopType = getInt()


class ShopSmsInfoResponse extends InPacket:
	var returnCode := 0
	var message := ""
	var phoneNumber := 0
	var price := 0

	func readData() -> void:
		returnCode = getByte()
		message = getString()
		phoneNumber = getInt()
		price = getInt()


class ShopAtmInfoResponse extends InPacket:
	var returnCode := 0
	var redirectURL := ""
	var price := 0
	var bankCode := ""
	var channel := 0
	var carrier := 0
	var isWebview := false

	func readData() -> void:
		returnCode = getByte()
		redirectURL = getString()
		price = getInt()
		bankCode = getString()
		channel = getByte()
		carrier = getShort()
		isWebview = getBool()


class ShopMobileMoneyInfoResponse extends InPacket:
	var returnCode := 0
	var msg := ""
	var redirectURL := ""
	var price := 0
	var channel := 0

	func readData() -> void:
		returnCode = getByte()
		msg = getString()
		redirectURL = getString()
		price = getInt()
		channel = getByte()


## CmdReceiveShopZLP
class ShopZLPResponse extends InPacket:
	var type := 0
	var resultCode := 0
	var link := ""
	var deepLink := ""

	func readData() -> void:
		type = getInt()
		resultCode = getInt()
		link = getString()
		deepLink = getString()


class ZingCardResponse extends InPacket:
	var resultCode := 0
	var message := ""
	var channel := 0
	var carrier := 0

	func readData() -> void:
		resultCode = getByte()
		message = getString()
		channel = getByte()
		carrier = getShort()


class ShopAtmBankCodeResponse extends InPacket:
	var listBanksInfo: Array = []

	func readData() -> void:
		var n := getByte()
		for i in n:
			var b := ShopModuleData.Bank.new()
			b.name = getString()
			b.code = getString()
			b.status = getByte()
			listBanksInfo.append(b)


class IapInfoResponse extends InPacket:
	var json := ""

	func readData() -> void:
		json = getString()


## byte result (1 ok, -1 PAYMENT_IAP_VALIDATE_FAIL); the server's iOS product ids after it are not read (as the JS)
class IapValidateResponse extends InPacket:
	var result := 0

	func readData() -> void:
		result = getByte()


class GoogleIapPackagesResponse extends InPacket:
	var listGoogleIapPackages: Array = []

	func readData() -> void:
		var n := getByte()
		for i in n:
			var key := getString()
			listGoogleIapPackages.append({"key": key, "name": getString()})


class CarrierInfoResponse extends InPacket:
	var listCarrierInfo: Array = []

	func readData() -> void:
		var n := getByte()
		for i in n:
			var c := ShopModuleData.Carrier.new()
			c.setId(getInt())
			c.setIsAvailable(getBool())
			listCarrierInfo.append(c)


class GetTransResponse extends InPacket:
	var returnCode := 0
	var url := ""
	var amount := 0.0
	var channel := 0
	var carrier := 0
	var viewType := 0

	func readData() -> void:
		returnCode = getByte()
		url = getString()
		amount = getDouble()
		channel = getByte()
		carrier = getShort()
		viewType = getByte()


## CmdZLPPromoResponse
class ZLPPromoResponse extends InPacket:
	var listFirstPay: Array = []
	var listRePay: Array = []
	var expiredSeconds := 0

	func readData() -> void:
		var n := getInt()
		for i in n:
			var price := getInt()
			listFirstPay.append({"price": price, "discount": getInt()})
		var m := getInt()
		for j in m:
			var price := getInt()
			listRePay.append({"price": price, "discount": getInt()})
		getInt()  # repayPercent (unused)
		getInt()  # repayMax (unused)
		expiredSeconds = getInt()
