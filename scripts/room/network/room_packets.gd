## RoomPackets — ported from src/game/room/cmd/RoomSendPacket.js + RoomReceivePacket.js (POC subset)
## Field order is the wire format; keep it identical to the JS readers.
class_name RoomPackets
extends RefCounted


# ──────────────────────── Requests ────────────────────────

## CmdSendIngameJoinRoom (1001)
class CmdSendIngameJoinRoom extends OutPacket:
	func getId() -> int:
		return PacketId.INGAME_JOIN_ROOM


## CmdSendJoinRoom (1043): join a room by type (vip / aquarium / dragon palace)
class CmdSendJoinRoom extends OutPacket:
	var roomType := 0

	func getId() -> int:
		return PacketId.INGAME_JOIN_ROOM_VIP

	func writeData() -> void:
		putByte(roomType)


## InGameSkillPiranhaRequest (INGAME_SKILL_PIRANHA): the fish a piranha bullet went through
class CmdSendIngameSkillPiranha extends OutPacket:
	var bulletId := 0
	var hordeIds: Array = []

	func getId() -> int:
		return PacketId.INGAME_SKILL_PIRANHA

	func writeData() -> void:
		putInt(bulletId)
		putShort(hordeIds.size())
		for h in hordeIds:
			putDouble(h)


## InGameSkillShockwaveRequest (INGAME_SKILL_SHOCKWAVE): the fish an electric eel bullet shocked
class CmdSendIngameSkillShockwave extends OutPacket:
	var bulletId := 0
	var hordeIds: Array = []

	func getId() -> int:
		return PacketId.INGAME_SKILL_SHOCKWAVE

	func writeData() -> void:
		putInt(bulletId)
		putShort(hordeIds.size())
		for h in hordeIds:
			putDouble(h)


## CmdReceiveIngameSkill (INGAME_SKILL): a boss skill starts / ends for a user
class CmdReceiveIngameSkill extends InPacket:
	var skillType := 1
	var isActive := false
	var gold := 0.0
	var userId := 0
	var freeTime := 0
	var phoenixBuffTime := 30.0
	var foxBuffTime := 0.0
	var lionBuffTime := 0.0
	var extendVar1 := 1
	var extendVar2 := 1

	func readData() -> void:
		skillType = getByte()
		isActive = getBool()
		gold = getDouble()
		userId = getInt()
		freeTime = maxi(getInt() - 1, 0)
		phoenixBuffTime = getInt() / 1000.0
		foxBuffTime = getInt() / 1000.0
		skillType = getInt()  # the int one is the real id (BUFF_ID values do not fit a byte)
		lionBuffTime = getInt() / 1000.0
		extendVar1 = getInt()
		extendVar2 = getInt()


## CmdSendIngameJoinRoomByZoneID (1038)
class CmdSendIngameJoinRoomByZoneID extends OutPacket:
	var zoneID := -1

	func getId() -> int:
		return PacketId.INGAME_JOIN_ROOM_BY_ZONE_ID

	func writeData() -> void:
		putInt(zoneID)


## CmdSendIngameJoinZone (1002)
class CmdSendIngameJoinZone extends OutPacket:
	var zoneID := -1

	func _init(zone_id: int) -> void:
		zoneID = zone_id
		super()

	func getId() -> int:
		return PacketId.INGAME_JOIN_ZONE

	func writeData() -> void:
		putInt(zoneID)


## CmdSendIngameLeaveZone (1006)
class CmdSendIngameLeaveZone extends OutPacket:
	func getId() -> int:
		return PacketId.INGAME_LEAVE_ZONE


## CmdSendIngameChangeGun (1003) — gunId is the server gun ID (RoomModule.getGunIdByClientID)
class CmdSendIngameChangeGun extends OutPacket:
	var gunId := 0

	func getId() -> int:
		return PacketId.INGAME_GUN_CHANGE

	func writeData() -> void:
		putInt(gunId)


## CmdSendIngameGetHordes (1007)
class CmdSendIngameGetHordes extends OutPacket:
	func getId() -> int:
		return PacketId.INGAME_GET_HORDES


## CmdSendIngameOpenFire (1009)
class CmdSendIngameOpenFire extends OutPacket:
	var gunPower := 0
	var bulletId := 0
	var dx := 0.0
	var dy := 0.0
	var hordeId := -1

	func getId() -> int:
		return PacketId.INGAME_OPEN_FIRE

	func writeData() -> void:
		putInt(gunPower)
		putInt(bulletId)
		putDouble(dx)
		putDouble(dy)
		putDouble(hordeId)


# ──────────────────────── Responses ────────────────────────

## CmdReceiveIngameJoinRoom
class CmdReceiveIngameJoinRoom extends InPacket:
	var result := 0
	var jackpotInterval := 0
	var zoneID := -1
	var zoneType := 0
	var GOLD_MIN_DEFAULT_SUPERMODE := 0
	var DEFAULT_SUPERMODE_GUN := 0
	var DEFAULT_SUPERMODE_ID := 0
	var GOLD_MIN_REQUIRED := 0

	func readData() -> void:
		result = getShort()
		if SystemModule.isOn("FREEMODE_JACKPOT"):
			jackpotInterval = getInt()
		zoneID = getInt()
		zoneType = getByte()
		# RoomUtil.* globals in JS
		GOLD_MIN_DEFAULT_SUPERMODE = getInt()
		DEFAULT_SUPERMODE_GUN = getInt()
		DEFAULT_SUPERMODE_ID = getInt()
		GOLD_MIN_REQUIRED = getInt()


## CmdReceiveIngameJoinZone
class CmdReceiveIngameJoinZone extends InPacket:
	var result := 0
	var newUser: Dictionary = {}

	func readData() -> void:
		result = getShort()
		newUser = RoomPackets.unpackUserInRoom(self)


## CmdReceiveIngameLeaveZone
class CmdReceiveIngameLeaveZone extends InPacket:
	const LEAVE_MSG_TO_ME := 1  # EVENT_LOG.NOTIFICATION_CONFIG.LEAVE_MSG_TO_ME
	var type := 0
	var reason := ""
	var userId := 0
	var userName := ""
	var avatar := ""
	var snsName := ""
	var myCurrInfo: Dictionary = {}

	func readData() -> void:
		type = getByte()
		reason = getString()
		if type == LEAVE_MSG_TO_ME:
			myCurrInfo = {"gold": getDouble(), "exp": getDouble(), "expBonus": getDouble(), "rankingScore": getDouble(), "guildPointBonus": getDouble()}
		else:
			userId = getInt()
			userName = getString()
			avatar = getString()
			snsName = getString()


## CmdReceiveIngameChangeGun
class CmdReceiveIngameChangeGun extends InPacket:
	var gunPower := 0
	var userId := 0

	func readData() -> void:
		gunPower = getInt()
		userId = getInt()


## CmdReceiveIngameZoneInfoNew
class CmdReceiveIngameZoneInfoNew extends InPacket:
	var boardId := 0
	var currentTime := 0
	var gunList: Array = []
	var userList: Array = []
	var userIds: Array = []
	var FREEMODE_FIRST_GUN_CHANGE := 600
	var starInRoom := 1
	var modeList: Array = []

	func readData() -> void:
		boardId = getInt()
		currentTime = getInt()
		var cannonSize := getByte()
		for i in cannonSize:
			gunList.append({"gunPower": getInt(), "isActive": getBool(), "minMoney": getInt()})
		var userCnt := getByte()
		for i in userCnt:
			var u := {}
			u["userId"] = getInt()
			u["seat"] = getByte()
			u["gunPower"] = getInt()
			u["userName"] = getString()
			if u["userName"] == "":
				u["userName"] = str(u["userId"])
			u["gold"] = getDouble()
			u["level"] = getInt()
			u["avatar"] = getString()
			u["skillType"] = getInt()
			u["snsName"] = getString()
			u["country"] = getShort()
			u["gunMode"] = getInt()
			u["regeneratesCount"] = getInt()
			u["vipBitmap"] = getInt()
			u["memberShipLevel"] = getInt()
			getInt()  # pool
			getString()  # pool
			userList.append(u)
			userIds.append(u["userId"])
		FREEMODE_FIRST_GUN_CHANGE = getInt()
		if FREEMODE_FIRST_GUN_CHANGE <= 0:
			FREEMODE_FIRST_GUN_CHANGE = 600
		starInRoom = getByte() + 1
		var modeSize := getByte()
		for i in modeSize:
			modeList.append(getInt())


## CmdReceiveIngameGetHordes — fish entries are FishData dictionaries (FishData.js)
class CmdReceiveIngameGetHordes extends InPacket:
	const FISH_TYPE_JACKPOT := 21  # FishType.JACKPOT
	var isNewWave := false
	var timeTicker := 0
	var waveDt := 0.0
	var fishList: Array = []
	var playerList: Array = []
	var extendedTime := 0
	var beginFreeze := 0.0
	var jackpot = null

	func readData() -> void:
		isNewWave = getBool()
		timeTicker = getInt()
		waveDt = getDouble()
		var fishSize := getShort()
		for i in fishSize:
			var fd := {}
			fd["hordeId"] = int(getDouble())
			fd["fishId"] = getInt()
			fd["hordeNum"] = getInt()
			fd["hordeSpeed"] = getInt()
			fd["hordeRadius"] = getInt()
			fd["appearSecond"] = getInt()
			fd["orbitId"] = getInt()
			fd["appearSecond"] = fd["hordeRadius"] / 100.0 + fd["appearSecond"]
			var tr := {"transformType": getByte(), "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}
			if tr["transformType"] != 0:
				var paramSize := getByte()
				if paramSize == 3:
					tr["angle"] = getDouble()
					var fx := getDouble()
					var fy := getDouble()
					tr["translate"] = Vector2(fx, fy)
				else:
					for j in paramSize:
						tr["params"].append(getDouble())
				tr["center"] = getInt()
				if tr["center"] == 0:
					var path := OrbitConfig.getOrbitById(fd["orbitId"])
					var transform_center: Vector2 = path[0] if not path.is_empty() else Vector2.ZERO
					tr["translate"] = RoomPackets.WIN_SIZE * 0.5 - transform_center
			fd["transform"] = tr
			var bonusType := getByte()
			if bonusType != -1:
				fd["seeder"] = {"bonusType": bonusType, "prize": getDouble(), "hitRate": getDouble()}
			if fd["fishId"] == FISH_TYPE_JACKPOT:
				jackpot = fd
			else:
				fishList.append(fd)
		var userCnt := getByte()
		for i in userCnt:
			playerList.append({"userId": getInt(), "roseAmount": getInt(), "roseBonusAt": getInt(), "stunToSecond": getInt()})
		extendedTime = getInt()
		beginFreeze = getDouble() / 1000.0


## CmdReceiveIngameOpenFire — target in Cocos space (dx/dy are ratios of winSize)
class CmdReceiveIngameOpenFire extends InPacket:
	var userId := 0
	var gunPower := 0
	var bulletId := 0
	var gold := 0.0
	var dx := 0.0
	var dy := 0.0
	var target := Vector2.ZERO
	var gunMode := 0
	var curMs := 0.0
	var hordeId := -1
	var exp := 0

	func readData() -> void:
		userId = getInt()
		gunPower = getInt()
		bulletId = getInt()
		gold = getDouble()
		dx = getDouble()
		dy = getDouble()
		target = Vector2(dx * RoomPackets.WIN_SIZE.x, dy * RoomPackets.WIN_SIZE.y)
		gunMode = getInt()
		curMs = getDouble()
		hordeId = int(getDouble())
		exp = getInt()
		var isTour := getBool()
		if isTour:
			getDouble()


## cc.winSize: the visible screen (RoomUtil.WIN_SIZE)
static var WIN_SIZE: Vector2:
	get:
		return RoomUtil.WIN_SIZE


## RoomPacket.unpackUserInRoom
static func unpackUserInRoom(p: InPacket) -> Dictionary:
	var u := {}
	u["zoneId"] = p.getInt()
	u["userId"] = p.getInt()
	u["userName"] = str(u["userId"])
	u["gunPower"] = p.getInt()
	u["gold"] = p.getDouble()
	u["level"] = p.getInt()
	u["avatar"] = p.getString()
	u["seat"] = p.getByte()
	u["snsName"] = p.getString()
	u["country"] = p.getShort()
	u["gunMode"] = p.getInt()
	u["regeneratesCount"] = p.getInt()
	u["vipBitmap"] = p.getInt()
	u["memberShipLevel"] = p.getInt()
	p.getInt()  # pool
	p.getString()  # pool
	return u


## RETURN_CODE.INGAME.USE_ITEM (Constants.js)
const USE_ITEM := {"SUCCESS": 1, "SUCCESS_2": 2, "SUCCESS_3": 3, "FAIL": -1, "FAIL_NO_ITEM": -2, "FAIL_BLOCKED": -3,
	"FAIL_MONEY": -4, "FAIL_USER": -5, "FAIL_MAINTAIN": -6, "FAIL_TIME_OUT": -7, "FAIL_LIMIT": -8, "SUMMON_BOSS_BLOCK": -9}


## CmdSendIngameUseItem (1008): source 0 = tap, 1 = auto use
## RatingRequest (INGAME_RATING): rated / liked or not
class RatingRequest extends OutPacket:
	var ratingType := 0
	var isAccepted := false

	func getId() -> int:
		return PacketId.INGAME_RATING

	func writeData() -> void:
		putInt(ratingType)
		putByte(1 if isAccepted else 0)


## NumBotRequest (BOT_NUM): how many client bots sit in my room
## NewbieBuffRequest (INGAME_BUFF_NEWBIE): the tutorial's buff on a fish type
class NewbieBuffRequest extends OutPacket:
	var fishType := 0

	func getId() -> int:
		return PacketId.INGAME_BUFF_NEWBIE

	func writeData() -> void:
		putInt(fishType)


class NumBotRequest extends OutPacket:
	var botNum := 0

	func getId() -> int:
		return PacketId.BOT_NUM

	func writeData() -> void:
		putByte(botNum)


## CmdBotSendItemRequest (INGAME_BOT_SEND_ITEM): a bot sends me an interact item
class CmdBotSendItemRequest extends OutPacket:
	var itemId := 0
	var amount := 0
	var botId := 0

	func getId() -> int:
		return PacketId.INGAME_BOT_SEND_ITEM

	func writeData() -> void:
		putInt(itemId)
		putInt(amount)
		putInt(botId)


class CmdBotSendItemResponse extends InPacket:
	var botId := 0
	var itemId := 0
	var amount := 0
	var userMoney := 0.0

	func readData() -> void:
		botId = getInt()
		itemId = getInt()
		amount = getInt()
		userMoney = getDouble()


class CmdSendIngameUseItem extends OutPacket:
	var userId := 0
	var itemId := 0
	var source := 0

	func getId() -> int:
		return PacketId.INGAME_USE_ITEM

	func writeData() -> void:
		putInt(userId)
		putInt(itemId)
		putByte(source)


## CmdSendIngameOpenBomb (1011)
class CmdSendIngameOpenBomb extends OutPacket:
	var itemId := 0
	var source := 0

	func getId() -> int:
		return PacketId.INGAME_OPEN_BOMB

	func writeData() -> void:
		putInt(itemId)
		putByte(source)


## CmdReceiveIngameUseItem (1008)
class CmdReceiveIngameUseItem extends InPacket:
	var result := 0
	var userId := 0
	var money := 0.0
	var toUserId := 0
	var toMoney := 0.0
	var itemId := 0
	var stunToSecond := 0
	var itemAmount := 0
	var giftsSenderReceive: Array = []
	var giftsReceiverReceive: Array = []

	func readData() -> void:
		result = getByte()
		userId = getInt()
		money = getDouble()
		toUserId = getInt()
		toMoney = getDouble()
		itemId = getInt()
		stunToSecond = getInt()
		itemAmount = getInt()
		giftsSenderReceive = _readGifts()
		giftsReceiverReceive = _readGifts()

	func _readGifts() -> Array:
		var gifts := []
		var n := getByte()
		for i in n:
			gifts.append({"id": getInt(), "amount": getInt()})
		return gifts


## CmdReceiveIngameOpenBomb (1011): result 1 ok, -3 blocked, -2 no item
class CmdReceiveIngameOpenBomb extends InPacket:
	var result := 0
	var userId := 0
	var itemId := 0

	func readData() -> void:
		result = getByte()
		userId = getInt()
		itemId = getInt()


## CmdSendIngameBombExplode (1013): the fish on the table when my bomb blows (the item id is not sent)
class CmdSendIngameBombExplode extends OutPacket:
	var itemId := 0
	var hordeIdList: Array = []

	func getId() -> int:
		return PacketId.INGAME_BOMB_EXPLODE

	func writeData() -> void:
		putShort(hordeIdList.size())
		for h in hordeIdList:
			putDouble(h)


## CmdReceiveIngameBombExplode (1013): the fish the bomb killed and their reward
class CmdReceiveIngameBombExplode extends InPacket:
	var result := 0
	var deadFishList: Array = []
	var userId := 0
	var exp := 0

	func readData() -> void:
		result = getByte()
		var n := getShort()
		for i in n:
			var hordeId := int(getDouble())
			var dead := getInt()
			var reward := getInt()
			deadFishList.append({"hordeId": hordeId, "dead": dead, "reward": reward})
		userId = getInt()
		exp = getInt()
		getBool()  # isTour


## CmdReceiveIngameLevelUp (1014)
class CmdReceiveIngameLevelUp extends InPacket:
	var isIngame := false
	var userId := 0
	var newLevel := 0
	var newExp := 0

	func readData() -> void:
		isIngame = getBool()
		userId = getInt()
		newLevel = getInt()
		newExp = getInt()


## IngameEquipmentsResponse (1019): the items each user wears (gun skin, wings, HUD, trail, gems, shield, guild medal)
class IngameEquipmentsResponse extends InPacket:
	var UserEquip: Array = []  # [{userID, listItem}]

	func readData() -> void:
		var nuser := getByte()
		for i in nuser:
			var uid := getInt()
			var size := getByte()
			var items := []
			for j in size:
				items.append(getInt())
			UserEquip.append({"userID": uid, "listItem": items})


## SuperModeInfoResponse (1025): items that cost more in super mode, per gun / mode gold & item needs, item use rates
class SuperModeInfoResponse extends InPacket:
	var items: Array = []
	var configs: Array = []
	var useRate: Dictionary = {}

	func readData() -> void:
		var n := getByte()
		for i in n:
			items.append(getInt())
		var m := getByte()
		for i in m:
			configs.append({"goldMin": getDouble(), "modesUnlocked": getInt(), "gunUnlocked": getInt(), "gunMin": getInt(), "itemNeed": getInt()})
		var k := getByte()
		for i in k:
			var id := getInt()
			useRate[id] = getInt() * 0.01


## CmdReceiveSuperModeChange (1024)
class CmdReceiveSuperModeChange extends InPacket:
	var userID := 0
	var gunMode := 0

	func readData() -> void:
		userID = getInt()
		gunMode = getInt()


## CmdSendSuperModeChange (1024): the mode value (1, 5, 25 ...)
## InGameInactiveAllItem: turn off every item in use (before a super mode change)
class CmdSendInactiveAllItem extends OutPacket:
	func getId() -> int:
		return PacketId.INGAME_INACTIVE_ALL_ITEM


class CmdSendSuperModeChange extends OutPacket:
	var gunMode := 0

	func getId() -> int:
		return PacketId.INGAME_SUPER_MODE_CHANGE

	func writeData() -> void:
		putInt(gunMode)


## GemMilestoneInfoResponse (1015): the accumulated score + the gem milestones (quantity unused)
class GemMilestoneInfoResponse extends InPacket:
	var score := 0.0
	var scores: Array = []

	func readData() -> void:
		score = getDouble()
		scores = []
		var n := getShort()
		for i in n:
			scores.append(getDouble())
			getShort()


## IngameFishSkinResponse (1029): the fish skins of each user (the room shows mine)
class IngameFishSkinResponse extends InPacket:
	var listSkinByUser: Dictionary = {}  # userId -> [skin ids]

	func readData() -> void:
		var nUser := getByte()
		for i in nUser:
			var userId := getInt()
			var n := getByte()
			var list := []
			for j in n:
				list.append(getInt())
			listSkinByUser[userId] = list

	func getListSkinId(myUserId: int) -> Array:
		return listSkinByUser.get(myUserId, [])


## CmdSendIngameChat (1004)
class CmdSendIngameChat extends OutPacket:
	var content := ""

	func getId() -> int:
		return PacketId.INGAME_CHAT

	func writeData() -> void:
		putString(content)


## CmdSendIngameChatEmo (1005): the emoticon number (or a sticker frame / interrupt timestamp) as a string
class CmdSendIngameChatEmo extends OutPacket:
	var emo := ""

	func getId() -> int:
		return PacketId.INGAME_CHAT_EMO

	func writeData() -> void:
		putString(emo)


## CmdSendIngameShowTitle (1033)
class CmdSendIngameShowTitle extends OutPacket:
	var id := 0
	var level := 0
	var isCountAction := false

	func getId() -> int:
		return PacketId.INGAME_SHOW_TITLE

	func writeData() -> void:
		putByte(id)
		putByte(level)
		putByte(1 if isCountAction else 0)


## CmdReceiveIngameChat (INGAME_CHAT)
class CmdReceiveIngameChat extends InPacket:
	var userName := ""
	var userId := 0
	var content := ""

	func readData() -> void:
		userName = getString()
		userId = getInt()
		content = getString()


## CmdReceiveIngameChatEmo (INGAME_CHAT_EMO)
class CmdReceiveIngameChatEmo extends InPacket:
	var userName := ""
	var userId := 0
	var emo := ""

	func readData() -> void:
		userName = getString()
		userId = getInt()
		emo = getString()


## CmdReceiveIngameShowTitle (INGAME_SHOW_TITLE)
class CmdReceiveIngameShowTitle extends InPacket:
	var userName := ""
	var userId := 0
	var id := 0
	var level := 0

	func readData() -> void:
		userName = getString()
		userId = getInt()
		id = getByte()
		level = getByte()


## InGameThunderCatSkillRequest (INGAME_THUNDER_CAT_SKILL): the stunned hordes
class InGameThunderCatSkillRequest extends OutPacket:
	var fishIds: Array = []

	func getId() -> int:
		return PacketId.INGAME_THUNDER_CAT_SKILL

	func writeData() -> void:
		putShort(fishIds.size())
		for id in fishIds:
			putDouble(id)


## IngameThunderCatSkillResponse (INGAME_THUNDER_CAT_SKILL): the fish the cat caught and the total
class IngameThunderCatSkillResponse extends InPacket:
	var result := -1
	var userId := -1
	var deadFishList: Array = []  # {hordeId, reward, dead}
	var totalReward := 0.0
	var bonusPercent := 0.0

	func readData() -> void:
		result = getByte()
		userId = getInt()
		deadFishList = []
		var n := getShort()
		for i in n:
			deadFishList.append({"hordeId": int(getDouble()), "reward": getDouble(), "dead": getInt()})
		totalReward = getDouble()
		bonusPercent = getInt()


## InGameLionAOERequest (INGAME_LION_AOE)
class InGameLionAOERequest extends OutPacket:
	var hordeId := 0
	var fishIds: Array = []

	func getId() -> int:
		return PacketId.INGAME_LION_AOE

	func writeData() -> void:
		putDouble(hordeId)
		putShort(fishIds.size())
		for id in fishIds:
			putDouble(id)


## InGameSkillUpdateRequest (INGAME_SKILL_UPDATE)
class InGameSkillUpdateRequest extends OutPacket:
	var userId := 0
	var type := 0

	func getId() -> int:
		return PacketId.INGAME_SKILL_UPDATE

	func writeData() -> void:
		putInt(userId)
		putDouble(type)


## IngameLionAOESkillResponse (INGAME_LION_AOE): the fish the roar killed
class IngameLionAOESkillResponse extends InPacket:
	var userId := -1
	var hordeId := -1  # the lion
	var deadFishList: Array = []  # {hordeId, reward}

	func readData() -> void:
		userId = getInt()
		hordeId = int(getDouble())
		deadFishList = []
		var n := getShort()
		for i in n:
			deadFishList.append({"hordeId": int(getDouble()), "reward": getDouble()})


## IngameSkillUpdateResponse (INGAME_SKILL_UPDATE)
class IngameSkillUpdateResponse extends InPacket:
	var userId := -1
	var skillType := -1
	var value := -1.0

	func readData() -> void:
		userId = getInt()
		skillType = int(getDouble())
		value = getDouble()


## LionBossInfoResponse (LION_BOSS_INFO): the record, how often the owner sends the AOE, the gifts of a lion board
class LionBossInfoResponse extends InPacket:
	var record := 0.0
	var timeSendAOE := 1.0
	var gifts: Array = []  # [{id, amount}] (fr.InPacket.readGiftsInfo): what every seat gets when a lion board ends

	func readData() -> void:
		record = getDouble()
		timeSendAOE = getDouble()
		for i in getByte():
			var id := getInt()
			gifts.append({"id": id, "amount": getInt()})


## BoardInfoResponse (INGAME_BOARD_INFO)
class BoardInfoResponse extends InPacket:
	var userID := 0
	var fishID := 0
	var boardType := 0
	var reward := 0.0
	var bonusPercent := 0
	var buffItemId := 0
	var totalGold := 0.0

	func readData() -> void:
		userID = getInt()
		fishID = getInt()
		boardType = getByte()
		reward = getDouble()
		bonusPercent = getInt()
		buffItemId = getInt()
		totalGold = getDouble()


## WheelBossResultResponse (INGAME_WHEEL_BOSS_MULTIPLE): the final reward, the 8 multiples, the one drawn, the board
class WheelBossResultResponse extends InPacket:
	var userID := 0
	var reward := 0.0
	var multiples: Array = []
	var multipleResult := 0
	var boardId := 0
	var bonusPercent := 0

	func readData() -> void:
		userID = getInt()
		reward = getDouble()
		multiples = []
		var n := getByte()
		for i in n:
			multiples.append(getInt())
		multipleResult = getInt()
		boardId = getInt()
		bonusPercent = getInt()


## WheelDragonResultResponse (INGAME_DRAGON_WHEEL)
class WheelDragonResultResponse extends InPacket:
	var userID := 0
	var reward := 0.0
	var multiples: Array = []
	var multipleResult := 0
	var boardId := 0
	var fishId := 0
	var bonusPercent := 0

	func readData() -> void:
		userID = getInt()
		reward = getDouble()
		multiples = []
		var n := getByte()
		for i in n:
			multiples.append(getInt())
		multipleResult = getInt()
		boardId = getInt()
		fishId = getInt()
		bonusPercent = getInt()
