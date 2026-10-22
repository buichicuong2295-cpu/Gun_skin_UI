## Event36Data — ported from src/game/event/event36/data/Event36Data.js
## Diving event: bet levels (token per dive, tiers with safe rate and pouch value), resource the pouch converts to,
## the dive in progress, tools, the token-spent milestone track (grand prize), free dives, ranking.
class_name Event36Data
extends RootEventData

var _selectedResourceItemId: int = 0
var _selectedBetLevelId: int = 0
var _pendingDiveBetLevelId: int = 0
var _hasPendingDiveBetLevelId := false
var _betLevels: Array = []  # Event36BetLevelData[]
var _resourcePrices: Array = []  # Event36ResourcePriceData[]
var _currentDive: Event36DiveStateData = null
var _tools: Event36ToolStateData = null
var _grandPrize: Event36GrandPrizeData = null
var _freeDiveRemaining: int = 0
var _minUserRanking: int = 0
var _isRanking := false
var _hasRankingReward := false
var _usersRanking: Array = []  # Event36UserRankingData[]
var _rankingRewards: Array = []  # ica.proto.common.RankingReward[]
var _lastActionResultCode: int = 0
var _lastDiveOutcome: int = 0
var _lastDiveResponseSerial: int = 0
var _lastMineDetectorResponseSerial: int = 0
var _lastActionRewards: Array = []  # EventGiftData[]


func _init() -> void:
	clearLogin()


func clearLogin() -> void:
	super()
	_resetContent()


func _resetContent() -> void:
	_selectedResourceItemId = 0
	_selectedBetLevelId = 0
	_pendingDiveBetLevelId = 0
	_hasPendingDiveBetLevelId = false
	_betLevels = []
	_resourcePrices = []
	_currentDive = null
	_tools = null
	_grandPrize = null
	_freeDiveRemaining = 0
	_minUserRanking = 0
	_isRanking = false
	_hasRankingReward = false
	_usersRanking = []
	_rankingRewards = []
	_lastActionResultCode = 0
	_lastDiveOutcome = 0
	_lastDiveResponseSerial = 0
	_lastMineDetectorResponseSerial = 0
	_lastActionRewards = []


## ica.proto.event36.ResponseInfo {info, unitPrice, hasRankingReward, isRanking}
func hydrateInfo(response) -> bool:
	if not response is Dictionary:
		return false
	if not hydrateContent(response.get("info"), true):
		return false
	setUnitPrice(Event36Constants.toNumber(response.get("unitPrice", 0)))
	setUnitToken(1)
	setIsRanking(response.get("isRanking", false))
	setHasRankingReward(response.get("hasRankingReward", false))
	EventBus.dispatchCustomEvent(Event36Constants.Event.UpdateInfo, self)
	return true


## ica.proto.event36.ResponseRankingInfo {minUser, users, rewards}
func hydrateRankingInfo(response) -> void:
	if not response is Dictionary:
		return
	setMinUserRanking(response.get("minUser", 0))
	var rankingRewards: Array = response.get("rewards", [])
	setRankingRewards(rankingRewards)
	var rewardsByRank := {}
	for rewardInfo in rankingRewards:
		var rewards := RewardItemData.createFromProtoObjectArr(rewardInfo.get("rewards", []))
		var from := int(Event36Constants.toNumber(rewardInfo.get("rankFrom", 0)))
		var to := int(Event36Constants.toNumber(rewardInfo.get("rankTo", 0)))
		for rank in range(from, to + 1):
			rewardsByRank[rank] = rewards
	var pbUsers: Array = (response.get("users", []) as Array).duplicate()
	pbUsers.sort_custom(func(a, b):
		var diff := Event36Constants.toNumber(b.get("score", 0)) - Event36Constants.toNumber(a.get("score", 0))
		if diff != 0:
			return diff < 0
		return Event36Constants.toNumber(a.get("lastUpdated", 0)) < Event36Constants.toNumber(b.get("lastUpdated", 0)))
	var users := []
	for index in pbUsers.size():
		var userData := Event36UserRankingData.createFromProtobufObj(pbUsers[index])
		userData.setRewards(rewardsByRank.get(index + 1, []))
		users.append(userData)
	setUsersRanking(users)


## ica.proto.common.DataGift[] -> EventGiftData[]
func parseDataGifts(rewards) -> Array:
	return Event36TierData.parseGifts(rewards)


## ica.proto.event36.ContentInfo
func hydrateContent(contentInfo, silent: bool = false) -> bool:
	if not contentInfo is Dictionary:
		return false
	setEnabled(true)
	setEXP(Event36Constants.toNumber(contentInfo.get("endTime", 0)))
	setToken(Event36Constants.toNumber(contentInfo.get("token", 0)))
	setSelectedResourceItemId(contentInfo.get("selectedResourceItemId", 0))
	setFreeDiveRemaining(contentInfo.get("freeDiveRemaining", 0))
	setBetLevels(_parseList(contentInfo.get("betLevels", []), Event36BetLevelData.createFromProtobuf))
	setSelectedBetLevelId(contentInfo.get("selectedBetLevelId", 0))
	setResourcePrices(_parseList(contentInfo.get("resourcePrices", []), Event36ResourcePriceData.createFromProtobuf))
	setCurrentDive(Event36DiveStateData.createFromProtobuf(contentInfo.get("currentDive")))
	setTools(Event36ToolStateData.createFromProtobuf(contentInfo.get("tools")))
	setGrandPrize(Event36GrandPrizeData.createFromProtobuf(contentInfo.get("milestoneTrack")))
	if not silent:
		EventBus.dispatchCustomEvent(Event36Constants.Event.UpdateInfo, self)
	return true


func _parseList(items, parser: Callable) -> Array:
	var result := []
	for item in (items if items is Array else []):
		var parsed = parser.call(item)
		if parsed:
			result.append(parsed)
	return result


## setToken also tells the views (UpdateToken)
func setToken(token: float) -> void:
	super(token)
	EventBus.dispatchCustomEvent(Event36Constants.Event.UpdateToken, _token)


func setTokenSilently(value) -> void:
	_token = Event36Constants.toNumber(value)


func earnToken(amount: float) -> void:
	amount = Event36Constants.toNumber(amount)
	if amount <= 0:
		return
	setToken(getToken() + amount)


func hasReddot() -> bool:
	if isRanking():
		return hasRankingReward()
	return hasFreeDiveRemaining() or hasEnoughTokenForMinBetLevel() or hasRankingReward()


## the event stays listed during its ranking phase
func isAvailable() -> bool:
	return isEnabled() and (getTimeLeft() > 0 or isRanking())


func hasFreeDiveRemaining() -> bool:
	return getFreeDiveRemaining() > 0


func hasEnoughTokenForMinBetLevel() -> bool:
	var minTokenPerTurn := getMinTokenPerTurn()
	return minTokenPerTurn > 0 and getToken() >= minTokenPerTurn


func getMinTokenPerTurn() -> float:
	var minTokenPerTurn := 0.0
	for betLevel in _betLevels:
		if not betLevel:
			continue
		var tokenPerTurn := Event36Constants.toNumber(betLevel.getTokenPerTurn())
		if tokenPerTurn <= 0:
			continue
		if minTokenPerTurn <= 0 or tokenPerTurn < minTokenPerTurn:
			minTokenPerTurn = tokenPerTurn
	return minTokenPerTurn


# ──────────────────────── config helper ────────────────────────

func getBetLevelInfoById(id) -> Event36BetLevelData:
	var i := int(Event36Constants.toNumber(id))
	for betLevel in _betLevels:
		if betLevel and betLevel.getID() == i:
			return betLevel
	return null


func getSelectedBetLevelInfo() -> Event36BetLevelData:
	return getBetLevelInfoById(_selectedBetLevelId)


func getTiersByBetLevelId(betLevelId) -> Array:
	var betLevel := getBetLevelInfoById(betLevelId)
	return betLevel.getTiers() if betLevel else []


func isFreeDiveBetLevel(betLevelId) -> bool:
	var betLevel := getBetLevelInfoById(betLevelId)
	return betLevel != null and betLevel.isFreeDive()


func getFreeDiveBetLevelInfo() -> Event36BetLevelData:
	for betLevel in _betLevels:
		if betLevel and betLevel.isFreeDive():
			return betLevel
	return null


func isSelectedBetLevelFreeDive() -> bool:
	return isFreeDiveBetLevel(_selectedBetLevelId)


func getCurrentDiveBetLevelInfo() -> Event36BetLevelData:
	if not _currentDive:
		return null
	return getBetLevelInfoById(_getCurrentDiveBetLevelId())


func isCurrentDiveFreeDive() -> bool:
	var betLevel := getCurrentDiveBetLevelInfo()
	return betLevel != null and betLevel.isFreeDive()


## betLevelId null: the selected bet level
func getTierInfoByIndex(index, betLevelId = null) -> Event36TierData:
	var betLevel := getBetLevelInfoById(betLevelId if betLevelId != null else _selectedBetLevelId)
	return betLevel.getTierInfoByIndex(index) if betLevel else null


func getResourcePriceInfoByItemId(itemId) -> Event36ResourcePriceData:
	var i := int(Event36Constants.toNumber(itemId))
	for priceInfo in _resourcePrices:
		if priceInfo and priceInfo.getItemId() == i:
			return priceInfo
	return null


func getSelectedResourcePriceInfo() -> Event36ResourcePriceData:
	return getResourcePriceInfoByItemId(_selectedResourceItemId)


## resourceItemId null: the selected resource
func getDisplayAmountByPouchGold(pouchGold, resourceItemId = null) -> float:
	var priceInfo := getResourcePriceInfoByItemId(resourceItemId if resourceItemId != null else _selectedResourceItemId)
	var price := priceInfo.getPrice() if priceInfo else 0.0
	if price <= 0:
		return 0
	return Event36Constants.toNumber(pouchGold) / price


# ──────────────────────── tier reward helper ────────────────────────

func getTierRewardInfo(betLevelId, tierIndex) -> Event36TierData:
	var betLevel := getBetLevelInfoById(betLevelId)
	return betLevel.getTierRewardInfoByTierIndex(tierIndex) if betLevel else null


func getFreeTierRewardInfo(tierIndex) -> Event36TierData:
	var freeBetLevel := getFreeDiveBetLevelInfo()
	return getTierRewardInfo(freeBetLevel.getID(), tierIndex) if freeBetLevel else null


## diveState null: the current dive; tierIndex null: the dive's current tier
func getTierRewardInfoForDive(diveState = null, tierIndex = null) -> Event36TierData:
	if diveState == null:
		diveState = _currentDive
	if not diveState:
		return null
	var targetTierIndex = tierIndex if tierIndex != null else diveState.getCurrentTier()
	return getTierRewardInfo(_getDiveBetLevelId(diveState), targetTierIndex)


func getTierRewardsByBetLevelId(betLevelId) -> Array:
	var betLevel := getBetLevelInfoById(betLevelId)
	var result: Array = betLevel.getTierRewards().duplicate() if betLevel else []
	result.sort_custom(func(a, b): return a.getTierIndex() < b.getTierIndex())
	return result


func getFreeTierRewards() -> Array:
	var freeBetLevel := getFreeDiveBetLevelInfo()
	return getTierRewardsByBetLevelId(freeBetLevel.getID()) if freeBetLevel else []


# ──────────────────────── milestone helper ────────────────────────

func getMilestoneInfoByIndex(index) -> Event36MilestoneData:
	var milestones: Array = _grandPrize.getMilestones() if _grandPrize else []
	var i := int(Event36Constants.toNumber(index))
	for milestone in milestones:
		if milestone and milestone.getIndex() == i:
			return milestone
	return null


func getNextMilestoneInfo() -> Event36MilestoneData:
	if not _grandPrize:
		return null
	var currentTokenSpent := _grandPrize.getCurrentAccumulate()
	for milestone in _grandPrize.getMilestones():
		if milestone and milestone.getRequireTokenSpent() > currentTokenSpent:
			return milestone
	return null


## the gifts of the milestones not reached yet that convert to the selected resource
func refreshMilestoneResourceRewards() -> void:
	if not _grandPrize:
		return
	var currentTokenSpent := _grandPrize.getCurrentAccumulate()
	for milestone in _grandPrize.getMilestones():
		if not milestone is Event36MilestoneData:
			continue
		var baseGifts: Array = milestone.getBaseGifts()
		if not milestone.isConvertByResource() or currentTokenSpent >= milestone.getRequireTokenSpent():
			continue
		milestone.setGifts(_convertMilestoneGiftsBySelectedResource(baseGifts))


func _convertMilestoneGiftsBySelectedResource(gifts: Array) -> Array:
	var converted := []
	var targetPriceInfo := getSelectedResourcePriceInfo()
	var targetItemId := targetPriceInfo.getItemId() if targetPriceInfo else 0
	var targetPrice := targetPriceInfo.getPrice() if targetPriceInfo else 0.0
	for gift in gifts:
		if not gift:
			continue
		var sourcePriceInfo := getResourcePriceInfoByItemId(gift.getID())
		if sourcePriceInfo and targetItemId != 0 and targetPrice > 0:
			var pouchGold: float = gift.getAmount() * sourcePriceInfo.getPrice()
			converted.append(EventGiftData.createWithData(targetItemId, pouchGold / targetPrice))
		else:
			converted.append(EventGiftData.createWithData(gift.getID(), gift.getAmount()))
	return converted


# ──────────────────────── ranking helper ────────────────────────

static func _myUserId() -> int:
	return int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))


func getRankingUserByUserId(userId) -> Event36UserRankingData:
	var id := int(Event36Constants.toNumber(userId))
	for user in _usersRanking:
		if user and user.getUserID() == id:
			return user
	return null


func getMyRankingUser() -> Event36UserRankingData:
	return getRankingUserByUserId(_myUserId())


## 1-based rank index; -1 when not found
func getRankIndexByUserId(userId) -> int:
	var id := int(Event36Constants.toNumber(userId))
	for i in _usersRanking.size():
		var user = _usersRanking[i]
		if user and user.getUserID() == id:
			return i + 1
	return -1


func getMyRankIndex() -> int:
	return getRankIndexByUserId(_myUserId())


func hasRanking() -> bool:
	return _usersRanking.size() > 0


# ──────────────────────── accessors ────────────────────────

func setSelectedResourceItemId(value) -> void:
	_selectedResourceItemId = int(Event36Constants.toNumber(value))
	refreshMilestoneResourceRewards()


func getSelectedResourceItemId() -> int: return _selectedResourceItemId
func setSelectedBetLevelId(value) -> void: _selectedBetLevelId = int(Event36Constants.toNumber(value))
func getSelectedBetLevelId() -> int: return _selectedBetLevelId


func setPendingDiveBetLevelId(value) -> void:
	_pendingDiveBetLevelId = int(Event36Constants.toNumber(value))
	_hasPendingDiveBetLevelId = true


func getPendingDiveBetLevelId() -> int: return _pendingDiveBetLevelId
func hasPendingDiveBetLevelId() -> bool: return _hasPendingDiveBetLevelId


func clearPendingDiveBetLevelId() -> void:
	_pendingDiveBetLevelId = 0
	_hasPendingDiveBetLevelId = false


func setBetLevels(value) -> void: _betLevels = value if value != null else []
func getBetLevels() -> Array: return _betLevels


func getTiers() -> Array:
	var betLevel := getSelectedBetLevelInfo()
	return betLevel.getTiers() if betLevel else []


func setResourcePrices(value) -> void: _resourcePrices = value if value != null else []
func getResourcePrices() -> Array: return _resourcePrices
func setCurrentDive(value: Event36DiveStateData) -> void: _currentDive = _normalizeDiveState(value)
func getCurrentDive() -> Event36DiveStateData: return _currentDive
func isDiving() -> bool: return _currentDive != null
func setTools(value: Event36ToolStateData) -> void: _tools = value
func getTools() -> Event36ToolStateData: return _tools


func getTierRewards() -> Array:
	return getTierRewardsByBetLevelId(_selectedBetLevelId)


func _getCurrentDiveBetLevelId() -> int:
	return _getDiveBetLevelId(_currentDive)


func _getDiveBetLevelId(diveState: Event36DiveStateData) -> int:
	var betLevelId := diveState.getBetLevelId() if diveState else 0
	if diveState and diveState.hasBetLevelId():
		return betLevelId
	if _hasPendingDiveBetLevelId:
		return _pendingDiveBetLevelId
	if _currentDive and _currentDive.hasBetLevelId():
		return _currentDive.getBetLevelId()
	return betLevelId if betLevelId else _selectedBetLevelId


func _normalizeDiveState(diveState: Event36DiveStateData) -> Event36DiveStateData:
	if not diveState:
		return null
	if diveState.hasBetLevelId():
		return diveState
	diveState.setBetLevelId(_getDiveBetLevelId(diveState))
	return diveState


func setGrandPrize(value: Event36GrandPrizeData) -> void:
	_grandPrize = value
	refreshMilestoneResourceRewards()


func getGrandPrize() -> Event36GrandPrizeData: return _grandPrize
func setFreeDiveRemaining(value) -> void: _freeDiveRemaining = int(Event36Constants.toNumber(value))
func getFreeDiveRemaining() -> int: return _freeDiveRemaining
func setMinUserRanking(value) -> void: _minUserRanking = int(Event36Constants.toNumber(value))
func getMinUserRanking() -> int: return _minUserRanking
func setIsRanking(value) -> void: _isRanking = bool(value)
func isRanking() -> bool: return _isRanking
func setHasRankingReward(value) -> void: _hasRankingReward = bool(value)
func hasRankingReward() -> bool: return _hasRankingReward
func setUsersRanking(value) -> void: _usersRanking = value if value != null else []
func getUsersRanking() -> Array: return _usersRanking
func setRankingRewards(value) -> void: _rankingRewards = value if value != null else []
func getRankingRewards() -> Array: return _rankingRewards
func setLastActionResultCode(value) -> void: _lastActionResultCode = int(Event36Constants.toNumber(value))
func getLastActionResultCode() -> int: return _lastActionResultCode
func setLastDiveOutcome(value) -> void: _lastDiveOutcome = int(Event36Constants.toNumber(value))
func getLastDiveOutcome() -> int: return _lastDiveOutcome
func increaseLastDiveResponseSerial() -> void: _lastDiveResponseSerial += 1
func getLastDiveResponseSerial() -> int: return _lastDiveResponseSerial
func increaseLastMineDetectorResponseSerial() -> void: _lastMineDetectorResponseSerial += 1
func getLastMineDetectorResponseSerial() -> int: return _lastMineDetectorResponseSerial
func setLastActionRewards(value) -> void: _lastActionRewards = value if value != null else []
func getLastActionRewards() -> Array: return _lastActionRewards


## Event36Popup._createDiveAnimationData (JS Object.create(data) with getCurrentDive / isDiving overridden): a
## shallow copy of this data whose current dive is `diveState` (isDiving() is then true)
func cloneWithDive(diveState: Event36DiveStateData) -> Event36Data:
	var copy := Event36Data.new()
	for p in get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			copy.set(p["name"], get(p["name"]))
	copy._currentDive = diveState
	return copy
