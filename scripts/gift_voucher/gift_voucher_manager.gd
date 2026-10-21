## GiftVoucherManager — ported from src/game/gift-voucher/GiftVoucherManager.js (+ GiftVoucherInfo.js as Info,
## GiftVoucherUtils.js, network/GiftVoucherNetworkHandler.js as Network)
## Gift vouchers: a bonus % (+ gifts) on a shop purchase of a given price (piggy bank); the player's vouchers and
## the default ones. GIFT_VOUCHER_INFO (protobuf) -> CustomEvent.GIFT_VOUCHER_UPDATE.
## GiftVoucherManager.getInstance().getTotalVouchers() / findBestVoucher(shopType) / findVoucherWithPrice(...).
class_name GiftVoucherManager
extends RefCounted

const T := ProtoEnum.gift_voucher.VoucherType
## Limited, Luxury, Premium, Standard
const PRIORITY_TYPE := [T.Limited, T.Luxury, T.Premium, T.Standard]

static var _instance: GiftVoucherManager = null

var _vouchers: Array = []  # Info
var _defaultVouchers: Array = []
var _network: Network = null


static func getInstance() -> GiftVoucherManager:
	if _instance == null:
		_instance = GiftVoucherManager.new()
	return _instance


func _init() -> void:
	_network = Network.new()


func clearOnLogin() -> void:
	_vouchers = []
	_defaultVouchers = []


func getNetwork() -> Network: return _network
func setVouchers(v: Array) -> void: _vouchers = v
func getVouchers() -> Array: return _vouchers
func setDefaultVouchers(v: Array) -> void: _defaultVouchers = v
func getDefaultVouchers() -> Array: return _defaultVouchers


## the player's vouchers then the default ones not already there
func getTotalVouchers() -> Array:
	var out := []
	var seen := {}
	for v in _vouchers + _defaultVouchers:
		if not seen.has(v.getID()):
			seen[v.getID()] = true
			out.append(v)
	return out


## priority type order, then available first (stable sorts, as the JS)
static func _sortByPriorityThenAvailable(list: Array) -> Array:
	var out := list.duplicate()
	ItemsManager._stableSort(out, func(a, b) -> float: return PRIORITY_TYPE.find(a.getType()) - PRIORITY_TYPE.find(b.getType()))
	ItemsManager._stableSort(out, func(a, b) -> float: return int(b.isAvailable()) - int(a.isAvailable()))
	return out


func findVoucherWithPrice(shopType: int, price: float) -> Info:
	var list := getTotalVouchers().filter(func(v): return v.getShopType() == shopType and v.getPrice() == price)
	list = _sortByPriorityThenAvailable(list)
	return list[0] if list.size() > 0 else null


func findVoucherWithFeaturePackId(shopType: int, featureId: int) -> Info:
	var list := getTotalVouchers().filter(func(v): return v.getShopType() == shopType and v.getFeaturePackID() == featureId)
	list = _sortByPriorityThenAvailable(list).filter(func(v): return v.isAvailable())
	return list[0] if list.size() > 0 else null


func findVoucherWithId(id: int) -> Info:
	for v in getTotalVouchers():
		if v.getID() == id:
			return v
	return null


## the highest price (priority type first) of that shop
func findBestVoucher(shopType: int, ignoreAvailable: bool = false) -> Info:
	var list := getTotalVouchers().filter(func(v): return v.getShopType() == shopType and (ignoreAvailable or v.isAvailable()))
	ItemsManager._stableSort(list, func(a, b) -> float: return PRIORITY_TYPE.find(a.getType()) - PRIORITY_TYPE.find(b.getType()))
	ItemsManager._stableSort(list, func(a, b) -> float: return b.getPrice() - a.getPrice())
	return list[0] if list.size() > 0 else null


func hasVoucher() -> bool:
	return _vouchers.size() > 0


# ──────────────────────── GiftVoucherUtils ────────────────────────

static func getVoucherFileByType(type: int) -> String:
	match type:
		T.Premium:
			return "voucher_premium.png"
		T.Luxury:
			return "voucher_luxury.png"
		T.Limited:
			return "voucher_limited.png"
	return "voucher_standard.png"


static func getVoucherColorByType(type: int) -> String:
	match type:
		T.Standard:
			return "#084508"
		T.Luxury:
			return "#580101"
		T.Limited:
			return "#FFFF00"
	return "#4A1206"


static func getVoucherOutlineColorByType(type: int) -> String:
	match type:
		T.Standard:
			return "#084508"
		T.Limited:
			return "#470047"
		T.Luxury:
			return "#580101"
	return "#4A1206"


## GiftVoucherInfo
class Info extends RefCounted:
	var _id := 0
	var _featurePackId := 0
	var _type := 0
	var _shopType := 0
	var _price := 0.0
	var _expireTime := 0.0
	var _bonusPercentage := 0
	var _rewards: Array = []  # ItemGiftData

	static func createFromProtobuf(o: Dictionary) -> Info:
		var v := Info.new()
		v._id = int(o.get("id", 0))
		v._type = int(o.get("type", 0))
		v._featurePackId = int(o.get("featurePackId", 0))
		v._shopType = int(o.get("shopType", 0))
		v._price = float(o.get("price", 0))
		v._expireTime = float(o.get("expireTime", 0))
		v._bonusPercentage = int(o.get("bonusPercentage", 0))
		v._rewards = ItemGiftData.createFromDataGifts(o.get("rewards", []))
		return v

	func setID(v: int) -> void: _id = v
	func getID() -> int: return _id
	func setFeaturePackID(v: int) -> void: _featurePackId = v
	func getFeaturePackID() -> int: return _featurePackId
	func setType(v: int) -> void: _type = v
	func getType() -> int: return _type
	func setShopType(v: int) -> void: _shopType = v
	func getShopType() -> int: return _shopType
	func setPrice(v: float) -> void: _price = v
	func getPrice() -> float: return _price
	func setExpireTime(v: float) -> void: _expireTime = v
	func getExpiredTime() -> float: return _expireTime
	func setBonusPercentage(v: int) -> void: _bonusPercentage = v
	func getBonusPercentage() -> int: return _bonusPercentage
	func setRewards(v: Array) -> void: _rewards = v
	func getRewards() -> Array: return _rewards
	func getRemainTime() -> float: return _expireTime - TimeUtil.now()
	func isAvailable() -> bool: return getRemainTime() > 0


## GiftVoucherNetworkHandler (protobuf gift_voucher.*)
class Network extends RootNetworkHandler:
	func onDisconnect() -> void:
		GiftVoucherManager.getInstance().clearOnLogin()

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		if id != ProtoCmd.GIFT_VOUCHER_INFO:
			return false
		onInfoResponse(Proto.decode("gift_voucher.ResponseGiftVoucherInfo", InPacket.new(data).getFlatBuffer()))
		return true

	func sendInfoRequest() -> void:
		sendProtobuf(ProtoCmd.GIFT_VOUCHER_INFO)

	func onInfoResponse(r: Dictionary) -> void:
		var m := GiftVoucherManager.getInstance()
		m.setVouchers(r.get("vouchers", []).map(func(o): return Info.createFromProtobuf(o)))
		m.setDefaultVouchers(r.get("defaultVouchers", []).map(func(o): return Info.createFromProtobuf(o)))
		EventBus.dispatchCustomEvent(CustomEvent.GIFT_VOUCHER_UPDATE)
