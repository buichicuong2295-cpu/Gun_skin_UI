## Event15Data — ported from src/game/event/event15/data/Event15Data.js (+ Event15Constants.js, Event15Utils.js theme
## icons, the data structures Event15Pack / Gift / Accumulate / OpenBankData / ItemValue / Milestone(Reward) as inner
## classes). The piggy bank: shooting fish fills the piggy (accumulate), paying a pack breaks it: the gift chosen in
## the pack, worth between the pack's min and max gold by the fill. Each break counts towards the bank milestones.
class_name Event15Data
extends RootEventData

## the piggy fill per fish type (Event15Constants.FISH_VALUE)
const FISH_VALUE := {1: 2, 2: 3, 3: 4, 4: 5, 5: 6, 6: 7, 7: 8, 8: 9, 9: 10, 10: 15, 11: 20, 12: 25, 13: 30, 14: 50,
	15: 200, 16: 600, 17: 250, 18: 30, 19: 10}
const THEME := {DEFAULT = 0, ROYAL = 1, GREEN = 2, HEART = 3, THUNDER = 4, MESSI = 5, RONALDO = 6, GOJO = 7}
## the frame suffix of each theme (Event15Utils.getIconBig / getIconSmall / getIconFeature)
const THEME_SUFFIX := {0: "", 1: "_royal", 2: "_green", 3: "_heart", 4: "_thunder", 5: "_messi", 6: "_ronaldo", 7: "_gojo"}
## Event15Milestone.STATE
const MILESTONE_STATE := {BLOCK = 0, CAN_CLAIM = 1, CLAIMED = 2}

static var _instance: Event15Data = null

var _theme := 0
var _hasReward := false
var _accumulate: Accumulate = null
var _rewards: Rewards = null
var _milestone: Milestones = null
var _itemsValue: Array = []  # ItemValue[]
var _openBankData: OpenBankData = null
var _channelRateMap := {}
var _minPrice := 0.0
var _pendingPaymentTrackingFromFlow = null


static func getInstance() -> Event15Data:
	if _instance == null:
		_instance = Event15Data.new()
	return _instance


func clearLogin() -> void:
	super()
	_reset()
	Event15Manager.getInstance().clearOnLogin()


func _reset() -> void:
	_rewards = null
	_milestone = null
	_accumulate = null
	_openBankData = null
	_itemsValue = []
	_theme = THEME.DEFAULT
	_pendingPaymentTrackingFromFlow = null


# ──────────────────────── setters ────────────────────────

func setMinPrice(v: float) -> void: _minPrice = v
func setTheme(v: int) -> void: _theme = v
func setAccumulate(v: Accumulate) -> void: _accumulate = v
func setRewards(v: Rewards) -> void: _rewards = v
func setMilestones(v: Milestones) -> void: _milestone = v
func setItemsValue(v: Array) -> void: _itemsValue = v
func setHasReward(v: bool) -> void: _hasReward = v
func setOpenBankData(v: OpenBankData) -> void: _openBankData = v
func setChannelRateMap(v: Dictionary) -> void: _channelRateMap = v


func setCurrentAccumulate(current: float) -> void:
	if not _accumulate:
		_accumulate = Accumulate.new()
	_accumulate.current = current


func setSelectedPack(id: int) -> void:
	if _rewards and _rewards.rewards.any(func(p): return p.id == id):
		_rewards.selectedPackId = id


func setSelectedGift(id: int) -> void:
	if _rewards and _rewards.rewards.any(func(p): return p.gifts.any(func(g): return g.id == id)):
		_rewards.selectedGiftId = id


func increaseOpenBankData() -> void:
	if _openBankData:
		_openBankData.current += 1


# ──────────────────────── getters ────────────────────────

func getTheme() -> int: return _theme
func getAccumulate() -> Accumulate: return _accumulate
func getRewards() -> Rewards: return _rewards
func getPacks() -> Array: return _rewards.rewards if _rewards else []
func getMilestones() -> Milestones: return _milestone
func getMinPrice() -> float: return _minPrice
func getOpenBankData() -> OpenBankData: return _openBankData


func getPack(packId: int) -> Pack:
	for p in getPacks():
		if p and p.id == packId:
			return p
	return null


## the pay channel rate (1 without one; the shop is not ported: no channel)
func getChannelRate(channel: int) -> float:
	var rate = _channelRateMap.get(channel)
	return float(rate) if rate != null else 1.0


func getMaxMilestoneAccumulate() -> float:
	var maxValue := 0.0
	if _milestone:
		for m in _milestone.milestones:
			if m and m.fishyBankAccum > maxValue:
				maxValue = m.fishyBankAccum
	return maxValue


# ──────────────────────── utils ────────────────────────

func hasReddot() -> bool:
	return hasReward() or canClaimMilestone()


func hasReward() -> bool:
	return _hasReward


func isFullAccumulate() -> bool:
	return _accumulate != null and _accumulate.current >= _accumulate.max


func isMaxOpenBank() -> bool:
	return _openBankData != null and _openBankData.current >= _openBankData.max


func getPercentageAccumulate() -> float:
	if not _accumulate or _accumulate.max == 0:
		return 0.0
	return _accumulate.current / _accumulate.max


func getSelectedRewardPack() -> Pack:
	if not _rewards:
		return null
	for p in _rewards.rewards:
		if p.id == _rewards.selectedPackId:
			return p
	return _rewards.rewards[0] if not _rewards.rewards.is_empty() else null


func getSelectedGift() -> Gift:
	if not _rewards:
		return null
	var pack := getSelectedRewardPack()
	if not pack:
		return null
	for g in pack.gifts:
		if g.id == _rewards.selectedGiftId:
			return g
	return pack.gifts[0] if not pack.gifts.is_empty() else null


func getAmountGiftOfCurrentAccumulate() -> float:
	var pack := getSelectedRewardPack()
	var gift := getSelectedGift()
	return getAmountGiftRewardAccumulate(pack.id, gift.id) if gift and pack else 0.0


func getAmountGiftRewardAccumulate(packId: int, giftId: int) -> float:
	return getAmountGiftReward(packId, giftId)


## the gold between the pack's min and max by the fill, as the gift (its gold value)
func getAmountGiftReward(packId: int, giftId: int) -> float:
	var pack := getPack(packId)
	var percent := getPercentageAccumulate()
	if not pack:
		return 0.0
	var gold := 0.0
	if percent == 0:
		gold = pack.goldMinValue
	elif percent >= 100:
		gold = pack.goldMaxValue
	else:
		gold = ceilf(pack.goldMinValue + (pack.goldMaxValue - pack.goldMinValue) * percent)
	return getItemValue(giftId, gold)


func getBonusPercent(_price: float = 0.0) -> float:
	var pack := getSelectedRewardPack()
	return getBonusPercentByPackId(pack.id) if pack else 100.0


func getBonusPercentByPackId(packId: int) -> float:
	var pack := getPack(packId)
	if not pack:
		return 100.0
	var gold := getAmountGiftRewardAccumulate(pack.id, ItemConstants.ITEM_ID.GOLD)
	var minGold := pack.goldMinValue
	var maxGold := pack.goldMaxValue
	var rangeBonus := pack.bonus - 100
	if gold == maxGold:
		return pack.bonus
	elif gold == minGold:
		return 100.0
	return ceilf((gold - minGold) / (maxGold - minGold) * rangeBonus) + 100


func getItemValue(id: int, gold: float) -> float:
	for item in _itemsValue:
		if item.id == id:
			return ceilf(gold / item.value) if item.value != 0 else gold
	return gold


func getMilestone(id: int) -> MilestoneReward:
	if not _milestone:
		return null
	for m in _milestone.milestones:
		if m.id == id:
			return m
	return null


## the piggy fill of a caught fish (the boss / jackpots by their reward)
func getAccumByCatchFish(fishType: int, reward: float, gun: float, maxGun: float) -> float:
	var amount := 0.0
	match fishType:
		RoomConstants.FishType.DRAGON, RoomConstants.FishType.JACKPOT, RoomConstants.FishType.MINI_JACKPOT:
			amount = ceilf(reward / maxGun)
		_:
			var fishValue: float = FISH_VALUE.get(fishType, RoomConstants.FishType.FISH_NEMO)
			amount = ceilf(fishValue * gun / maxGun)
	return max(amount, 2.0)


func canClaimMilestone() -> bool:
	if not _milestone:
		return false
	return _milestone.milestones.any(func(m): return m.state == MILESTONE_STATE.CAN_CLAIM)


func canClaimMilestoneId(id: int) -> bool:
	if not _milestone:
		return false
	return _milestone.milestones.any(func(m): return m.id == id and m.state == MILESTONE_STATE.CAN_CLAIM)


func earnFishyBank(amount: float) -> void:
	if _milestone:
		_milestone.fishyBank += amount


func spentFishyBank(amount: float) -> void:
	if _milestone:
		_milestone.fishyBank -= amount


func setFishyBank(amount: float) -> void:
	if _milestone:
		_milestone.fishyBank = amount


## after a break: the milestones reached become claimable
func updateMilestoneState() -> void:
	if not _milestone:
		return
	for m in _milestone.milestones:
		if m and m.fishyBankAccum <= _milestone.fishyBank and m.state == MILESTONE_STATE.BLOCK:
			m.state = MILESTONE_STATE.CAN_CLAIM


func getPriceOfCurrentPack() -> float:
	var pack := getSelectedRewardPack()
	return pack.price if pack else 0.0


func hasItem(itemId: int = 0) -> bool:
	if not _milestone:
		return false
	for m in _milestone.milestones:
		for g in m.gifts:
			if g and g.id == itemId:
				return true
	return false


## LogUtils auto popup tracking is not ported: the flow is only remembered
func sendAutoPopupTracking(_popupAction: String, _revenue: float = 0, _fromFlow = null) -> void:
	pass


func markPaymentTracking(fromFlow) -> void:
	_pendingPaymentTrackingFromFlow = fromFlow if fromFlow is String and fromFlow != "" else null


func sendPendingPaySuccessTracking(revenue: float):
	var fromFlow = _pendingPaymentTrackingFromFlow
	_pendingPaymentTrackingFromFlow = null
	sendAutoPopupTracking("PopupPaySuccess", revenue, fromFlow)
	return fromFlow


func resetMilestones() -> void:
	for m in _milestone.milestones:
		m.state = MILESTONE_STATE.BLOCK


# ──────────────────────── theme icons (Event15Utils) ────────────────────────

## {normal, gray} of the big piggy
static func getIconBig() -> Dictionary:
	var s: String = THEME_SUFFIX.get(getInstance().getTheme(), "")
	return {"normal": "event15_icon_big%s.png" % s, "gray": "event15_icon_big_gray%s.png" % s}


static func getIconSmall() -> Dictionary:
	var s: String = THEME_SUFFIX.get(getInstance().getTheme(), "")
	return {"normal": "event15_icon%s.png" % s, "gray": "event15_icon_gray%s.png" % s}


static func getIconFeature() -> String:
	var s = THEME_SUFFIX.get(getInstance().getTheme())
	return "event15_icon_small%s.png" % s if s != null else ""


static func getIconHammerByIndex(index: int) -> String:
	return "icon_hammer_%d.png" % (index + 1) if index >= 0 and index <= 5 else "icon_hammer_6.png"


static func getAnimOpenBankString(index: int) -> String:
	return "hammer_%d" % index if index >= 1 and index <= 6 else "hammer_6"


# ──────────────────────── data structures ────────────────────────

class OpenBankData extends RefCounted:
	var current := 0
	var max := 0

class ItemValue extends RefCounted:
	var id := 0
	var value := 0.0

class Gift extends RefCounted:
	var id := 0
	var amount := 0.0

class Accumulate extends RefCounted:
	var max := 1.0
	var current := 0.0

class Pack extends RefCounted:
	var id := 0
	var price := 0.0
	var goldMinValue := 0.0
	var bonus := 0.0
	var goldMaxValue := 0.0
	var gifts: Array = []  # Gift[]

class Rewards extends RefCounted:
	var selectedPackId := 0
	var selectedGiftId := 0
	var rewards: Array = []  # Pack[]

class MilestoneReward extends RefCounted:
	var id := 0
	var state := 0
	var fishyBankAccum := 0.0
	var gifts: Array = []  # Gift[]

	var _state := 0

	## (the JS assigns this._state instead of comparing: always true, state untouched)
	func canClaim() -> bool:
		_state = Event15Data.MILESTONE_STATE.CAN_CLAIM
		return true

class Milestones extends RefCounted:
	var fishyBank := 0.0
	var milestones: Array = []  # MilestoneReward[]
