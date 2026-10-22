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

	# ── price tick
	var t := _now()
	net.onPriceTickResponse(_r("ResponsePriceTick", {result = OK, clock = _clock(), account = _account(5000),
		commodityPrices = [{commodity = 1, priceX10000 = 150000}, {commodity = 2, priceX10000 = 440000},
			{commodity = 3, priceX10000 = 240000}],
		news = [{kind = 1, publishUnixMs = t, fallbackText = "Tin nóng: dầu lên đỉnh mới"}]}))
	_check("price ticked", is_equal_approx(data.getItemById(1).getCurrentPrice(), 15.0))
	await _wait(1.2)
	await _shot("noc_2_tick")

	# ── tabs
	var T := NocIndexConstants.Tab
	for pair in [[T.NEWS, "_news", "noc_3_news"], [T.RANKING, "_ranking", "noc_4_ranking"], [T.FUNDING, "_funding", "noc_5_funding"]]:
		scene._switchTab(pair[0])
		await _wait(0.8)
		_check("tab " + pair[1], scene.get(pair[1]).visible)
		await _shot(pair[2])
	scene._switchTab(T.MARKET)
	await _wait(0.5)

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
	await _shot("noc_12_tut_market")
	tm.handleTradeButton(item, NocIndexConstants.TradeSide.BUY)
	_check("sandbox buy", item.getOwnedQty() >= 1 and tm._step == NocIndexConstants.TutorialStep.PRICE_UP)
	await _wait(3.0)
	_check("price at the top", is_equal_approx(item.getCurrentPrice(), 15.0))
	await _shot("noc_13_tut_price_up")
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

	tm.finish(false)
	await _wait(0.3)
	_check("tutorial torn down", not tm.isRunning() and not is_instance_valid(layer) or layer.is_queued_for_deletion())
	_check("body back in the scene", (scene.ui("_layoutBody") as Node).get_parent() != layer)
	scene.queue_free()
	await _wait(0.3)
	return _fail


func _findByClass(n: Node, cls: String) -> Node:
	if n.get_script() and n.get_script().get_global_name() == cls:
		return n
	for c in n.get_children():
		var r := _findByClass(c, cls)
		if r:
			return r
	return null

