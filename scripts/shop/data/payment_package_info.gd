## PaymentPackageInfo — ported from src/game/shop/logic/PaymentPackageInfo.js (+ PaymentBonusItemInfo)
## One pack of a pay channel: price, amount (gold / gems), gifts, the carrier mask (SMS), its ids (local pay / IAP).
## PaymentBonusItemInfo (the event tokens of a payment) is a plain {id, amount[, icon, extraId, overlayIcon]} dict in
## the port (Event15Popup.getListTokenEvent); overlayIcon = getOverlayIcon(): the channel logo over the OFFER_1ST plate.
class_name PaymentPackageInfo
extends RefCounted

var idLocalPayment := -111
var idIAP := ""
var price: float = -111
var amount: float = -111
var listGifts: Array = []  # ShopModuleData.Gift
var channel := -111
var mask := 0
var has_offer := false
var fishyBankPackId := 0
var vipType := 0
var shopType := 0


func clone() -> PaymentPackageInfo:
	var p := PaymentPackageInfo.new()
	p.idIAP = idIAP
	p.price = price
	p.amount = amount
	p.channel = channel
	p.mask = mask
	p.has_offer = has_offer
	p.shopType = shopType
	p.vipType = vipType
	p.idLocalPayment = idLocalPayment
	p.fishyBankPackId = fishyBankPackId
	p.listGifts = listGifts.duplicate()
	return p


func setVipType(t: int) -> void: vipType = t
func setFishyBankPackId(id: int) -> void: fishyBankPackId = id
func getPrice() -> float: return price
func getChannel() -> int: return channel
func addGift(g) -> void: listGifts.append(g)
func haveGift() -> bool: return listGifts.size() > 0
func isIapPack() -> bool: return idIAP != ""
func isLocalPaymentPack() -> bool: return not isIapPack()


## "<price> <currency>" (IAP: the store's price text when known; not ported)
## an IAP pack: the store's local price once the products load (IAP packs are priced in USD on the server)
func getPriceText(_country = null) -> String:
	if isIapPack():
		var storePrice := IapPayment.localPriceOf(idIAP)
		if storePrice != "":
			return storePrice
	return MeowUtils.formatNumber(price, 10, true) + " " + ShopConstant.getCurrencyCode()


func getPriceTextDiscount(discount: float, _country = null) -> String:
	return MeowUtils.formatNumber(price - discount, 10, true) + " " + ShopConstant.getCurrencyCode()


## the carriers an SMS pack works with (VN mask bits)
func getCarriers() -> Array:
	var C := ShopConstant.CARRIER
	var result := []
	if mask & ShopConstant.SHOP_MASK_VIETTEL:
		result.append(C.VIETTEL)
	if mask & ShopConstant.SHOP_MASK_VINA:
		result.append(C.VINAPHONE)
	if mask & ShopConstant.SHOP_MASK_MOBIPHONE:
		result.append(C.MOBIPHONE)
	return result


func hasCarrier(carrier: int) -> bool:
	return getCarriers().has(carrier)


## getValueAmount: the amount with the channel's bonus
func getValueAmount() -> float:
	var info := ShopModuleData.getInstance().getChannelInfo(channel)
	var bonusRate := info.getBonus() * 0.01 if info else 0.0
	return floorf(amount * (1 + bonusRate))


## getValue: {itemId (gold / gems), amount (with the channel bonus), originalAmount, bonusAmount}
func getValue() -> Dictionary:
	var id := ItemConstants.ITEM_ID.GEM if shopType == ShopConstant.SHOP_TYPE.SHOP_DIAMOND else ItemConstants.ITEM_ID.GOLD
	var final := getValueAmount()
	return {"itemId": id, "amount": final, "canExchange": true, "originalAmount": amount, "bonusAmount": final - amount}
