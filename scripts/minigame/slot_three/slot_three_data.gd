## SlotThreeData — ported from src/game/mini-game/menu/slot-three/data/SlotThreeData.js
## (+ SlotThreeMilestone.js, SlotThreeReward.js as inner classes, SLOT3_CONFIG from SlotThreeConstants.js,
## SlotThreeIconFish.getImageFlat / SlotThreeResultLayer.getIconFileById)
## Oracle Sphere ("Kho Báu Hải Tặc") state: bet levels, reward table, jackpot, level / exp.
class_name SlotThreeData
extends RefCounted

## SLOT3_CONFIG
const SCENE_LAYOUT := {EFFECT_X3 = 2, HIGH_LIGHT = 3, BOARD = 4}
const SPIN_DURATION := 0.25
const SPIN_DELAY := 0.25
const TIME_PRESS_TO_HOLD := 0.5
const FAILED_ICON_RATIO := [0, 43, 48, 53, 58, 63, 67, 71, 75, 79, 85, 91, 96, 100]
## SlotThreeResultLayer.RESULT_TYPE
const RESULT_TYPE := {X1 = 1, X2 = 2, X3 = 3}
const ICON_FLAT := {
	1: "hoa_hong_flat.png", 2: "tim_flat.png", 3: "nhan_flat.png", 4: "ca_nemo_flat.png", 5: "ca_chim_flat.png",
	6: "ca_ten_lua_flat.png", 7: "tien_ca_do_flat_2.png", 8: "ca_den_pin_flat.png", 9: "tien_ca_vang_flat_2.png",
	10: "ca_than_tai_flat.png", 11: "rong_flat.png", 12: "cua_flat.png",
}

static var _instance: SlotThreeData = null

var _jackpotPrize := 0.0
var _milestone: SlotThreeMilestone = null
var _listReward: Array = []  # SlotThreeReward
var _listIconId: Array = []
var _indexGoldBet := 0
var _maxBet := 1.0
var _level := 0
var _percentExp := 0
var _isEnabled := false


static func getInstance() -> SlotThreeData:
	if _instance == null:
		_instance = SlotThreeData.new()
	return _instance


## SlotThreeIconFish.getImageFlat(iconID) (= SlotThreeResultLayer.getIconFileById)
static func getImageFlat(iconID: int) -> String:
	return ICON_FLAT.get(iconID, "")


func getJackpotPrize() -> float: return _jackpotPrize
func getMilestone() -> SlotThreeMilestone: return _milestone
func getListReward() -> Array: return _listReward
func getListIconId() -> Array: return _listIconId
func getMaxBet() -> float: return _maxBet
func getLevel() -> int: return _level
func getPercentExp() -> int: return _percentExp


## isEnable: JS LobbyModule sets it from ConstantsResponse.SLOT_THREE_AVAILABLE; read from the lobby data here
func isEnable() -> bool:
	return _isEnabled or bool(LobbyModule.getInstance()._data.get("SLOT_THREE_AVAILABLE", false))


func setJackpotPrize(prize: float) -> void: _jackpotPrize = prize
func setMilestone(m: SlotThreeMilestone) -> void: _milestone = m
func setListReward(l: Array) -> void: _listReward = l
func setListIconId(l: Array) -> void: _listIconId = l
func setMaxBet(v: float) -> void: _maxBet = v
func setLevel(v: int) -> void: _level = v
func setPercentExp(v: int) -> void: _percentExp = v
func setIsEnable(v: bool) -> void: _isEnabled = v


func updateAllIn() -> void:
	if _milestone:
		_milestone.updateAllIn()


func hasJackpot() -> bool:
	return _jackpotPrize > 0


func increaseGoldBet() -> void:
	if _indexGoldBet < _milestone.getListGoldBet().size() - 1:
		_indexGoldBet += 1


func decreaseGoldBet() -> void:
	if _indexGoldBet > 0:
		_indexGoldBet -= 1


func getCurrentGoldBet() -> float:
	if _milestone == null:
		return 0.0
	var l := _milestone.getListGoldBet()
	if _indexGoldBet >= 0 and _indexGoldBet < l.size():
		return l[_indexGoldBet]
	return 0.0


## getStateBet: -1 at the minimum, 1 at the maximum, 0 between
func getStateBet() -> int:
	var l := _milestone.getListGoldBet()
	if _indexGoldBet <= 0:
		return -1
	elif _indexGoldBet >= l.size() - 1:
		return 1
	return 0


func getPercentBet() -> float:
	var l := _milestone.getListGoldBet()
	if _indexGoldBet >= 0 and _indexGoldBet < l.size():
		return l[_indexGoldBet] * 100.0 / l[l.size() - 1]
	return 0.0


## getPrizeCoefficient(iconId): x3 multiplier of the icon
func getPrizeCoefficient(iconId: int) -> float:
	for r in _listReward:
		if r.getIconID() == iconId:
			return r.getPrize()
	return 0.0


## changeMaxBetAvailable: highest bet below the player's gold
func changeMaxBetAvailable() -> bool:
	var currentBet: float = LobbyModule.getInstance().getMyUserInfo().get("gold", 0)
	var l := _milestone.getListGoldBet()
	for i in range(l.size() - 1, -1, -1):
		if currentBet > l[i]:
			_indexGoldBet = i
			return true
	return false


func calJackpotGold() -> float:
	return ceilf((getCurrentGoldBet() / _maxBet) * _jackpotPrize)


func calJackpotGoldWithBetValue() -> float:
	if _listReward.size() <= 11:
		return calJackpotGold()
	return calJackpotGold() + getCurrentGoldBet() * _listReward[11].getPrize()


## SlotThreeMilestone.js
class SlotThreeMilestone extends RefCounted:
	var _minGold := 0.0
	var _maxGold := 0.0
	var _listGoldBet: Array = []

	func getMinGold() -> float: return _minGold
	func getMaxGold() -> float: return _maxGold
	func getListGoldBet() -> Array: return _listGoldBet
	func setMinGold(g: float) -> void: _minGold = g
	func setMaxGold(g: float) -> void: _maxGold = g
	func setListGoldBet(l: Array) -> void: _listGoldBet = l

	## the last bet level is "all in"
	func updateAllIn() -> void:
		if not _listGoldBet.is_empty():
			_listGoldBet[_listGoldBet.size() - 1] = LobbyModule.getInstance().getMyUserInfo().get("gold", 0)


## SlotThreeReward.js
class SlotThreeReward extends RefCounted:
	var _prize := 0.0
	var _iconID := 0
	var _isJackpot := false

	func setIconID(v: int) -> void: _iconID = v
	func setPrize(v: float) -> void: _prize = v
	func setIsJackpot(v: bool) -> void: _isJackpot = v
	func getIconID() -> int: return _iconID
	func getPrize() -> float: return _prize
	func isJackpot() -> bool: return _isJackpot
