## PaymentChannelInfo — ported from src/game/shop/logic/PaymentChannelInfo.js
## One pay channel of a shop: its bonus %, its packs (sorted by price), the gifts its packs share.
class_name PaymentChannelInfo
extends RefCounted

var channel := 0
var bonus := 0.0  # %
var listPacks: Array = []  # PaymentPackageInfo
var channelGifts: Array = []
var _shopType := 0


func getChannelGifts() -> Array: return channelGifts
func getListGifts() -> Array: return channelGifts
func haveGift() -> bool: return channelGifts.size() > 0
func addPack(pack: PaymentPackageInfo) -> void: listPacks.append(pack)
func resetBonus() -> void: bonus = 0
func getBonus() -> float: return bonus
func getChannel() -> int: return channel
func getListPacks() -> Array: return listPacks
func getShopType() -> int: return _shopType
func setShopType(v: int) -> void: _shopType = v


## the gifts of the first pack that has some, by amount
func initChannelGifts() -> void:
	channelGifts = []
	for p in listPacks:
		if p and p.haveGift():
			channelGifts = p.listGifts.duplicate()
			channelGifts.sort_custom(func(a, b): return a.amount < b.amount)
			break


func sortPackByPrice() -> void:
	listPacks.sort_custom(func(a, b): return a.getPrice() < b.getPrice())


func hasPrice(price: float) -> bool:
	return listPacks.any(func(p): return p and p.price >= price)


## the cheapest pack costing at least price
func getMinPackForPrice(price: float) -> PaymentPackageInfo:
	var minPack: PaymentPackageInfo = null
	for p in listPacks:
		if p and p.price >= price and (minPack == null or minPack.price > p.price):
			minPack = p
	return minPack


func getMinPricePack() -> PaymentPackageInfo:
	var minPack: PaymentPackageInfo = null
	for p in listPacks:
		if p and (minPack == null or p.price < minPack.price):
			minPack = p
	return minPack


func getPackWithPrice(price: float) -> PaymentPackageInfo:
	for p in listPacks:
		if p and p.price == price:
			return p
	return null


## the cheapest pack with gifts, ONLY when a cheaper pack without gifts exists (the membership-tier Offer 1st has a
## min price). Every pack has gifts (old offer) -> null, the hint stays "any amount".
func getRestrictedMinGiftPack() -> PaymentPackageInfo:
	var minGiftPack: PaymentPackageInfo = null
	for p in listPacks:
		if p and p.haveGift() and (minGiftPack == null or p.getPrice() < minGiftPack.getPrice()):
			minGiftPack = p
	if minGiftPack == null:
		return null
	for p in listPacks:
		if p and not p.haveGift() and p.getPrice() < minGiftPack.getPrice():
			return minGiftPack
	return null


## the cheapest pack AMONG the ones with 1st-pay gifts (the server only gives gifts to the packs reaching the
## membership tier's min price, so getMinPricePack may have none)
func getMinPriceGiftPack() -> PaymentPackageInfo:
	var minPack: PaymentPackageInfo = null
	for p in listPacks:
		if p and p.haveGift() and (minPack == null or p.price < minPack.price):
			minPack = p
	return minPack
