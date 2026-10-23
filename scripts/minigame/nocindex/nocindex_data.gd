## NocIndexData — ported from src/game/mini-game/menu/nocindex/data/NocIndexData.js
## (+ NocIndexItem.js, NocIndexNews.js, NocIndexMilestone.js, NocIndexTutorial.js, NocIndexUserRanking.js,
## NocIndexShopData.js as inner classes Item / News / Milestone / MilestoneProgress / Tutorial / UserRanking)
## Session clock, account (candles, RP, free candle), commodities, news, ranking, pending claims, milestone,
## tutorial, feature config.
class_name NocIndexData
extends RefCounted

static var _instance: NocIndexData = null

# session clock
var _sessionId := 0
var _sessionNo := 0
var _sessionsPerDay := 0
var _sessionStartTs := 0.0
var _sessionEndTs := 0.0
var _nextTickTs := 0.0
var _frozenRemainMs = null  # tutorial only
var _tickIndex := 0
var _enterClosed := false
var _dailyRankingResetTs := 0.0
# account
var _candleBalance := 0.0
var _totalAssetCandle := 0.0
var _selectedRewardItemId := 0
var _selectedPaymentRewardItemId := 0
var _inSession := false
var _rpToday := 0.0
var _freeSessionCandleAvailable := false
var _freeSessionCandleAmount := 0.0
var _freeCandleNextTime := 0.0
var _freeCandleAmount := 0.0
var _rankingSummary = null  # {rank, score}
var _baselineAsset := 0.0
# collections
var _items: Array = []
var _news: Array = []
var _rankingUsers: Array = []
var _rankingSelf = null  # {rank, score}
var _selfScoreSeen := -1
var _selfScoreSrc := ""
var _rankingRewardRules: Array = []
var _rankingResetTs := 0.0
var _rewardConversionRates: Array = []
var _paymentPackages: Dictionary = {}
# pending / preview / config
var _rewardPreview = null
var _pendingSessionClaim = null
var _pendingDailyRankingReward = null
var _milestone: MilestoneProgress = null
var _tutorial: Tutorial = null
var _tutorialActive := false
var _featureConfig = null
var _offer: NocIndexOfferData = null  # the 1st-pay / repay offer running
var _enabled := false


static func getInstance() -> NocIndexData:
	if _instance == null:
		_instance = NocIndexData.new()
	return _instance


func _init() -> void:
	clearLogin()


func clearLogin() -> void:
	_sessionId = 0
	_sessionNo = 0
	_sessionsPerDay = 0
	_sessionStartTs = 0
	_sessionEndTs = 0
	_nextTickTs = 0
	_frozenRemainMs = null
	_tickIndex = 0
	_enterClosed = false
	_dailyRankingResetTs = 0
	_candleBalance = 0
	_totalAssetCandle = 0
	_selectedRewardItemId = NocIndexConstants.RewardItemId.GOLD
	_selectedPaymentRewardItemId = NocIndexConstants.RewardItemId.GOLD
	_inSession = false
	_rpToday = 0
	_freeSessionCandleAvailable = false
	_freeSessionCandleAmount = 0
	_freeCandleNextTime = 0
	_freeCandleAmount = NocIndexConstants.FreeCandleFakeAmount
	_rankingSummary = null
	_baselineAsset = 0
	_items = []
	_news = []
	_rankingUsers = []
	_rankingSelf = null
	_selfScoreSeen = -1
	_selfScoreSrc = ""
	_rankingRewardRules = []
	_rankingResetTs = 0
	_rewardConversionRates = []
	_paymentPackages = {}
	_rewardPreview = null
	_pendingSessionClaim = null
	_pendingDailyRankingReward = null
	_milestone = null
	_tutorial = null
	_tutorialActive = false
	_featureConfig = null
	_offer = null
	_enabled = false


func setEnabled(v: bool) -> void:
	_enabled = v


func isAvailable() -> bool:
	return _enabled


# ──────────────────────── Session clock ────────────────────────

func setClock(clock) -> void:
	if not clock:
		return
	var newSessionId: int = clock.sessionId
	if newSessionId != _sessionId:
		_baselineAsset = 0
		if _sessionId != 0:
			_news = []
	_sessionId = newSessionId
	_sessionNo = clock.sessionNo
	_sessionsPerDay = clock.sessionsPerDay
	_sessionStartTs = clock.startUnixMs
	_sessionEndTs = clock.endUnixMs
	_nextTickTs = clock.nextTickUnixMs
	_tickIndex = clock.tickIndex
	_enterClosed = clock.enterClosed
	_dailyRankingResetTs = clock.dailyRankingResetUnixMs


## tutorial only: fake countdown times
func overrideSessionTimes(startTs: float, endTs: float, nextTickTs: float) -> void:
	_sessionStartTs = startTs
	_sessionEndTs = endTs
	_nextTickTs = nextTickTs


func getSessionId() -> int: return _sessionId
func getSessionNo() -> int: return _sessionNo
func getSessionsPerDay() -> int: return _sessionsPerDay
func getSessionStartTs() -> float: return _sessionStartTs
func getSessionEndTs() -> float: return _sessionEndTs
func getTickIndex() -> int: return _tickIndex
func isEnterClosed() -> bool: return _enterClosed
func getNextTickTs() -> float: return _nextTickTs


func getNextTickMs() -> float:
	return maxf(0, _nextTickTs - NocIndexUtils.nowMs())


func freezeSessionRemain(ms: float) -> void:
	_frozenRemainMs = maxf(0, int(ms))


func unfreezeSessionRemain() -> void:
	if _frozenRemainMs == null:
		return
	_sessionEndTs = NocIndexUtils.nowMs() + _frozenRemainMs
	_frozenRemainMs = null


func getSessionRemainMs() -> float:
	if _frozenRemainMs != null:
		return _frozenRemainMs
	if _sessionEndTs <= 0:
		return 0
	return maxf(0, _sessionEndTs - NocIndexUtils.nowMs())


func isSessionEndingSoon() -> bool:
	if _sessionEndTs <= 0:
		return false
	var remain := _sessionEndTs - NocIndexUtils.nowMs()
	return remain > 0 and remain <= NocIndexConstants.WarnRemainMs


# ──────────────────────── Account ────────────────────────

func setAccount(acc) -> void:
	if not acc:
		return
	_candleBalance = acc.candleBalance
	_totalAssetCandle = acc.totalAssetCandle
	if acc.selectedRewardItemId:
		_selectedRewardItemId = acc.selectedRewardItemId
	if acc.selectedPaymentRewardItemId:
		_selectedPaymentRewardItemId = acc.selectedPaymentRewardItemId
	_inSession = acc.inSession
	_rpToday = acc.rpToday
	_freeSessionCandleAvailable = acc.freeSessionCandleAvailable
	_freeSessionCandleAmount = acc.freeSessionCandleAmount
	_freeCandleNextTime = acc.freeCandleNextTime
	if acc.ranking:
		_rankingSummary = {rank = acc.ranking.rank, score = acc.ranking.score}
	# baseline = first total asset seen in the session (%change ~0 when opened)
	if _inSession and _baselineAsset <= 0 and _totalAssetCandle > 0:
		_baselineAsset = _totalAssetCandle


func getCandleBalance() -> float: return _candleBalance


func setCandleBalance(v: float) -> void:
	_candleBalance = maxf(0, int(v))


## spendable candles (HUD + buying power) = candle_balance
func getDisplayCandle() -> float:
	return _candleBalance


func getSelectedRewardItemId() -> int: return _selectedRewardItemId


func setSelectedRewardItemId(v: int) -> void:
	if v:
		_selectedRewardItemId = v


func getSelectedPaymentRewardItemId() -> int: return _selectedPaymentRewardItemId


func setRewardConversionRates(l: Array) -> void:
	_rewardConversionRates = l if l else []


func getRewardConversionRates() -> Array:
	return _rewardConversionRates


func getConversionRate(itemId: int) -> float:
	var r = getConversionRateConfig(itemId)
	return r.exchangeRateX10000 if r else 0.0


func getConversionRateConfig(itemId: int):
	for r in _rewardConversionRates:
		if r.itemId == itemId:
			return r
	return null


func setPaymentPackages(packages: Array) -> void:
	_paymentPackages = {}
	for pack in packages:
		var price: float = pack.price if pack else 0.0
		if not price:
			continue
		_paymentPackages[price] = {price = price, priceVnd = pack.priceVnd, candleAmount = pack.candleAmount,
			goldAmount = pack.goldAmount, gemAmount = pack.gemAmount}


func getPaymentPackages() -> Array:
	var l := _paymentPackages.values()
	l.sort_custom(func(a, b): return a.price < b.price)
	return l


## the biggest package priced at or under the pack's price
func getPaymentPackageForPack(pack):
	var price: float = float(pack.price) if pack else 0.0
	if not price:
		return null
	var best = null
	for c in _paymentPackages.values():
		if c.price <= price and (best == null or c.price > best.price):
			best = c
	return best


func isInSession() -> bool: return _inSession
func getRpToday() -> float: return _rpToday
func isFreeSessionCandleAvailable() -> bool: return _freeSessionCandleAvailable


func setFreeSessionCandleAvailable(v: bool) -> void:
	_freeSessionCandleAvailable = v


func getFreeSessionCandleAmount() -> float: return _freeSessionCandleAmount
func getFreeCandleNextTime() -> float: return _freeCandleNextTime


func setFreeCandleNextTime(v: float) -> void:
	_freeCandleNextTime = v


func getFreeCandleAmount() -> float: return _freeCandleAmount


func setFreeCandleAmount(v: float) -> void:
	if v > 0:
		_freeCandleAmount = v


func isFreeCandleReady() -> bool:
	if _freeSessionCandleAvailable:
		return true
	return not (_freeCandleNextTime > NocIndexUtils.nowMs())


func getRankingSummary(): return _rankingSummary


# ──────────────────────── Commodities / news ────────────────────────

func setItems(items: Array) -> void:
	_items = items


func getItems() -> Array: return _items


func getItemById(id: int) -> Item:
	for it in _items:
		if it.getID() == id:
			return it
	return null


func setNews(l: Array) -> void:
	_news = l
	_sortNewsNewestFirst()


func getNews() -> Array: return _news


func addNews(n: News) -> void:
	if not n:
		return
	_news.append(n)
	_sortNewsNewestFirst()
	if _news.size() > 50:
		_news.pop_back()


func _sortNewsNewestFirst() -> void:
	_news.sort_custom(func(a, b): return a.getPublishTs() > b.getPublishTs())


func countUnreadNews() -> int:
	var c := 0
	for n in _news:
		if not n.isRead():
			c += 1
	return c


func markAllNewsRead() -> void:
	for n in _news:
		n.setRead(true)


# ──────────────────────── Ranking ────────────────────────

## returns my ΔRP since the previous snapshot
func setRanking(users, self_, rewardRules) -> float:
	_rankingUsers = users if users else []
	_rankingSelf = self_
	_rankingRewardRules = rewardRules if rewardRules else []
	var info = getSelfRankingInfo()
	return trackSelfScore(info.score, info.src) if info else 0.0


func getUsersRanking() -> Array: return _rankingUsers
func getRankingSelf(): return _rankingSelf
func getRankingRewardRules() -> Array: return _rankingRewardRules


## my rank + score and where they came from: snapshot self > my row in the top list > account summary
func getSelfRankingInfo():
	if _rankingSelf:
		return {rank = _rankingSelf.rank, score = _rankingSelf.score, src = "snap"}
	var myId := UserData.currentUserId
	for i in _rankingUsers.size():
		var u: UserRanking = _rankingUsers[i]
		if u.getUserID() != myId:
			continue
		return {rank = u.getRank() if u.getRank() else i + 1, score = u.getUserScore(), src = "list"}
	if _rankingSummary:
		return {rank = _rankingSummary.rank, score = _rankingSummary.score, src = "acc"}
	return null


## RP already shown by another flow (sell): move the ΔRP mark so the next snapshot does not count it again
func bumpSelfScoreSeen(inc: float) -> void:
	var n := roundi(inc)
	if n > 0 and _selfScoreSeen >= 0:
		_selfScoreSeen += n


func trackSelfScore(score: float, src: String) -> float:
	var s := roundi(score)
	var prev := _selfScoreSeen
	var prevSrc := _selfScoreSrc
	_selfScoreSeen = s
	_selfScoreSrc = src
	if prev < 0 or prevSrc != _selfScoreSrc:
		return 0
	return s - prev


func setRankingResetTs(ts: float) -> void:
	if ts > 0 and _rankingResetTs > 0 and ts > _rankingResetTs:
		_selfScoreSeen = -1
		_selfScoreSrc = ""
	_rankingResetTs = ts


func getRankingResetTs() -> float:
	return _rankingResetTs if _rankingResetTs > 0 else _dailyRankingResetTs


## reward rules of the table on screen (the closed one while its reward waits)
func _displayRewardRules() -> Array:
	var p = _pendingDailyRankingReward
	var snap = p.ranking if p else null
	if snap and not snap.users.is_empty() and not snap.rules.is_empty():
		return snap.rules
	return _rankingRewardRules


func getRewardsByRank(rank: int) -> Array:
	for r in _displayRewardRules():
		if rank >= r.rankFrom and rank <= r.rankTo:
			return r.rewards
	return []


## Σ over the rules of (rankTo - rankFrom + 1) x amount of that item
func getRankingRewardTotal(itemId: int) -> float:
	var total := 0.0
	for r in _displayRewardRules():
		var slots: int = maxi(0, r.rankTo - r.rankFrom + 1)
		if slots < 1:
			continue
		for g in r.rewards:
			if g.getID() == itemId:
				total += slots * g.getAmount()
	return total


# ──────────────────────── Preview / pending / milestone / tutorial / config ────────────────────────

func setRewardPreview(v) -> void: _rewardPreview = v
func getRewardPreview(): return _rewardPreview
func setPendingSessionClaim(v) -> void: _pendingSessionClaim = v
func getPendingSessionClaim(): return _pendingSessionClaim
func clearPendingSessionClaim() -> void: _pendingSessionClaim = null
func setPendingDailyRankingReward(v) -> void: _pendingDailyRankingReward = v
func getPendingDailyRankingReward(): return _pendingDailyRankingReward
func clearPendingDailyRankingReward() -> void: _pendingDailyRankingReward = null
func setMilestone(v: MilestoneProgress) -> void: _milestone = v
func getMilestone() -> MilestoneProgress: return _milestone


func hasMilestoneClaimable() -> bool:
	return _milestone != null and _milestone.hasClaimable()


func setTutorial(v: Tutorial) -> void: _tutorial = v
func getTutorial() -> Tutorial: return _tutorial


func shouldRunTutorial() -> bool:
	return _tutorial != null and _tutorial.shouldRun()


func setTutorialActive(v: bool) -> void: _tutorialActive = v
func isTutorialActive() -> bool: return _tutorialActive


func setOffer(offer: NocIndexOfferData) -> void:
	_offer = offer


## the offer still running, null when none / over
func getOffer() -> NocIndexOfferData:
	if _offer and not _offer.isActive():
		_offer = null
	return _offer


func setFeatureConfig(cfg) -> void:
	_featureConfig = cfg
	if cfg and cfg.tickSeconds > 0:
		NocIndexConstants.PriceTickMs = cfg.tickSeconds * 1000


func getRankingRewardMinUsers() -> int:
	return _featureConfig.rankingRewardMinUsers if _featureConfig else 0


func getTopupMrpPerThousandVnd() -> int:
	return _featureConfig.topupMrpPerThousandVnd if _featureConfig else 0


func getTotalAsset() -> float:
	if _totalAssetCandle > 0:
		return _totalAssetCandle
	var s := _candleBalance
	for it in _items:
		s += it.getHoldingValue()
	return s


func getTotalAssetChangeRate() -> float:
	if _baselineAsset <= 0:
		return 0
	return (getTotalAsset() - _baselineAsset) / _baselineAsset


func hasReddot() -> bool:
	return shouldRunTutorial() or _pendingSessionClaim != null or _pendingDailyRankingReward != null \
		or hasMilestoneClaimable() or isFreeSessionCandleAvailable()


## NocIndexItem: one commodity (prices are price_x10000 ints; the display getters divide by PriceScale)
class Item extends RefCounted:
	var _id := 0
	var _name := ""
	var _icon := ""
	var _currentPriceX := 0
	var _previousPriceX := 0
	var _quantity := 0
	var _avgCostX := 0
	var _priceHistory: Array = []  # {tickIndex, priceX}

	func setID(v: int) -> void: _id = v
	func getID() -> int: return _id
	func setName(v: String) -> void: _name = v
	func getName() -> String: return _name
	func setIcon(v: String) -> void: _icon = v
	func getIcon() -> String: return _icon

	## dedup by tickIndex (seeded recent prices + current)
	func setCurrentPriceX(x: int, tickIndex: int) -> void:
		_currentPriceX = x
		if not _priceHistory.is_empty() and _priceHistory[-1].tickIndex == tickIndex:
			_priceHistory[-1].priceX = _currentPriceX
		else:
			pushPricePoint(tickIndex, _currentPriceX)

	func getCurrentPriceX() -> int: return _currentPriceX
	func getCurrentPrice() -> float: return _currentPriceX / float(NocIndexConstants.PriceScale)
	func setPreviousPriceX(x: int) -> void: _previousPriceX = x
	func setQuantity(v: int) -> void: _quantity = v
	func getOwnedQty() -> int: return _quantity
	func setAvgCostX(x: int) -> void: _avgCostX = x
	func getAvgCostX() -> int: return _avgCostX
	func getAvgCost() -> float: return _avgCostX / float(NocIndexConstants.PriceScale)

	func pushPricePoint(tickIndex: int, priceX: int) -> void:
		_priceHistory.append({tickIndex = tickIndex, priceX = priceX})
		if _priceHistory.size() > 120:
			_priceHistory.pop_front()

	func getPriceHistory() -> Array:
		var out := []
		for p in _priceHistory:
			out.append(p.priceX / float(NocIndexConstants.PriceScale))
		return out

	func getLastTickChangeRate() -> float:
		if _previousPriceX <= 0:
			return 0
		return float(_currentPriceX - _previousPriceX) / _previousPriceX

	func getHoldingValue() -> float: return _quantity * getCurrentPrice()
	func getCostBasis() -> float: return _quantity * getAvgCost()
	func getPnl() -> float: return getHoldingValue() - getCostBasis()

	func getPnlRate() -> float:
		var basis := getCostBasis()
		if basis <= 0:
			return 0
		return getPnl() / basis

	## optimistic update (tutorial sandbox)
	func applyBuy(qty: int, priceX: int) -> void:
		var newQty := _quantity + qty
		if newQty <= 0:
			return
		_avgCostX = roundi(float(_quantity * _avgCostX + qty * priceX) / newQty)
		_quantity = newQty

	func applySell(qty: int) -> void:
		_quantity = maxi(0, _quantity - qty)
		if _quantity == 0:
			_avgCostX = 0


class News extends RefCounted:
	var _kind := 0
	var _publishTs := 0.0
	var _content := ""
	var _read := false

	func setKind(v: int) -> void: _kind = v
	func getKind() -> int: return _kind
	func setPublishTs(v: float) -> void: _publishTs = v
	func getPublishTs() -> float: return _publishTs
	func setContent(v: String) -> void: _content = v
	func getContent() -> String: return _content
	func setRead(v: bool) -> void: _read = v
	func isRead() -> bool: return _read


## a mRP milestone (press-claim, server-side claimable flag)
class Milestone extends EventMilestoneData:
	var _claimable := false

	func setClaimable(v: bool) -> void: _claimable = v
	func isClaimable() -> bool: return _claimable
	func getRequiredMrp() -> float: return getAccumulate()


class MilestoneProgress extends EventGrandPrizeData:
	var _capMrp := 0.0

	func setCapMrp(v: float) -> void: _capMrp = v
	func getCapMrp() -> float: return _capMrp
	func getCurrentMrp() -> float: return getCurrentAccumulate()

	func getClaimableCount() -> int:
		var c := 0
		for m in _milestones:
			if m and m.isClaimable():
				c += 1
		return c

	func hasClaimable() -> bool: return getClaimableCount() > 0

	func getClaimableIds() -> Array:
		var ids := []
		for m in _milestones:
			if m and m.isClaimable():
				ids.append(m.getID())
		return ids


## onboarding state kept by the server
class Tutorial extends RefCounted:
	var _seen := false
	var _started := false
	var _candleGranted := false
	var _rewardClaimed := false
	var _startCandle := 0.0
	var _finalCandle := 0.0
	var _currentStep := 0

	func setSeen(v: bool) -> void: _seen = v
	func isSeen() -> bool: return _seen
	func setStarted(v: bool) -> void: _started = v
	func isStarted() -> bool: return _started
	func setCandleGranted(v: bool) -> void: _candleGranted = v
	func isCandleGranted() -> bool: return _candleGranted
	func setRewardClaimed(v: bool) -> void: _rewardClaimed = v
	func isRewardClaimed() -> bool: return _rewardClaimed
	func setStartCandle(v: float) -> void: _startCandle = v
	func getStartCandle() -> float: return _startCandle
	func setFinalCandle(v: float) -> void: _finalCandle = v
	func getFinalCandle() -> float: return _finalCandle
	func setCurrentStep(v: int) -> void: _currentStep = v
	func getCurrentStep() -> int: return _currentStep

	## run / resume unless finished or skipped (seen and not started)
	func shouldRun() -> bool:
		return not _rewardClaimed and (not _seen or _started)


## a row of the ranking (server rank on top of the event ranking row)
class UserRanking extends EventUserRankingData:
	var _rank := 0

	func setRank(v: int) -> void: _rank = v
	func getRank() -> int: return _rank

	## higher score first; then smaller server rank (0 = none, last); then smaller user id
	func compareTo(other: EventUserRankingData) -> float:
		var o: UserRanking = other
		if _userScore != o._userScore:
			return _userScore - o._userScore
		var myRank: float = _rank if _rank else INF
		var otherRank: float = o._rank if o._rank else INF
		if myRank != otherRank:
			return 1.0 if otherRank > myRank else -1.0
		return o._userId - _userId
