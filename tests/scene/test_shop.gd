## Shop offline: SHOP_INFO (gold shop: ZLP default, ATM with a gift, Zing card, SMS with carrier masks, VietQR,
## Google IAP dropped) -> ShopModuleData; the shop screen (tabs, packs, gold / gems); the Zing tab (card form);
## an SMS pack -> the carrier popup (unsupported carriers dimmed); ZLP promotion -> the discounted price;
## the Offer 1st min gift pack (gift hint with the price);
## SHOP_BUY_INFO -> my gold / gems, "payment successful", the shop closes.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_shop.gd [shot_dir]
extends Node

const CH := ShopConstant.CHANNEL
const ST := ShopConstant.SHOP_TYPE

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


static func _pk(cmd: int) -> OutPacket:
	var p := OutPacket.new(cmd)
	p.putByte(1)
	p.putShort(cmd)
	p.putByte(0)
	return p


static func _putLocalPacks(p: OutPacket, prices: Array, mask: int, gift: bool) -> void:
	p.putByte(prices.size())
	for i in prices.size():
		p.putInt(100 + i)  # idLocalPayment
		p.putDouble(prices[i])
		p.putInt(mask)
		p.putInt(int(prices[i]) * 100)  # amount of gold
		if gift:
			p.putByte(1)
			p.putInt(ItemConstants.ITEM_ID.FREEZE)
			p.putShort(1)
			p.putInt(2)
		else:
			p.putByte(0)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = 782000
	me["level"] = 60
	me["gold"] = 1000
	me["ticket"] = 5
	var sm := ShopModule.getInstance()
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	# carriers: Viettel / Mobifone available, Vinaphone not
	var car := _pk(PacketId.SHOP_CARRIER_INFO)
	car.putByte(3)
	for c in [[ShopConstant.CARRIER.VIETTEL, true], [ShopConstant.CARRIER.MOBIPHONE, true], [ShopConstant.CARRIER.VINAPHONE, false]]:
		car.putInt(c[0])
		car.putBool(c[1])
	_check("carriers handled", sm.onGameMessage(PacketId.SHOP_CARRIER_INFO, car.getData()))
	var prices := [20000.0, 50000.0, 100000.0, 200000.0, 500000.0, 1000000.0]
	var p := _pk(PacketId.SHOP_INFO)
	p.putByte(ST.SHOP_GOLD)
	p.putByte(CH.ZLP)
	p.putByte(6)
	for ch in [CH.ZLP, CH.ATM, CH.ZING, CH.SMS, CH.BANK_TRANSFER]:
		p.putByte(ch)
		p.putInt(10 if ch == CH.ZLP else 0)  # bonus %
		_putLocalPacks(p, prices if ch != CH.SMS else [20000.0, 50000.0], ShopConstant.SHOP_MASK_VIETTEL | ShopConstant.SHOP_MASK_MOBIPHONE if ch == CH.SMS else 7, ch == CH.ATM)
	p.putByte(CH.IAP_GOOGLE)
	p.putInt(0)
	p.putByte(1)
	p.putString("pack_1")
	p.putDouble(22000)
	p.putInt(2000)
	p.putByte(0)
	p.putByte(1)  # location (byte)
	p.putByte(0)  # partner
	p.putInt(1)  # location
	p.putByte(1)
	p.putByte(CH.ATM)
	p.putInt(150)  # token rate x1.5
	var gotInfo := [false]
	sm.cmdSendShopInfo(ST.SHOP_GOLD, func(): gotInfo[0] = true)
	_check("shop info handled", sm.onGameMessage(PacketId.SHOP_INFO, p.getData()) and gotInfo[0])
	var d := ShopModuleData.getInstance()
	_check("5 channels (IAP dropped), default ZaloPay", d.getListChannelsData().size() == 5 and d.getDefaultChannel() == CH.ZLP)
	_check("ATM gift + token rate", d.getChannelInfo(CH.ATM).haveGift() and is_equal_approx(d.getTokenRate(CH.ATM), 1.5))
	_check("min pack >= 60000 = 100000", sm.getMinPackForPrice(ST.SHOP_GOLD, 60000).price == 100000.0)
	# the Offer 1st min price: the cheapest pack with gifts only when a cheaper one has none
	var ci := PaymentChannelInfo.new()
	for pr in [20000.0, 50000.0, 100000.0]:
		var pp := PaymentPackageInfo.new()
		pp.price = pr
		if pr >= 50000.0:
			var g := ShopModuleData.Gift.new()
			g.itemId = ItemConstants.ITEM_ID.FREEZE
			g.amount = 2
			pp.addGift(g)
		ci.addPack(pp)
	ci.initChannelGifts()
	_check("restricted min gift pack = 50k", ci.getRestrictedMinGiftPack() != null and ci.getRestrictedMinGiftPack().price == 50000.0)
	_check("min price gift pack = 50k", ci.getMinPriceGiftPack() != null and ci.getMinPriceGiftPack().price == 50000.0)
	_check("ATM: every pack has gifts -> no min gift pack", d.getChannelInfo(CH.ATM).getRestrictedMinGiftPack() == null)
	_check("ZLP channel logo / sale icons (renamed frames)", ShopConstant.channelToLogo(CH.ZLP) == "icon_ZLP.png" 		and ResMgr.getFrame("icon_ZLP.png") != null and ResMgr.getFrame("zlp_sale_90.png") != null 		and ResMgr.getFrame(ShopConstant.channelToLogo(CH.ATM)) != null and ResMgr.getFrame(ShopConstant.channelToLogo(CH.SMS)) != null)
	var hintPanel := GuiShopTab.PannelGifts.create(ci.getListGifts(), ci.getRestrictedMinGiftPack())
	scene.add_child(hintPanel)
	hintPanel.position = Vector2(320, 300)
	await get_tree().process_frame
	var hintText := (hintPanel.ui("labelHint") as Label).text
	_check("gift hint with the min price", hintText.contains(MeowUtils.formatNumber(50000, 10, true)) 		and hintText != Localization.text("shop_gift_hint").to_upper())
	await _shot("shop_gift_hint_min_price")
	hintPanel.queue_free()
	var view := sm.showShop(0, 0, ST.SHOP_GOLD)
	await get_tree().create_timer(0.8).timeout
	_check("shop screen: 5 tabs, ZaloPay active", view != null and view.getListTabs().size() == 5 and view.getActiveChannel() == CH.ZLP)
	var zlpTab := view.getTabByChannel(CH.ZLP)
	_check("ZaloPay tab: 6 packs", zlpTab.getListPacks().size() == 6)
	_check("gold shown", (view.ui("labelGold") as Label).text == MeowUtils.formatNumber(1000, 9, true))
	await _shot("shop_zalopay")
	view.activeChannel(CH.ZING)
	await get_tree().create_timer(0.5).timeout
	_check("Zing tab: card form", view.getTabByChannel(CH.ZING).guiShopPannelZingCard != null and sm.getPannelZing() != null)
	await _shot("shop_zing")
	view.activeChannel(CH.ATM)
	await get_tree().create_timer(0.5).timeout
	_check("ATM tab: gifts panel", view.getTabByChannel(CH.ATM).guiShopPannelGift != null)
	await _shot("shop_atm")
	view.activeChannel(CH.SMS)
	await get_tree().create_timer(0.4).timeout
	var smsPack: GuiShopPack = view.getTabByChannel(CH.SMS).getListPacks()[0]
	smsPack.onTouchEndEvent()
	await get_tree().create_timer(0.5).timeout
	var sim := scene.get_node_or_null(ChooseSimLayer.POPUP_NAME) as ChooseSimLayer
	_check("SMS pack -> carriers, Vinaphone dimmed", sim != null and (sim.ui("btnVinaphone") as BaseButton).disabled \
		and not (sim.ui("btnViettel") as BaseButton).disabled)
	await _shot("shop_sms_carriers")
	if sim:
		sim.hide_popup()
		await get_tree().create_timer(0.4).timeout
	# ZaloPay promotion: 50000 -> 25000 off (first pay)
	SystemModule.GAME_FUNCTION["USE_EVENT_ZALOPAY"] = true
	var promo := _pk(PacketId.ZLP_PROMOTION)
	promo.putInt(1)
	promo.putInt(50000)
	promo.putInt(25000)
	promo.putInt(0)
	promo.putInt(0)
	promo.putInt(0)
	promo.putInt(int(TimeUtil.now()) + 3600)
	sm.onGameMessage(PacketId.ZLP_PROMOTION, promo.getData())
	view.activeChannel(CH.ZLP)
	await get_tree().create_timer(0.4).timeout
	var p50: GuiShopPack = null
	for pk in view.getTabByChannel(CH.ZLP).getListPacks():
		if pk.price == 50000.0:
			p50 = pk
	_check("ZaloPay discount on 50k", p50 != null and p50.labelPrice.text.begins_with(MeowUtils.formatNumber(25000, 10, true)))
	_check("ZaloPay offer ends", sm.getZlpOfferExpiredTime() > TimeUtil.now())
	await _shot("shop_zalopay_promo")
	# the purchase
	var buy := _pk(PacketId.SHOP_BUY_INFO)
	buy.putShort(CH.ZLP)
	buy.putInt(50000)
	buy.putDouble(6000000)
	buy.putInt(5000000)
	buy.putString("TX1")
	buy.putInt(25)
	buy.putBool(false)
	buy.putByte(1)
	buy.putInt(ItemConstants.ITEM_ID.GOLD)
	buy.putInt(5000000)
	buy.putInt(ST.SHOP_GOLD)
	sm.onGameMessage(PacketId.SHOP_BUY_INFO, buy.getData())
	await get_tree().create_timer(0.8).timeout
	_check("gold / gems updated", float(me["gold"]) == 6000000.0 and int(me["ticket"]) == 25)
	_check("payment successful popup", scene.get_node_or_null("popup_buy_success") != null)
	_check("shop closed", sm.getShopLayer() == null)
	await _shot("shop_buy_success")
	return _fail
