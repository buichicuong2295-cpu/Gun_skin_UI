## VIP offline: PROFILE_VIP_INFO_PROTO -> VipData (packs, benefits sorted, gifts, recommend), benefit sums, coupons;
## VipPopup (tabs, benefits, gifts of the selected type, prev / next, info text), VIP_CLAIM_DAILY_GIFT, VipUnlockPopup,
## the streak popup's VipDailyGiftBox; the pay buttons (VipNodePay on a seeded gold shop: one per channel, SMS first,
## the channel kept across tabs), the payment tokens per channel (the first pay gift bundle on ATM only), a tap on a
## token -> its hint, a pay tap -> PaymentQuickPayAPI.onPay(pack, channel) (VipButtonPay.payHook), ZLP asks first.
## showPopup asks SHOP_INFO SHOP_VIP and opens on the answer; the ATM / ZLP pay requests (a fake connection keeps the
## packets, nothing is sent) carry SHOP_VIP. The flipped next arrow, the token amounts' place.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_vip.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


static func _packet(cmd: int, body: PackedByteArray) -> PackedByteArray:
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := body.size()
	data.append_array(PackedByteArray([n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]))
	data.append_array(body)
	return data


static func _gifts(type: int, items: Array) -> Dictionary:
	return {"rewardType": type, "gifts": items.map(func(p): return {"itemId": p[0], "amount": p[1]})}


static func _pack(group: int, price: float, bonus: int, expire: float) -> Dictionary:
	var gold := ItemConstants.ITEM_ID.GOLD
	var gem := ItemConstants.ITEM_ID.GEM
	return {"group": group, "price": price, "bonus": bonus, "day": 30, "expireTime": expire,
		"benefits": [{"benefitType": VipConstants.BENEFIT_QUEST_BONUS, "benefitValue": 10 * group},
			{"benefitType": VipConstants.BENEFIT_SUPER_MODE_BOOSTER, "benefitValue": 5 * group},
			{"benefitType": VipConstants.BENEFIT_AVATAR_FRAME, "benefitValue": 30},
			{"benefitType": VipConstants.BENEFIT_SHELL_BONUS, "benefitValue": 20},
			{"benefitType": VipConstants.BENEFIT_DAILY_BONUS, "benefitValue": 1},
			{"benefitType": VipConstants.BENEFIT_PAYMENT_BONUS, "benefitValue": 15}],
		"dailyGifts": [_gifts(VipConstants.GIFT_GOLD, [[gold, 50000 * group]]), _gifts(VipConstants.GIFT_DIAMOND, [[gem, 20 * group]]),
			_gifts(VipConstants.GIFT_ITEM, [[gold, 10000], [gem, 5], [ItemConstants.ITEM_ID.MEDAL, 30]])],
		"instantGifts": [_gifts(VipConstants.GIFT_GOLD, [[gold, 1000000 * group]]), _gifts(VipConstants.GIFT_DIAMOND, [[gem, 300 * group]]),
			_gifts(VipConstants.GIFT_ITEM, [[gold, 200000], [gem, 50]])]}


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	LobbyModule.getInstance().getMyUserInfo()["userId"] = 999007
	LobbyModule.getInstance().getMyUserInfo()["gold"] = 5000000.0
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var now := Time.get_unix_time_from_system()
	var info := {"recommend": 0, "selectedGiftType": VipConstants.GIFT_GOLD, "canClaimDaily": true, "canExtend": true,
		"useVipCoupon": false, "vipInfos": [_pack(1, 50000, 10, now + 5 * 86400), _pack(2, 100000, 20, 0), _pack(3, 200000, 30, 0)]}
	var h := VipNetworkHandler.getInstance()
	var body := Proto.encode("vip.ResponseVipInfo", info)
	_check("VIP info handled", h.onGameMessage(ProtoCmd.PROFILE_VIP_INFO_PROTO, _packet(ProtoCmd.PROFILE_VIP_INFO_PROTO, body)))
	var d := VipData.getInstance()
	_check("packs, recommend NONE -> DIAMOND", d.getPacks().size() == 3 and d.getRecommendType() == VipConstants.TYPE_DIAMOND)
	_check("gold active only", d.hasVip() and d.hasVipType(VipConstants.TYPE_GOLD) and not d.hasVipType(VipConstants.TYPE_PLATINUM) \
		and d.getPackShowFeature().getType() == VipConstants.TYPE_GOLD)
	_check("benefits sorted", d.getPack(1).getBenefits()[0].getType() == VipConstants.BENEFIT_SUPER_MODE_BOOSTER)
	_check("super mode booster 5 (active gold)", is_equal_approx(d.getVipBenefitBonusValue(VipConstants.BENEFIT_SUPER_MODE_BOOSTER), 5))
	_check("daily gifts available (gold pack)", d.getDailyGiftsAvailable().size() == 3 \
		and d.getPack(1).getCurrentDailyGiftsNumber() == 50000.0)
	_check("total gifts", d.getPack(1).getCurrentTotalGifts() == 50000.0 * 30 + 1000000.0)
	_seedShop()
	# popup: the VIP shop info first (SHOP_INFO SHOP_VIP), the popup on its answer (fake connection: packets captured)
	_net = _FakeClient.new()
	var oldClient = Net._client
	var oldNet := [Net._isConnected, Net._loginSuccess]
	Net._client = _net
	Net._isConnected = true
	Net._loginSuccess = true
	VipManager.getInstance().showPopup(VipConstants.TYPE_PLATINUM)
	await get_tree().process_frame
	var shopInfo := _net.find(PacketId.SHOP_INFO)
	_check("showPopup asks the VIP shop info, no popup yet", shopInfo != null and shopInfo.shopType == ShopConstant.SHOP_TYPE.SHOP_VIP \
		and shopInfo.getData()[shopInfo.getData().size() - 1] == (ShopConstant.SHOP_TYPE.SHOP_VIP & 0xFF) \
		and VipManager.getInstance().getPopup() == null)
	_answerVipShop()
	await get_tree().create_timer(0.8).timeout
	var popup := VipManager.getInstance().getPopup() as VipPopup
	_check("popup, 3 tabs, platinum", popup != null and popup.getButtons().size() == 3 and popup._currentType == VipConstants.TYPE_PLATINUM)
	_check("benefits without daily / rooms", popup.getBenefitIcons().size() == 5)
	# the flipped next arrow mirrors around its anchor (the button's left edge): on the button's left 40 px (+ wiggle)
	# (FlipX = a negative scale around the pivot: the drawn span is [left + 2 pivot - w, left + 2 pivot])
	var imgNext: Control = popup.ui("_imgNext")
	var w := imgNext.offset_right - imgNext.offset_left
	var drawnL := imgNext.offset_left + 2 * UIUtils.pivotOf(imgNext).x - w
	_check("next arrow on its button (%.1f..%.1f)" % [drawnL, drawnL + w], imgNext.scale.x < 0 and drawnL > -0.01 \
		and drawnL < 10.01 and is_equal_approx(w, 40))
	await _shot("vip_popup")
	# _initSelectGiftTip: after 1 s idle, the tail on the next gift arrow (x - 5), bubble up-right (TYPE_TOP_RIGHT kept)
	await get_tree().create_timer(0.9).timeout
	var tip: GuiCallOut = popup._tipSelectGift
	var btnNext := popup._ctl("_btnNext")
	var tail := btnNext.get_global_rect().get_center() + Vector2(-5, 0)
	_check("select gift tip on the next arrow (%s vs %s)" % [tip.global_position, tail], tip.visible \
		and tip.type == GuiCallOut.TYPE_TOP_RIGHT and tip.global_position.distance_to(tail) < 2)
	await _shot("vip_popup_select_gift_tip")
	popup._onBtnNextClicked()
	await get_tree().create_timer(0.5).timeout
	_check("next gift type: diamonds", d.getSelectedGiftType() == VipConstants.GIFT_DIAMOND)
	popup._onBtnVipClicked(VipConstants.TYPE_GOLD)
	await get_tree().create_timer(0.5).timeout
	_check("gold tab", popup._currentType == VipConstants.TYPE_GOLD)
	await _shot("vip_popup_gold")
	await _testPay(popup)
	popup.showTip(VipConstants.TYPE_GOLD, VipConstants.BENEFIT_QUEST_BONUS, -1, popup.getBenefitIcons()[1].global_position)
	await get_tree().create_timer(0.4).timeout
	_check("tip shown", popup._tip.visible)
	await _shot("vip_popup_tip")
	popup.hide_popup()
	await get_tree().create_timer(0.6).timeout
	# unlock popup
	var unlock := VipManager.getInstance().showPopupUnlock(VipConstants.TYPE_PLATINUM,
		[ItemGiftData.create(ItemConstants.ITEM_ID.GOLD, 2000000), ItemGiftData.create(ItemConstants.ITEM_ID.GEM, 600)]) as VipUnlockPopup
	await get_tree().create_timer(0.6).timeout
	_check("unlock popup: 2 gifts", unlock != null and unlock.getGiftIcons().size() == 2)
	await _shot("vip_unlock")
	unlock._onPopupClosed()
	await get_tree().create_timer(1.2).timeout
	_check("unlock closed", not is_instance_valid(unlock))
	# the streak popup builds its VIP box in _init (out of the tree): the selected gift stays centred in the panel
	d.setSelectedGiftType(VipConstants.GIFT_GOLD)
	var early := (load(Ccs.VipDailyGiftBox) as PackedScene).instantiate() as Control
	var earlyBox := VipDailyGiftBox.new(early)
	scene.add_child(early)
	early.position = Vector2(320, 500)
	await get_tree().create_timer(0.3).timeout
	var panel: Control = earlyBox.n("_panelGifts")
	var gold: Control = earlyBox.getGiftBox().getGiftNode(VipConstants.GIFT_GOLD)
	var goldX: float = gold.get_global_transform().origin.x
	var panelX: float = panel.get_global_rect().get_center().x
	_check("box built out of the tree: the gift centred", absf(goldX - panelX) <= 2.0)
	await _shot("vip_daily_box_early")
	early.queue_free()
	# the streak popup's VIP box
	var box := VipDailyGiftBox.new(VipDailyGiftBox_holder(scene))
	await get_tree().create_timer(0.3).timeout
	_check("gift box: 3 icons, 3 gift types, claim on", box.getIcons().size() == 3 and box.getGiftBox().getGiftNodes().size() == 3 \
		and box._claimEnabled)
	await _shot("vip_daily_box")
	var claim := OutPacket.new(PacketId.VIP_CLAIM_DAILY_GIFT)
	claim.putByte(1)
	claim.putShort(PacketId.VIP_CLAIM_DAILY_GIFT)
	claim.putByte(0)
	claim.putByte(1)
	claim.putByte(1)
	claim.putInt(ItemConstants.ITEM_ID.GOLD)
	claim.putInt(50000)
	h.onGameMessage(PacketId.VIP_CLAIM_DAILY_GIFT, claim.getData())
	await get_tree().create_timer(0.3).timeout
	_check("claimed: countdown", not d.canClaimDailyGifts() and not box._claimEnabled and box.n("_imgTimeBox").visible)
	# VIP room kick: buy popup counting down
	var bp := VipBuyPopup.showPopup()
	bp.setRoomType(RoomConstants.ROOM_TYPE["VIP_PLATINUM"])
	bp.setExpireState(TimeUtil.now() + 125)
	await get_tree().create_timer(0.6).timeout
	var msg = bp.ui("_txtMessage")
	var msgText: String = msg.text if msg is Label else str(msg.get("_innerString"))
	_check("buy popup: kick countdown", bp.is_processing() and not bp.ui("_imgVip_1").visible 		and msgText.find(VipBuyPopup.getTimeLeftString(125)) >= 0)
	await _shot("vip_buy_kick")
	Net._client = oldClient
	Net._isConnected = oldNet[0]
	Net._loginSuccess = oldNet[1]
	SystemManager.hideProcessing()
	return _fail


var _net: _FakeClient = null


## the connection: keeps the packets sent (never on the wire)
class _FakeClient extends GsnClient:
	var sent: Array = []  # OutPacket (putData done)

	func send(packet: OutPacket) -> void:
		sent.append(packet)

	func poll() -> void:
		pass

	func find(cmdId: int) -> OutPacket:
		for i in range(sent.size() - 1, -1, -1):
			if sent[i].getCmdId() == cmdId:
				return sent[i]
		return null


## the server's SHOP_INFO answer for SHOP_VIP: the VIP shop (same channels / prices as the gold shop, packs typed VIP)
func _answerVipShop() -> void:
	var r := ShopModule.ShopInfoResponse.new()
	r.paymentType = ShopConstant.SHOP_TYPE.SHOP_VIP
	r.defaultChannel = CH.ZLP
	var prices := [50000.0, 100000.0, 200000.0]
	r.listPaymentChannelsInfo = [_channel(CH.ZLP, prices, false, r.paymentType), _channel(CH.ATM, prices, false, r.paymentType),
		_channel(CH.SMS, [50000.0, 100000.0], false, r.paymentType)]
	ShopModule.getInstance().cmdReceiveShopInfo(r)


const CH := ShopConstant.CHANNEL


func _channel(ch: int, prices: Array, gift: bool = false, shopType: int = ShopConstant.SHOP_TYPE.SHOP_GOLD) -> PaymentChannelInfo:
	var c := PaymentChannelInfo.new()
	c.channel = ch
	c.setShopType(shopType)
	for price in prices:
		var p := PaymentPackageInfo.new()
		p.channel = ch
		p.price = price
		p.amount = price * 10
		p.shopType = shopType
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


## the gold shop (ZaloPay default, SMS without the 200k pack) + the first pay offer on ATM
func _seedShop() -> void:
	var prices := [50000.0, 100000.0, 200000.0]
	var channels := [_channel(CH.ZLP, prices), _channel(CH.ATM, prices, true), _channel(CH.SMS, [50000.0, 100000.0])]
	for d: ShopModuleData in [ShopModule.getInstance().shopDataGold, ShopModuleData.getInstance()]:
		d.setListChannelsData(channels.duplicate())
		d.setDefaultChannel(CH.ZLP)
		d.setShopType(ShopConstant.SHOP_TYPE.SHOP_GOLD)
	var fp := OfferFistPayData.getInstance()
	fp._channels = [_channel(CH.ATM, prices, true)]
	fp._beginTime = TimeUtil.now()


static func _hasMarker(popup: VipPopup) -> bool:
	return popup.getTokens().any(func(t): return is_instance_valid(t) \
		and int(t.getImgItem().get_meta(&"itemID", 0)) == Event15Utils.GIFT_BUNDLE_MARKER_ID.OFFER_1ST)


func _channels(np: VipNodePay) -> Array:
	return np.getButtons().map(func(b): return b.getChannel())


func _goToChannel(np: VipNodePay, ch: int) -> void:
	for i in 4:
		if np.getCurrentChannel() == ch:
			return
		if _channels(np).find(ch) < np._index:
			np._onBtnPrevClicked()
		else:
			np._onBtnNextClicked()
		await get_tree().create_timer(0.45).timeout


func _testPay(popup: VipPopup) -> void:
	var np := popup.getNodePay()
	# gold tab (50000): SMS / ZLP / ATM, SMS first
	_check("pay node: 3 channels, SMS first", np.getButtons().size() == 3 and _channels(np)[0] == CH.SMS)
	_check("pay buttons: the gold price, the active note", np.getButtons().all(func(b): return is_equal_approx(b.getPrice(), 50000) \
		and b._txtNote.text == Localization.text("txt_actived")))
	_check("SMS: no first pay token (layout hidden)", np.getCurrentChannel() == CH.SMS and not _hasMarker(popup) \
		and not popup.ui("_layoutItemFromShop").visible)
	await _goToChannel(np, CH.ATM)
	_check("ATM shown -> popup pack = the ATM pack", np.getCurrentChannel() == CH.ATM and popup._pack is PaymentPackageInfo \
		and popup._pack.channel == CH.ATM)
	_check("ATM: the first pay gift token", _hasMarker(popup) and popup.ui("_layoutItemFromShop").visible)
	await _shot("vip_popup_pay_atm")
	# the token amount 12 (x 0.8) above the icon's bottom (Cocos y += 12), inside the bar
	var bar: Rect2 = popup.ui("_layoutItemFromShop").get_global_rect()
	var tk0 = popup.getTokens()[0]
	var amountRect: Rect2 = tk0.getTxtAmount().get_global_rect()
	var iconBottom: float = tk0.getImgItem().get_global_rect().end.y
	_check("token amount inside the bar, 9.6 above the icon bottom", bar.encloses(amountRect) \
		and absf(iconBottom - amountRect.get_center().y - 9.6) < 0.5)
	# a tap on the token: its hint (the gift bundle)
	var tok = popup.getTokens()[0]
	popup._onTokenTouched(tok.getImgItem(), 2)
	await get_tree().create_timer(0.4).timeout
	_check("token tap: the hint", popup._hint.visible and popup._hint.getCurrentItemID() == Event15Utils.GIFT_BUNDLE_MARKER_ID.OFFER_1ST)
	await _shot("vip_popup_token_hint")
	popup.hideHint()
	# pay tap (fake PaymentQuickPayAPI)
	var calls := []
	VipButtonPay.payHook = func(parent, pack, ch): calls.append([parent, pack, ch])
	var btn: VipButtonPay = np.getCurrentButton()
	btn.onTouchEndEvent(btn._btnPay)
	_check("pay tap: onPay(popup, ATM 50000 pack, ATM)", calls.size() == 1 and calls[0][0] == popup \
		and calls[0][1] == btn.getPackData() and is_equal_approx(calls[0][1].price, 50000) and calls[0][2] == CH.ATM)
	_check("the paid pack is the VIP shop's (SHOP_VIP)", calls.size() == 1 and calls[0][1].shopType == ShopConstant.SHOP_TYPE.SHOP_VIP)
	# the real PaymentQuickPayAPI.onPay: the ATM pay request (captured by the fake connection, never sent)
	var hook := VipButtonPay.payHook
	VipButtonPay.payHook = Callable()
	btn.onTouchEndEvent(btn._btnPay)
	var atm = _net.find(PacketId.SHOP_ATM_INFO)
	_check("ATM pay request: SHOP_VIP, 50000, ACB, ATM", atm != null and atm.shopType == ShopConstant.SHOP_TYPE.SHOP_VIP \
		and atm.amount == 50000 and atm.bankCode == "ACB" and atm.channel == CH.ATM)
	if atm:
		print("  SHOP_ATM_INFO bytes ", atm.getData().hex_encode())
	SystemManager.hideProcessing()
	VipButtonPay.payHook = hook
	# the platinum tab (100000) keeps the ATM channel
	popup._onBtnVipClicked(VipConstants.TYPE_PLATINUM)
	await get_tree().create_timer(0.3).timeout
	_check("platinum tab: channel kept, 100000 packs, tokens", np.getCurrentChannel() == CH.ATM \
		and is_equal_approx(np.getCurrentPack().price, 100000) and _hasMarker(popup) \
		and np.getCurrentButton()._txtNote.text.begins_with("30"))
	# the diamond tab (200000): no SMS pack
	popup._onBtnVipClicked(VipConstants.TYPE_DIAMOND)
	await get_tree().create_timer(0.3).timeout
	_check("diamond tab: ZLP / ATM only", np.getButtons().size() == 2 and not _channels(np).has(CH.SMS))
	await _goToChannel(np, CH.ZLP)
	_check("ZLP: no first pay token", np.getCurrentChannel() == CH.ZLP and not _hasMarker(popup))
	calls.clear()
	btn = np.getCurrentButton()
	btn.onTouchEndEvent(btn._btnPay)
	await get_tree().create_timer(0.3).timeout
	# USE_ZLP_CONFIRM on: the confirm popup first (the pay on its yes), off: paid at once
	var confirm := SystemModule.isOn("USE_ZLP_CONFIRM")
	_check("ZLP tap: " + ("confirm first" if confirm else "paid on ZLP"), calls.is_empty() if confirm 		else (calls.size() == 1 and calls[0][2] == CH.ZLP and is_equal_approx(calls[0][1].price, 200000)))
	VipButtonPay.payHook = Callable()
	# the ZLP pay request (what the confirm's yes runs): SHOP_VIP, the diamond VIP price
	PaymentQuickPayAPI.onPay(popup, np.getCurrentPack(), CH.ZLP)
	var zlp = _net.find(PacketId.ZLP_BANNER_BUY)
	_check("ZLP pay request: SHOP_VIP, 200000", zlp != null and zlp.shopType == ShopConstant.SHOP_TYPE.SHOP_VIP \
		and zlp.amount == 200000 and not zlp.isByBanner)
	if zlp:
		print("  ZLP_BANNER_BUY bytes ", zlp.getData().hex_encode())
	SystemManager.hideProcessing()
	popup._onBtnVipClicked(VipConstants.TYPE_GOLD)
	await get_tree().create_timer(0.3).timeout


## a standalone VipDailyGiftBox layout (the streak popup holds the same nested instance)
func VipDailyGiftBox_holder(parent: Control) -> Control:
	var root := (load(Ccs.VipDailyGiftBox) as PackedScene).instantiate() as Control
	parent.add_child(root)
	root.position = Vector2(320, 900)
	return root
