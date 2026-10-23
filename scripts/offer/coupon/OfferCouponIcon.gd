## OfferCouponIcon — src/game/offer-coupon/OfferCouponIcon.js (layout Ccs.OfferCouponIcon, + ck.CountdownTimer): the
## running magic wand on an offer popup (OfferLayer / OfferPremiumLayer _nodeCoupon): its "+N%" with the gold / gem
## icons, the time left of the coupon that ends first; a tap shows its tooltip (the nested GiftVoucherToolTip3: the
## coupon description), a tap anywhere hides it. The gold amounts of the popup get a trail from it (OfferLayer).
## Zero-size node, origin = the icon centre (the ccs root).
class_name OfferCouponIcon
extends BaseNode

var _coupon: OfferCouponData = null
var _clickCallback: Callable = Callable()
var _toolTipIsShown := false
var _expireTime := 0.0
var _tick := 0.0
var _tooltip: Control = null
var _tooltipAnim: AnimationPlayer = null


## OfferCouponIcon.create()
static func create() -> OfferCouponIcon:
	var icon := OfferCouponIcon.new()
	icon.syncAllChild(Ccs.OfferCouponIcon)
	icon.name = "OfferCouponIcon"
	icon._init_()
	return icon


func _init_() -> void:
	GameUtils.initPressableWidget(ui("_layoutTouch"), _onClicked)
	_tooltip = ui("_tooltip")
	_tooltip.visible = false
	_tooltipAnim = _tooltip.get_node_or_null("AnimationPlayer") as AnimationPlayer
	set_process(false)


## the touch-outside listener: any press (not on the icon) hides the shown tooltip
func _input(event: InputEvent) -> void:
	if _toolTipIsShown and event is InputEventMouseButton and event.pressed:
		var touch: Control = ui("_layoutTouch")
		if not touch.get_global_rect().has_point(event.position):
			_hideTooltip()


func _onClicked() -> void:
	if _toolTipIsShown:
		_hideTooltip()
	_tooltip.visible = true
	shrinkBgToDescription()  # (the wrapped height is only known once in the tree)
	_playTooltip("show")
	_toolTipIsShown = true
	if _clickCallback.is_valid():
		_clickCallback.call(self)


func _hideTooltip() -> void:
	_toolTipIsShown = false
	_playTooltip("hide")


func _playTooltip(anim: String) -> void:
	if _tooltipAnim and _tooltipAnim.has_animation(anim):
		_tooltipAnim.stop()
		_tooltipAnim.play(anim)


func isTooltipShown() -> bool:
	return _toolTipIsShown


func getCouponData() -> OfferCouponData:
	return _coupon


func setCoupon(coupon: OfferCouponData) -> void:
	_coupon = coupon
	setExpireTime(coupon.getMinExpiredSeconds())
	(ui("_txtPercent") as Label).text = "+" + StrUtils._str(coupon.getPercentValue()) + "%"
	var description := OfferCouponUtils.getHtmlDescription(coupon.getCouponId(), "ItemHint")
	var textDescription = ui("_txtDescription")
	if textDescription is HtmlText:
		(textDescription as HtmlText).setString(description)
		shrinkBgToDescription()


## GiftVoucherToolTip.shrinkBgToDescription: the tooltip board fits the description (min 70, padding 25)
func shrinkBgToDescription() -> void:
	var txt = ui("_txtDescription")
	var bg: Control = ui("_toolTip")
	if txt is HtmlText and bg:
		bg.size.y = maxf((txt as HtmlText).getRealContentSize().y + 25, 70)


func setClickCallback(callback: Callable) -> void:
	_clickCallback = callback


# ──────────────────────── ck.CountdownTimer ────────────────────────

func setExpireTime(seconds: float) -> void:
	_expireTime = seconds
	(ui("_txtTimeLeft") as Label).visible = true
	_updateTime()
	set_process(_expireTime > 0 and _expireTime > TimeUtil.now())


func _process(dt: float) -> void:
	_tick += dt
	if _tick >= 0.5:
		_tick = 0
		_updateTime()


func _updateTime() -> void:
	var timeLeft := _expireTime - TimeUtil.now()
	if _expireTime < 0 or timeLeft <= 0:
		onTimeExpired()
		return
	(ui("_txtTimeLeft") as Label).text = TimeUtil.formatCountdownTime(timeLeft)


func onTimeExpired() -> void:
	set_process(false)
	(ui("_txtTimeLeft") as Label).visible = false
