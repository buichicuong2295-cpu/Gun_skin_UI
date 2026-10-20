## Event31Views — Event31GrandPrize, Event31MilestonePopup (+ widgets), Event31RankingPopup, Event31Item
## (src/game/event/event31/view/Event31GrandPrize.js, milestonePopup/*.js, ranking/*.js, lobby EventItem.js).
class_name Event31Views
extends RefCounted


## Event31GrandPrize.js (layout Ccs.Event31GrandPrize), adopted from Event31Popup._grandPrize
class GrandPrize extends EventGrandPrizeWidget:
	static func adoptFrom(placeholder: Control) -> GrandPrize:
		var g := GrandPrize.new()
		EventUiUtils.adopt(g, placeholder)
		g._bindChildren()
		g._tokenID = ItemConstants.ITEM_ID.EVENT_31_SUB_TOKEN
		return g

	func _onShowInfo() -> void:
		var popup = Event31Module.getInstance().getPopup()
		if popup:
			popup.showMilestonesPopup()

	func getPopup() -> Node:
		return Event31Module.getInstance().getPopup()


## Event31MilestonePopup.js
class MilestonePopup extends EventMilestonePopup:
	const WIDGET_SIZE := Vector2(400, 200)  # Event31MilestoneWidget.SIZE

	func _getCCSFile() -> String:
		return Ccs.Event31MilestonePopup

	func _initEventMilestoneData() -> void:
		_data = Event31Data.getInstance().getGrandPrize()

	func _initMilestoneSize() -> void:
		_milestoneSize = WIDGET_SIZE

	func _createMilestoneWidget() -> EventMilestoneWidget:
		var w := MilestoneWidget.new()
		w.syncAllChild(Ccs.Event31MilestoneWidget)
		w.size = Vector2.ZERO
		LayoutUtils.freezeAnchors(w._rootNode)
		w._bindWidget()
		return w

	func _adoptFinalWidget(placeholder: Control) -> EventMilestoneWidget:
		var w := FinalWidget.new()
		EventUiUtils.adopt(w, placeholder)
		w._bindFinal()
		return w


static func _showMilestoneHint(info: EventMilestoneData, img: Control) -> void:
	var popup = Event31Module.getInstance().getPopup()
	if not popup:
		return
	var pm = popup.getMilestonesPopup()
	if is_instance_valid(pm) and info and info.getGifts().size() > 0:
		pm.showItemHintAtNode(info.getGifts()[0].getID(), img, 50)


class MilestoneWidget extends EventMilestoneWidget:
	func _onItemTouched() -> void:
		Event31Views._showMilestoneHint(_info, ui("_imgItem"))

	func setIsUnlocked(isUnlocked: bool) -> void:
		super(isUnlocked)
		var claim: Control = _nodes.get("_imgClaim")
		if claim:
			claim.visible = isUnlocked
		var txtClaim: Control = _nodes.get("_txtClaim")
		if txtClaim:
			txtClaim.visible = false
		GameUtils.setGrayScaleEnabled(ui("_imgTokenBg"), false)
		GameUtils.setGrayScaleEnabled(ui("_imgMilestone"), isUnlocked)


class FinalWidget extends EventMilestoneWidget:
	func _onItemTouched() -> void:
		Event31Views._showMilestoneHint(_info, ui("_imgItem"))

	func setIsUnlocked(isUnlocked: bool) -> void:
		super(isUnlocked)
		GameUtils.setGrayScaleEnabled(ui("_imgTokenBg"), false)

	func setGift(gift) -> void:
		super(gift)
		if gift.getID() == ItemConstants.ITEM_ID.GOLD:
			var img: Control = ui("_imgItem")
			img.visible = true
			Utility.reloadImageTexture(img, "e31_coin.png")


## Event31Item (lobby/ui/EventItem.js): event 31 lobby icon
class Item extends EventItem:
	func _init() -> void:
		super()
		_id = EID.EVENT_31

	func getBtnFileName() -> String:
		return "event31_icon.png"

	func onBtnClicked(_sender = null) -> void:
		Event31NetworkHandler.getInstance().sendEvent31EnterRequest()

	func adjust() -> void:
		_setBtnScale(0.81)
		var x := size.x * 0.55 + _btn.size.x * _btn.scale.x * 0.35
		var y := size.y * 0.5 + _btn.size.y * _btn.scale.y * 0.32
		_place(_reddot, x, y)

	func getDefaultSize() -> Vector2:
		return Vector2(99, 99)

	func _onEarnToken() -> void:
		setRedDotVisible(Event31Data.getInstance().hasReddot())

	func setTime(remainTime: float) -> void:
		_remainTime = remainTime
		if Event31Data.getInstance().isRanking():
			_timeText.visible = true
			_timeText.text = Localization.text("room_result_title")
			return
		if haveTime():
			_timeText.visible = true
			updateRemainTime(0)
			_ticking = true
