## VipData — ported from src/game/vip/data/VipData.js (+ VipInfo.js as Info, VipBenefit.js as Benefit / Gifts)
## The VIP packs from PROFILE_VIP_INFO_PROTO (vip.ResponseVipInfo): price, bonus, days, expiry, benefits, daily and
## instant gifts per gift type; the recommended pack, the selected daily gift type, daily gifts claimable.
## VipData.getInstance().hasVip() / getVipBenefitBonusValue(VipConstants.BENEFIT_*) / getPack(type).
class_name VipData
extends RefCounted

static var _instance: VipData = null

var _packs: Array = []  # Info
var _recommendType := VipConstants.TYPE_NONE
var _canClaimDailyGifts := false
var _selectedGiftType := 0
var _openShop := true


static func getInstance() -> VipData:
	if _instance == null:
		_instance = VipData.new()
	return _instance


func clearOnLogin() -> void:
	_packs = []
	_recommendType = VipConstants.TYPE_NONE
	_canClaimDailyGifts = false
	_selectedGiftType = 0
	_openShop = true


func getPacks() -> Array: return _packs
func setPacks(packs: Array) -> void: _packs = packs


## the 3 packs without data (not active)
func getDefaultPacks() -> Array:
	var packs := []
	for t in [VipConstants.TYPE_GOLD, VipConstants.TYPE_PLATINUM, VipConstants.TYPE_DIAMOND]:
		var p := Info.new()
		p.setType(t)
		p.setExpireTime(0)
		packs.append(p)
	return packs


func getRecommendType() -> int: return _recommendType


## NONE -> DIAMOND
func setRecommendType(type: int) -> void:
	_recommendType = VipConstants.TYPE_DIAMOND if type == VipConstants.TYPE_NONE else type


func canClaimDailyGifts() -> bool: return _canClaimDailyGifts
func setCanClaimDailyGifts(v: bool) -> void: _canClaimDailyGifts = v
func isOpenShop() -> bool: return _openShop
func setIsOpenShop(v: bool) -> void: _openShop = v
func getSelectedGiftType() -> int: return _selectedGiftType
func setSelectedGiftType(v: int) -> void: _selectedGiftType = v
func isAvailable() -> bool: return _packs.size() > 0


func hasVip() -> bool:
	for p in _packs:
		if p and p.isActive():
			return true
	return false


func getRecommendPack() -> Info:
	return getPack(_recommendType)


## the highest active pack, or the recommended one without VIP
func getPackShowFeature() -> Info:
	if not hasVip():
		return getRecommendPack()
	var type := 0
	var showPack: Info = null
	for p in _packs:
		if p and p.isActive() and p.getType() > type:
			type = p.getType()
			showPack = p
	return showPack


func getPack(type: int) -> Info:
	for p in _packs:
		if p and p.getType() == type:
			return p
	return null


func getTotalBonus() -> int:
	var v := 0
	for p in _packs:
		if p and p.isActive():
			v += p.getBonus()
	return v


## the daily gifts of the active packs merged per gift type (or the recommended pack's without VIP)
func getDailyGiftsAvailable() -> Array:
	if not hasVip():
		var rec := getPack(_recommendType)
		return rec.getDailyGifts() if rec else []
	var order := []
	var byType := {}
	for p in _packs:
		if not (p and p.isActive()):
			continue
		for g in p.getDailyGifts():
			var type: int = g.getType()
			if byType.has(type):
				byType[type].setGifts(ItemGiftData.mergeGift(byType[type].getGifts(), g.getGifts()))
			else:
				byType[type] = Gifts.create(type, g.getGifts())
				order.append(type)
	return order.map(func(t): return byType[t])


## the benefit summed over the active packs (the recommended pack's without VIP)
func getVipBenefitBonus(type: int) -> float:
	if not hasVip():
		var rec := getRecommendPack()
		if rec:
			var rb := rec.getBenefit(type)
			return rb.getValue() if rb else 0.0
	var v := 0.0
	for p in _packs:
		if p and p.isActive():
			var b: Benefit = p.getBenefit(type)
			if b:
				v += b.getValue()
	return v


## 0 without VIP
func getVipBenefitBonusValue(type: int) -> float:
	return getVipBenefitBonus(type) if hasVip() else 0.0


func hasBenefit(benefit: int) -> bool:
	for p in _packs:
		if p and p.getBenefit(benefit) != null:
			return true
	return false


## the VIP items (HUD frames, coupon in vn)
func hasItem(id: int) -> bool:
	return id in [ItemConstants.ITEM_ID.VIP_GOLD_HUD, ItemConstants.ITEM_ID.VIP_PLATINUM_HUD,
		ItemConstants.ITEM_ID.VIP_DIAMOND_HUD, ItemConstants.ITEM_ID.VIP_COUPON]


func hasVipType(type: int) -> bool:
	for p in _packs:
		if p and p.getType() == type and p.isActive():
			return true
	return false


## the last pack's VIP room benefit value (the gold needed)
func getMinGoldToJoinRoomVIP(roomBenefit: int) -> float:
	if _packs.is_empty():
		return 0
	var b: Benefit = _packs[-1].getBenefit(roomBenefit)
	return b.getValue() if b else 0.0


func canJoinVipRoom() -> bool:
	return _myGold() >= getMinGoldToJoinRoomVIP(VipConstants.BENEFIT_VIP_ROOM)


func getNearExpiredVips(maxRemainSec: float) -> Array:
	var res := []
	for p in _packs:
		var remain: float = p.getExpireTime() * 0.001 - TimeUtil.now()
		if remain > 0 and remain <= maxRemainSec:
			res.append(p)
	return res


## RoomConstants.ROOM_TYPE.VIP_PLATINUM (royal benefit + gold) or VIP_GOLD
func getActiveVipRoom() -> int:
	var royal := getVipBenefitBonusValue(VipConstants.BENEFIT_VIP_ROOM_ROYAL)
	if royal > 0 and _myGold() >= getMinGoldToJoinRoomVIP(VipConstants.BENEFIT_VIP_ROOM_ROYAL):
		return RoomConstants.ROOM_TYPE["VIP_PLATINUM"]
	return RoomConstants.ROOM_TYPE["VIP_GOLD"]


static func _myGold() -> float:
	return float(LobbyModule.getInstance().getMyUserInfo().get("gold", 0))


## VipInfo: one pack
class Info extends RefCounted:
	var _type := 0
	var _bonus := 0
	var _time := 0  # days
	var _expireTime := 0.0  # ms
	var _price := 0.0
	var _benefits: Array = []  # Benefit
	var _dailyGifts: Array = []  # Gifts
	var _instantGifts: Array = []  # Gifts

	static func createFromProto(o: Dictionary) -> Info:
		var info := Info.new()
		info.setType(int(o.get("group", 0)))
		info.setPrice(float(o.get("price", 0)))
		info.setBonus(int(o.get("bonus", 0)))
		info.setTime(int(o.get("day", 0)))
		info.setExpireTime(float(o.get("expireTime", 0)) * 1000)
		info.setBenefits(o.get("benefits", []).map(func(b):
			return Benefit.create(int(b.get("benefitType", 0)), float(b.get("benefitValue", 0)))))
		info.setDailyGifts(o.get("dailyGifts", []).map(func(g): return Gifts.createFromProto(g)))
		info.setInstantGifts(o.get("instantGifts", []).map(func(g): return Gifts.createFromProto(g)))
		return info

	func getType() -> int: return _type
	func setType(v: int) -> void: _type = v
	func getBonus() -> int: return _bonus
	func setBonus(v: int) -> void: _bonus = v
	## seconds
	func getTime() -> int: return _time * 24 * 60 * 60
	func getDays() -> int: return _time
	func setTime(v: int) -> void: _time = v
	func getExpireTime() -> float: return _expireTime
	func setExpireTime(v: float) -> void: _expireTime = v
	func getPrice() -> float: return _price
	func setPrice(v: float) -> void: _price = v
	func getBenefits() -> Array: return _benefits
	func setBenefits(v: Array) -> void: _benefits = VipUtils.sortBenefits(v)
	func getDailyGifts() -> Array: return _dailyGifts
	func setDailyGifts(v: Array) -> void: _dailyGifts = v
	func getInstantGifts() -> Array: return _instantGifts
	func setInstantGifts(v: Array) -> void: _instantGifts = v

	func getDailyGiftByType(type: int) -> Array:
		for g in _dailyGifts:
			if g.getType() == type:
				return g.getGifts()
		return []

	func getCurrentDailyGifts() -> Array:
		return getDailyGiftByType(VipData.getInstance().getSelectedGiftType())

	func getCurrentDailyGiftsNumber() -> float:
		var total := 0.0
		for g in getCurrentDailyGifts():
			total += g.getAmount()
		return total

	func getInstantGiftByType(type: int) -> Array:
		for g in _instantGifts:
			if g.getType() == type:
				return g.getGifts()
		return []

	func getCurrentInstantGifts() -> Array:
		return getInstantGiftByType(VipData.getInstance().getSelectedGiftType())

	## daily gifts x days + instant gifts (coupons left out)
	func getCurrentTotalGifts(_instantBonusPercent: float = 0) -> float:
		var total := 0.0
		for g in getCurrentDailyGifts():
			if g.getID() != ItemConstants.ITEM_ID.VIP_COUPON:
				total += g.getAmount() * _time
		for g in getCurrentInstantGifts():
			if g.getID() != ItemConstants.ITEM_ID.VIP_COUPON:
				total += g.getAmount()
		return total

	## seconds (local clock, as the JS)
	func getTimeLeft() -> float:
		return _expireTime * 0.001 - Time.get_unix_time_from_system()

	func isActive() -> bool:
		return getTimeLeft() > 0

	func getBenefit(type: int) -> Benefit:
		for b in _benefits:
			if b and b.getType() == type:
				return b
		return null


## VipBenefit
class Benefit extends RefCounted:
	var _type := VipConstants.BENEFIT_NONE
	var _value := 0.0

	static func create(type: int, value: float) -> Benefit:
		var b := Benefit.new()
		b._type = type
		b._value = value
		return b

	func getType() -> int: return _type
	func setType(v: int) -> void: _type = v
	func getValue() -> float: return _value
	func setValue(v: float) -> void: _value = v


## VipGifts: the gifts of one gift type (+ bonus percent 0-1, coupons excluded)
class Gifts extends RefCounted:
	var _type := 0
	var _gifts: Array = []  # ItemGiftData
	var _bonusPercent := 0.0

	static func create(type: int, gifts: Array) -> Gifts:
		var g := Gifts.new()
		g._type = type
		g._gifts = gifts
		return g

	static func createFromProto(o: Dictionary) -> Gifts:
		return Gifts.create(int(o.get("rewardType", 0)), ItemGiftData.createFromDataGifts(o.get("gifts", [])))

	func getType() -> int: return _type
	func setType(v: int) -> void: _type = v
	func setGifts(v: Array) -> void: _gifts = v
	func addGifts(item: ItemGiftData) -> void: _gifts.append(item)
	func setBonus(percentage: float) -> void: _bonusPercent = percentage

	func getGifts() -> Array:
		if _bonusPercent <= 0:
			return _gifts
		var out := []
		for g in _gifts:
			if g.getID() == ItemConstants.ITEM_ID.VIP_COUPON:
				out.append(ItemGiftData.create(g.getID(), g.getAmount()))
			else:
				out.append(ItemGiftData.create(g.getID(), floor(g.getAmount() * (1 + _bonusPercent))))
		return out
