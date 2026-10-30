## PinballMsPopup — ported from src/game/wheel/view/pinball/milestone-popup/PinballMsPopup.js (+ PinballMsPopupWidget.js,
## PinballMsPopupFinalWidget.js; layout Ccs.PinballMsPopup): all the pinball milestones (EventMilestonePopup over
## WheelData.getGrandPrize()), "reset at hh:mm"; tapping a gift shows its hint.
class_name PinballMsPopup
extends EventMilestonePopup

const WIDGET_SIZE := Vector2(290, 160)  # PinballMsPopupWidget.SIZE

var _resetTimer: Timer = null


func _getCCSFile() -> String:
	return Ccs.PinballMsPopup


func _initEventMilestoneData() -> void:
	_data = WheelData.getInstance().getGrandPrize()


func _initMilestoneSize() -> void:
	_milestoneSize = WIDGET_SIZE


func _initData() -> void:
	super()
	# the list's own track (the final widget reuses the names): base vars, else the name map
	var own := {"_imgProgressBgr": _imgProgressBgr, "_imgProgress": _imgProgress}
	PinballConstants.applyFrames(func(nm): return own.get(nm, _nodes.get(nm)), PinballConstants.MS_POPUP_FRAMES)
	_progressHMin = _panelBottom.size.y * 0.5


func _createMilestoneWidget() -> EventMilestoneWidget:
	var w := Widget.new()
	w.syncAllChild(Ccs.PinballMsPopupWidget)
	PinballConstants.applyFrames(func(nm): return w._nodes.get(nm), PinballConstants.MS_WIDGET_FRAMES)
	w.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(w._rootNode)
	w._bindWidget()
	w._popup = self
	return w


func _adoptFinalWidget(placeholder: Control) -> EventMilestoneWidget:
	var w := Widget.new()
	EventUiUtils.adopt(w, placeholder)
	PinballConstants.applyFrames(func(nm): return w._nodes.get(nm), PinballConstants.MS_FINAL_FRAMES)
	# _layout is "IgnoreFill" in the csd (the JS draws no colour): the converter's fill hidden
	var lay: Control = w._nodes.get("_layout")
	if lay is Panel:
		(lay as Panel).add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	w._bindFinal()
	w._popup = self
	return w


## the list stops under the line below the final milestone, not under its gift picture (the coin pile hangs past the
## line: the list started ~35 px lower, an empty band under the line)
func _finalBottom() -> float:
	var line := ui("_imgLine") as Control
	return line.get_global_rect().end.y if line and line.is_visible_in_tree() else super()


func _ready() -> void:
	super()
	setResetTime(WheelData.getInstance().getMilestoneResetTime())


func setResetTime(resetTime: float) -> void:
	var remain := resetTime - TimeUtil.now()
	if remain > 0:
		_setHint(Localization.text("txt_pinball_milestone_reset_at").replace("{time}",
			"<font color=#ffff00>%s</font>" % PinballLayer.MilestoneLayout.formatHour(resetTime)))
		_resetTimer = Timer.new()
		_resetTimer.one_shot = true
		_resetTimer.timeout.connect(func(): _setHint(Localization.text("txt_pinball_milestone_reset_on_login")))
		add_child(_resetTimer)
		_resetTimer.start(remain)
	else:
		_setHint(Localization.text("txt_pinball_milestone_reset_on_login"))


func _setHint(s: String) -> void:
	var t = ui("_txtHintReset")
	if t is Label:
		t = HtmlText.createFromText(t, true)
	if t != null and t.has_method(&"setString"):
		t.setString(s)


## PinballMsPopupWidget / PinballMsPopupFinalWidget: tap = the gift's hint; claimed = check (+ grey wall)
class Widget extends EventMilestoneWidget:
	var _popup: PinballMsPopup = null
	var _minYInTree := false

	## the base reads the current-token badge's lowest y before the anchors resolve: read it again in the tree
	func showProgress(currentAccumulate: float, percent: float) -> void:
		var cur: Control = _nodes.get("_imgCurrentToken")
		if not _minYInTree and is_inside_tree() and cur:
			_minYInTree = true
			_minCurrentTokenY = EventUiUtils.getPos(cur).y
		super(currentAccumulate, percent)

	func _onItemTouched() -> void:
		if _popup == null or _info == null:
			return
		var target: CanvasItem = _nodes.get("_panelWallInner") if _isFinal else _nodes.get("_imgMilestone")
		_popup.showItemHintAtNode(getItemId(), target, 20)

	func setIsUnlocked(isUnlocked: bool) -> void:
		super(isUnlocked)
		if _isFinal:
			var check: Control = _nodes.get("_imgCheck")
			if check:
				check.visible = isUnlocked
			var inner: Control = _nodes.get("_panelWallInner")
			if inner:
				inner.modulate = Color("#949494") if isUnlocked else Color.WHITE
		else:
			var claimed: Control = _nodes.get("_nodeClaimed")
			if claimed:
				claimed.visible = isUnlocked
