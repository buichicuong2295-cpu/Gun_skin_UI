## PaymentQuickPayAPI — ported from src/game/shop/logic/PaymentQuickPayAPI.js (VN market)
## Pay one pack on its channel from anywhere (shop packs, offers, events): ATM / VISA / VietQR / mobile money open
## the pay page, ZaloPay asks the ZaloPay link, Zing card asks the card, SMS asks the carrier. Other channels open
## the shop on that channel.
## TODO(GĐ4): Google / Apple IAP (native) and the other markets' channels.
class_name PaymentQuickPayAPI
extends RefCounted

const CHANNEL := ShopConstant.CHANNEL


## onPay(parent, pack, channel, shopTypeOverride)
static func onPay(parent: Node, packData: PaymentPackageInfo, channel: int = -1, shopTypeOverride: int = 0) -> void:
	if packData == null:
		return
	var shopType := shopTypeOverride
	if shopType == 0:
		shopType = ShopModuleData.getInstance().getShopType()
		if packData.shopType != 0:
			shopType = packData.shopType
	var price := packData.price
	if channel < 0:
		channel = packData.getChannel()
	ShopModuleData.getInstance().setCurrentPackPrice(price)
	if parent == null:
		parent = PopupManager.getParentForPopup()
	match channel:
		CHANNEL.ATM:
			payATM(parent, packData, shopType)
		CHANNEL.SMS:
			paySMS(parent, packData, shopType)
		CHANNEL.ZING:
			payZingCard(parent, shopType)
		CHANNEL.ZALOPAY:
			payZaloPay(packData, shopType)
		CHANNEL.CREDIT:
			payCC_VN(parent, packData, shopType)
		CHANNEL.BANK_TRANSFER:
			ShopModule.getInstance().cmdSendVietQRBuyInfo(shopType, price)
		CHANNEL.IAP_GOOGLE, CHANNEL.IAP_APPLE:
			PopupManager.showPopupUnavailable()  # TODO(GĐ4): IAP
		_:
			ShopModule.getInstance().showShop(channel, price, shopType)


static func payZaloPay(packData: PaymentPackageInfo, shopType: int) -> void:
	if packData:
		ShopModule.getInstance().cmdSendShopZaloPayNew(shopType, packData.price, false)


static func payZingCard(parent: Node, shopType: int) -> void:
	if parent == null:
		return
	ZingCardPanel.ZingCardPopup.show_(parent, shopType)


## the ATM pay page (bank "ACB": the page lets the player pick the bank)
static func payATM(parent: Node, packData: PaymentPackageInfo, shopType: int) -> void:
	if packData == null or parent == null:
		return
	ShopModule.getInstance().cmdSendShopAtmInfo(shopType, packData.price, "ACB", packData.channel, ShopConstant.CARRIER.NONE)


## the VISA pay page ("CC")
static func payCC_VN(parent: Node, packData: PaymentPackageInfo, shopType: int) -> void:
	if packData == null or parent == null:
		return
	if shopType == 0:
		shopType = ShopModuleData.getInstance().getShopType()
	ShopModule.getInstance().cmdSendShopAtmInfo(shopType, packData.price, "CC", packData.channel, ShopConstant.CARRIER.NONE)


## SMS: choose the carrier (the ones the pack works with)
static func paySMS(parent: Node, packData: PaymentPackageInfo, _shopType: int) -> void:
	if packData == null or parent == null:
		return
	ShopModuleData.getInstance().setCurrentPackPrice(packData.price)
	ChooseSimLayer.show_(parent, packData)
