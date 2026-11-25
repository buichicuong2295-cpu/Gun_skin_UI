## LoginManager — ported from src/login/LoginManager.js (login by id / Facebook / Google / cache, requestAfterLogin,
## logout). Portal (USE_PORTAL), web PC, VK / OK.RU and Apple logins are not ported.
## Social: loginFacebook / loginGoogle (SocialLogin, the native SDK token) -> _requestSessionKey (LoginPortal, HTTP)
## -> _onSessionKeyResponse -> _checkOldFacebookID -> connectAndLogin: connect + handshake + LOGIN with the session key
## (LoginNetworkManager, LoginData) -> requestAfterLogin -> USER_INFO -> LOBBY. A successful LOGIN caches LoginData
## (session key + login type): the next app start logs in with the cache (autoLogin / loginWithCache).
class_name LoginManager
extends RefCounted

static var _inst: LoginManager = null

var _loginLayer: Node = null
var _didStart := false
## tests: replaces connectAndLogin's connect + handshake + LOGIN (Callable())
var connectHook: Callable = Callable()


static func getInstance() -> LoginManager:
	if _inst == null:
		_inst = LoginManager.new()
		LoginNetworkManager.getInstance().addDelegate(_inst)
	return _inst


static func loginWithID(id: int) -> void:
	getInstance()
	UserData.currentUserId = id
	LoginData.getInstance().clear()
	LoginData.getInstance().setUserID(id)
	getInstance().connectAndLogin()


func setLoginLayer(loginLayer: Node) -> void:
	_loginLayer = loginLayer


func getLoginLayer() -> Node:
	return _loginLayer if is_instance_valid(_loginLayer) else null


## LoginManager.start: the first LOGIN screen of the app runs autoLogin, the later ones (logout, lost connection) only
## show the login popup. Returns false when the app already started.
func start() -> bool:
	if _didStart:
		return false
	_didStart = true
	autoLogin()
	return true


## autoLogin (not portal, not web PC): the cached session key, else the login popup (+ the automatic social login of
## the first start on live native builds)
func autoLogin() -> void:
	if not loginWithCache():
		var loginLayer := getLoginLayer()
		if loginLayer:
			loginLayer.popupLogin()
		if GC.isLive() and _isNative():
			_autoLoginFirstTime()


func loginWithCache() -> bool:
	LoginData.getInstance().loadCache()
	if LoginData.getInstance().getSessionKey() != "":
		connectAndLogin()
		return true
	return false


func _autoLoginFirstTime() -> void:
	match LoginConstant.getAutoLoginType():
		LoginPortal.LoginType.FACEBOOK:
			loginFacebook()
		LoginPortal.LoginType.GOOGLE:
			loginGoogle()


static func _isNative() -> bool:
	return OS.get_name() == "Android" or OS.get_name() == "iOS"


func loginFacebook() -> void:
	LoginData.getInstance().setLoginType(LoginPortal.LoginType.FACEBOOK)
	SocialLogin.getInstance().facebookLogin(_onFacebookLoginResponse)


func loginGoogle() -> void:
	LoginData.getInstance().setLoginType(LoginPortal.LoginType.GOOGLE)
	SocialLogin.getInstance().googleLogin(_onGoogleLoginResponse)


func _onFacebookLoginResponse(isSuccess: bool, data: Dictionary) -> void:
	print("[LoginManager] <_onFacebookLoginResponse> ", isSuccess)
	if isSuccess:
		LoginData.getInstance().setFacebookToken(str(data.get("accessToken", "")))
		_cacheWebDeviceID(str(data.get("userID", "")))
		_requestSessionKey()
	else:
		PopupManager.popupLoginFBGGFailed("Login Facebook failed", loginFacebook)


func _onGoogleLoginResponse(isSuccess: bool, token: String, id: String) -> void:
	print("[LoginManager] <_onGoogleLoginResponse> ", isSuccess, " ", id)
	if isSuccess:
		LoginData.getInstance().setGoogleToken(token)
		_cacheWebDeviceID(id)
		_requestSessionKey()
	else:
		PopupManager.popupLoginFBGGFailed("Login Google failed", loginGoogle)


## H5 only (!cc.sys.isNative): the device id of a web player is md5(social id), kept once
func _cacheWebDeviceID(socialID: String) -> void:
	if not OS.has_feature("web") or socialID == "":
		return
	if UserData.getStringFromKey(LoginConstant.CACHE["DEVICE_ID"], "") == "":
		UserData.setStringFromKey(LoginConstant.CACHE["DEVICE_ID"], socialID.md5_text())


func _requestSessionKey() -> void:
	SystemManager.showProcessing(" ")
	var socialName := LoginData.getInstance().getSocialName()
	var accessToken := LoginData.getInstance().getAccessToken()
	LoginPortal.requestSessionKeyFromPortal(socialName, accessToken, _onSessionKeyResponse)


func _onSessionKeyResponse(isSuccess: bool, data: Variant) -> void:
	print("[LoginManager] <_onSessionKeyResponse> ", isSuccess)
	if isSuccess:
		LoginData.getInstance().setSessionKey(str((data as Dictionary).get("sessionKey", "")))
		_checkOldFacebookID()
	else:
		SystemManager.hideProcessing()
		PopupManager.popupLoginFailed("Request session key failed", _requestSessionKey)


## Facebook on the VN market / sandbox / dev: the user's id in the old Facebook app (LoginData.facebookID, cached)
func _checkOldFacebookID() -> void:
	var isFacebook := LoginData.getInstance().isFacebook()
	var isServerVN: bool = GC.MARKET.get("countryCode", "") == "vn" or GC.SERVER_ID == GC.SERVER_SANDBOX \
			or GC.SERVER_ID == GC.SERVER_DEV
	if isFacebook and isServerVN:
		_requestFacebookIDs(LoginConstant.getFacebookIDsURL(LoginData.getInstance().getFacebookToken()))
	else:
		connectAndLogin()


func _requestFacebookIDs(url: String) -> void:
	SystemManager.showProcessing(Localization.text("TXT_REQUESTING_FACEBOOK_IDS"))
	LoginPortal.httpGetJSON(url, _onFacebookIDsResponse)


func _onFacebookIDsResponse(isSuccess: bool, jsonObject: Variant) -> void:
	if isSuccess and jsonObject is Dictionary:
		var didGetOldFacebookID := false
		var apps = jsonObject.get("data", [])
		if apps is Array:
			for appInfo in apps:
				if not appInfo is Dictionary:
					continue
				var app = appInfo.get("app", {})
				if app is Dictionary and str(app.get("id", "")) == LoginConstant.OLD_FACEBOOK_APP_ID:
					LoginData.getInstance().setFacebookID(str(appInfo.get("id", "")))
					didGetOldFacebookID = true
					break
		var paging = jsonObject.get("paging", {})
		var nextUrl: String = str(paging.get("next", "")) if paging is Dictionary else ""
		if not didGetOldFacebookID and nextUrl != "":
			_requestFacebookIDs(nextUrl)
		else:
			connectAndLogin()
	else:
		connectAndLogin()


func connectAndLogin() -> void:
	SystemManager.showProcessing(Localization.text("TXT_CONNECTING_SERVER"))
	if connectHook.is_valid():
		connectHook.call()
		return
	LoginNetworkManager.getInstance().connectAndLogin()


# ──────────────────────── LoginNetworkManager delegate ────────────────────────

func onLoginResponse(_response: InPacket) -> void:
	requestAfterLogin()


func onLoginFailed(msg: String) -> void:
	SystemManager.hideProcessing()
	push_warning("[LoginManager] login failed: " + msg)
	PopupManager.popupInform(Localization.text("TXT_CONNECT_SERVER_FAIL") if msg.contains("Connect") else msg, "emo_11.png")
	# a cached / social login hides the login popup: show it again so another account can be chosen
	var loginLayer := getLoginLayer()
	if loginLayer:
		loginLayer.popupLogin()


func onBanNotify(r: LoginPackets.BanNotifyResponse) -> void:
	SystemManager.hideProcessing()
	PopupManager.popupInform(r.reason, "emo_11.png")


## requestAfterLogin (POC subset: the rest of the list is added with each module)
func requestAfterLogin() -> void:
	if PrototypeQA.enabled():
		SystemModule.getInstance().sendGetTimeServer()
		SystemModule.getInstance().sendGameFunctionsRequest()
		LobbyModule.getInstance().sendUpdateProfileUserInfo()
		LobbyModule.getInstance().sendItemInfoRequest()
		LobbyModule.getInstance().sendUpdateInventory()
		LobbyModule.getInstance().reqGetUserInfo()
		FishConfigManager.getInstance().loadConfig()
		return
	SystemManager.showProcessing(Localization.text("TXT_LOADING_PROFILE"))
	SystemModule.getInstance().sendGetTimeServer()
	SystemModule.getInstance().sendGameFunctionsRequest()
	QuestModule.getInstance().sendQuestListRequest()
	MailModule.getInstance().sendGetMailsRequest()
	MedalShopModule.getInstance().sendMedalShopInfoRequest(MedalShopData.FROM_LOGIN)
	DailyModule.getInstance().sendDailyRewardInfoRequest()
	RebornNetworkHandler.getInstance().sendRebornInfoRequest()  # MenuLayer.reqFeaturesInfo
	PersonalRecordNetworkHandler.getInstance().sendPersonalRecordInfoRequest()  # lobby avatar red dot
	FriendModule.getInstance().sendGetFriendListRequest()
	FriendModule.getInstance().sendGetFriendRequestsRequest()
	InviteFriendModule.getInstance().sendLoginTokenRequest()
	InviteFriendModule.getInstance().cmdSendInviteFriendInfoRequest()
	RecommendUpdateNetworkHandler.getInstance().sendRecommendUpdateInfo(RecommendUpdateNetworkHandler.ACTION.DETECT)
	InviteFriendToBoardModule.getInstance().startPoolInvitations()  # MenuLayer.reqFeaturesInfo
	GiftVoucherManager.getInstance().getNetwork().sendInfoRequest()  # MemberShipNetworkHandler (membership info)
	BlindBoxManager.getInstance().getNetwork().sendGetBlindBoxInfo()  # LoginManager (ItemsNetworkHandler)
	RankingNewModule.getInstance().checkAndReqInfo()  # MenuLayer.reqFeaturesInfo
	ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_GOLD)  # requestPaymentInfo (first pay offer)
	ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_DIAMOND)
	LobbyModule.getInstance().sendGetPopupInfo()
	ShopModule.getInstance().sendZLPPromoRequest()  # MenuLayer.reqFeaturesInfo
	ReplaceItemsManager.getInstance().requestExchangeSkinInfo()  # LoginManager
	GuildManager.getInstance().getNetwork().sendGuildRequestServiceInfo()  # LoginManager
	OfferNetworkManager.getInstance().sendOfferInfoRequest(OfferConstant.TYPE.MAIN_MENU)  # LoginManager (offers)
	LobbyModule.getInstance().sendUpdateProfileUserInfo()
	LobbyModule.getInstance().sendItemInfoRequest()
	LobbyModule.getInstance().sendUpdateInventory()
	LobbyModule.getInstance().reqGetUserInfo()
	FishConfigManager.getInstance().loadConfig()
	MapSagaNetworkHandler.getInstance().sendMapSagaInfoRequest()
	NocIndexManager.getInstance().preloadInfo()


## clearDataBeforeLogin (LoginNetworkManager.sendLoginRequest, so every LOGIN: another account after a logout, a
## reconnect, a cheat re-login): the data of the last account is cleared before the new one's arrives. An event /
## module the new account doesn't get info for stays off instead of showing the old account's data (the JS list, in
## its order; Event25Data, Event35, the ranking hub, unlock feature dots, the blind box / reward queues and the event
## cycle timers are cleared here too, the JS keeps them). A new module with user data adds its clear here
## (tests/scene/test_logout_reset.gd lists every singleton).
func clearDataBeforeLogin() -> void:
	FreemodeData.getInstance().clearOnLogin()
	PopupManager.clearOnLogin()
	OfferData.getInstance().clearOnLogin()
	WheelData.getInstance().clearOnLogin()
	MedalShopData.getInstance().clear()  # game.medalShopData.clear
	DataBCModule.getInstance().reset()
	DailyModule.getInstance().reset()
	AccumulatePayModule.getInstance().reset()
	FriendModule.getInstance().reset()
	MailData.getInstance().reset()
	InviteFriendModule.getInstance().reset()
	DataLatCa.getInstance().reset()  # DataLatCaModule.reset
	# LobbyModule.reset / RoomModule.reset: myUserInfo and the gun lists come again with USER_INFO / CONSTANTS
	# (RoomModule.onDisconnect clears its session); DataShareImageModule, Event14Data: not ported
	ShopModule.getInstance().reset()
	Event16Manager.getInstance().resetOnLogin()
	Event15Data.getInstance().clearLogin()  # + Event15Manager.clearOnLogin
	Event25Manager.getInstance().reset()  # clearOnLogin + Event25Data.clearLogin
	Event22Module.getInstance().clearOnLogin()
	Event23Manager.getInstance().resetOnLogin()
	Event24Manager.getInstance().resetOnLogin()
	AchievementData.getInstance().clear()
	# EventsManager.clearOnLogin: portalEventEnable (portal events not ported)
	InventoryManager.getInstance().reset()
	RankingNewModule.getInstance().reset()
	RecommendUpdateData.getInstance().clearOnLogin()
	AvatarModule.getInstance().clearOnLogin()
	DailyModuleData.getInstance().clearOnLogin()
	LuckyStarManager.getInstance().clearOnLogin()
	PersonalRecordData.getInstance().clearOnLogin()
	VipData.getInstance().clearOnLogin()
	VipManager.getInstance().clearOnLogin()
	GuildManager.getInstance().clearOnLogin()  # + GuildNetworkClient.clearOnLogin
	SurveyManager.getInstance().clearOnLogin()
	if OfferFistPayData.peekInstance():
		OfferFistPayData.peekInstance().clearOnLogin()
	OfferManager.getInstance().clearOnLogin()
	MapSagaModule.getInstance().clearOnLogin()
	# ShopModuleData.reset: the channels / packs come again with the shop info (ShopModule.reset above)
	MemberShipData.getInstance().clearOnLogin()
	ItemSet.getMine().resetOnLogin()  # game.userData.itemSet.resetOnLogin
	ItemsManager.getInstance().clear()  # ItemsManager.clearOnLogin
	# ABTestModule, pickLuckManager: not ported
	ProphecyManager.getInstance().clearLogin()
	PopupRuleManager.clearOnLogin()
	ReplaceItemsManager.getInstance().clearLogin()
	Event27Manager.getInstance().clearLogin()
	Event28Manager.getInstance().clearLogin()
	Event37Manager.getInstance().clearLogin()
	Event30Manager.getInstance().clearLogin()
	Event31Module.getInstance().clearOnLogin()
	Event33Manager.getInstance().clearLogin()
	Event36Manager.getInstance().clearLogin()
	GiftVoucherManager.getInstance().clearOnLogin()
	StreakManager.getInstance().clearOnLogin()
	EndlessBossManager.getInstance().clearOnLogin()
	# CardCollectionManager: not ported
	NocIndexManager.getInstance().clearLogin()
	# not in the JS list: data a new account may not get again
	Event35Manager.getInstance().clearLogin()
	RankingCommonModule.getInstance().clearLogin()
	UnlockFeatureData.getInstance().clearOnLogin()
	ItemVipCoupon.getInstance().initData()
	ChannelMissionData.getInstance().reset()
	BlindBoxManager.getInstance().clearOnLogin()
	RewardOpeningQueueManager.getInstance().clear()
	EventCycleHintRefreshManager.getInstance().reset()


## logout (native, not portal): the cached login is cleared and the SDK sessions closed, so the login popup lets the
## player switch account (no auto login on the next LOGIN screen)
func logout() -> void:
	LoginNetworkManager.getInstance().sendLogoutRequest()
	GuildManager.getInstance().cacheOnLogout()  # LoginManager.cacheOnLogout
	if OfferFistPayData.peekInstance():
		OfferFistPayData.peekInstance().cacheOnLogout()  # LoginManager.cacheOnLogout
	LoginData.getInstance().clear()
	LoginData.getInstance().cache()
	Net.serverInfo.resetIndex()
	LoginPortal.logout()
	SocialLogin.getInstance().googleLogout()
	SocialLogin.getInstance().facebookLogout()
	_didStart = true
	Net.disconnectServer()
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOGIN)
