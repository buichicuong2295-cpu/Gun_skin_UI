## Offline test of EndlessBoss: every script loads (compile check), configs, utils maths / HMAC, inventory data from a
## fake endless_boss.Inventory (stats, power, upgrade arrows, evolve red dot).
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_endless_boss.gd [shot_dir]
extends Node

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func _scripts(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if not d:
		return
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		_scripts(dir.path_join(sub), out)


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return false


## a left click at the centre of a GameUtils.initPressableWidget widget
static func _click(w: Control, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = w.size * 0.5
	return e


func _r(type: String, d: Dictionary) -> Dictionary:
	return Proto.decode("endless_boss." + type, Proto.encode("endless_boss." + type, d))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = 50
	me["userName"] = "Me"
	me["level"] = 230
	UserData.currentUserId = 50
	var files := []
	_scripts("res://scripts/endless_boss", files)
	_scripts("res://scripts/ranking", files)
	var bad := []
	for f in files:
		var s = load(f)
		if s == null or not (s as GDScript).can_instantiate():
			bad.append(f)
	_check("scripts load (%d)" % files.size(), bad.is_empty())
	if not bad.is_empty():
		print("  bad: ", bad)
		return _fail

	# ── utils
	var U := EndlessBossUtils
	_check("rotation up = 0", is_equal_approx(U.getRotationByDirection(Vector2(0, 1)), 0))
	_check("rotation right = 90", is_equal_approx(U.getRotationByDirection(Vector2(1, 0)), 90))
	_check("direction of 90", U.getDirectionByRotation(90).is_equal_approx(Vector2(1, 0)))
	_check("gear id 60203 = armor rarity 3", U.getGearAndRarityConfig(60203).gearConfig.name == "armor"
		and U.getGearAndRarityConfig(60203).rarityConfig.type == 3)
	_check("not a gear", U.getGearAndRarityConfig(60001) == null)
	# HMAC-SHA256 RFC 4231 case 2: key "Jefe", data "what do ya want for nothing?"
	_check("hmac", U.getHmac("what do ya want for nothing?".to_utf8_buffer(), "Jefe".to_utf8_buffer().hex_encode())
		== "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843")
	var n = U.normalizeProto({a = 0, b = 1, c = {d = false, e = ""}, f = [{g = 0, h = 2}]})
	_check("normalizeProto", n == {b = 1, f = [{h = 2}]})
	_check("stat string", U.getStrStatValue(ProtoEnum.endless_boss.BuffType.BuffCritChance, 0.125, true) == "+12.5%")
	_check("rich -> html", HtmlText.richTextStrToHtmlStr("a <color = #ff0000>b</color> <image = x.png>0.5</image>")
		== "a <font color=#ff0000>b</font> <img src=#x.png scale=0.5>")

	# ── inventory
	var B := ProtoEnum.endless_boss.BuffType
	var inv := EndlessBossInventoryData.new()
	var rarities := []
	for r in range(1, 9):
		rarities.append({type = r, maxLevel = 10 * r, evolveCostGear = 3, evolveCostPearl = 100 * r, evolveSuccessRate = 1})
	var gears := [
		{id = 1, type = 1, rarity = 2, level = 5, buffs = [{type = B.BuffAttack, value = 50}], upgradeCostPearl = 40, resetReceivePearl = 30},
		{id = 2, type = 1, rarity = 1, level = 1, buffs = [{type = B.BuffAttack, value = 10}], upgradeCostPearl = 10, resetReceivePearl = 5},
		{id = 3, type = 2, rarity = 1, level = 3, buffs = [{type = B.BuffHP, value = 200}], upgradeCostPearl = 500, resetReceivePearl = 20},
		{id = 4, type = 2, rarity = 1, level = 1, buffs = [{type = B.BuffHP, value = 100}], upgradeCostPearl = 500, resetReceivePearl = 1},
		{id = 5, type = 2, rarity = 1, level = 1, buffs = [{type = B.BuffHP, value = 100}], upgradeCostPearl = 500, resetReceivePearl = 1},
	]
	inv.parseProtoInventory(_r("Inventory", {
		energyInfo = {energy = 20, timeStart = 0, unitRegenTime = 60000, energyPerUnit = 1, capacity = 30, energyCostToPlay = 5},
		pearl = 100, flame = 7, gearRarities = rarities, gears = gears, selectedGears = {1: 1, 2: 3},
	}))
	inv.parseProtoPlayer(_r("PlayerConfig", {attack = 100, hp = 1000, attackSpeed = 0.5, critChance = 0.1, critDamage = 1.5,
		buffLimits = [{type = B.BuffAttack, value = 1000}]}))
	inv.updateStats()
	_check("gears", inv.getGears().size() == 5 and inv.getSelectedGears().size() == 2)
	_check("attack = 100 + 50", is_equal_approx(inv.getStat(B.BuffAttack), 150))
	_check("hp = 1000 + 200", is_equal_approx(inv.getStat(B.BuffHP), 1200))
	_check("power > 0", inv.getTotalPower() > 0)
	print("  power ", inv.getTotalPower())
	_check("upgrade arrow on the rarity 2 weapon", inv.shouldShowUpgradeArrow(inv.getGear(1)) and not inv.shouldShowUpgradeArrow(inv.getGear(2)))
	_check("can evolve armors (3 x rarity 1, 100 pearl)", inv.hasGearToEvolve())
	_check("currencies", inv.getCurrency(ItemConstants.ITEM_ID.ENDLESS_BOSS_FLAME) == 7 and inv.getPearl() == 100)
	inv.removeSelectedGear(1)
	_check("unequip weapon", is_equal_approx(inv.getStat(B.BuffAttack), 100) and inv.hasUnequippedGear())
	# ── network: response types exist, the info response fills the data
	var missing := []
	for t in EndlessBossNetworkHandler.RESPONSE_TYPES.values():
		if not Proto.hasType("endless_boss." + t):
			missing.append(t)
	_check("response types in the schema", missing.is_empty())
	if not missing.is_empty():
		print("  missing ", missing)
	var mgr := EndlessBossManager.getInstance()
	mgr.getNetwork().onInfoResponse(_r("ResponseInfo", {generalInfo = _generalInfo(rarities, gears)}))
	var data := mgr.getData()
	_check("info: scenario", data.getCurrentScenarioID() == 3 and data.getFinishedScenarioID() == 2)
	_check("info: inventory", data.getInventory().getGears().size() == 5 and data.getInventory().getPearl() == 100)
	_check("info: shop", data.getShop().getGearShopPacks().size() == 1 and data.getShop().canBuyEnergy())
	_check("info: tutorial", data.stepIsFinished(1) and not data.isTutorialFinished())

	# ── JS update 6b72009327 -> 847b77248c: ascension (Đại hải trình), display scenario, stat rounding
	_check("display scenario: legacy", U.formatDisplayScenario(150, 0, 0) == "150")
	_check("display scenario: ascension 01-07", U.formatDisplayScenario(201, 1, 7) == "01-07")
	_check("display scenario of the data", data.getDisplayScenarioText() == "01-03" and data.isInAscensionLoop())
	_check("number stats rounded (2.5 -> 3)", U.getStrStatValue(B.BuffAttack, 2.5, true) == "+3")
	_check("ascension fields", data.getNextMilestoneMap() == 5 and data.getPrevMilestoneMap() == 0
		and data.getAscensionMapsInLoop(1) == 100 and data.getAscensionMapsInLoop(9) == 100
		and data.getMapRewards().size() == 2 and data.getNextMilestoneRewards().size() == 1)
	var other := EndlessBossOtherUserInfo.createFromProto({userID = 7, gears = [], selectedGears = {}, finishedScenarioID = 230,
		ascensionLoop = 2, ascensionMap = 30, totalPower = 1, skins = {}, selectedSkinIDs = [], rebornLevel = 1})
	_check("other player display scenario", other.getDisplayScenarioText() == "02-30")
	# a won map with a milestone: the blind boxes queued (one per box), the currencies held back from the HUD
	var boxId := ItemConstants.ITEM_ID.BLIND_BOX_WHITE
	var ms := data.addAscensionMilestone(5, 1, [ItemGiftData.create(ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL, 40),
		ItemGiftData.create(boxId, 2)], 0)
	_check("milestone: 2 boxes, pearl held", ms.blindBoxes.size() == 2 and data.hasAscensionMilestones()
		and is_equal_approx(data.getReservedAscensionCurrency(ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL), 40))
	_check("milestone box resolved FIFO", data.resolveAscensionBlindBox(boxId, [ItemGiftData.create(60001, 3)])
		and ms.blindBoxes[0].rewards != null and ms.blindBoxes[1].rewards == null
		and not data.resolveAscensionBlindBox(12345, []))
	data.releaseAscensionCurrency(ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL, 40)
	_check("milestone currency released", not data.hasReservedAscensionCurrencies())
	data.clearAscensionMilestones()
	_check("milestones cleared", not data.hasAscensionMilestones())

	# ── the boss offer (PersonalizedOffer, placement endless-boss-lobby) routed by the prophecy handler
	_check("offer API for the prophecy router", ProphecyManager.Network._offerOwnerOfPlacement(EndlessBossManager.OFFER_PLACEMENT) == mgr)
	var expires := Time.get_unix_time_from_system() * 1000.0 + 3600 * 1000
	var offerList := {placement = EndlessBossManager.OFFER_PLACEMENT, offers = [
		{offerID = 5, placement = "prophecy", price = 20000, expiresAtMillis = expires},
		{offerID = 91012, placement = EndlessBossManager.OFFER_PLACEMENT, price = 20000, priceVnd = 20000, expiresAtMillis = expires,
			rewards = [{itemId = 60102, amount = 1}, {itemId = ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL, amount = 8}],
			paymentRewardItemIds = [ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.GEM],
			selectedPaymentRewardItemId = ItemConstants.ITEM_ID.GOLD, bonusPercent = 30}]}
	mgr.onOfferResponse(offerList)
	var offer = mgr.getOffer()
	_check("offer parsed (own placement only)", offer != null and int(offer.offerID) == 91012 and mgr.isOwnOffer(91012)
		and not mgr.isOwnOffer(5) and offer.gear.get("gearKey") == [1, 2])
	_check("offer auto shows once", mgr.consumeAutoShowOffer() != null and mgr.consumeAutoShowOffer() == null)
	mgr.onSelectPaymentRewardResponse({offerID = 91012, paymentRewardItemId = ItemConstants.ITEM_ID.GEM, resultCode = 0})
	_check("offer payment reward selected", int(mgr.getOffer().selectedPaymentRewardItemId) == ItemConstants.ITEM_ID.GEM)
	_check("offer payment: other price not ours", mgr.beginOfferPayment(91012, 20000) and not mgr.onOfferPaymentSuccess(10000))
	var paid := []
	var paidListener := func(d): paid.append(d)
	var paidCb := EventBus.addCustomListener(EndlessBossManager.OFFER_PAID_EVENT, paidListener)
	_check("offer payment success", mgr.onOfferPaymentSuccess(20000) and paid.size() == 1 and mgr.getOffer() == null)
	EventBus.removeListener(EndlessBossManager.OFFER_PAID_EVENT, paidCb)
	_check("prophecy pay cancels the boss pending", (func():
		mgr.onOfferResponse(offerList)
		mgr.beginOfferPayment(91012, 20000)
		ProphecyManager.getInstance().beginOfferPayment(1, 50000)
		return mgr.getPendingOfferPayment() == null).call())

	# ── main layer (home tab); the tutorial counted as done
	data.setTutorialFinished(true)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.ENDLESS_BOSS, func(): return EndlessBossLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.ENDLESS_BOSS)
	_check("layer opened", await _waitFor(func(): return mgr.getLayer() != null, 3.0))
	await _wait(2.5)
	var layer = mgr.getLayer()
	_check("home tab", layer and layer._getHomeTab() != null and layer._getHomeTab().visible)
	_check("tabs: payment, shop, home, equipment, ranking", layer._btnTabs.size() == 5
		and layer._btnTabs.all(func(b): return b.hasUi("_layoutRoot"))
		and layer._btnTabs[0].getData().getLayoutCls() == "payment" and layer._btnTabs[3] == layer._btnTabEquipment)
	_check("payment tab: the forge icon", layer._btnTabPayment.getPaymentIcon() != null
		and not (layer._btnTabPayment.ui("_imgIcon") as Control).visible)
	var home = layer._getHomeTab()
	_check("home: scenario title", (home.ui("_txtMap") as Label).text.contains("01-03"))
	_check("home: ascension bar shown on map 3", home.getMapProgress().visible
		and (home.getMapProgress().ui("_imgMapProgressBgr") as Control).visible and home.getMapProgress().getShownMap() == 3)
	_check("home: map rewards + streak panel", home.getMapRewardsGrid().getCells().size() == 2 and home.getStreakPanel() != null)
	_check("home: offer icon", home.getOfferIcon() != null)
	home._onMapChestPressed()
	await _wait(0.6)
	_check("home: chest hint", home.getMapChestHint() != null and home.getMapChestHint().visible)
	await _shot("eb_1_home")
	home.getMapChestHint().hide_hint()
	# the offer popup (GearPreview max buffs as the stats), the fake pay -> the gear + pearl claim popup
	var ofp := EndlessBossOfferPopup.showPopup(mgr.getOffer())
	await _wait(1.0)
	_check("offer popup", ofp != null and ofp.getGearItem() != null and (ofp.ui("_imgItemFrame") as Control).visible
		and ofp.getGifts().size() >= 1)
	_check("offer popup: one at a time", EndlessBossOfferPopup.showPopup(mgr.getOffer()) == null)
	# the GearPreview (5069) comes: the offer gear stats = its max buffs, the popup redrawn
	mgr.getNetwork().onGearPreviewResponse({gearPreviews = [{gearKey = {gearType = 1, rarityType = 2},
		maxBuffs = [{type = B.BuffAttack, value = 2.5}, {type = B.BuffCritChance, value = 0.0078}]}]})
	await _wait(0.3)
	_check("offer popup: preview stats", ofp.getStatCells().size() == 2
		and not str(ofp.ui("_txtGearDesc").get("text")).contains("{stat"))
	await _shot("eb_1b_offer_popup")
	EndlessBossOfferFakeData.enabled = true
	ofp._onPayClicked()
	await _wait(1.0)
	_check("offer paid: claim popup", ofp.isPaid() and is_instance_valid(ofp.getClaimPopup())
		and ofp.getClaimPopup().getRewardWidgets().size() == 2)  # the gear + the pearl
	await _shot("eb_1c_offer_claim")
	ofp.getClaimPopup()._onClaimPressed()
	EndlessBossOfferFakeData.enabled = false
	await _wait(1.5)
	_check("offer claimed: popup closed", not is_instance_valid(ofp) or ofp.is_queued_for_deletion() or not ofp.visible)
	# an ascension milestone won during the play: replayed on Home (bar slides, chest shakes, popup, gifts fly)
	data.getScenarioInfo()["ascensionMap"] = 6
	data.getScenarioInfo()["prevMilestoneMap"] = 5
	data.getScenarioInfo()["nextMilestoneMap"] = 10
	var ms2 := data.addAscensionMilestone(5, 1, [ItemGiftData.create(ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL, 30)], 0)
	_check("blind box hook: milestone box held while in the boss screen", (func():
		var m3 := data.addAscensionMilestone(5, 1, [ItemGiftData.create(boxId, 1)], 0)
		BlindBoxManager.getInstance().getNetwork().onOpenBlindBoxResponse({boxId = boxId, rewards = [{itemId = 60001, amount = 2}]})
		var ok: bool = m3.blindBoxes[0].rewards != null
		data._ascensionMilestones.erase(m3)
		return ok).call())
	_check("HUD holds the milestone pearl", is_equal_approx(layer._getDisplayCurrency(ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL,
		data.getInventory().getPearl()), maxf(0, data.getInventory().getPearl() - 30)))
	home.onPlayLayerExit()
	_check("play blocked while replaying", mgr.isPlayingAscensionMilestones())
	var progressDone := [false]
	home.playAscensionProgress(func(): progressDone[0] = true)
	var milestonePopup = await _waitFor(func(): return layer.get_node_or_null("EndlessBossAscensionMilestonePopup") != null, 4.0)
	_check("milestone popup", milestonePopup)
	await _wait(1.0)
	await _shot("eb_1d_milestone")
	var mp = layer.get_node_or_null("EndlessBossAscensionMilestonePopup")
	if mp:
		_check("milestone popup: badge + gifts", (mp.ui("_txtBadge") as Label).text == "01-05" and mp.getRewardCells().size() == 1)
		mp._onBtnCloseClicked()
	_check("milestone replay done", await _waitFor(func(): return progressDone[0], 6.0) and not mgr.isPlayingAscensionMilestones()
		and home.getMapProgress().getShownMap() == 6 and not data.hasReservedAscensionCurrencies())
	await _shot("eb_1e_after_milestone")

	# ── equipment tab: gear popup, total stats, evolve tab
	layer._onBtnTabPressed(layer._btnTabEquipment)
	await _wait(1.0)
	var eq = layer._getEquipmentTab()
	_check("equipment tab", eq != null and eq.visible and eq._grid != null and eq._grid.list.get_item_count() >= 1)
	await _shot("eb_2_equipment")
	eq._onGearItemPressed(eq._selectedGearItems[1])
	await _wait(0.8)
	_check("gear popup", is_instance_valid(eq._gearPopup))
	await _shot("eb_3_gear_popup")
	eq._gearPopup.hide_popup()
	await _wait(0.5)
	eq._onTotalStatContainerPressed()
	await _wait(0.8)
	await _shot("eb_4_total_stat")
	eq._totalStatPopup.hide_popup()
	await _wait(0.5)
	eq._onBtnMergePressed()
	await _wait(0.8)
	var ev = eq._evolveTab
	ev._onGearItemPressed(ev._grid.getCells()[ev._gearsData.find(data.getInventory().getGear(3))])
	await _wait(0.5)
	_check("evolve chose a gear", ev._cntChosenGears == 1)
	await _shot("eb_5_evolve")

	# ── shop tab: packs, buy popup, chest open, buy result
	eq._evolveTab.visible = false
	layer._onBtnTabPressed(layer._btnTabShop)
	await _wait(1.0)
	var shop = layer._getShopTab()
	_check("shop tab", shop != null and shop.visible and shop._grid != null and shop._grid.getCells().size() == 1)
	await _shot("eb_6_shop")
	shop._onBuyItemPressed(shop._grid.getCells()[0])
	await _wait(0.8)
	_check("shop buy popup", is_instance_valid(shop._popupShopBuy))
	await _shot("eb_7_shop_buy")
	shop._popupShopBuy.hide_popup()
	await _wait(0.5)
	var chest := EndlessBossChestOpenPopup.showPopup(null, [{chestID = 60051, inventoryID = 1}])
	await _wait(0.8)
	await _shot("eb_8_chest_idle")
	chest._onRootClicked()
	await _wait(1.5)
	_check("chest opened", chest._canUpdateChest)
	await _shot("eb_9_chest_open")
	chest._onRootClicked()
	await _wait(0.6)
	var result := EndlessBossShopBuyResultPopup.showPopup(null, {chestRewards = [{chestID = 60051, inventoryID = 1}],
		rewards = [{itemId = 60051, amount = 1}, {itemId = ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL, amount = 50}]})
	await _wait(1.2)
	# the chest ids come from the payment info (none offline): the chest reward counts as an item here
	_check("buy result: 1 gear + the items", result.getGearItems().size() == 1
		and result.getRewardWidgets().size() == 1 + result.getNormalItems().size())
	await _shot("eb_10_buy_result")
	result.hide_popup()
	await _wait(0.4)

	# ── skin tab: owned gun skins / wings, equip by tap, unequip by the slot
	var im := ItemsManager.getInstance()
	var guns := im.getItemsConfigByCategories([ItemConstants.CATEGORY.GUN_SKIN]).filter(func(c): return GunSkin.has(c.getId()))
	var wings := im.getItemsConfigByCategories([ItemConstants.CATEGORY.WING]).filter(func(c): return Wings.has(c.getId()))
	for c in guns.slice(0, 3) + wings.slice(0, 2):
		im.addItemInventory(c.getId(), ItemData.create(c.getId(), 0, 86400 * 30), true)
	# the skin tab is the Skin sub-tab of the equipment slot
	layer._onBtnTabPressed(layer._btnTabEquipment)
	await _wait(0.5)
	layer._getEquipmentTab()._btnTabSkins.onPressed()
	await _wait(1.0)
	var sk = layer.getSkinTab()
	_check("skin tab", sk != null and sk.visible and sk._skinsData.size() >= mini(3, guns.size()))
	_check("skin sub-tab: equipment hidden, buttons", not layer._getEquipmentTab().visible and sk._btnTabSkins.isSelected()
		and not sk._btnTabGears.isSelected())
	if not sk._skinsData.is_empty():
		var first = sk._grid.getCells()[0].get_meta(&"item")
		sk._onSkinItemPressed(first)
		_check("skin equipped", data.getInventory().isSelectedSkin(first.getId()))
	await _wait(0.5)
	await _shot("eb_11_skin")
	sk._btnTabGears.onPressed()
	await _wait(0.5)
	_check("gear sub-tab back: skin hidden", not sk.visible and layer._getEquipmentTab().visible)

	# ── ranking tab: power + membership rankings, 6 users (me 5th), top 3, list, my row, player popup, rewards, tut
	var RT := ProtoEnum.common.RankingType
	var net := mgr.getNetwork()
	var now := Time.get_unix_time_from_system()
	for rt in [RT.RankingTypeEndlessBossPower, RT.RankingTypeEndlessBossMembership]:
		net.onRankingInfoResponse({type = rt, hasCurrentTable = true, hasReward = false})
		var users := []
		for i in 6:
			users.append({userID = 50 if i == 4 else 100 + i, userName = "Player %d" % (i + 1), score = 1000 - i * 100,
				lastUpdated = 0})
		net.onRankingTableResponse({type = rt, groupID = 1, timeEnd = now + 3600 * 30, minUser = 3, users = users,
			rewards = [{rankFrom = 1, rankTo = 3, rewards = [{itemId = ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL, amount = 500}]},
				{rankFrom = 4, rankTo = 10, rewards = [{itemId = ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL, amount = 100}]}]})
	layer._onBtnTabPressed(layer._btnTabRanking)
	await _wait(1.5)
	var rk = layer._getLayoutTab("ranking")
	_check("ranking tab", rk != null and rk.visible and rk._data != null and rk._grid != null
		and rk._grid.getCells().size() == 3 and rk._myRank.visible)
	await _shot("eb_12_ranking")
	var pp := EndlessBossRankingPopupPlayer.showPopup(null, rk._data.getRankingUsers()[0])
	await _wait(0.8)
	await _shot("eb_13_ranking_player")
	pp.hide_popup()
	await _wait(0.4)
	var rw := EndlessBossRankingRewardsPopup.showPopup()
	rw.setUserInfo(rk._data.getMyRank())
	await _wait(0.8)
	await _shot("eb_14_ranking_rewards")
	rw.hide_popup()
	await _wait(0.4)
	# ── dev cheats (non-live): ranking btnTool -> EndlessBossRankingCheat, home _btnTool -> EndlessBossHomeCheat
	var sent: Array = CheatModule.getInstance().getHandler().sentCommands
	_check("cheat: ranking btnTool shown (not live)", (rk.ui("btnTool") as Control).visible)
	rk._onTools()
	await _wait(0.6)
	var rc: EndlessBossRankingCheat = rk.ui("_layoutPopup").get_children().filter(func(c): return c is EndlessBossRankingCheat).front()
	rc._editBoxAddCmd.text = "25"
	rc._onAdd()
	_check("cheat: ENDLESSBOSSRANKADD;25;<type>", sent.back() == "ENDLESSBOSSRANKADD;25;%d" % mgr.getCurrentRankingType())
	await _shot("eb_16_ranking_cheat")
	rc._onEnd()
	_check("cheat: ENDLESSBOSSRANKEND;10;<type> (default)", sent.back() == "ENDLESSBOSSRANKEND;10;%d" % mgr.getCurrentRankingType())
	await _wait(0.5)
	layer._onBtnTabPressed(layer._btnTabHome)
	await _wait(0.8)
	_check("cheat: home _btnTool shown", (home.ui("_btnTool") as Control).visible)
	home._onBtnToolPressed()
	await _wait(0.8)
	var hc: EndlessBossHomeCheat = home.get_children().filter(func(c): return c is EndlessBossHomeCheat).front()
	_check("cheat: home cheat play scale = PLAY_SCALE", hc._editBoxPlayScale.getText() == str(EndlessBossUtils.PLAY_SCALE))
	hc._editBoxPearl.setText("1500")
	hc._sendItemAdd(hc._editBoxPearl, ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL)
	_check("cheat: pearl add", sent.back() == "ENDLESSBOSSADDITEM;%d;1500" % ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL)
	var pearl := int(mgr.getData().getInventory().getCurrency(ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL))
	hc._sendItemSet(hc._editBoxPearl, ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL)
	_check("cheat: pearl set = the difference", sent.back() == "ENDLESSBOSSADDITEM;%d;%d" % [ItemConstants.ITEM_ID.ENDLESS_BOSS_PEARL, 1500 - pearl])
	hc._onDebugCircles()
	_check("cheat: debug circles toggled", EndlessBossUtils.getUseDebugCircles() and (hc.ui("_txtDebugCircles") as Label).text.ends_with("On"))
	hc._onDebugCircles()
	(hc.ui("_popupAddGears") as Control).visible = true
	await _wait(0.3)
	_check("cheat: 48 preview gears", hc._gearsData.size() == 48 and hc._grid.getCells().size() == 48)
	hc._onGearItemPressed(hc._grid.getCells()[7])
	hc._onAddGear2()
	_check("cheat: add the selected gear", sent.back() == "ENDLESSBOSSADDITEM;%d;1" % hc._gearsData[7].getItemID()
		and (hc._grid.getCells()[7].ui("_imgCheck") as Control).visible)
	await _shot("eb_17_home_cheat_gears")
	hc._onBtnCloseClicked()
	_check("cheat: close hides the gear list first", not (hc.ui("_popupAddGears") as Control).visible and hc.visible)
	hc._onBtnCloseClicked()
	await _wait(0.5)
	var nTip := sent.size()
	var tipBgr: Control = layer._energyTimer.ui("_imgBgr")
	tipBgr.gui_input.emit(_click(tipBgr, true))
	tipBgr.gui_input.emit(_click(tipBgr, false))
	_check("cheat: energy tooltip tap adds 1000", sent.size() == nTip + 1
		and sent.back() == "ENDLESSBOSSADDITEM;%d;1000" % ItemConstants.ITEM_ID.ENDLESS_BOSS_ENERGY)
	layer._onBtnTabPressed(layer._btnTabRanking)
	await _wait(0.8)
	rk.onTut()
	await _wait(2.5)
	await _shot("eb_15_ranking_tut")
	_check("ranking: tabs shown, an active tab selected", (rk.ui("_panelTabs") as Control).visible
		and mgr.getCurrentRankingType() != RT.RankingTypeNone)
	# the tutorial can't be closed by the back key / a tap outside (stage 5 -> 6 soft lock)
	var tut := EndlessBossTutLayer.new()
	tut.syncAllChild(Ccs.EndlessBossTutLayer)
	add_child(tut)
	tut._onBtnCloseClicked()
	await _wait(0.5)
	_check("tutorial layer not closable", is_instance_valid(tut) and tut.visible and not tut._isHiding)
	tut.queue_free()
	return _fail


func _generalInfo(rarities: Array, gears: Array) -> Dictionary:
	var B := ProtoEnum.endless_boss.BuffType
	return {
		scenarioInfo = {currentMapID = 1, currentScenarioID = 3, finishedScenarioID = 2, recommendedPower = 500,
			ascensionLoop = 1, ascensionMap = 3, nextMilestoneMap = 5, prevMilestoneMap = 0, ascensionLoopMaps = [100],
			mapRewards = [{itemId = 60001, amount = 5}, {itemId = 60003, amount = 2}],
			nextMilestoneRewards = [{itemId = 60001, amount = 50}]},
		streakInfo = {currentDay = 2, state = 0, todayStatus = 0, streakDays = [{day = 1, multiplier = 1.1}, {day = 3, multiplier = 1.3}]},
		inventory = {energyInfo = {energy = 20, timeStart = 0, unitRegenTime = 60000, energyPerUnit = 1, capacity = 30,
			energyCostToPlay = 5}, pearl = 100, flame = 7, gearRarities = rarities, gears = gears, selectedGears = {1: 1}},
		player = {attack = 100, hp = 1000, attackSpeed = 0.5, critChance = 0.1, critDamage = 1.5},
		shop = {gearPacks = [{packID = 1, itemID = 60101, itemAmount = 1, costItemID = 60003, costs = [10, 20], limitPerDay = 3,
			unlockAfterScenario = 1}],
			useGemPacks = [{packID = 9, itemID = 60002, itemAmount = 5, costItemID = -3, costs = [50], limitPerDay = 2}]},
		tutorial = {finished = false, steps = [1]},
	}
