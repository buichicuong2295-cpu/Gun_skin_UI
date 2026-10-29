## TutorialPopupRewards — ported from src/game/tutorial_new/view/TutorialPopupRewards.js (layout Ccs.TutorialPopupRewards)
## The end of the tutorial: the mermaid teacher, "here are some items" + the reward items (rows of 4), "features
## unlocked" + the feature icons (rows of 4, they fly to the lobby buttons on OK). Without gifts only the features
## show (moved up, "congratulations, you unlocked"); without features only the gifts (moved down).
class_name TutorialPopupRewards
extends PopupBehavior

const POPUP_NAME := "TutorialPopupRewards"

var _gifts: Array = []  # ItemGiftData
var _listIcon: Array = []  # PopupUnlockFeature.IconFeature
var _yesFunc := Callable()


static func showPopup(parent: Node, yesCallback: Callable) -> TutorialPopupRewards:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup := TutorialPopupRewards.new()
	popup.name = POPUP_NAME
	parent.add_child(popup)
	popup.setOkCallback(yesCallback)
	popup.show_popup()
	return popup


func _init() -> void:
	super()
	syncAllChild(Ccs.TutorialPopupRewards)
	_initPopup(150)
	_localize()
	TutorialConfirmPopup._addSpine(ui("_nodeChar"))
	(ui("_btnOk") as BaseButton).pressed.connect(onBtnOkClicked)


func _localize() -> void:
	(ui("_txtMess") as Label).text = Localization.text("text_tutorial_give_item")
	(ui("_txtUnlocks") as Label).text = Localization.text("TUTORIAL_UNLOCK_FEATURE")
	(ui("_txtOk") as Label).text = Localization.text("txt_ok")


func setOkCallback(callback: Callable) -> void:
	_yesFunc = callback


func onBtnOkClicked() -> void:
	if _isShowing or _isHiding:
		return
	if _yesFunc.is_valid():
		var f := _yesFunc
		_yesFunc = Callable()
		f.call()
	_close()


## setGifts(gifts): ItemCell 70 x 70 on the gift bar background, rows of 4 around the panel centre
func setGifts(gifts: Array) -> void:
	if gifts.is_empty():
		layoutNotGifts()
		return
	_gifts = gifts
	ui("_pnlGifts").visible = true
	var panel: Control = ui("_panelGifts")
	for c in panel.get_children():
		c.queue_free()
	var items := []
	for g in gifts:
		var itemWidget := ItemCell.create()
		itemWidget.setID(g.getID())
		itemWidget.setAmount(g.getAmount())
		itemWidget.setItemSize(Vector2(70, 70))
		itemWidget.addBackground("user_info_gift_bar.png", 1.1)
		panel.add_child(itemWidget)
		items.append(itemWidget)
	var cs: Vector2 = items[0].getContentSize()
	EventUiUtils.layoutGrid(items, panel.size * 0.5, cs.x + 3, cs.y, 4)


func getGifts() -> Array:
	return _gifts


## no gifts: the features only, at 0.6 of the content height, "congratulations, you unlocked"
func layoutNotGifts() -> void:
	ui("_pnlGifts").visible = false
	var feature: Control = ui("_pnlFeature")
	feature.visible = true
	EventUiUtils.setPos(feature, Vector2(EventUiUtils.getPos(feature).x, (ui("_panelContent") as Control).size.y * 0.6))
	(ui("_txtUnlocks") as Label).text = Localization.text("congrate_unlock_features")


## no features: the gifts only, at 0.57 of the content height
func layoutNotFeature() -> void:
	ui("_pnlFeature").visible = false
	var gifts: Control = ui("_pnlGifts")
	gifts.visible = true
	EventUiUtils.setPos(gifts, Vector2(EventUiUtils.getPos(gifts).x, (ui("_panelContent") as Control).size.y * 0.57))


## setListFeature(featureIds): IconFeature 0.9, name 110 wide in white, rows of 4 under the "unlocked" text
func setListFeature(featureIds: Array) -> void:
	if featureIds.is_empty():
		layoutNotFeature()
		return
	ui("_pnlFeature").visible = true
	_listIcon = []
	var s := 0.9
	var dx := 110.0
	var panel: Control = ui("_panelFeatures")
	for featureId in featureIds:
		var iconFeature := PopupUnlockFeature.IconFeature.new(int(featureId))
		iconFeature.name = "iconFeature"
		iconFeature.scale = Vector2.ONE * s
		iconFeature.setMaxWidth(dx)
		iconFeature.setNameColor(Color.WHITE)
		panel.add_child(iconFeature)
		_listIcon.append(iconFeature)
	# _panelFeatures.y = _txtUnlocks.y - its renderer height - dx (Cocos, y up; the text's anchor is its top).
	# _txtUnlocks is a custom-size Text (IsCustomSize): its renderer takes the text box as dimensions, so
	# getVirtualRendererSize().height is the box height (101), not the height of the rendered lines
	var txt := ui("_txtUnlocks") as Label
	var txtTopY := EventUiUtils.getPos(txt).y
	var txtH: float = txt.size.y
	EventUiUtils.setPos(panel, Vector2(EventUiUtils.getPos(panel).x, txtTopY - txtH - dx))
	EventUiUtils.layoutGrid(_listIcon, panel.size * 0.5, dx, dx, 4)
	_fitFeatureRows(s, dx)


## Not in the JS: the rows above put the first row's centre dx under the text box (101 high, the text needs ~2 lines),
## so the names (71 under the icon centre) fall behind the OK button (top 105 over the content bottom, the rows at
## ~149; with gifts at ~64). The rows go between the text's rendered lines and the button instead, centred, shrunk
## when they do not fit there (2+ rows, or with gifts) or across the bubble (4 a row).
func _fitFeatureRows(s: float, dx: float) -> void:
	if _listIcon.is_empty():
		return
	var feature: Control = ui("_pnlFeature")
	var panel: Control = ui("_panelFeatures")
	var txt := ui("_txtUnlocks") as Label
	var btn: Control = ui("_btnOk")
	var pannel: Control = ui("_imgPannel")
	# Cocos y in _panelContent
	var featureBottom := EventUiUtils.getPos(feature).y - (feature.size.y - UIUtils.pivotOf(feature).y)
	var txtBottom := featureBottom + EventUiUtils.getPos(txt).y \
		- TextUtils.wrappedHeight(txt, txt.text, txt.size.x, TextUtils.defaultFontSize(txt))
	var btnTop := EventUiUtils.getPos(btn).y + UIUtils.pivotOf(btn).y
	# an icon's extent over / under its centre: the icon box top, the name bottom
	var icon0: Control = _listIcon[0]
	var up: float = -(icon0.ui("_imgIcon") as Control).offset_top
	var down: float = (icon0.ui("_txtName") as Control).offset_bottom
	var nRow := ceili(_listIcon.size() / 4.0)
	var nCol := mini(_listIcon.size(), 4)
	var pad := 8.0
	var gridH := (up + down) * s + (nRow - 1) * dx
	var k := minf(1.0, (txtBottom - btnTop - pad * 2) / gridH)
	k = minf(k, (pannel.size.x - pad * 4) / (nCol * dx))
	s *= k
	dx *= k
	gridH *= k
	var firstY := (txtBottom + btnTop) * 0.5 + gridH * 0.5 - up * s
	var centreY := firstY - (nRow - 1) * 0.5 * dx
	EventUiUtils.setPos(panel, Vector2(EventUiUtils.getPos(panel).x, centreY - featureBottom))
	for icon in _listIcon:
		icon.scale = Vector2.ONE * s
	EventUiUtils.layoutGrid(_listIcon, panel.size * 0.5, dx, dx, 4)


func getListIconFeature() -> Array:
	return _listIcon
