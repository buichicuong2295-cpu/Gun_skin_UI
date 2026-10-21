## StreakMPPopup — ported from src/game/streak/ui/StreakMP.js (StreakMPPopup + StreakMPWidget + StreakMPFinalWidget;
## layouts Ccs.StreakMPPopup / StreakMPWidget / StreakMPFinalWidget): all the streak milestones (EventMilestonePopup over
## StreakManager.getDataForMP(): accumulate = day, the last one in the final widget at the top). Each milestone shows
## claimed / the claim button (reached, not claimed) / nothing (next); tap the frame or the button = claim, tap the gift
## = its hint. Opened from the StreakPopup milestone bar; StreakPopup.claimMilestones hides it.
class_name StreakMPPopup
extends EventMilestonePopup

const WIDGET_SIZE := Vector2(290, 160)  # StreakMPWidget.SIZE
## frames the ccs sets in code (not in the converted scenes): [name, frame, capInsets]
const POPUP_FRAMES := [
	["_imgBgr", "streak/milestone/popup.png", Rect2()],
	["_imgProgressBgr", "streak/milestone/progress_bar1.png", Rect2(11, 27, 10, 29)],
	["_imgProgress", "streak/milestone/progress_bar2.png", Rect2(11, 11, 9, 36)],
	["_imgCurrentToken", "streak/milestone/icon_date.png", Rect2()],
	["_imgChar", "streak/milestone/icon_streak_char.png", Rect2()]]
const WIDGET_FRAMES := [
	["_imgMilestone", "streak/milestone/frame.png", Rect2()],
	["_imgAmount", "streak/milestone/frame_prize.png", Rect2(40, 13, 4, 18)],
	["_imgClaimed", "streak/milestone/btn_2.png", Rect2()],
	["_imgClaim", "streak/milestone/btn_1.png", Rect2()],
	["_imgTokenBg", "streak/icon_calendar.png", Rect2()]]  # the scene has the generic icon/icon_calendar.png
const FINAL_FRAMES := [
	["_imgPrizeBg", "streak/milestone/frame_prize_6a539f.png", Rect2()],
	["_imgProgressBgr", "streak/milestone/progress_bar1.png", Rect2(11, 38, 10, 1)],
	["_imgProgress", "streak/milestone/progress_bar2.png", Rect2(11, 11, 9, 36)],
	["_imgProgressMax", "streak/milestone/progress_bar2.png", Rect2(11, 11, 9, 36)],
	["_imgCurrentToken", "streak/milestone/icon_date.png", Rect2()],
	["_imgClaimed", "streak/milestone/btn_2.png", Rect2()],
	["_imgClaim", "streak/milestone/btn_1.png", Rect2()],
	["_imgTokenBg", "streak/icon_calendar.png", Rect2()]]


static func create() -> StreakMPPopup:
	return StreakMPPopup.new()


func _getCCSFile() -> String:
	return Ccs.StreakMPPopup


func _initEventMilestoneData() -> void:
	_data = StreakManager.getInstance().getDataForMP()


func _initMilestoneSize() -> void:
	_milestoneSize = WIDGET_SIZE


func _initData() -> void:
	super()
	# the list's own track / badge (the final widget reuses the names): base vars, else the name map
	var own := {"_imgProgressBgr": _imgProgressBgr, "_imgProgress": _imgProgress, "_imgCurrentToken": _imgCurrentToken}
	_applyFrames(func(nm): return own.get(nm, _nodes.get(nm)), POPUP_FRAMES)
	_progressHMin = _panelBottom.size.y * 0.5
	UIUtils.loadTexture(ui("_imgTitle"), "QuaTichLuy.png")


func _createMilestoneWidget() -> EventMilestoneWidget:
	var w := Widget.new()
	w.syncAllChild(Ccs.StreakMPWidget)
	_applyFrames(func(nm): return w._nodes.get(nm), WIDGET_FRAMES)
	w.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(w._rootNode)
	w._bindStreak()
	return w


func _adoptFinalWidget(placeholder: Control) -> EventMilestoneWidget:
	var w := Widget.new()
	EventUiUtils.adopt(w, placeholder)
	_applyFrames(func(nm): return w._nodes.get(nm), FINAL_FRAMES)
	w._bindFinal()
	w._bindStreakFinal()
	return w


func _syncMilestones(milestones: Array) -> void:
	super(milestones)
	for milestone in _milestones:
		milestone.setPressedCallback(_onPressedMilestone)
	if _finalMilestone:
		(_finalMilestone as Widget).setPressedCallback(_onPressedMilestone)


func _syncData() -> void:
	super()
	updateMilestoneState()


## claimed up to the claimed day, completed up to my streak, next after it
func updateMilestoneState() -> void:
	var streakData := StreakManager.getInstance().getData()
	var claimedDay := streakData.getClaimedDay()
	var currentStreak := streakData.getCurrentStreak()
	var getStateHelper := func(day: int) -> int:
		if day <= claimedDay:
			return StreakMilestoneWidget.STATUS_CLAIMED
		elif day <= currentStreak:
			return StreakMilestoneWidget.STATUS_COMPLETED
		return StreakMilestoneWidget.STATUS_NEXT
	var widgets := _milestones.duplicate()
	if _finalMilestone:
		widgets.append(_finalMilestone)
	for milestoneWidget in widgets:
		milestoneWidget.setState(getStateHelper.call(milestoneWidget.getDay()))


func _onPressedMilestone(milestoneWidget: EventMilestoneWidget, targetNode: CanvasItem) -> void:
	var itemId := milestoneWidget.getItemId()
	_hintDelegate.showItemHintAtNode(itemId, 2, targetNode, 40)


static func _applyFrames(lookup: Callable, frames: Array) -> void:
	for f in frames:
		var node = lookup.call(f[0])
		if node is Control:
			StreakDailyRewardPopup.setFrame(node, f[1], f[2])


## StreakMPWidget / StreakMPFinalWidget: claimed mark or claim button by state; claim when completed
class Widget extends EventMilestoneWidget:
	var _state := -1
	var _pressedCallback := Callable()

	## StreakMPWidget ctor (+ its _initEvents: the frame claims, the gift shows the hint)
	func _bindStreak() -> void:
		var img: Control = _nodes.get("_imgItem")
		if img:
			_itemW = img.size.x
		var m: Control = _nodes.get("_imgMilestone")
		if m:
			GameUtils.initPressableWidget(m, _claim)
		setTxtClaimedVisible(true)
		GameUtils.initPressableWidget(ui("_btnClaim"), _claim)

	## StreakMPFinalWidget ctor (+ its _initEvents: the inner wall shows the hint)
	func _bindStreakFinal() -> void:
		GameUtils.initPressableWidget(ui("_btnClaim"), _claim)
		(ui("_imgProgressMax") as Control).visible = false
		(ui("_imgProgress") as Control).modulate.a = 1.0
		GameUtils.initPressableWidget(ui("_panelWallInner"), _onItemTouched)

	func getDay() -> int:
		return int(_info.getAccumulate()) if _info else 0

	## the badge's start y is read again in the tree: at adopt time its anchors were not resolved yet
	var _minYInTree := false

	func showProgress(currentAccumulate: float, percent: float) -> void:
		if not _minYInTree and is_inside_tree():
			_minYInTree = true
			_minCurrentTokenY = EventUiUtils.getPos(ui("_imgCurrentToken")).y
		super(currentAccumulate, percent)

	## the request has no body (JS passes the day, the handler ignores it)
	func _claim() -> void:
		if _state == StreakMilestoneWidget.STATUS_COMPLETED:
			StreakManager.getInstance().sendClaimMilestoneRequest()

	func setGift(gift) -> void:
		super(gift)
		if _isFinal or not gift:
			return
		var amount: Control = ui("_imgAmount")
		var txt: Label = ui("_txtItemAmount")
		UIUtils.setCocosWidth(amount, maxf(91, _textWidth(txt) + 20))
		UIUtils.setPositionByPercent(txt, 0.5, 0.5)  # alignCenter
		_alignCenterNodes([ui("_imgItem"), amount], 0, ui("_nodeItem"))

	func _onItemTouched() -> void:
		if _pressedCallback.is_valid():
			_pressedCallback.call(self, ui("_panelWallInner") if _isFinal else ui("_imgItem"))

	func setPressedCallback(pressedCallback: Callable) -> void:
		_pressedCallback = pressedCallback

	func setIsUnlocked(_isUnlocked: bool) -> void:
		pass

	## StreakMilestoneInfo.Status
	func setState(state: int) -> void:
		_state = state
		var claimed: Control = ui("_nodeClaimed")
		var btn: Control = ui("_btnClaim")
		match state:
			StreakMilestoneWidget.STATUS_CLAIMED:
				claimed.visible = true
				btn.visible = false
			StreakMilestoneWidget.STATUS_COMPLETED:
				claimed.visible = false
				btn.visible = true
			StreakMilestoneWidget.STATUS_NEXT:
				claimed.visible = false
				btn.visible = false

	func getState() -> int:
		return _state

	## the single-line width of the label's text (Cocos Text content size)
	static func _textWidth(l: Label) -> float:
		var s := l.label_settings
		var font: Font = s.font if s and s.font else l.get_theme_font(&"font")
		var fs: int = s.font_size if s else l.get_theme_font_size(&"font_size")
		return font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if font else 0.0

	## UIUtils.alignCenterNodes(nodes, margin, parent): visible nodes side by side, centred in the parent
	static func _alignCenterNodes(nodes: Array, margin: float, parent: Control) -> void:
		nodes = nodes.filter(func(n): return is_instance_valid(n) and n.visible)
		if nodes.is_empty():
			return
		var width := margin * (nodes.size() - 1)
		for n in nodes:
			width += n.size.x * n.scale.x
		var x := parent.size.x * 0.5 - width * 0.5
		for n in nodes:
			var w: float = n.size.x * n.scale.x
			var ax: float = n.pivot_offset.x / n.size.x if n.size.x > 0 else 0.5
			EventUiUtils.setX(n, x + w * ax)
			x += w + margin
