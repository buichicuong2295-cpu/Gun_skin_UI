## GuildUtils — ported from src/game/guild/GuildUtils.js
## Badge / type / medal sprite names, member sorting, position names, message tab of a message type.
class_name GuildUtils
extends RefCounted

const C := preload("res://scripts/guild/guild_constants.gd")


## the leader (me) of a guild I just created
static func createMembersOnInitializingGuild(guildId: int) -> Array:
	var me := LobbyModule.getInstance().getMyUserInfo()
	var hud := ItemSet.getMine().getHUD()
	var leader := GuildMemberData.create()
	leader.setGuildID(guildId)
	leader.setUserID(int(me.get("userId", 0)))
	leader.setUserName(str(me.get("userName", "")))
	leader.setUserLevel(int(me.get("level", 1)))
	leader.setUserGold(float(me.get("gold", 0)))
	leader.setUserHudID(hud.getId() if hud else ItemConstants.ITEM_ID.UNKNOWN)
	leader.setLastOnline(0)
	leader.setJoined(Time.get_unix_time_from_system())
	leader.setPosition(C.MEMBER_POSITION.LEADER)
	leader.setLeagueScore(0)
	return [leader]


static func getGuildTypes() -> Array:
	return C.GUILD_TYPE.values()


static func getGuildBadgeFile(index: int) -> String:
	if not getListBadge().has(index):
		return "guild_badge_1.png"
	return "guild_badge_%d.png" % index


static func getGuildTypeIconFile(type: int) -> String:
	return "guild_icon_type_%d.png" % type


static func getGuildMedalFile(level: int) -> String:
	return "guild_medal_%d.png" % clampi(level, 1, 7)


## by position (leader first), then last online (latest first)
static func sortMembers(members: Array) -> void:
	if members == null:
		return
	members.sort_custom(func(a, b):
		if a.getPosition() != b.getPosition():
			return a.getPosition() > b.getPosition()
		return a.getLastOnline() > b.getLastOnline())


static func getGuildPositionString(position: int) -> String:
	return Localization.text("txt_guild_pos_%d" % position)


static func getListBadge() -> Array:
	return [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]


static func getMessageTabByType(messageType: int) -> int:
	var T := C.MESSAGE_TYPE
	if [T.JOIN, T.LEAVE, T.KICK, T.CREATE, T.DEMOTE, T.PROMOTE, T.CHAT_EMO, T.CHAT_TEXT].has(messageType):
		return C.FILTER_MESSAGES.CHAT
	if messageType == T.REQUEST:
		return C.FILTER_MESSAGES.REQUEST
	return C.FILTER_MESSAGES.NONE


static func checkTheSameMessageType(messageType: int, tab: int) -> bool:
	if tab == C.FILTER_MESSAGES.ALL:
		return true
	return getMessageTabByType(messageType) == tab


## true if position1 > position2 (member < deputy < leader)
static func comparePosition(position1: int, position2: int) -> bool:
	var ids := [C.MEMBER_POSITION.MEMBER, C.MEMBER_POSITION.DEPUTY_LEADER, C.MEMBER_POSITION.LEADER]
	return ids.find(position1) > ids.find(position2)


## [contribute point, guild xp] gifts of `points`
static func createPointRewards(points: float) -> Array:
	return [ItemGiftData.create(ItemConstants.ITEM_ID.GUILD_CONTRIBUTE_POINT, points),
		ItemGiftData.create(ItemConstants.ITEM_ID.GUILD_XP, points)]


static func isMe(userId: int) -> bool:
	return userId == int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))


static func myUserId() -> int:
	return int(LobbyModule.getInstance().getMyUserInfo().get("userId", 0))


## StrUtils.formatNumber(value, maxCharacters = 13): comma separated, abbreviated (K/M/B) when too long
static func formatNumber(value: float, maxCharacters: int = 13) -> String:
	return MeowUtils.formatNumber(value, maxCharacters, true)
