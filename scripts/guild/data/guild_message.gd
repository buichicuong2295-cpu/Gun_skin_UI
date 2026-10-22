## GuildMessage — ported from src/game/guild/data/GuildMessage.js (GuildMessage; GuildChatContent, GuildRequestGift,
## GuildLeagueTierMessage are guild_chat_content.gd / guild_request_gift.gd / guild_league_tier_message.gd)
## A guild notify (join / leave / kick / promote ... / news): id, user, type, time; extra data for news messages
## (GuildNotificationData: rank change info, top members, inactive user ids).
class_name GuildMessage
extends RefCounted

var _messageId := ""
var _userId := 0
var _userName := ""
var _type: int = GuildConstants.MESSAGE_TYPE.NONE
var _time := 0.0
var _data = null


static func create(messageId: String, userId: int, userName: String, time: float, type: int) -> GuildMessage:
	var info := GuildMessage.new()
	info.setType(type)
	info.setTime(time)
	info.setUserID(userId)
	info.setMessageID(messageId)
	info.setUserName(userName)
	return info


func getMessageID() -> String: return _messageId
func setMessageID(id: String) -> void: _messageId = id
func getUserID() -> int: return _userId
func setUserID(id: int) -> void: _userId = id


func getUserName() -> String:
	if _userName != "":
		return _userName
	return Localization.text("TXT_RANKING_TITLE_CHANNEL") + " " + str(_userId)


func setUserName(userName: String) -> void: _userName = userName
func getType() -> int: return _type
func setType(type: int) -> void: _type = type
func getTime() -> float: return _time
func setTime(time: float) -> void: _time = time


## "vừa xong" / "3 ngày" / "2 giờ" / "1 phút" (JS: any minute count shows as 1)
func getTimeMessageString() -> String:
	var seconds := Time.get_unix_time_from_system() - _time
	var days := floori(seconds / 86400)
	var hours := floori(seconds / 3600)
	var minutes := floori((seconds - hours * 3600) / 60)
	if hours <= 0 and minutes <= 0:
		return Localization.text("txt_just_now")
	minutes = 1
	if days > 0:
		return "%d %s" % [days, Localization.text("day_text")]
	if hours > 0:
		return "%d %s" % [hours, Localization.text("hour_text")]
	return "%d %s" % [minutes, Localization.text("minute_text")]


## news messages: GuildNotificationData.RankChangeInfo | Array[TopMemberInfo] | Array[int]
func getExtraData(): return _data
func setExtraData(value) -> void: _data = value
