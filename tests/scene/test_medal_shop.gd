## Medal shop offline: fake MEDAL_SHOP_INFO_NEW (items + a hot deal) -> MedalShopUI tabs (rows of 3, lock, hot deal),
## buy popup (amount, total, not enough), MEDAL_SHOP_BUY_ITEM success / failure.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_medal_shop.gd [shot_dir]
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


static func _packet(cmd: int) -> OutPacket:
	var p := OutPacket.new(cmd)
	p.putByte(1)
	p.putShort(cmd)
	p.putByte(0)
	return p


func _send(p: OutPacket) -> bool:
	var data := p.getData()
	return MedalShopModule.getInstance().onGameMessage(InPacket.new(data).getCmdId(), data)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var ID := ItemConstants.ITEM_ID
	var im := ItemsManager.getInstance()
	var info := LobbyModule.getInstance().getMyUserInfo()
	info["gold"] = 1000000.0
	info["ticket"] = 50.0
	info["medal"] = 300.0
	info["level"] = 20
	var wings := im.getItemsConfigByCategories([ItemConstants.CATEGORY.WING]).filter(func(c): return Wings.has(c.getId()))
	var guns := im.getItemsConfigByCategories([ItemConstants.CATEGORY.GUN_SKIN]).filter(func(c): return GunSkin.has(c.getId()))
	var fish := im.getItemsConfigByCategories([ItemConstants.CATEGORY.FISH_SKIN]).filter(func(c): return not c.isSkinDefault())
	var now := int(SystemModule.getInstance().getTimeServer() / 1000.0)
	# [shopId, itemId, price, unit, level, amount, cooldown, promotionEnd]
	var rows := [[30002, ID.TRACKER, 20, ID.MEDAL, 1, 5, 0, 0],
		[30001, ID.FREEZE, 5000, ID.GOLD, 1, 1, 0, now + 86400],
		[30003, ID.SPEED_UP, 10, ID.GEM, 50, 1, 0, 0],
		[30008, ID.SHIELD, 0, ID.MEDAL, 1, 2, 3600, 0]]
	if wings.size() > 0:
		rows.append([30004, wings[0].getId(), 500, ID.MEDAL, 10, 14, 0, 0])
	if guns.size() > 0:
		rows.append([30009, guns[0].getId(), 300, ID.GEM, 5, 14, 0, 0])
	if fish.size() > 0:
		rows.append([30012, fish[0].getId(), 100, ID.MEDAL, 1, 14, 0, 0])
	var p := _packet(PacketId.MEDAL_SHOP_INFO_NEW)
	p.putShort(rows.size())
	for r in rows:
		for v in r:
			p.putInt(v)
	p.putByte(1)  # hot deal on the tracker
	p.putInt(ID.TRACKER)
	p.putInt(10)
	p.putInt(4)
	p.putByte(50)
	p.putInt(now + 3600)
	p.putInt(10)
	_check("MEDAL_SHOP_INFO_NEW handled", _send(p))
	var data := MedalShopData.getInstance()
	_check("items parsed", data.getListItems().size() == rows.size())
	_check("shop id -> item id", data.shopId2ItemId(30002) == ID.TRACKER)
	_check("hot deal", data.getItemHotDeal(ID.TRACKER) != null and data.getItem(30002).isHotDeal())
	if wings.size() > 0:
		_check("time item: life time days = amount / 2", data.getItem(30004).getLifeTime() == 7 and data.getItem(30004).getAmount() == 1)

	# daily: DAILY_REWARD_GET (online gold ready, one clam opening)
	var dp := _packet(PacketId.DAILY_REWARD_GET)
	dp.putByte(0)  # daily gifts
	dp.putByte(0)  # reset dates
	dp.putInt(2000)  # online gold
	dp.putInt(now - 10)  # claim time (ready)
	dp.putByte(2)
	for c in [[9001, 2, now + 600, 3600], [9002, 1, 0, 7200]]:
		dp.putInt(c[0])
		dp.putByte(c[1])
		dp.putInt(c[2])
		dp.putInt(c[3])
	dp.putInt(5)  # clam user level
	dp.putByte(0)  # clam rewards
	dp.putDouble(3)
	dp.putInt(0)
	_check("DAILY_REWARD_GET handled", DailyModule.getInstance().onGameMessage(PacketId.DAILY_REWARD_GET, dp.getData()))
	var dd := DailyModuleData.getInstance()
	_check("online reward ready", dd.getDailyOnlineReward() != null and dd.getDailyOnlineReward().canClaim() and dd.getDailyOnlineReward().getGold() == 2000)
	_check("clam opening / disabled", dd.getClamInfoList().size() == 2 and dd.getClamInfoList()[0].getState() == DailyModuleData.CLAM_OPENING 		and dd.getClamInfoList()[1].getState() == DailyModuleData.CLAM_DISABLE and dd.getClamToShow().getId() == 9001)

	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var shop := MedalShopModule.getInstance().showMedalShop(-1, MedalShopData.Tab.ITEMS)
	await get_tree().create_timer(1.0).timeout
	_check("shop shown", shop != null and MedalShopUI.getCurrent() == shop)
	if shop == null:
		return _fail
	var tab := shop._itemsTab
	_check("items tab: freemode + shield + free gift", tab._items.size() == 5)
	var gift := tab.getItemById(ItemConstants.ITEM_ID.ONLINE_REWARD)
	_check("free gift: FREE, red dot", gift != null and gift.hasRedDot() and gift._price == 0)
	_check("hot deal item first", tab._items[0].getId() == 30002 and tab._items[0]._hotDeal != null)
	# claim the free gift: DAILY_ONLINE_CLAIM -> next claim in 1 h, gold flies to the frame
	var oc := _packet(PacketId.DAILY_ONLINE_CLAIM)
	oc.putByte(1)
	oc.putDouble(1002000)
	oc.putInt(2500)
	oc.putInt(now + 3600)
	DailyModule.getInstance().onGameMessage(PacketId.DAILY_ONLINE_CLAIM, oc.getData())
	await get_tree().create_timer(0.3).timeout
	# the gold flies above the items (Godot z_index: tab 1 + item parts up to 2)
	var coins := shop.find_children("*", "Sprite2D", false, false)  # collect_item (siblings get @Sprite2D@ names)
	_check("online gold flies above the items", coins.size() > 0 and coins.all(func(c): return c.z_index > 3))
	await _shot("medal_shop_online_gold")
	_check("free gift claimed: countdown, no red dot", not gift.hasRedDot() and gift.ui("_textCountdown").visible and info["gold"] == 1002000)
	var speed := tab.getItemById(30003)
	_check("level 50 item locked", speed and speed.isLocked() and speed.ui("_nodeLock").visible)
	var shield := tab.getItemById(30008)
	_check("cooldown shown", shield and shield.ui("_textCountdown").visible)
	await _shot("medal_shop_items")
	shop.activeTab(MedalShopData.Tab.EQUIPMENT)
	await get_tree().create_timer(0.6).timeout
	_check("equipment tab", shop._equipmentsTab.visible and shop._equipmentsTab._items.size() == (1 if wings.size() > 0 else 0) + (1 if guns.size() > 0 else 0))
	if guns.size() > 0:
		var gunItem = shop._equipmentsTab.getItemById(30009) if shop._equipmentsTab.has_method("getItemById") else null
		_check("gun skin item: spine preview", gunItem != null and gunItem.find_children("_gunSkin", "GunSkin", true, false).size() == 1)
	await _shot("medal_shop_equipment")
	shop.activeTab(MedalShopData.Tab.ITEMS)
	await get_tree().create_timer(0.3).timeout

	# buy popup (freeze, 5000 gold)
	tab.getItemById(30001)._onBtnItemClicked()
	await get_tree().create_timer(0.6).timeout
	var popup := shop.get_node_or_null("MedalShopBuyPopup") as MedalShopBuyPopup
	_check("buy popup", popup != null)
	if popup:
		popup.onBtnIncreaseClicked()
		popup.onBtnIncreaseClicked()
		_check("amount 3, total 15000", popup.getValueEditBox() == 3 and popup._txtPrice.getString() == MeowUtils.formatNumber(15000, 7, true))
		_check("max by gold = 200", popup.getMaxAmountCanBuy() == 200)
		await _shot("medal_shop_buy_popup")
	# buy success
	var b := _packet(PacketId.MEDAL_SHOP_BUY_ITEM)
	b.putByte(MedalShopData.BUY_SUCCESS)
	b.putDouble(300)
	b.putInt(30001)
	b.putDouble(50)
	b.putDouble(985000)
	b.putInt(3)
	var before := im.getItemAmount(ID.FREEZE)
	_send(b)
	var fx := shop._effectTakeItemLayer
	_check("buy 3: effect layer shown above the tabs", fx.visible and fx.z_index > shop._itemsTab.z_index + 2)
	await get_tree().create_timer(0.6).timeout
	_check("bought amount in inventory", im.getItemAmount(ID.FREEZE) == before + 3)
	_check("buy popup closed", not is_instance_valid(popup) or popup._isHiding)
	_check("buy 3: icons fly into the inventory icon", fx.find_children("*", "Sprite2D", false, false).size() == 2 + 3)
	await _shot("medal_shop_buy_many_0.6s")
	await get_tree().create_timer(0.55).timeout
	await _shot("medal_shop_buy_many_1.15s")
	await get_tree().create_timer(1.5).timeout
	_check("buy 3: dim gone", fx._blackLayer.modulate.a < 0.01)
	# buy one (tracker): its icon grows at the item, then flies into the inventory icon
	b = _packet(PacketId.MEDAL_SHOP_BUY_ITEM)
	b.putByte(MedalShopData.BUY_SUCCESS)
	b.putDouble(280)
	b.putInt(30002)
	b.putDouble(50)
	b.putDouble(985000)
	b.putInt(1)
	_send(b)
	_check("buy 1: item icon at the item", fx.visible and fx._iconItem.visible
		and fx._iconItem.position.distance_to(GameUtils.toLocal(fx, shop.getItemPosition(30002))) < 1)
	await get_tree().create_timer(0.5).timeout
	await _shot("medal_shop_buy_one_0.5s")
	await get_tree().create_timer(0.6).timeout
	await _shot("medal_shop_buy_one_1.1s")
	_check("buy 1: flying to the inventory icon", fx._iconItem.position.distance_to(fx._iconContainer.position) < 150)
	await get_tree().create_timer(1.2).timeout
	_check("buy 1: effect hidden at the end", not fx.visible)
	# failure: not enough medal on a medal item -> result popup
	b = _packet(PacketId.MEDAL_SHOP_BUY_ITEM)
	b.putByte(MedalShopData.BUY_FAILED_NOT_ENOUGH_MEDAL)
	b.putDouble(300)
	b.putInt(30002)
	b.putDouble(50)
	b.putDouble(985000)
	b.putInt(0)
	_send(b)
	await get_tree().process_frame
	_check("failure popup", scene.get_node_or_null("popup_medal_shop_buy_result") != null)
	shop.hide_layer()
	await get_tree().create_timer(0.4).timeout
	_check("shop closed", not is_instance_valid(shop))
	(scene.get_node("popup_medal_shop_buy_result") as Node).queue_free()

	# in-room quick shop: freemode items only, press buys at once, result flies out
	var quick := MedalShopQuickBuyPopup.showPopup(scene)
	await get_tree().create_timer(0.8).timeout
	_check("quick shop shown", quick != null and quick.visible)
	var freemodeCount := data.getQuickBuyItems().size()
	_check("quick shop cells = freemode items", quick._cells.size() == freemodeCount and freemodeCount >= 2)
	_check("medal shown", InventoryItemUI._textWidth(quick.ui("_txtMedal")) > 0 or (quick.ui("_txtMedal") is Label and (quick.ui("_txtMedal") as Label).text == "300"))
	await _shot("medal_shop_quick")
	# PIS-2586: the hot deal's old price fits its smaller text (anchor 0, 0.5 at x 10) and the strike line crosses it
	# at (0.35, 0.45) of the text like JS, not up left of it
	for cell in quick._cells:
		if cell._hotDeal and is_instance_valid(cell._txtOldPrice):
			var old: Label = cell._txtOldPrice
			var lineAt: Vector2 = cell._txtLine.position + cell._txtLine.pivot_offset
			var want := Vector2(old.size.x * 0.35, old.size.y * (1 - 0.45))
			_check("quick hot deal: old price box = its text %s (%s)" % [old.size, old.get_minimum_size()],
				old.size.is_equal_approx(old.get_minimum_size()) and is_equal_approx(old.position.x, 10))
			_check("quick hot deal: strike line at %s on the text (%s)" % [lineAt, want], lineAt.distance_to(want) < 0.5)
	b = _packet(PacketId.MEDAL_SHOP_BUY_ITEM)
	b.putByte(MedalShopData.BUY_SUCCESS)
	b.putDouble(280)
	b.putInt(30002)
	b.putDouble(50)
	b.putDouble(985000)
	b.putInt(2)
	_send(b)
	await get_tree().create_timer(0.3).timeout
	_check("quick shop medal updated", quick._medal == 280)
	await _shot("medal_shop_quick_fly")
	quick._onBtnCloseClicked()
	await get_tree().create_timer(0.5).timeout
	_check("quick shop kept hidden", is_instance_valid(quick) and not quick.visible)
	return _fail
