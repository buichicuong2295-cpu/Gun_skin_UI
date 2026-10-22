## GuiSuperModeTutorial — ported from src/game/room/ui/super-mode/guiSuperModeTutorial.js (layout Res.superModeInfo):
## the "Bản Năng Vô Cực" (super mode) explanation from the seat's info button: the gold / gun needed, the x10 / x25
## modes of the zone; it zooms in, "tap to close" shows after 1.5 s, then a tap anywhere closes it.
class_name GuiSuperModeTutorial
extends BaseNode

var _inShowing := true


static func showGui() -> GuiSuperModeTutorial:
	var parent := PopupManager.getParentForPopup()
	if parent == null:
		return null
	var old := parent.get_node_or_null("GuiSuperModeTutorial")
	if old is GuiSuperModeTutorial:
		return old
	var g := GuiSuperModeTutorial.new()
	g.z_index = RoomScene.layerZ(100)  # getCurrScreen().addChild(this, 100): a RoomLayer child
	parent.add_child(g)
	g._show()
	return g


func _init() -> void:
	super()
	name = "GuiSuperModeTutorial"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(func(e): if InteractPopup._isClick(e): touchEnd())
	syncAllChild(Res.superModeInfo)
	var dim := ColorRect.new()  # showDisable(180)
	dim.name = "_disable"
	dim.color = Color8(0, 0, 0, 180)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	CCZOrder.addChild(self, dim, -1)  # showDisable: addChild(fog, -1)
	localize()


func localize() -> void:
	Utility.reloadImageTexture(ui("imageTitle"), "BanNangVoCuc.png")
	(ui("labelHintClose") as Label).text = Localization.text("TXT_TAP_TO_CLOSE")
	var rm := RoomModule.getInstance()
	(ui("labelHint0") as Label).text = Localization.text("TXT_SUPERMODE_HINT_0") \
		.replace("@num_gold@", RoomUtil.numberToStr(rm.getSuperModeMinGold())) \
		.replace("@number@", RoomUtil.numberToStr(rm.getSuperModeMinGunPower()))
	var list := rm.getListSuperMode()
	var n1 := "10"
	var n2 := "25"
	if list.size() >= 3:
		n1 = MeowUtils.formatNumber(absi(list[1]), 5, true)
		n2 = MeowUtils.formatNumber(absi(list[2]), 5, true)
	(ui("labelMode1") as Label).text = "x" + n1
	(ui("labelMode2") as Label).text = "x" + n2
	(ui("labelHint1") as Label).text = Localization.text("TXT_SUPERMODE_HINT_1").replace("@number1@", n1).replace("@number2@", n2)
	(ui("labelHint2") as Label).text = Localization.text("TXT_SUPERMODE_HINT_2")
	(ui("labelHint21") as Label).text = Localization.text("TXT_SUPERMODE_HINT_21")
	(ui("labelHint22") as Label).text = Localization.text("TXT_SUPERMODE_HINT_22")
	(ui("labelHint3") as Label).text = Localization.text("TXT_SUPERMODE_HINT_3")


## showGui: scale 0.1 -> 1 and fade in (0.25 s), 1.5 s later "tap to close" blinks and a tap closes
func _show() -> void:
	_inShowing = true
	(ui("labelHintClose") as CanvasItem).visible = false
	var root := getRootNode()
	root.pivot_offset = root.size * 0.5
	root.scale = Vector2.ONE * 0.1
	modulate.a = 0
	var t := create_tween()
	t.tween_property(root, "scale", Vector2.ONE, 0.25)
	t.parallel().tween_property(self, "modulate:a", 1.0, 0.25)
	t.tween_interval(1.5)
	t.tween_callback(showFinished)


func showFinished() -> void:
	_inShowing = false
	var hint: CanvasItem = ui("labelHintClose")
	hint.visible = true
	var t := hint.create_tween().set_loops()  # meow.action.fadeIdle
	t.tween_property(hint, "modulate:a", 0.3, 0.6)
	t.tween_property(hint, "modulate:a", 1.0, 0.6)


func isShowing() -> bool:
	return _inShowing


func touchEnd() -> void:
	if not _inShowing:
		hideGui()


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnClose"):
		hideGui()


func hideGui() -> void:
	queue_free()
