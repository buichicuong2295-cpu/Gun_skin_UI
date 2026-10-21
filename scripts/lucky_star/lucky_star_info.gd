## LuckyStarInfo — ported from src/game/luckyStar/data/LuckyStarInfo.js
## The current lucky star quest (LUCKY_STAR_INFO) or the next one (LUCKY_STAR_NEXT): fish (the active map's unique
## fish for EXTEND_FISH), amount / progress, gun power, duration, expiry, gifts [{itemID, amount}], refresh / unlock
## cost, cool down, max gold; updateStatus() from progress and the server time.
class_name LuckyStarInfo
extends RefCounted

var _gunPower := -1
var _fishId := -1
var _fishAmount := 0
var _fishProgress := 0
var _isStarted := false
var _duration := 0
var _expireTime := 0.0
var _giftList: Array = []  # {itemID, amount}
var _status := LuckyStarConstants.STATUS_WAITING
var _refreshCost := 0
var _coolDown := 0.0
var _unlockCost := 0
var _maxGold := 100000000.0


static func create() -> LuckyStarInfo:
	return LuckyStarInfo.new()


func getGunPower() -> int: return _gunPower
func setGunPower(v: int) -> void: _gunPower = v


## the fish to catch (EXTEND_FISH: the active map's unique fish)
func getFishID() -> int:
	if not _fishId in LuckyStarConstants.EXTEND_FISH:
		return _fishId
	var ms := MapSagaModule.getInstance()
	return ms.getSuitableMapUniqueFish(_fishId, ms.getActiveMapId())


func getRawFishID() -> int: return _fishId
func setFishID(v: int) -> void: _fishId = v
func getFishAmount() -> int: return _fishAmount
func setFishAmount(v: int) -> void: _fishAmount = v
func getFishProgress() -> int: return _fishProgress
func setFishProgress(v: int) -> void: _fishProgress = v
func getDuration() -> int: return _duration
func setDuration(v: int) -> void: _duration = v
func getExpireTime() -> float: return _expireTime
func setExpireTime(v: float) -> void: _expireTime = v
func isStarted() -> bool: return _isStarted
func setIsStarted(v: bool) -> void: _isStarted = v
func getRefreshCost() -> int: return _refreshCost
func setRefreshCost(v: int) -> void: _refreshCost = v
func getUnlockCost() -> int: return _unlockCost
func setUnlockCost(v: int) -> void: _unlockCost = v
func getCoolDown() -> float: return _coolDown
func setCoolDown(v: float) -> void: _coolDown = v
func getStatus() -> int: return _status
func setStatus(v: int) -> void: _status = v
func getListGift() -> Array: return _giftList
func setListGift(v: Array) -> void: _giftList = v
func getMaxGold() -> float: return _maxGold
func setMaxGold(v: float) -> void: _maxGold = v


## (as the JS: the info response carried no quest)
func haveQuest() -> bool:
	return _fishId < 0


func haveNext() -> bool:
	return _fishId >= 0


func updateStatus() -> void:
	if _status in [LuckyStarConstants.STATUS_END, LuckyStarConstants.STATUS_FAIL, LuckyStarConstants.STATUS_COMPLETE]:
		return
	if _isStarted and _fishAmount > 0 and _fishProgress == _fishAmount:
		_status = LuckyStarConstants.STATUS_COMPLETE
	elif _isStarted and _fishAmount > 0 and _fishProgress < _fishAmount:
		var serverTime := SystemModule.getInstance().getTimeServer() / 1000.0
		_status = LuckyStarConstants.STATUS_IN_PROGRESS if _expireTime - serverTime > 0 else LuckyStarConstants.STATUS_FAIL
	elif not _isStarted:
		_status = LuckyStarConstants.STATUS_WAITING


func getGiftAmount(itemID: int) -> float:
	for g in _giftList:
		if g["itemID"] == itemID:
			return g["amount"]
	return 0
