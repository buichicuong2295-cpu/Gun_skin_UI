## Offer — src/offer/data/Offer.js (+ OfferItem.js, OfferPremium.js): one offer of OFFER_INFO (name, price, discount,
## expiry, theme of its popup / icon, items: the first is the main one, a VALUE amount or a PERCENT bonus).
## OfferPremium groups the PREMIUM_NEW offers into one (shown when 2+ are still running).
class_name Offer
extends RefCounted

var _id := 0
var _name := ""
var _price := 0.0
var _exp := 0.0  # unix s, < 0 = never expires
var _type := 0  # OfferConstant.TYPE
var _theme := 0  # OfferConstant.THEME
var _iconTheme := 0  # OfferConstant.ICON_THEME
var _items: Array = []  # Offer.Item
var _group := 0  # OfferConstant.GROUP
var _bonusPercentage := 0
var _discount := 0  # 0..100
var _ignoreChannels: Array = []
var _abTestFeatureCode := ""


## gc.getCurrencyCode: the market's currency ("$" without one)
static func getCurrencyCode() -> String:
	return str(GC.MARKET.get("currencyCode", "$")) if str(GC.MARKET.get("currencyCode", "")) != "" else "$"


## Offer.createID: type * 1000 + index in the packet
static func createID(type: int, index: int) -> int:
	return type * 1000 + index


func copy(another: Offer) -> void:
	if another == null:
		return
	_id = another._id
	_name = another._name
	_type = another._type
	_theme = another._theme
	_iconTheme = another._iconTheme
	_group = another._group
	_price = another._price
	_discount = another._discount
	_bonusPercentage = another._bonusPercentage
	_items = another._items
	_exp = another._exp
	_ignoreChannels = another._ignoreChannels
	_abTestFeatureCode = another._abTestFeatureCode


func setDiscount(v: int) -> void: _discount = v
func getDiscount() -> int: return _discount
func setBonusPercentage(v: int) -> void: _bonusPercentage = v
func getBonusPercentage() -> int: return _bonusPercentage
func setID(v: int) -> void: _id = v
func getID() -> int: return _id
func setName(v: String) -> void: _name = v
func getName() -> String: return _name
func setPrice(v: float) -> void: _price = v
func getPrice() -> float: return _price
func setEXP(v: float) -> void: _exp = v
func getEXP() -> float: return _exp
func setType(v: int) -> void: _type = v
func getType() -> int: return _type
func setTheme(v: int) -> void: _theme = v
func getTheme() -> int: return _theme
func setItems(v: Array) -> void: _items = v
func getItems() -> Array: return _items
func setIconTheme(v: int) -> void: _iconTheme = v
func getIconTheme() -> int: return _iconTheme
func setGroup(v: int) -> void: _group = v
func getGroup() -> int: return _group
func setIgnoreChannels(v: Array) -> void: _ignoreChannels = v
func getIgnoreChannels() -> Array: return _ignoreChannels
func setABTestFeatureCode(v: String) -> void: _abTestFeatureCode = v
func getABTestFeatureCode() -> String: return _abTestFeatureCode
func hasABTest() -> bool: return _abTestFeatureCode != ""


func addItem(item: Item) -> void:
	if item:
		_items.append(item)


func isExpired() -> bool:
	return false if _exp < 0 else Time.get_unix_time_from_system() >= _exp


func getMainItem() -> Item:
	return _items[0] if not _items.is_empty() else null


func isBonusPercent(itemID: int) -> bool:
	var m := getMainItem()
	return m != null and m.getID() == itemID and m.getType() == OfferConstant.ITEM_TYPE.PERCENT


func getBonusPercent() -> float:
	var m := getMainItem()
	return m.getAmount() if m and m.getType() == OfferConstant.ITEM_TYPE.PERCENT else 0.0


func checkType(type: int) -> bool:
	return _type == type


func checkGroup(group: int) -> bool:
	return _group == group


## the line under the offer: its price, else the main item's bonus percent, else the default hint
func getHint() -> String:
	if checkGroup(OfferConstant.GROUP.ZALO_PAY):
		var fmt := "<stroke>Nạp</stroke>  <stroke> <color>@price1@</stroke></color>  <stroke>chỉ tốn</stroke>  <stroke><color>@price2@</stroke></color>\n<stroke>NHẬN THÊM</stroke>"
		var p1 := MeowUtils.formatNumber(_price, 13, true) + " " + getCurrencyCode()
		var p2 := MeowUtils.formatNumber(ceilf(_price - _price * (_discount * 0.01)), 13, true) + " " + getCurrencyCode()
		return Localization.text(fmt).replace("@price1@", p1).replace("@price2@", p2)
	if _price > 0:
		var priceStr := MeowUtils.formatNumber(_price, 13, true) + " " + getCurrencyCode()
		if _theme == OfferConstant.THEME.WHEEL:
			return Localization.text("TXT_OFFER_WHEEL_WITH_PRICE_HINT").replace("@price@", priceStr)
		return Localization.text("TXT_OFFER_WITH_PRICE_HINT").replace("@price@", priceStr)
	var m := getMainItem()
	if m and m.getType() == OfferConstant.ITEM_TYPE.PERCENT:
		return Localization.text("TXT_OFFER_PERCENT_HINT").replace("@percent@", MeowUtils.formatNumber(m.getAmount(), 13, true)) \
			.replace("@item@", m.getItemName())
	return Localization.text("TXT_OFFER_HINT_DEFAULT")


## OfferItem: an item of the offer (VALUE amount or PERCENT bonus)
class Item extends RefCounted:
	var _id := 0
	var _amount := 0.0
	var _type := 0  # OfferConstant.ITEM_TYPE
	var _name := ""

	func setID(v: int) -> void: _id = v
	func getID() -> int: return _id
	func setAmount(v: float) -> void: _amount = v
	func getAmount() -> float: return _amount
	func setType(v: int) -> void: _type = v
	func getType() -> int: return _type
	func setName(v: String) -> void: _name = v
	func getName() -> String: return _name
	func getMainImageName() -> String: return ItemUtils.getItemImage(_id)
	func getImageName() -> String: return ItemUtils.getIconBox(_id)
	func getItemName() -> String: return ItemUtils.getName(_id)
	func hasIconBox() -> bool: return ItemUtils.hasIconBox(_id)
	## a custom picture (a gift bundle token: Event15Utils.GIFT_BUNDLE_MARKER_ID), "" = the item's own
	var _icon := ""
	func setIcon(v: String) -> void: _icon = v
	func getIcon() -> String: return _icon


## OfferPremium: the PREMIUM_NEW offers as one offer (the second one's look), 2+ still running
class Premium extends Offer:
	var _offers: Array = []

	func getOffers() -> Array: return _offers
	func addOffer(o: Offer) -> void: _offers.append(o)
	func setOffers(v: Array) -> void: _offers = v

	func getOffer(offerID: int) -> Offer:
		for o in _offers:
			if o.getID() == offerID:
				return o
		return null

	func getAvailableOffers() -> Array:
		return _offers.filter(func(o): return not o.isExpired())

	func updateOffer(offer: Offer) -> void:
		for o in _offers:
			if o.getID() == offer.getID():
				o.copy(offer)

	func removeOffer(offerID: int) -> void:
		_offers = _offers.filter(func(o): return o.getID() != offerID)

	## (the JS compares offerA with itself: the order stays as received)
	func sort() -> void:
		if _offers.size() < 2:
			return
		copy(_offers[1])

	## OfferPremium.create: takes the PREMIUM_NEW offers out of `offers`; null under 2 running
	static func createFrom(offers: Array) -> Premium:
		var p := Premium.new()
		var i := 0
		while i < offers.size():
			if offers[i].getGroup() == OfferConstant.GROUP.PREMIUM_NEW:
				p.addOffer(offers[i])
				offers.remove_at(i)
			else:
				i += 1
		p.sort()
		return p if p.getAvailableOffers().size() >= 2 else null
