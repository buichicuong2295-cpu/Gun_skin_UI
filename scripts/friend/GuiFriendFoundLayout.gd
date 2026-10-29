## GuiFriendFoundLayout — ported from src/game/friend/ui/GuiFriendFoundLayout.js (layout Res.GFriendFoundLayout)
## The user found by the search: avatar, name, "add friend". The node's origin is the row's bottom-left corner.
## setData: the avatar takes the user's HUD friend frame (initAvatarVIP).
class_name GuiFriendFoundLayout
extends BaseNode

var _id := -111
var avatar: Avatar = null
var _defaultFontSize := 0


func _init() -> void:
	super()
	syncAllChild(Res.GFriendFoundLayout)
	_defaultFontSize = Utility._settings(ui("labelName")).font_size
	avatar = GuiFriendListLayout.addAvatar(ui("imageAvatar"))
	var lb: Label = ui("labelBtnAddFriend")
	lb.text = Localization.text("txt_add_friend")
	if GC.DEFAULT_LANGUAGE == LangsConfig.RU:
		Utility._settings(lb).font_size = 20
	var btn: Control = ui("btnAddFriend")
	TextUtils.fitTextWidth(lb, btn.size.x * 0.85 * btn.scale.x)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnAddFriend"):
		FriendModule.getInstance().sendAddFriendRequest(_id)


func refresh() -> void:
	var f := FriendModule.getInstance().getData().getSearchedFriend(_id)
	if f:
		setData(f)


func setData(f: DataFriendModule.FriendSearch) -> void:
	_id = f.getId()
	var l: Label = ui("labelName")
	l.text = f.getDisplayName()
	Utility._settings(l).font_size = _defaultFontSize
	MeowUtils.formatName(l, 175)
	avatar = GuiFriendListLayout.replaceAvatarHud(ui("imageAvatar"), avatar, f.getHudId())  # setHudId
	avatar.updateAvatar(f.getAvatar())


func getId() -> int:
	return _id
