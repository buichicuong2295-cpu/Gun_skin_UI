## NocIndexOfferData — ported from src/game/mini-game/menu/nocindex/data/NocIndexOfferData.js
## The NocIndex offer (payment.PersonalizedOffer, placement "nocindex", TASK-117). The server decides everything
## (1st-pay / repay, price, gifts, auto popup); the client only reads. The offer gift comes with ONE funding top up of
## a pack whose VND tier >= priceVnd, paid from the popup or straight on the funding tab; such a pack is paid with the
## offer's shopType (else SHOP_NOC_INDEX).
class_name NocIndexOfferData
extends RefCounted

const VARIANT_FIRST_PAY := "FIRST_PAY"
const VARIANT_REPAY := "REPAY"

var _offerId := 0
var _expiresAt := 0.0
var _shopType := 0
var _rewards: Array = []  # [{itemId, amount}]
## NOCINDEX: `rewards` is empty, the real gifts follow the paid price tier (TASK-132): [{priceVnd, rewards}] ascending
var _giftTiers: Array = []
var _price := 0.0  # the purchase key of the pay channel, 0 = not purchasable (outside VN)
var _priceVnd := 0.0
var _title := ""
var _autoPopup := false
var _bonusPercent := 0
var _paymentRewardItemIds: Array = []
var _selectedPaymentRewardItemId := 0
var _variant := ""
## REPAY: 1..promoMaxPerDay (the server does not list the offer when none is left); FIRST_PAY: 0
var _promoRemainingToday := 0
var _promoMaxPerDay := 0


## new NocIndexOfferData(offer): offer = the decoded payment.PersonalizedOffer
static func create(offer: Dictionary) -> NocIndexOfferData:
	var d := NocIndexOfferData.new()
	d._offerId = int(offer.get("offerID", 0))
	d._expiresAt = float(offer.get("expiresAtMillis", 0))
	d._shopType = int(offer.get("shopType", 0))
	d._rewards = _parseGifts(offer.get("rewards", []))
	var tiers := []
	for t in (offer.get("giftTiers", []) if offer.get("giftTiers") is Array else []):
		tiers.append({"priceVnd": float(t.get("priceVnd", 0)), "rewards": _parseGifts(t.get("gifts", []))})
	tiers.sort_custom(func(a, b): return a["priceVnd"] < b["priceVnd"])
	d._giftTiers = tiers
	d._price = float(offer.get("price", 0))
	d._priceVnd = float(offer.get("priceVnd", 0))
	d._title = str(offer.get("title", ""))
	d._autoPopup = bool(offer.get("autoPopup", false))
	d._bonusPercent = int(offer.get("bonusPercent", 0))
	d._paymentRewardItemIds = (offer.get("paymentRewardItemIds", []) as Array).duplicate() \
		if offer.get("paymentRewardItemIds") is Array else []
	d._selectedPaymentRewardItemId = int(offer.get("selectedPaymentRewardItemId", 0))
	d._variant = str(offer.get("variant", ""))
	d._promoRemainingToday = int(offer.get("promoRemainingToday", 0))
	d._promoMaxPerDay = int(offer.get("promoMaxPerDay", 0))
	return d


static func _parseGifts(gifts) -> Array:
	var out := []
	for g in (gifts if gifts is Array else []):
		if g is Dictionary:
			out.append({"itemId": int(g.get("itemId", 0)), "amount": float(g.get("amount", 0))})
	return out


func getOfferId() -> int: return _offerId
func getExpiresAt() -> float: return _expiresAt
func getRemainMs() -> float: return maxf(0.0, _expiresAt - NocIndexUtils.nowMs())
func isActive() -> bool: return getRemainMs() > 0
func getShopType() -> int: return _shopType
func getRewards() -> Array: return _rewards
func getPrice() -> float: return _price
func getPriceVnd() -> float: return _priceVnd
func isPurchasable() -> bool: return _price > 0
## the pack name ("Tân thủ 1", "Tái đầu tư 3"); "" = the client's default text
func getTitle() -> String: return _title
func isAutoPopup() -> bool: return _autoPopup
## 0 = no badge
func getBonusPercent() -> int: return _bonusPercent
## gold / gems, pick one
func getPaymentRewardItemIds() -> Array: return _paymentRewardItemIds
func getSelectedPaymentRewardItemId() -> int: return _selectedPaymentRewardItemId
func setSelectedPaymentRewardItemId(itemId: int) -> void: _selectedPaymentRewardItemId = itemId
## true = the repay offer ("Tái đầu tư"), false = 1st-pay ("Tân thủ")
func isRepay() -> bool: return _variant == VARIANT_REPAY
func getVariant() -> String: return _variant
func getPromoRemainingToday() -> int: return _promoRemainingToday
func getPromoMaxPerDay() -> int: return _promoMaxPerDay


## compares the VND tier (not the IAP price resolved per channel: an IAP price may sit between 2 tiers).
## paymentPackage: {priceVnd} (NocIndexData.getPaymentPackageForPack)
func isPackEligible(paymentPackage) -> bool:
	if paymentPackage == null or not _priceVnd or not isActive():
		return false
	return _vndOf(paymentPackage) >= _priceVnd


## the offer gift the server gives for this pack. With giftTiers: the last tier with priceVnd <= the pack's VND tier
## (none under the first tier), like the server's NocIndexOfferGifts.tierFor — not gated by the offer's priceVnd.
## No tiers (an old / fake offer): `rewards` when the pack meets the offer. [{itemId, amount}]
func getRewardsForPack(paymentPackage) -> Array:
	if paymentPackage == null or not isActive():
		return []
	if _giftTiers.is_empty():
		return _rewards if isPackEligible(paymentPackage) else []
	var paidVnd := _vndOf(paymentPackage)
	var found = null
	for t in _giftTiers:
		if t["priceVnd"] <= paidVnd:
			found = t
	return found["rewards"] if found else []


static func _vndOf(p) -> float:
	if p is Dictionary:
		return float(p.get("priceVnd", 0))
	if p is Object and "priceVnd" in p:
		return float(p.priceVnd)
	return 0.0
