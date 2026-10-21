## GuildRequestGift — ported from src/game/guild/data/GuildMessage.js (GuildRequestGift + GuildRequestGiftHelper)
## A member's daily gift request: done when enough members helped; I can help once if not mine, not done, not expired
## (requests expire at the end of the server day). Helpers are {userId, userName} dictionaries.
class_name GuildRequestGift
extends GuildMessage

var _helpers: Array = []  # {userId: int, userName: String}


static func createRequest(messageId: String, userId: int, userName: String, time: float, type: int, helpers: Array) -> GuildRequestGift:
	var info := GuildRequestGift.new()
	info.setTime(time)
	info.setType(type)
	info.setUserID(userId)
	info.setMessageID(messageId)
	info.setUserName(userName)
	info.setHelpers(helpers)
	return info


## GuildRequestGiftHelper.create
static func createHelper(userId: int, userName: String) -> Dictionary:
	return {"userId": userId, "userName": userName}


## ica.protocol.guild.GuildDailyRequest / GuildSendDailyResponse (FlatBuf dict; the id is requestID or requestId)
static func createFromFlatBuffer(b: Dictionary) -> GuildRequestGift:
	var helpers := []
	for h in b.get("helpers", []):
		helpers.append(createHelper(int(h.get("userID", 0)), str(h.get("userName", ""))))
	var id := str(b.get("requestID", b.get("requestId", "")))
	return createRequest(id, int(b.get("userID", 0)), str(b.get("userName", "")), float(b.get("time", 0)),
		int(b.get("type", 0)), helpers)


func getHelpers() -> Array: return _helpers
func setHelpers(helpers: Array) -> void: _helpers = helpers


func onUserHelpSuccessfully(helper: Dictionary) -> void:
	if helper.is_empty():
		return
	_helpers.append(helper)


func hasMeInHelper() -> bool:
	var me := GuildUtils.myUserId()
	for h in _helpers:
		if int(h.get("userId", 0)) == me:
			return true
	return false


func isDone() -> bool:
	var commonInfo := GuildManager.getInstance().getGuildCommonInfo()
	if commonInfo == null:
		return false
	return _helpers.size() >= commonInfo.getNumberEachRequestGift()


func canHelp() -> bool:
	return not isDone() and not hasMeInHelper() and not isExpire() and _userId != GuildUtils.myUserId()


## expired when it was sent before today's (server, local time zone) midnight
func isExpire() -> bool:
	var dt := TimeUtil.now() - _time
	var serverTime := SystemModule.getInstance().getTimeServer() / 1000.0
	var timeZoneOffset := -float(Time.get_time_zone_from_system()["bias"]) * 60  # JS getTimezoneOffset (minutes) * 60
	var secondInDayUntilNow := fmod(serverTime, 86400.0) - timeZoneOffset
	return dt > secondInDayUntilNow
