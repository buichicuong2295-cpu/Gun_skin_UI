## OfferNetworkManager — src/offer/network/OfferNetworkManager.js (+ OfferRequest.js, OfferResponse.js): OFFER_INFO
## (per type: the offers, the payment channel rates, the channels each offer group ignores) -> OfferData, then the
## delegates' onOfferInfoResponse(response). Not ported: the offer wheel (FlatCommand
## OFFER_WHEEL_INFO / SPIN), off on the server (deferred 2026-10-24).
class_name OfferNetworkManager
extends RootNetworkHandler

static var _inst: OfferNetworkManager = null


static func getInstance() -> OfferNetworkManager:
	if _inst == null:
		_inst = OfferNetworkManager.new()
	return _inst


func onDisconnect() -> void:
	OfferData.getInstance().clearOnLogin()


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	if id == PacketId.OFFER_INFO:
		onOfferInfoResponse(OfferInfoResponse.new(data))  # (InPacket.new reads the data)
		return true
	return false


## OFFER_INFO request (LoginManager: the main menu offers); carrier = the SIM operator (none here)
func sendOfferInfoRequest(type: int = OfferConstant.TYPE.MAIN_MENU) -> void:
	var r := OfferInfoRequest.new()
	r.type = type
	Net.sendPacket(r)


func onOfferInfoResponse(r: OfferInfoResponse) -> void:
	var data := OfferData.getInstance()
	data.removeOffersByType(r.type)
	data.addOffers(r.offers)
	data.setChannelRateMap(r.channelRateMap)
	callDelegates(&"onOfferInfoResponse", r)


class OfferInfoRequest extends OutPacket:
	var carrier := 0
	var type := 1

	func getId() -> int:
		return PacketId.OFFER_INFO

	func writeData() -> void:
		putShort(carrier)
		putShort(type)


class OfferInfoResponse extends InPacket:
	var type := 0
	var offers: Array = []
	var channelRateMap: Dictionary = {}

	func readData() -> void:
		offers = []
		type = getShort()
		var serverTime := getDouble()
		var nOffers := getByte()
		for i in nOffers:
			var o := Offer.new()
			o.setType(type)
			o.setName(getString())
			var expiredTimeServer := getDouble()
			# the expiry in my clock (Date.now() * 0.001 + server expiry - server time)
			o.setEXP(Time.get_unix_time_from_system() + (expiredTimeServer - serverTime))
			o.setTheme(getByte())
			o.setIconTheme(getString().to_int())
			var nItems := getByte()
			for j in nItems:
				var it := Offer.Item.new()
				it.setID(getInt())
				it.setType(getInt())
				it.setAmount(getDouble())
				o.addItem(it)
			o.setPrice(roundf(getDouble() * 100) / 100)
			o.setDiscount(getShort())
			o.setGroup(getInt())
			o.setBonusPercentage(getInt())
			o.setABTestFeatureCode(getString())
			o.setID(Offer.createID(type, i))
			offers.append(o)
		channelRateMap = {}
		var nChannel := getByte()
		for i in nChannel:
			var ch := getByte()
			channelRateMap[ch] = getInt() * 0.01
		var nGroup := getByte()
		for i in nGroup:
			var group := getInt()
			var channels := []
			var n := getByte()
			for k in n:
				channels.append(getInt())
			# (the JS loops j but looks at offers[i]: only the i-th offer can get the group's channels)
			for j in offers.size():
				var offer: Offer = offers[i] if i < offers.size() else null
				if offer and offer.getGroup() == group:
					offer.setIgnoreChannels(channels)
