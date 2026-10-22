## ProphecyOfferFakeData — ported from src/game/prophecy/data/ProphecyOfferFakeData.js
## A local offer (the ica.proto.payment.PersonalizedOffer shape) to build the offer icon / popup without a server
## offer; it goes through ProphecyManager.onOfferResponse (the placement filter) like the real data.
class_name ProphecyOfferFakeData
extends RefCounted

## the server sends the real offer (ProphecyManager.requestOffer): off. Tests may turn it on.
static var enabled := false


static func isEnabled() -> bool:
	return enabled


## ica.proto.payment.ResponsePersonalizedOfferList
static func createResponse() -> Dictionary:
	return {
		"offers": [{
			"offerID": 1,
			"placement": ProphecyManager.OFFER_PLACEMENT,
			"expiresAtMillis": int(Time.get_unix_time_from_system() * 1000) + 24 * 60 * 60 * 1000,
			"priceVnd": 50000,
			"price": 50000.0,
			"rewards": [{"itemId": ItemConstants.ITEM_ID.BUFF_GOLDEN_CARP_PRIZE2, "amount": 1}],
			"paymentRewardItemIds": [ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.GEM],
			"selectedPaymentRewardItemId": ItemConstants.ITEM_ID.GOLD,
		}],
		"placement": ProphecyManager.OFFER_PLACEMENT,
	}
