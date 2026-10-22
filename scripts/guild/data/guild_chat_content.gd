## GuildChatContent — ported from src/game/guild/data/GuildMessage.js (GuildChatContent)
## A chat message (text or emo): a GuildMessage with content.
class_name GuildChatContent
extends GuildMessage

var _content := ""


static func createChat(messageId: String, userId: int, userName: String, time: float, type: int, content: String) -> GuildChatContent:
	var info := GuildChatContent.new()
	info.setTime(time)
	info.setType(type)
	info.setUserID(userId)
	info.setMessageID(messageId)
	info.setUserName(userName)
	info.setContent(content)
	return info


## ica.protocol.guild.GuildChatMessage (FlatBuf dict)
static func createFromFlatBuffer(b: Dictionary) -> GuildChatContent:
	return createChat(str(b.get("chatID", "")), int(b.get("userID", 0)), str(b.get("userName", "")),
		float(b.get("time", 0)), int(b.get("type", 0)), str(b.get("content", "")))


func getContent() -> String: return _content
func setContent(content: String) -> void: _content = content
