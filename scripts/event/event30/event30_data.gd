## Event30Data — ported from src/game/event/event30/data/Event30Data.js (+ Event30MapData, Event30ModeData,
## Event30ExchangeGiftData: EventExchangeData.MapData / ModeData / ExchangeGiftData; Event30GrandPrizeData /
## Event30MilestoneData are EventGrandPrizeData / EventMilestoneData: they add nothing but the protobuf readers)
class_name Event30Data
extends EventExchangeData


## (+ the ranking state, reset with the rest on login)
func _reset() -> void:
	super()
	_isRanking = false
	_hasRankingReward = false
	_minUserRanking = 0


func hasReddot() -> bool:
	if _isRanking:
		return _hasRankingReward
	if not _modes.is_empty() and _modes[0]:
		return _token >= _modes[0].getCost()
	return _token > 0


func earnToken(amount: float) -> void:
	super(amount)
	var popup = Event30Manager.getInstance().getPopup()
	if popup:
		popup.setToken(_token)


func getRankKey() -> String:
	return "Event30_Ranking_Index_"


func getNormalExchangeGifts(mode: ModeData) -> Array:
	return mode.filterByTokens(Event30Utils.getNormalTokenIds())


func getSpecialExchangeGifts(mode: ModeData) -> Array:
	return mode.filterByTokens(Event30Utils.getSpecialTokenIds())
