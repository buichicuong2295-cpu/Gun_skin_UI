## PopupRuleManager (offline, the sandbox's offers + seeded gold shop as in test_offer): the server's popup ids
## (POPUP_BANKRUPT_IDS decoded, SUPPORT_GOLD dropped) and their rotation per user; the bankrupt flow opens the
## INVERSE offer then the PREMIUM_NEW one (bankrupt tracking), then the out-of-gold popup; each close moves the queue
## once; a second bankrupt in the session goes straight to the gold support; popupPayForToken opens only the buy
## popups; a flow running drops new ones; OFFER_1ST no longer pops the first pay offer (icon-only); the out-of-gold
## "buy more" -> the buy popups. A stale saved index (longer list before) is normalized; the AUTO_POPUP_INFO lobby
## config (setters / clearOnLogin) and the lobby / bankrupt popupIndex + testType of the popup logs.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_popup_rule.gd [shot_dir]
extends Node

const PID := ProtoEnum.popup.PopupID
const CH := ShopConstant.CHANNEL

var _fail := 0
var _shots := ""
var _screen: Control


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(file: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(file))


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


## an OFFER_INFO packet body: the pirate (INVERSE) and the premium pair (PREMIUM_NEW), as test_offer
func _packet(type: int) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_u8(1)
	b.put_16(PacketId.OFFER_INFO)
	b.put_u8(0)
	b.put_16(type)
	b.put_double(1000.0)
	var offers := [
		["Siêu Hải Tặc", 4, "6", [[-2, 1, 369000.0], [10008, 1, 20.0], [-3, 1, 22.0]], 22000.0, 16, 1003],
		["Ngọc Ngà Châu Báu", 21, "21", [[-3, 1, 39000.0], [10006, 1, 550.0], [10001, 1, 60.0]], 1000000.0, 512, 1329],
		["Ngọc Ngà Châu Báu", 21, "21", [[-2, 1, 4000000.0], [10006, 1, 50.0], [10005, 1, 50.0]], 200000.0, 512, 1500],
	]
	b.put_u8(offers.size())
	for o in offers:
		_putString(b, o[0])
		b.put_double(1000.0 + 1800)
		b.put_u8(o[1])
		_putString(b, o[2])
		b.put_u8(o[3].size())
		for it in o[3]:
			b.put_32(it[0])
			b.put_32(it[1])
			b.put_double(it[2])
		b.put_double(o[4])
		b.put_16(0)
		b.put_32(o[5])
		b.put_32(o[6])
		_putString(b, "")
	b.put_u8(0)  # channel rates
	b.put_u8(0)  # ignore channels
	return b.data_array


func _putString(b: StreamPeerBuffer, s: String) -> void:
	var u := s.to_utf8_buffer()
	b.put_16(u.size())
	b.put_data(u)


func _channel(ch: int, prices: Array, gift: bool = false) -> PaymentChannelInfo:
	var c := PaymentChannelInfo.new()
	c.channel = ch
	c.setShopType(ShopConstant.SHOP_TYPE.SHOP_GOLD)
	for price in prices:
		var p := PaymentPackageInfo.new()
		p.channel = ch
		p.price = price
		p.amount = price * 10
		p.shopType = ShopConstant.SHOP_TYPE.SHOP_GOLD
		if gift:
			var g := ShopModuleData.Gift.new()
			g.itemId = ItemConstants.ITEM_ID.FREEZE
			g.type = 1
			g.amount = 2
			p.addGift(g)
		c.addPack(p)
	c.initChannelGifts()
	c.sortPackByPrice()
	return c


func _seedShop() -> void:
	var channels := [_channel(CH.ZALOPAY, [20000.0, 50000.0, 100000.0]), _channel(CH.ATM, [22000.0, 100000.0], true),
		_channel(CH.SMS, [20000.0, 50000.0])]
	for d: ShopModuleData in [ShopModule.getInstance().shopDataGold, ShopModuleData.getInstance()]:
		d.setListChannelsData(channels.duplicate())
		d.setDefaultChannel(CH.ZALOPAY)
		d.setShopType(ShopConstant.SHOP_TYPE.SHOP_GOLD)


## the server's answer: ids + count (through the proto codec, as POPUP_BANKRUPT_IDS would bring it)
func _setServerIds(ids: Array, cnt: int) -> void:
	var raw := Proto.encode("popup.ResponsePopupBankruptIDs", {"ids": ids, "unitShowCnt": cnt, "popupBankruptTestType": "A"})
	LobbyModule.getInstance().onBankruptPopup(Proto.decode("popup.ResponsePopupBankruptIDs", raw))
	PopupRuleManager.clearSession()


func _offerLayer(id: int) -> Node:
	var n := _screen.get_node_or_null(OfferManager.POPUP_OFFER + str(id))
	return n if n and is_instance_valid(n) and not n.is_queued_for_deletion() else null


func _outOfGold() -> Node:
	var n := _screen.get_node_or_null("popup_out_of_gold")
	return n if n and not n.is_queued_for_deletion() else null


func _closeOutOfGold() -> void:
	var n := _outOfGold()
	if n:
		n.name = "closed_out_of_gold"
		n.queue_free()


func _closeOffer(layer: Node) -> void:
	if layer:
		layer._onBtnCloseClicked()
	await _wait(0.6)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	_screen = Control.new()
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	var scene0 := get_tree().current_scene
	get_tree().root.add_child.call_deferred(_screen)
	await get_tree().process_frame
	get_tree().current_scene = _screen

	UserData.currentUserId = 990002
	_seedShop()
	OfferData.getInstance().clearOnLogin()
	OfferNetworkManager.getInstance().onGameMessage(PacketId.OFFER_INFO, _packet(OfferConstant.TYPE.MAIN_MENU))
	var inverse: Array = OfferData.getInstance().getOffersByGroup(OfferConstant.GROUP.INVERSE)
	var premium: Array = OfferData.getInstance().getOffersByGroup(OfferConstant.GROUP.PREMIUM_NEW)
	_check("seeded: an INVERSE and a PREMIUM_NEW offer", inverse.size() == 1 and premium.size() >= 1)
	if inverse.is_empty() or premium.is_empty():
		return _finish(scene0)
	var inverseId: int = inverse[0].getID()
	var premiumId: int = premium[0].getID()
	PopupRuleManager.clearOnLogin()

	# ---- the server ids and their rotation
	_setServerIds([PID.OFFER_INVERSE, PID.SUPPORT_GOLD, PID.OFFER_PREMIUM, PID.OFFER_STATER], 2)
	_check("ids: SUPPORT_GOLD dropped, test type", PopupRuleManager._popupIds == [PID.OFFER_INVERSE, PID.OFFER_PREMIUM, PID.OFFER_STATER]
		and PopupRuleManager._popupCnt == 2 and PopupRuleManager.getPopupBankruptTestType() == "A")
	_check("rotation 1: inverse + premium, index 2", PopupRuleManager.getPopupBankruptIds() == [PID.OFFER_INVERSE, PID.OFFER_PREMIUM]
		and PopupRuleManager.getCurrentIndex() == 2)
	_check("rotation 2: starter (stops at the list end), index 3", PopupRuleManager.getPopupBankruptIds() == [PID.OFFER_STATER]
		and PopupRuleManager.getCurrentIndex() == 3)
	_check("rotation 3: wraps to inverse + premium", PopupRuleManager.getPopupBankruptIds() == [PID.OFFER_INVERSE, PID.OFFER_PREMIUM]
		and PopupRuleManager.getCurrentIndex() == 2)
	UserData.setNumberFromKey(PopupRuleManager._indexKey(), 7)  # saved while the server sent a longer list
	_check("stale index 7 on 3 ids: normalized (7 % 3 = 1): premium + starter",
		PopupRuleManager.getPopupBankruptIds() == [PID.OFFER_PREMIUM, PID.OFFER_STATER]
		and PopupRuleManager.getCurrentIndex() == 3)
	PopupRuleManager.setPopupBankruptIds([])
	_check("no ids: nothing, index kept", PopupRuleManager.getPopupBankruptIds() == [] and PopupRuleManager.getCurrentIndex() == 3)
	_setServerIds([PID.OFFER_INVERSE, PID.SUPPORT_GOLD, PID.OFFER_PREMIUM, PID.OFFER_STATER], 2)
	_testAutoPopupInfo()
	UserData.currentUserId = 990003
	_check("index saved per user", PopupRuleManager.getCurrentIndex() == 0)
	UserData.currentUserId = 990002
	PopupRuleManager.clearSession()
	_check("clearSession: index 0", PopupRuleManager.getCurrentIndex() == 0)
	_check("offer group -> popup id", PopupRuleManager.getPopupIdByOfferGroup(OfferConstant.GROUP.PREMIUM_NEW) == PID.OFFER_PREMIUM
		and PopupRuleManager.getPopupIdByOfferGroup(OfferConstant.GROUP.STARTER) == PID.OFFER_STATER
		and PopupRuleManager.getPopupIdByOfferGroup(OfferConstant.GROUP.ZALO_PAY) == PID.OFFER_OTHERS)

	# ---- the bankrupt flow: inverse offer -> premium offer -> out of gold (no gold support left)
	PopupRuleManager.startSession()
	DailyModule.getInstance().remainTimeSupport = 0
	PopupRuleManager.popupBankrupt()
	_check("bankrupt: flow running, bankrupt tracking", PopupRuleManager.isPopupFlowRunning() and PopupRuleManager.isBankruptTrackingActive())
	await _wait(0.8)
	var l1 := _offerLayer(inverseId)
	_check("bankrupt: the INVERSE offer first, not the premium", l1 is OfferLayer and _offerLayer(premiumId) == null)
	_check("bankrupt: tracked from the bankrupt flow", l1 is OfferLayer and l1._trackingFromFlow == OfferManager.FROM_FLOW.BANKRUPT)
	_check("queue: premium + out of gold left", PopupRuleManager._funcsQueue.size() == 2)
	var gen: int = PopupRuleManager._popupFlowGeneration
	PopupRuleManager.popupBankrupt()  # a flow runs: dropped
	PopupRuleManager.popupPayForToken()
	_check("a second flow while one runs: dropped", PopupRuleManager._popupFlowGeneration == gen and PopupRuleManager._funcsQueue.size() == 2)
	await _shot("popup_rule_bankrupt_offer.png")
	await _closeOffer(l1)
	var l2 := _offerLayer(premiumId)
	_check("closed: the PREMIUM_NEW offer next, queue moved once", l2 != null and PopupRuleManager._funcsQueue.size() == 1)
	await _closeOffer(l2)
	_check("closed: the out-of-gold popup, flow finished", _outOfGold() != null and not PopupRuleManager.isPopupFlowRunning()
		and not PopupRuleManager.isBankruptTrackingActive())
	await _shot("popup_rule_out_of_gold.png")
	_closeOutOfGold()

	# ---- a second bankrupt in the session: straight to the gold support
	DailyModule.getInstance().remainTimeSupport = 1
	PopupRuleManager.popupBankrupt()
	await _wait(0.8)
	_check("2nd bankrupt: no offer, no out-of-gold (gold support sent), flow finished", _offerLayer(inverseId) == null
		and _offerLayer(premiumId) == null and _outOfGold() == null and not PopupRuleManager.isPopupFlowRunning())
	DailyModule.getInstance().remainTimeSupport = 0
	PopupRuleManager.popupBankrupt()
	await get_tree().process_frame
	_check("3rd bankrupt, no support left: the out-of-gold popup", _outOfGold() != null and _offerLayer(inverseId) == null)
	await _wait(0.4)

	# ---- the out-of-gold "buy more": the buy popups from the first id, no out-of-gold popup again
	var oog := _outOfGold()
	if oog is PopupInformWithEmo:
		PopupRuleManager.setResourceId(ItemConstants.ITEM_ID.GEM)
		oog.onBtnOkClicked()
	await _wait(0.8)
	var l3 := _offerLayer(inverseId)
	_check("buy more: the inverse offer, not bankrupt tracked, resource gold", l3 != null and PopupRuleManager.isPopupFlowRunning()
		and not PopupRuleManager.isBankruptTrackingActive() and PopupRuleManager.getResourceId() == ItemConstants.ITEM_ID.GOLD)
	_closeOutOfGold()
	await _closeOffer(l3)
	await _closeOffer(_offerLayer(premiumId))
	_check("buy more: done without another out-of-gold", _outOfGold() == null and not PopupRuleManager.isPopupFlowRunning())

	# ---- popupPayForToken: only the buy popups
	PopupRuleManager.clearSession()
	PopupRuleManager.startSession()
	PopupRuleManager.popupPayForToken()
	await _wait(0.8)
	var t1 := _offerLayer(inverseId)
	_check("pay for token: inverse offer, no bankrupt tracking, 1 left", t1 != null and not PopupRuleManager.isBankruptTrackingActive()
		and PopupRuleManager._funcsQueue.size() == 1 and t1._trackingFromFlow == null)
	await _closeOffer(t1)
	var t2 := _offerLayer(premiumId)
	_check("pay for token: premium next", t2 != null)
	await _closeOffer(t2)
	_check("pay for token: done, no out-of-gold / gold support", _outOfGold() == null and not PopupRuleManager.isPopupFlowRunning())

	# ---- the advance callback: once, and not after its flow ended
	PopupRuleManager._beginPopupFlow(false)
	var hits := [0]
	PopupRuleManager._addFuncToQueue(func(): hits[0] += 1)
	PopupRuleManager._addFuncToQueue(func(): hits[0] += 10)
	var cb := PopupRuleManager._createQueueAdvanceCallback()
	cb.call()
	cb.call()
	_check("advance callback twice: the queue moves once", hits[0] == 1 and PopupRuleManager._funcsQueue.size() == 1)
	var cb2 := PopupRuleManager._createQueueAdvanceCallback()
	PopupRuleManager.clearFuncQueue()
	PopupRuleManager._beginPopupFlow(false)
	PopupRuleManager._addFuncToQueue(func(): hits[0] += 100)
	cb2.call()
	_check("an old flow's callback: nothing", hits[0] == 1 and PopupRuleManager._funcsQueue.size() == 1)
	PopupRuleManager.clearFuncQueue()

	# ---- unavailable ids (piggy bank / VIP off, no starter offer): skipped, the flow ends
	_setServerIds([PID.PIGGY_BANK, PID.VIP, PID.OFFER_STATER], 3)
	PopupRuleManager.popupPayForToken()
	await _wait(0.3)
	_check("piggy / VIP / starter unavailable: nothing, flow ended", not PopupRuleManager.isPopupFlowRunning()
		and _offerLayer(inverseId) == null and _outOfGold() == null)

	await _testFirstPay()
	return _finish(scene0)


## AUTO_POPUP_INFO (LobbyModule.onAutoPopupInfo) -> the lobby flow config; the popupIndex / testType of the logs
func _testAutoPopupInfo() -> void:
	var LID := ProtoEnum.popup.LobbyPopupID
	LobbyModule.getInstance().onAutoPopupInfo({"lobbyIds": [LID.LOBBY_VIP, LID.LOBBY_OFFER], "lobbyShowCnt": 2,
		"popupLobbyTestType": "B", "offer1stShownChannels": [CH.ZLP, CH.ATM]})
	_check("auto popup info: lobby ids / cnt / test type / first pay channels (server order)",
		PopupRuleManager.getLobbyPopupIds() == [LID.LOBBY_VIP, LID.LOBBY_OFFER] and PopupRuleManager.getLobbyShowCnt() == 2
		and PopupRuleManager.getPopupLobbyTestType() == "B"
		and PopupRuleManager.getOffer1stShownChannels() == [CH.ZLP, CH.ATM])
	var FF := OfferManager.FROM_FLOW
	PopupRuleManager.resetLobbyPopupIndex()
	var v1 := PopupRuleManager.getAutoPopupTrackingInfo("PopupView", FF.LOBBY)
	var c1 := PopupRuleManager.getAutoPopupTrackingInfo("PopupClickPay", FF.LOBBY)
	var v2 := PopupRuleManager.getAutoPopupTrackingInfo("PopupView", FF.LOBBY)
	_check("lobby log: PopupView advances (1, 2), ClickPay reads, test type B",
		v1 == {"testType": "B", "popupIndex": 1} and c1 == {"testType": "B", "popupIndex": 1} and v2["popupIndex"] == 2)
	var m := PopupRuleManager.getAutoPopupTrackingInfo("PopupView", "manual")
	_check("manual log: no test type / index", m == {"testType": "", "popupIndex": 0})
	var b1 := PopupRuleManager.getAutoPopupTrackingInfo("PopupView", FF.BANKRUPT)
	_check("bankrupt log: own index 1, test type A", b1 == {"testType": "A", "popupIndex": 1}
		and PopupRuleManager.getLobbyPopupIndex() == 2)
	PopupRuleManager._beginPopupFlow(false)
	_check("a new flow resets the bankrupt index", PopupRuleManager.getBankruptPopupIndex() == 0)
	PopupRuleManager.clearFuncQueue()
	var ids: Array = PopupRuleManager._popupIds.duplicate()
	var cnt: int = PopupRuleManager._popupCnt
	PopupRuleManager.clearOnLogin()
	_check("clearOnLogin: lobby config cleared", PopupRuleManager.getLobbyPopupIds() == [] and PopupRuleManager.getLobbyShowCnt() == 0
		and PopupRuleManager.getPopupLobbyTestType() == "" and PopupRuleManager.getOffer1stShownChannels() == []
		and PopupRuleManager.getLobbyPopupIndex() == 0)
	PopupRuleManager._popupIds = ids
	PopupRuleManager._popupCnt = cnt
	PopupRuleManager.setPopupBankruptTestType("A")


## OFFER_1ST left the bankrupt popups (the first pay offer is icon-only): no popup, the flow just ends
func _testFirstPay() -> void:
	for k in ["TIME", "CHANNEL_IDS", "CHANNEL", "DAY"]:
		UserData.setStringFromKey(OfferFistPayData.KEY + "_" + k + "_990002", "")
	if OfferFistPayData.peekInstance():
		OfferFistPayData.peekInstance().clearOnLogin()
	Net.setIsLoggedIn(true)
	var fp := OfferFistPayData.getInstance()
	Net.setIsLoggedIn(false)
	_check("first pay seeded (ATM)", fp.hasOffer())
	_setServerIds([PID.OFFER_1ST], 1)
	PopupRuleManager.popupBankruptFromUserAction(true)
	await _wait(0.8)
	var popup := _screen.get_node_or_null(OfferLayerPaymentChannel.NODE_NAME + str(CH.ATM))
	_check("OFFER_1ST: no first pay popup, flow ended (ignorePopupOutOfGold)", popup == null
		and not PopupRuleManager.isPopupFlowRunning() and _outOfGold() == null)
	if popup:
		popup.hide_popup()
		await _wait(0.6)
	fp.clearOnLogin()


func _finish(scene0: Node) -> int:
	PopupRuleManager.clearOnLogin()
	PopupRuleManager.clearSession()
	DailyModule.getInstance().remainTimeSupport = DailyModuleData.MAX_SUPPORT_TIME
	get_tree().current_scene = scene0
	_screen.queue_free()
	OfferData.getInstance().clearOnLogin()
	ShopModule.getInstance().reset()
	ShopModuleData.getInstance().clearListChannels()
	return _fail
