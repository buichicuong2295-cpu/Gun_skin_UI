## Offline test of the EndlessBoss payment ("Rèn" / forge) tab: seeded by built ENDLESS_BOSS_* packets (info,
## purchase info / buy / use / change gear type) and a SHOP_ENDLESS_BOSS shop info; the tab opens from the tab button
## and the forge icon, the channels / packs / gifts render, channel + pack switching, the pay call (stubbed
## PaymentQuickPayAPI) with the right pack / channel / shop type, the roll -> chest open popup -> result popup ->
## claim, the chest rate / gacha hint / exchange popups, the daily max.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_endless_boss_payment.gd [shot_dir]
extends Node

const IID := ItemConstants.ITEM_ID
const CH := ShopConstant.CHANNEL
const RANDOM_ID := 60011  # a random gear pool (weapon / armor rarity 2)
const CHEST_ID := 60061  # a forge chest (new chest: the gear type is chosen)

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


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return false


static func _proto(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	var body := Proto.encode("endless_boss." + type, msg)
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := body.size()
	data.append_array(PackedByteArray([n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]))
	data.append_array(body)
	return data


func _send(cmd: int, msg: Dictionary) -> bool:
	return EndlessBossManager.getInstance().getNetwork().onGameMessage(cmd,
		_proto(cmd, EndlessBossNetworkHandler.RESPONSE_TYPES[cmd], msg))


## a shop channel with packs (gold: price * 10, gems: price / 100)
static func _channel(ch: int, shopType: int, prices: Array) -> PaymentChannelInfo:
	var c := PaymentChannelInfo.new()
	c.channel = ch
	c.setShopType(shopType)
	for price in prices:
		var p := PaymentPackageInfo.new()
		p.channel = ch
		p.price = price
		p.amount = price * 10 if shopType == ShopConstant.SHOP_TYPE.SHOP_GOLD else price / 100
		p.shopType = shopType
		c.addPack(p)
	c.initChannelGifts()
	c.sortPackByPrice()
	return c


func _gears() -> Array:
	var B := ProtoEnum.endless_boss.BuffType
	return [{id = 1, type = 1, rarity = 2, level = 5, buffs = [{type = B.BuffAttack, value = 50}], upgradeCostPearl = 40,
		resetReceivePearl = 30}]


func _inventory(gears: Array) -> Dictionary:
	var rarities := []
	for r in range(1, 9):
		rarities.append({type = r, maxLevel = 10 * r, evolveCostGear = 3, evolveCostPearl = 100 * r, evolveSuccessRate = 1})
	return {energyInfo = {energy = 20, timeStart = 0, unitRegenTime = 60000, energyPerUnit = 1, capacity = 30,
		energyCostToPlay = 5}, pearl = 100, flame = 7, gearRarities = rarities, gears = gears, selectedGears = {1: 1}}


func _generalInfo() -> Dictionary:
	return {
		scenarioInfo = {currentMapID = 1, currentScenarioID = 3, finishedScenarioID = 2, recommendedPower = 500,
			ascensionLoop = 1, ascensionMap = 3, nextMilestoneMap = 5, prevMilestoneMap = 0, ascensionLoopMaps = [100]},
		streakInfo = {currentDay = 1, state = 0, todayStatus = 0, streakDays = []},
		inventory = _inventory(_gears()),
		player = {attack = 100, hp = 1000, attackSpeed = 0.5, critChance = 0.1, critDamage = 1.5},
		shop = {gearPacks = [], useGemPacks = []},
		tutorial = {finished = true, steps = [1]},
		randomPacks = [{randomItemID = RANDOM_ID, goalItemID = [60102, 60202, 60302]}],
		chestPacks = [{chestID = CHEST_ID, randomRatePacks = [{randomItemID = RANDOM_ID, totalRate = 1000}]}],
	}


func _purchase(current: int, bought: Dictionary, chosenGearType: int = 1) -> Dictionary:
	return {defaultPackID = 2, chosenResourceID = IID.GOLD, dailyCharge = {max = 5, current = current},
		gemUse = {max = 2, current = 0}, bought = bought, chosenGearType = chosenGearType}


func _purchaseInfo(current: int, bought: Dictionary) -> Dictionary:
	return {
		packs = [
			{packID = 1, price = 20000, gifts = [{itemId = CHEST_ID, amount = 1}, {itemId = IID.ENDLESS_BOSS_PEARL, amount = 20}]},
			{packID = 2, price = 50000, gifts = [{itemId = CHEST_ID, amount = 3}, {itemId = RANDOM_ID, amount = 1},
				{itemId = IID.ENDLESS_BOSS_PEARL, amount = 60}]},
			{packID = 3, gemPrice = 100, gifts = [{itemId = CHEST_ID, amount = 1}]},
		],
		purchase = _purchase(current, bought),
		randomPacks = [{randomItemID = RANDOM_ID, goalItemID = [60102, 60202, 60302]}],
		resources = [IID.GOLD, IID.GEM],
	}


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = 50
	me["userName"] = "Me"
	me["level"] = 230
	me["ticket"] = 50
	UserData.currentUserId = 50
	var mgr := EndlessBossManager.getInstance()
	var payment := mgr.getPaymentData()

	# ── packets: info (the random / chest pools), purchase info
	_check("info packet handled", _send(ProtoCmd.ENDLESS_BOSS_INFO, {generalInfo = _generalInfo()}))
	mgr.getData().setTutorialFinished(true)
	_check("purchase info packet handled", _send(ProtoCmd.ENDLESS_BOSS_PURCHASE_INFO, _purchaseInfo(1, {})))
	_check("purchase info: packs / limits / currencies", payment.getPurchasePacks().size() == 3
		and payment.getLimitPerDay() == 5 and payment.getTodayCnt() == 1 and payment.getDefaultPackID() == 2
		and payment.getRemainGemUseCount() == 2 and payment.getCurrencyIds().size() == 2 and payment.isRandomItemID(RANDOM_ID)
		and payment.isChestItemID(CHEST_ID))

	# ── the SHOP_ENDLESS_BOSS shop info goes to the payment data (ShopModule routes it); Gold / Gem shops cached
	_check("shop owners: the payment data", ShopModule.getInstance()._shopResponseOwners().has(payment))
	var shopInfo := {paymentType = ShopConstant.SHOP_TYPE.SHOP_ENDLESS_BOSS, defaultChannel = CH.ATM, location = 0,
		partner = 0, tokenRateMap = {}, listPaymentChannelsInfo = [
			_channel(CH.ATM, ShopConstant.SHOP_TYPE.SHOP_ENDLESS_BOSS, [20000.0, 50000.0, 100000.0]),
			_channel(CH.ZLP, ShopConstant.SHOP_TYPE.SHOP_ENDLESS_BOSS, [20000.0, 50000.0])]}
	_check("other shop info not mine", not payment.checkShopResponse({paymentType = ShopConstant.SHOP_TYPE.SHOP_GOLD}))
	_check("shop info parsed", payment.checkShopResponse(shopInfo) and payment.getShopData().getListChannelsData().size() == 2
		and payment.getShopData().getDefaultChannel() == CH.ATM)
	var sm := ShopModule.getInstance()
	for t in [ShopConstant.SHOP_TYPE.SHOP_GOLD, ShopConstant.SHOP_TYPE.SHOP_DIAMOND]:
		var d: ShopModuleData = sm.getCacheShopData(t)
		d.setListChannelsData([_channel(CH.ATM, t, [20000.0, 50000.0]), _channel(CH.ZLP, t, [20000.0, 50000.0])])
		d.setDefaultChannel(CH.ATM)
		d.setShopType(t)

	# ── the boss layer, the payment tab by its button
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.ENDLESS_BOSS, func(): return EndlessBossLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.ENDLESS_BOSS)
	_check("layer opened", await _waitFor(func(): return mgr.getLayer() != null, 3.0))
	await _wait(1.5)
	var layer = mgr.getLayer()
	layer.gotoPaymentTab()
	await _wait(1.0)
	var tab = layer.getPaymentTab()
	_check("payment tab opened (no unavailable popup)", tab is EndlessBossPaymentLayer and tab.visible
		and (layer._btnTabPayment.ui("_imgBgrSelected") as Control).visible and mgr.getPaymentLayer() == tab)
	if not tab:
		return _fail
	var np: EndlessBossPaymentNodePay = tab.getNodePay()
	_check("channels: ATM + ZLP, ATM first", tab.getChannelPanel().getChannelCnt() == 2 and np.getChannel() == CH.ATM)
	_check("packs: 2 money + 1 gem, the default pack selected", np.getButtons().size() == 3
		and np.getSelectedButton().getPackId() == 2 and int(tab.getSelectedRollPack().packID) == 2)
	_check("pay button: the pack price", (np.getSelectedButton().ui("_txtPrice") as Label).visible
		and (np.getSelectedButton().ui("_txtPrice") as Label).text == np.getSelectedButton().getPack().getPriceText())
	_check("gem button", np.getButtons()[2].isBuyWithGem() and (np.getButtons()[2].ui("_panelGem") as Control).visible
		and (np.getButtons()[2].ui("_txtGem") as Label).text == "100")
	# the gifts of pack 2: 3 chests (one cell), the random pool, pearl, + the Gold / Gem choice of the price
	_check("gifts: the chest cell", tab.getChests().size() == 1 and tab.getChests()[0].getID() == CHEST_ID)
	var tokenIds: Array = tab.getTokens().map(func(t): return t.getID())
	_check("gifts: random pool, pearl, Gold choice", tokenIds.has(RANDOM_ID) and tokenIds.has(IID.ENDLESS_BOSS_PEARL)
		and tab.getExchangeIcon() != null and tab.getExchangeIcon().getID() == IID.GOLD)
	_check("gifts: the random pool chest", tab.getTokens()[tokenIds.find(RANDOM_ID)].get_children().any(
		func(c): return c is EndlessBossGearChest and c.getRarity() == 2))
	_check("stick box: buy state (0.8)", is_equal_approx(tab.getStickBoxWidget().scale.x, 0.8)
		and not (tab.ui("_layoutBtnRoll") as Control).visible and (tab.ui("_nodePayment") as Control).visible)
	_check("rolls today 1/5", tab.ui("_txtRollTodayCount").getPlainString().contains("1/5"))
	_check("chosen gear: weapon", tab.getChosenGear().getType() == 1)
	await _shot("ebpay_1_tab")

	# ── gacha hint of the random pool
	tab._onGachaBoxClicked(tab.getTokens()[tokenIds.find(RANDOM_ID)])
	await _wait(0.6)
	var hint: EndlessBossPaymentGachaHintWidget = tab.getGachaBoxHint()
	_check("gacha hint: 3 gears of the pool", hint.visible and hint.isShown() and hint.getItemsGear().size() == 3)
	await _shot("ebpay_2_gacha_hint")
	hint.hide_hint()
	await _wait(0.5)

	# ── channel switch: ZLP keeps the pack index
	tab.getChannelPanel().onSelectChannel(CH.ZLP)
	await _wait(0.3)
	_check("channel ZLP: its packs", np.getChannel() == CH.ZLP and np.getSelectedButton().getPack().getChannel() == CH.ZLP
		and np.getButtons().size() == 3 and np.getSelectedButton().getPackId() == 2)
	# ── pack switching: next = the gem pack (no channels), prev = back
	np._onBtnNextClicked()
	await _wait(0.6)
	_check("next pack: the gem pack, channels hidden", int(tab.getSelectedRollPack().packID) == 3
		and not tab.getChannelPanel().visible and tab.getExchangeIcon() == null)
	np._onBtnPrevClicked()
	await _wait(0.6)
	np._onBtnPrevClicked()
	await _wait(0.6)
	_check("prev x2: pack 1", int(tab.getSelectedRollPack().packID) == 1 and tab.getChannelPanel().visible)
	tab.getChannelPanel().onSelectChannel(CH.ATM)
	await _wait(0.3)

	# ── pay: PaymentQuickPayAPI.onPay(tab, pack, channel, SHOP_ENDLESS_BOSS) (stubbed)
	var calls := []
	EndlessBossPaymentNodePay.payHook = func(parent, pack, ch, shopType): calls.append([parent, pack, ch, shopType])
	np.getSelectedButton()._onClicked()
	_check("pay: onPay(tab, ATM 20000 pack, ATM, SHOP_ENDLESS_BOSS)", calls.size() == 1 and calls[0][0] == tab
		and calls[0][1].getPrice() == 20000.0 and calls[0][2] == CH.ATM and calls[0][3] == ShopConstant.SHOP_TYPE.SHOP_ENDLESS_BOSS)
	EndlessBossPaymentNodePay.payHook = Callable()
	# the gem pack without enough gems: the out of gem popup, no pay
	var gemBtn = np.getButtons()[2]
	gemBtn._onClicked()
	await _wait(0.3)
	_check("gem pack, 50 < 100 gems: no pay call", calls.size() == 1)
	var oog = get_tree().root.find_child("popup_out_of_gem", true, false)
	_check("gem pack: the out of gem popup", oog != null)
	if oog:
		oog.queue_free()
	await _wait(0.5)

	# ── bought (ENDLESS_BOSS_PURCHASE_BUY): the forge button + count, the anvil can use
	_check("buy packet handled", _send(ProtoCmd.ENDLESS_BOSS_PURCHASE_BUY, {packID = 2, purchase = _purchase(1, {2: 1})}))
	await _wait(0.5)
	_check("bought: forge button (1), packs hidden, anvil full size", (tab.ui("_layoutBtnRoll") as Control).visible
		and (tab.ui("_txtRollAmount") as Label).text == "1" and not (tab.ui("_nodePayment") as Control).visible
		and is_equal_approx(tab.getStickBoxWidget().scale.x, 1.0) and tab.canRoll()
		and int(tab.getSelectedRollPack().packID) == 2)
	await _shot("ebpay_3_can_roll")

	# ── the roll (ENDLESS_BOSS_PURCHASE_USE): anvil -> chest open popup -> skip -> result popup -> claim
	var B := ProtoEnum.endless_boss.BuffType
	var newGears := _gears() + [
		{id = 10, type = 1, rarity = 2, level = 1, buffs = [{type = B.BuffAttack, value = 20}], upgradeCostPearl = 10, resetReceivePearl = 1},
		{id = 11, type = 2, rarity = 3, level = 1, buffs = [{type = B.BuffHP, value = 300}], upgradeCostPearl = 10, resetReceivePearl = 1}]
	_check("use packet handled", _send(ProtoCmd.ENDLESS_BOSS_PURCHASE_USE, {packID = 2, inventory = _inventory(newGears),
		inventoryIDs = [10, 11], gifts = [{itemId = IID.ENDLESS_BOSS_PEARL, amount = 60}],
		chestRewards = [{chestID = CHEST_ID, inventoryID = 10}, {chestID = CHEST_ID, inventoryID = 11}],
		purchase = _purchase(2, {})}))
	_check("rolling: skip shown, elements hidden", tab.getStickBoxWidget().isRolling()
		and (tab.ui("_layoutSkipShaking") as Control).visible)
	await _wait(1.0)
	await _shot("ebpay_4_rolling")
	var chestPopup = await _waitFor(func(): return tab.getStickBoxWidget()._openChestPopup != null, 5.0)
	_check("chest open popup", chestPopup)
	await _wait(0.8)
	await _shot("ebpay_5_chest_open")
	tab.getStickBoxWidget()._openChestPopup._onBtnSkipPressed()
	await _wait(1.0)
	var rp: EndlessBossPaymentResultPopup = tab.getResultPopup()
	_check("result popup: 2 gears (rarest first) + pearl", rp.visible and rp.getRewardWidgets().size() == 3
		and rp.getRewardWidgets()[0].get_meta(&"gearData").getRarityType() == 3
		and rp.getRewardWidgets()[2].getID() == IID.ENDLESS_BOSS_PEARL)
	_check("after the roll: 2/5, packs back", tab.ui("_txtRollTodayCount").getPlainString().contains("2/5")
		and (tab.ui("_nodePayment") as Control).visible and not tab.canRoll())
	await _wait(0.6)
	await _shot("ebpay_6_result")
	rp._onClaimPressed()
	await _wait(1.0)
	_check("claimed: result hidden, roll enabled", not rp.visible and tab._btnRollEnabled)

	# ── the chest rate popup (forge chest: the gear type choice) + the change gear type packet
	tab._onChestClicked(CHEST_ID)
	await _wait(0.8)
	var rate = tab.get_node_or_null("EndlessBossChestRatePopup")
	_check("chest rate popup from the tab", rate != null and rate.getItemID() == CHEST_ID)
	await _shot("ebpay_7_chest_rate")
	if rate:
		rate.hide_popup()
	await _wait(0.5)
	_check("change gear type packet", _send(ProtoCmd.ENDLESS_BOSS_PURCHASE_CHANGE_GEAR_TYPE, {chosenGearType = 2})
		and tab.getChosenGear().getType() == 2)

	# ── the Gold / Gem choice (ENDLESS_BOSS_PURCHASE_CHANGE_SHOP sent, the data changed)
	tab.showPopupExchangeCurrency()
	await _wait(0.6)
	await _shot("ebpay_8_exchange")
	tab._onChangeReward(0, IID.GEM, _OptionStub.new(IID.GEM, 5.0))
	_check("exchange: Gem chosen", payment.getCurrencyId() == IID.GEM and tab.getExchangeIcon().getID() == IID.GEM)

	# ── the daily max: comeback tomorrow
	_send(ProtoCmd.ENDLESS_BOSS_PURCHASE_BUY, {packID = 2, purchase = _purchase(5, {})})
	await _wait(0.4)
	_check("max: forge button grayed, no packs", tab.isMax() and (tab.ui("_layoutBtnRoll") as Control).visible
		and not (tab.ui("_nodePayment") as Control).visible)
	await _shot("ebpay_9_max")

	# ── the forge icon of the tab button opens the tab (from home)
	layer.gotoHomeTab()
	await _wait(0.5)
	var icon = layer._btnTabPayment.getPaymentIcon()
	_check("forge icon", icon != null)
	if icon:
		icon._onClicked()
		await _wait(0.5)
		_check("forge icon -> payment tab", tab.visible and (layer._btnTabPayment.ui("_imgBgrSelected") as Control).visible)
	return _fail


## Event33Views.RewardOptionWidget stand-in (getItemId / getItemAmount)
class _OptionStub extends RefCounted:
	var _id := 0
	var _amount := 0.0

	func _init(id: int, amount: float) -> void:
		_id = id
		_amount = amount

	func getItemId() -> int: return _id
	func getItemAmount() -> float: return _amount
