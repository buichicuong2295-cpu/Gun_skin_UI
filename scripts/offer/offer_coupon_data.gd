## OfferCouponData — src/offer/data/OfferCouponData.js: one kind of offer coupon (magic wand) the player holds: its
## item id and the expire time (s) of each coupon of that kind (ResponseInventoryList.offerCoupons); the percent is the
## inventory item's val1 (LobbyModule.getInventoryItem, ResponseItemsConsts).
## (getCouponListStr — the coupon tooltip — is not ported: the coupon badge is not.)
class_name OfferCouponData
extends RefCounted

var _couponId := 0
var _expiredSecondsArr: Array = []


## OfferCouponData.create()
static func create(couponId: int = 0, expiredSecondsArr: Array = []) -> OfferCouponData:
	var c := OfferCouponData.new()
	c._couponId = couponId
	c._expiredSecondsArr = expiredSecondsArr.map(func(v): return float(v))
	return c


func getCouponId() -> int: return _couponId
func setCouponId(v: int) -> void: _couponId = v
func getExpiredSecondsArr() -> Array: return _expiredSecondsArr
func setExpiredSecondsArr(v: Array) -> void: _expiredSecondsArr = v.map(func(x): return float(x))


## 100, 200... (the inventory item's val1; 0 before ResponseItemsConsts)
func getPercentValue() -> float:
	return float(LobbyModule.getInstance().getInventoryItem(_couponId).get("val1", 0))


func getMinExpiredSeconds() -> float:
	return _expiredSecondsArr.min() if not _expiredSecondsArr.is_empty() else 0.0


func getMaxExpiredSeconds() -> float:
	return _expiredSecondsArr.max() if not _expiredSecondsArr.is_empty() else 0.0


## JS _.max of an empty array is -Infinity: expired
func isExpired() -> bool:
	if _expiredSecondsArr.is_empty():
		return true
	return TimeUtil.isExpired(getMaxExpiredSeconds())
