## OfferIcon — src/offer/view/root/OfferIcon.js + OfferIconBase001.js and the icon themes (OfferIcon001..008,
## ZLP (OfferIconZLP.js, was OfferIconZaloPay.js), Spine 001/002, Premium): the offer picture (glow behind), its countdown; tap = the offer popup.
## Zero-size node, origin = the icon centre (the ccs root). Hidden when the offer runs out (delegate.onIconHide).
## The running magic wand's badge (OfferCouponBadge, +N%) sits on its top right (refreshCoupon); the icon is listed in
## OfferManager while in the tree (the coupon trails fly to it).
## The churn themes 13..17 (OfferChurnIcon01..05) are pictures; OfferIconPaymentChannel (theme 100, createPaymentChannel:
## the lobby's first pay offer icon) adds its channel's logo, opens OfferLayerPaymentChannel and leaves on a purchase
## on its channel.
class_name OfferIcon
extends BaseNode

## icon theme -> [frame, button anchor, button scale, spine atlas (Spine 001 / 002) or ""]
const THEMES := {
	1: ["offer_icon_001.png", Vector2(0.5, 0.5), 0.6, ""],
	2: ["offer_icon_002.png", Vector2(0.55, 0.32), 0.6, ""],
	3: ["offer_icon_003.png", Vector2(0.68, 0.31), 0.6, ""],
	4: ["offer_icon_004.png", Vector2(0.68, 0.32), 0.6, ""],
	5: ["offer_icon_005.png", Vector2(0.63, 0.3), 0.6, ""],
	6: ["offer_icon_006.png", Vector2(0.5, 0.5), 0.75, ""],
	7: ["offer_icon_007.png", Vector2(0.4, 0.46), 0.75, ""],
	8: ["offer_icon_008.png", Vector2(0.34, 0.44), 0.75, ""],
	10: ["offer_icon_009.png", Vector2(0.56, 0.43), 0.75, Res.spine_icon_onboard_atlas],
	11: ["offer_icon_009.png", Vector2(0.56, 0.43), 0.75, Res.spine_icon_schedule_atlas],
	12: ["offer_icon_zlp.png", Vector2(0.56, 0.43), 0.75, ""],  # OfferZLPIcon
	13: ["offer_icon_011.png", Vector2(0.56, 0.43), 0.75, ""],  # OfferChurnIcon03
	14: ["offer_icon_013.png", Vector2(0.56, 0.43), 0.75, ""],  # OfferChurnIcon05
	15: ["offer_icon_010.png", Vector2(0.56, 0.43), 0.75, ""],  # OfferChurnIcon04
	16: ["offer_icon_012.png", Vector2(0.56, 0.43), 0.75, ""],  # OfferChurnIcon02
	17: ["offer_icon_014.png", Vector2(0.56, 0.43), 0.75, ""],  # OfferChurnIcon01
	19: ["offer_premium_1.png", Vector2(0.56, 0.43), 0.7, ""],
	20: ["offer_premium_2.png", Vector2(0.56, 0.43), 0.7, ""],
	21: ["offer_premium_3.png", Vector2(0.56, 0.43), 0.7, ""],
	100: ["icon_1stPayChannel.png", Vector2(0.5, 0.5), 1.0, ""],  # OfferIconPaymentChannel
}
const THEME_PAYMENT_CHANNEL := 100
const SIZE := Vector2(OfferConstant.ICON_WIDTH, OfferConstant.ICON_HEIGHT)

var _id := 0
var _exp := 0.0
var _theme := 1
var _isShowing := false
var _isHiding := false
var _offerLayerParent: Node = null
var _delegate: Object = null
var _offer: Offer = null
var _btnOffer: TextureButton
var _txtTime: Label
var _spine: SpineSprite = null
var _tick := 0.0
var _couponBadge: OfferCouponBadge = null
var _channelInfo: PaymentChannelInfo = null  # OfferIconPaymentChannel
var _timeWidth := 80.0


## OfferIcon.create(theme)
static func create(iconTheme: int) -> OfferIcon:
	var icon := OfferIcon.new()
	icon._theme = iconTheme if THEMES.has(iconTheme) else 1
	icon._initCCS()
	return icon


func _init() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _initCCS() -> void:
	syncAllChild(Res.offer_icon_base_001_ccs)
	var t: Array = THEMES[_theme]
	name = "_iconOfferPremium" if _theme >= 19 else "_iconOffer%03d" % _theme
	var light: Control = ui("_imgLight1")
	light.pivot_offset = light.size * 0.5
	light.create_tween().set_loops().tween_property(light, "rotation_degrees", 360.0, 2.0).as_relative()  # rotateForever
	_btnOffer = ui("_btnOffer")
	_txtTime = ui("_txtTime")
	var tex := ResMgr.getFrame(t[0])
	if tex == null:
		tex = ResMgr.getFrame("offer_icon_001.png")
	if tex:
		var center := _btnOffer.position + _btnOffer.size * 0.5  # the layout puts the button centre on the origin
		_btnOffer.texture_normal = tex
		_btnOffer.texture_pressed = tex
		_btnOffer.ignore_texture_size = true
		_btnOffer.stretch_mode = TextureButton.STRETCH_SCALE
		_btnOffer.size = tex.get_size()
		var anchor: Vector2 = t[1]
		_btnOffer.pivot_offset = _btnOffer.size * Vector2(anchor.x, 1 - anchor.y)  # Cocos anchor: y from the bottom
		_btnOffer.position = center - _btnOffer.pivot_offset
		_btnOffer.scale = Vector2.ONE * float(t[2])
	_btnOffer.pressed.connect(_onClicked)
	if t[3] != "":  # OfferIconSpine: the spine instead of the picture
		_btnOffer.self_modulate.a = 0
		_spine = SpineUtils.createFromAtlas(t[3])
		if _spine:
			_spine.get_animation_state().set_animation("idle", true, 0)
			_spine.scale = Vector2.ONE * (0.5 if _theme == 10 else 0.7)
			_spine.position = Vector2(0, 30 if _theme == 10 else 0)  # Cocos (0, -30): y up
			getRootNode().add_child(_spine)
			getRootNode().move_child(_txtTime, -1)


## new OfferIconPaymentChannel(channelInfo, remainTime): the first pay offer of the channel (the caller sets the EXP)
static func createPaymentChannel(channelInfo: PaymentChannelInfo, _remainTime: float = 0.0) -> OfferIcon:
	var icon := OfferIcon.create(THEME_PAYMENT_CHANNEL)
	icon.name = "_iconOfferFirstPay"
	icon._channelInfo = channelInfo
	icon._adjustPaymentChannel()
	return icon


## OfferIconPaymentChannel._adjust: content 100 x 90 with the ccs at (0.5, 0.58) of it, the time 37 under the ccs root
## (font 32, fit 90), no lights, the channel's logo at (0.49, 0.58) of the button (scale 0.5)
func _adjustPaymentChannel() -> void:
	var root := getRootNode()
	root.position.y -= 90 * 0.08
	_txtTime.position.y += 37 - (_txtTime.position.y + _txtTime.size.y * 0.5)
	LabelStyle.setFontSize(_txtTime, 32)
	_timeWidth = 90
	(ui("_imgLight0") as Control).visible = false
	(ui("_imgLight1") as Control).visible = false
	if _channelInfo == null:
		return
	var iconChannel := TextureRect.new()
	iconChannel.name = "_iconChannel"
	iconChannel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	iconChannel.texture = ResMgr.getFrame(ShopConstant.channelToLogo(_channelInfo.channel))
	if iconChannel.texture:
		iconChannel.size = iconChannel.texture.get_size()
	iconChannel.pivot_offset = iconChannel.size * 0.5
	iconChannel.scale = Vector2.ONE * 0.5
	iconChannel.position = _btnOffer.size * Vector2(0.49, 0.42) - iconChannel.pivot_offset
	_btnOffer.add_child(iconChannel)


func getChannelInfo() -> PaymentChannelInfo:
	return _channelInfo


## checkAndHide (CUSTOM_EVENT.ON_PAY_SUCCESS, the channel): a purchase on this channel ends its first pay offer
func checkAndHide(channel = null) -> void:
	if _channelInfo and channel is int and _channelInfo.channel == channel:
		hide_()


func _ready() -> void:
	if _channelInfo:
		EventBus.addListenerToNode(self, ShopModule.EVENT_PAY_SUCCESS, checkAndHide)
	show_()


func _enter_tree() -> void:
	OfferManager.getInstance().addOfferIcon(self)
	refreshCoupon()


func _exit_tree() -> void:
	OfferManager.getInstance().removeOfferIcon(self)


func _process(dt: float) -> void:
	_tick += dt
	if _tick >= 0.5:
		_tick = 0
		updateRemainTime()


func updateRemainTime() -> void:
	if _exp < 0:
		_txtTime.visible = false
		set_process(false)
		return
	var remain := _exp - Time.get_unix_time_from_system()
	if remain <= 0:
		hide_()
	else:
		_txtTime.text = TimeUtil.formatCountdownTime(remain)
		TextUtils.fitTextWidth(_txtTime, _timeWidth)
		_checkCouponIconRemainTime()


func _onClicked() -> void:
	if _channelInfo:  # OfferIconPaymentChannel._onClicked
		OfferLayerPaymentChannel.showOffer(_channelInfo, _exp - TimeUtil.now(), null, Callable(), false)
		return
	OfferManager.getInstance().showOffer(_id, _offerLayerParent, Callable(), false)


func setID(id: int) -> void:
	_id = id


func getID() -> int:
	return _id


func setEXP(exp: float) -> void:
	_exp = exp
	_txtTime.visible = exp >= 0
	if exp >= 0:
		updateRemainTime()
	set_process(exp >= 0)


func setDelegate(d: Object) -> void:
	_delegate = d


func setOfferLayerParent(p: Node) -> void:
	_offerLayerParent = p


func setInfo(offer: Offer) -> void:
	_offer = offer


# ──────────────────────── Offer coupon badge ────────────────────────

## the badge of the coupon that runs out first (removed without one); true when the icon has a badge now
func refreshCoupon() -> bool:
	var coupon := OfferManager.getInstance().getNextExpiringCoupon()
	if coupon == null:
		removeCouponBadge()
		return false
	if not is_instance_valid(_couponBadge):
		_couponBadge = OfferCouponBadge.create()
		CCZOrder.addChild(self, _couponBadge, 100)
		adjustCouponBadge()
	_couponBadge.setCoupon(coupon)
	return true


func getCouponBadge() -> OfferCouponBadge:
	return _couponBadge if is_instance_valid(_couponBadge) else null


func _checkCouponIconRemainTime() -> void:
	if is_instance_valid(_couponBadge) and _couponBadge.isExpired():
		refreshCoupon()


func removeCouponBadge() -> void:
	if is_instance_valid(_couponBadge):
		_couponBadge.queue_free()
	_couponBadge = null


## setScale(0.8), setPosition(26, 18) (Cocos, y up from the icon centre); the payment channel icon (89, 67) of its
## 100 x 90 content
func adjustCouponBadge() -> void:
	_couponBadge.scale = Vector2.ONE * 0.8
	_couponBadge.position = Vector2(39, -22) if _channelInfo else Vector2(26, -18)


## OfferManager.refreshOfferIconCoupon: scaleTo(0.2, 1.15), scaleTo(0.1, 1)
func popCoupon() -> void:
	if _isHiding:
		return
	var base := Vector2.ONE * _baseScale()
	var t := create_tween()
	t.tween_property(self, "scale", base * 1.15, 0.2)
	t.tween_property(self, "scale", base, 0.1)


## show: pops in (meow actionMaker.showPopup)
func show_() -> void:
	if _isShowing:
		return
	_isShowing = true
	visible = true
	scale = Vector2.ONE * 0.6 * _baseScale()
	var t := create_tween()
	t.tween_property(self, "scale", Vector2.ONE * _baseScale(), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


var _scale0 := 1.0


func _baseScale() -> float:
	return _scale0


## setScale(s) of the JS (the container / menu scale the icon)
func setBaseScale(s: float) -> void:
	_scale0 = s
	scale = Vector2.ONE * s


## hide: shrinks out, tells the delegate, leaves
func hide_() -> void:
	if _isHiding or not is_inside_tree():
		return
	_isHiding = true
	set_process(false)
	var t := create_tween()
	t.tween_property(self, "scale", Vector2.ZERO, 0.2)
	t.tween_callback(func():
		if _delegate and _delegate.has_method("onIconHide"):
			_delegate.onIconHide(self)
		var lobby := ScreenMgr.getCurrScreen() if _channelInfo else null
		queue_free()
		if lobby is LobbyLayer:  # OfferIconPaymentChannel.hide / onHide: the next channel's icon, the column again
			lobby._initOffersFirstPay()
			lobby.relayoutOffer2())


func isHiding() -> bool:
	return _isHiding
