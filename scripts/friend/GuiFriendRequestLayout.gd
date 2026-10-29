## GuiFriendRequestLayout — ported from src/game/friend/ui/GuiFriendRequestLayout.js (layout Res.GFriendRequestLayout)
## One friend request to me: avatar, name, "wants to be your friend", accept / decline.
## The node's origin is the row's bottom-left corner. The avatar takes the HUD friend frame (initAvatarHud).
class_name GuiFriendRequestLayout
extends BaseNode

const SIZE := Vector2(495, 106)

var _id := -111
var avatar: Avatar = null
var _defaultFontSize := 0


func _init() -> void:
	super()
	syncAllChild(Res.GFriendRequestLayout)
	if GC.DEFAULT_LANGUAGE == LangsConfig.MM:
		Utility._settings(ui("labelWannaAddFriend")).font_size = 23
		Utility._settings(ui("labelName")).font_size = 25
	_defaultFontSize = Utility._settings(ui("labelName")).font_size
	avatar = GuiFriendListLayout.addAvatar(ui("imageAvatar"))
	(ui("labelWannaAddFriend") as Label).text = Localization.text("txt_wanna_add_friend")


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnAccept"):
		FriendModule.getInstance().sendAcceptFriendRequest(_id)
	elif sender == ui("btnDecline"):
		FriendModule.getInstance().sendDenyFriendRequest(_id)


func refresh() -> void:
	setData(FriendModule.getInstance().getData().getRequest(_id))


func getId() -> int:
	return _id


func setData(request: DataFriendModule.FriendRequest) -> void:
	if request == null:
		return
	_id = request.getId()
	avatar = GuiFriendListLayout.replaceAvatarHud(ui("imageAvatar"), avatar, request.getHudId())  # setHudId
	avatar.updateAvatar(request.getAvatar())
	var l: Label = ui("labelName")
	l.text = request.getDisplayName()
	Utility._settings(l).font_size = _defaultFontSize
	MeowUtils.formatName(l, 175)


func setBackgroundVisible(v: bool) -> void:
	ui("imagePannelDark").visible = v
