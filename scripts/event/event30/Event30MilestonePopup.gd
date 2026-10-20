## Event30MilestonePopup — ported from src/game/event/event30/view/milestone/Event30MilestonePopup.js
## (+ Event30MilestoneWidget.js, Event30MilestoneFinalWidget.js)
class_name Event30MilestonePopup
extends EventMilestonePopup

const WIDGET_SIZE := Vector2(400, 175)  # Event30MilestoneWidget.SIZE


func _getCCSFile() -> String:
	return Ccs.Event30MilestonePopup


func _initEventMilestoneData() -> void:
	_data = Event30Manager.getInstance().getData().getGrandPrize()


func _initMilestoneSize() -> void:
	_milestoneSize = WIDGET_SIZE


func _createMilestoneWidget() -> EventMilestoneWidget:
	var w := Widget.new()
	w.syncAllChild(Ccs.Event30MilestoneWidget)
	w.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(w._rootNode)
	w._bindWidget()
	return w


func _adoptFinalWidget(placeholder: Control) -> EventMilestoneWidget:
	var w := Widget.new()
	EventUiUtils.adopt(w, placeholder)
	w._bindFinal()
	var back: Control = w.ui("_spineFxBack")
	var front: Control = w.ui("_spineFxFront")
	EventSpine.attach(back, Res.spine_event30_board_fx, "back", true)
	EventSpine.attach(front, Res.spine_event30_board_fx, "front", true)
	EventUiUtils.setLocalZOrder(back, -1)
	return w


## Event30MilestoneWidget / Event30MilestoneFinalWidget
class Widget extends EventMilestoneWidget:
	func _onItemTouched() -> void:
		var popup = Event30Manager.getInstance().getPopup()
		if not popup:
			return
		var popupMilestone = popup.getMilestonesPopup()
		if is_instance_valid(popupMilestone) and _info:
			var gifts := _info.getGifts()
			if gifts.size() > 0:
				popupMilestone.showItemHintAtNode(gifts[0].getID(), ui("_imgItem"), 50)

	func setIsUnlocked(isUnlocked: bool) -> void:
		super(isUnlocked)
		var check: Control = _nodes.get("_imgCheck")
		if check:
			check.visible = isUnlocked
