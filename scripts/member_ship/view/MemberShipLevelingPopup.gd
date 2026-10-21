## MemberShipLevelingPopup — ported from src/game/member-ship/view/MemberShipLevelingPopup.js
## (layout Ccs.MemberShipLevelingPopup) "Benefits of each level": the card line (MemberShipCardPanel; tap a card or
## swipe the line) and the chosen card's benefits (rows 75 apart, zooming in one after another).
## (MemberShipCard, in the same JS file, is MemberShipCard.gd.) The JS swipe compares the touch begin / end x on the
## card panel (right = next); here a swipe needs SWIPE_MIN px so a tap on a card only chooses it.
class_name MemberShipLevelingPopup
extends PopupBehavior

const BENEFIT_DY := 75.0
const SWIPE_MIN := 20.0

var _benefits: Array = []  # MemberShipBenefitMilestone
var _cardPanel: MemberShipCardPanel = null
var _beganTouchPos = null  # Vector2 or null


func _init() -> void:
	super()
	syncAllChild(Ccs.MemberShipLevelingPopup)
	_initPopup()
	(ui("_imgPopup") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	_localize()


func ovr_rootNode() -> Control:
	return ui("_imgPopup")


func _localize() -> void:
	(ui("_txtPoint") as Label).text = Localization.text("txt_member_leveling_2")
	(ui("_txtTitle") as Label).text = Localization.text("txt_member_leveling_1").to_upper()
	Utility.reloadImageTexture(ui("_imgTitleBenefit"), "txt_member_ship_benefit.png")
	UIUtils.loadTexture(ui("_imgPopup"), Res.background_member_ship_popup_leveling)


func _ready() -> void:
	super()
	_addCardPanel()


func _addCardPanel() -> void:
	var img := ui("_imgPopup") as Control
	_cardPanel = MemberShipCardPanel.create()
	_cardPanel.setChangeCardCallBack(setBenefits)
	_cardPanel.position = UIUtils.cocosToLocal(img, Vector2(img.size.x * 0.5, img.size.y * 0.63))
	img.add_child(_cardPanel)


func getCardPanel() -> MemberShipCardPanel:
	return _cardPanel


func getBenefits() -> Array:
	return _benefits


## checkTouchBegan / checkTouchEnd: a swipe on the card panel
func _input(event: InputEvent) -> void:
	if _cardPanel == null or not visible or _isHiding:
		return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var e := event as InputEventMouseButton
	if e.pressed:
		var c := _cardPanel.getContainer()
		_beganTouchPos = e.position if c and c.get_global_rect().has_point(e.position) else null
		return
	if _beganTouchPos == null:
		return
	var dx: float = e.position.x - _beganTouchPos.x
	_beganTouchPos = null
	if absf(dx) < SWIPE_MIN:
		return
	if dx > 0:
		_cardPanel.moveNext()
	else:
		_cardPanel.moveBack()


func setBenefits(cardId: int) -> void:
	var cardInfo := MemberShipData.getInstance().getMemberShipCardInfo(cardId)
	var benefits := cardInfo.getTotalBenefits() if cardInfo else []
	_benefits = MemberShipUtils.fillBenefitList(ui("_scrollViewBenefit"), benefits, BENEFIT_DY)
	for i in _benefits.size():
		_benefits[i].show_(i * 0.07)


## (unused in the JS: the milestones in the common frame)
func customMilestoneBenefit(milestone: MemberShipBenefitMilestone) -> void:
	if milestone == null:
		return
	milestone._txtColor = "<font color=#44B2F2>"
	UIUtils.loadTexture(milestone.ui("_imgFrame"), "member_frame_benefit_common.png")
