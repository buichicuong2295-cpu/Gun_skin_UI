## GuildData — ported from src/game/guild/data/GuildData.js (+ GuildMemberNum / GuildExpObj as dictionaries,
## GuildCallbackObj as inner class CallbackObj)
## One guild: info (name, badge, type, level / exp, location, members count), members, chats / notifies / daily
## requests / league notifies (kept sorted by time, capped), application forms, the daily news.
class_name GuildData
extends RefCounted

const C := preload("res://scripts/guild/guild_constants.gd")

var _guildId := 0
var _guildName := ""
var _guildDescription := ""
var _guildAvatar := 0
var _guildNumMember := {"max": 1, "current": 0, "nextMax": 0}  # GuildMemberNum
var _requireLevel := 1
var _active := 0  # percent
var _type: int = C.GUILD_TYPE.PUBLIC
var _members: Array = []  # GuildMemberData
var _created := 0.0
var _status: int = C.STATUS.CAN_JOIN
var _chats: Array = []  # GuildChatContent
var _notifies: Array = []  # GuildMessage
var _requests: Array = []  # GuildRequestGift
var _leagueNotifies: Array = []  # GuildLeagueTierMessage
var _applicationForms: Array = []  # GuildUserApplicationForm
var _nextTimeToEditInfo := 0.0  # seconds
var _guildScore := 0.0
var _locationCode := ""
var _guildExpInfo := {"currentExp": 0.0, "nextExp": 0.0}  # GuildExpObj
var _notifications: Array = []  # GuildNotificationData
var _shopItems: Array = []
var _level := 0


static func create() -> GuildData:
	return GuildData.new()


## ica.proto.guild.GuildInfo (Proto dict)
static func createFromProtobufObj(info) -> GuildData:
	var guild := GuildData.create()
	if info == null:
		return guild
	guild.setGuildID(int(info.get("guildID", 0)))
	guild.setGuildType(int(info.get("guildType", 0)))
	guild.setGuildName(str(info.get("guildName", "")))
	guild.setGuildDescription(str(info.get("guildDescription", "")))
	guild.setGuildAvatar(int(info.get("guildAvatar", 0)))
	guild.setMemberActive(int(info.get("memberActive", 0)))
	guild.setStatus(int(info.get("guildStatus", 0)))
	guild.setCreated(float(info.get("createdDate", 0)))
	guild.setRequireLevel(int(info.get("requireLevel", 0)))
	guild.setNextTimeToEditInfo(float(info.get("nextTimeToEditInfo", 0)))
	guild.setGuildScore(float(info.get("score", 0)))
	guild.setLevel(int(info.get("guildLevel", 0)))
	guild.setLocationCode(str(info.get("locationCode", "")))
	guild.setGuildNumMember({"max": int(info.get("maxMember", 0)), "current": int(info.get("currentMember", 0)),
		"nextMax": int(info.get("nextMaxMember", 0))})
	guild.setGuildExpInfo({"currentExp": float(info.get("currentExp", 0)), "nextExp": float(info.get("nextExp", 0))})
	return guild


func getGuildID() -> int: return _guildId
func setGuildID(id: int) -> void: _guildId = id
func getGuildName() -> String: return _guildName
func setGuildName(name_: String) -> void: _guildName = name_
func getGuildDescription() -> String: return _guildDescription
func setGuildDescription(description: String) -> void: _guildDescription = description
func getGuildAvatar() -> int: return _guildAvatar
func setGuildAvatar(avatar: int) -> void: _guildAvatar = avatar
## {max, current, nextMax}
func getGuildNumMember() -> Dictionary: return _guildNumMember
func setGuildNumMember(data: Dictionary) -> void: _guildNumMember = data
func getRequireLevel() -> int: return _requireLevel
func setRequireLevel(level: int) -> void: _requireLevel = level
func getMemberActive() -> int: return _active
func setMemberActive(active: int) -> void: _active = active
func getGuildType() -> int: return _type
func setGuildType(type: int) -> void: _type = type
func getGuildMembers() -> Array: return _members
func setGuildMembers(members: Array) -> void: _members = members
func getCreated() -> float: return _created
func setCreated(time: float) -> void: _created = time
func getStatus() -> int: return _status
func setStatus(status: int) -> void: _status = status
func getGuildScore() -> float: return _guildScore
func setGuildScore(score: float) -> void: _guildScore = score
func getChats() -> Array: return _chats


func _byTime(a, b) -> bool:
	return a.getTime() < b.getTime()


func setChats(chats: Array) -> void:
	_chats.append_array(chats)
	_chats.sort_custom(_byTime)
	_spliceChat()


func _spliceChat() -> void:
	if _chats.size() > C.MAX_CHAT_HISTORY:
		_chats = _chats.slice(_chats.size() - C.MAX_CHAT_HISTORY)


func getLastTimeChat() -> float:
	return _chats.back().getTime() if not _chats.is_empty() else -1.0


func getNotifies() -> Array: return _notifies


func setNotifies(notifies: Array) -> void:
	_notifies.append_array(notifies)
	_notifies.sort_custom(_byTime)


func _spliceNotify() -> void:
	if _notifies.size() > C.MAX_NOTIFY_HISTORY:
		_notifies = _notifies.slice(_notifies.size() - C.MAX_NOTIFY_HISTORY)


func getLastTimeNotify() -> float:
	return _notifies.back().getTime() if not _notifies.is_empty() else -1.0


func getGuildLeagueNotifies() -> Array: return _leagueNotifies


func setGuildLeagueNotifies(notifies: Array) -> void:
	_leagueNotifies.append_array(notifies)
	_leagueNotifies.sort_custom(_byTime)


func getLastTimeGuildLeagueNotify() -> float:
	return _leagueNotifies.back().getTime() if not _leagueNotifies.is_empty() else -1.0


func getRequests() -> Array: return _requests


func setRequests(requests: Array) -> void:
	_requests.append_array(requests)
	_requests.sort_custom(_byTime)
	filterRequest()


func filterRequest() -> void:
	_requests = _requests.filter(func(r): return r != null and not r.isDone())


func getLastTimeRequest() -> float:
	return _requests.back().getTime() if not _requests.is_empty() else -1.0


func removeRequest(requestId: String) -> void:
	_requests = _requests.filter(func(r): return r != null and r.getMessageID() != requestId)


func getGuildApplicationForms() -> Array: return _applicationForms
func setGuildApplicationForms(forms: Array) -> void: _applicationForms = forms
func getNextTimeToEditInfo() -> float: return _nextTimeToEditInfo
func setNextTimeToEditInfo(time: float) -> void: _nextTimeToEditInfo = time


func onKickMember(userId: int) -> void:
	_members = _members.filter(func(m): return m != null and m.getUserID() != userId)


func getMemberByUserID(userId: int) -> GuildMemberData:
	for m in _members:
		if m and m.getUserID() == userId:
			return m
	return null


func getMembersByUserIDs(userIds: Array) -> Array:
	return _members.filter(func(m): return userIds.has(m.getUserID()))


func getMe() -> GuildMemberData:
	return getMemberByUserID(GuildUtils.myUserId())


func addMember(member: GuildMemberData) -> void:
	if member:
		_members.append(member)


func addChat(chat: GuildChatContent) -> void:
	if chat:
		_chats.append(chat)
		_spliceChat()


func addNotify(notify: GuildMessage) -> void:
	if notify:
		_notifies.append(notify)
		_spliceNotify()


func addRequest(request: GuildRequestGift) -> void:
	if request:
		_requests.append(request)


func getChat(id: String) -> GuildChatContent:
	for c in _chats:
		if c and c.getMessageID() == id:
			return c
	return null


func getNotify(id: String) -> GuildMessage:
	for n in _notifies:
		if n and n.getMessageID() == id:
			return n
	return null


func getRequest(id: String) -> GuildRequestGift:
	for r in _requests:
		if r and r.getMessageID() == id:
			return r
	return null


func hasMember(userId: int) -> bool:
	return getMemberByUserID(userId) != null


func removeApplicationForm(formId: int) -> void:
	_applicationForms = _applicationForms.filter(func(f): return f != null and f.getFormID() != formId)


func canEditInfo() -> bool:
	var me := getMe()
	return me != null and me.checkPosition(C.MEMBER_POSITION.LEADER)


## "month-year" of the creation date
func getCreateDateString() -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(_created + Time.get_time_zone_from_system()["bias"] * 60))
	return "%d-%d" % [d["month"], d["year"]]


func getGuildTotalGold() -> float:
	var sum := 0.0
	for m in _members:
		sum += m.getUserGold()
	return sum


func getNumMemberAtPosition(position: int) -> int:
	var count := 0
	for m in _members:
		if m and m.checkPosition(position):
			count += 1
	return count


func isFullMember() -> bool:
	return _members.size() >= int(_guildNumMember.get("max", 1))


func hasMeInGuild() -> bool:
	return getMe() != null


func checkMeInGuildAndPosition(position: int) -> bool:
	var me := getMe()
	return me != null and me.checkPosition(position)


## top 3 of the league score (sorts the members like JS)
func checkTop3User(userId: int) -> bool:
	_members.sort_custom(func(a, b): return a.getLeagueScore() > b.getLeagueScore())
	var rank := -1
	for i in _members.size():
		if _members[i] and _members[i].getUserID() == userId:
			rank = i + 1
	return rank >= 1 and rank <= 3


func getLocationCode() -> String: return _locationCode
func setLocationCode(value: String) -> void: _locationCode = value
func getShopItems() -> Array: return _shopItems
func setShopItems(value: Array) -> void: _shopItems = value


func addContributePoints(userId: int, addingPoints: float) -> void:
	var m := getMemberByUserID(userId)
	if m:
		m.addContributePoint(addingPoints)


func getLevel() -> int: return _level
func setLevel(value: int) -> void: _level = value
## {currentExp, nextExp}
func getGuildExpInfo() -> Dictionary: return _guildExpInfo
func setGuildExpInfo(value: Dictionary) -> void: _guildExpInfo = value


## members offline for at least dayCnt days who can be kicked (JS compares lastOnline - now, kept as is)
func getInactiveMembers(dayCnt: int) -> Array:
	var now := TimeUtil.now()
	var maxDiffSeconds := dayCnt * 24 * 3600
	return _members.filter(func(m):
		if m.isOnline():
			return false
		return m.getLastOnline() - now >= maxDiffSeconds and m.canKicked())


func getNotifications() -> Array: return _notifications


## only the latest news is kept (JS TODO)
func setNotificationData(value) -> void:
	_notifications = [value]


func isDeleted() -> bool:
	return _status == C.STATUS.DELETED


## GuildCallbackObj: a callback that expires (the quick join's "after joining")
class CallbackObj extends RefCounted:
	var _callback := Callable()
	var _timeout := 3000.0
	var _expiredTime := 0.0

	func setCallback(callback: Callable) -> CallbackObj:
		_callback = callback
		return self

	func setTimeout(seconds: float) -> CallbackObj:
		_timeout = seconds
		_expiredTime = TimeUtil.now() + seconds
		return self

	func getCallback() -> Callable:
		return _callback

	func isExpired() -> bool:
		return TimeUtil.now() > _expiredTime
