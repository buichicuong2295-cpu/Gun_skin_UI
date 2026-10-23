## GuildManager — ported from src/game/guild/GuildManager.js
## The guild ("Làng chài"): service availability, my guild / league / common info, the guild list, the open guild
## popups (kept here so network answers can update them), quests, shop, contributions, locations, red dot, popups
## shown from the lobby queue (introduction, position changed, claim reward), level-up check, weekly warnings.
class_name GuildManager
extends RefCounted

const C := preload("res://scripts/guild/guild_constants.gd")

static var _instance: GuildManager = null
static var INVITED_USER: Array = []
static var REQUESTED_JOIN_GUILD: Array = []
static var POS_SPAWN_TOKEN_LEAGUE: Array = []
## GUILD_CONSTANTS runtime values: chat poll period (server config, grows while the chat is quiet), chat cooldown end
static var TIME_TO_UPDATE_CHAT := 5
static var TIME_TO_UPDATE_CHAT_ORIGINAL := 5
static var ENABLE_CHAT_TIME := 0.0

var _isAvailable := false
var _commonInfo: GuildCommonInfo = null
var _myGuild: GuildData = null
var _myLeague: GuildLeagueInfo = null
var _listGuild: Array = []  # GuildData
var _guildIcon = null
# the open popups (untyped: guild views)
var _guildSearchPopup = null
var _guildCreationPopup = null
var _guildDetailPopup = null
var _guildMainPopup = null
var _guildNewsPopup = null
var _guildRankingPopup = null
var _contributePopup = null
var _questIcon = null
var _serviceInfo: Dictionary = {}  # {ip, port}
var _funcQueue: Array = []
var _guildRankingData = null
var _networkHandler: GuildNetworkHandler = null
var _myPoint := 0.0  # my contribute points
var _shopItems: Array = []  # GuildShopItemData
var _weeklyResetShopTime := 0.0  # ms
var _contributeConfigData: GuildContributeConfigData = null
var _questData := GuildQuestData.new()
var _locationInfos: Dictionary = {}  # code -> province dict {code, name, fullName, codeName}
var _locationList: Array = []
var _defaultProvinceCode := ""
var _lastGuildLevelNotify := -2  # cache on RAM
var _levelUpCheckId := 0
var _usersInfo: Dictionary = {}
var _quickJoinCallback: GuildData.CallbackObj = null
var _hasWarningWeeklyLastDay := false
var _isReddotShop := true
var _isGuideToContribute := false


static func getInstance() -> GuildManager:
	if _instance == null:
		_instance = GuildManager.new()
	return _instance


func _init() -> void:
	_networkHandler = GuildNetworkHandler.getInstance()
	_networkHandler.setManager(self)
	reset()


func getNetwork() -> GuildNetworkHandler:
	return _networkHandler


func reset() -> void:
	_isAvailable = false
	_myGuild = null
	_myLeague = null
	_listGuild = []
	_commonInfo = null
	_guildIcon = null
	_guildSearchPopup = null
	_guildCreationPopup = null
	_guildDetailPopup = null
	_guildMainPopup = null
	_guildNewsPopup = null
	_usersInfo = {}
	_funcQueue = []
	_shopItems = []
	_weeklyResetShopTime = 0
	_questData = GuildQuestData.new()
	_locationInfos = {}
	_lastGuildLevelNotify = -2
	_quickJoinCallback = null
	_hasWarningWeeklyLastDay = false
	_isReddotShop = true


## LoginManager: a new login
func clearOnLogin() -> void:
	reset()
	INVITED_USER = []
	REQUESTED_JOIN_GUILD = []
	POS_SPAWN_TOKEN_LEAGUE = []
	_networkHandler.clearOnLogin()
	GuildNetworkClient.getInstance().clearOnLogin()


func cacheOnLogout() -> void:
	cacheMyGuildInfo()


## SystemModule.notifyBot: a toast
static func notifyBot(message: String) -> void:
	NotificationLayer.getInstance().notifyBot(message)


func _myId() -> int:
	return GuildUtils.myUserId()


func isAvailable() -> bool: return _isAvailable
func setIsAvailable(b: bool) -> void: _isAvailable = b
func getServiceInfo() -> Dictionary: return _serviceInfo
func setServiceInfo(info: Dictionary) -> void: _serviceInfo = info
func getGuildCommonInfo() -> GuildCommonInfo: return _commonInfo
func setGuildCommonInfo(info: GuildCommonInfo) -> void: _commonInfo = info
func getMyGuildInfo() -> GuildData: return _myGuild
func setMyGuildInfo(info: GuildData) -> void: _myGuild = info
func getMyGuildLeagueInfo() -> GuildLeagueInfo: return _myLeague
func setMyGuildLeagueInfo(info: GuildLeagueInfo) -> void: _myLeague = info
func getListGuild() -> Array: return _listGuild
func setListGuild(guilds: Array) -> void: _listGuild = guilds
func getGuildIcon(): return _guildIcon
func setGuildIcon(icon) -> void: _guildIcon = icon
func getGuildSearchPopup(): return _guildSearchPopup
func setGuildSearchPopup(popup) -> void: _guildSearchPopup = popup
func getGuildNewsPopup(): return _guildNewsPopup
func setGuildNewsPopup(value) -> void: _guildNewsPopup = value
func getGuildCreationPopup(): return _guildCreationPopup
func setGuildCreationPopup(popup) -> void: _guildCreationPopup = popup
func getGuildDetailPopup(): return _guildDetailPopup
func setGuildDetailPopup(popup) -> void: _guildDetailPopup = popup
func getGuildMainPopup(): return _guildMainPopup if _guildMainPopup and is_instance_valid(_guildMainPopup) else null
func setGuildMainPopup(popup) -> void: _guildMainPopup = popup


func hideMainLayer() -> void:
	var main = getGuildMainPopup()
	if main:
		main.hide_popup()


func getGuildRankingPopup(): return _guildRankingPopup
func setGuildRankingPopup(popup) -> void: _guildRankingPopup = popup
func getGuildRankingData(): return _guildRankingData
func setGuildRankingData(data) -> void: _guildRankingData = data


func hasLeague() -> bool:
	return _myLeague != null and _myLeague.hasLeague()


func getGuildInfo(guildId: int) -> GuildData:
	if _myGuild and _myGuild.getGuildID() == guildId:
		return _myGuild
	for g in _listGuild:
		if g and g.getGuildID() == guildId:
			return g
	return null


func getMyGuildId() -> int:
	return _myGuild.getGuildID() if _myGuild else -1


func hasGuild() -> bool:
	return _myGuild != null and not _myGuild.isDeleted()


func getMeInMyGuild() -> GuildMemberData:
	return _myGuild.getMe() if _myGuild else null


## the lobby guild button's red dot
func hasRedDot() -> bool:
	if _commonInfo == null or not _commonInfo.isUnlockFeature():
		return false
	var me := _myGuild.getMe() if _myGuild else null
	var hasGift := _commonInfo.hasDailyRequestGift() or not _commonInfo.isRequestedGift()
	var hasInvite := _myGuild == null and _commonInfo.hasInvitation()
	var hasForm := _myGuild != null and me != null and me.canRemoveMember() and _myGuild.getGuildApplicationForms().size() > 0
	return hasGift or hasInvite or hasForm or hasQuestRedDot() or canFreeContribute() or isWarningGuildDeleted() \
		or hasReddotShop()


## the gold item of the shop can still be bought
func hasReddotShop() -> bool:
	if not hasGuild() or _shopItems.is_empty():
		return false
	for item in _shopItems:
		if item.getItemId() == ItemConstants.ITEM_ID.GOLD:
			return _isReddotShop and item.getRemainingLimit() > 0 and _myGuild.getLevel() >= item.getRequiredGuildLevel()
	return false


func setReddotShop(value: bool) -> void:
	_isReddotShop = value


## a free contribution left today
func canFreeContribute() -> bool:
	if _contributeConfigData == null or _contributeConfigData.hasReachLimit():
		return false
	return _contributeConfigData.hasFreeCount()


func canContribute() -> bool:
	return _contributeConfigData != null and not _contributeConfigData.hasReachLimit()


## once per user
func hasRedDotTouchBadge() -> bool:
	var key := "guild_touch_badge_reddot%d" % _myId()
	var has := UserData.getBoolFromKey(key, true)
	if has:
		UserData.setBoolFromKey(key, false)
	return has


func hasQuestRedDot() -> bool:
	return _questData.hasCompletedQuest()


## the introduction popup, once per user, when the feature is open
func hasIntroduction() -> bool:
	if not _isAvailable:
		return false
	if _commonInfo and not _commonInfo.isUnlockFeature():
		return false
	var key := "guild_introduction_%d" % _myId()
	var has := UserData.getBoolFromKey(key, true)
	if has:
		UserData.setBoolFromKey(key, false)
	return has


func isUnlockFeature() -> bool:
	return _commonInfo != null and _commonInfo.isUnlockFeature()


func hasFishInLeague(fishType: int) -> bool:
	return _myLeague != null and _myLeague.hasFishInLeague(fishType)


func onMyLeavingGuild() -> void:
	saveLastGuildLevelNotify(-1)
	_myGuild = null
	_questData.clearQuests()
	EventBus.dispatchCustomEvent(CustomEvent.GUILD_QUEST_UPDATE, {"quest": null, "updateType": C.QUEST_UPDATE_TYPE.CANCEL_QUEST})


## the lobby guild button: search (no guild / deleted), else the guild lobby
func showPopupFeature() -> void:
	if checkAndRequestClaimRankUserReward():
		requestClaimRankUserReward()
	if _myGuild == null:
		GuildSearchPopup.showPopupSearch()
	elif _myGuild.isDeleted():
		if isWarningGuildDeleted() and not checkAndRequestClaimRankUserReward():
			if GuildFailWeeklyContributePopup.showPopup() == null:
				GuildSearchPopup.showPopupSearch()
		else:
			GuildSearchPopup.showPopupSearch()
	else:
		GuildLobby.showLayer(_myGuild)


func showRewardPopup(gifts: Array) -> void:
	if gifts.is_empty():
		return
	var parent := _runningScene()
	if parent == null or parent.get_node_or_null("GuildRewardPopup"):
		return
	var popup := GuildRewardPopup.create()
	popup.name = "GuildRewardPopup"
	popup.z_index = 10
	parent.add_child(popup)
	popup.setItems(gifts)
	popup.play()
	LobbyModule.getInstance().sendUpdateProfileUserInfo()


func showLeagueRewardPopup(gifts: Array, rank: int) -> GuildLeagueClaimRewardLayer:
	if gifts.is_empty():
		return null
	var parent := _runningScene()
	if parent == null or parent.get_node_or_null("GuildLeagueRewardPopup"):
		return null
	var popup := GuildLeagueClaimRewardLayer.create()
	popup.name = "GuildLeagueRewardPopup"
	popup.z_index = 10
	parent.add_child(popup)
	popup.setItems(gifts)
	popup.setRank(rank)
	popup.show_popup()
	LobbyModule.getInstance().sendUpdateProfileUserInfo()
	return popup


## after creating: "created" popup, then the league info and the guild lobby
func showPopupCreateGuildSuccessfully(info: GuildData) -> void:
	if info == null:
		return
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("PopupCreateGuildSuccessfully"):
		return
	var popup := GuildInformPopup.new()
	popup.name = "PopupCreateGuildSuccessfully"
	parent.add_child(popup)
	popup.setGuildName(info.getGuildName())
	popup.setTitle(Localization.text("txt_create_guild_successfully"))
	popup.setBadge(GuildUtils.getGuildBadgeFile(info.getGuildAvatar()))
	popup.setHideCallback(func(): _networkHandler.sendGetMyGuildLeagueInfo(func(): GuildLobby.showLayer(info)))
	popup.show_popup()


func _informWithEmo(name_: String, emo: String, message: String) -> PopupInformWithEmo:
	var parent := _runningScene()
	if parent == null or parent.get_node_or_null(name_):
		return null
	var popup := PopupInformWithEmo.new()
	popup.name = name_
	parent.add_child(popup)
	popup.setEmo(emo)
	popup.setMessage(message)
	return popup


func showPopupKicked() -> void:
	_informWithEmo("GuildPopupKicked", "emo_16.png", Localization.text("txt_guild_kicked"))


func showPopupLeaveGuildSuccessfully() -> void:
	_informWithEmo("PopupLeaveGuildSuccessfully", "emo_8.png", Localization.text("txt_leave_guild_successfully"))


## "joined": OK opens the guild (in the lobby); the quick join callback runs when it hides
func onJoinSuccess() -> void:
	var parent := _runningScene()
	if parent == null or parent.get_node_or_null("PopupJoinGuildSuccessfully"):
		return
	EventBus.dispatchCustomEvent(CustomEvent.HIDE_RANKING_COMMON_POPUP)
	var popup := _informWithEmo("PopupJoinGuildSuccessfully", "emo_8.png", Localization.text("txt_join_guild_successfully"))
	if popup == null:
		return
	var callback := Callable()
	if _quickJoinCallback and not _quickJoinCallback.isExpired():
		callback = _quickJoinCallback.getCallback()
	_quickJoinCallback = null
	popup.setOkFunc(func():
		if _myGuild:
			if ScreenMgr.getCurScreenId() == ScreenMgr.SCREEN_ID.LOBBY:
				showPopupFeature()
			saveLastGuildLevelNotify())
	if callback.is_valid():
		popup.setHideCallback(callback)


func showPopupInformGuildFull() -> void:
	_informWithEmo("PopupInformGuildFull", "emo_6.png", Localization.text("txt_inform_guild_full"))


func showPopupInformGuildFullMail() -> void:
	_informWithEmo("showPopupInformGuildFullMail", "emo_6.png", Localization.text("Danh sách duyệt đơn của Làng Chài đã dầy"))


func showPopupInformUserHadGuild() -> void:
	_informWithEmo("PopupInformUserHadGuild", "emo_6.png", Localization.text("txt_user_had_guild"))


func showPopupCannotKick() -> void:
	_informWithEmo("GuildPopupCannotKick", "emo_16.png", Localization.text("txt_guild_league_top3_cannot_kick"))


func showPopupCannotKickMemberWithMembership(member: GuildMemberData) -> void:
	if member == null:
		return
	var cardName := Localization.text("txt_member_ship_card_%d" % member.getMembershipLevel())
	var s := Localization.text("txt_guild_cannot_kick_member_with_membership").replace("{1}", cardName)
	_informWithEmo("GuildPopupCannotKickMemberWithMembership_%d" % member.getUserID(), "emo_16.png", s)


func showPopupCannotKickGuildVice() -> void:
	_informWithEmo("opupCannotKickGuildVice", "emo_16.png", Localization.text("txt_guild_cannot_kick_guild_vice"))


## top-3 league rewards first, then the rest of the queue
func checkAndInitFuncQueue() -> void:
	if checkAndRequestClaimRankUserReward():
		_funcQueue.append(func(): _networkHandler.sendClaimRankUserReward())
	shiftAndDoFuncQueue()


func shiftAndDoFuncQueue() -> void:
	if _funcQueue.is_empty():
		return
	var f: Callable = _funcQueue.pop_front()
	if f.is_valid():
		f.call()


func checkAndRequestClaimGift() -> bool:
	return _commonInfo.hasDailyRequestGift() if _commonInfo else false


func checkAndRequestClaimRankUserReward() -> bool:
	return _myLeague.hasTopRankReward() if _myLeague else false


func cacheMyGuildInfo() -> void:
	var id := _myId()
	UserData.setNumberFromKey("my_guild_id_%d" % id, _myGuild.getGuildID() if _myGuild else -1)
	if _myGuild == null:
		return
	var me := _myGuild.getMe()
	UserData.setStringFromKey("my_guild_name_%d" % id, _myGuild.getGuildName())
	UserData.setNumberFromKey("my_guild_avatar_%d" % id, _myGuild.getGuildAvatar())
	UserData.setNumberFromKey("my_guild_position_%d" % id, me.getPosition() if me else -1)


## my position changed since the last session (promoted / demoted)
func checkChangePosition() -> bool:
	var me := _myGuild.getMe() if _myGuild else null
	var newPosition := me.getPosition() if me else -1
	var oldPosition := int(UserData.getNumberFromKey("my_guild_position_%d" % _myId(), -1))
	return newPosition > 0 and oldPosition > 0 and newPosition != oldPosition


## I had a guild last session and have none now: I was kicked
func checkBeKicked() -> void:
	var id := _myId()
	var guildId := int(UserData.getNumberFromKey("my_guild_id_%d" % id, -1))
	if guildId > 0 and _myGuild == null:
		var notify := GuildData.create()
		notify.setGuildID(guildId)
		notify.setGuildAvatar(int(UserData.getNumberFromKey("my_guild_avatar_%d" % id, 1)))
		notify.setGuildName('"' + UserData.getStringFromKey("my_guild_name_%d" % id, "") + '"')
		if _commonInfo:
			_commonInfo.setKickedNotifies([notify])
	refreshRedDot()


## "you were promoted / demoted" (1 = shown, -1 = not)
func popupChangePosition(hideCallback: Callable) -> int:
	if _myGuild == null:
		return -1
	var oldPosition := int(UserData.getNumberFromKey("my_guild_position_%d" % _myId(), -1))
	if oldPosition < 0:
		return -1
	var me := _myGuild.getMe()
	var newPosition := me.getPosition() if me else -1
	if newPosition < 0 or newPosition == oldPosition:
		return -1
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("PopupGuildChangePosition"):
		return -1
	var isPromote := GuildUtils.comparePosition(newPosition, oldPosition)
	var popup := GuildInformPopup.new()
	popup.name = "PopupGuildChangePosition"
	parent.add_child(popup)
	popup.setBadge(GuildUtils.getGuildBadgeFile(_myGuild.getGuildAvatar()))
	popup.setTitleVisible(false)
	popup.setGuildName(_myGuild.getGuildName())
	popup.setTitle(Localization.text("txt_you_be_promoted" if isPromote else "txt_you_be_demoted"))
	popup.setHideCallback(hideCallback)
	popup.show_popup()
	return 1


## "your request is completed": OK opens the guild news and claims the gift
func popupRemindClaimGift(hideCallback: Callable) -> int:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("popupRemindClaimGift"):
		return -1
	var popup := GuildInformPopup.new()
	popup.name = "popupRemindClaimGift"
	parent.add_child(popup)
	popup.setTitle("")
	popup.setBadge("guild_icon_gift.png")
	popup.setGuildName(Localization.text("txt_guild_complete_request"))
	popup.setTxtOK(Localization.text("TXT_GET_NOW"))
	popup.setOkFunc(func():
		showPopupFeature()
		doActionClaimRequestGift(0.75))
	popup.setHideCallback(hideCallback)
	popup.show_popup()
	return 1


func doActionClaimRequestGift(delayTime: float) -> void:
	var mainPopup = getGuildMainPopup()
	if mainPopup:
		GuildNewsPopup.showPopup(mainPopup)
		mainPopup.get_tree().create_timer(delayTime).timeout.connect(func(): _networkHandler.sendClaimDailyRequestGift())


## can't join yet: the "join again in ..." popup
func checkCanJoinGuild() -> bool:
	if _commonInfo == null:
		return true
	if not _commonInfo.canJoinGuild():
		var s := Localization.text("txt_guild_join_remain").replace("@time@", _commonInfo.getTimeToJoinGuildMessageString())
		PopupManager.inform(s, "emo_12.png")
		return false
	return true


## the news tab to open first: league rewards, else requests, else chat
func getHighLightTab() -> int:
	if _myLeague and _myLeague.hasLeague() and _myLeague.hasReward():
		return C.FILTER_MESSAGES.LEAGUE
	if _myGuild and _myGuild.getRequests().size() > 0:
		return C.FILTER_MESSAGES.REQUEST
	return C.FILTER_MESSAGES.CHAT


func addUserFreemodeInfo(userId: int, guildId: int, guildBadge: int, guildName: String, guildMedal: int) -> void:
	_usersInfo[userId] = {"guildId": guildId, "guildName": guildName, "guildMedal": guildMedal, "guildAvatar": guildBadge}


func getUserFreemodeInfo(userId: int):
	return _usersInfo.get(userId)


func getOrDefaultGuildId(guildId: int) -> int:
	if guildId == 0 and _myGuild == null:
		return -1
	return guildId if guildId else _myGuild.getGuildID()


## join any open guild (the item buff that needs a guild); callback: a GuildData.CallbackObj
func requestQuickJoin(callback: GuildData.CallbackObj = null) -> void:
	if not checkCanJoinGuild():
		return
	_quickJoinCallback = callback
	_networkHandler.sendProtobuf(ProtoCmd.GUILD_QUICK_JOIN)


func requestQuestList() -> void:
	_networkHandler.sendProtobuf(ProtoCmd.GUILD_QUEST_LIST)


func requestGuildNews() -> void:
	_networkHandler.sendProtobuf(ProtoCmd.GUILD_DAILY_NEWS)


func requestContributeConfigInfo() -> void:
	_networkHandler.sendProtobuf(ProtoCmd.GUILD_CONTRIBUTE_CONFIG)


func requestClaimQuest() -> void:
	_networkHandler.sendProtobuf(ProtoCmd.GUILD_QUEST_CLAIM)


func requestDoQuest(questId: int) -> void:
	_networkHandler.sendProtobuf(ProtoCmd.GUILD_QUEST_SELECT, Proto.encode("guild.RequestGuildQuestStart", {"questId": questId}))


func requestCancelQuest() -> void:
	_networkHandler.sendProtobuf(ProtoCmd.GUILD_QUEST_CANCEL)


func requestShopBuy(itemId: int, amount: int, shopID: int) -> void:
	_networkHandler.sendProtobuf(ProtoCmd.GUILD_SHOP_BUY, Proto.encode("guild.RequestGuildShopBuy",
		{"itemId": itemId, "count": amount, "shopID": shopID}))


func requestContribute(id: int) -> void:
	_networkHandler.sendProtobuf(ProtoCmd.GUILD_CONTRIBUTE, Proto.encode("guild.RequestGuildContribute", {"id": id}))


func requestClaimRankUserReward() -> void:
	_networkHandler.sendClaimRankUserReward()


func onQuestListResponse(response: Dictionary) -> void:
	var quests: Array = response.get("quests", []).map(func(q): return GuildQuestItemData.parseFromFlatObj(q))
	var current = response.get("currentQuest")
	# JS: currentQuest && Object.keys(currentQuest).length > 0 — protobufjs keeps the defaults on the prototype, so
	# a sub-message sent with no field (the server's "no current quest") has no own key and is skipped. Proto.decode
	# fills every default: skip one whose fields are all defaults (it showed as a txt_guild_quest_action_0 row)
	if current is Dictionary and _hasProtoField(current):
		var currentQuest := GuildQuestItemData.parseFromFlatObj(current)
		if currentQuest.isDoing():
			_questData.setDoingQuest(currentQuest)
		if not currentQuest.isExpired() or currentQuest.isCompleted():
			quests.append(currentQuest)
	_questData.setQuests(quests)
	_questData.setLimitPerDay(int(response.get("limitPerDay", 0)))
	_questData.setDailyCount(int(response.get("dailyCount", 0)))
	_questData.setRefreshTime(float(response.get("refreshTime", 0)))
	_questData.setRemainAvailableOfferCoupon(int(response.get("dailyRemainOfferCoupon", 0)))
	_questData.setExtraRewards(response.get("extraRewards", []))


## a decoded (Proto.decode) message has a field that is not its default (0 / "" / false / [] / {} / null): what an
## own key of the protobufjs message tells (proto3 does not send default values)
static func _hasProtoField(msg: Dictionary) -> bool:
	for v in msg.values():
		if v == null:
			continue
		match typeof(v):
			TYPE_INT, TYPE_FLOAT:
				if v != 0:
					return true
			TYPE_BOOL:
				if v:
					return true
			TYPE_STRING, TYPE_ARRAY, TYPE_DICTIONARY, TYPE_PACKED_BYTE_ARRAY:
				if not v.is_empty():
					return true
			_:
				return true
	return false


func onGuildContributeConfigInfo(response: Dictionary) -> void:
	_contributeConfigData = GuildContributeConfigData.parseFromFlatObj(response)
	EventBus.dispatchCustomEvent(CustomEvent.GUILD_CONTRIBUTE_CONFIG_INFO)


func onGuildContribute(response: Dictionary) -> void:
	var rewardPoint := float(response.get("rewardPoint", 0))
	if GuildUtils.isMe(int(response.get("userId", 0))):
		updateMyPoint(float(response.get("myPoint", 0)))
		if _contributeConfigData:
			_contributeConfigData.onContribute(int(response.get("id", 0)))
			_contributeConfigData.addContributePoint(rewardPoint)
		EventBus.dispatchCustomEvent(CustomEvent.GUILD_CONTRIBUTE_SUCCESS, response)
		scheduleCheckGuildLevelUp(1)
		requestContributeConfigInfo()
		LobbyModule.getInstance().sendUpdateProfileUserInfo()
		refreshRedDot()
	else:
		scheduleCheckGuildLevelUp(1)  # wait for the guild's new info
	if _myGuild == null:
		return
	var me := _myGuild.getMe()
	if me:
		me.addContributePoint(rewardPoint)
	_myGuild.getGuildExpInfo()["currentExp"] = float(_myGuild.getGuildExpInfo().get("currentExp", 0)) + rewardPoint
	_networkHandler.sendMyGuildInfo2Request()
	EventBus.dispatchCustomEvent(CustomEvent.GUILD_USER_POINT_CHANGED + "_%d" % _myId(), response)


func updateMyPoint(newPoint: float) -> void:
	_myPoint = newPoint


## quest started / progressed / cancelled; event data: {quest, updateType}
func onQuestUpdateResponse(response: Dictionary) -> void:
	var updateType := int(response.get("updateType", 0))
	var newQuestInfo := GuildQuestItemData.parseFromFlatObj(response.get("quest") if response.get("quest") != null else {})
	var questId := newQuestInfo.getQuestId()
	var quest: GuildQuestItemData = null
	match updateType:
		C.QUEST_UPDATE_TYPE.SELECT_QUEST:
			quest = _questData.startDoingQuest(questId, newQuestInfo.getExpiredTime())
			var main = getGuildMainPopup()
			if main:
				main.startDoingQuest(quest)
		C.QUEST_UPDATE_TYPE.UPDATE_PROGRESS:
			quest = _questData.updateQuestProgress(questId, newQuestInfo.getCurrentProgress())
			refreshRedDot()
			if quest and quest.isCompleted():
				notifyQuestCompleted(quest)
		C.QUEST_UPDATE_TYPE.CANCEL_QUEST:
			quest = _questData.cancelQuest()
	EventBus.dispatchCustomEvent(CustomEvent.GUILD_QUEST_UPDATE, {"quest": quest, "updateType": updateType})


func notifyQuestCompleted(quest: GuildQuestItemData) -> void:
	if quest == null:
		return
	var icon := GuildQuestTypeIcon.create()
	icon.setData(quest)
	var message := Localization.text("txt_guild_quest_completed_notify").replace("{quest}", quest.getPlainDescription())
	NotificationLayer.getInstance().notifyWithOneSprite(message, icon)


func onQuestClaimResponse(response: Dictionary) -> void:
	var rewardPoints := float(response.get("rewardPoints", 0))
	var extraRewards: Array = response.get("extraRewards", [])
	_questData.claimQuest()
	if _contributeConfigData:
		_contributeConfigData.addContributePoint(rewardPoints)
	if _myGuild:
		_myGuild.addContributePoints(_myId(), rewardPoints)
	var popup = GuildQuestCompletedPopup.showLayer()
	if popup:
		popup.setData(rewardPoints, extraRewards)
	var coupon = getCouponFromRewards(extraRewards)
	if coupon != null:
		LobbyModule.getInstance().sendUpdateInventory()
		_questData.decreaseRemainAvailableOfferCoupon()
		# OfferManager.onReceiveOfferCoupon when the popup hides
		var om := OfferManager.getInstance()
		if popup and om.has_method(&"onReceiveOfferCoupon"):
			popup.setHideCallback(func(): om.call(&"onReceiveOfferCoupon", int(coupon.get("itemId", 0)), float(coupon.get("amount", 0))))
	var main = getGuildMainPopup()
	if main:
		main.showGuildQuestPopup()
	_networkHandler.sendMyGuildInfo2Request()
	var hasQuest_ := hasQuest()
	if _questIcon and is_instance_valid(_questIcon):
		if not hasQuest_ and _questIcon.isInRoom():
			_questIcon.remove()
		else:
			_questIcon.onClaimedQuest()


## OfferManager.getCouponFromRewards: the offer coupon among the rewards (DataGift dict) or null
func getCouponFromRewards(rewards: Array):
	for r in rewards:
		if ItemsManager.getInstance().getItemCategory(int(r.get("itemId", 0))) == ItemConstants.CATEGORY.OFFER_COUPON:
			return r
	return null


func onShopBuyResponse(response: Dictionary) -> void:
	var items: Dictionary = response.get("items") if response.get("items") != null else {}
	var item: ItemGiftData = ItemGiftData.createFromDataGifts([items])[0]
	var myPoint := float(response.get("myPoint", 0))
	var count := int(response.get("count", 0))
	var shopID := int(response.get("shopID", 0))
	_myPoint = myPoint
	for itemShop in _shopItems:
		if itemShop.getShopID() == shopID and itemShop.isLimited():
			var limited: Dictionary = itemShop.getLimited()
			itemShop.setLimited({"current": int(limited["current"]) + count, "max": limited["max"]})
	EventBus.dispatchCustomEvent(CustomEvent.GUILD_MY_POINT_CHANGED, myPoint)
	EventBus.dispatchCustomEvent(CustomEvent.GUILD_SHOP_BUY_SUCCESS, shopID)
	LobbyModule.getInstance().sendUpdateInventory()  # game.userData.addItemsToInventory
	_networkHandler.senGuildShopInfoRequest()
	var main = getGuildMainPopup()
	if main:
		main.onBuyItemSuccess(myPoint, item)


func onGuildShopResponse(response: Dictionary) -> void:
	_myPoint = float(response.get("myPoint", 0))
	_shopItems = response.get("shopItems", []).map(func(i): return GuildShopItemData.parseFromFlatObj(i))
	_weeklyResetShopTime = float(response.get("weeklyReset", 0))
	EventBus.dispatchCustomEvent(CustomEvent.GUILD_SHOP_INFO_UPDATED)


func getShopItems() -> Array: return _shopItems
func getMyPoint() -> float: return _myPoint
func getWeeklyResetShopTime() -> float: return _weeklyResetShopTime


## the medal shop's hot deal data of a limited shop item (MedalShopItemHotDeal-like dict) or null:
## {itemId, limitAmount, endTime (s), availableAmount, discountPercent, discountPrice}
func getItemLimitData(shopItem: GuildShopItemData):
	if shopItem == null or not shopItem.isLimited():
		return null
	var limited: Dictionary = shopItem.getLimited()
	return {"itemId": shopItem.getItemId(), "limitAmount": int(limited["max"]), "endTime": _weeklyResetShopTime * 0.001,
		"availableAmount": int(limited["max"]) - int(limited["current"]), "discountPercent": 0,
		"discountPrice": shopItem.getPointCost()}


func getContributeConfigData() -> GuildContributeConfigData: return _contributeConfigData
func setContributeConfigData(value: GuildContributeConfigData) -> void: _contributeConfigData = value


func getDoingQuest() -> GuildQuestItemData:
	return _questData.getDoingQuest() if _questData else null


func getQuestData() -> GuildQuestData:
	return _questData


func hasQuest() -> bool:
	if _myGuild == null or _questData == null:
		return false
	return _questData.getDoingQuest() != null or _questData.hasAvailableQuest()


func refreshRedDot() -> void:
	if _guildIcon and is_instance_valid(_guildIcon):
		_guildIcon.updateReddot(hasRedDot())


func onLocationInfoResponse(response: Dictionary) -> void:
	var provinces: Array = response.get("provinces", [])
	for p in provinces:
		_locationInfos[str(p.get("code", ""))] = p
	_locationList = provinces
	_defaultProvinceCode = str(response.get("defaultProvinceCode", ""))


## {code, name, fullName, codeName} or null
func getLocationInfoByCode(locationCode: String):
	return _locationInfos.get(locationCode)


func getLocationList() -> Array:
	return _locationList


func getDefaultLocationCode() -> String:
	return _defaultProvinceCode


func getQuestIcon(): return _questIcon
func setQuestIcon(value) -> void: _questIcon = value
func getContributePopup(): return _contributePopup
func setContributePopup(value) -> void: _contributePopup = value


## debounced level-up check
func scheduleCheckGuildLevelUp(delaySeconds: float = 0) -> void:
	_levelUpCheckId += 1
	var id := _levelUpCheckId
	(Engine.get_main_loop() as SceneTree).create_timer(delaySeconds).timeout.connect(func():
		if id == _levelUpCheckId:
			checkGuildLevelUp())


## only in the guild lobby: the level-up popup when the level changed since the last notify
func checkGuildLevelUp() -> void:
	var main = getGuildMainPopup()
	if main == null or _myGuild == null:
		return
	var currentLevel := _myGuild.getLevel()
	var lastLevel := getLastGuildLevelNotify()
	if lastLevel > -1 and lastLevel != currentLevel:
		saveLastGuildLevelNotify(currentLevel)
		main.showGuildLevelUp(currentLevel)


func checkAndSaveLastGuildLevel() -> void:
	if getLastGuildLevelNotify() == -1:
		saveLastGuildLevelNotify()


## value -99 = my guild's level
func saveLastGuildLevelNotify(value: int = -99) -> void:
	if value == -99:
		if _myGuild == null:
			return
		value = _myGuild.getLevel()
	UserData.setNumberFromKey(C.CACHE_KEY.LAST_GUILD_LEVEL_NOTIFY + "_%d" % _myId(), value)
	_lastGuildLevelNotify = value


func getLastGuildLevelNotify() -> int:
	if _lastGuildLevelNotify == -2:
		_lastGuildLevelNotify = int(UserData.getNumberFromKey(C.CACHE_KEY.LAST_GUILD_LEVEL_NOTIFY + "_%d" % _myId(), -1))
	return _lastGuildLevelNotify


func guideToContributePopup() -> void:
	GuildContributePopup.showPopup()


func guideToQuest() -> void:
	var main = getGuildMainPopup()
	if main == null:
		return
	main.hideShop()
	main.gotoButtonType(GuildLobby.BUTTON_TYPE.CONTRIBUTE)


func isGuideToContribute() -> bool: return _isGuideToContribute
func resetGuideToContribute() -> void: _isGuideToContribute = false


func getUnlockedItemsAtLevel(level: int) -> Array:
	var itemIds := []
	for shopItem in _shopItems:
		if shopItem.getRequiredGuildLevel() == level:
			itemIds.append(shopItem.getItemId())
	return itemIds


func kickMembers(guildId: int, memberIds: Array) -> void:
	for memberId in memberIds:
		_networkHandler.sendGuildKickMemberRequest(guildId, memberId)


func onGuildDailyNewsResponse(response: Dictionary) -> void:
	if _myGuild == null:
		return
	_myGuild.setNotificationData(GuildNotificationData.parseFromProtoObj(response))


func setHasWarningWeeklyLastDay(value: bool) -> void:
	_hasWarningWeeklyLastDay = value


## warn once, the last day before the weekly reset, while the weekly exp goal is not reached
func isWarningWeeklyLastDay() -> bool:
	if _myGuild == null or _hasWarningWeeklyLastDay or _contributeConfigData == null:
		return false
	var weekly = _contributeConfigData.getGuildWeeklyContrib()
	if weekly == null or weekly.hasReachMaxExp():
		return false
	return Time.get_unix_time_from_system() * 1000 + 86400 * 1000 > weekly.getResetTimeMs()


## remember the warning count (a bigger count later = a new warning)
func cacheLastWeeklyWarningCount() -> void:
	if _myGuild == null or _contributeConfigData == null:
		return
	var weekly = _contributeConfigData.getGuildWeeklyContrib()
	if weekly == null:
		return
	UserData.setNumberFromKey(getKeyCacheLastWeeklyWarningCount(), weekly.getWarningCnt())


func getKeyCacheLastWeeklyWarningCount() -> String:
	if _myGuild == null:
		return ""
	return C.CACHE_KEY.LAST_WEEKLY_WARNING_COUNT + "_%d_%d" % [_myId(), _myGuild.getGuildID()]


func isWarningWeeklyFailed() -> bool:
	if _myGuild == null or _contributeConfigData == null:
		return false
	var weekly = _contributeConfigData.getGuildWeeklyContrib()
	if weekly == null:
		return false
	return weekly.getWarningCnt() > int(UserData.getNumberFromKey(getKeyCacheLastWeeklyWarningCount(), 0))


func isWarningGuildDeleted() -> bool:
	return isWarningWeeklyFailed() and _myGuild.isDeleted()


## the guild cheat menu (dev builds)
func showCheatMenu(_parent: Node = null) -> Node:
	if GC.isLive():
		return null
	return PopupManager.showLayer(GuildCheatMenu.create(), "GuildCheatMenu")


func isDontShowContributeWidget() -> bool:
	return UserData.getNumberFromKey(C.CACHE_KEY.DONT_SHOW_CONTRIBUTE_WIDGET_THIS_WEEK, 0) >= DailyModule.getCurrentNumOfDays()


## hide the weekly contribute widget until this week's sunday
func updateDontShowContributeWidget() -> void:
	var now := Time.get_datetime_dict_from_system()
	var sunday := Time.get_unix_time_from_system() + ((7 - int(now["weekday"])) % 7) * 86400
	UserData.setNumberFromKey(C.CACHE_KEY.DONT_SHOW_CONTRIBUTE_WIDGET_THIS_WEEK, floori(sunday / 86400.0))


## the guild quest popup for my state: choose a quest / claim / failed / progress
func checkAndShowQuestPopup() -> void:
	var doingQuest := getDoingQuest()
	if doingQuest == null:
		var main = getGuildMainPopup()
		if main:
			main.showGuildQuestPopup()
		else:
			GuildQuestContributePopup.showLayer()
		return
	if doingQuest.isCompleted():
		requestClaimQuest()
	elif doingQuest.isExpired():
		GuildQuestFailedPopup.showLayer()
		_questData.cancelQuest()
	else:
		var popup := GuildQuestProgressPopup.create()
		popup.setData(doingQuest)
		var parent := PopupManager.getParentForPopup()
		if parent:
			parent.add_child(popup)
			popup.show_popup()


func hasOfferCouponReward() -> bool:
	return _questData != null and _questData.getRemainAvailableOfferCoupon() > 0


func _runningScene() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.current_scene if tree else null
