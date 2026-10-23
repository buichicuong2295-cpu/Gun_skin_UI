## Offers (offline, the sandbox's two offers): OFFER_INFO parsing, the PREMIUM_NEW pair merged, icons + container,
## the Siêu Hải Tặc popup (spine theme 4) and the premium popup (theme 21), a bonus item hint; the pay buttons on
## seeded gold shop data (SMS / ZaloPay / ATM: one per channel with a pack for the price, SMS first, paging, the
## shown pack -> the layer, discount, ignored channels, a tap -> the click tracking, no shop data -> one button);
## the first pay offer (OfferFistPayData on the ATM channel with a gift -> OfferLayerPaymentChannel, its channel's
## button only, closed once, a purchase on it closes it and removes the offer).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_offer.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(file: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(file))


## an OFFER_INFO packet body (after the header) like the sandbox's
func _packet(type: int) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_u8(1)  # controller
	b.put_16(PacketId.OFFER_INFO)
	b.put_u8(0)  # error
	b.put_16(type)
	b.put_double(1000.0)  # server time
	var offers := [
		["Siêu Hải Tặc", 4, "6", [[-2, 1, 369000.0], [10008, 1, 20.0], [-3, 1, 22.0], [10006, 1, 11.0], [10005, 1, 11.0]], 22000.0, 16, 1003],
		["Ngọc Ngà Châu Báu", 21, "21", [[-3, 1, 39000.0], [10006, 1, 550.0], [10001, 1, 60.0]], 1000000.0, 512, 1329],
		["Ngọc Ngà Châu Báu", 21, "21", [[-2, 1, 4000000.0], [10006, 1, 50.0], [10005, 1, 50.0], [10002, 1, 30.0]], 200000.0, 512, 1500],
	]
	b.put_u8(offers.size())
	for o in offers:
		_putString(b, o[0])
		b.put_double(1000.0 + 1800)  # 30 min left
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
	b.put_u8(1)  # channel rates
	b.put_u8(1)
	b.put_32(50)
	b.put_u8(0)  # ignore channels
	return b.data_array


const CH := ShopConstant.CHANNEL


## a channel of the gold shop with packs (gold = price * 10), the gift (freeze x2) on every pack when `gift`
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


## the gold shop as SHOP_INFO would leave it (cache + current data), ZaloPay the default
func _seedShop() -> void:
	var channels := [_channel(CH.ZALOPAY, [20000.0, 50000.0, 100000.0]), _channel(CH.ATM, [22000.0, 100000.0], true),
		_channel(CH.SMS, [20000.0, 50000.0])]
	for d: ShopModuleData in [ShopModule.getInstance().shopDataGold, ShopModuleData.getInstance()]:
		d.setListChannelsData(channels.duplicate())
		d.setDefaultChannel(CH.ZALOPAY)
		d.setShopType(ShopConstant.SHOP_TYPE.SHOP_GOLD)


func _putString(b: StreamPeerBuffer, s: String) -> void:
	var u := s.to_utf8_buffer()
	b.put_16(u.size())
	b.put_data(u)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	var scene0 := get_tree().current_scene
	get_tree().root.add_child.call_deferred(screen)
	await get_tree().process_frame
	get_tree().current_scene = screen

	_seedShop()
	var data := OfferData.getInstance()
	data.clearOnLogin()
	OfferNetworkManager.getInstance().onGameMessage(PacketId.OFFER_INFO, _packet(OfferConstant.TYPE.MAIN_MENU))
	var offers := data.getOffersByType(OfferConstant.TYPE.MAIN_MENU)
	_check("parsed: pirate + the premium pair merged", offers.size() == 2)
	var pirate: Offer = data.getOffer(Offer.createID(1, 0))
	_check("pirate offer", pirate != null and pirate.getTheme() == 4 and pirate.getIconTheme() == 6 and pirate.getItems().size() == 5
		and is_equal_approx(pirate.getPrice(), 22000) and int(pirate.getEXP() - Time.get_unix_time_from_system()) in range(1795, 1801))
	var premium: Offer = null
	for o in offers:
		if o is Offer.Premium:
			premium = o
	_check("premium: 2 offers, the second's look", premium != null and premium.getOffers().size() == 2 and premium.getTheme() == 21)
	_check("channel rate", is_equal_approx(data.getChannelRate(1), 0.5) and is_equal_approx(data.getChannelRate(9), 1.0))

	# icons in a container
	var c := OfferIconContainer.new()
	screen.add_child(c)
	c.position = Vector2(80, 200)
	c.setIcons(OfferManager.getInstance().createIcons([OfferConstant.TYPE.MAIN_MENU], false, 1.1, screen))
	await get_tree().create_timer(0.4).timeout
	_check("2 icons stacked", c.getNIcons() == 2 and c.getIcons()[1].position.y > c.getIcons()[0].position.y)
	var icon: OfferIcon = c.getIcons()[0]
	_check("icon countdown", icon._txtTime.visible and icon._txtTime.text != "")

	# the pirate popup from its icon
	icon._onClicked()
	await get_tree().create_timer(0.8).timeout
	var layer := screen.get_node_or_null(OfferManager.POPUP_OFFER + str(pirate.getID()))
	_check("pirate popup (spine theme)", layer is OfferLayer and layer.visible)
	if layer is OfferLayer:
		_check("name, 4 bonus items, main item, stamp", (layer.ui("_txtName") as Label).text == "SIÊU HẢI TẶC"
			and layer._bonusItems.size() == 4 and layer._mainItem != null and (layer.ui("_imgBonusBg") as Control).visible)
		var np: OfferNodePay = layer._nodePay
		_check("3 pay buttons (a pack >= 22000 on SMS / ZaloPay / ATM), SMS first", np._btns.size() == 3
			and np.getCurrentChannel() == CH.SMS and is_equal_approx(np.getCurrentPack().price, 50000))
		var b0 = np.getCurrentButton()
		_check("button: SMS logo + its pack price", b0._imgChannel.visible and b0._imgChannel.texture != null
			and b0._txtPrice.text.begins_with("50,000") and b0._imgChannel.position.x < b0._txtPrice.position.x)
		_check("the shown pack -> the layer", layer._pack == np.getCurrentPack() and is_equal_approx(layer.getPackPrice(), 50000))
		_check("prev disabled, next on", np._btnPrev.disabled and not np._btnNext.disabled and np._btnNext.visible)
		await _shot("offer_pirate.png")
		np._onBtnNextClicked()
		await get_tree().create_timer(0.6).timeout
		_check("next: ZaloPay 50000 shown, the layer follows", np.getCurrentChannel() == CH.ZALOPAY
			and layer._pack.channel == CH.ZALOPAY and absf(EventUiUtils.getPos(np.getCurrentButton()).x
			+ np._node.position.x + np._node.pivot_offset.x - np._layout.size.x * 0.5) < 1)
		await _shot("offer_pirate_zalopay.png")
		np._onBtnNextClicked()
		await get_tree().create_timer(0.6).timeout
		_check("next: ATM 22000", np.getCurrentChannel() == CH.ATM and is_equal_approx(np.getCurrentPack().price, 22000)
			and np._btnNext.disabled)
		# a tap: the click is tracked for the lobby flow (pending until the purchase result)
		layer.setTrackingFromFlow(OfferManager.FROM_FLOW.LOBBY)
		np.buyCurrentPack()
		await get_tree().process_frame
		SystemManager.hideProcessing()  # (the ATM pay page request: offline, no answer)
		var pend = OfferManager.getInstance().getPendingOfferPaymentTracking()
		_check("tap: click tracking pending (ATM, min price 22000)", pend is Dictionary and pend["channelId"] == CH.ATM
			and is_equal_approx(pend["minPrice"], 22000))
		_check("purchase on another channel: not matched", not OfferManager.getInstance().sendOfferPaySuccessTracking(CH.SMS, 50000))
		np.buyCurrentPack()
		await get_tree().process_frame
		SystemManager.hideProcessing()
		_check("purchase on ATM: matched", OfferManager.getInstance().sendOfferPaySuccessTracking(CH.ATM, 22000))
		# discount, ignored channels
		np.setDiscount(50)
		var bd = np.getCurrentButton()
		_check("discount 50%: 11,000 + the old price struck out", bd._txtPrice.text.begins_with("11,000")
			and bd._txtOldPrice.visible and bd._txtOldPrice.text.begins_with("22,000") and bd._imgRedline.size.x > 10)
		await _shot("offer_pirate_discount.png")
		np.setDiscount(0)
		np.setIgnoreChannels([CH.SMS])
		np.setPrice(22000)
		_check("SMS ignored: 2 buttons, ZaloPay (default) first", np._btns.size() == 2 and np.getCurrentChannel() == CH.ZALOPAY)
		np.setChannel(CH.ATM)
		_check("setChannel(ATM): its button only", np._btns.size() == 1 and np.getCurrentChannel() == CH.ATM)
		var img: TextureRect = null
		for ch in (layer._bonusItems[0] as Control).get_children():
			if ch is TextureRect and ch.gui_input.get_connections().size() > 0:
				img = ch
		if img:
			layer.showHint(10008, img)
			await get_tree().create_timer(0.3).timeout
			_check("bonus item hint", layer._hintDelegate.getHint() != null and layer._hintDelegate.getHint().visible)
		layer.hide_popup()
		await get_tree().create_timer(0.5).timeout

	# the premium popup
	var pl = OfferManager.getInstance().showOffer(premium.getID(), screen)
	await get_tree().create_timer(0.8).timeout
	_check("premium popup", pl is OfferPremiumLayer and pl.visible)
	if pl is OfferPremiumLayer:
		var p1: Control = pl._panels[0]
		var p2: Control = pl._panels[1]
		_check("premium panels: main items + bonus cells", p1.get_node_or_null("_imgItemContainer/_mainItem") != null
			and p2.get_node("_imgItemContainer/_imgRewardsBg/_pnlBonusItems").get_child_count() >= 3)
		await _shot("offer_premium.png")
		pl.hide_popup()
		await get_tree().create_timer(0.5).timeout

	# no shop data: one button with the price (opens the shop)
	var empty := OfferNodePay.create(ShopConstant.SHOP_TYPE.SHOP_DIAMOND)
	empty.setPrice(0.1)
	_check("no shop data: 1 fallback button, no pack", empty._btns.size() == 1 and empty.getCurrentPack() == null
		and empty.getCurrentChannel() == -100 and empty.getCurrentButton()._txtPrice.text != "")
	empty.free()

	# the offer popup closed (close + hide both report): the queue callback once
	var calls := [0]
	var ol = OfferManager.getInstance().showOffer(pirate.getID(), screen, func(): calls[0] += 1)
	var opened: bool = ol is OfferLayer
	await get_tree().create_timer(0.8).timeout
	if opened:
		ol._onBtnCloseClicked()
	await get_tree().create_timer(0.6).timeout
	_check("offer popup closed (close + hide): callback once", opened and calls[0] == 1)

	await _testFirstPay(screen)
	_testCouponsAndTracking()
	_testZLP(screen)

	# a new OFFER_INFO of the same type replaces the offers
	OfferNetworkManager.getInstance().onGameMessage(PacketId.OFFER_INFO, _packet(OfferConstant.TYPE.MAIN_MENU))
	_check("replaced, not doubled", data.getOffersByType(OfferConstant.TYPE.MAIN_MENU).size() == 2)
	get_tree().current_scene = scene0
	screen.queue_free()
	data.clearOnLogin()
	ShopModule.getInstance().reset()
	ShopModuleData.getInstance().clearListChannels()
	return _fail


## the first pay offer: the ATM channel (the one with gifts) for an hour
func _testFirstPay(screen: Control) -> void:
	UserData.currentUserId = 990001
	for k in ["TIME", "CHANNEL_IDS", "CHANNEL", "DAY"]:
		UserData.setStringFromKey(OfferFistPayData.KEY + "_" + k + "_990001", "")
	if OfferFistPayData.peekInstance():
		OfferFistPayData.peekInstance().clearOnLogin()
	Net.setIsLoggedIn(true)  # getInstance initialises once logged in
	var fp := OfferFistPayData.getInstance()
	Net.setIsLoggedIn(false)  # (offline: no SHOP_INFO request)
	_check("first pay: ATM (gifts) only", fp.hasOffer() and fp.getChannels().size() == 1 and fp.getChannels()[0].channel == CH.ATM)
	var show = fp.getShowingChannel()
	_check("showing ATM, ~1 h left", show is Dictionary and show["channel"].channel == CH.ATM and show["remainTime"] > 3500)
	var calls := [0]
	OfferLayerPaymentChannel.showOffer(show["channel"], show["remainTime"], screen, func(): calls[0] += 1, true,
		OfferManager.FROM_FLOW.LOBBY)
	await get_tree().create_timer(0.8).timeout
	var popup := screen.get_node_or_null(OfferLayerPaymentChannel.NODE_NAME + str(CH.ATM)) as OfferLayerPaymentChannel
	_check("first pay popup", popup != null and popup.visible)
	if popup == null:
		return
	var np: OfferNodePay = popup._nodePay
	_check("its channel's button only (ATM 22000)", np._btns.size() == 1 and np.getCurrentChannel() == CH.ATM
		and is_equal_approx(popup.getPackPrice(), 22000))
	_check("channel name + logo, name", (popup.ui("_txtChannel") as Label).text != ""
		and (popup.ui("_imgIconChannel") as TextureRect).texture != null
		and (popup.ui("_txtName") as Label).text == Localization.text("txt_first_pay_reward").to_upper())
	var ids: Array = popup._bonusItems.map(func(w): return w.get_meta(&"itemId"))
	_check("items: the freeze gift + the pack's gold", ids.has(ItemConstants.ITEM_ID.FREEZE) and ids.has(ItemConstants.ITEM_ID.GOLD))
	if ids.has(ItemConstants.ITEM_ID.GOLD):
		var goldW: Control = popup._bonusItems[ids.find(ItemConstants.ITEM_ID.GOLD)]
		_check("gold = the pack's 220,000", (goldW.get_node("txtAmount") as Label).text
			== GameUtils.formatTextAmountItem(ItemConstants.ITEM_ID.GOLD, 220000, 4, true))
	await _shot("offer_first_pay.png")
	np.buyCurrentPack()
	await get_tree().process_frame
	SystemManager.hideProcessing()  # (the ATM pay page request: offline, no answer)
	var pend = OfferManager.getInstance().getPendingOfferFirstPayTracking()
	_check("tap: first pay click tracking pending", pend is Dictionary and pend["channelId"] == CH.ATM)
	EventBus.dispatchCustomEvent(ShopModule.EVENT_PAY_SUCCESS_TRACKING, {"channel": CH.SMS, "price": 20000})
	await get_tree().create_timer(0.1).timeout
	_check("a purchase on another channel: still open", is_instance_valid(popup) and popup.visible and not popup._isHiding)
	fp.onPaySuccess(CH.ATM)
	_check("bought on ATM: the offer is gone", not fp.hasOffer())
	_check("first pay success tracking matched", OfferManager.getInstance().sendOfferFirstPayPaySuccessTracking(CH.ATM, 22000))
	EventBus.dispatchCustomEvent(ShopModule.EVENT_PAY_SUCCESS_TRACKING, {"channel": CH.ATM, "price": 22000})
	await get_tree().create_timer(0.6).timeout
	_check("a purchase on ATM: closed, the callback once", not is_instance_valid(popup) and calls[0] == 1)
	fp.clearOnLogin()


## JS 6b72009327 -> 847b77248c: the magic wand bonus on offer gifts, MANUAL tracking default, the Offer 1st channel
## list filtered once (shown kinds from the server), getGiftForChannel, the ZLP rename (theme 12)
func _testCouponsAndTracking() -> void:
	var om := OfferManager.getInstance()
	var lm := LobbyModule.getInstance()
	var couponId: int = ItemConstants.ITEM_ID.OFFER_COUPON_01
	var hadInv: bool = lm._inventoryItemsMap.has(couponId)
	var oldInv = lm._inventoryItemsMap.get(couponId)
	lm._inventoryItemsMap[couponId] = {"itemId": couponId, "val1": 50.0}
	var now := TimeUtil.now()
	om.setOfferCouponsFromProto([{"itemId": couponId, "expiredSec": [now + 7200, now + 3600]},
		{"itemId": couponId, "expiredSec": []}, {"itemId": couponId, "expiredSec": [now - 10]}])
	_check("coupons: the empty one skipped", om.getOfferCoupons().size() == 2)
	var next := om.getNextExpiringCoupon()
	_check("next expiring coupon: the running one", next != null and is_equal_approx(next.getMinExpiredSeconds(), now + 3600))
	_check("active coupon percent 50", is_equal_approx(om.getActiveCouponPercent(), 50))
	_check("coupon bonus: gold 1001 -> 1501 (floor)", is_equal_approx(om.applyCouponToGiftAmount(ItemConstants.ITEM_ID.GOLD, 1001), 1501))
	_check("coupon bonus: gems too", is_equal_approx(om.applyCouponToGiftAmount(ItemConstants.ITEM_ID.GEM, 10), 15))
	_check("coupon bonus: not other items", is_equal_approx(om.applyCouponToGiftAmount(ItemConstants.ITEM_ID.FREEZE, 10), 10))
	om.setOfferCouponsFromProto([{"itemId": couponId, "expiredSec": [now - 10]}])
	_check("expired coupon: no bonus", om.getActiveCouponPercent() == 0
		and is_equal_approx(om.applyCouponToGiftAmount(ItemConstants.ITEM_ID.GOLD, 1000), 1000))
	om.setOfferCoupons([])
	if hadInv:
		lm._inventoryItemsMap[couponId] = oldInv
	else:
		lm._inventoryItemsMap.erase(couponId)
	# a manual open (no fromFlow) still tracks, as MANUAL
	om.markOfferFirstPayClickTracking(CH.ATM, false, null)
	var pend = om.getPendingOfferFirstPayTracking()
	_check("first pay click without flow: MANUAL", pend is Dictionary and pend["fromFlow"] == OfferManager.FROM_FLOW.MANUAL)
	om.sendAutoPopupTracking(OfferManager.FEATURE.OFFER, OfferManager.POPUP_ACTION.PopupClickPay, "7", CH.ATM, false, 0, null)
	pend = om.getPendingOfferPaymentTracking()
	_check("offer click without flow: pending, MANUAL", pend is Dictionary and pend["fromFlow"] == OfferManager.FROM_FLOW.MANUAL
		and om.getPendingOfferFirstPayTracking() == null)
	om.clearOnLogin()
	# the Offer 1st channel list: index and channel from the same filtered list (SMS is not a shown kind)
	var fp := OfferFistPayData.getInstance()
	var sms := _channel(CH.SMS, [20000.0], true)
	var atm := _channel(CH.ATM, [22000.0], true)
	fp._channels = [sms, atm]
	fp._currentShownChannel = 0
	fp._beginTime = TimeUtil.now()
	var show = fp.getShowingChannel()
	_check("showing channel: a shown kind (ATM), not SMS at index 0", show is Dictionary and show["channel"].channel == CH.ATM)
	_check("getGiftForChannel: exactly that channel", fp.getGiftForChannel(CH.SMS) == sms and fp.getGiftForChannel(CH.ZLP) == null)
	_check("shown kinds: the server's, else ATM / ZLP / VietQR", not OfferFistPayData.getShownChannelIds().is_empty())
	fp._channels = []
	fp.refreshChannels()  # not initialised: no-op
	_check("refreshChannels before init: no-op", fp.getChannels().is_empty())
	fp.clearOnLogin()


func _testZLP(screen: Control) -> void:
	var icon := OfferIcon.create(OfferConstant.ICON_THEME.THEME_REPAY_ZLP)
	_check("ZLP icon theme: offer_icon_zlp.png", OfferIcon.THEMES[12][0] == "offer_icon_zlp.png"
		and ResMgr.getFrame("offer_icon_zlp.png") != null)
	icon.free()
	var layer = OfferLayer.create(OfferConstant.THEME.THEME_REPAY_ZLP)
	screen.add_child(layer)
	var banner = layer.ui("_imgBanner")
	var tex = banner.texture if banner is TextureRect or banner is NinePatchRect else null
	_check("ZLP popup (theme 12): the popup_zlp_2 banner", layer._theme == 12 and tex != null
		and str(tex.resource_path).ends_with("popup_zlp_2.png"))
	layer.queue_free()
