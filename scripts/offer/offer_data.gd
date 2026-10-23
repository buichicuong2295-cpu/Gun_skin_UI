## OfferData — src/offer/data/OfferData.js: the offers of OFFER_INFO by id (Offer.createID), per type (main menu,
## freemode, mini-games...), the payment channel rates. Not ported: the offer wheel's shop data (the
## wheel is off on the server).
class_name OfferData
extends RefCounted

static var _inst: OfferData = null

var _offers: Dictionary = {}  # id -> Offer (insertion order = the server's)
var _currType := 0
var _channelRateMap: Dictionary = {}  # payment channel -> rate


static func getInstance() -> OfferData:
	if _inst == null:
		_inst = OfferData.new()
	return _inst


func clearOnLogin() -> void:
	_offers.clear()
	_channelRateMap.clear()


func addOffer(offer: Offer) -> void:
	if offer:
		_offers[offer.getID()] = offer


func removeOffer(id: int) -> void:
	_offers.erase(id)


func removeOffersByType(type: int) -> void:
	for id in _offers.keys():
		var o: Offer = _offers[id]
		if o and o.getType() == type:
			removeOffer(id)


## the PREMIUM_NEW offers merge into one OfferPremium (when 2+ run)
func addOffers(offers: Array) -> void:
	if offers == null:
		return
	var premium := Offer.Premium.createFrom(offers)
	if premium:
		offers.append(premium)
	for o in offers:
		addOffer(o)


func setOffers(offers: Array) -> void:
	_offers.clear()
	addOffers(offers)


func getOffers() -> Dictionary:
	return _offers


func getOffersByGroup(group: int) -> Array:
	return _offers.values().filter(func(o): return o and o.getGroup() == group and not o.isExpired())


func getOffersByType(type: int) -> Array:
	return _offers.values().filter(func(o): return o and o.getType() == type)


func getOffersByTypes(types: Array) -> Array:
	return _offers.values().filter(func(o): return o and types.has(o.getType()))


func getFirstOfferByType(type: int) -> Offer:
	var offers := getOffersByType(type)
	return offers[0] if not offers.is_empty() else null


func getOffer(id: int) -> Offer:
	return _offers.get(id)


func hasOffer(id: int) -> bool:
	return _offers.has(id)


func setCurrType(type: int) -> void:
	_currType = type


func getCurrType() -> int:
	return _currType


func getCurrOfferPrice() -> float:
	var o := getFirstOfferByType(_currType)
	return o.getPrice() if o else 0.0


func getCurrOffers() -> Array:
	return getOffersByType(_currType)


## the shop's offers: the current type's, or the main menu (+ ZaloPay) ones when those are more
func getOffersForShop() -> Array:
	var offers := getCurrOffers()
	var menuOffers := getOffersByTypes([OfferConstant.TYPE.MAIN_MENU, OfferConstant.TYPE.ZALO_PAY])
	if offers.is_empty():
		return menuOffers
	if _currType != OfferConstant.TYPE.MAIN_MENU and menuOffers.size() > offers.size():
		return menuOffers
	return offers


func setChannelRateMap(m: Dictionary) -> void:
	_channelRateMap = m


func getChannelRate(channel: int) -> float:
	return float(_channelRateMap.get(channel, 1.0))
