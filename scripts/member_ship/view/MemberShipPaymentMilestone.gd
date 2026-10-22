## MemberShipPaymentMilestone — ported from src/game/member-ship/view/MemberShipPaymentMilestone.js
## (layout Ccs.MemberShipPaymentMilestone) The main popup's point bar: the 4-month points / promotion points, the
## next rank's card (MemberShipCard as review, by rank) at the end; top rank: the points only, full bar. Tap (bar or
## card): the extend popup.
## Zero-size node, origin = the bar centre.
class_name MemberShipPaymentMilestone
extends BaseNode

const PROGRESS_LEN := 298.0

var _card: MemberShipCard = null
var _synced := false


static func create() -> MemberShipPaymentMilestone:
	return MemberShipPaymentMilestone.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.MemberShipPaymentMilestone)
	name = "MemberShipPaymentMilestone"
	GameUtils.initPressableWidget(ui("_imgProgressBg"), _onProgressTouched)


func _onProgressTouched() -> void:
	MemberShipExtendPopup.showPopup(false)


func _ready() -> void:
	if not _synced:
		_synced = true
		_syncData()


func _syncData() -> void:
	_syncProgress(MemberShipData.getInstance())


func getCard() -> MemberShipCard:
	return _card


func _syncProgress(data: MemberShipData) -> void:
	if data == null:
		return
	var currentMemberId := data.getCurrentMemberId()
	var point4M := data.getPoint4M()
	var promotionPoint := data.getPromotionPoint()
	var strCurrentPoint := MeowUtils.formatNumber(point4M, 13, true)
	var strPromotionPoint := MeowUtils.formatNumber(promotionPoint, 13, true)
	var txtPoint := ui("_txtPoint") as Label
	var nodeDot := ui("_nodeDot") as Control
	var progress := ui("_imgProgress") as Control
	if promotionPoint < 0:  # max level
		UIUtils.setCocosX(txtPoint, nodeDot.position.x * 0.5)
		txtPoint.text = strCurrentPoint
		nodeDot.visible = false
		UIUtils.setCocosWidth(progress, PROGRESS_LEN)
		return
	nodeDot.visible = true
	txtPoint.text = strCurrentPoint + "/" + strPromotionPoint
	UIUtils.setCocosWidth(progress, clampf(point4M / promotionPoint, 0.0, 1.0) * nodeDot.position.x if promotionPoint > 0 else 0.0)
	var hasCard := MemberShipData.getInstance().isHavingCard()
	var isLowestWithoutCard := currentMemberId == MemberShipConstants.MEMBER_ID.CA_HE and not hasCard
	var nextMemberId := currentMemberId if isLowestWithoutCard else data.getNextMemberId(currentMemberId)
	if _card and is_instance_valid(_card):
		_card.queue_free()
	_card = MemberShipCard.create()
	_card.scale = Vector2.ONE * 0.75
	nodeDot.add_child(_card)
	_card.setCardInfo(nextMemberId)
	_card.deactive()
	_card.setAsReview(_onProgressTouched)
