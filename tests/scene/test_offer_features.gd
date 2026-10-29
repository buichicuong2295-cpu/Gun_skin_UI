## Offer features (offline): the Bầu Cua MG02 gold offers (bottom-right icon container above the age rating badge,
## synced on OFFER_INFO, removed on enter), the Lật Cá MG03 offers, the mini-games' offer popup over the whole scene
## (draw z, a pushed tap), the churn icon themes, the lobby's first pay icon (OfferIconPaymentChannel: channel
## logo, opens the channel popup, leaves on a purchase on its channel), the offer popup's nerf arrow (channel rate 0.5)
## and gun skin main item + tooltip, the premium popup's gold <-> gem exchange on the token row.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_offer_features.gd [shot_dir]
extends Node

const CH := ShopConstant.CHANNEL
var _fail := 0
var _shots := ""
var _screen: Control = null


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(file: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(file))


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _putString(b: StreamPeerBuffer, s: String) -> void:
	var u := s.to_utf8_buffer()
	b.put_16(u.size())
	b.put_data(u)


## an OFFER_INFO body: offers = [name, theme, icon theme, items [[id, type, amount]], price, group, id]; SMS rate 0.5
func _packet(type: int, offers: Array) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_u8(1)
	b.put_16(PacketId.OFFER_INFO)
	b.put_u8(0)
	b.put_16(type)
	b.put_double(1000.0)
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
	b.put_u8(1)
	b.put_u8(CH.SMS)
	b.put_32(50)
	b.put_u8(0)
	return b.data_array


func _channel(ch: int, prices: Array, shopType: int, gift: bool = false) -> PaymentChannelInfo:
	var c := PaymentChannelInfo.new()
	c.channel = ch
	c.setShopType(shopType)
	for price in prices:
		var p := PaymentPackageInfo.new()
		p.channel = ch
		p.price = price
		p.amount = price * (10 if shopType == ShopConstant.SHOP_TYPE.SHOP_GOLD else 0.01)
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


## the gold and gem shops with SMS / ATM packs (ATM gold packs with a gift: the first pay channel)
func _seedShop() -> void:
	var G := ShopConstant.SHOP_TYPE.SHOP_GOLD
	var D := ShopConstant.SHOP_TYPE.SHOP_DIAMOND
	var gold := [_channel(CH.SMS, [20000.0, 50000.0, 200000.0, 1000000.0], G), _channel(CH.ATM, [22000.0, 200000.0, 1000000.0], G, true)]
	var gem := [_channel(CH.SMS, [20000.0, 50000.0, 200000.0, 1000000.0], D), _channel(CH.ATM, [22000.0, 200000.0, 1000000.0], D)]
	for d: ShopModuleData in [ShopModule.getInstance().shopDataGold, ShopModuleData.getInstance()]:
		d.setListChannelsData(gold.duplicate())
		d.setDefaultChannel(CH.SMS)
		d.setShopType(G)
	ShopModule.getInstance().shopDataDiamond.setListChannelsData(gem.duplicate())
	ShopModule.getInstance().shopDataDiamond.setDefaultChannel(CH.SMS)
	ShopModule.getInstance().shopDataDiamond.setShopType(D)


func _click() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	return e


## a real tap (press + release pushed through the viewport) at a viewport point
func _tap(p: Vector2) -> void:
	var vp := get_viewport()
	var m := InputEventMouseMotion.new()
	m.position = p
	vp.push_input(m, true)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = p
	vp.push_input(press, true)
	await get_tree().process_frame
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	vp.push_input(release, true)
	await get_tree().process_frame


## the global rect of the icons' pictures + countdowns (the container's rect too)
func _iconsRect(c: OfferIconContainer) -> Rect2:
	var r := Rect2(c.global_position, c.size * c.scale)
	for icon: OfferIcon in c.getIcons():
		for n in [icon._btnOffer, icon._txtTime]:
			if n and (n as Control).is_visible_in_tree():
				r = r.merge((n as Control).get_global_rect())
	return r


## the z_index a canvas item is drawn with (its relative parents' added)
func _drawZ(n: CanvasItem) -> int:
	var z := 0
	var cur: Node = n
	while cur is CanvasItem:
		z += (cur as CanvasItem).z_index
		if not (cur as CanvasItem).z_as_relative:
			break
		cur = cur.get_parent()
	return z


func _maxDrawZ(n: Node, skip: Node) -> int:
	var z := -RenderingServer.CANVAS_ITEM_Z_MAX
	for ch in n.get_children():
		if ch == skip:
			continue
		if ch is CanvasItem and (ch as CanvasItem).is_visible_in_tree():
			z = maxi(z, _drawZ(ch))
		z = maxi(z, _maxDrawZ(ch, skip))
	return z


## tap the offer's icon (pushed click): its popup over the whole mini-game (drawn above every z of the scene, the
## machine / table under it takes no touch); a tap over the exit button closes the popup (its black layer)
func _checkOfferPopup(tag: String, scene: Control, c: OfferIconContainer, machine: Control, btnExit: Control) -> void:
	var icon: OfferIcon = c.getIcons()[0]
	await _tap(icon._btnOffer.get_global_rect().get_center())
	await _wait(0.6)
	var layer := scene.get_node_or_null(OfferManager.POPUP_OFFER + str(icon.getID())) as OfferLayer
	_check(tag + ": the icon's tap opens the offer popup on the scene", layer != null)
	if layer == null:
		return
	_check(tag + ": the offer popup drawn above every z of the scene (" + str(_drawZ(layer)) + " > " + str(_maxDrawZ(scene, layer)) + ")",
		_drawZ(layer) > _maxDrawZ(scene, layer))
	var vp := get_viewport()
	var m := InputEventMouseMotion.new()
	m.position = machine.get_global_rect().get_center() if machine.size != Vector2.ZERO else machine.global_position
	vp.push_input(m, true)
	await get_tree().process_frame
	var h := vp.gui_get_hovered_control()
	_check(tag + ": over the machine the popup takes the touch", h != null and (h == layer or layer.is_ancestor_of(h)))
	await _shot("offer_" + tag.to_lower() + "_popup.png")
	await _tap(btnExit.get_global_rect().get_center())
	await _wait(0.6)
	_check(tag + ": a tap over the exit button closes the popup", not is_instance_valid(layer) or not layer.is_inside_tree()
		or layer._isHiding)


func _offerInfo(type: int, offers: Array) -> void:
	OfferNetworkManager.getInstance().onGameMessage(PacketId.OFFER_INFO, _packet(type, offers))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = 41
	me["userName"] = "Me"
	me["gold"] = 500000.0
	me["ticket"] = 50
	me["level"] = 20
	UserData.currentUserId = 41
	_screen = Control.new()
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	var scene0 := get_tree().current_scene
	get_tree().root.add_child.call_deferred(_screen)
	await get_tree().process_frame
	get_tree().current_scene = _screen
	_seedShop()
	OfferData.getInstance().clearOnLogin()
	await _testBauCua()
	await _testLatCa()
	await _testIcons()
	await _testGunSkinOffer()
	await _testPremiumExchange()
	get_tree().current_scene = scene0
	_screen.queue_free()
	OfferData.getInstance().clearOnLogin()
	ShopModule.getInstance().reset()
	ShopModuleData.getInstance().clearListChannels()
	return _fail


const GOLD_OFFER := ["Bầu Cua", 2, "3", [[-2, 1, 369000.0], [10008, 1, 20.0], [10006, 1, 11.0]], 22000.0, 16, 2001]
const GEM_OFFER := ["Bầu Cua Gem", 2, "4", [[-3, 1, 22.0], [10008, 1, 20.0]], 22000.0, 32, 2002]


func _testBauCua() -> void:
	BCModule.getInstance().getData().setMode(BCUtils.BC_MODE.GOLD)
	_offerInfo(OfferConstant.TYPE.MG02_GOLD, [GOLD_OFFER])
	_offerInfo(OfferConstant.TYPE.MG02_GEM, [GEM_OFFER])
	var scene := BCScene.new()
	_screen.add_child(scene)
	await _wait(0.6)
	var c: OfferIconContainer = scene._offerIconContainer
	_check("BC: the gold offer's icon (theme 3)", c != null and c.getNIcons() == 1 and c.getIcons()[0]._theme == 3)
	_check("BC: curr type MG02_GOLD", OfferData.getInstance().getCurrType() == OfferConstant.TYPE.MG02_GOLD)
	var win := GameUtils.getWinSize(scene)
	var r := Rect2(c.global_position, c.size * c.scale)
	var rating := scene.imgRating.get_global_rect()
	_check("BC: bottom right (15 from the right), 6 above the age rating badge", absf(r.end.x - (win.x - 15)) < 1
		and absf(r.end.y - (rating.position.y - 6)) < 1 and rating.size.y > 0)
	_check("BC: the icons clear of the rating badge", not _iconsRect(c).intersects(rating))
	await _shot("offer_bc_gold.png")
	_offerInfo(OfferConstant.TYPE.MG02_GOLD, [GOLD_OFFER, ["Bầu Cua 2", 2, "1", [[-2, 1, 100000.0]], 50000.0, 64, 2003]])
	await _wait(0.4)
	var gap := rating.position.y - _iconsRect(c).end.y
	_check("BC: OFFER_INFO MG02_GOLD -> 2 icons, still just above the rating badge (" + str(gap) + ")", c.getNIcons() == 2
		and gap > 0 and gap < 6)
	_offerInfo(OfferConstant.TYPE.MG02_GEM, [GEM_OFFER, GEM_OFFER])
	await _wait(0.1)
	_check("BC: OFFER_INFO of the gem type: not shown in gold mode", c.getNIcons() == 2)
	await _shot("offer_bc_gold_2.png")
	scene.imgRating.visible = false
	scene._layoutOffer()
	_check("BC: rating hidden -> 10 from the bottom", absf((c.global_position.y + c.size.y * c.scale.y) - (win.y - 10)) < 1)
	scene.imgRating.visible = true
	scene._layoutOffer()
	await _checkOfferPopup("BC", scene, c, scene.guiBCDealer, scene.btnExit)
	_check("BC: the tap over the exit button did not reach it", not scene.has_node("popup_quit"))
	await _shot("offer_bc_popup_closed.png")
	scene.queue_free()
	await _wait(0.2)
	_check("BC: delegate removed", not OfferNetworkManager.getInstance()._delegates.has(scene))
	BCModule.getInstance().sendMG2EnterRequest(BCUtils.BC_MODE.GOLD)
	_check("BC: enter removes the MG02 offers", OfferData.getInstance().getOffersByType(OfferConstant.TYPE.MG02_GOLD).is_empty()
		and OfferData.getInstance().getOffersByType(OfferConstant.TYPE.MG02_GEM).is_empty())
	await _testBauCuaSandboxGold()


## the OFFER_INFO MG02_GOLD the sandbox sent (user 137, gold 3000) right after MINIGAME2_ENTER_NEW, before BCScene
## exists: "Siêu Hải Tặc" (icon 6, 500k, group 16) + "Trùm Gắp Thú" (offer 8104, icon 3, 50k, group 2). The server
## only sends it while gold < 5,000 (dataOffer cond 60081), the gem one (8103) while gems < 5 (60061)
const SANDBOX_GOLD_OFFER_INFO := "01051500000341dab7842ee29fbe0200115369c3aa752048e1baa3692054e1bab76341dab78769739581040001" \
	+ "3606fffffffe000000014164ca4400000000000027120000000140340000000000000000271100000001403e000000000000000027100000" \
	+ "0001403e00000000000000002759000000013ff0000000000000fffffffc0000000140c3560000000000411e84800000000000000000001000" \
	+ "0003ef00043933303500105472c3b96d2047e1baaf70205468c3ba41dab785f0e2b0210200013302fffffffe00000001413b773f00000000" \
	+ "0000000300000001405900000000000040e86a00000000000000000000020000041a00043831303401010000003201000000200100000001"


func _testBauCuaSandboxGold() -> void:
	BCModule.getInstance().getData().setMode(BCUtils.BC_MODE.GOLD)
	OfferNetworkManager.getInstance().onGameMessage(PacketId.OFFER_INFO, SANDBOX_GOLD_OFFER_INFO.hex_decode())
	var offers := OfferData.getInstance().getOffersByType(OfferConstant.TYPE.MG02_GOLD)
	_check("BC sandbox: OFFER_INFO MG02_GOLD -> offers 3000 / 3001", offers.map(func(o): return o.getID()) == [3000, 3001]
		and offers[1].getName() == "Trùm Gắp Thú" and offers[1].getPrice() == 50000.0 and not offers[1].isExpired())
	var scene := BCScene.new()
	_screen.add_child(scene)
	await _wait(0.6)
	var c: OfferIconContainer = scene._offerIconContainer
	_check("BC sandbox: gold mode shows both icons (themes 6, 3)", c.getNIcons() == 2
		and c.getIcons().map(func(i): return i._theme) == [6, 3])
	await _shot("offer_bc_sandbox_gold.png")
	scene.queue_free()
	await _wait(0.2)
	BCModule.getInstance().getData().setMode(BCUtils.BC_MODE.GEM)
	scene = BCScene.new()
	_screen.add_child(scene)
	await _wait(0.3)
	_check("BC sandbox: gem mode does not show the gold offers", scene._offerIconContainer.getNIcons() == 0)
	scene.queue_free()
	await _wait(0.2)
	OfferData.getInstance().removeOffersByType(OfferConstant.TYPE.MG02_GOLD)
	BCModule.getInstance().getData().setMode(BCUtils.BC_MODE.GOLD)


func _testLatCa() -> void:
	_offerInfo(OfferConstant.TYPE.MG03, [["Lật Cá", 2, "5", [[-2, 1, 369000.0], [10008, 1, 20.0]], 22000.0, 16, 3001]])
	var scene := LatCaScene.new()
	_screen.add_child(scene)
	await _wait(0.6)
	var c: OfferIconContainer = scene._offerIconContainer
	_check("LatCa: the MG03 offer's icon", c != null and c.getNIcons() == 1)
	_check("LatCa: curr type MG03", OfferData.getInstance().getCurrType() == OfferConstant.TYPE.MG03)
	var win := GameUtils.getWinSize(scene)
	_check("LatCa: bottom right", c != null and absf(c.global_position.x + c.size.x * c.scale.x - (win.x - 15)) < 1)
	var rating := (scene.ui("imgRating") as Control).get_global_rect()
	_check("LatCa: the rating badge top right: the icons 10 from the bottom, clear of it", rating.size.y > 0
		and absf(c.global_position.y + c.size.y * c.scale.y - (win.y - 10)) < 1 and not _iconsRect(c).intersects(rating))
	await _shot("offer_latca.png")
	await _checkOfferPopup("LatCa", scene, c, scene._root(), scene.btnExit)
	_check("LatCa: the tap over the exit button did not reach it", not scene.has_node("popup_quit")
		and not get_tree().current_scene.has_node("popup_quit"))
	scene.queue_free()
	await _wait(0.2)
	LatCaModule.getInstance().sendMG3EnterRequest()
	_check("LatCa: enter removes the MG03 offers", OfferData.getInstance().getOffersByType(OfferConstant.TYPE.MG03).is_empty())


func _testIcons() -> void:
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(screen)
	var frames := {13: "offer_icon_011.png", 14: "offer_icon_013.png", 15: "offer_icon_010.png", 16: "offer_icon_012.png",
		17: "offer_icon_014.png"}
	var x := 70.0
	var ok := true
	for theme in frames:
		var icon := OfferIcon.create(theme)
		icon.setEXP(Time.get_unix_time_from_system() + 600)
		screen.add_child(icon)
		icon.position = Vector2(x, 120)
		x += 100
		ok = ok and icon._btnOffer.texture_normal == ResMgr.getFrame(frames[theme])
	_check("churn themes 13..17: their pictures", ok)
	# the first pay icon (ATM: the gold channel with gifts)
	var atm: PaymentChannelInfo = ShopModule.getInstance().shopDataGold.getChannelInfo(CH.ATM)
	var pc := OfferIcon.createPaymentChannel(atm, 3000)
	pc.setEXP(TimeUtil.now() + 3000)
	pc.setBaseScale(0.9)
	screen.add_child(pc)
	pc.position = Vector2(120, 260)
	await _wait(0.5)
	var logo := pc._btnOffer.get_node_or_null("_iconChannel") as TextureRect
	_check("first pay icon: icon_1stPayChannel + the ATM logo, no lights", pc._btnOffer.texture_normal == ResMgr.getFrame("icon_1stPayChannel.png")
		and logo != null and logo.texture == ResMgr.getFrame(ShopConstant.channelToLogo(CH.ATM))
		and not (pc.ui("_imgLight0") as Control).visible and pc._txtTime.visible)
	await _shot("offer_icons_churn_first_pay.png")
	pc._onClicked()
	await _wait(0.8)
	var popup := PopupManager.getParentForPopup().get_node_or_null(OfferLayerPaymentChannel.NODE_NAME + str(CH.ATM))
	_check("first pay icon tap: the ATM first pay popup", popup is OfferLayerPaymentChannel)
	if popup:
		popup.queue_free()
	EventBus.dispatchCustomEvent(ShopModule.EVENT_PAY_SUCCESS, CH.SMS)
	await _wait(0.4)
	_check("a purchase on SMS: the icon stays", is_instance_valid(pc) and not pc.isHiding())
	EventBus.dispatchCustomEvent(ShopModule.EVENT_PAY_SUCCESS, CH.ATM)
	await _wait(0.5)
	_check("a purchase on ATM: the icon leaves", not is_instance_valid(pc))
	screen.queue_free()
	await _wait(0.1)


func _testGunSkinOffer() -> void:
	var im := ItemsManager.getInstance()
	var guns := im.getItemsConfigByCategories([ItemConstants.CATEGORY.GUN_SKIN]).filter(func(c): return GunSkin.has(c.getId()))
	_check("a gun skin config", guns.size() > 0)
	if guns.is_empty():
		return
	var gunId: int = guns[0].getId()
	_offerInfo(OfferConstant.TYPE.MAIN_MENU, [["Gun", 2, "1", [[gunId, 1, 7.0], [10008, 1, 20.0], [-3, 1, 22.0], [10006, 1, 11.0]],
		50000.0, 16, 4001]])
	var offer: Offer = OfferData.getInstance().getOffersByType(OfferConstant.TYPE.MAIN_MENU)[0]
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(screen)
	var layer = OfferManager.getInstance().showOffer(offer.getID(), screen)
	await _wait(0.9)
	_check("gun offer popup", layer is OfferLayer)
	if not layer is OfferLayer:
		return
	var box: Control = layer.ui("_imgItemContainer")
	var gun := box.get_node_or_null("_gunSkinContainer") as Control
	_check("gun skin main item: the spine + the amount, box 310 high", gun != null and gun.get_node_or_null("_gunSkin") is GunSkin
		and absf(box.size.y - 310) < 1 and layer._mainItem == null)
	_check("SMS (rate 0.5) shown: nerfed, the red arrow", layer._pack and layer._pack.channel == CH.SMS and layer._isNerf
		and (layer.ui("_imgBonusBg") as Control).get_node_or_null("arrow") != null)
	await _wait(0.15)
	await _shot("offer_gun_skin_nerf.png")
	gun.gui_input.emit(_click())  # the gun's tap: showItemToolTip
	await _wait(0.4)
	var hint: Control = layer.ui("_imgItemHint")
	_check("tooltip: the gun's name", hint.visible and (layer.ui("_labelItemName") as Label).text == guns[0].getName())
	await _shot("offer_gun_skin_tooltip.png")
	await _wait(2.2)
	_check("tooltip hidden after 2 s", not hint.visible or hint.scale.x < 0.05)
	layer._nodePay._onBtnNextClicked()
	await _wait(0.6)
	_check("ATM (rate 1): the green arrow, not nerfed", layer._pack.channel != CH.SMS and not layer._isNerf
		and (layer.ui("_imgBonusBg") as Control).get_node_or_null("arrow") != null)
	layer.hide_popup()
	await _wait(0.5)
	screen.queue_free()


func _testPremiumExchange() -> void:
	OfferData.getInstance().removeOffersByType(OfferConstant.TYPE.MAIN_MENU)
	_offerInfo(OfferConstant.TYPE.MAIN_MENU, [
		["Ngọc Ngà Châu Báu", 21, "21", [[-3, 1, 39000.0], [10006, 1, 550.0], [10001, 1, 60.0]], 1000000.0, 512, 1329],
		["Ngọc Ngà Châu Báu", 21, "21", [[-2, 1, 4000000.0], [10006, 1, 50.0], [10005, 1, 50.0]], 200000.0, 512, 1500]])
	var premium: Offer = null
	for o in OfferData.getInstance().getOffersByType(OfferConstant.TYPE.MAIN_MENU):
		if o is Offer.Premium:
			premium = o
	_check("premium offer", premium != null)
	if premium == null:
		return
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(screen)
	var pl = OfferManager.getInstance().showOffer(premium.getID(), screen)
	await _wait(0.9)
	_check("premium popup", pl is OfferPremiumLayer)
	if not pl is OfferPremiumLayer:
		return
	pl.setPayChannel(CH.SMS)
	var p2: Control = pl._panels[1]
	var banner: Control = p2.get_node("_imgItemContainer/_imgTokenBanner")
	var cells := banner.get_children().filter(func(c): return c is ItemCell and not c.is_queued_for_deletion())
	var first: ItemCell = cells[0] if cells.size() > 0 else null
	var btn := first._pnlBackground.get_node_or_null("_exchangeBtn") as TextureButton if first else null
	_check("panel 2 (gold): the gold token with the change arrow", first != null and first.getID() == ItemConstants.ITEM_ID.GOLD
		and btn != null and btn.visible)
	if btn == null:
		return
	btn.pressed.emit()
	await _wait(0.6)
	_check("the exchange popup: gold / gem options", pl._changeRewardPopup != null and pl._changeRewardPopup.visible)
	await _shot("offer_premium_exchange.png")
	pl._onChangeReward(1, ItemConstants.ITEM_ID.GEM, null)
	await _wait(0.4)
	cells = banner.get_children().filter(func(c): return c is ItemCell and not c.is_queued_for_deletion())
	_check("gem chosen: the panel's pack from the gem shop, the gem token", pl._shopTypeOf(pl._offers[1]) == ShopConstant.SHOP_TYPE.SHOP_DIAMOND
		and cells.size() > 0 and cells[0].getID() == ItemConstants.ITEM_ID.GEM
		and (p2.get_meta(&"pack") as PaymentPackageInfo).shopType == ShopConstant.SHOP_TYPE.SHOP_DIAMOND)
	await _shot("offer_premium_gem.png")
	pl.hide_popup()
	await _wait(0.5)
	screen.queue_free()
