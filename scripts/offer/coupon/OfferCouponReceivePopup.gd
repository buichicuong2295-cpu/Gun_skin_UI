## OfferCouponReceivePopup — src/game/offer-coupon/OfferCouponReceivePopup.js (layout Ccs.OfferCouponReceivePopup):
## "Congratulations, you get" the magic wand (its glow looping: the nested OfferCouponParticle), its duration
## ("1 ngày"), the "+N% gold / gems in the offer packs" description. Claim (or any close): the wands fly from the
## item to every offer icon on screen (OfferCouponTrail). Shown once per user (OfferManager._processWhenReceiveOfferCoupon).
class_name OfferCouponReceivePopup
extends PopupBehavior

const POPUP_NAME := "OfferCouponReceivePopup"

var _claimed := false


## OfferCouponReceivePopup.showPopup(couponItemId, amount)
static func showPopup(couponItemId: int, amount: float, parent: Node = null) -> OfferCouponReceivePopup:
	if parent == null:
		parent = PopupManager.getParentForPopup()
	if parent == null:
		return null
	var popup := OfferCouponReceivePopup.new()
	popup.setCouponId(couponItemId, amount)
	PopupManager.showLayer(popup, POPUP_NAME, parent)
	return popup


func _init() -> void:
	super()
	name = POPUP_NAME
	syncAllChild(Ccs.OfferCouponReceivePopup)
	_initPopup()
	var effect: Node = ui("_couponEffect")
	var anim := effect.get_node_or_null("AnimationPlayer") as AnimationPlayer if effect else null
	if anim and anim.has_animation("idle"):  # playCCSAnimIdle(0, null, -1)
		anim.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		anim.play("idle")
	GameUtils.initPressableWidget(ui("_layoutClaim"), hide_popup)


func _ready() -> void:
	super()
	for n in ["_txtTitle", "_txtClaim"]:  # autoFitSingleLine (in the tree: the percent widths are real)
		var t := ui(n) as Label
		TextUtils.fitTextWidth(t, t.size.x)


## setCouponId(itemId, amount): amount = days (1 coupon = 1 day)
func setCouponId(itemId: int, amount: float) -> void:
	var percent := OfferCouponUtils.getPercent(itemId)
	var percentStr := OfferCouponUtils.htmlText(StrUtils._str(percent) + "%", "#6CF85F", 27)
	var descString := Localization.text("txt_offer_coupon_description").replace("{percent}", percentStr) \
		.replace("{gold_icon}", OfferCouponUtils.htmlImage("common_small_gold.png", 0.8)) \
		.replace("{gem_icon}", OfferCouponUtils.htmlImage("common_small_diamond.png", 0.8))
	var txt = ui("_txtDescription")
	if txt is HtmlText:
		(txt as HtmlText).setString(descString)
	elif txt is Label:
		(txt as Label).text = descString
	(ui("_txtTime") as Label).text = toNumDay(amount * OfferConstant.OFFER_COUPON.SECONDS_PER_ITEM)


## TimeUtil.toNumDay: "N ngày"
static func toNumDay(seconds: float) -> String:
	return str(int(floorf(seconds / 86400))) + " " + Localization.text("TXT_DAY").to_lower()


func hide_popup() -> void:
	var wasHiding := _isHiding
	super()
	if not wasHiding and (_isHiding or is_queued_for_deletion()):  # the hide went through
		_claim()


func isClaimed() -> bool:
	return _claimed


## the wands fly from the item to the offer icons (those showing a coupon badge)
func _claim() -> void:
	if _claimed:
		return
	_claimed = true
	var parent := get_parent()
	if parent == null:
		return
	for offerIcon in OfferManager.getInstance().getAllOfferIcons():
		if offerIcon.has_method(&"refreshCoupon"):
			OfferCouponTrail.createAnimFromToNode(parent, ui("_imgItem"), offerIcon)
