## GuildNetworkHandler — ported from src/game/guild/network/GuildNetworkHandler.js
## Registered on the game connection only for GUILD_REQUEST_SERVICE_INFO (the guild service address) and the
## enter / leave feature packets; everything else goes through the guild connection (GuildNetworkClient):
## onServiceResponse = flatbuffer commands (GuildConstants.CMD), onServiceResponse2 = protobuf (ProtoCmd.GUILD_* ...).
## UI updates call the popups the manager keeps (untyped: they are created by the guild views).
class_name GuildNetworkHandler
extends RootNetworkHandler

const C := preload("res://scripts/guild/guild_constants.gd")
const CMD := GuildConstants.CMD

static var _instance: GuildNetworkHandler = null

var _callbackFuncs: Dictionary = {}
var _connector: GuildNetworkClient = null
var _manager: GuildManager = null
var _lastKickNotify := 0


static func getInstance() -> GuildNetworkHandler:
	if _instance == null:
		_instance = GuildNetworkHandler.new()
	return _instance


func _init() -> void:
	_connector = GuildNetworkClient.getInstance()


func setManager(manager: GuildManager) -> void:
	_manager = manager


func clearOnLogin() -> void:
	_callbackFuncs = {}


func _m() -> GuildManager:
	return _manager if _manager else GuildManager.getInstance()


# ──────────────────────── send (guild connection) ────────────────────────

## RootNetworkHandler.sendProtobuf on the guild connection
func sendProtobuf(id: int, buffer: PackedByteArray = PackedByteArray()) -> void:
	if buffer.is_empty():
		_connector.sendPacketId(id)
	else:
		_connector.sendPacket(RootNetworkHandler._RawRequest.new(id, buffer, true))


## FlatBufferRequest on the guild connection
func _sendFlat(id: int, type: String, msg: Dictionary = {}) -> void:
	_connector.sendPacket(RootNetworkHandler._RawRequest.new(id, FlatBuf.encode("guild." + type, msg), false))


func _flat(type: String, data: PackedByteArray) -> Dictionary:
	return FlatBuf.decode("guild." + type, InPacket.new(data).getFlatBuffer())


func _proto(type: String, data: PackedByteArray) -> Dictionary:
	return Proto.decode(type, InPacket.new(data).getFlatBuffer())


# ──────────────────────── receive ────────────────────────

## game connection
func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.GUILD_REQUEST_SERVICE_INFO:
			onServiceInfoResponse(_flat("GuildServiceInfoResponse", data))
			return true
	return false


## guild connection, protobuf commands
func onServiceResponse2(id: int, data: PackedByteArray) -> bool:
	match id:
		ProtoCmd.MEMBER_INFO:
			onGetUserFreemodeInfoResponse(_proto("guild.ResponseGuildMemberInfo", data))
		ProtoCmd.MEMBERS:
			onGuildMembersInfoResponse(_proto("guild.ResponseGetGuildMembers", data))
		ProtoCmd.GUILD_MINE_INFO:
			onMyGuildInfoResponse(_proto("guild.ResponseGuildCommonInfo", data))
		ProtoCmd.GUILD_MINE_INFO2:
			onMyGuildInfo2Response(_proto("guild.ResponseGuildCommonInfo", data))
		ProtoCmd.GUILD_LIST:
			onGetListGuildResponse(_proto("guild.ResponseGetListGuild", data))
		ProtoCmd.GUILD_LOCATION_INFO:
			_m().onLocationInfoResponse(_proto("location.ResponseLocationInfo", data))
		ProtoCmd.GUILD_EDIT:
			onGuildEditInfoResponse(_proto("guild.ResponseGuildCreateOrEdit", data))
		ProtoCmd.GUILD_CREATE:
			onGuildCreationResponse(_proto("guild.ResponseGuildCreateOrEdit", data))
		ProtoCmd.GUILD_INVITATION_GET:
			onGetGuildInvitationsResponse(_proto("guild.ResponseGuildInvitationGet", data))
		ProtoCmd.GUILD_DAILY_NEWS:
			onGuildDailyNewsResponse(_proto("guild.ResponseGuildNotification", data))
		ProtoCmd.RANKING_GUILDS:
			onGuildLeagueRankingResponse(_proto("guild.ResponseGetGuildLeagueRanking", data))
		ProtoCmd.GUILD_QUEST_LIST:
			_m().onQuestListResponse(_proto("guild.ResponseGuildQuestList", data))
		ProtoCmd.GUILD_QUEST_UPDATE:
			_m().onQuestUpdateResponse(_proto("guild.ResponseGuildQuestUpdate", data))
		ProtoCmd.GUILD_QUEST_CLAIM:
			_m().onQuestClaimResponse(_proto("guild.ResponseGuildQuestClaim", data))
		ProtoCmd.GUILD_SHOP_BUY:
			_m().onShopBuyResponse(_proto("guild.ResponseGuildShopBuy", data))
		ProtoCmd.GUILD_SHOP_INFO:
			_m().onGuildShopResponse(_proto("guild.ResponseGuildShopInfo", data))
		ProtoCmd.GUILD_CONTRIBUTE_CONFIG:
			_m().onGuildContributeConfigInfo(_proto("guild.ResponseGuildContributeInfo", data))
		ProtoCmd.GUILD_CONTRIBUTE:
			_m().onGuildContribute(_proto("guild.ResponseGuildContribute", data))
		_:
			return false
	return true


## guild connection, flatbuffer commands
func onServiceResponse(id: int, data: PackedByteArray) -> bool:
	match id:
		CMD.ERROR:
			onErrorResponse(_flat("GuildError", data))
		CMD.CHEAT:
			onGuildCheatResponse(_flat("GuildCheatResponse", data))
		CMD.SERVICE_LOGIN:
			onGuildLoginServiceResponse()
		CMD.MEMBER_INFO:
			# JS passes the flatbuffer packet to the protobuf handler here (reads .members): kept as a no-op parse
			onGetUserFreemodeInfoResponse({})
		CMD.JOIN:
			onGuildJoinResponse(_flat("GuildJoinRequest", data))
		CMD.LEAVE:
			onGuildLeaveResponse(_flat("GuildLeaveResponse", data))
		CMD.KICK:
			onGuildKickMemberResponse(_flat("GuildKickResponse", data))
		CMD.PROMOTE:
			onGuildPromoteResponse(_flat("GuildPromoteResponse", data))
		CMD.DEMOTE:
			onGuildDemoteResponse(_flat("GuildPromoteResponse", data))
		CMD.GET_APPLICATION_FORMS:
			onGetGuildApplicationForms(_flat("GetGuildApplicationFormsResponse", data))
		CMD.BROWSE_APPLICATION_FORM:
			onBrowseGuildApplicationForm(_flat("BrowseGuildApplicationFormResponse", data))
		CMD.REQUEST_DAILY_GIFT:
			onGuildRequestDailyGiftResponse(_flat("GuildSendDailyResponse", data))
		CMD.HELP_DAILY_GIFT:
			onGuildHelpDailyGiftResponse(_flat("GuildHelpDailyResponse", data))
		CMD.CLAIM_DAILY_GIFT:
			onGuildClaimDailyRequestGift(_flat("GuildClaimDailyResponse", data))
		CMD.SEARCH_USER:
			onGuildSearchUserResponse(_flat("GuildSearchUserResponse", data))
		CMD.INVITE_USER:
			onGuildInviteUserResponse(_flat("GuildInviteUserResponse", data))
		CMD.GET_INVITATION_GUILD:
			pass  # JS: the flatbuffer GET_INVITATION_GUILD answer is not used (the protobuf GUILD_INVITATION_GET is)
		CMD.BROWSE_INVITATION_GUILD:
			onBrowseGuildInvitationsResponse(_flat("GuildBrowseInvitationResponse", data))
		CMD.CHAT:
			onGuildChatResponse(_flat("GuildChatResponse", data))
		CMD.CHATS:
			onGetChatsResponse(_flat("GuildGetChatsResponse", data))
		CMD.NOTIFIES:
			onGetNotifiesResponse(_flat("GuildGetNotifiesResponse", data))
		CMD.REQUESTS:
			onGetRequestsResponse(_flat("GuildGetDailyRequestsResponse", data))
		CMD.UPDATE_CHAT:
			onUpdateChatResponse(_flat("GuildUpdateChatsResponse", data))
		CMD.LEAGUE_RESULT_MESSAGES:
			onGetLeagueResultMessagesResponse(_flat("GuildGetLeagueResultMessagesResponse", data))
		CMD.MY_LEAGUE:
			onMyLeagueInfoResponse(_flat("MyGuildLeagueResponse", data))
		CMD.CLAIM_LEAGUE_REWARD:
			onClaimLeagueRewardResponse(_flat("ClaimGuildLeagueRewardResponse", data))
		CMD.EARN_SCORE_LEAGUE:
			onEarnScoreLeagueResponse(_flat("EarnScoreGuildLeagueResponse", data))
		CMD.UPDATE_LEAGUE_INFO:
			onUpdateLeagueResponse(_flat("UpdateGuildLeagueScoreResponse", data))
		CMD.CLAIM_LEAGUE_RANK_USER_REWARD:
			onClaimLeagueRankUserReward(_flat("ClaimRankUserRewardResponse", data))
		ProtoCmd.PingPong:
			sendProtobuf(ProtoCmd.PingPong)
		_:
			return false
	return true


# ──────────────────────── requests ────────────────────────

func sendMyGuildInfoRequest() -> void:
	sendProtobuf(ProtoCmd.GUILD_MINE_INFO)


## only my guild info and members, nothing else is asked
func sendMyGuildInfo2Request() -> void:
	sendProtobuf(ProtoCmd.GUILD_MINE_INFO2)


func senGuildShopInfoRequest() -> void:
	sendProtobuf(ProtoCmd.GUILD_SHOP_INFO)


func sendGuildLocationRequest() -> void:
	sendProtobuf(ProtoCmd.GUILD_LOCATION_INFO)


func sendGetListGuildInfoRequest(page: int, searchString: String, locationCode: String) -> void:
	if locationCode == C.LOCATION_CODE_ALL:
		locationCode = ""
	sendProtobuf(ProtoCmd.GUILD_LIST, Proto.encode("guild.RequestGetListGuild",
		{"page": page, "searchStr": searchString, "locationCode": locationCode}))


func sendGuildMembersInfoRequest(guildId: int) -> void:
	sendProtobuf(ProtoCmd.MEMBERS, Proto.encode("guild.RequestGetGuildMembers", {"guildId": guildId}))


func _createOrEdit(cmd: int, type: int, avatar: int, requireLevel: int, name_: String, description: String, locationCode: String) -> void:
	sendProtobuf(cmd, Proto.encode("guild.RequestGuildCreateOrEdit", {"guildType": type, "guildAvatar": avatar,
		"guildRequireLevel": requireLevel, "guildName": name_, "guildDescription": description, "locationCode": locationCode}))


func sendCreationGuildRequest(data: GuildCreationInfo) -> void:
	_createOrEdit(ProtoCmd.GUILD_CREATE, data.getGuildType(), data.getGuildAvatar(), data.getRequireLevel(),
		data.getGuildName(), data.getGuildDescription(), data.getLocationCode())


func sendGuildEditInfoRequest(data: GuildCreationInfo) -> void:
	_createOrEdit(ProtoCmd.GUILD_EDIT, data.getGuildType(), data.getGuildAvatar(), data.getRequireLevel(),
		data.getGuildName(), data.getGuildDescription(), data.getLocationCode())


func sendGuildUpdateLocationRequest(guildData: GuildData, locationCode: String) -> void:
	_createOrEdit(ProtoCmd.GUILD_EDIT, guildData.getGuildType(), guildData.getGuildAvatar(), guildData.getRequireLevel(),
		guildData.getGuildName(), guildData.getGuildDescription(), locationCode)


## join / cancel join (not unlocked or level too low: a toast; can't join yet: the wait popup)
func sendGuildJoinRequest(guildId: int, action: int) -> void:
	var module := _m()
	var guild := module.getGuildInfo(guildId)
	var requireLevel := guild.getRequireLevel() if guild else 1
	if not module.isUnlockFeature() or int(LobbyModule.getInstance().getMyUserInfo().get("level", 0)) < requireLevel:
		GuildManager.notifyBot(Localization.text("txt_ineligible_user"))
		return
	if not module.checkCanJoinGuild():
		return
	_sendFlat(CMD.JOIN, "GuildJoinRequest", {"guildID": guildId, "action": action})


func sendGuildLeaveRequest() -> void:
	_sendFlat(CMD.LEAVE, "GuildLeaveRequest")


## top 3 of the league / membership-protected members can't be kicked
func sendGuildKickMemberRequest(guildId: int, userId: int) -> void:
	var module := _m()
	var myGuild := module.getMyGuildInfo()
	if myGuild and myGuild.checkTop3User(userId):
		module.showPopupCannotKick()
		return
	var member := myGuild.getMemberByUserID(userId) if myGuild else null
	if member and not member.canKicked():
		module.showPopupCannotKickMemberWithMembership(member)
		return
	_sendFlat(CMD.KICK, "GuildKickRequest", {"guildID": guildId, "userID": userId})


func sendGetGuildApplicationForms(guildId: int) -> void:
	_sendFlat(CMD.GET_APPLICATION_FORMS, "GetGuildApplicationFormsRequest", {"guildID": guildId})


func sendBrowseGuildApplicationForm(formId: int, guildId: int, action: int) -> void:
	_sendFlat(CMD.BROWSE_APPLICATION_FORM, "BrowseGuildApplicationFormRequest", {"formID": formId, "guildID": guildId, "action": action})


func sendRequestDailyGiftRequest() -> void:
	_sendFlat(CMD.REQUEST_DAILY_GIFT, "GuildSendDailyRequest")


## messageId "" = help all
func sendHelpDailyGiftRequest(messageId: String) -> void:
	_sendFlat(CMD.HELP_DAILY_GIFT, "GuildHelpDailyRequest", {"requestId": messageId})


func sendClaimDailyRequestGift() -> void:
	_sendFlat(CMD.CLAIM_DAILY_GIFT, "GuildClaimDailyRequest")


func sendGuildChatRequest(type: int, content: String) -> void:
	_sendFlat(CMD.CHAT, "GuildChatRequest", {"action": type, "content": content})  # field "action" (JS passes type positionally)


func sendGuildPromoteRequest(userId: int, guildId: int) -> void:
	_sendFlat(CMD.PROMOTE, "GuildPromoteRequest", {"userID": userId, "guildID": guildId})


func sendGuildDemoteRequest(userId: int, guildId: int) -> void:
	_sendFlat(CMD.DEMOTE, "GuildDemoteRequest", {"userID": userId, "guildID": guildId})


func sendGuildSearchUserRequest(keyword: String) -> void:
	_sendFlat(CMD.SEARCH_USER, "GuildSearchUserRequest", {"keyword": keyword})


func sendGuildInviteUserRequest(userId: int) -> void:
	_sendFlat(CMD.INVITE_USER, "GuildInviteUserRequest", {"userID": userId})


func sendGetInviteGuildsRequest() -> void:
	sendProtobuf(ProtoCmd.GUILD_INVITATION_GET)


func sendBrowseGuildInviteRequest(guildId: int, action: int) -> void:
	_sendFlat(CMD.BROWSE_INVITATION_GUILD, "GuildBrowseInvitationRequest", {"action": action, "guildID": guildId})


func sendGetNotifiesRequest(guildId: int, time: float) -> void:
	_sendFlat(CMD.NOTIFIES, "GuildGetNotifiesRequest", {"time": int(time), "guildID": guildId})


func sendGetLeagueNotifiesRequest(guildId: int, time: float) -> void:
	_sendFlat(CMD.LEAGUE_RESULT_MESSAGES, "GuildGetLeagueResultMessagesRequest", {"time": int(time), "guildID": guildId})


func sendGetChatsRequest(guildId: int, time: float) -> void:
	_sendFlat(CMD.CHATS, "GuildGetChatsRequest", {"time": int(time), "guildID": guildId})


func sendGetRequestsRequest(guildId: int, time: float) -> void:
	_sendFlat(CMD.REQUESTS, "GuildGetDailyRequestsRequest", {"time": int(time), "guildID": guildId})


## the game server is told I opened / closed the guild screens
func sendGuildEnterFeatureRequest() -> void:
	Net.sendPacketId(PacketId.GUILD_ENTER_FEATURE)


func sendGuildLeaveFeatureRequest() -> void:
	Net.sendPacketId(PacketId.GUILD_LEAVE_FEATURE)


func sendGuildUpdateChatRequest(guildId: int, time: float) -> void:
	_sendFlat(CMD.UPDATE_CHAT, "GuildUpdateChatsRequest", {"time": int(time), "guildID": guildId})


## game connection: where is the guild service
func sendGuildRequestServiceInfo() -> void:
	Net.sendPacket(RootNetworkHandler._RawRequest.new(PacketId.GUILD_REQUEST_SERVICE_INFO,
		FlatBuf.encode("guild.GuildServiceInfoRequest", {}), false))


func sendGuildLoginServiceRequest(timeoutCallback: Callable) -> void:
	_sendFlat(CMD.SERVICE_LOGIN, "GuildLoginServiceRequest", {
		"xorDecodeSS": 0,  # gc.IS_WEB_PC ? 382 : 0
		"session_key": LoginNetworkManager.getInstance().sessionKey,
		"userID": GuildUtils.myUserId(),
		"clientVersion": GC.CLIENT_VERSION})
	addTimeout(C.getCmdIdCommon(CMD.SERVICE_LOGIN), timeoutCallback)


func sendGetUserFreemodeInfoRequest(userIds: Array) -> void:
	sendProtobuf(ProtoCmd.MEMBER_INFO, Proto.encode("guild.RequestGuildMemberInfo", {"userIds": userIds}))


func sendGuildCheatCmd(cmd: String) -> void:
	_sendFlat(CMD.CHEAT, "GuildCheatRequest", {"cmd": cmd})


func sendGetMyGuildLeagueInfo(callback := Callable()) -> void:
	_sendFlat(CMD.MY_LEAGUE, "MyGuildLeagueRequest")
	_callbackFuncs[CMD.MY_LEAGUE] = callback


func sendGetLeagueRanking() -> void:
	var league := _m().getMyGuildLeagueInfo()
	if league and league.isTimeOut():
		return
	sendProtobuf(ProtoCmd.RANKING_GUILDS)


func sendClaimLeagueReward(milestoneId: int) -> void:
	var league := _m().getMyGuildLeagueInfo()
	if league and league.isTimeOut():
		GuildManager.notifyBot(Localization.text("TXT_RANKING_WAITING"))
		return
	_sendFlat(CMD.CLAIM_LEAGUE_REWARD, "ClaimGuildLeagueRewardRequest", {"id": milestoneId})


func sendUpdateLeagueScore() -> void:
	var league := _m().getMyGuildLeagueInfo()
	if league and league.isTimeOut():
		return
	_sendFlat(CMD.UPDATE_LEAGUE_INFO, "UpdateGuildLeagueScoreRequest")


func sendClaimRankUserReward() -> void:
	_sendFlat(CMD.CLAIM_LEAGUE_RANK_USER_REWARD, "ClaimRankUserRewardRequest")


# ──────────────────────── responses ────────────────────────

func onMyGuildInfoResponse(response: Dictionary) -> void:
	_m().setIsAvailable(true)
	GuildManager.TIME_TO_UPDATE_CHAT = int(response.get("timeToUpdateChat", 5))
	GuildManager.TIME_TO_UPDATE_CHAT_ORIGINAL = GuildManager.TIME_TO_UPDATE_CHAT
	var commonInfo := GuildCommonInfo.createFromProtobuf(response)
	var myGuild = response.get("myGuild")
	if myGuild != null:
		sendGuildMembersInfoRequest(int(myGuild.get("guildID", 0)))
		_m().requestQuestList()
		_m().requestGuildNews()
		_m().requestContributeConfigInfo()
	else:
		sendGetInviteGuildsRequest()
	sendGetMyGuildLeagueInfo()
	var myGuildInfo := GuildData.createFromProtobufObj(myGuild) if myGuild != null else null
	_m().setMyGuildInfo(myGuildInfo)
	if myGuildInfo and not myGuildInfo.isDeleted():
		_m().checkAndSaveLastGuildLevel()
	else:
		_m().saveLastGuildLevelNotify(-2)
	_m().setGuildCommonInfo(commonInfo)
	_m().checkBeKicked()
	var mainLayer = _m().getGuildMainPopup()
	if _valid(mainLayer):
		mainLayer.setInfo(myGuildInfo)
	EventBus.dispatchCustomEvent(CustomEvent.GUILD_MINE_INFO_UPDATE)


## only my guild info and members, nothing else is asked
func onMyGuildInfo2Response(response: Dictionary) -> void:
	GuildManager.TIME_TO_UPDATE_CHAT = int(response.get("timeToUpdateChat", 5))
	GuildManager.TIME_TO_UPDATE_CHAT_ORIGINAL = GuildManager.TIME_TO_UPDATE_CHAT
	var commonInfo := GuildCommonInfo.createFromProtobuf(response)
	var myGuild = response.get("myGuild")
	if myGuild != null:
		sendGuildMembersInfoRequest(int(myGuild.get("guildID", 0)))
	var myGuildInfo := GuildData.createFromProtobufObj(myGuild) if myGuild != null else null
	_m().setMyGuildInfo(myGuildInfo)
	if myGuildInfo and not myGuildInfo.isDeleted():
		_m().checkAndSaveLastGuildLevel()
	else:
		_m().saveLastGuildLevelNotify(-2)
	_m().setGuildCommonInfo(commonInfo)
	var mainLayer = _m().getGuildMainPopup()
	if _valid(mainLayer):
		mainLayer.setInfo(myGuildInfo, false)
	EventBus.dispatchCustomEvent(CustomEvent.GUILD_MINE_INFO_UPDATE)


func onGuildMembersInfoResponse(response: Dictionary) -> void:
	var module := _m()
	var guildId := int(response.get("guildId", 0))
	var guild := module.getGuildInfo(guildId)
	var myGuild := module.getMyGuildInfo()
	var members: Array = response.get("members", []).map(func(m): return GuildMemberData.createFromProtoObj(m))
	if guild:
		guild.setGuildMembers(members)
	if myGuild and myGuild.getGuildID() == guildId:
		myGuild.setGuildMembers(members)
		var me := myGuild.getMe()
		if me and me.canRemoveMember():
			sendGetGuildApplicationForms(guildId)
	var detailPopup = module.getGuildDetailPopup()
	if _valid(detailPopup) and detailPopup.getGuildID() == guildId:
		detailPopup.setMembers(members)
	var mainPopup = module.getGuildMainPopup()
	if _valid(mainPopup) and myGuild and mainPopup.getGuildID() == guildId and myGuild.getGuildID() == guildId:
		mainPopup.setMemberInfo(myGuild.getGuildID(), myGuild.getGuildMembers())
		mainPopup.checkSuggestKick()
		mainPopup.refreshReddot()


func onGuildCreationResponse(response: Dictionary) -> void:
	var guildInfo := GuildData.createFromProtobufObj(response.get("guildInfo"))
	guildInfo.setGuildMembers(GuildUtils.createMembersOnInitializingGuild(guildInfo.getGuildID()))
	var module := _m()
	module.requestQuestList()
	module.requestGuildNews()
	module.requestContributeConfigInfo()
	var searchPopup = module.getGuildSearchPopup()
	var creationPopup = module.getGuildCreationPopup()
	if _valid(searchPopup):
		searchPopup.hide_popup()
	if _valid(creationPopup):
		creationPopup.hide_popup()
	module.setMyGuildInfo(guildInfo)
	module.showPopupCreateGuildSuccessfully(guildInfo)
	LobbyModule.getInstance().sendUpdateProfileUserInfo()


func onGetListGuildResponse(response: Dictionary) -> void:
	var guilds: Array = response.get("guilds", []).map(func(g): return GuildData.createFromProtobufObj(g)) \
		.filter(func(g): return not g.isDeleted())
	var module := _m()
	module.setListGuild(guilds)
	var popup = module.getGuildSearchPopup()
	if _valid(popup):
		popup.loadMilestones(guilds, bool(response.get("hasMore", false)), int(response.get("page", 0)))


func onGuildJoinResponse(info: Dictionary) -> void:
	var guildID := int(info.get("guildID", 0))
	var module := _m()
	var guild := module.getGuildInfo(guildID)
	var searchPopup = module.getGuildSearchPopup()
	var detailPopup = module.getGuildDetailPopup()
	var milestone = searchPopup.getGuildMilestone(guildID) if _valid(searchPopup) else null
	match int(info.get("action", 0)):
		C.JOIN_ACTION.JOIN:
			if guild:
				guild.setStatus(C.STATUS.SENT_JOIN)
			if _valid(milestone):
				milestone.onJoinRequest()
			if _valid(detailPopup) and detailPopup.getGuildID() == guildID and detailPopup.has_method(&"onJoinRequest"):
				detailPopup.onJoinRequest()
			GuildManager.REQUESTED_JOIN_GUILD.append(guildID)
			GuildManager.notifyBot(Localization.text("txt_send_join_successfully"))
		C.JOIN_ACTION.CANCEL_JOIN:
			if guild:
				guild.setStatus(C.STATUS.CAN_JOIN)
			if _valid(milestone):
				milestone.onCancelJoinRequest()
			if _valid(detailPopup) and detailPopup.getGuildID() == guildID and detailPopup.has_method(&"onCancelJoinRequest"):
				detailPopup.onCancelJoinRequest()
			GuildManager.notifyBot(Localization.text("txt_cancel_send_join_successfully"))
		C.JOIN_ACTION.JOIN_SUCCESS:
			sendMyGuildInfoRequest()
			if _valid(searchPopup):
				searchPopup.hide_popup()
			if _valid(detailPopup):
				detailPopup.hide_popup()
			module.onJoinSuccess()


func onGuildKickMemberResponse(info: Dictionary) -> void:
	var guildId := int(info.get("guildID", 0))
	var userId := int(info.get("userID", 0))
	var result := int(info.get("result", 0))
	var module := _m()
	var commonInfo := module.getGuildCommonInfo()
	var mainPopup = module.getGuildMainPopup()
	var detailPopup = module.getGuildDetailPopup()
	match result:
		C.KICK_RESULT.KICK_SUCCESS:
			var guild := module.getMyGuildInfo()
			if guild and guild.getGuildID() == guildId:
				guild.onKickMember(userId)
			if _valid(detailPopup) and detailPopup.getGuildID() == guildId:
				detailPopup.removeMember(userId)
				detailPopup.hideUserDetail()
				detailPopup.setCommonInfo(guild)
			if _valid(mainPopup) and guild:
				mainPopup.setMemberInfo(guildId, guild.getGuildMembers())
			notifyKickSuccess()
		C.KICK_RESULT.ON_KICKED:
			module.onMyLeavingGuild()
			module.showPopupKicked()
			if _valid(mainPopup):
				mainPopup.hide_popup()
			if _valid(detailPopup):
				detailPopup.hide_popup()
			if commonInfo:
				commonInfo.setNextTimeToJoinGuild(float(info.get("nextTimeToJoinGuild", 0)))
		C.KICK_RESULT.NOT_AUTHORIZED:
			if _valid(detailPopup) and detailPopup.getGuildID() == guildId:
				detailPopup.hideUserDetail()
			sendGuildMembersInfoRequest(guildId)
			notifyKickSuccess()
		C.KICK_RESULT.CANNOT_KICK_TOP3:
			module.showPopupCannotKick()
		C.KICK_RESULT.CANNOT_KICK_GUILD_VICE:
			module.showPopupCannotKickGuildVice()
		_:
			PopupManager.showPopupSomethingWentWrong(result)


## ck.debounce(200 ms): one toast for a burst of kicks
func notifyKickSuccess() -> void:
	_lastKickNotify += 1
	var n := _lastKickNotify
	(Engine.get_main_loop() as SceneTree).create_timer(0.2).timeout.connect(func():
		if n == _lastKickNotify:
			GuildManager.notifyBot(Localization.text("txt_guild_kick_successfully")))


func onGuildLeaveResponse(info: Dictionary) -> void:
	var module := _m()
	var commonInfo := module.getGuildCommonInfo()
	var mainPopup = module.getGuildMainPopup()
	module.onMyLeavingGuild()
	if _valid(mainPopup):
		mainPopup.hide_popup()
	module.showPopupLeaveGuildSuccessfully()
	if commonInfo:
		commonInfo.setNextTimeToJoinGuild(float(info.get("nextTimeToJoinGuild", 0)))
	UserData.setNumberFromKey("my_guild_id_%d" % GuildUtils.myUserId(), -1)


func onGuildEditInfoResponse(response: Dictionary) -> void:
	var guildData: Dictionary = response.get("guildInfo") if response.get("guildInfo") != null else {}
	var module := _m()
	var myGuild := module.getMyGuildInfo()
	if myGuild:
		myGuild.setGuildName(str(guildData.get("guildName", "")))
		myGuild.setGuildAvatar(int(guildData.get("guildAvatar", 0)))
		myGuild.setGuildDescription(str(guildData.get("guildDescription", "")))
		myGuild.setRequireLevel(int(guildData.get("requireLevel", 0)))
		myGuild.setGuildType(int(guildData.get("guildType", 0)))
		myGuild.setNextTimeToEditInfo(float(guildData.get("nextTimeToEditInfo", 0)))
		myGuild.setLocationCode(str(guildData.get("locationCode", "")))
	var detailPopup = module.getGuildDetailPopup()
	var mainPopup = module.getGuildMainPopup()
	var editPopup = module.getGuildCreationPopup()
	if _valid(detailPopup):
		detailPopup.setCommonInfo(myGuild)
	if _valid(mainPopup):
		mainPopup.setCommonInfo(myGuild)
	LobbyModule.getInstance().sendUpdateProfileUserInfo()
	GuildManager.notifyBot(Localization.text("TXT_ATW_RESET_OK"))
	if _valid(editPopup):
		editPopup.hide_popup()


func onGetGuildApplicationForms(info: Dictionary) -> void:
	var guildId := int(info.get("guildID", 0))
	var forms: Array = info.get("forms", []).map(func(f): return GuildUserApplicationForm.createFromFlatBuffer(f))
	var module := _m()
	var myGuild := module.getMyGuildInfo()
	var mainPopup = module.getGuildMainPopup()
	module.refreshRedDot()
	if myGuild:
		myGuild.setGuildApplicationForms(forms)
	if _valid(mainPopup) and mainPopup.getGuildID() == guildId:
		mainPopup.setGuildMail(guildId, forms)
	EventBus.dispatchCustomEvent(CustomEvent.ON_GUILD_GET_FORMS, info)


func onBrowseGuildApplicationForm(info: Dictionary) -> void:
	var action := int(info.get("action", 0))
	var formId := int(info.get("formID", 0))
	var guildId := int(info.get("guildID", 0))
	var module := _m()
	var myGuild := module.getMyGuildInfo()
	var mainPopup = module.getGuildMainPopup()
	match action:
		C.APPLICATION_PROCESS.ACCEPT:
			if myGuild:
				myGuild.addMember(GuildMemberData.createFromFlatBuffer(info.get("member")))
				myGuild.removeApplicationForm(formId)
				if _valid(mainPopup):
					mainPopup.setMemberInfo(myGuild.getGuildID(), myGuild.getGuildMembers())
			EventBus.dispatchCustomEvent(CustomEvent.ON_GUILD_BROWSE_FORM, info)
		C.APPLICATION_PROCESS.DECLINE:
			if myGuild:
				myGuild.removeApplicationForm(formId)
			EventBus.dispatchCustomEvent(CustomEvent.ON_GUILD_BROWSE_FORM, info)
		C.APPLICATION_PROCESS.GUILD_FULL:
			module.showPopupInformGuildFull()
		C.APPLICATION_PROCESS.USER_JOINED_OTHER_GUILD:
			if myGuild:
				myGuild.removeApplicationForm(formId)
			module.showPopupInformUserHadGuild()
			EventBus.dispatchCustomEvent(CustomEvent.ON_GUILD_BROWSE_FORM, info)
		_:
			PopupManager.showPopupSomethingWentWrong(action)
	if myGuild and _valid(mainPopup) and myGuild.getGuildID() == guildId and mainPopup.getGuildID() == guildId:
		mainPopup.setGuildMail(guildId, myGuild.getGuildApplicationForms())


func onGuildRequestDailyGiftResponse(info: Dictionary) -> void:
	var request := GuildRequestGift.createFromFlatBuffer(info)
	var module := _m()
	var myGuild := module.getMyGuildInfo()
	var newsPopup = module.getGuildNewsPopup()
	var mainPopup = module.getGuildMainPopup()
	var commonInfo := module.getGuildCommonInfo()
	if commonInfo and GuildUtils.isMe(request.getUserID()):
		commonInfo.setIsRequestedGift(true)
		GuildManager.notifyBot(Localization.text("txt_member_request_gift"))
	if myGuild:
		myGuild.addRequest(request)
	if _valid(newsPopup) and myGuild:
		newsPopup.updateRequests(myGuild.getRequests())
		newsPopup.addMessage(request)
		newsPopup.updateRequestGift()
		if _valid(mainPopup):
			mainPopup.refreshReddot()
	module.refreshRedDot()


func onGuildHelpDailyGiftResponse(info: Dictionary) -> void:
	var userId := int(info.get("userID", 0))
	var messageId := str(info.get("requestId", ""))
	var result := int(info.get("result", 0))
	var module := _m()
	var myGuild := module.getMyGuildInfo()
	var newsPopup = module.getGuildNewsPopup()
	var haveToRemoveUI := false
	var myRequestComplete := false
	var isMeHelping := GuildUtils.isMe(userId)
	match result:
		C.HELP_RESULT.SUCCESS:
			if myGuild:
				var message := myGuild.getRequest(messageId)
				var owner := myGuild.getMemberByUserID(message.getUserID()) if message else null
				if message:
					message.onUserHelpSuccessfully(GuildRequestGift.createHelper(userId, str(userId)))
					if message.isDone():
						myGuild.removeRequest(messageId)
						haveToRemoveUI = true
						myRequestComplete = owner != null and GuildUtils.isMe(owner.getUserID())
					myGuild.filterRequest()
				if _valid(newsPopup):
					newsPopup.onUserHelp(messageId, userId, haveToRemoveUI)
		C.HELP_RESULT.ALREADY_DONE:
			if myGuild:
				myGuild.removeRequest(messageId)
			if _valid(newsPopup):
				newsPopup.removeMessage(messageId)
			if isMeHelping:
				GuildManager.notifyBot(Localization.text("txt_help_successfully"))
		C.HELP_RESULT.HELPED:
			if isMeHelping:
				GuildManager.notifyBot(Localization.text("txt_help_successfully"))
		_:
			PopupManager.showPopupSomethingWentWrong(result)
	if myRequestComplete:
		if _valid(newsPopup):
			sendClaimDailyRequestGift()
		else:
			module.refreshRedDot()
			var commonInfo := module.getGuildCommonInfo()
			if commonInfo:
				commonInfo.setHasDailyRewardGift(true)


func onGuildClaimDailyRequestGift(info: Dictionary) -> void:
	var gifts := []
	for it in info.get("rewards", []):
		if it:
			gifts.append(ItemGiftData.create(int(it.get("itemID", 0)), float(it.get("itemAmount", 0))))
	var module := _m()
	var commonInfo := module.getGuildCommonInfo()
	var newsPopup = module.getGuildNewsPopup()
	var mainPopup = module.getGuildMainPopup()
	module.refreshRedDot()
	if _valid(newsPopup):
		newsPopup.onClaimRewards(gifts)
	if commonInfo:
		commonInfo.setHasDailyRewardGift(false)
	if _valid(mainPopup):
		mainPopup.refreshReddot()


func onGuildChatResponse(info: Dictionary) -> void:
	if info.get("chat") == null:
		return
	var chat := GuildChatContent.createFromFlatBuffer(info["chat"])
	var module := _m()
	var myGuild := module.getMyGuildInfo()
	var newsPopup = module.getGuildNewsPopup()
	if myGuild:
		myGuild.addChat(chat)
	if _valid(newsPopup) and myGuild:
		newsPopup.updateChats(myGuild.getChats())
		newsPopup.addMessage(chat)


func onGuildPromoteResponse(info: Dictionary) -> void:
	_onPositionChanged(info)
	GuildManager.notifyBot(Localization.text("txt_promote_successfully"))


func onGuildDemoteResponse(info: Dictionary) -> void:
	_onPositionChanged(info)
	GuildManager.notifyBot(Localization.text("txt_demote_successfully"))


func _onPositionChanged(info: Dictionary) -> void:
	var userId := int(info.get("userID", 0))
	var guildId := int(info.get("guildID", 0))
	var myGuild := _m().getMyGuildInfo()
	var member := myGuild.getMemberByUserID(userId) if myGuild and myGuild.getGuildID() == guildId else null
	if member:
		member.setPosition(int(info.get("position", 1)))
	EventBus.dispatchCustomEvent(CustomEvent.ON_GUILD_CHANGE_POSITION, info)


## data: {users: Array of ica.protocol.guild.GuildMemberInfo dicts}
func onGuildSearchUserResponse(info: Dictionary) -> void:
	EventBus.dispatchCustomEvent(CustomEvent.ON_GUILD_SEARCH_USER, info)


func onGuildInviteUserResponse(info: Dictionary) -> void:
	var user := GuildMemberData.createFromFlatBuffer(info.get("user"))
	GuildManager.INVITED_USER.append(user.getUserID())
	EventBus.dispatchCustomEvent(CustomEvent.ON_GUILD_INVITE_USER, info)
	GuildManager.notifyBot(Localization.text("txt_invite_user_successfully"))


func onGetGuildInvitationsResponse(response: Dictionary) -> void:
	var module := _m()
	var commonInfo := module.getGuildCommonInfo()
	var guilds: Array = response.get("guilds", []).map(func(g): return GuildData.createFromProtobufObj(g))
	if commonInfo:
		commonInfo.setGuildsInvitation(guilds)
	module.refreshRedDot()
	EventBus.dispatchCustomEvent(CustomEvent.ON_GET_INVITATION_TO_JOIN_GUILD, response)


func onGuildDailyNewsResponse(response: Dictionary) -> void:
	_m().onGuildDailyNewsResponse(response)


func onBrowseGuildInvitationsResponse(info: Dictionary) -> void:
	var module := _m()
	var commonInfo := module.getGuildCommonInfo()
	var searchPopup = module.getGuildSearchPopup()
	match int(info.get("action", 0)):
		C.INVITATION_PROCESS.ACCEPT:
			sendMyGuildInfoRequest()
			module.onJoinSuccess()
			if commonInfo:
				commonInfo.setGuildsInvitation([])
			if _valid(searchPopup):
				searchPopup.hide_popup()
		C.INVITATION_PROCESS.DECLINE:
			if commonInfo:
				commonInfo.removeGuildInvitation(int(info.get("guildID", 0)))
	module.refreshRedDot()
	EventBus.dispatchCustomEvent(CustomEvent.ON_BROWSE_INVITATION_TO_JOIN_GUILD, info)


func onGetChatsResponse(info: Dictionary) -> void:
	var guildId := int(info.get("guildID", 0))
	var chats: Array = info.get("chats", []).map(func(c): return GuildChatContent.createFromFlatBuffer(c))
	var module := _m()
	var myGuild := module.getGuildInfo(guildId)
	var newsPopup = module.getGuildNewsPopup()
	if chats.is_empty():
		return
	if myGuild:
		myGuild.setChats(chats)
	if _valid(newsPopup) and newsPopup.getGuildID() == guildId:
		newsPopup.updateChats(myGuild.getChats() if myGuild else [])
		newsPopup.updateMessages()


func onGetNotifiesResponse(info: Dictionary) -> void:
	var guildId := int(info.get("guildID", 0))
	var notifies: Array = info.get("notifies", []).map(func(n): return GuildMessage.create(str(n.get("notifyID", "")),
		int(n.get("userID", 0)), str(n.get("userName", "")), float(n.get("time", 0)), int(n.get("type", 0))))
	var module := _m()
	var myGuild := module.getGuildInfo(guildId)
	var newsPopup = module.getGuildNewsPopup()
	if notifies.is_empty():
		return
	if myGuild:
		myGuild.setNotifies(notifies)
	if _valid(newsPopup) and newsPopup.getGuildID() == guildId:
		newsPopup.updateNotifies(myGuild.getNotifies() if myGuild else [])
		newsPopup.updateMessages()


func onGetLeagueResultMessagesResponse(info: Dictionary) -> void:
	var guildId := int(info.get("guildID", 0))
	var messages: Array = info.get("messages", []).map(func(m): return GuildLeagueTierMessage.createTier(
		str(m.get("messageID", "")), int(m.get("rankStatus", 0)), int(m.get("tier", 0)), float(m.get("time", 0)),
		int(m.get("type", 0))))
	var module := _m()
	var myGuild := module.getGuildInfo(guildId)
	var newsPopup = module.getGuildNewsPopup()
	if messages.is_empty():
		return
	if myGuild:
		myGuild.setGuildLeagueNotifies(messages)
	if _valid(newsPopup) and newsPopup.getGuildID() == guildId:
		newsPopup.updateLeagueNotifies(myGuild.getGuildLeagueNotifies() if myGuild else [])
		newsPopup.updateMessages()


func onGetRequestsResponse(info: Dictionary) -> void:
	var guildId := int(info.get("guildID", 0))
	var requests: Array = info.get("requests", []).map(func(r): return GuildRequestGift.createFromFlatBuffer(r))
	var module := _m()
	var myGuild := module.getGuildInfo(guildId)
	var newsPopup = module.getGuildNewsPopup()
	if requests.is_empty():
		return
	if myGuild:
		myGuild.setRequests(requests)
	if _valid(newsPopup) and newsPopup.getGuildID() == guildId:
		newsPopup.updateRequests(myGuild.getRequests() if myGuild else [])
		newsPopup.updateMessages()


## new chats since the last time: the poll slows down while the chat is quiet
func onUpdateChatResponse(info: Dictionary) -> void:
	var guildId := int(info.get("guildID", 0))
	var chats: Array = info.get("chats", []).map(func(c): return GuildChatContent.createFromFlatBuffer(c))
	var module := _m()
	var myGuild := module.getGuildInfo(guildId)
	var newsPopup = module.getGuildNewsPopup()
	if chats.is_empty():
		GuildManager.TIME_TO_UPDATE_CHAT += C.TIME_INCREASE_SCHEDULE
	else:
		GuildManager.TIME_TO_UPDATE_CHAT = GuildManager.TIME_TO_UPDATE_CHAT_ORIGINAL
	if myGuild:
		myGuild.setChats(chats)
	if _valid(newsPopup) and newsPopup.getGuildID() == guildId:
		newsPopup.appendMessages(chats)
		newsPopup.updateChats(myGuild.getChats() if myGuild else [])
		newsPopup.scheduleUpdateChat()


func onServiceInfoResponse(info: Dictionary) -> void:
	_m().setServiceInfo({"ip": str(info.get("ip", "")), "port": int(info.get("port", 0))})
	GuildNetworkClient.connectServer()


func onGuildLoginServiceResponse() -> void:
	sendMyGuildInfoRequest()
	sendGuildLocationRequest()
	senGuildShopInfoRequest()
	removeTimeout(C.getCmdIdCommon(CMD.SERVICE_LOGIN))


func onErrorResponse(info: Dictionary) -> void:
	var errorCode := int(info.get("errorCode", 0))
	var module := _m()
	var creationPopup = module.getGuildCreationPopup()
	match errorCode:
		C.ERROR_CODE.NOT_ENOUGH_MONEY:
			PopupManager.showPopupOutOfGem()
		C.ERROR_CODE.GUILD_NAME_EXISTED:
			if _valid(creationPopup):
				creationPopup.onGuildNameError(Localization.text("txt_guild_name_existed"))
		C.ERROR_CODE.INVALID_NAME:
			if _valid(creationPopup):
				creationPopup.onGuildNameError(Localization.text("txt_invalid_name"))
		C.ERROR_CODE.WAITING_TIME_TO_JOIN:
			module.checkCanJoinGuild()
		C.ERROR_CODE.GUILD_FULL:
			module.showPopupInformGuildFull()
		C.ERROR_CODE.GUILD_FULL_MAIL:
			module.showPopupInformGuildFullMail()
		C.ERROR_CODE.INELIGIBLE_USER:
			GuildManager.notifyBot(Localization.text("txt_ineligible_user"))
		C.ERROR_CODE.HAD_GUILD:
			module.showPopupInformUserHadGuild()
		C.ERROR_CODE.INELIGIBLE_PLAYER:
			GuildManager.notifyBot(Localization.text("txt_ineligible_player"))
		_:
			PopupManager.showPopupSomethingWentWrong(errorCode)


## the guild of users in the room (their chair shows it)
func onGetUserFreemodeInfoResponse(response: Dictionary) -> void:
	var module := _m()
	var users := {}
	for member in response.get("members", []):
		if member == null:
			continue
		var userId := int(member.get("userID", 0))
		users[userId] = {"guildId": int(member.get("guildID", 0)), "guildName": str(member.get("guildName", "")),
			"guildMedal": int(member.get("guildMedal", 0)), "guildAvatar": int(member.get("guildAvatar", 0))}
		module.addUserFreemodeInfo(userId, users[userId]["guildId"], users[userId]["guildAvatar"],
			users[userId]["guildName"], users[userId]["guildMedal"])
	# TODO(GĐ4): RoomScene chairs -> chair.updateGuildInfo(...) (room owned by the room port)
	EventBus.dispatchCustomEvent(C.EVENT_USERS_INFO_UPDATE, users)


func onGuildCheatResponse(info: Dictionary) -> void:
	var cmd := str(info.get("cmd", ""))
	GuildManager.notifyBot(Localization.text(cmd))
	match cmd:
		"UNLOCK", "NEWDAY":
			# LoginManager.connectAndLogin: log in again with the same user
			Net.disconnectServer()
			LoginManager.getInstance().connectAndLogin()  # the same session (ID or social)
		"RESET_COOLDOWN":
			sendMyGuildInfo2Request()
		"ADD_POINT":
			sendMyGuildInfo2Request()
			(Engine.get_main_loop() as SceneTree).create_timer(0.5).timeout.connect(func(): _m().checkGuildLevelUp())


func onMyLeagueInfoResponse(info: Dictionary) -> void:
	var myLeague := GuildLeagueInfo.createFromFlatBuffer(info)
	var module := _m()
	module.setMyGuildLeagueInfo(myLeague)
	EventBus.dispatchCustomEvent(CustomEvent.UPDATE_GUILD_LEAGUE_REWARD_INFO)
	module.refreshRedDot()
	var mainPopup = module.getGuildMainPopup()
	if _valid(mainPopup):
		mainPopup.refreshReddot()
	var callback: Callable = _callbackFuncs.get(CMD.MY_LEAGUE, Callable())
	if callback.is_valid():
		_callbackFuncs[CMD.MY_LEAGUE] = Callable()
		callback.call()


## the guilds of my league sorted by score; my guild: promotion / relegation zone
func onGuildLeagueRankingResponse(response: Dictionary) -> void:
	var indexRankUp := int(response.get("indexRankUp", 0))
	var indexRankDown := int(response.get("indexRankDown", 0))
	var guilds: Array = response.get("guilds", []).map(func(g): return GuildData.createFromProtobufObj(g))
	guilds.sort_custom(func(a, b): return a.getGuildScore() > b.getGuildScore())
	var myGuildType: int = C.LEAGUE_RANK.STAND_STILL
	var myGuildIndex := -1
	var myGuild := _m().getMyGuildInfo()
	var myLeague := _m().getMyGuildLeagueInfo()
	for i in guilds.size():
		if myGuild and guilds[i].getGuildID() == myGuild.getGuildID():
			myGuildIndex = i
			break
	if myGuildIndex >= 0 and indexRankUp > 0 and myGuildIndex < indexRankUp:
		myGuildType = C.LEAGUE_RANK.PROMOTION
	elif myGuildIndex >= 0 and indexRankDown > 0 and myGuildIndex >= indexRankDown:
		myGuildType = C.LEAGUE_RANK.RELEGATION
	if myLeague:
		myLeague.setLeagueType(myGuildType)
		myLeague.setLeagueIndex(myGuildIndex)
	var data := {"guilds": guilds, "indexRankUp": indexRankUp, "indexRankDown": indexRankDown}
	EventBus.dispatchCustomEvent(CustomEvent.UPDATE_GUILD_LEAGUE_RANKING_INFO, data)
	_m().setGuildRankingData(data)


func onClaimLeagueRewardResponse(info: Dictionary) -> void:
	var ids: Array = info.get("ids", [])
	var module := _m()
	var myLeague := module.getMyGuildLeagueInfo()
	var claimGifts := []
	for id in ids:
		var milestone := myLeague.getRewardByMilestoneId(int(id)) if myLeague else null
		if milestone == null:
			continue
		for gift in milestone.getReward():
			claimGifts.append(RewardItemData.createWithData(gift.getID(), gift.getAmount()))
		milestone.setStatus(C.LEAGUE_MILESTONE_STATUS.CLAIMED)
	RewardManager.showClaimItemLayer(EventRewardUtils.collapseGifts(claimGifts))
	EventBus.dispatchCustomEvent(CustomEvent.CLAIM_GUILD_LEAGUE_REWARD, {"ids": ids})
	module.refreshRedDot()
	var mainPopup = module.getGuildMainPopup()
	if _valid(mainPopup):
		mainPopup.refreshReddot()


## league tokens earned while fishing
func onEarnScoreLeagueResponse(info: Dictionary) -> void:
	var module := _m()
	var league := module.getMyGuildLeagueInfo()
	if league and league.isTimeOut():
		return
	var score := float(info.get("score", 0))
	var me := module.getMeInMyGuild()
	if me:
		me.earnLeagueScore(score)
	# TODO(GĐ4): in freemode FreemodeData.collectItem(GUILD_LEAGUE_SCORE, score) and RoomScene.collectGuildLeagueTokens
	# (room owned by the room port): listeners get the score
	EventBus.dispatchCustomEvent(C.EVENT_LEAGUE_SCORE_EARNED, score)


func onUpdateLeagueResponse(info: Dictionary) -> void:
	var myLeague := _m().getMyGuildLeagueInfo()
	if myLeague:
		myLeague.setScore(float(info.get("score", 0)))
	EventBus.dispatchCustomEvent(CustomEvent.UPDATE_GUILD_LEAGUE_REWARD_INFO)


## the top-3 users' rewards of the last league
func onClaimLeagueRankUserReward(info: Dictionary) -> void:
	var items := []
	for it in info.get("reward", []):
		items.append(ItemGiftData.create(int(it.get("itemID", 0)), float(it.get("itemAmount", 0))))
	var rank := int(info.get("rank", 0))
	var module := _m()
	module.requestContributeConfigInfo()
	var popup = module.showLeagueRewardPopup(items, rank)
	if popup:
		popup.setHideCallback(func():
			var mainPopup = module.getGuildMainPopup()
			if _valid(mainPopup):
				mainPopup.checkWarningWeekly()
			else:
				var myGuild := module.getMyGuildInfo()
				if myGuild and myGuild.isDeleted() and module.isWarningGuildDeleted():
					GuildFailWeeklyContributePopup.showPopup())
	var leagueInfo := module.getMyGuildLeagueInfo()
	if leagueInfo:
		leagueInfo.setHasReward(false)
	module.refreshRedDot()
	var mainPopup = module.getGuildMainPopup()
	if _valid(mainPopup):
		mainPopup.refreshReddot()


static func _valid(o) -> bool:
	return o != null and is_instance_valid(o)
