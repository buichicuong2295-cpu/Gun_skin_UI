## PopupBigAvatar — ported from src/game/room/ui/interact/PopupBigAvatar.js (layout PopupBigAvatar.tscn): a big avatar
## in its membership frame (frame_big_avatar_member_ship_<0..6>). Members browse the room's players (left / right or
## the avatars row); others see the lock panel and "pay" opens the membership popup.
## TODO(GĐ3): BI log popup_zoom_avatar
class_name PopupBigAvatar
extends BaseNode

const AVATAR_HIGH_RES := 512  # _imgAvatar is 462 px: the ~512 px social avatar, not the small one blown up
const MAX_LEVEL := 6
const MAX_USERS := 4
const FRAME_PREFIX := "frame_big_avatar_member_ship_"
const ITEM_SPACING := 110.0
const POPUP_NAME := "PopupBigAvatar"

var _lockedUserInfo = null
var _initialUserInfo = null
var _onUserChange := Callable()
var _userAvatars: Array = []  # InteractPopup.InteractUserAvatar
var _currentSelectedUser = null
var _currentSelectedIndex := -1
var _avatar: Avatar
var _layoutRoot: Control


## showPopup({userInfo (locked), initialUserInfo, onUserChange, parent}): one at a time
static func showPopup(opts: Dictionary = {}) -> PopupBigAvatar:
	var parent: Node = opts.get("parent", null)
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null:
		return null
	var old := parent.get_node_or_null(POPUP_NAME)
	if old is PopupBigAvatar:
		return old
	var p := PopupBigAvatar.new(opts.get("userInfo"), opts.get("initialUserInfo"))
	p.name = POPUP_NAME
	if opts.get("onUserChange") is Callable:
		p._onUserChange = opts["onUserChange"]
	p.z_index = 210
	parent.add_child(p)
	p._refresh()
	ActionGame.showPopup(p._layoutRoot)
	return p


func _init(lockedUserInfo = null, initialUserInfo = null) -> void:
	super()
	_lockedUserInfo = lockedUserInfo
	_initialUserInfo = initialUserInfo
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	syncAllChild("res://scenes/ccs/game/freemode/interact/PopupBigAvatar.tscn")
	_layoutRoot = ui("_layoutRoot")
	_layoutRoot.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.name = "_bgr"
	dim.color = Color8(0, 0, 0, 200)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e): if InteractPopup._isClick(e): hide_())  # _closeOnTouch on _bgr
	add_child(dim)
	move_child(dim, 0)
	_initAvatar()
	_initPanelUsers()
	# _fixTouchZOrder: in _layoutRoot _panelLock 2 < _imgFrameMemberShip 3 (the frame draws over the lock panel,
	# it ignores the mouse so _btnPay still gets the picks) < _btnClose 4; _btnPay 3 in _panelLock
	CCZOrder.setLocalZOrder(ui("_btnClose"), 4)
	CCZOrder.setLocalZOrder(ui("_imgFrameMemberShip"), 3)
	CCZOrder.setLocalZOrder(ui("_panelLock"), 2)
	CCZOrder.setLocalZOrder(ui("_btnPay"), 3)
	(ui("_pnlTab") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE  # an empty panel, no touch in Cocos
	for n in ["_layoutBtnLeft", "_layoutBtnRight"]:
		var b: Control = ui(n)
		b.mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_layoutBtnLeft") as Control).gui_input.connect(func(e): if InteractPopup._isClick(e): _switchUser(-1))
	(ui("_layoutBtnRight") as Control).gui_input.connect(func(e): if InteractPopup._isClick(e): _switchUser(1))


func _initAvatar() -> void:
	var holder: Control = ui("_imgAvatar")
	_avatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE)
	_avatar.name = "_avatar"
	_avatar.setBoxSizing(Avatar.BoxSizing.NonBorder)
	_avatar.position = holder.size * 0.5
	_avatar.adaptWithSize(holder.size.x, holder.size.y)
	CCZOrder.addChild(holder, _avatar, 1)


func _isInRoom() -> bool:
	return RoomScene.instance != null


func _initPanelUsers() -> void:
	if _lockedUserInfo != null or not _isInRoom():
		return
	var node: Control = ui("_nodeAvatars")
	for i in MAX_USERS:
		var ua := InteractPopup.InteractUserAvatar.new()
		ua.visible = false
		ua.clicked.connect(onClickedUserAvatar)
		node.add_child(ua)
		_userAvatars.append(ua)


func _refresh() -> void:
	var isMember := MemberShipModule.getInstance().isActive()
	var canBrowse := isMember and _isInRoom() and _lockedUserInfo == null
	(ui("_panelLock") as CanvasItem).visible = not isMember
	(ui("_pnlAvatars") as CanvasItem).visible = canBrowse
	(ui("_layoutBtnLeft") as CanvasItem).visible = canBrowse
	(ui("_layoutBtnRight") as CanvasItem).visible = canBrowse
	if canBrowse:
		refreshPanelUsers()
	else:
		var info = _lockedUserInfo if _lockedUserInfo != null else _initialUserInfo
		_showUserInfo(info if info != null else LobbyModule.getInstance().getMyUserInfo())


## refreshPanelUsers: the room's players (me first); the initial one (or the first) is shown
func refreshPanelUsers() -> void:
	var room := RoomScene.instance
	if room == null or _userAvatars.is_empty():
		return
	var users := []
	for p in room.listPlayers:
		if p.userInfo:
			users.append(p.userInfo)
	if users.is_empty():
		return
	var me := RoomModule.getInstance().myUserId
	users.sort_custom(func(a, b): return a["userId"] == me and b["userId"] != me)
	for ua in _userAvatars:
		ua.visible = false
	for i in mini(users.size(), _userAvatars.size()):
		_userAvatars[i].visible = true
		_userAvatars[i].setUserInfo(users[i])
		_userAvatars[i].setSelected(false)
	_layoutUserAvatars()
	var first = null
	if _initialUserInfo != null:
		for ua in _visible():
			if ua.getUserId() == int(_initialUserInfo.get("userId", -1)):
				first = ua
	if first == null and not _visible().is_empty():
		first = _visible()[0]
	if first:
		onClickedUserAvatar(first)


func _visible() -> Array:
	return _userAvatars.filter(func(u): return u.visible)


func _layoutUserAvatars() -> void:
	var vis := _visible()
	for i in vis.size():
		vis[i].position = Vector2((i - (vis.size() - 1) / 2.0) * ITEM_SPACING, 0)  # layoutHorizontal around (0, 0)
	var one := vis.size() <= 1
	(ui("_layoutBtnLeft") as CanvasItem).visible = not one
	(ui("_layoutBtnRight") as CanvasItem).visible = not one


func onClickedUserAvatar(ua) -> void:
	if ua == null or ua.isSelected() or ua.getUserInfo() == null:
		return
	if _currentSelectedUser and is_instance_valid(_currentSelectedUser):
		_currentSelectedUser.setSelected(false)
	ua.setSelected(true)
	_currentSelectedUser = ua
	_currentSelectedIndex = _visible().find(ua)
	_showUserInfo(ua.getUserInfo())
	if _onUserChange.is_valid():
		_onUserChange.call(ua.getUserInfo())


func getCurrentUserId() -> int:
	return _currentSelectedUser.getUserId() if _currentSelectedUser and is_instance_valid(_currentSelectedUser) else -1


## _showUserInfo(info): the avatar (or AvatarModule's by user id) and the membership frame of its level
func _showUserInfo(info) -> void:
	if info == null:
		return
	var uid := int(info.get("userId", 0))
	var url := str(info.get("avatar", ""))
	if url == "" and uid != 0:
		url = AvatarModule.getInstance().checkAndSendAvatarReq(uid)
	_avatar.updateAvatar(Avatar.upgradeUrlResolution(url, AVATAR_HIGH_RES))
	var level := int(info.get("memberShipLevel", info.get("membershipLevel", 0)))
	_updateMemberShipFrame(level)


func _updateMemberShipFrame(level: int) -> void:
	var img: TextureRect = ui("_imgFrameMemberShip")
	img.visible = true
	Utility.reloadImageTexture(img, FRAME_PREFIX + str(clampi(level, 0, MAX_LEVEL)) + ".png")


func _switchUser(diff: int) -> void:
	var vis := _visible()
	if vis.size() <= 1:
		return
	onClickedUserAvatar(vis[posmod(_currentSelectedIndex + diff, vis.size())])


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnClose"):
		hide_()
	elif sender == ui("_btnPay"):
		MemberShipModule.getInstance().showPopup()
		hide_()


func hide_() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	ActionGame.hidePopup(_layoutRoot, queue_free)
