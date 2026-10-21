## GuildMessageFactory — ported from src/game/guild/view/guild-message/GuildMessageMilestone.js
## (GuildMessageMilestone.create) The row of a guild message by type (mine / others' layouts for chats and requests).
extends RefCounted

const C := preload("res://scripts/guild/guild_constants.gd")


static func create(type: int, userId: int) -> GuildMessageMilestone:
	var isMe := GuildUtils.isMe(userId)
	var T := C.MESSAGE_TYPE
	match type:
		T.JOIN, T.LEAVE, T.KICK, T.CREATE, T.PROMOTE, T.DEMOTE:
			return GuildNotifyMessage.new()._build()
		T.REQUEST:
			return (GuildRequestMessageMine.new() if isMe else GuildRequestMessageOther.new())._build()
		T.CHAT_EMO:
			return GuildChatEmoMessage.createMessage(isMe)
		T.CHAT_TEXT:
			return GuildChatTextMessage.createMessage(isMe)
		T.LEAGUE_NOTIFY_RESULT:
			return GuildLeagueNotifyMilestone.new()._build()
		T.TOP_MEMBERS_DAILY, T.TOP_MEMBERS_WEEKLY:
			return GuildTopMemberPanel.new()._build()
		T.NEWS_DATE:
			return GuildNewsDateWidget.new()._build()
		T.LEAGUE_RANK_CHANGE:
			return GuildRankChangeMessageWidget.new()._build()
		T.INACTIVE_MEMBERS:
			return GuildInactiveMemberPanel.new()._build()
	return GuildNotifyMessage.new()._build()
