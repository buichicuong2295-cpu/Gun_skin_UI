## MailObject — ported from src/game/mail/data/MailObject.js
## One inbox item. Rewards are ItemGiftData-like {"id", "amount"} dictionaries (fr.InPacket.readGiftsInfo).
class_name MailObject
extends RefCounted

var _id := 0
var _senderId := -1
var _senderName := ""
var _senderAva := ""
var _sendTime := 0
var _url := ""
var _expireTime := 0
var _message := ""
var _type: int = MailConstants.TYPE.NONE
var _rewards: Array = []


func getID() -> int: return _id
func setID(id: int) -> void: _id = id
func getMailType() -> int: return _type
func setMailType(type: int) -> void: _type = type
func getSenderID() -> int: return _senderId
func setSenderID(id: int) -> void: _senderId = id
func getSenderName() -> String: return _senderName
func setSenderName(n: String) -> void: _senderName = n
func getSenderAvatar() -> String: return _senderAva
func setSenderAvatar(a: String) -> void: _senderAva = a
func getSendTime() -> int: return _sendTime
func setSendTime(t: int) -> void: _sendTime = t
func getExpireTime() -> int: return _expireTime
func setExpireTime(t: int) -> void: _expireTime = t
func getURL() -> String: return _url
func setURL(url: String) -> void: _url = url
func getMessage() -> String: return _message
func setMessage(m: String) -> void: _message = m
func getRewards() -> Array: return _rewards
func setRewards(r: Array) -> void: _rewards = r


func hasReward() -> bool:
	return _rewards.size() > 0


func getTimeLeft() -> float:
	var serverTime := SystemModule.getInstance().getTimeServer() * 0.001
	return maxf(_expireTime - serverTime, 0.0)


func getCachedKey() -> String:
	return "inbox_" + str(_id) + str(_senderId) + str(_sendTime)


func hasRead() -> bool:
	return UserData.getBoolFromKey(getCachedKey(), false)


func read() -> void:
	UserData.setBoolFromKey(getCachedKey(), true)


func hasRedDot() -> bool:
	return not hasRead()


func hasExpireTime() -> bool:
	return _expireTime > 0


func getDisplayName() -> String:
	return _senderName if _senderName != "" else str(_senderId)


func getTimeText() -> String:
	return MailObject.formatTimeAgo(_sendTime, false)


## MailObject.getTimeText / HotNewsSlot.getTimeText: "@time@ @type@ ago" (or "in ..." with useAfter when in the future)
static func formatTimeAgo(time: int, useAfter: bool) -> String:
	var current := SystemModule.getInstance().getTimeServer() * 0.001  # PoolFunction.LOBBY_GET_SERVER_TIME
	var duration := absi(floori(current - time))
	var minute := int(duration / 60.0) % 60
	var hour := int(duration / 3600.0) % 24
	var day := int(duration / 86400.0)
	var textTime := ""
	var typeTime := ""
	if day > 0:
		textTime = str(day)
		typeTime = Localization.text("day_text")
	elif hour > 0:
		textTime = str(hour)
		typeTime = Localization.text("hour_text")
	elif minute > 0:
		textTime = str(minute)
		typeTime = Localization.text("minute_text")
	else:
		textTime = str(duration)
		typeTime = Localization.text("second_text")
	var key := ""
	if current - time > 0:
		key = "inbox_time_text"
	elif useAfter:
		key = "inbox_time_text_after"
	else:
		return ""
	return Localization.text(key).replace("@time@", textTime).replace("@type@", typeTime)
