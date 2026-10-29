## GuiFriendInfoLayer — ported from src/game/friend/ui/GuiFriendInfoLayer.js (layout Res.GFriendInfoLayer)
## A friend's card over the friends list: avatar, flag, name, id, level, gold, gems, send a message, delete (confirm).
## Full-screen dim; a tap outside the card closes it. The avatar takes the friend's HUD frame (initAvatarHud).
class_name GuiFriendInfoLayer
extends BaseNode

var _id := -111
var avatar: Avatar = null
var textGoldWithIcon: TextWithIcon = null
var textDiamondWithIcon: TextWithIcon = null
var _bgr: ColorRect = null


func _init() -> void:
	super()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bgr = ColorRect.new()
	_bgr.color = Color(0, 0, 0, 1 / 255.0)  # UIUtils.addBlackLayer(this, 1): only takes the taps
	_bgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bgr.mouse_filter = Control.MOUSE_FILTER_STOP
	_bgr.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			FriendModule.getInstance().hideGuiFriendInfo())
	add_child(_bgr)
	syncAllChild(Res.GFriendInfoLayer)
	_rootNode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(ui("imagePanel") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	avatar = GuiFriendListLayout.addAvatar(ui("imageAvatar"))
	(ui("labelSendMessage") as Label).text = Localization.text("txt_send_message")
	(ui("labelDelete") as Label).text = Localization.text("txt_delete_friend")
	TextUtils.fitTextWidth(ui("labelSendMessage"), (ui("btnSendMessage") as Control).size.x - 20)
	TextUtils.fitTextWidth(ui("labelDelete"), (ui("btnDelete") as Control).size.x - 20)
	var panel: Control = ui("imagePanel")
	var send: Control = ui("btnSendMessage")
	var del: Control = ui("btnDelete")
	textGoldWithIcon = _createTextResource("common_small_gold.png")
	textDiamondWithIcon = _createTextResource("common_small_diamond.png")
	panel.add_child(textGoldWithIcon)
	panel.add_child(textDiamondWithIcon)
	# 75 above the buttons (Cocos y up)
	textGoldWithIcon.position = InventoryItemUI._anchorCenter(send) - Vector2(0, 75)
	textDiamondWithIcon.position = InventoryItemUI._anchorCenter(del) - Vector2(0, 75)


static func _createTextResource(icon: String) -> TextWithIcon:
	var t := TextWithIcon.createIconFirst("", icon, 35, Utility.getNumberFont())
	t.setColor(Color8(252, 248, 84))
	t.enableOutline(Color8(187, 95, 6), 1)
	return t


func _ready() -> void:
	FriendModule.getInstance().setGuiFriendInfoLayer(self)


func _exit_tree() -> void:
	if FriendModule.getInstance().guiFriendInfoLayer == self:
		FriendModule.getInstance().setGuiFriendInfoLayer(null)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnClose"):
		runActionDisappear()
	elif sender == ui("btnSendMessage"):
		FriendModule.getInstance().showGuiSendMessage(_id)
	elif sender == ui("btnDelete"):
		showPopupDeleteFriend()


func getId() -> int:
	return _id


func refresh(friendId: int = -111) -> void:
	var friend := FriendModule.getInstance().getData().getFriend(friendId if friendId != -111 else _id)
	if friend == null:
		return
	_id = friend.getId()
	(ui("labelId") as Label).text = Localization.text("txt_id") + ": " + str(_id)
	var nameLabel: Label = ui("labelName")
	nameLabel.text = friend.getDisplayName()
	MeowUtils.formatName(nameLabel, 200, 12)
	(ui("labelLevel") as Label).text = Localization.text("txt_level") + ": " + MeowUtils.formatNumber(friend.getLevel(), 13, true)
	textGoldWithIcon.setString(MeowUtils.formatNumber(friend.getGold(), 8, true))
	textDiamondWithIcon.setString(MeowUtils.formatNumber(friend.getGems(), 8, true))
	avatar = GuiFriendListLayout.replaceAvatarHud(ui("imageAvatar"), avatar, friend.getHudId())  # setHudId
	avatar.updateAvatar(friend.getAvatar())
	setFlag(friend.getCountry())


func setFlag(country: int) -> void:
	var flag: Control = ui("imageFlag")
	var nameLabel: Control = ui("labelName")
	var file := GameUtils.getFlag(country)
	var panel: Control = ui("imagePanel")
	var pw := panel.offset_right - panel.offset_left
	var fx := flag.anchor_left * pw + flag.offset_left
	if file != "":
		flag.visible = true
		Utility.reloadImageTexture(flag, file)
		GuiFriendListLayout.setLeft(nameLabel, fx + (flag.offset_right - flag.offset_left) + 7, pw)
	else:
		flag.visible = false
		GuiFriendListLayout.setLeft(nameLabel, fx, pw)


## the card centred at a canvas point (JS setPanelPosition in the layer)
func setPanelGlobalCentre(p: Vector2) -> void:
	var panel: Control = ui("imagePanel")
	var win := GameUtils.getWinSize(self)
	var half := Vector2(panel.offset_right - panel.offset_left, panel.offset_bottom - panel.offset_top) * 0.5
	p.y = clampf(p.y, half.y, win.y - half.y)
	# the root is a zero-size node at the screen's bottom-left; the panel's anchors stay on it
	var local := _rootNode.get_global_transform_with_canvas().affine_inverse() * p
	panel.offset_left = local.x - half.x
	panel.offset_right = local.x + half.x
	panel.offset_top = local.y - half.y
	panel.offset_bottom = local.y + half.y


func runActionAppear(_node = null, _callback: Callable = Callable()) -> void:
	visible = true
	var panel: Control = ui("imagePanel")
	panel.pivot_offset = panel.size * 0.5
	ActionGame.doZoomIn(panel, 0.0, Callable())


func runActionDisappear() -> void:
	ActionGame.hidePopup(ui("imagePanel"), queue_free)


func showPopupDeleteFriend() -> void:
	PopupManager.showPopupConfirm("popup_delete_friend", Localization.text("FRIEND_DELETE_CONFIRM"), "emo_6.png",
		func(): FriendModule.getInstance().sendDeleteFriendRequest(_id))
