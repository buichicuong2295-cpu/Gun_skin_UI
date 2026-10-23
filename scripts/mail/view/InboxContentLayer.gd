## InboxContentLayer — ported from src/game/mail/view/InboxContentLayer.js (layout Res.InbContLayer)
## A MESSAGE mail opened from the inbox: content, delete (claims the mail = removes it), reply, close.
## Touch outside / back key closes (BaseScreen listeners); the panel swallows its touches.
## TODO(GĐ4): reply -> LobbyScene.showGuiSendMessage(senderId) (friend module).
class_name InboxContentLayer
extends PopupBehavior

const USE_TEXT_ART := true  # gc.USE_TEXT_ART

var id := -111
var senderId := -111


## MenuLayer.showInboxContentLayer(id, senderId, message): one layer on the running scene
static func showLayer(p_id: int, p_senderId: int, message: String) -> InboxContentLayer:
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("inbox_content_layer"):
		return null
	var layer := InboxContentLayer.new()
	layer.setId(p_id)
	layer.setSenderId(p_senderId)
	layer.setMessage(message)
	return PopupManager.showLayer(layer, "inbox_content_layer", parent) as InboxContentLayer


func _init() -> void:
	super()
	syncAllChild(Res.InbContLayer)
	_btnClose = ui("btnClose") as BaseButton
	_initPopup()
	Utility.reloadImageTexture(ui("imageTitle"), "title_tin_nhan.png")
	localize()
	initState()
	(ui("imagePannel") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	alignTitle()


## imageTitle.x/y = imageTitleBase.x/y: anchor points coincide (both nodes sit on a single anchor of the panel,
## so the anchor point is -offset_left / -offset_top inside the node)
func alignTitle() -> void:
	var title: Control = ui("imageTitle")
	var base: Control = ui("imageTitleBase")
	var baseAnchor := base.position + Vector2(-base.offset_left, -base.offset_top)
	title.position = baseAnchor - Vector2(-title.offset_left, -title.offset_top)


func localize() -> void:
	(ui("labelReply") as Label).text = Localization.text("txt_reply")
	(ui("labelDelete") as Label).text = Localization.text("txt_delete")
	(ui("labelTitle") as Label).text = Localization.text("txt_message")


func initState() -> void:
	ui("imageTitle").visible = USE_TEXT_ART
	ui("labelTitle").visible = not USE_TEXT_ART
	Utility.setTextBtnOrange(ui("labelReply"))
	Utility.setTextBtnOrange(ui("labelDelete"))


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnDelete"):
		onBtnDeleteClicked()
	elif sender == ui("btnReply"):
		onBtnReplyClicked()


func onBtnDeleteClicked() -> void:
	MailModule.getInstance().sendClaimMailRequest(id)
	_close()


## onBtnReplyClicked: LobbyScene.showGuiSendMessage(senderId)
func onBtnReplyClicked() -> void:
	FriendModule.getInstance().showGuiSendMessage(senderId)


func setId(value: int) -> void:
	id = value


func setSenderId(value: int) -> void:
	senderId = value


func setMessage(value: String) -> void:
	(ui("labelContent") as Label).text = value
