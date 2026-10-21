## GuildNotificationData — ported from src/game/guild/data/GuildNewsData.js (GuildNotificationData;
## GuildLeagueRankChangeInfo / GuildTopMemberInfo as inner classes RankChangeInfo / TopMemberInfo)
## The guild's daily news (GUILD_DAILY_NEWS): league rank change, daily / weekly top members, inactive members;
## createGuildMessages() turns it into news messages (a date line first).
class_name GuildNotificationData
extends RefCounted

const T := GuildConstants.MESSAGE_TYPE

var _createdAt := 0.0
var _leagueRankChangeInfo: RankChangeInfo = null
var _dailyTopMembers: Array = []  # TopMemberInfo
var _weeklyTopMembers: Array = []
var _userIdInactive: Array = []
var _inactiveWarnDay := 0


## ica.proto.guild.ResponseGuildNotification
static func parseFromProtoObj(o: Dictionary) -> GuildNotificationData:
	var m := GuildNotificationData.new()
	m.setCreatedAt(float(o.get("createdAt", 0)))
	if o.get("rankChange") != null:
		m.setLeagueRankChangeInfo(RankChangeInfo.parseProtoObj(o["rankChange"]))
	if o.get("weeklyTopMembers") != null:
		m.setWeeklyTopMembers(o["weeklyTopMembers"].get("topMembers", []).map(func(e): return TopMemberInfo.parseProtoObj(e)))
	if o.get("dailyTopMembers") != null:
		m.setDailyTopMembers(o["dailyTopMembers"].get("topMembers", []).map(func(e): return TopMemberInfo.parseProtoObj(e)))
	m.setUserIdsInactive(o.get("userIdInactive", []).map(func(id): return int(id)))
	m.setInactiveWarnDay(int(o.get("inactiveWarnDay", 0)))
	return m


func getCreatedAt() -> float: return _createdAt
func setCreatedAt(value: float) -> void: _createdAt = value
func getTime() -> float: return _createdAt
func getLeagueRankChangeInfo() -> RankChangeInfo: return _leagueRankChangeInfo
func setLeagueRankChangeInfo(value: RankChangeInfo) -> void: _leagueRankChangeInfo = value
func getDailyTopMembers() -> Array: return _dailyTopMembers
func setDailyTopMembers(value: Array) -> void: _dailyTopMembers = value
func getWeeklyTopMembers() -> Array: return _weeklyTopMembers
func setWeeklyTopMembers(value: Array) -> void: _weeklyTopMembers = value
func getUserIdsInactive() -> Array: return _userIdInactive
func setUserIdsInactive(value: Array) -> void: _userIdInactive = value
func getInactiveWarnDay() -> int: return _inactiveWarnDay
func setInactiveWarnDay(value: int) -> void: _inactiveWarnDay = value


## the news as GuildMessages (extra data = the top members / rank change / inactive ids), a date message first
func createGuildMessages() -> Array:
	var messages := []
	if not _dailyTopMembers.is_empty():
		messages.append(_message(T.TOP_MEMBERS_DAILY, _dailyTopMembers))
	if not _weeklyTopMembers.is_empty():
		messages.append(_message(T.TOP_MEMBERS_WEEKLY, _weeklyTopMembers))
	if _leagueRankChangeInfo:
		messages.append(_message(T.LEAGUE_RANK_CHANGE, _leagueRankChangeInfo))
	if not _userIdInactive.is_empty():
		var myGuild := GuildManager.getInstance().getMyGuildInfo()
		if myGuild:
			var userIds := _userIdInactive.filter(func(id): return myGuild.hasMember(id))
			if not userIds.is_empty():
				messages.append(_message(T.INACTIVE_MEMBERS, userIds))
	if not messages.is_empty():
		messages.push_front(_message(T.NEWS_DATE, null))
	for m in messages:
		m.setTime(_createdAt)
	return messages


func _message(type: int, data) -> GuildMessage:
	var m := GuildMessage.new()
	m.setType(type)
	m.setExtraData(data)
	return m


## GuildLeagueRankChangeInfo (changeType: ProtoEnum.guild.LeagueRankChangeType; positions = league names)
class RankChangeInfo extends RefCounted:
	var changeType := 0
	var previousPosition := 0
	var currentPosition := 0

	static func parseProtoObj(o) -> RankChangeInfo:
		var info := RankChangeInfo.new()
		if o:
			info.changeType = int(o.get("changeType", 0))
			info.previousPosition = int(o.get("previousPosition", 0))
			info.currentPosition = int(o.get("currentPosition", 0))
		return info


## GuildTopMemberInfo
class TopMemberInfo extends RefCounted:
	var userId := 0
	var userName := ""
	var score := 0.0
	var rank := 0

	static func parseProtoObj(o) -> TopMemberInfo:
		var info := TopMemberInfo.new()
		if o:
			info.userId = int(o.get("userId", 0))
			info.userName = str(o.get("userName", ""))
			info.score = float(o.get("score", 0))
			info.rank = int(o.get("rank", 0))
		return info

	func getUserName() -> String:
		if userName != "":
			return userName
		return Localization.text("TXT_RANKING_TITLE_CHANNEL") + " " + str(userId)
