## NocIndexTradeAction — ported from the NocIndexTradeAction object of
## src/game/mini-game/menu/nocindex/view/market/NocIndexTradePopup.js
## One buy / sell order, shared by the trade popup and the quick buttons of the market slot (all in / sell all):
## quantity checks, "not enough candles" (-> funding tab), the tutorial sandbox, the request, the sell summary.
class_name NocIndexTradeAction
extends RefCounted

static var _pending := false


static func isPending() -> bool:
	return _pending


## false = not sent (busy / bad quantity / not enough candles: popup shown). onDone(ok) may run right away (tutorial)
static func submit(item: NocIndexData.Item, side: int, qty: int, onDone: Callable = Callable()) -> bool:
	if not item or _pending:
		return false
	if qty < 1:
		return false
	var data := NocIndexData.getInstance()
	var isBuy := side == NocIndexConstants.TradeSide.BUY
	if isBuy and qty * item.getCurrentPrice() > data.getDisplayCandle():
		showNotEnoughCandle()
		return false
	if not isBuy and qty > item.getOwnedQty():
		return false
	var info = null if isBuy else _createSellSuccessInfo(item, qty)  # before the item changes
	_pending = true
	var done := func(result, detail = null): _onResult(result, detail, side, qty, info, onDone)
	# tutorial sandbox: no request, the manager trades locally and answers SUCCESS
	if data.isTutorialActive():
		NocIndexTutorialManager.getInstance().handleSandboxTrade(item, side, qty, done)
		return true
	NocIndexNetworkHandler.getInstance().sendTradeRequest(item.getID(), side, qty, done)
	return true


static func _onResult(result: int, detail, side: int, _qty: int, info, onDone: Callable) -> void:
	_pending = false
	var ok := NocIndexConstants.isOk(result)
	if ok:
		if side == NocIndexConstants.TradeSide.SELL:
			var full = _completeSellSuccessInfo(info, detail)
			if full:
				_showSellSuccessPopup(full)
	elif result != ProtoEnum.nocindex.NocIndexResult.NOCINDEX_RESULT_NOT_ENOUGH_CANDLE:
		# not enough candles = the price moved while sending: silent
		PopupManager.inform(NocIndexConstants.failMessage(result))
	if onDone.is_valid():
		onDone.call(ok)


## "Đồng ý" -> close the trade popup + the funding tab
static func showNotEnoughCandle() -> void:
	var popup := NocIndexConfirmPopup.create()
	popup.setMessage(Localization.text("txt_noc_index_not_enough_candle"))
	popup.setYesCallback(_goFunding)
	popup.setSingleYes()
	popup.showPopup()


static func _goFunding() -> void:
	var scene = NocIndexManager.getInstance().getScene()
	if not scene:
		return
	var popup = scene.get_node_or_null(NocIndexTradePopup.SCENE_NAME)
	if popup:
		popup.hidePopup()
	scene._switchTab(NocIndexConstants.Tab.FUNDING)


static func _createSellSuccessInfo(item: NocIndexData.Item, qty: int) -> Dictionary:
	var price := item.getCurrentPrice()
	var avg := item.getAvgCost()
	var ranking := _readRankingSnapshot()
	var milestone := _readMilestoneSnapshot()
	return {itemId = item.getID(), itemName = item.getName(), itemIcon = item.getIcon(), qty = qty, price = price,
		candleAmount = qty * price, avgCost = avg, pnl = qty * (price - avg), pnlRate = (price - avg) / avg if avg > 0 else 0.0,
		scoreBefore = ranking.score, hasScoreBefore = ranking.hasScore, rankBefore = ranking.rank, scoreDelta = 0,
		mrpBefore = milestone.currentMrp, hasMrpBefore = milestone.hasMrp, capMrp = milestone.capMrp, deltaMrp = null,
		rankAfter = 0}


static func _completeSellSuccessInfo(info, detail):
	if not info:
		return null
	var ranking := _readRankingSnapshot()
	info.rankAfter = ranking.rank
	info.scoreAfter = ranking.score
	info.hasScoreAfter = ranking.hasScore
	info.scoreDelta = maxf(0, roundf(ranking.score - info.scoreBefore)) if info.hasScoreBefore and ranking.hasScore else 0
	var milestone := _readMilestoneSnapshot()
	var mrpAfter: float = float(detail.currentMrp) if detail and detail.get("currentMrp") != null else milestone.currentMrp
	info.mrpAfter = mrpAfter
	info.capMrp = float(detail.capMrp) if detail and detail.get("capMrp") != null else (milestone.capMrp if milestone.capMrp else info.capMrp)
	if detail and detail.get("deltaMrp") != null:
		info.deltaMrp = maxf(0, roundf(float(detail.deltaMrp)))
	elif info.hasMrpBefore and (milestone.hasMrp or (detail and detail.get("currentMrp") != null)):
		info.deltaMrp = maxf(0, roundf(mrpAfter - info.mrpBefore))
	else:
		info.deltaMrp = maxf(0, roundf(info.scoreDelta))
	return info


static func _readRankingSnapshot() -> Dictionary:
	var data := NocIndexData.getInstance()
	var rank := 0
	var score := 0.0
	var hasScore := false
	var summary = data.getRankingSummary()
	if summary:
		rank = summary.rank
		score = float(summary.score)
		hasScore = true
	# (the JS then reads getRank / getUserScore of getRankingSelf(), a plain {rank, score}: never used)
	if not hasScore and data.getRpToday() > 0:
		score = data.getRpToday()
		hasScore = true
	return {rank = rank, score = score, hasScore = hasScore}


static func _readMilestoneSnapshot() -> Dictionary:
	var ms := NocIndexData.getInstance().getMilestone()
	if not ms:
		return {currentMrp = 0.0, capMrp = 0.0, hasMrp = false}
	return {currentMrp = ms.getCurrentMrp(), capMrp = ms.getCapMrp(), hasMrp = true}


static func _showSellSuccessPopup(info: Dictionary) -> void:
	var popup := NocIndexSellSucessPopup.create()
	popup.setInfo(info)
	popup.showPopup()
