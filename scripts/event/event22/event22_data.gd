## Event22Data — ported from src/game/event/event22/data/Event22Data.js (+ Event22ModeData.js, Event22MilestoneData.js
## through EventExchangeData). Ranking rewards come per rank (Event22RewardRanking = an ItemGiftData[] per rank).
class_name Event22Data
extends EventExchangeData

static var _instance: Event22Data = null

var _hasReward := false
var _cost: float = 1
var _rewards: Array = []  # Event22RewardRanking (ItemGiftData[] per rank)


static func getInstance() -> Event22Data:
	if _instance == null:
		_instance = Event22Data.new()
	return _instance


func _reset() -> void:
	super()
	_cost = 1


func setHasReward(hasReward: bool) -> void: _hasReward = hasReward
func hasReward() -> bool: return _hasReward
func setCost(cost: float) -> void: _cost = cost
func getCost() -> float: return _cost
func setRewardRanking(rewards: Array) -> void: _rewards = rewards
func getRewardRanking() -> Array: return _rewards


func milestonePrizeIsUnlocked(required: float) -> bool:
	return _grandPrize.getCurrentAccumulate() >= required


func hasReddot() -> bool:
	if _isRanking:
		return _hasReward
	var cost: float = max(_cost, getCurrentCost())
	return _token >= cost


func earnToken(amount: float) -> void:
	super(amount)
	var popup = Event22Module.getInstance().getPopup()
	if popup:
		popup.setToken(_token)


func getRankKey() -> String:
	return "Event22_Ranking_Index_"


func getNormalExchangeGifts(mode: ModeData) -> Array:
	return mode.filterByTokens(Event22Utils.getNormalTokenIds())


func getSpecialExchangeGifts(mode: ModeData) -> Array:
	return mode.filterByTokens(Event22Utils.getSpecialTokenIds())
