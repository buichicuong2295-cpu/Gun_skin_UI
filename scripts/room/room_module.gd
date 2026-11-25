## RoomModule — ported subset of src/game/room/RoomModule.js for the room POC
## Join room -> join zone -> zone info / hordes -> open fire / fire (protobuf) -> leave.
## The room view registers as delegate and receives: onJoinRoom, onJoinZone, onZoneInfo, onHordes,
## onOpenFire, onResponseFire, onLeaveZone (same names as the JS handlers it replaces).
class_name RoomModule
extends RootNetworkHandler

## RETURN_CODE.INGAME.JOIN_ROOM.SUCCESS / JOIN_ZONE.SUCCESS (Constants.js)
const RETURN_CODE_SUCCESS := 1

static var _inst: RoomModule = null

## all guns [{gunID, gunPower}] from CONSTANTS (LobbyModule -> updateGunList); client gun id = index
var gunList: Array = []
## guns of the current zone, sorted by power (updateCurGunChannel)
var curGunChannel: Array = []
var zoneID := -1
var zoneType := 0
var gunByLevel: Dictionary = {}  # gunPower -> level (CONSTANTS)
var _myCurrGunId := -1
## FreemodeData._sessionCount: rooms joined since login (FreemodeData.onJoinRoom)
var sessionCount := 0
## join room (RoomUtil.DEFAULT_SUPERMODE_GUN / _ID): the super mode gun to take on entering (checkAutoActiveSuperMode)
var defaultSuperModeGun := 1
var defaultSuperModeId := 0
var ignoreGuiSummary := false  # _ignoreGuiSummary


static func getInstance() -> RoomModule:
	if _inst == null:
		_inst = RoomModule.new()
		# being called to another freemode room: GuiInvitationToBoard hands the accepted room to us
		InviteFriendToBoardModule.getInstance().subscribeOnAnswerAccept(_inst)
	return _inst


## FreemodeData.clearOnLogin
func onDisconnect() -> void:
	sessionCount = 0
	clearFreeItemTrialRuntime()  # reset: _freeItemTrialSelectionEffect / freeItemTrial
	FreemodeData.getInstance().clearOnLogin()


func onGameMessage(id: int, data: PackedByteArray) -> bool:
	match id:
		PacketId.INGAME_JOIN_ROOM:
			cmdReceiveIngameJoinRoom(RoomPackets.CmdReceiveIngameJoinRoom.new(data))
			return true
		PacketId.INGAME_ZONE_INFO_NEW:
			cmdReceiveIngameZoneInfoNew(RoomPackets.CmdReceiveIngameZoneInfoNew.new(data))
			return true
		PacketId.INGAME_GUN_CHANGE:
			var gc := RoomPackets.CmdReceiveIngameChangeGun.new(data)
			if gc.getError() == 0:
				if RoomScene.instance and RoomScene.instance.myGun:
					clearAutoUseForGunTransition(gc.userId, getGunPowerByClientID(getGunClientID(gc.gunPower))
						* getSuperModeValue(RoomScene.instance.myGun._superModeId))
				callDelegates(&"onUserChangeGun", gc)
				if gc.userId == myUserId:
					EventBus.dispatchCustomEvent(CustomEvent.ON_GUN_CHANGED)
			return true
		PacketId.INGAME_JOIN_ZONE:
			var jz := RoomPackets.CmdReceiveIngameJoinZone.new(data)
			callDelegates(&"onJoinZone", jz)
			if jz.result == RETURN_CODE_SUCCESS and jz.newUser.has("userId"):  # update guild info
				GuildManager.getInstance().getNetwork().sendGetUserFreemodeInfoRequest([jz.newUser["userId"]])
			return true
		PacketId.INGAME_LEAVE_ZONE:
			var lz := RoomPackets.CmdReceiveIngameLeaveZone.new(data)
			if lz.getError() == 0 and lz.type == lz.LEAVE_MSG_TO_ME:
				clearFishSkin()
				hideGuiChat()
				if guiChat and is_instance_valid(guiChat):  # removeFromParent(true): hideGui took it out of the tree,
					guiChat.queue_free()  # dropping the reference alone leaked the board (an orphan per room)
				guiChat = null
				if ignoreGuiSummary:
					FreemodeData.getInstance().resetSessionData()
				if GuildManager.getInstance().hasLeague():
					GuildManager.getInstance().getNetwork().sendGetMyGuildLeagueInfo()
				ProphecyManager.getInstance().notifyFreemodeSessionEnded()  # the Xin Xam offer auto popup
			callDelegates(&"onLeaveZone", lz)
			return true
		PacketId.INGAME_GET_HORDES:
			if not waitingTcpReceive:  # after an interrupt the hordes come again on request
				callDelegates(&"onHordes", RoomPackets.CmdReceiveIngameGetHordes.new(data))
			return true
		PacketId.INGAME_OPEN_FIRE:
			if not waitingTcpReceive:
				callDelegates(&"onOpenFire", RoomPackets.CmdReceiveIngameOpenFire.new(data))
			return true
		PacketId.INGAME_SKILL:
			onBuffResponse(RoomPackets.CmdReceiveIngameSkill.new(data))
			return true
		ProtoCmd.INGAME_FIRE:
			onResponseFire(data)
			return true
		PacketId.INGAME_RATING:  # onRatingResponse: rating type, ask "do you like it?" first, delay
			var rp := InPacket.new(data)
			var ratingType := rp.getInt()
			var askFirst := rp.getBool()
			onRatingResponse(ratingType, askFirst, rp.getInt())
			return true
		PacketId.INGAME_BOT_SEND_ITEM:
			var bs := RoomPackets.CmdBotSendItemResponse.new(data)
			if bs.getError() == 0:
				BotFreemodeManager.getInstance().onReceiveBotSendItemResponse(bs.botId, bs.itemId, bs.amount, bs.userMoney)
			return true
		ProtoCmd.INGAME_CHANGE_GUN:  # onIngameChangeGunPower: the server sets the gun + mode (power x mode value)
			onIngameChangeGunPower(Proto.decode("ingame.ResponseChangeGun", InPacket.new(data).getFlatBuffer()))
			return true
		ProtoCmd.INGAME_FREE_ITEM_TRIAL:
			onFreeItemTrialResponse(Proto.decode("ingame.ResponseFreeItemTrial", InPacket.new(data).getFlatBuffer()))
			return true
		PacketId.INGAME_KICK_ROOM_VIP:
			var p := InPacket.new(data)
			cmdReceiveRoomVipKick(p.getInt())
			return true
		ProtoCmd.PROPHECY_USE_BUFF:
			onUseBuffResponse(Proto.decode("prophecy.ResponseUseBuff", InPacket.new(data).getFlatBuffer()))
			return true
		ProtoCmd.INGAME_PROFILE_INFO:
			onPlayerProfileResponse(Proto.decode("profile.ResponseProfileInfo", InPacket.new(data).getFlatBuffer()))
			return true
		ProtoCmd.MEGALOTT_START:
			onMegalotBossStartResponse(_megalotProto("ResponseMegalottStart", data))
			return true
		ProtoCmd.MEGALOTT_BOSS_INFO:
			onMegalotBossInfoResponse(_megalotProto("ResponseMegalottBossInfo", data))
			return true
		ProtoCmd.MEGALOTT_GACHA_INFO:
			onMegalotBossGachaResponse(_megalotProto("ResponseMegalottGachaInfo", data))
			return true
		ProtoCmd.MEGALOTT_GACHA_CHECK_VALID:
			onMegalotCheckJellyResponse(_megalotProto("ResponseMegalottCheckJelly", data))
			return true
		PacketId.INGAME_USE_ITEM:
			cmdReceiveIngameUseItem(RoomPackets.CmdReceiveIngameUseItem.new(data))
			return true
		PacketId.INGAME_EQUIMENTS:
			onIngameEquiments(RoomPackets.IngameEquipmentsResponse.new(data))
			return true
		PacketId.SUPER_MODE_INFO:
			superModeInfoResponse(RoomPackets.SuperModeInfoResponse.new(data))
			return true
		PacketId.INGAME_SUPER_MODE_CHANGE:
			onSuperModeChangeResponse(RoomPackets.CmdReceiveSuperModeChange.new(data))
			return true
		PacketId.INGAME_LEVEL_UP:
			cmdReceiveIngameLevelUp(RoomPackets.CmdReceiveIngameLevelUp.new(data))
			return true
		PacketId.INGAME_CHAT:
			cmdReceiveIngameChat(RoomPackets.CmdReceiveIngameChat.new(data))
			return true
		PacketId.INGAME_CHAT_EMO:
			cmdReceiveIngameChatEmo(RoomPackets.CmdReceiveIngameChatEmo.new(data))
			return true
		PacketId.INGAME_SHOW_TITLE:
			var st := RoomPackets.CmdReceiveIngameShowTitle.new(data)
			if RoomScene.instance:
				RoomScene.instance.receiveShowTitle(st.userId, st.id, st.level)
			return true
		PacketId.INGAME_INACTIVE_ALL_ITEM:
			# the items are off: the gun / mode change that waited for it now
			var pending = _pendingGunTransition
			_pendingGunTransition = null
			if pending:
				_sendGunTransition(pending)
			return true
		PacketId.INGAME_THUNDER_CAT_SKILL:
			var tc := RoomPackets.IngameThunderCatSkillResponse.new(data)
			if RoomScene.instance and tc.result == RoomPackets.USE_ITEM.SUCCESS:
				RoomScene.instance.receiveThunderCatShockMsg(tc.userId, tc.deadFishList, tc.totalReward, tc.bonusPercent)
			return true
		PacketId.INGAME_LION_AOE:
			var la := RoomPackets.IngameLionAOESkillResponse.new(data)
			if RoomScene.instance:
				RoomScene.instance.receiveLionAOE(la.userId, la.hordeId, la.deadFishList)
			return true
		PacketId.INGAME_SKILL_UPDATE:
			cmdReceiveSkillUpdate(RoomPackets.IngameSkillUpdateResponse.new(data))
			return true
		PacketId.LION_BOSS_INFO:
			var lb := RoomPackets.LionBossInfoResponse.new(data)
			if lb.getError() == 0:
				Lion.timeSendServer = maxf(0.1, lb.timeSendAOE)
				Lion.caughtGifts = lb.gifts
			return true
		PacketId.INGAME_BOARD_INFO:
			onBoardInfoResponse(RoomPackets.BoardInfoResponse.new(data))
			return true
		PacketId.INGAME_DRAGON_WHEEL:
			onWheelDragonMultipleResponse(RoomPackets.WheelDragonResultResponse.new(data))
			return true
		PacketId.INGAME_WHEEL_BOSS_MULTIPLE:
			onWheelBossMultipleResponse(RoomPackets.WheelBossResultResponse.new(data))
			return true
		PacketId.INGAME_FISH_THEME:
			onFishSkinThemeResponse(RoomPackets.IngameFishSkinResponse.new(data))
			return true
		PacketId.INGAME_ACCUMULATION:
			onGemMilestoneResponse(RoomPackets.GemMilestoneInfoResponse.new(data))
			return true
		PacketId.INGAME_OPEN_BOMB:
			cmdReceiveIngameOpenBomb(RoomPackets.CmdReceiveIngameOpenBomb.new(data))
			return true
		PacketId.INGAME_BOMB_EXPLODE:
			cmdReceiveIngameBombExplode(RoomPackets.CmdReceiveIngameBombExplode.new(data))
			return true
	return false


# ──────────────────────── Requests ────────────────────────

## sendIngameJoinRoom(zoneID = -1)
func sendIngameJoinRoom(zone_id: int = -1) -> void:
	OfferData.getInstance().removeOffersByType(OfferConstant.TYPE.FREEMODE)  # the room sends its own
	if zone_id == -1:
		sendPacket(RoomPackets.CmdSendIngameJoinRoom.new())
	else:
		var cmd := RoomPackets.CmdSendIngameJoinRoomByZoneID.new()
		cmd.zoneID = zone_id
		sendPacket(cmd)


func cmdSendIngamePiranhaSkill(bulletID: int, hordeIdList: Array) -> void:
	var cmd := RoomPackets.CmdSendIngameSkillPiranha.new()
	cmd.bulletId = bulletID
	cmd.hordeIds = hordeIdList.duplicate()
	sendPacket(cmd)


func cmdSendIngameShockwaveSkill(bulletID: int, hordeIdList: Array) -> void:
	var cmd := RoomPackets.CmdSendIngameSkillShockwave.new()
	cmd.bulletId = bulletID
	cmd.hordeIds = hordeIdList.duplicate()
	sendPacket(cmd)


## onBuffResponse (INGAME_SKILL): boss skills start / stop on a seat
## (onHideBuffGoldBoard never sends in the JS: pegasusInfo is never set)
func onBuffResponse(cmd: RoomPackets.CmdReceiveIngameSkill) -> void:
	var room := RoomScene.instance
	if room == null:
		return
	var B := RoomConstants.BuffId
	var ID := ItemConstants.ITEM_ID
	var isMe := cmd.userId == myUserId
	match cmd.skillType:
		B.PHOENIX:
			if cmd.isActive:
				room.activePhoenixSkill(cmd.userId, cmd.freeTime, cmd.phoenixBuffTime)
				if isMe and room.myGun:
					room.myGun.setShowSelectGun(false)
			else:
				room.deactiveBossSkill(cmd.skillType, cmd.userId)
		B.FOX:
			if cmd.isActive:
				room.activeBossSkill(cmd.skillType, cmd.userId, cmd.foxBuffTime)
				if isMe and room.myGun:
					room.myGun.setShowSelectGun(false)
			else:
				room.deactiveBossSkill(cmd.skillType, cmd.userId)
		B.LION_AOE:
			if cmd.isActive:
				room.activeBossSkill(cmd.skillType, cmd.userId, cmd.lionBuffTime)
				if isMe and room.myGun:
					room.myGun.setShowSelectGun(false)
			else:
				room.deactiveBossSkill(cmd.skillType, cmd.userId)
		B.THUNDER_CAT_SKILL:
			if cmd.isActive:
				room.onThunderCatSkill(cmd.userId)
		B.PIRANHA:
			if cmd.isActive:
				room.activeBossSkill(cmd.skillType, cmd.userId, cmd.freeTime)
			else:
				room.deactiveBossSkill(cmd.skillType, cmd.userId)
		B.ELECTRIC_EEL:
			if cmd.isActive:
				room.setElectricSkillInfo(cmd.userId, SkillInfo.createElectric(cmd.extendVar1, cmd.extendVar2 * 0.01, cmd.userId))
				room.activeBossSkill(cmd.skillType, cmd.userId, cmd.freeTime)
			else:
				room.deactiveBossSkill(cmd.skillType, cmd.userId)
		B.PEGASUS:
			if cmd.isActive:
				room.setPegasusSkillInfo(cmd.userId, SkillInfo.createPegasus(cmd.extendVar1, cmd.extendVar2, cmd.userId))
				room.activeBossSkill(cmd.skillType, cmd.userId, cmd.freeTime)
			else:
				room.deactiveBossSkill(cmd.skillType, cmd.userId)
				SkillInfo.pegasusCache.erase(cmd.userId)
			room.updateAttackSpeed()
		B.SUMMON_BOSS:
			if cmd.isActive:
				var su := room.getUserById(cmd.userId)
				if su:
					EffectSummonBoss.create(room, su)
				if isMe:
					EffectSummonBoss.CURRENT_USING += 1
					room.guiSkillItemList.blockItem(ID.SUMMON_BOSS, EffectSummonBoss.checkCanUse())
				else:
					room.activeItem(cmd.userId, ID.SUMMON_BOSS)
			else:
				room.deactiveItem(cmd.userId, ID.SUMMON_BOSS)
				if isMe:
					room.guiSkillItemList.blockItem(ID.SUMMON_BOSS, EffectSummonBoss.checkCanUse())
		B.FREEZE:
			if cmd.isActive:
				if not isMe:
					room.activeItem(cmd.userId, ID.FREEZE)
				room.guiSkillItemList.blockItem(ID.SUMMON_BOSS, false)
				itemFreezeAmount = cmd.extendVar1
			else:
				room.deactiveItem(cmd.userId, ID.FREEZE)
				room.guiSkillItemList.blockItem(ID.FREEZE, true)
				room.guiSkillItemList.blockItem(ID.SUMMON_BOSS, EffectSummonBoss.checkCanUse())
				itemFreezeAmount = 1
		B.AUTO_IAM:
			if cmd.isActive:
				if not isMe:
					room.activeItem(cmd.userId, ID.TRACKER)
			else:
				room.deactiveItem(cmd.userId, ID.TRACKER)
		B.SPEED_UP:
			if cmd.isActive:
				if not isMe:
					room.activeItem(cmd.userId, ID.SPEED_UP)
			else:
				room.deactiveItem(cmd.userId, ID.SPEED_UP)
				room.updateGold(cmd.userId, cmd.gold)
		B.X2EXP:
			if cmd.isActive:
				room.activeItem(cmd.userId, ID.X2EXP)
			else:
				room.deactiveItem(cmd.userId, ID.X2EXP)
		B.ANTI_BOMB:
			if cmd.isActive:
				room.activeItem(cmd.userId, ID.ANTI_BOMB)
			else:
				room.deactiveItem(cmd.userId, ID.ANTI_BOMB)
		B.DEFROST:
			if cmd.isActive:
				room.activeItem(cmd.userId, ID.DEFROST)
			else:
				room.deactiveItem(cmd.userId, ID.DEFROST)
		B.BUFF_GOLD:
			if not cmd.isActive:
				var u := room.getUserById(cmd.userId)
				if u:
					u.stopUsingItemBuff()
				if isMe:
					for bid in [ID.BUFF_25, ID.BUFF_50, ID.BUFF_100]:
						room.guiSkillItemList.coolDown(bid)
					room.checkToUnlockBuffItems()
	if isMe:
		var user := room.getUserById(cmd.userId)
		if user == null:
			return
		if cmd.skillType == B.PEGASUS:
			if not cmd.isActive:
				room.playEffectTakePegasusGold()
			return
		var dontHaveAnySkills := not user.havePhoenixBuff() and not user.haveFoxBuff() \
			and not user.hasSkill(B.PIRANHA) and not user.hasSkill(B.ELECTRIC_EEL)
		if not cmd.isActive and dontHaveAnySkills:
			# no buff left to wait for: go to the room a friend called me to (if any) once the gold is taken
			var cb := Callable()
			if not user.haveBuffToWaitWhenBeingCallToAnotherRoom():
				cb = checkBeingCallToAnotherFreemodeRoom
			room.playEffectTakeBuffGold(cb)
			TutorialRoom.onBuffGoldEnded()  # the change gun step of the tutorial


## checkGoToFreemode: from a non-room screen, join the normal room when the user still has gold
## (out of gold: RoomScene._checkGoldBeforeFire -> PopupRuleManager.popupBankrupt)
func checkGoToFreemode() -> bool:
	if ScreenMgr.isInFreemodeScreen():
		return false
	if LobbyModule.getInstance().getMyUserInfo()["gold"] > 0:
		sendIngameJoinRoom()
	else:
		PopupManager.showPopupOutOfGold()
	return true


## checkAndSendJoinVipRoom(roomType): JS also loads the orbit / room resource group first (bundled here)
func checkAndSendJoinVipRoom(roomType: int) -> bool:
	sendRequestJoinRoom(roomType)
	return true


func sendIngameJoinExtendRoom(roomType: int) -> bool:
	sendRequestJoinRoom(roomType)
	return true


## CmdSendJoinRoom (INGAME_JOIN_ROOM_VIP + roomType); the answer is INGAME_JOIN_ROOM
func sendRequestJoinRoom(roomType: int) -> void:
	OfferData.getInstance().removeOffersByType(OfferConstant.TYPE.FREEMODE)
	var request := RoomPackets.CmdSendJoinRoom.new()
	request.roomType = roomType
	sendPacket(request)
	SystemManager.showProcessing()  # IndicatorLayer.show()


func sendIngameJoinZone(zone_id: int) -> void:
	sendPacket(RoomPackets.CmdSendIngameJoinZone.new(zone_id))


## sendIngameLeaveZone(ignoreSummary): true = straight to the lobby without GuiResultEndGame
func sendIngameLeaveZone(ignoreSummary: bool = false) -> void:
	ignoreGuiSummary = ignoreSummary
	sendPacket(RoomPackets.CmdSendIngameLeaveZone.new())
	OfferData.getInstance().setCurrType(OfferConstant.TYPE.MAIN_MENU)


func cmdSendUpdateHordesAfterInterrupt() -> void:
	sendPacket(RoomPackets.CmdSendIngameGetHordes.new())


## target in Cocos space
func cmdSendIngameOpenFire(gun_power: int, bullet_id: int, target: Vector2, horde_id: int = -1) -> void:
	var cmd := RoomPackets.CmdSendIngameOpenFire.new()
	cmd.gunPower = gun_power
	cmd.bulletId = bullet_id
	cmd.dx = target.x / RoomPackets.WIN_SIZE.x
	cmd.dy = target.y / RoomPackets.WIN_SIZE.y
	cmd.hordeId = horde_id
	sendPacket(cmd)


## Protobuf.ingame.RequestFire.sendPacket(ProtoCommand.INGAME_FIRE, hordeId, amountHit, bulletId)
func cmdSendIngameFire(horde_id: int, amount_hit: int, bullet_id: int) -> void:
	sendProtobuf(ProtoCmd.INGAME_FIRE, Proto.encode("ingame.RequestFire", {"hordeId": horde_id, "amountHit": amount_hit, "bulletId": bullet_id}))


# ──────────────────────── Responses ────────────────────────

## RoomModule.TXT.JOIN_ROOM
const TXT_JOIN_ROOM := {-1: "txt_cant_join_this_room_now", -2: "txt_join_room_not_enought_gold",
	-3: "txt_cant_join_this_room_now", -4: "txt_invite_friend_to_board_zone_full", -5: "txt_invite_friend_to_board_user_already_in"}


func cmdReceiveIngameJoinRoom(cmd: RoomPackets.CmdReceiveIngameJoinRoom) -> void:
	SystemManager.hideProcessing()
	defaultSuperModeGun = cmd.DEFAULT_SUPERMODE_GUN  # set by the packet's readData in JS, whatever the result
	defaultSuperModeId = cmd.DEFAULT_SUPERMODE_ID
	if cmd.result == RETURN_CODE_SUCCESS:
		zoneID = cmd.zoneID
		zoneType = cmd.zoneType
		clearChat()
		_pendingGunTransition = null  # reset / resetNewGame: no change carried into a new room
		JackpotInfo.getInstance().setInterval(cmd.jackpotInterval)
		JackpotInfo.getInstance().setSkin(JackpotInfo.getJackpotSkin(cmd.zoneType))
		MapSagaModule.getInstance().activeMap(cmd.zoneType)
		sessionCount += 1
		# JS: view the room screen of the zone type, send join zone once it is loaded
		var screenId := MapSagaUtils.getScreenIdByRoomType(cmd.zoneType)
		if ScreenMgr.hasScreen(screenId) and not ScreenMgr.isInFreemodeScreen():
			ScreenMgr.viewScreenById(screenId, func():
				sendIngameJoinZone(cmd.zoneID)
				PoolIngame.createPool(cmd.zoneType))  # createPool(cmd.zoneType): the room's pools filled once it is loaded
		else:
			sendIngameJoinZone(cmd.zoneID)  # standalone room POC
			PoolIngame.createPool(cmd.zoneType)
	else:
		var callbackPopup := func():
			var key: String = TXT_JOIN_ROOM.get(cmd.result, "txt_cant_join_this_room_now")
			PopupManager.inform(Localization.text(key), Emoticon.random(Emoticon.GROUP_NEGATIVE))
		if ScreenMgr.hasScreen(ScreenMgr.SCREEN_ID.LOBBY) and ScreenMgr.getCurScreenId() != ScreenMgr.SCREEN_ID.LOBBY:
			ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY, callbackPopup)
		else:
			callbackPopup.call()
	callDelegates(&"onJoinRoom", cmd)


## onResponseFire: ProtoCommand.INGAME_FIRE body is a FlatBufferResponse ([len LE][protobuf])
func onResponseFire(data: PackedByteArray) -> void:
	var p := InPacket.new(data)
	var r := Proto.decode("ingame.ResponseFire", p.getFlatBuffer())
	# IngameFireResponse adapter (RoomModule.onResponseFire)
	var res := {
		"userId": r["userId"], "hordeId": r["hordeId"], "amountDead": r["amountDead"],
		"reward": 0, "goldBonus": 0, "gold": 0, "exp": 0, "prize": 0, "hitRate": 0,
		"lionHordeId": r["lionHordeId"], "bonusPercent": 0, "jackpotReward": r["jackpotReward"],
		"accGold": 0, "isAccReset": false,
	}
	if r["rewardFish"]:
		for k in ["reward", "goldBonus", "gold", "exp"]:
			res[k] = r["rewardFish"][k]
	if r["accumulateFish"]:
		res["prize"] = r["accumulateFish"]["accPrize"]
		res["hitRate"] = r["accumulateFish"]["accHitRate"]
	if r["rewardBuff"]:
		res["bonusPercent"] = r["rewardBuff"]["bonusPercent"]
	if r["accumulateGold"]:
		res["accGold"] = r["accumulateGold"]["accGold"]
		res["isAccReset"] = r["accumulateGold"]["isAccReset"]
	callDelegates(&"onResponseFire", res)
	# cmdReceiveIngameFire: my shots move the item collecter milestones (gems / event tokens) by the accumulated gold
	if not PrototypeQA.enabled() and res["userId"] == myUserId and RoomScene.instance:
		if res["isAccReset"]:
			RoomScene.instance.resetMilestone(res["accGold"])
		else:
			RoomScene.instance.setMilestoneScore(res["accGold"])


func cmdReceiveIngameZoneInfoNew(cmd: RoomPackets.CmdReceiveIngameZoneInfoNew) -> void:
	updateCurGunChannel(cmd.gunList)
	listSuperMode = cmd.modeList
	callDelegates(&"onZoneInfo", cmd)
	if cmd.userIds.size() > 0:  # update guild info
		GuildManager.getInstance().getNetwork().sendGetUserFreemodeInfoRequest(cmd.userIds)
	var me := {}
	for u in cmd.userList:
		if u["userId"] == myUserId:
			me = u
	if not me.is_empty():
		autoChooseGun(cmd.FREEMODE_FIRST_GUN_CHANGE, me["gold"])
	if RoomScene.instance:
		RoomScene.instance.checkForNew()
		RoomScene.instance.initGunItemList(cmd.gunList, cmd.modeList)


# ──────────────────────── Guns ────────────────────────

var myUserId := 0


## updateGunList: sorted by power (LobbyModule sorts CONSTANTS gunList first): the gun / bullet / icon pictures and the
## client gun ids are indices of this list (the server sends it unsorted)
func updateGunList(list: Array) -> void:
	gunList = list.duplicate()
	gunList.sort_custom(func(a, b): return a["gunPower"] < b["gunPower"])
	if gunList.is_empty():
		initDefaultGunList()


func initDefaultGunList() -> void:
	gunList = []
	for p in [1, 2, 4, 8, 15, 30, 60, 120, 250, 500, 1000]:
		gunList.append({"gunID": p, "gunPower": p})


## RoomUtil.sortGunItemByGunPower
func updateCurGunChannel(list: Array) -> void:
	curGunChannel = list.duplicate()
	curGunChannel.sort_custom(func(a, b): return a["gunPower"] < b["gunPower"])


## autoChooseGun (POC: no tutorial / supermode / gun-by-level checks yet)
## the gun on entering: the smallest in the tutorial (under level 50), the saved super mode gun (checkAutoActiveSuperMode),
## else the biggest gun under gold / FREEMODE_FIRST_GUN_CHANGE that my level opens
func autoChooseGun(first_gun_change: int, gold: float) -> void:
	var level := int(LobbyModule.getInstance().myUserInfo.get("level", 0))
	if TutorialData.getInstance().inTutorial() and level < 50:
		doChangeGun(getGunClientID(getGunMinCurChannel()))
		return
	if checkAutoActiveSuperMode():
		return
	if curGunChannel.is_empty():
		return
	var gun_power: int = curGunChannel[0]["gunPower"]
	var gun_id := getGunClientID(gun_power)
	var default_power := gold / first_gun_change
	for j in range(curGunChannel.size() - 1, -1, -1):
		if default_power > curGunChannel[j]["gunPower"]:
			if getLevelForGun(int(curGunChannel[j]["gunPower"])) <= level:
				gun_id = getGunClientID(curGunChannel[j]["gunPower"])
			break
	checkAndChangeGun(gun_id, true)


## RoomUtil.checkAutoActiveSuperMode: the join room's default super mode gun (its power x the mode's value) taken at
## once; false without one (gun <= 1) or with super mode off
func checkAutoActiveSuperMode() -> bool:
	if not SystemModule.isOn("FREEMODE_SUPERMODE") or defaultSuperModeGun <= 1:
		return false
	var mode := defaultSuperModeId if defaultSuperModeId > 0 else RoomConstants.GunModeId.NORMAL
	requestChangeToGunPower(defaultSuperModeGun * getSuperModeValue(mode))
	return true


# ──────────────────────── Client bots (bot-freemode) ────────────────────────

## the gun list of the current zone came (INGAME_ZONE_INFO_NEW)
func hasGunChannel() -> bool:
	return not curGunChannel.is_empty()


## a bot's gold: 100 .. 300 x the biggest gun of the zone
func getRandomGoldForBot() -> int:
	if not hasGunChannel():
		return 100
	return roundi(int(curGunChannel[-1]["gunPower"]) * BotConstants.random(100, 300, true))


## one of the 3 biggest guns the bot can pay (0 = none)
func getRandomGunPowerForBot(botGold: float) -> int:
	var guns := []
	for g in curGunChannel:
		if g["gunPower"] <= botGold:
			guns.append(int(g["gunPower"]))
	if guns.is_empty():
		return 0
	return guns[int(BotConstants.random(maxi(0, guns.size() - 3), guns.size() - 1))]


## onRatingResponse: the "do you like this game?" question (yes -> the Google Play / fanpage popup) or the popup now
func onRatingResponse(ratingType: int, askFirst: bool, delay: float) -> void:
	if askFirst:
		PopupRating.showDoYouLikeThisGame(ratingType, delay)
	elif ratingType == PopupRating.TYPE_GOOGLEPLAY or ratingType == PopupRating.TYPE_FACEBOOK:
		PopupRating.showPopup(ratingType, delay)


## RatingRequest (INGAME_RATING): the player's answer
func sendRatingRequest(ratingType: int, isAccepted: bool) -> void:
	var c := RoomPackets.RatingRequest.new()
	c.ratingType = ratingType
	c.isAccepted = isAccepted
	sendPacket(c)


## LionBossInfoRequest (LION_BOSS_INFO, no body): asked with every GAME_FUNCTION refresh
func sendLionBossInfoRequest() -> void:
	sendPacketId(PacketId.LION_BOSS_INFO)


# ──────────────────────── New tutorial ────────────────────────

## sendNewbieBuffRequest(fishType): INGAME_BUFF_NEWBIE, the tutorial's quest fish dies at the next hit
func sendNewbieBuffRequest(fishType: int) -> void:
	var c := RoomPackets.NewbieBuffRequest.new()
	c.fishType = fishType
	sendPacket(c)


## checkFishAlive(fishType): the tutorial waits for a fish that may already swim -> RoomScene.onFishAppear
func checkFishAlive(fishType: int) -> void:
	var room := RoomScene.instance
	if room == null:
		return
	var fish := room.fishManager.getAliveFish(fishType)
	if fish:
		room.onFishAppear(fish)


func sendNumBot(numBot: int) -> void:
	var c := RoomPackets.NumBotRequest.new()
	c.botNum = numBot
	sendPacket(c)


func sendBotSendItemRequest(itemId: int, amount: int, botId: int) -> void:
	var c := RoomPackets.CmdBotSendItemRequest.new()
	c.itemId = itemId
	c.amount = amount
	c.botId = botId
	sendPacket(c)


## the gun the lobby asks for (LuckyStar play button) before joining; used once at the zone info
var gunPowerSuggest := -1


## my gun power x my super mode value (RoomScene.getCurrentGunPower)
func getCurrentGunPower() -> int:
	var room := RoomScene.instance
	return room.myGun.getPower() if room and room.myGun else 0


func setGunPowerSuggest(gunPower: int) -> void:
	gunPowerSuggest = gunPower


## checkAndChangeGun(gunId, isZone): the suggested gun when it is open in the zone, else "txt_gun_invalid" over my
## side of the table (and nothing changes outside the zone info)
func checkAndChangeGun(gunId: int, isZone: bool) -> void:
	if gunPowerSuggest > 0:
		if gunIsActive(gunPowerSuggest):
			gunId = getGunClientID(gunPowerSuggest)
		else:
			var room := RoomScene.instance
			if room:
				var pos := Vector2(RoomUtil.WIN_SIZE.x * 0.5, RoomUtil.WIN_SIZE.y * 0.55)
				if room.myGun:
					var bottom: bool = room.myGun._chair in [RoomUtil.CHAIR.BOTTOM_LEFT, RoomUtil.CHAIR.BOTTOM_RIGHT]
					pos.y = 320 if bottom else RoomUtil.WIN_SIZE.y - 320
				room.toastNotifyMess(Localization.text("txt_gun_invalid").replace("@gunPower@", str(gunPowerSuggest)), pos, 1.5)
			if not isZone:
				gunPowerSuggest = 0
				return
		gunPowerSuggest = 0
	doChangeGun(gunId)


## doChangeGun(gunId): the player picks a gun, the mode is kept; a gun the mode gold does not cover goes back to x1
## true = the request went out or waits for the confirm popup
func doChangeGun(gun_id: int) -> bool:
	var room := RoomScene.instance
	if room == null or room.myGun == null:
		return false
	var g := room.myGun
	var modeId := maxi(g._superModeId, RoomConstants.GunModeId.NORMAL)
	var toast := ""
	if modeId >= 1:
		var power := getGunPowerByClientID(gun_id)
		var minGold := getSuperModeMinGold(power, modeId)
		if _myGold(g) < minGold:
			toast = _getSuperModeUnsupportedText(modeId, power, minGold)
			modeId = RoomConstants.GunModeId.NORMAL
	return _requestGunTransition(gun_id, modeId, toast)


## changeSuperMode(modeId, gunId): the player picks a mode; a gun the new mode gold does not cover drops to the
## biggest gun it still allows. gunId < 0 = keep the current gun. true = sent or waits for the confirm popup
func changeSuperMode(modeId: int, gun_id: int = -1) -> bool:
	var room := RoomScene.instance
	if room == null or room.myGun == null:
		return false
	var g := room.myGun
	if gun_id < 0:
		gun_id = g.gunId
	var toast := ""
	if modeId >= 1:
		var power := getGunPowerByClientID(gun_id)
		var gold := _myGold(g)
		var minGold := getSuperModeMinGold(power, modeId)
		if gold < minGold:
			var supportedGunId := getGunClientID(getSuperModeGunInvalid(gold, modeId))
			if supportedGunId <= 0:
				_toastSuperMode(Localization.text("txt_out_of_gold"))
				return false
			toast = _getSuperModeUnsupportedText(modeId, power, minGold)
			gun_id = supportedGunId
	return _requestGunTransition(gun_id, modeId, toast)


static func _myGold(g) -> float:
	return g.userInfo["gold"] if g.userInfo else 0.0


## gun + mode in one INGAME_CHANGE_GUN. Changing the power while in (or going into) super mode with items running
## asks to turn them off first (the items per use follow gun x mode). The toast (gun / mode adjusted) only shows
## when the request really goes out (after the popup)
func _requestGunTransition(gun_id: int, modeId: int, toast: String) -> bool:
	var room := RoomScene.instance
	var g := room.myGun
	var curModeId := maxi(g._superModeId, RoomConstants.GunModeId.NORMAL)
	if gun_id == g.gunId and modeId == curModeId:
		return false
	if g.haveBuff():
		if modeId != curModeId:
			if room.guiSkillItemList:
				room.guiSkillItemList.turnOffAllAutoUse()
			_toastSuperMode(Localization.text("TXT_SUPERMODE_IN_SKILL"))
		return false
	var target := {"gunId": gun_id, "modeId": modeId, "toast": toast}
	if (curModeId >= 1 or modeId >= 1) and room.guiSkillItemList and not room.guiSkillItemList.canChangSuperMode():
		# wait for the server to turn the items off (INGAME_INACTIVE_ALL_ITEM), then send
		showSuperModeChangeConfirmPopup(func(): _pendingGunTransition = target)
		return true
	_sendGunTransition(target)
	return true


func _sendGunTransition(target: Dictionary) -> void:
	var room := RoomScene.instance
	if room == null or room.myGun == null:
		return
	if target["toast"] != "":
		_toastSuperMode(target["toast"])
	_myCurrGunId = target["gunId"]
	# before the HUD gun changes: it compares the current gun with the trial gun (the JS 3dd4314f42 calls it only in
	# requestChangeToGunPower, after changeGun, so leaving the trial gun no longer turned its items' auto use off)
	clearAutoUseForGunTransition(myUserId, getGunPowerByClientID(target["gunId"]) * getSuperModeValue(target["modeId"]))
	# a gun change alone shows on the HUD at once; with a mode change wait for the server, else the HUD shows the
	# new gun times the old mode (a wrong power) meanwhile
	if target["modeId"] == maxi(room.myGun._superModeId, RoomConstants.GunModeId.NORMAL):
		room.changeGun(target["gunId"])
	room.myGun.setShowSelectGun(false)
	requestChangeGun2(getGunPowerByClientID(target["gunId"]), target["modeId"])


func _getSuperModeUnsupportedText(modeId: int, gunPower: int, minGold: float) -> String:
	if minGold == SUPER_MODE_UNAVAILABLE_VALUE:
		return Localization.text("TXT_SUPERMODE_UNSUPPORT_GUN").replace("@mode@", "x" + RoomUtil.numberToStr(getSuperModeValue(modeId))) \
			.replace("@gun@", RoomUtil.numberToStr(gunPower))
	return Localization.text("TXT_SUPERMODE_NOT_ENOUGHT_GOLD").replace("@gold@", RoomUtil.numberToStr(minGold)) \
		.replace("@gun@", RoomUtil.numberToStr(gunPower))


func _toastSuperMode(str_: String) -> void:
	if RoomScene.instance:
		RoomScene.instance.toastNotifyMess(str_, Vector2(RoomUtil.WIN_SIZE.x * 0.5, RoomUtil.WIN_SIZE.y * 0.3), 1.5)


## requestChangeToGunPower(gunPower): one INGAME_CHANGE_GUN request with the gun power x mode value (the reply is
## onIngameChangeGunPower); leaving the free trial gun turns its auto use off first
func requestChangeToGunPower(gunPower: int) -> void:
	var room := RoomScene.instance
	if room and room.myGun:
		clearAutoUseForGunTransition(myUserId, gunPower)
	sendProtobuf(ProtoCmd.INGAME_CHANGE_GUN, Proto.encode("ingame.RequestChangeGun", {"gunPower": gunPower}))


## requestChangeGun2(normalGunPower, gunModeId): the normal gun power x the mode value
func requestChangeGun2(normalGunPower: int, gunModeId: int) -> void:
	requestChangeToGunPower(normalGunPower * getSuperModeValue(gunModeId))


func hideSelectGun() -> void:
	if RoomScene.instance and RoomScene.instance.myGun:
		RoomScene.instance.myGun.setShowSelectGun(false)


func UpdateChangGun(isOpen: bool) -> void:
	if RoomScene.instance:
		RoomScene.instance.UpdateChangGun(isOpen)


## the smallest active gun of the zone (cached like minCurGunChannel)
func getGunMinCurChannel() -> int:
	for g in curGunChannel:
		if g.get("isActive", false):
			return g["gunPower"]
	return 1


## Not checking super mode
func gunIsActive(power: int) -> bool:
	for g in curGunChannel:
		if g["gunPower"] == power:
			return g.get("isActive", false)
	return false


func updateGunByLevel(by_level: Dictionary) -> void:
	gunByLevel = by_level
	updateNextGunPowerUnlock()


# ──────────────────────── Unlocked guns ────────────────────────

var nextGunPowerUnlock := -1
var guiUnlockGun: UnlockGunPopup = null


func _myLevel() -> int:
	return int(LobbyModule.getInstance().getMyUserInfo().get("level", 0))


## the cheapest gun my level does not open yet (-1 = none)
func updateNextGunPowerUnlock() -> void:
	var lv := _myLevel()
	nextGunPowerUnlock = -1
	for power in gunByLevel:
		if lv < gunByLevel[power] and (nextGunPowerUnlock == -1 or nextGunPowerUnlock > int(power)):
			nextGunPowerUnlock = int(power)


func hasGunLock() -> bool:
	return nextGunPowerUnlock > 0


func getNextGunPowerUnlock() -> int:
	return nextGunPowerUnlock


func getNextGunLevelUnlock() -> int:
	return getLevelForGun(nextGunPowerUnlock)


func getListGunPowerLock() -> Array:
	var lv := _myLevel()
	var out := []
	for power in gunByLevel:
		if lv < gunByLevel[power]:
			out.append(int(power))
	return out


## checkUnlockGun(newLevel): the guns this level opens (from the next locked one up) -> UnlockGunPopup
func checkUnlockGun(newLevel: int) -> void:
	if not hasGunLock():
		return
	var nextPower := getNextGunPowerUnlock()
	var guns := []
	for power in gunByLevel:
		if gunByLevel[power] <= newLevel and int(power) >= nextPower:
			guns.append(int(power))
	if newLevel >= getNextGunLevelUnlock() and not guns.is_empty():
		if is_instance_valid(guiUnlockGun):
			guiUnlockGun.queue_free()
		guiUnlockGun = null
		var room := RoomScene.instance
		if room and room.myGun:
			guiUnlockGun = UnlockGunPopup.new()
			guiUnlockGun.z_index = RoomScene.Z_POPUP  # addChild(guiUnlockGun, zOrderPopup): over the boards
			room.add_child(guiUnlockGun)
			guiUnlockGun.setGunPowers(guns)
			guiUnlockGun.show_(room.myGun)
		updateNextGunPowerUnlock()


## the guns locked when a payment went through (ShopModule pay success: setSaveUnlockGunPowers(getListGunPowerLock()));
## as in JS the gun levels are cleared then (CONSTANTS sends them again) and the list pops on every room entry
var saveUnlockGunPowers: Array = []


func setSaveUnlockGunPowers(powers: Array) -> void:
	saveUnlockGunPowers = powers
	gunByLevel = {}


func getSaveUnlockGunPowers() -> Array:
	return saveUnlockGunPowers


## popupUnlockGuns(gunPowers): UnlockGunPopup over my seat
func popupUnlockGuns(gunPowers: Array) -> void:
	var room := RoomScene.instance
	if room == null or room.myGun == null:
		return
	if is_instance_valid(guiUnlockGun):
		guiUnlockGun.queue_free()
	guiUnlockGun = UnlockGunPopup.new()
	guiUnlockGun.name = "guiUnlockGun"
	guiUnlockGun.z_index = RoomScene.layerZ(1)  # addChild(guiUnlockGun, 1)
	room.add_child(guiUnlockGun)
	guiUnlockGun.setGunPowers(gunPowers)
	guiUnlockGun.show_(room.myGun)


func checkGunByLevel(gunPower: int, userLevel: int) -> bool:
	if gunByLevel.has(gunPower) and gunByLevel[gunPower]:
		return gunByLevel[gunPower] <= userLevel
	return true


func getLevelForGun(gunPower: int) -> int:
	return gunByLevel.get(gunPower, 0)


## image index of the gun (position in the full gun list + 1)
func getGunIdImage(power: int) -> int:
	for i in gunList.size():
		if gunList[i]["gunPower"] == power:
			return i + 1
	return 1


## getGunClientID / gunPowerToGunId
func getGunClientID(power: int) -> int:
	for i in gunList.size():
		if gunList[i]["gunPower"] == power:
			return i
	return 0


func getGunPowerByClientID(id: int) -> int:
	if id >= 0 and id < gunList.size():
		return gunList[id]["gunPower"]
	return 1  # the JS default


func getGunIdByClientID(id: int) -> int:
	if id >= 0 and id < gunList.size():
		return gunList[id]["gunID"]
	return 1


# ──────────────────────── Items in the room ────────────────────────

## the item amount a defrost takes = the freeze level (INGAME_SKILL FREEZE extendVar1)
var itemFreezeAmount := 1


## getMyNumItemPerUse(itemId): 1, defrost = freeze amount
func getMyNumItemPerUse(itemId: int) -> int:
	if RoomScene.instance == null:
		return 1
	if itemId == ItemConstants.ITEM_ID.DEFROST:
		return itemFreezeAmount
	var g := RoomScene.instance.myGun
	if g and g._superModeId > 0:
		# VIP SUPER_MODE_BOOSTER, skins with BONUS_USE_ITEM_SUPER_MODE and the BUFF_ITEM_COST buff take a % off, up to MAX_DECREASE_ITEM_PERCENT
		var buff := VipData.getInstance().getVipBenefitBonusValue(VipConstants.BENEFIT_SUPER_MODE_BOOSTER) + ItemsManager.getInstance().getItemsBuffWithAttributeType(ItemConstants.ATTRIBUTE_TYPE.BONUS_USE_ITEM_SUPER_MODE)
		var costBuff := FreemodeData.getInstance().getBuffInfo(ItemConstants.ITEM_ID.BUFF_ITEM_COST)
		if costBuff:
			buff += costBuff.getEffect1()
		var amount := getSuperModeItemPerUse(itemId, g._superModeId, getGunPowerByClientID(g.gunId))
		var maxPercent := float(LobbyModule.getInstance()._data.get("MAX_DECREASE_ITEM_PERCENT", -1))
		if maxPercent > 0 and buff > maxPercent:
			buff = maxPercent
		return maxi(roundi(amount * (100 - buff) / 100.0), 1)
	return 1


func cmdSendIngameUseItem(userId: int, itemId: int, source: int = 0) -> void:
	var I := ItemConstants.ITEM_ID
	if userId < 0 and itemId in [I.CASH, I.BRICK, I.SHIT, I.LIXI]:  # a bot with a tracker / speed up dodges it
		var bot := BotFreemodeManager.getInstance().getBotById(userId)
		if bot and bot.isBlockedFromReceivingItem(itemId):
			NotificationLayer.getInstance().notifyBot(Localization.text("txt_not_use_item_ingame"))
			return
	var cmd := RoomPackets.CmdSendIngameUseItem.new()
	cmd.userId = userId
	cmd.itemId = itemId
	cmd.source = source
	sendPacket(cmd)


func cmdSendIngameOpenBomb(itemId: int, source: int = 0) -> void:
	var cmd := RoomPackets.CmdSendIngameOpenBomb.new()
	cmd.itemId = itemId
	cmd.source = source
	sendPacket(cmd)
	if RoomScene.instance:
		RoomScene.instance.guiSkillItemList.blockAllSkillBomb(false)


func updateBuffItemAfterUsed(itemId: int) -> void:
	if RoomScene.instance:
		RoomScene.instance.updateItemSkillAfterUsed(itemId)


## cmdReceiveIngameUseItem: the item starts (activeItem) or a notice explains why not; auto use retries buffs
## interact items -> receiveUsingReactItem; refusals -> notifyBot
func cmdReceiveIngameUseItem(cmd: RoomPackets.CmdReceiveIngameUseItem) -> void:
	var room := RoomScene.instance
	if room == null:
		return
	var ID := ItemConstants.ITEM_ID
	var R := RoomPackets.USE_ITEM
	var isMe := cmd.userId == myUserId
	match cmd.result:
		R.SUCCESS:
			if ItemsManager.getInstance().checkItemCategory(cmd.itemId, ItemConstants.CATEGORY.INTERACT):
				room.receiveUsingReactItem(cmd.itemId, cmd.userId, cmd.toUserId, cmd.money, cmd.toMoney, cmd.stunToSecond,
					cmd.giftsSenderReceive, cmd.giftsReceiverReceive)
			elif cmd.itemId in [ID.BUFF_25, ID.BUFF_50, ID.BUFF_100, ID.SPEED_UP, ID.TRACKER, ID.X2EXP, ID.FREEZE, ID.ANTI_BOMB, ID.SUMMON_BOSS]:
				room.activeItem(cmd.userId, cmd.itemId)
		R.FAIL_LIMIT:
			if isMe:
				var str_ := Localization.text("notice_limit_item")
				if cmd.itemId == ID.FREEZE or cmd.itemId == ID.DEFROST:
					var config := ItemsManager.getInstance().getItemConfig(cmd.itemId)
					var buff := str(int(MemberShipData.getInstance().getCurrentBenefitBuff2(ProtoEnum.membership.CardBenefit.Freeze)))
					str_ = Localization.text("txt_limit_item_membership") \
						.replace("{2}", "<font color=#FCCE00> " + (config.getName() if config else "") + "</font>") \
						.replace("{1}", "<font color=#FCCE00> " + buff + "</font>")
					NotificationLayer.getInstance().notifyBotWithHtmlText(str_)  # SystemModule.notifyBotWithHtmlText
				elif cmd.itemId == ID.SUMMON_BOSS:  # per day limit, the Event16 theme's fish
					str_ = Localization.text("notice_limit_summon_boss").replace("@num@", str(EffectSummonBoss.getLimitPerDay())) 						.replace("@fishName@", Event16Manager.getInstance().getConfig().getFishName()) 						.replace("@item@", Localization.text("item_%d_name" % cmd.itemId))
				else:
					str_ = str_.replace("@item@", Localization.text("item_%d_name" % cmd.itemId))
				if cmd.itemId != ID.FREEZE and cmd.itemId != ID.DEFROST:
					NotificationLayer.getInstance().notifyBot(str_)
		R.FAIL_BLOCKED:
			if isMe:
				NotificationLayer.getInstance().notifyBot(Localization.text("txt_not_use_item_ingame"))
		R.SUMMON_BOSS_BLOCK:
			if isMe:
				var jackpotAlive: bool = room._jackpot != null and is_instance_valid(room._jackpot)
				NotificationLayer.getInstance().notifyBot(Localization.text("notice_summon_boss_lock" if jackpotAlive else "notice_summon_boss_lock_1"))
		_:
			if isMe:
				NotificationLayer.getInstance().notifyBot(Localization.text("notice_use_item_fail"))
	if isMe and cmd.result == R.FAIL_NO_ITEM:
		LobbyModule.getInstance().sendUpdateInventory()  # the bar had more than the server: its list resyncs the bar
	if cmd.result != R.SUCCESS and room.guiSkillItemList:
		var skill: ButtonItemSkill = room.guiSkillItemList.getSkillById(cmd.itemId)
		if skill and skill.isAutoUse and not skill.isUsing():
			if skill.getItemID() == ID.DEFROST:
				skill.enableAutoUse(false)
			elif ItemsManager.getInstance().checkFreemodeBuffItem(skill.getItemID()):
				skill.delayToUseItem(0.4, true)


func cmdSendIngameBombExplode(itemId: int, hordeIdList: Array) -> void:
	var cmd := RoomPackets.CmdSendIngameBombExplode.new()
	cmd.itemId = itemId
	cmd.hordeIdList = hordeIdList.duplicate()
	sendPacket(cmd)


## cmdReceiveIngameOpenBomb: the bomb flies (everyone sees it); my item count goes down; refusals re-enable the bombs
func cmdReceiveIngameOpenBomb(cmd: RoomPackets.CmdReceiveIngameOpenBomb) -> void:
	var room := RoomScene.instance
	if room == null or cmd.getError() != 0:
		return
	var R := RoomPackets.USE_ITEM
	var isMe := cmd.userId == myUserId
	match cmd.result:
		R.SUCCESS, R.SUCCESS_3:
			room.OpenEffectBomb(cmd.userId, cmd.itemId)
			if isMe:
				room.updateItemSkillAfterUsed(cmd.itemId)
		R.FAIL_NO_ITEM:
			if isMe:
				PopupManager.showPopupInform("notice_use_item_fail_no_item")
				room.updateItemSkillAfterUsed(cmd.itemId)
				room.guiSkillItemList.blockAllSkillBomb(true)
				LobbyModule.getInstance().sendUpdateInventory()  # the server's count back to the bar (syncItemsFromInventory)
		R.FAIL_BLOCKED:
			if isMe:
				PopupManager.showPopupInform("notice_use_item_fail_blocked")
				room.guiSkillItemList.blockAllSkillBomb(true)
		_:
			if isMe:
				PopupManager.showPopupInform("notice_use_item_fail")
				room.guiSkillItemList.blockAllSkillBomb(true)


## cmdReceiveIngameBombExplode: fish die (SUCCESS) or anti-bomb shields block it (SUCCESS_3)
func cmdReceiveIngameBombExplode(cmd: RoomPackets.CmdReceiveIngameBombExplode) -> void:
	var room := RoomScene.instance
	if room == null or cmd.getError() != 0:
		return
	var R := RoomPackets.USE_ITEM
	var isMe := cmd.userId == myUserId
	match cmd.result:
		R.SUCCESS:
			room.receiveBombExplodeMsg(cmd.userId, cmd.deadFishList, cmd.exp)
		R.SUCCESS_3:
			room.onReceiveBombExploreBlocked(cmd.userId)
		R.FAIL_NO_ITEM:
			if isMe:
				PopupManager.showPopupInform("notice_use_item_fail_no_item")
				room.guiSkillItemList.blockAllSkillBomb(true)
		R.FAIL_TIME_OUT:
			if isMe:
				PopupManager.showPopupInform("notice_use_item_fail_timeout")
				room.guiSkillItemList.blockAllSkillBomb(true)
		_:
			if isMe:
				PopupManager.showPopupInform("notice_use_item_fail")
				room.guiSkillItemList.blockAllSkillBomb(true)


# ──────────────────────── Level up ────────────────────────

var guiLevelUp: GuiLevelUp = null


## cmdReceiveIngameLevelUp: my level-up badge (+ level on my seat), others' seat level
## checkUnlockGun (UnlockGunPopup); checkUnlockFeature: the next feature icon opens on the level up
func cmdReceiveIngameLevelUp(cmd: RoomPackets.CmdReceiveIngameLevelUp) -> void:
	var room := RoomScene.instance
	if room == null or cmd.getError() != 0 or not cmd.isIngame:
		return
	if cmd.userId == myUserId:
		LobbyModule.getInstance().myUserInfo["level"] = cmd.newLevel  # game.userData.setLevel
		showGuiLevelUp(cmd.newLevel)
		checkUnlockGun(cmd.newLevel)
	else:
		room.setLevelUpByUserId(cmd.userId, cmd.newLevel)


func showGuiLevelUp(newLevel: int) -> void:
	var room := RoomScene.instance
	if room == null:
		return
	if guiLevelUp == null or not is_instance_valid(guiLevelUp):
		guiLevelUp = GuiLevelUp.new()
	checkUnlockFeature()
	var pos := RoomUtil.WIN_SIZE * 0.5
	if room.myGun:
		room.myGun.setLevel(newLevel)
		pos = RoomUtil.convertPosForMyView(RoomUtil.getPosLevelUp(room.myGun._chair), room.myRotation)
	guiLevelUp.z_index = RoomScene.layerZ(0)  # GuiLevelUp.showGui: getCurrScreen().addChild(this, 0)
	guiLevelUp.showGui(room, pos, newLevel)


func hideGuiLevelUp() -> void:
	if guiLevelUp and is_instance_valid(guiLevelUp):
		guiLevelUp.hideGui()


## onIngameEquiments: what each seat wears (kept per user; the room applies it)
var equipments: Dictionary = {}  # userId -> [itemId]


func onIngameEquiments(cmd: RoomPackets.IngameEquipmentsResponse) -> void:
	for ue in cmd.UserEquip:
		equipments[ue["userID"]] = ue["listItem"]
		if RoomScene.instance:
			RoomScene.instance.equipments(ue["userID"], ue["listItem"])


# ──────────────────────── Super mode (gun modes) ────────────────────────

## RoomConstants SuperModeClientConfig (used before SUPER_MODE_INFO arrives)
const SUPER_MODE_UNAVAILABLE_VALUE := 2e15
const SUPER_MODE_MIN_GOLD_REQUIRED := 2e6
const SUPER_MODE_MIN_GUN_POWER := 200

var listSuperMode: Array = []  # zone info modeList: mode values (negative = locked)
var superModeConfig = null  # {items: [itemId], configs: [{goldMin, modesUnlocked, gunUnlocked, gunMin, itemNeed}]}
var superModeUseRate: Dictionary = {}  # itemId -> rate
## the gun / mode change waiting for the server to turn the items off, after the super mode popup was confirmed
## {gunId, modeId, toast}
var _pendingGunTransition = null


## RoomUtil.gunPowerToGunInfo(gunPower): the first super mode whose value brings the power under 10000 ->
## {gunId, gunModeId, gunModeValue, normalizeGunPower}
func gunPowerToGunInfo(gunPower: int) -> Dictionary:
	var modeId := 0
	var modeValue := 1
	var normalized := float(gunPower)
	for i in listSuperMode.size():
		var mode := absi(int(listSuperMode[i]))
		if mode == 0:
			continue
		normalized = float(gunPower) / mode
		if normalized <= 10000:
			modeId = i
			modeValue = mode
			break
	return {"gunId": getGunClientID(int(normalized)), "gunModeId": modeId, "gunModeValue": modeValue,
		"normalizeGunPower": normalized}


func getListSuperMode() -> Array:
	return listSuperMode


func getSuperModeValue(id: int) -> int:
	if id >= 0 and id < listSuperMode.size():
		return absi(listSuperMode[id])
	return 1


func isSuperModeAvailable() -> bool:
	return SystemModule.isOn("FREEMODE_SUPERMODE") and not listSuperMode.is_empty() \
		and getSuperModeMinGold() <= LobbyModule.getInstance().getMyUserInfo().get("gold", 0)


func hasSuperModeConfig(itemId: int) -> bool:
	return superModeConfig != null and superModeConfig["items"].has(itemId)


func getSuperModeItemPerUse(itemId: int, superModeId: int, gunValue: int) -> int:
	if not hasSuperModeConfig(itemId):
		return 1
	var rate: float = superModeUseRate.get(itemId, 1.0)
	for c in superModeConfig["configs"]:
		if c["gunUnlocked"] == gunValue and c["modesUnlocked"] == superModeId:
			return int(c["itemNeed"] * rate)
	return 1


## getSuperModeMinGunPower: the gun of the first config (SuperModeClientConfig.MIN_GUN_POWER before SUPER_MODE_INFO)
func getSuperModeMinGunPower() -> int:
	if superModeConfig == null or superModeConfig["configs"].is_empty():
		return SUPER_MODE_MIN_GUN_POWER
	return int(superModeConfig["configs"][0]["gunUnlocked"])


func showGuiSuperModeTut() -> void:
	GuiSuperModeTutorial.showGui()


## getSuperModeMinGold(gunValue, mode): the gold a mode needs with that gun (first config without a gun)
func getSuperModeMinGold(gunValue: int = -1, mode: int = -1) -> float:
	if superModeConfig == null:
		return SUPER_MODE_MIN_GOLD_REQUIRED
	var configs: Array = superModeConfig["configs"]
	if gunValue < 0:
		return configs[0]["goldMin"] if not configs.is_empty() else SUPER_MODE_MIN_GOLD_REQUIRED
	for c in configs:
		if c["gunUnlocked"] == gunValue and c["modesUnlocked"] == mode:
			return c["goldMin"]
	return SUPER_MODE_UNAVAILABLE_VALUE


func getSuperModeGunInvalid(curGold: float, modeId: int) -> int:
	if superModeConfig == null:
		return SUPER_MODE_MIN_GUN_POWER
	var configs: Array = superModeConfig["configs"]
	for i in range(configs.size() - 1, -1, -1):
		if modeId == configs[i]["modesUnlocked"] and configs[i]["goldMin"] <= curGold:
			return configs[i]["gunUnlocked"]
	return -1


func superModeInfoResponse(cmd: RoomPackets.SuperModeInfoResponse) -> void:
	superModeConfig = {"items": cmd.items, "configs": cmd.configs}
	superModeUseRate = cmd.useRate


func gunPowerToGunId(power: int) -> int:
	for i in gunList.size():
		if gunList[i]["gunPower"] == power:
			return i
	return 0


func getGunMaxCurChannel() -> int:
	var m := 1
	for i in range(curGunChannel.size() - 1, -1, -1):
		if curGunChannel[i].get("isActive", true):
			m = curGunChannel[i]["gunPower"]
			break
	return m


func playEffectChangMode(value: int, pos: Vector2) -> void:
	var room := RoomScene.instance
	if room and room.myGun:
		room.myGun.effectChangMode(value, pos)


func onSuperModeChangeResponse(cmd: RoomPackets.CmdReceiveSuperModeChange) -> void:
	var room := RoomScene.instance
	if room == null:
		return
	room.ReceiveSuperModeChange(cmd.userID, cmd.gunMode)


## INGAME_ACCUMULATION: the gem milestones of the accumulated gold
func onGemMilestoneResponse(cmd: RoomPackets.GemMilestoneInfoResponse) -> void:
	if cmd.getError() != 0:
		return
	FreemodeData.getInstance().setMilestoneScore(cmd.score)
	FreemodeData.getInstance().addMilestone(ItemConstants.ITEM_ID.GEM, cmd.scores)
	if RoomScene.instance:
		RoomScene.instance.onGemMilestoneResponse(cmd)


# ──────────────────────── Fish skins (room theme) ────────────────────────

var _fishSkins: Dictionary = {}  # fishType -> skin item id


## INGAME_FISH_THEME: my skin list -> fish type -> skin (items of the FISH_SKIN category)
func onFishSkinThemeResponse(cmd: RoomPackets.IngameFishSkinResponse) -> void:
	clearFishSkin()
	var items := ItemsManager.getInstance()
	for skinId in cmd.getListSkinId(myUserId if myUserId > 0 else LobbyModule.getInstance().getMyUserInfo().get("userId", 0)):
		if items.checkItemCategory(skinId, ItemConstants.CATEGORY.FISH_SKIN):
			var c := items.getItemConfig(skinId)
			if c:
				setFishSkin(c.getFishType(), skinId)


func getFishSkin(fishType: int) -> int:
	return _fishSkins.get(fishType, 0)


func setFishSkin(fishType: int, skinId: int) -> void:
	_fishSkins[fishType] = skinId


func clearFishSkin() -> void:
	_fishSkins.clear()


# ──────────────────────── Megalot boss (MegalotBossModule) ────────────────────────

const MEGALOT_BOSS_INFO_REQUEST_INTERVAL := 1.0
const MEGALOT_BOSS_MAX_REQUEST_CHECK_NULL := 5

var _currentRequestInfoCount := 0
var _pendingMegalotFishData = null  # the fish data kept while the server checks the spawn
var _lastTimeBossInfoRequested := 0.0
var megalotInfoTicking := false  # setInterval(checkAndRequestBossInfoInterval, 1 s) between START and GACHA


func _megalotProto(msg: String, data: PackedByteArray) -> Dictionary:
	return Proto.decode("ingame.megalott." + msg, InPacket.new(data).getFlatBuffer())


func getCurrentMegalotBoss() -> Megalot:
	var room := RoomScene.instance
	if room == null:
		return null
	for f in room.fishManager.liveFish:
		if f is Megalot:
			return f
	return null


func hideMegalotBoss() -> void:
	var boss := getCurrentMegalotBoss()
	if boss:
		boss.disappear(true, boss.queue_free)


func checkMegalotBossAvailable() -> bool:
	var boss := getCurrentMegalotBoss()
	return boss != null and not boss.isDead


func sendGetMegalotBossInfoWhenUserFire() -> void:
	if checkMegalotBossAvailable():
		requestMegalotBossInfo()


## addFishToWave of a MEGALOT: ask the server first, the fish spawns when it says the jelly exists
func sendCheckMegalotSpawnValid(fishData: Dictionary) -> void:
	_pendingMegalotFishData = fishData
	sendProtobuf(ProtoCmd.MEGALOTT_GACHA_CHECK_VALID)


func onMegalotCheckJellyResponse(r: Dictionary) -> void:
	if r.get("hasJelly", false):
		spawnMegalotFish()
	else:
		_pendingMegalotFishData = null


func spawnMegalotFish() -> void:
	if _pendingMegalotFishData == null:
		return
	var fd: Dictionary = _pendingMegalotFishData
	_pendingMegalotFishData = null
	if RoomScene.instance:
		RoomScene.instance.spawnFish(fd)


func checkAndRequestBossInfoInterval() -> void:
	requestMegalotBossInfo()


func onMegalotBossStartResponse(_r: Dictionary) -> void:
	megalotInfoTicking = true
	requestMegalotBossInfo()


## requestMegalotBossInfo: at most one request per interval (every caller, 57ca58ec1f); after 5 unanswered
## requests a boss without gold is gone on the server
func requestMegalotBossInfo() -> void:
	var now := JackpotInfo.now()
	if now - _lastTimeBossInfoRequested < MEGALOT_BOSS_INFO_REQUEST_INTERVAL:
		return
	if _currentRequestInfoCount > MEGALOT_BOSS_MAX_REQUEST_CHECK_NULL:
		var boss := getCurrentMegalotBoss()
		if boss and boss.getTotalGold() <= 0:
			hideMegalotBoss()
			return
	_currentRequestInfoCount += 1
	sendProtobuf(ProtoCmd.MEGALOTT_BOSS_INFO)
	_lastTimeBossInfoRequested = now


## d[k] as a Dictionary ({} when missing or null)
static func _dictOf(d: Dictionary, k: String) -> Dictionary:
	var v = d.get(k)
	return v if v is Dictionary else {}


func onMegalotBossInfoResponse(r: Dictionary) -> void:
	var info: Dictionary = _dictOf(r, "info")
	var boss := getCurrentMegalotBoss()
	if boss:
		boss.setReward(info.get("totalGold", 0))
		boss.onUpdateGold(info)
	_currentRequestInfoCount = 0


## the winner is drawn: the slot machine, then the board of the winner (in this room or another) and my gold
func onMegalotBossGachaResponse(r: Dictionary) -> void:
	# an unset message field decodes as null (no winner): r.get(k, {}) would give null
	var info: Dictionary = _dictOf(r, "info")
	var winner: Dictionary = _dictOf(r, "winner")
	var wuser: Dictionary = _dictOf(winner, "user")
	var winnerId: int = int(wuser.get("userID", -1)) if not wuser.is_empty() else -1
	var reward: float = info.get("totalGold", 0)
	var room := RoomScene.instance
	if room:
		room.onMegalotGacha(winnerId, reward)
	var boss := getCurrentMegalotBoss()
	var hordeId := boss.hordeId if boss else -1
	var done := func():
		var r2 := RoomScene.instance
		if r2 == null:
			return
		if winnerId >= 0:
			var gun := r2.getUserById(winnerId)
			if gun:
				ShareBoardUtils.showShareBoard(r2, gun, RoomConstants.FishType.MEGALOT, reward, -1, hordeId)
			else:
				ShareBoardUtils.showShareBoardOther(r2, winnerId, str(wuser.get("userName", "")), RoomConstants.FishType.MEGALOT,
					reward, -1, hordeId)
		r2.onMegalotGachaDone()
	if winnerId < 0:
		done.call()
		if boss:
			boss.disappear(true, boss.queue_free)
	elif boss:
		boss.onGacha(info, winnerId, done)
	megalotInfoTicking = false


# ──────────────────────── Chat / emo / title ────────────────────────

var guiChat: GuiChat = null
var chatHistory: Array = []  # {userName, text} received while the chat board was never opened


func showGuiChat() -> void:
	var room := RoomScene.instance
	if room == null:
		return
	if guiChat == null or not is_instance_valid(guiChat):  # (freed with a room left without LEAVE_ZONE)
		guiChat = GuiChat.new()
	guiChat.showGui(room)
	room.isShowGuiChat = true


func hideGuiChat() -> void:
	if guiChat == null or not is_instance_valid(guiChat):
		return
	guiChat.hideGui()


func getChatHistory() -> Array:
	return chatHistory


func addChatHistory(userName: String, text: String) -> void:
	chatHistory.append({"userName": userName, "text": text})


## resetNewGame part: a new room has no history
func clearChat() -> void:
	chatHistory = []
	if guiChat:
		guiChat.clearChatHistory()


func cmdSendChatEmo(emo: String) -> void:
	var c := RoomPackets.CmdSendIngameChatEmo.new()
	c.emo = emo
	sendPacket(c)


func cmdSendChatText(text: String) -> void:
	var c := RoomPackets.CmdSendIngameChat.new()
	c.content = text
	sendPacket(c)


func cmdSendShowTitle(id: int, level: int, isCountAction: bool) -> void:
	var c := RoomPackets.CmdSendIngameShowTitle.new()
	c.id = id
	c.level = level
	c.isCountAction = isCountAction
	sendPacket(c)


func cmdReceiveIngameChat(cmd: RoomPackets.CmdReceiveIngameChat) -> void:
	if cmd.getError() != 0:
		return
	if RoomScene.instance:
		RoomScene.instance.showToastChatText(cmd.userId, cmd.content)
	if guiChat:
		guiChat.updateChatHistoryData(cmd.userName, cmd.content)
	else:
		addChatHistory(cmd.userName, cmd.content)


## emo 0..15 = an emoticon, a non-number = a sticker frame name; after an interrupt my own timestamp emo comes
## back: within 1 s the link is fresh (refresh the hordes), else ask again
func cmdReceiveIngameChatEmo(cmd: RoomPackets.CmdReceiveIngameChatEmo) -> void:
	if cmd.getError() != 0 or RoomScene.instance == null:
		return
	var emo := int(cmd.emo) if cmd.emo.is_valid_int() else -1
	if waitingTcpReceive:
		if cmd.userId == myUserId:
			var cur := int(Time.get_unix_time_from_system() * 1000)
			if cur - emo <= 1000:
				stopWaitingReceive()
				removeFishAfterInterrupt()
				cmdSendUpdateHordesAfterInterrupt()
				SystemManager.hideProcessing()
			else:
				removeFishAfterInterrupt()
				cmdSendChatEmo(cmd.emo if emo < 0 else str(cur))
		return
	if emo >= 0 and emo <= 15:
		RoomScene.instance.receiveChatEmo(cmd.userId, emo)
	elif emo < 0:
		RoomScene.instance.receiveChatEmo(cmd.userId, emo, cmd.emo)



## InGameThunderCatSkillRequest: the hordes my caught cat stunned
func cmdSendThunderCatFishAffected(fishIds: Array) -> void:
	var c := RoomPackets.InGameThunderCatSkillRequest.new()
	c.fishIds = fishIds
	sendPacket(c)



# ──────────────────────── Lion / boss boards ────────────────────────

const BOARD_TYPE := {"DRAGON_SUPER": 1, "DRAGON_BIG": 2, "DRAGON_SMALL": 3, "LION": 4, "DRAGON_ANGEL": 5,
	"DRAGON_DEMON": 6, "DRAGON_MECHA": 7, "TURTLE_NORMAL": 8, "TURTLE_SPECIAL_1": 9, "TURTLE_SPECIAL_2": 10, "PEGASUS": 30}


func cmdSendLionAOE(lionHordeId: int, fishIds: Array) -> void:
	var c := RoomPackets.InGameLionAOERequest.new()
	c.hordeId = lionHordeId
	c.fishIds = fishIds
	sendPacket(c)


func cmdSendSkillUpdate(userId: int, skillType: int) -> void:
	var c := RoomPackets.InGameSkillUpdateRequest.new()
	c.userId = userId
	c.type = skillType
	sendPacket(c)


## INGAME_SKILL_UPDATE LION_AOE: the lion board total; the others' seat gold without it
func cmdReceiveSkillUpdate(cmd: RoomPackets.IngameSkillUpdateResponse) -> void:
	var room := RoomScene.instance
	if room == null:
		return
	if cmd.skillType == RoomConstants.BuffId.LION_AOE:
		var user := room.getUserById(cmd.userId)
		var lion := room.getLionActiveByUserId(cmd.userId)
		if lion:
			lion.setReward(cmd.value)
		if user and cmd.userId != myUserId:
			user.setGoldTotal(user.userInfo["gold"] - cmd.value)


## INGAME_BOARD_INFO: the end boards of the lion, the pegasus and the dragons
## dragon boards by board type (with the cached horde id); the board owner gets the server total gold
func onBoardInfoResponse(r: RoomPackets.BoardInfoResponse) -> void:
	var room := RoomScene.instance
	if room == null or r.getError() != 0:
		return
	var gun := room.getUserById(r.userID)
	var board: ShareBoard = null
	var fishType := r.fishID
	match r.boardType:
		BOARD_TYPE.LION:
			board = room.onLionBoardResponse(r.userID, r.reward)
			fishType = RoomConstants.FishType.LION
		BOARD_TYPE.PEGASUS:
			board = ShareBoardUtils.showShareBoard(room, gun, r.fishID, r.reward)
			fishType = RoomConstants.FishType.PEGASUS_WHITE
		_:
			var hordeId := room.consumeShareBoardHordeId(r.userID, RoomConstants.FishType.DRAGON, r.reward)
			board = ShareBoardUtils.showShareBoard(room, gun, RoomConstants.FishType.DRAGON, r.reward, r.boardType, hordeId)
			fishType = RoomConstants.FishType.DRAGON
	if board:
		if r.bonusPercent > 0 and board.has_method("setBonusPercent"):
			board.setBonusPercent(r.bonusPercent, fishType)
		if r.userID == myUserId:
			room.updateGoldFromServer(r.totalGold)



## INGAME_WHEEL_BOSS_MULTIPLE: my turtle -> the wheel; another player's -> its board at once
func onWheelBossMultipleResponse(r: RoomPackets.WheelBossResultResponse) -> void:
	var room := RoomScene.instance
	if room == null or r.getError() != 0:
		return
	Sound.playSoundEffect(SoundEffects.an_rua_vang)
	if r.userID != myUserId:
		var gun := room.getUserById(r.userID)
		var board := ShareBoardUtils.showShareBoard(room, gun, RoomConstants.FishType.WHEEL_BOSS, r.reward, r.boardId)
		if board and board.has_method("setBonusPercent"):
			board.setBonusPercent(r.bonusPercent, RoomConstants.FishType.WHEEL_BOSS)
	else:
		room.showTurtleWheel(r.multiples, r.reward, r.multipleResult, r.boardId, r.bonusPercent)



## INGAME_DRAGON_WHEEL: my element dragon -> the gacha; another player's -> its board
func onWheelDragonMultipleResponse(r: RoomPackets.WheelDragonResultResponse) -> void:
	var room := RoomScene.instance
	if room == null or r.getError() != 0:
		return
	Sound.playSoundEffect(SoundEffects.an_rua_vang)
	if r.userID != myUserId:
		ShareBoardUtils.showShareBoard(room, room.getUserById(r.userID), r.fishId, r.reward, r.boardId)
	else:
		room.showDragonGacha(r)



# ──────────────────────── Interrupt (gc.waiting_tcp_receive) ────────────────────────

var waitingTcpReceive := false


func stopWaitingReceive() -> void:
	waitingTcpReceive = false


## the fish of a long pause are out of date: the server sends the hordes again
func removeFishAfterInterrupt() -> void:
	var room := RoomScene.instance
	if room == null:
		return
	room.fishManager.removeAllTempFishNewWave()
	for f in room.fishManager.resetAllLiveFishToNewGame():
		room.recycleFish(f)  # resetAllLiveFish: fishTypePool.put



# ──────────────────────── Interact popup (guiUseItem) / player profiles ────────────────────────

var guiUseItem: InteractPopup = null
var playersProfile: Dictionary = {}  # userId -> ResponseProfileInfo


func showGuiUseItem(userInfo: Dictionary) -> void:
	if guiUseItem == null or not is_instance_valid(guiUseItem):
		guiUseItem = InteractPopup.new()
		if not _roseInfo.is_empty():
			guiUseItem.updateRoseAmount(_roseInfo["amount"], _roseInfo["at"])
	guiUseItem.show_(userInfo)


func hideGuiUseItem() -> void:
	if guiUseItem and is_instance_valid(guiUseItem):
		guiUseItem.hide_()


func getCurrUserReactId() -> int:
	return guiUseItem.getCurrentUserId() if guiUseItem and is_instance_valid(guiUseItem) else -1


func getPlayerProfile(userId: int) -> Dictionary:
	return playersProfile.get(userId, {})


## RequestProfileInfo(userId, isPermanentSkin = true): sent when a player joins the room
func sendGetPlayerProfile(playerId: int) -> void:
	sendProtobuf(ProtoCmd.INGAME_PROFILE_INFO, Proto.encode("profile.RequestProfileInfo", {"userId": playerId, "isPermanentSkin": true}))


func onPlayerProfileResponse(r: Dictionary) -> void:
	if r.is_empty():
		return
	playersProfile[int(r.get("userId", 0))] = r
	if guiUseItem and is_instance_valid(guiUseItem) and guiUseItem.isShowing() and guiUseItem.getCurrentUserId() == int(r.get("userId", 0)):
		guiUseItem.getProfileTab().setInfo(guiUseItem._currentUserInfo)


# ──────────────────────── Called to another freemode room (InviteFriendToBoardModule) ────────────────────────

var _freeModeRoomInfoBeingCall = null  # InviteFriendToBoardModule.JoinRoomInfo


## the subscriber's screen: only while the room is open
func getLayer():
	return RoomScene.instance


## a friend's call was accepted: leave now, or after my buffs end (onBuffResponse)
func onInvitationToFreemodeAnswerAccept(roomInfo, _guiInvitation = null) -> void:
	if roomInfo == null:
		return
	var room := RoomScene.instance
	if room == null or room.myGun == null:
		return
	_freeModeRoomInfoBeingCall = roomInfo
	if not room.myGun.haveBuffToWaitWhenBeingCallToAnotherRoom():
		checkBeingCallToAnotherFreemodeRoom()


func checkBeingCallToAnotherFreemodeRoom() -> void:
	if _freeModeRoomInfoBeingCall != null:
		sendIngameLeaveZone(true)
		InviteFriendToBoardModule.getInstance().joinRoom(_freeModeRoomInfoBeingCall)
		_freeModeRoomInfoBeingCall = null


# ──────────────────────── Super mode confirm (items in use) ────────────────────────

## showSuperModeChangeConfirmPopup(onConfirm, onCancel): OK turns the items off (INGAME_INACTIVE_ALL_ITEM, the change
## follows the reply); "don't ask again" lasts the day
func showSuperModeChangeConfirmPopup(onConfirm: Callable = Callable(), onCancel: Callable = Callable()) -> void:
	var confirm := func():
		if onConfirm.is_valid():
			onConfirm.call()
		var r := RoomScene.instance
		if r == null:
			return
		r.autoFireAndNotEnoughGold = 0
		if r.guiSkillItemList:
			r.guiSkillItemList.turnOffAllAutoUse()
		sendPacket(RoomPackets.CmdSendInactiveAllItem.new())
	if didSuperModeConfirmPopupDontAskToday():
		confirm.call()
		return
	var popup := SuperModeConfirmPopup.getCurrent()
	var yes := func():
		confirm.call()
		var p := SuperModeConfirmPopup.getCurrent()  # still the popup while its OK callback runs
		if p and p.dontAskAgain:
			markSuperModeConfirmPopupDontAskAgain()
	var no := func():
		if onCancel.is_valid():
			onCancel.call()
		var r := RoomScene.instance
		if r and r.autoFireAndNotEnoughGold == 1:
			r.autoFireAndNotEnoughGold = 2
	# a popup already open (not hiding) takes the newest request
	if popup != null:
		popup.setCallbacks(yes, no)
		return
	popup = SuperModeConfirmPopup.new()
	var message := Localization.text("txt_super_mode_confirm_message").replace("@color@", "#FFA300")
	popup.showGui(message, yes, no)


static func _dontAskKey() -> String:
	return "SUPER_MODE_CONFIRM_DONT_ASK_TODAY_" + Time.get_date_string_from_system()


func markSuperModeConfirmPopupDontAskAgain() -> void:
	UserData.setBoolFromKey(_dontAskKey(), true)


func didSuperModeConfirmPopupDontAskToday() -> bool:
	return UserData.getBoolFromKey(_dontAskKey(), false)



func checkUnlockFeature() -> void:
	if UnlockFeatureData.getInstance().checkFeatureIsUnlocked() and RoomScene.instance:
		RoomScene.instance.runAnimUnlockFeature()


# ──────────────────────── Buff items (PROPHECY_USE_BUFF) ────────────────────────

var _useBuffRequestInfo: Dictionary = {}  # buff id -> {isAutoUse}


func sendUseBuffRequest(itemId: int, isAutoUse: bool) -> void:
	_useBuffRequestInfo[itemId] = {"isAutoUse": isAutoUse}
	sendProtobuf(ProtoCmd.PROPHECY_USE_BUFF, Proto.encode("prophecy.RequestUseBuff", {"itemId": itemId}))


## onUseBuffResponse: the buff (server expiry -> local) is kept in FreemodeData and starts on my widget
func onUseBuffResponse(r: Dictionary) -> void:
	var buffDict: Dictionary = _dictOf(r, "buff").duplicate()
	if int(r.get("result", 0)) == ProtoEnum.prophecy.Result.SUCCESS:
		buffDict["expiredSecond"] = SystemModule.getInstance().serverTime2ClientTime(float(buffDict.get("expiredSecond", 0)))
		var buff := FreemodeData.ItemBuff.parse(buffDict)
		FreemodeData.getInstance().addBuffInfo(buff)
		var info: Dictionary = _useBuffRequestInfo.get(buff.getId(), {})
		if RoomScene.instance:
			RoomScene.instance.useBuffItem(myUserId, buff, info.get("isAutoUse", false))
		EventBus.dispatchCustomEvent(CustomEvent.ITEM_BUFF_TOGGLE_STATE + str(buff.getId()), true)  # the boosted fish outline
	elif RoomScene.instance:
		RoomScene.instance.useBuffItemFail(myUserId, FreemodeData.ItemBuff.parse(buffDict))


func onBuffTimeExpired(itemId: int) -> void:
	FreemodeData.getInstance().removeBuffInfo(itemId)
	if RoomScene.instance:
		RoomScene.instance.onBuffTimeExpired(itemId)
	EventBus.dispatchCustomEvent(CustomEvent.ITEM_BUFF_TOGGLE_STATE + str(itemId), false)


## my free roses from GET_HORDES (kept for the interact popup made later)
var _roseInfo: Dictionary = {}


func guiUsingItemUpdateRoseAmount(roseAmount: int, roseBonusAt: float) -> void:
	_roseInfo = {"amount": roseAmount, "at": roseBonusAt}
	if guiUseItem and is_instance_valid(guiUseItem):
		guiUseItem.updateRoseAmount(roseAmount, roseBonusAt)



## INGAME_KICK_ROOM_VIP(time s): my VIP expires — the VIP buy popup (expire state) and the room closes at that time
func cmdReceiveRoomVipKick(time: int) -> void:
	var room := RoomScene.instance
	if room == null:
		return
	var popup := VipBuyPopup.showPopup()
	if popup:
		popup.setExpireState(time)
	if time > 0:
		room.setLeaveTime(SystemModule.getInstance().serverTime2ClientTime(time))


# ──────────────────────── Free item trial ────────────────────────
# (feat/fix(free-item-trial), a4acbf3d70 .. 02334e38e1) The server offers a gun + free items after entering the room
# (PENDING: FreeItemTrialChoicePopup), SELECT makes it ACTIVE until expireAt; the items of freeItemIds are free while
# I hold the selected gun. The selected gun flies from the popup to my gun HUD and its item to the item bar; the
# server gun change (INGAME_CHANGE_GUN) is held back until the gun icon lands (_freeItemTrialSelectionEffect).

const FREE_ITEM_TRIAL_UPDATED := "FREE_ITEM_TRIAL_UPDATED"

## the last ResponseFreeItemTrial (Dictionary, expireAt in client ms) or null; NONE / EXPIRED are cleared after the
## FREE_ITEM_TRIAL_UPDATED dispatch
var freeItemTrial = null
## {optionIndex, gunPower, itemId, gunWorldPos, isAnimating, gunArrived, itemStarted, pendingGunResponse,
## itemStartDelay} or null
var _freeItemTrialSelectionEffect = null


## Date.now()
static func nowMs() -> float:
	return Time.get_unix_time_from_system() * 1000.0


## game.isMe(userId)
func _isMe(userId: int) -> bool:
	return userId == myUserId


## onIngameChangeGunPower(response): held back while the selected trial gun still flies to the HUD
func onIngameChangeGunPower(response: Dictionary) -> void:
	if _shouldDeferFreeItemTrialGunChange(response):
		_freeItemTrialSelectionEffect["pendingGunResponse"] = response
		return
	_applyIngameChangeGunPower(response, func(): _tryStartFreeItemTrialItemEffect(response))


## the server sets the gun + mode (power x mode value)
func _applyIngameChangeGunPower(response: Dictionary, onSuperModeEffectFinished: Callable = Callable()) -> void:
	var userId := int(response.get("userId", 0))
	var gunPower := int(response.get("gunPower", 0))
	clearAutoUseForGunTransition(userId, gunPower)
	if RoomScene.instance:
		RoomScene.instance.onUserChangeGunPower(userId, gunPower, onSuperModeEffectFinished)


## prepareFreeItemTrialSelectionEffect(data): {optionIndex, gunPower, itemId, gunWorldPos (Cocos world)}
func prepareFreeItemTrialSelectionEffect(data: Dictionary) -> void:
	_freeItemTrialSelectionEffect = {
		"optionIndex": data.get("optionIndex", 0),
		"gunPower": int(data.get("gunPower", 0)),
		"itemId": int(data.get("itemId", 0)),
		"gunWorldPos": data.get("gunWorldPos", Vector2.ZERO),
		"isAnimating": false,
		"gunArrived": false,
		"itemStarted": false,
		"pendingGunResponse": null,
		"itemStartDelay": 0.0,
	}


func cancelFreeItemTrialSelectionEffect() -> void:
	_freeItemTrialSelectionEffect = null


## the trial lives in the current room only: a new RoomScene never resumes it
func clearFreeItemTrialRuntime() -> void:
	cancelFreeItemTrialSelectionEffect()
	freeItemTrial = null


## the held gun change is always applied when the effect is dropped, so the normal gun sync is not lost
func _releaseFreeItemTrialSelectionEffect() -> void:
	var effect = _freeItemTrialSelectionEffect
	_freeItemTrialSelectionEffect = null
	if effect and effect["pendingGunResponse"] != null and RoomScene.instance:
		_applyIngameChangeGunPower(effect["pendingGunResponse"])


## only my reply with the selected gun is held (until the gun icon lands); other gun changes apply at once
func _shouldDeferFreeItemTrialGunChange(response: Dictionary) -> bool:
	var effect = _freeItemTrialSelectionEffect
	return effect != null and not effect["gunArrived"] and _isMe(int(response.get("userId", 0))) \
		and int(response.get("gunPower", 0)) == effect["gunPower"]


func _startFreeItemTrialSelectionEffect() -> void:
	var effect = _freeItemTrialSelectionEffect
	var room := RoomScene.instance
	if effect == null or effect["isAnimating"]:
		return
	if room == null:
		_freeItemTrialSelectionEffect = null
		return
	if room.guiSkillItemList:
		room.guiSkillItemList.beginFreeItemTrialReveal(freeItemTrial.get("freeItemIds", []) if freeItemTrial else [])
	effect["isAnimating"] = room.playFreeItemTrialGunEffect(effect, _onFreeItemTrialGunEffectFinished)
	if not effect["isAnimating"]:
		if room.guiSkillItemList:
			room.guiSkillItemList.completeFreeItemTrialReveal(effect["itemId"], false)
		_releaseFreeItemTrialSelectionEffect()


## the gun icon landed: the real gun now; after its super mode effect (if any) the item flies
func _onFreeItemTrialGunEffectFinished() -> void:
	var effect = _freeItemTrialSelectionEffect
	if effect == null:
		return
	effect["gunArrived"] = true
	if effect["pendingGunResponse"] != null:
		var response: Dictionary = effect["pendingGunResponse"]
		effect["pendingGunResponse"] = null
		_applyIngameChangeGunPower(response, func(): _tryStartFreeItemTrialItemEffect(response))


## response: the gun change that finished (null = none)
func _tryStartFreeItemTrialItemEffect(response = null) -> void:
	var effect = _freeItemTrialSelectionEffect
	if effect == null or not effect["gunArrived"] or effect["itemStarted"]:
		return
	if response != null and (not _isMe(int(response.get("userId", 0)))
			or int(response.get("gunPower", 0)) != effect["gunPower"]):
		return
	# a short beat for the gun / super mode HUD before the item bar
	effect["itemStartDelay"] = 0.25
	effect["itemStarted"] = true
	var room := RoomScene.instance
	var onFinish := func():
		if is_same(_freeItemTrialSelectionEffect, effect):
			_freeItemTrialSelectionEffect = null
	if room == null or not room.playFreeItemTrialItemEffect(effect, onFinish):
		if room and room.guiSkillItemList:
			room.guiSkillItemList.completeFreeItemTrialReveal(effect["itemId"], false)
		_freeItemTrialSelectionEffect = null


## leaving the active trial gun turns off the auto use of its free items (a normal -> normal change afterwards keeps
## the normal items' cooldown and auto use)
func clearAutoUseForGunTransition(userId: int, nextGunPower: int) -> void:
	var room := RoomScene.instance
	var trial = freeItemTrial
	if room == null or room.myGun == null or room.guiSkillItemList == null or not _isMe(userId):
		return
	var selectedGunPower: int = int(trial.get("selectedGunPower", 0)) if trial else 0
	var currentPower := room.myGun.getPower()
	var isChangingAwayFromActiveTrial: bool = trial != null \
		and int(trial.get("state", 0)) == ProtoEnum.ingame.FreeItemTrialState.FREE_ITEM_TRIAL_STATE_ACTIVE \
		and currentPower == selectedGunPower and nextGunPower != selectedGunPower
	if isChangingAwayFromActiveTrial:
		room.guiSkillItemList.turnOffConfiguredTrialItemAutoUse()


## requestFreeItemTrial(action, optionIndex): ProtoEnum.ingame.FreeItemTrialAction
func requestFreeItemTrial(action: int, optionIndex: int = 0) -> void:
	sendProtobuf(ProtoCmd.INGAME_FREE_ITEM_TRIAL, Proto.encode("ingame.RequestFreeItemTrial",
		{"action": action, "optionIndex": optionIndex}))


## the server response is the only source of the state (the client never extends ACTIVE / PENDING itself);
## expireAt (server epoch ms) becomes client ms once here, so every Date.now() comparison holds with a skewed clock
func onFreeItemTrialResponse(response: Dictionary) -> void:
	var expireAt := float(response.get("expireAt", 0))
	if expireAt > 0:
		response["expireAt"] = expireAt - SystemModule.getInstance().getTimeServer() + nowMs()
	freeItemTrial = response
	var state := int(response.get("state", 0))
	if state == ProtoEnum.ingame.FreeItemTrialState.FREE_ITEM_TRIAL_STATE_ACTIVE and _freeItemTrialSelectionEffect \
			and int(response.get("selectedGunPower", 0)) == _freeItemTrialSelectionEffect["gunPower"]:
		_startFreeItemTrialSelectionEffect()
	elif _freeItemTrialSelectionEffect:
		# SELECT did not become ACTIVE or the server picked another gun: the held gun change goes on normally
		_releaseFreeItemTrialSelectionEffect()
	EventBus.dispatchCustomEvent(FREE_ITEM_TRIAL_UPDATED, response)
	# kept during the dispatch so the popups / HUD clean up with the right state, then NONE / EXPIRED are dropped
	if state == ProtoEnum.ingame.FreeItemTrialState.FREE_ITEM_TRIAL_STATE_EXPIRED \
			or state == ProtoEnum.ingame.FreeItemTrialState.FREE_ITEM_TRIAL_STATE_NONE:
		freeItemTrial = null
