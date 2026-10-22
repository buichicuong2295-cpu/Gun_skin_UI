## GuildNotifyMessage — ported from src/game/guild/view/guild-message/GuildNotifyMilestone.js (GuildNotifyMessage)
## A member event line (joined / left / kicked / created / promoted / demoted) on guild_notify_box.png.
class_name GuildNotifyMessage
extends GuildMessageMilestone

var _milestone: TextureRect = null
var _message: Label = null


func _initCCS() -> void:
	_milestone = TextureRect.new()
	_milestone.texture = ResMgr.getTexture("guild_notify_box.png")
	_milestone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := _milestone.texture.get_size() if _milestone.texture else Vector2(560, 50)
	_milestone.size = s
	_milestone.position = -s * 0.5
	add_child(_milestone)
	_message = GuildMessageMilestone.makeText("", 23)
	_milestone.add_child(_message)
	_placeMessage()


## at (w * 0.5, h * 0.55) Cocos, centred
func _placeMessage() -> void:
	var s := _milestone.size
	_message.reset_size()
	_message.position = Vector2(s.x * 0.5, s.y * 0.45) - _message.size * 0.5


func setInfo(info) -> void:
	if info == null:
		return
	_info = info
	var message := ""
	var userName: String = info.getUserName()
	var T := C.MESSAGE_TYPE
	match info.getType():
		T.JOIN:
			message = Localization.text("txt_guild_join").replace("@name@", userName)
		T.LEAVE:
			message = Localization.text("txt_guild_leave").replace("@name@", userName)
		T.KICK:
			message = Localization.text("txt_guild_user_kicked").replace("@name@", userName)
		T.CREATE:
			message = Localization.text("txt_guild_create").replace("@name@", userName)
		T.PROMOTE:
			message = Localization.text("txt_user_promote").replace("@name@", userName)
		T.DEMOTE:
			message = Localization.text("txt_user_demote").replace("@name@", userName)
	_message.text = message
	TextUtils.fitTextWidth(_message, _milestone.size.x * 0.9)
	_placeMessage()


func getMilestoneSize() -> Vector2:
	var size := _milestone.size
	return Vector2(size.x, size.y + 25)
