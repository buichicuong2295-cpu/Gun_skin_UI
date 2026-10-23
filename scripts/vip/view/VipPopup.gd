## VipPopup — ported from src/game/vip/view/VipPopup.js (layout Ccs.VipPopup, + VipButton)
## The VIP packs: a tab per pack (Gold / Platinum / Diamond), the VIP spine icon + name, the payment bonus, the
## benefits (VipBenefitIcon, tap = VipBenefitInfo tip), the instant + daily gifts for the selected gift type
## (prev / next = VIP_SELECT_GIFT_TYPE), the total, the coupons (sale off / bonus, expiry, hint), the time left or
## the pack's days. VipManager.showPopup(type) opens it; activeTab(type).
## The pay buttons (VipNodePay at _nodePayPos: a VipButtonPay per VIP shop channel, coupon sale off / bonus); the
## shown channel's pack (_pack, from _syncNodePay and OfferNodePay.EVENT_UPDATE_PACK) gives the coupon bonus state and
## the event tokens of the payment (setBonusTokens: Event15Utils.getListTokenEvent(price, channel) in
## _layoutItemFromShop, x the channel's token rate except gold / gems / membership / the gift bundles; a tap on a token
## shows its ItemHint, a gift bundle its breakdown).
class_name VipPopup
extends PopupBehavior

const RICH_VIP_INFO := "<color = #00D97B>%s </color>"
const RICH_VIP_EXPIRE := "<color = #00D97B>%s </color><color = #FFFFFF>%s </color>"
const SPINE_FX := "texture/spine/vip/vip_base.atlas"
const SPINE_ICON := "texture/spine/vip/vip_anim.atlas"

var _trackingFromFlow = null
var _btns: Array = []  # VipButton
var _benefitIcons: Array = []
var _idleTime := 0.0
var _currentType := VipConstants.TYPE_NONE
var _pack = null  # VipData.Info, then the shown channel's PaymentPackageInfo
var _nodePay: VipNodePay = null
var _tokens: Array = []  # ItemCell
var _vipInfo: VipData.Info = null
var _couponGold: ItemVipCoupon.Coupon = null
var _couponType := -1
var _bonusPercent := 0.0
var _benefitTypeShow := VipConstants.BENEFIT_NONE
var _endTime := 0.0
var _vipCouponExpireTime := 0.0
var _isIdle := true
var _totalAmount := 0.0
var _tip: VipBenefitInfo = null
var _hint: ItemHint = null
var _tipSelectGift: GuiCallOut = null
var _imgFx: EventSpine = null
var _imgIconVip: EventSpine = null
var _txtInformation: CustomRichText = null
var _txtDailyReward = null
var _dailyGifts: VipSelectGiftType = null
var _instantGifts: VipSelectGiftType = null
var _totalTween: Tween = null


static func create() -> VipPopup:
	return VipPopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.VipPopup)
	_initPopup(180)
	_initComponents()
	_initStates()
	_initEvents()
	_initDailyGifts()
	_initInstantGifts()
	_initNodePay()
	_localize()


func _localize() -> void:
	_label("_txtNote1").text = Localization.text("txt_vip_note_1")
	_label("_txtValue").text = Localization.text("txt_sum_value")
	_label("_txtInstantGifts").text = Localization.text("TXT_GET_NOW")
	_label("_txtTotalReward").text = Localization.text("txt_total_gifts")


func _label(n: String) -> Label:
	return ui(n) as Label


func _ctl(n: String) -> Control:
	return ui(n) as Control


func _initComponents() -> void:
	# tip / hint above the popup
	_tip = VipBenefitInfo.create()
	_tip.visible = false
	_ctl("_imgPopup").add_child(_tip)
	_hint = ItemHint.create()
	_hint.visible = false
	_ctl("_imgPopup").add_child(_hint)
	_initSpine()
	_initTxtInformation()
	_initSelectGiftTip()


func _initSpine() -> void:
	var base := _ctl("_imgBaseVip")
	var fx := SpineUtils.resolveAtlas(SPINE_FX)
	if fx != "":
		_imgFx = EventSpine.create(fx, "idle", true)
		_imgFx.position = Vector2(140, base.size.y - 80)
		base.add_child(_imgFx)
	var icon := SpineUtils.resolveAtlas(SPINE_ICON)
	if icon != "":
		_imgIconVip = EventSpine.create(icon, "idle", true)
		_imgIconVip.position = Vector2(140, base.size.y - 200)
		base.add_child(_imgIconVip)
	base.move_child(ui("_txtVip"), -1)


func _initTxtInformation() -> void:
	_txtInformation = CustomRichText.create("", Vector2(600, 50), Utility.getDefaultFont(), 24)
	# _txtNote2Pos is anchored (no layout yet): its point from the anchors / offsets
	var pos := _ctl("_txtNote2Pos")
	var ps := _ctl("_imgPopup").size
	var p := Vector2(pos.anchor_left * ps.x + pos.offset_left, pos.anchor_top * ps.y + pos.offset_top)
	_txtInformation.position = p - _txtInformation.size * 0.5
	_ctl("_imgPopup").add_child(_txtInformation)


func _initSelectGiftTip() -> void:
	var btnNext := _ctl("_btnNext")
	_tipSelectGift = GuiCallOut.create(Localization.text("txt_e04_choose_gift_paris"), GuiCallOut.TYPE_TOP_RIGHT)
	_tipSelectGift.setFontSize(20)
	_tipSelectGift.visible = false
	btnNext.get_parent().add_child(_tipSelectGift)
	_tipSelectGift.setPos(btnNext.position + btnNext.size * 0.5 + Vector2(-5, 0))
	_isIdle = true
	get_tree_timer(1.0, func():
		if _isIdle and is_instance_valid(_tipSelectGift):
			_tipSelectGift.show_callout(3.5))


## a timer once the popup is in the tree
func get_tree_timer(sec: float, cb: Callable) -> void:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = sec
	t.autostart = true
	t.timeout.connect(func():
		cb.call()
		t.queue_free())
	add_child(t)


func _initEvents() -> void:
	var popup := _ctl("_imgPopup")
	popup.mouse_filter = Control.MOUSE_FILTER_STOP
	popup.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			hideTip()
			hideHint())
	for n in ["_imgVipCoupon", "_imgVipCouponBonus"]:
		var c := _ctl(n)
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		c.gui_input.connect(_onCouponTouched.bind(c))
	for pair in [["_btnNext", _onBtnNextClicked], ["_btnPrev", _onBtnPrevClicked]]:
		var b := _ctl(pair[0])
		if b is BaseButton:
			(b as BaseButton).pressed.connect(pair[1])
		else:
			GameUtils.initPressableWidget(b, pair[1])


func _initDailyGifts() -> void:
	_dailyGifts = VipSelectGiftType.create()
	_dailyGifts.setElement(_ctl("_panelDailyGifts"), _ctl("_nodeDailyGifts"), null, null, null, null)
	_dailyGifts.setNColGiftItem(2)
	_dailyGifts.ignoreCallbackSwitchGift()
	var lbl = ui("_txtDailyReward")
	_txtDailyReward = CustomRichText.createFromText(lbl) if lbl is Label else lbl


func _initInstantGifts() -> void:
	_instantGifts = VipSelectGiftType.create()
	_instantGifts.setElement(_ctl("_panelInstantGifts"), _ctl("_nodeInstantGifts"), null, null, null, null)
	_instantGifts.ignoreCallbackSwitchGift()


func _initNodePay() -> void:
	_nodePay = VipNodePay.create()
	var popup := _ctl("_imgPopup")
	popup.add_child(_nodePay)
	# _nodePayPos is anchored (no layout yet): its point from the anchors / offsets
	var pos := _ctl("_nodePayPos")
	var ps := popup.size
	_nodePay.position = Vector2(pos.anchor_left * ps.x + pos.offset_left, pos.anchor_top * ps.y + pos.offset_top)
	_nodePay.scale = Vector2(0.9, 0.9)
	# the tip / hint over everything (JS: children of the popup itself)
	popup.move_child(_tip, -1)
	popup.move_child(_hint, -1)


func _initStates() -> void:
	for n in ["_imgBonus", "_imgBaseVip"]:
		_ctl(n).mouse_filter = Control.MOUSE_FILTER_STOP
	ui("_imgHightLightInstantGifts").get_parent().move_child(ui("_imgHightLightInstantGifts"), 0)
	_mirrorFlippedX(_ctl("_imgNext"))
	# the arrows wiggle
	for pair in [["_imgPrev", -1.0], ["_imgNext", 1.0]]:
		var img := _ctl(pair[0])
		var d: float = pair[1]
		# offsets, not position: the layout is not in the tree yet (parent size 0), position.x would pin _imgPrev
		# (anchored right) to the button's left edge
		var l0 := img.offset_left
		var r0 := img.offset_right
		var t := img.create_tween().set_loops()
		var shift := func(v: float) -> void:
			img.offset_left = l0 + v
			img.offset_right = r0 + v
		var from := 0.0
		for dx in [10.0, 5.0, 10.0, 0.0]:
			t.tween_method(shift, from, d * dx, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			from = d * dx
		t.tween_interval(1.0)


## a FlipX ImageView: Cocos html5 ccui.Widget.setFlippedX is a negative scale X, so the rect mirrors around the anchor
## point. The layout keeps the unflipped rect + flip_h: _imgNext (anchor (1, 0.5) at the left edge of _btnNext) sat
## left of the button, over the daily gift grid, instead of on the button's left 40 px
static func _mirrorFlippedX(img: Control) -> void:
	if img == null or not (img is TextureRect and (img as TextureRect).flip_h) or img.anchor_left != img.anchor_right:
		return
	var px := img.offset_left + img.pivot_offset.x  # the anchor point (offsets from the anchor)
	var l := img.offset_left
	var r := img.offset_right
	img.offset_left = 2 * px - r
	img.offset_right = 2 * px - l
	img.pivot_offset.x = (r - l) - img.pivot_offset.x


func _ready() -> void:
	super()
	EventBus.addListenerToNode(self, OfferNodePay.EVENT_UPDATE_PACK, onUpdateVipChannel)
	_syncData()
	VipManager.getInstance().setPopup(self)
	VipManager.getInstance().markFirstJoin()


func _exit_tree() -> void:
	if VipManager.getInstance().getPopup() == self:
		VipManager.getInstance().setPopup(null)


func _process(dt: float) -> void:
	# updateIdle: the benefits bounce every 7.5 s
	_idleTime += dt
	if _idleTime >= 7.5:
		_idleTime = 0
		playEffectIdle()
	if _endTime > 0:
		var remain := _endTime - Time.get_unix_time_from_system()
		if remain > 0:
			if remain <= 86400:
				_setTextTime(remain)
		else:
			_endTime = 0
			VipNetworkHandler.getInstance().sendVipInfoRequest()
			hide_popup()
	if _vipCouponExpireTime > 0:
		updateVipCouponRemainTime()


func _syncData() -> void:
	var data := VipData.getInstance()
	var pack := data.getPackShowFeature() if _currentType == VipConstants.TYPE_NONE else data.getPack(_currentType)
	if pack == null:
		return
	_syncBtnVip(data)
	_syncCoupon()
	_syncUIFromData(pack, pack.getType())


func _syncCoupon() -> void:
	var im := ItemsManager.getInstance()
	var couponId := ItemConstants.ITEM_ID.VIP_COUPON
	var bonusId := ItemConstants.ITEM_ID.VIP_COUPON_BONUS
	var nearest: float
	if _couponGold and _couponGold.getMinExpiredSec() > 0:
		nearest = _couponGold.getMinExpiredSec()
		couponId = ItemConstants.ITEM_ID.VIP_COUPON_GOLD
		bonusId = ItemConstants.ITEM_ID.VIP_COUPON_BONUS_GOLD
	else:
		nearest = ItemVipCoupon.getInstance().getNearestExpireCoupon(VipConstants.TYPE_NONE)
	var c1 = im.getItemConfig(couponId)
	var c2 = im.getItemConfig(bonusId)
	if c1:
		Utility.reloadImageTexture(_ctl("_imgVipCoupon"), c1.getIcon())
	if c2:
		Utility.reloadImageTexture(_ctl("_imgVipCouponBonus"), c2.getIcon())
	var remain := nearest - TimeUtil.now()
	var txt := _label("_txtVipCouponRemainTime")
	if remain > 0:
		txt.visible = true
		if remain > 86400:
			txt.text = TimeUtil.formatCountdownTime(remain)
		else:
			_vipCouponExpireTime = nearest
	else:
		_vipCouponExpireTime = 0
		setUsingCouponState(false)
		txt.text = Localization.text("not_yet_available")
		txt.visible = false


func updateVipCouponRemainTime() -> void:
	var remain := _vipCouponExpireTime - TimeUtil.now()
	if remain > 0:
		_label("_txtVipCouponRemainTime").text = TimeUtil.formatCountdownTime(remain)
	else:
		_vipCouponExpireTime = 0
		_syncCoupon()


func _syncBtnVip(data: VipData) -> void:
	var tab := _ctl("_imgBtnTab")
	for b in _btns:
		if is_instance_valid(b):
			b.queue_free()
	_btns = []
	var active := _currentType if _currentType != VipConstants.TYPE_NONE else data.getPackShowFeature().getType()
	for pack in data.getPacks():
		var btn := VipButton.new()
		var t: int = pack.getType()
		btn.setType(t)
		btn.setString(VipUtils.getVipName(t))
		btn.setOnBtnClickedCallback(_onBtnVipClicked.bind(t))
		btn.setBtnActive(t == active)
		_btns.append(btn)
		tab.add_child(btn)
	var n := _btns.size()
	var dx := VipButton.SIZE.x + 5
	for i in n:
		_btns[i].position = Vector2(tab.size.x * 0.5 + (i - (n - 1) * 0.5) * dx, tab.size.y * (1 - 0.52))


func _syncBenefits(pack: VipData.Info, type: int) -> void:
	if pack == null:
		return
	var layout := _ctl("_layoutBenefits")
	for i in _benefitIcons:
		if is_instance_valid(i):
			i.queue_free()
	_benefitIcons = []
	var benefits := pack.getBenefits()
	var maxLayout := 6
	var s := float(maxLayout) / (benefits.size() - 1) if benefits.size() - 1 > maxLayout else 1.0
	var ignore := [VipConstants.BENEFIT_DAILY_BONUS, VipConstants.BENEFIT_VIP_ROOM, VipConstants.BENEFIT_VIP_ROOM_ROYAL]
	for b in benefits:
		if b.getType() in ignore:
			continue
		var icon := VipBenefitIcon.create()
		icon.scale = Vector2.ONE * s
		icon.setInfo(b, type)
		_benefitIcons.append(icon)
		layout.add_child(icon)
	var dy := (30 + VipBenefitIcon.SIZE.y) * s
	PersonalRecordUtils.layoutGrid(_benefitIcons, Vector2(layout.size.x * 0.6, layout.size.y * 0.5), 0, dy, 1)
	for i in _benefitIcons.size():
		_benefitIcons[i].show_(i * 0.07)


func _syncIcon(type: int) -> void:
	var txt := _label("_txtVip")
	# Cocos Text (auto size): the box fits the text around its anchor point (0.5372 of the width)
	var apx: float = txt.get_meta(&"apx") if txt.has_meta(&"apx") else txt.pivot_offset.x / maxf(txt.size.x, 1.0)
	txt.set_meta(&"apx", apx)
	var ax := txt.offset_left + apx * (txt.offset_right - txt.offset_left)
	var ls := Utility._settings(txt)
	ls.font_size = 35
	txt.text = VipUtils.getVipName(type).to_upper()
	var skin := "default"
	match type:
		VipConstants.TYPE_GOLD:
			skin = "gold"
			ls.font_color = Color("#fffa6e")
		VipConstants.TYPE_PLATINUM:
			skin = "platinum"
			ls.font_color = Color("#3cff7c")
		VipConstants.TYPE_DIAMOND:
			skin = "diamond"
			ls.font_color = Color("#77d7ff")
	var w := txt.get_minimum_size().x
	txt.offset_left = ax - apx * w
	txt.offset_right = txt.offset_left + w
	txt.pivot_offset.x = apx * w  # Cocos scales around the anchor point
	txt.scale = Vector2.ONE * (260.0 / w if w > 260 else 1.0)
	if _imgIconVip:
		_imgIconVip.setSkin(skin)
		_imgIconVip.modulate.a = 0
		_imgIconVip.create_tween().tween_property(_imgIconVip, "modulate:a", 1.0, 0.2)
	txt.modulate.a = 0
	txt.create_tween().tween_property(txt, "modulate:a", 1.0, 0.2)


func _syncPriceAndTime(data: VipData.Info) -> void:
	_label("_txtBonus").text = "+%d%%" % data.getBonus()
	_syncTextInfo(data)


## the buttons of this VIP pack; the shown channel's pack -> the tokens, the coupon state
func _syncNodePay(data: VipData.Info) -> void:
	_nodePay.setVipInfo(data)
	var currentPack := _nodePay.getCurrentPack()
	var currentButton = _nodePay.getCurrentButton()
	var price := data.getPrice()
	if currentPack:
		price = currentButton.getOriginalPrice() if currentButton and currentButton.hasSaleOff() else currentPack.getPrice()
		_pack = currentPack  # its channel: the first pay gift + the Event25 milestone tokens from the first sync
	setBonusTokens(price)
	if currentButton:
		var hasSaleOff: bool = currentButton.hasSaleOff()
		var bonusPercent: float = currentButton.getCouponBonusPercentage()
		setUsingCouponState(hasSaleOff or bonusPercent > 0)
		var couponId := ItemConstants.ITEM_ID.VIP_COUPON_GOLD if _currentType == VipConstants.TYPE_GOLD and _couponGold \
			else ItemConstants.ITEM_ID.VIP_COUPON
		var isChannelUseBonus := VipConstants.getCouponBonusChannel().has(_nodePay.getCurrentChannel())
		if isChannelUseBonus and bonusPercent <= 0:
			bonusPercent = ItemVipCoupon.getInstance().getBonusPercent(couponId) * 0.01
		elif not isChannelUseBonus:
			bonusPercent = 0
		var type := ItemVipCoupon.TYPE_BONUS if isChannelUseBonus or bonusPercent > 0 else ItemVipCoupon.TYPE_SALE_OFF
		setCouponType(type, bonusPercent)


func _syncBtnState(pack: VipData.Info) -> void:
	if pack:
		_nodePay.syncBtnState(pack)


func _syncTextInfo(data: VipData.Info) -> void:
	_endTime = 0
	if data.isActive():
		_setEndTime(data.getExpireTime() * 0.001)
	else:
		var days := str(int(data.getTime() / 86400.0))
		_txtInformation.setString(RICH_VIP_INFO % Localization.text("txt_vip_buy").replace("@num@", days))


func _syncSelectGiftTypeNode(pack: VipData.Info) -> void:
	_dailyGifts.setData(pack.getDailyGifts())
	_instantGifts.setData(pack.getInstantGifts())


func _syncGiftPack(pack: VipData.Info) -> void:
	if pack == null:
		return
	var total := pack.getCurrentTotalGifts(_bonusPercent)
	var daily := pack.getCurrentDailyGiftsNumber()
	var strDaily := "<stroke = 1;#2C1E81>+</stroke><stroke = 1;#6f2508><color=#FFE724>{number}</color></stroke>/<stroke = 1;#2C1E81>{dayText}</stroke>"
	if _txtDailyReward and _txtDailyReward.has_method(&"setString"):
		_txtDailyReward.setString(strDaily.replace("{number}", MeowUtils.formatNumber(daily, 5, true))
			.replace("{dayText}", Localization.text("TXT_DAY").to_lower()))
	_totalAmount = total
	var t := _label("_txtTotalRewardAmount")
	Utility._settings(t).font_size = 40
	t.text = MeowUtils.formatNumber(total, 10, true)
	var w := t.get_minimum_size().x
	t.pivot_offset = t.size * 0.5
	t.scale = Vector2.ONE * (157.0 / w if w > 157 else 1.0)
	var img := _ctl("_imgTotalReward")
	Utility.reloadImageTexture(img, VipUtils.getIconByGiftType(VipData.getInstance().getSelectedGiftType()))
	img.pivot_offset = img.size * 0.5
	img.scale = Vector2.ONE
	EventUiUtils.fitMin(img, 70, 70)


## +10 s: the info is asked again once it ran out
func _setEndTime(endTime: float) -> void:
	_endTime = endTime + 10
	_setTextTime(_endTime - Time.get_unix_time_from_system())


func _setTextTime(remain: float) -> void:
	_txtInformation.setString(RICH_VIP_EXPIRE % [Localization.text("txt_effect") + ": ", TimeUtil.formatCountdownTime(remain)])


func _onBtnVipClicked(type: int) -> void:
	_currentType = type
	_idleTime = 0
	var pack := VipData.getInstance().getPack(type)
	for b in _btns:
		b.setBtnActive(b.getType() == type)
	if pack:
		_syncUIFromData(pack, type)
	hideTip()


func _syncUIFromData(pack: VipData.Info, type: int) -> void:
	_pack = pack
	_vipInfo = pack
	# (JS sets _couponGold after _syncNodePay, which then reads the previous tab's: set first here)
	_couponGold = null
	if type == VipConstants.TYPE_GOLD:
		var cg := ItemVipCoupon.getInstance().getCouponById(ItemConstants.ITEM_ID.VIP_COUPON_GOLD)
		if cg and cg.getMinExpiredSec() > 0:
			_couponGold = cg
	_syncIcon(type)
	_syncBenefits(pack, type)
	_syncPriceAndTime(pack)
	_syncNodePay(pack)
	_syncBtnState(pack)
	_syncSelectGiftTypeNode(pack)
	_syncGiftPack(pack)
	_syncCoupon()


## OfferNodePay.EVENT_UPDATE_PACK {pack, hasSaleOff, originalPrice, bonusPercentage}: the shown channel changed
## (port: only the packs of this popup's pay node, not another open offer's)
func onUpdateVipChannel(d) -> void:
	if not (d is Dictionary and d.get("pack") is PaymentPackageInfo):
		return
	var pack: PaymentPackageInfo = d["pack"]
	if _nodePay == null or pack != _nodePay.getCurrentPack():
		return
	var hasSaleOff: bool = d.get("hasSaleOff", false) == true
	var bonusPercentage: float = float(d["bonusPercentage"]) if d.get("bonusPercentage") != null else 0.0
	var originalPrice: float = float(d["originalPrice"]) if d.get("originalPrice") != null else 0.0
	_pack = pack
	setBonusTokens(originalPrice if hasSaleOff else pack.getPrice())
	setUsingCouponState(hasSaleOff or bonusPercentage > 0)
	var couponId := ItemConstants.ITEM_ID.VIP_COUPON
	if _couponGold and _couponGold.getMinExpiredSec() > 0:
		couponId = ItemConstants.ITEM_ID.VIP_COUPON_GOLD
	var isChannelUseBonus := VipConstants.getCouponBonusChannel().has(_nodePay.getCurrentChannel())
	if isChannelUseBonus and bonusPercentage <= 0:
		bonusPercentage = ItemVipCoupon.getInstance().getBonusPercent(couponId) * 0.01
	elif not isChannelUseBonus:
		bonusPercentage = 0
	setCouponType(ItemVipCoupon.TYPE_BONUS if bonusPercentage > 0 else ItemVipCoupon.TYPE_SALE_OFF, bonusPercentage)


## the event tokens a payment of `price` on the shown channel gives
func setBonusTokens(price: float) -> void:
	for t in _tokens:
		if is_instance_valid(t):
			t.queue_free()
	_tokens = []
	var channel: int = _pack.channel if _pack is PaymentPackageInfo else 0
	var rate := ShopModuleData.getInstance().getTokenRate(channel) if _pack is PaymentPackageInfo else 1.0
	var tokens := Event15Utils.getListTokenEvent(price, channel)
	var M := Event15Utils.GIFT_BUNDLE_MARKER_ID
	var ignoreNerfToken := [ItemConstants.ITEM_ID.GOLD, ItemConstants.ITEM_ID.GEM, ItemConstants.ITEM_ID.MEMBER_SHIP_TOKEN, -1,
		M.OFFER_1ST, M.EVENT25_MILESTONE]
	var layout := _ctl("_layoutItemFromShop")
	if tokens.is_empty():
		layout.visible = false
		return
	layout.visible = true  # (JS never shows it again once a tab without tokens hid it)
	for token in tokens:
		var id := int(token["id"])
		var item := ItemCell.create()
		item.scale = Vector2(0.8, 0.8)
		var amount: float = token["amount"] if ignoreNerfToken.has(id) else floorf(token["amount"] * rate)
		# the setIcon scale is the INNER one of _imgItem, times the cell's 0.8: a real item is 1 inside, a bundle too
		var iconScale := Event15Utils.GIFT_BUNDLE_ICON_INNER_SCALE if Event15Utils.isGiftBundleMarker(id) else 0.6
		if token.has("icon"):
			item.setIcon(token["icon"], iconScale, int(token.get("extraId", id)))
		else:
			item.setID(id)
		Event15Utils.attachBundleOverlayIcon(item, token)
		item.setAmount(floorf(amount))
		item.setAlignVerticalCenter()
		# Cocos _txtAmount.y += 12: the amount is kept centred on a point (Utility.setCenter, re-applied on every
		# resize), so move that point; a plain position change was undone at once (the amounts sat at the bar's bottom)
		var txt := item.getTxtAmount()
		if txt.has_meta(&"_center"):
			txt.set_meta(&"_center", (txt.get_meta(&"_center") as Vector2) - Vector2(0, 12))
			Utility._recenter(txt)
		else:
			txt.position.y -= 12
		_tokens.append(item)
		layout.add_child(item)
		item.setItemTouchCallback(true, _onTokenTouched)
	var dx := minf(layout.size.x / tokens.size(), 70)
	EventUiUtils.layoutHorizontal(_tokens, Vector2(layout.size.x * 0.5, layout.size.y * 0.65), dx)


## a tap on a token: its hint 30 above the image's anchor (bottom centre); a gift bundle shows its breakdown
func _onTokenTouched(sender: Control, _type: int) -> void:
	var itemId := int(sender.get_meta(&"itemID", 0))
	var g := sender.get_global_transform() * Vector2(sender.size.x * 0.5, sender.size.y)
	var local := (_hint.get_parent() as Control).get_global_transform().affine_inverse() * g
	showHint(itemId, 5, local - Vector2(0, 30))


func getTokens() -> Array:
	return _tokens


func getNodePay() -> VipNodePay:
	return _nodePay


## the gold shop pack of the shown channel at its price (PaymentPackageInfo) or null
func getVipPack() -> PaymentPackageInfo:
	if not (_pack is PaymentPackageInfo):
		return null
	var packGold: PaymentPackageInfo = null
	var shopDataGold := ShopModule.getInstance().shopDataGold
	if shopDataGold:
		var channelGold := shopDataGold.getChannelInfo(_pack.channel)
		if channelGold:
			packGold = channelGold.getPackWithPrice(_pack.price)
	if packGold:
		packGold.shopType = ShopConstant.SHOP_TYPE.SHOP_GOLD
	return packGold


func _onCouponTouched(e: InputEvent, sender: Control) -> void:
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed):
		return
	var isSaleOff := sender == ui("_imgVipCoupon")
	var itemId: int
	if _couponGold and _couponGold.getMinExpiredSec() > 0:
		itemId = ItemConstants.ITEM_ID.VIP_COUPON_GOLD if isSaleOff else ItemConstants.ITEM_ID.VIP_COUPON_BONUS_GOLD
	else:
		itemId = ItemConstants.ITEM_ID.VIP_COUPON if isSaleOff else ItemConstants.ITEM_ID.VIP_COUPON_BONUS
	var c := _ctl("_imgVipCoupon")
	showHint(itemId, 3, c.position + c.size * 0.5 + Vector2(40, -45))


static func _giftTypes() -> Array:
	return [VipConstants.GIFT_GOLD, VipConstants.GIFT_DIAMOND, VipConstants.GIFT_ITEM]


func _stepGiftType(d: int) -> void:
	hideTipSelectGift()
	var types := _giftTypes()
	var index := types.find(VipData.getInstance().getSelectedGiftType())
	if index < 0:
		return
	index = wrapi(index + d, 0, types.size())
	VipData.getInstance().setSelectedGiftType(types[index])
	VipNetworkHandler.getInstance().sendVipSelectGiftTypeRequest(types[index])
	if d < 0:
		_dailyGifts._onBtnPrevClicked()
		_instantGifts._onBtnPrevClicked()
	else:
		_dailyGifts._onBtnNextClicked()
		_instantGifts._onBtnNextClicked()
	_updateGift()


func _onBtnPrevClicked() -> void:
	_stepGiftType(-1)


func _onBtnNextClicked() -> void:
	_stepGiftType(1)


func _updateGift() -> void:
	var types := _giftTypes()
	var index := types.find(VipData.getInstance().getSelectedGiftType())
	if index < 0:
		return
	var prevType: int = types[wrapi(index - 1, 0, types.size())]
	var nextType: int = types[wrapi(index + 1, 0, types.size())]
	for pair in [["_imgGiftPrev", prevType], ["_imgGiftNext", nextType]]:
		var img := _ctl(pair[0])
		Utility.reloadImageTexture(img, VipUtils.getIconByGiftType(pair[1]))
		img.pivot_offset = img.size * 0.5
		img.scale = Vector2.ONE
		EventUiUtils.fitMin(img, 35, 35)
	var data := VipData.getInstance()
	_syncGiftPack(data.getPackShowFeature() if _currentType == VipConstants.TYPE_NONE else data.getPack(_currentType))


## the tip under a benefit (globalPos: canvas position); the same benefit again hides it
func showTip(vipType: int, benefitType: int, autoHideTime: float, globalPos: Vector2) -> void:
	if _tip == null:
		return
	if _benefitTypeShow == benefitType:
		hideTip()
		return
	_benefitTypeShow = benefitType
	_tip.position = (_tip.get_parent() as Control).get_global_transform().affine_inverse() * globalPos
	_tip.show_(vipType, benefitType, autoHideTime)


func hideTip() -> void:
	if _tip:
		_tip.hide_()
		_benefitTypeShow = VipConstants.BENEFIT_NONE


func playEffectIdle() -> void:
	for i in _benefitIcons.size():
		if is_instance_valid(_benefitIcons[i]):
			_benefitIcons[i].idle(i * 0.1)


func activeTab(type: int) -> void:
	if type == VipConstants.TYPE_NONE:
		return
	_onBtnVipClicked(type)


func hide_popup() -> void:
	super()
	hideTip()
	hideHint()
	hideTipSelectGift()


func setTrackingFromFlow(fromFlow) -> void:
	_trackingFromFlow = fromFlow if fromFlow is String and fromFlow != "" else null


func getTrackingFromFlow():
	return _trackingFromFlow


func hideTipSelectGift() -> void:
	if _tipSelectGift and is_instance_valid(_tipSelectGift):
		if _tipSelectGift.visible:
			_tipSelectGift.hide_callout()
		_isIdle = false


## the coupon: sale off or bonus (the instant gifts +N %, the total in green)
func setCouponType(type: int, bonusPercent: float = 0) -> void:
	var couponId := ItemConstants.ITEM_ID.VIP_COUPON_GOLD if _currentType == VipConstants.TYPE_GOLD and _couponGold \
		else ItemConstants.ITEM_ID.VIP_COUPON
	var hasCoupon := ItemVipCoupon.getInstance().hasCoupon(couponId)
	_couponType = type
	var pct := VipUtils._num(bonusPercent * 100) + "%"
	_label("_txtVipCouponBonus").text = pct
	ui("_imgVipCouponBonus").visible = bonusPercent > 0
	ui("_txtInstantGiftsBonus").visible = bonusPercent > 0
	ui("_imgHightLightInstantGifts").visible = bonusPercent > 0
	if hasCoupon:
		_bonusPercent = bonusPercent
		_instantGifts.setBonusPercent(bonusPercent)
		_label("_txtInstantGiftsBonus").text = "+" + pct
	else:
		ui("_txtInstantGiftsBonus").visible = false
		ui("_imgHightLightInstantGifts").visible = false
	var oldAmount := _totalAmount
	_syncGiftPack(_vipInfo)
	playEffectUpdateBonus(oldAmount, _totalAmount)
	var ls := Utility._settings(_label("_txtTotalRewardAmount"))
	if bonusPercent > 0 and hasCoupon:
		ls.font_color = Color("#75FF8C")
		ls.outline_color = Color("#004F06")
	else:
		ls.font_color = Color.WHITE
		ls.outline_color = Color("#6F2508")


## the total counts up then pulses
func playEffectUpdateBonus(oldAmount: float, newAmount: float) -> void:
	var t := _label("_txtTotalRewardAmount")
	if _totalTween:
		_totalTween.kill()
	t.scale = Vector2.ONE
	if newAmount - oldAmount <= 0:
		return
	_totalTween = t.create_tween()
	_totalTween.tween_method(func(v: float): t.text = MeowUtils.formatNumber(floor(v), 10, true), oldAmount, newAmount, 0.3)
	_totalTween.tween_property(t, "scale", Vector2.ONE * 1.4, 0.4)
	_totalTween.tween_interval(0.5)
	_totalTween.tween_property(t, "scale", Vector2.ONE, 0.4)


func setUsingCouponState(hasSaleOff: bool) -> void:
	ui("_imgVipCouponCheck").visible = hasSaleOff
	ui("_imgVipCouponShadow").visible = not hasSaleOff
	ui("_imgVipCoupon").visible = ItemVipCoupon.getInstance().isAvailable()


func showHint(itemID: int, autoHideTime: float, pos: Vector2) -> void:
	if _hint == null:
		return
	if _hint.visible and _hint.has_method(&"getCurrentItemID") and _hint.getCurrentItemID() == itemID:
		hideHint()
		return
	_hint.position = pos
	_hint.show_hint(itemID, autoHideTime)


func hideHint() -> void:
	if _hint and _hint.visible:
		_hint.hide_hint()


func getBenefitIcons() -> Array:
	return _benefitIcons


func getButtons() -> Array:
	return _btns


## VipButton: a pack tab (on / off frames, the pack name without "VIP"); origin = its centre
class VipButton extends Control:
	const SIZE := Vector2(155, 70)
	var _btn: TextureButton
	var _txt: Label
	var _type := VipConstants.TYPE_NONE
	var _callback := Callable()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_btn = TextureButton.new()
		_btn.texture_normal = ResMgr.getTexture("vip_btn_off.png")
		_btn.texture_pressed = ResMgr.getTexture("vip_btn_off.png")
		_btn.texture_disabled = ResMgr.getTexture("vip_btn_on.png")
		var s: Vector2 = _btn.texture_normal.get_size() if _btn.texture_normal else SIZE
		_btn.size = s
		_btn.position = -s * 0.5
		_btn.pivot_offset = s * 0.5
		_btn.pressed.connect(func(): if _callback.is_valid(): _callback.call())
		add_child(_btn)
		_txt = Utility.createText("", 30)
		var ls := Utility._settings(_txt)
		ls.font_color = Color("#6f0c65")
		ls.outline_color = Color("#c4198a")
		ls.outline_size = 2
		_btn.add_child(_txt)

	func setType(t: int) -> void: _type = t
	func getType() -> int: return _type
	func setOnBtnClickedCallback(cb: Callable) -> void: _callback = cb

	func setString(text: String) -> void:
		_txt.text = text.replace("VIP ", "").replace(" VIP", "").replace("VIP", "")
		_txt.size = _txt.get_minimum_size()
		var w := _txt.size.x
		var maxW := _btn.size.x * 0.95
		_txt.pivot_offset = _txt.size * 0.5
		_txt.scale = Vector2.ONE * (maxW / w if w > maxW else 1.0)
		_txt.position = Vector2(_btn.size.x * 0.5, _btn.size.y * 0.45) - _txt.size * 0.5

	func setBtnActive(active: bool) -> void:
		_btn.disabled = active
		Utility._settings(_txt).font_color = Color.WHITE if active else Color("#6f0c65")
