## PopupUnlockFeature — ported from src/game/unlockFeature/PopupUnlockFeature.js (layout Res.ccs_popup_unlock_feature)
## "Congratulations, you unlocked": the features unlocked since the last level saved, 4 per row (scale 1.2 for up to 3,
## 0.8 above 16); the panel grows with the rows. On close the lobby flies each icon to its button
## (LobbyLayer.checkFeatureUnlocked). Inner class IconFeature (iconFeature.js, layout Res.ccs_icon_feature).
class_name PopupUnlockFeature
extends PopupBehavior

const PANEL_BASE_HEIGHT := 370.93

var _listIcon: Array = []  # IconFeature


func _init() -> void:
	super()
	syncAllChild(Res.ccs_popup_unlock_feature)
	_rootNode.set_anchors_and_offsets_preset(Control.PRESET_CENTER)  # _imgPannel at the window centre
	_initPopup()
	(ui("_imgPannel") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_localize()
	(ui("_btnOk") as BaseButton).pressed.connect(_onBtnCloseClicked)


func _localize() -> void:
	Utility.reloadImageTexture(ui("_imgTitle"), "rankingChucMung.png")
	var ok := ui("_txtOk") as Label
	ok.text = Localization.text("txt_ok")
	TextUtils.fitTextWidth(ok, (ui("_btnOk") as Control).size.x - 10)
	(ui("_txtCongrate") as Label).text = Localization.text("congrate_unlock_features")


func _ready() -> void:
	super()
	show_popup()


## setListFeature(featureIds): the icons in rows of 4 under the text
func setListFeature(featureIds: Array) -> void:
	_listIcon = []
	var s := 1.0
	var dx := 120.0
	if featureIds.size() > 16:
		s = 0.8
	elif featureIds.size() <= 3:
		s = 1.2
		dx = 1.2 * 120
	var dy := 150 * s
	var node: Control = ui("_nodeFeatureIcons")
	for featureId in featureIds:
		var icon := IconFeature.new(int(featureId))
		icon.scale = Vector2.ONE * s
		icon.setMaxWidth(dx * 0.8)
		icon.name = "iconFeature"
		node.add_child(icon)
		_listIcon.append(icon)
	var maxCol := 4
	var nRow := ceili(featureIds.size() / float(maxCol))
	_setPanelHeight(PANEL_BASE_HEIGHT + nRow * dy)
	for i in nRow:
		EventUiUtils.layoutHorizontal(_listIcon, Vector2(0, -dy * i), dx, i * maxCol, i * maxCol + maxCol - 1)


## the panel grows around its centre: title on the top edge, text 130 under it, the icons 120 lower, OK 90 above the bottom
func _setPanelHeight(height: float) -> void:
	var panel: Control = ui("_imgPannel")
	panel.offset_top = -height * 0.5
	panel.offset_bottom = height * 0.5
	panel.pivot_offset = Vector2(panel.pivot_offset.x, height * 0.5)
	var txt: Control = ui("_txtCongrate")
	var th := txt.offset_bottom - txt.offset_top
	txt.anchor_top = 0
	txt.anchor_bottom = 0
	txt.offset_top = 130
	txt.offset_bottom = 130 + th
	var icons: Control = ui("_nodeFeatureIcons")
	icons.anchor_top = 0
	icons.anchor_bottom = 0
	icons.offset_top = 250
	icons.offset_bottom = 250
	var btn: Control = ui("_btnOk")
	var bh := btn.offset_bottom - btn.offset_top
	btn.offset_top = -90 - bh * 0.5
	btn.offset_bottom = -90 + bh * 0.5


func getListIconFeature() -> Array:
	return _listIcon


## IconFeature: a feature's icon (fitted), its name under it, a rotating light while it flies to the lobby
## (the STREAK feature shows an EventItemStreak inside the icon)
class IconFeature extends BaseNode:
	var _featureId := 0
	var _imgIconSize := Vector2.ZERO

	func _init(featureId: int = 0) -> void:
		super()
		syncAllChild(Res.ccs_icon_feature)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui("_imgLight").visible = false
		var img: Control = ui("_imgIcon")
		_imgIconSize = Vector2(img.offset_right - img.offset_left, img.offset_bottom - img.offset_top)
		if featureId:
			setFeature(featureId)

	func setFeature(featureId: int) -> void:
		_featureId = featureId
		var d := UnlockFeatureData.getInstance()
		var img: Control = ui("_imgIcon")
		Utility.reloadImageTexture(img, d.getIconFeatureById(featureId))
		if img.size.x > 0 and img.size.y > 0:
			img.pivot_offset = img.size * 0.5
			img.scale = Vector2.ONE * minf(_imgIconSize.x / img.size.x, _imgIconSize.y / img.size.y)
		(ui("_txtName") as Label).text = Localization.text(d.getFeatureNameById(featureId))
		# the streak's icon is only the flame frame: the lobby streak icon (its spine) plays inside, at 0.65, its
		# centre at (0.5, 0.58) of the icon
		if _featureId == UnlockFeatureData.FEATURE_ID.STREAK:
			var iconStreak := EventItemStreak.new()
			iconStreak.registerIcon = false  # the lobby's streak icon stays StreakManager's
			iconStreak.scale = Vector2.ONE * 0.65
			iconStreak.position = Vector2(img.size.x * 0.5, img.size.y * (1 - 0.58)) - iconStreak.pivot_offset
			img.add_child(iconStreak)
			iconStreak.lockPresses()

	## UIUtils.smallerTextWidth: the name shrinks to fit
	func setMaxWidth(w: float) -> void:
		TextUtils.fitTextWidth(ui("_txtName") as Label, w)

	func getFeatureId() -> int:
		return _featureId

	func showLight() -> void:
		var light: Control = ui("_imgLight")
		light.visible = true
		light.create_tween().set_loops().tween_property(light, "rotation", TAU, 3.0).as_relative()

	func setNameColor(c: Color) -> void:
		Utility._settings(ui("_txtName") as Label).font_color = c
