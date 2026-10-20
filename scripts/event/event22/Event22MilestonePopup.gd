## Event22MilestonePopup — ported from src/game/event/event22/view/milestonePopup/Event22MilestonePopup.js
## (+ Event22MilestoneWidget.js, Event22MilestoneFinalWidget.js)
class_name Event22MilestonePopup
extends EventMilestonePopup

const WIDGET_SIZE := Vector2(400, 200)  # Event22MilestoneWidget.SIZE


func _getCCSFile() -> String:
	return Ccs.Event22MilestonePopup


func _initEventMilestoneData() -> void:
	_data = Event22Data.getInstance().getGrandPrize()


func _initMilestoneSize() -> void:
	_milestoneSize = WIDGET_SIZE


func _createMilestoneWidget() -> EventMilestoneWidget:
	var w := Widget.new()
	w.syncAllChild(Ccs.Event22MilestoneWidget)
	w.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(w._rootNode)
	w._bindWidget()
	return w


func _adoptFinalWidget(placeholder: Control) -> EventMilestoneWidget:
	var w := FinalWidget.new()
	EventUiUtils.adopt(w, placeholder)
	w._bindFinal()
	return w


static func _showHint(info: EventMilestoneData, img: Control) -> void:
	var popup = Event22Module.getInstance().getPopup()
	if not popup:
		return
	var pm = popup.getMilestonesPopup()
	if is_instance_valid(pm) and info and info.getGifts().size() > 0:
		pm.showItemHintAtNode(info.getGifts()[0].getID(), img, 50)


## Event22MilestoneWidget: an unlocked milestone gets the grey card + check mark
class Widget extends EventMilestoneWidget:
	func _onItemTouched() -> void:
		Event22MilestonePopup._showHint(_info, ui("_imgItem"))

	func setIsUnlocked(isUnlocked: bool) -> void:
		super(isUnlocked)
		GameUtils.setGrayScaleEnabled(ui("_imgMilestone"), isUnlocked)
		GameUtils.setGrayScaleEnabled(ui("_imgTokenBg"), false)
		var check: Control = _nodes.get("_imgCheck")
		if check:
			check.visible = isUnlocked


class FinalWidget extends EventMilestoneWidget:
	func _onItemTouched() -> void:
		Event22MilestonePopup._showHint(_info, ui("_imgItem"))

	func setIsUnlocked(isUnlocked: bool) -> void:
		super(isUnlocked)
		GameUtils.setGrayScaleEnabled(ui("_imgTokenBg"), false)
		var check: Control = _nodes.get("_imgCheck")
		if check:
			check.visible = isUnlocked
