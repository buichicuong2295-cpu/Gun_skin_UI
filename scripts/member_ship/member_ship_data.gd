## MemberShipData — ported from src/game/member-ship/data/MemberShipData.js
## The player's membership: the current rank (member id = name / assets, rank = order), expire time, cost (price per
## point unit), rating time, points (3-month total to keep the rank, relegation / promotion / expiring points),
## and every rank's info (MemberShipCardInfo, sorted by rank).
class_name MemberShipData
extends RefCounted

const MEMBER_ID_NOT_AVAILABLE := 0  # MEMBER_SHIP_CONSTANTS.MEMBER_ID.NOT_AVAILABLE

static var _instance: MemberShipData = null

var _isAvailable := false
var _currentMemberId := 1  # the current rank's id (name / assets)
var _currentRank := 0  # the current rank's order (to compare)
var _expireTime := 0.0
var _cost := 0.0
var _ratingTime := 0.0
var _point3M := 0.0  # the 3-month point total (keeping the rank)
var _relegationPoint := 1.0
var _promotionPoint := 1.0
var _expirePoint := 1.0
var _cardInfos: Array = []  # MemberShipCardInfo, by rank


static func getInstance() -> MemberShipData:
	if _instance == null:
		_instance = MemberShipData.new()
	return _instance


func clearOnLogin() -> void:
	_isAvailable = false
	_currentMemberId = 1
	_currentRank = 0
	_expireTime = 0.0
	_cost = 0.0
	_ratingTime = 0.0
	_point3M = 0.0
	_relegationPoint = 1.0
	_promotionPoint = 1.0
	_expirePoint = 1.0
	_cardInfos = []


func isAvailable() -> bool: return _isAvailable
func setIsAvailable(b: bool) -> void: _isAvailable = b


func setCurrentMemberId(memberId: int) -> void:
	_currentMemberId = memberId if memberId != MEMBER_ID_NOT_AVAILABLE else 1


func getCurrentMemberId() -> int: return _currentMemberId
func setCurrentRank(rank: int) -> void: _currentRank = rank
func getCurrentRank() -> int: return _currentRank


## getRealCurrentMemberId: the member id when the card is active, else NOT_AVAILABLE
func getRealCurrentMemberId() -> int:
	return _currentMemberId if isHavingCard() else MEMBER_ID_NOT_AVAILABLE


## (deprecated aliases for the callers outside member_ship not moved to the member id yet: profile, streak)
func getCurrentLevel() -> int: return getCurrentMemberId()
func getRealCurrentLevel() -> int: return getRealCurrentMemberId()
func getCurrentCardLevel() -> int: return getRealCurrentMemberId()
func getCurrentPoint() -> float: return getPoint3M()


func setCost(cost: float) -> void: _cost = cost
func getCost() -> float: return _cost
func setRatingTime(t: float) -> void: _ratingTime = t
func getRatingTime() -> float: return _ratingTime
func setPoint3M(p: float) -> void: _point3M = p
## the 3-month point total, to keep the rank
func getPoint3M() -> float: return _point3M
## the 4-month point total, the current rank's points
func getPoint4M() -> float: return _point3M + _expirePoint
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


## the server sends them by rank already; sorted again so the packet order doesn't matter
func setInfos(infos: Array) -> void:
	_cardInfos = infos.duplicate()
	_cardInfos.sort_custom(func(a, b): return a.getRank() < b.getRank())


## the ranks, by rank
func getInfos() -> Array: return _cardInfos


func getCurrentMemberShipCardInfo() -> MemberShipCardInfo:
	return getMemberShipCardInfo(_currentMemberId)


## the rank info of that member id, null when unknown
func getMemberShipCardInfo(memberId: int) -> MemberShipCardInfo:
	for c in _cardInfos:
		if c and c.getMemberId() == memberId:
			return c
	return null


## the rank's index in the rank table, -1 when not there
func getRankIndex(memberId: int) -> int:
	for i in _cardInfos.size():
		var c = _cardInfos[i]
		if c and c.getMemberId() == memberId:
			return i
	return -1


## the rank's shown number, from 1 by rank (not the member id: the ids are not contiguous)
func getRankOrder(memberId: int) -> int:
	return getRankIndex(memberId) + 1


## the rank right above, NOT_AVAILABLE at the top
func getNextMemberId(memberId: int) -> int:
	var index := getRankIndex(memberId)
	if index < 0 or index >= _cardInfos.size() - 1:
		return MEMBER_ID_NOT_AVAILABLE
	return _cardInfos[index + 1].getMemberId()


## the rank right below, NOT_AVAILABLE at the bottom
func getPreviousMemberId(memberId: int) -> int:
	var index := getRankIndex(memberId)
	if index <= 0:
		return MEMBER_ID_NOT_AVAILABLE
	return _cardInfos[index - 1].getMemberId()


func isMaxRank(memberId: int) -> bool:
	var n := _cardInfos.size()
	return n > 0 and _cardInfos[n - 1].getMemberId() == memberId


func isHavingCard() -> bool:
	return getRemainTime() > 0


## the current card's benefit value (0 without an active card, except COST)
func getCurrentBenefitBuff(benefitId: int) -> float:
	if not isHavingCard() and benefitId != MemberShipConstants.BENEFIT.COST:
		return 0.0
	var card := getCurrentMemberShipCardInfo()
	return card.getBenefitValue(benefitId) if card else 0.0


## the benefit value of the active card's rank (NOT_AVAILABLE without a card)
func getCurrentBenefitBuff2(benefitId: int) -> float:
	var memberId := _currentMemberId if isHavingCard() else MEMBER_ID_NOT_AVAILABLE
	var card := getMemberShipCardInfo(memberId)
	return card.getBenefitValue(benefitId) if card else 0.0


## the member id of the top rank
func getMaxRankMemberId() -> int:
	if _cardInfos.is_empty():
		return MEMBER_ID_NOT_AVAILABLE
	var card = _cardInfos[_cardInfos.size() - 1]
	return card.getMemberId() if card else MEMBER_ID_NOT_AVAILABLE


## the member id of the highest rank these points reach
func getMemberIdByPoint(point: float) -> int:
	if _cardInfos.is_empty():
		return MEMBER_ID_NOT_AVAILABLE
	var memberId := MEMBER_ID_NOT_AVAILABLE
	for c in _cardInfos:
		if c and c.getPoint() > point:
			break
		memberId = c.getMemberId()
	return memberId


## the price to pay for the points missing (to keep the rank: 3 months, else to reach the next one: 4 months)
func getPriceNeedToPay() -> float:
	var pointNeedToRelegate := _relegationPoint - getPoint3M()
	var pointNeedToPromote := _promotionPoint - getPoint4M()
	var pointNeedToPay := pointNeedToRelegate if pointNeedToRelegate > 0 else pointNeedToPromote
	var unit := getCurrentBenefitBuff(MemberShipConstants.BENEFIT.COST)
	if unit == 0:
		return INF if pointNeedToPay * _cost > 0 else 0.0  # (JS: x / 0)
	return pointNeedToPay * (_cost / unit)
