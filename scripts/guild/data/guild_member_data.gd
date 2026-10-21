## GuildMemberData — ported from src/game/guild/data/GuildMemberData.js
## A guild member (or a searched / invited user): level, gold, hud, position, last online, league score / medal,
## contribute point, membership level.
class_name GuildMemberData
extends RefCounted

var _guildId := 0
var _userId := -1
var _userName := ""
var _userLevel := 1
var _userGold := 0.0
var _userHudId := 0
var _position: int = GuildConstants.MEMBER_POSITION.MEMBER
var _lastOnline := 0.0  # seconds
var _joined := 0.0  # seconds
var _rebornLevel := 0
var _vipBitmap := 0
var _isOnline := false
var _leagueScore := 0.0
var _leagueMedal := 0
var _contributePoint := 0.0
var _membershipLevel := 0


static func create() -> GuildMemberData:
	return GuildMemberData.new()


func getGuildID() -> int: return _guildId
func setGuildID(id: int) -> void: _guildId = id
func getUserID() -> int: return _userId
func setUserID(id: int) -> void: _userId = id


func getUserName() -> String:
	if _userName != "":
		return _userName
	return Localization.text("TXT_RANKING_TITLE_CHANNEL") + " " + str(_userId)


func setUserName(userName: String) -> void: _userName = userName
func getUserLevel() -> int: return _userLevel
func setUserLevel(level: int) -> void: _userLevel = level
func getUserLevelReborn() -> int: return _rebornLevel
func setUserLevelReborn(level: int) -> void: _rebornLevel = level
func getUserVipBitmap() -> int: return _vipBitmap
func setUserVipBitmap(bit: int) -> void: _vipBitmap = bit
func getUserGold() -> float: return _userGold
func setUserGold(gold: float) -> void: _userGold = gold
func getUserHudID() -> int: return _userHudId
func setUserHudID(hudId: int) -> void: _userHudId = hudId
func getPosition() -> int: return _position
func setPosition(position: int) -> void: _position = position
func getLastOnline() -> float: return _lastOnline
func setLastOnline(seconds: float) -> void: _lastOnline = seconds
func getJoined() -> float: return _joined
func setJoined(joined: float) -> void: _joined = joined
func getLeagueScore() -> float: return _leagueScore
func setLeagueScore(score: float) -> void: _leagueScore = score
func getLeagueMedal() -> int: return _leagueMedal
func setLeagueMedal(medal: int) -> void: _leagueMedal = medal
func getContributePoint() -> float: return _contributePoint
func setContributePoint(value: float) -> void: _contributePoint = value
func getMembershipLevel() -> int: return _membershipLevel
func setMembershipLevel(value: int) -> void: _membershipLevel = value
func setIsOnline(b: bool) -> void: _isOnline = b
func isOnline() -> bool: return _isOnline
func hasGuild() -> bool: return _guildId > 0
func checkPosition(position: int) -> bool: return _position == position


## "3 ngày" / "2 giờ" / "5 phút" since the last online
func getLastOnlineString() -> String:
	var time := Time.get_unix_time_from_system() - _lastOnline
	var day := floori(time / 86400)
	if day > 0:
		return "%d %s" % [day, Localization.text("day_text")]
	var hour := floori((time - day * 86400) / 3600)
	if hour > 0:
		return "%d %s" % [hour, Localization.text("hour_text")]
	var minute := ceili((time - day * 86400 - hour * 3600) / 60)
	if minute > 0:
		return "%d %s" % [minute, Localization.text("minute_text")]
	return ""


## "month-year" of the join date
func getJoinedDateString() -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(_joined + Time.get_time_zone_from_system()["bias"] * 60))
	return "%d-%d" % [d["month"], d["year"]]


func canEditInfo() -> bool:
	return _position == GuildConstants.MEMBER_POSITION.LEADER


func earnLeagueScore(score: float) -> void:
	_leagueScore += maxf(score, 0)


func addContributePoint(point: float) -> float:
	_contributePoint += point
	return _contributePoint


## leader / deputy can kick and browse forms
func canRemoveMember() -> bool:
	return _position == GuildConstants.MEMBER_POSITION.LEADER or _position == GuildConstants.MEMBER_POSITION.DEPUTY_LEADER


## a membership card with the GuildImmutable benefit can't be kicked
func canKicked() -> bool:
	var cardInfo := MemberShipData.getInstance().getMemberShipCardInfo(_membershipLevel)
	var benefitValue: float = cardInfo.getBenefitValue(ProtoEnum.membership.CardBenefit.GuildImmutable) if cardInfo else 0.0
	return benefitValue <= 0


## GuildMemberData.createFromFriendData (DataFriendInfo)
static func createFromFriendData(friendData) -> GuildMemberData:
	var info := GuildMemberData.create()
	info.setUserID(friendData.getId())
	info.setUserName(friendData.getName())
	info.setUserLevel(friendData.getLevel())
	info.setUserHudID(friendData.getHudId())
	info.setUserGold(friendData.getGold())
	info.setLastOnline(friendData.getLastOnline())
	info.setIsOnline(friendData.isOnline())
	return info


## ica.protocol.guild.GuildMemberInfo (FlatBuf dict)
static func createFromFlatBuffer(b) -> GuildMemberData:
	var info := GuildMemberData.create()
	if b == null or b.is_empty():
		return info
	info.setGuildID(int(b.get("guildID", 0)))
	info.setUserID(int(b.get("userID", 0)))
	info.setUserName(str(b.get("userName", "")))
	info.setUserLevel(int(b.get("userLevel", 1)))
	info.setUserLevelReborn(int(b.get("userLevelReborn", 0)))
	info.setUserVipBitmap(int(b.get("userVip", 0)))
	info.setUserHudID(int(b.get("userHudID", 0)))
	info.setUserGold(float(b.get("userGold", 0)))
	info.setPosition(int(b.get("userPosition", 1)))
	info.setJoined(float(b.get("joined", 0)))
	info.setLastOnline(float(b.get("lastOnline", 0)))
	info.setIsOnline(bool(b.get("isOnline", false)))
	info.setLeagueScore(float(b.get("score", 0)))
	info.setLeagueMedal(int(b.get("medal", 0)))
	return info


## ica.proto.guild.GuildMemberInfo (Proto dict)
static func createFromProtoObj(o) -> GuildMemberData:
	var info := createFromFlatBuffer(o)
	if o == null:
		return info
	info.setContributePoint(float(o.get("contributePoint", 0)))
	info.setMembershipLevel(int(o.get("membership", 0)))
	return info
