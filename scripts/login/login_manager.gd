## LoginManager — ported core of src/login/LoginManager.js (login by id, requestAfterLogin, logout)
## Portal / Facebook / Google / Apple logins come with the SDK work (GĐ6).
## Flow: loginWithID -> connect + handshake + LOGIN (LoginNetworkManager) -> requestAfterLogin -> USER_INFO -> LOBBY
class_name LoginManager
extends RefCounted

static var _inst: LoginManager = null


static func getInstance() -> LoginManager:
	if _inst == null:
		_inst = LoginManager.new()
		LoginNetworkManager.getInstance().addDelegate(_inst)
	return _inst


static func loginWithID(id: int) -> void:
	getInstance()
	UserData.currentUserId = id
	SystemManager.showProcessing(Localization.text("TXT_CONNECTING_SERVER"))
	LoginNetworkManager.getInstance().loginWithID(id)


# ──────────────────────── LoginNetworkManager delegate ────────────────────────

func onLoginResponse(_response: InPacket) -> void:
	requestAfterLogin()


func onLoginFailed(msg: String) -> void:
	SystemManager.hideProcessing()
	push_warning("[LoginManager] login failed: " + msg)
	PopupManager.popupInform(Localization.text("TXT_CONNECT_SERVER_FAIL") if msg.contains("Connect") else msg, "emo_11.png")


func onBanNotify(r: LoginPackets.BanNotifyResponse) -> void:
	SystemManager.hideProcessing()
	PopupManager.popupInform(r.reason, "emo_11.png")


## requestAfterLogin (POC subset: the rest of the list is added with each module)
func requestAfterLogin() -> void:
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
	InviteFriendModule.getInstance().reset()  # LoginManager resetModules
	InviteFriendModule.getInstance().sendLoginTokenRequest()
	InviteFriendModule.getInstance().cmdSendInviteFriendInfoRequest()
	RecommendUpdateData.getInstance().clearOnLogin()  # LoginManager resetModules
	RecommendUpdateNetworkHandler.getInstance().sendRecommendUpdateInfo(RecommendUpdateNetworkHandler.ACTION.DETECT)
	InviteFriendToBoardModule.getInstance().startPoolInvitations()  # MenuLayer.reqFeaturesInfo
	GiftVoucherManager.getInstance().getNetwork().sendInfoRequest()  # MemberShipNetworkHandler (membership info)
	BlindBoxManager.getInstance().getNetwork().sendGetBlindBoxInfo()  # LoginManager (ItemsNetworkHandler)
	RankingNewModule.getInstance().checkAndReqInfo()  # MenuLayer.reqFeaturesInfo
	ShopModule.getInstance().reset()  # LoginManager (a new login: the shop caches start over)
	ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_GOLD)  # requestPaymentInfo (first pay offer)
	ShopModule.getInstance().cmdSendShopInfo(ShopConstant.SHOP_TYPE.SHOP_DIAMOND)
	if OfferFistPayData.peekInstance():
		OfferFistPayData.peekInstance().clearOnLogin()
	OfferManager.getInstance().clearOnLogin()
	PopupRuleManager.clearOnLogin()  # LoginManager resetModules
	LobbyModule.getInstance().sendGetPopupInfo()
	ShopModule.getInstance().sendZLPPromoRequest()  # MenuLayer.reqFeaturesInfo
	ReplaceItemsManager.getInstance().requestExchangeSkinInfo()  # LoginManager
	GuildManager.getInstance().clearOnLogin()  # LoginManager resetModules (+ GuildNetworkClient)
	GuildManager.getInstance().getNetwork().sendGuildRequestServiceInfo()  # LoginManager
	OfferNetworkManager.getInstance().sendOfferInfoRequest(OfferConstant.TYPE.MAIN_MENU)  # LoginManager (offers)
	LobbyModule.getInstance().sendUpdateProfileUserInfo()
	LobbyModule.getInstance().sendItemInfoRequest()
	LobbyModule.getInstance().sendUpdateInventory()
	LobbyModule.getInstance().reqGetUserInfo()
	FishConfigManager.getInstance().loadConfig()
	MapSagaNetworkHandler.getInstance().sendMapSagaInfoRequest()
	NocIndexManager.getInstance().clearLogin()  # LoginManager resetModules
	Event36Manager.getInstance().clearLogin()  # LoginManager resetModules
	NocIndexManager.getInstance().preloadInfo()


func logout() -> void:
	GuildManager.getInstance().cacheOnLogout()  # LoginManager.cacheOnLogout
	if OfferFistPayData.peekInstance():
		OfferFistPayData.peekInstance().cacheOnLogout()  # LoginManager.cacheOnLogout
	LoginNetworkManager.getInstance().sendLogoutRequest()
	Net.disconnectServer()
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOGIN)
