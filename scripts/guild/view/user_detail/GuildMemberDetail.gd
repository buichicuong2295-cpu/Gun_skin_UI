## GuildMemberDetail — ported from src/game/guild/view/user-detail/GuildMemberDetail.js (layout Ccs.GuildMemberDetail)
## A member's card next to the touched row: avatar, online state, leader crown, name, join date, gold, position,
## reborn badge; add friend (off for me / a friend), remove (my position above theirs and I can remove members,
## only in my guild) with a confirmation. Follows position changes (promote / demote).
## Shown by GuildDetailPopup / GuildWeeklyMemberContributePopup: add_child(popup) then showAt(point in the parent).
class_name GuildMemberDetail
extends PopupBehavior

const C := preload("res://scripts/guild/guild_constants.gd")
const TXT_GREEN := Color("#32541F")
const TXT_DISABLED := Color("#474747")

var _info: GuildMemberData = null
var _avatar: Avatar = null
var _rebornIcon: RebornArmorial = null


static func create() -> GuildMemberDetail:
	return GuildMemberDetail.new()


func _init() -> void:
	super()
	_initCCS()
	_initAvatar()
	_initPopup(60)  # _initBgr: addBlackLayer(this, 60)
	_initEvents()
	_initStates()
	_localize()


func _getCCSFile() -> String:
	return Ccs.GuildMemberDetail


func _initCCS() -> void:
	syncAllChild(_getCCSFile())


func ovr_rootNode() -> Control:
	return _rootNode


func _localize() -> void:
	var txtRemove := ui("_txtRemove") as Label
	var txtAddFriend := ui("_txtAddFriend") as Label
	txtRemove.text = Localization.text("txt_remove")
	txtAddFriend.text = Localization.text("txt_add_friend")
	TextUtils.fitTextWidth(txtRemove, (ui("_btnRemove") as Control).size.x * 0.9)
	TextUtils.fitTextWidth(txtAddFriend, (ui("_btnAddFriend") as Control).size.x * 0.9)


func _initAvatar(border: String = "") -> void:
	if is_instance_valid(_avatar):
		_avatar.queue_free()
	var holder := ui("_imgAvatar") as Control
	_avatar = Avatar.create("", Avatar.AVATAR_TYPE_SQUARE, border)
	holder.add_child(_avatar)
	holder.move_child(_avatar, 0)  # _imgOnline / _imgPosition (local z 1) stay above
	_avatar.position = holder.size * 0.5
	_avatar.adaptWithSize(holder.size.x, holder.size.y)


func _initEvents() -> void:
	(ui("_btnRemove") as BaseButton).pressed.connect(_onBtnRemoveClicked)
	(ui("_btnAddFriend") as BaseButton).pressed.connect(_onBtnAddFriendClicked)


func _initStates() -> void:
	(ui("_imgPanel") as Control).mouse_filter = Control.MOUSE_FILTER_STOP


func _onBtnRemoveClicked() -> void:
	var popupName := "PopupAskToRemove"
	if _info == null or has_node(popupName):
		return
	var message := Localization.text("txt_ask_to_remove_member").replace("@name@", _info.getUserName())
	var popup := PopupConfirmWithEmo.new()
	popup.name = popupName
	add_child(popup)
	popup.setMessage(message)
	popup.setEmo("emo_10.png")
	popup.runActionAppear()
	var info := _info
	popup.setYesFunc(func(): GuildNetworkHandler.getInstance().sendGuildKickMemberRequest(info.getGuildID(), info.getUserID()))


func _onBtnAddFriendClicked() -> void:
	(ui("_btnAddFriend") as BaseButton).disabled = true
	FriendModule.getInstance().sendAddFriendRequest(_info.getUserID())


func setInfo(info: GuildMemberData) -> void:
	if info == null:
		return
	_info = info
	var userId := info.getUserID()
	_avatar.setUserID(userId)
	var avatarUrl := AvatarModule.getInstance().checkAndSendAvatarReq(userId)
	if avatarUrl != "":
		_avatar.updateAvatar(avatarUrl)
	# TODO(GĐ4): Avatar.enableBigAvatarPopup (the big avatar popup is not ported)
	GuildLobbyUtils.setText(ui("_txtUserJoined"), Localization.text("txt_join") + ": " + info.getJoinedDateString())
	GuildLobbyUtils.setText(ui("_txtUserName"), MeowUtils.sortenString(info.getUserName(), 20, "..."))
	GuildLobbyUtils.setNumber(ui("_txtGold"), info.getUserGold())
	TextUtils.fitTextWidth(ui("_txtUserName") as Label, 200)
	TextUtils.fitTextWidth(ui("_txtUserPosition") as Label, 200)
	_setHud(info.getUserHudID())
	_setOnline(info.isOnline())
	_setPosition(info.getPosition())
	_setReborn(info.getUserLevelReborn())
	_updateBtnState(userId, info.getPosition())
	_setGuildInteract(info)


## the HUD's friend avatar frame: the avatar rebuilt with it (the JS new Avatar drops the url / user id set before:
## kept here)
func _setHud(hudId: int) -> void:
	var border := Avatar.getFriendAvatarFrame(hudId)
	if border == "":
		return
	var url := _avatar.getUrl() if is_instance_valid(_avatar) else ""
	var userId := _avatar.getUserID() if is_instance_valid(_avatar) else -1
	_initAvatar(border)
	_avatar.setUserID(userId)
	if url != "":
		_avatar.updateAvatar(url)


func _setOnline(isOnline: bool) -> void:
	Utility.reloadImageTexture(ui("_imgOnline") as Control, "icon_online.png" if isOnline else "icon_offline.png")


func _setPosition(position: int) -> void:
	var img := "gui_icon_leader.png" if position == C.MEMBER_POSITION.LEADER else ""
	var imgPosition := ui("_imgPosition") as Control
	imgPosition.visible = img != ""
	GuildLobbyUtils.setText(ui("_txtUserPosition"), GuildUtils.getGuildPositionString(position))
	if img != "":
		Utility.reloadImageTexture(imgPosition, img)


func _setReborn(level: int) -> void:
	if is_instance_valid(_rebornIcon):
		_rebornIcon.queue_free()
		_rebornIcon = null
	if level <= 0:
		return
	var box := ui("_imgBox") as Control
	_rebornIcon = RebornArmorial.new(level, RebornArmorial.TYPE_MINI, 0.7)
	box.add_child(_rebornIcon)
	# anchor (0, 0.5) at x = box.width * 0.17 + width * scale * 0.5 (the node's origin is its centre here)
	var w := _rebornIcon.getSize().x * 0.7
	_rebornIcon.position = Vector2(box.size.x * 0.17 + w * 0.5 + w * 0.5, box.size.y * (1 - 0.35))


func _updateBtnState(userId: int, position: int) -> void:
	var btnRemove := ui("_btnRemove") as BaseButton
	var btnAddFriend := ui("_btnAddFriend") as BaseButton
	var txtAddFriend := ui("_txtAddFriend") as Label
	btnRemove.visible = true
	btnAddFriend.visible = true
	setBtnEnabled(true, btnRemove, txtAddFriend, TXT_GREEN, Color.WHITE)
	setBtnEnabled(true, btnAddFriend, txtAddFriend, TXT_GREEN, Color.WHITE)
	if GuildUtils.isMe(userId):
		btnRemove.visible = false
		setBtnEnabled(false, btnAddFriend, txtAddFriend, TXT_GREEN, Color.WHITE)
		return
	var hasFriend := FriendModule.getInstance().getData().hasFriend(userId)
	setBtnEnabled(not hasFriend, btnAddFriend, txtAddFriend, TXT_GREEN, Color.WHITE)
	var module := GuildManager.getInstance()
	var guildInfo := module.getMyGuildInfo()
	if guildInfo == null:
		guildInfo = module.getGuildInfo(_info.getGuildID())
	var meInGuild := guildInfo.getMe() if guildInfo else null
	if meInGuild:
		btnRemove.visible = meInGuild.canRemoveMember() and GuildUtils.comparePosition(meInGuild.getPosition(), position)
	else:
		btnRemove.visible = false


func _setGuildInteract(info: GuildMemberData) -> void:
	if info == null:
		return
	var myGuild := GuildManager.getInstance().getMyGuildInfo()
	if myGuild and myGuild.getGuildID() != info.getGuildID():
		(ui("_btnRemove") as Control).visible = false


func setBtnEnabled(enable: bool, btn: BaseButton, txt: Label, txtColor: Color, txtShadow: Color) -> void:
	if btn == null:
		return
	btn.disabled = not enable
	Utility.setTextColor(txt, txtColor if enable else TXT_DISABLED)
	GuildLobbyUtils.setShadow(txt, txtShadow if enable else Color("#FFFFFF"))


func setPositionInGuild(position: int) -> void:
	var userId := _info.getUserID() if _info else -1
	_setPosition(position)
	_updateBtnState(userId, position)


func onChangePositionEvent(data) -> void:
	if _info == null or not (data is Dictionary):
		return
	if int(data.get("userID", 0)) != _info.getUserID():
		return
	if int(data.get("guildID", 0)) != _info.getGuildID():
		return
	setPositionInGuild(int(data.get("position", 1)))


## JS show(position): the card at `position` (this popup's coordinates = its parent's)
func showAt(position: Vector2 = Vector2.ZERO) -> void:
	_rootNode.position = position
	show_popup()


func _enter_tree() -> void:
	EventBus.addListenerToNode(self, CustomEvent.ON_GUILD_CHANGE_POSITION, onChangePositionEvent)


func _exit_tree() -> void:
	_onHideFunc()


func _onHideFunc() -> void:
	var popupInfo = GuildManager.getInstance().getGuildDetailPopup()
	if GuildLobbyUtils.isValid(popupInfo) and popupInfo.get(&"_memberDetailPopup") == self:
		popupInfo.set(&"_memberDetailPopup", null)


func getInfo() -> GuildMemberData:
	return _info
