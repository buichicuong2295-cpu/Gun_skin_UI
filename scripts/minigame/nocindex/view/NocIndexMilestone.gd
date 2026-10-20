## NocIndexMilestone — ported from src/game/mini-game/menu/nocindex/view/milestone/ (NocIndexGrandPrize.js,
## NocIndexMilestonePopup.js, NocIndexMilestoneWidget.js, NocIndexMilestoneFinalWidget.js)
## "Hành Trình Cá Mập" (mRP): the progress bar on the funding tab (tap -> popup) and the milestone popup.
## Display only: reached milestones are claimed by NocIndexScene (GDD §2.7).
class_name NocIndexMilestone
extends RefCounted


## NocIndexGrandPrize: the bar (no flying "+N": the scene shows its own collect text); progress "60.366/77.000"
class GrandPrize extends EventGrandPrizeWidget:
	static func adoptFrom(placeholder: Control) -> GrandPrize:
		var g := GrandPrize.new()
		EventUiUtils.adopt(g, placeholder)
		g._bindChildren()
		g._tokenID = NocIndexConstants.CandleItemId
		NocIndexUi.pressable(g.ui("_imgBg"), g._onShowInfo)
		NocIndexUi.pressable(g.ui("_imgProgressBg"), g._onShowInfo)
		return g

	func animEarnScore(_score: float) -> void:
		pass

	func _onShowInfo() -> void:
		MilestonePopup.open()

	func getPopup() -> Node:
		var s := ScreenMgr.getCurrScreen()
		return s.get_node_or_null(MilestonePopup.POPUP_NAME) if s else null

	## no event claim: drop the shown gifts and let the scene claim
	func collectGifts(_gifts: Array, callback: Callable) -> void:
		if is_instance_valid(_nodeClaimGift):
			for c in _nodeClaimGift.get_children():
				c.queue_free()
		_cacheGifts = []
		_dropGifts = []
		get_tree().create_timer(0.3).timeout.connect(func():
			if callback.is_valid():
				callback.call())

	func getGiftScale() -> float:
		return 0.79

	## all milestones reached: "claimed all" instead of the numbers, the last gift hidden
	func setTextProgress(current: float, next: float) -> void:
		var maxed := _grandPrizeData != null and _grandPrizeData.getNextMilestone() == null
		if hasUi("_imgGrandprizeContainer"):
			(ui("_imgGrandprizeContainer") as Control).visible = not maxed
		if maxed:
			_setProgressString(Localization.text("txt_claimed_full"))
			return
		_setProgressString(MeowUtils.formatNumber(current, 9, true) + "/" + MeowUtils.formatNumber(next, 9, true))


## NocIndexMilestonePopup: the 20 milestones (scroll) + the note "get reward tickets {icon} by selling"
class MilestonePopup extends EventMilestonePopup:
	const POPUP_NAME := "noc_index_milestone_popup"
	const REWARD_ICON_TAG := "<img src=#icons/icon_TangTruong.png width=36 height=36>"
	const WIDGET_SIZE := Vector2(400, 200)

	static func open() -> void:
		var s := ScreenMgr.getCurrScreen()
		if not is_instance_valid(s) or s.has_node(POPUP_NAME) or not NocIndexData.getInstance().getMilestone():
			return
		var p := MilestonePopup.new()
		p.name = POPUP_NAME
		p.z_index = 100
		s.add_child(p)
		p.show_popup()

	func _init() -> void:
		super()
		if hasUi("_txtNote"):
			ui("_txtNote").setString(Localization.text("txt_noc_index_milestone_note").replace("{icon}", REWARD_ICON_TAG))

	func _getCCSFile() -> String:
		return Ccs.NocIndexMilestonePopup

	func _initEventMilestoneData() -> void:
		_data = NocIndexData.getInstance().getMilestone()

	func _initMilestoneSize() -> void:
		_milestoneSize = WIDGET_SIZE

	func _createMilestoneWidget() -> EventMilestoneWidget:
		var w := Widget.new()
		w.syncAllChild(Ccs.NocIndexMilestoneWidget)
		w.size = Vector2.ZERO
		LayoutUtils.freezeAnchors(w._rootNode)
		w._bindWidget()
		w._ownerPopup = self
		return w

	func _adoptFinalWidget(placeholder: Control) -> EventMilestoneWidget:
		var w := FinalWidget.new()
		EventUiUtils.adopt(w, placeholder)
		w._bindFinal()
		w._ownerPopup = self
		return w


## NocIndexMilestoneWidget: reached -> tick, the bar greyed; tap = gift hint
class Widget extends EventMilestoneWidget:
	var _ownerPopup = null

	func _onItemTouched() -> void:
		if is_instance_valid(_ownerPopup) and _info and _info.getGifts().size() > 0:
			_ownerPopup.showItemHintAtNode(_info.getGifts()[0].getID(), ui("_imgItem"), 50)

	func setIsUnlocked(isUnlocked: bool) -> void:
		super(isUnlocked)
		(ui("_imgClaim") as Control).visible = isUnlocked
		(ui("_txtClaim") as Control).visible = false
		GameUtils.setGrayScaleEnabled(ui("_imgTokenBg"), false)
		GameUtils.setGrayScaleEnabled(ui("_imgMilestone"), isUnlocked)


## NocIndexMilestoneFinalWidget: the premium last milestone (gold shows a chest)
class FinalWidget extends EventMilestoneWidget:
	var _ownerPopup = null

	func _onItemTouched() -> void:
		if is_instance_valid(_ownerPopup) and _info and _info.getGifts().size() > 0:
			_ownerPopup.showItemHintAtNode(_info.getGifts()[0].getID(), ui("_imgItem"), 50)

	func setIsUnlocked(isUnlocked: bool) -> void:
		super(isUnlocked)
		GameUtils.setGrayScaleEnabled(ui("_imgTokenBg"), false)

	func setGift(gift) -> void:
		super(gift)
		if gift and gift.getID() == ItemConstants.ITEM_ID.GOLD:
			var img: Control = ui("_imgItem")
			img.visible = true
			UIUtils.loadTexture(img, "icons/chest.png")

	func setTxtClaimedVisible(v: bool) -> void:
		if hasUi("_txtClaimed"):
			(ui("_txtClaimed") as Control).visible = v
		if hasUi("_imgClaim"):
			(ui("_imgClaim") as Control).visible = v
