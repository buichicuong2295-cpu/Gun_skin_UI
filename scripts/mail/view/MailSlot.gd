## MailSlot — ported from src/game/mail/view/MailSlot.js (layout Res.MailSlot_CCS)
## One inbox row: sender, message, sent time, time left (countdown under a day, removed when it expires),
## rewards (MailGift, right to left) and the gift / mail button. The node's origin is the row centre (the layout
## root has no size and _pnl is centred on it); MailPopup puts it at SIZE / 2 of its row.
## TODO(GĐ4): MESSAGE mails -> InboxContentLayer reply (friend GuiSendMessage), AUTHORIZE -> authen.authorizeFacebook,
##            WEBVIEW -> in-app WebView (opens the system browser for now).
class_name MailSlot
extends BaseNode

const SIZE := Vector2(495, 180)

var _info: MailObject = null
var _rewards: Array = []  # MailGift
var _countdown := false


func _init() -> void:
	super()
	syncAllChild(Res.MailSlot_CCS)
	custom_minimum_size = SIZE


func _ready() -> void:
	EventBus.addListenerToNode(self, CustomEvent.ON_CLAIM_INBOX_GIFT, collectGift)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnOK"):
		_onBtnClaimClicked()


## setInfo(info, index)
func setInfo(info: MailObject, index: int) -> void:
	if info == null:
		return
	_info = info
	var txtTitle: Label = ui("_txtTitle")
	txtTitle.text = MeowUtils.sortenString(info.getDisplayName(), 20)
	if info.getMessage() != "":
		(ui("_txtMessage") as Label).text = info.getMessage()
	(ui("_txtTimeSend") as Label).text = info.getTimeText()
	ui("_imgDark").visible = index % 2 == 0

	var txtTimeLeft: Label = ui("_txtTimeLeft")
	var timeLeft := info.getTimeLeft()
	_countdown = false
	if info.hasExpireTime():
		var s := ""
		if timeLeft > 86400:
			s = TimeUtil.formatDurationTime(timeLeft, 2)
		else:
			s = Localization.text(TimeUtil.formatCountdownTime(timeLeft))
			_countdown = true  # schedule(updateLabelTime)
		txtTimeLeft.text = s
		txtTimeLeft.visible = true
	else:
		txtTimeLeft.visible = false

	ui("_imgReddot").visible = not _info.hasRead()
	setRewards(info.getRewards())
	loadBtnTexture("common_btn_gift.png" if _info.hasReward() else "common_btn_mail.png")


## setRewards(rewards): MailGift per reward, laid out right to left from _nodeRewards
func setRewards(rewards: Array) -> void:
	_rewards = []
	var nodeRewards: Control = ui("_nodeRewards")
	for c in nodeRewards.get_children():
		c.queue_free()
	for info in rewards:
		var reward := MailGift.create()
		reward.setInfo(info["id"], info["amount"])
		_rewards.append(reward)
		nodeRewards.add_child(reward)
	_layoutRewards()


## _layoutRewards: anchor (0.5, 0) at (bx + dx * i * scale, by), scale 6 / n above 6 rewards.
## MailGift's origin is the box centre = the JS widget's bottom-left corner = anchor - (SIZE.w / 2, 0) * scale.
func _layoutRewards() -> void:
	var bx := 0.0
	var by := -27.5
	var dx := -65.0
	var nReward := _rewards.size()
	var s := 1.0 if nReward <= 6 else 6.0 / nReward
	for i in nReward:
		var reward: MailGift = _rewards[i]
		reward.scale = Vector2(s, s)
		var p := Vector2(bx + dx * i * s - MailGift.SIZE.x * 0.5 * s, by)
		reward.position = Vector2(p.x, -p.y)  # _nodeRewards has no size: Cocos y up -> Godot y down


func _process(_dt: float) -> void:
	if _countdown:
		updateLabelTime()


func updateLabelTime() -> void:
	var txtTimeLeft: Label = ui("_txtTimeLeft")
	var timeLeft := _info.getTimeLeft()
	if timeLeft <= 0:
		txtTimeLeft.visible = false
		_countdown = false
		var t := create_tween()
		t.tween_property(self, "modulate:a", 0.0, 0.1)
		t.tween_interval(0.15)
		var id := _info.getID()
		t.tween_callback(func(): MailModule.getInstance().removeItemById(id))
		return
	txtTimeLeft.text = TimeUtil.formatCountdownTime(timeLeft)


func _onBtnClaimClicked() -> void:
	if _info == null:
		return
	_info.read()
	MailModule.getInstance().refreshRedDotMenu()
	match _info.getMailType():
		MailConstants.TYPE.GIFT:
			MailModule.getInstance().sendClaimMailRequest(_info.getID())
		MailConstants.TYPE.BROWSER:
			OS.shell_open(_info.getURL())
			MailModule.getInstance().sendClaimMailRequest(_info.getID())
		MailConstants.TYPE.WEBVIEW:
			OS.shell_open(_info.getURL())  # WebView.show(url, message)
			MailModule.getInstance().sendClaimMailRequest(_info.getID())
		MailConstants.TYPE.MESSAGE:
			InboxContentLayer.showLayer(_info.getID(), _info.getSenderID(), _info.getMessage())
		MailConstants.TYPE.AUTHORIZE:
			PopupManager.showPopupUnavailable()  # authen.manager.authorizeFacebook()
		_:
			MailModule.getInstance().sendClaimMailRequest(_info.getID())


func loadBtnTexture(file: String) -> void:
	UIUtils.loadButtonTextures(ui("_btnOK"), file, file, file)


## collectGift(event): the claimed mail's rewards fly from their icons to the lobby (CUSTOM_EVENT.ON_CLAIM_INBOX_GIFT)
## TODO(GĐ3): destination = LobbyScene._getItemDesNode(id) (gold / gem / inventory buttons); flies to the top centre now
func collectGift(inboxId) -> void:
	if _info == null or not _info.hasReward() or _info.getID() != inboxId:
		return
	var parent := MailModule.getInstance().getMailPopup()
	if parent == null:
		return
	var rewards := _info.getRewards()
	for i in rewards.size():
		var id: int = rewards[i]["id"]
		if MailConstants.IGNORE_REWARD_IDS.has(id):
			continue
		var icon: CanvasItem = _rewards[i] if i < _rewards.size() else ui("_nodeRewards")
		# MailPopup fills the screen from its origin: its Cocos space is the world space
		var win := GameUtils.getWinSize(parent)
		var fromPos := GameUtils.getWorldPosition(icon)
		var toPos := Vector2(win.x * 0.5, win.y)
		ActionUtils.collectItems(parent, "", GameUtils.getAnimFrames(id),
			GameUtils._getItemAmountForCollectingAmin(id, rewards[i]["amount"]), fromPos, toPos)
