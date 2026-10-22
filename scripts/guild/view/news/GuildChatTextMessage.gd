## GuildChatTextMessage — ported from src/game/guild/view/guild-message/GuildChatTextMilestone.js
## (GuildChatTextMessage + GuildChatTextMessageMine / GuildChatTextMessageOther: the layout picked by isMe)
## A text chat bubble: avatar (online / leader icons), sender ("you" for me), time, the message.
class_name GuildChatTextMessage
extends GuildMessageMilestone

var _isMine := false
var _pnl: Control = null
var _txtMessage: Label = null
var _txtUserName: Label = null


static func createMessage(isMine: bool) -> GuildChatTextMessage:
	var m := GuildChatTextMessage.new()
	m._isMine = isMine
	m._build()
	return m


func _getCCSFile() -> String:
	return Ccs.GuildChatTextMessageMine if _isMine else Ccs.GuildChatTextMessageOther


func _initCCS() -> void:
	syncAllChild(_getCCSFile())
	_pnl = ui("_pnl")
	_txtMessage = ui("_txtMessage")
	_txtUserName = ui("_txtUserName")
	_bindCommon()
	_initAvatar()


func setInfo(info) -> void:
	if info == null:
		return
	_info = info
	var userId: int = info.getUserID()
	_txtTime.text = info.getTimeMessageString()
	_txtUserName.text = Localization.text("txt_you") if GuildUtils.isMe(userId) else info.getUserName()
	_setUserInfo(userId)
	_setMessage(info.getContent() if info else "")


func _setMessage(message: String) -> void:
	_txtMessage.text = message


func getMilestoneSize() -> Vector2:
	return _pnl.size
