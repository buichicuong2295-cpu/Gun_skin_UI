## GuildConstants — ported from src/game/guild/GuildConstants.js (GUILD_CONSTANTS, GuildKickMemberResponse_Result,
## GuildHelpDailyGiftResponse_RESULT) + GuildCmd.js (GUILD_CMD_ID: the flatbuffer commands of the guild connection)
## + GuildLeagueRankingGuildMilestone.RANK / GuildLeagueTierMessage.RANK_STATUS.
## The protobuf commands of the guild connection are in ProtoCmd (GUILD_*, MEMBER_INFO, MEMBERS, RANKING_GUILDS).
class_name GuildConstants
extends RefCounted

const GUILD_TYPE := {PUBLIC = 0, PRIVATE = 1}
const MEMBER_POSITION := {MEMBER = 1, DEPUTY_LEADER = 2, LEADER = 3}
const STATUS := {CAN_JOIN = 1, SENT_JOIN = 2, JOINED = 3, DELETED = 4}
const JOIN_ACTION := {JOIN = 7, CANCEL_JOIN = 8, JOIN_SUCCESS = 1}
const MESSAGE_TYPE := {
	NONE = 0, JOIN = 1, LEAVE = 2, KICK = 3, REQUEST = 4, CHAT_EMO = 5, CHAT_TEXT = 6, CREATE = 12, PROMOTE = 13,
	DEMOTE = 14, LEAGUE_NOTIFY_RESULT = 15, LEAGUE_RANK_CHANGE = 16, TOP_MEMBERS_DAILY = 17, TOP_MEMBERS_WEEKLY = 18,
	NEWS_DATE = 19, INACTIVE_MEMBERS = 20,
}
const APPLICATION_PROCESS := {NONE = 0, ACCEPT = 9, DECLINE = 10, GUILD_FULL = -2, USER_JOINED_OTHER_GUILD = -5}
const INVITATION_PROCESS := {ACCEPT = 11, DECLINE = 10}
const CREATION_INFO := {MAX_GUILD_NAME_LENGTH = 20, MAX_GUILD_DESCRIPTION_LENGTH = 100}
const ERROR_CODE := {
	INELIGIBLE_PLAYER = 4, SUCCESS = 1, NOT_ENOUGH_MONEY = 2, INVALID_NAME = 0, GUILD_FULL = -2, DUPLICATE_JOIN = -3,
	WAITING_TIME_TO_JOIN = -3, HAD_GUILD = -5, GUILD_NAME_EXISTED = -7, INELIGIBLE_USER = -9, GUILD_FULL_MAIL = -30,
}
const EVENT_KEY := {CANCEL_QUEST = "CANCEL_QUEST", GUILD_CONNECTED = "GUILD_CONNECTED"}
## port events (JS calls RoomScene directly): users' guild info {userId: {guildId, guildName, guildMedal,
## guildAvatar}}, league tokens earned (score)
const EVENT_USERS_INFO_UPDATE := "GUILD_USERS_INFO_UPDATE"
const EVENT_LEAGUE_SCORE_EARNED := "GUILD_LEAGUE_SCORE_EARNED"
const CACHE_KEY := {
	LAST_GUILD_LEVEL_NOTIFY = "LAST_GUILD_LEVEL_NOTIFY",  # _userId
	LAST_WEEKLY_WARNING_COUNT = "LAST_WEEKLY_WARNING_COUNT",  # _userId_guildId
	DONT_SHOW_CONTRIBUTE_WIDGET_THIS_WEEK = "DONT_SHOW_CONTRIBUTE_WIDGET_THIS_WEEK",  # days of sunday
}
## Protobuf.guild enums: ProtoEnum.guild.GuildQuestStatus / GuildContributionType / GuildQuestType /
## GuildQuestUpdateType / LeagueRankChangeType
const QUEST_STATUS := ProtoEnum.guild.GuildQuestStatus
const CONTRIBUTE_TYPE := ProtoEnum.guild.GuildContributionType
const QUEST_TYPE := ProtoEnum.guild.GuildQuestType
const QUEST_UPDATE_TYPE := ProtoEnum.guild.GuildQuestUpdateType

const CHAT_COOLDOWN := 5  # seconds
const MAX_CHAT_LENGTH := 50
const MAX_CHAT_HISTORY := 40
const MAX_NOTIFY_HISTORY := 40
const TIME_INCREASE_SCHEDULE := 5
const LOCATION_CODE_ALL := "00"
const MAX_MESSAGE_DISPLAY := 100
const FILTER_MESSAGES := {NONE = 0, ALL = 1, CHAT = 2, REQUEST = 3, LEAGUE = 4}

## TIME_TO_UPDATE_CHAT / TIME_TO_UPDATE_CHAT_ORIGINAL / ENABLE_CHAT_TIME change at runtime: static vars of GuildManager
## (a script with static vars can't be aliased as a const)

## GuildKickMemberResponse_Result
const KICK_RESULT := {
	KICK_SUCCESS = 1, ON_KICKED = 2, NOT_AUTHORIZED = -8, CANNOT_KICK_TOP3 = -9, CANNOT_KICK_HIGH_MEMBERSHOP = -10,
	CANNOT_KICK_GUILD_VICE = -11,
}
## GuildHelpDailyGiftResponse_RESULT
const HELP_RESULT := {SUCCESS = 1, HELPED = -3, ALREADY_DONE = -5}

## ica.protocol.guild.GuildLeagueRewardMilestoneStatus
const LEAGUE_MILESTONE_STATUS := FbsEnum.guild.GuildLeagueRewardMilestoneStatus
## GuildLeagueRankingGuildMilestone.RANK
const LEAGUE_RANK := {STAND_STILL = 0, PROMOTION = 1, RELEGATION = 2}
## GuildLeagueTierMessage.RANK_STATUS
const RANK_STATUS := {DOWN = -1, STAND_BY = 0, UP = 1}

## GUILD_CMD_ID: flatbuffer commands on the guild connection
const CMD := {
	SERVICE_LOGIN = 1,
	MINE_INFO = 2003, GUILDS = 2004, MEMBERS = 2005, MEMBER_INFO = 2002,
	JOIN = 2006, LEAVE = 2007, KICK = 2009,
	CREATE = 2008, EDIT = 2010,
	GET_APPLICATION_FORMS = 2011, BROWSE_APPLICATION_FORM = 2012,
	REQUEST_DAILY_GIFT = 2013, HELP_DAILY_GIFT = 2014, CLAIM_DAILY_GIFT = 2015,
	PROMOTE = 2017, DEMOTE = 2018,
	SEARCH_USER = 2019, INVITE_USER = 2020, GET_INVITATION_GUILD = 2021, BROWSE_INVITATION_GUILD = 2022,
	NOTIFIES = 2023, REQUESTS = 2024, CHATS = 2025, CHAT = 2016, UPDATE_CHAT = 2026, LEAGUE_RESULT_MESSAGES = 2036,
	REQUEST_SERVICE_INFO = 2027, ERROR = 2030, CHEAT = 2040,
	MY_LEAGUE = 2031, LEAGUE_RANKING = 2032, CLAIM_LEAGUE_REWARD = 2033, EARN_SCORE_LEAGUE = 2034,
	UPDATE_LEAGUE_INFO = 2035, CLAIM_LEAGUE_RANK_USER_REWARD = 2037,
}
const CMD_START_INDEX := 10000


static func getCmdIdCommon(id: int) -> int:
	return CMD_START_INDEX + id
