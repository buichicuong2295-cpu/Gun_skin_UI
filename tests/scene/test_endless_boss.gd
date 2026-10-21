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
		# TODO: the play view is being ported (not wired yet)
		if dir.path_join(sub) == "res://scripts/endless_boss/view/play":
			continue
		_scripts(dir.path_join(sub), out)


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return false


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

	# ── main layer (home tab); the tutorial counted as done
	data.setTutorialFinished(true)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.ENDLESS_BOSS, func(): return EndlessBossLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.ENDLESS_BOSS)
	_check("layer opened", await _waitFor(func(): return mgr.getLayer() != null, 3.0))
	await _wait(2.5)
	var layer = mgr.getLayer()
	_check("home tab", layer and layer._getHomeTab() != null and layer._getHomeTab().visible)
	await _shot("eb_1_home")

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
	layer._onBtnTabPressed(layer._btnTabSkin)
	await _wait(1.0)
	var sk = layer.getSkinTab()
	_check("skin tab", sk != null and sk.visible and sk._skinsData.size() >= mini(3, guns.size()))
	if not sk._skinsData.is_empty():
		var first = sk._grid.getCells()[0].get_meta(&"item")
		sk._onSkinItemPressed(first)
		_check("skin equipped", data.getInventory().isSelectedSkin(first.getId()))
	await _wait(0.5)
	await _shot("eb_11_skin")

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
	rk.onTut()
	await _wait(2.5)
	await _shot("eb_15_ranking_tut")
	return _fail


func _generalInfo(rarities: Array, gears: Array) -> Dictionary:
	var B := ProtoEnum.endless_boss.BuffType
	return {
		scenarioInfo = {currentMapID = 1, currentScenarioID = 3, finishedScenarioID = 2, recommendedPower = 500},
		inventory = {energyInfo = {energy = 20, timeStart = 0, unitRegenTime = 60000, energyPerUnit = 1, capacity = 30,
			energyCostToPlay = 5}, pearl = 100, flame = 7, gearRarities = rarities, gears = gears, selectedGears = {1: 1}},
		player = {attack = 100, hp = 1000, attackSpeed = 0.5, critChance = 0.1, critDamage = 1.5},
		shop = {gearPacks = [{packID = 1, itemID = 60101, itemAmount = 1, costItemID = 60003, costs = [10, 20], limitPerDay = 3,
			unlockAfterScenario = 1}],
			useGemPacks = [{packID = 9, itemID = 60002, itemAmount = 5, costItemID = -3, costs = [50], limitPerDay = 2}]},
		tutorial = {finished = false, steps = [1]},
	}
