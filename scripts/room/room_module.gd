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


static func getInstance() -> RoomModule:
	if _inst == null:
		_inst = RoomModule.new()
	return _inst


## FreemodeData.clearOnLogin
func onDisconnect() -> void:
	sessionCount = 0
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
				callDelegates(&"onUserChangeGun", gc)
			return true
		PacketId.INGAME_JOIN_ZONE:
			callDelegates(&"onJoinZone", RoomPackets.CmdReceiveIngameJoinZone.new(data))
			return true
		PacketId.INGAME_LEAVE_ZONE:
			var lz := RoomPackets.CmdReceiveIngameLeaveZone.new(data)
			if lz.getError() == 0 and lz.type == lz.LEAVE_MSG_TO_ME:
				clearFishSkin()
			callDelegates(&"onLeaveZone", lz)
			return true
		PacketId.INGAME_GET_HORDES:
			callDelegates(&"onHordes", RoomPackets.CmdReceiveIngameGetHordes.new(data))
			return true
		PacketId.INGAME_OPEN_FIRE:
			callDelegates(&"onOpenFire", RoomPackets.CmdReceiveIngameOpenFire.new(data))
			return true
		PacketId.INGAME_SKILL:
			onBuffResponse(RoomPackets.CmdReceiveIngameSkill.new(data))
			return true
		ProtoCmd.INGAME_FIRE:
			onResponseFire(data)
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
## TODO(GĐ2): summon boss, lion, pegasus board info (onHideBuffGoldBoard), being called to another room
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
		B.FREEZE:
			if cmd.isActive:
				if not isMe:
					room.activeItem(cmd.userId, ID.FREEZE)
				room.guiSkillItemList.blockItem(ID.SUMMON_BOSS, false)
				itemFreezeAmount = cmd.extendVar1
			else:
				room.deactiveItem(cmd.userId, ID.FREEZE)
				room.guiSkillItemList.blockItem(ID.FREEZE, true)
				room.guiSkillItemList.blockItem(ID.SUMMON_BOSS, true)  # ItemSummonBoss.checkCanUse (TODO: per-wave count)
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
			room.playEffectTakeBuffGold()


## checkGoToFreemode: from a non-room screen, join the normal room when the user still has gold
## TODO(GĐ3): DailyModule.showGuiNotEnoughGoldInGame when out of gold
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
	var request := RoomPackets.CmdSendJoinRoom.new()
	request.roomType = roomType
	sendPacket(request)
	SystemManager.showProcessing()  # IndicatorLayer.show()


func sendIngameJoinZone(zone_id: int) -> void:
	sendPacket(RoomPackets.CmdSendIngameJoinZone.new(zone_id))


func sendIngameLeaveZone() -> void:
	sendPacket(RoomPackets.CmdSendIngameLeaveZone.new())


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
	if cmd.result == RETURN_CODE_SUCCESS:
		zoneID = cmd.zoneID
		zoneType = cmd.zoneType
		JackpotInfo.getInstance().setInterval(cmd.jackpotInterval)
		JackpotInfo.getInstance().setSkin(JackpotInfo.getJackpotSkin(cmd.zoneType))
		MapSagaModule.getInstance().activeMap(cmd.zoneType)
		sessionCount += 1
		# JS: view the room screen of the zone type, send join zone once it is loaded
		var screenId := MapSagaUtils.getScreenIdByRoomType(cmd.zoneType)
		if ScreenMgr.hasScreen(screenId) and not ScreenMgr.isInFreemodeScreen():
			ScreenMgr.viewScreenById(screenId, func(): sendIngameJoinZone(cmd.zoneID))
		else:
			sendIngameJoinZone(cmd.zoneID)  # standalone room POC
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


func cmdReceiveIngameZoneInfoNew(cmd: RoomPackets.CmdReceiveIngameZoneInfoNew) -> void:
	updateCurGunChannel(cmd.gunList)
	listSuperMode = cmd.modeList
	callDelegates(&"onZoneInfo", cmd)
	var me := {}
	for u in cmd.userList:
		if u["userId"] == myUserId:
			me = u
	if not me.is_empty():
		autoChooseGun(cmd.FREEMODE_FIRST_GUN_CHANGE, me["gold"])
	if RoomScene.instance:
		RoomScene.instance.initGunItemList(cmd.gunList, cmd.modeList)


# ──────────────────────── Guns ────────────────────────

var myUserId := 0


func updateGunList(list: Array) -> void:
	gunList = list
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
func autoChooseGun(first_gun_change: int, gold: float) -> void:
	if curGunChannel.is_empty():
		return
	var gun_power: int = curGunChannel[0]["gunPower"]
	var gun_id := getGunClientID(gun_power)
	var default_power := gold / first_gun_change
	for j in range(curGunChannel.size() - 1, -1, -1):
		if default_power > curGunChannel[j]["gunPower"]:
			gun_id = getGunClientID(curGunChannel[j]["gunPower"])
			break
	doChangeGun(gun_id)


## doChangeGun(gunId): my gun changes at once, the server confirms with INGAME_GUN_CHANGE
## TODO(GĐ2): buff / super mode checks (haveBuff, canChangSuperMode, getSuperModeMinGold)
func doChangeGun(gun_id: int) -> bool:
	var room := RoomScene.instance
	if room:
		_myCurrGunId = gun_id
		room.changeGun(gun_id)
		if room.myGun:
			room.myGun.setShowSelectGun(false)
	cmdSendIngameChangeGun(getGunIdByClientID(gun_id))
	return true


func cmdSendIngameChangeGun(gunId: int) -> void:
	var cmd := RoomPackets.CmdSendIngameChangeGun.new()
	cmd.gunId = gunId
	sendPacket(cmd)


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
		# TODO(GĐ2): vip / skin / BUFF_ITEM_COST boosters (MAX_DECREASE_ITEM_PERCENT)
		var amount := getSuperModeItemPerUse(itemId, g._superModeId, getGunPowerByClientID(g.gunId))
		return maxi(amount, 1)
	return 1


func cmdSendIngameUseItem(userId: int, itemId: int, source: int = 0) -> void:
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
## TODO(GĐ2): interact items (receiveUsingReactItem), summon boss notices
func cmdReceiveIngameUseItem(cmd: RoomPackets.CmdReceiveIngameUseItem) -> void:
	var room := RoomScene.instance
	if room == null:
		return
	var ID := ItemConstants.ITEM_ID
	var R := RoomPackets.USE_ITEM
	var isMe := cmd.userId == myUserId
	match cmd.result:
		R.SUCCESS:
			if cmd.itemId in [ID.BUFF_25, ID.BUFF_50, ID.BUFF_100, ID.SPEED_UP, ID.TRACKER, ID.X2EXP, ID.FREEZE, ID.ANTI_BOMB, ID.SUMMON_BOSS]:
				room.activeItem(cmd.userId, cmd.itemId)
		R.FAIL_LIMIT:
			if isMe:
				var str_ := Localization.text("notice_limit_item")
				if cmd.itemId == ID.FREEZE or cmd.itemId == ID.DEFROST:
					var config := ItemsManager.getInstance().getItemConfig(cmd.itemId)
					str_ = Localization.text("txt_limit_item_membership") 						.replace("{2}", config.getName() if config else "") 						.replace("{1}", str(int(MemberShipData.getInstance().getCurrentBenefitBuff2(ProtoEnum.membership.CardBenefit.Freeze))))
				else:
					str_ = str_.replace("@item@", Localization.text("item_%d_name" % cmd.itemId))
				room.toastNotifyMess(str_)
		R.FAIL_BLOCKED:
			if isMe:
				room.toastNotifyMess(Localization.text("txt_not_use_item_ingame"))
		_:
			if isMe:
				room.toastNotifyMess(Localization.text("notice_use_item_fail"))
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
## TODO(GĐ2): checkUnlockGun (UnlockGunPopup), checkUnlockFeature
func cmdReceiveIngameLevelUp(cmd: RoomPackets.CmdReceiveIngameLevelUp) -> void:
	var room := RoomScene.instance
	if room == null or cmd.getError() != 0 or not cmd.isIngame:
		return
	if cmd.userId == myUserId:
		LobbyModule.getInstance().myUserInfo["level"] = cmd.newLevel  # game.userData.setLevel
		showGuiLevelUp(cmd.newLevel)
	else:
		room.setLevelUpByUserId(cmd.userId, cmd.newLevel)


func showGuiLevelUp(newLevel: int) -> void:
	var room := RoomScene.instance
	if room == null:
		return
	if guiLevelUp == null or not is_instance_valid(guiLevelUp):
		guiLevelUp = GuiLevelUp.new()
	var pos := RoomUtil.WIN_SIZE * 0.5
	if room.myGun:
		room.myGun.setLevel(newLevel)
		pos = RoomUtil.convertPosForMyView(RoomUtil.getPosLevelUp(room.myGun._chair), room.myRotation)
	guiLevelUp.showGui(room.imageBgr, pos, newLevel)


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
var superModeIdWaitChangeGun := -1
var gunIdWating := -1
var _cbChangeSuperMode := Callable()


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


## cmdSendSuperModeChange(gunModeId, callback): not while a boss skill runs or an item blocks it
## TODO(GĐ2): SuperModeConfirmPopup when an item in use cannot change mode (canChangSuperMode)
func cmdSendSuperModeChange(gunModeId: int, callback: Callable = Callable()) -> void:
	var room := RoomScene.instance
	if room == null or room.myGun == null:
		return
	var g := room.myGun
	if g._superModeId == gunModeId:
		return
	if g.haveBuff():
		room.guiSkillItemList.turnOffAllAutoUse()
		room.toastNotifyMess(Localization.text("TXT_SUPERMODE_IN_SKILL"), Vector2(RoomUtil.WIN_SIZE.x * 0.5, RoomUtil.WIN_SIZE.y * 0.3), 1.5)
		return
	sendChangeSuperModeAfterChecked(gunModeId, callback)


## a mode needs enough gold for this gun: else a cheaper gun is picked first (the mode follows) or a notice shows
func sendChangeSuperModeAfterChecked(gunModeId: int, callback: Callable = Callable()) -> void:
	var room := RoomScene.instance
	if room == null or room.myGun == null:
		return
	var g := room.myGun
	if g._superModeId == gunModeId:
		return
	var power := getGunPowerByClientID(g.gunId)
	if gunModeId >= 1:
		var curGold: float = g.userInfo["gold"] if g.userInfo else 0.0
		var minGold := getSuperModeMinGold(power, gunModeId)
		if curGold < minGold:
			var str_ := ""
			var minGunId := getGunClientID(getSuperModeGunInvalid(curGold, gunModeId))
			if minGunId > 0:
				doChangeGun(minGunId)
				superModeIdWaitChangeGun = gunModeId
				if minGold == SUPER_MODE_UNAVAILABLE_VALUE:
					str_ = Localization.text("TXT_SUPERMODE_UNSUPPORT_GUN").replace("@mode@", "x" + RoomUtil.numberToStr(getSuperModeValue(gunModeId))).replace("@gun@", RoomUtil.numberToStr(power))
				else:
					str_ = Localization.text("TXT_SUPERMODE_NOT_ENOUGHT_GOLD").replace("@gold@", RoomUtil.numberToStr(minGold)).replace("@gun@", RoomUtil.numberToStr(power))
			else:
				str_ = Localization.text("txt_out_of_gold")
			room.toastNotifyMess(str_, Vector2(RoomUtil.WIN_SIZE.x * 0.5, RoomUtil.WIN_SIZE.y * 0.3), 1.5)
			return
	superModeIdWaitChangeGun = -1
	_cbChangeSuperMode = callback
	var cmd := RoomPackets.CmdSendSuperModeChange.new()
	cmd.gunMode = getSuperModeValue(gunModeId)
	sendPacket(cmd)


func onSuperModeChangeResponse(cmd: RoomPackets.CmdReceiveSuperModeChange) -> void:
	var room := RoomScene.instance
	if room == null:
		return
	room.ReceiveSuperModeChange(cmd.userID, cmd.gunMode)
	if cmd.userID == myUserId and gunIdWating != -1:
		doChangeGun(gunIdWating)
		gunIdWating = -1
	if _cbChangeSuperMode.is_valid():
		var cb := _cbChangeSuperMode
		_cbChangeSuperMode = Callable()
		cb.call()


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
