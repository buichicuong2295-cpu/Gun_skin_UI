## VipNodePay — ported from src/game/vip/view/VipNodePay.js (VipNodePay extends OfferNodePay, layout
## Res.offer_node_pay): the pay buttons of the VIP popup. One VipButtonPay per VIP shop channel that has a pack for
## the VIP price (the cheapest such pack). The VIP shop = ShopModule.shopVip, filled by the SHOP_INFO answer
## VipManager.showPopup asks before opening (JS: ShopModuleData.getInstance() right after that answer); its packs carry
## shopType SHOP_VIP, which PaymentQuickPayAPI.onPay sends (a gold shop pack was paid as a plain gold top-up); with a VIP coupon (sale off, the gold coupon on the gold tab) a channel
## outside the coupon bonus channels shows the cheaper pack of the discounted price (setSaleOff), else the coupon
## bonus state. Re-syncing keeps the shown channel. A switch dispatches OfferNodePay.EVENT_UPDATE_PACK
## {pack, hasSaleOff, originalPrice, bonusPercentage} (VipPopup.onUpdateVipChannel).
class_name VipNodePay
extends OfferNodePay

var _vipInfo: VipData.Info = null


static func create(shopType: int = ShopConstant.SHOP_TYPE.SHOP_VIP) -> VipNodePay:
	var n := VipNodePay.new()
	n.name = "_nodePay"
	n.syncAllChild(Res.offer_node_pay)
	n.size = Vector2.ZERO
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	LayoutUtils.freezeAnchors(n._rootNode)
	n._bindNodePay()
	n._layout.mouse_filter = Control.MOUSE_FILTER_IGNORE  # setTouchEnabled(false)
	n._shopType = shopType
	n._shopModuleData = ShopModule.getInstance().getCacheShopData(shopType)
	n._updateBtnState()
	return n


func _getButtonWidth() -> float: return VipButtonPay.WIDTH


func setVipInfo(vipInfo: VipData.Info) -> void:
	_vipInfo = vipInfo
	setPrice(vipInfo.getPrice())


func syncBtnState(pack: VipData.Info) -> void:
	for btn in _btns:
		if is_instance_valid(btn):
			btn.setTextInfo(pack.isActive(), pack.getTime())


## the coupon of this VIP type: the gold coupon on the gold tab while it runs, else the common one
func _getCouponId() -> int:
	if _vipInfo and _vipInfo.getType() == VipConstants.TYPE_GOLD:
		var coupon := ItemVipCoupon.getInstance().getCouponById(ItemConstants.ITEM_ID.VIP_COUPON_GOLD)
		if coupon and coupon.getMinExpiredSec() > 0:
			return ItemConstants.ITEM_ID.VIP_COUPON_GOLD
	return ItemConstants.ITEM_ID.VIP_COUPON


func _syncData() -> void:
	if _vipInfo == null:
		_clearBtns()
		_doLayout(0)
		return
	var couponId := _getCouponId()
	var vc := ItemVipCoupon.getInstance()
	var hasCoupon := vc.hasCoupon(couponId) and vc.isAvailable()
	var discountValue := vc.getSaleOffPercent(couponId)
	var discountPrice := _price * (1 - discountValue * 0.01) if hasCoupon else _price
	var currentPack := getCurrentPack()
	var currentChannel := currentPack.getChannel() if currentPack else 0
	_clearBtns()
	var channels: Array = _shopModuleData.getChannelsHasPrice(_price) if _shopModuleData else []
	if _channel > 0:
		channels = channels.filter(func(c): return c and c.channel == _channel)
	if not _ignoreChannels.is_empty():
		channels = channels.filter(func(c): return c and not _ignoreChannels.has(c.channel))
	if currentChannel and not channels.any(func(c): return c and c.getChannel() == currentChannel):
		currentChannel = 0
	ShopModuleData.getInstance().sortChannels(channels)
	var index := 0
	var bonusChannel := VipConstants.getCouponBonusChannel()
	for c: PaymentChannelInfo in channels:
		var packInfo := c.getMinPackForPrice(_price) if c else null
		var packDiscountInfo := c.getMinPackForPrice(discountPrice) if c and not bonusChannel.has(c.getChannel()) else null
		if packInfo:
			_addVipBtn(packInfo, packDiscountInfo, index, couponId)
			index += 1
	_doLayout(currentChannel)


## VipNodePay._addBtn(packData, packDiscountData, index)
func _addVipBtn(packData: PaymentPackageInfo, packDiscountData: PaymentPackageInfo, index: int, couponId: int) -> void:
	var btn := VipButtonPay.create()
	btn.setVipType(_vipInfo.getType())
	btn.setIndex(index)
	btn.setTextInfo(_vipInfo.isActive(), _vipInfo.getTime())
	if packDiscountData and packDiscountData.getPrice() < packData.getPrice():
		btn.setData(packDiscountData)
		btn.setSaleOff(packData.getPrice())
	else:
		btn.setData(packData)
		if ItemVipCoupon.getInstance().hasCoupon(couponId):
			btn.setCouponBonusState()
	_btns.append(btn)
	_node.add_child(btn)


func _onSwitchButton() -> void:
	var button = getCurrentButton()
	if button:
		EventBus.dispatchCustomEvent(EVENT_UPDATE_PACK, {"pack": button.getPackData(),
			"hasSaleOff": button.hasSaleOff(), "originalPrice": button.getOriginalPrice(),
			"bonusPercentage": button.getCouponBonusPercentage()})


func getButtons() -> Array:
	return _btns
