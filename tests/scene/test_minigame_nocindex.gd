## Offline test of NocIndex: fake server answers (decoded like the real ones) drive the scene: info (in session,
## 3 commodities, news, ranking, milestones) -> market -> price tick -> the 4 tabs -> the popups (trade suggest,
## free candles, ranking rewards, session result) -> the tutorial (welcome, candles, sandbox buy / sell, reward).
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_minigame_nocindex.gd [shot_dir]
extends Node

const OK := 1
const EV := NocIndexConstants.Event

var _fail := 0
var _shots := ""
var _resetTs := int(Time.get_unix_time_from_system() * 1000) + 3600000


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return false


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


## a server answer as the handler gets it (encode + decode: the defaults filled)
func _r(type: String, d: Dictionary) -> Dictionary:
	return Proto.decode("nocindex." + type, Proto.encode("nocindex." + type, d))


func _now() -> int:
	return int(NocIndexUtils.nowMs())


func _clock() -> Dictionary:
	var now := _now()
	return {sessionId = 501, sessionNo = 3, sessionsPerDay = 12, startUnixMs = now - 120000, endUnixMs = now + 480000,
		nextTickUnixMs = now + 20000, tickIndex = 6, dailyRankingResetUnixMs = _resetTs}


func _account(candle: int, tutorialDone: bool = true) -> Dictionary:
	return {candleBalance = candle, totalAssetCandle = candle + 3000, selectedRewardItemId = -2, inSession = true,
		rpToday = 420, freeSessionCandleAvailable = true, freeSessionCandleAmount = 1000,
		ranking = {rank = 4, score = 420}} if tutorialDone else {candleBalance = 0, totalAssetCandle = 0, inSession = true}


func _commodity(id: int, prices: Array, owned: int) -> Dictionary:
	var recent := []
	for i in prices.size():
		recent.append({tickIndex = i + 1, priceX10000 = prices[i] * 10000})
	return {commodity = id, previousPriceX10000 = prices[-2] * 10000, currentPriceX10000 = prices[-1] * 10000,
		position = {commodity = id, quantity = owned, averageCostX10000 = prices[0] * 10000} if owned > 0 else {},
		recentPrices = recent}


func _info(tutorial: Dictionary) -> Dictionary:
	var now := _now()
	var users := []
	for i in 6:
		users.append({userId = 900 + i, userName = "Player %d" % (i + 1), score = 2000 - i * 300, rank = i + 1})
	return _r("ResponseInfo", {
		result = OK, clock = _clock(), account = _account(5000),
		commodities = [_commodity(1, [11, 12, 10, 13, 14, 12], 100), _commodity(2, [50, 48, 47, 49, 46, 45], 0),
			_commodity(3, [20, 21, 22, 22, 23, 25], 40)],
		news = [{kind = 1, publishUnixMs = now - 60000, fallbackText = "Giá dầu tăng mạnh do căng thẳng nguồn cung"},
			{kind = 2, publishUnixMs = now - 30000, fallbackText = "Ngân hàng giảm lãi suất, cổ phiếu ngân hàng khởi sắc"}],
		ranking = {"self": {"rank": 4, "score": 420}, "users": users, "resetUnixMs": _resetTs,
			"rewardRules": [{rankFrom = 1, rankTo = 1, rewards = [{itemId = -2, amount = 500000}]},
				{rankFrom = 2, rankTo = 3, rewards = [{itemId = -2, amount = 200000}]},
				{rankFrom = 4, rankTo = 10, rewards = [{itemId = -2, amount = 50000}]}]},
		rewardPreview = {totalAssetCandle = 8000},
		config = {tickSeconds = 20, rankingRewardMinUsers = 5},
		rewardConversionRates = [{itemId = -2, exchangeRateX10000 = 1000000}, {itemId = -3, exchangeRateX10000 = 125000}],
		milestoneProgress = {currentMrp = 350, capMrp = 1000, milestones = [
			{milestoneId = 1, requiredMrp = 200, rewards = [{itemId = -2, amount = 20000}]},
			{milestoneId = 2, requiredMrp = 500, rewards = [{itemId = -3, amount = 10}]},
			{milestoneId = 3, requiredMrp = 1000, rewards = [{itemId = -2, amount = 100000}]}]},
		tutorialProgress = tutorial,
	})


func _gifts(list: Array) -> Array:
	return ItemGiftData.createFromDataGifts(list)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = 50
	me["userName"] = "Me"
	me["gold"] = 800000.0
	me["level"] = 230
	UserData.currentUserId = 50
	SystemModule.GAME_FUNCTION["NOCINDEX_FEATURE_ENABLED"] = true
	# a bare screen to host the scene (the scene is an overlay on the running screen)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.BINGO, func():
		var c := Control.new()
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		return c)
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.BINGO)
	await _wait(0.3)
	var net := NocIndexNetworkHandler.getInstance()
	var data := NocIndexData.getInstance()

	# ── info: in session, the tutorial already done
	net.onInfoResponse(_info({seen = true, started = true, candleGranted = true, rewardClaimed = true}))
	_check("info loaded", data.getItems().size() == 3 and data.isInSession())
	NocIndexManager.getInstance()._showScene()
	_check("scene opened", await _waitFor(func(): return NocIndexManager.getInstance().getScene() != null, 2.0))
	var scene = NocIndexManager.getInstance().getScene()
	await _wait(1.0)
	_check("market tab shown", is_instance_valid(scene._market) and scene._market.visible)
	_check("3 market slots", scene._market._slots().size() == 3)
	await _shot("noc_1_market")
	# the free candle badge (gift) bounces on the "Gọi vốn" tab's top corner, not above the tab bar
	data._freeCandleNextTime = 0
	scene._tabBar._syncBadgeFunding(data.isFreeCandleReady())
	await _wait(0.6)
	var fBadge: Control = scene._tabBar.ui("_badgeFunding")
	var fBtn: Control = scene._tabBar.ui("_btnFunding")
	var br := fBadge.get_global_rect()
	print("  badge ", br, " button ", fBtn.get_global_rect())
	_check("funding badge on its tab's corner", fBadge.visible and br.intersects(fBtn.get_global_rect())
		and br.get_center().y < fBtn.get_global_rect().get_center().y)

	# ── price tick
	var t := _now()
	net.onPriceTickResponse(_r("ResponsePriceTick", {result = OK, clock = _clock(), account = _account(5000),
		commodityPrices = [{commodity = 1, priceX10000 = 150000}, {commodity = 2, priceX10000 = 440000},
			{commodity = 3, priceX10000 = 240000}],
		news = [{kind = 1, publishUnixMs = t, fallbackText = "Tin nóng: dầu lên đỉnh mới"}]}))
	_check("price ticked", is_equal_approx(data.getItemById(1).getCurrentPrice(), 15.0))
	await _wait(1.2)
	await _shot("noc_2_tick")

	# ── the funding packs: the Gold / Diamond shop caches (ZLP + ATM) and the NocIndex tiers
	_seedShops()
	data.setPaymentPackages([{price = 20000.0, priceVnd = 20000.0, candleAmount = 200.0, goldAmount = 0, gemAmount = 0},
		{price = 50000.0, priceVnd = 50000.0, candleAmount = 500.0, goldAmount = 0, gemAmount = 0},
		{price = 100000.0, priceVnd = 100000.0, candleAmount = 1000.0, goldAmount = 0, gemAmount = 0}])

	# ── tabs
	var T := NocIndexConstants.Tab
	for pair in [[T.NEWS, "_news", "noc_3_news"], [T.RANKING, "_ranking", "noc_4_ranking"], [T.FUNDING, "_funding", "noc_5_funding"]]:
		scene._switchTab(pair[0])
		await _wait(0.8)
		_check("tab " + pair[1], scene.get(pair[1]).visible)
		await _shot(pair[2])
	_testFundingPay(scene)
	await _testRankingFewPlayers(scene)
	await _testRankingCheat(scene)
	scene._switchTab(T.MARKET)
	await _wait(0.5)
	await _testOffer(scene)
	await _testEmbeddedRankingClaim(scene)

	# ── popups
	scene._showTradeSuggestPopup(5000)
	await _wait(0.6)
	var sug = scene.get_node_or_null(NocIndexTradeSuggestPopup.SCENE_NAME)
	_check("trade suggest popup", sug != null and sug._cards.size() == 3)
	await _shot("noc_6_suggest")
	if sug:
		sug.hidePopup()
	await _wait(0.4)

	scene._showFreeCandlePopup(1000)
	await _wait(2.0)
	var free = scene.get_node_or_null(NocIndexFreeCandlePopup.SCENE_NAME)
	_check("free candle popup", free != null)
	await _shot("noc_7_free_candle")
	if free:
		free.hidePopup()
	await _wait(1.5)
	var sug2 = scene.get_node_or_null(NocIndexTradeSuggestPopup.SCENE_NAME)
	if sug2:
		sug2.hidePopup()

	scene._onDailyRankingClaimed({rank = 2, rewards = _gifts([{itemId = -2, amount = 200000}, {itemId = -3, amount = 5}])})
	await _wait(0.6)
	var rr = scene.get_node_or_null(NocIndexRankingRewardsPopup.SCENE_NAME)
	_check("ranking rewards popup", rr != null and rr._rewardCells.size() == 2 and (rr.ui("_imgTop") as Control).visible)
	await _shot("noc_8_ranking_rewards")
	if rr:
		rr.hidePopup()
	await _wait(1.0)

	scene._showSessionClaimDone({rewards = _gifts([{itemId = -2, amount = 150000}]), finalSessionCandle = 1500,
		openingCandleCapital = 1000, finalAssetCandle = 1500, settlementPnlCandle = 500, settlementPnlRateBps = 5000})
	await _wait(0.6)
	var res = scene.get_node_or_null(NocIndexRewardsPopup.SCENE_NAME)
	_check("session result popup", res != null and (res.ui("_txtPnl") as Label).text.begins_with("+500"))
	await _shot("noc_9_result")
	if res:
		res.hidePopup()
	await _wait(1.0)

	# ── tutorial (fresh account)
	net.onInfoResponse(_info({seen = false}))
	var tm := NocIndexTutorialManager.getInstance()
	tm.start(scene)
	await _wait(0.5)
	_check("tutorial running", tm.isRunning() and data.isTutorialActive() and data.getItems().size() == 1)
	var layer: NocIndexTutorialLayer = tm._layer
	_check("welcome shown", is_instance_valid(layer) and (layer.ui("_panelWelcome") as Control).visible)
	await _wait(2.5)
	await _shot("noc_10_tut_welcome")

	tm._onStart()
	net.onStartTutorialResponse(_r("ResponseStartTutorial", {result = OK, addedCandle = 10,
		account = {candleBalance = 10, totalAssetCandle = 10, inSession = true},
		tutorialProgress = {seen = true, started = true, candleGranted = true, startCandle = 10}}))
	_check("grant step", tm._step == NocIndexConstants.TutorialStep.GRANT_CANDLE)
	await _wait(4.0)
	_check("candle HUD lit", layer._highlights.size() == 1)
	await _shot("noc_11_tut_grant")

	tm._go(NocIndexConstants.TutorialStep.MARKET)
	await _wait(3.0)
	var item: NocIndexData.Item = data.getItems()[0]
	_check("sandbox at the bottom", is_equal_approx(item.getCurrentPrice(), 10.0))
	_check("body lit", layer._highlights.size() == 1 and layer._highlights[0].node == scene.ui("_layoutBody"))
	for i in 60:  # the hand comes after the tooltip typing
		if is_instance_valid(layer._hand):
			break
		await _wait(0.1)
	await _wait(0.3)
	await _shot("noc_12_tut_market")
	_check("hand on Tất tay", _handOn(layer, scene._marketTab.getFirstTradeButton(NocIndexConstants.TradeSide.BUY)))
	tm.handleTradeButton(item, NocIndexConstants.TradeSide.BUY)
	_check("sandbox buy", item.getOwnedQty() >= 1 and tm._step == NocIndexConstants.TutorialStep.PRICE_UP)
	await _wait(3.0)
	_check("price at the top", is_equal_approx(item.getCurrentPrice(), 15.0))
	await _shot("noc_13_tut_price_up")
	_check("hand on Bán sạch", _handOn(layer, scene._marketTab.getFirstTradeButton(NocIndexConstants.TradeSide.SELL)))
	tm.handleTradeButton(item, NocIndexConstants.TradeSide.SELL)
	await _wait(0.5)
	var sell = scene.get_node_or_null(NocIndexSellSucessPopup.SCENE_NAME)
	_check("sell success popup", sell != null and item.getOwnedQty() == 0)
	await _shot("noc_14_tut_sold")
	if sell:
		sell.hidePopup()
	await _wait(3.0)
	_check("reward step", tm._step == NocIndexConstants.TutorialStep.REWARD_MECHANIC)
	await _shot("noc_15_tut_reward")
	# the gift button: the embedded reward popup with the hand on Gold
	var bar := _findByClass(scene, "NocIndexRewardBar")
	if bar:
		bar._onOpen()
		await _wait(1.0)
		await _shot("noc_16_tut_reward_popup")
		# the embedded popup (csd: panel anchor 0.75) fits the screen, as in the JS
		var bg := (bar._chooseRewards as Node).find_child("_imgBg", true, false) as Control
		var r := bg.get_global_rect() if bg else Rect2()
		var w := get_viewport().get_visible_rect().size.x
		_check("reward popup inside the screen (%s, screen %d)" % [r, w], bg != null and r.position.x >= -1 and r.end.x <= w + 1)
		# real taps (pushed into the viewport): Gold where the hand points, then "Đổi" -> CLAIM (the popup's own
		# black layer was top_level: drawn over the popup and took these taps, the step could not go on)
		var popup: NocIndexChangeRewardPopup = bar._chooseRewards
		var gold = tm._rewardOption(popup, NocIndexConstants.RewardItemId.GOLD)
		await _tap(_center(gold.ui("_panelContainer")))
		await _wait(0.5)
		_check("real tap: Gold picked", popup._selectedItemId == NocIndexConstants.RewardItemId.GOLD)
		await _tap(_center(popup.ui("_btnDone")))
		await _wait(1.0)
		_check("real tap: Đổi -> CLAIM", tm._step == NocIndexConstants.TutorialStep.CLAIM)
		await _shot("noc_16b_tut_claim")

	tm.finish(false)
	await _wait(0.3)
	_check("tutorial torn down", not tm.isRunning() and not is_instance_valid(layer) or layer.is_queued_for_deletion())
	_check("body back in the scene", (scene.ui("_layoutBody") as Node).get_parent() != layer)

	# ── tutorial resumed (the candles already given): start() swaps the list for the sandbox one, then MARKET at once;
	# the hand must point at the rebuilt "Tất tay", not at the old list's place
	net.onInfoResponse(_info({seen = true, started = true, candleGranted = true, startCandle = 10}))
	tm.start(scene)
	var rlayer: NocIndexTutorialLayer = tm._layer
	_check("resume: MARKET", tm._step == NocIndexConstants.TutorialStep.MARKET)
	for i in 80:
		if is_instance_valid(rlayer) and is_instance_valid(rlayer._hand):
			break
		await _wait(0.1)
	await _wait(0.3)
	await _shot("noc_17_tut_resume_market")
	_check("resume: hand on Tất tay", _handOn(rlayer, scene._marketTab.getFirstTradeButton(NocIndexConstants.TradeSide.BUY)))
	tm.finish(false)
	await _wait(0.3)
	scene.queue_free()
	await _wait(0.3)
	return _fail


## a shop channel with packs (gold: price * 10, gems: price / 100)
func _channel(ch: int, shopType: int, prices: Array) -> PaymentChannelInfo:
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
	c.sortPackByPrice()
	return c


func _seedShops() -> void:
	var CH := ShopConstant.CHANNEL
	for t in [ShopConstant.SHOP_TYPE.SHOP_GOLD, ShopConstant.SHOP_TYPE.SHOP_DIAMOND]:
		var d: ShopModuleData = ShopModule.getInstance().getCacheShopData(t)
		d.setListChannelsData([_channel(CH.ZLP, t, [20000.0, 50000.0, 100000.0]), _channel(CH.ATM, t, [22000.0, 100000.0])])
		d.setDefaultChannel(CH.ZLP)


## the funding tab's payment (JS NocIndexFundingTab + NocIndexGiftRowBehavior): channels, the tier carousel, the
## gift row of the picked pack (the candles on _nodeSpine, the Gold / Gem selector), a channel switch keeps the tier
func _testFundingPay(scene) -> void:
	var fund = scene._funding
	var nodePay: NocIndexNodePay = fund.getNodePay()
	var row: NocIndexGiftRow = fund.getGiftRow()
	_check("funding: 2 pay channels, ZLP picked", fund.getChannelPanel().getChannelCnt() == 2
		and fund.getChannelPanel().getSelectedChannel() == ShopConstant.CHANNEL.ZLP)
	_check("funding: one pay button per tier (ZLP 20K / 50K / 100K)", nodePay.getButtons().size() == 3
		and nodePay.getSelectedButton() != null and nodePay.getSelectedButton().getPrice() == 20000.0)
	var main := row.getMainGiftCell()
	_check("funding: the main gift = the tier's candles", main != null and main.getAmount() == 200.0
		and main.get_parent() == fund.ui("_nodeSpine"))
	var ex := row.getExchangeIcon()
	_check("funding: the Gold / Gem selector (Gold 20K x 10)", ex != null and ex.getID() == ItemConstants.ITEM_ID.GOLD
		and ex.getAmount() == 200000.0 and row.getExchangeOptions().size() == 2)
	nodePay._onBtnNextClicked()
	nodePay._onSwitchButton()  # (the slide tween ends it)
	_check("funding: next pack -> 50K, its candles", nodePay.getSelectedButton().getPrice() == 50000.0
		and row.getMainGiftCell() != null and row.getMainGiftCell().getAmount() == 500.0)
	# ATM has no 50K pack (the 50K tier resolves to its 100K pack, merged with the 100K tier): the next tier up
	fund.getChannelPanel().onSelectChannel(ShopConstant.CHANNEL.ATM)
	_check("funding: ATM -> 2 buttons (22K, 100K), the 50K tier -> 100K", nodePay.getButtons().size() == 2
		and nodePay.getSelectedButton().getPrice() == 100000.0)
	fund.getChannelPanel().onSelectChannel(ShopConstant.CHANNEL.ZLP)
	_check("funding: back on ZLP the picked tier (100K) kept", nodePay.getSelectedButton().getPrice() == 100000.0)
	nodePay.selectIndex(0)
	nodePay._onSwitchButton()


## the NocIndex offer (PersonalizedOffer placement "nocindex"): routed from ProphecyManager's handler, the icon
## beside the header timer (market tab only), the repay popup (bonus, promos left), the 1st-pay icon -> funding tab
func _testOffer(scene) -> void:
	var T := NocIndexConstants.Tab
	var nm := NocIndexManager.getInstance()
	_check("offer: ProphecyManager routes placement nocindex here",
		ProphecyManager.Network._offerOwnerOfPlacement(NocIndexManager.OFFER_PLACEMENT) == nm)
	var offer := {offerID = 77, placement = "nocindex", variant = NocIndexOfferData.VARIANT_REPAY,
		expiresAtMillis = _now() + 600000, bonusPercent = 20, promoRemainingToday = 2, promoMaxPerDay = 3,
		priceVnd = 50000, price = 50000.0, giftTiers = [{priceVnd = 100000, gifts = [{itemId = 15, amount = 500}]},
			{priceVnd = 20000, gifts = [{itemId = 15, amount = 100}]}]}
	nm.onOfferResponse({placement = "nocindex", offers = [{offerID = 5, placement = "prophecy"}, offer]})
	var d := nm.getOffer()
	_check("offer parsed (repay)", d != null and d.getOfferId() == 77 and d.isRepay() and nm.isOwnOffer(77))
	if d == null:
		return
	_check("offer pack eligible from priceVnd", d.isPackEligible({priceVnd = 50000}) and not d.isPackEligible({priceVnd = 20000}))
	_check("offer gift by tier", d.getRewardsForPack({priceVnd = 50000})[0]["amount"] == 100
		and d.getRewardsForPack({priceVnd = 150000})[0]["amount"] == 500 and d.getRewardsForPack({priceVnd = 10000}).is_empty())
	await _wait(1.2)
	var icon: NocIndexOfferIcon = scene._iconOffer
	var hdr: NocIndexHeader = scene._header
	var timeBar: Control = hdr.ui("_imgTime")
	_check("offer icon shown on the market tab", is_instance_valid(icon) and icon.visible)
	_check("header timer moved right, the icon on its left", hdr._imgTimeShiftX > 0
		and icon.global_position.x < timeBar.get_global_rect().position.x)
	_check("offer icon countdown", (icon.ui("_txtTime") as Label).text != "")
	await _shot("noc_offer_1_icon")
	scene._switchTab(T.NEWS)
	await _wait(0.5)
	_check("offer icon hidden off the market tab, timer centred", not icon.visible and is_zero_approx(hdr._imgTimeShiftX))
	scene._switchTab(T.MARKET)
	await _wait(0.5)
	icon._onClicked()
	await _wait(0.8)
	var popup = scene.get_node_or_null(NocIndexOfferPopup.NAME)
	_check("repay offer: tap -> the offer popup", popup is NocIndexOfferPopup)
	if popup:
		_check("offer popup: bonus +20%, promos left 2/3", (popup.ui("_txtBonus") as Label).text == "+20%"
			and popup._txtPromo != null and popup._txtPromo.visible and popup._txtPromo.getString().contains("2/3"))
		_check("offer popup countdown", (popup.ui("_txtTimer") as Label).text != "")
		var pNode: NocIndexNodePay = popup.getNodePay()
		_check("offer popup: only the offer tiers (50K, 100K)", pNode != null and pNode.getButtons().size() == 2
			and pNode.getSelectedButton().getPrice() == 50000.0)
		_check("offer popup: candles of the pack + the offer's (500 + 100)",
			(popup.ui("_txtMainAmount") as Label).visible and (popup.ui("_txtMainAmount") as Label).text.contains("600"))
		await _shot("noc_offer_2_popup")
	nm.onSelectPaymentRewardResponse({offerID = 77, paymentRewardItemId = -3})
	_check("offer gold / gem pick from the server", nm.getOffer() and nm.getOffer().getSelectedPaymentRewardItemId() == -3)
	nm.onOfferResponse({placement = "nocindex", offers = []})
	await _wait(1.2)
	_check("offer gone: popup closed, icon hidden", (not is_instance_valid(popup) or not popup.is_inside_tree())
		and not icon.visible and nm.getOffer() == null)
	# a 1st-pay offer: the icon opens the funding tab
	offer["offerID"] = 78
	offer["variant"] = NocIndexOfferData.VARIANT_FIRST_PAY
	nm.onOfferResponse({placement = "nocindex", offers = [offer]})
	await _wait(0.3)
	icon._onClicked()
	await _wait(0.6)
	_check("1st-pay offer: tap -> funding tab", scene._currentTab == T.FUNDING
		and scene.get_node_or_null(NocIndexOfferPopup.NAME) == null)
	# the funding tab's offer panel: the 1st-pay frame + the offer icon in funding mode (not tappable)
	var fund = scene._funding
	var fIcon: NocIndexOfferIcon = fund._iconOffer
	_check("funding offer panel shown, 1st-pay frame", (fund.ui("_panelOffer") as Control).visible
		and (fund.ui("_imgFrame") as TextureRect).texture == ResMgr.getFrame(NocIndexFundingTab.OFFER_FRAME_1ST))
	_check("funding offer icon (funding mode)", is_instance_valid(fIcon) and fIcon._fundingMode and fIcon.visible)
	_check("funding: the offer candles of the 20K tier on the offer icon (100), the main cell the pack's own (200)",
		fIcon._candleAmount == 100.0 and (fIcon.ui("_panelCandle") as Control).visible
		and fund.getGiftRow().getMainGiftCell().getAmount() == 200.0)
	await _shot("noc_offer_3_funding")
	offer["variant"] = NocIndexOfferData.VARIANT_REPAY
	nm.onOfferResponse({placement = "nocindex", offers = [offer]})
	_check("funding offer panel: repay frame",
		(fund.ui("_imgFrame") as TextureRect).texture == ResMgr.getFrame(NocIndexFundingTab.OFFER_FRAME_REPAY))
	nm.onOfferResponse({placement = "nocindex", offers = []})
	_check("funding offer panel hidden without an offer", not (fund.ui("_panelOffer") as Control).visible)
	scene._switchTab(T.MARKET)
	await _wait(0.5)


## fewer players than rankingRewardMinUsers (the note shows): the podium stays inside _panelTop (it went above it,
## _podiumInitY read after the anchors moved); me alone at #1
func _testRankingFewPlayers(scene) -> void:
	var T := NocIndexConstants.Tab
	var net := NocIndexNetworkHandler.getInstance()
	var ranking := func(users: Array) -> Dictionary:
		return _r("ResponseRankingInfo", {result = OK, ranking = {"self": {"rank": 1, "score": 614}, "users": users,
			"resetUnixMs": _resetTs, "rewardRules": [{rankFrom = 1, rankTo = 1, rewards = [{itemId = -2, amount = 500000}]}]}})
	scene._switchTab(T.RANKING)
	net.onRankingInfoResponse(ranking.call([{userId = UserData.currentUserId, userName = "60224258", score = 614, rank = 1}]))
	await _wait(0.5)
	var rt: NocIndexRankingTab = scene._ranking
	var top: Control = rt.ui("_panelTop")
	var top1: Control = rt._nodeTop1
	var topRect := top.get_global_rect()
	var y1: float = top1.get_global_transform().origin.y
	_check("ranking few players: note shown", (rt.ui("_txtNote") as Control).visible)
	_check("ranking few players: top 1 shown inside the top panel", top1.visible and y1 > topRect.position.y
		and y1 <= topRect.end.y)
	await _shot("noc_4c_ranking_few_players")
	var users := []
	for i in 6:
		users.append({userId = 900 + i, userName = "Player %d" % (i + 1), score = 2000 - i * 300, rank = i + 1})
	net.onRankingInfoResponse(ranking.call(users))
	await _wait(0.3)


## the ranking tab's dev cheat (btnTool, non-live): NocIndexRankingCheat sends NOCINDEXRANKADD / NOCINDEXRANKFINISH
func _testRankingCheat(scene) -> void:
	var T := NocIndexConstants.Tab
	scene._switchTab(T.RANKING)
	await _wait(0.5)
	var rt: NocIndexRankingTab = scene._ranking
	var sent: Array = CheatModule.getInstance().getHandler().sentCommands
	_check("ranking cheat: btnTool shown (not live)", (rt.ui("btnTool") as Control).visible
		and (rt.ui("lbTool") as Label).text == "Cheat")
	rt._onTools()
	await _wait(0.6)
	var pc = PopupManager.getParentForPopup().get_node_or_null("NocIndexRankingCheat")
	_check("ranking cheat: popup shown", pc is NocIndexRankingCheat and (pc.ui("_txtSendEnd") as Label).text == "Kết thúc")
	if not pc is NocIndexRankingCheat:
		return
	pc._editAdd.text = "abc"
	pc._onAdd()
	_check("ranking cheat: junk score -> 100", sent.back() == "NOCINDEXRANKADD;100")
	pc._editAdd.text = "250"
	pc._onAdd100()
	# (sentCommands keeps the last 20) the 110 adds end with the suffix 109
	_check("ranking cheat: +100 bot = 110 distinct adds", sent.back() == "NOCINDEXRANKADD;250;109"
		and sent[sent.size() - 2] == "NOCINDEXRANKADD;250;108")
	await _shot("noc_4b_ranking_cheat")
	pc._editEnd.text = "30"
	pc._onEnd()
	_check("ranking cheat: finish", sent.back() == "NOCINDEXRANKFINISH;30")
	await _wait(0.5)


## the embedded ranking (RankingCommonPopup) claim: NocIndexManager.openAndClaimDailyRanking -> the scene on the
## ranking tab claims; the NocIndex popups / the system message box parent + z (JS 1d13026ebc / 482e308295)
func _testEmbeddedRankingClaim(scene) -> void:
	var T := NocIndexConstants.Tab
	var nm := NocIndexManager.getInstance()
	var data := NocIndexData.getInstance()
	data.setPendingDailyRankingReward({rewardId = 9, rank = 2, score = 10.0, rewards = [], ranking = null})
	nm.openAndClaimDailyRanking()
	await _wait(0.3)
	_check("embedded claim: ranking tab, claim sent, pending flag consumed", scene._currentTab == T.RANKING
		and scene._dailyClaimRequesting and not nm.hasOpenDailyRankingClaimPending())
	scene._dailyClaimRequesting = false
	# not in the session yet: the claim waits for the info
	data._inSession = false
	nm.openAndClaimDailyRanking()
	_check("embedded claim waits outside the session", nm.hasOpenDailyRankingClaimPending() and not scene._dailyClaimRequesting)
	data._inSession = true
	EventBus.dispatchCustomEvent(NocIndexConstants.Event.SessionEntered)
	await _wait(0.2)
	_check("embedded claim sent once the session is entered", scene._dailyClaimRequesting
		and not nm.hasOpenDailyRankingClaimPending())
	scene._dailyClaimRequesting = false
	data.clearPendingDailyRankingReward()
	nm.openAndClaimDailyRanking()
	_check("embedded claim: no pending reward -> nothing, flag cleared", not nm.hasOpenDailyRankingClaimPending()
		and not scene._dailyClaimRequesting)
	# the popups go above the offer popup, the message box above them
	var confirm := NocIndexConfirmPopup.showRemainTimeConfirm("txt_noc_index_claim_ranking", func(): pass)
	await _wait(0.3)
	_check("confirm popup in the scene at z 1030", is_instance_valid(confirm) and confirm.get_parent() == scene
		and confirm.z_index == NocIndexConfirmPopup.Z_ORDER and NocIndexConfirmPopup.Z_ORDER > NocIndexOfferPopup.Z_ORDER)
	await _shot("noc_offer_3b_confirm")
	NocIndexNetworkHandler.getInstance()._showFail(-1, "test")
	await _wait(0.3)
	var box := _findByClass(scene, "PopupInformWithEmo") as CanvasItem
	_check("system message box raised into the scene", box != null
		and box.z_index == NocIndexNetworkHandler.SYSTEM_MESSAGE_Z)
	await _shot("noc_offer_4_message_box")
	if box:
		box.queue_free()
	if is_instance_valid(confirm):
		confirm.queue_free()
	scene._switchTab(T.MARKET)
	await _wait(0.5)


func _findByClass(n: Node, cls: String) -> Node:
	if n.get_script() and n.get_script().get_global_name() == cls:
		return n
	for c in n.get_children():
		var r := _findByClass(c, cls)
		if r:
			return r
	return null


## the hand's point (its glow centre) inside the button, near its centre
func _handOn(layer: NocIndexTutorialLayer, btn: Control) -> bool:
	if not is_instance_valid(layer._hand) or not is_instance_valid(btn):
		return false
	var p := layer._hand.get_global_transform().origin
	var r := btn.get_global_rect()
	print("  hand ", p, " button centre ", r.get_center(), " size ", r.size)
	return p.distance_to(r.get_center()) < minf(r.size.x, r.size.y) * 0.35


func _center(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


## a press + release pushed into the viewport (the input path a finger takes)
func _tap(p: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = p
		e.global_position = p
		get_viewport().push_input(e, true)  # viewport (canvas) coordinates, not the scaled window's
		await get_tree().process_frame

