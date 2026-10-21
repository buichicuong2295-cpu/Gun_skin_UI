## OfferManager — src/offer/OfferManager.js: shows an offer's popup (one per offer, by its theme), makes its icon,
## keeps the shown popup. The JS asks the shop info first (ShopModule.cmdSendShopInfo) — the popup opens at once here.
## TODO(GĐ3): offer coupons (OfferCouponData, badges, trail), payment tracking (LogUtils), the shop info first.
class_name OfferManager
extends RefCounted

const POPUP_OFFER := "POPUP_OFFER"  # CONSTANTS.NODE_NAME.POPUP_OFFER + id

static var _inst: OfferManager = null

var _popup: Node = null


static func getInstance() -> OfferManager:
	if _inst == null:
		_inst = OfferManager.new()
	return _inst


func clearOnLogin() -> void:
	_popup = null


func setPopup(popup: Node) -> void:
	_popup = popup


func getPopup() -> Node:
	return _popup if is_instance_valid(_popup) else null


func showFirstOfferByType(type: int = OfferConstant.TYPE.MAIN_MENU) -> bool:
	var offer := OfferData.getInstance().getFirstOfferByType(type)
	if offer:
		showOffer(offer.getID())
		return true
	return false


## showOffer(id, parent, closeCallback, isAuto): the offer's popup on `parent` (the running popup parent by default),
## once; closeCallback runs when it closes (or at once when nothing opens)
func showOffer(id: int, parent: Node = null, closeCallback: Callable = Callable(), isAuto: bool = true) -> Node:
	var complete := func():
		if closeCallback.is_valid():
			closeCallback.call()
	if parent == null or not is_instance_valid(parent):
		parent = PopupManager.getParentForPopup()
	if parent == null or id < 0:
		complete.call()
		return null
	var nodeName := POPUP_OFFER + str(id)
	if parent.get_node_or_null(nodeName):
		complete.call()
		return null
	var offer := OfferData.getInstance().getOffer(id)
	if offer == null:
		complete.call()
		return null
	var layer := OfferLayer.create(offer.getTheme())
	if layer == null:
		complete.call()
		return null
	layer.name = nodeName
	layer.setIsAuto(isAuto)
	parent.add_child(layer)
	layer.setData(offer)  # in the tree: the anchored layout has its real rects
	layer.setCloseCallback(complete)
	layer.setHideCallback(complete)
	layer.show_popup()
	return layer


## buyOffer: without the offer, the gold shop (not ported)
func buyOffer(id: int) -> void:
	if OfferData.getInstance().getOffer(id) == null:
		PopupManager.showPopupUnavailable()  # ShopModule.openShop(SHOP_GOLD)


## createIcon(id): the offer's icon (its icon theme), null when gone / over
func createIcon(id: int) -> OfferIcon:
	var offer := OfferData.getInstance().getOffer(id)
	if offer == null or offer.isExpired():
		return null
	var icon := OfferIcon.create(offer.getIconTheme())
	icon.setID(id)
	icon.setEXP(offer.getEXP())
	icon.setInfo(offer)
	return icon


## the icons of the offers of these types still running (one per group, like the room column), scaled
func createIcons(types: Array, onePerGroup: bool = false, iconScale: float = 1.0, layerParent: Node = null) -> Array:
	var icons := []
	var groups := []
	for offer: Offer in OfferData.getInstance().getOffersByTypes(types):
		if offer.isExpired():
			continue
		if onePerGroup:
			if groups.has(offer.getGroup()):
				continue
			groups.append(offer.getGroup())
		var icon := createIcon(offer.getID())
		if icon:
			icon.setBaseScale(iconScale)
			icon.setOfferLayerParent(layerParent)
			icons.append(icon)
	return icons
