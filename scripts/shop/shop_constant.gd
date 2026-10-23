## ShopConstant — ported from src/game/shop/logic/ShopConstant.js (VN market: the channels, the VN carriers) and the
## static helpers of ShopModule.js (PAYMENT_SHOP_TYPE, channel names / logos, pack icons, shop titles) and
## logic/ShopUtils.js. Foreign-market carriers / banks are not ported (the client runs the VN market).
class_name ShopConstant
extends RefCounted

## PAYMENT_SHOP_TYPE
const SHOP_TYPE := {
	SHOP_UNKNOWN = 0, SHOP_GOLD = -2, SHOP_DIAMOND = -3, SHOP_FISHY_BANK = -5, SHOP_VIP = -7, SHOP_AUTO_SHOOT = -8,
	SHOP_PROPHECY = 12, SHOP_ENDLESS_BOSS = 13, SHOP_OFFER = 14, SHOP_NOC_INDEX = 15, SHOP_CARD_COLLECTION = 16,
}

## PAYMENT_CONFIG (the channel ids). ZLP = PAYMENT_CONFIG.CHANNEL_ZLP (was CHANNEL_ZALOPAY); ZALOPAY stays as an
## alias for the callers of the other modules not moved yet.
const CHANNEL := {
	SMS = 1, ATM = 2, ZING = 3, ZLP = 4, ZALOPAY = 4, IAP_GOOGLE = 5, IAP_APPLE = 6, CARD = 7, IBANKING = 8, WALLET = 9,
	CREDIT = 10, BANK_TRANSFER = 11, BOLETO = 12, OXXO = 13, SMS_MOBI = 14, SMS_VINA = 15, SMS_VIETTEL = 16, QIWI = 17,
	MEGAFON = 18, MOBILE_MONEY = 19, MM_VNPT = 20, MM_VIETTEL = 21, PAY_BY = 22, ONE_CARD = 23, ZAIN = 24, KNET = 25,
	ETISALAT = 26, FAWRY = 27, VODAFONE_CASH = 28, CARD_EG = 29, MEEZA = 30, KH_SMART = 31, KH_CELLCARD = 32,
	PK_TELENOR = 33, PK_UFONE = 34, AR_CASH = 35, AR_WALLET = 36, CASH = 37, OORE_KUWAIT = 38, PAY_IT = 39,
	MM_WAVE_PAY = 40, ID_QRIS = 41, QUIZ = 11111,
}

## CARRIER_ID (VN)
const CARRIER := {NONE = 0, MOBIPHONE = 1, VIETTEL = 2, VINAPHONE = 3, VIETNAMEMOBILE = 4, VIETTEL_MONEY = 69, VNPT_MONEY = 70}

## LOCATION_CODE (only VN is handled)
const LOCATION_VN := 1

const SIM_TYPE := {NONE = 0, PREPAID = 1, POSTPAID = 2}

## PAYMENT_VIEWTYPE
const VIEWTYPE := {
	SMS_NONE = 0, SMS_DIRECT = 1, SMS_OTP_INGAME = 2, SMS_WEBVIEW = 3, SMS_REPLY_MSG = 4, ATM_WEBVIEW = 5, ATM_INGAME = 6,
	SMS_DIRECT_OTP = 7, SMS_DIRECT_MANUAL = 8,
}

## CONSTANTS.SHOP_MASK_* (VN pack masks: the carriers a SMS pack works with)
const SHOP_MASK_VIETTEL := 1
const SHOP_MASK_VINA := 2
const SHOP_MASK_MOBIPHONE := 4

const BANK_STATUS := {BAD = -1, NORMAL = 1, MAINTAINING = 2}

## CmdReceiveShopZLP.TYPE / RESULT_BINDING / RESULT_CODE
const ZLP_TYPE := {BINDING = 1, RESULT = 2}
const ZLP_BINDING := {DIRECT = 1, SUCCESS = 2, PROCESSING = 3, NOT_ACTIVE = 4, NOT_ENOUGH_MONEY = 5, NOT_AUTHENTIC = 6, CHIP_CCCD = 7}
const ZLP_RESULT := {SUCCESS = 1, PROCESSING = 3, CHIP_CCCD = -39, OUT_OF_MONEY = -1010}


static func isIapPayment(channel: int) -> bool:
	return channel == CHANNEL.IAP_GOOGLE or channel == CHANNEL.IAP_APPLE


static func isLocalPayment(channel: int) -> bool:
	return not isIapPayment(channel)


## ShopModule.getChannelNameKey (VN market)
static func getChannelNameKey(channel: int) -> String:
	match channel:
		CHANNEL.SMS: return "sms_name"
		CHANNEL.ATM: return "atm_name"
		CHANNEL.ZING: return "zing_card_name"
		CHANNEL.ZLP: return "zalopay_name"
		CHANNEL.IAP_GOOGLE: return "googleplay_name"
		CHANNEL.IAP_APPLE: return "appstore_name"
		CHANNEL.CARD, CHANNEL.CREDIT: return "VISA"
		CHANNEL.IBANKING: return "txt_ibanking"
		CHANNEL.WALLET, CHANNEL.AR_WALLET: return "th_wallet"
		CHANNEL.BANK_TRANSFER: return "VietQR"
		CHANNEL.MOBILE_MONEY: return "Mobile Money"
	return ""


## ShopUtils.channelToLogo (VN market)
static func channelToLogo(channel: int) -> String:
	match channel:
		CHANNEL.ZLP: return "icon_ZLP.png"
		CHANNEL.IAP_GOOGLE: return "icon_GG_IAP.png"
		CHANNEL.SMS: return "icon_SMMS.png"
		CHANNEL.ZING: return "icon_ZingCard.png"
		CHANNEL.ATM: return "icon_ATTM.png"
		CHANNEL.IAP_APPLE: return "icon_Apple_IAP.png"
		CHANNEL.CREDIT: return "icon_CC.png"
		CHANNEL.CARD: return "icon_card.png"
		CHANNEL.WALLET, CHANNEL.AR_WALLET: return "icon_wallet.png"
		CHANNEL.IBANKING: return "icon_ibanking.png"
		CHANNEL.BANK_TRANSFER: return "icon_VietQR.png"
	return "icon_Other_Payment.png"


## ShopUtils.carrier2Logo (VN)
static func carrier2Logo(carrier: int) -> String:
	match carrier:
		CARRIER.MOBIPHONE: return "logo_mobiphone.png"
		CARRIER.VIETTEL: return "logo_viettel.png"
		CARRIER.VINAPHONE: return "logo_vinaphone.png"
	return ""


## ShopUtils.location2Carriers (VN): the carriers the server says are available
static func location2Carriers(_location: int = LOCATION_VN) -> Array:
	return [CARRIER.VIETTEL, CARRIER.MOBIPHONE, CARRIER.VINAPHONE].filter(func(c):
		return ShopModuleData.getInstance().isCarrierAvailable(c))


## ShopUtils.checkShowPopupPaySuccess: the piggy bank / card collection show their own result
static func checkShowPopupPaySuccess(shopType: int) -> bool:
	return not (shopType in [SHOP_TYPE.SHOP_FISHY_BANK, SHOP_TYPE.SHOP_CARD_COLLECTION])


## ShopModule.getPackIconByType(type, index): the pack picture (index 0..8)
static func getPackIconByType(type: int, index: int) -> String:
	index = clampi(index, 0, 8)
	match type:
		SHOP_TYPE.SHOP_GOLD: return "daily_gold%d.png" % (index + 2)
		SHOP_TYPE.SHOP_DIAMOND: return "ui_icon_diamond_%d.png" % (index + 2)
		SHOP_TYPE.SHOP_FISHY_BANK: return str(Event15Data.getIconBig().get("normal", ""))
		SHOP_TYPE.SHOP_VIP: return VipUtils.getVipIcon(index + 1)
	return ""


static func getTitleKey(shopType: int) -> String:
	match shopType:
		SHOP_TYPE.SHOP_GOLD: return "shop_buy_gold_text"
		SHOP_TYPE.SHOP_DIAMOND: return "shop_buy_diamond_text"
		SHOP_TYPE.SHOP_FISHY_BANK: return "TXT_EVENT15"
	return ""


static func getTitleImage(shopType: int) -> String:
	match shopType:
		SHOP_TYPE.SHOP_GOLD: return "title_nap_vang.png"
		SHOP_TYPE.SHOP_DIAMOND: return "title_nap_kim_cuong.png"
		SHOP_TYPE.SHOP_FISHY_BANK: return "event_15_sub_title.png"
		SHOP_TYPE.SHOP_VIP: return "txt_vip_shop.png"
	return ""


static func getShopTypeResource(shopType: int) -> String:
	match shopType:
		SHOP_TYPE.SHOP_GOLD: return "txt_gold"
		SHOP_TYPE.SHOP_DIAMOND: return "txt_item_gem"
		SHOP_TYPE.SHOP_FISHY_BANK: return "TXT_EVENT15"
		SHOP_TYPE.SHOP_VIP: return "VIP"
	return ""


## ShopModule.getSendShopType: the piggy bank / VIP shops ask the gold shop's info
static func getSendShopType(type: int) -> int:
	return SHOP_TYPE.SHOP_GOLD if type in [SHOP_TYPE.SHOP_FISHY_BANK, SHOP_TYPE.SHOP_VIP] else type


## ShopModule.checkNoOfferShopType
static func checkNoOfferShopType(type: int) -> bool:
	return type in [SHOP_TYPE.SHOP_VIP, SHOP_TYPE.SHOP_FISHY_BANK, SHOP_TYPE.SHOP_AUTO_SHOOT]


## ShopModule.checkAndFilterPacks: the VIP / piggy bank shops keep only their packs (VipManager / Event15Manager
## .filterShopPackPayment, when those are ported)
static func checkAndFilterPacks(packs: Array, type: int) -> Array:
	if not checkNoOfferShopType(type):
		return packs
	var mgr: Object = null
	match type:
		SHOP_TYPE.SHOP_VIP: mgr = VipManager.getInstance()
		SHOP_TYPE.SHOP_FISHY_BANK: mgr = Event15Manager.getInstance()
	if mgr and mgr.has_method(&"filterShopPackPayment"):
		return mgr.call(&"filterShopPackPayment", packs.duplicate())
	return packs


## gc.getCurrencyCode (VN: "VND" from the market config)
static func getCurrencyCode() -> String:
	return Offer.getCurrencyCode()
