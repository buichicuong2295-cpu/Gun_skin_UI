## GuildCommonInfo — ported from src/game/guild/data/GuildCommonInfo.js
## Guild config + my state outside a guild: creation / edit fee, required level range, helpers per gift request,
## days to unlock the feature, my gift request state, invitations, kicked notifies, next time I can join.
class_name GuildCommonInfo
extends RefCounted

var _creationFee := 1.0
var _editFree := 1.0
var _creationUnit: int = ItemConstants.ITEM_ID.GOLD
var _rangeRequireLevel: Array = []
var _numHelperEachRequestGift := 1
var _isRequestedGift := false
var _hasDailyRequestGift := false
var _numDayToUnlockFeature := 3
var _guildsInvite: Array = []  # GuildData
var _kickedNotifies: Array = []  # GuildData
var _maxDeputyLeader := 0
var _nextTimeToJoinGuild := 0.0  # seconds
var _locationCode := ""


static func create() -> GuildCommonInfo:
	return GuildCommonInfo.new()


## ica.proto.guild.ResponseGuildCommonInfo
static func createFromProtobuf(r: Dictionary) -> GuildCommonInfo:
	var c := GuildCommonInfo.create()
	c.setIsRequestedGift(bool(r.get("isRequestGift", false)))
	c.setHasDailyRewardGift(bool(r.get("hasDailyReward", false)))
	c.setCreationUnit(int(r.get("creationUnit", 0)))
	c.setCreationFee(float(r.get("creationFee", 0)))
	c.setEditionFee(float(r.get("editionFee", 0)))
	c.setNumberEachRequestGift(int(r.get("numOfHelping", 0)))
	c.setNumDayToUnlockFeature(int(r.get("numDayToUnlockFeature", 0)))
	c.setMaxDeputyLeader(int(r.get("numDeputyLeader", 0)))
	c.setRangeRequireLevel(r.get("rangeRequireLevel", []))
	c.setNextTimeToJoinGuild(float(r.get("nextTimeToJoinGuild", 0)))
	return c


func getMaxDeputyLeader() -> int: return _maxDeputyLeader
func setMaxDeputyLeader(num: int) -> void: _maxDeputyLeader = num
func getNextTimeToJoinGuild() -> float: return _nextTimeToJoinGuild
func setNextTimeToJoinGuild(time: float) -> void: _nextTimeToJoinGuild = time
func getCreationUnit() -> int: return _creationUnit
func setCreationUnit(unit: int) -> void: _creationUnit = unit
func getCreationFee() -> float: return _creationFee
func setCreationFee(fee: float) -> void: _creationFee = fee
func getEditionFee() -> float: return _editFree
func setEditionFee(fee: float) -> void: _editFree = fee
func getRangeRequireLevel() -> Array: return _rangeRequireLevel
func setRangeRequireLevel(range_: Array) -> void: _rangeRequireLevel = range_
func isRequestedGift() -> bool: return _isRequestedGift
func setIsRequestedGift(b: bool) -> void: _isRequestedGift = b
func hasDailyRequestGift() -> bool: return _hasDailyRequestGift
func setHasDailyRewardGift(b: bool) -> void: _hasDailyRequestGift = b
func getNumberEachRequestGift() -> int: return _numHelperEachRequestGift
func setNumberEachRequestGift(num: int) -> void: _numHelperEachRequestGift = num
func getNumDayToUnlockFeature() -> int: return _numDayToUnlockFeature
func setNumDayToUnlockFeature(num: int) -> void: _numDayToUnlockFeature = num
func getGuildsInvitation() -> Array: return _guildsInvite
func setGuildsInvitation(guilds: Array) -> void: _guildsInvite = guilds
func getKickedNotifies() -> Array: return _kickedNotifies
func setKickedNotifies(guilds: Array) -> void: _kickedNotifies = guilds
func clearKickNotifies() -> void: _kickedNotifies = []


func removeGuildInvitation(guildId: int) -> void:
	_guildsInvite = _guildsInvite.filter(func(g): return g != null and g.getGuildID() != guildId)


func hasInvitation() -> bool: return not _guildsInvite.is_empty()
func hasKickNotify() -> bool: return not _kickedNotifies.is_empty()
func isUnlockFeature() -> bool: return _numDayToUnlockFeature <= 0
func canJoinGuild() -> bool: return _nextTimeToJoinGuild <= TimeUtil.now()
func getRemainTimeToJoinGuild() -> float: return _nextTimeToJoinGuild - TimeUtil.now()
func getLocationCode() -> String: return _locationCode
func setLocationCode(value: String) -> void: _locationCode = value


## "2 giờ 5 phút" / "5 phút" until I can join a guild again
func getTimeToJoinGuildMessageString() -> String:
	var seconds := getRemainTimeToJoinGuild()
	var hours := floori(seconds / 3600)
	var minutes := floori((seconds - hours * 3600) / 60)
	if hours > 0:
		return "%d %s %d %s" % [hours, Localization.text("hour_text"), minutes, Localization.text("minute_text")]
	return "%d %s" % [minutes, Localization.text("minute_text")]
