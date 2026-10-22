## NocIndexNetworkHandler — ported from src/game/mini-game/menu/nocindex/network/NocIndexNetworkHandler.js
## Protobuf package nocindex (NOCINDEX_* commands): parse responses into NocIndexData, dispatch
## NocIndexConstants.Event.* on the EventBus. Requests serialise where the protocol has no request id
## (select reward type), dedupe the price poll (with a timeout) and the pending trade.
class_name NocIndexNetworkHandler
extends RootNetworkHandler

const LOG_TAG := "[NocIndexNetworkHandler]"
const SYSTEM_MESSAGE_Z := 1040  # JS 10040: above NocIndexConfirmPopup (1030)
## reply to NOCINDEX_PRICE_TICK lost after this long: allow a new request
const PRICE_REQUEST_TIMEOUT_MS := 6000
const EV := NocIndexConstants.Event

static var _instance: NocIndexNetworkHandler = null

var _priceRequestPending := false
var _priceRequestAtMs := 0
var _pendingTradeCallback: Callable = Callable()
var _selectRewardQueue: Array = []  # {rewardItemId, callback}
var _selectRewardRequestPending := false
var _paymentRewardRequestPending := false


static func getInstance() -> NocIndexNetworkHandler:
	if _instance == null:
		_instance = NocIndexNetworkHandler.new()
	return _instance


static func _decode(type: String, msg: PackedByteArray) -> Dictionary:
	return Proto.decode("nocindex." + type, InPacket.new(msg).getFlatBuffer())


func _emit(ev: String, data = null) -> void:
	EventBus.dispatchCustomEvent(ev, data)


func onGameMessage(id: int, msg: PackedByteArray) -> bool:
	match id:
		ProtoCmd.NOCINDEX_INFO: onInfoResponse(_decode("ResponseInfo", msg))
		ProtoCmd.NOCINDEX_ENTER_SESSION: onEnterSessionResponse(_decode("ResponseEnterSession", msg))
		ProtoCmd.NOCINDEX_SELECT_REWARD_TYPE: onSelectRewardTypeResponse(_decode("ResponseSelectRewardType", msg))
		ProtoCmd.NOCINDEX_SELECT_PAYMENT_REWARD: onSelectPaymentRewardResponse(_decode("ResponseSelectPaymentReward", msg))
		ProtoCmd.NOCINDEX_PRICE_TICK: onPriceTickResponse(_decode("ResponsePriceTick", msg))
		ProtoCmd.NOCINDEX_TRADE: onTradeResponse(_decode("ResponseTrade", msg))
		ProtoCmd.NOCINDEX_SESSION_SETTLED: _applySessionSettledResponse(_decode("ResponseSessionSettled", msg))
		ProtoCmd.NOCINDEX_CLAIM_SESSION_REWARD: onClaimSessionRewardResponse(_decode("ResponseClaimSessionReward", msg))
		ProtoCmd.NOCINDEX_RANKING_INFO: onRankingInfoResponse(_decode("ResponseRankingInfo", msg))
		ProtoCmd.NOCINDEX_CLAIM_DAILY_RANKING_REWARD: onClaimDailyRankingRewardResponse(_decode("ResponseClaimDailyRankingReward", msg))
		ProtoCmd.NOCINDEX_CLAIM_DAILY_FREE_CANDLE: onClaimDailyFreeCandleResponse(_decode("ResponseClaimDailyFreeCandle", msg))
		ProtoCmd.NOCINDEX_CLAIM_MILESTONE_REWARD: onClaimMilestoneRewardResponse(_decode("ResponseClaimMilestoneReward", msg))
		ProtoCmd.NOCINDEX_START_TUTORIAL: onStartTutorialResponse(_decode("ResponseStartTutorial", msg))
		ProtoCmd.NOCINDEX_SKIP_TUTORIAL: onSkipTutorialResponse(_decode("ResponseSkipTutorial", msg))
		ProtoCmd.NOCINDEX_CLAIM_TUTORIAL_REWARD: onClaimTutorialRewardResponse(_decode("ResponseClaimTutorialReward", msg))
		ProtoCmd.NOCINDEX_CANDLE_BALANCE_CHANGED: onCandleBalanceChangedPush(_decode("ResponseCandleBalanceChanged", msg))
		ProtoCmd.NOCINDEX_ERROR: onErrorPush(_decode("ResponseError", msg))
		_:
			return false
	return true


func onDisconnect() -> void:
	NocIndexManager.getInstance().clearInfoPreload()
	_priceRequestPending = false
	_pendingTradeCallback = Callable()
	_selectRewardQueue = []
	_selectRewardRequestPending = false
	_paymentRewardRequestPending = false
	# the tutorial overlay yields to the lost-connection popup
	if NocIndexTutorialManager._instance:
		NocIndexTutorialManager._instance.onDisconnect()


# ──────────────────────── Requests ────────────────────────

func sendInfoRequest() -> void:
	sendProtobuf(ProtoCmd.NOCINDEX_INFO)


## rewardItemId: conversion reward (0 keeps the previous choice)
func sendEnterSession(rewardItemId: int = 0) -> void:
	sendProtobuf(ProtoCmd.NOCINDEX_ENTER_SESSION, Proto.encode("nocindex.RequestEnterSession", {selectedRewardItemId = rewardItemId}))


## serialised: the response has no request id; callback(ok)
func sendSelectRewardType(rewardItemId: int, callback: Callable = Callable()) -> void:
	_selectRewardQueue.append({rewardItemId = rewardItemId, callback = callback})
	_sendNextSelectRewardType()


func _sendNextSelectRewardType() -> void:
	if _selectRewardRequestPending or _selectRewardQueue.is_empty():
		return
	_selectRewardRequestPending = true
	sendProtobuf(ProtoCmd.NOCINDEX_SELECT_REWARD_TYPE,
		Proto.encode("nocindex.RequestSelectRewardType", {rewardItemId = _selectRewardQueue[0].rewardItemId}))


func sendSelectPaymentReward(rewardItemId: int) -> void:
	if _paymentRewardRequestPending:
		return
	_paymentRewardRequestPending = true
	sendProtobuf(ProtoCmd.NOCINDEX_SELECT_PAYMENT_REWARD, Proto.encode("nocindex.RequestSelectPaymentReward", {rewardItemId = rewardItemId}))


## price snapshot when the tick countdown reaches 0; deduped, but a lost reply frees the flag after the timeout
func sendPriceUpdateRequest() -> void:
	var now := Time.get_ticks_msec()
	if _priceRequestPending and now - _priceRequestAtMs < PRICE_REQUEST_TIMEOUT_MS:
		return
	_priceRequestPending = true
	_priceRequestAtMs = now
	var data := NocIndexData.getInstance()
	sendProtobuf(ProtoCmd.NOCINDEX_PRICE_TICK, Proto.encode("nocindex.RequestPriceSnapshot",
		{sessionId = data.getSessionId(), lastClientTickIndex = data.getTickIndex()}))


## callback(result, detail); a second trade while one waits is refused locally (DUPLICATE_REQUEST)
func sendTradeRequest(commodity: int, side: int, qty: int, callback: Callable = Callable()) -> void:
	if _pendingTradeCallback.is_valid():
		if callback.is_valid():
			callback.call(ProtoEnum.nocindex.NocIndexResult.NOCINDEX_RESULT_DUPLICATE_REQUEST, null)
		return
	_pendingTradeCallback = callback if callback.is_valid() else func(_r, _d): pass
	var data := NocIndexData.getInstance()
	sendProtobuf(ProtoCmd.NOCINDEX_TRADE, Proto.encode("nocindex.RequestTrade",
		{sessionId = data.getSessionId(), commodity = commodity, side = side, quantity = qty}))


func _resetPendingTrade(_where: String) -> void:
	_pendingTradeCallback = Callable()


func _resolveTrade(result: int, detail = null) -> void:
	var cb := _pendingTradeCallback
	_pendingTradeCallback = Callable()
	if cb.is_valid():
		cb.call(result, detail)
	elif not NocIndexConstants.isOk(result) and result != ProtoEnum.nocindex.NocIndexResult.NOCINDEX_RESULT_NOT_ENOUGH_CANDLE:
		_showFail(result, "trade")


func sendRankingRequest(_reason: String = "") -> void:
	sendProtobuf(ProtoCmd.NOCINDEX_RANKING_INFO)


func sendClaimSessionReward(sessionId: int) -> void:
	sendProtobuf(ProtoCmd.NOCINDEX_CLAIM_SESSION_REWARD, Proto.encode("nocindex.RequestClaimSessionReward", {sessionId = sessionId}))


func sendClaimDailyRankingReward(rewardId: int) -> void:
	sendProtobuf(ProtoCmd.NOCINDEX_CLAIM_DAILY_RANKING_REWARD, Proto.encode("nocindex.RequestClaimDailyRankingReward", {rewardId = rewardId}))


## after entering the session (the server does not grant it on enter)
func sendClaimDailyFreeCandle() -> void:
	sendProtobuf(ProtoCmd.NOCINDEX_CLAIM_DAILY_FREE_CANDLE)


## 0 = every reached milestone
func sendClaimMilestoneReward(milestoneId: int = 0) -> void:
	sendProtobuf(ProtoCmd.NOCINDEX_CLAIM_MILESTONE_REWARD, Proto.encode("nocindex.RequestClaimMilestoneReward", {milestoneId = milestoneId}))


func sendStartTutorial() -> void:
	sendProtobuf(ProtoCmd.NOCINDEX_START_TUTORIAL)


func sendSkipTutorial() -> void:
	sendProtobuf(ProtoCmd.NOCINDEX_SKIP_TUTORIAL)


func sendClaimTutorialReward(rewardItemId: int) -> void:
	sendProtobuf(ProtoCmd.NOCINDEX_CLAIM_TUTORIAL_REWARD, Proto.encode("nocindex.RequestClaimTutorialReward", {rewardItemId = rewardItemId}))


# ──────────────────────── Responses ────────────────────────

## the whole state when the feature opens; result is the feature gate
func onInfoResponse(r: Dictionary) -> void:
	var data := NocIndexData.getInstance()
	if not NocIndexConstants.isOk(r.result):
		data.setEnabled(false)
		return
	data.setEnabled(true)
	data.setClock(_clock(r.clock))  # not _applyClock: setNews below replaces the list and NewsReceived follows
	data.setAccount(_account(r.account))
	data.setItems(_parseCommodities(r.commodities))
	data.setNews(_parseNewsList(r.news))
	_applyRanking(r.ranking)
	data.setRewardPreview(_rewardPreview(r.rewardPreview))
	data.setPendingSessionClaim(_pendingSessionClaim(r.pendingSessionClaim))
	data.setPendingDailyRankingReward(_pendingDailyRankingReward(r.pendingDailyRankingReward))
	data.setFeatureConfig(_featureConfig(r.config))
	data.setRewardConversionRates(_rewardConversionRates(r.rewardConversionRates))
	data.setPaymentPackages(_paymentPackages(r.paymentPackages))
	_applyMilestone(r.milestoneProgress)
	_applyTutorial(r.tutorialProgress)
	_emit(EV.InfoLoaded)
	_emit(EV.UpdateAsset)
	_emit(EV.NewsReceived)
	if data.getPendingSessionClaim():
		_emit(EV.SettleReceived, data.getPendingSessionClaim())
	if data.getPendingDailyRankingReward():
		_emit(EV.DailyRankingPending, data.getPendingDailyRankingReward())


func onEnterSessionResponse(r: Dictionary) -> void:
	if not NocIndexConstants.isOk(r.result):
		_showFail(r.result, "enterSession")
		return
	_resetPendingTrade("enterSession")
	var data := NocIndexData.getInstance()
	_applyClock(_clock(r.clock))
	data.setAccount(_account(r.account))
	data.setItems(_parseCommodities(r.commodities))
	data.setRewardPreview(_rewardPreview(r.rewardPreview))
	data.setPendingSessionClaim(_pendingSessionClaim(r.pendingSessionClaim))
	_applyMilestone(r.milestoneProgress)
	_emit(EV.SessionEntered)
	_emit(EV.InfoLoaded)
	_emit(EV.UpdateAsset)


func onSelectRewardTypeResponse(r: Dictionary) -> void:
	var pending = _selectRewardQueue.pop_front() if not _selectRewardQueue.is_empty() else null
	_selectRewardRequestPending = false
	var ok := NocIndexConstants.isOk(r.result)
	if not ok:
		_showFail(r.result, "selectRewardType")
	else:
		var data := NocIndexData.getInstance()
		data.setAccount(_account(r.account))
		data.setRewardPreview(_rewardPreview(r.rewardPreview))
		_emit(EV.RewardPreviewUpdated)
		_emit(EV.UpdateAsset)
	if pending and (pending.callback as Callable).is_valid():
		pending.callback.call(ok)
	_sendNextSelectRewardType()


func onSelectPaymentRewardResponse(r: Dictionary) -> void:
	_paymentRewardRequestPending = false
	if not NocIndexConstants.isOk(r.result):
		_showFail(r.result, "selectPaymentReward")
		return
	NocIndexData.getInstance().setAccount(_account(r.account))
	_emit(EV.UpdateAsset)
	_emit(EV.PaymentRewardUpdated)


func onPriceTickResponse(r: Dictionary) -> void:
	_priceRequestPending = false
	if not NocIndexConstants.isOk(r.result):
		if r.result == ProtoEnum.nocindex.NocIndexResult.NOCINDEX_RESULT_SESSION_ENDED:
			_resetPendingTrade("priceTickSessionEnded")
			_emit(EV.SessionEnded)
		return
	var data := NocIndexData.getInstance()
	_applyClock(_clock(r.clock))  # the session may roll between two polls
	data.setAccount(_account(r.account))
	var currentTick := data.getTickIndex()
	for p in r.commodityPrices:
		var item := data.getItemById(p.commodity)
		if item:
			item.setPreviousPriceX(item.getCurrentPriceX())
			item.setCurrentPriceX(p.priceX10000, currentTick)
	if not r.news.is_empty():
		var news := _parseNewsList(r.news)
		for j in range(news.size() - 1, -1, -1):
			data.addNews(news[j])
		_emit(EV.NewsReceived)
	if r.rewardPreview:
		data.setRewardPreview(_rewardPreview(r.rewardPreview))
	_emit(EV.PriceUpdated)
	_emit(EV.UpdateAsset)


func onTradeResponse(r: Dictionary) -> void:
	if not NocIndexConstants.isOk(r.result):
		_resolveTrade(r.result)
		return
	var data := NocIndexData.getInstance()
	var beforeCandle := data.getDisplayCandle()
	var beforeRp := data.getRpToday()
	data.setAccount(_account(r.account))
	# the sell popup flies its own "+N RP": the next ranking snapshot must not count it again
	data.bumpSelfScoreSeen(data.getRpToday() - beforeRp)
	if r.position:
		var item := data.getItemById(r.position.commodity)
		if item:
			item.setQuantity(r.position.quantity)
			item.setAvgCostX(r.position.averageCostX10000)
	if r.rewardPreview:
		data.setRewardPreview(_rewardPreview(r.rewardPreview))
	_applyMilestone(r.milestoneProgress)
	var ms := data.getMilestone()
	var detail := {
		commodity = r.position.commodity if r.position else 0,
		deltaSessionCandle = r.deltaSessionCandle,
		currentMrp = ms.getCurrentMrp() if ms else 0.0,
		capMrp = ms.getCapMrp() if ms else 0.0,
	}
	# selling raises the candles: the scene keeps the old number until the collect effect arrives
	var sellCandle := maxf(0, data.getDisplayCandle() - beforeCandle)
	_emit(EV.TradeExecuted, detail)
	_emit(EV.BalanceChanged, {sellCandle = sellCandle} if sellCandle > 0 else null)
	_emit(EV.UpdateAsset)
	_resolveTrade(r.result, detail)


func _applySessionSettledResponse(r: Dictionary) -> void:
	_priceRequestPending = false
	_resetPendingTrade("sessionSettled")
	var data := NocIndexData.getInstance()
	data.setAccount(_account(r.account))
	var claim = _pendingSessionClaim(r.pendingSessionClaim)
	data.setPendingSessionClaim(claim)
	_emit(EV.SettleReceived, claim)
	_emit(EV.UpdateAsset)


func onClaimSessionRewardResponse(r: Dictionary) -> void:
	if not NocIndexConstants.isOk(r.result):
		_emit(EV.SettleReceived, {claimFailed = true, result = r.result})
		_showFail(r.result, "claimSessionReward")
		return
	var data := NocIndexData.getInstance()
	data.setAccount(_account(r.account))
	_applyClock(_clock(r.clock))
	# the response has no settlement numbers: take them from the pending claim before clearing it
	var p = data.getPendingSessionClaim()
	data.clearPendingSessionClaim()
	var rewards := ItemGiftData.createFromDataGifts(r.rewards) if not r.rewards.is_empty() else []
	_emit(EV.SettleReceived, {
		rewards = rewards, claimed = true, settlementRp = r.settlementRp,
		finalSessionCandle = p.finalSessionCandle if p else 0,
		openingCandleCapital = p.openingCandleCapital if p else 0,
		finalAssetCandle = p.finalAssetCandle if p else 0,
		settlementPnlCandle = p.settlementPnlCandle if p else 0,
		settlementPnlRateBps = p.settlementPnlRateBps if p else 0,
	})
	_emit(EV.UpdateAsset)


func onRankingInfoResponse(r: Dictionary) -> void:
	if not NocIndexConstants.isOk(r.result):
		return
	var data := NocIndexData.getInstance()
	var scoreDelta := _applyRanking(r.ranking)
	data.setPendingDailyRankingReward(_pendingDailyRankingReward(r.pendingDailyRankingReward))
	_emit(EV.RankingUpdated, {scoreDelta = scoreDelta})
	if data.getPendingDailyRankingReward():
		_emit(EV.DailyRankingPending, data.getPendingDailyRankingReward())


func onClaimDailyRankingRewardResponse(r: Dictionary) -> void:
	if not NocIndexConstants.isOk(r.result):
		_emit(EV.DailyRankingClaimed, {claimFailed = true})
		_showFail(r.result, "claimDailyRankingReward")
		return
	var data := NocIndexData.getInstance()
	var p = data.getPendingDailyRankingReward()
	data.setAccount(_account(r.account))
	data.clearPendingDailyRankingReward()
	var rewards: Array = ItemGiftData.createFromDataGifts(r.rewards) if not r.rewards.is_empty() else (p.rewards if p else [])
	_emit(EV.DailyRankingClaimed, {rewards = rewards, rank = p.rank if p else 0, score = p.score if p else 0})
	_emit(EV.RankingUpdated)
	_emit(EV.UpdateAsset)


func onClaimDailyFreeCandleResponse(r: Dictionary) -> void:
	var data := NocIndexData.getInstance()
	if not NocIndexConstants.isOk(r.result):
		# already claimed today / not configured: the panel switches to its countdown, silently
		if r.account:
			data.setAccount(_account(r.account))
		else:
			data.setFreeSessionCandleAvailable(false)
		data.setFreeCandleNextTime(r.nextTime)
		_emit(EV.FreeCandleGranted, {granted = 0, failed = true})
		_emit(EV.UpdateAsset)
		return
	data.setAccount(_account(r.account))
	data.setFreeCandleNextTime(r.nextTime)
	if r.rewardPreview:
		data.setRewardPreview(_rewardPreview(r.rewardPreview))
	_applyMilestone(r.milestoneProgress)
	var granted: float = r.freeSessionCandleGranted
	data.setFreeCandleAmount(granted)
	_emit(EV.FreeCandleGranted, {granted = granted})
	_emit(EV.UpdateAsset)


func onClaimMilestoneRewardResponse(r: Dictionary) -> void:
	if not NocIndexConstants.isOk(r.result):
		return
	var data := NocIndexData.getInstance()
	data.setAccount(_account(r.account))
	var prog := _milestoneProgress(r.milestoneProgress)
	if prog:
		data.setMilestone(prog)
	var rewards := ItemGiftData.createFromDataGifts(r.rewards) if not r.rewards.is_empty() else []
	_emit(EV.MilestoneUpdated, {progress = prog, claimed = true, rewards = rewards})
	_emit(EV.UpdateAsset)


func onStartTutorialResponse(r: Dictionary) -> void:
	if not NocIndexConstants.isOk(r.result):
		_showFail(r.result, "startTutorial")
		return
	NocIndexData.getInstance().setAccount(_account(r.account))
	_applyTutorial(r.tutorialProgress)
	var added: float = r.addedCandle
	_emit(EV.BalanceChanged, {addedCandle = added} if added > 0 else null)
	_emit(EV.UpdateAsset)


func onSkipTutorialResponse(r: Dictionary) -> void:
	if not NocIndexConstants.isOk(r.result):
		_showFail(r.result, "skipTutorial")
		return
	NocIndexData.getInstance().setAccount(_account(r.account))
	_applyTutorial(r.tutorialProgress)
	_emit(EV.UpdateAsset)


func onClaimTutorialRewardResponse(r: Dictionary) -> void:
	if not NocIndexConstants.isOk(r.result):
		_showFail(r.result, "claimTutorialReward")
		return
	var data := NocIndexData.getInstance()
	data.setAccount(_account(r.account))
	if r.rewardPreview:
		data.setRewardPreview(_rewardPreview(r.rewardPreview))
	_applyTutorial(r.tutorialProgress)
	var rewards := ItemGiftData.createFromDataGifts(r.rewards) if not r.rewards.is_empty() else []
	_emit(EV.TutorialUpdated, {rewardClaimed = true, rewards = rewards})
	_emit(EV.UpdateAsset)


## candle balance pushed (funding / top up / admin): mRP gained = new - old milestone progress
func onCandleBalanceChangedPush(r: Dictionary) -> void:
	var data := NocIndexData.getInstance()
	data.setAccount(_account(r.account))
	if r.rewardPreview:
		data.setRewardPreview(_rewardPreview(r.rewardPreview))
	var before := data.getMilestone()
	var beforeMrp := before.getCurrentMrp() if before else 0.0
	var prog := _milestoneProgress(r.milestoneProgress)
	var addedMrp := maxf(0, prog.getCurrentMrp() - beforeMrp) if prog else 0.0
	# BalanceChanged before MilestoneUpdated: the scene locks the milestone bar for the fill first
	_emit(EV.BalanceChanged, {addedCandle = r.addedCandle, addedMrp = addedMrp})
	if prog:
		data.setMilestone(prog)
		_emit(EV.MilestoneUpdated, {progress = prog})
	_emit(EV.UpdateAsset)


func onErrorPush(r: Dictionary) -> void:
	push_warning("%s server error result=%s key=%s" % [LOG_TAG, r.result, r.messageKey])
	if _pendingTradeCallback.is_valid():
		_resolveTrade(r.result)
		return
	_clearPendingRequests()
	_showFail(r.result, "errorPush")


## a new opening drops a price request left from the previous one
func clearPriceRequestPending() -> void:
	_priceRequestPending = false
	_priceRequestAtMs = 0


func _clearPendingRequests() -> void:
	_priceRequestPending = false
	_paymentRewardRequestPending = false
	_selectRewardRequestPending = false
	var queued := _selectRewardQueue
	_selectRewardQueue = []
	for q in queued:
		if (q.callback as Callable).is_valid():
			q.callback.call(false)


# ──────────────────────── Parsers ────────────────────────

## setClock + NewsReceived when the session rolled (the news tab only listens to NewsReceived)
func _applyClock(clock) -> bool:
	var data := NocIndexData.getInstance()
	var prev := data.getSessionId()
	data.setClock(clock)
	var rolled := prev != 0 and data.getSessionId() != prev
	if rolled:
		_emit(EV.NewsReceived)
	return rolled


func _clock(c):
	if not c:
		return null
	return {sessionId = c.sessionId, sessionNo = c.sessionNo, sessionsPerDay = c.sessionsPerDay,
		startUnixMs = float(c.startUnixMs), endUnixMs = float(c.endUnixMs), nextTickUnixMs = float(c.nextTickUnixMs),
		tickIndex = c.tickIndex, enterClosed = c.enterClosed, dailyRankingResetUnixMs = float(c.dailyRankingResetUnixMs)}


func _account(a):
	if not a:
		return null
	return {candleBalance = float(a.candleBalance), totalAssetCandle = float(a.totalAssetCandle),
		selectedRewardItemId = a.selectedRewardItemId, selectedPaymentRewardItemId = a.selectedPaymentRewardItemId,
		inSession = a.inSession, rpToday = float(a.rpToday), freeSessionCandleAvailable = a.freeSessionCandleAvailable,
		freeSessionCandleAmount = float(a.freeSessionCandleAmount), freeCandleNextTime = float(a.freeSessionCandleNextTime),
		freeCandleAmount = float(a.freeSessionCandleAmount),
		ranking = _rankingSummary(a.ranking) if a.ranking else null}


func _rankingSummary(s) -> Dictionary:
	return {rank = s.rank, score = float(s.score)}


func _rewardConversionRates(l: Array) -> Array:
	var out := []
	for r in l:
		out.append({itemId = r.itemId, exchangeRateX10000 = float(r.exchangeRateX10000)})
	return out


func _paymentPackages(l: Array) -> Array:
	var out := []
	for p in l:
		out.append({price = float(p.price), priceVnd = float(p.priceVnd), candleAmount = float(p.candleAmount),
			goldAmount = float(p.goldAmount), gemAmount = float(p.gemAmount)})
	return out


func _rewardPreview(rp):
	if not rp:
		return null
	return {totalAssetCandle = float(rp.totalAssetCandle)}


func _pendingSessionClaim(p):
	if not p or not p.sessionId:
		return null
	return {sessionId = p.sessionId, finalSessionCandle = float(p.finalSessionCandle),
		openingCandleCapital = float(p.openingCandleCapital), finalAssetCandle = float(p.finalAssetCandle),
		settlementPnlCandle = float(p.settlementPnlCandle), settlementPnlRateBps = float(p.settlementPnlRateBps),
		rewards = ItemGiftData.createFromDataGifts(p.rewards) if not p.rewards.is_empty() else []}


func _pendingDailyRankingReward(p):
	if not p or not p.rewardId:
		return null
	return {rewardId = p.rewardId, rank = p.rank, score = float(p.score),
		rewards = ItemGiftData.createFromDataGifts(p.rewards) if not p.rewards.is_empty() else [],
		ranking = _parseRankingSnapshot(p.ranking)}


## a closed ranking table (not written into the live data)
func _parseRankingSnapshot(snap):
	if not snap:
		return null
	return {"users": _parseRankingUsers(snap.users), "self": _rankingSummary(snap.self) if snap.self else null,
		"rules": _parseRankingRewardRules(snap.rewardRules), "resetTs": float(snap.resetUnixMs)}


func _applyMilestone(mp) -> void:
	if not mp:
		return
	var prog := _milestoneProgress(mp)
	NocIndexData.getInstance().setMilestone(prog)
	_emit(EV.MilestoneUpdated, {progress = prog})


func _milestoneProgress(mp) -> NocIndexData.MilestoneProgress:
	if not mp:
		return null
	var prog := NocIndexData.MilestoneProgress.new()
	prog.setCurrentAccumulate(float(mp.currentMrp))
	prog.setCapMrp(float(mp.capMrp))
	var out := []
	for m in mp.milestones:
		var ms := NocIndexData.Milestone.new()
		ms.setID(m.milestoneId)
		ms.setAccumulate(float(m.requiredMrp))
		ms.setGifts(ItemGiftData.createFromDataGifts(m.rewards) if not m.rewards.is_empty() else [])
		ms.setClaimable(m.claimable)
		out.append(ms)
	prog.setMilestones(out)
	return prog


func _applyTutorial(tp) -> void:
	if not tp:
		return
	var prog := _tutorialProgress(tp)
	NocIndexData.getInstance().setTutorial(prog)
	_emit(EV.TutorialUpdated, {progress = prog})


func _tutorialProgress(tp) -> NocIndexData.Tutorial:
	if not tp:
		return null
	var t := NocIndexData.Tutorial.new()
	t.setSeen(tp.seen)
	t.setStarted(tp.started)
	t.setCandleGranted(tp.candleGranted)
	t.setRewardClaimed(tp.rewardClaimed)
	t.setStartCandle(float(tp.startCandle))
	t.setFinalCandle(float(tp.finalCandle))
	t.setCurrentStep(tp.currentStep)
	return t


func _featureConfig(cfg):
	if not cfg:
		return null
	return {tickSeconds = cfg.tickSeconds, rankingRewardMinUsers = cfg.rankingRewardMinUsers,
		topupMrpPerThousandVnd = cfg.topupMrpPerThousandVnd}


func _parseCommodities(l: Array) -> Array:
	var out := []
	for c in l:
		var it := NocIndexData.Item.new()
		it.setID(c.commodity)
		var cfg = NocIndexConstants.ItemConfig.get(c.commodity)
		it.setName(Localization.text(cfg.name) if cfg else "")
		it.setIcon(cfg.icon if cfg else "")
		it.setPreviousPriceX(c.previousPriceX10000)
		if c.position:
			it.setQuantity(c.position.quantity)
			it.setAvgCostX(c.position.averageCostX10000)
		for p in c.recentPrices:
			it.pushPricePoint(p.tickIndex, p.priceX10000)
		var curTick: int = c.recentPrices[-1].tickIndex if not c.recentPrices.is_empty() else NocIndexData.getInstance().getTickIndex()
		it.setCurrentPriceX(c.currentPriceX10000, curTick)
		out.append(it)
	return out


## text_key localized first, fallback_text when the key is missing
func _parseNews(p) -> NocIndexData.News:
	var n := NocIndexData.News.new()
	n.setKind(p.kind)
	n.setPublishTs(float(p.publishUnixMs))
	var text := ""
	if p.textKey != "":
		text = Localization.text(p.textKey)
		if text == p.textKey:
			text = p.fallbackText if p.fallbackText != "" else text
	else:
		text = p.fallbackText
	n.setContent(text)
	return n


func _parseNewsList(l: Array) -> Array:
	var out := []
	for p in l:
		out.append(_parseNews(p))
	return out


## returns my ΔRP
func _applyRanking(snap) -> float:
	if not snap:
		return 0
	var data := NocIndexData.getInstance()
	var users := _parseRankingUsers(snap.users)
	var rules := _parseRankingRewardRules(snap.rewardRules)
	var self_ = _rankingSummary(snap.self) if snap.self else null
	data.setRankingResetTs(float(snap.resetUnixMs))  # before the table: a new period drops the ΔRP mark
	return data.setRanking(users, self_, rules)


## RankingReward {rankFrom, rankTo, rewards: DataGift[]}
func _parseRankingRewardRules(l: Array) -> Array:
	var out := []
	for r in l:
		out.append({rankFrom = r.rankFrom, rankTo = r.rankTo,
			rewards = ItemGiftData.createFromDataGifts(r.rewards) if not r.rewards.is_empty() else []})
	return out


## sorted here: the views take the rank from the index
func _parseRankingUsers(l: Array) -> Array:
	var users := []
	for p in l:
		var u := NocIndexData.UserRanking.new()
		u.setUserID(p.userId)
		u.setUserName(p.userName)
		u.setUserScore(float(p.score))
		u.setRank(p.rank)
		users.append(u)
	users.sort_custom(func(a, b): return a.compareTo(b) > 0)
	return users


## PoolFunction.SYSTEM_SHOW_MESSAGE_BOX
func _showFail(result: int, where: String) -> void:
	print("%s <_showFail> %s result = %s" % [LOG_TAG, where, result])
	_raiseSystemMessageBox(PopupManager.inform(NocIndexConstants.failMessage(result)))


## the message box goes on top of the NocIndex popups (they sit in the NocIndex scene, above the popup layer):
## moved into the scene (NocIndexConfirmPopup.getPopupParent) at SYSTEM_MESSAGE_Z
func _raiseSystemMessageBox(messageBox: Node) -> void:
	if not is_instance_valid(messageBox):
		return
	var parent := NocIndexConfirmPopup.getPopupParent()
	if not is_instance_valid(parent):
		return
	if messageBox.get_parent() != parent:
		messageBox.reparent(parent, false)
	if messageBox is CanvasItem:
		(messageBox as CanvasItem).z_index = SYSTEM_MESSAGE_Z
