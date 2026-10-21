## MemberShipData — ported from src/game/member-ship/data/MemberShipData.js
## The player's card: level, expire time, cost (price per point unit), rating time, points (current / relegation /
## promotion / expiring), and every card level's info (MemberShipCardInfo).
class_name MemberShipData
extends RefCounted

const LEVEL_NOT_AVAILABLE := 0  # MEMBER_SHIP_CONSTANTS.LEVEL.NOT_AVAILABLE

static var _instance: MemberShipData = null

var _isAvailable := false
var _currentLevel := 1
var _expireTime := 0.0
var _cost := 0.0
var _ratingTime := 0.0
var _currentPoint := 0.0
var _relegationPoint := 1.0
var _promotionPoint := 1.0
var _expirePoint := 1.0
var _cardInfos: Array = []  # MemberShipCardInfo


static func getInstance() -> MemberShipData:
	if _instance == null:
		_instance = MemberShipData.new()
	return _instance


func clearOnLogin() -> void:
	_isAvailable = false
	_currentLevel = 1
	_expireTime = 0.0
	_cost = 0.0
	_ratingTime = 0.0
	_currentPoint = 0.0
	_relegationPoint = 1.0
	_promotionPoint = 1.0
	_expirePoint = 1.0
	_cardInfos = []


func isAvailable() -> bool: return _isAvailable
func setIsAvailable(b: bool) -> void: _isAvailable = b


func setCurrentLevel(level: int) -> void:
	_currentLevel = level if level != LEVEL_NOT_AVAILABLE else 1


func getCurrentLevel() -> int: return _currentLevel


## getRealCurrentLevel: the level when the card is active, else 0
func getRealCurrentLevel() -> int:
	return _currentLevel if isHavingCard() else 0


## (port alias of getRealCurrentLevel, used by the room / profile code)
func getCurrentCardLevel() -> int:
	return getRealCurrentLevel()


func setCost(cost: float) -> void: _cost = cost
func getCost() -> float: return _cost
func setRatingTime(t: float) -> void: _ratingTime = t
func getRatingTime() -> float: return _ratingTime
func setCurrentPoint(p: float) -> void: _currentPoint = p
func getCurrentPoint() -> float: return _currentPoint
func setRelegationPoint(p: float) -> void: _relegationPoint = p
func getRelegationPoint() -> float: return _relegationPoint
func setPromotionPoint(p: float) -> void: _promotionPoint = p
func getPromotionPoint() -> float: return _promotionPoint
func setExpirePoint(p: float) -> void: _expirePoint = p
func getExpirePoint() -> float: return _expirePoint
func setExpireTime(t: float) -> void: _expireTime = t
func getExpireTime() -> float: return _expireTime


func getRemainTime() -> float:
	return _expireTime - TimeUtil.now()


func setInfos(infos: Array) -> void: _cardInfos = infos
func getInfos() -> Array: return _cardInfos


func getCurrentMemberShipCardInfo() -> MemberShipCardInfo:
	return getMemberShipCardInfo(_currentLevel)


## the card info of that level, null when unknown
func getMemberShipCardInfo(cardId: int) -> MemberShipCardInfo:
	for c in _cardInfos:
		if c and c.getLevel() == cardId:
			return c
	return null


func isHavingCard() -> bool:
	return getRemainTime() > 0


## the current card's benefit value (0 without an active card, except COST)
func getCurrentBenefitBuff(benefitId: int) -> float:
	if not isHavingCard() and benefitId != MemberShipConstants.BENEFIT.COST:
		return 0.0
	var card := getCurrentMemberShipCardInfo()
	return card.getBenefitValue(benefitId) if card else 0.0


## the benefit value of the active card's level (level 0 without a card)
func getCurrentBenefitBuff2(benefitId: int) -> float:
	var level := _currentLevel if isHavingCard() else 0
	var card := getMemberShipCardInfo(level)
	return card.getBenefitValue(benefitId) if card else 0.0


func getMaxCardLevel() -> int:
	if _cardInfos.is_empty():
		return 0
	var card = _cardInfos[_cardInfos.size() - 1]
	return card.getLevel() if card else 0


## the highest level whose points are reached
func getLevelByPoint(point: float) -> int:
	if _cardInfos.is_empty():
		return 0
	var level := 0
	for c in _cardInfos:
		if c and c.getPoint() > point:
			break
		level = c.getLevel()
	return level


## the price to pay for the points missing (to keep the card, else to reach the next one)
func getPriceNeedToPay() -> float:
	var pointNeedToRelegate := _relegationPoint - _currentPoint
	var pointNeedToPromote := _promotionPoint - _currentPoint
	var pointNeedToPay := pointNeedToRelegate if pointNeedToRelegate > 0 else pointNeedToPromote
	var unit := getCurrentBenefitBuff(MemberShipConstants.BENEFIT.COST)
	if unit == 0:
		return INF if pointNeedToPay * _cost > 0 else 0.0  # (JS: x / 0)
	return pointNeedToPay * (_cost / unit)
