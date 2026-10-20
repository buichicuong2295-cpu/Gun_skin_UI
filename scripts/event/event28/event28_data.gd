## Event28Data — ported from src/game/event/event28/data/Event28Data.js (+ EventRankingStatusBehavior via
## EventRankingData), Event28GiftData.js (inner GiftData) and Event28Const.js (BUILDING_CONFIGS, TRAIN_DIRECTION).
## Item maps (JS Map<itemId, amount>) are insertion-ordered Dictionaries.
class_name Event28Data
extends EventRankingData

const CHOOSE_GRAND_PRIZE_RESULT := {SUCCESS = 1, FAILED = 0}  # Event28ChooseGrandPrizeResult
const TURN_TYPE := {ONCE = 0, ALL = 1}  # ica.proto.event28.TurnType
const TRAIN_DIRECTION := {UP = 1, DOWN = 2}  # Event28Const.TrainDirection
const BUILDING_IMAGES := [  # Event28BuildingConfigs[i].buildingImage
	"e28-train/building/ThacBanGioc.png", "e28-train/building/DenKyCung.png", "e28-train/building/ChuaMotCot.png",
	"e28-train/building/NhaHatLon.png", "e28-train/building/DiTichKimLien.png", "e28-train/building/ChoDongHa.png",
	"e28-train/building/KinhThanhHue.png", "e28-train/building/CauRong.png", "e28-train/building/HoTNung.png",
	"e28-train/building/GaDaLat.png", "e28-train/building/MieuTranBien.png", "e28-train/building/ToaThanhTayNinh.png",
	"e28-train/building/ChoBenThanh.png", "e28-train/building/ChoCaiRang.png", "e28-train/building/MuiCaMau.png",
]

var _grandPrizeOptions: Array = []  # GiftData[]
var _tokenPerTurn: float = 0
var _tokenQuickPlay: float = 0
var _quickPlayCount: int = 0
var _isRanking := false
var _hasReward := false
var _minUserRanking: int = 0
var _isChosenGiftParis := false
var _grandPrizeIndex := -1
var _grandPrize: GiftData = null
var _gifts: Array = []  # GiftData[]
var _lastGroupId: int = -1
var _ticketToReset: float = 0


func clearLogin() -> void:
	super()
	_reset()


func _reset() -> void:
	setEnabled(false)
	_tokenPerTurn = 0
	_tokenQuickPlay = 0
	_quickPlayCount = 0
	_isRanking = false
	_hasReward = false
	_isChosenGiftParis = false
	_minUserRanking = 0
	_grandPrizeIndex = -1
	_users = []


func setGrandPrizeOptions(options: Array) -> void: _grandPrizeOptions = options
func getGrandPrizeOptions() -> Array: return _grandPrizeOptions
func setTokenPerTurn(v: float) -> void: _tokenPerTurn = v
func getTokenPerTurn() -> float: return _tokenPerTurn
func setTokenQuickPlay(v: float) -> void: _tokenQuickPlay = v
func getTokenQuickPlay() -> float: return _tokenQuickPlay
func setQuickPlayCount(v: int) -> void: _quickPlayCount = v
func getQuickPlayCount() -> int: return _quickPlayCount
func setIsRanking(v: bool) -> void: _isRanking = v
func isRanking() -> bool: return _isRanking
func setHasReward(v: bool) -> void: _hasReward = v
func hasReward() -> bool: return _hasReward
func setMinUserRanking(v: int) -> void: _minUserRanking = v
func getMinUserRanking() -> int: return _minUserRanking


func setGifts(gifts: Array) -> void:
	_gifts = gifts
	_grandPrizeIndex = -1
	for i in _gifts.size():
		if _gifts[i].isGrandGift():
			_grandPrizeIndex = i
			break
	if _grandPrizeIndex > -1:
		_grandPrize = _gifts[_grandPrizeIndex]


func getGifts() -> Array: return _gifts
func getGrandPrizeIndex() -> int: return _grandPrizeIndex
func setIsChosenGiftParis(v: bool) -> void: _isChosenGiftParis = v
func isChosenGiftParis() -> bool: return _isChosenGiftParis
func getLastGroupId() -> int: return _lastGroupId
func setLastGroupId(v: int) -> void: _lastGroupId = v


func getLastGroupIndex() -> int:
	if _lastGroupId < 0:
		return -1
	for i in _gifts.size():
		if _gifts[i].getId() == _lastGroupId:
			return i
	return 0


func setGrandPrizeId(chosenGroupId: int) -> void:
	var grandOption: GiftData = null
	for g in _grandPrizeOptions:
		if g.getId() == chosenGroupId:
			grandOption = g
	if _grandPrize:
		_grandPrize.setId(chosenGroupId)
		if grandOption:
			_grandPrize.setItems(grandOption.getItems())


func getGrandPrize() -> GiftData:
	return _grandPrize


## rewardGroupIds -> {itemId: amount} of those gifts (claimed when shouldClaim)
func getRewardMap(rewardGroupIds: Array, shouldClaim: bool) -> Dictionary:
	var map := {}
	for gift in _gifts:
		if not rewardGroupIds.has(gift.getId()):
			continue
		if shouldClaim:
			gift.claim()
		var items: Dictionary = gift.getItems()
		for itemId in items:
			map[itemId] = map.get(itemId, 0) + items[itemId]
	return map


func isClaimedAll() -> bool:
	for gift in _gifts:
		if not gift.isClaimed():
			return false
	return true


func getTicketToReset() -> float: return _ticketToReset
func setTicketToReset(v: float) -> void: _ticketToReset = v
func getRankingUsers() -> Array: return _users
func setRankingUsers(v: Array) -> void: _users = v
func hasRanking() -> bool: return _users.size() > 0


func isAvailable() -> bool:
	return isEnabled() and (getTimeLeft() > 0 or isRanking())


func hasReddot() -> bool:
	return _token >= _tokenPerTurn


func hasItem(itemId: int = 0) -> bool:
	for gift in _gifts:
		if gift and gift.getItems().has(itemId):
			return true
	return _grandPrize != null and _grandPrize.getItems().has(itemId)


# ──────────────────────── Event28GiftData ────────────────────────

class GiftData extends RefCounted:
	var _id := 0
	var _group := 0
	var _status := 0
	var _items := {}  # {itemId: amount}
	var _isComplete := false
	var _isGrandGift := false

	func _init(id: int = 0, group: int = 0, items: Dictionary = {}, isComplete: bool = false, isGrandGift: bool = false) -> void:
		_id = id
		_group = group
		_items = items
		_isComplete = isComplete
		_isGrandGift = isGrandGift

	func setStatus(s: int) -> void: _status = s
	func getStatus() -> int: return _status
	func setGroup(g: int) -> void: _group = g
	func getGroup() -> int: return _group
	func getId() -> int: return _id
	func setId(id: int) -> void: _id = id
	func getItemAmount(itemId: int): return _items.get(itemId)
	func claim() -> void: _isComplete = true
	func setItems(items: Dictionary) -> void: _items = items
	func getItems() -> Dictionary: return _items
	func isClaimed() -> bool: return _isComplete
	func isSpecial() -> bool: return _group > 2
	func reset() -> void: _isComplete = false
	func hasItem(itemId: int) -> bool: return _items.has(itemId)
	func isGrandGift() -> bool: return _isGrandGift

	## sort: group, then id
	func compareTo(another: GiftData) -> int:
		if not another:
			return 1
		if _group == another._group:
			return _id - another._id
		return _group - another._group

	## proto event28.RewardGroup {sectionId, groupId, rewards, isComplete, isGrandGift}
	static func createFromProtoObject(o: Dictionary) -> GiftData:
		var items := {}
		for r in o.get("rewards", []):
			items[int(r.get("itemId", 0))] = float(r.get("amount", 0))
		return GiftData.new(int(o.get("groupId", 0)), int(o.get("sectionId", 0)), items,
			bool(o.get("isComplete", false)), bool(o.get("isGrandGift", false)))
