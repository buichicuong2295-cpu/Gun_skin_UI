## GuiFriendListLayout — ported from src/game/friend/ui/GuiFriendListLayout.js (layout Res.GFriendListLayout, 500×106)
## One friend row: avatar, flag, name, gold, online dot, and one gift button: take the gifts they sent (count),
## send free gold, or send a heart / ring (GuiFriendGift). Tap on the row: friend info.
## The node's origin is the row's bottom-left corner (Cocos layout origin).
## Call (in a room: invite an online friend not here, 10 s cooldown shown on the button) / join (in the lobby: the
## friend's room has a seat) per the list's state (GuiFriendListLayer.STATE_CALL_JOIN_ROOM).
## Streak: StreakFireIcon (room session's class, found at runtime) at nodeStreakIcon, scale 0.8.
## The row's avatar keeps the default square frame: initAvatarHud reads the HUD frame but builds the Avatar with
## `undefined` (JS). TODO(GĐ4): big avatar popup.
class_name GuiFriendListLayout
extends BaseNode

const SIZE := Vector2(500, 106)

var _id := -111
var _friendData: DataFriendModule.FriendInfo = null
var _guiFriendListLayer = null
var avatar: Avatar = null
var _callWaiting := false


func _init() -> void:
	super()
	syncAllChild(Res.GFriendListLayout)
	avatar = addAvatar(ui("imageAvatar"))
	(ui("btnInfo") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE  # the list's item_clicked opens the info
	ui("btnCall").visible = false
	ui("btnJoin").visible = false
	for n in ["labelName", "labelGold"]:
		var l: Label = ui(n)
		l.clip_text = false
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
	if GC.DEFAULT_LANGUAGE in [LangsConfig.IN, LangsConfig.RU]:
		Utility._settings(ui("labelGold")).font_size = 22
	elif GC.DEFAULT_LANGUAGE == LangsConfig.TH:
		Utility._settings(ui("labelGold")).font_size = 25
	Utility._settings(ui("labelNumGifts")).font = Utility.getNumberFont()


## left edge at x in the parent (width parentW), keeping the node's anchors (valid before the first layout pass)
static func setLeft(n: Control, x: float, parentW: float) -> void:
	var w := n.offset_right - n.offset_left
	n.offset_left = x - n.anchor_left * parentW
	n.offset_right = n.offset_left + w + (n.anchor_left - n.anchor_right) * parentW


## a square avatar filling an image of the layout (initAvatar); border: a HUD frame ("" = the default square one)
static func addAvatar(img: Control, border: String = "", url: String = "") -> Avatar:
	var a := Avatar.create(url, Avatar.AVATAR_TYPE_SQUARE, border)
	img.add_child(a)
	var sz := Vector2(img.offset_right - img.offset_left, img.offset_bottom - img.offset_top)
	a.position = sz * 0.5
	a.adaptWithSize(sz.x * img.scale.x, sz.y * img.scale.y)
	return a


## initAvatarVIP / initAvatarHud(hudId): the avatar rebuilt with the HUD's friend frame, the url kept
static func replaceAvatarHud(img: Control, old: Avatar, hudId: int) -> Avatar:
	var url := old.getUrl() if is_instance_valid(old) else ""
	if is_instance_valid(old):
		old.get_parent().remove_child(old)
		old.queue_free()
	return addAvatar(img, Avatar.getFriendAvatarFrame(hudId), url)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnSendFreeGold"):
		FriendModule.getInstance().sendFriendGiveGiftRequest(_id, FriendModule.GIFT_FREE_GOLD)
	elif sender == ui("btnSendGift"):
		FriendModule.getInstance().showGuiFriendGiftInFriendList(_id)
	elif sender == ui("btnTakeGift"):
		FriendModule.getInstance().sendFriendTakeGiftRequest(_id)
	elif sender == ui("btnCall"):
		onBtnCallClicked()
	elif sender == ui("btnJoin"):
		onBtnJoinClicked()


func onBtnInfoClicked() -> void:
	FriendModule.getInstance().showGuiFriendInfoInFriendList(_id)
	FriendModule.getInstance().hideGuiFriendGift()


func refresh() -> void:
	setData(FriendModule.getInstance().getData().getFriend(_id))


func getId() -> int:
	return _id


## global (canvas) positions used by the gift popup / reward fly-ups
func getGiftPosition() -> Vector2:
	var b: Control = ui("btnSendGift")
	return b.get_global_transform_with_canvas() * (b.size * 0.5)


func getAvatarPosition() -> Vector2:
	var a: Control = ui("imageAvatar")
	return a.get_global_transform_with_canvas() * (a.size * 0.5)


func getPositionCell() -> Vector2:
	var d: Control = ui("imagePannelDark")
	return d.get_global_transform_with_canvas() * (d.size * 0.5)


func setData(friend: DataFriendModule.FriendInfo) -> void:
	if friend == null:
		return
	_friendData = friend
	_id = friend.getId()
	name = "_friendItem%d" % _id
	avatar.updateAvatar(friend.getAvatar())
	setUserName(friend.getDisplayName())
	setGold(friend.getGold())
	setNumGifts(friend.getToMeGiftCnt())
	for n in ["btnSendFreeGold", "btnTakeGift", "btnSendGift"]:
		(ui(n) as BaseButton).disabled = false
		ui(n).visible = false
	if friend.hasGift():
		ui("btnTakeGift").visible = true
	elif friend.canSendFreeGold():
		ui("btnSendFreeGold").visible = true
	else:
		ui("btnSendGift").visible = true
		(ui("btnSendGift") as BaseButton).disabled = not friend.canSendGift()
	setCountry(friend.getCountry())
	setStreak(friend.getStreak())
	ui("imageOnlineDot").visible = friend.getCurrentStatus().isOnline()
	ui("btnCall").visible = false
	ui("btnJoin").visible = false
	if _guiFriendListLayer and is_instance_valid(_guiFriendListLayer):
		setStateBtnCallJoinRoom(_guiFriendListLayer.getStateCallJoinRoom())


func setUserName(n: String) -> void:
	var l: Label = ui("labelName")
	l.text = MeowUtils.sortenString(n, 10, "...")
	Utility._settings(l).font_size = 32
	l.remove_meta(&"_defaultFontSize")
	TextUtils.fitTextWidth(l, 136)


func setGold(gold: float) -> void:
	var l: Label = ui("labelGold")
	l.text = MeowUtils.formatNumber(gold, 13, true)
	TextUtils.fitTextWidth(l, 180)
	var w := l.get_minimum_size().x * l.scale.x
	# the label grows with its text: anchor the icon on the label's left edge
	var icon: Control = ui("imageGold")
	var iw := icon.offset_right - icon.offset_left
	icon.anchor_left = 0
	icon.anchor_right = 0
	icon.offset_left = w + 5
	icon.offset_right = w + 5 + iw


func setNumGifts(v: int) -> void:
	(ui("labelNumGifts") as Label).text = "99+" if v > 99 else str(v)


func setBackgroundVisible(v: bool) -> void:
	ui("imagePannelDark").visible = v


func setBtnInfoEnabled(_enabled: bool) -> void:
	pass  # the row tap comes from the list


## flag before the name when the country has one
func setCountry(country: int) -> void:
	var flag: Control = ui("imageFlag")
	var nameLabel: Control = ui("labelName")
	var file := GameUtils.getFlag(country)
	var fx := flag.anchor_left * SIZE.x + flag.offset_left
	if file != "":
		flag.visible = true
		Utility.reloadImageTexture(flag, file)
		setLeft(nameLabel, fx + (flag.offset_right - flag.offset_left) + 5, SIZE.x)
	else:
		flag.visible = false
		setLeft(nameLabel, fx, SIZE.x)


var _streakIcon: Node = null


## the fire with the streak count when the friend has a streak
func setStreak(streak: int) -> void:
	if _streakIcon == null:
		var cls := NotifyUtil.globalClass("StreakFireIcon")
		if cls == null:
			return
		_streakIcon = cls.call(&"create")
		_streakIcon.name = "_streakIcon"
		_streakIcon.scale = Vector2(0.8, 0.8)
		(ui("nodeStreakIcon") as Node).add_child(_streakIcon)  # name map taken before, the icon's own names do not leak
	_streakIcon.visible = streak > 0
	if streak > 0:
		_streakIcon.setNumber(streak)


func setGuiFriendListLayer(layer) -> void:
	_guiFriendListLayer = layer


# ──────────────────────── Call / join (invite friend to board) ────────────────────────

func setStateBtnCallJoinRoom(state: int) -> void:
	ui("btnCall").visible = false
	ui("btnJoin").visible = false
	if _friendData == null or not InviteFriendToBoardModule.getInstance().isFeatureUnlocked():
		return
	match state:
		GuiFriendListLayer.STATE_CALL_JOIN_ROOM.CALLABLE:
			if _isCallable():
				ui("btnCall").visible = true
				_checkLastTimeInviteCall()
		GuiFriendListLayer.STATE_CALL_JOIN_ROOM.JOINABLE:
			if _isJoinable():
				ui("btnJoin").visible = true
				_setGrayScaleBtn("btnJoin", false)


## online and not already in my room
func _isCallable() -> bool:
	var online := _friendData.getCurrentStatus().isOnline()
	var here := false
	if RoomScene.instance and RoomScene.instance.has_method(&"getUserById"):
		here = RoomScene.instance.getUserById(_friendData.getId()) != null
	return online and not here


## online, in a room with a free seat, and I am not in a room
func _isJoinable() -> bool:
	var st := _friendData.getCurrentStatus()
	var r := st.getRoomInfo()
	return st.isOnline() and r != null and st.isInGame() and r.hasAvailableSeat() and RoomScene.instance == null


func onBtnCallClicked() -> void:
	InviteFriendToBoardModule.getInstance().sendIngameInviteCallFromRequest(_id)
	_callWaiting = true
	_setGrayScaleBtn("btnCall", true)


func onBtnJoinClicked() -> void:
	if _friendData == null:
		return
	var r := _friendData.getCurrentStatus().getRoomInfo()
	if r == null:
		return
	_setGrayScaleBtn("btnJoin", true)
	InviteFriendToBoardModule.getInstance().joinRoom(r)


## CALL_FROM answered: the call cooldown starts
func onResponseLogicBtnCall() -> void:
	_callWaiting = false
	_checkLastTimeInviteCall()


func _checkLastTimeInviteCall() -> void:
	set_process(true)


## the call button counts down the seconds until the next call
func _process(_dt: float) -> void:
	if _callWaiting or not ui("btnCall").visible:
		set_process(false)
		return
	var last := InviteFriendToBoardModule.getInstance().getLastTimeCallFriend(_id)
	var next := last + int(InviteFriendToBoardModule.DELAY_TIME_CALL * 1000)
	var now := Time.get_ticks_msec()
	var label: Label = ui("labelCall")
	if last == 0 or now >= next:
		set_process(false)
		_setGrayScaleBtn("btnCall", not _isCallable())
		label.text = Localization.text("txt_call")
		ui("imageCall").visible = true
		label.visible = false
		return
	_setGrayScaleBtn("btnCall", true)
	label.text = str((next - now) / 1000)
	ui("imageCall").visible = false
	label.visible = true


func _setGrayScaleBtn(n: String, gray: bool) -> void:
	GameUtils.setGrayScaleEnabled(ui(n), gray)
	(ui(n) as BaseButton).disabled = gray
