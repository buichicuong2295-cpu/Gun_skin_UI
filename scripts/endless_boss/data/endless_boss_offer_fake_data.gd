## EndlessBossOfferFakeData — ported from src/game/endless-boss/data/offer/EndlessBossOfferFakeData.js
## A local boss offer (the EndlessBossManager.parseOffer shape) to build the lobby offer icon / popup without a
## server offer. The numbers follow row 91012 of the Offers sheet (TimeRunOut, 20,000 VND) with the GDD QC example
## (R2 level 78 -> 8 Pearl).
class_name EndlessBossOfferFakeData
extends RefCounted

const PLACEMENT := "endless-boss-lobby"

## the server sends the real offer (EndlessBossManager.requestOffer): off. Tests may turn it on.
static var enabled := false


static func isEnabled() -> bool:
	return enabled


static func create() -> Dictionary:
	var B := ProtoEnum.endless_boss.BuffType
	return {
		"offerID": 91012,
		"placement": PLACEMENT,
		"expiresAtMillis": Time.get_unix_time_from_system() * 1000.0 + 24 * 60 * 60 * 1000,
		"shopType": ShopConstant.SHOP_TYPE.SHOP_OFFER,
		"rewards": [
			{"itemId": 60102, "amount": 1.0},  # weapon (Đặc Trưng)
			{"itemId": 60001, "amount": 8.0},  # Pearl
		],
		"price": 20000.0,
		"priceVnd": 20000.0,
		"paymentRewardItemIds": [ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.GEM],
		"selectedPaymentRewardItemId": ItemConstants.ITEM_ID.GOLD,
		"bonusPercent": 30.0,
		"gear": {
			"level": 78,
			"buffs": [
				{"type": B.BuffAttack, "value": 156.0},
				{"type": B.BuffCritChance, "value": 0.0078},
			],
		},
	}
