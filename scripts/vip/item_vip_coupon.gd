## ItemVipCoupon — ported from src/game/item/data/action/ItemVipCoupon.js (+ src/game/vip/data/VipCoupon.js as Coupon)
## The VIP coupons in the inventory (ResponseInventoryList.vipCouponsNew {itemId, expiredSec[]}): sale off / bonus
## percent from the item's InventoryItem (val1 / val2), the expiry of each coupon. isAvailable from VIP info.
class_name ItemVipCoupon
extends RefCounted

## INDEX
const INDEX_FIRST := 0
const INDEX_SECOND := 1
const INDEX_THIRD := 2
## TYPE
const TYPE_SALE_OFF := 0
const TYPE_BONUS := 1

static var _instance: ItemVipCoupon = null

var _isAvailable := false
var _vipCouponsNew: Array = []  # Coupon
var _couponInstantBonusChannels: Array = []


static func getInstance() -> ItemVipCoupon:
	if _instance == null:
		_instance = ItemVipCoupon.new()
	return _instance


func initData() -> void:
	_isAvailable = false
	_vipCouponsNew = []
	_couponInstantBonusChannels = []


func setIsAvailable(v: bool) -> void: _isAvailable = v
func isAvailable() -> bool: return _isAvailable
func setInstantBonusChannels(channels: Array) -> void: _couponInstantBonusChannels = channels
func getInstantBonusChannels() -> Array: return _couponInstantBonusChannels
func setCouponNew(coupons: Array) -> void: _vipCouponsNew = coupons


func getCouponById(id: int) -> Coupon:
	for c in _vipCouponsNew:
		if c.getId() == id:
			return c
	return null


func getSaleOffPercent(id: int) -> float:
	var c := getCouponById(id)
	return c.getSaleOffPercent() if c else 0.0


func getBonusPercent(id: int) -> float:
	var c := getCouponById(id)
	return c.getBonusPercent() if c else 0.0


func getItemExpireTime(id: int, index: int) -> float:
	var c := getCouponById(id)
	if c:
		var expires := c.getExpired()
		if index < expires.size() and expires[index]:
			return expires[index]
	return -1


func getItemRemainTimeString(id: int, index: int) -> String:
	var expireTime := getItemExpireTime(id, index)
	if expireTime <= 0:
		return Localization.text("not_yet_available")
	var txtExpireTime := Localization.text("txt_time_expire")
	var remain := expireTime - TimeUtil.now()
	return txtExpireTime + " " + TimeUtil.formatCountdownTime(remain) if remain > 0 \
		else Localization.text("not_yet_available")


func hasCoupon(id: int) -> bool:
	var c := getCouponById(id)
	return c != null and c.getMinExpiredSec() > 0


## the nearest coupon expiry (gold coupon first for TYPE_GOLD / NONE)
func getNearestExpireCoupon(type: int = VipConstants.TYPE_NONE) -> float:
	if type == VipConstants.TYPE_GOLD or type == VipConstants.TYPE_NONE:
		var gold := getCouponById(ItemConstants.ITEM_ID.VIP_COUPON_GOLD)
		if gold and gold.getMinExpiredSec() > 0:
			return gold.getMinExpiredSec()
	var c := getCouponById(ItemConstants.ITEM_ID.VIP_COUPON)
	if c and c.getMinExpiredSec() > 0:
		return c.getMinExpiredSec()
	return 0


## the item constants changed (InventoryItem val1 / val2)
func updateData() -> void:
	for c in _vipCouponsNew:
		c.updateData()


## VipCoupon: one coupon item, its expiries (seconds)
class Coupon extends RefCounted:
	var _id := 0
	var _data: Dictionary = {}
	var _expiredSec: Array = []

	static func createFromObject(o: Dictionary) -> Coupon:
		var c := Coupon.new()
		c.setId(int(o.get("itemId", 0)))
		c.setExpired(o.get("expiredSec", []).map(func(v): return float(v)))
		return c

	static func createFromArrayObject(objs: Array) -> Array:
		return objs.map(func(o): return Coupon.createFromObject(o))

	func getId() -> int:
		return int(_data.get("itemId", 0)) if not _data.is_empty() else 0

	func setId(id: int) -> void:
		_id = id
		updateData()

	func updateData() -> void:
		_data = LobbyModule.getInstance().getInventoryItem(_id)

	func getSaleOffPercent() -> float:
		return float(_data.get("val1", 0))

	func getBonusPercent() -> float:
		return float(_data.get("val2", 0))

	func getExpired() -> Array: return _expiredSec
	func setExpired(v: Array) -> void: _expiredSec = v

	## (as the JS: the largest of the expiries)
	func getMinExpiredSec() -> float:
		if _expiredSec.is_empty():
			return 0
		var m: float = _expiredSec[0]
		for v in _expiredSec:
			if m < v:
				m = v
		return m
