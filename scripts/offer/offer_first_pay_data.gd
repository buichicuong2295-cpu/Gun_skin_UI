## OfferFistPayData — src/offer/data/OfferFirstPayData.js (the JS name, typo kept): the first pay offer. The pay
## channels of the gold shop (else the gem shop) whose packs carry gifts, each shown for an hour (_cycleLife) in turn
## (ATM / ZaloPay / VietQR), one a day from the first again; a purchase on a channel removes it. The order, the
## shown channel, its start time and the day are cached per user (UserData). No packets of its own: the channels
## come from SHOP_INFO (LoginManager asks the gold / gem shops).
## Port: the data initialises once the shop has channels (JS: at the first getInstance after login, even empty);
## the day is stored as a string (JS writes it with setNumberFromKey).
## TODO(GĐ3): SystemModule.sendClientLogRequest ("Offer1stPayShow"), LogUtils BI tool / auto popup tracking.
class_name OfferFistPayData
extends RefCounted

const KEY := "OfferFistPayData"
const KEY_SHOW_CLIENT_LOG := "OfferFistPayKeyShow"
const SHOWN_CHANNELS := [ShopConstant.CHANNEL.ATM, ShopConstant.CHANNEL.ZALOPAY, ShopConstant.CHANNEL.BANK_TRANSFER]

static var _instance: OfferFistPayData = null

var BEGIN_TIME_KEY := ""
var CHANNEL_IDS_KEY := ""
var CURRENT_CHANNEL_KEY := ""
var LAST_DAY_KEY := ""
var _channels: Array = []  # PaymentChannelInfo
var _beginTime := 0.0
var _currentShownChannel := 0
var _dayShow := ""
var _cycleLife := 3600.0  # TimeUtil.SECONDS_PER_HOUR
var _initialized := false


static func getInstance() -> OfferFistPayData:
	if _instance == null:
		_instance = OfferFistPayData.new()
	_instance.checkAndInitData()
	return _instance


## the instance without initialising it (login / logout hooks)
static func peekInstance() -> OfferFistPayData:
	return _instance


static func _today() -> String:
	return Time.get_date_string_from_system()  # TimeUtil.getCurrentDateString (yyyy-MM-dd, local)


func _initData() -> void:
	_initCachedKey()
	_initChannels()
	var now := TimeUtil.now()
	setAndCacheBeginTime(UserData.getNumberFromKey(BEGIN_TIME_KEY, now))
	var firstChannelId: int = _channels[0].getChannel() if _channels.size() > 0 else 0
	_currentShownChannel = int(UserData.getNumberFromKey(CURRENT_CHANNEL_KEY, firstChannelId))
	_dayShow = UserData.getStringFromKey(LAST_DAY_KEY, _today())
	_cacheDayShow()
	_cycleLife = 3600.0
	_initialized = not _getShopData().getListChannelsData().is_empty()


func _initCachedKey() -> void:
	var fmt := KEY + "_{type}_" + str(UserData.currentUserId)
	BEGIN_TIME_KEY = fmt.replace("{type}", "TIME")
	CHANNEL_IDS_KEY = fmt.replace("{type}", "CHANNEL_IDS")
	CURRENT_CHANNEL_KEY = fmt.replace("{type}", "CHANNEL")
	LAST_DAY_KEY = fmt.replace("{type}", "DAY")  # a new day starts over


## the gold shop, else the gem shop, else the current shop data
func _getShopData() -> ShopModuleData:
	var sm := ShopModule.getInstance()
	var gold := sm.getCacheShopData(ShopConstant.SHOP_TYPE.SHOP_GOLD)
	if gold and gold.getListChannelsData().size() > 0:
		return gold
	var gem := sm.getCacheShopData(ShopConstant.SHOP_TYPE.SHOP_DIAMOND)
	if gem and gem.getListChannelsData().size() > 0:
		return gem
	return ShopModuleData.getInstance()


## the channels with gifts, in the cached order
func _initChannels() -> void:
	var channels: Array = _getShopData().getListChannelsData().duplicate()
	ShopModuleData.getInstance().sortChannels(channels)
	_channels = channels.filter(func(c): return c and c.haveGift())
	var channelIds := _readChannelIds()
	if channelIds.size() > 0:
		_channels.sort_custom(func(a, b): return channelIds.find(a.channel) < channelIds.find(b.channel))
	_cacheChannelIds()


func _readChannelIds() -> Array:
	var raw := UserData.getStringFromKey(CHANNEL_IDS_KEY, "")
	var obj = JSON.parse_string(raw) if raw != "" else null
	var ids = obj.get("channelIds", []) if obj is Dictionary else []
	return (ids as Array).map(func(v): return int(v)) if ids is Array else []


func clearOnLogin() -> void:
	_channels = []
	_beginTime = 0
	_initialized = false


func cacheOnLogout() -> void:
	if _initialized:
		cacheData()


func checkAndInitData() -> void:
	if not Net.getIsLoggedIn():
		return
	if not _initialized:
		_initData()


func isInitialized() -> bool:
	return _initialized


func hasOffer() -> bool:
	return _channels.size() > 0


func getChannels() -> Array:
	return _channels


## {"channel": PaymentChannelInfo, "remainTime": s} of the channel shown now, or null. Past its hour the next one
## shows (a new day: the first). As in JS the index is found among the shown kinds (ATM / ZaloPay / VietQR) but
## taken from all the channels.
func getShowingChannel():
	var now := TimeUtil.now()
	var nChannel := _channels.size()
	if nChannel == 0:
		return null
	var channelIds: Array = _channels.map(func(c): return c.getChannel())
	var filteredChannelIds: Array = channelIds.filter(func(id): return SHOWN_CHANNELS.has(id))
	var elapsedTime := now - _beginTime
	var showIndex := maxi(0, filteredChannelIds.find(_currentShownChannel)) if _currentShownChannel else 0
	if elapsedTime < 0 or elapsedTime > _cycleLife:
		elapsedTime = 0
		setAndCacheBeginTime(now)
		var currentDay := _today()
		if _dayShow != currentDay:
			showIndex = 0
			setAndCacheDayShow(currentDay)
		elif _currentShownChannel:  # the channel after the one shown
			showIndex = filteredChannelIds.find(_currentShownChannel) + 1
			if showIndex >= nChannel:
				showIndex = 0
	var channel: PaymentChannelInfo = _channels[showIndex] if showIndex >= 0 and showIndex < nChannel else null
	if channel == null:
		return null
	_currentShownChannel = channel.getChannel()
	_cacheShownChannel()
	return {"channel": channel, "remainTime": _cycleLife - fmod(elapsedTime, _cycleLife)}


## once per channel and start time: the "shown" client log
func checkAndSendShowCntLog(channelId: int) -> void:
	if not channelId:
		return
	var flag := str(channelId) + "_" + str(int(_beginTime))
	var cacheKey := KEY_SHOW_CLIENT_LOG + "_" + str(UserData.currentUserId)
	if UserData.getStringFromKey(cacheKey, "") != flag:
		UserData.setStringFromKey(cacheKey, flag)
		pass  # TODO(GĐ3): SystemModule.sendClientLogRequest("Offer1stPayShow " + str(channelId))


## a purchase on a channel: its first pay offer is gone, the next one starts now
func onPaySuccess(channel: int) -> void:
	for i in _channels.size():
		var c: PaymentChannelInfo = _channels[i]
		if c and c.channel == channel:
			_channels.remove_at(i)
			setAndCacheBeginTime(TimeUtil.now())
			_cacheChannelIds()
			return


func cacheData() -> void:
	_cacheBeginTime()
	_cacheShownChannel()
	_cacheChannelIds()
	_cacheDayShow()


func setAndCacheBeginTime(value: float) -> void:
	_beginTime = value
	_cacheBeginTime()


func _cacheBeginTime() -> void:
	UserData.setNumberFromKey(BEGIN_TIME_KEY, _beginTime)


func _cacheShownChannel() -> void:
	UserData.setNumberFromKey(CURRENT_CHANNEL_KEY, _currentShownChannel)


func _cacheChannelIds() -> void:
	var ids: Array = _channels.filter(func(c): return c != null).map(func(c): return c.getChannel())
	UserData.setStringFromKey(CHANNEL_IDS_KEY, JSON.stringify({"channelIds": ids}))


func setAndCacheDayShow(value: String) -> void:
	_dayShow = value
	_cacheDayShow()


func _cacheDayShow() -> void:
	UserData.setStringFromKey(LAST_DAY_KEY, _dayShow)


## LogUtils BI tool log of the first pay popup (not ported)
func checkAndSendLogBITool(_action: String, _channelId: int = -1) -> void:
	pass  # TODO(GĐ3): LogUtils.sendBIToolLog(action, getExtraDataPopupBankrupt(OFFER_1ST, action, channelId))


func sendAutoPopupTracking(action: String, channelId: int = 0, isAuto: bool = false, fromFlow = null) -> void:
	OfferManager.getInstance().sendAutoPopupTracking(OfferManager.FEATURE.OFFER_1ST, action, "0", channelId, isAuto, 0, fromFlow)
