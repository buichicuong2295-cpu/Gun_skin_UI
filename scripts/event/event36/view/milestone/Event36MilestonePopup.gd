## Event36MilestonePopup — ported from src/game/event/event36/view/milestone/Event36MilestonePopup.js
## (+ Event36MilestoneWidget.js, Event36MilestoneFinalWidget.js; layouts Ccs.Event36MilestonePopup /
## Event36MilestoneWidget / Event36MilestoneFinalWidget): the token-spent milestones (EventMilestonePopup behaviour),
## gold rows for the monetization milestones, tapping a gift shows its hint.
class_name Event36MilestonePopup
extends EventMilestonePopup

const WIDGET_SIZE := Vector2(400, 180)  # Event36MilestoneWidget.SIZE
const MILESTONE_TEXTURE_NORMAL := "event36_milestone.png"
const MILESTONE_TEXTURE_MONETIZATION := "event36_milestone_gold.png"


func _init() -> void:
	super()
	var imgPopup: Control = _nodes.get("_imgPopup")
	if imgPopup:
		imgPopup.mouse_filter = Control.MOUSE_FILTER_STOP  # enableTouched(_imgPopup, true, true)
	# the badge is mirrored (scale.x -1.5) and its text with it: _txtCurrentToken.setScaleX(-1) turns the text back
	var txt: Control = _nodes.get("_txtCurrentToken")
	if txt:
		txt.scale.x = -1
		txt.resized.connect(func(): txt.pivot_offset = txt.size * 0.5)  # a longer number flips about its own centre
	EventUiUtils.setLocalZOrder(_imgCurrentToken, 100)


func _getCCSFile() -> String:
	return Ccs.Event36MilestonePopup


func _initEventMilestoneData() -> void:
	_data = Event36Manager.getInstance().getData().getGrandPrize()


func _initMilestoneSize() -> void:
	_milestoneSize = WIDGET_SIZE


func _createMilestoneWidget() -> EventMilestoneWidget:
	var w := Widget.new()
	w.syncAllChild(Ccs.Event36MilestoneWidget)
	w.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(w._rootNode)
	w._bindWidget()
	return w


func _adoptFinalWidget(placeholder: Control) -> EventMilestoneWidget:
	var w := Widget.new()
	EventUiUtils.adopt(w, placeholder)
	w._isFinalWidget = true
	if not w._nodes.has("_panelWall") and w._nodes.has("_imgMilestone"):
		w._nodes["_panelWall"] = w._nodes["_imgMilestone"]  # this._panelWall || this._imgMilestone
	w._bindFinal()
	return w


func _syncFinalMilestone(info: EventMilestoneData) -> void:
	if not info:
		if _finalMilestone:
			_finalMilestone.visible = false
		return
	_finalMilestone.visible = true
	super(info)


## onEnter / onExit: the event popup keeps a reference
func _ready() -> void:
	_setPopupRef(self)
	super()


func _exit_tree() -> void:
	_setPopupRef(null)


func _setPopupRef(popup: Node) -> void:
	var eventPopup = Event36Manager.getInstance().getPopup()
	if eventPopup and eventPopup.has_method("setMilestonesPopup"):
		eventPopup.setMilestonesPopup(popup)


## showItemHint(id, null, pos, 50) for the widgets
func showItemHint(itemId: int, node: CanvasItem, offsetY: float = 50) -> void:
	showItemHintAtNode(itemId, node, offsetY)


## Event36MilestoneWidget / Event36MilestoneFinalWidget
class Widget extends EventMilestoneWidget:
	var _isFinalWidget := false

	func _onItemTouched() -> void:
		var popup = _getMilestonePopup()
		if not is_instance_valid(popup) or not _info:
			return
		var gifts := _info.getGifts()
		if gifts.size() > 0:
			popup.showItemHint(gifts[0].getID(), ui("_imgItem"), 50)

	func _getMilestonePopup() -> Node:
		var parent := get_parent()
		while parent:
			if parent.has_method("showItemHint"):
				return parent
			parent = parent.get_parent()
		var popup = Event36Manager.getInstance().getPopup()
		if not popup or not popup.has_method("getMilestonesPopup"):
			return null
		return popup.getMilestonesPopup()

	func setInfo(info: EventMilestoneData) -> void:
		super(info)
		if not _isFinalWidget:
			_syncMilestoneTexture(info)

	func _syncMilestoneTexture(info: EventMilestoneData) -> void:
		var img: Control = _nodes.get("_imgMilestone")
		if not img:
			return
		var monetization: bool = info is Event36MilestoneData and info.isMonetization()
		UIUtils.loadTexture(img, MILESTONE_TEXTURE_MONETIZATION if monetization else MILESTONE_TEXTURE_NORMAL)

	func setIsUnlocked(isUnlocked: bool) -> void:
		super(isUnlocked)
		if _isFinalWidget:
			var fx: Control = _nodes.get("_imgFx")
			if fx:
				fx.visible = not isUnlocked
			return
		var check: Control = _nodes.get("_imgCheck")
		if check:
			check.visible = isUnlocked
		var claim: Control = _nodes.get("_imgClaim")
		if claim:
			claim.visible = false

	func setIndex(index: int) -> void:
		EventUiUtils.setLocalZOrder(self, index)
