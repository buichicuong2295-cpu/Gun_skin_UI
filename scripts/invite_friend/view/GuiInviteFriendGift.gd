## GuiInviteFriendGift — ported from src/game/inviteFriend/ui/GuiInviteFriendGift.js (layout Res.inviteGuiGift)
## "Congratulations": the gold claimed for the friends who joined ("invited N friends, get:"), a rain of coins.
## OK / a tap outside / back closes it.
class_name GuiInviteFriendGift
extends PopupBehavior

const NUM_COIN := 45


func _init() -> void:
	super()
	syncAllChild(Res.inviteGuiGift)
	_initPopup(150)  # showDisable(): fog 150
	(ui("imageBgr") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("labelGold") as Label).text = ""
	localize()
	GuiInviteFriend.reloadFitWidth(ui("imageTitle"), "ChucMung.png", (ui("imageBgr") as Control).size.x * 0.85)
	alignTitle()


## JS hide: removed at once
func playHideAnimation(callback: Callable) -> void:
	if _bgr:
		_bgr.visible = false
	callback.call()


func alignTitle() -> void:
	UIUtils.setCocosX(ui("imageTitle"), (ui("imageBgr") as Control).size.x * 0.5)


func showGui(parent: Node) -> void:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if get_parent():
		get_parent().remove_child(self)
	parent.add_child(self)
	var data := InviteFriendModule.getInstance().getDataInfo()
	var desc := ui("labelDescription") as Label
	if data:
		desc.text = Localization.text("TXT_INVITE_FRIEND_DES_SUCCESS").replace("@num@", str(data.newUserCnt))
	else:
		desc.text = ""
	show_popup()
	get_tree().create_timer(0.45).timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree():
			effectCoin())


func updateRewards(rewards: Array) -> void:
	for r in rewards:
		if int(r["itemID"]) == ItemConstants.ITEM_ID.GOLD:
			(ui("labelGold") as Label).text = RoomUtil.numberToStr(r["amount"])
			break


func hideGui() -> void:
	hide_popup()


func _onBtnCloseClicked() -> void:
	onBtnCloseClicked()


func onBtnCloseClicked() -> void:
	if _isShowing or _isHiding:
		return
	hideGui()


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnReceive"):
		onBtnCloseClicked()


func localize() -> void:
	(ui("labelBtn") as Label).text = "OK"


## 45 spinning coins jump from above the centre (0.45 h + 170) to the bottom edge, spread over the width
func effectCoin() -> void:
	Sound.playSoundEffect(SoundEffects.gold)
	var win := size if size.x > 0 else BaseNode.DESIGN_SIZE
	var center := Vector2(win.x * 0.5, win.y * 0.45 + 170)
	var bx := -150.0
	var dx := (win.x + 300) / NUM_COIN
	for i in NUM_COIN:
		ActionUtils.showEffectExploreGold(self, center, [bx + dx * i, bx + dx * i + dx], [0, 0], 1, 1)
