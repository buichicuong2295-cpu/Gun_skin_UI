## MemberShipData — ported subset of src/game/member-ship/data/MemberShipData.js (card level / expire time / cost)
## TODO(GĐ3): card infos, benefits, rating points.
class_name MemberShipData
extends RefCounted

const LEVEL_NOT_AVAILABLE := 0  # MEMBER_SHIP_CONSTANTS.LEVEL.NOT_AVAILABLE

static var _instance: MemberShipData = null

var _isAvailable := false
var _currentLevel := 1
var _expireTime := 0.0
var _cost := 0.0


static func getInstance() -> MemberShipData:
	if _instance == null:
		_instance = MemberShipData.new()
	return _instance


func isAvailable() -> bool: return _isAvailable
func setIsAvailable(b: bool) -> void: _isAvailable = b


func setCurrentLevel(level: int) -> void:
	_currentLevel = level if level != LEVEL_NOT_AVAILABLE else 1


func getCurrentLevel() -> int: return _currentLevel


func getCurrentCardLevel() -> int:
	return _currentLevel if isHavingCard() else 0


func setCost(cost: float) -> void: _cost = cost
func getCost() -> float: return _cost
func setExpireTime(t: float) -> void: _expireTime = t
func getExpireTime() -> float: return _expireTime


## TimeUtil.now(): Date.now() * 0.001
func getRemainTime() -> float:
	return _expireTime - Time.get_unix_time_from_system()


func isHavingCard() -> bool:
	return getRemainTime() > 0


## getCurrentBenefitBuff2(benefitId): the benefit value of the current card
## TODO(GĐ3): card infos (MemberShipCardInfo) are not ported yet -> 0
func getCurrentBenefitBuff2(_benefitId: int) -> float:
	return 0.0
