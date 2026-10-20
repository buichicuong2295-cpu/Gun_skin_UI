## GuiInvitationToBoard — ported from src/game/room/invite-friend-to-board/ui/GuiInvitationToBoard.js
## (layout Res.GuiInvitationToBoard): "<friend> invites you to their table" card sliding in at the top left,
## accept / decline (declined by itself after the call time); the answer shows accepted / declined, an accepted call
## joins the room (or a subscriber such as a mini-game takes it), failures toast.
## While shown the invitation queue is locked; leaving early puts the invitation back on top.
## The node's origin is the card's bottom-left corner.
class_name GuiInvitationToBoard
extends BaseNode

const COLOR_DECLINE := Color("#A70000")
const COLOR_ACCEPT := Color("#1FA700")

var _data: InviteFriendToBoardModule.Invitation = null
var _avatar: Avatar = null
var _isRunning := false
var _autoDecline: SceneTreeTimer = null


static func showInvitation(parent: Node, data: InviteFriendToBoardModule.Invitation, duration: float) -> GuiInvitationToBoard:
	var g := GuiInvitationToBoard.new()
	g.name = "GuiInvitationToBoard"
	g.z_index = 100
	parent.add_child(g)
	g.setData(data)
	var win := GameUtils.getWinSize(g)
	var root: Control = g.ui("_layoutRoot")
	var h := root.offset_bottom - root.offset_top
	g.position = Vector2(10, 50 + h)  # Cocos (10, win.h - h - 50), y up
	g.runActionAppear(duration)
	return g


func _init() -> void:
	super()
	syncAllChild(Res.GuiInvitationToBoard)
	_avatar = GuiFriendListLayout.addAvatar(ui("_imgAvatar"))
	ui("_imgAcceptLoading").visible = false
	ui("_imgDeclineLoading").visible = false
	ui("_txtStatus").visible = false
	(ui("_layoutRoot") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("_txtDescription") as Label).text = Localization.text("txt_invite_friend_to_board_invitation_desc")
	(ui("_txtDecline") as Label).text = Localization.text("txt_decline")
	(ui("_txtAccept") as Label).text = Localization.text("txt_accept")


func _exit_tree() -> void:
	if _isRunning:
		var m := InviteFriendToBoardModule.getInstance()
		m.unlockPoolInvitation()
		m.addInvitationToTop(_data)
		if m.getCurrentGuiInvitation() == self:
			m.setCurrentGuiInvitation(null)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnAccept"):
		_onBtnAcceptClick()
	elif sender == ui("_btnDecline"):
		_onBtnDeclineClick()


## AsyncButtonLogic: the button waits (spinner) for the answer, the other one greys out
func _wait(btn: String, other: String) -> void:
	(ui(btn) as BaseButton).disabled = true
	ui("_img%sLoading" % btn.trim_prefix("_btn")).visible = true
	ui("_txt%s" % btn.trim_prefix("_btn")).visible = false
	GameUtils.setGrayScaleEnabled(ui(other), true)
	(ui(other) as BaseButton).disabled = true


func _onBtnAcceptClick() -> void:
	_autoDecline = null
	_wait("_btnAccept", "_btnDecline")
	InviteFriendToBoardModule.getInstance().sendIngameInviteAnswerRequest(_data.getUserID(), true)


func _onBtnDeclineClick() -> void:
	_autoDecline = null
	_wait("_btnDecline", "_btnAccept")
	InviteFriendToBoardModule.getInstance().sendIngameInviteAnswerRequest(_data.getUserID(), false)


func setData(data: InviteFriendToBoardModule.Invitation) -> void:
	if data == null:
		return
	_data = data
	var n := data.getUserName() if data.getUserName() != "" else str(data.getUserID())
	(ui("_txtUserName") as Label).text = MeowUtils.sortenString(n, 11)
	_avatar.updateAvatar(data.getAvatar())


## slides in from the left; declines by itself after `duration`
func runActionAppear(duration: float = 15.0, _cb: Callable = Callable()) -> void:
	var root: Control = ui("_layoutRoot")
	var w := root.offset_right - root.offset_left
	var x0 := root.offset_left
	root.position.x = x0 - w
	root.create_tween().tween_property(root, "position:x", x0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var t := get_tree().create_timer(duration)
	_autoDecline = t
	t.timeout.connect(func():
		if is_instance_valid(self) and _autoDecline == t:
			_onBtnDeclineClick())
	var m := InviteFriendToBoardModule.getInstance()
	m.lockPoolInvitation()
	m.setCurrentGuiInvitation(self)
	_isRunning = true


func runActionDisappear(delay: float = 0.0, onlyRunAction: bool = false) -> void:
	var root: Control = ui("_layoutRoot")
	var w := root.offset_right - root.offset_left
	var t := root.create_tween()
	t.tween_interval(delay)
	t.tween_property(root, "position:x", root.position.x - w, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(queue_free)
	if onlyRunAction:
		return
	var m := InviteFriendToBoardModule.getInstance()
	m.unlockPoolInvitation()
	m.setCurrentGuiInvitation(null)
	_isRunning = false


func _status(text: String, fontSize: int, outline: Color) -> void:
	var s: Label = ui("_txtStatus")
	s.text = text
	Utility._settings(s).font_size = fontSize
	Utility.setOutline(s, outline, 2)
	s.visible = true
	ui("_btnAccept").visible = false
	ui("_btnDecline").visible = false


func onAnswerResponse(r) -> void:
	match r.retCode:
		InviteFriendToBoardModule.ANSWER_SUCCESS_ACCEPT:
			_onAnswerSuccessAccept(r)
		InviteFriendToBoardModule.ANSWER_SUCCESS_DECLINE:
			_status(Localization.text("txt_declined"), 28, COLOR_DECLINE)
			runActionDisappear(0.5)
		_:
			ui("_btnAccept").visible = false
			ui("_btnDecline").visible = false
			GuiSystemToast.showSystemToast(Localization.text(InviteFriendToBoardModule.TXT_ANSWER.get(r.retCode, "txt_cant_join_this_room_now")))
			runActionDisappear(0.5)


## accepted: a subscriber (mini-game screen) takes the room, else join it
func _onAnswerSuccessAccept(r) -> void:
	var friend := FriendModule.getInstance().getFriend(r.inviterID)
	var friendName := MeowUtils.sortenString(friend.getDisplayName() if friend else str(r.inviterID), 11)
	_status(Localization.text("txt_accepted"), 28, COLOR_ACCEPT)
	_isRunning = false
	for sub in InviteFriendToBoardModule.getInstance().getSubscribersOnAnswerAccept():
		if not (is_instance_valid(sub) and sub.has_method(&"getLayer") and sub.has_method(&"onInvitationToFreemodeAnswerAccept")):
			continue
		var layer = sub.getLayer()
		if layer == null or not is_instance_valid(layer):
			continue
		sub.onInvitationToFreemodeAnswerAccept(r.roomInfo, self)
		_status(Localization.text("txt_invite_friend_to_board_wait_to_join").replace("@name@", friendName), 20, COLOR_ACCEPT)
		runActionDisappear(2.0, true)
		return
	InviteFriendToBoardModule.getInstance().joinRoom(r.roomInfo)
