## OfferCouponBadge — src/game/offer-coupon/OfferCouponBadge.js (layout Ccs.OfferCouponBadge): the magic wand stamp with
## "+N%" on an offer icon (OfferIcon.refreshCoupon). Zero-size node, origin = the stamp centre (the ccs root).
class_name OfferCouponBadge
extends BaseNode

var _coupon: OfferCouponData = null


## OfferCouponBadge.create()
static func create() -> OfferCouponBadge:
	var b := OfferCouponBadge.new()
	b.syncAllChild(Ccs.OfferCouponBadge)
	b.name = "OfferCouponBadge"
	return b


func setCoupon(data: OfferCouponData) -> void:
	_coupon = data
	var percentStr := "+" + StrUtils._str(data.getPercentValue()) + "%"
	(ui("_txtBonusPercent") as Label).text = percentStr
	(ui("_txtBonusPercent2") as Label).text = percentStr


func getCoupon() -> OfferCouponData:
	return _coupon


func isExpired() -> bool:
	if _coupon == null:
		return true
	return _coupon.isExpired()
