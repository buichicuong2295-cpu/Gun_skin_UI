## Offer coupons UI (offline, seeded coupon data): a coupon reward waits for the inventory, then the offer icons get
## their badge (+100%) and the receive popup shows (1 day, the description); claim -> a wand trail flies to each icon;
## the offer popup shows the coupon icon (countdown, tooltip) and its gold / gems with the bonus, the wands fly to them
## and they turn green; the premium popup's two panels; the daily quest reward item; the inventory description;
## a purchase with the coupon gone removes the badges.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_offer_coupon.gd [shot_dir]
extends Node

const COUPON_ID := ItemConstants.ITEM_ID.OFFER_COUPON_01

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


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


## an OFFER_INFO body like test_offer's: the pirate offer (gold main item, gems in the bonus row) + the premium pair
func _packet(type: int) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_u8(1)
	b.put_16(PacketId.OFFER_INFO)
	b.put_u8(0)
	b.put_16(type)
	b.put_double(1000.0)
	var offers := [
		["Siêu Hải Tặc", 4, "6", [[-2, 1, 369000.0], [10008, 1, 20.0], [-3, 1, 22.0], [10006, 1, 11.0]], 22000.0, 16, 1003],
		["Ngọc Ngà Châu Báu", 21, "21", [[-3, 1, 39000.0], [10006, 1, 550.0], [-2, 1, 60000.0]], 1000000.0, 512, 1329],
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
	b.put_u8(0)  # channel rates: none (rate 1)
	b.put_u8(0)  # ignore channels
	return b.data_array


func _putString(b: StreamPeerBuffer, s: String) -> void:
	var u := s.to_utf8_buffer()
	b.put_16(u.size())
	b.put_data(u)


func _seedShop() -> void:
	var c := PaymentChannelInfo.new()
	c.channel = ShopConstant.CHANNEL.ZALOPAY
	c.setShopType(ShopConstant.SHOP_TYPE.SHOP_GOLD)
	for price in [20000.0, 50000.0, 200000.0, 1000000.0]:  # + the premium offers' prices (their token rows)
		var p := PaymentPackageInfo.new()
		p.channel = c.channel
		p.price = price
		p.amount = price * 10
		p.shopType = ShopConstant.SHOP_TYPE.SHOP_GOLD
		c.addPack(p)
	c.initChannelGifts()
	c.sortPackByPrice()
	for d: ShopModuleData in [ShopModule.getInstance().shopDataGold, ShopModuleData.getInstance()]:
		d.setListChannelsData([c])
		d.setDefaultChannel(c.channel)
		d.setShopType(ShopConstant.SHOP_TYPE.SHOP_GOLD)


func _trails(parent: Node) -> int:
	return parent.get_children().filter(func(n): return n is OfferCouponTrail and not n.is_queued_for_deletion()).size()


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child.call_deferred(screen)
	await get_tree().process_frame
	get_tree().current_scene = screen
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.25, 0.4)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(bg)

	# the coupon kind's percent (ResponseItemsConsts: val1 = 100, extra 3 = max count 5)
	LobbyModule.getInstance()._inventoryItemsMap[COUPON_ID] = {"itemId": COUPON_ID, "val1": 100.0,
		"extraValues": [100.0, 0.0, 0.0, 5.0]}
	_seedShop()
	var om := OfferManager.getInstance()
	om.clearOnLogin()
	OfferData.getInstance().clearOnLogin()
	OfferNetworkManager.getInstance().onGameMessage(PacketId.OFFER_INFO, _packet(OfferConstant.TYPE.MAIN_MENU))

	var c := OfferIconContainer.new()
	screen.add_child(c)
	c.position = Vector2(80, 260)
	c.setIcons(om.createIcons([OfferConstant.TYPE.MAIN_MENU], false, 1.1, screen))
	await _wait(0.4)
	var icons: Array = c.getIcons()
	_check("2 icons, listed in OfferManager", icons.size() == 2 and om.getAllOfferIcons().size() == 2)
	_check("no coupon: no badge", icons.all(func(i): return i.getCouponBadge() == null))

	# a quest reward: no coupon known yet -> waits for the inventory
	var key := om._receivePopupKey()
	if UserData._store().has_section_key(UserData.SECTION, key):
		UserData._store().erase_section_key(UserData.SECTION, key)
	om.onReceiveOfferCoupon(COUPON_ID, 1)
	_check("waiting for the inventory", om._waitingCheckCouponType == OfferConstant.OFFER_COUPON.WAITING_TYPE.RECEIVE)
	var now := TimeUtil.now()
	om.setOfferCouponsFromProto([{"itemId": COUPON_ID, "expiredSec": [now + 86400.0, now + 2 * 86400.0]}])
	_check("inventory -> wait over", om._waitingCheckCouponType == null)
	var badge: OfferCouponBadge = icons[0].getCouponBadge()
	_check("badges +100% on both icons", badge != null and icons[1].getCouponBadge() != null
		and (badge.ui("_txtBonusPercent") as Label).text == "+100%" and (badge.ui("_txtBonusPercent2") as Label).text == "+100%")
	_check("badge top right of the icon (0.8)", badge != null and badge.position == Vector2(26, -18)
		and is_equal_approx(badge.scale.x, 0.8))
	var popup := screen.get_node_or_null(OfferCouponReceivePopup.POPUP_NAME) as OfferCouponReceivePopup
	_check("receive popup shown (first time)", popup != null and UserData.getBoolFromKey(key))
	if popup:
		var desc = popup.ui("_txtDescription")
		_check("popup: 1 day, the description with 100%", (popup.ui("_txtTime") as Label).text
			== "1 " + Localization.text("TXT_DAY").to_lower() and desc is HtmlText
			and (desc as HtmlText).getPlainString().contains("100%"))
		_check("popup: title localized", (popup.ui("_txtTitle") as Label).text == Localization.text("txt_congrat").to_upper())
		await _wait(0.6)
		await _shot("coupon_receive_popup.png")
		popup.hide_popup()
		var claimed := popup.isClaimed()
		await _wait(0.25)
		_check("claim -> a trail to each icon", claimed and _trails(screen) == 2)
		await _shot("coupon_trail.png")
		await _wait(0.6)
		_check("trails done", _trails(screen) == 0)

	# the second time: no popup, the wands fly from the centre
	om.onReceiveOfferCoupon(COUPON_ID, 1)
	_check("second coupon: no popup, trails", screen.get_node_or_null(OfferCouponReceivePopup.POPUP_NAME) == null
		and _trails(screen) == 2)
	await _wait(0.8)
	await _shot("coupon_badges.png")

	# the offer popup: the coupon icon, the gold / gems with +100 %
	icons[0]._onClicked()
	await _wait(0.4)
	var pirate: Offer = OfferData.getInstance().getOffer(Offer.createID(1, 0))
	var layer := screen.get_node_or_null(OfferManager.POPUP_OFFER + str(pirate.getID())) as OfferLayer
	_check("pirate popup", layer != null)
	if layer:
		var ci := layer.getCouponIcon()
		_check("coupon icon on _nodeCoupon: +100%, countdown", ci != null and ci.get_parent() == layer.ui("_nodeCoupon")
			and (ci.ui("_txtPercent") as Label).text == "+100%" and (ci.ui("_txtTimeLeft") as Label).visible
			and (ci.ui("_txtTimeLeft") as Label).text != "")
		var main := layer._mainItem
		_check("main gold x2 (rate 1 + 100 %)", main != null and is_equal_approx(float(main.get_meta(&"amountValue", 0)), 738000))
		var gem: Control = null
		var other: Control = null
		for w: Control in layer._bonusItems:
			if w.get_meta(&"itemId") == ItemConstants.ITEM_ID.GEM:
				gem = w
			elif other == null:
				other = w
		_check("bonus gems x2, other items as they are", gem != null and is_equal_approx(float(gem.get_meta(&"amountValue", 0)), 44)
			and other != null and is_equal_approx(float(other.get_meta(&"amountValue", 0)), float(other.get_meta(&"originalAmount"))))
		await _wait(0.35)
		_check("first time: wands fly to the gold and the gems", _trails(layer) == 2)
		await _shot("coupon_offer_trail.png")
		await _wait(1.2)
		var gemTxt := gem.get_node("txtAmount") as Label if gem else null
		_check("amounts green after the trail", gemTxt != null and gemTxt.text == "x44"
			and Utility._settings(gemTxt).font_color.is_equal_approx(Color(OfferConstant.OFFER_COUPON.TEXT_COLOR))
			and main.getString() == "x738,000")
		_check("trail done for the session", om.isCouponTrailAnimated())
		ci._onClicked()
		await _wait(0.4)
		var tipTxt = ci.ui("_txtDescription")
		_check("tooltip: the description", ci.isTooltipShown() and (ci.ui("_tooltip") as Control).visible and tipTxt is HtmlText
			and (tipTxt as HtmlText).getPlainString().contains("100%"))
		await _shot("coupon_offer_popup.png")
		layer.hide_popup()
		await _wait(0.5)

	# the premium popup: a coupon icon on each panel, its gold / gems with +100 %
	icons[1]._onClicked()
	await _wait(1.2)
	var prem: OfferPremiumLayer = null
	for n in screen.get_children():
		if n is OfferPremiumLayer:
			prem = n
	_check("premium popup", prem != null)
	if prem:
		_check("coupon icon on both panels", prem.getCouponIcon(prem._panels[0]) != null and prem.getCouponIcon(prem._panels[1]) != null)
		var mainPrem := prem._panels[0].get_node("_imgItemContainer/_mainItem") as TextWithIcon
		_check("premium main gems x2, green at once (trail done)", mainPrem != null
			and is_equal_approx(float(mainPrem.get_meta(&"amountValue", 0)), 78000) and mainPrem.getString() == "x78,000")
		await _shot("coupon_premium.png")
		prem.hide_popup()
		await _wait(0.5)

	# inventory description: the percent, the running coupons, the max count
	var invDesc := InventoryUtils.getHtmlDescription(ItemsManager.getInstance().getItemConfig(COUPON_ID))
	_check("inventory description: 100%, 2 coupons, max 5", invDesc.contains("100%")
		and invDesc.contains(Localization.text("txt_offer_coupon") + " 2:") and invDesc.contains("5"))

	# daily quest reward: the wand item, its duration
	var row := QuestItemWidget.new()
	screen.add_child(row)
	row.position = Vector2(320, 900)
	row.setListItems([{"id": COUPON_ID, "amount": 2}])
	var slot: Control = row.listImageReward[0]
	var cr := slot.get_node_or_null("couponReward") as OfferCouponRewardItem
	_check("quest reward: coupon item +100%, base hidden, duration", cr != null and cr.visible
		and (cr.ui("_txtPercent") as Label).text == "+100%" and not (row.listImageRewardBase[0] as Control).visible
		and (row.listLabelReward[0] as Label).text == om.formatCouponDuration(2))
	await _wait(0.2)
	await _shot("coupon_quest_reward.png")
	row.queue_free()

	# a purchase used the coupons: the badges go when the inventory comes
	om.onShopBuySuccess()
	om.setOfferCouponsFromProto([])
	_check("no coupon left: badges removed", icons.all(func(i): return i.getCouponBadge() == null))

	if UserData._store().has_section_key(UserData.SECTION, key):
		UserData._store().erase_section_key(UserData.SECTION, key)
	om.clearOnLogin()
	return _fail
