## ShopModuleData — ported from src/game/shop/logic/ShopModuleData.js (+ GiftData, BankInfo, CarrierInfo as inner classes)
## The shop info last received (channels + packs, default channel, location, token rates), the pack being bought,
## the carriers / ATM banks the server allows, the SMS number / message, the ATM redirect url.
## getInstance() is the current shop; ShopModule keeps a copy per shop type (gold / gems / VIP).
## getTokenRate adds the membership card's BUFF_EVENT_TOKEN % (the current level's card, like the JS).
## TODO(GĐ4): Google IAP transactions (native).
class_name ShopModuleData
extends RefCounted

static var _instance: ShopModuleData = null

var _shopType := -111
var _defaultChannel := -111
var _userGold: float = -111
var _userDiamond: float = -111
var _redirectUrl := ""
var _smsNumber := -111
var _smsMessage := ""
var _listChannelsData: Array = []  # PaymentChannelInfo
var _listBanksData: Array = []  # Bank
var _listGoogleIapPackages: Array = []  # {key, name}
var _listCarriers: Array = []  # Carrier
var _currentChannel := 0
var _currentPackPrice: float = -111
var _currentPackId := -111
var _location := ShopConstant.LOCATION_VN
var partner := 0
var _tokenRateMap: Dictionary = {}  # channel -> rate


static func getInstance() -> ShopModuleData:
	if _instance == null:
		_instance = ShopModuleData.new()
	return _instance


static func createFromResponse(r) -> ShopModuleData:
	var d := ShopModuleData.new()
	d.parseResponse(r)
	return d


## GiftData: a channel gift (type 1 value, 2 percent)
class Gift extends RefCounted:
	var itemId := 0
	var type := 0
	var amount: float = 0
	var multi := 1

	func getItemID() -> int: return itemId

	func getValueDisplay() -> String:
		if itemId == ItemConstants.ITEM_ID.GOLD or itemId == ItemConstants.ITEM_ID.GEM:
			return MeowUtils.formatNumber(multi * amount, 4, true)
		match type:
			1: return "x" + MeowUtils.formatNumber(multi * amount, 4, true)
			2: return "+" + MeowUtils.formatNumber(amount, 4, true) + "%"
		return MeowUtils.formatNumber(amount, 4, true)


## BankInfo
class Bank extends RefCounted:
	var name := ""
	var code := ""
	var status := -1


## CarrierInfo
class Carrier extends RefCounted:
	var id := -111
	var _isAvailable := false

	func getId() -> int: return id
	func isAvailable() -> bool: return _isAvailable
	func setId(v: int) -> void: id = v
	func setIsAvailable(v: bool) -> void: _isAvailable = v


func setTokenRateMap(m: Dictionary) -> void: _tokenRateMap = m


## the event-token rate of a channel (x1 by default)
func getTokenRate(channel: int) -> float:
	var memberShipData := MemberShipData.getInstance().getCurrentMemberShipCardInfo()
	var memberShipBuff := memberShipData.getBenefitValue(MemberShipConstants.BENEFIT.BUFF_EVENT_TOKEN) / 100.0 if memberShipData else 0.0
	var rate = _tokenRateMap.get(channel, 1.0)
	rate = float(rate) if (rate is float or rate is int) else 1.0
	return rate + memberShipBuff


func setPartner(p: int) -> void: partner = p
func getPartner() -> int: return partner


## the phone number cached per carrier (SMS)
func cachePhoneNumber(carrier: int, phone: String) -> void:
	if phone.is_valid_int() and phone.length() >= 9:
		UserData.setStringFromKey("PHONE_NUMBER" + str(carrier), phone)


func getCachedPhoneNumber(carrier: int) -> String:
	return UserData.getStringFromKey("PHONE_NUMBER" + str(carrier), "")


func getUserGold() -> float: return _userGold
func setUserGold(v: float) -> void: _userGold = v
func getUserDiamond() -> float: return _userDiamond
func setUserDiamond(v: float) -> void: _userDiamond = v
func setDefaultChannel(c: int) -> void: _defaultChannel = c


## the default channel when the shop has it, else the first one
func getDefaultChannel() -> int:
	for c in _listChannelsData:
		if c.channel == _defaultChannel:
			return _defaultChannel
	return _listChannelsData[0].channel if _listChannelsData.size() > 0 else ShopConstant.CHANNEL.IAP_GOOGLE


func getChannelInfo(channel: int) -> PaymentChannelInfo:
	for c in _listChannelsData:
		if c.channel == channel:
			return c
	return null


func setShopType(t: int) -> void: _shopType = t
func getShopType() -> int: return _shopType
func setRedirectUrl(u: String) -> void: _redirectUrl = u
func getRedirectUrl() -> String: return _redirectUrl
func setSmsNumber(n: int) -> void: _smsNumber = n
func getSmsNumber() -> int: return _smsNumber
func setSmsMessage(m: String) -> void: _smsMessage = m
func getSmsMessage() -> String: return _smsMessage
func addChannelData(c: PaymentChannelInfo) -> void:
	if c:
		_listChannelsData.append(c)
func setListChannelsData(channels: Array) -> void: _listChannelsData = channels
func getListChannelsData() -> Array: return _listChannelsData
func clearListChannels() -> void: _listChannelsData = []
func addBankData(b: Bank) -> void:
	if b:
		_listBanksData.append(b)
func getListBanksData() -> Array: return _listBanksData
func clearListBanksData() -> void: _listBanksData = []
func clearListGoogleIapPackages() -> void: _listGoogleIapPackages = []
func addGoogleIapPackage(p: Dictionary) -> void: _listGoogleIapPackages.append(p)


func packId2ProductKey(packId: String) -> String:
	for d in _listGoogleIapPackages:
		if d.get("name") == packId:
			return str(d.get("key", ""))
	return ""


func resetBonus() -> void:
	for c in _listChannelsData:
		if c:
			c.resetBonus()


func setCurrentPackPrice(p: float) -> void: _currentPackPrice = p
func setCurrentPackId(id: int) -> void: _currentPackId = id
func getCurrentPackPrice() -> float: return _currentPackPrice
func getCurrentPackId() -> int: return _currentPackId
func getListCarriers() -> Array: return _listCarriers
func clearListCarriers() -> void: _listCarriers = []
func addCarrier(c: Carrier) -> void: _listCarriers.append(c)


func hasCarrier(id: int) -> bool:
	return getCarrier(id) != null


func getCarrier(id: int) -> Carrier:
	for c in _listCarriers:
		if c.getId() == id:
			return c
	return null


func removeCarrier(id: int) -> bool:
	for i in _listCarriers.size():
		if _listCarriers[i].getId() == id:
			_listCarriers.remove_at(i)
			return true
	return false


func isCarrierAvailable(id: int) -> bool:
	var c := getCarrier(id)
	return c != null and c.isAvailable()


func setLocation(l: int) -> void: _location = l
func getLocation() -> int: return _location
func setCurrentChannel(c: int) -> void: _currentChannel = c
func getCurrentChannel() -> int: return _currentChannel


## the first pack of a channel for a carrier mask that costs at least offerPrice
func findPackMinforOffer(channelID: int, telco: int, offerPrice: float) -> PaymentPackageInfo:
	for c in _listChannelsData:
		if c.channel == channelID:
			for p in c.listPacks:
				if (p.mask & telco) != 0 and p.price >= offerPrice:
					return p
	return null


## a channel with a pack of at least price (the default one first)
func getChannelForPrice(price: float) -> int:
	var channel := -1
	for c in _listChannelsData:
		if c and c.hasPrice(price):
			if c.channel == _defaultChannel:
				return c.channel
			channel = c.channel
	if channel >= 0:
		return channel
	return _listChannelsData[0].channel if _listChannelsData.size() > 0 else ShopConstant.CHANNEL.IAP_GOOGLE


func getChannelsHasPrice(price: float) -> Array:
	return _listChannelsData.filter(func(c): return c and c.hasPrice(price))


## getChannelDay: the channel with the best event-token rate today (> x1): {channel, bonus, endTime}, or null
func getChannelDay():
	var info := {"channel": -1, "bonus": 1.0, "endTime": 0.0}
	for channel in _tokenRateMap:
		var b := float(_tokenRateMap[channel])
		if b > info["bonus"]:
			info["channel"] = channel
			info["bonus"] = b
	var serverTime := SystemModule.getInstance().getTimeServer() / 1000.0
	var tzOffset := -float(Time.get_time_zone_from_system().get("bias", 0)) * 60.0  # JS getTimezoneOffset (seconds)
	var remain := 86400.0 - fmod(serverTime, 86400.0) + tzOffset
	if remain < 0:
		remain += 86400.0
	info["endTime"] = TimeUtil.now() + remain + 10
	return info if info["channel"] > 0 and info["bonus"] > 1 else null


func getDefaultShopType() -> int:
	return ShopConstant.SHOP_TYPE.SHOP_GOLD


func getMinPackForPrice(price: float) -> PaymentPackageInfo:
	var c := getChannelInfo(getDefaultChannel())
	return c.getMinPackForPrice(price) if c else null


## sortChannels: SMS first, then the default channel
func sortChannels(channels: Array) -> void:
	var def := getDefaultChannel()
	var sms := ShopConstant.CHANNEL.SMS
	channels.sort_custom(func(a, b):
		if a.channel == sms and b.channel != sms: return true
		if b.channel == sms and a.channel != sms: return false
		if a.channel == def and b.channel != def: return true
		return false)


## parseResponse(ShopModule.ShopInfoResponse): an IAP channel only where this build has its store (IapPayment)
func parseResponse(r) -> void:
	setDefaultChannel(r.defaultChannel)
	setShopType(r.paymentType)
	setLocation(r.location)
	setPartner(r.partner)
	setTokenRateMap(r.tokenRateMap)
	clearListChannels()
	var channels: Array = r.listPaymentChannelsInfo
	if r.defaultChannel == 0 and channels.size() > 0:
		setDefaultChannel(channels[0].channel)
	for c in channels:
		if ShopConstant.isIapPayment(c.channel) and not IapPayment.isChannelAvailable(c.channel):
			continue
		addChannelData(c)
