## PopupRating — src/popup/view/PopupRatingGoogle.js + PopupLikeFanpage.js (layouts Res.PopRatingGoogle /
## Res.PopLikeFanpage, the same nodes): "rate us on Google Play" / "like our fanpage". OK opens the store / the
## fanpage and answers the server yes (INGAME_RATING), close / a tap outside / back answers no. Shown after a delay.
## PopupManager.showPopupDoYouLikeThisGame (the "do you like this game?" question first) is the confirm popup.
class_name PopupRating
extends BaseNode

const TYPE_GOOGLEPLAY := 1  # RATING_CONFIG
const TYPE_FACEBOOK := 2

var _type := TYPE_GOOGLEPLAY
var _closing := false


static func showPopup(type: int, delay: float = 0.0) -> PopupRating:
	var parent := PopupManager.getParentForPopup()
	var popupName := "PopupRatingGoogle" if type == TYPE_GOOGLEPLAY else "PopupLikeFanpage"
	if parent == null or parent.get_node_or_null(popupName):
		return null
	var p := PopupRating.new()
	p._type = type
	p.name = popupName
	parent.add_child(p)
	p.runActionAppearDelay(delay)
	return p


## "do you like this game?": yes -> the rating popup of that type, no / close -> no
static func showDoYouLikeThisGame(type: int, delay: float = 0.0) -> void:
	var answerNo := func(): RoomModule.getInstance().sendRatingRequest(type, false)
	var popup := PopupManager.showPopupConfirm("PopupDoYouLikeThisGame", Localization.text("DO_YOU_LIKE_THIS_GAME"),
		"emo_13.png", func(): PopupRating.showPopup(type), answerNo)
	if popup:
		if popup.has_method(&"setBtnCloseVisible"):
			popup.setBtnCloseVisible(true)
		if popup.has_method(&"setCloseFunc"):
			popup.setCloseFunc(answerNo)
		if delay > 0:
			popup.visible = false
			popup.get_tree().create_timer(delay).timeout.connect(func():
				if is_instance_valid(popup):
					popup.visible = true)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # initTouchListener: any tap outside closes
	gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed:
			_onBtnCloseClicked())
	syncAllChild(Res.PopRatingGoogle if _type == TYPE_GOOGLEPLAY else Res.PopLikeFanpage)
	(ui("imagePannel") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	(ui("labelOk") as Label).text = Localization.text("txt_ok")
	(ui("labelHint") as Label).text = Localization.text("RATING_HINT" if _type == TYPE_GOOGLEPLAY else "LIKE_FANPAGE_HINT")
	if _type == TYPE_FACEBOOK:
		Utility.reloadImageTexture(ui("imageTitle"), "title_fanpage.png")


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnClose"):
		_onBtnCloseClicked()
	elif sender == ui("btnOk"):
		_onBtnOkClicked()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_onBtnCloseClicked()


## runActionAppear(delay): hidden for the delay, then the zoom in
func runActionAppearDelay(delay: float) -> void:
	visible = false
	get_tree().create_timer(maxf(delay, 0.0)).timeout.connect(func():
		if not is_instance_valid(self):
			return
		visible = true
		var root := getRootNode()
		if root:
			root.pivot_offset = root.size * 0.5
			root.scale = Vector2.ONE * 0.7
			root.create_tween().tween_property(root, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


func _onBtnCloseClicked() -> void:
	if _closing:
		return
	_closing = true
	RoomModule.getInstance().sendRatingRequest(_type, false)
	queue_free()


func _onBtnOkClicked() -> void:
	if _closing:
		return
	_closing = true
	var market: Dictionary = GC.MARKET
	if _type == TYPE_GOOGLEPLAY:
		OS.shell_open("https://play.google.com/store/apps/details?id=" + str(market.get("packageName", "")))
	else:
		OS.shell_open("https://www.facebook.com/" + str(market.get("fanpageID", "")))  # gc.openFanpage (the web link)
	RoomModule.getInstance().sendRatingRequest(_type, true)
	queue_free()
