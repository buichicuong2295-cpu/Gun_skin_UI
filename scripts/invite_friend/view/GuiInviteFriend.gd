## GuiInviteFriend — ported from src/game/inviteFriend/ui/GuiInviteFriend.js (layout Res.inviteGui)
## The invite friends window: the gold each invited friend brings, "share" (my invite link) and "copy link", the help
## (InviteHelp). Opening it with new friends joined claims their gifts (H5_INVITATION_CLAIM) -> the congratulation
## popup (GuiInviteFriendGift). A tap outside the panel / close / back closes it.
## TODO(GĐ4): "share" needs the native share sheet (Android platformWrapper.share / iOS + web Facebook shareLink
## dialog); here it opens the Facebook sharer page of the link in the browser.
class_name GuiInviteFriend
extends PopupBehavior

const LINK_VN := "https://ica.net.vn/invite"
const LINK_OTHER := "https://icasea-web.mto.zing.vn/h5/invite"
const SEND_COPY_INTERVAL_MS := 15000

static var lastSendCopy := -1  # gc.lastSendCopy

var haveClaim := false
var link := ""
var token := ""
var labelCopied: Label = null


func _init() -> void:
	super()
	name = "GuiInviteFriend"
	syncAllChild(Res.inviteGui)
	_btnClose = ui("btnClose") as BaseButton
	_initPopup(150)  # showDisable(): fog 150
	(ui("imageBgr") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	var labelGold := ui("labelGold") as Label
	Utility._settings(labelGold).font = Utility.getNumberFont()
	labelGold.text = ""
	UIUtils.loadTexture(ui("imageBg"), Res.background_invite_friend)
	localize()


## JS hide: removed at once
func playHideAnimation(callback: Callable) -> void:
	if _bgr:
		_bgr.visible = false
	callback.call()


func alignTitle() -> void:
	UIUtils.setCocosX(ui("imageTitle"), (ui("imageBgr") as Control).size.x * 0.5)


func claimReponse(rewards: Array) -> void:
	haveClaim = true
	showCongrate(rewards)


## showGui(parent): on top of parent, zoom in; claims the new friends' gifts
func showGui(parent: Node) -> void:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if get_parent():
		get_parent().remove_child(self)
	parent.add_child(self)
	haveClaim = false
	link = LINK_VN if GC.DEFAULT_LANGUAGE == LangsConfig.VN else LINK_OTHER
	var data := InviteFriendModule.getInstance().getDataInfo()
	if data:
		var s := Localization.text("TXT_INVITE_FRIEND_NOTE_2").replace("{GAME_NAME}", Localization.text("GAME_NAME"))
		(ui("labelNote") as Label).text = s
		token = data.token
		if data.newUserCnt > 0:  # have gift
			InviteFriendModule.getInstance().sendClaimRequest()
		for r in data.rewards:
			if int(r["itemID"]) == ItemConstants.ITEM_ID.GOLD:
				(ui("labelGold") as Label).text = RoomUtil.numberToStr(r["amount"])
				break
	show_popup()


func hideGui() -> void:
	if labelCopied:
		labelCopied.visible = false
	hide_popup()


func _onHide() -> void:
	super()
	UnlockFeatureData.getInstance().setRedDotFeature(UnlockFeatureData.FEATURE_ID.INVITE, false)
	var lobby := InviteFriendModule._lobby()
	if lobby:
		var data := InviteFriendModule.getInstance().getDataInfo()
		if data and haveClaim:
			data.newUserCnt = 0
		lobby.refreshRedDotFriendMenu()


func _exit_tree() -> void:
	if haveClaim:
		LobbyModule.getInstance().sendUpdateInventory()
		LobbyModule.getInstance().sendUpdateProfileUserInfo()


func _onBtnCloseClicked() -> void:
	onBtnCloseClicked()


func onBtnCloseClicked() -> void:
	if _isShowing or _isHiding:
		return
	hideGui()


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnInvite"):
		var shareLink := getLink("fbshare")
		# fr.facebook.shareFB({dialog: "shareLink", link}) / platformWrapper.share(link, text_share)
		OS.shell_open("https://www.facebook.com/sharer/sharer.php?u=" + shareLink.uri_encode())
	elif sender == ui("btnCopy"):
		var source := "copylink"
		DisplayServer.clipboard_set(getLink(source))  # Utility.copy
		_showCopied()
		# for tracking
		var cur := Time.get_ticks_msec()
		if lastSendCopy < 0 or cur - lastSendCopy >= SEND_COPY_INTERVAL_MS:
			InviteFriendModule.getInstance().sendAccumulateShareRequest(source)
			lastSendCopy = cur
	elif sender == ui("btnHelp"):
		showTutorial()


## link?token=..&source=..&packname=..&lang=..
func getLink(source: String) -> String:
	var packageName: String = GC.MARKET.get("packageName", "")  # fr.platformWrapper.getPackageName()
	var countryCode: String = LangsConfig.CONFIG[GC.DEFAULT_LANGUAGE]["countryCode"]
	var sep := "&" if link.find("?") >= 0 else "?"
	return link + sep + "token=" + token + "&source=" + source + "&packname=" + packageName + "&lang=" + countryCode


## "copied" rising (30 px) and fading over the copy button
func _showCopied() -> void:
	var btn := ui("btnCopy") as Control
	if labelCopied == null:
		labelCopied = Utility.createText("copied", 30)
		Utility.setTextColor(labelCopied, Color.WHITE)
		Utility.setOutline(labelCopied, Color8(4, 43, 117), 3)
		btn.add_child(labelCopied)
	labelCopied.modulate.a = 1.0
	labelCopied.visible = true
	labelCopied.size = labelCopied.get_combined_minimum_size()
	var start := Vector2(btn.size.x * 0.5, 0) - labelCopied.size * 0.5
	labelCopied.position = start
	var t := labelCopied.create_tween().set_parallel()
	t.tween_property(labelCopied, "position:y", start.y - 30, 0.45)
	t.tween_property(labelCopied, "modulate:a", 0.0, 0.65)


func showTutorial() -> void:
	var guiTutorial := InviteHelp.new()
	guiTutorial.name = "guiTutorial"
	add_child(guiTutorial)


func showCongrate(rewards: Array) -> void:
	var congrate := GuiInviteFriendGift.new()
	congrate.name = "guiCongrate"
	congrate.showGui(self)
	congrate.updateRewards(rewards)


func localize() -> void:
	(ui("labelDescription") as Label).text = Localization.text("TXT_INVITE_FRIEND_DESCRIPTION")
	(ui("labelInvite") as Label).text = Localization.text("text_share")
	(ui("labelCopy") as Label).text = Localization.text("TXT_INVITE_FRIEND_COPY")
	(ui("labelHintLv") as Label).text = Localization.text("TXT_HIGHER_LV_MORE_REWARD")
	TextUtils.fitTextWidth(ui("labelCopy"), (ui("btnCopy") as Control).size.x - 15)
	TextUtils.fitTextWidth(ui("labelInvite"), (ui("btnInvite") as Control).size.x - 15)
	reloadFitWidth(ui("imageTitle"), "invite_title.png", (ui("imageBgr") as Control).size.x * 0.85)
	alignTitle()


## Utility.reloadImageTexture(image, frame, PLIST, SIZE.WIDTH, maxValue): the frame, scaled down to maxValue wide
static func reloadFitWidth(image: Control, frame: String, maxValue: float) -> void:
	Utility.reloadImageTexture(image, frame)
	if image and image.size.x > maxValue:
		image.scale = Vector2.ONE * (maxValue / image.size.x)
