## GuildChatEmoMessage — ported from src/game/guild/view/guild-message/GuildChatEmoMilestone.js
## (GuildChatEmoMessage + GuildChatEmoMessageMine / GuildChatEmoMessageOther: the layout picked by isMe)
## An emoticon chat bubble: avatar (online / leader icons), sender ("you" for me), time, the emo (emo_1 if unknown).
class_name GuildChatEmoMessage
extends GuildMessageMilestone

var _isMine := false
var _pnl: Control = null
var _imgEmo: Control = null
var _txtUserName: Label = null


static func createMessage(isMine: bool) -> GuildChatEmoMessage:
	var m := GuildChatEmoMessage.new()
	m._isMine = isMine
	m._build()
	return m


func _getCCSFile() -> String:
	return Ccs.GuildChatEmoMessageMine if _isMine else Ccs.GuildChatEmoMessageOther


func _initCCS() -> void:
	syncAllChild(_getCCSFile())
	_pnl = ui("_pnl")
	_imgEmo = ui("_imgEmo")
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
	_setEmo(info.getContent() if info else "")


func _setEmo(emo: String) -> void:
	if emo == "" or ResMgr.getTexture(emo) == null:
		emo = "emo_1.png"
	Utility.reloadImageTexture(_imgEmo, emo)


func getMilestoneSize() -> Vector2:
	return _pnl.size
