## GuildInactiveMemberWidget — ported from src/game/guild/view/guild-news/GuildNewsComponentWidget.js
## (GuildInactiveMemberWidget) An inactive member row of the daily news: avatar, name, last online.
## The row is centred on this node's origin (JS setContainer, anchor 0.5).
class_name GuildInactiveMemberWidget
extends BaseNode

var _avatar: Avatar = null


static func create() -> GuildInactiveMemberWidget:
	var w := GuildInactiveMemberWidget.new()
	w.syncAllChild(Ccs.GuildInactiveMemberWidget)
	GuildMessageMilestone.restoreCcsTexture(w.ui("_imgMilestone"), "guild-news/tab_1.png")
	var holder: Control = w.ui("_avatar")
	w._avatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE)
	w._avatar.position = holder.size * 0.5
	w._avatar.adaptWithSize(holder.size.x, holder.size.y)
	holder.add_child(w._avatar)
	return w


func getHeight() -> float:
	return (ui("_root") as Control).size.y


func setMemberData(data: GuildMemberData) -> void:
	_avatar.setUserID(data.getUserID(), true)
	_avatar.updateAvatar(AvatarModule.getInstance().checkAndSendAvatarReq(data.getUserID()))
	(ui("_txtUserName") as Label).text = data.getUserName()
	(ui("_txtOffline") as Label).text = data.getLastOnlineString()
