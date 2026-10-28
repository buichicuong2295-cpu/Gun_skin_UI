## EndlessBossPauseLayer — ported from src/game/endless-boss/view/play/EndlessBossPauseLayer.js
## The pause screen: exit (confirm) / resume buttons with their icons, the orbs of the play (tap = tooltip).
class_name EndlessBossPauseLayer
extends BaseNode

var _exitCallback: Callable = Callable()
var _resumeCallback: Callable = Callable()
var _gridViewOrbs: GridView = null
var _orbTooltip: EndlessBossOrbTooltip = null


static func adoptFrom(placeholder: Control) -> EndlessBossPauseLayer:
	var p := EndlessBossPauseLayer.new()
	EventUiUtils.adopt(p, placeholder)
	EndlessBossUi.preferOwnNodes(p)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p._orbTooltip = EndlessBossOrbTooltip.adoptFrom(p.ui("_orbTooltip"))
	p._initUI()
	GameUtils.initPressableWidget(p.ui("_imgBtnExit"), p._onBtnExitPressed)
	GameUtils.initPressableWidget(p.ui("_imgBtnResume"), p._onBtnResumePressed)
	return p


func _initUI() -> void:
	for pair in [["_txtExit", "endless-boss-play/icon_backhome.png"], ["_txtResume", "endless-boss-play/icon_continue.png"]]:
		var lbl: Label = ui(pair[0])
		var fs := lbl.label_settings.font_size if lbl.label_settings else lbl.get_theme_font_size("font_size")
		var t := TextWithIcon.createIconFirst(lbl.text, pair[1], fs, lbl.label_settings.font if lbl.label_settings else lbl.get_theme_font("font"))
		t.enableOutline(Color.BLACK, 1)
		t.enableShadow(Color.BLACK, Vector2(0, 2))
		t.setDx(10)
		var btn := lbl.get_parent() as Control
		btn.add_child(t)
		# at the text's anchor point (not in the tree yet: lbl.position is not laid out, use its anchors / offsets)
		t.position = Vector2(lbl.anchor_left * btn.size.x + lbl.offset_left, lbl.anchor_top * btn.size.y + lbl.offset_top) 			+ UIUtils.pivotOf(lbl)
		lbl.visible = false
	_alignTitle.call_deferred()
	_gridViewOrbs = GridView.create(6)
	_gridViewOrbs.setMargin(30)
	(ui("_layoutOrbs") as Control).add_child(_gridViewOrbs)


func _alignTitle() -> void:
	var txt: Label = ui("_txtPause")
	txt.size.x = txt.get_combined_minimum_size().x
	EndlessBossUi.alignCenterNodes([ui("_imgIconPause"), txt], 10)


func _onBtnExitPressed() -> void:
	EndlessBossConfirmPopup.showPopupQuit(self, func():
		if _exitCallback.is_valid():
			_exitCallback.call(), "txt_endless_boss_leave_2")


func _onBtnResumePressed() -> void:
	if _resumeCallback.is_valid():
		_resumeCallback.call()


func setBtnExitCallback(cb: Callable) -> void: _exitCallback = cb
func setBtnResumeCallback(cb: Callable) -> void: _resumeCallback = cb


## endless_boss.OrbConfig[]
func initOrbs(orbConfigs: Array) -> void:
	var cells := []
	for orbConfig in orbConfigs:
		var orb := EndlessBossHudOrb.createHud(int(orbConfig.type))
		orb.scale = Vector2.ONE * 1.1
		orb.setTooltip(_orbTooltip)
		cells.append(orb)
	EndlessBossUi.setGridCells(_gridViewOrbs, cells)
	EndlessBossUi.centerIn.call_deferred(_gridViewOrbs, ui("_layoutOrbs"))


func getOrbCells() -> Array:
	return _gridViewOrbs.getCells()
