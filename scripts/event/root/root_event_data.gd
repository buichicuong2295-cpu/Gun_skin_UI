## RootEventData — ported from src/game/event/root/data/RootEventData.js
## EventRankingStatusBehavior (JS mixin) is EventRankingData (event_ranking_data.gd) extending this class.
class_name RootEventData
extends RefCounted

var _enabled := false  # ON/OFF flag
var _token: float = 0  # user token
var _exp: float = 0  # Unix time that event end (in seconds)
var _unitPrice: float = 0  # User pay with amount '_unitPrice' will get '_unitToken' tokens
var _unitToken: float = 0
var _nextCycleReadyAt: float = 0  # Unix time server cho phép request info cycle kế tiếp; 0 = không có hint


func isEnabled() -> bool: return _enabled
func setEnabled(enabled: bool) -> void: _enabled = enabled
func getToken() -> float: return _token
func setToken(token: float) -> void: _token = token
func getEXP() -> float: return _exp
func setEXP(exp: float) -> void: _exp = exp
func getUnitPrice() -> float: return _unitPrice
func setUnitPrice(unitPrice: float) -> void: _unitPrice = unitPrice
func getUnitToken() -> float: return _unitToken
func setUnitToken(unitToken: float) -> void: _unitToken = unitToken


## Chỉ lưu timestamp server trả; client không tự suy diễn lịch reset.
func setNextCycleReadyAt(nextCycleReadyAt: float) -> void:
	_nextCycleReadyAt = nextCycleReadyAt if nextCycleReadyAt else 0.0


func getNextCycleReadyAt() -> float:
	return _nextCycleReadyAt


## true nếu event hết hạn nhưng có server hint để chờ cycle kế tiếp.
func shouldWaitNextCycle(now: float = 0) -> bool:
	if not now:
		now = TimeUtil.now()
	return _nextCycleReadyAt > 0 and _exp <= now


## Get price 1 token
func getTokenPrice() -> float:
	return _unitPrice / _unitToken if _unitToken > 0 else _unitPrice


## Số giây còn lại đến khi event hết hạn.
func getTimeLeft() -> float:
	return _exp - TimeUtil.now()


## true nếu event đang bật và chưa hết hạn.
func isAvailable() -> bool:
	return isEnabled() and getTimeLeft() > 0


## Clear data before user enter event scene
func clearSession() -> void:
	pass


## Clear data before user login
func clearLogin() -> void:
	_enabled = false
	_token = 0
	_exp = 0
	_unitPrice = 0
	_unitToken = 0
	setNextCycleReadyAt(0)


func hasReddot() -> bool:
	return false


func hasItem(_id: int = 0) -> bool:
	return false


func getBonusPercent(_price: float) -> float:
	return 0


func earnToken(amount: float) -> void:
	if amount > 0:
		_token += amount
